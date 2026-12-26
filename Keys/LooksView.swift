import UIKit

/// Where the look and the sound of the keyboard are chosen, on the keyboard itself: a tap puts one on at once.
final class LooksView: PageView {
    private let tabs: UISegmentedControl
    private let looks = Scroller(), sounds = Scroller()
    private let level = UIButton(type: .system)
    /// Says how much there is, since only a part is in sight.
    private let hint = UILabel()
    private var cards: [Card] = [], chips: [UIButton] = []
    private var theme: String, sound: String, loud: Int
    private let change: (_ theme: String, _ sound: String, _ loud: Int) -> Void
    private var began = false

    init(script: Script, theme: String, sound: String, loud: Int, onTab: @escaping (Tab) -> Void, _ change: @escaping (String, String, Int) -> Void) {
        tabs = Tab.control(.looks, onTab)
        (self.theme, self.sound, self.loud, self.change) = (theme, sound, loud, change)
        super.init(script: script)
        for s in [looks, sounds] {
            s.keepEdgesClear()
            s.showsHorizontalScrollIndicator = false
            s.alwaysBounceHorizontal = true
            s.delaysContentTouches = false
            addSubview(s)
        }
        for t in Theme.looks + Theme.all {
            let c = Card(t)
            c.addAction(UIAction { [weak self] _ in self?.wear(t.id) }, for: .touchUpInside)
            cards.append(c)
            looks.addSubview(c)
        }
        level.addAction(UIAction { [weak self] _ in self?.louder() }, for: .touchUpInside)
        level.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        level.accessibilityIdentifier = "loud"
        hint.text = "\(Theme.looks.count.formatted()) أشكال و\(Theme.all.count.formatted()) ألوان و\((Click.all.count - 1).formatted()) صوتًا، اسحب لترى البقية"
        hint.font = .systemFont(ofSize: 12.5)
        hint.textAlignment = .center
        hint.adjustsFontSizeToFitWidth = true
        addSubview(hint)
        addSubview(tabs)
        addSubview(level)
        dress()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func wear(_ id: String) {
        theme = id
        change(theme, sound, loud)
        dress()
        see(animated: true)
    }

    private func hear(_ id: String) {
        sound = id
        change(theme, sound, loud)
        dress()
        see(animated: true)
    }

    private func louder() {
        loud = (loud + 1) % 3
        change(theme, sound, loud)
        dress()
    }

    override func dress() {
        super.dress()
        for c in cards { c.dress(chosen: c.theme.id == theme) }
        for c in chips { c.removeFromSuperview() }
        chips = Click.all.map { s in
            let k = Self.key(s.name, 15, chosen: s.id == sound) { [weak self] in self?.hear(s.id) }
            k.accessibilityIdentifier = "sound.\(s.id.isEmpty ? "apple" : s.id)"
            sounds.addSubview(k)
            return k
        }
        hint.textColor = Palette.dim
        level.isHidden = sound.isEmpty
        level.tintColor = Palette.text
        level.setTitle(Click.levels[loud], for: .normal)
        level.accessibilityLabel = "قوة الصوت: \(Click.levels[loud])"
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m = Metrics.margin, h = Metrics.keyHeight(w), bar = Metrics.row(3, w)
        Tab.place(tabs, in: w)
        level.frame = CGRect(x: w - m - 64, y: bar, width: 64, height: h)
        // Two rows of sounds at the bottom, the looks in what is left.
        // Neither row ends with a whole card: the cut one says that there is more.
        let chip = CGSize(width: (w / 4.6 - 6).rounded(), height: 36), g: CGFloat = 6
        let low = 2 * chip.height + g
        sounds.frame = CGRect(x: 0, y: room.maxY - low, width: w, height: low)
        hint.frame = CGRect(x: m, y: 6, width: w - 2 * m, height: 16)
        looks.frame = CGRect(x: 0, y: 26, width: w, height: max(0, sounds.frame.minY - 30))
        // Everything begins at the right.
        let columns = CGFloat((chips.count + 1) / 2), wide = 2 * m + columns * chip.width + (columns - 1) * g
        for (i, c) in chips.enumerated() {
            c.frame = CGRect(x: wide - m - CGFloat(i / 2 + 1) * chip.width - CGFloat(i / 2) * g, y: CGFloat(i % 2) * (chip.height + g), width: chip.width, height: chip.height)
        }
        sounds.contentSize = CGSize(width: wide, height: low)
        let tall = looks.frame.height, card = CGSize(width: min(w / 3.4 - 10, (tall - 20) * 1.38).rounded(), height: tall)
        let all = 2 * m + CGFloat(cards.count) * card.width + CGFloat(cards.count - 1) * 10
        for (i, c) in cards.enumerated() { c.frame = CGRect(x: all - m - CGFloat(i + 1) * card.width - CGFloat(i) * 10, y: 0, width: card.width, height: card.height) }
        looks.contentSize = CGSize(width: all, height: tall)
        guard !began, w > 0 else { return }
        began = true
        // The chosen ones are in sight from the start.
        see(animated: false)
    }

    /// Brings the chosen look and sound to the middle, with their neighbours on both sides.
    private func see(animated: Bool) {
        if animated { layoutIfNeeded() }
        func show(_ s: UIScrollView, _ r: CGRect?) {
            let end = max(0, s.contentSize.width - s.bounds.width)
            s.setContentOffset(CGPoint(x: max(0, min(end, r.map { $0.midX - s.bounds.width / 2 } ?? end)), y: 0), animated: animated)
        }
        show(looks, cards.first { $0.theme.id == theme }?.frame)
        show(sounds, chips.indices.first { Click.all[$0].id == sound }.map { chips[$0].frame })
    }

    /// A small picture of the keyboard in a look, and its name.
    private final class Card: UIControl {
        let theme: Theme
        private let picture = UIImageView(), name = UILabel()

        init(_ t: Theme) {
            theme = t
            super.init(frame: .zero)
            picture.image = t.pictured ? Skin.thumb(t.id) : Self.drawing(t)
            picture.contentMode = .scaleAspectFill
            picture.clipsToBounds = true
            picture.layer.cornerRadius = 10
            picture.layer.cornerCurve = .continuous
            name.text = t.name
            name.textAlignment = .center
            name.adjustsFontSizeToFitWidth = true
            for v in [picture, name] { addSubview(v) }
            isAccessibilityElement = true
            accessibilityTraits = .button
            accessibilityLabel = t.name
            accessibilityIdentifier = "look.\(t.id)"
        }

        required init?(coder: NSCoder) { fatalError("not used") }

        func dress(chosen: Bool) {
            picture.layer.borderWidth = chosen ? 3 : 0
            picture.layer.borderColor = UIColor.systemBlue.cgColor
            name.textColor = chosen ? Palette.text : Palette.dim
            name.font = .systemFont(ofSize: 12.5, weight: chosen ? .semibold : .regular)
            accessibilityTraits = chosen ? [.button, .selected] : .button
        }

        override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.6 : 1 } }

        override func layoutSubviews() {
            super.layoutSubviews()
            picture.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - 20)
            name.frame = CGRect(x: 0, y: bounds.height - 18, width: bounds.width, height: 18)
        }

        /// The looks that only colour the keys need no picture: a few keys in their colour say it.
        private static func drawing(_ t: Theme) -> UIImage {
            let size = CGSize(width: 110, height: 80)
            return UIGraphicsImageRenderer(size: size).image { c in
                func colour(_ v: [Double]) -> UIColor { UIColor(red: v[0], green: v[1], blue: v[2], alpha: 1) }
                UIColor(white: 0.84, alpha: 1).setFill()
                c.fill(CGRect(origin: .zero, size: size))
                let key = t.key.map(colour) ?? .white, ink = t.key == nil ? UIColor.black : colour(t.ink)
                for (r, line) in ["ضصثقفغع", "شسيبلات", "ءظطذدز"].enumerated() {
                    for (i, l) in line.enumerated() where i < 6 {
                        let k = CGRect(x: 6 + CGFloat(i) * 16.8, y: 6 + CGFloat(r) * 23.6, width: 14, height: 20)
                        key.setFill()
                        UIBezierPath(roundedRect: k, cornerRadius: 3.5).fill()
                        Glyph.draw(String(l), size: 9.5, center: k.midX, baseline: k.midY + 2.5, color: ink, in: c.cgContext)
                    }
                }
            }
        }
    }
}
