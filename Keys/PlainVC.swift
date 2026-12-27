import UIKit

/// Lab only: a keyboard with nothing in it, to see whether iOS leaves that one behind as well.
@objc(PlainVC)
final class PlainVC: UIInputViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let h = view.heightAnchor.constraint(equalToConstant: 320)
        h.priority = .init(999)
        h.isActive = true
        for i in 0..<40 {
            let l = UILabel(frame: CGRect(x: 8 + (i % 10) * 43, y: 60 + (i / 10) * 60, width: 36, height: 44))
            l.backgroundColor = .systemBlue
            view.addSubview(l)
        }
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
    }

    @objc private func tap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: view)
        if p.x > 385, p.y > 160 { return textDocumentProxy.deleteBackward() }
        // The places of م and ن on the real one.
        textDocumentProxy.insertText(p.x > 318 ? "م" : "ن")
        var r = URLRequest(url: URL(string: "http://127.0.0.1:8099/life")!)
        r.httpMethod = "POST"
        r.httpBody = Data("typed".utf8)
        URLSession.shared.dataTask(with: r).resume()
    }
}
