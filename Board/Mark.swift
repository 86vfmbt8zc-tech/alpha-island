import UIKit

/// The signs on the strip that no set of symbols has. All but the first are templates: they take the ink of the look,
/// and what is cut out of them lets the button show through.
enum Mark {
    static let name = "settings"

    /// The door to the settings: an alef in the very middle of a golden star with eight points. It keeps its colours in every look.
    @MainActor static let settings: UIImage = {
        let side: CGFloat = 25
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { c in
            let ctx = c.cgContext
            ctx.scaleBy(x: side / 24, y: side / 24)
            let star = UIBezierPath()
            let far: CGFloat = 11.2, near = far * cos(.pi / 4) / cos(.pi / 8)
            for i in 0..<16 {
                let a = .pi * CGFloat(i) / 8, r = i % 2 == 0 ? far : near, p = CGPoint(x: 12 + r * sin(a), y: 12 - r * cos(a))
                if i == 0 { star.move(to: p) } else { star.addLine(to: p) }
            }
            star.close()
            star.lineJoinStyle = .round
            let gold = [UIColor(red: 0.984, green: 0.914, blue: 0.718, alpha: 1), UIColor(red: 0.878, green: 0.718, blue: 0.361, alpha: 1), UIColor(red: 0.659, green: 0.463, blue: 0.165, alpha: 1)]
            ctx.saveGState()
            star.addClip()
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: gold.map(\.cgColor) as CFArray, locations: [0, 0.45, 1]) {
                ctx.drawLinearGradient(g, start: CGPoint(x: 2, y: 1), end: CGPoint(x: 18, y: 23), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            ctx.restoreGState()
            UIColor(red: 0.078, green: 0.133, blue: 0.361, alpha: 1).setFill()
            alef(height: 12.6, at: CGPoint(x: 12, y: 12)).fill()
        }.withRenderingMode(.alwaysOriginal)
    }()

    /// أ as Reem Kufi draws it. A path, so that it can be set by its ink: a line of text would put it by its baseline.
    private static func alef(height: CGFloat, at c: CGPoint) -> UIBezierPath {
        let k = height / 1023
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + (x - 97) * k, y: c.y - (y - 506.5) * k) }
        let b = UIBezierPath()
        b.move(to: p(239, 58))
        for q in [(233, 36, 209.5, 20), (186, 4, 154.5, -2), (123, -8, 94, -1.5), (65, 5, 45, 27), (25, 49, 25, 89)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] { b.addQuadCurve(to: p(q.2, q.3), controlPoint: p(q.0, q.1)) }
        for l in [(25, 774), (144, 800), (144, 89)] as [(CGFloat, CGFloat)] { b.addLine(to: p(l.0, l.1)) }
        for q in [(144, 68, 155, 58.5), (166, 49, 182, 47.5), (198, 46, 214, 50), (230, 54, 239, 58)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] { b.addQuadCurve(to: p(q.2, q.3), controlPoint: p(q.0, q.1)) }
        b.close()
        b.move(to: p(37, 859))
        b.addLine(to: p(37, 892))
        for q in [(37, 911, 38, 922.5), (39, 934, 43, 949), (51, 979, 70, 998.5), (89, 1018, 128, 1018), (142, 1018, 161.5, 1009.5), (181, 1001, 191, 978), (185, 981, 165, 986), (145, 991, 131, 987), (115, 983, 108, 972.5), (101, 962, 100, 952.5), (99, 943, 99, 939), (99, 919, 109.5, 911), (120, 903, 134.5, 901.5), (149, 900, 161, 900)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] { b.addQuadCurve(to: p(q.2, q.3), controlPoint: p(q.0, q.1)) }
        for l in [(187, 900), (188, 859)] as [(CGFloat, CGFloat)] { b.addLine(to: p(l.0, l.1)) }
        b.close()
        b.move(to: p(-36, 850))
        for l in [(-6, 900), (234, 900), (204, 850)] as [(CGFloat, CGFloat)] { b.addLine(to: p(l.0, l.1)) }
        b.close()
        return b
    }

    /// Writes a letter with the middle of its ink at the place given: ع hangs lower than A stands high.
    @MainActor private static func write(_ t: String, _ size: CGFloat, _ weight: UIFont.Weight, at c: CGPoint, alpha: CGFloat = 1, cut: Bool = false, in ctx: CGContext) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: t, attributes: [
            .font: UIFont.systemFont(ofSize: size, weight: weight),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): UIColor(white: 0, alpha: alpha).cgColor,
        ]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        ctx.saveGState()
        if cut { ctx.setBlendMode(.destinationOut) }
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: c.x - ink.midX, y: c.y + ink.midY)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    /// Two cards: the Arabic letter first and in front, the Latin one behind it.
    @MainActor static let translation: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 28, height: 24)).image { c in
        let ctx = c.cgContext, front = CGRect(x: 11, y: 0.5, width: 16.5, height: 16.5)
        UIColor.black.set()
        let back = UIBezierPath(roundedRect: CGRect(x: 1, y: 7.5, width: 15.5, height: 15.5), cornerRadius: 4.4)
        back.lineWidth = 1.8
        back.stroke()
        write("A", 11, .bold, at: CGPoint(x: 6.9, y: 15.6), in: ctx)
        // The card in front keeps the one behind at a distance.
        ctx.setBlendMode(.clear)
        UIBezierPath(roundedRect: front.insetBy(dx: -1.6, dy: -1.6), cornerRadius: 6.2).fill()
        ctx.setBlendMode(.normal)
        UIBezierPath(roundedRect: front, cornerRadius: 4.8).fill()
        write("ع", 14.5, .bold, at: CGPoint(x: front.midX, y: front.midY), cut: true, in: ctx)
    }.withRenderingMode(.alwaysTemplate)

    /// A switch with both alphabets, the one in use lit.
    @MainActor static func letters(_ lit: Script) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 38, height: 21)).image { c in
            let ctx = c.cgContext, all = CGRect(x: 0.5, y: 1.5, width: 37, height: 18), arabic = lit == .arabic
            UIColor(white: 0, alpha: 0.2).setFill()
            UIBezierPath(roundedRect: all, cornerRadius: 9).fill()
            let knob = CGRect(x: arabic ? 19.5 : 2, y: 3, width: 16.5, height: 15)
            UIColor.black.setFill()
            UIBezierPath(roundedRect: knob, cornerRadius: 7.5).fill()
            for (letter, x, size, on) in [("A", 10.25, 11.5, !arabic), ("ع", 27.75, 13, arabic)] as [(String, CGFloat, CGFloat, Bool)] {
                write(letter, size, on ? .bold : .medium, at: CGPoint(x: x, y: all.midY), alpha: on ? 1 : 0.7, cut: on, in: ctx)
            }
        }.withRenderingMode(.alwaysTemplate)
    }
}
