import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/boarding/app_bar.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Memory extends LocalSourceAdapter {
  _Memory() : super(namespace: 'isolated-menu-check');
  dynamic saved;
  @override
  Future<void> upsert(String key, dynamic value) async {
    saved = value;
  }

  @override
  Future<T?> read<T>(String key) async => saved as T?;
}

Widget host(
  AppPreferences preferences, {
  bool private = true,
  SessionService? session,
  double scale = 1,
}) => ListenableBuilder(
  listenable: preferences,
  builder: (context, _) => MaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: preferences.themeMode,
    locale: preferences.locale ?? const Locale('en'),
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
    home: private
        ? WorkspaceSessionScope(
            session: session ?? SessionService.instance,
            child: const AuthenticatedShell(
              titleKey: 'workspaceDashboardNav',
              currentPath: '/v1/dashboard',
              child: Text('Body'),
            ),
          )
        : const Scaffold(
            appBar: BoardingAppBar(
              logoAsset: 'lib/presentation/assets/img/temp_logo.png',
              sessionAware: false,
            ),
            endDrawer: MobileSideMenu(sessionAware: false),
            body: Text('Public body'),
          ),
  ),
);
Future<void> openAccount(WidgetTester tester) async {
  if (find.byKey(const ValueKey('account-menu-button')).evaluate().isEmpty) {
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey('account-menu-button')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'one sidebar avatar owns identity and preferences; Escape and outside dismiss',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      final prefs = AppPreferences(storage: _Memory())
        ..themeMode = ThemeMode.light;
      final session = SessionService()
        ..email = 'qa@example.test'
        ..status = SessionStatus.authenticated;
      await t.pumpWidget(host(prefs, session: session));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('account-menu-button')), findsOneWidget);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.byTooltip('Appearance & language'), findsNothing);
      expect(find.byTooltip('Theme'), findsNothing);
      await openAccount(t);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(SwitchListTile), findsOneWidget);
      expect(find.text('qa@example.test'), findsNWidgets(2));
      expect(find.byType(SwitchListTile).hitTestable(), findsOneWidget);
      await t.tap(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      expect(prefs.themeMode, ThemeMode.dark);
      expect(
        find.byKey(const ValueKey('language-pt')).hitTestable(),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('language-pt')));
      await t.pumpAndSettle();
      expect(prefs.locale, const Locale('pt'));
      expect(find.byType(SwitchListTile), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsNothing);
      await openAccount(t);
      await t.tapAt(const Offset(1300, 100));
      await t.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsNothing);
      session.email = 'second@example.test';
      session.notifyListeners();
      await t.pumpAndSettle();
      expect(find.text('qa@example.test'), findsNothing);
      expect(find.text('second@example.test'), findsOneWidget);
    },
  );
  testWidgets(
    'native Back closes flyout before compact drawer; resize removes open flyout',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      final prefs = AppPreferences(storage: _Memory());
      await t.pumpWidget(host(prefs));
      await t.pumpAndSettle();
      await openAccount(t);
      t.view.physicalSize = const Size(800, 900);
      await t.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsNothing);
      expect(t.takeException(), isNull);
      await openAccount(t);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.byType(Drawer), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('account-menu-button')), findsNothing);
    },
  );
  for (final width in [320.0, 390.0, 800.0, 1099.0, 1100.0, 1440.0]) {
    testWidgets(
      'menus fit $width at large Thai text and expose one preference surface',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, 900);
        addTearDown(t.view.reset);
        final prefs = AppPreferences(storage: _Memory())
          ..locale = const Locale('th');
        await t.pumpWidget(host(prefs, scale: 1.5));
        await t.pumpAndSettle();
        if (width < 1100) {
          await t.tap(find.byTooltip('เมนู'));
          await t.pumpAndSettle();
        }
        await t.tap(find.byKey(const ValueKey('account-menu-button')));
        await t.pumpAndSettle();
        expect(find.byType(SwitchListTile), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        expect(t.takeException(), isNull);
        final bounds = t.getRect(find.byType(SwitchListTile));
        expect(bounds.left, greaterThanOrEqualTo(0));
        expect(bounds.right, lessThanOrEqualTo(width));
        expect(bounds.bottom, lessThanOrEqualTo(900));
        expect(
          find.byKey(const ValueKey('language-en')).hitTestable(),
          findsOneWidget,
        );
        await t.tap(find.byKey(const ValueKey('language-en')));
        await t.pumpAndSettle();
        expect(prefs.locale, const Locale('en'));
      },
    );
  }
  testWidgets(
    'public exposes separate desktop language/theme controls when wide and one right drawer when narrow',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      final prefs = AppPreferences(storage: _Memory());
      await t.pumpWidget(host(prefs, private: false));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('public-header-preferences')),
        findsNothing,
      );
      expect(find.byKey(AsodyaLanguageSelector.buttonKey), findsOneWidget);
      expect(find.byKey(AsodyaThemeToggle.buttonKey), findsOneWidget);
      expect(find.byTooltip('Menu'), findsNothing);
      await t.tap(find.byKey(AsodyaLanguageSelector.buttonKey));
      await t.pumpAndSettle();
      expect(find.byKey(AsodyaLanguageSelector.optionKey('en')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      t.view.physicalSize = const Size(320, 700);
      await t.pumpAndSettle();
      expect(find.byKey(AsodyaLanguageSelector.buttonKey), findsNothing);
      await t.tap(find.byTooltip('Menu'));
      await t.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        t.getRect(find.byKey(const ValueKey('public-side-drawer'))).right,
        320,
      );
      expect(find.byKey(AsodyaLanguageSelector.segmentedBarKey), findsOneWidget);
      expect(find.byKey(AsodyaThemeToggle.drawerRowKey), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byType(Drawer), findsNothing);
      await t.tap(find.byTooltip('Menu'));
      await t.pumpAndSettle();
      t.view.physicalSize = const Size(1440, 900);
      await t.pumpAndSettle();
      expect(find.byType(Drawer), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'keyboard opens avatar at first action and returns focus on Escape',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      await t.pumpWidget(host(AppPreferences(storage: _Memory())));
      await t.pumpAndSettle();
      final button = t.widget<TextButton>(
        find.byKey(const ValueKey('account-menu-button')),
      );
      button.focusNode!.requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsOneWidget);
      expect(
        t
            .widget<MenuItemButton>(
              find.widgetWithText(MenuItemButton, 'Profile'),
            )
            .focusNode!
            .hasFocus,
        isTrue,
      );
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(button.focusNode!.hasFocus, isTrue);
    },
  );
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('real flyout pointer toggles explicit $mode independently', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 900);
      addTearDown(t.view.reset);
      final prefs = AppPreferences(storage: _Memory())..themeMode = mode;
      await t.pumpWidget(host(prefs));
      await t.pumpAndSettle();
      await openAccount(t);
      expect(
        t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        mode == ThemeMode.dark,
      );
      expect(find.byType(SwitchListTile).hitTestable(), findsOneWidget);
      await t.tap(find.byType(SwitchListTile));
      await t.pumpAndSettle();
      expect(
        prefs.themeMode,
        mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
      );
      expect(
        t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        mode != ThemeMode.dark,
      );
    });
  }
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets(
      'system $brightness uses effective checked state and pointer choice',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(1440, 900);
        addTearDown(t.view.reset);
        t.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
        final prefs = AppPreferences(storage: _Memory());
        await t.pumpWidget(host(prefs));
        await t.pumpAndSettle();
        await openAccount(t);
        expect(
          t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          brightness == Brightness.dark,
        );
        expect(find.byType(SwitchListTile).hitTestable(), findsOneWidget);
        await t.tap(find.byType(SwitchListTile));
        await t.pumpAndSettle();
        expect(
          prefs.themeMode,
          brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
        );
      },
    );
  }
}
