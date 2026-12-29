import UIKit

/// Where the look of the keyboard, the moves of its keys, their sound or how they are felt are chosen, on the keyboard itself: a tap puts one on at once.
final class LooksView: PageView {
    /// What the keyboard wears.
    struct Wear: Equatable { var theme, sound: String, loud: Int, motion: String, shade: Int, touch: String, force: Int }

    /// Which of the four this page is.
    private let part: Tab
    private let level = UISegmentedControl(items: Click.levels), force = UISegmentedControl(items: Touch.levels)
    private let shade = UISegmentedControl(items: Shade.allCases.map(\.name))
    private let looks = Scroller()
    private var cards: [Card] = [], moves: [UIButton] = [], sounds: [UIButton] = [], touches: [UIButton] = []
    private var now: Wear
    private let change: (Wear) -> Void
    /// Shows the move over the button that chose it.
    var onShow: ((CGRect, String) -> Void)?
    /// A touch is tried: the key that names it goes down, or up.
    var onTry: ((String, Bool) -> Void)?
    private var began = false

    init(_ part: Tab, script: Script, now: Wear, _ change: @escaping (Wear) -> Void) {
        (self.part, self.now, self.change) = (part, now, change)
        super.init(script: script)
        isTab = true
        looks.keepEdgesClear()
        looks.showsHorizontalScrollIndicator = false
        looks.alwaysBounceHorizontal = true
        looks.delaysContentTouches = false
        addSubview(looks)
        // Only what is seen is made: the page has to be there with the tap.
        for t in part == .looks ? [Theme(id: Theme.any, name: "كل مرة شكل")] + Theme.looks + Theme.all : [] {
            let c = Card(t)
            c.addAction(UIAction { [weak self] _ in self?.put { $0.theme = t.id } }, for: .touchUpInside)
            cards.append(c)
            looks.addSubview(c)
        }
        level.semanticContentAttribute = .forceRightToLeft
        level.accessibilityIdentifier = "loud"
        level.accessibilityLabel = "قوة الصوت"
        level.addAction(UIAction { [weak self] _ in if let self { self.put { $0.loud = self.level.selectedSegmentIndex } } }, for: .valueChanged)
        addSubview(level)
        force.semanticContentAttribute = .forceRightToLeft
        force.accessibilityIdentifier = "force"
        force.accessibilityLabel = "قوة الاهتزاز"
        force.addAction(UIAction { [weak self] _ in if let self { self.put { $0.force = self.force.selectedSegmentIndex } } }, for: .valueChanged)
        addSubview(force)
        shade.semanticContentAttribute = .forceRightToLeft
        shade.accessibilityIdentifier = "shade"
        shade.accessibilityLabel = "فاتح أو داكن"
        shade.addAction(UIAction { [weak self] _ in if let self { self.put { $0.shade = self.shade.selectedSegmentIndex } } }, for: .valueChanged)
        addSubview(shade)
        dress()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func put(_ f: (inout Wear) -> Void) {
        f(&now)
        change(now)
        dress()
        see(animated: true)
    }

    private func move(_ id: String, _ name: String) {
        put { $0.motion = id }
        guard !id.isEmpty, let k = moves.first(where: { $0.accessibilityIdentifier == "move.\(id)" }) else { return }
        layoutIfNeeded()
        // Words that begin with the article are better known by the letter after it.
        onShow?(k.frame, String(name.first ?? "ا"))
    }

    override func dress() {
        super.dress()
        for c in cards { c.dress(chosen: c.theme.id == now.theme) }
        for k in moves + sounds + touches { k.removeFromSuperview() }
        moves = part != .moves ? [] : ([(Move.any, "كل مرة حركة"), ("", "بلا حركة")] + Move.allCases.map { ($0.id, $0.name) }).map { id, name in
            let k = Self.key(name, 12.5, chosen: id == now.motion) { [weak self] in self?.move(id, name) }
            // Every name has to stand whole on a sixth of the width.
            k.configuration?.contentInsets = .zero
            k.accessibilityIdentifier = "move.\(id.isEmpty ? "none" : id)"
            return k
        }
        sounds = part != .sounds ? [] : Click.all.map { s in
            let k = Self.key(s.name, 15, chosen: s.id == now.sound) { [weak self] in self?.put { $0.sound = s.id } }
            k.accessibilityIdentifier = "sound.\(s.id.isEmpty ? "apple" : s.id)"
            return k
        }
        touches = part != .touch ? [] : Touch.all.map { t in
            let k = Self.key(t.name, 15, chosen: t.id == now.touch, felt: false) { [weak self] in self?.put { $0.touch = t.id } }
            k.accessibilityIdentifier = "touch.\(t.id.isEmpty ? "none" : t.id)"
            // The key is its own sample: it is felt as it goes down and as it comes up, as often as it is pressed.
            k.addAction(UIAction { [weak self] _ in self?.onTry?(t.id, true) }, for: .touchDown)
            k.addAction(UIAction { [weak self] _ in self?.onTry?(t.id, false) }, for: [.touchUpInside, .touchUpOutside])
            return k
        }
        for k in moves + sounds + touches { addSubview(k) }
        level.selectedSegmentIndex = now.loud
        force.selectedSegmentIndex = now.force
        shade.selectedSegmentIndex = now.shade
        shade.isHidden = part != .looks
        looks.isHidden = part != .looks
        level.isHidden = part != .sounds || now.sound.isEmpty
        force.isHidden = part != .touch || now.touch.isEmpty
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m = Metrics.margin
        let r = CGRect(x: m, y: 4, width: w - 2 * m, height: max(0, room.maxY - 4))
        // Everything begins at the right.
        func place(_ v: UIView, _ row: Int, _ rows: Int, _ column: Int, _ columns: Int, _ gap: CGFloat, span: Int = 1) {
            let a = (r.width - CGFloat(columns - 1) * gap) / CGFloat(columns), h = (r.height - CGFloat(rows - 1) * gap) / CGFloat(rows), wide = a * CGFloat(span) + gap * CGFloat(span - 1)
            v.frame = CGRect(x: r.maxX - CGFloat(column) * (a + gap) - wide, y: r.minY + CGFloat(row) * (h + gap), width: wide, height: h)
        }
        // All moves in sight: the two that are none of them on top, the others in rows of six.
        let lines = 1 + (moves.count + 3) / 6
        for (i, k) in moves.enumerated() {
            if i < 2 { place(k, 0, lines, i, 2, 5) } else { place(k, 1 + (i - 2) / 6, lines, (i - 2) % 6, 6, 5) }
        }
        for (i, k) in sounds.enumerated() { place(k, i / 4, 4, i % 4, 4, 6) }
        place(level, 3, 4, 1, 4, 6, span: 3)
        level.frame = level.frame.insetBy(dx: 0, dy: 3)
        for (i, k) in touches.enumerated() { place(k, i / 4, 4, i % 4, 4, 6) }
        place(force, 3, 4, 0, 1, 6)
        force.frame = force.frame.insetBy(dx: 0, dy: max(3, (force.frame.height - 36) / 2))
        // Two rows of looks under light and dark. The last ones in sight are cut, which says that there are more.
        shade.frame = CGRect(x: r.minX, y: r.minY, width: r.width, height: 30)
        looks.frame = CGRect(x: 0, y: r.minY + 37, width: w, height: r.height - 37)
        let tall = (r.height - 37 - 6) / 2, card = CGSize(width: min(w / 4.25 - 8, (tall - 17) * 1.4).rounded(), height: tall), columns = CGFloat((cards.count + 1) / 2)
        let all = 2 * m + columns * card.width + (columns - 1) * 8
        for (i, c) in cards.enumerated() {
            c.frame = CGRect(x: all - m - CGFloat(i / 2 + 1) * card.width - CGFloat(i / 2) * 8, y: CGFloat(i % 2) * (tall + 6), width: card.width, height: tall)
        }
        looks.contentSize = CGSize(width: all, height: looks.frame.height)
        guard !began, w > 0 else { return }
        began = true
        // The chosen one is in sight from the start.
        see(animated: false)
    }

    /// Brings the chosen look to the middle, with its neighbours on both sides.
    private func see(animated: Bool) {
        if animated { layoutIfNeeded() }
        let end = max(0, looks.contentSize.width - looks.bounds.width), at = cards.first { $0.theme.id == now.theme }?.frame.midX
        looks.setContentOffset(CGPoint(x: max(0, min(end, at.map { $0 - looks.bounds.width / 2 } ?? end)), y: 0), animated: animated)
    }

    /// A small picture of the keyboard in a look, and its name.
    private final class Card: UIControl {
        let theme: Theme
        private let picture = UIImageView(), name = UILabel()
        /// Which version the picture shows.
        private var shown: Bool?

        init(_ t: Theme) {
            theme = t
            super.init(frame: .zero)
            picture.contentMode = .scaleAspectFill
            picture.clipsToBounds = true
            picture.layer.cornerRadius = 9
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
            if shown != Palette.night {
                shown = Palette.night
                let t = theme.worn(dark: Palette.night)
                picture.image = t.id == Theme.any ? Skin.medley(dark: Palette.night) : t.pictured ? Skin.thumb(t.id) : Self.drawing(t, dark: Palette.night)
            }
            picture.layer.borderWidth = chosen ? 3 : 0
            picture.layer.borderColor = (Palette.theme.key == nil ? .systemBlue : Palette.text).cgColor
            name.textColor = chosen ? Palette.text : Palette.dim
            name.font = .systemFont(ofSize: 11.5, weight: chosen ? .semibold : .regular)
            accessibilityTraits = chosen ? [.button, .selected] : .button
        }

        override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.6 : 1 } }

        override func layoutSubviews() {
            super.layoutSubviews()
            picture.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height - 17)
            name.frame = CGRect(x: 0, y: bounds.height - 16, width: bounds.width, height: 16)
        }

        /// The looks that only colour the keys need no picture: a few keys in their colour say it.
        private static func drawing(_ t: Theme, dark: Bool) -> UIImage {
            let size = CGSize(width: 110, height: 80)
            return UIGraphicsImageRenderer(size: size).image { c in
                func colour(_ v: [Double]) -> UIColor { UIColor(red: v[0], green: v[1], blue: v[2], alpha: 1) }
                UIColor(white: dark ? 0.12 : 0.84, alpha: 1).setFill()
                c.fill(CGRect(origin: .zero, size: size))
                let key = t.key.map(colour) ?? (dark ? UIColor(white: 0.32, alpha: 1) : .white), ink = t.key == nil ? (dark ? .white : .black) : colour(t.ink)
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
