# Phase 5. Release idle speech memory only if the next read stays fast

[Master plan](../2026-12-26-reader-performance-and-offline-reliability.md) · After [phase 4](phase-4.md) · [Approved trial](../2026-12-22-reader-known-issues.md#L42-L57) · A4–A5, R8–R11, ADV-4–5

**Decision rule.** Leave the engine loaded unless a ten-minute unload returns sustained memory beyond the matched control and preserves correct speech on the Studio and a physical 8 or 16 GB Mac. Stop if a first speech result after unload is more than 1,500 ms later than its paired warm read on either machine. Do not average a breach away.

## Measure before changing behavior

Use `Your next meeting is the design review at four.` exactly, 47 UTF-8 bytes with no final newline, Heart at 1.00×. Test a launch press, a fresh press once ready, then repeated reads. Reproduce the ten-launch comparison with two reads per voice in A, A, B, B order, alternating which voice starts. Separate fresh activation from relaunch with a validated store. Keep the 48-token case and CPU routing. [KokoroContractTests.swift:74-107](../../../Packages/CaptaloSpeech/Tests/CaptaloSpeechTests/KokoroContractTests.swift#L74-L107), [KokoroSynthesizer.swift:63-108](../../../Packages/CaptaloSpeech/Sources/CaptaloSpeech/KokoroSynthesizer.swift#L63-L108)

Use the same visible selection and source for each pair. Use the master tap method for shortcut to first speech-level output and Stop to silence. Measure launch to observed readiness separately. In a diagnostic run, time available capture, first synthesis and scheduling boundaries. Never use these as onset. Keep no audio or captured text. Record missing events and wrong words. If a probe has only scheduling or generated samples, label the missing boundary. Use the native method in [2026-11-22-native-capture-matrix.md:7-25](../../../docs/research/2026-11-22-native-capture-matrix.md#L7-L25) and probe baseline in [2026-12-26-reader-performance-and-offline-reliability.md:124-157](../../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L124-L157) separately.

The existing 591 ms standalone lexicon load can overlap other work. It does not justify moving work to launch. Keep lazy initialization. Reopen that decision only if native traces on the smaller Mac place that work on the critical path and a separate experiment improves first sound without extending the ignored-press window, harming Stop or undoing memory savings. Run the master text benchmark before proceeding.

## Start with the failures

- With a controllable clock, reach ready, finish a reading and advance to 599 seconds. Expect zero unloads. At 600 seconds require one stop and lease release. Repeat with no reading after launch. Hold a focus lookup across the deadline. Expect no stop until work ends and another ten minutes pass.
- A cancelled drag can prevent an outstanding timer from firing and never create a session to replace it. A failed wake mapped to ordinary installation failure would block the next shortcut. Assert both a fresh timer after a cancelled input and a visible retryable error with **Reinstall voice** after a failed restart. Keep current installation failures blocking. [PressGate.swift:14-23](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/PressGate.swift#L14-L23), [PanelModel.swift:219-227](../../../Packages/CaptaloCore/Sources/CaptaloCore/Panel/PanelModel.swift#L219-L227)
- Hold an old failure until a new reading succeeds. Also deliver an old success after a new failure. Neither may change the new result. The current callback reports errors before asking whether the session was current, and selection clears them before success. [SpeechService.swift:97-118](../../../Captalo/Services/Speech/SpeechService.swift#L97-L118), [CaptaloAppStatePlayback.swift:30-45](../../../Captalo/App/CaptaloAppStatePlayback.swift#L30-L45)

## Owned changes and execution order

Keep one app-owned idle decision on the main actor, one cancellable delay, and at most one engine transition in progress. Installation readiness and engine residency are different. Sleeping preserves the installed voice, preferences and consumer lock. The engine lease ends through the existing stop. Reuse normal validation and startup off the main actor. No second engine, parallel synthesis, repeating poll, background service or persistent flag. [VoiceSetup.swift:41-79](../../../Packages/CaptaloSpeech/Sources/CaptaloSpeech/VoiceSetup.swift#L41-L79), [KokoroSynthesizer.swift:80-128](../../../Packages/CaptaloSpeech/Sources/CaptaloSpeech/KokoroSynthesizer.swift#L80-L128)

Track accepted work before lookup because neither `isReading` nor the actor's current session covers that gap. Use the app's existing entry points in [CaptaloAppStatePlayback.swift:5-54](../../../Captalo/App/CaptaloAppStatePlayback.swift#L5-L54), [CaptaloAppStateRegion.swift:10-32](../../../Captalo/App/CaptaloAppStateRegion.swift#L10-L32), [CaptaloAppStateVoice.swift:7-55](../../../Captalo/App/CaptaloAppStateVoice.swift#L7-L55) and [CaptaloAppState.swift:43-65](../../../Captalo/App/CaptaloAppState.swift#L43-L65). Reserve distinct work IDs for samples, which share capture press order. Add one completion hook to the existing coordinator submission for the accepted-input lifetime. Do not treat return from `submit` as completion. [RequestCoordinator.swift:14-55](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L14-L55), [RequestCoordinator.swift:80-117](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L80-L117), [RequestCoordinator.swift:120-169](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L120-L169), [RequestCoordinator.swift:172-223](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L172-L223)

```text
@ accepted work(kind, ticket) -> active work until disposition
do:
  1. Cancel and invalidate the timer. Mark work before detached lookup or sample dispatch.
  2. If asleep, begin one shared preparation alongside capture. If stopping, first await stop.
  3. Capture as today. For rejected submission finish the work immediately.
  4. If promoted, register the new session token before awaiting the prior handle's stop.
     Start only if still current. The cancellable playback task waits for the shared
     result before synthesis, even if preparation already finished during capture.
  5. Finish input work once after resolution, including stale, cancelled, failed, empty
     and toggle outcomes. For a sample finish after promotion or refusal.
  6. Retire a session token once on stop, replacement or natural completion, even if
     the handle was stopped before start. A stale completion releases only its own work.
fail: no session -> reconsider the timer once all work and any transition have ended

@ idle change(generation) -> stay loaded or release
do:
  1. Arm after ready, repair, completion or Stop only when loaded, open and idle.
     Require no lookup, capture, sample, session, repair or transition. Arm once.
  2. After 600 seconds recheck generation and every condition before starting stop.
  3. Mark stopping before suspension. Use the existing synthesizer stop exactly once.
  4. Publish asleep. Join any intervening demand to one restart after cleanup ends.
fail: stale timer -> no effect
```

Snapshot the sample name, voice and speed together at the click. Use the sample work ID to reject a late older click before promotion. Reject a delayed sample after an intervening Stop, repair, Quit or a newer promoted reading, even if the newer reading has finished. Record the last accepted promotion order where the coordinator sets the playing token. A sample never supersedes a pending capture. A still-current capture that resolves after the sample can replace it. [RequestCoordinator.swift:80-83](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L80-L83), [RequestCoordinator.swift:163-178](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L163-L178), [RequestCoordinator.swift:202-215](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/RequestCoordinator.swift#L202-L215)

Keep the session token currently discarded by the factory. Use the coordinator's changes of playing session as the source of truth. A handle can lose its place before `start` installs a completion callback. Retire it when detached or replaced, even if it never runs. Serialize promotion and terminal notifications by that identity. Never let a late stop clear a replacement. Preserve prompt `start`, cancellation while waiting and the synthesis gate. A stopped waiter cannot schedule a buffer even if shared startup completes. Keep sink ownership with the current reading only. [SpeechService.swift:31-63](../../../Captalo/Services/Speech/SpeechService.swift#L31-L63), [SpeechService.swift:67-131](../../../Captalo/Services/Speech/SpeechService.swift#L67-L131), [ReadingSession.swift:128-169](../../../Packages/CaptaloCore/Sources/CaptaloCore/Reading/ReadingSession.swift#L128-L169), [ReadingSession.swift:173-208](../../../Packages/CaptaloCore/Sources/CaptaloCore/Reading/ReadingSession.swift#L173-L208), [SynthesisGate.swift:23-45](../../../Packages/CaptaloCore/Sources/CaptaloCore/Reading/SynthesisGate.swift#L23-L45)

| Interruption | Required behavior |
| --- | --- |
| Stop or replacement while waking | Stop cancels pending capture and silences the handle immediately. It never waits on model initialization. A valid replacement can join the same start. A completed start with no work becomes idle again. |
| Wake failed | For current work show “The voice couldn’t restart. Try Read again or reinstall the voice.” A later accepted press or sample makes one new attempt. No retry loop, automatic recapture or replay. Only a current waiter on that attempt can surface a failure, even when it joined a start requested by older work. With no valid waiter leave the engine asleep. No obsolete callback can overwrite a later success. |
| Successful current reading or repair | Accept a terminal result only if the coordinator accepted completion and its identity is still the latest relevant one when applied on the main actor. Clear the warning on successful selection, sample, region or repair. An empty input, mere press or stale completion cannot clear it. |
| Reinstall during wake or playback | Invalidate timer and old wake publication. Stop playback as today. Serialize behind in-flight engine work and use the existing repair. Keep pending capture. A promotion during repair awaits that result instead of an older wake. On failure retire the silent waiting session, release the input work and use phase 1 installation recovery. Never replay it after repair. |
| Quit | Close admission as in phase 2. Invalidate timer and pending UI, drain clipboard cleanup, stop playback, settle startup or repair, and end any loaded engine once. Never rearm or restart on late completion. [CaptaloApplicationDelegate.swift:56-66](../../../Captalo/App/CaptaloApplicationDelegate.swift#L56-L66) |

Keep the wake warning transient and distinct from other reading errors. Feed it through [CaptaloAppStatePanel.swift:14-47](../../../Captalo/App/CaptaloAppStatePanel.swift#L14-L47), [PanelModel.swift:29-70](../../../Packages/CaptaloCore/Sources/CaptaloCore/Panel/PanelModel.swift#L29-L70), [PanelModel.swift:103-110](../../../Packages/CaptaloCore/Sources/CaptaloCore/Panel/PanelModel.swift#L103-L110), [PanelModel.swift:153-198](../../../Packages/CaptaloCore/Sources/CaptaloCore/Panel/PanelModel.swift#L153-L198) and the Voice model. Read shows the action to take. Voice shows attention, the repair button **and** sample cards together. Its current branches are exclusive. Update [VoicePane.swift:12-36](../../../Captalo/UI/Panel/VoicePane.swift#L12-L36) and allow the phase 1 action to reinstall on a current failed wake even though installation remains ready. Keep normal Ready free of repair UI. Add `voice-wake-failed` to the [shared render contract](phase-1.md), now 24 images.

## Automated acceptance

```sh
make test
make test-speech-debug
make test-speech-release
make test-app
make script-test
make panel-render
make build-unsigned-release
make offline-test
make completeness-test
```

Use controlled clocks and held start, stop and capture calls in [CaptaloAppStateTests.swift:53-108](../../../CaptaloTests/CaptaloAppStateTests.swift#L53-L108), [RequestCoordinatorTests.swift:117-184](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/RequestCoordinatorTests.swift#L117-L184), [RequestCoordinatorTests.swift:235-282](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/RequestCoordinatorTests.swift#L235-L282), [SynthesisLifecycleTests.swift:117-161](../../../Packages/CaptaloSpeech/Tests/CaptaloSpeechTests/SynthesisLifecycleTests.swift#L117-L161), [ReadingSessionTests.swift:122-240](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/ReadingSessionTests.swift#L122-L240), [SynthesisGateTests.swift:150-168](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/SynthesisGateTests.swift#L150-L168), [AVAudioSinkTests.swift:41-118](../../../CaptaloTests/AVAudioSinkTests.swift#L41-L118) and [PanelModelTests.swift:113-133](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/PanelModelTests.swift#L113-L133). Hold the stop of session A while B is promoted. Replace B with C before B starts, finish C and release A. Require zero starts of B, one retirement per token and one unload after 600 idle seconds. Also stop B without C. Check the real state and bound actions with isolated settings. Assert one stop, one shared validation and start, a fresh timer after every no-session path, released lease with lock retained, no late audio, correct retry counts and all interruption outcomes. Hold a Heart sample, click Bella, then release Heart. Require only Bella in Bella's voice. Repeat with a newer completed read, Stop, repair and wake. Test a valid pending capture resolving after the sample, a 600-second active read, busy OCR, a stale timer during repair and Quit during Copy. Keep the silent probe independent. Run the full master gate.

## Native comparison and stop

Start with one sustained-use pair on the smaller Mac. Stop at the first latency or correctness breach. A complete comparison costs at least 176 minutes of idle observation per machine (eight pairs × two arms × eleven minutes), before playback and setup. This native trial belongs only to phase 5.

On each Mac pair the accepted pre-change build left loaded for ten minutes with the trial under the same conditions. Alternate run order. Use the same signed configuration, models, machine, OS, source, output and power state. Measure a warm read in each process before the idle interval. Keep the pre-change control idle for the same elapsed time as the trial, including cleanup. Repeat both workloads with the existing sample counts.

| Workload per machine | Matched pairs | Comparison |
| --- | --- | --- |
| Two short sentences | 5 | Low-use benefit, startup cost and variation |
| All 51 units of `Fixtures/speech-long-unpunctuated.txt` then the same two short sentences | 3 | Sustained use, pressure and reactivation |

Sample process physical footprint in MiB and system memory pressure after playback, just before 600 seconds, then at 602 and 660 seconds of idle. Use the same elapsed points in both arms. Record shutdown completion in the controlled lifecycle test. If the native release comes late, keep the fixed samples and report that delay separately. Do not wake the machine's reader until the final sample.

Compute added onset as the trial's first post-idle press-to-output time minus the same process's pre-idle warm press-to-output time, in ms. Apply 1,500 ms to each such difference. Report the loaded arm separately. For memory, subtract each later footprint from the pre-deadline value. Subtract the matched control decrease from the trial decrease. At both sample times require a positive net saving in all three sustained-use pairs on each Mac, with the median saving larger than the largest absolute idle change in the corresponding controls. This is a proposed test for a benefit above noise. Report all pairs, median and range by machine and workload. Report short-use costs separately. If the benefit is indistinguishable from normal drift or the smaller Mac is unavailable, withhold the change.

Repeat Stop during wake, source replacement, device change, Bluetooth disconnect and reconnect, both voices, speed extremes and offline recovery. A person verifies the audible unit, gaps and next unit. Replay may repeat the current unit. No later unit may disappear. Enforce the 1,500 ms bound, the Preview target and every safety case. A failed trial leaves the pre-change behavior in place. Record the decision and retain the evidence. The [download change](phase-6.md) can be accepted independently.
