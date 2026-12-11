# Application test target (A5)

Date: 2026-12-04. Status: both phases complete on 2026-12-11. Implementation and acceptance evidence is recorded in `2026-12-04-app-test-target-notes.md`. Issue: [#11](https://github.com/juan294/captalo/issues/11). Phases: [phase 1](2026-12-04-app-test-target-phases/phase-1.md), [phase 2](2026-12-04-app-test-target-phases/phase-2.md).

## Objective

Close acceptance finding A5 (`docs/release/2026-11-25-core-reader-acceptance.md:55`): the app has no test target, and `.rpi/release-profile.json:21` makes `executable-application-tests` a requirement before the first production release. The playbook also requires "the actual automated app tests and coverage reporting" in the declared verification selection before that release (`docs/release/release-playbook.md:33`).

Scope:

- A hosted test target, `CaptaloTests`, for the `Captalo` app module, using Swift Testing, runnable unsigned and Debug only.
- Tests for app-target seams that `CaptaloCore` cannot reach, starting with the deferrals in `docs/plans/2026-11-15-captalo-core-reader-notes.md:147` (D22, region overlay controller) and `:203` (D30, settings rendering, now partly covered by `panel-render`).
- A `make test-app` target, a tested result reader that fails on zero, failed or skipped tests and records line coverage, and a new `app-test-debug` check in `.rpi/policy.json`.
- Correct the stale fields of `.rpi/release-profile.json`.

Out of scope: speech-path changes (`SpeechService`, `AVAudioSink`, `CaptaloSpeech`), UI tests that drive other apps, hosted CI changes (`ci.yml` changes only through Sutura), publication, the Wave B charter and all candidate-bound checks.

## Baseline

`develop` at `0f7365569bffcf1ff9c288e744eb4840418c2530`, clean, equal to `origin/develop` (checked 2026-12-04). No research artifact exists for this topic; the facts below come from source reads and one local probe in this session.

Project facts (read 2026-12-04):

- One target, `Captalo` (application), `objectVersion = 77` with a synchronized root group (`Captalo.xcodeproj/project.pbxproj:6`, `:20-26`, `:63-90`). Both configurations set `ENABLE_HARDENED_RUNTIME = YES` (`:351`, `:398`), `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and Swift 6. The shared scheme has an empty `TestAction` (`Captalo.xcodeproj/xcshareddata/xcschemes/Captalo.xcscheme`).
- Launch does real work: `CaptaloApplicationDelegate.applicationDidFinishLaunching` creates the status item, registers the three global shortcuts, and calls `prepareVoice()` (`Captalo/App/CaptaloApplicationDelegate.swift:9-31`). `prepareVoice` takes the model store's consumer lock; a second instance gets `.secondInstance` and terminates (`Captalo/App/CaptaloAppStateVoice.swift:28-32`). `applicationShouldTerminate` and `applicationDidBecomeActive` use `CaptaloAppState.shared` (`:40-51`).
- `CaptaloAppState.shared` uses `UserDefaults.standard` (`Captalo/App/CaptaloAppState.swift:9`, `:93-101`), and its init is private.
- `RegionOverlayController.select()` creates `SessionKeyTap()` directly (`Captalo/UI/RegionOverlay/RegionOverlayController.swift:35`); its only caller is `Captalo/App/CaptaloAppStateRegion.swift:22`.
- `make verify` runs the 18 checks in `.rpi/policy.json` through `.rpi/scripts/rpi-verify.py`. Hosted CI lists its 13 steps explicitly (`.github/workflows/ci.yml`), so a new policy check does not change hosted CI.
- `Scripts/set-version` requires every configuration that has `MARKETING_VERSION` to have one `CURRENT_PROJECT_VERSION` and one `CAPTALO_PRERELEASE`, all equal (`Scripts/set-version:75-96`).

Probe evidence (local, 2026-12-04, Xcode-beta 27.0 `27A5218g`, macOS 27.2.1). A minimal project in the scratchpad with the same relevant settings (objectVersion 77, synchronized groups, hardened runtime, Swift 6, MainActor default isolation, `LSUIElement`) and a hosted Swift Testing bundle:

1. `xcodebuild … CODE_SIGNING_ALLOWED=NO test` passed 3 of 3 tests, including `@testable import` of the app module and an `NSPanel` ordered front and out.
2. At `applicationDidFinishLaunching`, `NSClassFromString("XCTestCase")`, `XCTestConfigurationFilePath`, `XCTestBundlePath` and `XCTestSessionIdentifier` were all present, and a scheme `TestAction` environment variable was visible.
3. `Bundle.main` in the tests is the host app, so `UserDefaults.standard` is the app's own domain.
4. `xcrun xcresulttool get test-results summary` returns `totalTestCount`, `passedTests`, `failedTests`, `skippedTests`, `expectedFailures` and `result`; `xcrun xccov view --report --only-targets --json` returns line coverage per target.
5. After the run, the host app contained `Contents/PlugIns/ProbeTests.xctest`: `xcodebuild test` embeds the test bundle in the host app.

The probe did not use this repository's packages, build phases or models; phase 1 repeats each point on the real project.

## Decisions

These are proposed for owner acceptance with the plan.

1. **Hosted unit tests, Swift Testing, Debug only.** A hosted bundle is the only way to `@testable import` an app target. Swift Testing matches `CaptaloCore`. Release has no testability; the Release app stays covered by `app-build-release`, `bundle-check`, `offline-test` and `completeness-test`.
2. **Separate DerivedData for app tests** (`.local/build/DerivedData-tests`). Probe point 5 shows that a test run adds `CaptaloTests.xctest` to the host app. In the shared DerivedData, a later `make install CONFIG=Debug` (`Makefile`, `install` target) or `bundle-check` would see that bundle. The cost is a second Debug build of the app and its packages.
3. **No test bundle can be installed.** `Scripts/install` refuses an app that contains `Contents/PlugIns/*.xctest`, and `Scripts/shell-audit` fails when a built app in `.local/build/DerivedData` contains one. This is a gate, not a fallback.
4. **A Debug-only test-host mode in the app delegate.** When `XCTestConfigurationFilePath` is set (probe point 2), the delegate does no startup: no status item, no global shortcuts, no voice preparation, no `CaptaloAppState.shared`. Without it, a test run would take the model store lease, which ends the installed app or the test host (`CaptaloAppStateVoice.swift:28-32`), and would register the same global shortcuts as the installed app. The code is inside `#if DEBUG`, and `shell-audit` checks that the Release binary does not contain the marker string. This follows the existing Debug-only `PanelDebugCommands` path (`CaptaloApplicationDelegate.swift:10-13`). It is one code path per launch, not a fallback.
5. **Test seams with defaults, no behavior change.** `RegionOverlayController` takes a tap factory whose default is `SessionKeyTap()`; `CaptaloAppState` gets an internal `init(defaults:)` (the `shared` instance still uses `.standard`); `RegionOverlayController.panels` becomes `private(set)`. Production callers do not change.
6. **Tests never write the app's real preferences.** Tests use a disposable domain with the prefix `com.thecreativetoken.captalo.tests.` and the out-of-process delete from `Packages/CaptaloCore/Tests/CaptaloCoreTests/ReadingPreferencesTests.swift:6-32` (D29). No test writes `KeyboardShortcuts` bindings, because the library stores them in `UserDefaults.standard`, which is the app's real domain in the host (probe point 3).
7. **Tests never trigger a system prompt, sound, key event or menu-bar icon.** Excluded: `requestScreenRecording`, `readRegion`, `speakSelection`, `playSample`, `prepareVoice`, `setLaunchAtLogin`, `KeyEventAdapter`, `MenuCopyAdapter`, `AVAudioSink` playback, `ScreenRegionCapturer` and `StatusItemController`. These stay with the existing probes and owner checks.
8. **Coverage is reported, not gated.** `Scripts/app-test-report` records line coverage for `Captalo.app` in its summary, as the playbook requires, and sets no threshold. The playbook says not to manufacture a coverage percentage (`docs/release/release-playbook.md:7`). A threshold needs a separate owner decision.
9. **App tests stay local.** `app-test-debug` joins `make verify` only. Running it on the hosted runner would need a `ci.yml` change, which belongs to Sutura; this plan reports that option and does not make the change.
10. **Release profile.** Set `stage` to `beta`. Remove `no-application-test-target` when phase 2 is accepted. Replace `no-runtime-acceptance-evidence` with `no-candidate-bound-runtime-evidence`, because runtime evidence exists but none is bound to a production candidate. Keep `no-captalo-signing-or-distribution-pipeline`: the betas were packaged by hand and the playbook says there is no packaging script (`docs/release/release-playbook.md:7`). This corrects the 2026-12-04 status summary, which called that gap stale without evidence.

## Options considered

| Option | For | Against | Choice |
| --- | --- | --- | --- |
| Hosted unit-test bundle in the app (chosen) | Reaches app code with `@testable`; one build; works unsigned (probe) | Host launch must be made inert (decision 4); test bundle is embedded in the host (decision 2) | Chosen |
| Move more app code into a package and test it there | No host process | Large refactor of AppKit adapters for little gain; D21 shows the cost; app wiring stays untested | Rejected |
| UI test target (XCUITest) | Exercises real UI | Needs a signed runner and Accessibility for the runner; would drive the user's apps and menu bar during `make verify` | Rejected |
| Extend `--render-panel` style launch commands | Existing pattern | Not a test framework: no per-test results, coverage or skip accounting | Rejected |

## Phases

| Phase | Result | Gate |
| --- | --- | --- |
| [1. Test target and verification wiring](2026-12-04-app-test-target-phases/phase-1.md) | `CaptaloTests` target, inert test host, `make test-app`, `Scripts/app-test-report`, install and audit guards, `app-test-debug` in `make verify`, docs | Owner acceptance |
| [2. App seam tests and profile update](2026-12-04-app-test-target-phases/phase-2.md) | Tests for the region overlay controller, app state with disposable defaults, Accessibility adapter error paths and the build label; release profile and A5 disposition | Owner acceptance |

Phase 2 depends on phase 1. Each phase follows implement, independent review, repair, simplify, verify, and stops for acceptance.

## Success criteria for the plan

Automated (all in `make verify`, run sequentially, on the phase's final tree):

- `app-test-debug` passes with more than zero tests, no failure, no skip and no expected failure, and its summary records line coverage for `Captalo.app`.
- The 18 existing checks still pass.
- `Scripts/set-version --check <current version>` exits 0 on the changed project file.
- `script-test` covers `Scripts/app-test-report` and the new install and audit guards.

Manual (owner, after phase 2):

- While the installed `/Applications/Captalo.app` runs, `make test-app` completes, and the installed app keeps its menu-bar icon, its shortcuts and its reading. This is the only check that proves decision 4 against a running instance.

## Stuck states and recovery

| State | Who sees it, and what they see | How it ends | Proof |
| --- | --- | --- | --- |
| Test host mode is active in a normal launch (no icon, no shortcuts) | A developer running a Debug build | The mode needs `XCTestConfigurationFilePath`, which only XCTest sets; Release builds do not contain the code | `shell-audit` fails if the Release binary contains `XCTestConfigurationFilePath`; `HostIsolationTests` asserts the mode is on only under XCTest |
| Test host mode misses, and the host runs full startup | `make verify`: `HostIsolationTests` fails with "startup ran in the test host" | The run fails before any later test; fix the guard | `HostIsolationTests.startupDidNotRun` |
| Zero tests ran, or a test was skipped or expected to fail | `make verify`: `app-test-report` exits 1 and names the count and the `.xcresult` path | Fix the test or the target; no pass is recorded | `test_app_test_report.py` fixtures for zero, failed, skipped and expected-failure summaries |
| The result bundle or `xcresulttool` output is missing or unreadable | `app-test-report` exits 1 with the path and the tool's error | Rerun after fixing the cause; never a pass | `test_app_test_report.py` missing-file and bad-JSON cases |
| A test hangs (for example, an overlay continuation that never resumes) | `make verify` stops at the time allowance and reports the test | `xcodebuild` ends the test after its allowance (60 s per test); Swift Testing `.timeLimit(.minutes(1))` on each suite | Phase 1 criterion: the Makefile passes the allowance flags; reviewed in the log |
| A built app in the shared DerivedData contains a test bundle | `make install`: refused with the bundle path and "remove `.local/build/DerivedData/Build/Products/<config>/Captalo.app` and build again"; `shell-audit` fails with the same text | The developer removes that app and runs `make install` again | `test_scripts.py` install refusal case; `test_shell_audit.py` case |
| A disposable preferences domain is left behind | `app-test-debug` fails with "disposable plist left behind" | The same out-of-process delete as D29; the residual leak D29 describes is still unexplained | Assertion in the shared `withSuite` helper |

## Consumer sweep

Searches run on 2026-12-04 at `0f73655`:

- `grep -rn 'RegionOverlayController(' --include='*.swift' Captalo Packages`: `Captalo/App/CaptaloAppStateRegion.swift:22`. Covered by phase 2 (default argument, call unchanged).
- `grep -rn 'CaptaloAppState(' --include='*.swift' Captalo Packages`: `Captalo/App/CaptaloAppState.swift:9`. Covered by phase 2 (the `shared` instance still uses `.standard`).
- `grep -rn 'CaptaloApplicationDelegate' --include='*.swift' Captalo`: `Captalo/App/CaptaloApp.swift:5`. Covered by phase 1 (no signature change).
- `grep -rln 'project.pbxproj\|Captalo.xcodeproj' Scripts Makefile .github .rpi/policy.json`: `Scripts/set-version`, `Scripts/shell-audit`, their tests, `Makefile`. Covered by phase 1: the test target sets no `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` or `CAPTALO_PRERELEASE`, and no network setting; `set-version --check` and `shell-audit` run in phase 1 acceptance.
- `grep -rln 'DerivedData' Scripts Makefile .github docs/release`: `Scripts/bundle-check`, `Scripts/shell-audit`, `Scripts/completeness-test`, its test, `Makefile`. Covered by decision 2 (tests use their own DerivedData) and decision 3 (guards).
- `grep -rn '\-scheme' Scripts Makefile .github`: `Makefile:23` only. `xcodebuild build` with the scheme builds only `buildForRunning` entries; phase 1 confirms that `build-unsigned-*` does not build `CaptaloTests`.
- `Scripts/release-evidence` reads `verification_checks` from `.rpi/policy.json` and requires each in the receipt. The new check becomes required automatically; no change.
- `.github/workflows/ci.yml` lists its steps explicitly. Excluded: not changed (decision 9).

## Original planning handoff (2026-12-04)

- Objective and scope: above. Authorized so far: planning only. Implementation needs owner acceptance of this plan; it is local work on a worktree, integrated into `develop` by the integration owner. No push, tag or release is part of it.
- Base: `develop` at `0f7365569bffcf1ff9c288e744eb4840418c2530`, clean, in sync with `origin/develop`. No worktree exists yet.
- Project overlay: `.rpi/project/rpi-plan.md` does not exist (only `.rpi/project/rpi-release.md`), so none was applied.
- Evidence limits: the probe ran on a minimal project, not this one; phase 1 repeats it here. The scratch probe is disposable and is not evidence for the app.
- Resources: none allocated. The phase 1 DerivedData at `.local/build/DerivedData-tests` is a disposable build output owned by the implementing task.
- Next action: owner acceptance, then `/rpi-implement` for phase 1 in a worktree.
- After phase 2: the remaining A5-independent production gates are unchanged (Wave B, candidate-bound checks, listening checks, #8 disposition).
