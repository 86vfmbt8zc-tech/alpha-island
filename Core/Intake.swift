import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Turns what other apps hand over into an `Input`.
enum Intake {
    /// Small enough to send quickly, large enough to read the small print.
    static func shrink(_ data: Data, longest: CGFloat = 2000, quality: CGFloat = 0.8) -> Data? {
        guard let s = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let i = CGImageSourceCreateThumbnailAtIndex(s, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: longest,
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: i).jpegData(compressionQuality: quality)
    }

    static func read(_ data: Data, _ type: UTType) -> Input? {
        if type.conforms(to: .pdf) { return data.count < 14_000_000 ? .pdf(data) : nil }
        if type.conforms(to: .image) { return shrink(data).map(Input.image) }
        if type.conforms(to: .text), let s = String(data: data, encoding: .utf8) { return .text(s) }
        return nil
    }

    /// The first thing in there that can be explained.
    static func read(_ providers: [NSItemProvider]) async -> Input? {
        for type in [UTType.pdf, .image] {
            for p in providers where p.hasItemConformingToTypeIdentifier(type.identifier) {
                if let d = await load(p, type), let i = read(d, type) { return i }
            }
        }
        for p in providers where p.canLoadObject(ofClass: NSString.self) {
            let s: String? = await withCheckedContinuation { done in _ = p.loadObject(ofClass: NSString.self) { o, _ in done.resume(returning: o as? String) } }
            if let s, s.contains(where: { !$0.isWhitespace }) { return .text(s) }
        }
        return nil
    }

    private static func load(_ p: NSItemProvider, _ type: UTType) async -> Data? {
        await withCheckedContinuation { done in _ = p.loadDataRepresentation(for: type) { d, _ in done.resume(returning: d) } }
    }
}
