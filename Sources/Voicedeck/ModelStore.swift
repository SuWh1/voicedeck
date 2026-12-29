import Foundation
import Observation
import VoicedeckCore

@MainActor @Observable
final class ModelStore {
    enum Status: Equatable {
        case missing, ready
        case downloading(Double)
        case failed(String)
    }

    private struct Download {
        let task: URLSessionDownloadTask
        let progress: NSKeyValueObservation
    }

    private(set) var models: [SpeechModel]
    private var statuses: [String: Status]
    @ObservationIgnored private let folder: URL
    @ObservationIgnored private var downloads: [String: Download] = [:]
    @ObservationIgnored var onInstall: (SpeechModel) -> Void = { _ in }

    init(folder: URL = AppEnvironment.modelsFolder) {
        self.folder = folder
        let models = SpeechModel.catalogue + SpeechModel.added(in: folder)
        self.models = models
        statuses = Dictionary(uniqueKeysWithValues: models.map { model in
            let size = try? folder.appending(path: model.fileName).resourceValues(forKeys: [.fileSizeKey]).fileSize
            return (model.fileName, size.map(Int64.init) == model.byteCount ? .ready : .missing)
        })
    }

    func status(of fileName: String) -> Status {
        statuses[fileName] ?? .missing
    }

    func find(_ link: String) async throws -> [SpeechModel] {
        let link = try HuggingFaceLink(link)
        let (listing, response) = try await URLSession.shared.data(from: link.fileListURL)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw HuggingFaceError.notFound }
        let found = try link.models(in: listing)
        let usable = await Self.usable(found)
        guard !usable.isEmpty else { throw HuggingFaceError.noModel }
        return usable
    }

    func download(_ model: SpeechModel) {
        guard status(of: model.fileName) != .ready else { return onInstall(model) }
        guard downloads[model.fileName] == nil, let url = model.downloadURL else { return }
        if !models.contains(where: { $0.fileName == model.fileName }) { models.append(model) }
        statuses[model.fileName] = .downloading(0)
        let destination = folder.appending(path: model.fileName)
        let task = URLSession.shared.downloadTask(with: url) { file, response, error in
            let result = Result {
                if let error { throw error }
                guard let file, (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                _ = try ModelFormat(file: file)
                try SpeechModel.install(file, to: destination, sha256: model.sha256)
            }
            Task { @MainActor in self.finish(model, result) }
        }
        let progress = task.progress.observe(\.fractionCompleted) { progress, _ in
            let fraction = progress.fractionCompleted
            Task { @MainActor in self.advance(model, to: fraction) }
        }
        downloads[model.fileName] = Download(task: task, progress: progress)
        task.resume()
    }

    func cancel(_ model: SpeechModel) {
        downloads[model.fileName]?.task.cancel()
    }

    func add(file: URL) async throws {
        let folder = folder
        let fileName = try await Task.detached { try Self.copy(file.resolvingSymlinksInPath(), named: file, into: folder) }.value
        guard let model = (SpeechModel.catalogue + SpeechModel.added(in: folder)).first(where: { $0.fileName == fileName }) else { return }
        models = models.contains { $0.id == model.id } ? models.map { $0.id == model.id ? model : $0 } : models + [model]
        finish(model, .success(()))
    }

    func remove(_ model: SpeechModel) throws {
        let file = folder.appending(path: model.fileName)
        if FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.trashItem(at: file, resultingItemURL: nil)
        }
        forget(model)
    }

    func retry(_ model: SpeechModel) {
        if model.downloadURL != nil { download(model) } else { finish(model, .success(())) }
    }

    func reject(_ fileName: String, _ reason: String) {
        statuses[fileName] = .failed(reason)
    }

    private nonisolated static func copy(_ file: URL, named original: URL, into folder: URL) throws -> String {
        _ = try ModelFormat(file: file)
        let files = FileManager.default
        let name = original.deletingPathExtension().lastPathComponent
        let names = ["\(name).bin"] + (2...99).map { "\(name) \($0).bin" }
        for fileName in names {
            let destination = folder.appending(path: fileName)
            if files.contentsEqual(atPath: file.path, andPath: destination.path) { return fileName }
            guard !files.fileExists(atPath: destination.path) else { continue }
            let copy = files.temporaryDirectory.appending(path: UUID().uuidString)
            defer { try? files.removeItem(at: copy) }
            try files.copyItem(at: file, to: copy)
            try SpeechModel.install(copy, to: destination, sha256: SpeechModel.catalogue.first { $0.fileName == fileName }?.sha256)
            return fileName
        }
        throw CocoaError(.fileWriteFileExists)
    }

    private nonisolated static func usable(_ models: [SpeechModel]) async -> [SpeechModel] {
        let names = await withTaskGroup(of: String?.self) { group in
            for model in models { group.addTask { await isUsable(model) ? model.fileName : nil } }
            var names = Set<String>()
            for await case let name? in group { names.insert(name) }
            return names
        }
        return models.filter { names.contains($0.fileName) }
    }

    private nonisolated static func isUsable(_ model: SpeechModel) async -> Bool {
        guard let url = model.downloadURL else { return false }
        var request = URLRequest(url: url)
        request.setValue("bytes=0-\(ModelFormat.headerSize - 1)", forHTTPHeaderField: "Range")
        guard let (header, response) = try? await URLSession.shared.data(for: request) else { return false }
        return (response as? HTTPURLResponse)?.statusCode == 206 && (try? ModelFormat(header: header)) != nil
    }

    private func forget(_ model: SpeechModel) {
        statuses[model.fileName] = .missing
        if !SpeechModel.catalogue.contains(model) { models.removeAll { $0.fileName == model.fileName } }
    }

    private func advance(_ model: SpeechModel, to fraction: Double) {
        guard case .downloading = status(of: model.fileName) else { return }
        statuses[model.fileName] = .downloading(fraction)
    }

    private func finish(_ model: SpeechModel, _ result: Result<Void, Error>) {
        downloads[model.fileName] = nil
        switch result {
        case .success:
            statuses[model.fileName] = .ready
            onInstall(model)
        case .failure(URLError.cancelled): forget(model)
        case .failure(let error):
            Log.app.error("Model download failed: \(error.localizedDescription, privacy: .public)")
            statuses[model.fileName] = .failed(error.localizedDescription)
        }
    }
}
