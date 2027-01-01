import SwiftUI

// Tajweed Foundations: Al-Islam's own tajweed reference, one rule to a page.
//
// From 2026-09-23 to 2026-10-03 these pages lived only inside the Tajweed Course, merged lesson by
// lesson (Scripts/tajweed_foundations.py). Abu, 2026-10-03: "bring back tajweed foundations and
// tajweed course ... keep it as Tajweed Course but bring back Tajweed Foundations (but make the
// overview it's own link rather than a huge section) and make it pretty like Pillars and Beliefs".
// So the two are two resources again: the course (TajweedView.swift) teaches in order, with ayahs to
// play and a quiz in each lesson; Foundations is the reference you look a rule up in. The course
// keeps everything that was merged into it, and each page here points at the lesson that practises it.
//
// This file is the index, the Overview (the old screen's long opening sections, now a page of their
// own), and the pieces every page draws with. The fourteen topic pages are TajweedTopics.swift. Both
// compile for the watch, where the index is a plain list and the hero is not drawn.

/// One page of Tajweed Foundations, in the order the index lists it.
enum TajweedTopic: String, CaseIterable, Identifiable {
    case overview
    case improving
    case lips
    case makharij
    case sifaat
    case heavyLight
    case shamsQamar
    case madd
    case qalqalah
    case noonSakinah
    case meemSakinah
    case mushafHints
    case sukoon
    case hamzatulWasl
    case waqf

    var id: String { rawValue }

    /// The index's sections, in this order.
    enum Group: CaseIterable {
        case start, letters, rules, mushaf

        var title: String {
            switch self {
            case .start: return "START HERE"
            case .letters: return "THE LETTERS"
            case .rules: return "THE RULES"
            case .mushaf: return "READING THE MUSHAF"
            }
        }

        var topics: [TajweedTopic] { TajweedTopic.allCases.filter { $0.group == self } }

        /// The section header's symbol (Design Grammar section 9).
        var systemImage: String {
            switch self {
            case .start: return "flag"
            case .letters: return HeaderSymbol.arabicLetters
            case .rules: return "text.badge.checkmark"
            case .mushaf: return "book.closed"
            }
        }
    }

    var group: Group {
        switch self {
        case .overview, .improving: return .start
        case .lips, .makharij, .sifaat, .heavyLight: return .letters
        case .shamsQamar, .madd, .qalqalah, .noonSakinah, .meemSakinah: return .rules
        case .mushafHints, .sukoon, .hamzatulWasl, .waqf: return .mushaf
        }
    }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .improving: return "Improving Your Recitation"
        case .lips: return "Lip Movement"
        case .makharij: return "Makhaarij (Articulation)"
        case .sifaat: return "Sifaat (Letter Qualities)"
        case .heavyLight: return "Heavy and Light"
        case .shamsQamar: return "Shams and Qamar: Al"
        case .madd: return "Madd (Elongation)"
        case .qalqalah: return "Qalqalah"
        case .noonSakinah: return "Noon Saakinah and Tanween"
        case .meemSakinah: return "Meem Saakinah"
        case .mushafHints: return "Tajweed Hints in the MuSHaf"
        case .sukoon: return "4 Sukoon"
        case .hamzatulWasl: return "Hamzatul WaSl"
        case .waqf: return "Waqf (Stopping)"
        }
    }

    var caption: String {
        switch self {
        case .overview: return "What tajweed is, why it matters, and how to begin"
        case .improving: return "Practising alone, listening, and reciting to a teacher"
        case .lips: return "Natural recitation, without overemphasis"
        case .makharij: return "Where each letter is made: the throat, the tongue, the lips"
        case .sifaat: return "The qualities that tell two letters apart"
        case .heavyLight: return "Tafkheem and tarqiq, and the letters that change"
        case .shamsQamar: return "When the laam of ٱلـ is read, and when it merges"
        case .madd: return "Every elongation, and how many counts it takes"
        case .qalqalah: return "The five letters that bounce"
        case .noonSakinah: return "Idhaar, idghaam, iqlaab and ikhfaa"
        case .meemSakinah: return "The three rules of the lips"
        case .mushafHints: return "Reading the rules straight from the script"
        case .sukoon: return "The four sukoon marks, and what each one asks"
        case .hamzatulWasl: return "The connecting hamzah, and how to start on it"
        case .waqf: return "Where to stop, and what changes when you do"
        }
    }

    /// The topic's name in Arabic: the term a teacher will use.
    var arabic: String {
        switch self {
        case .overview: return "التَّجوِيد"
        case .improving: return "تَحسِينُ التِّلَاوَة"
        case .lips: return "الشَّفَتَان"
        case .makharij: return "مَخَارِجُ الحُرُوف"
        case .sifaat: return "صِفَاتُ الحُرُوف"
        case .heavyLight: return "التَّفخِيمُ وَالتَّرقِيق"
        case .shamsQamar: return "الشَّمسِيَّةُ وَالقَمَرِيَّة"
        case .madd: return "المَدّ"
        case .qalqalah: return "القَلقَلَة"
        case .noonSakinah: return "النُّونُ السَّاكِنَة"
        case .meemSakinah: return "المِيمُ السَّاكِنَة"
        case .mushafHints: return "ضَبطُ المُصحَف"
        case .sukoon: return "السُّكُون"
        case .hamzatulWasl: return "هَمزَةُ الوَصل"
        case .waqf: return "الوَقف"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "doc.text.magnifyingglass"
        case .improving: return "chart.line.uptrend.xyaxis"
        case .lips: return "mouth"
        case .makharij: return "speaker.wave.2"
        case .sifaat: return "waveform"
        case .heavyLight: return "scalemass"
        case .shamsQamar: return "sun.max"
        case .madd: return "arrow.left.and.right"
        case .qalqalah: return "arrowshape.bounce.forward"
        case .noonSakinah: return "n.circle"
        case .meemSakinah: return "m.circle"
        case .mushafHints: return "text.magnifyingglass"
        case .sukoon: return "circle.dotted"
        case .hamzatulWasl: return "link"
        case .waqf: return "pause.circle"
        }
    }

    /// What a shared link calls this page (`AppLink.tajweed`, "?tajweed=hamzatul-wasl"). A key that has
    /// shipped is never renamed: links already sent carry it.
    var linkKey: String {
        switch self {
        case .heavyLight: return "heavy-light"
        case .shamsQamar: return "shams-qamar"
        case .noonSakinah: return "noon-sakinah"
        case .meemSakinah: return "meem-sakinah"
        case .mushafHints: return "mushaf-hints"
        case .hamzatulWasl: return "hamzatul-wasl"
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

    /// The page's article in the Ask AI corpus (`IslamArticles`): its view's type name, the id
    /// Scripts/build_islam_corpus.py gives every page it reads (2026-11-23: the Foundations pages are
    /// read for the chat and for "Summarize with AI"). Nil for Sifaat, the alphabet's qualities shelf,
    /// which is a set of letter cards rather than prose.
    var articleID: String? {
        switch self {
        case .overview: return "TajweedOverviewView"
        case .improving: return "TajweedImprovingRecitationView"
        case .lips: return "TajweedLipMovementView"
        case .makharij: return "TajweedMakharijView"
        case .sifaat: return nil
        case .heavyLight: return "TajweedHeavyLightView"
        case .shamsQamar: return "TajweedShamsQamarView"
        case .madd: return "TajweedMaddView"
        case .qalqalah: return "TajweedQalqalahView"
        case .noonSakinah: return "TajweedIdghamIkhfaView"
        case .meemSakinah: return "TajweedMeemSakinahView"
        case .mushafHints: return "TajweedInMushafView"
        case .sukoon: return "TajweedSukoonView"
        case .hamzatulWasl: return "TajweedHamzatulWaslView"
        case .waqf: return "TajweedWaqfView"
        }
    }

    /// The id the page hands `selectableArticleList(article:)` for its Share and AI buttons: its corpus
    /// id, or "Tajweed-sifaat" for the one page the corpus does not carry (a link, no AI).
    var pageID: String { articleID ?? "Tajwīd-\(linkKey)" }

    /// The page an article id or a page id belongs to (`AppLink.articlePage(id:)`, the Ask AI sources).
    static func topic(pageID: String) -> TajweedTopic? {
        allCases.first { $0.pageID == pageID }
    }

    /// The page, with Show as Slides in its bar (LessonSlides.swift; phone only).
    var destination: some View {
        #if os(iOS)
        page.lessonSlides(title: title.localizedDisplay, slides: slides)
        #else
        page
        #endif
    }

    @ViewBuilder
    private var page: some View {
        switch self {
        case .overview: TajweedOverviewView()
        case .improving: TajweedImprovingRecitationView()
        case .lips: TajweedLipMovementView()
        case .makharij: TajweedMakharijView()
        case .sifaat:
            // The qualities shelf of the alphabet's Letter Families: the five opposing pairs and the
            // qualities with no opposite, every one named in Arabic and English (Abu, 2026-09-20).
            // A page of Foundations all the same, so it shares like them, from beside its search bar.
            #if os(iOS)
            LetterFamiliesView(title: String(localized: "Sifaat"), axes: LetterAxis.Shelf.qualities.axes,
                               shareArticle: pageID)
                .openScreen(.letterFamilies, id: "sifaat")
            #else
            LetterFamiliesView(title: String(localized: "Sifaat"), axes: LetterAxis.Shelf.qualities.axes)
                .openScreen(.letterFamilies, id: "sifaat")
            #endif
        case .heavyLight: TajweedHeavyLightView()
        case .shamsQamar: TajweedShamsQamarView()
        case .madd: TajweedMaddView()
        case .qalqalah: TajweedQalqalahView()
        case .noonSakinah: TajweedIdghamIkhfaView()
        case .meemSakinah: TajweedMeemSakinahView()
        case .mushafHints: TajweedInMushafView()
        case .sukoon: TajweedSukoonView()
        case .hamzatulWasl: TajweedHamzatulWaslView()
        case .waqf: TajweedWaqfView()
        }
    }
}

// MARK: - The index

struct TajweedFoundationsView: View {
    @Environment(\.appearance) private var appearance

    @State private var searchText = ""

    #if os(iOS)
    @State private var showTajweedLegend = false
    @State private var barsCollapsed = false
    /// The page a color in the hero opened. The chips are Buttons in ONE List row writing this, with
    /// one destination on the List (two NavigationLinks in one row both fire on any tap).
    @State private var heroTopic: TajweedTopic?
    #endif

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Every page with its folded search key (title, caption, Arabic name and the section it sits
    /// in), built once, never per keystroke.
    private static let searchIndex: [(topic: TajweedTopic, key: String)] = TajweedTopic.allCases.map { topic in
        let english = [topic.title, topic.caption, topic.arabic, topic.group.title]
        // The titles as a translated interface shows them, after the English, where they differ.
        let shown = [topic.title, topic.caption, topic.group.title].map(\.localizedDisplay).filter { !english.contains($0) }
        return (topic: topic, key: IslamArticles.fold((english + shown).joined(separator: " ")))
    }

    /// Every term has to hit, the rule the Prophecies and Miracles indexes search by.
    private var results: [TajweedTopic] {
        let terms = IslamArticles.fold(query).split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return [] }
        let matched = Self.searchIndex.filter { item in terms.allSatisfy { item.key.contains($0) } }.map(\.topic)
        return SearchRank.sorted(matched, by: query) { topic in
            [topic.title, topic.arabic] + [topic.title.localizedDisplay].filter { $0 != topic.title }
        }
    }

    /// A page's row and its destination: the sections and the search results share it.
    private func topicLink(_ topic: TajweedTopic) -> some View {
        NavigationLink(destination: LazyDestination { topic.destination }) {
            TajweedTopicRow(topic: topic)
        }
    }

    #if DEBUG
    /// `-tajweedTopic <rawValue>`: that page pushed as the index appears, for screenshots.
    @State private var debugOpenTopic = false
    @State private var debugOpenFrequency = false
    private static var debugTopic: TajweedTopic? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: "-tajweedTopic"), arguments.indices.contains(idx + 1) else { return nil }
        return TajweedTopic(rawValue: arguments[idx + 1])
    }
    private static var debugSection: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: "-articleSection"), arguments.indices.contains(idx + 1) else { return nil }
        return arguments[idx + 1]
    }
    #endif

    var body: some View {
        List {
            Group {
                if query.isEmpty {
                    #if os(iOS)
                    Section {
                        TajweedFoundationsHero(open: $heroTopic)
                            .articleCardRow()
                    }

                    #if HAS_QURAN
                    if TajweedLessonsStore.isBundled {
                        WhoItIsForSection(text: String(localized: "A quick overview, for those who know some tajwīd already, and for teachers with a student beside them.")) {
                            courseRow
                        }
                    }
                    #endif
                    #endif

                    ForEach(TajweedTopic.Group.allCases, id: \.self) { group in
                        // The titles stay English: the search index folds them. START HERE carries no count,
                        // like the START HERE of every other resource (Design Grammar 9a).
                        Section(header: ResourceSectionHeader(group.title.localizedDisplay,
                                                              count: group == .start ? nil : group.topics.count,
                                                              icon: group.systemImage, accentTitle: group == .start)) {
                            ForEach(group.topics) { topicLink($0) }
                        }

                        #if os(iOS) && HAS_QURAN
                        if group == .start {
                            InPicturesSection(warm: { await TajweedPicturesView.warm() }) {
                                NavigationLink(destination: LazyDestination { TajweedPicturesView() }) {
                                    PictureDoorLabel(title: String(localized: "Tajweed in Pictures"),
                                                     caption: String(localized: "The rule wheel, the madds counted out, and two letters side by side")) {
                                        RuleWheelPlate()
                                    }
                                }
                            }
                        }
                        #endif
                    }

                    alsoInTheAppSection
                } else {
                    // The pages only: the links beside them (the legend, the course, the articles)
                    // are not what a search of this reference is for.
                    let matches = results
                    if matches.isEmpty {
                        Section {
                            EmptyStateView("No tajweed pages match \"\(query)\".", symbol: "magnifyingglass", size: .page)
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
        // The watch has no floating bottom bar to order against, so it is styled here.
        .applyConditionalListStyle()
        #else
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it.
        .applyConditionalListStyle()
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                      placeholder: String(localized: "Search Tajweed Foundations"))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #endif
        .scrollDownHost($searchText)
        .islamPageBar(resource: "tajweedFoundations")
        .navigationTitle("Tajweed Foundations")
        .openScreen(.tajweedFoundations)
        #if os(iOS)
        .pushDestination(isPresented: Binding(
            get: { heroTopic != nil },
            set: { if !$0 { heroTopic = nil } }
        )) {
            if let heroTopic { heroTopic.destination }
        }
        #if HAS_QURAN
        .sheet(isPresented: $showTajweedLegend) {
            SheetNavigationContainer {
                TajweedLegendView()
            }
            .smallMediumSheetPresentation(startLarge: true)
        }
        #endif
        #endif
        #if DEBUG
        .debugPushDestination(isPresented: $debugOpenTopic) {
            // `-articleSection <HEADING>` alongside opens the page on that heading, the way a search
            // result does, so a section far down a page can be screenshot.
            if let topic = Self.debugTopic {
                topic.destination.environment(\.articleScrollTarget, Self.debugSection)
            }
        }
        #if os(iOS) && HAS_QURAN
        // `-tajweedRuleFrequency`: the rule counts pushed as the index appears, for screenshots.
        .debugPushDestination(isPresented: $debugOpenFrequency) { TajweedRuleFrequencyView() }
        #endif
        .onAppear {
            if Self.debugTopic != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpenTopic = true }
            }
            if ProcessInfo.processInfo.arguments.contains("-tajweedRuleFrequency") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpenFrequency = true }
            }
        }
        #endif
    }

    // MARK: Also in the app

    /// Every door from this page to another screen of the app, closest first: the course that teaches
    /// the same rules, the tools beside the pages, then the articles (Design Grammar section 9). It was
    /// three sections until 2026-12-13 (QUICK REFERENCE, PRACTISE IT, LEARN MORE). The riwayah note is
    /// the page's last footer.
    private var alsoInTheAppSection: some View {
        Section {
            #if HAS_QURAN
            if TajweedLessonsStore.isBundled {
                // On the phone the course's door stands at the top, in WHO IT IS FOR.
                #if os(iOS)
                practiceRow
                #else
                courseRow
                #endif
            }
            #endif
            referenceRows
            learnMoreRows
        } header: {
            AlsoInTheAppHeader(count: Self.alsoInTheAppCount)
        } footer: {
            Text("Every page is for Hafs an Aasim, the riwayah of most printed mushafs. Other riwayat apply some of these rules differently.")
        }
    }

    /// The rows `alsoInTheAppSection` draws on this platform: the course (on the watch), its practice, the legend
    /// and the rule counts come with the Quran reader; the two letter indexes and the four articles are
    /// everywhere.
    private static var alsoInTheAppCount: Int {
        var count = 2 + 4
        #if HAS_QURAN
        if TajweedLessonsStore.isBundled { count += 1 }
        #if os(iOS)
        count += 2
        #endif
        #endif
        return count
    }

    /// The tools beside the pages rather than inside one: the reader's color legend, and the
    /// alphabet's two indexes of the letters tajweed is about.
    @ViewBuilder
    private var referenceRows: some View {
        Group {
            // The legend is the Quran reader's colors, so it comes with the reader.
            #if os(iOS) && HAS_QURAN
            Button {
                Settings.shared.hapticFeedback()
                showTajweedLegend = true
            } label: {
                HStack(spacing: 12) {
                    TajweedLinkLabel(systemImage: "paintpalette.fill", title: String(localized: "Tajweed Legend"),
                                     caption: String(localized: "Every rule the Quran reader colors, for Hafs an Aasim"))
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            #endif

            NavigationLink(destination: LazyDestination { LetterFamiliesView() }) {
                TajweedLinkLabel(systemImage: "square.grid.3x3", title: String(localized: "Letter Families"),
                                 caption: String(localized: "Every letter by makhraj, sifaat and rule, in Arabic and English"))
            }

            NavigationLink(destination: LazyDestination { SoundAlikeLettersView() }) {
                TajweedLinkLabel(systemImage: "ear", title: String(localized: "Sound-Alike Letters"),
                                 caption: String(localized: "The pairs people mix up, side by side, with what separates them"))
            }

            // Every colored stretch in Hafs counted by rule (2026-11-16): which rules to learn first.
            #if os(iOS) && HAS_QURAN
            OpenScreenLink(screen: .tajweedRuleFrequency) {
                TajweedRuleFrequencyView()
            } label: {
                TajweedLinkLabel(systemImage: "chart.bar.fill", title: String(localized: "How Often Each Rule Comes"),
                                 caption: String(localized: "Five rules are most of the colors on every page"))
            }
            #endif
        }
    }

    // MARK: The course

    #if HAS_QURAN
    /// The other tajweed resource: the same rules taught in order. The course links back here, so the
    /// row greys out when the course is already on the stack.
    @ViewBuilder
    private var courseRow: some View {
        Group {
            #if os(iOS)
            OpenScreenLink(screen: .tajweedCourse) {
                TajweedCourseView()
            } label: {
                courseLabel
            }
            #else
            NavigationLink(destination: LazyDestination { TajweedCourseView() }) {
                courseLabel
            }
            #endif
        }
    }

    private var courseLabel: some View {
        TajweedLinkLabel(systemImage: "graduationcap.fill",
                         title: WatchMetric.pick(String(localized: "New to Tajwīd? Take the Course"), watch: String(localized: "Tajweed Course")),
                         caption: String(localized: "It starts from the very beginning and teaches every rule in order"))
    }

    #if os(iOS)
    /// The third tajweed resource, the one that asks (TajweedPracticeView.swift).
    private var practiceRow: some View {
        OpenScreenLink(screen: .tajweedPractice) {
            TajweedPracticeView()
        } label: {
            TajweedLinkLabel(systemImage: "checkmark.seal.fill", title: String(localized: "Tajweed Practice"),
                             caption: String(localized: "The Tajweed Test, a drill for each skill, and the tongue twisters"))
        }
    }
    #endif
    #endif

    // MARK: Learn more

    @ViewBuilder
    private var learnMoreRows: some View {
        Group {
            NavigationLink(destination: LazyDestination { QuranPillarView() }) {
                TajweedLinkLabel(systemImage: "book.closed", title: String(localized: "What is the Quran?"),
                                 caption: String(localized: "Its revelation, preservation and names"))
            }

            // The article links back here, so the pair is a corridor; `OpenScreenLink` greys the row
            // when the article is already open. It does not exist on the watch.
            #if os(iOS)
            OpenScreenLink(screen: .tajweedArticle) {
                TajweedView()
            } label: {
                tajweedArticleLabel
            }
            #else
            NavigationLink(destination: LazyDestination { TajweedView() }) {
                tajweedArticleLabel
            }
            #endif

            NavigationLink(destination: LazyDestination { AhrufView() }) {
                TajweedLinkLabel(systemImage: "7.circle", title: String(localized: "What are the 7 AHruf?"),
                                 caption: String(localized: "The seven modes the Quran was revealed in"))
            }

            NavigationLink(destination: LazyDestination { QiraatView() }) {
                TajweedLinkLabel(systemImage: "10.circle", title: String(localized: "What are the 10 Qiraat?"),
                                 caption: String(localized: "The ten readings and their riwayat"))
            }
        }
    }

    private var tajweedArticleLabel: some View {
        TajweedLinkLabel(systemImage: "doc.text", title: String(localized: "What is Tajweed?"),
                         caption: String(localized: "The article, with its sources"))
    }
}

/// One page of the index.
private struct TajweedTopicRow: View {
    let topic: TajweedTopic

    var body: some View {
        #if os(watchOS)
        WatchIndexRow(topic.title.localizedDisplay, systemImage: topic.systemImage, arabic: topic.arabic)
        #else
        FoundationTopicRow(systemImage: topic.systemImage, title: topic.title.localizedDisplay, arabic: topic.arabic,
                           caption: topic.caption.localizedDisplay)
        #endif
    }
}

#if os(iOS)
/// A page of Tajweed Foundations or Grammar Foundations in its index: an accent chip, the title with the
/// topic's Arabic name across from it, and what the page covers under both. The Arabic is never cut: the
/// title wraps first, and at the accessibility sizes, where the row has no room, the Arabic is left out.
struct FoundationTopicRow: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let systemImage: String
    let title: String
    let arabic: String
    let caption: String

    var body: some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: systemImage, size: 30)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 8) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 4)

                    if !dynamicTypeSize.isAccessibilitySize {
                        Text(arabic)
                            .font(appearance.islamArabicFont(base: 15, relativeTo: .subheadline))
                            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                            .foregroundColor(appearance.accent)
                            .lineLimit(1)
                            .fixedSize()
                            .accessibilityHidden(true)
                    }
                }

                Text(caption)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 3)
    }
}
#endif

/// A row that opens a screen beside the pages: the chip, the title and one line.
struct TajweedLinkLabel: View {
    let systemImage: String
    let title: String
    let caption: String

    var body: some View {
        #if os(watchOS)
        WatchIndexRow(title, systemImage: systemImage)
        #else
        phoneBody
        #endif
    }

    private var phoneBody: some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: systemImage, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Text(caption)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}

#if os(iOS)
/// Right under the card of a Foundations and a Course: who the page is for, in a sentence, and the door to the other
/// one (Abu, 2027-01-01: "explain foundations are mostly for those already familiar or who just want to skim and get a
/// quick overview or for teachers ... while the course itself is a whole beginner course"). One look for grammar and
/// for tajweed. The sentence is a row of its own, so it stays readable when the door greys out.
struct WhoItIsForSection<Door: View>: View {
    let text: String
    @ViewBuilder let door: () -> Door

    var body: some View {
        Section {
            Text(text)
                .font(.subheadline)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)

            door()
        } header: {
            ResourceSectionHeader(String(localized: "WHO IT IS FOR"), icon: "person.2")
        }
    }
}

/// The index's opening card (`ResourceHero`), the way Pillars & Beliefs opens on its building: the
/// colors the tajweed mushaf paints, each one a door to the page that teaches the rule it marks. The
/// swatch is the reader's own color for that rule (a custom pick included), so what you learn here is
/// what you see on the page.
private struct TajweedFoundationsHero: View {
    @Binding var open: TajweedTopic?

    private struct Mark: Identifiable {
        let topic: TajweedTopic
        let legend: TajweedLegendCategory
        let name: String
        let arabic: String

        var id: String { topic.rawValue }
    }

    private static let marks: [Mark] = [
        Mark(topic: .noonSakinah, legend: .ikhfaaLight, name: String(localized: "Noon Saakinah"), arabic: "النُّون"),
        Mark(topic: .meemSakinah, legend: .generalGhunnah, name: String(localized: "Meem Saakinah"), arabic: "المِيم"),
        Mark(topic: .madd, legend: .maddConnected, name: String(localized: "Madd"), arabic: "المَدّ"),
        Mark(topic: .qalqalah, legend: .qalqalah, name: String(localized: "Qalqalah"), arabic: "القَلقَلَة"),
        Mark(topic: .heavyLight, legend: .tafkhim, name: String(localized: "Heavy Letters"), arabic: "التَّفخِيم"),
        Mark(topic: .shamsQamar, legend: .lamShamsiyah, name: String(localized: "Solar Laam"), arabic: "الشَّمسِيَّة"),
        Mark(topic: .hamzatulWasl, legend: .hamzatWaslSilent, name: String(localized: "Joining Hamzah"), arabic: "الوَصل"),
        Mark(topic: .sukoon, legend: .droppedLetter, name: String(localized: "Silent Letters"), arabic: "السُّكُون"),
    ]

    var body: some View {
        // The words are `IslamIndexHero`'s, which the Islam tab's search also reads.
        let hero = IslamIndexHero.tajweed
        return ResourceHero(
            eyebrow: hero.eyebrow,
            systemImage: "waveform",
            headline: hero.headline,
            source: hero.source,
            message: hero.message
        ) {
            colors
        }.folding(.message)
    }

    private var colors: some View {
        HeroColorDoors(title: String(localized: "WHAT THE TAJWEED COLORS MARK"), doors: Self.marks.map { mark in
            HeroColorDoors.Door(id: mark.id, name: mark.name, arabic: mark.arabic, color: mark.legend.color,
                                opens: mark.topic.title.localizedDisplay) { open = mark.topic }
        })
    }
}

/// The colors a Foundations index opens on (the tajweed rules', the grammar jobs'), two chips across: each
/// the color, its name in English and Arabic, and a door to the page that teaches it.
struct HeroColorDoors: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    struct Door: Identifiable {
        let id: String
        let name: String
        let arabic: String
        let color: Color
        /// The title of the page it opens, for VoiceOver.
        let opens: String
        let open: () -> Void
    }

    let title: String
    let doors: [Door]

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 9, weight: .heavy))
                .tracking(AppLanguage.letterSpacing(1.4))
                .foregroundColor(accent)

            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
            // each self-sizing pass, which iOS 26 traps on.
            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2, spacing: 6) {
                ForEach(doors) { door in
                    Button {
                        Settings.shared.hapticFeedback()
                        door.open()
                    } label: {
                        chip(door, accent: accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(door.name). Opens \(door.opens).")
                }
            }
        }
        .padding(.top, 2)
    }

    private func chip(_ door: Door, accent: Color) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(door.color)
                .frame(width: 11, height: 11)
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))

            // The chips' names are equals: "Joining Hamzah" wraps rather than shrinking beside "Madd"
            // (Abu, 2026-12-10: "it's chopped").
            Text(door.name)
                .font(.caption.weight(.semibold))
                .foregroundColor(.primary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Text(door.arabic)
                .font(appearance.islamArabicFont(base: 14, relativeTo: .caption))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .foregroundColor(door.color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        // A grid row's chips one height, whichever name wraps.
        .frame(maxHeight: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(accent.opacity(0.1))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(door.color.opacity(0.45), lineWidth: 1))
        )
        .contentShape(Rectangle())
    }
}
#endif

// MARK: - Overview

/// The old index's opening sections (Overview, Why Learn Tajweed?, How to Start Learning, Applicability
/// to Qiraat), which filled the screen before the first topic. A page of their own since 2026-10-03.
struct TajweedOverviewView: View {
    var body: some View {
        List {
            Group {
                Section(header: ArticleHeader(String(localized: "WHAT TAJWEED IS"))) {
                    ArticleLead(String(localized: "Tajweed (تَجوِيد) refers to the science and practice of reciting the Quran correctly and beautifully, by giving each letter its proper articulation and characteristics."), eyebrow: String(localized: "IN SHORT"))

                    ArticleTermCard(String(localized: "Tajweed"), arabic: "تَجوِيد",
                                    meaning: String(localized: "Linguistically, the word tajweed comes from the Arabic root ج-و-د (j-w-d), meaning \"to improve,\" \"to make excellent,\" or \"to perfect.\" In the context of the Quran, it means reciting the words of Allah as they were revealed precisely, clearly, and with care."))

                    ArticleCallout(String(localized: "This guide applies specifically to riwayat Hafs an Aasim, which is the most widely recited qiraah in the world today and the standard riwayah used in the majority of printed mushafs."),
                                   title: String(localized: "Hafs an Aasim"), systemImage: "book.closed.fill")
                }

                Section(header: ArticleHeader(String(localized: "RECITATION AND PRONUNCIATION"))) {
                    ArticleParagraph(verbatim: String(localized: "Recitation (قِرَاءَة qiraah or تِلَاوَة tilawah) refers to the act of reading the Quran. While qiraah simply means \"reading,\" tilawah carries a deeper meaning of reciting with attentiveness, reflection, and adherence to proper method. Quranic recitation is not just reading text; it is the transmission of a preserved oral tradition passed down from the Prophet ﷺ through generations."))

                    ArticleParagraph(verbatim: String(localized: "Pronunciation in Quranic recitation is governed by two key components:"))

                    ArticleVersus(
                        .init(String(localized: "Makhaarij"), arabic: "مَخَارِجُ الحُرُوفِ",
                              caption: String(localized: "The points of articulation: where each letter originates in the mouth or throat.")),
                        .init(String(localized: "Sifaat"), arabic: "صِفَاتُ الحُرُوفِ",
                              caption: String(localized: "The characteristics of those letters, such as heaviness (tafkhim), lightness (tarqiq), or echoing (qalqalah).")),
                        quranic: false
                    )

                    ArticleParagraph(verbatim: String(localized: "Together, they ensure that each letter is pronounced distinctly and correctly."))

                    #if os(iOS) && HAS_QURAN
                    TajweedArt(.compare)
                    #endif

                    // Abu, 2026-10-31: "give each letter its due haqq and instead of treating letters
                    // together just go one by one": the principle the two components serve, and the
                    // two slips it guards against (a vowel leaking into its neighbour; a heavy letter
                    // weighing down a light one).
                    ArticleCallout(paragraphs: [
                        String(localized: "Every letter has its due (haqq): its own makhraj and its own qualities, which it keeps whatever stands beside it. A master of tajweed gives each letter that due one letter at a time, and never lets two letters blur into one sound."),
                        String(localized: "The common slip is to let a neighbouring letter leak in. In يَوۡم the yaa carries a fathah and the waw is silent: ya, then w, then m. Many readers round the fathah toward the waw and say \"yuwm\", with a small dammah that is not written there. Read the yaa with a plain fathah, then close the lips for the waw."),
                        String(localized: "The same leak happens between heavy and light letters. In خَلَقَ the khaa and the qaaf are heavy and the laam between them is light: a heavy laam here is its two neighbours marbled into it. Articulate each letter on its own, then join them."),
                    ], title: String(localized: "One Letter at a Time"), systemImage: "square.stack.3d.up.fill")

                    TajweedWordCard(String(localized: "Letter by letter"), words: [
                        TajweedWord("يَوۡم", "yawm", note: String(localized: "ya + w + m: no dammah on the yaa")),
                        TajweedWord("خَلَقَ", "kha-la-qa", note: String(localized: "khaa heavy, laam light, qaaf heavy")),
                    ])

                    TajweedFix(wrong: String(localized: "\"yuwm\": the waw colouring the yaa"),
                               right: String(localized: "\"yawm\": a plain fathah, then the silent waw"))

                    ArticleParagraph(verbatim: String(localized: "These elements are essential because even slight changes in pronunciation can alter meanings. Tajweed preserves not only the beauty of the Quran, but also its accuracy and integrity. The Quran was revealed to be recited, and Allah commands:"))

                    ScriptureQuote(quran: "73:4", words: 3...5)
                }

                Section(header: ArticleHeader(String(localized: "WHY LEARN TAJWEED?"))) {
                    ArticleStep(String(localized: "1. **Honoring the Quran:** The Quran is the final revelation from Allah. Reciting it with care and precision is a form of respect and reverence for the sacred text. By learning Tajweed, you follow the Prophet ﷺ who recited with the utmost clarity and eloquence."))

                    ArticleStep(String(localized: "2. **Preventing Misunderstandings:** By applying Tajweed rules, you avoid mistakes that may alter the meaning of verses. In some cases, even changing a single sound or stretching a vowel can result in an entirely different meaning."))

                    ArticleStep(String(localized: "3. **Enhancing Spiritual Connection:** Many Muslims find that reciting the Quran with Tajweed enhances their spiritual experience. The attention to detail required encourages mindfulness and deeper reflection on the meaning of the verses, making your recitation more immersive and meaningful."))

                    ArticleStep(String(localized: "4. **Following the Sunnah:** The Prophet Muhammad ﷺ encouraged reciting the Quran beautifully. By learning Tajweed, you honor his teachings and example."))

                    ScriptureQuote(text: "“Whoever does not recite Quran in a nice voice is not from us.” (Ṣaḥīḥ al-Bukhārī 7527)",
                                   arabic: "لَيْسَ مِنَّا مَنْ لَمْ يَتَغَنَّ بِالْقُرْآنِ", dimmed: true)
                }

                Section(header: ArticleHeader(String(localized: "HOW TO START LEARNING"))) {
                    ArticleParagraph(verbatim: String(localized: "Learning Tajweed might seem challenging at first, but there are many resources available today to make the process easier. Traditionally, learning Tajweed was done with a teacher who could guide you through the articulation points and characteristics of each letter."))

                    ArticleParagraph(verbatim: String(localized: "Now, in addition to teachers, there are online platforms, videos, and books that provide step-by-step lessons. For those starting out, focus on mastering the basic rules first and gradually build your skills over time. Practicing consistently is key; recording your recitation can help you catch mistakes and improve pronunciation."))

                    ArticleParagraph(verbatim: String(localized: "Many learners find benefit in joining Tajweed classes or study groups, where they can receive feedback and support from others on the same journey."))
                }

                Section(header: ArticleHeader(String(localized: "APPLICABILITY TO QIRAAT"))) {
                    ArticleCallout(paragraphs: [
                        String(localized: "Other riwayat, such as Warsh an Naafi, Khalaf an Hamzah, and others, may differ slightly in their application of tajweed rules, including elongations (madd), treatment of hamzah, and certain pronunciation details. These differences stem from authentic variations rooted in classical Arabic dialects and were transmitted through reliable chains of recitation."),
                        String(localized: "As a result, some rules explained in this guide may not apply identically to other riwayat. These variations in tajweed application and pronunciation reflect the dialects of the Arabs in which Allah revealed the Quran: the Prophet ﷺ recited and taught them, saying of two different readings, \"It was revealed in this way\" (Sahih al-Bukhari 2419), and have been preserved exactly through continuous transmission. They highlight the richness, flexibility, and authenticity of the Quranic recitation tradition."),
                    ], title: String(localized: "Other Riwaayaat"), systemImage: "books.vertical.fill")
                }

                Section(header: ArticleHeader(String(localized: "IN SUMMARY"))) {
                    ArticleClosing(String(localized: "For this reason, learning and applying tajweed is a means of preserving the exact words of the Quran as they were revealed and recited by the Prophet ﷺ, ensuring that its message remains unchanged across generations."))
                }

                TajweedCourseLessons([
                    TajweedCourseLesson(id: "what-is-tajweed", title: String(localized: "What Tajweed Is")),
                    TajweedCourseLesson(id: "tajweed-principles-errors", title: String(localized: "Every Letter's Two Dues")),
                ])
            }
            .themedListRowBackground()
        }
        .selectableArticleList(article: "TajweedOverviewView", kind: .page)
        .keepsTashkeel(asTyped: false)
        .navigationTitle("Overview")
    }
}

// MARK: - The pages' pieces

/// A word and how it reads: the Foundations pages' examples. `note` is the line under the reading
/// ("Version 1: apply the next-letter rule").
struct TajweedWord: Hashable {
    let arabic: String
    let reading: String
    var note: String = ""

    init(_ arabic: String, _ reading: String, note: String = "") {
        self.arabic = arabic
        self.reading = reading
        self.note = note
    }
}

/// A card of example words under a small label. Side by side (the reading leading, the Arabic
/// trailing) for single words; `stacked` sets the Arabic on its own line above the reading, for the
/// before-and-after pairs that are too long to share a line.
struct TajweedWordCard: View {
    @Environment(\.appearance) private var appearance

    let title: String
    /// A line under the label saying when these words apply ("With fathah or dammah").
    var note: String? = nil
    let words: [TajweedWord]
    var stacked: Bool = false
    var size: CGFloat = 26

    init(_ title: String = String(localized: "Examples"), note: String? = nil, words: [TajweedWord], stacked: Bool = false,
         size: CGFloat = 26) {
        self.title = title
        self.note = note
        self.words = words
        self.stacked = stacked
        self.size = size
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                TajweedCardTitle(title)
                if let note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                if index > 0 {
                    Divider().opacity(0.6)
                }
                if stacked {
                    VStack(alignment: .leading, spacing: 4) {
                        stackedArabic(word.arabic, isFirst: index == 0)
                        reading(word)
                    }
                } else {
                    HStack(alignment: .center, spacing: 12) {
                        reading(word)
                        Spacer(minLength: 12)
                        arabic(word.arabic)
                            .layoutPriority(1)
                    }
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.45, radius: 14))
        .padding(.vertical, 3)
    }

    /// A word on its own line; "written ← said" is drawn as the two of them side by side.
    @ViewBuilder
    private func stackedArabic(_ text: String, isFirst: Bool) -> some View {
        #if os(iOS)
        let sides = text.components(separatedBy: " ← ")
        if sides.count == 2 {
            TajweedWrittenSaid(written: sides[0], said: sides[1], isNamed: isFirst, size: size)
        } else {
            stackedLine(text)
        }
        #else
        stackedLine(text)
        #endif
    }

    private func stackedLine(_ text: String) -> some View {
        arabic(text)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // On the right, as Arabic sits, in either interface.
            .environment(\.layoutDirection, .leftToRight)
    }

    private func arabic(_ text: String) -> some View {
        Text(text.decomposingAlefMadda)
            .font(appearance.quranArabicFont(size: size, relativeTo: .title2))
            .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
            .foregroundColor(.primary)
            .multilineTextAlignment(.trailing)
            .environment(\.layoutDirection, .leftToRight)
            // The mushaf faces carry a very tall line box; trim it so a list of words reads as a list.
            .padding(.vertical, appearance.quranUsesCustomArabicFace ? -5 : 0)
    }

    private func reading(_ word: TajweedWord) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(marked: word.reading)
                .font(.subheadline)
                // A transliteration keeps its own direction; a reading written in words follows the interface.
                .leftToRightContent(!word.reading.containsArabicScript)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
            if !word.note.isEmpty {
                Text(word.note)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#if os(iOS)
/// What is written, then what is said, from the right: the letters that change lit in both.
private struct TajweedWrittenSaid: View {
    @Environment(\.appearance) private var appearance

    let written: String
    let said: String
    /// The two names over the tiles, on a card's first pair only.
    let isNamed: Bool
    let size: CGFloat

    var body: some View {
        let pair = Self.marked(written.decomposingAlefMadda, said.decomposingAlefMadda)
        HStack(alignment: .bottom, spacing: 8) {
            tile(pair.written, name: String(localized: "Written"), ground: Color.primary.opacity(0.05))
            // The same word twice is a word nothing happens to.
            Image(systemName: written == said ? "equal" : "arrow.forward")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(height: 52)
            tile(pair.said, name: String(localized: "Said"), ground: appearance.accent.opacity(0.13))
        }
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private func tile(_ word: String, name: String, ground: Color) -> some View {
        VStack(spacing: 4) {
            if isNamed {
                Text(name).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            }
            DiagramArabic(word, size: size, lit: appearance.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ground))
        }
    }

    /// The two in `DiagramPaint`'s brackets, from the first letter that differs; in a phrase, up to the last.
    static func marked(_ written: String, _ said: String) -> (written: String, said: String) {
        let head = zip(written, said).prefix { $0 == $1 }.count
        let room = min(written.count, said.count) - head
        let tail = written.contains(" ") ? min(room, zip(written.reversed(), said.reversed()).prefix { $0 == $1 }.count) : 0
        func mark(_ word: String) -> String {
            let middle = word.dropFirst(head).dropLast(tail)
            return middle.isEmpty ? word : word.prefix(head) + "[" + middle + "]" + word.suffix(tail)
        }
        return (mark(written), mark(said))
    }
}
#endif

/// A line of the Quran set on its own card, centered, under an optional label and with how it reads
/// under it. `quranic` false sets a line from outside the Quran (a hadith) in the face the Hadith tab
/// reads it in, for the pages that set the two side by side (the 4 Sukoon page's two sukoons).
struct TajweedArabicLine: View {
    @Environment(\.appearance) private var appearance

    let arabic: String
    var title: String? = nil
    var caption: String? = nil
    var size: CGFloat = 26
    var quranic: Bool = true

    init(_ arabic: String, title: String? = nil, caption: String? = nil, size: CGFloat = 26, quranic: Bool = true) {
        self.arabic = arabic
        self.title = title
        self.caption = caption
        self.size = size
        self.quranic = quranic
    }

    var body: some View {
        VStack(spacing: 8) {
            if let title, !title.isEmpty {
                // A title can cite a reference ("In the Quran: 98:8"): in the reader's digits, as every
                // other reference in an Arabic or Urdu interface is.
                TajweedCardTitle(title.localizedDigits)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // A hadith or a line of a poem is written as this page writes them (`keepsTashkeel(asTyped:)`).
            Text((quranic ? arabic : appearance.tashkeel(arabic)).decomposingAlefMadda)
                .font(quranic ? appearance.quranArabicFont(size: size, relativeTo: .title2)
                              : appearance.islamArabicFont(base: size, relativeTo: .title2))
                .arabicFontDesign(custom: quranic ? appearance.quranUsesCustomArabicFace : appearance.islamUsesCustomArabicFace)
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

            if let caption, !caption.isEmpty {
                Text(quranic ? caption : appearance.proseTashkeel(caption))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(ArticleCardGround(accent: appearance.accent, strength: 0.45, radius: 14))
        .padding(.vertical, 3)
    }
}

/// The one line of a rule worth seeing at a glance ("Length: 2 counts", "مْ + ب = Ikhfaa Shafawi"),
/// set in the accent with its icon.
struct TajweedKeyLine: View {
    @Environment(\.appearance) private var appearance

    let text: String
    var systemImage: String = "key.fill"

    init(_ text: String, systemImage: String = "key.fill") {
        self.text = text
        self.systemImage = systemImage
    }

    var body: some View {
        let accent = appearance.accent
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.bold))
                .foregroundColor(accent)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(accent.opacity(0.13))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(accent.opacity(0.25), lineWidth: 1))
        )
        .padding(.vertical, 2)
    }
}

/// A common mistake and its correction, the way the course sets them: INSTEAD OF in red, DO THIS in
/// green.
struct TajweedFix: View {
    let wrong: String
    let right: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            line(String(localized: "Instead of"), wrong, color: .red, weight: .regular)
            line(String(localized: "Do this"), right, color: .green, weight: .semibold)
        }
        .padding(.vertical, 4)
    }

    private func line(_ label: String, _ text: String, color: Color, weight: Font.Weight) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label.localizedUppercase)
                .font(.system(size: 9.5, weight: .heavy))
                .tracking(AppLanguage.letterSpacing(0.5))
                .foregroundColor(color)
                .fixedSize()
                .frame(minWidth: 70)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(color.opacity(0.14)))
            Text(text)
                .font(.subheadline.weight(weight))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The label a card or a strip of letter tiles carries, set the way `ArticleChecklist` sets its title
/// so the pieces on a page read as one family.
struct TajweedCardTitle: View {
    @Environment(\.appearance) private var appearance
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.bold))
            .foregroundColor(appearance.accent)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A strip of the alphabet's letter tiles under its label; each tile opens that letter's page
/// (Abu, 2026-09-20: tiles, not a line of text).
struct TajweedLetterStrip: View {
    let title: String?
    var note: String? = nil
    let letters: [String]
    var tint: Color? = nil
    let onOpen: (LetterData) -> Void

    init(_ title: String? = nil, note: String? = nil, letters: [String], tint: Color? = nil,
         onOpen: @escaping (LetterData) -> Void) {
        self.title = title
        self.note = note
        self.letters = letters
        self.tint = tint
        self.onOpen = onOpen
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                TajweedCardTitle(title)
            }
            if let note, !note.isEmpty {
                Text(note)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            LetterTileStrip(letters: letters, tint: tint, onOpen: onOpen)
        }
        .padding(.vertical, 2)
    }
}

/// One of the alphabet's letter families, as the row that opens its page.
struct TajweedFamilyRow: View {
    let family: LetterFamily

    init(_ family: LetterFamily) { self.family = family }

    var body: some View {
        LetterFamilyLink(family: family) {
            LetterTraitRow(
                systemImage: family.systemImage,
                tint: family.legendColor,
                title: family.title,
                arabic: family.arabic,
                caption: family.summary,
                letters: family.letters
            )
        }
    }
}

/// A lesson of the Tajweed Course, as a page names it.
struct TajweedCourseLesson: Hashable {
    let id: String
    let title: String
}

/// The foot of a Foundations page: the course lessons that practise its rule. The two tajweed
/// resources cover one subject, so each reference page points at its practice. Each row greys out
/// when that lesson is already open further up the stack (`TajweedLessonLink`).
struct TajweedCourseLessons: View {
    let lessons: [TajweedCourseLesson]

    init(_ lessons: [TajweedCourseLesson]) { self.lessons = lessons }

    var body: some View {
        if TajweedLessonsStore.isBundled, !lessons.isEmpty {
            Section(header: ArticleHeader(String(localized: "IN THE TAJWEED COURSE"))) {
                ForEach(lessons, id: \.self) { lesson in
                    TajweedLessonLink(lessonID: lesson.id) {
                        TajweedLinkLabel(systemImage: "graduationcap.fill", title: lesson.title,
                                         caption: String(localized: "Practise it lesson by lesson"))
                    }
                }
            }
        }
    }
}
