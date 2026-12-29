import CoreText
import UIKit

/// An app in the design from before iOS 26, as many still are: the system places keyboards differently there.
/// Only for the tests; it is not part of the IPA.
@main
final class OldHost: UIResponder, UIApplicationDelegate {
    func application(_ a: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: s.role)
        c.delegateClass = OldScene.self
        return c
    }
}

/// iOS 27 no longer starts an app without scenes.
final class OldScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let c = UIViewController()
        c.view.backgroundColor = .systemBackground
        let t = UITextView(frame: CGRect(x: 16, y: 120, width: 400, height: 200))
        t.font = .systemFont(ofSize: 20)
        t.backgroundColor = .secondarySystemBackground
        t.accessibilityIdentifier = "old"
        c.view.addSubview(t)
        // A sign-in, where the keyboard offers what the owner has given and what was copied.
        // The last one does not say what it is for, like many on the web.
        for (i, f) in ([("mail", UITextContentType.emailAddress), ("code", .oneTimeCode), ("name", .name), ("first", .givenName), ("free", nil)] as [(String, UITextContentType?)]).enumerated() {
            let x = UITextField(frame: CGRect(x: 16, y: 330 + i * 42, width: 400, height: 36))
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
        window = UIWindow(windowScene: scene)
        window?.rootViewController = c
        window?.makeKeyAndVisible()
        t.becomeFirstResponder()
    }
}
