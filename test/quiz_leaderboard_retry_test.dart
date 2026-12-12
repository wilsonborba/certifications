import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/quiz.dart';
import 'package:certifications/domain/services/quiz_api_service.dart';
import 'package:certifications/presentation/components/quiz/quiz_leaderboard_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _RetryApi extends QuizApiService {
  final ids = <String>[];

  @override
  Future<List<LeaderboardEntry>> getLeaderboard(String quizId) async {
    ids.add(quizId);
    if (ids.length == 1) throw const QuizApiException(503);
    return [];
  }
}

void main() {
  for (final embedded in [false, true]) {
    testWidgets('leaderboard retry replaces failed future embedded=$embedded', (
      tester,
    ) async {
      final api = _RetryApi();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizationsDelegate()],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: QuizLeaderboardScreen(
              quizId: 'fixture-quiz',
              quizTitle: 'Fixture quiz',
              isDesktop: false,
              embedded: embedded,
              api: api,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(OutlinedButton), findsOneWidget);
      await tester.tap(find.byType(OutlinedButton));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(api.ids, ['fixture-quiz', 'fixture-quiz']);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.byIcon(Icons.emoji_events), findsOneWidget);
    });
  }
}
