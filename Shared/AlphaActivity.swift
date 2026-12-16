import ActivityKit
import SwiftUI

struct AlphaAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var angle: Double
        var status: String
        var ringStart: Date
        var ringEnd: Date
    }

    var name: String
}

enum AlphaColors {
    static let gold = Color(red: 0.98, green: 0.78, blue: 0.46)
    static let royal = Color(red: 0.06, green: 0.10, blue: 0.38)
}

/// The gold "A" with a dashed ring. The solid ring fills continuously on its own
/// (system timer); the letter turns a step on every update from the app.
struct AlphaMark: View {
    var size: CGFloat
    var angle: Double
    var ring: ClosedRange<Date>

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(AlphaColors.gold.opacity(0.35), style: StrokeStyle(lineWidth: max(1, size * 0.06), dash: [2, 2]))
            ProgressView(timerInterval: ring, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.circular)
            .tint(AlphaColors.gold)
            Text("A")
                .font(.system(size: size * 0.5, weight: .semibold, design: .rounded))
                .foregroundStyle(AlphaColors.gold)
                .rotationEffect(.degrees(angle))
        }
        .frame(width: size, height: size)
    }
}
