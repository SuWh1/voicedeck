import Foundation

public enum SpeechServerError: LocalizedError, Equatable {
    case badAddress, notEncrypted, unreachable(String), refused(Int, String?), notASpeechServer

    public var errorDescription: String? {
        switch self {
        case .badAddress: "This server address is not complete. It should look like localhost:8000 or https://api.example.com/v1."
        case .notEncrypted: "Use an address that starts with https. Otherwise anyone on the way could listen in."
        case .unreachable(let host): "No answer from \(host). Is the server running?"
        case .refused(401, _), .refused(403, _): "The server did not accept the API key."
        case .refused(404, _): "The server does not know this. Check the address and the model name."
        case .refused(413, _): "The recording is too long for this server."
        case .refused(429, _): "You reached the limit of this server. Try again later."
        case .refused(let status, let reason): "The server answered with an error: \(reason ?? "code \(status)")"
        case .notASpeechServer: "This address answers, but it is not a speech server."
        }
    }
}

public struct SpeechServer: Codable, Equatable, Sendable {
    public let address: String
    public let model: String

    public init(address: String, model: String) {
        self.address = address
        self.model = String(model.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) })
            .trimmingCharacters(in: .whitespaces)
    }

    public var endpoint: URL {
        get throws {
            var parts = try components
            let path = parts.path.split(separator: "/").joined(separator: "/")
            if path.hasSuffix(Self.operation) {
                parts.path = "/\(path)"
            } else {
                parts.path = "/\(path.isEmpty ? "v1" : path)/\(Self.operation)"
            }
            guard let url = parts.url else { throw SpeechServerError.badAddress }
            return url
        }
    }

    public var host: String {
        (try? components.host) ?? address
    }

    public var isOnThisMac: Bool {
        (try? components.host).map(Self.isThisMac) ?? false
    }

    public var isEncrypted: Bool {
        (try? components.scheme) == "https"
    }

    public var keyName: String {
        get throws {
            let parts = try components
            return "\(parts.scheme ?? "")://\(parts.host ?? "")\(parts.port.map { ":\($0)" } ?? "")"
        }
    }

    public func request(samples: [Float], languages: [String], key: String?) throws -> URLRequest {
        var request = URLRequest(url: try endpoint, timeoutInterval: 60)
        request.httpMethod = "POST"
        if let key, !key.isEmpty { request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        let boundary = "voicedeck-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        let fields = [("model", model), ("response_format", "json")] + languageFields(languages)
        let form = fields.map { "--\(boundary)\r\nContent-Disposition: form-data; name=\"\($0)\"\r\n\r\n\($1)\r\n" }.joined()
        let file = "--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"speech.wav\"\r\nContent-Type: audio/wav\r\n\r\n"
        request.httpBody = Data((form + file).utf8) + WaveFile.data(samples) + Data("\r\n--\(boundary)--\r\n".utf8)
        return request
    }

    public static func text(from body: Data, status: Int) throws -> String {
        struct Answer: Decodable { let text: String }
        struct Problem: Decodable {
            struct Details: Decodable { let message: String }
            let error: Details
        }
        guard status == 200 else {
            let reason = (try? JSONDecoder().decode(Problem.self, from: body))?.error.message
            throw SpeechServerError.refused(status, reason.map { String($0.prefix(200)) })
        }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: body) else { throw SpeechServerError.notASpeechServer }
        return Transcript.clean(answer.text)
    }

    private static let operation = "audio/transcriptions"

    // Most servers take one language and detect it when none is given; gpt-transcribe takes the whole list.
    private func languageFields(_ languages: [String]) -> [(String, String)] {
        if model.hasPrefix("gpt-transcribe") { return languages.map { ("languages[]", $0) } }
        return languages.count == 1 ? [("language", languages[0])] : []
    }

    private var components: URLComponents {
        get throws {
            let text = address.trimmingCharacters(in: .whitespacesAndNewlines)
            let hasScheme = text.contains("://")
            guard var parts = URLComponents(string: hasScheme ? text : "https://\(text)"),
                  let host = parts.host, !host.isEmpty, !host.contains("%"), !host.contains(" "), parts.user == nil, parts.password == nil else {
                throw SpeechServerError.badAddress
            }
            if !hasScheme, Self.isPrivate(host) { parts.scheme = "http" }
            parts.scheme = parts.scheme?.lowercased()
            parts.query = nil
            parts.fragment = nil
            switch parts.scheme {
            case "https": return parts
            case "http" where Self.isPrivate(host): return parts
            case "http": throw SpeechServerError.notEncrypted
            default: throw SpeechServerError.badAddress
            }
        }
    }

    private static func isThisMac(_ host: String) -> Bool {
        ["localhost", "[::1]", "::1"].contains(host.lowercased()) || octets(of: host)?.first == 127
    }

    private static func isPrivate(_ host: String) -> Bool {
        if isThisMac(host) || host.lowercased().hasSuffix(".local") { return true }
        guard let octets = octets(of: host) else { return false }
        return switch (octets[0], octets[1]) {
        case (10, _), (192, 168), (172, 16...31): true
        default: false
        }
    }

    private static func octets(of host: String) -> [UInt8]? {
        let parts = host.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { UInt8($0) }
        return parts.count == 4 && numbers.count == 4 ? numbers : nil
    }
}
