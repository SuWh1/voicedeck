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
            let changed = Preferences(talkKey: .rightOption, languages: ["ru"], playsSounds: false, showsIdlePill: true,
                                      replacements: [Replacement(heard: "a", written: "b")],
                                      model: "ggml-mine.bin", server: SpeechServer(address: "localhost:8000", model: "m"), usesServer: true,
                                      historyLimit: 50)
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

    @Test func shouldHideThePillUntilYouTalk() {
        #expect(!Preferences().showsIdlePill)
    }

    @Test func shouldUseTheServerOnlyWhenOneIsSetUp() {
        let server = SpeechServer(address: "localhost:8000", model: "m")
        #expect(Preferences().source == .model(SpeechModel.standard.fileName))
        #expect(Preferences(usesServer: true).source == .model(SpeechModel.standard.fileName))
        #expect(Preferences(server: server).source == .model(SpeechModel.standard.fileName))
        #expect(Preferences(server: server, usesServer: true).source == .server(server))
    }

    @Test func shouldStartWithEnglishAndTheLanguagesOfTheMac() {
        #expect(Preferences.languages(preferred: ["ru-KZ", "en-US"], supported: ["en", "ru", "kk"]) == ["en", "ru"])
        #expect(Preferences.languages(preferred: ["tlh"], supported: ["en"]) == ["en"])
    }
}
