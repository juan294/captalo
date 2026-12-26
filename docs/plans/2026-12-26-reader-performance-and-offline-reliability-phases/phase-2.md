# Phase 2. Explain the first region timeout without interrupting playback

[Master plan](../2026-12-26-reader-performance-and-offline-reliability.md) · After [phase 1](phase-1.md) · A3, R6, ADV-2–3

**Outcome.** After a first recognition timeout, Read says “A recent region took too long. Wait a moment, then draw it again.” Show the notice if the panel is open or when the user next opens it. No focus change, automatic second capture, new permission request or interruption of current speech.

## Start with the failures

- Feed one `ocrTimedOut` to the real app-state path. Assert the exact notice, Read attention and zero presentation callbacks. Today the threshold hides it. Preserve an immediate prompt for a missing screenshot and an unavailable Esc tap. [CaptaloAppStateRegion.swift:59-79](../../../Captalo/App/CaptaloAppStateRegion.swift#L59-L79), [RegionReader.swift:175-225](../../../Packages/CaptaloCore/Sources/CaptaloCore/OCR/RegionReader.swift#L175-L225)
- Hold a completed outcome just before panel delivery. Reserve another press or Stop, or begin Quit. Release the old outcome. Assert **no** counter write, permission refresh, setup callback or clearing of a newer warning. The overlay failure and normal delivery both write before the final coordinator decision. [CaptaloAppStateRegion.swift:21-65](../../../Captalo/App/CaptaloAppStateRegion.swift#L21-L65), [RequestCoordinator.swift:91-133](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L91-L133)

## Owned changes and execution order

Keep the counter, worker and ten-second clock unchanged. Use the existing last counted category for the special early message. Keep the existing threshold for the generic notice and automatic panel opening. Share a single application point for both outcomes in [CaptaloAppStateRegion.swift:35-79](../../../Captalo/App/CaptaloAppStateRegion.swift#L35-L79). Pass the receiving state explicitly so tests never target the singleton.

Use the same reservation order as [RequestCoordinator.swift:36-55](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L36-L55), [RequestCoordinator.swift:64-96](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L64-L96). Make the current-input check synchronously readable from the main actor under the existing press mutex. Keep one closed flag in that state. Close admission synchronously in [CaptaloApplicationDelegate.swift:56-66](../../../Captalo/App/CaptaloApplicationDelegate.swift#L56-L66) before dispatching shutdown. Direct shutdown must still close admission, drain cleanup and stop playback even if already closed. Keep slow work and UI out of the lock. [RequestCoordinator.swift:158-199](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L158-L199)

Apply the same current-input check to late selection permission results before refreshing trust or presenting setup in [CaptaloAppStatePlayback.swift:39-53](../../../Captalo/App/CaptaloAppStatePlayback.swift#L39-L53). Address the originating state in both paths. Guard launch and repair delivery, including delayed setup and voice-error callbacks, against closure only. A newer key press does not cancel valid voice preparation. Check [CaptaloApplicationDelegate.swift:40-44](../../../Captalo/App/CaptaloApplicationDelegate.swift#L40-L44), [CaptaloAppStateVoice.swift:7-42](../../../Captalo/App/CaptaloAppStateVoice.swift#L7-L42), [CaptaloAppState.swift:112-116](../../../Captalo/App/CaptaloAppState.swift#L112-L116). The separate playback identity check belongs to phase 5.

```text
@ deliverRegion(token, outcome) -> panel effects on the main actor
ctx: shortcut reservations, Stop, Quit and panel delivery run on the main actor
do:
  1. Check that admission is open and the input generation is still latest.
  2. Discard a stale result. Otherwise apply the following effects without suspension.
  3. Refresh Accessibility only for the existing Esc failure. Record outcome once.
  4. Present setup only for the existing immediate categories.
  5. Show the early message if lastCategory is ocrTimedOut. Otherwise use surfacedCategory.
fail: the native call outlives the deadline -> leave the slot occupied until it returns
```

| Sequence at the app boundary | Expected result |
| --- | --- |
| Timeout, another timeout, third timeout | Same actionable message from the first. No auto-open. No second worker. |
| Generic failure alone, then two more | Hidden twice. Generic recognition notice at three. A thrown capture error can also produce this result. |
| Timeout, generic failure, generic failure | Early message, then hidden at two, then generic at three. Keep the shared recognition streak. |
| Timeout, busy, blank or cancel | No invented cause or new count. Preserve the last timeout. A sample does not supersede the pending region. |
| Overlay failure or screenshot never arrives | Open setup once on each current occurrence. Preserve the existing permission directions, including clearing an overlay failure when the overlay actually works. |
| Successful current document, then old timeout | Clear the warning and count. Ignore the old timeout. Run the reverse order too, so old success cannot clear a new warning. |

The worker retains its slot after a timeout. Test a retry while busy and a successful redraw after release. Never infer availability from cancellation. [RegionReader.swift:17-46](../../../Packages/CaptaloCore/Sources/CaptaloCore/OCR/RegionReader.swift#L17-L46), [RegionReader.swift:80-125](../../../Packages/CaptaloCore/Sources/CaptaloCore/OCR/RegionReader.swift#L80-L125). Verify notice forwarding and combined attention with voice and shortcut warnings through [CaptaloAppStatePanel.swift:14-30](../../../Captalo/App/CaptaloAppStatePanel.swift#L14-L30), [PanelModel.swift:153-179](../../../Packages/CaptaloCore/Sources/CaptaloCore/Panel/PanelModel.swift#L153-L179), [ReadPane.swift:12-34](../../../Captalo/UI/Panel/ReadPane.swift#L12-L34). Add `read-region-timeout` under the [shared render contract](phase-1.md), now 22 images.

## Automated acceptance

```sh
make test
make test-app
make ocr-probe
make script-test
make panel-render
```

Use controlled continuations and the existing short injected timeout. Test the hold, release and recovery without sleeping ten seconds. Extend [RegionReaderTests.swift:219-263](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/RegionReaderTests.swift#L219-L263), [RegionReaderTests.swift:282-331](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/RegionReaderTests.swift#L282-L331), [RegionReaderTests.swift:361-430](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/RegionReaderTests.swift#L361-L430), [RequestCoordinatorTests.swift:193-232](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/RequestCoordinatorTests.swift#L193-L232), [RequestCoordinatorTests.swift:300-345](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/RequestCoordinatorTests.swift#L300-L345), [PanelModelTests.swift:200-220](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/PanelModelTests.swift#L200-L220) and [CaptaloAppStateTests.swift:53-79](../../../CaptaloTests/CaptaloAppStateTests.swift#L53-L79). Exercise both region delivery sites and delayed selection permission delivery. A current denial must still request setup. Hold launch and repair results through Quit and check that neither opens a panel. Stop must silence immediately while an open clipboard transaction finishes independently. Quit must wait for that cleanup. Remove the delivery guard temporarily to prove the delayed result test detects it. Run the full master gate.

## Native acceptance and timing decision

Check the first drag after launch and repeated draws over the same visible local image, with the panel open and closed. Confirm Esc, original focus, permission recovery, unbroken prior speech and a later successful read. Use the injected case for deterministic timeout evidence. Do not count a fast native repeat as reproducing the first timeout.

Compare a responsive and deliberately stalled synthetic foreground app, first with a stable source and then a focus change. In a disposable diagnostic run time dispatch and the first visible overlay window for the tested PID on the same monotonic clock. Use window metadata only and record the polling interval. Bracket visibility between the last absent and first present sample. If metadata cannot distinguish the overlay, report the gap. Separate the source lookup from drag, screenshot and recognition in an isolated instrumented test where possible. Do not infer their costs from aggregate logs. Keep misses and cancellations. A person verifies the real overlay, focus and permission UI. The current OCR clock starts too late to measure initial delay. [AccessibilityAdapter.swift:14-35](../../../Captalo/Services/Capture/AccessibilityAdapter.swift#L14-L35), [CaptaloAppStateRegion.swift:21-32](../../../Captalo/App/CaptaloAppStateRegion.swift#L21-L32), [RegionReader.swift:62-66](../../../Packages/CaptaloCore/Sources/CaptaloCore/OCR/RegionReader.swift#L62-L66)

Stop on any stale effect, stolen focus, incorrect diagnosis, lost playback or additional worker. If lookup dominates, take the measurements to a separate decision on the source contract in [phase-2.md:22-24](../../../docs/plans/2026-11-15-captalo-core-reader-phases/phase-2.md#L22-L24). Keep source checks, no prewarming and no new live busy state in this phase. [Phase 3](phase-3.md) also requires 1.0.2 to have shipped.
