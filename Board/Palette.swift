import UIKit

/// Colours read off Apple's own keyboard (iOS 26.5). The keys are translucent white, as Apple's are,
/// so they sit right on whatever backdrop the system puts behind the keyboard.
enum Palette {
    private static func white(light: CGFloat, dark: CGFloat) -> UIColor {
        UIColor { UIColor(white: 1, alpha: $0.userInterfaceStyle == .dark ? dark : light) }
    }

    /// Whether the dark versions of the looks are worn.
    static var night = false
    /// The colours the owner has chosen.
    static var theme = Theme.apple {
        didSet { if theme != oldValue { skin = theme.pictured ? Skin(theme.id) : nil } }
    }
    /// Its pictures, when it has any.
    private(set) static var skin: Skin?

    private static func themed(_ c: [Double]?, mix: Double = 0, alpha: Double = 1) -> UIColor? {
        guard let c else { return nil }
        // Towards the ink, for a key that is held.
        let m = zip(c, theme.ink).map { $0 + ($1 - $0) * mix }
        return UIColor(red: m[0], green: m[1], blue: m[2], alpha: alpha)
    }

    static var key: UIColor { themed(theme.key) ?? appleKey }
    static var keyEmpty: UIColor { themed(theme.key, alpha: 0.45) ?? appleKeyEmpty }
    static var keyDown: UIColor { themed(theme.key, mix: 0.3) ?? appleKeyDown }
    static var bubble: UIColor { themed(theme.key) ?? appleBubble }
    static var hint: UIColor { themed(theme.ink, alpha: 0.45).flatMap { theme.key == nil ? nil : $0 } ?? appleHint }
    /// The colour of the keys without its transparency, for letters on a button in the colour of the letters.
    static var solid: UIColor { themed(theme.key) ?? .label }
    /// Letters and symbols on the keys.
    static var ink: UIColor { theme.key == nil ? .label : UIColor(red: theme.ink[0], green: theme.ink[1], blue: theme.ink[2], alpha: 1) }

    /// What has been chosen: Apple's blue, or the colours of the look the other way round.
    static var accent: UIColor { theme.key == nil ? .systemBlue : ink }
    static var onAccent: UIColor { theme.key == nil ? .white : solid }

    /// Words that lie beside the keys rather than on them.
    static var text: UIColor { skin?.text ?? .label }
    static var dim: UIColor { skin?.text.withAlphaComponent(0.7) ?? .secondaryLabel }
    static var faint: UIColor { skin?.text.withAlphaComponent(0.38) ?? .tertiaryLabel }
    static var line: UIColor { skin?.text.withAlphaComponent(0.3) ?? .separator }
    static func font(_ size: CGFloat, _ weight: UIFont.Weight = .medium) -> UIFont { skin?.font(size) ?? .systemFont(ofSize: size, weight: weight) }

    /// 255 on 232 · 61 on 23
    private static let appleKey = white(light: 1, dark: 0.164)
    /// While the space bar moves the cursor: 243 on 228 · 46 on 23
    private static let appleKeyEmpty = white(light: 0.55, dark: 0.1)
    /// Keys that have no bubble answer a press by changing shade.
    private static let appleKeyDown = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.32) : UIColor(red: 0.79, green: 0.80, blue: 0.83, alpha: 1) }
    /// Bubbles cover other keys, so they are solid.
    private static let appleBubble = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 82 / 255, alpha: 1) : .white }
    static let bubbleEdge = UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? 0.12 : 0.85, alpha: 1) }
    private static let appleHint = UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? 120 / 255 : 204 / 255, alpha: 1) }

    /// Only for the preview inside the app; in the real keyboard the system draws the backdrop.
    static let backdrop = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 23 / 255, alpha: 1) : UIColor(red: 226 / 255, green: 228 / 255, blue: 232 / 255, alpha: 1) }
}
