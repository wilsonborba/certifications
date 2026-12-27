import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/auth/login_redirect.dart';
import 'package:certifications/presentation/components/preferences/app_preferences_controls.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:url_launcher/url_launcher.dart';

/// Canonical Asodya v3 public top bar (`AS3.NAV.VOCAB`, `R02`, `B06`).
///
/// Brand lockup shows the locked Certifications logo and clean `Certifications`
/// title (no `Asodya ` prefix). Left-anchored tabs provide `Overview`,
/// `Downloads`, `About`, and `Contact`. Right side stays calm with a single
/// primary CTA (`Sign in`) or the user's shared avatar menu.
class BoardingAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BoardingAppBar({
    super.key,
    this.logoAsset,
    this.logoSemanticLabel = 'Certifications logo',
    this.maxActionLayoutWidth = 1024,
    this.height,
    this.currentTab,
    this.onHome,
    this.onOverview,
    this.onAbout,
    this.onContact,
    this.onPlans,
    this.onLogin,
    this.onSignUp,
    this.onLogout,
    this.onSection,
    this.sessionAware = true,
    this.sessionService,
  });

  /// Kept optional for backward compatibility; rendering uses [AsodyaLogo].
  final String? logoAsset;
  final String logoSemanticLabel;
  final double maxActionLayoutWidth;
  final double? height;
  final String? currentTab;
  final VoidCallback? onHome,
      onOverview,
      onAbout,
      onContact,
      onPlans,
      onLogin,
      onSignUp,
      onLogout;
  final ValueChanged<String>? onSection;
  final bool sessionAware;
  final SessionService? sessionService;

  @override
  Size get preferredSize =>
      Size.fromHeight(height ?? AsodyaSpacing.topBarHeight);

  @override
  Widget build(BuildContext context) => _PublicHeader(config: this);
}

class _PublicHeader extends StatefulWidget {
  const _PublicHeader({required this.config});
  final BoardingAppBar config;
  @override
  State<_PublicHeader> createState() => _PublicHeaderState();
}

class _PublicHeaderState extends State<_PublicHeader> {
  SessionService get session =>
      widget.config.sessionService ?? SessionService.instance;
  late final Future<SessionStatus> check = widget.config.sessionAware
      ? session.refresh()
      : Future.value(SessionStatus.anonymous);
  bool get signedIn =>
      widget.config.sessionAware &&
      session.status == SessionStatus.authenticated;

  Future<void> signIn({bool signup = false}) async {
    final callback = signup ? widget.config.onSignUp : widget.config.onLogin;
    if (callback != null) {
      callback();
      return;
    }
    redirectToUrl(
      await urlRedirectionToAuth(isToLogin: !signup, returnTo: '/v1/dashboard'),
    );
  }

  void openOverview() {
    if (widget.config.onOverview != null) {
      widget.config.onOverview!();
      return;
    }
    NavigationService.go('/overview');
  }

  void openDownloads() => redirectToUrl(
    Uri.parse(app_settings.currentAppUrl).resolve('/downloads/').toString(),
  );

  void openAbout() {
    if (widget.config.onAbout != null) {
      widget.config.onAbout!();
      return;
    }
    launchUrl(
      Uri.parse(app_settings.asodyaAboutUrl),
      mode: LaunchMode.externalApplication,
    );
  }

  void openContact() {
    if (widget.config.onContact != null) {
      widget.config.onContact!();
      return;
    }
    launchUrl(
      Uri.parse(app_settings.asodyaSupportsUrl),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SessionStatus>(
    future: check,
    builder: (context, _) => ListenableBuilder(
      listenable: session,
      builder: (context, _) => LayoutBuilder(
        builder: (context, bounds) {
          final ext = AsodyaThemeExtension.of(context);
          final wide =
              bounds.maxWidth >=
              widget.config.maxActionLayoutWidth *
                  MediaQuery.textScalerOf(context).scale(16) /
                  16;

          final brand = InkWell(
            borderRadius: AsodyaRadius.controlBorder,
            onTap: widget.config.onHome ?? () => NavigationService.go('/'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AsodyaLogo(
                    AsodyaAppId.certifications,
                    size: 30,
                    semanticLabel: widget.config.logoSemanticLabel,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      context.tr('appName'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

          if (!wide) {
            return AppBar(
              automaticallyImplyLeading: false,
              toolbarHeight: AsodyaSpacing.mobileHeaderHeight,
              titleSpacing: 16,
              title: brand,
              actions: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    key: const ValueKey('public-menu-button'),
                    tooltip: context.tr('menu'),
                    icon: const AsodyaIcon(AsodyaIcons.menu, size: 20),
                    onPressed: () => Scaffold.of(context).openEndDrawer(),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            );
          }

          final double desktopBarHeight =
              widget.config.height ?? AsodyaSpacing.topBarHeight;

          final tabs = Row(
            key: const ValueKey('public-header-tabs'),
            mainAxisSize: MainAxisSize.min,
            children: [
              _NavTabButton(
                key: const ValueKey('public-nav-overview'),
                label: context.tr('navOverview'),
                active: widget.config.currentTab == 'overview',
                height: desktopBarHeight,
                onPressed: openOverview,
              ),
              _NavTabButton(
                key: const ValueKey('public-nav-downloads'),
                label: context.tr('landingNavDownloads'),
                active: widget.config.currentTab == 'downloads',
                height: desktopBarHeight,
                onPressed: openDownloads,
              ),
              _NavTabButton(
                key: const ValueKey('public-nav-about'),
                label: context.tr('about'),
                active: widget.config.currentTab == 'about',
                height: desktopBarHeight,
                onPressed: openAbout,
              ),
              _NavTabButton(
                key: const ValueKey('public-nav-contact'),
                label: context.tr('navContact'),
                active: widget.config.currentTab == 'contact',
                height: desktopBarHeight,
                onPressed: openContact,
              ),
            ],
          );

          final preferences = AppPreferencesScope.maybeOf(context);
          final bool isDarkTheme = preferences != null
              ? preferences.themeMode == ThemeMode.dark
              : ext.isDark;
          final String currentLang =
              preferences?.locale?.languageCode ??
              Localizations.maybeLocaleOf(context)?.languageCode ??
              'en';
          final right = Row(
            key: const ValueKey('public-header-right'),
            mainAxisSize: MainAxisSize.min,
            children: [
              if (preferences != null) ...[
                AsodyaLanguageSelector(
                  activeLanguageCode: currentLang,
                  options: AsodyaLanguageOption.defaults,
                  tooltip: context.tr('language'),
                  height: 40,
                  onSelected: (code) => preferences.setLocale(
                    Locale(code.trim().toLowerCase()),
                  ),
                ),
                const SizedBox(width: 8),
                AsodyaThemeToggle(
                  size: 40,
                  tooltip: context.tr('darkTheme'),
                  onPressed: () => preferences.setTheme(
                    isDarkTheme ? ThemeMode.light : ThemeMode.dark,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (signedIn)
                WorkspaceSessionScope(
                  session: session,
                  child: WorkspaceAccountMenu(
                    iconOnly: true,
                    showDashboard: true,
                    includePreferences: true,
                    onLogout: widget.config.onLogout,
                  ),
                )
              else
                AsodyaButton(
                  key: const ValueKey('public-header-login'),
                  label: context.tr('signIn'),
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.primary,
                  onPressed: () => signIn(),
                ),
            ],
          );

          return AppBar(
            automaticallyImplyLeading: false,
            automaticallyImplyActions: false,
            toolbarHeight: desktopBarHeight,
            titleSpacing: 0,
            title: SizedBox(
              width: double.infinity,
              height: desktopBarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: FocusTraversalGroup(
                  policy: OrderedTraversalPolicy(),
                  child: Row(
                    children: [
                      FocusTraversalOrder(
                        order: const NumericFocusOrder(0),
                        child: SizedBox(
                          key: const ValueKey('public-header-brand'),
                          child: brand,
                        ),
                      ),
                      const SizedBox(width: 24),
                      FocusTraversalOrder(
                        order: const NumericFocusOrder(1),
                        child: tabs,
                      ),
                      const Spacer(),
                      FocusTraversalOrder(
                        order: const NumericFocusOrder(2),
                        child: right,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _NavTabButton extends StatelessWidget {
  const _NavTabButton({
    super.key,
    required this.label,
    required this.active,
    required this.onPressed,
    this.height = AsodyaSpacing.topBarHeight,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;

    return Container(
      height: height,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: active ? colors.brandPurple : Colors.transparent,
            width: 2,
          ),
        ),
      ),
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: active ? colors.inkPrimary : colors.inkMuted,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: Size(0, height),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(AsodyaRadius.control),
              topRight: Radius.circular(AsodyaRadius.control),
              bottomLeft: Radius.zero,
              bottomRight: Radius.zero,
            ),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: active ? colors.inkPrimary : colors.inkMuted,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// Public compact navigation drawer with clear close action (`R03`), canonical
/// destinations, auth CTA / account menu, and preferences.
class MobileSideMenu extends StatelessWidget {
  const MobileSideMenu({
    super.key,
    this.currentTab,
    this.onHome,
    this.onOverview,
    this.onAbout,
    this.onContact,
    this.onPlans,
    this.onLogin,
    this.onSignUp,
    this.onLogout,
    this.onSection,
    this.sessionAware = true,
    this.sessionService,
  });

  final String? currentTab;
  final VoidCallback? onHome,
      onOverview,
      onAbout,
      onContact,
      onPlans,
      onLogin,
      onSignUp,
      onLogout;
  final ValueChanged<String>? onSection;
  final bool sessionAware;
  final SessionService? sessionService;

  SessionService get session => sessionService ?? SessionService.instance;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final signedIn =
          sessionAware && session.status == SessionStatus.authenticated;
      final scaffold = Scaffold.maybeOf(context);
      final wide =
          MediaQuery.sizeOf(context).width >=
          1024 * MediaQuery.textScalerOf(context).scale(16) / 16;
      if (wide && scaffold?.isEndDrawerOpen == true) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) scaffold?.closeEndDrawer();
        });
      }

      void run(VoidCallback action) {
        Navigator.of(context).pop();
        action();
      }

      Future<void> login(bool signup) async {
        final action = signup ? onSignUp : onLogin;
        if (action != null) {
          action();
          return;
        }
        redirectToUrl(
          await urlRedirectionToAuth(
            isToLogin: !signup,
            returnTo: '/v1/dashboard',
          ),
        );
      }

      final double screenWidth = MediaQuery.sizeOf(context).width;
      final double drawerWidth = AsodyaSpacing.drawerWidthFor(screenWidth);
      final preferences = AppPreferencesScope.maybeOf(context);
      final isDarkTheme = preferences != null
          ? preferences.themeMode == ThemeMode.dark
          : Theme.of(context).brightness == Brightness.dark;
      final currentLang =
          preferences?.locale?.languageCode ??
          Localizations.maybeLocaleOf(context)?.languageCode ??
          'en';
      final ext = AsodyaThemeExtension.of(context);
      final colors = ext.colors;
      final deployedAt = Settings.deployedAt;

      return Drawer(
        key: const ValueKey('public-side-drawer'),
        width: drawerWidth,
        child: SafeArea(
          child: Column(
            children: [
              Container(
                height: AsodyaSpacing.mobileHeaderHeight,
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                child: Row(
                  children: [
                    const AsodyaLogo(AsodyaAppId.certifications, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr('appName'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: IconButton(
                        tooltip: context.tr('close'),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const AsodyaIcon(AsodyaIcons.close, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    ListTile(
                      leading: const AsodyaIcon(AsodyaIcons.layers, size: 18),
                      title: Text(context.tr('navOverview')),
                      onTap: () => run(
                        onOverview ?? () => NavigationService.go('/overview'),
                      ),
                    ),
                    ListTile(
                      leading: const AsodyaIcon(AsodyaIcons.download, size: 18),
                      title: Text(context.tr('landingNavDownloads')),
                      onTap: () => run(
                        () => redirectToUrl(
                          Uri.parse(
                            app_settings.currentAppUrl,
                          ).resolve('/downloads/').toString(),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const AsodyaIcon(AsodyaIcons.info, size: 18),
                      title: Text(context.tr('about')),
                      onTap: () => run(
                        onAbout ??
                            () => launchUrl(
                              Uri.parse(app_settings.asodyaAboutUrl),
                              mode: LaunchMode.externalApplication,
                            ),
                      ),
                    ),
                    ListTile(
                      leading: const AsodyaIcon(AsodyaIcons.support, size: 18),
                      title: Text(context.tr('navContact')),
                      onTap: () => run(
                        onContact ??
                            () => launchUrl(
                              Uri.parse(app_settings.asodyaSupportsUrl),
                              mode: LaunchMode.externalApplication,
                            ),
                      ),
                    ),
                    ListTile(
                      leading: const AsodyaIcon(AsodyaIcons.search, size: 18),
                      title: Text(context.tr('workspaceBrowseQuizzes')),
                      onTap: () =>
                          run(() => NavigationService.go('/v1/catalog')),
                    ),
                    const Divider(),
                    if (signedIn)
                      WorkspaceSessionScope(
                        session: session,
                        child: WorkspaceAccountMenu(
                          showDashboard: true,
                          includePreferences: false,
                          onDashboard: () =>
                              run(() => NavigationService.go('/v1/dashboard')),
                          onLogout: () => run(onLogout ?? defaultLogout),
                        ),
                      )
                    else
                      ListTile(
                        leading: const AsodyaIcon(AsodyaIcons.login, size: 18),
                        title: Text(context.tr('logIn')),
                        onTap: () => run(() => login(false)),
                      ),
                    const Divider(),
                    if (preferences != null) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AsodyaLanguageSelector.segmented(
                              activeLanguageCode: currentLang,
                              options: AsodyaLanguageOption.defaults,
                              tooltip: context.tr('language'),
                              sectionLabel: context.tr('language'),
                              onSelected: (code) => preferences.setLocale(
                                Locale(code.trim().toLowerCase()),
                              ),
                            ),
                            const SizedBox(height: 10),
                            AsodyaThemeToggle.drawerRow(
                              lightLabel: context.tr('darkTheme'),
                              darkLabel: context.tr('darkTheme'),
                              onPressed: () => preferences.setTheme(
                                isDarkTheme
                                    ? ThemeMode.light
                                    : ThemeMode.dark,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const LegalLinks(),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: colors.border)),
                ),
                child: deployedAt != null
                    ? AsodyaVersionLabel(
                        key: const ValueKey('public-drawer-version-label'),
                        version: Settings.buildName,
                        deployedAt: deployedAt,
                        style: TextStyle(fontSize: 11, color: colors.inkMuted),
                      )
                    : Text(
                        Settings.buildLabel,
                        key: const ValueKey('public-drawer-version-label'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AsodyaTypography.monoStyle(
                          fontSize: 11,
                          color: colors.inkMuted,
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
