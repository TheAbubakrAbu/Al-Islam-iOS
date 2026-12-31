#if os(iOS)
import SwiftUI

// Two more ways through the shelf, both built on the packs the Hadith tab already carries:
//
//  * Browse by topic: 331 narrations from Bukhari, Muslim, Abu Dawud and at-Tirmidhi, each given
//    a title and filed under one of 21 subjects in seven lanes, so one subject can be read as
//    Bukhari words it, next to Muslim, next to Tirmidhi. Tilawa's curation (Jamil Hammoudeh, with
//    permission); only the citations ship (Scripts/build_hadith_topics.py -> HadithTopics.json.xz)
//    and the text is this app's own.
//  * History: what was opened, grouped by day; the daily hadith of earlier days; where each book
//    was left; and the searches worth running again.
//
// (Folders, a third shelf inside the bookmarks, were removed on 2026-09-07: bookmarks alone are
// the whole filing system now.)

// MARK: - Topic library

struct HadithTopicEntry: Identifiable {
    let id: String
    let title: String
    let topic: String
    let lane: String
    let slug: String
    let citation: String
    let tags: [String]
    let rank: Int

    /// "1923" -> (1923, nil); "35a" -> (35, "a"); "1211aa" -> (1211, "aa").
    var citationParts: (number: Int, suffix: String?) {
        HadithCitation.parts(citation)
    }
}

struct HadithTopic: Identifiable {
    let id: String
    let label: String
    let subtitle: String
    let lane: String
    /// A lane with no subjects of its own, opened as one: Popular, whose 26 narrations are each filed
    /// under a subject of another lane. Its narrations are the lane's, not a subject's.
    var isWholeLane = false
}

struct HadithLane: Identifiable {
    let id: String
    let label: String
    let subtitle: String
}

extension HadithTopic {
    /// The painting on the topic's tile and across its own page (2026-12-30): the place or the thing it is about,
    /// and a quiet place where that is not to be drawn (the Hereafter, what Allah says of Himself).
    var scene: String { Self.scenes[id] ?? "library" }

    private static let scenes: [String: String] = [
        "popular": "lanterns",
        "dhikr": "beads", "dua": "dawn", "protection": "fortress",
        "character": "meadow", "mercy": "orchard", "community": "majlis",
        "purification": "ablution", "prayer": "prayerMat", "quran": "openMushaf", "fasting": "datesAndWater", "hajj": "kaabahDay",
        "intention": "morningWindow", "faith": "olives", "taqwa": "forkRoads", "knowledge": "studyDesk", "hope": "rainMercy",
        "hereafter": "lastLight", "qudsi": "nightSky",
        "family": "homeDoor", "charity": "coins", "trade": "market",
    ]
}

final class HadithTopicsStore: @unchecked Sendable {
    static let shared = HadithTopicsStore()

    static var packURL: URL? {
        Bundle.main.url(forResource: "HadithTopics", withExtension: "json.xz", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithTopics", withExtension: "json.xz", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithTopics", withExtension: "json.xz")
    }

    static let isBundled: Bool = packURL != nil

    private struct Library {
        let lanes: [HadithLane]
        let topics: [HadithTopic]
        let entries: [HadithTopicEntry]
    }

    private let lock = NSLock()
    private var library: Library?
    private var loadFailed = false

    private init() {}

    private func loaded() -> Library? {
        lock.lock()
        if let library { lock.unlock(); return library }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()
        let parsed = Self.load()
        lock.lock(); defer { lock.unlock() }
        if let library { return library }
        if let parsed {
            library = parsed
            return parsed
        }
        loadFailed = true
        return nil
    }

    var lanes: [HadithLane] { loaded()?.lanes ?? [] }
    var topics: [HadithTopic] { loaded()?.topics ?? [] }
    var entries: [HadithTopicEntry] { loaded()?.entries ?? [] }

    func topics(inLane lane: String) -> [HadithTopic] { topics.filter { $0.lane == lane } }

    /// The rows a lane lists: its subjects, or, for a lane with none (Popular), the lane itself as one
    /// row (Abu, 2026-12-08: "what is pills 26 what is that": Popular showed its count over nothing,
    /// with no way in to the narrations it counted).
    func rows(inLane lane: HadithLane) -> [HadithTopic] {
        let own = topics(inLane: lane.id)
        guard own.isEmpty, entries.contains(where: { $0.lane == lane.id }) else { return own }
        return [HadithTopic(id: lane.id, label: lane.label, subtitle: lane.subtitle, lane: lane.id, isWholeLane: true)]
    }

    /// A subject by id, or a lane listed as one (`rows(inLane:)`).
    func topic(id: String) -> HadithTopic? {
        if let topic = topics.first(where: { $0.id == id }) { return topic }
        return lanes.first(where: { $0.id == id }).flatMap { rows(inLane: $0).first { $0.isWholeLane } }
    }

    /// The library's narration and subject counts if it is parsed, else nil (and the parse is
    /// kicked off-main): the Hadith tab's door reads this in its body, which must never parse.
    var countsIfLoaded: (entries: Int, topics: Int)? {
        lock.lock()
        let library = library
        let failed = loadFailed
        lock.unlock()
        if let library { return (library.entries.count, library.topics.count) }
        if failed { return nil }
        DispatchQueue.global(qos: .utility).async { _ = self.loaded() }
        return nil
    }
    func entries(inTopic topic: String) -> [HadithTopicEntry] {
        entries.filter { $0.topic == topic }.sorted { $0.rank < $1.rank }
    }
    /// What a row opens: a subject's narrations, or a whole lane's.
    func entries(for topic: HadithTopic) -> [HadithTopicEntry] {
        guard topic.isWholeLane else { return entries(inTopic: topic.id) }
        return entries.filter { $0.lane == topic.lane }.sorted { $0.rank < $1.rank }
    }
    func count(for topic: HadithTopic) -> Int {
        topic.isWholeLane ? entries.filter { $0.lane == topic.lane }.count : count(inTopic: topic.id)
    }
    func count(inTopic topic: String) -> Int { entries.filter { $0.topic == topic }.count }
    /// A lane header's count: every narration its rows open, so it is the sum of the pills under it.
    /// It counted the narrations FILED in the lane before, which left out the Popular ones each
    /// subject also lists (Adhkar & Dua read 44 over rows of 17, 17 and 14).
    func count(inLane lane: HadithLane) -> Int {
        let laneRows = rows(inLane: lane)
        if let whole = laneRows.first(where: \.isWholeLane) { return count(for: whole) }
        let ids = Set(laneRows.map(\.id))
        return entries.filter { ids.contains($0.topic) }.count
    }

    private static func load() -> Library? {
        PackTrace.measure("HadithTopics") { () -> (result: Library?, bytes: Int) in
            guard let url = packURL, let blob = try? Data(contentsOf: url),
                  let json = SolidPack.xzDecompress(blob) else { return (nil, 0) }
            return (parse(json), json.count)
        }
    }

    private static func parse(_ json: Data) -> Library? {
        guard let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return nil }
        let lanes = (root["lanes"] as? [[String: Any]] ?? []).compactMap { row -> HadithLane? in
            guard let id = row["id"] as? String, let label = row["label"] as? String else { return nil }
            return HadithLane(id: id, label: label, subtitle: row["subtitle"] as? String ?? "")
        }
        let topics = (root["topics"] as? [[String: Any]] ?? []).compactMap { row -> HadithTopic? in
            guard let id = row["id"] as? String, let label = row["label"] as? String else { return nil }
            return HadithTopic(id: id, label: label, subtitle: row["subtitle"] as? String ?? "",
                               lane: row["lane"] as? String ?? "")
        }
        let entries = (root["entries"] as? [[String: Any]] ?? []).compactMap { row -> HadithTopicEntry? in
            guard let id = row["id"] as? String, let slug = row["slug"] as? String,
                  let citation = row["citation"] as? String else { return nil }
            return HadithTopicEntry(id: id, title: row["title"] as? String ?? "",
                                    topic: row["topic"] as? String ?? "", lane: row["lane"] as? String ?? "",
                                    slug: slug, citation: citation, tags: row["tags"] as? [String] ?? [],
                                    rank: row["rank"] as? Int ?? 0)
        }
        guard !entries.isEmpty else { return nil }
        return Library(lanes: lanes, topics: topics, entries: entries)
    }
}

/// The library's front: seven lanes, each listing its subjects with a count.
/// Browse by Topic and the Hadith Encyclopedia as one screen behind a segmented switch (Abu,
/// 2026-12-01: "Merge topics and encyclopedia similar to how Quran does it"): the Quran tab's Topics
/// holds its four corpora the same way (`ThemesBrowseView`). Until then the two were capsules of their
/// own under the summary. The switch is pinned under the bar, never a row of the list, so changing
/// corpus from deep in one does not mean scrolling back up; it shows only where both packs ship.
struct HadithTopicsHubView: View {
    private let settings = Settings.shared

    enum Family: String, CaseIterable, Identifiable {
        case topics, encyclopedia
        var id: String { rawValue }

        var title: String {
            switch self {
            case .topics: return String(localized: "Topics")
            case .encyclopedia: return String(localized: "Encyclopedia")
            }
        }

        var isBundled: Bool {
            switch self {
            case .topics: return HadithTopicsStore.isBundled
            case .encyclopedia: return HadeethEncStore.isBundled
            }
        }
    }

    @State private var family: Family

    init(family: Family = .topics) {
        _family = State(initialValue: family.isBundled ? family : (Family.allCases.first { $0.isBundled } ?? family))
    }

    var body: some View {
        Group {
            switch family {
            case .topics: HadithTopicsView()
            case .encyclopedia: HadeethEncView(navigationTitleOverride: String(localized: "Browse by Topic"))
            }
        }
        // Ten points of air, so the painting the page opens on does not touch the switch.
        .safeAreaInset(edge: .top, spacing: 10) {
            if Family.allCases.allSatisfy(\.isBundled) {
                Picker("Corpus", selection: $family) {
                    ForEach(Family.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: family) { _ in settings.hapticFeedback() }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .heldToReadingColumn()
                .background(.ultraThinMaterial)
                .overlay(Divider(), alignment: .bottom)
            }
        }
    }
}

struct HadithTopicsView: View {

    private let store = HadithTopicsStore.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The topic a tile opens. One push for the grid: a link in each tile would open every tile of its row.
    @State private var opened: HadithTopic?

    #if DEBUG
    /// "-openHadithTopic <id>": that subject pushed as the library appears, for screenshots.
    @State private var debugOpenTopic = false
    private static var debugTopicID: String? {
        guard let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-openHadithTopic"),
              ProcessInfo.processInfo.arguments.indices.contains(idx + 1) else { return nil }
        return ProcessInfo.processInfo.arguments[idx + 1]
    }
    #endif

    var body: some View {
        let _ = RenderCounter.hit("HadithTopicsView")
        List {
            Group {
                // The library's front as the Islam resources' hero card (Abu, 2026-10-03: "make it
                // pretty like pillars and beliefs"), from the words the old icon card carried.
                ResourceHeroSection(ResourceHero(
                    eyebrow: String(localized: "BROWSE BY TOPIC"),
                    systemImage: "square.grid.2x2.fill",
                    headline: String(localized: "The same subject across the books"),
                    message: String(localized: "\(store.entries.count) narrations from Bukhari, Muslim, Abu Dawud and at-Tirmidhi, each with a title, filed under \(store.topics.count) subjects. Open one to read how each collection words it.")
                ).scene("library").folding(.message))

                ForEach(store.lanes) { lane in
                    Section(header: laneHeader(lane)) {
                        let topics = store.rows(inLane: lane)
                        if topics.count == 1 {
                            ForEach(topics) { topic in
                                NavigationLink(destination: LazyDestination { HadithTopicView(topic: topic) }) { row(topic) }
                            }
                        } else {
                            tiles(topics)
                        }
                    }
                }

                Section(footer:
                    Text("Curated by Jamil Hammoudeh for Tilawa and used with permission. The narrations themselves are this app's own, from the same open dataset every collection here comes from.")
                ) { EmptyView() }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Browse by Topic")
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $opened) { HadithTopicView(topic: $0) }
        #if DEBUG
        .debugPushDestination(isPresented: $debugOpenTopic) {
            if let id = Self.debugTopicID, let topic = store.topic(id: id) {
                HadithTopicView(topic: topic)
            }
        }
        .onAppear {
            if Self.debugTopicID != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpenTopic = true }
            }
        }
        #endif
    }

    /// A lane's subjects as painted tiles, three across as Hisn al-Muslim's shelves are.
    private func tiles(_ topics: [HadithTopic]) -> some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 2 : 3
        let wide = dynamicTypeSize.isAccessibilitySize ? nil : WideColumns(6, tile: 108)
        let chunk = tileGridChunk(columns: columns, wide: wide?.count ?? 0)
        return ForEach(Array(stride(from: 0, to: topics.count, by: chunk)), id: \.self) { start in
            SummaryTileGrid(columns: columns, wide: wide) {
                ForEach(topics[start..<min(start + chunk, topics.count)]) { topic in
                    DuaShelfTile(title: topic.label.localizedDisplay, systemImage: "square.grid.2x2.fill",
                                 caption: topic.subtitle.localizedDisplay, count: store.count(for: topic), scene: topic.scene) {
                        if opened == nil { opened = topic }
                    }
                }
            }
            .tileGridChunkRow(start: start, count: topics.count, chunk: chunk)
        }
    }

    /// A lane of one: its painting beside what is in it.
    private func row(_ topic: HadithTopic) -> some View {
        HStack(spacing: 12) {
            SceneThumb(scene: topic.scene).frame(width: 96)
            VStack(alignment: .leading, spacing: 2) {
                Text(topic.label.localizedDisplay)
                    .font(.subheadline.weight(.semibold))
                if topic.isWholeLane {
                    // The header above already says what the lane is; the row names what is in it, in the
                    // titles its page shows.
                    Text(verbatim: store.entries(for: topic).map(\.title).joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                } else {
                    Text(topic.subtitle.localizedDisplay)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            CountPill(count: store.count(for: topic))
        }
        .padding(.vertical, 2)
    }

    private func laneHeader(_ lane: HadithLane) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            // The count as the pill every counted header wears (a bare number until 2026-10-26).
            SectionHeaderLine(lane.label.localizedDisplay.localizedUppercase) {
                CountPill(count: store.count(inLane: lane))
            }
            Text(lane.subtitle.localizedDisplay)
                .font(.caption2)
                .textCase(nil)
                .foregroundStyle(.secondary)
        }
    }
}

/// One subject: its narrations grouped by collection, in the Hadith tab's own rows, each with the
/// title the library gave it.
struct HadithTopicView: View {
    @Environment(\.appearance) private var appearance

    let topic: HadithTopic

    private struct Resolved: Identifiable {
        let entry: HadithTopicEntry
        let book: HadithCatalogBook
        let data: HadithBookData
        let hadith: HadithBookData.Hadith
        var id: String { entry.id }
    }

    @State private var resolved: [Resolved] = []
    @State private var loading = true

    /// The lane this subject is filed under, as the index's section header names it.
    private var laneLabel: String {
        // A whole lane is its own headline, so the eyebrow names the library instead.
        guard !topic.isWholeLane else { return String(localized: "BROWSE BY TOPIC") }
        return (HadithTopicsStore.shared.lanes.first(where: { $0.id == topic.lane })?.label.localizedDisplay ?? String(localized: "Browse by Topic")).localizedUppercase
    }

    private static let bookOrder = ["bukhari", "muslim", "abudawud", "tirmidhi"]

    private var groups: [(book: HadithCatalogBook, rows: [Resolved])] {
        var byBook: [String: [Resolved]] = [:]
        for row in resolved { byBook[row.book.slug, default: []].append(row) }
        return Self.bookOrder.compactMap { slug in
            guard let rows = byBook[slug], let book = rows.first?.book else { return nil }
            return (book, rows)
        }
    }

    var body: some View {
        let _ = RenderCounter.hit("HadithTopicView")
        ScrollViewReader { proxy in
        List {
            Group {
                // The subject's own hero, its lane over it the way the index groups it (2026-10-03).
                ResourceHeroSection(ResourceHero(
                    eyebrow: laneLabel,
                    systemImage: "square.grid.2x2.fill",
                    headline: topic.label.localizedDisplay,
                    message: topic.subtitle.localizedDisplay
                ).scene(topic.scene).folding(.message))

                if loading {
                    Section {
                        LoadingRows(symbol: "book.closed")
                    }
                } else {
                    // Which books it comes from, a tap on one going to it: a subject may run to a hundred
                    // narrations before the second book begins.
                    if groups.count > 1 {
                        Section {
                            DataChartBlock(title: String(localized: "By Book"), note: String(localized: "Tap a book to go to its hadiths.")) {
                                DataRowChart(bars: groups.map { group in
                                    DataBar(id: group.book.slug, label: group.book.displayTitle, value: Double(group.rows.count),
                                            spoken: group.rows.count == 1 ? String(localized: "\(group.rows.count) hadith") : String(localized: "\(group.rows.count) hadiths"))
                                }, select: { bar in
                                    guard let first = groups.first(where: { $0.book.slug == bar.id })?.rows.first else { return }
                                    withAnimation(.easeInOut) { proxy.scrollTo(first.id, anchor: .top) }
                                })
                            }
                        }
                    }

                    ForEach(groups, id: \.book.slug) { group in
                        Section(header: SectionPillHeader(title: group.book.displayTitle.localizedUppercase, count: group.rows.count)) {
                            ForEach(group.rows) { row in
                                // Lazy: an eager destination built a `HadithChapterView` per visible
                                // row, whose init slices the chapter and checks its text blocks.
                                NavigationLink(destination: LazyDestination { destination(for: row) }) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(row.entry.title)
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(appearance.accent)
                                        HadithRow(book: row.book, hadith: row.hadith, compact: true).equatable()
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        }
        .navigationTitle(topic.label.localizedDisplay)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await resolve()
        }
    }

    /// The narration in its chapter (scrolled to it), or by reference when the chapter is unknown.
    @ViewBuilder
    private func destination(for row: Resolved) -> some View {
        if let chapter = row.data.chapters.first(where: { $0.id == row.hadith.chapterId }) {
            HadithChapterView(book: row.book, bookData: row.data, chapter: chapter, scrollToHadithId: row.hadith.idInBook)
        } else {
            HadithReferenceView(book: row.book, chapter: nil, hadith: row.entry.citationParts.number, suffix: row.entry.citationParts.suffix)
        }
    }

    private func resolve() async {
        let entries = HadithTopicsStore.shared.entries(for: topic)
        var books: [String: (HadithCatalogBook, HadithBookData)] = [:]
        var rows: [Resolved] = []
        for entry in entries {
            if books[entry.slug] == nil,
               let book = HadithCatalogBook.all.first(where: { $0.slug == entry.slug }),
               let data = await HadithStore.shared.openOffMain(book) {
                books[entry.slug] = (book, data)
            }
            guard let (book, data) = books[entry.slug] else { continue }
            let parts = entry.citationParts
            guard let hadith = data.hadith(referenced: parts.number, suffix: parts.suffix) else { continue }
            rows.append(Resolved(entry: entry, book: book, data: data, hadith: hadith))
        }
        // The first two screens' text blocks, inflated off the main actor before the rows show, so
        // no row body decodes one on the main thread ("HADITH BLOCK ... MAIN").
        let warm = Array(rows.prefix(20))
        await withTaskGroup(of: Void.self) { group in
            for row in warm where row.hadith.row >= 0 {
                let data = row.data
                let index = row.hadith.row
                group.addTask(priority: .userInitiated) { data.prewarmText(rows: index..<(index + 1)) }
            }
        }
        resolved = rows
        loading = false
    }
}

// MARK: - History

/// A recent search tapped in History: the term travels back to the tab root, which searches it
/// after the pop (the Quran tab's history chips sit on the root itself and need no relay).
@MainActor
final class HadithSearchHandoff: ObservableObject {
    static let shared = HadithSearchHandoff()
    private init() {}

    @Published var pendingTerm: String?
}

/// Everything the reader has been through in the Hadith section, on one page. The groups are
/// derived once per change of the viewed log or the last-read table (a formatter per entry per
/// body before), and the rows push lazily.
struct HadithHistoryView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var viewedLog = HadithStore.shared.viewedLog
    @Environment(\.dismiss) private var dismiss

    private struct DayGroup: Equatable {
        /// "READ · TODAY" (`historyDayGroups`, the Quran History's headers).
        let title: String
        let rows: [HadithStore.ViewedEntry]
    }

    private struct Derived: Equatable {
        var viewedByDay: [DayGroup] = []
        var daily: [HadithStore.DailyHadithEntry] = []
        var leftOff: [HadithLastRead] = []
        var isEmpty: Bool { viewedByDay.isEmpty && daily.isEmpty && leftOff.isEmpty }
    }
    /// Derived once at construction (the log and the last-read table are in memory by then) and
    /// again only when either publishes a different value: one body per open.
    @State private var derived: Derived

    init() {
        HadithStore.shared.viewedLog.loadIfNeeded()
        _derived = State(initialValue: Self.derive(entries: HadithStore.shared.viewedLog.entries))
    }

    private func refresh() {
        let next = Self.derive(entries: viewedLog.entries)
        if next != derived { derived = next }
    }

    private static func derive(entries: [HadithStore.ViewedEntry]) -> Derived {
        var next = Derived()
        next.viewedByDay = historyDayGroups(entries, date: \.viewedAt).map { DayGroup(title: $0.title, rows: $0.entries) }
        next.daily = HadithStore.loadDailyHistory()
        next.leftOff = HadithStore.shared.lastReadByBook.values.sorted { $0.timestamp > $1.timestamp }
        return next
    }

    var body: some View {
        let _ = RenderCounter.hit("HadithHistoryView")
        let daily = derived.daily
        let leftOff = derived.leftOff
        let searches = settings.hadithSearchHistory

        List {
            Group {
                // What the screen is, said here rather than as a caption on the door that opens it
                // (Abu, 2026-09-07). The article kit's lead card since 2026-10-03, the way the Pillars
                // & Beliefs pages open.
                Section {
                    ArticleLead(String(localized: "Everything this tab remembers: the hadiths you opened, the daily hadith of earlier days, where you left each book, and your recent searches. Tap any of them to open it."),
                                eyebrow: String(localized: "IN SHORT"))
                }

                if derived.isEmpty, searches.isEmpty {
                    Section {
                        EmptyStateView("Nothing yet. Open a hadith, leave a book part-read or run a search, and it collects here.",
                                       symbol: "clock.arrow.circlepath", size: .page)
                    }
                }

                // What you read, a section per day with the time on each row ("READ · TODAY"), the
                // Quran History's grammar (2026-12-13; "OPENED · DEC 13, 2026" without times until then).
                ForEach(derived.viewedByDay, id: \.title) { group in
                    Section(header: Text(group.title)) {
                        ForEach(Self.inKnownBooks(group.rows, slug: \.slug), id: \.entry.id) { row in
                            let entry = row.entry
                            historyRow(book: row.book, idInBook: entry.idInBook,
                                       reference: HadithCatalogBook.displayReference(stored: entry.reference, slug: entry.slug),
                                       arabic: entry.arabicPreview, english: entry.englishPreview, chapterId: entry.chapterId,
                                       time: entry.viewedAt)
                        }
                    }
                }

                if !leftOff.isEmpty {
                    Section(header: Text("WHERE YOU LEFT OFF")) {
                        ForEach(Self.inKnownBooks(leftOff, slug: \.slug), id: \.entry.slug) { row in
                            let entry = row.entry
                            historyRow(book: row.book, idInBook: entry.idInBook,
                                       reference: HadithCatalogBook.displayReference(stored: entry.reference, slug: entry.slug),
                                       arabic: entry.arabicPreview, english: entry.englishPreview, chapterId: entry.chapterId)
                        }
                    }
                }

                if !daily.isEmpty {
                    Section(header: Text("HADITH OF THE DAY, EARLIER")) {
                        // Newest first, today on top, as the Quran's list runs (2026-12-13): the store
                        // saves the days newest first, and a `reversed()` here put today at the bottom.
                        ForEach(Self.inKnownBooks(Array(daily.prefix(30)), slug: \.slug), id: \.entry.dayKey) { row in
                            let entry = row.entry
                            // The day as a caption over the row, in the Quran history's date style
                            // ("Dec 12, 2026"); it was the raw "· 2026-12-12" after the reference.
                            historyRow(book: row.book, idInBook: entry.idInBook,
                                       reference: HadithCatalogBook.displayReference(stored: entry.reference, slug: entry.slug),
                                       arabic: entry.arabicPreview, english: entry.englishPreview, chapterId: nil,
                                       caption: Self.dayCaption(entry.dayKey))
                        }
                    }
                }

                if !searches.isEmpty {
                    Section(header: Text("RECENT SEARCHES")) {
                        ForEach(searches, id: \.self) { term in
                            Button {
                                settings.hapticFeedback()
                                HadithSearchHandoff.shared.pendingTerm = term
                                dismiss()
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "magnifyingglass")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(term)
                                        .font(.subheadline)
                                        .foregroundColor(.primary)
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
        // Both arrive BEFORE the value they announce is stored, and `refresh` reads the stored one: the
        // page ran one change behind, a cleared history still listing its rows (2026-12-25).
        .onReceive(viewedLog.$entries) { _ in DispatchQueue.main.async { refresh() } }
        .onReceive(HadithStore.shared.$lastReadByBook) { _ in DispatchQueue.main.async { refresh() } }
    }

    /// Each entry beside its book, an entry of a book the catalog no longer carries left out. Found
    /// here, before the ForEach, so a row is never an `if let`: a row that may be nothing is one the
    /// List has to build to count, and it re-inserted this page's rows after every scroll (see
    /// `OneRow`; 24 of a day's 32 rows, measured 2026-11-18).
    private static func inKnownBooks<Entry>(_ entries: [Entry], slug: KeyPath<Entry, String>) -> [(entry: Entry, book: HadithCatalogBook)] {
        entries.compactMap { entry in
            HadithCatalogBook.bySlug[entry[keyPath: slug]].map { (entry: entry, book: $0) }
        }
    }

    /// `time`: the row sits under its day's header, so the clock time is the whole "when" (the Quran
    /// History rows' line over the reference).
    /// "Dec 12, 2026" for a daily day key ("2026-12-12"): the Quran history's AYAH OF THE DAY,
    /// EARLIER captions (`QuranHistoryView.dayFormatter`, medium date, no time).
    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    static func dayCaption(_ dayKey: String) -> String {
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        guard parts.count == 3,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
        else { return dayKey.localizedDigits }
        return dayFormatter.string(from: date)
    }

    private func historyRow(book: HadithCatalogBook, idInBook: Int, reference: String, arabic: String, english: String,
                            chapterId: Int?, time: Date? = nil, caption: String? = nil) -> some View {
        NavigationLink(destination: LazyDestination {
            HadithHistoryDestination(book: book, idInBook: idInBook, chapterId: chapterId)
        }) {
            VStack(alignment: .leading, spacing: 4) {
                if let caption {
                    Text(verbatim: caption)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let time {
                    Text(formatHistoryTime(time))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(reference)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
                if settings.showHadithArabic, !arabic.isEmpty {
                    Text(HadithTashkeel.name(arabic))
                        .font(settings.useFontArabic ? Font.arabic(settings.nonQuranArabicFontName, size: 17) : .body)
                        .arabicFontDesign(custom: settings.useFontArabic && settings.nonQuranArabicFontName != Settings.systemArabicFontName)
                        .lineLimit(2)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // The right edge in the Arabic interface too (`.trailing` is right only
                        // left to right).
                        .environment(\.layoutDirection, .leftToRight)
                }
                if settings.showHadithEnglish, !english.isEmpty {
                    Text(english)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        // English content keeps the left edge in the Arabic interface.
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .leftToRightContent()
                }
            }
            .padding(.vertical, 2)
        }
    }
}

/// Lands in the chapter scrolled to the hadith once the book is open; the reference view until then.
private struct HadithHistoryDestination: View {
    let book: HadithCatalogBook
    let idInBook: Int
    let chapterId: Int?

    @State private var data: HadithBookData?

    var body: some View {
        Group {
            if let data, let hadith = data.hadith(numbered: idInBook),
               let chapter = data.chapters.first(where: { $0.id == (chapterId ?? hadith.chapterId) }) {
                HadithChapterView(book: book, bookData: data, chapter: chapter, scrollToHadithId: idInBook)
            } else if data != nil {
                HadithReferenceView(book: book, chapter: nil, hadith: idInBook, suffix: nil, byRowNumber: true)
            } else {
                LoadingPage(symbol: "book.closed")
            }
        }
        .task {
            data = await HadithStore.shared.openOffMain(book)
        }
    }
}
#endif
