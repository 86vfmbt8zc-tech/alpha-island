import SwiftUI

let holdingsGold = Color(red: 0.87, green: 0.70, blue: 0.39)

struct AlphaStudioBackdrop: View {
    var body: some View {
        ZStack {
            Color.black
            RadialGradient(colors:[Color.blue.opacity(0.12),.clear],center:.topTrailing,startRadius:20,endRadius:340)
            RadialGradient(colors:[Color.indigo.opacity(0.10),.clear],center:.topLeading,startRadius:0,endRadius:260)
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}

private struct AlphaGlassPanel: ViewModifier {
    let tint:Color
    func body(content:Content)->some View {
        content
            .frame(maxWidth:.infinity)
            .background {
                RoundedRectangle(cornerRadius:24,style:.continuous)
                    .fill(Color(uiColor:.secondarySystemGroupedBackground))
                    .overlay {
                        RoundedRectangle(cornerRadius:24,style:.continuous)
                            .fill(LinearGradient(colors:[tint.opacity(0.13),.clear,.white.opacity(0.025)],startPoint:.topTrailing,endPoint:.bottomLeading))
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius:24,style:.continuous)
                    .strokeBorder(LinearGradient(colors:[.white.opacity(0.21),tint.opacity(0.17),.white.opacity(0.055)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1)
            }
    }
}

extension View {
    func alphaGlassPanel(_ tint:Color)->some View {
        modifier(AlphaGlassPanel(tint:tint))
    }
}

struct AlphaBackdrop: View {
    var accent: Color = .cyan
    var body: some View {
        Color(uiColor:.systemGroupedBackground)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

private struct AlphaPanelModifier: ViewModifier {
    let tint: Color
    func body(content: Content) -> some View {
        content
            .frame(maxWidth:.infinity,alignment:.leading)
            .background {
                RoundedRectangle(cornerRadius:22,style:.continuous)
                    .fill(Color(uiColor:.secondarySystemGroupedBackground))
            }
            .overlay {
                RoundedRectangle(cornerRadius:22,style:.continuous)
                    .strokeBorder(.white.opacity(0.05),lineWidth:1)
            }
    }
}

extension View {
    func alphaPanel(_ tint: Color) -> some View {
        modifier(AlphaPanelModifier(tint:tint))
    }
}


struct AlphaMark: View {
    var body: some View {
        ZStack {
            Circle().strokeBorder(holdingsGold.opacity(0.26),lineWidth:0.8)
            Circle().strokeBorder(holdingsGold.opacity(0.10),lineWidth:1).padding(6)
            Text("DH")
                .font(.system(size:42,weight:.medium,design:.serif))
                .tracking(-5).offset(x:-2)
                .foregroundStyle(LinearGradient(colors:[.white,holdingsGold,Color(red:0.48,green:0.28,blue:0.10)],startPoint:.top,endPoint:.bottom))
                .shadow(color:holdingsGold.opacity(0.22),radius:8)
        }.frame(width:92,height:92)
        .accessibilityLabel("الظاهري القابضة")
    }
}
struct HoldingsHorizon: View {
    var body: some View {
        Canvas { context,size in
            let center=CGPoint(x:size.width*0.53,y:size.height*2.15)
            let radius=size.height*1.77
            let shape=Path(ellipseIn:CGRect(x:center.x-radius,y:center.y-radius,width:radius*2,height:radius*2))
            context.fill(shape,with:.linearGradient(Gradient(colors:[Color(red:0.15,green:0.23,blue:0.34),.black]),startPoint:CGPoint(x:0,y:size.height*0.37),endPoint:CGPoint(x:0,y:size.height)))
            context.stroke(shape,with:.color(holdingsGold.opacity(0.50)),lineWidth:1)
            for i in 0..<90 {
                let x=size.width*CGFloat((i*73+11)%97)/97
                let y=size.height*CGFloat((i*41+7)%91)/91
                if shape.contains(CGPoint(x:x,y:y)) {
                    let r:CGFloat=i%7 == 0 ? 1.2 : 0.55
                    context.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r*2,height:r*2)),with:.color(holdingsGold.opacity(i%3 == 0 ? 0.65 : 0.22)))
                }
            }
        }.accessibilityHidden(true)
    }
}

struct AlphaOrbitalMark: View {
    var animated = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    var body:some View {
        ZStack {
            TimelineView(.animation(minimumInterval:1.0/30.0,paused:reduceMotion || !animated || phase != .active)) { timeline in
                let t=reduceMotion || !animated ? 0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:14)/14
                ZStack {
                    Circle().strokeBorder(holdingsGold.opacity(0.1),lineWidth:1)
                    Circle().trim(from:0.06,to:0.28)
                        .stroke(LinearGradient(colors:[holdingsGold.opacity(0.08),holdingsGold,Color.white.opacity(0.8)],startPoint:.leading,endPoint:.trailing),style:StrokeStyle(lineWidth:2,lineCap:.round))
                        .rotationEffect(.degrees(t*360))
                        .shadow(color:holdingsGold.opacity(0.6),radius:4)
                    Circle().strokeBorder(holdingsGold.opacity(0.1),style:StrokeStyle(lineWidth:1,dash:[2,5])).padding(7)
                    Circle().trim(from:0.58,to:0.74)
                        .stroke(holdingsGold.opacity(0.46),lineWidth:1.2)
                        .rotationEffect(.degrees(-t*360)).padding(7)
                }.accessibilityHidden(true)
            }
            AlphaMark()
                .scaleEffect(0.81)
        }.frame(width:110,height:110)
    }
}

struct HoldingsHeader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body:some View {
        VStack(spacing:7) {
            HStack {
                Text("ALPHA / STUDIO")
                    .font(.system(size:10,weight:.semibold,design:.monospaced)).tracking(1.7)
                    .foregroundStyle(holdingsGold.opacity(0.9))
                    .environment(\.layoutDirection,.leftToRight)
                Spacer()
                Image(systemName:"sparkle").font(.caption).foregroundStyle(holdingsGold)
            }
            AlphaOrbitalMark().frame(height:103)
            Text("DHAHRI HOLDINGS")
                .font(.system(size:21,weight:.medium,design:.serif)).tracking(3.2)
                .foregroundStyle(LinearGradient(colors:[.white,holdingsGold,Color(red:0.64,green:0.45,blue:0.22)],startPoint:.top,endPoint:.bottom))
                .minimumScaleFactor(0.55).lineLimit(1)
                .environment(\.layoutDirection,.leftToRight)
            Text("مركز الجزيرة").font(.system(size:29,weight:.bold)).foregroundStyle(.white)
            Text("25 أداة للتحكم والقياس").font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.62))
            HStack(spacing:7) {
                Text("ALPHA PRO").font(.system(size:10,weight:.semibold,design:.monospaced))
                    .foregroundStyle(.black)
                    .padding(.horizontal,11).padding(.vertical,7)
                    .background(holdingsGold,in:Capsule())
                Link(destination:URL(string:"https://dhahriholdings.com")!) {
                    Label("موقع الشركة",systemImage:"arrow.up.right")
                        .font(.caption2.weight(.semibold)).foregroundStyle(holdingsGold)
                        .padding(.horizontal,11).padding(.vertical,7)
                        .background(.black.opacity(0.66),in:Capsule())
                }
            }.padding(.top,5)
        }.padding(17).frame(maxWidth:.infinity)
        .background {
            ZStack(alignment:.bottom) {
                LinearGradient(colors:[Color(red:0.12,green:0.105,blue:0.075),Color.black],startPoint:.topTrailing,endPoint:.bottomLeading)
                HoldingsHorizon().frame(height:134).opacity(0.85)
                RadialGradient(colors:[holdingsGold.opacity(0.08),.clear],center:.top,startRadius:0,endRadius:220)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:25))
        .overlay {
            RoundedRectangle(cornerRadius:25).strokeBorder(LinearGradient(colors:[holdingsGold.opacity(0.48),.white.opacity(0.05),holdingsGold.opacity(0.2)],startPoint:.topTrailing,endPoint:.bottomLeading),lineWidth:1)
        }
    }
}
struct AlphaIntro: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown=false
    var body:some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing:16) {
                Image("AlphaArtworkMark")
                    .resizable().interpolation(.high).scaledToFit()
                    .frame(width:92,height:92)
                    .clipShape(RoundedRectangle(cornerRadius:24,style:.continuous))
                    .opacity(shown || reduceMotion ? 1 : 0)
                    .scaleEffect(shown || reduceMotion ? 1 : 0.84)
                Text("ألفا").font(.system(size:38,weight:.bold)).foregroundStyle(.white)
                Text("DHAHRI HOLDINGS").font(.system(size:10,weight:.medium)).tracking(3).foregroundStyle(.secondary)
            }
        }.onAppear { withAnimation(reduceMotion ? nil : .spring(response:0.52,dampingFraction:0.78)) { shown=true } }
    }
}
