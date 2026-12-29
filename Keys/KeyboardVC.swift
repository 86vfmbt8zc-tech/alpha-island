import AVFoundation
import UIKit

/// The keyboard itself: keys go to the text, pauses go to the corrector, Enter goes to the translator.
final class KeyboardVC: UIInputViewController {
    private let board = KeyboardView()
    private lazy var editor = Editor(self)
    private let recorder = Recorder()
    private var teaching = Store.read()
    private var tongue = Store.tongue()
    private var translates = Store.translates

    /// A translation, a transcription or an undo in progress; one at a time.
    private var job: Task<Void, Never>?
    /// Spoken and not written yet: no answer came, or the keyboard was left in between. Nobody wants to say it all again.
    private static var said: (pcm: Data, interprets: Bool, at: Date, why: String)?
    /// Waits for a pause in the typing, then asks.
    private var waiting: Task<Void, Never>?
    /// The question under way: mistakes, and the translation when it is wanted. It is let finish while the typing goes on.
    private var asking: Task<Void, Never>?
    private var resting: Task<Void, Never>?
    private var fixes: [Fix] = []
    private var fixedAt = Date.distantPast
    private var checked = ""
    /// Why there is no translation.
    private var failure: String?
    /// What was last put in the place of the text.
    private struct Change {
        let from: String, to: String
        /// Enter sends it as it is; otherwise Enter still translates it.
        var final = true
        var note = "", caption: String?
        /// The language it came out in, so that it can be listened to.
        var tongue: Tongue?
        /// Only what was added, where the field held something before.
        var spoken: String?
    }
    private var change: Change?
    /// The text in the other language, asked for while it was being typed.
    private var draft: (text: String, tongue: Tongue, out: String)?
    /// What a tap on the strip may write in place of the last `gone` letters.
    private struct Option {
        let title: String, gone: Int, add: String
        var sign = StripView.Word.Sign.none
        /// Only a guess at what comes next: anything found out goes before it.
        var guessed = false
        /// More than a word that might follow: it stands beside a translation as well.
        var firm = false
        /// Which of the owner's details it is, see `Mine`.
        var kind: String?
    }
    private var options: [Option] = []
    /// A letter has been typed and the words for it are being looked up. What the strip shows meanwhile stays, but does nothing.
    private var looking = false
    /// A chosen word has brought its own space.
    private var spaced = false
    private var swipedAt = Date.distantPast
    /// This recording comes out in the other language.
    private var interprets = false
    private var reading: Task<Void, Never>?
    private var lastSpace = Date.distantPast

    private var script = Store.script()
    /// The word a swipe has just typed, with what stands before it, and what else it may have been.
    private var swiped: (typed: String, words: [String])?
    /// Copied and not used yet.
    private var offer: Clips.Offer?
    private var offeredAt = Date.distantPast
    private var isUp = false
    private var cameUp = Date.distantPast
    private var watch: Timer?
    /// Asked once each time the keyboard comes up; at every key it would be slow.
    private var full = false
    /// The languages under a finger that is held on the language.
    private var quick: [Tongue] = []
    /// The strip shows the ways the microphone can write.
    private lazy var speaker: Speaker = {
        let v = Speaker()
        v.onFail = { [weak self] in self?.flash("تعذّر تشغيل الصوت") }
        return v
    }()
    /// For what may keep the main thread waiting: the keychain.
    private static let aside = DispatchQueue(label: "lawha.aside", qos: .userInitiated)

    /// Apple's key click needs an input view that asks for it.
    private final class ClickView: UIInputView, UIInputViewAudioFeedback {
        var enableInputClicksWhenVisible: Bool { true }
    }

    private var tall: NSLayoutConstraint?

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate { [weak self] _ in self?.tall?.constant = Metrics.total(UIScreen.main.bounds.width) }
    }

    /// This keyboard brings its own microphone; with this the system may leave its button out.
    override var hasDictationKey: Bool {
        get { true }
        set {}
    }

    override func loadView() {
        let v = ClickView(frame: .zero, inputViewStyle: .keyboard)
        v.allowsSelfSizing = true
        view = v
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        hearHost()
        full = hasFullAccess
        #if DEBUG
        NSLog("lawha memory at first %.1f MB", Health.used)
        #endif
        dress()
        board.keys.easternDigits = NumberFormatter().string(from: 3) != "3"
        board.keys.onKeys = { [weak self] in self?.loadWords($0) }
        board.keys.script = script
        board.keys.word = { [weak self] in self?.wordSoFar }
        board.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(board)
        let height = view.heightAnchor.constraint(equalToConstant: Metrics.total(UIScreen.main.bounds.width))
        height.priority = .init(999)
        tall = height
        NSLayoutConstraint.activate([
            board.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            board.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            board.topAnchor.constraint(equalTo: view.topAnchor),
            board.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            height,
        ])

        board.act = { [weak self] in self?.press($0) }
        board.strip.onLang = { [weak self] in self?.openTongues() }
        board.strip.onLive = { [weak self] in self?.toggleTranslation() }
        board.strip.onFirst = { [weak self] in self?.first() }
        board.strip.onSecond = { [weak self] in self?.second() }
        board.strip.onVoice = { [weak self] in self?.microphone(interpreting: true) }
        board.strip.onTongues = { [weak self] in self?.showTongues() }
        board.strip.onHands = { [weak self] in self?.showHands() }
        board.strip.onHandsSlide = { [weak self] p, done in
            guard let self, let v = self.board.page as? HandsView else { return }
            v.slide(to: v.convert(p, from: self.board.strip), done: done)
        }
        board.strip.onTongue = { [weak self] in self?.takeTongue($0) }
        board.strip.onMic = { [weak self] in self?.microphone() }
        board.strip.onMiddle = { [weak self] in self?.middle() }
        board.strip.onMenu = { [weak self] in self?.menu() }
        board.strip.onCancel = { [weak self] in self?.dropDictation() }
        board.strip.onScript = { [weak self] in self?.changeScript() }
        board.strip.onWord = { [weak self] in self?.pick($0) }
        board.strip.setLang(tongue.name, on: translates)
        board.strip.setScript(script)
        recorder.onStarted = { [weak self] in
            guard let self else { return }
            self.show(.listening(self.interprets ? "إلى \(self.tongue.into)" : Store.hand == .spoken ? nil : Store.hand.name))
        }
        Clicker.shared.isMuted = { [weak self] in self?.recorder.isOn ?? false }
        recorder.onLevel = { [weak self] in self?.board.strip.level($0) }
        recorder.onEnded = { [weak self] in self?.microphoneFailed($0) }
        recorder.onFull = { [weak self] in self?.finishDictation() }
        idle()
    }

    // MARK: Left behind

    private struct Weak { weak var vc: KeyboardVC? }
    /// The keyboards of this process: iOS keeps one for each app that was in front lately.
    private static var living: [Weak] = []
    private var hostIsBack = true
    private var hearing: [NSObjectProtocol] = []

    /// iOS takes a keyboard down when its app goes to the back, and puts it up again with the app. When the app is back before the next one
    /// has finished coming up, it does neither: the keyboard stays as it was left, empty or writing into nothing, and no tap brings it to life.
    private func hearHost() {
        Self.living.removeAll { $0.vc == nil }
        Self.living.append(Weak(vc: self))
        for name in [Notification.Name.NSExtensionHostDidEnterBackground, .NSExtensionHostWillEnterForeground, .NSExtensionHostDidBecomeActive] {
            hearing.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] n in
                let whose = n.object as AnyObject?
                MainActor.assumeIsolated {
                    // All of them hear about every app.
                    guard let self, whose === self.extensionContext else { return }
                    self.hostIsBack = name != .NSExtensionHostDidEnterBackground
                    self.handIn()
                }
            })
        }
    }

    /// A keyboard that is still up although a later one came up after it has been left behind. It hands itself in, and iOS builds it anew.
    private func handIn() {
        guard isUp, hostIsBack, Self.living.contains(where: { $0.vc.map { $0 !== self && $0.isUp && $0.cameUp > cameUp } ?? false }) else { return }
        NSLog("lawha life: left behind, handed in")
        extensionContext?.completeRequest(returningItems: nil)
    }

    /// iOS waits at the sides of the screen to see whether a finger is going back a page, and the keys there answer late.
    /// These two tell it that the sides belong to the keys.
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { [.left, .right] }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        openGate()
    }

    /// iOS holds touches back until its own gestures have made up their minds. It may add new ones at any time.
    private func openGate() {
        var v: UIView? = view
        while let x = v {
            for g in x.gestureRecognizers ?? [] where g.delaysTouchesBegan || g.delaysTouchesEnded {
                g.delaysTouchesBegan = false
                g.delaysTouchesEnded = false
            }
            v = x.superview
        }
    }

    /// The keys come first: nothing here may wait for the keychain, the pasteboard or the net.
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        #if DEBUG
        let start = CACurrentMediaTime()
        defer { NSLog("lawha appears in %.1f ms", (CACurrentMediaTime() - start) * 1000) }
        Stalls.watch()
        NSLog("lawha alphabet: this one has %@, chosen last %@", script.rawValue, Store.script().rawValue)
        #endif
        isUp = true
        cameUp = Date()
        full = hasFullAccess
        recall()
        if teaching.motion == Move.any {
            draw()
            board.move = drawn
        }
        // One that has just been built has its look already.
        if teaching.theme == Theme.any, dressed.isEmpty || !isFresh, Date().timeIntervalSince(Self.wentAway) > Self.glance { undress() }
        isFresh = false
        // The phone may have gone dark in the meantime.
        board.lightUp()
        Feel.shared.wake()
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        (change, failure, swiped, mended, offer) = (nil, nil, nil, nil, Clips.shared.offer)
        (fixes, options, quick, looking) = ([], [], [], false)
        followHost()
        board.keys.heal()
        idle()
        takePending()
        takeSettings()
        lookAtPasteboard()
        // The pasteboard tells a keyboard nothing about copies made in other apps, so its counter is read now and then.
        Pulse.up()
        watch?.invalidate()
        watch = .scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let tight = Pulse.tick()
                // Not between two quick keys.
                guard Date().timeIntervalSince(self.lastTyped) > 0.4 else { return }
                self.openGate()
                self.board.keys.heal()
                self.lookAtPasteboard()
                if tight { self.travelLight() }
            }
        }
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        board.keys.showsGlobe = needsInputModeSwitchKey
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        Self.wentAway = Date()
        for k in Self.living where k.vc !== self { k.vc?.handIn() }
        isUp = false
        watch?.invalidate()
        Pulse.down()
        if recorder.isOn {
            // What has been said so far is not lost with the glance at another app.
            let pcm = recorder.stop()
            if pcm.count > 10_000 { Self.said = (pcm, interprets, Date(), "لم يُكتب ما قلته") }
        }
        recorder.cool()
        // The next one may be up already.
        if !Self.living.contains(where: { $0.vc !== self && $0.vc?.isUp == true }) { Feel.shared.rest() }
        speaker.stop()
        waiting?.cancel()
        asking?.cancel()
        asking = nil
        reading?.cancel()
        job?.cancel()
        board.keys.letGo()
        board.cover(with: nil)
        Store.saveWords()
        Store.save(board.keys.aim)
        KeysView.learnt = false
    }

    #if DEBUG
    private let counted: Void = NSLog("lawha memory: a keyboard comes")
    #endif

    /// iOS lets go of a keyboard but keeps the view it stood in, and with it everything that hangs there. Each opening would
    /// then cost another keyboard's worth of memory, until iOS closes the lot and shows an empty one.
    deinit {
        #if DEBUG
        NSLog("lawha memory: a keyboard goes")
        #endif
        let b = board
        hearing.forEach(NotificationCenter.default.removeObserver)
        MainActor.assumeIsolated { b.removeFromSuperview() }
    }

    #if DEBUG
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        var v: UIView? = view, line = ""
        while let x = v { line += "\(type(of: x)) \(x.frame.integral) safe \(x.safeAreaInsets.top) | "; v = x.superview }
        NSLog("lawha place screen %@ in-window %@ %@", "\(UIScreen.main.bounds.size)", "\(view.convert(view.bounds, to: nil).integral)", line)
    }
    #endif

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        if board.page != nil { board.cover(with: nil) }
        travelLight()
    }

    /// Lets go of what can be fetched again. iOS closes a keyboard that holds too much, in the middle of a word.
    private func travelLight() {
        EmojiInk.forget()
        board.motion.forget()
        if !recorder.isOn { recorder.cool() }
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        editor.reported()
        steer?.reported()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        editor.reported()
        steer?.reported()
        // It reports every key. Looking after it once, when the reports pause, is enough.
        reported?.invalidate()
        reported = .scheduledTimer(withTimeInterval: 0.05, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.lookAfterHost() }
        }
    }
    private var reported: Timer?

    private func lookAfterHost() {
        guard isUp else { return }
        // Handed over without having gone in between.
        rightAlphabet()
        followHost()
        takePending()
        // The same keyboard may be handed from one field to the next: what was said belongs to the last one.
        let here = "\((textDocumentProxy.textContentType ?? nil)?.rawValue ?? "") \(textDocumentProxy.keyboardType?.rawValue ?? 0)"
        if here != field {
            field = here
            if job == nil, isUp {
                cameUp = Date()
                forget()
                // What goes into the new field comes before the tools that were open in the last one.
                board.strip.closeTools()
                idle()
            }
        }
        if hasGone {
            // The app reports late, and a line that is being replaced is empty for a moment; a long one for longer.
            DispatchQueue.main.asyncAfter(deadline: .now() + max(0.35, 2 + editor.rewrote.timeIntervalSinceNow)) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.hasGone else { return }
                    self.forget()
                    self.idle()
                }
            }
        }
        // The next field of a form often looks like the last one.
        if job == nil, change == nil, offers != (seen.isEmpty && own != nil) { idle() }
    }

    /// The message has been sent, and what was said about it goes too.
    private var hasGone: Bool {
        guard job == nil, isUp, change?.to != "", seen.isEmpty else { return false }
        if draft != nil || change != nil { return true }
        switch board.strip.show {
        case .live, .words, .fix: return true
        case .complete: return own == nil
        default: return false
        }
    }

    /// What kind of field this is.
    private var field = ""

    private func forget() {
        (draft, change, failure, swiped, mended) = (nil, nil, nil, nil, nil)
        (fixes, options, looking) = ([], [], false)
        guess += 1
        unasked = nil
    }

    private func followHost() {
        shine()
        dress()
        learn()
        capitals()
    }

    /// The settings line has been answered; once is enough.
    private var welcomed = false

    /// Takes the settings line out of the field the app has put it in.
    private func learn() {
        guard job == nil, !welcomed, editor.before.hasSuffix(Handshake.tail) else { return }
        job = Task {
            defer { job = nil }
            show(.busy("تصل الإعدادات"))
            // Usually the keychain has brought the settings already, and the line only has to go.
            if Vault.read()?.key.isEmpty ?? true {
                for _ in 0..<3 {
                    if let line = await editor.wholeLine(), let t = Handshake.read(line) {
                        take(t)
                        Self.aside.async { Vault.write(t) }
                        break
                    }
                    // An app that was too slow to follow has left the cursor on the way.
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    guard !Task.isCancelled else { return }
                    textDocumentProxy.adjustTextPosition(byCharacterOffset: 20_000)
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
            }
            guard !teaching.key.isEmpty else { return idle() }
            welcomed = true
            textDocumentProxy.insertText(Handshake.done)
            flash("وصلت الإعدادات، لوحتك جاهزة")
        }
    }

    /// Settings the app has left in the keychain.
    private func takeSettings() {
        guard full else { return }
        Self.aside.async {
            let found = Vault.read()
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, let t = found, t != self.teaching else { return }
                    #if !targetEnvironment(simulator)
                    guard !t.key.isEmpty else { return }
                    #endif
                    self.take(t)
                    if self.job == nil { self.idle() }
                }
            }
        }
    }

    private func take(_ t: Teaching) {
        teaching = t
        Store.save(t)
        dress()
    }

    /// Whether the phone, or the app that is being written in, is dark.
    private var isPhoneDark: Bool { textDocumentProxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark }

    /// Light or dark: as the phone is, or as the owner wants it always.
    private func shine() {
        let shade = Shade(rawValue: teaching.shade) ?? .phone, dark = shade.isDark(phone: isPhoneDark)
        Palette.night = dark
        board.keep(shade == .phone ? (textDocumentProxy.keyboardAppearance == .dark ? .dark : .unspecified) : dark ? .dark : .light, against: isPhoneDark)
    }

    override func traitCollectionDidChange(_ old: UITraitCollection?) {
        super.traitCollectionDidChange(old)
        guard isUp, old?.userInterfaceStyle != traitCollection.userInterfaceStyle else { return }
        dress()
    }

    /// The colours, and whether the keys can be felt.
    private func dress() {
        shine()
        Feel.shared.load(full ? teaching.touch : "", force: teaching.force, sound: teaching.sound)
        // iOS lets a keyboard be heard only with full access.
        Clicker.shared.load(full ? teaching.sound : "", loud: teaching.loud)
        if teaching.motion == Move.any, drawn.isEmpty { draw() }
        board.move = teaching.motion == Move.any ? drawn : teaching.motion
        if teaching.theme == Theme.any, dressed.isEmpty { undress(quietly: true) }
        let theme = Theme.named(teaching.theme == Theme.any ? dressed : teaching.theme).worn(dark: Palette.night)
        // iOS keeps several keyboards in one process, and the look belongs to all of them: each knows which one it has on itself.
        guard theme != Palette.theme || wears != theme.id else { return }
        Palette.theme = theme
        wears = theme.id
        board.recolour()
    }
    private var wears: String?

    /// Another look for this time. The keyboard goes and comes in one breath when the owner only touches the next field, and keeps it then.
    private func undress(quietly: Bool = false) {
        let last = Store.lastLooks
        if quietly, let now = last.first, Date().timeIntervalSince(Self.wentAway) < Self.glance {
            dressed = now
            return
        }
        dressed = Theme.another(than: last).id
        Store.lastLooks = Array(([dressed] + last).prefix(8))
        #if DEBUG
        NSLog("lawha looks: it wears %@ now", dressed)
        #endif
        if !quietly { dress() }
    }
    private var dressed = "", isFresh = true
    private static var wentAway = Date.distantPast
    private static let glance = 0.7

    /// A copied key, or a copied settings line. A bare key is taken by itself only when there is none yet.
    private func learnCopied(_ text: String, asked: Bool = false) {
        guard let t = Handshake.teaching(in: text, now: teaching) else {
            if asked { flash("المنسوخ ليس مفتاحًا") }
            return
        }
        guard asked || teaching.key.isEmpty || Handshake.read(text) != nil else { return idle() }
        take(t)
        Self.aside.async { Vault.write(t) }
        flash("وصل المفتاح، لوحتك جاهزة")
    }

    private func pasteKey() {
        show(.busy("يقرأ المفتاح"))
        Clips.shared.plain { [weak self] in self?.learnCopied($0, asked: true) }
    }

    // MARK: Strip

    private func show(_ s: StripView.Show) {
        resting?.cancel()
        resting = nil
        if board.strip.show != s { board.strip.set(s) }
    }

    private func flash(_ text: String) {
        show(.note(text))
        resting = Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if !Task.isCancelled { idle() }
        }
    }

    /// The strip shows what matters most right now.
    private func idle() {
        offers = false
        if recorder.isOn || !quick.isEmpty { return }
        if let c = change { return show(.undo(c.note, caption: c.caption, speaks: c.tongue != nil && full)) }
        if let s = Self.said, job == nil, canAsk, !isPrivate {
            if Date().timeIntervalSince(s.at) < 180 { return show(.ask(s.why + "، اضغط للإعادة")) }
            Self.said = nil
        }
        // What was copied after the last key is what this moment is about.
        let empty = seen.isEmpty, pasted = paste
        if empty, let mine = own, pasted == nil || Date().timeIntervalSince(offeredAt) > 60 {
            options = mine
            offers = true
            return show(.complete(mine.map { .init(text: $0.title) }))
        }
        if let pasted, empty || offeredAt > lastTyped { return show(pasted) }
        // While the translation is on, the strip is its place, from the first word until the message is sent.
        if let live { return show(.live(live)) }
        if let w = swiped, w.words.count > 1 { return show(.words(Array(w.words.dropFirst().prefix(2)))) }
        // Without it, two words stand there as long as someone types. They change; nothing comes or goes.
        let paused = Date().timeIntervalSince(lastTyped)
        if !empty, !isPrivate, paused < Self.patience {
            if !looking { show(slots.isEmpty ? .idle : .complete(slots.map { .init(text: $0.title, sign: $0.sign) })) }
            return rest(Self.patience - paused + 0.1)
        }
        if let f = fixes.first {
            return show(fixes.count == 1 ? .fix(wrong: f.wrong, right: f.right) : .ask("صحّح: " + fixes.map(\.right).joined(separator: "، ")))
        }
        // In the middle of a word its endings stay on offer.
        if options.contains(where: { !$0.guessed }) { return show(.complete(slots.map { .init(text: $0.title, sign: $0.sign) })) }
        if let m = mended { return show(.undo("صُحّح \u{2068}\(m.was)\u{2069}", caption: nil, speaks: false)) }
        if !full { return show(.note("فعّل «السماح بالوصول الكامل»")) }
        if teaching.key.isEmpty, !isPrivate { return show(.ask("انسخ المفتاح ثم اضغط هنا")) }
        if empty, isLogin, hasApple { return show(.ask("كلمات السر والرموز في لوحة آبل")) }
        show(.idle)
    }

    /// So long after the last key someone has stopped typing, and the tools come back.
    private static let patience = 3.5

    /// What the two places hold: first what puts something right, then the words.
    private var slots: [Option] {
        var list: [Option] = []
        if let f = fixes.first {
            list = [Option(title: fixes.count == 1 ? f.right : several, gone: 0, add: "", sign: .fix)]
        } else if let m = mended, options.allSatisfy(\.guessed) {
            list = [Option(title: m.was, gone: 0, add: "", sign: .back)]
        }
        return Array((list + options).prefix(2))
    }
    private var several: String { "\(NumberFormatter.localizedString(from: fixes.count as NSNumber, number: .none)) كلمات" }

    private func rest(_ seconds: Double) {
        resting?.cancel()
        resting = Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1e9))
            if !Task.isCancelled { idle() }
        }
    }

    /// The offer of what was copied.
    private var paste: StripView.Show? {
        let byHand = "اضغط مطوّلًا في الخانة ثم «لصق»"
        switch offer {
        case .clip(let c)?:
            guard let t = c.text else {
                return .paste("صورة", caption: hasApple ? "نسختها الآن" : byHand, image: Clips.shared.picture(c), explain: false, text: false, apple: hasApple)
            }
            if let code = Self.code(in: t) { return .paste(code, caption: "الرمز الذي نسخته", image: nil, explain: false, text: true, apple: false) }
            return .paste(Self.oneLine(t), caption: "نسخته الآن", image: nil, explain: canAsk && !isPrivate, text: true, apple: false)
        case .unread(picture: true)?:
            return .paste("صورة", caption: hasApple ? "نسختها الآن" : byHand, image: nil, explain: false, text: false, apple: hasApple)
        case .unread?:
            return .paste("نص", caption: "نسخته الآن", image: nil, explain: canAsk && !isPrivate, text: true, apple: false)
        case nil: return nil
        }
    }

    /// The number in a message that brings one: «Your code is 482913».
    private static func code(in text: String) -> String? {
        guard text.count < 400, text.range(of: #"code|codice|codigo|código|otp|pin|tan\b|verif|bestätig|رمز|كود"#, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
        var found: [String] = []
        var rest = text[...]
        while let r = rest.range(of: #"(?<![\d.,/:+-])\d{4,8}(?![\d.,/:-]?\d)"#, options: .regularExpression) {
            found.append(String(rest[r]))
            rest = rest[r.upperBound...]
        }
        return found.count == 1 ? found[0] : nil
    }

    /// A field of a sign-in. The passwords and codes the phone has saved appear over Apple's keyboard only.
    private var isLogin: Bool {
        guard let t = textDocumentProxy.textContentType ?? nil else { return false }
        return [.username, .password, .newPassword, .oneTimeCode].contains(t)
    }

    /// Whether another keyboard than this one and the emoji is switched on.
    private var hasApple: Bool {
        if let known = apple { return known }
        let found = UITextInputMode.activeInputModes.filter { $0.primaryLanguage != "emoji" && $0.primaryLanguage != "dictation" }
        #if DEBUG
        NSLog("lawha keyboards %@", found.map { $0.primaryLanguage ?? "?" }.joined(separator: " "))
        #endif
        apple = found.count > 1
        return found.count > 1
    }
    private var apple: Bool?

    /// His details stand on the strip.
    private var offers = false

    /// What the owner has given for a field like this one, two at most.
    private var own: [Option]? {
        var list: [Option] = []
        if let kind = Mine.kind(textDocumentProxy.textContentType ?? nil) ?? (textDocumentProxy.keyboardType == .emailAddress ? "mail" : nil) {
            list = details(kind).prefix(2).map { Option(title: $0, gone: 0, add: $0, kind: kind) }
        } else if let next = nextInForm {
            list = next.compactMap { k in details(k).first.map { Option(title: $0, gone: 0, add: $0, kind: k) } }
        }
        return list.isEmpty ? nil : list
    }

    /// One of his details in the letters on the keys, the likeliest first: what he wrote in the app, and what came with his copy.
    private func details(_ kind: String) -> [String] {
        let m = teaching.mine, names = teaching.name.split(separator: " ").map(String.init)
        var typed = ""
        switch kind {
        case "mail": typed = m.mail
        case "phone": typed = m.phone
        case "address", "street": typed = m.address
        case "name": typed = teaching.name
        case "first": typed = names.first ?? ""
        case "last": typed = names.dropFirst().joined(separator: " ")
        default: break
        }
        var known = Mine.get(kind, script)
        if kind == "address", known.isEmpty, let street = Mine.get("street", script).first {
            let place = ["zip", "city"].compactMap { Mine.get($0, script).first }.joined(separator: " ")
            known = [place.isEmpty ? street : street + (script == .arabic ? "، " : ", ") + place]
        }
        guard !typed.isEmpty else { return known }
        guard !Mine.plain.contains(kind) else { return [typed] + known.filter { $0 != typed } }
        // Words are for the alphabet they were written in, unless there is nothing else.
        let fits = typed.unicodeScalars.contains { (0x600...0x6FF).contains($0.value) } == (script == .arabic)
        return known.isEmpty ? [typed] : fits && !known.contains(typed) ? known + [typed] : known
    }

    /// The details he has filled in lately. Many forms on the web do not say what a field is for, but they all ask in much the same order.
    private var filled: (kinds: [String], at: Date)?
    private var fillsForm: Bool { filled.map { Date().timeIntervalSince($0.at) < 90 } ?? false }

    /// What a form with no word about its next field most likely wants there.
    private var nextInForm: [String]? {
        guard fillsForm, let f = filled, let last = f.kinds.last, (textDocumentProxy.textContentType ?? nil) == nil, !isPrivate, !isSearchOrAddress,
              textDocumentProxy.returnKeyType != .send, let i = Mine.kinds.firstIndex(of: last == "address" ? "city" : last) else { return nil }
        let done = f.kinds + (f.kinds.contains("name") ? ["first", "last"] : f.kinds.contains("last") || f.kinds.contains("first") ? ["name"] : [])
        let next = Mine.kinds[(i + 1)...].filter { !done.contains($0) && !details($0).isEmpty }.prefix(2)
        return next.isEmpty ? nil : Array(next)
    }

    /// One of his details whose beginning is all there is in the field, whatever the field.
    private var begun: Option? {
        let b = editor.before
        guard b.count > 2, editor.after.isEmpty, b.last?.isWhitespace == false, textDocumentProxy.isSecureTextEntry != true else { return nil }
        // A name or a town may as well be the beginning of a message, so those are for forms only.
        for k in fillsForm ? Mine.kinds : ["mail", "phone", "site", "company"] {
            if let d = details(k).first(where: { $0.count > b.count && $0.lowercased().hasPrefix(b.lowercased()) }) {
                return Option(title: d, gone: b.count, add: d, firm: true, kind: k)
            }
        }
        return nil
    }

    /// What is in the field, as far as the app shows it.
    private var seen: String { (editor.before + editor.after).trimmingCharacters(in: .whitespaces) }

    /// The translation of what is being typed. While a sentence grows, the last one stays up until the next has come.
    private var live: StripView.Live? {
        guard translates, canAsk, !isPrivate, lastTyped > cameUp else { return nil }
        let now = seen
        guard now.contains(where: \.isLetter), !now.contains(Handshake.tail) else { return nil }
        var l = StripView.Live(text: "يترجم إلى \(tongue.into)")
        if let failure {
            l.text = failure + "، اضغط للإعادة"
        } else if let d = draft, d.tongue == tongue, now.count >= 3 {
            // Written in that language already.
            if d.out == d.text, d.text == now || now.hasPrefix(d.text.prefix(12)) { return nil }
            // The last translation stands as it is until the next one is there: a light under it says that one is coming.
            l.text = d.out
            l.busy = d.text != now
        } else {
            l.faint = true
            l.busy = now.count >= 3
            l.taps = l.busy
        }
        if let f = fixes.first {
            l.side = .fix(fixes.count == 1 ? f.right : several)
        } else if let w = swiped, w.words.count > 1 {
            l.side = .word(w.words[1])
        } else if let o = options.first(where: \.firm) {
            l.side = .word(o.title)
        } else if let m = mended {
            l.side = .back(m.was)
        }
        return l
    }

    private var canAsk: Bool { full && !teaching.key.isEmpty }

    private func openTongues() {
        guard job == nil, !recorder.isOn else { return }
        quick = []
        if board.page is TonguesView { return board.cover(with: nil) }
        let v = TonguesView(script: script, now: tongue, recent: Store.tongues()) { [weak self] in self?.setTongue($0) }
        v.onLetters = { [weak self] in self?.board.cover(with: nil) }
        board.cover(with: v)
    }

    /// The languages used lately, always in the same order, so that the finger finds them without looking.
    private func showTongues() {
        guard job == nil, !recorder.isOn else { return }
        var list = Store.tongues()
        for t in [Tongue.german, .italian, .english, .french] where !list.contains(t) { list.append(t) }
        quick = list.prefix(4).sorted { Tongue.allCases.firstIndex(of: $0)! < Tongue.allCases.firstIndex(of: $1)! }
        show(.tongues(quick.map(\.name), quick.firstIndex(of: tongue)))
    }

    private func showHands() {
        guard job == nil, !recorder.isOn else { return }
        let v = HandsView(script: script, now: Store.hand) { [weak self] h in
            guard let self else { return }
            Store.hand = h
            self.board.strip.setHand(h)
            self.board.cover(with: nil)
            // Whoever chooses how it writes wants to speak.
            self.microphone()
        }
        v.onLetters = { [weak self] in self?.board.cover(with: nil) }
        board.cover(with: v)
    }

    private func takeTongue(_ i: Int?) {
        let list = quick
        quick = []
        if let i, list.indices.contains(i) { setTongue(list[i]) } else { idle() }
    }

    private func setTongue(_ t: Tongue) {
        tongue = t
        Store.setTongue(t)
        if board.page != nil { board.cover(with: nil) }
        // Whoever chooses a language wants it used.
        translate(on: true)
    }

    private func toggleTranslation() {
        guard job == nil, !recorder.isOn else { return }
        translate(on: !translates)
    }

    private func translate(on: Bool) {
        translates = on
        Store.translates = on
        board.strip.setLang(tongue.name, on: on)
        // What is already in the field may be translated again, into the new language.
        change = nil
        draft = nil
        failure = nil
        asking?.cancel()
        asking = nil
        again()
        idle()
    }

    /// What is in the field needs a new look.
    private func again() {
        checked = ""
        checkSoon()
    }

    private func middle() {
        switch board.strip.show {
        case .fix: takeFixes()
        case .undo(_, let caption, let speaks): if speaks, caption != nil { speak() } else { takeBack() }
        case .paste(_, _, _, _, let text, _): if text { usePasted() } else { keepPicture() }
        case .ask: if Self.said != nil { writeSaid() } else if !fixes.isEmpty { takeFixes() } else if teaching.key.isEmpty { pasteKey() } else { advanceToNextInputMode() }
        case .listening: finishDictation()
        case .live:
            guard settled else { return }
            if failure != nil {
                failure = nil
                checked = ""
                ask()
            } else {
                translate(orEnter: false)
            }
        default: break
        }
    }

    /// False just after the strip has changed: the finger was already on its way to something else.
    private var settled: Bool { Date().timeIntervalSince(board.strip.since) > 0.4 }

    /// The first key beside the tools.
    private func first() {
        switch board.strip.show {
        case .live(let l):
            guard settled else { return }
            switch l.side {
            case .fix: takeFixes()
            case .word(let t):
                if let i = swiped?.words.firstIndex(of: t) { choose(i) } else if !looking, let o = options.first(where: { $0.title == t }) { take(o) }
            case .back: unmend()
            case .none: break
            }
        case .fix: takeFixes()
        case .undo: takeBack()
        case .paste(_, _, _, let explain, _, let apple): if apple { advanceToNextInputMode() } else if explain { explainCopied() } else { usePasted() }
        default: break
        }
    }

    private func second() {
        switch board.strip.show {
        case .undo: speak()
        case .paste: usePasted()
        default: break
        }
    }

    private func takeBack() { if change != nil { undo() } else { unmend() } }

    /// Reads aloud what has just been written in the other language; a second tap ends it.
    private func speak() {
        guard let c = change, let t = c.tongue else { return }
        if speaker.isOn { speaker.stop() } else { speaker.say(c.spoken ?? c.to, t.voice) }
    }

    private func pick(_ i: Int) {
        guard case .complete(let list) = board.strip.show else { return choose(i + 1) }
        guard !looking, list.indices.contains(i) else { return }
        switch list[i].sign {
        case .fix: takeFixes()
        case .back: unmend()
        case .none: if let o = options.first(where: { $0.title == list[i].text }) { take(o) }
        }
    }

    private func take(_ o: Option) {
        if let k = o.kind {
            filled = ((fillsForm ? filled?.kinds ?? [] : []).filter { $0 != k } + [k], Date())
        }
        // The word as it stands: finished as with the space bar.
        if o.add == " " { rememberWord() }
        for _ in 0..<o.gone { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(o.add)
        if o.add.hasSuffix(" ") {
            spaced = true
            let word = o.add.trimmingCharacters(in: .whitespaces)
            if !word.isEmpty, !word.contains(" "), o.gone > 0 || o.guessed, !isPrivate { rememberPair(word) }
        }
        typed()
    }

    // MARK: Keys

    /// What the last key changed, so that it can be taken back when the finger turns out to do something else.
    private struct Tail {
        var gone = "", come: String
        var swiped: (typed: String, words: [String])?
        var spaced = false
        var change: Change?
    }
    private var tail: Tail?

    private func press(_ a: Act) {
        switch a {
        case .insert(let s):
            let letter = s.first?.isLetter == true
            let finished = letter ? nil : wordSoFar
            var last = Tail(come: s, swiped: swiped, spaced: spaced, change: change)
            defer { tail = last }
            // After a swiped word a letter or a digit starts the next one; a sign belongs to the last.
            if swiped != nil, let c = s.first, c.isLetter || c.isNumber {
                textDocumentProxy.insertText(" ")
                last.come = " " + s
            }
            if !letter { rememberWord() }
            // The space a chosen word brought gives way to a full stop or a comma.
            if spaced, let c = s.first, ".,!?:;،؟؛)".contains(c), textDocumentProxy.documentContextBeforeInput?.hasSuffix(" ") == true {
                textDocumentProxy.deleteBackward()
                textDocumentProxy.insertText(s + " ")
                (last.gone, last.come) = (" ", s + " ")
            } else {
                textDocumentProxy.insertText(s)
            }
            spaced = false
            typed()
            if ".,!?:;،؟؛".contains(s) { mend(finished, before: s) }
        case .takeBack:
            guard let t = tail else { return textDocumentProxy.deleteBackward() }
            tail = nil
            for _ in 0..<t.come.count { textDocumentProxy.deleteBackward() }
            if !t.gone.isEmpty { textDocumentProxy.insertText(t.gone) }
            (swiped, spaced, change) = (t.swiped, t.spaced, t.change)
        case .words(let list):
            swipedWord(list)
        case .space:
            let finished = wordSoFar
            var last = Tail(come: " ", swiped: swiped, spaced: spaced, change: change)
            defer { tail = last }
            rememberWord()
            if let s = expand() {
                textDocumentProxy.insertText(" ")
                (last.gone, last.come) = (s.short, s.long + " ")
                return typed()
            }
            // Every press gives a space, also after a word that has brought its own: a key that sometimes does nothing cannot be trusted.
            spaced = false
            // Two quick spaces end a sentence, as on Apple's.
            if Date().timeIntervalSince(lastSpace) < 0.6, let b = textDocumentProxy.documentContextBeforeInput,
               b.hasSuffix(" "), let c = b.dropLast().last, c.isLetter || c.isNumber {
                textDocumentProxy.deleteBackward()
                textDocumentProxy.insertText(". ")
                (last.gone, last.come) = (" ", ". ")
                lastSpace = .distantPast
            } else {
                textDocumentProxy.insertText(" ")
                lastSpace = Date()
            }
            typed()
            mend(finished, before: " ")
        case .delete:
            spaced = false
            // Whoever goes back into a word that was put right did not want it put right.
            if let m = mended { refused = m.was }
            // The first delete after a swipe takes the whole word back.
            let gone = swiped?.typed ?? textDocumentProxy.documentContextBeforeInput?.last.map(String.init) ?? ""
            for _ in 0..<(swiped?.typed.count ?? 1) { textDocumentProxy.deleteBackward() }
            typed()
            board.crumble(gone)
        case .deleteWord:
            let b = textDocumentProxy.documentContextBeforeInput ?? ""
            let rest = b.reversed().drop { $0.isWhitespace }.drop { !$0.isWhitespace }.count
            for _ in 0..<max(1, b.count - rest) { textDocumentProxy.deleteBackward() }
            typed()
            board.crumble(String(b.suffix(b.count - rest)).trimmingCharacters(in: .whitespacesAndNewlines))
        case .grab:
            guard job == nil else { break }
            let s = Steer(self, on: board.keys.sizes) { [weak self] from in
                guard let self, let s = self.steer else { return }
                self.board.keys.spread(s.sheet, at: s.k, from: from)
                if from != nil { Feel.shared.hit(.step) }
            }
            steer = s
            if !s.isEmpty { board.keys.spread(s.sheet, at: s.k, from: nil) }
        case .drag(let dx, let dy, let t):
            steer?.drag(dx, dy, t)
        case .jump(let k):
            steer?.jump(to: k)
        case .letGo:
            letGo()
        case .enter:
            enter()
        case .newLine:
            newLine()
        case .globe:
            advanceToNextInputMode()
        case .emoji:
            break
        }
    }

    /// The cursor under the finger on the space bar.
    private var steer: Steer?

    private func letGo() {
        guard let s = steer else { return }
        s.end()
        steer = nil
        guard s.moved else { return }
        // What was on offer belonged to another place in the text.
        (tail, swiped, spaced, options, looking) = (nil, nil, false, [], false)
        guess += 1
        lastSpace = .distantPast
        capitals()
        idle()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.isUp, self.job == nil, self.change == nil, Date().timeIntervalSince(self.lastTyped) > 0.3 else { return }
                self.suggest()
            }
        }
    }

    /// Something has been typed. At the key itself only what the next key needs; everything else waits until the fingers
    /// leave a gap, because whatever runs on the main thread now would hold up the next touch.
    private func typed() {
        tail = nil
        Self.said = nil
        change = nil
        failure = nil
        swiped = nil
        options = []
        looking = true
        quick = []
        guess += 1
        lastTyped = Date()
        mended?.fresh = false
        // The next letter may need a capital, and it may come at once.
        if script == .english, textDocumentProxy.documentContextBeforeInput?.last?.isLetter != true { capitals() }
        // Not later than a quarter of a second, or the strip would stand still under a quick typist.
        if caughtUp == nil { caughtUp = Date() }
        following?.invalidate()
        let wait = max(0.01, min(0.07, 0.25 - Date().timeIntervalSince(caughtUp!)))
        following = .scheduledTimer(withTimeInterval: wait, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.catchUp() }
        }
    }
    private var following: Timer?
    private var caughtUp: Date?
    private var lastTyped = Date.distantPast

    /// What follows from the keys typed since the last time.
    private func catchUp() {
        #if DEBUG
        let start = CACurrentMediaTime()
        defer { Speed.count("strip", CACurrentMediaTime() - start) }
        #endif
        (following, caughtUp) = (nil, nil)
        guard isUp else { return }
        // A mistake stays on offer while it is still there, but not for ever.
        if !fixes.isEmpty {
            let b = editor.before
            fixes = Date().timeIntervalSince(fixedAt) > 12 ? [] : fixes.filter { Editor.find($0.wrong, in: b) != nil }
        }
        if let m = mended, Editor.find(m.now, in: editor.before) == nil { mended = nil }
        board.strip.closeTools()
        checkSoon()
        if seen.isEmpty { draft = nil }
        suggest()
    }

    // MARK: Putting a slip right

    /// The last word corrected without being asked.
    private var mended: (was: String, now: String, sign: String, fresh: Bool)?
    /// A word whose correction was taken back by hand.
    private var refused: String?

    /// Looks at a word that has just been finished. A plain slip is put right at once; for a doubtful one the likely word is offered.
    private func mend(_ word: String?, before sign: String) {
        if mended?.fresh == false { mended = nil }
        if let word, word == refused {
            refused = nil
            Store.trust(word, script)
            return
        }
        guard teaching.corrects, let word, word.count > 2, let reader = board.keys.swipe, !isAddress,
              !teaching.words.contains(word), !Store.knows(script == .english ? word.lowercased() : word, script) else { return }
        let latin = script == .english, mine = script
        if latin, Tunisian.isIn(textDocumentProxy.documentContextBeforeInput ?? "") { return }
        let touches = board.keys.touches(of: word)
        Self.library.async {
            var found = touches.flatMap { reader.reread(word, $0, latin: latin) }
            // Letters too many, missing or swapped show in no single touch.
            if found?.sure != true, let other = reader.correct(word, latin: latin, felt: touches != nil), other.sure || found == nil { found = other }
            guard let found else { return }
            let right = latin && word.first?.isUppercase == true ? found.text.prefix(1).uppercased() + found.text.dropFirst() : found.text
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.script == mine, self.job == nil, right != word,
                          let before = self.textDocumentProxy.documentContextBeforeInput else { return }
                    // A quick typist is a letter or two into the next word already.
                    let after = String(before.reversed().prefix { $0.isLetter }.reversed())
                    guard after.count < 4, before.dropLast(after.count).hasSuffix(word + sign) else { return }
                    guard found.sure else {
                        guard after.isEmpty else { return }
                        self.guess += 1
                        self.looking = false
                        self.options = [Option(title: right, gone: word.count + sign.count, add: right + sign, firm: true)] + self.options.filter(\.guessed)
                        return self.idle()
                    }
                    for _ in 0..<(word + sign + after).count { self.textDocumentProxy.deleteBackward() }
                    self.textDocumentProxy.insertText(right + sign + after)
                    if after.isEmpty { self.tail = nil }
                    Store.count(latin ? word.lowercased() : word, mine, by: -1)
                    Store.count(latin ? right.lowercased() : right, mine)
                    self.mended = (word, right, sign, true)
                    self.refused = nil
                    self.checkSoon()
                    self.idle()
                }
            }
        }
    }

    /// The word as it was typed, and from now on it is left alone.
    private func unmend() {
        guard job == nil, let m = mended else { return }
        mended = nil
        Store.trust(m.was, script)
        job = Task {
            _ = await editor.swap(Fix(wrong: m.now, right: m.was))
            job = nil
            again()
            idle()
        }
    }

    // MARK: Finishing words, sums and shortcuts

    /// The letters of the word being typed, "" between words, nil where nothing may be guessed.
    private var wordSoFar: String? {
        guard !isPrivate else { return nil }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if script == .english, before.last.map({ $0.isLetter || $0.isNumber }) == true {
            // Tunisian in Latin letters, n7eb or 9olli: no list of words knows these.
            let whole = before.reversed().prefix { $0.isLetter || $0.isNumber }
            if whole.contains(where: \.isLetter), whole.contains(where: \.isNumber) { return nil }
        }
        return String(before.reversed().prefix { $0.isLetter }.reversed())
    }

    /// Fills `options` and shows them. Words are looked up beside the main thread, which belongs to the fingers.
    private func suggest() {
        guess += 1
        options = []
        func found(_ list: [Option]) {
            (options, looking) = (list, false)
            if job == nil { idle() }
        }
        let whole = swiped == nil ? begun : nil
        guard swiped == nil, let word = wordSoFar, let before = textDocumentProxy.documentContextBeforeInput else {
            if let whole { return found([whole]) }
            // A word such as n7eb is in no list: it can only be finished as it stands.
            let own = isPrivate ? "" : String((textDocumentProxy.documentContextBeforeInput ?? "").reversed().prefix { !$0.isWhitespace }.reversed())
            return found(own.isEmpty || swiped != nil ? [] : [Option(title: own, gone: 0, add: " ")])
        }
        if let whole { return found([whole, Option(title: word, gone: 0, add: " ")].filter { !$0.title.isEmpty }) }
        if let s = shortcut(at: before) { return found([Option(title: s.long, gone: s.short.count, add: s.long + " ", firm: true)]) }
        if before.last == "=", let r = Sum.result(atEndOf: before.dropLast()) { return found([Option(title: r, gone: 0, add: r, firm: true)]) }
        let mine = Store.favourites(script)
        if word.isEmpty {
            guard !isAddress, !before.isEmpty else { return found([]) }
            let glued = before.last?.isWhitespace == false
            let last = glued ? nil : String(before.reversed().drop { $0 == " " }.prefix { $0.isLetter || $0 == "'" }.reversed())
            let next = Next.after(last?.isEmpty == false ? last : nil, script, own: last.map { Store.next(after: script == .english ? $0.lowercased() : $0, script) } ?? [], mine: mine)
            return found(next.map { Option(title: $0, gone: 0, add: (glued ? " " : "") + $0 + " ", guessed: true) })
        }
        guard textDocumentProxy.documentContextAfterInput?.first?.isLetter != true else { return found([]) }
        let itself = Option(title: word, gone: 0, add: " ")
        guard word.count > 1, let reader = board.keys.swipe else {
            let some = Next.beginning(word, script, mine: mine).map { word.first?.isUppercase == true ? $0.prefix(1).uppercased() + $0.dropFirst() : $0 }
            return found(some.isEmpty ? [itself] : some.map { Option(title: $0, gone: word.count, add: $0 + " ") })
        }
        let now = guess
        Self.library.async {
            let loud = word == word.uppercased() && word != word.lowercased(), capital = word.first?.isUppercase == true
            let some = reader.complete(word).map { loud ? $0.uppercased() : capital ? $0.prefix(1).uppercased() + $0.dropFirst() : $0 }
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.guess == now, self.swiped == nil, self.change == nil else { return }
                    self.looking = false
                    self.options = some.map { Option(title: $0, gone: word.count, add: $0 + " ") } + (some.count < 2 ? [itself] : [])
                    if self.job == nil { self.idle() }
                }
            }
        }
    }
    private static let library = DispatchQueue(label: "lawha.words", qos: .userInitiated)
    private var guess = 0

    private func shortcut(at before: String) -> Teaching.Shortcut? {
        teaching.shortcuts.first { s in
            guard !s.short.isEmpty, !s.long.isEmpty, before.hasSuffix(s.short) else { return false }
            let c = before.dropLast(s.short.count).last
            return c.map { !$0.isLetter && !$0.isNumber } ?? true
        }
    }

    /// Writes a shortcut out in full, as iOS does after a space.
    private func expand() -> Teaching.Shortcut? {
        guard !isPrivate, !teaching.shortcuts.isEmpty, let s = shortcut(at: textDocumentProxy.documentContextBeforeInput ?? "") else { return nil }
        for _ in 0..<s.short.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(s.long)
        return s
    }

    // MARK: Alphabets

    private func changeScript() {
        // In an address it is only for this field; everywhere else it is what the owner writes in from now on.
        if latin == true { lent = script.other } else { Store.setScript(script.other) }
        use(script.other)
        capitals()
        // His details are offered in the letters on the keys.
        if seen.isEmpty, own != nil { idle() }
    }

    /// The alphabet of this field alone, and whether it is one for an address. Nil when nobody has looked yet.
    private var lent: Script?, latin: Bool?

    /// The one chosen last, and Latin letters by themselves where an address goes.
    private func rightAlphabet() {
        let now = isLatinOnly
        if now != latin { (latin, lent) = (now, now ? .english : nil) }
        let wanted = lent ?? Store.script()
        if wanted != script { use(wanted) }
    }

    /// Fields for e-mail and web addresses and for names on a site: nothing in them is written in Arabic.
    private var isLatinOnly: Bool {
        switch textDocumentProxy.keyboardType {
        case .URL, .emailAddress, .asciiCapable: return true
        default: break
        }
        guard let t = textDocumentProxy.textContentType ?? nil else { return false }
        return [.emailAddress, .username, .URL].contains(t)
    }

    private func use(_ s: Script) {
        script = s
        board.cover(with: nil)
        board.keys.script = s
        board.strip.setScript(s)
    }

    /// Everything stays as it was left. iOS makes keyboards ahead of time and holds on to old ones, so the one that comes up
    /// may never have heard of what was chosen in another.
    private func recall() {
        lent = nil
        latin = nil
        rightAlphabet()
        if !KeysView.learnt { board.keys.aim = Store.aim() }
        board.strip.setHand(Store.hand)
        let (t, on) = (Store.tongue(), Store.translates)
        if t != tongue || on != translates {
            (tongue, translates) = (t, on)
            board.strip.setLang(t.name, on: on)
        }
    }

    /// English sentences start with a capital, unless the field says otherwise.
    private func capitals() {
        guard script == .english, board.keys.shift != .locked else { return }
        let kind = textDocumentProxy.autocapitalizationType ?? .sentences
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let trimmed = before.reversed().drop { $0 == " " }
        let start = trimmed.isEmpty || trimmed.first == "\n" || (before.hasSuffix(" ") && ".?!؟".contains(trimmed.first!))
        let wanted = switch kind {
        case .none: false
        case .allCharacters: true
        case .words: before.isEmpty || before.last?.isWhitespace == true
        default: start
        }
        board.keys.shift = wanted && !isAddress ? .once : .off
    }

    private var isAddress: Bool { textDocumentProxy.keyboardType == .URL || textDocumentProxy.keyboardType == .emailAddress }

    // MARK: Swiping

    /// One for all the keyboards of this process, which come and go with every field.
    private static var reader: (script: Script, keys: Swipe.Keys, value: Swipe)?

    /// Reads the word list for the alphabet on screen; only one is kept in memory.
    private func loadWords(_ keys: Swipe.Keys) {
        if let r = Self.reader, r.script == script, r.keys == keys { return board.keys.swipe = r.value }
        board.keys.swipe = nil
        Self.reader = nil
        guard let url = Bundle(for: KeyboardVC.self).url(forResource: script == .arabic ? "ar" : "en", withExtension: "txt") else { return }
        var own = Store.words(script)
        for w in teaching.words { own[w] = 30 }
        let now = script
        DispatchQueue.global(qos: .userInitiated).async {
            guard let list = try? Data(contentsOf: url, options: .alwaysMapped) else { return }
            #if DEBUG
            NSLog("lawha memory without words %.1f MB", Health.used)
            #endif
            let reader = Swipe(keys: keys, list: list, own: own)
            #if DEBUG
            NSLog("lawha memory with words %.1f MB", Health.used)
            #endif
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    guard self?.script == now else { return }
                    Self.reader = (now, keys, reader)
                    self?.board.keys.swipe = reader
                }
            }
        }
    }

    private func swipedWord(_ list: [String]) {
        guard let first = list.first else { return }
        let last = textDocumentProxy.documentContextBeforeInput?.last
        let glued = last.map { !$0.isWhitespace && !"([{«“\"'".contains($0) } ?? false
        let text = (glued ? " " : "") + first
        textDocumentProxy.insertText(text)
        change = nil
        fixes = []
        (options, looking) = ([], false)
        guess += 1
        lastTyped = Date()
        spaced = false
        swiped = (text, list)
        swipedAt = Date()
        if job == nil { idle() }
        capitals()
        checkSoon()
    }

    /// Takes one of the other words instead.
    private func choose(_ i: Int) {
        guard let s = swiped, s.words.indices.contains(i) else { return }
        let lead = s.typed.hasPrefix(" ") ? " " : ""
        for _ in 0..<s.typed.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(lead + s.words[i])
        var words = s.words
        words.insert(words.remove(at: i), at: 0)
        swiped = (lead + words[0], words)
        swipedAt = Date()
        if !isPrivate { Store.count(words[0], script) }
        idle()
        checkSoon()
    }

    /// Counts the words this person writes, on the phone only, so that swipes find them.
    private func rememberWord() {
        guard !isPrivate, let b = textDocumentProxy.documentContextBeforeInput else { return }
        let word = String(b.reversed().prefix { $0.isLetter }.reversed())
        // The rest of a word with a digit in it, as in na7ki, is no word.
        if script == .english, b.dropLast(word.count).last?.isNumber == true { return }
        let wanted: ClosedRange<UInt32> = script == .arabic ? 0x600...0x6FF : 0x41...0x24F
        guard (2...18).contains(word.count), word.unicodeScalars.allSatisfy({ wanted.contains($0.value) }) else { return }
        rememberPair(word, before: String(b.dropLast(word.count)))
    }

    /// Counts a word, and that it came after the one before it.
    private func rememberPair(_ word: String, before: String? = nil) {
        func plain(_ w: String) -> String { script == .english ? w.lowercased() : w }
        Store.count(plain(word), script)
        guard let b = before ?? textDocumentProxy.documentContextBeforeInput.map({ String($0.dropLast(word.count + ($0.hasSuffix(" ") ? 1 : 0))) }), b.last == " " else { return }
        let last = String(b.reversed().drop { $0 == " " }.prefix { $0.isLetter }.reversed())
        if (2...18).contains(last.count) { Store.follow(plain(last), by: plain(word), script) }
    }

    // MARK: Pasting and the wallet

    private static func oneLine(_ s: String) -> String {
        String(s.prefix(120).split(whereSeparator: \.isNewline).joined(separator: " "))
    }

    private func lookAtPasteboard() {
        // Nobody copies while typing.
        guard full, Date().timeIntervalSince(lastTyped) > 1.5 else { return }
        Clips.shared.look { [weak self] in self?.looked() }
    }

    private func looked() {
        guard isUp else { return }
        let now = Clips.shared.offer
        if now != offer {
            offer = now
            if now != nil { offeredAt = Date() }
            ((board.page as? MenuView)?.content as? ClipsView)?.refresh()
            if job == nil, !recorder.isOn { idle() }
        }
        // Only where iOS does not ask: a question nobody expects gets refused, and comes back with every copy.
        if case .unread? = now, !isPrivate, Clips.shared.readsFreely { readCopied() }
    }

    private func readCopied(_ done: ((Clip?) -> Void)? = nil) {
        Clips.shared.read(secret: { [weak self] in self?.learnCopied($0) }) { [weak self] clip in
            guard let self else { return }
            ((self.board.page as? MenuView)?.content as? ClipsView)?.refresh()
            if let done { done(clip) } else { self.looked() }
        }
    }

    private func usePasted() {
        switch offer {
        case .clip(let c)?: useCopied(c)
        case .unread?:
            show(.busy("يلصق"))
            // An answer that never comes must not leave the strip waiting.
            DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.job == nil, case .busy = self.board.strip.show else { return }
                    self.idle()
                }
            }
            // What goes into a private field is not for keeping.
            if isPrivate {
                return Clips.shared.plain { [weak self] text in
                    guard let self else { return }
                    guard !text.isEmpty else { return self.notGiven() }
                    self.useCopied(Clip(text: text))
                }
            }
            readCopied { [weak self] clip in
                guard let self else { return }
                guard let clip else { return self.notGiven() }
                // iOS takes the keyboard away while it asks, and may bring back another one. The copy is then
                // typed by whichever is on screen next.
                if self.isUp { self.useCopied(clip) } else { Self.pending = (clip, Date()) }
            }
        case nil: idle()
        }
    }

    /// A tap on a copied picture: it goes into the wallet, from where it can be dragged into a field.
    private func keepPicture() {
        let hint = "اضغط مطوّلًا في الخانة ثم «لصق»"
        guard case .unread? = offer else { return flash(hint) }
        show(.busy("يقرأ الصورة"))
        readCopied { [weak self] clip in
            guard let self else { return }
            if clip == nil { self.notGiven() } else { self.offer = Clips.shared.offer; self.flash(hint) }
        }
    }

    private static var pending: (clip: Clip, at: Date)?

    private func takePending() {
        guard let p = Self.pending else { return }
        // The field needs a moment before it takes letters again.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.isUp, self.job == nil, Self.pending != nil else { return }
                Self.pending = nil
                if Date().timeIntervalSince(p.at) < 12 { self.useCopied(p.clip) }
            }
        }
    }

    /// iOS gave nothing: either the person said no just now, or the settings say no each time without asking.
    private func notGiven() {
        flash(Clips.shared.wasQuick ? "اللصق مرفوض في إعدادات «لوحة ألفا»، اجعله «سماح»" : "لم يصل ما نسخته، اضغط مرة أخرى")
    }

    private func useCopied(_ clip: Clip) {
        Clips.shared.settle()
        offer = nil
        if var text = clip.text {
            if let code = Self.code(in: text) { text = code }
            use(Clip(text: text))
        } else {
            flash("اضغط مطوّلًا في الخانة ثم «لصق»")
        }
    }

    /// A text is typed. A picture can only be pasted by the app itself, so it goes back on the pasteboard.
    private func use(_ clip: Clip) {
        if let text = clip.text {
            if offer == .clip(clip) { Clips.shared.settle(); offer = nil }
            textDocumentProxy.insertText(text)
            typed()
            if job == nil { idle() }
        } else {
            Clips.shared.copyBack(clip)
            offer = nil
            flash("اضغط مطوّلًا في الخانة ثم «لصق»")
        }
    }

    /// The corner of the strip: into the pages, where the last visit ended, and out of whatever covers the keys.
    private func menu() {
        // While the microphone is being opened it is the way back too.
        if recorder.isOn { return dropDictation() }
        guard board.page == nil else {
            reading?.cancel()
            return board.cover(with: nil)
        }
        #if DEBUG
        let start = CACurrentMediaTime()
        #endif
        let v = MenuView(Store.tab) { [weak self] t in self?.content(t) ?? UIView() }
        #if DEBUG
        let made = CACurrentMediaTime()
        defer { DispatchQueue.main.async { NSLog("lawha looks: the pages are there after %.0f ms, %.0f of them for making «%@»", (CACurrentMediaTime() - start) * 1000, (made - start) * 1000, Store.tab.rawValue) } }
        #endif
        board.cover(with: v)
    }

    /// What stands above the tabs.
    private func content(_ t: Tab) -> UIView {
        Store.tab = t
        switch t {
        case .wallet:
            let v = ClipsView(works: full)
            v.onUse = { [weak self] in self?.use($0) }
            if full, Clips.shared.hasUnread { DispatchQueue.main.async { [weak self] in self?.readCopied() } }
            return v
        case .style: return StyleView(script: script) { [weak self] in self?.restyle($0) }
        case .fonts: return fonts()
        case .looks, .moves, .sounds, .touch: return looks(t)
        }
    }

    private func looks(_ t: Tab) -> UIView {
        let isLook = t == .looks
        let v = LooksView(t, script: script, now: .init(theme: teaching.theme, sound: teaching.sound, loud: teaching.loud, motion: teaching.motion, shade: teaching.shade, touch: teaching.touch, force: teaching.force)) { [weak self] w in
            guard let self else { return }
            let other = w.sound != self.teaching.sound || w.loud != self.teaching.loud, forced = w.force != self.teaching.force, felt = forced || w.touch != self.teaching.touch
            var t = self.teaching
            // Another look at once, and with every tap on it.
            if isLook, w.theme == Theme.any, w.shade == t.shade { self.dressed = "" }
            (t.theme, t.sound, t.loud, t.motion, t.shade, t.touch, t.force) = (w.theme, w.sound, w.loud, w.motion, w.shade, w.touch, w.force)
            if t.motion == Move.any { self.draw() }
            self.take(t)
            // The app keeps its own copy: it looks here for what was chosen on the keyboard.
            if !t.key.isEmpty { Self.aside.async { Vault.write(t) } }
            if felt {
                Feel.shared.load(self.full ? w.touch : "", force: w.force, sound: w.sound)
                // A key has been felt already when it is chosen; the strength has not.
                if forced { DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { MainActor.assumeIsolated { Feel.shared.hit(.letter) } } }
            }
            guard other else { return }
            Clicker.shared.load(self.full ? w.sound : "", loud: w.loud) {
                Clicker.shared.play(.letter("ا"), down: true)
                Feel.shared.hit(.letter)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { MainActor.assumeIsolated { Clicker.shared.play(.letter("ا"), down: false); Feel.shared.hit(.up) } }
            }
        }
        v.onTry = { [weak self] id, down in
            guard let self, self.full else { return }
            if down { Feel.shared.load(id, force: self.teaching.force, sound: self.teaching.sound) }
            Feel.shared.hit(down ? .letter : .up)
        }
        v.onShow = { [weak self, weak v] r, letter in if let self, let v { self.board.show(at: v.convert(r, to: self.board), letter: letter) } }
        return v
    }

    /// Another move for this time.
    private func draw() {
        drawn = Move.another(than: Store.lastMove).rawValue
        Store.lastMove = drawn
        #if DEBUG
        NSLog("lawha looks: the move is %@ now", drawn)
        #endif
    }
    private var drawn = ""

    // MARK: What was copied, in Arabic

    private func explainCopied() {
        guard canAsk, job == nil else { return }
        switch offer {
        case .clip(let c)?:
            Clips.shared.settle()
            offer = nil
            if let t = c.text { openLetter(t) } else { idle() }
        case .unread?:
            show(.busy("يقرأ ما نسخته"))
            readCopied { [weak self] clip in
                guard let self else { return }
                guard let t = clip?.text else { return self.notGiven() }
                Clips.shared.settle()
                self.offer = nil
                self.openLetter(t)
            }
        case nil: idle()
        }
    }

    private func openLetter(_ text: String) {
        let v = LetterView(script: script)
        v.onLetters = { [weak self] in
            self?.reading?.cancel()
            self?.board.cover(with: nil)
        }
        board.cover(with: v)
        idle()
        reading?.cancel()
        reading = Task { [weak v, teaching] in
            do {
                let arabic = try await Brain.read(text, teaching)
                v?.show(arabic)
            } catch is CancellationError {
            } catch {
                v?.fail((error as? AIError)?.arabic ?? "تعذّرت القراءة")
            }
        }
    }

    /// Writes something that is already in its final language. Undo leaves `instead` in its place.
    private func write(_ text: String, instead: String?, _ done: String) {
        let before = editor.before, after = editor.after
        let lead = before.last.map { !$0.isWhitespace } ?? false ? " " : ""
        textDocumentProxy.insertText(lead + text)
        // Counted back only in a short line: of a long one the app shows a part.
        guard before.utf16.count <= 100 else { return typed() }
        change = Change(from: before + (instead.map { lead + $0 } ?? "") + after, to: before + lead + text + after,
                        note: instead ?? done, caption: instead == nil ? nil : "ما قلته", tongue: tongue, spoken: text)
        startOver()
        idle()
    }

    // MARK: Another manner

    private func restyle(_ m: StyleView.Manner) {
        board.cover(with: nil)
        guard canAsk, !isPrivate, job == nil else { return idle() }
        waiting?.cancel()
        job = Task {
            defer { job = nil }
            guard let line = await editor.wholeLine() else { return flash("لم أقرأ النص كاملًا، أعد الضغط") }
            guard line.contains(where: \.isLetter) else { return flash("اكتب رسالتك أولًا، ثم اختر الأسلوب") }
            show(.busy("يعيد الكتابة"))
            do {
                let out = try await Brain.restyle(line.trimmingCharacters(in: .whitespaces), m.wish, teaching)
                guard await editor.stillShows(line) else { return flash("تغيّر النص، أعد الضغط") }
                // A text already translated stays ready to send.
                let ready = change?.final == true && change?.to == line
                await editor.replaceLine(line, with: out)
                change = Change(from: line, to: out, final: ready, note: "الأسلوب: \(m.name)")
                startOver()
                idle()
            } catch is CancellationError {
                idle()
            } catch {
                flash((error as? AIError)?.arabic ?? "تعذّرت إعادة الكتابة")
            }
        }
    }

    /// The text has just been rewritten: nothing found in the old one holds any more.
    private func startOver() {
        guess += 1
        fixes = []
        swiped = nil
        (options, looking) = ([], false)
        unasked = nil
        draft = nil
        mended = nil
        failure = nil
        spaced = false
        checked = seen
    }

    // MARK: Writing in another hand

    /// The page is there at once with what the app shows of the line; the rest of a long one follows.
    private func fonts() -> UIView {
        let v = FontsView(text: (editor.before + editor.after).trimmingCharacters(in: .whitespaces))
        v.onPick = { [weak self, weak v] in self?.send($0, v?.text ?? "") }
        guard job == nil else { return v }
        Task { [weak self, weak v] in if let line = await self?.editor.wholeLine() { v?.text = line.trimmingCharacters(in: .whitespaces) } }
        return v
    }

    /// The picture takes the place of the line: the line goes, the picture waits on the pasteboard for «لصق».
    private func send(_ picture: Data, _ line: String) {
        guard !line.isEmpty else { return flash("اكتب جملتك أولًا، ثم اختر الخط") }
        guard job == nil else { return }
        Clips.shared.copyBack(Clips.shared.add(picture, type: "public.png"))
        offer = nil
        board.cover(with: nil)
        job = Task {
            guard let whole = await editor.wholeLine() else {
                job = nil
                return flash("اضغط مطوّلًا في الخانة ثم «لصق»")
            }
            await editor.replaceLine(whole, with: "")
            change = Change(from: whole, to: "", note: "اضغط مطوّلًا ثم «لصق»")
            startOver()
            job = nil
            idle()
        }
    }

    // MARK: Correcting

    /// Asks when the typing pauses: soon after a finished word, a little later in the middle of one.
    /// Never twice for the same text, because the free allowance is counted per question.
    private func checkSoon() {
        waiting?.cancel()
        guard canAsk, !isPrivate, !recorder.isOn else { return }
        let ended = textDocumentProxy.documentContextBeforeInput?.last.map { !$0.isLetter } ?? true
        let first = unasked ?? Date()
        unasked = first
        // Whoever types on without a pause sees it too: at the end of a word, soon the first time and then now and then.
        let late = ended && Date().timeIntervalSince(first) > 1.2 && Date().timeIntervalSince(askedAt) > 3.5
        waiting = Task {
            try? await Task.sleep(nanoseconds: late ? 20_000_000 : ended ? 350_000_000 : 600_000_000)
            if !Task.isCancelled { ask() }
        }
    }

    /// Since when there has been something new that has not been asked about.
    private var unasked: Date?
    private var askedAt = Date.distantPast

    /// One question at a time. The answer brings the mistakes and, when wanted, the translation.
    /// It is shown even when the text has grown meanwhile; then the next question follows at once.
    private func ask() {
        guard asking == nil, job == nil, change == nil, canAsk, !isPrivate else { return }
        let text = seen
        guard text.count >= 3, text.contains(where: \.isLetter), text != checked, !text.contains(Handshake.tail) else { return }
        checked = text
        (unasked, askedAt) = (nil, Date())
        let into = translates ? tongue : nil
        asking = Task {
            var why: String?
            do {
                let found = try await Brain.look(text, to: into, teaching)
                guard !Task.isCancelled else { return }
                if into == (translates ? tongue : nil), change == nil {
                    let before = editor.before
                    fixes = found.fixes.filter { Editor.find($0.wrong, in: before) != nil }
                    fixedAt = Date()
                    if let into {
                        if let out = found.translation { draft = (text, into, out) } else { why = AIError.empty.arabic }
                    }
                }
            } catch {
                guard !Task.isCancelled, !(error is CancellationError) else { return }
                why = (error as? AIError)?.arabic ?? "تعذّرت الترجمة"
            }
            asking = nil
            failure = nil
            if let why, seen == text {
                // Asked again by a tap, or when the typing goes on.
                checked = ""
                if into != nil { failure = why }
            } else if seen != text {
                checkSoon()
            }
            if job == nil { idle() }
        }
        idle()
    }

    /// All of them with one tap.
    private func takeFixes() {
        guard job == nil, !fixes.isEmpty else { return }
        let all = fixes, was = seen
        fixes = []
        job = Task {
            // From the end to the beginning, so that the cursor makes one way only.
            for f in all.reversed() { _ = await editor.swap(f) }
            job = nil
            // The translation was made from the meaning, so it holds for the corrected text too.
            if draft?.text == was {
                draft?.text = seen
                checked = seen
            } else {
                again()
            }
            idle()
        }
    }

    // MARK: Translating

    /// The first Enter turns the line into the chosen language; Enter on a translated line is an ordinary Enter.
    private func enter() {
        guard job == nil, !recorder.isOn else { return }
        rememberWord()
        if expand() != nil { change = nil }
        spaced = false
        guard canAsk, translates, !isPrivate, !isSearchOrAddress else {
            textDocumentProxy.insertText("\n")
            return typed()
        }
        translate(orEnter: true)
    }

    /// Enter held down: on to the next line, also where Enter sends. What stands in this one is translated first when that is wanted,
    /// because later only the line with the cursor in it is.
    private func newLine() {
        guard job == nil, !recorder.isOn else { return }
        rememberWord()
        if expand() != nil { change = nil }
        spaced = false
        // An app that sends at a line break does not know this one for one.
        let line = textDocumentProxy.returnKeyType == .send ? "\u{2028}" : "\n"
        guard canAsk, translates, !isPrivate, !isSearchOrAddress, !editor.before.isEmpty else {
            textDocumentProxy.insertText(line)
            return typed()
        }
        translate(orEnter: false, then: line)
    }

    /// `next` is written behind the translation.
    private func translate(orEnter: Bool, then next: String? = nil) {
        guard job == nil, canAsk else { return }
        waiting?.cancel()
        job = Task {
            defer { job = nil }
            guard let line = await editor.wholeLine() else { return flash("لم أقرأ النص كاملًا، أعد الضغط") }
            let text = line.trimmingCharacters(in: .whitespaces)
            func leave() {
                if let end = next ?? (orEnter ? "\n" : nil) { textDocumentProxy.insertText(end) }
                change = nil
                startOver()
                idle()
            }
            guard line.contains(where: \.isLetter), !(change?.final == true && line == change?.to) else { return leave() }
            do {
                let out: String
                if let d = draft, d.text == text, d.tongue == tongue {
                    out = d.out
                } else {
                    show(.busy("يترجم إلى \(tongue.into)"))
                    out = try await Brain.translate(text, to: tongue, teaching)
                }
                if out == text {
                    leave()
                    if !orEnter, next == nil { draft = (text, tongue, out) }
                    return idle()
                }
                guard await editor.stillShows(line) else { return flash("تغيّر النص أثناء الترجمة، أعد الضغط") }
                await editor.replaceLine(line, with: out)
                Feel.shared.hit(.done)
                if let next {
                    textDocumentProxy.insertText(next)
                    change = nil
                } else {
                    change = Change(from: line, to: out, note: "تُرجم إلى \(tongue.into)", tongue: tongue)
                }
                asking?.cancel()
                asking = nil
                startOver()
                idle()
            } catch is CancellationError {
                idle()
            } catch {
                if let next { textDocumentProxy.insertText(next) }
                Feel.shared.hit(.wrong)
                flash((error as? AIError)?.arabic ?? "تعذّرت الترجمة")
            }
        }
    }

    /// Fields whose text never leaves the phone.
    private var isPrivate: Bool {
        if textDocumentProxy.isSecureTextEntry == true || textDocumentProxy.isAddressOrNumber { return true }
        guard let type = textDocumentProxy.textContentType ?? nil else { return false }
        // Names and addresses in a form are nobody's to correct or to translate.
        return [.password, .newPassword, .oneTimeCode, .creditCardNumber].contains(type) || Mine.kind(type) != nil
    }

    /// Fields where Enter means «go», not «write this in German».
    private var isSearchOrAddress: Bool {
        switch textDocumentProxy.returnKeyType {
        case .go, .google, .search, .yahoo, .route, .join, .emergencyCall: return true
        default: break
        }
        return textDocumentProxy.isAddressOrNumber
    }

    private func undo() {
        guard job == nil, let t = change else { return }
        job = Task {
            if let line = await editor.wholeLine(), line == t.to { await editor.replaceLine(line, with: t.from) }
            change = nil
            startOver()
            job = nil
            // A line that was translated has its translation at hand again.
            if let into = t.tongue, t.spoken == nil { draft = (seen, into, t.to) } else { again() }
            idle()
        }
    }

    // MARK: Speaking

    /// Writes down what is said, in the way chosen for it, or in the other language.
    private func microphone(interpreting: Bool = false) {
        guard job == nil else { return }
        if recorder.isOn { return finishDictation() }
        interprets = interpreting
        guard canAsk else { return idle() }
        guard AVAudioApplication.shared.recordPermission == .granted else { return flash("اسمح بالميكروفون من تطبيق «لوحة ألفا»") }
        waiting?.cancel()
        speaker.stop()
        Self.said = nil
        fixes = []
        swiped = nil
        (options, looking) = ([], false)
        // A page over the keys has done its work when someone begins to speak.
        if board.page != nil { board.cover(with: nil) }
        show(.busy("يفتح الميكروفون"))
        Feel.shared.hit(.on)
        recorder.start(in: board)
    }

    private func microphoneFailed(_ why: String) {
        NSLog("lawha microphone: %@", why)
        flash("لم يعمل الميكروفون، أعد المحاولة")
    }

    /// What was said is not wanted: nothing is sent, nothing is kept.
    private func dropDictation() {
        guard recorder.isOn else { return }
        _ = recorder.stop()
        Feel.shared.hit(.off)
        interprets = false
        idle()
    }

    private func finishDictation() {
        let pcm = recorder.stop()
        Feel.shared.hit(.off)
        // The page behind the microphone is heavy, and most people speak once.
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
            MainActor.assumeIsolated { if let self, !self.recorder.isOn { self.recorder.cool() } }
        }
        // Less than a third of a second is a slip of the finger.
        guard pcm.count > 10_000 else { return flash("لم أسمع شيئًا") }
        Self.said = (pcm, interprets, Date(), "لم يُكتب ما قلته")
        writeSaid()
    }

    /// Whatever happens here, the strip says how it went, and what was said is there for another try.
    private func writeSaid() {
        guard job == nil, canAsk, let said = Self.said else { return }
        if said.interprets { return interpret(said.pcm) }
        show(.busy("يكتب ما قلته"))
        job = Task {
            defer { job = nil }
            do {
                var text = try await Brain.transcribe(Brain.wav(said.pcm), Store.hand, teaching)
                Self.said = nil
                // A field of one line would send the first line and lose the rest.
                if textDocumentProxy.returnKeyType ?? .default != .default { text = text.replacingOccurrences(of: "\n", with: " ") }
                guard !text.isEmpty else { return flash("لم أسمع كلامًا") }
                let glued = editor.before.last.map { !$0.isWhitespace } ?? false
                textDocumentProxy.insertText((glued ? " " : "") + text)
                Feel.shared.hit(.done)
                job = nil
                typed()
            } catch is CancellationError {
                job = nil
                idle()
            } catch {
                job = nil
                Self.said?.why = (error as? AIError)?.arabic ?? "تعذّر تحويل الصوت"
                Feel.shared.hit(.wrong)
                idle()
            }
        }
    }

    private func interpret(_ pcm: Data) {
        let into = tongue
        show(.busy("يكتبه ب\(into.into)"))
        job = Task {
            defer { job = nil }
            do {
                let r = try await Brain.interpret(Brain.wav(pcm), to: into, teaching)
                Self.said = nil
                guard !r.out.isEmpty else { return flash("لم أسمع كلامًا") }
                Feel.shared.hit(.done)
                write(r.out, instead: r.said, "كُتب ب\(into.into)")
            } catch is CancellationError {
                job = nil
                idle()
            } catch {
                job = nil
                Self.said?.why = (error as? AIError)?.arabic ?? "تعذّر تحويل الصوت"
                Feel.shared.hit(.wrong)
                idle()
            }
        }
    }
}

private extension UITextDocumentProxy {
    /// A web address, an e-mail address or a number, by the keyboard the field asks for.
    var isAddressOrNumber: Bool {
        switch keyboardType {
        case .URL, .emailAddress, .webSearch, .numberPad, .phonePad, .decimalPad, .asciiCapableNumberPad: return true
        default: return false
        }
    }
}

#if DEBUG
/// For the test runs: every moment in which the main thread did not answer, because a key pressed then comes late.
@MainActor
private enum Stalls {
    private final class Eye: NSObject {
        var last = CACurrentMediaTime()
        @objc func tick() {
            let now = CACurrentMediaTime()
            if now - last > 0.12 { NSLog("lawha stall %.0f ms", (now - last) * 1000) }
            last = now
        }
    }
    private static let eye = Eye()
    private static var link: CADisplayLink?
    static func watch() {
        eye.last = CACurrentMediaTime()
        guard link == nil else { return }
        link = CADisplayLink(target: eye, selector: #selector(Eye.tick))
        link?.add(to: .main, forMode: .common)
    }
}
#endif
