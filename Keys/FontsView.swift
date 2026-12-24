import CoreText
import UIKit

/// Writes a text as a picture in one of the classical Arabic hands.
/// No keyboard can choose the font of another app's text field, and Unicode has no second set of Arabic letters
/// as it has for Latin; a picture is the only way such writing reaches a chat.
enum Scribe {
    struct Hand {
        let name: String
        /// A font of ours by its file, or one of Apple's by its name.
        var file: String?
        var apple: String?
        /// Some are drawn much smaller than others at the same size.
        var scale: CGFloat = 1
    }

    private static let all = [
        Hand(name: "نسخ", file: "amiri-400"), Hand(name: "ثلث", apple: "DiwanThuluth", scale: 1.45),
        Hand(name: "رقعة", file: "aref-ruqaa-400", scale: 1.1), Hand(name: "كوفي", file: "reem-kufi-700"),
        Hand(name: "نسخ آبل", apple: "DecoTypeNaskh", scale: 1.2), Hand(name: "فارسي", apple: "Farisi", scale: 1.2),
        Hand(name: "كوفي مزخرف", apple: "DiwanKufi"), Hand(name: "نستعليق", apple: "NotoNastaliqUrdu", scale: 0.9),
        Hand(name: "نسخ عريض", file: "amiri-700"), Hand(name: "رقعة عريضة", file: "rakkas-400", scale: 1.1),
        Hand(name: "مصحفي", apple: "DiwanMishafi", scale: 1.5), Hand(name: "كوفي قديم", file: "qahiri-400", scale: 1.15),
        Hand(name: "فرح", apple: "Farah", scale: 1.1), Hand(name: "وسيم", apple: "Waseem", scale: 1.1), Hand(name: "حر", file: "marhey-400"),
    ]

    /// Those this phone can write right now.
    static var hands: [Hand] { all.filter { $0.apple.map(AppleFonts.has) ?? true } }

    /// Paper and ink. Never transparent: some apps would put the letters on black.
    struct Look {
        let name: String
        let paper: UIColor
        let ink: UIColor
    }

    static let looks = [
        Look(name: "أبيض", paper: .white, ink: UIColor(white: 0.07, alpha: 1)),
        Look(name: "أسود", paper: UIColor(white: 0.07, alpha: 1), ink: UIColor(red: 0.96, green: 0.94, blue: 0.91, alpha: 1)),
        Look(name: "أزرق وذهبي", paper: UIColor(red: 0.059, green: 0.102, blue: 0.384, alpha: 1), ink: UIColor(red: 0.89, green: 0.76, blue: 0.48, alpha: 1)),
    ]

    static func font(_ h: Hand, _ size: CGFloat) -> UIFont {
        let size = size * h.scale
        if let n = h.apple { return CTFontCreateWithName(n as CFString, size, nil) as UIFont }
        guard let url = Bundle(for: FontsView.self).url(forResource: h.file, withExtension: "ttf"),
              let d = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first else { return .systemFont(ofSize: size) }
        return CTFontCreateWithFontDescriptor(d, size, nil) as UIFont
    }

    private static let edge: CGFloat = 64

    /// The picture is cut to the letters: a few words become a large, close one, a long text a page as wide as a phone's screen.
    static func picture(_ text: String, _ h: Hand, _ look: Look) -> Data {
        let text = String(text.prefix(400))
        let size: CGFloat = text.count <= 14 ? 170 : text.count <= 32 ? 120 : 88
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .init(kCTFontAttributeName as String): font(h, size) as CTFont, .init(kCTForegroundColorAttributeName as String): look.ink.cgColor,
        ]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        guard !text.contains("\n"), !ink.isEmpty, ink.width <= 1100 else { return page(text, h, look) }
        return paper(CGSize(width: (ink.width + 2 * edge).rounded(.up), height: (ink.height + 2 * edge).rounded(.up)), look) { c in
            c.textMatrix = .identity
            c.translateBy(x: edge - ink.minX, y: edge + ink.maxY)
            c.scaleBy(x: 1, y: -1)
            c.textPosition = .zero
            CTLineDraw(line, c)
        }
    }

    private static func page(_ text: String, _ h: Hand, _ look: Look) -> Data {
        let p = NSMutableParagraphStyle()
        p.baseWritingDirection = .rightToLeft
        p.alignment = .center
        p.lineSpacing = 10
        let s = NSAttributedString(string: text, attributes: [.font: font(h, 88), .foregroundColor: look.ink, .paragraphStyle: p])
        let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        let box = s.boundingRect(with: CGSize(width: 940, height: 6000), options: options, context: nil)
        let size = CGSize(width: box.width.rounded(.up) + 2 * edge, height: box.height.rounded(.up) + 2 * edge)
        return paper(size, look) { _ in
            s.draw(with: CGRect(x: edge, y: edge, width: size.width - 2 * edge, height: size.height - 2 * edge), options: options, context: nil)
        }
    }

    private static func paper(_ size: CGSize, _ look: Look, _ write: (CGContext) -> Void) -> Data {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: size, format: f).pngData { c in
            look.paper.setFill()
            c.fill(CGRect(origin: .zero, size: size))
            write(c.cgContext)
        }
    }
}

/// The line being written, shown in every hand, in the place of the keys. A tap makes a picture of it; holding one drags it into the app.
final class FontsView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UICollectionViewDragDelegate {
    var onPick: ((Data) -> Void)?
    var onLetters: (() -> Void)?
    var onWallet: (() -> Void)?

    private final class Flow: UICollectionViewFlowLayout {
        override var flipsHorizontallyInOppositeLayoutDirection: Bool { true }
    }

    private let text: String
    private var hands = Scribe.hands
    private let flow = Flow()
    private lazy var grid = UICollectionView(frame: .zero, collectionViewLayout: flow)
    private let back = UIButton(type: .system)
    private let tabs = UISegmentedControl(items: ["المحفظة", "الخطوط"])
    private let colour = UIButton(type: .custom)
    private static let lookKey = "lawha.look"
    private var look = min(max(0, UserDefaults.standard.integer(forKey: lookKey)), Scribe.looks.count - 1)

    init(script: Script, text: String) {
        self.text = text
        super.init(frame: .zero)
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)
        flow.minimumInteritemSpacing = 6
        flow.minimumLineSpacing = 6
        grid.semanticContentAttribute = .forceRightToLeft
        grid.backgroundColor = .clear
        grid.keepEdgesClear()
        grid.alwaysBounceVertical = true
        grid.register(Card.self, forCellWithReuseIdentifier: "f")
        grid.dataSource = self
        grid.delegate = self
        grid.dragDelegate = self
        grid.dragInteractionEnabled = true
        addSubview(grid)

        back.setTitle(Layout.lettersLabel(script), for: .normal)
        back.titleLabel?.font = .systemFont(ofSize: 18)
        back.tintColor = .label
        back.addAction(UIAction { [weak self] _ in self?.onLetters?() }, for: .touchUpInside)
        tabs.semanticContentAttribute = .forceRightToLeft
        tabs.selectedSegmentIndex = 1
        tabs.addAction(UIAction { [weak self] _ in self?.onWallet?() }, for: .valueChanged)
        colour.addAction(UIAction { [weak self] _ in self?.nextLook() }, for: .touchUpInside)
        for v in [back, tabs, colour] { addSubview(v) }
        showLook()
        AppleFonts.fetch { [weak self] in
            self?.hands = Scribe.hands
            self?.grid.reloadData()
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func nextLook() {
        look = (look + 1) % Scribe.looks.count
        UserDefaults.standard.set(look, forKey: Self.lookKey)
        showLook()
        grid.reloadData()
    }

    /// The button is a drop of the paper's colour with the ink inside.
    private func showLook() {
        let l = Scribe.looks[look]
        colour.setImage(UIGraphicsImageRenderer(size: CGSize(width: 28, height: 28)).image { c in
            let r = CGRect(x: 1, y: 1, width: 26, height: 26)
            l.paper.setFill()
            c.cgContext.fillEllipse(in: r)
            UIColor.systemGray.setStroke()
            c.cgContext.strokeEllipse(in: r)
            l.ink.setFill()
            c.cgContext.fillEllipse(in: r.insetBy(dx: 8, dy: 8))
        }, for: .normal)
        colour.accessibilityLabel = "اللون: \(l.name)"
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m = Metrics.margin
        let bar = Metrics.row(3, w), h = Metrics.keyHeight(w)
        grid.frame = CGRect(x: 0, y: 0, width: w, height: bar - 4)
        flow.sectionInset = UIEdgeInsets(top: 4, left: m, bottom: 6, right: m)
        flow.itemSize = CGSize(width: ((w - 2 * m - 6) / 2).rounded(.down), height: 64)
        back.frame = CGRect(x: m, y: bar, width: 56, height: h)
        colour.frame = CGRect(x: w - m - 56, y: bar, width: 56, height: h)
        tabs.frame = CGRect(x: w / 2 - 95, y: bar + h / 2 - 16, width: 190, height: 32)
    }

    func collectionView(_ c: UICollectionView, numberOfItemsInSection s: Int) -> Int { hands.count }

    func collectionView(_ c: UICollectionView, cellForItemAt i: IndexPath) -> UICollectionViewCell {
        let cell = c.dequeueReusableCell(withReuseIdentifier: "f", for: i)
        (cell as? Card)?.fill(text.isEmpty ? "السلام عليكم" : text, hands[i.item], Scribe.looks[look])
        return cell
    }

    func collectionView(_ c: UICollectionView, didSelectItemAt i: IndexPath) {
        onPick?(Scribe.picture(text, hands[i.item], Scribe.looks[look]))
    }

    func collectionView(_ c: UICollectionView, itemsForBeginning session: UIDragSession, at i: IndexPath) -> [UIDragItem] {
        guard !text.isEmpty else { return [] }
        let data = Scribe.picture(text, hands[i.item], Scribe.looks[look])
        let p = NSItemProvider()
        p.registerDataRepresentation(forTypeIdentifier: "public.png", visibility: .all) { done in
            done(data, nil)
            return nil
        }
        return [UIDragItem(itemProvider: p)]
    }

    private final class Card: UICollectionViewCell {
        private let line = UILabel()
        private let name = UILabel()

        override init(frame: CGRect) {
            super.init(frame: frame)
            contentView.layer.cornerRadius = 11
            contentView.layer.cornerCurve = .continuous
            contentView.clipsToBounds = true
            line.textAlignment = .center
            line.adjustsFontSizeToFitWidth = true
            line.minimumScaleFactor = 0.4
            line.lineBreakMode = .byTruncatingTail
            name.font = .systemFont(ofSize: 10, weight: .medium)
            name.textAlignment = .right
            contentView.addSubview(line)
            contentView.addSubview(name)
        }

        required init?(coder: NSCoder) { fatalError("not used") }

        func fill(_ text: String, _ h: Scribe.Hand, _ look: Scribe.Look) {
            contentView.backgroundColor = look.paper
            line.font = Scribe.font(h, 30)
            line.textColor = look.ink
            line.text = text.replacingOccurrences(of: "\n", with: " ")
            name.text = h.name
            name.textColor = look.ink.withAlphaComponent(0.6)
            isAccessibilityElement = true
            accessibilityLabel = "خط \(h.name)"
        }

        override var isHighlighted: Bool { didSet { contentView.alpha = isHighlighted ? 0.6 : 1 } }

        override func layoutSubviews() {
            super.layoutSubviews()
            let b = contentView.bounds
            line.frame = CGRect(x: 10, y: 0, width: b.width - 20, height: b.height - 12)
            name.frame = CGRect(x: 10, y: b.height - 17, width: b.width - 20, height: 13)
        }
    }
}
