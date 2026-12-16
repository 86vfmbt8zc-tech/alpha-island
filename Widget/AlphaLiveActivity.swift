import ActivityKit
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
            LockScreenView(state: context.state)
                .activityBackgroundTint(AlphaColors.royal)
                .activitySystemActionForegroundColor(AlphaColors.gold)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(state.level)%", systemImage: "bolt.fill")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(AlphaColors.gold)
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.watts.map { "≈\($0)W" } ?? "يقيس…")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 14) {
                        AlphaMark(size: 46, angle: state.angle, level: state.level)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(stepText(state))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.white)
                            Text(leftText(state))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(AlphaColors.gold)
            } compactTrailing: {
                Text("\(state.level)%")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(AlphaColors.gold)
            } minimal: {
                AlphaMark(size: 22, angle: state.angle, level: state.level)
            }
            .keylineTint(AlphaColors.gold)
        }
    }
}

private struct LockScreenView: View {
    var state: AlphaAttributes.ContentState

    var body: some View {
        HStack(spacing: 14) {
            AlphaMark(size: 48, angle: state.angle, level: state.level)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(state.level)%  ·  \(state.watts.map { "≈\($0)W" } ?? "يقيس…")")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(AlphaColors.gold)
                Text(stepText(state))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.8))
                Text(leftText(state))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
            }
            Spacer()
        }
        .padding(16)
    }
}
