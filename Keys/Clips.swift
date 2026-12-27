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
    private var index: URL { folder.appendingPathComponent("index.json") }
    /// Newest first, pinned before all.
    private(set) var all: [Clip] = []
    private let seenKey = "lawha.pasteboard"

    /// The owner may not want his pictures to be seen in the keyboard: they are not offered, not read, and those already here are not shown.
    var hidesPictures: Bool {
        get { UserDefaults.standard.bool(forKey: "lawha.hidesPictures") }
        set { UserDefaults.standard.set(newValue, forKey: "lawha.hidesPictures") }
    }
    /// What may be seen.
    var shown: [Clip] { hidesPictures ? all.filter { $0.type == nil } : all }

    private init() { folder = URL.applicationSupportDirectory.appendingPathComponent("clips", isDirectory: true) }

    /// Reads what was kept, the first time it is needed: a keyboard that is only typed on need not wait for it.
    func load() {
        guard !loaded else { return }
        loaded = true
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let d = try? Data(contentsOf: index), let list = try? JSONDecoder().decode([Clip].self, from: d) { all = list }
        prune()
    }
    private var loaded = false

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
        /// What kind of thing it is, asked once.
        var kind: Offer?
    }

    /// The only place that talks to the pasteboard. Every question goes to another process, and with a copy on its way
    /// from another device the answer may take ten seconds and more: on the main thread that would be a dead keyboard.
    private static let line = DispatchQueue(label: "lawha.pasteboard", qos: .userInitiated)

    /// Shared by all the keyboards of this process: iOS often puts a new one on screen after it has asked its question.
    private var newest = Copy()
    private var latest: (count: Int, clip: Clip)?
    private var reading: Date?
    private var looking = false
    private static let freelyKey = "lawha.readsFreely"
    private static let offered: TimeInterval = 180

    /// Whether iOS lets this keyboard read without asking. Learned from how long a reading takes: a question takes time.
    var readsFreely: Bool { UserDefaults.standard.bool(forKey: Self.freelyKey) }

    /// What is known of the pasteboard, without asking it. A copy is offered for three minutes, or until it is used.
    var offer: Offer? {
        guard newest.count >= 0, newest.count != UserDefaults.standard.integer(forKey: seenKey), Date().timeIntervalSince(newest.at) < Self.offered else { return nil }
        if let l = latest, l.count == newest.count { return l.clip.type != nil && hidesPictures ? nil : .clip(l.clip) }
        return newest.kind == .unread(picture: true) && hidesPictures ? nil : newest.kind
    }

    /// Asks the pasteboard whether there is something new, beside the main thread; one question at a time.
    @MainActor func look(_ done: @escaping @MainActor () -> Void) {
        guard !looking else { return }
        looking = true
        let known = newest.count
        Self.line.async {
            #if DEBUG && targetEnvironment(simulator)
            // As slow as a phone can be at its worst: typing must not notice.
            Thread.sleep(forTimeInterval: 0.8)
            #endif
            let board = UIPasteboard.general, count = board.changeCount
            var kind: Offer?
            if count != known {
                let picture = board.hasImages
                kind = picture || board.hasStrings || board.hasURLs ? .unread(picture: picture) : nil
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self.looking = false
                    if count != known, count != self.newest.count { self.newest = Copy(count: count, at: Date(), kind: kind) }
                    done()
                }
            }
        }
    }

    /// The copy on the pasteboard has been used.
    func settle() { UserDefaults.standard.set(newest.count, forKey: seenKey) }

    /// The last reading came to nothing at once, so nobody was asked.
    private(set) var wasQuick = false

    var hasUnread: Bool { newest.count >= 0 && newest.count != latest?.count && newest.kind != nil && !(hidesPictures && newest.kind == .unread(picture: true)) }

    /// Reads the pasteboard and keeps what it finds; nil when there is nothing or iOS was told not to allow it.
    /// `secret` gets a copied key or settings line, which is never kept here.
    @MainActor func read(secret: @escaping @MainActor (String) -> Void, _ done: @escaping @MainActor (Clip?) -> Void) {
        // A question that is still open is answered by the tap that asked it, unless it has been forgotten.
        if let r = reading, Date().timeIntervalSince(r) < 6 { return }
        reading = Date()
        Self.line.async {
            let board = UIPasteboard.general, count = board.changeCount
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
                    if count != self.newest.count { self.newest = Copy(count: count, at: Date(), kind: .unread(picture: found.data != nil)) }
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

    /// The plain text on the pasteboard, for a tap that asks for the key.
    @MainActor func plain(_ done: @escaping @MainActor (String) -> Void) {
        Self.line.async {
            let text = UIPasteboard.general.string ?? ""
            DispatchQueue.main.async { MainActor.assumeIsolated { done(text) } }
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
        load()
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
    func clear() { drop(shown.filter { !$0.pinned }) }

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
    @MainActor func copyBack(_ c: Clip, _ done: @escaping @MainActor () -> Void = {}) {
        guard let type = c.type else { return }
        let url = file(c)
        Self.line.async {
            guard let data = try? Data(contentsOf: url) else { return }
            UIPasteboard.general.setData(data, forPasteboardType: type)
            let count = UIPasteboard.general.changeCount
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self.newest = Copy(count: count, at: Date(), kind: .unread(picture: true))
                    self.latest = (count, c)
                    self.settle()
                    done()
                }
            }
        }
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
