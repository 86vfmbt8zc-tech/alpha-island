import SwiftUI
import TranslationUIProvider

@main
final class TurjumanSheet: TranslationUIProviderExtension {
    required init() {}
    var body: some TranslationUIProviderExtensionScene {
        TranslationUIProviderSelectedTextScene { context in
            VStack(spacing: 12) {
                Text("ترجمان يعمل").font(.title2.bold())
                Text(context.inputText.map { String($0.characters) } ?? "").foregroundStyle(.secondary)
            }
            .padding(24)
            .environment(\.layoutDirection, .rightToLeft)
        }
    }
}
