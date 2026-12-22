# Core reader acceptance, 19 December 2026

**Hold the first production release.** [Build 5](https://github.com/juan294/captalo/releases/tag/v1.0.2-beta.1) can put payment terms after the wrong ferry route in a borderless table. The [local repair](../plans/2026-12-19-borderless-table-order-notes.md) passed the same comparison. The published DMG and the installed app still contain the defect. Use one column or one cell at a time in this beta.

This review covers [issue 11](https://github.com/juan294/captalo/issues/11). The numbers below refer to the [November inventory](2026-11-25-core-reader-acceptance.md#inventory). Its results remain specific to the builds tested then.

## What ran

The Finder installation on 15 December replaced build 4 with the notarized Developer ID build of `1.0.2-beta.1`. The checks on 19 December ran on that same installation on a Mac Studio M5 Ultra with macOS 27.2.1 (26B131). The live tests used synthetic inputs from 17:29 to 17:53 CET. Playback counts come from the app. A separate local comparison used the production recognizer on the synthetic Preview windows and compared the words with their source.

- Source commit `4bcb1fc5f0cbd919934dc9466a8755c6ead34e31`
- Published and local DMG SHA-256 `d1729e9be62157fcce13d7339f03df96a9838e71042c0b6303c7e750a88c7c3e`
- Installed bundle digest `a99bf04d200c80e7fb19f75b7d98fe1fbaf9b93bb766417e590f6a457e21c2b6`

**Build and identity (1, 2).** All 19 sequential checks passed on this commit, including 314 Core and 23 speech tests per configuration, 245 script tests and 17 Debug app tests with no skips and 11.4% app line coverage. [Hosted CI](https://github.com/juan294/captalo/actions/runs/49503117687) passed. The version, signature, Gatekeeper assessment, stapled ticket and 49 bundled model files checked out.

## Installed results

- **Selection and Stop (7–10).** Rex, Safari, Chrome, Preview, TextEdit and Word captured selected text through Accessibility. Stop and a new read worked. Empty TextEdit and failed Preview captures read nothing. All 15 Rex presses captured the same selection, so [issue 8](https://github.com/juan294/captalo/issues/8) was not reproduced. Use Control-Option-X to stop with nothing selected in Preview or Rex.
- **Clipboard and focus (7, 14).** Selecting the Rex fixture replaced the previous clipboard item before Read. A control without the shortcut also copied the selection. The previous item was unavailable for restoration. The 15 subsequent reads preserved the clipboard. Preview restored the payload with two marker formats on the failed capture. An early long read and one additional column trial lost focus. The repeated long read kept focus in all 101 samples. Both earlier losses remain unexplained.
- **Completeness and voices (3, 4, 21).** The 940-character passage finished all 13 units in 73.4 seconds with no replay. The structural test also passed. Listening for omissions, pauses and voice quality remains open. Earlier sample approvals cover the samples only.
- **Offline operation (5, 6, 20).** The network denial probe passed. With Wi-Fi off, the installed app finished a selection on 15 December and all three units of a code image on 19 December. The second test confirmed no active network before and after the read. An earlier attempt ended before capture because the observer misinterpreted a route check. The shared cache observation in row 20 remains historical.
- **Permissions and installation (13, 16–19).** Revoking Accessibility blocked reading. Restoring it allowed a 48-character selection in the same process. Screen Recording still referred to a development signature despite the enabled switch. Replacing only this app's entry and relaunching restored region capture. A deliberate denial while selection still works, a clean first install and a fresh permission survival check remain open.
- **Region capture (12–14).** The image-only PDF produced six blocks and finished 11 of 11 units. The code image finished three of three. Escape cancelled before OCR. Full-screen Preview and two additional displays at 2× and 1× each yielded 580 characters in six blocks. The separate comparison matched all 104 words on the scan and all 11 on the code image.
- **Output change (15).** A 4.9-second switch from the Studio speakers to a BenQ display and back produced app audio activity in all three intervals. All eight units finished with zero replays. The meter cannot confirm what came out of each speaker or where playback resumed within a unit.
- **macOS 26 (22).** No Mac running macOS 26 was available for build 5. The earlier 26.7.2 result belongs to a different build.

## Borderless table failure (11, 12)

The five direct PNG layout checks passed. A separate comparison found three word substitutions among 286 words, all on the two-column image. Layout checks alone cannot establish transcription accuracy.

In Preview at 2×, the installed app returned two blocks and finished all eight units for the ferry timetable. The production code comparison reproduced the error three times. Vision returned nine positioned paragraphs and a merged two-by-two table. All 51 words survived, but South came before North's payment terms.

The local repair requires a complete grid with separate rows and columns. The words must match each merged cell in order. All three repeat comparisons produced the header, North and South in that order, with 3, 24 and 24 words respectively. The other six Preview inputs still matched. This is a local code result. A signed build containing the fix still needs an installed test and a listening check.

## Release decision

The [production evidence check](release-playbook.md#required-ordering) on the clean build 5 source exited 1. The record marks 21 of 27 probes as passing, including focus on the completed trials. Reading order failed. Screen Recording and output recovery were partial. First install, voice acceptance and macOS 26 were untested. The independent Wave B review was also missing. The production check is separate from the beta publication checks.

Before promotion, test the exact signed candidate on a fresh installation and on macOS 26. Repeat the required real-Mac checks, including permission recovery, table order and an audible output change. Retest focus during a long read and a separate column capture, and identify what took focus if the problem recurs. Complete the [listening audit](../plans/2026-11-15-captalo-core-reader-phases/phase-3.md) with both voices at 1× and one at 1.2×. Run the independent review and require a passing evidence check on that same candidate.

The [beta's known issues](https://github.com/juan294/captalo/releases/tag/v1.0.2-beta.1) include concurrent clipboard changes, empty-selection Stop, holding Escape, long passages, ambiguous layouts (A9), [memory peaks](https://github.com/juan294/captalo/issues/6) (A10) and the repository's Markdown check (QA-L1). The specific table failure remains open for installed verification. No production approval follows from this review.

Wi-Fi, the original speakers, volume, mute and foreground app were restored. The test documents, dedicated Rex session and observers were closed. The integration owner retains the installed beta, rollback copy and private synthetic evidence for the next candidate review. No audio or screen recording was saved.

## Known issues for 1.0.2 (owner decisions, 22 December 2026)

These decisions cover the 1.0.2 production release. They do not approve its publication. Causes and measurements are in the [research report](../research/2026-12-22-reader-known-issues.md).

- **Clipboard race (S3):** accepted, with the exception recorded in the [playbook](release-playbook.md#evidence-and-rollback).
- **Read with nothing selected (S3, row 10):** accepted. A repair is planned for the next release.
- **Memory (S4, A10):** accepted. Speech memory levels off in the test. Check it on a Mac with 8 or 16 GB before the release.
- **Escape (S3, D25) and very large paragraphs (S3, D28):** accepted. No repair is planned.
- **Reading order (S4, A9):** accepted. The [repair plan](../plans/2026-12-22-reader-known-issues.md) is approved for the next release. Label and value rows stay a known limit.
- **Markdown triage script (S4, QA-L1):** tracked in `cc-rpi`, and left out of the app's release notes.

**Listening (rows 4 and 21):** on 22 December Juan listened to build 6 and reported that it sounds fine. The report gave no detail for each voice, speed or output switch. Builds 8 and 9 carry the same voice files, and their changed speech steps give bit-identical output on this Mac.

The 1.0.2 release notes must list every accepted issue above except the Markdown script. The clean-install test must also time the first screen recognition, which took 60 to 72 seconds in one test process.

## Build 7 withdrawn, build 8 (22 December 2026)

Build 7 (`1688a8b`) was notarized and installed on the Mac Studio, and never published. Juan approved build 8 after the test below.

**Clean install on macOS 26.6.2 (rows 16, 17 and 22), build 7, in a virtual machine with 8 GB.** The quarantined DMG passed Gatekeeper with the App Store and known developers setting. The app was dragged to Applications in Finder, opened after the standard download prompt, and showed Setup. After Accessibility was allowed, the panel showed Ready with no relaunch. A 144-character TextEdit selection was captured through Accessibility and the clipboard was kept. The OCR probe passed its five fixtures, and the first took at most 4 seconds.

**Speech crashed there in two of two attempts,** in `libBNNS` under `BNNSGraphContextExecute_v2`. The virtual machine offers Core ML no Neural Engine and ran every speech stage on the CPU. Run alone, the last stage (`KokoroTail_v2`) crashed on one of two inputs. FluidAudio asks for the GPU for that stage on macOS 26. Beta 2 read aloud on a real Mac with macOS 26.7.2. This suggests a limit of the virtual machine, but speech in this candidate has not been tested on a real Mac with macOS 26.

**Energy curve.** Given identical inputs, the Prosody stage in the virtual machine returned a different energy curve for one of eight real sentences. Pitch matched on all eight. Whether a real Mac does this is unknown.

**48-token sentences.** Upstream reports crashes in Alignment on M5 Macs with macOS 26.7.2 and 27.2.1 (FluidAudio #1172, #1201) and failures in PostAlbert from the second such sentence on, including on an M2 Pro (#1200, PR #1205). FluidAudio v0.18.5 fixes both. Cáptalo pins v0.18.3. Neither failure appeared on the Mac Studio or in the virtual machine, so the repair is not proven by a before and after test here. Build 8 runs both stages on `.cpuOnly`, the routing upstream found to work. A test checks that the engine is built with that routing, and another speaks two 48-token sentences three times.

## Build 8 withdrawn, build 9 (22 December 2026)

Build 8 (`0336637`) was notarized and installed on the Mac Studio, and never published. On its first reading in the final checks it gave a voice error and no sound, because a Bluetooth output had disconnected four hours earlier. Juan approved the fix and build 9. Cause, fix and limits are in [note D41](../plans/2026-11-15-captalo-core-reader-notes.md).

After the output was changed and restored, build 8 passed the selection, reading, region, display, output-switch and offline checks on macOS 27.2.1. These included Rex, Word and a failed selection, which beta 2 had left unproven. The permission checks were left for build 9, which must repeat every check.
