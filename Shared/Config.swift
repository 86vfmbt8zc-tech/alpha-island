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
    /// Which version of the look, see `Shade`.
    var shade = Shade.phone.rawValue
    /// Which keys are heard, see `Click`, and how loud from 0 to 2.
    var sound = Click.apple.id
    var loud = 1
    /// What a key does when it is pressed, see `Move`: empty for nothing, or another one each time.
    var motion = Teaching.firstMove
    static let firstMove = "colours"
    /// How the keys are felt, see `Touch`, and how strongly from 0 to 2.
    var touch = Touch.own.id
    var force = 1
    /// Put right by itself, when a word is finished, what is plainly a slip.
    var corrects = true

    init(key: String = "", name: String = "", words: [String] = [], shortcuts: [Shortcut] = [], theme: String = Theme.apple.id, touch: String = Touch.own.id, force: Int = 1, corrects: Bool = true, mine: Mine = Mine(), sound: String = Click.apple.id, loud: Int = 1, motion: String = Teaching.firstMove, shade: Int = 0) {
        (self.mine, self.sound, self.loud, self.motion, self.shade) = (mine, sound, loud, motion, shade)
        (self.key, self.name, self.words, self.shortcuts, self.theme, self.touch, self.force, self.corrects) = (key, name, words, shortcuts, theme, touch, force, corrects)
    }

    private enum Before: String, CodingKey { case haptic }

    /// Settings written by an older version lack the newer fields.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = try c.decodeIfPresent(String.self, forKey: .key) ?? ""
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        words = try c.decodeIfPresent([String].self, forKey: .words) ?? []
        shortcuts = try c.decodeIfPresent([Shortcut].self, forKey: .shortcuts) ?? []
        theme = try c.decodeIfPresent(String.self, forKey: .theme) ?? Theme.apple.id
        shade = try c.decodeIfPresent(Int.self, forKey: .shade) ?? 0
        sound = try c.decodeIfPresent(String.self, forKey: .sound) ?? Click.apple.id
        loud = try c.decodeIfPresent(Int.self, forKey: .loud) ?? 1
        motion = try c.decodeIfPresent(String.self, forKey: .motion) ?? Teaching.firstMove
        // Before there was a choice it was only on or off.
        let was = try? decoder.container(keyedBy: Before.self).decodeIfPresent(Bool.self, forKey: .haptic)
        touch = Touch.named(try c.decodeIfPresent(String.self, forKey: .touch) ?? (was == false ? "" : Touch.own.id)).id
        force = try c.decodeIfPresent(Int.self, forKey: .force) ?? 1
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

/// How a press is felt. What each is made of stands in `Feel`.
struct Touch: Equatable, Identifiable {
    let id: String, name: String

    static let own = Touch(id: "own", name: "كالصوت")
    static let all = [
        own, Touch(id: "tap", name: "لمسة"), Touch(id: "feather", name: "ريشة"), Touch(id: "glass", name: "زجاج"),
        Touch(id: "pebble", name: "حصاة"), Touch(id: "wood", name: "خشب"), Touch(id: "rubber", name: "مطّاط"), Touch(id: "switch", name: "مفتاح"),
        Touch(id: "typer", name: "آلة كاتبة"), Touch(id: "metal", name: "معدن"), Touch(id: "bubble", name: "فقاعة"), Touch(id: "", name: "بلا اهتزاز"),
    ]
    /// Names of an older version.
    private static let before = ["iphone": "tap", "crisp": "glass", "mech": "switch", "soft": "rubber", "deep": "wood"]
    static func named(_ id: String) -> Touch { all.first { $0.id == before[id] ?? id } ?? own }
    static let levels = ["خفيف", "متوسط", "قوي"]
}

/// Every look is there twice, light and dark. It goes with the phone, or stays with one of them.
enum Shade: Int, CaseIterable {
    case phone, light, dark

    var name: String {
        switch self {
        case .phone: "حسب الهاتف"
        case .light: "فاتح"
        case .dark: "داكن"
        }
    }

    func isDark(phone: Bool) -> Bool { self == .phone ? phone : self == .dark }
}

/// The look of the keys. Most only colour them; the pictured ones change everything and have a folder of pictures, see `Skin`.
struct Theme: Equatable, Identifiable {
    let id: String, name: String
    var pictured = false
    /// Red, green, blue. Nil keeps Apple's own.
    var key: [Double]?
    var ink: [Double] = [1, 1, 1]
    /// Whether what is said here is its dark version, and the colours of the other one.
    var isDark = true
    var other: Other?
    struct Other: Equatable { var key: [Double], ink: [Double] }

    /// The version for a dark or a light phone. The pictures of the other one lie in a folder of their own.
    func worn(dark: Bool) -> Theme {
        guard let other, dark != isDark else { return self }
        return Theme(id: id + "+", name: name, pictured: pictured, key: other.key, ink: other.ink, isDark: dark)
    }

    /// Another look each time the keyboard opens.
    static let any = "any"
    /// One that was not worn lately. Apple's own is no surprise.
    static func another(than last: [String]) -> Theme {
        let all = (looks + all).filter { $0 != apple }
        return all.filter { !last.contains($0.id) }.randomElement() ?? all.randomElement() ?? apple
    }

    static let apple = Theme(id: "apple", name: "آبل")
    static let all = [
        apple,
        Theme(id: "royal", name: "ملكي", key: [0.075, 0.125, 0.43], ink: [0.91, 0.78, 0.49], other: .init(key: [0.902, 0.922, 0.984], ink: [0.075, 0.125, 0.439])),
        Theme(id: "gilt", name: "ذهبي", key: [0.85, 0.71, 0.41], ink: [0.06, 0.09, 0.33], isDark: false, other: .init(key: [0.275, 0.200, 0.059], ink: [0.961, 0.843, 0.549])),
        Theme(id: "coal", name: "ليلي", key: [0.10, 0.10, 0.12], ink: [0.94, 0.93, 0.90], other: .init(key: [0.973, 0.965, 0.945], ink: [0.102, 0.102, 0.122])),
        Theme(id: "emerald", name: "زمردي", key: [0.04, 0.33, 0.27], ink: [0.93, 0.96, 0.90], other: .init(key: [0.859, 0.941, 0.902], ink: [0.020, 0.298, 0.239])),
        Theme(id: "wine", name: "نبيذي", key: [0.40, 0.08, 0.17], ink: [0.98, 0.91, 0.87], other: .init(key: [0.980, 0.890, 0.910], ink: [0.420, 0.059, 0.169])),
        Theme(id: "sea", name: "بحري", key: [0.06, 0.39, 0.53], ink: [0.95, 0.98, 0.98], other: .init(key: [0.859, 0.941, 0.969], ink: [0.031, 0.329, 0.435])),
        Theme(id: "sand", name: "رملي", key: [0.90, 0.84, 0.73], ink: [0.27, 0.19, 0.12], isDark: false, other: .init(key: [0.271, 0.204, 0.133], ink: [0.941, 0.878, 0.769])),
    ]
    /// The colours here are for what is not in the pictures: the letter that rises from a key, and the buttons of the pages.
    static let looks = [
        Theme(id: "tw-black", name: "آلة سوداء", pictured: true, key: [0.914, 0.875, 0.776], ink: [0.090, 0.078, 0.059], other: .init(key: [0.090, 0.078, 0.059], ink: [0.957, 0.890, 0.714])),
        Theme(id: "tw-green", name: "آلة خضراء", pictured: true, key: [0.098, 0.110, 0.102], ink: [0.953, 0.918, 0.824], other: .init(key: [0.078, 0.220, 0.169], ink: [0.953, 0.918, 0.824])),
        Theme(id: "tw-royal", name: "آلة ملكية", pictured: true, key: [0.953, 0.918, 0.839], ink: [0.067, 0.114, 0.412], other: .init(key: [0.078, 0.141, 0.486], ink: [0.937, 0.816, 0.541])),
        Theme(id: "tw-marble", name: "آلة رخام", pictured: true, key: [0.984, 0.973, 0.945], ink: [0.478, 0.341, 0.090], isDark: false, other: .init(key: [0.102, 0.094, 0.114], ink: [0.941, 0.816, 0.541])),
        Theme(id: "tw-red", name: "آلة حمراء", pictured: true, key: [0.071, 0.063, 0.063], ink: [0.965, 0.918, 0.816], other: .init(key: [1.000, 0.980, 0.949], ink: [0.549, 0.059, 0.094])),
        Theme(id: "tw-gold", name: "آلة ذهب", pictured: true, key: [0.067, 0.114, 0.420], ink: [0.961, 0.847, 0.561], isDark: false, other: .init(key: [0.902, 0.733, 0.369], ink: [0.114, 0.078, 0.020])),
        Theme(id: "tw-pearl", name: "آلة لؤلؤ", pictured: true, key: [0.969, 0.953, 0.925], ink: [0.090, 0.090, 0.122], other: .init(key: [0.984, 0.976, 0.961], ink: [0.090, 0.090, 0.122])),
        Theme(id: "tw-wood", name: "آلة جوز", pictured: true, key: [0.957, 0.902, 0.776], ink: [0.227, 0.129, 0.067], other: .init(key: [0.227, 0.129, 0.067], ink: [0.965, 0.890, 0.741])),
        Theme(id: "tw-copper", name: "آلة نحاس", pictured: true, key: [0.110, 0.071, 0.055], ink: [0.953, 0.765, 0.608], other: .init(key: [1.000, 0.980, 0.957], ink: [0.541, 0.275, 0.133])),
        Theme(id: "tw-mint", name: "آلة نعناع", pictured: true, key: [0.965, 0.937, 0.859], ink: [0.114, 0.247, 0.224], isDark: false, other: .init(key: [0.051, 0.153, 0.137], ink: [0.663, 0.902, 0.847])),
        Theme(id: "glass", name: "بلّور", pictured: true, key: [0.204, 0.227, 0.298], ink: [0.957, 0.969, 1.000], other: .init(key: [1.000, 1.000, 1.000], ink: [0.078, 0.125, 0.227])),
        Theme(id: "night", name: "ليل", pictured: true, key: [0.125, 0.133, 0.149], ink: [1.000, 0.863, 0.682], other: .init(key: [1.000, 0.980, 0.949], ink: [0.353, 0.196, 0.024])),
        Theme(id: "mech", name: "ميكانيكي", pictured: true, key: [0.933, 0.918, 0.878], ink: [0.137, 0.149, 0.169], other: .init(key: [1.000, 1.000, 1.000], ink: [0.137, 0.149, 0.169])),
        Theme(id: "kairouan", name: "قيرواني", pictured: true, key: [0.925, 0.792, 0.494], ink: [0.063, 0.125, 0.361], other: .init(key: [0.086, 0.149, 0.435], ink: [0.957, 0.910, 0.804])),
        Theme(id: "arches", name: "أقواس القيروان", pictured: true, key: [0.902, 0.761, 0.455], ink: [0.059, 0.102, 0.384], other: .init(key: [0.086, 0.149, 0.435], ink: [1.000, 0.980, 0.941])),
        Theme(id: "door", name: "باب القيروان", pictured: true, key: [0.890, 0.753, 0.427], ink: [0.102, 0.122, 0.341], other: .init(key: [0.173, 0.357, 0.796], ink: [1.000, 1.000, 1.000])),
        Theme(id: "leaf", name: "ورق الذهب", pictured: true, key: [0.059, 0.102, 0.384], ink: [0.941, 0.843, 0.592], isDark: false, other: .init(key: [0.890, 0.722, 0.373], ink: [0.114, 0.082, 0.027])),
        Theme(id: "marble", name: "رخام وذهب", pictured: true, key: [0.984, 0.980, 0.973], ink: [0.490, 0.353, 0.110], isDark: false, other: .init(key: [0.137, 0.129, 0.149], ink: [0.941, 0.816, 0.541])),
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
