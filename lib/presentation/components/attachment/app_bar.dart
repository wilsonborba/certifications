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
  Widget build(BuildContext context) => Drawer(
    child: SafeArea(
      child: Column(
        children: [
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
