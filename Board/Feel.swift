import UIKit

/// The keys as they are felt: each kind of key has a touch of its own, and some answer when the finger lifts.
/// Made of the phone's own small taps, one after the other where one is not enough. iOS allows them only with full access.
@MainActor
final class Feel {
    static let shared = Feel()

    enum Sense {
        /// A key goes down.
        case letter, space, delete, enter, turn
        /// It comes up again.
        case up
        /// What a held key does: delete again, or whole words; a new line; the letters hidden under a key.
        case again, word, held, opens
        /// The finger goes over to another letter, or takes one of the hidden ones.
        case pass, pick
        /// The letters fall and come back; the cursor goes a step, or jumps to another finger.
        case grab, back, step, jump
        /// The microphone opens and closes. What was asked for is there, or failed.
        case on, off, done, wrong
    }

    /// What hits, how hard, and how long after the press.
    private struct Tap {
        let style: UIImpactFeedbackGenerator.FeedbackStyle
        let force: CGFloat, after: Double
        init(_ style: UIImpactFeedbackGenerator.FeedbackStyle, _ force: CGFloat, after: Double = 0) { (self.style, self.force, self.after) = (style, force, after) }
    }

    private(set) var kind = "", force = 1
    private var motors: [Int: UIImpactFeedbackGenerator] = [:]
    private lazy var ticker = UISelectionFeedbackGenerator()
    private lazy var news = UINotificationFeedbackGenerator()
    private var stepped: TimeInterval = 0, turn = 0

    var isOn: Bool { !kind.isEmpty }

    /// One of `Touch.all`; the one that goes with the sound becomes what suits that sound.
    func load(_ touch: String, force: Int, sound: String) {
        let k = touch == Touch.own.id ? Self.suits(sound) : touch
        guard k != kind || force != self.force else { return }
        (kind, self.force) = (k, force)
        motors = [:]
        // The motor needs a moment to wake up: the first key should not be the one that waits.
        if isOn { motor(.light).prepare() }
    }

    private static func suits(_ sound: String) -> String {
        switch sound {
        case "typer", "office": "typer"
        case "blue", "brown": "mech"
        case "red", "cream", "velvet", "soft": "soft"
        case "black", "thock": "deep"
        case "crystal", "click": "crisp"
        default: "iphone"
        }
    }

    private func motor(_ s: UIImpactFeedbackGenerator.FeedbackStyle) -> UIImpactFeedbackGenerator {
        if let m = motors[s.rawValue] { return m }
        let m = UIImpactFeedbackGenerator(style: s)
        motors[s.rawValue] = m
        return m
    }

    func hit(_ s: Sense) {
        guard isOn else { return }
        #if DEBUG
        NSLog("lawha click: felt %@ %@", kind, String(describing: s))
        #endif
        switch s {
        case .pass, .step:
            guard CACurrentMediaTime() - stepped > 0.03 else { return }
            stepped = CACurrentMediaTime()
            ticker.selectionChanged()
            return ticker.prepare()
        case .done: return news.notificationOccurred(.success)
        case .wrong: return news.notificationOccurred(.error)
        default: break
        }
        // What is left of the last key gives way to the next one.
        if s != .up { turn += 1 }
        let now = turn, much: CGFloat = [0.6, 0.85, 1.15][min(max(0, force), 2)]
        for t in Self.taps(kind, s) {
            let f = min(1, t.force * much), m = motor(t.style)
            guard t.after > 0 else {
                m.impactOccurred(intensity: f)
                m.prepare()
                continue
            }
            m.prepare()
            DispatchQueue.main.asyncAfter(deadline: .now() + t.after) { [weak self] in
                MainActor.assumeIsolated { if self?.turn == now { m.impactOccurred(intensity: f) } }
            }
        }
    }

    private static func taps(_ kind: String, _ s: Sense) -> [Tap] {
        switch s {
        case .again: return [Tap(.light, 0.45)]
        case .word: return [Tap(.medium, 0.75)]
        case .held: return [Tap(.rigid, 0.6), Tap(.heavy, 1, after: 0.08)]
        // Something gives way, and there they are.
        case .opens: return [Tap(.soft, 0.6), Tap(.rigid, 0.7, after: 0.07)]
        case .pick: return [Tap(.rigid, 0.8)]
        // As the letters: they drop, and the last grains hardly make themselves felt.
        case .grab: return [Tap(.heavy, 0.75), Tap(.soft, 0.55, after: 0.09), Tap(.soft, 0.38, after: 0.18), Tap(.soft, 0.24, after: 0.28)]
        case .back: return [Tap(.soft, 0.35), Tap(.soft, 0.6, after: 0.1)]
        case .jump: return [Tap(.rigid, 0.6)]
        case .on: return [Tap(.soft, 0.5), Tap(.rigid, 0.8, after: 0.1)]
        case .off: return [Tap(.rigid, 0.7), Tap(.soft, 0.45, after: 0.1)]
        default: break
        }
        return switch (kind, s) {
        // The type bar strikes, and falls back when the finger lets go. Enter brings the carriage back.
        case ("typer", .letter): [Tap(.rigid, 0.85)]
        case ("typer", .space): [Tap(.medium, 0.75)]
        case ("typer", .delete): [Tap(.rigid, 0.7)]
        case ("typer", .enter): [Tap(.rigid, 0.8), Tap(.heavy, 0.95, after: 0.09)]
        case ("typer", .turn): [Tap(.medium, 0.85)]
        case ("typer", .up): [Tap(.light, 0.35)]
        // A switch: first the click, then the ground.
        case ("mech", .letter), ("mech", .delete): [Tap(.rigid, 0.45), Tap(.medium, 0.55, after: 0.04)]
        case ("mech", .space): [Tap(.medium, 0.5), Tap(.heavy, 0.6, after: 0.045)]
        case ("mech", .enter): [Tap(.medium, 0.6), Tap(.heavy, 0.85, after: 0.05)]
        case ("mech", .turn): [Tap(.rigid, 0.55)]
        case ("mech", .up): [Tap(.light, 0.42)]
        case ("soft", .letter): [Tap(.soft, 0.7)]
        case ("soft", .space): [Tap(.soft, 0.9)]
        case ("soft", .delete): [Tap(.soft, 0.6)]
        case ("soft", .enter): [Tap(.soft, 1), Tap(.soft, 0.6, after: 0.1)]
        case ("soft", .turn): [Tap(.soft, 0.55)]
        case ("deep", .letter): [Tap(.heavy, 0.55)]
        case ("deep", .space): [Tap(.heavy, 0.8)]
        case ("deep", .delete): [Tap(.heavy, 0.5)]
        case ("deep", .enter): [Tap(.heavy, 1)]
        case ("deep", .turn): [Tap(.medium, 0.55)]
        case ("crisp", .letter): [Tap(.rigid, 0.5)]
        case ("crisp", .space): [Tap(.rigid, 0.7)]
        case ("crisp", .delete): [Tap(.rigid, 0.6)]
        case ("crisp", .enter): [Tap(.rigid, 0.95)]
        case ("crisp", .turn): [Tap(.rigid, 0.4)]
        case (_, .up): []
        // As on the phone's own keys.
        case (_, .space): [Tap(.light, 0.8)]
        case (_, .enter): [Tap(.light, 1)]
        default: [Tap(.light, 0.7)]
        }
    }

    /// To choose by: a few letters, a space and Enter.
    func show() {
        let line: [(Sense, Double)] = [(.letter, 0), (.up, 0.09), (.letter, 0.2), (.up, 0.29), (.space, 0.42), (.enter, 0.66)]
        for (s, at) in line {
            DispatchQueue.main.asyncAfter(deadline: .now() + at) { MainActor.assumeIsolated { Feel.shared.hit(s) } }
        }
    }
}
