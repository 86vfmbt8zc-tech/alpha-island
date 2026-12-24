import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// One question, «ماذا أمامك؟», and every way to answer it.
struct Home: View {
    @State private var history = History()
    @State private var path: [Session] = []
    @State private var text = ""
    @State private var photo: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showFiles = false
    @State private var showSettings = false
    @State private var recorder = Recorder()
    @State private var trouble: String?
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if Key.read().isEmpty { KeyCard { trouble = nil } }
                    camera
                    ways
                    writing
                    if let trouble { Label(trouble, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(.secondary) }
                    if !history.all.isEmpty { before }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Look.page)
            .navigationTitle("ترجمان")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("الإعدادات", systemImage: "gearshape") { showSettings = true } }
            }
            .navigationDestination(for: Session.self) { s in
                ResultView(session: s, canRecord: true).navigationBarTitleDisplayMode(.inline)
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            Camera { d in
                showCamera = false
                if let d, let i = Intake.read(d, .jpeg) { open(i) }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showSettings) { SettingsView(history: history) }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.pdf, .image, .plainText]) { r in
            guard let u = try? r.get(), u.startAccessingSecurityScopedResource() else { return }
            defer { u.stopAccessingSecurityScopedResource() }
            let type = UTType(filenameExtension: u.pathExtension) ?? .data
            if let d = try? Data(contentsOf: u), let i = Intake.read(d, type) { open(i) } else { trouble = "لا أستطيع قراءة هذا الملف" }
        }
        .onChange(of: photo) { _, p in
            guard let p else { return }
            photo = nil
            Task {
                if let d = try? await p.loadTransferable(type: Data.self), let i = Intake.read(d, .image) { open(i) } else { trouble = "لا أستطيع فتح هذه الصورة" }
            }
        }
        .onChange(of: Inbox.shared.input, initial: true) { _, i in
            guard let i else { return }
            Inbox.shared.input = nil
            open(i)
        }
        .onOpenURL { u in
            guard u.host() == "clipboard" else { return }
            showSettings = false
            // Reading may wait for iOS's question, so not on the main thread.
            Task.detached {
                let board = UIPasteboard.general
                let found = board.image?.jpegData(compressionQuality: 0.9).flatMap { Intake.read($0, .jpeg) } ?? board.string.map(Input.text)
                await MainActor.run { if let found { open(found) } else { trouble = "اضغط «السماح باللصق» لأرى ما على الشاشة" } }
            }
        }
        .arabic()
        #if targetEnvironment(simulator)
        .onAppear {
            let e = ProcessInfo.processInfo.environment
            if let k = e["TJ_KEY"] { Key.write(k) }
            if let f = e["TJ_IMAGE"], path.isEmpty, let d = FileManager.default.contents(atPath: f), let i = Intake.read(d, .png) { open(i) }
        }
        #endif
    }

    private func open(_ i: Input) {
        trouble = nil
        typing = false
        path = [history.open(i)]
    }

    private var camera: some View {
        Button { if Camera.exists { showCamera = true } else { trouble = "لا توجد كاميرا في هذا الجهاز" } } label: {
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ماذا أمامك؟").font(Look.title(30, .title)).foregroundStyle(Look.gilt)
                    Text("صوّره، وأقول لك ما هو وما معناه").font(.callout).foregroundStyle(.white.opacity(0.82)).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "camera.fill").font(.system(size: 30)).foregroundStyle(Look.royal)
                    .frame(width: 74, height: 74).background(Look.gilt, in: .circle)
            }
            .padding(.horizontal, 22).padding(.vertical, 30)
            .background(Look.royal, in: .rect(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(Pressed())
        .accessibilityIdentifier("camera")
    }

    private var ways: some View {
        HStack(alignment: .top, spacing: 0) {
            PhotosPicker(selection: $photo, matching: .images) { Way(name: "صورة", symbol: "photo") }
            Button { showFiles = true } label: { Way(name: "ملف", symbol: "doc") }
            Button { Task { await listen() } } label: {
                Way(name: recorder.isOn ? "أوقف" : "اسمع", symbol: recorder.isOn ? "stop.fill" : "waveform", on: recorder.isOn)
            }
            .accessibilityHint("يسمع كلام من أمامك ويشرحه")
            VStack(spacing: 8) {
                // The system's own button: it needs no permission.
                PasteButton(supportedContentTypes: [.image, .pdf, .plainText]) { p in
                    Task { if let i = await Intake.read(p) { open(i) } else { trouble = "لا يوجد في الحافظة ما أشرحه" } }
                }
                .labelStyle(.iconOnly).buttonBorderShape(.circle).controlSize(.large).frame(width: 60, height: 60)
                Text("لصق").font(.footnote)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(Pressed())
    }

    private var writing: some View {
        HStack(alignment: .bottom, spacing: 6) {
            TextField("أو اكتب هنا", text: $text, axis: .vertical).lineLimit(1...6).focused($typing).padding(.vertical, 13).accessibilityIdentifier("text")
            if text.contains(where: { !$0.isWhitespace }) {
                Button { let t = text; text = ""; open(.text(t)) } label: {
                    Image(systemName: "arrow.up").font(.body.weight(.bold)).foregroundStyle(Look.onTint).frame(width: 34, height: 34).background(Look.tint, in: .circle).frame(width: 46, height: 48)
                }
                .accessibilityLabel("اشرح").accessibilityIdentifier("go")
            }
        }
        .padding(.leading, 16).padding(.trailing, 2)
        .background(Look.card, in: .rect(cornerRadius: 18, style: .continuous))
    }

    private var before: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("السابق").font(.headline).padding(.top, 8)
            LazyVStack(spacing: 0) {
                ForEach(history.all) { s in
                    Button { path = [s] } label: { Row(session: s) }
                        .buttonStyle(Pressed())
                        .contextMenu { Button("حذف", systemImage: "trash", role: .destructive) { withAnimation { history.remove(s) } } }
                    if s != history.all.last { Divider().padding(.leading, 70) }
                }
            }
            .background(Look.card, in: .rect(cornerRadius: 18, style: .continuous))
        }
    }

    private func listen() async {
        trouble = nil
        guard recorder.isOn else {
            if await !recorder.start() { trouble = "اسمح بالميكروفون من الإعدادات" }
            return
        }
        if let wav = recorder.stop() { open(.audio(wav)) }
    }
}

private struct Way: View {
    let name: String, symbol: String
    var on = false
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.title3.weight(.medium)).foregroundStyle(on ? .white : Look.tint)
                .frame(width: 60, height: 60).background(on ? AnyShapeStyle(.red) : AnyShapeStyle(Look.card), in: .circle)
            Text(name).font(.footnote).foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct Row: View {
    let session: Session
    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let d = session.input.picture, let i = UIImage(data: d)?.preparingThumbnail(of: CGSize(width: 120, height: 120)) {
                    Image(uiImage: i).resizable().scaledToFill()
                } else {
                    Image(systemName: session.meaning?.symbol ?? "text.alignright").foregroundStyle(Look.tint).frame(maxWidth: .infinity, maxHeight: .infinity).background(Look.page)
                }
            }
            .frame(width: 42, height: 42).clipShape(.rect(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.medium)).lineLimit(1)
                Text(session.date, format: .relative(presentation: .named)).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .contentShape(.rect)
    }

    private var title: String {
        guard let m = session.meaning else { return "" }
        return m.title.isEmpty ? String((m.isArabic ? session.turns.first?.mine ?? m.text : m.text).prefix(60)) : m.title
    }
}

/// Answers a touch at once, without moving anything around it.
private struct Pressed: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.scaleEffect(c.isPressed ? 0.97 : 1).opacity(c.isPressed ? 0.85 : 1).animation(.spring(duration: 0.25, bounce: 0), value: c.isPressed)
    }
}
