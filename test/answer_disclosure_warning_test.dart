@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/dal/remote/certifications_api_client.dart';
import 'package:certifications/domain/models/authoring.dart';
import 'package:certifications/domain/models/public_question_catalog.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/public_question_api_service.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/question_authoring_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _questionJson({
  String id = 'q1',
  String versionId = 'v1',
  String sourceScope = 'generated_from_current_selected_sources',
  String prompt = 'Editable question',
}) => {
  'id': id,
  'version_id': versionId,
  'version_num': 1,
  'language': 'en',
  'origin': 'generated_with_cortex',
  'source_scope': sourceScope,
  'prompt': prompt,
  'alternatives': [
    {'id': 'a', 'text': 'Choice A'},
    {'id': 'b', 'text': 'Choice B'},
  ],
  'visuals': const [],
};

class _TrackingAuthoring extends QuestionAuthoringService {
  _TrackingAuthoring({required this.previews})
    : super(
        client: CertificationsApiClient(
          client: MockClient((_) async => http.Response('{}', 200)),
          request:
              ({
                required method,
                required url,
                headers,
                body,
                queryParams,
              }) async => http.Response('{}', 200),
        ),
      );

  final List<AuthoringQuestionPreview> previews;
  int revealCalls = 0;

  @override
  Future<List<AuthoringQuestionPreview>> listPreview(String studyId) async =>
      previews;

  @override
  Future<AuthoringQuestion> revealForEdit({
    required String studyId,
    required String questionId,
    required String expectedVersionId,
  }) async {
    revealCalls++;
    return AuthoringQuestion.fromJson({
      ..._questionJson(id: questionId, versionId: expectedVersionId),
      'correct_id': 'a',
      'explanation': 'Hidden explanation',
      'citation_ref': '',
    });
  }
}

class _DraftStudyApi extends StudyApiService {
  _DraftStudyApi({this.answerKnowledgeKnown = false});

  bool answerKnowledgeKnown;

  @override
  Future<Study> get(String id) async => Study.fromJson({
    'id': id,
    'title': 'Disclosure study',
    'quiz_id': 'quiz-1',
    'quiz_version_id': 'qv-1',
    'quiz_lifecycle': 'draft',
    'can_edit': true,
    'can_finalize': true,
    'can_publish': true,
    'answer_knowledge_known': answerKnowledgeKnown,
  });
}

class _StubPublicApi extends PublicQuestionApiService {
  _StubPublicApi()
    : super(
        client: CertificationsApiClient(
          client: MockClient((_) async => http.Response('{}', 200)),
          request:
              ({
                required method,
                required url,
                headers,
                body,
                queryParams,
              }) async => http.Response('{}', 200),
        ),
      );

  @override
  Future<PublicQuestionCatalogPage> search({
    String? query,
    String? language,
    String? origin,
    required int limit,
    required int offset,
  }) async => PublicQuestionCatalogPage(
    items: const [],
    limit: limit,
    offset: offset,
    hasMore: false,
    total: 0,
  );
}

class _MemoryLocalSourceAdapter extends LocalSourceAdapter {
  _MemoryLocalSourceAdapter() : super(namespace: 'prefs-memory');

  final Map<String, dynamic> store = {};

  @override
  Future<void> upsert(String key, dynamic value) async {
    store[key] = value;
  }

  @override
  Future<T?> read<T>(String key) async => store[key] as T?;
}

Widget _wrap({
  required Widget home,
  required AppPreferences preferences,
  Locale locale = const Locale('en'),
}) => AppPreferencesScope(
  preferences: preferences,
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      FallbackCupertinoLocalizationsDelegate(),
      FallbackMaterialLocalizationsDelegate(),
      DefaultWidgetsLocalizations.delegate,
      DefaultMaterialLocalizations.delegate,
    ],
    home: home,
  ),
);

void main() {
  test(
    'AppPreferences persists suppressAnswerDisclosureWarning cleanly',
    () async {
      final dir = Directory('.cache/answer-disclosure-pref-test');
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });

      final first = AppPreferences(
        storage: LocalSourceAdapter(namespace: 'prefs', directory: dir),
      );
      expect(first.suppressAnswerDisclosureWarning, isFalse);
      await first.setSuppressAnswerDisclosureWarning(true);
      expect(first.suppressAnswerDisclosureWarning, isTrue);

      final reloaded = AppPreferences(
        storage: LocalSourceAdapter(namespace: 'prefs', directory: dir),
      );
      await reloaded.load();
      expect(reloaded.suppressAnswerDisclosureWarning, isTrue);
      first.dispose();
      reloaded.dispose();
    },
  );

  testWidgets(
    'disclosure warning repeats when unchecked, suppresses when checked, and sends acknowledge_practice_only on reveal',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final memoryStorage = _MemoryLocalSourceAdapter();
      final revealBodies = <Map<String, dynamic>>[];
      final client = CertificationsApiClient(
        client: MockClient((_) async => http.Response('{}', 200)),
        request:
            ({
              required method,
              required url,
              headers,
              body,
              queryParams,
            }) async {
              if (url.path.endsWith('/answer-reveal')) {
                revealBodies.add(Map<String, dynamic>.from(body as Map));
                return http.Response(
                  jsonEncode({
                    ..._questionJson(),
                    'correct_id': 'a',
                    'explanation': 'Server explanation',
                    'citation_ref': '',
                  }),
                  200,
                );
              }
              if (url.path.endsWith('/questions') && method == 'GET') {
                return http.Response(
                  jsonEncode({
                    'items': [_questionJson()],
                  }),
                  200,
                );
              }
              return http.Response('{}', 200);
            },
      );
      final authoring = QuestionAuthoringService(client: client);
      final studyApi = _DraftStudyApi(answerKnowledgeKnown: false);
      final prefs = AppPreferences(storage: memoryStorage);
      addTearDown(prefs.dispose);

      await tester.pumpWidget(
        _wrap(
          preferences: prefs,
          home: QuestionAuthoringScreen(
            studyId: 'study-1',
            studyTitle: 'Practice rules quiz',
            onPublished: () {},
            authoringService: authoring,
            publicQuestionService: _StubPublicApi(),
            studyApiService: studyApi,
            preferences: prefs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Add manual question -> warning shown with checkbox; Cancel does not persist.
      await tester.tap(find.text('Add a question'));
      await tester.pumpAndSettle();
      expect(find.text('Write answers for practice?'), findsOneWidget);
      expect(find.text("Understood, don't show me this again"), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(prefs.suppressAnswerDisclosureWarning, isFalse);

      // 2. Import CSV -> confirm WITHOUT checking checkbox -> warns again next time.
      await tester.tap(find.text('Import CSV'));
      await tester.pumpAndSettle();
      expect(find.text('Write answers for practice?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Import CSV'));
      await tester.pumpAndSettle();
      expect(find.text('Preview'), findsOneWidget);
      expect(prefs.suppressAnswerDisclosureWarning, isFalse);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // 3. Edit question -> check checkbox and confirm -> persists suppression.
      await tester.tap(find.byTooltip('Edit question'));
      await tester.pumpAndSettle();
      expect(find.text('Reveal the answer key?'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('answer-disclosure-suppress-checkbox')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reveal and edit'));
      await tester.pumpAndSettle();
      expect(prefs.suppressAnswerDisclosureWarning, isTrue);
      expect(revealBodies, hasLength(1));
      expect(revealBodies.single['acknowledge_practice_only'], isTrue);
      expect(find.text('Save question'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // 4. Subsequent Edit / Manual Add / CSV Import skips warning popup cleanly
      // while still sending acknowledge_practice_only: true on revealForEdit.
      await tester.tap(find.byTooltip('Edit question'));
      await tester.pumpAndSettle();
      expect(find.text('Reveal the answer key?'), findsNothing);
      expect(find.text('Save question'), findsOneWidget);
      expect(revealBodies, hasLength(2));
      expect(revealBodies.last['acknowledge_practice_only'], isTrue);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add a question'));
      await tester.pumpAndSettle();
      expect(find.text('Write answers for practice?'), findsNothing);
      expect(find.text('Save question'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Import CSV'));
      await tester.pumpAndSettle();
      expect(find.text('Write answers for practice?'), findsNothing);
      expect(find.text('Preview'), findsOneWidget);
      final persisted = AppPreferences(storage: memoryStorage);
      await persisted.load();
      expect(persisted.suppressAnswerDisclosureWarning, isTrue);
      persisted.dispose();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'disclosure checkbox copy is localized in PT and TH and reused public questions hide Edit',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final (localeCode, expectedCheckbox, expectedReused) in const [
        ('pt', 'Entendi, não mostrar novamente', 'Reutilizada'),
        ('th', 'เข้าใจแล้ว ไม่ต้องแสดงอีก', 'ใช้ซ้ำ'),
      ]) {
        final prefs = AppPreferences();
        final authoring = _TrackingAuthoring(
          previews: [
            AuthoringQuestionPreview.fromJson(
              _questionJson(
                id: 'reused-1',
                sourceScope: 'reused_public_question_version',
                prompt: 'Immutable public question',
              ),
            ),
          ],
        );
        await tester.pumpWidget(
          _wrap(
            preferences: prefs,
            locale: Locale(localeCode),
            home: QuestionAuthoringScreen(
              studyId: 'study-1',
              studyTitle: 'Study',
              onPublished: () {},
              authoringService: authoring,
              publicQuestionService: _StubPublicApi(),
              studyApiService: _DraftStudyApi(answerKnowledgeKnown: false),
              preferences: prefs,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Reused public question hides Edit button and shows read-only Reused chip.
        expect(find.byIcon(Icons.edit_outlined), findsNothing);
        expect(find.byKey(const Key('reused-question-badge')), findsOneWidget);
        expect(find.text(expectedReused), findsOneWidget);

        // Clicking manual add shows localized checkbox label.
        final copy = AppLocalizations(Locale(localeCode));
        await tester.tap(find.text(copy.text('addManualQuestion')));
        await tester.pumpAndSettle();
        expect(find.text(expectedCheckbox), findsOneWidget);
        expect(authoring.revealCalls, 0);
        await tester.tap(find.text(copy.text('cancel')));
        await tester.pumpAndSettle();
        prefs.dispose();
        await tester.pumpWidget(const SizedBox.shrink());
      }
      expect(tester.takeException(), isNull);
    },
  );
}
