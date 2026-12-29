import Foundation
import VoicedeckCore
import whisper

enum WhisperError: LocalizedError {
    case modelMissing(URL), modelUnreadable(URL), detectorMissing, failed(Int32)

    var errorDescription: String? {
        switch self {
        case .modelMissing(let url): "The speech model is missing at \(url.path). Download it again in Settings."
        case .modelUnreadable(let url): "The speech model at \(url.path) could not be opened."
        case .detectorMissing: "Voicedeck is damaged. Please install it again."
        case .failed(let code): "Whisper could not transcribe this recording (code \(code))."
        }
    }
}

actor WhisperEngine {
    static let supportedLanguages = (0...whisper_lang_max_id()).compactMap { whisper_lang_str($0).map { String(cString: $0) } }
    private static let threads: Int32 = 4

    private let context: OpaquePointer
    private let speechDetector: OpaquePointer

    init(modelURL: URL) throws {
        guard FileManager.default.fileExists(atPath: modelURL.path) else { throw WhisperError.modelMissing(modelURL) }
        whisper_log_set({ _, _, _ in }, nil)
        var parameters = whisper_context_default_params()
        parameters.flash_attn = true
        guard let context = whisper_init_from_file_with_params(modelURL.path, parameters) else {
            throw WhisperError.modelUnreadable(modelURL)
        }
        self.context = context
        var detectorParameters = whisper_vad_default_context_params()
        detectorParameters.use_gpu = false
        guard let detectorURL = Bundle.main.url(forResource: "ggml-silero-v6.2.0", withExtension: "bin"),
              let detector = whisper_vad_init_from_file_with_params(detectorURL.path, detectorParameters) else {
            throw WhisperError.detectorMissing
        }
        speechDetector = detector
    }

    func transcribe(_ samples: [Float], languages: [String]) throws -> String {
        // Whisper invents words when nobody speaks, so it only gets the part with speech.
        guard let speech = findSpeech(in: samples) else { return "" }
        let audio = Audio.padded(Array(samples[speech]))
        return try run(audio, language: try detectLanguage(audio, among: languages))
    }

    // Language detection reuses the window of the previous run, so one short run makes the first detection fast.
    func warmUp() throws {
        _ = try run(Audio.padded([]), language: "en")
    }

    private func run(_ audio: [Float], language: String) throws -> String {
        var parameters = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
        parameters.n_threads = Self.threads
        parameters.no_context = true
        // Without timestamps Whisper cuts long audio every 30 seconds, even in the middle of a word.
        parameters.no_timestamps = audio.count <= Int(30 * Audio.sampleRate)
        parameters.suppress_nst = true
        parameters.audio_ctx = Audio.whisperWindow(sampleCount: audio.count, language: language)
        parameters.print_progress = false
        parameters.print_timestamps = false
        let status = language.withCString { pointer in
            parameters.language = pointer
            return whisper_full(context, parameters, audio, Int32(audio.count))
        }
        guard status == 0 else { throw WhisperError.failed(status) }
        let segments = (0..<whisper_full_n_segments(context)).compactMap { index in
            whisper_full_get_segment_text(context, index).map { String(cString: $0) }
        }
        return Transcript.clean(segments.joined(separator: " "))
    }

    private func findSpeech(in samples: [Float]) -> Range<Int>? {
        guard !samples.isEmpty, whisper_vad_detect_speech(speechDetector, samples, Int32(samples.count)) else { return nil }
        let probabilities = UnsafeBufferPointer(
            start: whisper_vad_probs(speechDetector), count: Int(whisper_vad_n_probs(speechDetector))
        )
        return SpeechRange.find(in: Array(probabilities), sampleCount: samples.count)
    }

    private func detectLanguage(_ audio: [Float], among languages: [String]) throws -> String {
        guard languages.count > 1 else { return languages.first ?? "en" }
        let status = whisper_pcm_to_mel(context, audio, Int32(audio.count), Self.threads)
        guard status == 0 else { throw WhisperError.failed(status) }
        var probabilities = [Float](repeating: 0, count: Int(whisper_lang_max_id()) + 1)
        let detected = whisper_lang_auto_detect(context, 0, Self.threads, &probabilities)
        guard detected >= 0 else { throw WhisperError.failed(detected) }
        let named = Dictionary(uniqueKeysWithValues: Self.supportedLanguages.map { ($0, probabilities[Int(whisper_lang_id($0))]) })
        return LanguageChoice.best(of: named, allowed: languages)
    }
}
