import UIKit

/// يرسم المفاتيح بنفس أبعاد آبل (صفوف، فراغات 6pt، صف القاعدة)، مع الشريط العلوي الخاص.
final class KeyboardView: UIView {
    enum Plane { case letters, digits, symbols }
    private(set) var plane: Plane = .letters
    private var shifted = false
    private var easternDigits = true

    // الشريط
    let strip = UIView()
    let langButton = UIButton(type: .system)
    let statusLabel = UILabel()
    let spinner = UIActivityIndicatorView(style: .medium)

    var onCap: ((Cap) -> Void)?
    var onLang: (() -> Void)?
    var onMic: (() -> Void)?
    var onShift: (() -> Void)?

    private var rowsHost = UIView()
    private var micKey: KeyButton?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Palette.bg
        buildStrip()
        addSubview(rowsHost)
        rebuild()
    }
    required init?(coder: NSCoder) { fatalError() }

    func use(easternDigits: Bool) { self.easternDigits = easternDigits }

    private func buildStrip() {
        strip.frame = .zero
        addSubview(strip)
        langButton.setTitleColor(Palette.ink, for: .normal)
        langButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        langButton.layer.cornerRadius = 14
        langButton.layer.cornerCurve = .continuous
        langButton.backgroundColor = Palette.key.withAlphaComponent(0.6)
        langButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
        langButton.addTarget(self, action: #selector(lang), for: .touchUpInside)
        statusLabel.font = .systemFont(ofSize: 14, weight: .medium)
        statusLabel.textColor = Palette.faint
        statusLabel.textAlignment = .center
        statusLabel.adjustsFontSizeToFitWidth = true
        statusLabel.minimumScaleFactor = 0.7
        spinner.hidesWhenStopped = true
        spinner.color = Palette.gold
        for v in [langButton, statusLabel, spinner] { strip.addSubview(v) }
    }

    @objc private func lang() { onLang?() }

    func setLang(_ name: String) { langButton.setTitle(name, for: .normal) }
    func setStatus(_ text: String, gold: Bool = false, busy: Bool = false) {
        statusLabel.text = text
        statusLabel.textColor = gold ? Palette.gold : Palette.faint
        busy ? spinner.startAnimating() : spinner.stopAnimating()
    }

    func switchPlane(_ p: Plane) { plane = p; if p == .letters { shifted = false }; rebuild() }
    func setShift(_ on: Bool) { shifted = on; rebuild() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        strip.frame = CGRect(x: 0, y: 0, width: w, height: 44)
        let bh = 44.0
        langButton.sizeToFit()
        let lw = max(54, langButton.bounds.width)
        langButton.frame = CGRect(x: w - lw - 8, y: (bh - 28) / 2, width: lw, height: 28)
        statusLabel.frame = CGRect(x: 54, y: 0, width: w - 54 - lw - 16, height: bh)
        spinner.center = CGPoint(x: 30, y: bh / 2)
        rowsHost.frame = CGRect(x: 0, y: 44, width: w, height: bounds.height - 44)
        place()
    }

    // MARK: بناء المفاتيح
    private func rebuild() {
        rowsHost.subviews.forEach { $0.removeFromSuperview() }
        micKey = nil
        switch plane {
        case .letters: lettersPlane()
        case .digits: numberPlane(Layout.digitsRows, switchLabel: "ABC", nextPlane: .symbols, symLabel: "#+=")
        case .symbols: numberPlane(Layout.symbolRows, switchLabel: "ABC", nextPlane: .digits, symLabel: "١٢٣")
        }
        setNeedsLayout()
    }

    private func make(_ cap: Cap, text: String? = nil, symbol: String? = nil, special: Bool = false, big: Bool = false, repeats: Bool = false) -> KeyButton {
        let k = KeyButton(cap, text: text, symbol: symbol, special: special, big: big)
        k.repeats = repeats
        k.tapped = { [weak self] c in self?.handle(c) }
        rowsHost.addSubview(k)
        return k
    }

    private func handle(_ cap: Cap) {
        switch cap {
        case .shift: shifted.toggle(); onShift?(); rebuild()
        case .digits: switchPlane(.digits)
        case .letters: switchPlane(.letters)
        case .symbols: switchPlane(plane == .digits ? .symbols : .digits)
        case .mic: onMic?()
        default: onCap?(cap)
        }
    }

    private var rows: [[KeyButton]] = []

    private func lettersPlane() {
        rows = Layout.arabic.enumerated().map { ri, row in
            row.map { cap in
                switch cap {
                case .letter(let s): return make(.letter(s), text: s)
                case .shift: return make(.shift, symbol: shifted ? "shift.fill" : "shift", special: true)
                case .delete: return make(.delete, symbol: "delete.left", special: true, repeats: true)
                default: return make(cap, text: "")
                }
            }
        }
        rows.append(bottomRow(digitLabel: "١٢٣", toDigits: .digits))
    }

    private func numberPlane(_ data: [[String]], switchLabel: String, nextPlane: Plane, symLabel: String) {
        rows = data.enumerated().map { ri, row in
            var keys = row.map { s -> KeyButton in
                let shown = (easternDigits || !"٠١٢٣٤٥٦٧٨٩".contains(s)) ? s : western(s)
                return make(.letter(s), text: shown)
            }
            if ri == 2 {
                keys.insert(make(.symbols, text: symLabel, special: true, big: true), at: 0)
                keys.append(make(.delete, symbol: "delete.left", special: true, repeats: true))
            }
            return keys
        }
        rows.append(bottomRow(digitLabel: switchLabel, toDigits: .letters))
    }

    private func bottomRow(digitLabel: String, toDigits: Cap) -> [KeyButton] {
        let switchKey = make(toDigits, text: digitLabel, special: true, big: true)
        let globe = make(.globe, symbol: "globe", special: true, big: true)
        let space = make(.space, text: "فراغ", big: true)
        let mic = make(.mic, symbol: "mic", special: true, big: true)
        micKey = mic
        let ret = make(.ret, symbol: "return", special: true, big: true)
        return [switchKey, globe, space, mic, ret]
    }

    func micBusy(_ on: Bool) {
        micKey?.alpha = on ? 1 : 1
    }

    private func western(_ s: String) -> String {
        let map = ["٠":"0","١":"1","٢":"2","٣":"3","٤":"4","٥":"5","٦":"6","٧":"7","٨":"8","٩":"9"]
        return map[s] ?? s
    }

    // MARK: التوزيع بأبعاد آبل
    private func place() {
        let w = rowsHost.bounds.width, h = rowsHost.bounds.height
        guard w > 0, !rows.isEmpty else { return }
        let gapX = 6.0, gapY = 11.0, side = 3.0
        let rowCount = CGFloat(rows.count)
        let keyH = (h - gapY * (rowCount + 1)) / rowCount
        for (ri, row) in rows.enumerated() {
            let y = gapY + CGFloat(ri) * (keyH + gapY)
            if ri == rows.count - 1 { placeBottom(row, y: y, h: keyH, w: w, side: side, gap: gapX); continue }
            if plane == .letters && ri == 2 {
                placeThird(row, y: y, h: keyH, w: w, side: side, gap: gapX); continue
            }
            let n = CGFloat(row.count)
            let kw = (w - side * 2 - gapX * (n - 1)) / n
            for (ci, k) in row.enumerated() {
                k.frame = CGRect(x: side + CGFloat(ci) * (kw + gapX), y: y, width: kw, height: keyH)
            }
        }
    }

    // الصف الثالث: شفت وحذف أعرض، والحروف بينهم بعرض الصفوف فوق.
    private func placeThird(_ row: [KeyButton], y: CGFloat, h: CGFloat, w: CGFloat, side: CGFloat, gap: CGFloat) {
        let letters = row.count - 2
        let unit = (w - side * 2 - gap * 10) / 11      // عرض الحرف في صف 11
        let wide = (w - side * 2 - gap * CGFloat(letters + 1) - unit * CGFloat(letters)) / 2
        var x = side
        for (ci, k) in row.enumerated() {
            let kw = (ci == 0 || ci == row.count - 1) ? wide : unit
            k.frame = CGRect(x: x, y: y, width: kw, height: h)
            x += kw + gap
        }
    }

    private func placeBottom(_ row: [KeyButton], y: CGFloat, h: CGFloat, w: CGFloat, side: CGFloat, gap: CGFloat) {
        // [١٢٣] [globe] [ ..فراغ.. ] [mic] [return]
        let small = (w - side * 2 - gap * 4) * 0.135
        let ret = small * 1.1
        let space = w - side * 2 - gap * 4 - small * 2 - ret - (small * 0.001)
        let widths = [small, small, space, small, ret]
        var x = side
        for (ci, k) in row.enumerated() {
            k.frame = CGRect(x: x, y: y, width: widths[ci], height: h)
            x += widths[ci] + gap
        }
    }
}
