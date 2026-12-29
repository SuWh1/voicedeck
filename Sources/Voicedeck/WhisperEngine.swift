import Foundation
import VoicedeckCore
import whisper

enum WhisperError: LocalizedError {
    case unreadable, failed(Int32)

    var errorDescription: String? {
        switch self {
        case .unreadable: "This speech model could not be opened. It may be damaged or too new for this version of Voicedeck."
        case .failed(let code): "The speech model could not transcribe this recording (code \(code))."
        }
    }
}

actor WhisperEngine: SpeechEngine {
    static let supportedLanguages = (0...whisper_lang_max_id()).compactMap { whisper_lang_str($0).map { String(cString: $0) } }
    static let threads: Int32 = 4

    private final class Model {
        let context: OpaquePointer
        init(_ context: OpaquePointer) { self.context = context }
        deinit { whisper_free(context) }
    }

    private let model: Model
    private let usesShortcuts: Bool
    private var context: OpaquePointer { model.context }

    // Shortcuts make the listed models faster, but some fine-tuned models then never stop writing.
    init(modelURL: URL, usesShortcuts: Bool) throws {
        self.usesShortcuts = usesShortcuts
        whisper_log_set({ _, _, _ in }, nil)
        var parameters = whisper_context_default_params()
        parameters.flash_attn = true
        guard let context = whisper_init_from_file_with_params(modelURL.path, parameters) else { throw WhisperError.unreadable }
        model = Model(context)
    }

    func transcribe(_ speech: [Float], languages: [String]) throws -> String {
        let audio = Audio.padded(speech)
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
        parameters.no_timestamps = usesShortcuts && audio.count <= Int(30 * Audio.sampleRate)
        parameters.suppress_nst = true
        parameters.audio_ctx = usesShortcuts ? Audio.whisperWindow(sampleCount: audio.count, language: language) : 0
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

    private func detectLanguage(_ audio: [Float], among languages: [String]) throws -> String {
        guard whisper_is_multilingual(context) != 0 else { return "en" }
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
