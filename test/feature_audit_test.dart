import 'package:autoclicker_driver/screens/history_screen.dart';
import 'package:autoclicker_driver/screens/rules_screen.dart';
import 'package:autoclicker_driver/screens/test_sandbox_screen.dart';
import 'package:autoclicker_driver/services/native_bridge.dart';
import 'package:autoclicker_driver/theme/app_theme.dart';
import 'package:autoclicker_driver/theme/theme_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.autoclicker.driver/service');
  const events = MethodChannel('com.autoclicker.driver/events');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const pkg = 'com.ubercab.driver';
  late AppConfig config;
  late List<MethodCall> calls;
  late List<Map<String, dynamic>> history;
  var failSimulation = false;
  var failClear = false;
  var eventListens = 0;
  var eventCancels = 0;

  setUp(() {
    config = AppConfig.defaults.copyWith(packages: {pkg}, configured: true);
    calls = [];
    history = [
      {
        'package': pkg,
        'decision': 'would_skip',
        'reason': 'Pickup too far',
        'fare': 150,
        'pickupKm': 5,
        'tripKm': 8
      }
    ];
    failSimulation = failClear = false;
    eventListens = eventCancels = 0;
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(events, (call) async {
      if (call.method == 'listen') eventListens++;
      if (call.method == 'cancel') eventCancels++;
      return null;
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getConfig':
          return config.toMap();
        case 'saveConfig':
          config = AppConfig.fromMap(
              Map<String, dynamic>.from(call.arguments as Map));
          return null;
        case 'simulatePopup':
          if (failSimulation) throw PlatformException(code: 'unavailable');
          return {'eligible': false, 'reason': 'maxPickupKm: 1.0 exceeds 0.5'};
        case 'getDecisionHistory':
          return history;
        case 'clearDecisionHistory':
          if (failClear) throw PlatformException(code: 'disk_failure');
          history = [];
          return null;
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(events, null);
  });

  Future<void> screen(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: child));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.byWidgetPredicate((widget) =>
      widget is TextField && widget.decoration?.labelText == label);

  String text(WidgetTester tester, String label) =>
      tester.widget<TextField>(field(label)).controller!.text;

  test('configuration round trip preserves every rule and schedule', () {
    final original = config.copyWith(
        minFare: 100,
        maxFare: 500,
        maxPickupKm: 2,
        minTripKm: 3,
        maxTripKm: 12,
        expensePerKm: 4,
        monitorOnly: false,
        profiles: {
          'near': {'maxPickupKm': 1}
        },
        activeProfile: 'near',
        perAppRules: {
          pkg: {'minFare': 200}
        },
        pauseUntilMs: 123456,
        stopAtMs: 234567,
        spokenAlerts: true,
        requiredDestination: 'Airport',
        excludedAreas: 'Harbour',
        jobType: 'Ride',
        viewIds: ['$pkg:id/accept']);
    expect(AppConfig.fromMap(original.toMap()).toMap(), original.toMap());
  });

  test('simulation failures and missing start responses are not success',
      () async {
    failSimulation = true;
    await expectLater(
        NativeBridge().simulatePopup(packageName: pkg, texts: ['Accept']),
        throwsA(isA<PlatformException>()));
    await expectLater(NativeBridge().setMasterActive(true),
        throwsA(isA<PlatformException>()));
  });

  test('Home and History share one native event stream', () async {
    final first = <Map<String, dynamic>>[];
    final second = <Map<String, dynamic>>[];
    final a = NativeBridge().events.listen(first.add);
    final b = NativeBridge().events.listen(second.add);
    await Future<void>.delayed(Duration.zero);
    expect(eventListens, 1);
    await messenger.handlePlatformMessage(
        events.name,
        const StandardMethodCodec()
            .encodeSuccessEnvelope({'type': 'status', 'active': true}),
        (_) {});
    await Future<void>.delayed(Duration.zero);
    expect(first.single['active'], true);
    expect(second.single['active'], true);
    await b.cancel();
    expect(eventCancels, 0);
    await a.cancel();
    expect(eventCancels, 1);
  });

  testWidgets('active sparse profile displays inherited fare and pickup limit',
      (tester) async {
    config = config.copyWith(
        minFare: 150,
        maxPickupKm: 10,
        activeProfile: 'near',
        profiles: {
          'near': {'maxPickupKm': 2}
        });
    AppConfig? saved;
    await screen(
        tester,
        RulesScreen(
            config: config,
            onSave: (next) async {
              saved = next;
              return true;
            }));
    expect(text(tester, 'Minimum fare'), '150.0');
    expect(text(tester, 'Maximum pickup km'), '2');
    await tester.tap(find.text('Activate'));
    await tester.pumpAndSettle();
    expect(text(tester, 'Minimum fare'), '150.0');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(saved!.minFare, 150);
    expect(saved!.maxPickupKm, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'rule bounds reject invalid input; integral decimal schedule saves',
      (tester) async {
    AppConfig? saved;
    await screen(
        tester,
        RulesScreen(
            config: config,
            onSave: (next) async {
              saved = next;
              return true;
            }));
    await tester.enterText(field('Minimum trip km'), '5');
    await tester.enterText(field('Maximum trip km'), '4');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    expect(find.text('Maximum must be at least minimum.'), findsOneWidget);
    await tester.enterText(field('Maximum trip km'), '8');
    await tester.enterText(field('Pause for minutes'), '1.0');
    await tester.enterText(field('Stop after minutes'), '0');
    final before = DateTime.now().millisecondsSinceEpoch;
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(saved!.pauseUntilMs, greaterThanOrEqualTo(before + 60000));
    expect(saved!.stopAtMs, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'per-app edits preserve globals and failed saves remain retryable',
      (tester) async {
    config = config.copyWith(minFare: 150, maxPickupKm: 3);
    AppConfig? saved;
    var succeed = false;
    await screen(
        tester,
        RulesScreen(
            config: config,
            onSave: (next) async {
              saved = next;
              return succeed;
            }));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(pkg).last);
    await tester.pumpAndSettle();
    await tester.enterText(field('Maximum pickup km'), '1');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Save failed. Changes were not applied.'), findsOneWidget);
    succeed = true;
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(saved!.maxPickupKm, 3);
    expect(saved!.perAppRules[pkg]!['maxPickupKm'], 1);
    expect(saved!.perAppRules[pkg]!['minFare'], 150);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('practice sends separate distances and explains native rejection',
      (tester) async {
    await screen(tester, const TestSandboxScreen(packageName: pkg));
    await tester.tap(find.widgetWithText(FilledButton, 'Run validation').first);
    await tester.pumpAndSettle();
    final payload = calls
        .singleWhere((call) => call.method == 'simulatePopup')
        .arguments as Map;
    expect(
        payload['texts'],
        containsAll([
          'Fare: INR 185',
          'Pickup distance: 1 km',
          'Trip distance: 4.2 km'
        ]));
    expect(find.text('Blocked by rules'), findsOneWidget);
    expect(find.text('maxPickupKm: 1.0 exceeds 0.5'), findsOneWidget);
    expect(find.textContaining('FAIL'), findsNothing);
  });

  testWidgets('practice errors do not become blocked or disable retry',
      (tester) async {
    failSimulation = true;
    await screen(tester, const TestSandboxScreen(packageName: pkg));
    await tester.tap(find.widgetWithText(FilledButton, 'Run validation').first);
    await tester.pumpAndSettle();
    expect(find.text('Blocked by rules'), findsNothing);
    expect(find.text('Engine unavailable. Changes were not applied.'),
        findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Run validation').first)
            .onPressed,
        isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'history shows decisions, preserves rows on clear error, and clears',
      (tester) async {
    await screen(tester, const HistoryScreen());
    expect(find.text('Reason: Pickup too far'), findsOneWidget);
    failClear = true;
    await tester.tap(find.text('Clear history'));
    await tester.pumpAndSettle();
    expect(find.text('Reason: Pickup too far'), findsOneWidget);
    expect(find.text('History unavailable. Retry on Android.'), findsOneWidget);
    failClear = false;
    await tester.tap(find.text('Clear history'));
    await tester.pumpAndSettle();
    expect(find.text('Records: 0'), findsOneWidget);
    expect(find.text('Reason: Pickup too far'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('theme survives reload', () async {
    final theme = ThemeController();
    await theme.setMode(ThemeMode.dark);
    final reloaded = ThemeController();
    await reloaded.load();
    expect(reloaded.mode, ThemeMode.dark);
  });
}
