/// Pre-configured driver partner apps that can be monitored.
class DriverApp {
  final String name;
  final String packageName;
  final String shortName;

  const DriverApp({
    required this.name,
    required this.packageName,
    required this.shortName,
  });

  @override
  String toString() => name;
}

const List<DriverApp> kDriverApps = [
  DriverApp(
    name: 'Uber Driver',
    packageName: 'com.ubercab.driver',
    shortName: 'Uber',
  ),
  DriverApp(
    name: 'Ola Driver',
    packageName: 'com.olacabs.oladriver',
    shortName: 'Ola',
  ),
  DriverApp(
    name: 'Rapido Captain',
    packageName: 'com.rapido.rider',
    shortName: 'Rapido',
  ),
  DriverApp(
    name: 'Porter Partner',
    packageName: 'com.theporter.android.driverapp',
    shortName: 'Porter',
  ),
  DriverApp(
    name: 'Swiggy Delivery',
    packageName: 'in.swiggy.deliveryapp',
    shortName: 'Swiggy',
  ),
  DriverApp(
    name: 'Zomato Delivery',
    packageName: 'com.application.zomato.delivery',
    shortName: 'Zomato',
  ),
  DriverApp(
    name: 'Zepto Delivery',
    packageName: 'com.zepto.rider',
    shortName: 'Zepto',
  ),
  DriverApp(
    name: 'Blinkit Delivery',
    packageName: 'app.blinkit.onboarding',
    shortName: 'Blinkit',
  ),
  DriverApp(
    name: 'Shadowfax Partner',
    packageName: 'in.shadowfax.gandalf',
    shortName: 'Shadowfax',
  ),
  DriverApp(
    name: 'Borzo Courier',
    packageName: 'global.dostavista.courier',
    shortName: 'Borzo',
  ),
  DriverApp(
    name: 'Dunzo Partner',
    packageName: 'runner.dunzo.com.dunzo_runner',
    shortName: 'Dunzo',
  ),
  DriverApp(
    name: 'BigBasket Partner',
    packageName: 'com.bigbasket.dapp.activity',
    shortName: 'BigBasket',
  ),
];

/// Packages that must never be inspected or clicked, even if they appear as
/// overlapping windows (system UI, YouTube, etc.).
const List<String> kBlacklistedPackages = [
  'com.android.systemui',
  'com.google.android.youtube',
];

/// Default order-context indicator tokens used by the native Order Context Guard.
const List<String> kOrderIndicatorTokens = [
  '\u20b9', // ₹
  r'$',
  'km',
  'min',
  'mins',
  'pickup',
  'drop',
  'கிமீ',
  'நிமி',
  'பிக்',
  'டிராப்',
];

/// Returns the known driver app for [packageName], or null for a custom package.
DriverApp? driverAppForPackage(String packageName) {
  for (final app in kDriverApps) {
    if (app.packageName == packageName) return app;
  }
  return null;
}

/// Human-friendly label for any package, including custom ones.
String driverAppLabel(String packageName) {
  return driverAppForPackage(packageName)?.name ?? packageName;
}

/// True when the package is a system banner source that must be ignored.
bool isBlacklistedPackage(String packageName) {
  return kBlacklistedPackages.contains(packageName);
}
