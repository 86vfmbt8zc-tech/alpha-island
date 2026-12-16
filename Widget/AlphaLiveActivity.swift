import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct AlphaWidgetBundle: WidgetBundle {
    var body: some Widget {
        AlphaLiveActivity()
    }
}

struct AlphaLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlphaAttributes.self) { context in
            ExpandedCard(state: context.state)
                .padding(16)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(Tint.color(context.state.tint))
                .widgetURL(URL(string: "alphaisland://tool/\(context.state.kind)"))
        } dynamicIsland: { context in
            let s = context.state
            let tint = s.alert ? Color.red : Tint.color(s.tint)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if hasCustomLayout(s.kind) {
                        Image(systemName: s.symbol)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 6)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if hasCustomLayout(s.kind) {
                        Text(s.kind == "charge" ? s.value : shortTitle(s))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(tint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .padding(.horizontal, 4)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ExpandedCard(state: s)
                        .environment(\.isIslandExpanded, true)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 3)
                        .padding(.bottom, 6)
                }
            } compactLeading: {
                Image(systemName: s.symbol)
                    .foregroundStyle(tint)
            } compactTrailing: {
                Text(s.value)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: 70)
                    .contentTransition(.numericText())
            } minimal: {
                Image(systemName: s.symbol)
                    .foregroundStyle(tint)
            }
            .keylineTint(tint)
            .widgetURL(URL(string: "alphaisland://tool/\(s.kind)"))
        }
    }
}

/// Picks the designed layout for each tool.
struct ExpandedCard: View {
    var state: AlphaAttributes.ContentState

    var body: some View {
        switch state.kind {
        case "network": NetworkCard(s: state)
        case "charge": ChargeCard(s: state)
        case "noise": NoiseCard(s: state)
        case "guardian": GuardCard(s: state)
        case "compass": CompassCard(s: state)
        case "nfc": NFCCard(s: state)
        case "drive": DriveCard(s: state)
        case "force", "thermal", "bluetooth", "barometer", "magnetic", "lidar", "steps", "vibration": SensorCard(s: state)
        case "soundAI", "navigation", "vision", "uwb", "systemMonitor", "horizon", "internetPro", "spectrum", "trip": AdvancedInstrument(state: state, compact: true)
        default: GenericCard(s: state)
        }
    }
}

// MARK: - Shared visual system

private func hasCustomLayout(_ kind: String) -> Bool {
    ["network", "charge", "noise", "guardian", "compass", "nfc", "drive", "force", "thermal", "bluetooth", "barometer", "magnetic", "lidar", "steps", "vibration", "soundAI", "navigation", "vision", "uwb", "systemMonitor", "horizon", "internetPro", "spectrum", "trip"].contains(kind)
}

private func shortTitle(_ s: AlphaAttributes.ContentState) -> String {
    switch s.kind {
    case "guardian": return "الحارس"
    case "nfc": return "البطاقات"
    case "drive": return "القيادة"
    case "bluetooth": return "الرادار"
    case "barometer": return "الضغط"
    case "magnetic": return "المغناطيس"
    case "thermal": return "الحرارة"
    case "force": return "التسارع"
    case "steps": return "النشاط"
    case "vibration": return "الاهتزاز"
    case "lidar": return "العمق"
    case "soundAI": return "الصوت"
    case "navigation": return "الملاحة"
    case "vision": return "الرؤية"
    case "uwb": return "UWB"
    case "systemMonitor": return "النظام"
    case "horizon": return "الأفق"
    case "internetPro": return "الإنترنت"
    case "spectrum": return "الترددات"
    case "trip": return "الرحلة"
    default: return s.title
    }
}

private struct IslandExpandedKey: EnvironmentKey {
    static let defaultValue = false
}

private extension EnvironmentValues {
    var isIslandExpanded: Bool {
        get { self[IslandExpandedKey.self] }
        set { self[IslandExpandedKey.self] = newValue }
    }
}


private func fraction(_ value: Double) -> CGFloat {
    CGFloat(value.isFinite ? min(max(value, 0), 1) : 0)
}

private struct IslandHeader: View {
    var title: String
    var symbol: String
    var detail: String
    var tint: Color

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(title).foregroundStyle(.white.opacity(0.85))
            Spacer(minLength: 4)
            Text(detail)
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .font(.system(size: 11, weight: .semibold))
    }
}

private struct IslandPanel: ViewModifier {
    @Environment(\.isIslandExpanded) private var expanded
    var tint: Color
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity)
            .padding(.horizontal, expanded ? 2 : 7)
            .padding(.vertical, expanded ? 1 : 6)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(RadialGradient(colors: [tint.opacity(0.13), Color.black],
                                         center: .topTrailing, startRadius: 0, endRadius: 180))
            }
            .environment(\.colorScheme, .dark)
            .environment(\.layoutDirection, .rightToLeft)
    }
}

private struct ChartGrid: View {
    var body: some View {
        Canvas { context, size in
            var vertical = Path()
            for i in 0...24 {
                let x = size.width * CGFloat(i) / 24
                vertical.move(to: CGPoint(x: x, y: 0))
                vertical.addLine(to: CGPoint(x: x, y: size.height))
            }
            context.stroke(vertical, with: .color(.white.opacity(0.11)), lineWidth: 0.6)
            var horizontal = Path()
            for i in 0...4 {
                let y = size.height * CGFloat(i) / 4
                horizontal.move(to: CGPoint(x: 0, y: y))
                horizontal.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(horizontal, with: .color(.white.opacity(0.07)), lineWidth: 0.6)
        }
    }
}

// MARK: - Network

private struct NetworkCard: View {
    @Environment(\.isIslandExpanded) private var expanded
    var s: AlphaAttributes.ContentState
    let purple = Color(red: 0.78, green: 0.45, blue: 1)
    let cyan = Color(red: 0.35, green: 0.86, blue: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if !expanded {
                IslandHeader(title: "الشبكة", symbol: s.symbol, detail: s.detail, tint: purple)
            }
            HStack(spacing: 12) {
                metric("التنزيل", s.label1, "arrow.down", purple)
                Spacer(minLength: 2)
                if expanded {
                    Text(s.detail)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 2)
                }
                metric("الرفع", s.label2, "arrow.up", cyan)
            }
            Canvas { context, size in
                let mid = size.height / 2
                var baseline = Path()
                baseline.move(to: CGPoint(x: 0, y: mid))
                baseline.addLine(to: CGPoint(x: size.width, y: mid))
                context.stroke(baseline, with: .color(.white.opacity(0.28)), lineWidth: 0.7)
                for (values, color, direction) in [(s.series, purple, CGFloat(-1)), (s.series2, cyan, CGFloat(1))] {
                    let step = max(0, size.width - 6) / CGFloat(max(values.count - 1, 1))
                    var line = Path()
                    for (i, v) in values.enumerated() {
                        let p = CGPoint(x: 3 + CGFloat(i) * step, y: mid + direction * fraction(v) * max(0, mid - 4))
                        if i == 0 { line.move(to: p) } else { line.addLine(to: p) }
                    }
                    context.stroke(line, with: .color(color.opacity(0.35)), lineWidth: 1)
                    for (i, v) in values.enumerated() {
                        let x = 3 + CGFloat(i) * step
                        let y = mid + direction * fraction(v) * max(0, mid - 4)
                        context.fill(Path(ellipseIn: CGRect(x: x - 1.7, y: y - 1.7, width: 3.4, height: 3.4)), with: .color(color))
                    }
                }
            }
            .background { ChartGrid() }
            .frame(height: expanded ? 34 : 68)
            HStack {
                Text("قبل 30 ث")
                Spacer()
                Text("الآن")
            }
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(.white.opacity(0.50))
            .environment(\.layoutDirection, .leftToRight)
        }
        .modifier(IslandPanel(tint: purple))
    }

    private func metric(_ title: String, _ value: String, _ symbol: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Label(title, systemImage: symbol)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(color)
            Text(value)
                .font(.system(size: expanded ? 15 : 19, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
        }
    }
}

// MARK: - Charge: moving luminous marker

private struct ChargeCard: View {
    @Environment(\.isIslandExpanded) private var expanded
    var s: AlphaAttributes.ContentState

    var body: some View {
        let tint: Color = s.number <= 20 ? .red : .green
        VStack(alignment: .leading, spacing: 4) {
            if !expanded {
                IslandHeader(title: "الشحن", symbol: "bolt.fill", detail: s.value, tint: tint)
            }
            HStack(spacing: 8) {
                ChargeRail(level: s.number, charging: s.number2 > 0, compact: expanded)
                    .frame(maxWidth: .infinity)
                if s.number2 > 0 && s.label2 != "—" {
                    Text("≈ \(s.label2)")
                        .font(.system(size: expanded ? 13 : 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(tint)
                        .lineLimit(1)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            HStack {
                Label(s.number2 > 0 ? "يشحن" : "غير موصول", systemImage: s.number2 > 0 ? "bolt.fill" : "powerplug")
                    .foregroundStyle(tint)
                Spacer(minLength: 4)
                Text(s.label1 == "—" ? "البطارية" : s.label1)
                    .foregroundStyle(.white.opacity(0.65))
            }
            .font(.system(size: expanded ? 10 : 12, weight: .medium))
            .lineLimit(1)
        }
        .modifier(IslandPanel(tint: tint))
    }
}

private struct DriveCard: View {
    @Environment(\.isIslandExpanded) private var expanded
    var s: AlphaAttributes.ContentState
    var body: some View {
        VStack(spacing: 4) {
            if !expanded {
                IslandHeader(title: "القيادة", symbol: "car.fill", detail: "", tint: .orange)
            }
            if expanded { WideDriveInstrument(state: s) } else { DriveInstrument(state: s, compact: false) }
        }
        .modifier(IslandPanel(tint: .orange))
    }
}

// MARK: - Noise

private struct NoiseCard: View {
    @Environment(\.isIslandExpanded) private var expanded
    var s: AlphaAttributes.ContentState

    private func color(_ v: Double) -> Color {
        switch v * 120 {
        case ..<55: return .teal
        case ..<70: return .green
        case ..<80: return .yellow
        case ..<85: return .orange
        default: return .red
        }
    }

    var body: some View {
        let tint = color(s.number / 120)
        VStack(alignment: .leading, spacing: 5) {
            if !expanded {
                IslandHeader(title: "الضجيج", symbol: "waveform", detail: s.detail, tint: tint)
            }
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(Int(s.number))")
                    .font(.system(size: expanded ? 22 : 27, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                Text("ديسيبل").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.60))
                Spacer(minLength: 4)
                Text(s.label1)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
                    .lineLimit(1)
            }
            Canvas { context, size in
                let n = max(s.series.count, 24)
                let step = size.width / CGFloat(n)
                let width = max(1, step - 2)
                for i in 0..<n {
                    let rect = CGRect(x: CGFloat(i) * step + 1, y: 0, width: width, height: size.height)
                    context.fill(Path(roundedRect: rect, cornerRadius: width / 2), with: .color(.white.opacity(0.09)))
                    let index = i - (n - s.series.count)
                    if s.series.indices.contains(index) {
                        let v = s.series[index]
                        let h = max(3, size.height * fraction(v))
                        let active = CGRect(x: rect.minX, y: size.height - h, width: width, height: h)
                        context.fill(Path(roundedRect: active, cornerRadius: width / 2), with: .linearGradient(
                            Gradient(colors: [color(v), color(v).opacity(0.45)]),
                            startPoint: CGPoint(x: 0, y: active.minY), endPoint: CGPoint(x: 0, y: size.height)))
                    }
                }
            }
            .frame(height: expanded ? 34 : 62)
            HStack {
                Text("القياسات الأخيرة")
                Spacer()
                Text("الآن")
            }
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(.white.opacity(0.50))
            .environment(\.layoutDirection, .leftToRight)
        }
        .modifier(IslandPanel(tint: tint))
    }
}

// MARK: - Guardian

private struct GuardCard: View {
    @Environment(\.isIslandExpanded) private var expanded
    var s: AlphaAttributes.ContentState

    var body: some View {
        let color: Color = s.number == 2 ? .red : (s.number == 1 ? .indigo : .gray)
        VStack(alignment: .leading, spacing: 5) {
            if !expanded {
                IslandHeader(title: "حارس الهاتف", symbol: "lock.shield", detail: "", tint: color)
            }
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(RadialGradient(colors: [color.opacity(0.28), Color.clear],
                                                  center: .center, startRadius: 2, endRadius: 45))
                    ForEach(0..<4) { i in
                        Circle().stroke(color.opacity(0.48 - Double(i) * 0.10), lineWidth: 1)
                            .frame(width: CGFloat((expanded ? 24 : 32) + i * (expanded ? 14 : 16)),
                                   height: CGFloat((expanded ? 24 : 32) + i * (expanded ? 14 : 16)))
                    }
                    Image(systemName: s.number == 2 ? "exclamationmark.shield.fill" : "lock.shield.fill")
                        .font(.system(size: 25, weight: .medium))
                        .foregroundStyle(color)
                        .shadow(color: color.opacity(0.55), radius: 5)
                }
                .frame(width: expanded ? 68 : 86, height: expanded ? 68 : 86)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(s.value).font(.system(size: 21, weight: .bold))
                            .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 0)
                        Text(s.since, style: .timer)
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(color)
                    }
                    Text(s.detail).font(.system(size: 11)).foregroundStyle(.white.opacity(0.60))
                        .lineLimit(1).minimumScaleFactor(0.65)
                    Canvas { context, size in
                        let n = max(s.series.count, 1)
                        let step = size.width / CGFloat(n)
                        for (i, value) in s.series.enumerated() {
                            let h = max(2, size.height * fraction(value))
                            let rect = CGRect(x: CGFloat(i) * step, y: size.height - h,
                                              width: max(1, step - 2), height: h)
                            context.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(color))
                        }
                    }
                    .background { ChartGrid() }
                    .frame(height: expanded ? 20 : 30)
                }
            }
        }
        .modifier(IslandPanel(tint: color))
    }
}

// MARK: - Compass

private struct CompassCard: View {
    @Environment(\.isIslandExpanded) private var expanded
    var s: AlphaAttributes.ContentState

    var body: some View {
        VStack(spacing: 5) {
            if !expanded {
                IslandHeader(title: "البوصلة", symbol: "location.north.line", detail: s.value, tint: .orange)
            }
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 8) {
                    coordinate("خط العرض", s.label1)
                    coordinate("خط الطول", s.label2)
                }
                Spacer(minLength: 4)
                ZStack {
                    Circle().fill(.black)
                    Circle().strokeBorder(.white.opacity(0.17), lineWidth: 8)
                    Circle().strokeBorder(.orange.opacity(0.65), lineWidth: 1).padding(9)
                    Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.6).padding(25)
                    ForEach(0..<60) { i in
                        Rectangle()
                            .fill(i % 5 == 0 ? Color.white.opacity(0.85) : Color.white.opacity(0.25))
                            .frame(width: i % 5 == 0 ? 1.4 : 0.7, height: i % 5 == 0 ? 7 : 3)
                            .offset(y: expanded ? -30 : -41)
                            .rotationEffect(.degrees(Double(i) * 6))
                    }
                    ForEach(0..<4) { i in
                        Text(["ش", "ق", "ج", "غ"][i])
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(i == 0 ? Color.orange : Color.white)
                            .rotationEffect(.degrees(-Double(i) * 90 + s.number))
                            .offset(y: expanded ? -23 : -29)
                            .rotationEffect(.degrees(Double(i) * 90))
                    }
                    Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.6).padding(35)
                }
                .rotationEffect(.degrees(-s.number))
                .overlay {
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.orange)
                        .shadow(color: .orange.opacity(0.6), radius: 4)
                }
                .frame(width: expanded ? 72 : 94, height: expanded ? 72 : 94)
            }
        }
        .modifier(IslandPanel(tint: .orange))
    }

    private func coordinate(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.isEmpty ? "—" : value)
                .font(.system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.orange)
                .lineLimit(1).minimumScaleFactor(0.55)
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
        }
    }
}

// MARK: - NFC

private struct NFCCard: View {
    @Environment(\.isIslandExpanded) private var expanded
    var s: AlphaAttributes.ContentState

    var body: some View {
        let hasRead = !s.detail.isEmpty && s.detail != "—"
        let accent = hasRead ? Color.green : Color.cyan
        VStack(alignment: .leading, spacing: 5) {
            if !expanded {
                IslandHeader(title: "قارئ البطاقات", symbol: s.symbol, detail: "", tint: accent)
            }
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13)
                        .fill(LinearGradient(colors: [accent.opacity(0.23), accent.opacity(0.04)],
                                             startPoint: .topTrailing, endPoint: .bottomLeading))
                    RoundedRectangle(cornerRadius: 13)
                        .strokeBorder(accent.opacity(0.45), lineWidth: 0.8)
                    VStack(spacing: 4) {
                        Image(systemName: hasRead ? "checkmark.circle.fill" : "wave.3.right.circle")
                            .font(.system(size: 25, weight: .medium))
                            .foregroundStyle(accent)
                            .shadow(color: accent.opacity(0.4), radius: 5)
                        HStack(spacing: 3) {
                            ForEach(0..<3) { i in
                                Capsule()
                                    .fill(accent.opacity(0.3 + Double(i) * 0.22))
                                    .frame(width: 9, height: 2)
                            }
                        }
                    }
                }
                .frame(width: 80, height: expanded ? 58 : 66)
                VStack(alignment: .leading, spacing: 3) {
                    Text(s.value)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .contentTransition(.opacity)
                    Text(hasRead ? s.detail : "افتح التطبيق لقراءة بطاقة")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    HStack(spacing: 4) {
                        Circle().fill(accent).frame(width: 5, height: 5)
                        Text(hasRead ? "آخر قراءة" : "في وضع الاستعداد")
                        if hasRead {
                            Text(s.since, style: .relative).monospacedDigit()
                        }
                    }
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
        .modifier(IslandPanel(tint: accent))
    }
}

// MARK: - Default (Zapier)

private struct GenericCard: View {
    var s: AlphaAttributes.ContentState

    var body: some View {
        let tint = s.alert ? Color.red : Tint.color(s.tint)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(s.title, systemImage: s.symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                Spacer()
                Text(s.value).font(.title3.weight(.semibold).monospacedDigit())
            }
            if let progress = s.progress {
                ProgressView(value: min(max(progress, 0), 1)).tint(tint)
            }
            HStack {
                Text(s.detail).lineLimit(1)
                Spacer()
                Text(s.since, style: .timer).monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if !s.buttons.isEmpty {
                HStack(spacing: 8) {
                    ForEach(s.buttons, id: \.index) { button in
                        Button(intent: RunZapIntent(index: button.index)) {
                            Text(button.label)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(tint)
                    }
                }
            }
        }
    }
}


private struct SensorCard: View {
    @Environment(\.isIslandExpanded) private var expanded
    var s: AlphaAttributes.ContentState
    var body: some View {
        VStack(spacing: 4) {
            if !expanded {
                IslandHeader(title: s.title, symbol: s.symbol, detail: "", tint: Tint.color(s.tint))
            }
            WideSensorInstrument(state: s)
        }
        .modifier(IslandPanel(tint: Tint.color(s.tint)))
    }
}
