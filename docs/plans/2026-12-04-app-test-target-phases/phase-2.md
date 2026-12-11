# Phase 2: App seam tests and profile update

Plan: [Application test target (A5)](../2026-12-04-app-test-target.md). Entry condition: phase 1 accepted; `make verify` passed 19 of 19 on the phase 1 commit.

## Result

`CaptaloTests` covers the app code that `CaptaloCore` cannot reach and that runs without prompts, sound, key events or a menu-bar icon (plan decision 7). The release profile and the acceptance inventory record A5 as closed.

## Work units

The three test units do not share files. They are small, so one implementer is enough; they may run as separate units under one integration owner.

### 2A. Region overlay controller (D22) `[batch-eligible]`

Files: `Captalo/UI/RegionOverlay/RegionOverlayController.swift`, `CaptaloTests/RegionOverlayControllerTests.swift` (new).

Seam: `init(makeTap: @escaping () -> any KeyEventTap = { SessionKeyTap() })`, used at `RegionOverlayController.swift:35`; `panels` becomes `private(set)`. The caller at `Captalo/App/CaptaloAppStateRegion.swift:22` does not change.

A `FakeKeyTap: KeyEventTap` records `install` calls, stores the handler, returns a configured install result, counts `remove()` calls and reports a configured `isEscapeDown()`.

Tests, each with `.timeLimit(.minutes(1))`, written before the seam change where they can compile:

- `tapUnavailableShowsNoPanel`: install returns false; `select()` returns `.escapeUnavailable`; `panels` is empty.
- `cancelBeforeSelectCreatesNoTap`: `cancel()` then `select()` returns `.cancelled`; the factory was not called.
- `onePanelPerScreen`: while open, `panels.count == NSScreen.screens.count`.
- `screenChangeCancelsAndTearsDown`: while open, post `NSApplication.didChangeScreenParametersNotification`; `select()` returns `.cancelled`; `panels` is empty; `remove()` was called once. A second notification changes nothing.
- `escapeCancelsAndContainsTheKey`: while open, the handler gets Esc keyDown and returns true (swallowed); `select()` returns `.cancelled`; the handler gets Esc keyUp, returns true, and the tap is removed once.
- `supersededWhileOpenCancels`: `cancel()` while open; `select()` returns `.cancelled`; `panels` is empty.

"While open" means after `panels` is not empty, polled on the main actor for at most 2 s. The real panels are nearly transparent and close within the test; the crosshair cursor is pushed and popped by the controller.

Not tested here (owner checks stay): mouse selection, cursor restore, the real `SessionKeyTap`, and Esc against another app.

### 2B. App state with disposable defaults `[batch-eligible]`

Files: `Captalo/App/CaptaloAppState.swift`, `CaptaloTests/CaptaloAppStateTests.swift` (new).

Seam: `private init(defaults:)` at `CaptaloAppState.swift:93` becomes internal; `shared` (`:9`) is unchanged. Each test creates its own state with the phase 1 disposable-defaults helper and never touches `shared`.

Tests:

- `speedSnapsAndPersists`: `setSpeed(1.32)` gives `speed == 1.35`, `readingSettings.current.speed == 1.35`, and `ReadingPreferences.load` from the disposable domain returns 1.35.
- `unknownVoiceIsIgnored`: `setVoice("missing_voice")` leaves `voice` and the stored value unchanged.
- `bundledVoicePersists`: `speechService.voices` is not empty (the test host bundles `Models.manifest.json`); `setVoice(voices.last!)` stores it.
- `overlayFailureOpensSetupAtOnce`: `recordRegionOutcome(.failed(.overlayUnavailable))` calls `onSetupRequired` once, and `regionFailureNotice` names the Accessibility permission.
- `recognitionFailuresSurfaceAtThreshold`: one fewer than `OcrFailureCounter.threshold(for: .ocrFailed)` gives no notice and no setup call; the next one gives the "could not be recognized" notice.
- `voiceErrorRequestsSetup`: `reportVoiceError()` sets `lastReadingError` and calls `onSetupRequired` once.
- `setupEnvironmentMirrorsState`: changing `voiceState`, `accessibilityPermissionGranted` and `screenRecordingGranted` is reflected in `setupEnvironment`.
- `panelShowsTheBuild`: `panelInput.build != .unknown` (the test host has `build-info.json`).

Constructing the state creates `SpeechService`, which builds a `ModelStore` value and an `AVAudioSink` (`Captalo/Services/Speech/SpeechService.swift:15`, `:19`). Neither prepares the store nor plays sound until `prepare()` or a reading, which no test calls.

### 2C. Accessibility adapter error paths `[batch-eligible]`

Files: `CaptaloTests/AccessibilityAdapterTests.swift` (new). No production change.

- `nonElementReferenceIsAnError`: an `ElementRef` that wraps a string gives `.error` from `selectedText`, `selectedTextRange`, `string(for:in:)` and `textMarkerSelection` (`Captalo/Services/Capture/AccessibilityAdapter.swift:42-71`, `:86-89`). This holds with or without Accessibility trust.

Trust-dependent results are not asserted: the test host's trust depends on the machine.

### 2D. Records (integration owner)

Files: `.rpi/release-profile.json`, `docs/release/2026-11-25-core-reader-acceptance.md`, `docs/release/release-playbook.md`, `docs/plans/2026-11-15-captalo-core-reader-notes.md` (D22 and D30 status lines only).

- Release profile, per plan decision 10: `stage` to `beta`; remove `no-application-test-target`; replace `no-runtime-acceptance-evidence` with `no-candidate-bound-runtime-evidence`; keep `no-captalo-signing-or-distribution-pipeline`; `release_ready` stays false.
- Acceptance inventory A5: "Closed" with the phase 2 commit, the test count and the coverage figure from `app-test-debug-summary.json`.
- Playbook `:7`: name the app tests and where their coverage is recorded.
- Core reader notes: D22 gets a status line pointing at `RegionOverlayControllerTests`; D30 gets a status line saying that the menu-bar panel's rendering is checked by `panel-render` and that no app test renders it.

## Verification

Automated (sequential, final tree):

1. `make test-app`: passes with every test from 2A to 2C plus phase 1's; 0 failed, 0 skipped; coverage recorded.
2. No file `~/Library/Preferences/com.thecreativetoken.captalo.tests.*.plist` from this run remains 60 s after it.
3. `make verify`: 19 of 19 pass.
4. TDD evidence: the 2A tests that compile before the seam change, and the 2B tests before `init(defaults:)` becomes internal, are shown failing or not compiling first; logs kept in `.local/build/logs`.

Manual (owner, once, on this Mac):

- With the installed `/Applications/Captalo.app` running and its shortcuts set, run `make test-app`. Afterwards the installed app still has its menu-bar icon, the read shortcut still reads a selection, and the app's own preferences are unchanged (`defaults read com.thecreativetoken.captalo` before and after match).

## Handoff

The test implementation is `8530be9`. The 17 hosted tests passed with 11.4% app line coverage. The installed-app check and preference cleanup results are recorded in `2026-12-04-app-test-target-notes.md`. The full local gate uses the versioned verification selection in `.rpi/policy.json`.
