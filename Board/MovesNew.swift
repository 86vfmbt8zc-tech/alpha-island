import UIKit

/// The moves that are made of things: steel, silk, wings, water, fire, ice, ink, smoke and gold leaf. Each thing is painted once,
/// in the way the light falls on it, and then moves as its weight would have it.
extension Motion {
    // MARK: Painting

    private func fill(_ x: CGContext, _ p: CGPath, _ s: [Stop], from a: CGPoint, to b: CGPoint) {
        guard let g = Self.gradient(s) else { return }
        x.saveGState()
        x.addPath(p)
        x.clip()
        x.drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        x.restoreGState()
    }

    private func round(_ x: CGContext, _ s: [Stop], _ c: CGPoint, _ r0: CGFloat, _ r1: CGFloat, on: Bool = false) {
        guard let g = Self.gradient(s) else { return }
        x.drawRadialGradient(g, startCenter: c, startRadius: r0, endCenter: c, endRadius: r1, options: on ? [.drawsBeforeStartLocation, .drawsAfterEndLocation] : [])
    }

    /// Only the soft shadow of a shape: the shape itself lies outside the picture.
    private func soft(_ x: CGContext, _ p: CGPath, _ blur: CGFloat, _ c: CGColor) {
        x.saveGState()
        x.setShadow(offset: CGSize(width: 2000, height: 0), blur: blur, color: c)
        x.translateBy(x: -2000, y: 0)
        x.setFillColor(CGColor(gray: 0, alpha: 1))
        x.addPath(p)
        x.fillPath()
        x.restoreGState()
    }

    private func oval(_ x: CGContext, _ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ turn: CGFloat, _ c: CGColor) {
        x.saveGState()
        x.translateBy(x: cx, y: cy)
        x.rotate(by: turn)
        x.setFillColor(c)
        x.fillEllipse(in: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry))
        x.restoreGState()
    }

    private static func points(_ p: [CGPoint]) -> CGMutablePath {
        let m = CGMutablePath()
        m.addLines(between: p)
        return m
    }

    // MARK: Steel

    /// What a typebar goes through: thrown up faster and faster, struck, thrown back a little by the paper, and home by its own weight.
    /// π is its head in the key, 0 its head on the paper.
    private static let rise: CGFloat = 78, fall: CGFloat = 230
    private static func angle(_ t: CGFloat) -> CGFloat {
        if t <= 0 { return .pi }
        if t < rise { return .pi * (1 - pow(t / rise, 2.1)) }
        let b = t - rise
        if b < 34 { return 0.16 * sin(b / 34 * .pi) }
        let q = clamp((b - 34) / fall), e = q < 0.5 ? 2 * q * q : 1 - pow(-2 * q + 2, 2) / 2
        return .pi * e - (q > 0.86 ? 0.05 * sin((q - 0.86) / 0.14 * .pi) : 0)
    }

    private static let steel: [Stop] = [(0, RGB("#fdfcf9"), 1), (0.18, RGB("#e6e3dc"), 1), (0.42, RGB("#b1ada4"), 1), (0.6, RGB("#8b877f"), 1), (0.8, RGB("#5d5a54"), 1), (1, RGB("#8f8b83"), 1)]

    /// The typebar. The letter rides on its head: it leaves the key, turns over towards the eye, strikes above the keys and falls back.
    /// Bar, head and letter are one piece and hang on one pivot, half way between the key and the paper.
    func arm(_ k: Key) {
        guard !k.letter.isEmpty else {
            if k.name == .space { sweepBar(k) } else if k.name == .enter { wide(k) } else { lamp(k) }
            return
        }
        let paper = CGPoint(x: size.width / 2 + (k.x - size.width / 2) * 0.3, y: 13), far = hypot(paper.x - k.x, paper.y - k.y), long = far / 2
        let pivot = CGPoint(x: (paper.x + k.x) / 2, y: (paper.y + k.y) / 2), way = atan2(paper.y - k.y, paper.x - k.x), end = Self.rise + 34 + Self.fall
        /// How far it stands up, how much nearer it is to the eye, and where its head is.
        func pose(_ t: CGFloat) -> (up: CGFloat, near: CGFloat, head: CGPoint, ground: CGPoint) {
            let a = Self.angle(t), z = max(0, sin(a)), reach = long * cos(a)
            let g = CGPoint(x: pivot.x + cos(way) * reach, y: pivot.y + sin(way) * reach)
            return (z, 1 + 0.42 * z, CGPoint(x: g.x, y: g.y - z * long * 0.34), g)
        }
        lamp(k, 46, 300, 0.55)
        let bar = paint("bar", 320, 20) { x in
            x.scaleBy(x: 2, y: 2)
            let p = Self.points([CGPoint(x: 0, y: 2.9), CGPoint(x: 160, y: 2.1), CGPoint(x: 160, y: 7.9), CGPoint(x: 0, y: 7.1)])
            p.closeSubpath()
            self.fill(x, p, Self.steel, from: CGPoint(x: 0, y: 2), to: CGPoint(x: 0, y: 8))
            x.setStrokeColor(RGB("#2a2824").cg(0.9))
            x.setLineWidth(0.5)
            x.addPath(p)
            x.strokePath()
            x.setStrokeColor(RGB("#282622").cg(0.55))
            x.setLineWidth(0.9)
            x.move(to: CGPoint(x: 10, y: 5.2))
            x.addLine(to: CGPoint(x: 116, y: 5.4))
            x.strokePath()
        }
        let joint = paint("joint", 30, 30) { x in
            x.scaleBy(x: 3, y: 3)
            let p = CGPath(ellipseIn: CGRect(x: 0.6, y: 0.6, width: 8.8, height: 8.8), transform: nil)
            self.fill(x, p, Self.steel, from: CGPoint(x: 0, y: 0.6), to: CGPoint(x: 0, y: 9.4))
            x.setStrokeColor(RGB("#26241f").cg())
            x.setLineWidth(0.6)
            x.addPath(p)
            x.strokePath()
            self.oval(x, 4.6, 4.4, 1.5, 1.5, 0, RGB("#4a4741").cg())
        }
        let block = CGRect(x: 4, y: 4, width: 17, height: 21), edge = CGPath(roundedRect: block, cornerWidth: 3.4, cornerHeight: 3.4, transform: nil)
        let side = paint("side", 75, 87) { x in
            x.scaleBy(x: 3, y: 3)
            x.setFillColor(RGB("#4b4842").cg())
            x.addPath(edge)
            x.fillPath()
        }
        let face = paint("face\(k.letter)", 75, 87) { x in
            x.scaleBy(x: 3, y: 3)
            self.fill(x, edge, [(0, RGB("#fffefa"), 1), (0.3, RGB("#dedad1"), 1), (0.62, RGB("#a9a59b"), 1), (1, RGB("#77736a"), 1)], from: CGPoint(x: 4, y: 4), to: CGPoint(x: 21, y: 25))
            x.setStrokeColor(RGB("#1e1c18").cg(0.65))
            x.setLineWidth(0.6)
            x.addPath(edge)
            x.strokePath()
            x.setStrokeColor(CGColor(gray: 1, alpha: 0.95))
            x.setLineWidth(1)
            x.move(to: CGPoint(x: 6.6, y: 5.3))
            x.addLine(to: CGPoint(x: 18.4, y: 5.3))
            x.strokePath()
            // The letter stands out of the steel: its lit edge, and itself.
            let p = self.outline(k.letter), b = p.boundingBoxOfPath
            guard !p.isEmpty, b.height > 0 else { return }
            let s = min(12.5 / max(b.width, 1), 14 / max(b.height, 1), 0.46)
            for (off, c) in [(0.6, CGColor(gray: 1, alpha: 0.9)), (0, RGB("#2b2925").cg())] as [(CGFloat, CGColor)] {
                x.saveGState()
                x.translateBy(x: block.midX + off, y: block.midY + off)
                x.scaleBy(x: s, y: s)
                x.translateBy(x: -b.midX, y: -b.midY)
                x.setFillColor(c)
                x.addPath(p)
                x.fillPath()
                x.restoreGState()
            }
        }
        let haze = paint("haze", 64, 64) { x in self.soft(x, CGPath(roundedRect: CGRect(x: 18, y: 14, width: 28, height: 36), cornerWidth: 7, cornerHeight: 7, transform: nil), 14, CGColor(gray: 0, alpha: 1)) }
        let n = 56
        // Its shadow: close to it while it lies in the key, far away and faint when it stands.
        run(picture(haze, 32, 32), in: .over, 0, end, n) { t in
            let p = self.sane(pose(t))
            return At(x: p.ground.x + 5 + p.up * 26, y: p.ground.y + 5 + p.up * 20, sx: 1 + p.up * 0.5, sy: 1 + p.up * 0.5, a: 0.6 - 0.36 * p.up)
        }
        func piece(_ late: CGFloat, _ a: CGFloat) {
            let ghost = late > 0
            /// A picture of where it was a moment ago is only seen while it moves fast.
            func seen(_ t: CGFloat) -> CGFloat { !ghost ? 1 : t > late && abs(Self.angle(t) - Self.angle(t - 7)) > 0.12 ? a : 0 }
            let rod = picture(bar, 160, 10)
            rod.anchorPoint = CGPoint(x: 0, y: 0.5)
            run(rod, in: .over, 0, end, n) { t in
                let p = pose(t - late), dx = p.head.x - pivot.x, dy = p.head.y - pivot.y
                return At(x: pivot.x, y: pivot.y, sx: max(0.01, hypot(dx, dy) / 160), sy: 0.86 * p.near, rot: atan2(dy, dx), a: seen(t))
            }
            if !ghost { run(picture(joint, 10, 10), in: .over, 0, end, 2) { _ in At(x: pivot.x, y: pivot.y) } }
            for (image, deep) in [(side, true), (face, false)] {
                run(picture(image, 25, 29), in: .over, 0, end, n) { t in
                    let p = pose(t - late)
                    return At(x: p.head.x, y: p.head.y + (deep ? (4.6 * p.up + 1.2) * p.near : 0), sx: p.near, sy: p.near, a: seen(t))
                }
            }
        }
        for (late, a) in [(14, 0.13), (9, 0.2), (4.5, 0.3)] as [(CGFloat, CGFloat)] { piece(late, a) }
        piece(0, 1)
        // What the blow leaves above the keys.
        let hit = Self.rise
        spot(glow(light), in: .under, hit, hit + 520, 9) { t in (paper.x, paper.y, 46 + (t - hit) * 0.12, 0.95 * pow(1 - (t - hit) / 520, 2)) }
        for i in 0..<9 {
            let a = .pi * (0.06 + 0.11 * CGFloat(i)), l = CALayer()
            l.bounds = CGRect(x: 0, y: 0, width: 7, height: 1.2)
            l.cornerRadius = 0.6
            l.backgroundColor = dust(0).cg()
            run(l, in: .over, hit, hit + 130, 5) { t in
                let q = (t - hit) / 130, r = 18.5 + q * 26
                return At(x: paper.x + cos(a) * r, y: paper.y + sin(a) * r * 0.8, sx: 1 - q * 0.9, sy: 1, rot: a, a: 0.9 * (1 - q))
            }
        }
        // The whole machine feels it.
        guard let board else { return }
        let shake = CAKeyframeAnimation(keyPath: "transform.translation.y")
        shake.values = (0...16).map { i -> NSNumber in
            let b = CGFloat(i) / 16 * 240
            return NSNumber(value: Double(2.4 * exp(-b / 50) * cos(b / 14)))
        }
        shake.duration = 0.24
        shake.beginTime = board.layer.convertTime(CACurrentMediaTime(), from: nil) + CFTimeInterval(hit / 1000)
        board.layer.add(shake, forKey: "blow")
    }

    private func sane(_ p: (up: CGFloat, near: CGFloat, head: CGPoint, ground: CGPoint)) -> (up: CGFloat, ground: CGPoint) { (p.up, p.ground) }

    // MARK: Silk

    /// A ribbon is drawn out of the key, swings once in the air and follows itself away.
    func silk(_ k: Key) {
        let n = count, side: CGFloat = k.x < size.width * 0.3 ? 1 : k.x > size.width * 0.7 ? -1 : n % 2 == 0 ? 1 : -1, ph = rnd(0, 6), life: CGFloat = 1500
        let families = pale ? [["#0a84ff", "#5e5ce6", "#e0307f"], ["#c07a10", "#d8405f", "#7a3bd0"], ["#0a8fc0", "#2267d8", "#6a3bd0"]] : [["#5ac8fa", "#7d6bff", "#ff4fa3"], ["#ffd98a", "#ff7a9a", "#b06bff"], ["#7df3ff", "#2f8dff", "#8b5bff"]]
        let c = families[n % 3].map { RGB($0) }, top = CGPoint(x: k.x + side * rnd(70, 110), y: max(-10, k.y - rnd(120, 170)))
        lamp(k, 60, 700, 0.8, c[1])
        func at(_ u: CGFloat, _ v: CGFloat, _ t: CGFloat) -> CGPoint {
            let g = out(t / 620), e = u * g, w = sin(u * 5.2 - t / 150 + ph), wide = (2 + 13 * sin(.pi * min(1, u * 1.05))) * (0.35 + 0.65 * abs(cos(u * 4.6 - t / 260 + ph)))
            let x = mix(k.x, top.x, e) + side * w * 26 * u * (1 - u * 0.35) * g + cos(u * 4 - t / 210 + ph) * 6 * u
            return CGPoint(x: x + (v - 0.5) * wide * 1.1, y: mix(k.y, top.y, pow(max(0, e), 0.9)) + w * 7 * u + (v - 0.5) * wide * 1.5)
        }
        let threads = 13, frames = 20, steps = 22
        /// These threads, at every moment.
        func paths(_ of: [CGFloat]) -> [CGPath] {
            (0...frames).map { f in
                let t = CGFloat(f) / CGFloat(frames) * life, cut = inOut((t - 520) / 900), p = CGMutablePath()
                for v in of { p.addLines(between: (0...steps).map { at(mix(cut, 1, CGFloat($0) / CGFloat(steps)), v, t) }) }
                return p
            }
        }
        func cloth(_ of: [CGFloat], _ colour: RGB, _ width: CGFloat, _ much: CGFloat) {
            let p = paths(of), l = shape(p[0], line: colour.cg(), width)
            play(l, "path", p, 0, life)
            play(l, "opacity", (0...10).map { NSNumber(value: Double(much * clamp((life - CGFloat($0) / 10 * life) / 520))) }, 0, life)
            tree(.over).addSublayer(l)
        }
        for g in 0..<4 {
            let mine = (0..<3).map { CGFloat(1 + g * 3 + $0) / CGFloat(threads - 1) }.filter { $0 < 1 }, q = CGFloat(g) / 3 * 2
            cloth(mine, q < 1 ? .between(c[0], c[1], q) : .between(c[1], c[2], q - 1), 1.15, 0.6)
        }
        cloth([0], c[0], 1.5, 1)
        cloth([1], c[2], 1.5, 1)
        cloth([0.35], pale ? c[1].white(0.6) : RGB(255, 255, 255), 1.4, 0.35)
    }

    // MARK: Wings

    /// Two butterflies leave the key and are carried off.
    func butterfly(_ k: Key) {
        let n = count % 4, c = [["#ffb02e", "#ff5a1f", "#2a1207"], ["#6fd3ff", "#2563ff", "#07123a"], ["#ff9ad5", "#c13bff", "#2a0838"], ["#ffe07a", "#e0a020", "#3a2405"]][n].map { RGB($0) }
        lamp(k, 54, 560, 0.8, c[0])
        let wing = paint("wing\(n)", 128, 192) { x in
            let up = CGMutablePath(), low = CGMutablePath(), root = CGPoint(x: 8, y: 96)
            up.move(to: root)
            up.addCurve(to: CGPoint(x: 108, y: 10), control1: CGPoint(x: 10, y: 50), control2: CGPoint(x: 48, y: 4))
            up.addCurve(to: CGPoint(x: 96, y: 84), control1: CGPoint(x: 126, y: 14), control2: CGPoint(x: 122, y: 58))
            up.addCurve(to: root, control1: CGPoint(x: 70, y: 104), control2: CGPoint(x: 30, y: 104))
            up.closeSubpath()
            low.move(to: CGPoint(x: 8, y: 98))
            low.addCurve(to: CGPoint(x: 92, y: 126), control1: CGPoint(x: 34, y: 98), control2: CGPoint(x: 78, y: 104))
            low.addCurve(to: CGPoint(x: 50, y: 178), control1: CGPoint(x: 100, y: 154), control2: CGPoint(x: 74, y: 186))
            low.addCurve(to: CGPoint(x: 8, y: 98), control1: CGPoint(x: 28, y: 170), control2: CGPoint(x: 14, y: 134))
            low.closeSubpath()
            for (p, upper) in [(low, false), (up, true)] {
                x.saveGState()
                x.setShadow(offset: CGSize(width: 0, height: -3), blur: 6, color: CGColor(gray: 0, alpha: 0.5))
                x.setFillColor(c[2].cg())
                x.addPath(p)
                x.fillPath()
                x.restoreGState()
                self.fill(x, p, upper ? [(0, c[2], 1), (0.22, c[1], 1), (0.7, c[0], 1), (0.92, c[2], 1), (1, RGB(0, 0, 0), 1)] : [(0, c[2], 1), (0.25, c[1], 1), (0.72, c[0], 1), (1, c[2], 1)],
                          from: CGPoint(x: 8, y: upper ? 96 : 98), to: upper ? CGPoint(x: 112, y: 20) : CGPoint(x: 80, y: 176))
                x.saveGState()
                x.addPath(p)
                x.clip()
                x.setStrokeColor(c[2].cg(0.75))
                x.setLineWidth(2.2)
                for i in 0..<7 {
                    let a = upper ? -1.45 + CGFloat(i) * 0.23 : 0.18 + CGFloat(i) * 0.24
                    x.move(to: root)
                    x.addQuadCurve(to: CGPoint(x: 8 + cos(a + 0.08) * 140, y: 96 + sin(a + 0.08) * 140), control: CGPoint(x: 8 + cos(a) * 60, y: 96 + sin(a) * 60))
                    x.strokePath()
                }
                x.setStrokeColor(c[2].cg(0.95))
                x.setLineWidth(9)
                x.addPath(p)
                x.strokePath()
                for i in 0..<9 {
                    let a = upper ? -1.25 + CGFloat(i) * 0.15 : 0.5 + CGFloat(i) * 0.12, r = upper ? 113 - abs(CGFloat(i) - 4) * 3.4 : 84
                    self.oval(x, 8 + cos(a) * r * 0.94, 96 + sin(a) * r, 2.3, 2.3, 0, CGColor(gray: 1, alpha: 0.95))
                }
                x.restoreGState()
            }
        }
        let body = paint("body", 24, 96) { x in
            for r in [CGRect(x: 7.6, y: 22, width: 8.8, height: 60), CGRect(x: 7.4, y: 15.4, width: 9.2, height: 9.2)] {
                self.fill(x, CGPath(ellipseIn: r, transform: nil), [(0, RGB("#1b130c"), 1), (0.4, RGB("#6b5138"), 1), (1, RGB("#120c07"), 1)], from: CGPoint(x: 6, y: 0), to: CGPoint(x: 18, y: 0))
            }
            x.setStrokeColor(RGB("#2a1d12").cg())
            x.setLineWidth(1.3)
            for s: CGFloat in [-1, 1] {
                x.move(to: CGPoint(x: 12, y: 18))
                x.addQuadCurve(to: CGPoint(x: 12 + s * 9, y: 2), control: CGPoint(x: 12 + s * 2, y: 8))
                x.strokePath()
            }
        }
        for b in 0..<2 {
            let s: CGFloat = (count + b) % 2 == 0 ? 1 : -1, z = b == 0 ? rnd(0.32, 0.4) : rnd(0.2, 0.26), t0 = CGFloat(b) * 170, l = rnd(1900, 2300), ph = rnd(0, 6), beat = rnd(58, 72)
            let x1 = s * rnd(60, 130), y1 = -rnd(-4, 16) - max(60, k.y * rnd(0.75, 1))
            func pose(_ t: CGFloat) -> At {
                let q = clamp((t - t0) / l), u = 1 - pow(1 - q, 1.6), e = max(0.001, z * back((t - t0) / 320))
                return At(x: k.x + x1 * u + 22 * sin(q * 7 + ph) * u, y: k.y + y1 * u + 9 * sin(q * 15 + ph) * q, sx: e, sy: e, rot: s * (0.35 * sin(q * 7 + ph + 1.2) + 0.25), a: clamp((l - (t - t0)) / 420))
            }
            for half: CGFloat in [-1, 1] {
                let w = picture(wing, 128, 192)
                w.anchorPoint = CGPoint(x: 0.0625, y: 0.5)
                run(w, in: .over, t0, t0 + l, 64) { t in
                    var p = pose(t)
                    let open = 0.2 + 0.8 * abs(cos((t - t0) / beat))
                    p.sx *= half * open
                    p.sy *= 1 - 0.06 * (1 - open)
                    return p
                }
            }
            run(picture(body, 24, 96), in: .over, t0, t0 + l, 32, pose)
        }
        for _ in 0..<10 {
            let a = rnd(0, 2 * .pi), l = rnd(500, 1100), x = k.x + rnd(-14, 14)
            speck(rnd(0.7, 1.6), c[0].cg(), 120, 120 + l, 10) { t in
                let b = t - 120
                return At(x: x + cos(a) * b * 0.018, y: k.y - b * 0.05 + 5 * sin(b / 120 + a), a: (1 - b / l) * (0.5 + 0.5 * sin(b / 45 + a)))
            }
        }
    }

    // MARK: Water

    /// A drop falls into the key: a crown is thrown up, and rings run out over the board, bright on the side of the light and dark behind it.
    func water(_ k: Key) {
        let lit = RGB(120, 200, 255), deep = RGB(10, 40, 90)
        lamp(k, 58, 520, 0.7, RGB(90, 190, 255))
        let ring = paint("water", 220, 220) { x in
            self.round(x, [(0, lit, 0), (0.6, lit, 0.06), (0.77, deep, 0.5), (0.835, RGB(235, 250, 255), 1), (0.865, RGB(150, 215, 255), 0.7), (0.92, deep, 0.3), (1, lit, 0)], CGPoint(x: 110, y: 110), 40, 110)
        }
        let big: CGFloat = k.name == .space || k.name == .enter ? 1.3 : 1
        for (d, far, a) in [(0, 150, 1), (150, 112, 0.75), (310, 78, 0.5)] as [(CGFloat, CGFloat, CGFloat)] {
            for (host, much) in [(Host.under, 1), (.mid, 0.55)] as [(Host, CGFloat)] {
                spot(ring, in: host, d, d + 1150, 14, flat: 0.86) { t in
                    let q = (t - d) / 1150
                    return (k.x, k.y, 9 + far * big * out(q), a * much * pow(1 - q, 1.35))
                }
            }
        }
        let drop = paint("drop", 64, 64) { x in
            x.addEllipse(in: CGRect(x: 4, y: 4, width: 56, height: 56))
            x.clip()
            self.round(x, [(0, RGB(255, 255, 255), 1), (0.25, RGB(210, 240, 255), 0.95), (0.6, RGB(90, 180, 245), 0.85), (0.9, RGB(20, 90, 180), 0.9), (1, RGB(20, 90, 180), 0.5)], CGPoint(x: 27, y: 22), 1, 38, on: true)
            self.oval(x, 23, 20, 6, 3.6, -0.7, CGColor(gray: 1, alpha: 0.95))
        }
        for i in 0..<13 {
            let a = CGFloat(i) / 13 * 2 * .pi + rnd(-0.2, 0.2), v = rnd(0.05, 0.105), up = rnd(0.13, 0.235), r = rnd(1.3, 3.6), l = rnd(480, 760)
            run(picture(drop, 2, 2), in: .over, 0, l, 14) { t in
                // It is long while it is fast, and round where it stands still.
                let speed = 0.00066 * t - up, long = 1 + abs(speed) * 2.2
                return At(x: k.x + cos(a) * (7 + v * t), y: k.y + sin(a) * (5 + v * t * 0.55) - up * t + 0.00033 * t * t, sx: r / long * 1.1, sy: r * long, rot: atan2(sin(a) * v * 0.55 + speed, cos(a) * v) - .pi / 2, a: clamp((l - t) / 140))
            }
        }
    }

    // MARK: Fire

    /// Tongues of fire lick up out of the key and break off, with embers above them.
    func flame(_ k: Key) {
        lamp(k, 84, 900, 1, RGB(255, 120, 30))
        let tongue = paint("tongue", 96, 144) { x in
            func leaf(_ s: CGFloat, _ low: CGFloat) -> CGPath {
                let p = CGMutablePath()
                p.move(to: CGPoint(x: 48, y: 6))
                p.addCurve(to: CGPoint(x: 84, y: 100), control1: CGPoint(x: 58, y: 40), control2: CGPoint(x: 88, y: 66))
                p.addCurve(to: CGPoint(x: 48, y: 136), control1: CGPoint(x: 80, y: 126), control2: CGPoint(x: 62, y: 136))
                p.addCurve(to: CGPoint(x: 12, y: 100), control1: CGPoint(x: 34, y: 136), control2: CGPoint(x: 16, y: 126))
                p.addCurve(to: CGPoint(x: 48, y: 6), control1: CGPoint(x: 8, y: 66), control2: CGPoint(x: 38, y: 40))
                p.closeSubpath()
                var t = CGAffineTransform(translationX: 48, y: 128 - low).scaledBy(x: s, y: s).translatedBy(x: -48, y: -128)
                return p.copy(using: &t) ?? p
            }
            self.soft(x, leaf(0.94, 0), 14, RGB(255, 70, 0).cg(0.75))
            self.soft(x, leaf(0.8, 3), 10, RGB(255, 128, 14).cg(0.95))
            self.soft(x, leaf(0.6, 8), 9, RGB(255, 196, 70).cg())
            self.soft(x, leaf(0.38, 12), 8, RGB(255, 246, 208).cg())
        }
        for i in 0..<13 {
            let x = CGFloat(i % 5 - 2) * 6.2 + rnd(-3, 3), t0 = i < 5 ? rnd(0, 60) : 60 + CGFloat(i - 5) * 62 + rnd(-20, 20), l = rnd(360, 560), w = rnd(0.22, 0.36) * (1 - abs(x) / 40), h = rnd(0.34, 0.56) * (1 - abs(x) / 30), ph = rnd(0, 6)
            let f = picture(tongue, 96, 144)
            f.anchorPoint = CGPoint(x: 0.5, y: 0.93)
            run(f, in: .over, t0, t0 + l, 12) { t in
                let b = t - t0, q = b / l
                return At(x: k.x + x * (1 - q * 0.5) + 4 * sin(b / 70 + ph) * q, y: k.y + 12 - q * q * 42, sx: w * (1 - 0.55 * q) * (1 + 0.12 * sin(b / 38 + ph)), sy: h * (0.55 + 0.8 * out(q * 1.6)) * (1 - 0.25 * q), rot: 0.16 * sin(b / 85 + ph) * q, a: clamp(b / 60) * pow(1 - q, 0.8))
            }
        }
        for _ in 0..<14 {
            let x = rnd(-16, 16), l = rnd(600, 1300), t0 = rnd(40, 420), v = rnd(0.05, 0.11), ph = rnd(0, 6)
            speck(rnd(0.8, 1.7), RGB(pale ? "#e0660a" : "#ffc46b").cg(), t0, t0 + l, 14) { t in
                let b = t - t0
                return At(x: k.x + x + 9 * sin(b / 170 + ph) * b / l, y: k.y - 14 - v * b, a: (1 - b / l) * (0.55 + 0.45 * sin(b / 30 + ph)))
            }
        }
    }

    // MARK: Ice

    /// A crystal of ice grows over the key; then small ones let go of it and sink.
    func frost(_ k: Key) {
        lamp(k, 66, 900, 0.8, RGB(170, 220, 255))
        let ink: [(CGFloat, CGColor)] = pale ? [(7, RGB("#3f8fe0").cg(0.25)), (3, RGB("#1f6fd0").cg(0.95)), (1, RGB("#e8f6ff").cg())] : [(7, RGB(150, 210, 255).cg(0.28)), (2.6, RGB(220, 242, 255).cg(0.95)), (1, CGColor(gray: 1, alpha: 1))]
        func crystal(_ j: Int) -> CGImage? {
            paint("ice\(j)", 192, 192) { x in
                let lengths: [CGFloat] = j == 1 ? [26, 22, 15, 20, 9] : [14, 24, 28, 16, 8], p = CGMutablePath()
                p.move(to: .zero)
                p.addLine(to: CGPoint(x: 0, y: -86))
                for i in 1...5 {
                    let y = -14 * CGFloat(i) - 4, l = lengths[i - 1]
                    for d: CGFloat in [-1, 1] {
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: d * l * 0.86, y: y - l * 0.5))
                        guard l > 18 else { continue }
                        p.move(to: CGPoint(x: d * l * 0.45, y: y - l * 0.26))
                        p.addLine(to: CGPoint(x: d * l * 0.45, y: y - l * 0.26 - 7))
                    }
                }
                x.translateBy(x: 96, y: 96)
                x.setLineCap(.round)
                for (w, c) in ink {
                    x.setStrokeColor(c)
                    x.setLineWidth(w)
                    for _ in 0..<6 {
                        x.addPath(p)
                        x.strokePath()
                        x.rotate(by: .pi / 3)
                    }
                }
            }
        }
        let a0 = rnd(0, 1)
        run(picture(crystal(count % 2), 100, 100), in: .over, 0, 1300, 16) { t in
            let s = mix(0.1, 0.62, out(t / 420))
            return At(x: k.x, y: k.y, sx: s, sy: s, rot: a0 + 0.12 * out(t / 900), a: clamp(t / 40) * (1 - inOut((t - 620) / 680)))
        }
        for i in 0..<9 {
            let a = CGFloat(i) / 9 * 2 * .pi + rnd(-0.3, 0.3), d = rnd(20, 46), z = rnd(0.05, 0.13), l = rnd(1300, 2100), t0 = rnd(180, 420), ph = rnd(0, 6), w = rnd(-0.0016, 0.0016)
            run(picture(crystal(i % 2), 100, 100), in: .over, t0, t0 + l, 22) { t in
                let b = t - t0, q = b / l, go = out(b / 500)
                return At(x: k.x + cos(a) * d * go + 9 * sin(b / 420 + ph) * q, y: k.y + sin(a) * d * 0.8 * go - 14 * go + 0.028 * b, sx: z * (0.6 + 0.4 * abs(cos(b / 300 + ph))), sy: z, rot: ph + w * b, a: clamp(b / 120) * (1 - q) * 1.6)
            }
        }
    }

    // MARK: Ink

    /// Ink with a skin on it: a pool that shines, arms thrown out of it with a bead at the end of each, and drops beyond them.
    func ink(_ k: Key) {
        let wet = RGB(look.ink[0]), light = wet.white(0.42), dark = wet.shade(0.62), life: CGFloat = 1500, sort = count % 3
        func seen(_ t: CGFloat) -> CGFloat { clamp(t / 20) * (1 - inOut((t - 700) / 800)) }
        let pool = paint("pool\(sort)", 256, 256) { x in
            x.translateBy(x: 128, y: 128)
            let turn = CGFloat(sort), base: [(CGFloat, CGFloat, CGFloat)] = [(0.2, 96, 8), (1.15, 70, 6), (1.75, 104, 9), (2.7, 78, 5), (3.35, 99, 8), (4.2, 72, 7), (4.75, 108, 7), (5.6, 82, 6)]
            let arms = base.map { a, r, b in (a + turn * 0.9, r * (1 + 0.12 * sin(a * 3 + turn)), b) }
            var all = [CGPath]()
            all.append({
                let m = Self.points((0..<60).map { i in
                    let a = CGFloat(i) / 60 * 2 * .pi, q = 52 + 4.5 * sin(a * 3 + turn) + 3 * sin(a * 5 + turn * 2)
                    return CGPoint(x: cos(a) * q, y: sin(a) * q)
                })
                m.closeSubpath()
                return m
            }())
            for (a, r, b) in arms {
                let dx = cos(a), dy = sin(a), nx = -dy, ny = dx, end = r - b, m = CGMutablePath()
                func at(_ d: CGFloat, _ w: CGFloat) -> CGPoint { CGPoint(x: dx * d + nx * w, y: dy * d + ny * w) }
                m.move(to: at(40, 17))
                m.addQuadCurve(to: at(end, b * 0.42), control: at(56, 4.5))
                m.addLine(to: at(end, -b * 0.42))
                m.addQuadCurve(to: at(40, -17), control: at(56, -4.5))
                m.closeSubpath()
                all.append(m)
                var t = CGAffineTransform(translationX: dx * r, y: dy * r).rotated(by: a)
                all.append(CGPath(ellipseIn: CGRect(x: -b * 1.25, y: -b, width: 2.5 * b, height: 2 * b), transform: &t))
            }
            x.saveGState()
            x.setShadow(offset: CGSize(width: 0, height: -5), blur: 9, color: CGColor(gray: 0, alpha: 0.6))
            // As one thing, or every part would throw its shadow on the others.
            x.beginTransparencyLayer(auxiliaryInfo: nil)
            x.setFillColor(wet.cg())
            for p in all {
                x.addPath(p)
                x.fillPath()
            }
            x.endTransparencyLayer()
            x.restoreGState()
            for p in all {
                x.saveGState()
                x.addPath(p)
                x.clip()
                self.round(x, [(0, light, 1), (0.3, .between(light, wet, 0.7), 1), (0.6, wet, 1), (1, dark, 1)], CGPoint(x: -16, y: -22), 4, 112, on: true)
                x.restoreGState()
            }
            for (a, r, b) in arms { self.oval(x, cos(a) * r - b * 0.35, sin(a) * r - b * 0.4, b * 0.34, b * 0.2, -0.6, CGColor(gray: 1, alpha: 0.6)) }
            for (cx, cy, rx, ry, turn, a) in [(-19, -25, 19, 6.5, -0.55, 0.9), (13, -33, 5.5, 2.8, -0.1, 0.65), (6, 30, 26, 5, -0.12, 0.16)] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] {
                x.saveGState()
                x.translateBy(x: cx, y: cy)
                x.rotate(by: turn)
                x.scaleBy(x: 1, y: ry / rx)
                let w = RGB(255, 255, 255)
                self.round(x, [(0, w, a), (0.65, w, a * 0.75), (1, w, 0)], .zero, 0, rx)
                x.restoreGState()
            }
        }
        let r0 = rnd(0, 6)
        run(picture(pool, 100, 100), in: .mid, 0, life, 40) { t in
            let e = max(0.01, t < 150 ? back(t / 150) * 0.62 : 0.62 * (1 + 0.03 * exp(-(t - 150) / 120) * sin(t / 26)))
            return At(x: k.x, y: k.y, sx: e * (1 + 0.05 * sin(t / 40) * exp(-t / 180)), sy: e, rot: r0, a: seen(t))
        }
        let bead = paint("bead", 48, 48) { x in
            x.addEllipse(in: CGRect(x: 4, y: 4, width: 40, height: 40))
            x.clip()
            self.round(x, [(0, light, 1), (0.35, wet, 1), (1, dark, 1)], CGPoint(x: 19, y: 17), 1, 24, on: true)
            self.oval(x, 17, 15, 4.4, 2.6, -0.6, CGColor(gray: 1, alpha: 0.9))
        }
        for _ in 0..<14 {
            let a = rnd(0, 2 * .pi), d = rnd(26, 62), r = rnd(1.1, 4.2), l = rnd(110, 240)
            run(picture(bead, 2, 2), in: .mid, 0, life, 30) { t in
                let v = out(t / l), long = 1 + 1.8 * (1 - v)
                return At(x: k.x + cos(a) * d * v, y: k.y + sin(a) * d * v + (t < l ? -9 * sin(.pi * t / l) : 0), sx: r * long, sy: r / sqrt(long), rot: a, a: seen(t))
            }
        }
        guard !k.letter.isEmpty else { return }
        run(picture(plain(k.letter, look.ink[2]), 96, 96), in: .over, 0, 1300, 14) { t in At(x: k.x, y: k.y, sx: 0.7, sy: 0.7, a: clamp(t / 70) * (1 - clamp((t - 620) / 680))) }
    }

    // MARK: Smoke

    /// Incense: it leaves the key as a thread, and winds itself into curls as it climbs.
    func smoke(_ k: Key) {
        let s: CGFloat = count % 2 == 0 ? 1 : -1, ph = rnd(0, 6), life: CGFloat = 2300, threads = 10, frames = 22, steps = 11, c = RGB(look.smoke).cg()
        lamp(k, 46, 700, 0.9, RGB(255, 150, 70))
        func at(_ o: CGFloat, _ u: CGFloat, _ t: CGFloat) -> CGPoint {
            let age = u * min(t, 1500), z = age / 1500, w = 30 * pow(max(0, z), 1.25), th = age / 235 - t / 330 + ph
            let x = (sin(th) * 0.8 + sin(th * 0.47 + 1) * 0.5) * w, open = 0.9 + w * 0.62 * (0.35 + 0.65 * abs(sin(th * 0.62 + o * 0.5)))
            return CGPoint(x: k.x + s * x + o * open, y: k.y - 7 - age * (0.098 + 0.012 * sin(ph)) + o * w * 0.28 * cos(th))
        }
        // The higher, the thinner.
        for (a, b, much) in [(0, 0.34, 0.5), (0.31, 0.68, 0.32), (0.65, 1, 0.16)] as [(CGFloat, CGFloat, CGFloat)] {
            for half in 0..<2 {
                let p = (0...frames).map { f -> CGPath in
                    let t = CGFloat(f) / CGFloat(frames) * life, m = CGMutablePath()
                    for j in stride(from: half, to: threads, by: 2) {
                        let o = (CGFloat(j) / CGFloat(threads - 1) - 0.5) * 2
                        m.addLines(between: (0...steps).map { at(o, a + (b - a) * CGFloat($0) / CGFloat(steps), t) })
                    }
                    return m
                }
                let l = shape(p[0], line: c, 1)
                play(l, "path", p, 0, life)
                play(l, "opacity", (0...16).map { i -> NSNumber in
                    let t = CGFloat(i) / 16 * life
                    return NSNumber(value: Double(much * clamp(t / 140) * pow(clamp((life - t) / 1100), 1.3)))
                }, 0, life)
                tree(.over).addSublayer(l)
            }
        }
        spot(glow(RGB(255, 190, 90)), in: .over, 0, 1300, 20) { t in (k.x, k.y - 4, 13, (1 - t / 1300) * (0.75 + 0.25 * sin(t / 60))) }
    }

    // MARK: Gold leaf

    /// Leaves of gold, thrown up: crumpled, bright on one side and dull on the other, with a flash whenever one faces the light.
    func foil(_ k: Key) {
        lamp(k, 62, 420, 0.9)
        let f = look.foil.map { RGB($0) }, bright = f[2].white(0.45)
        func leaf(_ j: Int, _ backside: Bool) -> CGImage? {
            paint("leaf\(j)\(backside)", 96, 96) { x in
                x.translateBy(x: 48, y: 48)
                let p = Self.points((0..<9).map { i in
                    let a = CGFloat(i) / 9 * 2 * .pi
                    return CGPoint(x: cos(a) * (24 + 18 * CGFloat((i * 7 + j * 5) % 4) / 3), y: sin(a) * (18 + 16 * CGFloat((i * 5 + j * 3) % 4) / 3))
                })
                p.closeSubpath()
                self.fill(x, p, backside ? [(0, f[0], 1), (0.5, .between(f[0], f[1], 0.65), 1), (1, f[0].shade(0.85), 1)] : [(0, f[2], 1), (0.22, f[1], 1), (0.45, bright, 1), (0.62, f[1].shade(0.92), 1), (0.85, f[2], 1), (1, f[0], 1)],
                          from: CGPoint(x: -34, y: -30), to: CGPoint(x: 34, y: 30))
                x.addPath(p)
                x.clip()
                x.setStrokeColor(backside ? f[0].shade(0.6).cg(0.5) : bright.cg(0.8))
                x.setLineWidth(1.6)
                for i in 0..<5 {
                    x.move(to: CGPoint(x: -40, y: -26 + CGFloat(i * 13 + j * 3)))
                    x.addLine(to: CGPoint(x: 40, y: -34 + CGFloat(i * 17 - j * 4)))
                    x.strokePath()
                }
            }
        }
        let flash = glow(bright)
        for i in 0..<(k.name == .enter ? 20 : 13) {
            let x0 = k.x + rnd(-0.4, 0.4) * k.w, vx = rnd(-0.1, 0.1), vy = rnd(0.2, 0.4), w = rnd(0.0065, 0.014) * (Bool.random() ? -1 : 1), r = rnd(-0.003, 0.003), ph = rnd(0, 6), sw = rnd(6, 18), z = rnd(0.13, 0.26), l = rnd(1200, 1900), n = 40
            func at(_ t: CGFloat) -> CGPoint {
                CGPoint(x: x0 + vx * 430 * (1 - exp(-t / 430)) + sw * sin(t / 235 + ph) * t / l, y: k.y - 8 - vy * 330 * (1 - exp(-t / 330)) + 0.052 * max(0, t - 120))
            }
            for behind in [false, true] {
                run(picture(leaf(i % 3, behind), 96, 96), in: .over, 0, l, n) { t in
                    let c = cos(t * w + ph)
                    return At(x: at(t).x, y: at(t).y, sx: z, sy: max(0.02, abs(c)) * z, rot: r * t + ph, a: (c > 0) != behind ? min(1, (1 - t / l) * 3) : 0)
                }
            }
            if i % 2 == 0 {
                spot(flash, in: .over, 0, l, n, flat: 0.35) { t in (at(t).x, at(t).y, 11, abs(cos(t * w + ph)) > 0.965 ? (1 - t / l) * 0.95 : 0) }
            }
        }
    }
}
