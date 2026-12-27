@TestOn('vm')
library;

import 'dart:convert';
import 'package:certifications/app.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/domain/services/client_telemetry_service.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Memory extends LocalSourceAdapter {
  _Memory() : super(namespace: 'nested-back-private-fixture');
  @override
  Future<T?> read<T>(String key) async => null;
  @override
  Future<void> upsert(String key, dynamic value) async {}
}

Future<Object?> engineMessage(
  WidgetTester tester,
  String channel,
  String method, {
  Map<String, Object?>? arguments,
}) async {
  final MethodCodec codec = channel == 'flutter/navigation'
      ? const JSONMethodCodec()
      : const StandardMethodCodec();
  final response = await tester.binding.defaultBinaryMessenger
      .handlePlatformMessage(
        channel,
        codec.encodeMethodCall(MethodCall(method, arguments)),
        null,
      );
  return response == null ? null : codec.decodeEnvelope(response);
}

Future<void> systemBack(
  WidgetTester tester, {
  double? gestureY,
  required List<bool> frameworkHandlesBack,
}) async {
  expect(
    frameworkHandlesBack.last,
    true,
    reason: 'Android must register framework Back before it can dispatch it',
  );
  if (gestureY == null) {
    await engineMessage(tester, 'flutter/navigation', 'popRoute');
  } else {
    await engineMessage(
      tester,
      'flutter/backgesture',
      'startBackGesture',
      arguments: {
        'touchOffset': [0.0, gestureY],
        'progress': 0.0,
        'swipeEdge': 0,
      },
    );
    await engineMessage(
      tester,
      'flutter/backgesture',
      'updateBackGestureProgress',
      arguments: {
        'touchOffset': [150.0, gestureY],
        'progress': .7,
        'swipeEdge': 0,
      },
    );
    await engineMessage(tester, 'flutter/backgesture', 'commitBackGesture');
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'shipped Android navigator consumes nested Back in order and Logout clears session',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final semantics = tester.ensureSemantics();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1280);
      tester.view.systemGestureInsets = const FakeViewPadding(
        left: 24,
        right: 24,
      );
      addTearDown(tester.view.reset);
      final handlesBack = <bool>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
            handlesBack.add(call.arguments as bool);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      FlutterSecureStorage.setMockInitialValues({
        'certifications.installed_session.v1': jsonEncode({
          'session_id': 'isolated-test',
          'csrf_token': 'isolated-test',
        }),
      });
      await NativeAuthService.instance.initialize();
      var logoutRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/user/info/v1/') {
          return http.Response(
            '{"data":{"email":"learner@example.test"}}',
            200,
          );
        }
        if (request.url.path == '/user/sync/v1/log-out') {
          logoutRequests++;
          return http.Response('{}', 200);
        }
        return http.Response('{"error":"isolated_unavailable"}', 503);
      });
      ClientTelemetryService.instance.attachClientForTest(
        client,
        baseUrl: 'https://telemetry.fixture.invalid',
      );
      await http.runWithClient(() async {
        await tester.pumpWidget(
          App(
            initialRoute: '/',
            preferences: AppPreferences(storage: _Memory())
              ..locale = const Locale('en'),
          ),
        );
        await tester.pumpAndSettle();
        expect(SessionService.instance.status, SessionStatus.authenticated);
        final shell = find.byType(AuthenticatedShell);
        ModalRoute<dynamic> route() => ModalRoute.of(tester.element(shell))!;
        ScaffoldState scaffold() => tester.state(
          find.descendant(of: shell, matching: find.byType(Scaffold)).first,
        );
        expect(route().settings.name, '/v1/dashboard');
        expect(NavigationService.navigatorKey.currentState!.canPop(), false);
        expect(handlesBack.last, false);

        Future<void> openNested() async {
          if (!scaffold().isEndDrawerOpen) {
            await tester.tap(find.byTooltip('Menu'));
            await tester.pumpAndSettle();
          }
          await tester.tap(find.byKey(const ValueKey('account-menu-button')));
          await tester.pumpAndSettle();
          expect(find.byType(SwitchListTile), findsOneWidget);
          final accessibleLabels = tester.semantics
              .simulatedAccessibilityTraversal()
              .map((node) => node.getSemanticsData().label)
              .join('\n');
          expect(accessibleLabels, contains('Profile'));
          expect(accessibleLabels, contains('Support'));
          expect(accessibleLabels, contains('Logout'));
          expect(
            find.widgetWithText(MenuItemButton, 'Logout').hitTestable(),
            findsOneWidget,
          );
          expect(scaffold().isEndDrawerOpen, true);
          expect(route().willHandlePopInternally, true);
          // Android predictive Back must not be vetoed by a global PopScope.
          expect(route().popDisposition, isNot(RoutePopDisposition.doNotPop));
          expect(NavigationService.navigatorKey.currentState!.canPop(), true);
          expect(handlesBack.last, true);
        }

        // Drawer-only Back must register too; do not rely on opening the avatar.
        await tester.tap(find.byTooltip('Menu'));
        await tester.pumpAndSettle();
        expect(handlesBack.last, true);
        await systemBack(tester, frameworkHandlesBack: handlesBack);
        expect(scaffold().isEndDrawerOpen, false);
        expect(route().settings.name, '/v1/dashboard');
        expect(handlesBack.last, false);

        for (final gestureY in <double?>[null, 900, 600]) {
          await openNested();

          if (gestureY != null) {
            final touch = await tester.startGesture(Offset(1, gestureY));
            await tester.pump();
            expect(find.byType(SwitchListTile), findsOneWidget);
            await touch.cancel();
          }
          await systemBack(
            tester,
            gestureY: gestureY,
            frameworkHandlesBack: handlesBack,
          );

          expect(find.byType(SwitchListTile), findsNothing);
          expect(scaffold().isEndDrawerOpen, true);
          expect(route().settings.name, '/v1/dashboard');
          expect(NavigationService.navigatorKey.currentState!.canPop(), true);
          expect(handlesBack.last, true);

          await systemBack(
            tester,
            gestureY: gestureY,
            frameworkHandlesBack: handlesBack,
          );

          expect(scaffold().isEndDrawerOpen, false);
          expect(route().settings.name, '/v1/dashboard');
          expect(NavigationService.navigatorKey.currentState!.canPop(), false);
          expect(handlesBack.last, false);
          expect(SessionService.instance.status, SessionStatus.authenticated);
        }
        // Outside dismissal and Escape remove only the menu's history entry.
        await openNested();
        await tester.tapAt(const Offset(100, 100));
        await tester.pumpAndSettle();
        expect(scaffold().isEndDrawerOpen, true);
        await systemBack(tester, frameworkHandlesBack: handlesBack);
        expect(scaffold().isEndDrawerOpen, false);
        await openNested();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(scaffold().isEndDrawerOpen, true);
        await systemBack(tester, frameworkHandlesBack: handlesBack);
        expect(scaffold().isEndDrawerOpen, false);

        // Use the real default Logout callback, native credential store and router.
        await openNested();
        await tester.tap(find.widgetWithText(MenuItemButton, 'Logout'));
        await tester.pumpAndSettle();
        expect(logoutRequests, 1);
        expect(NativeAuthService.instance.signedIn, false);
        expect(SessionService.instance.status, SessionStatus.anonymous);
        expect(SessionService.instance.email, isNull);
        expect(
          await const FlutterSecureStorage().read(
            key: 'certifications.installed_session.v1',
          ),
          isNull,
        );
        expect(find.byKey(const ValueKey('account-menu-button')), findsNothing);
        expect(find.byType(SwitchListTile), findsNothing);
        expect(find.text('Log in'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
      semantics.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
