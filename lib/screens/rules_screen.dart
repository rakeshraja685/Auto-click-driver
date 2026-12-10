import 'package:material_ui/material_ui.dart';
import '../l10n/app_strings.dart';
import '../services/native_bridge.dart';

class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key, required this.config, required this.onSave});
  final AppConfig config;
  final Future<bool> Function(AppConfig) onSave;
  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  final _form = GlobalKey<FormState>();
  static const _numbers = {
    'minFare': 'Minimum fare',
    'maxFare': 'Maximum fare',
    'maxPickupKm': 'Maximum pickup km',
    'minTripKm': 'Minimum trip km',
    'maxTripKm': 'Maximum trip km',
    'expensePerKm': 'Estimated expense per km',
  };
  static const _text = {
    'requiredDestination': 'Required destination',
    'excludedAreas': 'Excluded areas (comma separated)',
    'jobType': 'Job type',
  };
  late AppConfig _config;
  final _values = <String, TextEditingController>{};
  final _profileName = TextEditingController();
  final _pause = TextEditingController();
  final _stop = TextEditingController();
  String _scope = '';
  bool _busy = false;
  late bool _speech;
  String? _error;

  @override
  void initState() {
    super.initState();
    _config = widget.config;
    _speech = _config.spokenAlerts;
    for (final key in [..._numbers.keys, ..._text.keys]) {
      _values[key] = TextEditingController();
    }
    _loadValues();
  }

  void _loadValues([Map<String, dynamic>? rules]) {
    final map = rules ??
        {
          ..._config.toMap(),
          ...?_config.profiles[_config.activeProfile],
          if (_scope.isNotEmpty) ...?_config.perAppRules[_scope],
        };
    for (final key in _values.keys) {
      _values[key]!.text =
          '${map[key] ?? (_numbers.containsKey(key) ? 0 : '')}';
    }
  }

  @override
  void dispose() {
    for (final controller in [..._values.values, _profileName, _pause, _stop]) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _rules() => {
        for (final key in _numbers.keys) key: double.parse(_values[key]!.text),
        for (final key in _text.keys) key: _values[key]!.text.trim(),
      };
  Future<void> _save({bool profile = false}) async {
    if (!_form.currentState!.validate() || _busy) return;
    final rules = _rules();
    if ((rules['maxFare'] > 0 && rules['maxFare'] < rules['minFare']) ||
        (rules['maxTripKm'] > 0 && rules['maxTripKm'] < rules['minTripKm'])) {
      setState(() => _error = 'Maximum must be at least minimum.');
      return;
    }
    if (profile && _profileName.text.trim().isEmpty) {
      setState(() => _error = 'Enter a profile name.');
      return;
    }
    var map = _config.toMap();
    if (profile) {
      map['profiles'] = {..._config.profiles, _profileName.text.trim(): rules};
    } else if (_scope.isEmpty) {
      map.addAll(rules);
      map['activeProfile'] = '';
    } else {
      map['perAppRules'] = {..._config.perAppRules, _scope: rules};
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final item in {'pauseUntilMs': _pause, 'stopAtMs': _stop}.entries) {
      if (item.value.text.isNotEmpty) {
        final minutes = num.parse(item.value.text).toInt();
        map[item.key] = minutes == 0 ? 0 : now + minutes * 60000;
      }
    }
    map['spokenAlerts'] = _speech;
    await _persist(AppConfig.fromMap({
      ...map,
      'active': _config.active,
      'count': _config.acceptedCount,
      'configured': _config.configured
    }));
  }

  Future<void> _persist(AppConfig next) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await widget.onSave(next);
      if (!mounted) return;
      setState(() {
        if (saved) {
          _config = next;
          _pause.clear();
          _stop.clear();
        }
        _error = saved ? 'Saved' : 'Save failed. Changes were not applied.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Save failed. Changes were not applied.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _number(String? value, {bool integer = false}) {
    final n = num.tryParse(value ?? '');
    if (n == null ||
        !n.isFinite ||
        n < 0 ||
        (integer && n != n.roundToDouble())) {
      return AppStrings.of(context).t('Enter a non-negative number.');
    }
    return null;
  }

  String _time(int value) => value == 0
      ? AppStrings.of(context).t('Off')
      : DateTime.fromMillisecondsSinceEpoch(value).toLocal().toString();
  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
        appBar: AppBar(title: Text(s.t('Rules and shift'))),
        body: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(s.t(
                  'Zero disables a numeric rule. Missing required offer data causes a skip.')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                  key: ValueKey(_scope),
                  initialValue: _scope,
                  decoration: InputDecoration(labelText: s.t('Rule scope')),
                  items: [
                    DropdownMenuItem(
                        value: '', child: Text(s.t('Global rules'))),
                    for (final package in _config.packages)
                      DropdownMenuItem(
                          value: package,
                          child: Text(package, overflow: TextOverflow.ellipsis))
                  ],
                  isExpanded: true,
                  onChanged: _busy
                      ? null
                      : (value) => setState(() {
                            _scope = value!;
                            _loadValues();
                          })),
              Text(s.t(
                  'Per-app rules replace global/profile rules for that app.')),
              for (final entry in {..._numbers, ..._text}.entries)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TextFormField(
                        controller: _values[entry.key],
                        decoration:
                            InputDecoration(labelText: s.t(entry.value)),
                        keyboardType: _numbers.containsKey(entry.key)
                            ? const TextInputType.numberWithOptions(
                                decimal: true)
                            : TextInputType.text,
                        validator:
                            _numbers.containsKey(entry.key) ? _number : null)),
              if (_scope.isNotEmpty)
                TextButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            final rules = {..._config.perAppRules}
                              ..remove(_scope);
                            await _persist(
                                _config.copyWith(perAppRules: rules));
                            if (mounted) setState(_loadValues);
                          },
                    child: Text(s.t('Use global rules for this app'))),
              const SizedBox(height: 20),
              Text(s.t('Named profiles'),
                  style: Theme.of(context).textTheme.titleMedium),
              TextFormField(
                  controller: _profileName,
                  decoration: InputDecoration(labelText: s.t('Profile name'))),
              TextButton(
                  onPressed: _busy ? null : () => _save(profile: true),
                  child: Text(s.t('Save rules as profile'))),
              for (final entry in _config.profiles.entries)
                ListTile(
                    title: Text(entry.key),
                    subtitle: _config.activeProfile == entry.key
                        ? Text(s.t('Active profile'))
                        : null,
                    trailing: TextButton(
                        onPressed: _busy
                            ? null
                            : () async {
                                await _persist(
                                    _config.copyWith(activeProfile: entry.key));
                                if (mounted &&
                                    _config.activeProfile == entry.key) {
                                  setState(() {
                                    _scope = '';
                                    _loadValues();
                                  });
                                }
                              },
                        child: Text(s.t('Activate')))),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _speech,
                  title: Text(s.t('Spoken alerts')),
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _speech = value)),
              Text('${s.t('Pause until')}: ${_time(_config.pauseUntilMs)}'),
              Text('${s.t('Stop at')}: ${_time(_config.stopAtMs)}'),
              for (final item in {
                _pause: 'Pause for minutes',
                _stop: 'Stop after minutes'
              }.entries)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TextFormField(
                        controller: item.key,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                            labelText: s.t(item.value),
                            helperText:
                                s.t('Blank keeps schedule; zero clears it.')),
                        validator: (value) => value == null || value.isEmpty
                            ? null
                            : _number(value, integer: true))),
              const SizedBox(height: 16),
              if (_error != null)
                Text(s.t(_error!), key: const ValueKey('rules-result')),
              FilledButton(
                  onPressed: _busy ? null : _save, child: Text(s.t('Save'))),
            ])));
  }
}
