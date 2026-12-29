import UIKit

/// Words someone has to wait for: a point of light writes them from the right, they fall to dust, and it begins again.
/// All of it is handed to the system once and runs by itself, so the main thread is free for the work that is waited for.
final class Quill: UIView {
    private let words = CALayer(), veil = CAGradientLayer(), pen = CALayer(), sparks = CAEmitterLayer(), dust = CAEmitterLayer()
    /// Quiet ground under the words, where the look has a pattern.
    private let calm = CAGradientLayer()
    private var text: String?
    /// What stands there now: the words, their room and the look.
    private var built = ""
    private static let round = 2.1, writes = 1.15, holds = 1.55

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isHidden = true
        words.mask = veil
        veil.startPoint = CGPoint(x: 0, y: 0.5)
        veil.endPoint = CGPoint(x: 1, y: 0.5)
        veil.colors = [UIColor.clear, .black, .black].map(\.cgColor)
        calm.type = .radial
        calm.startPoint = CGPoint(x: 0.5, y: 0.5)
        calm.endPoint = CGPoint(x: 1, y: 1)
        calm.locations = [0, 0.62, 1]
        for l in [calm, words, dust, sparks, pen] { layer.addSublayer(l) }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func say(_ t: String?) {
        guard t != text else { return }
        text = t
        isHidden = t == nil
        built = ""
        if t == nil { still() } else { setNeedsLayout() }
    }

    private func still() {
        for l in [words, veil, pen, sparks, dust] { l.removeAllAnimations() }
        // Without this the last grains would hang in the air until next time.
        (sparks.birthRate, dust.birthRate) = (0, 0)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        built = ""
        if window == nil { still() } else { setNeedsLayout() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let text, window != nil, bounds.width > 40 else { return }
        let now = "\(text)|\(bounds.size)|\(Palette.theme.id)|\(Palette.night)|\(traitCollection.userInterfaceStyle.rawValue)"
        guard now != built else { return }
        built = now
        build(text)
    }

    private func build(_ text: String) {
        let size = bounds.size, scale = max(2, traitCollection.displayScale), middle = CGPoint(x: size.width / 2, y: size.height / 2)
        let colour = (Palette.skin?.text ?? Palette.text).resolvedColor(with: traitCollection), dark = Self.isLight(colour)
        let silk = Silk.colours(Palette.theme.id, dark: dark), f = UIGraphicsImageRendererFormat()
        (f.scale, f.opaque) = (scale, false)
        let picture = UIGraphicsImageRenderer(size: size, format: f).image { c in
            let ctx = c.cgContext
            if let skin = Palette.skin {
                skin.write(text, 26, at: middle, room: size.width - 16, ink: colour, kind: .tool, down: true, in: ctx)
            } else {
                var font = UIFont.systemFont(ofSize: 21, weight: .medium)
                let wide = (text as NSString).size(withAttributes: [.font: font]).width
                if wide > size.width - 16 { font = font.withSize(21 * (size.width - 16) / wide) }
                Glyph.draw(text, size: font.pointSize, font: font, center: middle.x, baseline: middle.y + font.pointSize * 0.3, color: colour, in: ctx)
            }
            // Metal: lighter above, deeper below.
            ctx.setBlendMode(.sourceIn)
            let shades = [dark ? Self.mix(colour, .white, 0.55) : colour, colour, Self.mix(colour, silk[1], 0.6)].map(\.cgColor)
            if let g = CGGradient(colorsSpace: nil, colors: shades as CFArray, locations: [0.2, 0.52, 0.85]) {
                ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
        }
        guard let image = picture.cgImage, let line = Self.line(of: image, size) else { return }

        still()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        (words.frame, words.contents, words.contentsScale) = (bounds, image, scale)
        for l in [sparks, dust] { l.frame = bounds }
        calm.isHidden = Palette.skin == nil
        calm.frame = CGRect(x: line.left - 34, y: 0, width: line.right - line.left + 68, height: size.height)
        if let sheet = Palette.skin?.sheet { calm.colors = [0.84, 0.72, 0].map { sheet.withAlphaComponent($0).cgColor } }
        guard !UIAccessibility.isReduceMotionEnabled else {
            // The words alone, and they are all there.
            veil.frame = CGRect(x: -20, y: 0, width: size.width + 40, height: size.height)
            veil.locations = [0, 0, 1]
            pen.isHidden = true
            return
        }
        let glow = dark ? Self.mix(silk[0], .white, 0.35) : silk[1]
        pen.isHidden = false
        (pen.contents, pen.contentsScale) = (Self.spot(glow, core: dark ? .white : Self.mix(silk[1], .white, 0.3), scale), scale)
        pen.bounds = CGRect(x: 0, y: 0, width: 44, height: 44)
        pen.opacity = 0
        veil.anchorPoint = CGPoint(x: 0, y: 0.5)
        veil.bounds = CGRect(x: 0, y: 0, width: size.width + 60, height: size.height)
        veil.locations = [0, NSNumber(value: Double(9 / veil.bounds.width)), 1]

        // The way of the light over the words, at rest at both ends.
        let steps = 44
        var way: [CGPoint] = [], times: [Double] = []
        for i in 0...steps {
            let t = Double(i) / Double(steps), e = t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t)
            let x = line.right + 4 - CGFloat(e) * (line.right - line.left + 8)
            way.append(CGPoint(x: x, y: line.height(at: x)))
            times.append(t * Self.writes / Self.round)
        }
        way.append(way[steps])
        times.append(1)

        run(veil, "position", way.map { NSValue(cgPoint: CGPoint(x: $0.x - 3, y: middle.y)) }, times)
        run(pen, "position", way.map { NSValue(cgPoint: $0) }, times)
        let done = Self.writes / Self.round, falls = Self.holds / Self.round
        run(pen, "opacity", [0, 1, 1, 0, 0], [0, 0.04, done - 0.03, done + 0.03, 1])
        run(words, "opacity", [1, 1, 0, 0], [0, falls, 0.97, 1])

        let dot = Self.dot(scale)
        func grain(_ c: UIColor, _ rate: Float, _ life: Float, _ size: CGFloat) -> CAEmitterCell {
            let e = CAEmitterCell()
            (e.contents, e.contentsScale, e.color) = (dot, scale, c.cgColor)
            (e.birthRate, e.lifetime, e.lifetimeRange) = (rate, life, life * 0.35)
            (e.scale, e.scaleRange, e.alphaSpeed) = (size / 6, size / 14, -1 / life)
            return e
        }
        let trail = grain(glow, 70, 0.34, 2.1)
        (trail.velocity, trail.velocityRange, trail.emissionLongitude, trail.emissionRange, trail.yAcceleration) = (34, 22, 0, 1.5, 30)
        sparks.emitterCells = [trail]
        (sparks.emitterShape, sparks.renderMode, sparks.birthRate) = (.point, dark ? .additive : .unordered, 0)
        sparks.beginTime = CACurrentMediaTime()
        run(sparks, "emitterPosition", way.map { NSValue(cgPoint: $0) }, times)
        run(sparks, "birthRate", [1, 1, 0, 0], [0, done - 0.01, done, 1])

        let much = Float(min(1400, (line.right - line.left) * 7))
        let ashes = [grain(colour, much * 0.6, 0.62, 1.5), grain(silk[1], much * 0.4, 0.7, 1.2)]
        for a in ashes { (a.velocity, a.velocityRange, a.emissionLongitude, a.emissionRange, a.yAcceleration) = (30, 24, .pi, 1.1, 58) }
        dust.emitterCells = ashes
        (dust.emitterShape, dust.birthRate) = (.rectangle, 0)
        dust.emitterPosition = CGPoint(x: (line.left + line.right) / 2, y: line.middle)
        dust.emitterSize = CGSize(width: line.right - line.left, height: size.height * 0.36)
        dust.beginTime = CACurrentMediaTime()
        run(dust, "birthRate", [0, 0, 1, 1, 0, 0], [0, falls - 0.005, falls, falls + 0.11, falls + 0.12, 1])
    }

    private func run(_ l: CALayer, _ key: String, _ values: [Any], _ times: [Double]) {
        let a = CAKeyframeAnimation(keyPath: key)
        (a.values, a.keyTimes) = (values, times.map { NSNumber(value: $0) })
        (a.duration, a.repeatCount) = (Self.round, .infinity)
        l.add(a, forKey: key)
    }

    // MARK: Where the ink is

    private struct Line {
        var left, right, middle: CGFloat
        var heights: [CGFloat]
        func height(at x: CGFloat) -> CGFloat { heights[max(0, min(heights.count - 1, Int(x)))] }
    }

    /// For every point of the width how high the writing stands there, smoothed: the light goes up and down with the letters.
    private static func line(of image: CGImage, _ size: CGSize) -> Line? {
        let w = Int(size.width), h = Int(size.height)
        guard w > 0, h > 0 else { return nil }
        var ink = [UInt8](repeating: 0, count: w * h)
        let ok = ink.withUnsafeMutableBytes { b -> Bool in
            guard let c = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        var found = [CGFloat?](repeating: nil, count: w)
        for x in 0..<w {
            var sum = 0, n = 0
            for y in 0..<h where ink[y * w + x] > 90 { (sum, n) = (sum + y, n + 1) }
            if n > 0 { found[x] = CGFloat(sum) / CGFloat(n) }
        }
        guard let left = found.firstIndex(where: { $0 != nil }), let right = found.lastIndex(where: { $0 != nil }) else { return nil }
        let all = found.compactMap { $0 }, middle = all.reduce(0, +) / CGFloat(all.count)
        var heights = [CGFloat](repeating: middle, count: w), last = middle
        for x in (0..<w).reversed() {
            last += ((found[x] ?? last) - last) * 0.22
            heights[x] = last
        }
        return Line(left: CGFloat(left), right: CGFloat(right), middle: middle, heights: heights)
    }

    // MARK: Colours

    private static func parts(_ c: UIColor) -> (CGFloat, CGFloat, CGFloat) {
        var (r, g, b, a) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b)
    }
    private static func isLight(_ c: UIColor) -> Bool {
        let p = parts(c)
        return 0.3 * p.0 + 0.59 * p.1 + 0.11 * p.2 > 0.5
    }
    private static func mix(_ a: UIColor, _ b: UIColor, _ t: CGFloat) -> UIColor {
        let (p, q) = (parts(a), parts(b))
        return UIColor(red: p.0 + (q.0 - p.0) * t, green: p.1 + (q.1 - p.1) * t, blue: p.2 + (q.2 - p.2) * t, alpha: 1)
    }

    private static func picture(_ side: CGFloat, _ scale: CGFloat, _ colours: [UIColor], _ stops: [CGFloat]) -> CGImage? {
        let f = UIGraphicsImageRendererFormat()
        (f.scale, f.opaque) = (scale, false)
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { c in
            guard let g = CGGradient(colorsSpace: nil, colors: colours.map(\.cgColor) as CFArray, locations: stops) else { return }
            let m = CGPoint(x: side / 2, y: side / 2)
            c.cgContext.drawRadialGradient(g, startCenter: m, startRadius: 0, endCenter: m, endRadius: side / 2, options: [])
        }.cgImage
    }
    private static func spot(_ glow: UIColor, core: UIColor, _ scale: CGFloat) -> CGImage? {
        picture(44, scale, [core, core.withAlphaComponent(0.95), glow.withAlphaComponent(0.55), glow.withAlphaComponent(0.16), glow.withAlphaComponent(0)], [0, 0.09, 0.2, 0.5, 1])
    }
    private static func dot(_ scale: CGFloat) -> CGImage? { picture(6, scale, [.white, .white, UIColor(white: 1, alpha: 0)], [0, 0.55, 1]) }
}
