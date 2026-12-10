# Device Test Checklist (AutoClicker Driver)

Use this checklist on real Android phones before relying on the app in production. Record the app version, driver-app version, device model, Android version, and test result. Presets do not establish live compatibility.

## Release gate: offer decisions and cancellation
- Start in Monitor mode. Confirm that no tap occurs, even when the decision is `would_accept`.
- Compare a labelled 70 fare plus 500 incentive against a 100 minimum. The offer must be skipped.
- Test exact fare and distance boundaries, missing values, duplicate labels, and conflicting amounts. Missing or ambiguous required data must block automation.
- Check pickup and trip distances independently. For fare 150, pickup 2 km, and trip 8 km, gross distance estimate is 15/km. Hourly estimates require both usable pickup and trip durations.
- Put a Terms dialog or unrelated fare beside an Accept button. Context and fare must come from the same offer card.
- Schedule a delayed action, then change the offer, switch apps, pause, change rules, or let the offer expire. No stale tap may occur.
- Keep the same offer visible through repeated accessibility events. No repeated tap should occur.
- Confirm attempts and unknown outcomes are separate from confirmed acceptance. A successful accessibility click is not proof of acceptance.
- Verify the history records time, app, available values, decision, and reason. Clear history and restart to confirm removal persists.
- Switch profiles and per-app rules. Confirm effective thresholds match the selected configuration after restart.
- Test timed pause/resume, automatic stop, notification pause, and optional spoken alerts. Pausing must cancel queued clicks immediately.
- Test destination, excluded-area, and job-type rules with missing and explicit fields. Do not infer geography from unrelated text.
- Revoke accessibility or overlay access while active. Confirm stopped/disconnected health and actionable recovery; a failed start or save must not appear successful.
- Verify all twelve preset packages can be discovered when installed on Android 11+.
- Compare all new controls in English, Tamil, and Hindi, with large text and dark mode.
- Pilot Monitor mode for a full shift before testing automation on each exact supported driver-app version.

## 1) Environment
- Android 10+ device, charger connected (testing can be battery-intensive).
- Install the release/debug build you intend to test.
- Note device brand/model and Android version (OEM battery rules vary).

## 2) Permissions (must all be green/ready)
- Accessibility Service: enabled for `AutoClicker Driver`.
- Display over other apps (overlay): allowed.
- Battery optimization: set to **Not optimized** (or exempted) for the app.
- Notifications: allowed (Android 13+) so foreground service notification appears.

## 3) App configuration
- In **Target Driver Apps**, select only apps installed on the phone.
- Add keywords that match the **exact** button text in your language (e.g. Tamil). Defaults include some Tamil words, but verify.
- If the app uses stable View IDs, add them under **Advanced** for higher reliability.
- Keep **Order Context Guard ON**. If localized text cannot be evaluated, use Monitor mode and collect a test fixture; do not weaken the guard.
- Start with **Instant (0ms)** only after confirming correctness; use **Humanized** if you need delay.

## 4) Functional tests (Safe Test Simulator first)
- Open **Safe Test Simulator** in the app.
- Run Case A: expect **PASS · WOULD CLICK**.
- Run Case B: expect **PASS · BLOCKED**.
- Run Case C: expect **PASS · BLOCKED**.

## 5) Live tests (real driver apps)
- Open the real driver app, go online/wait for a test order if possible.
- Enable **Master Auto-Accept** in the app, confirm floating pill shows **Active**.
- Verify: click happens only on order cards/popups, not on Terms/permission dialogs (with guard ON).
- Verify cooldown: after one accept, no immediate double-tap on next screen transition.
- Test with screen on; test briefly with app in foreground workflow (driver’s normal use).

## 6) Stability / OEM checks
- Lock screen? Usually not recommended while driving/online—test your OEM’s behavior.
- Switch apps briefly, return: confirm service still active and pill still controllable.
- Reboot device: confirm you re-enable accessibility if OEM resets it (common on some brands).

## 7) Language (Tamil etc.)
- Add the exact Accept button text shown in that language to Keywords.
- If localized distance/pickup/drop labels are unsupported, add a reviewed parser fixture before enabling automation.

## 8) Stop conditions (do not use)
- If clicks happen on wrong buttons/dialogs repeatedly, disable Master and recheck keywords/View IDs and Guard.
- Do not use in ways that violate the driver platform’s terms of service.
