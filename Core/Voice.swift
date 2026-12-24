import AVFoundation
import SwiftUI

/// Reads aloud in the language of the words.
@MainActor @Observable
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = Speaker()
    private let voice = AVSpeechSynthesizer()
    private(set) var saying: String?

    private override init() {
        super.init()
        voice.delegate = self
    }

    func toggle(_ text: String, _ code: String) {
        let same = saying == text
        voice.stopSpeaking(at: .immediate)
        saying = nil
        guard !same else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: code) ?? AVSpeechSynthesisVoice(language: String(code.prefix(2)))
        u.rate = 0.47
        saying = text
        voice.speak(u)
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        let text = u.speechString
        Task { @MainActor in if self.saying == text { self.saying = nil } }
    }
}

/// Records speech as a small WAV file. Only the app itself may do this; its extensions get no microphone.
@MainActor @Observable
final class Recorder {
    private(set) var isOn = false
    private(set) var level: Float = 0
    private var recorder: AVAudioRecorder?
    private var meter: Timer?
    private let file = URL.temporaryDirectory.appendingPathComponent("said.wav")

    /// False when the person has not allowed the microphone.
    func start() async -> Bool {
        guard await AVAudioApplication.requestRecordPermission() else { return false }
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try? s.setActive(true)
        guard let r = try? AVAudioRecorder(url: file, settings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16_000, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16,
        ]) else { return false }
        r.isMeteringEnabled = true
        guard r.record(forDuration: 120) else { return false }
        recorder = r
        isOn = true
        meter = .scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let r = self.recorder else { return }
                r.updateMeters()
                self.level = max(0, min(1, (r.averagePower(forChannel: 0) + 50) / 45))
            }
        }
        return true
    }

    /// What was said, or nil when it was too short to be anything.
    func stop() -> Data? {
        meter?.invalidate()
        let long = (recorder?.currentTime ?? 0) > 0.4
        recorder?.stop()
        recorder = nil
        isOn = false
        level = 0
        return long ? try? Data(contentsOf: file) : nil
    }
}
