import Foundation

// No SwiftUI or iOS dependency: this state policy is also executable in host tests.
enum IslandMode: String, Codable, Hashable {
    case live, waiting, paused, snapshot, ready, unavailable, result
    var title: String {
        switch self {
        case .live: return "مباشر"
        case .waiting: return "بانتظار القياس"
        case .paused: return "افتح التطبيق"
        case .snapshot: return "آخر قراءة"
        case .ready: return "جاهز"
        case .unavailable: return "غير متاح"
        case .result: return "نتيجة الفحص"
        }
    }
}

enum IslandPolicy {
    static let allKinds: Set<String> = [
        "charge","guardian","network","noise","compass","nfc","zapier","drive",
        "force","thermal","bluetooth","barometer","magnetic","lidar","steps","vibration",
        "soundAI","navigation","vision","uwb","systemMonitor","horizon","internetPro","spectrum","trip"
    ]
    static let backgroundKinds: Set<String> = ["drive","trip","noise","soundAI","spectrum","bluetooth","steps","navigation"]
    static func canContinue(_ kind:String,enabled:Bool)->Bool { enabled && backgroundKinds.contains(kind) }
    static let foregroundOnlyKinds: Set<String> = ["guardian","nfc","lidar","vision","uwb"]
    static let privateKinds: Set<String> = ["nfc","vision"]
    static let foregroundSnapshotKinds: Set<String> = ["bluetooth"]
    static func canFreeze(_ kind:String)->Bool { !foregroundOnlyKinds.contains(kind) || foregroundSnapshotKinds.contains(kind) }
    static func mode(kind: String, background: Bool, active: Bool, hasReading: Bool,
                     error: Bool, finished: Bool = false, backgroundEnabled:Bool = true) -> IslandMode {
        if kind == "zapier" { return .ready }
        if kind == "nfc" { return .paused }
        if error { return .unavailable }
        if finished { return hasReading ? .result : .unavailable }
        if background && !canContinue(kind,enabled:backgroundEnabled) {
            if !canFreeze(kind) { return .paused }
            return hasReading ? .snapshot : .paused
        }
        if !active { return .ready }
        return hasReading ? .live : .waiting
    }
    static func effective(_ mode: IslandMode?, stale: Bool, kind: String = "") -> IslandMode {
        guard let mode else { return .paused }
        if stale && mode == .live { return canFreeze(kind) ? .snapshot : .paused }
        if stale && mode == .waiting { return .paused }
        return mode
    }
    static func staleAfter(_ mode: IslandMode, kind: String) -> TimeInterval? {
        guard mode == .live || mode == .waiting else { return nil }
        switch kind {
        case "drive","trip","navigation": return 14
        case "bluetooth": return 18
        case "steps": return 60
        default:return 9
        }
    }
    static func capability(_ kind: String) -> String {
        if kind == "zapier" { return "أزرار تفاعلية" }
        if kind == "bluetooth" { return "فحص خلفية حسب iOS" }
        if kind == "steps" { return "تحديثات حركة حسب iOS" }
        if backgroundKinds.contains(kind) { return "خلفية اختيارية" }
        if foregroundOnlyKinds.contains(kind) { return "داخل التطبيق" }
        if kind == "internetPro" { return "نتيجة فحص" }
        return "قراءة عند فتح التطبيق"
    }
}
