import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'desktop_update_action.dart';
import 'linux_update_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/routes.dart';
import 'package:certifications/presentation/components/preferences/app_preferences_controls.dart';
import 'package:url_launcher/url_launcher.dart';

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
      CertificationsScreen.studyPublicQuestions ||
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
            title: Text(
              context.tr(destination.$2),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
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
                        const SidebarAccountPanel(insideDrawer: true),
                      ],
                    ),
                  ),
                ),
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide) _WorkspaceDesktopSidebar(currentPath: currentPath),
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

class _WorkspaceDesktopSidebar extends StatefulWidget {
  const _WorkspaceDesktopSidebar({required this.currentPath});

  final String currentPath;

  @override
  State<_WorkspaceDesktopSidebar> createState() =>
      _WorkspaceDesktopSidebarState();
}

class _WorkspaceDesktopSidebarState extends State<_WorkspaceDesktopSidebar> {
  bool _fallbackCollapsed = false;
  bool _accountOpen = false;

  bool _isCollapsed(AppPreferences? prefs) =>
      prefs?.sidebarCollapsed ?? _fallbackCollapsed;

  void _setCollapsed(AppPreferences? prefs, bool value) {
    if (value && _accountOpen) {
      setState(() => _accountOpen = false);
    }
    if (prefs != null) {
      prefs.setSidebarCollapsed(value);
    } else {
      setState(() => _fallbackCollapsed = value);
    }
  }

  void _expandAndOpenAccount(AppPreferences? prefs) {
    if (prefs != null) {
      prefs.setSidebarCollapsed(false);
    } else {
      _fallbackCollapsed = false;
    }
    setState(() => _accountOpen = true);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = AppPreferencesScope.maybeOf(context);
    final collapsed = _isCollapsed(prefs);
    final scheme = Theme.of(context).colorScheme;
    final selected = AuthenticatedShell.selectedSection(widget.currentPath);

    return AnimatedContainer(
      key: const ValueKey('workspace-desktop-sidebar'),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      width: collapsed ? 72 : 240,
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final compact = bounds.maxWidth < 160;
            return Column(
              children: [
                Padding(
                  padding: compact
                      ? const EdgeInsets.fromLTRB(0, 8, 0, 4)
                      : const EdgeInsets.fromLTRB(12, 8, 8, 4),
                  child: Align(
                    alignment: compact
                        ? Alignment.center
                        : Alignment.centerRight,
                    child: IconButton(
                      key: const ValueKey('sidebar-collapse-toggle'),
                      tooltip: context.tr(
                        collapsed ? 'sidebarExpandMenu' : 'sidebarCollapseMenu',
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _setCollapsed(prefs, !collapsed),
                      icon: Icon(
                        collapsed ? Icons.chevron_right : Icons.chevron_left,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: compact ? 12 : 12,
                    ),
                    children: [
                      for (final destination in AuthenticatedShell.destinations)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: compact
                              ? Center(
                                  child: Tooltip(
                                    message: context.tr(destination.$2),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: selected == destination.$1
                                            ? scheme.primary.withValues(
                                                alpha: 0.12,
                                              )
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        border: selected == destination.$1
                                            ? Border.all(
                                                color: scheme.primary
                                                    .withValues(alpha: 0.28),
                                              )
                                            : null,
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          onTap: () => NavigationService.go(
                                            destination.$1,
                                          ),
                                          child: SizedBox(
                                            width: 48,
                                            height: 48,
                                            child: Icon(
                                              destination.$3,
                                              color: selected == destination.$1
                                                  ? scheme.primary
                                                  : scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  selected: selected == destination.$1,
                                  leading: Icon(destination.$3),
                                  title: Text(
                                    context.tr(destination.$2),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () =>
                                      NavigationService.go(destination.$1),
                                ),
                        ),
                    ],
                  ),
                ),
                SidebarAccountPanel(
                  collapsed: collapsed,
                  compactLayout: compact,
                  open: _accountOpen,
                  onOpenChanged: (open) {
                    if (mounted) setState(() => _accountOpen = open);
                  },
                  onRequestExpand: () => _expandAndOpenAccount(prefs),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Inline expandable account panel strictly constrained inside the sidebar or
/// mobile drawer wall so it never overflows past the sidebar divider.
class SidebarAccountPanel extends StatefulWidget {
  const SidebarAccountPanel({
    super.key,
    this.collapsed = false,
    this.compactLayout = false,
    this.insideDrawer = false,
    this.open,
    this.onOpenChanged,
    this.onRequestExpand,
    this.onLogout,
  });

  final bool collapsed;
  final bool compactLayout;
  final bool insideDrawer;
  final bool? open;
  final ValueChanged<bool>? onOpenChanged;
  final VoidCallback? onRequestExpand;
  final VoidCallback? onLogout;

  @override
  State<SidebarAccountPanel> createState() => _SidebarAccountPanelState();
}

class _SidebarAccountPanelState extends State<SidebarAccountPanel> {
  static const _languages = <(String, String)>[
    ('en', 'English'),
    ('pt', 'Português'),
    ('th', 'ไทย'),
  ];

  final _focus = FocusNode(debugLabel: 'sidebar-account-anchor');
  final _first = FocusNode(debugLabel: 'sidebar-account-first-action');
  final _panelFocus = FocusNode(
    debugLabel: 'sidebar-account-panel',
    skipTraversal: true,
  );
  final _panelKey = GlobalKey();
  bool _internalOpen = false;
  bool _disposing = false;
  bool _keyHandlerAttached = false;
  LocalHistoryEntry? _backEntry;
  OverlayEntry? _outsideBarrier;

  bool get _isOpen => widget.open ?? _internalOpen;

  @override
  void didUpdateWidget(covariant SidebarAccountPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open != null && widget.open != oldWidget.open) {
      _syncOpenSideEffects(widget.open!);
    }
    if (widget.collapsed && !oldWidget.collapsed && _isOpen) {
      _setOpen(false);
    }
  }

  void _removeBackEntry() {
    final entry = _backEntry;
    _backEntry = null;
    if (entry == null) return;
    entry.remove();
  }

  void _removeOutsideBarrier() {
    final entry = _outsideBarrier;
    _outsideBarrier = null;
    entry?.remove();
    entry?.dispose();
  }

  void _showOutsideBarrier() {
    if (!widget.insideDrawer || _outsideBarrier != null || !mounted) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    final rightEdge = renderBox == null
        ? 304.0
        : (renderBox.localToGlobal(Offset.zero).dx + renderBox.size.width);
    final entry = OverlayEntry(
      builder: (context) => Positioned(
        left: rightEdge,
        top: 0,
        right: 0,
        bottom: 0,
        child: ExcludeSemantics(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _setOpen(false),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    _outsideBarrier = entry;
    Overlay.of(context).insert(entry);
  }

  void _attachKeyHandler() {
    if (_keyHandlerAttached) return;
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    _keyHandlerAttached = true;
  }

  void _detachKeyHandler() {
    if (!_keyHandlerAttached) return;
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _keyHandlerAttached = false;
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!_isOpen || !mounted) return false;
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _escapeClose();
      return true;
    }
    return false;
  }

  void _escapeClose() {
    if (!_isOpen || !mounted) return;
    _setOpen(false);
    _focus.requestFocus();
  }

  void _syncOpenSideEffects(bool open) {
    if (_disposing) return;
    if (open) {
      _attachKeyHandler();
      if (_backEntry == null && mounted) {
        final route = ModalRoute.of(context);
        if (route != null) {
          late final LocalHistoryEntry entry;
          entry = LocalHistoryEntry(
            impliesAppBarDismissal: false,
            onRemove: () {
              if (!identical(_backEntry, entry)) return;
              _backEntry = null;
              if (!_disposing && _isOpen) {
                _setOpen(false);
              }
            },
          );
          _backEntry = entry;
          route.addLocalHistoryEntry(entry);
        }
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isOpen) {
          _showOutsideBarrier();
          if (FocusManager.instance.highlightMode ==
              FocusHighlightMode.traditional) {
            _first.requestFocus();
          } else {
            _panelFocus.requestFocus();
          }
        }
      });
    } else {
      _detachKeyHandler();
      _removeBackEntry();
      _removeOutsideBarrier();
    }
    if (mounted) _notifyBackAvailability(context);
  }

  void _setOpen(bool open) {
    if (_disposing) return;
    if (_isOpen == open) {
      if (!open) {
        _detachKeyHandler();
        _removeBackEntry();
        _removeOutsideBarrier();
      }
      return;
    }
    if (widget.onOpenChanged != null) {
      widget.onOpenChanged!(open);
    } else if (mounted) {
      setState(() => _internalOpen = open);
    }
    _syncOpenSideEffects(open);
  }

  void _toggle() {
    if (widget.collapsed || widget.compactLayout) {
      widget.onRequestExpand?.call();
      _syncOpenSideEffects(true);
      return;
    }
    _setOpen(!_isOpen);
  }

  void _handleTapOutside(PointerDownEvent event) {
    if (!_isOpen || !mounted) return;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final insets = MediaQuery.systemGestureInsetsOf(context);
      final width = MediaQuery.sizeOf(context).width;
      if (event.position.dx < insets.left ||
          event.position.dx > width - insets.right) {
        return;
      }
    }
    _setOpen(false);
  }

  void _openPlans() {
    _setOpen(false);
    if (kIsWeb) {
      NavigationService.go('/plans');
    } else {
      redirectToUrl(
        Uri.parse(app_settings.currentAppUrl).resolve('/plans').toString(),
      );
    }
  }

  @override
  void dispose() {
    _disposing = true;
    _detachKeyHandler();
    _removeBackEntry();
    _removeOutsideBarrier();
    _focus.dispose();
    _first.dispose();
    _panelFocus.dispose();
    super.dispose();
  }

  Widget _buildMenuAction({
    required double maxWidth,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    FocusNode? focusNode,
    Color? color,
    FontWeight? fontWeight,
  }) {
    final contentWidth = (maxWidth - 20).clamp(0.0, double.infinity);
    return MenuItemButton(
      focusNode: focusNode,
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
        minimumSize: WidgetStatePropertyAll(Size(0, 38)),
        visualDensity: VisualDensity.compact,
      ),
      onPressed: onPressed,
      child: SizedBox(
        width: contentWidth,
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: color == null && fontWeight == null
                    ? null
                    : TextStyle(color: color, fontWeight: fontWeight),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final preferences = AppPreferencesScope.maybeOf(context);

    return ListenableBuilder(
      listenable: WorkspaceSessionScope.of(context),
      builder: (context, _) {
        final email = WorkspaceSessionScope.of(context).email;
        final avatar = CircleAvatar(
          radius: 16,
          child: email == null || email.trim().isEmpty
              ? const Icon(Icons.account_circle_outlined, size: 18)
              : Text(email.trim().characters.first.toUpperCase()),
        );
        final langCode =
            preferences?.locale?.languageCode ??
            Localizations.localeOf(context).languageCode;
        final maxPanelHeight = (MediaQuery.sizeOf(context).height * 0.62).clamp(
          220.0,
          520.0,
        );

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): _escapeClose,
          },
          child: Focus(
            focusNode: _panelFocus,
            skipTraversal: true,
            child: TapRegion(
              onTapOutside: _handleTapOutside,
              child: Column(
                key: _panelKey,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRect(
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      alignment: Alignment.bottomCenter,
                      child: (_isOpen && !widget.compactLayout)
                          ? Container(
                              key: const ValueKey('sidebar-account-panel'),
                              margin: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                              decoration: BoxDecoration(
                                color: scheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: maxPanelHeight,
                                ),
                                child: LayoutBuilder(
                                  builder: (context, panelBounds) {
                                    final innerWidth =
                                        panelBounds.maxWidth.isFinite
                                        ? panelBounds.maxWidth
                                        : 224.0;
                                    return SingleChildScrollView(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              12,
                                              4,
                                              12,
                                              6,
                                            ),
                                            child: Text(
                                              email ??
                                                  context.tr('unavailable'),
                                              key: const ValueKey(
                                                'account-email',
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.labelMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                            ),
                                          ),
                                          Divider(
                                            height: 1,
                                            color: scheme.outlineVariant,
                                          ),
                                          _buildMenuAction(
                                            maxWidth: innerWidth,
                                            focusNode: _first,
                                            icon: Icons
                                                .workspace_premium_outlined,
                                            label: context.tr('plans'),
                                            onPressed: _openPlans,
                                          ),
                                          if (preferences != null) ...[
                                            Divider(
                                              height: 1,
                                              color: scheme.outlineVariant,
                                            ),
                                            SwitchListTile.adaptive(
                                              dense: true,
                                              visualDensity:
                                                  VisualDensity.compact,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                  ),
                                              title: Text(
                                                context.tr('darkTheme'),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                              ),
                                              value:
                                                  theme.brightness ==
                                                  Brightness.dark,
                                              onChanged: (dark) =>
                                                  preferences.setTheme(
                                                    dark
                                                        ? ThemeMode.dark
                                                        : ThemeMode.light,
                                                  ),
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    10,
                                                    4,
                                                    10,
                                                    6,
                                                  ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    context.tr('language'),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                          color: scheme
                                                              .onSurfaceVariant,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Row(
                                                    children: [
                                                      for (
                                                        var i = 0;
                                                        i < _languages.length;
                                                        i++
                                                      ) ...[
                                                        if (i > 0)
                                                          const SizedBox(
                                                            width: 4,
                                                          ),
                                                        Expanded(
                                                          child: Semantics(
                                                            selected:
                                                                langCode ==
                                                                _languages[i]
                                                                    .$1,
                                                            child: TextButton(
                                                              key: ValueKey(
                                                                'language-${_languages[i].$1}',
                                                              ),
                                                              onPressed: () =>
                                                                  preferences
                                                                      .setLocale(
                                                                        Locale(
                                                                          _languages[i]
                                                                              .$1,
                                                                        ),
                                                                      ),
                                                              style: TextButton.styleFrom(
                                                                minimumSize:
                                                                    const Size(
                                                                      0,
                                                                      36,
                                                                    ),
                                                                padding:
                                                                    const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          4,
                                                                    ),
                                                                tapTargetSize:
                                                                    MaterialTapTargetSize
                                                                        .shrinkWrap,
                                                                backgroundColor:
                                                                    langCode ==
                                                                        _languages[i]
                                                                            .$1
                                                                    ? scheme
                                                                          .secondaryContainer
                                                                    : null,
                                                                foregroundColor:
                                                                    langCode ==
                                                                        _languages[i]
                                                                            .$1
                                                                    ? scheme
                                                                          .onSecondaryContainer
                                                                    : scheme
                                                                          .onSurfaceVariant,
                                                                shape: RoundedRectangleBorder(
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                ),
                                                              ),
                                                              child: Tooltip(
                                                                message:
                                                                    _languages[i]
                                                                        .$2,
                                                                child: FittedBox(
                                                                  fit: BoxFit
                                                                      .scaleDown,
                                                                  child: Text(
                                                                    _languages[i]
                                                                        .$1
                                                                        .toUpperCase(),
                                                                    style: TextStyle(
                                                                      fontWeight:
                                                                          langCode ==
                                                                              _languages[i].$1
                                                                          ? FontWeight.w600
                                                                          : FontWeight.w500,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              child: Wrap(
                                                spacing: 2,
                                                runSpacing: 0,
                                                children: [
                                                  for (final item in const [
                                                    (
                                                      'termsOfService',
                                                      'terms-of-service',
                                                    ),
                                                    (
                                                      'privacyPolicy',
                                                      'privacy-policy',
                                                    ),
                                                  ])
                                                    TextButton(
                                                      style: TextButton.styleFrom(
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                        tapTargetSize:
                                                            MaterialTapTargetSize
                                                                .shrinkWrap,
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 6,
                                                              vertical: 4,
                                                            ),
                                                        minimumSize: const Size(
                                                          0,
                                                          30,
                                                        ),
                                                        textStyle: theme
                                                            .textTheme
                                                            .labelSmall,
                                                      ),
                                                      onPressed: () => launchUrl(
                                                        Uri.parse(
                                                          'https://asodya.com/${item.$2}',
                                                        ),
                                                        mode: LaunchMode
                                                            .externalApplication,
                                                      ),
                                                      child: Text(
                                                        context.tr(item.$1),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ],
                                          if (desktopUpdatesSupported)
                                            _buildMenuAction(
                                              maxWidth: innerWidth,
                                              icon: Icons.system_update_alt,
                                              label: linuxUpdateText(
                                                context,
                                                'title',
                                              ),
                                              onPressed: () {
                                                _setOpen(false);
                                                showDesktopUpdateDialog(
                                                  context,
                                                );
                                              },
                                            ),
                                          Divider(
                                            height: 8,
                                            color: scheme.outlineVariant,
                                          ),
                                          _buildMenuAction(
                                            maxWidth: innerWidth,
                                            icon: Icons.logout,
                                            label: context.tr('logout'),
                                            color: semantic.negative,
                                            fontWeight: FontWeight.w600,
                                            onPressed: () {
                                              _setOpen(false);
                                              (widget.onLogout ??
                                                  defaultLogout)();
                                            },
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                  if (widget.compactLayout)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Center(
                        child: IconButton(
                          key: const ValueKey('account-menu-button'),
                          focusNode: _focus,
                          tooltip: context.tr('workspaceAccount'),
                          onPressed: _toggle,
                          icon: avatar,
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: TextButton(
                        key: const ValueKey('account-menu-button'),
                        focusNode: _focus,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _toggle,
                        child: Row(
                          children: [
                            avatar,
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    context.tr('workspaceAccount'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    email ?? context.tr('unavailable'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            AnimatedRotation(
                              turns: _isOpen ? 0.5 : 0.0,
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                Icons.keyboard_arrow_up,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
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
          if (desktopUpdatesSupported)
            MenuItemButton(
              onPressed: () => showDesktopUpdateDialog(context),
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
        if (desktopUpdatesSupported)
          IconButton(
            key: const ValueKey('desktop-app-update'),
            tooltip: linuxUpdateText(context, 'title'),
            onPressed: () => showDesktopUpdateDialog(context),
            icon: const Icon(Icons.system_update_alt),
          ),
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
