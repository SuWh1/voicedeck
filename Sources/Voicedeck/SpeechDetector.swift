import Foundation
import VoicedeckCore
import whisper

final class SpeechDetector {
    struct Missing: LocalizedError {
        var errorDescription: String? { "Voicedeck is damaged. Please install it again." }
    }

    private let context: OpaquePointer

    init() throws {
        whisper_log_set({ _, _, _ in }, nil)
        var parameters = whisper_vad_default_context_params()
        parameters.use_gpu = false
        guard let file = Bundle.main.url(forResource: "ggml-silero-v6.2.0", withExtension: "bin"),
              let context = whisper_vad_init_from_file_with_params(file.path, parameters) else {
            throw Missing()
        }
        self.context = context
    }

    deinit { whisper_vad_free(context) }

    func findSpeech(in samples: [Float]) -> Range<Int>? {
        guard !samples.isEmpty, whisper_vad_detect_speech(context, samples, Int32(samples.count)) else { return nil }
        let probabilities = UnsafeBufferPointer(start: whisper_vad_probs(context), count: Int(whisper_vad_n_probs(context)))
        return SpeechRange.find(in: Array(probabilities), sampleCount: samples.count)
    }
}
