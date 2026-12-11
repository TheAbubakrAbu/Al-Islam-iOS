import SwiftUI

// Arabic Grammar as a full reference (Abu, 2026-12-06: "Make a full Arabic grammar foundations that is
// similar to tajweed foundations"). The resource was six pages (Basic Grammar, then Pronouns, Noun,
// Plurals, Verb and Harf, 2026-10-28 to 11-30); it is now Tajweed Foundations' shape: an opening card,
// one rule to a page in groups that read in order (the word, the noun, the verb, the sentence, then the
// rest of the sentence and al-Faatiha parsed whole), a search, and the tools beside the pages. The six
// pages kept their places, titles and words; the rest are ArabicGrammar*Pages.swift.
//
// Every page is a `GrammarPage` (ArabicGrammarViews.swift): the size slider, Hide English, tap a row to
// hear it, and Previous | Next at its foot through the pages in this file's order
// (`ArticleSequencePager`, the prophecies' and sunnahs' in-place turn). Every Quran phrase is the Hafs
// text at its reference, byte for byte (Scripts/verify_grammar_quotes.py). Phone and watch; on the
// watch the index is a plain list and the card, the search bar and the pager are not drawn.

/// One page of Arabic Grammar, in the order the index lists it and Next turns through.
enum ArabicGrammarTopic: String, CaseIterable, Identifiable {
    case overview, basics
    case wordKinds, roots, pronouns, harf
    case noun, gender, plurals, definite, fiveNouns, diptotes, pointing, derived
    case verb, verbForms, weakVerbs, moods
    case nominal, verbal, kaana, inna, idaafah, adjectives
    case objects, haalTamyeez, exception, negation, conditional
    // `inNumbers`, not `numbers`: the alphabet already has a "numbers" topic, and the two share an id space.
    case faatiha, inNumbers
    case terms

    var id: String { rawValue }

    /// The index's sections, in this order. `reference` is drawn with the tools beside the pages.
    enum Group: CaseIterable {
        case start, word, noun, verb, sentence, more, quran, reference

        var title: String {
            switch self {
            case .start: return "START HERE"
            case .word: return "THE WORD"
            case .noun: return "THE NOUN"
            case .verb: return "THE VERB"
            case .sentence: return "THE SENTENCE"
            case .more: return "SAYING MORE"
            case .quran: return "READING THE QURAN"
            case .reference: return "QUICK REFERENCE"
            }
        }

        var topics: [ArabicGrammarTopic] { ArabicGrammarTopic.allCases.filter { $0.group == self } }
    }

    var group: Group {
        switch self {
        case .overview, .basics: return .start
        case .wordKinds, .roots, .pronouns, .harf: return .word
        case .noun, .gender, .plurals, .definite, .fiveNouns, .diptotes, .pointing, .derived: return .noun
        case .verb, .verbForms, .weakVerbs, .moods: return .verb
        case .nominal, .verbal, .kaana, .inna, .idaafah, .adjectives: return .sentence
        case .objects, .haalTamyeez, .exception, .negation, .conditional: return .more
        case .faatiha, .inNumbers: return .quran
        case .terms: return .reference
        }
    }

    /// The six pages from before 2026-12-06 keep their titles and captions word for word (their
    /// translations are already in the catalog).
    var title: String {
        switch self {
        case .overview: return String(localized: "Overview")
        case .basics: return String(localized: "Basic Grammar")
        case .wordKinds: return String(localized: "Noun, Verb or Harf")
        case .roots: return String(localized: "Roots and Patterns")
        case .pronouns: return String(localized: "Pronouns and Endings")
        case .harf: return String(localized: "Basic Harf")
        case .noun: return String(localized: "Basic Noun")
        case .gender: return String(localized: "Masculine and Feminine")
        case .plurals: return String(localized: "Plurals")
        case .definite: return String(localized: "Definite and Indefinite")
        case .fiveNouns: return String(localized: "The Five Nouns")
        case .diptotes: return String(localized: "Nouns Without Tanween")
        case .pointing: return String(localized: "This, That and Who")
        case .derived: return String(localized: "Nouns Made from Verbs")
        case .verb: return String(localized: "Basic Verb")
        case .verbForms: return String(localized: "The Ten Verb Forms")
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
        case .basics: return String(localized: "Gender, duals, plurals, and case endings")
        case .wordKinds: return String(localized: "The three kinds of word, and the signs of each")
        case .roots: return String(localized: "Three root letters, and the patterns built on them")
        case .pronouns: return String(localized: "I, you, he: alone and as endings")
        case .harf: return String(localized: "In, from, and, not: the little words")
        case .noun: return String(localized: "The six endings and i\u{2019}raab")
        case .gender: return String(localized: "Every noun is one or the other, and how to tell")
        case .plurals: return String(localized: "For men, for women, and broken")
        case .definite: return String(localized: "The book or a book, and what makes a noun definite")
        case .fiveNouns: return String(localized: "Father, brother and the rest: the case in a long vowel")
        case .diptotes: return String(localized: "Names and patterns with no tanween and no kasra")
        case .pointing: return String(localized: "Pointing words, and the words that join a clause")
        case .derived: return String(localized: "The doer, the done-to, the doing, the place and more")
        case .verb: return String(localized: "Past, present, and command")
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
        case .basics: return "مَبَادِئُ النَّحو"
        case .wordKinds: return "أَقسَامُ الكَلِمَة"
        case .roots: return "الجَذرُ وَالوَزن"
        case .pronouns: return "الضَّمَائِر"
        case .harf: return "الحُرُوف"
        case .noun: return "إِعرَابُ الاسم"
        case .gender: return "المُذَكَّرُ وَالمُؤَنَّث"
        case .plurals: return "المُثَنَّى وَالجَمع"
        case .definite: return "المَعرِفَةُ وَالنَّكِرَة"
        case .fiveNouns: return "الأَسمَاءُ الخَمسَة"
        case .diptotes: return "المَمنُوعُ مِنَ الصَّرف"
        case .pointing: return "الإِشَارَةُ وَالمَوصُول"
        case .derived: return "المُشتَقَّات"
        case .verb: return "الفِعل"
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

    /// The Arabic on the page's badge where the alphabet's search lists it, and on the strips.
    var specimen: String {
        switch self {
        case .overview: return "نَحۡوٌ"
        case .basics: return "ال"
        case .wordKinds: return "كَلِمَةٌ"
        case .roots: return "فَعَلَ"
        case .pronouns: return "هُوَ"
        case .harf: return "حَرۡفٌ"
        case .noun: return "ٱسۡمٌ"
        case .gender: return "ـَةٌ"
        case .plurals: return "جَمۡعٌ"
        case .definite: return "ٱلۡ"
        case .fiveNouns: return "أَبٌ"
        case .diptotes: return "أَحۡمَدُ"
        case .pointing: return "هَٰذَا"
        case .derived: return "كَاتِبٌ"
        case .verb: return "فِعۡلٌ"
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
        case .basics: return "flag"
        case .wordKinds: return "rectangle.split.3x1"
        case .roots: return "leaf"
        case .pronouns: return "person.2"
        case .harf: return "link"
        case .noun: return "tag"
        case .gender: return "person.2.circle"
        case .plurals: return "square.stack.3d.up"
        case .definite: return "scope"
        case .fiveNouns: return "5.circle"
        case .diptotes: return "nosign"
        case .pointing: return "hand.point.right"
        case .derived: return "arrow.triangle.branch"
        case .verb: return "bolt"
        case .verbForms: return "10.circle"
        case .weakVerbs: return "bandage"
        case .moods: return "slider.horizontal.3"
        case .nominal: return "text.alignright"
        case .verbal: return "figure.walk"
        case .kaana: return "clock.arrow.circlepath"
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
        case .basics: return ["gender", "dual", "plural", "case", "i'raab", "iraab", "beginner"]
        case .wordKinds: return ["ism", "fi'l", "fil", "harf", "noun", "verb", "particle", "signs", "kalimah", "kalaam", "اسم", "فعل", "حرف", "كلمة"]
        case .roots: return ["root", "pattern", "wazn", "awzan", "fa'ala", "jadhr", "jidhr", "morphology", "sarf", "جذر", "وزن", "ميزان"]
        case .pronouns: return ["pronoun", "damir", "dameer", "huwa", "anta", "suffix", "ضمير"]
        case .harf: return ["particle", "preposition", "harf jarr", "huroof", "حرف جر"]
        case .noun: return ["i'raab", "iraab", "irab", "raf'", "nasb", "jarr", "nominative", "accusative", "genitive", "tanween", "mabni", "mabnee", "إعراب"]
        case .gender: return ["masculine", "feminine", "mudhakkar", "muannath", "taa marbootah", "ta marbuta", "مذكر", "مؤنث"]
        case .plurals: return ["dual", "muthanna", "sound plural", "broken plural", "جمع", "مثنى"]
        case .definite: return ["ma'rifah", "marifa", "nakirah", "nakira", "al", "the", "definite article", "proper noun", "معرفة", "نكرة"]
        case .fiveNouns: return ["abu", "akhu", "dhu", "hamu", "fu", "father", "brother", "asmaa khamsah", "الأسماء الخمسة"]
        case .diptotes: return ["diptote", "mamnoo'", "mamnu min as-sarf", "no tanween", "triptote", "ممنوع من الصرف"]
        case .pointing: return ["demonstrative", "relative pronoun", "ism ishaarah", "ism mawsool", "haadhaa", "dhaalika", "alladhee", "alladhi", "which", "who", "إشارة", "موصول", "الذي"]
        case .derived: return ["active participle", "passive participle", "ism faa'il", "ism maf'ool", "masdar", "verbal noun", "ism makaan", "place", "elative", "comparative", "superlative", "af'al", "اسم فاعل", "اسم مفعول", "مصدر"]
        case .verb: return ["past", "present", "command", "imperative", "madi", "mudari", "amr", "passive"]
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
        case .basics: ArabicBasicsView()
        case .wordKinds: GrammarWordKindsView()
        case .roots: GrammarRootsView()
        case .pronouns: ArabicPronounsView()
        case .harf: ArabicHarfView()
        case .noun: ArabicNounView()
        case .gender: GrammarGenderView()
        case .plurals: ArabicPluralsView()
        case .definite: GrammarDefiniteView()
        case .fiveNouns: GrammarFiveNounsView()
        case .diptotes: GrammarDiptotesView()
        case .pointing: GrammarPointingView()
        case .derived: GrammarDerivedNounsView()
        case .verb: ArabicVerbView()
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
        guard let topic = Self.allCases.first(where: {
            $0.linkKey.caseInsensitiveCompare(linkKey) == .orderedSame
                || $0.rawValue.caseInsensitiveCompare(linkKey) == .orderedSame
        }) else { return nil }
        self = topic
    }

    /// The id the page's Share button hands `AppLink.articlePage(id:)`. The Ask AI corpus does not carry
    /// these pages yet, so the id is the page's own and not a corpus id.
    var pageID: String { "Grammar-\(linkKey)" }

    /// The page a page id belongs to (`AppLink.articlePage(id:)`).
    static func topic(pageID: String) -> ArabicGrammarTopic? {
        allCases.first { $0.pageID == pageID }
    }

    /// The pages in reading order, as the pager's Previous | Next names them.
    static let readingOrder: [ArticlePageTurn.Neighbour] = allCases.map { .init(id: $0.rawValue, title: $0.title) }

    /// The page with Previous | Next at its foot, turning in place through every page in the index's
    /// order, wherever it is opened from: the index, a SEE ALSO row, the alphabet's search. The watch
    /// has no pager: the page alone.
    @ViewBuilder
    var pagedDestination: some View {
        #if os(iOS)
        ArticleSequencePager(id: rawValue, pages: Self.readingOrder) { id in
            if let topic = ArabicGrammarTopic(rawValue: id) {
                topic.destination
            }
        }
        #else
        destination
        #endif
    }
}

// MARK: - The index

/// The Arabic Grammar resource (Islam tab): the card, the pages by group, the quick reference and the
/// resources beside it, and a search of the pages.
struct ArabicGrammarView: View {
    @Environment(\.appearance) private var appearance

    @State private var searchText = ""

    #if os(iOS)
    @State private var barsCollapsed = false
    /// The page a door in the card opened. The doors are Buttons in ONE List row writing this, with one
    /// destination on the List (two NavigationLinks in one row both fire on any tap).
    @State private var heroTopic: ArabicGrammarTopic?
    #endif

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Every page with its folded search key (title, caption, Arabic name, keywords and the section it
    /// sits in), built once, never per keystroke.
    private static let searchIndex: [(topic: ArabicGrammarTopic, key: String)] = ArabicGrammarTopic.allCases.map { topic in
        let words = [topic.title, topic.caption, topic.arabic, topic.specimen, topic.group.title,
                     topic.group.title.localizedDisplay] + topic.keywords
        return (topic: topic, key: IslamArticles.fold(words.joined(separator: " ")))
    }

    /// Every term has to hit, the rule Tajweed Foundations searches by.
    private var results: [ArabicGrammarTopic] {
        let terms = IslamArticles.fold(query).split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return [] }
        let matched = Self.searchIndex.filter { item in terms.allSatisfy { item.key.contains($0) } }.map(\.topic)
        return SearchRank.sorted(matched, by: query) { topic in [topic.title, topic.arabic] }
    }

    private func topicLink(_ topic: ArabicGrammarTopic) -> some View {
        NavigationLink(destination: LazyDestination { topic.pagedDestination }) {
            GrammarTopicRow(topic: topic)
        }
    }

    #if DEBUG
    /// `-grammarTopic <rawValue>`: that page pushed as the index appears, for screenshots.
    @State private var debugOpenTopic = false
    private static var debugTopic: ArabicGrammarTopic? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: "-grammarTopic"), arguments.indices.contains(idx + 1) else { return nil }
        return ArabicGrammarTopic(rawValue: arguments[idx + 1])
    }
    #endif

    var body: some View {
        List {
            Group {
                if query.isEmpty {
                    #if os(iOS)
                    Section {
                        GrammarFoundationsHero(open: $heroTopic)
                            .articleCardRow()
                    }
                    #endif

                    ForEach(ArabicGrammarTopic.Group.allCases.filter { $0 != .reference }, id: \.self) { group in
                        // The titles stay English in the code: the search index folds them.
                        Section(header: Text(group.title.localizedDisplay)) {
                            ForEach(group.topics) { topicLink($0) }
                        }
                    }

                    referenceSection

                    learnMoreSection

                    Section(footer:
                        Text("Every Quran example on these pages is the Hafs an Aasim text in the mushaf\u{2019}s own spelling, with its surah and ayah beside it.")
                    ) { EmptyView() }
                } else {
                    let matches = results
                    if matches.isEmpty {
                        Section {
                            EmptyStateView("No grammar pages match \"\(query)\".", symbol: "magnifyingglass", size: .page)
                        }
                    } else {
                        Section(header: SectionPillHeader(title: String(localized: "PAGES"), count: matches.count)) {
                            ForEach(matches) { topicLink($0) }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        #if os(watchOS)
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search grammar"))
        .applyConditionalListStyle()
        #else
        // Before the bottom bar: insets added first sit nearest the content.
        .applyConditionalListStyle()
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBarWithShare(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                               placeholder: String(localized: "Search grammar"),
                               share: PageShare(link: .resource("arabicGrammar"), title: String(localized: "Arabic Grammar")))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #endif
        .navigationTitle("Arabic Grammar")
        #if os(iOS)
        .pushDestination(isPresented: Binding(
            get: { heroTopic != nil },
            set: { if !$0 { heroTopic = nil } }
        )) {
            if let heroTopic { heroTopic.pagedDestination }
        }
        #endif
        #if DEBUG
        .debugPushDestination(isPresented: $debugOpenTopic) {
            if let topic = Self.debugTopic { topic.pagedDestination }
        }
        .onAppear {
            if Self.debugTopic != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpenTopic = true }
            }
        }
        #endif
    }

    // MARK: Quick reference

    /// The glossary, then the alphabet's pages a grammar reader keeps going back to.
    private var referenceSection: some View {
        Section(header: Text("QUICK REFERENCE")) {
            ForEach(ArabicGrammarTopic.Group.reference.topics) { topicLink($0) }

            #if os(iOS) && HAS_QURAN
            NavigationLink(destination: LazyDestination { QuranWordsView() }) {
                TajweedLinkLabel(systemImage: "text.book.closed", title: String(localized: "Quran Words"),
                                 caption: String(localized: "The 500 most common words, four in five of what you recite"))
            }
            #endif

            NavigationLink(destination: LazyDestination { DefaultTashkeelView() }) {
                TajweedLinkLabel(systemImage: "character.cursor.ibeam", title: String(localized: "Default Tashkeel"),
                                 caption: String(localized: "Which mark a letter carries"))
            }

            NavigationLink(destination: LazyDestination { HamzatulWaslView() }) {
                TajweedLinkLabel(systemImage: "link", title: String(localized: "Hamzatul WaSl"),
                                 caption: String(localized: "The hamza you only say at a start"))
            }
        }
    }

    // MARK: Learn more

    private var learnMoreSection: some View {
        Section(header: Text("LEARN MORE")) {
            NavigationLink(destination: LazyDestination { ArabicView() }) {
                TajweedLinkLabel(systemImage: "character.textbox.ar", title: String(localized: "Arabic Alphabet"),
                                 caption: String(localized: "Every letter, its shapes, its marks and its sound"))
            }

            #if os(iOS)
            NavigationLink(destination: LazyDestination { ArabicPracticeView() }) {
                TajweedLinkLabel(systemImage: "checklist", title: String(localized: "Arabic Practice"),
                                 caption: String(localized: "The Reading Test, the drills and the tongue twisters"))
            }
            #endif

            NavigationLink(destination: LazyDestination { TajweedFoundationsView() }) {
                TajweedLinkLabel(systemImage: "waveform", title: String(localized: "Tajweed Foundations"),
                                 caption: String(localized: "Every rule of tajweed, one page each"))
            }
        }
    }
}

/// One page of the index: an accent chip, the title with the page's Arabic name across from it, and
/// what the page covers under both, the row Tajweed Foundations lists its pages with. The Arabic is
/// never cut: the title wraps first, and at the accessibility sizes the Arabic is left out.
struct GrammarTopicRow: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let topic: ArabicGrammarTopic

    var body: some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: topic.systemImage, size: 30)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 8) {
                    Text(topic.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 4)

                    if !dynamicTypeSize.isAccessibilitySize {
                        Text(topic.arabic)
                            .font(appearance.islamArabicFont(base: 15, relativeTo: .subheadline))
                            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                            .foregroundColor(appearance.accent)
                            .lineLimit(1)
                            .fixedSize()
                            .accessibilityHidden(true)
                    }
                }

                Text(topic.caption)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 3)
    }
}

/// Pages a grammar page leans on or leads to, at its foot above Previous | Next: one row each, the
/// index's own row. A page already on the stack is greyed, not a door back into itself
/// (`OpenScreenLink`, `no-infinite-nav-chains`), and each opens with its own pager.
struct GrammarRelatedSection: View {
    let topics: [ArabicGrammarTopic]
    var title: String = String(localized: "SEE ALSO")

    init(_ topics: [ArabicGrammarTopic], title: String = String(localized: "SEE ALSO")) {
        self.topics = topics
        self.title = title
    }

    var body: some View {
        Section(header: Text(title)) {
            ForEach(topics) { topic in
                #if os(iOS)
                OpenScreenLink(screen: .arabicGrammar, id: topic.rawValue) {
                    topic.pagedDestination
                } label: {
                    GrammarTopicRow(topic: topic)
                }
                #else
                NavigationLink(destination: LazyDestination { topic.destination }) {
                    GrammarTopicRow(topic: topic)
                }
                #endif
            }
        }
    }
}

#if os(iOS)
/// The index's opening card (`ResourceHero`), the way Tajweed Foundations opens on the colors it
/// teaches: the three kinds of word every page is built from, each a door to its page.
private struct GrammarFoundationsHero: View {
    @Environment(\.appearance) private var appearance
    @Binding var open: ArabicGrammarTopic?

    private struct Door: Identifiable {
        let topic: ArabicGrammarTopic
        let name: String
        let arabic: String
        let gloss: String

        var id: String { topic.rawValue }
    }

    private static let doors: [Door] = [
        Door(topic: .noun, name: String(localized: "Noun"), arabic: "اسم", gloss: String(localized: "a name")),
        Door(topic: .verb, name: String(localized: "Verb"), arabic: "فعل", gloss: String(localized: "an action")),
        // Harf, as the headline above says it, with particle as its gloss.
        Door(topic: .harf, name: String(localized: "Harf"), arabic: "حرف", gloss: String(localized: "a particle")),
    ]

    var body: some View {
        ResourceHero(
            eyebrow: String(localized: "ARABIC GRAMMAR"),
            systemImage: "character.textbox.ar",
            headline: String(localized: "Every word is a noun, a verb or a harf"),
            message: String(localized: "Arabic grammar starts there. Then come the endings that show what each word is doing, the verb and its forms, and the sentences they build, with every rule shown in the Quran. Read the pages in order, or look a rule up."),
            stats: [
                ResourceHeroStat("\(ArabicGrammarTopic.allCases.count)".localizedDigits, String(localized: "pages")),
                ResourceHeroStat("3".localizedDigits, String(localized: "kinds of word")),
            ]
        ) {
            doorsView
        }.folding(.message)
    }

    private var doorsView: some View {
        let accent = appearance.accent
        return VStack(alignment: .leading, spacing: 8) {
            Text("EVERY WORD IS ONE OF THREE")
                .font(.system(size: 9, weight: .heavy))
                .tracking(AppLanguage.letterSpacing(1.4))
                .foregroundColor(accent)

            HStack(spacing: 6) {
                ForEach(Self.doors) { door in
                    Button {
                        Settings.shared.hapticFeedback()
                        open = door.topic
                    } label: {
                        chip(door, accent: accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(door.name), \(door.gloss). Opens \(door.topic.title).")
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            // Right to left, like the script: the noun first, on the right.
            .environment(\.layoutDirection, .rightToLeft)
        }
        .padding(.top, 2)
    }

    private func chip(_ door: Door, accent: Color) -> some View {
        VStack(spacing: 2) {
            Text(door.arabic)
                .font(appearance.islamArabicFont(base: 20, relativeTo: .title3))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .foregroundColor(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            // The three chips' words are equals: they wrap, never shrink one by one (Abu, 2026-12-10:
            // "it's chopped"). In Arabic and Urdu the name IS the Arabic word above it (اسم under
            // اسم): said once.
            if door.name != door.arabic {
                Text(door.name)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(door.gloss)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        // The three chips one height, whichever word wraps.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(accent.opacity(0.1))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(accent.opacity(0.35), lineWidth: 1))
        )
        .contentShape(Rectangle())
        // The words inside read left to right again.
        .environment(\.layoutDirection, .leftToRight)
    }
}
#endif
