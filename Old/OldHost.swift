import CoreText
import UIKit

/// An app in the design from before iOS 26, as many still are: the system places keyboards differently there.
/// Only for the tests; it is not part of the IPA.
@main
final class OldHost: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let c = UIViewController()
        c.view.backgroundColor = .systemBackground
        let t = UITextView(frame: CGRect(x: 16, y: 120, width: 400, height: 200))
        t.font = .systemFont(ofSize: 20)
        t.backgroundColor = .secondarySystemBackground
        t.accessibilityIdentifier = "old"
        c.view.addSubview(t)
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = c
        window?.makeKeyAndVisible()
        if ProcessInfo.processInfo.arguments.contains("fonts") { Probe.run(c.view) } else { t.becomeFirstResponder() }
        return true
    }
}

/// Which Arabic fonts of Apple's an app gets, there or by asking for a download.
enum Probe {
    static let names = ["GeezaPro", "GeezaPro-Bold", "AlNile", "Damascus", "Farah", "DecoTypeNaskh", "DiwanThuluth", "DiwanKufi", "DiwanMishafi", "DiwanMishafiGold",
                        "Farisi", "KufiStandardGK", "Muna", "Nadeem", "Sana", "Waseem", "AlBayan", "AlTarikh", "Baghdad", "Beirut", "NotoNastaliqUrdu", "SFArabic-Regular",
                        "SFArabicRounded-Regular", "TimesNewRomanPSMT", "ArialMT", "AlFirat", "Kailasa"]
    static func say(_ s: String) { print("LAB \(s)"); fflush(stdout) }
    static func has(_ n: String) -> Bool { (CTFontCopyPostScriptName(CTFontCreateWithName(n as CFString, 20, nil)) as String) == n }

    static func run(_ v: UIView) {
        let arabic = UIFont.familyNames.flatMap(UIFont.fontNames(forFamilyName:)).filter {
            let f = CTFontCreateWithName($0 as CFString, 20, nil)
            var c: [UniChar] = [0x0639], g: [CGGlyph] = [0]
            return CTFontGetGlyphsForCharacters(f, &c, &g, 1)
        }
        say("installed: \(arabic.sorted().joined(separator: " "))")
        let missing = names.filter { !has($0) }
        say("missing: \(missing.joined(separator: " "))")
        let wanted = missing.map { CTFontDescriptorCreateWithNameAndSize($0 as CFString, 20) } as CFArray
        CTFontDescriptorMatchFontDescriptorsWithProgressHandler(wanted, nil) { state, info in
            let i = info as NSDictionary
            if state == .didFailWithError { say("failed \(i[kCTFontDescriptorMatchingError as String] ?? "")") }
            if state == .didFinish { DispatchQueue.main.async { sheet(v) } }
            return true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { sheet(v) }
    }

    static var drawn = false
    static func sheet(_ v: UIView) {
        if drawn { return }
        drawn = true
        say("after asking: \(names.filter(has).joined(separator: " "))")
        for s in v.subviews { s.removeFromSuperview() }
        for (i, n) in names.filter(has).enumerated() {
            let l = UILabel(frame: CGRect(x: 10, y: 60 + CGFloat(i) * 33, width: 420, height: 32))
            l.font = UIFont(name: n, size: 22)
            l.textAlignment = .right
            l.text = "السلام عليكم يا أمين  \(n)"
            v.addSubview(l)
        }
        say("waiting")
    }
}
