import UIKit

/// A page that has colours of the look and can change them where it stands.
protocol Dressed: UIView { func dress() }

/// The whole keyboard: the strip, and under it Apple's keys or the emoji page.
final class KeyboardView: UIView {
    #if DEBUG
    deinit { NSLog("lawha memory: its view goes") }
    #endif

    private let ground = Ground()
    let strip = StripView()
    let keys = KeysView()
    /// What covers the keys: the emoji page, or the wallet the owner hands over.
    private(set) var page: UIView?

    /// Everything the keys ask for, except what this view settles itself.
    var act: ((Act) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(ground)
        addSubview(strip)
        addSubview(keys)
        ground.dress()
        tone()
        keys.onClick = { cap, down in
            if Clicker.shared.isOn { Clicker.shared.play(cap, down: down) } else if down { UIDevice.current.playInputClick() }
        }
        keys.act = { [weak self] a in
            if a == .emoji { self?.showEmoji() } else { self?.act?(a) }
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Puts on the look that has been chosen.
    func recolour() {
        ground.dress()
        keys.recolour()
        strip.recolour()
        tone()
        (page as? Dressed)?.dress()
    }

    private func tone() {
        for v in [strip, page] as [UIView?] { v?.overrideUserInterfaceStyle = Palette.skin?.style ?? .unspecified }
    }

    private func showEmoji() {
        let e = EmojiView(script: keys.script)
        e.onPick = { [weak self] in self?.act?(.insert($0)) }
        e.onDelete = { [weak self] in self?.act?(.delete) }
        e.onLetters = { [weak self] in self?.cover(with: nil) }
        cover(with: e)
    }

    /// Puts a page in the place of the keys, or brings the letters back. A page is thrown away when it goes: a keyboard has little memory.
    func cover(with view: UIView?) {
        page?.removeFromSuperview()
        page = view
        keys.isHidden = view != nil
        tone()
        if let view { addSubview(view) } else { keys.show(.letters) }
        setNeedsLayout()
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: Metrics.total(window?.bounds.width ?? 440))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        strip.frame = CGRect(x: 0, y: Metrics.air, width: bounds.width, height: Metrics.strip)
        let rest = CGRect(x: 0, y: strip.frame.maxY, width: bounds.width, height: bounds.height - strip.frame.maxY)
        keys.frame = rest
        page?.frame = rest
        ground.frame = bounds
        ground.page = page == nil ? nil : rest.minY + 3
    }
}
