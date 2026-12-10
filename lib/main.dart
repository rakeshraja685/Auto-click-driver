import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_language.dart';
import 'l10n/app_strings.dart';
import 'screens/loading_screen.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Start the ads SDK in the background; it must never delay the driver UI.
  MobileAds.instance.initialize();
  final themeController = ThemeController();
  await themeController.load();
  await LanguageController.instance.load();
  runApp(AutoClickerApp(themeController: themeController));
}

class AutoClickerApp extends StatelessWidget {
  const AutoClickerApp({super.key, required this.themeController});

  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        themeController,
        LanguageController.instance,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: 'AutoClicker Driver',
          debugShowCheckedModeBanner: false,
          themeMode: themeController.mode,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          locale: LanguageController.instance.locale,
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: const [
            AppStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: LoadingScreen(themeController: themeController),
        );
      },
    );
  }
}
