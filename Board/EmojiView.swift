import CoreText
import UIKit

/// The emoji page: Apple does not lend its own to other keyboards.
final class EmojiView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    var onPick: ((String) -> Void)?
    var onDelete: (() -> Void)?
    var onLetters: (() -> Void)?

    private static let recentsKey = "lawha.emoji"
    private var recents = UserDefaults.standard.stringArray(forKey: recentsKey) ?? []
    private var shown: [String] = []
    private let flow = UICollectionViewFlowLayout()
    private lazy var grid = UICollectionView(frame: .zero, collectionViewLayout: flow)
    private let back = UIButton(type: .system)
    private let delete = UIButton(type: .system)
    private var tabs: [UIButton] = []
    private var tab = 0
    private var repeating: Timer?

    init(script: Script) {
        super.init(frame: .zero)
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)
        semanticContentAttribute = .forceLeftToRight

        flow.scrollDirection = .horizontal
        flow.minimumLineSpacing = 0
        flow.minimumInteritemSpacing = 0
        grid.backgroundColor = .clear
        grid.semanticContentAttribute = .forceLeftToRight
        grid.showsHorizontalScrollIndicator = false
        grid.keepEdgesClear()
        grid.register(Cell.self, forCellWithReuseIdentifier: "e")
        grid.dataSource = self
        grid.delegate = self
        addSubview(grid)

        back.setTitle(Layout.lettersLabel(script), for: .normal)
        back.titleLabel?.font = .systemFont(ofSize: 18)
        back.tintColor = .label
        back.accessibilityIdentifier = "letters"
        back.addAction(UIAction { [weak self] _ in self?.onLetters?() }, for: .touchUpInside)
        addSubview(back)

        let config = UIImage.SymbolConfiguration(pointSize: 17)
        let pages = [("clock", "المستخدمة أخيرًا")] + EmojiGroup.all.map { ($0.symbol, $0.name) }
        for (i, page) in pages.enumerated() {
            let b = UIButton(type: .system)
            b.setImage(UIImage(systemName: page.0, withConfiguration: config), for: .normal)
            b.accessibilityLabel = page.1
            b.addAction(UIAction { [weak self] _ in self?.open(i) }, for: .touchUpInside)
            tabs.append(b)
            addSubview(b)
        }

        delete.setImage(UIImage(systemName: "delete.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 19)), for: .normal)
        delete.tintColor = .label
        delete.accessibilityLabel = "حذف"
        delete.addAction(UIAction { [weak self] _ in self?.startDeleting() }, for: .touchDown)
        delete.addAction(UIAction { [weak self] _ in self?.repeating?.invalidate() }, for: [.touchUpInside, .touchUpOutside, .touchCancel])
        addSubview(delete)
        open(recents.count < 16 ? 1 : 0)          // a nearly empty first page is no help
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func startDeleting() {
        onDelete?()
        repeating?.invalidate()
        repeating = .scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self, self.window != nil else { return t.invalidate() }
                self.onDelete?()
            }
        }
        repeating?.fireDate = Date(timeIntervalSinceNow: 0.5)
    }

    private func open(_ i: Int) {
        tab = i
        shown = i == 0 ? recents : EmojiGroup.all[i - 1].emoji
        for (n, b) in tabs.enumerated() { b.tintColor = n == i ? .label : .tertiaryLabel }
        grid.reloadData()
        grid.setContentOffset(.zero, animated: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m = Metrics.margin
        let bar = Metrics.top + 3 * Metrics.pitch(w), h = Metrics.keyHeight(w)
        grid.frame = CGRect(x: 0, y: 2, width: w, height: bar - 6)
        let side = ((bar - 6) / 4).rounded(.down)
        if flow.itemSize.height != side {
            flow.itemSize = CGSize(width: (w - 2 * m) / 8, height: side)
            flow.sectionInset = UIEdgeInsets(top: 0, left: m, bottom: 0, right: m)
        }
        back.frame = CGRect(x: m, y: bar, width: 48, height: h)
        delete.frame = CGRect(x: w - m - 48, y: bar, width: 48, height: h)
        let step = (delete.frame.minX - back.frame.maxX) / CGFloat(tabs.count)
        for (i, b) in tabs.enumerated() { b.frame = CGRect(x: back.frame.maxX + CGFloat(i) * step, y: bar, width: step, height: h) }
    }

    func collectionView(_ c: UICollectionView, numberOfItemsInSection section: Int) -> Int { shown.count }

    func collectionView(_ c: UICollectionView, cellForItemAt i: IndexPath) -> UICollectionViewCell {
        let cell = c.dequeueReusableCell(withReuseIdentifier: "e", for: i)
        (cell as? Cell)?.face.emoji = shown[i.item]
        return cell
    }

    func collectionView(_ c: UICollectionView, didSelectItemAt i: IndexPath) {
        let e = shown[i.item]
        onPick?(e)
        recents.removeAll { $0 == e }
        recents.insert(e, at: 0)
        recents = Array(recents.prefix(40))
        UserDefaults.standard.set(recents, forKey: Self.recentsKey)
    }

    private final class Cell: UICollectionViewCell {
        let face = Face()
        override init(frame: CGRect) {
            super.init(frame: frame)
            face.frame = contentView.bounds
            face.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            contentView.addSubview(face)
        }
        required init?(coder: NSCoder) { fatalError("not used") }
        override var isHighlighted: Bool { didSet { face.alpha = isHighlighted ? 0.4 : 1 } }
    }

    private final class Face: UIView {
        var emoji = "" { didSet { if emoji != oldValue { setNeedsDisplay() } } }
        override init(frame: CGRect) {
            super.init(frame: frame)
            isOpaque = false
            contentMode = .redraw
        }
        required init?(coder: NSCoder) { fatalError("not used") }
        override func draw(_ rect: CGRect) {
            guard let ctx = UIGraphicsGetCurrentContext() else { return }
            EmojiInk.draw(emoji, in: bounds, ctx)
        }
    }
}

/// Draws emoji without keeping them. The system remembers the picture of every emoji it has ever drawn, about 50 KB
/// each, and never gives it back: a walk through all the pages takes 90 MB, and iOS closes a keyboard long before that.
/// So a private copy of the font does the drawing, and is thrown away with all it remembers every hundred emoji.
@MainActor enum EmojiInk {
    private static let size: CGFloat = 32
    private static let file = CTFontCopyAttribute(CTFontCreateWithName("AppleColorEmoji" as CFString, size, nil), kCTFontURLAttribute) as? URL
    private static var font: CTFont?
    private static var drawn = 0
    /// Whether the private copy really draws; asked once.
    private static let works: Bool = {
        guard let f = fresh(), let c = bitmap(40, 40) else { return false }
        write("😀", f, at: CGPoint(x: 2, y: 8), c)
        guard let data = c.data else { return false }
        let bytes = data.bindMemory(to: UInt8.self, capacity: c.bytesPerRow * 40)
        let inked = (0..<c.bytesPerRow * 40).reduce(0) { $0 + (bytes[$1] > 60 ? 1 : 0) }
        NSLog("lawha emoji: private font %@", inked > 800 ? "draws" : "draws nothing")
        return inked > 800
    }()

    static func forget() { font = nil; drawn = 0 }

    /// The file is mapped, not read, so it costs no memory of its own.
    private static func fresh() -> CTFont? {
        guard let file, let data = try? Data(contentsOf: file, options: .alwaysMapped),
              let first = (CTFontManagerCreateFontDescriptorsFromData(data as CFData) as? [CTFontDescriptor])?.first else { return nil }
        return CTFontCreateWithFontDescriptor(first, size, nil)
    }

    private static func bitmap(_ w: Int, _ h: Int) -> CGContext? {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    }

    private static func write(_ e: String, _ f: CTFont, at p: CGPoint, _ ctx: CGContext) {
        ctx.textPosition = p
        CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: e, attributes: [.init(kCTFontAttributeName as String): f])), ctx)
    }

    static func draw(_ e: String, in r: CGRect, _ ctx: CGContext) {
        autoreleasepool {
            guard works else { return plain(e, in: r, ctx) }
            if font == nil || drawn >= 100 { font = fresh(); drawn = 0 }
            guard let font else { return plain(e, in: r, ctx) }
            drawn += 1
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: e, attributes: [.init(kCTFontAttributeName as String): font]))
            var up: CGFloat = 0, down: CGFloat = 0
            let width = CTLineGetTypographicBounds(line, &up, &down, nil)
            ctx.saveGState()
            ctx.textMatrix = .identity
            ctx.translateBy(x: r.midX - width / 2, y: r.midY + (up - down) / 2)
            ctx.scaleBy(x: 1, y: -1)
            ctx.textPosition = .zero
            CTLineDraw(line, ctx)
            ctx.restoreGState()
        }
    }

    /// The ordinary way, through a picture of fewer pixels: the system then keeps a third as much.
    private static func plain(_ e: String, in r: CGRect, _ ctx: CGContext) {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 2
        let s = NSAttributedString(string: e, attributes: [.font: UIFont.systemFont(ofSize: size)])
        let box = s.size()
        UIGraphicsImageRenderer(size: r.size, format: f).image { _ in
            s.draw(at: CGPoint(x: r.width / 2 - box.width / 2, y: r.height / 2 - box.height / 2))
        }.draw(in: r)
    }
}

extension UIScrollView {
    /// iOS blurs whatever scrolls against an edge; on a page this small that hides a whole row.
    func keepEdgesClear() {
        contentInsetAdjustmentBehavior = .never
        if #available(iOS 26.0, *) {
            for e in [topEdgeEffect, bottomEdgeEffect, leftEdgeEffect, rightEdgeEffect] { e.isHidden = true }
        }
    }
}
