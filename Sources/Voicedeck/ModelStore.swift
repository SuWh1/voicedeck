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

    private(set) var status: Status
    @ObservationIgnored private let destination: URL
    @ObservationIgnored private var task: URLSessionDownloadTask?
    @ObservationIgnored private var progress: NSKeyValueObservation?

    init(destination: URL = AppEnvironment.modelURL) {
        self.destination = destination
        let size = try? FileManager.default.attributesOfItem(atPath: destination.path)[.size] as? Int64
        status = size == SpeechModel.byteCount ? .ready : .missing
    }

    func download() {
        guard task == nil else { return }
        status = .downloading(0)
        let destination = destination
        let task = URLSession.shared.downloadTask(with: SpeechModel.downloadURL) { file, response, error in
            let result = Result {
                if let error { throw error }
                guard let file, (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                try SpeechModel.install(file, to: destination)
            }
            Task { @MainActor in self.finish(result) }
        }
        progress = task.progress.observe(\.fractionCompleted) { progress, _ in
            let fraction = progress.fractionCompleted
            Task { @MainActor in self.advance(to: fraction) }
        }
        self.task = task
        task.resume()
    }

    func cancel() {
        task?.cancel()
    }

    func reject(_ reason: String) {
        status = .failed(reason)
    }

    private func advance(to fraction: Double) {
        guard case .downloading = status else { return }
        status = .downloading(fraction)
    }

    private func finish(_ result: Result<Void, Error>) {
        task = nil
        progress = nil
        switch result {
        case .success: status = .ready
        case .failure(URLError.cancelled): status = .missing
        case .failure(let error):
            Log.app.error("Model download failed: \(error.localizedDescription, privacy: .public)")
            status = .failed(error.localizedDescription)
        }
    }
}
