import Foundation

/// Reads charging data straight from iOS's power manager (IOKit) at runtime.
/// These are private APIs: fine for a sideloaded app, not allowed on the App Store.
/// Every call is optional, so the app falls back to estimates if iOS blocks them.
struct PowerReading {
    var level: Int?            // 1% precision
    var isCharging: Bool?
    var minutesToFull: Int?    // iOS's own estimate
    var adapterWatts: Int?     // what the charger negotiated, e.g. 20
    var adapterName: String?
}

enum PowerSource {
    private typealias CopyInfo = @convention(c) () -> Unmanaged<CFTypeRef>?
    private typealias CopyList = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    private typealias GetDescription = @convention(c) (CFTypeRef, CFTypeRef) -> Unmanaged<CFDictionary>?
    private typealias CopyAdapter = @convention(c) () -> Unmanaged<CFDictionary>?

    private static let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW)

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let pointer = dlsym(handle, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    static func read() -> PowerReading {
        var reading = PowerReading()

        if let copyInfo = symbol("IOPSCopyPowerSourcesInfo", as: CopyInfo.self),
           let copyList = symbol("IOPSCopyPowerSourcesList", as: CopyList.self),
           let describe = symbol("IOPSGetPowerSourceDescription", as: GetDescription.self),
           let blob = copyInfo()?.takeRetainedValue(),
           let list = copyList(blob)?.takeRetainedValue() as? [CFTypeRef] {
            for source in list {
                guard let info = describe(blob, source)?.takeUnretainedValue() as? [String: Any] else { continue }
                if let current = info["Current Capacity"] as? Int,
                   let max = info["Max Capacity"] as? Int, max > 0 {
                    reading.level = Int((Double(current) / Double(max) * 100).rounded())
                }
                reading.isCharging = info["Is Charging"] as? Bool
                if let minutes = info["Time to Full Charge"] as? Int, minutes > 0 {
                    reading.minutesToFull = minutes
                }
            }
        }

        if let copyAdapter = symbol("IOPSCopyExternalPowerAdapterDetails", as: CopyAdapter.self),
           let adapter = copyAdapter()?.takeRetainedValue() as? [String: Any] {
            if let watts = adapter["Watts"] as? Int, watts > 0 {
                reading.adapterWatts = watts
            } else if let mA = adapter["Current"] as? Int, let mV = adapter["Voltage"] as? Int, mA > 0, mV > 0 {
                reading.adapterWatts = Int((Double(mA) * Double(mV) / 1_000_000).rounded())
            }
            reading.adapterName = (adapter["Name"] ?? adapter["Description"]) as? String
        }

        return reading
    }
}
