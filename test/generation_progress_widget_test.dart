import 'support/memory_draft_progress.dart';
import 'dart:async';

import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/domain/models/generation.dart';
import 'package:certifications/domain/services/generation_api_service.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/models/authoring.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/presentation/widgets/generation_progress_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixtureGenerationApi implements GenerationApiService {
  _FixtureGenerationApi(
    this.status, {
    this.failEvents = false,
    this.failEstimate = false,
    this.errorCode = '',
    this.launchIntent,
    this.savedCount = 4,
  });
  final int savedCount;
  String status;
  final String? launchIntent;
  final String errorCode;
  Completer<GenerationJob>? firstGetCompleter;
  Completer<GenerationJob>? stopCompleter;
  String currentJobId = 'job-1';
  final requestedJobIds = <String>[];
  final requestedEventJobIds = <String>[];
  int stopCalls = 0;
  int resumeCalls = 0;
  int startCalls = 0;
  final bool failEvents;
  final bool failEstimate;

  GenerationJob _job(String value, {String? id}) => GenerationJob(
    id: id ?? currentJobId,
    studyId: 'study-1',
    quizId: 'quiz-1',
    launchIntent: launchIntent,
    status: value,
    language: 'en',
    requestedCount: 10,
    queuePosition: value == 'queued' ? 2 : 0,
    savedCount: savedCount,
    stopRequested: false,
    errorCode: errorCode,
    queuedAt: 1760000000,
    startedAt: value == 'queued' ? null : 1760000060,
    finishedAt: value == 'completed' ? 1760000100 : null,
  );

  @override
  Future<GenerationJob> get(String jobId) async {
    requestedJobIds.add(jobId);
    if (jobId == 'job-1' && firstGetCompleter != null) {
      return firstGetCompleter!.future;
    }
    return _job(jobId == 'job-2' ? 'queued' : status, id: jobId);
  }

  @override
  Future<GenerationEstimate> estimate({
    required String studyId,
    required String language,
    required int count,
  }) async {
    if (failEstimate) throw const FormatException('estimate unavailable');
    return const GenerationEstimate(
      status: 'unavailable',
      sampleCount: 0,
      queueAheadCount: 0,
      source: 'none',
    );
  }

  @override
  Future<List<GenerationEvent>> events({
    required String jobId,
    int after = 0,
  }) async {
    requestedEventJobIds.add(jobId);
    if (failEvents) throw const FormatException('events unavailable');
    return [
      GenerationEvent(
        seq: 1,
        eventType: status,
        message: 'Internal fixture message',
        createdAt: 1760000100,
      ),
    ];
  }

  @override
  Future<GenerationJob> stop(String jobId) async {
    stopCalls++;
    if (stopCompleter != null) return stopCompleter!.future;
    status = 'cancelled';
    return _job(status);
  }

  @override
  Future<GenerationJob> resume(String jobId) async {
    resumeCalls++;
    status = 'queued';
    currentJobId = 'job-2';
    return _job(status);
  }

  @override
  Future<GenerationJob> start(
    String studyId,
    StartGenerationRequest input,
  ) async {
    startCalls++;
    return _job('queued');
  }
}

class _FixtureStudyApi extends StudyApiService {
  _FixtureStudyApi({this.lifecycle = 'active'});
  String lifecycle;
  int finalizations = 0;
  @override
  Future<Study> finalizeQuiz(
    String id, {
    required String expectedQuizVersionId,
  }) async {
    expect(expectedQuizVersionId, 'v1');
    finalizations++;
    lifecycle = 'active';
    return get(id);
  }

  @override
  Future<Study> get(String id) async => Study.fromJson({
    'study': {
      'id': id,
      'title': 'Cell biology',
      'quiz_id': 'quiz-1',
      'quiz_version_id': 'v1',
      'quiz_lifecycle': lifecycle,
      'can_edit': lifecycle == 'draft',
      'can_finalize': lifecycle == 'draft',
    },
    'sources': <dynamic>[],
  });
}

class _FixtureAuthoringApi extends QuestionAuthoringService {
  @override
  Future<List<AuthoringQuestion>> list(String studyId) async => const [];
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required String status,
  required Size size,
  GenerationApiService? api,
  bool failEvents = false,
  bool failEstimate = false,
  StudyApiService? studyApi,
  QuestionAuthoringService? questionAuthoringService,
}) async {
  final resolvedApi =
      api ??
      _FixtureGenerationApi(
        status,
        failEvents: failEvents,
        failEstimate: failEstimate,
      );
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        FallbackMaterialLocalizationsDelegate(),
        DefaultWidgetsLocalizations.delegate,
        DefaultMaterialLocalizations.delegate,
      ],
      routes: {
        '/v1/studies/study-1': (_) =>
            const Scaffold(body: Text('Preserved study fixture')),
        '/v1/studies/study-1?intent=authoring': (_) =>
            const Scaffold(body: Text('Preserved authoring study fixture')),
        '/v1/studies/study-1/questions': (_) =>
            const Scaffold(body: Text('Author workspace fixture')),
        '/v1/quizzes/quiz-1?take=true': (_) =>
            const Scaffold(body: Text('Explicit start consent fixture')),
        '/v1/generations/job-2': (_) => GenerationProgressScreen(
          progressStore: memoryDraftProgressStore,
          jobId: 'job-2',
          api: resolvedApi,
          studyApi: studyApi ?? _FixtureStudyApi(),
          questionAuthoringService: questionAuthoringService,
        ),
      },
      home: GenerationProgressScreen(
        progressStore: memoryDraftProgressStore,
        jobId: 'job-1',
        api: resolvedApi,
        studyApi: studyApi ?? _FixtureStudyApi(),
        questionAuthoringService: questionAuthoringService,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets(
    'assessment draft finalizes only after confirmation then opens Start consent',
    (tester) async {
      final studies = _FixtureStudyApi(lifecycle: 'draft');
      await _pumpScreen(
        tester,
        status: 'completed',
        size: const Size(1280, 900),
        api: _FixtureGenerationApi('completed', launchIntent: 'assessment'),
        studyApi: studies,
      );
      await tester.ensureVisible(find.byKey(const Key('generation-take-quiz')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('generation-take-quiz')));
      // The loading indicator behind the awaited modal intentionally animates.
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Finish this quiz?'), findsOneWidget);
      expect(studies.finalizations, 0);
      expect(find.text('Author workspace fixture'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(studies.finalizations, 0);
      await tester.tap(find.byKey(const Key('generation-take-quiz')));
      // The loading indicator behind the awaited modal intentionally animates.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Finish and take'));
      await tester.pumpAndSettle();
      expect(studies.finalizations, 1);
      expect(find.text('Explicit start consent fixture'), findsOneWidget);
      expect(find.text('Author workspace fixture'), findsNothing);
    },
  );

  testWidgets(
    'assessment completion never offers or fetches author answers and waits for consent',
    (tester) async {
      final api = _FixtureGenerationApi(
        'completed',
        launchIntent: 'assessment',
      );
      await _pumpScreen(
        tester,
        status: 'completed',
        size: const Size(1280, 800),
        api: api,
      );
      expect(find.text('Continue draft'), findsNothing);
      expect(find.byKey(const Key('generation-take-quiz')), findsOneWidget);
      expect(find.text('Explicit start consent fixture'), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('generation-take-quiz')));
      await tester.tap(find.byKey(const Key('generation-take-quiz')));
      await tester.pumpAndSettle();
      expect(find.text('Explicit start consent fixture'), findsOneWidget);
      expect(find.text('Author workspace fixture'), findsNothing);
    },
  );

  testWidgets(
    'author intent and legacy unknown retain distinct explicit destinations',
    (tester) async {
      await _pumpScreen(
        tester,
        status: 'completed',
        size: const Size(1280, 800),
        api: _FixtureGenerationApi('completed', launchIntent: 'authoring'),
      );
      expect(find.byKey(const Key('generation-take-quiz')), findsNothing);
      expect(find.text('Continue draft'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpScreen(
        tester,
        status: 'completed',
        size: const Size(1280, 800),
        api: _FixtureGenerationApi('completed'),
      );
      expect(find.byKey(const Key('generation-take-quiz')), findsOneWidget);
      expect(find.text('Continue draft'), findsOneWidget);
      expect(find.text('Author workspace fixture'), findsNothing);
    },
  );

  testWidgets('phone progress fits, hides raw events and offers safe stop', (
    tester,
  ) async {
    await _pumpScreen(tester, status: 'running', size: const Size(390, 844));
    expect(find.text('Generating questions'), findsWidgets);
    expect(find.text('Stop safely'), findsOneWidget);
    expect(find.text('Internal fixture message'), findsNothing);
    expect(tester.getRect(find.byType(Card)).right, lessThanOrEqualTo(390));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'job remains visible when timeline and estimate are unavailable',
    (tester) async {
      await _pumpScreen(
        tester,
        status: 'running',
        size: const Size(390, 844),
        failEvents: true,
        failEstimate: true,
      );
      expect(find.text('Generating questions'), findsWidgets);
      expect(find.text('Progress events are not available.'), findsOneWidget);
      expect(
        find.text('No measured estimate is available yet'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('completed job has no stop action and uses terminal stage', (
    tester,
  ) async {
    await _pumpScreen(tester, status: 'completed', size: const Size(1300, 860));
    expect(find.text('Generation completed'), findsWidgets);
    expect(find.text('Stop safely'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('running provider phase is not shown as a terminal error', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      status: 'running',
      size: const Size(390, 844),
      api: _FixtureGenerationApi(
        'running',
        errorCode: 'cortex_request_in_flight',
      ),
    );

    expect(find.text('Generating questions'), findsWidgets);
    expect(find.text('Generation did not complete.'), findsNothing);
    expect(
      find.text(
        'The provider result is unknown. This job cannot be resumed safely.',
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown terminal outcome explains why resume is unavailable', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      status: 'failed',
      size: const Size(390, 844),
      api: _FixtureGenerationApi('failed', errorCode: 'cortex_outcome_unknown'),
    );

    expect(
      find.text(
        'The provider result is unknown. This job cannot be resumed safely.',
      ),
      findsOneWidget,
    );
    expect(find.text('Continue generation'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unusable output returns to the same study without replay', (
    tester,
  ) async {
    for (final intent in ['assessment', 'authoring']) {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      final api = _FixtureGenerationApi(
        'failed',
        errorCode: 'invalid_cortex_output',
        savedCount: 0,
        launchIntent: intent,
      );
      await _pumpScreen(
        tester,
        status: 'failed',
        size: const Size(800, 1000),
        api: api,
      );
      expect(
        find.text(
          'Generation finished but returned unusable question data. Your study, sources and settings are still available.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('No quiz was created from this result.'),
        findsOneWidget,
      );
      expect(find.text('Continue generation'), findsNothing);
      await tester.pump(const Duration(seconds: 10));
      expect(api.resumeCalls, 0);
      expect(api.startCalls, 0);
      await tester.ensureVisible(
        find.byKey(const Key('generation-return-study')),
      );
      await tester.tap(find.byKey(const Key('generation-return-study')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          intent == 'authoring'
              ? 'Preserved authoring study fixture'
              : 'Preserved study fixture',
        ),
        findsOneWidget,
      );
      expect(api.resumeCalls, 0);
      expect(api.startCalls, 0);
    }
  });

  testWidgets(
    'provider failures never claim an uncertain outcome or erase saved work',
    (tester) async {
      for (final code in [
        'invalid_cortex_output',
        'cortex_failed',
        'cortex_outcome_unknown',
        'cannot_resume_unknown_cortex_outcome',
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        final api = _FixtureGenerationApi('failed', errorCode: code);
        await _pumpScreen(
          tester,
          status: 'failed',
          size: const Size(800, 1000),
          api: api,
        );
        expect(find.text('Continue generation'), findsNothing, reason: code);
        expect(
          find.text('No quiz was created from this result.'),
          findsNothing,
          reason: code,
        );
        final unknown = code.contains('unknown');
        expect(
          find.text(
            'The provider result is unknown. This job cannot be resumed safely.',
          ),
          unknown ? findsOneWidget : findsNothing,
          reason: code,
        );
        expect(
          find.byKey(const Key('generation-return-study')),
          unknown ? findsNothing : findsOneWidget,
          reason: code,
        );
        await tester.pump(const Duration(seconds: 10));
        expect(api.resumeCalls, 0);
        expect(api.startCalls, 0);
      }
    },
  );

  testWidgets('terminal generation statuses stop polling', (tester) async {
    for (final status in ['completed', 'cancelled', 'failed']) {
      final api = _FixtureGenerationApi(status);
      await _pumpScreen(
        tester,
        status: status,
        size: const Size(390, 844),
        api: api,
      );
      await tester.pump();
      expect(api.requestedJobIds, ['job-1'], reason: status);

      for (var poll = 0; poll < 3; poll++) {
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();
      }

      expect(api.requestedJobIds, ['job-1'], reason: status);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('new job id waits for old refresh then owns state and storage', (
    tester,
  ) async {
    final store = memoryDraftProgressStore;
    await store.clear('study-1');
    addTearDown(() => store.clear('study-1'));
    final api = _FixtureGenerationApi('queued')
      ..firstGetCompleter = Completer<GenerationJob>();
    var jobId = 'job-1';
    late StateSetter updateJobId;

    Widget host() => MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        FallbackMaterialLocalizationsDelegate(),
        DefaultWidgetsLocalizations.delegate,
        DefaultMaterialLocalizations.delegate,
      ],
      home: StatefulBuilder(
        builder: (context, setState) {
          updateJobId = setState;
          return GenerationProgressScreen(
            jobId: jobId,
            api: api,
            progressStore: memoryDraftProgressStore,
          );
        },
      ),
    );

    await tester.pumpWidget(host());
    await tester.pump();
    expect(api.requestedJobIds, ['job-1']);

    updateJobId(() => jobId = 'job-2');
    await tester.pump();
    expect(api.requestedJobIds, ['job-1']);
    api.firstGetCompleter!.complete(api._job('completed', id: 'job-1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(api.requestedJobIds, ['job-1', 'job-2']);
    expect(api.requestedEventJobIds, ['job-2']);
    expect(find.text('Queue position'), findsOneWidget);
    expect(find.text('Generation completed'), findsNothing);
    expect(await store.getGenerationJobId('study-1'), 'job-2');
    expect(tester.takeException(), isNull);
  });

  testWidgets('old stop response cannot replace a newer job', (tester) async {
    final api = _FixtureGenerationApi('running')
      ..stopCompleter = Completer<GenerationJob>();
    var jobId = 'job-1';
    late StateSetter updateJobId;

    Widget host() => MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        FallbackMaterialLocalizationsDelegate(),
        DefaultWidgetsLocalizations.delegate,
        DefaultMaterialLocalizations.delegate,
      ],
      home: StatefulBuilder(
        builder: (context, setState) {
          updateJobId = setState;
          return GenerationProgressScreen(
            jobId: jobId,
            api: api,
            progressStore: memoryDraftProgressStore,
          );
        },
      ),
    );

    await tester.pumpWidget(host());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(api.requestedJobIds, ['job-1']);
    expect(find.text('Stop safely'), findsOneWidget);

    await tester.tap(find.text('Stop safely'));
    await tester.pump();
    expect(api.stopCalls, 1);

    updateJobId(() => jobId = 'job-2');
    await tester.pump();
    api.stopCompleter!.complete(api._job('cancelled', id: 'job-1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(api.requestedJobIds, ['job-1', 'job-2']);
    expect(find.text('Queue position'), findsOneWidget);
    expect(find.text('Generation cancelled'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('completed generation opens owner question review', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      status: 'completed',
      size: const Size(390, 844),
      studyApi: _FixtureStudyApi(),
      questionAuthoringService: _FixtureAuthoringApi(),
    );

    expect(find.text('Continue draft'), findsOneWidget);
    await tester.tap(find.text('Continue draft'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.text('Author workspace fixture'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('queued job shows server queue position without a fake percent', (
    tester,
  ) async {
    final api = _FixtureGenerationApi('queued');
    await _pumpScreen(
      tester,
      status: 'queued',
      size: const Size(390, 844),
      api: api,
    );

    expect(find.text('Queue position'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.text('Stop safely'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('safe stop then continue requests a fresh job and queue slot', (
    tester,
  ) async {
    final api = _FixtureGenerationApi('running');
    await _pumpScreen(
      tester,
      status: 'running',
      size: const Size(390, 844),
      api: api,
    );

    await tester.tap(find.text('Stop safely'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(api.stopCalls, 1);
    expect(find.text('Generation stopped'), findsWidgets);
    expect(find.text('Continue generation'), findsOneWidget);

    await tester.tap(find.text('Continue generation'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));
    expect(api.resumeCalls, 1);
    expect(api.requestedJobIds, contains('job-2'));
    expect(find.text('Queue position'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
