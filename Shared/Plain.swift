import Foundation

/// Words the way people type them to each other: no hamza, no vowel signs, no full stop, no comma, no question or exclamation mark.
/// The AI is asked for this as well, but it forgets; what comes from the microphone always goes through here.
enum Plain {
    /// `tunisian`: Tunisian in Latin letters, where an apostrophe or a 2 inside a word stands for a hamza.
    static func words(_ text: String, tunisian: Bool = false) -> String {
        let c = Array(text.precomposedStringWithCanonicalMapping)
        var out = ""
        for (i, x) in c.enumerated() {
            let before = i > 0 ? c[i - 1] : " ", after = i + 1 < c.count ? c[i + 1] : " "
            if apostrophes.contains(x) {
                // I'm and l'acqua are spelled with it. Between Tunisian letters it is a hamza.
                if isLatin(before), isLatin(after) {
                    if !tunisian { out.append("'") }
                } else {
                    out.append(" ")
                }
            } else if tunisian, x == "2", isLatin(before), isLatin(after) {
                continue
            } else if kept.contains(x) {
                out.append(x)
            } else if inside.contains(x), isWordy(before), isWordy(after), !isArabicLetter(before), !isArabicLetter(after) {
                // 10:30, 3.5, dh4hr1.com, rendez-vous
                out.append(x)
            } else if x.isPunctuation || x == "`" || x == "´" {
                out.append(" ")
            } else if x.unicodeScalars.first == "ئ", before.unicodeScalars.first == "ي" {
                // «شيئا» is written شيا without it, not with two.
                continue
            } else {
                out += bare(x)
            }
        }
        return out.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static let apostrophes: Set<Character> = ["'", "’", "‘", "ʼ", "ʾ", "ʿ"]
    private static let kept: Set<Character> = ["@", "#", "%", "٪", "&", "/", "*", "_"]
    private static let inside: Set<Character> = [".", ",", ":", "-", "٫", "٬"]

    private static func isWordy(_ c: Character) -> Bool { c.isLetter || c.isNumber }
    private static func isArabicLetter(_ c: Character) -> Bool { c.isLetter && c.unicodeScalars.allSatisfy { (0x0600...0x08FF).contains($0.value) } }
    private static func isLatin(_ c: Character) -> Bool { c.isLetter && c.unicodeScalars.allSatisfy { $0.value < 0x0250 } }

    /// One letter without hamza and vowel signs. Swift takes a letter and the signs on it for one character.
    private static func bare(_ x: Character) -> String {
        var s = String.UnicodeScalarView()
        for u in x.unicodeScalars {
            switch u.value {
            // Vowel signs, the small signs of the Quran, the stroke that stretches a word.
            case 0x064B...0x065F, 0x0670, 0x0610...0x061A, 0x06D6...0x06ED, 0x0640: continue
            // The marks that turn the direction of writing are no words.
            case 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069: continue
            case 0x0622, 0x0623, 0x0625, 0x0671...0x0673: s.append("ا")
            case 0x0624: s.append("و")
            case 0x0626: s.append("ي")
            case 0x0621, 0x0674: continue
            default: s.append(u)
            }
        }
        return String(s)
    }
}
