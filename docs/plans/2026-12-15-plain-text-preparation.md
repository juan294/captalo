# Faster preparation of plain text for speech

15 December 2026. Approved for local implementation and integration. One local implementation phase.

Reduce the time between receiving a long, simple selection and producing its first synthesis unit. Keep every unit and every stop decision identical. The target is a 10× reduction in first-unit preparation time on the existing long fixture. This measures elapsed preparation time before synthesis. It makes no promise about the time to hear speech.

## Evidence and scope

On local develop at `335569c4005126b7b5531bb6684f25819d87d7d5`, an isolated Swift 6.4.2 optimized prototype skipped block parsing and cleanup for a restricted paragraph. The table gives median milliseconds per operation and the median of paired current/prototype ratios. The two medians need not yield the paired ratio.

| Input and operation | Current ms | Prototype ms | Paired speedup |
| --- | ---: | ---: | ---: |
| 20,002-byte long fixture, first unit | 2.901 | 0.290 | 10.07× |
| Same input, two first-unit calls | 5.732 | 0.580 | 9.70× |
| Same input, drain all units | 3.268 | 0.365 | 8.71× |
| 135-byte prose, first unit | 0.163 | 0.131 | 1.25× |
| 940-byte mixed markup, first unit | 0.146 | 0.157 | 1.00× |

Evidence is local in `.local/runtime-335569c/final.txt:19-27`. A separate unpaired 675,000-byte observation took 80.89 and 3.04 ms respectively (line 18). The December 11 long-fixture speech probe recorded 1,046 ms to the first scheduled audio buffer in `.local/completeness/20261211T113924Z.json:44-49`. That probe starts timing after computing expected units and before a new reading (`Packages/CaptaloSpeech/Sources/CaptaloSpeechProbe/SynthesisProbe.swift:150-159,232`). Saving about 2.6 ms on one pass matters little at that scale. The best case for this change is a large paragraph.

Keep the speakability check and playback independent. A negative speakability result can stop active speech without creating a replacement session. Reusing the iterator would couple capture lifetime, cancellation and playback for little additional benefit on eligible input. Do not retain captured text across requests. Exclude changes to identity, selection methods, OCR, voice loading, Kokoro, audio, permissions, model assets, Explain, CI, signing and distribution. No new service, fallback engine, public interface or configuration. If cold speech startup becomes the priority, measure it separately before changing engine initialization.

## Phase 1

**Outcome.** Eligible text reaches the existing sentence tokenizer without running block detection or cleanup. All other inputs keep their current behavior. A linear scan still depends on input size. The existing accepted limitation for large single paragraphs remains (`docs/plans/2026-11-15-captalo-core-reader-notes.md:188-191`).

**Dependencies and ownership.** After approval, use one local implementation worktree or temporary branch from verified develop. One owner changes `Packages/CaptaloCore/Sources/CaptaloCore/Text/TextPreparer.swift:139-157` and the tests under `Packages/CaptaloCore/Tests/CaptaloCoreTests/` in `TextPreparerTests.swift:5-12`, `UnitChunkerTests.swift:111-160` and `ReadingSessionTests.swift:9-65`. Keep measurement code in the existing Core test target. No parallel file assignments. Use the existing tracked fixtures unchanged.

### Design

Make the decision in the internal unit iterator, shared by the public entry and the laziness tests. Move the existing sequence type erasure from blocks to paragraphs if needed to return one concrete iterator over `AnySequence<Paragraph>`. Preserve lazy iteration for the general sequence. Do not collect blocks or sentences. The existing paragraph constructor and tokenizer are in `Packages/CaptaloCore/Sources/CaptaloCore/Text/TextPreparer.swift:35-54,87-115`. The chunker owns all limits, IDs and pause flags (`Packages/CaptaloCore/Sources/CaptaloCore/Text/UnitChunker.swift:2-10,21-77`).

Admit only text beginning with an ASCII letter. After that, allow ASCII letters, digits, isolated ASCII spaces and the punctuation bytes in the decimal set `{33, 34, 39, 40, 41, 44, 46, 59, 63}`. Permit one final LF and one final space before it or at end of input. The first letter excludes numbered lists and line markers. The byte set excludes markup, URL schemes, controls, separators and normalization triggers. No interior newline or repeated space can survive the check. This makes the cleaned paragraph equal to the original minus the permitted suffix. Keep the predicate beside preparation. A future cleanup rule affecting admitted bytes must narrow the predicate or establish equivalence before it ships.

```text
@ unitIterator(content) -> fresh synthesis unit iterator
ctx: state belongs to this invocation only
do:
  1. For a document, lazily prepare the supplied blocks with OCR rules and go to 5.
  2. For text, check the first byte and inspect UTF-8 excluding at most one final LF.
     Remember whether the previous byte was a space. On an empty input, invalid byte, invalid first letter or repeated space, go to 4.
  3. If eligible, remove only the allowed suffix from the paragraph value.
     Supply one Paragraph(text:) to step 5. Leave the captured string intact.
  4. Otherwise, split the original text into selection blocks and lazily prepare them as today.
  5. Return the existing UnitChunker iterator over the resulting paragraphs.
fx: hasSpeakableText takes one unit and discards its iterator. Playback starts at unit zero.
fail: no units means nothing speakable. No retry or second engine.
retry: a new request starts at step 1 with its own input and no prior state.
```

Preserve both normalization passes on general selections. Removing one changes output for NBSP or CR next to a zero-width scalar (`Packages/CaptaloCore/Sources/CaptaloCore/Text/TextPreparer.swift:131-134,175-205` and `Packages/CaptaloCore/Tests/CaptaloCoreTests/TextPreparerTests.swift:26-36`). Keep the original text for the digest (`Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestTypes.swift:141-146`).

### Consumer sweep

Run from the root and repeat after implementation. Paths in the table are relative to the indicated source or test directories.

```sh
git grep -nE 'TextPreparer|unitIterator|hasSpeakableText|selectionCapture|play\(text:|makeSession\(' -- '*.swift'
git grep -nE 'synthesize|speech-long-unpunctuated|speech-completeness|completeness-test|offline-test' -- Scripts Makefile .rpi/policy.json
```

| Reader or producer at the baseline | Phase 1 evidence |
| --- | --- |
| Under `Captalo/App/`, `CaptaloAppStatePlayback.swift:33-45` and `CaptaloAppState.swift:82-93` check a selection. The debug capture probe bypasses the check. | Exercise the real speakability API on plain, cleanup-only and structured selections. The silent debug probe cannot prove this behavior. |
| Under `Packages/CaptaloCore/Sources/CaptaloCore/`, `Request/RequestCoordinator.swift:132-151,163-169,202-215` promotes, stops or ignores inputs. `Captalo/App/CaptaloAppStateVoice.swift:55` supplies sample text. `OCR/RegionReader.swift:123` checks document blocks. | Keep selection identity based on raw bytes. Cover sample replacement, empty selection, stale input and empty OCR with `RequestCoordinatorTests.swift:36-95,127-151,198-215,264-278` and `RegionReaderTests.swift:197-200,390-396` under the Core test directory. Include the sample sentence with a synthetic voice name in the unit comparisons. |
| `Captalo/App/CaptaloAppState.swift:49-60` selects the session factory. `Captalo/Services/Speech/SpeechService.swift:58` supplies units to `Packages/CaptaloCore/Sources/CaptaloCore/Reading/ReadingSession.swift:173-201`. | Run an actual ReadingSession with the production units closure and existing test audio boundaries. Assert exact synthesis calls after a speakability check and after a stop and fresh start. |
| Core tests in `UnitChunkerTests.swift:118-159` use both iterator entries. `TextPreparerTests.swift:7-8,132`, `DocumentTranscriptTests.swift:69` and `Packages/CaptaloSpeech/Tests/CaptaloSpeechTests/KokoroContractTests.swift:59` call lower-level preparation. | Keep counter coverage through the changed entry. Lower-level tests remain controls for unchanged rules and cannot establish that the optimization runs. |
| Under `Packages/CaptaloSpeech/`, `Sources/CaptaloSpeechProbe/SynthesisProbe.swift:150,159` and `Tests/CaptaloSpeechTests/ProbeSinkTests.swift:40,45,69` build reference counts or playback streams. `Scripts/completeness-test:141,156-159` and `Scripts/offline-test:140-147,166` drive the probe. | Run the existing speech, stop, replay, failure and offline checks. The probe derives expectations from production, so require a separate reference below. The script harness at `Scripts/tests/test_scripts.py:448,563` tests the checker itself. Keep that coverage. No persisted data or fixture writers change. |

### Implementation and automated acceptance

1. **Establish red before editing production.** Add a test-only reference that reproduces the baseline composition at `Packages/CaptaloCore/Sources/CaptaloCore/Text/TextPreparer.swift:144-151` using the original AnySequence of blocks, prepare and UnitChunker directly. Match the public AnyIterator wrapper in both arms. Freeze the lower-level functions for this phase. Never call units or unitIterator from that reference. On unchanged code confirm both streams agree and demonstrate the long-fixture timing target fails. Save the failing local timing assertion and output. Confirm the two baseline arms have comparable costs before relying on the reference. The old local prototype script links whatever sources are checked out and cannot serve as the baseline after edits.
2. **Pin independent answers.** Through the public API, `"Hello world. \n"` must yield exactly one unit with text `Hello world.`, all IDs zero and both end flags true. `"1. Item"` must yield only `Item`. A blanket shortcut failed this example in `.local/runtime-335569c/control.txt:1`. A cleanup-only selection must yield false and zero units. Follow it immediately with valid text and require unit zero. Test the eligibility boundary directly, including a rejected final byte after a long valid prefix. After implementation, use a disposable wrong edit admitting numbered lists, retain the failed assertion and restore the correct predicate. Run the same case again.
3. **Implement the bounded optimization.** Run the comparisons before further changes. Compare each unit in order through simultaneous exhaustion, including UTF-8 bytes, all three IDs and both flags. Swift string equality alone accepts canonically equivalent spellings. Check speakability against reference nonemptiness. Recreate the 16 examples and 128 ASCII values in five positions from `.local/runtime-335569c/trial/main.swift:15-22` in tracked tests. Add CRLF, repeated LF, tabs, leading and repeated spaces, NBSP, combining marks, emoji, ANSI, Markdown links, URLs, lists, tables, code fences, noise, OCR hyphen joining and OCR table rows. Include 159/160/161 and 399/400/401 characters with a preceding short sentence for the later limit. Check all three tracked text fixtures and the 675,000-byte case. Use the existing 20,000-sentence and huge unbroken-sentence tests. After one unit at most two sentences have been segmented and after four at most five. Dropping the iterator must do no further work.
4. **Measure in isolation.** Add a Release measurement test named `PlainTextPreparationBenchmark` to the existing Core tests. Use the actual general reference and candidate APIs in one optimized process. First confirm complete equality outside timing. Load fixtures relative to the test source and keep input creation and I/O outside the clock. On the same Mac, use monotonic elapsed milliseconds, one warm-up pair and 31 measured pairs alternating order, five operations per arm per pair. Consume results. For the long fixture, short prose and mixed markup, measure first unit, speakability plus fresh first unit, and full drain separately. In the two-call measurement use the real public speakability check on the candidate and a fresh reference iterator on the baseline. For the other scale and rejection controls, time the first unit only. Record each arm's median, median paired baseline/candidate ratio, candidate SHA, clean status, toolchain, hardware and fixture hashes. Keep only aggregate synthetic evidence locally. Run the measurement alone for acceptance. Use the test-only environment variable `CAPTALO_PREPARATION_BENCHMARK=1` for repeated timing and budget assertions on an isolated Release run. Without it, run the deterministic comparisons once. Avoid adding repeated timing work to regular builds.
5. **Apply the proposed budgets.** Require at least 10× median paired first-unit speedup on `Fixtures/speech-long-unpunctuated.txt` including its final LF and on 15,000 repetitions of `"This is a simple sentence about the weather. "`. Require improvement in the other two modes on the long fixture. For three repetitions of the same sentence, `Fixtures/speech-completeness.txt`, `Fixtures/capture-matrix.txt`, 15,000 repetitions of `"El día comenzó con una lluvia fría. "`, the 675,000-byte input with a final tab appended, and 15,000 repetitions of `"- This is a simple sentence about the weather. \n"`, require candidate median first-unit time no higher than baseline plus the larger of 10% or 0.05 ms. These are local acceptance criteria proposed here. Keep deterministic equivalence checks in normal tests and timing thresholds out of shared CI. Report misses without rounding them into passes.
6. **Review and verify.** Obtain independent review of the byte set, laziness, reference independence and error behavior. Repair findings, simplify, then run all checks sequentially on the final candidate. Preserve initial failures. Repeat invalidated checks after repairs. Existing Core Debug and Release checks already cover this test target (`.rpi/policy.json:48-61`). The isolated comparison is a phase experiment using the same test. If a separate permanent check is introduced, register it in the local policy in the same commit. Do not change hosted routing.

```sh
make test-core-debug
CAPTALO_PREPARATION_BENCHMARK=1 swift test --package-path Packages/CaptaloCore -c release --filter PlainTextPreparationBenchmark
make test-core-release
make verify
```

Expect passing Core tests, a nonzero benchmark test count with all comparison rows and the local budgets met, then all 19 policy checks green. Use a clean committed local candidate for final verification, including app tests, unsigned builds and speech probes (`Makefile:76-100,149-150`). Record the exact tested revision and evidence paths. Integrate reviewed work locally into develop under project rules and reverify changed inputs. No manual capture or listening is required for this preparation-time claim. Real shortcut-to-audio latency or perceived voice quality would require separate native evidence.

## Stuck states and recovery

| Condition and impact | Recovery and proof |
| --- | --- |
| Unrecognized input or an invalid last byte | The reader uses the full original selection with ordinary cleanup. Compare the entire stream, then read an eligible selection and verify a fresh start. |
| Empty or stripped selection, empty OCR or failed capture | An empty selection stops active speech. Empty OCR and failed capture leave it alone. Verify both active and idle outcomes, then a valid read. |
| Stop, supersession or synthesis failure | Keep the current coordinator and session behavior. Exercise late results, no stale playback, a failing synthesizer and successful subsequent reading. No iterator or text survives in a cache. |
| Missing fixtures, wrong compiler, skipped benchmark, noisy run or missed budget | The implementer records the failure and blocks acceptance. Restore tracked inputs or the project toolchain, isolate the workload and repeat the complete paired run. Preserve all results. A persistent miss goes to the owner with measured tradeoffs. |
| Output mismatch, eager tokenization or failed policy check | Stop integration. Minimize to a synthetic case, narrow eligibility or repair the regression and rerun the failing and dependent checks. If unresolved, retain the local branch and report the exact failing command and evidence. |

## Review and handoff

Planning only in `/Users/juan/code/captalo`. Base and current code are the develop SHA above, two local commits ahead of the observed origin/develop. The optional `.rpi/project/rpi-plan.md` was absent. No override applied. Local Graphify supplied leads, confirmed by tracked source searches. The prior prototype covered 656 examples and the fixture comparisons. No implementation, new product tests or native validation took place during planning. The local benchmark owner retains `.local/runtime-335569c/ownership.txt` and associated evidence for implementation review. No service or app was started.

Plan review resolved P1 by keeping the independent reference separate from the changed entry. P2 keeps the internal iterator under the existing laziness tests. P3 separates first-unit gains from the two-pass and audio measurements. No architectural exception requested. On resume, check the branch, status, plan edits, inputs and toolchain against this record. The owner subsequently approved this phase, local integration and branch cleanup. See [the implementation handoff](2026-12-15-plain-text-preparation-notes.md). No push, pull request, install or release is authorized.
