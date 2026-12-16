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
    @Published private(set) var running = false
    @Published private(set) var value = "—"
    @Published private(set) var detail = "متوقف"
    @Published private(set) var label1 = ""
    @Published private(set) var label2 = ""
    @Published private(set) var number = 0.0
    @Published private(set) var history: [Double] = []
    @Published private(set) var since = Date()
    @Published private(set) var tintOverride: String?
    @Published private(set) var devices: [String] = []
    private let motion = CMMotionManager()
    private let altimeter = CMAltimeter()
    private let pedometer = CMPedometer()
    private var central: CBCentralManager?
    private var seen: [UUID: (name: String, rssi: Int, date: Date)] = [:]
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
        history.append(min(max(v / cap, 0), 1))
        if history.count > 30 { history.removeFirst(history.count - 30) }
    }

    var explanation: String {
        switch id {
        case .force: return "التسارع الخطي من حساس الحركة بعد إزالة الجاذبية. القيمة بوحدة جي، وليست قياسًا معتمدًا لقوة السيارة."
        case .thermal: return "حالة الحرارة التي يبلغ عنها iOS، وليست درجة حرارة المعالج بالمئوية."
        case .bluetooth: return "يعرض الأجهزة التي تبث إشارات بلوتوث منخفض الطاقة وقوة الإشارة بالديسيبل. لا يحدد الاتجاه أو المسافة ولا يتصل بالأجهزة."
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
        detail = "بانتظار القراءة"
        label1 = ""; label2 = ""; number = 0
        history = []; peak = 0; energy = 0; samples = 0; tintOverride = nil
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
                if self.id == .force {
                    self.number = g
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
                self.append(self.number, cap: max(1, self.number))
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
            central?.stopScan()
            central = nil
            seen = [:]; devices = []
        }
        if id == .lidar { arSession.pause() }
        value = "—"; number = 0; label1 = ""; label2 = ""; history = []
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
            detail = id == .force ? "تسارع خطي · جي" : "اهتزاز · جي"
            if id == .vibration {
                label1 = "الأعلى " + fmt(peak, 2)
                label2 = "نافذة ثانية"
            }
            append(number, cap: id == .force ? 2 : 0.5)
            energy = 0; samples = 0
        case .magnetic:
            if let field = motion.magnetometerData?.magneticField {
                number = sqrt(field.x*field.x + field.y*field.y + field.z*field.z)
                value = fmt(number)
                label1 = "س " + fmt(field.x)
                label2 = "ص " + fmt(field.y) + " · ع " + fmt(field.z)
                detail = "ميكروتسلا"
                append(number, cap: 150)
            }
        case .barometer:
            if number > 0 { append(number, cap: 1100) }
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
            detail = "الحالة الحرارية للنظام"
            label1 = "المستوى \(level + 1) من 4"
            label2 = level >= 2 ? "خفّف الاستخدام" : "مراقبة النظام"
        case .bluetooth:
            guard central?.state == .poweredOn else { return }
            let now = Date()
            seen = seen.filter { now.timeIntervalSince($0.value.date) < 15 }
            let nearby = seen.values.sorted { $0.rssi > $1.rssi }
            number = Double(nearby.count)
            value = "\(nearby.count)"
            detail = "أجهزة تبث بالقرب منك"
            label1 = nearby.first.map { "\($0.rssi) ديسيبل" } ?? "لا إشارات"
            label2 = "أقوى إشارة"
            history = nearby.prefix(10).map { min(max(Double($0.rssi + 100) / 70, 0), 1) }
            devices = nearby.prefix(30).map { "\($0.name) · \($0.rssi) ديسيبل" }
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
                central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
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
        Task { @MainActor in
            guard self.running, self.central === central else { return }
            self.seen[identifier] = (name, signal, Date())
        }
    }

    var island: AlphaAttributes.ContentState {
        var st = id.state(value: value, detail: detail, since: since)
        st.label1 = label1; st.label2 = label2
        st.number = number; st.series = history
        if let tintOverride { st.tint = tintOverride }
        return st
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

    var body: some View {
        List {
            if tool.id == .lidar && tool.running {
                Section {
                    SensorCameraView(session: tool.arSession)
                        .frame(height: 230)
                        .overlay {
                            Image(systemName: "plus.viewfinder")
                                .font(.system(size: 45, weight: .light))
                                .foregroundStyle(.white)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            Section {
                SensorInstrument(state: tool.island, compact: false)
                    .padding(16)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 22))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
            Section {
                Button(tool.running ? "إيقاف القياس" : "بدء القياس") {
                    if tool.running {
                        if hub.islandTool == tool.id { hub.islandTool = nil }
                        tool.stop()
                    } else { tool.start() }
                }
                .foregroundStyle(tool.running ? .red : Tint.color(tool.id.tint))
                ValueRow(title: "الحالة", value: tool.detail)
                if !tool.label1.isEmpty { Text(tool.label1) }
                if !tool.label2.isEmpty { Text(tool.label2) }
            } footer: {
                Text(tool.explanation)
            }
            if tool.id == .bluetooth && !tool.devices.isEmpty {
                Section("الإشارات القريبة") {
                    ForEach(Array(tool.devices.enumerated()), id: \.offset) { _, name in
                        Label(name, systemImage: "antenna.radiowaves.left.and.right")
                            .font(.caption)
                    }
                }
            }
            Section { IslandToggle(id: tool.id) }
        }
        .navigationTitle(tool.id.title)
        .onDisappear {
            if tool.id == .lidar || tool.id == .bluetooth || hub.islandTool != tool.id { tool.stop() }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .background && (tool.id == .lidar || tool.id == .bluetooth) { tool.stop() }
        }
    }
}
