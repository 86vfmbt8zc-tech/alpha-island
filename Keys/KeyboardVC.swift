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
    private var translated: (from: String, to: String)?
    private var lastSpace = Date.distantPast

    /// Apple's key click needs an input view that asks for it.
    private final class ClickView: UIInputView, UIInputViewAudioFeedback {
        var enableInputClicksWhenVisible: Bool { true }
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
        board.keys.easternDigits = NumberFormatter().string(from: 3) != "3"
        board.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(board)
        let height = view.heightAnchor.constraint(equalToConstant: Metrics.total(UIScreen.main.bounds.width))
        height.priority = .init(999)
        NSLayoutConstraint.activate([
            board.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            board.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            board.topAnchor.constraint(equalTo: view.topAnchor),
            board.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            height,
        ])

        board.act = { [weak self] in self?.press($0) }
        board.strip.onLang = { [weak self] in self?.nextTongue() }
        board.strip.onMic = { [weak self] in self?.microphone() }
        board.strip.onMiddle = { [weak self] in self?.middle() }
        board.strip.setLang(tongue.name)
        recorder.onStarted = { [weak self] in self?.board.strip.set(.listening) }
        recorder.onLevel = { [weak self] in self?.board.strip.level($0) }
        recorder.onEnded = { [weak self] in self?.microphoneFailed($0) }
        recorder.onFull = { [weak self] in self?.finishDictation() }
        idle()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        followHost()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        board.keys.showsGlobe = needsInputModeSwitchKey
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        recorder.cool()
        checking?.cancel()
        job?.cancel()
        board.keys.letGo()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        followHost()
    }

    private func followHost() {
        board.overrideUserInterfaceStyle = textDocumentProxy.keyboardAppearance == .dark ? .dark : .unspecified
        learn()
    }

    /// Takes the settings line out of the field the app has put it in.
    private func learn() {
        guard job == nil, editor.before.hasSuffix(Handshake.tail) else { return }
        job = Task {
            defer { job = nil }
            let line = await editor.wholeLine()
            guard let t = Handshake.read(line) else { return }
            teaching = t
            Store.save(t)
            await editor.replaceLine(line, with: "")
            flash("وصلت الإعدادات، لوحتك جاهزة")
        }
    }

    // MARK: Strip

    private func show(_ s: StripView.Show) {
        resting?.cancel()
        board.strip.set(s)
    }

    private func flash(_ text: String) {
        show(.note(text))
        resting = Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if !Task.isCancelled { idle() }
        }
    }

    private func idle() {
        if recorder.isOn { return }
        if let f = fixes.first { return show(.fix(wrong: f.wrong, right: f.right)) }
        if !hasFullAccess { return show(.note("فعّل «السماح بالوصول الكامل»")) }
        if teaching.key.isEmpty { return show(.note("افتح تطبيق «لوحة ألفا» وركّب المفتاح")) }
        show(.idle("الإدخال يترجم إلى \(tongue.into)"))
    }

    private var canAsk: Bool { hasFullAccess && !teaching.key.isEmpty }

    private func nextTongue() {
        tongue = tongue.next
        Store.setTongue(tongue)
        board.strip.setLang(tongue.name)
        translated = nil
        if job == nil { idle() }
    }

    private func middle() {
        switch board.strip.show {
        case .fix: takeFix()
        case .undo: undo()
        default: break
        }
    }

    // MARK: Keys

    private func press(_ a: Act) {
        switch a {
        case .insert(let s):
            textDocumentProxy.insertText(s)
            typed()
        case .space:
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
            textDocumentProxy.deleteBackward()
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
        if translated != nil || !fixes.isEmpty || resting != nil {
            translated = nil
            fixes = []
            if job == nil { idle() }
        }
        checkSoon()
    }

    // MARK: Correcting

    /// Asks only when typing pauses, and never twice for the same text: the free allowance is counted per question.
    private func checkSoon() {
        checking?.cancel()
        guard canAsk, !isPrivate, !recorder.isOn else { return }
        checking = Task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled, job == nil else { return }
            let text = editor.before
            guard text.count >= 3, text.contains(where: \.isLetter), text != checked else { return }
            checked = text
            guard let found = try? await Brain.fixes(text, teaching), !Task.isCancelled, job == nil, editor.before == text else { return }
            fixes = found.filter { Editor.find($0.wrong, in: text) != nil }
            if !fixes.isEmpty { idle() }
        }
    }

    private func takeFix() {
        guard job == nil, let f = fixes.first else { return }
        fixes.removeFirst()
        job = Task {
            _ = await editor.swap(f)
            checked = editor.before
            job = nil
            idle()
        }
    }

    // MARK: Translating

    /// The first Enter turns the line into the chosen language; Enter on a translated line is an ordinary Enter.
    private func enter() {
        guard job == nil, !recorder.isOn else { return }
        guard canAsk, !isPrivate, !isSearchOrAddress else { return textDocumentProxy.insertText("\n") }
        checking?.cancel()
        fixes = []
        job = Task {
            defer { job = nil }
            let line = await editor.wholeLine()
            guard line.contains(where: \.isLetter), line != translated?.to else {
                translated = nil
                textDocumentProxy.insertText("\n")
                return idle()
            }
            show(.busy("يترجم إلى \(tongue.into)"))
            do {
                let out = try await Brain.translate(line.trimmingCharacters(in: .whitespaces), to: tongue, teaching)
                guard await editor.wholeLine() == line else { return flash("تغيّر النص أثناء الترجمة، أعد الضغط") }
                await editor.replaceLine(line, with: out)
                translated = (line, out)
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
        guard job == nil, let t = translated else { return }
        job = Task {
            let line = await editor.wholeLine()
            if line == t.to { await editor.replaceLine(line, with: t.from) }
            translated = nil
            checked = editor.before
            job = nil
            idle()
        }
    }

    // MARK: Speaking

    private func microphone() {
        guard job == nil else { return }
        if recorder.isOn { return finishDictation() }
        guard canAsk else { return idle() }
        guard AVAudioApplication.shared.recordPermission == .granted else { return flash("اسمح بالميكروفون من تطبيق «لوحة ألفا»") }
        checking?.cancel()
        fixes = []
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
        show(.busy("يكتب ما قلته"))
        job = Task {
            defer { job = nil }
            do {
                let text = try await Brain.transcribe(Brain.wav(pcm), teaching)
                guard !text.isEmpty else { return flash("لم أسمع كلامًا") }
                let glued = editor.before.last.map { !$0.isWhitespace } ?? false
                textDocumentProxy.insertText((glued ? " " : "") + text)
                translated = nil
                idle()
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
