import VoicedeckCore

// A broken model can crash whisper.cpp while it opens; this remembers it, so the next start does not crash too.
enum LoadGuard {
    private static let key = "openingModel"

    static var unfinished: String? { AppEnvironment.defaults.string(forKey: key) }

    static func begin(_ source: SpeechSource) {
        guard case .model(let fileName) = source else { return }
        AppEnvironment.defaults.set(fileName, forKey: key)
    }

    static func end() {
        AppEnvironment.defaults.removeObject(forKey: key)
    }
}
