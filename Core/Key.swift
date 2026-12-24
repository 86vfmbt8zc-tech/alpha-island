import Foundation
import Security

/// The Gemini key, in the phone's keychain. No group is named: a sideloading signer gives the app and its extensions
/// the same entitlements, so they share the default one. Where it does not, each asks for the key once.
enum Key {
    private static func query(_ service: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: "owner"]
    }

    private static func data(_ service: String) -> Data? {
        var q = query(service)
        q[kSecReturnData] = true
        q[kSecMatchLimit] = kSecMatchLimitOne
        var found: CFTypeRef?
        return SecItemCopyMatching(q as CFDictionary, &found) == errSecSuccess ? found as? Data : nil
    }

    static func read() -> String {
        if let d = data("turjuman.key"), let s = String(data: d, encoding: .utf8), !s.isEmpty { return s }
        // The same person's keyboard, «لوحة ألفا», may have it already, when both are signed alike.
        if let d = data("lawha.teaching"), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let s = o["key"] as? String { return s }
        return ""
    }

    static func write(_ key: String) {
        let new: [CFString: Any] = [kSecValueData: Data(key.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        if SecItemUpdate(query("turjuman.key") as CFDictionary, new as CFDictionary) == errSecItemNotFound {
            SecItemAdd(query("turjuman.key").merging(new) { $1 } as CFDictionary, nil)
        }
    }

    /// The key in a pasted text, or nil when there is none.
    static func find(in text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        #if targetEnvironment(simulator)
        if t.hasPrefix("test-") { return t }
        #endif
        let good = (t.hasPrefix("AIza") || t.hasPrefix("AQ.")) && (30...200).contains(t.count) && t.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) }
        return good ? t : nil
    }
}
