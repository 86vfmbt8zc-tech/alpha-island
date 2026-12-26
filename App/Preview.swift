import SwiftUI
import UIKit

/// The keyboard's own view inside the app, on the backdrop the system gives it, with everything there is to choose from above it.
struct PreviewScreen: View {
    @Binding var theme: String
    @Binding var sound: String
    @Binding var loud: Int
    @State private var dark = false
    @State private var text = ""

    var body: some View {
        VStack(spacing: 0) {
            Text(text.isEmpty ? "اكتب من اللوحة" : text)
                .font(.title3)
                .lineLimit(1)
                .truncationMode(.head)
                .foregroundStyle(text.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    title("الشكل")
                    looks
                    title("الصوت")
                    sounds
                    title("الألوان")
                    colours
                }
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            keyboard
        }
        .ignoresSafeArea(edges: .bottom)
        .background(Color(.systemBackground))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(dark ? "فاتح" : "داكن") { dark.toggle() } } }
        .navigationTitle("الشكل والصوت")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(dark ? .dark : .light)
        .onAppear { Clicker.shared.load(sound, loud: loud) }
        .onDisappear { Clicker.shared.load("", loud: loud) }
        .onChange(of: sound) { hear() }
        .onChange(of: loud) { hear() }
    }

    private func hear() {
        Clicker.shared.load(sound, loud: loud) {
            Clicker.shared.play(.letter("ا"), down: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { MainActor.assumeIsolated { Clicker.shared.play(.letter("ا"), down: false) } }
        }
    }

    private func title(_ s: String) -> some View { Text(s).font(.headline).padding(.horizontal, 16) }

    private var looks: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(Theme.looks) { t in
                    Button { theme = t.id } label: {
                        VStack(spacing: 6) {
                            if let i = Skin.thumb(t.id) {
                                Image(uiImage: i).resizable().aspectRatio(1.38, contentMode: .fill)
                                    .frame(width: 138, height: 100)
                                    .clipShape(.rect(cornerRadius: 12, style: .continuous))
                                    .overlay { if t.id == theme { RoundedRectangle(cornerRadius: 15, style: .continuous).inset(by: -4).stroke(.primary, lineWidth: 2) } }
                            }
                            Text(t.name).font(.footnote.weight(t.id == theme ? .semibold : .regular)).foregroundStyle(t.id == theme ? .primary : .secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("theme.\(t.id)")
                    .accessibilityAddTraits(t.id == theme ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
        }
        .scrollIndicators(.hidden)
    }

    private var sounds: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(Click.all) { s in
                    Button { sound = s.id } label: {
                        Text(s.name)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(s.id == sound ? Color(.systemBackground) : .primary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(s.id == sound ? Color.primary : Color(.secondarySystemBackground), in: .rect(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("sound.\(s.id.isEmpty ? "apple" : s.id)")
                    .accessibilityAddTraits(s.id == sound ? .isSelected : [])
                }
            }
            if !sound.isEmpty {
                Picker("قوة الصوت", selection: $loud) {
                    ForEach(Click.levels.indices, id: \.self) { Text(Click.levels[$0]).tag($0) }
                }
                .pickerStyle(.segmented)
            }
        }
        .padding(.horizontal, 16)
    }

    private var colours: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
            ForEach(Theme.all) { t in
                Button { theme = t.id } label: {
                    Text(t.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(t.key == nil ? .primary : Self.colour(t.ink))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(t.key.map(Self.colour) ?? Color(.secondarySystemBackground), in: .rect(cornerRadius: 12, style: .continuous))
                        .overlay { if t.id == theme { RoundedRectangle(cornerRadius: 15, style: .continuous).inset(by: -4).stroke(.primary, lineWidth: 2) } }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("theme.\(t.id)")
                .accessibilityAddTraits(t.id == theme ? .isSelected : [])
            }
        }
        .padding(.horizontal, 16)
    }

    private var keyboard: some View {
        VStack(spacing: 0) {
            Board(dark: dark, theme: theme, text: $text)
                .frame(height: Metrics.total(UIScreen.main.bounds.width))
                .padding(.top, 16)
            HStack {
                Image(systemName: "globe").font(.system(size: 25.5))
                Spacer()
            }
            .environment(\.layoutDirection, .leftToRight)
            .padding(.horizontal, 28.5)
            .padding(.top, 21)
            .frame(height: 75, alignment: .top)
        }
        .background(Color(Palette.backdrop), in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous))
    }

    private static func colour(_ c: [Double]) -> Color { Color(red: c[0], green: c[1], blue: c[2]) }

    private struct Board: UIViewRepresentable {
        var dark: Bool
        var theme: String
        @Binding var text: String

        func makeUIView(context: Context) -> KeyboardView {
            Palette.theme = .named(theme)
            let v = KeyboardView()
            var tongue = Tongue.german, on = true
            func label() {
                v.strip.setLang(tongue.name, on: on)
            }
            label()
            v.keys.easternDigits = NumberFormatter().string(from: 3) != "3"
            v.strip.onScript = {
                v.keys.script = v.keys.script.other
                v.strip.setScript(v.keys.script)
            }
            v.strip.onLive = { on.toggle(); label() }
            v.strip.onLang = {
                let first = Tongue.allCases.prefix(6)
                tongue = first[((first.firstIndex(of: tongue) ?? 0) + 1) % first.count]
                label()
            }
            v.accessibilityIdentifier = "preview"
            v.act = { a in
                switch a {
                case .insert(let s): text += s
                case .takeBack: text = String(text.dropLast())
                case .space: text += " "
                case .delete, .deleteWord: if !text.isEmpty { text.removeLast() }
                default: break
                }
            }
            return v
        }

        func updateUIView(_ v: KeyboardView, context: Context) {
            v.overrideUserInterfaceStyle = dark ? .dark : .light
            guard Palette.theme.id != theme else { return }
            Palette.theme = .named(theme)
            v.recolour()
        }
    }
}
