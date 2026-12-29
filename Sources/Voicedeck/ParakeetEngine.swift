import Foundation
import VoicedeckCore
import whisper

actor ParakeetEngine: SpeechEngine {
    private final class Model {
        let context: OpaquePointer
        init(_ context: OpaquePointer) { self.context = context }
        deinit { parakeet_free(context) }
    }

    private let model: Model

    init(modelURL: URL) throws {
        parakeet_log_set({ _, _, _ in }, nil)
        guard let context = parakeet_init_from_file_with_params(modelURL.path, parakeet_context_default_params()) else {
            throw WhisperError.unreadable
        }
        model = Model(context)
    }

    // Parakeet finds the language itself and takes no hint.
    func transcribe(_ speech: [Float], languages: [String]) throws -> String {
        let audio = Audio.padded(speech)
        var parameters = parakeet_full_default_params(PARAKEET_SAMPLING_GREEDY)
        parameters.n_threads = WhisperEngine.threads
        parameters.no_context = true
        let status = parakeet_full(model.context, parameters, audio, Int32(audio.count))
        guard status == 0 else { throw WhisperError.failed(status) }
        let segments = (0..<parakeet_full_n_segments(model.context)).compactMap { index in
            parakeet_full_get_segment_text(model.context, index).map { String(cString: $0) }
        }
        return Transcript.clean(segments.joined(separator: " "))
    }

    func warmUp() throws {
        _ = try transcribe([], languages: [])
    }
}
