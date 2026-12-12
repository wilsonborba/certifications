import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';
import 'package:certifications/presentation/components/auth/verify_session.dart';
import 'package:certifications/presentation/components/preferences/app_preferences_controls.dart';
import 'package:certifications/presentation/widgets/plans/on_plans.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

/// ---------------------------------------------------------------------------
/// BoardingAppBar + MobileSideMenu
/// - Desktop (>= maxActionLayoutWidth): inline actions (About, Log in, Sign up)
/// - Mobile  (< maxActionLayoutWidth): burger icon that opens a right side Drawer
/// - Drawer closes when tapping outside, swiping, or pressing the X item
/// - Uses modern WidgetState/WidgetStateProperty and Color.withValues(...)
/// ---------------------------------------------------------------------------
/// Usage:
/// Scaffold(
///   appBar: BoardingAppBar(
///     logoAsset: 'assets/logo.png',
///     onAbout: () => context.go('/about'),
///     onLogin: () => context.go('/login'),
///     onSignUp: () => context.go('/signup'),
///   ),
///   endDrawer: MobileSideMenu(               // <— add this to enable the side menu
///     onAbout: () => context.go('/about'),
///     onLogin: () => context.go('/login'),
///     onSignUp: () => context.go('/signup'),
///   ),
///   endDrawerEnableOpenDragGesture: true,    // optional: swipe from right to open
///   body: ...,
/// );
/// ---------------------------------------------------------------------------

const double _appBarHeight = 100;

class BoardingAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BoardingAppBar({
    super.key,
    required this.logoAsset,
    this.logoSemanticLabel = 'App logo',
    this.maxActionLayoutWidth =
        1024, // breakpoint for desktop vs mobile actions
    this.currentTab,
    this.onHome,
    this.onAbout,
    this.onPlans,
    this.onLogin,
    this.onSignUp,
    this.onLogout,
  });

  final String logoAsset;
  final String logoSemanticLabel;
  final double maxActionLayoutWidth;
  final String? currentTab;

  final VoidCallback? onHome;
  final VoidCallback? onAbout;
  final VoidCallback? onPlans;
  final VoidCallback? onLogin;
  final VoidCallback? onSignUp;
  final VoidCallback? onLogout;

  @override
  Size get preferredSize => const Size.fromHeight(_appBarHeight);

  // Picks primary from theme; override at the Theme if needed.
  Color _purpleOf(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final purple = _purpleOf(context);

    return LayoutBuilder(
      builder: (ctx, constraints) {
        // Reserve more room when accessibility text grows. Use the local
        // width so the same header also fits constrained desktop panes.
        final textScale = MediaQuery.textScalerOf(ctx).scale(22) / 22;
        final showFullActions =
            constraints.maxWidth >=
            maxActionLayoutWidth * (textScale < 1 ? 1 : textScale);

        return AppBar(
          automaticallyImplyLeading: false, // no back button
          centerTitle: false,
          backgroundColor: scheme.surface,
          elevation: 0,
          surfaceTintColor: scheme.surface,
          scrolledUnderElevation: 0,
          titleSpacing: 16,
          toolbarHeight: _appBarHeight,
          title: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              NavigationService.pushReplacement(const SessionGate());
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxHeight: _appBarHeight - 16,
                ),
                // The shared Asodya logo with the application name
                // (title rule 8bbf2e77), like Annotations.
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 50,
                      child: kIsWeb
                          ? Image.network(
                              Uri.base.resolve('/assets/$logoAsset').toString(),
                              width: 50,
                              height: 50,
                              fit: BoxFit.contain,
                              semanticLabel: logoSemanticLabel,
                              webHtmlElementStrategy:
                                  WebHtmlElementStrategy.prefer,
                            )
                          : Image.asset(
                              logoAsset,
                              width: 50,
                              height: 50,
                              fit: BoxFit.contain,
                              semanticLabel: logoSemanticLabel,
                            ),
                    ),
                    if (MediaQuery.sizeOf(context).width >= 360) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          context.tr('appName'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          key: const Key('bar-app-name'),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -.3,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            if (showFullActions)
              _DesktopActions(
                purple: purple,
                currentTab: currentTab,
                onHome: onHome,
                onAbout: onAbout,
                onPlans: onPlans,
                onLogin: onLogin,
                onSignUp: onSignUp,
                onLogout: onLogout,
              )
            else
              Builder(
                builder: (context) => IconButton(
                  tooltip: context.tr('menu'),
                  icon: Icon(Icons.menu, color: scheme.onSurface),
                  iconSize: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  onPressed: () {
                    final scaffold = Scaffold.maybeOf(context);
                    scaffold?.openEndDrawer();
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _InlineDesktopPreferences extends StatelessWidget {
  const _InlineDesktopPreferences();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final preferences = AppPreferencesScope.maybeOf(context);
    if (preferences == null) return const SizedBox.shrink();

    final isDark = preferences.themeMode == ThemeMode.dark;
    final currentLocale = preferences.locale?.languageCode ?? 'en';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppPreferencesButton(),
        IconButton(
          tooltip: context.tr('darkTheme'),
          icon: Icon(
            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            color: scheme.onSurface.withValues(alpha: 0.85),
          ),
          onPressed: () {
            preferences.setTheme(isDark ? ThemeMode.light : ThemeMode.dark);
          },
        ),
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LangChip(
                label: 'EN',
                selected: currentLocale == 'en',
                onTap: () => preferences.setLocale(const Locale('en')),
              ),
              _LangChip(
                label: 'PT',
                selected: currentLocale == 'pt',
                onTap: () => preferences.setLocale(const Locale('pt')),
              ),
              _LangChip(
                label: 'TH',
                selected: currentLocale == 'th',
                onTap: () => preferences.setLocale(const Locale('th')),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
      ],
    );
  }
}

class _LangChip extends StatelessWidget {
  const _LangChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            color: selected
                ? scheme.onPrimary
                : scheme.onSurface.withValues(alpha: 0.75),
          ),
        ),
      ),
    );
  }
}

class _UserProfileButton extends StatelessWidget {
  const _UserProfileButton({this.onLogout});
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      tooltip: context.tr('profile'),
      icon: Icon(
        Icons.account_circle_outlined,
        color: scheme.onSurface,
        size: 32,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          value: 'profile',
          child: Row(
            children: [
              Icon(
                Icons.person_outline,
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 12),
              Text(
                context.tr('profile'),
                style: TextStyle(
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'logout',
          onTap: () {
            if (onLogout != null) {
              onLogout!();
            } else {
              defaultLogout();
            }
          },
          child: Row(
            children: [
              Icon(Icons.logout, color: scheme.error),
              const SizedBox(width: 12),
              Text(
                context.tr('logout'),
                style: TextStyle(
                  color: scheme.error,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DesktopActions extends StatelessWidget {
  const _DesktopActions({
    required this.purple,
    this.currentTab,
    this.onHome,
    this.onAbout,
    this.onPlans,
    this.onLogin,
    this.onSignUp,
    this.onLogout,
  });

  final Color purple;
  final String? currentTab;
  final VoidCallback? onHome;
  final VoidCallback? onAbout;
  final VoidCallback? onPlans;
  final VoidCallback? onLogin;
  final VoidCallback? onSignUp;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLoggedIn = readCsrfToken() != null && readCsrfToken()!.isNotEmpty;

    void defaultAbout() => redirectToUrl(
      'https://${app_settings.ASODYA_MAIN_DOMAIN}',
      replace: false,
    );
    void defaultHome() =>
        NavigationService.pushReplacement(const SessionGate());
    void defaultPlans() => NavigationService.push(const OnPlansScreen());

    final textStyle = Theme.of(context).textTheme.labelLarge!.copyWith(
      color: scheme.onPrimary,
      fontSize: 22,
      fontWeight: FontWeight.w500,
    );

    ButtonStyle textBtnStyle(Color purple) {
      return ButtonStyle(
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(horizontal: 16),
        ),
        minimumSize: WidgetStateProperty.all(const Size(48, 40)),
        animationDuration: const Duration(milliseconds: 140),
        overlayColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.hovered)
              ? purple.withValues(alpha: 0.12)
              : scheme.surface.withValues(alpha: 0),
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.hovered)
              ? scheme.onSurface
              : scheme.onSurface.withValues(alpha: .72),
        ),
        textStyle: WidgetStateProperty.resolveWith(
          (s) => Theme.of(context).textTheme.labelLarge!.copyWith(
            fontSize: s.contains(WidgetState.hovered) ? 23 : 22,
            fontWeight: s.contains(WidgetState.hovered)
                ? FontWeight.w600
                : FontWeight.w500,
            decoration: s.contains(WidgetState.hovered)
                ? TextDecoration.underline
                : TextDecoration.none,
          ),
        ),
      );
    }

    final signUpStyle = ButtonStyle(
      padding: WidgetStateProperty.all(
        const EdgeInsets.symmetric(horizontal: 20),
      ),
      minimumSize: WidgetStateProperty.all(const Size(100, 60)),
      animationDuration: const Duration(milliseconds: 140),
      backgroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.hovered)
            ? purple.withValues(alpha: 0.92)
            : purple,
      ),
      foregroundColor: WidgetStateProperty.resolveWith((_) => scheme.onPrimary),
      elevation: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.hovered) ? 4 : 0,
      ),
      shadowColor: WidgetStateProperty.resolveWith((_) => purple),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _InlineDesktopPreferences(),
        if (isLoggedIn) ...[
          if (currentTab != 'studies')
            _HoverScale(
              child: TextButton(
                style: textBtnStyle(purple),
                onPressed: onHome ?? defaultHome,
                child: Text(context.tr('studies')),
              ),
            ),
          if (currentTab != 'plans')
            _HoverScale(
              child: TextButton(
                style: textBtnStyle(purple),
                onPressed: onPlans ?? defaultPlans,
                child: Text(context.tr('plans')),
              ),
            ),
          if (currentTab != 'about')
            _HoverScale(
              child: TextButton(
                style: textBtnStyle(purple),
                onPressed: onAbout ?? defaultAbout,
                child: Text(context.tr('about')),
              ),
            ),
          const SizedBox(width: 8),
          _UserProfileButton(onLogout: onLogout ?? () async => defaultLogout()),
        ] else ...[
          if (currentTab != 'plans')
            _HoverScale(
              child: TextButton(
                style: textBtnStyle(purple),
                onPressed: onPlans ?? defaultPlans,
                child: Text(context.tr('plans')),
              ),
            ),
          if (currentTab != 'about')
            _HoverScale(
              child: TextButton(
                style: textBtnStyle(purple),
                onPressed: onAbout ?? defaultAbout,
                child: Text(context.tr('about')),
              ),
            ),
          _HoverScale(
            child: TextButton(
              style: textBtnStyle(purple),
              onPressed: onLogin,
              child: Text(context.tr('logIn')),
            ),
          ),
          const SizedBox(width: 8),
          _HoverScale(
            child: ElevatedButton(
              style: signUpStyle,
              onPressed: onSignUp,
              child: Text(context.tr('signUp'), style: textStyle),
            ),
          ),
        ],
        const SizedBox(width: 8),
      ],
    );
  }
}

/// Small hover scale wrapper (desktop/web), noop on touch
class _HoverScale extends StatefulWidget {
  const _HoverScale({required this.child});
  final Widget child;

  @override
  State<_HoverScale> createState() => _HoverScaleState();
}

class _HoverScaleState extends State<_HoverScale> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _hover ? 1.04 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Right-side (end) Drawer used on mobile layout.
/// Closes on backdrop tap, swipe, or pressing the 'Close' tile.
class MobileSideMenu extends StatelessWidget {
  const MobileSideMenu({
    super.key,
    this.currentTab,
    this.onHome,
    this.onAbout,
    this.onPlans,
    this.onLogin,
    this.onSignUp,
    this.onLogout,
    this.width = 320, // you can tune the drawer width here
  });

  final String? currentTab;
  final VoidCallback? onHome;
  final VoidCallback? onAbout;
  final VoidCallback? onPlans;
  final VoidCallback? onLogin;
  final VoidCallback? onSignUp;
  final VoidCallback? onLogout;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isLoggedIn = readCsrfToken() != null && readCsrfToken()!.isNotEmpty;

    void defaultAbout() => redirectToUrl(
      'https://${app_settings.ASODYA_MAIN_DOMAIN}',
      replace: false,
    );
    void defaultHome() =>
        NavigationService.pushReplacement(const SessionGate());
    void defaultPlans() => NavigationService.push(const OnPlansScreen());

    void close() => Navigator.of(context).maybePop();

    ListTile item({
      required IconData icon,
      required String label,
      required VoidCallback? onTap,
    }) {
      return ListTile(
        leading: Icon(icon, color: scheme.onSurface),
        title: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: scheme.onSurface),
        ),
        onTap: () {
          close();
          onTap?.call();
        },
      );
    }

    return Drawer(
      backgroundColor: scheme.surface,
      child: SafeArea(
        left: false,
        bottom: false,
        child: SizedBox(
          width: width, // constrain the drawer width for a “panel” feel
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isLoggedIn && currentTab != 'studies')
                        item(
                          icon: Icons.school_outlined,
                          label: context.tr('studies'),
                          onTap: onHome ?? defaultHome,
                        ),
                      if (currentTab != 'plans')
                        item(
                          icon: Icons.view_carousel_outlined,
                          label: context.tr('plans'),
                          onTap: onPlans ?? defaultPlans,
                        ),
                      if (currentTab != 'about')
                        item(
                          icon: Icons.info_outline,
                          label: context.tr('about'),
                          onTap: onAbout ?? defaultAbout,
                        ),
                      if (isLoggedIn) ...[
                        const Divider(height: 1),
                        item(
                          icon: Icons.person_outline,
                          label: context.tr('profile'),
                          onTap: null,
                        ),
                        item(
                          icon: Icons.logout,
                          label: context.tr('logout'),
                          onTap: onLogout ?? () async => defaultLogout(),
                        ),
                      ] else ...[
                        item(
                          icon: Icons.login,
                          label: context.tr('logIn'),
                          onTap: onLogin,
                        ),
                        item(
                          icon: Icons.person_add_alt_1,
                          label: context.tr('signUp'),
                          onTap: onSignUp,
                        ),
                      ],
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: AppPreferencesPanel(),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.close, color: scheme.onSurface),
                title: Text(
                  context.tr('close'),
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(color: scheme.onSurface),
                ),

                onTap: close, // explicit close
              ),
            ],
          ),
        ),
      ),
    );
  }
}
