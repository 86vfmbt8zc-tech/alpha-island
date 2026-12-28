import UIKit

/// Red, green and blue from 0 to 255.
struct RGB: Hashable {
    var r, g, b: CGFloat

    init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) { (self.r, self.g, self.b) = (r, g, b) }
    init(_ v: [CGFloat]) { self.init(v[0], v[1], v[2]) }
    init(_ hex: String) {
        let n = UInt32(hex.dropFirst(), radix: 16) ?? 0
        self.init(CGFloat(n >> 16 & 255), CGFloat(n >> 8 & 255), CGFloat(n & 255))
    }
    /// A clear colour of the wheel.
    init(hue h: CGFloat) {
        func f(_ n: CGFloat) -> CGFloat {
            let k = (n + h / 30).truncatingRemainder(dividingBy: 12)
            return (255 * (0.56 - 0.44 * max(-1, min(k - 3, 9 - k, 1)))).rounded()
        }
        self.init(f(0), f(8), f(4))
    }

    /// Nearer to white, from 0 to 1.
    func white(_ k: CGFloat) -> RGB { RGB((r + (255 - r) * k).rounded(), (g + (255 - g) * k).rounded(), (b + (255 - b) * k).rounded()) }
    /// Darker, from 1 to 0.
    func shade(_ k: CGFloat) -> RGB { RGB(r * k, g * k, b * k) }
    static func between(_ a: RGB, _ b: RGB, _ t: CGFloat) -> RGB { RGB(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t) }
    func cg(_ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a) }
}

/// The light of a look: the colour of its lamps, its dust, its smoke and its ink.
struct Light: Decodable {
    var light, halo, glint, smoke: [CGFloat]
    var fly, dust, ink, foil, thread: [String]
    /// Light grounds need darker dust. Dark letters on light keys take less colour. Round keys have round outlines.
    var pale, dark, round: Int

    static func plain(dark: Bool) -> Light {
        Light(light: dark ? [120, 176, 255] : [58, 120, 246], halo: dark ? [120, 176, 255] : [160, 200, 255], glint: dark ? [255, 255, 255] : [20, 90, 230], smoke: dark ? [214, 220, 232] : [120, 126, 140],
              fly: dark ? ["#ffffff", "#dcebff", "#a9cbff"] : ["#3f8cff", "#1f5fe0", "#1546b4"], dust: dark ? ["#ffffff", "#bcd6ff"] : ["#2f7bf5", "#1a4fc4"], ink: dark ? ["#e9f1ff", "#ffffff", "#12151f"] : ["#16181d", "#8e97a6", "#ffffff"],
              foil: ["#8a5f16", "#dca93f", "#fff3c4"], thread: dark ? ["#9cc4ff", "#bcd6ff", "#ffffff"] : ["#5d97f5", "#3f7fee", "#1546b4"], pale: dark ? 0 : 1, dark: dark ? 0 : 1, round: 0)
    }
}

/// What a key does when it is pressed, besides sinking. Every move is a function of the age of the press, put into animations that the
/// system's own render server plays: once they are handed over, the keyboard has nothing more to do, and typing stays as fast as without.
@MainActor
final class Motion {
    /// Where a press happened, in the points of the whole board.
    struct Key {
        enum Name { case letter, delete, enter, space, other }
        var c: CGPoint
        var w: CGFloat, h: CGFloat
        var letter: String
        var name: Name
        var x: CGFloat { c.x }
        var y: CGFloat { c.y }
    }

    /// Where something is at a moment, how large, how turned, how visible.
    struct At {
        var x: CGFloat = 0, y: CGFloat = 0, sx: CGFloat = 1, sy: CGFloat = 1, rot: CGFloat = 0, a: CGFloat = 1
    }

    // MARK: Where it is drawn

    /// Under the keys; between the keys and their letters; on what catches light; over everything.
    let under = CALayer(), mid = CALayer(), glint = CALayer(), over = CALayer()
    /// The board it plays on. Its keys rise and shake with some of the moves.
    weak var keys: KeysView?
    weak var board: UIView?

    init() {
        for l in [under, mid, glint, over] { l.actions = ["sublayers": NSNull(), "bounds": NSNull(), "position": NSNull(), "contents": NSNull()] }
        under.masksToBounds = true
        over.masksToBounds = true
    }

    /// The width of the board the moves were drawn on.
    private(set) var size = CGSize(width: 440, height: 320)
    func place(_ s: CGSize, keysAt y: CGFloat) {
        size = s
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for l in [under, over] { l.frame = CGRect(origin: .zero, size: s) }
        // These two lie in the view of the keys, which begins under the strip.
        for l in [mid, glint] { l.frame = CGRect(x: 0, y: -y, width: s.width, height: s.height) }
        CATransaction.commit()
    }

    // MARK: What is chosen

    /// The move that plays now. Empty for none.
    var move = "" { didSet { if move != oldValue { forget() } } }
    var isOn: Bool { !move.isEmpty }

    var look: Light = .plain(dark: true)
    var pale: Bool { look.pale == 1 }
    var light: RGB { RGB(look.light) }

    func dress(dark: Bool) {
        look = Palette.skin?.light ?? .plain(dark: dark)
        // Their pictures are painted again in a moment, and a keyboard has little memory to keep them in.
        forget()
    }

    // MARK: A press

    var count = Int.random(in: 0..<360)
    /// The press before, for the moves that lead from one key to the next.
    var last: (key: Key, at: CFTimeInterval, side: CGFloat)?
    private struct Live { var trees: [CALayer]; var end: CFTimeInterval }
    private var live: [Live] = []
    private var trees: [CALayer] = []
    private var sweeping = false
    /// For looking at one moment of a move, in milliseconds.
    #if DEBUG
    static var still: CGFloat? = UserDefaults.standard.object(forKey: "lawha.still") == nil ? nil : CGFloat(UserDefaults.standard.double(forKey: "lawha.still")) {
        didSet { for t in frozen { t.timeOffset = CFTimeInterval((still ?? 0) / 1000) } }
    }
    private static var frozen: [CALayer] = []
    #endif

    /// Plays the move for a key. Called after the letter is in the text.
    func press(_ k: Key) {
        guard isOn, let m = Move(rawValue: move) else { return }
        let now = CACurrentMediaTime()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        // Many large lights at once would only add up to white, and cost the battery.
        let most = ProcessInfo.processInfo.isLowPowerModeEnabled ? max(2, m.most / 2) : m.most
        while live.count >= most { letGo(live.removeFirst()) }
        // Soft light needs no sharp picture: at a point a pixel it costs a ninth.
        under.shouldRasterize = m.isSoft
        under.rasterizationScale = 1
        trees = [under, mid, glint, over].map { host in
            let t = CALayer()
            t.beginTime = host.convertTime(now, from: nil)
            #if DEBUG
            if let s = Self.still {
                (t.speed, t.timeOffset) = (0, CFTimeInterval(s / 1000))
                Self.frozen.append(t)
            }
            #endif
            host.addSublayer(t)
            return t
        }
        count += 1
        if UIAccessibility.isReduceMotionEnabled { lamp(k, 58, 700, 0.9) } else { play(m, k) }
        for t in trees where t.sublayers == nil { t.removeFromSuperlayer() }
        last = (k, now, -(last?.side ?? -1))
        live.append(Live(trees: trees.filter { $0.superlayer != nil }, end: now + CFTimeInterval(m.life) / 1000 + 0.05))
        trees = []
        sweep()
    }

    /// Lets the oldest one fade at once.
    private func letGo(_ l: Live) {
        for t in l.trees {
            let a = CABasicAnimation(keyPath: "opacity")
            (a.fromValue, a.toValue, a.duration) = (1, 0, 0.16)
            t.opacity = 0
            // Its clock began with the press.
            a.beginTime = t.convertTime(CACurrentMediaTime(), from: nil)
            a.fillMode = .backwards
            t.add(a, forKey: "gone")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { MainActor.assumeIsolated { for t in l.trees { t.removeFromSuperlayer() } } }
    }

    /// Takes away what has finished.
    private func sweep() {
        #if DEBUG
        if Self.still != nil { return }
        #endif
        guard !sweeping, let first = live.map(\.end).min() else { return }
        sweeping = true
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.05, first - CACurrentMediaTime())) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.sweeping = false
                let now = CACurrentMediaTime()
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                for l in self.live where l.end <= now { for t in l.trees { t.removeFromSuperlayer() } }
                self.live.removeAll { $0.end <= now }
                CATransaction.commit()
                self.sweep()
            }
        }
    }

    /// Nothing of a move is left on the board.
    func rest() {
        #if DEBUG
        Self.frozen = []
        #endif
        for l in live { for t in l.trees { t.removeFromSuperlayer() } }
        live = []
        last = nil
    }

    /// Gives back the memory of the pictures, when the keyboard has gone.
    func forget() {
        rest()
        paints = [:]
        glyphs = [:]
    }

    // MARK: The means

    enum Host: Int { case under, mid, glint, over }
    func tree(_ h: Host) -> CALayer { trees[h.rawValue] }

    /// Lets something move from one moment to another, seen at `n` moments between.
    func run(_ l: CALayer, in host: Host, _ t0: CGFloat, _ t1: CGFloat, _ n: Int = 10, _ f: (CGFloat) -> At) {
        guard t1 > t0 else { return }
        var moves: [CGAffineTransform] = [], fades: [NSNumber] = []
        moves.reserveCapacity(n + 1)
        fades.reserveCapacity(n + 1)
        for i in 0...n {
            let s = f(t0 + (t1 - t0) * CGFloat(i) / CGFloat(n))
            let c = cos(s.rot), d = sin(s.rot)
            moves.append(CGAffineTransform(a: c * s.sx, b: d * s.sx, c: -d * s.sy, d: c * s.sy, tx: s.x, ty: s.y))
            fades.append(NSNumber(value: Double(clamp(s.a))))
        }
        l.position = .zero
        l.opacity = 0
        // What stays in its place, a lamp under a key, only has to be told once where that is.
        if moves.allSatisfy({ $0 == moves[0] }) {
            l.setAffineTransform(moves[0])
        } else {
            play(l, "transform", moves.map { NSValue(caTransform3D: CATransform3DMakeAffineTransform($0)) }, t0, t1)
        }
        play(l, "opacity", fades, t0, t1)
        tree(host).addSublayer(l)
    }

    func play(_ l: CALayer, _ path: String, _ values: [Any], _ t0: CGFloat, _ t1: CGFloat, steps: Bool = false) {
        let a = CAKeyframeAnimation(keyPath: path)
        a.values = values
        a.calculationMode = steps ? .discrete : .linear
        a.beginTime = max(0.001, CFTimeInterval(t0 / 1000))
        a.duration = CFTimeInterval((t1 - t0) / 1000)
        l.add(a, forKey: path)
    }

    func picture(_ i: CGImage?, _ w: CGFloat, _ h: CGFloat) -> CALayer {
        let l = CALayer()
        l.contents = i
        l.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        return l
    }

    /// A round light: where its middle is, its radius, how strong.
    func spot(_ i: CGImage?, in host: Host, _ t0: CGFloat, _ t1: CGFloat, _ n: Int = 8, wide: CGFloat = 1, flat: CGFloat = 1, _ f: (CGFloat) -> (x: CGFloat, y: CGFloat, r: CGFloat, a: CGFloat)) {
        run(picture(i, 100, 100), in: host, t0, t1, n) { t in
            let s = f(t)
            return At(x: s.x, y: s.y, sx: s.r / 50 * wide, sy: s.r / 50 * flat, a: s.a)
        }
    }

    /// A grain of dust. Its size is the largest it will have.
    func speck(_ r: CGFloat, _ c: CGColor, in host: Host = .over, _ t0: CGFloat, _ t1: CGFloat, _ n: Int = 10, _ f: (CGFloat) -> At) {
        let l = CALayer()
        l.bounds = CGRect(x: 0, y: 0, width: 2 * r, height: 2 * r)
        l.cornerRadius = r
        l.backgroundColor = c
        run(l, in: host, t0, t1, n, f)
    }

    func shape(_ p: CGPath?, line c: CGColor?, _ w: CGFloat, fill: CGColor? = nil) -> CAShapeLayer {
        let l = CAShapeLayer()
        l.path = p
        l.strokeColor = c
        l.fillColor = fill
        l.lineWidth = w
        l.lineCap = .round
        l.lineJoin = .round
        l.opacity = 0
        return l
    }

    /// The lamp under a key, which every move lights a little.
    func lamp(_ k: Key, _ r: CGFloat = 54, _ ms: CGFloat = 420, _ a: CGFloat = 0.8, _ c: RGB? = nil) {
        spot(glow(c ?? light), in: .under, 0, ms, 6, wide: k.w > 60 ? k.w / 40 : 1) { t in
            let q = t / ms
            return (k.x, k.y, r * (0.55 + 0.45 * out(q)), a * pow(1 - q, 1.3))
        }
    }

    /// Light that runs along the space bar.
    func sweepBar(_ k: Key) {
        for s: CGFloat in [-1, 1] {
            spot(glow(light), in: .under, 0, 520, 8) { t in
                let q = t / 520
                return (k.x + s * out(q) * k.w * 0.52, k.y, 26 * (1 - q * 0.4), 0.95 * pow(1 - q, 1.1))
            }
        }
    }

    /// A wide ring for the return key.
    func wide(_ k: Key) {
        spot(ring(light), in: .under, 0, 760, 10) { t in
            let q = t / 760
            return (k.x, k.y, 30 + 260 * out(q), 0.9 * pow(1 - q, 1.5))
        }
    }

    // MARK: Pictures of light, painted once and then only stretched

    private var paints: [String: CGImage] = [:]
    /// Paints with the origin at the top left.
    func paint(_ id: String, _ w: Int, _ h: Int, _ f: (CGContext) -> Void) -> CGImage? {
        if let i = paints[id] { return i }
        guard let i = Self.draw(w, h, f) else { return nil }
        paints[id] = i
        return i
    }

    static func draw(_ w: Int, _ h: Int, _ f: (CGContext) -> Void) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let x = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        x.translateBy(x: 0, y: CGFloat(h))
        x.scaleBy(x: 1, y: -1)
        f(x)
        return x.makeImage()
    }

    typealias Stop = (at: CGFloat, c: RGB, a: CGFloat)
    static func gradient(_ s: [Stop]) -> CGGradient? { CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: s.map { $0.c.cg($0.a) } as CFArray, locations: s.map(\.at)) }

    private func round(_ id: String, _ px: Int, from r0: CGFloat, _ s: [Stop]) -> CGImage? {
        paint(id, px, px) { x in
            guard let g = Self.gradient(s) else { return }
            let m = CGFloat(px) / 2, c = CGPoint(x: m, y: m)
            x.drawRadialGradient(g, startCenter: c, startRadius: r0, endCenter: c, endRadius: m, options: [])
        }
    }

    func glow(_ c: RGB) -> CGImage? {
        round("g\(c)", 96, from: 0, [(0, c.white(0.55), 1), (0.18, c, 0.82), (0.45, c, 0.32), (0.75, c, 0.08), (1, c, 0)])
    }
    func ring(_ c: RGB) -> CGImage? {
        round("r\(c)", 200, from: 25, [(0, c, 0), (0.45, c, 0.16), (0.66, c, 0.42), (0.8, c, 0.8), (0.845, c.white(0.45), 0.95), (0.9, c, 0.5), (1, c, 0)])
    }
    func puff(_ c: RGB) -> CGImage? { round("p\(c)", 48, from: 0, [(0, c, 0.6), (0.5, c, 0.26), (1, c, 0)]) }

    /// Hues are taken in steps, so that few pictures are needed.
    static func near(_ h: CGFloat) -> CGFloat {
        let v = (h.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        return ((v / 15).rounded() * 15).truncatingRemainder(dividingBy: 360)
    }
    func hue(_ h: CGFloat) -> RGB { RGB(hue: Self.near(h)) }

    /// A ring with a spectrum across its width: the crest is one colour, and what follows it runs into the next ones.
    func band(_ given: CGFloat) -> CGImage? {
        let h = Self.near(given)
        func s(_ at: CGFloat, _ d: CGFloat, _ a: CGFloat, _ w: CGFloat = 0) -> Stop { (at, RGB(hue: (h + d + 720).truncatingRemainder(dividingBy: 360)).white(w), a) }
        return round("b\(h)", 220, from: 12, [s(0, 120, 0), s(0.3, 108, 0.1), s(0.46, 84, 0.3), s(0.6, 58, 0.52), s(0.72, 30, 0.74), s(0.8, 10, 0.9, 0.1), s(0.845, 0, 1, 0.62), s(0.875, -10, 0.86, 0.12), s(0.92, -22, 0.34), s(1, -34, 0)])
    }

    /// A curtain of light: a clear foot, and a head that runs out into another colour.
    func curtain(_ given: CGFloat, _ turn: CGFloat) -> CGImage? {
        let h = Self.near(given)
        return paint("c\(h) \(turn)", 48, 128) { x in
            func c(_ d: CGFloat, _ w: CGFloat = 0) -> RGB { RGB(hue: (h + d + 360).truncatingRemainder(dividingBy: 360)).white(w) }
            guard let v = Self.gradient([(0, c(turn), 0), (0.35, c(turn * 0.7), 0.34), (0.7, c(turn * 0.25), 0.72), (0.9, c(0, 0.3), 0.95), (1, c(0), 0)]) else { return }
            x.drawLinearGradient(v, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
            let u = (0...8).map { i -> Stop in
                let q = (CGFloat(i) / 8 - 0.5) * 2
                return (CGFloat(i) / 8, RGB(0, 0, 0), exp(-q * q * 3.4) - (i % 8 == 0 ? 0.0334 : 0))
            }
            guard let across = Self.gradient(u) else { return }
            x.setBlendMode(.destinationIn)
            x.drawLinearGradient(across, start: .zero, end: CGPoint(x: 48, y: 0), options: [])
        }
    }

    /// A beam from the middle of the left side to the right, spreading.
    func beam(_ given: CGFloat) -> CGImage? {
        let h = Self.near(given), c = RGB(hue: h)
        return paint("m\(h)", 160, 48) { x in
            guard let v = Self.gradient([(0, c.white(0.6), 1), (0.25, c.white(0.15), 0.85), (1, c, 0)]) else { return }
            for i in stride(from: 12, to: 0, by: -1) {
                let q = CGFloat(i) / 12
                x.saveGState()
                x.setAlpha(0.2 * (1 - q * 0.6))
                x.move(to: CGPoint(x: 0, y: 24 - 2 * q))
                x.addLine(to: CGPoint(x: 160, y: 24 - 23 * q))
                x.addLine(to: CGPoint(x: 160, y: 24 + 23 * q))
                x.addLine(to: CGPoint(x: 0, y: 24 + 2 * q))
                x.clip()
                x.drawLinearGradient(v, start: .zero, end: CGPoint(x: 160, y: 0), options: [])
                x.restoreGState()
            }
        }
    }

    /// A soap bubble: every colour round its edge, and the window in it.
    func bubble() -> CGImage? {
        paint("bubble", 96, 96) { x in
            let hues: [CGFloat] = [320, 200, 170, 48, 330, 270, 190, 320], c = CGPoint(x: 48, y: 48)
            for i in 0..<72 {
                let a = CGFloat(i) / 72 * 7, j = min(6, Int(a)), f = a - CGFloat(j), p = RGB(hue: hues[j]).white(0.35), q = RGB(hue: hues[j + 1]).white(0.35)
                let mixed = RGB(p.r + (q.r - p.r) * f, p.g + (q.g - p.g) * f, p.b + (q.b - p.b) * f)
                x.setFillColor(mixed.cg())
                x.move(to: c)
                x.addArc(center: c, radius: 43, startAngle: 0.6 + CGFloat(i) / 72 * 2 * .pi, endAngle: 0.6 + (CGFloat(i) + 1.3) / 72 * 2 * .pi, clockwise: false)
                x.fillPath()
            }
            let k = RGB(0, 0, 0)
            guard let edge = Self.gradient([(0, k, 0), (0.62, k, 0.07), (0.84, k, 0.33), (0.95, k, 0.93), (1, k, 0)]) else { return }
            x.setBlendMode(.destinationIn)
            x.drawRadialGradient(edge, startCenter: c, startRadius: 0, endCenter: c, endRadius: 43, options: [.drawsAfterEndLocation])
            x.setBlendMode(.normal)
            for (px, py, rx, ry, a) in [(32, 29, 8.8, 4.4, 0.92), (66, 69, 5.6, 2.3, 0.6)] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] {
                x.saveGState()
                x.translateBy(x: px, y: py)
                x.rotate(by: -0.75)
                x.setFillColor(CGColor(gray: 1, alpha: a))
                x.fillEllipse(in: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry))
                x.restoreGState()
            }
        }
    }

    /// Jasmine: five petals, or one of them alone.
    func jasmine(whole: Bool) -> CGImage? {
        paint(whole ? "jasmine" : "petal", 96, 96) { x in
            x.translateBy(x: 48, y: 48)
            x.scaleBy(x: 0.736, y: 0.736)
            guard let g = Self.gradient([(0, RGB("#e9efcf"), 1), (0.25, RGB("#fffdf4"), 1), (0.8, RGB("#ffffff"), 1), (1, RGB("#f8dfe6"), 1)]) else { return }
            func petal() {
                let p = CGMutablePath()
                p.move(to: CGPoint(x: 0, y: -2))
                p.addCurve(to: CGPoint(x: -3, y: -54), control1: CGPoint(x: -15, y: -16), control2: CGPoint(x: -19, y: -40))
                p.addCurve(to: CGPoint(x: 0, y: -2), control1: CGPoint(x: 14, y: -46), control2: CGPoint(x: 17, y: -20))
                x.saveGState()
                x.setShadow(offset: CGSize(width: 0, height: -2), blur: 6, color: RGB("#2a1c1a").cg(0.56))
                x.setFillColor(CGColor(gray: 1, alpha: 1))
                x.addPath(p)
                x.fillPath()
                x.restoreGState()
                x.saveGState()
                x.addPath(p)
                x.clip()
                x.drawLinearGradient(g, start: CGPoint(x: 0, y: -4), end: CGPoint(x: 0, y: -52), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                x.restoreGState()
                x.setStrokeColor(RGB("#d9cfc0").cg(0.33))
                x.setLineWidth(1.2)
                x.move(to: CGPoint(x: 0, y: -8))
                x.addQuadCurve(to: CGPoint(x: -2, y: -46), control: CGPoint(x: -4, y: -26))
                x.strokePath()
            }
            guard whole else {
                x.translateBy(x: 0, y: 28)
                return petal()
            }
            for _ in 0..<5 {
                petal()
                x.rotate(by: 2 * .pi / 5)
            }
            guard let heart = Self.gradient([(0, RGB("#fff3b0"), 1), (0.6, RGB("#e8c34a"), 1), (1, RGB("#a9912e"), 1)]) else { return }
            x.addEllipse(in: CGRect(x: -6.5, y: -6.5, width: 13, height: 13))
            x.clip()
            x.drawRadialGradient(heart, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 8, options: [.drawsAfterEndLocation])
        }
    }

    // MARK: Letters

    /// A letter in the hand of the look with its own light around it, and where its ink lies. 96 points wide.
    struct Letter { let image: CGImage?; let grains: [CGPoint] }
    private var glyphs: [String: Letter] = [:]

    func outline(_ s: String) -> CGPath {
        let font = Palette.skin?.font(36) ?? .systemFont(ofSize: 36, weight: .semibold)
        let p = Skin.outline(CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: font])))
        guard !p.isEmpty else { return p }
        let b = p.boundingBoxOfPath
        // From the baseline upwards to downwards from the middle.
        var t = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 48 - b.midX, ty: 48 + b.midY)
        return p.copy(using: &t) ?? p
    }

    func letter(_ s: String) -> Letter {
        if let l = glyphs[s] { return l }
        let p = outline(s)
        let image = Self.draw(192, 192) { x in
            guard !p.isEmpty, let g = Self.gradient(self.look.fly.enumerated().map { (CGFloat($0.offset) / CGFloat(max(1, self.look.fly.count - 1)), RGB($0.element), 1) }) else { return }
            x.scaleBy(x: 2, y: 2)
            for blur: CGFloat in [30, 10] {
                x.saveGState()
                x.setShadow(offset: .zero, blur: blur, color: RGB(self.look.halo).cg(0.95))
                x.setFillColor(RGB(self.look.fly[1]).cg())
                x.addPath(p)
                x.fillPath()
                x.restoreGState()
            }
            x.addPath(p)
            x.clip()
            x.drawLinearGradient(g, start: CGPoint(x: 0, y: 32), end: CGPoint(x: 0, y: 64), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        var grains: [CGPoint] = []
        if !p.isEmpty {
            let b = p.boundingBoxOfPath
            var tries = 0
            while grains.count < 44, tries < 900 {
                tries += 1
                let q = CGPoint(x: .random(in: b.minX...b.maxX), y: .random(in: b.minY...b.maxY))
                if p.contains(q) { grains.append(CGPoint(x: q.x - 48, y: q.y - 48)) }
            }
        }
        let l = Letter(image: image, grains: grains)
        if glyphs.count > 16 { glyphs = [:] }
        glyphs[s] = l
        return l
    }

    /// The letter alone, in one colour.
    func plain(_ s: String, _ c: String) -> CGImage? {
        paint("w\(s)\(c)\(Palette.theme.id)", 192, 192) { x in
            x.scaleBy(x: 2, y: 2)
            x.setFillColor(RGB(c).cg())
            x.addPath(self.outline(s))
            x.fillPath()
        }
    }
}

// MARK: The curves of time

func clamp(_ v: CGFloat, _ a: CGFloat = 0, _ b: CGFloat = 1) -> CGFloat { min(b, max(a, v)) }
func out(_ p: CGFloat) -> CGFloat { 1 - pow(1 - clamp(p), 3) }
func inOut(_ q: CGFloat) -> CGFloat {
    let p = clamp(q)
    return p < 0.5 ? 4 * p * p * p : 1 - pow(2 - 2 * p, 3) / 2
}
func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
/// Goes a little too far and comes back.
func back(_ q: CGFloat) -> CGFloat {
    let p = clamp(q) - 1
    return 1 + 2.9 * p * p * p + 1.9 * p * p
}
func spring(_ t: CGFloat, _ ms: CGFloat, _ damp: CGFloat) -> CGFloat { exp(-t / damp) * cos(t / ms * 2 * .pi) }
func rnd(_ a: CGFloat, _ b: CGFloat) -> CGFloat { .random(in: min(a, b)...max(a, b)) }
