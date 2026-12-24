import UIKit

/// What a touch on the keys asks the keyboard to do.
enum Act: Equatable {
    case insert(String)
    case space, delete, deleteWord, enter, globe, emoji
    /// Steps on screen, positive to the right.
    case move(Int)
    /// A swipe over the letters, as the words it may be, likeliest first.
    case words([String])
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
    private let script: Script

    init(_ cap: Cap, _ face: Face, script: Script, hint: String? = nil) {
        self.cap = cap
        self.face = face
        self.script = script
        self.hint = hint
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isOpaque = false
        contentMode = .redraw
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
        accessibilityLabel = cap.spoken
        accessibilityIdentifier = cap.id
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    var isDown = false { didSet { setNeedsDisplay() } }

    /// While the space bar moves the cursor, Apple empties the keys.
    var isBlank = false { didSet { setNeedsDisplay() } }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        (isBlank ? Palette.keyEmpty : isDown ? Palette.keyDown : Palette.key).setFill()
        UIBezierPath(roundedRect: bounds, cornerRadius: Metrics.corner).fill()
        if isBlank { return }
        let w = bounds.width, h = bounds.height, k = h / 45
        switch face {
        case .text(let s, let size, let baseline):
            Glyph.draw(s, size: size, script: script, center: w / 2, baseline: baseline * k, color: .label, in: ctx)
        case .symbol(let image):
            guard let i = image?.withTintColor(.label, renderingMode: .alwaysOriginal) else { break }
            i.draw(at: CGPoint(x: (w - i.size.width) / 2, y: (h - i.size.height) / 2))
        case .smile:
            drawSmile(CGPoint(x: w / 2, y: h / 2 - 0.7), dark: traitCollection.userInterfaceStyle == .dark, in: ctx)
        case .none:
            break
        }
        if let hint {
            let narrow = script == .english ? UIFont.systemFont(ofSize: 13.6, weight: .regular, width: .compressed) : nil
            Glyph.draw(hint, size: 13.5, font: narrow, center: w - (narrow == nil ? 9 : 7.7), baseline: (narrow == nil ? 38.8 : 39) * k, color: Palette.hint, in: ctx)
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

/// The row of digits and the four rows under it. Touches are read here rather than by each key, so the gaps between keys are never dead
/// and two thumbs can overlap.
final class KeysView: UIView {
    enum Plane { case letters, digits, symbols }

    var act: ((Act) -> Void)?
    var easternDigits = true { didSet { if easternDigits != oldValue { rebuild() } } }
    /// Only phones with a home button need the globe among the keys; the others have it below.
    var showsGlobe = false { didSet { if showsGlobe != oldValue { rebuild() } } }

    /// Which alphabet; the owner of the view sets it.
    var script = Script.arabic {
        didSet {
            guard script != oldValue else { return }
            shift = .off
            show(.letters)
        }
    }
    enum Shift { case off, once, locked }
    var shift = Shift.off { didSet { if shift != oldValue, script == .english, plane == .letters { rebuild() } } }
    private var lastShift = Date.distantPast
    /// Reads swipes; without it a sliding finger only moves to the next key.
    var swipe: Swipe?
    /// Called when the letters have a new place or a new alphabet, and swipes need new lines.
    var onKeys: ((Swipe.Keys) -> Void)?
    private var swipeKeys: Swipe.Keys?
    private let trail = Trail()

    private(set) var plane = Plane.letters
    private var typedInPlane = false
    private var rows: [[KeyCell]] = []
    private var presses: [UITouch: Press] = [:]

    private final class Press {
        enum Mode { case tap, more, cursor, repeating, swipe }
        var cell: KeyCell?
        var mode = Mode.tap
        var timer: Timer?
        var bubble: Bubble?
        var origin = CGPoint.zero
        var steps = 0
        var line: [CGPoint] = []
        init(_ c: KeyCell) { cell = c }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        // A keyboard gets no touches where it draws nothing at all.
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)
        rebuild()
        addSubview(trail)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ p: Plane) {
        plane = p
        typedInPlane = false
        rebuild()
    }

    /// iOS may hold on to a keyboard long after it has left the screen, and each one held costs memory.
    /// So the keys go when the view has been away for a second, and come back with it.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            if rows.isEmpty { rebuild() }
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.window == nil else { return }
                for r in self.rows { for c in r { c.removeFromSuperview() } }
                self.rows = []
                self.swipe = nil
                self.swipeKeys = nil
            }
        }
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
        let arabic = script == .arabic
        func key(_ cap: Cap, _ face: KeyCell.Face, hint: String? = nil) -> KeyCell { KeyCell(cap, face, script: script, hint: hint) }
        switch cap {
        case .letter(let raw):
            let s = arabic ? digit(raw) : plane == .letters && shift != .off ? raw.uppercased() : raw
            let t = Metrics.text(s, script)
            return key(.letter(s), .text(Layout.shown(s), size: t.size, baseline: t.baseline))
        case .delete: return key(cap, symbol(arabic ? "delete.right" : "delete.left", 19))
        case .shift: return key(cap, symbol(shift == .off ? "shift" : shift == .once ? "shift.fill" : "capslock.fill", 19))
        case .digits:
            let s = arabic ? Layout.eastern[1...3].map(digit).joined() : "123"
            return key(cap, .text(s, size: arabic ? Metrics.mode : plane == .symbols ? 15.4 : 18.1, baseline: 28))
        case .symbols: return key(cap, .text(Layout.symbolsLabel, size: 12.9, baseline: 26.2))
        case .letters: return key(cap, .text(Layout.lettersLabel(script), size: arabic ? Metrics.mode : 18.1, baseline: 28))
        case .emoji: return key(cap, .smile)
        case .globe: return key(cap, symbol("globe", 20))
        case .space: return key(cap, .none, hint: arabic ? "ع" : "A")
        case .marks: return key(cap, .text(Layout.shown("\u{064B}"), size: 26.7, baseline: 30))
        case .enter: return key(cap, symbol(arabic ? "return.right" : "return.left", 19))
        }
    }

    /// A key of the row on top, with a smaller digit in the middle of its lower key.
    private func number(_ cap: Cap) -> KeyCell {
        guard case .letter(let raw) = cap else { return cell(cap) }
        let s = script == .arabic ? digit(raw) : raw
        return KeyCell(.letter(s), .text(s, size: 20, baseline: 31), script: script)
    }

    private func rebuild() {
        for r in rows { for c in r { c.removeFromSuperview() } }
        let caps: [[Cap]] = switch plane {
        case .letters: Layout.letters(script)
        case .digits: Layout.digits(script)
        case .symbols: Layout.symbols(script)
        }
        let letters = plane == .letters
        let bottom: [Cap] = [letters ? .digits : .letters] + (showsGlobe ? [.globe] : []) + [.emoji, .space] + (letters && script == .arabic ? [.marks] : []) + [.enter]
        rows = [Layout.numbers(script).map(number)] + (caps + [bottom]).map { $0.map(cell) }
        for r in rows { for c in r { insertSubview(c, at: 0) } }
        // At once: the next touch may come before the next frame, and it looks for the keys by their place.
        setNeedsLayout()
        layoutIfNeeded()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m = Metrics.margin, g = Metrics.gap, h = Metrics.keyHeight(w)
        guard w > 0 else { return }
        /// The width of one of `n` equal keys filling a row.
        func unit(_ n: CGFloat) -> CGFloat { (w - 2 * m - (n - 1) * g) / n }

        for (n, row) in rows.enumerated() {
            let r = n - 1
            let y = n == 0 ? Metrics.top : Metrics.row(r, w), h = n == 0 ? Metrics.numberKey : h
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
            case (1, .letters) where script == .english:
                let u = unit(10)
                x = m + (u + g) / 2
                for c in row { put(c, u) }
            case (2, .letters) where script == .arabic:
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
        trail.frame = bounds
        measureLetters()
    }

    /// Tells the swipe reader where the letters are, in key widths.
    private func measureLetters() {
        guard plane == .letters, let step = letterStep else { return }
        var k = Swipe.Keys(middles: [], index: [:])
        for c in rows.joined() {
            guard case .letter(let s) = c.cap, let letter = s.lowercased().first, letter.isLetter else { continue }
            k.index[letter] = k.middles.count
            k.middles.append((Float(c.frame.midX / step), Float(c.frame.midY / step)))
        }
        guard k != swipeKeys else { return }
        swipeKeys = k
        onKeys?(k)
    }

    private var letterStep: CGFloat? {
        guard rows.count > 1, let a = rows[1].first, let b = rows[1].dropFirst().first, b.frame.minX > a.frame.minX else { return nil }
        return b.frame.minX - a.frame.minX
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
            if presses.values.contains(where: { $0.mode == .swipe }) { continue }
            // The next finger is down before the last one is up: type the last letter now, in order.
            for (old, p) in presses where p.mode == .tap { finish(old, p) }
            guard let c = nearest(t.location(in: self)) else { continue }
            let p = Press(c)
            p.origin = t.location(in: self)
            p.line = [p.origin]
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
        case .shift:
            p.cell = nil
            // Twice in a row keeps the capitals on.
            let again = Date().timeIntervalSince(lastShift) < 0.35
            lastShift = again ? .distantPast : Date()
            shift = again ? .locked : shift == .off ? .once : .off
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
        p.bubble = Bubble.over(c, in: self, text: s, script: script)
        p.timer?.invalidate()
        if let more = Layout.more(for: s) { after(0.45, p) { [weak self] in self?.open($0, more) } }
    }

    private func open(_ p: Press, _ more: Layout.More) {
        guard let c = p.cell else { return }
        p.bubble?.removeFromSuperview()
        c.isDown = false
        p.mode = .more
        p.bubble = Bubble.over(c, in: self, more: more, script: script)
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
            case .swipe:
                for u in event?.coalescedTouches(for: t) ?? [t] { p.line.append(u.location(in: self)) }
                trail.follow(p.line)
            case .tap:
                p.line.append(at)
                if swipe != nil, plane == .letters, let c = p.cell, case .letter(let s) = c.cap, s.first?.isLetter == true, let step = letterStep,
                   hypot(at.x - p.origin.x, at.y - p.origin.y) > step * 0.9 {
                    p.mode = .swipe
                    p.timer?.invalidate()
                    p.bubble?.removeFromSuperview()
                    trail.follow(p.line)
                    continue
                }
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
        if p.mode == .swipe { trail.fade() }
    }

    private func finish(_ t: UITouch, _ p: Press, at point: CGPoint? = nil) {
        let chosen = p.bubble?.chosen
        drop(t, p)
        guard let c = p.cell else { return }
        switch (p.mode, c.cap) {
        case (.swipe, _):
            guard let swipe, let step = letterStep else { return }
            let found = swipe.read(p.line.map { (Float($0.x / step), Float($0.y / step)) })
            if !found.isEmpty {
                act?(.words(found.map(cased)))
                if shift == .once { shift = .off }
            }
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
        if shift == .once { shift = .off }
    }

    private func cased(_ w: String) -> String {
        if shift == .locked { return w.uppercased() }
        return shift == .once || w == "i" || w.hasPrefix("i'") ? w.prefix(1).uppercased() + w.dropFirst() : w
    }
}

/// The light a swiping finger leaves behind it.
final class Trail: UIView {
    private let line = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        line.fillColor = nil
        line.lineWidth = 9
        line.lineCap = .round
        line.lineJoin = .round
        layer.addSublayer(line)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func follow(_ points: [CGPoint]) {
        let recent = points.suffix(28)
        guard let first = recent.first else { return }
        let p = UIBezierPath()
        p.move(to: first)
        for q in recent.dropFirst() { p.addLine(to: q) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        line.removeAllAnimations()
        line.opacity = 1
        line.strokeColor = UIColor.systemBlue.resolvedColor(with: traitCollection).withAlphaComponent(0.55).cgColor
        line.path = p.cgPath
        CATransaction.commit()
    }

    func fade() {
        line.opacity = 0
    }
}
