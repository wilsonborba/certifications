import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:flutter/material.dart';

class AppPreferences extends ChangeNotifier {
  AppPreferences({LocalSourceAdapter? storage})
    : _storage =
          storage ??
          LocalSourceAdapter(namespace: 'certifications.preferences');
  final LocalSourceAdapter _storage;
  ThemeMode themeMode = ThemeMode.system;
  Locale? locale;
  bool suppressAnswerDisclosureWarning = false;
  bool sidebarCollapsed = false;

  Future<void> load() async {
    final stored = await _storage.read<Map<String, dynamic>>('preferences');
    if (stored == null) return;
    themeMode = ThemeMode.values.firstWhere(
      (item) => item.name == stored['theme'],
      orElse: () => ThemeMode.system,
    );
    final language = stored['language'] as String?;
    locale = language == null ? null : Locale(language);
    suppressAnswerDisclosureWarning =
        stored['suppress_answer_disclosure_warning'] == true;
    sidebarCollapsed = stored['sidebar_collapsed'] == true;
    notifyListeners();
  }

  Future<void> setTheme(ThemeMode value) async {
    themeMode = value;
    await _save();
    notifyListeners();
  }

  Future<void> setLocale(Locale? value) async {
    locale = value;
    await _save();
    notifyListeners();
  }

  Future<void> setSuppressAnswerDisclosureWarning(bool value) async {
    suppressAnswerDisclosureWarning = value;
    await _save();
    notifyListeners();
  }

  Future<void> setSidebarCollapsed(bool value) async {
    if (sidebarCollapsed == value) return;
    sidebarCollapsed = value;
    await _save();
    notifyListeners();
  }

  Future<void> _save() => _storage.upsert('preferences', {
    'theme': themeMode.name,
    'language': locale?.languageCode,
    'suppress_answer_disclosure_warning': suppressAnswerDisclosureWarning,
    'sidebar_collapsed': sidebarCollapsed,
  });
}

/// Makes the persisted interface choices available to every route and app bar
/// without duplicating local theme/language state in individual screens.
class AppPreferencesScope extends InheritedNotifier<AppPreferences> {
  const AppPreferencesScope({
    super.key,
    required AppPreferences preferences,
    required super.child,
  }) : super(notifier: preferences);

  static AppPreferences of(BuildContext context) {
    final scope = maybeOf(context);
    // The scope is installed by App.builder. Keeping a safe fallback makes
    // preference controls harmless when rendered in an isolated preview or
    // error surface, instead of crashing the whole app with a null check.
    return scope ?? AppPreferences();
  }

  static AppPreferences? maybeOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppPreferencesScope>();
    return scope?.notifier;
  }
}
