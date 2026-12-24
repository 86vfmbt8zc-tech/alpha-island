import UIKit

/// What covers the keys for a moment. Each has the way back to the letters at the bottom left, where the emoji page has it.
class PageView: UIView {
    var onLetters: (() -> Void)?
    fileprivate let back = UIButton(type: .system)
    fileprivate let scroll = UIScrollView()
    /// The room above the bottom row.
    fileprivate var room: CGRect { CGRect(x: 0, y: 0, width: bounds.width, height: Metrics.row(3, bounds.width) - 4) }

    init(script: Script) {
        super.init(frame: .zero)
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)
        back.setTitle(Layout.lettersLabel(script), for: .normal)
        back.titleLabel?.font = .systemFont(ofSize: 18)
        back.tintColor = .label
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

    /// A flat key with words on it.
    fileprivate static func key(_ title: String, _ size: CGFloat = 16, chosen: Bool = false, _ act: @escaping () -> Void) -> UIButton {
        var c = UIButton.Configuration.plain()
        c.title = title
        c.baseForegroundColor = chosen ? .white : Palette.ink
        c.background.backgroundColor = chosen ? .systemBlue : Palette.key
        c.background.cornerRadius = 11
        c.contentInsets = .init(top: 4, leading: 6, bottom: 4, trailing: 6)
        c.titleLineBreakMode = .byTruncatingTail
        c.titleTextAttributesTransformer = .init { a in
            var a = a
            a.font = .systemFont(ofSize: size, weight: .medium)
            return a
        }
        return UIButton(configuration: c, primaryAction: UIAction { _ in act() })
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

/// Every language Enter can translate into, and none.
final class TonguesView: PageView {
    private var keys: [UIButton] = []

    init(script: Script, now: Tongue, recent: [Tongue], _ choose: @escaping (Tongue) -> Void) {
        super.init(script: script)
        let first = recent.filter { $0 != .off }
        for t in first + Tongue.allCases.filter({ !first.contains($0) }) {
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

/// The three pages behind the copy button.
enum Tab: Int, CaseIterable {
    case wallet, fonts, style

    static func control(_ now: Tab, _ change: @escaping (Tab) -> Void) -> UISegmentedControl {
        let c = UISegmentedControl(items: ["المحفظة", "الخطوط", "الأسلوب"])
        c.semanticContentAttribute = .forceRightToLeft
        c.selectedSegmentIndex = now.rawValue
        c.accessibilityIdentifier = "tabs"
        c.addAction(UIAction { [weak c] _ in if let c, let t = Tab(rawValue: c.selectedSegmentIndex) { change(t) } }, for: .valueChanged)
        return c
    }

    static func place(_ c: UISegmentedControl, in w: CGFloat) {
        c.frame = CGRect(x: w / 2 - 120, y: Metrics.row(3, w) + Metrics.keyHeight(w) / 2 - 16, width: 240, height: 32)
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
    private let tabs: UISegmentedControl

    init(script: Script, onTab: @escaping (Tab) -> Void, _ choose: @escaping (Manner) -> Void) {
        tabs = Tab.control(.style, onTab)
        super.init(script: script)
        for m in Self.all {
            let k = Self.key(m.name, 18) { choose(m) }
            keys.append(k)
            scroll.addSubview(k)
        }
        addSubview(tabs)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        Tab.place(tabs, in: bounds.width)
        grid(keys, columns: 2, height: (room.height - 4 - 12) / 3 - 2)
    }
}

/// A message somebody sent: what it says in Arabic, and three ways to answer. A tap types the answer.
final class LetterView: PageView {
    private let label = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var keys: [UIButton] = []
    private let choose: (Brain.Letter.Reply) -> Void

    init(script: Script, _ choose: @escaping (Brain.Letter.Reply) -> Void) {
        self.choose = choose
        super.init(script: script)
        label.numberOfLines = 0
        label.textColor = .label
        scroll.addSubview(label)
        addSubview(spinner)
        spinner.startAnimating()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ l: Brain.Letter) {
        spinner.stopAnimating()
        let p = NSMutableParagraphStyle()
        p.baseWritingDirection = .rightToLeft
        p.alignment = .right
        p.lineSpacing = 4
        label.attributedText = NSAttributedString(string: l.meaning, attributes: [.font: UIFont.systemFont(ofSize: 17), .foregroundColor: UIColor.label, .paragraphStyle: p])
        label.accessibilityIdentifier = "meaning"
        for (i, r) in l.replies.enumerated() {
            var c = UIButton.Configuration.plain()
            c.background.backgroundColor = Palette.key
            c.background.cornerRadius = 11
            c.baseForegroundColor = Palette.ink
            c.title = r.arabic.isEmpty ? r.text : r.arabic
            c.subtitle = r.arabic.isEmpty ? nil : r.text
            c.titleLineBreakMode = .byTruncatingTail
            c.subtitleLineBreakMode = .byTruncatingTail
            c.titleAlignment = .center
            c.titlePadding = 2
            let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in self?.choose(r) })
            b.accessibilityIdentifier = "reply\(i)"
            keys.append(b)
            scroll.addSubview(b)
        }
        setNeedsLayout()
    }

    func fail(_ why: String) {
        spinner.stopAnimating()
        label.text = why
        label.textAlignment = .center
        label.textColor = .secondaryLabel
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, m: CGFloat = 16
        spinner.center = CGPoint(x: w / 2, y: room.midY)
        label.frame = CGRect(x: m, y: 8, width: w - 2 * m, height: label.sizeThatFits(CGSize(width: w - 2 * m, height: .greatestFiniteMagnitude)).height)
        // The answers stay at the bottom when the message is short.
        let h: CGFloat = 52, all = CGFloat(keys.count) * (h + 6)
        let top = max(label.frame.maxY + 12, room.height - all)
        for (i, k) in keys.enumerated() { k.frame = CGRect(x: Metrics.margin, y: top + CGFloat(i) * (h + 6), width: w - 2 * Metrics.margin, height: h) }
        scroll.contentSize = CGSize(width: w, height: max(label.frame.maxY, keys.last?.frame.maxY ?? 0) + 6)
    }
}
