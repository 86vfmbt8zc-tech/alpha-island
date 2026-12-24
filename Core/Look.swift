import CoreText
import SwiftUI

/// The colours and the display face of dh4hr1.com: royal blue and gilt, Reem Kufi for titles.
enum Look {
    static let royal = Color(red: 0.059, green: 0.102, blue: 0.384)
    static let gilt = Color(red: 0.87, green: 0.73, blue: 0.42)
    /// What can be tapped: royal on light, gilt on dark.
    static let tint = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.89, green: 0.76, blue: 0.48, alpha: 1) : UIColor(red: 0.11, green: 0.18, blue: 0.56, alpha: 1) })
    static let onTint = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.06, green: 0.07, blue: 0.16, alpha: 1) : .white })
    static let page = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)

    /// The fonts come with every part of the app, each of which registers them for itself.
    static let ready: Void = {
        for f in ["reem-kufi-400", "reem-kufi-700"] {
            if let u = Bundle.main.url(forResource: f, withExtension: "ttf") { CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil) }
        }
    }()

    static func title(_ size: CGFloat, _ style: Font.TextStyle) -> Font {
        _ = ready
        return .custom("ReemKufi-Bold", size: size, relativeTo: style)
    }
}

extension View {
    /// Arabic all through, whatever language the phone or the app around it speaks.
    func arabic() -> some View {
        environment(\.layoutDirection, .rightToLeft).environment(\.locale, Locale(identifier: "ar_TN@numbers=latn")).tint(Look.tint)
    }
}
