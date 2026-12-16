import Foundation
import SwiftUI
import CoreLocation
import CoreMotion
import MapKit
import NearbyInteraction
import ARKit
import AVFoundation
import Vision
import Darwin

struct AlphaTripPoint: Codable, Identifiable {
    var id = UUID()
    let latitude: Double
    let longitude: Double
    let altitude: Double?
    let speed: Double?
    let date: Date
    var coordinate: CLLocationCoordinate2D { .init(latitude:latitude,longitude:longitude) }
}
struct AlphaTripRecord: Codable {
    let points: [AlphaTripPoint]
    let meters: Double
    let topSpeed: Double
    let start: Date
    let end: Date
}

@MainActor
final class AdvancedTool: NSObject, ObservableObject, IslandTool, CLLocationManagerDelegate, NISessionDelegate {
    let id: ToolID
    @Published private(set) var running = false
    @Published private(set) var lastSampleAt: Date?
    @Published private(set) var testFinished = false
    var hasReading: Bool {
        if id == .internetPro && testFinished { return value != "—" || label2.contains("Mbps") }
        guard running,value != "—",let date = lastSampleAt else { return false }
        let ttl: TimeInterval = id == .trip || id == .navigation ? 30 : (id == .internetPro ? 60 : 6)
        return Date().timeIntervalSince(date)<ttl
    }
    @Published private(set) var value = "—"
    @Published private(set) var detail = "متوقف"
    @Published private(set) var label1 = ""
    @Published private(set) var label2 = ""
    @Published private(set) var number: Double = 0
    @Published private(set) var number2: Double = 0
    @Published private(set) var progress: Double?
    @Published private(set) var series: [Double] = []
    @Published private(set) var points: [AlphaTripPoint] = []
    @Published private(set) var route: MKRoute?
    @Published private(set) var destination: MKMapItem?
    @Published private(set) var position: CLLocationCoordinate2D?
    @Published private(set) var cameraOn = false
    @Published private(set) var tokenText = ""
    @Published private(set) var recognizedText: [String] = []
    @Published private(set) var lastTrip: AlphaTripRecord?
    @Published private(set) var classifications: [String] = []
    private var since = Date()
    private var sessionID = UUID()
    private let motion = CMMotionManager()
    private lazy var location = CLLocationManager()
    lazy var cameraSession = ARSession()
    private var nearby: NISession?
    private var lastLocation: CLLocation?
    private var lastRecordedLocation: CLLocation?
    private var lastHeadingAt: Date?
    private var latestHeading: Double?
    private var tripMeters = 0.0
    private var topSpeed = 0.0
    private var lastVision = Date.distantPast
    private var visionBusy = false
    private var previousCPU: (clock: clock_t, time: TimeInterval)?
    private var networkTask: Task<Void,Never>?
    private var routeTask: Task<Void,Never>?
    private var lastNearby = Date.distantPast
    private var cameraRequest = UUID()

    init(id: ToolID) {
        self.id = id
        super.init()
        if id == .trip, let data = UserDefaults.standard.data(forKey: "alpha.lastTrip") {
            lastTrip = try? JSONDecoder().decode(AlphaTripRecord.self, from: data)
        }
    }

    var canAutoStart: Bool { id == .horizon || id == .systemMonitor }
    var explanation: String {
        switch id {
        case .soundAI: return "تصنيف الصوت محليًا بنموذج Apple. النسبة هي ثقة النموذج وليست تأكيدًا. لا يحفظ التسجيلات."
        case .spectrum: return "يعرض الطاقة النسبية في 12 ترددًا من 80 إلى 12000 هرتز. ليس مقياس شدة صوت معايرًا."
        case .navigation: return "مسار مشي من خرائط Apple، وسهم كاميرا تقريبي باتجاه الوجهة المباشر. السهم ليس توجيه انعطافات أو مسارًا مثبتًا على الأرض. استخدم خرائط Apple للملاحة التفصيلية."
        case .vision: return "يحلل المشهد ويقرأ النصوص في مقدمة التطبيق محليًا. لا يتعرف على هوية الأشخاص ولا يحفظ الصور. التصنيفات احتمالية."
        case .uwb: return "يحتاج جهازَي Apple متوافقين، وتشغيل الأداة على الجهازين وتبادل رمزي الجلسة. لا يكتشف AirTag أو أجهزة عشوائية. التوقيع والأذونات قد تمنع تشغيله."
        case .systemMonitor: return "الذاكرة الإجمالية للجهاز، المساحة المتاحة للتطبيق، وعدد الأنوية المنطقية. استخدام المعالج يخص عملية هذا التطبيق فقط وليس النظام كله."
        case .horizon: return "ميل الهاتف من حساس الجاذبية. ثبّت الهاتف عموديًا أو أفقيًا حسب الاستخدام. لا يصلح كجهاز ملاحة للطيران."
        case .internetPro: return "اختبار يدوي يرسل خمسة طلبات HTTPS إلى Apple وينزّل 1 MB من Cloudflare. الزمن ليس ICMP ping، والسرعة عينة تنزيل، لا قياس لخط الإنترنت بأكمله."
        case .trip: return "يسجل مسار GPS والمسافة والسرعة القصوى ويحفظ آخر رحلة على الهاتف. يبدأ بإذنك، ويستمر في الخلفية عند سماح iOS. لا يرسل المسار إلى خادم."
        default: return ""
        }
    }

    func start() {
        guard !running else { return }
        sessionID = UUID(); since = Date()
        running = true; value = "—"; detail = "بانتظار القراءة"
        lastSampleAt = nil; testFinished = false
        label1 = ""; label2 = ""; number = 0; number2 = 0; progress = nil; series = []
        switch id {
        case .soundAI, .spectrum:
            AudioHub.shared.analysis.enable(spectrum:id == .spectrum,active:true)
            AudioHub.shared.acquire(id.rawValue)
        case .horizon:
            guard motion.isDeviceMotionAvailable else { unavailable("الحساس غير متاح"); return }
            motion.deviceMotionUpdateInterval = 0.1
            motion.startDeviceMotionUpdates()
        case .systemMonitor:
            previousCPU = nil; tick()
        case .internetPro:
            runInternetTest()
        case .trip:
            points = []; tripMeters = 0; topSpeed = 0; lastLocation = nil; lastRecordedLocation = nil
            startLocation()
        case .navigation:
            lastLocation = nil; latestHeading = nil; lastHeadingAt = nil; destination = nil; route = nil
            startLocation()
        case .vision:
            recognizedText = []; classifications = []; lastVision = .distantPast
            startCamera()
        case .uwb:
            guard NISession.isSupported else { unavailable("الجهاز لا يدعم UWB"); return }
            let session = NISession()
            session.delegate = self
            nearby = session
            lastNearby = .distantPast
            tokenText = ""
            refreshToken()
            detail = "تبادل رمز الجلسة مع الجهاز الآخر"
        default: unavailable("غير متاح")
        }
    }

    private func unavailable(_ reason:String) {
        running = false
        detail = reason
        value = "—"
    }

    func stop() {
        guard running || cameraOn || nearby != nil else { return }
        if id == .trip, !points.isEmpty {
            let record = AlphaTripRecord(points:points,meters:tripMeters,topSpeed:topSpeed,start:since,end:Date())
            lastTrip = record
            if let data = try? JSONEncoder().encode(record) { UserDefaults.standard.set(data,forKey:"alpha.lastTrip") }
        }
        running = false; sessionID = UUID()
        if id == .soundAI || id == .spectrum {
            AudioHub.shared.analysis.enable(spectrum:id == .spectrum,active:false)
            AudioHub.shared.release(id.rawValue)
        }
        if id == .horizon { motion.stopDeviceMotionUpdates() }
        if id == .trip || id == .navigation {
            location.stopUpdatingLocation(); location.stopUpdatingHeading()
            location.allowsBackgroundLocationUpdates = false
        }
        networkTask?.cancel(); networkTask = nil
        routeTask?.cancel(); routeTask = nil
        if id == .vision || id == .navigation { stopCamera() }
        if id == .uwb {
            nearby?.invalidate(); nearby = nil; tokenText = ""
        }
        value = "—"; detail = "متوقف"; label1 = ""; label2 = ""; progress = nil; series = []; lastSampleAt = nil
        number = 0; number2 = 0
    }

    func tick() {
        guard running else { return }
        switch id {
        case .soundAI:
            let snapshot = AudioHub.shared.analysis.read()
            if AudioHub.shared.micDenied || AudioHub.shared.audioFailed { value = "—"; detail = AudioHub.shared.micDenied ? "الميكروفون غير مسموح" : "تعذّر تشغيل الميكروفون"; return }
            if snapshot.error { value="—";detail = "تعذّر تحليل الصوت"; return }
            guard let sound = snapshot.sound, Date().timeIntervalSince(snapshot.soundDate) < 5 else {
                value = "—"; detail = "جارٍ الاستماع"; return
            }
            lastSampleAt = snapshot.soundDate
            value = AlphaAudioAnalysis.arabic(sound)
            number = snapshot.confidence
            progress = min(max(number,0),1)
            label1 = "ثقة \(Int(number*100))%"
            label2 = sound
            detail = number < 0.5 ? "تصنيف غير مؤكد" : "تصنيف محلي"
        case .spectrum:
            let snapshot = AudioHub.shared.analysis.read()
            if AudioHub.shared.micDenied || AudioHub.shared.audioFailed { value = "—"; detail = AudioHub.shared.micDenied ? "الميكروفون غير مسموح" : "تعذّر تشغيل الميكروفون"; return }
            guard Date().timeIntervalSince(snapshot.spectrumDate) < 3 else {
                value = "—"; detail = "بانتظار الصوت"; series = []; return
            }
            lastSampleAt = snapshot.spectrumDate
            series = snapshot.bands
            value = snapshot.dominant.map { "\(Int($0))" } ?? "هادئ"
            detail = snapshot.dominant == nil ? "لا تردد واضح" : "أقوى تردد مرصود · هرتز"
            label1 = "80–12000 هرتز"; label2 = "طاقة نسبية"
        case .horizon:
            guard let sample = motion.deviceMotion,abs(ProcessInfo.processInfo.systemUptime-sample.timestamp)<3 else { value = "—"; return }
            let g = sample.gravity
            lastSampleAt = Date()
            // Portrait display axes: roll follows the x/y plane; pitch tracks screen inclination.
            let roll = atan2(g.x,-g.y)*180 / .pi
            let pitch = atan2(g.z,hypot(g.x,g.y))*180 / .pi
            number = roll; number2 = pitch
            value = String(format:"%.1f°",roll)
            label1 = String(format:"الميل %.1f°",pitch)
            label2 = "محاور الهاتف"
            detail = hypot(g.x,g.y) < 0.15 ? "الهاتف أفقي، اتجاه الدوران غير ثابت" : (abs(roll) < 1 ? "مستقيم تقريبًا" : "ميل جانبي")
            if hypot(g.x,g.y) < 0.15 { value = "—" }
        case .systemMonitor:
            updateSystem()
        case .trip:
            guard let fix=lastLocation,Date().timeIntervalSince(fix.timestamp)<30 else { value = "—"; detail = "بانتظار GPS"; return }
            lastSampleAt = fix.timestamp
            value = String(format:"%.2f كم",tripMeters/1000)
            detail = "تسجيل الرحلة"
            label1 = String(format:"الأعلى %.0f كم/س",topSpeed)
            label2 = "\(points.count) نقطة"
        case .navigation:
            updateNavigation()
        case .vision:
            analyzeVision()
        case .uwb:
            refreshToken()
            if Date().timeIntervalSince(lastNearby)>4, value != "—" {
                value = "—"; number = 0; number2 = 0; label2 = "الاتجاه غير متاح"; detail = "بانتظار الجهاز"
            }
        default: break
        }
    }

    private func updateSystem() {
        let process = ProcessInfo.processInfo
        let now = process.systemUptime
        let c = clock()
        if let prev = previousCPU,now > prev.time,c >= 0,prev.clock >= 0,c >= prev.clock {
            let cpu = 100 * (Double(c-prev.clock)/Double(CLOCKS_PER_SEC)) / (now-prev.time)
            if cpu.isFinite {
                number = max(0,cpu); value = String(format:"%.1f%%",number)
                lastSampleAt = Date()
                series.append(min(number/100,1)); if series.count>24 { series.removeFirst() }
            }
        }
        previousCPU = (c,now)
        detail = "معالج التطبيق فقط"
        label1 = String(format:"ذاكرة الجهاز %.1f GB",Double(process.physicalMemory)/1_000_000_000)
        let url = URL(fileURLWithPath:NSHomeDirectory())
        if let vals = try? url.resourceValues(forKeys:[.volumeAvailableCapacityForImportantUsageKey]),
           let capacity = vals.volumeAvailableCapacityForImportantUsage {
            label2 = String(format:"متاح %.1f GB",Double(capacity)/1_000_000_000)
        } else { label2 = "التخزين غير متاح" }
    }

    func clearTrip() {
        guard !running else { return }
        lastTrip = nil; points = []
        UserDefaults.standard.removeObject(forKey: "alpha.lastTrip")
    }

    var onMeasurement:(()->Void)?
    var backgroundAllowed = false {
        didSet {
            if running && (id == .trip || id == .navigation) && (location.authorizationStatus == .authorizedAlways || location.authorizationStatus == .authorizedWhenInUse) {
                location.allowsBackgroundLocationUpdates = backgroundAllowed
                location.showsBackgroundLocationIndicator = backgroundAllowed
            }
        }
    }
    private func startLocation() {
        location.delegate = self
        location.activityType = .otherNavigation
        location.desiredAccuracy = kCLLocationAccuracyBest
        location.distanceFilter = id == .trip ? 5 : 2
        location.pausesLocationUpdatesAutomatically = false
        applyLocationAuthorization()
    }
    private func applyLocationAuthorization() {
        guard running, id == .trip || id == .navigation else { return }
        switch location.authorizationStatus {
        case .notDetermined: location.requestWhenInUseAuthorization()
        case .authorizedAlways,.authorizedWhenInUse:
            location.allowsBackgroundLocationUpdates = backgroundAllowed
            location.showsBackgroundLocationIndicator = backgroundAllowed
            location.startUpdatingLocation()
            if id == .navigation, CLLocationManager.headingAvailable() { location.startUpdatingHeading() }
            detail = "بانتظار GPS"
        case .denied,.restricted: detail = "الموقع غير مسموح"
        @unknown default: detail = "الموقع غير متاح"
        }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager:CLLocationManager) {
        Task { @MainActor in self.applyLocationAuthorization() }
    }
    nonisolated func locationManager(_ manager:CLLocationManager,didUpdateLocations locations:[CLLocation]) {
        Task { @MainActor in
            guard self.running else { return }
            for fix in locations {
                guard fix.horizontalAccuracy >= 0, fix.horizontalAccuracy <= 50,
                      abs(fix.timestamp.timeIntervalSinceNow) < 30 else { continue }
                if let previous = self.lastLocation,fix.timestamp <= previous.timestamp { continue }
                self.position = fix.coordinate
                if self.id == .trip {
                    if let previous = self.lastRecordedLocation {
                        let elapsed = fix.timestamp.timeIntervalSince(previous.timestamp)
                        let distance = fix.distance(from:previous)
                        guard elapsed > 0 else { continue }
                        // Ignore very large jumps and stationary jitter, never invent a route segment.
                        if distance > 300 && distance/elapsed > 75 { continue }
                        if distance < 4 { self.lastLocation = fix; continue }
                        self.tripMeters += distance
                    }
                    if fix.speed >= 0 {
                        self.topSpeed = max(self.topSpeed,fix.speed*3.6)
                        self.series.append(min(fix.speed*3.6/160,1))
                        if self.series.count>24 { self.series.removeFirst() }
                    }
                    self.points.append(AlphaTripPoint(latitude:fix.coordinate.latitude,longitude:fix.coordinate.longitude,altitude:fix.verticalAccuracy>=0 ? fix.altitude : nil,speed:fix.speed>=0 ? fix.speed*3.6 : nil,date:fix.timestamp))
                    if self.points.count > 12000 { self.points.removeFirst() }
                    self.lastRecordedLocation = fix
                }
                self.lastLocation = fix
            }
            self.tick()
            self.onMeasurement?()
        }
    }
    nonisolated func locationManager(_ manager:CLLocationManager,didUpdateHeading heading:CLHeading) {
        let h = heading.trueHeading
        let date=heading.timestamp
        let valid = heading.headingAccuracy >= 0 && h.isFinite && h >= 0 && abs(date.timeIntervalSinceNow)<8
        Task { @MainActor in if self.running && valid { self.latestHeading = h; self.lastHeadingAt = date } }
    }
    nonisolated func locationManager(_ manager:CLLocationManager,didFailWithError error:Error) {
        Task { @MainActor in if self.running { self.detail = "تعذّر تحديد الموقع مؤقتًا" } }
    }
    func findRoute(_ query:String) {
        guard running, id == .navigation, !query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
              let source = lastLocation else { detail = "ابدأ القياس وانتظر GPS ثم اكتب وجهة"; return }
        routeTask?.cancel()
        let token = sessionID
        routeTask = Task { [weak self] in
            guard let self else { return }
            self.detail = "جارٍ البحث عن مسار"
            do {
                let search = MKLocalSearch.Request()
                search.naturalLanguageQuery = query
                search.region = MKCoordinateRegion(center:source.coordinate,latitudinalMeters:40000,longitudinalMeters:40000)
                let response = try await MKLocalSearch(request:search).start()
                guard let dest = response.mapItems.first else { self.detail = "لا توجد نتيجة"; return }
                let request = MKDirections.Request()
                request.source = MKMapItem(placemark:MKPlacemark(coordinate:source.coordinate))
                request.destination = dest
                request.transportType = .walking
                let directions = try await MKDirections(request:request).calculate()
                guard !Task.isCancelled, self.running, self.sessionID == token else { return }
                self.destination = dest; self.route = directions.routes.first
                self.updateNavigation()
            } catch {
                if !Task.isCancelled && self.sessionID == token { self.detail = "تعذّر إيجاد مسار، جرّب اسمًا أوضح" }
            }
        }
    }
    private func updateNavigation() {
        guard let dest = destination, let fix = lastLocation,
              Date().timeIntervalSince(fix.timestamp)<30 else {
            value="—";label2="الاتجاه غير متاح";return
        }
        let c = dest.placemark.coordinate
        let target = CLLocation(latitude:c.latitude,longitude:c.longitude)
        let meters = fix.distance(from:target)
        number = meters
        lastSampleAt = fix.timestamp
        value = meters >= 1000 ? String(format:"%.1f كم",meters/1000) : String(format:"%.0f م",meters)
        detail = "مسافة مباشرة إلى الوجهة"
        label1 = dest.name ?? "الوجهة"
        label2 = "الاتجاه غير متاح"
        if let h = latestHeading,let date=lastHeadingAt,Date().timeIntervalSince(date)<8 {
            let a = fix.coordinate.latitude * .pi / 180
            let b = c.latitude * .pi / 180
            let delta = (c.longitude-fix.coordinate.longitude)*Double.pi/180
            let bearing = atan2(sin(delta)*cos(b),cos(a)*sin(b)-sin(a)*cos(b)*cos(delta))*180 / .pi
            number2 = (bearing-h).truncatingRemainder(dividingBy:360)
            label2 = "اتجاه مباشر"
        }
    }
    func openAppleMaps() {
        destination?.openInMaps(launchOptions:[MKLaunchOptionsDirectionsModeKey:MKLaunchOptionsDirectionsModeWalking])
    }

    func startCamera() {
        guard running, id == .vision || id == .navigation, !cameraOn else { return }
        guard ARWorldTrackingConfiguration.isSupported else { detail = "الكاميرا المعززة غير مدعومة"; return }
        let token = sessionID
        cameraRequest = UUID()
        let cameraToken = cameraRequest
        switch AVCaptureDevice.authorizationStatus(for:.video) {
        case .authorized: activateCamera()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for:.video) { [weak self] allowed in
                Task { @MainActor in
                    guard let self,self.running,self.sessionID == token,self.cameraRequest == cameraToken else { return }
                    if allowed { self.activateCamera() } else { self.detail = "الكاميرا غير مسموحة" }
                }
            }
        default: detail = "الكاميرا غير مسموحة"
        }
    }
    private func activateCamera() {
        let config = ARWorldTrackingConfiguration()
        cameraSession.run(config,options:[.resetTracking,.removeExistingAnchors])
        cameraOn = true
        if id == .vision { detail = "جارٍ تحليل المشهد" }
    }
    func stopCamera() {
        cameraRequest = UUID()
        if cameraOn { cameraSession.pause() }
        cameraOn = false
    }
    private func analyzeVision() {
        guard cameraOn,!visionBusy,Date().timeIntervalSince(lastVision)>1.5,
              let frame = cameraSession.currentFrame,
              abs(ProcessInfo.processInfo.systemUptime-frame.timestamp)<3 else { return }
        visionBusy = true; lastVision = Date()
        let pixel = frame.capturedImage
        let token = sessionID
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            let classify = VNClassifyImageRequest()
            let ocr = VNRecognizeTextRequest()
            ocr.recognitionLevel = .fast
            ocr.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cvPixelBuffer:pixel,orientation:.right,options:[:])
            do {
                try handler.perform([classify,ocr])
                let candidates = (classify.results ?? []).prefix(4).map { ($0.identifier,Double($0.confidence)) }
                let text = (ocr.results ?? []).prefix(8).compactMap { $0.topCandidates(1).first?.string }
                Task { @MainActor in
                    guard let self else { return }
                    self.visionBusy = false
                    guard self.running,self.cameraOn,self.sessionID == token else { return }
                    self.recognizedText = text
                    self.classifications = candidates.map { "\($0.0) · \(Int($0.1*100))%" }
                    if let top = candidates.first {
                        self.lastSampleAt = Date()
                        self.value = "\(Int(top.1*100))%"
                        self.detail = "ثقة تصنيف المشهد"
                        self.label1 = String(top.0.prefix(65))
                        self.label2 = "نصوص \(text.count)"
                        self.progress = top.1
                    } else { self.value = "—"; self.detail = "لا تصنيف واضح" }
                }
            } catch {
                Task { @MainActor in
                    guard let self else { return }
                    self.visionBusy = false
                    if self.running && self.sessionID == token { self.detail = "تعذّر تحليل الإطار" }
                }
            }
        }
    }

    private func refreshToken() {
        guard tokenText.isEmpty,let token = nearby?.discoveryToken,
              let data = try? NSKeyedArchiver.archivedData(withRootObject:token,requiringSecureCoding:true) else { return }
        tokenText = data.base64EncodedString()
    }
    func connectPeer(_ text:String) {
        guard running,id == .uwb,let session = nearby,
              text.count<16000,text != tokenText,
              let data = Data(base64Encoded:text.trimmingCharacters(in:.whitespacesAndNewlines)),
              let peer = try? NSKeyedUnarchiver.unarchivedObject(ofClass:NIDiscoveryToken.self,from:data) else {
            detail = "رمز غير صالح أو رمز الجهاز نفسه"; return
        }
        session.run(NINearbyPeerConfiguration(peerToken:peer))
        lastNearby = .distantPast; detail = "بانتظار الجهاز المتوافق"
    }
    nonisolated func session(_ session:NISession,didUpdate nearbyObjects:[NINearbyObject]) {
        guard let object = nearbyObjects.first else { return }
        let distance = object.distance.map { Double($0) }
        let direction = object.direction
        Task { @MainActor in
            guard self.running,self.nearby === session else { return }
            self.lastNearby = Date()
            self.lastSampleAt = self.lastNearby
            self.value = distance.map { String(format:"%.2f م",$0) } ?? "—"
            self.number = distance ?? 0
            self.detail = distance == nil ? "بانتظار المسافة" : "قياس UWB مباشر"
            if let dir = direction,dir.x.isFinite,dir.z.isFinite {
                self.number2 = atan2(Double(dir.x),-Double(dir.z))*180 / .pi
                self.label2 = "اتجاه الجهاز"
            } else { self.label2 = "الاتجاه غير متاح"; self.number2 = 0 }
        }
    }
    nonisolated func session(_ session:NISession,didInvalidateWith error:Error) {
        Task { @MainActor in
            guard self.nearby === session else { return }
            self.nearby = nil; self.running = false; self.tokenText = ""; self.value = "—"
            self.detail = "جلسة UWB غير متاحة أو انتهت"
        }
    }
    nonisolated func sessionWasSuspended(_ session:NISession) {
        Task { @MainActor in if self.nearby === session { self.value = "—"; self.label2 = "الاتجاه غير متاح"; self.detail = "الجلسة معلّقة" } }
    }
    nonisolated func sessionSuspensionEnded(_ session:NISession) {
        Task { @MainActor in if self.nearby === session { self.detail = "أعد إدخال رمز الجهاز الآخر" } }
    }
    nonisolated func session(_ session:NISession,didRemove nearbyObjects:[NINearbyObject],reason:NINearbyObject.RemovalReason) {
        Task { @MainActor in if self.nearby === session { self.value = "—"; self.label2 = "الاتجاه غير متاح"; self.detail = "انقطع الاتصال بالجهاز" } }
    }

    private func runInternetTest() {
        let token = sessionID
        networkTask = Task { [weak self] in
            guard let self else { return }
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 8
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            let session = URLSession(configuration:config)
            defer { session.invalidateAndCancel() }
            var times:[Double] = []
            var failures = 0
            for i in 0..<5 {
                guard !Task.isCancelled,self.running,self.sessionID == token else { return }
                self.detail = "اختبار الاستجابة \(i+1)/5"
                let start = ProcessInfo.processInfo.systemUptime
                do {
                    let url = URL(string:"https://www.apple.com/library/test/success.html")!
                    let (_,response) = try await session.data(from:url)
                    guard (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) == true else { failures += 1; continue }
                    times.append((ProcessInfo.processInfo.systemUptime-start)*1000)
                } catch { failures += 1 }
            }
            guard !Task.isCancelled,self.sessionID == token else { return }
            if !times.isEmpty {
                let mean = times.reduce(0,+)/Double(times.count)
                let jitter = times.count>1 ? zip(times.dropFirst(),times).map { abs($0.0-$0.1) }.reduce(0,+)/Double(times.count-1) : 0
                self.value = String(format:"%.0f ms",mean)
                self.lastSampleAt = Date()
                self.label1 = times.count>1 ? String(format:"تذبذب %.0f ms",jitter) : "تذبذب —"
                self.number = mean
                self.series = times.map { min(max($0/1000,0),1) }
            }
            self.detail = "اختبار تنزيل 1 MB"
            do {
                let start = ProcessInfo.processInfo.systemUptime
                let url = URL(string:"https://speed.cloudflare.com/__down?bytes=1000000")!
                let (data,response) = try await session.data(from:url)
                guard !Task.isCancelled,self.sessionID == token else { return }
                let elapsed = ProcessInfo.processInfo.systemUptime-start
                if elapsed>0, data.count>=900000,(response as? HTTPURLResponse)?.statusCode == 200 {
                    let speed = Double(data.count)*8/elapsed/1_000_000
                    self.label2 = String(format:"تنزيل %.1f Mbps",speed)
                    self.lastSampleAt = Date()
                    self.progress = min(speed/100,1)
                } else { self.label2 = "التنزيل غير متاح" }
            } catch {
                if self.sessionID == token { self.label2 = "التنزيل غير متاح" }
            }
            guard !Task.isCancelled,self.sessionID == token else { return }
            self.detail = times.isEmpty ? "لم تنجح طلبات الاستجابة" : "اكتمل الاختبار · فشل \(failures)/5"
            self.testFinished = true
            self.running = false
        }
    }

    var island: AlphaAttributes.ContentState {
        var st = id.state(value:value,detail:detail,since:since,progress:progress)
        st.label1 = label1; st.label2 = label2; st.number = number; st.number2 = number2; st.series = series
        return st
    }
}
