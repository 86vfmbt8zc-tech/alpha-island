import SwiftUI
import UIKit

@main
struct LawhaApp: App {
    var body: some Scene { WindowGroup { Probe().ignoresSafeArea(.keyboard) } }
}

struct Probe: UIViewRepresentable {
    func makeUIView(context: Context) -> UITextView {
        let t = UITextView()
        t.font = .systemFont(ofSize: 22)
        t.accessibilityIdentifier = "field"
        t.textContainerInset = UIEdgeInsets(top: 80, left: 16, bottom: 0, right: 16)
        return t
    }
    func updateUIView(_ v: UITextView, context: Context) {}
}
