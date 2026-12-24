import SwiftUI

@main
struct TurjumanApp: App {
    init() {
        // The big title at the top in the app's own face.
        _ = Look.ready
        if let f = UIFont(name: "ReemKufi-Bold", size: 36) {
            UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: f)]
        }
    }

    var body: some Scene { WindowGroup { Home() } }
}
