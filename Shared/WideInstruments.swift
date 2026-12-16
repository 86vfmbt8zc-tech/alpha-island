import SwiftUI

struct WideDriveInstrument: View {
    var state: AlphaAttributes.ContentState
    private var roll: Double? { state.label2 == "—" || state.label2.isEmpty ? nil : state.number2 }
    var body: some View {
        HStack(spacing: 7) {
            VStack(spacing: 1) {
                TiltDial(roll: roll, compact: true)
                    .frame(height: 43).scaleEffect(0.82)
                Text(roll.map { "\(Int($0.rounded()))°" } ?? "—")
                    .font(.system(size:12,weight:.bold,design:.rounded).monospacedDigit()).foregroundStyle(.orange)
            }.frame(maxWidth:.infinity)
            VStack(spacing: 2) {
                ZStack {
                    Circle().trim(from:0.13,to:0.87)
                        .stroke(.white.opacity(0.10),style:StrokeStyle(lineWidth:4,lineCap:.round))
                        .rotationEffect(.degrees(90))
                    Circle().trim(from:0.13,to:0.13+0.74*CGFloat(min(max(state.number/160,0),1)))
                        .stroke(.orange,style:StrokeStyle(lineWidth:4,lineCap:.round))
                        .rotationEffect(.degrees(90))
                    Text(state.value).font(.system(size:24,weight:.bold,design:.rounded).monospacedDigit())
                        .lineLimit(1).minimumScaleFactor(0.55).contentTransition(.numericText())
                }.frame(width:55,height:49)
                Text("كم/س").font(.system(size:9)).foregroundStyle(.secondary)
            }.frame(maxWidth:.infinity)
            VStack(alignment:.leading,spacing:4) {
                metric("الارتفاع",state.label1,"mountain.2.fill")
                metric("الميل الطولي",state.label2,"angle")
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.foregroundStyle(.white)
        .frame(maxWidth:.infinity)
        .frame(height:65)
        .environment(\.layoutDirection,.rightToLeft)
    }
    private func metric(_ name:String,_ value:String,_ icon:String)->some View {
        VStack(alignment:.leading,spacing:1) {
            Label(name,systemImage:icon).font(.system(size:8,weight:.medium)).foregroundStyle(.white.opacity(0.55)).lineLimit(1)
            Text(value.isEmpty ? "—" : value).font(.system(size:13,weight:.semibold,design:.rounded).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}

struct WideSensorInstrument: View {
    var state: AlphaAttributes.ContentState
    private var tint:Color { Tint.color(state.tint) }
    private var guide:ReadingGuide { SensorGuide.read(state) }
    var body: some View {
        Group {
            switch state.kind {
            case "steps": activity
            case "bluetooth": radar
            case "thermal": thermal
            case "magnetic": magnetic
            case "barometer": barometer
            case "force", "vibration": motion
            case "lidar": depth
            default: motion
            }
        }.frame(maxWidth:.infinity).frame(height:65)
        .foregroundStyle(.white)
        .environment(\.layoutDirection,.rightToLeft)
        .accessibilityElement(children:.combine)
    }
    private func number(_ unit:String)->some View {
        VStack(spacing:2) {
            Text(state.value).font(.system(size:23,weight:.bold,design:.rounded).monospacedDigit())
                .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.45)
            Text(unit).font(.system(size:9,weight:.medium)).foregroundStyle(tint).lineLimit(1)
        }.frame(maxWidth:.infinity)
    }
    private func textMetric(_ name:String,_ value:String)->some View {
        VStack(spacing:2) {
            Text(value.isEmpty ? "—" : value).font(.system(size:12,weight:.semibold,design:.rounded).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.55)
            Text(name).font(.system(size:8)).foregroundStyle(.secondary).lineLimit(1)
        }.frame(maxWidth:.infinity)
    }
    private var activity:some View {
        HStack(spacing:7) {
            ZStack {
                Circle().stroke(.green.opacity(0.13),lineWidth:6)
                Circle().trim(from:0,to:CGFloat(state.progress ?? 0))
                    .stroke(.green,style:StrokeStyle(lineWidth:6,lineCap:.round)).rotationEffect(.degrees(-90))
                Image(systemName:"figure.walk").font(.system(size:19,weight:.semibold)).foregroundStyle(.green)
            }.frame(width:43,height:43).frame(maxWidth:.infinity)
            VStack(spacing:1) {
                number("خطوة")
                Text("هدف 6000").font(.system(size:8)).foregroundStyle(.secondary)
            }.frame(maxWidth:.infinity)
            VStack(spacing:5) {
                textMetric("المسافة",state.label1)
                textMetric("الطوابق",state.label2)
            }.frame(maxWidth:.infinity)
        }
    }
    private var radar:some View {
        HStack(spacing:7) {
            SensorGeometry(state:state).frame(width:61,height:58).frame(maxWidth:.infinity)
            VStack(spacing:3) {
                number("جهاز")
                Text(state.label1.isEmpty ? "بانتظار الإشارة" : state.label1)
                    .font(.system(size:9,weight:.medium).monospacedDigit()).foregroundStyle(.cyan).lineLimit(1).minimumScaleFactor(0.55)
            }.frame(maxWidth:.infinity)
            VStack(spacing:4) {
                SignalColumns(values:state.series,tint:tint).frame(height:37)
                Text(guide.title).font(.system(size:8,weight:.medium)).foregroundStyle(guide.color).lineLimit(1).minimumScaleFactor(0.55)
            }.frame(maxWidth:.infinity)
        }
    }
    private var magnetic:some View {
        HStack(spacing:7) {
            SensorGeometry(state:state).frame(width:60,height:60).frame(maxWidth:.infinity)
            VStack(spacing:3) {
                number("ميكروتسلا")
                Text(guide.title).font(.system(size:8,weight:.semibold)).foregroundStyle(guide.color).lineLimit(1).minimumScaleFactor(0.5)
            }.frame(maxWidth:.infinity)
            SensorTrace(state:state).frame(height:40).frame(maxWidth:.infinity)
        }
    }
    private var thermal:some View {
        HStack(spacing:9) {
            Image(systemName:"thermometer.medium").font(.system(size:26,weight:.medium)).foregroundStyle(guide.color).frame(maxWidth:.infinity)
            number("حالة النظام")
            HStack(spacing:4) {
                ForEach(0..<4) { i in
                    let colors:[Color]=[.green,.yellow,.orange,.red]
                    Capsule().fill(state.value != "—" && i <= Int(state.number) ? colors[i] : .white.opacity(0.10))
                        .frame(height:CGFloat(15+i*8))
                }
            }.frame(maxWidth:.infinity)
        }
    }
    private var barometer:some View {
        HStack(spacing:8) {
            SensorGeometry(state:state).frame(width:59,height:59).frame(maxWidth:.infinity)
            number("هكتوباسكال")
            VStack(spacing:3) {
                SensorTrace(state:state).frame(height:31)
                Text(state.label2).font(.system(size:8)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.55)
            }.frame(maxWidth:.infinity)
        }
    }
    private var motion:some View {
        HStack(spacing:8) {
            VStack(spacing:3) { number("g"); Text(guide.title).font(.system(size:8)).foregroundStyle(guide.color).lineLimit(1).minimumScaleFactor(0.55) }.frame(maxWidth:.infinity)
            SensorTrace(state:state).frame(height:50).frame(maxWidth:.infinity)
            SensorGeometry(state:state).frame(width:55,height:54).frame(maxWidth:.infinity)
        }
    }
    private var depth:some View {
        HStack(spacing:8) {
            SensorGeometry(state:state).frame(width:59,height:59).frame(maxWidth:.infinity)
            number("متر")
            VStack(spacing:4) {
                Image(systemName:"camera.viewfinder").font(.system(size:20)).foregroundStyle(tint)
                Text(guide.title).font(.system(size:8)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.55)
            }.frame(maxWidth:.infinity)
        }
    }
}

struct SignalColumns: View {
    var values:[Double]
    var tint:Color
    var body: some View {
        GeometryReader { geo in
            let count = max(6,values.count)
            HStack(alignment:.bottom,spacing:3) {
                ForEach(0..<count,id:\.self) { i in
                    let available = i < values.count
                    let fraction = available ? max(0.04,min(1,values[i])) : 0.06
                    RoundedRectangle(cornerRadius:3)
                        .fill(LinearGradient(colors:available ? [tint,.cyan.opacity(0.8)] : [.white.opacity(0.08),.white.opacity(0.04)],startPoint:.bottom,endPoint:.top))
                        .frame(height:max(2,geo.size.height*CGFloat(fraction)))
                        .frame(maxWidth:.infinity)
                }
            }.frame(maxHeight:.infinity,alignment:.bottom)
        }.environment(\.layoutDirection,.leftToRight)
    }
}

struct DashboardArtwork: View {
    var state: AlphaAttributes.ContentState
    var body:some View {
        let tint=Tint.color(state.tint)
        ZStack {
            RadialGradient(colors:[tint.opacity(0.14),.clear],center:.center,startRadius:0,endRadius:75)
            if state.kind == "drive" {
                VStack(spacing:2) {
                    Image(systemName:"car.fill").font(.system(size:32,weight:.light)).foregroundStyle(.white)
                        .rotationEffect(.degrees(state.label2 == "—" ? 0 : min(max(state.number2,-45),45)))
                    HStack(spacing:4) {
                        ForEach(0..<5) { i in
                            Capsule().fill(tint.opacity(0.28+Double(i)*0.13)).frame(width:14,height:2)
                        }
                    }
                }
            } else if state.kind == "steps" {
                ZStack {
                    Circle().stroke(.green.opacity(0.12),lineWidth:5)
                    Circle().trim(from:0,to:CGFloat(state.progress ?? 0)).stroke(.green,style:StrokeStyle(lineWidth:5,lineCap:.round)).rotationEffect(.degrees(-90))
                    Image(systemName:"figure.walk").foregroundStyle(.green)
                }.frame(width:48,height:48)
            } else if ["soundAI","navigation","vision","uwb","systemMonitor","horizon","internetPro","spectrum","trip"].contains(state.kind) {
                AdvancedInstrument(state:state,compact:true)
                    .scaleEffect(0.85)
            } else if SensorGuide.supports(state.kind) {
                SensorGeometry(state:state).frame(width:85,height:59)
            } else if state.kind == "network" || state.kind == "noise" || state.kind == "guardian" {
                if !state.series.isEmpty { SensorTrace(state:state).padding(.vertical,10) }
                else { Image(systemName:state.symbol).font(.system(size:29,weight:.light)).foregroundStyle(tint) }
            } else if state.kind == "charge" {
                ChargeRail(level:state.number,charging:state.number2>0,compact:true)
            } else {
                Image(systemName:state.symbol).font(.system(size:29,weight:.light)).foregroundStyle(tint)
            }
        }.frame(maxWidth:.infinity)
    }
}
