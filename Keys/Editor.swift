import UIKit

/// Reads and rewrites the line being typed through the only door a keyboard has: `textDocumentProxy`.
/// The app on the other side answers a little late, so every step gives it a moment and then checks.
@MainActor
final class Editor {
    private unowned let host: UIInputViewController
    init(_ host: UIInputViewController) { self.host = host }

    private var proxy: UITextDocumentProxy { host.textDocumentProxy }

    private func settle(_ ms: UInt64 = 45) async { try? await Task.sleep(nanoseconds: ms * 1_000_000) }

    /// Waits, three seconds at most, until the app shows what is expected of it.
    private func wait(_ ready: () -> Bool) async -> Bool {
        for _ in 0..<150 {
            if ready() { return true }
            await settle(20)
        }
        return false
    }

    /// The end of the text back to the last line break, and whether there was one.
    private func tail(_ s: String) -> (line: String, broke: Bool) {
        guard let n = s.lastIndex(of: "\n") else { return (s, false) }
        return (String(s[s.index(after: n)...]), true)
    }

    /// The part of the line before the cursor, as the app reports it right now.
    var before: String { tail(proxy.documentContextBeforeInput ?? "").line }
    var after: String { String((proxy.documentContextAfterInput ?? "").prefix { $0 != "\n" }) }

    /// The whole line. An app may show the keyboard only the last few sentences, so a long line is
    /// read by walking the cursor back and then returning it. Every step is checked, because what is read here
    /// is deleted later: after a step back, the text just passed must be what follows the cursor.
    /// Nil when the app does not follow.
    func wholeLine() async -> String? {
        let first = tail(proxy.documentContextBeforeInput ?? "")
        let end = after
        guard !first.broke, first.line.utf16.count > 100 else { return first.line + end }
        var line = first.line
        var moved = 0
        var sure = true
        for _ in 0..<40 {
            let old = proxy.documentContextBeforeInput ?? ""
            let step = old.utf16.count
            guard step > 0 else { break }
            let passed = String(old.prefix(20))
            proxy.adjustTextPosition(byCharacterOffset: -step)
            moved += step
            sure = await wait { (proxy.documentContextAfterInput ?? "").hasPrefix(passed) && (proxy.documentContextBeforeInput ?? "") != old }
            guard sure else { break }
            let more = tail(proxy.documentContextBeforeInput ?? "")
            line = more.line + line
            if more.broke || more.line.isEmpty { break }
        }
        proxy.adjustTextPosition(byCharacterOffset: moved)
        let back = String(first.line.suffix(20))
        let returned = await wait { (proxy.documentContextBeforeInput ?? "").hasSuffix(back) }
        return sure && returned ? line + end : nil
    }

    /// Whether the text around the cursor is still that of `line`.
    func stillShows(_ line: String) async -> Bool {
        await wait { let now = before + after; return !now.isEmpty && line.hasSuffix(now) }
    }

    /// Puts `text` in the place of the line. `line` must be what `wholeLine` has just returned.
    func replaceLine(_ line: String, with text: String) async {
        let end = after
        if !end.isEmpty {
            proxy.adjustTextPosition(byCharacterOffset: end.utf16.count)
            await settle()
        }
        for _ in 0..<line.count { proxy.deleteBackward() }
        // An Arabic mark can take a delete of its own, which leaves a few letters. Only what is still
        // the start of this same line is deleted, never the line above.
        for _ in 0..<12 {
            await settle(40)
            let left = before
            if left.isEmpty { break }
            if left.count < line.count, line.hasPrefix(left) {
                for _ in 0..<left.count { proxy.deleteBackward() }
            }
        }
        proxy.insertText(text)
        await settle(60)
    }

    /// The last place `word` stands on its own in `text`.
    static func find(_ word: String, in text: String) -> Range<String.Index>? {
        func isPart(_ c: Character) -> Bool { c.isLetter || c.isNumber }
        var end = text.endIndex
        while let r = text.range(of: word, options: .backwards, range: text.startIndex..<end) {
            let free = (r.lowerBound == text.startIndex || !isPart(text[text.index(before: r.lowerBound)]))
                && (r.upperBound == text.endIndex || !isPart(text[r.upperBound]))
            if free { return r }
            end = r.lowerBound
        }
        return nil
    }

    /// Corrects one word before the cursor and leaves the cursor where it was.
    func swap(_ fix: Fix) async -> Bool {
        let line = before
        guard let r = Self.find(fix.wrong, in: line) else { return false }
        let rest = line[r.upperBound...].utf16.count
        if rest > 0 {
            proxy.adjustTextPosition(byCharacterOffset: -rest)
            await settle()
            guard before.hasSuffix(fix.wrong) else {
                proxy.adjustTextPosition(byCharacterOffset: rest)
                return false
            }
        }
        for _ in 0..<fix.wrong.count { proxy.deleteBackward() }
        proxy.insertText(fix.right)
        if rest > 0 {
            await settle()
            proxy.adjustTextPosition(byCharacterOffset: rest)
        }
        await settle()
        return true
    }
}
