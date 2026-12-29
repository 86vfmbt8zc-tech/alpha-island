import SwiftUI
import UIKit

/// The keyboard's own view inside the app, on the backdrop the system gives it, with everything there is to choose from above it.
struct PreviewScreen: View {
    @Binding var theme: String
    @Binding var shade: Int
    @Binding var sound: String
    @Binding var loud: Int
    @Binding var motion: String
    @Binding var touch: String
    @Binding var force: Int
    @State private var dark = false
    @State private var text = ""
    /// Which version of the looks is seen.
    private var night: Bool { (Shade(rawValue: shade) ?? .phone).isDark(phone: dark) }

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
                    Picker("فاتح أو داكن", selection: $shade) {
                        ForEach(Shade.allCases, id: \.rawValue) { Text($0.name).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    looks
                    title("الحركة")
                    moves
                    title("الصوت")
                    sounds
                    title("الاهتزاز")
                    touches
                    title("الألوان")
                    colours
                }
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            // The backdrop goes with the version that is worn, not with the app.
            keyboard.environment(\.colorScheme, night ? .dark : .light)
        }
        .ignoresSafeArea(edges: .bottom)
        .background(Color(.systemBackground))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(dark ? "عاين الفاتح" : "عاين الداكن") { dark.toggle() }.disabled(shade != Shade.phone.rawValue) } }
        #if DEBUG
        .overlay(alignment: .topLeading) {
            // For the tests: moves stand still, and this shows them a moment later.
            if Motion.still != nil {
                Button("لحظة") {
                    let s = Motion.still ?? 0
                    Motion.still = s < 80 ? 110 : s < 200 ? 330 : s < 400 ? 640 : s < 700 ? 1050 : 45
                }
                .accessibilityIdentifier("moment")
                .font(.caption)
                .padding(8)
            }
        }
        #endif
        .navigationTitle("الشكل والصوت والاهتزاز")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(dark ? .dark : .light)
        .onAppear { Clicker.shared.load(sound, loud: loud); Feel.shared.load(touch, force: force, sound: sound) }
        .onDisappear { Clicker.shared.load("", loud: loud); Feel.shared.load("", force: force, sound: sound) }
        .onChange(of: touch) { feel() }
        .onChange(of: force) { feel() }
        .onChange(of: sound) { hear() }
        .onChange(of: loud) { hear() }
    }

    private func feel() {
        Feel.shared.load(touch, force: force, sound: sound)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { MainActor.assumeIsolated { Feel.shared.hit(.letter) } }
    }

    private func hear() {
        Feel.shared.load(touch, force: force, sound: sound)
        Clicker.shared.load(sound, loud: loud) {
            Clicker.shared.play(.letter("ا"), down: true)
            Feel.shared.hit(.letter)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { MainActor.assumeIsolated { Clicker.shared.play(.letter("ا"), down: false) } }
        }
    }

    private func title(_ s: String) -> some View { Text(s).font(.headline).padding(.horizontal, 16) }

    private var looks: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach([Theme(id: Theme.any, name: "كل مرة شكل")] + Theme.looks) { t in
                    Button { theme = t.id } label: {
                        VStack(spacing: 6) {
                            if let i = t.id == Theme.any ? Skin.medley(dark: night) : Skin.thumb(t.worn(dark: night).id) {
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

    private var moves: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(Move.allCases) { m in chip(m.name, "move.\(m.id)", m.id == motion) { motion = m.id } }
            chip("كل مرة حركة", "move.any", motion == Move.any) { motion = Move.any }
            chip("بلا حركة", "move.none", motion.isEmpty) { motion = "" }
        }
        .padding(.horizontal, 16)
    }

    private func chip(_ name: String, _ id: String, _ chosen: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(name)
                .font(.system(size: 14, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(chosen ? Color(.systemBackground) : .primary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(chosen ? Color.primary : Color(.secondarySystemBackground), in: .rect(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(chosen ? .isSelected : [])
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

    private var touches: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(Touch.all) { t in
                    Button { touch = t.id } label: {
                        Text(t.name)
                            .font(.system(size: 15, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(t.id == touch ? Color(.systemBackground) : .primary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(t.id == touch ? Color.primary : Color(.secondarySystemBackground), in: .rect(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("touch.\(t.id.isEmpty ? "none" : t.id)")
                    .accessibilityAddTraits(t.id == touch ? .isSelected : [])
                }
            }
            if !touch.isEmpty {
                Picker("قوة الاهتزاز", selection: $force) {
                    ForEach(Touch.levels.indices, id: \.self) { Text(Touch.levels[$0]).tag($0) }
                }
                .pickerStyle(.segmented)
            }
        }
        .padding(.horizontal, 16)
    }

    private var colours: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
            ForEach(Theme.all) { plain in
                let t = plain.worn(dark: night)
                Button { theme = plain.id } label: {
                    Text(t.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(t.key == nil ? .primary : Self.colour(t.ink))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(t.key.map(Self.colour) ?? Color(.secondarySystemBackground), in: .rect(cornerRadius: 12, style: .continuous))
                        .overlay { if plain.id == theme { RoundedRectangle(cornerRadius: 15, style: .continuous).inset(by: -4).stroke(.primary, lineWidth: 2) } }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("theme.\(plain.id)")
                .accessibilityAddTraits(plain.id == theme ? .isSelected : [])
            }
        }
        .padding(.horizontal, 16)
    }

    private var keyboard: some View {
        VStack(spacing: 0) {
            Board(dark: night, theme: theme, motion: motion, text: $text)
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
        var motion: String
        @Binding var text: String

        /// Each time this screen opens is another time.
        private static var drawn = Move.colours
        private static var dressed = Theme.apple
        private var look: Theme { (theme == Theme.any ? Self.dressed : Theme.named(theme)).worn(dark: dark) }
        private var move: String { motion == Move.any ? Self.drawn.rawValue : motion }

        func makeUIView(context: Context) -> KeyboardView {
            Self.dressed = .another(than: [Self.dressed.id])
            Palette.night = dark
            Palette.theme = look
            let v = KeyboardView()
            Self.drawn = .another(than: Self.drawn.rawValue)
            v.move = move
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
            v.strip.onMenu = { [weak v] in v?.cover(with: nil) }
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
            Palette.night = dark
            if Palette.theme != look {
                Palette.theme = look
                v.recolour()
            }
            guard v.move != move else { return }
            v.move = move
            // Shown on a letter in the middle, once what the lights fall on is ready.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { MainActor.assumeIsolated { v.demo() } }
        }
    }
}
