# Phase 3. Stop when Preview returns no readable selection

[Master plan](../2026-12-26-reader-performance-and-offline-reliability.md) · After [phase 2](phase-2.md) and confirmed 1.0.2 publication · [Approved scope](../2026-12-22-reader-known-issues.md#L11-L23) · A4, R3–R5

**Outcome.** With a reading playing and the PDF highlight cleared in Preview, pressing Read stops speech within 150 ms. The same gesture on a selected image can also stop speech. This rule follows the result of Copy across apps. Do not special-case a bundle ID.

## Start with the failure

Start “Previous”, resolve a current selection with `failed(.noText)`, then inspect the return value, current session and exact event log **before** submitting “Fresh”. Require `stopped`, no current session and one stop. A later successful replacement would otherwise hide the error. Preserve the failure matrix and the idle case. [RequestCoordinatorTests.swift:66-104](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/RequestCoordinatorTests.swift#L66-L104)

The clipboard transaction emits this result only after its change checks and successful restoration when no string was returned. It distinguishes no response, uncertain ownership and failed restoration. Rex already maps a no-response result to `nothingSelected` after the full Copy window. Preserve that exception. [CaptureCoordinator.swift:85-90](../../../Packages/CaptaloCore/Sources/CaptaloCore/Capture/CaptureCoordinator.swift#L85-L90) It cannot prove who wrote a single observed update. Never turn a general failure into a claim about the selection. [ClipboardTransaction.swift:185-191](../../../Packages/CaptaloCore/Sources/CaptaloCore/Capture/ClipboardTransaction.swift#L185-L191), [ClipboardTransaction.swift:222-245](../../../Packages/CaptaloCore/Sources/CaptaloCore/Capture/ClipboardTransaction.swift#L222-L245)

## Owned changes and execution order

Change only the selection stop branch in [RequestCoordinator.swift:130-153](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L130-L153) and the relevant tests. Keep the existing identity toggle and promotion path. Leave capture layers, policy and the transaction unchanged. [CaptureCoordinator.swift:71-141](../../../Packages/CaptaloCore/Sources/CaptaloCore/Capture/CaptureCoordinator.swift#L71-L141), [CopyPolicy.swift:3-25](../../../Packages/CaptaloCore/Sources/CaptaloCore/Capture/CopyPolicy.swift#L3-L25)

```text
@ resolve(token, outcome) -> resolution
do:
  1. Drop a superseded input before any stop.
  2. For selection with nothingSelected or failed(noText), return unchanged if idle.
  3. Otherwise in that branch detach and stop the current handle once, then return stopped.
  4. For all other outcomes use the existing behavior. Only a valid region document replaces speech.
fail: unresolved Copy failure, uncertainty, source change, permission loss or failed restore -> preserve playback
```

Assert `noText` at the transaction boundary. Preserve the aggregate `failed` log and the probe’s `fail` result in [PrivacyLog.swift:46-56](../../../Packages/CaptaloCore/Sources/CaptaloCore/Logging/PrivacyLog.swift#L46-L56), [CaptureProbe.swift:9-30](../../../Packages/CaptaloCore/Sources/CaptaloCore/Capture/CaptureProbe.swift#L9-L30) and [CaptureProbeRunner.swift:22-42](../../../Captalo/Services/Capture/CaptureProbeRunner.swift#L22-L42). A stop decision changes playback, never the description of what Copy returned.

## Automated acceptance

```sh
make test
make test-app
make log-audit
```

- Extend the coordinator test above for both direct resolution and the real submitted path. Cover idle, playing a sample, a stale result after another reservation, Stop during cleanup and the next valid text. A stale input cannot stop a later session. Assert no second stop on natural completion.
- Drive the clipboard double with a nil string and successful write. Pair it with a failed write, no Copy response, changed source, a second update and delayed materialization. Check each outcome before coordinator routing, the original type bytes and allowed markers. Preserve a new writer's update when detected. Keep failed or empty regions from stopping playback. [ClipboardTransactionTests.swift:197-213](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/ClipboardTransactionTests.swift#L197-L213), [ClipboardTransactionTests.swift:240-313](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/ClipboardTransactionTests.swift#L240-L313), [CaptureCoordinatorTests.swift:133-162](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/CaptureCoordinatorTests.swift#L133-L162), [RegionReaderTests.swift:282-331](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/RegionReaderTests.swift#L282-L331), [CaptureProbeTests.swift:5-23](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/CaptureProbeTests.swift#L5-L23)
- Run the full master gate. Prove the new test fails when the old branch is restored. Do not reduce the one-second Copy window, the snapshot limit or the ownership checks to hit the timing target.

## Native acceptance and stop

On an authorized installed build, use a selectable synthetic PDF, an empty page and a selected image. Start a long reading, clear the selection mid-speech, trigger Read and measure from the shortcut to the last speech-level output sample. Include a same-highlight stop and a no-press control long enough to exclude natural completion. Require the 150 ms Preview target, preserved clipboard and focus, silence when idle and successful next reading. Verify Control-Option-X separately. A log or silent Debug probe cannot prove audible Stop. Use the prior measurement method in [2026-11-22-native-capture-matrix.md:7-25](../../../docs/research/2026-11-22-native-capture-matrix.md#L7-L25).

Repeat with Rex, Safari, Chrome, TextEdit and Word where available. In Rex confirm both a highlighted passage and an empty selection. Preserve the possible one-second wait. Count a missing press even if a repeat succeeds. Include focus changes during lookup and the master clipboard controls with connectivity lost. Record unavailable integrations explicitly. If a valid selection is lost, speech stops on an uncertain failure or the Preview bound fails, stop and retain the failing case. Accept before [phase 4](phase-4.md).
