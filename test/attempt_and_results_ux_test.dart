import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/domain/models/attempt.dart';
import 'package:certifications/domain/models/attempt_review.dart';
import 'package:certifications/domain/models/certificate_verification.dart';
import 'package:certifications/domain/services/attempt_api_service.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/domain/services/certificate_verification_api_service.dart';
import 'package:certifications/presentation/components/quiz/question_visual_spec_view.dart';
import 'package:certifications/presentation/widgets/attempt_review_screens.dart';
import 'package:certifications/presentation/widgets/quiz/attempt_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _defaultApiNotice =
    'Observable browser focus and visibility events are recorded during active attempts without automated cheating verdicts.';

const _sampleSpec = <String, dynamic>{
  'visual': 'hbar',
  'title': 'Latency by stage',
  'fields': [
    {'name': 'stage', 'label': 'Stage', 'type': 'string', 'role': 'dimension'},
    {
      'name': 'ms',
      'label': 'Latency',
      'type': 'integer',
      'role': 'measure',
      'unit': 'ms',
    },
  ],
  'rows': [
    {'stage': 'Gateway', 'ms': 14},
    {'stage': 'Planner', 'ms': 62},
    {'stage': 'Storage', 'ms': 28},
  ],
  'mapping': {
    'dimension': ['stage'],
    'measure': ['ms'],
  },
};

class _VisualAttemptApi extends AttemptApiService {
  _VisualAttemptApi({this.monitoringNotice = _defaultApiNotice});

  final String monitoringNotice;

  @override
  Future<AttemptView> getAttempt(String attemptId) async => AttemptView(
    id: attemptId,
    quizId: 'quiz-1',
    quizVersionId: 'qv-1',
    status: 'in_progress',
    startedAt: 1760000000,
    monitoringNotice: monitoringNotice,
    questions: const [
      AttemptQuestion(
        questionId: 'q-1',
        questionVersionId: 'qv-1',
        language: 'pt-BR',
        origin: 'generated_with_cortex',
        prompt: 'Qual etapa apresenta maior latência?',
        alternatives: [
          {'id': 'a', 'text': 'Gateway'},
          {'id': 'b', 'text': 'Planner'},
          {'id': 'c', 'text': 'Storage'},
        ],
        visualSpec: _sampleSpec,
      ),
    ],
  );
}

class _RichResultsApi extends AttemptReviewApiService {
  @override
  Future<AttemptResults> getResults(String attemptId) async =>
      const AttemptResults(
        id: 'attempt-1',
        quizId: 'quiz-1',
        quizVersionId: 'qv-1',
        status: 'completed',
        scoreCorrect: 1,
        scoreTotal: 2,
        startedAt: 1760000000,
        completedAt: 1760000120,
        stats: {
          'overall': {'percentage': 50.0, 'correct': 1, 'total': 2},
          'generated_with_cortex': {
            'percentage': 100.0,
            'correct': 1,
            'total': 1,
          },
          'supplied_by_creator': {'percentage': 0.0, 'correct': 0, 'total': 1},
        },
        activitySummary: {
          'completeness': 'complete_observed',
          'disclaimer': 'Recorded from observable page events.',
        },
        questions: [
          AttemptResultQuestion(
            questionId: 'q-1',
            questionVersionId: 'qv-1',
            language: 'en',
            origin: 'generated_with_cortex',
            prompt: 'Which stage has the highest latency?',
            alternatives: [
              {'id': 'a', 'text': 'Gateway'},
              {'id': 'b', 'text': 'Planner'},
            ],
            selectedOptionId: 'b',
            correctId: 'b',
            isCorrect: true,
            explanation: 'Planner takes 62 ms, the longest stage in the chart.',
            visualSpec: _sampleSpec,
          ),
          AttemptResultQuestion(
            questionId: 'q-2',
            questionVersionId: 'qv-2',
            language: 'en',
            origin: 'supplied_by_creator',
            prompt: 'Which status allows editing?',
            alternatives: [
              {'id': 'a', 'text': 'Draft'},
              {'id': 'b', 'text': 'Published'},
            ],
            selectedOptionId: 'b',
            correctId: 'a',
            isCorrect: false,
            explanation: 'Only drafts can be edited.',
          ),
        ],
      );
}

class _StubCertService extends CertificateVerificationApiService {
  @override
  Future<IssuedCertificate?> findForAttempt(String attemptId) async => null;
}

Widget _app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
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
);

void main() {
  testWidgets(
    'AttemptScreen localizes default English monitoring notice in PT and TH and uses 2-column visual layout on wide desktop',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Portuguese wide desktop (>= 1080px): localized PT notice + 2-column layout.
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpWidget(
        _app(
          AttemptScreen(attemptId: 'attempt-1', api: _VisualAttemptApi()),
          locale: const Locale('pt'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Eventos observáveis de foco e visibilidade do navegador são registrados durante tentativas ativas, sem vereditos automáticos de fraude.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('attempt-two-column-layout')),
        findsOneWidget,
      );
      expect(find.byType(QuestionVisualSpecView), findsOneWidget);
      expect(find.text('Latency by stage'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Thai narrow screen (< 1080px): localized TH notice + stacked layout.
      tester.view.physicalSize = const Size(420, 900);
      await tester.pumpWidget(
        _app(
          AttemptScreen(attemptId: 'attempt-1', api: _VisualAttemptApi()),
          locale: const Locale('th'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'ระบบจะบันทึกเหตุการณ์โฟกัสและการแสดงผลของเบราว์เซอร์ที่สังเกตได้ระหว่างการทำแบบทดสอบ โดยไม่มีการตัดสินการทุจริตอัตโนมัติ',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('attempt-two-column-layout')), findsNothing);
      expect(find.byType(QuestionVisualSpecView), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Custom/server-localized notice passes through verbatim.
      await tester.pumpWidget(
        _app(
          AttemptScreen(
            key: const ValueKey('attempt-2'),
            attemptId: 'attempt-2',
            api: _VisualAttemptApi(
              monitoringNotice: 'Aviso personalizado do servidor.',
            ),
          ),
          locale: const Locale('pt'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aviso personalizado do servidor.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AttemptResultsScreen separates hero row, breakdown cards with gutters, visual_spec, and color-coded answers',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _app(
          AttemptResultsScreen(
            attemptId: 'attempt-1',
            api: _RichResultsApi(),
            certificateService: _StubCertService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Top hero row separates score summary card and certificate card side by side.
      expect(find.byKey(const Key('results-hero-row')), findsOneWidget);
      final scoreRect = tester.getRect(
        find.byKey(const Key('results-score-card')),
      );
      final overallRect = tester.getRect(
        find.byKey(const ValueKey('result-stat-overall')),
      );
      final cortexRect = tester.getRect(
        find.byKey(const ValueKey('result-stat-generated_with_cortex')),
      );
      final creatorRect = tester.getRect(
        find.byKey(const ValueKey('result-stat-supplied_by_creator')),
      );

      // Verify horizontal breakdown grid with clear 16px gutters and zero touching cards.
      expect(overallRect.top, closeTo(cortexRect.top, 2.0));
      expect(cortexRect.top, closeTo(creatorRect.top, 2.0));
      expect(cortexRect.left - overallRect.right, greaterThanOrEqualTo(15.0));
      expect(creatorRect.left - cortexRect.right, greaterThanOrEqualTo(15.0));
      expect(overallRect.top - scoreRect.bottom, greaterThanOrEqualTo(16.0));

      // Visual spec renders natively inside review card with spacing before options.
      expect(find.byType(QuestionVisualSpecView), findsOneWidget);
      final visualRect = tester.getRect(find.byType(QuestionVisualSpecView));
      final firstOptionRect = tester.getRect(find.text('Gateway').last);
      expect(
        firstOptionRect.top - visualRect.bottom,
        greaterThanOrEqualTo(16.0),
      );

      // Color-coded feedback icons & spaced explanation callout boxes are present.
      expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.cancel_rounded), findsOneWidget);
      expect(
        find.byKey(const ValueKey('result-explanation-q-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('result-explanation-q-2')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
