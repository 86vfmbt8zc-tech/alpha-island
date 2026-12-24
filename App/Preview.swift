import SwiftUI
import UIKit

/// معاينة الشكل داخل التطبيق (المحاكي لا يفعّل لوحة طرف ثالث)، باش نتأكد الشكل قبل الجهاز.
struct KeyboardPreview: UIViewRepresentable {
    var dark: Bool
    func makeUIView(context: Context) -> KeyboardView {
        let v = KeyboardView(frame: .zero)
        v.use(easternDigits: true)
        v.setLang("ألماني")
        v.setStatus("إدخال = يترجم ويبعث بـألماني")
        v.overrideUserInterfaceStyle = dark ? .dark : .light
        v.accessibilityIdentifier = "preview"
        return v
    }
    func updateUIView(_ v: KeyboardView, context: Context) { v.overrideUserInterfaceStyle = dark ? .dark : .light }
}

struct PreviewScreen: View {
    @State private var dark = false
    var body: some View {
        VStack {
            Spacer()
            KeyboardPreview(dark: dark).frame(height: 291).background(dark ? Color.black : Color(white: 0.95))
        }
        .toolbar { ToolbarItem { Button(dark ? "فاتح" : "داكن") { dark.toggle() } } }
        .navigationTitle("معاينة اللوحة")
    }
}
