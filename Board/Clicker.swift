import AudioToolbox
import UIKit

/// The keys as they sound: a small recording for each press and each release, never the same twice in a row.
/// Played as system sounds, so they follow the ringer switch, mix with music and never touch the microphone's session.
@MainActor
final class Clicker {
    static let shared = Clicker()

    private(set) var pack = "", loud = 1
    /// Nothing is heard while the microphone is open: it would hear it too.
    var isMuted: () -> Bool = { false }
    private var sounds: [String: SystemSoundID] = [:]
    private var last = 0
    private var turn = 0
    private var isLoading = false
    private var waiting: [() -> Void] = []
    private nonisolated static let line = DispatchQueue(label: "lawha.click", qos: .userInitiated)
    /// The first sound after a rest may keep whoever asks for it waiting; the keys must not be the ones who wait.
    private nonisolated static let voice = DispatchQueue(label: "lawha.click.voice", qos: .userInteractive)
    private nonisolated static let levels: [Float] = [0.22, 0.5, 1]

    var isOn: Bool { !pack.isEmpty }

    /// Brings the clips of a sound. They are ready a moment later; until then the old ones are heard.
    func load(_ pack: String, loud: Int, then: (() -> Void)? = nil) {
        if pack == self.pack, loud == self.loud, isLoading || pack.isEmpty == sounds.isEmpty {
            // On its way or here already.
            if isLoading, let then { waiting.append(then) } else { then?() }
            return
        }
        waiting = then.map { [$0] } ?? []
        isLoading = true
        (self.pack, self.loud) = (pack, loud)
        turn += 1
        let mine = turn, gain = Self.levels[min(max(0, loud), 2)]
        Self.line.async {
            let found = pack.isEmpty ? [:] : Self.read(pack, gain: gain)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    let old = self.turn == mine ? self.sounds : found
                    if self.turn == mine { self.sounds = found }
                    Self.voice.async { for s in old.values { AudioServicesDisposeSystemSoundID(s) } }
                    #if DEBUG
                    if self.turn == mine { NSLog("lawha click: %@ has %d clips", pack, found.count) }
                    #endif
                    guard self.turn == mine else { return }
                    self.isLoading = false
                    let all = self.waiting
                    self.waiting = []
                    for w in all { w() }
                }
            }
        }
    }

    /// The phone plays a system sound as loud as its file is, so the softer levels get files of their own.
    private nonisolated static func read(_ pack: String, gain: Float) -> [String: SystemSoundID] {
        let from = Skin.home.appendingPathComponent("Sounds/\(pack)")
        let to = FileManager.default.temporaryDirectory.appendingPathComponent("click", isDirectory: true)
        try? FileManager.default.createDirectory(at: to, withIntermediateDirectories: true)
        var out: [String: SystemSoundID] = [:]
        for f in (try? FileManager.default.contentsOfDirectory(at: from, includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "wav" {
            let name = f.deletingPathExtension().lastPathComponent
            var url = f
            if gain < 1, var data = try? Data(contentsOf: f), data.count > 46 {
                data.withUnsafeMutableBytes { raw in
                    // After the 44 bytes of the head: 16-bit samples.
                    for i in stride(from: 44, to: raw.count - 1, by: 2) {
                        let v = Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i, as: Int16.self))
                        raw.storeBytes(of: Int16(Float(v) * gain).littleEndian, toByteOffset: i, as: Int16.self)
                    }
                }
                url = to.appendingPathComponent("\(pack)-\(Int(gain * 100))-\(name).wav")
                guard (try? data.write(to: url, options: .atomic)) != nil else { continue }
            }
            var id: SystemSoundID = 0
            guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { continue }
            // Chosen by the owner, so it is heard whatever the phone's own keyboard clicks are set to.
            var no: UInt32 = 0
            AudioServicesSetProperty(kAudioServicesPropertyIsUISound, UInt32(MemoryLayout<SystemSoundID>.size), &id, UInt32(MemoryLayout<UInt32>.size), &no)
            out[name] = id
        }
        return out
    }

    /// A key goes down, or comes up again.
    func play(_ cap: Cap, down: Bool) {
        guard !isMuted(), !sounds.isEmpty else { return }
        let side = down ? "d" : "u"
        let own: String? = switch cap {
        case .space: "s"
        case .enter: "e"
        case .delete: "b"
        default: nil
        }
        if let own, let s = sounds[side + own] { return Self.voice.async { AudioServicesPlaySystemSound(s) } }
        let n = (0..<9).prefix { sounds["\(side)\($0)"] != nil }.count
        guard n > 0 else { return }
        if down { last = n > 1 ? (last + Int.random(in: 1..<n)) % n : 0 }
        if let s = sounds["\(side)\(last % n)"] { Self.voice.async { AudioServicesPlaySystemSound(s) } }
    }
}
