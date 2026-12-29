import CoreText
import UIKit

/// Letters that fall to sand: the one that has just been deleted, and all of them while the space bar moves the cursor.
/// The grains are drawn by hand, picture by picture, only as long as there are any.
@MainActor
final class Sand: UIView {
    private struct Grain {
        var x: CGFloat, y: CGFloat
        /// Where it belongs in its letter, for those that fly back.
        var home = CGPoint.zero
        var vx: CGFloat = 0, vy: CGFloat = 0
        var size: CGFloat, tone: Int
        var wait: CGFloat, life: CGFloat, age: CGFloat = 0, phase: CGFloat
        var returns = false
        /// The deleted letter it belongs to.
        var owner = 0
    }
    /// A deleted letter, before it has gone altogether.
    private struct Ghost { var id: Int; var image: CGImage; var at: CGPoint; var size: CGSize; var age: CGFloat = 0 }
    /// From when on, and for how long, a deleted letter falls apart.
    private static let stands: CGFloat = 0.13, breaks: CGFloat = 0.26

    private var grains: [Grain] = []
    private var ghosts: [Ghost] = [], count = 0
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    /// The light under the finger on the space bar.
    private var finger: CGPoint?
    private var glows = false, glow: CGFloat = 0
    private var tones: [CGColor] = [], back = UIColor.black, lamp: CGGradient?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        isUserInteractionEnabled = false
        isHidden = true
        // Sand needs no sharper picture, and a keyboard has little memory.
        contentScaleFactor = 2
        layer.contentsFormat = .RGBA8Uint
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// The colours of the letters, and sand of the same light.
    private func dress() {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        Palette.ink.resolvedColor(with: traitCollection).getRed(&r, green: &g, blue: &b, alpha: &a)
        let pale = 0.3 * r + 0.59 * g + 0.11 * b > 0.5, sand: [CGFloat] = pale ? [0.80, 0.60, 0.33] : [0.62, 0.43, 0.20]
        tones = ([0, 0.45, 1] as [CGFloat]).map { k in
            CGColor(red: r + (sand[0] - r) * k, green: g + (sand[1] - g) * k, blue: b + (sand[2] - b) * k, alpha: 1)
        }
        back = pale ? UIColor(red: 0.05, green: 0.04, blue: 0.03, alpha: 1) : UIColor(red: 0.98, green: 0.97, blue: 0.95, alpha: 1)
        let light = CGColor(red: 1, green: 0.84, blue: 0.59, alpha: 0.55), none = CGColor(red: 1, green: 0.84, blue: 0.59, alpha: 0)
        lamp = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [light, none] as CFArray, locations: [0, 1])
    }

    private var tone: Int { let k = CGFloat.random(in: 0...1); return k < 0.45 ? 0 : k < 0.8 ? 1 : 2 }

    // MARK: What happens

    /// A letter, or a word, has been deleted: it stands there for a moment and falls apart from its right side to its left.
    func crumble(_ s: String, at p: CGPoint) {
        guard !UIAccessibility.isReduceMotionEnabled, !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if link == nil { dress() }
        let text = NSAttributedString(string: s, attributes: [.font: Palette.font(s.count > 1 ? 34 : 52, .semibold), .foregroundColor: UIColor(cgColor: tones[0])])
        let full = text.size(), fit = min(1, 150 / max(1, full.width)), w = Int(ceil(full.width * fit)) + 8, h = Int(ceil(full.height * fit)) + 8
        guard w > 8, w < 400, h < 200, let (image, points) = Self.stamp(w, h, scale: 2, most: grains.count > 500 ? 90 : 240, {
            $0.translateBy(x: 4, y: 4)
            $0.scaleBy(x: fit, y: fit)
            text.draw(at: .zero)
        }) else { return }
        // Whoever deletes one after the other sees each letter go as the next one comes.
        for g in ghosts { for i in grains.indices where grains[i].owner == g.id && grains[i].wait > 0.05 { grains[i].wait = .random(in: 0...0.05) } }
        let size = CGSize(width: w, height: h)
        let corner = CGPoint(x: min(p.x - size.width / 2, bounds.width - size.width - 6), y: p.y - size.height / 2)
        count += 1
        ghosts = [Ghost(id: count, image: image, at: corner, size: size)]
        for q in points {
            var g = grain(CGPoint(x: corner.x + q.x, y: corner.y + q.y), wait: Self.stands + (1 - q.x / size.width) * Self.breaks + .random(in: 0...0.05))
            g.vx -= 70 * .random(in: 0.4...1.2)
            g.owner = count
            grains.append(g)
        }
        start()
    }

    private func grain(_ p: CGPoint, wait: CGFloat) -> Grain {
        Grain(x: p.x, y: p.y, vx: .random(in: -14...14), vy: .random(in: -46...6), size: .random(in: 0.8...1.9), tone: tone,
              wait: wait, life: .random(in: 0.55...1.05), phase: .random(in: 0...9))
    }

    /// The letter of a key falls.
    func fall(_ ink: [CGPoint]) {
        if link == nil { dress() }
        for p in ink { grains.append(grain(p, wait: .random(in: 0...0.09))) }
        start()
    }

    /// It comes back out of the sand, in no more than `Sand.back` seconds.
    func gather(_ ink: [CGPoint]) {
        if link == nil { dress() }
        for p in ink {
            var g = grain(CGPoint(x: p.x + .random(in: -60...60), y: p.y + .random(in: 30...120)), wait: .random(in: 0...0.08))
            (g.home, g.life, g.returns) = (p, .random(in: 0.24...0.32), true)
            grains.append(g)
        }
        start()
    }
    static let back: TimeInterval = 0.34

    /// Where the finger is that moves the cursor; nil when it has gone. It trails a little sand.
    func follow(_ p: CGPoint?) {
        glows = p != nil
        guard let p else { return }
        if link == nil { dress() }
        if let q = finger {
            for _ in 0..<min(4, Int(abs(p.x - q.x) * 0.7)) {
                var g = grain(CGPoint(x: p.x + .random(in: -9...9), y: p.y + .random(in: -6...6)), wait: 0)
                g.life *= 0.65
                grains.append(g)
            }
        }
        finger = p
        start()
    }

    /// Everything at once, when the keyboard goes.
    func rest() {
        (grains, ghosts, finger, glows, glow) = ([], [], nil, false, 0)
        stop()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { rest() }
    }

    // MARK: The clock

    private func start() {
        guard link == nil else { return }
        isHidden = false
        last = CACurrentMediaTime()
        link = CADisplayLink(target: Beat(self), selector: #selector(Beat.tick(_:)))
        link?.add(to: .main, forMode: .common)
    }

    private func stop() {
        link?.invalidate()
        link = nil
        isHidden = true
        layer.contents = nil
    }

    /// The link holds on to its target, and must not hold on to the view.
    private final class Beat: NSObject {
        weak var sand: Sand?
        init(_ s: Sand) { sand = s }
        @objc func tick(_ l: CADisplayLink) {
            MainActor.assumeIsolated { if let sand { sand.step() } else { l.invalidate() } }
        }
    }

    private func step() {
        let now = CACurrentMediaTime(), dt = min(0.034, CGFloat(now - last))
        last = now
        let drag = exp(-2.1 * dt), sink = exp(-0.7 * dt)
        for i in grains.indices {
            if grains[i].wait > 0 { grains[i].wait -= dt; continue }
            grains[i].age += dt
            if grains[i].returns { continue }
            grains[i].vy = (grains[i].vy + 560 * dt) * sink
            grains[i].vx = (grains[i].vx + sin(grains[i].phase + grains[i].age * 9) * 70 * dt) * drag
            grains[i].x += grains[i].vx * dt
            grains[i].y += grains[i].vy * dt
        }
        grains.removeAll { $0.age >= $0.life }
        for i in ghosts.indices { ghosts[i].age += dt }
        ghosts.removeAll { $0.age > 0.65 }
        glow = max(0, min(1, glow + (glows ? 1 : -1) * dt / 0.2))
        if glow == 0, !glows { finger = nil }
        if grains.isEmpty, ghosts.isEmpty, finger == nil { return stop() }
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let x = UIGraphicsGetCurrentContext(), !tones.isEmpty else { return }
        if let finger, let lamp, glow > 0 {
            x.saveGState()
            x.setAlpha(glow)
            x.drawRadialGradient(lamp, startCenter: finger, startRadius: 0, endCenter: finger, endRadius: 46, options: [])
            x.restoreGState()
        }
        for g in ghosts { draw(g, in: x) }
        for g in grains {
            var at = CGPoint(x: g.x, y: g.y), a: CGFloat = 1
            // Until it moves, the letter itself stands there.
            guard g.wait <= 0 else { continue }
            if g.returns {
                let q = out(g.age / g.life)
                at = CGPoint(x: g.x + (g.home.x - g.x) * q + sin(q * .pi) * 10 * sin(g.phase), y: g.y + (g.home.y - g.y) * q)
                a = min(1, g.age / 0.1)
            } else {
                a = min(1, (g.life - g.age) / 0.28)
            }
            x.setFillColor(tones[g.tone])
            x.setAlpha(a)
            x.fill(CGRect(x: at.x - g.size / 2, y: at.y - g.size / 2, width: g.size, height: g.size))
        }
        x.setAlpha(1)
    }

    private func draw(_ g: Ghost, in x: CGContext) {
        let mid = CGPoint(x: g.at.x + g.size.width / 2, y: g.at.y + g.size.height / 2)
        // A little night, or day, behind it, so that it can be read over the keys.
        let shade = min(1, g.age / 0.08) * (1 - min(1, max(0, (g.age - 0.3) / 0.35)))
        let veil = [back.withAlphaComponent(0.86).cgColor, back.withAlphaComponent(0.7).cgColor, back.withAlphaComponent(0).cgColor] as CFArray
        if shade > 0, let c = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: veil, locations: [0, 0.6, 1]) {
            x.saveGState()
            x.setAlpha(shade)
            x.translateBy(x: mid.x, y: mid.y)
            x.scaleBy(x: max(1, g.size.width / 60), y: 1)
            x.drawRadialGradient(c, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 50, options: [])
            x.restoreGState()
        }
        let gone = min(1, max(0, (g.age - Self.stands) / Self.breaks)), rise = out(g.age / Self.stands), s = 0.6 + 0.4 * rise
        guard gone < 1 else { return }
        x.saveGState()
        x.clip(to: CGRect(x: g.at.x - 30, y: g.at.y - 30, width: 30 + g.size.width * (1 - gone) + (gone == 0 ? 30 : 0), height: g.size.height + 60))
        x.setAlpha(min(1, g.age / 0.06))
        x.translateBy(x: mid.x, y: mid.y + (1 - rise) * 26)
        x.scaleBy(x: s, y: -s)
        x.draw(g.image, in: CGRect(x: -g.size.width / 2, y: -g.size.height / 2, width: g.size.width, height: g.size.height))
        x.restoreGState()
    }

    // MARK: Out of ink

    /// Draws something small and says where its ink lies, in points.
    static func stamp(_ w: Int, _ h: Int, scale: Int, most: Int, _ paint: (CGContext) -> Void) -> (CGImage, [CGPoint])? {
        let pw = w * scale, ph = h * scale
        guard pw > 0, ph > 0, let x = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: pw * 4, space: CGColorSpaceCreateDeviceRGB(),
                                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        x.translateBy(x: 0, y: CGFloat(ph))
        x.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
        UIGraphicsPushContext(x)
        paint(x)
        UIGraphicsPopContext()
        x.flush()
        guard let px = x.data?.assumingMemoryBound(to: UInt8.self), let image = x.makeImage() else { return nil }
        var points: [CGPoint] = []
        for y in 0..<ph {
            for i in 0..<pw where px[(y * pw + i) * 4 + 3] > 100 {
                points.append(CGPoint(x: (CGFloat(i) + 0.5) / CGFloat(scale), y: (CGFloat(y) + 0.5) / CGFloat(scale)))
            }
        }
        withExtendedLifetime(x) {}
        if points.count > most {
            points.shuffle()
            points.removeLast(points.count - most)
        }
        return (image, points)
    }
}

/// The text round the cursor, large and still over the empty keys: the finger hides nothing, and the app may be far away.
@MainActor
final class Loupe: UIView {
    private var line: CTLine?, wanted: CGFloat = 0, shown: CGFloat = 0
    private var link: CADisplayLink?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        isUserInteractionEnabled = false
        alpha = 0
        contentScaleFactor = 2
        layer.contentsFormat = .RGBA8Uint
        layer.cornerRadius = 22
        layer.masksToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// The cursor stands still in the middle, and the text slides under it.
    func show(_ l: CTLine, at x: CGFloat) {
        if l !== line { shown = x }
        (line, wanted) = (l, x)
        setNeedsDisplay()
        guard link == nil else { return }
        link = CADisplayLink(target: Beat(self), selector: #selector(Beat.tick(_:)))
        link?.add(to: .main, forMode: .common)
        UIView.animate(withDuration: 0.2, delay: 0.12) { self.alpha = 1 }
    }

    func leave() {
        link?.invalidate()
        link = nil
        UIView.animate(withDuration: 0.18, animations: { self.alpha = 0 }) { _ in self.removeFromSuperview() }
    }

    private final class Beat: NSObject {
        weak var loupe: Loupe?
        init(_ l: Loupe) { loupe = l }
        @objc func tick(_ l: CADisplayLink) {
            MainActor.assumeIsolated { if let loupe { loupe.step() } else { l.invalidate() } }
        }
    }

    private func step() {
        guard abs(shown - wanted) > 0.2 else { return }
        shown += (wanted - shown) * 0.4
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let x = UIGraphicsGetCurrentContext(), let line else { return }
        // Solid: the words must not mix with the keys behind them.
        let plain: CGFloat = traitCollection.userInterfaceStyle == .dark ? 0.13 : 1
        let ground = Palette.theme.key.map { k -> UIColor in
            let m = Palette.theme.isDark ? 0.62 : 1
            return UIColor(red: k[0] * m, green: k[1] * m, blue: k[2] * m, alpha: 0.97)
        } ?? UIColor(white: plain, alpha: 0.97)
        ground.setFill()
        x.fill(bounds)
        x.saveGState()
        x.translateBy(x: bounds.midX - shown, y: bounds.midY + Steer.size * 0.34)
        x.scaleBy(x: 1, y: -1)
        x.textMatrix = .identity
        x.textPosition = .zero
        x.setFillColor(Palette.ink.resolvedColor(with: traitCollection).cgColor)
        CTLineDraw(line, x)
        x.restoreGState()
        let blue = UIColor.systemBlue.resolvedColor(with: traitCollection)
        x.setShadow(offset: .zero, blur: 9, color: blue.cgColor)
        blue.setFill()
        UIBezierPath(roundedRect: CGRect(x: bounds.midX - 1.4, y: bounds.midY - 25, width: 2.8, height: 50), cornerRadius: 1.4).fill()
    }
}
