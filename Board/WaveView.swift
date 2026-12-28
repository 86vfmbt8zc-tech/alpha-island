import UIKit

/// The voice while someone speaks: two ribbons of silk that lie almost flat in silence. What is said rises in the middle and runs
/// outward through the threads; colours drift along them, and now and then a gleam. They take the colours of the keyboard.
///
/// Threads are layers and only their paths change with a frame, so nothing is painted on the main thread.
final class WaveView: UIView {
    private struct Weave {
        let threads: Int
        /// How often the first thread swings on its way, and how much more the last one.
        let swings, more: CGFloat
        let speed, begins, turn, turning, apart: CGFloat
        let strength: Float
    }

    /// One ribbon: what is seen are the colours, and the threads are the mask they shine through.
    private final class Ribbon {
        let weave: Weave
        let body = CALayer(), colours = CAGradientLayer(), threads = CALayer()
        let cloth = CAShapeLayer(), glow = CAShapeLayer(), rim = CAShapeLayer()
        var bands: [CAShapeLayer] = []
        let shine = CALayer(), gleam = CAGradientLayer(), gloss = CAShapeLayer()

        init(_ w: Weave, scale: CGFloat) {
            weave = w
            for (l, width, alpha) in [(glow, 6, 0.16), (rim, 1.5, 1)] as [(CAShapeLayer, CGFloat, Float)] { Self.line(l, width, alpha) }
            cloth.fillColor = UIColor.black.cgColor
            cloth.opacity = 0.32 * w.strength
            threads.addSublayer(cloth)
            for b in 0..<6 {
                let l = CAShapeLayer()
                Self.line(l, 0.8, (0.55 + 0.45 * sin(.pi * (Float(b) + 0.5) / 6)) * w.strength)
                bands.append(l)
                threads.addSublayer(l)
            }
            threads.addSublayer(glow)
            threads.addSublayer(rim)
            Self.line(gloss, 0.9, 0.7 * w.strength)
            for g in [colours, gleam] {
                g.startPoint = CGPoint(x: 0, y: 0.5)
                g.endPoint = CGPoint(x: 1, y: 0.5)
            }
            gleam.colors = [UIColor(white: 1, alpha: 0), UIColor(white: 1, alpha: 0.9), UIColor(white: 1, alpha: 0)].map(\.cgColor)
            body.addSublayer(colours)
            body.mask = threads
            shine.addSublayer(gleam)
            shine.mask = gloss
            for l in bands + [cloth, glow, rim, gloss] { l.contentsScale = scale }
        }

        private static func line(_ l: CAShapeLayer, _ width: CGFloat, _ alpha: Float) {
            l.fillColor = nil
            l.strokeColor = UIColor.black.cgColor
            l.lineWidth = width
            l.lineJoin = .round
            l.lineCap = .round
            l.opacity = alpha
        }
    }

    private static let weaves = [
        Weave(threads: 22, swings: 1.55, more: -0.4, speed: -1.5, begins: 2.4, turn: -1.8, turning: 0.55, apart: 1.9, strength: 0.34),
        Weave(threads: 30, swings: 1.05, more: 0.35, speed: 2.1, begins: 0, turn: 2.4, turning: 0.75, apart: 1.5, strength: 0.52),
    ]
    private lazy var ribbons = Self.weaves.map { Ribbon($0, scale: UIScreen.main.scale) }
    private let ends = CAGradientLayer()
    private var link: CADisplayLink?
    /// How loud it is, and how high the middle stands: it rises at once and sinks slowly. The sides follow what the middle did.
    private var loud: CGFloat = 0, height: CGFloat = 0
    private var trail = [CGFloat](repeating: 0, count: 24)
    private var time: CGFloat = 0, owed: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        for r in ribbons {
            layer.addSublayer(r.body)
            layer.addSublayer(r.shine)
        }
        // Where all the threads meet they would end in a hard stroke.
        ends.colors = [UIColor.clear, .black, .black, .clear].map(\.cgColor)
        ends.locations = [0, 0.1, 0.9, 1]
        ends.startPoint = CGPoint(x: 0, y: 0.5)
        ends.endPoint = CGPoint(x: 1, y: 0.5)
        layer.mask = ends
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func push(_ rms: CGFloat) { loud = min(1, sqrt(max(0, rms)) * 2.6) }

    override var isHidden: Bool { didSet { if isHidden != oldValue { turn() } } }
    override func didMoveToWindow() { super.didMoveToWindow(); turn() }

    /// It moves only while someone can see it.
    private func turn() {
        link?.invalidate()
        link = nil
        guard !isHidden, window != nil else {
            (loud, height, trail) = (0, 0, .init(repeating: 0, count: trail.count))
            return
        }
        dress()
        link = CADisplayLink(target: self, selector: #selector(step))
        link?.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link?.add(to: .main, forMode: .common)
    }

    private func dress() {
        let c = Silk.colours(Palette.theme.id, dark: traitCollection.userInterfaceStyle == .dark)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Twice round, so that the colours can drift without an end.
        for r in ribbons { r.colours.colors = (c + c + [c[0]]).map(\.cgColor) }
        CATransaction.commit()
    }

    override func traitCollectionDidChange(_ old: UITraitCollection?) {
        super.traitCollectionDidChange(old)
        dress()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ends.frame = bounds
        for r in ribbons {
            for l in [r.body, r.threads, r.shine] + r.bands + [r.cloth, r.glow, r.rim, r.gloss] { l.frame = bounds }
            r.colours.frame = CGRect(x: 0, y: 0, width: bounds.width * 2.2, height: bounds.height)
            r.gleam.frame = CGRect(x: 0, y: 0, width: bounds.width * 0.3, height: bounds.height)
        }
        CATransaction.commit()
    }

    @objc private func step(_ k: CADisplayLink) {
        guard bounds.width > 0 else { return }
        let calm: CGFloat = UIAccessibility.isReduceMotionEnabled ? 0.25 : 1
        let past = CGFloat(min(0.05, k.targetTimestamp - k.timestamp))
        time += past * calm
        var heard = loud
        #if targetEnvironment(simulator)
        // The simulator hears nothing: a made-up voice, so that the pictures show what a real one does.
        if heard < 0.05 { heard = min(1, max(0, sin(time * 3.3) + 0.6) * (0.75 + 0.2 * sin(time * 17))) }
        #endif
        height += (heard - height) * min(1, past * (heard > height ? 26 : 8))
        owed += past
        while owed >= 1 / 60 {
            trail.removeLast()
            trail.insert(height, at: 0)
            owed -= 1 / 60
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (i, r) in ribbons.enumerated() { weave(r, i == 0 ? -1 : 1) }
        CATransaction.commit()
    }

    private func weave(_ r: Ribbon, _ way: CGFloat) {
        let w = r.weave, count = 48, wide = bounds.width, mid = bounds.midY, up = bounds.height / 2 - 2.5
        // How high the ribbon may stand at each place: nothing at the ends, and further out what the middle did a moment ago.
        let room = (0...count).map { i -> CGFloat in
            let u = CGFloat(i) / CGFloat(count), late = abs(2 * u - 1) * 19, a = Int(late), b = min(a + 1, trail.count - 1)
            let l = trail[a] + (trail[b] - trail[a]) * (late - CGFloat(a))
            let fold: CGFloat = max(0, sin(CGFloat.pi * u))
            return up * (0.2 + 0.8 * l) * fold
        }
        func thread(_ k: CGFloat) -> [CGPoint] {
            (0...count).map { i in
                let u = CGFloat(i) / CGFloat(count)
                let swing: CGFloat = sin(2 * CGFloat.pi * (w.swings + w.more * k) * u + w.speed * time + w.apart * k + w.begins)
                let turn: CGFloat = 0.42 + 0.58 * sin(k * CGFloat.pi * 1.15 + time * w.turning + u * w.turn + w.begins)
                return CGPoint(x: u * wide, y: mid + room[i] * swing * turn)
            }
        }
        let bands = r.bands.map { _ in CGMutablePath() }, rim = CGMutablePath(), gloss = CGMutablePath(), cloth = CGMutablePath()
        for j in 0..<w.threads {
            let p = thread(CGFloat(j) / CGFloat(w.threads - 1))
            if j == 0 { cloth.addLines(between: p) }
            if j == w.threads - 1 {
                for q in p.reversed() { cloth.addLine(to: q) }
                cloth.closeSubpath()
            }
            if j == 0 || j == w.threads - 1 { rim.addLines(between: p) } else { bands[j * bands.count / w.threads].addLines(between: p) }
            if j % 3 == 0 { gloss.addLines(between: p) }
        }
        for (l, p) in zip(r.bands, bands) { l.path = p }
        (r.rim.path, r.glow.path, r.gloss.path, r.cloth.path) = (rim, rim, gloss, cloth)
        // Once round is 1.1 times the width: at no moment do both ends have the same colour.
        let round = wide * 1.1, drift = (time * 0.05 * way + (way < 0 ? 0.45 : 0)).truncatingRemainder(dividingBy: 1)
        r.colours.position.x = r.colours.bounds.width / 2 - round * (drift < 0 ? drift + 1 : drift)
        let gleam = (time * 0.42 + (way < 0 ? 0.75 : 0)).truncatingRemainder(dividingBy: 1.5) - 0.25
        r.gleam.position.x = gleam * wide
    }
}

/// The colours of the silk: those of the keyboard it lies on, light on a dark ground and deep on a light one.
enum Silk {
    static func colours(_ look: String, dark: Bool) -> [UIColor] {
        (pictured[look] ?? others[look] ?? (dark ? onDark : onLight)[look.replacingOccurrences(of: "+", with: "")] ?? (dark ? onDark : onLight)["apple"]!).map(colour)
    }

    private static func colour(_ c: UInt32) -> UIColor {
        UIColor(red: CGFloat(c >> 16 & 255) / 255, green: CGFloat(c >> 8 & 255) / 255, blue: CGFloat(c & 255) / 255, alpha: 1)
    }

    private static let gold: [UInt32] = [0xFFF1C4, 0xE8BF62, 0xB87D25, 0xFFD98A]
    private static let goldAndBlue: [UInt32] = [0xFFF1C4, 0xE8BF62, 0x7F9BFF, 0xFFD98A]
    private static let navy: [UInt32] = [0x0F1A62, 0x2A3DA0, 0x4B5FD0, 0x0A1146]
    private static let bronze: [UInt32] = [0x7A5112, 0xC98F1F, 0xA06A12, 0xE0A83A]

    private static let pictured: [String: [UInt32]] = [
        "kairouan": goldAndBlue, "arches": goldAndBlue, "door": goldAndBlue, "tw-royal": goldAndBlue,
        "tw-pearl": gold, "tw-black": [0xFFF6DD, 0xE9CF9A, 0xC9973C, 0xF1E7CD],
        "leaf": navy, "tw-gold": navy, "marble": bronze, "tw-marble": bronze,
        "night": [0xFFDCAE, 0xFF9F45, 0xFF6A1F, 0xFFC36B], "glass": [0xB9D2FF, 0x6AA5FF, 0xA07BFF, 0x5FE3E0],
        "mech": [0xFFB27A, 0xFF7A2E, 0xECEAE4, 0xFFCF8A], "tw-green": [0xF3EAD2, 0x5FD39A, 0xDCA93F, 0x2FAE7A],
        "tw-red": [0xFFF0D8, 0xFF9C86, 0xFFD08A, 0xFF7468], "tw-copper": [0xFFF0E0, 0xFFC79A, 0xFFA765, 0xFFE0B8],
        "tw-mint": [0x143832, 0x1F6A5C, 0xD9512F, 0x0D4A41], "tw-wood": [0xFFF2D6, 0xE9C58A, 0x8FD0A0, 0xD9A05F],
    ]
    /// The other versions of the looks with pictures.
    private static let indigo: [UInt32] = [0x16266F, 0x2A4BC8, 0xB07C20, 0x0F1A62]
    private static let others: [String: [UInt32]] = [
        "tw-black+": [0x2A2118, 0xB0231C, 0xC98F1F, 0x17140F], "tw-green+": [0x14382B, 0x1F8A5C, 0xB07C20, 0x0E5A3F], "tw-royal+": indigo, "tw-marble+": gold,
        "tw-red+": [0x8C0F18, 0xD23A3F, 0xB3214F, 0x6A0A10], "tw-gold+": gold, "tw-pearl+": bronze, "tw-wood+": [0x5A3418, 0x2C7A55, 0xA8692E, 0x3A2111],
        "tw-copper+": [0x8A4622, 0xD07A48, 0xB5653A, 0x5A2C14], "tw-mint+": [0xC8F2E7, 0x5FE3C4, 0x2FAE96, 0xFF9A78], "glass+": [0x2458C9, 0x6A4BE0, 0x0FA3B8, 0xC04AA8],
        "night+": [0xE0750F, 0xF59A2E, 0xB3520A, 0xFFB347], "mech+": [0xE05A16, 0xFF7A2E, 0x59616C, 0xC94C0A], "kairouan+": indigo, "arches+": indigo,
        "door+": [0x17337F, 0x2C5BCB, 0x5D8BF0, 0x12286A], "leaf+": gold, "marble+": gold,
    ]
    private static let onDark: [String: [UInt32]] = [
        "apple": [0x5AC8FA, 0x7D6BFF, 0xFF4FA3, 0xFF9F5A], "royal": [0xE8C77D, 0x5B7BFF, 0xFBE9B7, 0x3F66F0], "gilt": gold,
        "emerald": [0xC8FFD8, 0x35DD8B, 0x0FA89A, 0xB9E35A], "wine": [0xFFC3D8, 0xFF5C7F, 0xD8366A, 0xFF9B8A],
        "sea": [0x7DF3FF, 0x1FB4E0, 0x3B8BFF, 0x38D6C8], "sand": [0xF3E2BF, 0xDCB983, 0xC18A52, 0xFFE9C9],
    ]
    private static let onLight: [String: [UInt32]] = [
        "apple": [0x0A84FF, 0x5E5CE6, 0xE0307F, 0xF0732A], "royal": [0x132070, 0x2B45C9, 0xC08A2C, 0x8A6A1E], "gilt": [0x9A6C1C, 0xCF9F3F, 0x101754, 0xB8862B],
        "emerald": [0x0A5445, 0x12996F, 0x0FA89A, 0x5F9E1E], "wine": [0x66142B, 0xB3214F, 0xE0507A, 0x8F2B6A],
        "sea": [0x0F6387, 0x0A8FC0, 0x2267D8, 0x0F9D94], "sand": [0x6B4A2A, 0xA8743B, 0xC99A5B, 0x8A5A35],
    ]
}
