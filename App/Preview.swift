import SwiftUI
import UIKit

/// The keyboard's own view inside the app, on the backdrop the system gives it, to look at both appearances.
struct PreviewScreen: View {
    @State private var dark = false
    @State private var text = ""

    var body: some View {
        VStack(spacing: 0) {
            Text(text.isEmpty ? "اكتب من اللوحة" : text)
                .font(.title3)
                .foregroundStyle(text.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
            VStack(spacing: 0) {
                Board(dark: dark, text: $text)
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
        .navigationTitle("معاينة اللوحة")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(dark ? .dark : .light)
    }

    private struct Board: UIViewRepresentable {
        var dark: Bool
        @Binding var text: String

        func makeUIView(context: Context) -> KeyboardView {
            let v = KeyboardView()
            var tongue = Tongue.german
            func label() {
                v.strip.setLang(tongue.name)
                v.strip.set(.idle("الإدخال يترجم إلى \(tongue.into)"))
            }
            label()
            v.keys.easternDigits = NumberFormatter().string(from: 3) != "3"
            v.strip.onScript = {
                v.keys.script = v.keys.script.other
                v.strip.setScript(v.keys.script)
            }
            v.strip.onLang = { tongue = tongue.next; label() }
            v.accessibilityIdentifier = "preview"
            v.act = { a in
                switch a {
                case .insert(let s): text += s
                case .space: text += " "
                case .delete, .deleteWord: if !text.isEmpty { text.removeLast() }
                default: break
                }
            }
            return v
        }

        func updateUIView(_ v: KeyboardView, context: Context) {
            v.overrideUserInterfaceStyle = dark ? .dark : .light
        }
    }
}
