import AVFoundation

/// Says a text aloud in the language it is written in.
@MainActor
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    private let voice = AVSpeechSynthesizer()
    private var started = false
    private var turn = 0
    private(set) var isOn = false
    var onFail: (() -> Void)?

    override init() {
        super.init()
        voice.delegate = self
    }

    func say(_ text: String, _ code: String) {
        stop()
        isOn = true
        started = false
        let mine = turn
        // The phone may take a moment to give the loudspeaker away; the keys must not wait for it.
        Self.line.async {
            let s = AVAudioSession.sharedInstance()
            try? s.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
            try? s.setActive(true)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard self.turn == mine else { return }
                    let u = AVSpeechUtterance(string: text)
                    u.voice = AVSpeechSynthesisVoice(language: code)
                    u.rate = 0.47
                    self.voice.speak(u)
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.turn == mine, !self.started else { return }
                self.stop()
                self.onFail?()
            }
        }
    }

    func stop() {
        turn += 1
        isOn = false
        if voice.isSpeaking { voice.stopSpeaking(at: .immediate) }
    }

    private static let line = DispatchQueue(label: "lawha.speaker", qos: .userInitiated)

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didStart u: AVSpeechUtterance) {
        #if DEBUG
        NSLog("lawha speaks «%@» %@", u.speechString, u.voice?.language ?? "no voice")
        #endif
        Task { @MainActor in self.started = true }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in
            self.isOn = false
            Self.line.async { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        }
    }
}
