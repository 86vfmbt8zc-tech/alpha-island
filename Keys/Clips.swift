import ImageIO
import UIKit

/// One thing that was copied.
struct Clip: Codable, Equatable {
    var id = UUID()
    var date = Date()
    var pinned = false
    var text: String?
    /// For a picture: its type, as the pasteboard names it. Its bytes are in a file named by `id`.
    var type: String?
}

/// Everything copied lately, texts and pictures, kept in the keyboard's own folder and nowhere else.
/// Pinned things stay; the rest goes after a week, or when there is too much of it.
final class Clips: @unchecked Sendable {
    static let shared = Clips()

    private static let week: TimeInterval = 7 * 24 * 3600
    private static let mostTexts = 60, mostPictures = 15, longest = 20_000, heaviest = 15_000_000
    private static let pictures = ["public.png", "public.jpeg", "public.heic", "com.compuserve.gif", "org.webmproject.webp", "public.tiff"]

    private let folder: URL
    private let queue = DispatchQueue(label: "lawha.clips", qos: .userInitiated)
    private var index: URL { folder.appendingPathComponent("index.json") }
    /// Newest first, pinned before all.
    private(set) var all: [Clip] = []
    private let seenKey = "lawha.pasteboard"

    private init() {
        folder = URL.applicationSupportDirectory.appendingPathComponent("clips", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let d = try? Data(contentsOf: index), let list = try? JSONDecoder().decode([Clip].self, from: d) { all = list }
        prune()
    }

    // MARK: Taking in what was copied

    /// What the pasteboard holds that has not been used yet. iOS tells that something is there, but may ask the person
    /// before it tells what; so a copy is offered unread, and read when it is asked for.
    enum Offer: Equatable {
        case unread(picture: Bool)
        case clip(Clip)
    }

    private struct Copy {
        var count = -1
        var at = Date.distantPast
        /// What kind of thing it is, asked once: every question goes to another process.
        var kind: Offer??
    }

    /// Shared by all the keyboards of this process: iOS often puts a new one on screen after it has asked its question.
    private var newest = Copy()
    private var latest: (count: Int, clip: Clip)?
    private var reading: Date?
    private static let freelyKey = "lawha.readsFreely"
    private static let offered: TimeInterval = 180

    /// Whether iOS lets this keyboard read without asking. Learned from how long a reading takes: a question takes time.
    var readsFreely: Bool { UserDefaults.standard.bool(forKey: Self.freelyKey) }

    /// A copy is offered for three minutes, or until it is used.
    func offer() -> Offer? {
        let board = UIPasteboard.general, count = board.changeCount
        if count != newest.count { newest = Copy(count: count, at: Date()) }
        guard count != UserDefaults.standard.integer(forKey: seenKey), Date().timeIntervalSince(newest.at) < Self.offered else { return nil }
        if let l = latest, l.count == count { return .clip(l.clip) }
        if let known = newest.kind { return known }
        let picture = board.hasImages
        let kind: Offer? = picture || board.hasStrings || board.hasURLs ? .unread(picture: picture) : nil
        newest.kind = .some(kind)
        return kind
    }

    /// The copy on the pasteboard has been used.
    func settle() { UserDefaults.standard.set(UIPasteboard.general.changeCount, forKey: seenKey) }

    /// The last reading came to nothing at once, so nobody was asked.
    private(set) var wasQuick = false

    var hasUnread: Bool { UIPasteboard.general.changeCount != latest?.count }

    /// Reads the pasteboard and keeps what it finds; nil when there is nothing or iOS was told not to allow it.
    /// `secret` gets a copied key or settings line, which is never kept here.
    func read(secret: @escaping @MainActor (String) -> Void, _ done: @escaping @MainActor (Clip?) -> Void) {
        // A question that is still open is answered by the tap that asked it, unless it has been forgotten.
        if let r = reading, Date().timeIntervalSince(r) < 6 { return }
        reading = Date()
        let board = UIPasteboard.general, count = board.changeCount
        queue.async {
            let start = Date()
            let found = Self.read(board)
            let quick = Date().timeIntervalSince(start) < 0.35
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self.reading = nil
                    self.wasQuick = quick
                    // A picture may be slow for its size alone, so it proves nothing when it is.
                    if quick || found?.data == nil { UserDefaults.standard.set(quick && found != nil, forKey: Self.freelyKey) }
                    guard let found else { return done(nil) }
                    if let text = found.clip.text, Handshake.isSecret(text) {
                        UserDefaults.standard.set(count, forKey: self.seenKey)
                        return secret(text)
                    }
                    let clip = self.keep(found.clip, found.data)
                    self.latest = (count, clip)
                    done(clip)
                }
            }
        }
    }

    /// Takes in a picture made here.
    func add(_ data: Data, type: String) -> Clip { keep(Clip(type: type), data) }

    private static func read(_ board: UIPasteboard) -> (clip: Clip, data: Data?)? {
        // What a password manager marks as secret is not for keeping.
        if board.types.contains("org.nspasteboard.ConcealedType") { return nil }
        // A copied picture often carries a name or an address as text too; the picture is what was meant.
        if board.hasImages, let type = pictures.first(where: { board.types.contains($0) || board.contains(pasteboardTypes: [$0]) }),
           let data = board.data(forPasteboardType: type), data.count <= heaviest {
            return (Clip(type: type), data)
        }
        guard let text = board.string ?? board.url?.absoluteString else { return nil }
        guard text.contains(where: { !$0.isWhitespace }) else { return nil }
        return (Clip(text: String(text.prefix(longest))), nil)
    }

    private func keep(_ clip: Clip, _ data: Data?) -> Clip {
        var clip = clip
        if let t = clip.text, let i = all.firstIndex(where: { $0.text == t }) {
            clip = all.remove(at: i)
            clip.date = Date()
        }
        if let data {
            try? data.write(to: file(clip), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            Self.shrink(data, to: thumb(clip))
        }
        all.append(clip)
        prune()
        return clip
    }

    // MARK: Changing

    func pin(_ c: Clip) { change(c) { $0.pinned.toggle(); $0.date = Date() } }
    func remove(_ c: Clip) { drop([c]) }
    func clear() { drop(all.filter { !$0.pinned }) }

    private func change(_ c: Clip, _ work: (inout Clip) -> Void) {
        guard let i = all.firstIndex(where: { $0.id == c.id }) else { return }
        work(&all[i])
        prune()
    }

    private func drop(_ list: [Clip]) {
        for c in list where c.type != nil {
            try? FileManager.default.removeItem(at: file(c))
            try? FileManager.default.removeItem(at: thumb(c))
        }
        all.removeAll { c in list.contains { $0.id == c.id } }
        save()
    }

    private func prune() {
        all.sort { ($0.pinned ? 1 : 0, $0.date) > ($1.pinned ? 1 : 0, $1.date) }
        let loose = all.filter { !$0.pinned }
        let old = loose.filter { Date().timeIntervalSince($0.date) > Self.week }
        drop(old + loose.filter { $0.type == nil }.dropFirst(Self.mostTexts) + loose.filter { $0.type != nil }.dropFirst(Self.mostPictures))
    }

    private func save() {
        guard let d = try? JSONEncoder().encode(all) else { return }
        try? d.write(to: index, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    // MARK: Pictures

    func file(_ c: Clip) -> URL { folder.appendingPathComponent(c.id.uuidString) }
    private func thumb(_ c: Clip) -> URL { folder.appendingPathComponent(c.id.uuidString + ".jpg") }
    func picture(_ c: Clip) -> UIImage? { c.type == nil ? nil : UIImage(contentsOfFile: thumb(c).path) }

    /// Puts a picture back on the pasteboard: a keyboard may type text, but only the app can paste a picture.
    func copyBack(_ c: Clip) {
        guard let type = c.type, let data = try? Data(contentsOf: file(c)) else { return }
        UIPasteboard.general.setData(data, forPasteboardType: type)
        settle()
        latest = (UIPasteboard.general.changeCount, c)
    }

    /// A small copy for the card. Read straight from the bytes, so the full picture is never held in memory if it can be helped.
    private static func shrink(_ data: Data, to url: URL) {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options),
              let size = CGImageSourceCopyPropertiesAtIndex(source, 0, options) as? [CFString: Any] else { return }
        let pixels = (size[kCGImagePropertyPixelWidth] as? Int ?? 0) * (size[kCGImagePropertyPixelHeight] as? Int ?? 0)
        guard pixels > 0, pixels < 50_000_000 else { return }
        let small = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageIfAbsent: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 420, kCGImageSourceShouldCacheImmediately: false,
        ] as CFDictionary)
        guard let small, let jpeg = UIImage(cgImage: small).jpegData(compressionQuality: 0.8) else { return }
        try? jpeg.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
