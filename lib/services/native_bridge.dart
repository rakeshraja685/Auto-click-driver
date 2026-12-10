import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Current Android permission state reported by the native layer.
@immutable
class PermissionStatus {
  final bool accessibility;
  final bool overlay;
  final bool batteryOptimizationIgnored;
  final bool notifications;

  const PermissionStatus({
    this.accessibility = false,
    this.overlay = false,
    this.batteryOptimizationIgnored = false,
    this.notifications = false,
  });

  factory PermissionStatus.fromMap(Map<String, dynamic> map) {
    return PermissionStatus(
      accessibility: map['accessibility'] == true,
      overlay: map['overlay'] == true,
      batteryOptimizationIgnored: map['batteryOptimized'] == true,
      notifications: map['notifications'] == true,
    );
  }

  bool get allGranted =>
      requiredGranted && batteryOptimizationIgnored && notifications;

  bool get requiredGranted => accessibility && overlay;

  PermissionStatus copyWith({
    bool? accessibility,
    bool? overlay,
    bool? batteryOptimizationIgnored,
    bool? notifications,
  }) {
    return PermissionStatus(
      accessibility: accessibility ?? this.accessibility,
      overlay: overlay ?? this.overlay,
      batteryOptimizationIgnored:
          batteryOptimizationIgnored ?? this.batteryOptimizationIgnored,
      notifications: notifications ?? this.notifications,
    );
  }
}

/// Full auto-clicker configuration shared with the Kotlin engine.
@immutable
class AppConfig {
  final Set<String> packages;
  final List<String> keywords;
  final List<String> viewIds;
  final bool requireOrderContext;
  final int minDelayMs;
  final int maxDelayMs;
  final double minFare;
  final bool active;
  final int acceptedCount;
  final bool configured;
  final bool monitorOnly;
  final double maxFare;
  final double maxPickupKm;
  final double minTripKm;
  final double maxTripKm;
  final Map<String, Map<String, dynamic>> perAppRules;
  final Map<String, Map<String, dynamic>> profiles;
  final String activeProfile;
  final int pauseUntilMs;
  final int stopAtMs;
  final bool spokenAlerts;
  final String requiredDestination;
  final String excludedAreas;
  final String jobType;
  final double expensePerKm;
  final bool serviceConnected;
  final String health;
  final int attemptedCount;
  final int unknownCount;

  const AppConfig({
    required this.packages,
    required this.keywords,
    required this.viewIds,
    required this.requireOrderContext,
    required this.minDelayMs,
    required this.maxDelayMs,
    this.minFare = 0,
    this.active = false,
    this.acceptedCount = 0,
    this.configured = true,
    this.monitorOnly = true,
    this.maxFare = 0,
    this.maxPickupKm = 0,
    this.minTripKm = 0,
    this.maxTripKm = 0,
    this.perAppRules = const {},
    this.profiles = const {},
    this.activeProfile = '',
    this.pauseUntilMs = 0,
    this.stopAtMs = 0,
    this.spokenAlerts = false,
    this.requiredDestination = '',
    this.excludedAreas = '',
    this.jobType = '',
    this.expensePerKm = 0,
    this.serviceConnected = false,
    this.health = 'unavailable',
    this.attemptedCount = 0,
    this.unknownCount = 0,
  });

  static const AppConfig defaults = AppConfig(
    packages: {
      'com.ubercab.driver',
      'com.olacabs.oladriver',
      'com.rapido.rider',
      'com.theporter.android.driverapp',
      'in.swiggy.deliveryapp',
      'com.application.zomato.delivery',
      'com.zepto.rider',
      'app.blinkit.onboarding',
      'in.shadowfax.gandalf',
      'global.dostavista.courier',
      'runner.dunzo.com.dunzo_runner',
      'com.bigbasket.dapp.activity',
    },
    keywords: [
      'Accept',
      'Match',
      'Confirm',
      'Accept Ride',
      'ஏற்க',
      'ஏற்கவும்',
      'ஏற்றுக்கொள்',
      'ஒப்புதல்',
      'சரி',
    ],
    viewIds: [],
    requireOrderContext: true,
    minDelayMs: 0,
    maxDelayMs: 0,
  );

  factory AppConfig.fromMap(Map<String, dynamic> map) {
    return AppConfig(
      packages: _stringList(map['packages']).toSet(),
      keywords: _stringList(map['keywords']).isEmpty
          ? defaults.keywords
          : _stringList(map['keywords']),
      viewIds: _stringList(map['viewIds']),
      requireOrderContext: map['requireOrderContext'] != false,
      minDelayMs: (map['minDelayMs'] as num?)?.toInt() ?? 0,
      maxDelayMs: (map['maxDelayMs'] as num?)?.toInt() ?? 0,
      minFare: (map['minFare'] as num?)?.toDouble() ?? 0,
      active: map['active'] == true,
      acceptedCount: (map['count'] as num?)?.toInt() ?? 0,
      configured: map['configured'] == true,
      monitorOnly: map['monitorOnly'] != false,
      maxFare: (map['maxFare'] as num?)?.toDouble() ?? 0,
      maxPickupKm: (map['maxPickupKm'] as num?)?.toDouble() ?? 0,
      minTripKm: (map['minTripKm'] as num?)?.toDouble() ?? 0,
      maxTripKm: (map['maxTripKm'] as num?)?.toDouble() ?? 0,
      perAppRules: _ruleMaps(map['perAppRules']),
      profiles: _ruleMaps(map['profiles']),
      activeProfile: map['activeProfile'] as String? ?? '',
      pauseUntilMs: (map['pauseUntilMs'] as num?)?.toInt() ?? 0,
      stopAtMs: (map['stopAtMs'] as num?)?.toInt() ?? 0,
      spokenAlerts: map['spokenAlerts'] == true,
      requiredDestination: map['requiredDestination'] as String? ?? '',
      excludedAreas: map['excludedAreas'] as String? ?? '',
      jobType: map['jobType'] as String? ?? '',
      expensePerKm: (map['expensePerKm'] as num?)?.toDouble() ?? 0,
      serviceConnected: map['serviceConnected'] == true,
      health: map['health'] as String? ?? 'unavailable',
      attemptedCount: (map['attemptedCount'] as num?)?.toInt() ?? 0,
      unknownCount: (map['unknownCount'] as num?)?.toInt() ?? 0,
    );
  }

  bool get humanized => maxDelayMs > minDelayMs;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'packages': packages.toList(),
      'keywords': keywords,
      'viewIds': viewIds,
      'requireOrderContext': requireOrderContext,
      'minDelayMs': minDelayMs,
      'maxDelayMs': maxDelayMs,
      'minFare': minFare,
      'monitorOnly': monitorOnly,
      'maxFare': maxFare,
      'maxPickupKm': maxPickupKm,
      'minTripKm': minTripKm,
      'maxTripKm': maxTripKm,
      'perAppRules': perAppRules,
      'profiles': profiles,
      'activeProfile': activeProfile,
      'pauseUntilMs': pauseUntilMs,
      'stopAtMs': stopAtMs,
      'spokenAlerts': spokenAlerts,
      'requiredDestination': requiredDestination,
      'excludedAreas': excludedAreas,
      'jobType': jobType,
      'expensePerKm': expensePerKm,
      'serviceConnected': serviceConnected,
      'health': health,
      'attemptedCount': attemptedCount,
      'unknownCount': unknownCount,
    };
  }

  AppConfig copyWith({
    Set<String>? packages,
    List<String>? keywords,
    List<String>? viewIds,
    bool? requireOrderContext,
    int? minDelayMs,
    int? maxDelayMs,
    double? minFare,
    bool? active,
    int? acceptedCount,
    bool? configured,
    bool? monitorOnly,
    double? maxFare,
    double? maxPickupKm,
    double? minTripKm,
    double? maxTripKm,
    Map<String, Map<String, dynamic>>? perAppRules,
    Map<String, Map<String, dynamic>>? profiles,
    String? activeProfile,
    int? pauseUntilMs,
    int? stopAtMs,
    bool? spokenAlerts,
    String? requiredDestination,
    String? excludedAreas,
    String? jobType,
    double? expensePerKm,
    bool? serviceConnected,
    String? health,
    int? attemptedCount,
    int? unknownCount,
  }) {
    return AppConfig(
      packages: packages ?? this.packages,
      keywords: keywords ?? this.keywords,
      viewIds: viewIds ?? this.viewIds,
      requireOrderContext: requireOrderContext ?? this.requireOrderContext,
      minDelayMs: minDelayMs ?? this.minDelayMs,
      maxDelayMs: maxDelayMs ?? this.maxDelayMs,
      minFare: minFare ?? this.minFare,
      active: active ?? this.active,
      acceptedCount: acceptedCount ?? this.acceptedCount,
      configured: configured ?? this.configured,
      monitorOnly: monitorOnly ?? this.monitorOnly,
      maxFare: maxFare ?? this.maxFare,
      maxPickupKm: maxPickupKm ?? this.maxPickupKm,
      minTripKm: minTripKm ?? this.minTripKm,
      maxTripKm: maxTripKm ?? this.maxTripKm,
      perAppRules: perAppRules ?? this.perAppRules,
      profiles: profiles ?? this.profiles,
      activeProfile: activeProfile ?? this.activeProfile,
      pauseUntilMs: pauseUntilMs ?? this.pauseUntilMs,
      stopAtMs: stopAtMs ?? this.stopAtMs,
      spokenAlerts: spokenAlerts ?? this.spokenAlerts,
      requiredDestination: requiredDestination ?? this.requiredDestination,
      excludedAreas: excludedAreas ?? this.excludedAreas,
      jobType: jobType ?? this.jobType,
      expensePerKm: expensePerKm ?? this.expensePerKm,
      serviceConnected: serviceConnected ?? this.serviceConnected,
      health: health ?? this.health,
      attemptedCount: attemptedCount ?? this.attemptedCount,
      unknownCount: unknownCount ?? this.unknownCount,
    );
  }

  static Map<String, Map<String, dynamic>> _ruleMaps(dynamic value) {
    if (value is! Map) return {};
    return value.map((key, rules) =>
        MapEntry(key.toString(), Map<String, dynamic>.from(rules as Map)));
  }

  static List<String> _stringList(dynamic value) {
    if (value is List) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }
}

/// Result of running one practice offer through the native rule engine.
class SimulationResult {
  const SimulationResult({required this.eligible, required this.reason});
  final bool eligible;
  final String reason;
}

/// Typed wrapper around the native Kotlin layer.
///
/// All click dispatching, node-tree inspection and gesture dispatch happen
/// natively (MethodChannel / EventChannel); Dart only sends commands.
class NativeBridge {
  static const MethodChannel _channel =
      MethodChannel('com.autoclicker.driver/service');
  static const EventChannel _eventChannel =
      EventChannel('com.autoclicker.driver/events');
  static final Stream<Map<String, dynamic>> _events = _eventChannel
      .receiveBroadcastStream()
      .map((event) => event is Map
          ? event.map((key, value) => MapEntry(key.toString(), value))
          : <String, dynamic>{});

  /// Live native events: `{type: status|counter, active, count, ...}`.
  ///
  /// Empty outside Android: the EventChannel has no handler in widget tests
  /// or the web preview build.
  Stream<Map<String, dynamic>> get events {
    if (kIsWeb) return const Stream<Map<String, dynamic>>.empty();
    return _events;
  }

  Future<PermissionStatus> checkPermissions({bool strict = false}) async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'checkPermissions',
      );
      return PermissionStatus.fromMap(
        result?.map((key, value) => MapEntry(key.toString(), value)) ??
            const <String, dynamic>{},
      );
    } on PlatformException {
      if (strict) rethrow;
      return const PermissionStatus();
    } on MissingPluginException {
      if (strict) rethrow;
      return const PermissionStatus();
    }
  }

  Future<AppConfig> loadConfig() async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getConfig',
      );
      return AppConfig.fromMap(
        result?.map((key, value) => MapEntry(key.toString(), value)) ??
            const <String, dynamic>{},
      );
    } on MissingPluginException {
      return AppConfig.defaults.copyWith(health: 'unavailable');
    }
  }

  Future<void> openAccessibilitySettings() async {
    await _invokeVoid('openAccessibilitySettings');
  }

  Future<void> openAppSettings() async {
    await _invokeVoid('openAppSettings');
  }

  Future<void> openOverlaySettings() async {
    await _invokeVoid('openOverlaySettings');
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    await _invokeVoid('requestIgnoreBatteryOptimizations');
  }

  Future<void> requestNotifications() => _invokeVoid('requestNotifications');

  Future<void> saveConfig(AppConfig config) async {
    await _channel.invokeMethod<void>('saveConfig', config.toMap());
  }

  Future<AppConfig> setMasterActive(bool active) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
        'setMasterActive', active);
    if (result == null) {
      throw PlatformException(
          code: 'missing_state', message: 'Engine did not confirm its state.');
    }
    return AppConfig.fromMap(result);
  }

  Future<List<Map<String, dynamic>>> getDecisionHistory() async {
    final rows = await _channel.invokeListMethod<dynamic>('getDecisionHistory');
    return (rows ?? [])
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList();
  }

  Future<void> clearDecisionHistory() =>
      _channel.invokeMethod<void>('clearDecisionHistory');

  Future<List<String>> getInstalledDriverPackages() async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        'getInstalledDriverPackages',
      );
      return (result ?? const <dynamic>[])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    } on PlatformException {
      return const <String>[];
    } on MissingPluginException {
      return const <String>[];
    }
  }

  Future<SimulationResult> simulatePopup({
    required String packageName,
    required List<String> texts,
  }) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'simulatePopup',
      <String, dynamic>{
        'package': packageName,
        'texts': texts,
      },
    );
    if (result == null ||
        result['eligible'] is! bool ||
        result['reason'] is! String) {
      throw PlatformException(
          code: 'missing_result',
          message: 'Engine did not return a simulation result.');
    }
    return SimulationResult(
        eligible: result['eligible'] as bool,
        reason: result['reason'] as String);
  }

  Future<void> _invokeVoid(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on PlatformException {
      // Settings intent unavailable on this device.
    } on MissingPluginException {
      // Running outside Android (widget tests).
    }
  }
}
