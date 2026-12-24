import SwiftUI

/// What was explained before, on this phone only.
@MainActor @Observable
final class History {
    private struct Saved: Codable {
        var id: UUID, date: Date, kind: String, text: String?, meaning: Meaning, turns: [Turn]
    }

    private(set) var all: [Session] = []
    private static let most = 60
    private let folder = URL.applicationSupportDirectory.appendingPathComponent("history", isDirectory: true)
    private var index: URL { folder.appendingPathComponent("index.json") }

    init() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let d = try? Data(contentsOf: index), let list = try? JSONDecoder().decode([Saved].self, from: d) else { return }
        all = list.compactMap { s in
            let input: Input
            switch s.kind {
            case "text": input = .text(s.text ?? "")
            default:
                // Read only when it is opened would be better, but sixty small pictures are nothing for an app.
                guard let data = try? Data(contentsOf: file(s.id)) else { return nil }
                input = s.kind == "image" ? .image(data) : s.kind == "pdf" ? .pdf(data) : .audio(data)
            }
            let x = Session(id: s.id, date: s.date, input: input, meaning: s.meaning, turns: s.turns)
            x.onChange = { [weak self] _ in self?.save() }
            return x
        }
    }

    func open(_ input: Input) -> Session {
        let s = Session(input)
        s.onChange = { [weak self] s in self?.keep(s) }
        return s
    }

    private func keep(_ s: Session) {
        if !all.contains(s) {
            if let m = s.input.media { try? m.data.write(to: file(s.id), options: [.atomic, .completeFileProtection]) }
            all.insert(s, at: 0)
            for old in all.dropFirst(Self.most) { remove(old) }
        }
        save()
    }

    func remove(_ s: Session) {
        all.removeAll { $0 == s }
        try? FileManager.default.removeItem(at: file(s.id))
        save()
    }

    func clear() { for s in all { remove(s) } }

    private func file(_ id: UUID) -> URL { folder.appendingPathComponent(id.uuidString) }

    private func save() {
        let list = all.compactMap { s -> Saved? in
            guard let m = s.meaning else { return nil }
            let kind = switch s.input { case .text: "text"; case .image: "image"; case .pdf: "pdf"; case .audio: "audio" }
            return Saved(id: s.id, date: s.date, kind: kind, text: s.input.text, meaning: m, turns: s.turns)
        }
        if let d = try? JSONEncoder().encode(list) { try? d.write(to: index, options: [.atomic, .completeFileProtection]) }
    }
}
