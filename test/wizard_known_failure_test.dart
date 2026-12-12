import 'dart:convert';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/models/generation.dart';
import 'package:certifications/domain/models/quiz_wizard_data.dart';
import 'package:certifications/domain/services/client_telemetry_service.dart';
import 'package:certifications/domain/services/draft_progress_store.dart';
import 'package:certifications/domain/services/generation_api_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/on_quiz_wizard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const studyId = 'known-terminal-study';
const oldJobId = 'previous-job';
const oldKey = 'previous-request-key';

class _GenerationApi extends GenerationApiService {
  _GenerationApi({
    required this.status,
    required this.code,
    this.loseFirstResponse = false,
  });
  final String status, code;
  final bool loseFirstResponse;
  final starts = <StartGenerationRequest>[];
  final reads = <String>[];
  GenerationJob job(String id) => GenerationJob(
    id: id,
    studyId: studyId,
    status: status,
    language: 'pt-BR',
    requestedCount: 17,
    queuePosition: 0,
    savedCount: 3,
    stopRequested: false,
    errorCode: code,
    queuedAt: 1,
    quizId: 'existing-private-quiz',
    launchIntent: 'assessment',
  );
  @override
  Future<GenerationJob> get(String id) async {
    reads.add(id);
    return job(id);
  }

  @override
  Future<GenerationJob> start(String id, StartGenerationRequest input) async {
    expect(id, studyId);
    starts.add(input);
    if (loseFirstResponse && starts.length == 1) {
      throw const GenerationApiException(503, code: 'unavailable');
    }
    return GenerationJob(
      id: 'fresh-job',
      studyId: studyId,
      status: 'queued',
      language: input.language,
      requestedCount: input.count,
      queuePosition: 0,
      savedCount: 0,
      stopRequested: false,
      errorCode: '',
      queuedAt: 2,
      launchIntent: input.launchIntent,
      quizId: input.quizId,
    );
  }
}

Map<String, dynamic> _detail(_GenerationApi api, bool server) => {
  'study': {
    'id': studyId,
    'title': 'Harmless prepared source',
    'status': 'active',
    'quiz_id': 'existing-private-quiz',
    if (server)
      'latest_generation': {
        'id': oldJobId,
        'study_id': studyId,
        'status': api.status,
        'language': 'pt-BR',
        'requested_count': 17,
        'queue_position': 0,
        'saved_count': 3,
        'stop_requested': false,
        'error_code': api.code,
        'queued_at': 1,
        'launch_intent': 'assessment',
        'quiz_id': 'existing-private-quiz',
      },
  },
  'sources': [
    {
      'id': 'source-one',
      'filename': 'dummy.txt',
      'mime_type': 'text/plain',
      'size_bytes': 32,
      'status': 'ready',
      'source_kind': 'prepared',
      'selection_kind': 'all',
    },
  ],
  'config': {'language': 'pt-BR', 'count': 17},
};
Widget _app(
  _GenerationApi api,
  StudyApiService studies,
  QuizWizardData draft, {
  String intent = 'assessment',
}) => MaterialApp(
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    FallbackCupertinoLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: OnQuizWizardScreen(
    studyId: studyId,
    initialStep: 3,
    launchIntent: intent,
    onGenerate: () {},
    apiService: studies,
    generationApi: api,
    progressStore: DraftProgressStore.instance,
    draft: draft,
  ),
  routes: {
    '/v1/generations/fresh-job': (_) =>
        const Scaffold(body: Text('fresh request queued')),
    '/v1/generations/$oldJobId': (_) =>
        const Scaffold(body: Text('existing job opened')),
  },
);
Future<void> tapGenerate(WidgetTester tester, {bool twice = false}) async {
  final button = find.text('Generate Quiz Now');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  expect(button.hitTestable(), findsOneWidget);
  await tester.tap(button);
  if (twice) await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    final telemetry = MockClient((_) async => http.Response('', 204));
    ClientTelemetryService.instance.attachClientForTest(
      telemetry,
      baseUrl: 'http://127.0.0.1:1',
    );
    addTearDown(telemetry.close);
  });
  for (final server in [false, true]) {
    for (final code in ['invalid_cortex_output', 'cortex_failed']) {
      for (final intent in ['assessment', 'authoring']) {
        testWidgets(
          'explicit fresh $intent after $code; server=$server; no start on reload or double tap',
          (tester) async {
            final store = DraftProgressStore.instance;
            await store.clear(studyId);
            if (!server) await store.saveGenerationJobId(studyId, oldJobId);
            await store.saveGenerationIdempotencyKey(studyId, oldKey);
            final api = _GenerationApi(status: 'failed', code: code);
            final client = MockClient((r) async {
              expect(r.method, 'GET');
              return http.Response(jsonEncode(_detail(api, server)), 200);
            });
            final studies = StudyApiService(
              adapter: ApiAdapter(
                client: client,
                csrfTokenProvider: () => null,
              ),
            );
            addTearDown(() async {
              await store.clear(studyId);
              client.close();
            });
            for (var mount = 0; mount < 2; mount++) {
              await tester.pumpWidget(const SizedBox());
              await tester.pump();
              final draft = QuizWizardData()..currentStep = 3;
              await tester.pumpWidget(
                _app(api, studies, draft, intent: intent),
              );
              await tester.pumpAndSettle();
              expect(api.starts, isEmpty);
              expect(draft.questionCount, 17);
              expect(draft.generationLanguage, 'pt-BR');
              expect(draft.existingSources.single.id, 'source-one');
            }
            await tapGenerate(tester, twice: true);
            expect(api.starts, hasLength(1));
            final request = api.starts.single;
            expect(request.idempotencyKey, isNot(oldKey));
            expect(request.idempotencyKey, startsWith('after-$oldJobId:'));
            expect(request.language, 'pt-BR');
            expect(request.count, 17);
            expect(request.launchIntent, intent);
            expect(
              request.quizId,
              intent == 'authoring' ? 'existing-private-quiz' : isNull,
            );
            expect(find.text('fresh request queued'), findsOneWidget);
          },
        );
      }
    }
    for (final code in [
      'cortex_outcome_unknown',
      'cannot_resume_unknown_cortex_outcome',
    ]) {
      testWidgets('unknown $code never replays; server=$server', (
        tester,
      ) async {
        final store = DraftProgressStore.instance;
        await store.clear(studyId);
        if (!server) await store.saveGenerationJobId(studyId, oldJobId);
        await store.saveGenerationIdempotencyKey(studyId, oldKey);
        final api = _GenerationApi(status: 'failed', code: code);
        final client = MockClient(
          (_) async => http.Response(jsonEncode(_detail(api, server)), 200),
        );
        addTearDown(() async {
          await store.clear(studyId);
          client.close();
        });
        await tester.pumpWidget(
          _app(
            api,
            StudyApiService(
              adapter: ApiAdapter(
                client: client,
                csrfTokenProvider: () => null,
              ),
            ),
            QuizWizardData()..currentStep = 3,
          ),
        );
        await tester.pumpAndSettle();
        expect(api.starts, isEmpty);
        await tapGenerate(tester);
        expect(api.starts, isEmpty);
        expect(find.text('existing job opened'), findsOneWidget);
        expect(await store.getGenerationIdempotencyKey(studyId), oldKey);
      });
    }
    testWidgets('successful assessment reopens saved result; server=$server', (
      tester,
    ) async {
      final store = DraftProgressStore.instance;
      await store.clear(studyId);
      if (!server) await store.saveGenerationJobId(studyId, oldJobId);
      final api = _GenerationApi(status: 'completed', code: '');
      final client = MockClient(
        (_) async => http.Response(jsonEncode(_detail(api, server)), 200),
      );
      addTearDown(() async {
        await store.clear(studyId);
        client.close();
      });
      await tester.pumpWidget(
        _app(
          api,
          StudyApiService(
            adapter: ApiAdapter(client: client, csrfTokenProvider: () => null),
          ),
          QuizWizardData()..currentStep = 3,
        ),
      );
      await tester.pumpAndSettle();
      await tapGenerate(tester);
      expect(api.starts, isEmpty);
      expect(find.text('existing job opened'), findsOneWidget);
    });
  }
  testWidgets(
    'lost fresh POST response reuses the new idempotency key across reload',
    (tester) async {
      final store = DraftProgressStore.instance;
      await store.clear(studyId);
      await store.saveGenerationIdempotencyKey(studyId, oldKey);
      final api = _GenerationApi(
        status: 'failed',
        code: 'cortex_failed',
        loseFirstResponse: true,
      );
      final client = MockClient(
        (_) async => http.Response(jsonEncode(_detail(api, true)), 200),
      );
      final studies = StudyApiService(
        adapter: ApiAdapter(client: client, csrfTokenProvider: () => null),
      );
      addTearDown(() async {
        await store.clear(studyId);
        client.close();
      });
      await tester.pumpWidget(
        _app(api, studies, QuizWizardData()..currentStep = 3),
      );
      await tester.pumpAndSettle();
      await tapGenerate(tester);
      expect(api.starts, hasLength(1));
      final freshKey = api.starts.single.idempotencyKey;
      expect(freshKey, isNot(oldKey));
      await tester.pump(const Duration(seconds: 2));
      expect(
        api.starts,
        hasLength(1),
        reason: 'No automatic retry after unknown HTTP response',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pumpWidget(
        _app(api, studies, QuizWizardData()..currentStep = 3),
      );
      await tester.pumpAndSettle();
      expect(api.starts, hasLength(1));
      await tapGenerate(tester);
      expect(api.starts, hasLength(2));
      expect(api.starts.last.idempotencyKey, freshKey);
      expect(find.text('fresh request queued'), findsOneWidget);
    },
  );
}
