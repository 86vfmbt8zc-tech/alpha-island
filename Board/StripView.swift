import CoreText
import UIKit

/// The one thing this keyboard adds to Apple's: a bar above the keys, in the place of the suggestions.
/// With nothing to say it is a row of tools across the whole width. When there is something, that takes the width,
/// between two buttons that stay: on the right the translation, on or off; on the left the way back to the tools.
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
                self.refresh()
            }
        }

        live.configuration = Self.capsule(15, .medium)
        live.configuration?.image = UIImage(systemName: "translate") ?? UIImage(systemName: "character.bubble")
        live.configuration?.preferredSymbolConfigurationForImage = .init(pointSize: 18, weight: .medium)
        live.configuration?.contentInsets = .zero

        lang.configuration = Self.capsule(16, .medium)
        lang.configuration?.image = UIImage(systemName: "chevron.down")
        lang.configuration?.preferredSymbolConfigurationForImage = .init(pointSize: 11, weight: .semibold)
        lang.configuration?.imagePlacement = .trailing
        lang.configuration?.imagePadding = 6
        lang.semanticContentAttribute = .forceRightToLeft

        side.configuration = Self.capsule(15, .semibold)
        paste.configuration = Self.capsule(15, .semibold)
        paste.configuration?.title = "لصق"
        paste.accessibilityLabel = "ألصق ما نسخته"

        mic.setImage(Self.icon("mic"), for: .normal)
        mic.accessibilityLabel = "تكلّم"
        mic.accessibilityHint = "ضغطة مطوّلة: تكلّم ويُكتب باللغة الأخرى"
        let long = UILongPressGestureRecognizer(target: self, action: #selector(longMic))
        long.minimumPressDuration = 0.4
        mic.addGestureRecognizer(long)
        wallet.setImage(Self.icon("doc.on.clipboard"), for: .normal)
        wallet.accessibilityLabel = "المحفظة"
        scriptButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .medium)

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
        for v in [middle, label, caption, picture, spinner, wave] + wordButtons + dividers + [side, paste, mic, wallet, scriptButton, lang, live, more] { addSubview(v) }
        setScript(.arabic)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func longMic(_ g: UILongPressGestureRecognizer) { if g.state == .began { onLongMic?() } }

    /// The whole height answers the finger; only a part of it is drawn.
    private static func capsule(_ size: CGFloat, _ weight: UIFont.Weight) -> UIButton.Configuration {
        var c = UIButton.Configuration.plain()
        c.cornerStyle = .capsule
        c.background.backgroundInsets = .init(top: 2, leading: 0, bottom: 6, trailing: 0)
        c.contentInsets = .init(top: 0, leading: 14, bottom: 4, trailing: 14)
        c.titleLineBreakMode = .byTruncatingTail
        c.titleTextAttributesTransformer = .init { a in
            var a = a
            a.font = .systemFont(ofSize: size, weight: weight)
            return a
        }
        return c
    }

    private static func icon(_ name: String, _ size: CGFloat = 20) -> UIImage? {
        UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .regular))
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
        scriptButton.setTitle(s == .arabic ? "ABC" : Layout.lettersLabel(.arabic), for: .normal)
        scriptButton.accessibilityLabel = s == .arabic ? "الكتابة بالإنجليزية" : "الكتابة بالعربية"
    }

    func set(_ s: Show) {
        if s != show {
            since = Date()
            open = false
        }
        show = s
        refresh()
    }

    private func dress(_ b: UIButton, strong: Bool, faint: Bool = false) {
        let themed = Palette.theme.key != nil
        b.configuration?.background.backgroundColor = strong ? (themed ? Palette.ink : .systemBlue) : Palette.key
        let ink = strong ? (themed ? Palette.solid : .white) : Palette.ink
        b.configuration?.baseForegroundColor = faint ? ink.withAlphaComponent(0.45) : ink
    }

    private func refresh() {
        dress(live, strong: translates, faint: !translates)
        dress(lang, strong: false, faint: !translates)
        dress(side, strong: true)
        dress(paste, strong: false)
        for b in [mic, wallet, scriptButton, more] { b.tintColor = .label }

        let tools = showsTools
        for b in [mic, wallet, scriptButton, lang] { b.isHidden = !tools }
        for v in wordButtons + dividers + [picture, caption, side, paste, wave, label] { v.isHidden = true }
        more.isHidden = show == .idle
        middle.isHidden = tools
        spinner.stopAnimating()
        let on = show == .listening
        more.setImage(on ? Self.icon("stop.circle.fill", 26) : Self.icon(open ? "xmark" : "square.grid.2x2", 17), for: .normal)
        more.accessibilityLabel = on ? "أوقف التسجيل" : open ? "إخفاء الأدوات" : "الأدوات"
        if on { more.tintColor = .systemRed }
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
        // Drawn a little above the middle, because the system leaves space over the strip.
        let w = bounds.width, full = bounds.height, h = full - 4, m = Metrics.margin
        live.frame = CGRect(x: w - m - 50, y: 0, width: 50, height: full)
        more.frame = CGRect(x: 0, y: 0, width: 46, height: h)
        if showsTools {
            let name = max(84, min(130, lang.sizeThatFits(CGSize(width: 200, height: full)).width))
            lang.frame = CGRect(x: live.frame.minX - 7 - name, y: 0, width: name, height: full)
            let left = more.isHidden ? m : more.frame.maxX, part = (lang.frame.minX - 4 - left) / 3
            for (i, b) in [mic, wallet, scriptButton].enumerated() { b.frame = CGRect(x: left + CGFloat(i) * part, y: 0, width: part, height: h) }
            return
        }
        middle.frame = CGRect(x: more.frame.maxX, y: 0, width: live.frame.minX - 6 - more.frame.maxX, height: h)
        wave.frame = middle.frame.insetBy(dx: 10, dy: 6)
        if let list = choices, !list.isEmpty {
            // The likeliest on the right, where Arabic starts reading.
            let part = middle.frame.width / CGFloat(list.count)
            for (i, b) in wordButtons.enumerated() where i < list.count {
                b.frame = CGRect(x: middle.frame.maxX - CGFloat(i + 1) * part, y: 0, width: part, height: h)
            }
            for (i, d) in dividers.enumerated() {
                d.frame = CGRect(x: middle.frame.maxX - CGFloat(i + 1) * part, y: 9, width: 1 / 3, height: h - 18)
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
                picture.frame = CGRect(x: room.maxX - h + 6, y: 3, width: h - 6, height: h - 6)
                room.size.width -= h
            }
            label.frame = CGRect(x: room.minX, y: 2, width: room.width, height: 21)
            caption.frame = CGRect(x: room.minX, y: 22, width: room.width, height: 15)
        }
        if spinner.isAnimating {
            let text = min(label.intrinsicContentSize.width, room.width - 30)
            spinner.center = CGPoint(x: room.midX + text / 2 + 8, y: h / 2)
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
