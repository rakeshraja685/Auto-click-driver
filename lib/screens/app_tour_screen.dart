import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// First-run walkthrough that explains the main features.
class AppTourScreen extends StatefulWidget {
  const AppTourScreen({super.key});

  @override
  State<AppTourScreen> createState() => _AppTourScreenState();
}

class _AppTourScreenState extends State<AppTourScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  static const List<_TourPage> _pages = [
    _TourPage(
      icon: Icons.touch_app_outlined,
      title: 'Welcome to AutoClicker Driver',
      body: 'A quick tour of what the app can do.',
    ),
    _TourPage(
      icon: Icons.play_circle_outline,
      title: 'Auto-accept control',
      body:
          'Start or stop from Home. The floating pill stays above your driver apps, and you can drag it to the edge to keep it out of the way.',
    ),
    _TourPage(
      icon: Icons.apps_outlined,
      title: 'Your driver apps',
      body:
          'Select the apps you work with. Uber, Ola, Rapido, Porter, Swiggy, Zomato, Zepto, Blinkit, Shadowfax, Borzo, Dunzo and BigBasket are built in; add others by package name.',
    ),
    _TourPage(
      icon: Icons.rule_outlined,
      title: 'Smart matching rules',
      body:
          'Order context guard, minimum fare and tap timing decide which orders get accepted. Advanced view IDs help when button text is not enough.',
    ),
    _TourPage(
      icon: Icons.science_outlined,
      title: 'Safe practice test',
      body:
          'Run the five validation cases to see what would be clicked. Nothing real is accepted.',
    ),
    _TourPage(
      icon: Icons.verified_user_outlined,
      title: 'Access and privacy',
      body:
          'Accessibility reads the screen and the overlay keeps controls visible. Everything runs on your phone and nothing is uploaded.',
    ),
    _TourPage(
      icon: Icons.settings_outlined,
      title: 'Make it yours',
      body:
          'Change language, theme, keywords, timing and more in Settings whenever you want.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() => Navigator.of(context).pop(true);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    final last = _page == _pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: TextButton(
                  onPressed: _finish,
                  child: Text(s.t('Skip')),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (index) => setState(() => _page = index),
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusXl),
                          ),
                          child: Icon(
                            page.icon,
                            size: 48,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          s.t(page.title),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          s.t(page.body),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? scheme.primary
                                : scheme.outlineVariant,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: last
                          ? _finish
                          : () => _controller.nextPage(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOut,
                              ),
                      child: Text(s.t(last ? 'Get started' : 'Next')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TourPage {
  const _TourPage({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;
}
