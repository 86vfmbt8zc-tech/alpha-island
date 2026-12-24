import CoreText
import SwiftUI
import UIKit

func megabytes() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    _ = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
    }
    return Double(info.phys_footprint) / 1_048_576
}

@main
struct LawhaApp: App {
    init() {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "mem") else { return }
        let way = a[i + 1]
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { Lab.run(way) }
    }
    var body: some Scene { WindowGroup { Text("lab") } }
}

/// How much memory it costs to show every emoji once, one way per launch.
@MainActor enum Lab {
    static let all = EmojiGroup.all.flatMap(\.emoji)

    static func say(_ s: String) { print("LAB \(s)"); fflush(stdout) }

    static func image(_ e: String, _ font: UIFont, _ scale: CGFloat) {
        autoreleasepool {
            let f = UIGraphicsImageRendererFormat()
            f.scale = scale
            _ = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40), format: f).image { _ in
                (e as NSString).draw(at: .zero, withAttributes: [.font: font])
            }
        }
    }

    static func line(_ e: String, _ font: CTFont, _ scale: CGFloat) {
        autoreleasepool {
            let n = Int(40 * scale)
            let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            c.scaleBy(x: scale, y: scale)
            c.textPosition = CGPoint(x: 2, y: 8)
            CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: e, attributes: [.init(kCTFontAttributeName as String): font])), c)
        }
    }

    static func run(_ way: String) {
        let start = megabytes()
        say("\(way) \(all.count) emoji, start \(Int(start))")
        func step(_ n: Int) { if n % 300 == 299 { say("\(way) after \(n + 1): \(String(format: "%.1f", megabytes()))") } }
        switch way {
        case "draw3": for (n, e) in all.enumerated() { image(e, .systemFont(ofSize: 32), 3); step(n) }
        case "draw2": for (n, e) in all.enumerated() { image(e, .systemFont(ofSize: 32), 2); step(n) }
        case "small3": for (n, e) in all.enumerated() { image(e, .systemFont(ofSize: 21), 3); step(n) }
        case "jitter":
            for (n, e) in all.enumerated() { image(e, .systemFont(ofSize: 32 + CGFloat(n / 100) * 0.001), 3); step(n) }
        case "relief":
            for (n, e) in all.enumerated() { image(e, .systemFont(ofSize: 32), 3); if n % 50 == 0 { malloc_zone_pressure_relief(nil, 0) }; step(n) }
        case "warning":
            for (n, e) in all.enumerated() { image(e, .systemFont(ofSize: 32), 3); step(n) }
            UIApplication.shared.perform(Selector(("_performMemoryWarning")))
            say("warning now \(megabytes())")
        case "ct":
            let f = CTFontCreateWithName("AppleColorEmoji" as CFString, 32, nil)
            for (n, e) in all.enumerated() { line(e, f, 3); step(n) }
        case "own":
            // A private copy of the font for every hundred emoji, thrown away with whatever it has cached.
            let url = CTFontCopyAttribute(CTFontCreateWithName("AppleColorEmoji" as CFString, 32, nil), kCTFontURLAttribute) as! URL
            say("font \(url.path)")
            var i = 0
            while i < all.count {
                autoreleasepool {
                    let data = try! Data(contentsOf: url, options: .alwaysMapped)
                    if let d = (CTFontManagerCreateFontDescriptorsFromData(data as CFData) as? [CTFontDescriptor])?.first {
                        let f = CTFontCreateWithFontDescriptor(d, 32, nil)
                        for k in i..<min(i + 100, all.count) { line(all[k], f, 3); step(k) }
                    } else { say("no descriptor") }
                }
                i += 100
            }
        case "grid":
            let v = EmojiProbe()
            let w = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first!
            v.frame = CGRect(x: 0, y: 300, width: 440, height: 170)
            w.addSubview(v)
            v.walk { say("grid now \(megabytes())"); v.removeFromSuperview()
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { say("grid gone \(megabytes())"); say("waiting"); hold() } }
            return
        default: say("?")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            say("\(way) end \(String(format: "%.1f", megabytes())), grew \(String(format: "%.1f", megabytes() - start))")
            say("waiting")
            hold()
        }
    }
    static func hold() { DispatchQueue.main.asyncAfter(deadline: .now() + 25) { exit(0) } }
}

final class EmojiProbe: UIView, UICollectionViewDataSource {
    let flow = UICollectionViewFlowLayout()
    lazy var grid = UICollectionView(frame: bounds, collectionViewLayout: flow)
    final class C: UICollectionViewCell {
        let label = UILabel()
        override init(frame: CGRect) {
            super.init(frame: frame)
            label.font = .systemFont(ofSize: 32); label.frame = contentView.bounds
            contentView.addSubview(label)
        }
        required init?(coder: NSCoder) { fatalError() }
    }
    func walk(_ done: @escaping () -> Void) {
        flow.scrollDirection = .horizontal
        flow.itemSize = CGSize(width: 53, height: 42)
        flow.minimumLineSpacing = 0; flow.minimumInteritemSpacing = 0
        grid.register(C.self, forCellWithReuseIdentifier: "c")
        grid.dataSource = self
        addSubview(grid)
        grid.frame = bounds
        var x: CGFloat = 0
        Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { t in
            x += 200
            if x > self.grid.contentSize.width, x > 1000 { t.invalidate(); done(); return }
            self.grid.contentOffset.x = x
            if Int(x) % 4000 == 0 { Lab.say("grid at \(Int(x)): \(String(format: "%.1f", megabytes()))") }
        }
    }
    func collectionView(_ c: UICollectionView, numberOfItemsInSection s: Int) -> Int { Lab.all.count }
    func collectionView(_ c: UICollectionView, cellForItemAt i: IndexPath) -> UICollectionViewCell {
        let cell = c.dequeueReusableCell(withReuseIdentifier: "c", for: i) as! C
        cell.label.text = Lab.all[i.item]
        return cell
    }
}
