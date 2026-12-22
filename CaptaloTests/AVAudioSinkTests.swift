import AVFoundation
import CaptaloCore
import Synchronization
import Testing
@testable import Captalo

/// Real engine and output device, silent audio (local only, like the other hosted app tests).
@MainActor
@Suite(.timeLimit(.minutes(1)), .serialized)
struct AVAudioSinkTests {
    private let silence = [Float](repeating: 0, count: 2_400)

    /// Leaves the engine as macOS did when a Bluetooth output disconnected
    /// (2026-12-22): the output unit refused a destroyed device and kept none.
    private func loseDevice(_ engine: AVAudioEngine) throws {
        engine.stop()
        let unit = try #require(engine.outputNode.audioUnit)
        var device = AudioDeviceID(999_999)
        let status = AudioUnitSetProperty(
            unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
            &device, UInt32(MemoryLayout<AudioDeviceID>.size)
        )
        try #require(status != noErr)
        #expect(throws: (any Error).self) { try engine.start() }
    }

    /// Schedules silence and waits until it has been played back.
    private func plays(on sink: AVAudioSink) async -> Bool {
        let (results, continuation) = AsyncStream.makeStream(of: Bool.self)
        if !sink.schedule(silence, sampleRate: 24_000, played: { continuation.yield(true) }) { continuation.yield(false) }
        // A device change on the test Mac can drop the buffer: fail, do not hang.
        let timeout = Task {
            try await Task.sleep(for: .seconds(5))
            continuation.yield(false)
        }
        defer { timeout.cancel() }
        for await result in results { return result }
        return false
    }

    @Test func healthyEngineIsKept() async {
        let sink = AVAudioSink()
        let engine = sink.engine
        #expect(await plays(on: sink))
        #expect(await plays(on: sink))
        #expect(sink.engine === engine)
    }

    @Test func readingAfterTheEngineLostItsDevicePlays() async throws {
        let sink = AVAudioSink()
        #expect(await plays(on: sink))
        try loseDevice(sink.engine)
        #expect(await plays(on: sink))
        #expect(await plays(on: sink))
    }

    /// Audio queued on the lost engine never completes, so the reading must be told to replay.
    @Test func rebuildWhileSchedulingReportsTheChangeOnce() async throws {
        let sink = AVAudioSink()
        let changes = Mutex(0)
        sink.setConfigurationChangeHandler { changes.withLock { $0 += 1 } }
        try loseDevice(sink.engine)
        #expect(await plays(on: sink))
        #expect(await plays(on: sink))
        #expect(changes.withLock { $0 } == 1)
    }

    @Test func configurationChangeRestoresAnEngineWithoutDevice() async throws {
        let sink = AVAudioSink()
        let changes = Mutex(0)
        sink.setConfigurationChangeHandler { changes.withLock { $0 += 1 } }
        #expect(await plays(on: sink))
        let lost = sink.engine
        try loseDevice(lost)
        NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: lost)
        #expect(sink.engine.isRunning)
        #expect(changes.withLock { $0 } == 1)
        // A notification that was already on its way must not disturb the new engine.
        sink.configurationChanged(of: lost)
        #expect(changes.withLock { $0 } == 1)
        #expect(await plays(on: sink))
    }

    /// The user-visible path: a reading that starts on a dead engine finishes.
    @Test func readingSessionFinishesOnAnEngineWithoutDevice() async throws {
        let sink = AVAudioSink()
        try loseDevice(sink.engine)
        let reading = ReadingSession(
            units: { TextPreparer.units(for: .text("First sentence here. Second sentence here.")) },
            synthesizer: SilentSynthesizer(), sink: sink, voice: "test", speed: 1
        )
        sink.setConfigurationChangeHandler { Task { await reading.deviceChanged() } }
        #expect(await reading.outcome() == .finished)
    }

    /// The first unit is audible when the engine dies; scheduling the second
    /// rebuilds it. The first must be replayed, or the reading never ends.
    @Test func audioQueuedOnTheLostEngineIsReplayed() async throws {
        let sink = AVAudioSink()
        let events = Mutex<[ReadingEvent]>([])
        let sentence = "This synthetic sentence is long enough to become a unit of its own in the reader. "
        let synthesizer = SilentSynthesizer(seconds: 1) { call in
            guard call == 2 else { return }
            await MainActor.run { do { try loseDevice(sink.engine) } catch { Issue.record(error) } }
        }
        let reading = ReadingSession(
            units: { TextPreparer.units(for: .text(String(repeating: sentence, count: 2))) },
            synthesizer: synthesizer, sink: sink, voice: "test", speed: 1,
            onEvent: { event in events.withLock { $0.append(event) } }
        )
        sink.setConfigurationChangeHandler { Task { await reading.deviceChanged() } }
        let watchdog = Task {
            try await Task.sleep(for: .seconds(15))
            await reading.stop()
        }
        defer { watchdog.cancel() }
        #expect(await reading.outcome() == .finished)
        let replays = events.withLock { $0.filter { if case .replayed = $0 { true } else { false } } }
        #expect(replays.count == 1)
    }
}

private actor SilentSynthesizer: Synthesizer {
    private let samples: Int
    private let beforeReturning: @Sendable (Int) async -> Void
    private var calls = 0

    init(seconds: Double = 0.2, beforeReturning: @escaping @Sendable (Int) async -> Void = { _ in }) {
        samples = Int(seconds * 24_000)
        self.beforeReturning = beforeReturning
    }

    func synthesize(_ text: String, voice: String, speed: Float) async throws -> SynthesizedAudio {
        calls += 1
        await beforeReturning(calls)
        return SynthesizedAudio(samples: [Float](repeating: 0, count: samples), sampleRate: 24_000)
    }
}
