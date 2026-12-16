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
                .activityBackgroundTint(Color.black.opacity(0.6))
                .activitySystemActionForegroundColor(.green)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(state.level)%", systemImage: "bolt.fill")
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.green)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.watts.map { "\($0) W" } ?? "— W")
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        ProgressView(value: Double(state.level), total: 100)
                            .tint(.green)
                        HStack {
                            Label(stepText(state), systemImage: "speedometer")
                            Spacer()
                            if state.level < 100 {
                                Label {
                                    Text(state.lastStepAt, style: .timer)
                                } icon: {
                                    Image(systemName: "timer")
                                }
                            }
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(.green)
            } compactTrailing: {
                Text("\(state.level)%")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.green)
            } minimal: {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(.green)
            }
            .keylineTint(.green)
        }
    }
}

private struct LockScreenView: View {
    var state: AlphaAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("\(state.level)%", systemImage: "bolt.fill")
                    .font(.title2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.green)
                Spacer()
                Text(state.watts.map { "\($0) W" } ?? "— W")
                    .font(.title2.weight(.semibold).monospacedDigit())
            }
            ProgressView(value: Double(state.level), total: 100)
                .tint(.green)
            HStack {
                Text(stepText(state))
                Spacer()
                Text(leftText(state))
            }
            .font(.footnote.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .padding(16)
    }
}
