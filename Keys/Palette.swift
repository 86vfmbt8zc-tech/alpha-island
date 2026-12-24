import UIKit

/// ألوان آبل نفسها (نظام)، باش تبان اللوحة أصلية في الوضعين.
enum Palette {
    static func field(_ dark: Bool) -> UIColor { dark ? UIColor(white: 0.0, alpha: 0) : UIColor(white: 0, alpha: 0) }
    static let bg = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.12, green: 0.12, blue: 0.13, alpha: 1) : UIColor(red: 0.82, green: 0.83, blue: 0.85, alpha: 1) }
    static let key = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.42, green: 0.42, blue: 0.44, alpha: 1) : .white }
    static let keyDown = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.55, green: 0.55, blue: 0.57, alpha: 1) : UIColor(red: 0.67, green: 0.69, blue: 0.72, alpha: 1) }
    static let special = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.28, green: 0.28, blue: 0.30, alpha: 1) : UIColor(red: 0.67, green: 0.69, blue: 0.72, alpha: 1) }
    static let specialDown = UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.42, green: 0.42, blue: 0.44, alpha: 1) : .white }
    static let ink = UIColor.label
    static let faint = UIColor.secondaryLabel
    static let gold = UIColor(red: 0.82, green: 0.68, blue: 0.40, alpha: 1)
    static let royal = UIColor(red: 0.06, green: 0.10, blue: 0.38, alpha: 1)
}
