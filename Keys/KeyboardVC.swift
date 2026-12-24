import UIKit

/// الصنف الرئيسي للوحة: يربط المفاتيح بالحقل، بالتصحيح، بالترجمة، وبالإملاء الصوتي.
final class KeyboardVC: UIInputViewController {
    private var board: KeyboardView!
    private lazy var editor = Editor(self)
    private let recorder = Recorder()
    private var teaching = Teaching()
    private var tongue: Tongue = .german

    private var fixJob: Task<Void, Never>?
    private var shownFix: Fix?
    private var idleStatus = ""

    override func viewDidLoad() {
        super.viewDidLoad()
        teaching = Store.read()
        tongue = Store.tongue()
        board = KeyboardView(frame: .zero)
        board.translatesAutoresizingMaskIntoConstraints = false
        board.use(easternDigits: digitsAreEastern())
        view.addSubview(board)
        NSLayoutConstraint.activate([
            board.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            board.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            board.topAnchor.constraint(equalTo: view.topAnchor),
            board.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        board.heightAnchor.constraint(equalToConstant: 291).isActive = true
        wire()
        board.setLang(tongue.name)
        showIdle()
        recorder.onLevel = { [weak self] rms in self?.meter(rms) }
        recorder.onStarted = { [weak self] in self?.board.setStatus("يسمعك… اضغط المايك للإرسال", gold: true) }
        recorder.onEnded = { [weak self] why in self?.micFailed(why) }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        recorder.cool()
        fixJob?.cancel()
    }

    private func wire() {
        board.onCap = { [weak self] cap in self?.key(cap) }
        board.onLang = { [weak self] in self?.cycleLang() }
        board.onShift = {}
        board.onMic = { [weak self] in self?.micTapped() }
    }



    override func textDidChange(_ proxy: UITextInput?) {
        super.textDidChange(proxy)
        swallowHandshake()
    }

    /// The app writes one line into the field; the keyboard eats it and keeps the key.
    private func swallowHandshake() {
        guard let before = textDocumentProxy.documentContextBeforeInput, before.contains("لوحة٪"), before.contains("٪تم"),
              let t = Handshake.read(before) else { return }
        let marker = before.range(of: "لوحة٪")!
        let tail = before.range(of: "٪تم", range: marker.lowerBound..<before.endIndex)!
        let count = before.distance(from: marker.lowerBound, to: tail.upperBound)
        for _ in 0..<count { textDocumentProxy.deleteBackward() }
        teaching = t
        Store.save(t)
        board.setStatus("وصل المفتاح، لوحتك جاهزة ✓", gold: true)
        showIdleLater()
    }

    // MARK: المفاتيح
    private func key(_ cap: Cap) {
        switch cap {
        case .letter(let s):
            textDocumentProxy.insertText(s)
            scheduleCheck()
        case .space:
            textDocumentProxy.insertText(" ")
            scheduleCheck(now: true)
        case .delete:
            if let fix = shownFix { dismissFix(fix) }
            textDocumentProxy.deleteBackward()
            scheduleCheck()
        case .globe:
            advanceToNextInputMode()
        case .ret:
            onReturn()
        default: break
        }
    }

    // MARK: التصحيح
    private func scheduleCheck(now: Bool = false) {
        guard hasFullAccess, !teaching.key.isEmpty else { return }
        fixJob?.cancel()
        let delay = now ? 0.15 : 0.9
        fixJob = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1e9))
            guard let self, !Task.isCancelled else { return }
            let line = await self.editor.wholeLine()
            let words = line.split(whereSeparator: { " \n،,.؟?!".contains($0) })
            guard words.count >= 1, line.count >= 3 else { await self.showIdle(); return }
            if let fix = try? await Brain.fixes(line, self.teaching).first, !Task.isCancelled {
                self.offerFix(fix)
            } else if !Task.isCancelled {
                await self.showIdle()
            }
        }
    }

    private func offerFix(_ fix: Fix) {
        shownFix = fix
        board.setStatus("‹ \(fix.wrong) ← \(fix.right) ›", gold: true)
        board.statusLabel.isUserInteractionEnabled = true
        let tap = UITapGestureRecognizer(target: self, action: #selector(takeFix))
        board.statusLabel.gestureRecognizers?.forEach { board.statusLabel.removeGestureRecognizer($0) }
        board.statusLabel.addGestureRecognizer(tap)
    }

    @objc private func takeFix() {
        guard let fix = shownFix else { return }
        Task {
            _ = await editor.swap(fix)
            dismissFix(fix)
        }
    }

    private func dismissFix(_ fix: Fix) {
        shownFix = nil
        showIdle()
    }

    private func showIdle() {
        shownFix = nil
        board.statusLabel.isUserInteractionEnabled = false
        if !hasFullAccess { board.setStatus("فعّل «السماح بالوصول الكامل»"); return }
        if teaching.key.isEmpty { board.setStatus("افتح «لوحة ألفا» وضع المفتاح"); return }
        board.setStatus("إدخال = يترجم ويبعث بـ\(tongue.name)")
    }

    // MARK: الترجمة عند الإدخال
    private func onReturn() {
        guard hasFullAccess, !teaching.key.isEmpty else { textDocumentProxy.insertText("\n"); return }
        fixJob?.cancel()
        let proxy = textDocumentProxy
        Task {
            let line = await editor.wholeLine()
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { proxy.insertText("\n"); return }
            board.setStatus("يترجم إلى \(tongue.name)…", gold: true, busy: true)
            do {
                let out = try await Brain.translate(trimmed, to: tongue, teaching)
                await editor.replaceLine(line, with: out)
                proxy.insertText("\n")
                board.setStatus("أُرسل بـ\(tongue.name) ✓", gold: true, busy: false)
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                showIdle()
            } catch {
                board.setStatus((error as? AIError)?.arabic ?? "تعذّرت الترجمة", busy: false)
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                showIdle()
            }
        }
    }

    // MARK: اللغة
    private func cycleLang() {
        let all = Tongue.allCases
        tongue = all[(all.firstIndex(of: tongue)! + 1) % all.count]
        Store.setTongue(tongue)
        board.setLang(tongue.name)
        if shownFix == nil { showIdle() }
    }

    // MARK: المايك
    private func micTapped() {
        guard hasFullAccess else { board.setStatus("فعّل «السماح بالوصول الكامل» للمايك"); return }
        guard !teaching.key.isEmpty else { board.setStatus("ضع المفتاح أولًا من التطبيق"); return }
        if recorder.recording {
            let pcm = recorder.stop()
            finishDictation(pcm)
        } else {
            recorder.start(in: board)
            board.setStatus("يبدأ…", gold: true)
        }
    }

    private func meter(_ rms: Float) {
        guard recorder.recording else { return }
        let bars = min(6, Int(rms * 60))
        board.setStatus("يسمعك " + String(repeating: "▍", count: max(1, bars)) + "  — اضغط للإرسال", gold: true)
    }

    private func finishDictation(_ pcm: Data) {
        guard pcm.count > 3200 else { board.setStatus("لم أسمع شيئًا"); return showIdleLater() }
        board.setStatus("يحوّل الصوت…", gold: true, busy: true)
        Task {
            do {
                let text = try await Brain.transcribe(Brain.wav(pcm), teaching)
                if text.isEmpty { board.setStatus("لم أسمع كلامًا", busy: false) }
                else { textDocumentProxy.insertText(text); board.setStatus("✓", gold: true, busy: false) }
            } catch {
                board.setStatus((error as? AIError)?.arabic ?? "تعذّر التحويل", busy: false)
            }
            showIdleLater()
        }
    }

    private func micFailed(_ why: String) {
        board.setStatus("المايك ما خدمش، أعد المحاولة")
        showIdleLater()
    }

    private func showIdleLater() {
        Task { try? await Task.sleep(nanoseconds: 1_500_000_000); showIdle() }
    }

    // MARK: الأرقام حسب ضبط الهاتف
    private func digitsAreEastern() -> Bool {
        let f = NumberFormatter(); f.locale = Locale.current
        let s = f.string(from: 3) ?? "3"
        return s != "3"
    }
}
