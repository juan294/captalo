# Keep a route and its payment terms together

On 2026-12-19 Juan approved a local fix, regression tests and integration into local `develop` after the [installed reader review](https://github.com/juan294/captalo/issues/11). The base is the build 5 source at `4bcb1fc5f0cbd919934dc9466a8755c6ead34e31`. The installation, GitHub branches and production release are outside the repair.

## What went wrong

In Preview on macOS 27.2.1, the borderless ferry timetable produces nine positioned paragraphs and one table. Vision combines the first two columns and both data rows, turning a three-by-three grid into a two-by-two table. The previous reader discards the paragraphs inside the table before checking alignment. The resulting transcript puts South before North's payment terms. The original PNG passes the existing recognition check.

The entry point is `Packages/CaptaloCore/Sources/CaptaloCore/OCR/DocumentTranscript.swift:44-54` at the base. Both `Packages/CaptaloCore/Sources/CaptaloCore/OCR/RegionReader.swift:121-124` and `Packages/CaptaloOCR/Sources/CaptaloOCRProbe/main.swift:106` use it.

## Phase 1

Keep the existing grid and column rules. Use the more detailed grid only when its aligned paragraphs account for the complete contents of the merged cells. Preserve the reported table and its position when the evidence is incomplete or conflicting. Keep list handling, other page content, text selection and playback unchanged. Use the current Vision result once. Add no recognition pass, network dependency or stored capture.

- [x] Reproduce the measured layout through `DocumentTranscript.blocks`. Require the header, North with its own time and payment, then South with its own time and payment. Each cell appears once, including when input order changes.
- [x] Protect intact tables, incomplete and inconsistent observations, nearby text and the existing column rules. Check that a deliberately weakened guard fails a preservation test.
- [x] Rerun the production recognition path on the Preview fixture, the image-only PDF and the existing layouts. Keep these results separate from the installed beta's results.
- [x] Update the reader acceptance record, README and release procedure. Preserve the previous inventory and release history.

Obtain independent review, simplify, run the full sequential suite and integrate locally only after verification. See the [phase notes](2026-12-19-borderless-table-order-notes.md) for the checks and limits.
