import CoreText
import UIKit

/// A line of text laid on the keys, a letter on each, while the space bar moves the cursor through it. Its rows break between words.
struct Sheet {
    /// A letter on a key. Rows count on over the pages of a long text; columns begin at the left.
    struct Tile {
        let guest: KeyCell.Guest
        let row: Int, column: Int
        /// Its place in the text, in UTF-16, and that of the first letter of its word.
        let at: Int, end: Int, word: Int
    }
    /// A place the cursor can take: so many keys of the row lie to its left.
    struct Stop { let at: Int, row: Int, edge: Int }

    private(set) var tiles: [Tile] = []
    /// From left to right, and from row to row the way the text is read. Where the direction of the writing turns a place of the text has
    /// two on screen, and both are here.
    private(set) var stops: [Stop] = []
    /// The rows of keys one page takes, 0 for the digits.
    let rows: [Int]

    func page(_ row: Int) -> Int { row / rows.count }
    func keys(_ row: Int) -> Int { rows[row % rows.count] }

    /// `sizes` tells how many keys with letters each row has, the digits first.
    init(_ text: String, rightToLeft: Bool, on sizes: [Int]) {
        let letters = Array(text)
        var places = [0]
        for c in letters { places.append(places.last! + c.utf16.count) }
        func size(_ row: Int) -> Int { sizes.indices.contains(row) ? sizes[row] : 0 }

        /// The rows of the text when it takes these rows of keys, again and again if it is long.
        func wrap(_ rows: [Int]) -> [Range<Int>] {
            var lines: [Range<Int>] = [], from = 0
            repeat {
                let to = min(letters.count, from + max(1, size(rows[lines.count % rows.count])))
                if to < letters.count, !letters[to].isWhitespace, let space = letters[from..<to].lastIndex(where: \.isWhitespace), space > from {
                    lines.append(from..<space)
                    from = space + 1
                } else {
                    lines.append(from..<to)
                    // The space at the end of a row needs no key.
                    from = to < letters.count && letters[to].isWhitespace ? to + 1 : to
                    if from == letters.count, to < from { lines.append(from..<from) }
                }
            } while from < letters.count
            return lines
        }
        // A short text lies in the middle, a longer one on the rows of the letters, and the longest takes the digits too.
        let all = sizes.indices.filter { sizes[$0] > 0 }
        var used = all.isEmpty ? [0] : all, lines: [Range<Int>]?
        for way in [[2], [1, 2], [1, 2, 3]] where lines == nil && way.allSatisfy({ size($0) > 0 }) {
            let found = wrap(way)
            if found.count <= way.count { (used, lines) = (way, found) }
        }
        rows = used

        var words = [Int](repeating: 0, count: letters.count), word = 0
        for (i, c) in letters.enumerated() {
            if c.isWhitespace { word = i + 1 }
            words[i] = word
        }
        for (r, line) in (lines ?? wrap(used)).enumerated() {
            let wide = size(used[r % used.count]), left = rightToLeft ? wide - line.count : 0
            var here: [Stop] = []
            func put(_ i: Int, _ edge: Int) { if here.last?.at != places[i] { here.append(Stop(at: places[i], row: r, edge: left + edge)) } }
            for (column, (offset, back)) in Self.order(letters[line], rightToLeft).enumerated() {
                let i = line.lowerBound + offset, c = letters[i]
                put(back ? i + 1 : i, column)
                put(back ? i : i + 1, column + 1)
                guard !c.isWhitespace else { continue }
                // Each letter in the shape it has in its word.
                let before = i > 0 && Self.joinsNext(letters[i - 1]) && Self.joins(c), after = i + 1 < letters.count && Self.joinsNext(c) && Self.joins(letters[i + 1])
                tiles.append(Tile(guest: .init(text: String(c), before: before, after: after), row: r, column: left + column, at: places[i], end: places[i + 1], word: words[i]))
            }
            if here.isEmpty { here = [Stop(at: places[line.lowerBound], row: r, edge: rightToLeft ? wide : 0)] }
            stops = rightToLeft ? here + stops : stops + here
        }
    }

    /// The letters of a row from left to right, and which of them run to the left. CoreText knows the rules; it is asked with letters
    /// that never join, so that each stays one.
    private static func order(_ row: ArraySlice<Character>, _ rightToLeft: Bool) -> [(Int, Bool)] {
        guard !row.isEmpty else { return [] }
        let plain = (rightToLeft ? "\u{200F}" : "\u{200E}") + row.map(stand).joined()
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: plain, attributes: [.font: UIFont.systemFont(ofSize: 17)]))
        var list: [(Int, Bool)] = []
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let r = CTRunGetStringRange(run), back = CTRunGetStatus(run).contains(.rightToLeft)
            let all = Array(max(1, r.location)..<max(1, r.location + r.length))
            list += (back ? all.reversed() : all).map { ($0 - 1, back) }
        }
        return list
    }

    private static func stand(_ c: Character) -> String {
        guard let s = c.unicodeScalars.first else { return "!" }
        if c.isWhitespace { return " " }
        if s.properties.numericType == .decimal { return "1" }
        if isArabic(s) { return "\u{05D0}" }
        if s.properties.isAlphabetic { return "a" }
        return ".,:/".unicodeScalars.contains(s) ? ":" : "+-".unicodeScalars.contains(s) ? "+" : "!"
    }

    static func isArabic(_ s: Unicode.Scalar) -> Bool {
        s.properties.isAlphabetic && ((0x590...0x8FF).contains(s.value) || (0xFB1D...0xFDFF).contains(s.value) || (0xFE70...0xFEFC).contains(s.value))
    }

    /// Whether a letter joins the one before it, and the one after it.
    private static func joins(_ c: Character) -> Bool { c.unicodeScalars.first.map { isArabic($0) && $0 != "ء" } ?? false }
    private static func joinsNext(_ c: Character) -> Bool { joins(c) && !"اأإآٱدذرزژوؤىة".unicodeScalars.contains(c.unicodeScalars.first!) }
}
