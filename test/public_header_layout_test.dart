@TestOn('vm')
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/boarding/app_bar.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/material.dart';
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
  VoidCallback? overview,
  VoidCallback? about,
  VoidCallback? contact,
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
              sessionService: session,
              onLogin: login,
              onOverview: overview,
              onAbout: about,
              onContact: contact,
            ),
            endDrawer: MobileSideMenu(
              sessionService: session,
              onLogin: login,
              onOverview: overview,
              onAbout: about,
              onContact: contact,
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
  setUpAll(loadFonts);

  for (final signedIn in [false, true]) {
    for (final locale in ['en', 'pt', 'th']) {
      testWidgets(
        'Asodya v3 left-anchored canonical public tabs and calm right controls $locale signedIn=$signedIn',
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
              await t.pumpWidget(host(prefs: prefs, session: session));
              await t.pumpAndSettle();
              expect(find.byType(EndDrawerButton), findsNothing);
              expect(
                find.byKey(const ValueKey('public-menu-button')),
                findsNothing,
              );
              final brand = rect(t, 'public-header-brand'),
                  tabs = rect(t, 'public-header-tabs'),
                  right = rect(t, 'public-header-right');
              // Left-anchored canonical tabs sit immediately right of brand.
              expect(brand.right, lessThanOrEqualTo(tabs.left));
              expect(tabs.right + 8, lessThanOrEqualTo(right.left));
              expect(
                find.byKey(const ValueKey('public-nav-overview')),
                findsOneWidget,
              );
              expect(
                find.byKey(const ValueKey('public-nav-downloads')),
                findsOneWidget,
              );
              expect(
                find.byKey(const ValueKey('public-nav-about')),
                findsOneWidget,
              );
              expect(
                find.byKey(const ValueKey('public-nav-contact')),
                findsOneWidget,
              );
              if (signedIn) {
                expect(
                  find
                      .byKey(const ValueKey('account-menu-button'))
                      .hitTestable(),
                  findsOneWidget,
                );
              } else {
                expect(
                  find.byKey(const ValueKey('public-header-preferences')),
                  findsNothing,
                );
                final langSelector = t.getRect(
                  find.byKey(AsodyaLanguageSelector.buttonKey),
                );
                final themeToggle = t.getRect(
                  find.byKey(AsodyaThemeToggle.buttonKey),
                );
                final login = rect(t, 'public-header-login');
                expect(langSelector.right, lessThan(themeToggle.left));
                expect(themeToggle.right, lessThan(login.left));
                expect(login.right, closeTo(width - 20, 2));
              }
              expect(t.takeException(), isNull);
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
    'text scale switches cleanly between expanded v3 header and right drawer',
    (t) async {
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final prefs = AppPreferences(storage: _Memory())
        ..locale = const Locale('pt');
      final session = _Session(false);
      for (final (width, scale, expanded) in [
        (1023.0, 1.0, false),
        (1024.0, 1.0, true),
        (1280.0, 1.3, false),
        (1440.0, 1.3, true),
      ]) {
        t.view.physicalSize = Size(width, 900);
        await t.pumpWidget(host(prefs: prefs, session: session, scale: scale));
        await t.pumpAndSettle();
        if (expanded) {
          final tabs = rect(t, 'public-header-tabs'),
              right = rect(t, 'public-header-right');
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
        if (width < 1024) {
          await t.tap(find.byKey(const ValueKey('public-menu-button')));
          await t.pumpAndSettle();
        }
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

  testWidgets('canonical public header buttons fire callbacks cleanly', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1440, 900);
    addTearDown(t.view.reset);
    final prefs = AppPreferences(storage: _Memory());
    final session = _Session(false);
    var login = 0, overview = 0, about = 0, contact = 0;
    await t.pumpWidget(
      host(
        prefs: prefs,
        session: session,
        login: () => login++,
        overview: () => overview++,
        about: () => about++,
        contact: () => contact++,
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('public-nav-overview')));
    await t.tap(find.byKey(const ValueKey('public-nav-about')));
    await t.tap(find.byKey(const ValueKey('public-nav-contact')));
    await t.tap(find.byKey(const ValueKey('public-header-login')));
    await t.pumpAndSettle();
    expect(overview, 1);
    expect(about, 1);
    expect(contact, 1);
    expect(login, 1);
    // Separate Language selector and Theme toggle work calmly on desktop top bar.
    expect(find.byKey(const ValueKey('public-header-preferences')), findsNothing);
    expect(find.byKey(AsodyaLanguageSelector.buttonKey), findsOneWidget);
    expect(find.byKey(AsodyaThemeToggle.buttonKey), findsOneWidget);
    await t.tap(find.byKey(AsodyaLanguageSelector.buttonKey));
    await t.pumpAndSettle();
    await t.tap(find.byKey(AsodyaLanguageSelector.optionKey('pt')));
    await t.pumpAndSettle();
    expect(prefs.locale, const Locale('pt'));
    await t.tap(find.byKey(AsodyaThemeToggle.buttonKey));
    await t.pumpAndSettle();
    expect(prefs.themeMode, ThemeMode.dark);
  });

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
          expect(
            find.byWidgetPredicate(
              (w) => w is AsodyaLogo && w.app == AsodyaAppId.certifications,
            ),
            findsOneWidget,
          );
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
