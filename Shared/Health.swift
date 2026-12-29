import Foundation
import os

/// How the keyboard has fared on this phone. Nobody can look over its shoulder there, so it keeps a few numbers,
/// and the app shows them when something goes wrong. Nothing of what is typed is in them.
struct Health: Codable, Equatable {
    var version = ""
    /// On screen. Still set when the next one starts, the last one was closed under the finger.
    var up = false
    var closed = 0
    var lastClosed: Date?
    /// Megabytes: used at the most, and left at the least before iOS closes it.
    var most = 0.0
    var least: Double?
    /// Seconds in which it did not answer.
    var stalls = 0
    var worst = 0.0
    /// How the keys are felt: by the engine itself, or by the ready-made taps and why.
    var feel: String?

    /// What this process holds, as iOS counts it.
    static var used: Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return ok == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }

    /// What it may still take. Nil where there is no limit, as in the simulator.
    static var left: Double? {
        let n = os_proc_available_memory()
        return n > 0 ? Double(n) / 1_048_576 : nil
    }
}
