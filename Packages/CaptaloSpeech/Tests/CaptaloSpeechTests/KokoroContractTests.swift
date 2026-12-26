import CaptaloCore
import CoreML
import FluidAudio
import Foundation
import Testing
@testable import CaptaloSpeech

/// Contract probe against the real Kokoro frontend and engine (plan phase 3):
/// needs the verified voice files in .local/models (make fetch-models).
@Suite(.serialized) struct KokoroContractTests {
    static let repository = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static let models = repository.appendingPathComponent(".local/models")
    static let manifestURL = repository.appendingPathComponent("Models.manifest.json")
    /// The app's slowest and fastest speeds.
    static let speeds: [Float] = [0.75, 1.35]

    func engine() async throws -> (KokoroSynthesizer, ModelManifest, URL) {
        let manifest = try ModelManifest.load(from: Self.manifestURL)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("captalo-contract-\(UUID().uuidString)")
        let setup = VoiceSetup(store: ModelStore(root: root), manifest: manifest)
        let result = await setup.prepare(bundleModels: Self.models)
        try #require(result == .state(.ready))
        return (setup.synthesizer, manifest, root)
    }

    @Test(arguments: [true, false])
    func retryAcquiresStoreAfterAccessReturns(rootIsFile: Bool) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = ModelStore(root: root)
        let manifest = try ModelManifest.load(from: Self.manifestURL)
        let setup = VoiceSetup(store: store, manifest: manifest)
        defer { try? FileManager.default.removeItem(at: root) }
        if rootIsFile {
            try Data().write(to: root)
        } else {
            try FileManager.default.createDirectory(at: store.consumerLockURL, withIntermediateDirectories: true)
        }
        #expect(await setup.prepare(bundleModels: Self.models) == .state(.storageUnavailable))
        try FileManager.default.removeItem(at: rootIsFile ? root : store.consumerLockURL)
        try #require(await setup.prepare(bundleModels: Self.models) == .state(.ready))
        let audio = try await setup.synthesizer.synthesize("Try again.", voice: manifest.voices[0], speed: 1)
        #expect(!audio.samples.isEmpty)
        await setup.synthesizer.stop()
        #expect(try FileLock.tryAcquire(store.consumerLockURL) == nil)
        withExtendedLifetime(setup) {}
    }

    @Test func unpunctuated400CharacterUnitStaysWithinTheLimitOrSplits() async throws {
        let (synthesizer, manifest, root) = try await engine()
        defer { try? FileManager.default.removeItem(at: root) }
        let words = ["river", "stone", "lantern", "orchard", "harbour", "meadow", "library", "bridge"]
        var text = ""
        var index = 0
        while text.count < 395 { text += (text.isEmpty ? "" : " ") + words[index % words.count]; index += 1 }
        let unit = String(text.prefix(400))
        for voice in manifest.voices {
            for speed in Self.speeds {
                let audio = try await synthesizer.synthesize(unit, voice: voice, speed: speed)
                let seconds = Double(audio.samples.count) / Double(audio.sampleRate)
                if seconds > ReadingLimits().maxUnitSeconds {
                    // Oversize: the session must split and still complete.
                    let session = ReadingSession(
                        units: { AnyIterator(UnitChunker([Paragraph(sentences: [unit])]).makeIterator()) },
                        synthesizer: synthesizer, sink: ImmediateSink(), voice: voice, speed: speed)
                    #expect(await session.outcome() == .finished, "\(voice) at \(speed)")
                } else {
                    #expect(seconds > 1, "\(voice) at \(speed): \(seconds) s")
                }
            }
        }
        await synthesizer.stop()
    }

    @Test func numbersFileNamesAcronymsAndURLsYieldSpeech() async throws {
        let (synthesizer, manifest, root) = try await engine()
        defer { try? FileManager.default.removeItem(at: root) }
        let cases = [
            "Version 3.14 shipped with 1,024 tests.",
            "Open Package.swift in the editor.",
            "NASA and the BBC are acronyms.",
            TextPreparer.prepare([.paragraph("See https://www.example.com/docs?id=7 now.")], source: .selection)
                .flatMap(\.sentences).joined(separator: " "),
        ]
        #expect(cases[3] == "See example.com now.")
        for text in cases {
            let audio = try await synthesizer.synthesize(text, voice: manifest.voices[0], speed: 1)
            #expect(audio.phonemeCount > 0, "\(text)")
            #expect(!(audio.normalizedText ?? "").isEmpty, "\(text)")
            #expect(audio.samples.count > audio.sampleRate / 2, "\(text)")
        }
        await synthesizer.stop()
    }

    /// 48 tokens (46 phonemes and two boundary tokens) is the default shape of
    /// the Kokoro graphs. With the Neural Engine allowed, Core ML can trap in
    /// Alignment, and can fail in PostAlbert from the second such call on.
    @Test func repeatedSentencesOfFortyEightTokensAllYieldSpeech() async throws {
        let (synthesizer, manifest, root) = try await engine()
        defer { try? FileManager.default.removeItem(at: root) }
        for round in 1...3 {
            for text in ["Your next meeting is the design review at four.", "Lunch with Sam moves to three, so plan ahead."] {
                let audio = try await synthesizer.synthesize(text, voice: manifest.voices[0], speed: 1)
                #expect(audio.phonemeCount == 46, "\(text)")
                #expect(audio.samples.count > audio.sampleRate * 2, "round \(round): \(text)")
            }
        }
        await synthesizer.stop()
    }
}

/// The routing the production engine is built with. Most Macs do not show the
/// 48-token failures, so the contract test alone cannot prove the routing.
@Suite struct KokoroRoutingTests {
    @Test func theEngineKeepsTheFortyEightTokenStagesOnTheCPU() throws {
        let manager = KokoroSynthesizer.makeManager(directory: FileManager.default.temporaryDirectory, voices: ["af_heart"])
        let store = try #require(Mirror(reflecting: manager).children.first { $0.label == "store" }?.value)
        let units = try #require(Mirror(reflecting: store).children.first { $0.label == "computeUnits" }?.value as? KokoroAneComputeUnits)
        #expect(units.alignment == .cpuOnly)
        #expect(units.postAlbert == .cpuOnly)
        // Every other stage keeps FluidAudio's routing for this macOS version.
        let standard = KokoroAneComputeUnits.default
        #expect(units.albert == standard.albert)
        #expect(units.prosody == standard.prosody)
        #expect(units.noise == standard.noise)
        #expect(units.vocoder == standard.vocoder)
        #expect(units.tail == standard.tail)
    }
}

final class ImmediateSink: AudioSink, Sendable {
    func schedule(_ samples: [Float], sampleRate: Int, played: @escaping @Sendable () -> Void) -> Bool { played(); return true }
    func stop() {}
}
