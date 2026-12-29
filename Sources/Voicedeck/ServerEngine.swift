import Foundation
import VoicedeckCore

struct ServerEngine: SpeechEngine {
    let server: SpeechServer
    let key: @Sendable () throws -> String?

    func transcribe(_ speech: [Float], languages: [String]) async throws -> String {
        let request = try server.request(samples: Audio.padded(speech), languages: languages, key: try key())
        do {
            let (body, response) = try await URLSession.shared.data(for: request, delegate: NoRedirects())
            return try SpeechServer.text(from: body, status: (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch let error as URLError where Self.unreachable.contains(error.code) {
            throw SpeechServerError.unreachable(request.url?.host() ?? server.address)
        }
    }

    // A server may be off or offline when Voicedeck starts, so it is only asked when you talk.
    func warmUp() {}

    func check() async throws {
        _ = try await transcribe([], languages: ["en"])
    }

    private static let unreachable: Set<URLError.Code> = [
        .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed, .timedOut, .notConnectedToInternet, .networkConnectionLost,
    ]
}

// A redirect could carry your voice to a server you did not choose.
private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }
}
