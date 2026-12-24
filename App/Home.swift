import AVFoundation
import SwiftUI

/// The app around the keyboard: takes the key, asks for the microphone, and hands both over.
struct Home: View {
    @AppStorage("lawha.key") private var key = ""
    @AppStorage("lawha.name") private var name = ""
    @AppStorage("lawha.words") private var words = ""
    @State private var verdict: String?
    @State private var asking = false
    @State private var mic = AVAudioApplication.shared.recordPermission

    private var teaching: Teaching {
        Teaching(key: key.trimmingCharacters(in: .whitespacesAndNewlines),
                 name: name.trimmingCharacters(in: .whitespaces),
                 words: words.split(whereSeparator: { "،,\n".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
    }

    /// Leaves the settings where the keyboard looks for them each time it opens.
    private func handOver() {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["LAWHA_FORGET"] != nil { Vault.write(Teaching()); return }
        #endif
        if !teaching.key.isEmpty { Vault.write(teaching) }
    }

    private func tryKey() {
        asking = true
        let key = teaching.key
        Task {
            do {
                _ = try await Gemini(key: key).ask("Answer with one word.", text: "Hello")
                verdict = "المفتاح يعمل"
            } catch {
                verdict = (error as? AIError)?.arabic ?? "تعذّر الاتصال"
            }
            asking = false
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("الصق المفتاح هنا", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if teaching.key.isEmpty {
                        Link("احصل على مفتاح مجاني", destination: URL(string: "https://aistudio.google.com/apikey")!)
                    } else {
                        Button(asking ? "يجرّب المفتاح…" : verdict ?? "جرّب المفتاح") { tryKey() }.disabled(asking)
                    }
                } header: {
                    Text("مفتاح الذكاء الاصطناعي")
                } footer: {
                    Text("تستعمله اللوحة للتصحيح والترجمة وكتابة الكلام.")
                }

                Section {
                    TextField("اسمك", text: $name)
                    TextField("كلماتك الخاصة، بينها فاصلة", text: $words, axis: .vertical).lineLimit(2...5)
                } header: {
                    Text("ما تعرفه اللوحة عنك")
                } footer: {
                    Text("لا تصحّح اللوحة هذه الكلمات أبدًا.")
                }

                Section("الميكروفون") {
                    switch mic {
                    case .granted:
                        Label("مسموح", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .denied:
                        Button("مرفوض، افتح الإعدادات") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
                    default:
                        Button("السماح بالميكروفون") {
                            AVAudioApplication.requestRecordPermission { _ in
                                DispatchQueue.main.async { mic = AVAudioApplication.shared.recordPermission }
                            }
                        }
                    }
                }

                Section {
                    NavigationLink("تركيب المفتاح والتجربة") { TryScreen(line: Handshake.line(teaching)) }
                        .disabled(teaching.key.isEmpty)
                    NavigationLink("معاينة اللوحة") { PreviewScreen() }
                } header: {
                    Text("اللوحة")
                } footer: {
                    Text("أضف اللوحة أولًا: الإعدادات، عام، لوحة المفاتيح، لوحات المفاتيح، إضافة لوحة مفاتيح، «لوحة ألفا»، ثم فعّل «السماح بالوصول الكامل».")
                }

                Section {
                    Button("السماح باللصق دون سؤال") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
                } header: {
                    Text("المحفظة")
                } footer: {
                    Text("تحفظ اللوحة ما تنسخه من نصوص وصور في هاتفك فقط. لكي لا يسألك الهاتف كل مرة، ولكي تمتلئ المحفظة وحدها: اللصق من التطبيقات الأخرى، ثم السماح. يظهر هذا الخيار بعد أول لصق.")
                }
            }
            .navigationTitle("لوحة ألفا")
            .onAppear {
                if key.isEmpty, let t = Vault.read() {
                    key = t.key
                    if name.isEmpty { name = t.name }
                    if words.isEmpty { words = t.words.joined(separator: "، ") }
                }
                handOver()
                AppleFonts.fetch()          // so that they are on the phone when the keyboard asks
            }
            .onChange(of: teaching) { old, new in
                if old.key != new.key { verdict = nil }
                // A key taken out on purpose must not come back by itself.
                if new.key.isEmpty, !old.key.isEmpty { Vault.write(new) }
                handOver()
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
    }
}
