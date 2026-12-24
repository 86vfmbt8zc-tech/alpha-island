import SwiftUI
import AVFoundation
import Speech
import UIKit

/// التطبيق الحاضن: يأخذ المفتاح، يطلب أذونات المايك، ويعلّم اللوحة بالكلمات الخاصة.
struct Home: View {
    @AppStorage("lawha.key") private var key = ""
    @AppStorage("lawha.name") private var name = ""
    @AppStorage("lawha.words") private var wordsBlob = ""
    @State private var micOK = false
    @State private var copied = false
    @FocusState private var editing: Bool

    private var teaching: Teaching {
        Teaching(key: key.trimmingCharacters(in: .whitespaces),
                 name: name.trimmingCharacters(in: .whitespaces),
                 words: wordsBlob.split(whereSeparator: { "،,\n".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("مفتاح الذكاء") {
                    SecureField("AIza…", text: $key).textInputAutocapitalization(.never).autocorrectionDisabled().environment(\.layoutDirection, .leftToRight)
                    Link("اجلب مفتاح Gemini مجانًا", destination: URL(string: "https://aistudio.google.com/apikey")!)
                        .font(.footnote)
                }
                Section("تعرفك اللوحة") {
                    TextField("اسمك", text: $name)
                    TextField("كلماتك الخاصة، تفصل بفاصلة", text: $wordsBlob, axis: .vertical).lineLimit(2...5)
                }
                Section("ركّب المفتاح في اللوحة") {
                    Text("انسخ السطر، الصقه في أي خانة كتابة، بدّل للوحة ألفا، وهي تبلعه وتحفظ المفتاح.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button {
                        UIPasteboard.general.string = Handshake.line(teaching)
                        copied = true
                    } label: {
                        Label(copied ? "انسخ مرة أخرى ✓" : "انسخ سطر التركيب", systemImage: "doc.on.doc")
                    }.disabled(key.isEmpty)
                    TextField("جرّب هنا: الصق ثم بدّل اللوحة", text: .constant("")).focused($editing)
                }
                Section { NavigationLink("معاينة اللوحة") { PreviewScreen() } }
                Section("الأذونات") {
                    Label(micOK ? "المايك مسموح ✓" : "المايك غير مسموح", systemImage: micOK ? "checkmark.circle.fill" : "mic.slash")
                        .foregroundStyle(micOK ? .green : .secondary)
                    Button("اسمح بالمايك") { askMic() }
                    Text("ثم: الإعدادات ← عام ← لوحة المفاتيح ← لوحات ← أضف «لوحة ألفا» ← فعّل «السماح بالوصول الكامل».")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("لوحة ألفا")
            .environment(\.layoutDirection, .rightToLeft)
            .onAppear { micOK = AVAudioApplication.shared.recordPermission == .granted }
        }
    }

    private func askMic() {
        AVAudioApplication.requestRecordPermission { ok in
            SFSpeechRecognizer.requestAuthorization { _ in }
            DispatchQueue.main.async { micOK = ok }
        }
    }
}
