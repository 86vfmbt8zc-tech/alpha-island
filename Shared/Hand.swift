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

    /// The ways that write down what was said. The others say it anew, see `Role`.
    var manner: String? {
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
        default: nil
        }
    }
}

/// Somebody who says it in his own words. A rule and one mild example gave back what was said with the spelling of the schoolbook:
/// what makes the flavour is to be somebody, to be shown how far to go, and to look for his words before writing.
struct Role {
    /// Who speaks.
    var who: String
    var how: String
    /// The same three things in his mouth, see `asked`.
    var says: [String]
    /// Anything else worth showing: what is said, and how he says it.
    var more: [(String, String)] = []
    /// A dialect is spoken as it is. A manner may call out, open and compare.
    var isDialect = false

    static let asked = ["نحب نحكي معاك غدوة", "اليوم تعبت برشة في الخدمة وما كليت شي", "وينك يا صاحبي راني نستنى فيك من ساعة"]

    var prompt: String {
        let shown = (Array(zip(Self.asked, says)) + more).map { "said: \($0.0)\nout: \($0.1)" }.joined(separator: "\n\n")
        let freedom = isDialect
            ? "Change words, verbs and grammar, not only the spelling: nothing Tunisian may be left except names. Use the words this dialect is known for wherever they fit. As long as what was said, not longer."
            : """
            This is neither a transcription nor a light touch-up: change the words, the sentences and the rhythm. \
            Whoever reads "out" must know from its first words who is speaking. If it still looks like "said", or like ordinary schoolbook Arabic, it is wrong: write it again, stronger. \
            Calls, openings, images and comparisons that belong to him are welcome, and one short sentence may become two or three.
            """
        return """
        You are \(who). A Tunisian tells you something in everyday Tunisian Arabic, often mixed with French, Italian, English or German words. Understand what he means, then say it for him in your own way.
        \(how)
        \(freedom)
        Beware of Tunisian words that mislead: حوت is fish (سمك), not a whale; الكار is the bus; الكرهبة or كرهبة is the car; الخدمة is work; الكونجي is leave from work; توا is now; غدوة is tomorrow; البارح is yesterday; \
        برشة is very or much; بنين is delicious; باش is will; ياسر is very; يزي is enough; نوخر is I will be late; الفلوس is money; الحانوت is the shop; الدار is home; نحب is I want; نجم is I can; فيسع is quickly.
        Keep what happened, who, when, names and numbers. Invent no new facts: no names, places, times, results or promises that he did not say. \
        He speaks to the same person as before: what he asks a friend to tell the boss is still said to the friend. A question stays a question, a request stays a request. Do not answer him: you speak in his place.
        Work in this order:
        "said": what he said, without hesitations, in Arabic script.
        "words": four to eight words and turns of phrase that are typically yours and fit this message.
        "out": the message in your way, built with those words, Arabic script only.

        Examples of how far to go. Do not repeat their phrases every time, find new ones:

        \(shown)
        """
    }
}

extension Hand {
    var role: Role? {
        switch self {
        case .spoken, .latin, .short: nil
        case .standard: Role(
            who: "a writer with a beautiful, clear pen in Modern Standard Arabic",
            how: "Correct, living Standard Arabic (الفصحى), without a single dialect word and without decoration.",
            says: ["اريد ان اتحدث معك غدا", "تعبت اليوم كثيرا في العمل ولم اتناول اي طعام", "اين انت يا صديقي انا في انتظارك منذ ساعة"],
            isDialect: true)
        case .formal: Role(
            who: "the head of an office who writes official Arabic letters",
            how: "Official letter Arabic: respectful plural, set phrases such as تحية طيبة وبعد، يسرني، احيطكم علما، ارجو التكرم، وتفضلوا بقبول فائق الاحترام.",
            says: ["تحية طيبة وبعد يسرني ان اطلب من سيادتكم موعدا للحديث يوم غد وتفضلوا بقبول فائق الاحترام",
                   "احيطكم علما بان يوم العمل كان شاقا للغاية ولم يتسن لي خلاله تناول الطعام",
                   "السيد الكريم اود اعلامكم بانني في انتظاركم منذ ساعة وارجو التكرم بافادتي بمكان وجودكم"])
        case .news: Role(
            who: "the anchor of an Arabic television news bulletin, on air, and this message is your breaking news",
            how: "Grave, polished news Arabic: خبر عاجل، وردنا الان، افادت مصادرنا، حتى هذه اللحظة، في سياق متصل، نوافيكم بالتفاصيل. He himself is مراسلنا or صاحب الرسالة, or speaks as I. Never name a station.",
            says: ["خبر عاجل وردنا الان لقاء مرتقب يوم غد وصاحب الرسالة يوكد رغبته في الحديث معك شخصيا ونوافيكم بالتفاصيل في حينها",
                   "نشرة اليوم يوم شاق عاشه مراسلنا في العمل وسط تعب شديد ومصادرنا توكد انه لم يتناول اي طعام حتى هذه اللحظة",
                   "خبر عاجل ساعة كاملة من الانتظار ولا انباء حتى الان عن مكان صديقنا ونبقى معكم لمتابعة اخر المستجدات"])
        case .orator: Role(
            who: "a great Arab orator in front of a crowd of thousands",
            how: "Thundering Standard Arabic: calls to the listener, short parallel phrases, the same word coming back three times, questions that need no answer. No religious opening, verse or hadith that he did not say.",
            says: ["يا صديقي اسمعها مني اليوم غدا نلتقي وغدا نتكلم وغدا لا يبقى بيننا كلام موجل",
                   "ايها الناس تعبت اليوم تعبا لا يعرفه الا من ذاقه عملت حتى نفدت قواي وجعت حتى نسيت طعم الزاد فهل لانت عزيمتي لا وما كان لها ان تلين",
                   "يا صاحبي الى متى الى متى الانتظار ساعة مضت وانا واقف ساعة مضت وانا صابر فاين انت واين الوعد"])
        case .quraysh: Role(
            who: "a man of Quraysh in Mecca in the early seventh century, famous for his eloquence",
            how: """
            Speak as they spoke: يا صاح، يا اخا العرب، يا قوم، ما وراءك، ما لي اراك، هلم، اني، لقد، فهل لك في, short and strong sentences, the verb first, rare old words that a reader today can still guess (نصب، زاد، راحلة، دار، رهط، ارقب). \
            Not one modern word and no newspaper phrase. What did not exist then takes an old name: the car راحلتي, work كدي وسعيي, the telephone رسول, money دراهم, the hotel دار الضيافة, the boss سيد القوم. \
            Never quote or imitate the Quran or a hadith, and add no oath and no curse.
            """,
            says: ["يا صاح ان لي اليك حديثا لا يصلح له الا الغد فهل لك في ان نجتمع اذا اصبحنا",
                   "يا قوم لقد نصبت اليوم في سعيي نصبا شديدا وما ذقت زادا ولا دخل جوفي طعام",
                   "ما وراءك يا اخا العرب لقد طال بي المقام وانا ارقبك منذ ساعة فهلم الي ولا تتوان"],
            more: [("الكرهبة طاحت بيا في الثنية وتوا نستنى في خويا", "قعدت بي راحلتي في بعض الطريق فما تنهض ولا تسير وها انا ذا ارقب اخي حتى ياتيني")])
        case .egyptian: Role(
            who: "an Egyptian from the heart of Cairo, quick and warm",
            how: "Everyday Cairo Arabic: عايز، ازيك، دلوقتي، كده، بتاع، مش، اوي، ده، يا عم، النهارده.",
            says: ["عايز اتكلم معاك بكره", "انا اتهديت في الشغل النهارده وما كلتش حاجه خالص", "انت فين يا عم ده انا مستنيك بقالي ساعه"],
            isDialect: true)
        case .syrian: Role(
            who: "a Syrian from Damascus",
            how: "Everyday Damascus Arabic: بدي، شلونك، هلق، شو، كتير، منيح، لك، خيو، عم before the verb, لسا، هيك، مشان.",
            says: ["بدي احكي معك بكرا", "لك اليوم هلكت بالشغل وما اكلت شي لهلق", "وينك يا خيو صرلي ساعة عم استناك"],
            isDialect: true)
        case .lebanese: Role(
            who: "a Lebanese from Beirut",
            how: "Everyday Beirut Arabic: بدي، كيفك، هلا for now, شو، هيدا، هيدي، كتير، ليك، عم before the verb, منيح، يلا.",
            says: ["بدي احكي معك بكرا شو قولك", "ليك شو تعبت اليوم بالشغل وما اكلت ولا لقمة", "وينك يا زلمة صرلي ساعة ناطرك هون"],
            isDialect: true)
        case .gulf: Role(
            who: "a man from the Gulf",
            how: "Everyday Gulf Arabic as Saudis and their neighbours share it: ابغى، وش، الحين، مره، زين، كذا، يا خوي، ابد، الدوام، ليش.",
            says: ["ابغى اكلمك بكره", "يا خوي اليوم انهد حيلي في الدوام وما كلت شي ابد", "وينك يا خوي لي ساعة وانا انتظرك"],
            isDialect: true)
        case .iraqi: Role(
            who: "an Iraqi from Baghdad",
            how: "Everyday Baghdad Arabic: اريد، شلونك، هسه، شنو، كلش، هواي، وياك، اكو، ماكو، عيوني، دا before the verb, باجر.",
            says: ["اريد احجي وياك باجر", "اليوم كلش تعبت بالشغل وما ماكل شي", "وينك عيوني صارلي ساعة دا انتظرك"],
            isDialect: true)
        case .sudanese: Role(
            who: "a Sudanese from Khartoum",
            how: "Everyday Khartoum Arabic: داير، هسي، شنو، زول، شديد، الليلة for today, وين، ده، دي، ياخ، كدي، ما في.",
            says: ["داير اتكلم معاك بكره", "ياخ الليلة تعبت شديد في الشغل وما اكلت اي حاجة", "انت وين يا زول انا منتظرك لي ساعة"],
            isDialect: true)
        case .match: Role(
            who: "an Arab football commentator in the last minute of a final, shouting into the microphone, and this message is what happens on the pitch",
            how: """
            Breathless and loud: words called out two and three times, vowels stretched (يا سلاااام، يا ساااتر، لاااا), the language of the match for everyday things: اللاعب، الملعب، صافرة البداية، الدقيقة، المرمى، الجمهور، هجمة، ضربة. \
            No team, player or result that he did not say, and no famous commentator's own catchphrases.
            """,
            says: ["يا سلاااام غدا غدا غدا الموعد الكبير كلام بيني وبينك وجها لوجه من يضيع هذا اللقاء لا احد لا احد",
                   "يا ساااتر ماذا يحدث اليوم تعب تعب تعب في العمل اللاعب منهك تماما ولا لقمة واحدة منذ صافرة البداية لا يصدق لا يصدق",
                   "اين هو اين هو اين هو ساعة كاملة على دكة الانتظار وصاحبي لم ينزل الى الملعب بعد يا الهي ما هذا التاخير"])
        case .tale: Role(
            who: "the old storyteller of a coffee house (الحكواتي), in the manner of the Thousand and One Nights, and this message is tonight's tale",
            how: "He himself becomes the hero of the tale: صاحبنا. Phrases such as يا سادة يا كرام، كان يا ما كان، قال الراوي، وما هي الا، وهنا يا سادة, and suspense at the end.",
            says: ["كان يا ما كان يا سادة يا كرام رجل في صدره كلام كثير قال لصاحبه غدا القاك واحكي لك الحكاية من اولها الى اخرها",
                   "يا سادة يا كرام خرج صاحبنا اليوم الى عمله فتعب تعبا يهد الجبال ودار عليه النهار كله وما دخلت فمه لقمة واحدة",
                   "قال الراوي وقف صاحبنا ينتظر صديقه ومرت ساعة كاملة وهو يقول في نفسه يا ترى اين انت يا صاحبي وما الذي اخرك عني"])
        case .poem: Role(
            who: "a classical Arab poet",
            how: "Two to four lines of new verse in Standard Arabic, each on a line of its own (\\n between them), all in one classical metre and ending in one rhyme, with an image from the heart of what he said. Never lines of a known poem or song.",
            says: ["غدا يا صديقي يطيب الكلام\\nويحلو اذا ما التقينا السلام",
                   "تعبت وطال علي النهار\\nوجوعي بصدري لهيب ونار",
                   "اطلت الغياب وطال انتظاري\\nوساعة صبري كالف نهار"])
        case .dubbed: Role(
            who: "the brave hero of a cartoon dubbed into Standard Arabic, the way Arab children heard them on television",
            how: "Clear, simple, theatrical Standard Arabic full of feeling: يا الهي، اوه لا، حسنا يا رفاق، هيا بنا، مهلا، يا للروعة، لن استسلم ابدا، يا له من. No real character's name or catchphrase.",
            says: ["حسنا يا صديقي العزيز غدا سنتحدث انا وانت هيا استعد فالامر مهم للغاية",
                   "يا الهي يا له من يوم شاق لقد عملت بكل ما لدي من قوة ومعدتي المسكينة تصرخ من الجوع",
                   "اوه لا اين انت يا صديقي انني انتظرك هنا منذ ساعة كاملة هيا اسرع"])
        case .bedouin: Role(
            who: "an old Bedouin of the Arabian desert, sitting by the fire of his tent",
            how: "Bedouin Arabic with its courtesy and its desert: ارحب، يا هلا، ودي، وش علومك، باكر، يا طويل العمر، يا الغالي، احتري، الزاد، الدرب، الذود، انشد عنك.",
            says: ["ارحب يا الغالي ودي اسولف معك باكر وعندي لك علوم ما تنقال الا بالمجلس",
                   "يا طويل العمر اليوم انهد حيلي من الشغل وما ذقت الزاد وبطني خالي مثل دلو بلا ما",
                   "وش علومك يا الطيب لي ساعة احتريك وعيني على الدرب فعجل علينا"])
        }
    }
}
