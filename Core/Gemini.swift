import Foundation

enum AIError: Error {
    case noKey, badKey, busy, offline, empty, server(Int)

    var arabic: String {
        switch self {
        case .noKey: "ضع المفتاح أولًا"
        case .badKey: "المفتاح غير صالح"
        case .busy: "انتهى الحد المجاني، انتظر دقيقة ثم أعد المحاولة"
        case .offline: "لا يوجد اتصال بالإنترنت"
        case .empty: "لم يصل جواب، أعد المحاولة"
        case .server: "الخدمة لا تجيب الآن، أعد المحاولة"
        }
    }
}

/// One side of a conversation with the model.
struct Said {
    enum Who: String { case user, model }
    var who: Who
    var text: String
    var media: (type: String, data: Data)?
}

struct Gemini {
    var key: String

    /// Each free model has its own daily allowance, so work falls over from one to the next.
    static let quick = ["gemini-3.5-flash-lite", "gemini-3.1-flash-lite"]
    /// Pictures and papers go to the stronger model first.
    static let careful = ["gemini-3.6-flash", "gemini-3.5-flash"] + quick

    private var base: String {
        #if targetEnvironment(simulator)
        if key.hasPrefix("test") { return "http://127.0.0.1:8099/v1beta/models/" }
        #endif
        return "https://generativelanguage.googleapis.com/v1beta/models/"
    }

    func ask(_ system: String, _ talk: [Said], models: [String] = quick, json: Bool = true, timeout: TimeInterval = 45) async throws -> String {
        guard !key.isEmpty else { throw AIError.noKey }
        var body: [String: Any] = [
            "systemInstruction": ["parts": [["text": system]]],
            "contents": talk.map { s in
                var parts: [[String: Any]] = []
                if let m = s.media { parts.append(["inlineData": ["mimeType": m.type, "data": m.data.base64EncodedString()]]) }
                parts.append(["text": s.text])
                return ["role": s.who.rawValue, "parts": parts]
            },
        ]
        if json { body["generationConfig"] = ["responseMimeType": "application/json"] }
        let data = try JSONSerialization.data(withJSONObject: body)
        var last = AIError.empty
        for model in models {
            do { return try await send(data, model: model, timeout: timeout) } catch let e as AIError {
                last = e
                switch e {
                case .badKey, .offline, .noKey: throw e
                default: continue
                }
            }
        }
        throw last
    }

    private func send(_ body: Data, model: String, timeout: TimeInterval) async throws -> String {
        guard let url = URL(string: base + model + ":generateContent") else { throw AIError.server(0) }
        var r = URLRequest(url: url, timeoutInterval: timeout)
        r.httpMethod = "POST"
        r.httpBody = body
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: r) }
        catch is CancellationError { throw CancellationError() }
        catch let e as URLError where e.code == .cancelled { throw CancellationError() }
        catch let e as URLError where e.code == .timedOut { throw AIError.server(408) }
        catch { throw AIError.offline }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            let said = String(decoding: data, as: UTF8.self)
            if code == 401 || said.contains("API_KEY_INVALID") || said.contains("API key not valid") { throw AIError.badKey }
            throw code == 429 ? AIError.busy : AIError.server(code)
        }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let first = (root["candidates"] as? [[String: Any]])?.first,
              let out = (first["content"] as? [String: Any])?["parts"] as? [[String: Any]] else { throw AIError.empty }
        let text = out.filter { ($0["thought"] as? Bool) != true }.compactMap { $0["text"] as? String }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw AIError.empty }
        return text
    }
}
