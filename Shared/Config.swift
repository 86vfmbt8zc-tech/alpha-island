import CoreText
import Foundation

/// The language a message comes out in when Enter is pressed.
enum Tongue: String, Codable, CaseIterable {
    case german, italian, english

    var name: String {
        switch self {
        case .german: "ألماني"
        case .italian: "إيطالي"
        case .english: "إنجليزي"
        }
    }

    /// «إلى …»
    var into: String {
        switch self {
        case .german: "الألمانية"
        case .italian: "الإيطالية"
        case .english: "الإنجليزية"
        }
    }

    /// What the model is told.
    var prompt: String {
        switch self {
        case .german: "German"
        case .italian: "Italian"
        case .english: "English"
        }
    }

    var next: Tongue {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}

/// What the app teaches the keyboard: the key and what it should know about its owner.
struct Teaching: Codable, Equatable {
    var key = ""
    var name = ""
    var words: [String] = []
}

/// Sideloaded apps lose App Groups when they are re-signed, so the app hands its settings over
/// through a text field: the field holds this one line, and the keyboard swallows it.
enum Handshake {
    static let head = "لوحة٪"
    static let tail = "٪تم"
    /// What the keyboard writes after the line once it has the settings; the app then empties its field.
    static let done = "✓"

    static func line(_ t: Teaching) -> String {
        let body = (try? JSONEncoder().encode(t).base64EncodedString()) ?? ""
        return head + body + tail
    }

    static func read(_ text: String) -> Teaching? {
        guard let a = text.range(of: head), let b = text.range(of: tail, range: a.upperBound..<text.endIndex),
              let data = Data(base64Encoded: String(text[a.upperBound..<b.lowerBound])) else { return nil }
        return try? JSONDecoder().decode(Teaching.self, from: data)
    }

    /// Whether this is a Gemini key and nothing else.
    static func isKey(_ text: String) -> Bool {
        #if targetEnvironment(simulator)
        if text.hasPrefix("test-") { return true }
        #endif
        return (text.hasPrefix("AIza") || text.hasPrefix("AQ.")) && (30...200).contains(text.count)
            && text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-_.".contains($0)) }
    }

    /// The settings a copied text brings: the whole line, or only the key.
    static func teaching(in copied: String, now: Teaching) -> Teaching? {
        if let t = read(copied) { return t }
        let key = copied.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isKey(key) else { return nil }
        var t = now
        t.key = key
        return t
    }

    static func isSecret(_ copied: String) -> Bool {
        copied.contains(head) || isKey(copied.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

/// Apple's own Arabic fonts. Some are on every iPhone, the others iOS fetches when an app asks for them.
/// They then belong to the phone, but each process has to ask again before it sees them.
enum AppleFonts {
    static let asked = ["DecoTypeNaskh", "DiwanThuluth", "DiwanKufi", "Farisi", "Waseem"]

    static func has(_ name: String) -> Bool {
        CTFontCopyPostScriptName(CTFontCreateWithName(name as CFString, 20, nil)) as String == name
    }

    static func fetch(_ done: @escaping @MainActor () -> Void = {}) {
        let missing = asked.filter { !has($0) }
        guard !missing.isEmpty else { return }
        let wanted = missing.map { CTFontDescriptorCreateWithNameAndSize($0 as CFString, 20) } as CFArray
        _ = CTFontDescriptorMatchFontDescriptorsWithProgressHandler(wanted, nil) { state, _ in
            if state == .didFinish { DispatchQueue.main.async { MainActor.assumeIsolated { done() } } }
            return true
        }
    }
}
