import Foundation

/// The ways the microphone can write what it hears.
enum Hand: String, CaseIterable {
    /// As it was said, in Arabic letters.
    case spoken
    /// Tunisian in Latin letters and digits.
    case latin
    /// The point of a long talk.
    case short
    case standard, formal, news, orator, quraysh
    case egyptian, syrian, lebanese, gulf, iraqi, sudanese
    case match, tale, poem, dubbed, bedouin

    var name: String {
        switch self {
        case .spoken: "عربي"
        case .latin: "تونسي"
        case .short: "مختصر"
        case .standard: "فصحى"
        case .formal: "رسمي"
        case .news: "مذيع"
        case .orator: "خطيب"
        case .quraysh: "قرشي"
        case .egyptian: "مصري"
        case .syrian: "سوري"
        case .lebanese: "لبناني"
        case .gulf: "خليجي"
        case .iraqi: "عراقي"
        case .sudanese: "سوداني"
        case .match: "معلّق"
        case .tale: "حكواتي"
        case .poem: "شاعر"
        case .dubbed: "مدبلج"
        case .bedouin: "بدوي"
        }
    }

    /// They come in rows, by what they are for.
    static let rows: [(name: String, hands: [Hand])] = [
        ("كلامي", [.spoken, .latin, .short]),
        ("فصيح", [.standard, .formal, .news, .orator, .quraysh]),
        ("لهجات", [.egyptian, .syrian, .lebanese, .gulf, .iraqi, .sudanese]),
        ("أساليب", [.match, .tale, .poem, .dubbed, .bedouin]),
    ]

    /// A poem is no poem on one line.
    var hasLines: Bool { self == .poem }

    /// What the AI is told about it.
    var manner: String {
        switch self {
        case .spoken: """
             Write down exactly what is said in the recording, as a message ready to send. \
            Write every word in the script of the language it was spoken in: Tunisian and Arabic in Arabic script, and English, French, Italian or German words in Latin letters with their correct spelling (for example voice, keyboard, rendez-vous), even inside one sentence. \
            Keep the dialect, do not translate and do not answer.
            """
        case .latin: """
             Write down exactly what is said in the recording, as a message ready to send, the way Tunisians text in Latin letters. \
            Not one Arabic letter. Tunisian and Arabic words in Latin letters by their sound: 3 for ع, 7 for ح, 9 for ق, 5 for خ, 8 for غ, ch for ش, ou for the long و, t for ط, g for ڨ. \
            French, English, Italian or German words keep their own correct spelling. Lower case, short everyday spellings. Never mark a hamza: no 2 and no apostrophe for it (soal, not so2al). \
            For example نحب نحكي معاك غدوة is n7eb na7ki m3ak 8odwa, قلّي وين راك توّا is 9olli win rak tawa, عندي برشة خدمة is 3andi barcha 5edma. \
            Keep the dialect, do not translate and do not answer.
            """
        case .short: """
             Write the point of the recording as one short message ready to send, in the dialect it was spoken in and in Arabic script. \
            Drop repetitions, asides and small talk; keep every fact, name, number, time and request that matters, in a sensible order. \
            Say it as the speaker would, in the first person. Never describe the recording, add nothing and do not answer.
            """
        case .standard: Self.said("a message in clear, correct Modern Standard Arabic (الفصحى)", "اريد ان اتحدث معك غدا")
        case .formal: Self.said("a polite, formal message to a manager, an office or a company, in simple, correct Standard Arabic, respectful and to the point, without flattery or empty phrases", "ارغب في التحدث معكم غدا اذا كان الوقت مناسبا لكم")
        case .news: Self.said("the presenter of an Arabic news broadcast would say it on air: polished, measured Standard Arabic with the wording of the news. No station and no greeting to viewers", "اود التحدث معك يوم غد")
        case .orator: Self.said("a great orator would say it to a crowd: strong, eloquent Standard Arabic, short parallel phrases with a rhythm. No religious opening, no verse and no hadith that was not said", "غدا نلتقي وغدا نتحدث وغدا يكون لنا كلام")
        case .quraysh: Self.said("""
            Quraysh would have said it: the eloquent Arabic of the people of Mecca in the early seventh century, their vocabulary and turns of phrase, short and strong sentences, no word or construction that came later. \
            A thing they did not know is called by the nearest old Arabic word that a reader today still understands, and by its own name when there is none. Never quote or imitate the Quran or a hadith, and add no oath
            """, "اني اريد ان احدثك غدا فهل لك في ذلك")
        case .egyptian: Self.dialect("the everyday Egyptian Arabic of Cairo (عايز، ازيك، دلوقتي، كده، بتاع، مش)", "an Egyptian", "عايز اتكلم معاك بكره")
        case .syrian: Self.dialect("the everyday Syrian Arabic of Damascus (بدي، شلونك، هلق، شو، كتير، منيح)", "a Syrian", "بدي احكي معك بكرا")
        case .lebanese: Self.dialect("the everyday Lebanese Arabic of Beirut (بدي، كيفك، هلأ written هلا، شو، هيدا، كتير، عم)", "a Lebanese", "بدي احكي معك بكرا شو رايك")
        case .gulf: Self.dialect("everyday Gulf Arabic as Saudis and their neighbours share it (ابغى، وش، الحين، زين، كذا، مره)", "someone from the Gulf", "ابغى اكلمك بكره")
        case .iraqi: Self.dialect("the everyday Iraqi Arabic of Baghdad (اريد، شلونك، هسه، شنو، هواي، وياك، اكو)", "an Iraqi", "اريد احجي وياك باجر")
        case .sudanese: Self.dialect("the everyday Sudanese Arabic of Khartoum (داير، كيف حالك، هسي، شنو، كتير، زول، ده)", "a Sudanese", "داير اتكلم معاك بكره")
        case .match: Self.said("an excited Arab football commentator would shout it in the middle of a match: breathless, words called out twice, full of joy. No team, player or result that was not said, and no famous commentator's own sayings", "يا سلام يا سلام غدا الموعد غدا الكلام معك انت يا له من لقاء")
        case .tale: Self.said("a coffee-house storyteller (الحكواتي) would tell it, in the manner of the old tales: يا سادة يا كرام and the like, warm and full of suspense, in two or three short sentences", "يا سادة يا كرام غدا يكون لي معك حديث وكلام")
        case .poem: """
             Turn what is said in the recording into two to four lines of new Arabic verse in Standard Arabic, with one metre and one rhyme, that say the same thing. \
            Each line on a line of its own. Keep names. Never copy lines of a known poem or song, invent no facts and do not answer.
            """
        case .dubbed: Self.said("a character in a dubbed cartoon or series (الدبلجة) would say it: clear, simple Standard Arabic, a little theatrical (حسنا، يا الهي، هيا بنا)", "حسنا اريد ان اتحدث معك غدا يا صديقي")
        case .bedouin: Self.dialect("the Bedouin Arabic of the desert tribes (ودي، وش علومك، يا طويل العمر، ارحبوا، باكر)", "a Bedouin", "ودي اسولف معك باكر")
        }
    }

    private static func said(_ how: String, _ example: String) -> String {
        """
         Write what is said in the recording as \(how). It may have been spoken in any dialect or language; write Arabic script only. \
        For example نحب نحكي معاك غدوة is \(example). \
        It stays the speaker's own message, in the first person if it was: keep the meaning, names, numbers and times. Only the manner changes: invent no facts and do not answer.
        """
    }

    private static func dialect(_ dialect: String, _ who: String, _ example: String) -> String {
        """
         Write what is said in the recording in \(dialect), the way \(who) would really text it to a friend. It may have been spoken in any dialect or language; write Arabic script only. \
        Change words and grammar, not only the spelling: nothing Tunisian may be left except names. For example نحب نحكي معاك غدوة is \(example). \
        Keep the meaning, the tone, names, numbers and times. Add nothing and do not answer.
        """
    }
}
