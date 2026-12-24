import SwiftUI
import UIKit

/// «مشاركة» from any app: a picture, a text or a PDF, explained without leaving that app.
final class ShareVC: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        let root = Shared(providers: items.flatMap { $0.attachments ?? [] }, words: items.compactMap { $0.attributedContentText?.string }.joined(separator: "\n")) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        }
        let c = UIHostingController(rootView: root)
        addChild(c)
        c.view.frame = view.bounds
        c.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(c.view)
        c.didMove(toParent: self)
    }
}

private struct Shared: View {
    let providers: [NSItemProvider]
    let words: String
    let close: () -> Void
    @State private var session: Session?
    @State private var nothing = false

    var body: some View {
        NavigationStack {
            Group {
                if let session { ResultView(session: session) }
                else if nothing { ContentUnavailableView("لا أستطيع قراءة هذا", systemImage: "questionmark.folder") }
                else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
            }
            .navigationTitle("ترجمان").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم", action: close) } }
        }
        .arabic()
        .task {
            guard session == nil else { return }
            if let i = await Intake.read(providers) { session = Session(i) }
            else if words.contains(where: { !$0.isWhitespace }) { session = Session(.text(words)) }
            else { nothing = true }
        }
    }
}
