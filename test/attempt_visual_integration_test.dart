import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/attempt.dart';
import 'package:certifications/domain/models/attempt_review.dart';
import 'package:certifications/domain/models/attempt_visual.dart';
import 'package:certifications/domain/models/certificate_verification.dart';
import 'package:certifications/domain/services/attempt_api_service.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/domain/services/attempt_visual_service.dart';
import 'package:certifications/domain/services/certificate_verification_api_service.dart';
import 'package:certifications/presentation/components/quiz/attempt_question_visuals.dart';
import 'package:certifications/presentation/widgets/quiz/attempt_screen.dart';
import 'package:certifications/presentation/widgets/attempt_review_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'fixtures/attempt_reference_png.dart';

const refs = [
  AttemptVisualReference(
    id: 'saved-snapshot',
    mimeType: 'image/png',
    createdAt: 1,
  ),
];

class Images extends AttemptVisualService {
  final calls = <String>[];
  @override
  Future<AttemptVisualData> load({
    required String attemptId,
    required String questionVersionId,
    required AttemptVisualReference visual,
    Future<void>? cancel,
  }) async {
    calls.add('$attemptId/$questionVersionId/${visual.id}');
    return AttemptVisualData(bytes: referencePng(), width: 2, height: 2);
  }
}

class Taking extends AttemptApiService {
  int starts = 0, reads = 0;
  @override
  Future<AttemptView> getAttempt(String id) async {
    reads++;
    return const AttemptView(
      id: 'attempt',
      quizId: 'quiz',
      quizVersionId: 'quiz-pinned',
      status: 'in_progress',
      startedAt: 1,
      monitoringNotice: 'Monitoring notice',
      questions: [
        AttemptQuestion(
          questionId: 'question',
          questionVersionId: 'question-pinned',
          language: 'en',
          origin: 'generated',
          prompt: 'Neutral question',
          alternatives: [
            {'id': 'a', 'text': 'First choice'},
            {'id': 'b', 'text': 'Second choice'},
          ],
          visuals: refs,
        ),
      ],
    );
  }

  @override
  Future<AttemptView> startAttempt(String id) async {
    starts++;
    throw StateError('Opening must not start an attempt');
  }

  @override
  Future<int> recordActivityEvents({
    required String attemptId,
    required List<AttemptActivityEvent> events,
  }) async => events.length;
}

class Results extends AttemptReviewApiService {
  @override
  Future<AttemptResults> getResults(String id) async => const AttemptResults(
    id: 'attempt',
    quizId: 'quiz',
    quizVersionId: 'quiz-pinned',
    status: 'completed',
    scoreCorrect: 1,
    scoreTotal: 1,
    startedAt: 1,
    completedAt: 2,
    stats: {},
    activitySummary: {},
    questions: [
      AttemptResultQuestion(
        questionId: 'question',
        questionVersionId: 'question-pinned',
        language: 'en',
        origin: 'generated',
        prompt: 'Neutral question',
        alternatives: [
          {'id': 'a', 'text': 'First choice'},
          {'id': 'b', 'text': 'Second choice'},
        ],
        selectedOptionId: 'a',
        correctId: 'a',
        isCorrect: true,
        explanation: 'Allowed completed explanation',
        visuals: refs,
      ),
    ],
  );
}

class Certificates extends CertificateVerificationApiService {
  @override
  Future<IssuedCertificate?> findForAttempt(String id) async => null;
}

Widget host(Widget child) => MaterialApp(
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackCupertinoLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);
void main() {
  testWidgets(
    'saved learner attempt loads its pinned reference without a start or answer key',
    (t) async {
      t.view.physicalSize = const Size(1000, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final api = Taking(), images = Images();
      await t.pumpWidget(
        host(
          AttemptScreen(attemptId: 'attempt', api: api, visualService: images),
        ),
      );
      await t.pumpAndSettle();
      expect(api.reads, 1);
      expect(api.starts, 0);
      expect(images.calls, ['attempt/question-pinned/saved-snapshot']);
      expect(
        find.descendant(
          of: find.byType(AttemptQuestionVisuals),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
      expect(find.text('First choice'), findsOneWidget);
      expect(find.text('Allowed completed explanation'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
  testWidgets(
    'permitted results use the same immutable reference and retain completed review',
    (t) async {
      t.view.physicalSize = const Size(1000, 1800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final images = Images();
      await t.pumpWidget(
        host(
          AttemptResultsScreen(
            attemptId: 'attempt',
            api: Results(),
            certificateService: Certificates(),
            visualService: images,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(images.calls, ['attempt/question-pinned/saved-snapshot']);
      expect(
        find.descendant(
          of: find.byType(AttemptQuestionVisuals),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
      expect(find.text('Allowed completed explanation'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
}
