# Application test target implementation

Juan authorized both phases, local integration into `develop` and removal of the task worktree on December 11. The checkout at `/Users/juan/code/captalo-app-test-target` uses branch `task/app-test-target`. The starting app revision was `0f73655`. The accepted plan and its phase specifications were untracked in the main checkout and were preserved in `1435941` before implementation. The optional `.rpi/project/rpi-implement.md` overlay was absent. No declared override applied.

## Deviations

- Phase 1 installation preflight found that the installed RPI manifest referenced an earlier source revision. The installer proposed one manifest update. Inspection found that every changed value was a source revision, with identical component hashes. The local installer applied that reconciliation and its installation check reported healthy.
- Phase 1 used a compilation failure for the first isolation test. The test identified the missing launch-mode observation at `CaptaloTests/HostIsolationTests.swift:8`. This kept the unguarded host from starting beside the installed app.

- Native verification found that Xcode 27.0 crashes when its metadata reader receives a relative result path. The same bundle succeeds with an absolute path. The reader resolves its input before invoking Xcode.

- The shared scheme also enabled coverage during ordinary Debug builds. The first full run produced a raw LLVM profile from the fixture renderer in the repository root. The Makefile now passes an explicit coverage choice to Xcode for every build. Xcode rejects its test-action coverage flag on a build action. Ordinary builds use the `ENABLE_CODE_COVERAGE=NO` build setting and app tests use the test-action flag. The original profile and gate receipt are retained with phase 1 evidence.

## Phase 1 implementation

The app test target, host guards, coverage report, installation safeguards and local verification selection are implemented. The independent review found two issues. Re-reading an older result could label it with the current checkout's revision. The make target now records its frozen commit in the result bundle, and the reader and fixtures enforce it. The release procedure also preserves the existing beta evidence exception. The reviewer approved both repairs. Reuse, quality and efficiency review retained one Xcode recipe and the existing pre-staging and binary-audit paths. It found no additional code changes.

## Local resources

This task owns its worktree build products, copied model and vendor inputs, temporary preferences domains, and package builds. The installed app was already running. Phase evidence goes to the integration checkout under `.local/app-test-target/` before removal of the task worktree. The integration checkout retains its own reusable build products.

## Phase 1 acceptance

All 19 checks passed on clean commit `16e4feb9083634032e54c95d8452dfbc5c8a537a`, candidate digest `f426ef0d12c647e00d021212d69321f42443999d61d1d7300f12054589ae708b`, macOS 27.2.1, Xcode 27.0 beta. The two hosted tests passed with 0.5% line coverage. All 243 script tests passed. The version check reported 1.0.0-beta.3 (build 3). The Debug and Release products contained neither a test bundle nor an LLVM coverage map. The test build contained both, and panel rendering produced no stray raw profile. The final receipt, app summary, result bundle, isolation check and earlier failure receipts are in `.local/app-test-target/phase-1/` in the integration checkout.

## Phase 2 isolation adjustment

The plan expected that reading a shortcut would leave the app preferences untouched. The pinned library's name initializer writes an initial binding when its preference is absent. Before constructing app state, the tests supply disabled shortcuts in the process-local registration defaults. This prevents first-use initialization from storing bindings on a fresh machine. Reading settings still use a unique disposable suite.

## Phase 2 implementation

Commit `8530be9e0c444c166e7a3ddfe92e1550e2cd1600` contains the production seams and the complete test suite. On that revision, 17 of 17 tests passed with 11.4% app line coverage, zero skips and zero expected failures. The tests cover six overlay cases, eight app-state cases, the four Accessibility error paths in one test and the two host-isolation checks. Both new seams failed to compile in their respective tests before implementation. The full Xcode logs are retained with the phase evidence.

Independent review approved the implementation, including the shortcut library's first-use behavior and the serialized panel tests. The simplify pass checked reuse, quality and efficiency. The tests use one fixture per state, one bounded panel-wait helper and one fake event tap. No further source change was needed.

On this Mac, the installed app was already running with its three shortcuts configured. After the 17-test run, it kept the same process, its one status item and its preferences digest. The installed read shortcut captured all 36 characters of a synthetic TextEdit selection; the app reported one unit scheduled and one played to completion. The first UI probe reached TextEdit before a document had focus and sent no keys. The retry verified the synthetic document first. This was an instrumented live check, without an owner listening verdict. At 61 seconds, the test preferences inventory matched its baseline of 159 files, with zero new files. Existing user files were preserved.

## Phase 2 acceptance and integration

All 19 checks passed on clean commit `34464b2a9e660cf3802bc8a18eae8b8bf3c5ca85`, candidate digest `b53c5365a1985e59873b3c0f2bd20e1f8ef6c23c6896f00372214dcfe003ee12`, with the same candidate and environment at completion. The native app run passed all 17 tests with 11.4% line coverage. The complete script suite passed 243 tests. Review of the records narrowed the candidate evidence requirement to production releases, preserving the beta exemption.

The task owns both worktree DerivedData directories, its copied dependencies and its Swift package build products. The integration checkout retains the phase receipts, logs, result bundles and live-check evidence under `.local/app-test-target/`. Its own full-gate receipt is `.rpi/local/verification.json`. The outstanding production requirements include the Wave B charter, candidate-bound runtime checks, listening checks and the disposition of issue #8.
