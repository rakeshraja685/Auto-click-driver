import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import '../services/native_bridge.dart';
import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

class PermissionSetupScreen extends StatefulWidget {
  const PermissionSetupScreen({super.key});

  @override
  State<PermissionSetupScreen> createState() => _PermissionSetupScreenState();
}

class _PermissionSetupScreenState extends State<PermissionSetupScreen>
    with WidgetsBindingObserver {
  final _bridge = NativeBridge();
  PermissionStatus _status = const PermissionStatus();
  bool _acknowledged = false;
  bool _checking = true;
  String? _error;
  final Set<String> _attempted = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final status = await _bridge.checkPermissions(strict: true);
      if (!mounted) return;
      setState(() {
        _status = status;
        _checking = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'Could not check device access. Try again.';
      });
    }
  }

  Future<void> _request(String title, Future<void> Function() action) async {
    setState(() => _attempted.add(title));
    await action();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = context.semantic;
    final s = AppStrings.of(context);
    final count = (_status.accessibility ? 1 : 0) + (_status.overlay ? 1 : 0);

    final cards = <Widget>[
      Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        children: [
          _chip(
            theme,
            s.t('Step 1 of 2'),
            background: scheme.secondaryContainer,
            foreground: scheme.onSecondaryContainer,
          ),
          _chip(
            theme,
            s.t('{n} of 2 active', {'n': '$count'}),
            background: count == 2
                ? semantic.successContainer
                : semantic.warningContainer,
            foreground: count == 2
                ? semantic.onSuccessContainer
                : semantic.onWarningContainer,
          ),
        ],
      ),
      const SizedBox(height: 16),
      Text(s.t('Set up auto-accept'), style: theme.textTheme.headlineMedium),
      const SizedBox(height: 8),
      Text(
        s.t('Enable access so AutoClicker Driver can work with your selected apps.'),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: _featureIcon(
              theme,
              Icons.visibility_outlined,
              s.t('Reads screen'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _featureIcon(
              theme,
              Icons.touch_app_outlined,
              s.t('Taps Accept'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _featureIcon(
              theme,
              Icons.lock_outline,
              s.t('Stays private'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      _accessibilityCard(theme),
      const SizedBox(height: 16),
      _optionalGroup(theme),
      if (_error != null) ...[
        const SizedBox(height: 12),
        Text(s.t(_error!), style: TextStyle(color: scheme.error)),
      ],
      const SizedBox(height: 8),
      Center(
        child: TextButton.icon(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          label: Text(s.t('Check access again')),
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: AppStrings.of(context).t('Close'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close),
        ),
        title: Text(AppStrings.of(context).t('Setup')),
        shape: Border(
          bottom: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        children: MediaQuery.disableAnimationsOf(context)
            ? cards
            : cards
                .animate(interval: 30.ms)
                .fadeIn(duration: 240.ms)
                .slideY(begin: 0.03, end: 0),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton.icon(
            onPressed: !_checking && _error == null && _status.requiredGranted
                ? () async {
                    await _refresh();
                    if (context.mounted &&
                        _error == null &&
                        _status.requiredGranted) {
                      Navigator.of(context).pop(true);
                    }
                  }
                : null,
            icon: const Icon(Icons.arrow_forward),
            label: Text(
              _checking
                  ? AppStrings.of(context).t('Checking access…')
                  : AppStrings.of(context).t('Continue to Home'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _featureIcon(ThemeData theme, IconData icon, String label) {
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, size: 22, color: scheme.primary),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _accessibilityCard(ThemeData theme) {
    final scheme = theme.colorScheme;
    final semantic = context.semantic;
    final s = AppStrings.of(context);
    final granted = _status.accessibility;
    final attempted = _attempted.contains('Accessibility access');
    final statusText =
        granted ? s.t('Enabled') : attempted ? s.t('Try again') : s.t('Pending');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: granted ? semantic.success : scheme.primary,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.accessibility_new,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t('Accessibility access'),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      granted ? s.t('Required · enabled') : s.t('Required'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: granted ? semantic.success : scheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              _chip(
                theme,
                statusText,
                background: granted
                    ? semantic.successContainer
                    : semantic.warningContainer,
                foreground: granted
                    ? semantic.onSuccessContainer
                    : semantic.onWarningContainer,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            s.t('Allows the app to read on-screen content and tap matching order buttons.'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                _specRow(theme, Icons.check_circle_outline,
                    s.t('Android Accessibility Service')),
                Divider(height: 1, color: scheme.outlineVariant),
                _specRow(theme, Icons.extension_outlined,
                    s.t('AutoClicker Driver plugin')),
                Divider(height: 1, color: scheme.outlineVariant),
                _specRow(theme, Icons.visibility_outlined,
                    s.t('Screen content reader')),
                Divider(height: 1, color: scheme.outlineVariant),
                _specRow(theme, Icons.touch_app_outlined,
                    s.t('Order button tapper')),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Settings > Accessibility > AutoClicker Driver > Enable service',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (!granted) ...[
            const SizedBox(height: 12),
            _restrictedSettingsHelp(theme),
          ],
          if (!granted) ...[
            const SizedBox(height: 12),
            Material(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(8),
              child: CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  s.t('I understand AutoClicker Driver only reads screen content on selected driver apps to tap matching order buttons.'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                value: _acknowledged,
                onChanged: (value) =>
                    setState(() => _acknowledged = value ?? false),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _acknowledged
                    ? () => _request(
                          'Accessibility access',
                          _bridge.openAccessibilitySettings,
                        )
                    : null,
                child: Text(s.t('Open accessibility settings')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _restrictedSettingsHelp(ThemeData theme) {
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.gpp_maybe_outlined, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.t(
                    'If Android shows "Restricted setting", open App info, tap ⋮ and choose "Allow restricted settings", then try again.',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _bridge.openAppSettings,
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(s.t('Open app settings')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _optionalGroup(ThemeData theme) {
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _permissionRow(
            theme,
            icon: Icons.layers_outlined,
            title: s.t('Display over other apps'),
            label: s.t('Required'),
            subtitle: s.t('Keep a floating start and stop control above your app.'),
            granted: _status.overlay,
            attempted: _attempted.contains('Display over other apps'),
            actionLabel: s.t('Allow'),
            onTap: () => _request(
              'Display over other apps',
              _bridge.openOverlaySettings,
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          _permissionRow(
            theme,
            icon: Icons.battery_charging_full,
            title: s.t('Battery settings'),
            label: s.t('Recommended'),
            subtitle: s.t('Reduce interruptions while auto-accept is running.'),
            granted: _status.batteryOptimizationIgnored,
            attempted: _attempted.contains('Battery settings'),
            onTap: () => _request(
              'Battery settings',
              _bridge.requestIgnoreBatteryOptimizations,
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          _permissionRow(
            theme,
            icon: Icons.notifications_outlined,
            title: s.t('Notifications'),
            label: s.t('Recommended'),
            subtitle: s.t('Show running status and quick controls.'),
            granted: _status.notifications,
            attempted: _attempted.contains('Notifications'),
            onTap: () => _request(
              'Notifications',
              _bridge.requestNotifications,
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.t('You can skip recommended settings and change them later.'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _permissionRow(
    ThemeData theme, {
    required IconData icon,
    required String title,
    required String label,
    required String subtitle,
    required bool granted,
    required bool attempted,
    required VoidCallback onTap,
    String? actionLabel,
  }) {
    final scheme = theme.colorScheme;
    final semantic = context.semantic;
    final s = AppStrings.of(context);
    final status = granted
        ? s.t('Enabled')
        : attempted
            ? s.t('Try again')
            : label;

    return InkWell(
      onTap: granted ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Icon(icon, size: 22, color: scheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: label == s.t('Required')
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (granted || attempted)
              _chip(
                theme,
                status,
                background: granted
                    ? semantic.successContainer
                    : semantic.warningContainer,
                foreground: granted
                    ? semantic.onSuccessContainer
                    : semantic.onWarningContainer,
              )
            else if (actionLabel != null)
              OutlinedButton(
                onPressed: onTap,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: Text(actionLabel),
              )
            else
              Icon(
                Icons.chevron_right,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }

  Widget _specRow(ThemeData theme, IconData icon, String text) {
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget _chip(
    ThemeData theme,
    String text, {
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(color: foreground),
      ),
    );
  }
}
