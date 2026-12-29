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
        let light: Light?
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
    /// One keyboard that wears a different look in each quarter: another look each time.
    static func medley(dark: Bool) -> UIImage? {
        let four = ["tw-royal", "leaf", "tw-red", "glass"].compactMap { thumb(Theme.named($0).worn(dark: dark).id) }
        guard let size = four.first?.size else { return nil }
        return UIGraphicsImageRenderer(size: size).image { c in
            let w = size.width / CGFloat(four.count)
            for (i, p) in four.enumerated() {
                c.cgContext.saveGState()
                c.clip(to: CGRect(x: CGFloat(i) * w, y: 0, width: w, height: size.height))
                p.draw(in: CGRect(origin: .zero, size: size))
                c.cgContext.restoreGState()
            }
        }
    }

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

    /// Whether its keys are round caps on a rim, as on a typewriter.
    var hasRim: Bool { (spec.parts[Kind.tool.rawValue]?.mid ?? 0) > 0 }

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

    /// Draws the same picture into the image that is being made, over a key at the place given.
    func draw(_ k: Kind, over r: CGRect, inset: CGSize = .zero, _ blend: CGBlendMode = .normal, _ alpha: CGFloat = 1) {
        guard let p = spec.parts[k.rawValue], let i = art[k.rawValue + "0"], r.width > 0 else { return }
        let f = r.height / p.cell, w = r.width + p.grow + 2 * p.pad, all = CGRect(x: r.midX - w / 2, y: r.midY - p.cy * f, width: w, height: p.h * f).insetBy(dx: inset.width, dy: inset.height)
        func put(_ from: CGRect, _ to: CGRect) { if let c = i.cropping(to: from) { UIImage(cgImage: c).draw(in: to, blendMode: blend, alpha: alpha) } }
        let high = CGFloat(i.height), wide = CGFloat(i.width)
        guard let cap = p.cap else { return put(CGRect(x: 0, y: 0, width: wide, height: high), all) }
        let c = (cap / p.w * wide).rounded(), e = cap * f
        put(CGRect(x: 0, y: 0, width: c, height: high), CGRect(x: all.minX, y: all.minY, width: e, height: all.height))
        put(CGRect(x: c, y: 0, width: wide - 2 * c, height: high), CGRect(x: all.minX + e, y: all.minY, width: all.width - 2 * e, height: all.height))
        put(CGRect(x: wide - c, y: 0, width: c, height: high), CGRect(x: all.maxX - e, y: all.minY, width: e, height: all.height))
    }

    /// Whether a letter key hides what lies under it. Some looks have their keys in the ground, and others are of glass.
    private(set) lazy var isSolid: Bool = {
        guard let i = art["let0"], let one = i.cropping(to: CGRect(x: i.width / 2, y: i.height / 2, width: 1, height: 1)) else { return false }
        var dot = [UInt8](repeating: 0, count: 4)
        let c = CGContext(data: &dot, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        c?.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return dot[3] > 240
    }()

    /// The colours of its lamps.
    var light: Light? { spec.light }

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

    /// The ink of a line as a shape, from the baseline upwards. CoreText measures and draws a line wrongly upside down
    /// where a font puts the dots of a letter on as marks; glyph by glyph everything is in its place.
    static func outline(_ line: CTLine) -> CGPath {
        let all = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let n = CTRunGetGlyphCount(run)
            guard n > 0, let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: n), places = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &places)
            for i in 0..<n {
                if let p = CTFontCreatePathForGlyph(font as! CTFont, glyphs[i], nil) { all.addPath(p, transform: CGAffineTransform(translationX: places[i].x, y: places[i].y)) }
            }
        }
        return all
    }

    /// Writes a letter or a word with its middle at a place. Arabic letters hang and rise so differently that they are brought
    /// most of the way to the middle by their own ink; digits and Latin letters share one line.
    func write(_ s: String, joined: (before: Bool, after: Bool) = (false, false), _ given: CGFloat, at c: CGPoint, room: CGFloat, ink: UIColor, kind: Kind, down: Bool, in ctx: CGContext) {
        func outline(_ size: CGFloat) -> CGPath { joined.before || joined.after ? Glyph.shape(s, joined, font(size)) : Self.outline(CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: font(size)]))) }
        var size = given
        var shape = outline(size)
        if shape.boundingBoxOfPath.width > room {
            size *= room / shape.boundingBoxOfPath.width
            shape = outline(size)
        }
        guard !shape.isEmpty else { return }
        let box = shape.boundingBoxOfPath
        let arabic = s.unicodeScalars.first.map { (0x0621...0x064A).contains($0.value) || (0x0671...0x06D3).contains($0.value) } ?? false
        var y = c.y + size * (arabic ? 0.2 : 0.345)
        // `box` counts upwards from the baseline.
        if arabic { y += (kind == .let ? spec.k : 0.85) * (c.y - (y - box.midY)) }
        let x = c.x - box.midX
        func put(_ dy: CGFloat, _ colour: UIColor?) {
            var place = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: x, ty: y + dy)
            guard let p = shape.copy(using: &place) else { return }
            ctx.addPath(p)
            guard let colour else { return ctx.clip() }
            ctx.setFillColor(colour.cgColor)
            ctx.fillPath()
        }
        ctx.saveGState()
        if let shade = spec.shade, !down, shade.on.contains(kind.rawValue) { put(1, Self.colour(shade.color)) }
        if let gilt = spec.gilt, kind == .let, let g = CGGradient(colorsSpace: nil, colors: gilt.map { Self.colour($0).cgColor } as CFArray, locations: [0, 0.55, 1]) {
            // Metal laid into the stone: a dark upper edge, then the shine.
            put(-0.6, Self.colour("#5d4312"))
            put(0, nil)
            ctx.drawLinearGradient(g, start: CGPoint(x: c.x - 1, y: c.y - 11), end: CGPoint(x: c.x + 2, y: c.y + 13), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        } else {
            put(0, ink)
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
        layer.addSublayer(picture)
        layer.addSublayer(sheet)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// The backdrop of a keyboard that is kept light on a dark phone, or dark on a light one: iOS draws that of the phone.
    var cover: UIColor? { didSet { if cover != oldValue { dress() } } }

    func dress() {
        let skin = Palette.skin
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.mask = skin == nil && cover == nil ? nil : outline
        if skin == nil { sheet.isHidden = true }
        backgroundColor = skin == nil ? cover : nil
        picture.contents = skin?.ground
        sheet.backgroundColor = skin?.sheet.cgColor
        CATransaction.commit()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let skin = Palette.skin, corners: (top: CGFloat, bottom: CGFloat) = skin?.corners ?? (top: 22, bottom: 12)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = bounds
        sheet.isHidden = page == nil || skin == nil
        // A look with a frame keeps it round the page.
        let framed = corners.bottom > 20, side: CGFloat = framed ? 7.5 : 0
        sheet.frame = CGRect(x: side, y: page ?? 0, width: bounds.width - 2 * side, height: bounds.height - (page ?? 0) - (framed ? 5 : 0))
        sheet.cornerRadius = framed ? 17 : 0
        sheet.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        outline.frame = bounds
        outline.path = Self.outline(bounds, corners).cgPath
        CATransaction.commit()
    }

    static func outline(_ bounds: CGRect, _ corners: (top: CGFloat, bottom: CGFloat)) -> UIBezierPath {
        let r = bounds.insetBy(dx: 2.5, dy: 0), a = corners.top, b = corners.bottom
        let p = UIBezierPath()
        p.move(to: CGPoint(x: r.minX, y: r.minY + a))
        p.addArc(withCenter: CGPoint(x: r.minX + a, y: r.minY + a), radius: a, startAngle: .pi, endAngle: 1.5 * .pi, clockwise: true)
        p.addArc(withCenter: CGPoint(x: r.maxX - a, y: r.minY + a), radius: a, startAngle: 1.5 * .pi, endAngle: 0, clockwise: true)
        p.addArc(withCenter: CGPoint(x: r.maxX - b, y: r.maxY - b), radius: b, startAngle: 0, endAngle: 0.5 * .pi, clockwise: true)
        p.addArc(withCenter: CGPoint(x: r.minX + b, y: r.maxY - b), radius: b, startAngle: 0.5 * .pi, endAngle: .pi, clockwise: true)
        p.close()
        return p
    }
}
