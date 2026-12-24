import CoreText
import UIKit

/// The one thing this keyboard adds to Apple's: a bar above the keys, in the place of the suggestions.
/// Right: the language Enter translates into. Middle: what is going on. Left: the microphone, the wallet, the alphabet.
final class StripView: UIView {
    enum Show: Equatable {
        case idle(String)
        case note(String)
        /// Something a tap here will do.
        case ask(String)
        case busy(String)
        case fix(wrong: String, right: String)
        case undo(String)
        case listening
        /// What a swipe may have meant; the first is already typed.
        case words([String])
        /// Something just copied: a tap types it, and the button beside it explains it.
        case paste(String, caption: String, image: UIImage?, explain: Bool)
        /// Words that may finish the one being typed.
        case complete([String])
        /// The text as it would read in the other language: a tap puts it in the place of the text.
        /// `fix` is a word that seems misspelled, corrected; it has a button of its own.
        case live(String, fix: String?)
    }

    var onLang: (() -> Void)?
    var onMic: (() -> Void)?
    var onMiddle: (() -> Void)?
    var onWallet: (() -> Void)?
    var onScript: (() -> Void)?
    var onWord: ((Int) -> Void)?
    /// The small button beside the middle: explain what was copied, or correct a word.
    var onSide: (() -> Void)?
    /// Speech that comes out in the other language at once.
    var onLongMic: (() -> Void)?

    private let lang = UIButton(type: .system)
    /// Holds the three small buttons, in the same shape as the language on the other side.
    private let group = UIView()
    private let mic = UIButton(type: .system)
    private let middle = UIButton(type: .custom)
    private let label = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let wave = WaveView()
    private let wallet = UIButton(type: .system)
    private let scriptButton = UIButton(type: .system)
    private var wordButtons: [UIButton] = []
    private var dividers: [UIView] = []
    private let picture = UIImageView()
    private let caption = UILabel()
    private let side = UIButton(type: .system)
    private(set) var show: Show = .idle("")
    /// When it came up: a finger already on its way was meant for what stood here before.
    private(set) var since = Date()

    override init(frame: CGRect) {
        super.init(frame: frame)
        // As on the keys: without a trace of colour the empty parts would not feel a touch.
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)

        var pill = UIButton.Configuration.plain()
        pill.background.backgroundColor = Palette.key
        pill.cornerStyle = .capsule
        pill.baseForegroundColor = Palette.ink
        pill.image = UIImage(systemName: "chevron.up.chevron.down")
        pill.preferredSymbolConfigurationForImage = .init(pointSize: 10, weight: .semibold)
        pill.imagePlacement = .trailing
        pill.imagePadding = 5
        // The whole height answers the finger; only 32 points of it are drawn.
        pill.background.backgroundInsets = .init(top: 1, leading: 0, bottom: 5, trailing: 0)
        pill.contentInsets = .init(top: 1, leading: 13, bottom: 5, trailing: 11)
        pill.titleTextAttributesTransformer = .init { a in
            var a = a
            a.font = .systemFont(ofSize: 15, weight: .medium)
            return a
        }
        lang.configuration = pill
        lang.semanticContentAttribute = .forceRightToLeft
        lang.accessibilityIdentifier = "lang"
        lang.addAction(UIAction { [weak self] _ in self?.onLang?() }, for: .touchUpInside)

        group.backgroundColor = Palette.key
        group.layer.cornerRadius = 16
        group.isUserInteractionEnabled = false
        addSubview(group)

        mic.accessibilityIdentifier = "mic"
        mic.addAction(UIAction { [weak self] _ in self?.onMic?() }, for: .touchUpInside)
        let long = UILongPressGestureRecognizer(target: self, action: #selector(longMic))
        long.minimumPressDuration = 0.4
        mic.addGestureRecognizer(long)

        var c = UIButton.Configuration.plain()
        c.baseForegroundColor = Palette.ink
        c.background.backgroundColor = Palette.key
        c.cornerStyle = .capsule
        c.background.backgroundInsets = .init(top: 3, leading: 0, bottom: 3, trailing: 0)
        c.contentInsets = .init(top: 3, leading: 11, bottom: 3, trailing: 11)
        c.titleLineBreakMode = .byTruncatingTail
        c.titleTextAttributesTransformer = .init { a in
            var a = a
            a.font = .systemFont(ofSize: 14, weight: .semibold)
            return a
        }
        side.configuration = c
        side.accessibilityIdentifier = "side"
        side.addAction(UIAction { [weak self] _ in self?.onSide?() }, for: .touchUpInside)

        wallet.setImage(Self.icon("square.on.square"), for: .normal)
        wallet.tintColor = Palette.ink
        wallet.accessibilityIdentifier = "wallet"
        wallet.accessibilityLabel = "المحفظة"
        wallet.addAction(UIAction { [weak self] _ in self?.onWallet?() }, for: .touchUpInside)

        scriptButton.tintColor = Palette.ink
        scriptButton.accessibilityIdentifier = "script"
        scriptButton.addAction(UIAction { [weak self] _ in self?.onScript?() }, for: .touchUpInside)

        for i in 0..<3 {
            let b = UIButton(type: .system)
            b.tintColor = .label
            b.titleLabel?.font = .systemFont(ofSize: 17)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.minimumScaleFactor = 0.7
            b.accessibilityIdentifier = "word\(i)"
            b.addAction(UIAction { [weak self] _ in self?.onWord?(i) }, for: .touchUpInside)
            wordButtons.append(b)
            addSubview(b)
            if i < 2 {
                let d = UIView()
                d.backgroundColor = .separator
                dividers.append(d)
                addSubview(d)
            }
        }
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.layer.cornerRadius = 5
        picture.layer.cornerCurve = .continuous
        caption.font = .systemFont(ofSize: 11)
        caption.textColor = .secondaryLabel
        caption.textAlignment = .center

        middle.accessibilityIdentifier = "status"
        middle.addAction(UIAction { [weak self] _ in self?.onMiddle?() }, for: .touchUpInside)

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.75
        label.lineBreakMode = .byTruncatingTail
        label.isUserInteractionEnabled = false
        spinner.isUserInteractionEnabled = false
        spinner.hidesWhenStopped = true
        wave.isUserInteractionEnabled = false
        wave.isHidden = true
        for v in [middle, label, caption, picture, spinner, wave, lang, mic, wallet, scriptButton, side] { addSubview(v) }
        setScript(.arabic)
        set(.idle(""))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func longMic(_ g: UILongPressGestureRecognizer) { if g.state == .began { onLongMic?() } }

    /// Takes the colours of the theme.
    func recolour() {
        lang.configuration?.background.backgroundColor = Palette.key
        lang.configuration?.baseForegroundColor = Palette.ink
        side.configuration?.background.backgroundColor = Palette.key
        side.configuration?.baseForegroundColor = Palette.ink
        group.backgroundColor = Palette.key
        for b in [wallet, scriptButton] { b.tintColor = Palette.ink }
        set(show)
    }

    func setLang(_ name: String) {
        lang.configuration?.title = name
        lang.accessibilityLabel = "لغة الترجمة: \(name)"
        setNeedsLayout()
    }

    /// One size and one weight for all three.
    private static func icon(_ name: String) -> UIImage? {
        UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 14.5, weight: .medium))
    }

    /// A letter in a small key of its own, drawn as thick as the symbols beside it.
    private static func boxed(_ letter: String) -> UIImage {
        let side: CGFloat = 18
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { c in
            UIColor.black.setStroke()
            let box = UIBezierPath(roundedRect: CGRect(x: 0.75, y: 0.75, width: side - 1.5, height: side - 1.5), cornerRadius: 4.8)
            box.lineWidth = 1.5
            box.stroke()
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: letter, attributes: [
                .font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: UIColor.black,
            ]))
            let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            c.cgContext.textMatrix = .identity
            c.cgContext.translateBy(x: side / 2 - ink.midX, y: side / 2 + ink.midY)
            c.cgContext.scaleBy(x: 1, y: -1)
            c.cgContext.textPosition = .zero
            CTLineDraw(line, c.cgContext)
        }.withRenderingMode(.alwaysTemplate)
    }

    /// The button names the alphabet it leads to.
    func setScript(_ s: Script) {
        scriptButton.setImage(Self.boxed(s == .arabic ? "A" : "ع"), for: .normal)
        scriptButton.accessibilityLabel = s == .arabic ? "الكتابة بالإنجليزية" : "الكتابة بالعربية"
    }

    func set(_ s: Show) {
        if s != show { since = Date() }
        show = s
        for v in wordButtons + dividers + [picture, caption, side] { v.isHidden = true }
        label.numberOfLines = 1
        spinner.stopAnimating()
        wave.isHidden = true
        label.isHidden = false
        label.textColor = .secondaryLabel
        label.font = .systemFont(ofSize: 14)
        middle.isEnabled = false

        switch s {
        case .idle(let t):
            label.text = t
        case .note(let t):
            label.text = t
            label.textColor = .label
        case .ask(let t):
            label.text = t
            label.textColor = .label
            label.font = .systemFont(ofSize: 15, weight: .medium)
            middle.isEnabled = true
        case .busy(let t):
            label.text = t
            spinner.startAnimating()
        case .undo(let t):
            let line = NSMutableAttributedString(string: t + "  ", attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.secondaryLabel])
            line.append(.init(string: "تراجع", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .semibold), .foregroundColor: UIColor.label]))
            label.attributedText = line
            middle.isEnabled = true
        case .fix(let wrong, let right):
            // \u{2068}…\u{2069} keep a Latin word from pulling the arrow to the wrong side.
            let line = NSMutableAttributedString(string: "\u{2068}\(wrong)\u{2069}", attributes: [
                .font: UIFont.systemFont(ofSize: 17), .foregroundColor: UIColor.secondaryLabel,
                .strikethroughStyle: NSUnderlineStyle.single.rawValue, .strikethroughColor: UIColor.systemRed,
            ])
            line.append(.init(string: "  ←  ", attributes: [.font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.tertiaryLabel]))
            line.append(.init(string: "\u{2068}\(right)\u{2069}", attributes: [.font: UIFont.systemFont(ofSize: 17, weight: .semibold), .foregroundColor: UIColor.label]))
            let p = NSMutableParagraphStyle()
            p.baseWritingDirection = .rightToLeft
            p.alignment = .center
            line.addAttribute(.paragraphStyle, value: p, range: NSRange(location: 0, length: line.length))
            label.attributedText = line
            middle.isEnabled = true
        case .listening:
            label.isHidden = true
            wave.isHidden = false
        case .live(let t, let fix):
            if let fix { lend("✓ \u{2068}\(fix)\u{2069}", "صحّح إلى \(fix)") }
            // The end is what is being written; the beginning is known.
            label.text = t.count > 74 ? "…" + t.suffix(72).drop { !$0.isWhitespace } : t
            label.textColor = .label
            label.font = .systemFont(ofSize: 14)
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
            if can { lend("افهم", "افهم ما نسخته") }
            label.text = text
            label.font = .systemFont(ofSize: 15)
            label.textColor = .label
            caption.text = under
            caption.isHidden = false
            picture.image = image
            picture.isHidden = image == nil
            middle.isEnabled = true
        }
        middle.accessibilityLabel = s == .listening ? "يسمعك" : label.text

        let on = s == .listening
        mic.setImage(on ? UIImage(systemName: "stop.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 20)) : Self.icon("waveform"), for: .normal)
        mic.tintColor = on ? .systemRed : Palette.ink
        mic.accessibilityLabel = on ? "أوقف التسجيل" : "تكلّم"
        setNeedsLayout()
    }

    /// Shows the small button with this on it.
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
        let w = bounds.width, h = bounds.height - 4
        // The buttons are as high as the strip and touch each other; only the shape behind them is smaller.
        let part: CGFloat = 38
        group.frame = CGRect(x: Metrics.margin, y: 1, width: 3 * part + 4, height: 32)
        for (i, b) in [mic, wallet, scriptButton].enumerated() {
            b.frame = CGRect(x: Metrics.margin + 2 + CGFloat(i) * part, y: 0, width: part, height: h)
        }
        let start = group.frame.maxX + 5
        let pill = max(66, lang.sizeThatFits(CGSize(width: 200, height: 38)).width)
        lang.frame = CGRect(x: w - Metrics.margin - pill, y: 0, width: pill, height: bounds.height)
        middle.frame = CGRect(x: start, y: 0, width: lang.frame.minX - start - 5, height: h)
        wave.frame = middle.frame.insetBy(dx: 12, dy: 5)
        label.frame = middle.frame.insetBy(dx: 4, dy: 0)
        if let list = choices, !list.isEmpty {
            // The likeliest on the right, where Arabic starts reading.
            let part = middle.frame.width / CGFloat(list.count)
            for (i, b) in wordButtons.enumerated() where i < list.count {
                b.frame = CGRect(x: middle.frame.maxX - CGFloat(i + 1) * part, y: 0, width: part, height: h)
            }
            for (i, d) in dividers.enumerated() {
                d.frame = CGRect(x: middle.frame.maxX - CGFloat(i + 1) * part, y: 7, width: 1 / 3, height: h - 14)
            }
        }
        var room = middle.frame.insetBy(dx: 4, dy: 0)
        if !side.isHidden {
            let w = min(96, side.sizeThatFits(CGSize(width: 120, height: h)).width)
            side.frame = CGRect(x: room.minX - 2, y: 0, width: w, height: h)
            room.origin.x += w + 3
            room.size.width -= w + 3
            label.frame = room
        }
        if case .paste(_, _, let image, _) = show {
            if image != nil {
                picture.frame = CGRect(x: room.maxX - h + 4, y: 2, width: h - 4, height: h - 4)
                room.size.width -= h + 4
            }
            label.frame = CGRect(x: room.minX, y: 0, width: room.width, height: 20)
            caption.frame = CGRect(x: room.minX, y: 19, width: room.width, height: 14)
        }
        if spinner.isAnimating {
            let text = min(label.intrinsicContentSize.width, middle.frame.width - 30)
            spinner.center = CGPoint(x: middle.frame.midX + text / 2 + 6, y: h / 2)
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
