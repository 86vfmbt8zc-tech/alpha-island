import ActivityKit
import AppIntents
import SwiftUI

/// One Live Activity that shows whichever tool the user picked for the Dynamic Island.
struct AlphaAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var symbol: String
        var title: String
        var value: String
        var detail: String
        var tint: String
        var since: Date
        var progress: Double?
        var alert: Bool = false
        var buttons: [ZapButtonRef] = []
        /// Which custom expanded layout to draw (tool rawValue).
        var kind: String = ""
        /// Recent history for charts, oldest first, already scaled 0...1.
        var series: [Double] = []
        var series2: [Double] = []
        /// Free numbers a layout needs (e.g. heading degrees, level).
        var number: Double = 0
        var number2: Double = 0
        var label1: String = ""
        var label2: String = ""
    }

    var name: String
}

struct ZapButtonRef: Codable, Hashable {
    var index: Int
    var label: String
}

enum Tint {
    static func color(_ name: String) -> Color {
        switch name {
        case "green": return .green
        case "red": return .red
        case "blue": return .blue
        case "orange": return .orange
        case "purple": return .purple
        case "teal": return .teal
        case "indigo": return .indigo
        case "pink": return .pink
        default: return .gray
        }
    }
}

// MARK: - Zapier buttons (run from the Dynamic Island without opening the app)

struct ZapButton: Codable, Hashable, Identifiable {
    var id = UUID()
    var label: String
    var url: String
}

enum ZapStore {
    static let key = "zap.buttons"

    static func load() -> [ZapButton] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let buttons = try? JSONDecoder().decode([ZapButton].self, from: data) else { return [] }
        return buttons
    }

    static func save(_ buttons: [ZapButton]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(buttons), forKey: key)
    }

    /// Sends the button press to its Zapier "Catch Hook" URL.
    @discardableResult
    static func fire(_ button: ZapButton) async -> Bool {
        guard let url = URL(string: button.url), url.scheme == "https" else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: String] = [
            "button": button.label,
            "time": ISO8601DateFormatter().string(from: .now),
            "source": "ألفا"
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (_, response) = try? await URLSession.shared.data(for: request) else { return false }
        return (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
    }
}

/// Runs inside the app process when a button in the Live Activity is tapped.
struct RunZapIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "تشغيل زر Zapier"

    @Parameter(title: "Index")
    var index: Int

    init() {}
    init(index: Int) { self.index = index }

    func perform() async throws -> some IntentResult {
        let buttons = ZapStore.load()
        if buttons.indices.contains(index) {
            await ZapStore.fire(buttons[index])
        }
        return .result()
    }
}
