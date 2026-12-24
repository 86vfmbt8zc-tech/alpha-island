import Foundation

/// What was handed over.
enum Input: Codable, Equatable {
    case text(String)
    case image(Data)          // JPEG
    case pdf(Data)
    case audio(Data)          // WAV

    var media: (type: String, data: Data)? {
        switch self {
        case .text: nil
        case .image(let d): ("image/jpeg", d)
        case .pdf(let d): ("application/pdf", d)
        case .audio(let d): ("audio/wav", d)
        }
    }

    var text: String? { if case .text(let t) = self { t } else { nil } }
    var picture: Data? { if case .image(let d) = self { d } else { nil } }
}

/// What it turned out to be, always in Arabic. Every field may be missing in an answer, so nothing here fails to decode.
struct Meaning: Codable, Equatable {
    struct Fact: Codable, Equatable, Hashable {
        var label = ""
        var value = ""
    }

    var kind = "other"
    var title = ""
    /// The translation.
    var text = ""
    /// What this is and what it wants, in a sentence or two.
    var about = ""
    var facts: [Fact] = []
    var todo = ""
    var warning = ""
    var questions: [String] = []
    /// Short answers one could give, in Arabic.
    var replies: [String] = []
    /// For the answer only; the app never shows it.
    var language = ""
    var code = ""
    var isArabic = false

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func string(_ k: CodingKeys) -> String { ((try? c.decodeIfPresent(String.self, forKey: k)) ?? nil)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
        kind = string(.kind)
        title = string(.title)
        text = string(.text)
        about = string(.about)
        todo = string(.todo)
        warning = string(.warning)
        language = string(.language)
        code = string(.code)
        facts = (((try? c.decodeIfPresent([Fact].self, forKey: .facts)) ?? nil) ?? []).filter { !$0.label.isEmpty && !$0.value.isEmpty }
        questions = ((try? c.decodeIfPresent([String].self, forKey: .questions)) ?? nil) ?? []
        replies = ((try? c.decodeIfPresent([String].self, forKey: .replies)) ?? nil) ?? []
        isArabic = ((try? c.decodeIfPresent(Bool.self, forKey: .isArabic)) ?? nil) ?? false
    }

    var symbol: String {
        switch kind {
        case "bill": "creditcard"
        case "letter": "envelope"
        case "document": "doc.text"
        case "form": "list.bullet.clipboard"
        case "message": "bubble.right"
        case "menu": "fork.knife"
        case "sign": "signpost.right"
        case "product": "shippingbox"
        case "medicine": "pills"
        case "ticket": "ticket"
        case "screen": "iphone"
        case "speech": "waveform"
        case "place": "mappin.and.ellipse"
        case "object": "cube"
        default: "text.alignright"
        }
    }
}

/// Something asked about it, or something to say back.
struct Turn: Codable, Equatable, Identifiable {
    var id = UUID()
    /// What the person wrote.
    var mine: String
    /// The answer in Arabic; for a reply, what it says.
    var arabic = ""
    /// The words to send or say, in the other side's language. Nil for a question.
    var out: String?
    var code = ""
}

/// The languages offered when nothing tells which one the other side speaks.
struct Tongue: Hashable, Identifiable {
    let name: String, english: String, code: String
    var id: String { code }

    static let all = [
        Tongue(name: "الألمانية", english: "German", code: "de-DE"), Tongue(name: "الإيطالية", english: "Italian", code: "it-IT"),
        Tongue(name: "الإنجليزية", english: "English", code: "en-US"), Tongue(name: "الفرنسية", english: "French", code: "fr-FR"),
        Tongue(name: "الإسبانية", english: "Spanish", code: "es-ES"), Tongue(name: "البرتغالية", english: "Portuguese", code: "pt-PT"),
        Tongue(name: "التركية", english: "Turkish", code: "tr-TR"), Tongue(name: "الهولندية", english: "Dutch", code: "nl-NL"),
        Tongue(name: "الروسية", english: "Russian", code: "ru-RU"), Tongue(name: "الأوكرانية", english: "Ukrainian", code: "uk-UA"),
        Tongue(name: "البولندية", english: "Polish", code: "pl-PL"), Tongue(name: "الرومانية", english: "Romanian", code: "ro-RO"),
        Tongue(name: "الصينية", english: "Simplified Chinese", code: "zh-CN"), Tongue(name: "اليابانية", english: "Japanese", code: "ja-JP"),
        Tongue(name: "الكورية", english: "Korean", code: "ko-KR"), Tongue(name: "الهندية", english: "Hindi", code: "hi-IN"),
    ]

    private static let lastKey = "turjuman.tongue"
    static var last: Tongue {
        get { all.first { $0.code == UserDefaults.standard.string(forKey: lastKey) } ?? all[0] }
        set { UserDefaults.standard.set(newValue.code, forKey: lastKey) }
    }
}
