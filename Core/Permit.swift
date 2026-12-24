import Foundation

/// What the certificate this app was signed with allows. iOS lists an app among the translators only with Apple's permission for it.
enum Permit {
    case yes, no
    /// Not signed the way a sideloaded app is, so there is nothing to read.
    case unknown

    static let translator: Permit = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"), let data = try? Data(contentsOf: url),
              let a = data.range(of: Data("<?xml".utf8)), let b = data.range(of: Data("</plist>".utf8), in: a.lowerBound..<data.endIndex),
              let all = try? PropertyListSerialization.propertyList(from: data[a.lowerBound..<b.upperBound], format: nil) as? [String: Any],
              let rights = all["Entitlements"] as? [String: Any] else { return .unknown }
        return rights["com.apple.developer.translation-app"] != nil ? .yes : .no
    }()
}
