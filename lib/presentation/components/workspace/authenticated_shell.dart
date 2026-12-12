import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/routes.dart';
import 'package:certifications/presentation/components/preferences/app_preferences_controls.dart';

class WorkspaceSessionScope extends InheritedNotifier<SessionService> {
  const WorkspaceSessionScope({
    super.key,
    required SessionService session,
    required super.child,
  }) : super(notifier: session);
  static SessionService of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<WorkspaceSessionScope>()
          ?.notifier ??
      SessionService.instance;
}

class WorkspaceShellScope extends InheritedWidget {
  const WorkspaceShellScope({super.key, required super.child});
  static bool contains(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WorkspaceShellScope>() != null;
  @override
  bool updateShouldNotify(WorkspaceShellScope oldWidget) => false;
}

/// Common authenticated chrome. Route content supplies its own responsive body.
class AuthenticatedShell extends StatelessWidget {
  const AuthenticatedShell({
    super.key,
    required this.titleKey,
    required this.currentPath,
    required this.child,
    this.actions = const [],
    this.backPath,
  });
  final String titleKey;
  final String currentPath;
  final Widget child;
  final List<Widget> actions;
  final String? backPath;

  static const destinations = <(String, String, IconData)>[
    ('/v1/dashboard', 'workspaceDashboardNav', Icons.dashboard_outlined),
    ('/v1/studies', 'workspaceStudiesNav', Icons.folder_outlined),
    ('/v1/history', 'attemptHistory', Icons.history),
    ('/v1/certificates', 'certificates', Icons.workspace_premium_outlined),
    ('/v1/catalog', 'workspaceCatalog', Icons.search),
  ];

  static String? selectedSection(String path) {
    final screen = CertificationsRoute.parse(Uri.parse(path)).screen;
    return switch (screen) {
      CertificationsScreen.dashboard => '/v1/dashboard',
      CertificationsScreen.studies ||
      CertificationsScreen.studyNew ||
      CertificationsScreen.studyDetail ||
      CertificationsScreen.studyQuestions ||
      CertificationsScreen.generation ||
      CertificationsScreen.ownedQuizStatistics => '/v1/studies',
      CertificationsScreen.history ||
      CertificationsScreen.attempt ||
      CertificationsScreen.attemptResults => '/v1/history',
      CertificationsScreen.catalog ||
      CertificationsScreen.quizDetail ||
      CertificationsScreen.publicQuizStatistics => '/v1/catalog',
      CertificationsScreen.certificates ||
      CertificationsScreen.certificate => '/v1/certificates',
      _ => null,
    };
  }

  Widget _navigation(BuildContext context, {bool drawer = false}) => ListView(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
    children: [
      for (final destination in destinations)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            selected: selectedSection(currentPath) == destination.$1,
            leading: Icon(destination.$3),
            title: Text(context.tr(destination.$2)),
            onTap: () {
              if (drawer) Navigator.of(context).pop();
              NavigationService.go(destination.$1);
            },
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => WorkspaceShellScope(
    child: LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 1100;
        return Scaffold(
          appBar: WorkspaceAppBar(
            backPath: backPath,
            actions: actions,
            showMenu: !wide,
            expandedActions: bounds.maxWidth >= 720,
          ),
          drawer: wide
              ? null
              : Drawer(
                  child: SafeArea(
                    child: Column(
                      children: [
                        Expanded(child: _navigation(context, drawer: true)),
                        WorkspacePreferences(),
                      ],
                    ),
                  ),
                ),
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide)
                  SizedBox(
                    width: 240,
                    child: Column(
                      children: [
                        Expanded(child: _navigation(context)),
                        WorkspacePreferences(),
                      ],
                    ),
                  ),
                if (wide) const VerticalDivider(width: 1),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
                        child: Text(
                          context.tr(titleKey),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      if (bounds.maxWidth < 720 && actions.isNotEmpty)
                        Wrap(children: actions),
                      Expanded(child: child),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class WorkspaceAccountMenu extends StatelessWidget {
  const WorkspaceAccountMenu({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: WorkspaceSessionScope.of(context),
    builder: (context, _) => PopupMenuButton<String>(
      tooltip: context.tr('workspaceAccount'),
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (value) {
        if (value == 'logout') defaultLogout();
        if (value == 'plans') {
          if (kIsWeb) {
            NavigationService.go('/plans');
          } else {
            redirectToUrl(
              Uri.parse(
                app_settings.currentAppUrl,
              ).resolve('/plans').toString(),
            );
          }
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Text(
            WorkspaceSessionScope.of(context).email ??
                context.tr('unavailable'),
          ),
        ),
        PopupMenuItem(value: 'plans', child: Text(context.tr('plans'))),
        const PopupMenuDivider(),
        PopupMenuItem(value: 'logout', child: Text(context.tr('logout'))),
      ],
    ),
  );
}

class WorkspacePreferences extends StatelessWidget {
  const WorkspacePreferences({super.key});
  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesScope.of(context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final locale in AppLocalizations.supportedLocales)
            TextButton(
              onPressed: () => preferences.setLocale(locale),
              child: Text(locale.languageCode.toUpperCase()),
            ),
          IconButton(
            tooltip: context.tr('theme'),
            icon: const Icon(Icons.brightness_6_outlined),
            onPressed: () => preferences.setTheme(
              Theme.of(context).brightness == Brightness.dark
                  ? ThemeMode.light
                  : ThemeMode.dark,
            ),
          ),
        ],
      ),
    );
  }
}

/// Used by the canonical shell and compatibility hosts; no marketing/support.
class WorkspaceAppBar extends StatelessWidget implements PreferredSizeWidget {
  const WorkspaceAppBar({
    super.key,
    this.backPath,
    this.actions = const [],
    this.showMenu = true,
    this.expandedActions = true,
    this.sectionTitle,
  });
  final String? backPath;
  final List<Widget> actions;
  final bool showMenu, expandedActions;
  final String? sectionTitle;
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesScope.of(context);
    return AppBar(
      automaticallyImplyLeading: false,
      leading: backPath == null
          ? null
          : IconButton(
              tooltip: context.tr('back'),
              icon: const Icon(Icons.arrow_back),
              onPressed: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  NavigationService.go(backPath!, replace: true);
                }
              },
            ),
      title: InkWell(
        onTap: () => NavigationService.go('/v1/dashboard'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: kIsWeb
                  ? Image.network(
                      Uri.base
                          .resolve(
                            '/assets/lib/presentation/assets/img/temp_logo.png',
                          )
                          .toString(),
                      semanticLabel: context.tr('appName'),
                      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                    )
                  : Image.asset(
                      'lib/presentation/assets/img/temp_logo.png',
                      semanticLabel: context.tr('appName'),
                    ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: sectionTitle == null || sectionTitle!.isEmpty
                  ? Text(
                      context.tr('appName'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('appName'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        Text(
                          sectionTitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      actions: [
        if (expandedActions) ...[
          ...actions,
          IconButton(
            tooltip: context.tr('theme'),
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: () => preferences.setTheme(
              Theme.of(context).brightness == Brightness.dark
                  ? ThemeMode.light
                  : ThemeMode.dark,
            ),
          ),
        ],
        const AppPreferencesButton(),
        WorkspaceAccountMenu(),
        if (showMenu)
          Builder(
            builder: (context) => IconButton(
              tooltip: context.tr('menu'),
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).hasDrawer
                  ? Scaffold.of(context).openDrawer()
                  : Scaffold.of(context).openEndDrawer(),
            ),
          ),
        const SizedBox(width: 8),
      ],
    );
  }
}
