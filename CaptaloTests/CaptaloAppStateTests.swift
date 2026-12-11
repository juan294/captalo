import CaptaloCore
import Foundation
import Testing
@testable import Captalo

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CaptaloAppStateTests {
    private func withState(_ body: (CaptaloAppState) throws -> Void) throws {
        // KeyboardShortcuts seeds missing initial bindings in the host's standard
        // domain. Registration supplies the missing values for this process only.
        UserDefaults.standard.register(defaults: [
            "KeyboardShortcuts_readSelection": false,
            "KeyboardShortcuts_readRegion": false,
            "KeyboardShortcuts_stopReading": false,
        ])
        try withSuite { defaults in
            let state = CaptaloAppState(defaults: defaults)
            try #require(state.defaults === defaults)
            try body(state)
        }
    }

    @Test func speedSnapsAndPersists() throws {
        try withState { state in
            state.setSpeed(1.32)
            #expect(state.speed == 1.35)
            #expect(state.readingSettings.current.speed == 1.35)
            let saved = ReadingPreferences.load(from: state.defaults, voices: state.speechService.voices)
            #expect(saved.speed == 1.35)
        }
    }

    @Test func unknownVoiceIsIgnored() throws {
        try withState { state in
            let voice = state.voice
            let stored = state.defaults.string(forKey: ReadingPreferences.voiceKey)
            state.setVoice("missing_voice")
            #expect(state.voice == voice)
            #expect(state.defaults.string(forKey: ReadingPreferences.voiceKey) == stored)
        }
    }

    @Test func bundledVoicePersists() throws {
        try withState { state in
            let voice = try #require(state.speechService.voices.last)
            state.setVoice(voice)
            #expect(state.voice == voice)
            #expect(state.defaults.string(forKey: ReadingPreferences.voiceKey) == voice)
        }
    }

    @Test func overlayFailureOpensSetupAtOnce() throws {
        try withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            state.recordRegionOutcome(.failed(.overlayUnavailable))
            #expect(opens == 1)
            let notice = try #require(state.regionFailureNotice)
            #expect(notice.contains("Accessibility permission"))
        }
    }

    @Test func recognitionFailuresSurfaceAtThreshold() throws {
        try withState { state in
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

    @Test func voiceErrorRequestsSetup() throws {
        try withState { state in
            var opens = 0
            state.onSetupRequired = { opens += 1 }
            state.reportVoiceError()
            #expect(state.lastReadingError == "The last reading stopped because of a voice error.")
            #expect(opens == 1)
        }
    }

    @Test func setupEnvironmentMirrorsState() throws {
        try withState { state in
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

    @Test func panelShowsTheBuild() throws {
        try withState { state in
            let build = state.panelInput.build
            #expect(build != .unknown)
            #expect(build.detail.contains("Debug build"))
        }
    }
}
