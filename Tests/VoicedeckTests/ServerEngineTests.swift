import Foundation
import Network
import Testing
@testable import Voicedeck
@testable import VoicedeckCore

@Suite struct ServerEngineTests {
    @Test func shouldGetTheTextFromAServer() async throws {
        let server = try await FakeServer(answer: "HTTP/1.1 200 OK\r\nContent-Length: 22\r\nConnection: close\r\n\r\n{\"text\":\"Hello there\"}\n")
        let engine = ServerEngine(server: SpeechServer(address: "127.0.0.1:\(server.port)", model: "m")) { "secret" }
        #expect(try await engine.transcribe([0.1, 0.2], languages: ["en"]) == "Hello there")
        let request = await server.request
        #expect(request.hasPrefix("POST /v1/audio/transcriptions HTTP/1.1"))
        #expect(request.contains("Authorization: Bearer secret"))
    }

    @Test func shouldNotFollowARedirect() async throws {
        let other = try await FakeServer(answer: "HTTP/1.1 200 OK\r\nContent-Length: 13\r\nConnection: close\r\n\r\n{\"text\":\"no\"}")
        let location = "http://127.0.0.1:\(other.port)/"
        let server = try await FakeServer(answer: "HTTP/1.1 307 Moved\r\nLocation: \(location)\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
        let engine = ServerEngine(server: SpeechServer(address: "127.0.0.1:\(server.port)", model: "m")) { "secret" }
        await #expect(throws: SpeechServerError.refused(307, nil)) { try await engine.check() }
        #expect(await other.request.isEmpty)
    }

    @Test func shouldSayWhenTheKeyCannotBeRead() async throws {
        let engine = ServerEngine(server: SpeechServer(address: "127.0.0.1:1", model: "m")) { throw Keychain.Failure(status: errSecAuthFailed) }
        await #expect(throws: Keychain.Failure.self) { try await engine.check() }
    }

    @Test func shouldSayWhenNothingAnswers() async throws {
        let engine = ServerEngine(server: SpeechServer(address: "127.0.0.1:1", model: "m")) { nil }
        await #expect(throws: SpeechServerError.unreachable("127.0.0.1")) { try await engine.check() }
    }
}

private actor FakeServer {
    private(set) var request = ""
    nonisolated let port: UInt16
    private let listener: NWListener

    init(answer: String) async throws {
        let listener = try NWListener(using: .tcp, on: .any)
        let (connections, incoming) = AsyncStream.makeStream(of: NWConnection.self)
        listener.newConnectionHandler = { incoming.yield($0) }
        await withCheckedContinuation { ready in
            listener.stateUpdateHandler = { if case .ready = $0 { ready.resume() } }
            listener.start(queue: .global())
        }
        self.listener = listener
        port = listener.port?.rawValue ?? 0
        Task { for await connection in connections { await self.reply(to: connection, with: answer) } }
    }

    deinit { listener.cancel() }

    private func reply(to connection: NWConnection, with answer: String) async {
        connection.start(queue: .global())
        while !request.hasSuffix("--\r\n") {
            let part = await withCheckedContinuation { received in
                connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { data, _, _, _ in received.resume(returning: data) }
            }
            guard let part, !part.isEmpty else { return }
            request += String(decoding: part, as: UTF8.self)
        }
        connection.send(content: Data(answer.utf8), completion: .contentProcessed { _ in connection.cancel() })
    }
}
