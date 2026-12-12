@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/boarding/app_bar.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'design_system_test.dart' show loadFonts;

class _Memory extends LocalSourceAdapter {
  _Memory() : super(namespace: 'public-header-layout');
  @override
  Future<void> upsert(String key, dynamic value) async {}
}

class _Session extends SessionService {
  _Session(bool authenticated) {
    status = authenticated
        ? SessionStatus.authenticated
        : SessionStatus.anonymous;
    email = authenticated ? 'public-header@example.test' : null;
  }
  @override
  Future<SessionStatus> refresh() async => status;
}

Widget host({
  required AppPreferences prefs,
  required SessionService session,
  double scale = 1,
  TargetPlatform platform = TargetPlatform.linux,
  bool workspace = false,
  bool detail = false,
  VoidCallback? login,
  VoidCallback? signup,
  ValueChanged<String>? section,
}) => ListenableBuilder(
  listenable: prefs,
  builder: (_, __) => MaterialApp(
    navigatorKey: NavigationService.navigatorKey,
    theme: AppTheme.light().copyWith(platform: platform),
    darkTheme: AppTheme.dark().copyWith(platform: platform),
    themeMode: prefs.themeMode,
    locale: prefs.locale ?? const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      FallbackCupertinoLocalizationsDelegate(),
      FallbackMaterialLocalizationsDelegate(),
      DefaultWidgetsLocalizations.delegate,
      DefaultMaterialLocalizations.delegate,
    ],
    builder: (context, child) => AppPreferencesScope(
      preferences: prefs,
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
    home: workspace
        ? WorkspaceSessionScope(
            session: session,
            child: AuthenticatedShell(
              titleKey: 'workspaceDashboardNav',
              currentPath: '/v1/dashboard',
              backPath: detail ? '/v1/studies' : null,
              child: const Text('Body'),
            ),
          )
        : Scaffold(
            appBar: BoardingAppBar(
              logoAsset: 'lib/presentation/assets/img/temp_logo.png',
              sessionService: session,
              onLogin: login,
              onSignUp: signup,
              onSection: section,
            ),
            endDrawer: MobileSideMenu(
              sessionService: session,
              onLogin: login,
              onSignUp: signup,
              onSection: section,
            ),
            body: const Text('Public body'),
          ),
    onGenerateRoute: (settings) => MaterialPageRoute(
      settings: settings,
      builder: (_) => Scaffold(body: Text('ROUTE ${settings.name}')),
    ),
  ),
);
Rect rect(WidgetTester t, String key) => t.getRect(find.byKey(ValueKey(key)));
void main() {
  final coordinates = <Map<String, dynamic>>[];
  setUpAll(loadFonts);
  tearDownAll(() {
    Directory('.cache').createSync(recursive: true);
    File('.cache/header-layout-coordinates.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(coordinates),
    );
  });
  for (final signedIn in [false, true]) {
    for (final locale in ['en', 'pt', 'th']) {
      testWidgets(
        'viewport-centered public tabs and final action order $locale signedIn=$signedIn',
        (t) async {
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final prefs = AppPreferences(storage: _Memory())
            ..locale = Locale(locale);
          final session = _Session(signedIn);
          for (final width in [1280.0, 1440.0, 1920.0]) {
            for (final mode in [ThemeMode.light, ThemeMode.dark]) {
              prefs.themeMode = mode;
              t.view.physicalSize = Size(width, 900);
              await t.pumpWidget(
                host(prefs: prefs, session: session, section: (_) {}),
              );
              await t.pumpAndSettle();
              expect(find.byType(EndDrawerButton), findsNothing);
              expect(
                find.byKey(const ValueKey('public-menu-button')),
                findsNothing,
              );
              final brand = rect(t, 'public-header-brand'),
                  tabs = rect(t, 'public-header-tabs'),
                  right = rect(t, 'public-header-right');
              expect(tabs.center.dx, closeTo(width / 2, .5));
              expect(brand.right + 8, lessThanOrEqualTo(tabs.left));
              expect(tabs.right + 8, lessThanOrEqualTo(right.left));
              final language = t.getRect(
                find.byKey(const ValueKey('language-th')).hitTestable(),
              );
              final theme = rect(t, 'public-header-theme');
              expect(language.right, lessThanOrEqualTo(theme.left));
              if (signedIn) {
                expect(find.text('Overview'), findsNothing);
                expect(
                  find.text(
                    locale == 'pt'
                        ? 'Painel'
                        : locale == 'th'
                        ? 'แดชบอร์ด'
                        : 'Dashboard',
                  ),
                  findsNothing,
                );
                expect(
                  theme.right,
                  lessThanOrEqualTo(
                    t
                        .getRect(
                          find
                              .byKey(const ValueKey('account-menu-button'))
                              .hitTestable(),
                        )
                        .left,
                  ),
                );
              } else {
                final signup = rect(t, 'public-header-signup'),
                    login = rect(t, 'public-header-login');
                expect(theme.right, lessThan(signup.left));
                expect(signup.right, lessThanOrEqualTo(login.left));
                expect(login.right, closeTo(width - 16, .5));
                if (locale == 'pt') {
                  expect(find.text('Cadastre-se'), findsOneWidget);
                }
              }
              expect(t.takeException(), isNull);
              coordinates.add({
                'width': width,
                'locale': locale,
                'signedIn': signedIn,
                'theme': mode.name,
                'tabs_center_x': tabs.center.dx,
                'brand_right': brand.right,
                'tabs_left': tabs.left,
                'tabs_right': tabs.right,
                'right_group_left': right.left,
                'language_right': language.right,
                'theme_left': theme.left,
              });
            }
          }
          await t.pumpWidget(const SizedBox());
          prefs.dispose();
          session.dispose();
        },
      );
    }
  }
  testWidgets(
    'text scale preserves centered expanded header and narrow right drawer',
    (t) async {
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final prefs = AppPreferences(storage: _Memory())
        ..locale = const Locale('pt');
      final session = _Session(false);
      for (final (width, scale, expanded) in [
        (1280.0, 1.3, false),
        (1440.0, 1.3, false),
        (1920.0, 1.3, true),
        (1279.0, 1.0, false),
        (1280.0, 1.0, true),
      ]) {
        t.view.physicalSize = Size(width, 900);
        await t.pumpWidget(
          host(prefs: prefs, session: session, scale: scale, section: (_) {}),
        );
        await t.pumpAndSettle();
        if (expanded) {
          final tabs = rect(t, 'public-header-tabs'),
              right = rect(t, 'public-header-right');
          expect(tabs.center.dx, closeTo(width / 2, .5));
          expect(tabs.right + 8, lessThanOrEqualTo(right.left));
        } else {
          expect(
            find.byKey(const ValueKey('public-menu-button')),
            findsOneWidget,
          );
          await t.tap(find.byKey(const ValueKey('public-menu-button')));
          await t.pumpAndSettle();
          expect(
            t.getRect(find.byKey(const ValueKey('public-side-drawer'))).right,
            closeTo(width, .5),
          );
          NavigationService.navigatorKey.currentState!.pop();
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull);
      }
    },
  );
  testWidgets(
    'public avatar owns the only Dashboard entry, including compact actual navigation',
    (t) async {
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final prefs = AppPreferences(storage: _Memory());
      final session = _Session(true);
      for (final width in [1440.0, 600.0]) {
        t.view.physicalSize = Size(width, 900);
        await t.pumpWidget(host(prefs: prefs, session: session));
        await t.pumpAndSettle();
        if (width < 1280) {
          await t.tap(find.byKey(const ValueKey('public-menu-button')));
          await t.pumpAndSettle();
        }
        expect(find.text('Overview'), findsNothing);
        expect(find.text('Dashboard'), findsNothing);
        await t.tap(
          find.byKey(const ValueKey('account-menu-button')).hitTestable(),
        );
        await t.pumpAndSettle();
        expect(find.text('Dashboard'), findsOneWidget);
        expect(
          find.text('public-header@example.test').hitTestable(),
          findsWidgets,
        );
        await t.tap(find.text('Dashboard'));
        await t.pumpAndSettle();
        expect(find.text('ROUTE /v1/dashboard'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        await t.pump();
      }
    },
  );
  testWidgets(
    'expanded action pointer and keyboard sequence follows final visual order',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      final prefs = AppPreferences(storage: _Memory());
      final session = _Session(false);
      var login = 0, signup = 0;
      final sections = <String>[];
      await t.pumpWidget(
        host(
          prefs: prefs,
          session: session,
          login: () => login++,
          signup: () => signup++,
          section: sections.add,
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('public-header-signup')));
      await t.tap(find.byKey(const ValueKey('public-header-login')));
      await t.tap(find.text('Features'));
      await t.pumpAndSettle();
      expect(login, 1);
      expect(signup, 1);
      expect(sections, ['features']);
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump();
      final seen = <String>[];
      for (var i = 0; i < 16; i++) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pump();
        final c = FocusManager.instance.primaryFocus?.context;
        Widget? w =
            c?.findAncestorWidgetOfExactType<TextButton>() ??
            c?.findAncestorWidgetOfExactType<FilledButton>() ??
            c?.findAncestorWidgetOfExactType<IconButton>();
        final k = w?.key;
        if (k is ValueKey<String> && !seen.contains(k.value)) seen.add(k.value);
      }
      final right = [
        'language-en',
        'language-pt',
        'language-th',
        'public-header-theme',
        'public-header-signup',
        'public-header-login',
      ];
      expect(seen.where(right.contains).toList(), right);
    },
  );
  for (final platform in [
    TargetPlatform.iOS,
    TargetPlatform.macOS,
    TargetPlatform.linux,
  ]) {
    testWidgets('workspace brand explicitly leading under $platform defaults', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final prefs = AppPreferences(storage: _Memory());
      final session = _Session(true);
      for (final width in [800.0, 1440.0]) {
        for (final detail in [false, true]) {
          t.view.physicalSize = Size(width, 900);
          await t.pumpWidget(
            host(
              prefs: prefs,
              session: session,
              workspace: true,
              platform: platform,
              detail: detail,
            ),
          );
          await t.pumpAndSettle();
          final brand = t.getRect(
            find.byKey(const ValueKey('workspace-brand')),
          );
          expect(brand.left, lessThan(100));
          final bar = t.widget<AppBar>(find.byType(AppBar));
          expect(bar.centerTitle, isFalse);
          if (detail) {
            expect(find.byTooltip('Back'), findsOneWidget);
            expect(
              brand.left,
              greaterThanOrEqualTo(t.getRect(find.byTooltip('Back')).right),
            );
          }
          expect(t.takeException(), isNull);
        }
      }
    });
  }
}
