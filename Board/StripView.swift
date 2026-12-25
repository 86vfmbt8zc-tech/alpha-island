import CoreText
import UIKit

/// The one thing this keyboard adds to Apple's: a bar above the keys, in the place of the suggestions.
/// With nothing to say it shows two trays that keep to the columns of the digits under them: on the left the tools,
/// on the right the translation, its language and whether it is on. When there is something to say, that takes the width,
/// between two buttons that stay where they were: the translation, and the way back to the tools.
final class StripView: UIView {
    enum Show: Equatable {
        /// The tools.
        case idle
        /// Nothing to say, but someone is typing: tools that came and went with every word would be a flicker.
        case quiet
        case note(String)
        /// Something a tap here will do.
        case ask(String)
        case busy(String)
        case fix(wrong: String, right: String)
        case undo(String)
        case listening
        /// What a swipe may have meant; the first is already typed.
        case words([String])
        /// Something just copied, with two buttons: put it here, or say what it means.
        case paste(String, caption: String, image: UIImage?, explain: Bool)
        /// Words that may finish the one being typed, or stand in its place.
        case complete([String])
        /// The text as it would read in the other language: a tap puts it in the place of the text.
        /// `fix` is what seems misspelled, corrected; it has a button of its own.
        case live(String, fix: String?)
    }

    /// Translation on or off.
    var onLive: (() -> Void)?
    /// Which language.
    var onLang: (() -> Void)?
    var onMic: (() -> Void)?
    /// Speech that comes out in the other language at once.
    var onLongMic: (() -> Void)?
    var onWallet: (() -> Void)?
    var onScript: (() -> Void)?
    var onMiddle: (() -> Void)?
    var onWord: ((Int) -> Void)?
    var onPaste: (() -> Void)?
    /// The button beside the middle: explain what was copied, or correct a word.
    var onSide: (() -> Void)?

    private let live = UIButton(type: .system)
    private let lang = UIButton(type: .system)
    private let mic = UIButton(type: .system)
    private let wallet = UIButton(type: .system)
    private let scriptButton = UIButton(type: .system)
    private let toolTray = UIView()
    private let langTray = UIView()
    /// Leads to the tools; while the microphone is open, it ends the recording.
    private let more = UIButton(type: .system)
    private let middle = UIButton(type: .custom)
    private let label = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let wave = WaveView()
    private var wordButtons: [UIButton] = []
    private var dividers: [UIView] = []
    private let picture = UIImageView()
    private let caption = UILabel()
    private let side = UIButton(type: .system)
    private let paste = UIButton(type: .system)

    private(set) var show: Show = .idle
    /// When it came up: a finger already on its way was meant for what stood here before.
    private(set) var since = Date()
    /// The tools were asked for although there is something to say.
    private var open = false
    private var translates = true
    private var showsTools: Bool { show == .idle || open && show != .listening }

    override init(frame: CGRect) {
        super.init(frame: frame)
        // As on the keys: without a trace of colour the empty parts would not feel a touch.
        backgroundColor = UIColor(white: 0.5, alpha: 0.012)

        func set(_ b: UIButton, _ id: String, _ act: @escaping () -> Void) {
            b.accessibilityIdentifier = id
            b.addAction(UIAction { _ in act() }, for: .touchUpInside)
        }
        set(live, "live") { [weak self] in self?.onLive?() }
        set(lang, "lang") { [weak self] in self?.onLang?() }
        set(mic, "mic") { [weak self] in self?.onMic?() }
        set(wallet, "wallet") { [weak self] in self?.onWallet?() }
        set(scriptButton, "script") { [weak self] in self?.onScript?() }
        set(middle, "status") { [weak self] in self?.onMiddle?() }
        set(side, "side") { [weak self] in self?.onSide?() }
        set(paste, "paste") { [weak self] in self?.onPaste?() }
        set(more, "more") { [weak self] in
            guard let self else { return }
            if self.show == .listening {
                self.onMic?()
            } else {
                self.open.toggle()
                self.fade()
                self.refresh()
            }
        }

        live.configuration = Self.capsule(15, .medium)
        live.configuration?.image = UIImage(systemName: "translate") ?? UIImage(systemName: "character.bubble")
        live.configuration?.preferredSymbolConfigurationForImage = .init(pointSize: 14.5, weight: .medium)
        live.configuration?.contentInsets = .zero

        lang.configuration = Self.capsule(15, .medium)
        lang.configuration?.image = UIImage(systemName: "chevron.down")
        lang.configuration?.preferredSymbolConfigurationForImage = .init(pointSize: 10, weight: .semibold)
        lang.configuration?.imagePlacement = .trailing
        lang.configuration?.imagePadding = 6
        lang.semanticContentAttribute = .forceRightToLeft

        side.configuration = Self.capsule(15, .semibold)
        paste.configuration = Self.capsule(15, .semibold)
        paste.configuration?.title = "لصق"
        paste.accessibilityLabel = "ألصق ما نسخته"

        // One height for all of them, that of a letter on a key; each symbol needs its own size for that.
        for b in [mic, wallet, scriptButton, more] {
            b.configuration = Self.capsule(15, .medium)
            b.configuration?.contentInsets = .init(top: 2, leading: 0, bottom: 0, trailing: 0)
        }
        for b in [mic, wallet, scriptButton] {
            b.configuration?.background.backgroundInsets = .init(top: Metrics.band.lowerBound + 3, leading: 3, bottom: Metrics.strip - Metrics.band.upperBound + 3, trailing: 3)
            // Under the finger at once, not when it leaves.
            b.configurationUpdateHandler = { b in b.configuration?.background.backgroundColor = b.isHighlighted ? Palette.keyDown : .clear }
        }
        mic.configuration?.image = Self.icon("mic", 14.5)
        mic.accessibilityLabel = "تكلّم"
        mic.accessibilityHint = "ضغطة مطوّلة: تكلّم ويُكتب باللغة الأخرى"
        let long = UILongPressGestureRecognizer(target: self, action: #selector(longMic))
        long.minimumPressDuration = 0.4
        mic.addGestureRecognizer(long)
        wallet.configuration?.image = Self.icon("clipboard", 13)
        wallet.accessibilityLabel = "المحفظة"
        for t in [toolTray, langTray] {
            t.isUserInteractionEnabled = false
            t.layer.cornerRadius = (Metrics.band.upperBound - Metrics.band.lowerBound) / 2
            t.layer.cornerCurve = .continuous
        }

        for i in 0..<3 {
            let b = UIButton(type: .system)
            b.tintColor = .label
            b.titleLabel?.font = .systemFont(ofSize: 18)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.minimumScaleFactor = 0.7
            set(b, "word\(i)") { [weak self] in self?.onWord?(i) }
            wordButtons.append(b)
            if i < 2 {
                let d = UIView()
                d.backgroundColor = .separator
                dividers.append(d)
            }
        }
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.layer.cornerRadius = 6
        picture.layer.cornerCurve = .continuous
        caption.font = .systemFont(ofSize: 11)
        caption.textColor = .secondaryLabel
        caption.textAlignment = .center

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.75
        label.lineBreakMode = .byTruncatingTail
        spinner.hidesWhenStopped = true
        for v in [label, spinner, wave, picture, caption] { v.isUserInteractionEnabled = false }
        for v in [toolTray, langTray, middle, label, caption, picture, spinner, wave] + wordButtons + dividers + [side, paste, mic, wallet, scriptButton, lang, live, more] { addSubview(v) }
        setScript(.arabic)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func longMic(_ g: UILongPressGestureRecognizer) { if g.state == .began { onLongMic?() } }

    /// The whole height answers the finger; only a part of it is drawn.
    private static func capsule(_ size: CGFloat, _ weight: UIFont.Weight) -> UIButton.Configuration {
        var c = UIButton.Configuration.plain()
        c.cornerStyle = .capsule
        c.background.backgroundInsets = .init(top: Metrics.band.lowerBound, leading: 0, bottom: Metrics.strip - Metrics.band.upperBound, trailing: 0)
        // Arabic words hang lower than they stand high; three points more bring them to the middle of the icons beside them.
        c.contentInsets = .init(top: 5, leading: 14, bottom: 0, trailing: 14)
        c.titleLineBreakMode = .byTruncatingTail
        c.titleTextAttributesTransformer = .init { a in
            var a = a
            a.font = .systemFont(ofSize: size, weight: weight)
            return a
        }
        return c
    }

    private static func icon(_ name: String, _ size: CGFloat) -> UIImage? {
        UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .medium))
    }

    /// Takes the colours of the theme.
    func recolour() { refresh() }

    func setLang(_ name: String, on: Bool) {
        translates = on
        lang.configuration?.title = name
        lang.accessibilityLabel = "لغة الترجمة: \(name)"
        live.accessibilityLabel = on ? "الترجمة تعمل" : "الترجمة متوقفة"
        refresh()
    }

    /// The button names the alphabet it leads to.
    func setScript(_ s: Script) {
        scriptButton.configuration?.title = s == .arabic ? "ABC" : Layout.lettersLabel(.arabic)
        scriptButton.configuration?.contentInsets.top = s == .arabic ? 2 : 5
        scriptButton.accessibilityLabel = s == .arabic ? "الكتابة بالإنجليزية" : "الكتابة بالعربية"
    }

    func set(_ s: Show) {
        let tools = showsTools
        if s != show {
            since = Date()
            open = false
        }
        show = s
        // Between the tools and the words the strip fades; from word to word it must not.
        if tools != showsTools { fade() }
        refresh()
    }

    private func fade() {
        guard window != nil else { return }
        let t = CATransition()
        t.type = .fade
        t.duration = 0.14
        layer.add(t, forKey: "fade")
    }

    private func dress(_ b: UIButton, strong: Bool, faint: Bool = false) {
        let themed = Palette.theme.key != nil
        b.configuration?.background.backgroundColor = strong ? (themed ? Palette.ink : .systemBlue) : Palette.key
        let ink = strong ? (themed ? Palette.solid : .white) : Palette.ink
        b.configuration?.baseForegroundColor = faint ? ink.withAlphaComponent(0.45) : ink
    }

    private func refresh() {
        let tools = showsTools, themed = Palette.theme.key != nil
        dress(live, strong: translates, faint: !translates)
        dress(lang, strong: false, faint: !translates)
        // On a tray a button needs no ground of its own.
        lang.configuration?.background.backgroundColor = .clear
        if tools, !translates { live.configuration?.background.backgroundColor = .clear }
        for t in [toolTray, langTray] {
            t.backgroundColor = themed ? Palette.key : Palette.keyEmpty
            t.isHidden = !tools
        }
        dress(side, strong: true)
        dress(paste, strong: false)
        for b in [mic, wallet, scriptButton] { b.configuration?.baseForegroundColor = Palette.ink }
        dress(more, strong: false)

        for b in [mic, wallet, scriptButton, lang] { b.isHidden = !tools }
        for v in wordButtons + dividers + [picture, caption, side, paste, wave, label] { v.isHidden = true }
        more.isHidden = show == .idle
        middle.isHidden = tools
        spinner.stopAnimating()
        let on = show == .listening
        more.configuration?.image = on ? Self.icon("stop.fill", 13) : open ? Self.icon("xmark", 13) : Self.icon("square.grid.2x2", 14)
        more.accessibilityLabel = on ? "أوقف التسجيل" : open ? "إخفاء الأدوات" : "الأدوات"
        if on {
            more.configuration?.background.backgroundColor = .systemRed
            more.configuration?.baseForegroundColor = .white
        }
        if !tools { content() }
        setNeedsLayout()
    }

    private func content() {
        label.isHidden = false
        label.numberOfLines = 1
        label.textColor = .secondaryLabel
        label.font = .systemFont(ofSize: 15)
        middle.isEnabled = false
        switch show {
        case .idle, .quiet:
            label.isHidden = true
        case .note(let t):
            label.text = t
            label.textColor = .label
        case .ask(let t):
            label.text = t
            label.textColor = .label
            label.font = .systemFont(ofSize: 16, weight: .medium)
            middle.isEnabled = true
        case .busy(let t):
            label.text = t
            spinner.startAnimating()
        case .undo(let t):
            let line = NSMutableAttributedString(string: t + "   ", attributes: [.font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.secondaryLabel])
            line.append(.init(string: "تراجع", attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: UIColor.label]))
            label.attributedText = line
            middle.isEnabled = true
        case .fix(let wrong, let right):
            // \u{2068}…\u{2069} keep a Latin word from pulling the arrow to the wrong side.
            let line = NSMutableAttributedString(string: "\u{2068}\(wrong)\u{2069}", attributes: [
                .font: UIFont.systemFont(ofSize: 18), .foregroundColor: UIColor.secondaryLabel,
                .strikethroughStyle: NSUnderlineStyle.single.rawValue, .strikethroughColor: UIColor.systemRed,
            ])
            line.append(.init(string: "  ←  ", attributes: [.font: UIFont.systemFont(ofSize: 16), .foregroundColor: UIColor.tertiaryLabel]))
            line.append(.init(string: "\u{2068}\(right)\u{2069}", attributes: [.font: UIFont.systemFont(ofSize: 18, weight: .semibold), .foregroundColor: UIColor.label]))
            let p = NSMutableParagraphStyle()
            p.baseWritingDirection = .rightToLeft
            p.alignment = .center
            line.addAttribute(.paragraphStyle, value: p, range: NSRange(location: 0, length: line.length))
            label.attributedText = line
            middle.isEnabled = true
        case .listening:
            label.isHidden = true
            wave.isHidden = false
            middle.isEnabled = true
        case .live(let t, let fix):
            if let fix { lend("✓ \u{2068}\(fix)\u{2069}", "صحّح إلى \(fix)") }
            // The end is what is being written; the beginning is known.
            label.text = t.count > 96 ? "…" + t.suffix(94).drop { !$0.isWhitespace } : t
            label.textColor = .label
            label.numberOfLines = 2
            middle.isEnabled = true
        case .words(let list), .complete(let list):
            label.isHidden = true
            for (i, b) in wordButtons.enumerated() where i < list.count {
                b.setTitle(list[i], for: .normal)
                b.isHidden = false
            }
            for (i, d) in dividers.enumerated() { d.isHidden = i + 1 >= list.count }
        case .paste(let text, let under, let image, let can):
            if can { lend("ترجم", "ترجم ما نسخته إلى العربية") }
            paste.isHidden = false
            label.text = text
            label.textColor = .label
            caption.text = under
            caption.isHidden = false
            picture.image = image
            picture.isHidden = image == nil
            middle.isEnabled = true
        }
        middle.accessibilityLabel = show == .listening ? "يسمعك" : label.text
    }

    private func lend(_ title: String, _ spoken: String) {
        side.configuration?.title = title
        side.accessibilityLabel = spoken
        side.isHidden = false
    }

    private var choices: [String]? {
        switch show {
        case .words(let l), .complete(let l): l
        default: nil
        }
    }

    func level(_ rms: Float) { wave.push(CGFloat(rms)) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, full = bounds.height, m = Metrics.margin, gap = Metrics.gap
        let top = Metrics.band.lowerBound, h = Metrics.band.upperBound - top
        // The columns of the digits.
        let step = (w - 2 * m + gap) / 10
        live.frame = CGRect(x: w - m - 44, y: 0, width: 44, height: full)
        more.frame = CGRect(x: m, y: 0, width: step - gap, height: full)
        if showsTools {
            let first: CGFloat = more.isHidden ? 0 : 1
            toolTray.frame = CGRect(x: m + first * step, y: top, width: (6 - first) * step - gap, height: h)
            langTray.frame = CGRect(x: m + 6 * step, y: top, width: 4 * step - gap, height: h)
            lang.frame = CGRect(x: langTray.frame.minX, y: 0, width: live.frame.minX - langTray.frame.minX, height: full)
            let part = toolTray.frame.width / 3
            for (i, b) in [mic, wallet, scriptButton].enumerated() { b.frame = CGRect(x: toolTray.frame.minX + CGFloat(i) * part, y: 0, width: part, height: full) }
            return
        }
        middle.frame = CGRect(x: more.frame.maxX + 2, y: top, width: live.frame.minX - 4 - more.frame.maxX, height: h)
        wave.frame = middle.frame.insetBy(dx: 10, dy: 5)
        if let list = choices, !list.isEmpty {
            // The likeliest on the right, where Arabic starts reading.
            let part = middle.frame.width / CGFloat(list.count)
            for (i, b) in wordButtons.enumerated() where i < list.count {
                b.frame = CGRect(x: middle.frame.maxX - CGFloat(i + 1) * part, y: top, width: part, height: h)
            }
            for (i, d) in dividers.enumerated() {
                d.frame = CGRect(x: middle.frame.maxX - CGFloat(i + 1) * part, y: top + 8, width: 1 / 3, height: h - 16)
            }
        }
        var room = middle.frame.insetBy(dx: 4, dy: 0)
        for b in [side, paste] where !b.isHidden {
            let own = min(130, b.sizeThatFits(CGSize(width: 160, height: full)).width)
            b.frame = CGRect(x: room.minX, y: 0, width: own, height: full)
            room.origin.x += own + 6
            room.size.width -= own + 6
        }
        label.frame = room
        if case .paste(_, _, let image, _) = show {
            if image != nil {
                picture.frame = CGRect(x: room.maxX - h, y: top, width: h, height: h)
                room.size.width -= h + 4
            }
            label.frame = CGRect(x: room.minX, y: top, width: room.width, height: 19)
            caption.frame = CGRect(x: room.minX, y: top + 19, width: room.width, height: 14)
        }
        if spinner.isAnimating {
            let text = min(label.intrinsicContentSize.width, room.width - 30)
            spinner.center = CGPoint(x: room.midX + text / 2 + 8, y: room.midY)
            label.frame = label.frame.offsetBy(dx: -10, dy: 0)
        }
    }
}

/// The last few seconds of the voice, newest on the left where the text grows.
final class WaveView: UIView {
    private var levels: [CGFloat] = []
    private let step: CGFloat = 5

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        contentMode = .redraw
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func push(_ v: CGFloat) {
        levels.append(min(1, sqrt(max(0, v)) * 2.2))
        let room = Int(bounds.width / step)
        if levels.count > room { levels.removeFirst(levels.count - room) }
        setNeedsDisplay()
    }

    override var isHidden: Bool { didSet { if isHidden { levels = [] }; setNeedsDisplay() } }

    override func draw(_ rect: CGRect) {
        let room = Int(bounds.width / step)
        for i in 0..<room {
            let v = i < levels.count ? levels[levels.count - 1 - i] : 0
            let h = max(3, v * bounds.height)
            (v > 0 ? UIColor.label : UIColor.tertiaryLabel).setFill()
            UIBezierPath(roundedRect: CGRect(x: CGFloat(i) * step + 1, y: bounds.midY - h / 2, width: 3, height: h), cornerRadius: 1.5).fill()
        }
    }
}
