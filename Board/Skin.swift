import UIKit

/// A look made of pictures: a ground with no keys on it, and for each kind of key one picture at rest and one held down.
/// The letters are not in the pictures. They are written on top, in the look's own hand, so that every layout and every width works.
final class Skin {
    enum Kind: String { case `let`, num, fun, ent, bar, tool, act, gem }

    /// Sizes in points, measured on the picture.
    struct Part: Decodable {
        let w, h, pad: CGFloat
        /// Where the middle of the key lies in the picture, from the top.
        let cy: CGFloat
        /// How much wider than its key the drawn one is.
        let grow: CGFloat
        /// The middle of the face from the middle of the key, and how far it sinks.
        let mid, travel: CGFloat
        /// The height of the key it was drawn for.
        let cell: CGFloat
        /// The ends, which keep their shape while the middle stretches. Without them the whole picture stretches.
        let cap: CGFloat?
        let up, dn: Int?
    }

    private struct Spec: Decodable {
        let font, sheet, text: String
        let corners: [CGFloat]
        let inks: [String: [String]]
        let `let`, num, label, ent, tool, fit, k: CGFloat
        let gilt: [String]?
        let shade: Shade?
        let parts: [String: Part]
        struct Shade: Decodable { let color: String; let on: [String] }
    }

    let id: String
    private let spec: Spec
    private var art: [String: CGImage] = [:]
    let ground: CGImage?

    /// The pictures and the sounds lie in the keyboard only; the app reads them there.
    static let home: URL = {
        let own = Bundle.main.bundleURL
        return own.pathExtension == "appex" ? own : (Bundle.main.builtInPlugInsURL ?? own).appendingPathComponent("LawhaKeys.appex")
    }()

    init?(_ id: String) {
        let folder = Self.home.appendingPathComponent("Looks/\(id)")
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("look.json")), let s = try? JSONDecoder().decode(Spec.self, from: data) else { return nil }
        (self.id, spec) = (id, s)
        func picture(_ n: String, _ kind: String = "webp") -> CGImage? {
            guard let i = UIImage(contentsOfFile: folder.appendingPathComponent("\(n).\(kind)").path) else { return nil }
            // Unpacked now: at the first press it would come too late.
            return (i.preparingForDisplay() ?? i).cgImage
        }
        // The phone keeps a picture of this kind unpacked in less than half the memory.
        ground = picture("bg", "jpg")
        for (name, p) in s.parts {
            if p.up != nil { art["\(name)0"] = picture("\(name)0") }
            if p.dn != nil { art["\(name)1"] = picture("\(name)1") }
        }
    }

    static func thumb(_ id: String) -> UIImage? { UIImage(contentsOfFile: home.appendingPathComponent("Looks/\(id)/thumb.webp").path) }

    // MARK: Colours

    static func colour(_ hex: String) -> UIColor {
        let n = UInt32(hex.dropFirst(), radix: 16) ?? 0
        return UIColor(red: CGFloat(n >> 16 & 255) / 255, green: CGFloat(n >> 8 & 255) / 255, blue: CGFloat(n & 255) / 255, alpha: 1)
    }

    /// Words that lie on the ground itself, and the plain ground behind a page.
    private(set) lazy var text = Self.colour(spec.text)
    private(set) lazy var sheet = Self.colour(spec.sheet)
    /// Dark looks take the light forms of what the system draws, whatever the phone is set to.
    private(set) lazy var style: UIUserInterfaceStyle = {
        var white: CGFloat = 0
        sheet.getWhite(&white, alpha: nil)
        return white < 0.5 ? .dark : .light
    }()
    var corners: (top: CGFloat, bottom: CGFloat) { (spec.corners[0], spec.corners[1]) }

    func ink(_ k: Kind, _ down: Bool) -> UIColor {
        guard let c = spec.inks[k.rawValue] else { return text }
        return Self.colour(c[down ? 1 : 0])
    }

    /// How far the writing on a key lies below the middle of the key.
    func drop(_ k: Kind, _ down: Bool) -> CGFloat {
        guard let p = spec.parts[k.rawValue] else { return 0 }
        return p.mid + (down ? p.travel : 0)
    }

    // MARK: Pictures

    /// Puts the picture of a key where the key is. The place itself stays the keyboard's: touches go by it.
    func lay(_ k: Kind, _ down: Bool, _ layer: CALayer, over r: CGRect) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let p = spec.parts[k.rawValue], let i = art[k.rawValue + (down ? "1" : "0")], r.width > 0 else { return layer.contents = nil }
        let f = r.height / p.cell
        layer.contents = i
        layer.contentsScale = CGFloat(i.width) / p.w / f
        if let cap = p.cap {
            layer.contentsCenter = CGRect(x: cap / p.w, y: 0, width: max(0.001, 1 - 2 * cap / p.w), height: 1)
        } else {
            layer.contentsCenter = CGRect(x: 0, y: 0, width: 1, height: 1)
        }
        let w = k == .gem ? p.w * f : r.width + p.grow + 2 * p.pad
        layer.frame = CGRect(x: r.midX - w / 2, y: r.midY - p.cy * f, width: w, height: p.h * f)
    }

    var hasGem: Bool { spec.parts["gem"] != nil }

    // MARK: Writing

    private static var hands: [String: CTFontDescriptor] = [:]
    private var descriptor: CTFontDescriptor? {
        if let d = Self.hands[spec.font] { return d }
        let url = Self.home.appendingPathComponent("Looks/\(spec.font).ttf")
        guard let data = try? Data(contentsOf: url), let d = (CTFontManagerCreateFontDescriptorsFromData(data as CFData) as? [CTFontDescriptor])?.first else { return nil }
        Self.hands[spec.font] = d
        return d
    }
    func font(_ size: CGFloat) -> UIFont { descriptor.map { CTFontCreateWithFontDescriptor($0, size, nil) as UIFont } ?? .systemFont(ofSize: size, weight: .medium) }

    /// The size of what is written on each kind of key.
    func size(_ k: Kind, letter: Bool) -> CGFloat {
        switch k {
        case .let: spec.let
        case .num: spec.num
        case .ent: spec.ent
        case .tool, .act: spec.tool
        default: letter ? spec.let : spec.label
        }
    }
    /// The widest a letter may be before it is written smaller.
    var fit: CGFloat { spec.fit }

    /// Every glyph of a line with its place, from the baseline upwards.
    private static func glyphs(_ line: CTLine, _ each: (CTFont, CGGlyph, CGPoint) -> Void) {
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let n = CTRunGetGlyphCount(run)
            guard n > 0, let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] else { continue }
            var all = [CGGlyph](repeating: 0, count: n), places = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &all)
            CTRunGetPositions(run, CFRange(), &places)
            for i in 0..<n { each(font as! CTFont, all[i], places[i]) }
        }
    }

    /// The room the ink of a line takes. CoreText's own answer is wrong where a font puts the dots of a letter on as marks.
    private static func extent(_ line: CTLine) -> CGRect {
        var all = CGRect.null
        glyphs(line) { font, glyph, at in
            var one = glyph
            let r = CTFontGetBoundingRectsForGlyphs(font, .default, &one, nil, 1)
            if r.width > 0, r.height > 0 { all = all.union(r.offsetBy(dx: at.x, dy: at.y)) }
        }
        return all.isNull ? .zero : all
    }

    /// Writes a letter or a word with its middle at a place. Arabic letters hang and rise so differently that they are brought
    /// most of the way to the middle by their own ink; digits and Latin letters share one line.
    func write(_ s: String, _ given: CGFloat, at c: CGPoint, room: CGFloat, ink: UIColor, kind: Kind, down: Bool, in ctx: CGContext) {
        func line(_ size: CGFloat, _ colour: UIColor) -> (CTLine, CGRect) {
            let l = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [
                .font: font(size), NSAttributedString.Key(kCTForegroundColorAttributeName as String): colour.cgColor,
            ]))
            return (l, Self.extent(l))
        }
        var size = given
        var (words, box) = line(size, ink)
        if box.width > room {
            size *= room / box.width
            (words, box) = line(size, ink)
        }
        let arabic = s.unicodeScalars.first.map { (0x0621...0x064A).contains($0.value) || (0x0671...0x06D3).contains($0.value) } ?? false
        var y = c.y + size * (arabic ? 0.2 : 0.345)
        // `box` counts upwards from the baseline.
        if arabic { y += (kind == .let ? spec.k : 0.85) * (c.y - (y - box.midY)) }
        let x = c.x - box.midX
        ctx.saveGState()
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        func put(_ l: CTLine, _ dy: CGFloat) {
            ctx.textPosition = CGPoint(x: x, y: y + dy)
            CTLineDraw(l, ctx)
        }
        if let shade = spec.shade, !down, shade.on.contains(kind.rawValue) { put(line(size, Self.colour(shade.color)).0, 1) }
        if let gilt = spec.gilt, kind == .let, let g = CGGradient(colorsSpace: nil, colors: gilt.map { Self.colour($0).cgColor } as CFArray, locations: [0, 0.55, 1]) {
            // Metal laid into the stone: a dark upper edge, then the shine.
            put(line(size, Self.colour("#5d4312")).0, -0.6)
            ctx.translateBy(x: x, y: y)
            ctx.scaleBy(x: 1, y: -1)
            Self.glyphs(words) { font, glyph, at in
                var place = CGAffineTransform(translationX: at.x, y: at.y)
                if let p = CTFontCreatePathForGlyph(font, glyph, &place) { ctx.addPath(p) }
            }
            ctx.clip()
            ctx.scaleBy(x: 1, y: -1)
            ctx.translateBy(x: -x, y: -y)
            ctx.drawLinearGradient(g, start: CGPoint(x: c.x - 1, y: c.y - 11), end: CGPoint(x: c.x + 2, y: c.y + 13), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        } else {
            put(words, 0)
        }
        ctx.restoreGState()
    }
}

/// What lies under the whole keyboard when a look with pictures is on. It stands on the backdrop of the system like a thing on a table:
/// a keyboard cannot paint all of that backdrop, so it does not pretend to.
final class Ground: UIView {
    private let picture = CALayer()
    private let sheet = CALayer()
    private let outline = CAShapeLayer()
    /// Whether a page covers the keys, and from where on.
    var page: CGFloat? { didSet { if page != oldValue { setNeedsLayout() } } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isHidden = true
        layer.addSublayer(picture)
        layer.addSublayer(sheet)
        layer.mask = outline
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func dress() {
        let skin = Palette.skin
        isHidden = skin == nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.contents = skin?.ground
        sheet.backgroundColor = skin?.sheet.cgColor
        CATransaction.commit()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let skin = Palette.skin else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = bounds
        sheet.isHidden = page == nil
        // A look with a frame keeps it round the page.
        let framed = skin.corners.bottom > 20, side: CGFloat = framed ? 7.5 : 0
        sheet.frame = CGRect(x: side, y: page ?? 0, width: bounds.width - 2 * side, height: bounds.height - (page ?? 0) - (framed ? 5 : 0))
        sheet.cornerRadius = framed ? 17 : 0
        sheet.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        outline.frame = bounds
        let r = bounds.insetBy(dx: 2.5, dy: 0), a = skin.corners.top, b = skin.corners.bottom
        let p = UIBezierPath()
        p.move(to: CGPoint(x: r.minX, y: r.minY + a))
        p.addArc(withCenter: CGPoint(x: r.minX + a, y: r.minY + a), radius: a, startAngle: .pi, endAngle: 1.5 * .pi, clockwise: true)
        p.addArc(withCenter: CGPoint(x: r.maxX - a, y: r.minY + a), radius: a, startAngle: 1.5 * .pi, endAngle: 0, clockwise: true)
        p.addArc(withCenter: CGPoint(x: r.maxX - b, y: r.maxY - b), radius: b, startAngle: 0, endAngle: 0.5 * .pi, clockwise: true)
        p.addArc(withCenter: CGPoint(x: r.minX + b, y: r.maxY - b), radius: b, startAngle: 0.5 * .pi, endAngle: .pi, clockwise: true)
        p.close()
        outline.path = p.cgPath
        CATransaction.commit()
    }
}
