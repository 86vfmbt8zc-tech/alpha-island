import CoreText
import UIKit

/// The cursor under a finger that holds the space bar. The way of the finger is measured along the line as it lies on screen, letter by
/// letter in their own widths, so that Arabic, Latin letters and digits in one sentence all go where the finger goes.
@MainActor
final class Steer {
    /// How large the text is laid out; apps mostly write in 17.
    static let size: CGFloat = 30
    private static let toApp: CGFloat = 17 / size

    private weak var host: UIInputViewController?
    /// The place of the cursor, or the text, is another now.
    private let changed: (_ stepped: Bool) -> Void

    private(set) var line: CTLine?
    private var text = "", rightToLeft = false
    /// Whether the text goes on over the ends of this line.
    private var more = (before: false, after: false)
    /// Every place the cursor can take, from left to right, and how far the finger has to go to it. Where the direction of the writing turns
    /// a place of the text has two on screen, and both are here.
    private var stops: [(at: Int, x: CGFloat, way: CGFloat)] = []
    private var k = 0
    /// Where in the text the cursor is, in UTF-16.
    private var at = 0
    /// Where the finger is on its way along the stops.
    private var way: CGFloat = 0
    private var last: TimeInterval = 0, speed: CGFloat = 0
    private var past: [(t: TimeInterval, k: Int)] = []
    private(set) var moved = false
    /// Over the end of the line: the app has to tell first what stands there.
    private var waits = false
    private var steps = 0

    var x: CGFloat { stops.indices.contains(k) ? stops[k].x : 0 }

    init(_ host: UIInputViewController, _ changed: @escaping (_ stepped: Bool) -> Void) {
        (self.host, self.changed) = (host, changed)
        read()
    }

    // MARK: The line

    private var now: (before: String, after: String, more: (Bool, Bool)) {
        let b = host?.textDocumentProxy.documentContextBeforeInput ?? "", a = host?.textDocumentProxy.documentContextAfterInput ?? ""
        let before = b.lastIndex(where: \.isNewline).map { String(b[b.index(after: $0)...]) } ?? b
        let after = String(a.prefix { !$0.isNewline })
        return (before, after, (before.count < b.count, after.count < a.count))
    }

    /// Reads the line the cursor stands in, and lays it out.
    private func read() {
        let n = now
        (text, at) = (n.before + n.after, n.before.utf16.count)
        more = (n.more.0, n.more.1)
        rightToLeft = text.unicodeScalars.first { $0.properties.isAlphabetic }.map { (0x590...0x8FF).contains($0.value) || (0xFB1D...0xFEFC).contains($0.value) } ?? false
        let l = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: Self.size, weight: .medium),
            // The colour is that of the keys at the moment it is drawn.
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
        ]))
        line = l
        var cuts: Set<Int> = [0], end = 0
        for c in text {
            end += c.utf16.count
            cuts.insert(end)
        }
        stops = []
        func put(_ i: Int, _ x: CGFloat) {
            guard cuts.contains(i), stops.last?.at != i else { return }
            // A thin letter gets as much room as a finger needs.
            stops.append((i, x, stops.last.map { $0.way + max(7, (x - $0.x) * Self.toApp) } ?? 0))
        }
        var edge: CGFloat = 0
        for r in CTLineGetGlyphRuns(l) as? [CTRun] ?? [] {
            let range = CTRunGetStringRange(r), back = CTRunGetStatus(r).contains(.rightToLeft), s = range.location, e = s + range.length
            put(back ? e : s, edge)
            if e - s > 1 {
                for i in back ? Array((s + 1..<e).reversed()) : Array(s + 1..<e) where cuts.contains(i) { put(i, CGFloat(CTLineGetOffsetForStringIndex(l, i, nil))) }
            }
            edge += CGFloat(CTRunGetTypographicBounds(r, CFRange(location: 0, length: 0), nil, nil, nil))
            put(back ? s : e, edge)
        }
        if stops.isEmpty { stops = [(0, 0, 0)] }
        let place = CGFloat(CTLineGetOffsetForStringIndex(l, at, nil))
        k = stops.indices.filter { stops[$0].at == at }.min { abs(stops[$0].x - place) < abs(stops[$1].x - place) } ?? 0
        way = stops[k].way
        past = []
    }

    // MARK: The finger

    func drag(_ dx: CGFloat, _ t: TimeInterval) {
        if !moved {
            // Only now: the space that began this has been taken back, and the app has said so.
            read()
            moved = true
        }
        let dt = CGFloat(max(0.004, min(0.1, t - last)))
        last = t
        speed = (speed + abs(dx) / dt) / 2
        guard !waits else { return }
        // Slowly it goes letter by letter, quickly it flies.
        way += dx * (speed < 80 ? 0.85 : min(2.4, 0.85 + (speed - 80) / 420))
        let end = stops[stops.count - 1].way
        if way < -22 || way > end + 22 {
            let over = way > end
            way = over ? end : 0
            go(to: over ? stops.count - 1 : 0, t)
            return cross(forward: over != rightToLeft)
        }
        let next = stops.indices.min { abs(stops[$0].way - way) < abs(stops[$1].way - way) }!
        // Between two letters it does not tremble.
        guard next != k, abs(stops[next].way - way) + 1.4 < abs(stops[k].way - way) else { return }
        go(to: next, t)
    }

    private func go(to next: Int, _ t: TimeInterval) {
        guard next != k else { return }
        shift(to: stops[next].at)
        k = next
        steps += 1
        past = past.filter { t - $0.t < 0.3 } + [(t, k)]
        #if DEBUG
        NSLog("lawha cursor: stop %d of %d, letter %d of %d, way %.1f, speed %.0f", k, stops.count, at, text.utf16.count, way, speed)
        #endif
        changed(true)
    }

    private func shift(to i: Int) {
        guard i != at else { return }
        host?.textDocumentProxy.adjustTextPosition(byCharacterOffset: i - at)
        at = i
    }

    /// On into the line before or after this one.
    private func cross(forward: Bool) {
        // An app may show only a part of a long text, and more of it once the cursor has moved.
        guard forward ? more.after : more.before else { return look() }
        shift(to: forward ? text.utf16.count + 1 : -1)
        waits = true
        let now = steps
        // The first report may still be about the step before. One more look, if the finger has not gone on.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.waits || self.steps == now else { return }
                self.waits = false
                self.look()
            }
        }
    }

    /// The app has told where the cursor is.
    func reported() {
        guard waits else { return }
        waits = false
        look()
    }

    private func look() {
        let old = text, was = at
        let n = now
        guard n.before + n.after != old || n.before.utf16.count != was else { return }
        read()
        changed(true)
    }

    // MARK: The end

    func end() {
        guard moved, !waits else { return }
        // A finger that lifts rolls a little: what moved in the last moment was not meant.
        let t = CACurrentMediaTime()
        if speed < 160, let late = past.firstIndex(where: { t - $0.t < 0.07 }), late > 0, abs(past[late - 1].k - k) <= 2, stops.indices.contains(past[late - 1].k) {
            go(to: past[late - 1].k, t)
        }
        // Some apps count otherwise than others, an emoji as one or as two: look once whether it stands where it was put.
        let (whole, wanted) = (text, at)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [self] in
            MainActor.assumeIsolated {
                let n = now
                guard n.before + n.after == whole, n.before.utf16.count != wanted else { return }
                #if DEBUG
                NSLog("lawha cursor: %d instead of %d", n.before.utf16.count, wanted)
                #endif
                host?.textDocumentProxy.adjustTextPosition(byCharacterOffset: wanted - n.before.utf16.count)
            }
        }
    }
}
