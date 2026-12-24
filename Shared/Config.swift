import Foundation

/// اللغة التي تخرج بها الرسالة عند ضغط «إدخال».
enum Tongue: String, Codable, CaseIterable {
    case german, italian, english, french, fusha

    var name: String {
        switch self {
        case .german: "ألماني"
        case .italian: "إيطالي"
        case .english: "إنجليزي"
        case .french: "فرنسي"
        case .fusha: "فصحى"
        }
    }

    /// What the model is told.
    var prompt: String {
        switch self {
        case .german: "German"
        case .italian: "Italian"
        case .english: "English"
        case .french: "French"
        case .fusha: "Modern Standard Arabic"
        }
    }
}

/// What the app teaches the keyboard: the key and what it should know about its owner.
struct Teaching: Codable, Equatable {
    var key = ""
    var name = ""
    var words: [String] = []
}

/// Sideloaded apps lose App Groups when they are re-signed, so the app hands its settings over
/// through the text field itself: it writes this one line, the keyboard swallows it.
enum Handshake {
    private static let head = "لوحة٪"
    private static let tail = "٪تم"

    static func line(_ t: Teaching) -> String {
        let body = (try? JSONEncoder().encode(t).base64EncodedString()) ?? ""
        return head + body + tail
    }

    static func read(_ text: String) -> Teaching? {
        guard let a = text.range(of: head), let b = text.range(of: tail, range: a.upperBound..<text.endIndex),
              let data = Data(base64Encoded: String(text[a.upperBound..<b.lowerBound])) else { return nil }
        return try? JSONDecoder().decode(Teaching.self, from: data)
    }

    /// The keyboard's answer, read by the app.
    static let ok = "٪وصل٪"
    static let noAccess = "٪مقفل٪"
}
