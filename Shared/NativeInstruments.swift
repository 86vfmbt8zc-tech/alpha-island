import SwiftUI

// The same instrument is used in the app, Lock Screen and expanded island.
// No simulated sensor values and no repeating animation in a Live Activity.
enum NativePrimary {
    static let kinds:Set<String> = ["drive","bluetooth","steps","charge","network","magnetic","trip","noise"]
    static func color(_ s:AlphaAttributes.ContentState)->Color {
        switch s.kind {
        case "drive":return .mint
        case "bluetooth":return .blue
        case "steps":return .green
        case "charge":return s.number <= 20 && s.value != "—" ? .red : .green
        case "network":return .cyan
        case "magnetic":return .purple
        case "trip":return .mint
        case "noise":return s.alert ? .orange : .pink
        default:return Tint.color(s.tint)
        }
    }
    static func value(_ s:AlphaAttributes.ContentState)->String {
        if s.kind == "drive",s.value == "—",let pitch=pitch(s) { return String(format:"%.0f°",pitch) }
        guard s.value != "—",!s.value.isEmpty else { return "—" }
        switch s.kind {
        case "noise":return "\(Int(s.number.rounded()))"
        case "network":return s.label1.isEmpty ? s.value : s.label1
        default:return s.value
        }
    }
    static func unit(_ s:AlphaAttributes.ContentState)->String {
        switch s.kind {
        case "drive":return s.value == "—" && pitch(s) != nil ? "الميل الطولي" : "كم/س"
        case "bluetooth":return "جهاز قريب"
        case "steps":return "خطوة اليوم"
        case "charge":return s.number2>0 ? "يشحن" : "البطارية"
        case "network":return "التنزيل الحالي"
        case "magnetic":return "µT"
        case "trip":return "مسافة الرحلة"
        case "noise":return "ديسيبل تقريبي"
        default:return s.title
        }
    }
    static func secondary(_ s:AlphaAttributes.ContentState)->[(String,String)] {
        switch s.kind {
        case "drive":return [("الارتفاع",s.label1),s.value == "—" ? ("الميل الجانبي",pitch(s) != nil ? String(format:"%.0f°",s.number2) : "—") : ("الميل الطولي",s.label2)]
        case "bluetooth":return [("أقوى إشارة",s.label1)]
        case "steps":return [("المسافة",s.label1),("الطوابق",s.label2)]
        case "charge":return [("القدرة",s.label1),("حتى الامتلاء",s.number2>0 ? s.label2 : "—")]
        case "network":return [("الرفع",s.label2),("الاتصال",s.detail)]
        case "magnetic":return [("المجال",SensorGuide.read(s).title)]
        case "trip":return [("أعلى سرعة",s.label1.replacingOccurrences(of:"الأعلى ",with:"")),("المسار",s.label2)]
        case "noise":return [("المستوى",s.label1)]
        default:return []
        }
    }
    static func pitch(_ s:AlphaAttributes.ContentState)->Double? {
        let v=s.label2.replacingOccurrences(of:"°",with:"").trimmingCharacters(in:.whitespacesAndNewlines)
        guard let n=Double(v),n.isFinite else { return nil }
        return max(-90,min(90,n))
    }
}

// Apple system symbols and SwiftUI's own gauge styles; no imported Apple app screenshots.
struct NativeInstrumentGraphic: View {
    let state: AlphaAttributes.ContentState
    let valid: Bool
    var compact = false
    var animate = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var color: Color { NativePrimary.color(state) }
    private var fraction: Double? {
        guard valid else { return nil }
        switch state.kind {
        case "charge": return state.number / 100
        case "steps": return state.progress
        case "noise": return state.number / 120
        default: return nil
        }
    }
    private var batterySymbol: String {
        guard valid else { return "battery.0percent" }
        if state.number2 > 0 { return "battery.100percent.bolt" }
        switch state.number {
        case 0..<12.5: return "battery.0percent"
        case 12.5..<37.5: return "battery.25percent"
        case 37.5..<62.5: return "battery.50percent"
        case 62.5..<87.5: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
    var body: some View {
        Group {
            switch state.kind {
            case "drive":
                let pitch = valid ? NativePrimary.pitch(state) : nil
                VStack(spacing: compact ? 3 : 9) {
                    Image(systemName: "car.side.fill")
                        .font(.system(size: compact ? 30 : 83, weight: .regular))
                        .rotationEffect(.degrees(pitch ?? 0))
                        .foregroundStyle(pitch != nil ? Color.primary : Color.secondary)
                    if let pitch {
                        Text(String(format: "%.0f°", pitch))
                            .font(compact ? .caption2.weight(.medium) : .title2.weight(.medium))
                            .foregroundStyle(color)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                }
            case "charge":
                Image(systemName: batterySymbol)
                    .font(.system(size: compact ? 40 : 102, weight: .regular))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(valid ? color : .secondary)
            case "steps", "noise":
                if let fraction, fraction.isFinite {
                    Gauge(value: min(max(fraction, 0), 1)) {
                        Image(systemName: state.kind == "noise" ? "ear" : "figure.walk")
                    } currentValueLabel: {
                        Image(systemName: state.kind == "noise" ? "ear" : "figure.walk")
                            .font(.system(size: compact ? 18 : 24, weight: .medium))
                    }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .tint(color)
                    .scaleEffect(compact ? 1 : 2.25)
                } else {
                    systemSymbol(state.kind == "noise" ? "ear" : "figure.walk")
                }
            case "bluetooth":
                // Symbol indicates scanning, never a measured direction or distance.
                systemSymbol("antenna.radiowaves.left.and.right")
            case "network":
                systemSymbol("arrow.up.arrow.down")
            case "magnetic":
                systemSymbol("waveform.path")
            case "trip":
                systemSymbol("location.fill")
            default:
                systemSymbol(state.symbol)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(reduceMotion || !animate ? nil : .easeInOut(duration: 0.25), value: state.label2)
        .animation(reduceMotion || !animate ? nil : .easeInOut(duration: 0.25), value: state.progress)
        .accessibilityHidden(true)
    }
    private func systemSymbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: compact ? 31 : 78, weight: .regular))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(valid ? color : .secondary)
    }
}

struct NativeHero:View {
    let state:AlphaAttributes.ContentState
    let valid:Bool
    var body:some View {
        VStack(spacing:11) {
            NativeInstrumentGraphic(state:state,valid:valid)
                .frame(width:172,height:172).padding(.top,7)
            Text(valid ? NativePrimary.value(state) : "—")
                .font(.system(size:48,weight:.semibold,design:.rounded).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.45)
                .contentTransition(.numericText())
            Text(NativePrimary.unit(state)).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            if valid {
                HStack(spacing:8) {
                    ForEach(Array(NativePrimary.secondary(state).enumerated()),id:\.offset) { _,item in
                        VStack(spacing:5) {
                            Text(item.1.isEmpty ? "—" : item.1).font(.system(size:16,weight:.semibold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.5)
                            Text(item.0).font(.caption2).foregroundStyle(.secondary)
                        }.frame(maxWidth:.infinity)
                    }
                }.padding(.top,4)
            } else {
                Text(state.detail.isEmpty ? "بانتظار القياس" : state.detail)
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }.frame(maxWidth:.infinity).padding(.vertical,10)
    }
}

struct NativeIslandPrimary: View {
    let state: AlphaAttributes.ContentState
    let mode: IslandMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let details = NativePrimary.secondary(state).filter { !$0.1.isEmpty && $0.1 != "—" }
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(NativePrimary.value(state))
                        .font(.system(size: 30, weight: .semibold).monospacedDigit())
                        .lineLimit(1).minimumScaleFactor(0.55)
                        .contentTransition(.numericText())
                    if state.kind != "charge" && state.kind != "trip" {
                        Text(NativePrimary.unit(state))
                            .font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1).minimumScaleFactor(0.65)
                    }
                }
                if !details.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            ForEach(Array(details.prefix(2).enumerated()), id: \.offset) { _, item in
                                Text(item.0 + " " + item.1)
                                    .font(.caption2.weight(.medium)).lineLimit(1).fixedSize()
                            }
                        }
                        Text(details[0].0 + " " + details[0].1)
                            .font(.caption2.weight(.medium)).lineLimit(1)
                    }
                    .foregroundStyle(.secondary)
                } else {
                    Text(NativePrimary.unit(state)).font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            NativeInstrumentGraphic(state: state, valid: true, compact: true, animate: mode == .live)
                .frame(width: 58, height: 58)
                .opacity(mode == .snapshot ? 0.55 : 1)
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, minHeight: 62)
        .animation(reduceMotion || mode != .live ? nil : .easeInOut(duration: 0.25), value: NativePrimary.value(state))
    }
}
