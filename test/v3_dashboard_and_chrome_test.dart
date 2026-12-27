@TestOn('vm')
library;

import 'dart:convert';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/routes.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/boarding/app_bar.dart';
import 'package:certifications/presentation/components/boarding/boarding_footer.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/presentation/components/workspace/shared_user_avatar.dart';
import 'package:certifications/presentation/components/workspace/workspace_content.dart';
import 'package:certifications/presentation/widgets/landing/landing_body.dart';
import 'package:certifications/presentation/widgets/landing/landing_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'design_system_test.dart' show loadFonts;

const _urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');

class _Memory extends LocalSourceAdapter {
  _Memory() : super(namespace: 'v3-chrome-tests');
  @override
  Future<T?> read<T>(String key) async => null;
  @override
  Future<void> upsert(String key, dynamic value) async {}
}

Widget _wrap(
  Widget child, {
  ThemeMode mode = ThemeMode.light,
  bool minimal3dMode = false,
  AppPreferences? prefs,
}) {
  final preferences = prefs ?? (AppPreferences(storage: _Memory()));
  return AppPreferencesScope(
    preferences: preferences,
    child: MaterialApp(
      theme: AppTheme.light(minimal3dMode: minimal3dMode),
      darkTheme: AppTheme.dark(minimal3dMode: minimal3dMode),
      themeMode: mode,
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        FallbackCupertinoLocalizationsDelegate(),
        FallbackMaterialLocalizationsDelegate(),
        DefaultWidgetsLocalizations.delegate,
        DefaultMaterialLocalizations.delegate,
      ],
      home: child,
    ),
  );
}

void main() {
  setUpAll(loadFonts);

  final launches = <String>[];
  setUp(() {
    launches.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_urlLauncherChannel, (call) async {
          if (call.method == 'launch') {
            final args = call.arguments as Map<Object?, Object?>;
            launches.add(args['url'] as String);
            return true;
          }
          return false;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_urlLauncherChannel, null);
  });

  test('overview route parses without requiring authentication', () {
    final route = CertificationsRoute.parse(Uri.parse('/overview'));
    expect(route.screen, CertificationsScreen.overview);
    expect(route.requiresAuth, isFalse);
  });

  testWidgets('canonical public top bar wires About and Contact URLs', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          appBar: BoardingAppBar(sessionAware: false),
          endDrawer: MobileSideMenu(sessionAware: false),
          body: SizedBox(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);
    expect(find.text('About'), findsOneWidget);
    expect(find.text('Contact'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Asodya Certifications'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is AsodyaLogo && w.app == AsodyaAppId.certifications,
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('public-nav-about')));
    await tester.tap(find.byKey(const ValueKey('public-nav-contact')));
    await tester.pumpAndSettle();
    expect(launches, ['https://asodya.com/about', 'https://supports.asodya.com']);
  });

  testWidgets('canonical OverviewScreen switches Features and Workflow tabs', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 1200);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const OverviewScreen()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('overview-tab-features')), findsOneWidget);
    expect(find.byKey(const ValueKey('overview-tab-workflow')), findsOneWidget);
    expect(find.byKey(const Key('card-lpCardFiles')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('overview-tab-workflow')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('card-lpCardFiles')), findsNothing);
    expect(find.byType(StepsSection), findsOneWidget);
    expect(
      find.text(const AppLocalizations(Locale('en')).text('lpStepFiles')),
      findsOneWidget,
    );
  });

  testWidgets('canonical BoardingFooter wires all 5 links and Rule 29 build', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const Scaffold(body: BoardingFooter())));
    await tester.pumpAndSettle();

    expect(find.text('Certifications'), findsOneWidget);
    expect(find.text('Asodya Certifications'), findsNothing);
    expect(find.byKey(const Key('footer-build')), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is AsodyaLogo && w.app == AsodyaAppId.certifications,
      ),
      findsOneWidget,
    );

    for (final key in const [
      'footer-privacy',
      'footer-terms',
      'footer-consent',
      'footer-support',
      'footer-about',
    ]) {
      await tester.tap(find.byKey(ValueKey(key)));
    }
    await tester.pumpAndSettle();

    expect(launches, [
      'https://asodya.com/privacy-policy',
      'https://asodya.com/terms-of-service',
      'https://asodya.com/consent',
      'https://supports.asodya.com?app=certifications',
      'https://asodya.com/about',
    ]);
  });

  testWidgets(
    'authenticated sidebar wires Profile and Support URLs, Rule 29 version, and 0px accent edge',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);

      final session = SessionService()
        ..status = SessionStatus.authenticated
        ..email = 'engineer@asodya.test'
        ..userUuidId = '11111111-2222-3333-4444-555555555555';

      await tester.pumpWidget(
        _wrap(
          WorkspaceSessionScope(
            session: session,
            child: const AuthenticatedShell(
              titleKey: 'workspaceDashboardNav',
              currentPath: '/v1/dashboard',
              child: Text('Dashboard Content'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Sidebar version stamp (Rule 29) and locked logo in workspace top bar.
      expect(find.byKey(const ValueKey('sidebar-version-label')), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is AsodyaLogo && w.app == AsodyaAppId.certifications,
        ),
        findsOneWidget,
      );

      // Selected nav row uses asymmetric 0px left accent stripe radius.
      final selectedClip = tester.widget<ClipRRect>(
        find
            .descendant(
              of: find.byKey(const ValueKey('workspace-desktop-sidebar')),
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      expect(
        selectedClip.borderRadius,
        AsodyaRadius.forAccentEdge(
          AsodyaAccentEdge.left,
          baseRadius: AsodyaRadius.control,
        ),
      );

      // Profile and Support external links match ASB.FINAL URLs.
      await tester.tap(find.byKey(const ValueKey('sidebar-link-profile')));
      await tester.tap(find.byKey(const ValueKey('sidebar-link-support')));
      await tester.pumpAndSettle();
      expect(launches, [
        'https://profile.asodya.com',
        'https://supports.asodya.com?app=certifications',
      ]);
    },
  );

  test('SessionService parses user_uuid_id and computes shared avatar URI', () async {
    const uuid = '99999999-8888-7777-6666-555555555555';
    final session = SessionService(
      adapter: ApiAdapter(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'data': {
                'email': 'avatar@asodya.test',
                'user_uuid_id': uuid,
                'display_name': 'Ada',
              },
            }),
            200,
          ),
        ),
      ),
    );
    expect(await session.refresh(), SessionStatus.authenticated);
    expect(session.userUuidId, uuid);
    expect(session.displayName, 'Ada');
    expect(session.avatarUri, app_settings.userAvatarUri(uuid));
    expect(session.avatarUri!.path, '/user/avatar/v1/$uuid');
  });

  testWidgets('SharedUserAvatar uses /user/avatar/v1/{uuid} when present', (
    tester,
  ) async {
    const uuid = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';
    final session = SessionService()
      ..status = SessionStatus.authenticated
      ..email = 'ada@asodya.test'
      ..userUuidId = uuid;

    await tester.pumpWidget(
      _wrap(Scaffold(body: SharedUserAvatar(session: session))),
    );
    await tester.pump();
    final imageFinder = find.byKey(const ValueKey('shared-user-avatar-$uuid'));
    expect(imageFinder, findsOneWidget);
    final image = tester.widget<Image>(imageFinder);
    expect(
      (image.image as NetworkImage).url,
      endsWith('/user/avatar/v1/$uuid'),
    );
  });

  testWidgets('WorkspaceMessage renders Cyber 3D AsodyaEmptyState', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Scaffold(
          body: WorkspaceMessage(
            icon: Icons.folder_outlined,
            title: 'No studies yet',
            body: 'Upload your first file to create a grounded quiz.',
            visualState: AsodyaVisualState.emptyProjects,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(AsodyaEmptyState), findsOneWidget);
    expect(find.text('No studies yet'), findsOneWidget);
  });

  testWidgets(
    'desktop workspace keeps top bar minimal and places theme/language inside sidebar account panel',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);

      final prefs = AppPreferences(storage: _Memory());
      final session = SessionService()
        ..status = SessionStatus.authenticated
        ..email = 'engineer@asodya.test';

      await tester.pumpWidget(
        _wrap(
          WorkspaceSessionScope(
            session: session,
            child: const AuthenticatedShell(
              titleKey: 'workspaceDashboardNav',
              currentPath: '/v1/dashboard',
              child: Text('Body'),
            ),
          ),
          prefs: prefs,
        ),
      );
      await tester.pumpAndSettle();

      // Desktop workspace top bar is minimal (no Language/Theme/Burger chrome).
      expect(find.byKey(AsodyaLanguageSelector.buttonKey), findsNothing);
      expect(find.byKey(AsodyaThemeToggle.buttonKey), findsNothing);
      expect(find.byKey(const ValueKey('workspace-menu-button')), findsNothing);
      expect(
        tester.getSize(find.byType(WorkspaceAppBar)).height,
        AsodyaSpacing.workspaceDesktopTopBarHeight,
      );

      // Sidebar bottom-left account panel owns Theme and Language controls.
      await tester.tap(find.byKey(const ValueKey('account-menu-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(prefs.themeMode, ThemeMode.dark);

      await tester.tap(find.byKey(const ValueKey('language-pt')));
      await tester.pumpAndSettle();
      expect(prefs.locale, const Locale('pt'));
    },
  );

  for (final size in const [
    Size(390, 844),
    Size(768, 1024),
    Size(1440, 900),
  ]) {
    testWidgets(
      'AS3.CHROME.MATRIX.01 public & workspace chrome matrix at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);

        final prefs = AppPreferences(storage: _Memory());
        final session = SessionService()
          ..status = SessionStatus.authenticated
          ..email = 'matrix@asodya.test';

        // 1. Public LandingScaffold
        await tester.pumpWidget(
          _wrap(const LandingScaffold(child: SizedBox(height: 120)), prefs: prefs),
        );
        await tester.pumpAndSettle();

        final bool isDesktop = AsodyaSpacing.isDesktop(size.width);
        expect(
          tester.getSize(find.byType(BoardingAppBar)).height,
          isDesktop
              ? AsodyaSpacing.publicDesktopTopBarHeight
              : AsodyaSpacing.mobileHeaderHeight,
        );
        if (isDesktop) {
          expect(find.byKey(const ValueKey('public-menu-button')), findsNothing);
          expect(find.byKey(AsodyaLanguageSelector.buttonKey), findsOneWidget);
          expect(find.byKey(AsodyaThemeToggle.buttonKey), findsOneWidget);
        } else {
          expect(
            find.byKey(const ValueKey('public-menu-button')),
            findsOneWidget,
          );
          expect(find.byKey(AsodyaLanguageSelector.buttonKey), findsNothing);
          expect(find.byKey(AsodyaThemeToggle.buttonKey), findsNothing);
          await tester.tap(find.byKey(const ValueKey('public-menu-button')));
          await tester.pumpAndSettle();
          final drawerRect = tester.getRect(
            find.byKey(const ValueKey('public-side-drawer')),
          );
          expect(drawerRect.width, AsodyaSpacing.drawerWidthFor(size.width));
          expect(drawerRect.right, closeTo(size.width, 0.5));
          expect(
            find.byKey(const ValueKey('public-drawer-version-label')),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);

        // 2. Workspace AuthenticatedShell
        await tester.pumpWidget(
          _wrap(
            WorkspaceSessionScope(
              session: session,
              child: const AuthenticatedShell(
                titleKey: 'workspaceDashboardNav',
                currentPath: '/v1/dashboard',
                child: Text('Body'),
              ),
            ),
            prefs: prefs,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getSize(find.byType(WorkspaceAppBar)).height,
          AsodyaSpacing.workspaceDesktopTopBarHeight,
        );
        if (isDesktop) {
          expect(
            find.byKey(const ValueKey('workspace-desktop-sidebar')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('workspace-menu-button')),
            findsNothing,
          );
        } else {
          expect(
            find.byKey(const ValueKey('workspace-desktop-sidebar')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('workspace-menu-button')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const ValueKey('workspace-menu-button')));
          await tester.pumpAndSettle();
          final drawerRect = tester.getRect(
            find.byKey(const ValueKey('workspace-side-drawer')),
          );
          expect(drawerRect.width, AsodyaSpacing.drawerWidthFor(size.width));
          expect(drawerRect.right, closeTo(size.width, 0.5));
          expect(
            find.byKey(const ValueKey('workspace-drawer-close')),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
