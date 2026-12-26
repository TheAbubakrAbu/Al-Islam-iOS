import SwiftUI

// Grammar Foundations: the grammar of the Quran, one idea to a page (Docs/Product/Foundations Course
// Practice Design.md, 2026-12-24). It is to the Grammar Course what Tajweed Foundations is to the Tajweed
// Course: the pages you read before a lesson, open while you explain, or turn round to show a student. The
// course teaches in order and in full; these thirteen pages say each idea once, with one picture and a few
// ayahs. No quiz, no order, no progress: those are the course's and Grammar Practice's.
//
// This file is the list of pages and the index. A page's words are GrammarFoundationPages.swift, and its
// pictures GrammarFoundationFigures.swift. Its ayahs are the course's own examples, looked up by reference,
// so an ayah is explained one way in the whole app. Phone and watch; the watch leaves the pictures out.

/// One page of Grammar Foundations, in the order the index lists it.
enum GrammarFoundation: String, CaseIterable, Identifiable {
    case overview, wordKinds, roots
    case cases, genderNumber, theAndA, pronouns, numbers
    case tenses, verbForms
    case sentences, joining, littleWords

    var id: String { rawValue }

    /// The index's sections, in this order.
    enum Group: CaseIterable {
        case start, nouns, verbs, sentences

        var title: String {
            switch self {
            case .start: return String(localized: "START HERE")
            case .nouns: return String(localized: "NOUNS")
            case .verbs: return String(localized: "VERBS")
            case .sentences: return String(localized: "SENTENCES")
            }
        }

        var topics: [GrammarFoundation] { GrammarFoundation.allCases.filter { $0.group == self } }

        /// The section header's symbol (Design Grammar section 9).
        var systemImage: String {
            switch self {
            case .start: return "flag"
            case .nouns: return "tag"
            case .verbs: return "bolt"
            case .sentences: return "text.alignright"
            }
        }
    }

    var group: Group {
        switch self {
        case .overview, .wordKinds, .roots: return .start
        case .cases, .genderNumber, .theAndA, .pronouns, .numbers: return .nouns
        case .tenses, .verbForms: return .verbs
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
            SearchBarWithShare(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                               placeholder: String(localized: "Search Grammar Foundations"),
                               share: PageShare(link: .resource("grammarFoundations"), title: String(localized: "Grammar Foundations")))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #endif
        .scrollDownHost($searchText)
        .islamPageBar()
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
            #if os(iOS)
            OpenScreenLink(screen: .grammarCourse) {
                ArabicGrammarView()
            } label: {
                courseLabel
            }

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
            #if os(iOS)
            AlsoInTheAppHeader(count: 4)
            #else
            AlsoInTheAppHeader(count: 3)
            #endif
        } footer: {
            Text("Every Quran example is the Hafs an Aasim text in the mushaf\u{2019}s own spelling, with its surah and ayah beside it.")
        }
    }

    private var courseLabel: some View {
        TajweedLinkLabel(systemImage: "graduationcap.fill", title: String(localized: "Grammar Course"),
                         caption: String(localized: "The same ideas taught in order and in full, with a question after each step"))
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
