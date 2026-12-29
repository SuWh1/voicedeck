import CryptoKit
import Foundation

public enum SpeechModel {
    public struct Damaged: LocalizedError {
        public var errorDescription: String? { "The speech model file is damaged. Please download it again." }
    }

    public static let fileName = "ggml-large-v3-turbo-q5_0.bin"
    public static let byteCount: Int64 = 574_041_195
    public static let sha256 = "394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2"
    public static let downloadURL = URL(
        string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/\(fileName)"
    )!

    public static func install(_ file: URL, to destination: URL, sha256 expected: String = sha256) throws {
        try verify(file, sha256: expected)
        let files = FileManager.default
        try files.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        if files.fileExists(atPath: destination.path) {
            try files.removeItem(at: destination)
        }
        try files.moveItem(at: file, to: destination)
    }

    public static func verify(_ file: URL, sha256 expected: String = sha256) throws {
        guard try checksum(of: file) == expected else { throw Damaged() }
    }

    private static func checksum(of file: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hash = SHA256()
        while let chunk = try handle.read(upToCount: 4 << 20), !chunk.isEmpty {
            hash.update(data: chunk)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
