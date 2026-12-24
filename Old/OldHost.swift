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
        t.becomeFirstResponder()
        return true
    }
}
