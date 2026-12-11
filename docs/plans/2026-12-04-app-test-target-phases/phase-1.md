# Phase 1: Test target and verification wiring

Plan: [Application test target (A5)](../2026-12-04-app-test-target.md). Entry condition: the owner accepted the plan; `develop` is clean and its head is recorded in the handoff below before the worktree is created.

## Result

`CaptaloTests` exists as a hosted Swift Testing target. Its host app does no startup. `make test-app` runs it in its own DerivedData with coverage, and `Scripts/app-test-report` turns the result bundle into a pass or a failure. `app-test-debug` is a `make verify` check. No built app with a test bundle can be installed.

## Work units

### 1A. Result reader `[batch-eligible]`

Files: `Scripts/app-test-report` (new, Python 3, executable), `Scripts/tests/test_app_test_report.py` (new), fixtures under `Scripts/tests/fixtures/app-test-report/`.

TDD: write the fixture cases first, from the probe's real `xcresulttool` and `xccov` JSON shapes (plan, probe point 4).

```
@ app-test-report(xcresult, --summary out.json) -> exit 0 | 1
ctx: xcrun xcresulttool, xcrun xccov (injectable runner for tests)
pre: xcresult path given
do:
  1. parse test-results summary JSON (totals, result)
  2. validate totalTestCount > 0, failed == 0, skipped == 0, expectedFailures == 0, result == "Passed"
  3. parse coverage report; lookup target "Captalo.app" line coverage
  4. write summary JSON (commit, counts, coverage, xcresult path)
  5. emit one line: "app-test-report: N passed, coverage X.X% (Captalo.app)"
fail: missing bundle, tool error, bad JSON, no Captalo.app coverage entry -> exit 1 naming the path and cause
risk: xcresulttool output shape differs across Xcode versions -> fixture per shape seen
```

Cases in `test_app_test_report.py`: pass; zero tests; one failure; one skip; one expected failure; result not "Passed"; missing bundle; tool exits non-zero; invalid JSON; coverage without `Captalo.app`. Each failure case asserts exit 1 and that the message names the count or the path.

### 1B. Install and audit guards `[batch-eligible]`

Files: `Scripts/install`, `Scripts/shell-audit`, `Scripts/tests/test_scripts.py`, `Scripts/tests/test_shell_audit.py`.

- `Scripts/install`: before `stage()` (`Scripts/install:128`), refuse a built app that has any `Contents/PlugIns/*.xctest`, with the message from the plan's stuck-state table. The installed app is untouched.
- `Scripts/shell-audit`: for each built app it already checks (`Scripts/shell-audit:44-53`), fail if `Contents/PlugIns/*.xctest` exists. For the Release app, fail if `strings` on `Contents/MacOS/Captalo` finds `XCTestConfigurationFilePath` (plan decision 4).
- Tests first: an install fixture with a `.xctest` is refused and the installed fixture is unchanged; a shell-audit fixture with a `.xctest` fails; a Release fixture binary containing the marker fails; the clean fixtures still pass.

### 1C. Target, host mode, make target and policy (integration owner)

Files: `Captalo.xcodeproj/project.pbxproj`, `Captalo.xcodeproj/xcshareddata/xcschemes/Captalo.xcscheme`, `Captalo/App/CaptaloApplicationDelegate.swift`, `CaptaloTests/HostIsolationTests.swift` (new), `CaptaloTests/TestSupport.swift` (new), `Makefile`, `.rpi/policy.json`, `AGENTS.md`, `docs/release/release-playbook.md`.

Project file:

- A `PBXFileSystemSynchronizedRootGroup` for `CaptaloTests/`, a `com.apple.product-type.bundle.unit-test` target with a target dependency on `Captalo`, `TEST_HOST = $(BUILT_PRODUCTS_DIR)/Captalo.app/Contents/MacOS/Captalo`, `BUNDLE_LOADER = $(TEST_HOST)`, `GENERATE_INFOPLIST_FILE = YES`, `PRODUCT_BUNDLE_IDENTIFIER = com.thecreativetoken.captalo.tests`, Swift 6, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `MACOSX_DEPLOYMENT_TARGET = 26.0`, Debug and Release configurations.
- The test target sets no `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`, `CAPTALO_PRERELEASE`, `DEVELOPMENT_TEAM`, network or entitlement setting (`Scripts/set-version:75-96`, `Scripts/shell-audit`).
- `TargetAttributes` gets `TestTargetID` for the new target. IDs follow the file's existing `F1…` style without collisions.

Scheme: `TestAction` gets one `TestableReference` for `CaptaloTests` and `codeCoverageEnabled = "YES"` with a coverage target list of `Captalo` only. No environment variables (the host mode uses the XCTest marker, decision 4). `BuildActionEntries` stay as they are, so `xcodebuild build` does not build the test target.

App delegate (`Captalo/App/CaptaloApplicationDelegate.swift:9-51`):

```
@ applicationDidFinishLaunching / DidBecomeActive / ShouldHandleReopen / ShouldTerminate
ctx: ProcessInfo environment
pre: DEBUG build
do:
  1. compute isTestHost once (XCTestConfigurationFilePath present)
  2. record launchMode (.testHost | .debugCommand | .normal), readable by tests
  3. return before any startup when .testHost (no status item, shortcuts, voice, `shared`)
br: DidBecomeActive/ShouldHandleReopen -> no-op; ShouldTerminate -> .terminateNow
fx: none in test host
risk: guard placed after a startup line -> HostIsolationTests fails
```

Everything in the host-mode path is inside `#if DEBUG`. In Release the delegate is unchanged.

Tests (`CaptaloTests/HostIsolationTests.swift`), written first and seen failing before the delegate change:

- `startupDidNotRun`: `launchMode == .testHost`.
- `hostIsTheTestBuild`: `Bundle.main.bundlePath` is inside `.local/build/DerivedData-tests` and is not `/Applications/Captalo.app`.

`CaptaloTests/TestSupport.swift`: the disposable-defaults helper, copied from `Packages/CaptaloCore/Tests/CaptaloCoreTests/ReadingPreferencesTests.swift:6-32` with a comment naming that source and D29. Phase 2 uses it.

Makefile:

- `TEST_DERIVED := .local/build/DerivedData-tests`, `TEST_RESULTS := .local/build/test-results`.
- `xcb` takes the DerivedData path as a parameter, so `test-app` uses `TEST_DERIVED` and every other target keeps `DERIVED`.
- `test-app: xcbeautify-check prepare | $(LOGS)`: removes `$(TEST_RESULTS)/app-debug.xcresult`, runs `test` with `-configuration Debug -destination platform=macOS -only-testing:CaptaloTests -enableCodeCoverage YES -resultBundlePath $(TEST_RESULTS)/app-debug.xcresult -test-timeouts-enabled YES -default-test-execution-time-allowance 60 CODE_SIGNING_ALLOWED=NO`, then `Scripts/app-test-report $(TEST_RESULTS)/app-debug.xcresult --summary $(TEST_RESULTS)/app-debug-summary.json`. When `xcodebuild` fails, the recipe stops with that failure and the report does not run; the `xcodebuild` log in `.local/build/logs` is the first-failure evidence.
- `.PHONY` and `help` list `test-app`.

`.rpi/policy.json`: add `{"name": "app-test-debug", "argv": ["make", "test-app"]}` after `app-build-release`.

Docs: `AGENTS.md:48` names the new local-only check and the new count (13 of 19); the Verification section lists `make test-app`. `docs/release/release-playbook.md:7` says the app target has a Debug test target that runs locally. Hosted CI is not changed.

## Verification

Automated (sequential, final tree of the phase):

1. `make script-test`: includes the new 1A and 1B cases.
2. `make test-app`: passes with 2 or more tests, 0 failed, 0 skipped; the summary records `Captalo.app` coverage.
3. After step 2, `.local/build/DerivedData/Build/Products/*/Captalo.app/Contents/PlugIns` contains no `.xctest`, and `.local/build/DerivedData-tests/Build/Products/Debug/Captalo.app/Contents/PlugIns/CaptaloTests.xctest` exists.
4. `make build-unsigned` does not build `CaptaloTests` (no `CaptaloTests` in its log).
5. `Scripts/set-version --check <current project version>` exits 0.
6. `make verify`: 19 of 19 pass.
7. TDD evidence: `HostIsolationTests.startupDidNotRun` failed before the delegate change; the log is kept in `.local/build/logs`.

Manual: none in this phase. The running-instance check is after phase 2.

## Stuck states

All from the plan's table; this phase adds every one of them. Each has its proof in steps 1 to 3 above.

## Handoff (fill at the phase gate)

Base commit, worktree path, final commit, `make verify` receipt (`.rpi/local/verification.json`) and test counts; findings with dispositions; deviations; retained resources (`.local/build/DerivedData-tests` is a disposable build output and may stay).
