import AVFoundation
import os
import VoicedeckCore

@MainActor
final class Recording: SoundSource {
    // The microphone delivers sound in chunks of about 100 ms, so stopping at once cuts the last syllable.
    private static let tail: Duration = .milliseconds(150)

    private let samples = OSAllocatedUnfairLock(initialState: [Float]())
    private let loudness = OSAllocatedUnfairLock(initialState: Float(0))
    private let onInterruption: @MainActor (Error) -> Void
    private var engine: AVAudioEngine?
    private var deviceObserver: NSObjectProtocol?

    init(onInterruption: @escaping @MainActor (Error) -> Void) throws {
        self.onInterruption = onInterruption
        try connect()
    }

    var level: Float { loudness.withLock { $0 } }

    func finish() async -> [Float] {
        try? await Task.sleep(for: Self.tail)
        stop()
        return samples.withLock { $0 }
    }

    func stop() {
        deviceObserver.map(NotificationCenter.default.removeObserver)
        deviceObserver = nil
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }

    private func connect() throws {
        let engine = AVAudioEngine()
        let format = engine.inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw AudioError.noMicrophone }
        try Self.installTap(on: engine.inputNode, format: format, samples: samples, loudness: loudness)
        try engine.start()
        self.engine = engine
        deviceObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reconnect() }
        }
    }

    private func reconnect() {
        guard engine != nil else { return }
        stop()
        do {
            try connect()
        } catch {
            onInterruption(error)
        }
    }

    // The tap runs on the audio thread, so its closure must not inherit the main actor.
    private nonisolated static func installTap(
        on node: AVAudioInputNode, format: AVAudioFormat,
        samples: OSAllocatedUnfairLock<[Float]>, loudness: OSAllocatedUnfairLock<Float>
    ) throws {
        let resampler = try Resampler(from: format)
        node.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
            do {
                let converted = try resampler.convert(buffer)
                samples.withLock { $0.append(contentsOf: converted) }
                let level = Waveform.level(of: converted)
                loudness.withLock { $0 = level }
            } catch {
                Log.app.error("Converting microphone audio failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
