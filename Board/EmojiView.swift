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
        (cell as? Cell)?.label.text = shown[i.item]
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
        let label = UILabel()
        override init(frame: CGRect) {
            super.init(frame: frame)
            label.font = .systemFont(ofSize: 32)
            label.textAlignment = .center
            label.frame = contentView.bounds
            label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            contentView.addSubview(label)
        }
        required init?(coder: NSCoder) { fatalError("not used") }
        override var isHighlighted: Bool { didSet { label.alpha = isHighlighted ? 0.4 : 1 } }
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
