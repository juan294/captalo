# Make local reading reliable from launch through idle

**26 December 2026 · Proposed for approval · Cáptalo for macOS · No implementation yet**

Start with [voice startup and recovery](2026-12-26-reader-performance-and-offline-reliability-phases/phase-1.md). A storage error can make Cáptalo quit. A press can be ignored while the panel says **Ready**. Both fixes use the voice state already read by the panel. Next, [explain the first OCR timeout](2026-12-26-reader-performance-and-offline-reliability-phases/phase-2.md) without taking focus. Start local preparation without changing the 1.0.2 candidate. Pre-release acceptance needs a separate authorized test Mac.

A press must act on its intended source. A newer press supersedes pending capture. During a read request, keep playback until a valid replacement or a recognized stop gesture. Repair and Quit retain their separate stop behavior. A late result must never start speech, clear a newer error or reopen the panel. Setup and recovery must work from the installed bundle with the network disconnected.

## Implementation order

| Order | User-visible result | Entry and decision |
| --- | --- | --- |
| [1. Voice startup](2026-12-26-reader-performance-and-offline-reliability-phases/phase-1.md) | Access errors give a working Retry. Read shows Preparing until it can accept input. | Start in an isolated worktree after implementation approval. Prove real lock contention still exits. |
| [2. First region timeout](2026-12-26-reader-performance-and-offline-reliability-phases/phase-2.md) | Read explains the delay on inspection. The next successful region clears the message. | After 1. Prove the latest press owns the message and prior playback survives. Measure time to overlay. |
| [3. Stop in Preview](2026-12-26-reader-performance-and-offline-reliability-phases/phase-3.md) | Read with nothing readable selected stops the current reading in Preview. | After 2 **and after 1.0.2 ships**. Keep the 150 ms installed test and the Rex wait. |
| [4. Page order](2026-12-26-reader-performance-and-offline-reliability-phases/phase-4.md) | Headings, sidebars and tables are spoken in the intended order on the specified pages. | After 3. Retain the five original probes, the prose repair and passing layouts on macOS 26 and 27. |
| [5. Idle speech memory](2026-12-26-reader-performance-and-offline-reliability-phases/phase-5.md) | After ten idle minutes, release the engine only if it saves memory and speech resumes within budget. | After 4. A controlled trial with a stop rule on both Macs. Leave the engine loaded if the gate fails. |
| [6. Download](2026-12-26-reader-performance-and-offline-reliability-phases/phase-6.md) | Readers can open the verified DMG directly or inspect the notes. | Optional README change at the first accepted phase boundary after the asset is verified. It can precede 3. No reader change depends on it. |

Phases 3–5 implement the [approved 22 December work](2026-12-22-reader-known-issues.md) once, in its original order. Its release boundary and owner decisions stand. Keep each accepted repair even if a later trial fails. Execute in sequence with one integration owner.

## What the evidence changes

The [audit](../research/2026-12-26-reader-performance-and-offline-reliability.md) and [assessment](../research/2026-12-26-reader-performance-and-offline-reliability-assessment.md) separate local probes, prior installed runs and untested behavior. Cáptalo is a native app. The distribution path is GitHub. There is no application database, deployed app server or web reader to tune. Keep both voices bundled, all capture and speech local, and all input transient. No new service, storage location, retry queue, telemetry, cached text, permissions, fallback, model change or CI work. [2026-12-26-reader-performance-and-offline-reliability.md:18-38](../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L18-L38)

| Evidence and review | Decision and boundary |
| --- | --- |
| A1–A2, R1–R2, ADV-1, ADV-7 | Fix ownership classification and startup feedback together. Preserve launch policy, real shortcut errors and Stop. [2026-12-26-reader-performance-and-offline-reliability.md:40-57](../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L40-L57) |
| A3, R6, ADV-2–3 | One native region took 10,377 ms and timed out. The next two took 325 and 309 ms. Explain that failure. Measure the unclocked lookup before considering any change to source identity. [2026-12-26-reader-performance-and-offline-reliability.md:75-84](../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L75-L84) |
| A4, R3–R5, ADV-7–8 | Limit the stop rule to selection. Keep the Copy wait, ownership checks and the 8 MiB limit. One blocking provider exceeded 150 ms. Preserve the refusal path and test delayed focus and independent clipboard changes. [2026-12-26-reader-performance-and-offline-reliability.md:59-73](../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L59-L73) |
| A4, R7, ADV-6 | Only 5 of 12 stress pages matched. Median ordering cost was under 0.1 ms. Fix content order. A rewrite for speed has no measured benefit here. [2026-12-26-reader-performance-and-offline-reliability.md:86-95](../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L86-L95) |
| A5, R8–R10, ADV-5 | Eligible long text already exceeded 10× to first unit. The 1,037 vs 271 ms medians were simulated delivery. Even the warm value exceeds the 207 ms needed for 5× there. Keep the iterator, CPU route, validation and lazy lexicon. Measure real onset in 5 before considering work at launch. [2026-12-26-reader-performance-and-offline-reliability.md:99-142](../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L99-L142) |
| A4–A5, R11, ADV-4–5 | Stop returned about 15 MiB after short use and 503 MiB after long use in the probe. Compare with remaining loaded over the full ten minutes. Require safe retry after failed wake and a timer after input with no session. [2026-12-26-reader-performance-and-offline-reliability.md:144-157](../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L144-L157) |
| A6, ADV-6 | A partial beta transfer resumed. Recheck the real release. A direct link saves navigation. No claim of smaller bytes, guaranteed browser resume or offline first download. [2026-12-26-reader-performance-and-offline-reliability.md:28-38](../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L28-L38) |

All eight audit dispositions carry forward from [2026-12-26-reader-performance-and-offline-reliability-assessment.md:75-88](../../docs/research/2026-12-26-reader-performance-and-offline-reliability-assessment.md#L75-L88). No measured 5× gain to a full reading. Count wrong, missing, late and timed-out reads alongside successes. Never use a faster subset as the result.

## How to execute and accept a phase

1. The integration owner checks the actual checkout, local and remote refs, candidate, release evidence and owner edits. Preserve this plan and both local research files before making a worktree. Untracked files do not follow a branch. Keep them available from the primary checkout until recorded. Use one isolated local worktree with its own build output, based on the verified software tip. Carry accepted changes forward there. Keep the 1.0.2 build 9 checkout, installed app and evidence intact. Reconcile with current `develop` before local integration once the candidate has shipped or the owner has taken it out of release use. Retirement alone does not lift the December release gate.
2. Start with the phase's failing test and its passing neighbor. Save the first failure. Change only the named behavior. Run the focused checks, independent review, repair, `codex-simplify` and verification in that order. Temporarily reverse the key condition in the disposable working copy and confirm the new test catches it. Restore the reviewed change and rerun. Keep no test switch in the product.
3. Run focused commands one at a time, then `make verify` on the exact clean phase tip and again on the final integrated candidate. Record SHA, dirty state, toolchain, hardware, OS, inputs, failures, coverage and results. Require all 19 current policy checks to pass, including both unsigned builds, hosted Debug app tests, package suites, probes, script checks and audits. Extend existing suites. A new required verification step belongs in the policy in the same commit. Preserve the first failure even after a pass. [policy.json:9-153](../../.rpi/policy.json#L9-L153), [Makefile:76-116](../../Makefile#L76-L116), [Makefile:121-132](../../Makefile#L121-L132), [Makefile:142-150](../../Makefile#L142-L150)
4. Local preparation can complete the automated checks. Native acceptance remains open until the integration owner tests an authorized installed build. Before 1.0.2 ships, use a separate authorized Mac with an isolated user for fresh setup. Never replace the candidate at `/Applications/Captalo.app`. If a separate host is unavailable, defer installed acceptance and the next dependent phase. [AGENTS.md:33-35](../../AGENTS.md#L33-L35) Use synthetic input and the same binary for paired conditions. The phase 5 no-unload comparison explicitly uses two builds. Record both SHAs, bundle digests, model hashes, compiler and build settings and verify the code difference is confined to the trial. Record counts, raw times in ms, median and worst, including failures as failures. Stop on any new wrong speech, stale selection, missing content, lost clipboard update, unexplained silence, invalid grant or privacy regression. Missing hardware or authority leaves the corresponding claim open. An unsigned build or a simulator cannot close an installed requirement.
5. Keep evidence in ignored `.local/` or `.rpi/local/`. Record task-owned directories, processes and teardown before allocation. Only use isolated defaults and disposable model copies for fault injection. Preserve user caches, settings, grants and shared stores. Follow [resource-lifecycle.md:3-17](../../docs/development/resource-lifecycle.md#L3-L17). Only the integration owner may perform a separately authorized install. No desktop recording, permission or network changes, publication or release follows from plan approval.
6. Record the disposition, checks, unresolved risks and exact base and tip in the phase record. Stop for acceptance before starting the next phase unless the owner explicitly authorizes continuation. If a change fails its gate, leave it out of the accepted tip and retain the failing example. No push, PR, tag or hosted action.

Use the project developer directory for this shell only. Run the following in the isolated worktree. The opt-in benchmark is a comparison at the first speech-dependent change and again at phase 5. It is separate from the mandatory suite.

```sh
export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
git status --short --branch
git rev-parse HEAD
CAPTALO_PREPARATION_BENCHMARK=1 swift test --package-path Packages/CaptaloCore -c release --filter PlainTextPreparationBenchmark
make verify
```

Compare the existing paired reference and full emitted bytes. Keep at least 10× to the first unit for the 20,002-byte and 675,000-byte eligible workloads, over 1× for two passes and drain on the fixture, and first-unit controls within old time + max(10% of old time, 0.05 ms). Preserve markup, Unicode, lists and the trailing tab. [TextPreparerTests.swift:163-185](../../Packages/CaptaloCore/Tests/CaptaloCoreTests/TextPreparerTests.swift#L163-L185), [TextPreparerTests.swift:218-255](../../Packages/CaptaloCore/Tests/CaptaloCoreTests/TextPreparerTests.swift#L218-L255)

### Native comparison shared by the reader phases

Use an authorized test Mac with visible synthetic text, a local PDF and a synthetic image. Repeat the affected path online, disconnected before launch and with connectivity lost during a reading. Test a source still waiting for remote content separately. Cáptalo can read only what the app or screen makes available. Check both voices and speed extremes, a permission denied then restored, a changed source during lookup, rapid replacement, Stop and Quit. Compare clipboard and foreground app before and after against a run without the shortcut. Include a delayed writer and reject any replay of clipboard history. No automatic retry on reconnect. Keep content-free outcomes, counts and timings only.

For the 150 ms and 1,500 ms gates, time the actual key event and the first or last speech sample on the same host clock. Use the existing private CoreAudio tap on the verified Cáptalo PID. Require valid host timestamps, a positive control on the current route, a −40 dBFS threshold and continuing callbacks through the silence window. A gap invalidates the observation. Retain the failed trial and repeat it. Check the original route, volume and mute state without changing them. Release the tap and verify teardown. This measures process output. It does not measure speaker latency or prove pronunciation. [2026-11-22-native-capture-matrix.md:42-46](../../docs/research/2026-11-22-native-capture-matrix.md#L42-L46), `.local/native-six-audio/README.md:1-5`

Treat setup, capture, synthesis and scheduling spans as diagnostic. Log durations are aggregated and truncated. Do not combine them into a synthetic end-to-end time. Record an unavailable internal boundary as such. Avoid production tracing. [PrivacyLog.swift:19-38](../../Packages/CaptaloCore/Sources/CaptaloCore/Logging/PrivacyLog.swift#L19-L38), [PrivacyLog.swift:70-88](../../Packages/CaptaloCore/Sources/CaptaloCore/Logging/PrivacyLog.swift#L70-L88), [ReadingLogRecorder.swift:9-19](../../Packages/CaptaloCore/Sources/CaptaloCore/Logging/ReadingLogRecorder.swift#L9-L19), [ReadingLogRecorder.swift:31-51](../../Packages/CaptaloCore/Sources/CaptaloCore/Logging/ReadingLogRecorder.swift#L31-L51)

Use physical macOS 26 and 27 for compatibility at the first affected step. Hardware, actual permissions, menu visibility, Bluetooth routing and audible output need a real session. Automate controls where available. A person checks clipping, audible words and focus where a probe cannot. The previous evidence has narrower coverage. [2026-12-26-reader-performance-and-offline-reliability.md:159-186](../../docs/research/2026-12-26-reader-performance-and-offline-reliability.md#L159-L186)

## Consumer sweep

Queried the local Cáptalo graph for orientation, then checked the source at the recorded tip. The graph returned a truncated set. Repeat the tracked-file searches below at implementation time. The phase files give the source lines, failure branches and tests for each group. Check new matches before editing.

<details>
<summary>Search commands used for the six groups</summary>

```sh
git grep -nIE 'VoiceInstallState|VoiceSetup|consumerLockURL|secondInstance|\.repairLabel|\.statusText|prepareVoice\(|reinstallVoice\(|apply\(_ result|repairVoice|\.canSpeak\b|\.voiceState\b|voiceState =' -- Captalo CaptaloTests Packages Scripts Fixtures Makefile .rpi/policy.json README.md .github/workflows
git grep -nIE 'PanelModel|PanelInput|PanelFixture|PanelScenario|\.shortcutNotice|regionNotice|regionFailureNotice|OcrFailureCounter|recordRegionOutcome|ocrFailures|ocrTimedOut|ocrBusy|captureTimedOut|PressGate|SetupState' -- Captalo CaptaloTests Packages Scripts Fixtures Makefile .rpi/policy.json README.md .github/workflows
git grep -nIE 'RequestCoordinator|\.resolve\(|\.submit\(|\.reservePress\(|\.reserveStop\(|\.stopSession\(|\.sessionFinished\(|\.sampleTicket\(|\.shutdown\(|\.noText\b|\.nothingSelected\b|\.stopReading\(|\.playSample\(|\.play\(text:' -- Captalo CaptaloTests Packages Scripts Fixtures Makefile .rpi/policy.json README.md .github/workflows
git grep -nIE 'ReadingSession|KokoroSynthesizer|SpeechService|ReadingPlaybackSession|makeSession\(|VoiceInstallState|lastReadingError|voiceError|\.synthesizer|\.prepare\(bundleModels|\.start\(validatedDirectory|\.reinstall\(bundleModels' -- Captalo CaptaloTests Packages Scripts Fixtures Makefile .rpi/policy.json README.md .github/workflows
git grep -nIE 'DocumentTranscript|TranscriptItem|VisionRecognizer|RegionReader|ocr-(two-column|terms|open-table|questions|table|probe)|captalo-ocr-probe' -- Captalo CaptaloTests Packages Scripts Fixtures Makefile .rpi/policy.json README.md .github/workflows
git grep -nIE 'panel-render|panel-fixture|panel-probe|README\.md|releases/(download|tag)|Captalo-.*dmg|--no-activate|captalo-speech-probe|--voices|Voice ready|Reinstall voice|Preparing local voice|Needs setup' -- Captalo CaptaloTests Packages Scripts Fixtures Makefile .rpi/policy.json README.md .github/workflows
```

</details>

| Shared boundary | Producers, consumers and disposition |
| --- | --- |
| Voice ownership, launch and hotkeys | 1 follows the filesystem lock through setup, service, launch, app state, panel action, both shortcut gates, preferences and speech probe. 5 reuses the same setup and validates wake, samples and repair. Keep existing store format, persisted voice and speed, login and shortcut defaults. |
| Panel state and fixtures | 1, 2 and 5 update the live inputs, pure model and affected views. Exercise the Debug renderer, independent Python inventory and its tests on every fixture change. 2 owns the region counter's presentation, including late permission callbacks. |
| Press order, capture and shutdown | 2 guards pending region results and Quit. 3 covers both direct resolution and submitted capture, Copy, privacy logs and the silent capture probe. 5 joins lookup, promotion, samples, sink ownership, completion, Stop, repair and Quit. Probe mode must remain silent. |
| Engine and stream | 1 and 5 cover the speech probe and real app separately. The text preparer, synthesis gate, device replay and audio sink stay on their current path. Verify stream equivalence, cancellation and output at the real readers. |
| Vision and document blocks | 4 covers Vision, the transcript, both region and CLI readers, the generator, fixtures, probe script, session input and prepared stream. 2 keeps the OCR worker and deadlines intact. |
| Distribution and automation | 6 covers the README, release metadata and evidence consumers. Build, version scripts and workflows stay unchanged. Script path matches unrelated to app resolution, historical documents, generated output, upstream assets and the inherited landing page do not consume the changed state. |

## Stuck states and recovery

| What the user encounters | Safe outcome and proof of recovery |
| --- | --- |
| Voice preparing or missing setup | 1 shows what is pending or missing. No deferred read. After setup, a fresh press reads the current selection. |
| Store blocked or already owned | 1 keeps the rightful owner. Only real contention exits. Retry while still blocked. Restore access in the fixture, double-click Retry and prove one preparation succeeds. |
| Timed-out or busy region, blocked screenshot or missing permission | 2 preserves playback. Inspect Read, wait and redraw. Restore access for a blocked capture. A fresh document clears the notice. Cancel and old callbacks cannot erase it. |
| Empty or uncertain selection, delayed Copy or source offline | 3 stops only on the specified evidence. Otherwise preserve current speech and the latest clipboard. Select available text and press again, or use Stop. |
| Wrong or ambiguous page order | 4 rejects regressions. For genuinely ambiguous rows select a smaller section. Verify the section and the next normal page. |
| Engine asleep, restarting, failed or interrupted | 5 joins one restart, honors Stop, exposes retry and repair, and clears the error only on confirmed recovery. Verify idle eligibility again even after empty input. |
| Network loss during acquisition | 6 keeps the release page available as a reference. Resume only the identical object or start a fresh verified transfer. Installed reading needs no download. |

## Handoff

The lead prepared this plan in `/Users/juan/code/captalo` on `develop`. Base and code tip were `162522444d1dfc74ac6d351e7869f67c5fd406b8`, 1.0.2 build 9, eight commits ahead of `origin/develop` at `c18732d31deaeb1d37a4a3a5792fb473b7c71a22`. The 26 December remote check returned no `v1.0.2` tag. Recheck actual publication before phase 3. The optional `.rpi/project/rpi-plan.md` was absent. No override applied.

Two independent read-only checks each had one slot, four minutes, no owned files, no builds, services or external actions, and ended with source findings. The panel and delivery review identified the fixed render inventory and unverified final URL. The speech review identified the lookup gap, sample ordering, no-session timer and stale error paths. Those checks informed 1, 2, 5 and 6. The lead checked the consumers against source.

A separate adversarial reviewer used one slot for up to four minutes to challenge the full draft against the checkout and accepted scope. The assignment ended with ten findings and no edits, builds, tests, network or services. The lead checked and resolved them as follows.

| Finding | Disposition |
| --- | --- |
| PLAN-1 | Protected the fixed install. Distinguished local preparation from native acceptance and named both builds for the idle comparison. |
| PLAN-2, PLAN-7 | Added retirement before start, pending repair failure and reordered sample tests to phase 5. |
| PLAN-3 | Extended the delivery check to selection permission updates and closed-app callbacks. Stop stays immediate. Quit awaits cleanup. |
| PLAN-4, PLAN-8 | Corrected research links, made the timeout copy accurate after subsequent busy input and kept the capture log generic. |
| PLAN-5, PLAN-9 | Specified an isolated asynchronous host and a separate app-level test of speech input. Kept Vision checks independent and required complete layout results. |
| PLAN-6 | Defined output timing, missing-sample handling, the warm comparator, trial cost and the proposed rule for distinguishing savings from drift. |
| PLAN-10 | Made the download edit independent of the trial. A verified full file can be linked even if resume fails. |

Document verification covered the master and six phase files. All 213 links resolved locally, including 184 line ranges. The twelve page names and marker sequences matched the retained fixture definitions and results. The twelve named Make targets exist. The table, shell syntax and whitespace checks passed after correcting three relative links, citation endpoints and the validation script’s parsing of the retained indentation. These checks cover the documents only.

Only planning is authorized here. No product gate ran, no app was installed, and no new service, worktree or model store was allocated. Existing release findings and approvals remain scoped to their original release. The next action is owner approval of this scope and authorization to implement phase 1 locally.
