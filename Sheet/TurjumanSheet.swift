import SwiftUI
import TranslationUIProvider

/// Takes the place of Apple's translation sheet once Turjuman is the phone's translator.
@main
final class TurjumanSheet: TranslationUIProviderExtension {
    required init() {}

    var body: some TranslationUIProviderExtensionScene {
        TranslationUIProviderSelectedTextScene { context in Selected(context: context) }
    }
}

private struct Selected: View {
    @State var context: any TranslationUIProviderContext
    @State private var session: Session?

    var body: some View {
        Group {
            if let session {
                ResultView(session: session, replace: context.allowsReplacement ? { context.finish(translation: AttributedString($0)) } : nil).id(session.id)
            } else {
                ContentUnavailableView("لا يوجد نص محدد", systemImage: "text.magnifyingglass").arabic()
            }
        }
        .onChange(of: text, initial: true) { _, t in session = t.isEmpty ? nil : Session(.text(t)) }
    }

    private var text: String { context.inputText.map { String($0.characters).trimmingCharacters(in: .whitespacesAndNewlines) } ?? "" }
}
