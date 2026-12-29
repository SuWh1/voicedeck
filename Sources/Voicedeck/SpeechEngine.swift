import Foundation
import VoicedeckCore

protocol SpeechEngine: Sendable {
    func transcribe(_ speech: [Float], languages: [String]) async throws -> String
    func warmUp() async throws
}

actor Transcriber {
    private let engine: any SpeechEngine
    private let detector: SpeechDetector

    init(_ source: SpeechSource) throws {
        engine = try Self.engine(for: source)
        detector = try SpeechDetector()
    }

    func warmUp() async throws {
        try await engine.warmUp()
    }

    // Models invent words when nobody speaks, so they only get the part with speech.
    func transcribe(_ samples: [Float], languages: [String]) async throws -> String {
        guard let speech = detector.findSpeech(in: samples) else { return "" }
        return try await engine.transcribe(Array(samples[speech]), languages: languages)
    }

    private static func engine(for source: SpeechSource) throws -> any SpeechEngine {
        switch source {
        case .server(let server):
            return ServerEngine(server: server) { try Keychain.key(for: server) }
        case .model(let fileName):
            let file = AppEnvironment.modelsFolder.appending(path: fileName)
            let listed = SpeechModel.catalogue.first { $0.fileName == fileName }
            if let checksum = listed?.sha256 { try SpeechModel.verify(file, sha256: checksum) }
            return switch try ModelFormat(file: file) {
            case .whisper: try WhisperEngine(modelURL: file, usesShortcuts: listed != nil)
            case .parakeet: try ParakeetEngine(modelURL: file)
            }
        }
    }
}
