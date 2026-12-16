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


// MARK: - Shared instruments, used by the app and Live Activity

struct ChargeRail: View {
    var level: Double
    var charging: Bool
    var compact = false

    private var progress: CGFloat { CGFloat(level.isFinite ? min(max(level / 100, 0), 1) : 0) }
    private var tint: Color { level <= 20 ? .red : .green }

    var body: some View {
        GeometryReader { geo in
            let badge: CGFloat = compact ? 48 : 64
            let width = max(0, geo.size.width - badge)
            let x = badge / 2 + width * progress
            let center = geo.size.height / 2
            let rail: CGFloat = compact ? 7 : 10
            ZStack(alignment: .topLeading) {
                Capsule().fill(.white.opacity(0.13))
                    .frame(width: max(0, geo.size.width - badge / 2), height: rail)
                    .position(x: geo.size.width / 2, y: center)
                Capsule()
                    .fill(LinearGradient(colors: [tint.opacity(0.65), tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(0, x - badge / 4), height: rail)
                    .position(x: (x + badge / 4) / 2, y: center)
                HStack(spacing: 2) {
                    if charging {
                        Image(systemName: "bolt.fill").font(.system(size: compact ? 10 : 14, weight: .bold))
                    }
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.system(size: compact ? 13 : 17, weight: .bold, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText())
                }
                .foregroundStyle(.white)
                .frame(width: badge, height: compact ? 25 : 34)
                .background(tint, in: Capsule())
                .shadow(color: tint.opacity(0.7), radius: compact ? 7 : 12)
                .position(x: x, y: center)
            }
        }
        .frame(height: compact ? 37 : 56)
        .environment(\.layoutDirection, .leftToRight)
        .animation(.easeInOut(duration: 0.35), value: progress)
    }
}

struct TiltDial: View {
    var roll: Double?
    var compact = false

    var body: some View {
        GeometryReader { g in
            let d = min(g.size.width, g.size.height)
            let radius = d * 0.40
            let angle = roll ?? 0
            let accent = Color.orange
            ZStack {
                Circle().fill(RadialGradient(colors: [accent.opacity(0.15), .clear], center: .center, startRadius: 0, endRadius: d * 0.5))
                ForEach(0..<36) { i in
                    Capsule()
                        .fill(i >= 9 && i <= 27 ? accent.opacity(roll == nil ? 0.2 : 0.85) : .white.opacity(0.16))
                        .frame(width: i % 9 == 0 ? d * 0.045 : d * 0.026, height: i % 9 == 0 ? d * 0.10 : d * 0.065)
                        .offset(y: -radius)
                        .rotationEffect(.degrees(Double(i) * 10))
                }
                Image(systemName: "car.fill")
                    .font(.system(size: d * 0.33, weight: .semibold))
                    .foregroundStyle(roll == nil ? .gray : .white)
                    .rotationEffect(.degrees(max(-90, min(90, angle))))
                    .shadow(color: accent.opacity(0.35), radius: 5)
            }
            .frame(width: d, height: d)
            .position(x: g.size.width / 2, y: g.size.height / 2)
        }
        .frame(width: compact ? 53 : 118, height: compact ? 53 : 118)
        .animation(.easeOut(duration: 0.3), value: roll)
        .accessibilityLabel("مقياس الميل الجانبي")
    }
}

struct DriveInstrument: View {
    var state: AlphaAttributes.ContentState
    var compact = false

    private var roll: Double? { state.label2 == "—" || state.label2.isEmpty ? nil : state.number2 }

    var body: some View {
        HStack(spacing: compact ? 9 : 18) {
            VStack(spacing: 2) {
                TiltDial(roll: roll, compact: compact)
                Text(roll.map { "\(Int($0.rounded()))°" } ?? "—")
                    .font(.system(size: compact ? 12 : 22, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.orange)
                    .contentTransition(.numericText())
            }
            VStack(alignment: .leading, spacing: compact ? 3 : 8) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(state.value)
                        .font(.system(size: compact ? 25 : 47, weight: .bold, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText())
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text("كم/س").font(.system(size: compact ? 10 : 14, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: compact ? 8 : 13) {
                    reading("الارتفاع", state.label1, "mountain.2.fill")
                    reading("الميل الطولي", state.label2, "angle")
                }
                Text(state.detail)
                    .font(.system(size: compact ? 9 : 12, weight: .medium))
                    .foregroundStyle(.orange)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func reading(_ title: String, _ value: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: symbol)
                .font(.system(size: compact ? 8 : 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
            Text(value.isEmpty ? "—" : value)
                .font(.system(size: compact ? 12 : 18, weight: .semibold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}


// Shared compact instruments: real values from the selected sensor, no simulated samples.
struct SensorInstrument: View {
    var state: AlphaAttributes.ContentState
    var compact = false

    private var tint: Color { Tint.color(state.tint) }
    private var ready: Bool { state.value != "—" }
    var body: some View {
        HStack(spacing: compact ? 10 : 16) {
            dial
                .frame(width: compact ? 58 : 104, height: compact ? 58 : 104)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(state.value)
                        .font(.system(size: compact ? 23 : 36, weight: .bold, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText())
                        .foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.5)
                    Spacer(minLength: 0)
                    Text(state.detail)
                        .font(.system(size: compact ? 9 : 12, weight: .medium))
                        .foregroundStyle(tint)
                        .lineLimit(1).minimumScaleFactor(0.55)
                }
                HStack(spacing: 7) {
                    Text(state.label1.isEmpty ? "بانتظار القياس" : state.label1)
                    Spacer(minLength: 2)
                    Text(state.label2)
                }
                .font(.system(size: compact ? 9 : 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.62))
                .lineLimit(1).minimumScaleFactor(0.6)
                if state.kind == "thermal" {
                    HStack(spacing: 3) {
                        ForEach(0..<4) { i in
                            Capsule()
                                .fill(ready && i <= Int(state.number) ? tint : Color.white.opacity(0.10))
                                .frame(height: compact ? 7 : 12)
                        }
                    }
                } else if state.kind != "steps" {
                    trace.frame(height: compact ? 17 : 32)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .combine)
    }

    private var dial: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [tint.opacity(0.22), Color.clear], center: .center, startRadius: 0, endRadius: compact ? 30 : 53))
            Circle().strokeBorder(tint.opacity(0.25), lineWidth: 1)
            Circle().strokeBorder(tint.opacity(0.12), lineWidth: 1).padding(compact ? 6 : 12)
            if state.kind == "bluetooth" {
                ForEach(0..<3) { i in
                    Circle().strokeBorder(tint.opacity(0.15), lineWidth: 1)
                        .padding(CGFloat(i+1) * (compact ? 5 : 9))
                }
            } else if state.kind == "force" || state.kind == "vibration" {
                Circle().trim(from: 0, to: CGFloat(min(max(state.number / (state.kind == "force" ? 2 : 0.5), 0), 1)))
                    .stroke(tint, style: StrokeStyle(lineWidth: compact ? 3 : 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(3)
            }
            Image(systemName: state.symbol)
                .font(.system(size: compact ? 22 : 38, weight: .medium))
                .foregroundStyle(tint)
                .shadow(color: tint.opacity(0.42), radius: 5)
        }
    }

    private var trace: some View {
        Canvas { context, size in
            let count = max(state.series.count, 1)
            let dx = size.width / CGFloat(max(count - 1, 1))
            var grid = Path()
            for i in 0...12 {
                let x = size.width * CGFloat(i) / 12
                grid.move(to: CGPoint(x: x, y: 0))
                grid.addLine(to: CGPoint(x: x, y: size.height))
            }
            context.stroke(grid, with: .color(.white.opacity(0.09)), lineWidth: 0.6)
            if state.kind == "bluetooth" || state.kind == "vibration" || state.kind == "force" {
                let step = size.width / CGFloat(max(count, 12))
                for (i, v) in state.series.enumerated() {
                    let h = max(1, CGFloat(v) * size.height)
                    let rect = CGRect(x: CGFloat(i) * step, y: size.height-h, width: max(1, step-2), height: h)
                    context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(tint))
                }
            } else {
                var line = Path()
                for (i, v) in state.series.enumerated() {
                    let y = 2 + (1-CGFloat(v)) * max(0, size.height-4)
                    let point = CGPoint(x: CGFloat(i)*dx, y: y)
                    if i == 0 { line.move(to: point) } else { line.addLine(to: point) }
                    context.fill(Path(ellipseIn: CGRect(x: point.x-1, y: point.y-1, width: 2, height: 2)), with: .color(tint))
                }
                context.stroke(line, with: .color(tint), lineWidth: 1.4)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
