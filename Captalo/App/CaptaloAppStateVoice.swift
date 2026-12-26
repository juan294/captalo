import AppKit
import CaptaloCore
import CaptaloSpeech
import Foundation

extension CaptaloAppState {
    /// Installs the bundled voice (or repairs it) and starts the engine.
    func prepareVoice() {
        voiceState = .checking
        let service = speechService
        Task { apply(await service.prepare()) }
    }

    /// A second click can arrive after the panel has changed.
    func repairVoice(for displayedState: VoiceInstallState) {
        guard !requests.isShutDown, displayedState == voiceState else { return }
        switch voiceState {
        case .storageUnavailable: prepareVoice()
        case .damaged, .failed, .installFailed: reinstallVoice()
        case .checking, .ready, .bundleInvalid: break
        }
    }

    /// Release a playing reading's lease before reinstalling.
    private func reinstallVoice() {
        let wasReading = speechService.isReading
        voiceState = .checking
        let service = speechService
        let requests = self.requests
        let stopping = requests.reserveSessionStop()
        Task {
            await requests.stopSession(stopping)
            if wasReading, requests.latestSession == nil { reportVoiceError() }
            apply(await service.reinstall())
        }
    }

    func apply(_ result: SpeechService.PrepareResult, terminate: () -> Void = { NSApplication.shared.terminate(nil) }) {
        guard !requests.isShutDown else { return }
        switch result {
        case .secondInstance:
            // Another Cáptalo owns the voice store; this instance exits and the first keeps running.
            terminate()
        case let .state(state):
            if state == .ready, requests.latestSession == nil { lastReadingError = nil }
            voiceState = state
            requireSetup()
        }
    }

    /// The main actor can receive an accepted result after a newer reading.
    func reportCompletion(_ outcome: ReadingOutcome, for token: SessionToken) {
        guard requests.latestSession == token else { return }
        switch outcome {
        case .voiceError: reportVoiceError()
        case .finished:
            if lastReadingError != nil { lastReadingError = nil }
        case .stopped: break
        }
    }

    func reportVoiceError() {
        guard !requests.isShutDown else { return }
        lastReadingError = "The last reading stopped because of a voice error."
        onSetupRequired?()
    }

    @discardableResult
    func setVoice(_ name: String) -> Bool {
        guard speechService.voices.contains(name) else { return false }
        if voice != name { voice = name }
        return true
    }

    /// Reads a short sample in `name` as a normal reading (it replaces any reading).
    func playSample(_ name: String) {
        guard voiceState == .ready, !requests.isShutDown, setVoice(name) else { return }
        let requests = self.requests
        let ticket = requests.sampleTicket(preferences: readingSettings.current)
        let spokenName = name.replacingOccurrences(of: "_", with: " ")
        Task { await requests.play(text: "This is the \(spokenName) voice. Select text and press your shortcut to hear it.", ticket: ticket) }
    }
}
