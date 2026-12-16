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

struct NativeInstrumentGraphic:View {
    let state:AlphaAttributes.ContentState
    let valid:Bool
    var compact=false
    var animate=true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var color:Color { NativePrimary.color(state) }
    private var fraction:Double? {
        guard valid else { return nil }
        switch state.kind {
        case "charge":return state.number/100
        case "steps":return state.progress
        case "noise":return state.number/120
        default:return nil
        }
    }
    var body:some View {
        Group {
            switch state.kind {
            case "drive":drive
            case "bluetooth":radar
            case "network","magnetic":trace
            case "charge":battery
            case "steps","noise":ring
            case "trip":trip
            default:ring
            }
        }
        .aspectRatio(1,contentMode:.fit)
        .animation(reduceMotion || !animate ? nil : .spring(response:0.35,dampingFraction:0.82),value:state.number)
        .animation(reduceMotion || !animate ? nil : .spring(response:0.35,dampingFraction:0.82),value:state.label2)
        .animation(reduceMotion || !animate ? nil : .easeInOut(duration:0.28),value:state.progress)
        .animation(reduceMotion || !animate ? nil : .easeInOut(duration:0.28),value:state.series)
        .accessibilityHidden(true)
    }
    private var drive:some View {
        let pitch=NativePrimary.pitch(state)
        let angle=valid ? pitch ?? 0 : 0
        return ZStack {
            NativeTicks(tint:color,fraction:nil,angle:angle,showValue:valid && pitch != nil)
            Image(systemName:"car.side.fill")
                .resizable().scaledToFit().frame(maxWidth:compact ? 36 : 105,maxHeight:compact ? 22 : 61)
                .foregroundStyle(valid && pitch != nil ? Color.white : Color.white.opacity(0.35))
                .rotationEffect(.degrees(angle))
                .shadow(color:valid && pitch != nil ? color.opacity(0.28) : .clear,radius:compact ? 3 : 12)
        }
    }
    private var radar:some View {
        // RSSI magnitude only. A Bluetooth scan cannot determine a bearing.
        ZStack {
            Circle().strokeBorder(.white.opacity(0.10),lineWidth:compact ? 3 : 8)
            Circle().strokeBorder(color.opacity(0.11),lineWidth:1).padding(compact ? 9 : 26)
            Circle().strokeBorder(color.opacity(0.10),lineWidth:1).padding(compact ? 16 : 51)
            if valid && !state.series.isEmpty {
                NativeBars(values:Array(state.series.prefix(8)),tint:color)
                    .padding(.horizontal,compact ? 10 : 34)
                    .padding(.vertical,compact ? 15 : 49)
            } else {
                Image(systemName:"antenna.radiowaves.left.and.right")
                    .font(.system(size:compact ? 21 : 47,weight:.medium))
                    .foregroundStyle(color.opacity(valid ? 0.8 : 0.40))
            }
        }
    }
    private var ring:some View {
        ZStack {
            Circle().strokeBorder(color.opacity(0.13),lineWidth:compact ? 5 : 13)
            if let fraction,fraction.isFinite {
                Circle().trim(from:0,to:CGFloat(min(max(fraction,0),1)))
                    .stroke(AngularGradient(colors:[color.opacity(0.65),color,color],center:.center,startAngle:.degrees(0),endAngle:.degrees(360)),style:StrokeStyle(lineWidth:compact ? 5 : 13,lineCap:.round))
                    .rotationEffect(.degrees(-90))
                    .padding(compact ? 2.5 : 6.5)
                    .shadow(color:color.opacity(0.35),radius:compact ? 3 : 10)
            }
            Image(systemName:state.kind == "noise" ? "waveform" : state.symbol)
                .font(.system(size:compact ? 22 : 55,weight:.medium))
                .foregroundStyle(color.opacity(valid ? 1 : 0.38))
        }
    }
    private var battery:some View {
        GeometryReader { g in
            let width=g.size.width*0.84
            let height=g.size.height*0.47
            let fraction=valid ? CGFloat(min(max(state.number/100,0),1)) : 0
            ZStack {
                HStack(spacing:3) {
                    ZStack(alignment:.leading) {
                        RoundedRectangle(cornerRadius:compact ? 6 : 14).strokeBorder(color.opacity(0.45),lineWidth:compact ? 1.5 : 3)
                        RoundedRectangle(cornerRadius:compact ? 3 : 8)
                            .fill(LinearGradient(colors:[color.opacity(0.55),color],startPoint:.bottomLeading,endPoint:.topTrailing))
                            .frame(width:max(0,(width-8)*fraction))
                            .padding(4)
                    }.frame(width:width,height:height)
                    Capsule().fill(color.opacity(0.45)).frame(width:compact ? 3 : 6,height:height*0.38)
                }
                if valid && state.number2>0 {
                    Image(systemName:"bolt.fill").font(.system(size:compact ? 18 : 48,weight:.bold))
                        .foregroundStyle(.white).shadow(color:.black.opacity(0.3),radius:2)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }.environment(\.layoutDirection,.leftToRight)
    }
    private var trace:some View {
        ZStack {
            RoundedRectangle(cornerRadius:compact ? 13 : 30).fill(color.opacity(0.065))
            if valid && !state.series.isEmpty {
                NativeTrace(values:state.series,tint:color)
                    .padding(compact ? 8 : 23)
            } else {
                Image(systemName:state.symbol).font(.system(size:compact ? 24 : 56,weight:.medium))
                    .foregroundStyle(color.opacity(valid ? 1 : 0.4))
            }
        }
    }
    private var trip:some View {
        ZStack {
            RoundedRectangle(cornerRadius:compact ? 13 : 30).fill(color.opacity(0.08))
            if valid && state.series.count>1 {
                NativeTrace(values:state.series,tint:color).padding(compact ? 8 : 25)
            } else {
                Image(systemName:"map.fill").font(.system(size:compact ? 25 : 55,weight:.medium))
                    .foregroundStyle(color.opacity(valid ? 1 : 0.4))
            }
        }
    }
}

private struct NativeTicks:View {
    let tint:Color
    let fraction:Double?
    let angle:Double
    let showValue:Bool
    var body:some View {
        Canvas { context,size in
            let center=CGPoint(x:size.width/2,y:size.height/2)
            let r=min(size.width,size.height)*0.43
            let step=Double.pi/15
            for i in 0..<30 {
                let a=Double(i)*step-Double.pi/2
                let degrees=Double(i)*12-90
                let rad=Double.pi/180
                let active=showValue && sin((degrees-angle)*rad)>=0
                let major=i%5==0
                let len=r*(major ? 0.21 : 0.14)
                let dx=CGFloat(cos(a)),dy=CGFloat(sin(a))
                var p=Path()
                p.move(to:CGPoint(x:center.x+dx*(r-len),y:center.y+dy*(r-len)))
                p.addLine(to:CGPoint(x:center.x+dx*r,y:center.y+dy*r))
                context.stroke(p,with:.color(active ? tint : Color.white.opacity(0.17)),style:StrokeStyle(lineWidth:max(1.3,r*0.055),lineCap:.round))
            }
        }
    }
}

private struct NativeBars:View {
    let values:[Double]
    let tint:Color
    var body:some View {
        GeometryReader { g in
            HStack(alignment:.bottom,spacing:3) {
                ForEach(Array(values.enumerated()),id:\.offset) { _,v in
                    let h=g.size.height*CGFloat(v.isFinite ? min(max(v,0.06),1) : 0.06)
                    Capsule().fill(LinearGradient(colors:[tint.opacity(0.5),tint],startPoint:.bottom,endPoint:.top))
                        .frame(height:max(2,h)).frame(maxWidth:.infinity)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottom)
        }.environment(\.layoutDirection,.leftToRight)
    }
}

private struct NativeTrace:View {
    let values:[Double]
    let tint:Color
    var body:some View {
        Canvas { context,size in
            guard values.count>1 else { return }
            let step=size.width/CGFloat(values.count-1)
            var p=Path()
            for (i,v) in values.enumerated() {
                let safe=v.isFinite ? min(max(v,0),1) : 0
                let y=2+(size.height-4)*(1-CGFloat(safe))
                let pt=CGPoint(x:CGFloat(i)*step,y:y)
                if i==0 { p.move(to:pt) } else { p.addLine(to:pt) }
            }
            var fill=p
            fill.addLine(to:CGPoint(x:size.width,y:size.height))
            fill.addLine(to:CGPoint(x:0,y:size.height));fill.closeSubpath()
            context.fill(fill,with:.linearGradient(Gradient(colors:[tint.opacity(0.3),.clear]),startPoint:CGPoint(x:0,y:0),endPoint:CGPoint(x:0,y:size.height)))
            context.stroke(p,with:.color(tint),style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
        }
    }
}

struct NativeHero:View {
    let state:AlphaAttributes.ContentState
    let valid:Bool
    var body:some View {
        VStack(spacing:11) {
            NativeInstrumentGraphic(state:state,valid:valid)
                .frame(width:172,height:172).padding(.top,7)
            if state.kind == "trip",valid,state.series.count > 1 {
                Text("تغيّر السرعة").font(.caption2).foregroundStyle(.secondary)
            }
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

struct NativeIslandPrimary:View {
    let state:AlphaAttributes.ContentState
    let mode:IslandMode
    var body:some View {
        let color=NativePrimary.color(state)
        HStack(spacing:10) {
            NativeInstrumentGraphic(state:state,valid:true,compact:true,animate:mode == .live)
                .frame(width:66,height:66)
                .opacity(mode == .snapshot ? 0.62 : 1)
            VStack(alignment:.leading,spacing:4) {
                Text(NativePrimary.value(state))
                    .font(.system(size:28,weight:.semibold,design:.rounded).monospacedDigit())
                    .lineLimit(1).minimumScaleFactor(0.45)
                    .contentTransition(.numericText())
                Text(NativePrimary.unit(state)).font(.system(size:10,weight:.medium))
                    .foregroundStyle(.white.opacity(0.64)).lineLimit(1)
            }.frame(maxWidth:.infinity,alignment:.leading)
            VStack(alignment:.trailing,spacing:6) {
                ForEach(Array(NativePrimary.secondary(state).prefix(2).enumerated()),id:\.offset) { _,item in
                    VStack(alignment:.trailing,spacing:1) {
                        Text(item.1.isEmpty ? "—" : item.1).font(.system(size:12,weight:.semibold,design:.rounded).monospacedDigit())
                            .lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(mode == .snapshot ? .white.opacity(0.65) : color)
                        Text(item.0).font(.system(size:9,weight:.medium)).foregroundStyle(.white.opacity(0.5))
                    }
                }
            }.frame(maxWidth:.infinity,alignment:.trailing)
        }.frame(maxWidth:.infinity).padding(.vertical,2)
    }
}
