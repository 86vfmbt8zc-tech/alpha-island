import Foundation

/// What the keyboard remembers, in its own private storage: settings arrive through the text field (see `Handshake`).
enum Store {
    private static let d = UserDefaults.standard
    private static let kTeach = "lawha.teaching", kTongue = "lawha.tongue"

    static func read() -> Teaching {
        guard let data = d.data(forKey: kTeach), let t = try? JSONDecoder().decode(Teaching.self, from: data) else { return Teaching() }
        return t
    }
    static func save(_ t: Teaching) {
        if let data = try? JSONEncoder().encode(t) { d.set(data, forKey: kTeach) }
    }
    static func tongue() -> Tongue { Tongue(rawValue: d.string(forKey: kTongue) ?? "") ?? .german }
    static func setTongue(_ t: Tongue) {
        d.set(t.rawValue, forKey: kTongue)
        d.set(([t] + tongues().filter { $0 != t }).prefix(4).map(\.rawValue), forKey: "lawha.tongues")
    }
    /// The ones chosen lately, the last one first.
    static func tongues() -> [Tongue] {
        (d.stringArray(forKey: "lawha.tongues") ?? [Tongue.german.rawValue]).compactMap(Tongue.init)
    }

    /// Whether Enter, and every pause, translates.
    static var translates: Bool {
        get { d.object(forKey: "lawha.translates") as? Bool ?? true }
        set { d.set(newValue, forKey: "lawha.translates") }
    }

    /// Where the fingers land. Distances only, never what was typed.
    static func aim() -> Aim {
        guard let data = d.data(forKey: "lawha.aim"), let a = try? JSONDecoder().decode(Aim.self, from: data) else { return Aim() }
        return a
    }
    static func save(_ a: Aim) { if let data = try? JSONEncoder().encode(a) { d.set(data, forKey: "lawha.aim") } }

    static var hand: Hand {
        get { Hand(rawValue: d.string(forKey: "lawha.hand") ?? "") ?? .spoken }
        set { d.set(newValue.rawValue, forKey: "lawha.hand") }
    }

    /// The page of the menu that was open last.
    static var tab: Tab {
        get { Tab(rawValue: d.string(forKey: "lawha.tab") ?? "") ?? .wallet }
        set { d.set(newValue.rawValue, forKey: "lawha.tab") }
    }

    /// The move of the last time the keyboard was open, so that the next one is another.
    static var lastMove: String {
        get { d.string(forKey: "lawha.move") ?? "" }
        set { d.set(newValue, forKey: "lawha.move") }
    }

    /// The looks that were worn last, the newest first.
    static var lastLooks: [String] {
        get { d.stringArray(forKey: "lawha.looks") ?? [] }
        set { d.set(newValue, forKey: "lawha.looks") }
    }

    static func script() -> Script { Script(rawValue: d.string(forKey: "lawha.script") ?? "") ?? .arabic }
    static func setScript(_ s: Script) {
        d.set(s.rawValue, forKey: "lawha.script")
        // At once: iOS may close the keyboard with the app, a moment after the change.
        d.synchronize()
    }

    // MARK: The words this person writes

    @MainActor private static var counts: [Script: [String: Int]] = [:]
    @MainActor private static var changed: Set<Script> = []

    @MainActor private static func table(_ s: Script) -> [String: Int] {
        if let t = counts[s] { return t }
        let t = d.dictionary(forKey: "lawha.words.\(s.rawValue)") as? [String: Int] ?? [:]
        counts[s] = t
        return t
    }

    @MainActor static func count(_ word: String, _ s: Script, by n: Int = 1) {
        var t = table(s)
        t[word, default: 0] += n
        if t[word]! <= 0 { t[word] = nil }
        // Words written once make room for the ones that come back.
        if t.count > 2500 { t = t.filter { $0.value > 1 } }
        counts[s] = t
        changed.insert(s)
    }

    /// Written this often, a word is one, whatever the lists say. Once or twice may be the same slip.
    private static let often = 3
    @MainActor static func words(_ s: Script) -> [String: Int] { table(s).filter { $0.value >= often } }
    @MainActor static func knows(_ word: String, _ s: Script) -> Bool { table(s)[word] ?? 0 >= often }
    /// The owner has said that this is how it is written.
    @MainActor static func trust(_ word: String, _ s: Script) { count(word, s, by: often) }

    /// The words that person writes most, the most frequent first.
    @MainActor static func favourites(_ s: Script) -> [String] {
        if let f = best[s] { return f }
        let f = words(s).sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(300).map(\.key)
        best[s] = f
        return f
    }
    @MainActor private static var best: [Script: [String]] = [:]

    /// Which word followed which, on this phone only. A pair seen once may be chance and goes first when there are too many.
    @MainActor private static var pairs: [Script: [String: Int]] = [:]
    @MainActor private static func followers(_ s: Script) -> [String: Int] {
        if let p = pairs[s] { return p }
        let p = d.dictionary(forKey: "lawha.pairs.\(s.rawValue)") as? [String: Int] ?? [:]
        pairs[s] = p
        return p
    }
    @MainActor static func follow(_ word: String, by next: String, _ s: Script) {
        var p = followers(s)
        p["\(word) \(next)", default: 0] += 1
        if p.count > 1500 { p = p.filter { $0.value > 1 } }
        pairs[s] = p
        changed.insert(s)
    }
    @MainActor static func next(after word: String, _ s: Script) -> [String] {
        let lead = word + " "
        return followers(s).filter { $0.value > 1 && $0.key.hasPrefix(lead) }.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(3).map { String($0.key.dropFirst(lead.count)) }
    }

    @MainActor static func saveWords() {
        for s in changed {
            if let t = counts[s] { d.set(t, forKey: "lawha.words.\(s.rawValue)") }
            if let p = pairs[s] { d.set(p, forKey: "lawha.pairs.\(s.rawValue)") }
        }
        changed = []
        best = [:]
    }
}
