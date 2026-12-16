import SwiftUI
import MapKit
import UIKit

struct AdvancedScreen: View {
    @ObservedObject var tool: AdvancedTool
    @EnvironmentObject private var hub: Hub
    @Environment(\.scenePhase) private var phase
    @State private var destinationQuery = ""
    @State private var peerToken = ""
    @State private var copied = false
    @State private var showPeerKey = false

    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                if tool.cameraOn {
                    SensorCameraView(session:tool.cameraSession)
                        .frame(height:290)
                        .overlay {
                            if tool.id == .navigation {
                                VStack(spacing:8) {
                                    if tool.label2 == "اتجاه مباشر" {
                                        Image(systemName:"location.north.fill").font(.system(size:65,weight:.semibold))
                                            .rotationEffect(.degrees(tool.number2))
                                            .foregroundStyle(.cyan).shadow(color:.black,radius:8)
                                    } else {
                                        Image(systemName:"scope").font(.largeTitle).foregroundStyle(.white)
                                    }
                                    Text("اتجاه مباشر، لا مسار انعطافات").font(.caption.weight(.medium))
                                        .padding(8).background(.black.opacity(0.7),in:Capsule())
                                }
                            } else {
                                Image(systemName:"viewfinder").font(.system(size:100,weight:.ultraLight)).foregroundStyle(.white.opacity(0.8))
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius:22))
                }
                VStack(alignment:.leading,spacing:14) {
                    HStack {
                        Label(tool.id.title,systemImage:tool.id.symbol).font(.headline).foregroundStyle(holdingsGold)
                        Spacer()
                        Label(tool.hasReading ? "قراءة متاحة" : (tool.running ? "بانتظار القياس" : "جاهز"),systemImage:"circle.fill")
                            .font(.caption).foregroundStyle(tool.hasReading ? .green : .secondary)
                    }
                    AlphaScanPanel(running:tool.running,valid:tool.hasReading,detail:tool.detail,since:tool.island.since,sampledAt:tool.lastSampleAt,finished:tool.id == .internetPro && tool.testFinished && tool.detail != "متوقف",grid:tool.id == .vision)
                    if tool.id == .trip {
                        NativeHero(state:tool.island,valid:tool.hasReading)
                    } else {
                        AdvancedInstrument(state:tool.island).alphaReveal()
                    }
                    if tool.id == .spectrum && !tool.series.isEmpty {
                        HStack {
                            Text("80 هرتز"); Spacer(); Text("12000 هرتز")
                        }.font(.caption2).foregroundStyle(.secondary)
                    }
                }.padding(16).alphaPanel(Tint.color(tool.id.tint))
                if tool.id == .navigation {
                    navigationControls
                } else if tool.id == .uwb {
                    peerControls
                } else if tool.id == .vision && (!tool.classifications.isEmpty || !tool.recognizedText.isEmpty) {
                    VStack(alignment:.leading,spacing:10) {
                        Text("تصنيفات المشهد").font(.headline)
                        ForEach(Array(tool.classifications.enumerated()),id:\.offset) { _,item in
                            Text(item).font(.caption.monospaced())
                        }
                        if !tool.recognizedText.isEmpty {
                            Divider()
                            Text("النص المكتشف").font(.headline)
                            ForEach(Array(tool.recognizedText.enumerated()),id:\.offset) { _,item in
                                Text(item).font(.subheadline).textSelection(.enabled)
                            }
                        }
                    }.padding(16).alphaPanel(.teal)
                } else if tool.id == .trip {
                    tripControls
                }
                VStack(alignment:.leading,spacing:12) {
                    Button {
                        tool.running ? hub.finish(tool.id) : hub.begin(tool.id)
                    } label: {
                        Label(tool.running ? "إيقاف" : (tool.id == .internetPro ? "بدء فحص الإنترنت" : "بدء الأداة"),
                              systemImage:tool.running ? "stop.fill" : "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth:.infinity).padding(14)
                            .foregroundStyle(tool.running ? Color.red : Color.white)
                            .background((tool.running ? Color.red : Tint.color(tool.id.tint)).opacity(0.18),in:RoundedRectangle(cornerRadius:13))
                    }.buttonStyle(AlphaPressStyle())
                    .sensoryFeedback(.selection,trigger:tool.running)
                    IslandToggle(id:tool.id)
                    Text(tool.explanation).font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal:false,vertical:true)
                }.padding(16).alphaPanel(Tint.color(tool.id.tint))
            }.padding(16)
        }
        .background(AlphaBackdrop(accent:Tint.color(tool.id.tint)))
        .navigationTitle(tool.id.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented:$showPeerKey) { AlphaSecretSheet(value:tool.tokenText,label:"رمز UWB") }
        .onDisappear {
            if tool.id == .vision || tool.id == .uwb { tool.stop() }
            if tool.id == .navigation { tool.stopCamera() }
            if tool.id != .trip && hub.islandTool != tool.id { tool.stop() }
        }
        .onChange(of:phase) { _,new in
            if new == .background {
                if tool.id == .vision || tool.id == .uwb { tool.stop() }
                if tool.id == .navigation { tool.stopCamera() }
            }
        }
    }

    private var navigationControls: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("وجهة المشي").font(.headline)
            TextField("مدينة أو عنوان",text:$destinationQuery)
                .textFieldStyle(.roundedBorder)
            Button { tool.findRoute(destinationQuery) } label: {
                Label("البحث عن مسار",systemImage:"map").frame(maxWidth:.infinity)
            }.buttonStyle(.borderedProminent).tint(.blue)
                .disabled(!tool.running || destinationQuery.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            if let route = tool.route {
                Map {
                    UserAnnotation()
                    MapPolyline(route.polyline).stroke(.blue,lineWidth:5)
                    if let dest = tool.destination {
                        Marker(dest.name ?? "الوجهة",coordinate:dest.placemark.coordinate)
                    }
                }.frame(height:240).clipShape(RoundedRectangle(cornerRadius:16))
                Text(String(format:"مسار %.1f كم · نحو %.0f دقيقة",route.distance/1000,route.expectedTravelTime/60))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Button { tool.openAppleMaps() } label: { Label("افتح الملاحة في خرائط Apple",systemImage:"arrow.up.right") }
                Button {
                    if tool.cameraOn { tool.stopCamera() } else { hub.lidar.stop(); hub.vision.stop(); tool.startCamera() }
                } label: { Label(tool.cameraOn ? "إغلاق الكاميرا" : "سهم الاتجاه بالكاميرا",systemImage:"camera.viewfinder") }
            }
        }.padding(16).alphaPanel(.blue)
    }

    private var peerControls: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("ربط جهاز متوافق").font(.headline)
            Text("شغّل الأداة على الجهازين، انسخ رمز كل جهاز وأرسله للآخر، ثم الصقه هنا.").font(.caption).foregroundStyle(.secondary)
            if !tool.tokenText.isEmpty {
                Button { showPeerKey=true } label: { Label("عرض رمز جهازي",systemImage:"key") }
                Button {
                    UIPasteboard.general.string = tool.tokenText
                    copied = true
                } label: { Label(copied ? "تم النسخ" : "نسخ رمز جهازي",systemImage:"doc.on.doc") }
                ShareLink(item:tool.tokenText) { Label("مشاركة رمز جهازي",systemImage:"square.and.arrow.up") }
            }
            TextField("رمز الجهاز الآخر",text:$peerToken,axis:.vertical)
                .lineLimit(2...4).textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button { tool.connectPeer(peerToken) } label: {
                Label("بدء قياس المسافة",systemImage:"scope").frame(maxWidth:.infinity)
            }.buttonStyle(.borderedProminent).tint(.green)
                .disabled(!tool.running || peerToken.isEmpty)
        }.padding(16).alphaPanel(.green)
    }

    private var tripControls: some View {
        VStack(alignment:.leading,spacing:12) {
            Text(tool.running ? "مسار الرحلة الحالية" : "آخر رحلة محفوظة").font(.headline)
            let points = tool.running ? tool.points : (tool.lastTrip?.points ?? [])
            if let first = points.first {
                Map {
                    if points.count>1 { MapPolyline(coordinates:points.map(\.coordinate)).stroke(.green,lineWidth:4) }
                    Marker("البداية",coordinate:first.coordinate)
                    if let last = points.last,points.count>1 { Marker("آخر نقطة",coordinate:last.coordinate) }
                }.frame(height:240).clipShape(RoundedRectangle(cornerRadius:16))
            } else {
                Label("لا يوجد مسار مسجل بعد",systemImage:"map").foregroundStyle(.secondary).font(.caption)
            }
            if !tool.running,let record = tool.lastTrip {
                Text(String(format:"%.2f كم · أعلى سرعة %.0f كم/س",record.meters/1000,record.topSpeed))
                    .font(.subheadline.monospacedDigit())
                Text(record.start,style:.date).font(.caption).foregroundStyle(.secondary)
                Button(role:.destructive) { tool.clearTrip() } label: { Label("حذف الرحلة المحفوظة",systemImage:"trash") }
            }
        }.padding(16).alphaPanel(.green)
    }
}
