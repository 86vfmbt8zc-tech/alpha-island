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
        let at: Int32             // where its letters begin in `file`, or in `mine` when below zero
        let size: Int32
        let score: Float          // log10 of how common it is
        let start: Int32          // where its keys begin in `path`
        let count: Int32
        let length: Float         // of its line, in key widths
    }

    private let keys: Keys
    /// The list as it lies on the disk. iOS counts what a keyboard keeps in memory and closes it when that is too much;
    /// a file that is only looked into does not count, so the words stay there.
    private let file: Data
    /// The owner's own words, one after the other.
    private var mine: [UInt8] = []
    private var words: [Word] = []
    /// The keys of every word, one after the other.
    private var path: [UInt8] = []
    /// Words by first and last key.
    private var ends: [Int: [Int32]] = [:]
    private static let points = 32

    /// `list` holds one word per line: the word, a tab, ten times the log10 of its frequency per billion.
    init(keys: Keys, list: Data, own: [String: Int] = [:]) {
        self.keys = keys
        file = list
        words.reserveCapacity(45_000 + own.count)
        path.reserveCapacity(240_000)
        list.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            var from = 0
            while from < b.count {
                var tab = from
                while tab < b.count, b[tab] != 9, b[tab] != 10 { tab += 1 }
                var end = tab, tenths: Float = 0
                while end < b.count, b[end] != 10 {
                    if (48...57).contains(b[end]) { tenths = tenths * 10 + Float(b[end] - 48) }
                    end += 1
                }
                if tab > from, end > tab { add(String(decoding: b[from..<tab], as: UTF8.self), at: Int32(from), tenths / 10) }
                from = end + 1
            }
        }
        // Words the owner uses count as common ones.
        for (w, n) in own {
            let at = mine.count
            mine += Array(w.utf8)
            add(w, at: Int32(-1 - at), min(6, 4.6 + log10(Float(max(1, n)))))
        }
        spell()
    }

    convenience init(keys: Keys, list: String, own: [String: Int] = [:]) { self.init(keys: keys, list: Data(list.utf8), own: own) }

    private func text(_ w: Int) -> String {
        let at = Int(words[w].at), size = Int(words[w].size)
        if at < 0 { return String(decoding: mine[(-1 - at)..<(-1 - at + size)], as: UTF8.self) }
        return file.withUnsafeBytes { String(decoding: $0[at..<at + size], as: UTF8.self) }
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
        for w in words.indices {
            letters += keysOf(text(w)) ?? []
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
            guard best.count < n || score > best[n - 1].0, text(w) != typed, !best.contains(where: { text($0.1) == text(w) }) else { return }
            best.append((score, w))
            best.sort { $0.0 > $1.0 }
            if best.count > n { best.removeLast() }
        }
        let range = beginning(p)
        for o in range {
            let w = Int(order[o]), more = Int(starts[w + 1]) - Int(starts[w]) - p.count
            offer(w, words[w].score - (more > 4 ? 0.3 : 0))
        }
        guard best.isEmpty, p.count > 2 else { return best.map { text($0.1) } }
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
        return best.map { text($0.1) }
    }

    func knows(_ word: String) -> Bool {
        keysOf(word).map { exact($0) != nil } ?? false
    }

    // MARK: Correcting

    /// The commonest word spelled with exactly these keys.
    private func exact(_ p: some Collection<UInt8>) -> Int? {
        let p = Array(p)
        guard p.count > 1 else { return nil }
        var low = 0, high = order.count
        while low < high {
            let m = (low + high) / 2, a = Int(starts[Int(order[m])]), b = Int(starts[Int(order[m]) + 1])
            var i = 0
            while i < p.count, a + i < b, letters[a + i] == p[i] { i += 1 }
            // Before `p` when it ends sooner or its first other letter comes earlier.
            if i < p.count, a + i == b || letters[a + i] < p[i] { low = m + 1 } else { high = m }
        }
        var best: Int?
        while low < order.count {
            let w = Int(order[low]), a = Int(starts[w])
            guard Int(starts[w + 1]) - a == p.count, letters[a..<a + p.count].elementsEqual(p) else { break }
            if best.map({ words[w].score > words[$0].score }) ?? true { best = w }
            low += 1
        }
        return best
    }

    /// What Arabic hangs on the front and the back of a word. A list of words has only some of these forms.
    private lazy var fronts = ["", "و", "ف", "ب", "ل", "ك", "ال", "وال", "بال", "فال", "كال", "لل", "ع", "عال", "هال", "ما", "وما", "م", "ن", "ت", "ي", "ون", "وت", "وي", "با", "بن", "بت", "بي"].compactMap(keysOf)
    /// Fronts of verbs. The list does not tell verbs from nouns, so what is known only through these is not known for sure.
    private lazy var loose = Set(["م", "ن", "ت", "ي", "ون", "وت", "وي", "با", "بن", "بت", "بي", "ك", "ع"].compactMap(keysOf))
    /// Written like this so often that the right form is known at once.
    private static let common: [String: String] = [
        "مزال": "مازال", "مزالت": "مازالت", "مزلت": "مازلت", "مزلنا": "مازلنا", "لاكن": "لكن", "ولاكن": "ولكن", "شكرن": "شكرا", "طبعن": "طبعا", "ايضن": "أيضا", "ايظا": "أيضا", "ايظن": "أيضا",
        "اظافة": "إضافة", "الاظافة": "الإضافة", "لحضة": "لحظة", "لحضات": "لحظات", "بالظبط": "بالضبط", "بظبط": "بالضبط", "ضروف": "ظروف", "الضروف": "الظروف", "ضرف": "ظرف", "نضيفة": "نظيفة",
        "ننتضر": "ننتظر", "انتضر": "انتظر", "انتضار": "انتظار", "اضن": "أظن", "نضام": "نظام", "النضام": "النظام", "منضمة": "منظمة", "ظرورة": "ضرورة", "ظروري": "ضروري", "مواظيع": "مواضيع",
        "هاكذا": "هكذا", "هاؤلاء": "هؤلاء", "لاشئ": "لا شيء", "شئ": "شيء", "شيئ": "شيء", "انشاءالله": "إن شاء الله", "مسؤل": "مسؤول", "مسئول": "مسؤول", "اسئلة": "أسئلة",
    ]
    private lazy var backs = ["", "ها", "هم", "كم", "نا", "ني", "ك", "ه", "ي", "ش", "هاش", "وش", "كش", "نيش", "لك", "لي", "لو", "له", "لها", "لهم", "لكم", "لنا", "لكش", "ليش", "ين", "ون", "ات", "ة", "وا", "و", "وه", "وها", "وهم", "وني", "ت", "ا", "تو", "توا"].compactMap(keysOf)

    private enum Known { case yes, maybe, no }

    /// Whether this is a word, or a known one with something hung on it.
    private func isWord(_ p: [UInt8]) -> Known {
        if exact(p) != nil { return .yes }
        var maybe = false
        for f in fronts where p.starts(with: f) {
            for b in backs where f.count + b.count > 0 && p.count - f.count - b.count >= 3 && p.suffix(b.count).elementsEqual(b) {
                // The same letter twice at the end is a slip, not an ending.
                if b.count == 1, p[p.count - 2] == b[0] { continue }
                if exact(p[f.count..<p.count - b.count]) != nil {
                    if loose.contains(f) { maybe = true } else { return .yes }
                }
            }
        }
        return maybe ? .maybe : .no
    }

    /// Letters that are taken for one another although their keys lie apart.
    private lazy var mixed: Set<Int> = {
        var out: Set<Int> = []
        for pair in ["ضظ", "ذد", "ةه", "ىي", "تط", "سص", "ثت", "ىا", "ةا", "ءا"] {
            let k = pair.compactMap { keys.index[$0] }
            if k.count == 2 { out.formUnion([k[0] << 8 | k[1], k[1] << 8 | k[0]]) }
        }
        return out
    }()

    /// What a finished word was most likely meant to be. Nil when it is a word already, or when nothing comes near.
    /// Only a `sure` one may be put in unasked: a wrong correction costs more than a missed one.
    /// `felt`: where the fingers came down has been looked at already, so a neighbouring key is no longer a guess to make.
    func correct(_ typed: String, latin: Bool = false, felt: Bool = false) -> (text: String, sure: Bool)? {
        guard typed.count > 2, let p = keysOf(typed) else { return nil }
        if let w = exact(p) {
            // «dont», «im»: the same letters, with the apostrophe left out.
            let t = text(w)
            return latin && t.contains("'") && !typed.contains("'") && t != typed.lowercased() ? (t, true) : nil
        }
        if !latin, let right = Self.common[typed] { return (right, true) }
        let known = latin ? .no : isWord(p)
        guard known != .yes else { return nil }
        // A key that answered twice: without the second letter it is a word.
        let whole = Array(typed)
        if known == .no, whole.count == p.count {
            for i in p.indices.dropFirst().reversed() where p[i] == p[i - 1] {
                var q = p, once = whole
                q.remove(at: i)
                once.remove(at: i)
                if exact(q).map({ words[$0].score > 4.2 }) ?? false || !latin && i == p.count - 1 && isWord(q) == .yes { return (String(once), true) }
            }
        }

        var best: (text: String, score: Float)?, next: Float = -.infinity
        func offer(_ text: String, _ score: Float) {
            guard text != best?.text else { return }
            if score > best?.score ?? -.infinity { next = max(next, best?.score ?? -.infinity); best = (text, score) } else { next = max(next, score) }
        }
        func search(_ s: [UInt8], _ less: Float, _ write: (String) -> String) {
            func test(_ q: [UInt8], _ cost: Float) {
                if let w = exact(q) { offer(write(self.text(w)), words[w].score - cost * 1.3 - less) }
            }
            for i in s.indices {
                let edge: Float = i == 0 ? 0.35 : 0
                var q = s
                // A neighbouring key
                for k in keys.middles.indices where k != Int(s[i]) {
                    let d = distance(keys.middles[k], keys.middles[Int(s[i])]), alike = mixed.contains(Int(s[i]) << 8 | k)
                    guard d < 1.75 && !felt || alike else { continue }
                    q[i] = UInt8(k)
                    test(q, (alike ? 0.75 : d < 1.1 ? 0.9 : 1.15) + edge)
                }
                // One too many
                q = s
                q.remove(at: i)
                let twin = i > 0 && s[i] == s[i - 1]
                let near = (i > 0 && distance(keys.middles[Int(s[i])], keys.middles[Int(s[i - 1])]) < 1.1) || (i + 1 < s.count && distance(keys.middles[Int(s[i])], keys.middles[Int(s[i + 1])]) < 1.1)
                test(q, twin ? 0.4 : (near ? 1 : 1.7) + edge)
                // Two in the wrong order
                if i + 1 < s.count, s[i] != s[i + 1] {
                    q = s
                    q.swapAt(i, i + 1)
                    test(q, 0.75 + edge)
                }
            }
            // One missing
            for i in 0...s.count {
                for k in keys.middles.indices {
                    var q = s
                    q.insert(UInt8(k), at: i)
                    let twin = (i > 0 && Int(s[i - 1]) == k) || (i < s.count && Int(s[i]) == k)
                    test(q, twin ? 0.7 : 1.15 + (i == 0 ? 0.35 : 0))
                }
            }
        }
        search(p, 0) { $0 }
        if !latin {
            if whole.count == p.count {
                for f in fronts where p.starts(with: f) {
                    for b in backs where f.count + b.count > 0 && p.count - f.count - b.count >= 3 && p.suffix(b.count).elementsEqual(b) {
                        let front = String(whole[..<f.count]), back = String(whole[(whole.count - b.count)...])
                        search(Array(p[f.count..<p.count - b.count]), 0.45 + 0.35 * Float((f.isEmpty ? 0 : 1) + (b.isEmpty ? 0 : 1))) { front + $0 + back }
                    }
                }
            }
        }
        // The space that was not felt.
        if p.count > 4 {
            for i in 2...(p.count - 2) {
                guard let a = exact(p[..<i]), let b = exact(p[i...]), words[a].score > 5.4, words[b].score > 4.8 else { continue }
                offer(text(a) + " " + text(b), min(words[a].score, words[b].score) - 1.8)
            }
        }
        // Tried on 1,500 made-up slips of each kind: at these limits about one correction in thirty is wrong.
        guard let best else { return nil }
        let short: Float = p.count == 3 ? 1.4 : 0, ahead = best.score - next
        if known == .no, best.score > 3.2 + short, ahead > 0.8 { return (best.text, true) }
        return best.score > 2.8 + short && ahead > 0.3 ? (best.text, false) : nil
    }

    /// The same, judged by where the finger came down for every letter and not only by the letters that came out: a touch on the edge
    /// between two keys says that it may have been either. `touches` are in the units of the keys, without the habits of the hand.
    func reread(_ typed: String, _ touches: [(x: Float, y: Float)], latin: Bool = false) -> (text: String, sure: Bool)? {
        guard let p = keysOf(typed), p.count > 2, p.count < 17, p.count == touches.count, typed.count == p.count else { return nil }
        let known = latin ? exact(p) == nil ? .no : .yes : isWord(p)
        guard known != .yes else { return nil }
        let n = p.count
        /// How badly each touch fits each key, in powers of ten like the scores of the words. The key it was taken for costs nothing.
        var price = [[Float]](repeating: [], count: n)
        for i in 0..<n {
            let t = touches[i]
            let row = keys.middles.map { k -> Float in
                let dx = (k.x - t.x) / Self.wide, dy = (k.y - t.y) / Self.high
                return (dx * dx + dy * dy) * 0.217
            }
            let own = row[Int(p[i])]
            price[i] = row.map { max(0, $0 - own) }
        }
        let near = price.map { row in row.indices.filter { row[$0] < Self.furthest }.map { (UInt8($0), row[$0]) }.sorted { $0.1 < $1.1 } }

        var best: (text: String, score: Float)?, next: Float = -.infinity
        /// Walks the sorted list letter by letter; most branches end after two or three.
        func walk(_ range: Range<Int>, _ i: Int, _ end: Int, _ from: Int, _ cost: Float, _ write: (String) -> String) {
            if i == end {
                for o in range {
                    let w = Int(order[o])
                    guard Int(starts[w + 1]) - Int(starts[w]) == end - from else { break }
                    let score = words[w].score - cost
                    if score > best?.score ?? -.infinity {
                        let t = write(text(w))
                        if t != best?.text { next = max(next, best?.score ?? -.infinity) }
                        best = (t, score)
                    } else if score > next, write(text(w)) != best?.text { next = score }
                }
                return
            }
            for (k, c) in near[i] where cost + c < Self.limit {
                var low = range.lowerBound, high = range.upperBound
                func edge(_ k: Int) -> Int {
                    var a = low, b = high
                    while a < b {
                        let m = (a + b) / 2, w = Int(order[m]), at = Int(starts[w]) + i - from
                        if at >= Int(starts[w + 1]) || Int(letters[at]) < k { a = m + 1 } else { b = m }
                    }
                    return a
                }
                low = edge(Int(k))
                high = edge(Int(k) + 1)
                if low < high { walk(low..<high, i + 1, end, from, cost + c, write) }
            }
        }
        walk(0..<order.count, 0, n, 0, 0) { $0 }
        if !latin {
            for f in fronts {
                var a: Float = 0
                for (i, k) in f.enumerated() where i < n { a += price[i][Int(k)] }
                guard a < Self.furthest else { continue }
                for b in backs where f.count + b.count > 0 && n - f.count - b.count >= 3 {
                    var c = a
                    for (i, k) in b.enumerated() { c += price[n - b.count + i][Int(k)] }
                    guard c < Self.furthest else { continue }
                    let front = String(f.map { name[Int($0)] }), back = String(b.map { name[Int($0)] })
                    walk(0..<order.count, f.count, n - b.count, f.count, c + 0.45 + 0.35 * Float((f.isEmpty ? 0 : 1) + (b.isEmpty ? 0 : 1))) { front + $0 + back }
                }
            }
        }
        guard let best else { return nil }
        let short: Float = n == 3 ? Self.shortMore : 0, ahead = best.score - next
        if best.score > (known == .no ? Self.enough : Self.enough + Self.maybeMore) + short, ahead > Self.clear { return (best.text, true) }
        return best.score > 2.4 + short && ahead > 0.3 ? (best.text, false) : nil
    }
    /// The spread of touches, how far one may be off, and how common and how far ahead a word must be to be put in unasked. Tried on
    /// simulated fingers: of the words a careful hand misses, these mend two in five, and those of a thick finger more.
    private static let wide: Float = 0.33, high: Float = 0.38, furthest: Float = 3, limit: Float = 4, enough: Float = 2.8, clear: Float = 0.6, shortMore: Float = 1.2, maybeMore: Float = 0.8
    private lazy var name: [Character] = {
        var out = [Character](repeating: " ", count: keys.middles.count)
        for (c, i) in keys.index { out[i] = c }
        return out
    }()

    private func add(_ text: String, at: Int32, _ score: Float) {
        guard let route = keys.path(of: text) else { return }
        var length: Float = 0
        for (a, b) in zip(route, route.dropFirst()) { length += distance(keys.middles[a], keys.middles[b]) }
        ends[route[0] << 8 | route[route.count - 1], default: []].append(Int32(words.count))
        words.append(Word(at: at, size: Int32(text.utf8.count), score: score, start: Int32(path.count), count: Int32(route.count), length: length))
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
            best.append((text(Int(f.word)), elastic(line, template) * 16 - word.score * 0.95))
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
