import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/models/study_history.dart';
import 'package:certifications/domain/models/attempt_review.dart';
import 'package:certifications/domain/models/quiz.dart';
import 'package:certifications/domain/services/study_history_api_service.dart';
import 'package:certifications/domain/services/quiz_api_service.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/presentation/widgets/study_dashboard/on_study_dashboard.dart';
import 'package:certifications/presentation/widgets/completed_quizzes/on_completed_quizzes.dart';

class History extends StudyHistoryApiService {
  History(this.load);
  final Future<StudyHistoryPage> Function(StudyHistoryQuery) load;
  final queries = <StudyHistoryQuery>[];
  @override
  Future<StudyHistoryPage> list(StudyHistoryQuery q) {
    queries.add(q);
    return load(q);
  }
}

class Attempts extends AttemptReviewApiService {
  final queries = <AttemptHistoryQuery>[];
  @override
  Future<AttemptHistoryPage> listAttempts(AttemptHistoryQuery q) async {
    queries.add(q);
    return const AttemptHistoryPage(items: [], total: 0, limit: 5, offset: 0);
  }

  @override
  Future<AttemptOverview> getOverview() async =>
      throw StateError('Study management must not read overview metrics');
}

class LegacyQuizzes extends QuizApiService {
  int calls = 0;
  @override
  Future<List<Quiz>> listCompleted() async {
    calls++;
    throw const QuizApiException(404);
  }
}

StudyHistoryPage page(
  StudyHistoryQuery q, {
  List<Map<String, dynamic>>? items,
  int total = 21,
}) => StudyHistoryPage.fromJson({
  'items':
      items ??
      [
        {
          'id': 'draft-${q.offset}',
          'title': q.offset == 20 ? 'Older draft' : 'Newest draft',
          'status': 'draft',
          'created_at': 1760000000,
        },
      ],
  'total': total,
  'limit': q.limit,
  'offset': q.offset,
  'available_tags': [
    {'slug': 'geometry', 'label': 'Geometry'},
  ],
});
Widget app(Widget child) => MaterialApp(
  navigatorKey: NavigationService.navigatorKey,
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackCupertinoLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  onGenerateRoute: (s) => MaterialPageRoute(
    settings: s,
    builder: (_) => Scaffold(body: Text('Destination ${s.name}')),
  ),
  home: Scaffold(body: child),
);
Future<void> open(
  WidgetTester t,
  History h, {
  LegacyQuizzes? legacy,
  Attempts? attempts,
}) async {
  t.view.physicalSize = const Size(1440, 1100);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    app(
      OnStudyDashboardScreen(
        historyApi: h,
        quizApi: legacy,
        attemptApi: attempts ?? Attempts(),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting());
  testWidgets(
    'study management loads next server page and resumes its exact draft route',
    (t) async {
      final h = History((q) async => page(q));
      await open(t, h);
      expect(h.queries.single.limit, 20);
      expect(find.text('Newest draft'), findsOneWidget);
      await t.tap(find.text('Next page'));
      await t.pumpAndSettle();
      expect(h.queries.last.offset, 20);
      expect(find.text('Older draft'), findsOneWidget);
      await t.tap(find.text('Continue setup'));
      await t.pumpAndSettle();
      expect(find.text('Destination /v1/studies/draft-20'), findsOneWidget);
    },
  );
  testWidgets('explicit server search ignores a late previous response', (
    t,
  ) async {
    final stale = Completer<StudyHistoryPage>();
    final h = History((q) async {
      if (q.q == 'a') return stale.future;
      return page(
        q,
        items: [
          {
            'id': 'own',
            'title': q.q == 'ab' ? 'Current result' : 'Initial result',
            'status': 'draft',
          },
        ],
        total: 1,
      );
    });
    await open(t, h);
    final search = find.byType(TextField).first;
    await t.enterText(search, 'a');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    await t.enterText(search, 'ab');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(h.queries.map((q) => q.q), [null, 'a', 'ab']);
    expect(find.text('Current result'), findsOneWidget);
    stale.complete(
      page(
        h.queries[1],
        items: [
          {'id': 'stale', 'title': 'Stale result', 'status': 'draft'},
        ],
        total: 1,
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Stale result'), findsNothing);
  });
  testWidgets('study retry recovers to a truthful empty state', (t) async {
    var calls = 0;
    final h = History((q) async {
      if (++calls == 1) throw const StudyHistoryApiException(503);
      return page(q, items: [], total: 0);
    });
    await open(t, h);
    expect(find.text('This section is unavailable'), findsOneWidget);
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    expect(find.text('No studies yet'), findsOneWidget);
    expect(find.text('Next page'), findsNothing);
  });
  testWidgets(
    'retired completed quiz API and metrics cannot block study management',
    (t) async {
      final h = History((q) async => page(q));
      final legacy = LegacyQuizzes();
      final attempts = Attempts();
      await open(t, h, legacy: legacy, attempts: attempts);
      expect(legacy.calls, 0);
      expect(find.text('Newest draft'), findsOneWidget);
      expect(find.text('Your Certificates'), findsNothing);
      expect(find.text('Completed Metrics'), findsNothing);
      expect(attempts.queries.single.status, AttemptHistoryStatus.inProgress);
    },
  );
  testWidgets(
    'creation history filters remain available without unrelated dashboard widgets',
    (t) async {
      final h = History((q) async => page(q));
      await open(t, h);
      await t.tap(find.text('More filters'));
      await t.pumpAndSettle();
      expect(find.text('Created from'), findsOneWidget);
      expect(find.text('Created through'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Quiz ID'), 'quiz-own');
      await t.ensureVisible(find.text('Apply filters'));
      await t.tap(find.text('Apply filters'));
      await t.pumpAndSettle();
      expect(h.queries.last.quizId, 'quiz-own');
      expect(h.queries.last.offset, 0);
      await t.ensureVisible(find.text('Clear filters'));
      await t.tap(find.text('Clear filters'));
      await t.pumpAndSettle();
      expect(h.queries.last.quizId, isNull);
    },
  );
  testWidgets(
    'legacy error component still links its independent creation history',
    (t) async {
      final h = History((q) async => page(q));
      await t.pumpWidget(
        app(OnCompletedQuizzesScreen(api: LegacyQuizzes(), historyApi: h)),
      );
      await t.pumpAndSettle();
      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
      await t.tap(find.text('Quiz creation history'));
      await t.pumpAndSettle();
      expect(find.text('Newest draft'), findsOneWidget);
    },
  );
}
