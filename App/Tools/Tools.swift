import ActivityKit
import CoreLocation
import CoreMotion
import CoreNFC
import Foundation
import Network
import UIKit

enum ToolID: String, CaseIterable, Identifiable {
    case charge, guardian, network, noise, compass, nfc, zapier, drive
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
        let newLevel = reading.level ?? (raw < 0 ? 0 : Int((raw * 100).rounded()))
        guard newLevel != level || lastStep == nil else { return }
        let now = Date()
        if charging, let last = lastStep, newLevel > last.level {
            steps += 1
            if steps >= 2 {
                let per = now.timeIntervalSince(last.time) / Double(newLevel - last.level)
                secondsPerPercent = Int(per.rounded())
                // iPhone 16 Pro Max ≈ 18 Wh → 1% ≈ 648 watt-seconds.
                estimatedWatts = Int((648 / per).rounded())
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
        var st = ToolID.charge.state(value: "\(level)%", detail: parts.joined(separator: " · "),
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

    var isOn: Bool { mode != .off }

    func arm() {
        guard motion.isDeviceMotionAvailable else { return }
        mode = .arming
        since = Date()
        AudioHub.shared.acquire("guard")
        // 3 seconds to put the phone down before it starts watching.
        Task {
            try? await Task.sleep(for: .seconds(3))
            guard mode == .arming else { return }
            mode = .armed
            since = Date()
            startMotion()
        }
    }

    func disarm() {
        motion.stopDeviceMotionUpdates()
        AudioHub.shared.stopSiren()
        AudioHub.shared.release("guard")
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
        case .armed: return ToolID.guardian.state(value: "محمي", detail: "يراقب أي حركة", since: since)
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
        let (rx, tx) = Self.counters()
        if let last {
            let dt = now.timeIntervalSince(last.time)
            if dt > 0 {
                // 32-bit counters wrap at 4 GB; treat a drop as a wrap.
                let drx = rx >= last.rx ? rx - last.rx : rx + (UInt64(UInt32.max) - last.rx)
                let dtx = tx >= last.tx ? tx - last.tx : tx + (UInt64(UInt32.max) - last.tx)
                downBps = Double(drx) * 8 / dt
                upBps = Double(dtx) * 8 / dt
            }
        }
        downHistory.add(downBps)
        upHistory.add(upBps)
        last = (rx, tx, now)
    }

    /// Bytes in/out across Wi-Fi (en*) and cellular (pdp_ip*), read from the kernel.
    private static func counters() -> (UInt64, UInt64) {
        var rx: UInt64 = 0, tx: UInt64 = 0
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return (0, 0) }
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
        var st = ToolID.network.state(value: "↓" + Self.format(downBps),
                                      detail: "\(kind)\(vpn ? " · VPN" : "")",
                                      since: since, alert: !online)
        st.symbol = kind == "واي فاي" ? "wifi" : (kind == "خلوي" ? "cellularbars" : "network")
        let top = max(downHistory.values.max() ?? 0, upHistory.values.max() ?? 0, 1)
        st.series = downHistory.scaled(max: top)
        st.series2 = upHistory.scaled(max: top)
        st.label1 = Self.format(downBps)
        st.label2 = Self.format(upBps)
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
        running = true
        peak = 0
        since = Date()
        AudioHub.shared.acquire("noise")
    }

    func stop() {
        running = false
        AudioHub.shared.release("noise")
    }

    func tick() {
        guard running else { return }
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
        var st = ToolID.noise.state(value: running ? "\(Int(current)) ديسيبل" : "متوقف",
                                    detail: running ? "الأعلى \(Int(peak)) ديسيبل" : "اضغط ابدأ في التطبيق",
                                    since: since, alert: running && current >= 85)
        st.series = history.values.map { min(max($0 / 120, 0), 1) }
        st.number = running ? current : 0
        st.label1 = running ? Self.level(current) : ""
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
final class NFCTool: NSObject, ObservableObject, IslandTool, NFCNDEFReaderSessionDelegate {
    @Published private(set) var lastRead = "—"
    @Published private(set) var status = ""
    @Published private(set) var since = Date()

    private var session: NFCNDEFReaderSession?
    private var pendingWrite: NFCNDEFMessage?

    var available: Bool { NFCNDEFReaderSession.readingAvailable }

    func read() {
        guard available else { status = "NFC غير متاح بهذه الشهادة أو هذا الجهاز"; return }
        pendingWrite = nil
        begin(message: "قرّب البطاقة من أعلى الهاتف")
    }

    func write(_ text: String) {
        guard available else { status = "NFC غير متاح بهذه الشهادة أو هذا الجهاز"; return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { status = "اكتب نصًا أو رابطًا أولًا"; return }
        let record: NFCNDEFPayload?
        if let url = URL(string: trimmed), url.scheme != nil {
            record = NFCNDEFPayload.wellKnownTypeURIPayload(url: url)
        } else {
            record = NFCNDEFPayload.wellKnownTypeTextPayload(string: trimmed, locale: Locale(identifier: "ar"))
        }
        guard let record else { status = "تعذّر تجهيز البيانات"; return }
        pendingWrite = NFCNDEFMessage(records: [record])
        begin(message: "قرّب البطاقة للكتابة عليها")
    }

    private func begin(message: String) {
        session = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: false)
        session?.alertMessage = message
        session?.begin()
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        let code = (error as? NFCReaderError)?.code
        Task { @MainActor in
            if code != .readerSessionInvalidationErrorUserCanceled,
               code != .readerSessionInvalidationErrorFirstNDEFTagRead {
                self.status = error.localizedDescription
            }
            self.session = nil
        }
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {}

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [NFCNDEFTag]) {
        guard let tag = tags.first else { return }
        session.connect(to: tag) { error in
            if let error { session.invalidate(errorMessage: error.localizedDescription); return }
            Task { @MainActor in
                if let message = self.pendingWrite {
                    tag.writeNDEF(message) { error in
                        if let error { session.invalidate(errorMessage: error.localizedDescription) }
                        else {
                            session.alertMessage = "تمت الكتابة"
                            session.invalidate()
                            Task { @MainActor in self.status = "تمت الكتابة على البطاقة"; self.since = Date() }
                        }
                    }
                } else {
                    tag.readNDEF { message, error in
                        let text = message.map(Self.describe) ?? (error?.localizedDescription ?? "بطاقة فارغة")
                        session.alertMessage = "تمت القراءة"
                        session.invalidate()
                        Task { @MainActor in self.lastRead = text; self.status = ""; self.since = Date() }
                    }
                }
            }
        }
    }

    nonisolated private static func describe(_ message: NFCNDEFMessage) -> String {
        message.records.map { record in
            if let url = record.wellKnownTypeURIPayload() { return url.absoluteString }
            let (text, _) = record.wellKnownTypeTextPayload()
            if let text { return text }
            return "\(record.payload.count) بايت"
        }.joined(separator: "\n")
    }

    func tick() {}

    var island: AlphaAttributes.ContentState {
        ToolID.nfc.state(value: lastRead == "—" ? "جاهز" : "تمت القراءة",
                         detail: lastRead, since: since)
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
        let refs = buttons.prefix(3).enumerated().map { ZapButtonRef(index: $0.offset, label: $0.element.label) }
        return ToolID.zapier.state(value: "\(buttons.count) أزرار",
                                   detail: lastResult.isEmpty ? "اضغط زرًا لتشغيله" : lastResult,
                                   since: since, buttons: Array(refs))
    }
}


// MARK: - Compass (CoreLocation heading + position)

@MainActor
final class CompassTool: NSObject, ObservableObject, IslandTool, CLLocationManagerDelegate {
    @Published private(set) var heading: Double = 0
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
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        Task { @MainActor in self.heading = value }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in
            self.coordinate = last.coordinate
            self.altitude = last.verticalAccuracy >= 0 ? last.altitude : nil
        }
    }

    func tick() {}

    static func direction(_ deg: Double) -> String {
        let names = ["ش", "ش ق", "ق", "ج ق", "ج", "ج غ", "غ", "ش غ"]
        return names[Int((deg + 22.5) / 45) % 8]
    }

    static func dms(_ value: Double, pos: String, neg: String) -> String {
        let v = abs(value)
        let d = Int(v), m = Int((v - Double(d)) * 60), s = Int(((v - Double(d)) * 60 - Double(m)) * 60)
        return "\(d)° \(m)′ \(s)″ \(value >= 0 ? pos : neg)"
    }

    var island: AlphaAttributes.ContentState {
        var st = ToolID.compass.state(value: running ? "\(Int(heading))° \(Self.direction(heading))" : "متوقفة",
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
    private var zeroRoll = 0.0
    private var zeroPitch = 0.0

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
        zeroRoll = 0
        zeroPitch = 0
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
            location.allowsBackgroundLocationUpdates = true
            location.showsBackgroundLocationIndicator = true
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
        status = "متوقف"
    }

    func calibrate() {
        guard running, let attitude = motion.deviceMotion?.attitude else { return }
        zeroRoll = attitude.roll
        zeroPitch = attitude.pitch
        calibrated = true
        tick()
    }

    private func degrees(_ radians: Double) -> Double {
        var angle = radians * 180 / .pi
        while angle > 180 { angle -= 360 }
        while angle < -180 { angle += 360 }
        return angle
    }

    func tick() {
        guard running else { return }
        if let attitude = motion.deviceMotion?.attitude {
            roll = degrees(attitude.roll - zeroRoll)
            pitch = degrees(attitude.pitch - zeroPitch)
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
        guard let fix = locations.last, fix.horizontalAccuracy >= 0,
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
        var st = ToolID.drive.state(value: v, detail: status, since: since)
        st.number = speed ?? 0
        st.number2 = roll ?? 0
        st.label1 = altitude.map { "\(Int($0.rounded())) م" } ?? "—"
        st.label2 = pitch.map { "\(Int($0.rounded()))°" } ?? "—"
        return st
    }
}
