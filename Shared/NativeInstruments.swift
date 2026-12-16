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
// Calibrated phone inclination, not the vehicle's own suspension measurement.
struct AlphaTiltGauge: View {
    let angle: Double?
    var front = false
    var small = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var tint:Color { front ? .orange : .mint }
    var body: some View {
        let a = angle.map { min(max($0,-90),90) }
        ZStack {
            Canvas { context,size in
                let r = min(size.width,size.height)/2
                let c = CGPoint(x:size.width/2,y:size.height/2)
                for i in 0..<32 {
                    let theta = Double(i)*Double.pi/16 - Double.pi/2
                    let shift = (a ?? 0)*Double.pi/180
                    let t = theta+shift
                    let inner = r*(i%8 == 0 ? 0.72 : 0.80)
                    let outer = r*0.94
                    var tick = Path()
                    tick.move(to:CGPoint(x:c.x+CGFloat(cos(t))*inner,y:c.y+CGFloat(sin(t))*inner))
                    tick.addLine(to:CGPoint(x:c.x+CGFloat(cos(t))*outer,y:c.y+CGFloat(sin(t))*outer))
                    let active=a != nil && i>8 && i<24
                    let width:CGFloat=small ? 2.4 : 5
                    let tickColor=active ? tint.opacity(0.72+0.28*Double(i%4)/3) : Color.white.opacity(0.16)
                    context.stroke(tick,with:.color(tickColor),style:StrokeStyle(lineWidth:width,lineCap:.round))
                }
            }
            Image(front ? "AlphaCarFront" : "AlphaCarSide")
                .resizable().interpolation(.high).scaledToFit()
                .frame(width:small ? 34 : 69,height:small ? 26 : 48)
                .opacity(a == nil ? 0.46 : 1)
                .rotationEffect(.degrees(a ?? 0))
                .shadow(color:a == nil ? .clear : tint.opacity(0.22),radius:small ? 2 : 8,y:2)
        }
        .aspectRatio(1,contentMode:.fit)
        .animation(reduceMotion ? nil : .spring(response:0.32,dampingFraction:0.83),value:a)
        .accessibilityLabel(front ? "الميل الجانبي" : "الميل الطولي")
        .accessibilityValue(a.map { String(format:"%.0f°",$0) } ?? "غير متاح")
    }
}

// RSSI rings represent relative signal-strength groups only. Azimuth is a layout slot, not a location.
struct AlphaSignalRadar: View {
    let values:[Double]
    var small = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        GeometryReader { proxy in
            let side=min(proxy.size.width,proxy.size.height)
            let center=CGPoint(x:proxy.size.width/2,y:proxy.size.height/2)
            ZStack {
                Canvas { ctx,_ in
                    for i in 1...3 {
                        let radius=side*CGFloat(i)*0.145
                        let rect=CGRect(x:center.x-radius,y:center.y-radius,width:radius*2,height:radius*2)
                        ctx.stroke(Path(ellipseIn:rect),with:.color(Color.green.opacity(i==3 ? 0.35 : 0.22)),lineWidth:1)
                    }
                    var axis=Path()
                    axis.move(to:CGPoint(x:center.x-side*0.44,y:center.y))
                    axis.addLine(to:CGPoint(x:center.x+side*0.44,y:center.y))
                    axis.move(to:CGPoint(x:center.x,y:center.y-side*0.44))
                    axis.addLine(to:CGPoint(x:center.x,y:center.y+side*0.44))
                    ctx.stroke(axis,with:.color(.white.opacity(0.055)),lineWidth:1)
                }
                Circle().fill(RadialGradient(colors:[Color.green.opacity(0.19),.clear],center:.center,startRadius:0,endRadius:side*0.46))
                    .frame(width:side*0.90,height:side*0.90)
                Circle().fill(Color.cyan.opacity(0.10)).frame(width:side*0.21,height:side*0.21)
                Image(systemName:"iphone").font(.system(size:side*0.12,weight:.semibold)).foregroundStyle(.cyan)
                ForEach(Array(values.prefix(8).enumerated()),id:\.offset) { index,value in
                    let v=min(max(value,0),1)
                    let radius=side*(v >= 0.65 ? 0.17 : (v >= 0.40 ? 0.30 : 0.42))
                    let angle=Double(index)*2.39996323 - Double.pi/2
                    let color:Color = v >= 0.65 ? .green : (v >= 0.40 ? .yellow : .orange)
                    Circle().fill(color)
                        .frame(width:side*(small ? 0.09 : 0.047),height:side*(small ? 0.09 : 0.047))
                        .shadow(color:color.opacity(0.65),radius:small ? 2 : 5)
                        .position(x:center.x+CGFloat(cos(angle))*radius,y:center.y+CGFloat(sin(angle))*radius)
                }
            }
        }
        .aspectRatio(1,contentMode:.fit)
        .animation(reduceMotion ? nil : .easeInOut(duration:0.3),value:values)
        .accessibilityLabel("مجموعات قوة الإشارة، ليست مواقع حقيقية")
    }
}

struct AlphaSignalStrip: View {
    let values:[Double]
    var tint:Color = .cyan
    var body:some View {
        GeometryReader { proxy in
            HStack(alignment:.bottom,spacing:3) {
                ForEach(Array(values.suffix(16).enumerated()),id:\.offset) { _,value in
                    Capsule().fill(tint.opacity(0.88))
                        .frame(height:max(2,proxy.size.height*CGFloat(min(max(value,0),1))))
                        .frame(maxWidth:.infinity)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottom)
        }.accessibilityHidden(true)
    }
}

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
                if compact {
                    AlphaTiltGauge(angle:valid ? NativePrimary.pitch(state) : nil,small:true)
                } else {
                    HStack(spacing:18) {
                        VStack(spacing:6) {
                            AlphaTiltGauge(angle:valid ? NativePrimary.pitch(state) : nil)
                            Text("طولي").font(.caption).foregroundStyle(.secondary)
                        }
                        VStack(spacing:6) {
                            AlphaTiltGauge(angle:valid && NativePrimary.pitch(state) != nil ? state.number2 : nil,front:true)
                            Text("جانبي").font(.caption).foregroundStyle(.secondary)
                        }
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
                AlphaSignalRadar(values:valid ? state.series : [],small:compact)
            case "network":
                if valid && !state.series.isEmpty { AlphaSignalStrip(values:state.series) } else { systemSymbol("arrow.up.arrow.down") }
            case "magnetic":
                if valid && !state.series.isEmpty { AlphaSignalStrip(values:state.series,tint:.purple) } else { systemSymbol("waveform.path") }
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
                .frame(maxWidth:state.kind == "drive" ? 280 : 206)
                .frame(height:state.kind == "bluetooth" ? 206 : 138).padding(.top,7)
            Text(valid ? NativePrimary.value(state) : "—")
                .font(.system(size:48,weight:.semibold,design:.rounded).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.45)
                .contentTransition(.numericText())
            Text(NativePrimary.unit(state)).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            if state.kind == "bluetooth" { Text("قوة الإشارة • لا اتجاه جغرافي").font(.caption2).foregroundStyle(.secondary) }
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
    let state:AlphaAttributes.ContentState
    let mode:IslandMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var tint:Color { NativePrimary.color(state) }
    private func metric(_ value:String,_ title:String,_ color:Color = .white)->some View {
        VStack(spacing:3) {
            Text(value.isEmpty ? "—" : value)
                .font(.system(size:20,weight:.semibold,design:.rounded).monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText())
            Text(title).font(.system(size:10,weight:.medium)).foregroundStyle(.white.opacity(0.65))
                .lineLimit(1).minimumScaleFactor(0.65)
        }.frame(maxWidth:.infinity)
    }
    var body:some View {
        Group {
            switch state.kind {
            case "drive":
                HStack(spacing:8) {
                    VStack(spacing:3) {
                        AlphaTiltGauge(angle:NativePrimary.pitch(state),small:true).frame(width:53,height:53)
                        Text(NativePrimary.pitch(state) != nil ? state.label2 : "—").font(.caption.weight(.semibold)).foregroundStyle(.mint)
                        Text("طولي").font(.system(size:9)).foregroundStyle(.secondary)
                    }.frame(maxWidth:.infinity)
                    metric(state.value,state.value == "—" ? "بانتظار GPS" : "كم/س")
                    VStack(spacing:3) {
                        AlphaTiltGauge(angle:NativePrimary.pitch(state) != nil ? state.number2 : nil,front:true,small:true).frame(width:53,height:53)
                        Text(NativePrimary.pitch(state) != nil ? String(format:"%.0f°",state.number2) : "—").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                        Text("جانبي").font(.system(size:9)).foregroundStyle(.secondary)
                    }.frame(maxWidth:.infinity)
                }
            case "bluetooth":
                HStack(spacing:9) {
                    metric(state.value,"أجهزة تبث")
                    AlphaSignalRadar(values:state.series,small:true).frame(width:65,height:65)
                    metric(state.label1,"أقوى إشارة",.cyan)
                }
            case "charge":
                VStack(spacing:6) {
                    HStack(spacing:10) {
                        NativeInstrumentGraphic(state:state,valid:true,compact:true,animate:mode == .live).frame(width:48,height:40)
                        metric(state.value,"البطارية",tint)
                        metric(state.label1,"القدرة")
                    }
                    ProgressView(value:min(max(state.number/100,0),1))
                        .tint(tint)
                        .padding(.horizontal,6)
                }
            case "network","magnetic","noise":
                HStack(spacing:8) {
                    metric(NativePrimary.value(state),NativePrimary.unit(state))
                    if !state.series.isEmpty {
                        AlphaSignalStrip(values:state.series,tint:tint).frame(width:64,height:35)
                    } else { NativeInstrumentGraphic(state:state,valid:true,compact:true,animate:mode == .live).frame(width:44,height:42) }
                    if let item=NativePrimary.secondary(state).first { metric(item.1,item.0,tint) }
                }
            default:
                HStack(spacing:8) {
                    metric(NativePrimary.value(state),NativePrimary.unit(state))
                    NativeInstrumentGraphic(state:state,valid:true,compact:true,animate:mode == .live)
                        .frame(width:53,height:53)
                    if let item=NativePrimary.secondary(state).first { metric(item.1,item.0,tint) }
                }
            }
        }
        .padding(.horizontal,8)
        .frame(maxWidth:.infinity,minHeight:65)
        .opacity(mode == .snapshot ? 0.72 : 1)
        .animation(reduceMotion || mode != .live ? nil : .easeInOut(duration:0.25),value:NativePrimary.value(state))
    }
}
