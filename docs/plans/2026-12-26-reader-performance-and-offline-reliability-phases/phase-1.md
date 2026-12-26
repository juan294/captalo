# Phase 1. Recover voice access and show when Read is ready

[Master plan](../2026-12-26-reader-performance-and-offline-reliability.md) · A1, A2, R1, R2 · First implementation increment after authorization

**Outcome.** The app stays available when it cannot acquire its voice files because of a filesystem error. The user can fix access and press **Retry**. Only another actual owner causes the second copy to exit. Read shows **Preparing** while the voice is the only pending requirement.

## Start with the failures

1. Put a regular file at a temporary store root. In a separate case put a directory at its consumer lock path. Call preparation. Assert a recoverable storage result, zero activation and no competing-instance event. Both currently take the second-instance branch. Hold a real exclusive lock in a third case. Only that case must report contention. The expected distinction comes from the lock contract, independently of the wrapper. [ModelStore.swift:97-117](../../../Packages/CaptaloSpeech/Sources/CaptaloSpeech/ModelStore.swift#L97-L117), [VoiceSetup.swift:41-54](../../../Packages/CaptaloSpeech/Sources/CaptaloSpeech/VoiceSetup.swift#L41-L54), [VoiceSetup.swift:73-79](../../../Packages/CaptaloSpeech/Sources/CaptaloSpeech/VoiceSetup.swift#L73-L79)
2. Supply all required setup except a voice still checking. Assert the **Read** pill and hint before any view renders. Today's test expects Ready. Keep the existing setup result, disabled read admission and the normal Voice progress view. [PanelModelTests.swift:69-95](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/PanelModelTests.swift#L69-L95), [PanelModelTests.swift:113-133](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/PanelModelTests.swift#L113-L133), [SetupState.swift:48-68](../../../Packages/CaptaloCore/Sources/CaptaloCore/Shell/SetupState.swift#L48-L68), [PressGate.swift:14-23](../../../Packages/CaptaloCore/Sources/CaptaloCore/Request/PressGate.swift#L14-L23)

## Owned changes and execution order

In the speech package change only error handling in [VoiceSetup.swift:41-79](../../../Packages/CaptaloSpeech/Sources/CaptaloSpeech/VoiceSetup.swift#L41-L79). Preserve the existing lock lifetime and the mappings for subsequent activation and engine failures. Add a non-speaking `storageUnavailable` state in [VoiceInstallState.swift:2-14](../../../Packages/CaptaloCore/Sources/CaptaloCore/Reading/VoiceInstallState.swift#L2-L14). Use the existing Voice action in [CaptaloAppStatePanel.swift:33-47](../../../Captalo/App/CaptaloAppStatePanel.swift#L33-L47) and [CaptaloAppStateVoice.swift:7-36](../../../Captalo/App/CaptaloAppStateVoice.swift#L7-L36). Pass a disposable store into the real speech service and that service into the test state through the existing initializers. Keep the current defaults in production. [SpeechService.swift:11-43](../../../Captalo/Services/Speech/SpeechService.swift#L11-L43), [CaptaloAppState.swift:42-65](../../../Captalo/App/CaptaloAppState.swift#L42-L65), [CaptaloAppState.swift:102-121](../../../Captalo/App/CaptaloAppState.swift#L102-L121)

```text
@ prepare(bundle, consumer) -> voice result
do:
  1. Under the existing mutex reuse the held lock or try to acquire it once.
  2. On a thrown acquisition error return state(storageUnavailable).
  3. On a nil lock record secondInstance and return secondInstance.
  4. Keep the acquired lock. Validate or repair from the bundle, then start as today.
fail: no ownership -> no activation, reclamation, engine start or deletion

@ voice action(current state) -> one attempt
do:
  1. Read the live state on the main actor. Ignore checking, ready and invalid bundle.
  2. For storageUnavailable call normal preparation. Set checking before suspending.
  3. For the existing repairable failures keep the existing reinstall path.
  4. Apply the result once. Only secondInstance terminates this process.
fail: access still blocked -> return to the same actionable message, without a loop
```

Update the exhaustive state switches and button text in [PanelText.swift:35-53](../../../Packages/CaptaloCore/Sources/CaptaloCore/Panel/PanelText.swift#L35-L53) and [PanelModel.swift:153-198](../../../Packages/CaptaloCore/Sources/CaptaloCore/Panel/PanelModel.swift#L153-L198), [PanelModel.swift:200-227](../../../Packages/CaptaloCore/Sources/CaptaloCore/Panel/PanelModel.swift#L200-L227). Use “Cáptalo can’t access its voice files. Check folder access, then try again.” and **Retry**. The first missing required step still picks the tab. Required setup missing wins over Preparing. Otherwise checking sets the pending style. A rejected shortcut or unset Read binding keeps its own instruction. Replace only the generic conflict hint while preparing with “Try Read again when the voice is ready.” Never buffer a press or a selection.

Verify the live wiring at [CaptaloApplicationDelegate.swift:28-53](../../../Captalo/App/CaptaloApplicationDelegate.swift#L28-L53), [CaptaloAppStateSettings.swift:19-54](../../../Captalo/App/CaptaloAppStateSettings.swift#L19-L54), [CaptaloAppStatePlayback.swift:5-45](../../../Captalo/App/CaptaloAppStatePlayback.swift#L5-L45), [CaptaloAppStateRegion.swift:10-20](../../../Captalo/App/CaptaloAppStateRegion.swift#L10-L20). Leave the launch, login, permission and shortcut policies intact. Both Read actions ignore checking and offer setup on failure. Dedicated Stop stays active. Do not promise auto-presentation if the menu item is hidden. Check the next accessible panel visit. [StatusItemController.swift:60-74](../../../Captalo/UI/Settings/StatusItemController.swift#L60-L74)

### Shared render contract for phases 1, 2 and 5

Own [PanelFixtures.swift:27-58](../../../Captalo/UI/Panel/PanelFixtures.swift#L27-L58), [panel-render-check:12-27](../../../Scripts/panel-render-check#L12-L27), [panel-render-check:41-59](../../../Scripts/panel-render-check#L41-L59) and [test_scripts.py:462-519](../../../Scripts/tests/test_scripts.py#L462-L519) together at each change. Add `voice-storage` and `read-preparing` here. Expect ten named scenarios in light and dark, 20 images at 880 × 1080. Assert the names independently in tests. The current helper builds its inputs from the checker itself. Keep negative missing, extra, invalid and wrong-size cases. Later additions increment the accepted inventory by two images each.

The renderer chooses a fixed tab and simulated actions. Prove real tab selection, tab retention during updates and action routing separately via [PanelDebugCommands.swift:35-54](../../../Captalo/UI/Panel/PanelDebugCommands.swift#L35-L54), [LivePanelView.swift:10-17](../../../Captalo/UI/Panel/LivePanelView.swift#L10-L17), [PanelRootView.swift:26-45](../../../Captalo/UI/Panel/PanelRootView.swift#L26-L45), [ReadPane.swift:12-34](../../../Captalo/UI/Panel/ReadPane.swift#L12-L34), [VoicePane.swift:12-36](../../../Captalo/UI/Panel/VoicePane.swift#L12-L36).

## Automated acceptance

Run sequentially in the [master environment](../2026-12-26-reader-performance-and-offline-reliability.md), building Release before the denied-network probe.

```sh
make test-speech-debug
make test-speech-release
make test
make test-app
make script-test
make panel-render
make build-unsigned-release
make offline-test
```

- Extend [ModelStoreTests.swift:225-277](../../../Packages/CaptaloSpeech/Tests/CaptaloSpeechTests/ModelStoreTests.swift#L225-L277), [KokoroContractTests.swift:8-25](../../../Packages/CaptaloSpeech/Tests/CaptaloSpeechTests/KokoroContractTests.swift#L8-L25) and [SynthesisLifecycleTests.swift:117-161](../../../Packages/CaptaloSpeech/Tests/CaptaloSpeechTests/SynthesisLifecycleTests.swift#L117-L161). Use the real store and lock. Reproduce both obstructions twice, remove only the test obstruction, retry on the same setup, then synthesize. Verify another owner is excluded until teardown. Check a race where another owner acquires during Retry. Keep insufficient disk, invalid bundle, damaged store and failed engine results distinct. No paths or input in logs. [PrivacyLogTests.swift:17-32](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/PrivacyLogTests.swift#L17-L32)
- Extend the panel tests above, [PanelModelTests.swift:42-48](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/PanelModelTests.swift#L42-L48), [PanelModelTests.swift:330-347](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/PanelModelTests.swift#L330-L347), [SetupStateTests.swift:4-55](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/SetupStateTests.swift#L4-L55), [PressGateTests.swift:4-32](../../../Packages/CaptaloCore/Tests/CaptaloCoreTests/PressGateTests.swift#L4-L32) and [CaptaloAppStateTests.swift:9-22](../../../CaptaloTests/CaptaloAppStateTests.swift#L9-L22), [CaptaloAppStateTests.swift:53-108](../../../CaptaloTests/CaptaloAppStateTests.swift#L53-L108). Drive the bound Retry action without invoking a system shortcut or playing audio. Await setup completion before removing the temporary domain and store. Adapt the synchronous fixture helper in [TestSupport.swift:6-32](../../../CaptaloTests/TestSupport.swift#L6-L32) for that lifetime. Keep callbacks on the injected owner and the test host out of normal startup. Use a silent test sink for any playback test. [HostIsolationTests.swift:7-15](../../../CaptaloTests/HostIsolationTests.swift#L7-L15) Registration does not isolate system grants or shortcuts. Check repeated clicks, no reinstall on storage retry, ready and checking states, no deferred read and no new setup request on ordinary launch. Test the exit decision without terminating the test host.
- Extend [offline-test:138-179](../../../Scripts/offline-test#L138-L179) with normal activation after each damaged-copy refusal. Expect restored manifest bytes, completed units with both voices and only the positive control request. Keep the no-activation exit 4. Assert the distinct result for the held lock and both obstructions. They can all exit 3, so status alone is insufficient. Inspect the result case in [SynthesisProbe.swift:141-161](../../../Packages/CaptaloSpeech/Sources/CaptaloSpeechProbe/SynthesisProbe.swift#L141-L161). Use the existing harness and its controlled recorder. Run both voices at the six supported rates on the synthetic short case for the phase comparison. The probe checks generation only.

## Native acceptance and stop

On the authorized test host, compare launch to ready on first use and on reuse. Verify an early shortcut produces no deferred speech, then select new text and confirm the next press reads only that selection. Include the offline run. Inspect both styles, long messages, the real Voice button, login approval, shortcut conflicts and persisted settings. A person checks readable wrapping and the actual menu because image dimensions do not prove either. Never obstruct a real user's store. Use the isolated hosted test for that fault.

Run the master benchmark and full gate. Stop if storage and contention still coincide, an action targets the wrong repair, setup changes, a stale press speaks or offline repair fails. Accept this result before [phase 2](phase-2.md).
