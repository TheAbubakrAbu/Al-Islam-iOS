import SwiftUI

#if os(iOS)

// Hadith Stats (Abu, 2026-12-06, after the Shortest Chains page grew a length for every chain:
// "would be nice to have diagrams and histograms for all stuff related to that could be fire to see
// data better"): the shelf's chains, kinds and narrators as charts, one section each, reached from the
// Narrators & Chains page. Nothing is counted here that the app does not already count for its other
// pages (HadithKindCounts, the trees pack's most-chains list, the narrators pack's profiles), so a
// chart here and the page behind it always agree.
//
// 2026-12-14 (Abu: "HADITH TIMEEEEEEE LETS GOOO", after the Quran's pictures): the shelf as spines,
// where the compilers came from, each book chapter by chapter, where the agreed-upon and qudsi hadiths
// fall, the kinds drawn as chains, every narrator by generation and the Companions who narrated most,
// drawn in HadithInNumbersPictures.swift. The page opens from the Hadith tab's Stats capsule too,
// and every picture opens what it shows: a book, a chapter, a hadith, a kind or a narrator.
//
// 2026-12-15 (Abu: "Go go go more in Hadith"): the nine books joined by the hadiths they share, how long
// the hadiths are and the longest stories, how each book is graded, the narrators of five generations
// with the chains running down between them, and the roads the most hadiths travelled
// (HadithBookPictures.swift, HadithChainPictures.swift). Twenty charts on one scroll is a lot to get
// through, so the page now has four parts (`HadithNumbersTopic`), one shown at a time.

/// Everything the page draws, counted once off the main thread.
struct HadithNumbers {
    struct BookLength {
        let slug: String
        let title: String
        /// The compiler's year of death (AH), from the catalog's era line; nil where it gives none.
        let died: Int?
        let mean: Double
        let count: Int
    }

    /// A chapter of a book, where it stands along the book.
    struct ChapterRun: Identifiable {
        let id: Int
        let title: String
        let firstRow: Int
        let count: Int
        /// Where it starts along the book, in hadiths, in the book's own order (an introduction first).
        let start: Int
        /// Its hadiths that are agreed upon.
        var agreed = 0
    }

    /// A hadith qudsi, where it stands along its book.
    struct QudsiMark: Identifiable {
        /// Its row in the book.
        let id: Int
        let idInBook: Int
        /// The number a reader cites it by.
        let number: String
        let position: Int
        /// Its chapter, by index into the book's `chapters`.
        let chapter: Int
    }

    /// One book of the shelf: its size, its chapters and its marked hadiths.
    struct ShelfBook: Identifiable {
        let book: HadithCatalogBook
        let hadiths: Int
        let chapters: [ChapterRun]
        /// Where its agreed-upon hadiths stand along it, in order.
        let agreedPositions: [Int]
        let qudsi: [QudsiMark]
        /// How many chapters it has, for the tab's shelf, which counts none of the rest (`onTab`).
        var knownChapters: Int? = nil

        var chapterCount: Int { knownChapters ?? chapters.count }
        var id: String { book.slug }
        var agreed: Int { agreedPositions.count }
    }

    /// The shelf for the foot of the Hadith tab, from the counts its book rows already show: nothing is
    /// opened or counted for it. Empty until every book has been counted once, so no book is missing from it.
    @MainActor static func shelfOnTab() -> [ShelfBook] {
        let store = HadithStore.shared
        let shelf = HadithCatalogBook.all.compactMap { book in
            store.counts(for: book).map {
                ShelfBook(book: book, hadiths: $0.hadiths, chapters: [], agreedPositions: [], qudsi: [], knownChapters: $0.chapters)
            }
        }
        return shelf.count == HadithCatalogBook.all.count ? shelf : []
    }

    /// In Arabic and Urdu a narrator's Arabic name, elsewhere the English one. The index keeps the name
    /// as the chains decline it ("عَنْ أَبِي هُرَيْرَةَ"); a name standing alone is "أبو هريرة", so the
    /// vowels go (they are the case after "عن") and a leading "أبي" or "أبا" becomes "أبو".
    static func narratorName(arabic: String, english: String) -> String {
        guard AppLanguage.isArabicScript || english.isEmpty else { return english }
        let bare = arabic.removingArabicDiacriticsAndSigns
        for declined in ["أبي ", "أبا "] where bare.hasPrefix(declined) {
            return "أبو " + bare.dropFirst(declined.count)
        }
        return bare
    }

    /// A narrator as the rings and the bubbles draw him or her.
    struct NarratorDot: Identifiable {
        let id: Int
        let arabic: String
        let english: String
        let generation: Int
        let narrations: Int
        let fromProphet: Int
        /// What the count is beside the one usually quoted, for the seven who narrated most
        /// (`HadithNarratorProfile.countBesideBaqi`).
        var beside: String? = nil

        var displayName: String { HadithNumbers.narratorName(arabic: arabic, english: english) }
    }

    /// A Companion's bubble, in a field one unit wide.
    struct Bubble: Identifiable {
        let narrator: NarratorDot
        let center: CGPoint
        let radius: CGFloat
        var id: Int { narrator.id }
    }

    var lengths: [(length: Int, count: Int)] = []
    var bookLengths: [BookLength] = []
    var narrowness: [(name: HadithNarrowness, count: Int)] = []
    var attribution: [(kind: HadithAttribution, count: Int)] = []
    var unplaced = 0
    /// The hadiths with the most chains (three or more), by how many chains: "3" ... "9", "10–19", "20+".
    var chains: [(label: String, count: Int)] = []
    /// The most chains any one hadith came down by.
    var mostChains = 0
    var generations: [(generation: Int, count: Int)] = []
    var unplacedNarrators = 0
    var topNarrators: [(id: Int, name: String, narrations: Int)] = []

    var shelf: [ShelfBook] = []
    /// Every narrator the chains place in a generation.
    var narrators: [NarratorDot] = []
    var companions: [Bubble] = []
    /// The Companions' field: its height for a width of one.
    var companionsAspect: CGFloat = 0.7
    /// The coastlines round the compilers' towns (`WorldLand`).
    var land: [WorldLand.DegreeRing] = []

    /// The hadiths the nine books share.
    var sharing = HadithSharing.empty
    /// The shelf's hadiths by the words of their text after the chain, in tens; the last, a hundred and more.
    var words: [(from: Int, count: Int)] = []
    /// The middle hadith by length: half are shorter.
    var usualWords = 0
    /// The longest stories of the two Sahihs, with their words.
    var stories: [(story: HadithLongStory, row: Int, idInBook: Int, words: Int)] = []
    var flow = GenerationFlow()
    var roads: [HadithPictureData.Road] = []

    /// `opened`: every book of the shelf and its data, opened on the main actor.
    /// Kept for the session under how many books were open when it was counted (`StatsCount`): a count
    /// made before every book had opened is made again once they have.
    private static let kept = StatsCount<Int, HadithNumbers>()
    /// The books are open from launch (`HadithStore.prewarmBooks`); the store is the main actor's.
    @MainActor private static var opened: [(book: HadithCatalogBook, data: HadithBookData)] {
        let store = HadithStore.shared
        return HadithCatalogBook.all.compactMap { book in store.book(book).map { (book: book, data: $0) } }
    }

    /// The figures, if they have been counted for the books open now.
    @MainActor static var ifMade: HadithNumbers? { kept.ifMade(opened.count) }

    /// The figures, counted off the main thread the first time.
    @MainActor static func counted(priority: TaskPriority = .userInitiated) async -> HadithNumbers {
        let opened = Self.opened
        return await kept.counted(opened.count, priority: priority) { make(opened) }
    }

    /// For `StatsWarmup`: the figures and the shelf's grades, counted ahead of the page.
    @MainActor static func warm() async {
        if ifMade == nil { _ = await counted(priority: .utility) }
        if HadithShelfGrades.ifMade == nil { _ = await HadithShelfGrades.counted(priority: .utility) }
    }

    static func make(_ opened: [(book: HadithCatalogBook, data: HadithBookData)]) -> HadithNumbers {
        var numbers = HadithNumbers()
        let counts = HadithKindCounts.shelf()
        numbers.lengths = counts.lengths
        numbers.bookLengths = HadithCatalogBook.all.compactMap { book in
            var count = 0, sum = 0
            for (length, books) in counts.lengthRows {
                let rows = books[book.slug]?.count ?? 0
                count += rows
                sum += rows * length
            }
            guard count > 0 else { return nil }
            return BookLength(slug: book.slug, title: book.displayTitle, died: died(book.era),
                              mean: Double(sum) / Double(count), count: count)
        }
        numbers.narrowness = HadithNarrowness.allCases.map { ($0, counts.narrowness[$0] ?? 0) }
        numbers.attribution = HadithAttribution.allCases.map { ($0, counts.attribution[$0] ?? 0) }
        numbers.unplaced = counts.unplaced

        let store = HadithIsnadTreeStore.shared
        var bins: [String: Int] = [:]
        for row in store.mostChains() {
            guard let chains = store.summary(slug: row.slug, idInBook: row.idInBook)?.chains, chains >= 3 else { continue }
            bins[chainBin(chains), default: 0] += 1
            numbers.mostChains = max(numbers.mostChains, chains)
        }
        numbers.chains = chainBins.map { ($0, bins[$0] ?? 0) }

        let profiles = HadithNarratorStore.shared.allProfiles()
        var byGeneration: [Int: Int] = [:]
        for profile in profiles { byGeneration[profile.generation, default: 0] += 1 }
        numbers.unplacedNarrators = byGeneration[0] ?? 0
        numbers.generations = byGeneration.keys.filter { $0 > 0 }.sorted().map { ($0, byGeneration[$0] ?? 0) }
        numbers.topNarrators = profiles.sorted { $0.narrations > $1.narrations }.prefix(10)
            .map { ($0.id, narratorName(arabic: $0.name, english: $0.english), $0.narrations) }

        numbers.shelf = opened.map { shelfBook($0.book, data: $0.data) }
        numbers.narrators = profiles.filter { $0.generation > 0 && $0.narrations > 0 }.map { profile in
            NarratorDot(id: profile.id, arabic: profile.name, english: profile.english, generation: profile.generation,
                        narrations: profile.narrations, fromProphet: profile.fromProphet, beside: profile.countBesideBaqi)
        }
        let companions = numbers.narrators.filter { $0.generation == 1 }.sorted { $0.narrations > $1.narrations }.prefix(30)
        (numbers.companions, numbers.companionsAspect) = pack(Array(companions))
        numbers.land = WorldLand.degreeRings().filter { ring in
            ring.points.contains { $0.x > 15 && $0.x < 95 && $0.y > 5 && $0.y < 55 }
        }

        numbers.sharing = HadithSharing.make(numbers.shelf)
        numbers.measureWords(opened)
        numbers.flow = GenerationFlow.make(numbers.narrators)
        numbers.roads = HadithPictureData.shared.roads
        return numbers
    }

    /// How long the hadiths are, and the longest stories.
    private mutating func measureWords(_ opened: [(book: HadithCatalogBook, data: HadithBookData)]) {
        var bins: [Int: Int] = [:]
        var all: [UInt16] = []
        for entry in opened {
            guard let told = HadithPictureData.shared.book(entry.book.slug, rows: entry.data.hadiths.count)?.words else { continue }
            // A row with no words of its own says only that the one before came down by another chain.
            for words in told where words > 0 {
                bins[min(Int(words) / 10, 10) * 10, default: 0] += 1
                all.append(words)
            }
            for story in HadithLongStory.all where story.slug == entry.book.slug {
                guard let row = entry.data.hadiths.firstIndex(where: { $0.citation == story.number }) else { continue }
                stories.append((story, row, entry.data.hadiths[row].idInBook, Int(told[row])))
            }
        }
        words = bins.keys.sorted().map { ($0, bins[$0] ?? 0) }
        all.sort()
        usualWords = all.isEmpty ? 0 : Int(all[all.count / 2])
        stories.sort { $0.words > $1.words }
    }

    /// A book's chapters in its own order, and where its agreed-upon and qudsi hadiths stand along it.
    static func shelfBook(_ book: HadithCatalogBook, data: HadithBookData) -> ShelfBook {
        var runs: [ChapterRun] = []
        var start = 0
        for chapter in data.chapters where chapter.rowCount > 0 {
            runs.append(ChapterRun(id: chapter.id, title: chapter.displayTitle(in: book), firstRow: chapter.firstRow,
                                   count: chapter.rowCount, start: start))
            start += chapter.rowCount
        }
        // A row's place: its chapter, found among the runs by their first rows (an introduction a pack
        // stores last still comes first along the book).
        let byRow = runs.indices.sorted { runs[$0].firstRow < runs[$1].firstRow }
        let firstRows = byRow.map { runs[$0].firstRow }
        func place(_ row: Int) -> (chapter: Int, position: Int)? {
            var low = 0, high = firstRows.count - 1, found = -1
            while low <= high {
                let middle = (low + high) / 2
                if firstRows[middle] <= row {
                    found = middle
                    low = middle + 1
                } else {
                    high = middle - 1
                }
            }
            guard found >= 0 else { return nil }
            let index = byRow[found]
            guard row < firstRows[found] + runs[index].count else { return nil }
            return (index, runs[index].start + row - firstRows[found])
        }

        let index = HadithAttributionIndex.shared
        var agreed: [Int] = []
        for row in index.rows(slug: book.slug, .agreed) {
            guard let spot = place(row) else { continue }
            runs[spot.chapter].agreed += 1
            agreed.append(spot.position)
        }
        let qudsi = index.rows(slug: book.slug, .qudsi).compactMap { row -> QudsiMark? in
            guard let spot = place(row), data.hadiths.indices.contains(row) else { return nil }
            let hadith = data.hadiths[row]
            return QudsiMark(id: row, idInBook: hadith.idInBook, number: hadith.displayNumber,
                             position: spot.position, chapter: spot.chapter)
        }
        return ShelfBook(book: book, hadiths: data.hadiths.count, chapters: runs,
                         agreedPositions: agreed.sorted(), qudsi: qudsi.sorted { $0.position < $1.position })
    }

    /// The Companions as bubbles, each as large in area as their narrations: seeded on a spiral, the
    /// largest at the middle, drawn in, a little harder up and down so the field comes out wider than
    /// tall, and pushed apart until none overlap. Returns the bubbles in a field one unit wide and its
    /// height.
    static func pack(_ narrators: [NarratorDot]) -> ([Bubble], CGFloat) {
        guard !narrators.isEmpty else { return ([], 0.7) }
        let radii = narrators.map { CGFloat(Double($0.narrations).squareRoot()) }
        let pad = (radii.max() ?? 1) * 0.05
        let golden = Double.pi * (3 - 5.0.squareRoot())
        var points = radii.indices.map { index -> CGPoint in
            let reach = (radii.first ?? 1) * 0.9 * CGFloat(Double(index).squareRoot())
            let angle = Double(index) * golden
            return CGPoint(x: reach * CGFloat(cos(angle)) * 1.4, y: reach * CGFloat(sin(angle)))
        }
        for round in 0..<700 {
            if round < 500 {
                for index in points.indices {
                    points[index].x *= 0.99
                    points[index].y *= 0.97
                }
            }
            for first in points.indices {
                for second in points.indices where second > first {
                    let dx = points[second].x - points[first].x, dy = points[second].y - points[first].y
                    let distance = max(hypot(dx, dy), 0.001)
                    let least = radii[first] + radii[second] + pad
                    guard distance < least else { continue }
                    let push = least - distance
                    let ux = dx / distance, uy = dy / distance
                    // The larger bubble gives way less.
                    let share = radii[second] / (radii[first] + radii[second])
                    points[first].x -= ux * push * share
                    points[first].y -= uy * push * share
                    points[second].x += ux * push * (1 - share)
                    points[second].y += uy * push * (1 - share)
                }
            }
        }
        let minX = points.indices.map { points[$0].x - radii[$0] }.min() ?? 0
        let maxX = points.indices.map { points[$0].x + radii[$0] }.max() ?? 1
        let minY = points.indices.map { points[$0].y - radii[$0] }.min() ?? 0
        let maxY = points.indices.map { points[$0].y + radii[$0] }.max() ?? 1
        let width = max(maxX - minX, 1)
        let bubbles = narrators.indices.map { index in
            Bubble(narrator: narrators[index],
                   center: CGPoint(x: (points[index].x - minX) / width, y: (points[index].y - minY) / width),
                   radius: radii[index] / width)
        }
        return (bubbles, (maxY - minY) / width)
    }

    static let chainBins = ["3", "4", "5", "6", "7", "8", "9", "10–19", "20+"]

    private static func chainBin(_ chains: Int) -> String {
        switch chains {
        case ..<10: return "\(chains)"
        case 10...19: return "10–19"
        default: return "20+"
        }
    }

    /// "d. 256 AH / 870 CE" -> 256.
    static func died(_ era: String) -> Int? {
        guard let range = era.range(of: #"\d+(?= AH)"#, options: .regularExpression) else { return nil }
        return Int(era[range])
    }
}

/// The door on the Narrators & Chains page.
struct HadithInNumbersDoor: View {
    private let settings = Settings.shared
    let open: () -> Void

    var body: some View {
        Button {
            settings.hapticFeedback()
            open()
        } label: {
            SettingsRowLabel(title: String(localized: "Hadith Stats"),
                             systemImage: "chart.bar.xaxis",
                             subtitle: String(localized: "Chain lengths, kinds and narrators as charts"),
                             showsChevron: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// What a picture on the page opens.
enum HadithNumbersDoor: Hashable {
    /// The Shortest Chains page held to one length.
    case length(Int)
    case narrator(Int)
    case book(String)
    /// A chapter of a book, landing on one of its hadiths (its idInBook) where one is named.
    case chapter(slug: String, chapter: Int, hadith: Int?)
    case kind(HadithClass)
    /// A book's hadiths with one grade.
    case grade(String, HadithGradeCategory)
    case road(HadithRoad)
}

/// The page's four parts.
enum HadithNumbersTopic: String, CaseIterable, Identifiable {
    case books, hadiths, chains, narrators

    var id: String { rawValue }

    var title: String {
        switch self {
        case .books: return String(localized: "Books")
        case .hadiths: return String(localized: "Hadiths")
        case .chains: return String(localized: "Chains")
        case .narrators: return String(localized: "Narrators")
        }
    }

    var systemImage: String {
        switch self {
        case .books: return "books.vertical.fill"
        case .hadiths: return "text.book.closed.fill"
        case .chains: return "link"
        case .narrators: return "person.2.fill"
        }
    }

    /// What its pictures show, under the next part's door.
    var summary: String {
        switch self {
        case .books: return String(localized: "How each is graded, when and where they were written, and the hadiths they share")
        case .hadiths: return String(localized: "How long they are, the longest stories, and where al-Bukhari and Muslim agree")
        case .chains: return String(localized: "How the hadiths travelled, and by how many narrators")
        case .narrators: return String(localized: "Every narrator, and the Companions who narrated most")
        }
    }

    var next: HadithNumbersTopic? {
        Self.allCases.firstIndex(of: self).flatMap { $0 + 1 < Self.allCases.count ? Self.allCases[$0 + 1] : nil }
    }
}

struct HadithInNumbersView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    private let settings = Settings.shared

    /// What the session has counted already, so a swap from another Stats page lands on the charts.
    @State private var numbers: HadithNumbers?
    /// The grades on their own: counted again when the reader goes by another grader.
    @State private var grades: HadithShelfGrades?
    @AppStorage(HadithGrader.settingKey) private var grader = HadithGrader.albani.rawValue
    @State private var door: HadithNumbersDoor?
    @State private var topic: HadithNumbersTopic
    @State private var showsEveryRoad = false
    @State private var progressDoor: TabProgressDoor?

    private static let top = "top"

    init() {
        var topic = HadithNumbersTopic.books
        #if DEBUG
        // `-hadithNumbersTopic chains` (with `-openHadithNumbers`): the part it opens on. Headless
        // verification only.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-hadithNumbersTopic"), arguments.indices.contains(index + 1),
           let named = HadithNumbersTopic(rawValue: arguments[index + 1]) {
            topic = named
        }
        #endif
        _topic = State(initialValue: topic)
        _numbers = State(initialValue: HadithNumbers.ifMade)
        _grades = State(initialValue: HadithShelfGrades.ifMade)
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                hero

                // With the part the page opens on. Another part is asked for by name, and starts under the chips.
                if topic == .books { TabProgressSections(tab: .hadith, door: $progressDoor) }

                // The first chart of the page (Abu, 2026-12-20: "that is so sick that should be on the main
                // page"); on the Hadith tab too.
                if topic == .books, let grades { gradesSection(grades) }

                if let numbers {
                    switch topic {
                    case .books:
                        shelfSection(numbers)
                        sharingSection(numbers)
                        eraSection
                        mapSection(numbers)
                        chaptersSection(numbers)
                    case .hadiths:
                        wordsSection(numbers)
                        storiesSection(numbers)
                        agreedSection(numbers)
                        qudsiSection(numbers)
                        attributionSection(numbers)
                    case .chains:
                        flowSection(numbers)
                        roadsSection(numbers)
                        lengthSection(numbers)
                        bookSection(numbers)
                        narrownessSection(numbers)
                        chainsSection(numbers)
                    case .narrators:
                        ringsSection(numbers)
                        generationSection(numbers)
                        companionsSection(numbers)
                        narratorsSection(numbers)
                    }
                    nextSection(proxy)
                }
            }
            .applyConditionalListStyle()
            .themedListRowBackground()
        }
        .navigationTitle("Hadith Stats")
        .navigationBarTitleDisplayMode(.inline)
        .tabProgressDoors($progressDoor)
        .pushDestination(item: $door) { door in
            destination(door)
        }
        .task {
            guard numbers == nil else { return }
            numbers = await HadithNumbers.counted()
        }
        .task(id: grader) {
            guard grades?.grader.rawValue != grader else { return }
            let made = await HadithShelfGrades.counted()
            if !Task.isCancelled { grades = made }
        }
    }

    /// What the page is, and its four parts as chips, the one shown filled.
    private var hero: some View {
        ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "HADITH STATS"),
            systemImage: "chart.bar.xaxis",
            headline: String(localized: "The shelf at a glance"),
            message: String(localized: "Every figure is counted from the books here. Slide a finger across any picture to read it, and tap to open what it shows.")
        ) {
            FlowLayout(spacing: 6) {
                ForEach(HadithNumbersTopic.allCases) { entry in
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
        })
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

    @ViewBuilder
    private func destination(_ door: HadithNumbersDoor) -> some View {
        switch door {
        case let .length(length):
            HadithClassView(kind: .shortestChains, length: length)
        case let .narrator(id):
            HadithNarratorView(narratorID: id)
        case let .kind(kind):
            HadithClassView(kind: kind)
        case let .road(road):
            HadithRoadView(road: road)
        case let .grade(slug, category):
            if let book = HadithCatalogBook.bySlug[slug] {
                HadithGradeListView(book: book, category: category)
            }
        case let .book(slug):
            if let book = HadithCatalogBook.all.first(where: { $0.slug == slug }) {
                LazyDestination { HadithBookView(book: book) }
            }
        case let .chapter(slug, chapterID, hadith):
            if let book = HadithCatalogBook.all.first(where: { $0.slug == slug }),
               let data = HadithStore.shared.book(book), let chapter = data.chapter(id: chapterID) {
                LazyDestination { HadithChapterView(book: book, bookData: data, chapter: chapter, scrollToHadithId: hadith) }
            }
        }
    }

    /// The list behind a kind's total (Abu, 2026-12-22: "let me actually see it"): the Hadith tab's own
    /// page of that kind, under the picture that counts it.
    private func kindRow(_ kind: HadithClass, count: Int) -> some View {
        Button { door = .kind(kind) } label: {
            SettingsRowLabel(title: kind.title, systemImage: "list.bullet.rectangle",
                             value: count.formatted(), showsChevron: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func openChapter(_ slug: String, _ chapter: Int, _ hadith: Int?) {
        door = .chapter(slug: slug, chapter: chapter, hadith: hadith)
    }

    // MARK: The shelf

    private func shelfSection(_ numbers: HadithNumbers) -> some View {
        let total = numbers.shelf.reduce(0) { $0 + $1.hadiths }
        let largest = numbers.shelf.max { $0.hadiths < $1.hadiths }
        var note = String(localized: "Each spine is a book, as thick as its hadiths: \(total.formatted()) in \(numbers.shelf.count) books.")
        if let largest, total > 0 {
            let share = (Double(largest.hadiths) / Double(total)).formatted(.percent.precision(.fractionLength(0)))
            note += " " + String(localized: "\(largest.book.displayTitle) alone holds \(share) of them.")
        }
        note += " " + String(localized: "The six books stand tallest, then the early collections, the other books and the forties, whose forty or so hadiths each are drawn a sliver wide. Slide a finger along the shelf to read each book, and tap one to open it.")
        return Section {
            DataChartBlock(title: String(localized: "Every book on the shelf"), note: note) {
                HadithShelfPicture(books: numbers.shelf, accent: appearance.accent) { door = .book($0) }
            }
        } header: {
            Text("THE SHELF")
        }
    }

    @ViewBuilder
    private func sharingSection(_ numbers: HadithNumbers) -> some View {
        let sharing = numbers.sharing
        if let bukhari = sharing.nodes.firstIndex(where: { $0.id == "bukhari" }),
           let muslim = sharing.nodes.firstIndex(where: { $0.id == "muslim" }) {
            let share = sharing.share(of: bukhari, in: muslim).formatted(.percent.precision(.fractionLength(0)))
            Section {
                DataChartBlock(title: String(localized: "The hadiths the books share"),
                               note: String(localized: "The nine books, each as large as its hadiths, joined by bands as wide as the hadiths the two carry in the same words or nearly. \(share) of al-Bukhari's hadiths are in Muslim too. Hold a finger on a book to see how much of it each other book carries, and tap it to open it.")) {
                    BooksTogether(sharing: sharing, accent: appearance.accent) { door = .book($0) }
                }
            } header: {
                Text("THE BOOKS TOGETHER")
            }
        }
    }

    /// Every book on one line of years, at the year its compiler died (Abu, 2026-12-07: "theres gotta
    /// be even more places"): the six books close together in the third century, the gatherers of
    /// the later centuries after them. A book of our own time, with no year of death, is named under
    /// the chart instead of being set at the far end of it.
    private var eraSection: some View {
        let dated = HadithCatalogBook.all.compactMap { book -> (book: HadithCatalogBook, year: Int)? in
            HadithNumbers.died(book.era).map { (book, $0) }
        }
        .sorted { ($0.year, $0.book.displayTitle) < ($1.year, $1.book.displayTitle) }
        let undated = HadithCatalogBook.all.filter { HadithNumbers.died($0.era) == nil }.map(\.displayTitle)
        let six = dated.filter { ["bukhari", "muslim", "abudawud", "tirmidhi", "nasai", "ibnmajah"].contains($0.book.slug) }.map(\.year)
        var note = String(localized: "Each book at the year its compiler died, the way these books are dated. The Prophet ﷺ died in 11 AH.")
        if let first = six.min(), let last = six.max() {
            note += " " + String(localized: "The six books came within \(last - first) years of one another, from \(first) to \(last) AH.")
        }
        if !undated.isEmpty {
            note += " " + String(localized: "Not on the line, being of our own time: \(undated.formatted(.list(type: .and))).")
        }
        let top = Double(dated.map(\.year).max() ?? 900)
        return Section {
            DataChartBlock(title: String(localized: "When each book was written"), note: note.localizedDigits) {
                DataDotRowChart(
                    bars: dated.map { entry in
                        DataBar(id: entry.book.slug, label: entry.book.displayTitle, value: Double(entry.year),
                                spoken: entry.book.eraAccessibilityLabel)
                    },
                    domain: 150...max(top + 50, 900),
                    ticks: stride(from: 300, through: Int(top), by: 300).map { (Double($0), $0.formatted(.number.grouping(.never))) },
                    figure: { bar in dated.first { $0.book.slug == bar.id }?.book.eraStat.value ?? "" },
                    rowHeight: 24,
                    labelLimit: 140
                )
            }
        } header: {
            Text("THROUGH THE CENTURIES")
        }
    }

    private func mapSection(_ numbers: HadithNumbers) -> some View {
        let bukhara = CompilerPlace.all.first { $0.id == "bukhara" }
        let kilometres = bukhara.map { ($0.kilometres(to: CompilerPlace.madinah) / 100).rounded() * 100 } ?? 0
        let distance = Measurement(value: kilometres, unit: UnitLength.kilometers)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
        return Section {
            DataChartBlock(title: String(localized: "Where the compilers came from"),
                           note: String(localized: "Each dot is the town a compiler's name ties him to, or where he lived and taught, joined by an arc to Madinah, the city of the Prophet ﷺ; the square is the Kaaba at Makkah. All six compilers of the six books came from towns east of Iraq, in Persia, Khurasan and beyond the Oxus: al-Bukhari's Bukhara lies about \(distance) from Madinah. Slide a finger over the map to read each town, and tap one to open its book.")) {
                CompilersMap(land: numbers.land, accent: appearance.accent) { door = .book($0) }
            }
        } header: {
            Text("WHERE THEY CAME FROM")
        }
    }

    private func chaptersSection(_ numbers: HadithNumbers) -> some View {
        let books = numbers.shelf.filter { $0.chapters.count > 1 }
        return Section {
            DataChartBlock(title: String(localized: "Each book, chapter by chapter"),
                           note: String(localized: "Each lane is a book cut into its chapters in their order, each as long as its hadiths. Al-Bukhari's 97 run from Revelation to Tawheed; Musnad Ahmad is arranged by Companion rather than by subject, so its chapters are the musnads of Abu Bakr, ‘Umar and the rest, ending with the Ansar and the women. The forty-hadith books are one chapter each and are left out. Slide a finger along a lane to read each chapter, and tap one to open it.")) {
                BookChapterRibbons(books: books, accent: appearance.accent, open: openChapter)
            }
        } header: {
            Text("INSIDE THE BOOKS")
        }
    }

    // MARK: The hadiths

    @ViewBuilder
    private func wordsSection(_ numbers: HadithNumbers) -> some View {
        if !numbers.words.isEmpty {
            let most = numbers.words.max { $0.count < $1.count }
            let total = numbers.words.reduce(0) { $0 + $1.count }
            Section {
                DataChartBlock(title: String(localized: "How long a hadith is"),
                               note: String(localized: "Every hadith on the shelf by the Arabic words of its text, its chain of narrators set aside, counted in tens. The usual hadith is short: half of them have fewer than \(numbers.usualWords) words.")) {
                    DataColumnChart(bars: numbers.words.map { entry in
                        // Only 0 and 50 are named at the largest text, where eleven figures run together.
                        DataBar(id: "\(entry.from)",
                                label: typeSize.isAccessibilitySize
                                    ? (entry.from == 0 || entry.from == 50 ? "\(entry.from)" : "")
                                    : (entry.from == 100 ? "100+" : "\(entry.from)"),
                                value: Double(entry.count),
                                spoken: (entry.from == 100 ? String(localized: "100 words or more") : String(localized: "\(entry.from) to \(entry.from + 9) words"))
                                    + ": " + HadithShare.adding(to: String(localized: "\(entry.count) hadiths"), entry.count, of: total))
                    }, selected: most.map { "\($0.from)" }, xTitle: String(localized: "Words"))
                }
            } header: {
                Text("HOW LONG")
            }
        }
    }

    @ViewBuilder
    private func storiesSection(_ numbers: HadithNumbers) -> some View {
        if let longest = numbers.stories.first {
            Section {
                ForEach(numbers.stories, id: \.story.id) { entry in
                    Button {
                        settings.hapticFeedback()
                        openStory(entry.story.slug, row: entry.row, idInBook: entry.idInBook)
                    } label: {
                        HadithStoryRow(title: entry.story.title,
                                       reference: HadithCatalogBook.bySlug[entry.story.slug]?.displayReference(entry.story.number) ?? "",
                                       words: entry.words, longest: longest.words)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("THE LONGEST STORIES")
            } footer: {
                Text("The longest hadiths of Sahih al-Bukhari and Sahih Muslim, by the Arabic words after the chain. Where one story is told in several hadiths, its longest telling stands here.")
            }
        }
    }

    private func openStory(_ slug: String, row: Int, idInBook: Int) {
        guard let book = HadithCatalogBook.bySlug[slug], let data = HadithStore.shared.book(book),
              data.hadiths.indices.contains(row), let chapter = data.chapter(of: data.hadiths[row]) else { return }
        door = .chapter(slug: slug, chapter: chapter.id, hadith: idInBook)
    }

    @ViewBuilder
    private func gradesSection(_ grades: HadithShelfGrades) -> some View {
        if grades.books.count > 1 {
            Section {
                HadithGradesChart(shelf: grades) { door = .grade($0, $1) }
            } header: {
                Text("GRADES")
            }
        }
    }

    @ViewBuilder
    private func agreedSection(_ numbers: HadithNumbers) -> some View {
        let books = numbers.shelf.filter { $0.agreed > 0 }
        if !books.isEmpty {
            let bukhari = books.first { $0.id == "bukhari" }
            let muslim = books.first { $0.id == "muslim" }
            let note = agreedNote(bukhari: bukhari, muslim: muslim, hasOthers: books.count > 2)
            Section {
                DataChartBlock(title: String(localized: "Where al-Bukhari and Muslim agree"), note: note) {
                    HadithMarkLanes(books: books, kind: .agreed, accent: appearance.accent, open: openChapter)
                }
                kindRow(HadithClass(.agreed), count: books.reduce(0) { $0 + $1.agreed })
            } header: {
                Text("AGREED UPON")
            }
        }
    }

    /// How a row of the other books is marked is the rule over `AGREED_SAME_COMPANION` in
    /// Scripts/build_hadith_attribution.py: the compiler's own word in the anthologies, the same narration
    /// as a row of each Sahih everywhere else.
    private func agreedNote(bukhari: HadithNumbers.ShelfBook?, muslim: HadithNumbers.ShelfBook?, hasOthers: Bool) -> String {
        var note = String(localized: "A hadith is agreed upon (muttafaq ‘alayh) when al-Bukhari and Muslim both narrated it from the same Companion, the highest rank of sahih. Each lane is a book, shaded where its hadiths are agreed upon: the more of them, the deeper the shade.")
        if let bukhari, let muslim {
            note += " " + String(localized: "\(bukhari.agreed.formatted()) of al-Bukhari's \(bukhari.hadiths.formatted()) hadiths are agreed upon, and \(muslim.agreed.formatted()) of Muslim's \(muslim.hadiths.formatted()).")
        }
        if hasOthers {
            note += " " + String(localized: "In the other books, a hadith is marked where both of them carry the same narration, and in later collections such as Riyad as-Salihin where the compiler says so.")
        }
        return note + " " + String(localized: "Slide a finger along a lane to read each chapter, and tap one to open it.")
    }

    @ViewBuilder
    private func qudsiSection(_ numbers: HadithNumbers) -> some View {
        let books = numbers.shelf.filter { !$0.qudsi.isEmpty }
        let total = books.reduce(0) { $0 + $1.qudsi.count }
        if total > 0 {
            Section {
                DataChartBlock(title: String(localized: "The hadith qudsi on the shelf"),
                               note: String(localized: "In a hadith qudsi the Prophet ﷺ relates what Allah said, in words that are not the Quran. Each star is one, where it stands in its book: \(total.formatted()) in \(books.count) books. Slide a finger along a lane to read each, and tap one to open it.")) {
                    HadithMarkLanes(books: books, kind: .qudsi, accent: appearance.accent, open: openChapter)
                }
                kindRow(HadithClass(.qudsi), count: total)
            } header: {
                Text("HADITH QUDSI")
            }
        }
    }

    // MARK: Chains

    @ViewBuilder
    private func flowSection(_ numbers: HadithNumbers) -> some View {
        if numbers.flow.rows > 0 {
            Section {
                DataChartBlock(title: String(localized: "How the hadiths travelled"),
                               note: String(localized: "From the Prophet ﷺ at the top down to the books at the foot: the six narrators named most in each of the first five generations, each bead as large as his or her narrations, joined by the hadiths one heard from the other. Hold a finger on a name to light up its own lines, and tap it to open the narrator's page.")) {
                    GenerationFlowPicture(flow: numbers.flow, accent: appearance.accent) { kind in
                        switch kind {
                        case .prophet: break
                        case let .narrator(id): door = .narrator(id)
                        case let .book(slug): door = .book(slug)
                        }
                    }
                }
            } header: {
                Text("FROM TEACHER TO STUDENT")
            }
        }
    }

    /// The roads the most hadiths came down, each a door to its hadiths.
    @ViewBuilder
    private func roadsSection(_ numbers: HadithNumbers) -> some View {
        if let widest = numbers.roads.first {
            let shown = showsEveryRoad ? numbers.roads : Array(numbers.roads.prefix(5))
            Section {
                ForEach(shown) { road in
                    Button {
                        settings.hapticFeedback()
                        door = .road(.road(road.narrators))
                    } label: {
                        HStack(spacing: 8) {
                            HadithRoadLine(names: HadithRoadLine.names(road.narrators), startsAtProphet: true,
                                           weight: max(11 * CGFloat(road.count) / CGFloat(max(widest.count, 1)), 2), accent: appearance.accent)
                            Text(road.count.formatted())
                                .font(.footnote.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(minWidth: 30, alignment: .trailing)
                            Image(systemName: "chevron.forward")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    .accessibilityValue(String(localized: "\(road.count) narrations"))
                }
                if numbers.roads.count > 5 {
                    HeroShowMoreButton(isExpanded: $showsEveryRoad)
                        .frame(maxWidth: .infinity)
                }
            } header: {
                Text("THE ROADS MOST TRAVELLED")
            } footer: {
                Text("From the Prophet ﷺ to a Companion, to a Successor, to the one after: the three the most hadiths came down by, and how many. Of them all, al-Bukhari called Malik from Nafi‘ from Ibn ‘Umar the soundest chain (al-Hakim, Ma‘rifat Uloom al-Hadith p. 53). Tap a road to see its hadiths.")
            }
        }
    }

    private func lengthSection(_ numbers: HadithNumbers) -> some View {
        let total = numbers.lengths.reduce(0) { $0 + $1.count }
        return Section {
            DataChartBlock(title: String(localized: "Hadiths by narrators to the Prophet ﷺ"),
                           note: String(localized: "\(total.formatted()) hadiths with a whole chain, filed under their shortest. Five narrators is the usual chain.")) {
                DataColumnChart(
                    bars: numbers.lengths.map { entry in
                        DataBar(id: "\(entry.length)", label: "\(entry.length)", value: Double(entry.count),
                                spoken: HadithShare.adding(to: String(localized: "\(entry.count) hadiths"), entry.count, of: total))
                    },
                    selected: numbers.lengths.max { $0.count < $1.count }.map { "\($0.length)" },
                    xTitle: String(localized: "Narrators in the chain"),
                    select: { bar in Int(bar.id).map { door = .length($0) } }
                )
            }
        } header: {
            Text("CHAIN LENGTHS")
        }
    }

    private func bookSection(_ numbers: HadithNumbers) -> some View {
        // The oldest compiler first: the chains lengthen as the generations pass.
        let books = numbers.bookLengths.sorted { ($0.died ?? .max, $0.mean) < ($1.died ?? .max, $1.mean) }
        return Section {
            DataChartBlock(title: String(localized: "Average narrators in a chain, by book"),
                           note: String(localized: "The oldest compiler first. A later compiler stands further from the Prophet ﷺ, so his chains are longer: Malik's average about four, an-Nasa'i's nearly six.")) {
                DataRowChart(
                    bars: books.map { book in
                        DataBar(id: book.slug, label: book.title, value: book.mean,
                                spoken: String(localized: "\(book.mean.formatted(.number.precision(.fractionLength(2)))) narrators on average, \(book.count) hadiths"))
                    },
                    figure: { $0.value.formatted(.number.precision(.fractionLength(2))) }
                )
            }
        } header: {
            Text("BY BOOK")
        }
    }

    private func narrownessSection(_ numbers: HadithNumbers) -> some View {
        let count = { (name: HadithNarrowness) in numbers.narrowness.first { $0.name == name }?.count ?? 0 }
        let columns: [HadithKindColumn] = HadithNarrowness.allCases.map { name in
            let figure: HadithKindColumn.Figure
            switch name {
            case .ghareeb: figure = .narrowest(layers: [2, 1, 3, 4], narrow: 1)
            case .azeez: figure = .narrowest(layers: [3, 2, 3, 4], narrow: 1)
            case .mashhoor: figure = .narrowest(layers: [4, 3, 4, 5], narrow: 1)
            case .mutawaatir: figure = .narrowest(layers: [10, 10, 10, 10], narrow: nil)
            }
            return HadithKindColumn(id: "\(name.rawValue)", title: name.title, arabic: name.arabic, count: count(name),
                                    meaning: name.definition, figure: figure, kind: HadithClass(name))
        }
        return Section {
            DataChartBlock(title: String(localized: "Hadiths by their narrowest point"),
                           note: String(localized: "Each little chain runs down from the Prophet ﷺ, the ring at its top, through a layer of narrators for each generation. A hadith is named by its narrowest point, lit in each: ghareeb, one narrator carried it there; azeez, two; mashhoor, three to nine; mutawaatir, ten or more at every level. Most hadiths are ghareeb somewhere along the way. Tap one to see its hadiths.")) {
                HadithKindPicture(columns: columns, accent: appearance.accent) { door = .kind($0) }
            }
        } header: {
            Text("NARROWEST POINT")
        }
    }

    private func attributionSection(_ numbers: HadithNumbers) -> some View {
        let columns: [HadithKindColumn] = numbers.attribution.map { entry in
            HadithKindColumn(id: "\(entry.kind.rawValue)", title: entry.kind.title, arabic: entry.kind.arabic, count: entry.count,
                             meaning: entry.kind.meaning, figure: .reach(entry.kind.rawValue - 1), kind: HadithClass(entry.kind))
        }
        let rungs = [String(localized: "The Prophet ﷺ"), String(localized: "A Companion"),
                     String(localized: "A Successor"), String(localized: "The compiler")]
        return Section {
            DataChartBlock(title: String(localized: "Hadiths by whose words they are"),
                           note: String(localized: "Each chain rises from the compiler to the one whose words the report ends with. Marfoo‘: raised to the Prophet ﷺ. Mawqoof: stopped at a Companion. MaqToo‘: cut off at a Successor or someone later. It names the speaker, not the strength of the chain. \(numbers.unplaced.formatted()) more are not placed. Tap one to see its hadiths.")) {
                HadithKindPicture(columns: columns, accent: appearance.accent, rungs: rungs) { door = .kind($0) }
            }
        } header: {
            Text("WHOSE WORDS")
        }
    }

    @ViewBuilder
    private func chainsSection(_ numbers: HadithNumbers) -> some View {
        let total = numbers.chains.reduce(0) { $0 + $1.count }
        if total > 0 {
            Section {
                DataChartBlock(title: String(localized: "Hadiths with three chains or more, by how many"),
                               note: String(localized: "\(total.formatted()) hadiths came down by three different chains or more; the most by \(numbers.mostChains) chains.")) {
                    DataColumnChart(bars: numbers.chains.map { entry in
                        DataBar(id: entry.label, label: entry.label, value: Double(entry.count),
                                spoken: HadithShare.adding(to: String(localized: "\(entry.count) hadiths"), entry.count, of: total))
                    }, xTitle: String(localized: "Chains"))
                }
            } header: {
                Text("MOST CHAINS")
            }
        }
    }

    // MARK: Narrators

    private func ringsSection(_ numbers: HadithNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Every narrator, generation by generation"),
                           note: String(localized: "Each dot is one of the \(numbers.narrators.count.formatted()) narrators the chains place, in the ring of their generation round the Prophet ﷺ: the Companions nearest, the Successors next, and so on out to the compilers' teachers. The more narrations, the bigger the dot. Names are counted as the chains write them. Slide a finger over the rings to read each narrator, and tap one to open the narrator's page.")
                               + " " + String(localized: "\(numbers.unplacedNarrators.formatted()) more, whose chains never reach him, have no ring.")) {
                NarratorRings(narrators: numbers.narrators, accent: appearance.accent) { door = .narrator($0) }
            }
        } header: {
            Text("EVERY NARRATOR")
        }
    }

    private func generationSection(_ numbers: HadithNumbers) -> some View {
        let total = numbers.generations.reduce(0) { $0 + $1.count }
        return Section {
            DataChartBlock(title: String(localized: "Narrators by generation"),
                           note: String(localized: "1 is the Companions, 2 the Successors, and so on down to the compilers' teachers. A narrator stands where his chains most often put him. \(numbers.unplacedNarrators.formatted()) whose chains never reach the Prophet ﷺ are left out.")) {
                DataColumnChart(bars: numbers.generations.map { entry in
                    DataBar(id: "\(entry.generation)", label: "\(entry.generation)", value: Double(entry.count),
                            spoken: HadithShare.adding(to: String(localized: "\(HadithNarratorGeneration.title(entry.generation)): \(entry.count) narrators"),
                                                       entry.count, of: total))
                }, xTitle: String(localized: "Generation"))
            }
        } header: {
            Text("NARRATORS")
        }
    }

    @ViewBuilder
    private func companionsSection(_ numbers: HadithNumbers) -> some View {
        if let first = numbers.companions.first {
            Section {
                DataChartBlock(title: String(localized: "The Companions who narrated most"),
                               note: String(localized: "The \(numbers.companions.count) Companions named in the most narrations, each bubble as large as the narrations whose chains name them; \(first.narrator.displayName) leads with \(first.narrator.narrations.formatted()). Names are counted as the chains write them. Slide a finger over the bubbles to read each, and tap one to open the page.")
                                   + (first.narrator.beside.map { " " + $0 } ?? "")) {
                    CompanionBubbles(bubbles: numbers.companions, aspect: numbers.companionsAspect, accent: appearance.accent) {
                        door = .narrator($0)
                    }
                }
            } header: {
                Text("THE COMPANIONS")
            }
        }
    }

    private func narratorsSection(_ numbers: HadithNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "The ten names in the most narrations")) {
                DataRowChart(bars: numbers.topNarrators.map { entry in
                    DataBar(id: "\(entry.id)", label: entry.name, value: Double(entry.narrations),
                            spoken: String(localized: "\(entry.narrations) narrations"))
                }, emphasized: 3, select: { bar in
                    // Every bar opens its narrator, not only the three rows under the chart.
                    if let id = Int(bar.id) { door = .narrator(id) }
                })
            }
            ForEach(numbers.topNarrators.prefix(3), id: \.id) { entry in
                Button {
                    door = .narrator(entry.id)
                } label: {
                    SettingsRowLabel(title: entry.name, systemImage: "person.text.rectangle",
                                     subtitle: String(localized: "\(entry.narrations) narrations"), showsChevron: true)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("MOST NARRATIONS")
        } footer: {
            Text("Names are counted as the chains write them, so one man written two ways is two rows.")
        }
    }
}

#endif
