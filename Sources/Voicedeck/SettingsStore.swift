import Foundation
import Observation
import VoicedeckCore

@MainActor @Observable
final class SettingsStore {
    var preferences: Preferences {
        didSet { preferences.save(to: AppEnvironment.defaults) }
    }

    init() {
        let saved = Preferences.load(from: AppEnvironment.defaults)
        preferences = saved
        if saved.languages.isEmpty {
            preferences.languages = Preferences.languages(preferred: Locale.preferredLanguages, supported: WhisperEngine.supportedLanguages)
        }
    }
}
