import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';

/// Compatibility host for legacy screens. Canonical pages use the shared shell.
class AttachmentAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AttachmentAppBar({
    super.key,
    this.title = '',
    this.currentTab = 'studies',
    this.maxActionLayoutWidth = 1100,
    this.onCertificates,
    this.onPlans,
    this.onSupport,
    this.onAbout,
    this.onLogout,
  });
  final String title;
  final String? currentTab;
  final double maxActionLayoutWidth;
  final VoidCallback? onCertificates, onPlans, onSupport, onAbout, onLogout;
  @override
  Size get preferredSize => const Size.fromHeight(AsodyaSpacing.topBarHeight);
  @override
  Widget build(BuildContext context) => WorkspaceAppBar(sectionTitle: title);
}

class AttachmentSideMenu extends StatelessWidget {
  const AttachmentSideMenu({
    super.key,
    this.currentTab,
    this.onCertificates,
    this.onPlans,
    this.onSupport,
    this.onAbout,
    this.onLogout,
  });
  final String? currentTab;
  final VoidCallback? onCertificates, onPlans, onSupport, onAbout, onLogout;
  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    final double drawerWidth = AsodyaSpacing.drawerWidthFor(
      MediaQuery.sizeOf(context).width,
    );
    return Drawer(
      width: drawerWidth,
      backgroundColor: colors.surfaceL1,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              height: AsodyaSpacing.mobileHeaderHeight,
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: colors.border)),
              ),
              child: Row(
                children: [
                  const AsodyaLogo(AsodyaAppId.certifications, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr('appName'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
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
            Expanded(
              child: ListView(
                children: [
                  for (final item in AuthenticatedShell.destinations)
                    ListTile(
                      leading: AsodyaIcon(item.$3, size: 18),
                      title: Text(context.tr(item.$2)),
                      onTap: () {
                        Navigator.of(context).pop();
                        NavigationService.go(item.$1);
                      },
                    ),
                ],
              ),
            ),
            const WorkspaceAccountMenu(),
          ],
        ),
      ),
    );
  }
}
