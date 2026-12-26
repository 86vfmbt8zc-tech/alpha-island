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

    /// The move of the last time the keyboard was open, so that the next one is another.
    static var lastMove: String {
        get { d.string(forKey: "lawha.move") ?? "" }
        set { d.set(newValue, forKey: "lawha.move") }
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

    @MainActor static func saveWords() {
        for s in changed { d.set(counts[s], forKey: "lawha.words.\(s.rawValue)") }
        changed = []
    }
}
