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
        } dynamicIsland: { context in
            let s = context.state
            let tint = s.alert ? Color.red : Tint.color(s.tint)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    ExpandedCard(state: s)
                        .padding(.horizontal, 6)
                        .padding(.bottom, 4)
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
                    .frame(maxWidth: 64)
            } minimal: {
                Image(systemName: s.symbol)
                    .foregroundStyle(tint)
            }
            .keylineTint(tint)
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
        default: GenericCard(s: state)
        }
    }
}

// MARK: - Network: up/down numbers over a dot chart

private struct NetworkCard: View {
    var s: AlphaAttributes.ContentState
    let purple = Color(red: 0.78, green: 0.45, blue: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Label(s.label1, systemImage: "arrow.down")
                    .foregroundStyle(purple)
                Label(s.label2, systemImage: "arrow.up")
                    .foregroundStyle(.white)
                Spacer()
                Text(s.detail).foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .labelStyle(.titleAndIcon)
            GeometryReader { geo in
                let n = max(s.series.count, 1)
                let step = geo.size.width / CGFloat(max(n - 1, 1))
                let mid = geo.size.height / 2
                ZStack {
                    ForEach(0..<n, id: \.self) { i in
                        Rectangle().fill(.white.opacity(0.08))
                            .frame(width: 1)
                            .position(x: CGFloat(i) * step, y: mid)
                    }
                    Rectangle().fill(.white.opacity(0.25)).frame(height: 1).position(x: geo.size.width / 2, y: mid)
                    ForEach(Array(s.series.enumerated()), id: \.offset) { i, v in
                        Circle().fill(purple).frame(width: 4, height: 4)
                            .position(x: CGFloat(i) * step, y: mid - CGFloat(v) * (mid - 3))
                    }
                    ForEach(Array(s.series2.enumerated()), id: \.offset) { i, v in
                        Circle().fill(.white).frame(width: 4, height: 4)
                            .position(x: CGFloat(i) * step, y: mid + CGFloat(v) * (mid - 3))
                    }
                }
            }
            .frame(height: 56)
            HStack {
                Text("قبل 30 ث")
                Spacer()
                Text("الآن")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Charge: big ring with side values

private struct ChargeCard: View {
    var s: AlphaAttributes.ContentState

    var body: some View {
        HStack(spacing: 16) {
            SideValue(title: "القدرة", value: s.label1, symbol: "bolt.fill", color: .green)
            Spacer()
            ZStack {
                Circle().stroke(.white.opacity(0.12), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: s.number / 100)
                    .stroke(.green, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Image(systemName: s.number2 > 0 ? "bolt.fill" : "battery.75percent")
                        .font(.caption)
                        .foregroundStyle(.green)
                    Text("\(Int(s.number))%")
                        .font(.title3.weight(.bold).monospacedDigit())
                }
            }
            .frame(width: 76, height: 76)
            Spacer()
            SideValue(title: s.number2 > 0 ? "حتى 100%" : "الشاحن", value: s.label2, symbol: s.number2 > 0 ? "clock.fill" : "powerplug", color: .white)
        }
    }
}

private struct SideValue: View {
    var title: String
    var value: String
    var symbol: String
    var color: Color

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(value)
                .font(.headline.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(width: 70)
    }
}

// MARK: - Noise: UV-style coloured bars

private struct NoiseCard: View {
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
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(Int(s.number))")
                    .font(.title.weight(.bold).monospacedDigit())
                Text("ديسيبل").font(.subheadline.weight(.semibold))
                Text(s.label1).font(.subheadline).foregroundStyle(color(s.number / 120))
                Spacer()
                Text(s.detail).font(.caption).foregroundStyle(.secondary)
            }
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(s.series.enumerated()), id: \.offset) { _, v in
                    ZStack(alignment: .bottom) {
                        Capsule().fill(.white.opacity(0.08))
                        Capsule().fill(color(v)).frame(height: max(4, 54 * v))
                    }
                    .frame(height: 54)
                }
            }
        }
    }
}

// MARK: - Guard: concentric rings + state

private struct GuardCard: View {
    var s: AlphaAttributes.ContentState

    var body: some View {
        let color: Color = s.number == 2 ? .red : (s.number == 1 ? .indigo : .gray)
        HStack(spacing: 14) {
            ZStack {
                ForEach(0..<3) { i in
                    Circle()
                        .stroke(color.opacity(0.25 + Double(i) * 0.2), lineWidth: 2)
                        .frame(width: CGFloat(30 + i * 20), height: CGFloat(30 + i * 20))
                }
                Image(systemName: s.number == 2 ? "exclamationmark.shield.fill" : "lock.shield.fill")
                    .font(.title2)
                    .foregroundStyle(color)
            }
            .frame(width: 76, height: 76)
            VStack(alignment: .leading, spacing: 4) {
                Text(s.value).font(.title2.weight(.bold))
                Text(s.detail).font(.subheadline).foregroundStyle(.secondary)
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(Array(s.series.enumerated()), id: \.offset) { _, v in
                        Capsule().fill(color).frame(width: 3, height: max(2, 18 * v))
                    }
                }
                .frame(height: 18, alignment: .bottom)
            }
            Spacer()
            Text(s.since, style: .timer)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Compass: coordinates + dial

private struct CompassCard: View {
    var s: AlphaAttributes.ContentState

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(s.label1.isEmpty ? "—" : s.label1)
                        .font(.headline.monospacedDigit()).foregroundStyle(.orange)
                    Text("خط العرض").font(.caption2).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(s.label2.isEmpty ? "—" : s.label2)
                        .font(.headline.monospacedDigit()).foregroundStyle(.orange)
                    Text("خط الطول").font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer()
            ZStack {
                Circle().fill(.white)
                Circle().stroke(.black.opacity(0.15), lineWidth: 1).padding(10)
                ForEach(0..<4) { i in
                    Text(["ش", "ق", "ج", "غ"][i])
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(i == 0 ? .red : .black)
                        .offset(y: -30)
                        .rotationEffect(.degrees(Double(i) * 90))
                }
                Image(systemName: "location.north.fill")
                    .foregroundStyle(.red)
                    .rotationEffect(.degrees(s.number))
            }
            .rotationEffect(.degrees(-s.number))
            .frame(width: 80, height: 80)
        }
    }
}

// MARK: - Default (NFC, Zapier)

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
