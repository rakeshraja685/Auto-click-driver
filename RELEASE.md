# Build and release

The project uses Flutter for its interface and Kotlin for Android accessibility, local decisions, and floating controls. Driver-app presets are discovery entries, not verified compatibility claims. Start device validation in Monitor mode.

## Checks

Run from the project root:

```powershell
flutter analyze --no-pub
flutter test --no-pub
cd android
./gradlew.bat :app:testDebugUnitTest
cd ..
flutter build apk --debug --no-pub
```

Complete `DEVICE_TEST_CHECKLIST.md` before distributing a build for live automation. Automated tests cannot establish driver-app compatibility or successful platform acceptance.

## Signing

Debug builds use Android's development key. Release builds require the owner's private signing identity and never fall back to debug signing.

1. Keep the release keystore in a private, backed-up location outside this project.
2. Copy `android/key.properties.example` to `android/key.properties` and supply the keystore path, alias, and passwords locally.
3. Increase the version and build number in `pubspec.yaml` for each update. Preserve the application ID and signing key to update an installed release.
4. Run the checks and device pilot, then run `flutter build apk --release --no-pub`.
5. Copy the resulting APK to a filename containing the version and build number. Record its SHA-256 hash with `Get-FileHash -Algorithm SHA256 <apk-path>` and the tested Android and driver-app versions.
6. Distribute only the reviewed, signed artifact. Retain its checksum, release notes, and the prior artifact for investigation. Android normally rejects downgrades; issue a higher-version corrective update instead.

The local signing file and keystores are ignored by version control. Do not include signing secrets in logs, prompts, or shared release notes. No update server or automatic download mechanism is included.

## Pilot scope

Follow the report's proposed pilot with approximately 10 drivers across several device brands. Record missed offers, incorrect decisions, wrong taps, service interruptions, battery impact, and setup difficulty. Begin with Monitor mode and manually compare visible offers with local decisions. Do not treat offered fare or a successful tap as completed-trip earnings.

OCR, cloud dashboards, referrals, and advanced route planning remain deferred as requested by the report. Pricing and commercial launch are business experiments, not application features.
