import CaptaloCore
import CaptaloSpeech
import Foundation
import Synchronization

/// The app's speech: the bundled voice store, the Kokoro engine and one
/// AVAudioEngine sink shared by every reading (plan phase 3).
nonisolated final class SpeechService: Sendable {
    typealias PrepareResult = VoiceSetup.Result

    let store: ModelStore
    let manifest: ModelManifest?
    private let bundleModels: URL?
    private let setup: VoiceSetup?
    private let sink = AVAudioSink()
    private let current = CurrentReading()

    init(bundle: Bundle = .main, store: ModelStore = ModelStore()) {
        self.store = store
        manifest = bundle.url(forResource: "Models.manifest", withExtension: "json").flatMap { try? ModelManifest.load(from: $0) }
        bundleModels = bundle.resourceURL?.appendingPathComponent("Models", isDirectory: true)
        setup = manifest.map { VoiceSetup(store: store, manifest: $0) }
        let current = self.current
        sink.setConfigurationChangeHandler {
            guard let reading = current.value else { return }
            Task { await reading.deviceChanged() }
        }
    }

    var voices: [String] { manifest?.voices ?? [] }

    /// Takes the store's consumer lock, installs or repairs from the app bundle, starts the engine.
    func prepare() async -> PrepareResult {
        guard let setup, let bundleModels else { return .state(.bundleInvalid) }
        return await setup.prepare(bundleModels: bundleModels)
    }

    /// "Reinstall voice": the caller has stopped the current reading; end the
    /// engine and its lease, then repair from the bundle.
    func reinstall() async -> PrepareResult {
        guard let setup, let bundleModels else { return .state(.bundleInvalid) }
        return await setup.reinstall(bundleModels: bundleModels)
    }

    /// True while a reading owns the sink.
    var isReading: Bool { current.value != nil }

    /// A committed reading of captured text, with the voice and speed of this moment.
    func makeSession(
        content: ReadingContent, voice: String, speed: Float,
        finished: @escaping @Sendable () async -> Bool,
        onCompletion: @escaping @MainActor @Sendable (ReadingOutcome) -> Void
    ) -> PlaybackSession {
        guard let synthesizer = setup?.synthesizer else { return EmptySession(finished: finished) }
        return makeSession(content: content, voice: voice, speed: speed, synthesizer: synthesizer, sink: sink,
                           finished: finished, onCompletion: onCompletion)
    }

    func makeSession(
        content: ReadingContent, voice: String, speed: Float,
        synthesizer: any Synthesizer, sink: any AudioSink,
        finished: @escaping @Sendable () async -> Bool,
        onCompletion: @escaping @MainActor @Sendable (ReadingOutcome) -> Void
    ) -> ReadingPlaybackSession {
        let log = ReadingLogRecorder()
        let output = SessionOutput(sink)
        let reading = ReadingSession(
            units: { TextPreparer.units(for: content) },
            synthesizer: synthesizer, sink: output, voice: voice, speed: speed,
            onEvent: log.observe
        )
        current.replace(with: reading, output: output)
        return ReadingPlaybackSession(reading: reading, log: log, current: current, finished: finished, onCompletion: onCompletion)
    }

}

/// Each reading borrows the shared player until replacement or completion.
/// Serialize withdrawal with scheduling, including device-change replays.
nonisolated final class SessionOutput: AudioSink {
    private let sink: Mutex<(any AudioSink)?>

    init(_ sink: any AudioSink) { self.sink = Mutex(sink) }

    func schedule(_ samples: [Float], sampleRate: Int, played: @escaping @Sendable () -> Void) -> Bool {
        sink.withLock { $0?.schedule(samples, sampleRate: sampleRate, played: played) ?? false }
    }

    func stop() { sink.withLock { $0?.stop() } }

    func end(replaced: Bool) {
        sink.withLock {
            if replaced { $0?.stop() }
            $0 = nil
        }
    }
}

/// The reading that currently owns the sink (for device-change replay).
nonisolated final class CurrentReading: Sendable {
    private let slot = Mutex<(reading: ReadingSession, output: SessionOutput)?>(nil)

    var value: ReadingSession? { slot.withLock { $0?.reading } }

    /// The coordinator creates sessions in promotion order, before any async stop.
    func replace(with reading: ReadingSession, output: SessionOutput) {
        let old = slot.withLock { current in
            defer { current = (reading, output) }
            return current?.output
        }
        // A player operation can synchronously ask for the current reading.
        old?.end(replaced: true)
    }

    func clear(_ reading: ReadingSession) {
        guard let output = slot.withLock({ $0?.reading === reading ? $0?.output : nil }) else { return }
        output.end(replaced: false)
        slot.withLock { if $0?.reading === reading { $0 = nil } }
    }
}

/// Adapts a `ReadingSession` to the request coordinator's session handle.
nonisolated final class ReadingPlaybackSession: PlaybackSession {
    private let reading: ReadingSession
    private let log: ReadingLogRecorder
    private let current: CurrentReading
    private let finished: @Sendable () async -> Bool
    private let onCompletion: @MainActor @Sendable (ReadingOutcome) -> Void

    init(reading: ReadingSession, log: ReadingLogRecorder, current: CurrentReading,
         finished: @escaping @Sendable () async -> Bool, onCompletion: @escaping @MainActor @Sendable (ReadingOutcome) -> Void) {
        self.reading = reading
        self.log = log
        self.current = current
        self.finished = finished
        self.onCompletion = onCompletion
    }

    func start() async {
        await reading.start()
        Task { await reportOutcome() }
    }

    func reportOutcome() async {
        let outcome = await reading.outcome()
        PrivacyLog.record(log.event(outcome: outcome))
        current.clear(reading)
        guard outcome != .stopped, await finished() else { return }
        await onCompletion(outcome)
    }

    func stop() async {
        await reading.stop()
        current.clear(reading)
    }
}

/// A session with nothing to say (no voice bundle in this build).
nonisolated struct EmptySession: PlaybackSession {
    let finished: @Sendable () async -> Bool

    func start() async {
        let finished = finished
        Task { _ = await finished() }
    }

    func stop() async {}
}
