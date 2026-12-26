import CoreText
import Foundation

/// The language a message comes out in when Enter is pressed.
enum Tongue: String, Codable, CaseIterable {
    case german, italian, english, french, spanish, portuguese, turkish, dutch, russian, ukrainian, polish, romanian, swedish, greek
    case chinese, japanese, korean, hindi, urdu, persian, standard

    /// On the button, «إلى …» and what the model is told.
    private var words: (name: String, into: String, prompt: String) {
        switch self {
        case .german: ("ألماني", "الألمانية", "German")
        case .italian: ("إيطالي", "الإيطالية", "Italian")
        case .english: ("إنجليزي", "الإنجليزية", "English")
        case .french: ("فرنسي", "الفرنسية", "French")
        case .spanish: ("إسباني", "الإسبانية", "Spanish")
        case .portuguese: ("برتغالي", "البرتغالية", "Portuguese")
        case .turkish: ("تركي", "التركية", "Turkish")
        case .dutch: ("هولندي", "الهولندية", "Dutch")
        case .russian: ("روسي", "الروسية", "Russian")
        case .ukrainian: ("أوكراني", "الأوكرانية", "Ukrainian")
        case .polish: ("بولندي", "البولندية", "Polish")
        case .romanian: ("روماني", "الرومانية", "Romanian")
        case .swedish: ("سويدي", "السويدية", "Swedish")
        case .greek: ("يوناني", "اليونانية", "Greek")
        case .chinese: ("صيني", "الصينية", "Simplified Chinese")
        case .japanese: ("ياباني", "اليابانية", "Japanese")
        case .korean: ("كوري", "الكورية", "Korean")
        case .hindi: ("هندي", "الهندية", "Hindi")
        case .urdu: ("أردو", "الأردية", "Urdu")
        case .persian: ("فارسي", "الفارسية", "Persian")
        case .standard: ("فصحى", "العربية الفصحى", "Modern Standard Arabic")
        }
    }

    /// The voice that reads it aloud.
    var voice: String {
        switch self {
        case .german: "de-DE"
        case .italian: "it-IT"
        case .english: "en-GB"
        case .french: "fr-FR"
        case .spanish: "es-ES"
        case .portuguese: "pt-PT"
        case .turkish: "tr-TR"
        case .dutch: "nl-NL"
        case .russian: "ru-RU"
        case .ukrainian: "uk-UA"
        case .polish: "pl-PL"
        case .romanian: "ro-RO"
        case .swedish: "sv-SE"
        case .greek: "el-GR"
        case .chinese: "zh-CN"
        case .japanese: "ja-JP"
        case .korean: "ko-KR"
        case .hindi: "hi-IN"
        case .urdu: "ur-PK"
        case .persian: "fa-IR"
        case .standard: "ar-SA"
        }
    }

    var name: String { words.name }
    var into: String { words.into }
    var prompt: String { words.prompt }
}

/// What the app teaches the keyboard: the key, what it should know about its owner, and how it should look and feel.
/// Tunisian in Latin letters. No list of words knows it, and corrections made for English would spoil it.
enum Tunisian {
    private static let common = Set("""
    barcha chnowa chnoua chneya chnia tawa tawwa behi bahi mouch mouche chwaya labes houni hedha hedhi hedhom mela yezzi sahbi khouya yaani famma \
    mafamech nheb kifech kifeh aalech chbik enti ena howa houwa hiya ahna elyoum lyoum bilehi inchallah nchallah hamdoullah brabbi rabbi saha aman \
    yesser mezelt mazelt chay haja hajet koll kol hatta temma ama bech bch wallah nemchi nkallmek kalmni rabbi yaatik weldi binti flous ommi
    """.split(separator: " ").map(String.init))
    private static let english = try? NSRegularExpression(pattern: #"^\d+(st|nd|rd|th|am|pm|h|km|kg|cm|mm|min|gb|mb|x|k|g|m|d|p)$"#)

    static func isIn(_ text: String) -> Bool {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.contains { w in
            if common.contains(String(w)) { return true }
            // n7eb, 9olli, 3aslema, but not 3rd or 10km.
            guard w.contains(where: \.isLetter), w.contains(where: { "235789".contains($0) }) else { return false }
            let s = String(w)
            return english?.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) == nil
        }
    }
}

/// The ways the microphone can write what it hears.
enum Hand: String, CaseIterable {
    /// As it was said, in Arabic letters.
    case spoken
    case standard
    /// Tunisian in Latin letters and digits.
    case latin

    var name: String {
        switch self {
        case .spoken: "عربي"
        case .standard: "فصحى"
        case .latin: "لاتيني"
        }
    }
}

struct Teaching: Codable, Equatable {
    struct Shortcut: Codable, Equatable, Identifiable {
        var id = UUID()
        var short = ""
        var long = ""
    }

    /// What goes into fields that ask for it. Never a password: those belong to the phone's own store.
    struct Mine: Codable, Equatable {
        var mail = ""
        var phone = ""
        var address = ""
    }

    var key = ""
    var name = ""
    var mine = Mine()
    var words: [String] = []
    var shortcuts: [Shortcut] = []
    var theme = Theme.apple.id
    var haptic = true
    /// Put right by itself, when a word is finished, what is plainly a slip.
    var corrects = true

    init(key: String = "", name: String = "", words: [String] = [], shortcuts: [Shortcut] = [], theme: String = Theme.apple.id, haptic: Bool = true, corrects: Bool = true, mine: Mine = Mine()) {
        self.mine = mine
        (self.key, self.name, self.words, self.shortcuts, self.theme, self.haptic, self.corrects) = (key, name, words, shortcuts, theme, haptic, corrects)
    }

    /// Settings written by an older version lack the newer fields.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = try c.decodeIfPresent(String.self, forKey: .key) ?? ""
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        words = try c.decodeIfPresent([String].self, forKey: .words) ?? []
        shortcuts = try c.decodeIfPresent([Shortcut].self, forKey: .shortcuts) ?? []
        theme = try c.decodeIfPresent(String.self, forKey: .theme) ?? Theme.apple.id
        haptic = try c.decodeIfPresent(Bool.self, forKey: .haptic) ?? true
        corrects = try c.decodeIfPresent(Bool.self, forKey: .corrects) ?? true
        mine = try c.decodeIfPresent(Mine.self, forKey: .mine) ?? Mine()
    }
}

/// The colours of the keys. The backdrop is always the system's: a keyboard cannot paint all of it, and half would show.
struct Theme: Equatable, Identifiable {
    let id: String, name: String
    /// Red, green, blue. Nil keeps Apple's own.
    var key: [Double]?
    var ink: [Double] = [1, 1, 1]

    static let apple = Theme(id: "apple", name: "آبل")
    static let all = [
        apple,
        Theme(id: "royal", name: "ملكي", key: [0.075, 0.125, 0.43], ink: [0.91, 0.78, 0.49]),
        Theme(id: "gilt", name: "ذهبي", key: [0.85, 0.71, 0.41], ink: [0.06, 0.09, 0.33]),
        Theme(id: "night", name: "ليلي", key: [0.10, 0.10, 0.12], ink: [0.94, 0.93, 0.90]),
        Theme(id: "emerald", name: "زمردي", key: [0.04, 0.33, 0.27], ink: [0.93, 0.96, 0.90]),
        Theme(id: "wine", name: "نبيذي", key: [0.40, 0.08, 0.17], ink: [0.98, 0.91, 0.87]),
        Theme(id: "sea", name: "بحري", key: [0.06, 0.39, 0.53], ink: [0.95, 0.98, 0.98]),
        Theme(id: "sand", name: "رملي", key: [0.90, 0.84, 0.73], ink: [0.27, 0.19, 0.12]),
    ]
    static func named(_ id: String) -> Theme { all.first { $0.id == id } ?? apple }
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
