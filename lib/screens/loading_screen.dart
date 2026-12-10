import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../services/native_bridge.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import 'home_screen.dart';
import 'language_selection_screen.dart';
import 'permission_setup_screen.dart';
import 'app_tour_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, required this.themeController});

  final ThemeController themeController;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    // Defer to the first frame: navigating or calling setState directly from
    // initState trips the navigator's build-phase lock.
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    if (!mounted) return;
    setState(() => _error = null);

    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    // 1. Language selection on first launch.
    if (prefs.getString('app_language') == null) {
      final chosen = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const LanguageSelectionScreen()),
      );
      if (!mounted) return;
      if (chosen != true) {
        setState(() => _error = 'Select a language to continue.');
        return;
      }
    }

    // 2. Permissions. The web build is used only for visual preview; native
    //    permissions do not exist there.
    if (!kIsWeb) {
      try {
        final permissions = await NativeBridge().checkPermissions(strict: true);
        if (!mounted) return;
        if (!permissions.requiredGranted ||
            !(prefs.getBool('permission_setup_seen') ?? false)) {
          final completed = await Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => const PermissionSetupScreen()));
          if (!mounted) return;
          if (completed != true) {
            setState(() => _error = 'Complete required access to continue.');
            return;
          }
          await prefs.setBool('permission_setup_seen', true);
        }
      } catch (_) {
        if (mounted) {
          setState(() =>
              _error = 'Could not connect to the device service. Try again.');
        }
        return;
      }
    }

    // 3. First-run feature tour.
    if (!(prefs.getBool('app_tour_seen') ?? false)) {
      if (!mounted) return;
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const AppTourScreen()),
      );
      if (!mounted) return;
      await prefs.setBool('app_tour_seen', true);
    }

    // 4. Home.
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => HomeScreen(themeController: widget.themeController),
      ),
    );
  }

  Future<void> _openSetup() async {
    final completed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const PermissionSetupScreen()));
    if (!mounted) return;
    if (completed == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('permission_setup_seen', true);
    }
    await _bootstrap();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    final failed = _error != null;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _logo(),
        const SizedBox(height: 32),
        Text(
          'AutoClicker Driver',
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(
          failed ? s.t(_error!) : s.t('Checking your setup…'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: failed ? scheme.error : scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 28),
        if (!failed)
          const SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(strokeWidth: 3.5),
          ),
        const SizedBox(height: 28),
        Container(
          width: 320,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _checkRow(theme, s.t('Native Kotlin engine'), trailing: 'check'),
              Divider(height: 1, color: scheme.outlineVariant),
              _checkRow(
                theme,
                s.t('Accessibility service'),
                trailing: failed ? s.t('Needed') : s.t('Checking'),
              ),
              Divider(height: 1, color: scheme.outlineVariant),
              _checkRow(
                theme,
                s.t('Selected driver apps'),
                trailing: failed ? s.t('Queued') : s.t('Ready'),
              ),
            ],
          ),
        ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: MediaQuery.disableAnimationsOf(context)
                        ? content
                        : content.animate().fadeIn(duration: 300.ms),
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: scheme.outlineVariant),
                  ),
                ),
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _openSetup,
                        child: Text(s.t('Go to Setup')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.secondaryContainer,
                          foregroundColor: scheme.onSecondaryContainer,
                        ),
                        onPressed: _bootstrap,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: Text(s.t('Retry')),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logo() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Image.asset(
        'assets/icons/app_icon.png',
        width: 96,
        height: 96,
        fit: BoxFit.cover,
      ),
    );
  }

  Widget _checkRow(
    ThemeData theme,
    String label, {
    required String trailing,
  }) {
    final scheme = theme.colorScheme;
    final semantic = context.semantic;
    final done = trailing == 'check';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: theme.textTheme.bodyMedium),
          ),
          if (done)
            Icon(
              Icons.check_circle,
              size: 18,
              color: semantic.success,
            )
          else
            Text(
              trailing,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.primary,
              ),
            ),
        ],
      ),
    );
  }
}
