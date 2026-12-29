import Foundation
import Testing
@testable import VoicedeckCore

@Suite struct ModelFormatTests {
    private func header(_ values: [Int32]) -> Data {
        values.reduce(into: Data()) { data, value in withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
    }

    private let magic: Int32 = 0x6767_6d6c

    @Test func shouldRecognizeWhisper() throws {
        #expect(try ModelFormat(header: header([magic, 51866, 1500, 1280])) == .whisper)
        #expect(try ModelFormat(header: header([magic, 51864, 1500, 384])) == .whisper)
    }

    @Test func shouldRecognizeParakeet() throws {
        #expect(try ModelFormat(header: header([magic, 8192, 0, 1024])) == .parakeet)
    }

    @Test func shouldExplainThatOtherFilesDoNotWork() {
        let others = [Data("GGUF\u{3}\0\0\0\0\0\0\0\0\0\0\0".utf8), Data("<!doctype html><html>".utf8), Data("PK\u{3}\u{4}pytorch_model".utf8),
                      Data(), header([magic]), header([magic, 32000, 0, 0])]
        for other in others {
            #expect(throws: ModelFormat.Unsupported.self) { try ModelFormat(header: other) }
        }
    }

    @Test func shouldReadTheHeaderOfAFile() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try (header([magic, 51866, 1500, 1280]) + Data(count: 5000)).write(to: file)
        #expect(try ModelFormat(file: file) == .whisper)
    }
}
