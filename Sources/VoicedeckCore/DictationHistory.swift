import Foundation

public struct DictationHistory: Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public let text: String
        public let date: Date

        public var title: String {
            let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return line.count > 60 ? "\(line.prefix(59))…" : line
        }
    }

    public static let limits = [0, 10, 20, 50]

    public private(set) var entries: [Entry] = []

    public init() {}

    private init(entries: [Entry]) {
        self.entries = entries
    }

    public func adding(_ text: String, at date: Date, limit: Int) -> DictationHistory {
        DictationHistory(entries: [Entry(text: text, date: date)] + entries).trimmed(to: limit)
    }

    public func trimmed(to limit: Int) -> DictationHistory {
        DictationHistory(entries: Array(entries.prefix(max(0, limit))))
    }

    public static func load(from file: URL) -> DictationHistory {
        let entries = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([Entry].self, from: $0) }
        return DictationHistory(entries: entries ?? [])
    }

    public func save(to file: URL) throws {
        let files = FileManager.default
        guard !entries.isEmpty else {
            if files.fileExists(atPath: file.path) { try files.removeItem(at: file) }
            return
        }
        try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(entries).write(to: file, options: .atomic)
        try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var saved = file
        try saved.setResourceValues(values)
    }
}
