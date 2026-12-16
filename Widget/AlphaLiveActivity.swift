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
            LockScreenView(state: context.state)
                .activityBackgroundTint(context.state.alert ? Color.red.opacity(0.35) : Color.black.opacity(0.55))
                .activitySystemActionForegroundColor(Tint.color(context.state.tint))
        } dynamicIsland: { context in
            let s = context.state
            let tint = s.alert ? Color.red : Tint.color(s.tint)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(s.title, systemImage: s.symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(s.value)
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    BottomView(state: s, tint: tint)
                        .padding(.horizontal, 4)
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

private struct BottomView: View {
    var state: AlphaAttributes.ContentState
    var tint: Color

    var body: some View {
        VStack(spacing: 8) {
            if let progress = state.progress {
                ProgressView(value: min(max(progress, 0), 1))
                    .tint(tint)
            }
            HStack {
                Text(state.detail)
                    .lineLimit(1)
                Spacer()
                Text(state.since, style: .timer)
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if !state.buttons.isEmpty {
                HStack(spacing: 8) {
                    ForEach(state.buttons, id: \.index) { button in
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

private struct LockScreenView: View {
    var state: AlphaAttributes.ContentState

    var body: some View {
        let tint = state.alert ? Color.red : Tint.color(state.tint)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(state.title, systemImage: state.symbol)
                    .font(.headline)
                    .foregroundStyle(tint)
                Spacer()
                Text(state.value)
                    .font(.title2.weight(.semibold).monospacedDigit())
            }
            BottomView(state: state, tint: tint)
        }
        .padding(16)
    }
}
