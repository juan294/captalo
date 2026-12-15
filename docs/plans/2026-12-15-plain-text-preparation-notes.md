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
