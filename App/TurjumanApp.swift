import SwiftUI

@main
struct TurjumanApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 16) {
                Text("ترجمان").font(.largeTitle.bold())
                Text("نسخة تجربة. افتح الإعدادات، التطبيقات، التطبيقات الافتراضية، ترجمة، وانظر هل يظهر «ترجمان».")
                    .multilineTextAlignment(.center)
                Button("افتح الإعدادات") { UIApplication.shared.open(URL(string: UIApplication.openDefaultApplicationsSettingsURLString)!) }
                    .buttonStyle(.borderedProminent)
            }
            .padding(32)
            .environment(\.layoutDirection, .rightToLeft)
        }
    }
}
