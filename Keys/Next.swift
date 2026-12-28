import Foundation

/// Which word may come next. What this person has written comes first, then a few that belong together for everybody.
/// It says nothing clever: it keeps the three places above the keys filled, so that they need not come and go.
enum Next {
    private static let known: [Script: [String: [String]]] = [
        .arabic: [
            "السلام": ["عليكم"], "وعليكم": ["السلام"], "عليكم": ["ورحمة"], "ورحمة": ["الله"], "صباح": ["الخير", "النور"], "مساء": ["الخير", "النور"],
            "إن": ["شاء"], "ان": ["شاء"], "شاء": ["الله"], "الحمد": ["لله"], "ما": ["شاء", "هو", "هي"], "بارك": ["الله"], "الله": ["يبارك", "يحفظك", "معاك"],
            "كيف": ["حالك", "الحال", "كان"], "كل": ["عام", "يوم", "شيء"], "عام": ["وأنتم"], "وأنتم": ["بخير"], "مع": ["السلامة", "بعض"], "تصبح": ["على"], "على": ["خير", "كل", "راسي"],
            "شكرا": ["جزيلا", "لك"], "شكرًا": ["جزيلًا", "لك"], "من": ["فضلك", "بعد", "غير"], "بعد": ["غدوة", "ساعة", "قليل"], "في": ["البيت", "العمل", "الليل"],
            "وين": ["أنت", "وصلت"], "شنوة": ["الجديد", "رأيك"], "قداش": ["الساعة", "سومه"], "باهي": ["برشا", "توا"], "توا": ["نجي", "نوصل"],
        ],
        .english: [
            "good": ["morning", "night", "luck"], "thank": ["you"], "thanks": ["for", "a"], "how": ["are", "is", "much"], "are": ["you", "we", "they"], "i": ["am", "will", "have"],
            "i'm": ["on", "at", "not"], "see": ["you"], "you": ["are", "can", "have"], "at": ["the", "home", "work"], "in": ["the", "a", "my"], "on": ["the", "my", "time"],
            "of": ["the", "course", "my"], "to": ["the", "be", "go"], "let": ["me", "us"], "can": ["you", "we", "I"], "what": ["is", "time", "do"], "happy": ["birthday", "to"],
        ],
    ]

    /// Common ones, the most common first.
    private static let common: [Script: [String]] = [
        .arabic: """
            في من على ما أنا إلى مع هل كل بعد يا لا نعم هذا هذه كان كيف متى أين اليوم غدوة توا باهي برشا نحب عندي ممكن تمام شكرا مرحبا السلام صباح مساء الله الحمد إن أو ثم لكن حتى عند عن \
            قبل الآن أريد وين علاش شنوة خاطر إيه موجود جدا خير حاجة واحد الوقت العمل البيت الدار الليل النهار ساعة أنت هو هي نحن وصلت رايح جاي حاضر طيب ضروري زوز زادة ثلاثة فقط
            """.split(whereSeparator: \.isWhitespace).map(String.init),
        .english: "the I to and a you is in it for that on we are this have what not be with my can at yes no ok good just will do so if how me your thanks now please there here when love late home very where who up out go get know like".split(separator: " ").map(String.init),
    ]

    /// What may follow this word, or begin a sentence when there is none.
    static func after(_ word: String?, _ s: Script, own: [String], mine: [String]) -> [String] {
        let key = word.map { s == .english ? $0.lowercased() : $0 }
        return first(three: own, key.flatMap { known[s]?[$0] } ?? [], Array(mine.prefix(2)), common[s] ?? [], but: key)
    }

    /// Words this one letter may begin.
    static func beginning(_ letter: String, _ s: Script, mine: [String]) -> [String] {
        let l = s == .english ? letter.lowercased() : letter
        func fits(_ w: String) -> Bool { w.count > 1 && (s == .english ? w.lowercased() : bare(w)).hasPrefix(s == .english ? l : bare(l)) }
        return first(three: mine.filter(fits), (common[s] ?? []).filter(fits), but: nil)
    }

    /// أ, إ and آ are looked for with the plain alef most people type.
    private static func bare(_ t: String) -> String { String(t.map { "أإآ".contains($0) ? "ا" : $0 }) }

    private static func first(three lists: [String]..., but word: String?) -> [String] {
        var out: [String] = []
        for w in lists.joined() where !out.contains(w) && w != word {
            out.append(w)
            if out.count == 3 { break }
        }
        return out
    }
}
