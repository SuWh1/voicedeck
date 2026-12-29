import Foundation
import Testing
@testable import VoicedeckCore

@Suite struct SpeechModelTests {
    private let hello = "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"

    private func withFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    private func withFile(_ body: (URL, URL) throws -> Void) throws {
        try withFolder { folder in
            let file = folder.appending(path: "download")
            try Data("hello".utf8).write(to: file)
            try body(file, folder.appending(path: "models/model.bin"))
        }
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

    @Test func shouldKeepTheModelPeopleAlreadyDownloaded() {
        #expect(SpeechModel.standard.fileName == "ggml-large-v3-turbo-q5_0.bin")
        #expect(SpeechModel.catalogue.first == .standard)
    }

    @Test func shouldListEachModelOnceWithEverythingADownloadNeeds() {
        #expect(Set(SpeechModel.catalogue.map(\.fileName)).count == SpeechModel.catalogue.count)
        for model in SpeechModel.catalogue {
            #expect(model.sha256?.count == 64)
            #expect(model.byteCount > 0)
            #expect(model.downloadURL?.lastPathComponent == model.fileName)
        }
    }

    @Test func shouldFindAddedModelsInTheFolder() throws {
        try withFolder { folder in
            try Data("abc".utf8).write(to: folder.appending(path: "ggml-mine.bin"))
            try Data("abc".utf8).write(to: folder.appending(path: "someone--whisper-kk--q5--ggml-kazakh.bin"))
            try Data("abc".utf8).write(to: folder.appending(path: SpeechModel.standard.fileName))
            try Data("abc".utf8).write(to: folder.appending(path: "notes.txt"))
            let added = SpeechModel.added(in: folder)
            #expect(added.map(\.name) == ["mine", "q5/kazakh"])
            #expect(added.map(\.detail) == ["Added from a file", "From someone/whisper-kk"])
            #expect(added.map(\.byteCount) == [3, 3])
        }
    }

    @Test func shouldFindNothingWhenTheFolderDoesNotExist() {
        #expect(SpeechModel.added(in: URL(filePath: "/nowhere")).isEmpty)
    }
}
