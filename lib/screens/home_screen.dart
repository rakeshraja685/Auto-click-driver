import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/driver_app.dart';
import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../services/native_bridge.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/add_package_dialog.dart';
import '../widgets/banner_ad_widget.dart';
import 'app_tour_screen.dart';
import 'permission_setup_screen.dart';
import 'test_sandbox_screen.dart';
import 'rules_screen.dart';
import 'history_screen.dart';

/// App shell: Home, Apps, Practice and Settings tabs.
///
/// Owns the shared [AppConfig] state so every tab edits the same native
/// configuration through [NativeBridge].
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.themeController});

  final ThemeController themeController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final NativeBridge _bridge = NativeBridge();

  final TextEditingController _keywordController = TextEditingController();
  final TextEditingController _viewIdController = TextEditingController();

  final RegExp _packagePattern = RegExp(
    r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$',
  );

  StreamSubscription<Map<String, dynamic>>? _eventSubscription;

  PermissionStatus _permissions = const PermissionStatus();
  AppConfig _config = AppConfig.defaults;
  bool _masterActive = false;
  int _acceptedCount = 0;
  bool _loading = true;
  bool _saving = false;
  String? _engineError;
  Set<String> _installedPackages = {};
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eventSubscription?.cancel();
    _editorRevision.dispose();
    _keywordController.dispose();
    _viewIdController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
    }
  }

  // ------------------------------------------------------------------
  // Bootstrap / native sync
  // ------------------------------------------------------------------

  Future<void> _bootstrap() async {
    try {
      final config = await _bridge.loadConfig();
      final permissions = await _bridge.checkPermissions();
      final installed = await _bridge.getInstalledDriverPackages();
      if (!mounted) return;
      setState(() {
        _config = config;
        _permissions = permissions;
        _masterActive = config.active;
        _acceptedCount = config.acceptedCount;
        _installedPackages = installed.toSet();
        _loading = false;
        _engineError = null;
      });
      await _eventSubscription?.cancel();
      _eventSubscription =
          _bridge.events.listen(_onNativeEvent, onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _engineError = 'Engine unavailable. Retry or review permissions.';
          _masterActive = false;
        });
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _masterActive = false;
        _engineError = 'Engine unavailable. Retry or review permissions.';
      });
      _showSnack('Could not load engine state: {error}', {'error': '$error'});
    }
  }

  void _onNativeEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final active = event['active'];
    final count = event['count'];
    setState(() {
      if (active is bool) _masterActive = active;
      if (count is num) _acceptedCount = count.toInt();
      if (event['type'] == 'status') {
        _config = AppConfig.fromMap({
          ..._config.toMap(),
          'active': _masterActive,
          'count': _acceptedCount,
          'configured': _config.configured,
          ...event
        });
        _engineError = null;
      }
    });
  }

  Future<void> _refreshPermissions() async {
    final permissions = await _bridge.checkPermissions();
    if (!mounted) return;
    setState(() => _permissions = permissions);
    await _bootstrap();
  }

  Future<void> _refreshInstalled() async {
    final installed = await _bridge.getInstalledDriverPackages();
    if (!mounted) return;
    setState(() => _installedPackages = installed.toSet());
    _showSnack(
      installed.isEmpty
          ? 'No known driver apps found on this phone.'
          : 'Scan finished: {n} installed.',
      installed.isEmpty ? null : {'n': '${installed.length}'},
    );
  }

  Future<bool> _updateConfig(AppConfig next) async {
    if (_saving) return false;
    setState(() => _saving = true);
    try {
      await _bridge.saveConfig(next);
      if (!mounted) return false;
      setState(() => _config = next);
      _editorRevision.value++;
      return true;
    } catch (error) {
      _showSnack('Could not save. Changes were not applied: {error}',
          {'error': '$error'});
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _onSandboxConfigChanged(AppConfig next) {
    if (!mounted) return;
    setState(() => _config = next);
    _editorRevision.value++;
  }

  // ------------------------------------------------------------------
  // Actions
  // ------------------------------------------------------------------

  Future<void> _toggleMaster() async {
    if (_saving) return;
    final permissions = await _bridge.checkPermissions();
    if (!mounted) return;
    setState(() => _permissions = permissions);

    if (!_masterActive) {
      if (!permissions.accessibility) {
        _showSnack('Finish setup first (step 1).');
        return;
      }
      if (!permissions.overlay) {
        _showSnack('Finish setup first (step 2).');
        return;
      }
    }

    if (!_masterActive && _config.packages.isEmpty) {
      _showSnack('Choose at least one driver app.');
      return;
    }
    final next = !_masterActive;
    HapticFeedback.heavyImpact();
    setState(() => _saving = true);
    try {
      await _bridge.saveConfig(_config);
      final state = await _bridge.setMasterActive(next);
      if (!mounted) return;
      setState(() {
        _masterActive = state.active;
        _config = _config.copyWith(
            active: state.active,
            health: state.health,
            serviceConnected: state.serviceConnected,
            attemptedCount: state.attemptedCount,
            unknownCount: state.unknownCount);
        _acceptedCount = state.acceptedCount;
      });
    } catch (error) {
      _showSnack('Could not change engine state: {error}', {'error': '$error'});
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _togglePackage(String packageName) async {
    final next = Set<String>.from(_config.packages);
    if (next.contains(packageName)) {
      next.remove(packageName);
    } else {
      next.add(packageName);
    }
    await _updateConfig(_config.copyWith(packages: next));
  }

  Future<void> _selectAllPackages() async {
    final packages = <String>{
      ...kDriverApps.map((app) => app.packageName),
      ..._config.packages,
    };
    await _updateConfig(_config.copyWith(packages: packages));
  }

  Future<void> _clearPackages() async {
    await _updateConfig(_config.copyWith(packages: const <String>{}));
  }

  Future<void> _addCustomPackage() async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => const AddPackageDialog(),
    );

    final packageName = (value ?? '').trim();
    if (packageName.isEmpty) return;
    if (!_packagePattern.hasMatch(packageName)) {
      _showSnack('Wrong app ID. Example: com.example.app');
      return;
    }
    if (_config.packages.contains(packageName)) {
      _showSnack('This app is already added.');
      return;
    }
    await _updateConfig(
      _config.copyWith(packages: {..._config.packages, packageName}),
    );
  }

  Future<void> _removeCustomPackage(String packageName) async {
    final next = Set<String>.from(_config.packages)..remove(packageName);
    await _updateConfig(_config.copyWith(packages: next));
  }

  Future<void> _setHumanized(bool humanized) async {
    await _updateConfig(
      _config.copyWith(
        minDelayMs: humanized ? 200 : 0,
        maxDelayMs: humanized ? 450 : 0,
      ),
    );
  }

  String _formatFare(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  Future<void> _setMinFare(double value) async {
    await _updateConfig(_config.copyWith(minFare: value < 0 ? 0 : value));
  }

  Future<void> _addKeyword() async {
    final keyword = _keywordController.text.trim();
    if (keyword.isEmpty) return;
    final duplicate = _config.keywords.any(
      (existing) => existing.toLowerCase() == keyword.toLowerCase(),
    );
    if (duplicate) {
      _keywordController.clear();
      return;
    }
    _keywordController.clear();
    await _updateConfig(
      _config.copyWith(keywords: [..._config.keywords, keyword]),
    );
  }

  Future<void> _removeKeyword(String keyword) async {
    if (_config.keywords.length <= 1) {
      _showSnack('Keep at least one button word.');
      return;
    }
    await _updateConfig(
      _config.copyWith(
        keywords: _config.keywords.where((item) => item != keyword).toList(),
      ),
    );
  }

  Future<void> _addViewId() async {
    final viewId = _viewIdController.text.trim();
    if (viewId.isEmpty) return;
    if (_config.viewIds.contains(viewId)) {
      _viewIdController.clear();
      return;
    }
    _viewIdController.clear();
    await _updateConfig(
      _config.copyWith(viewIds: [..._config.viewIds, viewId]),
    );
  }

  Future<void> _removeViewId(String viewId) async {
    await _updateConfig(
      _config.copyWith(
        viewIds: _config.viewIds.where((item) => item != viewId).toList(),
      ),
    );
  }

  void _showSnack(String message, [Map<String, String>? args]) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(AppStrings.of(context).t(message, args)),
      ));
  }

  Future<void> _openPermissions() async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(builder: (_) => const PermissionSetupScreen()),
    );
    await _refreshPermissions();
  }

  String get _testPackage {
    if (_config.packages.isNotEmpty) return _config.packages.first;
    return kDriverApps.first.packageName;
  }

  String get _monitoringLabel {
    final s = AppStrings.of(context);
    final named = kDriverApps
        .where((app) => _config.packages.contains(app.packageName))
        .map((app) => app.name)
        .toList();
    final custom = _config.packages.length - named.length;
    if (named.isEmpty && custom <= 0) {
      return s.t('No driver apps selected yet');
    }
    final parts = <String>[...named];
    if (custom > 0) {
      parts.add(custom == 1
          ? s.t('{n} custom app', {'n': '1'})
          : s.t('{n} custom apps', {'n': '$custom'}));
    }
    final joined = parts.length == 1
        ? parts.first
        : '${parts.sublist(0, parts.length - 1).join(', ')} ${s.t('and')} ${parts.last}';
    return s.t('Monitoring {apps}', {'apps': joined});
  }

  // ------------------------------------------------------------------
  // Shell
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _topBar(theme),
            const BannerAdWidget(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : AnimatedSwitcher(
                      duration: Duration(
                        milliseconds:
                            MediaQuery.disableAnimationsOf(context) ? 0 : 180,
                      ),
                      child: KeyedSubtree(
                        key: ValueKey<int>(_tab),
                        child: _tabBody(theme),
                      ),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (index) {
            HapticFeedback.selectionClick();
            setState(() => _tab = index);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: AppStrings.of(context).t('Home'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.apps_outlined),
              selectedIcon: const Icon(Icons.apps),
              label: AppStrings.of(context).t('Apps'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.science_outlined),
              selectedIcon: const Icon(Icons.science),
              label: AppStrings.of(context).t('Practice'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: AppStrings.of(context).t('Settings'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabBody(ThemeData theme) {
    switch (_tab) {
      case 1:
        return _buildAppsTab(theme);
      case 2:
        return TestSandboxScreen(
          packageName: _testPackage,
          embedded: true,
          onConfigChanged: _onSandboxConfigChanged,
        );
      case 3:
        return _buildSettingsTab(theme);
      default:
        return _buildHomeTab(theme);
    }
  }

  Widget _topBar(ThemeData theme) {
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: s.t('Settings'),
          onPressed: () => setState(() => _tab = 3),
          icon: const Icon(Icons.settings_outlined),
        ),
        IconButton(
          tooltip: s.t('Permissions and alerts'),
          onPressed: _openPermissions,
          icon: const Icon(Icons.notifications_outlined),
        ),
      ],
    );

    final Widget leading = switch (_tab) {
      0 => Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.touch_app_outlined,
                size: 20,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'AutoClicker Driver',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge,
              ),
            ),
          ],
        ),
      1 => Text(s.t('Apps'), style: theme.textTheme.headlineMedium),
      2 => Text(s.t('Practice Test'), style: theme.textTheme.titleLarge),
      _ => Text(s.t('Settings'), style: theme.textTheme.headlineMedium),
    };

    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(child: leading),
          actions,
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Home
  // ------------------------------------------------------------------

  Widget _buildHomeTab(ThemeData theme) {
    return RefreshIndicator(
      onRefresh: _refreshPermissions,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          if (!_permissions.requiredGranted) ...[
            _setupBanner(theme),
            const SizedBox(height: 16),
          ],
          _autoAcceptCard(theme),
          const SizedBox(height: 24),
          _engineControls(theme),
          const SizedBox(height: 24),
          _configSection(theme),
          const SizedBox(height: 24),
          _privacyFooter(theme),
        ],
      ),
    );
  }

  Widget _autoAcceptCard(ThemeData theme) {
    final scheme = theme.colorScheme;
    final semantic = context.semantic;
    final s = AppStrings.of(context);
    final active = _masterActive;
    final ready = _permissions.requiredGranted && _config.packages.isNotEmpty;

    return _surfaceCard(
      theme,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _statusPill(
                      theme,
                      icon: active
                          ? Icons.play_circle_fill
                          : ready
                              ? Icons.check_circle
                              : Icons.warning_amber_rounded,
                      label: active
                          ? s.t(_config.monitorOnly
                              ? 'Monitoring without taps'
                              : 'Auto-accept running')
                          : ready
                              ? s.t('Ready to start')
                              : s.t('Setup required'),
                      background: active
                          ? scheme.primaryContainer
                          : ready
                              ? semantic.successContainer
                              : semantic.warningContainer,
                      foreground: active
                          ? scheme.onPrimaryContainer
                          : ready
                              ? semantic.onSuccessContainer
                              : semantic.onWarningContainer,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _monitoringLabel,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      '$_acceptedCount',
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  Text(
                    s.t('Confirmed'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: active ? scheme.error : scheme.primary,
                foregroundColor: active ? scheme.onError : scheme.onPrimary,
              ),
              onPressed: active || ready ? _toggleMaster : null,
              icon: Icon(
                active ? Icons.stop_rounded : Icons.play_arrow_rounded,
                size: 20,
              ),
              label: Text(
                active
                    ? s.t('Stop auto-accept')
                    : s.t(_config.monitorOnly
                        ? 'Start monitor'
                        : 'Start auto-accept'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: scheme.outlineVariant),
          Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: 18,
                color: _permissions.requiredGranted
                    ? semantic.success
                    : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _permissions.requiredGranted
                      ? s.t('Accessibility & overlay active')
                      : s.t('Accessibility or overlay not enabled'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton(
                onPressed: _openPermissions,
                child: Text(s.t('Review')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _engineControls(ThemeData theme) {
    final s = AppStrings.of(context);
    return _surfaceCard(theme,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.t(
                'Compatibility unverified. Validate offers in Monitor mode.')),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.t('Monitor mode')),
                subtitle: Text(s.t('Evaluate offers without tapping')),
                value: _config.monitorOnly,
                onChanged: _saving
                    ? null
                    : (value) =>
                        _updateConfig(_config.copyWith(monitorOnly: value))),
            Text(_engineError == null
                ? '${s.t('Service health')}: ${s.t(_config.health)} ? ${s.t(_config.serviceConnected ? 'Connected' : 'Disconnected')}'
                : s.t(_engineError!)),
            Text(
                '${s.t('Attempts')}: ${_config.attemptedCount} ? ${s.t('Unknown')}: ${_config.unknownCount} ? ${s.t('Confirmed')}: $_acceptedCount'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              TextButton(
                  onPressed: _bootstrap, child: Text(s.t('Retry connection'))),
              TextButton(
                  onPressed: _openPermissions,
                  child: Text(s.t('Review permissions'))),
              OutlinedButton(
                  onPressed: () async {
                    await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => RulesScreen(
                            config: _config, onSave: _updateConfig)));
                  },
                  child: Text(s.t('Rules and shift'))),
              OutlinedButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const HistoryScreen())),
                  child: Text(s.t('Decision history'))),
            ]),
          ],
        ));
  }

  Widget _setupBanner(ThemeData theme) {
    final semantic = context.semantic;
    final s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: semantic.warningContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: semantic.onWarningContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              s.t('Access needed. Finish setup before starting.'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.onWarningContainer,
              ),
            ),
          ),
          TextButton(
            onPressed: _openPermissions,
            style: TextButton.styleFrom(
              foregroundColor: semantic.onWarningContainer,
            ),
            child: Text(s.t('Review')),
          ),
        ],
      ),
    );
  }

  Widget _configSection(ThemeData theme) {
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s.t('Configuration & Rules'),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _tab = 2),
              child: Text(s.t('Practice test')),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _listGroup(theme, [
          _actionRow(
            theme,
            icon: Icons.apps_outlined,
            title: s.t('Selected apps'),
            subtitle: _config.packages.isEmpty
                ? s.t('No driver apps configured')
                : s.t('{n} driver apps configured',
                    {'n': '${_config.packages.length}'}),
            onTap: () => setState(() => _tab = 1),
          ),
          _actionRow(
            theme,
            icon: Icons.payments_outlined,
            title: s.t('Minimum fare'),
            subtitle: _config.minFare <= 0
                ? s.t('Any amount')
                : s.t('{fare} or above',
                    {'fare': '₹${_formatFare(_config.minFare)}'}),
            onTap: () => _openEditor(s.t('Minimum fare'), _buildFareCard),
          ),
          _actionRow(
            theme,
            icon: Icons.timer_outlined,
            title: s.t('Tap timing'),
            subtitle: _config.humanized
                ? s.t('Delayed, 200–450 ms')
                : s.t('Instant, no added delay'),
            onTap: () => _openEditor(s.t('Tap timing'), _buildSpeedPicker),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 22,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.t('Order context guard'),
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        s.t('Checks for order details before tapping'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _config.requireOrderContext,
                  onChanged: (value) => _updateConfig(
                    _config.copyWith(requireOrderContext: value),
                  ),
                ),
              ],
            ),
          ),
        ]),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Apps tab
  // ------------------------------------------------------------------

  Widget _buildAppsTab(ThemeData theme) {
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    final knownPackages = kDriverApps.map((app) => app.packageName).toSet();
    final apps = [...kDriverApps]..sort((a, b) {
        final ai = _installedPackages.contains(a.packageName) ? 0 : 1;
        final bi = _installedPackages.contains(b.packageName) ? 0 : 1;
        return ai - bi;
      });
    final customPackages = _config.packages
        .where((package) => !knownPackages.contains(package))
        .toList()
      ..sort();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        Row(
          children: [
            Text(s.t('Installed apps'), style: theme.textTheme.titleMedium),
            const SizedBox(width: 8),
            _countBadge(theme, '${_installedPackages.length}'),
            const Spacer(),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: const StadiumBorder(),
              ),
              onPressed: _refreshInstalled,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(s.t('Scan')),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: s.t('Add another app'),
              style: IconButton.styleFrom(
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.onPrimaryContainer,
              ),
              onPressed: _addCustomPackage,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _listGroup(theme, [
          for (final app in apps) _appRow(theme, app),
          for (final package in customPackages) _customAppRow(theme, package),
        ]),
        const SizedBox(height: 16),
        Text(
          s.t('Apps marked "Not on phone" can still be selected now; the engine '
              'uses them once the app is installed.'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _appRow(ThemeData theme, DriverApp app) {
    final scheme = theme.colorScheme;
    final semantic = context.semantic;
    final s = AppStrings.of(context);
    final selected = _config.packages.contains(app.packageName);
    final installed = _installedPackages.contains(app.packageName);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: Icon(
              _appIcon(app.packageName),
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        app.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _smallBadge(
                      theme,
                      selected
                          ? s.t('Selected')
                          : installed
                              ? s.t('Installed')
                              : s.t('Not installed'),
                      background: selected
                          ? semantic.successContainer
                          : scheme.surfaceContainerHigh,
                      foreground: selected
                          ? semantic.onSuccessContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ],
                ),
                Text(
                  '${app.packageName} · ${s.t(installed ? 'On phone' : 'Not on phone')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: selected,
            onChanged: (_) {
              HapticFeedback.selectionClick();
              _togglePackage(app.packageName);
            },
          ),
        ],
      ),
    );
  }

  Widget _customAppRow(ThemeData theme, String packageName) {
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: Icon(
              Icons.android,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('Custom package'), style: theme.textTheme.titleSmall),
                Text(
                  packageName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: s.t('Remove'),
            onPressed: () => _removeCustomPackage(packageName),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  IconData _appIcon(String packageName) {
    return switch (packageName) {
      'com.ubercab.driver' => Icons.local_taxi_outlined,
      'com.olacabs.oladriver' => Icons.directions_car_outlined,
      'com.rapido.rider' => Icons.two_wheeler_outlined,
      'com.theporter.android.driverapp' => Icons.local_shipping_outlined,
      'in.swiggy.deliveryapp' => Icons.delivery_dining_outlined,
      'com.application.zomato.delivery' => Icons.restaurant_outlined,
      'com.zepto.rider' => Icons.bolt,
      'app.blinkit.onboarding' => Icons.storefront_outlined,
      'in.shadowfax.gandalf' => Icons.inventory_2_outlined,
      'global.dostavista.courier' => Icons.local_post_office_outlined,
      'runner.dunzo.com.dunzo_runner' => Icons.shopping_bag_outlined,
      'com.bigbasket.dapp.activity' => Icons.shopping_basket_outlined,
      _ => Icons.android,
    };
  }

  // ------------------------------------------------------------------
  // Settings tab
  // ------------------------------------------------------------------

  Widget _buildSettingsTab(ThemeData theme) {
    final scheme = theme.colorScheme;
    final semantic = context.semantic;
    final s = AppStrings.of(context);
    final knownPackages = kDriverApps.map((app) => app.packageName).toSet();
    final customCount = _config.packages
        .where((package) => !knownPackages.contains(package))
        .length;
    final modeLabel = switch (widget.themeController.mode) {
      ThemeMode.dark => 'Dark',
      ThemeMode.light => 'Light',
      ThemeMode.system => 'System',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        _settingsSection(theme, s.t('Appearance'), [
          _actionRow(
            theme,
            icon: Icons.light_mode_outlined,
            title: s.t('Theme'),
            subtitle: s.t('Choose light or dark interface appearance'),
            badge: s.t(modeLabel),
            onTap: () => _openEditor(s.t('Theme'), _buildThemePicker),
          ),
          _actionRow(
            theme,
            icon: Icons.translate,
            title: s.t('Language'),
            subtitle: s.t('Choose the language used across the app'),
            badge: LanguageController.instance.language.nativeLabel,
            onTap: () => _openEditor(s.t('Language'), _buildLanguagePicker),
          ),
          _actionRow(
            theme,
            icon: Icons.tour_outlined,
            title: s.t('App tour'),
            subtitle: s.t('Review what each feature does'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AppTourScreen()),
            ),
          ),
        ]),
        const SizedBox(height: 24),
        _settingsSection(theme, s.t('Automation Engine'), [
          _actionRow(
            theme,
            icon: Icons.verified_user_outlined,
            title: s.t('Permissions status'),
            subtitle: s.t('Review accessibility and overlay access'),
            badge: _permissions.requiredGranted
                ? s.t('All required active')
                : s.t('Needs setup'),
            badgeBackground: _permissions.requiredGranted
                ? semantic.successContainer
                : semantic.warningContainer,
            badgeForeground: _permissions.requiredGranted
                ? semantic.onSuccessContainer
                : semantic.onWarningContainer,
            onTap: _openPermissions,
          ),
          _switchRow(
            theme,
            icon: Icons.shield_outlined,
            title: s.t('Order context guard'),
            subtitle: s.t('Checks for order details before tapping'),
            value: _config.requireOrderContext,
            onChanged: (value) => _updateConfig(
              _config.copyWith(requireOrderContext: value),
            ),
          ),
          _actionRow(
            theme,
            icon: Icons.timer_outlined,
            title: s.t('Tap timing'),
            subtitle: s.t('Wait time before executing tap action'),
            badge: _config.humanized ? s.t('Delayed') : s.t('Instant'),
            onTap: () => _openEditor(s.t('Tap timing'), _buildSpeedPicker),
          ),
          _actionRow(
            theme,
            icon: Icons.payments_outlined,
            title: s.t('Minimum fare'),
            subtitle: s.t('Accept matching orders at or above this amount'),
            badge: _config.minFare <= 0
                ? s.t('Any fare')
                : '₹${_formatFare(_config.minFare)}',
            onTap: () => _openEditor(s.t('Minimum fare'), _buildFareCard),
          ),
        ]),
        const SizedBox(height: 24),
        _settingsSection(theme, s.t('Targeting & Keywords'), [
          _actionRow(
            theme,
            icon: Icons.text_fields,
            title: s.t('Matching button words'),
            subtitle: s.t('Keywords triggering the auto-clicker'),
            badge: s.t('{n} words', {'n': '${_config.keywords.length}'}),
            onTap: () =>
                _openEditor(s.t('Matching button words'), _buildKeywords),
          ),
          _actionRow(
            theme,
            icon: Icons.code,
            title: s.t('Advanced button view IDs'),
            subtitle: s.t('Target specific Android accessibility nodes'),
            badge: _config.viewIds.isEmpty
                ? s.t('Default engine')
                : s.t('{n} custom', {'n': '${_config.viewIds.length}'}),
            onTap: () => _openEditor(s.t('Button view IDs'), _buildViewIds),
          ),
          _actionRow(
            theme,
            icon: Icons.android,
            title: s.t('Custom app packages'),
            subtitle: s.t('Add unlisted packages via package name'),
            badge: customCount == 0
                ? s.t('None added')
                : s.t('{n} added', {'n': '$customCount'}),
            onTap: () =>
                _openEditor(s.t('Custom app packages'), _buildCustomApps),
          ),
          _actionRow(
            theme,
            icon: Icons.science_outlined,
            title: s.t('Safe practice test'),
            subtitle: s.t('Verify matching rules without real orders'),
            onTap: () => setState(() => _tab = 2),
          ),
        ]),
        const SizedBox(height: 24),
        _privacyFooter(theme),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'AutoClicker Driver · v1.0.0',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _settingsSection(
    ThemeData theme,
    String title,
    List<Widget> rows,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        _listGroup(theme, rows),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Shared row widgets
  // ------------------------------------------------------------------

  Widget _surfaceCard(ThemeData theme, {required Widget child}) {
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }

  Widget _listGroup(ThemeData theme, List<Widget> children) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Divider(height: 1, color: theme.colorScheme.outlineVariant),
        );
      }
      rows.add(children[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }

  Widget _actionRow(
    ThemeData theme, {
    required IconData icon,
    required String title,
    required String subtitle,
    String? badge,
    Color? badgeBackground,
    Color? badgeForeground,
    required VoidCallback onTap,
  }) {
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 22, color: scheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(title, style: theme.textTheme.titleSmall),
                      if (badge != null)
                        _smallBadge(
                          theme,
                          badge,
                          background:
                              badgeBackground ?? scheme.surfaceContainerHigh,
                          foreground:
                              badgeForeground ?? scheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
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

  Widget _switchRow(
    ThemeData theme, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Icon(icon, size: 22, color: scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _countBadge(ThemeData theme, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }

  Widget _smallBadge(
    ThemeData theme,
    String text, {
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall?.copyWith(color: foreground),
      ),
    );
  }

  Widget _statusPill(
    ThemeData theme, {
    required IconData icon,
    required String label,
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }

  Widget _privacyFooter(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.lock_outline,
          size: 16,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            AppStrings.of(context).t(
              'Works only on your phone. Nothing is sent anywhere. Use only where your company allows it.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Editors (modal bottom sheets)
  // ------------------------------------------------------------------

  final ValueNotifier<int> _editorRevision = ValueNotifier(0);

  Future<void> _openEditor(
      String title, Widget Function(ThemeData) builder) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => ValueListenableBuilder<int>(
        valueListenable: _editorRevision,
        builder: (_, revision, child) => SafeArea(
            child: Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
          child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8),
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(title,
                            style:
                                Theme.of(sheetContext).textTheme.headlineSmall),
                        const SizedBox(height: 20),
                        builder(Theme.of(sheetContext)),
                        const SizedBox(height: 20),
                        FilledButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            child: Text(AppStrings.of(sheetContext).t('Done'))),
                      ]))),
        )),
      ),
    );
  }

  Widget _panel(ThemeData theme, {required Widget child, Color? border}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: border ?? theme.colorScheme.outlineVariant,
          width: border == null ? 1 : 2,
        ),
      ),
      child: Material(color: Colors.transparent, child: child),
    );
  }

  Widget _buildFareCard(ThemeData theme) {
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    final fare = _config.minFare;
    final off = fare <= 0;

    Widget stepButton(IconData icon, double delta) => SizedBox(
          width: 60,
          height: 60,
          child: IconButton.filledTonal(
            iconSize: 30,
            onPressed: () {
              HapticFeedback.selectionClick();
              _setMinFare(((fare + delta) / 10).round() * 10);
            },
            icon: Icon(icon),
          ),
        );

    return _panel(
      theme,
      child: Column(
        children: [
          Row(
            children: [
              stepButton(Icons.remove, -10),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      off ? s.t('Any price') : '₹${_formatFare(fare)}',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: off ? scheme.onSurfaceVariant : null,
                      ),
                    ),
                    Text(
                      off ? s.t('All orders accepted') : s.t('or more'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              stepButton(Icons.add, 10),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final v in const [0.0, 50.0, 100.0, 150.0, 200.0])
                ChoiceChip(
                  label: Text(v == 0 ? s.t('Any') : '₹${v.toInt()}'),
                  selected: fare == v,
                  onSelected: (_) => _setMinFare(v),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSpeedPicker(ThemeData theme) {
    final s = AppStrings.of(context);
    Widget option(String title, String help, IconData icon, bool value) {
      final selected = _config.humanized == value;
      final scheme = theme.colorScheme;
      return Expanded(
        child: Material(
          color: selected
              ? scheme.primary.withValues(alpha: 0.12)
              : theme.cardTheme.color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _setHumanized(value),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Icon(icon,
                      size: 30,
                      color: selected ? scheme.primary : scheme.outline),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    help,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        option(s.t('Instant'), s.t('No added delay'), Icons.bolt, false),
        const SizedBox(width: 10),
        option(s.t('Delayed'), s.t('Wait 200–450 ms'), Icons.directions_walk,
            true),
      ],
    );
  }

  Widget _buildKeywords(ThemeData theme) {
    final s = AppStrings.of(context);
    final hint = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.t('The app taps a button containing one of these words.'),
            style: hint),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _config.keywords.map((keyword) {
            return InputChip(
              label: Text(keyword),
              onDeleted: () => _removeKeyword(keyword),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        _addRow(_keywordController, s.t('Add word, e.g. Accept'), _addKeyword),
      ],
    );
  }

  Widget _buildViewIds(ThemeData theme) {
    final s = AppStrings.of(context);
    final hint = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.t('Optional. Target a specific button instead of matching its text.'),
          style: hint,
        ),
        const SizedBox(height: 4),
        Text(
          'e.g. com.ubercab.driver:id/ub__dispatch_accept_button',
          style: hint?.copyWith(fontFamily: 'monospace'),
        ),
        const SizedBox(height: 12),
        if (_config.viewIds.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _config.viewIds.map((viewId) {
              return InputChip(
                label: Text(viewId,
                    style: const TextStyle(fontFamily: 'monospace')),
                onDeleted: () => _removeViewId(viewId),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
        ],
        _addRow(_viewIdController, s.t('package:id/view_id'), _addViewId),
      ],
    );
  }

  Widget _buildCustomApps(ThemeData theme) {
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    final knownPackages = kDriverApps.map((app) => app.packageName).toSet();
    final customPackages = _config.packages
        .where((package) => !knownPackages.contains(package))
        .toList()
      ..sort();
    final hint = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.t('Add an app ID if your driver app is not in the built-in list.'),
          style: hint,
        ),
        const SizedBox(height: 12),
        if (customPackages.isEmpty)
          Text(s.t('No custom packages added yet.'), style: hint)
        else
          ...customPackages.map(
            (package) => ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.android),
              title: Text(
                package,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
              trailing: IconButton(
                tooltip: s.t('Remove'),
                onPressed: () => _removeCustomPackage(package),
                icon: const Icon(Icons.close),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _addCustomPackage,
              icon: const Icon(Icons.add),
              label: Text(s.t('Add app')),
            ),
            TextButton(
              onPressed: _selectAllPackages,
              child: Text(s.t('Select all')),
            ),
            TextButton(
              onPressed: _clearPackages,
              child: Text(s.t('Clear all')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildThemePicker(ThemeData theme) {
    final current = widget.themeController.mode;
    final s = AppStrings.of(context);
    return _listGroup(theme, [
      _themeOption(
        theme,
        mode: ThemeMode.system,
        icon: Icons.brightness_auto_outlined,
        title: s.t('System default'),
        subtitle: s.t('Follow the phone appearance'),
        selected: current == ThemeMode.system,
      ),
      _themeOption(
        theme,
        mode: ThemeMode.light,
        icon: Icons.light_mode_outlined,
        title: s.t('Light'),
        subtitle: s.t('Always use the light interface'),
        selected: current == ThemeMode.light,
      ),
      _themeOption(
        theme,
        mode: ThemeMode.dark,
        icon: Icons.dark_mode_outlined,
        title: s.t('Dark'),
        subtitle: s.t('Always use the dark interface'),
        selected: current == ThemeMode.dark,
      ),
    ]);
  }

  Widget _buildLanguagePicker(ThemeData theme) {
    final current = LanguageController.instance.language;
    return _listGroup(theme, [
      for (final language in AppLanguage.values)
        _languageOption(
          theme,
          language: language,
          selected: current == language,
        ),
    ]);
  }

  Widget _languageOption(
    ThemeData theme, {
    required AppLanguage language,
    required bool selected,
  }) {
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    return InkWell(
      onTap: () async {
        await LanguageController.instance.setLanguage(language);
        if (mounted) _editorRevision.value++;
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.translate, size: 22, color: scheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(language.nativeLabel, style: theme.textTheme.titleSmall),
                  Text(
                    s.t(switch (language) {
                      AppLanguage.english => 'English',
                      AppLanguage.tamil => 'Tamil',
                      AppLanguage.hindi => 'Hindi',
                    }),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? scheme.primary : scheme.outline,
            ),
          ],
        ),
      ),
    );
  }

  Widget _themeOption(
    ThemeData theme, {
    required ThemeMode mode,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool selected,
  }) {
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: () async {
        await widget.themeController.setMode(mode);
        if (mounted) _editorRevision.value++;
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 22, color: scheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? scheme.primary : scheme.outline,
            ),
          ],
        ),
      ),
    );
  }

  Widget _addRow(
    TextEditingController controller,
    String hint,
    Future<void> Function() onAdd,
  ) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(hintText: hint),
            onSubmitted: (_) => onAdd(),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
