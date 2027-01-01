import SwiftUI

// Grammar Foundations: the grammar of the Quran, one idea to a page (Docs/Product/Foundations Course
// Practice Design.md, 2026-12-24). It is to the Grammar Course what Tajweed Foundations is to the Tajweed
// Course: the pages you read before a lesson, open while you explain, or turn round to show a student. The
// course teaches in order and in full; these twenty-seven pages say each idea once, with one picture and a few
// ayahs. No quiz, no order, no progress: those are the course's and Grammar Practice's.
//
// This file is the list of pages and the index. A page's words are GrammarFoundationPages.swift, and its
// pictures GrammarFoundationFigures.swift. Its ayahs are the course's own examples, looked up by reference,
// so an ayah is explained one way in the whole app. Phone and watch; the watch leaves the pictures out.

/// One page of Grammar Foundations, in the order the index lists it.
enum GrammarFoundation: String, CaseIterable, Identifiable {
    case overview, wordKinds, roots, whatChanges
    case genderNumber, two, soundPlurals, brokenPlurals, theAndA, pronouns, numbers
    case cases, allEndings, noTanween, fiveNouns, hiddenEndings
    case tenses, whoDoesIt, verbForms, passive, weakVerbs
    case verbEndings, fiveVerbs, verbKasrah
    case sentences, joining, littleWords

    var id: String { rawValue }

    /// The index's sections, in this order.
    enum Group: CaseIterable {
        case start, nouns, nounEndings, verbs, verbEndings, sentences

        var title: String {
            switch self {
            case .start: return String(localized: "START HERE")
            case .nouns: return String(localized: "NOUNS")
            case .nounEndings: return String(localized: "HOW NOUNS END")
            case .verbs: return String(localized: "VERBS")
            case .verbEndings: return String(localized: "HOW VERBS END")
            case .sentences: return String(localized: "SENTENCES")
            }
        }

        var topics: [GrammarFoundation] { GrammarFoundation.allCases.filter { $0.group == self } }

        /// The section header's symbol (Design Grammar section 9).
        var systemImage: String {
            switch self {
            case .start: return "flag"
            case .nouns: return "tag"
            case .nounEndings: return HeaderSymbol.marks
            case .verbs: return "bolt"
            case .verbEndings: return "arrow.triangle.branch"
            case .sentences: return "text.alignright"
            }
        }
    }

    var group: Group {
        switch self {
        case .overview, .wordKinds, .roots, .whatChanges: return .start
        case .genderNumber, .two, .soundPlurals, .brokenPlurals, .theAndA, .pronouns, .numbers: return .nouns
        case .cases, .allEndings, .noTanween, .fiveNouns, .hiddenEndings: return .nounEndings
        case .tenses, .whoDoesIt, .verbForms, .passive, .weakVerbs: return .verbs
        case .verbEndings, .fiveVerbs, .verbKasrah: return .verbEndings
        case .sentences, .joining, .littleWords: return .sentences
        }
    }

    var title: String {
        switch self {
        case .overview: return String(localized: "Overview")
        case .wordKinds: return String(localized: "Noun, Verb or Harf")
        case .roots: return String(localized: "Roots and Patterns")
        case .cases: return String(localized: "The Three Cases")
        case .genderNumber: return String(localized: "Gender and Number")
        case .theAndA: return String(localized: "The and A", comment: "Grammar page: the definite and the indefinite noun, the book and a book")
        case .pronouns: return String(localized: "Pronouns")
        case .numbers: return String(localized: "Numbers", comment: "Grammar page: a number and the word it counts")
        case .tenses: return String(localized: "The Verb Tenses")
        case .verbForms: return String(localized: "The Verb Forms")
        case .sentences: return String(localized: "The Two Sentences")
        case .joining: return String(localized: "IDaafah and Adjectives")
        case .littleWords: return String(localized: "Little Words")
        case .whatChanges: return String(localized: "What Changes, What Stays")
        case .two: return String(localized: "Two of a Thing")
        case .soundPlurals: return String(localized: "Plurals by Ending")
        case .brokenPlurals: return String(localized: "Broken Plurals")
        case .allEndings: return String(localized: "Every Noun Ending")
        case .noTanween: return String(localized: "Nouns Without Tanwīn")
        case .fiveNouns: return String(localized: "The Five Nouns")
        case .hiddenEndings: return String(localized: "Endings You Cannot See")
        case .whoDoesIt: return String(localized: "He, She, They")
        case .passive: return String(localized: "It Was Done")
        case .weakVerbs: return String(localized: "Weak Letters")
        case .verbEndings: return String(localized: "The Verb’s Three Endings")
        case .fiveVerbs: return String(localized: "The Five Verbs")
        case .verbKasrah: return String(localized: "A Kasrah on a Verb")
        }
    }

    var caption: String {
        switch self {
        case .overview: return String(localized: "What grammar does, and where to begin")
        case .wordKinds: return String(localized: "The three kinds of word, and how to tell them apart")
        case .roots: return String(localized: "Three letters, and the words that grow from them")
        case .cases: return String(localized: "Why the last vowel moves: u, a, i")
        case .genderNumber: return String(localized: "He or she; one, two or many")
        case .theAndA: return String(localized: "Al in front, or tanween at the end")
        case .pronouns: return String(localized: "Words of their own, and endings")
        case .numbers: return String(localized: "What a number does to the word it counts")
        case .tenses: return String(localized: "Who did it, who does it, and do it")
        case .verbForms: return String(localized: "What added letters do to a verb")
        case .sentences: return String(localized: "One opens on a noun, one on a verb")
        case .joining: return String(localized: "X of Y, and the word that describes")
        case .littleWords: return String(localized: "In, indeed, was, never, did not")
        case .whatChanges: return String(localized: "Which words can change their ending, and which never do")
        case .two: return String(localized: "Two men, two women, and how the ending moves")
        case .soundPlurals: return String(localized: "Many men and many women, with the word left whole")
        case .brokenPlurals: return String(localized: "When the word changes inside to mean many")
        case .allEndings: return String(localized: "One, two and many, for men and women, in all three cases")
        case .noTanween: return String(localized: "Names like Ibrāhīm, and why they never end in -in")
        case .fiveNouns: return String(localized: "Father, brother and three more, which end in a long vowel")
        case .hiddenEndings: return String(localized: "Mūsā, “my Lord”, and other words with a hidden mark")
        case .whoDoesIt: return String(localized: "One verb for a man, a woman, two, and many")
        case .passive: return String(localized: "A verb that does not say who did it")
        case .weakVerbs: return String(localized: "Why a wāw or a yāʾ goes missing from a verb")
        case .verbEndings: return String(localized: "Why a present verb ends in a ḍammah, a fatḥah or a sukūn")
        case .fiveVerbs: return String(localized: "Verbs that end in a nūn, and when they lose it")
        case .verbKasrah: return String(localized: "It is never the ending itself: where it comes from")
        }
    }

    /// The page's name in Arabic: the term a teacher will use.
    var arabic: String {
        switch self {
        case .overview: return "النَّحو"
        case .wordKinds: return "أَقسَامُ الكَلِمَة"
        case .roots: return "الجَذرُ وَالوَزن"
        case .cases: return "الإِعرَاب"
        case .genderNumber: return "الجِنسُ وَالعَدَد"
        case .theAndA: return "المَعرِفَةُ وَالنَّكِرَة"
        case .pronouns: return "الضَّمَائِر"
        case .numbers: return "العَدَدُ وَالمَعدُود"
        case .tenses: return "أَقسَامُ الفِعل"
        case .verbForms: return "أَوزَانُ الفِعل"
        case .sentences: return "الجُملَة"
        case .joining: return "الإِضَافَةُ وَالنَّعت"
        case .littleWords: return "العَوَامِل"
        case .whatChanges: return "المُعرَبُ وَالمَبنِيّ"
        case .two: return "المُثَنَّى"
        case .soundPlurals: return "الجَمعُ السَّالِم"
        case .brokenPlurals: return "جَمعُ التَّكسِير"
        case .allEndings: return "عَلَامَاتُ إِعرَابِ الاِسم"
        case .noTanween: return "المَمنُوعُ مِنَ الصَّرف"
        case .fiveNouns: return "الأَسمَاءُ الخَمسَة"
        case .hiddenEndings: return "الإِعرَابُ المُقَدَّر"
        case .whoDoesIt: return "تَصرِيفُ الفِعل"
        case .passive: return "المَبنِيُّ لِلمَجهُول"
        case .weakVerbs: return "الفِعلُ المُعتَلّ"
        case .verbEndings: return "إِعرَابُ الفِعل"
        case .fiveVerbs: return "الأَفعَالُ الخَمسَة"
        case .verbKasrah: return "الكَسرَةُ فِي الفِعل"
        }
    }

    /// The Latin reading of `arabic`, a small helper under it (the hero's source line).
    var reading: String {
        switch self {
        case .overview: return "an-naḥw"
        case .wordKinds: return "aqsāmu l-kalimah"
        case .roots: return "al-jadhru wa-l-wazn"
        case .cases: return "al-iʿrāb"
        case .genderNumber: return "al-jinsu wa-l-ʿadad"
        case .theAndA: return "al-maʿrifatu wa-n-nakirah"
        case .pronouns: return "aḍ-ḍamāʾir"
        case .numbers: return "al-ʿadadu wa-l-maʿdūd"
        case .tenses: return "aqsāmu l-fiʿl"
        case .verbForms: return "awzānu l-fiʿl"
        case .sentences: return "al-jumlah"
        case .joining: return "al-iḍāfatu wa-n-naʿt"
        case .littleWords: return "al-ʿawāmil"
        case .whatChanges: return "al-muʿrabu wa-l-mabnī"
        case .two: return "al-muthannā"
        case .soundPlurals: return "al-jamʿu s-sālim"
        case .brokenPlurals: return "jamʿu t-taksīr"
        case .allEndings: return "ʿalāmātu iʿrābi l-ism"
        case .noTanween: return "al-mamnūʿu mina ṣ-ṣarf"
        case .fiveNouns: return "al-asmāʾu l-khamsah"
        case .hiddenEndings: return "al-iʿrābu l-muqaddar"
        case .whoDoesIt: return "taṣrīfu l-fiʿl"
        case .passive: return "al-mabniyyu li-l-majhūl"
        case .weakVerbs: return "al-fiʿlu l-muʿtall"
        case .verbEndings: return "iʿrābu l-fiʿl"
        case .fiveVerbs: return "al-afʿālu l-khamsah"
        case .verbKasrah: return "al-kasratu fī l-fiʿl"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "doc.text.magnifyingglass"
        case .wordKinds: return "rectangle.split.3x1"
        case .roots: return "leaf"
        case .cases: return "tag"
        case .genderNumber: return "person.2"
        case .theAndA: return "scope"
        case .pronouns: return "person.crop.circle"
        case .numbers: return "number"
        case .tenses: return "clock.arrow.circlepath"
        case .verbForms: return "10.circle"
        case .sentences: return "text.alignright"
        case .joining: return "link.circle"
        case .littleWords: return "arrow.turn.down.left"
        case .whatChanges: return "lock.open"
        case .two: return "square.on.square"
        case .soundPlurals: return "person.3"
        case .brokenPlurals: return "puzzlepiece"
        case .allEndings: return "tablecells"
        case .noTanween: return "nosign"
        case .fiveNouns: return "hand.raised"
        case .hiddenEndings: return "eye.slash"
        case .whoDoesIt: return "person.2.circle"
        case .passive: return "questionmark.circle"
        case .weakVerbs: return "wind"
        case .verbEndings: return "3.circle"
        case .fiveVerbs: return "5.circle"
        case .verbKasrah: return "arrow.down.right"
        }
    }

    /// What a searcher types for what the page is about, beyond its title and caption.
    var keywords: [String] {
        switch self {
        case .overview: return ["nahw", "sarf", "grammar", "syntax", "morphology", "why learn", "نحو", "صرف"]
        case .wordKinds: return ["ism", "fi'l", "harf", "noun", "verb", "particle", "signs", "kalimah", "اسم", "فعل", "حرف", "كلمة"]
        case .roots: return ["root", "pattern", "wazn", "jidhr", "derived", "doer noun", "faa'il", "maf'ool", "جذر", "وزن"]
        case .cases: return ["i'raab", "iraab", "irab", "raf'", "nasb", "jarr", "marfoo'", "mansoob", "majroor", "case endings", "tanween",
                             "إعراب", "مرفوع", "منصوب", "مجرور"]
        case .genderNumber: return ["masculine", "feminine", "dual", "plural", "singular", "taa marbootah", "broken plural", "مذكر", "مؤنث", "مثنى", "جمع"]
        case .theAndA: return ["definite", "indefinite", "al", "tanween", "article", "معرفة", "نكرة"]
        case .pronouns: return ["pronoun", "dameer", "huwa", "hiya", "anta", "my", "your", "his", "attached", "suffix", "ضمير"]
        case .numbers: return ["number", "count", "counting", "adad", "ma'dood", "tamyeez", "three", "seven", "eleven", "hundred", "thousand",
                               "opposite gender", "عدد", "معدود", "تمييز"]
        case .tenses: return ["past", "present", "command", "maadee", "mudaari'", "amr", "tense", "future", "ماض", "مضارع", "أمر"]
        case .verbForms: return ["forms", "form ii", "form iv", "form x", "awzaan", "mazeed", "added letters", "أوزان", "مزيد"]
        case .sentences: return ["nominal", "verbal", "subject", "predicate", "mubtada", "khabar", "faa'il", "maf'ool bihi", "مبتدأ", "خبر", "فاعل", "مفعول به"]
        case .joining: return ["idafah", "idaafah", "possession", "of", "mudaaf", "adjective", "na't", "sifah", "إضافة", "مضاف", "نعت", "صفة"]
        case .littleWords: return ["inna", "kaana", "lam", "lan", "harf jarr", "sisters", "particles", "إن", "كان", "لم", "لن", "حروف الجر"]
        case .whatChanges: return ["mabni", "mu'rab", "mabnee", "fixed", "indeclinable", "declinable", "مبني", "معرب"]
        case .two: return ["dual", "two", "muthanna", "-aani", "-ayni", "male", "female", "مثنى"]
        case .soundPlurals: return ["sound plural", "plural", "jam' mudhakkar saalim", "jam' mu'annath saalim", "male", "female", "-oona", "-aat", "جمع", "سالم", "مذكر", "مؤنث"]
        case .brokenPlurals: return ["broken plural", "plural", "taksir", "irregular", "kutub", "جمع", "تكسير"]
        case .allEndings: return ["endings", "table", "i'raab", "irab", "case endings", "singular", "dual", "plural", "male", "female", "إعراب", "علامات"]
        case .noTanween: return ["diptote", "mamnoo'", "sarf", "tanween", "ibrahim", "maryam", "ممنوع من الصرف"]
        case .fiveNouns: return ["abu", "aba", "abi", "akhu", "dhu", "father", "brother", "الأسماء الخمسة"]
        case .hiddenEndings: return ["hidden", "muqaddar", "musa", "rabbi", "alif", "yaa", "maqsur", "manqus", "مقدر"]
        case .whoDoesIt: return ["conjugation", "tasreef", "he", "she", "they", "you", "we", "dual", "plural", "male", "female", "تصريف"]
        case .passive: return ["passive", "majhool", "naa'ib al-faa'il", "kutiba", "مبني للمجهول", "نائب الفاعل"]
        case .weakVerbs: return ["weak", "mu'tall", "waaw", "yaa", "hollow", "defective", "معتل"]
        case .verbEndings: return ["mood", "moods", "i'raab", "irab", "marfoo'", "mansoob", "majzoom", "jazm", "lam", "lan", "إعراب", "مجزوم", "مضارع"]
        case .fiveVerbs: return ["noon", "nun", "yaf'aloona", "dropped noon", "الأفعال الخمسة", "حذف النون"]
        case .verbKasrah: return ["kasra", "kasrah", "verb", "majroor", "meeting of two sukoons", "iltiqa", "كسرة", "التقاء الساكنين"]
        }
    }

    /// What a shared link calls this page (`AppLink.foundation`, "?foundation=three-cases"). A key that has
    /// shipped is never renamed: links already sent carry it.
    var linkKey: String {
        switch self {
        case .wordKinds: return "word-kinds"
        case .cases: return "three-cases"
        case .genderNumber: return "gender-number"
        case .theAndA: return "the-and-a"
        case .verbForms: return "verb-forms"
        case .sentences: return "two-sentences"
        case .joining: return "idaafah-adjectives"
        case .littleWords: return "little-words"
        case .whatChanges: return "what-changes"
        case .soundPlurals: return "sound-plurals"
        case .brokenPlurals: return "broken-plurals"
        case .allEndings: return "every-noun-ending"
        case .noTanween: return "no-tanween"
        case .fiveNouns: return "five-nouns"
        case .hiddenEndings: return "hidden-endings"
        case .whoDoesIt: return "who-does-it"
        case .weakVerbs: return "weak-letters"
        case .verbEndings: return "verb-endings"
        case .fiveVerbs: return "five-verbs"
        case .verbKasrah: return "verb-kasrah"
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

    /// The id the page's Share button hands `AppLink.articlePage(id:)`.
    var pageID: String { "GrammarFoundation-\(linkKey)" }

    /// The page a page id belongs to (`AppLink.articlePage(id:)`).
    static func topic(pageID: String) -> GrammarFoundation? {
        let prefix = "GrammarFoundation-"
        guard pageID.hasPrefix(prefix) else { return nil }
        return GrammarFoundation(linkKey: String(pageID.dropFirst(prefix.count)))
    }
}

// MARK: - The index

struct GrammarFoundationsView: View {
    @Environment(\.appearance) private var appearance

    @State private var searchText = ""

    #if os(iOS)
    @State private var barsCollapsed = false
    /// The page a color in the hero opened: Buttons in one List row writing this, with one destination on the
    /// List (two NavigationLinks in one row both fire on any tap).
    @State private var heroTopic: GrammarFoundation?
    #endif

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Every page with its folded search key, built once, never per keystroke.
    private static let searchIndex: [(topic: GrammarFoundation, key: String)] = GrammarFoundation.allCases.map { topic in
        let words = [topic.title, topic.caption, topic.arabic, topic.reading, topic.group.title] + topic.keywords
        return (topic: topic, key: IslamArticles.fold(words.joined(separator: " ")))
    }

    /// Every word has to hit, the rule Tajweed Foundations searches by.
    private var results: [GrammarFoundation] {
        let terms = IslamArticles.fold(query).split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return [] }
        let matched = Self.searchIndex.filter { item in terms.allSatisfy { item.key.contains($0) } }.map(\.topic)
        return SearchRank.sorted(matched, by: query) { topic in [topic.title, topic.arabic] }
    }

    #if DEBUG
    /// `-grammarFoundation <raw value or link key>`: that page pushed as the index appears, for screenshots.
    @State private var debugOpenTopic = false
    private static var debugTopic: GrammarFoundation? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-grammarFoundation"), arguments.indices.contains(index + 1) else { return nil }
        return GrammarFoundation(linkKey: arguments[index + 1])
    }
    #endif

    /// A page's row and its destination: the sections and the search results share it.
    private func topicLink(_ topic: GrammarFoundation) -> some View {
        NavigationLink(destination: LazyDestination { GrammarFoundationPageView(topic: topic) }) {
            GrammarFoundationRow(topic: topic)
        }
    }

    var body: some View {
        List {
            Group {
                if query.isEmpty {
                    #if os(iOS)
                    Section {
                        GrammarFoundationsHero(open: $heroTopic)
                            .articleCardRow()
                    }

                    WhoItIsForSection(text: String(localized: "A quick overview, for those who know some grammar already, and for teachers with a student beside them.")) {
                        OpenScreenLink(screen: .grammarCourse) {
                            ArabicGrammarView()
                        } label: {
                            courseLabel
                        }
                    }
                    #endif

                    ForEach(GrammarFoundation.Group.allCases, id: \.self) { group in
                        Section(header: ResourceSectionHeader(group.title, count: group == .start ? nil : group.topics.count,
                                                              icon: group.systemImage, accentTitle: group == .start)) {
                            ForEach(group.topics) { topicLink($0) }
                        }
                    }

                    alsoInTheAppSection
                } else {
                    let matches = results
                    if matches.isEmpty {
                        Section {
                            EmptyStateView("No grammar pages match \"\(query)\".", symbol: "magnifyingglass", size: .page)
                        }
                    } else {
                        Section(header: ResourceSectionHeader(String(localized: "PAGES"), count: matches.count, icon: "magnifyingglass")) {
                            ForEach(matches) { topicLink($0).scrollDownRow($0.id) }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        #if os(watchOS)
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search"))
        .applyConditionalListStyle()
        #else
        // Before the bottom bar: insets added first sit nearest the content.
        .applyConditionalListStyle()
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                      placeholder: String(localized: "Search Grammar Foundations"))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #endif
        .scrollDownHost($searchText)
        .islamPageBar(resource: "grammarFoundations")
        .navigationTitle("Grammar Foundations")
        .openScreen(.grammarFoundations)
        #if os(iOS)
        .pushDestination(item: $heroTopic) { GrammarFoundationPageView(topic: $0) }
        #endif
        #if DEBUG
        .debugPushDestination(isPresented: $debugOpenTopic) {
            if let topic = Self.debugTopic { GrammarFoundationPageView(topic: topic) }
        }
        .onAppear {
            if Self.debugTopic != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpenTopic = true }
            }
        }
        #endif
    }

    // MARK: Also in the app

    /// The course that teaches the same ideas in order, the practice that asks them, and the pages beside
    /// them, closest first (Design Grammar section 9).
    private var alsoInTheAppSection: some View {
        Section {
            // On the phone the course's door stands at the top, in WHO IT IS FOR.
            #if os(iOS)
            OpenScreenLink(screen: .grammarPractice) {
                GrammarPracticeView()
            } label: {
                TajweedLinkLabel(systemImage: "checkmark.seal.fill", title: String(localized: "Grammar Practice"),
                                 caption: String(localized: "The Grammar Test, and a drill for each skill"))
            }
            #else
            NavigationLink(destination: LazyDestination { ArabicGrammarView() }) { courseLabel }
            #endif

            NavigationLink(destination: LazyDestination { ArabicGrammarTopic.terms.pagedDestination }) {
                TajweedLinkLabel(systemImage: ArabicGrammarTopic.terms.systemImage, title: ArabicGrammarTopic.terms.title,
                                 caption: ArabicGrammarTopic.terms.caption)
            }

            #if os(iOS)
            OpenScreenLink(screen: .tajweedFoundations) {
                TajweedFoundationsView()
            } label: {
                tajweedLabel
            }
            #else
            NavigationLink(destination: LazyDestination { TajweedFoundationsView() }) { tajweedLabel }
            #endif
        } header: {
            AlsoInTheAppHeader(count: 3)
        } footer: {
            Text("Every Quran example is the Hafs an Aasim text in the mushaf\u{2019}s own spelling, with its surah and ayah beside it.")
        }
    }

    private var courseLabel: some View {
        TajweedLinkLabel(systemImage: "graduationcap.fill",
                         title: WatchMetric.pick(String(localized: "New to Grammar? Take the Course"), watch: String(localized: "Grammar Course")),
                         caption: String(localized: "It starts from the very beginning and teaches every idea in order"))
    }

    private var tajweedLabel: some View {
        TajweedLinkLabel(systemImage: "waveform", title: String(localized: "Tajweed Foundations"),
                         caption: String(localized: "Every rule of tajweed, one page each"))
    }
}

/// One page of the index: the row Tajweed Foundations lists its pages with.
private struct GrammarFoundationRow: View {
    let topic: GrammarFoundation

    var body: some View {
        #if os(watchOS)
        WatchIndexRow(topic.title, systemImage: topic.systemImage, arabic: topic.arabic)
        #else
        FoundationTopicRow(systemImage: topic.systemImage, title: topic.title, arabic: topic.arabic, caption: topic.caption)
        #endif
    }
}

#if os(iOS)
/// The index's opening card: the colors a word's job wears in every example of these pages and of the
/// course, each a door to the page that teaches the job. Tajweed Foundations opens on the reader's rule
/// colors the same way (`HeroColorDoors`).
private struct GrammarFoundationsHero: View {
    @Binding var open: GrammarFoundation?

    private static let doors: [(role: GrammarRole, topic: GrammarFoundation)] = [
        (.verb, .tenses), (.doer, .sentences), (.object, .sentences), (.subject, .sentences),
        (.predicate, .sentences), (.majroor, .cases), (.muDaaf, .joining), (.adjective, .joining),
    ]

    var body: some View {
        // The words are `IslamIndexHero`'s, which the Islam tab's search also reads.
        let hero = IslamIndexHero.grammar
        ResourceHero(eyebrow: hero.eyebrow, systemImage: "lightbulb.fill", headline: hero.headline,
                     source: hero.source, message: hero.message) {
            HeroColorDoors(title: String(localized: "WHAT THE GRAMMAR COLORS MARK"), doors: Self.doors.map { door in
                HeroColorDoors.Door(id: door.role.rawValue, name: door.role.english, arabic: door.role.arabic,
                                    color: door.role.color, opens: door.topic.title) { open = door.topic }
            })
        }
        .folding(.message)
    }
}
#endif
