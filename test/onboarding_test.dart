import 'package:autoclicker_driver/l10n/app_language.dart';
import 'package:autoclicker_driver/screens/app_tour_screen.dart';
import 'package:autoclicker_driver/screens/language_selection_screen.dart';
import 'package:autoclicker_driver/screens/loading_screen.dart';
import 'package:autoclicker_driver/theme/app_theme.dart';
import 'package:autoclicker_driver/theme/theme_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first launch starts with language selection', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: LoadingScreen(themeController: ThemeController()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Choose your language'), findsOneWidget);
  });

  testWidgets('language selection persists the chosen language',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<bool>(
              builder: (_) => const LanguageSelectionScreen(),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('தமிழ்'));
    await tester.pump();
    await tester.tap(find.text('தொடர்'));
    await tester.pumpAndSettle();

    expect(LanguageController.instance.language, AppLanguage.tamil);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_language'), 'ta');

    await LanguageController.instance.setLanguage(AppLanguage.english);
  });

  testWidgets('tour explains every page and finishes', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppTourScreen()));
    expect(find.text('Welcome to AutoClicker Driver'), findsOneWidget);

    for (var i = 0; i < 6; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Make it yours'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });
}
