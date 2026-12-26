import CaptaloCore
import Combine
import Foundation
import Synchronization
import Testing
@testable import Captalo

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CaptaloAppStateTests {
    private func withState(service: SpeechService = SpeechService(), _ body: @MainActor (CaptaloAppState) async throws -> Void) async throws {
        // KeyboardShortcuts seeds missing initial bindings in the host's standard
        // domain. Registration supplies the missing values for this process only.
        UserDefaults.standard.register(defaults: [
            "KeyboardShortcuts_readSelection": false,
            "KeyboardShortcuts_readRegion": false,
            "KeyboardShortcuts_stopReading": false,
        ])
        try await withSuite { defaults in
            let state = CaptaloAppState(defaults: defaults, speechService: service)
            try #require(state.defaults === defaults)
            try await body(state)
        }
    }

    @Test func onlyAnotherOwnerRequestsExit() async throws {
        try await withState { state in
            var exits = 0
            for result: VoiceInstallState in [.storageUnavailable, .bundleInvalid, .damaged, .failed, .installFailed(needBytes: 1), .ready] {
                state.apply(.state(result)) { exits += 1 }
                #expect(state.voiceState == result)
            }
            #expect(exits == 0)
            state.apply(.secondInstance) { exits += 1 }
            #expect(exits == 1)
        }
    }

    @Test func retryUsesTheCurrentVoiceState() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data().write(to: root)
        defer { try? FileManager.default.removeItem(at: root) }
        try await withState(service: SpeechService(store: .init(root: root))) { state in
            state.accessibilityPermissionGranted = true
            state.readShortcutSet = true
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            @MainActor func preparedState() async throws -> VoiceInstallState {
                while state.voiceState == .checking { try await Task.sleep(for: .milliseconds(10)) }
                return state.voiceState
            }
            state.prepareVoice()
            try #require(try await preparedState() == .storageUnavailable)
            #expect(PanelModel.make(state.panelInput).voice.repairLabel == "Retry")
            let retry = state.panelActions.repairVoice
            let requests = RequestCoordinator { _, _, _, finished in SilentTimedSession(finished: finished) }
            state.requests = requests
            await requests.play(text: "Silent sample.")
            let session = try #require(await requests.currentSession)
            retry()
            #expect(state.voiceState == .checking)
            #expect(!state.pressCanSpeak())
            retry()
            try #require(try await preparedState() == .storageUnavailable)
            #expect(opens == 2)
            #expect(await requests.currentSession == session)
            try FileManager.default.removeItem(at: root)
            var changes: [VoiceInstallState] = []
            let observation = state.$voiceState.dropFirst().sink { changes.append($0) }
            retry()
            retry()
            try #require(try await preparedState() == .ready)
            observation.cancel()
            #expect(changes == [.checking, .ready])
            #expect(await requests.currentSession == session)
            #expect(state.pressCanSpeak())
            #expect(opens == 2)
            retry()
            #expect(state.voiceState == .ready)
            state.voiceState = .damaged
            retry()
            #expect(state.voiceState == .damaged)
            state.reportVoiceError()
            state.panelActions.repairVoice()
            try #require(try await preparedState() == .ready)
            #expect(await requests.currentSession == nil)
            #expect(state.lastReadingError == nil)
        }
    }

    @Test func speedSnapsAndPersists() async throws {
        try await withState { state in
            state.setSpeed(1.32)
            #expect(state.speed == 1.35)
            #expect(state.readingSettings.current.speed == 1.35)
            let saved = ReadingPreferences.load(from: state.defaults, voices: state.speechService.voices)
            #expect(saved.speed == 1.35)
        }
    }

    @Test func unknownVoiceIsIgnored() async throws {
        try await withState { state in
            let voice = state.voice
            let stored = state.defaults.string(forKey: ReadingPreferences.voiceKey)
            state.setVoice("missing_voice")
            #expect(state.voice == voice)
            #expect(state.defaults.string(forKey: ReadingPreferences.voiceKey) == stored)
        }
    }

    @Test func bundledVoicePersists() async throws {
        try await withState { state in
            let voice = try #require(state.speechService.voices.last)
            state.setVoice(voice)
            #expect(state.voice == voice)
            #expect(state.defaults.string(forKey: ReadingPreferences.voiceKey) == voice)
        }
    }

    private let source = InputSource(pid: 0, bundleID: nil, focusedElement: nil)
    private let region = RegionSelection(displayID: 0, globalRect: .zero, localRect: .zero, pixelSize: .zero)

    private func deliver(_ outcome: CaptureOutcome, to state: CaptaloAppState) async {
        let token = await state.requests.beginInput(kind: .region, source: source)
        let result = await state.captureRegion(token, .selected(region)) { _, _ in outcome }
        #expect(result == outcome)
    }

    @Test func firstTimeoutGivesPassiveAdviceUntilRecovery() async throws {
        try await withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            let message = "A recent region took too long. Wait a moment, then draw it again."
            for count in 1...3 {
                await deliver(.failed(.ocrTimedOut), to: state)
                let model = PanelModel.make(state.panelInput)
                #expect(model.read.regionNotice == message)
                #expect(model.attention.contains(.read))
                #expect(state.ocrFailures.consecutive == count)
            }
            for outcome: CaptureOutcome in [.failed(.ocrBusy), .nothingSelected, .cancelled] {
                await deliver(outcome, to: state)
                #expect(state.regionFailureNotice == message)
                #expect(state.ocrFailures.consecutive == 3)
            }
            await deliver(.document([.paragraph("Recovered.")]), to: state)
            #expect(state.regionFailureNotice == nil)
            #expect(state.ocrFailures.consecutive == 0)
            await deliver(.failed(.ocrTimedOut), to: state)
            await deliver(.failed(.ocrFailed), to: state)
            #expect(state.regionFailureNotice == nil)
            await deliver(.failed(.ocrFailed), to: state)
            #expect(state.regionFailureNotice == "Recent region readings could not be recognized.")
            #expect(opens == 0)
        }
    }

    @Test func supersededRegionCannotChangeThePanel() async throws {
        try await withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            let old = await state.requests.beginInput(kind: .region, source: source)
            _ = state.requests.reserveStop()
            let trust = !state.accessibility.isProcessTrusted()
            state.accessibilityPermissionGranted = trust
            let result = await state.captureRegion(old, .escapeUnavailable) { _, _ in
                Issue.record("Capture after Esc failure")
                return .cancelled
            }
            #expect(result == .failed(.overlayUnavailable))
            #expect(state.accessibilityPermissionGranted == trust)
            #expect(state.ocrFailures == OcrFailureCounter())
            let timeout = await state.requests.beginInput(kind: .region, source: source)
            _ = state.requests.sampleTicket()
            state.recordRegionOutcome(.failed(.ocrTimedOut), for: timeout)
            state.recordRegionOutcome(.document([]), for: old)
            #expect(state.ocrFailures.lastCategory == .ocrTimedOut)
            await deliver(.document([.paragraph("New result.")]), to: state)
            state.recordRegionOutcome(.failed(.ocrTimedOut), for: timeout)
            let last = await state.requests.beginInput(kind: .region, source: source)
            state.requests.closeAdmission()
            state.recordRegionOutcome(.failed(.captureTimedOut), for: last)
            #expect(state.ocrFailures == OcrFailureCounter())
            #expect(opens == 0)
        }
    }

    @Test func onlyCurrentDenialRefreshesPermissionAndRequestsSetup() async throws {
        try await withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            state.readShortcutSet = false
            let trusted = state.accessibility.isProcessTrusted()
            state.accessibilityPermissionGranted = !trusted
            let old = await state.requests.beginInput(kind: .selection, source: source)
            let requests = state.requests
            let result = await state.captureSelection(old) { _ in
                _ = requests.reservePress()
                return .permissionMissing
            }
            #expect(result == .permissionMissing)
            #expect(state.accessibilityPermissionGranted == !trusted)
            #expect(opens == 0)
            let current = await requests.beginInput(kind: .selection, source: source)
            _ = await state.captureSelection(current) { _ in .permissionMissing }
            #expect(state.accessibilityPermissionGranted == trusted)
            #expect(opens == 1)
            state.requests.closeAdmission()
            state.accessibilityPermissionGranted = !trusted
            _ = await state.captureSelection(current) { _ in .permissionMissing }
            #expect(state.accessibilityPermissionGranted == !trusted)
            #expect(opens == 1)
        }
    }

    @Test func lateVoiceDeliveryAfterQuitIsIgnored() async throws {
        try await withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            _ = state.requests.reservePress()
            state.apply(.state(.ready))
            #expect(state.voiceState == .ready)
            opens = 0
            let queued = Task { @MainActor in
                state.requireSetup()
                state.apply(.state(.damaged))
                state.apply(.state(.failed))
                state.apply(.secondInstance) { opens += 1 }
                state.reportVoiceError()
            }
            state.requests.closeAdmission()
            await queued.value
            #expect(opens == 0)
            #expect(state.voiceState == .ready)
            #expect(state.lastReadingError == nil)
        }
    }

    @Test func overlayFailureOpensSetupAtOnce() async throws {
        try await withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            let token = await state.requests.beginInput(kind: .region, source: source)
            let result = await state.captureRegion(token, .escapeUnavailable) { _, _ in .cancelled }
            #expect(result == .failed(.overlayUnavailable))
            #expect(opens == 1)
            let notice = try #require(state.regionFailureNotice)
            #expect(notice.contains("Accessibility permission"))
            await deliver(.nothingSelected, to: state)
            #expect(state.regionFailureNotice == nil)
            await deliver(.failed(.captureTimedOut), to: state)
            #expect(opens == 2)
            #expect(state.regionFailureNotice?.contains("screenshot") == true)
        }
    }

    @Test func recognitionFailuresSurfaceAtThreshold() async throws {
        try await withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            let threshold = try #require(OcrFailureCounter.threshold(for: .ocrFailed))
            for _ in 1..<threshold {
                await deliver(.failed(.ocrFailed), to: state)
                #expect(state.regionFailureNotice == nil)
                #expect(opens == 0)
            }
            await deliver(.failed(.ocrFailed), to: state)
            let notice = try #require(state.regionFailureNotice)
            #expect(notice.contains("could not be recognized"))
            #expect(opens == 0)
        }
    }

    @Test func sampleUsesTheNameVoiceAndSpeedAtClick() async throws {
        try await withState { state in
            let sample = Mutex<(text: String, preferences: ReadingPreferences?)?>(nil)
            let requests = RequestCoordinator { _, content, settings, finished in
                sample.withLock { $0 = (content.plainText, settings) }
                return SilentTimedSession(finished: finished)
            }
            state.requests = requests
            state.voiceState = .ready
            state.setSpeed(0.85)
            state.panelActions.playSample("af_bella")
            state.setSpeed(1.35)
            state.setVoice("af_heart")
            while await requests.currentSession == nil { try await Task.sleep(for: .milliseconds(5)) }
            await requests.shutdown()
            let first = try #require(sample.withLock { $0 })
            #expect(first.text == "This is the af bella voice. Select text and press your shortcut to hear it.")
            #expect(first.preferences == ReadingPreferences(speed: 0.85, voice: "af_bella"))
            #expect(state.voice == "af_heart")
            #expect(state.speed == 1.35)
        }
    }

    @Test func acceptedCompletionsCannotOverwriteNewerResults() async throws {
        try await withState { state in
            let requests = RequestCoordinator { _, _, _, finished in EmptySession(finished: finished) }
            state.requests = requests
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            func complete() async throws -> SessionToken {
                await requests.play(text: "Sample.")
                while await requests.currentSession != nil { try await Task.sleep(for: .milliseconds(5)) }
                return try #require(requests.latestSession)
            }
            let old = try await complete()
            let success = try await complete()
            state.reportCompletion(.finished, for: success)
            state.reportCompletion(.voiceError, for: old)
            #expect(state.lastReadingError == nil)
            #expect(opens == 0)
            let failure = try await complete()
            state.reportCompletion(.voiceError, for: failure)
            state.reportCompletion(.finished, for: success)
            let empty = await requests.beginInput(kind: .selection, source: source)
            await requests.resolve(empty, .nothingSelected)
            #expect(state.lastReadingError != nil)
            #expect(opens == 1)
            state.reportCompletion(.finished, for: try await complete())
            #expect(state.lastReadingError == nil)
            let stopped = try await complete()
            let stop = requests.reserveStop()
            state.reportCompletion(.voiceError, for: stopped)
            await requests.stopReading(stop)
            #expect(state.lastReadingError == nil)
            #expect(opens == 1)
        }
    }

    @Test func voiceErrorRequestsSetup() async throws {
        try await withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            state.reportVoiceError()
            #expect(state.lastReadingError == "The last reading stopped because of a voice error.")
            #expect(opens == 1)
        }
    }

    @Test func setupEnvironmentMirrorsState() async throws {
        try await withState { state in
            state.voiceState = .ready
            state.accessibilityPermissionGranted = true
            state.screenRecordingGranted = false
            let first = state.setupEnvironment
            #expect(first.voice == .ready)
            #expect(first.accessibilityTrusted)
            #expect(!first.screenRecordingGranted)

            state.voiceState = .damaged
            state.accessibilityPermissionGranted = false
            state.screenRecordingGranted = true
            let changed = state.setupEnvironment
            #expect(changed.voice == .damaged)
            #expect(!changed.accessibilityTrusted)
            #expect(changed.screenRecordingGranted)
        }
    }

    @Test func panelShowsTheBuild() async throws {
        try await withState { state in
            let build = state.panelInput.build
            #expect(build != .unknown)
            #expect(build.detail.contains("Debug build"))
        }
    }
}
