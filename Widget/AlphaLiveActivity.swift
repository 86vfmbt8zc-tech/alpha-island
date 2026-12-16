import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct AlphaWidgetBundle: WidgetBundle {
    var body: some Widget { AlphaLiveActivity() }
}

struct AlphaLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for:AlphaAttributes.self) { context in
            let state=context.state
            let mode=IslandPolicy.effective(state.islandMode,stale:context.isStale,kind:state.kind)
            VStack(spacing:9) {
                HStack(spacing:7) {
                    Image(systemName:state.symbol).foregroundStyle(IslandDisplay.color(state,mode))
                    Text(IslandDisplay.title(state)).font(.subheadline.weight(.semibold))
                    Spacer(minLength:4)
                    StatusTag(mode:mode)
                }
                IslandBody(state:state,mode:mode)
                if mode == .snapshot,let sampled=state.sampledAt {
                    HStack { Text("آخر قياس"); Spacer(); Text(sampled,style:.relative) }
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(13)
            .foregroundStyle(.white)
            .environment(\.layoutDirection,.rightToLeft)
            .environment(\.locale,Locale(identifier:"ar"))
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(IslandDisplay.color(state,mode))
            .widgetURL(URL(string:"alphaisland://tool/\(state.kind)"))
        } dynamicIsland: { context in
            let state=context.state
            let mode=IslandPolicy.effective(state.islandMode,stale:context.isStale,kind:state.kind)
            let tint=IslandDisplay.color(state,mode)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName:state.symbol)
                        .font(.system(size:16,weight:.semibold))
                        .foregroundStyle(tint)
                        .padding(.leading,6)
                        .accessibilityLabel(IslandDisplay.title(state))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(IslandDisplay.title(state))
                        .font(.system(size:11,weight:.semibold))
                        .foregroundStyle(tint)
                        .lineLimit(1).minimumScaleFactor(0.65)
                        .padding(.trailing,6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing:3) {
                        IslandBody(state:state,mode:mode)
                        HStack(spacing:4) {
                            StatusTag(mode:mode)
                            Spacer(minLength:0)
                            if state.kind == "drive" && (mode == .live || mode == .snapshot),state.label1 != "—" {
                                Text(state.label1).font(.system(size:10,weight:.medium)).foregroundStyle(.secondary)
                            }
                            if mode == .snapshot,let sampled=state.sampledAt {
                                Text(sampled,style:.relative)
                                    .font(.system(size:9,weight:.medium))
                                    .foregroundStyle(.white.opacity(0.52))
                            } else if mode == .paused || mode == .ready {
                                if state.kind != "zapier" {
                                    Image(systemName:"arrow.up.left").font(.system(size:9,weight:.semibold))
                                        .foregroundStyle(.white.opacity(0.4))
                                }
                            }
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal,12)
                    .padding(.bottom,7)
                    .frame(maxWidth:.infinity)
                    .environment(\.layoutDirection,.rightToLeft)
                    .environment(\.locale,Locale(identifier:"ar"))
                }
            } compactLeading: {
                Image(systemName:state.symbol)
                    .font(.system(size:14,weight:.semibold))
                    .foregroundStyle(tint)
            } compactTrailing: {
                IslandCompactReadout(state:state,mode:mode)
            } minimal: {
                Image(systemName:state.symbol)
                    .font(.system(size:13,weight:.semibold))
                    .foregroundStyle(tint)
            }
            .keylineTint(tint.opacity(0.28))
            .widgetURL(URL(string:"alphaisland://tool/\(state.kind)"))
        }
    }
}

private struct StatusTag: View {
    var mode:IslandMode
    var body:some View {
        HStack(spacing:4) {
            Image(systemName:IslandDisplay.statusIcon(mode))
                .font(.system(size:8,weight:.semibold))
            Text(mode.title).font(.system(size:9,weight:.medium)).lineLimit(1)
        }
        .foregroundStyle(IslandDisplay.statusColor(mode))
        .accessibilityElement(children:.combine)
    }
}

private struct IslandBody: View {
    var state:AlphaAttributes.ContentState
    var mode:IslandMode
    var body:some View {
        Group {
            if state.kind == "nfc" {
                IslandNFCControls(state:state,mode:mode)
            } else if state.kind == "zapier" {
                IslandActions(state:state)
            } else if NativePrimary.kinds.contains(state.kind) && NativePrimary.value(state) != "—" && (mode == .live || mode == .snapshot) {
                NativeIslandPrimary(state:state,mode:mode)
            } else if mode == .live || mode == .result {
                IslandLiveBody(state:state)
            } else {
                IslandStatusBody(state:state,mode:mode)
            }
        }
        .frame(maxWidth:.infinity)
        .frame(minHeight:57)
        .padding(.vertical,2)
    }
}

private struct IslandStatusBody: View {
    var state:AlphaAttributes.ContentState
    var mode:IslandMode
    private var tint:Color { IslandDisplay.statusColor(mode) }
    private var message:String {
        switch mode {
        case .snapshot: return "قراءة محفوظة، لا تُحدّث الآن"
        case .paused:
            switch state.kind {
            case "nfc": return "اقرأ البطاقة داخل التطبيق"
            case "vision","lidar": return "الكاميرا تحتاج فتح التطبيق"
            case "uwb": return "افتح التطبيق وأعد ربط الجهاز"
            case "bluetooth": return "البحث عن الأجهزة داخل التطبيق"
            case "guardian": return "الحارس لا يراقب في الخلفية"
            default:return "افتح التطبيق لتحديث القياس"
            }
        case .waiting:
            return state.detail.contains("بانتظار") || state.detail.contains("جار") ? state.detail : "بانتظار قراءة جديدة"
        case .unavailable: return state.detail.isEmpty ? "القياس غير متاح" : state.detail
        case .ready: return "ابدأ الأداة داخل التطبيق"
        default:return state.detail
        }
    }
    var body:some View {
        HStack(spacing:11) {
            ZStack {
                RoundedRectangle(cornerRadius:13).fill(tint.opacity(0.09))
                RoundedRectangle(cornerRadius:13).strokeBorder(tint.opacity(0.24),lineWidth:1)
                Image(systemName:IslandDisplay.statusIcon(mode))
                    .font(.system(size:22,weight:.medium))
                    .foregroundStyle(tint)
            }.frame(width:52,height:51)
            VStack(alignment:.leading,spacing:4) {
                Text(mode == .snapshot && state.value != "—" ? IslandDisplay.expandedValue(state) : mode.title)
                    .font(.system(size:mode == .snapshot ? 23 : 16,weight:.semibold,design:.rounded))
                    .lineLimit(1).minimumScaleFactor(0.55)
                Text(message)
                    .font(.system(size:10,weight:.medium))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(2).minimumScaleFactor(0.75)
            }.frame(maxWidth:.infinity,alignment:.leading)
            if mode == .snapshot {
                Image(systemName:"clock.arrow.circlepath")
                    .font(.system(size:19,weight:.light))
                    .foregroundStyle(tint.opacity(0.7))
                    .padding(.horizontal,3)
            }
        }
        .accessibilityElement(children:.combine)
    }
}

private struct IslandNFCControls: View {
    let state:AlphaAttributes.ContentState
    let mode:IslandMode
    var body:some View {
        VStack(spacing:7) {
            HStack(spacing:6) {
                Image(systemName:state.symbol).foregroundStyle(IslandDisplay.statusColor(mode))
                    .contentTransition(.symbolEffect(.replace))
                Text(mode == .paused ? "افتح التطبيق" : state.value)
                    .font(.caption.weight(.semibold)).lineLimit(1)
                Spacer(minLength:0)
            }
            HStack(spacing:6) {
                action("فحص","wave.3.right","scan",.teal)
                action("تعديل","square.and.pencil","edit",.white)
                action("مسح","eraser","erase",.orange)
            }
        }.padding(.vertical,3)
    }
    private func action(_ title:String,_ symbol:String,_ value:String,_ color:Color)->some View {
        Link(destination:URL(string:"alphaisland://tool/nfc?action=\(value)")!) {
            Label(title,systemImage:symbol)
                .font(.system(size:11,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth:.infinity,minHeight:36)
                .foregroundStyle(color).background(color.opacity(0.14),in:Capsule())
        }
    }
}

private struct IslandActions: View {
    var state:AlphaAttributes.ContentState
    var body:some View {
        VStack(spacing:6) {
            if state.buttons.isEmpty {
                HStack {
                    Image(systemName:"bolt.horizontal.circle").font(.title2).foregroundStyle(.orange)
                    Text("أضف أزرار الأتمتة من التطبيق").font(.caption.weight(.medium))
                    Spacer(minLength:0)
                }.padding(.vertical,8)
            } else {
                HStack(spacing:6) {
                    ForEach(Array(state.buttons.prefix(3)),id:\.index) { action in
                        Button(intent:RunZapIntent(buttonID:action.buttonID ?? "")) {
                            HStack(spacing:4) {
                                Image(systemName:"bolt.fill").font(.system(size:10,weight:.semibold))
                                Text(action.label).font(.system(size:11,weight:.semibold))
                                    .lineLimit(1).minimumScaleFactor(0.55)
                            }
                            .frame(maxWidth:.infinity,minHeight:36)
                            .foregroundStyle(.orange)
                            .background(.orange.opacity(0.13),in:Capsule())
                            .overlay { Capsule().strokeBorder(.orange.opacity(0.28),lineWidth:1) }
                        }.buttonStyle(.plain).disabled(action.buttonID == nil)
                    }
                }
                Text("تنفيذ الأزرار يحتاج اتصالًا بالإنترنت").font(.system(size:9)).foregroundStyle(.secondary)
            }
        }
    }
}

private struct IslandMetric: View {
    var title:String
    var value:String
    var tint:Color = .white
    var large=false
    var body:some View {
        VStack(spacing:3) {
            Text(value.isEmpty ? "—" : value)
                .font(.system(size:large ? 22 : 14,weight:.semibold,design:.rounded).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1).minimumScaleFactor(0.48)
                .contentTransition(.numericText())
            Text(title)
                .font(.system(size:9,weight:.medium))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1).minimumScaleFactor(0.65)
        }
        .frame(maxWidth:.infinity)
        .accessibilityElement(children:.combine)
    }
}

private struct IslandDial: View {
    var symbol:String
    var fraction:Double?
    var tint:Color
    var angle:Double = 0
    var body:some View {
        ZStack {
            Circle().fill(RadialGradient(colors:[tint.opacity(0.14),.clear],center:.center,startRadius:0,endRadius:29))
            Circle().strokeBorder(tint.opacity(0.14),lineWidth:4)
            if let fraction {
                Circle().trim(from:0,to:CGFloat(min(max(fraction,0),1)))
                    .stroke(tint,style:StrokeStyle(lineWidth:4,lineCap:.round))
                    .rotationEffect(.degrees(-90))
                    .padding(2)
            } else {
                Circle().strokeBorder(tint.opacity(0.3),style:StrokeStyle(lineWidth:0.8,dash:[2,4])).padding(5)
            }
            Image(systemName:symbol).font(.system(size:21,weight:.medium))
                .rotationEffect(.degrees(angle))
                .foregroundStyle(tint)
        }.frame(width:51,height:51)
        .accessibilityHidden(true)
    }
}

private struct IslandLiveBody: View {
    var state:AlphaAttributes.ContentState
    private var tint:Color { Tint.color(state.tint) }
    var body:some View {
        Group {
            switch state.kind {
            case "drive": WideDriveInstrument(state:state)
            case "charge": charge
            case "network": network
            case "noise": noise
            case "guardian": guardian
            case "compass": compass
            case "steps": steps
            case "bluetooth": bluetooth
            case "force","vibration","magnetic","barometer","thermal","lidar":
                WideSensorInstrument(state:state)
            case "soundAI": sound
            case "spectrum": spectrum
            case "navigation","uwb": direction
            case "vision": vision
            case "horizon": AdvancedInstrument(state:state,compact:true)
            case "systemMonitor": system
            case "internetPro": internet
            case "trip": trip
            default:
                IslandMetric(title:state.detail,value:state.value,tint:tint,large:true)
            }
        }.frame(maxWidth:.infinity)
        .frame(minHeight:57)
    }
    private var charge:some View {
        HStack(spacing:8) {
            ChargeRail(level:state.number,charging:state.number2>0,compact:true)
                .frame(maxWidth:.infinity)
            VStack(spacing:5) {
                IslandMetric(title:state.number2>0 ? "وقت الامتلاء" : "البطارية",value:state.number2>0 ? state.label2 : "غير موصول")
                if state.label1 != "—" { Text(state.label1).font(.system(size:10,weight:.medium)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.6) }
            }.frame(maxWidth:88)
        }
    }
    private var network:some View {
        HStack(spacing:7) {
            IslandMetric(title:"↓ تنزيل",value:state.label1,tint:.cyan)
            VStack(spacing:3) {
                DualTrace(first:state.series,second:state.series2).frame(width:74,height:30)
                    .accessibilityHidden(true)
                Text(state.detail).font(.system(size:8,weight:.medium)).foregroundStyle(state.alert ? .orange : .secondary)
                    .lineLimit(1).minimumScaleFactor(0.55)
            }.frame(width:79)
            IslandMetric(title:"↑ رفع",value:state.label2,tint:.purple)
        }
    }
    private var noise:some View {
        HStack(spacing:8) {
            IslandMetric(title:"ديسيبل تقريبي",value:"\(Int(state.number))",tint:state.alert ? .orange : .white,large:true)
            SignalColumns(values:Array(state.series.suffix(14)),tint:state.alert ? .orange : .pink)
                .frame(width:86,height:38).accessibilityHidden(true)
            IslandMetric(title:"المستوى",value:state.label1,tint:.pink)
        }
    }
    private var guardian:some View {
        HStack(spacing:9) {
            IslandDial(symbol:state.alert ? "exclamationmark.shield.fill" : "lock.shield.fill",fraction:nil,tint:state.alert ? .red : .indigo)
            VStack(alignment:.leading,spacing:4) {
                Text(state.value).font(.system(size:21,weight:.bold)).foregroundStyle(state.alert ? .red : .white)
                Text(state.detail).font(.system(size:10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
            }.frame(maxWidth:.infinity,alignment:.leading)
            IslandMetric(title:"الحساسية",value:state.label1.replacingOccurrences(of:"الحساسية ",with:""))
        }
    }
    private var compass:some View {
        HStack(spacing:8) {
            IslandDial(symbol:"location.north.fill",fraction:nil,tint:.orange,angle:state.number)
            IslandMetric(title:"الاتجاه",value:state.value,large:true)
            IslandMetric(title:"الموقع",value:state.detail.isEmpty ? "—" : state.detail,tint:.orange)
        }
    }
    private var steps:some View {
        HStack(spacing:8) {
            IslandDial(symbol:"figure.walk",fraction:state.progress,tint:.green)
            IslandMetric(title:"خطوة اليوم",value:state.value,large:true)
            VStack(spacing:5) {
                IslandMetric(title:"المسافة",value:state.label1)
                IslandMetric(title:"الطوابق",value:state.label2)
            }.frame(maxWidth:.infinity)
        }
    }
    private var bluetooth:some View {
        HStack(spacing:7) {
            IslandMetric(title:"أجهزة تبث",value:state.value,large:true)
            SignalColumns(values:state.series,tint:.blue).frame(width:80,height:42).accessibilityHidden(true)
            IslandMetric(title:"أقوى إشارة",value:state.label1,tint:.cyan)
        }
    }
    private var sound:some View {
        HStack(spacing:8) {
            IslandDial(symbol:"waveform",fraction:state.progress,tint:.purple)
            IslandMetric(title:"الصوت المحتمل",value:state.value,large:true)
            IslandMetric(title:"ثقة النموذج",value:state.label1.replacingOccurrences(of:"ثقة ",with:""),tint:.purple)
        }
    }
    private var spectrum:some View {
        HStack(spacing:9) {
            SignalColumns(values:state.series,tint:.pink).frame(width:110,height:43).accessibilityHidden(true)
            IslandMetric(title:state.value == "هادئ" ? "لا تردد واضح" : "أقوى تردد · هرتز",value:state.value,tint:.pink,large:true)
        }
    }
    private var direction:some View {
        let known=state.label2 == "اتجاه مباشر" || state.label2 == "اتجاه الجهاز"
        return HStack(spacing:9) {
            IslandDial(symbol:known ? "location.north.fill" : "scope",fraction:nil,tint:tint,angle:known ? state.number2 : 0)
            IslandMetric(title:state.kind == "uwb" ? "مسافة UWB" : "مسافة مباشرة",value:state.value,large:true)
            IslandMetric(title:"الاتجاه",value:known ? "\(Int(state.number2.rounded()))°" : "—",tint:tint)
        }
    }
    private var vision:some View {
        HStack(spacing:9) {
            IslandDial(symbol:"viewfinder",fraction:state.progress,tint:.teal)
            IslandMetric(title:"ثقة التصنيف",value:state.value,large:true)
            IslandMetric(title:"الكاميرا",value:"نشطة",tint:.teal)
        }
    }
    private var system:some View {
        HStack(spacing:7) {
            IslandMetric(title:"معالج التطبيق",value:state.value,large:true)
            IslandMetric(title:"ذاكرة الجهاز",value:state.label1.replacingOccurrences(of:"ذاكرة الجهاز ",with:""),tint:.orange)
            IslandMetric(title:"تخزين متاح",value:state.label2.replacingOccurrences(of:"متاح ",with:""))
        }
    }
    private var internet:some View {
        HStack(spacing:7) {
            IslandMetric(title:"استجابة HTTPS",value:state.value,large:true)
            IslandMetric(title:"التذبذب",value:state.label1.replacingOccurrences(of:"تذبذب ",with:""))
            IslandMetric(title:"التنزيل",value:state.label2.replacingOccurrences(of:"تنزيل ",with:""),tint:.cyan)
        }
    }
    private var trip:some View {
        HStack(spacing:7) {
            IslandMetric(title:"المسافة",value:state.value,large:true)
            IslandMetric(title:"أعلى سرعة",value:state.label1.replacingOccurrences(of:"الأعلى ",with:""),tint:.green)
            VStack(spacing:3) {
                Text(state.since,style:.timer).font(.system(size:13,weight:.semibold,design:.rounded).monospacedDigit())
                    .lineLimit(1).minimumScaleFactor(0.55)
                Text("مدة الرحلة").font(.system(size:9)).foregroundStyle(.secondary)
            }.frame(maxWidth:.infinity)
        }
    }
}

private struct DualTrace: View {
    var first:[Double]
    var second:[Double]
    var body:some View {
        Canvas { context,size in
            let mid=size.height/2
            var baseline=Path()
            baseline.move(to:CGPoint(x:0,y:mid));baseline.addLine(to:CGPoint(x:size.width,y:mid))
            context.stroke(baseline,with:.color(.white.opacity(0.12)),lineWidth:0.8)
            for (values,tint,direction) in [(first,Color.cyan,CGFloat(-1)),(second,Color.purple,CGFloat(1))] {
                guard values.count>1 else { continue }
                let step=size.width/CGFloat(values.count-1)
                var path=Path()
                for (i,value) in values.enumerated() {
                    let f=CGFloat(min(max(value,0),1))
                    let point=CGPoint(x:CGFloat(i)*step,y:mid+direction*f*(mid-2))
                    if i==0 { path.move(to:point) } else { path.addLine(to:point) }
                }
                context.stroke(path,with:.color(tint),style:StrokeStyle(lineWidth:1.6,lineCap:.round,lineJoin:.round))
            }
        }
    }
}
