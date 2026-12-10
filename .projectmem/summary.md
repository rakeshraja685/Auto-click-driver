# projectmem - Auto Clicker

_Last updated: 2026-12-10_

## Project purpose
Replace this placeholder with a concise description of what this project does, who it serves, and the main technologies or runtime assumptions.

## Recent issues
- [OPEN] #0007 Audit found overlay revocation crash, incomplete-tree acceptance, ignored view IDs, and competing Flutter event subscriptions. [android/app/src/main/kotlin/com/autoclicker/driver/AutoAcceptAccessibilityService.kt] (open)
- [OPEN] #0006 Native parser rejects rupee fares and labelled metre/split fields; destination regex alternation loses Destination/Dropoff values. [android/app/src/main/kotlin/com/autoclicker/driver/OfferEngine.kt:22] (open)
- [OPEN] #0005 Rules editor shows base values instead of active profile, and valid decimal schedule inputs can crash int.parse. [lib/screens/rules_screen.dart:49] (open)
- [OPEN] #0004 Android build fails: MainActivity uses old save API and drops distance/profile fields; start/history channel contracts are stale. [android/app/src/main/kotlin/com/autoclicker/driver/MainActivity.kt:267] (open)
  - Partial attempt: Repaired full-map configuration, full status/start response, history endpoints and MethodChannel error propagation; added native tests. Build verification pending.
- [OPEN] #0003 Practice simulator uses obsolete offer text, ignores distance/profile rules in expected outcomes, and hides native errors. [lib/screens/test_sandbox_screen.dart:85] (open)
  - Partial attempt: Replaced obsolete simulator payloads with labelled fare and independent pickup/trip distances. Displays native rule decisions/reasons; propagates unavailable-engine errors instead of false blocked results.
- [OPEN] #0002 Full application audit requested: reported failed tests and distance-based order picking not working. [lib/] (open)
- [DONE] #0001 Codex node_repl and cua_repl MCP startup fail with missing path (os error 3). [C:/Users/rakes/.codex/config.toml] (fixed)

## Decisions
- No decisions logged yet.

## Notes
- Initial commit: Auto-click driver Flutter app

## Key files
- `.gitignore`
- `.metadata`
- `DEVICE_TEST_CHECKLIST.md`
- `RELEASE.md`
- `analysis_options.yaml`
- `android/.gradle/9.5.0/checksums/checksums.lock`
- `android/.gradle/9.5.0/checksums/md5-checksums.bin`
- `android/.gradle/9.5.0/checksums/sha1-checksums.bin`
- `android/.gradle/9.5.0/executionHistory/executionHistory.bin`
- `android/.gradle/9.5.0/executionHistory/executionHistory.lock`
- `android/.gradle/9.5.0/fileChanges/last-build.bin`
- `android/.gradle/9.5.0/fileHashes/fileHashes.bin`
- `android/.gradle/9.5.0/fileHashes/fileHashes.lock`
- `android/.gradle/9.5.0/fileHashes/resourceHashesCache.bin`
- `android/.gradle/9.5.0/gc.properties`
- `android/.gradle/buildOutputCleanup/buildOutputCleanup.lock`
- `android/.gradle/buildOutputCleanup/cache.properties`
- `android/.gradle/buildOutputCleanup/outputFiles.bin`
- `android/.gradle/file-system.probe`
- `android/.gradle/noVersion/buildLogic.lock`

## Open questions
- None logged yet.
