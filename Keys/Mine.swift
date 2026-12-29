import UIKit

/// The owner's details in both alphabets, for forms. They come with a copy of the keyboard that was made for one person (`mine.json`),
/// never with the public one, and stay on the phone: a later copy without them still knows them.
enum Mine {
    private typealias Book = [String: [String: [String]]]
    private static let kBook = "lawha.mine"
    private static let book: Book = {
        func read(_ d: Data?) -> Book? { d.flatMap { try? JSONDecoder().decode(Book.self, from: $0) } }
        if let d = Bundle(for: KeyboardVC.self).url(forResource: "mine", withExtension: "json").flatMap({ try? Data(contentsOf: $0) }), let b = read(d) {
            UserDefaults.standard.set(d, forKey: kBook)
            return b
        }
        #if DEBUG
        // Someone who does not exist, for the test runs.
        return ["ar": ["first": ["سالم"], "last": ["الهادي"], "name": ["سالم الهادي"], "city": ["روما"]],
                "en": ["first": ["Salem"], "last": ["Hedi"], "name": ["Salem Hedi"], "city": ["Roma"], "zip": ["00100"], "street": ["Via Roma 1"]]]
        #else
        return read(UserDefaults.standard.data(forKey: kBook)) ?? [:]
        #endif
    }()

    /// Kinds of details in the order in which forms ask for them.
    static let kinds = ["name", "first", "last", "mail", "phone", "street", "zip", "city", "region", "country", "company", "job", "site"]
    /// The same in every alphabet.
    static let plain = ["mail", "phone", "zip", "site"]

    static var isEmpty: Bool { book.isEmpty }

    static func get(_ kind: String, _ s: Script) -> [String] {
        let mine = s == .arabic ? "ar" : "en", other = s == .arabic ? "en" : "ar"
        return book[mine]?[kind] ?? (plain.contains(kind) ? book[other]?[kind] : nil) ?? []
    }

    /// What a field says it is for.
    static func kind(_ t: UITextContentType?) -> String? {
        guard let t else { return nil }
        return [.name: "name", .givenName: "first", .nickname: "first", .familyName: "last", .emailAddress: "mail", .username: "mail", .telephoneNumber: "phone",
                .fullStreetAddress: "address", .streetAddressLine1: "street", .postalCode: "zip", .addressCity: "city", .addressCityAndState: "city", .addressState: "region",
                .countryName: "country", .organizationName: "company", .jobTitle: "job", .URL: "site"][t]
    }
}
