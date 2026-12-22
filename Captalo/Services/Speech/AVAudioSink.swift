import AVFoundation
import CaptaloCore
import Foundation

/// `AudioSink` over one AVAudioEngine and player node (24 kHz mono Float32).
/// On `AVAudioEngineConfigurationChange` (headphones unplugged, device
/// switched) it restarts the engine and reports the change, so the reading
/// replays from the start of the audible unit (owner decision 6).
///
/// An engine can lose its device for good: when a Bluetooth output disconnected,
/// its output unit was left with no device and every later start failed (D41).
/// A failed start therefore builds a new engine, once, and tries again.
nonisolated final class AVAudioSink: AudioSink, @unchecked Sendable {
    static let sampleRate = 24_000.0
    /// The largest render slice the nodes accept. The defaults follow the
    /// device's I/O buffer at engine start (480 to 1156 frames here). When the
    /// device later asks for more (HAL maximum 4096), every render fails with
    /// kAudioUnitErr_TooManyFramesToProcess and no configuration change is
    /// posted, so the reading goes silent until relaunch (owner check and
    /// hardware probe, 2026-11-19). The player renders at 24 kHz, so a device
    /// at 8 kHz with a 4096-frame buffer pulls about 12,288 player frames;
    /// 16384 covers the HAL range at any device rate down to 6 kHz.
    static let maximumFramesToRender: AUAudioFrameCount = 16384

    private(set) var engine = AVAudioEngine()
    private var player = AVAudioPlayerNode()
    /// The last replaced engine, kept until the next rebuild: releasing an engine
    /// inside its own configuration-change notification can deadlock
    /// (AVAudioEngineConfigurationChange documentation).
    private var abandoned: AVAudioEngine?
    private let format = AVAudioFormat(standardFormatWithSampleRate: AVAudioSink.sampleRate, channels: 1)!
    private let lock = NSLock()
    /// A player stop completes every dropped buffer; the gate keeps those
    /// completions from looking like plays (phase 3 review, blocker 2).
    private let gate = PlaybackGate()
    private var observer: NSObjectProtocol?
    private var onConfigurationChange: (@Sendable () -> Void)?

    init() {
        connectEngine()
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func setConfigurationChangeHandler(_ handler: @escaping @Sendable () -> Void) {
        lock.withLock { onConfigurationChange = handler }
    }

    /// False (nothing scheduled) for a wrong format or when the engine cannot start;
    /// the session then ends with a voice error instead of skipping audio.
    func schedule(_ samples: [Float], sampleRate: Int, played: @escaping @Sendable () -> Void) -> Bool {
        guard Double(sampleRate) == Self.sampleRate, !samples.isEmpty,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else {
            return false
        }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            buffer.floatChannelData![0].update(from: source.baseAddress!, count: samples.count)
        }
        let (scheduled, rebuiltHandler) = lock.withLock { () -> (Bool, (@Sendable () -> Void)?) in
            let rebuilt: Bool
            do { rebuilt = try startOrRebuildEngine() } catch { return (false, nil) }
            // After the start: a rebuild invalidates the gate.
            let gated = gate.gated(played)
            player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in gated() }
            if !player.isPlaying { player.play() }
            return (true, rebuilt ? onConfigurationChange : nil)
        }
        // Buffers left on the old engine never complete, so the session replays them.
        rebuiltHandler?()
        return scheduled
    }

    func stop() {
        lock.withLock {
            gate.invalidate()
            player.stop()
        }
    }

    /// Starts the stopped engine with render limits that survive a later
    /// device buffer-size change. Called with `lock` held. The limit can only
    /// be set while render resources are deallocated, so a running engine is
    /// left as it is.
    private func startEngine() throws {
        guard !engine.isRunning else { return }
        for node in [engine.outputNode, engine.mainMixerNode, player] as [AVAudioNode] {
            node.auAudioUnit.maximumFramesToRender = Self.maximumFramesToRender
        }
        try engine.start()
    }

    /// Starts the engine, or a new one when it cannot start. True after a rebuild.
    /// Throws when the new engine cannot start either. Called with `lock` held.
    private func startOrRebuildEngine() throws -> Bool {
        do {
            try startEngine()
            return false
        } catch {
            rebuildEngine()
            try startEngine()
            return true
        }
    }

    private func rebuildEngine() {
        gate.invalidate()
        if let observer { NotificationCenter.default.removeObserver(observer) }
        abandoned = engine
        engine = AVAudioEngine()
        player = AVAudioPlayerNode()
        connectEngine()
    }

    private func connectEngine() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { [weak self] notification in self?.configurationChanged(of: notification.object as AnyObject?) }
    }

    func configurationChanged(of changed: AnyObject?) {
        let handler = lock.withLock { () -> (@Sendable () -> Void)? in
            // A notification already on its way when the engine was replaced.
            guard changed === engine else { return nil }
            // Invalidate first: the stop below completes every scheduled buffer.
            gate.invalidate()
            player.stop()
            engine.connect(player, to: engine.mainMixerNode, format: format)
            _ = try? startOrRebuildEngine()
            return onConfigurationChange
        }
        // The session replays from the start of the audible unit; scheduling
        // reports failure if the engine did not restart.
        handler?()
    }
}
