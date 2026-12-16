import ActivityKit
import SwiftUI

@main
struct AlphaIslandApp: App {
    @StateObject private var hub = Hub()
    @State private var showIntro = true
    @AppStorage("alpha.welcome.v21") private var welcomed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some Scene {
        WindowGroup {
            ZStack {
                if welcomed {
                    HomeView()
                } else {
                    AlphaWelcome { welcomed = true }
                }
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

    @Published var islandTool: ToolID? = ToolID(rawValue: UserDefaults.standard.string(forKey:"island.tool") ?? "") {
        didSet {
            guard oldValue != islandTool else { return }
            UserDefaults.standard.set(islandTool?.rawValue,forKey:"island.tool")
            if let old=oldValue { stopSelected(old) }
            if foreground { reconcileActivity(allowCreate:true) }
            else if islandTool == nil { endActivity() }
        }
    }
    @Published var automaticIsland = UserDefaults.standard.object(forKey:"alpha.autoIsland") as? Bool ?? true {
        didSet { UserDefaults.standard.set(automaticIsland,forKey:"alpha.autoIsland") }
    }
    @Published var backgroundEnabled = UserDefaults.standard.object(forKey:"alpha.background") as? Bool ?? false {
        didSet {
            UserDefaults.standard.set(backgroundEnabled,forKey:"alpha.background")
            applyBackgroundPreference()
        }
    }
    @Published private(set) var islandMessage = ""
    let focus = AlphaFocusModel()
    private var activity: Activity<AlphaAttributes>?
    private var lastPushed: AlphaAttributes.ContentState?
    private var lastPushAt = Date.distantPast
    private var ticker: Task<Void,Never>?
    private var updateTask: Task<Void,Never>?
    private var pendingUpdate: (Activity<AlphaAttributes>, ActivityContent<AlphaAttributes.ContentState>)?
    private var foreground = false
    private var enteredForeground = false
    private var resumeSensor: ToolID?
    private var frozen: AlphaAttributes.ContentState?
    private var endingIDs = Set<String>()

    init() {
        nfc.onStateChange = { [weak self] in
            guard let self,self.islandTool == .nfc else { return }
            self.pushIsland(force:true)
        }
        bluetooth.onMeasurement = { [weak self] in self?.sensorDidUpdate(.bluetooth) }
        steps.onMeasurement = { [weak self] in self?.sensorDidUpdate(.steps) }
        drive.onMeasurement = { [weak self] in self?.sensorDidUpdate(.drive) }
        trip.onMeasurement = { [weak self] in self?.sensorDidUpdate(.trip) }
        navigation.onMeasurement = { [weak self] in self?.sensorDidUpdate(.navigation) }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for:.seconds(1))
                guard !Task.isCancelled else { break }
                self?.tick()
            }
        }
    }

    private func sensorDidUpdate(_ id:ToolID) {
        guard islandTool == id else { return }
        if lastPushed?.islandMode != .live || Date().timeIntervalSince(lastPushAt) >= (foreground ? 1 : 3) { pushIsland() }
    }

    func activateIsland(_ id:ToolID) {
        guard automaticIsland else { return }
        if islandTool == id {
            reconcileActivity(allowCreate:true)
            return
        }
        islandTool = id
    }

    func begin(_ id:ToolID) {
        activateIsland(id)
        applyBackgroundPreference()
        if id == .guardian { guardian.arm() }
        else if id == .lidar { vision.stop(); navigation.stopCamera(); lidar.start() }
        else if let s = sensor(id) { s.start() }
        else if let a = advanced(id) {
            if id == .vision { lidar.stop(); navigation.stopCamera() }
            a.start()
        } else { startSelected(id,explicit:true) }
        pushIsland(force:true)
    }

    func finish(_ id:ToolID) {
        if islandTool == id { islandTool = nil }
        stopSelected(id)
        if id == .trip { trip.stop() }
    }

    func visit(_ id:ToolID) {
        // Passive readings can appear as soon as the user opens a tool.
        // Never start sensitive sensors (camera, microphone, location) just by navigation.
        if id == .charge || id == .network || id == .zapier {
            activateIsland(id)
        }
    }

    private func applyBackgroundPreference() {
        drive.backgroundAllowed = backgroundEnabled
        trip.backgroundAllowed = backgroundEnabled
        navigation.backgroundAllowed = backgroundEnabled
        bluetooth.backgroundAllowed = backgroundEnabled
        if !backgroundEnabled && !foreground {
            drive.stop(); trip.stop(); navigation.stop(); noise.stop(); soundAI.stop(); spectrum.stop(); bluetooth.stop(); steps.stop()
        }
    }

    private func startSelected(_ id:ToolID,explicit:Bool) {
        applyBackgroundPreference()
        if id == .compass, explicit, !compass.running { compass.start() }
        if id == .noise, explicit, !noise.running { noise.start() }
        if id == .drive, explicit, !drive.running { drive.start() }
        if let sensor=sensor(id),id != .lidar,explicit { sensor.start() }
        if let advanced=advanced(id),advanced.canAutoStart,explicit { advanced.start() }
        if explicit && (id == .soundAI || id == .spectrum) { advanced(id)?.start() }
    }

    private func stopSelected(_ id:ToolID) {
        if id == .drive { drive.stop() }
        if id == .compass { compass.stop() }
        if id == .noise { noise.stop() }
        if id == .guardian { guardian.disarm() }
        sensor(id)?.stop()
        if id != .trip { advanced(id)?.stop() }
        resumeSensor = nil; frozen = nil
    }

    func handleScene(_ phase:ScenePhase) {
        switch phase {
        case .active:
            foreground = true
            applyBackgroundPreference()
            bluetooth.setBackground(false)
            frozen = nil
            charge.tick()
            if !enteredForeground {
                enteredForeground = true
                // Restoring a saved choice never silently starts audio or GPS.
                // A saved choice is not consent to restart a sensor. Passive tools only.
                if let id=islandTool, ![ToolID.charge,.network,.zapier].contains(id) { islandTool=nil }
                reconcileActivity(allowCreate:true)
            } else {
                if let id=resumeSensor,id == islandTool {
                    if id == .compass { compass.start() }
                    else if let sensor=sensor(id),id != .lidar { sensor.start() }
                    else if let advanced=advanced(id),advanced.canAutoStart { advanced.start() }
                }
                resumeSensor = nil
                pushIsland(force:true)
            }
        case .background:
            guard foreground else { return }
            // Freeze actual last values before stopping foreground-only tools.
            if let id=islandTool {
                frozen = makeState(id,background:false)
                if frozen?.islandMode != .live && frozen?.islandMode != .result { frozen = nil }
                if let s=sensor(id),s.running,id != .lidar { resumeSensor=id }
                if id == .compass && compass.running { resumeSensor=id }
                if let a=advanced(id),a.running,a.canAutoStart { resumeSensor=id }
            }
            foreground = false
            let bleLiveActivity = islandTool == .bluetooth && activity?.activityState == .active
            bluetooth.setBackground(true, liveActivity:bleLiveActivity)
            if !backgroundEnabled {
                drive.stop(); trip.stop(); navigation.stop(); noise.stop(); soundAI.stop(); spectrum.stop()
            }
            compass.stop()
            guardian.disarm()
            for id in [ToolID.force,.thermal,.bluetooth,.barometer,.magnetic,.lidar,.steps,.vibration] {
                if backgroundEnabled && (id == .bluetooth || id == .steps) { continue }
                sensor(id)?.stop()
            }
            vision.stop(); uwb.stop(); navigation.stopCamera()
            systemMonitor.stop(); horizon.stop()
            if !backgroundEnabled { navigation.stop() }
            pushIsland(force:true)
        case .inactive: break
        @unknown default: break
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
        if foreground {
            charge.tick(); guardian.tick(); network.tick(); compass.tick()
            force.tick(); thermal.tick(); bluetooth.tick(); barometer.tick()
            magnetic.tick(); lidar.tick(); steps.tick(); vibration.tick()
            vision.tick(); uwb.tick(); systemMonitor.tick(); horizon.tick()
        }
        // Only actual running audio/location sessions may continue in background.
        if foreground || backgroundEnabled {
            noise.tick(); drive.tick(); soundAI.tick(); spectrum.tick(); trip.tick(); navigation.tick()
            if !foreground && backgroundEnabled { bluetooth.tick(); steps.tick() }
        }
        internetPro.tick()
        pushIsland()
    }

    private func makeState(_ id:ToolID,background:Bool)->AlphaAttributes.ContentState {
        var st=tool(id).island
        // Publish only the NFC operation phase, never the card contents or identifier.
        if id == .nfc {
            let current=nfc.phase
            switch current {
            case .scanning: st.islandMode=background ? .paused : .waiting
            case .read,.written,.erased,.detected: st.islandMode = .result
            case .failed: st.islandMode = .unavailable
            case .ready,.cancelled: st.islandMode = .ready
            }
            st.detail=background && current == .scanning ? "افتح التطبيق لإكمال الجلسة" : "فحص وتعديل محتوى NFC"
            st.sampledAt=current.success || current == .detected ? nfc.since : nil
            return st
        }
        var active=true
        var hasReading=st.value != "—"
        var date:Date? = Date()
        var finished=false
        if let sensor=sensor(id) {
            active=sensor.running; hasReading=sensor.hasReading; date=sensor.lastSampleAt
        } else if let advanced=advanced(id) {
            active=advanced.running; hasReading=advanced.hasReading; date=advanced.lastSampleAt
            finished=id == .internetPro && advanced.testFinished
        } else {
            switch id {
            case .charge: hasReading=charge.hasReading
            case .network: hasReading=network.hasReading
            case .noise:
                active=noise.running; hasReading=AudioHub.shared.hasFreshSample && active
                date=AudioHub.shared.lastSampleAt
            case .drive: active=drive.running; hasReading=drive.speed != nil || drive.pitch != nil
            case .guardian: active=guardian.isOn; hasReading=guardian.isOn
            case .compass: active=compass.running; hasReading=compass.hasReading; date=compass.lastHeadingAt
            default: break
            }
        }
        let errorWords=["غير مسموح","غير مدعوم","غير متاح","تعذّر","لا يدعم","البلوتوث مغلق","البلوتوث غير مسموح"]
        var error=errorWords.contains { st.detail.contains($0) } && !hasReading && !finished
        let canContinue = IslandPolicy.canContinue(id.rawValue, enabled:backgroundEnabled)
        var showFrozen = false
        if background && (!canContinue || (!hasReading && !error)),id != .zapier {
            if let snapshot=frozen,snapshot.kind == id.rawValue,IslandPolicy.canFreeze(id.rawValue),!finished {
                st=snapshot;hasReading=true;date=snapshot.sampledAt;error=false;showFrozen=true
            } else if !finished { hasReading=false }
        }
        let mode=IslandPolicy.mode(kind:id.rawValue,background:background,active:active,hasReading:hasReading,error:error,finished:finished,backgroundEnabled:backgroundEnabled && !showFrozen)
        st.islandMode=mode
        st.sampledAt=(mode == .live || mode == .snapshot || mode == .result) ? date : nil
        // Sensitive NFC contents and OCR text stay inside the app.
        if id == .nfc {
            st.value="افتح";st.detail="قراءة NFC داخل التطبيق";st.label1="";st.label2="";st.series=[];st.series2=[]
        }
        if id == .vision { st.label1="";st.label2="";st.detail=hasReading ? "تحليل محلي للمشهد" : st.detail }
        if id == .compass { st.label1="";st.label2="" }
        if id == .navigation { st.label1="" }
        if background && id == .bluetooth && canContinue && !showFrozen { st.detail=bluetooth.isWideBackgroundScan ? "فحص BLE موسّع" : "فحص BLE محدود" }
        if mode == .waiting || mode == .paused || mode == .unavailable || (mode == .ready && id != .zapier) {
            st.value="—";st.series=[];st.series2=[];st.progress=nil;st.number=0;st.number2=0;st.label1="";st.label2="";st.alert=false
        }
        if mode == .paused && background { st.detail="القياس يحتاج فتح التطبيق" }
        if mode == .snapshot { st.alert=false }
        // Limit history and strings to keep ActivityKit content comfortably below 4 KB.
        st.series=Array(st.series.suffix(24)).map { $0.isFinite ? min(max($0,0),1) : 0 }
        st.series2=Array(st.series2.suffix(24)).map { $0.isFinite ? min(max($0,0),1) : 0 }
        st.number=st.number.isFinite ? st.number : 0;st.number2=st.number2.isFinite ? st.number2 : 0
        if let progress=st.progress { st.progress=progress.isFinite ? min(max(progress,0),1) : nil }
        st.value=String(st.value.prefix(72));st.detail=String(st.detail.prefix(110))
        st.label1=String(st.label1.prefix(72));st.label2=String(st.label2.prefix(72))
        st.buttons=Array(st.buttons.prefix(3)).map { ZapButtonRef(index:$0.index,label:String($0.label.prefix(30)),buttonID:$0.buttonID) }
        return st
    }

    private func endActivity() {
        pendingUpdate=nil
        let old=Activity<AlphaAttributes>.activities.filter { !endingIDs.contains($0.id) }
        activity=nil;lastPushed=nil;lastPushAt = .distantPast;focus.state=nil
        endItems(old)
        islandMessage=""
    }

    private func endItems(_ items:[Activity<AlphaAttributes>]) {
        guard !items.isEmpty else { return }
        endingIDs.formUnion(items.map(\.id))
        Task { [weak self] in
            for item in items {
                await item.end(nil,dismissalPolicy:.immediate)
                self?.endingIDs.remove(item.id)
            }
        }
    }

    private func reconcileActivity(allowCreate:Bool) {
        guard let id=islandTool else { endActivity(); return }
        guard foreground else { return }
        let st=makeState(id,background:false)
        focus.state=st
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            islandMessage="فعّل الأنشطة المباشرة في إعدادات iOS"
            return
        }
        // Reuse a single existing activity when changing tools, rather than racing an end/start.
        let existing=Activity<AlphaAttributes>.activities.filter { !endingIDs.contains($0.id) && ($0.activityState == .active || $0.activityState == .stale) }
        if let keep=existing.first {
            activity=keep
            let extras=Array(existing.dropFirst())
            endItems(extras)
            pushIsland(force:true)
            islandMessage=""
            return
        }
        guard allowCreate else { return }
        do {
            let stale=IslandPolicy.staleAfter(st.islandMode ?? .waiting,kind:st.kind).map { Date().addingTimeInterval($0) }
            activity=try Activity.request(attributes:AlphaAttributes(name:"ألفا"),content:.init(state:st,staleDate:stale))
            lastPushed=st;lastPushAt=Date();islandMessage=""
        } catch {
            islandMessage="تعذّر تشغيل الجزيرة: \(error.localizedDescription)"
        }
    }

    private func pushIsland(force:Bool=false) {
        guard let id=islandTool else { return }
        var state=makeState(id,background:!foreground)
        if !foreground && state.islandMode == .live && IslandPolicy.canFreeze(id.rawValue) { frozen=state }
        // Do not change timestamps of frozen readings. Unchanged live values receive a heartbeat.
        let old=lastPushed
        var comparable=state; comparable.sampledAt=old?.sampledAt
        let changed=comparable != old
        let mode=state.islandMode ?? .waiting
        let heartbeat=IslandPolicy.staleAfter(mode,kind:state.kind) != nil && Date().timeIntervalSince(lastPushAt)>=4
        if !changed && !heartbeat && !force,let old { state.sampledAt=old.sampledAt }
        if focus.state != state { focus.state=state }
        guard let activity else { return }
        guard activity.activityState == .active || activity.activityState == .stale else {
            if foreground { islandMessage="انتهى النشاط. ألغِ الاختيار ثم اختر الأداة لبدء نشاط جديد." }
            return
        }
        guard changed || heartbeat || force else { return }
        lastPushed=state;lastPushAt=Date()
        islandMessage=""
        let stale=IslandPolicy.staleAfter(mode,kind:state.kind).map { Date().addingTimeInterval($0) }
        pendingUpdate=(activity,.init(state:state,staleDate:stale))
        guard updateTask == nil else { return }
        updateTask=Task { [weak self] in
            guard let self else { return }
            while let pending=self.pendingUpdate {
                self.pendingUpdate=nil
                if self.activity?.id == pending.0.id { await pending.0.update(pending.1) }
            }
            self.updateTask=nil
        }
    }
}

// MARK: - Screens

struct HomeView: View {
    @EnvironmentObject private var hub: Hub
    @Environment(\.scenePhase) private var scenePhase
    @State private var route: [String] = []
    @State private var showSettings = false
    @State private var query = ""
    @State private var onlyFavorites = false
    @State private var lastOpened: ToolID?
    @State private var nfcRequest:UUID?
    @State private var nfcEraseRequest:UUID?
    @AppStorage("alpha.favoriteTools") private var favoriteTools = ""

    var body: some View {
        NavigationStack(path: $route) {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    HStack(spacing:12) {
                        Image("AlphaArtworkMark").resizable().interpolation(.high).scaledToFit()
                            .frame(width:40,height:40).clipShape(RoundedRectangle(cornerRadius:11))
                            .accessibilityHidden(true)
                        VStack(alignment:.leading,spacing:3) {
                            Text("ألفا").font(.title2.bold())
                            Text("DHAHRI HOLDINGS").font(.system(size:10,weight:.medium)).tracking(1.6).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Link(destination:URL(string:"https://dhahriholdings.com")!) {
                            Image(systemName:"arrow.up.right").font(.system(size:15,weight:.semibold))
                                .frame(width:44,height:44)
                                .alphaGlassPanel(.white,radius:22,interactive:true)
                        }.accessibilityLabel("موقع الشركة")
                    }
                    AlphaFocusCard(model:hub.focus,selected:hub.islandTool,onOpen:{ raw in
                        if let id=ToolID(rawValue:raw) { open(id) }
                    }) {
                        Picker("الأداة المختارة",selection:$hub.islandTool) {
                            Text("لا شيء").tag(ToolID?.none)
                            ForEach(ToolID.allCases) { id in
                                Label(id.title,systemImage:id.symbol).tag(ToolID?.some(id))
                            }
                        }.pickerStyle(.menu).tint(.white)
                    }
                    if !hub.islandMessage.isEmpty {
                        Text(hub.islandMessage).font(.caption).foregroundStyle(.orange)
                    }
                    HStack {
                        Text("الأدوات").font(.title2.bold())
                        Spacer()
                        Text("\(filtered.count) / \(ToolID.allCases.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    AlphaSearchBar(query:$query)
                    Picker("عرض الأدوات",selection:$onlyFavorites) {
                        Text("الكل").tag(false)
                        Text("المفضلة").tag(true)
                    }.pickerStyle(.segmented)
                        .padding(3).alphaGlassPanel(.white,radius:18)
                    if filtered.isEmpty {
                        ContentUnavailableView(onlyFavorites && query.isEmpty ? "لا توجد مفضلة" : "لا توجد نتائج",
                            systemImage:onlyFavorites ? "star" : "magnifyingglass",
                            description:Text(onlyFavorites ? "افتح أداة واضغط النجمة لحفظها." : "جرّب اسمًا آخر."))
                            .padding(.vertical,12)
                    } else {
                        AlphaInlineMenu(allowed:filtered,selected:lastOpened ?? hub.islandTool,
                                        expandAll:!query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || onlyFavorites,
                                        onSelect:open)
                            .padding(12).alphaGlassPanel(.cyan,radius:24)
                    }
                }.padding(16)
            }
            .background(AlphaStudioBackdrop(animated:route.isEmpty && !showSettings))
            .navigationTitle("الجزيرة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.topBarTrailing) {
                    Button { showSettings=true } label: { Image(systemName:"gearshape") }.accessibilityLabel("الإعدادات")
                }
            }
            .sheet(isPresented:$showSettings) { AlphaPreferences() }
            .navigationDestination(for:String.self) { raw in
                if let id=ToolID(rawValue:raw) {
                    destination(id).alphaReveal().onAppear { lastOpened=id;hub.visit(id) }
                        .toolbar {
                            ToolbarItem(placement:.topBarTrailing) {
                                Button { toggleFavorite(id) } label: {
                                    Image(systemName:favorites.contains(id.rawValue) ? "star.fill" : "star")
                                        .foregroundStyle(favorites.contains(id.rawValue) ? Color.yellow : Color.primary)
                                }.accessibilityLabel(favorites.contains(id.rawValue) ? "إزالة من المفضلة" : "إضافة للمفضلة")
                            }
                        }
                }
            }
        }
        .onOpenURL { url in
            guard url.scheme == "alphaisland",url.host == "tool",
                  let raw=url.pathComponents.last,let id=ToolID(rawValue:raw) else { return }
            lastOpened=id;route=[raw]
            let action=URLComponents(url:url,resolvingAgainstBaseURL:false)?.queryItems?.first(where:{$0.name == "action"})?.value
            nfcRequest = id == .nfc && action == "scan" ? UUID() : nil
            nfcEraseRequest = id == .nfc && action == "erase" ? UUID() : nil
        }
        .preferredColorScheme(.dark)
        .onAppear { hub.handleScene(scenePhase) }
        .onChange(of:scenePhase) { _,phase in hub.handleScene(phase) }
    }
    private var favorites:Set<String> { Set(favoriteTools.split(separator:",").map(String.init)) }
    private var filtered:Set<ToolID> {
        let q=query.trimmingCharacters(in:.whitespacesAndNewlines)
        return Set(ToolID.allCases.filter { id in
            (!onlyFavorites || favorites.contains(id.rawValue)) &&
            (q.isEmpty || id.title.localizedCaseInsensitiveContains(q) || id.rawValue.localizedCaseInsensitiveContains(q))
        })
    }
    private func open(_ id:ToolID) {
        lastOpened=id
        if route.last != id.rawValue { route.append(id.rawValue) }
    }
    private func toggleFavorite(_ id:ToolID) {
        var next=favorites
        if next.contains(id.rawValue) { next.remove(id.rawValue) } else { next.insert(id.rawValue) }
        favoriteTools=next.sorted().joined(separator:",")
    }

    @ViewBuilder private func destination(_ id: ToolID) -> some View {
        switch id {
        case .charge: ChargeScreen(tool: hub.charge)
        case .drive: DriveScreen(tool: hub.drive)
        case .network: NetworkScreen(tool: hub.network)
        case .guardian: GuardScreen(tool: hub.guardian)
        case .noise: NoiseScreen(tool: hub.noise)
        case .compass: CompassScreen(tool: hub.compass)
        case .nfc: NFCScreen(tool:hub.nfc,scanRequest:$nfcRequest,eraseRequest:$nfcEraseRequest)
        case .zapier: ZapierScreen(tool: hub.zapier)
        case .force, .thermal, .bluetooth, .barometer, .magnetic, .lidar, .steps, .vibration:
            if let sensor = hub.sensor(id) { SensorScreen(tool: sensor) }
        case .soundAI, .navigation, .vision, .uwb, .systemMonitor, .horizon, .internetPro, .spectrum, .trip:
            if let tool = hub.advanced(id) { AdvancedScreen(tool: tool) }
        }
    }
}

// Featured home panels use real sensor state and generated vehicle artwork, not screenshot backgrounds.
private struct AlphaDriveFeature: View {
    @ObservedObject var tool:DriveTool
    private var valid:Bool { tool.running && (tool.speed != nil || tool.pitch != nil) }
    var body:some View {
        let state=tool.island
        VStack(spacing:14) {
            HStack {
                Label("القيادة",systemImage:"car.fill").font(.headline).foregroundStyle(.mint)
                Spacer()
                Text(valid ? "مباشر" : (tool.running ? "بانتظار القياس" : "ابدأ القياس"))
                    .font(.caption.weight(.medium)).foregroundStyle(valid ? Color.green : .secondary)
            }
            HStack(spacing:10) {
                gauge(front:false,angle:tool.pitch,title:"طولي")
                VStack(spacing:4) {
                    Text(tool.speed.map { String(format:"%.0f",$0) } ?? "—")
                        .font(.system(size:38,weight:.semibold,design:.rounded).monospacedDigit())
                        .lineLimit(1).minimumScaleFactor(0.55).contentTransition(.numericText())
                    Text("كم/س").font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity)
                gauge(front:true,angle:tool.roll,title:"جانبي")
            }
            HStack {
                Label(state.label1,systemImage:"mountain.2").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Spacer()
                Label(tool.calibrated ? "تمت المعايرة" : "المعايرة",systemImage:"scope")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.padding(16).alphaGlassPanel(.mint).foregroundStyle(.white)
    }
    private func gauge(front:Bool,angle:Double?,title:String)->some View {
        VStack(spacing:4) {
            AlphaTiltGauge(angle:angle,front:front).frame(width:74,height:74)
            Text(angle.map { String(format:"%.0f°",$0) } ?? "—")
                .font(.system(size:16,weight:.semibold,design:.rounded).monospacedDigit())
                .foregroundStyle(front ? Color.orange : .mint).contentTransition(.numericText())
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity)
    }
}

private struct AlphaRadarFeature: View {
    @ObservedObject var tool:SensorTool
    var body:some View {
        let valid=tool.hasReading
        let state=tool.island
        VStack(spacing:12) {
            HStack {
                Label("الرادار",systemImage:"antenna.radiowaves.left.and.right")
                    .font(.headline).foregroundStyle(.cyan)
                Spacer()
                Text(valid ? "مباشر" : (tool.running ? "جارٍ البحث" : "ابدأ الفحص"))
                    .font(.caption.weight(.medium)).foregroundStyle(valid ? Color.green : .secondary)
            }
            HStack(spacing:9) {
                VStack(spacing:4) {
                    Text(valid ? state.value : "—").font(.system(size:29,weight:.semibold,design:.rounded).monospacedDigit())
                        .contentTransition(.numericText())
                    Text("أجهزة تبث").font(.caption2).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity)
                AlphaSignalRadar(values:valid ? state.series : []).frame(width:104,height:104)
                VStack(spacing:4) {
                    Text(valid ? state.label1.replacingOccurrences(of:" dBm",with:"") : "—")
                        .font(.system(size:23,weight:.semibold,design:.rounded).monospacedDigit())
                        .lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(.cyan)
                    Text("أقوى إشارة").font(.caption2).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity)
            }
            Text("حلقات قوة الإشارة، وليست مواقع جغرافية")
                .font(.caption2).foregroundStyle(.secondary).frame(maxWidth:.infinity)
        }.padding(16).alphaGlassPanel(.cyan).foregroundStyle(.white)
    }
}

private struct DashboardTile<T: ObservableObject & IslandTool>: View {
    let id: ToolID
    @ObservedObject var tool:T
    let selected:Bool
    let favorite:Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var valid:Bool {
        if let sensor=tool as? SensorTool { return sensor.hasReading }
        if let advanced=tool as? AdvancedTool { return advanced.hasReading }
        if let drive=tool as? DriveTool { return drive.speed != nil || drive.pitch != nil }
        if let charge=tool as? ChargeTool { return charge.hasReading }
        if let network=tool as? NetworkTool { return network.hasReading }
        return tool.island.value != "—"
    }

    var body:some View {
        let state=tool.island
        let tint=NativePrimary.color(state)
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:5) {
                Image(systemName:state.symbol)
                    .font(.system(size:24,weight:.medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tint)
                    .frame(width:30,height:32)
                Text(id.title).font(.system(size:12,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength:0)
                if favorite { Image(systemName:"star.fill").font(.system(size:9)).foregroundStyle(holdingsGold) }
                if selected { Circle().fill(tint).frame(width:6,height:6).shadow(color:tint.opacity(0.7),radius:4) }
            }
            HStack(alignment:.firstTextBaseline,spacing:4) {
                Text(valid ? (NativePrimary.kinds.contains(state.kind) ? NativePrimary.value(state) : state.value) : "—")
                    .font(.system(size:22,weight:.semibold,design:.rounded).monospacedDigit())
                    .lineLimit(1).minimumScaleFactor(0.43)
                    .contentTransition(.numericText())
                    .animation(reduceMotion || !selected ? nil : .easeOut(duration:0.3),value:state.value)
                Spacer(minLength:0)
                Image(systemName:"chevron.left").font(.system(size:10,weight:.semibold)).foregroundStyle(.tertiary)
            }
            Text(!valid ? "افتح للقياس" : (NativePrimary.kinds.contains(state.kind) ? NativePrimary.unit(state) : state.detail))
                .font(.system(size:10,weight:.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(11)
        .frame(maxWidth:.infinity,minHeight:102,alignment:.leading)
        .background {
            RoundedRectangle(cornerRadius:20)
                .fill(Color(uiColor:.secondarySystemGroupedBackground))
        }
        .overlay {
            RoundedRectangle(cornerRadius:20).strokeBorder(selected ? NativePrimary.color(state).opacity(0.50) : .white.opacity(0.055),lineWidth:1)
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
        Toggle(isOn: Binding(get: { hub.islandTool == id }, set: { enabled in if enabled { hub.islandTool=id } else if hub.islandTool == id { hub.islandTool=nil } })) {
            VStack(alignment:.leading,spacing:4) {
                SettingsRow(symbol:"capsule.fill",color:.black,title:"الجزيرة")
                Text(IslandPolicy.capability(id.rawValue)).font(.caption2).foregroundStyle(.secondary)
            }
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
                NativeHero(state:tool.island,valid:tool.hasReading)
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
    @EnvironmentObject private var hub: Hub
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
                    tool.isOn ? hub.finish(.guardian) : hub.begin(.guardian)
                }
                .foregroundStyle(tool.isOn ? .red : .accentColor)
                VStack(alignment: .leading) {
                    Text("الحساسية")
                    Slider(value: $tool.sensitivity, in: 0...1)
                }
            } footer: {
                Text("بعد التفعيل لديك 3 ثوانٍ لوضع الهاتف. يعمل الحارس أثناء فتح التطبيق فقط، ويتوقف عند الخروج أو قفل الشاشة.")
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
                NativeHero(state:tool.island,valid:tool.hasReading)
            }
            Section {
                ValueRow(title: "التنزيل", value:tool.hasReading ? NetworkTool.format(tool.downBps) : "—")
                ValueRow(title: "الرفع", value:tool.hasReading ? NetworkTool.format(tool.upBps) : "—")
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
    @EnvironmentObject private var hub: Hub
    @ObservedObject var tool: NoiseTool
    @ObservedObject private var audio = AudioHub.shared
    var body: some View {
        List {
            Section {
                NativeHero(state:tool.island,valid:tool.running && audio.hasFreshSample)
            }
            Section {
                Button(tool.running ? "إيقاف" : "ابدأ القياس") {
                    tool.running ? hub.finish(.noise) : hub.begin(.noise)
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
    @EnvironmentObject private var hub: Hub
    @ObservedObject var tool: NFCTool
    @Binding var scanRequest:UUID?
    @Binding var eraseRequest:UUID?
    @Environment(\.scenePhase) private var phase
    @State private var confirmWrite=false
    @State private var confirmErase=false
    @State private var demoCard=false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var text = ""
    private var tint: Color { tool.phase.success ? .green : tool.phase == .failed ? .red : .teal }
    var body: some View {
        List {
            Section {
                VStack(spacing:12) {
                    Image(systemName:tool.phase.symbol)
                        .font(.system(size:54,weight:.regular))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(tint)
                        .contentTransition(.symbolEffect(.replace))
                        .animation(reduceMotion ? nil : .default,value:tool.phase)
                        .accessibilityHidden(true)
                    Text(tool.phase.title).font(.title3.weight(.semibold))
                    Text(tool.status.isEmpty ? "واجهة NFC الأصلية من iOS" : tool.status)
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button {
                        hub.activateIsland(.nfc)
                        tool.read()
                    } label: {
                        Label("فحص البطاقة",systemImage:"wave.3.right")
                            .frame(maxWidth:.infinity)
                    }.buttonStyle(.borderedProminent).tint(.teal)
                        .disabled(tool.scanning || !tool.available)
                    Button("قراءة NDEF فقط") { hub.activateIsland(.nfc);tool.readNDEF() }
                        .font(.subheadline).disabled(tool.scanning || !tool.available)
                }.frame(maxWidth:.infinity).padding(.vertical,14)
            } footer: {
                Text("يفحص نوع البطاقة وحالة NDEF. بطاقات الدخول والدفع والمفاتيح المحمية قد لا تعرض محتوى قابلًا للتعديل.")
            }
            Section("معلومات البطاقة") {
                ValueRow(title:"النوع",value:tool.cardType)
                ValueRow(title:"NDEF",value:tool.ndefState)
                ValueRow(title:"السعة",value:tool.capacity.map { "\($0) بايت" } ?? "—")
            }
            Section("آخر قراءة") {
                Text(tool.lastRead).textSelection(.enabled)
                if let original=tool.editableText {
                    Button { text=original } label: { Label("تحميل النص أو الرابط للتعديل",systemImage:"square.and.pencil") }
                }
            }
            Section("الكتابة") {
                TextField("نص أو رابط للكتابة",text:$text)
                    .autocorrectionDisabled()
                Button {
                    confirmWrite=true
                } label: { Label("كتابة على بطاقة",systemImage:"square.and.pencil") }
                    .disabled(tool.scanning || !tool.available || text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            Section("إدارة البطاقة") {
                Button(role:.destructive) { confirmErase=true } label: { Label("مسح محتوى NDEF",systemImage:"eraser") }
                    .disabled(tool.scanning || !tool.available)
                Button { demoCard=true } label: { Label("بطاقة افتراضية تجريبية",systemImage:"creditcard") }
            }
            Section { IslandToggle(id:.nfc) }
        }
        .confirmationDialog("استبدال محتوى NDEF؟",isPresented:$confirmWrite,titleVisibility:.visible) {
            Button("كتابة النص الجديد",role:.destructive) { hub.activateIsland(.nfc);tool.write(text) }
            Button("إلغاء",role:.cancel) {}
        } message: { Text("ستستبدل رسالة NDEF على بطاقة متوافقة تملكها ويُسمح بالكتابة عليها. لا تغيّر معرّف البطاقة أو مفاتيح الدخول.") }
        .confirmationDialog("مسح محتوى البطاقة؟",isPresented:$confirmErase,titleVisibility:.visible) {
            Button("مسح NDEF",role:.destructive) { hub.activateIsland(.nfc);tool.eraseNDEF() }
            Button("إلغاء",role:.cancel) {}
        } message: { Text("يمسح الرسالة القابلة للكتابة فقط على بطاقتك. لا يغير UID أو مفاتيح الدخول ولا يمسح الذاكرة المحمية.") }
        .sheet(isPresented:$demoCard) {
            VStack(spacing:18) {
                Image(systemName:"creditcard.fill").font(.system(size:72,weight:.light)).foregroundStyle(.teal)
                Text("ALPHA NFC").font(.title2.bold())
                Text("بطاقة افتراضية • معاينة فقط").font(.headline)
                Text("هذه تجربة مرئية داخل التطبيق، لا تبث إشارة NFC ولا تفتح قفلًا. المحاكاة الفعلية تحتاج صلاحية HCE معتمدة من Apple.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("تم") { demoCard=false }.buttonStyle(.borderedProminent)
            }.padding(24).presentationDetents([.medium])
        }
        .task(id:phase == .active ? eraseRequest : nil) {
            guard phase == .active,eraseRequest != nil else { return }
            eraseRequest=nil;confirmErase=true
        }
        .task(id:phase == .active ? scanRequest : nil) {
            guard phase == .active,scanRequest != nil else { return }
            try? await Task.sleep(for:.milliseconds(350))
            guard !Task.isCancelled,phase == .active,scanRequest != nil else { return }
            scanRequest=nil;hub.activateIsland(.nfc);tool.read()
        }
        .sensoryFeedback(.success,trigger:tool.successID)
        .alphaConfirmationCard(trigger:tool.successID,enabled:tool.phase.success,title:tool.phase.title,subtitle:"بطاقة NFC",symbol:"wave.3.right",tint:.teal)
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent:Tint.color(ToolID.nfc.tint)))
        .navigationTitle(ToolID.nfc.title)
    }
}

struct ZapierScreen: View {
    @ObservedObject var tool: ZapierTool
    @State private var selectedHook:ZapButton?
    @State private var label = ""
    @State private var url = ""
    var body: some View {
        List {
            Section {
                ForEach(tool.buttons) { button in
                    Button { tool.fire(button) } label: {
                        SettingsRow(symbol: "bolt.horizontal.fill", color: .orange, title: button.label)
                    }
                    .contextMenu { Button { selectedHook=button } label: { Label("عرض الرابط المحمي",systemImage:"key") } }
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
            if !tool.buttons.isEmpty {
                Section("الروابط") {
                    ForEach(tool.buttons) { button in
                        Button { selectedHook=button } label: { Label(button.label,systemImage:"key") }
                    }
                }
            }
            Section { IslandToggle(id: .zapier) }
        }
        .sheet(item:$selectedHook) { hook in AlphaSecretSheet(value:hook.url) }
        .scrollContentBackground(.hidden)
        .background(AlphaBackdrop(accent: Tint.color(ToolID.zapier.tint)))
        .navigationTitle(ToolID.zapier.title)
    }
}

struct CompassScreen: View {
    @EnvironmentObject private var hub: Hub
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
                ValueRow(title:"الاتجاه",value:tool.hasReading ? "\(Int(tool.heading))° \(CompassTool.direction(tool.heading))" : "—")
                ValueRow(title: "خط العرض", value: tool.coordinate.map { CompassTool.dms($0.latitude, pos: "ش", neg: "ج") } ?? "—")
                ValueRow(title: "خط الطول", value: tool.coordinate.map { CompassTool.dms($0.longitude, pos: "ق", neg: "غ") } ?? "—")
                ValueRow(title: "الارتفاع", value: tool.altitude.map { "\(Int($0)) م" } ?? "—")
                Button(tool.running ? "إيقاف" : "تشغيل") { tool.running ? hub.finish(.compass) : hub.begin(.compass) }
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
                NativeHero(state:tool.island,valid:tool.speed != nil || tool.pitch != nil)
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 23))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            Section {
                Button(tool.running ? "إيقاف القياس" : "بدء القياس") {
                    tool.running ? hub.finish(.drive) : hub.begin(.drive)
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
