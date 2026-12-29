import Foundation
import Testing
@testable import VoicedeckCore

@Suite struct SpeechModelTests {
    private let hello = "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"

    private func withFile(_ body: (URL, URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "download")
        try Data("hello".utf8).write(to: file)
        try body(file, folder.appending(path: "models/model.bin"))
    }

    @Test func shouldInstallAFileThatMatchesItsChecksum() throws {
        try withFile { file, destination in
            try SpeechModel.install(file, to: destination, sha256: hello)
            #expect(try String(contentsOf: destination, encoding: .utf8) == "hello")
        }
    }

    @Test func shouldRejectADamagedFile() throws {
        try withFile { file, destination in
            #expect(throws: SpeechModel.Damaged.self) {
                try SpeechModel.install(file, to: destination, sha256: "00")
            }
            #expect(!FileManager.default.fileExists(atPath: destination.path))
        }
    }

    @Test func shouldReplaceAnOlderModel() throws {
        try withFile { file, destination in
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("old".utf8).write(to: destination)
            try SpeechModel.install(file, to: destination, sha256: hello)
            #expect(try String(contentsOf: destination, encoding: .utf8) == "hello")
        }
    }

    @Test func shouldVerifyAFileThatIsAlreadyInstalled() throws {
        try withFile { file, _ in
            try SpeechModel.verify(file, sha256: hello)
            #expect(throws: SpeechModel.Damaged.self) { try SpeechModel.verify(file, sha256: "00") }
        }
    }
}
