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
    this.maxActionLayoutWidth = 1100,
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
  List<Widget> menu(BuildContext context) {
    return [
      if (widget.config.onSection != null) ...[
        MenuItemButton(
          onPressed: () => section('features'),
          child: Text(context.tr('landingNavFeatures')),
        ),
        MenuItemButton(
          onPressed: () => section('how'),
          child: Text(context.tr('landingNavHow')),
        ),
      ],
      MenuItemButton(
        onPressed: () => NavigationService.go('/v1/catalog'),
        child: Text(context.tr('workspaceBrowseQuizzes')),
      ),
      MenuItemButton(
        onPressed: download,
        child: Text(context.tr('landingNavDownloads')),
      ),
      if (signedIn)
        MenuItemButton(
          onPressed: () => NavigationService.go('/v1/dashboard'),
          child: Text(context.tr('workspaceOverview')),
        )
      else ...[
        MenuItemButton(
          onPressed: () => signIn(),
          child: Text(context.tr('logIn')),
        ),
        MenuItemButton(
          onPressed: () => signIn(signup: true),
          child: Text(context.tr('signUp')),
        ),
      ],
      if (signedIn) ...[
        MenuItemButton(
          onPressed: null,
          child: Text(SessionService.instance.email ?? ''),
        ),
        MenuItemButton(
          onPressed: widget.config.onLogout ?? defaultLogout,
          child: Text(context.tr('logout')),
        ),
      ],
    ];
  }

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
              const AppPreferencesButton(),
              if (wide && signedIn) const WorkspaceAccountMenu(),
              if (!wide)
                MenuAnchor(
                  menuChildren: menu(context),
                  builder: (context, controller, child) => IconButton(
                    tooltip: context.tr('menu'),
                    icon: const Icon(Icons.menu),
                    onPressed: () => controller.isOpen
                        ? controller.close()
                        : controller.open(),
                  ),
                ),
              const SizedBox(width: 12),
            ],
          );
        },
      ),
    ),
  );
}

/// Compatibility drawer for old public hosts. The current header uses an
/// anchored menu so its trigger and popup stay together on narrow screens.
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
  });
  final String? currentTab;
  final VoidCallback? onHome, onAbout, onPlans, onLogin, onSignUp, onLogout;
  @override
  Widget build(BuildContext context) => Drawer(
    child: SafeArea(
      child: ListView(
        children: [
          ListTile(
            title: Text(context.tr('appName')),
            onTap: onHome ?? () => NavigationService.go('/'),
          ),
          ListTile(
            title: Text(context.tr('workspaceBrowseQuizzes')),
            onTap: () => NavigationService.go('/v1/catalog'),
          ),
          ListTile(
            title: Text(context.tr('landingNavDownloads')),
            onTap: () => redirectToUrl(
              Uri.parse(
                app_settings.currentAppUrl,
              ).resolve('/downloads/').toString(),
            ),
          ),
        ],
      ),
    ),
  );
}
