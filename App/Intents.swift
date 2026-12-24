import AppIntents
import SwiftUI
import UniformTypeIdentifiers

/// Where a shortcut leaves something for the app to open.
@MainActor @Observable
final class Inbox {
    static let shared = Inbox()
    var input: Input?
}

/// For the Shortcuts app: «أخذ لقطة شاشة» followed by this explains whatever is on the screen, from a tap on the back of the phone.
struct ExplainPicture: AppIntent {
    static let title: LocalizedStringResource = "اشرح صورة"
    static let description = IntentDescription("يشرح ترجمان الصورة أو لقطة الشاشة بالعربية.")
    static let openAppWhenRun = true

    @Parameter(title: "الصورة", supportedContentTypes: [.image, .pdf])
    var file: IntentFile

    @MainActor func perform() async throws -> some IntentResult {
        Inbox.shared.input = Intake.read(file.data, file.type ?? .image)
        return .result()
    }
}

struct ExplainText: AppIntent {
    static let title: LocalizedStringResource = "اشرح نصًا"
    static let description = IntentDescription("يشرح ترجمان النص بالعربية.")
    static let openAppWhenRun = true

    @Parameter(title: "النص")
    var text: String

    @MainActor func perform() async throws -> some IntentResult {
        Inbox.shared.input = .text(text)
        return .result()
    }
}
