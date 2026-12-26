@TestOn('vm')
library;

import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/prepared_study_entry.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/manual_authoring_entry.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/quiz_creation_entry.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/on_quiz_wizard.dart';

import 'dart:async';
import 'package:certifications/domain/services/client_telemetry_service.dart';
import 'package:certifications/app.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/models/prepared_study_link.dart';
import 'package:certifications/domain/services/native_study_links.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class Memory extends LocalSourceAdapter {
  Memory() : super(namespace: 'receiver-test');
  @override
  Future<T?> read<T>(String key) async => null;
}

class Links extends NativeStudyLinks {
  Links({this.initial});
  final PreparedStudyLink? initial;
  final controller = StreamController<PreparedStudyLink>.broadcast();
  @override
  Stream<PreparedStudyLink> get events => controller.stream;
  @override
  Future<PreparedStudyLink?> start() async => initial;
  @override
  Future<void> dispose() => controller.close();
  void open(String id) => controller.add(
    PreparedStudyLink.parse('asodya-certifications://open/v1/studies/$id')!,
  );
}

void main() {
  const first = '47f185e5-8075-417b-b7e3-a499ac61cfc6';
  const second = 'd738ad45-fba0-4b2c-822b-603e7059ec62';
  final requests = <String>[];
  late SessionService session;
  setUp(() {
    requests.clear();
    ClientTelemetryService.instance.attachClientForTest(
      MockClient((_) async => http.Response('{}', 200)),
    );
    session = SessionService(
      adapter: ApiAdapter(
        client: MockClient((request) async {
          requests.add('${request.method} ${request.url.path}');
          expect(request.method, 'GET');
          expect(request.url.path, '/user/info/v1/');
          return http.Response('', 401);
        }),
      ),
    );
  });
  String? visiblePath(WidgetTester tester) =>
      tester.widget<SessionGate>(find.byType(SessionGate).last).requestedPath;

  for (final path in [
    '/v1/studies/new?prepared_study_id=$first',
    '/v1/studies/new?prepared_study_id=$first&intent=authoring',
    '/studies/$first',
    '/v1/studies/new',
    '/v1/studies/new?intent=authoring',
    '/v1/studies/new?intent=hybrid',
    '/v1/studies/new?intent=assessment',
  ]) {
    testWidgets(
      'compatibility route $path keeps the correct owner continuation',
      (tester) async {
        await tester.pumpWidget(
          App(
            initialRoute: path,
            nativeStudyLinks: Links(),
            sessionService: session,
            preferences: AppPreferences(storage: Memory()),
            enforceNativeOnboarding: false,
          ),
        );
        await tester.pumpAndSettle();
        final gate = tester.widget<SessionGate>(find.byType(SessionGate).last);
        final body = (gate.authenticatedChild! as AuthenticatedShell).child;
        if (path.contains('prepared_study_id') ||
            path.startsWith('/studies/')) {
          expect(body, isA<PreparedStudyEntry>());
          expect((body as PreparedStudyEntry).studyId, first);
        } else if (path.contains('intent=authoring') ||
            path.contains('intent=hybrid')) {
          expect(body, isA<ManualAuthoringEntry>());
        } else if (path.contains('intent=assessment')) {
          expect(body, isA<OnQuizWizardScreen>());
          expect((body as OnQuizWizardScreen).studyId, isNull);
        } else {
          expect(body, isA<QuizCreationEntry>());
        }
        expect(
          requests.every((request) => request == 'GET /user/info/v1/'),
          isTrue,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'cold native link reaches ordinary session gate with requested study',
    (tester) async {
      final links = Links(
        initial: PreparedStudyLink.parse(
          'https://certifications.asodya.com/v1/studies/$first',
        ),
      );
      await tester.pumpWidget(
        App(
          nativeStudyLinks: links,
          sessionService: session,
          preferences: AppPreferences(storage: Memory()),
          enforceNativeOnboarding: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(visiblePath(tester), '/v1/studies/$first');
      expect(find.text('Log in'), findsOneWidget);
      expect(requests.every((value) => value.startsWith('GET ')), isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'warm other study preserves work on cancel and on explicit open/back',
    (tester) async {
      final links = Links();
      await tester.pumpWidget(
        App(
          initialRoute: '/v1/studies/$first',
          nativeStudyLinks: links,
          sessionService: session,
          preferences: AppPreferences(storage: Memory()),
          enforceNativeOnboarding: false,
        ),
      );
      await tester.pumpAndSettle();
      links.open(second);
      await tester.pumpAndSettle();
      expect(find.text('Open the incoming study?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(visiblePath(tester), '/v1/studies/$first');
      links.open(second);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open study'));
      await tester.pumpAndSettle();
      expect(visiblePath(tester), '/v1/studies/$second');
      NavigationService.pop();
      await tester.pumpAndSettle();
      expect(visiblePath(tester), '/v1/studies/$first');
      // Duplicate links do not stack another route or show another prompt.
      links.open(first);
      await tester.pumpAndSettle();
      expect(find.text('Open the incoming study?'), findsNothing);
      expect(NavigationService.navigatorKey.currentState!.canPop(), isFalse);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
