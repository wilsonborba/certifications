import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/auth/login_redirect.dart';
import 'package:certifications/presentation/components/preferences/app_preferences_controls.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';

/// Public presentation navigation. Private destinations live in the workspace.
class BoardingAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BoardingAppBar({
    super.key,
    required this.logoAsset,
    this.logoSemanticLabel = 'App logo',
    this.maxActionLayoutWidth = 1280,
    this.currentTab,
    this.onHome,
    this.onAbout,
    this.onPlans,
    this.onLogin,
    this.onSignUp,
    this.onLogout,
    this.onSection,
    this.sessionAware = true,
  });
  final String logoAsset, logoSemanticLabel;
  final double maxActionLayoutWidth;
  final String? currentTab;
  final VoidCallback? onHome, onAbout, onPlans, onLogin, onSignUp, onLogout;
  final ValueChanged<String>? onSection;
  final bool sessionAware;
  @override
  Size get preferredSize => const Size.fromHeight(80);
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
  late final Future<SessionStatus> check = widget.config.sessionAware
      ? SessionService.instance.refresh()
      : Future.value(SessionStatus.anonymous);
  bool get signedIn =>
      widget.config.sessionAware &&
      SessionService.instance.status == SessionStatus.authenticated;
  void signIn({bool signup = false}) async {
    final callback = signup ? widget.config.onSignUp : widget.config.onLogin;
    if (callback != null) {
      callback();
      return;
    }
    redirectToUrl(
      await urlRedirectionToAuth(isToLogin: !signup, returnTo: '/v1/dashboard'),
    );
  }

  void download() => redirectToUrl(
    Uri.parse(app_settings.currentAppUrl).resolve('/downloads/').toString(),
  );
  void section(String key) => widget.config.onSection?.call(key);
  @override
  Widget build(BuildContext context) => FutureBuilder<SessionStatus>(
    future: check,
    builder: (context, _) => ListenableBuilder(
      listenable: SessionService.instance,
      builder: (context, _) => LayoutBuilder(
        builder: (context, bounds) {
          final wide =
              bounds.maxWidth >=
              widget.config.maxActionLayoutWidth *
                  MediaQuery.textScalerOf(context).scale(16) /
                  16;
          return AppBar(
            automaticallyImplyLeading: false,
            toolbarHeight: 80,
            titleSpacing: 16,
            title: InkWell(
              onTap: widget.config.onHome ?? () => NavigationService.go('/'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: kIsWeb
                        ? Image.network(
                            Uri.base
                                .resolve('/assets/${widget.config.logoAsset}')
                                .toString(),
                            semanticLabel: widget.config.logoSemanticLabel,
                            webHtmlElementStrategy:
                                WebHtmlElementStrategy.prefer,
                          )
                        : Image.asset(
                            widget.config.logoAsset,
                            semanticLabel: widget.config.logoSemanticLabel,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      context.tr('appName'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 21,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (wide) ...[
                if (widget.config.onSection != null) ...[
                  TextButton(
                    onPressed: () => section('features'),
                    child: Text(context.tr('landingNavFeatures')),
                  ),
                  TextButton(
                    onPressed: () => section('how'),
                    child: Text(context.tr('landingNavHow')),
                  ),
                ],
                TextButton(
                  onPressed: () => NavigationService.go('/v1/catalog'),
                  child: Text(context.tr('workspaceBrowseQuizzes')),
                ),
                TextButton(
                  onPressed: download,
                  child: Text(context.tr('landingNavDownloads')),
                ),
                const SizedBox(width: 12),
                if (signedIn)
                  FilledButton(
                    onPressed: () => NavigationService.go('/v1/dashboard'),
                    child: Text(context.tr('workspaceOverview')),
                  )
                else ...[
                  TextButton(
                    onPressed: () => signIn(),
                    child: Text(context.tr('logIn')),
                  ),
                  FilledButton(
                    onPressed: () => signIn(signup: true),
                    child: Text(context.tr('signUp')),
                  ),
                ],
              ],
              if (wide) const InlineAppPreferences(),
              if (wide && signedIn)
                WorkspaceAccountMenu(
                  iconOnly: true,
                  includePreferences: false,
                  onLogout: widget.config.onLogout,
                ),
              if (!wide)
                IconButton(
                  key: const ValueKey('public-menu-button'),
                  tooltip: context.tr('menu'),
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openEndDrawer(),
                ),
              const SizedBox(width: 12),
            ],
          );
        },
      ),
    ),
  );
}

/// Public compact navigation follows Asodya's right-hand drawer. Preferences,
/// navigation and account actions share this one surface.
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
    this.onSection,
    this.sessionAware = true,
  });
  final String? currentTab;
  final VoidCallback? onHome, onAbout, onPlans, onLogin, onSignUp, onLogout;
  final ValueChanged<String>? onSection;
  final bool sessionAware;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: SessionService.instance,
    builder: (context, _) {
      final signedIn =
          sessionAware &&
          SessionService.instance.status == SessionStatus.authenticated;
      final scaffold = Scaffold.maybeOf(context);
      final wide =
          MediaQuery.sizeOf(context).width >=
          1280 * MediaQuery.textScalerOf(context).scale(16) / 16;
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

      return Drawer(
        key: const ValueKey('public-side-drawer'),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: kIsWeb
                          ? Image.network(
                              Uri.base
                                  .resolve(
                                    '/assets/lib/presentation/assets/img/temp_logo.png',
                                  )
                                  .toString(),
                              webHtmlElementStrategy:
                                  WebHtmlElementStrategy.prefer,
                            )
                          : Image.asset(
                              'lib/presentation/assets/img/temp_logo.png',
                            ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('appName'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('close'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (onSection != null) ...[
                      ListTile(
                        title: Text(context.tr('landingNavFeatures')),
                        onTap: () => run(() => onSection!('features')),
                      ),
                      ListTile(
                        title: Text(context.tr('landingNavHow')),
                        onTap: () => run(() => onSection!('how')),
                      ),
                    ],
                    ListTile(
                      title: Text(context.tr('workspaceBrowseQuizzes')),
                      onTap: () =>
                          run(() => NavigationService.go('/v1/catalog')),
                    ),
                    ListTile(
                      title: Text(context.tr('landingNavDownloads')),
                      onTap: () => run(
                        () => redirectToUrl(
                          Uri.parse(
                            app_settings.currentAppUrl,
                          ).resolve('/downloads/').toString(),
                        ),
                      ),
                    ),
                    if (signedIn) ...[
                      ListTile(
                        title: Text(context.tr('workspaceOverview')),
                        onTap: () =>
                            run(() => NavigationService.go('/v1/dashboard')),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          SessionService.instance.email ??
                              context.tr('unavailable'),
                        ),
                      ),
                      ListTile(
                        title: Text(context.tr('logout')),
                        onTap: () => run(onLogout ?? defaultLogout),
                      ),
                    ] else ...[
                      ListTile(
                        title: Text(context.tr('logIn')),
                        onTap: () => run(() => login(false)),
                      ),
                      ListTile(
                        title: Text(context.tr('signUp')),
                        onTap: () => run(() => login(true)),
                      ),
                    ],
                    const Divider(),
                    const AppPreferencesPanel(),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
