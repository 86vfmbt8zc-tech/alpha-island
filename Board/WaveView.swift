import UIKit

/// The voice while someone speaks: lines of light that lie almost flat in silence and rise and fall with what is said.
///
/// The lines are layers, and only their paths change with a frame, so nothing is painted on the main thread.
final class WaveView: UIView {
    private struct Line {
        let rise, waves, begins, speed, width: CGFloat
        let colour: UIColor
        let light = CAShapeLayer(), glow = CAShapeLayer()
    }

    private static func colour(_ dark: UInt32, _ light: UInt32) -> UIColor {
        UIColor {
            let c = $0.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(c >> 16 & 255) / 255, green: CGFloat(c >> 8 & 255) / 255, blue: CGFloat(c & 255) / 255, alpha: 1)
        }
    }

    private let lines = [
        Line(rise: 1, waves: 1.55, begins: 0, speed: 3.1, width: 2.4, colour: colour(0x5AC8FA, 0x0A8FE0)),
        Line(rise: 0.8, waves: 2.05, begins: 1.4, speed: -2.6, width: 2.2, colour: colour(0xBF5AF2, 0x9B3BDB)),
        Line(rise: 0.88, waves: 1.3, begins: 2.6, speed: 3.7, width: 2, colour: colour(0xFF375F, 0xF0285A)),
        Line(rise: 0.52, waves: 2.6, begins: 0.7, speed: -4.3, width: 1.5, colour: colour(0xFFFFFF, 0x3A3AC8)),
    ]
    private let ends = CAGradientLayer()
    private var link: CADisplayLink?
    /// How loud it is, and how high the lines stand: they rise at once and sink slowly.
    private var loud: CGFloat = 0, height: CGFloat = 0
    private var time: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        for l in lines {
            for (layer, width, strength) in [(l.glow, l.width + 6, 0.2), (l.light, l.width, 0.95)] as [(CAShapeLayer, CGFloat, Float)] {
                layer.fillColor = nil
                layer.lineWidth = width
                layer.lineCap = .round
                layer.lineJoin = .round
                layer.opacity = strength
                self.layer.addSublayer(layer)
            }
        }
        // Where all the lines meet they would end in a hard stroke.
        ends.colors = [UIColor.clear, .black, .black, .clear].map(\.cgColor)
        ends.locations = [0, 0.24, 0.76, 1]
        ends.startPoint = CGPoint(x: 0, y: 0.5)
        ends.endPoint = CGPoint(x: 1, y: 0.5)
        layer.mask = ends
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func push(_ rms: CGFloat) { loud = min(1, sqrt(max(0, rms)) * 2.4) }

    override var isHidden: Bool { didSet { if isHidden != oldValue { turn() } } }
    override func didMoveToWindow() { super.didMoveToWindow(); turn() }

    /// It moves only while someone can see it.
    private func turn() {
        link?.invalidate()
        link = nil
        guard !isHidden, window != nil else { return (loud, height) = (0, 0) }
        dress()
        link = CADisplayLink(target: self, selector: #selector(step))
        link?.add(to: .main, forMode: .common)
    }

    private func dress() {
        for l in lines {
            let c = l.colour.resolvedColor(with: traitCollection).cgColor
            (l.light.strokeColor, l.glow.strokeColor) = (c, c)
        }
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
        CATransaction.commit()
    }

    @objc private func step(_ k: CADisplayLink) {
        guard bounds.width > 0 else { return }
        let past = CGFloat(min(0.05, k.targetTimestamp - k.timestamp))
        time += past * (UIAccessibility.isReduceMotionEnabled ? 0.25 : 1)
        var heard = loud
        #if targetEnvironment(simulator)
        // The simulator hears nothing: a made-up voice, so that the pictures show what a real one does.
        if heard < 0.05 { heard = max(0, sin(time * 3.3) + 0.35) * (0.6 + 0.3 * sin(time * 17)) }
        #endif
        height += (heard - height) * min(1, past * (heard > height ? 26 : 8))
        let up = bounds.height / 2 - 5, count = 48
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for l in lines {
            let p = CGMutablePath(), rise = up * l.rise * (0.12 + 0.88 * height)
            for i in 0...count {
                let u = CGFloat(i) / CGFloat(count), fold = sin(.pi * u)
                let at = CGPoint(x: u * bounds.width, y: bounds.midY + rise * fold * fold * sin(2 * .pi * l.waves * u + l.begins + l.speed * time))
                if i == 0 { p.move(to: at) } else { p.addLine(to: at) }
            }
            (l.light.path, l.glow.path) = (p, p)
        }
        CATransaction.commit()
    }
}
