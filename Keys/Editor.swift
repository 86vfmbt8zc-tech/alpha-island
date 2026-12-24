import UIKit

/// Reads and rewrites the line being typed through the only door a keyboard has: `textDocumentProxy`.
/// Every step leaves the host app a moment to catch up, otherwise it reports stale text.
@MainActor
final class Editor {
    private unowned let host: UIInputViewController
    init(_ host: UIInputViewController) { self.host = host }

    private var proxy: UITextDocumentProxy { host.textDocumentProxy }

    private func settle(_ ms: UInt64 = 45) async { try? await Task.sleep(nanoseconds: ms * 1_000_000) }

    private func tail(_ s: String) -> (String, Bool) {
        guard let n = s.lastIndex(of: "\n") else { return (s, false) }
        return (String(s[s.index(after: n)...]), true)
    }

    /// The part of the line before the cursor, as the app reports it right now.
    var before: String { tail(proxy.documentContextBeforeInput ?? "").0 }
    var after: String { String((proxy.documentContextAfterInput ?? "").prefix { $0 != "\n" }) }

    /// The whole line, even when the app only shows the keyboard its last few sentences.
    func wholeLine() async -> String {
        var line = before
        let end = after
        let hitBreak = tail(proxy.documentContextBeforeInput ?? "").1
        if !hitBreak, line.utf16.count > 100 {
            var moved = 0
            for _ in 0..<12 {
                let step = (proxy.documentContextBeforeInput ?? "").utf16.count
                guard step > 0 else { break }
                proxy.adjustTextPosition(byCharacterOffset: -step)
                moved += step
                await settle()
                let (more, stop) = tail(proxy.documentContextBeforeInput ?? "")
                line = more + line
                if stop || more.isEmpty { break }
            }
            proxy.adjustTextPosition(byCharacterOffset: moved)
            await settle()
        }
        return line + end
    }

    /// Replaces the line with `text`. The line must be the one `wholeLine` returned.
    func replaceLine(_ line: String, with text: String) async {
        let end = after
        if !end.isEmpty {
            proxy.adjustTextPosition(byCharacterOffset: end.utf16.count)
            await settle()
        }
        var left = line.count
        for _ in 0..<6 {
            for _ in 0..<left { proxy.deleteBackward() }
            await settle(60)
            left = before.count          // a mark on a letter can take a delete of its own
            if left == 0 { break }
        }
        proxy.insertText(text)
        await settle(60)
    }

    /// Swaps one word before the cursor, leaving the cursor where it was.
    func swap(_ fix: Fix) async -> Bool {
        let line = before
        guard let r = line.range(of: fix.wrong, options: .backwards) else { return false }
        let rest = line[r.upperBound...].utf16.count
        if rest > 0 {
            proxy.adjustTextPosition(byCharacterOffset: -rest)
            await settle()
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
