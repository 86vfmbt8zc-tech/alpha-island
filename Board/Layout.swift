import UIKit

/// Which alphabet the keys show.
enum Script: String {
    case arabic, english
    var other: Script { self == .arabic ? .english : .arabic }
}

/// What a key is.
enum Cap: Equatable {
    case letter(String)
    case delete, digits, letters, symbols, emoji, globe, space, marks, enter, shift

    /// The letter as the word lists and the habits know it.
    var letter: String? { if case .letter(let s) = self { s.lowercased() } else { nil } }

    var id: String {
        switch self {
        case .letter(let s): "key.\(s)"
        case .delete: "delete"
        case .digits: "digits"
        case .letters: "letters"
        case .symbols: "symbols"
        case .emoji: "emoji"
        case .globe: "globe"
        case .space: "space"
        case .marks: "marks"
        case .enter: "enter"
        case .shift: "shift"
        }
    }

    /// What VoiceOver says.
    var spoken: String {
        switch self {
        case .letter(let s): s
        case .delete: "حذف"
        case .digits: "أعداد"
        case .letters: "أحرف"
        case .symbols: "رموز"
        case .emoji: "إيموجي"
        case .globe: "لوحة المفاتيح التالية"
        case .space: "مسافة"
        case .marks: "تشكيل"
        case .enter: "إدخال"
        case .shift: "أحرف كبيرة"
        }
    }
}

/// Sizes in points, measured on Apple's Arabic keyboard on a 440-point-wide screen.
enum Metrics {
    /// Space over the strip. Apps in the design of iOS 26 give a keyboard 16 points of their own there; the older ones
    /// give none, and nothing tells a keyboard which it is in.
    static let air: CGFloat = 6
    static let strip: CGFloat = 42
    /// What is drawn of the strip. It ends as far above the digits as one row of keys is from the next.
    static let band: ClosedRange<CGFloat> = 5...39
    static let top: CGFloat = 8
    /// The system adds its own space under a keyboard that is not Apple's; with 5 more the keys land where Apple's do.
    static let bottom: CGFloat = 5
    static let margin: CGFloat = 20 / 3
    static let gap: CGFloat = 6
    static let corner: CGFloat = 8.5

    static let letter: CGFloat = 23
    static let mode: CGFloat = 19

    /// Size and baseline of a key's text, from the top of a 45-point key. Letters and digits share one line;
    /// Apple centres each sign on its own, in its own size.
    static func text(_ s: String, _ script: Script) -> (size: CGFloat, baseline: CGFloat) {
        guard script == .english, isLatin(s) else { return signs[s] ?? (23, 29) }
        return s.unicodeScalars.first!.properties.isLowercase ? (25, 29) : (21.6, 29)
    }

    /// Apple's English keys carry the same signs as its Arabic ones, apart from these two.
    static func isLatin(_ s: String) -> Bool { s == ";" || s == "%" || s.contains { $0.isLetter || $0.isNumber } }

    private static let signs: [String: (CGFloat, CGFloat)] = [
        "-": (23, 27.7), "/": (21.9, 27.4), "\\": (21.9, 27.4), "|": (19.4, 26.5), "_": (23, 32.3), "~": (24, 28.4),
        "(": (21.8, 28), ")": (21.8, 28), "[": (22.5, 27.6), "]": (22.5, 27.6), "{": (22.3, 27.5), "}": (22.3, 27.5),
        ".": (23, 32), ",": (25, 32), "،": (28, 33.2), ":": (24.5, 30.3), "؛": (23, 27.9), "!": (22, 29.3), "?": (22, 29), "؟": (20, 28.3),
        "'": (23, 31), "\"": (23, 31), "&": (21.7, 29), "@": (21.3, 28.1), "#": (25.5, 30),
        "$": (21.8, 29), "€": (21, 28.6), "£": (21, 28.6), "¥": (21.8, 29),
        "^": (18.5, 27.1), "*": (31.5, 38), "+": (22.5, 27.5), "=": (18.8, 26.3), "<": (23, 27.3), ">": (23, 27.3), "•": (35.5, 31.7),
    ]

    /// The digits above the letters, which Apple does not have: lower than the other keys, so that the letters stay the main thing.
    static let numberKey: CGFloat = 36
    static let numberPitch: CGFloat = 46

    /// Distance from one row to the next: Apple uses 56 on the large phones and 54 on the others. A phone on its side has little height.
    static func pitch(_ width: CGFloat) -> CGFloat { width > 600 ? 43 : width >= 428 ? 56 : 54 }
    static func keyHeight(_ width: CGFloat) -> CGFloat { pitch(width) - 11 }
    /// Where a row begins; 0 is the first one under the digits, 3 the one with the space bar.
    static func row(_ r: Int, _ width: CGFloat) -> CGFloat { top + numberPitch + CGFloat(r) * pitch(width) }
    static func keys(_ width: CGFloat) -> CGFloat { row(4, width) - 11 + bottom }
    static func total(_ width: CGFloat) -> CGFloat { air + strip + keys(width) }
}

/// Apple's Arabic and English layouts, left to right.
enum Layout {
    static let eastern = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
    /// Three separate letters, as on Apple's key: the invisible character between them stops them from joining.
    static func lettersLabel(_ s: Script) -> String { s == .arabic ? "ا\u{200C}ب\u{200C}ج" : "ABC" }
    static let symbolsLabel = "#+="

    private static func row(_ s: String) -> [Cap] { s.split(separator: " ").map { .letter(String($0)) } }

    static func letters(_ script: Script) -> [[Cap]] {
        script == .arabic
            ? [row("ض ص ث ق ف غ ع ه خ ح ج"), row("ش س ي ب ل ا ت ن م ك ة"), row("ء ظ ط ذ د ز ر و ى") + [.delete]]
            : [row("q w e r t y u i o p"), row("a s d f g h j k l"), [.shift] + row("z x c v b n m") + [.delete]]
    }
    /// Always on top, whatever is under it.
    /// What the digits stand for where Tunisian is written in Latin letters: n7eb, 9olli, 3aslema.
    static let sounds = ["2": "ء", "3": "ع", "5": "خ", "6": "ط", "7": "ح", "8": "غ", "9": "ق"]
    static func numbers(_ script: Script) -> [Cap] { row(script == .arabic ? "١ ٢ ٣ ٤ ٥ ٦ ٧ ٨ ٩ ٠" : "1 2 3 4 5 6 7 8 9 0") }
    /// Apple's two pages of signs. Its digits are on top already, so in their place come the signs of its second page,
    /// and in the place of those a few that Apple hides.
    static func digits(_ script: Script) -> [[Cap]] {
        script == .arabic
            ? [row("[ ] { } # ٪ ^ * + ="), row("- / : ؛ ( ) $ & @ \""), [.symbols] + row(". ، ؟ ! '") + [.delete]]
            : [row("[ ] { } # % ^ * + ="), row("- / : ; ( ) $ & @ \""), [.symbols] + row(". , ? ! '") + [.delete]]
    }
    static func symbols(_ script: Script) -> [[Cap]] {
        [row("« » “ „ … – ° § × ÷"), row("_ \\ | ~ < > € £ ¥ •"), [.digits] + row(". , ? ! '") + [.delete]]
    }

    /// What a long press offers: the choices from left to right and which one the finger starts on.
    struct More {
        let list: [String]
        let start: Int
        init(_ s: String, _ start: Int) {
            self.init(s.split(separator: " ").map(String.init), start)
        }
        init(_ list: [String], _ start: Int) {
            self.list = list
            self.start = start
        }
    }

    /// The same choices as capitals when the key is one.
    static func more(for s: String) -> More? {
        if let m = more[s] { return m }
        guard let m = more[s.lowercased()] else { return nil }
        return More(m.list.map { $0 == "ß" ? "ẞ" : $0.uppercased() }, m.start)
    }

    private static let more: [String: More] = {
        var m: [String: More] = [
            "ف": More("ف ڤ", 0), "ه": More("هـ ه", 1), "ج": More("چ ج", 1),
            "ي": More("ي ئ", 0), "ب": More("ب پ", 0), "ل": More("لا ل", 1), "ا": More("آ إ أ ا", 3), "ك": More("گ ك", 1),
            "ء": More("ء أ إ ئ ؤ", 0), "ز": More("ز ژ", 0), "و": More("ؤ و", 1), "ى": More("ئ ى", 1),
            "-": More("- – — •", 0), "/": More("/ \\", 0), "&": More("& §", 0), "\"": More("« » „ “ ” \"", 5),
            "$": More("¢ ₽ £ € ﷼ $ ¥ ₩", 5),
        ]
        for (k, v) in latin { m[k] = v }
        // The other set of digits hides under each digit.
        for (i, e) in eastern.enumerated() {
            let opensRight = (1...5).contains(i)
            m[e] = More(opensRight ? "\(e) \(i)" : "\(i) \(e)", opensRight ? 0 : 1)
            m["\(i)"] = More(opensRight ? "\(i) \(e)" : "\(e) \(i)", opensRight ? 0 : 1)
        }
        return m
    }()

    /// Accents in Apple's own order; those of t, y, d, g and z were not measured.
    private static let latin: [String: More] = [
        "e": More("ë é e è ê ě ẽ ē ė ę", 2), "r": More("r ř", 0), "t": More("t ț ť þ", 0), "y": More("ÿ ý y", 2),
        "u": More("ų ů ű ũ ü ú ù u û ǔ ū", 7), "i": More("į ı ī ĩ ï í ì i î ǐ", 7), "o": More("ő ō õ ø œ ǒ ö ó ò o ô", 9),
        "a": More("a à á â ä ǎ æ ã å ā ă ą", 0), "s": More("s ß ş ș ś š", 0), "d": More("d ð ď", 0), "g": More("g ğ ġ", 0),
        "l": More("ľ ļ ł l", 3), "z": More("z ž ź ż", 0), "c": More("c ç ć č ċ", 0), "n": More("ň ņ ń ñ n", 4),
    ]

    /// Listed one scalar at a time: next to a space these marks would join it.
    static let marks = More(["\u{0653}", "\u{0670}", "\u{0640}", "\u{0652}", "\u{0650}", "\u{064F}", "\u{0651}", "\u{064B}", "\u{064E}", "\u{064D}", "\u{064C}"], 7)

    /// How a key's text is drawn: a mark sits on a dotted circle, quotes are curly as on Apple's keys.
    static func shown(_ s: String) -> String {
        if s == "'" { return "’" }
        if s == "\"" { return "”" }
        guard let u = s.unicodeScalars.first, s.unicodeScalars.count == 1, u.properties.canonicalCombiningClass != .notReordered else { return s }
        return Glyph.circle + s
    }
}
