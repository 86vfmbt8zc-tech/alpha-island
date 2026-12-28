import UIKit

/// The ways for a key to answer. Drawn first on a page to try them on, and brought here with the same measures and times.
enum Move: String, CaseIterable, Identifiable {
    case colours, keys, aurora, prism, neon, light, galaxy, fire, bolt, fly, thread, foil, star, jasmine, bubbles, sparks, smoke, wave, jelly, ink, arm
    case silk, butterfly, water, flame, frost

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
        case .silk: "حرير"
        case .butterfly: "فراشة"
        case .water: "ماء"
        case .flame: "لهب"
        case .frost: "صقيع"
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
        case .thread: 1500
        case .foil: 1900
        case .star: 950
        case .jasmine: 2900
        case .bubbles: 2500
        case .sparks: 1250
        case .smoke: 2300
        case .wave: 1300
        case .jelly: 1250
        case .ink: 1500
        case .arm: 700
        case .silk: 1500
        case .butterfly: 2550
        case .water: 1500
        case .flame: 1750
        case .frost: 2550
        }
    }

    /// How many may be on the board together.
    var most: Int {
        switch self {
        case .keys, .aurora: 4
        case .butterfly, .water: 5
        case .colours, .prism, .galaxy, .silk, .smoke, .flame, .frost: 6
        default: 8
        }
    }

    /// Only soft light under the keys, no line that has to be sharp.
    var isSoft: Bool { self != .neon && self != .water }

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
        case .silk: silk(k)
        case .butterfly: butterfly(k)
        case .water: water(k)
        case .flame: flame(k)
        case .frost: frost(k)
        }
    }

    private var turn: CGFloat { CGFloat(count) }
    func dust(_ i: Int) -> RGB { RGB(look.dust[i]) }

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
            guard d < 250 else { continue }
            let c = hue(h + d * 0.95), t0 = d * 2.6, l = 900 - d * 1.2, a = exp(-d / 190)
            func strength(_ t: CGFloat) -> CGFloat { out((t - t0) / 90) * pow(max(0, 1 - (t - t0) / l), 1.5) * a }
            spot(glow(c), in: .under, t0, t0 + l, 7, wide: o.w / o.h * 0.98 + 0.08) { t in (o.x, o.y, 37, strength(t) * 1.15) }
            spot(glow(c), in: .mid, t0, t0 + l, 5, wide: o.w / o.h) { t in (o.x, o.y, 26, strength(t) * 0.26) }
            let r = CALayer()
            r.bounds = CGRect(x: 0, y: 0, width: o.w + 6, height: o.h + 11)
            r.backgroundColor = c.white(0.12).cg()
            run(r, in: .glint, t0, t0 + l, 7) { t in At(x: o.x, y: o.y, a: strength(t) * 1.5) }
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

    // MARK: The keys themselves

    /// Moves a key and its letter, on top of any other movement they are in. The place that is touched stays where it is.
    func sway(_ o: KeysView.Place, _ t0: CGFloat, _ t1: CGFloat, _ n: Int, _ f: (CGFloat) -> At) {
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

}
