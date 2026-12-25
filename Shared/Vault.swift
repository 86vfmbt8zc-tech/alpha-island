import Foundation
import Security

/// The settings in the phone's keychain, where the app puts them and the keyboard finds them.
/// No group is named: a sideloading signer gives the app and its keyboard the same entitlements, so both
/// fall into the same default group. Where a signer does not, nothing is found and the other ways remain
/// (the copied key, and the line in the text field, see `Handshake`).
enum Vault {
    private static let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "lawha.teaching",
        kSecAttrAccount: "owner",
    ]

    private static let health: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: "lawha.health",
        kSecAttrAccount: "owner",
    ]

    static func read() -> Teaching? { load(item) }
    static func readHealth() -> Health? { load(health) }
    static func write(_ h: Health) { save(h, health) }

    private static func load<T: Decodable>(_ item: [CFString: Any]) -> T? {
        var q = item
        q[kSecReturnData] = true
        q[kSecMatchLimit] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    @discardableResult
    static func write(_ t: Teaching) -> Bool { save(t, item) }

    @discardableResult
    private static func save(_ t: some Encodable, _ item: [CFString: Any]) -> Bool {
        guard let data = try? JSONEncoder().encode(t) else { return false }
        let new: [CFString: Any] = [kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status = SecItemUpdate(item as CFDictionary, new as CFDictionary)
        if status == errSecItemNotFound {
            return SecItemAdd(item.merging(new) { $1 } as CFDictionary, nil) == errSecSuccess
        }
        return status == errSecSuccess
    }
}
