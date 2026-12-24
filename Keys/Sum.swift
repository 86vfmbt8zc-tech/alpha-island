import Foundation

/// The answer to what stands before an «=»: numbers, + - × ÷, brackets and per cent, in either kind of digits.
enum Sum {
    /// The result of the sum at the end of `text`, written in the digits it was asked in. Nil when there is no sum.
    static func result(atEndOf text: some StringProtocol) -> String? {
        let signs = Set("0123456789٠١٢٣٤٥٦٧٨٩+-−*×x/÷:.,٫()%٪ ")
        let tail = String(text.reversed().prefix { signs.contains($0) }.reversed())
        // A word may end in one of the signs; the sum starts at a digit, a bracket or a minus.
        var line = tail.drop { !($0.isNumber || "(-−".contains($0)) }
        // «رقم 3 25*2»: only what belongs together, so the longest end that is a sum.
        while !line.isEmpty {
            var r = Reader(line)
            if let v = r.whole(), r.worked { return write(v, eastern: line.contains { "٠" <= $0 && $0 <= "٩" }) }
            line = line.drop { $0 != " " }.drop { $0 == " " }
        }
        return nil
    }

    private static func write(_ v: Double, eastern: Bool) -> String? {
        guard v.isFinite, abs(v) < 1e15 else { return nil }
        let f = NumberFormatter()
        f.locale = Locale(identifier: eastern ? "ar_EG" : "en_US_POSIX")
        f.numberStyle = .decimal
        f.usesGroupingSeparator = false
        f.maximumFractionDigits = abs(v) < 1 ? 6 : 4
        return f.string(from: NSNumber(value: v == 0 ? 0 : v))
    }

    private struct Reader {
        private let c: [Character]
        private var i = 0
        /// Whether anything was reckoned; a bare number is no sum.
        private(set) var worked = false

        init(_ s: some StringProtocol) {
            c = s.filter { $0 != " " }.map {
                switch $0 {
                case "٠"..."٩": Character(String($0.wholeNumberValue!))
                case "×", "x": "*"
                case "÷", ":": "/"
                case "−": "-"
                case ",", "٫": "."
                case "٪": "%"
                default: $0
                }
            }
        }

        mutating func whole() -> Double? {
            guard let v = sum(), i == c.count else { return nil }
            return v
        }

        private mutating func take(_ set: String) -> Character? {
            guard i < c.count, set.contains(c[i]) else { return nil }
            i += 1
            return c[i - 1]
        }

        private mutating func sum() -> Double? {
            guard var v = product()?.value else { return nil }
            while let s = take("+-") {
                guard let n = product() else { return nil }
                // 200+10% is 220, as on a pocket calculator.
                let more = n.percent ? v * n.value : n.value
                v = s == "+" ? v + more : v - more
                worked = true
            }
            return v
        }

        private mutating func product() -> (value: Double, percent: Bool)? {
            guard let first = number() else { return nil }
            var v = first.value, percent = first.percent
            while let s = take("*/") {
                guard let n = number(), s == "*" || n.value != 0 else { return nil }
                v = s == "*" ? v * n.value : v / n.value
                percent = false
                worked = true
            }
            return (v, percent)
        }

        private mutating func number() -> (value: Double, percent: Bool)? {
            if take("-") != nil { return number().map { (-$0.value, $0.percent) } }
            var v: Double
            if take("(") != nil {
                guard let inner = sum(), take(")") != nil else { return nil }
                v = inner
            } else {
                var s = ""
                while let d = take("0123456789.") { s.append(d) }
                guard let n = Double(s) else { return nil }
                v = n
            }
            guard take("%") != nil else { return (v, false) }
            v /= 100
            return (v, true)
        }
    }
}
