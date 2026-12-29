import Foundation
import Testing
@testable import Voicedeck
@testable import VoicedeckCore

@MainActor @Suite struct ModelStoreTests {
    // The first bytes of a small Whisper model.
    private let whisper = Data([0x6c, 0x6d, 0x67, 0x67, 0x99, 0xca, 0, 0, 0xdc, 0x05, 0, 0])

    private func withFolder(_ body: (URL) async throws -> Void) async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try await body(folder)
    }

    @Test func shouldStartWithTheListAndNothingDownloaded() async throws {
        try await withFolder { folder in
            let store = ModelStore(folder: folder)
            #expect(store.models == SpeechModel.catalogue)
            #expect(store.status(of: SpeechModel.standard.fileName) == .missing)
        }
    }

    @Test func shouldUseAModelAddedFromAFile() async throws {
        try await withFolder { folder in
            let file = folder.appending(path: "ggml-mine.bin")
            try whisper.write(to: file)
            let store = ModelStore(folder: folder.appending(path: "models"))
            var used: [String] = []
            store.onInstall = { used.append($0.name) }
            try await store.add(file: file)
            #expect(used == ["mine"])
            #expect(store.status(of: "ggml-mine.bin") == .ready)
            #expect(FileManager.default.fileExists(atPath: file.path))
            #expect(ModelStore(folder: folder.appending(path: "models")).status(of: "ggml-mine.bin") == .ready)
            try await store.add(file: file)
            #expect(store.models.filter { $0.name == "mine" }.count == 1)
        }
    }

    @Test func shouldKeepAFileThatIsAlreadyInTheFolder() async throws {
        try await withFolder { folder in
            let file = folder.appending(path: "ggml-mine.bin")
            let store = ModelStore(folder: folder)
            try whisper.write(to: file)
            try await store.add(file: file)
            #expect(try Data(contentsOf: file) == whisper)
            #expect(store.status(of: "ggml-mine.bin") == .ready)
        }
    }

    @Test func shouldKeepBothModelsWithTheSameName() async throws {
        try await withFolder { folder in
            let file = folder.appending(path: "ggml-model.bin")
            let store = ModelStore(folder: folder.appending(path: "models"))
            var used: [String] = []
            store.onInstall = { used.append($0.name) }
            try whisper.write(to: file)
            try await store.add(file: file)
            try (whisper + Data([1])).write(to: file)
            try await store.add(file: file)
            try await store.add(file: file)
            #expect(used == ["model", "model 2", "model 2"])
            #expect(try Data(contentsOf: folder.appending(path: "models/ggml-model.bin")) == whisper)
        }
    }

    @Test func shouldUseAnInstalledModelInsteadOfDownloadingItAgain() async throws {
        try await withFolder { folder in
            let name = "a--b--ggml-mine.bin"
            try whisper.write(to: folder.appending(path: name))
            let store = ModelStore(folder: folder)
            var used: [String] = []
            store.onInstall = { used.append($0.fileName) }
            store.download(SpeechModel(fileName: name, name: "mine", detail: "", byteCount: 12, sha256: "00", downloadURL: URL(string: "http://127.0.0.1:1")))
            #expect(used == [name])
            #expect(store.status(of: name) == .ready)
        }
    }

    @Test func shouldCopyTheFileBehindALink() async throws {
        try await withFolder { folder in
            try whisper.write(to: folder.appending(path: "blob"))
            let link = folder.appending(path: "ggml-linked.bin")
            try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "blob")
            let store = ModelStore(folder: folder.appending(path: "models"))
            try await store.add(file: link)
            #expect(try Data(contentsOf: folder.appending(path: "models/ggml-linked.bin")) == whisper)
        }
    }

    @Test func shouldTryARejectedFileAgain() async throws {
        try await withFolder { folder in
            try whisper.write(to: folder.appending(path: "ggml-mine.bin"))
            let store = ModelStore(folder: folder)
            store.reject("ggml-mine.bin", "It broke.")
            #expect(store.status(of: "ggml-mine.bin") == .failed("It broke."))
            store.retry(try #require(store.models.last))
            #expect(store.status(of: "ggml-mine.bin") == .ready)
        }
    }

    @Test func shouldRefuseAFileThatIsNotAModel() async throws {
        try await withFolder { folder in
            let file = folder.appending(path: "pytorch_model.bin")
            try Data("PK something else".utf8).write(to: file)
            let store = ModelStore(folder: folder.appending(path: "models"))
            await #expect(throws: ModelFormat.Unsupported.self) { try await store.add(file: file) }
            #expect(store.models == SpeechModel.catalogue)
        }
    }

    @Test func shouldRefuseAFakeOfAListedModel() async throws {
        try await withFolder { folder in
            let file = folder.appending(path: SpeechModel.standard.fileName)
            try whisper.write(to: file)
            let store = ModelStore(folder: folder.appending(path: "models"))
            await #expect(throws: SpeechModel.Damaged.self) { try await store.add(file: file) }
            #expect(store.status(of: SpeechModel.standard.fileName) == .missing)
        }
    }

    @Test func shouldAddAModelWithoutABinEnding() async throws {
        try await withFolder { folder in
            let file = folder.appending(path: "my model.ggml")
            try whisper.write(to: file)
            let store = ModelStore(folder: folder.appending(path: "models"))
            try await store.add(file: file)
            #expect(store.models.last?.name == "my model")
        }
    }
}
