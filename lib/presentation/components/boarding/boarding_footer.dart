import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Canonical Asodya v3 public footer with locked Certifications logo, clean
/// title, Rule 29 single-line version stamp, and central links
/// (`Privacy`, `Terms`, `Consent`, `Support`, `About`).
class BoardingFooter extends StatelessWidget {
  const BoardingFooter({
    super.key,
    this.onAbout,
    this.onLogin,
    this.onSignUp,
  });

  final VoidCallback? onAbout;
  final VoidCallback? onLogin;
  final VoidCallback? onSignUp;

  Future<void> _openExternal(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;
    final labelStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: colors.inkMuted,
      fontWeight: FontWeight.w500,
    );
    final deployedAt = Settings.deployedAt;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: colors.surfaceL1,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AsodyaSpacing.contentMaxWidth,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 680;
              return Flex(
                direction: narrow ? Axis.vertical : Axis.horizontal,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: narrow
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const AsodyaLogo(
                            AsodyaAppId.certifications,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            context.tr('appName'),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (deployedAt != null)
                        AsodyaVersionLabel(
                          key: const Key('footer-build'),
                          version: Settings.buildName,
                          deployedAt: deployedAt,
                        )
                      else
                        Text(
                          Settings.buildLabel,
                          key: const Key('footer-build'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AsodyaTypography.monoStyle(
                            fontSize: 12,
                            color: colors.inkMuted,
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: narrow ? 16 : 0),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton(
                        key: const ValueKey('footer-privacy'),
                        onPressed: () =>
                            _openExternal(app_settings.asodyaPrivacyUrl),
                        child: Text(
                          context.tr('footerPrivacy'),
                          style: labelStyle,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('footer-terms'),
                        onPressed: () =>
                            _openExternal(app_settings.asodyaTermsUrl),
                        child: Text(
                          context.tr('footerTerms'),
                          style: labelStyle,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('footer-consent'),
                        onPressed: () =>
                            _openExternal(app_settings.asodyaConsentUrl),
                        child: Text(
                          context.tr('footerConsent'),
                          style: labelStyle,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('footer-support'),
                        onPressed: () => _openExternal(
                          app_settings.asodyaCertificationsSupportUrl,
                        ),
                        child: Text(
                          context.tr('support'),
                          style: labelStyle,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('footer-about'),
                        onPressed:
                            onAbout ??
                            () => _openExternal(app_settings.asodyaAboutUrl),
                        child: Text(
                          context.tr('about'),
                          style: labelStyle,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
