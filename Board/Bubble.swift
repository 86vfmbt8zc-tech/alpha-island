import CoreText
import UIKit

/// Text placed by its baseline, so every key lines up the way Apple's do whatever the font's line height.
enum Glyph {
    /// The system font as Arabic uses it: its brackets, slashes and dots differ from the Latin ones, and Apple's keys show these.
    private static func font(_ size: CGFloat, latin: Bool) -> CTFont {
        let plain = UIFont.systemFont(ofSize: size) as CTFont
        return latin ? plain : CTFontCreateUIFontForLanguage(.system, size, "ar" as CFString) ?? plain
    }

    static func draw(_ s: String, size: CGFloat, script: Script = .arabic, font given: UIFont? = nil, center x: CGFloat, baseline y: CGFloat, color: UIColor, in ctx: CGContext) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [
            .font: given.map { $0 as CTFont } ?? font(size, latin: script == .english && Metrics.isLatin(s)),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color.cgColor,
        ]))
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        ctx.saveGState()
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: x - width / 2, y: y)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
        // The font's dotted circle is fainter than the one on Apple's keys, so its dots are gone over.
        guard isMark(s) else { return }
        let k = size / 26.7, middle = CGPoint(x: x, y: y - 6.1 * k)
        ctx.setFillColor(color.cgColor)
        for i in 0..<16 {
            let a = CGFloat(i) * .pi / 8
            ctx.fillEllipse(in: CGRect(x: middle.x + 5.12 * k * cos(a) - 0.62 * k, y: middle.y + 5.12 * k * sin(a) - 0.62 * k, width: 1.24 * k, height: 1.24 * k))
        }
    }

    /// An Arabic letter in the shape it has inside a word, from the baseline upwards: it is set between two others, and those are left out.
    static func shape(_ s: String, _ joined: (before: Bool, after: Bool), _ font: UIFont) -> CGPath {
        let first = joined.before ? 1 : 0, own = first..<first + s.utf16.count, all = CGMutablePath()
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: (joined.before ? "ب" : "") + s + (joined.after ? "ب" : ""), attributes: [.font: font]))
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let n = CTRunGetGlyphCount(run)
            guard n > 0, let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: n), places = [CGPoint](repeating: .zero, count: n), from = [CFIndex](repeating: 0, count: n)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &places)
            CTRunGetStringIndices(run, CFRange(), &from)
            for i in 0..<n where own.contains(from[i]) {
                if let p = CTFontCreatePathForGlyph(font as! CTFont, glyphs[i], nil) { all.addPath(p, transform: CGAffineTransform(translationX: places[i].x, y: places[i].y)) }
            }
        }
        return all
    }

    static let circle = "\u{25CC}"

    /// Asked of the first scalar: a circle and its mark count as one character.
    static func isMark(_ s: String) -> Bool { s.unicodeScalars.first == circle.unicodeScalars.first }
}

/// What rises from a pressed key: the letter enlarged, or after a long press the letters hidden under it.
final class Bubble: UIView {
    private var path = UIBezierPath()
    private var single: (text: String, baseline: CGFloat, size: CGFloat)?
    private var slip: (text: String, skin: Skin)?
    /// The look the choices are drawn in, when it has pictures.
    private var row: Skin?
    private var list: [String] = []
    private var cells: [CGRect] = []
    private var selected = 0
    private let script: Script

    /// The letter that will be typed when the finger lifts.
    var chosen: String? { list.isEmpty ? nil : list[selected] }

    private init(script: Script) {
        self.script = script
        super.init(frame: .zero)
        isOpaque = false
        isUserInteractionEnabled = false
        contentMode = .redraw
    }

    /// No bigger than its outline: a keyboard gets little memory, and this appears at every touch.
    /// The bounds keep the keyboard's own coordinates.
    private func place(in host: UIView) {
        let box = path.bounds.insetBy(dx: -1, dy: -1).integral
        frame = box
        bounds.origin = box.origin
        host.addSubview(self)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// The enlarged letter, joined to its key.
    static func over(_ cell: KeyCell, in keys: UIView, text: String, script: Script) -> Bubble? {
        guard let host = keys.superview else { return nil }
        let b = Bubble(script: script)
        let k = keys.convert(cell.frame, to: host)
        let m = Metrics.margin
        // 69 points on Apple's; the top row has less room because a keyboard cannot draw above itself.
        let rise = min(69, k.minY - 0.5)
        let left = max(m, k.minX - 14), right = min(host.bounds.width - m, k.maxX + 14)
        if let skin = Palette.skin {
            // Keys with a body of their own have no neck to a letter above them: it floats over the key, on a slip of the look's paper.
            let head = CGRect(x: max(m, k.minX - 9), y: k.minY - rise, width: min(host.bounds.width - m, k.maxX + 9) - max(m, k.minX - 9), height: rise - 5)
            b.path = UIBezierPath(roundedRect: head, cornerRadius: 12)
            b.slip = (Layout.shown(text), skin)
            b.place(in: host)
            return b
        }
        b.path = joined(key: k, head: CGRect(x: left, y: k.minY - rise, width: right - left, height: rise))
        let grow = rise / 69
        b.single = (Layout.shown(text), k.minY - 22 * grow, (script == .english && Metrics.isLatin(text) ? Metrics.text(text, script).size : Metrics.letter) * (1 + 0.69 * grow))
        b.place(in: host)
        return b
    }

    /// A row of choices.
    static func over(_ cell: KeyCell, in keys: UIView, more: Layout.More, script: Script) -> Bubble? {
        guard let host = keys.superview else { return nil }
        let b = Bubble(script: script)
        let k = keys.convert(cell.frame, to: host)
        let height = min(68, k.minY - 5 - 0.5)
        let pad = 10 * height / 68, n = CGFloat(more.list.count), side: CGFloat = 10
        // A dozen accents only just find room beside each other.
        let cellWidth = min(37.5, (host.bounds.width - 2 * m0 - 2 * side) / n)
        let width = n * cellWidth + 2 * side
        // The starting choice sits over the key, pushed in where the screen ends.
        let wanted = k.midX - side - (CGFloat(more.start) + 0.5) * cellWidth
        let x = max(m0, min(wanted, host.bounds.width - m0 - width))
        let box = CGRect(x: x, y: k.minY - 5 - height, width: width, height: height)
        b.path = UIBezierPath(roundedRect: box, cornerRadius: Palette.skin == nil ? 10 : 15)
        b.row = Palette.skin
        b.cells = (0..<more.list.count).map {
            CGRect(x: box.minX + side + CGFloat($0) * cellWidth, y: box.minY + pad, width: cellWidth, height: height - 2 * pad)
        }
        b.list = more.list
        b.selected = more.start
        b.place(in: host)
        return b
    }

    private static let m0: CGFloat = 4.67

    /// Whether it is another one than before.
    func select(at p: CGPoint) -> Bool {
        guard let first = cells.first else { return false }
        let i = max(0, min(cells.count - 1, Int(((p.x - first.minX) / first.width).rounded(.down))))
        guard i != selected else { return false }
        selected = i
        setNeedsDisplay()
        return true
    }

    private static func joined(key k: CGRect, head h: CGRect) -> UIBezierPath {
        let r: CGFloat = 11, c = Metrics.corner
        let shoulder = k.minY - 15, waist = k.minY + 8
        let p = UIBezierPath()
        p.move(to: CGPoint(x: h.minX, y: h.minY + r))
        p.addQuadCurve(to: CGPoint(x: h.minX + r, y: h.minY), controlPoint: CGPoint(x: h.minX, y: h.minY))
        p.addLine(to: CGPoint(x: h.maxX - r, y: h.minY))
        p.addQuadCurve(to: CGPoint(x: h.maxX, y: h.minY + r), controlPoint: CGPoint(x: h.maxX, y: h.minY))
        p.addLine(to: CGPoint(x: h.maxX, y: shoulder))
        p.addCurve(to: CGPoint(x: k.maxX, y: waist), controlPoint1: CGPoint(x: h.maxX, y: shoulder + 12), controlPoint2: CGPoint(x: k.maxX, y: waist - 13))
        p.addLine(to: CGPoint(x: k.maxX, y: k.maxY - c))
        p.addQuadCurve(to: CGPoint(x: k.maxX - c, y: k.maxY), controlPoint: CGPoint(x: k.maxX, y: k.maxY))
        p.addLine(to: CGPoint(x: k.minX + c, y: k.maxY))
        p.addQuadCurve(to: CGPoint(x: k.minX, y: k.maxY - c), controlPoint: CGPoint(x: k.minX, y: k.maxY))
        p.addLine(to: CGPoint(x: k.minX, y: waist))
        p.addCurve(to: CGPoint(x: h.minX, y: shoulder), controlPoint1: CGPoint(x: k.minX, y: waist - 13), controlPoint2: CGPoint(x: h.minX, y: shoulder + 12))
        p.close()
        return p
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        if let row { return draw(row, in: ctx) }
        Palette.bubble.setFill()
        path.fill()
        (Palette.skin == nil ? Palette.bubbleEdge : Palette.ink.withAlphaComponent(0.35)).setStroke()
        path.lineWidth = 1 / 3
        path.stroke()
        if let (s, skin) = slip {
            let r = path.bounds, plain = s.first?.isLetter == true || s.first?.isNumber == true
            if plain {
                skin.write(s, min(38, r.height * 0.66), at: CGPoint(x: r.midX, y: r.midY), room: r.width - 12, ink: Palette.ink, kind: .fun, down: true, in: ctx)
            } else {
                let t = Metrics.text(s, script), k = r.height / 38
                Glyph.draw(s, size: t.size * k, script: script, center: r.midX, baseline: r.midY + (t.baseline - 22.5) * k, color: Palette.ink, in: ctx)
            }
        }
        if let s = single {
            Glyph.draw(s.text, size: s.size, script: script, center: path.bounds.midX, baseline: s.baseline, color: Palette.ink, in: ctx)
        }
        for (i, c) in cells.enumerated() {
            let on = i == selected
            if on {
                Palette.accent.setFill()
                UIBezierPath(roundedRect: c, cornerRadius: 8).fill()
            }
            let shown = Layout.shown(list[i]), mark = Glyph.isMark(shown)
            Glyph.draw(shown, size: mark ? 24.6 : 21.2, script: script, center: c.midX, baseline: c.minY + c.height * (mark ? 0.67 : 0.65), color: on ? Palette.onAccent : Palette.ink, in: ctx)
        }
    }

    /// The choices as keys of the look, on a piece of its own ground. The one under the finger is made like its Enter key.
    private func draw(_ skin: Skin, in ctx: CGContext) {
        skin.sheet.setFill()
        path.fill()
        skin.text.withAlphaComponent(0.55).setStroke()
        path.lineWidth = 1
        path.stroke()
        ctx.saveGState()
        path.addClip()
        for (i, c) in cells.enumerated() {
            let on = i == selected, kind: Skin.Kind = on ? .ent : .let
            let h = min(45, c.height), k = h / 45, r = CGRect(x: c.minX + 2, y: c.midY - h / 2, width: c.width - 4, height: h)
            skin.draw(kind, over: r)
            let s = Layout.shown(list[i]), middle = CGPoint(x: r.midX, y: r.midY + skin.drop(kind, false) * k), ink = skin.ink(kind, false)
            if !Glyph.isMark(s), s != "\u{0640}", s.allSatisfy({ $0.isLetter || $0.isNumber }) {
                skin.write(s, skin.size(.let, letter: true) * k, at: middle, room: min(skin.fit, r.width - 4), ink: ink, kind: kind, down: false, in: ctx)
            } else {
                // Signs and marks keep Apple's own, each with the place measured for it.
                let t = Glyph.isMark(s) ? (size: CGFloat(23), baseline: CGFloat(29)) : Metrics.text(s, script), q = 0.92 * k
                Glyph.draw(s, size: t.size * q, script: script, center: middle.x, baseline: middle.y + (t.baseline - 22.5) * q, color: ink, in: ctx)
            }
        }
        ctx.restoreGState()
    }
}
