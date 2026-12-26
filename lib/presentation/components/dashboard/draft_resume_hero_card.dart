import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:flutter/material.dart';

/// Resume banner shown above the standby studies list pointing at the most
/// recently touched draft study, styled with asymmetric `0px` left accent
/// stripe (`AS3.RULE.02`).
class DraftResumeHeroCard extends StatelessWidget {
  const DraftResumeHeroCard({
    super.key,
    required this.study,
    required this.isDesktop,
    required this.onResume,
  });

  final Study study;
  final bool isDesktop;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;

    return AsodyaCard(
      accentEdge: AsodyaAccentEdge.left,
      accentColor: colors.brandPurple,
      maxWidth: null,
      padding: EdgeInsets.all(isDesktop ? 20 : 16),
      child: _buildContent(context, colors),
    );
  }

  Widget _buildContent(BuildContext context, AsodyaColorTokens colors) {
    final infoRow = Row(
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.brandPurple.withValues(alpha: 0.14),
            borderRadius: AsodyaRadius.controlBorder,
          ),
          child: AsodyaIcon(
            AsodyaIcons.play,
            color: colors.brandPurple,
            size: 20,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('resumeHeroTitle'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                study.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.inkPrimary,
                ),
              ),
              Text(
                context.tr('resumeHeroSubtitle'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final button = SizedBox(
      width: isDesktop ? null : double.infinity,
      child: ElevatedButton.icon(
        onPressed: onResume,
        icon: const AsodyaIcon(AsodyaIcons.arrowRight, size: 16),
        label: Text(context.tr('resumeHeroCta')),
      ),
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: infoRow),
          const SizedBox(width: 16),
          button,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [infoRow, const SizedBox(height: 14), button],
    );
  }
}
