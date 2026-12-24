import UIKit
import WebKit

/// iOS refuses the microphone to a keyboard's own process, so a 1×1 web page inside the keyboard holds it:
/// WebKit records in its own process, under the permission given to the app.
/// The page is adapted from github.com/stephancill/ios-keyboard-dictation (MIT, © 2026 Stephan Cilliers).
@MainActor
final class Recorder: NSObject {
    static let limit: TimeInterval = 180

    var onLevel: ((Float) -> Void)?
    var onStarted: (() -> Void)?
    var onEnded: ((String) -> Void)?
    /// The longest recording has been reached.
    var onFull: (() -> Void)?

    /// The microphone is on or being opened.
    var isOn: Bool { recording || wantsStart }
    private var recording = false
    private var ready = false
    private var wantsStart = false
    private var pcm = Data()
    private var web: WKWebView?
    private var beat: Timer?
    /// WebKit can stay silent instead of failing; after this long without sound the attempt is over.
    private static let patience: TimeInterval = 8
    private var lastSound = Date()

    /// The page must stay inside the visible keyboard; WebKit freezes it otherwise.
    func warm(in view: UIView) {
        if web?.superview === view, web?.window != nil || !ready { return }
        cool()
        let c = WKWebViewConfiguration()
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        c.websiteDataStore = .nonPersistent()
        c.userContentController.add(Relay(self), name: "capture")
        #if targetEnvironment(simulator)
        // The build machine has no microphone; WebKit's own test tone stands in for one.
        c.preferences.setValue(true, forKey: "mockCaptureDevicesEnabled")
        #endif
        let w = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: c)
        w.uiDelegate = self
        w.navigationDelegate = self
        w.alpha = 0.01
        w.isUserInteractionEnabled = false
        w.accessibilityElementsHidden = true
        view.addSubview(w)
        view.sendSubviewToBack(w)
        web = w
        load()
    }

    private func load() { web?.loadHTMLString(Self.page, baseURL: URL(string: "https://lawha.invalid/")) }

    func cool() {
        if recording { web?.evaluateJavaScript("stopCapture(); 0") }
        end()
        web?.stopLoading()
        web?.configuration.userContentController.removeAllScriptMessageHandlers()
        web?.removeFromSuperview()
        web = nil
        ready = false
        wantsStart = false
    }

    func start(in view: UIView) {
        guard !recording else { return }
        warm(in: view)
        pcm = Data()
        lastSound = Date()
        beat?.invalidate()
        beat = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        guard ready else { wantsStart = true; return }
        recording = true
        web?.evaluateJavaScript("startCapture(); 0") { [weak self] _, e in
            guard let e else { return }
            MainActor.assumeIsolated { self?.fail(e.localizedDescription) }
        }
    }

    private func tick() {
        if Date().timeIntervalSince(lastSound) > Self.patience { return fail("silent") }
        guard recording else { return }
        web?.evaluateJavaScript("captureHeartbeat(); 0")
        if Double(pcm.count) > Self.limit * 32_000 { onFull?() }
    }

    /// Ends the recording and hands over what was heard.
    func stop() -> Data {
        web?.evaluateJavaScript("stopCapture(); 0")
        end()
        defer { pcm = Data() }
        return pcm
    }

    private func end() {
        beat?.invalidate()
        beat = nil
        recording = false
        wantsStart = false
    }

    private func fail(_ why: String) {
        guard isOn else { return }
        cool()          // the next attempt starts from a clean page
        onEnded?(why)
    }

    fileprivate func hear(_ body: Any) {
        guard let m = body as? [String: Any], let type = m["type"] as? String else { return }
        switch type {
        case "ready":
            ready = true
            if wantsStart, let v = web?.superview { wantsStart = false; start(in: v) }
        case "started": onStarted?()
        case "audio":
            guard recording, let s = m["data"] as? String, let d = Data(base64Encoded: s) else { return }
            pcm.append(d)
            lastSound = Date()
            onLevel?((m["rms"] as? NSNumber)?.floatValue ?? 0)
        case "interrupted", "failed": fail(m["reason"] as? String ?? type)
        default: break
        }
    }

    private static let page = """
    <!doctype html><html><body><script>
    const targetRate = 16000;
    const post = m => window.webkit.messageHandlers.capture.postMessage(m);
    const encode = s => {
      const b = new Uint8Array(s.buffer, 0, s.length * 2);
      let t = '';
      for (let i = 0; i < b.length; i += 0x8000) t += String.fromCharCode.apply(null, b.subarray(i, i + 0x8000));
      return btoa(t);
    };
    let last = performance.now();
    window.captureHeartbeat = () => { last = performance.now(); };
    let halt = () => {};
    window.stopCapture = () => halt();
    window.startCapture = async () => {
      let done = false, stream, ctx, src, proc, sink, dog;
      const session = navigator.audioSession;
      const was = session?.type ?? 'auto';
      const clean = () => {
        if (done) return;
        done = true;
        clearInterval(dog);
        if (proc) { proc.onaudioprocess = null; proc.disconnect(); }
        src?.disconnect(); sink?.disconnect();
        stream?.getTracks().forEach(t => t.stop());
        ctx?.close().catch(() => {});
        try { if (session) session.type = was; } catch (_) {}
      };
      const broken = reason => { if (!done) { clean(); post({ type: 'interrupted', reason }); } };
      halt = clean;
      try {
        try { if (session) session.type = 'play-and-record'; } catch (_) {}
        stream = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true } });
        if (done) { stream.getTracks().forEach(t => t.stop()); return; }
        stream.getAudioTracks()[0].onended = () => broken('track-ended');
        ctx = new AudioContext({ latencyHint: 'interactive' });
        await ctx.resume();
        proc = ctx.createScriptProcessor(2048, 1, 1);
        sink = ctx.createGain(); sink.gain.value = 0;
        proc.connect(sink); sink.connect(ctx.destination);
        src = ctx.createMediaStreamSource(stream); src.connect(proc);
        ctx.onstatechange = () => { if (ctx.state !== 'running') broken('context-' + ctx.state); };
        if (session) session.onstatechange = () => { if (session.state === 'interrupted') broken('audio-session-interrupted'); };
        last = performance.now();
        dog = setInterval(() => { if (performance.now() - last > 3000) broken('keyboard-gone'); }, 500);
        const step = ctx.sampleRate / targetRate;
        let pos = 0, sum = 0, n = 0;
        proc.onaudioprocess = e => {
          const input = e.inputBuffer.getChannelData(0);
          const out = new Int16Array(Math.ceil(input.length / step) + 1);
          let k = 0, energy = 0;
          for (const x of input) {
            energy += x * x; sum += x; n += 1; pos += 1;
            if (pos >= step) { pos -= step; out[k++] = Math.max(-1, Math.min(1, sum / n)) * 32767; sum = 0; n = 0; }
          }
          if (k > 0) post({ type: 'audio', data: encode(out.subarray(0, k)), rms: Math.sqrt(energy / input.length) });
        };
        post({ type: 'started' });
      } catch (e) {
        if (done) return;
        clean();
        post({ type: 'failed', reason: e.name + ': ' + e.message });
      }
    };
    post({ type: 'ready' });
    </script></body></html>
    """
}

extension Recorder: WKUIDelegate, WKNavigationDelegate {
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(type == .microphone ? .grant : .deny)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        ready = false
        fail("web-process-gone")
        load()
    }
}

/// Keeps the web view from holding the recorder alive.
private final class Relay: NSObject, WKScriptMessageHandler {
    weak var target: Recorder?
    init(_ t: Recorder) { target = t }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        MainActor.assumeIsolated { target?.hear(m.body) }
    }
}
