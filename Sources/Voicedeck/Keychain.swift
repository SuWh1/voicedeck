import Foundation
import Security
import VoicedeckCore

enum Keychain {
    struct Failure: LocalizedError {
        let status: OSStatus
        var errorDescription: String? {
            "The keychain did not work: \(SecCopyErrorMessageString(status, nil) as String? ?? "code \(status)")"
        }
    }

    static func key(for server: SpeechServer) throws -> String? {
        var query = try item(for: server)
        query[kSecReturnData] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw Failure(status: status) }
        return (result as? Data).map { String(decoding: $0, as: UTF8.self) }
    }

    static func save(_ key: String, for server: SpeechServer) throws {
        let item = try item(for: server)
        let removed = SecItemDelete(item as CFDictionary)
        guard removed == errSecSuccess || removed == errSecItemNotFound else { throw Failure(status: removed) }
        guard !key.isEmpty else { return }
        let added = SecItemAdd(item.merging([kSecValueData: Data(key.utf8)]) { $1 } as CFDictionary, nil)
        guard added == errSecSuccess else { throw Failure(status: added) }
    }

    private static func item(for server: SpeechServer) throws -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "Voicedeck", kSecAttrAccount: try server.keyName]
    }
}
