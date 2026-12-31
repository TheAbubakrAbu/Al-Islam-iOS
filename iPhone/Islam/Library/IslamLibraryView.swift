#if os(iOS)
import SwiftUI

/// The six reading libraries opened as Islamic resources on 2026-11-24 (Abu: "Stories of prophets
/// Islamic resource", "Sahaba, Ahlul Bayt, Salaf Islamic resource", "Refuting religions Islamic resource",
/// "Preservation/Compilation of Quran resource", "Science of Hadiths Islamic resource", "Domino Process
/// proving Islam Islamic resource"), drawn as one screen over their catalog home, the way Proving Islam
/// draws its own: the hero, the chapters numbered straight through their groups, the libraries beside
/// them, and the same search (Topics, Match, Words, Without, Best Match) over every page the library
/// lists.
///
/// A library's chapters are its own pages (the six content files in this folder) and, in the same reading
/// order, the Pillars & Beliefs and Proving Islam pages already written on its subject
/// (`IslamArticleCatalog.members`): Refuting Religions lists Answering Christianity, Science of Hadith
/// lists The Sciences of Hadith. Those rows say where they live and open the page as it is, so nothing is
/// written twice.
struct IslamLibraryView: View {
    let home: IslamArticleHome
    /// An article to push on top of the index as it appears: a result on the Islam tab's root.
    var openArticle: IslamArticleOpenRequest?

    init(home: IslamArticleHome, openArticle: IslamArticleOpenRequest? = nil) {
        self.home = home
        self.openArticle = openArticle
    }

    @Environment(\.appearance) private var appearance

    @State private var searchText = ""
    @State private var barsCollapsed = false
    @State private var scrollTarget: String?
    @StateObject private var search = IslamArticleSearchModel()
    @State private var searchFilters = IslamSearchFilters.remembered()
    /// Stories of the Prophets: the stories, or the prophets themselves (`StoriesListing`).
    @AppStorage(StoriesListing.storageKey) private var storiesListingRaw = StoriesListing.stories.rawValue

    private var storiesListing: StoriesListing { StoriesListing(rawValue: storiesListingRaw) ?? .stories }

    /// The chapters the index lists. Stories of the Prophets also owns the prophets' own pages
    /// (`IslamArticleCatalog.prophetGroups`), which its Prophets view lists and this one does not.
    private var groups: [IslamArticleGroup] {
        (home == .stories ? IslamArticleCatalog.storiesGroups : IslamArticleCatalog.groups(for: home))
            .filter { !$0.entries.isEmpty }
    }

    var body: some View {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        ScrollViewReader { proxy in
            List {
                Group {
                    if query.isEmpty {
                        ResourceHeroSection(hero.folding(.message))

                        if let pictures = FaithPictures(home: home) {
                            FaithPicturesSection(pictures: pictures)
                        }

                        if home == .stories {
                            storiesSwitch
                        }

                        if home == .stories && storiesListing == .prophets {
                            prophetSections
                        } else {
                            chapterSections
                        }

                        relatedSection
                    } else {
                        if searchFilters.shows(.askAI) {
                            SearchTermsSection(searchText: $searchText)
                            AskAISearchSection(query: query)
                        }

                        IslamArticleSearchSections(
                            query: query,
                            homes: [home],
                            contentHits: search.contentHits,
                            isSearching: search.isSearching,
                            onScrollTo: { entry in
                                withAnimation { searchText = "" }
                                // A prophet's own page is a row of the Prophets view, a story of the other.
                                if home == .stories {
                                    let isProphet = IslamArticleCatalog.prophetGroups.contains { $0.entries.contains(entry) }
                                    storiesListingRaw = (isProphet ? StoriesListing.prophets : .stories).rawValue
                                }
                                scrollTarget = entry.listID
                            },
                            filters: searchFilters,
                            reference: search.reference
                        )
                    }
                }
                .themedListRowBackground()
            }
            .englishArticle()
            .applyConditionalListStyle()
            .autoOpenArticle(openArticle, home: home)
            .islamSearchFilterChrome($searchFilters, isSearching: !query.isEmpty, homes: [home],
                                     kinds: [.scripture, .articles, .passages, .askAI])
            .islamArticleIndexSearch(home, searchText: $searchText, barsCollapsed: $barsCollapsed,
                                     scrollTarget: scrollTarget, proxy: proxy)
        }
        .islamPageBar(resource: home.resourceID)
        .navigationTitle(home.title)
        .onAppear {
            IslamArticleSearchModel.prewarm()
            #if DEBUG
            if let seeded = IslamSearchDebug.launchQuery("-librarySearch"), searchText.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { searchText = seeded }
            }
            // `-libraryScrollTo <key>` (e.g. "dhul-kifl"): that page's row at the top, the only
            // headless way to a section far down a long library (2026-12-22, for a section icon).
            let arguments = ProcessInfo.processInfo.arguments
            if let idx = arguments.firstIndex(of: "-libraryScrollTo"), arguments.indices.contains(idx + 1),
               let entry = groups.flatMap(\.entries).first(where: { $0.debugKey == arguments[idx + 1] }) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { scrollTarget = entry.listID }
            }
            #endif
        }
        .onChange(of: searchText) { text in
            search.update(query: text, homes: [home], filters: searchFilters)
            if !text.isEmpty { scrollTarget = nil }
        }
        .onChange(of: searchFilters) { filters in
            search.update(query: searchText, homes: [home], filters: filters)
        }
    }

    // MARK: Chapters

    /// The chapters, numbered straight through the groups, so "chapter 9" means one page wherever it
    /// is said.
    @ViewBuilder
    private var chapterSections: some View {
        let groups = groups
        let offsets = groups.indices.map { index in groups[..<index].reduce(0) { $0 + $1.entries.count } }
        // A page opened here turns through this library in its reading order, the pages it borrows
        // from Pillars & Beliefs and Proving Islam included (`ArticlePager`).
        let order = ArticleReadingOrder(groups)
        ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
            Section(header: ResourceSectionHeader(group.title, count: group.entries.count, icon: group.systemImage)) {
                ForEach(Array(group.entries.enumerated()), id: \.element.id) { position, entry in
                    chapterRow(entry, number: offsets[index] + position + 1, order: order)
                }
            }
            if group.title == Self.qiraatGroupTitle {
                qiraatToolsSection
            }
        }
    }

    /// Preservation of the Quran's qiraat part, which the Qiraat tools follow (`qiraatToolsSection`).
    static let qiraatGroupTitle = "THE AḤRUF AND THE QIRĀʾĀT"

    /// The Qiraat tools under the qiraat pages (Abu, 2026-11-30: "Put all the qiraat stuff in preservation
    /// of the Quran and in qiraat explorer"): the Explorer and Compare Two, the ten imams and twenty
    /// narrators, the chains, and the statistics, which opened only from inside The 10 Qiraat.
    private var qiraatToolsSection: some View {
        Section(header: ResourceSectionHeader("EXPLORE THE QIRĀʾĀT", count: Self.qiraatToolCount, icon: "sparkle.magnifyingglass")) {
            QiraatExplorerDoors()
            QiraatStudyDoors()
        }
    }

    private static var qiraatToolCount: Int {
        #if HAS_QURAN
        return 5
        #else
        return 3
        #endif
    }

    private func chapterRow(_ entry: IslamArticleEntry, number: Int, order: ArticleReadingOrder) -> some View {
        NavigationLink(destination: LazyDestination { IslamArticleCatalog.destination(entry, order: order) }) {
            // Read in order, so numbered (Design Grammar section 9). A prophet's first chapter carries his
            // name in Arabic (Abu: "would be nice if each prophet has the arabi name after"), every chapter
            // its tags (2026-11-24), and a page another resource owns says where it lives: it opens as it
            // is there.
            ResourcePageRowLabel(leading: .number(number),
                                 title: entry.title,
                                 arabic: LibraryTags.arabic(for: entry.id),
                                 caption: IslamLibraryTaglines.all[entry.id],
                                 tags: LibraryTags.tags(for: entry.id),
                                 livesIn: entry.home != home ? entry.home.title : nil)
        }
        .id(entry.listID)
        .islamArticleRowActions(title: entry.title, copyText: nil, onScrollTo: nil)
    }

    // MARK: Prophets

    /// Stories of the Prophets as a list of the prophets themselves (Abu, 2026-11-25: "allow me to click
    /// on a button or picker and it just shows me prophets rather than stories like it shows 25 prophets
    /// plus other prophets one for each"): the 25 the Quran names, a page each, numbered in the order
    /// they were sent, then the names known from outside it, each with how his prophethood is known.
    @ViewBuilder
    private var prophetSections: some View {
        ForEach(IslamArticleCatalog.prophetGroups) { group in
            // The group's own title ("THE 25 PROPHETS NAMED IN THE QURAN") wraps to two lines beside the
            // count pill, which says the 25 already.
            Section(header: ResourceSectionHeader("NAMED IN THE QURAN", count: group.entries.count, icon: group.systemImage)) {
                ForEach(Array(group.entries.enumerated()), id: \.element.id) { position, entry in
                    chapterRow(entry, number: position + 1,
                               order: ArticleReadingOrder(IslamArticleCatalog.prophetGroups))
                }
            }
        }

        Section(
            header: ResourceSectionHeader("BEYOND THE 25", count: OtherProphet.all.count, icon: "person.fill.questionmark"),
            // An English page, like every library: said as written, not looked up in the catalog.
            footer: Text(verbatim: "A Muslim believes in every prophet Allah sent, named or not, and calls a particular person a prophet only on evidence. Each name here says how it is known: from the Quran, from the sound Sunnah, or only from the People of the Book, whose reports are neither believed nor denied.")
        ) {
            ForEach(OtherProphet.all) { prophet in
                otherProphetRow(prophet)
            }
        }
    }

    private func otherProphetRow(_ prophet: OtherProphet) -> some View {
        NavigationLink(destination: LazyDestination {
            IslamArticleCatalog.destination(id: prophet.article, section: prophet.section)
        }) {
            // Not numbered: these names are not read in an order (Design Grammar section 9).
            ResourcePageRowLabel(leading: .symbol("person.fill"),
                                 title: prophet.name,
                                 arabic: prophet.arabic,
                                 caption: prophet.line,
                                 tags: [prophet.standing.tag])
        }
        .id("other_prophet_\(prophet.id)")
    }

    // MARK: Beside it

    /// The libraries and pages that carry the subject on: one section, a door each.
    private var relatedSection: some View {
        AlsoInTheAppSection(doors: related, footer: footer)
    }

    /// Stories of the Prophets' two listings, under the hero: the system segmented control, as on every
    /// resource with modes (the Alphabet's Letters / Learn).
    private var storiesSwitch: some View {
        Section {
            Picker(AppLanguage.article("Stories of the Prophets"), selection: Binding(
                get: { storiesListing },
                // A plain assignment: an animated selection makes the segmented indicator slide,
                // snap back and slide again (the rule at `SettingsQuranView.arabicFontPicker`).
                set: { chosen in
                    Settings.shared.hapticFeedback()
                    storiesListingRaw = chosen.rawValue
                }
            )) {
                Text(verbatim: AppLanguage.article("Stories")).tag(StoriesListing.stories)
                Text(verbatim: AppLanguage.article("Prophets")).tag(StoriesListing.prophets)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }

    private var related: [ArticleDoor] {
        switch home {
        case .stories: return [.library(.miraclesOfProphets), .article("ProphetsView"), .home(.companions)]
        case .companions: return [.home(.hadithScience), .article("AqeedahMadhabView"), .article("ShiaAnswerView")]
        case .religions: return [.home(.domino), .provingIslam, .library(.propheciesOfProphet)]
        case .preservation: return [.library(.miraclesOfQuran), .article("TafsirView"), .home(.hadithScience)]
        case .hadithScience: return [.home(.companions), .home(.preservation), .library(.sunnahsOfProphet)]
        case .domino: return [.provingIslam, .home(.religions), .article("BecomeMuslimView")]
        default: return []
        }
    }

    private var footer: String {
        let rule = "Every āyah is quoted from the Quran text bundled with the app and every hadith from its collections, Ṣaḥīḥ or ḥasan only. Stories and reports the scholars grade weak, and the tales of the People of the Book, are left out."
        switch home {
        case .stories:
            return "Every āyah is quoted from the Quran text bundled with the app and every hadith from its collections, Ṣaḥīḥ or ḥasan only. Reports the scholars grade weak are left out or named as weak, and whatever is known only from the People of the Book is labelled Isrāʾīliyyāt where it is told: neither believed nor denied, as the Prophet taught. The counts of each name are found word by word in the app’s Quran text."
        case .domino:
            return "Adapted from the Domino Process daʿwah workshops: one argument in three sessions, from reality to a Creator, from a Creator to revelation, from revelation to Islam. " + rule
        case .religions:
            return "Each faith is described the way its own followers describe it before it is answered. " + rule
        default:
            return rule
        }
    }

    // MARK: Hero

    private var hero: ResourceHero<AnyView> {
        let rows = groups.reduce(0) { $0 + $1.entries.count }
        switch home {
        case .stories:
            return ResourceHero(
                eyebrow: "QIṢĀṢ AL-ANBIYĀʾ",
                systemImage: "scroll.fill",
                headline: "There was certainly in their stories a lesson for those of understanding.",
                source: "Quran 12:111",
                message: "From the clay of Ādam to the seal of the prophets, a chapter for every prophet the Quran names, as the Quran and the sound Sunnah tell it: his name and what it means, his family, the people he was sent to, and every āyah that names him. What is known only from the People of the Book is marked as Isrāʾīliyyāt.",
                stats: [ResourceHeroStat("\(rows)", "chapters"), ResourceHeroStat("25", "prophets named"),
                        ResourceHeroStat("\(groups.count)", "parts")]
            ) { AnyView(ProphetStoriesArt()) }
        case .companions:
            return ResourceHero(
                eyebrow: "THE BEST OF GENERATIONS",
                systemImage: "person.3.fill",
                headline: "Allah is pleased with them and they are pleased with Him.",
                source: "Quran 9:100",
                message: "The Companions who carried the Quran and the Sunnah to us, the household of the Prophet (peace be upon him), and the generations who learned from them: who they were, what they did, and why Ahl as-Sunnah love every one of them.",
                stats: [ResourceHeroStat("\(rows)", "chapters"), ResourceHeroStat("3", "best generations"),
                        ResourceHeroStat("10", "promised Paradise")]
            ) { AnyView(BestGenerationsArt()) }
        case .religions:
            return ResourceHero(
                eyebrow: "ANSWERED WITH WISDOM",
                systemImage: "signpost.right.fill",
                headline: "Say, \u{201C}Produce your proof, if you should be truthful.\u{201D}",
                source: "Quran 2:111",
                message: "The world\u{2019}s faiths and worldviews, each described the way its own followers describe it, then answered from the Quran, the Sunnah and sound reason, the way the Quran itself argues: with wisdom, good counsel and the best of manners.",
                stats: [ResourceHeroStat("\(rows)", "chapters"), ResourceHeroStat("\(groups.count)", "parts"),
                        ResourceHeroStat("1", "straight path")]
            ) { AnyView(StraightPathArt()) }
        case .preservation:
            return ResourceHero(
                eyebrow: "KEPT AS PROMISED",
                systemImage: "lock.doc.fill",
                headline: "Indeed, it is We who sent down the Qur\u{2019}an and indeed, We will be its guardian.",
                source: "Quran 15:9",
                message: "How the Quran came down over twenty-three years, lived in the hearts of the Companions, was written in the Prophet\u{2019}s lifetime, gathered by Abū Bakr, copied by ʿUthmān, dotted and vowelled, and reached us letter by letter, with the critics\u{2019} questions answered.",
                stats: [ResourceHeroStat("\(rows)", "chapters"), ResourceHeroStat("23", "years revealed"),
                        ResourceHeroStat("114", "surahs")]
            ) { AnyView(QuranTwoWaysArt()) }
        case .hadithScience:
            return ResourceHero(
                eyebrow: "MUṢṬALAḤ AL-HADITH",
                systemImage: "link",
                headline: "If there comes to you a disobedient one with information, investigate.",
                source: "Quran 49:6",
                message: "The science that weighed every narrator and every chain, so that what the Prophet (peace be upon him) said could be told apart from what was said about him: its terms, its critics, its books, its answer to the forgers, and how to read a grade yourself.",
                stats: [ResourceHeroStat("\(rows)", "chapters"), ResourceHeroStat("5", "conditions of ṣaḥīḥ"),
                        ResourceHeroStat("\(groups.count)", "parts")]
            ) { AnyView(SahihConditionsArt()) }
        case .domino:
            return ResourceHero(
                eyebrow: "ONE ARGUMENT, SEVEN DOMINOES",
                systemImage: "rectangle.split.3x1.fill",
                headline: "Indeed, in the creation of the heavens and the earth and the alternation of the night and the day are signs for those of understanding.",
                source: "Quran 3:190",
                message: "Something exists; something exists necessarily; it has will and knowledge; it is one; it has spoken; its word can be tested; and one revelation passes every test. Each domino stands only if the one before it does, and nobody is asked to assume Islam at the start.",
                stats: [ResourceHeroStat("7", "dominoes"), ResourceHeroStat("3", "sessions"),
                        ResourceHeroStat("\(rows)", "chapters")]
            ) { AnyView(DominoesArt()) }
        default:
            return ResourceHero(eyebrow: home.title.uppercased(), systemImage: home.systemImage, headline: home.title,
                                message: home.subtitle) { AnyView(EmptyView()) }
        }
    }
}

/// What Stories of the Prophets lists under its hero: the stories in their parts, or the prophets
/// themselves, a row each. Remembered, so the library reopens the way it was left.
enum StoriesListing: String, CaseIterable {
    case stories, prophets

    static let storageKey = "storiesOfTheProphetsListing"
}

/// A name the Prophets view lists after the 25 the Quran names: who he is, how his prophethood is known,
/// and the page that says so. Every line is that page's own verdict (StoriesOfTheProphets.swift,
/// "Prophets Named Only Outside the Quran" and "Musa and al-Khidr"), never more than it says.
struct OtherProphet: Identifiable {
    /// How the name is known, in the chapter's own words.
    enum Standing {
        case sunnah, strongerView, unnamedInQuran, leftOpen, reported, neither

        var tag: ProphetFacts.Tag {
            switch self {
            case .sunnah: return ProphetFacts.Tag(kind: .rank, text: "Named in the sound Sunnah")
            case .strongerView: return ProphetFacts.Tag(kind: .rank, text: "A prophet in the stronger view")
            case .unnamedInQuran: return ProphetFacts.Tag(kind: .surah, text: "A prophet in the Quran, unnamed there")
            case .leftOpen: return ProphetFacts.Tag(kind: .known, text: "Left open by the Prophet ﷺ")
            case .reported: return ProphetFacts.Tag(kind: .known, text: "Reported, not established")
            case .neither: return ProphetFacts.Tag(kind: .known, text: "Neither affirmed nor denied")
            }
        }
    }

    let id: String
    let name: String
    let arabic: String
    let line: String
    let standing: Standing
    /// The catalog id of the page that tells of him, and the heading it opens on.
    let article: String
    var section: String? = nil

    private static let chapter = "StoryIsraeliyyatView"

    static let all: [OtherProphet] = [
        OtherProphet(id: "yusha", name: "Yūshaʿ ibn Nūn", arabic: "يُوشَعُ بنُ نُون",
                     line: "Mūsā\u{2019}s young companion at the two seas, for whom the sun was held back",
                     standing: .sunnah, article: chapter, section: "YŪSHAʿ IBN NŪN"),
        OtherProphet(id: "khidr", name: "al-Khiḍr", arabic: "الخَضِر",
                     line: "The servant Mūsā travelled to learn from: the ship, the boy and the wall",
                     standing: .strongerView, article: "StoryKhidrView"),
        OtherProphet(id: "shamwil", name: "Shamwīl", arabic: "شَموِيل",
                     line: "The prophet who told Banī Isrāʾīl that Allah had chosen Ṭālūt as their king",
                     standing: .unnamedInQuran, article: chapter, section: "THE PROPHET WHO CHOSE ṬĀLŪT"),
        OtherProphet(id: "uzayr", name: "ʿUzayr", arabic: "عُزَير",
                     line: "Named in the Quran as the man some called the son of Allah; identified with Ezra",
                     standing: .leftOpen, article: chapter, section: "ʿUZAYR, IRMIYĀ, ḤIZQĪL AND THE OTHERS"),
        OtherProphet(id: "shith", name: "Shīth", arabic: "شِيث",
                     line: "The son of Ādam through whom the generations to Nūḥ run, as the People of the Book relate",
                     standing: .reported, article: chapter, section: "SHĪTH, SON OF ĀDAM"),
        OtherProphet(id: "danyal", name: "Dānyāl", arabic: "دَانيَال",
                     line: "Known from the Book of Daniel, and from the grave the Companions hid at Tustar",
                     standing: .neither, article: chapter, section: "DĀNYĀL AND THE GRAVE AT TUSTAR"),
        OtherProphet(id: "irmiya", name: "Irmiyā", arabic: "إِرمِيَا",
                     line: "Jeremiah, in the histories of the fall of Jerusalem",
                     standing: .neither, article: chapter, section: "ʿUZAYR, IRMIYĀ, ḤIZQĪL AND THE OTHERS"),
        OtherProphet(id: "hizqil", name: "Ḥizqīl", arabic: "حِزقِيل",
                     line: "Ezekiel; some identify him with Dhul-Kifl, which is not established",
                     standing: .neither, article: chapter, section: "ʿUZAYR, IRMIYĀ, ḤIZQĪL AND THE OTHERS"),
        OtherProphet(id: "shaya", name: "Shaʿyā", arabic: "شَعيَا",
                     line: "Isaiah, among the prophets of Banī Isrāʾīl in the histories",
                     standing: .neither, article: chapter, section: "ʿUZAYR, IRMIYĀ, ḤIZQĪL AND THE OTHERS"),
    ]
}
#endif

/// One line under each chapter in a library's index: the question it answers. Generated with the
/// catalog (gen_catalog.py) from the chapters' own sidecars; the borrowed pages' lines are hand-written.
enum IslamLibraryTaglines {
    // BEGIN LIBRARY TAGLINES
    static let all: [String: String] = [
        "StoryProphetsView": "What a prophet is, how many were sent, and how the Quran speaks to them",
        "StoryIntroView": "Why the Quran retells the prophets, and how this library treats Isrāʾīliyyāt",
        "StoryFamilyView": "How the prophets descend from Ādam, Nūḥ and Ibrāhīm, and the twelve tribes",
        "StoryNationsView": "Who were ʿĀd, Thamūd, Madyan, Sabaʾ and the rest, where they lived, and how they ended",
        "StoryAdamView": "The first man and first prophet: the names, the tree, the repentance, the covenant",
        "StoryIdrisView": "A man of truth raised to a high station, and what is only Isrāʾīliyyāt about him",
        "StoryNuhView": "Nine hundred and fifty years of calling, the ark, the flood and the son who drowned",
        "StoryHudView": "One man against the strongest nation of its age, and a cloud that was not rain",
        "StorySalihView": "The she-camel of Allah, the nine who plotted, and the valley the Prophet crossed in tears",
        "StoryShuaybView": "A nation of traders, a crooked scale, and the orator of the prophets who would not bend",
        "StoryIbrahimView": "The idols, the fire, the king and the scrolls: the life of the friend of Allah",
        "StoryLutView": "Ibrāhīm\u{2019}s nephew, the towns of Sadūm, and the night the angels came to his door",
        "StoryKabahView": "God hears: Zamzam, Jurhum, the sacrifice, the Kaʿbah and the father of the Arabs",
        "StoryIshaqView": "Sārah laughed, and the son\u{2019}s name means he laughs: Isaac and the glad tidings",
        "StoryYaqubView": "Israel himself: the twelve sons, beautiful patience, and the food he gave up",
        "StoryYusufView": "The only prophet whose whole life one sūrah tells, from a dream to its fulfilment",
        "StoryAyyubView": "The patient prophet who asked for relief without naming what he wanted",
        "StoryYunusView": "The man of the fish, his call from three darknesses, and the city that believed in time",
        "StoryMusaEarlyView": "How Pharaoh\u{2019}s own house raised the boy Allah would speak to at the fire",
        "StoryMusaPharaohView": "Gentle words, a contest of magicians, nine signs, and a sea that closed over a king",
        "StoryHarunView": "Mūsā\u{2019}s brother and minister, cleared of the calf, and the measure of ʿAlī\u{2019}s place",
        "StoryWildernessView": "Forty years between the sea and the holy land: the calf, the cow, the manna and Qārūn",
        "StoryKhidrView": "A prophet sent to learn: the fish, the ship, the boy, the wall, and is al-Khiḍr alive?",
        "StoryDawudView": "Jālūt slain, the Zabūr given, iron softened: the king who ate from his own hands",
        "StorySulaymanView": "The wind, the jinn, an ant and a queen: a kingdom met at every turn with gratitude",
        "StoryIlyasView": "“My God is the Lord”: the messenger who asked his people why they called on Baʿl",
        "StoryAlyasaView": "Named twice, both times in praise: what is known of Elisha and what is not",
        "StoryDhulKiflView": "The man of the pledge: named among the patient, and what is only reported of him",
        "StoryZakariyyaView": "An old carpenter prays in secret for an heir, and is answered in the miḥrāb",
        "StoryYahyaView": "A name no one had carried, wisdom as a boy, and five commands in Bayt al-Maqdis",
        "StoryMaryamView": "The only woman the Quran names: vowed before birth, chosen above the women of the worlds",
        "StoryIsaView": "Created by a word, raised alive, and returning: Jesus son of Maryam in the Quran",
        "StoryMuhammadView": "His names, his family, the people he was sent to, and the seal of prophethood",
        "StoryIsraeliyyatView": "Yūshaʿ, Shamwīl, Shīth, Dānyāl and others: who is a prophet, and how we know",
        "CompanionsIntroView": "Who counts as a Companion, why Allah praised them, and how to read their disputes",
        "CompanionAbuBakrView": "The first free man to believe, the second of the two in the cave, the first caliph",
        "CompanionUmarView": "The enemy the Prophet prayed for, whom revelation agreed with and Satan avoided",
        "CompanionUthmanView": "Dhun-Nūrayn, of whom the angels were shy, who gave the ummah one written muṣḥaf",
        "CompanionAliView": "The Prophet\u{2019}s cousin and son-in-law: Khaybar, Hārūn to Mūsā, Ghadīr Khumm, the Khawārij",
        "CompanionTenView": "Ten Companions named in one saying as people of Paradise, and what that asks of us",
        "CompanionKhadijahAishahView": "The first believer and the teacher of the ummah: two Mothers of the Believers",
        "CompanionFatimahView": "The Prophet\u{2019}s daughter and grandsons, the cloak, the peace of 41 AH and Karbalāʾ",
        "CompanionUnclesView": "The Prophet\u{2019}s uncles and cousin: who believed, who did not, and why it matters",
        "CompanionFirstBelieversView": "Slaves, strangers and the young: who believed first in Makkah, and what it cost them",
        "CompanionAbuHurayrahView": "Why the most prolific narrator narrated so much, and how the Companions confirmed him",
        "CompanionWomenView": "Believers, emigrants, nurses, teachers and questioners: the women who carried the Sunnah",
        "CompanionTabiunView": "The generation that learned from the Companions, from Uways to ʿUmar ibn ʿAbd al-ʿAzīz",
        "CompanionFourImamsView": "Abū Ḥanīfah, Mālik, ash-Shāfiʿī and Aḥmad: their lives, their methods, their one creed",
        "ReligionsMethodView": "Wisdom, proof and courtesy: the Quran\u{2019}s own method for debating other religions",
        "ReligionsOneView": "Why every prophet taught Islam, and why only the law changed between them",
        "ReligionsPluralismView": "Do all paths lead to God? Pluralism weighed against the Quran and reason",
        "ReligionsSikhismView": "Guru Nanak confessed one Creator; where does that confession lead?",
        "ReligionsZoroastrianismView": "Two spirits, a sacred fire and a bridge of judgment, answered by one Creator",
        "ReligionsEastAsiaView": "Heaven, the Way and the kami: what the sages of China and Japan reached for",
        "ReligionsSecularismView": "Can morality, law and freedom stand without God? Humanism and liberalism examined",
        "ReligionsNewProphetsView": "Three movements claimed a prophet after the Seal; the Prophet answered them all",
        "ReligionsYahwehView": "The four-letter name of the Hebrew Bible, what Muslim scholars said of it, and why Muslims do not call on it",
        "ReligionsFatherView": "Ask what the word means first: a true meaning Allah already states, a false one the Quran rejects",
        "PreservationStagesView": "Why the Quran came down over twenty-three years, and what came first and last",
        "PreservationMemoryView": "How the Quran was kept by heart, from the Prophet to the reciters of today",
        "PreservationWritingView": "Who wrote the Quran down as it came, on what, and why it was not yet one book",
        "PreservationOrderView": "Who set the order of the āyāt and sūrahs, and why it is not chronological",
        "PreservationScriptView": "How bare letters for the ear became today\u{2019}s muṣḥaf, without changing a letter",
        "PreservationManuscriptsView": "What the earliest Quran manuscripts show about the text, and what they cannot",
        "PreservationNaskhView": "How Allah lifted some rulings and recitations, and why that is no change of mind",
        "PreservationClaimsView": "Ibn Masʿūd\u{2019}s copy, the eaten sheet, taḥrīf, al-Ḥajjāj: each claim read in full",
        "HadithScienceTermsView": "The vocabulary behind every grading note, from marfūʿ to ḥasan Ṣaḥīḥ, in real hadiths",
        "HadithScienceBreaksView": "Muʿallaq, mursal, muʿḍal and tadlīs: where a chain can fail, and how it was caught",
        "HadithScienceRijalView": "How every narrator was weighed for honesty and memory, ranked, and written into books",
        "HadithScienceAhadView": "Does a sound hadith from one narrator bind in creed? The Salaf against the kalām schools",
        "HadithScienceFabricationView": "Why men forged hadiths, how the critics caught them, and sayings that are not his",
        "HadithScienceQudsiView": "When the Prophet relates his Lord\u{2019}s words: what a hadith qudsī is, and what it is not",
        "HadithScienceGradesView": "What “graded Ṣaḥīḥ by al-Albānī” means, and why careful graders sometimes differ",
        "HadithScienceOrientalistsView": "Did the hadith grow out of later disputes? The sceptics\u{2019} case, and how it was answered",
        "DominoIntroView": "Seven steps from the fact that anything exists to the testimony of faith",
        "DominoRealityView": "Why does anything exist? Contingency, the borrowed book and the Necessary Being",
        "DominoCreatorView": "Blind force or One who chooses? Will, chance, fine-tuning and the minds that ask",
        "DominoOneView": "Why there cannot be two gods, and why one Creator is not yet Islam",
        "DominoWorldviewsView": "Three places people stop, stated fairly and answered, ending on: did God speak?",
        "DominoRevelationView": "If a wise Creator made beings who ask why, would He stay silent?",
        "DominoTestView": "Six fair questions for any revelation, put to every major religion",
        "DominoChristianityView": "The Trinity, the Bible and the cross, stated fairly and weighed",
        "DominoIslamView": "The last claimant faces the same bar, and the chain ends in the shahādah",
        "DominoDawahView": "Lines that survive a well-read opponent, and the manners of inviting to Allah",
        "SeerahView": "His life from Makkah to Madinah, in outline",
        "ProphetMuhammadView": "The seal of the prophets, as Allah describes him",
        "SahabahView": "An overview of the Companions and what they left",
        "AhlusSunnahView": "Who Ahl as-Sunnah wa-l-Jamāʿah are, and why the name",
        "CaliphatesView": "From the Rightly Guided to the Ottomans, in outline",
        "AhlulBaytView": "Who the Prophet\u{2019}s household are, and the balanced position",
        "WivesView": "The Mothers of the Believers, and why he married each",
        "ProphetChildrenView": "His three sons and four daughters, and who outlived him",
        "SahabahScholarsView": "Ibn ʿAbbās, Ibn Masʿūd, ʿĀʾishah and the first teachers",
        "SalafScholarsView": "The Tābiʿūn and the imāms of fiqh and hadith, briefly",
        "SalafiyyahView": "Following the way of the first three generations",
        "ChristianityAnswerView": "Jesus, the Trinity and the cross, answered from the Quran",
        "JudaismAnswerView": "The covenant, the later prophets and the final messenger",
        "HinduismAnswerView": "One Creator without image, and resurrection, not rebirth",
        "BuddhismAnswerView": "A Maker, a purpose, and salvation by mercy",
        "AtheismAnswerView": "The argument that shook a heart, and the fiṭrah",
        "PaganismAnswerView": "They admitted the Creator, so why worship another?",
        "ShiaAnswerView": "The Companions, the imamate and the Mother of the Believers",
        "SufismAnswerView": "Closeness to Allah through what He legislated",
        "HadithRejectorsView": "Why the Quran itself commands following the Sunnah",
        "QuranRevealedPillarView": "How the Quran shows it is from Allah, then the hadith",
        "CompileView": "Abū Bakr\u{2019}s collection and ʿUthmān\u{2019}s copies",
        "AhrufView": "The seven modes the Quran was revealed in",
        "QiraatView": "The ten canonical recitations and their chains",
        "QiraatContradictView": "Readings that add meaning and never contradict",
        "RiwayatDifferencesView": "What changes on the page: the hamzah, the dots, the tilted vowels",
        "ProvingPreservationView": "A promise made by a persecuted few, kept for fourteen centuries",
        "HadithPillarView": "What a hadith is, and the scale of grades",
        "HadithSciencesView": "The chain, the text and the five conditions of Ṣaḥīḥ",
        "HadithPreservationView": "Written, memorised, travelled for and compiled",
    ]
    // END LIBRARY TAGLINES
}
