import SwiftUI
import WebKit
import UIKit

// The WebKit document is built from vendored source and bundled in the IPA.
// No remote page, no persistent browsing data, no sensor permissions from WebKit.
struct AlphaWebSurface: UIViewRepresentable {
    let kind: String
    var data: [String:String] = [:]
    var onEvent: (String,String) -> Void = { _,_ in }

    func makeCoordinator() -> Coordinator { Coordinator(owner:self) }

    func makeUIView(context:Context) -> WKWebView {
        let config=WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically=false
        config.defaultWebpagePreferences.allowsContentJavaScript=true
        config.userContentController.add(context.coordinator,name:"alpha")
        let view=WKWebView(frame:.zero,configuration:config)
        view.navigationDelegate=context.coordinator
        view.isOpaque=false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.scrollView.isScrollEnabled = kind == "menu" || kind == "key"
        view.scrollView.bounces = view.scrollView.isScrollEnabled
        if let file=Bundle.main.url(forResource:"AlphaWebUI",withExtension:"html"),
           let html=try? String(contentsOf:file,encoding:.utf8) {
            view.loadHTMLString(html,baseURL:nil)
        } else {
            DispatchQueue.main.async { context.coordinator.owner.onEvent("failure","") }
        }
        return view
    }

    func updateUIView(_ uiView:WKWebView,context:Context) {
        context.coordinator.owner=self
        context.coordinator.send(uiView)
    }

    static func dismantleUIView(_ uiView:WKWebView,coordinator:Coordinator) {
        coordinator.active=false
        uiView.configuration.userContentController.removeScriptMessageHandler(forName:"alpha")
        uiView.navigationDelegate=nil
        uiView.stopLoading()
        uiView.evaluateJavaScript("window.alphaClear?.()")
    }

    final class Coordinator:NSObject,WKNavigationDelegate,WKScriptMessageHandler {
        var owner:AlphaWebSurface
        var active=true
        private var loaded=false
        private var lastKind=""
        private var lastData:[String:String]?
        init(owner:AlphaWebSurface) { self.owner=owner }

        func send(_ view:WKWebView) {
            guard active,loaded,lastKind != owner.kind || lastData != owner.data else { return }
            let payload:[String:Any]=["kind":owner.kind,"data":owner.data]
            guard let json=try? JSONSerialization.data(withJSONObject:payload) else { return }
            lastKind=owner.kind;lastData=owner.data
            // Base64 carries values as data, never interpolated executable text.
            let encoded=json.base64EncodedString()
            view.evaluateJavaScript("window.alphaSet(JSON.parse(new TextDecoder().decode(Uint8Array.from(atob('\(encoded)'), c => c.charCodeAt(0)))))") { [weak self] _,error in
                guard let self,self.active,error != nil else { return }
                self.owner.onEvent("failure","")
            }
        }

        func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!) {
            loaded=true;lastKind="";lastData=nil
            send(webView)
        }
        func webView(_ webView:WKWebView,didFail navigation:WKNavigation!,withError error:Error) {
            if active { owner.onEvent("failure","") }
        }
        func webView(_ webView:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error) {
            if active { owner.onEvent("failure","") }
        }
        func webViewWebContentProcessDidTerminate(_ webView:WKWebView) {
            if active { owner.onEvent("failure","") }
        }
        func webView(_ webView:WKWebView,decidePolicyFor navigationAction:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void) {
            // loadHTMLString has an about:blank document. Deny external navigation.
            let local=navigationAction.request.url?.absoluteString == "about:blank" || navigationAction.request.url == nil
            decisionHandler(local && navigationAction.navigationType == .other ? .allow : .cancel)
        }
        func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage) {
            guard active,message.name == "alpha",message.frameInfo.isMainFrame,
                  let body=message.body as? [String:Any],
                  let type=body["type"] as? String else { return }
            let value=body["value"] as? String ?? ""
            switch type {
            case "ready","failure":
                owner.onEvent(type,"")
            case "continue":
                if owner.kind == "alien" { owner.onEvent(type,"") }
            case "select":
                if owner.kind == "menu",ToolID(rawValue:value) != nil { owner.onEvent(type,value) }
            case "copy":
                guard let request=body["id"] as? NSNumber,request.intValue > 0,request.intValue < 1_000_000_000 else { return }
                let allowed=owner.kind == "key" && !value.isEmpty && value == owner.data["value"]
                    && UIApplication.shared.applicationState == .active
                if allowed {
                    UIPasteboard.general.setItems([["public.utf8-plain-text":value]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(60)])
                }
                message.webView?.evaluateJavaScript("window.alphaCopyResult(\(request.intValue),\(allowed ? "true" : "false"))")
            default: break
            }
        }
    }
}

struct AlphaAlienButton:View {
    var action:()->Void
    @Environment(\.scenePhase) private var phase
    @State private var ready=false
    @State private var failed=false
    var body:some View {
        Group {
            if phase == .active && !failed {
                ZStack {
                    AlphaWebSurface(kind:"alien") { event,_ in
                        switch event {
                        case "ready": ready=true
                        case "continue": action()
                        case "failure": failed=true;ready=false
                        default: break
                        }
                    }.frame(height:260).opacity(ready ? 1 : 0).allowsHitTesting(ready)
                        .accessibilityHidden(!ready)
                    if !ready { fallback }
                }
            } else { fallback }
        }
        .onChange(of:phase) { _,next in if next != .active { ready=false } }
    }
    private var fallback:some View {
        Button(action:action) {
            Text("متابعة").font(.headline).frame(maxWidth:.infinity).padding(.vertical,8)
        }.buttonStyle(.borderedProminent).tint(.blue)
    }
}

struct AlphaWebMenuSheet:View {
    let selected:ToolID?
    let onSelect:(ToolID)->Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var failed=false
    private var groups:[(String,[ToolID])] {
        [("القيادة والملاحة",[.drive,.navigation,.trip,.compass]),
         ("الحساسات",[.bluetooth,.magnetic,.force,.thermal,.barometer,.lidar,.steps,.vibration,.horizon]),
         ("النظام والاتصال",[.charge,.network,.systemMonitor,.internetPro,.guardian,.nfc,.zapier]),
         ("الصوت والرؤية",[.noise,.soundAI,.spectrum,.vision,.uwb])]
    }
    private var data:[String:String] {
        let items:[[String:Any]]=groups.map { group in
            ["label":group.0,"children":group.1.map { ["value":$0.rawValue,"label":$0.title] }]
        }
        let bytes=(try? JSONSerialization.data(withJSONObject:items)) ?? Data()
        return ["items":String(data:bytes,encoding:.utf8) ?? "[]","active":selected?.rawValue ?? ""]
    }
    var body:some View {
        NavigationStack {
            Group {
                if failed {
                    List {
                        ForEach(ToolID.allCases) { id in
                            Button { choose(id) } label: { Label(id.title,systemImage:id.symbol) }
                        }
                    }
                } else if phase == .active {
                    AlphaWebSurface(kind:"menu",data:data) { event,value in
                        if event == "select",let id=ToolID(rawValue:value) { choose(id) }
                        if event == "failure" { failed=true }
                    }
                } else { Color.clear }
            }
            .navigationTitle("الأدوات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.confirmationAction) { Button("تم") { dismiss() } } }
        }.preferredColorScheme(.dark)
    }
    private func choose(_ id:ToolID) {
        dismiss()
        onSelect(id)
    }
}

struct AlphaSecretSheet:View {
    let value:String
    var label="رابط الأتمتة"
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var failed=false
    var body:some View {
        NavigationStack {
            VStack(alignment:.leading,spacing:16) {
                Text("اضغط مطولًا على العين لعرض الرابط لمدة لا تتجاوز 5 ثوانٍ. النسخ محلي ومؤقت.")
                    .font(.subheadline).foregroundStyle(.secondary)
                if phase == .active {
                    if failed {
                        Text("تعذّر تحميل KeyReveal.").font(.caption).foregroundStyle(.secondary)
                        Button { UIPasteboard.general.setItems([["public.utf8-plain-text":value]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(60)]) } label: {
                            Label("نسخ الرابط",systemImage:"doc.on.doc")
                        }
                    } else {
                        AlphaWebSurface(kind:"key",data:["value":value,"label":label]) { event,_ in
                            if event == "failure" { failed=true }
                        }.frame(minHeight:155,maxHeight:340)
                    }
                }
                Spacer(minLength:0)
            }.padding(16)
            .navigationTitle(label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.confirmationAction) { Button("تم") { dismiss() } } }
        }.preferredColorScheme(.dark)
        .onChange(of:phase) { _,next in if next != .active { dismiss() } }
    }
}

// LatticeLoader follows actual sensor/test state. GridScan is explicitly decorative, not a sensor image.
struct AlphaScanPanel:View {
    let running:Bool
    let valid:Bool
    let detail:String
    let since:Date
    let sampledAt:Date?
    var finished=false
    var grid=false
    @Environment(\.scenePhase) private var phase
    @State private var failedUI=false
    @State private var completedAt:Date?
    private var error:Bool {
        !valid && (finished || ["غير مسموح","غير مدعوم","غير متاح","تعذّر","فشل","مغلق","لا يدعم"].contains { detail.contains($0) })
    }
    private var status:String { error ? "error" : valid ? "done" : "working" }
    private var active:Bool { running || finished || error }
    private var showGrid:Bool { grid && running && !error }
    private var data:[String:String] {
        let elapsed:Double? = status == "working" ? nil : completedAt.map { max(0,$0.timeIntervalSince(since)) }
        return ["status":status,"elapsed":elapsed.map { String($0) } ?? "",
                "grid":showGrid ? "1" : "0","running":running ? "1" : "0"]
    }
    var body:some View {
        Group {
            if active && phase == .active {
                VStack(spacing:6) {
                    if !failedUI {
                        AlphaWebSurface(kind:"scan",data:data) { event,_ in
                            if event == "failure" { failedUI=true }
                        }.frame(height:showGrid ? 228 : 42)
                    } else {
                        Label(status == "working" ? "جارٍ الفحص" : status == "done" ? "اكتمل القياس" : "تعذّر القياس",systemImage:status == "done" ? "checkmark.circle" : status == "error" ? "exclamationmark.circle" : "hourglass")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if showGrid && !failedUI {
                        Text("تأثير GridScan بصري فقط، لا يمثل مواقع الأجهزة أو عمق المكان.")
                            .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                }.onAppear { capture() }
            }
        }
        .onChange(of:status) { _,_ in capture() }
        .onChange(of:since) { _,_ in completedAt=nil;failedUI=false;capture() }
    }
    private func capture() {
        if status == "working" { completedAt=nil }
        else if completedAt == nil { completedAt=sampledAt ?? Date() }
    }
}
