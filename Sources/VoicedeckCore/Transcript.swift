import Foundation

public enum Transcript {
    // Whisper writes non-speech sounds as [BLANK_AUDIO] or (music).
    public static func clean(_ raw: String) -> String {
        let text = raw
            .replacing(/\[[^\]]*\]/, with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        return text.wholeMatch(of: /\([^)]*\)/) == nil ? text : ""
    }
}

public enum LanguageChoice {
    public static func best(of probabilities: [String: Float], allowed: [String]) -> String {
        allowed.reduce(allowed.first ?? "en") { best, candidate in
            probabilities[candidate, default: 0] > probabilities[best, default: 0] ? candidate : best
        }
    }
}
