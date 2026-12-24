import SwiftUI

/// What something means, and the conversation about it. The same in the app, in the share sheet and in iOS's own translation sheet.
struct ResultView: View {
    @Bindable var session: Session
    /// Set where the selected text can be replaced.
    var replace: ((String) -> Void)?
    /// The app can record; its extensions cannot.
    var canRecord = false

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch session.stage {
                    case .thinking: Thinking(picture: session.input.picture)
                    case .needsKey: KeyCard { Task { await session.start() } }
                    case .failed(let why): Failed(why: why) { Task { await session.start() } }
                    case .ready:
                        if let m = session.meaning, !m.isArabic { MeaningView(meaning: m, picture: session.input.picture, replace: replace) }
                        ForEach(session.turns) { t in
                            TurnView(turn: t, waiting: session.waiting == t.id, replace: replace).id(t.id)
                        }
                        if let t = session.trouble { Label(t, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(.secondary) }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: session.turns.last) { _, t in
                if let t, session.meaning?.isArabic != true { withAnimation(.smooth(duration: 0.35)) { reader.scrollTo(t.id, anchor: .top) } }
            }
        }
        .background(Look.page)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if session.stage == .ready { Composer(session: session, canRecord: canRecord) }
        }
        .task { await session.start() }
        .arabic()
    }
}

private struct MeaningView: View {
    let meaning: Meaning
    let picture: Data?
    let replace: ((String) -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Label(meaning.title, systemImage: meaning.symbol)
                    .labelStyle(TitleLabel())
                    .accessibilityAddTraits(.isHeader)
                if !meaning.about.isEmpty { Text(meaning.about).font(.body).lineSpacing(5).foregroundStyle(.primary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let picture, let i = UIImage(data: picture) {
                Image(uiImage: i).resizable().scaledToFill()
                    .frame(width: 68, height: 88).clipShape(.rect(cornerRadius: 10, style: .continuous))
                    .accessibilityLabel("الصورة")
            }
        }
        .padding(.vertical, 4)

        if !meaning.warning.isEmpty { Note(text: meaning.warning, symbol: "exclamationmark.triangle.fill", color: .orange) }
        if !meaning.todo.isEmpty { Note(text: meaning.todo, symbol: "arrow.turn.down.left", color: Look.tint) }

        if !meaning.facts.isEmpty {
            VStack(spacing: 0) {
                ForEach(meaning.facts, id: \.self) { f in
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        Text(f.label).foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Text(f.value).fontWeight(.semibold).multilineTextAlignment(.trailing).textSelection(.enabled)
                    }
                    .font(.callout)
                    .padding(.vertical, 11)
                    if f != meaning.facts.last { Divider() }
                }
            }
            .padding(.horizontal, 16)
            .background(Look.card, in: .rect(cornerRadius: 18, style: .continuous))
        }

        if !meaning.text.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(meaning.text).font(.body).lineSpacing(7).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 4) {
                    CopyButton(text: meaning.text)
                    SpeakButton(text: meaning.text, code: "ar-SA")
                    if let replace {
                        Spacer()
                        Button("استبدل النص") { replace(meaning.text) }.buttonStyle(.borderedProminent).foregroundStyle(Look.onTint)
                    }
                }
            }
            .padding(16)
            .background(Look.card, in: .rect(cornerRadius: 18, style: .continuous))
        }
    }
}

private struct TitleLabel: LabelStyle {
    func makeBody(configuration c: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            c.icon.font(.title3.weight(.semibold)).foregroundStyle(Look.tint)
            c.title.font(Look.title(27, .title2)).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct Note: View {
    let text: String, symbol: String, color: Color
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(text).fontWeight(.medium).lineSpacing(4)
        }
        .font(.callout)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.13), in: .rect(cornerRadius: 16, style: .continuous))
    }
}

private struct TurnView: View {
    let turn: Turn
    let waiting: Bool
    let replace: ((String) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(turn.mine)
                .font(.callout)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(Look.tint.opacity(0.14), in: .rect(cornerRadius: 16, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .leading)
            if waiting {
                HStack(spacing: 8) { ProgressView(); Text(turn.out == nil ? "يبحث لك عن الجواب" : "يكتب ردك") }.font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 4)
            } else if let out = turn.out {
                VStack(alignment: .leading, spacing: 12) {
                    // First what it says, then the words themselves, which are only for the other side.
                    Text(turn.arabic).font(.body).lineSpacing(6)
                    Text(out).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                        .environment(\.layoutDirection, .leftToRight).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12).background(Look.page, in: .rect(cornerRadius: 12, style: .continuous))
                    HStack(spacing: 4) {
                        CopyButton(text: out)
                        SpeakButton(text: out, code: turn.code)
                        ShareLink(item: out) { Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44) }.accessibilityLabel("مشاركة")
                        if let replace {
                            Spacer()
                            Button("استبدل النص") { replace(out) }.buttonStyle(.borderedProminent).foregroundStyle(Look.onTint)
                        }
                    }
                }
                .padding(16)
                .background(Look.card, in: .rect(cornerRadius: 18, style: .continuous))
            } else {
                Text(turn.arabic).font(.body).lineSpacing(6).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            }
        }
        .padding(.top, 6)
    }
}

private struct CopyButton: View {
    let text: String
    @State private var done = 0
    @State private var shown = false
    var body: some View {
        Button {
            UIPasteboard.general.string = text
            done += 1
            shown = true
            Task { try? await Task.sleep(for: .seconds(1.6)); shown = false }
        } label: {
            Label(shown ? "نُسخ" : "نسخ", systemImage: shown ? "checkmark" : "square.on.square").contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.bordered).buttonBorderShape(.capsule)
        .sensoryFeedback(.success, trigger: done)
    }
}

private struct SpeakButton: View {
    let text: String, code: String
    private var on: Bool { Speaker.shared.saying == text }
    var body: some View {
        Button { Speaker.shared.toggle(text, code) } label: {
            Image(systemName: on ? "stop.fill" : "speaker.wave.2").contentTransition(.symbolEffect(.replace)).frame(width: 44, height: 44)
        }
        .accessibilityLabel(on ? "أوقف" : "استمع")
    }
}

private struct Thinking: View {
    let picture: Data?
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let picture, let i = UIImage(data: picture) {
                Image(uiImage: i).resizable().scaledToFit().frame(maxHeight: 300).clipShape(.rect(cornerRadius: 18, style: .continuous)).frame(maxWidth: .infinity)
            }
            HStack(spacing: 10) { ProgressView(); Text(picture == nil ? "يقرأ النص" : "ينظر في الصورة").foregroundStyle(.secondary) }
            VStack(alignment: .leading, spacing: 11) {
                ForEach([0.9, 1, 0.94, 0.55], id: \.self) { w in
                    Capsule().fill(.quaternary).frame(height: 13).scaleEffect(x: w, anchor: .leading)
                }
            }
            .opacity(on ? 0.45 : 1)
            .animation(still ? nil : .easeInOut(duration: 0.9).repeatForever(), value: on)
            .onAppear { on = true }
            .accessibilityHidden(true)
        }
        .padding(.top, 8)
    }
}

private struct Failed: View {
    let why: String
    let again: () -> Void
    var body: some View {
        ContentUnavailableView {
            Label(why, systemImage: "wifi.exclamationmark")
        } actions: {
            Button("أعد المحاولة", action: again).buttonStyle(.borderedProminent).foregroundStyle(Look.onTint)
        }
        .padding(.top, 40)
    }
}

/// Asks for the key wherever it is missing. An extension may need it once of its own.
struct KeyCard: View {
    let done: () -> Void
    @State private var text = ""
    @State private var wrong: String?
    @State private var trying = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("مفتاح الذكاء الاصطناعي", systemImage: "key").font(.headline)
            Text("المفتاح نفسه الذي تستعمله لوحة ألفا. يُحفظ في هاتفك فقط.").font(.subheadline).foregroundStyle(.secondary)
            HStack {
                SecureField("الصق المفتاح هنا", text: $text).textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier("key")
                PasteButton(payloadType: String.self) { s in if let t = s.first { text = t; use() } }.labelStyle(.iconOnly).buttonBorderShape(.capsule)
            }
            .padding(.leading, 14).padding(.vertical, 6).padding(.trailing, 6)
            .background(Look.page, in: .rect(cornerRadius: 14, style: .continuous))
            if let wrong { Text(wrong).font(.footnote).foregroundStyle(.red) }
            HStack {
                Button(trying ? "يجرّب المفتاح" : "حفظ") { use() }.buttonStyle(.borderedProminent).foregroundStyle(Look.onTint).disabled(text.isEmpty || trying)
                Spacer()
                Link("احصل على مفتاح مجاني", destination: URL(string: "https://aistudio.google.com/apikey")!).font(.subheadline)
            }
        }
        .padding(16)
        .background(Look.card, in: .rect(cornerRadius: 18, style: .continuous))
    }

    private func use() {
        guard let k = Key.find(in: text) else { wrong = "هذا ليس مفتاحًا"; return }
        trying = true
        wrong = nil
        Task {
            let why = await Brain.tryKey(k)
            trying = false
            // No connection says nothing about the key.
            guard why != AIError.badKey.arabic else { wrong = why; return }
            Key.write(k)
            text = ""
            done()
        }
    }
}
