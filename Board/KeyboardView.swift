import UIKit

/// The whole keyboard: the strip, and under it Apple's keys or the emoji page.
final class KeyboardView: UIView {
    let strip = StripView()
    let keys = KeysView()
    private var emoji: EmojiView?

    /// Everything the keys ask for, except what this view settles itself.
    var act: ((Act) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(strip)
        addSubview(keys)
        keys.act = { [weak self] a in
            if a == .emoji { self?.showEmoji(true) } else { self?.act?(a) }
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func showEmoji(_ on: Bool) {
        keys.isHidden = on
        guard on else {
            emoji?.removeFromSuperview()
            emoji = nil          // hundreds of cells; a keyboard has little memory
            return
        }
        let e = EmojiView()
        e.onPick = { [weak self] in self?.act?(.insert($0)) }
        e.onDelete = { [weak self] in self?.act?(.delete) }
        e.onLetters = { [weak self] in
            self?.keys.show(.letters)
            self?.showEmoji(false)
        }
        addSubview(e)
        emoji = e
        setNeedsLayout()
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: Metrics.total(window?.bounds.width ?? 440))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        strip.frame = CGRect(x: 0, y: 0, width: bounds.width, height: Metrics.strip)
        let rest = CGRect(x: 0, y: Metrics.strip, width: bounds.width, height: bounds.height - Metrics.strip)
        keys.frame = rest
        emoji?.frame = rest
    }
}
