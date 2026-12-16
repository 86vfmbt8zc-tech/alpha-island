import ActivityKit
import CoreLocation
import CoreMotion
import CoreNFC
import Foundation
import Network
import UIKit
import simd

enum ToolID: String, CaseIterable, Identifiable {
    case charge, guardian, network, noise, compass, nfc, zapier, drive
    case force, thermal, bluetooth, barometer, magnetic, lidar, steps, vibration
    case soundAI, navigation, vision, uwb, systemMonitor, horizon, internetPro, spectrum, trip
    var id: String { rawValue }

    var title: String {
        switch self {
        case .charge: return "الشحن"
        case .guardian: return "حارس الهاتف"
        case .network: return "الشبكة"
        case .noise: return "مستوى الضجيج"
        case .compass: return "البوصلة"
        case .nfc: return "قارئ البطاقات"
        case .zapier: return "أزرار الأتمتة"
        case .drive: return "القيادة"
        case .force: return "قوة التسارع"
        case .thermal: return "حرارة النظام"
        case .bluetooth: return "رادار البلوتوث"
        case .barometer: return "الضغط الجوي"
        case .magnetic: return "المجال المغناطيسي"
        case .lidar: return "ماسح العمق"
        case .steps: return "النشاط والخطوات"
        case .vibration: return "الاهتزازات"
        case .soundAI: return "ألفا ساوند"
        case .navigation: return "ألفا ملاحة"
        case .vision: return "ألفا فيجن"
        case .uwb: return "ألفا UWB"
        case .systemMonitor: return "مراقبة النظام"
        case .horizon: return "الأفق الاصطناعي"
        case .internetPro: return "فحص الإنترنت برو"
        case .spectrum: return "محلل الصوت"
        case .trip: return "مسجل الرحلات"
        }
    }

    var symbol: String {
        switch self {
        case .charge: return "bolt.fill"
        case .guardian: return "lock.shield.fill"
        case .network: return "antenna.radiowaves.left.and.right"
        case .noise: return "ear.fill"
        case .compass: return "location.north.circle.fill"
        case .nfc: return "wave.3.right"
        case .zapier: return "bolt.horizontal.fill"
        case .drive: return "car.fill"
        case .force: return "speedometer"
        case .thermal: return "thermometer.medium"
        case .bluetooth: return "antenna.radiowaves.left.and.right"
        case .barometer: return "barometer"
        case .magnetic: return "location.north.circle"
        case .lidar: return "viewfinder"
        case .steps: return "figure.walk"
        case .vibration: return "waveform.path"
        case .soundAI: return "waveform.badge.magnifyingglass"
        case .navigation: return "location.fill.viewfinder"
        case .vision: return "eye.fill"
        case .uwb: return "scope"
        case .systemMonitor: return "cpu"
        case .horizon: return "level.fill"
        case .internetPro: return "network"
        case .spectrum: return "waveform.path"
        case .trip: return "map.fill"
        }
    }

    var tint: String {
        switch self {
        case .charge: return "green"
        case .guardian: return "indigo"
        case .network: return "blue"
        case .noise: return "pink"
        case .compass: return "red"
        case .nfc: return "teal"
        case .zapier: return "orange"
        case .drive: return "orange"
        case .force: return "orange"
        case .thermal: return "red"
        case .bluetooth: return "blue"
        case .barometer: return "teal"
        case .magnetic: return "purple"
        case .lidar: return "teal"
        case .steps: return "green"
        case .vibration: return "pink"
        case .soundAI: return "purple"
        case .navigation: return "blue"
        case .vision: return "teal"
        case .uwb: return "green"
        case .systemMonitor: return "orange"
        case .horizon: return "cyan"
        case .internetPro: return "blue"
        case .spectrum: return "pink"
        case .trip: return "green"
        }
    }
}

/// Fixed-length rolling history for island charts.
struct History {
    var values: [Double] = []
    let size: Int
    init(size: Int) { self.size = size }
    mutating func add(_ v: Double) {
        values.append(v)
        if values.count > size { values.removeFirst(values.count - size) }
    }
    func scaled(max cap: Double? = nil) -> [Double] {
        let top = cap ?? max(values.max() ?? 1, 0.000_1)
        return values.map { min(max($0 / top, 0), 1) }
    }
}

@MainActor
protocol IslandTool: AnyObject {
    var island: AlphaAttributes.ContentState { get }
    func tick()
}

extension ToolID {
    func state(value: String, detail: String, since: Date, progress: Double? = nil, alert: Bool = false,
               buttons: [ZapButtonRef] = []) -> AlphaAttributes.ContentState {
        .init(symbol: symbol, title: title, value: value, detail: detail, tint: tint,
              since: since, progress: progress, alert: alert, buttons: buttons, kind: rawValue)
    }
}

// MARK: - Charge (IOKit, falls back to UIDevice)

@MainActor
final class ChargeTool: ObservableObject, IslandTool {
    @Published private(set) var level = 0
    @Published private(set) var hasReading = false
    @Published private(set) var isCharging = false
    @Published private(set) var adapterWatts: Int?
    @Published private(set) var minutesToFull: Int?
    @Published private(set) var estimatedWatts: Int?
    @Published private(set) var secondsPerPercent: Int?
    @Published private(set) var precise = false
    @Published private(set) var lastChange = Date()

    private var lastStep: (level: Int, time: Date)?
    private var steps = 0

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        tick()
    }

    func tick() {
        let reading = PowerSource.read()
        let state = UIDevice.current.batteryState
        let charging = reading.isCharging ?? (state == .charging || state == .full)
        if charging != isCharging {
            isCharging = charging
            lastStep = nil; steps = 0; secondsPerPercent = nil; estimatedWatts = nil
        }
        adapterWatts = charging ? reading.adapterWatts : nil
        minutesToFull = charging ? reading.minutesToFull : nil
        precise = reading.level != nil
        let raw = UIDevice.current.batteryLevel
        guard let measured = reading.level ?? (raw >= 0 ? Int((raw * 100).rounded()) : nil) else { hasReading = false; return }
        hasReading = true
        let newLevel = min(max(measured,0),100)
        guard newLevel != level || lastStep == nil else { return }
        let now = Date()
        if charging, let last = lastStep, newLevel > last.level {
            steps += 1
            if steps >= 2 {
                let per = now.timeIntervalSince(last.time) / Double(newLevel - last.level)
                if per.isFinite && per >= 1 && per < 3600 {
                    secondsPerPercent = Int(per.rounded())
                    // iPhone 16 Pro Max ≈ 18 Wh; approximate battery input power.
                    estimatedWatts = Int((648 / per).rounded())
                }
            }
        }
        if newLevel != level { lastChange = now }
        level = newLevel
        lastStep = (newLevel, now)
    }

    var island: AlphaAttributes.ContentState {
        var parts: [String] = []
        if let w = adapterWatts { parts.append("الشاحن \(w) واط") }
        if let w = estimatedWatts { parts.append("≈\(w) واط") }
        if let m = minutesToFull { parts.append("الامتلاء بعد \(m) د") }
        if parts.isEmpty { parts.append(isCharging ? "يشحن" : "غير موصول") }
        var st = ToolID.charge.state(value: hasReading ? "\(level)%" : "—", detail: parts.joined(separator: " · "),
                                     since: lastChange, progress: Double(level) / 100)
        st.number = Double(level)
        st.tint = level <= 20 ? "red" : "green"
        st.label1 = adapterWatts.map { "\($0) واط" } ?? estimatedWatts.map { "≈\($0) واط" } ?? "—"
        st.label2 = minutesToFull.map { $0 >= 60 ? "\($0 / 60)س \($0 % 60)د" : "\($0)د" } ?? (isCharging ? "—" : "غير موصول")
        st.number2 = isCharging ? 1 : 0
        return st
    }
}

// MARK: - Phone guard (CoreMotion + siren)

@MainActor
final class GuardTool: ObservableObject, IslandTool {
    enum Mode { case off, arming, armed, triggered }

    @Published private(set) var mode: Mode = .off
    @Published private(set) var since = Date()
    @Published var sensitivity: Double = 0.5

    private let motion = CMMotionManager()
    private let haptics = UINotificationFeedbackGenerator()
    private var armToken=UUID()

    var isOn: Bool { mode != .off }

    func arm() {
        guard motion.isDeviceMotionAvailable else { return }
        guard mode == .off else { return }
        mode = .arming
        since = Date()
        armToken=UUID()
        let token=armToken
        // 3 seconds to put the phone down before it starts watching.
        Task {
            try? await Task.sleep(for: .seconds(3))
            guard mode == .arming,armToken == token else { return }
            mode = .armed
            since = Date()
            startMotion()
        }
    }

    func disarm() {
        armToken=UUID()
        motion.stopDeviceMotionUpdates()
        AudioHub.shared.stopSiren()
        mode = .off
        since = Date()
    }

    private func startMotion() {
        motion.deviceMotionUpdateInterval = 0.05
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data, self.mode == .armed else { return }
            let a = data.userAcceleration
            let r = data.rotationRate
            let move = sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
            let turn = sqrt(r.x * r.x + r.y * r.y + r.z * r.z)
            // sensitivity 0 → needs a big shake, 1 → a light touch.
            let threshold = 0.25 - 0.2 * self.sensitivity
            if move > threshold || turn > threshold * 6 {
                self.trigger()
            }
        }
    }

    private func trigger() {
        mode = .triggered
        since = Date()
        AudioHub.shared.playSiren()
        haptics.notificationOccurred(.error)
    }

    private var motionLevel = History(size: 24)
    private var lastMove: Double = 0

    func tick() {
        if mode == .triggered { haptics.notificationOccurred(.error) }
        if let a = motion.deviceMotion?.userAcceleration {
            lastMove = sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
        }
        motionLevel.add(mode == .off ? 0 : lastMove)
    }

    var island: AlphaAttributes.ContentState {
        var st = baseIsland
        st.series = motionLevel.scaled(max: 0.3)
        st.number = mode == .armed ? 1 : (mode == .triggered ? 2 : 0)
        st.label1 = "الحساسية \(Int(sensitivity * 100))%"
        return st
    }

    private var baseIsland: AlphaAttributes.ContentState {
        switch mode {
        case .off: return ToolID.guardian.state(value: "متوقف", detail: "غير مفعّل", since: since)
        case .arming: return ToolID.guardian.state(value: "٣…", detail: "ضع الهاتف الآن", since: since)
        case .armed: return ToolID.guardian.state(value: "مفعّل", detail: "مراقبة أثناء فتح التطبيق", since: since)
        case .triggered: return ToolID.guardian.state(value: "تحرّك!", detail: "تم تحريك الهاتف", since: since, alert: true)
        }
    }
}

// MARK: - Network (interface byte counters + NWPathMonitor)

@MainActor
final class NetworkTool: ObservableObject, IslandTool {
    @Published private(set) var downBps: Double = 0
    @Published private(set) var upBps: Double = 0
    @Published private(set) var kind = "—"
    @Published private(set) var vpn = false
    @Published private(set) var online = true
    @Published private(set) var hasReading = false
    @Published private(set) var since = Date()

    private var downHistory = History(size: 30)
    private var upHistory = History(size: 30)
    private let monitor = NWPathMonitor()
    private var last: (rx: UInt64, tx: UInt64, time: Date)?

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in self?.apply(path) }
        }
        monitor.start(queue: DispatchQueue(label: "alpha.network"))
    }

    private func apply(_ path: NWPath) {
        let wasOnline = online
        online = path.status == .satisfied
        if path.usesInterfaceType(.wifi) { kind = "واي فاي" }
        else if path.usesInterfaceType(.cellular) { kind = "خلوي" }
        else if path.usesInterfaceType(.wiredEthernet) { kind = "سلكي" }
        else { kind = online ? "أخرى" : "غير متصل" }
        vpn = path.usesInterfaceType(.other) || Self.vpnInterfaceUp()
        if wasOnline != online { since = Date() }
    }

    func tick() {
        let now = Date()
        guard let (rx, tx) = Self.counters() else { hasReading = false; last = nil; return }
        if let last {
            let dt = now.timeIntervalSince(last.time)
            // A counter reset or long suspension is not a measured network spike.
            if dt >= 0.3 && dt < 6 && rx >= last.rx && tx >= last.tx {
                downBps = Double(rx - last.rx) * 8 / dt
                upBps = Double(tx - last.tx) * 8 / dt
                hasReading = kind != "—"
            } else { hasReading = false }
        } else { hasReading = false
        }
        if hasReading { downHistory.add(downBps); upHistory.add(upBps) }
        last = (rx, tx, now)
    }

    /// Bytes in/out across Wi-Fi (en*) and cellular (pdp_ip*), read from the kernel.
    private static func counters() -> (UInt64, UInt64)? {
        var rx: UInt64 = 0, tx: UInt64 = 0
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return nil }
        defer { freeifaddrs(head) }
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let ifa = cursor {
            defer { cursor = ifa.pointee.ifa_next }
            guard let addr = ifa.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
                  let data = ifa.pointee.ifa_data else { continue }
            let name = String(cString: ifa.pointee.ifa_name)
            guard name.hasPrefix("en") || name.hasPrefix("pdp_ip") else { continue }
            let stats = data.assumingMemoryBound(to: if_data.self).pointee
            rx += UInt64(stats.ifi_ibytes)
            tx += UInt64(stats.ifi_obytes)
        }
        return (rx, tx)
    }

    private static func vpnInterfaceUp() -> Bool {
        guard let settings = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any],
              let scoped = settings["__SCOPED__"] as? [String: Any] else { return false }
        return scoped.keys.contains { $0.hasPrefix("utun") || $0.hasPrefix("ipsec") || $0.hasPrefix("ppp") || $0.hasPrefix("tap") || $0.hasPrefix("tun") }
    }

    static func format(_ bps: Double) -> String {
        if bps >= 1_000_000 { return String(format: "%.1f م.ب/ث", bps / 1_000_000) }
        if bps >= 1_000 { return String(format: "%.0f ك.ب/ث", bps / 1_000) }
        return "0 ك.ب/ث"
    }

    var island: AlphaAttributes.ContentState {
        var st = ToolID.network.state(value: hasReading ? "↓" + Self.format(downBps) : "—",
                                      detail: "\(kind)\(vpn ? " · VPN" : "")",
                                      since: since, alert: !online)
        st.symbol = kind == "واي فاي" ? "wifi" : (kind == "خلوي" ? "cellularbars" : "network")
        let top = max(downHistory.values.max() ?? 0, upHistory.values.max() ?? 0, 1)
        st.series = downHistory.scaled(max: top)
        st.series2 = upHistory.scaled(max: top)
        st.label1 = hasReading ? Self.format(downBps) : "—"
        st.label2 = hasReading ? Self.format(upBps) : "—"
        return st
    }
}

// MARK: - Noise meter (AVAudioEngine)

@MainActor
final class NoiseTool: ObservableObject, IslandTool {
    @Published private(set) var running = false
    @Published private(set) var peak: Double = 0
    @Published private(set) var since = Date()
    private var history = History(size: 28)
    private var warned = false
    private let haptics = UINotificationFeedbackGenerator()

    var current: Double { AudioHub.shared.decibels }

    func start() {
        guard !running else { return }
        running = true
        history = History(size:28)
        peak = 0
        since = Date()
        AudioHub.shared.acquire("noise")
    }

    func stop() {
        running = false
        AudioHub.shared.release("noise")
    }

    func tick() {
        guard running, AudioHub.shared.hasFreshSample else { return }
        peak = max(peak, current)
        history.add(current)
        if current >= 85, !warned {
            warned = true
            haptics.notificationOccurred(.warning)
        } else if current < 80 {
            warned = false
        }
        objectWillChange.send()
    }

    var island: AlphaAttributes.ContentState {
        let valid = running && AudioHub.shared.hasFreshSample
        let detail = AudioHub.shared.micDenied ? "الميكروفون غير مسموح" : (AudioHub.shared.audioFailed ? "تعذّر تشغيل الميكروفون" : (valid ? "الأعلى \(Int(peak)) ديسيبل" : (running ? "بانتظار الصوت" : "اضغط ابدأ في التطبيق")))
        var st = ToolID.noise.state(value: valid ? "\(Int(current)) ديسيبل" : "—",detail: detail,since: since,alert: valid && current >= 85)
        st.series = history.values.map { min(max($0 / 120, 0), 1) }
        st.number = valid ? current : 0
        st.label1 = valid ? Self.level(current) : ""
        return st
    }

    static func level(_ db: Double) -> String {
        switch db {
        case ..<40: return "هادئ"
        case ..<60: return "عادي"
        case ..<75: return "مرتفع"
        case ..<85: return "مرتفع جدًا"
        default: return "ضار بالسمع"
        }
    }
}

// MARK: - NFC (Core NFC, NDEF read/write)

@MainActor
final class NFCTool: NSObject, ObservableObject, IslandTool, NFCNDEFReaderSessionDelegate, NFCTagReaderSessionDelegate {
    enum Phase: Equatable {
        case ready, scanning, detected, read, written, erased, cancelled, failed
        var symbol: String {
            switch self {
            case .ready: return "wave.3.right"
            case .scanning: return "wave.3.right.circle"
            case .detected: return "wave.3.right.circle.fill"
            case .read, .written, .erased: return "checkmark.circle.fill"
            case .cancelled: return "xmark.circle"
            case .failed: return "exclamationmark.circle.fill"
            }
        }
        var title: String {
            switch self {
            case .ready: return "جاهز للقراءة"
            case .scanning: return "قرّب البطاقة"
            case .detected: return "تم اكتشاف البطاقة"
            case .read: return "تمت القراءة"
            case .written: return "تمت الكتابة"
            case .erased: return "تم مسح NDEF"
            case .cancelled: return "أُلغي الفحص"
            case .failed: return "تعذّر الفحص"
            }
        }
        var success: Bool { self == .read || self == .written || self == .erased }
    }
    var onStateChange:(()->Void)?
    @Published private(set) var phase: Phase = .ready {
        didSet { if oldValue != phase { Task { @MainActor [weak self] in self?.onStateChange?() } } }
    }
    @Published private(set) var lastRead = "—"
    @Published private(set) var status = ""
    @Published private(set) var since = Date()
    @Published private(set) var successID = UUID()

    @Published private(set) var cardType = "—"
    @Published private(set) var ndefState = "—"
    @Published private(set) var capacity: Int?
    @Published private(set) var editableText: String?
    private var tagSession: NFCTagReaderSession?
    private var session: NFCNDEFReaderSession?
    private var pendingWrite: NFCNDEFMessage?
    private var erasing=false
    private var busy = false
    var scanning: Bool { phase == .scanning || session != nil || tagSession != nil }
    var available: Bool { NFCNDEFReaderSession.readingAvailable }

    func read() { inspect() }

    func readNDEF() {
        guard !scanning else { return }
        clearInspection()
        guard available else { failLocally("NFC غير متاح على هذا الجهاز"); return }
        pendingWrite = nil
        begin(message: "قرّب بطاقة NFC من أعلى iPhone")
    }

    func write(_ text: String) {
        guard !scanning else { return }
        guard available else { failLocally("NFC غير متاح على هذا الجهاز"); return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { failLocally("اكتب نصًا أو رابطًا أولًا"); return }
        let record: NFCNDEFPayload?
        if let url = URL(string: trimmed), url.scheme != nil {
            record = NFCNDEFPayload.wellKnownTypeURIPayload(url: url)
        } else {
            record = NFCNDEFPayload.wellKnownTypeTextPayload(string: trimmed, locale: Locale(identifier: "ar"))
        }
        guard let record else { failLocally("تعذّر تجهيز البيانات"); return }
        erasing=false
        pendingWrite = NFCNDEFMessage(records: [record])
        begin(message: "قرّب البطاقة التي تريد تعديل محتواها")
    }

    func eraseNDEF() {
        guard !scanning else { return }
        guard available else { failLocally("NFC غير متاح على هذا الجهاز"); return }
        erasing=true
        let empty=NFCNDEFPayload(format:.empty,type:Data(),identifier:Data(),payload:Data())
        pendingWrite=NFCNDEFMessage(records:[empty])
        begin(message:"قرّب بطاقتك لمسح محتوى NDEF فقط")
    }

    private func begin(message: String) {
        busy = false
        status = ""
        since = Date()
        phase = .scanning
        let reader = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: false)
        session = reader
        reader.alertMessage = message
        reader.begin() // iOS presents its own Core NFC system interface.
    }

    private func failLocally(_ text: String) {
        phase = .failed; status = text; since = Date()
    }

    private func finish(_ reader: NFCNDEFReaderSession, text: String? = nil, written: Bool = false) {
        guard session === reader, phase == .scanning else { return }
        if let text { lastRead = text }
        phase = written ? (erasing ? .erased : .written) : .read
        status = written ? (erasing ? "تم التحقق من خلو رسالة NDEF من المحتوى" : "تمت الكتابة والتحقق من المحتوى") : "تمت قراءة بطاقة NDEF"
        since = Date(); successID = UUID()
        reader.alertMessage = phase.title
        reader.invalidate()
    }

    private func fail(_ reader: NFCNDEFReaderSession, message: String) {
        guard session === reader, phase == .scanning else { return }
        failLocally(message)
        reader.invalidate(errorMessage: message)
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        let code = (error as? NFCReaderError)?.code
        let message = error.localizedDescription
        Task { @MainActor in
            guard self.session === session else { return }
            if self.phase == .scanning {
                if code == .readerSessionInvalidationErrorUserCanceled {
                    self.phase = .cancelled
                    self.status = "ألغيت قراءة البطاقة"
                } else {
                    self.phase = .failed
                    self.status = message
                }
                self.since = Date()
            }
            self.pendingWrite = nil
            self.erasing=false
            self.busy = false
            self.session = nil
        }
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        guard let message = messages.first else { return }
        let text = Self.describe(message)
        Task { @MainActor in
            guard self.session === session, self.pendingWrite == nil, !self.busy else { return }
            self.ndefState = "NDEF متاح"
            self.editableText = Self.singleText(message)
            self.finish(session, text: text)
        }
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [NFCNDEFTag]) {
        Task { @MainActor in
            guard self.session === session, self.phase == .scanning, !self.busy else { return }
            guard tags.count == 1, let tag = tags.first else {
                session.alertMessage = "قرّب بطاقة واحدة فقط"
                session.restartPolling()
                return
            }
            self.busy = true
            session.connect(to: tag) { error in
                Task { @MainActor in
                    guard self.session === session, self.phase == .scanning else { return }
                    if let error { self.fail(session, message: error.localizedDescription); return }
                    if let message = self.pendingWrite {
                        tag.queryNDEFStatus { state, capacity, error in
                            Task { @MainActor in
                                guard self.session === session, self.phase == .scanning else { return }
                                if let error { self.fail(session, message: error.localizedDescription); return }
                                guard state == .readWrite else {
                                    self.fail(session, message: "البطاقة لا تدعم كتابة NDEF أو محمية من الكتابة")
                                    return
                                }
                                guard message.length <= capacity else {
                                    self.fail(session, message: "مساحة البطاقة غير كافية")
                                    return
                                }
                                tag.writeNDEF(message) { error in
                                    Task { @MainActor in
                                        guard self.session === session,self.phase == .scanning else { return }
                                        if let error { self.fail(session,message:error.localizedDescription);return }
                                        tag.readNDEF { actual,error in
                                            Task { @MainActor in
                                                guard self.session === session,self.phase == .scanning else { return }
                                                guard error == nil,let actual else {
                                                    self.fail(session,message:"تم إرسال الكتابة، لكن تعذّر التحقق. افحص البطاقة مجددًا.")
                                                    return
                                                }
                                                let matches = self.erasing ? actual.records.allSatisfy {
                                                    $0.typeNameFormat == .empty && $0.payload.isEmpty && $0.identifier.isEmpty && $0.type.isEmpty
                                                } : Self.equalNDEF(message,actual)
                                                guard matches else {
                                                    self.fail(session,message:"المحتوى المقروء لا يطابق البيانات المطلوبة.")
                                                    return
                                                }
                                                self.ndefState="قراءة وكتابة"
                                                self.capacity=capacity
                                                self.editableText=self.erasing ? nil : Self.singleText(actual)
                                                self.finish(session,text:self.erasing ? "بطاقة NDEF فارغة" : Self.describe(actual),written:true)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    } else {
                        tag.readNDEF { message, error in
                            Task { @MainActor in
                                if let error { self.fail(session, message: error.localizedDescription) }
                                else if let message {
                                    self.ndefState = "NDEF متاح"
                                    self.editableText = Self.singleText(message)
                                    self.finish(session, text: Self.describe(message))
                                }
                                else { self.fail(session, message: "لم يتم الحصول على بيانات NDEF") }
                            }
                        }
                    }
                }
            }
        }
    }

    private func clearInspection() {
        cardType = "—"; ndefState = "—"; capacity=nil; editableText=nil; lastRead="—"
    }

    private func inspect() {
        guard !scanning else { return }
        guard NFCTagReaderSession.readingAvailable else { failLocally("فحص NFC غير متاح على هذا الجهاز"); return }
        clearInspection()
        pendingWrite=nil;busy=false;status="";since=Date();phase = .scanning
        let candidate: NFCTagReaderSession? = NFCTagReaderSession(pollingOption:[.iso14443,.iso15693],delegate:self,queue:nil)
        guard let reader=candidate else {
            failLocally("تعذّر بدء جلسة TAG. تحقق من صلاحيات NFC في شهادة التوقيع أو جرّب قراءة NDEF.")
            return
        }
        tagSession=reader
        reader.alertMessage="قرّب بطاقة NFC واحدة من أعلى iPhone"
        reader.begin()
    }

    nonisolated func tagReaderSessionDidBecomeActive(_ session:NFCTagReaderSession) {}

    nonisolated func tagReaderSession(_ session:NFCTagReaderSession,didInvalidateWithError error:Error) {
        let cancelled=(error as? NFCReaderError)?.code == .readerSessionInvalidationErrorUserCanceled
        let detail=error.localizedDescription
        Task { @MainActor in
            guard self.tagSession === session else { return }
            if self.phase == .scanning {
                self.phase=cancelled ? .cancelled : .failed
                self.status=cancelled ? "أُلغي الفحص" : detail + " — تحقق من دعم البطاقة وصلاحية TAG في التوقيع."
                self.since=Date()
            }
            self.tagSession=nil;self.busy=false
        }
    }

    nonisolated func tagReaderSession(_ session:NFCTagReaderSession,didDetect tags:[NFCTag]) {
        Task { @MainActor in
            guard self.tagSession === session,self.phase == .scanning,!self.busy else { return }
            guard tags.count == 1,let tag=tags.first else {
                session.alertMessage="أبعد البطاقات الأخرى ثم قرّب بطاقة واحدة"
                session.restartPolling()
                return
            }
            self.busy=true
            let ndef: NFCNDEFTag
            switch tag {
            case .miFare(let card): self.cardType="MIFARE / ISO 14443";ndef=card
            case .iso15693(let card): self.cardType="ISO 15693";ndef=card
            case .iso7816(let card): self.cardType="ISO 7816 / NFC Type 4";ndef=card
            case .feliCa(let card): self.cardType="FeliCa";ndef=card
            @unknown default:
                self.cardType="نوع غير معروف"
                self.completeInspection(session,detail:"اكتُشفت بطاقة غير مدعومة",read:false)
                return
            }
            session.connect(to:tag) { error in
                Task { @MainActor in
                    guard self.tagSession === session,self.phase == .scanning else { return }
                    if let error {
                        self.completeInspection(session,detail:"اكتُشفت البطاقة، لكن الاتصال تعذّر: \(error.localizedDescription)",read:false)
                        return
                    }
                    ndef.queryNDEFStatus { state,size,error in
                        Task { @MainActor in
                            guard self.tagSession === session,self.phase == .scanning else { return }
                            if error != nil {
                                self.ndefState="تعذّر تحديد NDEF"
                                self.completeInspection(session,detail:"تم اكتشاف نوع البطاقة، لكن محتواها غير متاح عبر NDEF.",read:false)
                                return
                            }
                            switch state {
                            case .notSupported:
                                self.ndefState="غير مدعوم"
                                self.completeInspection(session,detail:"البطاقة موجودة لكنها لا تعرض بيانات NDEF. لا يمكن تعديلها بهذه الأداة.",read:false)
                                return
                            case .readOnly: self.ndefState="قراءة فقط"
                            case .readWrite: self.ndefState="قراءة وكتابة"
                            @unknown default:
                                self.ndefState="غير معروف"
                                self.completeInspection(session,detail:"حالة NDEF غير معروفة.",read:false)
                                return
                            }
                            self.capacity=size
                            ndef.readNDEF { message,error in
                                Task { @MainActor in
                                    guard self.tagSession === session,self.phase == .scanning else { return }
                                    if let message,error == nil {
                                        self.lastRead=Self.describe(message)
                                        self.editableText=Self.singleText(message)
                                        self.completeInspection(session,detail:"تمت قراءة بيانات NDEF",read:true)
                                    } else {
                                        self.completeInspection(session,detail:"تم اكتشاف البطاقة وحالة NDEF، لكن لم تُقرأ رسالة.",read:false)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func completeInspection(_ reader:NFCTagReaderSession,detail:String,read:Bool) {
        guard tagSession === reader,phase == .scanning else { return }
        phase=read ? .read : .detected
        status=detail;since=Date()
        if read { successID=UUID() }
        reader.alertMessage=phase.title
        reader.invalidate()
    }

    nonisolated private static func equalNDEF(_ lhs:NFCNDEFMessage,_ rhs:NFCNDEFMessage)->Bool {
        guard lhs.records.count == rhs.records.count else { return false }
        return zip(lhs.records,rhs.records).allSatisfy { pair in
            let (a,b)=pair
            return a.typeNameFormat == b.typeNameFormat && a.type == b.type && a.identifier == b.identifier && a.payload == b.payload
        }
    }

    nonisolated private static func singleText(_ message:NFCNDEFMessage)->String? {
        guard message.records.count == 1,let record=message.records.first else { return nil }
        if let url=record.wellKnownTypeURIPayload() { return url.absoluteString }
        return record.wellKnownTypeTextPayload().0
    }

    nonisolated private static func describe(_ message: NFCNDEFMessage) -> String {
        if message.records.isEmpty || message.records.allSatisfy({ $0.typeNameFormat == .empty }) { return "بطاقة NDEF فارغة" }
        return message.records.map { record in
            if let url = record.wellKnownTypeURIPayload() { return url.absoluteString }
            let (text, _) = record.wellKnownTypeTextPayload()
            if let text { return text }
            return "\(record.payload.count) بايت"
        }.joined(separator: "\n")
    }

    func tick() {}

    var island: AlphaAttributes.ContentState {
        // Never expose card data, credentials or a claim that a lock opened.
        var state=ToolID.nfc.state(value:phase.title,detail:"قراءة NFC داخل التطبيق",since:since)
        state.symbol=phase.symbol
        return state
    }
}

// MARK: - Zapier buttons (App Intents in the Live Activity)

@MainActor
final class ZapierTool: ObservableObject, IslandTool {
    @Published var buttons: [ZapButton] = ZapStore.load() {
        didSet { ZapStore.save(buttons) }
    }
    @Published private(set) var lastResult = ""
    @Published private(set) var since = Date()

    func fire(_ button: ZapButton) {
        Task {
            let ok = await ZapStore.fire(button)
            lastResult = ok ? "✓ \(button.label)" : "✗ فشل: \(button.label)"
            since = Date()
        }
    }

    func tick() {}

    var island: AlphaAttributes.ContentState {
        let refs = buttons.prefix(3).enumerated().map { ZapButtonRef(index:$0.offset,label:$0.element.label,buttonID:$0.element.id.uuidString) }
        return ToolID.zapier.state(value: "\(buttons.count) أزرار",
                                   detail: lastResult.isEmpty ? "اضغط زرًا لتشغيله" : lastResult,
                                   since: since, buttons: Array(refs))
    }
}


// MARK: - Compass (CoreLocation heading + position)

@MainActor
final class CompassTool: NSObject, ObservableObject, IslandTool, CLLocationManagerDelegate {
    @Published private(set) var heading: Double = 0
    @Published private(set) var lastHeadingAt: Date?
    var hasReading: Bool { running && lastHeadingAt.map { Date().timeIntervalSince($0) < 8 } == true }
    @Published private(set) var coordinate: CLLocationCoordinate2D?
    @Published private(set) var altitude: Double?
    @Published private(set) var running = false
    @Published private(set) var since = Date()
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 1
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func start() {
        guard !running else { return }
        lastHeadingAt = nil
        coordinate = nil; altitude = nil
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingHeading()
        manager.startUpdatingLocation()
        running = true
        since = Date()
    }

    func stop() {
        manager.stopUpdatingHeading()
        manager.stopUpdatingLocation()
        running = false
        lastHeadingAt = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        guard newHeading.headingAccuracy >= 0,value.isFinite,value >= 0,abs(newHeading.timestamp.timeIntervalSinceNow)<8 else { return }
        let date = newHeading.timestamp
        Task { @MainActor in if self.running { self.heading = value.truncatingRemainder(dividingBy:360); self.lastHeadingAt = date } }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last,last.horizontalAccuracy >= 0,abs(last.timestamp.timeIntervalSinceNow)<15 else { return }
        Task { @MainActor in
            guard self.running else { return }
            self.coordinate = last.coordinate
            self.altitude = last.verticalAccuracy >= 0 ? last.altitude : nil
        }
    }

    func tick() {}

    static func direction(_ deg: Double) -> String {
        let names = ["ش", "ش ق", "ق", "ج ق", "ج", "ج غ", "غ", "ش غ"]
        guard deg.isFinite else { return "—" }
        let normalized = (deg.truncatingRemainder(dividingBy:360)+360).truncatingRemainder(dividingBy:360)
        return names[Int((normalized + 22.5) / 45) % 8]
    }

    static func dms(_ value: Double, pos: String, neg: String) -> String {
        let v = abs(value)
        let d = Int(v), m = Int((v - Double(d)) * 60), s = Int(((v - Double(d)) * 60 - Double(m)) * 60)
        return "\(d)° \(m)′ \(s)″ \(value >= 0 ? pos : neg)"
    }

    var island: AlphaAttributes.ContentState {
        var st = ToolID.compass.state(value: hasReading ? "\(Int(heading))° \(Self.direction(heading))" : "—",
                                      detail: altitude.map { "الارتفاع \(Int($0)) م" } ?? "",
                                      since: since)
        st.number = heading
        if let c = coordinate {
            st.label1 = Self.dms(c.latitude, pos: "ش", neg: "ج")
            st.label2 = Self.dms(c.longitude, pos: "ق", neg: "غ")
        }
        return st
    }
}


// MARK: - Driving (GPS speed and altitude, calibrated phone attitude)
@MainActor
final class DriveTool: NSObject, ObservableObject, IslandTool, CLLocationManagerDelegate {
    var onMeasurement:(()->Void)?
    var backgroundAllowed = false {
        didSet {
            if running && (location.authorizationStatus == .authorizedAlways || location.authorizationStatus == .authorizedWhenInUse) {
                location.allowsBackgroundLocationUpdates = backgroundAllowed
                location.showsBackgroundLocationIndicator = backgroundAllowed
            }
        }
    }
    @Published private(set) var running = false
    @Published private(set) var speed: Double?
    @Published private(set) var altitude: Double?
    @Published private(set) var roll: Double?
    @Published private(set) var pitch: Double?
    @Published private(set) var calibrated = false
    @Published private(set) var since = Date()
    @Published private(set) var status = "متوقف"

    private let location = CLLocationManager()
    private let motion = CMMotionManager()
    private var lastFix: Date?
    private var referenceDown: SIMD3<Double>?
    private var referenceRight: SIMD3<Double>?
    private var referenceForward: SIMD3<Double>?
    @Published private(set) var canCalibrate = false

    override init() {
        super.init()
        location.delegate = self
        location.activityType = .automotiveNavigation
        location.desiredAccuracy = kCLLocationAccuracyBest
        location.distanceFilter = kCLDistanceFilterNone
        location.pausesLocationUpdatesAutomatically = false
    }

    func start() {
        guard !running else { return }
        running = true
        since = Date()
        status = "بانتظار الموقع"
        calibrated = false
        referenceDown = nil
        referenceRight = nil
        referenceForward = nil
        roll = nil
        pitch = nil
        canCalibrate = false
        if motion.isDeviceMotionAvailable {
            motion.deviceMotionUpdateInterval = 0.1
            motion.startDeviceMotionUpdates()
        }
        applyAuthorization()
    }

    private func applyAuthorization() {
        guard running else { return }
        switch location.authorizationStatus {
        case .notDetermined:
            location.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            location.allowsBackgroundLocationUpdates = backgroundAllowed
            location.showsBackgroundLocationIndicator = backgroundAllowed
            location.startUpdatingLocation()
        case .denied, .restricted:
            speed = nil
            altitude = nil
            status = "الموقع غير مسموح"
        @unknown default:
            status = "الموقع غير متاح"
        }
    }

    func stop() {
        running = false
        location.stopUpdatingLocation()
        location.allowsBackgroundLocationUpdates = false
        motion.stopDeviceMotionUpdates()
        speed = nil
        altitude = nil
        roll = nil
        pitch = nil
        lastFix = nil
        calibrated = false
        canCalibrate = false
        referenceDown = nil
        referenceRight = nil
        referenceForward = nil
        status = "متوقف"
    }

    func calibrate() {
        guard running, let data = motion.deviceMotion,abs(ProcessInfo.processInfo.systemUptime-data.timestamp)<3 else { return }
        let g = SIMD3<Double>(data.gravity.x, data.gravity.y, data.gravity.z)
        guard simd_length(g) > 0.8 else { return }
        let down = simd_normalize(g)
        let x = SIMD3<Double>(1, 0, 0)
        let right = x - simd_dot(x, down) * down
        guard simd_length(right) > 0.2 else { return }
        let lateral = simd_normalize(right)
        var forward = simd_normalize(simd_cross(down, lateral))
        // In a portrait mount with the screen facing the driver, the back points forward.
        if simd_dot(forward, SIMD3<Double>(0, 0, -1)) < 0 { forward = -forward }
        referenceDown = down
        referenceRight = lateral
        referenceForward = forward
        calibrated = true
        roll = 0
        pitch = 0
    }

    func tick() {
        guard running else { return }
        let recentMotion = motion.deviceMotion.flatMap { abs(ProcessInfo.processInfo.systemUptime-$0.timestamp)<3 ? $0 : nil }
        canCalibrate = recentMotion != nil
        if let data = recentMotion, let down = referenceDown,
           let right = referenceRight, let forward = referenceForward {
            let g = SIMD3<Double>(data.gravity.x, data.gravity.y, data.gravity.z)
            let z = simd_dot(g, down)
            let x = simd_dot(g, right)
            let y = simd_dot(g, forward)
            let newRoll = atan2(x, z) * 180 / .pi
            let newPitch = atan2(y, hypot(x, z)) * 180 / .pi
            let r = (roll ?? newRoll) * 0.65 + newRoll * 0.35
            let p = (pitch ?? newPitch) * 0.65 + newPitch * 0.35
            roll = abs(r) < 0.3 ? 0 : r
            pitch = abs(p) < 0.3 ? 0 : p
        } else {
            roll = nil
            pitch = nil
        }
        if let lastFix, Date().timeIntervalSince(lastFix) > 12 {
            speed = nil
            altitude = nil
            status = "بانتظار الموقع"
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.applyAuthorization() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let fix = locations.last, fix.horizontalAccuracy >= 0, fix.horizontalAccuracy <= 50,
              abs(fix.timestamp.timeIntervalSinceNow) < 12 else { return }
        let measuredSpeed = fix.speed >= 0 && fix.speed.isFinite ? fix.speed * 3.6 : nil
        let measuredAltitude = fix.verticalAccuracy >= 0 && fix.altitude.isFinite ? fix.altitude : nil
        let timestamp = fix.timestamp
        Task { @MainActor in
            guard self.running else { return }
            self.speed = measuredSpeed
            self.altitude = measuredAltitude
            self.lastFix = timestamp
            self.status = measuredSpeed == nil ? "بانتظار السرعة" : "الموقع متصل"
            self.tick()
            self.onMeasurement?()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            guard self.running else { return }
            self.status = "الموقع غير متاح مؤقتًا"
            self.speed = nil
            self.altitude = nil
            self.lastFix = nil
        }
    }

    var island: AlphaAttributes.ContentState {
        let v = speed.map { "\(Int($0.rounded()))" } ?? "—"
        var st = ToolID.drive.state(value: v, detail: running && !calibrated ? "عاير الهاتف أولًا" : status, since: since)
        st.number = speed ?? 0
        st.number2 = roll ?? 0
        st.label1 = altitude.map { "\(Int($0.rounded())) م" } ?? "—"
        st.label2 = pitch.map { "\(Int($0.rounded()))°" } ?? "—"
        return st
    }
}
