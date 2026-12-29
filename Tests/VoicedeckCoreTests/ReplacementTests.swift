import Testing
@testable import VoicedeckCore

@Suite struct ReplacementTests {
    private let words = [
        Replacement(heard: "cloud design", written: "Claude design"),
        Replacement(heard: "гитхаб", written: "GitHub"),
        Replacement(heard: "c++", written: "C++"),
        Replacement(heard: " ", written: "x"),
    ]

    @Test(arguments: [
        ("Open Cloud Design now", "Open Claude design now"),
        ("cloud designer", "cloud designer"),
        ("Залей на гитхаб.", "Залей на GitHub."),
        ("гитхабом", "гитхабом"),
        ("I write c++ daily", "I write C++ daily"),
        ("nothing to change", "nothing to change"),
    ])
    func shouldReplaceOnlyWholeWords(text: String, expected: String) {
        #expect(words.applied(to: text) == expected)
    }

    @Test func shouldKeepSpecialCharactersInTheReplacement() {
        #expect([Replacement(heard: "price", written: "$1 \\ off")].applied(to: "The price") == "The $1 \\ off")
    }
}
