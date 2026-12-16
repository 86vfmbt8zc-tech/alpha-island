import ActivityKit
import SwiftUI

@main
struct AlphaIslandApp: App {
    @StateObject private var hub = Hub()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(hub)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
        }
    }
}

/// Holds every tool, ticks them once a second, and mirrors the chosen one into the Dynamic Island.
@MainActor
final class Hub: ObservableObject {
    let charge = ChargeTool()
    let guardian = GuardTool()
    let network = NetworkTool()
    let noise = NoiseTool()
    let compass = CompassTool()
    let nfc = NFCTool()
    let zapier = ZapierTool()

    @Published var islandTool: ToolID? = ToolID(rawValue: UserDefaults.standard.string(forKey: "island.tool") ?? "") {
        didSet {
            UserDefaults.standard.set(islandTool?.rawValue, forKey: "island.tool")
            // A tool shown in the island should be live, not "stopped".
            if islandTool == .compass, !compass.running { compass.start() }
            if islandTool == .noise, !noise.running { noise.start() }
            restartActivity()
        }
    }
    @Published private(set) var islandMessage = ""

    private var activity: Activity<AlphaAttributes>?
    private var lastPushed: AlphaAttributes.ContentState?
    private var ticker: Task<Void, Never>?

    init() {
        restartActivity()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                self?.tick()
            }
        }
    }

    func tool(_ id: ToolID) -> IslandTool {
        switch id {
        case .charge: return charge
        case .guardian: return guardian
        case .network: return network
        case .noise: return noise
        case .compass: return compass
        case .nfc: return nfc
        case .zapier: return zapier
        }
    }

    private func tick() {
        charge.tick()
        guardian.tick()
        network.tick()
        noise.tick()
        pushIsland()
    }

    private func restartActivity() {
        let old = Activity<AlphaAttributes>.activities
        activity = nil
        lastPushed = nil
        Task {
            for item in old { await item.end(nil, dismissalPolicy: .immediate) }
        }
        guard let id = islandTool else {
            AudioHub.shared.release("island")
            islandMessage = ""
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            islandMessage = "الأنشطة المباشرة مقفلة: الإعدادات ← ألفا ← الأنشطة المباشرة"
            return
        }
        // Keeps the app running in the background so the island stays live.
        AudioHub.shared.acquire("island")
        let state = tool(id).island
        do {
            activity = try Activity.request(attributes: AlphaAttributes(name: "ألفا"),
                                            content: .init(state: state, staleDate: nil))
            lastPushed = state
            islandMessage = ""
        } catch {
            islandMessage = "تعذّر تشغيل الجزيرة: \(error.localizedDescription)"
        }
    }

    private func pushIsland() {
        guard let id = islandTool, let activity else { return }
        let state = tool(id).island
        guard state != lastPushed else { return }
        lastPushed = state
        Task { await activity.update(.init(state: state, staleDate: nil)) }
    }
}

// MARK: - Screens

struct HomeView: View {
    @EnvironmentObject private var hub: Hub

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker(selection: $hub.islandTool) {
                        Text("لا شيء").tag(ToolID?.none)
                        ForEach(ToolID.allCases) { id in
                            Label(id.title, systemImage: id.symbol).tag(ToolID?.some(id))
                        }
                    } label: {
                        SettingsRow(symbol: "capsule.fill", color: .black, title: "في الجزيرة")
                    }
                } footer: {
                    Text(hub.islandMessage.isEmpty
                         ? "الأداة المختارة تظهر في Dynamic Island وتبقى تعمل في الخلفية (تظهر نقطة الميكروفون البرتقالية)."
                         : hub.islandMessage)
                }

                Section("الأدوات") {
                    NavigationLink { ChargeScreen(tool: hub.charge) } label: { ToolRow(id: .charge, value: LiveValue(tool: hub.charge)) }
                    NavigationLink { GuardScreen(tool: hub.guardian) } label: { ToolRow(id: .guardian, value: LiveValue(tool: hub.guardian)) }
                    NavigationLink { NetworkScreen(tool: hub.network) } label: { ToolRow(id: .network, value: LiveValue(tool: hub.network)) }
                    NavigationLink { NoiseScreen(tool: hub.noise) } label: { ToolRow(id: .noise, value: LiveValue(tool: hub.noise)) }
                    NavigationLink { CompassScreen(tool: hub.compass) } label: { ToolRow(id: .compass, value: LiveValue(tool: hub.compass)) }
                    NavigationLink { NFCScreen(tool: hub.nfc) } label: { ToolRow(id: .nfc, value: LiveValue(tool: hub.nfc)) }
                    NavigationLink { ZapierScreen(tool: hub.zapier) } label: { ToolRow(id: .zapier, value: LiveValue(tool: hub.zapier)) }
                }
            }
            .navigationTitle("الجزيرة")
        }
    }
}

struct LiveValue<T: ObservableObject & IslandTool>: View {
    @ObservedObject var tool: T
    var body: some View { Text(tool.island.value).monospacedDigit() }
}

struct ToolRow<V: View>: View {
    var id: ToolID
    var value: V
    var body: some View {
        HStack {
            SettingsRow(symbol: id.symbol, color: Tint.color(id.tint), title: id.title)
            Spacer()
            value.foregroundStyle(.secondary)
        }
    }
}

/// The coloured rounded-square icon + title used across iOS Settings.
struct SettingsRow: View {
    var symbol: String
    var color: Color
    var title: String
    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 29, height: 29)
                .background(color, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
    }
}

struct IslandToggle: View {
    @EnvironmentObject private var hub: Hub
    var id: ToolID
    var body: some View {
        Toggle(isOn: Binding(get: { hub.islandTool == id }, set: { hub.islandTool = $0 ? id : nil })) {
            SettingsRow(symbol: "capsule.fill", color: .black, title: "اعرضها في الجزيرة")
        }
    }
}

struct ValueRow: View {
    var title: String
    var value: String
    var body: some View {
        LabeledContent(title) { Text(value).monospacedDigit() }
    }
}

struct ChargeScreen: View {
    @ObservedObject var tool: ChargeTool
    var body: some View {
        List {
            Section {
                Gauge(value: Double(tool.level), in: 0...100) {
                    Image(systemName: "bolt.fill")
                } currentValueLabel: {
                    Text("\(tool.level)%").monospacedDigit()
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .tint(.green)
                .scaleEffect(2)
                .frame(maxWidth: .infinity, minHeight: 130)
            }
            Section {
                ValueRow(title: "الحالة", value: tool.isCharging ? "يشحن" : "غير موصول")
                ValueRow(title: "قدرة الشاحن", value: tool.adapterWatts.map { "\($0) واط" } ?? "—")
                ValueRow(title: "القدرة المقدّرة", value: tool.estimatedWatts.map { "≈ \($0) واط" } ?? "—")
                ValueRow(title: "سرعة الشحن", value: tool.secondsPerPercent.map { "1% كل \($0) ث" } ?? "—")
                ValueRow(title: "حتى الامتلاء", value: tool.minutesToFull.map { "\($0) دقيقة" } ?? "—")
                LabeledContent("منذ آخر تغيّر") { Text(tool.lastChange, style: .timer).monospacedDigit() }
            } footer: {
                Text(tool.precise ? "القراءة من نظام iOS بدقة 1%." : "النظام لم يسمح بالقراءة الدقيقة، النسبة بخطوات 5%.")
            }
            Section { IslandToggle(id: .charge) }
        }
        .navigationTitle(ToolID.charge.title)
    }
}

struct GuardScreen: View {
    @ObservedObject var tool: GuardTool
    var body: some View {
        List {
            Section {
                VStack(spacing: 12) {
                    Image(systemName: tool.mode == .triggered ? "exclamationmark.shield.fill" : "lock.shield.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(tool.mode == .triggered ? .red : (tool.isOn ? .indigo : .secondary))
                        .symbolEffect(.pulse, isActive: tool.mode == .armed || tool.mode == .triggered)
                    Text(tool.island.value).font(.title2.weight(.semibold))
                    Text(tool.island.detail).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            Section {
                Button(tool.isOn ? "إيقاف الحارس" : "تفعيل الحارس") {
                    tool.isOn ? tool.disarm() : tool.arm()
                }
                .foregroundStyle(tool.isOn ? .red : .accentColor)
                VStack(alignment: .leading) {
                    Text("الحساسية")
                    Slider(value: $tool.sensitivity, in: 0...1)
                }
            } footer: {
                Text("بعد التفعيل لديك 3 ثوانٍ لوضع الهاتف. أي حركة بعدها تشغّل صفارة عالية واهتزازًا حتى توقفه.")
            }
            Section { IslandToggle(id: .guardian) }
        }
        .navigationTitle(ToolID.guardian.title)
    }
}

struct NetworkScreen: View {
    @ObservedObject var tool: NetworkTool
    var body: some View {
        List {
            Section {
                ValueRow(title: "التنزيل", value: NetworkTool.format(tool.downBps))
                ValueRow(title: "الرفع", value: NetworkTool.format(tool.upBps))
                ValueRow(title: "نوع الاتصال", value: tool.kind)
                ValueRow(title: "VPN", value: tool.vpn ? "مفعّل" : "غير مفعّل")
                ValueRow(title: "الحالة", value: tool.online ? "متصل" : "غير متصل")
            } footer: {
                Text("السرعة الفعلية لكل ما يمر في الهاتف الآن، مقروءة من عدّادات واجهة الشبكة، دون استهلاك بيانات إضافية.")
            }
            Section { IslandToggle(id: .network) }
        }
        .navigationTitle(ToolID.network.title)
    }
}

struct NoiseScreen: View {
    @ObservedObject var tool: NoiseTool
    @ObservedObject private var audio = AudioHub.shared
    var body: some View {
        List {
            Section {
                Gauge(value: min(audio.decibels, 120), in: 0...120) {
                    Image(systemName: "ear.fill")
                } currentValueLabel: {
                    Text("\(Int(audio.decibels))").monospacedDigit()
                }
                .gaugeStyle(.accessoryCircular)
                .tint(Gradient(colors: [.green, .yellow, .red]))
                .scaleEffect(2)
                .frame(maxWidth: .infinity, minHeight: 130)
            }
            Section {
                Button(tool.running ? "إيقاف" : "ابدأ القياس") {
                    tool.running ? tool.stop() : tool.start()
                }
                ValueRow(title: "الأعلى", value: "\(Int(tool.peak)) ديسيبل")
            } footer: {
                Text(audio.micDenied
                     ? "اسمح بالميكروفون من الإعدادات ← ألفا."
                     : "قياس تقريبي من ميكروفون الهاتف. يهتز الهاتف فوق 85 dB، وهو الحد الذي يبدأ عنده ضرر السمع مع الوقت.")
            }
            Section { IslandToggle(id: .noise) }
        }
        .navigationTitle(ToolID.noise.title)
    }
}

struct NFCScreen: View {
    @ObservedObject var tool: NFCTool
    @State private var text = ""
    var body: some View {
        List {
            Section("آخر قراءة") {
                Text(tool.lastRead).textSelection(.enabled)
            }
            Section {
                Button("قراءة بطاقة") { tool.read() }
                TextField("نص أو رابط للكتابة", text: $text)
                Button("كتابة على بطاقة") { tool.write(text) }
            } footer: {
                Text(tool.status.isEmpty ? "يقرأ ويكتب بطاقات NDEF (ستيكرات NFC، بطاقات الفندق القابلة للكتابة)." : tool.status)
            }
            Section { IslandToggle(id: .nfc) }
        }
        .navigationTitle(ToolID.nfc.title)
    }
}

struct ZapierScreen: View {
    @ObservedObject var tool: ZapierTool
    @State private var label = ""
    @State private var url = ""
    var body: some View {
        List {
            Section {
                ForEach(tool.buttons) { button in
                    Button { tool.fire(button) } label: {
                        SettingsRow(symbol: "bolt.horizontal.fill", color: .orange, title: button.label)
                    }
                }
                .onDelete { tool.buttons.remove(atOffsets: $0) }
            } header: {
                Text("الأزرار")
            } footer: {
                Text(tool.lastResult.isEmpty ? "أول 3 أزرار تظهر في الجزيرة ويمكن الضغط عليها من هناك." : tool.lastResult)
            }
            Section {
                TextField("اسم الزر", text: $label)
                TextField("رابط Catch Hook من Zapier", text: $url)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("إضافة") {
                    tool.buttons.append(ZapButton(label: label, url: url))
                    label = ""; url = ""
                }
                .disabled(label.isEmpty || !url.hasPrefix("https://"))
            } header: {
                Text("زر جديد")
            }
            Section { IslandToggle(id: .zapier) }
        }
        .navigationTitle(ToolID.zapier.title)
    }
}

struct CompassScreen: View {
    @ObservedObject var tool: CompassTool
    var body: some View {
        List {
            Section {
                ZStack {
                    Circle().stroke(.quaternary, lineWidth: 2)
                    ForEach(0..<4) { i in
                        Text(["ش", "ق", "ج", "غ"][i])
                            .font(.headline)
                            .offset(y: -78)
                            .rotationEffect(.degrees(Double(i) * 90))
                    }
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.red)
                }
                .rotationEffect(.degrees(-tool.heading))
                .animation(.easeOut(duration: 0.2), value: tool.heading)
                .frame(width: 190, height: 190)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            Section {
                ValueRow(title: "الاتجاه", value: "\(Int(tool.heading))° \(CompassTool.direction(tool.heading))")
                ValueRow(title: "خط العرض", value: tool.coordinate.map { CompassTool.dms($0.latitude, pos: "ش", neg: "ج") } ?? "—")
                ValueRow(title: "خط الطول", value: tool.coordinate.map { CompassTool.dms($0.longitude, pos: "ق", neg: "غ") } ?? "—")
                ValueRow(title: "الارتفاع", value: tool.altitude.map { "\(Int($0)) م" } ?? "—")
                Button(tool.running ? "إيقاف" : "تشغيل") { tool.running ? tool.stop() : tool.start() }
            }
            Section { IslandToggle(id: .compass) }
        }
        .navigationTitle(ToolID.compass.title)
    }
}
