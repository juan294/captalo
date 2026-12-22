# Repair the reader's known issues after 1.0.2

**Status: approved by Juan on 2026-12-22. Implementation starts after 1.0.2 ships. Nothing here is implemented yet.** Evidence: [reader known issues](../research/2026-12-22-reader-known-issues.md). Baseline: `develop` at `c18732d`.

## Scope

Three independent repairs for the release after 1.0.2, each with its own acceptance. The order puts the smallest and most certain first.

Outside this plan: the clipboard race, the 30-second Escape limit, very large paragraphs, a different speech or recognition engine, and any network use.

## Phase 1: Read stops speech when nothing is selected

**Outcome:** in Preview, pressing Read with nothing selected stops the current reading at once.

When a selection press ends in `.failed(.noText)` while a reading plays, stop that reading. The app answered Copy and there was no text, so nothing readable is selected. Every other failure keeps the reading, because the selection is then unknown. The change belongs in `RequestCoordinator.resolve`.

- Failing example: a reading plays, a selection press resolves to `.failed(.noText)`, and the result is `.stopped`. `validReadAfterEmptyOrFailedInput` expects the opposite today and changes with this decision.
- Preservation: `failedInputLeavesSession` stays as it is. A region press never stops a reading. With nothing playing, `.noText` still reads nothing.
- Installed check: Preview stops within 150 ms, the target used in the November study. Clipboard and focus are kept.

**Trade-off:** pressing Read on a selected image in Preview also stops the reading.

Rex keeps its delay of about one second. Rex can report an empty selection for highlighted text, so a shorter wait could lose real selections. Control-Option-X stops at once.

## Phase 2: Reading order

**Outcome:** the four layouts with a clear intended order are read correctly, and nothing that works today changes.

Repair the four causes one at a time in `DocumentTranscript`. Do not replace the ordering code: the prototype did worse.

1. A short heading or footer that overlaps two columns separates the page instead of joining the columns.
2. A wide text block beside a sidebar does not cut the sidebar.
3. A prose column beside a sentence table does not count as an extra table cell.
4. A table that Vision reported with question and answer rows stays in rows. This conflicts most with the macOS 26 prose-page repair (A7), so it goes last and is dropped if both cannot hold.

- First commit the twelve pages as fixtures with expected order, including the ones that fail. Add rendered variants with other fonts, sizes and spacing, so the rules are not fitted to one drawing.
- Each repair needs a unit test from measured positions, both input orders, and the five existing `ocr-probe` fixtures unchanged.
- Run the set on macOS 26 and 27, because Vision reports tables differently on each.

**Label and value rows, and the invoice, stay a known limit.** They have the same geometry as two lists side by side.

## Phase 3: Release speech memory when idle

**Outcome:** Cáptalo returns most of its speech memory after a period without reading.

After ten idle minutes, stop the engine through the existing `KokoroSynthesizer.stop()`. The next press starts it again.

```
on reading finished or stopped: schedule unload(after: 10 min, generation)
on any press, sample or repair: cancel the pending unload
unload: if generation is current and nothing reads or captures -> synthesizer.stop()
press while unloaded: start the engine during capture, then read as usual
start fails: same visible voice error as today; the next press tries again
```

- Tests: a press during unload waits and then reads; a stale timer does nothing; a failed restart shows the error and recovers.
- Measure on the Studio and on an 8 or 16 GB Mac: idle footprint, and time to first speech after an unload. Stop if the first speech is more than 1.5 seconds later than a warm read.

## Consumer sweep

Searched with `grep -rn "resolve(\|DocumentTranscript\|synthesizer\|\.prepare(" Captalo Packages`.

- **`RequestCoordinator.resolve`:** called by `submit` for the read and region shortcuts, and by `RequestCoordinatorTests` and `RegionReaderTests`.
- **`DocumentTranscript.blocks`:** used by `RegionReader` and by the OCR probe.
- **Engine start and stop:** used by `VoiceSetup.prepare` and `reinstall`, `SpeechService`, the speech probe and the voice sample.

## Stuck states and recovery

- A wrong stop in phase 1 is silent. The user selects text and presses Read again.
- A wrong order in phase 2 is audible. The user selects one column or section.
- A failed restart in phase 3 must never leave a silent app. It uses the existing voice error and **Reinstall voice**.

## Owner decisions (2026-12-22)

1. **Short rows such as labels and values** stay a known limit for now. A real repair needs a way to choose "read across" for one region.
2. **Speech unloads after ten idle minutes.**
