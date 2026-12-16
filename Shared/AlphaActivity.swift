import ActivityKit
import SwiftUI

struct AlphaAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var angle: Double
        var level: Int
        /// nil until the first full 1% step has been timed.
        var secondsPerPercent: Int?
        var watts: Int?
        var minutesLeft: Int?
        /// When the level last changed; drives a live timer so the user sees it working.
        var lastStepAt: Date = .now
        /// Charger rating from iOS (IOKit), e.g. 20 W.
        var adapterWatts: Int?
        /// True when the level comes from IOKit at 1% precision.
        var precise: Bool = false
    }

    var name: String
}

enum AlphaColors {
    static let gold = Color(red: 0.98, green: 0.78, blue: 0.46)
    static let royal = Color(red: 0.06, green: 0.10, blue: 0.38)
}

/// Charge estimate from how long one 1% step takes.
/// iPhone 16 Pro Max battery ≈ 4685 mAh × 3.85 V ≈ 18 Wh, so 1% ≈ 648 watt-seconds.
enum ChargeMath {
    static let wattSecondsPerPercent = 648.0

    static func watts(secondsPerPercent: Double) -> Int {
        Int((wattSecondsPerPercent / secondsPerPercent).rounded())
    }

    /// Charging slows past 80%, so steps above 80 count roughly double.
    static func minutesLeft(level: Int, secondsPerPercent: Double) -> Int {
        let fast = Double(max(0, 80 - level))
        let slow = Double(min(20, 100 - level))
        let seconds = fast * secondsPerPercent + slow * secondsPerPercent * (level >= 80 ? 1 : 2)
        return Int((seconds / 60).rounded(.up))
    }
}

/// Gold "A" inside a ring that fills with the battery level.
struct AlphaMark: View {
    var size: CGFloat
    var angle: Double
    var level: Int

    var body: some View {
        ZStack {
            Circle()
                .stroke(AlphaColors.gold.opacity(0.25), style: StrokeStyle(lineWidth: max(2, size * 0.08)))
            Circle()
                .trim(from: 0, to: CGFloat(level) / 100)
                .stroke(AlphaColors.gold, style: StrokeStyle(lineWidth: max(2, size * 0.08), lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("A")
                .font(.system(size: size * 0.48, weight: .semibold, design: .rounded))
                .foregroundStyle(AlphaColors.gold)
                .rotationEffect(.degrees(angle))
        }
        .frame(width: size, height: size)
    }
}

func stepText(_ state: AlphaAttributes.ContentState) -> String {
    if state.level >= 100 { return "اكتمل الشحن" }
    guard let s = state.secondsPerPercent else { return "يقيس… ينتظر ارتفاع النسبة" }
    return "1% كل \(s) ث"
}

func leftText(_ state: AlphaAttributes.ContentState) -> String {
    guard state.level < 100, let m = state.minutesLeft else { return "" }
    return m >= 60 ? "باقي \(m / 60) س \(m % 60) د" : "باقي \(m) د"
}

func wattsText(_ state: AlphaAttributes.ContentState) -> String {
    if let w = state.watts { return "≈\(w) W" }
    if let a = state.adapterWatts { return "\(a) W" }
    return "— W"
}
