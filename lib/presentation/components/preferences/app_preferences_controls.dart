import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Inline theme and language group for drawers and menus.
class InlineAppPreferences extends StatelessWidget {
  const InlineAppPreferences({super.key});
  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesScope.maybeOf(context);
    if (preferences == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: context.tr('theme'),
          onPressed: () => preferences.setTheme(
            isDark ? ThemeMode.light : ThemeMode.dark,
          ),
          icon: AsodyaIcon(
            isDark ? AsodyaIcons.sun : AsodyaIcons.moon,
            size: 18,
          ),
        ),
        const LanguageChoices(),
      ],
    );
  }
}

class LanguageChoices extends StatelessWidget {
  const LanguageChoices({super.key});
  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesScope.maybeOf(context);
    if (preferences == null) return const SizedBox.shrink();
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;
    final code =
        preferences.locale?.languageCode ??
        Localizations.localeOf(context).languageCode;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in const [
          ('en', 'English'),
          ('pt', 'Português'),
          ('th', 'ไทย'),
        ])
          Semantics(
            selected: code == item.$1,
            child: TextButton(
              key: ValueKey('language-${item.$1}'),
              onPressed: () => preferences.setLocale(Locale(item.$1)),
              style: TextButton.styleFrom(
                minimumSize: const Size(38, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                backgroundColor: code == item.$1
                    ? colors.brandPurple.withValues(
                        alpha: ext.isDark ? 0.24 : 0.14,
                      )
                    : null,
                foregroundColor: code == item.$1
                    ? (ext.isDark ? colors.inkPrimary : colors.brandPurple)
                    : colors.inkMuted,
                shape: const RoundedRectangleBorder(
                  borderRadius: AsodyaRadius.controlBorder,
                ),
              ),
              child: Tooltip(
                message: item.$2,
                child: Text(item.$1.toUpperCase()),
              ),
            ),
          ),
      ],
    );
  }
}

/// Inline preference controls inside account panels and drawers.
class AppPreferencesPanel extends StatelessWidget {
  const AppPreferencesPanel({super.key, this.includeLegal = true});
  final bool includeLegal;
  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesScope.maybeOf(context);
    if (preferences == null) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile.adaptive(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          title: Text(context.tr('darkTheme')),
          value: Theme.of(context).brightness == Brightness.dark,
          onChanged: (dark) =>
              preferences.setTheme(dark ? ThemeMode.dark : ThemeMode.light),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(child: Text(context.tr('language'))),
              const LanguageChoices(),
            ],
          ),
        ),
        if (includeLegal) const LegalLinks(),
      ],
    );
  }
}

class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    children: [
      for (final item in [
        ('termsOfService', app_settings.asodyaTermsUrl),
        ('privacyPolicy', app_settings.asodyaPrivacyUrl),
        ('consent', app_settings.asodyaConsentUrl),
      ])
        TextButton(
          onPressed: () => launchUrl(
            Uri.parse(item.$2),
            mode: LaunchMode.externalApplication,
          ),
          child: Text(context.tr(item.$1)),
        ),
    ],
  );
}
