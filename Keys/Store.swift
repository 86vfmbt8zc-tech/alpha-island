import Foundation

/// التطبيقات المحمّلة جانبيًا تفقد App Groups بعد إعادة التوقيع، فالمفتاح يدخل عبر الحقل نفسه،
/// ويُحفظ في ذاكرة الامتداد الخاصة (تبقى بين الجلسات).
enum Store {
    private static let d = UserDefaults.standard
    private static let kTeach = "lawha.teaching", kTongue = "lawha.tongue"

    static func read() -> Teaching {
        guard let data = d.data(forKey: kTeach), let t = try? JSONDecoder().decode(Teaching.self, from: data) else { return Teaching() }
        return t
    }
    static func save(_ t: Teaching) {
        if let data = try? JSONEncoder().encode(t) { d.set(data, forKey: kTeach) }
    }
    static func tongue() -> Tongue { Tongue(rawValue: d.string(forKey: kTongue) ?? "") ?? .german }
    static func setTongue(_ t: Tongue) { d.set(t.rawValue, forKey: kTongue) }
}
