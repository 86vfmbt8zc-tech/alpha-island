import SwiftUI

// Original vector illustrations. These are decorative, not sensor readings.
struct AlphaSceneArtwork: View {
    var kind: String
    var tint: Color
    var valueAvailable = false
    var samples: [Double] = []
    var body: some View {
        Canvas { context,size in
            var c = context
            let scale = min(size.width/180,size.height/94)
            guard scale > 0 else { return }
            c.translateBy(x:(size.width-180*scale)/2,y:(size.height-94*scale)/2)
            c.scaleBy(x:scale,y:scale)
            let rect=CGRect(x:0,y:0,width:180,height:94)
            c.fill(Path(roundedRect:rect,cornerRadius:18),with:.linearGradient(Gradient(colors:[tint.opacity(0.13),Color.black.opacity(0.35),tint.opacity(0.04)]),startPoint:CGPoint(x:150,y:0),endPoint:CGPoint(x:15,y:94)))
            grid(&c)
            switch kind {
            case "drive": vehicle(&c)
            case "navigation","trip": terrain(&c)
            case "bluetooth","uwb","compass","magnetic": radar(&c)
            case "soundAI","spectrum","noise","vibration": audio(&c)
            case "vision","lidar": optics(&c)
            case "systemMonitor","internetPro","network","nfc","zapier": chip(&c)
            case "charge": battery(&c)
            case "horizon","barometer","thermal": horizon(&c)
            case "steps","force","guardian": rings(&c)
            default: rings(&c)
            }
        }
        .overlay(alignment:.bottomTrailing) {
            Image(systemName: icon)
                .font(.system(size:12,weight:.medium))
                .foregroundStyle(tint.opacity(0.78))
                .padding(7)
        }
        .clipShape(RoundedRectangle(cornerRadius:16))
        .accessibilityHidden(true)
    }
    private var icon: String {
        switch kind {
        case "drive": return "car.side.fill"
        case "navigation": return "location.north.line"
        case "trip": return "map"
        case "bluetooth": return "antenna.radiowaves.left.and.right"
        case "uwb": return "scope"
        case "compass": return "location.north"
        case "magnetic": return "location.north.circle"
        case "soundAI": return "waveform"
        case "spectrum": return "chart.bar.xaxis"
        case "noise": return "ear"
        case "vibration": return "waveform.path"
        case "vision": return "eye"
        case "lidar": return "viewfinder"
        case "systemMonitor": return "cpu"
        case "internetPro","network": return "network"
        case "nfc": return "wave.3.right"
        case "zapier": return "bolt.horizontal"
        case "charge": return "bolt.fill"
        case "thermal": return "thermometer.medium"
        case "horizon": return "level"
        case "barometer": return "barometer"
        case "steps": return "figure.walk"
        case "force": return "speedometer"
        case "guardian": return "lock.shield"
        default: return "sparkle"
        }
    }
    private func line(_ points:[CGPoint],_ c:inout GraphicsContext,_ color:Color,_ width:CGFloat=1) {
        guard let first=points.first else { return }
        var p=Path();p.move(to:first)
        for pt in points.dropFirst(){p.addLine(to:pt)}
        c.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    private func ellipse(_ c:inout GraphicsContext,_ rect:CGRect,_ color:Color,_ width:CGFloat=1) {
        c.stroke(Path(ellipseIn:rect),with:.color(color),lineWidth:width)
    }
    private func grid(_ c:inout GraphicsContext) {
        for x in stride(from:10,through:170,by:16) {
            line([CGPoint(x:x,y:8),CGPoint(x:x,y:86)],&c,.white.opacity(0.035),0.6)
        }
        for y in stride(from:8,through:86,by:13) {
            line([CGPoint(x:8,y:y),CGPoint(x:172,y:y)],&c,.white.opacity(0.035),0.6)
        }
        line([CGPoint(x:12,y:15),CGPoint(x:12,y:8),CGPoint(x:22,y:8)],&c,tint.opacity(0.55))
        line([CGPoint(x:158,y:86),CGPoint(x:168,y:86),CGPoint(x:168,y:79)],&c,tint.opacity(0.55))
    }
    private func vehicle(_ c:inout GraphicsContext) {
        for i in 0..<8 {
            let x=CGFloat(i)*23
            line([CGPoint(x:90,y:30),CGPoint(x:x,y:92)],&c,tint.opacity(0.17),0.8)
        }
        for y in [62,70,82,92] {
            line([CGPoint(x:8,y:y),CGPoint(x:172,y:y)],&c,.white.opacity(0.08),0.7)
        }
        var silhouette=Path()
        silhouette.move(to:CGPoint(x:37,y:60))
        silhouette.addQuadCurve(to:CGPoint(x:48,y:44),control:CGPoint(x:37,y:48))
        silhouette.addLine(to:CGPoint(x:62,y:35))
        silhouette.addQuadCurve(to:CGPoint(x:101,y:31),control:CGPoint(x:79,y:27))
        silhouette.addQuadCurve(to:CGPoint(x:124,y:45),control:CGPoint(x:115,y:32))
        silhouette.addLine(to:CGPoint(x:141,y:49))
        silhouette.addQuadCurve(to:CGPoint(x:148,y:60),control:CGPoint(x:149,y:53))
        silhouette.addLine(to:CGPoint(x:148,y:67))
        silhouette.addLine(to:CGPoint(x:37,y:67))
        silhouette.closeSubpath()
        c.fill(silhouette,with:.linearGradient(Gradient(colors:[Color.white.opacity(0.72),Color(red:0.11,green:0.13,blue:0.17),Color.black]),startPoint:CGPoint(x:80,y:31),endPoint:CGPoint(x:90,y:67)))
        c.stroke(silhouette,with:.color(tint.opacity(0.74)),lineWidth:0.8)
        let glass=Path { p in
            p.move(to:CGPoint(x:62,y:43));p.addLine(to:CGPoint(x:73,y:34));p.addLine(to:CGPoint(x:99,y:34))
            p.addLine(to:CGPoint(x:117,y:44));p.closeSubpath()
        }
        c.fill(glass,with:.color(Color.black.opacity(0.86)))
        for x in [CGFloat(57),CGFloat(126)] {
            let r=CGRect(x:x-10,y:57,width:20,height:20)
            c.fill(Path(ellipseIn:r),with:.color(.black))
            ellipse(&c,r.insetBy(dx:2,dy:2),.white.opacity(0.5),1)
            ellipse(&c,r.insetBy(dx:6,dy:6),tint.opacity(0.85),1.2)
        }
        line([CGPoint(x:40,y:53),CGPoint(x:50,y:52)],&c,.red.opacity(0.92),2.2)
        line([CGPoint(x:135,y:53),CGPoint(x:145,y:54)],&c,.white.opacity(0.9),2.2)
        line([CGPoint(x:78,y:50),CGPoint(x:115,y:50)],&c,.white.opacity(0.23),0.8)
    }
    private func terrain(_ c:inout GraphicsContext) {
        for i in 0..<8 {
            var p=Path()
            let shift=CGFloat(i)*10
            p.move(to:CGPoint(x:5,y:12+shift))
            p.addCurve(to:CGPoint(x:174,y:6+shift),control1:CGPoint(x:48,y:45+shift),control2:CGPoint(x:116,y:-24+shift))
            c.stroke(p,with:.color(tint.opacity(0.18)),lineWidth:0.85)
        }
        let road=[CGPoint(x:24,y:78),CGPoint(x:46,y:55),CGPoint(x:70,y:61),CGPoint(x:91,y:39),CGPoint(x:120,y:44),CGPoint(x:150,y:16)]
        line(road,&c,.black,6)
        line(road,&c,tint.opacity(0.85),2.4)
        ellipse(&c,CGRect(x:143,y:9,width:14,height:14),tint.opacity(0.65),1.2)
        c.fill(Path(ellipseIn:CGRect(x:147,y:13,width:6,height:6)),with:.color(tint))
    }
    private func radar(_ c:inout GraphicsContext) {
        for i in 1...4 {
            let r=CGFloat(i)*10
            ellipse(&c,CGRect(x:90-r,y:47-r,width:2*r,height:2*r),tint.opacity(0.18+Double(i)*0.07),0.9)
        }
        for i in 0..<12 {
            let a=Double(i)*Double.pi/6
            let u=CGFloat(cos(a)),v=CGFloat(sin(a))
            line([CGPoint(x:90+u*40,y:47+v*40),CGPoint(x:90+u*44,y:47+v*44)],&c,tint.opacity(0.65),1.2)
        }
        line([CGPoint(x:45,y:47),CGPoint(x:135,y:47)],&c,tint.opacity(0.2),0.7)
        line([CGPoint(x:90,y:5),CGPoint(x:90,y:89)],&c,tint.opacity(0.2),0.7)
        if kind == "magnetic" {
            ellipse(&c,CGRect(x:38,y:24,width:104,height:46),tint.opacity(0.5),1.1)
            ellipse(&c,CGRect(x:62,y:8,width:56,height:78),tint.opacity(0.5),1.1)
        } else if kind == "bluetooth",valueAvailable,!samples.isEmpty {
            bars(&c, samples:Array(samples.prefix(8)),rect:CGRect(x:45,y:26,width:90,height:42))
        } else {
            // Decorative center reticle, never shows a fake bearing or detected device.
            ellipse(&c,CGRect(x:85,y:42,width:10,height:10),tint.opacity(0.8),1.3)
        }
    }
    private func bars(_ c:inout GraphicsContext,samples:[Double],rect:CGRect) {
        guard !samples.isEmpty else { return }
        let spacing:CGFloat=3
        let width=max(1,(rect.width-CGFloat(samples.count-1)*spacing)/CGFloat(samples.count))
        for (i,s) in samples.enumerated() {
            let fraction: Double = s.isFinite ? min(max(s,0.0),1.0) : 0.0
            let h: CGFloat = max(1,rect.height*CGFloat(fraction))
            let r=CGRect(x:rect.minX+CGFloat(i)*(width+spacing),y:rect.maxY-h,width:width,height:h)
            c.fill(Path(roundedRect:r,cornerRadius:2),with:.linearGradient(Gradient(colors:[tint.opacity(0.25),tint]),startPoint:CGPoint(x:r.midX,y:r.maxY),endPoint:CGPoint(x:r.midX,y:r.minY)))
        }
    }
    private func audio(_ c:inout GraphicsContext) {
        line([CGPoint(x:18,y:47),CGPoint(x:162,y:47)],&c,tint.opacity(0.3))
        if valueAvailable && !samples.isEmpty {
            bars(&c,samples:Array(samples.suffix(24)),rect:CGRect(x:18,y:17,width:144,height:60))
        } else {
            // Static acoustic icon; not a fabricated spectrum.
            for i in 1...3 {
                let r=CGFloat(i)*11
                var p=Path()
                p.addArc(center:CGPoint(x:90,y:47),radius:r,startAngle:.degrees(-55),endAngle:.degrees(55),clockwise:false)
                c.stroke(p,with:.color(tint.opacity(0.32+Double(i)*0.13)),lineWidth:2)
                var q=Path()
                q.addArc(center:CGPoint(x:90,y:47),radius:r,startAngle:.degrees(125),endAngle:.degrees(235),clockwise:false)
                c.stroke(q,with:.color(tint.opacity(0.32+Double(i)*0.13)),lineWidth:2)
            }
            c.fill(Path(roundedRect:CGRect(x:85,y:32,width:10,height:30),cornerRadius:5),with:.color(tint))
        }
    }
    private func optics(_ c:inout GraphicsContext) {
        let center=CGPoint(x:90,y:47)
        for i in 0..<6 {
            let r=CGFloat(35-i*5)
            let rect=CGRect(x:center.x-r,y:center.y-r,width:2*r,height:2*r)
            c.fill(Path(ellipseIn:rect),with:.linearGradient(Gradient(colors:[tint.opacity(0.26),Color.black.opacity(0.92)]),startPoint:CGPoint(x:rect.minX,y:rect.minY),endPoint:CGPoint(x:rect.maxX,y:rect.maxY)))
            ellipse(&c,rect,.white.opacity(i%2==0 ? 0.30 : 0.1),0.8)
        }
        c.fill(Path(ellipseIn:CGRect(x:83,y:40,width:14,height:14)),with:.color(tint.opacity(0.55)))
        c.fill(Path(ellipseIn:CGRect(x:78,y:27,width:8,height:4)),with:.color(.white.opacity(0.7)))
        for (x,y,dx,dy) in [(31,14,12,12),(149,14,-12,12),(31,80,12,-12),(149,80,-12,-12)] {
            line([CGPoint(x:x+dx,y:y),CGPoint(x:x,y:y),CGPoint(x:x,y:y+dy)],&c,tint.opacity(0.8),1.6)
        }
    }
    private func chip(_ c:inout GraphicsContext) {
        for i in 0..<7 {
            let y=CGFloat(18+i*9)
            line([CGPoint(x:15,y:y),CGPoint(x:43,y:y),CGPoint(x:53,y:47),CGPoint(x:64,y:47)],&c,tint.opacity(0.25),0.8)
            line([CGPoint(x:165,y:y),CGPoint(x:137,y:y),CGPoint(x:127,y:47),CGPoint(x:116,y:47)],&c,tint.opacity(0.25),0.8)
            for x in [CGFloat(15),CGFloat(165)] { ellipse(&c,CGRect(x:x-2,y:y-2,width:4,height:4),tint.opacity(0.65),0.8) }
        }
        let body=CGRect(x:57,y:14,width:66,height:66)
        c.fill(Path(roundedRect:body,cornerRadius:12),with:.linearGradient(Gradient(colors:[Color.white.opacity(0.24),Color.black,tint.opacity(0.2)]),startPoint:CGPoint(x:57,y:14),endPoint:CGPoint(x:123,y:80)))
        c.stroke(Path(roundedRect:body,cornerRadius:12),with:.color(tint.opacity(0.72)),lineWidth:1)
        for i in 0..<4 {
            let inner=body.insetBy(dx:CGFloat(7+i*6),dy:CGFloat(7+i*6))
            c.stroke(Path(roundedRect:inner,cornerRadius:3),with:.color(tint.opacity(0.18+Double(i)*0.08)),lineWidth:0.8)
        }
        c.fill(Path(roundedRect:CGRect(x:83,y:40,width:14,height:14),cornerRadius:3),with:.color(tint.opacity(0.8)))
    }
    private func battery(_ c:inout GraphicsContext) {
        let body=CGRect(x:39,y:26,width:97,height:42)
        c.fill(Path(roundedRect:body,cornerRadius:10),with:.linearGradient(Gradient(colors:[tint.opacity(0.18),Color.black.opacity(0.8)]),startPoint:CGPoint(x:39,y:26),endPoint:CGPoint(x:136,y:68)))
        c.stroke(Path(roundedRect:body,cornerRadius:10),with:.color(tint.opacity(0.75)),lineWidth:1.6)
        c.fill(Path(roundedRect:CGRect(x:139,y:39,width:5,height:16),cornerRadius:2),with:.color(tint.opacity(0.65)))
        let bolt=Path { p in
            p.move(to:CGPoint(x:94,y:32));p.addLine(to:CGPoint(x:79,y:48));p.addLine(to:CGPoint(x:89,y:48))
            p.addLine(to:CGPoint(x:84,y:62));p.addLine(to:CGPoint(x:101,y:44));p.addLine(to:CGPoint(x:91,y:44));p.closeSubpath()
        }
        c.fill(bolt,with:.color(tint))
    }
    private func horizon(_ c:inout GraphicsContext) {
        let mountains=Path { p in
            p.move(to:CGPoint(x:8,y:77));p.addLine(to:CGPoint(x:37,y:45));p.addLine(to:CGPoint(x:55,y:59));p.addLine(to:CGPoint(x:88,y:16));p.addLine(to:CGPoint(x:118,y:56));p.addLine(to:CGPoint(x:139,y:32));p.addLine(to:CGPoint(x:172,y:77));p.closeSubpath()
        }
        c.fill(mountains,with:.linearGradient(Gradient(colors:[tint.opacity(0.46),Color.black.opacity(0.9)]),startPoint:CGPoint(x:90,y:16),endPoint:CGPoint(x:90,y:77)))
        c.stroke(mountains,with:.color(tint.opacity(0.55)),lineWidth:1)
        for y in [22,34,46,58,70] {
            line([CGPoint(x:16,y:y),CGPoint(x:28,y:y)],&c,.white.opacity(0.4),0.8)
            line([CGPoint(x:152,y:y),CGPoint(x:164,y:y)],&c,.white.opacity(0.4),0.8)
        }
    }
    private func rings(_ c:inout GraphicsContext) {
        for i in 0..<4 {
            let r=CGFloat(36-i*8)
            ellipse(&c,CGRect(x:90-r,y:47-r,width:r*2,height:r*2),tint.opacity(0.2+Double(i)*0.13),1.1)
            var p=Path()
            p.addArc(center:CGPoint(x:90,y:47),radius:r,startAngle:.degrees(Double(i)*37-90),endAngle:.degrees(Double(i)*37-20),clockwise:false)
            c.stroke(p,with:.color(tint.opacity(0.8)),style:StrokeStyle(lineWidth:2.5,lineCap:.round))
        }
    }
}

struct AlphaPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration:Configuration)->some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.965 : 1)
            .brightness(configuration.isPressed ? 0.035 : 0)
            .animation(reduceMotion ? nil : .spring(response:0.28,dampingFraction:0.76),value:configuration.isPressed)
    }
}

struct AlphaReveal: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var entered=false
    func body(content:Content)->some View {
        content.opacity(entered || reduceMotion ? 1 : 0)
            .offset(y:entered || reduceMotion ? 0 : 10)
            .onAppear {
                guard !entered else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration:0.32)) { entered=true }
            }
    }
}
extension View {
    func alphaReveal()->some View { modifier(AlphaReveal()) }
}
