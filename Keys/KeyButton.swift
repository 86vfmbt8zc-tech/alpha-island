import UIKit

/// مفتاح واحد — يرسم نفسه كآبل: زاوية 5، ظل تحت، يومض بالذهبي كي يُضغط.
final class KeyButton: UIControl {
    let cap: Cap
    private let title = UILabel()
    private let icon = UIImageView()
    private var special = false
    var tapped: ((Cap) -> Void)?
    var repeats = false
    private var timer: Timer?

    init(_ cap: Cap, text: String? = nil, symbol: String? = nil, special: Bool = false, big: Bool = false) {
        self.cap = cap
        self.special = special
        super.init(frame: .zero)
        layer.cornerRadius = 5
        layer.cornerCurve = .continuous
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.35
        layer.shadowRadius = 0
        layer.shadowOffset = CGSize(width: 0, height: 1)
        title.textAlignment = .center
        title.textColor = Palette.ink
        title.font = .systemFont(ofSize: big ? 18 : 25, weight: .regular)
        title.text = text
        title.isUserInteractionEnabled = false
        icon.tintColor = Palette.ink
        icon.contentMode = .center
        if let symbol { icon.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)) }
        for v in [title, icon] { v.frame = bounds; v.autoresizingMask = [.flexibleWidth, .flexibleHeight]; addSubview(v) }
        recolor(down: false)
        addTarget(self, action: #selector(down), for: .touchDown)
        addTarget(self, action: #selector(up), for: [.touchUpInside, .touchUpOutside, .touchCancel])
    }
    required init?(coder: NSCoder) { fatalError() }

    func setText(_ s: String) { title.text = s }

    private func recolor(down: Bool) {
        if down {
            backgroundColor = special ? Palette.specialDown : Palette.keyDown
            layer.shadowOpacity = 0
        } else {
            backgroundColor = special ? Palette.special : Palette.key
            layer.shadowOpacity = 0.35
        }
    }

    @objc private func down() {
        recolor(down: true)
        UIView.animate(withDuration: 0.03) { self.title.textColor = Palette.gold; self.icon.tintColor = Palette.gold }
        tapped?(cap)
        if repeats {
            timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.tapped?(self.cap)
            }
        }
    }
    @objc private func up() {
        timer?.invalidate(); timer = nil
        recolor(down: false)
        UIView.animate(withDuration: 0.12) { self.title.textColor = Palette.ink; self.icon.tintColor = Palette.ink }
    }
}
