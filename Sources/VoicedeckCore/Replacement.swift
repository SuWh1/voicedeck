import Foundation

public struct Replacement: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var heard: String
    public var written: String

    public init(id: UUID = UUID(), heard: String, written: String) {
        self.id = id
        self.heard = heard
        self.written = written
    }
}

public extension [Replacement] {
    func applied(to text: String) -> String {
        reduce(text) { result, word in
            let heard = word.heard.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !heard.isEmpty else { return result }
            let wholeWord = "(?<![\\p{L}\\p{N}])\(NSRegularExpression.escapedPattern(for: heard))(?![\\p{L}\\p{N}])"
            return result.replacingOccurrences(
                of: wholeWord, with: NSRegularExpression.escapedTemplate(for: word.written),
                options: [.regularExpression, .caseInsensitive]
            )
        }
    }
}
