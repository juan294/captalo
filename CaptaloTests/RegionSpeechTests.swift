import CaptaloCore
import CoreGraphics
import Foundation
import Synchronization
import Testing
@testable import Captalo

/// The image and Vision result are synthetic. Recording stops at the exact
/// strings requested by ReadingSession. Only silence goes to the test sink.
private nonisolated struct Page: RegionCapturer, DocumentRecognizer {
    let items: [TranscriptItem]

    func capture(_ selection: RegionSelection) async throws -> CGImage {
        let context = CGContext(data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        return try #require(context?.makeImage())
    }

    func recognize(_ image: CGImage) async throws -> [TranscriptItem] { items }
}

private actor RecordingSynthesizer: Synthesizer {
    private(set) var inputs: [String] = []

    func synthesize(_ text: String, voice: String, speed: Float) async throws -> SynthesizedAudio {
        inputs.append(text)
        return SynthesizedAudio(samples: [0], sampleRate: 24_000)
    }
}

private nonisolated struct FailingSynthesizer: Synthesizer {
    func synthesize(_ text: String, voice: String, speed: Float) async throws -> SynthesizedAudio {
        throw CocoaError(.fileReadUnknown)
    }
}

private nonisolated struct SilentSink: AudioSink {
    func schedule(_ samples: [Float], sampleRate: Int, played: @escaping @Sendable () -> Void) -> Bool {
        played()
        return true
    }

    func stop() {}
}

private nonisolated final class SharedSink: AudioSink {
    let pending = Mutex<[@Sendable () -> Void]>([])

    func schedule(_ samples: [Float], sampleRate: Int, played: @escaping @Sendable () -> Void) -> Bool {
        pending.withLock { $0.append(played) }
        return true
    }

    func stop() { pending.withLock { $0.removeAll() } }
}

private nonisolated struct HoldStop: PlaybackSession {
    let handle: any PlaybackSession
    let entered: AsyncStream<Void>.Continuation
    let resume: AsyncStream<Void>

    func start() async { await handle.start() }
    func stop() async {
        entered.finish()
        for await _ in resume {}
        await handle.stop()
    }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct PlaybackOwnershipTests {
    @Test func aLateDeviceReplayCannotTouchTheNextOutput() {
        let sink = SharedSink()
        let old = SessionOutput(sink)
        old.end(replaced: false)
        let next = SessionOutput(sink)
        let accepted = next.schedule([0], sampleRate: 24_000, played: {})
        #expect(accepted)
        old.stop()
        let stale = old.schedule([0], sampleRate: 24_000, played: {})
        #expect(!stale)
        #expect(sink.pending.withLock { $0.count } == 1)
        next.end(replaced: true)
        #expect(sink.pending.withLock { $0.isEmpty })
    }

    @Test func lateStopCannotSilenceTheReplacement() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let service = SpeechService(store: .init(root: root))
        defer { try? FileManager.default.removeItem(at: root) }
        let synth = RecordingSynthesizer()
        let sink = SharedSink()
        let entered = AsyncStream<Void>.makeStream()
        let resume = AsyncStream<Void>.makeStream()
        let coordinator = RequestCoordinator { _, content, _, finished in
            let handle = service.makeSession(content: content, voice: "af_heart", speed: 1, synthesizer: synth,
                                             sink: sink, finished: finished, onCompletion: { outcome in
                                                 #expect(outcome == .finished)
                                             })
            if content == .text("First.") {
                return HoldStop(handle: handle, entered: entered.continuation, resume: resume.stream)
            }
            return handle
        }
        await coordinator.play(text: "First.")
        while sink.pending.withLock({ $0.isEmpty }) { try await Task.sleep(for: .milliseconds(5)) }
        let replacing = Task { await coordinator.play(text: "Middle.") }
        for await _ in entered.stream {}
        await coordinator.play(text: "Last.")
        while await synth.inputs.count < 2 || sink.pending.withLock({ $0.isEmpty }) { try await Task.sleep(for: .milliseconds(5)) }
        resume.continuation.finish()
        await replacing.value
        #expect(await synth.inputs == ["First.", "Last."])
        let buffers = sink.pending.withLock { $0 }
        #expect(buffers.count == 1)
        buffers.forEach { $0() }
        if buffers.count == 1 {
            while await coordinator.currentSession != nil { try await Task.sleep(for: .milliseconds(5)) }
        }
        await coordinator.shutdown()
    }

    @Test(arguments: [false, true])
    func onlyAnAcceptedSessionReportsAVoiceError(accepted: Bool) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let service = SpeechService(store: .init(root: root))
        defer { try? FileManager.default.removeItem(at: root) }
        let events = Mutex<[String]>([])
        let handle = service.makeSession(content: .text("Old sample."), voice: "af_heart", speed: 1,
                                         synthesizer: FailingSynthesizer(), sink: SilentSink(), finished: {
                                             events.withLock { $0.append("checked") }
                                             return accepted
                                         }, onCompletion: { outcome in events.withLock { $0.append(outcome.rawValue) } })
        await handle.reportOutcome()
        #expect(events.withLock { $0 } == (accepted ? ["checked", "voiceError"] : ["checked"]))
    }

}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct RegionSpeechTests {
    private func check(_ items: [TranscriptItem], _ expected: [String]) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let service = SpeechService(store: .init(root: root))
        defer { try? FileManager.default.removeItem(at: root) }
        let synth = RecordingSynthesizer()
        let requests = RequestCoordinator { _, content, _, finished in
            service.makeSession(content: content, voice: "af_heart", speed: 1, synthesizer: synth, sink: SilentSink(),
                                finished: finished, onCompletion: { outcome in #expect(outcome == .finished) })
        }
        let page = Page(items: items.reversed())
        let reader = RegionReader(capturer: page, recognizer: page, isCurrent: { requests.isCurrent($0) })
        let region = RegionSelection(displayID: 0, globalRect: .zero, localRect: .zero, pixelSize: CGSize(width: 8, height: 8))
        let source = InputSource(pid: 0, bundleID: nil, focusedElement: nil)
        await requests.submit(requests.reservePress(), kind: .region, source: source) { token in
            await reader.read(token, region)
        }
        await requests.waitForIdle()
        while await requests.currentSession != nil { try await Task.sleep(for: .milliseconds(5)) }
        let received = await synth.inputs
        #expect(received == expected)
    }

    private func line(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat = 0.05) -> TranscriptItem {
        TranscriptItem(.paragraph(text), bounds: CGRect(x: x, y: y, width: width, height: height))
    }

    @Test func headingsAndMargins() async throws {
        try await check([
            line("Journal", 0.047, 0.031, 0.074, 0.018), line("Page", 0.853, 0.029, 0.071, 0.019),
            line("North", 0.045, 0.115, 0.410), line("West", 0.045, 0.294, 0.408),
            line("South", 0.516, 0.115, 0.410), line("East", 0.514, 0.295, 0.401),
            line("Printed", 0.413, 0.939, 0.134, 0.018),
        ], ["Journal", "Page", "North", "West", "South", "East", "Printed"])
        try await check([
            line("Left", 0.044, 0.079, 0.411), line("More", 0.046, 0.229, 0.401), line("Right", 0.515, 0.079, 0.411),
            line("Crossing", 0.377, 0.445, 0.220), line("Below", 0.046, 0.531, 0.409), line("End", 0.516, 0.530, 0.404),
        ], ["Left", "More", "Right", "Crossing", "Below", "End"])
    }

    @Test func sidebarAndTable() async throws {
        try await check([
            line("Map", 0.033, 0.082, 0.109), line("Contact", 0.033, 0.298, 0.096),
            line("Body", 0.267, 0.064, 0.633, 0.081), line("More", 0.267, 0.223, 0.639, 0.077),
        ], ["Map", "Contact", "Body", "More"])
        let first = "The market opens early so everyone can buy fresh fish before the first ferry leaves."
        let second = "The last boat will leave the island at seven in the evening with the mail."
        try await check([
            line("Route", 0.045, 0.074, 0.083), line("Schedule", 0.234, 0.074, 0.111),
            line("North", 0.046, 0.173, 0.090), line("Leaves the pier at noon.", 0.233, 0.173, 0.324),
            line("South", 0.045, 0.274, 0.079), line("Returns at six in the evening.", 0.234, 0.274, 0.302),
            line(first, 0.634, 0.071, 0.310), line(second, 0.634, 0.314, 0.314),
        ], ["Route, Schedule", "North, Leaves the pier at noon.", "South, Returns at six in the evening.", first, second])
    }

    @Test func pairedQuestions() async throws {
        var rows = ["one", "two", "three"].map { hour in
            ["Will we be able to buy a ticket at the main ferry gate at \(hour) today?",
             "You can buy a ticket from the crew at the gate at \(hour) this afternoon."]
        }
        let expected = rows.map { $0[0] + ", " + $0[1] }
        let bounds = CGRect(x: 0.11, y: 0.06, width: 0.80, height: 0.57)
        try await check([TranscriptItem(.table(rows), bounds: bounds)], expected)
        rows[1][0] = "Will we be able to buy a ticket at the main ferry gate at two"
        try await check([TranscriptItem(.table(rows), bounds: bounds),
                         line(rows[1][0], 0.039, 0.304, 0.349, 0.062),
                         line("today?", 0.041, 0.364, 0.036, 0.023)], expected)
    }
}
