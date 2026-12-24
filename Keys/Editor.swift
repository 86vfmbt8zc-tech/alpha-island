import UIKit

/// Reads and rewrites the line being typed through the only door a keyboard has: `textDocumentProxy`.
/// The app on the other side answers a little late, so every step gives it a moment and then checks.
@MainActor
final class Editor {
    private unowned let host: UIInputViewController
    init(_ host: UIInputViewController) { self.host = host }

    private var proxy: UITextDocumentProxy { host.textDocumentProxy }

    private func settle(_ ms: UInt64 = 45) async { try? await Task.sleep(nanoseconds: ms * 1_000_000) }

    /// Waits until the app reports a text other than `old`, for half a second at most. Right after a change it
    /// reports no text at all for a moment, so «nothing» counts only when it lasts.
    private func change(from old: String) async {
        var empty = 0
        for _ in 0..<25 {
            await settle(20)
            let now = proxy.documentContextBeforeInput ?? ""
            empty = now.isEmpty ? empty + 1 : 0
            if now != old, !now.isEmpty || empty > 12 { return await settle(10) }
        }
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
    /// read by walking the cursor back and then returning it.
    func wholeLine() async -> String {
        let first = tail(proxy.documentContextBeforeInput ?? "")
        let end = after
        guard !first.broke, first.line.utf16.count > 100 else { return first.line + end }
        var line = first.line
        var moved = 0
        for _ in 0..<40 {
            let old = proxy.documentContextBeforeInput ?? ""
            let step = old.utf16.count
            guard step > 0 else { break }
            proxy.adjustTextPosition(byCharacterOffset: -step)
            moved += step
            await change(from: old)
            let more = tail(proxy.documentContextBeforeInput ?? "")
            line = more.line + line
            if more.broke || more.line.isEmpty { break }
        }
        let old = proxy.documentContextBeforeInput ?? ""
        proxy.adjustTextPosition(byCharacterOffset: moved)
        await change(from: old)
        return line + end
    }

    /// Deletes everything before the cursor back to `mark` and `mark` itself, and never past the line it is on.
    func erase(backTo mark: String) async {
        for _ in 0..<200 {
            let all = proxy.documentContextBeforeInput ?? ""
            let (line, broke) = tail(all)
            guard !line.isEmpty else { return }
            let start = line.range(of: mark, options: .backwards)?.lowerBound
            for _ in 0..<line.distance(from: start ?? line.startIndex, to: line.endIndex) { proxy.deleteBackward() }
            await change(from: all)
            if start != nil || broke { return }
        }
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
