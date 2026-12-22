# Reader known issues before 1.0.2

Research date 2026-12-22. Baseline: `develop` at `c18732d`, Mac Studio M5 Ultra (96 GB), macOS 27.2.1. The question: what causes the known issues in beta 2, and which ones affect the 1.0.2 decision? Observations marked "measured" were made in this session with synthetic text. The harness, inputs and raw output are in ignored `.local/reader-research-20261222/`.

## Reading order (A9)

Measured: twelve synthetic pages went through the production recognizer and `DocumentTranscript`. Each block starts with a marker word, so order is scored automatically. Three runs gave identical results. **Five of twelve were read in the intended order.**

| Page | Result | Cause |
| --- | --- | --- |
| Three columns, wide heading between columns, narrow gutter, two short lists, two sentence tables | Correct | |
| Short centred heading between two-column sections | Wrong | The heading overlaps both columns, so `columns` merges them into one group (`Packages/CaptaloCore/Sources/CaptaloCore/OCR/DocumentTranscript.swift:129`) |
| Page header, two columns, centred footer | Wrong | Same: the footer joins the columns |
| Sidebar beside wide main text | Wrong | Text at least 60% of the image width is treated as a page divider and cuts the sidebar (`DocumentTranscript.swift:29`, `:110`) |
| Sentence table beside a prose column | Wrong | A prose paragraph at the same height as a table row is taken as an extra cell, so the rows no longer match (`DocumentTranscript.swift:197`; inferred from the code) |
| Question and answer rows without a header | Wrong | Vision reported the correct 3 by 2 table. The rule for prose pages then reads it by column (`DocumentTranscript.swift:219`) |
| Short label and value rows | Wrong | A grid needs a sentence in each row after the first (`DocumentTranscript.swift:147`) |
| Invoice with address blocks and short rows | Wrong | Same |

**Some layouts cannot be decided from position.** The two short lists and the label and value rows have the same geometry: two columns of four short lines. One is read down and the other across. A rule that fixes one breaks the other, unless it uses the words, the styling or a choice by the user.

**Replacing the ordering code is not supported.** A prototype split the page at clear gutters first, then at the largest horizontal gap. It fixed the sidebar, but scored four of twelve and failed the committed `ocr-terms` fixture. It has no grid rule and did not remove Vision's repeated cells, so this rejects that prototype and not every split-based design.

These pages are rendered images with one font. They do not measure how often real pages fail.

## Memory (A10)

Measured: separate processes ran the production recognizer and the production speech engine in a loop, faster than real time.

| Process | Work | Peak footprint | Footprint at the end | After 5 s idle |
| --- | --- | ---: | ---: | ---: |
| Recognition, 1488 px wide | 168 images | 420 MB | 395 MB | 177 MB |
| Recognition, 2976 px wide | 151 images | 469 MB | 411 MB | 189 MB |
| Speech, 75 s | 194 units | 1,826 MB | 1,592 MB | 1,591 MB |
| Speech, 420 s | 1,455 units | 1,674 MB | 1,070 MB | 1,070 MB |

- **Speech causes the peak.** Screen recognition alone stayed under 0.5 GB and returned to under 0.2 GB when idle.
- **It levels off.** In the 420-second run the peak was set within the first 200 units and was not exceeded in the next 1,250. The footprint then fell from a range of 1.0 to 1.3 GB to a range of 0.8 to 1.1 GB. The number of live allocations grew by about 2% over the same stretch. This is not a leak that matters at this scale.
- **Most of it is freed memory that macOS has not taken back.** In a 116-unit run, 716 MB of 1,575 MB was in empty allocator regions. Live heap moved between about 370 and 710 MB with no upward trend.
- **It is not returned when idle in this test.** Five seconds idle plus an allocator pressure request left the footprint unchanged. Stopping the engine released 502 to 1,419 MB. Starting it again took 0.7 to 0.9 seconds, before the first speech.
- The installed app (build 6, running since 19 December) held 486 MB, with a 1.4 GB lifetime peak.

Not measured: a Mac with 8 or 16 GB, and playback at normal speed in the installed app.

Separate observation: the pinned FluidAudio source warns that the speech route used on OS 27 has crashed once in a long session on iOS 27.0, after about 54 minutes (its issue 889, cited in `KokoroAneModelStore.swift`). The 420-second loop did not crash, and this Mac has no Cáptalo crash report.

## Cold first recognition (issue 9)

Measured: the first recognition in the new harness took 60 and 72 seconds, with two recognition and two speech processes starting together. Later processes took 0.4 seconds. The earlier study measured 27.3 seconds. The cause is not established; a one-time model preparation by macOS is likely (inferred). A first-time user could meet this delay, so the clean-install test must time it.

## Read with nothing selected (row 10)

- **Preview:** the retained November probe shows that the app answered Copy in 21 and 37 ms with no text, which Cáptalo records as `noText` (`.local/native-six-run/capture-results.jsonl`). A failed capture leaves the current reading playing (`Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift:150`).
- **Rex:** Rex can report an empty selection for highlighted text, so Cáptalo sends Copy and waits up to one second (`Packages/CaptaloCore/Sources/CaptaloCore/Capture/CaptureCoordinator.swift:86`).

## Escape and very large paragraphs (D25, D28)

- **Escape:** the 30-second limit stops a stuck key from blocking the user's next Escape in every app (`Packages/CaptaloCore/Sources/CaptaloCore/OCR/EscapeContainment.swift`). The remaining leak needs a hold longer than 30 seconds, or a key release at the moment the block is removed.
- **Large paragraphs:** a 2.79 MB paragraph took 0.27 seconds before the first unit (D28 in the [core reader notes](../plans/2026-11-15-captalo-core-reader-notes.md)). That is hundreds of times more text than a normal selection.
