import UIKit

/// The wallet: cards of what was copied, in the place of the keys. A tap uses one; holding one lets it be dragged into the app.
final class ClipsView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UICollectionViewDragDelegate {
    var onUse: ((Clip) -> Void)?
    var onLetters: (() -> Void)?
    var onTab: ((Tab) -> Void)?

    private final class Flow: UICollectionViewFlowLayout {
        override var flipsHorizontallyInOppositeLayoutDirection: Bool { true }
    }

    private let clips = Clips.shared
    private let flow = Flow()
    private lazy var grid = UICollectionView(frame: .zero, collectionViewLayout: flow)
    private let back = UIButton(type: .system)
    private let edit = UIButton(type: .system)
    private let clear = UIButton(type: .system)
    private let hide = UIButton(type: .system)
    private lazy var tabs = Tab.control(.wallet) { [weak self] in self?.onTab?($0) }
    private let empty = UILabel()
    private var editing = false { didSet { refresh() } }

    init(script: Script) {
        super.init(frame: .zero)
        clips.load()
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)
        flow.minimumInteritemSpacing = 6
        flow.minimumLineSpacing = 6
        grid.semanticContentAttribute = .forceRightToLeft
        grid.backgroundColor = .clear
        grid.keepEdgesClear()
        grid.alwaysBounceVertical = true
        grid.register(Card.self, forCellWithReuseIdentifier: "c")
        grid.dataSource = self
        grid.delegate = self
        grid.dragDelegate = self
        grid.dragInteractionEnabled = true
        grid.accessibilityIdentifier = "cards"
        addSubview(grid)

        back.setTitle(Layout.lettersLabel(script), for: .normal)
        back.titleLabel?.font = .systemFont(ofSize: 18)
        back.accessibilityIdentifier = "letters"
        back.addAction(UIAction { [weak self] _ in self?.onLetters?() }, for: .touchUpInside)
        edit.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        edit.accessibilityIdentifier = "edit"
        edit.addAction(UIAction { [weak self] _ in self?.editing.toggle() }, for: .touchUpInside)
        clear.setTitle("مسح غير المثبّت", for: .normal)
        clear.titleLabel?.font = .systemFont(ofSize: 16)
        clear.setTitleColor(.systemRed, for: .normal)
        clear.addAction(UIAction { [weak self] _ in
            self?.clips.clear()
            self?.editing = false
        }, for: .touchUpInside)
        hide.accessibilityIdentifier = "hide pictures"
        hide.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.clips.hidesPictures.toggle()
            self.editing = false
        }, for: .touchUpInside)
        for b in [back, edit, hide] { b.tintColor = Palette.text }
        empty.font = .systemFont(ofSize: 15)
        empty.textColor = Palette.dim
        empty.textAlignment = .center
        empty.numberOfLines = 0
        for v in [back, edit, clear, hide, tabs, empty] { addSubview(v) }
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func refresh() {
        let any = !clips.shown.isEmpty
        // With the pictures hidden there must be a way to bring them back, even when nothing else is here.
        let can = any || clips.hidesPictures
        if !can, editing { editing = false; return }
        edit.setTitle(editing ? "تم" : "تعديل", for: .normal)
        edit.isHidden = !can
        clear.isHidden = !editing || clips.shown.allSatisfy(\.pinned)
        hide.isHidden = !editing
        var c = UIButton.Configuration.plain()
        c.contentInsets = .zero
        c.imagePadding = 5
        c.image = UIImage(systemName: clips.hidesPictures ? "eye" : "eye.slash", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium))
        c.attributedTitle = AttributedString(clips.hidesPictures ? "إظهار الصور" : "إخفاء الصور", attributes: .init([.font: UIFont.systemFont(ofSize: 16)]))
        c.baseForegroundColor = Palette.text
        hide.configuration = c
        empty.text = clips.hidesPictures ? "الصور مخفية. انسخ نصًا وتجده هنا." : "انسخ نصًا أو صورة من أي تطبيق، وتجدها هنا."
        tabs.isHidden = editing
        empty.isHidden = any
        // New cards under a finger that is dragging one would end the drag.
        if !grid.hasActiveDrag { grid.reloadData() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m = Metrics.margin
        let bar = Metrics.row(3, w), h = Metrics.keyHeight(w)
        grid.frame = CGRect(x: 0, y: 0, width: w, height: bar - 4)
        flow.sectionInset = UIEdgeInsets(top: 4, left: m, bottom: 6, right: m)
        flow.itemSize = CGSize(width: ((w - 2 * m - 12) / 3).rounded(.down), height: 74)
        empty.frame = grid.frame.insetBy(dx: 40, dy: 20)
        back.frame = CGRect(x: m, y: bar, width: 56, height: h)
        edit.frame = CGRect(x: w - m - 64, y: bar, width: 64, height: h)
        Tab.place(tabs, in: w)
        let middle = CGRect(x: 66, y: bar, width: w - 66 - 72, height: h)
        hide.frame = CGRect(x: middle.midX, y: bar, width: middle.width / 2, height: h)
        clear.frame = CGRect(x: middle.minX, y: bar, width: middle.width / 2, height: h)
    }

    // MARK: Cards

    func collectionView(_ c: UICollectionView, numberOfItemsInSection s: Int) -> Int { clips.shown.count }

    func collectionView(_ c: UICollectionView, cellForItemAt i: IndexPath) -> UICollectionViewCell {
        let cell = c.dequeueReusableCell(withReuseIdentifier: "c", for: i)
        guard let card = cell as? Card, clips.shown.indices.contains(i.item) else { return cell }
        let clip = clips.shown[i.item]
        card.fill(clip, clips.picture(clip), editing: editing)
        card.onPin = { [weak self] in
            self?.clips.pin(clip)
            self?.refresh()
        }
        card.onRemove = { [weak self] in
            self?.clips.remove(clip)
            self?.refresh()
        }
        return card
    }

    func collectionView(_ c: UICollectionView, didSelectItemAt i: IndexPath) {
        guard !editing, clips.shown.indices.contains(i.item) else { return }
        onUse?(clips.shown[i.item])
    }

    // MARK: Dragging

    func collectionView(_ c: UICollectionView, itemsForBeginning session: UIDragSession, at i: IndexPath) -> [UIDragItem] {
        guard !editing, clips.shown.indices.contains(i.item) else { return [] }
        return [UIDragItem(itemProvider: Self.provider(clips.shown[i.item]))]
    }

    static func provider(_ clip: Clip) -> NSItemProvider {
        guard let type = clip.type else { return NSItemProvider(object: (clip.text ?? "") as NSString) }
        let p = NSItemProvider()
        let url = Clips.shared.file(clip)
        p.registerDataRepresentation(forTypeIdentifier: type, visibility: .all) { done in
            done(try? Data(contentsOf: url), nil)
            return nil
        }
        return p
    }

    private final class Card: UICollectionViewCell {
        var onPin: (() -> Void)?
        var onRemove: (() -> Void)?
        private let label = UILabel()
        private let picture = UIImageView()
        private let pinned = UIImageView(image: UIImage(systemName: "pin.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10)))
        private let pin = UIButton(type: .system)
        private let remove = UIButton(type: .system)

        override init(frame: CGRect) {
            super.init(frame: frame)
            contentView.backgroundColor = Palette.key
            contentView.layer.cornerRadius = 11
            contentView.layer.cornerCurve = .continuous
            contentView.clipsToBounds = true
            label.numberOfLines = 4
            label.font = .systemFont(ofSize: 13)
            label.textColor = Palette.ink
            picture.contentMode = .scaleAspectFill
            pinned.tintColor = Palette.theme.key == nil ? .secondaryLabel : Palette.ink.withAlphaComponent(0.6)
            pin.configuration = Self.round("pin.fill", .systemBlue)
            remove.configuration = Self.round("trash", .systemRed)
            pin.addAction(UIAction { [weak self] _ in self?.onPin?() }, for: .touchUpInside)
            remove.addAction(UIAction { [weak self] _ in self?.onRemove?() }, for: .touchUpInside)
            pin.accessibilityLabel = "تثبيت"
            remove.accessibilityLabel = "حذف"
            for v in [picture, label, pinned, pin, remove] { contentView.addSubview(v) }
        }

        required init?(coder: NSCoder) { fatalError("not used") }

        private static func round(_ symbol: String, _ color: UIColor) -> UIButton.Configuration {
            var c = UIButton.Configuration.filled()
            c.image = UIImage(systemName: symbol)
            c.preferredSymbolConfigurationForImage = .init(pointSize: 14, weight: .semibold)
            c.baseBackgroundColor = color
            c.baseForegroundColor = .white
            c.cornerStyle = .capsule
            c.contentInsets = .zero
            return c
        }

        func fill(_ c: Clip, _ image: UIImage?, editing: Bool) {
            label.text = c.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? (image == nil ? "صورة" : nil)
            picture.image = image
            pinned.isHidden = !c.pinned || editing
            pin.isHidden = !editing
            remove.isHidden = !editing
            pin.configuration?.image = UIImage(systemName: c.pinned ? "pin.slash.fill" : "pin.fill")
            label.alpha = editing ? 0.35 : 1
            picture.alpha = editing ? 0.35 : 1
            isAccessibilityElement = !editing
            accessibilityLabel = c.text ?? "صورة"
            accessibilityIdentifier = c.type == nil ? "card.text" : "card.picture"
            setNeedsLayout()
        }

        override var isHighlighted: Bool { didSet { contentView.alpha = isHighlighted ? 0.6 : 1 } }

        override func layoutSubviews() {
            super.layoutSubviews()
            let b = contentView.bounds
            picture.frame = b
            let fits = label.sizeThatFits(CGSize(width: b.width - 18, height: b.height - 12))
            label.frame = CGRect(x: 9, y: 7, width: b.width - 18, height: min(fits.height, b.height - 12))
            pinned.frame = CGRect(x: 6, y: b.height - 18, width: 12, height: 12)
            pin.frame = CGRect(x: b.midX + 6, y: b.midY - 18, width: 36, height: 36)
            remove.frame = CGRect(x: b.midX - 42, y: b.midY - 18, width: 36, height: 36)
        }
    }
}
