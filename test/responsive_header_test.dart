@TestOn('vm')
library;

import 'dart:io';
import 'dart:convert';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/boarding/app_bar.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'design_system_test.dart' show loadFonts;

final testDirectory = Directory('.cache/responsive-shell-tests');
Widget headerApp({
  required String locale,
  required double scale,
  required bool workspace,
  ThemeMode mode = ThemeMode.light,
  SessionService? session,
  VoidCallback? onLogin,
}) {
  final preferences = AppPreferences(
    storage: LocalSourceAdapter(
      namespace: 'preferences',
      directory: testDirectory,
    ),
  )..locale = Locale(locale);
  return MaterialApp(
    navigatorKey: NavigationService.navigatorKey,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: mode,
    locale: Locale(locale),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      FallbackCupertinoLocalizationsDelegate(),
      FallbackMaterialLocalizationsDelegate(),
      DefaultWidgetsLocalizations.delegate,
      DefaultMaterialLocalizations.delegate,
    ],
    builder: (context, child) => AppPreferencesScope(
      preferences: preferences,
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
    home: workspace
        ? WorkspaceSessionScope(
            session: session ?? SessionService.instance,
            child: const AuthenticatedShell(
              titleKey: 'myStudiesTitle',
              currentPath: '/v1/studies',
              child: Center(child: Text('Workspace body')),
            ),
          )
        : Scaffold(
            endDrawer: MobileSideMenu(sessionAware: false, onLogin: onLogin),
            appBar: BoardingAppBar(
              logoAsset: 'lib/presentation/assets/img/temp_logo.png',
              sessionAware: false,
              onLogin: onLogin,
            ),
          ),
    onGenerateRoute: (settings) => MaterialPageRoute(
      settings: settings,
      builder: (_) => Scaffold(body: Text(settings.name!)),
    ),
  );
}

void main() {
  setUpAll(() async {
    await loadFonts();
    testDirectory.createSync(recursive: true);
  });
  tearDownAll(() {
    if (testDirectory.existsSync()) testDirectory.deleteSync(recursive: true);
  });
  for (final workspace in [false, true]) {
    for (final locale in ['en', 'pt', 'th']) {
      testWidgets(
        '${workspace ? 'workspace' : 'public'} $locale fits supported viewports and text scale',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          for (final mode in [ThemeMode.light, ThemeMode.dark]) {
            for (final scale in [1.0, 1.3]) {
              for (final width in [
                320.0,
                390.0,
                768.0,
                800.0,
                1024.0,
                1280.0,
                1440.0,
                1920.0,
              ]) {
                tester.view.physicalSize = Size(width, 900);
                await tester.pumpWidget(
                  headerApp(
                    locale: locale,
                    scale: scale,
                    workspace: workspace,
                    mode: mode,
                  ),
                );
                await tester.pumpAndSettle();
                expect(
                  tester.takeException(),
                  isNull,
                  reason: '$width/$scale/$mode',
                );
                expect(find.text('Certifications'), findsOneWidget);
                expect(find.text('Asodya Certifications'), findsNothing);
                expect(
                  find.byTooltip(
                    AppLocalizations(
                      Locale(locale),
                    ).text('appearanceAndLanguage'),
                  ),
                  findsNothing,
                );
              }
            }
          }
        },
      );
    }
  }
  testWidgets('public right drawer keeps its login action usable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 700);
    addTearDown(tester.view.reset);
    var logins = 0;
    await tester.pumpWidget(
      headerApp(
        locale: 'en',
        scale: 1.3,
        workspace: false,
        onLogin: () => logins++,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Find a quiz'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(logins, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'account shows real gateway email and ordinary workspace destinations',
    (tester) async {
      final session = SessionService(
        adapter: ApiAdapter(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'data': {'email': 'learner@example.test'},
              }),
              200,
            ),
          ),
        ),
      );
      await session.refresh();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        headerApp(locale: 'en', scale: 1, workspace: true, session: session),
      );
      await tester.pumpAndSettle();
      expect(find.text('My Studies'), findsWidgets);
      expect(find.text('Workspace body'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('account-menu-button')));
      await tester.pumpAndSettle();
      expect(find.text('learner@example.test'), findsNWidgets(2));
      expect(
        find.text(const AppLocalizations(Locale('en')).text('logout')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('sidebar-link-profile')), findsOneWidget);
      expect(find.byKey(const ValueKey('sidebar-link-support')), findsOneWidget);
      expect(find.text('About'), findsNothing);
    },
  );
}
