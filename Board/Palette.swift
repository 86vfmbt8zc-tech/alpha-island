import UIKit

/// Colours read off Apple's own keyboard (iOS 26.5). The keys are translucent white, as Apple's are,
/// so they sit right on whatever backdrop the system puts behind the keyboard.
enum Palette {
    private static func white(light: CGFloat, dark: CGFloat) -> UIColor {
        UIColor { UIColor(white: 1, alpha: $0.userInterfaceStyle == .dark ? dark : light) }
    }

    /// 255 on 232 · 61 on 23
    static let key = white(light: 1, dark: 0.164)
    /// While the space bar moves the cursor: 243 on 228 · 46 on 23
    static let keyEmpty = white(light: 0.55, dark: 0.1)
    /// Keys that have no bubble answer a press by changing shade.
    static let keyDown = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.32) : UIColor(red: 0.79, green: 0.80, blue: 0.83, alpha: 1) }
    /// Bubbles cover other keys, so they are solid.
    static let bubble = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 82 / 255, alpha: 1) : .white }
    static let bubbleEdge = UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? 0.12 : 0.85, alpha: 1) }
    static let hint = UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? 120 / 255 : 204 / 255, alpha: 1) }

    /// Only for the preview inside the app; in the real keyboard the system draws the backdrop.
    static let backdrop = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 23 / 255, alpha: 1) : UIColor(red: 226 / 255, green: 228 / 255, blue: 232 / 255, alpha: 1) }
}
