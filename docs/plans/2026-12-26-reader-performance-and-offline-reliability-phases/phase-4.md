# Phase 4. Speak difficult pages in the intended order

[Master plan](../2026-12-26-reader-performance-and-offline-reliability.md) · After [phase 3](phase-3.md) · [Approved scope](../2026-12-22-reader-known-issues.md#L25-L40) · A4, R7, ADV-6

**Outcome.** Keep a heading or footer separate from columns, read a sidebar as a unit and keep neighboring prose out of a table. Retain question and answer rows only where the evidence distinguishes them from a prose page. Correctness is the objective. The measured median cost of ordering was 0.096 ms.

## Freeze the examples before changing order

Own the generator in [make-ocr-fixtures.swift:1-15](../../../Scripts/make-ocr-fixtures.swift#L1-L15), new synthetic fixtures and expectations under `Fixtures/`, the existing [ocr-probe:9-14](../../../Scripts/ocr-probe#L9-L14) and [main.swift:12-19](../../../Packages/CaptaloOCR/Sources/CaptaloOCRProbe/main.swift#L12-L19), [main.swift:80-117](../../../Packages/CaptaloOCR/Sources/CaptaloOCRProbe/main.swift#L80-L117). First commit the twelve reference pages and their intended sequences locally. The ignored source of the original 1700 × 1100 drawings is `.local/reader-research-20261222/layout/Sources/layout/main.swift:19-59`. The observations are `.local/reader-research-20261222/layout/run1.txt:1-20`. Copy only the synthetic drawing definitions and independently specified expected order into the tracked test setup. Do not copy the prototype sorter or rely on ignored files at verification time.

The letters below stand for complete marker words in the drawing, from Alpha through Lima. The desired sequence follows the authored order, including multi-column pages. Keep the expected sequence independent of Vision output. Verify the source images and bounding boxes before evaluating a rule.

| Page | Intended | Observed on the reference run | Treatment |
| --- | --- | --- | --- |
| three-columns | ABCDEF | ABCDEF | Preserve |
| banded-columns | ABCDEFGHI | ABCDEFGHI | Preserve |
| short-mid-heading | ABCDEFGHI | ACDBEHFIG | Repair 1 |
| narrow-gutter | ABCDEF | ABCDEF | Preserve |
| sidebar | ABCDEFGH | EABFCDGH | Repair 2 |
| two-lists | ABCDEFGH | ABCDEFGH | Preserve |
| key-value | ABCDEFGH | ACEGBDFH | Report ambiguity |
| two-tables | ABCDEFGHIJKL | ABCDEFGHIJKL | Preserve |
| table-beside-prose | ABCDEFGHI | ACEBDFGHI | Repair 3 |
| invoice | ABCDEFGHIJ | ACEGIBDFHJ | Report ambiguity |
| faq-rows | ABCDEF | ACEBDF | Conditional repair 4 |
| header-footer | ABCDEFGH | BACFDGEH | Repair 1 |

The current five fixtures assert block kinds and a substring. Keep that mode and the cancellation probe unchanged. For the new pages add exact ordered marker comparison to the same executable. Match whole marker words across all blocks and prepared units, including duplicates. Reject a missing, repeated, reversed or extra marker. Include independent tests for each error. Compare the full text of the deterministic unit fixtures too. Correct order alone cannot prove complete OCR.

Render another version of each layout with a different font, size and spacing. Keep the same reading task and verify there is no clipping or overlap introduced by the generator. Inspect raw recognized items on both supported OS generations first. Distinguish OCR omissions from ordering failures. Keep both in the report. Never tune the expected sequence to what an OS happens to emit.

## Owned product changes and execution order

Limit product changes to [DocumentTranscript.swift:27-86](../../../Packages/CaptaloCore/Sources/CaptaloCore/OCR/DocumentTranscript.swift#L27-L86), [DocumentTranscript.swift:110-142](../../../Packages/CaptaloCore/Sources/CaptaloCore/OCR/DocumentTranscript.swift#L110-L142), [DocumentTranscript.swift:147-175](../../../Packages/CaptaloCore/Sources/CaptaloCore/OCR/DocumentTranscript.swift#L147-L175) and [DocumentTranscript.swift:197-228](../../../Packages/CaptaloCore/Sources/CaptaloCore/OCR/DocumentTranscript.swift#L197-L228). Work on one cause at a time. Stop if the measured inputs contradict the proposed cause.

```text
@ order(measured items) -> existing block types
do:
  1. Test the surrounding column spans without the suspected short divider.
     Separate a crossing heading or footer. Keep aligned top labels left to right.
  2. Keep a wide prose item in its own column when it sits beside an independent sidebar.
  3. Admit only consistently aligned cells to the sentence grid. Leave adjacent prose outside it.
  4. For a reported table, keep paired questions and answers in rows only with a
     repeatable distinction from prose columns. Preserve the existing prose rule otherwise.
  5. Emit each retained block once. Keep current merged-cell and duplicate handling.
fail: if step 4 breaks the macOS 26 prose repair, remove step 4 and report the remaining failure
```

Write a failing unit test from measured positions before each step. Reverse input order and perturb spacing. Pair short dividers with a narrow gutter, wide prose with a genuine page-wide title, the neighboring column with a real extra table column, and paired questions with aligned paragraphs. Do not classify by marker, literal question text, fixture name or OS version. Retain the existing negative, merged-cell, duplicate, list and column cases. [DocumentTranscriptTests.swift:10-68](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/DocumentTranscriptTests.swift#L10-L68), [DocumentTranscriptTests.swift:91-157](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/DocumentTranscriptTests.swift#L91-L157), [DocumentTranscriptTests.swift:191-276](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/DocumentTranscriptTests.swift#L191-L276), [DocumentTranscriptTests.swift:315-380](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/DocumentTranscriptTests.swift#L315-L380), [DocumentTranscriptTests.swift:393-492](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/DocumentTranscriptTests.swift#L393-L492)

## Automated acceptance

```sh
make test
make ocr-probe
make test-app
make script-test
```

Run each step against the frozen items and both image sets before proceeding.

- Keep the CLI independent of the app. It uses [VisionRecognizer.swift:11-35](../../../Packages/CaptaloOCR/Sources/CaptaloOCR/VisionRecognizer.swift#L11-L35) and the core package. Collect every layout result before returning a failing status. Keep setup errors fatal and preserve each failed case when aggregating. Check cancellation still releases the slot within the existing probe bound. Compare recognition and ordering times separately on the same twelve inputs. [Package.swift:13-17](../../../Packages/CaptaloOCR/Package.swift#L13-L17), [Package.swift:16-19](../../../Packages/CaptaloCore/Package.swift#L16-L19)
- In the existing hosted suite [CaptaloAppStateTests.swift:9-22](../../../CaptaloTests/CaptaloAppStateTests.swift#L9-L22), add a test that feeds fixed measured items for each repair through [RegionReader.swift:115-125](../../../Packages/CaptaloCore/Sources/CaptaloCore/OCR/RegionReader.swift#L115-L125), [RequestCoordinator.swift:130-153](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L130-L153), [TextPreparer.swift:139-203](../../../Packages/CaptaloCore/Sources/CaptaloCore/Text/TextPreparer.swift#L139-L203) and [SpeechService.swift:49-62](../../../Captalo/Services/Speech/SpeechService.swift#L49-L62). Use the phase 1 isolated service with a silent sink. Let the test supply the existing synthesizer interface at session construction to record the exact input strings in memory. Assert them against independently authored units. The sink sees only audio. Keep the same production session path and no new library dependency. [Synthesis.swift:26-27](../../../Packages/CaptaloCore/Sources/CaptaloCore/Reading/Synthesis.swift#L26-L27), [ReadingSession.swift:11-16](../../../Packages/CaptaloCore/Sources/CaptaloCore/Reading/ReadingSession.swift#L11-L16)

Require all five original probes, every previously passing case on each OS, and the four pages for repairs 1–3. Gate the fifth target if repair 4 survives the prose comparison. Report the two ambiguous layouts and any withdrawn FAQ result by name with actual versus intended order. Allow only the specific measured order differences recorded on that OS before the repair. A new permutation requires review. A known order difference cannot excuse lost or duplicated content, a crash or a new regression. Keep the absolute correct count visible. 10/12 is conditional. Do not change the two-lists rule to force 12/12. Run the full master gate.

## Native acceptance and stop

On physical macOS 26 and 27 draw the affected pages from the same local images. Compare a whole page and one smaller section, including the offline case. A person checks the spoken boundaries and missing or repeated words. Vision can produce different table structures on the two systems. A successful CLI run on one Mac cannot settle that risk. Stop for any loss of a prior pass, a broken prose page or a mismatch between the prepared and audible sequence. Keep the existing advice to select one section for ambiguous cases. Accept before [phase 5](phase-5.md).
