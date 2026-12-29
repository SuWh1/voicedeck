import Foundation

public enum HuggingFaceError: LocalizedError {
    case badLink, noModel, notFound

    public var errorDescription: String? {
        switch self {
        case .badLink: "Paste a link to a model on huggingface.co."
        case .noModel: "This page has no file Voicedeck can run. Look for a version of the model with \"ggml\" in its name."
        case .notFound: "Hugging Face has no public model at this link."
        }
    }
}

public struct HuggingFaceLink: Equatable, Sendable {
    let repository: String
    let revision: String
    let file: String?
}

extension HuggingFaceLink {
    public init(_ text: String) throws {
        var rest = text.trimmingCharacters(in: .whitespacesAndNewlines)[...]
        if let page = rest.firstMatch(of: /^(?:https?:\/\/)?(?:www\.)?(?:huggingface\.co|hf\.co)\//.ignoresCase()) {
            rest = rest[page.range.upperBound...]
        }
        let path = rest.prefix { $0 != "?" && $0 != "#" }
        let parts = path.split(separator: "/").map { $0.removingPercentEncoding ?? String($0) }
        guard parts.count >= 2, parts[0...1].allSatisfy(Self.isName), !["datasets", "spaces"].contains(parts[0]) else {
            throw HuggingFaceError.badLink
        }
        repository = "\(parts[0])/\(parts[1])"
        guard parts.count > 3, ["tree", "blob", "resolve"].contains(parts[2]) else {
            (revision, file) = ("main", nil)
            return
        }
        revision = parts[3]
        file = parts[2] == "tree" || parts.count == 4 ? nil : parts[4...].joined(separator: "/")
    }

    public var fileListURL: URL {
        Self.site.appending(path: "api/models/\(repository)/tree/\(revision)").appending(queryItems: [URLQueryItem(name: "recursive", value: "true")])
    }

    public func models(in listing: Data) throws -> [SpeechModel] {
        struct Entry: Decodable {
            struct Storage: Decodable { let oid: String }
            let path: String
            let size: Int64
            let lfs: Storage?
        }
        let models = try JSONDecoder().decode([Entry].self, from: listing)
            .filter { file == nil ? $0.path.hasSuffix(".bin") && Self.baseName($0.path).contains("ggml") : $0.path == file }
            .sorted { $0.size < $1.size }
            .compactMap { entry in entry.lfs.map { model(path: entry.path, byteCount: entry.size, sha256: $0.oid) } }
        guard !models.isEmpty else { throw HuggingFaceError.noModel }
        return models
    }

    static func origin(ofFileNamed name: String) -> (repository: String, file: String)? {
        let parts = name.split(separator: "--", maxSplits: 2).map(String.init)
        return parts.count == 3 ? ("\(parts[0])/\(parts[1])", parts[2]) : nil
    }

    private static let site = URL(string: "https://huggingface.co")!

    private static func isName(_ text: String) -> Bool {
        text.wholeMatch(of: /[A-Za-z0-9_][A-Za-z0-9._-]*/) != nil && !text.contains("..")
    }

    private static func baseName(_ path: String) -> String {
        (path as NSString).lastPathComponent
    }

    private func model(path: String, byteCount: Int64, sha256: String) -> SpeechModel {
        if let known = SpeechModel.catalogue.first(where: { $0.sha256 == sha256 }) { return known }
        return SpeechModel(
            fileName: "\(repository)/\(path)".replacing("/", with: "--"),
            name: SpeechModel.displayName(path), detail: "From \(repository)", byteCount: byteCount, sha256: sha256,
            downloadURL: Self.site.appending(path: "\(repository)/resolve/\(revision)/\(path)")
        )
    }
}
