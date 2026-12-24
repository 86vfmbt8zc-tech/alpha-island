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
                        LabeledContent("المفتاح") { Label("محفوظ", systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
                        Button("تغيير المفتاح") { changing = true }
                    } else {
                        KeyCard { has = true; changing = false }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    }
                } header: { Text("الذكاء الاصطناعي") }

                Section {
                    Button("اجعله التطبيق الأساسي للترجمة") { UIApplication.shared.open(URL(string: UIApplication.openDefaultApplicationsSettingsURLString)!) }
                } footer: {
                    Text("اختر «ترجمة» ثم «ترجمان». بعدها حدّد أي نص في أي تطبيق واضغط «ترجمة». إن لم يظهر ترجمان في القائمة، فشهادة التوقيع لا تسمح بذلك، واستعمل زر «مشاركة» بدلًا منه.")
                }

                Section("من أي تطبيق") {
                    Label("اضغط «مشاركة» على صورة أو نص أو ملف، ثم اختر «ترجمان».", systemImage: "square.and.arrow.up")
                    Label("لشرح ما على الشاشة بنقرتين على ظهر الهاتف: أنشئ في تطبيق «الاختصارات» اختصارًا من «أخذ لقطة شاشة» ثم «اشرح صورة»، واختره في الإعدادات، تسهيلات الاستخدام، اللمس، النقر على ظهر الجهاز.", systemImage: "hand.tap")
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
