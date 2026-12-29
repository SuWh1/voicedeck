import Foundation

public enum TalkKey: String, Codable, CaseIterable, Sendable {
    case rightCommand, rightOption, globe

    public var name: String {
        switch self {
        case .rightCommand: "Right ⌘"
        case .rightOption: "Right ⌥"
        case .globe: "Globe (fn)"
        }
    }
}

public enum SpeechSource: Equatable, Sendable {
    case model(String), server(SpeechServer)
}

public struct Preferences: Codable, Equatable, Sendable {
    public static let key = "preferences"

    public var talkKey: TalkKey
    public var languages: [String]
    public var playsSounds: Bool
    public var showsIdlePill: Bool
    public var replacements: [Replacement]
    public var model: String
    public var server: SpeechServer?
    public var usesServer: Bool
    public var historyLimit: Int

    public init(
        talkKey: TalkKey = .rightCommand, languages: [String] = [], playsSounds: Bool = true,
        showsIdlePill: Bool = false, replacements: [Replacement] = [],
        model: String = SpeechModel.standard.fileName, server: SpeechServer? = nil, usesServer: Bool = false,
        historyLimit: Int = 20
    ) {
        self.talkKey = talkKey
        self.languages = languages
        self.playsSounds = playsSounds
        self.showsIdlePill = showsIdlePill
        self.replacements = replacements
        self.model = model
        self.server = server
        self.usesServer = usesServer
        self.historyLimit = historyLimit
    }

    public var source: SpeechSource {
        if usesServer, let server { .server(server) } else { .model(model) }
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let standard = Preferences()
        talkKey = try values.decodeIfPresent(TalkKey.self, forKey: .talkKey) ?? standard.talkKey
        languages = try values.decodeIfPresent([String].self, forKey: .languages) ?? standard.languages
        playsSounds = try values.decodeIfPresent(Bool.self, forKey: .playsSounds) ?? standard.playsSounds
        showsIdlePill = try values.decodeIfPresent(Bool.self, forKey: .showsIdlePill) ?? standard.showsIdlePill
        replacements = try values.decodeIfPresent([Replacement].self, forKey: .replacements) ?? standard.replacements
        model = try values.decodeIfPresent(String.self, forKey: .model) ?? standard.model
        server = try values.decodeIfPresent(SpeechServer.self, forKey: .server)
        usesServer = try values.decodeIfPresent(Bool.self, forKey: .usesServer) ?? standard.usesServer
        historyLimit = try values.decodeIfPresent(Int.self, forKey: .historyLimit) ?? standard.historyLimit
    }

    public static func load(from defaults: UserDefaults) -> Preferences {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Preferences.self, from: $0) } ?? Preferences()
    }

    public func save(to defaults: UserDefaults) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    public static func languages(preferred: [String], supported: [String]) -> [String] {
        let codes = preferred.compactMap { Locale(identifier: $0).language.languageCode?.identifier }
        return ["en"] + supported.filter { $0 != "en" && codes.contains($0) }
    }
}
