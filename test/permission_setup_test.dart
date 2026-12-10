import 'package:autoclicker_driver/screens/permission_setup_screen.dart';
import 'package:autoclicker_driver/screens/loading_screen.dart';
import 'package:autoclicker_driver/screens/home_screen.dart';
import 'package:autoclicker_driver/theme/theme_controller.dart';
import 'package:autoclicker_driver/theme/app_theme.dart';
import 'package:autoclicker_driver/services/native_bridge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.autoclicker.driver/service');
  const events = MethodChannel('com.autoclicker.driver/events');
  var accessibility = false;
  var overlay = false;
  var fail = false;
  final calls = <String>[];

  setUp(() {
    accessibility = false;
    overlay = false;
    fail = false;
    calls.clear();
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(events, (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'getConfig') {
        return AppConfig.defaults.toMap();
      }
      if (call.method == 'checkPermissions') {
        if (fail) throw PlatformException(code: 'unavailable');
        return {
          'accessibility': accessibility,
          'overlay': overlay,
          'batteryOptimized': false,
          'notifications': false
        };
      }
      return null;
    });
  });

  Widget app(Widget child) => MaterialApp(theme: AppTheme.light(), home: child);

  testWidgets('mobile layout supports large text and configuration sheets',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.5),
                disableAnimations: true),
            child: child!),
        home: const PermissionSetupScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'permission setup');
    accessibility = overlay = true;
    await tester
        .pumpWidget(app(HomeScreen(themeController: ThemeController())));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'home');
    expect(find.text('Ready to start'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'settings');
  });

  testWidgets('disclosure gates access; denied access stays retryable',
      (tester) async {
    await tester.pumpWidget(app(const PermissionSetupScreen()));
    await tester.pumpAndSettle();
    final button =
        find.widgetWithText(FilledButton, 'Open accessibility settings');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await Scrollable.ensureVisible(
        tester.element(find.byType(CheckboxListTile)),
        alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(calls, contains('openAccessibilitySettings'));
    expect(find.text('Try again'), findsOneWidget);
    final continueButton =
        find.widgetWithText(FilledButton, 'Continue to Home');
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);
  });

  testWidgets('required permissions suffice; revocation disables continue',
      (tester) async {
    accessibility = overlay = true;
    await tester.pumpWidget(app(const PermissionSetupScreen()));
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, 'Continue to Home');
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    overlay = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('startup shows setup and service failure has retry',
      (tester) async {
    fail = true;
    await tester
        .pumpWidget(app(LoadingScreen(themeController: ThemeController())));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Set up auto-accept'), findsOneWidget);
    expect(calls.where((c) => c.startsWith('open')), isEmpty);
  });
}
