import Testing
@testable import VoicedeckCore

@Suite struct TranscriptTests {
    @Test(arguments: [
        ("  Fix the login page. ", "Fix the login page."),
        (" First part.\n Second part.", "First part. Second part."),
        ("[BLANK_AUDIO]", ""),
        (" [ Silence ] ", ""),
        ("(upbeat music)", ""),
        ("Push it [BLANK_AUDIO] to dev", "Push it to dev"),
        ("Call it (the old one) again", "Call it (the old one) again"),
        ("(one) and (two)", "(one) and (two)"),
        ("Поправь кнопку.  Потом запушь.", "Поправь кнопку. Потом запушь."),
        ("", ""),
    ])
    func shouldKeepOnlySpokenText(raw: String, expected: String) {
        #expect(Transcript.clean(raw) == expected)
    }

    @Test func shouldPickTheLikelierAllowedLanguage() {
        #expect(LanguageChoice.best(of: ["en": 0.2, "ru": 0.3, "uk": 0.5], allowed: ["en", "ru"]) == "ru")
    }

    @Test func shouldFallBackToTheFirstAllowedLanguageWithoutProbabilities() {
        #expect(LanguageChoice.best(of: [:], allowed: ["en", "ru"]) == "en")
    }
}
