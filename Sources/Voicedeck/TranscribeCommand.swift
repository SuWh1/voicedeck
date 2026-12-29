import Foundation
import VoicedeckCore

enum TranscribeCommand {
    static func run(paths: [String], languages: [String]) async -> Int32 {
        do {
            let engine = try WhisperEngine(modelURL: AppEnvironment.modelURL)
            try await engine.warmUp()
            for path in paths {
                let samples = try AudioFile.samples(at: URL(filePath: path))
                let start = ContinuousClock.now
                let text = try await engine.transcribe(samples, languages: languages)
                print("\(Int((ContinuousClock.now - start) / .milliseconds(1)))\t\(text)")
            }
            return 0
        } catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            return 1
        }
    }
}
