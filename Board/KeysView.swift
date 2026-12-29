import UIKit

/// What a touch on the keys asks the keyboard to do.
enum Act: Equatable {
    case insert(String)
    case space, delete, deleteWord, enter, globe, emoji
    /// Enter held down: a new line, whatever Enter does here.
    case newLine
    /// The space bar is held and moves the cursor: how far to the right, and when, by the clock of the touches.
    /// How far down comes second; another finger may show the place at once, see `Sheet`.
    case grab, drag(CGFloat, CGFloat, TimeInterval), jump(Int), letGo
    /// A swipe over the letters, as the words it may be, likeliest first.
    case words([String])
    /// The key just typed was the beginning of something else: a swipe, a held key, a finger on its way to the next one.
    case takeBack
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
    /// Which picture belongs to it, when the look has pictures. They lie under all keys, in a view of their own.
    let kind: Skin.Kind
    let art = CALayer()
    private lazy var gem = CALayer()

    init(_ cap: Cap, _ face: Face, script: Script, hint: String? = nil, number: Bool = false) {
        self.cap = cap
        kind = switch cap {
        case .letter: number ? .num : .let
        case .space: .bar
        case .enter: .ent
        default: .fun
        }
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

    var isDown = false {
        didSet {
            setNeedsDisplay()
            guard isDown != oldValue else { return }
            lay()
            guard !twin.isEmpty else { return }
            // What catches light sinks with its key.
            let y = isDown ? (Palette.skin?.drop(kind, true) ?? 0) - (Palette.skin?.drop(kind, false) ?? 0) : 0
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for l in twin { l.transform = CATransform3DMakeTranslation(0, y, 0) }
            CATransaction.commit()
        }
    }

    /// Its picture, up or down.
    func lay() {
        guard let skin = Palette.skin else { return }
        skin.lay(kind, isDown, art, over: frame)
        guard kind == .bar, skin.hasGem else { return }
        // The ornament keeps its shape however long the bar is.
        if gem.superlayer == nil { art.addSublayer(gem) }
        skin.lay(.gem, isDown, gem, over: frame.offsetBy(dx: -art.frame.minX, dy: -art.frame.minY))
    }

    /// While the space bar moves the cursor, Apple empties the keys.
    var isBlank = false { didSet { setNeedsDisplay() } }

    /// A letter of the text that lies on the key in place of its own, see `Sheet`.
    struct Guest: Equatable {
        let text: String
        /// Whether it joins the letter before it and the one after it.
        var before = false, after = false
        /// In the word the cursor is in.
        var bright = true
    }
    var guest: Guest? { didSet { if guest != oldValue { setNeedsDisplay() } } }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        if let skin = Palette.skin {
            if let guest { write(guest, in: ctx) } else if !isBlank { write(skin, in: ctx) }
            return
        }
        let face = UIBezierPath(roundedRect: bounds, cornerRadius: Metrics.corner)
        (isBlank && guest?.bright != true ? Palette.keyEmpty : isDown && guest == nil ? Palette.keyDown : Palette.key).setFill()
        face.fill()
        if let guest {
            if isDown {
                Palette.accent.withAlphaComponent(0.4).setFill()
                face.fill()
            }
            return write(guest, in: ctx)
        }
        if isBlank { return }
        writePlain(in: ctx)
    }

    private func write(_ g: Guest, in ctx: CGContext) {
        let k = bounds.height / 45, sign = !g.text.contains { $0.isLetter || $0.isNumber }
        var c = CGPoint(x: bounds.midX, y: bounds.midY)
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setAlpha(g.bright ? 1 : 0.62)
        if let skin = Palette.skin {
            c.y += skin.drop(kind, isDown) * bounds.height / (kind == .num ? Metrics.numberKey : 45)
            if !sign {
                return skin.write(g.text, joined: (g.before, g.after), skin.size(kind, letter: true) * bounds.height / (kind == .num ? Metrics.numberKey : 45), at: c, room: min(skin.fit, bounds.width - 4),
                                  ink: skin.ink(kind, isDown), kind: kind, down: isDown, in: ctx)
            }
        }
        let ink = Palette.skin?.ink(kind, isDown) ?? Palette.ink
        if g.before || g.after {
            let shape = Glyph.shape(g.text, (g.before, g.after), .systemFont(ofSize: Metrics.letter * k)), box = shape.boundingBoxOfPath
            var place = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: c.x - box.midX, ty: 29 * k)
            guard !shape.isEmpty, let p = shape.copy(using: &place) else { return }
            ctx.addPath(p)
            ctx.setFillColor(ink.cgColor)
            ctx.fillPath()
        } else {
            let latin = Metrics.isLatin(g.text), t = Metrics.text(g.text, latin ? .english : .arabic)
            Glyph.draw(g.text, size: t.size * k, script: latin ? .english : .arabic, center: c.x, baseline: c.y + (t.baseline - 22.5) * k, color: ink, in: ctx)
        }
    }

    private func writePlain(in ctx: CGContext) {
        let w = bounds.width, h = bounds.height, k = h / 45
        switch face {
        case .text(let s, let size, let baseline):
            Glyph.draw(s, size: size, script: script, center: w / 2, baseline: baseline * k, color: Palette.ink, in: ctx)
        case .symbol(let image):
            guard let i = image?.withTintColor(Palette.ink, renderingMode: .alwaysOriginal) else { break }
            i.draw(at: CGPoint(x: (w - i.size.width) / 2, y: (h - i.size.height) / 2))
        case .smile:
            drawSmile(CGPoint(x: w / 2, y: h / 2 - 0.7), dark: Palette.theme.key != nil || traitCollection.userInterfaceStyle == .dark, in: ctx)
        case .none:
            break
        }
        if let hint, case .letter = cap {
            // The sound a digit stands for where Tunisian is written in Latin letters.
            Glyph.draw(hint, size: 12.5, font: .systemFont(ofSize: 12.5, weight: .medium), center: w - 7.5, baseline: 38.5 * k, color: Palette.ink.withAlphaComponent(0.6), in: ctx)
        } else if let hint {
            let narrow = script == .english ? UIFont.systemFont(ofSize: 13.6, weight: .regular, width: .compressed) : nil
            Glyph.draw(hint, size: 13.5, font: narrow, center: w - (narrow == nil ? 9 : 7.7), baseline: (narrow == nil ? 38.8 : 39) * k, color: Palette.hint, in: ctx)
        }
    }

    /// Only what is written on the key: the key itself is a picture.
    private func write(_ skin: Skin, in ctx: CGContext) {
        let w = bounds.width, k = bounds.height / (kind == .num ? Metrics.numberKey : 45), ink = skin.ink(kind, isDown)
        var c = CGPoint(x: w / 2, y: bounds.midY + skin.drop(kind, isDown) * k)
        func put(_ s: String, _ size: CGFloat, _ room: CGFloat) { skin.write(s, size * k, at: c, room: room, ink: ink, kind: kind, down: isDown, in: ctx) }
        switch face {
        case .text(let s, let size, let baseline):
            let letter = cap.letter
            if let letter, letter.count == 1, letter.first?.isLetter == true || letter.first?.isNumber == true {
                if hint != nil {
                    // The sound of the digit beside it: the digit makes room.
                    Glyph.draw(hint ?? "", size: 12 * k, font: .systemFont(ofSize: 12 * k, weight: .medium), center: c.x + 8.5, baseline: c.y + 7 * k, color: ink.withAlphaComponent(0.7), in: ctx)
                    c.x -= 5
                }
                put(s, skin.size(kind, letter: true), min(skin.fit, w - 4))
            } else if letter != nil || cap == .marks {
                // Signs keep Apple's own, each with the place measured for it.
                let q: CGFloat = 0.92 * k
                Glyph.draw(s, size: size * q, script: script, center: c.x, baseline: c.y + (baseline - 22.5) * q, color: ink, in: ctx)
            } else {
                put(s, skin.size(kind, letter: false) * (cap == .symbols ? 0.8 : 1), w - 12)
            }
        case .symbol(let image):
            guard let i = image?.withTintColor(ink, renderingMode: .alwaysOriginal) else { break }
            i.draw(in: CGRect(x: c.x - i.size.width * 0.46, y: c.y - i.size.height * 0.46, width: i.size.width * 0.92, height: i.size.height * 0.92))
        case .smile:
            drawSmile(CGPoint(x: c.x, y: c.y - 0.5), dark: false, in: ctx)
        case .none:
            guard let hint, !skin.hasGem else { break }
            Glyph.draw(hint, size: 13.5 * k, font: .systemFont(ofSize: 13.5 * k), center: w - 17, baseline: c.y + 5 * k, color: ink.withAlphaComponent(0.6), in: ctx)
        }
    }

    /// Where its ink lies in the view it is in, for a letter that falls to sand.
    func ink(_ most: Int, of guest: Guest? = nil) -> [CGPoint] {
        let found = Sand.stamp(Int(bounds.width.rounded(.up)), Int(bounds.height.rounded(.up)), scale: 1, most: most) {
            if let guest { write(guest, in: $0) } else if let skin = Palette.skin { write(skin, in: $0) } else { writePlain(in: $0) }
        }
        return (found?.1 ?? []).map { CGPoint(x: frame.minX + $0.x, y: frame.minY + $0.y) }
    }

    // MARK: What catches light

    /// The letter and the edge of the key, which light up as light passes. They lie in the mask of the lights.
    private(set) var twin: [CALayer] = []
    static let edge: CGFloat = 8

    /// `rims` keeps the edges, which many keys share.
    func shine(_ rims: inout [String: UIImage], dark: Bool) {
        guard twin.isEmpty, bounds.width > 0 else { return }
        let e = Self.edge, size = CGSize(width: bounds.width + 2 * e, height: bounds.height + 2 * e), f = UIGraphicsImageRendererFormat()
        f.scale = 2
        let id = "\(kind.rawValue) \(Int(bounds.width * 10)) \(Int(bounds.height * 10))"
        let rim = rims[id] ?? UIGraphicsImageRenderer(size: size, format: f).image { c in
            let r = CGRect(x: e, y: e, width: bounds.width, height: bounds.height)
            guard let skin = Palette.skin else {
                UIColor.black.withAlphaComponent(0.85).setStroke()
                let p = UIBezierPath(roundedRect: r.insetBy(dx: 0.75, dy: 0.75), cornerRadius: Metrics.corner)
                p.lineWidth = 1.5
                return p.stroke()
            }
            skin.draw(kind, over: r)
            // The middle goes, softly.
            for i in 0..<7 { skin.draw(kind, over: r, inset: CGSize(width: 3.2 + CGFloat(i) * 0.8, height: 3.8 + CGFloat(i) * 0.8), .destinationOut, 0.42) }
        }
        rims[id] = rim
        let ink = UIGraphicsImageRenderer(size: size, format: f).image { c in
            c.cgContext.translateBy(x: e, y: e)
            if let skin = Palette.skin { write(skin, in: c.cgContext) } else { writePlain(in: c.cgContext) }
        }
        twin = [rim, ink].map { i in
            let l = CALayer()
            l.contents = i.cgImage
            l.contentsScale = 2
            l.frame = frame.insetBy(dx: -e, dy: -e)
            return l
        }
        twin[0].opacity = 0.85
        // Dark letters keep some of their own ink, or they would fade into a light key.
        twin[1].opacity = dark ? 0.62 : 1
    }

    func dim() { twin = [] }

    /// The face on the emoji key: an outline in light mode, solid in dark mode.
    private func drawSmile(_ c: CGPoint, dark: Bool, in ctx: CGContext) {
        ctx.saveGState()
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.translateBy(x: c.x, y: c.y)
        (Palette.skin?.ink(kind, isDown) ?? Palette.ink).set()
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
    /// The pictures of the keys, under all of them.
    private let stage = UIView()
    /// Moves play under the letters and on what catches light; see `Motion`.
    let mid = UIView()
    private let catcher = UIView(), shine = CALayer()
    var glint: CALayer { catcher.layer }
    /// A key has been pressed and its letter is in the text.
    var onPress: ((Motion.Key) -> Void)?
    /// Whether anything lights the keys, and whether their letters are dark.
    var catches: Bool? { didSet { if catches != oldValue { prepare() } } }
    private var preparing = 0
    /// The board that has been made ready, or nil when the keys are new.
    private var ready: CGSize?
    /// Heard at a press, and with `false` when the finger lifts. Without it Apple's own click.
    var onClick: ((Cap, Bool) -> Void)?

    /// Where this person's fingers land; the owner of the view keeps it between times. One for all keyboards of the process:
    /// iOS makes them ahead of time and holds on to old ones, and what one has learnt another must not write over.
    var aim: Aim { get { Self.known } set { Self.known = newValue } }
    private static var known = Aim()
    /// Something has been learnt that is not kept yet.
    static var learnt = false
    /// The keys typed last with the place of each touch, in key widths and without the habit of the hand.
    private var touched: [(text: String, x: Float, y: Float)] = []
    /// The letters typed so far of the word at the cursor. Nil where nothing should be read into them, as in a password.
    var word: (() -> String?)?
    /// The last touch that typed a letter, until the next key shows that it was right.
    private var fresh: (letter: String, at: CGPoint)?
    /// The touch behind a letter that has just been deleted: the next one tells what it was meant to be.
    private var mistake: (letter: String, at: CGPoint)?

    private(set) var plane = Plane.letters
    private var typedInPlane = false
    private var rows: [[KeyCell]] = []
    private var presses: [UITouch: Press] = [:]
    /// Where letters fall to sand. Without it they are simply gone.
    weak var sand: Sand?
    /// The keys whose letters have fallen, with the places of the grains.
    private var fallen: [(cell: KeyCell, ink: [CGPoint])] = []
    private var falls = 0

    private final class Press {
        enum Mode { case tap, more, cursor, repeating, swipe }
        var cell: KeyCell?
        var mode = Mode.tap
        var timer: Timer?
        var bubble: Bubble?
        var origin = CGPoint.zero
        var steps = 0
        var slid = false
        /// Its key is in the text already.
        var typed = false
        var line: [CGPoint] = []
        /// The key the finger came down on, and when.
        let first: KeyCell
        /// By the clock of the touches themselves: when the main thread was busy, they are read later than they happened.
        var start: TimeInterval = 0
        init(_ c: KeyCell) { (cell, first) = (c, c) }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        // A keyboard gets no touches where it draws nothing at all.
        backgroundColor = UIColor(white: 0.5, alpha: 0.012)
        stage.isUserInteractionEnabled = false
        addSubview(stage)
        for v in [mid, catcher] {
            v.isUserInteractionEnabled = false
            addSubview(v)
        }
        catcher.layer.mask = shine
        caret.isHidden = true
        caret.zPosition = 5
        layer.addSublayer(caret)
        rebuild()
        addSubview(trail)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Draws everything again in the colours of the theme.
    func recolour() { rebuild() }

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
                self.clear()
                self.swipe = nil
                self.swipeKeys = nil
            }
        }
    }

    /// Forgets every finger, for when the keyboard leaves the screen.
    func letGo() { for (t, p) in presses { drop(t, p) } }

    /// Puts right what a lost touch or a lost frame may have left behind.
    func heal() {
        for (t, p) in presses where t.phase == .ended || t.phase == .cancelled { drop(t, p) }
        guard window != nil, !isHidden else { return }
        if rows.isEmpty || bounds.width > 0 && (rows.first?.first?.frame.width ?? 0) < 1 { return rebuild() }
        guard presses.isEmpty else { return }
        for c in rows.joined() {
            if c.isBlank { c.isBlank = false }
            if c.isDown { c.isDown = false }
        }
    }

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
        case .enter: return key(cap, .text("أنفِذ", size: 18.5, baseline: 28))
        }
    }

    /// A key of the row on top, with a smaller digit in the middle of its lower key.
    private func number(_ cap: Cap) -> KeyCell {
        guard case .letter(let raw) = cap else { return cell(cap) }
        let s = script == .arabic ? digit(raw) : raw
        return KeyCell(.letter(s), .text(s, size: 20, baseline: 31), script: script, hint: script == .english ? Layout.sounds[raw] : nil, number: true)
    }

    private func clear() {
        for r in rows {
            for c in r {
                c.art.removeFromSuperlayer()
                c.removeFromSuperview()
            }
        }
        rows = []
        shine.sublayers = nil
        preparing += 1
        ready = nil
    }

    // MARK: Light on the keys

    /// A key as the moves see it, in the points of the whole board.
    struct Place {
        let c: CGPoint, w: CGFloat, h: CGFloat, layers: [CALayer]
        var x: CGFloat { c.x }
        var y: CGFloat { c.y }
    }
    var places: [Place] {
        rows.joined().map { Place(c: CGPoint(x: $0.frame.midX, y: $0.frame.midY + frame.minY), w: $0.frame.width, h: $0.frame.height, layers: [$0.art, $0.layer]) }
    }

    /// Makes what catches light ready a few keys at a time, between touches: a press must never wait for it.
    private func prepare() {
        preparing += 1
        shine.sublayers = nil
        for c in rows.joined() { c.dim() }
        ready = bounds.size
        guard let dark = catches, bounds.width > 0 else { return }
        shine.frame = bounds
        var left = Array(rows.joined()), rims: [String: UIImage] = [:]
        let turn = preparing
        func some() {
            guard turn == preparing, !left.isEmpty else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for c in left.prefix(3) {
                c.shine(&rims, dark: dark)
                for l in c.twin { shine.addSublayer(l) }
            }
            CATransaction.commit()
            left.removeFirst(min(3, left.count))
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.012) { MainActor.assumeIsolated { some() } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { MainActor.assumeIsolated { some() } }
    }

    private func rebuild() {
        clear()
        let caps: [[Cap]] = switch plane {
        case .letters: Layout.letters(script)
        case .digits: Layout.digits(script)
        case .symbols: Layout.symbols(script)
        }
        let letters = plane == .letters
        let bottom: [Cap] = [letters ? .digits : .letters] + (showsGlobe ? [.globe] : []) + [.emoji, .space] + (letters && script == .arabic ? [.marks] : []) + [.enter]
        rows = [Layout.numbers(script).map(number)] + (caps + [bottom]).map { $0.map(cell) }
        for r in rows {
            for c in r {
                insertSubview(c, belowSubview: catcher)
                if Palette.skin != nil { stage.layer.addSublayer(c.art) }
            }
        }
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
        stage.frame = bounds
        for v in [mid, catcher] { v.frame = bounds }
        if Palette.skin != nil { for c in rows.joined() { c.lay() } }
        measureLetters()
        if ready != bounds.size { prepare() }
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

    /// The key a touch was meant for: the nearest one, unless letters are in question. Then the finger's habits and the word count too.
    private func meant(_ p: CGPoint) -> KeyCell? {
        guard let close = nearest(p), plane == .letters, let step = letterStep, case .letter(let s) = close.cap else { return nearest(p) }
        let typed = word?()
        let inWord = typed?.isEmpty == false
        // In the middle of a word a touch on the lower edge of a digit was for the letter under it. Not in Latin letters: there words have digits.
        guard s.first?.isLetter == true || inWord && script == .arabic && p.y > close.frame.maxY - 7 else { return close }
        let cells = rows.dropFirst().joined().filter { if case .letter(let l) = $0.cap { l.first?.isLetter == true } else { false } }
        let chances = typed.flatMap { swipe?.chances(after: $0) } ?? [:]
        // The thumb often lands a little above the space bar. After a whole word, where no letter would follow, that was a space.
        if let typed, typed.count > 1, let bar = rows.last?.first(where: { $0.cap == .space }), p.x > bar.frame.minX, p.x < bar.frame.maxX,
           p.y > bar.frame.minY - close.frame.height * 0.42, chances[s.first ?? " "] ?? 1 < 0.02, swipe?.knows(typed) == true { return bar }
        let keys = cells.map { c -> Aim.Key in
            let l = c.cap.letter ?? ""
            return Aim.Key(letter: l, x: Float(c.frame.midX / step), y: Float(c.frame.midY / step), w: Float(c.frame.width / 2 / step), h: Float(c.frame.height / 2 / step),
                           chance: l.first.flatMap { chances[$0] } ?? 1 / Float(cells.count))
        }
        guard let i = aim.choose(Float(p.x / step), Float(p.y / step), keys) else { return close }
        return cells[i]
    }

    private func remember(_ s: String, _ at: CGPoint) {
        guard let step = letterStep else { return }
        let u = Self.known.usual(s)
        if touched.count > 60 { touched.removeFirst(30) }
        touched.append((s, Float(at.x / step) - u.x, Float(at.y / step) - u.y))
    }

    /// Where the fingers came down for the word typed last, one place for each letter. Nil when it came about in another way.
    func touches(of word: String) -> [(x: Float, y: Float)]? {
        let last = touched.suffix(word.count)
        guard last.count == word.count, zip(last, word).allSatisfy({ $0.text.lowercased() == String($1).lowercased() }) else { return nil }
        return last.map { ($0.x, $0.y) }
    }

    private func learn(_ letter: String, _ at: CGPoint, weight: Float) {
        guard let step = letterStep, let c = rows.joined().first(where: { $0.cap.letter == letter }) else { return }
        Self.learnt = true
        Self.known.learn(letter, Float((at.x - c.frame.midX) / step), Float((at.y - c.frame.midY) / step), weight: weight)
    }

    /// Follows what happens to each letter: kept, it was meant; deleted and replaced by a neighbour, the neighbour was.
    private func follow(_ cap: Cap, _ at: CGPoint, slid: Bool = false) {
        if cap == .delete {
            mistake = fresh
            fresh = nil
            return
        }
        if let f = fresh { learn(f.letter, f.at, weight: 1) }
        fresh = nil
        if let l = cap.letter, l.first?.isLetter == true, plane == .letters {
            if let m = mistake, m.letter != l { learn(l, m.at, weight: 3) }
            if slid { learn(l, at, weight: 2) } else { fresh = (l, at) }
        }
        mistake = nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        #if DEBUG
        let watch = Speed.start(touches)
        defer { Speed.stop("down", watch) }
        #endif
        // A finger whose leaving was never told must not hold anything up.
        for (old, p) in presses where old.phase == .ended || old.phase == .cancelled { drop(old, p) }
        for t in touches {
            // While one finger moves the cursor, another may show it where to go.
            if sheet != nil, let one = presses.values.first(where: { $0.mode == .cursor }) {
                if let k = stop(near: t.location(in: self)) {
                    one.steps += 1
                    Feel.shared.hit(.jump)
                    act?(.jump(k))
                }
                continue
            }
            // The next finger is down before the last one is up: finish the last one now, in order. A finger that rolled
            // off its key counts too: quick typing must not lose a letter or a space because of it.
            for (old, p) in presses where p.mode == .tap || p.mode == .swipe { finish(old, p, at: old.location(in: self), pressed: true) }
            guard let c = meant(t.location(in: self)) else { continue }
            refill()
            let p = Press(c)
            p.origin = t.location(in: self)
            p.line = [p.origin]
            p.start = t.timestamp
            presses[t] = p
            begin(p)
        }
    }

    private func after(_ seconds: TimeInterval, _ p: Press, _ work: @escaping @MainActor (Press) -> Void) {
        p.timer?.invalidate()
        let due = CACurrentMediaTime() + seconds
        p.timer = .scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self, weak p] _ in
            MainActor.assumeIsolated {
                guard let p else { return }
                // Late, so the main thread was busy and the finger may be gone already: a tap would turn into a hold.
                // What the finger did in the meantime is heard first.
                if CACurrentMediaTime() - due > 0.07 { self?.after(0.05, p, work) } else { work(p) }
            }
        }
    }

    /// The key is typed the moment the finger comes down, not when it lifts: that is a tenth of a second earlier, and no later
    /// trouble with the touch can lose it. If the finger turns out to do something else, the key is taken back.
    private func begin(_ p: Press) {
        guard let c = p.cell else { return }
        // The text comes first. What is seen, heard and felt can wait for it.
        switch c.cap {
        case .letter(let s):
            type(s, p.origin)
            p.typed = true
        case .space:
            act?(.space)
            remember(" ", p.origin)
            p.typed = true
        case .delete:
            follow(.delete, p.origin)
            _ = touched.popLast()
            act?(.delete)
        default: break
        }
        click(c.cap)
        light(c)
        Feel.shared.hit(Self.sense(c.cap))
        switch c.cap {
        case .letter:
            rise(p)
        case .marks:
            c.isDown = true
            after(0.35, p) { [weak self] in self?.open($0, Layout.marks) }
        case .delete:
            c.isDown = true
            p.mode = .repeating
            after(0.5, p) { [weak self] in self?.keepDeleting($0, count: 0) }
        case .space:
            c.isDown = true
            after(0.45, p) { [weak self] in
                self?.takeBack($0)
                $0.mode = .cursor
                // From where the finger is by now, or the first step would be a jump.
                $0.origin = $0.line.last ?? $0.origin
                self?.empty(from: $0.origin)
                Feel.shared.hit(.grab)
                self?.act?(.grab)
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
        case .enter:
            c.isDown = true
            after(0.45, p) { [weak self] in
                // Nothing more comes of this finger.
                $0.mode = .repeating
                Feel.shared.hit(.held)
                self?.act?(.newLine)
            }
        case .emoji, .globe:
            c.isDown = true
        }
    }

    /// The move of the look, after everything that matters more: the letter, the sound, the next touch.
    private func light(_ c: KeyCell) {
        guard let onPress, c.window != nil else { return }
        let k = spot(c)
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                #if DEBUG
                let w = (late: 0.0, at: CACurrentMediaTime())
                defer { Speed.stop("move", w) }
                #endif
                onPress(k)
            }
        }
    }

    private func spot(_ c: KeyCell) -> Motion.Key {
        var letter = "", name = Motion.Key.Name.other
        switch c.cap {
        case .letter(let s): (letter, name) = (Layout.shown(s), .letter)
        case .delete: name = .delete
        case .enter: name = .enter
        case .space: name = .space
        default: break
        }
        return .init(c: CGPoint(x: c.frame.midX, y: c.frame.midY + frame.minY), w: c.frame.width, h: c.frame.height, letter: letter, name: name)
    }

    /// The letter nearest a point of the board.
    func letter(near p: CGPoint) -> Motion.Key? { nearest(CGPoint(x: p.x, y: p.y - frame.minY)).map(spot) }

    private static func sense(_ cap: Cap) -> Feel.Sense {
        switch cap {
        case .letter, .marks: .letter
        case .space: .space
        case .delete: .delete
        case .enter: .enter
        default: .turn
        }
    }

    private func click(_ cap: Cap) {
        if let onClick { onClick(cap, true) } else { UIDevice.current.playInputClick() }
    }

    private func takeBack(_ p: Press) {
        guard p.typed else { return }
        p.typed = false
        _ = touched.popLast()
        act?(.takeBack)
    }

    private func rise(_ p: Press) {
        guard let c = p.cell, case .letter(let s) = c.cap else { return }
        p.bubble?.removeFromSuperview()
        // A flat key only sends its letter up; one with a body goes down too.
        if Palette.skin != nil { c.isDown = true }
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
        Feel.shared.hit(.opens)
    }

    private func keepDeleting(_ p: Press, count: Int) {
        let words = count >= 20
        if words { touched = [] } else { _ = touched.popLast() }
        act?(words ? .deleteWord : .delete)
        click(.delete)
        Feel.shared.hit(words ? .word : .again)
        // Not at every step: they come ten times a second.
        if let c = p.cell, count % 3 == 2 { light(c) }
        after(words ? 0.3 : 0.1, p) { [weak self] in self?.keepDeleting($0, count: count + 1) }
    }

    // MARK: Empty keys

    /// While the space bar moves the cursor the keys are empty. Their letters fall, the nearest to the finger first.
    private func empty(from p: CGPoint) {
        held = p
        let cells = Array(rows.joined())
        fallen = []
        falls += 1
        guard let sand else { return cells.forEach { $0.isBlank = true } }
        let (now, shift) = (falls, convert(CGPoint.zero, to: sand)), far = max(1, bounds.width)
        for c in cells {
            // Each has its own moment, and its grains are counted only then: all at once would hold up the finger.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.34 * hypot(c.center.x - p.x, c.center.y - p.y) / far) { [weak self, weak c, weak sand] in
                MainActor.assumeIsolated {
                    guard let self, let c, self.falls == now, c.superview != nil else { return }
                    let ink = c.ink(26).map { CGPoint(x: $0.x + shift.x, y: $0.y + shift.y) }
                    self.fallen.append((c, ink))
                    c.isBlank = true
                    sand?.fall(ink)
                }
            }
        }
        sand.follow(CGPoint(x: p.x + shift.x, y: p.y + shift.y))
    }

    /// The letters come back.
    private func fill() {
        falls += 1
        let (now, cells) = (falls, fallen)
        (fallen, sheet, coming) = ([], nil, [])
        caret.isHidden = true
        rows.joined().forEach { $0.guest = nil }
        sand?.follow(nil)
        guard let sand, !cells.isEmpty, window != nil, !isHidden else { return rows.joined().forEach { $0.isBlank = false } }
        cells.forEach { sand.gather($0.ink) }
        DispatchQueue.main.asyncAfter(deadline: .now() + Sand.back) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.falls == now else { return }
                self.rows.joined().forEach { if $0.isBlank { $0.isBlank = false } }
            }
        }
    }

    /// Someone goes on typing before they are all back.
    private func refill() {
        guard !presses.values.contains(where: { $0.mode == .cursor }) else { return }
        for c in rows.joined() where c.isBlank { c.isBlank = false }
    }

    // MARK: The text on the keys

    private var sheet: Sheet?, standing = 0
    private let caret = CALayer()
    /// Where the finger was when it began to move the cursor.
    private var held = CGPoint.zero
    /// Keys whose letter of the text is still on its way out of the sand.
    private var coming: Set<ObjectIdentifier> = []
    /// The keys with letters on them in the four upper rows.
    private var letterRows: [[KeyCell]] { rows.prefix(4).map { $0.filter { $0.cap.letter != nil } } }
    /// How many letters of a text each of these rows takes.
    var sizes: [Int] { letterRows.map(\.count) }

    /// Lays the text on the empty keys, with the cursor at one of its stops. It has come from another stop, or it is there for the first time.
    func spread(_ s: Sheet, at k: Int, from: Int?) {
        guard s.stops.indices.contains(k), presses.values.contains(where: { $0.mode == .cursor }) else { return }
        let first = sheet == nil, page = s.page(s.stops[k].row), turned = !first && sheet.map { $0.page($0.stops[standing].row) } != page
        (sheet, standing) = (s, k)
        let cells = letterRows
        if first, let sand { arrive(cells, page, sand) }
        dress(cells)
        if let from, !turned, s.stops.indices.contains(from) {
            // The keys the cursor passes go down, as if someone typed them.
            let a = min(s.stops[from].at, s.stops[k].at), b = max(s.stops[from].at, s.stops[k].at)
            let passed = s.tiles.filter { $0.at >= a && $0.at < b && s.page($0.row) == page }
            for t in passed.count > 6 ? passed.suffix(1) : passed[...] {
                guard let c = key(of: t, in: cells) else { continue }
                c.isDown = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { [weak c] in MainActor.assumeIsolated { c?.isDown = false } }
            }
        }
        place(slides: !first && !turned && from.map { s.stops.indices.contains($0) && s.stops[$0].row == s.stops[k].row } == true, cells)
    }

    private func key(of t: Sheet.Tile, in cells: [[KeyCell]]) -> KeyCell? {
        guard let row = sheet.map({ $0.keys(t.row) }), cells.indices.contains(row), cells[row].indices.contains(t.column) else { return nil }
        return cells[row][t.column]
    }

    /// Gives each key its letter of the page the cursor is on; the word the cursor is in stands out.
    private func dress(_ cells: [[KeyCell]]) {
        guard let sheet else { return }
        let s = sheet.stops[standing], page = sheet.page(s.row), word = (sheet.tiles.first { $0.end == s.at } ?? sheet.tiles.first { $0.at == s.at })?.word
        var guests: [ObjectIdentifier: KeyCell.Guest] = [:]
        for t in sheet.tiles where sheet.page(t.row) == page {
            guard let c = key(of: t, in: cells) else { continue }
            var g = t.guest
            g.bright = word == nil || t.word == word
            guests[ObjectIdentifier(c)] = g
        }
        for c in cells.joined() where !coming.contains(ObjectIdentifier(c)) { c.guest = guests[ObjectIdentifier(c)] }
    }

    /// The letters of the text come out of the sand the letters of the keys have fallen to.
    private func arrive(_ cells: [[KeyCell]], _ page: Int, _ sand: Sand) {
        guard let sheet else { return }
        let (now, shift) = (falls, convert(CGPoint.zero, to: sand)), far = max(1, bounds.width)
        for t in sheet.tiles where sheet.page(t.row) == page {
            guard let c = key(of: t, in: cells) else { continue }
            coming.insert(ObjectIdentifier(c))
            let wait = 0.34 * hypot(c.center.x - held.x, c.center.y - held.y) / far + 0.1
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self, weak c, weak sand] in
                MainActor.assumeIsolated {
                    guard let self, let c, self.falls == now else { return }
                    sand?.gather(c.ink(30, of: t.guest).map { CGPoint(x: $0.x + shift.x, y: $0.y + shift.y) })
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + wait + Sand.back) { [weak self, weak c] in
                MainActor.assumeIsolated {
                    guard let self, let c, self.falls == now else { return }
                    self.coming.remove(ObjectIdentifier(c))
                    self.dress(self.letterRows)
                }
            }
        }
    }

    /// Where a stop lies on the keys.
    private func point(_ s: Sheet.Stop, _ cells: [[KeyCell]]) -> CGPoint? {
        guard let n = sheet?.keys(s.row), cells.indices.contains(n), let first = cells[n].first, let last = cells[n].last else { return nil }
        let row = cells[n], x = s.edge <= 0 ? first.frame.minX - 3.2 : s.edge >= row.count ? last.frame.maxX + 3.2 : (row[s.edge - 1].frame.maxX + row[s.edge].frame.minX) / 2
        return CGPoint(x: x, y: first.frame.midY)
    }

    /// The cursor between two keys.
    private func place(slides: Bool, _ cells: [[KeyCell]]) {
        guard let s = sheet?.stops[standing], let p = point(s, cells) else { return }
        let colour = (Palette.skin?.text ?? Palette.accent).resolvedColor(with: traitCollection).cgColor, size = CGSize(width: 3.6, height: (cells[sheet!.keys(s.row)].first?.frame.height ?? 45) + 10)
        CATransaction.begin()
        CATransaction.setDisableActions(!slides || caret.isHidden)
        CATransaction.setAnimationDuration(0.09)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        caret.bounds = CGRect(origin: .zero, size: size)
        caret.position = p
        CATransaction.setDisableActions(true)
        caret.cornerRadius = 1.8
        caret.backgroundColor = colour
        caret.shadowColor = colour
        caret.shadowOpacity = 0.9
        caret.shadowRadius = 7
        caret.shadowOffset = .zero
        caret.shadowPath = CGPath(rect: caret.bounds, transform: nil)
        caret.isHidden = sheet?.tiles.isEmpty != false
        CATransaction.commit()
    }

    /// The place in the text nearest another finger.
    private func stop(near p: CGPoint) -> Int? {
        guard let sheet else { return nil }
        let cells = letterRows, page = sheet.page(sheet.stops[standing].row)
        let near = sheet.stops.indices.filter { sheet.page(sheet.stops[$0].row) == page }.compactMap { i in point(sheet.stops[i], cells).map { (i, hypot($0.x - p.x, ($0.y - p.y) * 1.6)) } }
        return near.min { $0.1 < $1.1 }?.0
    }

    /// The key where deleted letters fall apart.
    var deleteKey: CGRect? { rows.joined().first { $0.cap == .delete }?.frame }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { if let p = presses[t] { track(t, p, event) } }
    }

    private func track(_ t: UITouch, _ p: Press, _ event: UIEvent?) {
        let at = t.location(in: self)
        switch p.mode {
        case .more:
            if let b = p.bubble, b.select(at: convert(at, to: b)) { Feel.shared.hit(.pass) }
        case .cursor:
            let dx = at.x - p.origin.x, dy = at.y - p.origin.y
            // A finger that only rests there trembles.
            guard p.steps > 0 || hypot(dx, dy) > 2.5 else { return }
            p.steps += 1
            p.origin = at
            act?(.drag(dx, dy, t.timestamp))
            if let sand { sand.follow(convert(at, to: sand)) }
        case .repeating:
            break
        case .swipe:
            for u in event?.coalescedTouches(for: t) ?? [t] { p.line.append(u.location(in: self)) }
            trail.follow(p.line)
        case .tap:
            p.line.append(at)
            let far = hypot(at.x - p.origin.x, at.y - p.origin.y)
            // In its first moment a finger that moves is a quick tap that slipped, and the key it came down on stays,
            // unless it has gone so far that it can only be a swipe.
            guard let step = letterStep ?? p.cell?.frame.width, t.timestamp - p.start > 0.12 || far > step * 1.6 else { return }
            if swipe != nil, plane == .letters, let c = p.cell, case .letter(let s) = c.cap, s.first?.isLetter == true, far > step * 0.9 {
                takeBack(p)
                p.mode = .swipe
                p.timer?.invalidate()
                p.bubble?.removeFromSuperview()
                c.isDown = false
                trail.follow(p.line)
                return
            }
            // A finger that slides to a neighbour types the neighbour, as on Apple's. One that only rolls a little does not.
            guard far > step * 0.3 else { return }
            guard let c = p.cell, case .letter = c.cap, let next = nearest(at), next !== c, case .letter = next.cap else { return }
            c.isDown = false
            p.cell = next
            p.slid = true
            Feel.shared.hit(.pass)
            rise(p)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        #if DEBUG
        let watch = Speed.start(touches)
        defer { Speed.stop("up", watch) }
        #endif
        for t in touches {
            guard let p = presses[t] else { continue }
            // A very quick swipe may end before its movement has been told.
            if p.mode == .tap { track(t, p, event) }
            finish(t, p, at: t.location(in: self))
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let p = presses[t] else { continue }
            // iOS takes a touch away now and then when it suspects a gesture. A short one was a letter all the same.
            if p.mode == .tap, t.timestamp - p.start < 0.25, window != nil {
                finish(t, p, at: p.origin)
            } else {
                takeBack(p)
                drop(t, p)
            }
        }
    }

    private func drop(_ t: UITouch, _ p: Press) {
        presses[t] = nil
        p.timer?.invalidate()
        p.bubble?.removeFromSuperview()
        p.cell?.isDown = false
        if p.mode == .cursor {
            fill()
            Feel.shared.hit(.back)
            act?(.letGo)
        }
        if p.mode == .swipe { trail.fade() }
    }

    /// `pressed`: the next key is going down in the same moment, and only that one is felt.
    private func finish(_ t: UITouch, _ p: Press, at point: CGPoint? = nil, pressed: Bool = false) {
        let chosen = p.bubble?.chosen
        onClick?(p.first.cap, false)
        if !pressed, p.mode == .tap || p.mode == .repeating { Feel.shared.hit(.up) }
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
            guard let chosen else { return }
            if !pressed { Feel.shared.hit(.pick) }
            if p.typed, case .letter(let s) = p.first.cap {
                if s != chosen {
                    takeBack(p)
                    type(chosen, c.center)
                }
                if shift == .once { shift = .off }
            } else {
                type(chosen, c.center)
            }
        case (.tap, .letter(let s)):
            follow(c.cap, p.origin, slid: p.slid)
            if c.cap != p.first.cap {
                takeBack(p)
                type(s, c.center)
            }
            if shift == .once { shift = .off }
        case (.tap, .marks):
            type("\u{064B}", p.origin)
        case (.tap, .space):
            follow(.space, p.origin)
            if plane != .letters, typedInPlane { show(.letters) }
        case (.cursor, .space):
            // Held a little long but not moved: it was meant as a space all the same.
            if p.steps == 0, t.timestamp - p.start < 0.8 { act?(.space) }
        case (.tap, .emoji), (.tap, .globe), (.tap, .enter):
            // Sliding away before lifting cancels.
            guard let point, c.frame.insetBy(dx: -12, dy: -12).contains(point) else { return }
            act?(c.cap == .emoji ? .emoji : c.cap == .globe ? .globe : .enter)
        default:
            break
        }
    }

    private func type(_ s: String, _ at: CGPoint) {
        typedInPlane = true
        act?(.insert(s))
        // Afterwards: a sign ends the word before it, and that word is looked at now.
        remember(s, at)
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
        line.strokeColor = Palette.accent.resolvedColor(with: traitCollection).withAlphaComponent(0.55).cgColor
        line.path = p.cgPath
        CATransaction.commit()
    }

    func fade() {
        line.opacity = 0
    }
}

#if DEBUG
/// For the test runs: how long a touch waited before it was heard, and how long the answer took.
@MainActor
enum Speed {
    private static var notes: [String: (n: Int, late: Double, worst: Double, work: Double, most: Double)] = [:]
    static func start(_ t: Set<UITouch>) -> (late: Double, at: Double) {
        let now = CACurrentMediaTime()
        for x in t {
            NSLog("lawha finger %@ %d at %.0f,%.0f since %.3f", x.phase == .began ? "down" : "up", ObjectIdentifier(x).hashValue % 9973, x.location(in: nil).x, x.location(in: nil).y, x.timestamp)
        }
        return ((now - (t.map(\.timestamp).min() ?? now)) * 1000, now)
    }
    static func count(_ name: String, _ seconds: Double) {
        if seconds > 0.004 { NSLog("lawha speed %@ %.1f ms", name, seconds * 1000) }
    }
    static func stop(_ name: String, _ w: (late: Double, at: Double)) {
        let work = (CACurrentMediaTime() - w.at) * 1000
        var x = notes[name] ?? (0, 0, 0, 0, 0)
        x = (x.n + 1, x.late + w.late, max(x.worst, w.late), x.work + work, max(x.most, work))
        notes[name] = x
        if x.n == 40 {
            NSLog("lawha speed %@: waited %.1f ms, at most %.1f; took %.1f ms, at most %.1f", name, x.late / 40, x.worst, x.work / 40, x.most)
            notes[name] = nil
        }
    }
}
#endif
