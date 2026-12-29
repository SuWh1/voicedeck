import Foundation
import VoicedeckCore

enum TranscribeCommand {
    static func run(paths: [String], preferences: Preferences) async -> Int32 {
        do {
            let transcriber = try Transcriber(preferences.source)
            try await transcriber.warmUp()
            for path in paths {
                let samples = try AudioFile.samples(at: URL(filePath: path))
                let start = ContinuousClock.now
                let text = try await transcriber.transcribe(samples, languages: preferences.languages)
                print("\(Int((ContinuousClock.now - start) / .milliseconds(1)))\t\(text)")
            }
            return 0
        } catch {
            FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
            return 1
        }
    }
}
