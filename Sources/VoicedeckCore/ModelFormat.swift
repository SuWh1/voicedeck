import Foundation

public enum ModelFormat: Sendable {
    case whisper, parakeet

    public struct Unsupported: LocalizedError {
        public var errorDescription: String? {
            "Voicedeck can't run this file. It needs a Whisper or Parakeet model made for whisper.cpp, usually named ggml-something.bin."
        }
    }

    public static let headerSize = 12
    private static let magic: Int32 = 0x6767_6d6c
    // whisper.cpp gives both formats the same first bytes, so the vocabulary size tells them apart.
    private static let whisperVocabulary: ClosedRange<Int32> = 51_864...52_000
    private static let parakeetVocabulary: ClosedRange<Int32> = 1_000...8_192

    public init(header: Data) throws {
        guard header.count >= Self.headerSize else { throw Unsupported() }
        let values = header.withUnsafeBytes { bytes in
            (0..<2).map { Int32(littleEndian: bytes.loadUnaligned(fromByteOffset: $0 * 4, as: Int32.self)) }
        }
        guard values[0] == Self.magic else { throw Unsupported() }
        switch values[1] {
        case Self.whisperVocabulary: self = .whisper
        case Self.parakeetVocabulary: self = .parakeet
        default: throw Unsupported()
        }
    }

    public init(file: URL) throws {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        try self.init(header: try handle.read(upToCount: Self.headerSize) ?? Data())
    }
}
