import SwiftUI

// The Arabic Grammar course (Docs/Product/Grammar Course Design.md, 2026-12-12): 35 lessons in 8
// chapters, in teaching order, then Grammar Terms. `ArabicGrammarTopic` stays the id every link, the
// alphabet's shelf, reminders and favorites use; each old page id maps to its lesson (`named(_:)`).
// A lesson's content is data in its chapter's file (GrammarCh1FirstSteps.swift to GrammarCh8Quran.swift);
// a lesson without data yet opens its old page. Phone and watch.

/// One lesson of the Arabic Grammar course, in teaching order (`lessons`), then Grammar Terms.
enum ArabicGrammarTopic: String, CaseIterable, Identifiable {
    // 1 First Steps
    case overview, wordKinds, roots, endings
    // 2 The Noun
    case gender, plurals, brokenPlurals, definite, noun, diptotes, fiveNouns
    // 3 Pronouns and Pointing
    case pronouns, attachedPronouns, pointing
    // 4 Little Words
    case harf, andThenNot
    // 5 The Verb
    case verb, present, moods, verbForms, weakVerbs, derived
    // 6 The Sentence
    case nominal, verbal, idaafah, adjectives, kaana, inna
    // 7 Saying More
    case objects, haalTamyeez, exception, negation, conditional
    // 8 Reading the Quran. `inNumbers`, not `numbers`: the alphabet already has a "numbers" topic, and
    // the two share an id space.
    case faatiha, inNumbers
    // Quick Reference, not a lesson.
    case terms

    var id: String { rawValue }

    /// The 35 lessons in teaching order (everything but Grammar Terms).
    static let lessons: [ArabicGrammarTopic] = allCases.filter { $0 != .terms }

    /// The chapter the lesson sits in; nil for Grammar Terms.
    var chapter: GrammarChapter? {
        switch self {
        case .overview, .wordKinds, .roots, .endings: return .firstSteps
        case .gender, .plurals, .brokenPlurals, .definite, .noun, .diptotes, .fiveNouns: return .noun
        case .pronouns, .attachedPronouns, .pointing: return .pronouns
        case .harf, .andThenNot: return .littleWords
        case .verb, .present, .moods, .verbForms, .weakVerbs, .derived: return .verb
        case .nominal, .verbal, .idaafah, .adjectives, .kaana, .inna: return .sentence
        case .objects, .haalTamyeez, .exception, .negation, .conditional: return .sayingMore
        case .faatiha, .inNumbers: return .quran
        case .terms: return nil
        }
    }

    /// The lesson's place in the course, 1 to 35; nil for Grammar Terms.
    var number: Int? { Self.lessons.firstIndex(of: self).map { $0 + 1 } }

    /// The lesson's content, from its chapter's file; nil until that chapter is written.
    var lesson: GrammarLesson? {
        chapter1Lesson ?? chapter2Lesson ?? chapter3Lesson ?? chapter4Lesson
            ?? chapter5Lesson ?? chapter6Lesson ?? chapter7Lesson ?? chapter8Lesson
    }

    /// Every term the course teaches, in course order, with the lesson that teaches it (each term is
    /// taught once). The lesson page's "Also used" and Grammar Terms read it.
    static var allTerms: [(term: GrammarTerm, topic: ArabicGrammarTopic)] {
        lessons.flatMap { topic in (topic.lesson?.terms ?? []).map { (term: $0, topic: topic) } }
    }

    /// The lessons before and after this one in the course (Previous | Next on a lesson's page).
    var neighbors: (previous: ArabicGrammarTopic?, next: ArabicGrammarTopic?) {
        guard let index = Self.lessons.firstIndex(of: self) else { return (nil, nil) }
        let lessons = Self.lessons
        return (index > 0 ? lessons[index - 1] : nil, index + 1 < lessons.count ? lessons[index + 1] : nil)
    }

    /// What the course page's Ask AI reads (Abu, 2026-12-13: the gear out, "put ask ai like tajweed"):
    /// the course's outline, each chapter with its lessons' titles and captions, then the text of every
    /// lesson that is written. Built on the tap, never on a render.
    static func courseAIArticle() -> IslamArticle {
        var passages: [(heading: String, text: String)] = GrammarChapter.allCases.map { chapter in
            let lessons = chapter.topics.map { "Lesson \($0.number ?? 0), \($0.title): \($0.caption)." }
            return ("Chapter \(chapter.rawValue): \(chapter.title)", lessons.joined(separator: "\n"))
        }
        for lesson in lessons.compactMap(\.lesson) {
            passages += lesson.aiArticle.sections.map { ("\(lesson.topic.title): \($0.heading)", $0.text) }
        }
        return IslamArticle.built(id: "Grammar-course", title: String(localized: "Arabic Grammar"), passages: passages)
    }

    /// The first lesson in course order not in `done` (the course page's Continue); nil when all are done.
    static func continueLesson(done: Set<String>) -> ArabicGrammarTopic? {
        lessons.first { !done.contains($0.rawValue) }
    }

    /// The lesson an id names, from anywhere: its raw value or its link key in any case, or an old
    /// page's id (Basic Grammar's `basics` folded into The Last Mark). Links already sent, saved
    /// reminders and favorites, and the `-arabicTopic` / `-grammarTopic` debug ids all come through here.
    static func named(_ key: String) -> ArabicGrammarTopic? {
        if key.caseInsensitiveCompare("basics") == .orderedSame { return .endings }
        return allCases.first {
            $0.linkKey.caseInsensitiveCompare(key) == .orderedSame
                || $0.rawValue.caseInsensitiveCompare(key) == .orderedSame
        }
    }

    /// Titles of the pages from before 2026-12-12 stay word for word where the lesson is the same page
    /// (their translations are already in the catalog).
    var title: String {
        switch self {
        case .overview: return String(localized: "What Grammar Is")
        case .endings: return String(localized: "The Last Mark: Why Endings Change")
        case .wordKinds: return String(localized: "Noun, Verb or Harf")
        case .roots: return String(localized: "Roots and Patterns")
        case .pronouns: return String(localized: "I, You, He")
        case .attachedPronouns: return String(localized: "My, Your, His")
        case .harf: return String(localized: "In, From, To")
        case .andThenNot: return String(localized: "And, Then, Not")
        case .noun: return String(localized: "The Three Cases")
        case .gender: return String(localized: "Masculine and Feminine")
        case .plurals: return String(localized: "One, Two, Many")
        case .brokenPlurals: return String(localized: "Broken Plurals")
        case .definite: return String(localized: "Definite and Indefinite")
        case .fiveNouns: return String(localized: "The Five Nouns")
        case .diptotes: return String(localized: "Nouns Without Tanween")
        case .pointing: return String(localized: "This, That and Who")
        case .derived: return String(localized: "Nouns Made from Verbs")
        case .verb: return String(localized: "The Past")
        case .present: return String(localized: "The Present and the Command")
        case .verbForms: return String(localized: "The Verb Forms")
        case .weakVerbs: return String(localized: "Weak Verbs")
        case .moods: return String(localized: "The Present\u{2019}s Three Moods")
        case .nominal: return String(localized: "The Nominal Sentence")
        case .verbal: return String(localized: "The Verbal Sentence")
        case .kaana: return String(localized: "Kaana and Its Sisters")
        case .inna: return String(localized: "Inna and Its Sisters")
        case .idaafah: return String(localized: "IDaafah")
        case .adjectives: return String(localized: "Adjectives")
        case .objects: return String(localized: "The Five Objects")
        case .haalTamyeez: return String(localized: "Haal and Tamyeez")
        case .exception: return String(localized: "Exception with Illaa")
        case .negation: return String(localized: "Negation and Questions")
        case .conditional: return String(localized: "If and Then")
        case .faatiha: return String(localized: "Al-Faatiha, Word by Word")
        case .inNumbers: return String(localized: "Grammar in Numbers")
        case .terms: return String(localized: "Grammar Terms")
        }
    }

    var caption: String {
        switch self {
        case .overview: return String(localized: "What grammar is, why it opens the Quran, and how to begin")
        case .endings: return String(localized: "Why the last vowel moves, and what it tells you")
        case .wordKinds: return String(localized: "The three kinds of word, and the signs of each")
        case .roots: return String(localized: "Three root letters, and the patterns built on them")
        case .pronouns: return String(localized: "The pronouns that stand alone: I, you, he, we")
        case .attachedPronouns: return String(localized: "The same pronouns as endings on nouns, verbs and harfs")
        case .harf: return String(localized: "The little words that put the next noun in jarr")
        case .andThenNot: return String(localized: "And, then, so, not: the little words that join and deny")
        case .noun: return String(localized: "The six endings and i\u{2019}raab")
        case .gender: return String(localized: "Every noun is one or the other, and how to tell")
        case .plurals: return String(localized: "The dual, and the sound plurals for men and for women")
        case .brokenPlurals: return String(localized: "Plurals that change the word inside, and their patterns")
        case .definite: return String(localized: "The book or a book, and what makes a noun definite")
        case .fiveNouns: return String(localized: "Father, brother and the rest: the case in a long vowel")
        case .diptotes: return String(localized: "Names and patterns with no tanween and no kasra")
        case .pointing: return String(localized: "Pointing words, and the words that join a clause")
        case .derived: return String(localized: "The doer, the done-to, the doing, the place and more")
        case .verb: return String(localized: "The past tense: who did it, told by the ending")
        case .present: return String(localized: "The present tense, the command, and the passive")
        case .verbForms: return String(localized: "How added letters change what a verb means")
        case .weakVerbs: return String(localized: "Roots with a waaw, a yaa or a hamzah, and doubled roots")
        case .moods: return String(localized: "Raf\u{2019}, naSb and jazm, and the words that cause them")
        case .nominal: return String(localized: "Mubtada\u{2019} and khabar: a sentence with no verb")
        case .verbal: return String(localized: "The verb, its doer, and what it is done to")
        case .kaana: return String(localized: "Was, became, remained: the khabar turns naSb")
        case .inna: return String(localized: "Indeed, but, as if: the mubtada\u{2019} turns naSb")
        case .idaafah: return String(localized: "The X of Y: two nouns joined, the second in jarr")
        case .adjectives: return String(localized: "A describing word follows its noun in four things")
        case .objects: return String(localized: "What, how, why, when and where, and with what")
        case .haalTamyeez: return String(localized: "In what state, and in what respect")
        case .exception: return String(localized: "Except: the noun after illaa, and its ending")
        case .negation: return String(localized: "Laa, maa, lam, lan, laysa, and the question words")
        case .conditional: return String(localized: "In, man, maa, idhaa and law: the if-sentence")
        case .faatiha: return String(localized: "Every word of the Opening, parsed")
        case .inNumbers: return String(localized: "Each ending, tense, mood and verb form, counted in the Quran")
        case .terms: return String(localized: "Every term on these pages, in Arabic and English")
        }
    }

    /// The page's name in Arabic, the term a teacher uses, in the plain spelling the Tajweed
    /// Foundations index writes its names in.
    var arabic: String {
        switch self {
        case .overview: return "النَّحوُ وَالصَّرف"
        case .endings: return "الإِعرَاب"
        case .wordKinds: return "أَقسَامُ الكَلِمَة"
        case .roots: return "الجَذرُ وَالوَزن"
        case .pronouns: return "الضَّمَائِرُ المُنفَصِلَة"
        case .attachedPronouns: return "الضَّمَائِرُ المُتَّصِلَة"
        case .harf: return "حُرُوفُ الجَرّ"
        case .andThenNot: return "حُرُوفُ العَطفِ وَالنَّفي"
        case .noun: return "إِعرَابُ الاسم"
        case .gender: return "المُذَكَّرُ وَالمُؤَنَّث"
        case .plurals: return "المُثَنَّى وَالجَمعُ السَّالِم"
        case .brokenPlurals: return "جَمعُ التَّكسِير"
        case .definite: return "المَعرِفَةُ وَالنَّكِرَة"
        case .fiveNouns: return "الأَسمَاءُ الخَمسَة"
        case .diptotes: return "المَمنُوعُ مِنَ الصَّرف"
        case .pointing: return "الإِشَارَةُ وَالمَوصُول"
        case .derived: return "المُشتَقَّات"
        case .verb: return "الفِعلُ المَاضِي"
        case .present: return "المُضَارِعُ وَالأَمر"
        case .verbForms: return "أَوزَانُ الفِعل"
        case .weakVerbs: return "الفِعلُ المُعتَلّ"
        case .moods: return "إِعرَابُ المُضَارِع"
        case .nominal: return "الجُملَةُ الاسمِيَّة"
        case .verbal: return "الجُملَةُ الفِعلِيَّة"
        case .kaana: return "كَانَ وَأَخَوَاتُهَا"
        case .inna: return "إِنَّ وَأَخَوَاتُهَا"
        case .idaafah: return "الإِضَافَة"
        case .adjectives: return "النَّعت"
        case .objects: return "المَفَاعِيل"
        case .haalTamyeez: return "الحَالُ وَالتَّميِيز"
        case .exception: return "الاستِثنَاء"
        case .negation: return "النَّفيُ وَالاستِفهَام"
        case .conditional: return "الشَّرط"
        case .faatiha: return "إِعرَابُ الفَاتِحَة"
        case .inNumbers: return "النَّحوُ بِالأَرقَام"
        case .terms: return "المُصطَلَحَات"
        }
    }

    /// The Latin reading of `arabic`, a small helper under it (the hero's source line).
    var reading: String {
        switch self {
        case .overview: return "an-naHwu waS-Sarf"
        case .wordKinds: return "aqsaamu l-kalimah"
        case .roots: return "al-jadhru wal-wazn"
        case .endings: return "al-i\u{2019}raab"
        case .gender: return "al-mudhakkaru wal-mu\u{2019}annath"
        case .plurals: return "al-muthannaa wal-jam\u{2019}u s-saalim"
        case .brokenPlurals: return "jam\u{2019}u t-takseer"
        case .definite: return "al-ma\u{2019}rifatu wan-nakirah"
        case .noun: return "i\u{2019}raabu l-ism"
        case .diptotes: return "al-mamnoo\u{2019}u mina S-Sarf"
        case .fiveNouns: return "al-asmaa\u{2019}u l-khamsah"
        case .pronouns: return "aD-Damaa\u{2019}iru l-munfaSilah"
        case .attachedPronouns: return "aD-Damaa\u{2019}iru l-muttaSilah"
        case .pointing: return "al-ishaaratu wal-mawSool"
        case .harf: return "Huroofu l-jarr"
        case .andThenNot: return "Huroofu l-\u{2019}aTfi wan-nafy"
        case .verb: return "al-fi\u{2019}lu l-maaDee"
        case .present: return "al-muDaari\u{2019}u wal-amr"
        case .moods: return "i\u{2019}raabu l-muDaari\u{2019}"
        case .verbForms: return "awzaanu l-fi\u{2019}l"
        case .weakVerbs: return "al-fi\u{2019}lu l-mu\u{2019}tall"
        case .derived: return "al-mushtaqqaat"
        case .nominal: return "al-jumlatu l-ismiyyah"
        case .verbal: return "al-jumlatu l-fi\u{2019}liyyah"
        case .idaafah: return "al-iDaafah"
        case .adjectives: return "an-na\u{2019}t"
        case .kaana: return "kaana wa akhawaatuhaa"
        case .inna: return "inna wa akhawaatuhaa"
        case .objects: return "al-mafaa\u{2019}eel"
        case .haalTamyeez: return "al-Haalu wat-tamyeez"
        case .exception: return "al-istithnaa\u{2019}"
        case .negation: return "an-nafyu wal-istifhaam"
        case .conditional: return "ash-sharT"
        case .faatiha: return "i\u{2019}raabu l-faatiHah"
        case .inNumbers: return "an-naHwu bil-arqaam"
        case .terms: return "al-muSTalaHaat"
        }
    }

    /// The Arabic on the page's badge where the alphabet's search lists it, and on the strips.
    var specimen: String {
        switch self {
        case .overview: return "نَحۡوٌ"
        case .endings: return "ـُ ـَ ـِ"
        case .wordKinds: return "كَلِمَةٌ"
        case .roots: return "فَعَلَ"
        case .pronouns: return "هُوَ"
        case .attachedPronouns: return "ـهُ"
        case .harf: return "فِي"
        case .andThenNot: return "ثُمَّ"
        case .noun: return "ٱسۡمٌ"
        case .gender: return "ـَةٌ"
        case .plurals: return "مُسۡلِمُونَ"
        case .brokenPlurals: return "كُتُبٌ"
        case .definite: return "ٱلۡ"
        case .fiveNouns: return "أَبٌ"
        case .diptotes: return "أَحۡمَدُ"
        case .pointing: return "هَٰذَا"
        case .derived: return "كَاتِبٌ"
        case .verb: return "فَعَلَ"
        case .present: return "يَفۡعَلُ"
        case .verbForms: return "ٱسۡتَفۡعَلَ"
        case .weakVerbs: return "قَالَ"
        case .moods: return "لَمۡ"
        case .nominal: return "مُبۡتَدَأٌ"
        case .verbal: return "فَاعِلٌ"
        case .kaana: return "كَانَ"
        case .inna: return "إِنَّ"
        case .idaafah: return "مُضَافٌ"
        case .adjectives: return "نَعۡتٌ"
        case .objects: return "مَفۡعُولٌ"
        case .haalTamyeez: return "حَالٌ"
        case .exception: return "إِلَّا"
        case .negation: return "هَلۡ"
        case .conditional: return "إِنۡ"
        case .faatiha: return "ٱلۡحَمۡدُ"
        case .inNumbers: return "عَدَدٌ"
        case .terms: return "مُصۡطَلَحٌ"
        }
    }

    /// SF Symbols that exist on iOS 15, the app's floor.
    var systemImage: String {
        switch self {
        case .overview: return "doc.text.magnifyingglass"
        case .endings: return "flag"
        case .wordKinds: return "rectangle.split.3x1"
        case .roots: return "leaf"
        case .pronouns: return "person.2"
        case .attachedPronouns: return "person.crop.circle.badge.plus"
        case .harf: return "link"
        case .andThenNot: return "plus.forwardslash.minus"
        case .noun: return "tag"
        case .gender: return "person.2.circle"
        case .plurals: return "square.stack.3d.up"
        case .brokenPlurals: return "square.stack.3d.down.right"
        case .definite: return "scope"
        case .fiveNouns: return "5.circle"
        case .diptotes: return "nosign"
        case .pointing: return "hand.point.right"
        case .derived: return "arrow.triangle.branch"
        case .verb: return "clock.arrow.circlepath"
        case .present: return "bolt"
        case .verbForms: return "10.circle"
        case .weakVerbs: return "bandage"
        case .moods: return "slider.horizontal.3"
        case .nominal: return "text.alignright"
        case .verbal: return "figure.walk"
        case .kaana: return "hourglass"
        case .inna: return "checkmark.seal"
        case .idaafah: return "link.circle"
        case .adjectives: return "paintbrush"
        case .objects: return "target"
        case .haalTamyeez: return "eye"
        case .exception: return "minus.circle"
        case .negation: return "questionmark.circle"
        case .conditional: return "arrow.triangle.turn.up.right.diamond"
        case .faatiha: return "book"
        case .inNumbers: return "chart.bar"
        case .terms: return "character.book.closed"
        }
    }

    /// What a searcher types for what the page is about, beyond its title and caption: the grammar's
    /// own words in transliteration and Arabic. The index's search and the alphabet's both read them.
    var keywords: [String] {
        switch self {
        case .overview: return ["nahw", "sarf", "grammar", "morphology", "syntax", "why learn", "how to start", "نحو", "صرف"]
        case .endings: return ["basic grammar", "basics", "i'raab", "iraab", "irab", "raf'", "nasb", "jarr", "case", "case ending", "last vowel", "beginner", "إعراب", "مرفوع", "منصوب", "مجرور"]
        case .wordKinds: return ["ism", "fi'l", "fil", "harf", "noun", "verb", "particle", "signs", "kalimah", "kalaam", "اسم", "فعل", "حرف", "كلمة"]
        case .roots: return ["root", "pattern", "wazn", "awzan", "fa'ala", "jadhr", "jidhr", "morphology", "sarf", "جذر", "وزن", "ميزان"]
        case .pronouns: return ["pronoun", "damir", "dameer", "huwa", "hiya", "anta", "ana", "nahnu", "detached", "munfasil", "ضمير", "منفصل"]
        case .attachedPronouns: return ["pronoun", "suffix", "suffixes", "attached", "muttasil", "possessive", "my", "your", "his", "ضمير", "متصل"]
        case .harf: return ["particle", "preposition", "harf jarr", "huroof", "fee", "min", "ilaa", "alaa", "bi", "li", "حرف جر"]
        case .andThenNot: return ["particle", "conjunction", "and", "then", "so", "not", "wa", "fa", "thumma", "aw", "laa", "lam", "lan", "atf", "عطف", "واو", "ثم"]
        case .noun: return ["i'raab", "iraab", "irab", "raf'", "nasb", "jarr", "nominative", "accusative", "genitive", "tanween", "mabni", "mabnee", "إعراب"]
        case .gender: return ["masculine", "feminine", "mudhakkar", "muannath", "taa marbootah", "ta marbuta", "مذكر", "مؤنث"]
        case .plurals: return ["dual", "muthanna", "sound plural", "masculine plural", "feminine plural", "salim", "jam'", "جمع", "مثنى", "سالم"]
        case .brokenPlurals: return ["broken plural", "taksir", "jam' taksir", "plural patterns", "جمع التكسير", "تكسير"]
        case .definite: return ["ma'rifah", "marifa", "nakirah", "nakira", "al", "the", "definite article", "proper noun", "معرفة", "نكرة"]
        case .fiveNouns: return ["abu", "akhu", "dhu", "hamu", "fu", "father", "brother", "asmaa khamsah", "الأسماء الخمسة"]
        case .diptotes: return ["diptote", "mamnoo'", "mamnu min as-sarf", "no tanween", "triptote", "ممنوع من الصرف"]
        case .pointing: return ["demonstrative", "relative pronoun", "ism ishaarah", "ism mawsool", "haadhaa", "dhaalika", "alladhee", "alladhi", "which", "who", "إشارة", "موصول", "الذي"]
        case .derived: return ["active participle", "passive participle", "ism faa'il", "ism maf'ool", "masdar", "verbal noun", "ism makaan", "place", "elative", "comparative", "superlative", "af'al", "اسم فاعل", "اسم مفعول", "مصدر"]
        case .verb: return ["past", "past tense", "madi", "maadee", "perfect", "ماض", "ماضي"]
        case .present: return ["present", "present tense", "command", "imperative", "mudari", "mudaari'", "amr", "passive", "majhool", "مضارع", "أمر", "مجهول"]
        case .verbForms: return ["forms", "measures", "awzan", "form ii", "form x", "derived verbs", "mazeed", "mazid", "if'aal", "istif'aal", "tafa''ala", "أوزان", "مزيد", "form i", "abwab", "abwaab", "nasara", "daraba", "fataha", "sami'a", "karuma", "hasiba", "quadriliteral", "four-letter", "ruba'i", "form xi", "أبواب", "رباعي"]
        case .weakVerbs: return ["weak", "mu'tall", "hollow", "ajwaf", "defective", "naqis", "assimilated", "mithaal", "doubled", "mudaa'af", "hamzated", "mahmooz", "معتل", "أجوف", "ناقص", "مثال"]
        case .moods: return ["mood", "subjunctive", "jussive", "indicative", "nasb", "jazm", "lan", "lam", "an", "kay", "laa an-naahiyah", "لن", "لم", "جزم", "نصب"]
        case .nominal: return ["mubtada", "khabar", "subject", "predicate", "jumlah ismiyyah", "nominal sentence", "مبتدأ", "خبر", "جملة اسمية"]
        case .verbal: return ["faa'il", "fa'il", "doer", "subject", "maf'ool bihi", "object", "jumlah fi'liyyah", "word order", "naa'ib al-faa'il", "فاعل", "مفعول به", "جملة فعلية"]
        case .kaana: return ["kana", "kaana", "was", "asbaha", "laysa", "zaala", "sisters", "naaqis", "كان", "ليس", "أصبح"]
        case .inna: return ["inna", "anna", "lakinna", "ka'anna", "layta", "la'alla", "sisters", "إن", "أن", "لكن", "ليت", "لعل"]
        case .idaafah: return ["idafa", "idaafa", "possession", "mudaaf", "mudaf ilayh", "genitive construct", "of", "إضافة", "مضاف", "مضاف إليه"]
        case .adjectives: return ["adjective", "na't", "sifah", "sifa", "agreement", "describe", "نعت", "صفة"]
        case .objects: return ["objects", "maf'ool", "mutlaq", "li-ajlih", "fihi", "ma'ahu", "absolute object", "purpose", "time", "place", "zarf", "مفعول مطلق", "مفعول لأجله", "مفعول فيه", "ظرف"]
        case .haalTamyeez: return ["haal", "hal", "circumstance", "state", "tamyeez", "tamyiz", "specification", "حال", "تمييز"]
        case .exception: return ["istithnaa", "illaa", "except", "ghayr", "siwaa", "mustathnaa", "استثناء", "إلا", "غير"]
        case .negation: return ["negation", "not", "laa", "maa", "lam", "lan", "laysa", "question", "hal", "a-", "man", "maadhaa", "kayfa", "ayna", "mataa", "نفي", "استفهام", "هل"]
        case .conditional: return ["condition", "conditional", "shart", "jawab", "if", "in", "idhaa", "law", "man", "شرط", "إذا", "لو"]
        case .faatiha: return ["fatiha", "fatihah", "al-fatiha", "opening", "i'raab", "parse", "parsing", "word by word", "الفاتحة", "إعراب"]
        case .inNumbers: return ["numbers", "statistics", "stats", "count", "how many", "how often", "frequency", "majroor", "majrur", "mansoob", "mansub", "marfoo'", "marfu", "majzoom", "form i", "form ix", "maa", "إحصاء", "أرقام"]
        case .terms: return ["glossary", "terms", "vocabulary", "definitions", "mustalahat", "مصطلحات"]
        }
    }

    @ViewBuilder
    var destination: some View {
        switch self {
        case .overview: GrammarOverviewView()
        case .endings: ArabicBasicsView()
        case .wordKinds: GrammarWordKindsView()
        case .roots: GrammarRootsView()
        case .pronouns, .attachedPronouns: ArabicPronounsView()
        case .harf, .andThenNot: ArabicHarfView()
        case .noun: ArabicNounView()
        case .gender: GrammarGenderView()
        case .plurals, .brokenPlurals: ArabicPluralsView()
        case .definite: GrammarDefiniteView()
        case .fiveNouns: GrammarFiveNounsView()
        case .diptotes: GrammarDiptotesView()
        case .pointing: GrammarPointingView()
        case .derived: GrammarDerivedNounsView()
        case .verb, .present: ArabicVerbView()
        case .verbForms: GrammarVerbFormsView()
        case .weakVerbs: GrammarWeakVerbsView()
        case .moods: GrammarMoodsView()
        case .nominal: GrammarNominalSentenceView()
        case .verbal: GrammarVerbalSentenceView()
        case .kaana: GrammarKaanaView()
        case .inna: GrammarInnaView()
        case .idaafah: GrammarIdaafahView()
        case .adjectives: GrammarAdjectivesView()
        case .objects: GrammarObjectsView()
        case .haalTamyeez: GrammarHaalTamyeezView()
        case .exception: GrammarExceptionView()
        case .negation: GrammarNegationView()
        case .conditional: GrammarConditionalView()
        case .faatiha: GrammarFaatihaView()
        case .inNumbers: GrammarNumbersView()
        case .terms: GrammarTermsView()
        }
    }

    /// What a shared link calls this page (`AppLink.grammar`, "?grammar=verb-forms"). Words are joined by
    /// hyphens, the way Tajweed Foundations' keys are. A key that has shipped is never renamed: links
    /// already sent carry it.
    var linkKey: String {
        switch self {
        case .wordKinds: return "word-kinds"
        case .brokenPlurals: return "broken-plurals"
        case .attachedPronouns: return "attached-pronouns"
        case .andThenNot: return "and-then-not"
        case .fiveNouns: return "five-nouns"
        case .verbForms: return "verb-forms"
        case .weakVerbs: return "weak-verbs"
        case .haalTamyeez: return "haal-tamyeez"
        case .inNumbers: return "in-numbers"
        default: return rawValue
        }
    }

    /// The page a shared link names: its `linkKey`, or its raw value, in any case.
    init?(linkKey: String) {
        guard let topic = Self.named(linkKey) else { return nil }
        self = topic
    }

    /// The id the page's Share button hands `AppLink.articlePage(id:)`. The Ask AI corpus does not carry
    /// these pages yet, so the id is the page's own and not a corpus id.
    var pageID: String { "Grammar-\(linkKey)" }

    /// The page a page id belongs to (`AppLink.articlePage(id:)`).
    static func topic(pageID: String) -> ArabicGrammarTopic? {
        let prefix = "Grammar-"
        guard pageID.hasPrefix(prefix) else { return nil }
        return named(String(pageID.dropFirst(prefix.count)))
    }

    /// What every door to a lesson opens (the course page, a SEE ALSO row, the alphabet's search, a
    /// link): the lesson page, whose bar turns through the course in place; Grammar Terms as itself.
    /// A lesson not written yet opens its old page under the lesson's bar.
    @ViewBuilder
    var pagedDestination: some View {
        if self == .terms {
            GrammarTermsView()
        } else {
            #if os(iOS)
            GrammarLessonView(topic: self)
            #else
            GrammarLessonWatchView(topic: self)
            #endif
        }
    }
}

/// The course's eight chapters, in order.
enum GrammarChapter: Int, CaseIterable, Identifiable {
    case firstSteps = 1, noun, pronouns, littleWords, verb, sentence, sayingMore, quran

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .firstSteps: return String(localized: "First Steps", comment: "Grammar course chapter")
        case .noun: return String(localized: "The Noun", comment: "Grammar course chapter")
        case .pronouns: return String(localized: "Pronouns and Pointing", comment: "Grammar course chapter")
        case .littleWords: return String(localized: "Little Words", comment: "Grammar course chapter")
        case .verb: return String(localized: "The Verb", comment: "Grammar course chapter")
        case .sentence: return String(localized: "The Sentence", comment: "Grammar course chapter")
        case .sayingMore: return String(localized: "Saying More", comment: "Grammar course chapter")
        case .quran: return String(localized: "Reading the Quran", comment: "Grammar course chapter")
        }
    }

    /// The chapter's lessons, in course order.
    var topics: [ArabicGrammarTopic] { ArabicGrammarTopic.lessons.filter { $0.chapter == self } }
}

/// Which grammar lessons the reader has marked as done. Small, in UserDefaults (and in the iCloud
/// backup), the Tajweed Course's `TajweedLessonProgress` for this course.
final class GrammarLessonProgress: ObservableObject {
    static let shared = GrammarLessonProgress()
    private static let key = "grammarLessonsDone"

    @Published private(set) var done: Set<String>

    private var storageObserver: StoredContentObserver?

    private init() {
        done = Set(UserDefaults.standard.stringArray(forKey: Self.key) ?? [])
        ObjectPublishCounter.attach(self, label: "GrammarLessonProgress")
        storageObserver = StoredContentObserver(reload: {
            let stored = Set(UserDefaults.standard.stringArray(forKey: GrammarLessonProgress.key) ?? [])
            if stored != GrammarLessonProgress.shared.done { GrammarLessonProgress.shared.done = stored }
        })
    }

    func isDone(_ id: String) -> Bool { done.contains(id) }

    func toggle(_ id: String) {
        if done.contains(id) { done.remove(id) } else { done.insert(id) }
        UserDefaults.standard.set(Array(done).sorted(), forKey: Self.key)
    }
}
