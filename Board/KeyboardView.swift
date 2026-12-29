import CoreText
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
    /// What the keys do when they are pressed, besides sinking.
    let motion = Motion()
    private let sky = UIView(), sand = Sand()
    private var loupe: Loupe?
    /// What covers the keys: the emoji page, or the wallet the owner hands over.
    private(set) var page: UIView?

    /// Everything the keys ask for, except what this view settles itself.
    var act: ((Act) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(ground)
        addSubview(strip)
        addSubview(keys)
        sky.isUserInteractionEnabled = false
        sky.isAccessibilityElement = false
        addSubview(sky)
        ground.layer.addSublayer(motion.under)
        keys.mid.layer.addSublayer(motion.mid)
        keys.glint.addSublayer(motion.glint)
        sky.layer.addSublayer(motion.over)
        sky.addSubview(sand)
        (motion.keys, motion.board) = (keys, self)
        ground.dress()
        tone()
        keys.onClick = { cap, down in
            if Clicker.shared.isOn { Clicker.shared.play(cap, down: down) } else if down { UIDevice.current.playInputClick() }
        }
        keys.act = { [weak self] a in
            // The light of the space bar would shine on through the empty keys.
            if a == .grab { self?.motion.rest() }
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
        lightUp()
    }

    /// Light or dark, whatever the phone is.
    func keep(_ style: UIUserInterfaceStyle, against phone: Bool) {
        if overrideUserInterfaceStyle != style {
            overrideUserInterfaceStyle = style
            // The moves look at what this has made of the colours.
            DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { self?.lightUp() } }
        }
        ground.cover = style != .unspecified && (style == .dark) != phone ? Palette.backdrop.resolvedColor(with: .init(userInterfaceStyle: style)) : nil
    }

    /// Which move plays, see `Move`. Empty for none.
    var move = "" { didSet { if move != oldValue { lightUp() } } }

    func lightUp() {
        motion.move = move
        motion.dress(dark: Palette.theme.key == nil ? traitCollection.userInterfaceStyle == .dark : Palette.theme.isDark)
        keys.catches = move.isEmpty ? nil : motion.look.dark == 1
        // A deleted letter has a move of its own, see `crumble`.
        keys.onPress = move.isEmpty ? nil : { [weak self] in if $0.name != .delete { self?.motion.press($0) } }
        keys.sand = moves ? sand : nil
    }

    private var moves: Bool { !move.isEmpty && !UIAccessibility.isReduceMotionEnabled }

    /// What has just been deleted falls to sand beside its key.
    func crumble(_ s: String) {
        guard moves, page == nil, !s.isEmpty, let d = keys.deleteKey else { return }
        // The text comes first.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.window != nil else { return }
                self.sand.crumble(s, at: CGPoint(x: d.midX - 58, y: d.midY + self.keys.frame.minY - 40))
            }
        }
    }

    /// The text round the cursor, large over the upper letters; nil when the cursor has found its place.
    func magnify(_ line: CTLine?, at x: CGFloat = 0) {
        guard let line else {
            loupe?.leave()
            loupe = nil
            return
        }
        let l = loupe ?? Loupe()
        if loupe == nil {
            let top = keys.frame.minY + Metrics.row(0, bounds.width)
            l.frame = CGRect(x: 14, y: top, width: bounds.width - 28, height: Metrics.pitch(bounds.width) + Metrics.keyHeight(bounds.width))
            // Over the falling letters, so that the words stay clear.
            insertSubview(l, aboveSubview: sky)
            loupe = l
        }
        l.show(line, at: x)
    }

    /// Plays the move on the keys nearest the middle, one after the other.
    func demo() {
        for (i, x) in [0.62, 0.38, 0.5].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.19 * Double(i)) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, let k = self.keys.letter(near: CGPoint(x: self.bounds.width * x, y: self.bounds.height * 0.6)) else { return }
                    self.motion.press(k)
                }
            }
        }
    }

    /// Plays the move once, to show it: over a button, say.
    func show(at r: CGRect, letter: String) {
        motion.press(.init(c: CGPoint(x: r.midX, y: r.midY), w: min(r.width, 60), h: r.height, letter: letter, name: .letter))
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
        strip.cover = view == nil ? .none : view is EmojiView ? .emoji : .page
        tone()
        if let view { insertSubview(view, belowSubview: sky) } else { keys.show(.letters) }
        motion.rest()
        sand.rest()
        magnify(nil)
        setNeedsLayout()
    }

    /// The pictures of the lights go with the keyboard, as its keys do.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window == nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.window == nil else { return }
                self.motion.forget()
            }
        }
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
        sky.frame = bounds
        sand.frame = bounds
        motion.place(bounds.size, keysAt: strip.frame.maxY)
        ground.page = page == nil ? nil : rest.minY + 3
    }
}
