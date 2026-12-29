import CryptoKit
import Foundation

public struct SpeechModel: Identifiable, Equatable, Sendable {
    public struct Damaged: LocalizedError {
        public var errorDescription: String? { "The speech model file is damaged. Please download it again." }
    }

    public let fileName: String
    public let name: String
    public let detail: String
    public let byteCount: Int64
    public let sha256: String?
    public let downloadURL: URL?

    public var id: String { fileName }

    public static func added(in folder: URL) -> [SpeechModel] {
        let known = Set(catalogue.map(\.fileName))
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return files
            .filter { $0.pathExtension == "bin" && !known.contains($0.lastPathComponent) }
            .map { file in
                let origin = HuggingFaceLink.origin(ofFileNamed: file.lastPathComponent)
                return SpeechModel(
                    fileName: file.lastPathComponent,
                    name: displayName(origin?.file ?? file.lastPathComponent),
                    detail: origin.map { "From \($0.repository)" } ?? "Added from a file",
                    byteCount: Int64((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0),
                    sha256: nil, downloadURL: nil
                )
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func displayName(_ path: String) -> String {
        let folders = (path as NSString).deletingPathExtension.replacing("--", with: "/").split(separator: "/")
        let name = folders.last.map { $0.hasPrefix("ggml-") ? $0.dropFirst(5) : $0 } ?? ""
        return (folders.dropLast() + [name]).joined(separator: "/")
    }

    public static func install(_ file: URL, to destination: URL, sha256 expected: String?) throws {
        if let expected { try verify(file, sha256: expected) }
        let files = FileManager.default
        try files.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        if files.fileExists(atPath: destination.path) {
            try files.removeItem(at: destination)
        }
        try files.moveItem(at: file, to: destination)
    }

    public static func verify(_ file: URL, sha256 expected: String) throws {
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
