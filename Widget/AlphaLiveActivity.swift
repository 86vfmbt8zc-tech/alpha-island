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
            LockScreenView(state: context.state, name: context.attributes.name)
                .activityBackgroundTint(AlphaColors.royal)
                .activitySystemActionForegroundColor(AlphaColors.gold)
        } dynamicIsland: { context in
            let state = context.state
            let ring = state.ringStart...state.ringEnd
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.name)
                        .font(.headline)
                        .foregroundStyle(AlphaColors.gold)
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    AlphaMark(size: 46, angle: state.angle, ring: ring)
                        .padding(.top, 4)
                }
            } compactLeading: {
                AlphaMark(size: 22, angle: state.angle, ring: ring)
            } compactTrailing: {
                Text(context.attributes.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AlphaColors.gold)
            } minimal: {
                AlphaMark(size: 22, angle: state.angle, ring: ring)
            }
            .keylineTint(AlphaColors.gold)
        }
    }
}

private struct LockScreenView: View {
    var state: AlphaAttributes.ContentState
    var name: String

    var body: some View {
        HStack(spacing: 14) {
            AlphaMark(size: 44, angle: state.angle, ring: state.ringStart...state.ringEnd)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.headline)
                    .foregroundStyle(AlphaColors.gold)
                Text(state.status)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
            }
            Spacer()
        }
        .padding(16)
    }
}
