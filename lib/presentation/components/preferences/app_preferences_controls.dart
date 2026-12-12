import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Public navigation follows Asodya: one inline theme/language group.
class InlineAppPreferences extends StatelessWidget {
  const InlineAppPreferences({super.key});
  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesScope.maybeOf(context);
    if (preferences == null) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: context.tr('theme'),
          onPressed: () => preferences.setTheme(
            Theme.of(context).brightness == Brightness.dark
                ? ThemeMode.light
                : ThemeMode.dark,
          ),
          icon: Icon(
            Theme.of(context).brightness == Brightness.dark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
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
                minimumSize: const Size(40, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                backgroundColor: code == item.$1
                    ? Theme.of(context).colorScheme.secondaryContainer
                    : null,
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

/// The same existing choices are inline rows inside the account flyout/drawer.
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
        ('termsOfService', 'terms-of-service'),
        ('privacyPolicy', 'privacy-policy'),
      ])
        TextButton(
          onPressed: () => launchUrl(
            Uri.parse('https://asodya.com/${item.$2}'),
            mode: LaunchMode.externalApplication,
          ),
          child: Text(context.tr(item.$1)),
        ),
    ],
  );
}
