import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/services/legal_consent_service.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Native-only 3-step onboarding legal gate (`AS3.NATIVE.01`).
///
/// Shown on Android, iOS, Linux, and macOS before first sign-in until the user
/// reviews and explicitly accepts both Terms of Service and Privacy Policy.
class NativeLegalOnboardingScreen extends StatefulWidget {
  const NativeLegalOnboardingScreen({
    super.key,
    required this.onAccepted,
    this.service,
  });

  final VoidCallback onAccepted;
  final CertificationsLegalConsentService? service;

  @override
  State<NativeLegalOnboardingScreen> createState() =>
      _NativeLegalOnboardingScreenState();
}

class _NativeLegalOnboardingScreenState
    extends State<NativeLegalOnboardingScreen> {
  int _step = 0;
  bool _acceptedTerms = false;
  bool _acceptedPrivacy = false;
  bool _saving = false;

  CertificationsLegalConsentService get _service =>
      widget.service ?? CertificationsLegalConsentService.instance;

  bool get _canAccept => _acceptedTerms && _acceptedPrivacy && !_saving;

  Future<void> _openPolicy(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _complete() async {
    if (!_canAccept) return;
    setState(() => _saving = true);
    try {
      await _service.recordPreLoginAcceptance(
        termsOfService: _acceptedTerms,
        privacyPolicy: _acceptedPrivacy,
      );
      if (mounted) widget.onAccepted();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      key: const ValueKey('native-legal-onboarding'),
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final showCompanion = bounds.maxWidth >= 900 && !ext.minimal3dMode;
            final card = AsodyaCard(
              accentEdge: AsodyaAccentEdge.left,
              accentColor: colors.brandPurple,
              maxWidth: AsodyaSpacing.formMaxWidth,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const AsodyaLogo(AsodyaAppId.certifications, size: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          context.tr('appName'),
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      AsodyaBadge(
                        key: const ValueKey('onboarding-step-badge'),
                        label: context.trParams('nativeOnboardingStep', {
                          'current': '${_step + 1}',
                          'total': '3',
                        }),
                        tone: AsodyaBadgeTone.info,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 4,
                            color: i <= _step
                                ? colors.brandPurple
                                : colors.border,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildStepBody(context, colors, text),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_step > 0)
                        AsodyaButton(
                          key: const ValueKey('onboarding-back'),
                          label: context.tr('back'),
                          variant: AsodyaButtonVariant.secondary,
                          leading: const AsodyaIcon(
                            AsodyaIcons.arrowLeft,
                            size: 16,
                          ),
                          onPressed: _saving
                              ? null
                              : () => setState(() => _step--),
                        )
                      else
                        const SizedBox.shrink(),
                      if (_step < 2)
                        AsodyaButton(
                          key: const ValueKey('onboarding-next'),
                          label: context.tr('nativeOnboardingContinue'),
                          variant: AsodyaButtonVariant.primary,
                          trailing: const AsodyaIcon(
                            AsodyaIcons.arrowRight,
                            size: 16,
                          ),
                          onPressed: () => setState(() => _step++),
                        )
                      else
                        AsodyaButton(
                          key: const ValueKey('onboarding-accept'),
                          label: context.tr('nativeOnboardingAcceptAndContinue'),
                          variant: AsodyaButtonVariant.primary,
                          loading: _saving,
                          onPressed: _canAccept ? _complete : null,
                        ),
                    ],
                  ),
                ],
              ),
            );

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: showCompanion
                    ? ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Flexible(child: card),
                            const SizedBox(width: 40),
                            AsodyaFloatingAvatar.forState(
                              state: _step == 2
                                  ? AsodyaVisualState.security
                                  : AsodyaVisualState.welcome,
                              height: 240,
                            ),
                          ],
                        ),
                      )
                    : card,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStepBody(
    BuildContext context,
    AsodyaColorTokens colors,
    TextTheme text,
  ) {
    switch (_step) {
      case 0:
        return Column(
          key: const ValueKey('onboarding-step-1'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('nativeOnboardingWelcomeTitle'),
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              context.tr('nativeOnboardingWelcomeBody'),
              style: text.bodyMedium?.copyWith(color: colors.inkMuted),
            ),
            const SizedBox(height: 16),
            _BulletRow(
              icon: AsodyaIcons.document,
              text: context.tr('lpCardFilesBody'),
              color: colors.brandPurple,
            ),
            const SizedBox(height: 8),
            _BulletRow(
              icon: AsodyaIcons.shield,
              text: context.tr('lpCertificates1'),
              color: colors.brandGreen,
            ),
          ],
        );
      case 1:
        return Column(
          key: const ValueKey('onboarding-step-2'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('nativeOnboardingPrivacyTitle'),
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              context.tr('nativeOnboardingPrivacyBody'),
              style: text.bodyMedium?.copyWith(color: colors.inkMuted),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                AsodyaButton(
                  key: const ValueKey('onboarding-open-privacy'),
                  label: context.tr('privacyPolicy'),
                  variant: AsodyaButtonVariant.secondary,
                  size: AsodyaButtonSize.small,
                  trailing: const AsodyaIcon(
                    AsodyaIcons.externalLink,
                    size: 14,
                  ),
                  onPressed: () => _openPolicy(app_settings.asodyaPrivacyUrl),
                ),
                AsodyaButton(
                  key: const ValueKey('onboarding-open-consent'),
                  label: context.tr('consent'),
                  variant: AsodyaButtonVariant.secondary,
                  size: AsodyaButtonSize.small,
                  trailing: const AsodyaIcon(
                    AsodyaIcons.externalLink,
                    size: 14,
                  ),
                  onPressed: () => _openPolicy(app_settings.asodyaConsentUrl),
                ),
              ],
            ),
          ],
        );
      default:
        return Column(
          key: const ValueKey('onboarding-step-3'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('nativeOnboardingLegalTitle'),
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              context.tr('nativeOnboardingLegalBody'),
              style: text.bodyMedium?.copyWith(color: colors.inkMuted),
            ),
            const SizedBox(height: 16),
            CheckboxListTile(
              key: const ValueKey('onboarding-terms-checkbox'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _acceptedTerms,
              onChanged: _saving
                  ? null
                  : (v) => setState(() => _acceptedTerms = v ?? false),
              title: Text(context.tr('nativeOnboardingAcceptTerms')),
              secondary: IconButton(
                tooltip: context.tr('termsOfService'),
                onPressed: () => _openPolicy(app_settings.asodyaTermsUrl),
                icon: AsodyaIcon(
                  AsodyaIcons.externalLink,
                  size: 16,
                  color: colors.brandPurple,
                ),
              ),
            ),
            CheckboxListTile(
              key: const ValueKey('onboarding-privacy-checkbox'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _acceptedPrivacy,
              onChanged: _saving
                  ? null
                  : (v) => setState(() => _acceptedPrivacy = v ?? false),
              title: Text(context.tr('nativeOnboardingAcceptPrivacy')),
              secondary: IconButton(
                tooltip: context.tr('privacyPolicy'),
                onPressed: () => _openPolicy(app_settings.asodyaPrivacyUrl),
                icon: AsodyaIcon(
                  AsodyaIcons.externalLink,
                  size: 16,
                  color: colors.brandPurple,
                ),
              ),
            ),
          ],
        );
    }
  }
}

class _BulletRow extends StatelessWidget {
  const _BulletRow({
    required this.icon,
    required this.text,
    required this.color,
  });

  final AsodyaIconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: AsodyaIcon(icon, size: 16, color: color),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
      ),
    ],
  );
}
