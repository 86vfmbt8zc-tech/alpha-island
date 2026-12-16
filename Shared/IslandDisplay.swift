import SwiftUI

enum IslandDisplay {
    static func title(_ state:AlphaAttributes.ContentState)->String {
        switch state.kind {
        case "guardian":return "الحارس"
        case "nfc":return "البطاقات"
        case "bluetooth":return "الرادار"
        case "barometer":return "الضغط"
        case "magnetic":return "المغناطيس"
        case "thermal":return "الحرارة"
        case "force":return "التسارع"
        case "steps":return "النشاط"
        case "vibration":return "الاهتزاز"
        case "lidar":return "العمق"
        case "soundAI":return "الصوت"
        case "navigation":return "الملاحة"
        case "vision":return "الرؤية"
        case "uwb":return "UWB"
        case "systemMonitor":return "النظام"
        case "horizon":return "الأفق"
        case "internetPro":return "الإنترنت"
        case "spectrum":return "الترددات"
        case "trip":return "الرحلة"
        case "zapier":return "الأتمتة"
        default:return state.title
        }
    }
    static func statusIcon(_ mode:IslandMode)->String {
        switch mode {
        case .live:return "circle.fill"
        case .waiting:return "hourglass"
        case .paused:return "pause.circle"
        case .snapshot:return "clock"
        case .ready:return "circle"
        case .unavailable:return "exclamationmark.circle"
        case .result:return "checkmark.circle.fill"
        }
    }
    static func statusColor(_ mode:IslandMode)->Color {
        switch mode {
        case .live,.result:return .green
        case .snapshot,.waiting:return .orange
        case .unavailable:return .red
        case .paused,.ready:return .white.opacity(0.55)
        }
    }
    static func color(_ state:AlphaAttributes.ContentState,_ mode:IslandMode)->Color {
        switch mode {
        case .live:return state.alert ? .red : NativePrimary.color(state)
        case .result:return Tint.color(state.tint)
        case .ready:return state.kind == "zapier" ? .orange : .white.opacity(0.6)
        default:return statusColor(mode)
        }
    }
    static func expandedValue(_ state:AlphaAttributes.ContentState)->String {
        switch state.kind {
        case "drive":return state.value == "—" ? NativePrimary.value(state) : state.value+" كم/س"
        case "steps":return state.value+" خطوة"
        case "bluetooth":return state.value+" جهاز"
        case "magnetic":return state.value+" µT"
        case "barometer":return state.value+" hPa"
        case "force","vibration":return state.value+" g"
        case "spectrum":return state.value == "هادئ" ? state.value : state.value+" Hz"
        case "lidar":return state.value+" م"
        default:return state.value
        }
    }
    static func compactValue(_ state:AlphaAttributes.ContentState,_ mode:IslandMode)->String {
        if state.kind == "nfc" {
            switch mode {
            case .result: return state.symbol == "checkmark.circle.fill" ? "✓" : "بطاقة"
            case .waiting: return "فحص"
            case .unavailable: return "تعذّر"
            case .paused: return "افتح"
            default: return "NFC"
            }
        }
        switch mode {
        case .waiting:return "…"
        case .paused:return "افتح"
        case .unavailable:return "—"
        case .ready:return state.kind == "zapier" ? "\(state.buttons.count)" : "جاهز"
        default:break
        }
        switch state.kind {
        case "noise":return "\(Int(state.number)) dB"
        case "drive":return state.value == "—" ? NativePrimary.value(state) : state.value+" كم/س"
        case "network":return state.label1.isEmpty ? state.value : state.label1
        case "spectrum":return state.value == "هادئ" ? state.value : state.value+" Hz"
        case "lidar":return state.value+" م"
        case "internetPro":return state.value == "—" ? state.label2.replacingOccurrences(of:"تنزيل ",with:"") : state.value
        default:return state.value
        }
    }
}
struct IslandCompactReadout: View {
    let state:AlphaAttributes.ContentState
    let mode:IslandMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        let value=IslandDisplay.compactValue(state,mode)
        HStack(spacing:3) {
            if mode == .snapshot {
                Image(systemName:"clock").font(.system(size:9,weight:.medium))
            }
            Text(value)
                .font(.system(size:12,weight:.semibold).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.5)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .easeInOut(duration:0.22),value:value)
        }
        .foregroundStyle(IslandDisplay.color(state,mode))
        .frame(maxWidth:70)
        .accessibilityLabel(mode.title+"، "+value)
    }
}
