import Foundation

/// Turns the line a finger draws over the letters into words.
///
/// Every word is a line of its own: from the middle of its first letter to the next, to the last.
/// The decoder looks for the words whose line lies closest to the finger's and prefers the common ones.
final class Swipe: @unchecked Sendable {
    /// The letters in key order. A letter hidden under another key is reached through that key.
    struct Keys: Equatable {
        /// Middle of each key, in key widths across and rows down.
        var middles: [(x: Float, y: Float)]
        var index: [Character: Int]

        static func == (a: Keys, b: Keys) -> Bool {
            a.index == b.index && a.middles.count == b.middles.count && zip(a.middles, b.middles).allSatisfy { $0.x == $1.x && $0.y == $1.y }
        }

        func path(of word: String) -> [Int]? {
            var out: [Int] = []
            for c in word.lowercased() {
                guard let base = Swipe.base[c] ?? (c == "'" ? nil : c) else { continue }
                for b in base.isEmptyMark ? [] : [base] {
                    guard let i = index[b] else { return nil }
                    if out.last != i { out.append(i) }
                }
            }
            return out.count > 1 ? out : nil
        }
    }

    fileprivate static let base: [Character: Character] = [
        "أ": "ا", "إ": "ا", "آ": "ا", "ئ": "ي", "ؤ": "و", "ڤ": "ف", "پ": "ب", "گ": "ك", "چ": "ج", "ژ": "ز",
    ]

    private struct Word {
        let text: String
        let score: Float          // log10 of how common it is
        let start: Int32          // where its keys begin in `path`
        let count: Int32
        let length: Float         // of its line, in key widths
    }

    private let keys: Keys
    private var words: [Word] = []
    /// The keys of every word, one after the other.
    private var path: [UInt8] = []
    /// Words by first and last key.
    private var ends: [Int: [Int32]] = [:]
    private static let points = 32

    /// `list` holds one word per line: the word, a tab, ten times the log10 of its frequency per billion.
    init(keys: Keys, list: String, own: [String: Int] = [:]) {
        self.keys = keys
        words.reserveCapacity(45_000)
        path.reserveCapacity(260_000)
        for line in list.utf8.split(separator: 10) {
            guard let tab = line.lastIndex(of: 9), let z = Float(String(Substring(line[line.index(after: tab)...]))) else { continue }
            add(String(Substring(line[..<tab])), z / 10)
        }
        // Words the owner uses count as common ones.
        for (w, n) in own { add(w, min(6, 4.6 + log10(Float(max(1, n))))) }
        spell()
    }

    // MARK: Letter by letter

    /// The words once more, spelled in keys and put in order, to know what may follow the letters typed so far.
    private var letters: [UInt8] = []
    private var starts: [Int32] = [0]
    private var order: [Int32] = []
    private var first: [Float] = []

    private func keysOf(_ text: String) -> [UInt8]? {
        var out: [UInt8] = []
        for c in text.lowercased() {
            guard let i = keys.index[Self.base[c] ?? c] else {
                if c == "'" || c.isEmptyMark { continue }
                return nil
            }
            out.append(UInt8(i))
        }
        return out
    }

    private func spell() {
        letters.reserveCapacity(path.count * 5 / 4)
        starts.reserveCapacity(words.count + 1)
        for w in words {
            letters += keysOf(w.text) ?? []
            starts.append(Int32(letters.count))
        }
        order = Array(0..<Int32(words.count))
        letters.withUnsafeBufferPointer { l in
            starts.withUnsafeBufferPointer { s in
                order.sort { a, b in
                    var i = Int(s[Int(a)]), j = Int(s[Int(b)])
                    let m = Int(s[Int(a) + 1]), n = Int(s[Int(b) + 1])
                    while i < m, j < n {
                        if l[i] != l[j] { return l[i] < l[j] }
                        i += 1
                        j += 1
                    }
                    return m - i < n - j
                }
            }
        }
        first = count(after: [])
    }

    /// Where in `order` the words that begin like this are.
    private func beginning(_ p: [UInt8]) -> Range<Int> {
        func compare(_ w: Int32) -> Int {
            let a = Int(starts[Int(w)]), b = Int(starts[Int(w) + 1])
            for (i, k) in p.enumerated() {
                if a + i >= b { return -1 }
                if letters[a + i] != k { return letters[a + i] < k ? -1 : 1 }
            }
            return 0
        }
        func edge(_ past: Int) -> Int {
            var low = 0, high = order.count
            while low < high {
                let m = (low + high) / 2
                if compare(order[m]) < past { low = m + 1 } else { high = m }
            }
            return low
        }
        return edge(0)..<edge(1)
    }

    private func count(after p: [UInt8]) -> [Float] {
        var out = [Float](repeating: 0, count: keys.middles.count)
        for o in beginning(p) {
            let w = Int(order[o]), at = Int(starts[w]) + p.count
            if at < Int(starts[w + 1]) { out[Int(letters[at])] += pow(10, words[w].score - 3) }
        }
        return out
    }

    /// How likely each letter is after these, 0…1 and never quite 0: people write words no list has.
    func chances(after typed: String) -> [Character: Float] {
        let p = keysOf(typed)
        let found = typed.isEmpty ? first : p.map(count) ?? []
        let sum = found.reduce(0, +), even = 1 / Float(max(1, keys.middles.count))
        // A beginning that few words have says little about the next letter.
        let sure = sum / (sum + 3) * 0.88
        return keys.index.mapValues { i in (1 - sure) * even + (sum > 0 ? sure * found[i] / sum : 0) }
    }

    /// The commonest words that begin with these letters, and when there are none, those one neighbouring key away.
    func complete(_ typed: String, count n: Int = 3) -> [String] {
        guard let p = keysOf(typed), p.count > 1 else { return [] }
        var best: [(Float, Int)] = []
        func offer(_ w: Int, _ score: Float) {
            // Most words fall out here, before anything is compared letter by letter.
            guard best.count < n || score > best[n - 1].0, words[w].text != typed, !best.contains(where: { words[$0.1].text == words[w].text }) else { return }
            best.append((score, w))
            best.sort { $0.0 > $1.0 }
            if best.count > n { best.removeLast() }
        }
        let range = beginning(p)
        for o in range {
            let w = Int(order[o]), more = Int(starts[w + 1]) - Int(starts[w]) - p.count
            offer(w, words[w].score - (more > 4 ? 0.3 : 0))
        }
        guard best.isEmpty, p.count > 2 else { return best.map { words[$0.1].text } }
        for w in words.indices where Int(starts[w + 1]) - Int(starts[w]) == p.count {
            var wrong = 0, far: Float = 0
            let a = Int(starts[w])
            for i in p.indices where letters[a + i] != p[i] {
                wrong += 1
                let d = distance(keys.middles[Int(letters[a + i])], keys.middles[Int(p[i])])
                far += d
                if wrong > 1, p.count < 6 || wrong > 2 || d > 1.7 { wrong = 9; break }
                if d > 1.7 { wrong = 9; break }
            }
            if wrong < 3 { offer(w, words[w].score - far * 0.9) }
        }
        return best.map { words[$0.1].text }
    }

    func knows(_ word: String) -> Bool {
        guard let p = keysOf(word) else { return false }
        return beginning(p).contains { Int(starts[Int(order[$0]) + 1]) - Int(starts[Int(order[$0])]) == p.count }
    }

    private func add(_ text: String, _ score: Float) {
        guard let route = keys.path(of: text) else { return }
        var length: Float = 0
        for (a, b) in zip(route, route.dropFirst()) { length += distance(keys.middles[a], keys.middles[b]) }
        ends[route[0] << 8 | route[route.count - 1], default: []].append(Int32(words.count))
        words.append(Word(text: text, score: score, start: Int32(path.count), count: Int32(route.count), length: length))
        for k in route { path.append(UInt8(k)) }
    }

    private func distance(_ a: (x: Float, y: Float), _ b: (x: Float, y: Float)) -> Float {
        let dx = a.x - b.x, dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot()
    }

    /// The likeliest words, best first. `finger` is in the same units as the keys.
    func read(_ finger: [(x: Float, y: Float)], count: Int = 3) -> [String] {
        guard finger.count > 2, let first = finger.first, let last = finger.last else { return [] }
        var drawn: Float = 0
        for (a, b) in zip(finger, finger.dropFirst()) { drawn += distance(a, b) }
        guard drawn > 0.8 else { return [] }
        let line = Self.even(finger, total: drawn, distance)

        func near(_ p: (x: Float, y: Float), _ reach: Float) -> [Int] {
            keys.middles.indices.filter { distance(keys.middles[$0], p) < reach }
        }
        var found: [(word: Int32, cost: Float)] = []
        var template = [(x: Float, y: Float)](repeating: (0, 0), count: Self.points)
        for a in near(first, 1.35) {
            for b in near(last, 1.35) {
                for w in ends[a << 8 | b] ?? [] {
                    let word = words[Int(w)]
                    // Corners get cut and overshot, but not by this much.
                    guard abs(word.length - drawn) < 1.2 + 0.35 * max(word.length, drawn) else { continue }
                    fill(&template, word)
                    var sum: Float = 0
                    for i in 0..<Self.points {
                        let d = distance(line[i], template[i])
                        sum += d * d
                    }
                    let edge = distance(line[0], template[0]), tail = distance(line[Self.points - 1], template[Self.points - 1])
                    let cost = sum / Float(Self.points) + 0.12 * (edge * edge + tail * tail)
                    if cost < 2.2 { found.append((w, cost * 11 - word.score * 0.95)) }
                }
            }
        }
        // The closest few are compared again, letting the finger run a little ahead or behind.
        found.sort { $0.cost < $1.cost }
        var best: [(text: String, cost: Float)] = []
        for f in found.prefix(60) {
            let word = words[Int(f.word)]
            fill(&template, word)
            best.append((word.text, elastic(line, template) * 16 - word.score * 0.95))
        }
        best.sort { $0.cost < $1.cost }
        var out: [String] = []
        for b in best where !out.contains(b.text) {
            out.append(b.text)
            if out.count == count { break }
        }
        return out
    }

    /// Lays the word's line out as evenly spaced points.
    private func fill(_ out: inout [(x: Float, y: Float)], _ w: Word) {
        func middle(_ i: Int) -> (x: Float, y: Float) { keys.middles[Int(path[Int(w.start) + i])] }
        let step = w.length / Float(Self.points - 1)
        var leg = 0, walked: Float = 0
        var a = middle(0), b = middle(1)
        var long = distance(a, b)
        for i in 0..<Self.points {
            let want = Float(i) * step
            while want > walked + long, leg < Int(w.count) - 2 {
                walked += long
                leg += 1
                a = b
                b = middle(leg + 1)
                long = distance(a, b)
            }
            let t = long > 0 ? min(1, (want - walked) / long) : 0
            out[i] = (a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
        }
    }

    private static func even(_ p: [(x: Float, y: Float)], total: Float, _ distance: ((x: Float, y: Float), (x: Float, y: Float)) -> Float) -> [(x: Float, y: Float)] {
        let step = total / Float(points - 1)
        var out = [p[0]], walked: Float = 0, next = step
        for (a, b) in zip(p, p.dropFirst()) {
            let long = distance(a, b)
            while long > 0, next <= walked + long, out.count < points {
                let t = (next - walked) / long
                out.append((a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t))
                next += step
            }
            walked += long
        }
        while out.count < points { out.append(p[p.count - 1]) }
        return out
    }

    /// Mean squared distance along the best pairing of the two lines (dynamic time warping in a narrow band).
    private func elastic(_ a: [(x: Float, y: Float)], _ b: [(x: Float, y: Float)]) -> Float {
        let n = Self.points, band = 5
        var before = [Float](repeating: .infinity, count: n), now = before
        for i in 0..<n {
            for j in 0..<n { now[j] = .infinity }
            for j in max(0, i - band)...min(n - 1, i + band) {
                let d = distance(a[i], b[j])
                // Leaving the even pairing costs a little, or every line would fit every word.
                let slip: Float = 0.02
                var from: Float = i == 0 && j == 0 ? 0 : .infinity
                if i > 0, j > 0 { from = min(from, before[j - 1]) }
                if i > 0 { from = min(from, before[j] + slip) }
                if j > 0 { from = min(from, now[j - 1] + slip) }
                now[j] = from + d * d
            }
            swap(&before, &now)
        }
        return before[n - 1] / Float(n)
    }
}

private extension Character {
    /// Vowel marks are not drawn.
    var isEmptyMark: Bool { unicodeScalars.allSatisfy { $0.properties.canonicalCombiningClass != .notReordered } }
}
