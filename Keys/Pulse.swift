import Foundation

/// Takes the notes for `Health`, once a second and beside the work.
@MainActor
enum Pulse {
    private static var now = Health()
    private static var known = false
    private static var written: Health?
    private static var last: TimeInterval = 0
    private static let line = DispatchQueue(label: "lawha.pulse", qos: .utility)

    /// A keyboard has come up.
    static func up() {
        last = ProcessInfo.processInfo.systemUptime
        now.up = true
        guard !known else { return keep() }
        known = true
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        line.async {
            let old = Vault.readHealth()
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    if let old, old.version == version {
                        now.closed = old.closed + (old.up ? 1 : 0)
                        now.lastClosed = old.up ? Date() : old.lastClosed
                        now.most = max(now.most, old.most)
                        now.least = [now.least, old.least].compactMap { $0 }.min()
                        (now.stalls, now.worst) = (now.stalls + old.stalls, max(now.worst, old.worst))
                    }
                    now.version = version
                    now.feel = Feel.shared.state
                    keep()
                }
            }
        }
    }

    static func down() {
        now.up = false
        now.feel = Feel.shared.state
        keep()
    }

    /// Called every second by a timer on the main thread: when it comes late, the thread was held up.
    /// Says whether little memory is left.
    static func tick() -> Bool {
        let t = ProcessInfo.processInfo.systemUptime, late = t - last - 1
        last = t
        // Much later means that the phone slept, not that the keyboard did.
        if late > 0.35, late < 20 { (now.stalls, now.worst) = (now.stalls + 1, max(now.worst, late)) }
        now.most = max(now.most, Health.used)
        now.feel = Feel.shared.state
        let left = Health.left
        if let left { now.least = min(now.least ?? left, left) }
        if let w = written, now.feel != w.feel || now.most - w.most > 2 || now.stalls != w.stalls || (w.least ?? 999) - (now.least ?? 999) > 2 { keep() }
        #if DEBUG
        NSLog("lawha memory %.1f MB, left %.1f, late %.2f", Health.used, left ?? -1, late)
        #endif
        return left.map { $0 < 14 } ?? false
    }

    private static func keep() {
        let h = now
        written = h
        line.async { Vault.write(h) }
    }
}
