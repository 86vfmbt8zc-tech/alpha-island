import UIKit

/// A list of buttons that moves from wherever it is dragged. A plain one never takes a touch back from a button,
/// so where buttons cover all of it, it would not move at all.
final class Scroller: UIScrollView {
    override func touchesShouldCancel(in view: UIView) -> Bool { true }
}

/// What covers the keys for a moment. Each has the way back to the letters at the bottom left, where the emoji page has it.
class PageView: UIView, Dressed {
    var onLetters: (() -> Void)?
    fileprivate let back = UIButton(type: .system)
    fileprivate let scroll = Scroller()
    /// A page of the menu has the tabs under it, and the way back is in the corner of the strip.
    var isTab = false { didSet { back.isHidden = isTab } }
    /// The room above the bottom row.
    var room: CGRect { CGRect(x: 0, y: 0, width: bounds.width, height: isTab ? bounds.height : Metrics.row(3, bounds.width) - 4) }

    init(script: Script) {
        super.init(frame: .zero)
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)
        back.setTitle(Layout.lettersLabel(script), for: .normal)
        back.titleLabel?.font = .systemFont(ofSize: 18)
        back.tintColor = Palette.text
        back.accessibilityIdentifier = "letters"
        back.addAction(UIAction { [weak self] _ in self?.onLetters?() }, for: .touchUpInside)
        scroll.keepEdgesClear()
        scroll.alwaysBounceVertical = true
        scroll.delaysContentTouches = false
        addSubview(scroll)
        addSubview(back)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        scroll.frame = room
        back.frame = CGRect(x: Metrics.margin, y: Metrics.row(3, w), width: 56, height: Metrics.keyHeight(w))
    }

    /// Takes the colours of the look.
    func dress() { back.tintColor = Palette.text }

    /// A flat key with words on it.
    static func key(_ title: String, _ size: CGFloat = 16, chosen: Bool = false, felt: Bool = true, _ act: @escaping () -> Void) -> UIButton {
        var c = UIButton.Configuration.plain()
        c.title = title
        c.baseForegroundColor = chosen ? Palette.onAccent : Palette.ink
        c.background.backgroundColor = chosen ? Palette.accent : Palette.key
        c.background.cornerRadius = 11
        c.contentInsets = .init(top: 4, leading: 6, bottom: 4, trailing: 6)
        c.titleLineBreakMode = .byTruncatingTail
        c.titleTextAttributesTransformer = .init { a in
            var a = a
            a.font = .systemFont(ofSize: size, weight: .medium)
            return a
        }
        let b = UIButton(configuration: c, primaryAction: UIAction { _ in act() })
        if felt { b.addAction(UIAction { _ in Feel.shared.hit(.turn) }, for: .touchDown) }
        return b
    }

    /// Lays keys out in rows from the right.
    fileprivate func grid(_ keys: [UIView], columns n: Int, height h: CGFloat, top: CGFloat = 4) {
        let m = Metrics.margin, g: CGFloat = 6, w = (bounds.width - 2 * m - CGFloat(n - 1) * g) / CGFloat(n)
        for (i, k) in keys.enumerated() {
            k.frame = CGRect(x: bounds.width - m - w - CGFloat(i % n) * (w + g), y: top + CGFloat(i / n) * (h + g), width: w, height: h)
        }
        scroll.contentSize = CGSize(width: bounds.width, height: (keys.last?.frame.maxY ?? 0) + 6)
    }
}

/// The ways the microphone can write, in rows by what they are for. All in sight: what has to be looked for is not used.
final class HandsView: PageView {
    private var keys: [(hand: Hand, key: UIButton)] = []
    private var names: [UILabel] = []
    private let now: Hand
    private let choose: (Hand) -> Void
    private let hint = UILabel()

    init(script: Script, now: Hand, _ choose: @escaping (Hand) -> Void) {
        (self.now, self.choose) = (now, choose)
        super.init(script: script)
        scroll.isHidden = true
        for r in Hand.rows {
            let l = UILabel()
            l.text = r.name
            l.font = .systemFont(ofSize: 13, weight: .medium)
            l.textAlignment = .right
            l.adjustsFontSizeToFitWidth = true
            names.append(l)
            addSubview(l)
            for h in r.hands {
                let k = Self.key(h.name, 15, chosen: h == now) { choose(h) }
                k.configuration?.contentInsets = .zero
                k.accessibilityIdentifier = "hand.\(h.rawValue)"
                keys.append((h, k))
                addSubview(k)
            }
        }
        hint.text = "اختر ثم تكلّم"
        hint.font = .systemFont(ofSize: 14)
        hint.textAlignment = .center
        addSubview(hint)
        dress()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func dress() {
        super.dress()
        for l in names + [hint] { l.textColor = Palette.dim }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let m = Metrics.margin, side: CGFloat = 46, g: CGFloat = 6, gap: CGFloat = 8, n = CGFloat(Hand.rows.count)
        let h = (room.height - 4 - (n - 1) * gap) / n, right = bounds.width - m - side - 4
        for (r, row) in Hand.rows.enumerated() {
            let y = 4 + CGFloat(r) * (h + gap), count = CGFloat(row.hands.count), w = (right - m - (count - 1) * g) / count
            names[r].frame = CGRect(x: right + 4, y: y, width: side, height: h)
            for (i, hand) in row.hands.enumerated() {
                keys.first { $0.hand == hand }?.key.frame = CGRect(x: right - w - CGFloat(i) * (w + g), y: y, width: w, height: h)
            }
        }
        hint.frame = CGRect(x: 80, y: Metrics.row(3, bounds.width), width: bounds.width - 160, height: Metrics.keyHeight(bounds.width))
    }

    /// The finger that opened this page has not been lifted yet: it slides to one of them and lets go.
    func slide(to p: CGPoint, done: Bool) {
        let under = keys.first { $0.key.frame.insetBy(dx: -3, dy: -4).contains(p) }
        for (hand, key) in keys {
            let on = under.map { $0.hand == hand } ?? (hand == now)
            key.configuration?.background.backgroundColor = on ? Palette.accent : Palette.key
            key.configuration?.baseForegroundColor = on ? Palette.onAccent : Palette.ink
        }
        if done, let under { choose(under.hand) }
    }
}

/// Every language there is a translation into.
final class TonguesView: PageView {
    private var keys: [UIButton] = []

    init(script: Script, now: Tongue, recent: [Tongue], _ choose: @escaping (Tongue) -> Void) {
        super.init(script: script)
        for t in recent + Tongue.allCases.filter({ !recent.contains($0) }) {
            let k = Self.key(t.name, chosen: t == now) { choose(t) }
            k.accessibilityIdentifier = "tongue.\(t.rawValue)"
            keys.append(k)
            scroll.addSubview(k)
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grid(keys, columns: 4, height: 44)
    }
}

/// The pages of the menu, in the order in which they are used: first what goes into the text, then how the keyboard looks.
enum Tab: String, CaseIterable {
    case wallet, style, fonts, looks, moves, sounds, touch

    var name: String {
        switch self {
        case .wallet: "المحفظة"
        case .style: "الأسلوب"
        case .fonts: "الخطوط"
        case .looks: "الأشكال"
        case .moves: "الحركات"
        case .sounds: "الأصوات"
        case .touch: "الاهتزاز"
        }
    }
    fileprivate var symbol: String {
        switch self {
        case .wallet: "clipboard"
        case .style: "wand.and.stars"
        case .fonts: "textformat"
        case .looks: "paintpalette"
        case .moves: "sparkles"
        case .sounds: "speaker.wave.2"
        case .touch: "hand.tap"
        }
    }
}

/// Everything that can be set and fetched, one tap from the keys and one tap from each other. The tabs stay where they are; only what is above them changes.
final class MenuView: UIView, Dressed {
    private(set) var content: UIView
    private(set) var tab: Tab
    private let make: (Tab) -> UIView
    private let shelf = UIView()
    private var keys: [TabKey] = []

    init(_ tab: Tab, _ make: @escaping (Tab) -> UIView) {
        (self.tab, self.make, content) = (tab, make, make(tab))
        super.init(frame: .zero)
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)
        shelf.isUserInteractionEnabled = false
        shelf.layer.cornerRadius = 13
        shelf.layer.cornerCurve = .continuous
        addSubview(content)
        addSubview(shelf)
        for t in Tab.allCases {
            let k = TabKey(t)
            // On the way down, as the letters: nothing here can be done by mistake.
            k.addAction(UIAction { [weak self] _ in self?.turn(to: t) }, for: .touchDown)
            keys.append(k)
            addSubview(k)
        }
        dress()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func turn(to t: Tab) {
        guard t != tab else { return }
        Feel.shared.hit(.turn)
        tab = t
        content.removeFromSuperview()
        content = make(t)
        insertSubview(content, at: 0)
        for k in keys { k.dress(chosen: k.tab == tab) }
        setNeedsLayout()
        layoutIfNeeded()
        content.alpha = 0
        UIView.animate(withDuration: 0.12, delay: 0, options: [.allowUserInteraction, .curveEaseOut]) { self.content.alpha = 1 }
    }

    func dress() {
        shelf.backgroundColor = Palette.key
        for k in keys { k.dress(chosen: k.tab == tab) }
        (content as? Dressed)?.dress()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m = Metrics.margin, top = Metrics.row(3, w) - 3
        shelf.frame = CGRect(x: m, y: top, width: w - 2 * m, height: max(0, bounds.height - top - 1))
        content.frame = CGRect(x: 0, y: 0, width: w, height: top - 3)
        let one = shelf.frame.width / CGFloat(keys.count)
        // The first at the right, where Arabic starts.
        for (i, k) in keys.enumerated() { k.frame = CGRect(x: shelf.frame.maxX - CGFloat(i + 1) * one, y: top, width: one, height: shelf.frame.height) }
    }

    /// A symbol and its name: nobody has to guess.
    private final class TabKey: UIControl {
        let tab: Tab
        private let ground = UIView(), icon = UIImageView(), name = UILabel()

        init(_ t: Tab) {
            tab = t
            super.init(frame: .zero)
            icon.image = UIImage(systemName: t.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 16.5, weight: .medium))
            icon.contentMode = .center
            name.text = t.name
            name.font = .systemFont(ofSize: 11.5, weight: .medium)
            name.textAlignment = .center
            name.adjustsFontSizeToFitWidth = true
            ground.layer.cornerRadius = 10.5
            ground.layer.cornerCurve = .continuous
            for v in [ground, icon, name] {
                v.isUserInteractionEnabled = false
                addSubview(v)
            }
            isAccessibilityElement = true
            accessibilityLabel = t.name
            accessibilityIdentifier = "tab.\(t.rawValue)"
        }

        required init?(coder: NSCoder) { fatalError("not used") }

        func dress(chosen: Bool) {
            ground.backgroundColor = chosen ? Palette.accent : .clear
            icon.tintColor = chosen ? Palette.onAccent : Palette.ink
            name.textColor = chosen ? Palette.onAccent : Palette.ink
            accessibilityTraits = chosen ? [.button, .selected] : .button
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            ground.frame = bounds.insetBy(dx: 2.5, dy: 2.5)
            icon.frame = CGRect(x: 0, y: 6, width: bounds.width, height: 23)
            name.frame = CGRect(x: 4, y: bounds.height - 21, width: bounds.width - 8, height: 15)
        }
    }

    /// A small key at the top of a page, for what can be done with all of it.
    static func chip(_ title: String, symbol: String? = nil, image: UIImage? = nil, color: UIColor? = nil) -> UIButton.Configuration {
        var c = UIButton.Configuration.plain()
        c.attributedTitle = AttributedString(title, attributes: .init([.font: UIFont.systemFont(ofSize: 14, weight: .medium)]))
        c.image = image ?? symbol.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .medium)) }
        c.imagePadding = 6
        c.contentInsets = .init(top: 0, leading: 11, bottom: 0, trailing: 11)
        c.baseForegroundColor = color ?? Palette.ink
        c.background.backgroundColor = Palette.key
        c.background.cornerRadius = 9
        return c
    }

    /// The row of these small keys, and what it takes from the page.
    static let head: CGFloat = 36
    static func place(_ b: UIButton, right: Bool, in w: CGFloat) {
        let own = b.intrinsicContentSize.width.rounded(.up)
        b.frame = CGRect(x: right ? w - Metrics.margin - own : Metrics.margin, y: 3, width: own, height: 30)
    }
}

/// The same message in another manner.
final class StyleView: PageView {
    struct Manner { let name: String, wish: String }
    static let all = [
        Manner(name: "رسمي", wish: "make it formal and polite, fit for an office or an employer."),
        Manner(name: "ودود", wish: "make it warm and friendly."),
        Manner(name: "أقصر", wish: "make it as short as possible."),
        Manner(name: "أوضح", wish: "make it clear and well ordered."),
        Manner(name: "حازم", wish: "make it firm and direct, but still polite."),
        Manner(name: "بلا أخطاء", wish: "correct every mistake and change nothing else."),
    ]
    private var keys: [UIButton] = []

    init(script: Script, _ choose: @escaping (Manner) -> Void) {
        super.init(script: script)
        isTab = true
        for m in Self.all {
            let k = Self.key(m.name, 18) { choose(m) }
            keys.append(k)
            scroll.addSubview(k)
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grid(keys, columns: 2, height: (room.height - 4 - 12) / 3 - 2)
    }
}

/// What was copied, in Arabic.
final class LetterView: PageView {
    private let label = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)

    override init(script: Script) {
        super.init(script: script)
        label.numberOfLines = 0
        label.textColor = Palette.text
        scroll.addSubview(label)
        addSubview(spinner)
        spinner.startAnimating()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ text: String) {
        spinner.stopAnimating()
        let p = NSMutableParagraphStyle()
        p.baseWritingDirection = .rightToLeft
        p.alignment = .right
        p.lineSpacing = 5
        // A few words stand large; a long letter has to fit.
        label.attributedText = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: text.count < 90 ? 22 : 18), .foregroundColor: Palette.text, .paragraphStyle: p])
        label.accessibilityIdentifier = "meaning"
        setNeedsLayout()
    }

    func fail(_ why: String) {
        spinner.stopAnimating()
        label.text = why
        label.textAlignment = .center
        label.textColor = Palette.dim
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m: CGFloat = 16
        spinner.center = CGPoint(x: w / 2, y: room.midY)
        label.frame = CGRect(x: m, y: 10, width: w - 2 * m, height: label.sizeThatFits(CGSize(width: w - 2 * m, height: .greatestFiniteMagnitude)).height)
        scroll.contentSize = CGSize(width: w, height: label.frame.maxY + 10)
    }
}
