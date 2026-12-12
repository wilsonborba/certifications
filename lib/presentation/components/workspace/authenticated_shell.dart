import 'package:flutter/material.dart';
import 'package:certifications/domain/services/linux_app_updater.dart';
import 'linux_update_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/routes.dart';
import 'package:certifications/presentation/components/preferences/app_preferences_controls.dart';

// LocalHistoryEntry changes do not notify Android's native Back registration.
// Send the actual Navigator capability after its history mutation has settled.
void _notifyBackAvailability(BuildContext context) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) {
      NavigationNotification(
        canHandlePop:
            Navigator.of(context).canPop() ||
            ModalRoute.of(context)?.popDisposition ==
                RoutePopDisposition.doNotPop,
      ).dispatch(context);
    }
  });
}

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
          onDrawerChanged: (_) => _notifyBackAvailability(context),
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
                        const WorkspaceAccountMenu(),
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
                        const WorkspaceAccountMenu(),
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

class WorkspaceAccountMenu extends StatefulWidget {
  const WorkspaceAccountMenu({
    super.key,
    this.iconOnly = false,
    this.includePreferences = true,
    this.onLogout,
    this.showDashboard = false,
    this.onDashboard,
  });
  final bool iconOnly, includePreferences, showDashboard;
  final VoidCallback? onLogout, onDashboard;
  @override
  State<WorkspaceAccountMenu> createState() => _WorkspaceAccountMenuState();
}

class _WorkspaceAccountMenuState extends State<WorkspaceAccountMenu> {
  final _controller = MenuController();
  OverlayEntry? _edgeEntry;
  final _focus = FocusNode(debugLabel: 'account-anchor');
  final _first = FocusNode(debugLabel: 'account-first-action');
  bool _open = false, _disposing = false;
  LocalHistoryEntry? _backEntry;

  void _removeBackEntry() {
    final entry = _backEntry;
    _backEntry = null;
    if (entry == null) return;
    // LocalHistoryRoute itself defers ancestor notifications during disposal.
    entry.remove();
  }

  void _removeEdgeEntry() {
    final entry = _edgeEntry;
    _edgeEntry = null;
    entry?.remove();
    entry?.dispose();
  }

  void _showEdgeEntry() {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        _edgeEntry != null) {
      return;
    }
    final insets = MediaQuery.systemGestureInsetsOf(context);
    if (insets.left == 0 && insets.right == 0) return;
    // A separate inert OverlayEntry avoids nesting a second OverlayPortal above
    // MenuAnchor, which detaches the visible popup's Android semantics subtree.
    final entry = OverlayEntry(
      builder: (context) {
        final insets = MediaQuery.systemGestureInsetsOf(context);
        return Positioned.fill(
          child: ExcludeSemantics(
            child: Stack(
              children: [
                for (final side in [true, false])
                  if ((side ? insets.left : insets.right) > 0)
                    Positioned(
                      left: side ? 0 : null,
                      right: side ? null : 0,
                      top: 0,
                      bottom: 0,
                      width: side ? insets.left : insets.right,
                      child: TapRegion(
                        groupId: _controller,
                        behavior: HitTestBehavior.translucent,
                        child: const SizedBox.expand(),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
    _edgeEntry = entry;
    Overlay.of(context).insert(entry);
  }

  void _changed(bool open) {
    if (!mounted || _disposing) return;
    if (open && _backEntry == null) {
      final route = ModalRoute.of(context);
      if (route != null) {
        late final LocalHistoryEntry entry;
        entry = LocalHistoryEntry(
          impliesAppBarDismissal: false,
          onRemove: () {
            if (!identical(_backEntry, entry)) return;
            _backEntry = null;
            if (!_disposing && _controller.isOpen) _controller.close();
          },
        );
        _backEntry = entry;
        route.addLocalHistoryEntry(entry);
      }
    } else if (!open) {
      _removeBackEntry();
    }
    if (open) {
      _showEdgeEntry();
    } else {
      _removeEdgeEntry();
    }
    _notifyBackAvailability(context);
    setState(() => _open = open);
    if (open &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _open) _first.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _disposing = true;
    _removeBackEntry();
    _removeEdgeEntry();
    _focus.dispose();
    _first.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: WorkspaceSessionScope.of(context),
    builder: (context, _) {
      final email = WorkspaceSessionScope.of(context).email;
      final avatar = CircleAvatar(
        radius: 16,
        child: email == null || email.trim().isEmpty
            ? const Icon(Icons.account_circle_outlined)
            : Text(email.trim().characters.first.toUpperCase()),
      );
      return MenuAnchor(
        key: const ValueKey('account-menu-anchor'),
        controller: _controller,
        crossAxisUnconstrained: false,
        childFocusNode: _focus,
        consumeOutsideTap: true,
        onOpen: () => _changed(true),
        onClose: () => _changed(false),
        style: MenuStyle(
          alignment: Alignment.topLeft,
          minimumSize: const WidgetStatePropertyAll(Size(240, 0)),
          maximumSize: WidgetStatePropertyAll(
            Size(
              (MediaQuery.sizeOf(context).width - 24)
                  .clamp(200, 340)
                  .toDouble(),
              double.infinity,
            ),
          ),
        ),
        menuChildren: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              email ?? context.tr('unavailable'),
              key: const ValueKey('account-email'),
            ),
          ),
          if (widget.showDashboard)
            MenuItemButton(
              focusNode: _first,
              onPressed:
                  widget.onDashboard ??
                  () => NavigationService.go('/v1/dashboard'),
              child: Text(context.tr('workspaceDashboardNav')),
            ),
          MenuItemButton(
            focusNode: widget.showDashboard ? null : _first,
            onPressed: () {
              if (kIsWeb) {
                NavigationService.go('/plans');
              } else {
                redirectToUrl(
                  Uri.parse(
                    app_settings.currentAppUrl,
                  ).resolve('/plans').toString(),
                );
              }
            },
            child: Text(context.tr('plans')),
          ),
          if (widget.includePreferences) ...[
            const Divider(),
            SizedBox(
              width: (MediaQuery.sizeOf(context).width - 48)
                  .clamp(200, 312)
                  .toDouble(),
              child: const AppPreferencesPanel(includeLegal: false),
            ),
            const LegalLinks(),
          ],
          if (LinuxAppUpdater.instance.supported)
            MenuItemButton(
              onPressed: () => showLinuxUpdateDialog(context),
              child: Text(linuxUpdateText(context, 'title')),
            ),
          const Divider(),
          MenuItemButton(
            onPressed: widget.onLogout ?? defaultLogout,
            child: Text(context.tr('logout')),
          ),
        ],
        builder: (context, controller, _) {
          void toggle() =>
              controller.isOpen ? controller.close() : controller.open();
          if (widget.iconOnly) {
            return IconButton(
              key: const ValueKey('account-menu-button'),
              focusNode: _focus,
              tooltip: context.tr('workspaceAccount'),
              onPressed: toggle,
              icon: avatar,
            );
          }
          return Padding(
            padding: const EdgeInsets.all(8),
            child: TextButton(
              key: const ValueKey('account-menu-button'),
              focusNode: _focus,
              onPressed: toggle,
              child: Row(
                children: [
                  avatar,
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(context.tr('workspaceAccount')),
                        Text(
                          email ?? context.tr('unavailable'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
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
    return AppBar(
      centerTitle: false,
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
        key: const ValueKey('workspace-brand'),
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
        if (expandedActions) ...actions,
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
