import UIKit

/// A control that still counts as pressed when the finger lets go a little beside it.
class NearControl: UIControl {
    override func point(inside p: CGPoint, with event: UIEvent?) -> Bool { bounds.insetBy(dx: -14, dy: -14).contains(p) }
}

/// The sign of the keyboard itself: an alpha in one stroke. It leads to the tools.
enum Mark {
    static let name = "alpha"
    @MainActor static let alpha: UIImage = {
        let k: CGFloat = 19.5 / 24
        return UIGraphicsImageRenderer(size: CGSize(width: 24 * k, height: 24 * k)).image { c in
            c.cgContext.scaleBy(x: k, y: k)
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 19.6, y: 5.6))
            p.addCurve(to: CGPoint(x: 9.6, y: 18.4), controlPoint1: CGPoint(x: 17.7, y: 12.2), controlPoint2: CGPoint(x: 14.6, y: 18.4))
            p.addCurve(to: CGPoint(x: 4, y: 12), controlPoint1: CGPoint(x: 6.1, y: 18.4), controlPoint2: CGPoint(x: 4, y: 15.6))
            p.addCurve(to: CGPoint(x: 9.6, y: 5.6), controlPoint1: CGPoint(x: 4, y: 8.4), controlPoint2: CGPoint(x: 6.1, y: 5.6))
            p.addCurve(to: CGPoint(x: 20, y: 18.4), controlPoint1: CGPoint(x: 14.6, y: 5.6), controlPoint2: CGPoint(x: 15.9, y: 18.4))
            p.lineWidth = 3.3
            p.lineCapStyle = .round
            p.lineJoinStyle = .round
            UIColor.black.setStroke()
            p.stroke()
        }.withRenderingMode(.alwaysTemplate)
    }()

    /// Both alphabets side by side, the one in use lit. A template picture: it takes the ink of the theme and keeps how strongly each letter shows.
    @MainActor static func letters(_ lit: Script) -> UIImage {
        let size = CGSize(width: 29, height: 26)
        return UIGraphicsImageRenderer(size: size).image { c in
            let ctx = c.cgContext
            for (letter, script, x) in [("A", Script.english, 7), ("ع", .arabic, 22.5)] as [(String, Script, CGFloat)] {
                let on = script == lit
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: letter, attributes: [
                    .font: UIFont.systemFont(ofSize: 17.5, weight: on ? .semibold : .regular),
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): UIColor(white: 0, alpha: on ? 1 : 0.38).cgColor,
                ]))
                // By their ink, not by their line: ع hangs lower than A stands high.
                let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
                ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
                ctx.textPosition = CGPoint(x: x - ink.midX, y: size.height / 2 + ink.midY)
                CTLineDraw(line, ctx)
            }
        }.withRenderingMode(.alwaysTemplate)
    }
}

/// One button of the strip. It is shaped like the keys under it, answers over the whole height of the strip,
/// and changes only what is new: the strip follows every letter, so nothing here may be dear.
final class StripKey: NearControl {
    enum Look { case soft, strong, stop }

    private let ground = UIView()
    /// The picture of the button, in a look that has pictures.
    private let art = CALayer()
    let label = UILabel()
    let icon = UIImageView()
    /// The symbol stands left of the words, as an arrow that opens something does.
    var iconLeads = false
    /// A small arrow left of everything: held, this button has more to choose from.
    private lazy var arrow: UIImageView = {
        let v = UIImageView(image: UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)))
        v.contentMode = .center
        addSubview(v)
        return v
    }()
    var hasMore = false { didSet { arrow.isHidden = !hasMore; setNeedsLayout() } }
    private(set) var look = Look.soft

    init(_ id: String) {
        super.init(frame: .zero)
        accessibilityIdentifier = id
        isAccessibilityElement = true
        accessibilityTraits = .button
        ground.isUserInteractionEnabled = false
        ground.layer.cornerRadius = Metrics.corner
        ground.layer.cornerCurve = .continuous
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.62
        label.lineBreakMode = .byTruncatingTail
        icon.contentMode = .center
        for v in [ground, label, icon] { addSubview(v) }
        layer.insertSublayer(art, at: 0)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func set(_ title: String?, icon name: String? = nil, size: CGFloat = 16, look: Look = .soft, points: CGFloat = 15.5, spoken: String? = nil) {
        if label.text != title { label.text = title; setNeedsLayout() }
        self.points = points
        let symbol = name.map { "\($0) \(size)" }
        if symbol != iconKey {
            iconKey = symbol
            icon.image = name == Mark.name ? Mark.alpha : name.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .medium)) }
            setNeedsLayout()
        }
        self.look = look
        accessibilityLabel = spoken ?? title
        dress()
    }
    private var iconKey: String?
    private var points: CGFloat = 15.5
    private var fontKey: String?

    /// Takes its colours from the theme and from whether a finger is on it.
    func dress() {
        let hand = "\(points) \(Palette.skin?.id ?? "")"
        if hand != fontKey {
            fontKey = hand
            label.font = Palette.font(points)
            setNeedsLayout()
        }
        let skin = look == .stop ? nil : Palette.skin
        let themed = Palette.theme.key != nil
        let paper: UIColor, ink: UIColor
        switch look {
        case .soft where skin != nil: (paper, ink) = (.clear, skin!.ink(.tool, isHighlighted))
        case .strong where skin != nil: (paper, ink) = (.clear, skin!.ink(.act, isHighlighted))
        case .soft: (paper, ink) = (isHighlighted ? Palette.keyDown : Palette.keyEmpty, Palette.ink)
        case .strong: (paper, ink) = (themed ? Palette.ink : .systemBlue, themed ? Palette.solid : .white)
        case .stop: (paper, ink) = (.systemRed, .white)
        }
        ground.backgroundColor = paper
        ground.alpha = isHighlighted && look != .soft ? 0.75 : 1
        lay()
        let sunk = skin.map { CGAffineTransform(translationX: 0, y: $0.drop(look == .strong ? .act : .tool, isHighlighted)) } ?? .identity
        for v in written where v.transform != sunk { v.transform = sunk }
        label.textColor = ink
        icon.tintColor = ink
        if hasMore { arrow.tintColor = ink }
    }

    /// What stands on the button.
    private var written: [UIView] { hasMore ? [label, icon, arrow] : [label, icon] }

    private func lay() {
        guard look != .stop, let skin = Palette.skin else { return art.contents = nil }
        skin.lay(look == .strong ? .act : .tool, isHighlighted, art, over: ground.frame)
    }

    override var isHighlighted: Bool { didSet { if isHighlighted != oldValue { dress() } } }

    override func layoutSubviews() {
        super.layoutSubviews()
        let band = CGRect(x: 0, y: Metrics.band.lowerBound, width: bounds.width, height: Metrics.band.upperBound - Metrics.band.lowerBound)
        // Places are set without the sinking of a pressed key.
        for v in written { v.transform = .identity }
        defer { dress() }
        ground.frame = band
        let has = label.text?.isEmpty == false, picture = icon.image?.size ?? .zero
        guard has else {
            label.frame = .zero
            icon.frame = band
            return
        }
        let gap: CGFloat = picture == .zero ? 0 : 6
        let more: CGFloat = hasMore ? (arrow.image?.size.width ?? 0) + 5 : 0
        let room = band.width - 10 - picture.width - gap - more
        let own = min(room, ceil(label.intrinsicContentSize.width))
        let first = band.midX - (own + gap + picture.width + more) / 2 + more
        if hasMore { arrow.frame = CGRect(x: first - more, y: band.minY + 1, width: more - 5, height: band.height) }
        // Arabic letters hang lower than they stand high: a point down brings them level with the symbols.
        label.frame = CGRect(x: iconLeads ? first + picture.width + gap : first, y: band.minY + 1, width: own, height: band.height)
        icon.frame = CGRect(x: iconLeads ? first : first + own + gap, y: band.minY + (iconLeads ? 1 : 0), width: picture.width, height: band.height)
    }
}

/// The one thing this keyboard adds to Apple's: a bar above the keys, in the place of the suggestions.
///
/// It is a row of keys like the others and keeps to the columns of the digits: the ends stand over one digit, the rest over two.
/// That gives each of the four in the middle about twelve millimetres, where a thumb needs nine (Parhi, Karlson and Bederson, 2006).
/// What stands at the ends stays there whatever happens in between, so that the hand can learn it:
/// on the right the translation, on the left the way to the tools. Between them, the keys on the left do something
/// and the words on the right say something.
final class StripView: UIView {
    /// The text as it reads in the other language while it is being typed.
    struct Live: Equatable {
        /// The translation, or what is said in its place before there is one.
        var text: String
        /// It belongs to an earlier state of the text, or is not one yet.
        var faint = false
        /// A new one is on its way.
        var busy = false
        /// A tap takes it, or asks again.
        var taps = true
        var side = Side.none
    }
    /// The key beside the translation.
    enum Side: Equatable {
        case none
        /// Puts right what seems misspelled.
        case fix(String)
        /// Finishes the word, or writes a sum or a shortcut out.
        case word(String)
        /// Takes back a word that was put right without being asked.
        case back(String)
    }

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
        /// Something has been written. It can be taken back and, in another language, listened to.
        case undo(String, caption: String?, speaks: Bool)
        /// The microphone is open; with the language when that is what comes out.
        case listening(String?)
        /// What a swipe may have meant; the first is already typed.
        case words([String])
        /// Something just copied: put it here, or say what it means. A picture can only be pasted by Apple's keyboard, where there is one.
        case paste(String, caption: String, image: UIImage?, explain: Bool, text: Bool, apple: Bool)
        /// Words that may finish the one being typed, or stand in its place; or what goes into a field like this one.
        case complete([String])
        case live(Live)
        /// The languages used lately, while a finger is held on the language.
        case tongues([String], Int?)
    }

    /// Translation on or off.
    var onLive: (() -> Void)?
    /// Which language.
    var onLang: (() -> Void)?
    var onMic: (() -> Void)?
    /// Speech that comes out in the other language at once.
    var onVoice: (() -> Void)?
    var onWallet: (() -> Void)?
    var onScript: (() -> Void)?
    var onMiddle: (() -> Void)?
    var onWord: ((Int) -> Void)?
    /// The first key beside the tools, and the second.
    var onFirst: (() -> Void)?
    var onSecond: (() -> Void)?
    /// A finger is held on the language: show the last ones. Then where it goes, and what it chose.
    var onTongues: (() -> Void)?
    /// The same for the microphone: show the ways it can write. Then where the finger is, in the points of the strip, and whether it has been lifted.
    var onHands: (() -> Void)?
    var onHandsSlide: ((CGPoint, Bool) -> Void)?
    private var hands = false
    var onTongue: ((Int?) -> Void)?

    private let live = StripKey("live")
    private let lang = StripKey("lang")
    private let voice = StripKey("voice")
    private let mic = StripKey("mic")
    private let wallet = StripKey("wallet")
    private let scriptKey = StripKey("script")
    /// Leads to the tools and back; while the microphone is open, it ends the recording.
    private let more = StripKey("more")
    private let first = StripKey("side")
    private let second = StripKey("second")
    private var tongueKeys: [StripKey] = []

    private let middle = NearControl()
    /// Under the words, where the ground of a look has a pattern that would run through them.
    private let plate = UIView()
    private let label = UILabel()
    private let caption = UILabel()
    private let picture = UIImageView()
    private let wave = WaveView()
    private let runner = Runner()
    private var wordButtons: [UIButton] = []
    private var dividers: [UIView] = []

    private(set) var show: Show = .idle
    /// When it came up: a finger already on its way was meant for what stood here before.
    private(set) var since = Date()
    /// The tools were asked for although there is something to say.
    private var open = false { didSet { closing?.invalidate(); closing = nil } }
    private var closing: Timer?
    private var translates = true
    private var isListening: Bool { if case .listening = show { true } else { false } }
    private var showsTools: Bool { show == .idle || open && !isListening }

    override init(frame: CGRect) {
        super.init(frame: frame)
        // As on the keys: without a trace of colour the empty parts would not feel a touch.
        backgroundColor = UIColor(white: 0.5, alpha: 0.012)

        func on(_ k: UIControl, _ act: @escaping () -> Void) { k.addAction(UIAction { _ in act() }, for: .touchUpInside) }
        on(live) { [weak self] in self?.onLive?() }
        on(lang) { [weak self] in self?.onLang?() }
        on(voice) { [weak self] in self?.onVoice?() }
        on(mic) { [weak self] in self?.onMic?() }
        on(wallet) { [weak self] in self?.onWallet?() }
        on(scriptKey) { [weak self] in self?.onScript?() }
        on(middle) { [weak self] in self?.onMiddle?() }
        on(first) { [weak self] in self?.onFirst?() }
        on(second) { [weak self] in self?.onSecond?() }
        on(more) { [weak self] in
            guard let self else { return }
            if self.isListening { self.onMic?() } else if case .tongues = self.show { self.onTongue?(nil) } else { self.turn() }
        }
        middle.accessibilityIdentifier = "status"
        middle.isAccessibilityElement = true

        lang.iconLeads = true
        voice.set(nil, spoken: "تكلّم بالعربية ويُكتب باللغة الأخرى")
        voice.icon.image = Self.bubble
        mic.hasMore = true
        setHand(.spoken)
        wallet.set(nil, icon: "clipboard", size: 16, spoken: "المحفظة")

        for i in 0..<4 {
            let k = StripKey("tongue\(i)")
            on(k) { [weak self] in self?.onTongue?(i) }
            tongueKeys.append(k)
        }
        for i in 0..<3 {
            let b = UIButton(type: .system)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.minimumScaleFactor = 0.6
            b.accessibilityIdentifier = "word\(i)"
            on(b) { [weak self] in self?.onWord?(i) }
            wordButtons.append(b)
            if i < 2 {
                let d = UIView()
                dividers.append(d)
            }
        }
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.layer.cornerRadius = 6
        picture.layer.cornerCurve = .continuous
        caption.font = .systemFont(ofSize: 11)
        caption.textAlignment = .center
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.75
        label.lineBreakMode = .byTruncatingTail
        for v in [label, wave, picture, caption, runner] { v.isUserInteractionEnabled = false }
        plate.isUserInteractionEnabled = false
        plate.layer.cornerRadius = Metrics.corner
        plate.layer.cornerCurve = .continuous
        for v in [plate, middle, label, caption, picture, wave, runner] + wordButtons + dividers + tongueKeys + [first, second, mic, wallet, scriptKey, voice, lang, live, more] { addSubview(v) }

        let hold = UILongPressGestureRecognizer(target: self, action: #selector(held))
        hold.minimumPressDuration = 0.32
        hold.delegate = self
        addGestureRecognizer(hold)
        for d in [UISwipeGestureRecognizer.Direction.left, .right] {
            let s = UISwipeGestureRecognizer(target: self, action: #selector(swiped))
            s.direction = d
            s.delaysTouchesEnded = false
            addGestureRecognizer(s)
        }
        dressWords()
        setScript(.arabic)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// A bubble with a voice in it. Apple has no such symbol, so it is put together from two.
    private static let bubble: UIImage? = {
        func symbol(_ n: String, _ size: CGFloat, _ w: UIImage.SymbolWeight) -> UIImage? {
            UIImage(systemName: n, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: w))?.withTintColor(.black, renderingMode: .alwaysOriginal)
        }
        guard let out = symbol("bubble.left", 18, .medium), let voice = symbol("waveform", 9.5, .bold) else { return nil }
        return UIGraphicsImageRenderer(size: out.size).image { _ in
            out.draw(at: .zero)
            // The tail hangs below, so the middle of the bubble lies a little above that of the picture.
            voice.draw(at: CGPoint(x: (out.size.width - voice.size.width) / 2, y: out.size.height * 0.46 - voice.size.height / 2))
        }.withRenderingMode(.alwaysTemplate)
    }()

    // MARK: Gestures

    /// A swipe along the strip brings the tools, and another one what stood there.
    @objc private func swiped() {
        if show != .idle, !isListening { turn() }
    }

    private func turn() {
        if case .tongues = show { return }
        open.toggle()
        fade()
        refresh()
        // Whoever only looked gets the words back without asking.
        if open {
            closing = .scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.open else { return }
                    self.turn()
                }
            }
        }
    }

    /// Held on the language, or on the switch beside it: the last languages come up under the finger, which slides to one and lets go.
    /// Let go without sliding, they stay for a tap. Held on the microphone, a page with the ways it can write comes up, and the finger slides down to it.
    @objc private func held(_ g: UILongPressGestureRecognizer) {
        let at = g.location(in: self)
        switch g.state {
        case .began:
            heldAt = at.x
            hands = showsTools && mic.frame.contains(at)
            if hands { onHands?() } else { onTongues?() }
        case .changed where hands:
            onHandsSlide?(at, false)
        case .ended where hands, .cancelled where hands, .failed where hands:
            hands = false
            onHandsSlide?(g.state == .ended ? at : CGPoint(x: -100, y: -100), true)
        case .changed:
            guard case .tongues(let names, let old) = show, let from = heldAt, abs(at.x - from) > 14 || old != nil && slid else { return }
            slid = true
            let now = tongueKeys.prefix(names.count).firstIndex { $0.frame.minX - 3 <= at.x && at.x <= $0.frame.maxX + 3 }
            if now != old { set(.tongues(names, now)) }
        case .ended:
            if slid, case .tongues(_, let i) = show { onTongue?(i) }
            (heldAt, slid) = (nil, false)
        case .cancelled, .failed:
            if case .tongues = show { onTongue?(nil) }
            (heldAt, slid) = (nil, false)
        default: break
        }
    }
    private var heldAt: CGFloat?
    private var slid = false

    // MARK: What is shown

    /// Takes the colours of the theme.
    func recolour() {
        dressWords()
        for k in [live, lang, voice, mic, wallet, scriptKey, more, first, second] + tongueKeys { k.dress() }
        refresh()
    }

    /// The words that lie on the strip itself.
    private func dressWords() {
        for b in wordButtons {
            b.tintColor = Palette.text
            b.titleLabel?.font = Palette.font(18, .regular)
        }
        for d in dividers { d.backgroundColor = Palette.line }
        caption.textColor = Palette.dim
        plate.backgroundColor = Palette.skin.flatMap { $0.style == .light ? $0.sheet.withAlphaComponent(0.78) : nil }
    }

    func setLang(_ name: String, on: Bool) {
        translates = on
        lang.set(name, icon: "chevron.down", size: 10.5, spoken: "لغة الترجمة: \(name)")
        refresh()
    }

    func setScript(_ s: Script) {
        scriptKey.set(nil, spoken: s == .arabic ? "الكتابة بالإنجليزية" : "الكتابة بالعربية")
        scriptKey.icon.image = Mark.letters(s)
    }

    /// The microphone names the way it writes.
    func setHand(_ h: Hand) {
        mic.set(h.name, icon: "mic", size: 16, points: 13, spoken: "تكلّم ويُكتب ما تقوله، \(h.name). اضغط مطوّلًا للاختيار")
    }

    func set(_ s: Show) {
        let tools = showsTools, kind = Self.kind(s)
        if kind != Self.kind(show) {
            since = Date()
            // What comes up while someone reaches for a tool waits; only what was asked for takes the tools away.
            if !Self.waits.contains(kind) { open = false }
        }
        show = s
        // Between the tools and the words the strip fades; from word to word it must not.
        if tools != showsTools { fade() }
        refresh()
    }

    /// Two translations one after the other are the same kind of thing: what a finger is on its way to is still there.
    private static func kind(_ s: Show) -> Int {
        switch s {
        case .idle: 0
        case .quiet: 1
        case .note: 2
        case .ask: 3
        case .busy: 4
        case .fix: 5
        case .undo: 6
        case .listening: 7
        case .words: 8
        case .paste: 9
        case .complete: 10
        case .live(let l): switch l.side { case .fix: 11; default: 12 }
        case .tongues: 13
        }
    }

    private static let waits: Set<Int> = [1, 8, 9, 10, 11, 12]

    /// Typing goes on: the words come back.
    func closeTools() {
        guard open else { return }
        open = false
        fade()
        refresh()
    }

    private func fade() {
        guard window != nil else { return }
        let t = CATransition()
        t.type = .fade
        t.duration = 0.14
        layer.add(t, forKey: "fade")
    }

    private func refresh() {
        let tools = showsTools
        live.set(nil, icon: Self.translateSymbol, size: 15.5, look: translates ? .strong : .soft, spoken: translates ? "الترجمة تعمل" : "الترجمة متوقفة")
        for k in [mic, wallet, scriptKey, lang, voice] { k.isHidden = !tools }
        for v in wordButtons + dividers + tongueKeys + [first, second, picture, caption, wave, label] { v.isHidden = true }
        more.isHidden = show == .idle
        middle.isHidden = tools
        plate.isHidden = tools || plate.backgroundColor == nil || show == .quiet
        if case .tongues = show { plate.isHidden = true }
        runner.runs = false
        var shut = open
        if case .tongues = show { shut = true }
        more.set(nil, icon: isListening ? "stop.fill" : shut ? "xmark" : Mark.name, size: isListening ? 15 : 14, look: isListening ? .stop : .soft,
                 spoken: isListening ? "أوقف التسجيل" : shut ? "رجوع" : "الأدوات")
        if !tools { content() }
        setNeedsLayout()
        #if DEBUG
        note()
        #endif
    }

    #if DEBUG
    /// What an eye sees between the two ends, for the tests: whatever changes here while someone types is a flicker.
    private func note() {
        var now = showsTools ? "tools" : ""
        if !showsTools {
            if !label.isHidden, let t = label.text { now += t + (label.alpha < 1 ? " (faint)" : "") }
            for k in [first, second] where !k.isHidden { now += " [\(k.label.text ?? "")]" }
            now += wordButtons.filter { !$0.isHidden }.map { " | \($0.title(for: .normal) ?? "")" }.joined()
        }
        if now.isEmpty { now = "blank" }
        guard now != noted else { return }
        noted = now
        NSLog("lawha strip %.3f %@", CACurrentMediaTime(), now)
    }
    private var noted = ""
    #endif
    private static let translateSymbol = UIImage(systemName: "translate") == nil ? "character.bubble" : "translate"

    private func content() {
        label.isHidden = false
        label.numberOfLines = 1
        label.textColor = Palette.text
        label.alpha = 1
        label.font = .systemFont(ofSize: 15)
        middle.isEnabled = false
        middle.accessibilityLabel = nil
        switch show {
        case .idle, .quiet:
            label.isHidden = true
        case .note(let t):
            label.text = t
        case .ask(let t):
            label.text = t
            label.font = .systemFont(ofSize: 16, weight: .medium)
            middle.isEnabled = true
        case .busy(let t):
            label.text = t
            label.textColor = Palette.dim
            runner.runs = true
        case .undo(let t, let under, let speaks):
            lend(first, "تراجع")
            if speaks { lend(second, "اسمعها", icon: "speaker.wave.2", look: .strong) }
            label.text = t
            say(under)
            middle.isEnabled = true
        case .fix(let wrong, let right):
            lend(first, "صحّح", icon: "checkmark", look: .strong)
            // \u{2068}…\u{2069} keep a Latin word from pulling the arrow to the wrong side.
            let line = NSMutableAttributedString(string: "\u{2068}\(wrong)\u{2069}", attributes: [
                .font: UIFont.systemFont(ofSize: 18), .foregroundColor: Palette.dim,
                .strikethroughStyle: NSUnderlineStyle.single.rawValue, .strikethroughColor: UIColor.systemRed,
            ])
            line.append(.init(string: "  ←  ", attributes: [.font: UIFont.systemFont(ofSize: 16), .foregroundColor: Palette.faint]))
            line.append(.init(string: "\u{2068}\(right)\u{2069}", attributes: [.font: UIFont.systemFont(ofSize: 18, weight: .semibold), .foregroundColor: Palette.text]))
            let p = NSMutableParagraphStyle()
            p.baseWritingDirection = .rightToLeft
            p.alignment = .center
            line.addAttribute(.paragraphStyle, value: p, range: NSRange(location: 0, length: line.length))
            label.attributedText = line
            middle.isEnabled = true
        case .listening(let into):
            wave.isHidden = false
            label.text = into
            label.isHidden = into == nil
            label.textColor = Palette.dim
            middle.isEnabled = true
        case .live(let l):
            // The end is what is being written; the beginning is known.
            label.text = l.text.count > 66 ? "…" + l.text.suffix(64).drop { !$0.isWhitespace } : l.text
            label.numberOfLines = 2
            label.alpha = l.faint ? (Palette.skin == nil ? 0.5 : 0.7) : 1
            runner.runs = l.busy
            middle.isEnabled = l.taps
            switch l.side {
            case .none: break
            case .fix(let t): lend(first, t, icon: "checkmark", look: .strong, spoken: "صحّح إلى \(t)")
            case .word(let t): lend(first, t)
            case .back(let t): lend(first, t, icon: "arrow.uturn.backward", spoken: "أعد \(t)")
            }
        case .words(let list), .complete(let list):
            label.isHidden = true
            for (i, b) in wordButtons.enumerated() where i < list.count {
                if b.title(for: .normal) != list[i] { UIView.performWithoutAnimation { b.setTitle(list[i], for: .normal); b.layoutIfNeeded() } }
                b.isHidden = false
            }
            for (i, d) in dividers.enumerated() { d.isHidden = i + 1 >= list.count }
        case .paste(let text, let under, let image, let explain, let isText, let apple):
            if explain { lend(first, "ترجم", look: .strong, spoken: "ترجم ما نسخته إلى العربية") }
            if isText { lend(explain ? second : first, "لصق", look: explain ? .soft : .strong, spoken: "ألصق ما نسخته") }
            if apple { lend(first, "لوحة آبل", look: .strong, spoken: "ألصقها بلوحة آبل") }
            label.text = text
            say(under)
            picture.image = image
            picture.isHidden = image == nil
            middle.isEnabled = true
        case .tongues(let names, let chosen):
            label.isHidden = true
            for (i, k) in tongueKeys.enumerated() where i < names.count {
                k.set(names[i], look: i == chosen ? .strong : .soft)
                k.isHidden = false
            }
        }
        middle.accessibilityLabel = isListening ? "يسمعك" : label.text
    }

    private func lend(_ k: StripKey, _ title: String, icon: String? = nil, look: StripKey.Look = .soft, spoken: String? = nil) {
        k.set(title, icon: icon, size: 12, look: look, spoken: spoken)
        k.isHidden = false
    }

    private func say(_ under: String?) {
        caption.text = under
        caption.isHidden = under == nil
    }

    func level(_ rms: Float) { wave.push(CGFloat(rms)) }

    // MARK: Places

    /// From one edge of the digits' columns to another, over the whole height.
    private func columns(_ a: CGFloat, _ b: CGFloat) -> CGRect {
        let step = (bounds.width - 2 * Metrics.margin + Metrics.gap) / 10
        return CGRect(x: Metrics.margin + a * step, y: 0, width: (b - a) * step - Metrics.gap, height: bounds.height)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let top = Metrics.band.lowerBound, h = Metrics.band.upperBound - top
        // The outermost keys answer up to the edge of the screen.
        live.frame = columns(9, 10)
        more.frame = columns(0, 1)
        if showsTools {
            lang.frame = columns(7, 9)
            voice.frame = columns(5, 7)
            mic.frame = columns(3, 5)
            // With the way back in the corner, the last two share the room of one.
            wallet.frame = more.isHidden ? columns(1, 3) : columns(2, 3)
            scriptKey.frame = more.isHidden ? columns(0, 1) : columns(1, 2)
            return
        }
        first.frame = columns(1, 3)
        second.frame = columns(3, 5)
        for (i, k) in tongueKeys.enumerated() { k.frame = columns(CGFloat(7 - 2 * i), CGFloat(9 - 2 * i)) }

        // The room for words does not depend on whether there is a key beside a translation: it must not jump.
        var from: CGFloat = second.isHidden ? first.isHidden ? 1 : 3 : 5
        if case .live = show { from = 3 }
        let room = columns(from, 9)
        middle.frame = room
        plate.frame = CGRect(x: room.minX, y: top, width: room.width, height: h)
        if isListening { plate.frame = CGRect(x: columns(1, 9).minX, y: top, width: columns(1, 9).width, height: h) }
        label.frame = CGRect(x: room.minX + 4, y: top, width: room.width - 8, height: h)
        runner.frame = CGRect(x: room.minX, y: top + h - 1.5, width: room.width, height: 2.5)
        if case .listening(let into) = show {
            wave.frame = columns(1, into == nil ? 9 : 6).insetBy(dx: 4, dy: 0)
            wave.frame.origin.y = top + 5
            wave.frame.size.height = h - 10
            label.frame = CGRect(x: columns(6, 9).minX, y: top, width: columns(6, 9).width, height: h)
        }
        let list: [String]? = switch show {
        case .words(let l), .complete(let l): l
        default: nil
        }
        if let list, !list.isEmpty {
            // The likeliest on the right, where Arabic starts reading.
            let part = room.width / CGFloat(list.count)
            for (i, b) in wordButtons.enumerated() where i < list.count {
                b.frame = CGRect(x: room.maxX - CGFloat(i + 1) * part, y: 0, width: part, height: bounds.height)
            }
            for (i, d) in dividers.enumerated() {
                d.frame = CGRect(x: room.maxX - CGFloat(i + 1) * part, y: top + 8, width: 1 / 3, height: h - 16)
            }
        }
        if !caption.isHidden {
            var words = label.frame
            if !picture.isHidden {
                picture.frame = CGRect(x: words.maxX - h, y: top, width: h, height: h)
                words.size.width -= h + 4
            }
            label.frame = CGRect(x: words.minX, y: top, width: words.width, height: 20)
            caption.frame = CGRect(x: words.minX, y: top + 19, width: words.width, height: 14)
        }
    }

    override func point(inside p: CGPoint, with event: UIEvent?) -> Bool { bounds.insetBy(dx: 0, dy: -Metrics.air).contains(p) && p.y < bounds.maxY }

    /// The ends reach to the sides of the screen, and everything reaches up to the edge of the keyboard: a target at an edge is hard to miss.
    override func hitTest(_ p: CGPoint, with event: UIEvent?) -> UIView? {
        guard self.point(inside: p, with: event) else { return nil }
        let half = Metrics.gap / 2
        let q = CGPoint(x: min(max(p.x, Metrics.margin + 1), bounds.width - Metrics.margin - 1), y: min(max(p.y, 1), bounds.height - 1))
        for v in subviews.reversed() where !v.isHidden && v.isUserInteractionEnabled && v is UIControl {
            guard (v as? UIControl)?.isEnabled == true, v.frame.insetBy(dx: -half, dy: 0).contains(q) else { continue }
            return v
        }
        return self
    }
}

extension StripView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let at = touch.location(in: self)
        if isListening { return false }
        if at.x > columns(9, 10).minX - 3 { return true }
        return showsTools && (lang.frame.contains(at) || mic.frame.contains(at))
    }
}

/// A short light that runs to and fro under the words while an answer is on its way.
final class Runner: UIView {
    private let bar = CALayer()
    var runs = false {
        didSet {
            guard runs != oldValue else { return }
            isHidden = !runs
            setNeedsLayout()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isHidden = true
        bar.cornerRadius = 1.25
        layer.addSublayer(bar)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        bar.removeAllAnimations()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard runs, bounds.width > 0 else { return bar.removeAllAnimations() }
        let w = bounds.width * 0.28
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bar.backgroundColor = (Palette.theme.key == nil ? UIColor.systemBlue : Palette.skin?.text ?? Palette.ink).resolvedColor(with: traitCollection).cgColor
        bar.frame = CGRect(x: (bounds.width - w) / 2, y: 0, width: w, height: bounds.height)
        CATransaction.commit()
        guard bar.animation(forKey: "run") == nil else { return }
        let still = UIAccessibility.isReduceMotionEnabled
        let a = CABasicAnimation(keyPath: still ? "opacity" : "position.x")
        // From the right, the way the text runs.
        a.fromValue = still ? 1 : bounds.width - w / 2
        a.toValue = still ? 0.25 : w / 2
        a.duration = 0.75
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        bar.add(a, forKey: "run")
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
            (v > 0 ? Palette.text : Palette.faint).setFill()
            UIBezierPath(roundedRect: CGRect(x: CGFloat(i) * step + 1, y: bounds.midY - h / 2, width: 3, height: h), cornerRadius: 1.5).fill()
        }
    }
}
