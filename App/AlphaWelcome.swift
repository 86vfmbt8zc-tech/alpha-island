import SwiftUI
import UIKit

struct AlphaWelcome: View {
    @EnvironmentObject private var hub: Hub
    var onContinue: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:24) {
                Image("AlphaArtworkMark")
                    .resizable().interpolation(.high).scaledToFit()
                    .frame(width:96,height:96)
                    .clipShape(RoundedRectangle(cornerRadius:25,style:.continuous))
                    .shadow(color:.blue.opacity(0.20),radius:24,y:8)
                    .frame(maxWidth:.infinity)
                    .padding(.top,22)
                    .accessibilityHidden(true)
                VStack(spacing:8) {
                    Text("مرحبًا بك في ألفا").font(.largeTitle.bold())
                    Text("قدرات هاتفك، في مكان واحد").font(.title3).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity)
                VStack(alignment:.leading,spacing:15) {
                    Text("الأذونات").font(.title2.weight(.semibold))
                    Text("يطلبها iOS عند استعمال الأداة.").font(.subheadline).foregroundStyle(.secondary)
                    item("location.fill",.blue,"الموقع","السرعة والارتفاع وتسجيل الرحلات.")
                    item("antenna.radiowaves.left.and.right",.cyan,"البلوتوث","قوة إشارات الأجهزة التي تبث بالقرب منك.")
                    item("figure.walk",.green,"الحركة","الخطوات والميل والحساسات.")
                    item("mic.fill",.orange,"الميكروفون","قياس الصوت عند تشغيل أداة صوتية فقط.")
                    item("camera.fill",.purple,"الكاميرا","الرؤية والعمق عند طلبك.")
                }.padding(18).alphaGlassPanel(.blue)
                VStack(alignment:.leading,spacing:14) {
                    Toggle("الجزيرة تلقائيًا",isOn:$hub.automaticIsland)
                    Toggle("السماح بالعمل في الخلفية",isOn:$hub.backgroundEnabled)
                    Text("يطلب iOS إذن كل حساس عند استخدامه لأول مرة. يمكنك الرفض أو تغيير الأذونات لاحقًا. لا تُسجّل الكاميرا أو الميكروفون عند الدخول.")
                        .font(.footnote).foregroundStyle(.secondary)
                }.padding(16).alphaGlassPanel(.indigo)
                AlphaAlienButton(action:onContinue)
            }.padding(24)
        }.background(AlphaStudioBackdrop())
    }
    private func item(_ symbol:String,_ color:Color,_ title:String,_ detail:String)->some View {
        HStack(spacing:16) {
            Image(systemName:symbol).font(.system(size:27,weight:.medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(color).frame(width:44,height:44)
                .background(color.opacity(0.13),in:RoundedRectangle(cornerRadius:13,style:.continuous))
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength:0)
        }
    }
}

struct AlphaPreferences: View {
    @EnvironmentObject private var hub: Hub
    @Environment(\.dismiss) private var dismiss
    @AppStorage("alpha.welcome.v21") private var welcomed=true
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("تشغيل تلقائي",isOn:$hub.automaticIsland)
                    Toggle("العمل في الخلفية",isOn:$hub.backgroundEnabled)
                } header: {
                    Text("الجزيرة")
                } footer: {
                    Text("تعمل الجزيرة تلقائيًا عند بدء القياس. الخلفية اختيارية: GPS والصوت حسب الجلسة، البلوتوث بحسب إصدار iOS والنشاط المباشر، والخطوات حسب النظام. الكاميرا وUWB تتوقفان عند الخروج. iOS قد يؤخر التحديث.")
                }
                Section("الواجهة") {
                    Button { welcomed=false;dismiss() } label: { Label("إعادة عرض شاشة الترحيب",systemImage:"sparkles") }
                }
                Section("الأذونات") {
                    Button { if let url=URL(string:UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } } label: {
                        Label("إعدادات iOS",systemImage:"gear")
                    }
                }
            }.navigationTitle("الإعدادات")
            .toolbar { ToolbarItem(placement:.confirmationAction) { Button("تم") { dismiss() } } }
        }
        .environment(\.layoutDirection,.rightToLeft)
        .preferredColorScheme(.dark)
    }
}
