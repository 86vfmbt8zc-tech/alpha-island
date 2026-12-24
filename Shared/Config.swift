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

    static func line(_ t: Teaching) -> String {
        let body = (try? JSONEncoder().encode(t).base64EncodedString()) ?? ""
        return head + body + tail
    }

    static func read(_ text: String) -> Teaching? {
        guard let a = text.range(of: head), let b = text.range(of: tail, range: a.upperBound..<text.endIndex),
              let data = Data(base64Encoded: String(text[a.upperBound..<b.lowerBound])) else { return nil }
        return try? JSONDecoder().decode(Teaching.self, from: data)
    }
}
