import SwiftUI

struct SettingsView: View {
    let history: History
    @Environment(\.dismiss) private var dismiss
    @State private var has = !Key.read().isEmpty
    @State private var changing = false
    @State private var sure = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if has, !changing {
                        HStack(spacing: 6) {
                            Text("المفتاح")
                            Spacer()
                            Text("محفوظ").foregroundStyle(.secondary)
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        }
                        .accessibilityElement(children: .combine)
                        Button("تغيير المفتاح") { changing = true }
                    } else {
                        KeyCard { has = true; changing = false }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    }
                } header: { Text("الذكاء الاصطناعي") }

                Section {
                    if Permit.translator == .no {
                        Label("شهادة التوقيع لا تحمل إذن آبل", systemImage: "xmark.seal").foregroundStyle(.secondary)
                    } else {
                        Button("اجعله التطبيق الأساسي للترجمة") { UIApplication.shared.open(URL(string: UIApplication.openDefaultApplicationsSettingsURLString)!) }
                    }
                } header: { Text("التطبيق الأساسي للترجمة") } footer: {
                    switch Permit.translator {
                    case .no: Text("قرأت الشهادة التي وُقّع بها التطبيق: ليس فيها الإذن الذي تطلبه آبل، لذلك لا يظهر ترجمان في قائمة تطبيقات الترجمة. كل ما عدا ذلك يعمل.")
                    case .yes: Text("شهادتك تحمل إذن آبل. اختر «ترجمة» ثم «ترجمان». إن لم تجده هناك، فقد سقط الإذن أثناء التوقيع.")
                    case .unknown: Text("اختر «ترجمة» ثم «ترجمان». بعدها حدّد أي نص في أي تطبيق واضغط «ترجمة».")
                    }
                }

                Section("من أي تطبيق") {
                    Label("اضغط «مشاركة» على صورة أو نص أو ملف أو لقطة شاشة، ثم اختر «ترجمان».", systemImage: "square.and.arrow.up")
                    Label("لشرح ما على الشاشة بنقرتين على ظهر الهاتف: أنشئ في تطبيق «الاختصارات» اختصارًا من «أخذ لقطة شاشة» ثم «اشرح صورة»، واختره في الإعدادات، تسهيلات الاستخدام، اللمس، النقر على ظهر الجهاز، نقر مزدوج.", systemImage: "hand.tap")
                }

                Section {
                    Button("مسح السجل", role: .destructive) { sure = true }.disabled(history.all.isEmpty)
                        .confirmationDialog("تُمسح كل الترجمات المحفوظة في الهاتف.", isPresented: $sure, titleVisibility: .visible) {
                            Button("مسح السجل", role: .destructive) { history.clear() }
                        }
                } footer: {
                    Text("السجل محفوظ في هاتفك فقط. ما تطلب شرحه يُرسل إلى Google Gemini بمفتاحك.")
                }
            }
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("تم") { dismiss() } } }
        }
        .arabic()
    }
}
