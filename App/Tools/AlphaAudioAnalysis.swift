import AVFoundation
import Foundation
import SoundAnalysis

// Called by the existing microphone tap, never creates a second microphone engine.
final class AlphaAudioAnalysis: NSObject, SNResultsObserving {
    struct Snapshot {
        var bands: [Double] = []
        var dominant: Double? = nil
        var sound: String? = nil
        var confidence: Double = 0
        var error: Bool = false
        var spectrumDate = Date.distantPast
        var soundDate = Date.distantPast
    }
    static let frequencies: [Double] = [80,125,200,315,500,800,1250,2000,3150,5000,8000,12000]
    private let lock = NSLock()
    private var spectrumOn = false
    private var soundOn = false
    private var snapshot = Snapshot()
    // Analyzer is used only from the audio tap. Delegate callbacks update a locked snapshot.
    private var analyzer: SNAudioStreamAnalyzer?
    private var request: SNClassifySoundRequest?
    private var configuredRate: Double = 0
    private var configuredChannels: AVAudioChannelCount = 0
    private var lastSpectrum = Date.distantPast
    private var lastFrame: AVAudioFramePosition = -1

    func enable(spectrum: Bool, active: Bool) {
        lock.lock(); defer { lock.unlock() }
        if spectrum {
            spectrumOn = active
            if !active { snapshot.bands = []; snapshot.dominant = nil }
        } else {
            soundOn = active
            snapshot.sound = nil; snapshot.confidence = 0; snapshot.error = false
            snapshot.soundDate = .distantPast
        }
    }

    func read() -> Snapshot {
        lock.lock(); defer { lock.unlock() }
        return snapshot
    }

    func process(_ buffer: AVAudioPCMBuffer, position: AVAudioFramePosition) {
        lock.lock(); let spec = spectrumOn; let classify = soundOn; lock.unlock()
        let rate = buffer.format.sampleRate
        if classify {
            if analyzer == nil || configuredRate != rate || configuredChannels != buffer.format.channelCount || position < lastFrame {
                analyzer = nil; request = nil
                do {
                    let stream = SNAudioStreamAnalyzer(format: buffer.format)
                    let req = try SNClassifySoundRequest(classifierIdentifier: .version1)
                    try stream.add(req, withObserver: self)
                    lock.lock(); snapshot.error = false; lock.unlock()
                    request = req; analyzer = stream
                    configuredRate = rate; configuredChannels = buffer.format.channelCount
                } catch {
                    lock.lock(); snapshot.error = true; lock.unlock()
                }
            }
            if position >= 0 { analyzer?.analyze(buffer, atAudioFramePosition: position); lastFrame = position }
        } else if analyzer != nil {
            analyzer = nil; request = nil; lastFrame = -1
        }
        let now = Date()
        guard spec, now.timeIntervalSince(lastSpectrum) >= 0.18,
              let samples = buffer.floatChannelData?[0] else { return }
        let n = min(Int(buffer.frameLength), 2048)
        guard n > 16, rate > 0 else { return }
        lastSpectrum = now
        // Goertzel filters with a Hann window: relative power at selected frequencies, not calibrated SPL.
        let denominator = Double(n - 1)
        let factor = 2.0 * Double.pi / denominator
        var data = [Double]()
        data.reserveCapacity(n)
        for i in 0..<n {
            let phase = factor * Double(i)
            let window = 0.5 - 0.5 * cos(phase)
            data.append(Double(samples[i]) * window)
        }
        let powers = Self.frequencies.map { frequency -> Double in
            guard frequency < rate / 2 else { return 0 }
            let coefficient = 2 * cos(2 * .pi * frequency / rate)
            var q1 = 0.0, q2 = 0.0
            for sample in data {
                let q0 = sample + coefficient*q1 - q2
                q2 = q1; q1 = q0
            }
            let amplitude = sqrt(max(0, q1*q1 + q2*q2 - coefficient*q1*q2)) / Double(n)
            let db = 20 * log10(max(amplitude, 0.000001))
            return min(max((db + 80) / 80, 0), 1)
        }
        let maxIndex = powers.indices.max { powers[$0] < powers[$1] }
        lock.lock()
        if spectrumOn {
            snapshot.bands = powers
            snapshot.dominant = maxIndex.flatMap { powers[$0] > 0.10 ? Self.frequencies[$0] : nil }
            snapshot.spectrumDate = now
        }
        lock.unlock()
    }

    func request(_ request: SNRequest, didProduce result: SNResult) {
        guard let result = result as? SNClassificationResult, let top = result.classifications.first else { return }
        lock.lock(); defer { lock.unlock() }
        guard soundOn else { return }
        snapshot.sound = top.identifier
        snapshot.confidence = top.confidence
        snapshot.soundDate = Date()
    }
    func request(_ request: SNRequest, didFailWithError error: Error) {
        lock.lock(); snapshot.error = true; lock.unlock()
    }
    func requestDidComplete(_ request: SNRequest) {}

    static func arabic(_ name: String) -> String {
        let n = name.lowercased()
        let names: [(String,String)] = [("speech","كلام"),("conversation","محادثة"),("music","موسيقى"),("dog","كلب"),("bark","نباح"),("cat","قط"),("engine","محرك"),("vehicle","مركبة"),("car","سيارة"),("glass","زجاج"),("rain","مطر"),("wind","رياح"),("water","ماء"),("applause","تصفيق"),("laughter","ضحك"),("laugh","ضحك"),("alarm","إنذار"),("siren","صفارة"),("bird","طائر"),("door","باب"),("footstep","خطوات"),("silence","صمت"),("cough","سعال"),("keyboard","لوحة مفاتيح"),("fan","مروحة"),("breathing","تنفس"),("knock","طرق"),("cry","بكاء"),("bell","جرس")]
        return names.first { n.contains($0.0) }?.1 ?? "صوت غير مصنّف بالعربية"
    }
}
