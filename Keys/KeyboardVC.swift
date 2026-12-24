import AVFoundation
import UIKit

/// The keyboard itself: keys go to the text, pauses go to the corrector, Enter goes to the translator.
final class KeyboardVC: UIInputViewController {
    private let board = KeyboardView()
    private lazy var editor = Editor(self)
    private let recorder = Recorder()
    private var teaching = Store.read()
    private var tongue = Store.tongue()

    /// A translation, a transcription or an undo in progress; one at a time.
    private var job: Task<Void, Never>?
    private var checking: Task<Void, Never>?
    private var resting: Task<Void, Never>?
    private var fixes: [Fix] = []
    private var checked = ""
    /// What was last put in the place of the text.
    private struct Change {
        let from: String, to: String
        /// Enter sends it as it is; otherwise Enter still translates it.
        var final = true
    }
    private var change: Change?
    /// The text in the other language, asked for while it was being typed.
    private var draft: (text: String, tongue: Tongue, out: String)?
    /// What a tap on the strip may write in place of the last `gone` letters.
    private struct Option { let title: String, gone: Int, add: String }
    private var options: [Option] = []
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
    private var isUp = false
    private var watch: Timer?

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
        dress()
        board.keys.easternDigits = NumberFormatter().string(from: 3) != "3"
        board.keys.onKeys = { [weak self] in self?.loadWords($0) }
        board.keys.script = script
        board.keys.aim = Store.aim()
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
        board.strip.onSide = { [weak self] in self?.side() }
        board.strip.onLongMic = { [weak self] in self?.microphone(interpreting: true) }
        board.strip.onMic = { [weak self] in self?.microphone() }
        board.strip.onMiddle = { [weak self] in self?.middle() }
        board.strip.onWallet = { [weak self] in self?.wallet() }
        board.strip.onScript = { [weak self] in self?.changeScript() }
        board.strip.onWord = { [weak self] in self?.pick($0) }
        board.strip.setLang(tongue.name)
        board.strip.setScript(script)
        recorder.onStarted = { [weak self] in self?.board.strip.set(.listening) }
        recorder.onLevel = { [weak self] in self?.board.strip.level($0) }
        recorder.onEnded = { [weak self] in self?.microphoneFailed($0) }
        recorder.onFull = { [weak self] in self?.finishDictation() }
        idle()
    }

    /// iOS waits at the sides of the screen to see whether a finger is going back a page, and the keys there answer late.
    /// These two tell it that the sides belong to the keys.
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { [.left, .right] }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        var v: UIView? = view
        while let x = v {
            for g in x.gestureRecognizers ?? [] {
                g.delaysTouchesBegan = false
                g.delaysTouchesEnded = false
            }
            v = x.superview
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        isUp = true
        setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
        takeSettings()
        followHost()
        lookAtPasteboard()
        // The pasteboard tells a keyboard nothing about copies made in other apps, so its counter is read now and then.
        watch?.invalidate()
        watch = .scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.lookAtPasteboard()
                #if DEBUG
                logMemory()
                #endif
            }
        }
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        board.keys.showsGlobe = needsInputModeSwitchKey
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        isUp = false
        watch?.invalidate()
        recorder.cool()
        checking?.cancel()
        reading?.cancel()
        job?.cancel()
        board.keys.letGo()
        board.cover(with: nil)
        Store.saveWords()
        Store.save(board.keys.aim)
    }

    #if DEBUG
    private let counted: Void = NSLog("lawha memory: a keyboard comes")
    deinit { NSLog("lawha memory: a keyboard goes") }
    #endif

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
        EmojiInk.forget()
        board.cover(with: nil)
        recorder.cool()
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        editor.reported()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        editor.reported()
        followHost()
    }

    private func followHost() {
        board.overrideUserInterfaceStyle = textDocumentProxy.keyboardAppearance == .dark ? .dark : .unspecified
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
            if Vault.read()?.key.isEmpty ?? true, let line = await editor.wholeLine(), let t = Handshake.read(line) {
                take(t)
                Vault.write(t)
            }
            guard !teaching.key.isEmpty else { return idle() }
            welcomed = true
            textDocumentProxy.insertText(Handshake.done)
            flash("وصلت الإعدادات، لوحتك جاهزة")
        }
    }

    /// Settings the app has left in the keychain.
    private func takeSettings() {
        guard hasFullAccess, let t = Vault.read(), t != teaching else { return }
        #if !targetEnvironment(simulator)
        guard !t.key.isEmpty else { return }
        #endif
        take(t)
        idle()
    }

    private func take(_ t: Teaching) {
        teaching = t
        Store.save(t)
        dress()
    }

    /// The colours, and whether the keys can be felt.
    private func dress() {
        board.keys.haptic = teaching.haptic && hasFullAccess
        let theme = Theme.named(teaching.theme)
        guard theme != Palette.theme || !dressed else { return }
        Palette.theme = theme
        dressed = true
        board.keys.recolour()
        board.strip.recolour()
    }
    private var dressed = false

    /// A copied key, or a copied settings line. A bare key is taken by itself only when there is none yet.
    private func learnCopied(_ text: String, asked: Bool = false) {
        guard let t = Handshake.teaching(in: text, now: teaching) else {
            if asked { flash("المنسوخ ليس مفتاحًا") }
            return
        }
        guard asked || teaching.key.isEmpty || Handshake.read(text) != nil else { return idle() }
        take(t)
        Vault.write(t)
        flash("وصل المفتاح، لوحتك جاهزة")
    }

    private func pasteKey() {
        show(.busy("يقرأ المفتاح"))
        DispatchQueue.global(qos: .userInitiated).async {
            let text = UIPasteboard.general.string ?? ""
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.learnCopied(text, asked: true) }
            }
        }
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
        if recorder.isOn { return }
        let live = liveNow
        if let live, live.fresh { return show(.live(live.out, fix: fixes.first?.right)) }
        if let f = fixes.first { return show(.fix(wrong: f.wrong, right: f.right)) }
        if let w = swiped { return show(.words(w.words)) }
        if !options.isEmpty { return show(.complete(options.map(\.title))) }
        switch offer {
        case .clip(let c)?: return show(.paste(c.text.map(Self.oneLine) ?? "صورة", caption: c.type == nil ? "لصق ما نسخته" : "صورة منسوخة", image: Clips.shared.picture(c), explain: c.type == nil && canAsk))
        case .unread(let picture)?: return show(.paste("لصق", caption: picture ? "الصورة المنسوخة" : "ما نسخته", image: nil, explain: !picture && canAsk))
        case nil: break
        }
        if let live { return show(.live(live.out, fix: nil)) }
        if !hasFullAccess { return show(.note("فعّل «السماح بالوصول الكامل»")) }
        if teaching.key.isEmpty { return show(.ask("انسخ المفتاح ثم اضغط هنا")) }
        show(.idle(tongue == .off ? "بلا ترجمة" : "الإدخال يترجم إلى \(tongue.into)"))
    }

    /// What is in the field, as far as the app shows it.
    private var seen: String { (editor.before + editor.after).trimmingCharacters(in: .whitespaces) }

    /// The translation to show, and whether it is that of the text as it stands. While a sentence grows, the last one stays up.
    private var liveNow: (out: String, fresh: Bool)? {
        guard let d = draft, d.tongue == tongue, d.out != d.text else { return nil }
        let now = seen
        guard !now.isEmpty else { return nil }
        return now == d.text ? (d.out, true) : now.hasPrefix(d.text.prefix(12)) ? (d.out, false) : nil
    }

    private var canAsk: Bool { hasFullAccess && !teaching.key.isEmpty }

    private func openTongues() {
        guard job == nil, !recorder.isOn else { return }
        if board.page is TonguesView { return board.cover(with: nil) }
        let v = TonguesView(script: script, now: tongue, recent: Store.tongues()) { [weak self] in self?.setTongue($0) }
        v.onLetters = { [weak self] in self?.board.cover(with: nil) }
        board.cover(with: v)
    }

    private func setTongue(_ t: Tongue) {
        tongue = t
        Store.setTongue(t)
        board.strip.setLang(t.name)
        board.cover(with: nil)
        // What is already in the field may be translated again, into the new language.
        change = nil
        draft = nil
        checked = ""
        idle()
        checkSoon()
    }

    private func middle() {
        switch board.strip.show {
        case .fix: takeFix()
        case .undo: undo()
        case .paste: usePasted()
        case .ask: pasteKey()
        case .live: if settled { translate(orEnter: false) }
        default: break
        }
    }

    /// False just after the strip has changed: the finger was already on its way to something else.
    private var settled: Bool { Date().timeIntervalSince(board.strip.since) > 0.4 }

    private func side() {
        switch board.strip.show {
        case .paste: explainCopied()
        case .live: if settled { takeFix() }
        default: break
        }
    }

    private func pick(_ i: Int) {
        guard case .complete = board.strip.show else { return choose(i) }
        guard options.indices.contains(i) else { return }
        let o = options[i]
        for _ in 0..<o.gone { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(o.add)
        if o.add.hasSuffix(" ") {
            spaced = true
            if o.gone > 0, !isPrivate { Store.count(String(o.add.dropLast()), script) }
        }
        typed()
    }

    // MARK: Keys

    private func press(_ a: Act) {
        switch a {
        case .insert(let s):
            // After a swiped word a letter or a digit starts the next one; a sign belongs to the last.
            if swiped != nil, let c = s.first, c.isLetter || c.isNumber { textDocumentProxy.insertText(" ") }
            if s.first?.isLetter != true { rememberWord() }
            // The space a chosen word brought gives way to a full stop or a comma.
            if spaced, let c = s.first, ".,!?:;،؟؛)".contains(c), textDocumentProxy.documentContextBeforeInput?.hasSuffix(" ") == true {
                textDocumentProxy.deleteBackward()
                textDocumentProxy.insertText(s + " ")
            } else {
                textDocumentProxy.insertText(s)
            }
            spaced = false
            typed()
        case .words(let list):
            swipedWord(list)
        case .space:
            rememberWord()
            if expand() {
                textDocumentProxy.insertText(" ")
                return typed()
            }
            // A chosen word already has its space.
            if spaced {
                spaced = false
                return
            }
            // Two quick spaces end a sentence, as on Apple's.
            if Date().timeIntervalSince(lastSpace) < 0.6, let b = textDocumentProxy.documentContextBeforeInput,
               b.hasSuffix(" "), let c = b.dropLast().last, c.isLetter || c.isNumber {
                textDocumentProxy.deleteBackward()
                textDocumentProxy.insertText(". ")
                lastSpace = .distantPast
            } else {
                textDocumentProxy.insertText(" ")
                lastSpace = Date()
            }
            typed()
        case .delete:
            spaced = false
            // The first delete after a swipe takes the whole word back.
            for _ in 0..<(swiped?.typed.count ?? 1) { textDocumentProxy.deleteBackward() }
            typed()
        case .deleteWord:
            let b = textDocumentProxy.documentContextBeforeInput ?? ""
            let rest = b.reversed().drop { $0.isWhitespace }.drop { !$0.isWhitespace }.count
            for _ in 0..<max(1, b.count - rest) { textDocumentProxy.deleteBackward() }
            typed()
        case .move(let steps):
            // The finger moves on screen; the text counts from its own beginning.
            let near = (textDocumentProxy.documentContextBeforeInput?.suffix(12) ?? "") + (textDocumentProxy.documentContextAfterInput?.prefix(12) ?? "")
            let leftToRight = near.last { $0.isLetter }.map { $0.unicodeScalars.first!.value < 0x590 } ?? false
            textDocumentProxy.adjustTextPosition(byCharacterOffset: leftToRight ? steps : -steps)
        case .enter:
            enter()
        case .globe:
            advanceToNextInputMode()
        case .emoji:
            break
        }
    }

    private func typed() {
        change = nil
        fixes = []
        swiped = nil
        options = []
        lastTyped = Date()
        capitals()
        checkSoon()
        // The strip follows a moment later, once for several quick keys: the next touch must never wait for it.
        guard !following else { return }
        following = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.following = false
                if self.seen.isEmpty { self.draft = nil }
                self.suggest()
            }
        }
    }
    private var following = false
    private var lastTyped = Date.distantPast

    // MARK: Finishing words, sums and shortcuts

    /// The letters of the word being typed, "" between words, nil where nothing may be guessed.
    private var wordSoFar: String? {
        guard !isPrivate else { return nil }
        return String((textDocumentProxy.documentContextBeforeInput ?? "").reversed().prefix { $0.isLetter }.reversed())
    }

    /// Fills `options` and shows them. Words are looked up beside the main thread, which belongs to the fingers.
    private func suggest() {
        guess += 1
        options = []
        func showNow() { if job == nil { idle() } }
        guard let word = wordSoFar, let before = textDocumentProxy.documentContextBeforeInput else { return showNow() }
        if let s = shortcut(at: before) {
            options = [Option(title: s.long, gone: s.short.count, add: s.long + " ")]
            return showNow()
        }
        if before.last == "=" {
            if let r = Sum.result(atEndOf: before.dropLast()) { options = [Option(title: r, gone: 0, add: r)] }
            return showNow()
        }
        guard word.count > 1, textDocumentProxy.documentContextAfterInput?.first?.isLetter != true, let reader = board.keys.swipe else { return showNow() }
        let mine = guess
        Self.library.async {
            let loud = word == word.uppercased() && word != word.lowercased(), capital = word.first?.isUppercase == true
            let found = reader.complete(word).map { loud ? $0.uppercased() : capital ? $0.prefix(1).uppercased() + $0.dropFirst() : $0 }
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.guess == mine, self.swiped == nil, self.change == nil else { return }
                    self.options = found.map { Option(title: $0, gone: word.count, add: $0 + " ") }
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
    private func expand() -> Bool {
        guard !isPrivate, let s = shortcut(at: textDocumentProxy.documentContextBeforeInput ?? "") else { return false }
        for _ in 0..<s.short.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(s.long)
        return true
    }

    // MARK: Alphabets

    private func changeScript() {
        script = script.other
        Store.setScript(script)
        board.cover(with: nil)
        board.keys.script = script
        board.strip.setScript(script)
        capitals()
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
            guard let list = try? String(contentsOf: url, encoding: .utf8) else { return }
            let reader = Swipe(keys: keys, list: list, own: own)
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
        options = []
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
        let wanted: ClosedRange<UInt32> = script == .arabic ? 0x600...0x6FF : 0x41...0x24F
        guard (2...18).contains(word.count), word.unicodeScalars.allSatisfy({ wanted.contains($0.value) }) else { return }
        Store.count(script == .english ? word.lowercased() : word, script)
    }

    // MARK: Pasting and the wallet

    private static func oneLine(_ s: String) -> String {
        String(s.prefix(120).split(whereSeparator: \.isNewline).joined(separator: " "))
    }

    private func lookAtPasteboard() {
        // Asking the pasteboard takes time, and nobody copies while typing.
        guard hasFullAccess, !isPrivate, Date().timeIntervalSince(lastTyped) > 1.5 else { return }
        let now = Clips.shared.offer()
        if now != offer {
            offer = now
            (board.page as? ClipsView)?.refresh()
            if job == nil, !recorder.isOn { idle() }
        }
        // Only where iOS does not ask: a question nobody expects gets refused, and comes back with every copy.
        if case .unread? = now, Clips.shared.readsFreely { readCopied() }
    }

    private func readCopied(_ done: ((Clip?) -> Void)? = nil) {
        Clips.shared.read(secret: { [weak self] in self?.learnCopied($0) }) { [weak self] clip in
            guard let self else { return }
            (self.board.page as? ClipsView)?.refresh()
            if let done { done(clip) } else { self.lookAtPasteboard() }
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
            readCopied { [weak self] clip in
                guard let self else { return }
                guard let clip else { return self.flash("اضغط «السماح» ليلتصق ما نسخته") }
                // The question may have put another keyboard on screen; the copy then waits there, one tap away.
                if self.isUp { self.useCopied(clip) }
            }
        case nil: idle()
        }
    }

    private func useCopied(_ clip: Clip) {
        Clips.shared.settle()
        offer = nil
        if clip.text == nil { flash("اضغط مطوّلًا في الخانة ثم «لصق»") } else { use(clip) }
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

    private func wallet() {
        if board.page is ClipsView || board.page is FontsView || board.page is StyleView { return board.cover(with: nil) }
        guard hasFullAccess else { return idle() }
        openClips()
        if Clips.shared.hasUnread { readCopied() }
    }

    private func openClips() {
        let v = ClipsView(script: script)
        v.onUse = { [weak self] in self?.use($0) }
        v.onLetters = { [weak self] in self?.board.cover(with: nil) }
        v.onTab = { [weak self] in self?.open($0) }
        board.cover(with: v)
    }

    private func open(_ t: Tab) {
        switch t {
        case .wallet: openClips()
        case .fonts: openFonts()
        case .style:
            let v = StyleView(script: script, onTab: { [weak self] in self?.open($0) }) { [weak self] in self?.restyle($0) }
            v.onLetters = { [weak self] in self?.board.cover(with: nil) }
            board.cover(with: v)
        }
    }

    // MARK: Understanding a message

    /// Shows what the copied message says, and three ways to answer it.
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
                guard let t = clip?.text else { return self.flash("اضغط «السماح» لأقرأ ما نسخته") }
                guard self.isUp else { return }
                Clips.shared.settle()
                self.offer = nil
                self.openLetter(t)
            }
        case nil: idle()
        }
    }

    private func openLetter(_ text: String) {
        let v = LetterView(script: script) { [weak self] in self?.answer($0) }
        v.onLetters = { [weak self] in
            self?.reading?.cancel()
            self?.board.cover(with: nil)
        }
        board.cover(with: v)
        idle()
        reading?.cancel()
        reading = Task { [weak v, teaching] in
            do {
                let letter = try await Brain.read(text, teaching)
                v?.show(letter)
            } catch is CancellationError {
            } catch {
                v?.fail((error as? AIError)?.arabic ?? "تعذّرت القراءة")
            }
        }
    }

    private func answer(_ r: Brain.Letter.Reply) {
        board.cover(with: nil)
        guard job == nil else { return }
        write(r.text, instead: nil, "كُتب الرد")
    }

    /// Writes something that is already in its final language. Undo leaves `instead` in its place.
    private func write(_ text: String, instead: String?, _ done: String) {
        let before = editor.before, after = editor.after
        let lead = before.last.map { !$0.isWhitespace } ?? false ? " " : ""
        textDocumentProxy.insertText(lead + text)
        // Counted back only in a short line: of a long one the app shows a part.
        guard before.utf16.count <= 100 else { return typed() }
        change = Change(from: before + (instead.map { lead + $0 } ?? "") + after, to: before + lead + text + after)
        startOver()
        show(.undo(done))
    }

    // MARK: Another manner

    private func restyle(_ m: StyleView.Manner) {
        board.cover(with: nil)
        guard canAsk, !isPrivate, job == nil else { return idle() }
        checking?.cancel()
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
                change = Change(from: line, to: out, final: ready)
                startOver()
                show(.undo("الأسلوب: \(m.name)"))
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
        options = []
        draft = nil
        spaced = false
        checked = seen
    }

    // MARK: Writing in another hand

    private func openFonts() {
        Task {
            let line = (await editor.wholeLine() ?? editor.before + editor.after).trimmingCharacters(in: .whitespaces)
            let v = FontsView(script: script, text: line)
            v.onPick = { [weak self] in self?.send($0, line) }
            v.onLetters = { [weak self] in self?.board.cover(with: nil) }
            v.onTab = { [weak self] in self?.open($0) }
            board.cover(with: v)
        }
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
            change = Change(from: whole, to: "")
            startOver()
            job = nil
            show(.undo("اضغط مطوّلًا ثم «لصق»"))
        }
    }

    // MARK: Correcting

    /// Asks only when typing pauses, and never twice for the same text: the free allowance is counted per question.
    /// The answer brings the mistakes and, when wanted, the translation.
    private func checkSoon() {
        checking?.cancel()
        guard canAsk, !isPrivate, !recorder.isOn else { return }
        checking = Task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled, job == nil else { return }
            let text = seen
            guard text.count >= 3, text.contains(where: \.isLetter), text != checked, !text.contains(Handshake.tail) else { return }
            checked = text
            let into = teaching.live && tongue != .off ? tongue : nil
            guard let found = try? await Brain.look(text, to: into, teaching), !Task.isCancelled, job == nil, seen == text else { return }
            // The other words of a swipe stay long enough to be chosen.
            let rest = 2.5 - Date().timeIntervalSince(swipedAt)
            if swiped != nil, rest > 0 { try? await Task.sleep(nanoseconds: UInt64(rest * 1e9)) }
            guard !Task.isCancelled, job == nil, seen == text, change == nil else { return }
            let before = editor.before
            fixes = found.fixes.filter { Editor.find($0.wrong, in: before) != nil }
            if let into, let out = found.translation { draft = (text, into, out) }
            if !fixes.isEmpty || draft != nil { idle() }
        }
    }

    private func takeFix() {
        guard job == nil, let f = fixes.first else { return }
        fixes.removeFirst()
        let was = seen
        job = Task {
            _ = await editor.swap(f)
            // The translation was made from the meaning, so it holds for the corrected text too.
            if draft?.text == was { draft?.text = seen }
            checked = seen
            job = nil
            idle()
        }
    }

    // MARK: Translating

    /// The first Enter turns the line into the chosen language; Enter on a translated line is an ordinary Enter.
    private func enter() {
        guard job == nil, !recorder.isOn else { return }
        rememberWord()
        if expand() { change = nil }
        spaced = false
        guard canAsk, tongue != .off, !isPrivate, !isSearchOrAddress else {
            textDocumentProxy.insertText("\n")
            return typed()
        }
        translate(orEnter: true)
    }

    private func translate(orEnter: Bool) {
        guard job == nil, tongue != .off else { return }
        checking?.cancel()
        job = Task {
            defer { job = nil }
            guard let line = await editor.wholeLine() else { return flash("لم أقرأ النص كاملًا، أعد الضغط") }
            let text = line.trimmingCharacters(in: .whitespaces)
            func leave() {
                if orEnter { textDocumentProxy.insertText("\n") }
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
                if out == text { return leave() }
                guard await editor.stillShows(line) else { return flash("تغيّر النص أثناء الترجمة، أعد الضغط") }
                await editor.replaceLine(line, with: out)
                change = Change(from: line, to: out)
                startOver()
                show(.undo("تُرجم إلى \(tongue.into)"))
            } catch is CancellationError {
                idle()
            } catch {
                flash((error as? AIError)?.arabic ?? "تعذّرت الترجمة")
            }
        }
    }

    /// Fields whose text never leaves the phone.
    private var isPrivate: Bool {
        if textDocumentProxy.isSecureTextEntry == true || textDocumentProxy.isAddressOrNumber { return true }
        guard let type = textDocumentProxy.textContentType ?? nil else { return false }
        return [.password, .newPassword, .oneTimeCode, .username, .creditCardNumber].contains(type)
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
            idle()
        }
    }

    // MARK: Speaking

    /// A tap writes down what is said; held, the button writes it in the other language.
    private func microphone(interpreting: Bool = false) {
        guard job == nil else { return }
        if recorder.isOn { return finishDictation() }
        if interpreting, tongue == .off { return flash("اختر لغة أولًا، من الزر على اليمين") }
        interprets = interpreting
        guard canAsk else { return idle() }
        guard AVAudioApplication.shared.recordPermission == .granted else { return flash("اسمح بالميكروفون من تطبيق «لوحة ألفا»") }
        checking?.cancel()
        fixes = []
        swiped = nil
        options = []
        show(.busy("يفتح الميكروفون"))
        recorder.start(in: board)
    }

    private func microphoneFailed(_ why: String) {
        NSLog("lawha microphone: %@", why)
        flash("لم يعمل الميكروفون، أعد المحاولة")
    }

    private func finishDictation() {
        let pcm = recorder.stop()
        // Less than a third of a second is a slip of the finger.
        guard pcm.count > 10_000 else { return flash("لم أسمع شيئًا") }
        if interprets { return interpret(pcm) }
        show(.busy("يكتب ما قلته"))
        job = Task {
            defer { job = nil }
            do {
                let text = try await Brain.transcribe(Brain.wav(pcm), teaching)
                guard !text.isEmpty else { return flash("لم أسمع كلامًا") }
                let glued = editor.before.last.map { !$0.isWhitespace } ?? false
                textDocumentProxy.insertText((glued ? " " : "") + text)
                job = nil
                typed()
            } catch is CancellationError {
                idle()
            } catch {
                flash((error as? AIError)?.arabic ?? "تعذّر تحويل الصوت")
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
                guard !r.out.isEmpty else { return flash("لم أسمع كلامًا") }
                write(r.out, instead: r.said, "كُتب ب\(into.into)")
            } catch is CancellationError {
                idle()
            } catch {
                flash((error as? AIError)?.arabic ?? "تعذّر تحويل الصوت")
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
/// For the test runs: iOS closes a keyboard that grows too big, so its size is written to the log.
private func logMemory() {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let ok = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
    }
    if ok == KERN_SUCCESS { NSLog("lawha memory %.1f MB", Double(info.phys_footprint) / 1_048_576) }
}
#endif
