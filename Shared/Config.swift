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
    /// Which keys are heard, see `Click`, and how loud from 0 to 2.
    var sound = Click.apple.id
    var loud = 1
    /// What a key does when it is pressed, see `Move`: empty for nothing, or another one each time.
    var motion = Teaching.firstMove
    static let firstMove = "colours"
    var haptic = true
    /// Put right by itself, when a word is finished, what is plainly a slip.
    var corrects = true

    init(key: String = "", name: String = "", words: [String] = [], shortcuts: [Shortcut] = [], theme: String = Theme.apple.id, haptic: Bool = true, corrects: Bool = true, mine: Mine = Mine(), sound: String = Click.apple.id, loud: Int = 1, motion: String = Teaching.firstMove) {
        (self.mine, self.sound, self.loud, self.motion) = (mine, sound, loud, motion)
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
        sound = try c.decodeIfPresent(String.self, forKey: .sound) ?? Click.apple.id
        loud = try c.decodeIfPresent(Int.self, forKey: .loud) ?? 1
        motion = try c.decodeIfPresent(String.self, forKey: .motion) ?? Teaching.firstMove
        haptic = try c.decodeIfPresent(Bool.self, forKey: .haptic) ?? true
        corrects = try c.decodeIfPresent(Bool.self, forKey: .corrects) ?? true
        mine = try c.decodeIfPresent(Mine.self, forKey: .mine) ?? Mine()
    }
}

/// The sound of the keys. The clips of each lie in the keyboard, see `Clicker`.
struct Click: Equatable, Identifiable {
    let id: String, name: String

    static let apple = Click(id: "", name: "آبل")
    static let all = [
        apple,
        Click(id: "typer", name: "آلة كاتبة"), Click(id: "office", name: "مكتبي"), Click(id: "blue", name: "أزرق"), Click(id: "brown", name: "بنّي"),
        Click(id: "red", name: "أحمر"), Click(id: "black", name: "أسود"), Click(id: "crystal", name: "بلّوري"), Click(id: "cream", name: "كريمي"),
        Click(id: "velvet", name: "مخملي"), Click(id: "click", name: "طقطقة"), Click(id: "thock", name: "عميق"), Click(id: "soft", name: "ناعم"),
    ]
    static func named(_ id: String) -> Click { all.first { $0.id == id } ?? apple }
    static let levels = ["خافت", "متوسط", "قوي"]
}

/// The look of the keys. Most only colour them; the pictured ones change everything and have a folder of pictures, see `Skin`.
struct Theme: Equatable, Identifiable {
    let id: String, name: String
    var pictured = false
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
    /// The colours here are for what is not in the pictures: the letter that rises from a key, and the buttons of the pages.
    static let looks = [
        Theme(id: "tw-black", name: "آلة سوداء", pictured: true, key: [0.914, 0.875, 0.776], ink: [0.090, 0.078, 0.059]),
        Theme(id: "tw-green", name: "آلة خضراء", pictured: true, key: [0.098, 0.110, 0.102], ink: [0.953, 0.918, 0.824]),
        Theme(id: "tw-royal", name: "آلة ملكية", pictured: true, key: [0.953, 0.918, 0.839], ink: [0.067, 0.114, 0.412]),
        Theme(id: "tw-marble", name: "آلة رخام", pictured: true, key: [0.984, 0.973, 0.945], ink: [0.478, 0.341, 0.090]),
        Theme(id: "tw-red", name: "آلة حمراء", pictured: true, key: [0.071, 0.063, 0.063], ink: [0.965, 0.918, 0.816]),
        Theme(id: "tw-gold", name: "آلة ذهب", pictured: true, key: [0.067, 0.114, 0.420], ink: [0.961, 0.847, 0.561]),
        Theme(id: "tw-pearl", name: "آلة لؤلؤ", pictured: true, key: [0.969, 0.953, 0.925], ink: [0.090, 0.090, 0.122]),
        Theme(id: "tw-wood", name: "آلة جوز", pictured: true, key: [0.957, 0.902, 0.776], ink: [0.227, 0.129, 0.067]),
        Theme(id: "tw-copper", name: "آلة نحاس", pictured: true, key: [0.110, 0.071, 0.055], ink: [0.953, 0.765, 0.608]),
        Theme(id: "tw-mint", name: "آلة نعناع", pictured: true, key: [0.965, 0.937, 0.859], ink: [0.114, 0.247, 0.224]),
        Theme(id: "glass", name: "بلّور", pictured: true, key: [0.204, 0.227, 0.298], ink: [0.957, 0.969, 1.000]),
        Theme(id: "night", name: "ليل", pictured: true, key: [0.125, 0.133, 0.149], ink: [1.000, 0.863, 0.682]),
        Theme(id: "mech", name: "ميكانيكي", pictured: true, key: [0.933, 0.918, 0.878], ink: [0.137, 0.149, 0.169]),
        Theme(id: "kairouan", name: "قيرواني", pictured: true, key: [0.925, 0.792, 0.494], ink: [0.063, 0.125, 0.361]),
        Theme(id: "arches", name: "أقواس القيروان", pictured: true, key: [0.902, 0.761, 0.455], ink: [0.059, 0.102, 0.384]),
        Theme(id: "door", name: "باب القيروان", pictured: true, key: [0.890, 0.753, 0.427], ink: [0.102, 0.122, 0.341]),
        Theme(id: "leaf", name: "ورق الذهب", pictured: true, key: [0.059, 0.102, 0.384], ink: [0.941, 0.843, 0.592]),
        Theme(id: "marble", name: "رخام وذهب", pictured: true, key: [0.984, 0.980, 0.973], ink: [0.490, 0.353, 0.110]),
    ]
    static func named(_ id: String) -> Theme { (looks + all).first { $0.id == id } ?? apple }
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
