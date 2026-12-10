import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Languages the app ships with.
enum AppLanguage { english, tamil, hindi }

extension AppLanguageInfo on AppLanguage {
  String get code => switch (this) {
        AppLanguage.english => 'en',
        AppLanguage.tamil => 'ta',
        AppLanguage.hindi => 'hi',
      };

  /// Name shown in the language picker, written in that language.
  String get nativeLabel => switch (this) {
        AppLanguage.english => 'English',
        AppLanguage.tamil => 'தமிழ்',
        AppLanguage.hindi => 'हिन्दी',
      };

  Locale get locale => Locale(code);

  static AppLanguage fromCode(String? code) => switch (code) {
        'ta' => AppLanguage.tamil,
        'hi' => AppLanguage.hindi,
        _ => AppLanguage.english,
      };
}

/// Holds the selected app language and persists it locally.
class LanguageController extends ChangeNotifier {
  LanguageController();

  /// Shared instance so screens can read/change it without extra wiring.
  static final LanguageController instance = LanguageController();

  static const String _key = 'app_language';

  AppLanguage _language = AppLanguage.english;
  bool _selected = false;

  AppLanguage get language => _language;

  /// True once the user (or a saved choice) has picked a language.
  bool get selected => _selected;

  Locale get locale => _language.locale;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_key);
      if (stored != null) {
        _language = AppLanguageInfo.fromCode(stored);
        _selected = true;
      } else {
        // First launch: follow the phone language when we support it.
        final systemCode =
            WidgetsBinding.instance.platformDispatcher.locale.languageCode;
        _language = AppLanguageInfo.fromCode(systemCode);
      }
      notifyListeners();
    } catch (_) {
      _language = AppLanguage.english;
    }
  }

  Future<void> setLanguage(AppLanguage value) async {
    if (_language == value && _selected) return;
    _language = value;
    _selected = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, value.code);
    } catch (_) {
      // Ignore persistence errors.
    }
  }
}
