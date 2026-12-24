import UIKit

/// The one thing this keyboard adds to Apple's: a bar above the keys, in the place of the suggestions.
/// Right: the language Enter translates into. Middle: what is going on. Left: the microphone.
final class StripView: UIView {
    enum Show: Equatable {
        case idle(String)
        case note(String)
        case busy(String)
        case fix(wrong: String, right: String)
        case undo(String)
        case listening
    }

    var onLang: (() -> Void)?
    var onMic: (() -> Void)?
    var onMiddle: (() -> Void)?

    private let lang = UIButton(type: .system)
    private let mic = UIButton(type: .system)
    private let middle = UIButton(type: .custom)
    private let label = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let wave = WaveView()
    private(set) var show: Show = .idle("")

    override init(frame: CGRect) {
        super.init(frame: frame)
        // As on the keys: without a trace of colour the empty parts would not feel a touch.
        backgroundColor = UIColor(white: 0.5, alpha: 0.005)

        var pill = UIButton.Configuration.plain()
        pill.background.backgroundColor = Palette.key
        pill.cornerStyle = .capsule
        pill.baseForegroundColor = .label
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

        mic.tintColor = .label
        mic.accessibilityIdentifier = "mic"
        mic.addAction(UIAction { [weak self] _ in self?.onMic?() }, for: .touchUpInside)

        middle.accessibilityIdentifier = "status"
        middle.addAction(UIAction { [weak self] _ in self?.onMiddle?() }, for: .touchUpInside)

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        label.isUserInteractionEnabled = false
        spinner.isUserInteractionEnabled = false
        spinner.hidesWhenStopped = true
        wave.isUserInteractionEnabled = false
        wave.isHidden = true
        for v in [middle, label, spinner, wave, lang, mic] { addSubview(v) }
        set(.idle(""))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func setLang(_ name: String) {
        lang.configuration?.title = name
        lang.accessibilityLabel = "لغة الترجمة: \(name)"
        setNeedsLayout()
    }

    func set(_ s: Show) {
        show = s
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
        }
        middle.accessibilityLabel = s == .listening ? "يسمعك" : label.text

        let on = s == .listening
        mic.setImage(UIImage(systemName: on ? "stop.circle.fill" : "mic", withConfiguration: UIImage.SymbolConfiguration(pointSize: on ? 25 : 20)), for: .normal)
        mic.tintColor = on ? .systemRed : .label
        mic.accessibilityLabel = on ? "أوقف التسجيل" : "تكلّم"
        setNeedsLayout()
    }

    func level(_ rms: Float) { wave.push(CGFloat(rms)) }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Drawn a little above the middle, because the system leaves space over the strip.
        let w = bounds.width, h = bounds.height - 4
        mic.frame = CGRect(x: 2, y: 0, width: 48, height: h)
        let pill = max(66, lang.sizeThatFits(CGSize(width: 200, height: 38)).width)
        lang.frame = CGRect(x: w - Metrics.margin - pill, y: 0, width: pill, height: bounds.height)
        middle.frame = CGRect(x: 52, y: 0, width: lang.frame.minX - 52 - 6, height: h)
        wave.frame = middle.frame.insetBy(dx: 12, dy: 5)
        label.frame = middle.frame.insetBy(dx: 4, dy: 0)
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
