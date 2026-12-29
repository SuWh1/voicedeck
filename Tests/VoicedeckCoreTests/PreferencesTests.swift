import Foundation
import Testing
@testable import VoicedeckCore

@Suite struct PreferencesTests {
    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let name = "voicedeck-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    @Test func shouldRememberChanges() throws {
        try withDefaults { defaults in
            let changed = Preferences(talkKey: .rightOption, languages: ["ru"], playsSounds: false, showsIdlePill: false,
                                      replacements: [Replacement(heard: "a", written: "b")])
            changed.save(to: defaults)
            #expect(Preferences.load(from: defaults) == changed)
        }
    }

    @Test func shouldUseDefaultsForMissingOrBrokenSettings() throws {
        try withDefaults { defaults in
            #expect(Preferences.load(from: defaults) == Preferences())
            defaults.set(Data("nonsense".utf8), forKey: Preferences.key)
            #expect(Preferences.load(from: defaults) == Preferences())
            defaults.set(Data(#"{"playsSounds":false}"#.utf8), forKey: Preferences.key)
            #expect(Preferences.load(from: defaults) == Preferences(playsSounds: false))
        }
    }

    @Test func shouldStartWithEnglishAndTheLanguagesOfTheMac() {
        #expect(Preferences.languages(preferred: ["ru-KZ", "en-US"], supported: ["en", "ru", "kk"]) == ["en", "ru"])
        #expect(Preferences.languages(preferred: ["tlh"], supported: ["en"]) == ["en"])
    }
}
