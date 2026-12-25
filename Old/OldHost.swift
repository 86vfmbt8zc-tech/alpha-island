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
        // A sign-in, where the keyboard offers what the owner has given and what was copied.
        for (i, f) in [("mail", UITextContentType.emailAddress), ("code", .oneTimeCode), ("name", .name)].enumerated() {
            let x = UITextField(frame: CGRect(x: 16, y: 340 + i * 56, width: 400, height: 44))
            x.borderStyle = .roundedRect
            x.placeholder = f.0
            x.accessibilityIdentifier = f.0
            x.textContentType = f.1
            c.view.addSubview(x)
        }
        let hide = UIButton(type: .system, primaryAction: UIAction(title: "hide") { _ in c.view.endEditing(true) })
        hide.frame = CGRect(x: 16, y: 70, width: 100, height: 40)
        hide.accessibilityIdentifier = "hide"
        c.view.addSubview(hide)
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = c
        window?.makeKeyAndVisible()
        t.becomeFirstResponder()
        return true
    }
}
