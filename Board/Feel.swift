import CoreHaptics
import UIKit

/// The keys as they are felt. Each touch is made of beats with a force and a sharpness of their own, as one would describe a material,
/// and played by the phone's haptic engine in the same moment in which the finger lands. iOS allows it only with full access.
@MainActor
final class Feel {
    static let shared = Feel()

    enum Sense: CaseIterable {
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

    /// `sharp`: 0 is round and dull, 1 like a needle. `long`: it hums on for so many seconds; without it is a single tap.
    struct Beat {
        var force, sharp: Float
        var at = 0.0, long = 0.0
        init(_ force: Float, _ sharp: Float, at: Double = 0, long: Double = 0) { (self.force, self.sharp, self.at, self.long) = (force, sharp, at, long) }
    }

    private(set) var kind = "", force = 1
    private let engine = Engine()
    private lazy var plain = Plain()
    private var stepped: TimeInterval = 0

    var isOn: Bool { !kind.isEmpty }

    /// One of `Touch.all`; the one that goes with the sound becomes what suits that sound.
    func load(_ touch: String, force: Int, sound: String) {
        let k = touch == Touch.own.id ? Self.suits(sound) : Touch.named(touch).id
        guard k != kind || force != self.force else { return }
        (kind, self.force) = (k, force)
        guard isOn else { return engine.rest() }
        engine.learn(Dictionary(uniqueKeysWithValues: Sense.allCases.map { ($0, beats($0)) }))
    }

    /// The keyboard is seen: the first key must not be the one that waits for the engine.
    func wake() { if isOn { engine.wake() } }
    func rest() { engine.rest() }

    /// How it is played on this phone, for the report.
    var state: String { !isOn ? "" : engine.isReady ? "دقيق" : engine.trouble.map { "عادي (\($0))" } ?? "عادي" }

    private static func suits(_ sound: String) -> String {
        switch sound {
        case "typer", "office": "typer"
        case "blue", "brown": "switch"
        case "red", "soft": "rubber"
        case "cream", "velvet": "feather"
        case "black", "thock": "wood"
        case "crystal", "click": "glass"
        default: "tap"
        }
    }

    func hit(_ s: Sense) {
        guard isOn else { return }
        if s == .pass || s == .step {
            guard CACurrentMediaTime() - stepped > 0.03 else { return }
            stepped = CACurrentMediaTime()
        }
        #if DEBUG
        NSLog("lawha click: felt %@ %@", kind, String(describing: s))
        #endif
        if engine.play(s) { return }
        plain.play(s, beats(s))
    }

    // MARK: What they are made of

    private func beats(_ s: Sense) -> [Beat] {
        let much: Float = [0.62, 1, 1.45][min(max(0, force), 2)]
        return Self.made(kind, s).map { Beat(min(1, $0.force * much), $0.sharp, at: $0.at, long: $0.long) }
    }

    /// One letter in each of them. The other keys are the same material, only heavier or lighter.
    private static let letters: [String: [Beat]] = [
        "tap": [Beat(0.55, 0.5)],
        "feather": [Beat(0.34, 0.62)],
        "glass": [Beat(0.6, 1)],
        "pebble": [Beat(0.72, 0.68)],
        "wood": [Beat(0.8, 0.22)],
        "rubber": [Beat(0.62, 0)],
        // First the click, then the ground: twelve thousandths of a second apart they are one touch.
        "switch": [Beat(0.36, 0.95), Beat(0.72, 0.36, at: 0.012)],
        "typer": [Beat(0.88, 0.78), Beat(0.26, 0.5, at: 0.008, long: 0.022)],
        "metal": [Beat(0.72, 1), Beat(0.2, 0.9, at: 0.006, long: 0.05)],
        "bubble": [Beat(0.28, 0.1, long: 0.02), Beat(0.62, 0.55, at: 0.022)],
    ]

    private static func made(_ kind: String, _ s: Sense) -> [Beat] {
        let one = letters[kind] ?? letters["tap"]!
        func like(_ force: Float, _ sharp: Float = 0) -> [Beat] { one.map { Beat($0.force * force, min(1, max(0, $0.sharp + sharp)), at: $0.at, long: $0.long) } }
        switch s {
        case .letter: return one
        case .space: return like(1.12, -0.14)
        case .delete: return like(0.92, 0.1)
        // The carriage comes back.
        case .enter: return like(1.25, -0.05) + (kind == "typer" ? [Beat(0.7, 0.3, at: 0.075)] : [])
        case .turn: return like(0.75)
        case .up: return kind == "typer" ? [Beat(0.22, 0.8)] : kind == "switch" ? [Beat(0.2, 0.9)] : []
        case .again: return like(0.6)
        case .word: return like(0.95)
        case .held: return like(0.8) + [Beat(0.9, 0.3, at: 0.08)]
        // Something gives way, and there they are.
        case .opens: return [Beat(0.24, 0.25, long: 0.06), Beat(0.66, 0.7, at: 0.064)]
        case .pass: return [Beat(0.36, 0.75)]
        case .pick: return [Beat(0.72, 0.7)]
        // The letters fall, and their grains patter on, ever fewer.
        case .grab: return [Beat(0.75, 0.2)] + (0..<9).map { (i: Int) -> Beat in
            let t = Double(i) / 9
            return Beat(0.42 * Float(1 - t * 0.85), 0.35 + 0.5 * Float((i * 7) % 5) / 5, at: 0.05 + 0.3 * (t * 0.6 + t * t * 0.4))
        }
        case .back: return (0..<5).map { (i: Int) -> Beat in Beat(0.14 + 0.06 * Float(i), 0.6, at: 0.028 * Double(i)) } + [Beat(0.5, 0.35, at: 0.16)]
        case .step: return [Beat(0.3, 0.7)]
        case .jump: return [Beat(0.55, 0.6)]
        case .on: return [Beat(0.38, 0.3), Beat(0.74, 0.7, at: 0.09)]
        case .off: return [Beat(0.62, 0.6), Beat(0.34, 0.2, at: 0.09)]
        case .done: return [Beat(0.5, 0.5), Beat(0.82, 0.7, at: 0.11)]
        case .wrong: return [Beat(0.7, 0.3), Beat(0.7, 0.3, at: 0.08), Beat(0.9, 0.15, at: 0.18)]
        }
    }

    // MARK: The engine

    /// Core Haptics, haptics only: with sound it would want the audio session, which a keyboard does not get.
    /// Starting it can take long, so it has a line of its own and nobody waits for it.
    private final class Engine: @unchecked Sendable {
        private let line = DispatchQueue(label: "lawha.feel", qos: .userInteractive), lock = NSLock()
        private var engine: CHHapticEngine?
        private var parts: [Sense: [Beat]] = [:], players: [Sense: CHHapticPatternPlayer] = [:]
        private var wanted = false, tries = 0
        // Read from the main thread.
        private var ready = false, said: String?

        var isReady: Bool { lock.withLock { ready } }
        var trouble: String? { lock.withLock { said } }

        private func set(_ r: Bool, _ why: String? = nil) {
            lock.withLock { (ready, said) = (r, why ?? (r ? nil : said)) }
            #if DEBUG
            NSLog("lawha click: engine %@ %@", r ? "runs" : "rests", why ?? "")
            #endif
        }

        func learn(_ p: [Sense: [Beat]]) {
            line.async {
                (self.parts, self.wanted) = (p, true)
                self.players = [:]
                if self.engine == nil { self.start() } else { self.prepare() }
            }
        }

        func wake() {
            line.async {
                self.wanted = true
                if !self.isReady { self.start() }
            }
        }

        func rest() {
            line.async {
                self.wanted = false
                self.set(false)
                self.players = [:]
                self.engine?.stop()
                self.engine = nil
            }
        }

        private func start() {
            // Where it is refused it stays refused; three times is enough to know.
            guard wanted, tries < 3 else { return }
            if engine != nil { return prepare() }
            guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
                tries = 3
                return set(false, "لا محرّك")
            }
            do {
                let e = try CHHapticEngine()
                e.playsHapticsOnly = true
                e.isAutoShutdownEnabled = false
                e.stoppedHandler = { [weak self] why in self?.line.async { self?.lost("توقف \(why.rawValue)") } }
                e.resetHandler = { [weak self] in self?.line.async { self?.lost("أعيد") } }
                try e.start()
                engine = e
                prepare()
            } catch {
                tries += 1
                engine = nil
                set(false, "\((error as NSError).code)")
            }
        }

        private func lost(_ why: String) {
            guard engine != nil else { return }
            engine = nil
            players = [:]
            set(false, why)
        }

        private func prepare() {
            guard let engine else { return }
            do {
                for (s, beats) in parts where !beats.isEmpty { players[s] = try engine.makePlayer(with: Self.pattern(beats)) }
                set(true)
            } catch {
                tries += 1
                self.engine = nil
                set(false, "\((error as NSError).code)")
            }
        }

        private static func pattern(_ beats: [Beat]) throws -> CHHapticPattern {
            try CHHapticPattern(events: beats.map { b in
                let p = [CHHapticEventParameter(parameterID: .hapticIntensity, value: b.force), CHHapticEventParameter(parameterID: .hapticSharpness, value: b.sharp)]
                return b.long > 0 ? CHHapticEvent(eventType: .hapticContinuous, parameters: p, relativeTime: b.at, duration: b.long) : CHHapticEvent(eventType: .hapticTransient, parameters: p, relativeTime: b.at)
            }, parameters: [])
        }

        /// Whether it is taken care of.
        func play(_ s: Sense) -> Bool {
            guard isReady else {
                // It may have been stopped by a call or the microphone; the next key finds it running again.
                wake()
                return false
            }
            line.async {
                guard let p = self.players[s] else { return }
                do { try p.start(atTime: CHHapticTimeImmediate) } catch {
                    self.tries += 1
                    self.lost("\((error as NSError).code)")
                }
            }
            return true
        }
    }

    /// Without the engine: the phone's ready-made taps. They cannot follow each other closely, so of a touch only its strongest beat is played.
    @MainActor
    private final class Plain {
        private var motors: [Int: UIImpactFeedbackGenerator] = [:]
        private lazy var ticker = UISelectionFeedbackGenerator()
        private lazy var news = UINotificationFeedbackGenerator()

        private func tap(_ b: Beat) {
            let style: UIImpactFeedbackGenerator.FeedbackStyle = b.sharp > 0.66 ? .rigid : b.sharp > 0.4 ? .light : b.sharp > 0.12 ? .heavy : .soft
            let m = motors[style.rawValue] ?? UIImpactFeedbackGenerator(style: style)
            motors[style.rawValue] = m
            m.impactOccurred(intensity: CGFloat(min(1, b.force * 1.15)))
            m.prepare()
        }

        func play(_ s: Sense, _ beats: [Beat]) {
            switch s {
            case .pass, .step:
                ticker.selectionChanged()
                return ticker.prepare()
            case .done: return news.notificationOccurred(.success)
            case .wrong: return news.notificationOccurred(.error)
            default: break
            }
            if let b = beats.filter({ $0.at < 0.05 }).max(by: { $0.force < $1.force }) { tap(b) }
            guard s != .grab, s != .back, let next = beats.first(where: { $0.at >= 0.06 }) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + next.at) { [weak self] in MainActor.assumeIsolated { self?.tap(next) } }
        }
    }
}
