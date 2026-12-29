import AVFoundation
import SwiftUI

/// The app around the keyboard: takes the key, asks for the microphone, and hands both over.
struct Home: View {
    @AppStorage("lawha.key") private var key = ""
    @AppStorage("lawha.name") private var name = ""
    @AppStorage("lawha.words") private var words = ""
    @AppStorage("lawha.theme") private var theme = Theme.apple.id
    @AppStorage("lawha.shade") private var shade = 0
    @AppStorage("lawha.sound") private var sound = Click.apple.id
    @AppStorage("lawha.loud") private var loud = 1
    @AppStorage("lawha.motion") private var motion = Teaching.firstMove
    @AppStorage("lawha.touch") private var touch = Touch.own.id
    @AppStorage("lawha.force") private var force = 1
    @AppStorage("lawha.corrects") private var corrects = true
    @AppStorage("lawha.shortcuts") private var saved = Data()
    @AppStorage("lawha.mail") private var mail = ""
    @AppStorage("lawha.phone") private var phone = ""
    @AppStorage("lawha.address") private var address = ""
    @Environment(\.scenePhase) private var phase
    @State private var shortcuts: [Teaching.Shortcut] = []
    @State private var verdict: String?
    @State private var asking = false
    @State private var mic = AVAudioApplication.shared.recordPermission

    private var teaching: Teaching {
        Teaching(key: key.trimmingCharacters(in: .whitespacesAndNewlines),
                 name: name.trimmingCharacters(in: .whitespaces),
                 words: words.split(whereSeparator: { "،,\n".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty },
                 shortcuts: shortcuts.map { .init(id: $0.id, short: $0.short.trimmingCharacters(in: .whitespaces), long: $0.long.trimmingCharacters(in: .whitespacesAndNewlines)) }
                     .filter { !$0.short.isEmpty && !$0.long.isEmpty },
                 theme: theme, touch: touch, force: force, corrects: corrects,
                 mine: .init(mail: Self.trim(mail), phone: Self.trim(phone), address: Self.trim(address)), sound: sound, loud: loud, motion: motion, shade: shade)
    }
    private static func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Leaves the settings where the keyboard looks for them each time it opens.
    private func handOver() {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["LAWHA_FORGET"] != nil { Vault.write(Teaching()); return }
        #endif
        if !teaching.key.isEmpty { Vault.write(teaching) }
    }

    /// Looks and sounds can be chosen on the keyboard as well; the last choice counts, wherever it was made.
    private func catchUp() {
        #if targetEnvironment(simulator)
        if UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["lawha.theme"] != nil { return }
        #endif
        guard let t = Vault.read(), !t.key.isEmpty else { return }
        if t.theme != theme { theme = t.theme }
        if t.shade != shade { shade = t.shade }
        if t.sound != sound { sound = t.sound }
        if t.loud != loud { loud = t.loud }
        if t.motion != motion { motion = t.motion }
        if t.touch != touch { touch = t.touch }
        if t.force != force { force = t.force }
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
                    NavigationLink("تركيب المفتاح والتجربة") { TryScreen(line: Handshake.line(teaching)) }
                        .disabled(teaching.key.isEmpty)
                } header: {
                    Text("اللوحة")
                } footer: {
                    Text("أضف اللوحة أولًا: الإعدادات، عام، لوحة المفاتيح، لوحات المفاتيح، إضافة لوحة مفاتيح، «لوحة ألفا»، ثم فعّل «السماح بالوصول الكامل».")
                }

                Section {
                    TextField("اسمك", text: $name)
                    TextField("كلماتك الخاصة، بينها فاصلة", text: $words, axis: .vertical).lineLimit(2...5)
                } header: {
                    Text("ما تعرفه اللوحة عنك")
                } footer: {
                    Text("لا تصحّح اللوحة هذه الكلمات أبدًا.")
                }

                Section {
                    TextField("بريدك الإلكتروني", text: $mail).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("رقم هاتفك", text: $phone).keyboardType(.phonePad)
                    TextField("عنوانك", text: $address, axis: .vertical).lineLimit(1...3)
                } header: {
                    Text("بياناتك")
                } footer: {
                    Text("تظهر فوق الحروف في خانات الاسم والبريد والهاتف والعنوان، وتكتبها بلمسة. تبقى في هاتفك. لا تكتب هنا كلمة سر: كلمات السر يعبّئها الآيفون بنفسه.")
                }

                Section {
                    NavigationLink { PreviewScreen(theme: $theme, shade: $shade, sound: $sound, loud: $loud, motion: $motion, touch: $touch, force: $force) } label: { LabeledContent("الشكل والصوت والاهتزاز", value: theme == Theme.any ? "كل مرة شكل" : Theme.named(theme).name) }
                    Toggle("التصحيح التلقائي", isOn: $corrects)
                } header: {
                    Text("المظهر والكتابة")
                } footer: {
                    Text("تصلح اللوحة الكلمة الواضحة الخطأ عند ضغط المسافة. زر الرجوع فوق الحروف يعيد ما كتبته.")
                }

                Section {
                    ForEach($shortcuts) { $s in
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("الاختصار، مثل: عنواني", text: $s.short).font(.headline)
                            TextField("النص الكامل", text: $s.long, axis: .vertical).lineLimit(1...4)
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { shortcuts.remove(atOffsets: $0) }
                    Button("إضافة اختصار", systemImage: "plus") { shortcuts.append(.init()) }
                } header: {
                    Text("الاختصارات")
                } footer: {
                    Text("تكتب الاختصار ثم مسافة، فتكتب اللوحة النص كاملًا.")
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
                    Button("السماح باللصق دون سؤال") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
                } header: {
                    Text("المحفظة")
                } footer: {
                    Text("تحفظ اللوحة ما تنسخه من نصوص وصور في هاتفك فقط. لكي لا يسألك الهاتف كل مرة، ولكي تمتلئ المحفظة وحدها: اللصق من التطبيقات الأخرى، ثم السماح. يظهر هذا الخيار بعد أول لصق.")
                }

                Section {
                    NavigationLink("تقرير اللوحة") { Report() }
                    NavigationLink("مصادر الأصوات والخطوط") { Credits() }
                } footer: {
                    Text("أرقام عن عمل اللوحة في هاتفك، بلا شيء مما تكتبه. إذا تعطّلت، أرسل صورة لهذه الصفحة.")
                }
            }
            .navigationTitle("لوحة ألفا")
            .onAppear {
                if shortcuts.isEmpty { shortcuts = (try? JSONDecoder().decode([Teaching.Shortcut].self, from: saved)) ?? [] }
                if key.isEmpty, let t = Vault.read() {
                    key = t.key
                    if name.isEmpty { name = t.name }
                    if words.isEmpty { words = t.words.joined(separator: "، ") }
                    if shortcuts.isEmpty { shortcuts = t.shortcuts }
                    (theme, touch, force, corrects, sound, loud, motion, shade) = (t.theme, t.touch, t.force, t.corrects, t.sound, t.loud, t.motion, t.shade)
                    (mail, phone, address) = (t.mine.mail, t.mine.phone, t.mine.address)
                }
                catchUp()
                handOver()
                AppleFonts.fetch()          // so that they are on the phone when the keyboard asks
            }
            .onChange(of: phase) { _, new in if new == .active { catchUp() } }
            .onChange(of: shortcuts) { _, new in saved = (try? JSONEncoder().encode(new)) ?? Data() }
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

/// Whose work is in the app besides its own.
private struct Credits: View {
    var body: some View {
        Form {
            Section("الأصوات") {
                Text("أزرق، بنّي، أحمر، أسود، بلّوري، كريمي، مخملي: تسجيلات من مشروع Mechvibes، برخصة CC BY 4.0، قُصّت وعُدّل علوّها.")
                Link("موقع Mechvibes", destination: URL(string: "https://mechvibes.com")!)
                Link("نص الرخصة", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                Text("آلة كاتبة، مكتبي: تسجيلات من مشروع Tickeys، حقوقها لشركة YingDev سنة ٢٠١٥، برخصة MIT.")
            }
            Section("الخطوط") {
                Text("ريم كوفي، وآي بي إم بلكس سانس العربي، برخصة الخطوط المفتوحة.")
            }
        }
        .navigationTitle("المصادر")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// What the keyboard has noted about itself.
private struct Report: View {
    @State private var h: Health?

    private func number(_ n: Double, _ digits: Int = 0) -> String { n.formatted(.number.precision(.fractionLength(digits))) }

    var body: some View {
        Form {
            if let h {
                Section {
                    LabeledContent("الإصدار", value: h.version)
                    LabeledContent("أُغلقت وهي أمامك", value: h.closed == 0 ? "أبدًا" : number(Double(h.closed)))
                    if let d = h.lastClosed { LabeledContent("آخر مرة", value: d.formatted(date: .abbreviated, time: .shortened)) }
                    LabeledContent("أكثر ذاكرة استعملتها", value: number(h.most) + " م.ب")
                    LabeledContent("أقل ذاكرة بقيت لها", value: h.least.map { number($0) + " م.ب" } ?? "غير معروف")
                    LabeledContent("توقفت عن الرد", value: h.stalls == 0 ? "أبدًا" : number(Double(h.stalls)))
                    if let f = h.feel, !f.isEmpty { LabeledContent("الاهتزاز", value: f) }
                    if h.stalls > 0 { LabeledContent("أطول توقف", value: number(h.worst, 1) + " ثانية") }
                }
            } else {
                Text("لا توجد أرقام بعد. استعمل اللوحة قليلًا ثم ارجع إلى هنا.").foregroundStyle(.secondary)
            }
        }
        .navigationTitle("تقرير اللوحة")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { h = Vault.readHealth() }
    }
}
