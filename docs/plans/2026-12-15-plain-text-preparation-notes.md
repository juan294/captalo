# Plain text preparation handoff

The owner approved all of [2026-12-15-plain-text-preparation.md](2026-12-15-plain-text-preparation.md) for local implementation, integration into develop and removal of the temporary branch. Work started at `335569c4005126b7b5531bb6684f25819d87d7d5` on `perf/plain-text-20261215` in the primary checkout. The optional `.rpi/project/rpi-implement.md` was absent. No override applied.

## Deviations

- R1. The plan expected existing coordinator tests to cover recovery from idle and active failures. Review found that the failed capture and empty OCR cases at `Packages/CaptaloCore/Tests/CaptaloCoreTests/RequestCoordinatorTests.swift:66-83` begin with playback. Extend ownership to that test file for the missing states and subsequent successful promotion. Keep coordinator production code unchanged.
- The prototype used Swift 6.4.2 from Command Line Tools. The project Makefile selects Swift 6.4 via Xcode-beta. The initial paired comparison uses the project toolchain for both arms. Use the original Command Line Tools for an additional isolated comparison.
- The isolated numbered-list mutation emitted two units, `1.` and `Item`. The evidence script expected one combined string in the log and stopped after restoring the source. I checked the actual failing assertion, confirmed identical restored bytes and reran the same filtered test successfully.

## Phase 1

- [x] Apply the restricted selection predicate in `Packages/CaptaloCore/Sources/CaptaloCore/Text/TextPreparer.swift:144-186`. Preserve the original input, independent iterators, both general normalization passes and OCR rules. No shared mutable state or new runtime dependency.
- [x] Compare public streams with the original composition, byte for byte, and verify eligibility, limits and silence in `Packages/CaptaloCore/Tests/CaptaloCoreTests/TextPreparerTests.swift:137-285`. The pre-change paired ratio was 0.965× on the long fixture. The 10× assertion failed as intended.
- [x] Verify on-demand segmentation in `Packages/CaptaloCore/Tests/CaptaloCoreTests/UnitChunkerTests.swift:117-160` and replay after stop and failure in `Packages/CaptaloCore/Tests/CaptaloCoreTests/ReadingSessionTests.swift:443-468`.
- [x] Resolve R1 in `Packages/CaptaloCore/Tests/CaptaloCoreTests/RequestCoordinatorTests.swift:85-105`. The new test exercises four outcomes both idle and active, then starts a valid read. All 12 focused tests passed.
- [x] Independent read-only review by Herschel found R1. Ampere approved the revised package diff with SHA-256 `64bb064769942d807bd6b27ce2f29502174254c0690fb8ccf0673431dd7dc12a` against the stated base. Each reviewed the actual diff, plan, preservation, error behavior and tests, without writing or starting services. The parent owns verification and integration.
- [x] Parent simplify review covered the base through all pending edits. Reuse the existing paragraph tokenizer, chunker, session and coordinator helpers. Keep the duplicate reference composition confined to tests for independence. The single byte predicate and direct boundary tests keep eligibility explicit. The scan exits at the first rejection, avoids trimming allocation without a suffix and preserves lazy iteration. No additional code changes or invalidated checks resulted.

## Local evidence

The integration owner retains ignored `.local/plain-text-20261215/` for review. See `red.log`, `initial-green.log`, `recovery-mutation.log`, `mutation.sh`, `wrong.log`, `restored.log` and `consumers.txt`. The restored test copy is disposable after verification. No recorded speech, user text, new service, model download or permission change is needed. The canonical worktree is `/Users/juan/code/captalo`. Keep its shared build caches. A faster preparation result establishes no new native speech latency or voice quality claim.

## Verification and integration gate

- [x] Tested clean code commit `36a27c901045df54b5ad2f97d1d09d8a5f0bb29f` on an Apple M5 Ultra running macOS 27.2.1. The files below are relative to `.local/plain-text-20261215/36a27c901045df54b5ad2f97d1d09d8a5f0bb29f/`. See `identity.txt` for fixture digests and compiler builds.
- [x] Debug and Release each passed 314 Core tests and 23 speech tests. All 19 checks in `make verify` passed, with unchanged source and environment in `verification.json`. Both unsigned app builds passed. The app suite passed 17 tests with 11.4% app line coverage. The offline probe observed no network attempt. The 51-unit long fixture passed structural checks with the first buffer scheduled after 1,330 ms. That observation does not measure speaker output.
- [x] The standalone Command Line Tools rejected the unchanged manifest at `Packages/CaptaloCore/Package.swift:6,13,19` before testing. Preserve `paired.log` and its nonzero exit in `status.txt`. Run the plan's filtered Swift command with `DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer` for the same Swift 6.4.2 build as the prototype, or use `/Applications/Xcode-beta.app/Contents/Developer` for the project default. Both full Xcode runs passed all 14 timing comparisons sequentially. No manifest or machine setting changed.
- [x] Dispatch validation passed after mapping the reviewer's R1 to the required structured ID QA-M1 in `dispatch.json`. The timing, test, mutation and independent review evidence were also inspected directly.

| Median paired speedup | Swift 6.4.2 (`Xcode_27.2.log`) | Swift 6.4 (`Xcode-beta.log`) |
| --- | ---: | ---: |
| 20,002 bytes, first unit | 13.50× | 12.61× |
| Same, speakability then first unit | 13.32× | 12.07× |
| Same, all units | 10.94× | 10.20× |
| 675,000 bytes, first unit | 73.91× | 67.95× |
| 135 bytes, first unit | 1.24× | 1.24× |

The mixed-markup, capture, Unicode, late rejection and list cases met the regression limits on both toolchains. Swift 6.4.2 Unicode first-unit medians increased from 88.30 to 90.56 ms. The two large gains apply only to eligible paragraphs. P1, P2 and P3 from the plan remain resolved.

The final handoff commit changes documentation only. Require a fresh complete verification receipt for that revision before fast-forwarding develop. Preserve the final receipt under the tested commit's directory in `.local/plain-text-20261215/`. Confirm identical Git objects on both refs before deleting the task branch. No release or remote publication is authorized.

## Approved tooling follow-up

The documentation commit `87e03da53029d93e5d8f913eafb0ff8eda93a005` passed 18 of 19 checks. Only the installation check failed. The shared cc-rpi checkout advanced during verification from 3.0.0 to an untagged 3.0.1 at `e0d2fe86e491e128d0141a611a86f627f00dd754`. The owner approved a separate project-local tooling update and a fresh verification before merging. Keep the failed receipt and logs in the corresponding commit directory under `.local/plain-text-20261215/`. The update covers the two triage skill installations, comment changes in the policy and pre-push scripts, distribution metadata and managed baselines. It leaves hosted settings and the application unchanged.

Peirce approved update plan `ea541df471744f25b737760358e2bc30`. Both installed helpers matched the reviewed source. All 34 triage tests passed against the installed helper and the installation check reported healthy with zero pending operations. The managed payloads remain unmodified. Reuse, quality and efficiency review found no project-specific change to make.

Shared-source observation QA-L1 (S4) remains outside this local update. The helper at `.agents/skills/rpi-triage/scripts/rpi-triage-state.py:200-213` and its Claude copy treat a four-space-indented closing fence like a three-space one. A synthetic probe confirmed that a scanning gap inside the example can count as visible. The checkpoint still cannot advance on an incomplete scan. Review visible gap lines in rendered reports until this is addressed in cc-rpi. No shared source change or release exception was authorized.
