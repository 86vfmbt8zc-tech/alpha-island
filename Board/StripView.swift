import UIKit

/// A control that still counts as pressed when the finger lets go a little beside it.
class NearControl: UIControl {
    override func point(inside p: CGPoint, with event: UIEvent?) -> Bool { bounds.insetBy(dx: -14, dy: -14).contains(p) }
}

/// One button of the strip. A tool is a symbol with its name under it, so that nobody has to guess; the others are a word on a ground.
/// It answers over the whole height of the strip and changes only what is new: the strip follows every letter, so nothing here may be dear.
final class StripKey: NearControl {
    enum Look { case soft, strong, flat }

    private let ground = UIView()
    /// The picture of the button, in a look that has pictures.
    private let art = CALayer()
    let label = UILabel()
    let icon = UIImageView()
    /// A tool: the name under the symbol, and a ground only where it says something.
    let named: Bool
    /// A small arrow beside the symbol: held, this button has more to choose from.
    private lazy var arrow: UIImageView = {
        let v = UIImageView(image: UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 7.5, weight: .bold)))
        v.contentMode = .center
        addSubview(v)
        return v
    }()
    var hasMore = false { didSet { arrow.isHidden = !hasMore; setNeedsLayout() } }
    private(set) var look = Look.soft

    init(_ id: String, named: Bool = false) {
        self.named = named
        super.init(frame: .zero)
        accessibilityIdentifier = id
        isAccessibilityElement = true
        accessibilityTraits = .button
        ground.isUserInteractionEnabled = false
        ground.layer.cornerRadius = named ? 12 : 10
        ground.layer.cornerCurve = .continuous
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = named ? 0.8 : 0.62
        label.lineBreakMode = .byTruncatingTail
        icon.contentMode = .center
        for v in [ground, label, icon] { addSubview(v) }
        layer.insertSublayer(art, at: 0)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func set(_ title: String?, icon name: String? = nil, size: CGFloat = 16, look: Look = .soft, spoken: String? = nil) {
        if label.text != title { label.text = title; setNeedsLayout() }
        let symbol = name.map { "\($0) \(size)" }
        if symbol != iconKey {
            iconKey = symbol
            icon.image = name == Mark.name ? Mark.settings : name.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: .medium)) }
            setNeedsLayout()
        }
        self.look = look
        accessibilityLabel = spoken ?? title
        dress()
    }
    private var iconKey: String?
    private var points: CGFloat { !named ? 15.5 : Palette.skin?.hasRim == true ? 10 : 11.5 }
    private var fontKey: String?

    /// Takes its colours from the theme and from whether a finger is on it.
    func dress() {
        let hand = "\(points) \(Palette.skin?.id ?? "")"
        if hand != fontKey {
            fontKey = hand
            label.font = Palette.font(points)
            setNeedsLayout()
        }
        let skin = Palette.skin
        let themed = Palette.theme.key != nil
        let paper: UIColor, ink: UIColor, bare = named && look == .soft && skin == nil
        switch look {
        // A tool that has nothing to say lies on the ground of the keyboard itself.
        // Beside a translation a word changes with every letter: with a ground of its own that would be a box that blinks.
        case .flat: (paper, ink) = (.clear, isHighlighted ? Palette.dim : Palette.text)
        case .soft where bare: (paper, ink) = (isHighlighted ? Palette.keyEmpty : .clear, Palette.text)
        case .soft where skin != nil: (paper, ink) = (.clear, skin!.ink(.tool, isHighlighted))
        case .strong where skin != nil: (paper, ink) = (.clear, skin!.ink(.act, isHighlighted))
        case .soft: (paper, ink) = (isHighlighted ? Palette.keyDown : Palette.keyEmpty, Palette.ink)
        case .strong: (paper, ink) = (themed ? Palette.ink : .systemBlue, themed ? Palette.solid : .white)
        }
        ground.backgroundColor = paper
        ground.alpha = isHighlighted && look == .strong ? 0.75 : 1
        lay()
        let sunk = look == .flat ? .identity : skin.map { CGAffineTransform(translationX: 0, y: $0.drop(look == .strong ? .act : .tool, isHighlighted) * ground.frame.height / 34) } ?? .identity
        for v in written where v.transform != sunk { v.transform = sunk }
        label.textColor = bare ? Palette.dim : ink
        icon.tintColor = ink
        if hasMore { arrow.tintColor = bare ? Palette.dim : ink }
    }

    /// What stands on the button.
    private var written: [UIView] { hasMore ? [label, icon, arrow] : [label, icon] }

    private func lay() {
        guard look != .flat, let skin = Palette.skin else { return art.contents = nil }
        skin.lay(look == .strong ? .act : .tool, isHighlighted, art, over: ground.frame)
    }

    override var isHighlighted: Bool { didSet { if isHighlighted != oldValue { dress() } } }

    override func layoutSubviews() {
        super.layoutSubviews()
        let all = CGRect(x: 0, y: Metrics.band.lowerBound, width: bounds.width, height: Metrics.band.upperBound - Metrics.band.lowerBound)
        // Places are set without the sinking of a pressed key.
        for v in written { v.transform = .identity }
        defer { dress() }
        if !named { icon.contentMode = .center }
        if named {
            ground.frame = all
            // The keys of a typewriter stand on a rim, and only the face above it can be written on.
            let low = Palette.skin?.hasRim == true, size = icon.image?.size ?? .zero, k = low ? min(1, 17 / max(1, size.height)) : 1
            icon.contentMode = low ? .scaleAspectFit : .center
            icon.frame = low ? CGRect(x: all.midX - size.width * k / 2, y: all.minY + 6.5, width: size.width * k, height: size.height * k) : CGRect(x: 0, y: all.minY + 3, width: all.width, height: 24)
            label.frame = low ? CGRect(x: 6, y: all.minY + 23, width: all.width - 12, height: 12) : CGRect(x: 2, y: all.maxY - 18, width: all.width - 4, height: 15)
            // Beside the symbol, on the side where the reading goes on.
            if hasMore { arrow.frame = CGRect(x: all.midX - size.width * k / 2 - 13, y: icon.frame.midY - 11, width: 10, height: 24) }
            return
        }
        let band = all.insetBy(dx: 0, dy: 4)
        ground.frame = band
        let has = label.text?.isEmpty == false, picture = icon.image?.size ?? .zero
        guard has else {
            label.frame = .zero
            icon.frame = band
            return
        }
        let gap: CGFloat = picture == .zero ? 0 : 6
        let own = min(band.width - 10 - picture.width - gap, ceil(label.intrinsicContentSize.width))
        let first = band.midX - (own + gap + picture.width) / 2
        // Arabic letters hang lower than they stand high: a point down brings them level with the symbols.
        label.frame = CGRect(x: first, y: band.minY + 1, width: own, height: band.height)
        icon.frame = CGRect(x: first + own + gap, y: band.minY, width: picture.width, height: band.height)
    }
}

/// The one thing this keyboard adds to Apple's: a bar above the keys, in the place of the suggestions.
///
/// It has six places of the same width, about eleven millimetres each, where a thumb needs nine (Parhi, Karlson and Bederson, 2006).
/// What stands at the ends stays there whatever happens in between, so that the hand can learn it:
/// on the right the translation, on the left the settings, and beside them the switch between the alphabets, which is needed in the
/// middle of a sentence. Between them, the keys on the left do something and the words on the right say something.
/// While someone types, nothing here comes and goes: only the words change.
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
        /// Writes a sum or a shortcut out, or what a slip or a swipe was probably meant to be.
        case word(String)
        /// Takes back a word that was put right without being asked.
        case back(String)
    }
    /// One of the two places while someone types.
    struct Word: Equatable {
        enum Sign: Int { case none, fix, back }
        var text: String
        var sign = Sign.none
    }

    enum Show: Equatable {
        /// The tools.
        case idle
        case note(String)
        /// Something a tap here will do.
        case ask(String)
        case busy(String)
        case fix(wrong: String, right: String)
        /// Something has been written. It can be taken back and, in another language, listened to.
        case undo(String, caption: String?, speaks: Bool)
        /// The microphone is open; with the language when that is what comes out.
        case listening(String?)
        /// What a swipe may have meant instead of the word it has typed.
        case words([String])
        /// Something just copied: put it here, or say what it means. A picture can only be pasted by Apple's keyboard, where there is one.
        case paste(String, caption: String, image: UIImage?, explain: Bool, text: Bool, apple: Bool)
        /// Words that may finish the one being typed, or stand in its place; or what goes into a field like this one.
        case complete([Word])
        case live(Live)
        /// The languages used lately, while a finger is held on the language.
        case tongues([String], Int?)
    }

    /// Translation on or off.
    var onLive: (() -> Void)?
    /// Which language.
    var onLang: (() -> Void)?
    var onMic: (() -> Void)?
    /// What is being said is thrown away.
    var onCancel: (() -> Void)?
    /// Speech that comes out in the other language at once.
    var onVoice: (() -> Void)?
    /// The corner: the pages with everything that can be set, and the way back from any page.
    var onMenu: (() -> Void)?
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

    private let live = StripKey("live", named: true)
    private let lang = StripKey("lang", named: true)
    private let voice = StripKey("voice", named: true)
    private let mic = StripKey("mic", named: true)
    private let scriptKey = StripKey("script", named: true)
    private let cancel = StripKey("cancel", named: true)
    /// One door in the corner, in and out: it opens the pages, and closes whatever covers the keys. While the microphone is open, it ends the recording.
    private let more = StripKey("more", named: true)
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
    private let quill = Quill()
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
    /// What covers the keys. Over the pages the strip shows the tools, so that everything there is can be reached from one place.
    enum Cover { case none, emoji, page }
    var cover = Cover.none {
        didSet {
            guard cover != oldValue else { return }
            if cover != .none { open = false }
            fade()
            refresh()
        }
    }
    private var showsTools: Bool {
        let kind = Self.kind(show)
        return kind == 0 || !isListening && (open || cover == .page && Self.waits.contains(kind))
    }
    /// The switch between the alphabets keeps its place among the tools and beside the words alike.
    private var switches: Bool { showsTools || Self.typing.contains(Self.kind(show)) }

    override init(frame: CGRect) {
        super.init(frame: frame)
        // As on the keys: without a trace of colour the empty parts would not feel a touch.
        backgroundColor = UIColor(white: 0.5, alpha: 0.012)

        func on(_ k: UIControl, _ act: @escaping () -> Void) {
            k.addAction(UIAction { _ in Feel.shared.hit(.turn) }, for: .touchDown)
            k.addAction(UIAction { _ in act() }, for: .touchUpInside)
        }
        on(live) { [weak self] in self?.onLive?() }
        on(lang) { [weak self] in self?.onLang?() }
        on(voice) { [weak self] in self?.onVoice?() }
        on(mic) { [weak self] in self?.onMic?() }
        on(scriptKey) { [weak self] in self?.onScript?() }
        on(middle) { [weak self] in self?.onMiddle?() }
        on(cancel) { [weak self] in self?.onCancel?() }
        on(first) { [weak self] in self?.onFirst?() }
        on(second) { [weak self] in self?.onSecond?() }
        on(more) { [weak self] in
            guard let self else { return }
            if self.isListening { self.onMic?() } else if case .tongues = self.show { self.onTongue?(nil) } else if self.open { self.turn() } else { self.onMenu?() }
        }
        middle.accessibilityIdentifier = "status"
        middle.isAccessibilityElement = true

        voice.set("ترجم صوتي", icon: "waveform", size: 18, spoken: "تكلّم بالعربية ويُكتب باللغة الأخرى")
        cancel.set("إلغاء", icon: "xmark", size: 16, spoken: "ألغِ التسجيل")
        live.icon.image = Mark.translation
        (lang.hasMore, mic.hasMore) = (true, true)
        setHand(.spoken)

        for i in 0..<4 {
            let k = StripKey("tongue\(i)")
            on(k) { [weak self] in self?.onTongue?(i) }
            tongueKeys.append(k)
        }
        for _ in 0..<2 {
            let i = wordButtons.count, b = UIButton(type: .system)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.minimumScaleFactor = 0.6
            b.accessibilityIdentifier = "word\(i)"
            on(b) { [weak self] in self?.onWord?(i) }
            wordButtons.append(b)
            dividers.append(UIView())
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
        for v in [label, wave, picture, caption, runner, quill] { v.isUserInteractionEnabled = false }
        plate.isUserInteractionEnabled = false
        plate.layer.cornerRadius = Metrics.corner
        plate.layer.cornerCurve = .continuous
        for v in [plate, middle, label, caption, picture, wave, runner, quill] + wordButtons + dividers + tongueKeys + [first, second, mic, scriptKey, voice, lang, live, more, cancel] { addSubview(v) }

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

    // MARK: Gestures

    /// A swipe along the strip brings the tools, and another one what stood there.
    @objc private func swiped() {
        if show != .idle, !isListening, cover == .none { turn() }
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
        for k in [live, lang, voice, mic, scriptKey, more, cancel, first, second] + tongueKeys { k.dress() }
        refresh()
    }

    /// The words that lie on the strip itself.
    private func dressWords() {
        for b in wordButtons { b.titleLabel?.font = Palette.font(18, .regular) }
        for d in dividers { d.backgroundColor = Palette.line }
        caption.textColor = Palette.dim
        plate.backgroundColor = Palette.skin.flatMap { $0.style == .light ? $0.sheet.withAlphaComponent(0.78) : nil }
    }

    func setLang(_ name: String, on: Bool) {
        translates = on
        lang.set(name, icon: "globe", size: 18, spoken: "لغة الترجمة: \(name)")
        refresh()
    }

    func setScript(_ s: Script) {
        scriptKey.set("اللغة", spoken: s == .arabic ? "الكتابة بالإنجليزية" : "الكتابة بالعربية")
        scriptKey.icon.image = Mark.letters(s)
    }

    /// The microphone names the way it writes, when it is not simply word for word.
    func setHand(_ h: Hand) {
        mic.set(h == .spoken ? "اكتب صوتي" : h.name, icon: "mic", size: 18, spoken: "تكلّم ويُكتب ما تقوله، \(h.name). اضغط مطوّلًا للاختيار")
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
        if tools != showsTools || kind == 4 && wave.isHidden == false { fade() }
        refresh()
    }

    /// Two translations one after the other are the same kind of thing: what a finger is on its way to is still there.
    private static func kind(_ s: Show) -> Int {
        switch s {
        case .idle: 0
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

    private static let waits: Set<Int> = [8, 9, 10, 11, 12]
    /// What stands there from letter to letter.
    private static let typing: Set<Int> = [8, 10, 11, 12]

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
        live.set("ترجمة", look: translates ? .strong : .soft, spoken: translates ? "الترجمة تعمل" : "الترجمة متوقفة")
        for k in [mic, lang, voice] { k.isHidden = !tools }
        scriptKey.isHidden = !switches
        for v in wordButtons + dividers + tongueKeys + [first, second, picture, caption, label] { v.isHidden = true }
        (live.isHidden, cancel.isHidden, wave.isHidden) = (isListening, !isListening, !isListening)
        middle.isHidden = tools
        plate.isHidden = tools || plate.backgroundColor == nil
        if case .tongues = show { plate.isHidden = true }
        runner.runs = false
        var shut = open || cover != .none
        if case .tongues = show { shut = true }
        let (name, sign): (String, String) = isListening ? ("تم", "checkmark") : shut ? ("رجوع", "xmark") : ("الإعدادات", Mark.name)
        more.set(name, icon: sign, size: isListening ? 18 : 16, look: isListening || cover == .page ? .strong : .soft,
                 spoken: isListening ? "أوقف التسجيل واكتب ما قلته" : shut ? "رجوع إلى الكتابة" : name)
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
            for k in [first, second, scriptKey] where !k.isHidden { now += " [\(k.label.text ?? "")]" }
            now += wordButtons.filter { !$0.isHidden }.map { " | \($0.title(for: .normal) ?? "")" }.joined()
        }
        if now.isEmpty { now = "blank" }
        guard now != noted else { return }
        noted = now
        NSLog("lawha strip %.3f %@", CACurrentMediaTime(), now)
    }
    private var noted = ""
    #endif

    private func content() {
        label.isHidden = false
        label.numberOfLines = 1
        label.textColor = Palette.text
        label.alpha = 1
        label.font = .systemFont(ofSize: 15)
        middle.isEnabled = false
        middle.accessibilityLabel = nil
        switch show {
        case .idle:
            label.isHidden = true
        case .note(let t):
            label.text = t
        case .ask(let t):
            label.text = t
            label.font = .systemFont(ofSize: 16, weight: .medium)
            middle.isEnabled = true
        case .busy(let t):
            // Read out as before; what is seen of it is written by the light.
            label.text = t
            label.isHidden = true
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
            label.text = into
            label.numberOfLines = 2
            label.font = .systemFont(ofSize: 11.5, weight: .medium)
            label.isHidden = into == nil
            label.textColor = Palette.dim
            middle.isEnabled = true
        case .live(let l):
            // The end is what is being written; the beginning is known.
            let room = l.side == .none ? 66 : 46
            label.text = l.text.count > room ? "…" + l.text.suffix(room - 2).drop { !$0.isWhitespace } : l.text
            label.numberOfLines = 2
            label.alpha = l.faint ? 0.7 : 1
            runner.runs = l.busy
            middle.isEnabled = l.taps
            switch l.side {
            case .none: break
            case .fix(let t): lend(first, t, icon: "checkmark", look: .strong, spoken: "صحّح إلى \(t)")
            case .word(let t): lend(first, t, look: .flat)
            case .back(let t): lend(first, t, icon: "arrow.uturn.backward", look: .flat, spoken: "أعد \(t)")
            }
            dividers[0].isHidden = false
        case .words(let list): fill(list.map { Word(text: $0) })
        case .complete(let list): fill(list)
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
        if case .busy(let t) = show { quill.say(t) } else { quill.say(nil) }
    }

    private func fill(_ list: [Word]) {
        label.isHidden = true
        for (i, b) in wordButtons.enumerated() where i < list.count {
            let w = list[i], sign = Self.symbol(w.sign)
            // A thin space keeps the sign off the word.
            let title = sign == nil ? w.text : "\u{2009}" + w.text, kind = w.sign.rawValue
            if b.title(for: .normal) != title || b.tag != kind {
                UIView.performWithoutAnimation {
                    b.setTitle(title, for: .normal)
                    b.setImage(sign.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)) }, for: .normal)
                    b.tag = kind
                    b.layoutIfNeeded()
                }
            }
            b.tintColor = w.sign == .fix && Palette.skin == nil ? .systemBlue : Palette.text
            b.isHidden = false
        }
        // The places are marked even where one of them is empty: they do not move.
        for d in dividers { d.isHidden = Self.fillsAll(list) }
    }

    private static func symbol(_ s: Word.Sign) -> String? {
        switch s {
        case .none: nil
        case .fix: "checkmark"
        case .back: "arrow.uturn.backward"
        }
    }

    /// One long thing, such as an address, takes the whole room; words keep to their two places.
    private static func fillsAll(_ list: [Word]) -> Bool { list.count == 1 && list[0].text.count > 14 }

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

    /// The places are counted from the right, where Arabic begins: 0 is the translation, 5 the settings.
    private func cells(_ a: Int, _ b: Int? = nil) -> CGRect {
        let one = (bounds.width - 12) / 6, right = bounds.width - 6 - CGFloat(a) * one, left = bounds.width - 6 - CGFloat((b ?? a) + 1) * one
        return CGRect(x: left + 2, y: 0, width: right - left - 4, height: bounds.height)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let top = Metrics.band.lowerBound, h = Metrics.band.upperBound - top
        func band(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: top, width: r.width, height: h) }
        // The outermost keys answer up to the edge of the screen.
        (live.frame, cancel.frame, more.frame) = (cells(0), cells(0), cells(5))
        if showsTools {
            (lang.frame, voice.frame, mic.frame, scriptKey.frame) = (cells(1), cells(2), cells(3), cells(4))
            return
        }
        (first.frame, second.frame) = (cells(4), cells(3))
        for (i, k) in tongueKeys.enumerated() { k.frame = cells(1 + i) }

        // The switch of the alphabets stays where it is, and a key beside a translation stands next to it.
        var last = second.isHidden ? first.isHidden ? 4 : 3 : 2
        if switches {
            (scriptKey.frame, first.frame) = (cells(4), cells(3))
            last = first.isHidden ? 3 : 2
        }
        let room = cells(1, last)
        middle.frame = room
        plate.frame = band(room)
        // In a look with a pattern the word beside a translation needs the plain ground as well.
        if case .live = show { plate.frame = band(cells(1, 3)) }
        label.frame = band(room).insetBy(dx: 4, dy: 0)
        runner.frame = CGRect(x: room.minX, y: top + h - 2, width: room.width, height: 2.5)
        quill.frame = band(room)
        if case .listening(let into) = show {
            // The language stands where the lines come together, at their beginning.
            let words: CGFloat = into == nil ? 0 : 54
            label.frame = CGRect(x: room.maxX - words, y: top, width: words, height: h)
            wave.frame = band(room)
            wave.frame.size.width -= words
        }
        if case .live = show { dividers[0].frame = CGRect(x: room.minX - 2, y: top + 13, width: 1 / 3, height: h - 26) }
        let list: [Word]? = switch show {
        case .words(let l): l.map { Word(text: $0) }
        case .complete(let l): l
        default: nil
        }
        if let list {
            // The likeliest on the right, where Arabic starts reading.
            let part = room.width / (Self.fillsAll(list) ? 1 : 2)
            for (i, b) in wordButtons.enumerated() where i < list.count {
                b.frame = CGRect(x: room.maxX - CGFloat(i + 1) * part, y: 0, width: part, height: bounds.height)
            }
            for (i, d) in dividers.enumerated() {
                d.frame = CGRect(x: room.maxX - CGFloat(i + 1) * part, y: top + 13, width: 1 / 3, height: h - 26)
            }
        }
        if !caption.isHidden {
            var words = label.frame
            if !picture.isHidden {
                picture.frame = CGRect(x: words.maxX - 36, y: top + (h - 36) / 2, width: 36, height: 36)
                words.size.width -= 42
            }
            label.frame = CGRect(x: words.minX, y: top + 5, width: words.width, height: 20)
            caption.frame = CGRect(x: words.minX, y: top + 25, width: words.width, height: 15)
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
        if at.x > cells(0).minX - 3 { return true }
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
