import SwiftUI
import UIKit

/// The keyboard's own view inside the app, on the backdrop the system gives it, to look at both appearances.
struct PreviewScreen: View {
    @Binding var theme: String
    @State private var dark = false
    @State private var text = ""

    var body: some View {
        VStack(spacing: 0) {
            Text(text.isEmpty ? "اكتب من اللوحة" : text)
                .font(.title3)
                .foregroundStyle(text.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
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
            .padding(.bottom, 20)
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
        .ignoresSafeArea(edges: .bottom)
        .background(Color(.systemBackground))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(dark ? "فاتح" : "داكن") { dark.toggle() } } }
        .navigationTitle("الألوان والمعاينة")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(dark ? .dark : .light)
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
            v.keys.recolour()
            v.strip.recolour()
        }
    }
}
