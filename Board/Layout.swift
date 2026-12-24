import UIKit

/// What a key is.
enum Cap: Equatable {
    case letter(String)
    case delete, digits, letters, symbols, emoji, globe, space, marks, enter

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
        }
    }
}

/// Sizes in points, measured on Apple's Arabic keyboard on a 440-point-wide screen.
enum Metrics {
    static let strip: CGFloat = 38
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
    static func text(_ s: String) -> (size: CGFloat, baseline: CGFloat) { signs[s] ?? (23, 29) }

    private static let signs: [String: (CGFloat, CGFloat)] = [
        "-": (23, 27.7), "/": (21.9, 27.4), "\\": (21.9, 27.4), "|": (19.4, 26.5), "_": (23, 32.3), "~": (24, 28.4),
        "(": (21.8, 28), ")": (21.8, 28), "[": (22.5, 27.6), "]": (22.5, 27.6), "{": (22.3, 27.5), "}": (22.3, 27.5),
        ".": (23, 32), ",": (25, 32), "،": (28, 33.2), ":": (24.5, 30.3), "؛": (23, 27.9), "!": (22, 29.3), "?": (22, 29), "؟": (20, 28.3),
        "'": (23, 31), "\"": (23, 31), "&": (21.7, 29), "@": (21.3, 28.1), "#": (25.5, 30),
        "$": (21.8, 29), "€": (21, 28.6), "£": (21, 28.6), "¥": (21.8, 29),
        "^": (18.5, 27.1), "*": (31.5, 38), "+": (22.5, 27.5), "=": (18.8, 26.3), "<": (23, 27.3), ">": (23, 27.3), "•": (35.5, 31.7),
    ]

    /// Distance from one row to the next: Apple uses 56 on the large phones and 54 on the others.
    static func pitch(_ width: CGFloat) -> CGFloat { width >= 428 ? 56 : 54 }
    static func keyHeight(_ width: CGFloat) -> CGFloat { pitch(width) - 11 }
    static func keys(_ width: CGFloat) -> CGFloat { top + 4 * pitch(width) - 11 + bottom }
    static func total(_ width: CGFloat) -> CGFloat { strip + keys(width) }
}

/// Apple's Arabic layout, left to right.
enum Layout {
    static let eastern = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
    /// Three separate letters, as on Apple's key: the invisible character between them stops them from joining.
    static let lettersLabel = "ا\u{200C}ب\u{200C}ج"
    static let symbolsLabel = "#+="

    private static func row(_ s: String) -> [Cap] { s.split(separator: " ").map { .letter(String($0)) } }

    static let letters: [[Cap]] = [
        row("ض ص ث ق ف غ ع ه خ ح ج"),
        row("ش س ي ب ل ا ت ن م ك ة"),
        row("ء ظ ط ذ د ز ر و ى") + [.delete],
    ]
    static let digits: [[Cap]] = [
        row("١ ٢ ٣ ٤ ٥ ٦ ٧ ٨ ٩ ٠"),
        row("- / : ؛ ( ) $ & @ \""),
        [.symbols] + row(". ، ؟ ! '") + [.delete],
    ]
    static let symbols: [[Cap]] = [
        row("[ ] { } # ٪ ^ * + ="),
        row("_ \\ | ~ < > € £ ¥ •"),
        [.digits] + row(". , ? ! '") + [.delete],
    ]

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

    static let more: [String: More] = {
        var m: [String: More] = [
            "ف": More("ف ڤ", 0), "ه": More("هـ ه", 1), "ج": More("چ ج", 1),
            "ي": More("ي ئ", 0), "ب": More("ب پ", 0), "ل": More("لا ل", 1), "ا": More("آ إ أ ا", 3), "ك": More("گ ك", 1),
            "ء": More("ء أ إ ئ ؤ", 0), "ز": More("ز ژ", 0), "و": More("ؤ و", 1), "ى": More("ئ ى", 1),
            "-": More("- – — •", 0), "/": More("/ \\", 0), "&": More("& §", 0), "\"": More("« » „ “ ” \"", 5),
            "$": More("¢ ₽ £ € ﷼ $ ¥ ₩", 5),
        ]
        // The other set of digits hides under each digit.
        for (i, e) in eastern.enumerated() {
            let opensRight = (1...5).contains(i)
            m[e] = More(opensRight ? "\(e) \(i)" : "\(i) \(e)", opensRight ? 0 : 1)
            m["\(i)"] = More(opensRight ? "\(i) \(e)" : "\(e) \(i)", opensRight ? 0 : 1)
        }
        return m
    }()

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
