import Foundation
import VoicedeckCore

@MainActor
protocol SoundSource {
    var level: Float { get }
    func finish() async -> [Float]
    func stop()
}

@MainActor
struct FileSound: SoundSource {
    let samples: [Float]
    private let start = Date()

    init(_ url: URL) throws {
        samples = try AudioFile.samples(at: url)
    }

    var level: Float {
        guard !samples.isEmpty else { return 0 }
        let position = Int(Date().timeIntervalSince(start) * Audio.sampleRate) % samples.count
        return Waveform.level(of: Array(samples[position..<min(position + 800, samples.count)]))
    }

    func finish() async -> [Float] { samples }
    func stop() {}
}
