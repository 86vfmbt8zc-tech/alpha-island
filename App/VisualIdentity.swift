import SwiftUI

let holdingsGold = Color(red: 0.87, green: 0.70, blue: 0.39)

// Real system Liquid Glass on iOS 26+; earlier SDK/runtime uses native Material.
struct AlphaStudioBackdrop: View {
    var accent: Color = .cyan
    var animated = true
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var failed=false
    var body: some View {
        ZStack {
            Color.black
            if animated && phase == .active && !reduceMotion && !failed {
                AlphaWebSurface(kind:"background") { event,_ in
                    if event == "failure" { failed=true }
                }
                .opacity(0.58)
            }
            RadialGradient(colors:[accent.opacity(0.10),.clear],center:.topTrailing,startRadius:10,endRadius:350)
            LinearGradient(colors:[.black.opacity(0.15),.clear,.black.opacity(0.46)],startPoint:.top,endPoint:.bottom)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct AlphaGlassPanel: ViewModifier {
    let tint:Color
    var radius:CGFloat=22
    var interactive=false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ViewBuilder func body(content:Content)->some View {
        if reduceTransparency {
            content.background(Color(white:0.09),in:RoundedRectangle(cornerRadius:radius,style:.continuous))
                .overlay { RoundedRectangle(cornerRadius:radius).strokeBorder(.white.opacity(0.12),lineWidth:1) }
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                content.glassEffect(.regular.tint(tint.opacity(0.10)).interactive(interactive),in:RoundedRectangle(cornerRadius:radius,style:.continuous))
            } else {
                fallback(content)
            }
            #else
            fallback(content)
            #endif
        }
    }
    private func fallback(_ content:Content)->some View {
        content.background {
            RoundedRectangle(cornerRadius:radius,style:.continuous)
                .fill(.ultraThinMaterial)
                .overlay { RoundedRectangle(cornerRadius:radius).fill(.black.opacity(0.30)) }
        }.overlay {
            RoundedRectangle(cornerRadius:radius,style:.continuous)
                .strokeBorder(LinearGradient(colors:[.white.opacity(0.19),tint.opacity(0.12),.white.opacity(0.045)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1)
        }
    }
}
extension View {
    func alphaGlassPanel(_ tint:Color,radius:CGFloat=22,interactive:Bool=false)->some View {
        modifier(AlphaGlassPanel(tint:tint,radius:radius,interactive:interactive))
    }
    func alphaPanel(_ tint:Color)->some View {
        frame(maxWidth:.infinity,alignment:.leading).alphaGlassPanel(tint)
    }
}

struct AlphaBackdrop: View {
    var accent: Color = .cyan
    var body: some View { AlphaStudioBackdrop(accent:accent) }
}

// Original native SwiftUI card motion, not Wallet or a lock-opening confirmation.
// Only presented in response to an actual successful operation.
private struct AlphaCompletionCard:View {
    let title:String
    let subtitle:String
    let symbol:String
    let tint:Color
    var body:some View {
        HStack(spacing:14) {
            Image(systemName:symbol).font(.system(size:28,weight:.medium))
                .symbolRenderingMode(.hierarchical).foregroundStyle(tint)
                .frame(width:52,height:52)
                .background(tint.opacity(0.14),in:RoundedRectangle(cornerRadius:14))
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength:6)
            Image(systemName:"checkmark.circle.fill").font(.title2).foregroundStyle(.green)
        }
        .padding(14).alphaGlassPanel(tint,radius:26)
        .accessibilityElement(children:.combine)
    }
}
private struct AlphaConfirmationModifier<Trigger:Equatable>:ViewModifier {
    let trigger:Trigger
    let enabled:Bool
    let title:String
    let subtitle:String
    let symbol:String
    let tint:Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @State private var token:UUID?
    func body(content:Content)->some View {
        content.overlay(alignment:.top) {
            if token != nil && phase == .active {
                AlphaCompletionCard(title:title,subtitle:subtitle,symbol:symbol,tint:tint)
                    .padding(.horizontal,16).padding(.top,8)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion:.offset(y:-44).combined(with:.scale(scale:0.72,anchor:.top)).combined(with:.opacity),removal:.offset(y:-22).combined(with:.opacity)))
                    .allowsHitTesting(false)
                    .zIndex(10)
            }
        }
        .onChange(of:trigger) { _,_ in
            guard enabled,phase != .background else { return }
            withAnimation(reduceMotion ? nil : .spring(response:0.46,dampingFraction:0.78)) { token=UUID() }
        }
        .task(id:phase == .active ? token : nil) {
            guard token != nil,phase == .active else { return }
            try? await Task.sleep(for:.seconds(2.6))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration:0.26)) { token=nil }
        }
        .onChange(of:phase) { _,next in if next == .background { token=nil } }
        .onDisappear { token=nil }
    }
}
extension View {
    func alphaConfirmationCard<T:Equatable>(trigger:T,enabled:Bool,title:String,subtitle:String,symbol:String,tint:Color)->some View {
        modifier(AlphaConfirmationModifier(trigger:trigger,enabled:enabled,title:title,subtitle:subtitle,symbol:symbol,tint:tint))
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
