import Foundation

/// Decides which letter a touch was meant for.
///
/// The keys look the same all the time, but the area that answers for each one grows and shrinks with two things:
/// where this person's finger usually lands for it, and how likely the letter is after what has been typed.
/// A touch in the middle of a key is always that key: a keyboard that argues with a clear touch cannot be trusted.
struct Aim: Codable, Equatable {
    /// Where the finger lands on average, from the middle of the key, in key widths.
    struct Habit: Codable, Equatable {
        var n: Float = 0
        var x: Float = 0
        var y: Float = 0

        mutating func add(_ dx: Float, _ dy: Float, _ weight: Float) {
            // Old touches fade, so the keyboard follows a new grip within a day or two.
            n = min(n + weight, 150)
            x += (dx - x) * min(1, weight / n)
            y += (dy - y) * min(1, weight / n)
        }
    }

    private(set) var letters: [String: Habit] = [:]
    /// Over all letters, for those not used often enough to have a habit of their own.
    private(set) var hand = Habit()

    private static let furthest: Float = 0.32
    /// The spread of touches around their middle, in key widths.
    private static let wide: Float = 0.29, high: Float = 0.33
    /// How much the word counts against the place.
    private static let trust: Float = 0.8

    mutating func learn(_ letter: String, _ dx: Float, _ dy: Float, weight: Float = 1) {
        // Further out it was a slide or a slip, not a habit.
        guard abs(dx) < 1, abs(dy) < 1 else { return }
        letters[letter, default: Habit()].add(dx, dy, weight)
        hand.add(dx, dy, weight)
    }

    func usual(_ letter: String) -> (x: Float, y: Float) {
        let own = letters[letter] ?? Habit(), some: Float = 10
        // The hand as a whole is believed only after some touches too.
        let h = hand.n / (hand.n + 30)
        func mix(_ mine: Float, _ all: Float) -> Float {
            max(-Self.furthest, min(Self.furthest, (own.n * mine + some * all * h) / (own.n + some)))
        }
        return (mix(own.x, hand.x), mix(own.y, hand.y))
    }

    struct Key {
        let letter: String
        /// The middle, in key widths.
        let x: Float, y: Float
        /// Half its size, in key widths.
        let w: Float, h: Float
        /// How likely it is here, 0…1.
        var chance: Float
    }

    /// The index of the key that was meant, or nil when none is near.
    func choose(_ x: Float, _ y: Float, _ keys: [Key]) -> Int? {
        var best: Int?, high = -Float.infinity
        for (i, k) in keys.enumerated() {
            let u = usual(k.letter)
            let dx = x - k.x, dy = y - k.y
            guard abs(dx) < 1.3, abs(dy) < 1.5 else { continue }
            // A clear touch: the middle half of the key as it is drawn.
            if abs(dx) < k.w * 0.5, abs(dy) < k.h * 0.6 { return i }
            let ax = (dx - u.x) / Self.wide, ay = (dy - u.y) / Self.high
            let score = -0.5 * (ax * ax + ay * ay) + Self.trust * log(max(k.chance, 0.002))
            if score > high { (best, high) = (i, score) }
        }
        return best
    }
}
