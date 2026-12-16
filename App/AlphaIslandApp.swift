import ActivityKit
import SwiftUI

@main
struct AlphaIslandApp: App {
    @StateObject private var hub = Hub()
    @State private var showIntro = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some Scene {
        WindowGroup {
            ZStack {
                HomeView()
                if showIntro {
                    AlphaIntro()
                        .transition(.opacity)
                        .zIndex(2)
                }
            }
            .environmentObject(hub)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar"))
            .preferredColorScheme(.dark)
            .task {
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 500 : 1500))
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) { showIntro = false }
            }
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
    let drive = DriveTool()
    let force = SensorTool(id: .force)
    let thermal = SensorTool(id: .thermal)
    let bluetooth = SensorTool(id: .bluetooth)
    let barometer = SensorTool(id: .barometer)
    let magnetic = SensorTool(id: .magnetic)
    let lidar = SensorTool(id: .lidar)
    let steps = SensorTool(id: .steps)
    let vibration = SensorTool(id: .vibration)
    let soundAI = AdvancedTool(id: .soundAI)
    let navigation = AdvancedTool(id: .navigation)
    let vision = AdvancedTool(id: .vision)
    let uwb = AdvancedTool(id: .uwb)
    let systemMonitor = AdvancedTool(id: .systemMonitor)
    let horizon = AdvancedTool(id: .horizon)
    let internetPro = AdvancedTool(id: .internetPro)
    let spectrum = AdvancedTool(id: .spectrum)
    let trip = AdvancedTool(id: .trip)

    @Published var islandTool: ToolID? = ToolID(rawValue: UserDefaults.standard.string(forKey: "island.tool") ?? "") {
        didSet {
            UserDefaults.standard.set(islandTool?.rawValue, forKey: "island.tool")
            // A tool shown in the island should be live, not "stopped".
            if islandTool == .compass, !compass.running { compass.start() }
            if islandTool == .noise, !noise.running { noise.start() }
            if islandTool == .drive, !drive.running { drive.start() }
            if oldValue == .drive, islandTool != .drive { drive.stop() }
            if let old = oldValue, old != islandTool, let sensor = sensor(old) { sensor.stop() }
            if let id = islandTool, let sensor = sensor(id), id != .lidar { sensor.start() }
            if let old = oldValue, old != islandTool, old != .trip { advanced(old)?.stop() }
            if let id = islandTool, let tool = advanced(id), tool.canAutoStart { tool.start() }
            restartActivity()
        }
    }
    @Published private(set) var islandMessage = ""
    let focus = AlphaFocusModel()

    private var activity: Activity<AlphaAttributes>?
    private var lastPushed: AlphaAttributes.ContentState?
    private var ticker: Task<Void, Never>?

    init() {
        if islandTool == .drive { drive.start() }
        if let id = islandTool, id != .lidar { sensor(id)?.start() }
        if let id = islandTool, let tool = advanced(id), tool.canAutoStart { tool.start() }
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
        case .drive: return drive
        case .force: return force
        case .thermal: return thermal
        case .bluetooth: return bluetooth
        case .barometer: return barometer
        case .magnetic: return magnetic
        case .lidar: return lidar
        case .steps: return steps
        case .vibration: return vibration
        case .soundAI: return soundAI
        case .navigation: return navigation
        case .vision: return vision
        case .uwb: return uwb
        case .systemMonitor: return systemMonitor
        case .horizon: return horizon
        case .internetPro: return internetPro
        case .spectrum: return spectrum
        case .trip: return trip
        }
    }

    func sensor(_ id: ToolID) -> SensorTool? {
        switch id {
        case .force: return force
        case .thermal: return thermal
        case .bluetooth: return bluetooth
        case .barometer: return barometer
        case .magnetic: return magnetic
        case .lidar: return lidar
        case .steps: return steps
        case .vibration: return vibration
        default: return nil
        }
    }

    func advanced(_ id: ToolID) -> AdvancedTool? {
        switch id {
        case .soundAI: return soundAI
        case .navigation: return navigation
        case .vision: return vision
        case .uwb: return uwb
        case .systemMonitor: return systemMonitor
        case .horizon: return horizon
        case .internetPro: return internetPro
        case .spectrum: return spectrum
        case .trip: return trip
        default: return nil
        }
    }

    private func tick() {
        charge.tick()
        guardian.tick()
        network.tick()
        noise.tick()
        drive.tick()
        force.tick()
        thermal.tick()
        bluetooth.tick()
        barometer.tick()
        magnetic.tick()
        lidar.tick()
        steps.tick()
        vibration.tick()
        soundAI.tick()
        navigation.tick()
        vision.tick()
        uwb.tick()
        systemMonitor.tick()
        horizon.tick()
        internetPro.tick()
        spectrum.tick()
        trip.tick()
        pushIsland()
    }

    private func restartActivity() {
        let old = Activity<AlphaAttributes>.activities
        activity = nil
        lastPushed = nil
        focus.state = nil
        Task {
            for item in old { await item.end(nil, dismissalPolicy: .immediate) }
        }
        guard let id = islandTool else {
            AudioHub.shared.release("island")
            islandMessage = ""
            return
        }
        focus.state = tool(id).island
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            islandMessage = "الأنشطة المباشرة مقفلة: الإعدادات ← ألفا ← الأنشطة المباشرة"
            return
        }
        // Keeps the app running in the background so the island stays live.
        AudioHub.shared.acquire("island")
        let state = tool(id).island
        focus.state = state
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
        guard let id = islandTool else { return }
        let state = tool(id).island
        if focus.state != state { focus.state = state }
        guard let activity, state != lastPushed else { return }
        lastPushed = state
        Task { await activity.update(.init(state: state, staleDate: nil)) }
    }
}

// MARK: - Screens

struct HomeView: View {
    @EnvironmentObject private var hub: Hub
    @Environment(\.scenePhase) private var scenePhase
    @State private var route: [String] = []
    @State private var category: AlphaCategory = .all
    @State private var query = ""
    @AppStorage("alpha.favoriteTools") private var favoriteTools = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        NavigationStack(path: $route) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HoldingsHeader()
                    AlphaFocusCard(model:hub.focus,selected:hub.islandTool,onOpen:{ id in route.append(id) }) {
                        Picker("الأداة المختارة",selection:$hub.islandTool) {
                            Text("لا شيء").tag(ToolID?.none)
                            ForEach(ToolID.allCases) { id in
                                Label(id.title,systemImage:id.symbol).tag(ToolID?.some(id))
                            }
                        }.pickerStyle(.menu).tint(holdingsGold)
                    }
                    if !hub.islandMessage.isEmpty {
                        Text(hub.islandMessage).font(.caption).foregroundStyle(.orange)
                    }
                    AlphaSearchBar(query:$query)
                    AlphaCategoryRail(selection:$category)
                        .sensoryFeedback(.selection,trigger:category)
                    if visibleCount == 0 {
                        ContentUnavailableView("لا توجد أدوات",systemImage:category == .favorites ? "star" : "magnifyingglass",description:Text(category == .favorites ? "اضغط مطولًا على أي بطاقة لإضافتها للمفضلة." : "جرّب البحث باسم أداة أخرى."))
                            .padding(.vertical,20)
                    }
                    if [ToolID.charge, ToolID.drive, ToolID.network, ToolID.guardian, ToolID.noise, ToolID.compass, ToolID.nfc, ToolID.zapier].contains(where: { visible($0,group:.control) }) {
                        AlphaSectionHeading(title:"التحكم",count:[ToolID.charge, ToolID.drive, ToolID.network, ToolID.guardian, ToolID.noise, ToolID.compass, ToolID.nfc, ToolID.zapier].filter { visible($0,group:.control) }.count)
                        LazyVGrid(columns:columns,spacing:10) {
                            if visible(.charge,group:.control) { tile(.charge,hub.charge) }
                            if visible(.drive,group:.control) { tile(.drive,hub.drive) }
                            if visible(.network,group:.control) { tile(.network,hub.network) }
                            if visible(.guardian,group:.control) { tile(.guardian,hub.guardian) }
                            if visible(.noise,group:.control) { tile(.noise,hub.noise) }
                            if visible(.compass,group:.control) { tile(.compass,hub.compass) }
                            if visible(.nfc,group:.control) { tile(.nfc,hub.nfc) }
                            if visible(.zapier,group:.control) { tile(.zapier,hub.zapier) }
                        }
                    }
                    if [ToolID.force, ToolID.thermal, ToolID.bluetooth, ToolID.barometer, ToolID.magnetic, ToolID.lidar, ToolID.steps, ToolID.vibration].contains(where: { visible($0,group:.sensors) }) {
                        AlphaSectionHeading(title:"الحساسات",count:[ToolID.force, ToolID.thermal, ToolID.bluetooth, ToolID.barometer, ToolID.magnetic, ToolID.lidar, ToolID.steps, ToolID.vibration].filter { visible($0,group:.sensors) }.count)
                        LazyVGrid(columns:columns,spacing:10) {
                            if visible(.force,group:.sensors) { tile(.force,hub.force) }
                            if visible(.thermal,group:.sensors) { tile(.thermal,hub.thermal) }
                            if visible(.bluetooth,group:.sensors) { tile(.bluetooth,hub.bluetooth) }
                            if visible(.barometer,group:.sensors) { tile(.barometer,hub.barometer) }
                            if visible(.magnetic,group:.sensors) { tile(.magnetic,hub.magnetic) }
                            if visible(.lidar,group:.sensors) { tile(.lidar,hub.lidar) }
                            if visible(.steps,group:.sensors) { tile(.steps,hub.steps) }
                            if visible(.vibration,group:.sensors) { tile(.vibration,hub.vibration) }
                        }
                    }
                    if [ToolID.soundAI, ToolID.navigation, ToolID.vision, ToolID.uwb, ToolID.systemMonitor, ToolID.horizon, ToolID.internetPro, ToolID.spectrum, ToolID.trip].contains(where: { visible($0,group:.pro) }) {
                        AlphaSectionHeading(title:"ألفا برو",count:[ToolID.soundAI, ToolID.navigation, ToolID.vision, ToolID.uwb, ToolID.systemMonitor, ToolID.horizon, ToolID.internetPro, ToolID.spectrum, ToolID.trip].filter { visible($0,group:.pro) }.count)
                        LazyVGrid(columns:columns,spacing:10) {
                            if visible(.soundAI,group:.pro) { tile(.soundAI,hub.soundAI) }
                            if visible(.navigation,group:.pro) { tile(.navigation,hub.navigation) }
                            if visible(.vision,group:.pro) { tile(.vision,hub.vision) }
                            if visible(.uwb,group:.pro) { tile(.uwb,hub.uwb) }
                            if visible(.systemMonitor,group:.pro) { tile(.systemMonitor,hub.systemMonitor) }
                            if visible(.horizon,group:.pro) { tile(.horizon,hub.horizon) }
                            if visible(.internetPro,group:.pro) { tile(.internetPro,hub.internetPro) }
                            if visible(.spectrum,group:.pro) { tile(.spectrum,hub.spectrum) }
                            if visible(.trip,group:.pro) { tile(.trip,hub.trip) }
                        }
                    }
                    Text("القياسات تُحدَّث من الهاتف. قد تظهر نقطة الميكروفون عند تشغيل الجزيرة.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 8)
                }
                .padding(16)
            }
             .background(AlphaBackdrop(accent: holdingsGold))
            .navigationTitle("الجزيرة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.topBarTrailing) { Text("ALPHA").font(.system(size:11,weight:.semibold,design:.monospaced)).tracking(2).foregroundStyle(holdingsGold) } }
            .navigationDestination(for: String.self) { raw in
                if let id = ToolID(rawValue: raw) { destination(id).alphaReveal() }
            }
        }
        .onOpenURL { url in
            guard url.scheme == "alphaisland", url.host == "tool",
                  let raw = url.pathComponents.last, ToolID(rawValue: raw) != nil else { return }
            route = [raw]
        }
        .preferredColorScheme(.dark)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                hub.lidar.stop(); hub.bluetooth.stop()
                hub.vision.stop(); hub.navigation.stopCamera(); hub.uwb.stop()
            }
            if phase == .active, hub.islandTool == .bluetooth { hub.bluetooth.start() }
        }
    }

    private var favorites:Set<String> { Set(favoriteTools.split(separator:",").map(String.init)) }
    private func visible(_ id:ToolID,group:AlphaCategory)->Bool {
        let matches = query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || id.title.localizedCaseInsensitiveContains(query) || id.rawValue.localizedCaseInsensitiveContains(query)
        return matches && (category == .all || category == group || (category == .favorites && favorites.contains(id.rawValue)))
    }
    private var visibleCount:Int {
        ToolID.allCases.filter { id in
            let group:AlphaCategory
            switch id {
            case .charge,.drive,.network,.guardian,.noise,.compass,.nfc,.zapier: group = .control
            case .force,.thermal,.bluetooth,.barometer,.magnetic,.lidar,.steps,.vibration: group = .sensors
            default: group = .pro
            }
            return visible(id,group:group)
        }.count
    }
    private func toggleFavorite(_ id:ToolID) {
        var next=favorites
        if next.contains(id.rawValue) { next.remove(id.rawValue) } else { next.insert(id.rawValue) }
        withAnimation(reduceMotion ? nil : .spring(response:0.32,dampingFraction:0.8)) { favoriteTools=next.sorted().joined(separator:",") }
    }

    private func tile<T: ObservableObject & IslandTool>(_ id: ToolID, _ tool: T) -> some View {
        NavigationLink(value: id.rawValue) {
            DashboardTile(id:id,tool:tool,selected:hub.islandTool == id,favorite:favorites.contains(id.rawValue))
        }
        .buttonStyle(AlphaPressStyle())
        .contextMenu {
            Button { toggleFavorite(id) } label: { Label(favorites.contains(id.rawValue) ? "إزالة من المفضلة" : "إضافة للمفضلة",systemImage:favorites.contains(id.rawValue) ? "star.slash" : "star") }
            Button { hub.islandTool = hub.islandTool == id ? nil : id } label: { Label(hub.islandTool == id ? "إخفاء من الجزيرة" : "إظهار في الجزيرة",systemImage:"capsule") }
        }
    }

    @ViewBuilder private func destination(_ id: ToolID) -> some View {
        switch id {
        case .charge: ChargeScreen(tool: hub.charge)
        case .drive: DriveScreen(tool: hub.drive)
        case .network: NetworkScreen(tool: hub.network)
        case .guardian: GuardScreen(tool: hub.guardian)
        case .noise: NoiseScreen(tool: hub.noise)
        case .compass: CompassScreen(tool: hub.compass)
        case .nfc: NFCScreen(tool: hub.nfc)
        case .zapier: ZapierScreen(tool: hub.zapier)
        case .force, .thermal, .bluetooth, .barometer, .magnetic, .lidar, .steps, .vibration:
            if let sensor = hub.sensor(id) { SensorScreen(tool: sensor) }
        case .soundAI, .navigation, .vision, .uwb, .systemMonitor, .horizon, .internetPro, .spectrum, .trip:
            if let tool = hub.advanced(id) { AdvancedScreen(tool: tool) }
        }
    }
}

private struct DashboardTile<T: ObservableObject & IslandTool>: View {
    let id: ToolID
    @ObservedObject var tool:T
    let selected:Bool
    let favorite:Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body:some View {
        let state=tool.island
        let tint=Tint.color(state.tint)
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:5) {
                Image(systemName:state.symbol)
                    .font(.system(size:13,weight:.semibold))
                    .foregroundStyle(tint)
                Text(id.title).font(.system(size:12,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength:0)
                if favorite { Image(systemName:"star.fill").font(.system(size:9)).foregroundStyle(holdingsGold) }
                if selected { Circle().fill(tint).frame(width:6,height:6).shadow(color:tint.opacity(0.7),radius:4) }
            }
            AlphaSceneArtwork(kind:state.kind,tint:tint,valueAvailable:state.value != "—",samples:state.series)
                .frame(height:83)
            HStack(alignment:.firstTextBaseline,spacing:4) {
                Text(state.value)
                    .font(.system(size:22,weight:.semibold,design:.rounded).monospacedDigit())
                    .lineLimit(1).minimumScaleFactor(0.43)
                    .contentTransition(.numericText())
                    .animation(reduceMotion || !selected ? nil : .easeOut(duration:0.3),value:state.value)
                Spacer(minLength:0)
                Image(systemName:"arrow.up.left").font(.system(size:10,weight:.semibold)).foregroundStyle(.white.opacity(0.35))
            }
            Text(state.value == "—" ? "بانتظار القياس" : (SensorGuide.supports(id.rawValue) ? SensorGuide.read(state).title : state.detail))
                .font(.system(size:10,weight:.medium))
                .foregroundStyle(.white.opacity(0.52))
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(11)
        .frame(maxWidth:.infinity,minHeight:169,alignment:.leading)
        .background {
            RoundedRectangle(cornerRadius:20)
                .fill(LinearGradient(colors:[Color(red:0.08,green:0.085,blue:0.10),Color(red:0.026,green:0.029,blue:0.036)],startPoint:.topTrailing,endPoint:.bottomLeading))
        }
        .overlay {
            RoundedRectangle(cornerRadius:20).strokeBorder(LinearGradient(colors:[selected ? tint.opacity(0.75) : holdingsGold.opacity(0.17),.white.opacity(0.055)],startPoint:.topTrailing,endPoint:.bottomLeading),lineWidth:1)
        }
        .accessibilityElement(children:.combine)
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
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 34, height: 34)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label(tool.isCharging ? "يشحن" : "البطارية", systemImage: tool.isCharging ? "bolt.fill" : "battery.75percent")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(tool.level <= 20 ? .red : .green)
                        Spacer()
                        Text("\(tool.level)%")
                            .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                            .contentTransition(.numericText())
                    }
                    ChargeRail(level: Double(tool.level), charging: tool.isCharging)
                    HStack {
                        Text(tool.island.label1)
                        Spacer()
                        Text(tool.isCharging ? "حتى الامتلاء: \(tool.island.label2)" : "غير موصول")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(14)
                .foregroundStyle(.white)
                .background(.black, in: RoundedRectangle(cornerRadius: 22))
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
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
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent: Tint.color(ToolID.charge.tint)))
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
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent: Tint.color(ToolID.guardian.tint)))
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
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent: Tint.color(ToolID.network.tint)))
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
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent: Tint.color(ToolID.noise.tint)))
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
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent: Tint.color(ToolID.nfc.tint)))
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
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent: Tint.color(ToolID.zapier.tint)))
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
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent: Tint.color(ToolID.compass.tint)))
        .navigationTitle(ToolID.compass.title)
    }
}


struct DriveScreen: View {
    @ObservedObject var tool: DriveTool
    @EnvironmentObject private var hub: Hub

    var body: some View {
        List {
            Section {
                DriveInstrument(state: tool.island)
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 23))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            Section {
                Button(tool.running ? "إيقاف القياس" : "بدء القياس") {
                    if tool.running {
                        if hub.islandTool == .drive { hub.islandTool = nil }
                        tool.stop()
                    } else { tool.start() }
                }
                .foregroundStyle(tool.running ? .red : .orange)
                Button {
                    tool.calibrate()
                } label: {
                    Label("معايرة الميل إلى الصفر", systemImage: "scope")
                }
                .disabled(!tool.running || !tool.canCalibrate)
                ValueRow(title: "المعايرة", value: tool.calibrated ? "تمت" : "ثبّت الهاتف وعايره")
                ValueRow(title: "السرعة من الموقع", value: tool.speed.map { "\(Int($0.rounded())) كم/س" } ?? "—")
                ValueRow(title: "الارتفاع", value: tool.island.label1)
                ValueRow(title: "الميل الجانبي", value: tool.roll.map { "\(Int($0.rounded()))°" } ?? "—")
                ValueRow(title: "الميل الطولي", value: tool.island.label2)
            } footer: {
                Text("ثبّت الهاتف عموديًا في حامل ثابت وعايره والسيارة متوقفة على سطح مستوٍ. الميل تقريبي من حساسات الهاتف وليس من نظام السيارة. استخدمه دون لمس الهاتف أثناء القيادة.")
            }
            Section { IslandToggle(id: .drive) }
        }
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent: .orange))
        .navigationTitle("القيادة")
    }
}
