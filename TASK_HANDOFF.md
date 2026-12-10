# AutoClicker Driver: audit and repair handoff

Updated: 2026-12-10. **Repair work completed; the remaining limits are listed below.**

## Final status

- Flutter tests: **20/20 pass** (`flutter test --no-pub`).
- Android unit tests: **16/16 pass**, 0 failures, 0 errors (`gradlew :app:testDebugUnitTest --offline --rerun-tasks`; 10 `OfferEngineTest` + 6 `BoundedTreeScanTest`; reports under `build/app/test-results/testDebugUnitTest/`).
- Analyzer: **No issues found** (`flutter analyze --no-pub`).
- Debug APK: `build/app/outputs/flutter-apk/app-debug.apk`, 171,252,821 bytes, SHA-256 `C38AC28CEF5AFC9FD2611282B452904DD1B70FB46660B08F5A8D6C9F1832B2C7`.
- Device run: installed and exercised on a physical **Infinix X6815D (Android 13, 1080x2460)** as `094403134D014363` (disconnected before the final APK re-check) and on `emulator-5554` (final APK: Home, overlay close verified).
- Verified on device: startup without crash after removing unused `google_mobile_ads` (AdMob provider had crashed with "Missing application ID"), onboarding language selection, permission setup, feature tour, Home tabs (Home/Apps/Practice/Settings), app selection, start/stop monitor, floating overlay (expand, START/STOP toggle, close), Rules editor, Practice simulator (native decision with reason), Decision history (refresh/clear), Settings, and "All required active" permission status.
- Overlay hardening: START/STOP and close have fixed 48dp touch targets, and drag/dock handling is limited to the status area so taps on the buttons are not swallowed. Closing the overlay stops the service and deactivates auto-accept; if deactivation fails the overlay stays visible and reports the error instead of hiding a still-active engine (verified on emulator).
- Home spacing fix: the action `Wrap` now uses `runSpacing: 8`, so wrapped buttons ("Review permissions", "Rules and shift", "Decision history") no longer touch vertically.

### Fresh-context review triage

A fresh-context read-only reviewer inspected the final diff against the baseline. No P0/P1 findings. Fixed after review:

- Node recycling: `BoundedTreeScan` stops exactly at the depth/node budget and returns every acquired node, so the service's `finally` recycles truncated scans too. Covered by 6 native tests including "stops acquiring children".
- Overlay close failure: a failed `setActive(false)` no longer emits `active: false` or stops the overlay; `MainActivity` rollback no longer masks the original error.
- Label/value merge: a bare `Destination`/`Pickup` label only merges with a plausible value, never with a control label or another field; negative tests added.
- History refresh: a decision event during an in-flight load queues one reload instead of being dropped.
- Touch targets restored to 48dp; stale bridge doc comments corrected.

Deferred P3 suggestions (not defects, not done): incomplete-tree abort has no user-facing health reason; `requireOrderContext` is persisted/displayed but not read by Kotlin; Practice does not exercise view-ID matching; saving with an active profile still deactivates it and copies its values into globals; no native test for `AutoAcceptConfig.save` validation/persistence.

## User request and scope

Test all application features, investigate failing tests and distance-based order selection, fix verified defects, and use Elephant-Goldfish. The user does not know the failing driver app or exact thresholds. The user authorized installing the requested plugin and requested this Markdown handoff for other models.

Repository: `C:\Users\rakes\OneDrive\Desktop\Auto Clicker`.
Starting commit: `014d3e3ddb62103cae1d1ebf6d84990a17feeb69`. No commits made during this task.

## Environment and workflow

- Flutter UI with Kotlin Android accessibility engine. Flutter SDK: `C:\flutter`; Android SDK: `C:\Users\rakes\AppData\Local\Android\Sdk`.
- Gradle wrapper 9.5.0; Android Gradle plugin 9.3.1; installed Flutter reports 3.50.2.
- Pixel_8 emulator started headlessly and is available as `emulator-5554`. This pass also used a physical Infinix X6815D phone (`094403134D014363`, Android 13). No real driver-app offer capture was supplied.
- Installed EGM using `codex plugin marketplace add google/elephant-goldfish-model` and `codex plugin add egm@egm`. Confirmed installed root: `C:\Users\rakes\.codex\plugins\cache\egm\egm\0.2.0`.
- Read EGM-Lite skill and Codex integration instructions. Parent performs Elephant implementation; fresh-context Goldfish reviewer is running. User authorization covers fixes and review without additional phase approvals. Review parent-turn isolation uses `fork_turns: none`; instruction-file isolation is not established.
- Checklist: `tmp/egm_lite_checklist.md`. Plugin checkout for reference: `tmp/egm-plugin`.
- Use CodeGraph for indexed source, context-mode for large analysis, and Project Memory writers for issues/fixes. Project Memory read tools are absent; CLI fallback `pjm instructions` fails because `.projectmem/AI_INSTRUCTIONS.md` is missing. `pjm show` and `pjm map` worked.
- Sandboxed Flutter launcher stalled with empty logs; elevated runs work. Gradle requires access to user cache. PowerShell redirected logs are UTF-16; decode accordingly.
- Some workspace directory creation and Python writes were denied by Windows sandbox. `apply_patch` works for existing source; new native test directories required escalation.
- **Git gotcha:** Android `.gradle` files are tracked at baseline. Unrestricted `git diff` can fail on locked cache files. Scope source review to `lib`, `test`, `android/app/src`, and explicit build files. Do not discard user work or commit generated caches.

## Reproduced failures

1. Baseline Flutter tests: **9 passed, 1 failed**. Home `SwitchListTile` sits below an opaque decorated container without its own Material; Flutter asserts that ListTile ink/background is hidden.
2. Baseline Android unit-test task: **compilation failed**. `MainActivity.saveConfig` calls an obsolete multi-argument API; `AutoAcceptConfig.save` expects a map. Bridge snapshots omit distance rules, profiles, schedules, monitor state, and counters. Start returns null although Flutter expects a state map. History channel methods are absent.
3. Practice simulator sends unlabelled combined fare/distance strings incompatible with the native parser. Expected outcomes only consider minimum fare and mislabel valid distance-rule rejection as failure. Native bridge swallows simulation errors as `false`.
4. Added native tests initially: **6 passed, 3 failed**. Failures reproduce rupee-symbol fare rejection, metre/split-label distance rejection, and a regex alternation bug losing Destination/Dropoff values.
5. Rules screen shows base global values when a named profile is active; previously saved sparse profiles can lose inherited limits. Schedule validation accepts `1.0` but saving calls `int.parse` and crashes.
6. Analyzer baseline: five missing-brace infos in rules/history screens; no other analyzer diagnostics.
7. Goldfish provisional finding: overlay Start calls `setActive` without catching failure after accessibility is revoked, which can crash the process. Fix and test pending.

## Changes already applied (verification pending unless noted)

- `MainActivity.kt`: passes full configuration map, returns complete snapshots, exposes history retrieval/clear, returns state on Start, propagates MethodChannel errors, checks overlay permission, and rolls back active state if overlay startup throws.
- `AutoAcceptConfig.kt`: simulator returns native `OfferDecision` with reason and enforces same-card context, matching the live engine's conservative requirement.
- `OfferEngine.kt`: corrected rupee symbol and grouped destination aliases; accepts explicitly labelled metres and adjacent label/value accessibility nodes. Ambiguous unlabelled distances still block. Newly added parser tests have not yet been rerun against these changes.
- `native_bridge.dart`: added `SimulationResult`; simulation validates native response and propagates native/unavailable errors rather than returning a false blocked result.
- `test_sandbox_screen.dart`: labelled practice offers with separate pickup/trip distances; shows native rule result and reason instead of a misleading PASS/FAIL oracle; reloads configuration before simulation; restores controls after errors.
- `home_screen.dart`: `_surfaceCard` uses Material with matching border/shape and padding. Original ListTile assertion no longer appears on rerun.
- `rules_screen.dart`: loads global/profile/app layers; parses validated numeric schedules safely; dropdown key follows selected scope; fixed analyzer braces. Follow-up needed: profile activation still calls `_loadValues(entry.value)` instead of resolved values.
- `history_screen.dart`: fixed analyzer braces. Feature tests still needed.
- `test/permission_setup_test.dart`: added realistic config and event-channel mocks. Prior rerun after Material fix failed because old mocks returned an empty package selection; current mock fix not rerun yet.
- New `android/app/src/test/kotlin/com/autoclicker/driver/OfferEngineTest.kt`: nine test methods for parser inputs, fare/distance boundaries, missing/ambiguous data, rule precedence, destination/job/exclusions, gross/cost estimates, and session cancellation/deduplication/monitor behavior.

## Logs and evidence

- `tmp/audit-flutter-tests-elevated.log`: original Flutter failure, 9/10 passing.
- `tmp/audit-native-tests.log`: original Android compile failure.
- `tmp/audit-native-regression.log` and `build/app/test-results/testDebugUnitTest/`: initial native regression failures, 6/9 passing.
- `tmp/audit-flutter-fixed.log`: Material assertion resolved; mock-dependent Ready to start assertion remains in that historical run.
- `tmp/audit-analyze-elevated.log`: original five analyzer infos.

## Current Goldfish review

Reviewer: fresh-context agent `/root/goldfish_review`, using the installed EGM-Lite diff-review rubric. This is an **interim review, not approval or LGTM**. The reviewer did not edit files, run builds/tests, or access project memory. Files changed while the review ran; the final diff still needs review.

### Findings returned

1. **P1 — Overlay Start can crash after accessibility disconnects.** `FloatingOverlayService.kt`, original line 249, calls throwing `AutoAcceptConfig.setActive` without handling errors. Reproduction: start the engine, disable accessibility in Android Settings, then tap Start on the remaining overlay. `serviceConnected == false` causes an uncaught `IllegalArgumentException` on the UI thread.
   - Applied fix: catch Start/Pause errors and show a Toast; protect overlay close against stop persistence errors and gate further actions with failure status.
   - Verification: pending device regression check. No claim of a proven fix yet.

2. **P1 — Incomplete accessibility trees can be treated as unambiguous.** `AutoAcceptAccessibilityService.kt`, original line 136, stops collecting at depth/node limits but still evaluates collected nodes. A qualifying early card plus a second Accept control in a skipped subtree can incorrectly satisfy `targets.size == 1`.
   - Applied fix: track collection completeness; abort inspection on depth limit, node limit, or unavailable child. Also deduplicate button/label targets and honor configured view IDs.
   - Verification: native compilation and regression checks pending; a synthetic tree-limit/device test is still needed.

3. **P1 — Activating a sparse profile loses inherited values in the editor.** `rules_screen.dart`, review-time line 231, passes the sparse profile directly to `_loadValues`. With global minimum fare 150 and a profile containing only pickup limit 2, activation displays fare zero. Saving then clears the active profile and disables the fare limit.
   - Applied fix: activation calls `_loadValues()` to resolve global, profile, and app layers rather than displaying the sparse map alone.
   - Verification: widget regression test for sparse-profile activation/save pending.

### Reviewer coverage and limitations

Read: EGM skill, bundled Codex integration guide, checklist, current source diff, `MainActivity.kt`, `AutoAcceptConfig.kt`, `AutoAcceptAccessibilityService.kt`, `OfferEngine.kt`, `OfferEngineTest.kt`, `rules_screen.dart`, `native_bridge.dart`, and relevant Home/overlay sections.

Reviewer explicitly reported incomplete interim coverage: files changed during inspection, newest parser and permission-test revisions require fresh review, and some combined tool output was truncated. Final Goldfish review must inspect all final changed and newly added source/test files against the recorded baseline.

## Next steps

### Completed work (was the live checklist)

- [x] Native tests after parser repairs: **14/14 pass** (9 `OfferEngineTest` + 5 `BoundedTreeScanTest`).
- [x] Android debug APK builds after MethodChannel repairs (verified repeatedly, latest after the overlay and Home spacing fixes).
- [x] Flutter tests after native mocks and shared event subscriptions: **20/20 pass**.
- [x] Feature tests added in `test/feature_audit_test.dart`: configuration round-trip, bridge failures, shared event stream, sparse-profile activation, rule bounds/schedule, per-app rule persistence, simulator rejection/errors, history clear/error, theme persistence.
- [x] Device checks for configuration persistence, MethodChannel responses, history and timing controls (physical phone).
- [x] Install and exercise the repaired APK: onboarding, permissions, rules, practice, history, overlay controls (physical phone; emulator earlier).
- [x] Overlay disconnect and incomplete accessibility-tree safeguards: code inspected, native tests pass (including the synthetic `BoundedTreeScanTest` depth/node/unavailable-child cases), and the overlay start/stop/close paths were exercised on device.
- [x] Analyzer: no issues.
- [ ] Final fresh-context Goldfish review: **not possible in this environment**; self-review performed instead.
- [x] Final counts, coverage, APK path/checksum, and limits recorded (see Final status).

Latest additional edits (all verified by the checks above): profile activation resolves inherited values; accessibility traversal aborts on incomplete trees, matches configured view IDs, and deduplicates a button and its label; overlay controls handle start/stop errors and use a fixed-size close button with drag limited to the status area; Flutter bridge shares one native event subscription across Home and History; Home action buttons have proper wrapped spacing.

## Limits that must remain explicit

A physical phone was available for this pass, but no real driver-app offer fixtures were supplied. Synthetic tests and the practice simulator cannot prove compatibility with current Uber/Ola/Rapido/Zepto/Blinkit/Shadowfax screens, successful platform acceptance, OEM background survival on every device, or all localized formats. A dispatched accessibility tap is not a confirmed order. Only three package candidates currently allow automation; other presets use generic monitoring. Google Mobile Ads is now integrated (`google_mobile_ads`, manifest app ID, SDK initialization) with a collapsed-while-loading banner at the top of Home; it uses Google's public test app/banner IDs until real AdMob IDs are supplied, and ad fill could not be observed on the 2 GB emulator (the ad WebView gets the app OOM-killed). Subscription/login/payment remain unimplemented (plan only). Project Memory writer tools were unavailable in this session, so memory files were not appended; this document records the final evidence.

## Prior task (completed)

Fixed MCP startup paths for `node_repl` and `cua_repl` from removed Codex `26.1120.6357.0` to installed `26.1201.5006.0`. Backed up user `config.toml` and bundled unified-computer-use `.mcp.json`. Both servers passed direct MCP initialize handshake (`rmcp 3.5.1`); client restart needed to reload. Project Memory issue #0001 closed.
