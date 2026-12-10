import 'package:autoclicker_driver/l10n/app_language.dart';
import 'package:autoclicker_driver/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('translates UI strings in English, Tamil and Hindi', () {
    expect(const AppStrings(AppLanguage.english).t('Settings'), 'Settings');
    expect(const AppStrings(AppLanguage.tamil).t('Settings'), 'அமைப்புகள்');
    expect(const AppStrings(AppLanguage.hindi).t('Settings'), 'सेटिंग्स');
  });

  test('fills placeholders', () {
    expect(
      const AppStrings(AppLanguage.english).t('{n} words', {'n': '3'}),
      '3 words',
    );
    expect(
      const AppStrings(AppLanguage.tamil).t('{n} words', {'n': '3'}),
      '3 சொற்கள்',
    );
  });

  test('selected language persists', () async {
    SharedPreferences.setMockInitialValues({});
    await LanguageController.instance.setLanguage(AppLanguage.hindi);
    expect(LanguageController.instance.language, AppLanguage.hindi);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_language'), 'hi');

    await LanguageController.instance.setLanguage(AppLanguage.english);
  });
}
