import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../services/native_bridge.dart';

/// Safe Test Simulator.
///
/// Runs the exact native validation pipeline against fake popups. Nothing is
/// tapped on screen: [NativeBridge.simulatePopup] only reports whether the
/// engine *would* click.
///
/// Case A: fake ride card (₹185 • 4.2 km + Accept) -> should click.
/// Case B: Terms & Conditions (Accept, no order indicator) -> should block.
/// Case C: YouTube notification (order text, wrong package) -> should block.
/// Case D/E: fare at or below the configured minimum fare.
class TestSandboxScreen extends StatefulWidget {
  const TestSandboxScreen({
    super.key,
    required this.packageName,
    this.embedded = false,
    this.onConfigChanged,
  });

  /// Driver package used for Case A. It must be selected on the home screen.
  final String packageName;

  /// When true the screen renders without its own [Scaffold] or app bar, so
  /// the app shell can show it inside a tab.
  final bool embedded;

  /// Called after a rule is edited here so the shell keeps the same config.
  final ValueChanged<AppConfig>? onConfigChanged;

  @override
  State<TestSandboxScreen> createState() => _TestSandboxScreenState();
}

class _TestSandboxScreenState extends State<TestSandboxScreen> {
  final NativeBridge _bridge = NativeBridge();

  AppConfig? _config;
  bool _busy = false;
  bool? _caseA;
  bool? _caseB;
  bool? _caseC;
  bool? _caseD;
  bool? _caseE;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    try {
      final config = await _bridge.loadConfig();
      if (!mounted) return;
      setState(() => _config = config);
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _toggleGuard(bool value) async {
    final config = _config ?? AppConfig.defaults;
    final next = config.copyWith(requireOrderContext: value);
    try {
      await _bridge.saveConfig(next);
      if (!mounted) return;
      setState(() => _config = next);
      widget.onConfigChanged?.call(next);
    } catch (error) {
      _error(error);
    }
  }

  void _error(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppStrings.of(context)
            .t('Engine unavailable. Changes were not applied.'))));
  }

  Future<void> _runCaseA() async {
    await _run(
      texts: const [
        'Accept',
        '₹185 • 4.2 km',
        'Pickup • 22 Park Street',
        'Drop • Airport Terminal 2',
      ],
      packageName: widget.packageName,
      apply: (value) => _caseA = value,
    );
  }

  Future<void> _runCaseB() async {
    await _run(
      texts: const [
        'Terms and Conditions',
        'I agree to the partner terms',
        'Accept',
      ],
      packageName: widget.packageName,
      apply: (value) => _caseB = value,
    );
  }

  Future<void> _runCaseC() async {
    await _run(
      texts: const [
        'Accept',
        '₹240 • 6.1 km',
        'Pickup • 5th Avenue',
      ],
      packageName: 'com.google.android.youtube',
      apply: (value) => _caseC = value,
    );
  }

  Future<void> _runCaseD() async {
    await _run(
      texts: const [
        'Accept',
        '₹120 • 3.1 km',
        'Pickup • 4th Cross',
        'Drop • Market Road',
      ],
      packageName: widget.packageName,
      apply: (value) => _caseD = value,
    );
  }

  Future<void> _runCaseE() async {
    await _run(
      texts: const [
        'Accept',
        '₹500 • 9.4 km',
        'Pickup • Central Station',
        'Drop • Airport Terminal 1',
      ],
      packageName: widget.packageName,
      apply: (value) => _caseE = value,
    );
  }

  Future<void> _runAll() async {
    await _runCaseA();
    await _runCaseB();
    await _runCaseC();
    await _runCaseD();
    await _runCaseE();
  }

  Future<void> _run({
    required List<String> texts,
    required String packageName,
    required void Function(bool value) apply,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final clicked = await _bridge.simulatePopup(
      packageName: packageName,
      texts: texts,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      apply(clicked);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    final guardOn = _config?.requireOrderContext ?? true;
    final minFare = _config?.minFare ?? 0;
    final fareOn = minFare > 0;
    final caseDExpected = !fareOn || 120 >= minFare;
    final caseEExpected = !fareOn || 500 >= minFare;

    final content = ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        _notice(theme),
        const SizedBox(height: 24),
        _sectionHeader(theme, s.t('Simulation Rules')),
        const SizedBox(height: 8),
        _listGroup(theme, [
          _switchRow(
            theme,
            title: s.t('Order context guard'),
            subtitle: s.t('Checks for order details before tapping'),
            value: guardOn,
            onChanged: _toggleGuard,
          ),
          _infoRow(
            theme,
            title: s.t('Minimum fare'),
            subtitle: s.t('Accept matching orders at or above this amount'),
            badge: fareOn ? '₹${_formatFare(minFare)}' : s.t('Any'),
          ),
          _infoRow(
            theme,
            title: s.t('Tap timing'),
            subtitle: s.t('Wait time before executing tap action'),
            badge: (_config?.humanized ?? false)
                ? s.t('Delayed, 200–450 ms')
                : s.t('Instant, no delay'),
          ),
        ]),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                s.t('Validation Cases'),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _busy ? null : _runAll,
              icon: const Icon(Icons.playlist_play, size: 18),
              label: Text(s.t('Run all')),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _caseCard(
          theme,
          number: 'Case A',
          title: s.t('Incoming ride card'),
          description: s.t(
              'Allowed driver app + ₹185 • 4.2 km + exact "Accept" button. Expected: the engine would click.'),
          preview: _ridePreview(),
          expectedClick: true,
          result: _caseA,
          onRun: _runCaseA,
        ),
        const SizedBox(height: 16),
        _caseCard(
          theme,
          number: 'Case B',
          title: s.t('Terms & Conditions popup'),
          description: s.t(
              'Same driver app and an "Accept" button, but no ₹ / km / min / pickup / drop on screen. Expected: blocked.'),
          preview: _termsPreview(),
          expectedClick: false,
          result: _caseB,
          onRun: _runCaseB,
        ),
        const SizedBox(height: 16),
        _caseCard(
          theme,
          number: 'Case C',
          title: s.t('YouTube notification overlay'),
          description: s.t(
              'Order text from a non-selected package. Expected: blocked by the app isolation layer.'),
          preview: _notificationPreview(),
          expectedClick: false,
          result: _caseC,
          onRun: _runCaseC,
        ),
        const SizedBox(height: 16),
        _caseCard(
          theme,
          number: 'Case D',
          title: s.t('₹120 order vs minimum fare'),
          description: fareOn
              ? s.t(
                  'Allowed app with a {fare} order and your {min} minimum. Expected: {result}.',
                  {
                      'fare': '₹120',
                      'min': '₹${_formatFare(minFare)}',
                      'result': s.t(caseDExpected ? 'would click' : 'blocked'),
                    })
              : s.t(
                  'Fare filter is off, so any price is accepted. Expected: would click.'),
          preview: _farePreview('₹120', '3.1 km'),
          expectedClick: caseDExpected,
          result: _caseD,
          onRun: _runCaseD,
        ),
        const SizedBox(height: 16),
        _caseCard(
          theme,
          number: 'Case E',
          title: s.t('₹500 order vs minimum fare'),
          description: fareOn
              ? s.t(
                  'Allowed app with a {fare} order and your {min} minimum. Expected: {result}.',
                  {
                      'fare': '₹500',
                      'min': '₹${_formatFare(minFare)}',
                      'result': s.t(caseEExpected ? 'would click' : 'blocked'),
                    })
              : s.t(
                  'Fare filter is off, so any price is accepted. Expected: would click.'),
          preview: _farePreview('₹500', '9.4 km'),
          expectedClick: caseEExpected,
          result: _caseE,
          onRun: _runCaseE,
        ),
        const SizedBox(height: 20),
        Text(
          s.t(
            'Case A uses {pkg}. Select it under Apps or Case A will be blocked.',
            {'pkg': widget.packageName},
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    if (widget.embedded) return content;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.of(context).t('Practice Test')),
        actions: [
          IconButton(
            tooltip: AppStrings.of(context).t('Run all cases'),
            onPressed: _busy ? null : _runAll,
            icon: const Icon(Icons.playlist_play),
          ),
        ],
      ),
      body: content,
    );
  }

  // --------------------------- shared widgets ------------------------

  Widget _notice(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.science_outlined,
            size: 20,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              AppStrings.of(context).t(
                  'Safe practice simulator. Testing here does not accept real orders.'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(ThemeData theme, String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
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
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }

  Widget _switchRow(
    ThemeData theme, {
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
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _infoRow(
    ThemeData theme, {
    required String title,
    required String subtitle,
    required String badge,
  }) {
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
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
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badge,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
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
        ],
      ),
    );
  }

  // --------------------------- case widgets --------------------------

  Widget _caseCard(
    ThemeData theme, {
    required String number,
    required String title,
    required String description,
    required Widget preview,
    required bool expectedClick,
    required bool? result,
    required Future<void> Function() onRun,
  }) {
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                number.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              _resultPill(theme, result, expectedClick),
            ],
          ),
          const SizedBox(height: 4),
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          preview,
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : onRun,
              icon: const Icon(Icons.bolt, size: 18),
              label: Text(
                _busy
                    ? AppStrings.of(context).t('Running…')
                    : AppStrings.of(context).t('Run validation'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultPill(ThemeData theme, bool? result, bool expectedClick) {
    final s = AppStrings.of(context);
    if (result == null) {
      return Text(
        s.t('NOT RUN'),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      );
    }

    final passed = result == expectedClick;
    final color = passed ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
    final label = passed
        ? (result ? s.t('PASS · WOULD CLICK') : s.t('PASS · BLOCKED'))
        : (result ? s.t('FAIL · CLICKED') : s.t('FAIL · BLOCKED'));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  // ----------------------------- previews ----------------------------

  Widget _previewShell({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0E141B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: child,
    );
  }

  Widget _ridePreview() {
    return _previewShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '₹185',
                style: TextStyle(
                  color: Color(0xFF22C55E),
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              _darkPill('4.2 km'),
              const SizedBox(width: 6),
              _darkPill('12 min'),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Pickup · 22 Park Street',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 2),
          const Text(
            'Drop · Airport Terminal 2',
            style: TextStyle(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 12),
          IgnorePointer(
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () {},
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF22C55E),
                      foregroundColor: Colors.black,
                    ),
                    child: const Text(
                      'Accept',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Colors.white24),
                    ),
                    child: const Text('Skip'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _termsPreview() {
    return _previewShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Terms & Conditions',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Please review and accept the updated partner terms before going '
            'online.',
            style: TextStyle(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 12),
          IgnorePointer(
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {},
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white24,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Accept'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notificationPreview() {
    return _previewShell(
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              color: Color(0xFFEF4444),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YouTube · now',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                SizedBox(height: 2),
                Text(
                  'New video: ₹240 • 6.1 km Accept',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _farePreview(String fare, String distance) {
    return _previewShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                fare,
                style: const TextStyle(
                  color: Color(0xFF22C55E),
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              _darkPill(distance),
              const SizedBox(width: 6),
              _darkPill('Accept'),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Pickup · 4th Cross',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 2),
          const Text(
            'Drop · Market Road',
            style: TextStyle(color: Colors.white54, fontSize: 13),
          ),
        ],
      ),
    );
  }

  String _formatFare(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  Widget _darkPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white70, fontSize: 11),
      ),
    );
  }
}
