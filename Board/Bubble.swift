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

/// What rises from a pressed key: the key itself, enlarged, or after a long press the letters hidden under it. It springs out of its key and goes back into it.
final class Bubble: UIView {
    /// Without a look of pictures: one shape, as Apple draws it.
    private var path = UIBezierPath()
    private var single: (text: String, baseline: CGFloat, size: CGFloat)?
    /// With one: keys of that look.
    private var slabs: [Slab] = []
    private let dim = CAShapeLayer()
    private var list: [String] = []
    private var cells: [CGRect] = []
    private var selected = 0
    private let script: Script
    private var isLeaving = false

    /// What draws needs memory for all of its size. The keys of a look are layers and cover the whole board, so only the plain shape is drawn, in here.
    private final class Paper: UIView {
        weak var of: Bubble?
        override func draw(_ rect: CGRect) { if let c = UIGraphicsGetCurrentContext() { of?.paint(c) } }
    }
    private var paper: Paper?

    /// The letter that will be typed when the finger lifts.
    var chosen: String? { list.isEmpty ? nil : list[selected] }

    private init(script: Script) {
        self.script = script
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    /// No bigger than its outline: a keyboard gets little memory, and this appears at every touch.
    /// The bounds keep the keyboard's own coordinates.
    private func place(in host: UIView, from k: CGRect) {
        let box = path.bounds.insetBy(dx: -1, dy: -1).integral
        // It grows out of its key.
        layer.anchorPoint = CGPoint(x: (k.midX - box.minX) / box.width, y: (min(k.midY, box.maxY) - box.minY) / box.height)
        frame = box
        bounds.origin = box.origin
        let p = Paper(frame: box)
        p.bounds.origin = box.origin
        (p.isOpaque, p.isUserInteractionEnabled, p.of) = (false, false, self)
        paper = p
        addSubview(p)
        host.addSubview(self)
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        layer.spring("transform.scale", from: 0.55, to: 1, 0.24, 0.62)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// The enlarged letter.
    static func over(_ cell: KeyCell, in keys: UIView, text: String, script: Script) -> Bubble? {
        guard let host = keys.superview else { return nil }
        let b = Bubble(script: script)
        let k = keys.convert(cell.frame, to: host)
        if let skin = Palette.skin {
            // A keyboard cannot draw above itself: over the top row it comes to lie on its own key.
            let h: CGFloat = 60, w = k.width * h / 45, x = max(w / 2 + 2, min(host.bounds.width - w / 2 - 2, k.midX))
            let box = CGRect(x: x - w / 2, y: max(4, k.minY - 38 - h / 2), width: w, height: h)
            b.frame = host.bounds
            let one = Slab(Layout.shown(text), at: box, from: k, of: host.bounds, skin, script)
            b.slabs = [one]
            b.layer.addSublayer(one)
            host.addSubview(b)
            one.come(after: 0)
            return b
        }
        let m = Metrics.margin
        // 69 points on Apple's; the top row has less room because a keyboard cannot draw above itself.
        let rise = min(69, k.minY - 0.5)
        let left = max(m, k.minX - 14), right = min(host.bounds.width - m, k.maxX + 14)
        b.path = joined(key: k, head: CGRect(x: left, y: k.minY - rise, width: right - left, height: rise))
        let grow = rise / 69
        b.single = (Layout.shown(text), k.minY - 22 * grow, (script == .english && Metrics.isLatin(text) ? Metrics.text(text, script).size : Metrics.letter) * (1 + 0.69 * grow))
        b.place(in: host, from: k)
        return b
    }

    /// A row of choices.
    static func over(_ cell: KeyCell, in keys: UIView, more: Layout.More, script: Script) -> Bubble? {
        guard let host = keys.superview else { return nil }
        let b = Bubble(script: script)
        let k = keys.convert(cell.frame, to: host), n = CGFloat(more.list.count)
        (b.list, b.selected) = (more.list, more.start)
        if let skin = Palette.skin {
            let step = min(46, (host.bounds.width - 2 * m0) / n), high: CGFloat = 52, mid = max(high / 2 + 11, k.minY - 36)
            // The starting choice stands over the key, pushed in where the screen ends.
            let x = max(m0, min(k.midX - (CGFloat(more.start) + 0.5) * step, host.bounds.width - m0 - n * step))
            b.cells = (0..<more.list.count).map { CGRect(x: x + CGFloat($0) * step, y: mid - high / 2, width: step, height: high) }
            b.frame = host.bounds
            host.addSubview(b)
            b.dim.path = Ground.outline(host.bounds, skin.corners).cgPath
            b.dim.fillColor = UIColor(white: 0, alpha: 0.42).cgColor
            b.layer.addSublayer(b.dim)
            b.dim.fade(from: 0, to: 1, 0.12)
            b.slabs = zip(more.list, b.cells).map { Slab(Layout.shown($0), at: $1.insetBy(dx: 3, dy: 0), from: k, of: host.bounds, skin, script) }
            for (i, s) in b.slabs.enumerated() {
                b.layer.addSublayer(s)
                // One after the other, the nearest first.
                s.come(after: 0.035 * Double(abs(i - more.start)))
            }
            b.slabs[more.start].isChosen = true
            return b
        }
        let height = min(68, k.minY - 5 - 0.5)
        let pad = 10 * height / 68, side: CGFloat = 10
        // A dozen accents only just find room beside each other.
        let cellWidth = min(37.5, (host.bounds.width - 2 * m0 - 2 * side) / n)
        let width = n * cellWidth + 2 * side
        let wanted = k.midX - side - (CGFloat(more.start) + 0.5) * cellWidth
        let x = max(m0, min(wanted, host.bounds.width - m0 - width))
        let box = CGRect(x: x, y: k.minY - 5 - height, width: width, height: height)
        b.path = UIBezierPath(roundedRect: box, cornerRadius: 10)
        b.cells = (0..<more.list.count).map {
            CGRect(x: box.minX + side + CGFloat($0) * cellWidth, y: box.minY + pad, width: cellWidth, height: height - 2 * pad)
        }
        b.place(in: host, from: k)
        return b
    }

    private static let m0: CGFloat = 4.67

    /// Whether it is another one than before.
    func select(at p: CGPoint) -> Bool {
        guard let first = cells.first else { return false }
        let i = max(0, min(cells.count - 1, Int(((p.x - first.minX) / first.width).rounded(.down))))
        guard i != selected else { return false }
        if slabs.indices.contains(i) {
            slabs[selected].isChosen = false
            slabs[i].isChosen = true
        } else {
            paper?.setNeedsDisplay()
        }
        selected = i
        return true
    }

    /// Back into the key; the one that was taken goes up instead.
    func leave() {
        guard !isLeaving else { return }
        isLeaving = true
        guard window != nil, !UIAccessibility.isReduceMotionEnabled else { return removeFromSuperview() }
        let long = list.isEmpty ? 0.13 : 0.2
        if slabs.isEmpty {
            layer.fade(from: 1, to: 0, 0.09)
        } else {
            for (i, s) in slabs.enumerated() { s.go(taken: !list.isEmpty && i == selected) }
            dim.fade(from: 1, to: 0, 0.16)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (slabs.isEmpty ? 0.09 : long)) { [weak self] in MainActor.assumeIsolated { self?.removeFromSuperview() } }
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

    private func paint(_ ctx: CGContext) {
        Palette.bubble.setFill()
        path.fill()
        Palette.bubbleEdge.setStroke()
        path.lineWidth = 1 / 3
        path.stroke()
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
}

/// A key of the look in the air.
private final class Slab: CALayer {
    private let text: String, skin: Skin, script: Script, size: CGSize
    /// The way from the key it comes from: the outer layer flies, the inner one is lifted when it is the chosen one.
    private let home: CATransform3D
    private let body = CALayer(), shade = CALayer(), back = CALayer(), picture = CALayer(), ink = CALayer()
    private var came: CFTimeInterval = 0

    init(_ text: String, at box: CGRect, from k: CGRect, of board: CGRect, _ skin: Skin, _ script: Script) {
        (self.text, self.skin, self.script, size) = (text, skin, script, box.size)
        home = CATransform3DScale(CATransform3DMakeTranslation(k.midX - box.midX, k.midY - box.midY, 0), k.width / box.width, k.height / box.height, 1)
        super.init()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        frame = box
        body.frame = bounds
        let round = skin.hasRim ? box.height / 2 : 9 * box.height / 45
        shade.frame = bounds
        shade.shadowPath = UIBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 4), cornerRadius: round).cgPath
        shade.shadowColor = UIColor.black.cgColor
        shade.shadowOpacity = 0.5
        shade.shadowRadius = 9
        shade.shadowOffset = CGSize(width: 0, height: 7)
        body.addSublayer(shade)
        if !skin.isSolid {
            // Nothing or glass on this look's keys: it takes the piece of ground along that it lies on.
            back.frame = bounds
            back.backgroundColor = skin.sheet.cgColor
            back.contents = skin.ground
            back.contentsRect = CGRect(x: k.minX / board.width, y: k.minY / board.height, width: k.width / board.width, height: k.height / board.height)
            back.cornerRadius = round
            back.masksToBounds = true
            back.borderWidth = 1
            back.borderColor = skin.text.withAlphaComponent(0.55).cgColor
            body.addSublayer(back)
        }
        body.addSublayer(picture)
        ink.frame = bounds.insetBy(dx: -8, dy: -8)
        body.addSublayer(ink)
        addSublayer(body)
        dress(.let)
        CATransaction.commit()
    }

    override init(layer: Any) {
        let s = layer as! Slab
        (text, skin, script, size, home) = (s.text, s.skin, s.script, s.size, s.home)
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func dress(_ kind: Skin.Kind) {
        skin.lay(kind, false, picture, over: bounds)
        let f = UIGraphicsImageRendererFormat.preferred()
        f.opaque = false
        ink.contentsScale = f.scale
        ink.contents = UIGraphicsImageRenderer(size: ink.bounds.size, format: f).image { c in
            let ctx = c.cgContext, k = size.height / 45, m = CGPoint(x: ink.bounds.width / 2, y: ink.bounds.height / 2 + skin.drop(kind, false) * k), colour = skin.ink(kind, false)
            if !Glyph.isMark(text), text != "\u{0640}", text.allSatisfy({ $0.isLetter || $0.isNumber }) {
                skin.write(text, skin.size(.let, letter: true) * k, at: m, room: min(skin.fit * k, size.width - 6), ink: colour, kind: kind, down: false, in: ctx)
            } else {
                // Signs and marks keep Apple's own, each with the place measured for it.
                let t = Glyph.isMark(text) ? (size: CGFloat(23), baseline: CGFloat(29)) : Metrics.text(text, script), q = 0.92 * k
                Glyph.draw(text, size: t.size * q, script: script, center: m.x, baseline: m.y + (t.baseline - 22.5) * q, color: colour, in: ctx)
            }
        }.cgImage
    }

    var isChosen = false {
        didSet {
            guard isChosen != oldValue else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            zPosition = isChosen ? 1 : 0
            dress(isChosen ? .ent : .let)
            CATransaction.commit()
            let up = CATransform3DScale(CATransform3DMakeTranslation(0, -7, 0), 1.16, 1.16, 1), now = body.presentation()?.transform ?? body.transform
            body.spring("transform", from: now, to: isChosen ? up : CATransform3DIdentity, 0.22, 0.55)
        }
    }

    func come(after wait: Double) {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        came = CACurrentMediaTime() + wait
        spring("transform", from: home, to: CATransform3DIdentity, 0.25, 0.56, after: wait)
        fade(from: 0, to: 1, 0.05, after: wait)
    }

    func go(taken: Bool) {
        // One that has not left yet stays where it is.
        let now = CACurrentMediaTime() < came ? home : presentation()?.transform ?? transform
        let to = taken ? CATransform3DScale(CATransform3DMakeTranslation(0, -10, 0), 1.1, 1.1, 1) : home, long = taken ? 0.2 : 0.13
        let a = CABasicAnimation(keyPath: "transform")
        (a.fromValue, a.toValue, a.duration) = (now, to, long)
        a.timingFunction = CAMediaTimingFunction(name: taken ? .easeOut : .easeInEaseOut)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        transform = to
        CATransaction.commit()
        add(a, forKey: "transform")
        fade(from: presentation()?.opacity ?? 1, to: 0, long * 0.55, after: long * 0.45)
    }
}

private extension CALayer {
    /// `response`: how long one swing would take, `damping`: 1 comes to rest without going past.
    func spring(_ key: String, from: Any, to: Any, _ response: CGFloat, _ damping: CGFloat, after wait: Double = 0) {
        let a = CASpringAnimation(keyPath: key), w = 2 * CGFloat.pi / response
        (a.mass, a.stiffness, a.damping) = (1, w * w, 2 * damping * w)
        (a.fromValue, a.toValue, a.duration, a.fillMode) = (from, to, a.settlingDuration, .backwards)
        if wait > 0 { a.beginTime = convertTime(CACurrentMediaTime(), from: nil) + wait }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        setValue(to, forKeyPath: key)
        CATransaction.commit()
        add(a, forKey: key)
    }

    func fade(from: Float, to: Float, _ long: Double, after wait: Double = 0) {
        let a = CABasicAnimation(keyPath: "opacity")
        (a.fromValue, a.toValue, a.duration, a.fillMode) = (from, to, long, .backwards)
        if wait > 0 { a.beginTime = convertTime(CACurrentMediaTime(), from: nil) + wait }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        opacity = to
        CATransaction.commit()
        add(a, forKey: "opacity")
    }
}
