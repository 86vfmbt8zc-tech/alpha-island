import SwiftUI
import UIKit

/// A field that already holds the settings line. Switching to the keyboard here is all it takes to install them.
struct TryScreen: View {
    let line: String
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(text.contains(Handshake.head)
                ? "بدّل إلى «لوحة ألفا» من زر الكرة الأرضية. يختفي هذا السطر وحده وتصير اللوحة جاهزة."
                : "وصلت الإعدادات. اكتب هنا وجرّب.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Field(text: $text)
            if text.contains(Handshake.head) {
                // The way round for a phone where neither the line nor the keychain gets through.
                Button("انسخ الإعدادات للوحة") {
                    UIPasteboard.general.setItems([["public.utf8-plain-text": line]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(600)])
                }
            }
        }
        .padding()
        .navigationTitle("التركيب والتجربة")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            #if targetEnvironment(simulator)
            if ProcessInfo.processInfo.environment["LAWHA_NO_LINE"] != nil { return }
            #endif
            if text.isEmpty { text = line }
        }
    }

    private struct Field: UIViewRepresentable {
        @Binding var text: String

        func makeUIView(context: Context) -> UITextView {
            let v = UITextView()
            v.font = .systemFont(ofSize: 20)
            v.accessibilityIdentifier = "field"
            v.textAlignment = .natural
            v.allowsEditingTextAttributes = true          // so that a picture can be dropped here too
            v.backgroundColor = .secondarySystemBackground
            v.layer.cornerRadius = 14
            v.layer.cornerCurve = .continuous
            v.textContainerInset = UIEdgeInsets(top: 14, left: 10, bottom: 14, right: 10)
            v.delegate = context.coordinator
            return v
        }

        func updateUIView(_ v: UITextView, context: Context) {
            context.coordinator.text = $text
            guard v.text != text else { return }
            v.text = text
            v.selectedRange = NSRange(location: (text as NSString).length, length: 0)
            DispatchQueue.main.async { v.becomeFirstResponder() }
        }

        func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

        final class Coordinator: NSObject, UITextViewDelegate {
            var text: Binding<String>
            init(text: Binding<String>) { self.text = text }
            func textViewDidChange(_ v: UITextView) {
                let line = v.text.contains(Handshake.head) && v.text.hasSuffix(Handshake.done)
                if line || v.text == Handshake.done {
                    v.text = ""
                    // A keyboard is not told of a change the app makes by itself; opening the field anew tells it.
                    v.resignFirstResponder()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { v.becomeFirstResponder() }
                }
                text.wrappedValue = v.text
            }
        }
    }
}
