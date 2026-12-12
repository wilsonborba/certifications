import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/prepared_study_destination.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/prepared_study_entry.dart';

class Resolver extends PreparedStudyDestinationResolver {
  Resolver(this.value);
  PreparedStudyDestination value;
  int calls = 0;
  @override
  Future<PreparedStudyDestination> resolve(String studyId) async {
    calls++;
    return value;
  }
}

Widget host(Resolver resolver, {double scale = 1}) => MaterialApp(
  navigatorKey: NavigationService.navigatorKey,
  locale: const Locale('en'),
  localizationsDelegates: const [AppLocalizationsDelegate()],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: Scaffold(
    body: PreparedStudyEntry(studyId: 'study-1', resolver: resolver),
  ),
  onGenerateRoute: (settings) => MaterialPageRoute<void>(
    settings: settings,
    builder: (_) => Scaffold(body: Text('route:${settings.name}')),
  ),
);
void main() {
  for (final width in [320.0, 800.0, 1440.0]) {
    testWidgets('choice at $width keeps answers behind explicit Edit', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final resolver = Resolver(
        const PreparedStudyDestination(
          PreparedStudyDestinationKind.choice,
          studyId: 'study-1',
          quizId: 'quiz-1',
          path: '/v1/quizzes/quiz-1?take=true',
        ),
      );
      await tester.pumpWidget(host(resolver, scale: 1.6));
      await tester.pumpAndSettle();
      expect(find.text('Choose how to continue'), findsOneWidget);
      expect(find.text('Edit questions (shows answers)'), findsOneWidget);
      expect(find.textContaining('route:'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Open assessment'));
      await tester.pumpAndSettle();
      expect(find.text('route:/v1/quizzes/quiz-1?take=true'), findsOneWidget);
      expect(resolver.calls, 1);
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('only the explicit Edit click opens authoring', (tester) async {
    final resolver = Resolver(
      const PreparedStudyDestination(
        PreparedStudyDestinationKind.choice,
        studyId: 'study-1',
        quizId: 'quiz-1',
        path: '/v1/quizzes/quiz-1?take=true',
      ),
    );
    await tester.pumpWidget(host(resolver));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit questions (shows answers)'));
    await tester.pumpAndSettle();
    expect(find.text('route:/v1/studies/study-1/questions'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'read failure offers a real retry; denied access has no destructive action',
    (tester) async {
      final resolver = Resolver(
        const PreparedStudyDestination(
          PreparedStudyDestinationKind.unavailable,
        ),
      );
      await tester.pumpWidget(host(resolver));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
      resolver.value = const PreparedStudyDestination(
        PreparedStudyDestinationKind.notAccessible,
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(resolver.calls, 2);
      expect(find.text('Retry'), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
