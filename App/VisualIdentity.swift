import SwiftUI

struct AlphaBackdrop: View {
    var accent: Color = .cyan
    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.035, blue: 0.055)
            RadialGradient(colors: [accent.opacity(0.17), .clear], center: .topTrailing, startRadius: 0, endRadius: 430)
            Canvas { ctx, size in
                var grid = Path()
                let step: CGFloat = 28
                let cols = Int(size.width / step) + 1
                let rows = Int(size.height / step) + 1
                for i in 0...max(0,cols) {
                    let x = CGFloat(i)*step
                    grid.move(to: CGPoint(x:x,y:0)); grid.addLine(to: CGPoint(x:x,y:size.height))
                }
                for i in 0...max(0,rows) {
                    let y = CGFloat(i)*step
                    grid.move(to: CGPoint(x:0,y:y)); grid.addLine(to: CGPoint(x:size.width,y:y))
                }
                ctx.stroke(grid, with:.color(accent.opacity(0.06)), lineWidth:0.5)
                let center = CGPoint(x:size.width*0.78,y:size.height*0.22)
                for i in 1...5 {
                    let r = CGFloat(i)*36
                    ctx.stroke(Path(ellipseIn:CGRect(x:center.x-r,y:center.y-r,width:r*2,height:r*2)),with:.color(accent.opacity(0.045)),lineWidth:0.8)
                }
            }
        }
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
                    .fill(LinearGradient(colors:[Color(red:0.055,green:0.075,blue:0.105), Color(red:0.035,green:0.045,blue:0.065)],startPoint:.topTrailing,endPoint:.bottomLeading))
            }
            .overlay {
                RoundedRectangle(cornerRadius:22,style:.continuous)
                    .strokeBorder(LinearGradient(colors:[tint.opacity(0.32),.white.opacity(0.07),.white.opacity(0.035)],startPoint:.topTrailing,endPoint:.bottomLeading),lineWidth:1)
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
            Circle().strokeBorder(.cyan.opacity(0.13),lineWidth:1)
            Circle().strokeBorder(.cyan.opacity(0.25),lineWidth:1).padding(10)
            RoundedRectangle(cornerRadius:22,style:.continuous)
                .strokeBorder(.white.opacity(0.18),lineWidth:1)
                .rotationEffect(.degrees(45)).padding(18)
            Capsule().fill(Color.black)
                .overlay(Capsule().strokeBorder(.cyan.opacity(0.85),lineWidth:1.5))
                .frame(width:64,height:25)
                .shadow(color:.cyan.opacity(0.40),radius:14)
            Circle().fill(.cyan).frame(width:7,height:7).offset(x:21)
        }
        .frame(width:110,height:110)
        .accessibilityHidden(true)
    }
}

struct AlphaIntro: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false
    var body: some View {
        ZStack {
            AlphaBackdrop(accent:.cyan)
            VStack(spacing:16) {
                AlphaMark()
                Text("الجزيرة")
                    .font(.system(size:48,weight:.heavy))
                    .foregroundStyle(.white)
                Text("ألفا • مركز الحساسات")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.cyan)
                Image("AlphaSticker")
                    .resizable().scaledToFit()
                    .frame(width:86,height:86)
                    .clipShape(RoundedRectangle(cornerRadius:17))
                    .accessibilityHidden(true)
                HStack(spacing:4) {
                    ForEach(0..<5) { i in
                        Capsule().fill(.cyan.opacity(0.25+Double(i)*0.14)).frame(width:14,height:3)
                    }
                }
            }
            .opacity(visible ? 1 : 0)
            .scaleEffect(visible || reduceMotion ? 1 : 0.92)
        }
        .onAppear { withAnimation(reduceMotion ? nil : .easeOut(duration:0.6)) { visible=true } }
    }
}
