import SwiftUI

struct AdvancedInstrument: View {
    var state: AlphaAttributes.ContentState
    var compact = false
    private var tint: Color { Tint.color(state.tint) }
    var body: some View {
        Group {
            if compact {
                HStack(spacing: 10) {
                    artwork.frame(width: 62, height: 58)
                    readout.frame(maxWidth: .infinity, alignment: .leading)
                    if state.kind != "horizon" && state.kind != "navigation" && state.kind != "uwb" {
                        miniDetails.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }.frame(height: 65)
            } else {
                VStack(spacing: 13) {
                    artwork.frame(height: 156)
                    HStack(alignment: .top, spacing: 15) {
                        readout.frame(maxWidth: .infinity, alignment: .leading)
                        miniDetails.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(.horizontal, compact ? 4 : 0)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
    }
    private var readout: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(state.value)
                .font(.system(size: compact ? 19 : 34, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(compact ? 1 : 2).minimumScaleFactor(0.45)
                .contentTransition(.numericText())
            Text(state.detail)
                .font(.system(size: compact ? 9 : 12, weight: .medium))
                .foregroundStyle(tint).lineLimit(compact ? 2 : 3).minimumScaleFactor(0.65)
        }
    }
    private var miniDetails: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !state.label1.isEmpty { Text(state.label1) }
            if !state.label2.isEmpty { Text(state.label2) }
            if !state.series.isEmpty && compact && state.kind != "spectrum" {
                SensorTrace(state: state).frame(height: 16)
            }
        }.font(.system(size: compact ? 9 : 13, weight: .medium))
        .foregroundStyle(.white.opacity(0.68)).lineLimit(2).minimumScaleFactor(0.6)
    }
    @ViewBuilder private var artwork: some View {
        switch state.kind {
        case "horizon":
            ZStack {
                Circle().fill(Color(red:0.11,green:0.29,blue:0.46))
                GeometryReader { geo in
                    let d = min(geo.size.width,geo.size.height)
                    ZStack {
                        Rectangle().fill(Color(red:0.39,green:0.24,blue:0.12))
                            .frame(width:d*2,height:d*2)
                            .offset(y:d + CGFloat(min(max(state.number2,-45),45))/90*d)
                        Path { p in p.move(to:CGPoint(x:0,y:d/2)); p.addLine(to:CGPoint(x:d,y:d/2)) }
                            .stroke(.white.opacity(0.9),lineWidth:1.5)
                    }.frame(width:d,height:d).rotationEffect(.degrees(state.number))
                        .clipShape(Circle()).position(x:geo.size.width/2,y:geo.size.height/2)
                }
                Circle().strokeBorder(.white.opacity(0.2),lineWidth:2)
                Image(systemName:"scope").font(.system(size:compact ? 20 : 37)).foregroundStyle(.white)
            }.aspectRatio(1,contentMode:.fit).opacity(state.value == "—" ? 0.45 : 1)
        case "navigation", "uwb":
            ZStack {
                ForEach(0..<3) { i in
                    Circle().strokeBorder(tint.opacity(0.14+Double(i)*0.07),lineWidth:1)
                        .padding(CGFloat(i)*(compact ? 7 : 20))
                }
                Image(systemName:state.label2 == "الاتجاه غير متاح" ? "scope" : "location.north.fill")
                    .font(.system(size:compact ? 27 : 65,weight:.medium))
                    .foregroundStyle(tint)
                    .rotationEffect(.degrees(state.number2))
                    .opacity(state.value == "—" ? 0.3 : 1)
            }.aspectRatio(1,contentMode:.fit)
        case "spectrum":
            SignalColumns(values:state.series,tint:tint).padding(.vertical,4)
        case "internetPro":
            ZStack {
                Circle().trim(from:0.14,to:0.86).stroke(.white.opacity(0.10),style:StrokeStyle(lineWidth:compact ? 4 : 9,lineCap:.round)).rotationEffect(.degrees(90))
                Circle().trim(from:0.14,to:0.14+0.72*CGFloat(state.progress ?? 0))
                    .stroke(tint,style:StrokeStyle(lineWidth:compact ? 4 : 9,lineCap:.round)).rotationEffect(.degrees(90))
                Image(systemName:"network").font(.system(size:compact ? 24 : 47)).foregroundStyle(tint)
            }.aspectRatio(1,contentMode:.fit)
        case "systemMonitor":
            ZStack {
                RoundedRectangle(cornerRadius:compact ? 10 : 24).strokeBorder(tint.opacity(0.5),lineWidth:1)
                Image(systemName:"cpu").font(.system(size:compact ? 28 : 70,weight:.light)).foregroundStyle(tint)
            }.aspectRatio(1,contentMode:.fit).padding(5)
        case "trip":
            ZStack {
                RoundedRectangle(cornerRadius:12).fill(tint.opacity(0.10))
                if state.series.count > 1 { SensorTrace(state:state).padding(7) }
                else { Image(systemName:"map").font(.system(size:compact ? 24 : 60)).foregroundStyle(tint) }
            }
        case "vision":
            ZStack {
                Image(systemName:"viewfinder").font(.system(size:compact ? 45 : 130,weight:.ultraLight)).foregroundStyle(tint)
                Image(systemName:"eye").font(.system(size:compact ? 20 : 45)).foregroundStyle(.white.opacity(0.65))
            }
        default:
            ZStack {
                Circle().strokeBorder(tint.opacity(0.22),lineWidth:1)
                Circle().trim(from:0,to:CGFloat(state.progress ?? 0)).stroke(tint,style:StrokeStyle(lineWidth:compact ? 3 : 7,lineCap:.round)).rotationEffect(.degrees(-90))
                Image(systemName:state.symbol).font(.system(size:compact ? 23 : 55)).foregroundStyle(tint)
            }.aspectRatio(1,contentMode:.fit)
        }
    }
}
