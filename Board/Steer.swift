import CoreText
import UIKit

/// The cursor under a finger that holds the space bar. The line it stands in lies on the keys (see `Sheet`), and the finger goes through it
/// letter by letter the way it is seen there, so that Arabic, Latin letters and digits in one sentence all go where the finger goes.
@MainActor
final class Steer {
    /// How far the finger goes for one letter, and for one row.
    private static let letter: CGFloat = 10, row: CGFloat = 26

    private weak var host: UIInputViewController?
    private let sizes: [Int]
    /// The cursor has gone on from the stop given, or lies in another text now.
    private let changed: (_ from: Int?) -> Void

    private(set) var sheet = Sheet("", rightToLeft: false, on: [])
    /// The stop the cursor is at.
    private(set) var k = 0
    private var text = "", rightToLeft = false
    var isEmpty: Bool { text.isEmpty }
    /// Whether the text goes on over the ends of this line.
    private var more = (before: false, after: false)
    /// Where in the text the cursor is, in UTF-16.
    private var at = 0
    /// Where the finger is on its way along the stops, and towards the next row.
    private var way: CGFloat = 0, rise: CGFloat = 0
    private var last: TimeInterval = 0, speed: CGFloat = 0
    private var past: [(t: TimeInterval, k: Int)] = []
    private(set) var moved = false
    /// Over the end of the line: the app has to tell first what stands there.
    private var waits = false
    private var steps = 0

    init(_ host: UIInputViewController, on sizes: [Int], _ changed: @escaping (_ from: Int?) -> Void) {
        (self.host, self.sizes, self.changed) = (host, sizes, changed)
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
        rightToLeft = text.unicodeScalars.first { $0.properties.isAlphabetic }.map(Sheet.isArabic) ?? false
        sheet = Sheet(text, rightToLeft: rightToLeft, on: sizes)
        // Of two places the one beside the letter that has just been written.
        let near = sheet.tiles.first { $0.end == at }, all = sheet.stops.indices.filter { sheet.stops[$0].at == at }
        let beside = all.first { i in
            guard let near else { return true }
            return near.row == sheet.stops[i].row && (near.column...near.column + 1).contains(sheet.stops[i].edge)
        }
        k = beside ?? all.first ?? 0
        (way, rise) = (CGFloat(k) * Self.letter, 0)
        past = []
    }

    // MARK: The finger

    func drag(_ dx: CGFloat, _ dy: CGFloat, _ t: TimeInterval) {
        if !moved {
            // Only now: the space that began this has been taken back, and the app has said so.
            look()
            moved = true
        }
        let dt = CGFloat(max(0.004, min(0.1, t - last)))
        last = t
        speed = (speed + abs(dx) / dt) / 2
        guard !waits else { return }
        // A finger on its way along the row is never quite level.
        rise = abs(dx) > abs(dy) * 1.5 ? rise * 0.85 : rise + dy
        if abs(rise) > Self.row {
            let down = rise > 0
            rise = 0
            return climb(down, t)
        }
        // Slowly it goes letter by letter, quickly it flies.
        way += dx * (speed < 80 ? 0.85 : min(2.4, 0.85 + (speed - 80) / 420))
        let end = CGFloat(sheet.stops.count - 1) * Self.letter
        if way < -22 || way > end + 22 {
            let over = way > end
            way = over ? end : 0
            go(to: over ? sheet.stops.count - 1 : 0, t)
            return cross(forward: over != rightToLeft)
        }
        let next = max(0, min(sheet.stops.count - 1, Int((way / Self.letter).rounded())))
        // Between two letters it does not tremble.
        guard next != k, abs(CGFloat(next) * Self.letter - way) + 1.4 < abs(CGFloat(k) * Self.letter - way) else { return }
        go(to: next, t)
    }

    /// To the row above or below, to the place nearest over or under this one.
    private func climb(_ down: Bool, _ t: TimeInterval) {
        guard sheet.stops.indices.contains(k) else { return }
        let from = sheet.stops[k], row = from.row + (down ? 1 : -1)
        // Rows of different length are level where the text begins.
        func column(_ s: Sheet.Stop) -> Int { rightToLeft ? (sizes.indices.contains(sheet.keys(s.row)) ? sizes[sheet.keys(s.row)] : 0) - s.edge : s.edge }
        guard let next = sheet.stops.indices.filter({ sheet.stops[$0].row == row }).min(by: { abs(column(sheet.stops[$0]) - column(from)) < abs(column(sheet.stops[$1]) - column(from)) }) else {
            return cross(forward: down)
        }
        go(to: next, t)
        way = CGFloat(k) * Self.letter
    }

    /// Straight to a place another finger has touched.
    func jump(to next: Int) {
        guard !waits, sheet.stops.indices.contains(next) else { return }
        moved = true
        go(to: next, CACurrentMediaTime())
        (way, rise, past) = (CGFloat(k) * Self.letter, 0, [])
    }

    private func go(to next: Int, _ t: TimeInterval) {
        guard next != k, sheet.stops.indices.contains(next) else { return }
        let from = k
        shift(to: sheet.stops[next].at)
        k = next
        steps += 1
        past = past.filter { t - $0.t < 0.3 } + [(t, k)]
        #if DEBUG
        NSLog("lawha cursor: stop %d of %d, row %d, letter %d of %d, way %.1f, speed %.0f", k, sheet.stops.count, sheet.stops[k].row, at, text.utf16.count, way, speed)
        #endif
        changed(from)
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
        changed(nil)
    }

    // MARK: The end

    func end() {
        guard moved, !waits else { return }
        // A finger that lifts rolls a little: what moved in the last moment was not meant.
        let t = CACurrentMediaTime()
        if speed < 160, let late = past.firstIndex(where: { t - $0.t < 0.07 }), late > 0, abs(past[late - 1].k - k) <= 2, sheet.stops.indices.contains(past[late - 1].k) {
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
