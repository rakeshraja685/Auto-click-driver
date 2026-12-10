import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../l10n/app_strings.dart';
import '../services/native_bridge.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _bridge = NativeBridge();
  List<Map<String, dynamic>> _rows = [];
  StreamSubscription<Map<String, dynamic>>? _subscription;
  String? _error;
  bool _busy = false;
  bool _reloadPending = false;
  @override
  void initState() {
    super.initState();
    _load();
    _subscription = _bridge.events.listen((event) {
      if (event['type'] == 'decision') _load(queueIfBusy: true);
    }, onError: (_) {
      if (mounted) {
        setState(() => _error = 'History unavailable. Retry on Android.');
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _load({bool clear = false, bool queueIfBusy = false}) async {
    if (_busy) {
      if (queueIfBusy) _reloadPending = true;
      return;
    }
    setState(() => _busy = true);
    try {
      if (clear) await _bridge.clearDecisionHistory();
      final rows = await _bridge.getDecisionHistory();
      if (mounted) {
        setState(() {
          _rows = rows;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'History unavailable. Retry on Android.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      if (_reloadPending && mounted) {
        _reloadPending = false;
        _load();
      }
    }
  }

  String _value(dynamic value) => value is num ? value.toStringAsFixed(2) : '?';
  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final counts = <String, int>{};
    double costs = 0;
    int estimated = 0;
    for (final row in _rows) {
      final decision = '${row['decision']}';
      counts[decision] = (counts[decision] ?? 0) + 1;
      if (row['estimatedCost'] is num) {
        costs += (row['estimatedCost'] as num).toDouble();
        estimated++;
      }
    }
    return Scaffold(
        appBar: AppBar(title: Text(s.t('Decision history'))),
        body: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Text(s.t(
                      'Offer estimates, not completed-trip earnings. Unknown does not mean accepted.')),
                  Text('${s.t('Records')}: ${_rows.length}'),
                  for (final decision in [
                    'would_accept',
                    'would_skip',
                    'attempted',
                    'unknown',
                    'confirmed'
                  ])
                    Text('${s.t(decision)}: ${counts[decision] ?? 0}'),
                  Text(
                      '${s.t('Estimated expenses')}: ?${costs.toStringAsFixed(2)} ($estimated ${s.t('records with estimates')})'),
                  Text(s.t(
                      'Statistics describe retained decision records, not unique trips.')),
                  Wrap(spacing: 8, children: [
                    TextButton(
                        onPressed: _busy ? null : _load,
                        child: Text(s.t('Refresh'))),
                    TextButton(
                        onPressed: _busy ? null : () => _load(clear: true),
                        child: Text(s.t('Clear history'))),
                  ]),
                  if (_busy) const LinearProgressIndicator(),
                  if (_error != null) Text(s.t(_error!)),
                  if (!_busy && _error == null && _rows.isEmpty)
                    Text(s.t(
                        'No decisions yet. Start Monitor mode to inspect offers.')),
                  for (final row in _rows)
                    Card(
                        child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.t('${row['decision']}'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                  Text('${row['package'] ?? ''}'),
                                  Text(row['timestamp'] is num
                                      ? DateTime.fromMillisecondsSinceEpoch(
                                              (row['timestamp'] as num).toInt())
                                          .toLocal()
                                          .toString()
                                      : '?'),
                                  Text(
                                      '${s.t('Reason')}: ${row['reason'] ?? '?'}'),
                                  Text(
                                      '${s.t('Offered fare')}: ?${_value(row['fare'])}'),
                                  Text(
                                      '${s.t('Pickup km')}: ${_value(row['pickupKm'])} ? ${s.t('Trip km')}: ${_value(row['tripKm'])}'),
                                  Text(
                                      '${s.t('Pickup minutes')}: ${_value(row['pickupMinutes'])} ? ${s.t('Trip minutes')}: ${_value(row['tripMinutes'])}'),
                                  Text(
                                      '${s.t('Gross estimate per km')}: ?${_value(row['grossPerKm'])}'),
                                  Text(
                                      '${s.t('Gross estimate per hour')}: ?${_value(row['grossPerHour'])}'),
                                  Text(
                                      '${s.t('Estimated expenses')}: ?${_value(row['estimatedCost'])}'),
                                ]))),
                ])));
  }
}
