import Foundation
import LynkKeyShared
import Security

/// Where the keys of the AI services are; memory in tests.
public protocol KeyStoring: Sendable {
    /// The key kept for `service`; nil when there is none, or when it was kept for another address:
    /// any process can change the settings, and must not send a key elsewhere that way.
    func key(for service: AIService) -> String?
    func keep(_ key: String, for service: AIService) -> Bool
    func remove(_ id: String)
}

/// The login Keychain, in items only the refine helper made and reads.
public struct KeychainKeys: KeyStoring {
    private let name: String

    public init(name: String) { self.name = name }

    private struct Kept: Codable {
        var address: String
        var key: String
    }

    private func item(_ id: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword, kSecAttrService: name, kSecAttrAccount: id,
        ]
    }

    public func key(for service: AIService) -> String? {
        var query = item(service.id)
        query[kSecReturnData] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess,
            let data = found as? Data,
            let kept = try? JSONDecoder().decode(Kept.self, from: data),
            let url = service.url, kept.address == url.absoluteString
        else { return nil }
        return kept.key
    }

    public func keep(_ key: String, for service: AIService) -> Bool {
        guard let url = service.url,
            let data = try? JSONEncoder().encode(Kept(address: url.absoluteString, key: key))
        else { return false }
        let query = item(service.id)
        let changed = SecItemUpdate(
            query as CFDictionary, [kSecValueData: data] as CFDictionary)
        guard changed == errSecItemNotFound else { return changed == errSecSuccess }
        var new = query
        new[kSecValueData] = data
        new[kSecAttrLabel] = "Lynk Key – \(service.name)"
        return SecItemAdd(new as CFDictionary, nil) == errSecSuccess
    }

    public func remove(_ id: String) {
        SecItemDelete(item(id) as CFDictionary)
    }
}
