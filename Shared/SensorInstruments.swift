import SwiftUI

struct GuideBand {
    let name: String
    let range: String
    let color: Color
}

struct ReadingGuide {
    let title: String
    let message: String
    let color: Color
    let symbol: String
    let bands: [GuideBand]
    let note: String
}

enum SignalGuide {
    static func strength(_ rssi: Int) -> (title: String, color: Color, bars: Int) {
        if rssi >= -50 { return ("قوية جدًا", .green, 4) }
        if rssi >= -65 { return ("قوية", .cyan, 3) }
        if rssi >= -80 { return ("متوسطة", .orange, 2) }
        return ("ضعيفة", .gray, 1)
    }
}

enum SensorGuide {
    static func supports(_ kind: String) -> Bool {
        ["force", "thermal", "bluetooth", "barometer", "magnetic", "lidar", "steps", "vibration"].contains(kind)
    }

    static func read(_ s: AlphaAttributes.ContentState) -> ReadingGuide {
        let n = s.number
        let accent = Tint.color(s.tint)
        let ready = s.value != "—" && !s.value.isEmpty
        var title = "بانتظار القياس"
        var message = "ابدأ القياس لعرض بيانات حقيقية."
        var color = Color.gray
        var symbol = "info.circle"
        var bands: [GuideBand] = []
        var note = ""
        switch s.kind {
        case "magnetic":
            bands = [
                .init(name: "أقل من المجال الأرضي المعتاد", range: "أقل من 25 µT", color: .cyan),
                .init(name: "نطاق الأرض التقريبي", range: "25–65 µT", color: .green),
                .init(name: "أعلى من نطاق الأرض", range: "65–200 µT", color: .orange),
                .init(name: "مجال محلي قوي أو انحراف", range: "أكثر من 200 µT", color: .purple)
            ]
            note = "مرجع NOAA للمجال الأرضي: نحو 25–65 ميكروتسلا. بقية الفئات وصفية، وليست حدود أمان أو دليلًا على جهاز مخفي. إزالة غطاء مغناطيسي والابتعاد عن الشاحن والمعادن يساعدان على المقارنة."
            if ready {
                if n < 25 {
                    title = "أقل من المجال الأرضي المعتاد"; color = .cyan
                    message = "قد تتأثر القراءة بالموقع أو اتجاه الهاتف أو الحساس. قارنها في مكان مفتوح."
                } else if n <= 65 {
                    title = "ضمن نطاق الأرض المعتاد"; color = .green
                    message = "المجال قريب من المجال المغناطيسي الطبيعي للأرض. لا يعني ذلك غياب مصادر أخرى."
                } else {
                    title = n > 200 ? "مجال محلي قوي" : "أعلى من نطاق الأرض"; color = n > 200 ? .purple : .orange
                    message = "جرّب فصل الشاحن أو إزالة الغطاء المغناطيسي، ثم ابتعد عن المعادن والأجهزة وقارن القراءة."
                }
                symbol = "scope"
            }
        case "bluetooth":
            bands = [
                .init(name: "قوية جدًا", range: "−50 dBm أو أعلى", color: .green),
                .init(name: "قوية", range: "−65 إلى −51", color: .cyan),
                .init(name: "متوسطة", range: "−80 إلى −66", color: .orange),
                .init(name: "ضعيفة", range: "أقل من −80", color: .gray)
            ]
            note = "التصنيفات تقريبية لقوة الإشارة المستقبلة. الرقم الأقرب إلى الصفر أقوى. لا يحدد المسافة أو الاتجاه، ولا يعني أن الجهاز متصل بهاتفك."
            if ready {
                if n == 0 || s.number2 == 0 {
                    title = "لا إشارات مرصودة"; color = .gray
                    message = "قد تكون الأجهزة غير قابلة للاكتشاف أو خارج مدى الاستقبال."
                } else {
                    let level = SignalGuide.strength(Int(s.number2))
                    title = "أقوى إشارة: " + level.title; color = level.color
                    message = "تتغير قوة الإشارة بسبب المسافة والعوائق وقدرة الإرسال. الأعمدة تمثل أجهزة مرصودة، وليست مواقع على خريطة."
                }
                symbol = "antenna.radiowaves.left.and.right"
            }
        case "thermal":
            bands = [
                .init(name: "طبيعية", range: "المستوى 1", color: .green),
                .init(name: "دافئة", range: "المستوى 2", color: .yellow),
                .init(name: "مرتفعة", range: "المستوى 3", color: .orange),
                .init(name: "حرجة", range: "المستوى 4", color: .red)
            ]
            note = "هذه حالات iOS الحرارية الرسمية، وليست درجات مئوية."
            if ready {
                title = s.value; color = n == 0 ? .green : (n == 1 ? .yellow : (n == 2 ? .orange : .red))
                symbol = "thermometer.medium"
                message = n >= 2 ? "خفّف الاستخدام والشحن إذا كان الهاتف ساخنًا واتركه يبرد طبيعيًا." : "يرصد النظام الحمل الحراري. قد ترتفع الحالة أثناء الشحن أو تشغيل الألعاب."
            }
        case "barometer":
            bands = [
                .init(name: "قراءة الضغط", range: "hPa", color: .teal),
                .init(name: "مرجع سطح البحر القياسي", range: "1013.25 hPa", color: .cyan),
                .init(name: "الارتفاع النسبي", range: "متر من نقطة البدء", color: .orange)
            ]
            note = "الضغط المطلق ينخفض مع الارتفاع ويتغير مع الطقس. لا تقارن قراءة الجبل بضغط سطح البحر ولا تعتبرها إنذارًا صحيًا."
            if ready {
                title = "ضغط محلي"; color = .teal; symbol = "barometer"
                message = "الرسم يوضح تغير الضغط في مكانك. الارتفاع النسبي يوضح الصعود أو النزول منذ بدء القياس."
            }
        case "force", "vibration":
            let vibration = s.kind == "vibration"
            let low = vibration ? 0.03 : 0.1
            let high = vibration ? 0.15 : 0.5
            bands = [
                .init(name: "حركة خفيفة", range: vibration ? "أقل من 0.03 g" : "أقل من 0.1 g", color: .green),
                .init(name: "حركة ملحوظة", range: vibration ? "0.03–0.15 g" : "0.1–0.5 g", color: .cyan),
                .init(name: "حركة أقوى", range: vibration ? "أكثر من 0.15 g" : "أكثر من 0.5 g", color: .orange)
            ]
            note = "فئات مرئية تقريبية لقراءات الهاتف وليست حدود أمان للقيادة أو الصحة أو المعدات. 1 g ≈ 9.81 م/ث²."
            if ready {
                title = n < low ? "حركة خفيفة" : (n <= high ? "حركة ملحوظة" : "حركة قوية")
                color = n < low ? .green : (n <= high ? .cyan : .orange)
                symbol = vibration ? "waveform.path" : "speedometer"
                message = vibration ? "يقيس متوسط شدة الاهتزاز خلال نافذة القياس. ثبّت الهاتف للمقارنة بين سطحين." : "يقيس التسارع الخطي بعد إزالة الجاذبية. يقترب من الصفر عند السكون أو السرعة الثابتة."
            }
        case "lidar":
            bands = [
                .init(name: "قريب", range: "أقل من 1 م", color: .green),
                .init(name: "متوسط", range: "1–3 م", color: .cyan),
                .init(name: "أبعد", range: "أكثر من 3 م", color: .orange)
            ]
            note = "فئات عرض للمسافة، وليست حدود دقة. الزجاج والأسطح العاكسة قد تعطي قراءة غير دقيقة. الكاميرا في المقدمة فقط."
            if ready {
                title = n < 1 ? "جسم قريب" : (n <= 3 ? "مسافة متوسطة" : "جسم أبعد")
                color = accent; symbol = "viewfinder"
                message = "المسافة تقديرية من مركز صورة الكاميرا إلى السطح. لا يُستخدم الرسم كخريطة عمق كاملة."
            }
        case "steps":
            bands = [
                .init(name: "الخطوات", range: "من بداية اليوم", color: .green),
                .init(name: "المسافة", range: "كم", color: .cyan),
                .init(name: "الطوابق", range: "إن أتاحها الحساس", color: .orange)
            ]
            note = "لا يوجد عدد خطوات إلزامي للجميع. القراءة تعتمد على حمل الهاتف والأذونات."
            if ready {
                title = n == 0 ? "لا خطوات مسجلة" : "نشاط اليوم"; color = .green; symbol = "figure.walk"
                message = "الرقم هو مجموع خطواتك المسجلة منذ بداية اليوم، وليس عدد الخطوات في الدقيقة."
            }
        default: break
        }
        if !ready { message = s.detail == "متوقف" ? "ابدأ القياس لترى تفسيرًا يتغير مع القراءة." : s.detail }
        return ReadingGuide(title: title, message: message, color: color, symbol: symbol, bands: bands, note: note)
    }
}

// One geometry per sensor, used at two sizes. Data-driven marks are distinguished from decorative grids.
struct SensorInstrument: View {
    var state: AlphaAttributes.ContentState
    var compact = false

    private var guide: ReadingGuide { SensorGuide.read(state) }
    private var tint: Color { Tint.color(state.tint) }
    var body: some View {
        if compact {
            HStack(spacing: 10) {
                SensorGeometry(state: state)
                    .frame(width: 68, height: 64)
                VStack(alignment: .leading, spacing: 3) {
                    readout
                    Text(guide.title)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(guide.color)
                        .lineLimit(1).minimumScaleFactor(0.65)
                    if state.kind == "thermal" {
                        thermalScale
                    } else if state.kind == "bluetooth" || state.kind == "magnetic" || state.kind == "force" || state.kind == "vibration" {
                        SensorTrace(state: state).frame(height: 13)
                    } else {
                        Text(state.label2.isEmpty ? state.label1 : state.label2)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                SensorGeometry(state: state)
                    .frame(height: 155)
                    .frame(maxWidth: .infinity)
                readout
                Text(guide.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(guide.color)
                if state.kind == "thermal" { thermalScale }
                else if !state.series.isEmpty {
                    SensorTrace(state: state).frame(height: 52)
                    HStack {
                        Text(state.kind == "bluetooth" ? "أقوى الإشارات" : "القراءات الأخيرة")
                        Spacer()
                        Text(state.kind == "bluetooth" ? "ترتيب القوة" : "الآن")
                    }.font(.caption2).foregroundStyle(.secondary)
                }
                if !state.label1.isEmpty || !state.label2.isEmpty {
                    HStack(alignment: .top, spacing: 8) {
                        Text(state.label1)
                        Spacer(minLength: 4)
                        Text(state.label2).multilineTextAlignment(.trailing)
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.65))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var readout: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(state.value)
                .font(.system(size: compact ? 22 : 42, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.5)
            if let unit = unit {
                Text(unit)
                    .font(.system(size: compact ? 9 : 13, weight: .medium))
                    .foregroundStyle(tint)
                    .lineLimit(1).minimumScaleFactor(0.65)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var unit: String? {
        switch state.kind {
        case "magnetic": return "µT"
        case "force", "vibration": return "g"
        case "barometer": return "hPa"
        case "steps": return "خطوة"
        case "bluetooth": return "جهاز"
        case "lidar": return "م"
        default: return nil
        }
    }

    private var thermalScale: some View {
        HStack(spacing: 4) {
            ForEach(0..<4) { i in
                let colors: [Color] = [.green, .yellow, .orange, .red]
                Capsule().fill(state.value != "—" && i <= Int(state.number) ? colors[i] : Color.white.opacity(0.10))
                    .frame(height: compact ? 6 : 12)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

private struct SensorTrace: View {
    var state: AlphaAttributes.ContentState
    var body: some View {
        Canvas { context, size in
            let tint = Tint.color(state.tint)
            var grid = Path()
            for i in 0...16 {
                let x = size.width * CGFloat(i) / 16
                grid.move(to: CGPoint(x: x, y: 0)); grid.addLine(to: CGPoint(x: x, y: size.height))
            }
            for i in 0...3 {
                let y = size.height * CGFloat(i) / 3
                grid.move(to: CGPoint(x: 0, y: y)); grid.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(grid, with: .color(.white.opacity(0.09)), lineWidth: 0.5)
            let data = state.series.filter { $0.isFinite }
            guard !data.isEmpty else { return }
            if ["bluetooth", "force", "vibration"].contains(state.kind) {
                let count = max(data.count, state.kind == "bluetooth" ? 6 : 24)
                let dx = size.width / CGFloat(count)
                for (i, v) in data.enumerated() {
                    let h = max(1, CGFloat(min(max(v, 0), 1)) * (size.height - 2))
                    let x = CGFloat(i) * dx
                    let rect = CGRect(x: x + 1, y: size.height - h, width: max(1, dx - 2), height: h)
                    context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .linearGradient(Gradient(colors: [tint, tint.opacity(0.30)]), startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x, y: size.height)))
                }
            } else {
                let dx = max(0, size.width - 6) / CGFloat(max(data.count - 1, 1))
                var line = Path()
                for (i, v) in data.enumerated() {
                    let point = CGPoint(x: 3 + CGFloat(i) * dx, y: 2 + (1 - CGFloat(min(max(v, 0), 1))) * max(0, size.height - 4))
                    if i == 0 { line.move(to: point) } else { line.addLine(to: point) }
                    context.fill(Path(ellipseIn: CGRect(x: point.x-1.6, y: point.y-1.6, width: 3.2, height: 3.2)), with: .color(tint))
                }
                context.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel("رسم القراءات الفعلية")
    }
}

private struct SensorGeometry: View {
    var state: AlphaAttributes.ContentState
    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width/2, y: size.height/2)
            let r = min(size.width, size.height) * 0.39
            let tint = Tint.color(state.tint)
            let ready = state.value != "—"
            switch state.kind {
            case "magnetic":
                // Isometric phone-axis projection. The vector comes only from real sensor axes.
                let basis = [CGVector(dx: 0.86, dy: 0.50), CGVector(dx: -0.86, dy: 0.50), CGVector(dx: 0, dy: -1)]
                let colors: [Color] = [.pink, .cyan, .purple]
                for i in 1...3 {
                    let rr = r * CGFloat(i) / 3
                    let rect = CGRect(x: center.x-rr, y: center.y-rr*0.52, width: rr*2, height: rr*1.04)
                    ctx.stroke(Path(ellipseIn: rect), with: .color(tint.opacity(0.17)), lineWidth: 0.8)
                }
                for i in 0..<3 {
                    let b = basis[i]
                    let p = CGPoint(x: center.x+b.dx*r, y: center.y+b.dy*r)
                    let q = CGPoint(x: center.x-b.dx*r, y: center.y-b.dy*r)
                    line(ctx, q, p, colors[i].opacity(0.55), width: 1)
                    ctx.draw(Text(["س","ص","ع"][i]).font(.system(size: max(7,r*0.18), weight: .semibold)).foregroundColor(colors[i]), at: p)
                }
                if ready && state.series2.count == 3 {
                    var dx: CGFloat = 0; var dy: CGFloat = 0
                    for i in 0..<3 {
                        let v = CGFloat(state.series2[i]*2-1)
                        dx += basis[i].dx*v; dy += basis[i].dy*v
                    }
                    let norm = max(1, hypot(dx, dy))
                    let p = CGPoint(x: center.x+dx/norm*r*0.84, y: center.y+dy/norm*r*0.84)
                    line(ctx, center, p, tint, width: 2.5)
                    dot(ctx, p, r: max(3,r*0.07), color: tint)
                    dot(ctx, center, r: 2, color: .white)
                }
            case "bluetooth":
                // Concentric rings are decorative; columns encode received signal strength, not direction.
                for i in 1...4 {
                    let rr = r*CGFloat(i)/4
                    ctx.stroke(Path(ellipseIn: CGRect(x: center.x-rr,y: center.y-rr,width:rr*2,height:rr*2)),with:.color(tint.opacity(0.18)),lineWidth:0.8)
                }
                line(ctx, CGPoint(x:center.x-r,y:center.y), CGPoint(x:center.x+r,y:center.y), tint.opacity(0.18), width:0.7)
                line(ctx, CGPoint(x:center.x,y:center.y-r), CGPoint(x:center.x,y:center.y+r), tint.opacity(0.18), width:0.7)
                let bars = ready && state.number2 < 0 ? SignalGuide.strength(Int(state.number2)).bars : 0
                for i in 0..<4 {
                    let hh = r*(0.30+CGFloat(i)*0.23)
                    let x = center.x-r*0.54+CGFloat(i)*r*0.30
                    let rect = CGRect(x:x,y:center.y+r*0.34-hh,width:r*0.20,height:hh)
                    ctx.fill(Path(roundedRect:rect,cornerRadius:r*0.05),with:.color(i<bars ? tint : tint.opacity(0.15)))
                }
            case "thermal":
                let colors: [Color] = [.green,.yellow,.orange,.red]
                for i in 0..<4 {
                    let hh = r*1.45
                    let x = center.x-r*0.76+CGFloat(i)*r*0.42
                    let rect = CGRect(x:x,y:center.y-hh/2,width:r*0.29,height:hh)
                    ctx.fill(Path(roundedRect:rect,cornerRadius:r*0.13),with:.color(ready && i<=Int(state.number) ? colors[i] : .white.opacity(0.10)))
                }
            case "barometer", "force":
                let low: Double = state.kind == "barometer" ? 650 : 0
                let high: Double = state.kind == "barometer" ? 1100 : 2
                let fraction = min(max((state.number-low)/(high-low),0),1)
                for i in 0...30 {
                    let angle = (-225.0+270.0*Double(i)/30)*Double.pi/180
                    let p = CGPoint(x:center.x+CGFloat(cos(angle))*r,y:center.y+CGFloat(sin(angle))*r)
                    let inner = r*(i%5==0 ? 0.78 : 0.87)
                    let q = CGPoint(x:center.x+CGFloat(cos(angle))*inner,y:center.y+CGFloat(sin(angle))*inner)
                    line(ctx,q,p,ready && Double(i)/30<=fraction ? tint : .white.opacity(0.18),width:i%5==0 ? 2.2 : 1)
                }
                if ready {
                    let angle = (-225+270*fraction)*Double.pi/180
                    let end = CGPoint(x:center.x+CGFloat(cos(angle))*r*0.7,y:center.y+CGFloat(sin(angle))*r*0.7)
                    line(ctx,center,end,tint,width:2.5)
                    dot(ctx,center,r:3,color:tint)
                }
                ctx.draw(Text(state.kind == "barometer" ? "hPa" : "g").font(.system(size:max(8,r*0.20))).foregroundColor(.white.opacity(0.6)),at:CGPoint(x:center.x,y:center.y+r*0.47))
            case "lidar":
                for i in 1...4 {
                    let rr = r*CGFloat(i)/4
                    let rect = CGRect(x:center.x-rr,y:center.y-rr,width:rr*2,height:rr*2)
                    ctx.stroke(Path(roundedRect:rect,cornerRadius:rr*0.20),with:.color(tint.opacity(0.14+Double(i)*0.09)),lineWidth:0.8)
                }
                line(ctx,CGPoint(x:center.x-r,y:center.y),CGPoint(x:center.x+r,y:center.y),tint.opacity(0.4),width:0.8)
                line(ctx,CGPoint(x:center.x,y:center.y-r),CGPoint(x:center.x,y:center.y+r),tint.opacity(0.4),width:0.8)
                if ready { dot(ctx,center,r:max(3,r*0.10),color:tint) }
            case "steps":
                let symbol = Text(Image(systemName:"figure.walk")).font(.system(size:r*1.05,weight:.medium)).foregroundColor(tint)
                let hex = polygon(center: center, radius: r, sides: 6)
                ctx.stroke(hex,with:.color(tint.opacity(0.42)),lineWidth:1.2)
                ctx.stroke(polygon(center:center,radius:r*0.82,sides:6),with:.color(tint.opacity(0.15)),lineWidth:0.7)
                ctx.draw(symbol,at:center)
            default:
                // Actual recent acceleration magnitude, not a simulated oscillation.
                for i in 0...4 {
                    let y=center.y-r+CGFloat(i)*r/2
                    line(ctx,CGPoint(x:center.x-r*1.1,y:y),CGPoint(x:center.x+r*1.1,y:y),tint.opacity(0.13),width:0.6)
                }
                let values=state.series.suffix(16)
                let count=max(values.count,1)
                for (i,v) in values.enumerated() {
                    let x=center.x-r+CGFloat(i)*r*2/CGFloat(max(count-1,1))
                    let hh=max(1,CGFloat(v)*r)
                    line(ctx,CGPoint(x:x,y:center.y-hh),CGPoint(x:x,y:center.y+hh),tint,width:2.5)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func line(_ ctx: GraphicsContext,_ a: CGPoint,_ b: CGPoint,_ color: Color,width: CGFloat) {
        var p=Path(); p.move(to:a); p.addLine(to:b)
        ctx.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
    }

    private func dot(_ ctx: GraphicsContext,_ p: CGPoint,r: CGFloat,color: Color) {
        ctx.fill(Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2)),with:.color(color))
    }

    private func polygon(center: CGPoint,radius: CGFloat,sides: Int) -> Path {
        var p=Path()
        for i in 0..<sides {
            let a=Double(i)*2*Double.pi/Double(sides)-Double.pi/2
            let v=CGPoint(x:center.x+CGFloat(cos(a))*radius,y:center.y+CGFloat(sin(a))*radius)
            if i==0 { p.move(to:v) } else { p.addLine(to:v) }
        }
        p.closeSubpath(); return p
    }
}
