import UIKit

/// Reads and rewrites the line being typed through the only door a keyboard has: `textDocumentProxy`.
/// The app on the other side answers a little late, so every step gives it a moment and then checks.
@MainActor
final class Editor {
    private unowned let host: UIInputViewController
    init(_ host: UIInputViewController) { self.host = host }

    private var proxy: UITextDocumentProxy { host.textDocumentProxy }

    private func settle(_ ms: UInt64 = 45) async { try? await Task.sleep(nanoseconds: ms * 1_000_000) }

    /// Waits until the app shows what is expected of it, for three seconds unless told otherwise.
    private func wait(_ ms: Int = 3000, _ ready: () -> Bool) async -> Bool {
        for _ in 0..<(ms / 20) {
            if ready() { return true }
            await settle(20)
        }
        return false
    }

    private var rawBefore: String { proxy.documentContextBeforeInput ?? "" }
    private var rawAfter: String { proxy.documentContextAfterInput ?? "" }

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
        var line = ""
        var moved = 0
        var sure = true
        for _ in 0..<60 {
            let chunk = rawBefore
            if chunk.isEmpty {
                // The start of the text, or only a moment's silence; and iOS may keep silent about a last few letters.
                // One step more tells: at the start the cursor stays where it is.
                if await wait(300, { !rawBefore.isEmpty }) { continue }
                let there = rawAfter
                proxy.adjustTextPosition(byCharacterOffset: -1)
                guard await wait(400, { rawAfter != there }), let c = rawAfter.first else { break }
                line = String(c) + line
                moved += 1
                continue
            }
            let (part, broke) = tail(chunk)
            line = part + line
            if broke { break }
            let passed = String(chunk.prefix(20))
            proxy.adjustTextPosition(byCharacterOffset: -chunk.utf16.count)
            moved += chunk.utf16.count
            sure = await wait { rawAfter.hasPrefix(passed) && rawBefore != chunk }
            guard sure else { break }
        }
        // Back the same way: one long jump may stop halfway.
        while moved > 0 {
            let ahead = rawAfter as NSString
            let step = min(moved, ahead.length)
            guard step > 0 else { return nil }
            let passed = String((ahead.substring(to: step)).suffix(20)), old = rawBefore
            proxy.adjustTextPosition(byCharacterOffset: step)
            moved -= step
            guard await wait(3000, { rawBefore != old && rawBefore.hasSuffix(passed) }) else { return nil }
        }
        return sure ? line + end : nil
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
