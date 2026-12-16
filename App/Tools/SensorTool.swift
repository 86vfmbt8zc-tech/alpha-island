import Foundation
import SwiftUI
import CoreMotion
import CoreBluetooth
import ARKit
import SceneKit
import CoreVideo
import AVFoundation

// One instance per tool. Sensors are activated only by selection or an explicit start.
@MainActor
final class SensorTool: NSObject, ObservableObject, IslandTool, CBCentralManagerDelegate {
    let id: ToolID
    var backgroundAllowed = false
    private var backgroundScan = false
    private(set) var isWideBackgroundScan = false
    var onMeasurement:(()->Void)?
    private let backgroundServices = ["180D","180F","180A","1812","1816","1818","1809","181A","1802"].map { CBUUID(string:$0) }
    @Published private(set) var running = false
    @Published private(set) var lastSampleAt: Date?
    var hasReading: Bool {
        guard running,value != "—",let date = lastSampleAt else { return false }
        let ttl: TimeInterval = id == .steps ? 300 : (id == .bluetooth && backgroundScan ? 90 : (id == .barometer ? 20 : 5))
        return Date().timeIntervalSince(date) < ttl
    }
    @Published private(set) var value = "—"
    @Published private(set) var detail = "متوقف"
    @Published private(set) var label1 = ""
    @Published private(set) var label2 = ""
    @Published private(set) var number = 0.0
    @Published private(set) var history: [Double] = []
    @Published private(set) var rawHistory: [Double] = []
    @Published private(set) var axes: [Double] = []
    @Published private(set) var strongestRSSI: Int?
    @Published private(set) var signals: [SignalReading] = []
    @Published private(set) var since = Date()
    @Published private(set) var tintOverride: String?
    @Published private(set) var devices: [String] = []
    private let motion = CMMotionManager()
    private let altimeter = CMAltimeter()
    private let pedometer = CMPedometer()
    private var central: CBCentralManager?
    private var seen: [UUID: (name: String, rssi: Int, date: Date, family: String, icon: String)] = [:]
    private var peak = 0.0
    private var energy = 0.0
    private var samples = 0
    private var day: Date?
    private var sessionToken = UUID()
    private var lastDepth = Date.distantPast
    lazy var arSession = ARSession()

    init(id: ToolID) {
        self.id = id
        super.init()
    }

    private func fmt(_ n: Double, _ digits: Int = 1) -> String {
        String(format: "%.*f", digits, n)
    }

    private func append(_ v: Double, cap: Double) {
        guard v.isFinite, cap > 0 else { return }
        rawHistory.append(v)
        if rawHistory.count > 30 { rawHistory.removeFirst(rawHistory.count - 30) }
        let maxValue = rawHistory.max() ?? v
        let minValue = rawHistory.min() ?? v
        let lower: Double
        let upper: Double
        if id == .barometer {
            lower = minValue - 1
            upper = max(maxValue + 1, lower + 2)
        } else if id == .steps {
            lower = max(0, minValue - 10)
            upper = max(maxValue + 10, lower + 20)
        } else {
            lower = 0
            upper = max(cap, maxValue * 1.15)
        }
        history = rawHistory.map { min(max(($0 - lower) / (upper - lower), 0), 1) }
    }

    var historyRange: String {
        guard let lo = rawHistory.min(), let hi = rawHistory.max() else { return "—" }
        return fmt(lo, id == .steps ? 0 : 2) + " / " + fmt(hi, id == .steps ? 0 : 2)
    }

    var explanation: String {
        switch id {
        case .force: return "التسارع الخطي من حساس الحركة بعد إزالة الجاذبية. القيمة بوحدة جي، وليست قياسًا معتمدًا لقوة السيارة."
        case .thermal: return "حالة الحرارة التي يبلغ عنها iOS، وليست درجة حرارة المعالج بالمئوية."
        case .bluetooth: return "يعرض الأجهزة التي تبث إشارات بلوتوث منخفض الطاقة وقوة الإشارة بالديسيبل. لا يحدد الاتجاه أو المسافة ولا يتصل بالأجهزة. حلقات القرب تعتمد على قوة الإشارة فقط، ومواقع الرموز حول الدائرة ترتيب بصري."
        case .barometer: return "الضغط الفعلي من البارومتر والارتفاع النسبي منذ بدء القياس، وليس الارتفاع عن سطح البحر."
        case .magnetic: return "المجال المغناطيسي المحيط بوحدة ميكروتسلا. المعادن والمغناطيسات القريبة تؤثر في القراءة."
        case .lidar: return "وجّه الكاميرا إلى الجسم داخل علامة التصويب. العمق تقريبي ويُقاس في مقدمة التطبيق فقط. تتوقف الكاميرا عند الخروج."
        case .steps: return "عدد خطوات اليوم والمسافة والطوابق، عندما يوفرها حساس الحركة ويُسمح له."
        case .vibration: return "متوسط جذر مربع التسارع الخطي خلال نافذة ثانية تقريبًا، وأعلى عينة. ليس مقياس اهتزاز معتمدًا."
        default: return ""
        }
    }

    func start() {
        guard !running else { return }
        running = true
        sessionToken = UUID()
        let token = sessionToken
        since = Date()
        value = "—"
        lastSampleAt = nil
        detail = "بانتظار القراءة"
        label1 = ""; label2 = ""; number = 0
        history = []; rawHistory = []; axes = []; strongestRSSI = nil; signals = []
        peak = 0; energy = 0; samples = 0; tintOverride = nil
        switch id {
        case .force, .vibration:
            guard motion.isDeviceMotionAvailable else { unavailable(); return }
            motion.deviceMotionUpdateInterval = 0.05
            motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
                guard let self, self.running, self.sessionToken == token, let data else { return }
                let a = data.userAcceleration
                let g = sqrt(a.x*a.x + a.y*a.y + a.z*a.z)
                self.energy += g*g
                self.samples += 1
                self.peak = max(self.peak, g)
                self.axes = [a.x, a.y, a.z]
                if self.id == .force {
                    self.number = g
                    self.axes = [a.x, a.y, a.z]
                    self.label1 = "س " + self.fmt(a.x, 2)
                    self.label2 = "ص " + self.fmt(a.y, 2) + " · ع " + self.fmt(a.z, 2)
                }
            }
        case .magnetic:
            guard motion.isMagnetometerAvailable else { unavailable(); return }
            motion.magnetometerUpdateInterval = 0.2
            motion.startMagnetometerUpdates()
        case .barometer:
            guard CMAltimeter.isRelativeAltitudeAvailable() else { unavailable(); return }
            altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, error in
                guard let self, self.running, self.sessionToken == token else { return }
                guard let data else { if error != nil { self.detail = "تعذّرت القراءة" }; return }
                let pressure = data.pressure.doubleValue * 10
                self.number = pressure
                self.value = self.fmt(pressure, 1)
                self.label1 = "هكتوباسكال"
                self.label2 = "ارتفاع نسبي " + self.fmt(data.relativeAltitude.doubleValue, 1) + " م"
                self.detail = "قياس مباشر"
                self.lastSampleAt = Date()
            }
        case .steps:
            guard CMPedometer.isStepCountingAvailable() else { unavailable(); return }
            startSteps()
        case .thermal:
            tick()
        case .bluetooth:
            seen = [:]; devices = []
            central = CBCentralManager(delegate: self, queue: nil)
        case .lidar:
            guard ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) else { unavailable(); return }
            lastDepth = .distantPast
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: startDepth()
            case .notDetermined:
                AVCaptureDevice.requestAccess(for: .video) { [weak self] allowed in
                    Task { @MainActor in
                        guard let self, self.running, self.sessionToken == token else { return }
                        if allowed { self.startDepth() } else { self.unavailable("الكاميرا غير مسموحة") }
                    }
                }
            default: unavailable("الكاميرا غير مسموحة")
            }
        default: unavailable()
        }
    }

    func setBackground(_ enabled:Bool,liveActivity:Bool=false) {
        guard id == .bluetooth else { return }
        let next = enabled && backgroundAllowed
        guard backgroundScan != next else { return }
        backgroundScan = next
        isWideBackgroundScan = false
        if #available(iOS 26.0, *),next && liveActivity { isWideBackgroundScan=true }
        if next { seen=[:];lastSampleAt=nil }
        if let central,central.state == .poweredOn,running {
            central.stopScan()
            configureScan(central)
        }
    }

    private func configureScan(_ manager:CBCentralManager) {
        if backgroundScan && !isWideBackgroundScan {
            // On older iOS versions or without an active Live Activity, restrict to advertised services.
            manager.scanForPeripherals(withServices:backgroundServices,options:nil)
        } else {
            manager.scanForPeripherals(withServices:nil,options:[CBCentralManagerScanOptionAllowDuplicatesKey:true])
        }
    }

    private func startDepth() {
        let config = ARWorldTrackingConfiguration()
        config.frameSemantics.insert(.sceneDepth)
        arSession.run(config, options: [.resetTracking, .removeExistingAnchors])
        detail = "وجّه الكاميرا إلى الجسم"
    }

    private func startSteps() {
        let start = Calendar.current.startOfDay(for: Date())
        day = start
        let token = sessionToken
        pedometer.stopUpdates()
        pedometer.startUpdates(from: start) { [weak self] data, error in
            Task { @MainActor in
                guard let self, self.running, self.sessionToken == token, self.day == start else { return }
                guard let data else {
                    if error != nil { self.detail = "الحركة غير مسموحة أو غير متاحة" }
                    return
                }
                self.number = data.numberOfSteps.doubleValue
                self.value = data.numberOfSteps.stringValue
                self.label1 = data.distance.map { self.fmt($0.doubleValue / 1000, 2) + " كم" } ?? "المسافة —"
                self.label2 = data.floorsAscended.map { $0.stringValue + " طابق" } ?? "الطوابق —"
                self.detail = "خطوات اليوم"
                self.lastSampleAt = data.endDate
                self.append(self.number, cap: 1)
                self.onMeasurement?()
            }
        }
    }

    private func unavailable(_ reason: String = "الحساس غير متاح") {
        stop()
        detail = reason
    }

    func stop() {
        guard running else { return }
        running = false
        sessionToken = UUID()
        motion.stopDeviceMotionUpdates()
        motion.stopMagnetometerUpdates()
        if id == .barometer { altimeter.stopRelativeAltitudeUpdates() }
        if id == .steps { pedometer.stopUpdates() }
        if id == .bluetooth {
            backgroundScan=false;isWideBackgroundScan=false
            central?.stopScan()
            central = nil
            seen = [:]; devices = []
        }
        if id == .lidar { arSession.pause() }
        value = "—"; number = 0; label1 = ""; label2 = ""; history = []; lastSampleAt = nil
        rawHistory = []; axes = []; strongestRSSI = nil; signals = []
        detail = "متوقف"
    }

    func tick() {
        guard running else { return }
        switch id {
        case .force, .vibration:
            guard samples > 0 else { return }
            let rms = sqrt(energy / Double(samples))
            if id == .vibration { number = rms }
            value = fmt(number, 2)
            lastSampleAt = Date()
            detail = id == .force ? "تسارع خطي · جي" : "اهتزاز · جي"
            if id == .vibration {
                label1 = "الأعلى " + fmt(peak, 2)
                label2 = "نافذة ثانية"
            }
            append(number, cap: id == .force ? 2 : 0.5)
            energy = 0; samples = 0
        case .magnetic:
            if let sample = motion.magnetometerData,abs(ProcessInfo.processInfo.systemUptime-sample.timestamp)<3 {
                let field = sample.magneticField
                lastSampleAt = Date()
                number = sqrt(field.x*field.x + field.y*field.y + field.z*field.z)
                axes = [field.x, field.y, field.z]
                value = fmt(number)
                label1 = "س " + fmt(field.x)
                label2 = "ص " + fmt(field.y) + " · ع " + fmt(field.z)
                detail = "ميكروتسلا"
                append(number, cap: 80)
            }
        case .barometer:
            if hasReading && number > 0 { append(number, cap: 1100) }
        case .thermal:
            let level: Int
            switch ProcessInfo.processInfo.thermalState {
            case .nominal: level = 0; value = "طبيعية"; tintOverride = "green"
            case .fair: level = 1; value = "دافئة"; tintOverride = "orange"
            case .serious: level = 2; value = "مرتفعة"; tintOverride = "red"
            case .critical: level = 3; value = "حرجة"; tintOverride = "red"
            @unknown default: value = "غير معروفة"; return
            }
            number = Double(level)
            lastSampleAt = Date()
            detail = "الحالة الحرارية للنظام"
            label1 = "المستوى \(level + 1) من 4"
            label2 = level >= 2 ? "خفّف الاستخدام" : "مراقبة النظام"
        case .bluetooth:
            guard central?.state == .poweredOn,central?.isScanning == true else { return }
            let now = Date()
            if !backgroundScan { lastSampleAt = now }
            seen = seen.filter { now.timeIntervalSince($0.value.date) < (backgroundScan ? 90 : 15) }
            if backgroundScan { lastSampleAt = seen.values.map(\.date).max() }
            let nearby = seen.values.sorted { $0.rssi > $1.rssi }
            number = Double(nearby.count)
            value = "\(nearby.count)"
            detail = backgroundScan ? (isWideBackgroundScan ? "فحص BLE موسّع" : "فحص BLE محدود") : "أجهزة تبث بالقرب منك"
            strongestRSSI = nearby.first?.rssi
            label1 = nearby.first.map { "\($0.rssi) dBm" } ?? "لا إشارات"
            label2 = "أقوى إشارة"
            history = nearby.prefix(8).map { min(max(Double($0.rssi + 105) / 70, 0.04), 1) }
            devices = nearby.prefix(30).map { "\($0.name) · \($0.rssi) dBm" }
            signals = seen.sorted { $0.value.rssi > $1.value.rssi }.prefix(30).map {
                SignalReading(id: $0.key, name: $0.value.name, rssi: $0.value.rssi, family: $0.value.family, icon: $0.value.icon)
            }
        case .steps:
            if day != Calendar.current.startOfDay(for: Date()) { startSteps() }
        case .lidar:
            guard let frame = arSession.currentFrame,
                  abs(ProcessInfo.processInfo.systemUptime - frame.timestamp) < 3,
                  let depth = frame.sceneDepth?.depthMap else {
                if Date().timeIntervalSince(lastDepth) > 3 { value = "—"; detail = "بانتظار العمق" }
                return
            }
            CVPixelBufferLockBaseAddress(depth, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(depth, .readOnly) }
            guard CVPixelBufferGetPixelFormatType(depth) == kCVPixelFormatType_DepthFloat32,
                  let ptr = CVPixelBufferGetBaseAddress(depth) else { return }
            let width = CVPixelBufferGetWidth(depth)
            let height = CVPixelBufferGetHeight(depth)
            let stride = CVPixelBufferGetBytesPerRow(depth) / MemoryLayout<Float32>.stride
            guard width > 4, height > 4 else { return }
            let values = ptr.assumingMemoryBound(to: Float32.self)
            var points: [Float32] = []
            for y in (height/2-2)...(height/2+2) {
                for x in (width/2-2)...(width/2+2) {
                    let v = values[y*stride+x]
                    if v.isFinite && v > 0 && v <= 8 { points.append(v) }
                }
            }
            guard !points.isEmpty else { value = "—"; detail = "لا يوجد قياس صالح"; return }
            points.sort()
            number = Double(points[points.count/2])
            lastDepth = Date()
            lastSampleAt = lastDepth
            value = fmt(number, 2)
            detail = "عمق منتصف الصورة · متر"
            label1 = "قياس تقريبي"
            label2 = "الكاميرا نشطة"
            append(number, cap: 5)
        default: break
        }
    }

    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        Task { @MainActor in
            guard self.running, self.central === central else { return }
            switch state {
            case .poweredOn:
                self.detail = "جارٍ البحث"
                self.configureScan(central)
            case .poweredOff: self.detail = "البلوتوث مغلق"
            case .unauthorized: self.detail = "البلوتوث غير مسموح"
            case .unsupported: self.detail = "البلوتوث غير مدعوم"
            default: self.detail = "بانتظار البلوتوث"
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                                    advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let identifier = peripheral.identifier
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? "جهاز غير مسمّى"
        let signal = RSSI.intValue
        guard signal < 0 && signal >= -127 else { return }
        let manufacturer = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data
        let code = manufacturer.flatMap { bytes -> Int? in
            guard bytes.count >= 2 else { return nil }
            return Int(bytes[bytes.startIndex]) | (Int(bytes[bytes.index(after: bytes.startIndex)]) << 8)
        }
        let guess = SignalReading.classify(name: name, company: code)
        Task { @MainActor in
            guard self.running, self.central === central else { return }
            let previous = self.seen[identifier]
            let smoothed = previous.map { Int((Double($0.rssi) * 0.55 + Double(signal) * 0.45).rounded()) } ?? signal
            self.seen[identifier] = (name, smoothed, Date(), guess.family, guess.icon)
            self.tick()
            self.onMeasurement?()
        }
    }

    var island: AlphaAttributes.ContentState {
        var st = id.state(value: value, detail: detail, since: since)
        st.label1 = label1; st.label2 = label2
        st.number = number; st.series = history
        if id == .bluetooth {
            st.number2 = Double(strongestRSSI ?? 0)
            st.label2 = signals.first.map { $0.family } ?? "لا إشارات"
        }
        if id == .steps { st.progress = min(max(number / 6000, 0), 1) }
        if id == .magnetic || id == .force || id == .vibration {
            let scale = max(id == .magnetic ? 1 : 0.05, axes.map { abs($0) }.max() ?? 1)
            st.series2 = axes.map { 0.5 + 0.5 * min(max($0 / scale, -1), 1) }
        }
        if let tintOverride { st.tint = tintOverride }
        return st
    }
}

struct SignalReading: Identifiable {
    let id: UUID
    let name: String
    let rssi: Int
    let family: String
    let icon: String
    static func classify(name: String, company: Int?) -> (family: String, icon: String) {
        let n = name.lowercased()
        if n.contains("airpods") { return ("سماعات Apple محتملة", "airpodspro") }
        if n.contains("iphone") { return ("آيفون محتمل", "iphone") }
        if n.contains("ipad") { return ("آيباد محتمل", "ipad") }
        if n.contains("macbook") || n.contains("mac mini") { return ("حاسوب Mac محتمل", "laptopcomputer") }
        if n.contains("galaxy") || n.contains("pixel") || n.contains("android") || n.contains("xiaomi") { return ("أندرويد محتمل", "smartphone") }
        if n.contains("laptop") || n.contains("desktop") || n.contains("thinkpad") { return ("حاسوب محتمل", "laptopcomputer") }
        if n.contains("watch") { return ("ساعة محتملة", "applewatch") }
        if n.contains("headphone") || n.contains("buds") || n.contains("speaker") { return ("جهاز صوت محتمل", "headphones") }
        if company == 0x004C { return ("إعلان Apple محتمل", "apple.logo") }
        if company == 0x0075 { return ("إعلان Samsung محتمل", "antenna.radiowaves.left.and.right") }
        return ("نوع غير معروف", "questionmark.circle")
    }
}

struct SensorCameraView: UIViewRepresentable {
    let session: ARSession
    func makeUIView(context: Context) -> ARSCNView {
        let v = ARSCNView(frame: .zero)
        v.session = session
        return v
    }
    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}

struct SensorScreen: View {
    @ObservedObject var tool: SensorTool
    @EnvironmentObject private var hub: Hub
    @Environment(\.scenePhase) private var phase
    @State private var firstRadarReading:UUID? = nil
    @State private var radarAnnounced=false

    var body: some View {
        let state = tool.island
        let guide = SensorGuide.read(state)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if tool.id == .lidar && tool.running {
                    SensorCameraView(session: tool.arSession)
                        .frame(height: 230)
                        .overlay {
                            Image(systemName: "plus.viewfinder")
                                .font(.system(size: 45, weight: .light))
                                .foregroundStyle(.white)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                }
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Label(tool.id.title, systemImage: state.symbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Tint.color(state.tint))
                        Spacer()
                        Label(tool.hasReading ? "مباشر" : (tool.running ? "بانتظار القياس" : "متوقف"), systemImage: "circle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(tool.hasReading ? .green : .gray)
                    }
                    if tool.id == .bluetooth {
                        AlphaRadarGlassHero(state:state,valid:tool.hasReading,running:tool.running)
                        Text("قوة الإشارة فقط، لا اتجاه أو موقع جغرافي.").font(.caption2).foregroundStyle(.secondary)
                        AlphaScanPanel(running:tool.running,valid:tool.hasReading,detail:tool.detail,since:state.since,sampledAt:tool.lastSampleAt)
                    } else if NativePrimary.kinds.contains(state.kind) {
                        AlphaScanPanel(running:tool.running,valid:tool.hasReading,detail:tool.detail,since:state.since,sampledAt:tool.lastSampleAt)
                        NativeHero(state:state,valid:tool.hasReading)
                    } else {
                        AlphaScanPanel(running:tool.running,valid:tool.hasReading,detail:tool.detail,since:state.since,sampledAt:tool.lastSampleAt)
                        SensorInstrument(state:state,compact:false).alphaReveal()
                    }
                    if tool.id == .steps {
                        Text("هدف العرض: 6000 خطوة").font(.caption).foregroundStyle(.secondary)
                    }
                    if !tool.rawHistory.isEmpty {
                        HStack {
                            Text("أدنى / أعلى قراءة")
                            Spacer()
                            Text(tool.historyRange).monospacedDigit()
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(18)
                .alphaPanel(Tint.color(state.tint))
                DisclosureGroup("كيف تفهم القياس؟") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: guide.symbol)
                            .font(.system(size: 23, weight: .semibold))
                            .foregroundStyle(guide.color)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("ماذا تعني القراءة؟").font(.caption).foregroundStyle(.secondary)
                            Text(guide.title).font(.title3.weight(.bold)).foregroundStyle(guide.color)
                        }
                        Spacer(minLength: 0)
                    }
                    Text(guide.message)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                    Divider().overlay(Color.white.opacity(0.08))
                    Text("كيف تقرأ المقياس").font(.subheadline.weight(.semibold))
                    ForEach(guide.bands, id: \.name) { band in
                        HStack(alignment: .firstTextBaseline, spacing: 9) {
                            Circle().fill(band.color).frame(width: 8, height: 8)
                            Text(band.name).font(.caption.weight(.semibold))
                            Spacer(minLength: 6)
                            Text(band.range).font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    Text(guide.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top,12)
                }
                .padding(16)
                .alphaPanel(guide.color)
                if tool.id == .magnetic || tool.id == .force || tool.id == .vibration, tool.axes.count == 3 {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("محاور الهاتف").font(.headline)
                        ForEach(0..<3) { i in
                            let colors: [Color] = [.pink, .cyan, .purple]
                            let names = ["س · يمين / يسار", "ص · أعلى / أسفل", "ع · أمام / خلف"]
                            HStack {
                                Circle().fill(colors[i]).frame(width: 8, height: 8)
                                Text(names[i]).font(.caption)
                                Spacer()
                                Text(tool.axes[i], format: .number.precision(.fractionLength(2)))
                                    .font(.subheadline.monospacedDigit())
                            }
                        }
                    }
                    .padding(16)
                    .alphaPanel(.purple)
                }
                if tool.id == .bluetooth && !tool.signals.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("الإشارات القريبة").font(.headline)
                        Text("النوع تخمين من الاسم أو رمز الشركة المعلن، وليس تعريفًا مؤكدًا للنظام.").font(.caption2).foregroundStyle(.secondary)
                        ForEach(tool.signals) { signal in
                            let strength = SignalGuide.strength(signal.rssi)
                            HStack(spacing: 10) {
                                Image(systemName: signal.icon)
                                    .foregroundStyle(strength.color)
                                    .frame(width: 34, height: 34)
                                    .background(strength.color.opacity(0.13), in: RoundedRectangle(cornerRadius: 10))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(signal.name).font(.subheadline.weight(.medium)).lineLimit(1)
                                    Text(signal.family).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    Text(strength.title).font(.caption2).foregroundStyle(strength.color)
                                }
                                Spacer(minLength: 0)
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("\(signal.rssi) dBm").font(.caption.monospacedDigit())
                                        .environment(\.layoutDirection, .leftToRight)
                                    HStack(spacing: 2) {
                                        ForEach(0..<4) { i in
                                            RoundedRectangle(cornerRadius: 1.5)
                                                .fill(i < strength.bars ? strength.color : Color.white.opacity(0.12))
                                                .frame(width: 5, height: CGFloat(5 + i * 4))
                                        }
                                    }
                                    .frame(height: 17, alignment: .bottom)
                                    .environment(\.layoutDirection, .leftToRight)
                                }
                            }
                        }
                    }
                    .padding(16)
                    .alphaPanel(.blue)
                }
                VStack(alignment: .leading, spacing: 13) {
                    Button {
                        tool.running ? hub.finish(tool.id) : hub.begin(tool.id)
                    } label: {
                        Label(tool.running ? "إيقاف القياس" : "بدء القياس", systemImage: tool.running ? "stop.fill" : "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(13)
                            .foregroundStyle(tool.running ? Color.red : Color.white)
                            .background((tool.running ? Color.red : Tint.color(state.tint)).opacity(0.18), in: RoundedRectangle(cornerRadius: 13))
                    }
                    .buttonStyle(.plain)
                    IslandToggle(id: tool.id)
                        .tint(Tint.color(state.tint))
                    Text(tool.explanation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .alphaPanel(Tint.color(state.tint))
            }
            .padding(16)
        }
        .background(AlphaBackdrop(accent: Tint.color(state.tint)))
        .alphaConfirmationCard(trigger:firstRadarReading,enabled:firstRadarReading != nil && tool.id == .bluetooth,title:"بدأت قراءة الرادار",subtitle:"وصلت إشارة بلوتوث فعلية",symbol:"antenna.radiowaves.left.and.right",tint:.cyan)
        .onChange(of:tool.running) { _,running in if !running { radarAnnounced=false } }
        .onChange(of:tool.hasReading && !tool.signals.isEmpty) { _,valid in
            if tool.id == .bluetooth && valid && tool.running && !radarAnnounced { radarAnnounced=true;firstRadarReading=UUID() }
        }
        .navigationTitle(tool.id.title)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            if tool.id == .lidar || hub.islandTool != tool.id { tool.stop() }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .background && tool.id == .lidar { tool.stop() }
        }
    }
}


private struct AlphaRadarGlassHero:View {
    let state:AlphaAttributes.ContentState
    let valid:Bool
    let running:Bool
    var body:some View {
        HStack(spacing:14) {
            AlphaSignalRadar(values:valid ? state.series : [],small:false)
                .frame(width:132,height:132)
                .accessibilityHidden(true)
            VStack(alignment:.leading,spacing:8) {
                Text(valid ? state.value : "—")
                    .font(.system(size:42,weight:.semibold).monospacedDigit())
                    .contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.55)
                Text("أجهزة تبث بالقرب منك").font(.caption).foregroundStyle(.secondary)
                Divider().overlay(Color.white.opacity(0.08))
                Text(valid && !state.label1.isEmpty ? state.label1 : "—")
                    .font(.system(size:19,weight:.semibold).monospacedDigit()).foregroundStyle(.cyan)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text("أقوى إشارة").font(.caption2).foregroundStyle(.secondary)
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.padding(.vertical,6)
    }
}
