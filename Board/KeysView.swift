import UIKit

/// What a touch on the keys asks the keyboard to do.
enum Act: Equatable {
    case insert(String)
    case space, delete, deleteWord, enter, globe, emoji
    /// Steps on screen, positive to the right.
    case move(Int)
}

/// One key as Apple draws it: a flat rounded rectangle with a letter or a symbol.
final class KeyCell: UIView {
    enum Face {
        case text(String, size: CGFloat, baseline: CGFloat)
        case symbol(UIImage?)
        case smile
        case none
    }

    let cap: Cap
    private let face: Face
    private let hint: String?

    init(_ cap: Cap, _ face: Face, hint: String? = nil) {
        self.cap = cap
        self.face = face
        self.hint = hint
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isOpaque = false
        contentMode = .redraw
        backgroundColor = Palette.key
        layer.cornerRadius = Metrics.corner
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
        accessibilityLabel = cap.spoken
        accessibilityIdentifier = cap.id
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    var isDown = false { didSet { backgroundColor = isDown ? Palette.keyDown : Palette.key } }

    /// While the space bar moves the cursor, Apple empties the keys.
    var isBlank = false {
        didSet {
            backgroundColor = isBlank ? Palette.keyEmpty : Palette.key
            setNeedsDisplay()
        }
    }

    override func draw(_ rect: CGRect) {
        guard !isBlank, let ctx = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width, h = bounds.height, k = h / 45
        switch face {
        case .text(let s, let size, let baseline):
            Glyph.draw(s, size: size, center: w / 2, baseline: baseline * k, color: .label, in: ctx)
        case .symbol(let image):
            guard let i = image?.withTintColor(.label, renderingMode: .alwaysOriginal) else { break }
            i.draw(at: CGPoint(x: (w - i.size.width) / 2, y: (h - i.size.height) / 2))
        case .smile:
            drawSmile(CGPoint(x: w / 2, y: h / 2 - 0.7), dark: traitCollection.userInterfaceStyle == .dark, in: ctx)
        case .none:
            break
        }
        if let hint {
            Glyph.draw(hint, size: 13, center: w - 9, baseline: 38 * k, color: Palette.hint, in: ctx)
        }
    }

    /// The face on the emoji key: an outline in light mode, solid in dark mode.
    private func drawSmile(_ c: CGPoint, dark: Bool, in ctx: CGContext) {
        ctx.saveGState()
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.translateBy(x: c.x, y: c.y)
        UIColor.label.set()
        let ring = UIBezierPath(ovalIn: CGRect(x: -9.5, y: -9.5, width: 19, height: 19))
        if dark {
            ring.fill()
            ctx.setBlendMode(.destinationOut)
        } else {
            let line = UIBezierPath(ovalIn: CGRect(x: -8.7, y: -8.7, width: 17.4, height: 17.4))
            line.lineWidth = 1.6
            line.stroke()
        }
        UIBezierPath(ovalIn: CGRect(x: -3.95, y: -3.5, width: 2.4, height: 2.7)).fill()
        UIBezierPath(ovalIn: CGRect(x: 1.55, y: -3.5, width: 2.4, height: 2.7)).fill()
        let mouth = UIBezierPath()
        mouth.move(to: CGPoint(x: -6.1, y: 0.55))
        mouth.addQuadCurve(to: CGPoint(x: 6.1, y: 0.55), controlPoint: CGPoint(x: 0, y: 2.4))
        mouth.addCurve(to: CGPoint(x: -6.1, y: 0.55), controlPoint1: CGPoint(x: 5.6, y: 8.5), controlPoint2: CGPoint(x: -5.6, y: 8.5))
        mouth.fill()
        let teeth = UIBezierPath()
        teeth.move(to: CGPoint(x: -5, y: 1.75))
        teeth.addQuadCurve(to: CGPoint(x: 5, y: 1.75), controlPoint: CGPoint(x: 0, y: 3.1))
        teeth.addLine(to: CGPoint(x: 4.5, y: 3.1))
        teeth.addQuadCurve(to: CGPoint(x: -4.5, y: 3.1), controlPoint: CGPoint(x: 0, y: 4.1))
        teeth.close()
        ctx.setBlendMode(dark ? .normal : .destinationOut)
        teeth.fill()
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }
}

/// The four rows. Touches are read here rather than by each key, so the gaps between keys are never dead
/// and two thumbs can overlap.
final class KeysView: UIView {
    enum Plane { case letters, digits, symbols }

    var act: ((Act) -> Void)?
    var easternDigits = true { didSet { if easternDigits != oldValue { rebuild() } } }
    /// Only phones with a home button need the globe among the keys; the others have it below.
    var showsGlobe = false { didSet { if showsGlobe != oldValue { rebuild() } } }

    private(set) var plane = Plane.letters
    private var typedInPlane = false
    private var rows: [[KeyCell]] = []
    private var presses: [UITouch: Press] = [:]

    private final class Press {
        enum Mode { case tap, more, cursor, repeating }
        var cell: KeyCell?
        var mode = Mode.tap
        var timer: Timer?
        var bubble: Bubble?
        var origin = CGPoint.zero
        var steps = 0
        init(_ c: KeyCell) { cell = c }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        // A keyboard gets no touches where it draws nothing at all.
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)
        rebuild()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ p: Plane) {
        plane = p
        typedInPlane = false
        rebuild()
    }

    /// Forgets every finger, for when the keyboard leaves the screen.
    func letGo() { for (t, p) in presses { drop(t, p) } }

    // MARK: Building

    private func digit(_ s: String) -> String {
        guard !easternDigits, let i = Layout.eastern.firstIndex(of: s) else { return s }
        return String(i)
    }

    /// Named by side, so the picture is the same whatever the reading direction of the app around it.
    private func symbol(_ name: String, _ size: CGFloat) -> KeyCell.Face {
        .symbol(UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size)))
    }

    private func cell(_ cap: Cap) -> KeyCell {
        let mode = { (s: String, y: CGFloat) in KeyCell.Face.text(s, size: Metrics.mode, baseline: y) }
        switch cap {
        case .letter(let raw):
            let s = digit(raw)
            return KeyCell(.letter(s), .text(Layout.shown(s), size: plane == .letters ? Metrics.letter : Metrics.sign, baseline: Metrics.baseline(s, plane == .letters)))
        case .delete: return KeyCell(cap, symbol("delete.right", 19))
        case .digits: return KeyCell(cap, mode(Layout.eastern[1...3].map(digit).joined(), 27.3))
        case .symbols: return KeyCell(cap, .text(Layout.symbolsLabel, size: 14, baseline: 25.7))
        case .letters: return KeyCell(cap, mode(Layout.lettersLabel, 27))
        case .emoji: return KeyCell(cap, .smile)
        case .globe: return KeyCell(cap, symbol("globe", 20))
        case .space: return KeyCell(cap, .none, hint: "ع")
        case .marks: return KeyCell(cap, .text(Layout.shown("\u{064B}"), size: Metrics.letter, baseline: 28))
        case .enter: return KeyCell(cap, symbol("return.right", 19))
        }
    }

    private func rebuild() {
        for r in rows { for c in r { c.removeFromSuperview() } }
        let caps: [[Cap]] = switch plane {
        case .letters: Layout.letters
        case .digits: Layout.digits
        case .symbols: Layout.symbols
        }
        let letters = plane == .letters
        let bottom: [Cap] = [letters ? .digits : .letters] + (showsGlobe ? [.globe] : []) + [.emoji, .space] + (letters ? [.marks] : []) + [.enter]
        rows = (caps + [bottom]).map { $0.map(cell) }
        for r in rows { for c in r { addSubview(c) } }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m = Metrics.margin, g = Metrics.gap, h = Metrics.keyHeight(w)
        guard w > 0 else { return }
        /// The width of one of `n` equal keys filling a row.
        func unit(_ n: CGFloat) -> CGFloat { (w - 2 * m - (n - 1) * g) / n }

        for (r, row) in rows.enumerated() {
            let y = Metrics.top + CGFloat(r) * Metrics.pitch(w)
            var x = m
            func put(_ c: KeyCell, _ width: CGFloat) {
                c.frame = CGRect(x: x, y: y, width: width, height: h)
                x += width + g
            }
            switch (r, plane) {
            case (3, _):
                let u = unit(8)
                let taken = row.reduce(0) { $0 + ($1.cap == .space ? 0 : $1.cap == .enter ? 2 : 1) }
                for c in row {
                    let n = CGFloat(c.cap == .space ? 8 - taken : c.cap == .enter ? 2 : 1)
                    put(c, n * u + (n - 1) * g)
                }
            case (2, .letters):
                let u = unit(11)
                for c in row where c.cap != .delete { put(c, u) }
                let d = 1.47 * u
                row.last?.frame = CGRect(x: w - m - d, y: y, width: d, height: h)
            case (2, _):
                let side = 1.5 * unit(11), inset = m + side + 44 / 3
                row.first?.frame = CGRect(x: m, y: y, width: side, height: h)
                row.last?.frame = CGRect(x: w - m - side, y: y, width: side, height: h)
                x = inset
                let n = CGFloat(row.count - 2)
                for c in row.dropFirst().dropLast() { put(c, (w - 2 * inset - (n - 1) * g) / n) }
            default:
                let u = unit(CGFloat(row.count))
                for c in row { put(c, u) }
            }
        }
    }

    // MARK: Touches

    private func nearest(_ p: CGPoint) -> KeyCell? {
        func distance(_ r: CGRect) -> CGFloat {
            let dx = max(r.minX - p.x, 0, p.x - r.maxX), dy = max(r.minY - p.y, 0, p.y - r.maxY)
            return dx * dx + dy * dy
        }
        return rows.joined().min { distance($0.frame) < distance($1.frame) }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            // The next finger is down before the last one is up: type the last letter now, in order.
            for (old, p) in presses where p.mode == .tap { finish(old, p) }
            guard let c = nearest(t.location(in: self)) else { continue }
            let p = Press(c)
            p.origin = t.location(in: self)
            presses[t] = p
            begin(p)
        }
    }

    private func after(_ seconds: TimeInterval, _ p: Press, _ work: @escaping @MainActor (Press) -> Void) {
        p.timer?.invalidate()
        p.timer = .scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak p] _ in
            MainActor.assumeIsolated { if let p { work(p) } }
        }
    }

    private func begin(_ p: Press) {
        guard let c = p.cell else { return }
        UIDevice.current.playInputClick()
        switch c.cap {
        case .letter:
            rise(p)
        case .marks:
            c.isDown = true
            after(0.35, p) { [weak self] in self?.open($0, Layout.marks) }
        case .delete:
            c.isDown = true
            act?(.delete)
            p.mode = .repeating
            after(0.5, p) { [weak self] in self?.keepDeleting($0, count: 0) }
        case .space:
            c.isDown = true
            after(0.45, p) { [weak self] in
                $0.mode = .cursor
                self?.blank(true)
            }
        case .digits: p.cell = nil; show(.digits)
        case .letters: p.cell = nil; show(.letters)
        case .symbols: p.cell = nil; show(.symbols)
        case .emoji, .globe, .enter:
            c.isDown = true
        }
    }

    private func rise(_ p: Press) {
        guard let c = p.cell, case .letter(let s) = c.cap else { return }
        p.bubble?.removeFromSuperview()
        p.bubble = Bubble.over(c, in: self, text: s)
        p.timer?.invalidate()
        if let more = Layout.more[s] { after(0.45, p) { [weak self] in self?.open($0, more) } }
    }

    private func open(_ p: Press, _ more: Layout.More) {
        guard let c = p.cell else { return }
        p.bubble?.removeFromSuperview()
        p.mode = .more
        p.bubble = Bubble.over(c, in: self, more: more)
    }

    private func keepDeleting(_ p: Press, count: Int) {
        let words = count >= 20
        act?(words ? .deleteWord : .delete)
        UIDevice.current.playInputClick()
        after(words ? 0.3 : 0.1, p) { [weak self] in self?.keepDeleting($0, count: count + 1) }
    }

    private func blank(_ on: Bool) { for c in rows.joined() { c.isBlank = on } }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let p = presses[t] else { continue }
            let at = t.location(in: self)
            switch p.mode {
            case .more:
                if let b = p.bubble { b.select(at: convert(at, to: b)) }
            case .cursor:
                let steps = Int((at.x - p.origin.x) / 9)
                if steps != p.steps {
                    act?(.move(steps - p.steps))
                    p.steps = steps
                }
            case .repeating:
                break
            case .tap:
                // A finger that slides to a neighbour types the neighbour, as on Apple's.
                guard let c = p.cell, case .letter = c.cap, let next = nearest(at), next !== c, case .letter = next.cap else { continue }
                p.cell = next
                rise(p)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { if let p = presses[t] { finish(t, p, at: t.location(in: self)) } }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { if let p = presses[t] { drop(t, p) } }
    }

    private func drop(_ t: UITouch, _ p: Press) {
        presses[t] = nil
        p.timer?.invalidate()
        p.bubble?.removeFromSuperview()
        p.cell?.isDown = false
        if p.mode == .cursor { blank(false) }
    }

    private func finish(_ t: UITouch, _ p: Press, at point: CGPoint? = nil) {
        let chosen = p.bubble?.chosen
        drop(t, p)
        guard let c = p.cell else { return }
        switch (p.mode, c.cap) {
        case (.more, _):
            if let chosen { type(chosen) }
        case (.tap, .letter(let s)):
            type(s)
        case (.tap, .marks):
            type("\u{064B}")
        case (.tap, .space):
            act?(.space)
            if plane != .letters, typedInPlane { show(.letters) }
        case (.tap, .emoji), (.tap, .globe), (.tap, .enter):
            // Sliding away before lifting cancels.
            guard let point, c.frame.insetBy(dx: -12, dy: -12).contains(point) else { return }
            act?(c.cap == .emoji ? .emoji : c.cap == .globe ? .globe : .enter)
        default:
            break
        }
    }

    private func type(_ s: String) {
        typedInPlane = true
        act?(.insert(s))
    }
}
