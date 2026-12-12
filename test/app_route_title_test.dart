@TestOn('vm')
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:certifications/app.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/services/client_telemetry_service.dart';
import 'package:certifications/domain/services/session_service.dart';

void main() {
  testWidgets('visible route title follows named push, pop and saved locale', (
    tester,
  ) async {
    final directory = Directory('.cache/route-title-test');
    if (directory.existsSync()) directory.deleteSync(recursive: true);
    directory.createSync(recursive: true);
    addTearDown(() => directory.deleteSync(recursive: true));
    final labels = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemChrome.setApplicationSwitcherDescription') {
            labels.add((call.arguments as Map)['label'] as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final preferences = AppPreferences(
      storage: LocalSourceAdapter(
        namespace: 'preferences',
        directory: directory,
      ),
    )..locale = const Locale('en');
    final session = SessionService(
      adapter: ApiAdapter(
        client: MockClient(
          (_) async =>
              http.Response('{"data":{"email":"fixture@example.test"}}', 200),
        ),
      ),
    );
    ClientTelemetryService.instance.attachClientForTest(
      MockClient((_) async => http.Response('', 202)),
      baseUrl: 'https://telemetry.fixture.invalid',
    );
    await tester.pumpWidget(
      App(
        initialRoute: '/v1/history',
        sessionService: session,
        preferences: preferences,
      ),
    );
    await tester.pumpAndSettle();
    expect(labels.last, 'Attempt history · Certifications');
    NavigationService.go('/v1/studies');
    await tester.pumpAndSettle();
    expect(labels.last, 'Studies · Certifications');
    NavigationService.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(labels.last, 'Attempt history · Certifications');
    await tester.runAsync(() => preferences.setLocale(const Locale('pt')));
    await tester.pumpAndSettle();
    expect(
      labels.last,
      '${const AppLocalizations(Locale('pt')).text('attemptHistory')} · Certifications',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
