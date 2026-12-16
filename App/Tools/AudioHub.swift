import AVFoundation
import Foundation

/// Owns the microphone engine and the siren.
/// The microphone is used only by explicitly enabled sound tools.
@MainActor
final class AudioHub: ObservableObject {
    static let shared = AudioHub()

    @Published private(set) var decibels: Double = 0
    @Published private(set) var isListening = false
    @Published private(set) var micDenied = false
    @Published private(set) var lastSampleAt: Date?
    @Published private(set) var audioFailed = false
    var hasFreshSample: Bool { isListening && engine.isRunning && lastSampleAt.map { Date().timeIntervalSince($0) < 3 } == true }

    let analysis = AlphaAudioAnalysis()
    private let engine = AVAudioEngine()
    private var siren: AVAudioPlayer?
    private var users = Set<String>()

    /// Only actual audio measurement tools register here.
    func acquire(_ user: String) {
        users.insert(user)
        guard !isListening else { return }
        micDenied = false; audioFailed = false; lastSampleAt = nil
        AVAudioApplication.requestRecordPermission { granted in
            Task { @MainActor in
                guard granted else { self.micDenied = true; return }
                self.micDenied = false
                if !self.users.isEmpty { self.startEngine() }
            }
        }
    }

    func release(_ user: String) {
        users.remove(user)
        if users.isEmpty { stopEngine() }
    }

    private func configureSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .mixWithOthers, .allowBluetooth])
        try session.setActive(true)
    }

    private func startEngine() {
        guard !isListening else { return }
        do {
            try configureSession()
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else { audioFailed = true; return }
            input.removeTap(onBus: 0)
            let analysis = self.analysis
            input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, time in
                analysis.process(buffer, position: time.sampleTime)
                guard let channel = buffer.floatChannelData?[0] else { return }
                let count = Int(buffer.frameLength)
                guard count > 0 else { return }
                var sum: Float = 0
                for i in 0..<count { sum += channel[i] * channel[i] }
                let rms = sqrt(sum / Float(count))
                // dBFS → rough dB SPL. iPhone mics clip near 0 dBFS ≈ 100-110 dB SPL.
                let db = Double(max(0, min(130, 20 * log10(max(rms, 1e-7)) + 100)))
                Task { @MainActor in
                    guard self.isListening, !self.users.isEmpty else { return }
                    self.decibels = self.lastSampleAt == nil ? db : self.decibels * 0.7 + db * 0.3
                    self.lastSampleAt = Date()
                }
            }
            try engine.start()
            isListening = true
            audioFailed = false
        } catch {
            engine.inputNode.removeTap(onBus: 0)
            isListening = false
            audioFailed = true
        }
    }

    private func stopEngine() {
        if isListening { engine.inputNode.removeTap(onBus:0); engine.stop() }
        isListening = false
        decibels = 0
        lastSampleAt = nil
        if siren?.isPlaying != true { try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation) }
    }

    // MARK: Siren

    func playSiren() {
        try? configureSession()
        if siren == nil {
            siren = try? AVAudioPlayer(data: Self.makeSirenWAV())
            siren?.numberOfLoops = -1
        }
        siren?.volume = 1
        siren?.play()
    }

    func stopSiren() {
        siren?.stop()
        siren?.currentTime = 0
        if users.isEmpty { try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation) }
    }

    /// A one-second rising/falling tone, generated in memory as 16-bit PCM WAV.
    private static func makeSirenWAV() -> Data {
        let rate = 44_100
        var pcm = Data(capacity: rate * 2)
        var phase = 0.0
        for i in 0..<rate {
            let t = Double(i) / Double(rate)
            let freq = 900 + 700 * sin(2 * .pi * t)
            phase += 2 * .pi * freq / Double(rate)
            var value = Int16(sin(phase) * 30_000).littleEndian
            withUnsafeBytes(of: &value) { pcm.append(contentsOf: $0) }
        }
        var wav = Data()
        func append<T>(_ value: T) { var v = value; withUnsafeBytes(of: &v) { wav.append(contentsOf: $0) } }
        wav.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36 + pcm.count).littleEndian)
        wav.append(contentsOf: Array("WAVEfmt ".utf8))
        append(UInt32(16).littleEndian)
        append(UInt16(1).littleEndian)
        append(UInt16(1).littleEndian)
        append(UInt32(rate).littleEndian)
        append(UInt32(rate * 2).littleEndian)
        append(UInt16(2).littleEndian)
        append(UInt16(16).littleEndian)
        wav.append(contentsOf: Array("data".utf8))
        append(UInt32(pcm.count).littleEndian)
        wav.append(pcm)
        return wav
    }
}
