import SwiftUI

/// The bar at the bottom: a question about it, or a reply to it.
struct Composer: View {
    @Bindable var session: Session
    let canRecord: Bool

    enum Mode: Hashable { case ask, reply }
    @State private var mode = Mode.ask
    @State private var text = ""
    @State private var recorder = Recorder()
    @State private var hearing = false
    @State private var note: String?
    @FocusState private var typing: Bool

    private var arabicOnly: Bool { session.meaning?.isArabic == true }
    private var ideas: [String] {
        guard let m = session.meaning, !arabicOnly, session.waiting == nil else { return [] }
        let used = Set(session.turns.map(\.mine))
        return (mode == .ask ? m.questions : m.replies).filter { !used.contains($0) }
    }

    var body: some View {
        VStack(spacing: 10) {
            if arabicOnly {
                Menu {
                    Picker("اللغة", selection: $session.tongue) { ForEach(Tongue.all) { Text($0.name).tag($0) } }
                } label: {
                    Label("إلى \(session.tongue.name)", systemImage: "chevron.up.chevron.down").font(.subheadline.weight(.medium)).frame(minHeight: 34)
                }
                .buttonStyle(.bordered).buttonBorderShape(.capsule)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .onChange(of: session.tongue) { _, t in
                    Tongue.last = t
                    if let last = session.turns.last { Task { await session.say(last.mine) } }
                }
            } else {
                Picker("", selection: $mode) {
                    Text("اسأل عنه").tag(Mode.ask)
                    Text("رد عليه").tag(Mode.reply)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                if !ideas.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(ideas, id: \.self) { i in
                                Button(i) { send(i) }.font(.subheadline).buttonStyle(.bordered).buttonBorderShape(.capsule)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                if recorder.isOn {
                    HStack(spacing: 10) {
                        Image(systemName: "waveform", variableValue: Double(recorder.level)).foregroundStyle(.red)
                        Text("يسمعك")
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                } else {
                    TextField(note ?? (hearing ? "يكتب ما قلته" : mode == .ask && !arabicOnly ? "اكتب سؤالك" : "اكتب ما تريد قوله"), text: $text, axis: .vertical)
                        .lineLimit(1...5).focused($typing).padding(.vertical, 11).accessibilityIdentifier("composer")
                }
                if canRecord, text.isEmpty {
                    Button { Task { await record() } } label: { Image(systemName: recorder.isOn ? "stop.fill" : "mic").font(.body.weight(.semibold)).frame(width: 44, height: 44) }
                        .foregroundStyle(recorder.isOn ? .red : Look.tint).accessibilityLabel(recorder.isOn ? "أوقف التسجيل" : "تكلّم")
                } else {
                    Button { send(text) } label: { Image(systemName: "arrow.up").font(.body.weight(.bold)).foregroundStyle(Look.onTint).frame(width: 34, height: 34).background(Look.tint, in: .circle).frame(width: 44, height: 44) }
                        .disabled(blank || session.waiting != nil).opacity(blank ? 0.35 : 1).accessibilityLabel("إرسال").accessibilityIdentifier("send")
                }
            }
            .padding(.leading, 16).padding(.trailing, 2)
            .background(Look.card, in: .rect(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 12)
        }
        .padding(.top, 10).padding(.bottom, 8)
        .background(.bar)
    }

    private var blank: Bool { !text.contains { !$0.isWhitespace } }

    private func send(_ s: String) {
        let s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, session.waiting == nil else { return }
        text = ""
        typing = false
        Task { if mode == .ask, !arabicOnly { await session.ask(s) } else { await session.say(s) } }
    }

    private func record() async {
        note = nil
        guard recorder.isOn else {
            if await !recorder.start() { note = "اسمح بالميكروفون من الإعدادات" }
            return
        }
        guard let wav = recorder.stop() else { return }
        hearing = true
        defer { hearing = false }
        do {
            let said = try await Brain.transcribe(wav)
            if said.isEmpty { note = "لم أسمع شيئًا" } else { text = said }
        } catch { note = (error as? AIError)?.arabic }
    }
}
