import Foundation
import Testing
@testable import VoicedeckCore

@Suite struct DictationHistoryTests {
    private let day = Date(timeIntervalSinceReferenceDate: 0)

    private func history(_ texts: String..., limit: Int = 10) -> DictationHistory {
        texts.reduce(DictationHistory()) { $0.adding($1, at: day, limit: limit) }
    }

    private func withFile(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder.appending(path: "history.json"))
    }

    @Test func shouldPutTheNewestFirst() {
        #expect(history("one", "two").entries.map(\.text) == ["two", "one"])
    }

    @Test func shouldKeepOnlyTheLastOnes() {
        #expect(history("one", "two", "three", limit: 2).entries.map(\.text) == ["three", "two"])
        #expect(history("one", "two", "three").trimmed(to: 1).entries.map(\.text) == ["three"])
    }

    @Test func shouldKeepNothingWhenTurnedOff() {
        #expect(history("one", limit: 0).entries.isEmpty)
    }

    @Test func shouldComeBackAfterARestart() throws {
        try withFile { file in
            try history("one", "два").save(to: file)
            #expect(DictationHistory.load(from: file) == history("one", "два"))
        }
    }

    @Test func shouldBeReadableOnlyByItsOwner() throws {
        try withFile { file in
            try history("one").save(to: file)
            try history("one", "two").save(to: file)
            #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
        }
    }

    @Test func shouldStayOutOfBackups() throws {
        try withFile { file in
            try history("one").save(to: file)
            try history("one", "two").save(to: file)
            #expect(try URL(filePath: file.path).resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
        }
    }

    @Test func shouldLeaveNoFileWhenEmpty() throws {
        try withFile { file in
            try DictationHistory().save(to: file)
            try history("one").save(to: file)
            try DictationHistory().save(to: file)
            #expect(!FileManager.default.fileExists(atPath: file.path))
        }
    }

    @Test func shouldStartEmptyWhenTheFileIsMissingOrBroken() throws {
        try withFile { file in
            #expect(DictationHistory.load(from: file).entries.isEmpty)
            try history("one").save(to: file)
            try Data("nonsense".utf8).write(to: file)
            #expect(DictationHistory.load(from: file).entries.isEmpty)
        }
    }

    @Test func shouldFitInAMenu() {
        #expect(DictationHistory.Entry(text: "Short one.", date: day).title == "Short one.")
        #expect(DictationHistory.Entry(text: "two\nlines", date: day).title == "two lines")
        let long = DictationHistory.Entry(text: String(repeating: "word ", count: 40), date: day).title
        #expect(long.count == 60)
        #expect(long.hasSuffix("…"))
    }
}
