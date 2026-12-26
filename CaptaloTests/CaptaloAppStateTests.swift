import CaptaloCore
import Combine
import Foundation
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
            let requests = RequestCoordinator { _, _, finished in SilentTimedSession(finished: finished) }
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
            state.panelActions.repairVoice()
            try #require(try await preparedState() == .ready)
            #expect(await requests.currentSession == nil)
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

    @Test func overlayFailureOpensSetupAtOnce() async throws {
        try await withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            state.recordRegionOutcome(.failed(.overlayUnavailable))
            #expect(opens == 1)
            let notice = try #require(state.regionFailureNotice)
            #expect(notice.contains("Accessibility permission"))
        }
    }

    @Test func recognitionFailuresSurfaceAtThreshold() async throws {
        try await withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            let threshold = try #require(OcrFailureCounter.threshold(for: .ocrFailed))
            for _ in 1..<threshold {
                state.recordRegionOutcome(.failed(.ocrFailed))
                #expect(state.regionFailureNotice == nil)
                #expect(opens == 0)
            }
            state.recordRegionOutcome(.failed(.ocrFailed))
            let notice = try #require(state.regionFailureNotice)
            #expect(notice.contains("could not be recognized"))
            #expect(opens == 0)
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
