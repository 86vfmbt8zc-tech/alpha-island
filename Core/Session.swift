import SwiftUI

/// One thing that was handed over, with everything said about it.
@MainActor @Observable
final class Session: Identifiable, Hashable {
    enum Stage: Equatable { case thinking, ready, failed(String), needsKey }

    let id: UUID
    let date: Date
    let input: Input
    private(set) var stage: Stage
    private(set) var meaning: Meaning?
    private(set) var turns: [Turn] = []
    /// The turn being answered.
    private(set) var waiting: UUID?
    private(set) var trouble: String?
    /// For Arabic, which has to go into some language: the last one used.
    var tongue = Tongue.last
    @ObservationIgnored var onChange: ((Session) -> Void)?

    init(_ input: Input) {
        id = UUID()
        date = Date()
        self.input = input
        stage = .thinking
    }

    init(id: UUID, date: Date, input: Input, meaning: Meaning, turns: [Turn]) {
        self.id = id
        self.date = date
        self.input = input
        self.meaning = meaning
        self.turns = turns
        stage = .ready
    }

    nonisolated static func == (a: Session, b: Session) -> Bool { a.id == b.id }
    nonisolated func hash(into h: inout Hasher) { h.combine(id) }

    func start() async {
        guard meaning == nil else { return }
        if Key.read().isEmpty { stage = .needsKey; return }
        stage = .thinking
        do {
            let m = try await Brain.understand(input)
            meaning = m
            stage = .ready
            onChange?(self)
            // Arabic needs no explaining: whoever wrote it wants it said in another language.
            if m.isArabic { await say(m.text.isEmpty ? input.text ?? "" : m.text) }
        } catch is CancellationError {
        } catch AIError.badKey {
            stage = .needsKey
        } catch {
            stage = .failed((error as? AIError)?.arabic ?? AIError.offline.arabic)
        }
    }

    func ask(_ question: String) async {
        guard let meaning, waiting == nil else { return }
        await take(Turn(mine: question)) { t in t.arabic = try await Brain.answer(question, self.input, meaning, self.turns.dropLast()) }
    }

    func say(_ wish: String) async {
        guard let m = meaning, waiting == nil, !wish.isEmpty else { return }
        let known = !m.isArabic && !m.language.isEmpty
        let language = known ? m.language : tongue.english, code = known ? m.code : tongue.code
        await take(Turn(mine: wish, out: "", code: code)) { t in (t.out, t.arabic) = try await Brain.say(wish, in: language, about: m) }
    }

    private func take(_ turn: Turn, _ work: (inout Turn) async throws -> Void) async {
        var t = turn
        trouble = nil
        turns.append(t)
        waiting = t.id
        defer { waiting = nil }
        do {
            try await work(&t)
            if let i = turns.firstIndex(where: { $0.id == t.id }) { turns[i] = t }
            onChange?(self)
        } catch {
            turns.removeAll { $0.id == t.id }
            if !(error is CancellationError) { trouble = (error as? AIError)?.arabic ?? AIError.offline.arabic }
        }
    }
}
