import UIKit

/// The ways for a key to answer. Drawn first on a page to try them on, and brought here with the same measures and times.
enum Move: String, CaseIterable, Identifiable {
    case colours, keys, aurora, prism, neon, light, galaxy, fire, bolt, fly, thread, foil, star, jasmine, bubbles, sparks, smoke, wave, jelly, ink, arm

    var id: String { rawValue }
    /// Another one each time the keyboard opens.
    static let any = "any"

    var name: String {
        switch self {
        case .colours: "ألوان"
        case .keys: "أضواء"
        case .aurora: "شفق"
        case .prism: "أشعة"
        case .neon: "نيون"
        case .light: "ضوء"
        case .galaxy: "مجرة"
        case .fire: "ألعاب نارية"
        case .bolt: "برق"
        case .fly: "حرف طائر"
        case .thread: "خيط الذهب"
        case .foil: "ورق ذهب"
        case .star: "نجمة"
        case .jasmine: "ياسمين"
        case .bubbles: "فقاعات"
        case .sparks: "شرر"
        case .smoke: "بخور"
        case .wave: "موجة"
        case .jelly: "ارتداد"
        case .ink: "حبر"
        case .arm: "ذراع الآلة"
        }
    }

    /// How long one lasts, in milliseconds.
    var life: CGFloat {
        switch self {
        case .colours: 2300
        case .keys: 1900
        case .aurora: 2900
        case .prism: 1500
        case .neon: 1500
        case .light: 1100
        case .galaxy: 2200
        case .fire: 2050
        case .bolt: 760
        case .fly: 1900
        case .thread: 1150
        case .foil: 1700
        case .star: 1050
        case .jasmine: 2900
        case .bubbles: 2500
        case .sparks: 1250
        case .smoke: 1900
        case .wave: 1300
        case .jelly: 900
        case .ink: 1400
        case .arm: 900
        }
    }

    /// How many may be on the board together.
    var most: Int {
        switch self {
        case .keys, .aurora: 4
        case .colours, .prism, .galaxy: 6
        default: 8
        }
    }

    /// Only soft light under the keys, no line that has to be sharp.
    var isSoft: Bool { self != .neon }

    /// One that is not the one before.
    static func another(than last: String) -> Move { allCases.filter { $0.rawValue != last }.randomElement() ?? .colours }
}

extension Motion {
    func play(_ m: Move, _ k: Key) {
        switch m {
        case .colours: colours(k)
        case .keys: lamps(k)
        case .aurora: aurora(k)
        case .prism: prism(k)
        case .neon: neon(k)
        case .light: ringOfLight(k)
        case .galaxy: galaxy(k)
        case .fire: fire(k)
        case .bolt: bolt(k)
        case .fly: fly(k)
        case .thread: thread(k)
        case .foil: foil(k)
        case .star: star(k)
        case .jasmine: jasmine(k)
        case .bubbles: bubbles(k)
        case .sparks: sparks(k)
        case .smoke: smoke(k)
        case .wave: wave(k)
        case .jelly: jelly(k)
        case .ink: ink(k)
        case .arm: arm(k)
        }
    }

    private var turn: CGFloat { CGFloat(count) }
    private func dust(_ i: Int) -> RGB { RGB(look.dust[i]) }

    // MARK: Light and colour

    /// Every key opens another spectrum: rings that run into each other, a slow cloud that stays, rims and letters that catch it, and dust
    /// on the crest. The delete key takes its colours back in.
    private func colours(_ k: Key) {
        let h = turn * 137.5 + rnd(-10, 10), inwards = k.name == .delete, big: CGFloat = k.name == .enter || k.name == .space ? 1.3 : 1
        for i in 0..<3 {
            let c = hue(h + CGFloat(i) * 64), a0 = rnd(0, 2 * .pi), v = rnd(0.5, 1) * (i % 2 == 0 ? -1 : 1)
            spot(glow(c), in: .under, 0, 2300, 12, wide: 1.25, flat: 0.85) { t in
                let e = pow(1 - t / 2300, 1.5) * clamp(t / 120), u = a0 + v * t / 900
                return (k.x + cos(u) * 34, k.y + sin(u) * 20, 96 * big * (0.7 + 0.3 * out(t / 600)), 0.42 * e)
            }
        }
        spot(glow(hue(h)), in: .under, 0, 1500, 6, wide: k.w > 60 ? k.w / 44 : 1) { t in (k.x, k.y, 56, pow(1 - t / 1500, 1.6)) }
        func size(_ far: CGFloat, _ q: CGFloat) -> CGFloat { inwards ? 12 + far * (1 - inOut(q)) : 14 + far * (1 - pow(1 - q, 2.5)) }
        func strength(_ a: CGFloat, _ q: CGFloat) -> CGFloat { inwards ? pow(max(0, sin(q * .pi)), 0.8) * a : pow(1 - q, 1.3) * a }
        for (i, r) in ([(0, 250, 1), (130, 214, 0.86), (270, 176, 0.7)] as [(CGFloat, CGFloat, CGFloat)]).enumerated() {
            let image = band(h + CGFloat(i) * 58), far = r.1 * big
            spot(image, in: .under, r.0, r.0 + 1250, 14) { t in
                let q = (t - r.0) / 1250
                return (k.x, k.y, size(far, q), strength(r.2, q))
            }
            if i < 2 {
                spot(image, in: .mid, r.0, r.0 + 1250, 14) { t in
                    let q = (t - r.0) / 1250
                    return (k.x, k.y, size(far, q), strength(r.2, q) * (self.pale ? 0.16 : 0.2))
                }
            }
            spot(image, in: .glint, r.0, r.0 + 1250, 14) { t in
                let q = (t - r.0) / 1250
                return (k.x, k.y, size(far, q), strength(r.2, q) * 1.25)
            }
        }
        for i in 0..<16 {
            let a = (CGFloat(i) + rnd(-0.4, 0.4)) * 2 * .pi / 16, o = rnd(0.93, 1.05), ph = rnd(0, 2 * .pi)
            speck(rnd(0.7, 1.7), hue(h + rnd(-20, 60)).white(0.55).cg(), 0, 1250, 16) { t in
                let q = t / 1250, d = size(250 * big, q) * 0.845 * o
                return At(x: k.x + cos(a) * d, y: k.y + sin(a) * d, a: strength(1, q) * (0.45 + 0.55 * sin(t / 52 + ph)))
            }
        }
    }

    /// The lamp under each key wakes as the wave reaches it, and goes to sleep in another colour.
    private func lamps(_ k: Key) {
        let h = turn * 67 + rnd(0, 20)
        for o in keys?.places ?? [] {
            let d = hypot(o.x - k.x, o.y - k.y)
            guard d < 270 else { continue }
            let c = hue(h + d * 0.95), t0 = d * 2.6, l = 900 - d * 1.2, a = exp(-d / 190)
            func strength(_ t: CGFloat) -> CGFloat { out((t - t0) / 90) * pow(max(0, 1 - (t - t0) / l), 1.5) * a }
            spot(glow(c), in: .under, t0, t0 + l, 8, wide: o.w / o.h * 0.98 + 0.08) { t in (o.x, o.y, 37, strength(t) * 1.15) }
            spot(glow(c), in: .mid, t0, t0 + l, 8, wide: o.w / o.h) { t in (o.x, o.y, 26, strength(t) * 0.26) }
            let r = CALayer()
            r.bounds = CGRect(x: 0, y: 0, width: o.w + 6, height: o.h + 11)
            r.backgroundColor = c.white(0.12).cg()
            run(r, in: .glint, t0, t0 + l, 8) { t in At(x: o.x, y: o.y, a: strength(t) * 1.5) }
        }
    }

    /// Northern lights: curtains that open from the key, climb behind the board and sway.
    private func aurora(_ k: Key) {
        let h: CGFloat = [150, 168, 285, 196, 320][count % 5]
        lamp(k, 52, 700, 0.8, hue(150))
        for j in 0..<10 {
            let o = (CGFloat(j) - 4.5) / 4.5, x0 = o * 150 + rnd(-9, 9), w = rnd(50, 90), tall = (k.y + 44) * rnd(0.72, 1.12), ph = rnd(0, 2 * .pi)
            let l = rnd(1900, 2700), d = abs(o) * 330, v = rnd(280, 460), image = curtain(h + o * 34 + rnd(-8, 8), h > 250 ? -70 : 95)
            for (host, much) in [(Host.under, 0.95), (.mid, pale ? 0.14 : 0.2), (.glint, 1.2)] as [(Host, CGFloat)] {
                run(picture(image, 100, 100), in: host, d, min(2900, d + l), 18) { t in
                    let b = t - d, q = b / l, high = tall * (0.35 + 0.65 * out(b / 700))
                    let a = inOut(b / 320) * pow(max(0, 1 - q), 1.15) * (0.62 + 0.38 * sin(b / v * 2 + ph))
                    let x = k.x + x0 * out(t / 1100) + 13 * sin(b / v + ph)
                    return At(x: x, y: k.y + 26 - high / 2, sx: w * (1 + 0.25 * sin(b / 520 + ph)) / 100, sy: high / 100, rot: 0.07 * sin(b / 610 + ph), a: a * much)
                }
            }
        }
    }

    /// Prism: beams of every colour that open from the key and turn.
    private func prism(_ k: Key) {
        let a0 = rnd(0, 2 * .pi), s: CGFloat = count % 2 == 0 ? 1 : -1
        lamp(k, 44, 600, 1, RGB(255, 250, 236))
        for i in 0..<14 {
            let image = beam(CGFloat(i) * 360 / 14), long = i % 2 == 1 ? rnd(250, 320) : rnd(170, 230), w: CGFloat = i % 2 == 1 ? 64 : 44, ph = rnd(0, 2 * .pi)
            for (host, much) in [(Host.under, 1), (.mid, pale ? 0.12 : 0.2), (.glint, 1.5)] as [(Host, CGFloat)] {
                let l = picture(image, 100, 100)
                l.anchorPoint = CGPoint(x: 0, y: 0.5)
                run(l, in: host, 0, 1500, 16) { t in
                    let q = t / 1500, r = a0 + CGFloat(i) * 2 * .pi / 14 + s * 0.75 * (1 - (1 - q) * (1 - q))
                    return At(x: k.x + 6 * cos(r), y: k.y + 6 * sin(r), sx: max(0.01, long * out(t / 420)) / 100, sy: w / 100, rot: r, a: pow(1 - q, 1.35) * much * (0.78 + 0.22 * sin(t / 90 + ph)))
                }
            }
        }
    }

    /// Neon: the tube around the key stutters, catches, and throws its outline from key to key.
    private func neon(_ k: Key) {
        let h: CGFloat = [318, 188, 276, 46, 150][count % 5], c = hue(h), flicker: [(CGFloat, CGFloat)] = [(0, 1), (28, 0.12), (55, 0.9), (80, 0.3), (104, 1)]
        func on(_ t: CGFloat) -> CGFloat { flicker.last { $0.0 <= t }?.1 ?? 1 }
        lamp(k, 66, 900, 0.95, c)
        func tube(_ e: CGFloat) -> CGPath {
            let w = k.w + 2 * e, high = min(k.h, 45) + 2 * e, r = min(high / 2, look.round == 1 ? high / 2 : 9 + e * 0.8)
            return CGPath(roundedRect: CGRect(x: k.x - w / 2, y: k.y - high / 2, width: w, height: high), cornerWidth: min(r, w / 2 - 0.01), cornerHeight: min(r, high / 2 - 0.01), transform: nil)
        }
        let strokes: [(CGFloat, CGFloat, CGFloat)] = [(11, 0.13, 0), (6, 0.32, 0), (3, 0.85, 0.1), (1.1, 1, 0.82)]
        for i in 0..<4 {
            let t0 = 70 + CGFloat(i) * 120, far = (58 - CGFloat(i) * 7) * 1.5, tone = hue(h + CGFloat(i) * 38), n = 10
            let paths = (0...n).map { tube(3 + far * out(CGFloat($0) / CGFloat(n))) }
            for (host, much, fall) in [(Host.under, 1, 1.2), (.mid, 0.34, 1.4)] as [(Host, CGFloat, CGFloat)] {
                for s in strokes {
                    let l = shape(paths[0], line: tone.white(s.2).cg(), s.0)
                    play(l, "path", paths, t0, t0 + 900)
                    play(l, "opacity", (0...n).map { NSNumber(value: Double(pow(1 - CGFloat($0) / CGFloat(n), fall) * much * s.1)) }, t0, t0 + 900)
                    tree(host).addSublayer(l)
                }
            }
        }
        for s in strokes {
            let l = shape(tube(0.6), line: c.white(s.2).cg(), s.0)
            let moments = (0...50).map { i -> NSNumber in
                let t = CGFloat(i) * 25
                return NSNumber(value: Double(on(t) * pow(1 - clamp((t - 350) / 900), 1.3) * s.1))
            }
            play(l, "opacity", moments, 0, 1250)
            tree(.mid).addSublayer(l)
        }
    }

    /// Light under the keys: it opens under the finger, runs out as a ring, and the letters catch it as it passes.
    private func ringOfLight(_ k: Key) {
        let big: CGFloat = k.name == .enter ? 1.35 : 1, g = RGB(look.glint)
        lamp(k, 88 * big, 430, 1)
        if k.name == .space { sweepBar(k) }
        for (d, a) in [(0, 1), (130, 0.5)] as [(CGFloat, CGFloat)] {
            spot(ring(light), in: .under, d, d + 900, 12) { t in
                let q = (t - d) / 900
                return (k.x, k.y, 16 + big * 250 * out(q), a * pow(1 - q, 1.4))
            }
        }
        spot(ring(light), in: .mid, 0, 900, 12) { t in (k.x, k.y, 16 + 250 * out(t / 900), 0.16 * pow(1 - t / 900, 1.6)) }
        spot(glow(light), in: .mid, 0, 360, 5) { t in (k.x, k.y, 50, 0.26 * pow(1 - t / 360, 1.5)) }
        spot(ring(g), in: .glint, 0, 900, 12) { t in (k.x, k.y, 16 + 250 * out(t / 900), pow(1 - t / 900, 1.2)) }
    }

    /// A small galaxy: two arms of stars that wind out of the key.
    private func galaxy(_ k: Key) {
        let stars = pale ? ["#2a3fd0", "#5a2bbd", "#0f1a62", "#a8237f", "#b0730f"] : ["#ffffff", "#cfe0ff", "#a9c2ff", "#e6c8ff", "#ffe3a6"]
        let a0 = rnd(0, 2 * .pi), d: CGFloat = count % 2 == 0 ? 1 : -1
        func wind(_ t: CGFloat) -> CGFloat { a0 + d * 2.7 * (1 - exp(-t / 900)) }
        for (h, a, o) in [(250, 0, 30), (212, 2.1, 42), (318, 4.2, 38)] as [(CGFloat, CGFloat, CGFloat)] {
            func at(_ t: CGFloat) -> CGPoint { CGPoint(x: k.x + cos(a + wind(t)) * o * out(t / 700), y: k.y + sin(a + wind(t)) * o * 0.62 * out(t / 700)) }
            spot(glow(hue(h)), in: .under, 0, 2200, 14, wide: 1.3, flat: 0.9) { t in (at(t).x, at(t).y, 92, 0.62 * pow(1 - t / 2200, 1.4) * clamp(t / 150)) }
            spot(glow(hue(h)), in: .mid, 0, 2200, 14) { t in (at(t).x, at(t).y, 70, 0.16 * pow(1 - t / 2200, 1.3)) }
        }
        lamp(k, 40, 900, 1, RGB(255, 244, 220))
        for i in 0..<48 {
            let u = pow(rnd(0.06, 1), 0.8), a = CGFloat(i % 2) * .pi + u * 3.6 + rnd(-0.34, 0.34) * (1.2 - u * 0.4), ph = rnd(0, 2 * .pi), l = rnd(1300, 2200)
            speck(rnd(0.5, 1.9) * (i % 9 == 0 ? 1.5 : 1), RGB(stars[i * 7 % 5]).cg(), 0, l, 18) { t in
                let r = d * a + wind(t) * (1.25 - u * 0.35), far = 9 + 108 * u * out(t / 950)
                return At(x: k.x + cos(r) * far, y: k.y + sin(r) * far * 0.62, a: pow(1 - t / l, 0.8) * (0.55 + 0.45 * sin(t / 64 + ph)) * clamp(t / 90))
            }
        }
    }

    /// Fireworks: a rocket out of the key, a shell of colour over the board, and the board lit by it.
    private func fire(_ k: Key) {
        let h = turn * 83 + rnd(0, 30), x1 = k.x + (size.width / 2 - k.x) * 0.22 + rnd(-26, 26), y1 = k.y < 100 ? rnd(16, 30) : rnd(34, max(36, min(112, k.y - 50)))
        let climb = 230 + (k.y - y1) * 1.05, bend = rnd(-16, 16), c = hue(h), c2 = hue(h + rnd(40, 150))
        lamp(k, 54, 360, 0.9)
        func up(_ t: CGFloat) -> CGPoint {
            let u = 1 - pow(1 - clamp(t / climb), 1.8)
            return CGPoint(x: mix(k.x, x1, u) + bend * sin(u * .pi), y: mix(k.y, y1, u))
        }
        for i in 0..<9 {
            let late = CGFloat(i) * 11, f = CGFloat(i)
            speck(2.2 * (1 - f * 0.08), RGB(i == 0 ? "#fffbe8" : "#ffc46b").cg(), late, climb, 10) { t in At(x: up(t - late).x, y: up(t - late).y, a: (1 - f / 10) * 0.9) }
        }
        spot(glow(c), in: .under, climb, climb + 900, 8) { t in (x1, y1, 190, 0.85 * pow(1 - (t - climb) / 900, 1.6)) }
        spot(ring(c), in: .under, climb, climb + 900, 12) { t in (x1, y1, 20 + 230 * out((t - climb) / 900), 0.55 * pow(1 - (t - climb) / 900, 1.5)) }
        spot(ring(c), in: .glint, climb, climb + 900, 12) { t in (x1, y1, 20 + 230 * out((t - climb) / 900), pow(1 - (t - climb) / 900, 1.1)) }
        spot(glow(RGB(255, 250, 235)), in: .over, climb, climb + 150, 4) { t in (x1, y1, 46 * (1 + (t - climb) / 200), 1 - (t - climb) / 150) }
        for i in 0..<42 {
            let first = i < 28, n: CGFloat = first ? 28 : 14, a = (CGFloat(first ? i : i - 28) + rnd(-0.35, 0.35)) * 2 * .pi / n
            let v = first ? rnd(0.29, 0.37) : rnd(0.13, 0.21), l = rnd(820, 1400), w = rnd(1.3, 2.5), ph = rnd(0, 2 * .pi), tone = first ? c : c2
            func at(_ b: CGFloat) -> CGPoint {
                let q = v * 260 * (1 - exp(-b / 260))
                return CGPoint(x: x1 + cos(a) * q, y: y1 + sin(a) * q + 0.000075 * b * b)
            }
            // The head, and the streak it leaves behind.
            speck(w * 1.15, (pale ? tone.white(0.12) : tone.white(0.7)).cg(), climb, climb + l, 16) { t in
                let b = t - climb, q = b / l, s = (1.15 - q * 0.5) / 1.15
                return At(x: at(b).x, y: at(b).y, sx: s, sy: s, a: pow(1 - q, 0.9) * (q > 0.45 ? 0.45 + 0.55 * sin(t / 27 + ph) : 1))
            }
            let trail = CALayer()
            trail.bounds = CGRect(x: 0, y: 0, width: 10, height: w)
            trail.cornerRadius = w / 2
            trail.backgroundColor = tone.white(0.12).cg()
            run(trail, in: .over, climb, climb + l * 0.75, 10) { t in
                let b = t - climb, p = at(b), o = at(max(0, b - 70)), dx = p.x - o.x, dy = p.y - o.y
                return At(x: (p.x + o.x) / 2, y: (p.y + o.y) / 2, sx: max(0.05, hypot(dx, dy) / 10), sy: 1, rot: atan2(dy, dx), a: pow(1 - b / l, 0.9) * 0.55)
            }
        }
    }

    /// Lightning, from the last key to this one, or out of the strip when there was none.
    private func bolt(_ k: Key) {
        let fresh = last.map { CACurrentMediaTime() - $0.at < 1.6 && $0.key.c != k.c } ?? false
        let a = fresh ? last!.key.c : CGPoint(x: k.x + rnd(-70, 70), y: 44), b = k.c, c = pale ? RGB(58, 84, 255) : RGB(112, 160, 255)
        func jagged(_ a: CGPoint, _ b: CGPoint, _ wild: CGFloat) -> [CGPoint] {
            var q = [a, b], w = wild
            for _ in 0..<5 {
                var o = [q[0]]
                for i in 1..<q.count {
                    let c = q[i - 1], d = q[i], l = max(1, hypot(d.x - c.x, d.y - c.y)), s = rnd(-w, w)
                    o.append(CGPoint(x: (c.x + d.x) / 2 - (d.y - c.y) / l * s, y: (c.y + d.y) / 2 + (d.x - c.x) / l * s))
                    o.append(d)
                }
                (q, w) = (o, w * 0.52)
            }
            return q
        }
        func path(_ p: [CGPoint]) -> CGPath {
            let m = CGMutablePath()
            m.addLines(between: p)
            return m
        }
        func strength(_ t: CGFloat) -> CGFloat {
            if t < 70 { return 1 }
            if t < 95 { return 0.25 }
            if t < 170 { return 0.95 }
            if t < 195 { return 0.3 }
            return pow(max(0, 1 - (t - 195) / 330), 1.4)
        }
        let n = 40, life: CGFloat = 540, tops = (0...n).map { strength(CGFloat($0) / CGFloat(n) * life) }
        func flash(_ l: CALayer, _ much: CGFloat, from t0: CGFloat = 0, to t1: CGFloat = .infinity) {
            l.opacity = 0
            let v = tops.enumerated().map { i, s -> NSNumber in
                let t = CGFloat(i) / CGFloat(n) * life
                return NSNumber(value: Double(t >= t0 && t < t1 ? min(1, s * much) : 0))
            }
            play(l, "opacity", v, 0, life)
        }
        for (at, r, much, host) in [(b, 120, 0.95, .under), (a, 70, 0.6, .under), (b, 150, 1, .glint)] as [(CGPoint, CGFloat, CGFloat, Host)] {
            let l = picture(glow(host == .glint ? c.white(0.4) : c), 2 * r, 2 * r)
            l.position = at
            flash(l, much)
            tree(host).addSublayer(l)
        }
        let all = CALayer()
        all.frame = CGRect(origin: .zero, size: size)
        all.backgroundColor = c.cg()
        flash(all, 0.2, to: 60)
        tree(.under).addSublayer(all)
        lamp(k, 50, 700, 0.7, c)
        let wild = 8 + hypot(a.x - b.x, a.y - b.y) * 0.13, times: [(CGFloat, CGFloat)] = [(0, 82), (82, 182), (182, .infinity)]
        for (t0, t1) in times {
            let main = jagged(a, b, wild), twigs = CGMutablePath()
            for _ in 0..<3 {
                let s = main[Int.random(in: 6...26)], u = rnd(0, 2 * .pi)
                twigs.addLines(between: jagged(s, CGPoint(x: s.x + cos(u) * rnd(20, 52), y: s.y + sin(u) * rnd(14, 34)), 9))
            }
            let core = RGB(pale ? "#3f55f0" : "#f5f8ff")
            for (w, much, tone) in [(10, 0.12, c), (4.5, 0.42, c.white(0.2)), (1.7, 1, core)] as [(CGFloat, CGFloat, RGB)] {
                for (p, thin) in [(path(main), 1), (twigs, 0.6)] as [(CGPath, CGFloat)] {
                    let l = shape(p, line: tone.cg(), w * thin)
                    flash(l, much * (thin < 1 ? 0.55 : 1), from: t0, to: t1)
                    tree(.over).addSublayer(l)
                }
            }
        }
        for _ in 0..<14 {
            let u = rnd(0, 2 * .pi), v = rnd(0.04, 0.17), l = rnd(180, 460)
            speck(rnd(0.6, 1.6), RGB(pale ? "#3f55f0" : "#dbe6ff").cg(), 0, l, 6) { t in At(x: k.x + cos(u) * (10 + v * t), y: k.y + sin(u) * (10 + v * t) + 0.00022 * t * t, a: 1 - t / l) }
        }
    }

    // MARK: Gold

    private static func bezier(_ p: [CGPoint], _ u: CGFloat) -> CGPoint {
        let v = 1 - u, a = v * v * v, b = 3 * v * v * u, c = 3 * v * u * u, d = u * u * u
        return CGPoint(x: a * p[0].x + b * p[1].x + c * p[2].x + d * p[3].x, y: a * p[0].y + b * p[1].y + c * p[2].y + d * p[3].y)
    }

    /// The letter leaves its key, turns in the air, lights what it passes and falls apart into gold dust.
    private func fly(_ k: Key) {
        guard !k.letter.isEmpty else {
            if k.name == .space { sweepBar(k) } else if k.name == .enter { wide(k) } else { lamp(k) }
            return
        }
        lamp(k, 62, 460, 0.95)
        let s: CGFloat = count % 2 == 0 ? 1 : -1, falls = k.name == .delete
        let a = CGPoint(x: k.x, y: k.y - 3), z = CGPoint(x: k.x + (size.width / 2 - k.x) * 0.2 + s * rnd(6, 20), y: k.y < 90 ? 16 : rnd(22, 38)), high = a.y - z.y
        var way = [a, CGPoint(x: a.x + s * rnd(18, 34), y: a.y - high * 0.34), CGPoint(x: z.x - s * rnd(20, 38), y: a.y - high * 0.74), z]
        if falls { way.reverse() }
        let T = 400 + high * 1.25, end = 60 + T * 0.8, l = letter(k.letter)
        func at(_ t: CGFloat) -> At {
            let q = clamp((t - 60) / T), u = falls ? pow(q, 2.1) : 1 - pow(1 - q, 2.3), p = Self.bezier(way, u)
            let grow = back((t - 30) / 190), scale = falls ? mix(1, 0.55, q) : mix(0.68, 1.34, grow) * (1 - 0.22 * q)
            let turn = s * 0.75 * sin(q * 2 * .pi) * (1 - q * 0.55)
            return At(x: p.x, y: p.y, sx: scale * cos(turn), sy: scale, rot: s * 0.3 * sin(q * 4.4) * (1 - q * 0.5))
        }
        func seen(_ t: CGFloat) -> CGFloat { t < end ? 1 : max(0, 1 - (t - end) / 420) }
        spot(glow(light), in: .under, 40, end + 420, 14) { t in (at(t).x, at(t).y, 60, 0.42 * seen(t)) }
        if !pale { spot(glow(light), in: .mid, 40, end + 420, 14) { t in (at(t).x, at(t).y, 46, 0.2 * seen(t)) } }
        // The letter with its own shadows behind it.
        for i in stride(from: 6, through: 0, by: -1) {
            let late = CGFloat(i) * 24, f = CGFloat(i)
            run(picture(l.image, 96, 96), in: .over, i == 0 ? 0 : late + 70, end + 190, 18) { t in
                var p = at(t - late)
                let small = 1 - f * 0.03
                (p.sx, p.sy) = (p.sx * small, p.sy * small)
                p.a = (1 - clamp((t - end) / 190)) * (i == 0 ? clamp(t / 45) : 0.3 * (1 - f / 7))
                return p
            }
        }
        for j in 0..<12 {
            let u = (CGFloat(j) + rnd(0.1, 0.9)) / 12, ph = rnd(0, 2 * .pi), vx = rnd(-0.02, 0.02), t0 = 60 + T * (1 - pow(1 - u, 1 / 2.3)), p = Self.bezier(way, u)
            speck(rnd(0.5, 1.2), dust(1).cg(), t0, t0 + 620, 14) { t in
                let b = t - t0
                return At(x: p.x + vx * b + 4 * sin(b / 130 + ph), y: p.y + 0.000055 * b * b + 3, a: (1 - b / 620) * (0.55 + 0.45 * sin(b / 46 + ph)))
            }
        }
        let last = at(end)
        for g in l.grains {
            let vx = rnd(-0.022, 0.022) + s * 0.012, vy = -rnd(0.012, 0.075), ph = rnd(0, 2 * .pi), l = rnd(420, 800), t0 = end + max(0, 0.5 - s * g.x / 44) * 150 - 30
            speck(rnd(0.7, 1.75), dust(0).cg(), t0, t0 + l, 12) { t in
                let b = t - t0, q = b / l, r = 1 - q * 0.55
                return At(x: last.x + g.x * last.sy + vx * b + 7 * q * sin(b / 150 + ph), y: last.y + g.y * last.sy + vy * b - 6 * q * cos(b / 190 + ph), sx: r, sy: r, a: pow(1 - q, 1.2) * (0.62 + 0.38 * sin(b / 38 + ph)))
            }
        }
    }

    /// Gold thread, drawn from one key to the next like a pen that is never lifted.
    private func thread(_ k: Key) {
        lamp(k, 46, 420, 0.75)
        var land: CGFloat = 0
        if let l = last, CACurrentMediaTime() - l.at < 1.5, l.key.c != k.c {
            land = 120
            let a = l.key.c, b = k.c, d = hypot(a.x - b.x, a.y - b.y), s = l.side, lift = 16 + d * 0.16
            let way = [a, CGPoint(x: mix(a.x, b.x, 0.3) - s * (b.y - a.y) * 0.28, y: mix(a.y, b.y, 0.3) - lift), CGPoint(x: mix(a.x, b.x, 0.72) + s * (b.y - a.y) * 0.22, y: mix(a.y, b.y, 0.72) - lift * 0.9), b]
            let p = CGMutablePath()
            p.move(to: way[0])
            p.addCurve(to: way[3], control1: way[1], control2: way[2])
            let n = 24, life: CGFloat = 990, times = (0...n).map { CGFloat($0) / CGFloat(n) * life }
            for (i, w) in ([(13, 0.14), (5.5, 0.45), (2, 1)] as [(CGFloat, CGFloat)]).enumerated() {
                let l = shape(p, line: RGB(look.thread[i]).cg(), w.0)
                play(l, "strokeEnd", times.map { NSNumber(value: Double(out($0 / 170))) }, 0, life)
                play(l, "strokeStart", times.map { NSNumber(value: Double(inOut(($0 - 190) / 800))) }, 0, life)
                play(l, "lineWidth", times.map { NSNumber(value: Double(w.0 * (1 - inOut(($0 - 190) / 800) * 0.4))) }, 0, life)
                play(l, "opacity", times.map { NSNumber(value: Double(w.1 * (1 - inOut(($0 - 190) / 800) * 0.5))) }, 0, life)
                tree(.mid).addSublayer(l)
            }
            spot(glow(light), in: .under, 0, 420, 10) { t in
                let q = Self.bezier(way, out(t / 170))
                return (q.x, q.y, 48, 0.8 * (1 - t / 420))
            }
        }
        let circle = shape(CGPath(ellipseIn: CGRect(x: -13, y: -13, width: 26, height: 26), transform: nil), line: dust(1).cg(), 2)
        run(circle, in: .mid, land, land + 560, 8) { t in
            let q = (t - land) / 560, r = (13 + 19 * out(q)) / 13
            return At(x: k.x, y: k.y, sx: r, sy: r, a: pow(1 - q, 1.2))
        }
        for _ in 0..<14 {
            let a = rnd(0, 2 * .pi), v = rnd(0.02, 0.075) * 3, l = rnd(300, 640)
            speck(rnd(0.6, 1.5), dust(0).cg(), in: .mid, land, land + l, 8) { t in
                let b = t - land, d = 12 + v * b
                return At(x: k.x + cos(a) * d, y: k.y + sin(a) * d + 0.00006 * b * b, a: 1 - b / l)
            }
        }
    }

    /// Gold leaf: thin flakes thrown up, turning over in the air and flashing whenever they face the light.
    private func foil(_ k: Key) {
        lamp(k, 60, 380, 0.85)
        for _ in 0..<(k.name == .enter ? 24 : 14) {
            let x0 = k.x + rnd(-0.4, 0.4) * k.w, vx = rnd(-0.09, 0.09), vy = rnd(0.17, 0.36), w = rnd(0.0085, 0.019) * (Bool.random() ? -1 : 1), r = rnd(-0.004, 0.004), ph = rnd(0, 2 * .pi), sw = rnd(5, 15), z = rnd(3, 6), l = rnd(1050, 1650)
            let p = CGMutablePath()
            p.addLines(between: (0..<5).map { i in
                let a = CGFloat(i) * 2 * .pi / 5 + rnd(-0.35, 0.35), q = rnd(0.65, 1.2) * z
                return CGPoint(x: cos(a) * q, y: sin(a) * q)
            })
            p.closeSubpath()
            let f = shape(p, line: nil, 0, fill: RGB(look.foil[1]).cg()), n = 30
            run(f, in: .over, 0, l, n) { t in
                let q = t / l, x = x0 + vx * 430 * (1 - exp(-t / 430)) + sw * sin(t / 235 + ph) * q, y = k.y - 8 - vy * 330 * (1 - exp(-t / 330)) + 0.058 * max(0, t - 120)
                return At(x: x, y: y, sx: 1, sy: max(0.12, abs(cos(t * w + ph))), rot: r * t + ph, a: min(1, (1 - q) * 3))
            }
            play(f, "fillColor", (0...n).map { i -> CGColor in
                let c = cos(CGFloat(i) / CGFloat(n) * l * w + ph)
                return RGB(self.look.foil[abs(c) > 0.935 ? 2 : c > 0 ? 1 : 0]).cg()
            }, 0, l)
        }
    }

    private static func star(_ r: CGFloat, inner: CGFloat = 0.766, points n: Int = 8) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: (0..<(2 * n)).map { i in
            let a = CGFloat(i) * .pi / CGFloat(n), q = i % 2 == 1 ? r * inner : r
            return CGPoint(x: sin(a) * q, y: -cos(a) * q)
        })
        p.closeSubpath()
        return p
    }

    /// The eight-pointed star of Kairouan, drawn, opened and let go.
    private func star(_ k: Key) {
        let big: CGFloat = k.name == .enter ? 1.4 : 1, n = 14, life: CGFloat = 910, c0 = dust(0), c1 = dust(1)
        lamp(k, 70, 520, 0.9)
        func open(_ t: CGFloat) -> CGFloat { out((t - 150) / 760) }
        func q(_ t: CGFloat) -> CGFloat { clamp((t - 150) / 760) }
        let times = (0...n).map { CGFloat($0) / CGFloat(n) * life }
        run(shape(Self.star(28 * big), line: nil, 0, fill: c1.cg()), in: .mid, 0, life, n) { t in
            let s = (12 + 16 * open(t)) / 28
            return At(x: k.x, y: k.y, sx: s, sy: s, rot: -open(t) * .pi / 8, a: pow(1 - q(t), 1.1) * 0.4)
        }
        for (w, a, c) in [(7, 0.22, c1), (3, 0.75, c1), (1.1, 1, c0)] as [(CGFloat, CGFloat, RGB)] {
            let l = shape(Self.star(48 * big), line: c.cg(), w)
            run(l, in: .mid, 0, life, n) { t in
                let s = (17 + 31 * open(t)) / 48
                return At(x: k.x, y: k.y, sx: s, sy: s, rot: (1 - out(t / 210)) * -0.5 + open(t) * .pi / 8, a: a * pow(1 - q(t), 1.15))
            }
            // The line keeps its own width while the star opens.
            play(l, "lineWidth", times.map { t in NSNumber(value: Double(w * (1 - q(t) * 0.55) * 48 / (17 + 31 * open(t)))) }, 0, life)
            play(l, "strokeEnd", times.map { t in NSNumber(value: Double(out(t / 210))) }, 0, life)
        }
        let far = shape(Self.star(60 * big), line: c0.cg(), 0.8)
        run(far, in: .mid, 0, life, n) { t in
            let s = (12 + 48 * open(t)) / 60
            return At(x: k.x, y: k.y, sx: s, sy: s, rot: (1 - out(t / 210)) * 0.5 - open(t) * .pi / 8, a: (1 - q(t)) * 0.55 * out(t / 210))
        }
        for i in 0..<8 {
            let t0 = 120 + CGFloat(i % 2) * 50, d = CGMutablePath(), z = 4.6 * big
            d.addLines(between: [CGPoint(x: 0, y: -z * 1.7), CGPoint(x: z * 0.8, y: 0), CGPoint(x: 0, y: z * 1.7), CGPoint(x: -z * 0.8, y: 0)])
            d.closeSubpath()
            run(shape(d, line: nil, 0, fill: (i % 2 == 0 ? c1 : c0).cg()), in: .mid, t0, t0 + 640, 8) { t in
                let v = (t - t0) / 640, a = CGFloat(i) * .pi / 4 + open(t) * 0.35, o = (15 + 44 * out(v)) * big, s = 1 - 0.565 * v
                return At(x: k.x + sin(a) * o, y: k.y - cos(a) * o, sx: s, sy: s, rot: a + v * 1.6, a: pow(1 - v, 0.9))
            }
        }
    }

    // MARK: Things in the air

    /// Jasmine: it opens on the key, lets go, and the wind carries it.
    private func jasmine(_ k: Key) {
        let side: CGFloat = count % 2 == 0 ? 1 : -1
        lamp(k, 60, 900, 0.75, pale ? nil : RGB(255, 244, 214))
        for i in 0..<8 {
            let whole = i < 4, x0 = k.x + (i == 0 ? 0 : rnd(-0.3, 0.3) * k.w), z = i == 0 ? 31 : whole ? rnd(15, 23) : rnd(11, 16), vx = side * rnd(0.012, 0.06) + rnd(-0.045, 0.045), high = rnd(24, 86)
            let sw = rnd(5, 14), ph = rnd(0, 2 * .pi), w = rnd(-0.0016, 0.0016) + side * 0.0006, l = rnd(1700, 2550), t0 = CGFloat(i) * 38
            run(picture(jasmine(whole: whole), 100, 100), in: .over, t0, t0 + l, 24) { t in
                let b = t - t0, q = b / l, e = back(b / 380) * z * 1.1 / 100, f = whole ? 1 : abs(cos(b / 310 + ph)) * 0.75 + 0.25
                return At(x: x0 + vx * b + sw * sin(b / 430 + ph) * q, y: k.y - 4 - high * (1 - exp(-b / 420)) + 0.000019 * b * b, sx: max(0.001, e * f), sy: max(0.001, e), rot: ph + w * b, a: (1 - q) * 3.2)
            }
        }
    }

    /// Soap bubbles: they wobble up, catch every colour, and burst.
    private func bubbles(_ k: Key) {
        lamp(k, 54, 620, 0.8, RGB(120, 200, 255))
        let image = bubble(), drop = RGB(pale ? "#7fa6d8" : "#e4f4ff").cg()
        for i in 0..<(k.name == .enter || k.name == .space ? 11 : 7) {
            let x0 = k.x + rnd(-0.35, 0.35) * k.w, r = i == 0 ? rnd(14, 19) : rnd(5, 12), v = rnd(0.045, 0.085), vx = rnd(-0.02, 0.02), t0 = CGFloat(i) * rnd(20, 60), ph = rnd(0, 2 * .pi), sw = rnd(3, 8)
            let l = min(rnd(900, 1950), max(120, (k.y - 6) / v))
            func at(_ b: CGFloat) -> CGPoint { CGPoint(x: x0 + vx * b + sw * sin(b / 260 + ph), y: k.y - 8 - v * b) }
            run(picture(image, 100, 100), in: .over, t0, t0 + l, 20) { t in
                let b = t - t0, e = back(b / 260) * r / 50, w = 0.09 * sin(b / 95 + ph) * exp(-b / 900) + 0.03 * sin(b / 140)
                return At(x: at(b).x, y: at(b).y, sx: max(0.001, e * (1 + w)), sy: max(0.001, e * (1 - w)), rot: 0.3 * sin(b / 600 + ph), a: 0.95)
            }
            let p = at(l), t1 = t0 + l
            run(picture(image, 100, 100), in: .over, t1, t1 + 260, 5) { t in
                let q = (t - t1) / 260, s = r / 50 * (1 + q * 0.35)
                return At(x: p.x, y: p.y, sx: s, sy: s, a: 0.6 * (1 - q) * (1 - q))
            }
            for j in 0..<6 {
                let a = CGFloat(j) * .pi / 3 + rnd(-0.4, 0.4), f = rnd(0.03, 0.07) * 260
                speck(1.3, drop, t1, t1 + 260, 5) { t in
                    let q = (t - t1) / 260, s = 1 - q * 0.85
                    return At(x: p.x + cos(a) * (r + f * q), y: p.y + sin(a) * (r + f * q) + 6 * q * q, sx: s, sy: s, a: 1 - q)
                }
            }
        }
    }

    /// Struck metal: a flash, quick sparks that cool as they fly, and embers that fall, touch the row below and hop.
    private func sparks(_ k: Key) {
        lamp(k, 78, 300, 1)
        if k.name == .enter { wide(k) }
        let G: CGFloat = 0.00062, floor = k.y + 30, x0 = k.x, y0 = k.y - 12
        spot(glow(pale ? RGB(255, 190, 70) : RGB(255, 226, 160)), in: .over, 0, 130, 4) { t in (x0, y0 + 2, 58 * (0.9 + t / 430), 1 - t / 130) }
        for (a, l) in [(0, 46), (.pi / 2, 32), (0.7, 20), (-0.7, 20)] as [(CGFloat, CGFloat)] {
            let p = CGMutablePath()
            p.addLines(between: [CGPoint(x: -l, y: 0), CGPoint(x: 0, y: 1.8), CGPoint(x: l, y: 0), CGPoint(x: 0, y: -1.8)])
            p.closeSubpath()
            run(shape(p, line: nil, 0, fill: RGB("#fffbe8").cg()), in: .over, 0, 130, 4) { t in At(x: x0, y: y0 + 2, sx: max(0.01, 1 - t / 130), sy: 1, rot: a, a: 1 - t / 130) }
        }
        let cool = pale ? ["#f0a21a", "#cf7a12", "#8a4a0c", "#8a4a0c"] : ["#fff8df", "#ffd66e", "#ff9a2e", "#d2480f"]
        for i in 0..<32 {
            let ember = i > 16, a = rnd(-.pi * 0.98, -.pi * 0.02), v = ember ? rnd(0.07, 0.2) : rnd(0.2, 0.46), x1 = x0 + rnd(-0.3, 0.3) * k.w, vx = cos(a) * v, vy = sin(a) * v
            let hit = (-vy + sqrt(vy * vy + 2 * G * (floor - y0))) / G, l = ember ? rnd(700, 1200) : rnd(240, 520), w = ember ? rnd(1, 1.9) : rnd(1.2, 2.5), ph = rnd(0, 2 * .pi)
            func at(_ b: CGFloat) -> CGPoint {
                if b < hit { return CGPoint(x: x1 + vx * b, y: y0 + vy * b + 0.5 * G * b * b) }
                let c = b - hit, up = -(vy + G * hit) * 0.4
                return CGPoint(x: x1 + vx * hit + vx * 0.55 * c, y: min(floor, floor + up * c + 0.5 * G * c * c))
            }
            let s = CALayer(), n = 16, tail: CGFloat = ember ? 16 : 40
            s.bounds = CGRect(x: 0, y: 0, width: 10, height: w)
            s.cornerRadius = w / 2
            run(s, in: .over, 0, l, n) { t in
                let q = t / l, p = at(t), o = at(max(0, t - tail)), dx = p.x - o.x, dy = p.y - o.y
                return At(x: (p.x + o.x) / 2, y: (p.y + o.y) / 2, sx: max(w, hypot(dx, dy)) / 10, sy: 1 - q * 0.5, rot: atan2(dy, dx), a: pow(1 - q, 0.7) * (ember ? 0.62 + 0.38 * sin(t / 31 + ph) : 1))
            }
            s.backgroundColor = RGB(cool[ember ? 1 : 0]).cg()
            play(s, "backgroundColor", (ember ? [1, 2, 3, 3] : [0, 1, 2, 3]).map { RGB(cool[$0]).cg() }, 0, l)
        }
    }

    /// Incense: an ember under the key, and two strands that rise, curl around each other and thin out.
    private func smoke(_ k: Key) {
        let f = rnd(0, 2 * .pi), drift = rnd(-1, 1), image = puff(RGB(look.smoke))
        lamp(k, 44, 1100, 0.8, pale ? RGB(255, 150, 40) : RGB(255, 120, 40))
        for s: CGFloat in [0, .pi] {
            for j in 0..<22 {
                let late = CGFloat(j) * 24, o = f + s + CGFloat(j) * 0.06
                spot(image, in: .over, late, late + 1350, 12) { t in
                    let b = t - late, q = b / 1350, x = k.x + sin(b / 112 + o) * (2.5 + 12 * q) + drift * 20 * q * q
                    return (x, k.y - 8 - b * 0.098 * (1 - q * 0.18), 4 + 16 * q, 0.62 * min(1, b / 90) * pow(1 - q, 1.4))
                }
            }
        }
        for j in 0..<5 {
            let late = CGFloat(j) * 70, o = CGFloat(j) * 2 + f
            speck(1.3, RGB("#ff9d3c").cg(), late, late + 700, 8) { t in
                let b = t - late, q = b / 700
                return At(x: k.x + sin(b / 90 + o) * (4 + 9 * q), y: k.y - 8 - b * 0.12, sx: 1 - q * 0.8, sy: 1 - q * 0.8, a: (1 - q) * 0.9)
            }
        }
    }

    // MARK: The keys themselves

    /// Moves a key and its letter, on top of any other movement they are in. The place that is touched stays where it is.
    private func sway(_ o: KeysView.Place, _ t0: CGFloat, _ t1: CGFloat, _ n: Int, _ f: (CGFloat) -> At) {
        let values = (0...n).map { i -> NSValue in
            let s = f(mix(t0, t1, CGFloat(i) / CGFloat(n)))
            return NSValue(caTransform3D: CATransform3DMakeAffineTransform(CGAffineTransform(a: s.sx, b: 0, c: 0, d: s.sy, tx: s.x, ty: s.y)))
        }
        for l in o.layers {
            let a = CAKeyframeAnimation(keyPath: "transform")
            a.values = values
            a.isAdditive = true
            a.beginTime = l.convertTime(CACurrentMediaTime(), from: nil) + CFTimeInterval(t0 / 1000)
            a.duration = CFTimeInterval((t1 - t0) / 1000)
            #if DEBUG
            if let s = Self.still { (a.beginTime, a.speed, a.timeOffset, a.fillMode) = (l.convertTime(CACurrentMediaTime(), from: nil), 0, CFTimeInterval(max(0, min(t1, s) - t0) / 1000), .both) }
            #endif
            l.add(a, forKey: "sway \(count)")
        }
    }

    /// The board is water: the keys rise and sink as the ring reaches them.
    private func wave(_ k: Key) {
        lamp(k, 50, 380, 0.7)
        spot(ring(light), in: .under, 0, 760, 10) { t in (k.x, k.y, 14 + 215 * pow(t / 760, 0.8), 0.6 * pow(1 - t / 760, 1.2)) }
        for o in keys?.places ?? [] where o.c != k.c {
            let dx = o.x - k.x, dy = o.y - k.y, d = max(1, hypot(dx, dy))
            guard d < 225 else { continue }
            let t0 = max(0, d * 1.55 - 26), much = 1.25 * exp(-d / 120)
            sway(o, t0, t0 + 640, 12) { t in
                let b = t - t0, h = much * exp(-b / 210) * sin(b / 330 * 2 * .pi)
                return At(x: dx / d * 2.4 * h, y: -9 * h, sx: 1 + 0.2 * h, sy: 1 + 0.2 * h)
            }
        }
    }

    /// Soft rubber: the key flattens, stretches and settles, and pushes its neighbours.
    private func jelly(_ k: Key) {
        lamp(k, 54, 420, 0.8)
        for o in keys?.places ?? [] {
            let dx = o.x - k.x, dy = o.y - k.y, d = hypot(dx, dy)
            guard d < 120 else { continue }
            if d < 1 {
                sway(o, 0, 760, 18) { t in
                    let a = 1.05 * spring(t, 235, 165) * min(1, t / 30)
                    return At(x: 0, y: 4 * a, sx: 1 + 0.3 * a, sy: 1 - 0.26 * a)
                }
            } else {
                let t0 = d * 0.7, much = exp(-d / 52)
                sway(o, t0, t0 + 700, 16) { t in
                    let f = much * spring(t - t0, 235, 150) * min(1, (t - t0) / 40)
                    return At(x: dx / d * 13 * f, y: dy / d * 10 * f, sx: 1 - abs(dx / d) * 0.16 * f, sy: 1 - abs(dy / d) * 0.12 * f)
                }
            }
        }
    }

    /// A drop of wet ink: it bursts, throws droplets, runs a little and dries.
    private func ink(_ k: Key) {
        let wet = RGB(look.ink[0]).cg(), shine = RGB(look.ink[1]).cg(), life: CGFloat = 1400, n = 16
        func seen(_ t: CGFloat) -> CGFloat { 0.93 * pow(1 - clamp((t - 520) / 880), 1.2) }
        let bulge = (0..<n).map { $0 % 2 == 1 ? rnd(0.74, 0.98) : rnd(1, 1.62) }
        func blob(_ open: CGFloat) -> CGPath {
            func at(_ i: Int) -> CGPoint {
                let j = (i + n) % n, f = 2 * .pi * CGFloat(j) / CGFloat(n), r = 20 * mix(1, bulge[j], open)
                return CGPoint(x: cos(f) * r * 1.08, y: sin(f) * r * 0.94)
            }
            func half(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
            let p = CGMutablePath()
            p.move(to: half(at(-1), at(0)))
            for i in 0..<n { p.addQuadCurve(to: half(at(i), at(i + 1)), control: at(i)) }
            p.closeSubpath()
            return p
        }
        let drop = shape(blob(1), line: nil, 0, fill: wet), times = 28
        run(drop, in: .mid, 0, life, times) { t in
            let s = max(0.01, back(t / 200))
            return At(x: k.x, y: k.y, sx: s, sy: s, a: seen(t))
        }
        play(drop, "path", (0...4).map { blob(CGFloat($0) / 4) }, 0, 150)
        for _ in 0..<3 {
            let x = k.x + rnd(-14, 14), l = rnd(12, 30), w = rnd(1.6, 3), t0 = rnd(120, 330)
            let line = CALayer()
            line.bounds = CGRect(x: 0, y: 0, width: w, height: 6 + l)
            line.cornerRadius = w / 2
            line.anchorPoint = CGPoint(x: 0.5, y: 0)
            line.backgroundColor = wet
            run(line, in: .mid, t0, life, 14) { t in At(x: x, y: k.y + 8, sx: 1, sy: (6 + l * out((t - t0) / 520)) / (6 + l), a: seen(t)) }
            speck(w * 0.95, wet, in: .mid, t0, life, 14) { t in At(x: x, y: k.y + 13 + l * out((t - t0) / 520), a: seen(t)) }
        }
        for _ in 0..<15 {
            let a = rnd(0, 2 * .pi), r = rnd(26, 62), l = rnd(150, 300)
            speck(rnd(1.2, 4.4), wet, in: .mid, 0, life, times) { t in
                let v = out(t / l), s = 1 + 1.7 * (1 - v)
                return At(x: k.x + cos(a) * r * v, y: k.y + sin(a) * r * v + 3 * v * v, sx: s, sy: 1 / sqrt(s), rot: a, a: seen(t))
            }
        }
        for (x, y, rx, ry, r) in [(-6, -8, 6, 2.6, -0.5), (5, -10, 1.6, 1.1, 0)] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] {
            run(shape(CGPath(ellipseIn: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry), transform: nil), line: nil, 0, fill: shine), in: .mid, 0, 750, 10) { t in
                let e = max(0.01, back(t / 200))
                return At(x: k.x + x * e, y: k.y + y * e, sx: e, sy: e, rot: r, a: 0.55 * (1 - clamp((t - 250) / 500)))
            }
        }
        guard !k.letter.isEmpty else { return }
        run(picture(plain(k.letter, look.ink[2]), 96, 96), in: .over, 0, 1220, 14) { t in At(x: k.x, y: k.y, sx: 0.7, sy: 0.7, a: clamp(t / 70) * (1 - clamp((t - 520) / 700))) }
    }

    /// The typebar swings up, strikes, and the machine feels it.
    private func arm(_ k: Key) {
        let middle = size.width / 2, foot = CGPoint(x: middle + (k.x - middle) * 0.42, y: 262), hit = CGPoint(x: middle + rnd(-5, 5), y: 27), s: CGFloat = k.x < middle ? -1 : 1
        let long = hypot(hit.x - foot.x, hit.y - foot.y), end = atan2(hit.y - foot.y, hit.x - foot.x)
        lamp(k, 46, 360, 0.7)
        spot(glow(light), in: .under, 66, 366, 6) { t in (hit.x, 26, 70 * (0.7 + (t - 66) / 500), 0.9 * (1 - (t - 66) / 300)) }
        let bar = paint("arm", 640, 48) { x in
            x.scaleBy(x: 2, y: 2)
            guard let g = Self.gradient([(0, RGB("#fbfaf6"), 1), (0.35, RGB("#c9c5bb"), 1), (1, RGB("#5f5b54"), 1)]), let h = Self.gradient([(0, RGB("#f4f1ea"), 1), (0.5, RGB("#b9b4a9"), 1), (1, RGB("#6b665d"), 1)]) else { return }
            let p = CGMutablePath()
            p.addLines(between: [(0, 8.8), (176, 10.5), (308, 10.7), (308, 13.3), (176, 13.5), (0, 15.2)].map { CGPoint(x: $0.0, y: $0.1) })
            p.closeSubpath()
            for (shape, colours, top, bottom) in [(p as CGPath, g, 9.6, 14.4), (CGPath(roundedRect: CGRect(x: 306, y: 3.5, width: 13, height: 17), cornerWidth: 2.5, cornerHeight: 2.5, transform: nil), h, 3, 21)] as [(CGPath, CGGradient, CGFloat, CGFloat)] {
                x.saveGState()
                x.setShadow(offset: CGSize(width: 0, height: -4), blur: 8, color: CGColor(gray: 0, alpha: 0.7))
                x.setFillColor(CGColor(gray: 0.6, alpha: 1))
                x.addPath(shape)
                x.fillPath()
                x.restoreGState()
                x.saveGState()
                x.addPath(shape)
                x.clip()
                x.drawLinearGradient(colours, start: CGPoint(x: 0, y: top), end: CGPoint(x: 0, y: bottom), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                x.restoreGState()
            }
        }
        for (late, a) in [(26, 0.16), (13, 0.34), (0, 1)] as [(CGFloat, CGFloat)] {
            let l = picture(bar, 320, 24)
            l.anchorPoint = CGPoint(x: 0, y: 0.5)
            run(l, in: .over, late, late + 275, 22) { t in
                let b = t - late, up = pow(clamp(b / 66), 2.2) * (1 - inOut((b - 84) / 190))
                return At(x: foot.x, y: foot.y, sx: long / 320, sy: 1, rot: end + s * 1.2 * (1 - up), a: a * min(1, up * 4 + 0.02) * (late > 0 && t > 95 ? 0 : 1))
            }
        }
        if !k.letter.isEmpty {
            run(picture(letter(k.letter).image, 96, 96), in: .over, 66, 846, 12) { t in
                let b = t - 66, z = mix(1.5, 0.92, out(b / 90))
                return At(x: hit.x, y: 26, sx: z, sy: z, a: pow(1 - b / 780, 1.5))
            }
        }
        for i in 0..<7 {
            let a = -.pi * (0.08 + 0.14 * CGFloat(i)), l = CALayer()
            l.bounds = CGRect(x: 0, y: 0, width: 7, height: 1.3)
            l.backgroundColor = dust(0).cg()
            run(l, in: .over, 66, 176, 4) { t in
                let r = 17.5 + (t - 66) * 0.24
                return At(x: hit.x + cos(a) * r, y: 26 + sin(a) * r * 0.8, rot: a, a: 1 - (t - 66) / 110)
            }
        }
        // The blow goes through the whole machine.
        guard let board else { return }
        let shake = CAKeyframeAnimation(keyPath: "transform.translation.y")
        shake.values = (0...16).map { i -> NSNumber in
            let b = CGFloat(i) / 16 * 260
            return NSNumber(value: Double(2.6 * exp(-b / 52) * cos(b / 15)))
        }
        shake.duration = 0.26
        shake.beginTime = board.layer.convertTime(CACurrentMediaTime(), from: nil) + 0.066
        board.layer.add(shake, forKey: "blow")
    }
}
