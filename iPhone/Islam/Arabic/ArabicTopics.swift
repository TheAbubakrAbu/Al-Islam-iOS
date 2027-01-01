import SwiftUI

// MARK: - The searchable topics of the Arabic Alphabet screen

/// One thing the Arabic Alphabet screen offers besides a letter: an Explore tile, a shape page, the
/// hamzatul waSl page or one of its drills, a grammar page, a Reading Test tier, or a section the
/// list scrolls to. The screen's search used to know only letters and letter families, so "hamzatul
/// wasl" found the letter ٱ and not the section named for it (Abu, 2026-11-08: "I'll say hamzatul
/// wasl and only the letter will show up not the section"). Every topic row the screen draws has an
/// entry here, and the TOPICS result section is built from the matches.
struct ArabicTopic: Identifiable, Equatable {
    /// Where the topic sits: the shelf it is a tile on (the alphabet's grids, 2026-11-30), or the
    /// resource it moved to (Arabic Grammar, Quran Words, and Arabic Practice since 2026-12-01). The
    /// result row's eyebrow, and a search word in itself.
    enum Section: Equatable {
        case letters, marks, specialRules, shapes, numbers, practice, grammar, quranWords, readingTest

        var title: String {
            switch self {
            case .letters: return String(localized: "Letters")
            case .marks: return String(localized: "Marks")
            case .specialRules: return String(localized: "Special Rules")
            case .shapes: return String(localized: "Letter Shapes")
            case .numbers: return String(localized: "Numbers & Signs")
            case .practice: return String(localized: "Arabic Practice")
            case .grammar: return String(localized: "Grammar Course")
            case .quranWords: return String(localized: "Quran Words")
            case .readingTest: return String(localized: "Reading Test")
            }
        }
    }

    /// The `-arabicTopic` debug ids, so one switch serves the debug route and the search rows.
    let id: String
    let section: Section
    let title: String
    let caption: String
    /// The Arabic drawn in the row's badge.
    let specimen: String
    let face: ArabicTopicLinkLabel.Face
    /// The topic's OTHER names: the spellings and the Arabic a searcher may type for the thing
    /// itself ("Hamzat al-Wasl", "همزة الوصل"). They rank like the title.
    let aliases: [String]
    /// Words a searcher types for what the page is ABOUT, which the title and caption do not carry
    /// ("tanween" on the Tashkeel table). They rank a notch under a name.
    let keywords: [String]
    /// Everything the search matches against, folded ONCE here: the matcher runs on every keystroke,
    /// twice a body pass, over every topic.
    fileprivate let haystack: String

    init(id: String, section: Section, title: String, caption: String, specimen: String,
         face: ArabicTopicLinkLabel.Face = .reader, aliases: [String] = [], keywords: [String] = []) {
        self.id = id
        self.section = section
        self.title = title
        self.caption = caption
        self.specimen = specimen
        self.face = face
        self.aliases = aliases
        self.keywords = keywords
        haystack = ArabicTopicCatalog.fold(([title, caption, section.title, specimen] + aliases + keywords).joined(separator: " "))
    }

    /// How well the topic answers the query. A hit on a NAME (the title or an alias) outranks any hit
    /// on what the topic is about, whatever `SearchRank` thinks of each: "tanween" is the Tanween
    /// tier's name and only a word on the Tashkeel table. Within each band `SearchRank`'s own tiers
    /// (the whole name, its start, a word of it, inside it) order the hits. Zero when nothing matches.
    fileprivate func score(_ query: SearchRank.Query) -> Int {
        var named = 0
        for name in [title] + aliases {
            named = max(named, SearchRank.score(query, name: name))
        }
        if named > 0 { return 1000 + named }
        var about = 0
        for word in [caption, specimen] + keywords {
            about = max(about, SearchRank.score(query, name: word))
        }
        return about
    }
}

enum ArabicTopicCatalog {
    /// Hamzatul waSl's spellings: the page's other names, and words about each of its three drills,
    /// so any of them finds all four.
    private static let waslNames = [
        "Hamzatul WaSl", "Hamzat al-WaSl", "Hamzat ul Waṣl", "Hamzat al Waṣl", "Hamzah al-Waṣl", "Hamzah al-Waṣl",
        "Waṣl", "Waṣla", "Waṣlah", "Connecting Hamzah", "Joining Hamzah", "Silent Alif", "Alif Waṣl",
        "همزة الوصل", "ٱ",
    ]

    static let families = ArabicTopic(
        id: "families", section: .letters,
        title: String(localized: "Letter Families"), caption: String(localized: "Makhaarij, sifaat, rules"),
        specimen: "ص س ز",
        aliases: ["Makharij", "Sifaat", "Letter Groups", "مخارج", "صفات"],
        keywords: ["makhraj", "sifat", "articulation", "qualities", "tajweed rules", "groups",
                   "heavy", "light", "sun letters", "moon letters", "qalqalah", "noon sakinah", "meem sakinah", "أحكام"])

    static let soundAlikes = ArabicTopic(
        id: "soundAlikes", section: .letters,
        title: String(localized: "Sound-Alikes"), caption: String(localized: "Pairs people mix up"),
        specimen: "س ص",
        aliases: ["Sound Alikes", "Similar Sounds", "Confused Letters"],
        keywords: ["pairs", "mix up", "minimal pairs"])

    static let readingTest = ArabicTopic(
        id: "readingTest", section: .practice,
        title: String(localized: "Reading Test"), caption: String(localized: "21 tiers \u{00B7} letter quiz"),
        specimen: "بَ",
        aliases: ["Qaidah", "Qaida", "Noorani Qaidah"],
        keywords: ["test", "quiz", "tiers", "ladder", "reading", "practice", "placement", "find my level", "speed round"])

    static let quiz = ArabicTopic(
        id: "quiz", section: .readingTest,
        title: String(localized: "Letter Quiz"),
        caption: String(localized: "Name a letter, find it, read its joined form, place its family, or pick the one you hear. Ten questions a round."),
        specimen: "ب",
        keywords: ["quiz", "test", "letters", "listen", "forms", "practice"])

    static let tashkeel = ArabicTopic(
        id: "tashkeel", section: .marks,
        title: String(localized: "Tashkeel"), caption: String(localized: "Every mark on every letter"),
        specimen: "\u{0628}\u{064E}",
        aliases: ["Tashkil", "Harakat", "Harakaat", "Diacritics", "تشكيل", "حركات"],
        keywords: ["haraka", "vowels", "marks", "fatha", "kasra", "damma", "sukoon", "sukun",
                   "shaddah", "shadda", "tanween", "tanwin", "madd", "dagger alif", "تنوين", "شدة", "سكون"])

    static let defaultTashkeel = ArabicTopic(
        id: "defaultTashkeel", section: .marks,
        title: String(localized: "Default Tashkeel"), caption: String(localized: "Which mark a letter carries"),
        specimen: "\u{0628}\u{064F}",
        aliases: ["Default Marks"],
        keywords: ["unmarked", "forced marks", "no marks", "bare text", "which vowel"])

    static let basics = ArabicTopic(
        id: "basics", section: .grammar,
        title: String(localized: "Basic Grammar"), caption: String(localized: "Gender, duals, plurals, and case endings"),
        specimen: "ال",
        aliases: ["Grammar", "Nahw", "نحو"],
        keywords: ["gender", "dual", "plural", "case", "i'raab", "iraab", "irab", "masculine", "feminine",
                   "idafa", "idaafah", "إعراب"])

    static let baaHaa = ArabicTopic(
        id: "baaHaa", section: .shapes,
        title: String(localized: "Baa on Haa"), caption: String(localized: "One shape, fifteen pairs"),
        specimen: BaaHaaShapesView.skeleton, face: .uthmani,
        aliases: ["Baa Haa", "Ba Ha", "بح"],
        keywords: ["shapes", "ligature", "stacked", "بحـ"])

    static let laamAlif = ArabicTopic(
        id: "laamAlif", section: .shapes,
        title: String(localized: "Laam Alif"), caption: String(localized: "The compulsory ligature"),
        specimen: LaamAlifShapesView.skeleton,
        aliases: ["Lam Alif", "Laam-Alif", "Lam-Alif", "لا", "لام ألف"],
        keywords: ["ligature", "laa"])

    static let maqsurahYaa = ArabicTopic(
        id: "maqsurahYaa", section: .shapes,
        title: String(localized: "Alif MaqSoorah or Yaa"), caption: String(localized: "One shape at the end, two letters"),
        specimen: MaqsurahOrYaaView.specimen, face: .dotted,
        aliases: ["Alif Maqsurah", "Alif Maqsura", "Maqsurah", "Maqsoorah", "Maqsura", "Maqsoora", "ألف مقصورة"],
        keywords: ["yaa", "ya", "dotless yaa", "ى", "ي", "ياء"])

    static let wasl = ArabicTopic(
        id: "wasl", section: .marks,
        title: String(localized: "Hamzatul WaSl"), caption: String(localized: "The hamza you only say at a start"),
        specimen: HamzatulWaslView.specimen, face: .uthmani,
        aliases: waslNames,
        keywords: ["tanween", "start vowel", "article", "al", "ibn", "ism", "two hamzas", "hamzatul qat'",
                   "hamzat al-qat", "qat", "qata", "همزة القطع"])

    /// The mushaf's small letters, one page for all of them (Abu, 2026-12-25: "one section for letter on
    /// letters"): the Marks shelf's sixth tile, after Hamzatul WaSl.
    static let smallLetters = ArabicTopic(
        id: "smallLetters", section: .marks,
        title: String(localized: "Small Letters"), caption: String(localized: "The little letters written on other letters"),
        specimen: SmallLettersView.specimen, face: .uthmani,
        aliases: ["Letters on Letters", "Little Letters", "Miniature Letters", "الحروف الصغيرة"],
        keywords: ["small seen", "small sin", "small meem", "small noon", "small waw", "small yaa", "dagger alif",
                   "alif saghirah", "alif sagheerah", "alif sagheera", "musaytirun", "musaytiroon", "al-musaytirun",
                   "silah", "sakt", "no seat", "hamza on the line", "khalil", "maghribi", "warsh dot",
                   "ألف صغيرة", "ألف خنجرية", "المصيطرون", "بصطة"])

    /// Which letter carries a hamza and why (Abu, 2026-12-29: "Explain in Arabic alphabet why Hamza on waw and
    /// yaa and alif and normal exist"): the Letters shelf's fourth tile, beside the vowel letters it borrows.
    static let hamzaSeats = ArabicTopic(
        id: "hamzaSeats", section: .letters,
        title: String(localized: "Seats of the Hamzah"), caption: String(localized: "Why it sits on an alif, a wāw or a yāʾ"),
        specimen: HamzaSeatsView.specimen, face: .uthmani,
        aliases: ["Hamza", "Hamzah", "Hamza Seats", "Hamza on Waaw", "Hamza on Yaa", "Hamza on Alif", "همزة", "كرسي الهمزة",
                  "الهمزة المتوسطة", "الهمزة المتطرفة"],
        keywords: ["seat", "chair", "hamza on waw", "hamza on ya", "hamza rule", "spelling", "how many hamzas",
                   "fatha in the middle", "أ", "إ", "ؤ", "ئ", "ء", "ـٔ"])

    /// A waaw that became a yaa and one that is only spelled (Abu, 2026-12-29: "Explain why for qaffayna and
    /// salaah the waw is replaced with yaa or alif"): beside Alif Maqsurah or Yaa on the Shapes shelf.
    static let waawChanges = ArabicTopic(
        id: "waawChanges", section: .shapes,
        title: String(localized: "When a Wāw Changes"), caption: String(localized: "Qaffaynā, aṣ-ṣalāh and words like them"),
        specimen: WaawChangesView.specimen, face: .uthmani,
        aliases: ["Waw Changes", "Waaw Changes", "Qaffayna", "Salah Spelling", "قفينا", "الصلوة", "الصلاة"],
        keywords: ["waw to yaa", "waw to alif", "waaw becomes yaa", "zakah", "hayah", "riba", "spelled with waw",
                   "weak letter", "tafkheem", "الزكوة", "الحيوة", "الربوا", "إبدال"])

    static let pronouns = ArabicTopic(
        id: "pronouns", section: .grammar,
        title: ArabicGrammarTopic.pronouns.title, caption: ArabicGrammarTopic.pronouns.caption,
        specimen: ArabicGrammarTopic.pronouns.specimen,
        aliases: ["Pronouns", "Endings", "ضمائر", "ضمير"],
        keywords: ["pronoun", "suffix", "suffixes", "huwa", "hiya", "anta", "anti", "ana", "nahnu", "hum",
                   "attached", "possessive"])

    static let noun = ArabicTopic(
        id: "noun", section: .grammar,
        title: ArabicGrammarTopic.noun.title, caption: ArabicGrammarTopic.noun.caption,
        specimen: ArabicGrammarTopic.noun.specimen,
        aliases: ["Noun", "Ism", "اسم"],
        keywords: ["nouns", "i'raab", "iraab", "irab", "case endings", "nominative", "accusative", "genitive",
                   "damma", "dammatayn", "tanween", "إعراب"])

    static let plurals = ArabicTopic(
        id: "plurals", section: .grammar,
        title: ArabicGrammarTopic.plurals.title, caption: ArabicGrammarTopic.plurals.caption,
        specimen: ArabicGrammarTopic.plurals.specimen,
        aliases: ["Plurals", "Plural", "Jam'", "Jam", "جمع", "جموع"],
        keywords: ["dual", "duals", "muthanna", "sound plural", "broken plural", "masculine plural", "feminine plural",
                   "sound masculine", "sound feminine", "taksir", "jam' taksir", "salim", "saalim", "oona", "eena",
                   "aat", "men", "women", "مثنى", "جمع المذكر السالم", "جمع المؤنث السالم", "جمع التكسير"])

    static let verb = ArabicTopic(
        id: "verb", section: .grammar,
        title: ArabicGrammarTopic.verb.title, caption: ArabicGrammarTopic.verb.caption,
        specimen: ArabicGrammarTopic.verb.specimen,
        aliases: ["Verb", "Fi'l", "فعل"],
        keywords: ["verbs", "fil", "fiil", "past", "present", "command", "imperative", "tense"])

    static let harf = ArabicTopic(
        id: "harf", section: .grammar,
        title: ArabicGrammarTopic.harf.title, caption: ArabicGrammarTopic.harf.caption,
        specimen: ArabicGrammarTopic.harf.specimen,
        aliases: ["Harf", "Particles", "حرف"],
        keywords: ["huruf", "particle", "preposition", "prepositions", "little words", "fi", "min", "wa", "la", "حروف"])

    /// The digits and the mushaf's signs: sections under the letters until 2026-11-30, pages of their
    /// own since, opened from the NUMBERS & SIGNS shelf (`ArabicNumbersView`, `QuranSignsView`).
    static let numbers = ArabicTopic(
        id: "numbers", section: .numbers,
        title: String(localized: "Arabic Numbers"), caption: String(localized: "The digits, and counting past ten"),
        // Plain face: the mushaf faces draw bare digits inside an ayah-end ornament.
        specimen: "\u{0661}\u{0662}\u{0663}", face: .plain,
        aliases: ["Numbers", "Digits", "Numerals", "أرقام"],
        keywords: ["number", "counting", "arabic-indic", "zero", "one", "ten", "eleven", "twenty", "hundred", "thousand",
                   "٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩", "عدد"])

    static let signs = ArabicTopic(
        id: "signs", section: .numbers,
        title: String(localized: "Quran Signs"), caption: String(localized: "The stop and pause marks of the mushaf"),
        specimen: "مـ",
        aliases: ["Waqf Signs", "Stop Signs", "Pause Marks", "Signs", "علامات الوقف", "وقف"],
        keywords: ["waqf", "stops", "pause", "pauses", "mushaf marks", "sajdah", "ruku"] + StopSignInfo.all.map(\.title))

    /// The letters other languages added to the script, a tile on the NUMBERS & SIGNS shelf since
    /// 2026-12-01 (Abu: "For numbers and signs also put non Arabic letters"). Their section still
    /// closes the alphabet; the tile is the short way to them (`NonArabicLettersView`).
    static let nonArabicLetters = ArabicTopic(
        id: "nonArabicLetters", section: .numbers,
        title: String(localized: "Non-Arabic Letters"),
        caption: String(localized: "Letters other languages added"),
        // Plain face: the mushaf faces have none of these letters.
        specimen: "\u{067E}\u{2009}\u{0686}\u{2009}\u{06AF}", face: .plain,
        aliases: ["Non Arabic Letters", "Persian Letters", "Urdu Letters", "Extra Letters"],
        keywords: ["persian", "urdu", "farsi", "kurdish", "pashto", "uyghur", "ottoman", "turkish",
                   "pe", "che", "gaaf", "zhe", "ve", "ng", "پ", "چ", "گ", "ژ", "ڤ", "ڭ",
                   "punjabi", "retroflex", "small taa", "nun ghunna", "do chashmi he", "bari ye",
                   "ٹ", "ڈ", "ڑ", "ں", "ھ", "ے"])

    // MARK: The alphabet's shelves

    /// One titled grid of tiles: a section of the alphabet's Learn side on the phone, the top of the
    /// alphabet on the watch.
    struct Shelf: Identifiable {
        let section: ArabicTopic.Section
        let systemImage: String
        let topics: [ArabicTopic]

        var id: String { section.title }
    }

    /// Everything that is not a letter, as grids above the letters (Abu, 2026-11-30: "Grab all the
    /// stuff after Arabic letters and put it above at the top. But organize them and make them pretty
    /// and make them grid"). It used to be one Explore shelf, then a link-row section each further
    /// down the page under the letters, where nobody scrolled. The grammar and Quran Words left the
    /// screen the same day for Islam resources of their own. The practice stayed a day longer ("leave
    /// that in Arabic"), then left too (Abu, 2026-12-01: "Arabic alphabet practice should be its own
    /// Islamic resource"; `ArabicPracticeView`). What the watch does not have is left out, and a shelf
    /// left empty is not drawn. On the phone the shelves moved behind the Learn side of the alphabet's
    /// Letters | Learn switch on 2026-12-08 (`ArabicView.learnSections`): four shelves of small tiles
    /// above the letters were "messy and chopped and ugly and overwhelming".
    static let shelves: [Shelf] = [
        Shelf(section: .letters, systemImage: HeaderSymbol.arabicLetters, topics: letterTopics),
        Shelf(section: .marks, systemImage: HeaderSymbol.marks, topics: markTopics),
        Shelf(section: .shapes, systemImage: "square.on.circle", topics: shapes),
        Shelf(section: .numbers, systemImage: HeaderSymbol.arabicNumbers, topics: [numbers, signs, nonArabicLetters]),
    ].filter { !$0.topics.isEmpty }

    /// The letters' own families and look-alikes, the three that are vowels as well, and what the hamza sits on.
    private static let letterTopics: [ArabicTopic] = {
        var topics = [families, soundAlikes]
        #if os(iOS)
        topics.append(vowelLetters)
        #endif
        topics.append(hamzaSeats)
        return topics
    }()

    /// The marks, then the one Special Rules page (the fourth Marks button of the Learn side since the
    /// 2026-12-08 redesign; a wide tile at the shelf's end before it). Each special rule is
    /// read off a mark of its own, and the Hamzatul WaSl tile leads into its exceptions (Abu,
    /// 2026-12-08: "add a special rules things like the ishmaam the imaalah and hamzatul wasl against
    /// the norm ... put it as an arabic alphabet section"). The nine were a shelf of their own under
    /// this one for a day, then moved behind the one tile ("put speical rules all in one navigation
    /// detail"): three rows of them pushed the shapes and the numbers off the screen.
    private static let markTopics: [ArabicTopic] = {
        var topics = [tashkeel, defaultTashkeel]
        #if os(iOS)
        topics.append(tanweenShapes)
        #endif
        topics.append(wasl)
        topics.append(smallLetters)
        #if os(iOS)
        topics.append(specialRules)
        #endif
        return topics
    }()

    static let shapes: [ArabicTopic] = [baaHaa, laamAlif, maqsurahYaa, waawChanges]

    /// The places Hafs reads against its own rules (`SpecialRule`), a page each, the tiles of the
    /// Special Rules page (`SpecialRulesView`): the phone's.
    static let specialRuleTopics: [ArabicTopic] = {
        #if os(iOS)
        return SpecialRule.allCases.map(\.topic)
        #else
        return []
        #endif
    }()

    /// What is done rather than read, the Arabic Practice resource's pages (2026-12-01): the test,
    /// then the drills in the order their pages come on the alphabet's shelves, then the tongue
    /// twisters. Phone screens, all of them.
    static let practiceTopics: [ArabicTopic] = {
        #if os(iOS)
        return [readingTest] + writingTopics + drills + tongueTwisterTopics
        #else
        return []
        #endif
    }()

    /// Writing the letters with a finger (2026-12-24), after the test that reads them: the phone's.
    #if os(iOS)
    static let tracing = ArabicTopic(
        id: "tracing", section: .practice,
        title: String(localized: "Trace the Letters"),
        caption: String(localized: "Write each letter with your finger, stroke by stroke"),
        specimen: LetterTracingView.specimen, face: .uthmani,
        aliases: ["Letter Tracing", "Writing Practice", "Handwriting", "Write the Letters", "كتابة الحروف", "الخط العربي", "تعلم الكتابة"],
        keywords: ["trace", "tracing", "write", "writing", "handwriting", "stroke", "stroke order", "strokes", "pen", "finger",
                   "naskh", "calligraphy", "khatt", "draw", "forms", "shapes", "كتابة", "خط", "رسم"])

    static let writingTopics: [ArabicTopic] = [tracing]
    #else
    static let writingTopics: [ArabicTopic] = []
    #endif

    /// The drills between the Reading Test and the tongue twisters: one skill each. Letter
    /// Combinations is not one of them: it lives inside Tongue Twisters (2026-12-13).
    static let drills: [ArabicTopic] = {
        #if os(iOS)
        return [vowelPractice] + waslDrills
        #else
        return []
        #endif
    }()

    #if os(iOS)
    static let vowelLetters = ArabicTopic(
        id: "vowelLetters", section: .letters,
        title: String(localized: "Vowel Letters"),
        caption: String(localized: "When alif, waaw and yaa are vowels, and when consonants"),
        // The reader's face, as the page draws its three letters (2026-12-01).
        specimen: VowelLettersView.specimen, face: .reader,
        aliases: ["Huroof al-Madd", "Huruf al-Madd", "Madd Letters", "حروف المد", "حروف العلة"],
        keywords: ["long vowels", "alif waaw yaa", "alif waw ya", "vowel or consonant", "consonant", "leen", "soft letters"])

    /// Stacked and staggered tanween and the small meem (`TanweenShapesView`, Abu, 2026-12-13: "a section
    /// in Arabic alphabet explaining the difference between staggered and unstaggered tanween"): a MARKS
    /// tile after Default Tashkeel, the phone's.
    static let tanweenShapes = ArabicTopic(
        id: "tanweenShapes", section: .marks,
        title: String(localized: "Two Kinds of Tanween"),
        caption: String(localized: "Stacked or staggered, and what each means"),
        specimen: TanweenShapesView.specimen, face: .uthmani,
        aliases: ["Stacked Tanween", "Staggered Tanween", "Tanween Shapes", "Tanween Mutaraakib", "Tanween Mutataabi",
                  "Open Tanween", "تنوين متراكب", "تنوين متتابع", "التنوين المتراكب", "التنوين المتتابع"],
        keywords: ["tanween", "tanwin", "nunation", "stacked", "staggered", "unstaggered", "slanted", "offset",
                   "idhaar", "idghaam", "ikhfaa", "iqlaab", "small meem", "noon sakin", "تنوين"])

    /// The page the nine special rules sit on (`SpecialRulesView`, 2026-12-08), the last tile of the
    /// MARKS shelf: the phone's, like the rule pages. Its specimen is the one imaalah of Hafs.
    static let specialRules = ArabicTopic(
        id: "specialRules", section: .marks,
        title: ArabicTopic.Section.specialRules.title,
        caption: String(localized: "Where Hafs reads against the norm"),
        specimen: SpecialRule.imaalah.specimen, face: .uthmani,
        aliases: ["Special Words", "Against the Norm", "Hafs Exceptions", "Exceptions"],
        keywords: ["hafs", "exception", "special", "irregular", "rules"])

    static let quranLettersID = "quranLetters"

    /// The letters of the Quran in pictures (a chart on 2026-12-07, the pictures on 2026-12-16): the
    /// phone's. The door at the top of the Learn side, so no pill of its own; a search still finds it.
    static let quranLetters = ArabicTopic(
        id: quranLettersID, section: .letters,
        title: String(localized: "Letters in the Quran"),
        caption: String(localized: "How often each of the 28 is written"),
        specimen: "ا ل ن",
        aliases: ["Letter Frequency", "Letter Counts", "Quran Letters", "عدد الحروف"],
        keywords: ["frequency", "count", "how many", "most common letter", "statistics", "numbers", "chart",
                   "heavy letters", "tafkheem", "mouth", "ayah endings", "rhyme", "root pairs", "pictures", "treemap"])

    /// Rows of look-alike letters joined, a mark on each (2026-12-12, from a primer's HURUF KOMBINASI
    /// page): `LetterCombinationsView`. A door inside Tongue Twisters, its warm-up (Abu, 2026-12-13:
    /// "add it to tongue twisters"), with no tile of its own; a search still finds it.
    static let letterCombinations = ArabicTopic(
        id: "letterCombinations", section: .practice,
        title: String(localized: "Letter Combinations"),
        caption: String(localized: "Look-alike letters joined, a mark on each"),
        specimen: LetterCombinationsView.specimen, face: .reader,
        aliases: ["Huruf Kombinasi", "Mixed Letters", "Joined Letters", "حروف مركبة", "الحروف المركبة"],
        keywords: ["combination", "combinations", "mixed", "joined", "look alike", "sound alike", "qalqalah", "heavy", "throat", "dots", "harakat", "tashkeel",
                   "fluency", "qaidah", "iqra", "qiraati", "drill", "practice", "read", "letters"])

    static let vowelPractice = ArabicTopic(
        id: "vowelPractice", section: .practice,
        title: VowelOrConsonantPracticeView.title(for: nil),
        caption: String(localized: "Is the tinted letter a vowel or a consonant?"),
        specimen: VowelLetterRoles.waaw, face: .reader,
        keywords: ["vowel", "consonant", "practice", "drill", "quiz", "alif", "waaw", "yaa"])

    /// The three drills, from the practice screen's own modes.
    static let waslDrills: [ArabicTopic] = HamzatulWaslPracticeView.Mode.allCases.map { mode in
        let own: [String]
        switch mode {
        case .start: own = ["start on it", "which vowel", "a i u", "fatha kasra damma", "start"]
        case .tanween: own = ["tanween", "tanwin", "noon", "nun", "kasra", "join", "تنوين"]
        case .readOn: own = ["read on", "read it on", "join", "long vowel", "sukoon", "tanween", "vowel"]
        }
        return ArabicTopic(id: "wasl" + mode.rawValue.prefix(1).uppercased() + mode.rawValue.dropFirst(), section: .practice,
                           title: mode.title, caption: mode.caption, specimen: mode.specimen, face: .uthmani,
                           keywords: waslNames + ["practice", "drill", "exercise", "quiz"] + own)
    }

    /// Every tier of the Reading Test, so "tanween" also finds the tier that drills it.
    static let readingTiers: [ArabicTopic] = ReadingTier.all.map { tier in
        ArabicTopic(id: "tier:" + tier.id, section: .readingTest,
                    title: tier.title, caption: tier.summary, specimen: tier.specimen,
                    face: tier.display == .unmarked ? .dotted : .reader,
                    aliases: [tier.arabic],
                    keywords: ["tier", "reading test", "level"] + (tier.feature.map { [$0] } ?? []))
    }
    #else
    static let waslDrills: [ArabicTopic] = []
    static let readingTiers: [ArabicTopic] = []
    #endif

    static let grammar: [ArabicTopic] = [pronouns, noun, plurals, verb, harf]

    /// Every lesson of the Arabic Grammar course in its order, then Grammar Terms (2026-12-12): title,
    /// caption and specimen from `ArabicGrammarTopic`, its Arabic name an alias, its keywords. The five
    /// with entries above, and Basic Grammar's (folded into The Last Mark), add their aliases and
    /// keywords. The alphabet's search still finds every one of them.
    static let grammarShelf: [ArabicTopic] = ArabicGrammarTopic.allCases.map { topic in
        let madeID = topic == .endings ? basics.id : topic.rawValue
        let made = ([basics] + grammar).first { $0.id == madeID }
        return ArabicTopic(id: topic.rawValue, section: .grammar, title: topic.title, caption: topic.caption,
                           specimen: topic.specimen, aliases: [topic.arabic] + (made?.aliases ?? []),
                           keywords: topic.keywords + (made?.keywords ?? []))
    }

    /// The Quran's most common words (2026-11-16), after the grammar pages: the phone's, and only
    /// where the Quran ships (its rows open the Word Study card).
    #if os(iOS) && HAS_QURAN
    static let quranWords = ArabicTopic(
        id: "quranWords", section: .quranWords,
        title: String(localized: "Quran Words"),
        caption: String(localized: "The 500 most common words, four in five of what you recite"),
        specimen: "قَالَ", face: .uthmani,
        aliases: ["Quran Vocabulary", "Common Words", "مفردات القرآن", "كلمات القرآن"],
        keywords: ["vocabulary", "words", "most common", "frequency", "lemma", "root", "roots",
                   "meaning", "understand", "learn words", "flashcards", "quiz", "test"])

    /// Every root and every dictionary word (2026-12-31), behind Quran Words.
    static let quranRoots = ArabicTopic(
        id: "quranRoots", section: .quranWords,
        title: String(localized: "All Roots and Words"),
        caption: String(localized: "Every root and dictionary word of the Quran, the most common first"),
        specimen: "ك ت ب", face: .uthmani,
        aliases: ["Quran Roots", "Root Meanings", "All Roots", "All Words", "Quran Dictionary", "جذور القرآن", "الجذور"],
        keywords: ["root", "roots", "meaning", "meanings", "dictionary", "lexicon", "lemma", "words", "most common", "frequency",
                   "two letters", "three letters", "four letters", "triliteral", "quadriliteral", "jidhr"])

    static let quranWordsTopics: [ArabicTopic] = [quranWords, quranRoots]
    #else
    static let quranWordsTopics: [ArabicTopic] = []
    #endif

    /// Tongue twisters for the letters people mix up (2026-11-17), after Quran Words: the phone's.
    #if os(iOS)
    static let tongueTwisters = ArabicTopic(
        id: "tongueTwisters", section: .practice,
        title: String(localized: "Tongue Twisters"),
        caption: String(localized: "The letters people mix up, said fast"),
        specimen: TongueTwistersView.specimen,
        aliases: ["Tongue Twister", "Twisters", "جمل صعبة النطق", "تمارين النطق", "شقشق الشوق"],
        keywords: ["fast", "pronunciation", "practice", "drill", "exercise", "makhraj", "makharij", "letters",
                   "sound alikes", "tanaafur", "tanafur", "balagha", "fun", "say it fast"])

    static let tongueTwisterTopics: [ArabicTopic] = [tongueTwisters]
    /// Pages reached from inside Tongue Twisters, found by a search all the same.
    static let insideTongueTwisters: [ArabicTopic] = [letterCombinations]
    #else
    static let tongueTwisterTopics: [ArabicTopic] = []
    static let insideTongueTwisters: [ArabicTopic] = []
    #endif

    /// Every topic, in the order the screen shows them: a tie in the ranking keeps this order. The
    /// practice, the grammar pages and Quran Words are resources of their own now, but a search here
    /// still finds them: the row opens the page all the same.
    static let all: [ArabicTopic] = {
        var topics = shelves.flatMap(\.topics)
        // Behind the one Special Rules tile, but each found by its own name.
        topics += specialRuleTopics
        topics += practiceTopics
        topics += insideTongueTwisters
        #if os(iOS)
        topics.append(quranLetters)
        #endif
        topics += grammarShelf
        topics += quranWordsTopics
        #if os(iOS)
        topics += [quiz]
        #endif
        topics += readingTiers
        return topics
    }()

    static func topic(id: String) -> ArabicTopic? { all.first { $0.id == id } }

    /// The search fold both sides go through: accents off the Latin, then the app's search fold
    /// (case, Arabic marks and letter forms, joiners as word breaks).
    static func fold(_ text: String) -> String {
        SearchRank.fold(text.foldingLatinDiacritics)
    }

    /// The topics whose words carry EVERY word of the query, the ones named for it first. Three
    /// characters before anything answers ("ba" would list half the screen above the letters it
    /// names), two when the query is Arabic.
    ///
    /// `ArabicTopic.score`, with one rule of this screen's on top: a Reading Test tier ranks a notch
    /// under the screen's own sections, so "hamzat al-wasl", the tier's exact title and the page's
    /// other spelling, still leads with the page. Ties keep the order the screen shows them in.
    static func matching(_ text: String) -> [ArabicTopic] {
        let folded = fold(text)
        guard let query = SearchRank.Query(folded) else { return [] }
        // Each word the reader's way or the app's: "tanween" and "tanwin" are the same page.
        let terms = query.terms.map { term in LatinSpelling.alternatives(of: term) }
        // The names are written the app's way, so a name is met in either spelling.
        let queries = [query] + LatinSpelling.alternatives(of: folded).dropFirst().compactMap { SearchRank.Query($0) }
        let minimum = folded.containsArabicScript ? 2 : 3
        guard folded.replacingOccurrences(of: " ", with: "").count >= minimum else { return [] }
        var scored: [(topic: ArabicTopic, score: Int, order: Int)] = []
        for (order, topic) in all.enumerated() {
            let haystack = topic.haystack
            guard terms.allSatisfy({ haystack.containsAny(of: $0) }) else { continue }
            var score = queries.map(topic.score).max() ?? 0
            if topic.section == .readingTest { score -= 50 }
            scored.append((topic, score, order))
        }
        return scored
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.order < $1.order }
            .map(\.topic)
    }
}

// MARK: - Opening a topic

/// The page a topic id opens: the one switch behind the shelf tiles, the search rows and the
/// `-arabicTopic` debug route.
struct ArabicTopicDestination: View {
    let id: String

    var body: some View {
        // A grammar page opens with Previous | Next through the resource's pages, from anywhere.
        if let grammar = ArabicGrammarTopic.named(id) {
            grammar.pagedDestination
        } else {
            #if os(iOS)
            // Every page here shares its link (`arabic=`), as a grammar page does; Quran Words is a
            // resource with its own.
            if id == "quranWords" {
                other
            } else {
                other.pageBarShare(.arabicTopic(id))
            }
            #else
            other
            #endif
        }
    }

    @ViewBuilder
    private var other: some View {
        switch id {
        case "families": LetterFamiliesView()
        case "soundAlikes": SoundAlikeLettersView()
        case "tashkeel": TashkeelLettersView()
        case "defaultTashkeel": DefaultTashkeelView()
        case "baaHaa": BaaHaaShapesView()
        case "laamAlif": LaamAlifShapesView()
        case "maqsurahYaa": MaqsurahOrYaaView()
        case "wasl": HamzatulWaslView()
        case "smallLetters": SmallLettersView()
        case "hamzaSeats": HamzaSeatsView()
        case "waawChanges": WaawChangesView()
        case "numbers": ArabicNumbersView()
        case "signs": QuranSignsView()
        case "nonArabicLetters": NonArabicLettersView()
        #if os(iOS)
        case "readingTest": ReadingTestView()
        case "quiz": LetterQuizView()
        case "waslStart": HamzatulWaslPracticeView(mode: .start)
        case "waslTanween": HamzatulWaslPracticeView(mode: .tanween)
        case "waslReadOn": HamzatulWaslPracticeView(mode: .readOn)
        case "vowelLetters": VowelLettersView()
        case "quranLetters": QuranLettersView()
        case "vowelPractice": VowelOrConsonantPracticeView(letter: nil)
        case "tracing": LetterTracingView()
        case "tongueTwisters": TongueTwistersView()
        case "letterCombinations": LetterCombinationsView()
        case "specialRules": SpecialRulesView()
        case "tanweenShapes": TanweenShapesView()
        case let special where SpecialRule(topicID: special) != nil:
            if let rule = SpecialRule(topicID: special) {
                SpecialRuleView(rule: rule)
            }
        #if HAS_QURAN
        case "quranWords": QuranWordsView()
        case "quranRoots": QuranLexiconView().rootForScreenshots()
        #endif
        case let tier where tier.hasPrefix("tier:"):
            if let tier = ReadingTier.all.first(where: { $0.id == String(tier.dropFirst("tier:".count)) }) {
                ReadingTierView(tier: tier)
            }
        #endif
        default: EmptyView()
        }
    }
}
