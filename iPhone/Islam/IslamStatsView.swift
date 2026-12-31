#if os(iOS)
import SwiftUI

// Islam Stats: the Islam tab's Stats page, beside Adhan, Quran and Hadith Stats (Abu, 2026-12-20: "Wait
// yeah have an Islam stats too to see all that stuff"). Four parts as chips, as Hadith Stats has: your
// progress and what the tab holds, the articles, the duas, and every resource's page of pictures in one
// place, Grammar Stats among them.
//
// The figures are counted from the text itself. The citations are the Islam search's own index
// (`IslamScriptureReference`), so a reference counted here is one the search finds and the article links;
// it reads "Quran 2:255" and never "John 5:30".

// MARK: - The figures

/// The articles counted: their words, and the ayahs and hadiths they cite.
struct IslamNumbers: Sendable {
    /// A library of the tab (Pillars & Beliefs, Stories of the Prophets), by its resource.
    struct Shelf: Identifiable, Sendable, Equatable {
        let id: String
        let pages: Int
        let words: Int
    }

    struct Page: Identifiable, Sendable, Equatable {
        let id: String
        let title: String
        let words: Int
    }

    /// An ayah, or a passage, as the pages cite it: "2:255", "112:1-4". A passage is one row, and none of
    /// its ayahs has a row for it.
    struct Ayah: Identifiable, Sendable, Equatable {
        let surah: Int
        let ayah: Int
        /// The passage's last ayah; `ayah` itself for one ayah.
        let last: Int
        /// How many pages cite it, however often each does.
        let pages: Int
        var id: String { last > ayah ? "\(surah):\(ayah)-\(last)" : "\(surah):\(ayah)" }
    }

    struct Book: Identifiable, Sendable, Equatable {
        /// The hadith book's slug.
        let id: String
        let citations: Int
    }

    let pages: Int
    let words: Int
    /// Most words first.
    let shelves: [Shelf]
    let longest: [Page]
    /// How often each of the 114 surahs is cited. A passage ("2:255-257") is one citation.
    let surahs: [Int]
    let ayahs: [Ayah]
    let books: [Book]

    var quranCitations: Int { surahs.reduce(0, +) }
    var hadithCitations: Int { books.reduce(0) { $0 + $1.citations } }
    /// What reading them all takes, at the pace the articles' own minutes are counted at (`ArticleLength`).
    var hours: Int { max(1, Int((Double(words) / 220 / 60).rounded())) }

    static func make(_ articles: [IslamArticle],
                     citations: [String: [IslamScriptureReference.Citation]]) -> IslamNumbers {
        let sized = articles.map { article in
            Page(id: article.id, title: article.title, words: article.sections.reduce(0) { $0 + wordCount($1.text) })
        }

        // A page with no row of its own in the index (a Qiraat narrator's, a Tajweed Foundations page) is
        // filed with the page that leads to it, as the search files it.
        var shelves: [String: (pages: Int, words: Int)] = [:]
        for page in sized {
            guard let home = IslamArticleCatalog.searchEntry(for: page.id)?.home else { continue }
            shelves[home.resourceID, default: (0, 0)].pages += 1
            shelves[home.resourceID, default: (0, 0)].words += page.words
        }

        // The index files a passage under each of its ayahs: the ayahs that share a citation are the passage.
        var cited = [[IslamScriptureReference.Citation: ClosedRange<Int>]](repeating: [:], count: 114)
        var books: [String: Set<IslamScriptureReference.Citation>] = [:]
        for (key, places) in citations {
            let parts = key.split(separator: ":")
            guard parts.count == 3, let number = Int(parts[2]) else { continue }
            if parts[0] == "q", let surah = Int(parts[1]), cited.indices.contains(surah - 1) {
                for place in places {
                    let known = cited[surah - 1][place] ?? number ... number
                    cited[surah - 1][place] = min(known.lowerBound, number) ... max(known.upperBound, number)
                }
            } else if parts[0] == "h" {
                books[String(parts[1]), default: []].formUnion(places)
            }
        }

        let ayahs = cited.enumerated().flatMap { index, places in
            Dictionary(grouping: places, by: \.value).map { passage, places in
                Ayah(surah: index + 1, ayah: passage.lowerBound, last: passage.upperBound,
                     pages: Set(places.map(\.key.article)).count)
            }
        }

        return IslamNumbers(
            pages: sized.count,
            words: sized.reduce(0) { $0 + $1.words },
            shelves: shelves.map { Shelf(id: $0.key, pages: $0.value.pages, words: $0.value.words) }
                .sorted { ($1.words, $0.id) < ($0.words, $1.id) },
            longest: Array(sized.sorted { ($1.words, $0.id) < ($0.words, $1.id) }.prefix(8)),
            surahs: cited.map(\.count),
            ayahs: Array(ayahs.sorted { ($1.pages, $0.surah, $0.ayah, $0.last) < ($0.pages, $1.surah, $1.ayah, $1.last) }.prefix(10)),
            books: books.map { Book(id: $0.key, citations: $0.value.count) }
                .sorted { ($1.citations, $0.id) < ($0.citations, $1.id) }
        )
    }

    /// Runs of anything but white space, over the UTF-8: every page of the tab is counted at once.
    static func wordCount(_ text: String) -> Int {
        var count = 0, inside = false
        for byte in text.utf8 {
            let space = byte == 0x20 || (0x09...0x0D).contains(byte)
            if !space, !inside { count += 1 }
            inside = !space
        }
        return count
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var kept: IslamNumbers?

    /// The figures, once they have been counted: the page opens on them the next time.
    static var ifMade: IslamNumbers? {
        lock.lock()
        defer { lock.unlock() }
        return kept
    }

    /// Counts them the first time. Off the main actor.
    static func counted() -> IslamNumbers {
        if let known = ifMade { return known }
        let made = make(IslamArticles.all, citations: IslamScriptureReference.citationsByReference())
        lock.lock()
        kept = made
        lock.unlock()
        return made
    }
}

#if HAS_HADITH
/// How sound the hadiths of a set are, by the grader the reader goes by (`HadithGrader`).
struct IslamGrades: Sendable {
    /// Those in al-Bukhari or Muslim, which carry no grade line and are counted as sahih.
    let inTheSahihs: Int
    /// Strongest first, those there are any of.
    let counts: [(category: HadithGradeCategory, count: Int)]
    var total: Int { counts.reduce(0) { $0 + $1.count } }

    /// One hadith's grade by `grader`: the first in line who names one, or by All Graders the one they agree on.
    static func category(_ verdicts: [(name: String, grade: String)], by grader: HadithGrader) -> HadithGradeCategory {
        if let pick = grader.pick(verdicts), let tier = HadithVerdictTier.of(verdicts[pick].grade) { return HadithGradeCategory(tier: tier) }
        let named = Set(verdicts.compactMap { HadithVerdictTier.of($0.grade) }.map { HadithGradeCategory(tier: $0) })
        guard let first = named.first else { return verdicts.isEmpty ? .none : .other }
        return named.count == 1 ? first : .differ
    }

    private static func make(_ graded: [(slug: String, verdicts: [(name: String, grade: String)])]) -> IslamGrades {
        let grader = HadithGrader.current
        var counts: [HadithGradeCategory: Int] = [:], inTheSahihs = 0
        for hadith in graded {
            if hadith.slug == "bukhari" || hadith.slug == "muslim" { inTheSahihs += 1; counts[.sahih, default: 0] += 1; continue }
            counts[category(hadith.verdicts, by: grader), default: 0] += 1
        }
        return IslamGrades(inTheSahihs: inTheSahihs, counts: HadithGradeCategory.allCases.compactMap { kind in counts[kind].map { (kind, $0) } })
    }

    /// Every hadith the articles cite, once each. Read out of the hadith packs: off the main thread.
    static func ofTheArticles() -> IslamGrades {
        make(IslamScriptureReference.citationsByReference().keys.compactMap { key in
            let parts = key.split(separator: ":")
            guard parts.count == 3, parts[0] == "h" else { return nil }
            let slug = String(parts[1])
            if slug == "bukhari" || slug == "muslim" { return (slug, []) }
            return HadithQuoteReference("\(slug):\(parts[2])").flatMap(HadithQuoteSource.grades).map { (slug, $0) }
        })
    }

    /// Hisn al-Muslim's duas that are hadiths, by the grade each card shows.
    static func ofHisn(_ entries: [HisnDuasStore.Entry]) -> IslamGrades {
        make(entries.filter { !$0.grades.isEmpty }.map { ($0.shelf?.split(separator: ":").first.map(String.init) ?? "", $0.grades.map { (name: $0.name, grade: $0.grade) }) })
    }
}
#endif

/// Hisn al-Muslim counted: the books its duas are narrated in, and how many times each is said.
struct HisnNumbers {
    struct Source: Identifiable, Equatable {
        /// The hadith book's slug.
        let id: String
        let duas: Int
    }

    struct Times: Identifiable, Equatable {
        let count: Int
        let duas: Int
        var id: Int { count }
    }

    /// Most duas first. A dua is counted at each book its reference names.
    let sources: [Source]
    let times: [Times]

    /// How the book's references spell each collection ("Abu Dawud", "An-Nasa'i", and "Ibn Mdjah" twice).
    private static let books: [(slug: String, pattern: String)] = [
        // His Sahih, not the other book of his the references name.
        ("bukhari", #"\bBukh?[aā]+r[iī](?!,? (?:in )?Al-Adab)"#),
        ("muslim", #"\bMuslim\b"#),
        ("abudawud", #"\bD[aā]+w(?:u|oo|ū)d"#),
        ("tirmidhi", #"Tirmi[a-z]*[iī]"#),
        ("nasai", #"\b[Aa]n-Nas[aā]+['’`‘ʾ]?[iī]"#),
        ("ibnmajah", #"\bM[aād]+jah"#),
        ("ahmed", #"\bA[hḥ]mad\b"#),
    ]

    init(_ entries: [HisnDuasStore.Entry]) {
        sources = Self.books.map { book in
            Source(id: book.slug, duas: entries.reduce(0) {
                $0 + ($1.reference.range(of: book.pattern, options: .regularExpression) == nil ? 0 : 1)
            })
        }
        .filter { $0.duas > 0 }
        .sorted { ($1.duas, $0.id) < ($0.duas, $1.id) }
        times = Dictionary(grouping: entries, by: { max($0.repeatCount, 1) })
            .map { Times(count: $0.key, duas: $0.value.count) }
            .sorted { $0.count < $1.count }
    }
}

// MARK: - The page

/// The parts of the page, a chip each.
enum IslamStatsTopic: String, CaseIterable, Identifiable {
    case overview, articles, duas, pictures

    /// The painting over each part's card.
    var scene: String {
        switch self {
        case .overview: return "masjidGate"
        case .articles: return "majlis"
        case .duas: return "dawn"
        case .pictures: return "mapTable"
        }
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return String(localized: "Overview")
        case .articles: return String(localized: "Articles")
        case .duas: return String(localized: "Duas")
        case .pictures: return String(localized: "Pictures")
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "moon.stars.fill"
        case .articles: return "doc.text.fill"
        case .duas: return "hands.sparkles.fill"
        case .pictures: return "photo.on.rectangle.angled"
        }
    }

    /// What it shows, under the next part's door.
    var summary: String {
        switch self {
        // The first part is never the next one.
        case .overview: return ""
        case .articles: return String(localized: "The longest articles, and the ayahs and hadiths they cite most")
        case .duas: return String(localized: "Where the duas are narrated, and how many times each is said")
        case .pictures: return String(localized: "Every resource\u{2019}s pictures, in one place")
        }
    }

    var next: IslamStatsTopic? {
        Self.allCases.firstIndex(of: self).flatMap { $0 + 1 < Self.allCases.count ? Self.allCases[$0 + 1] : nil }
    }
}

/// What a tap on the page opens.
enum IslamStatsDoor: Hashable, Identifiable {
    /// A resource of the Islam tab, by its raw value.
    case resource(String)
    case article(String)
    case hadithBook(String)
    /// A situation of Hisn al-Muslim, by its category id.
    case situation(String)

    var id: Self { self }
}

struct IslamStatsView: View {
    @ObservedObject private var quranContent = QuranContent.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    private let settings = Settings.shared

    @State private var topic: IslamStatsTopic
    @State private var numbers = IslamNumbers.ifMade
    @State private var library: HisnDuasStore.Library? = HisnDuasStore.shared.libraryIfLoaded
    @State private var hisn: HisnNumbers?
    @State private var door: IslamStatsDoor?
    #if HAS_HADITH
    @AppStorage(HadithGrader.settingKey) private var grader = HadithGrader.albani.rawValue
    @State private var articleGrades: IslamGrades?
    @State private var hisnGrades: IslamGrades?
    #endif
    @State private var progressDoor: TabProgressDoor?

    @ObservedObject private var readingTest = ReadingTestProgress.shared
    @ObservedObject private var tajweedLessons = TajweedLessonProgress.shared
    @ObservedObject private var grammarLessons = GrammarLessonProgress.shared
    #if HAS_QURAN
    @ObservedObject private var wordsKnown = QuranWordsKnown.shared
    /// The words the page teaches; its pictures are drawn from them too.
    @State private var vocabulary: QuranVocabulary?
    #endif

    private static let top = "top"

    init() {
        var topic = IslamStatsTopic.overview
        #if DEBUG
        // `-islamStatsTopic articles` (with `-openIslamNumbers`): the part it opens on. Headless
        // verification only.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-islamStatsTopic"), arguments.indices.contains(index + 1),
           let named = IslamStatsTopic(rawValue: arguments[index + 1]) {
            topic = named
        }
        #endif
        _topic = State(initialValue: topic)
        _hisn = State(initialValue: Self.keptHisn.ifMade(0))
        #if HAS_HADITH
        let grader = HadithGrader.current.rawValue
        _articleGrades = State(initialValue: Self.keptArticleGrades.ifMade(grader))
        _hisnGrades = State(initialValue: Self.keptHisnGrades.ifMade(grader))
        #endif
    }

    /// Kept for the session (`StatsCount`), the grades under the grader they were counted by: every visit
    /// counted them again, the duas on the main thread.
    private static let keptHisn = StatsCount<Int, HisnNumbers>()
    #if HAS_HADITH
    private static let keptArticleGrades = StatsCount<String, IslamGrades>()
    private static let keptHisnGrades = StatsCount<String, IslamGrades>()
    #endif

    /// For `StatsWarmup`: the coastlines every article's map draws, then the articles and the duas with
    /// their grades, counted ahead of the page, quietly. The grades used to be left to the page, so their
    /// two charts came in after the rest.
    static func warm() async {
        _ = await FigureLand.load()
        _ = await Task.detached(priority: .utility) { IslamNumbers.counted().surahs.count }.value
        #if HAS_HADITH
        let grader = HadithGrader.current.rawValue
        _ = await keptArticleGrades.counted(grader, priority: .utility) { IslamGrades.ofTheArticles() }
        #endif
        guard HisnDuasStore.isBundled,
              let library = await Task.detached(priority: .utility, operation: { HisnDuasStore.shared.loaded() }).value else { return }
        _ = await keptHisn.counted(0, priority: .utility) { HisnNumbers(library.entries) }
        #if HAS_HADITH
        _ = await keptHisnGrades.counted(grader, priority: .utility) { IslamGrades.ofHisn(library.entries) }
        #endif
    }

    /// What the pages behind the Pictures part draw, counted while its doors are on the screen, one after
    /// another. Each resource's own door does the same for its page (`InPicturesSection`).
    private static func warmPictures() async {
        await DuaPicturesView.warm()
        await TasbihPicturesView.warm()
        NamesDetailsStore.shared.prewarm()
        await QuranLettersView.warm()
        #if HAS_QURAN
        for warm in [TajweedPicturesView.warm, TajweedCoursePicturesView.warm, QuranWordsPicturesView.warm, GrammarPicturesView.warm] {
            guard !Task.isCancelled else { return }
            await warm()
        }
        #endif
        await MiracleFields.warm()
    }

    var body: some View {
        #if DEBUG
        if let page = Self.debugPictures { page } else { stats }
        #else
        stats
        #endif
    }

    #if DEBUG
    /// `-openIslamNumbers -picturesPage dhikr`: one of the pages of pictures in this page's place, which are
    /// otherwise a scroll and a tap away. Headless verification only.
    private static let debugPictures: AnyView? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-picturesPage"), arguments.indices.contains(index + 1) else { return nil }
        let name = arguments[index + 1]
        if let faith = FaithPictures(rawValue: name) { return AnyView(faith.page) }
        switch name {
        case "practice": return AnyView(PracticePicturesView())
        case "grammar": return AnyView(GrammarPicturesView())
        case "tajweed": return AnyView(TajweedPicturesView())
        case "tajweedCourse": return AnyView(TajweedCoursePicturesView())
        case "duas": return AnyView(DuaPicturesView())
        case "dhikr": return AnyView(DhikrPicturesView())
        case "names": return AnyView(NamesPicturesView())
        case "tasbih": return AnyView(TasbihPicturesView())
        case "zakah": return AnyView(ZakahPicturesView())
        default: return nil
        }
    }()
    #endif

    private var stats: some View {
        ScrollViewReader { proxy in
            List {
                hero

                switch topic {
                case .overview:
                    TabProgressSections(tab: .islam, door: $progressDoor)
                    learningSection
                    holdsSection
                case .articles:
                    if let numbers {
                        librariesSection(numbers)
                        quranSection(numbers)
                        hadithSection(numbers)
                    }
                case .duas:
                    if let library, let hisn {
                        #if HAS_HADITH
                        narratedSection(library, hisn)
                        #endif
                        saidSection(library, hisn)
                    }
                case .pictures:
                    picturesSections
                }

                nextSection(proxy)
            }
            .applyConditionalListStyle()
            .themedListRowBackground()
        }
        .islamPageBar()
        .navigationTitle("Islam Stats")
        .navigationBarTitleDisplayMode(.inline)
        .tabProgressDoors($progressDoor)
        .pushDestination(item: $door) { door in
            destination(door).carryingOpenScreens(openScreens.union([.islamStats]), openScreenInstances)
        }
        .task {
            if numbers == nil {
                numbers = await Task.detached(priority: .userInitiated) { IslamNumbers.counted() }.value
            }
        }
        .task {
            if library == nil, HisnDuasStore.isBundled {
                library = await Task.detached(priority: .userInitiated) { HisnDuasStore.shared.loaded() }.value
            }
            if hisn == nil, let library { hisn = await Self.keptHisn.counted(0) { HisnNumbers(library.entries) } }
        }
        #if HAS_HADITH
        // Counted again when the grader changes, on the page itself or in Settings.
        .task(id: "\(topic.rawValue) \(grader) \(library == nil)") {
            if topic == .articles {
                articleGrades = await Self.keptArticleGrades.counted(HadithGrader.current.rawValue) { IslamGrades.ofTheArticles() }
            } else if topic == .duas, let library {
                hisnGrades = await Self.keptHisnGrades.counted(HadithGrader.current.rawValue) { IslamGrades.ofHisn(library.entries) }
            }
        }
        #endif
        .task(id: topic) { if topic == .pictures { await Self.warmPictures() } }
        #if HAS_QURAN
        .task {
            if vocabulary == nil {
                vocabulary = await Task.detached(priority: .userInitiated) { QuranVocabularyStore.shared.load() }.value
            }
        }
        #endif
    }

    /// What the page is, and its four parts as chips, the one shown filled.
    private var hero: some View {
        ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "ISLAM STATS"),
            systemImage: "chart.bar.xaxis",
            headline: String(localized: "The Islam tab at a glance"),
            message: String(localized: "Your progress here, and every article, dua and picture in the tab. Slide a finger across any picture to read it, and tap to open what it shows.")
        ) {
            FlowLayout(spacing: 6) {
                ForEach(IslamStatsTopic.allCases) { entry in
                    Button {
                        settings.hapticFeedback()
                        topic = entry
                    } label: {
                        Text(entry.title)
                    }
                    .buttonStyle(.accentChip(filled: topic == entry))
                    .accessibilityAddTraits(topic == entry ? .isSelected : [])
                }
            }
            .padding(.top, 4)
        }.scene(topic.scene).folding(.message))
        .id(Self.top)
    }

    /// The foot of a part: the door to the next, which opens at its top.
    @ViewBuilder
    private func nextSection(_ proxy: ScrollViewProxy) -> some View {
        if let next = topic.next {
            Section {
                Button {
                    settings.hapticFeedback()
                    topic = next
                    // The next part's rows are in the List before it is asked to scroll among them.
                    DispatchQueue.main.async { proxy.scrollTo(Self.top, anchor: .top) }
                } label: {
                    SettingsRowLabel(title: next.title, systemImage: next.systemImage, subtitle: next.summary, showsChevron: true)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } header: {
                Text("NEXT")
            }
        }
    }

    private func open(_ target: IslamStatsDoor) {
        settings.hapticFeedback()
        if door == nil { door = target }
    }

    @ViewBuilder
    private func destination(_ door: IslamStatsDoor) -> some View {
        switch door {
        case let .resource(raw):
            LazyDestination { IslamView.openedElsewhere(raw) }
        case let .article(id):
            LazyDestination { IslamArticleCatalog.destination(id: id) }
        case let .hadithBook(slug):
            #if HAS_HADITH
            if let book = HadithCatalogBook.bySlug[slug] {
                LazyDestination { HadithBookView(book: book) }
            }
            #else
            EmptyView()
            #endif
        case let .situation(id):
            if let library, let category = library.categories.first(where: { $0.id == id }) {
                DuaCollectionView(collection: HisnDuaLibraryView.collection(for: category, library: library))
            }
        }
    }

    // MARK: Overview

    /// The four ladders of the tab, each ring a door to its lessons.
    private var learningSection: some View {
        Section {
            SummaryTileGrid(columns: 2, spacing: 8, columnSpacing: 8) {
                gauge("arabicPractice", done: readingTest.passedCount, of: ReadingTier.all.count,
                      title: String(localized: "Reading levels"))
                #if HAS_QURAN
                gauge("quranWords", done: wordsKnown.known.count, of: vocabulary?.words.count ?? 0,
                      title: String(localized: "Quran words"))
                #endif
                gauge("tajweedCourse", done: tajweedLessons.done.count, of: TajweedLessonsStore.shared.allLessons().count,
                      title: String(localized: "Tajweed lessons"))
                gauge("arabicGrammar", done: grammarLessons.done.count, of: ArabicGrammarTopic.lessons.count,
                      title: String(localized: "Grammar lessons"))
            }
            .padding(.vertical, 4)
        } header: {
            Text("LEARNING")
        }
    }

    /// A ring that opens its resource. One this build does not carry is left out.
    @ViewBuilder
    private func gauge(_ resource: String, done: Int, of total: Int, title: String) -> some View {
        if IslamView.resourceSymbol(resource) != nil {
            Button { open(.resource(resource)) } label: {
                YouGauge(done: done, of: total, title: title, color: appearance.accent)
            }
            .buttonStyle(.plain)
        }
    }

    /// What there is in the tab, whatever of it has been opened.
    private var holdsSection: some View {
        let color = appearance.accent
        return Section {
            SummaryTileGrid(columns: typeSize.isAccessibilitySize ? 2 : 3, spacing: 8, columnSpacing: 8) {
                YouTile(value: IslamView.resourceCount.formatted(), label: String(localized: "Resources"), color: color)
                YouTile(value: numbers.map { $0.pages.formatted() } ?? "…", label: String(localized: "Articles"), color: color)
                YouTile(value: numbers.map { DataChartFormat.short(Double($0.words)) } ?? "…", label: String(localized: "Words"), color: color)
                YouTile(value: (TajweedLessonsStore.shared.allLessons().count + ArabicGrammarTopic.lessons.count).formatted(),
                        label: String(localized: "Lessons"), color: color)
                YouTile(value: library.map { $0.entries.count.formatted() } ?? "…",
                        label: String(localized: "Duas in Hisn al-Muslim"), color: color)
                YouTile(value: 99.formatted(), label: String(localized: "Names of Allah"), color: color)
            }
            .padding(.vertical, 4)
        } header: {
            Text("AT A GLANCE")
        }
    }

    // MARK: Articles

    /// "31 articles, 84,220 words".
    private func amount(_ articles: Int, words: Int) -> String {
        [String(localized: "\(articles) articles"), String(localized: "\(words) words")].formatted(.list(type: .and, width: .narrow))
    }

    private func librariesSection(_ numbers: IslamNumbers) -> some View {
        let bars = numbers.shelves.map { shelf in
            DataBar(id: shelf.id, label: IslamView.resourceInfo(shelf.id)?.title ?? shelf.id, value: Double(shelf.words),
                    spoken: amount(shelf.pages, words: shelf.words))
        }
        return Section {
            DataChartBlock(title: String(localized: "Every library, by its words"),
                           note: String(localized: "\(amount(numbers.pages, words: numbers.words)) in all, about \(numbers.hours) hours of reading. Tap a library to open it.")
                               + " " + String(localized: "A page opened from inside another, such as a prophet's or a narrator's, counts here with its library, so a library can hold more than the chapters it lists.")) {
                DataRowChart(bars: bars, figure: { DataChartFormat.short($0.value) }, select: { open(.resource($0.id)) })
            }
            DataChartBlock(title: String(localized: "The longest articles"),
                           note: String(localized: "Tap one to open it.")) {
                DataRowChart(bars: numbers.longest.map { page in
                    DataBar(id: page.id, label: page.title.localizedDisplay, value: Double(page.words),
                            spoken: String(localized: "\(page.words) words"))
                }, labelLimit: 205, select: { open(.article($0.id)) })
            }
        } header: {
            Text("ARTICLES")
        }
    }

    private func surahName(_ surah: Int) -> String {
        #if HAS_QURAN
        return QuranData.shared.surah(surah)?.displayName ?? String(localized: "Surah \(surah)")
        #else
        return String(localized: "Surah \(surah)")
        #endif
    }

    /// "53:3-4", held left to right: after an Arabic name a passage would read "4-53:3".
    private func reference(_ ayah: IslamNumbers.Ayah) -> String {
        AppLanguage.isRightToLeft ? "\u{2066}\(ayah.id)\u{2069}" : ayah.id
    }

    private func quranSection(_ numbers: IslamNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "The surahs the articles cite"),
                           note: String(localized: "The articles cite the Quran \(numbers.quranCitations) times. A column is a surah, al-Fatihah at the right.")) {
                SurahColumns(values: numbers.surahs.map(Double.init), color: appearance.accent,
                             label: String(localized: "The surahs the articles cite")) { index in
                    let count = numbers.surahs[index]
                    return DataCallout("\(index + 1). \(surahName(index + 1))",
                                       value: count == 1 ? String(localized: "1 time") : String(localized: "\(count) times"))
                }
            }
            DataChartBlock(title: String(localized: "The ayahs the most articles cite"),
                           note: String(localized: "Tap one to open it.")) {
                DataRowChart(bars: numbers.ayahs.map { ayah in
                    DataBar(id: ayah.id, label: "\(surahName(ayah.surah)) \(reference(ayah))", value: Double(ayah.pages),
                            spoken: String(localized: "\(ayah.pages) articles"))
                }, select: { bar in
                    #if HAS_QURAN
                    if let ayah = numbers.ayahs.first(where: { $0.id == bar.id }) {
                        AppNavigation.shared.openHafsAyah(ayah.surah, ayah.ayah)
                    }
                    #endif
                })
            }
        } header: {
            Text("FROM THE QURAN")
        }
    }

    @ViewBuilder
    private func hadithSection(_ numbers: IslamNumbers) -> some View {
        #if HAS_HADITH
        if !numbers.books.isEmpty {
            Section {
                DataChartBlock(title: String(localized: "The hadith books the articles cite"),
                               note: String(localized: "The articles cite them \(numbers.hadithCitations) times. Tap one to open it.")) {
                    DataRowChart(bars: numbers.books.map { book in
                        DataBar(id: book.id, label: HadithCatalogBook.bySlug[book.id]?.displayTitle ?? book.id,
                                value: Double(book.citations),
                                spoken: book.citations == 1 ? String(localized: "1 time") : String(localized: "\(book.citations) times"))
                    }, select: { open(.hadithBook($0.id)) })
                }
                if let articleGrades {
                    gradesBlock(articleGrades, title: String(localized: "How sound the hadiths they cite are"),
                                note: String(localized: "\(articleGrades.inTheSahihs) of the \(articleGrades.total) are in al-Bukhari or Muslim. The few graded weak are cited to say that they are weak, or are ones the graders differ over."))
                }
            } header: {
                Text("THE HADITH")
            }
        }
        #endif
    }

    // MARK: Duas

    #if HAS_HADITH
    /// A set of hadiths as one bar in the colours of the grades, under the grader they are counted by: the
    /// Hadith tab's own key and its own choice of grader.
    private func gradesBlock(_ grades: IslamGrades, title: String, note: String) -> some View {
        DataChartBlock(title: title, note: note) {
            VStack(alignment: .leading, spacing: 12) {
                HadithGraderMenu()
                DataSplitBar(parts: grades.counts.map { entry in
                    DataSplitBar.Part(id: "\(entry.category.rawValue)", value: Double(entry.count), color: HadithNarratorCard.color(entry.category),
                                      spoken: HadithShare.graded(entry.count, entry.category, of: grades.total))
                }, height: 22)
                HadithGradeLegend(counts: grades.counts, total: grades.total)
            }
        }
    }

    private func narratedSection(_ library: HisnDuasStore.Library, _ hisn: HisnNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "The books Hisn al-Muslim\u{2019}s duas come from"),
                           note: String(localized: "A dua counts in every book its reference names, so together they pass its \(library.entries.count) duas. Tap one to open it.")) {
                DataRowChart(bars: hisn.sources.map { source in
                    DataBar(id: source.id, label: HadithCatalogBook.bySlug[source.id]?.displayTitle ?? source.id,
                            value: Double(source.duas), spoken: String(localized: "\(source.duas) duas"))
                }, select: { open(.hadithBook($0.id)) })
            }
            if let hisnGrades {
                gradesBlock(hisnGrades, title: String(localized: "How Hisn al-Muslim\u{2019}s duas are graded"),
                            note: String(localized: "The few left out are words of the early Muslims, not hadiths. Each dua\u{2019}s own grade is on its card."))
            }
        } header: {
            Text("SOURCES")
        }
    }
    #endif

    private func saidSection(_ library: HisnDuasStore.Library, _ hisn: HisnNumbers) -> some View {
        let most = library.categories.enumerated()
            .sorted { ($1.element.count, $0.offset) < ($0.element.count, $1.offset) }
            .prefix(10).map(\.element)
        return Section {
            DataChartBlock(title: String(localized: "How many times each is said"),
                           note: String(localized: "Most are said once. The ones repeated are most often said in the morning and evening.")
                               + " " + String(localized: "A duʿāʾ with only a part to repeat counts as said once.")) {
                DataRowChart(bars: hisn.times.map { times in
                    DataBar(id: "\(times.count)",
                            label: times.count == 1 ? String(localized: "Once") : String(localized: "\(times.count) times"),
                            value: Double(times.duas),
                            spoken: times.duas == 1 ? String(localized: "1 dua") : String(localized: "\(times.duas) duas"))
                })
            }
            DataChartBlock(title: String(localized: "The situations with the most duas"),
                           note: String(localized: "Tap one to open it.")) {
                DataRowChart(bars: most.map { category in
                    DataBar(id: category.id, label: category.displayLabel, value: Double(category.count),
                            spoken: String(localized: "\(category.count) duas"))
                }, labelLimit: 225, select: { open(.situation($0.id)) })
            }
        } header: {
            Text("HISN AL-MUSLIM")
        }
    }

    // MARK: Pictures

    /// What has been drawn for the articles and the duas, counted off the drawings themselves.
    private var drawnSection: some View {
        let color = appearance.accent, kinds = ArticleFigures.all.values.map(\.kind)
        let maps = kinds.filter { if case .map = $0 { return true } else { return false } }.count
        let lines = kinds.filter { if case .lives = $0 { return true } else { return false } }.count
        return Section {
            SummaryTileGrid(columns: typeSize.isAccessibilitySize ? 2 : 3, spacing: 8, columnSpacing: 8) {
                YouTile(value: ArticleScenes.all.count.formatted(), label: String(localized: "Painted scenes"), color: color)
                YouTile(value: maps.formatted(), label: String(localized: "Maps"), color: color)
                YouTile(value: AtlasPlace.all.count.formatted(), label: String(localized: "Places on them"), color: color)
                YouTile(value: lines.formatted(), label: String(localized: "Timelines"), color: color)
                YouTile(value: (kinds.count - maps - lines).formatted(), label: String(localized: "Charts and drawings"), color: color)
                YouTile(value: Set(FigureHomes.pages.values.joined()).count.formatted(), label: String(localized: "Pages with one"), color: color)
            }
            .padding(.vertical, 4)
        } header: {
            Text("DRAWN SO FAR")
        } footer: {
            Text("Pages with one takes in the prophecies and the miracles as well as the articles.")
        }
    }

    /// The door to each resource's pictures, under the Islam tab's own sections and in its order.
    @ViewBuilder
    private var picturesSections: some View {
        drawnSection
        pictureSection(like: "arabicAlphabet") {
            pictureDoor(LazyDestination { ArabicTopicDestination(id: ArabicTopicCatalog.quranLettersID) }) {
                PictureDoorLabel(title: String(localized: "Letters in the Quran"),
                                 caption: String(localized: "The wall of letters, the mouth, and how every ayah ends")) {
                    LetterWallPlate(accent: appearance.accent)
                }
            }
            if !ArabicTopicCatalog.practiceTopics.isEmpty {
                pictureDoor(LazyDestination { PracticePicturesView() }) {
                    PictureDoorLabel(title: String(localized: "Your Practice"),
                                     caption: String(localized: "The climb, your letters, and the pairs you mix up")) {
                        ClimbPlate(accent: appearance.accent,
                                   progress: Double(readingTest.passedCount) / Double(max(ReadingTier.all.count, 1)))
                    }
                }
            }
            #if HAS_QURAN
            pictureDoor(LazyDestination { GrammarPicturesView() }) {
                PictureDoorLabel(title: String(localized: "Grammar in Pictures"),
                                 caption: String(localized: "The Quran\u{2019}s nouns, verbs and little words, drawn")) {
                    GrammarRingPlate()
                }
            }
            pictureDoor(LazyDestination { ArabicGrammarTopic.inNumbers.pagedDestination }) {
                PictureDoorLabel(title: String(localized: "Grammar Stats"),
                                 caption: String(localized: "The endings, the moods and the verb forms, counted")) {
                    ColumnsPlate()
                }
            }
            if let vocabulary {
                pictureDoor(LazyDestination { QuranWordsPicturesView(vocabulary: vocabulary) }) {
                    PictureDoorLabel(title: String(localized: "Words in Pictures"),
                                     caption: String(localized: "The word sky, what you can read, and roots grown into trees")) {
                        WordSkyPlate()
                    }
                }
            }
            pictureDoor(LazyDestination { TajweedPicturesView() }) {
                PictureDoorLabel(title: String(localized: "Tajweed in Pictures"),
                                 caption: String(localized: "The rule wheel, the madds counted out, and two letters side by side")) {
                    RuleWheelPlate()
                }
            }
            if TajweedLessonsStore.isBundled {
                pictureDoor(LazyDestination { TajweedCoursePicturesView() }) {
                    PictureDoorLabel(title: String(localized: "Your Tajweed"),
                                     caption: String(localized: "Every lesson on one shelf, the test as a climb, and what each rule opens")) {
                        CourseShelfPlate()
                    }
                }
            }
            #endif
        }

        pictureSection(like: "commonDuas") {
            pictureDoor(LazyDestination { DuaPicturesView() }) {
                PictureDoorLabel(title: String(localized: "Duas in Pictures"),
                                 caption: String(localized: "When a dua is answered, how one goes, and al-Fatihah answered ayah by ayah")) {
                    DuaRoadPlate()
                }
            }
            pictureDoor(LazyDestination { DhikrPicturesView() }) {
                PictureDoorLabel(title: String(localized: "Dhikr in Pictures"),
                                 caption: String(localized: "The hundred after a prayer, what it is worth, and your day of remembrance")) {
                    HundredPlate()
                }
            }
            if NamesDetailsStore.isBundled {
                pictureDoor(LazyDestination { NamesPicturesView() }) {
                    PictureDoorLabel(title: String(localized: "The Names in Pictures"),
                                     caption: String(localized: "The ninety-nine by theme, the names the Quran sets side by side, and the names that share a root")) {
                        SunflowerPlate()
                    }
                }
            }
            pictureDoor(LazyDestination { TasbihPicturesView() }) {
                PictureDoorLabel(title: String(localized: "Your Dhikr in Pictures"),
                                 caption: String(localized: "Your string of beads, your year day by day, and what you say most")) {
                    NecklacePlate()
                }
            }
            pictureDoor(LazyDestination { PrayerPicturesView(rakahs: 4) }) {
                PictureDoorLabel(title: String(localized: "The Prayer in Pictures"),
                                 caption: String(localized: "The shape of a prayer, the seven parts of sujood, and what to do when you forget")) {
                    PrayerLinePlate()
                }
            }
            if !JournalStore.shared.entries.isEmpty {
                pictureDoor(LazyDestination { JournalPicturesView(notedSurahs: notedSurahs) }) {
                    PictureDoorLabel(title: String(localized: "Your Journal in Pictures"),
                                     caption: String(localized: "Your entries on a shelf, your year of writing, and what you write about")) {
                        JournalShelfPlate()
                    }
                }
            }
        }

        pictureSection(like: "zakahCalculator") {
            pictureDoor(LazyDestination { Self.hijriPictures }) {
                PictureDoorLabel(title: String(localized: "The Calendar in Pictures"),
                                 caption: String(localized: "This month's moons, the year as a wheel, Ramadan through the seasons, and your age by the moon")) {
                    MoonRingPlate()
                }
            }
            pictureDoor(LazyDestination { ZakahPicturesView() }) {
                PictureDoorLabel(title: String(localized: "Zakaah in Pictures"),
                                 caption: String(localized: "Out of every forty, the niSaab to size, the eight it goes to, and what a herd owes")) {
                    FortyCoinsPlate()
                }
            }
            pictureDoor(LazyDestination { InheritancePicturesView(family: InheritanceCalculatorView.storedFamily) }) {
                PictureDoorLabel(title: String(localized: "Inheritance in Pictures"),
                                 caption: String(localized: "A family tree that divides the estate as you tap, the six shares, and what is paid first")) {
                    FamilyTreePlate()
                }
            }
        }

        pictureSection(like: "pillarsAndBasics") {
            pictureDoor(LazyDestination { AtlasView() }) { AtlasDoorLabel() }
            ForEach(FaithPictures.faith) { faithDoor($0) }
        }

        pictureSection(like: "provingIslam") {
            ForEach(FaithPictures.proofs) { faithDoor($0) }
        }
    }

    /// The Faith & Knowledge and Proofs & Dawah resources' pages, English as the articles they draw are.
    private func faithDoor(_ pictures: FaithPictures) -> some View {
        pictureDoor(LazyDestination { pictures.page }) { FaithPicturesLabel(pictures: pictures) }
    }

    /// A section named as the Islam tab names the one `resource` stands in.
    @ViewBuilder
    private func pictureSection<Content: View>(like resource: String, @ViewBuilder content: () -> Content) -> some View {
        if let info = IslamView.resourceInfo(resource) {
            Section {
                content()
            } header: {
                ResourceSectionHeader(info.section, icon: info.sectionSymbol)
            }
        }
    }

    /// The calendar's pictures on the day the Adhan tab shows (its Maghrib switch and the reader's
    /// adjustment), where the app has that tab; the plain calendar's day elsewhere.
    @ViewBuilder
    private static var hijriPictures: some View {
        #if HAS_ADHAN
        let today = AdhanHijriToday.now()
        HijriPicturesView(year: today.year, month: today.month, day: today.day, shift: today.shift)
        #else
        HijriPicturesView(date: Date())
        #endif
    }

    private func pictureDoor<Destination: View, Label: View>(_ destination: Destination,
                                                             @ViewBuilder label: () -> Label) -> some View {
        NavigationLink {
            LazyDestination { destination.carryingOpenScreens(openScreens.union([.islamStats]), openScreenInstances) }
        } label: {
            label()
        }
    }

    /// The surahs whose bookmarked ayahs carry a note, as the Journal hands them to its pictures.
    private var notedSurahs: [Int] {
        #if HAS_QURAN
        return settings.bookmarkedAyahs.compactMap { bookmark in
            bookmark.note?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? bookmark.surah : nil
        }
        #else
        return []
        #endif
    }
}

/// A few columns, for the door to a page that counts rather than draws.
private struct ColumnsPlate: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array([0.45, 0.8, 0.6, 1, 0.35].enumerated()), id: \.offset) { index, share in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(appearance.accent.opacity(index == 3 ? 1 : 0.55))
                    .frame(width: 9, height: 36 * share)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
}
#endif
