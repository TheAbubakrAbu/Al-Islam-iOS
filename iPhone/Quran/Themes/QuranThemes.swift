#if os(iOS)
import SwiftUI
import Compression

// Browse by Theme + surah outlines, ported from Tilawa (by Jamil Hammoudeh) with permission.
//
// Two packs, both built by Scripts/build_quran_themes.py and gated by
// Scripts/verify_quran_themes.py:
//   * ThematicTopics.json.xz - the QSAC corpus (CC BY 4.0): 323 topics, each carrying a
//     description, a domain, and the ayahs it annotates. Backs the Browse by Theme sheet.
//   * SurahSections.json.xz - Quranpedia's passage outlines per surah. Surfaced as a
//     synthetic "Outline" source inside the existing About this Surah sheet, so it inherits
//     that sheet's picker, search, and text handling for free.

// MARK: - Topics store

struct ThemeTopic: Identifiable {
    let id: String
    let name: String
    let description: String
    let domain: String
    let category: String
    /// "surah:ayah" keys, in the corpus's order.
    let ayahs: [String]
    /// The QUL pack's Arabic name, where it has one (empty for the English-only corpus).
    var arabicName: String = ""

    /// The name a reader sees: the Arabic one in an Arabic interface when there is one. DISPLAY only:
    /// search, ranking and ids keep `name`.
    var displayName: String { AppLanguage.isArabicScript && !arabicName.isEmpty ? arabicName : name }

    /// True when `displayName` is English (the line reads left to right inside the Arabic interface).
    var displaysEnglish: Bool { displayName == name }
}

final class ThematicTopicsStore: @unchecked Sendable {
    static let shared = ThematicTopicsStore()
    private init() {}

    private let lock = NSLock()
    private var cached: [ThemeTopic]?
    /// The grouped browse list, built once. The topics never change after load, and the browse screen's
    /// body used to re-group all 323 of them (dictionary + order walk) on every render pass.
    private var groupedCache: [(domain: String, topics: [ThemeTopic])]?
    /// ayah key → indices into `topics()`, built once on first use (the insights card under an ayah).
    private var byAyahCache: [String: [Int]]?
    private var loadFailed = false

    static let isBundled: Bool = ThemesPack.url("ThematicTopics") != nil

    /// All topics in corpus order, or [] if the pack is missing/corrupt.
    func topics() -> [ThemeTopic] {
        lock.lock()
        if let cached { lock.unlock(); return cached }
        if loadFailed { lock.unlock(); return [] }
        lock.unlock()

        let parsed = Self.load()
        lock.lock(); defer { lock.unlock() }
        if let cached { return cached }
        if let parsed {
            cached = parsed
            return parsed
        }
        loadFailed = true
        return []
    }

    /// Topics grouped for the browse list, preserving domain order of first appearance. Memoized -
    /// the corpus is immutable after load, so the grouping is computed exactly once.
    func topicsByDomain() -> [(domain: String, topics: [ThemeTopic])] {
        lock.lock()
        if let groupedCache { lock.unlock(); return groupedCache }
        lock.unlock()

        var order: [String] = []
        var groups: [String: [ThemeTopic]] = [:]
        for topic in topics() {
            let domain = topic.domain.isEmpty ? String(localized: "Other") : topic.domain
            if groups[domain] == nil { order.append(domain) }
            groups[domain, default: []].append(topic)
        }
        let grouped = order.map { ($0, groups[$0] ?? []) }

        lock.lock(); defer { lock.unlock() }
        // Don't cache the empty answer a missing/corrupt pack produces via `topics()` - `loadFailed`
        // already remembers that case, and caching [] here would also freeze an early call that raced
        // the pack load.
        if groupedCache == nil, !grouped.isEmpty { groupedCache = grouped }
        return groupedCache ?? grouped
    }

    /// Every topic annotating this ayah, in corpus order.
    func topics(forSurah surah: Int, ayah: Int) -> [ThemeTopic] {
        let all = topics()
        guard !all.isEmpty else { return [] }
        lock.lock()
        if byAyahCache == nil {
            var index: [String: [Int]] = [:]
            for (offset, topic) in all.enumerated() {
                for key in topic.ayahs { index[key, default: []].append(offset) }
            }
            byAyahCache = index
        }
        let hits = byAyahCache?["\(surah):\(ayah)"] ?? []
        lock.unlock()
        return hits.compactMap { all.indices.contains($0) ? all[$0] : nil }
    }

    /// Topics whose name, category or description carries the query, exact names first.
    func search(_ query: String, limit: Int = 12) -> [ThemeTopic] {
        let settings = Settings.shared
        let folded = settings.cleanSearch(query, whitespace: true)
        guard folded.count >= 2 else { return [] }
        let all = topics()
        // Per body pass while the Quran search has a query (Phase 10.8): the three folds per topic are
        // computed once per load, and the last answer is kept.
        lock.lock()
        if let memo = searchMemo, memo.folded == folded, memo.limit == limit { lock.unlock(); return memo.hits }
        if foldedTopics == nil || foldedTopics?.count != all.count {
            foldedTopics = all.map { (name: settings.cleanSearch($0.name), category: settings.cleanSearch($0.category),
                                     description: settings.cleanSearch($0.description)) }
        }
        let folds = foldedTopics ?? []
        lock.unlock()
        let spellings = LatinSpelling.alternatives(of: folded)
        var hits: [(topic: ThemeTopic, name: String)] = []
        for (index, topic) in all.enumerated() where folds.indices.contains(index) {
            let fold = folds[index]
            if fold.name.containsAny(of: spellings) || fold.category.containsAny(of: spellings)
                || fold.description.containsAny(of: spellings) {
                hits.append((topic, fold.name))
            }
        }
        hits.sort { a, b in
            let an = a.name, bn = b.name
            let aExact = spellings.contains(an), bExact = spellings.contains(bn)
            if aExact != bExact { return aExact }
            let aPrefix = an.hasPrefix(folded), bPrefix = bn.hasPrefix(folded)
            if aPrefix != bPrefix { return aPrefix }
            return a.topic.ayahs.count > b.topic.ayahs.count
        }
        let result = Array(hits.prefix(limit).map(\.topic))
        lock.lock()
        if !all.isEmpty { searchMemo = (folded, limit, result) }
        lock.unlock()
        return result
    }

    private var foldedTopics: [(name: String, category: String, description: String)]?
    private var searchMemo: (folded: String, limit: Int, hits: [ThemeTopic])?

    private static func load() -> [ThemeTopic]? {
        guard let root = ThemesPack.json("ThematicTopics") as? [String: Any],
              let rows = root["topics"] as? [[String: Any]] else { return nil }
        let topics = rows.compactMap { row -> ThemeTopic? in
            guard let id = row["id"] as? String,
                  let name = row["name"] as? String,
                  let ayahs = row["ayahs"] as? [String], !ayahs.isEmpty else { return nil }
            return ThemeTopic(
                id: id,
                name: name,
                description: row["description"] as? String ?? "",
                domain: row["domain"] as? String ?? "",
                category: row["category"] as? String ?? "",
                ayahs: ayahs
            )
        }
        return topics.isEmpty ? nil : topics
    }
}

// MARK: - Sections store

/// One passage of a surah's outline (Quranpedia, via Tilawa): where it runs and what it is about.
struct SurahSection: Identifiable, Hashable {
    /// "<surah>:<n>", the passage's place among the SOURCE outline's passages: two can share a range
    /// (surah 18's two "Two Gardens" rows), so position is the identity. A passage this app added where
    /// the outline left an ayah out is "<surah>:a<first ayah>" instead, so adding one never renumbers
    /// the ids people have lit (and synced) before it existed.
    let id: String
    let surahID: Int
    /// The passage's place among the SOURCE outline's passages too (an added one takes the place it
    /// sits before): `ThemeColorGuide` rotates a title it cannot read through the legend by this, so
    /// counting an added passage would recolour every such passage after it (al-Isra's, 2026-11-21).
    let order: Int
    let ayahStart: Int
    let ayahEnd: Int
    let title: String
    let titleArabic: String
    /// The surah's one passage, end to end: al-Fatihah, ash-Shura and ad-Dukhan have an overview in
    /// the source and no outline under it, so Tilawa (and this app) washes each as one passage.
    var isWholeSurah = false

    var ayahCount: Int { ayahEnd - ayahStart + 1 }

    /// "Ayahs 7-18", or "Ayah 3".
    var rangeLabel: String {
        ayahStart == ayahEnd ? String(localized: "Ayah \(ayahStart)") : String(localized: "Ayahs \(ayahStart)-\(ayahEnd)")
    }

    func contains(ayah: Int) -> Bool {
        (ayahStart...ayahEnd).contains(ayah)
    }
}

final class SurahSectionsStore: @unchecked Sendable {
    static let shared = SurahSectionsStore()
    private init() {}

    private let lock = NSLock()
    private var table: [String: Any]?
    private var loadFailed = false
    /// The structured passages per surah, and their legend colours, built once each.
    private var sectionsBySurah: [Int: [SurahSection]] = [:]
    private var colorsBySurah: [Int: [String: ThemeWashColor]] = [:]
    private var allSectionsCache: [SurahSection]?

    static let isBundled: Bool = ThemesPack.url("SurahSections") != nil

    /// The surah's passages in outline order, or [] when it has none.
    func sections(surah: Int) -> [SurahSection] {
        lock.lock()
        if let cached = sectionsBySurah[surah] { lock.unlock(); return cached }
        lock.unlock()
        let rows = (loadedTable()?["\(surah)"] as? [String: Any])?["sections"] as? [[Any]] ?? []
        var sections: [SurahSection] = []
        var sourcePosition = 0
        for row in rows {
            guard row.count >= 4, let start = row[0] as? Int, let end = row[1] as? Int, end >= start else { continue }
            let added = Self.isAddedRow(row)
            let id = added ? "\(surah):a\(start)" : "\(surah):\(sourcePosition)"
            let order = sourcePosition
            if !added { sourcePosition += 1 }
            sections.append(SurahSection(
                id: id,
                surahID: surah,
                order: order,
                ayahStart: start,
                ayahEnd: end,
                title: (row[2] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                titleArabic: (row[3] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                isWholeSurah: Self.isWholeSurahRow(row)
            ))
        }
        lock.lock(); defer { lock.unlock() }
        if sectionsBySurah[surah] == nil { sectionsBySurah[surah] = sections }
        return sectionsBySurah[surah] ?? sections
    }

    /// Every passage of every surah (747 of them), mushaf order.
    func allSections() -> [SurahSection] {
        lock.lock()
        if let cached = allSectionsCache { lock.unlock(); return cached }
        lock.unlock()
        let all = (1...114).flatMap { sections(surah: $0) }
        lock.lock(); defer { lock.unlock() }
        if allSectionsCache == nil, !all.isEmpty { allSectionsCache = all }
        return all
    }

    /// By id, not by index: an added passage sits between the source's own, so an id's number is no
    /// longer its index in the list (`SurahSection.id`).
    func section(id: String) -> SurahSection? {
        let parts = id.split(separator: ":")
        guard parts.count == 2, let surah = Int(parts[0]) else { return nil }
        return sections(surah: surah).first { $0.id == id }
    }

    /// The passages naming this ayah, narrowest first (an outline can nest a passage in a passage).
    func sections(surah: Int, ayah: Int) -> [SurahSection] {
        sections(surah: surah).filter { $0.contains(ayah: ayah) }.sorted { $0.ayahCount < $1.ayahCount }
    }

    /// The passage's legend colour (`ThemeColorGuide`), classified once per surah.
    func color(for section: SurahSection) -> ThemeWashColor {
        lock.lock()
        if let cached = colorsBySurah[section.surahID]?[section.id] { lock.unlock(); return cached }
        lock.unlock()
        let colors = ThemeColorGuide.colors(forSections: sections(surah: section.surahID))
        lock.lock(); defer { lock.unlock() }
        if colorsBySurah[section.surahID] == nil { colorsBySurah[section.surahID] = colors }
        return colorsBySurah[section.surahID]?[section.id] ?? .signs
    }

    /// Classifies every surah's passages now, on the caller's thread (`ThemeHighlights.prewarmPassageColorsIfLit`).
    func prewarmColors() {
        for surah in 1...114 {
            if let first = sections(surah: surah).first { _ = color(for: first) }
        }
    }

    /// The outline for one surah as ready-to-render markdown, or nil when the surah has none.
    /// Markdown because the consumer is the About this Surah sheet's existing markdown view -
    /// the outline behaves exactly like the bundled prose sources there. `localized`: the ayah
    /// headings in the interface's language, for the copy the sheet DRAWS; false keeps them
    /// English, for the copy the on-device model reads.
    func outlineMarkdown(surah: Int, localized: Bool) -> String? {
        // Memoized per surah and language (Phase 10.8): the About this Surah sheet read it several
        // times per pass.
        let key = OutlineKey(surah: surah, localized: localized)
        lock.lock()
        if let cached = outlineCache[key] { lock.unlock(); return cached }
        lock.unlock()
        let built = buildOutlineMarkdown(surah: surah, localized: localized)
        lock.lock(); outlineCache[key] = .some(built); lock.unlock()
        return built
    }

    private struct OutlineKey: Hashable {
        let surah: Int
        let localized: Bool
    }

    private var outlineCache: [OutlineKey: String?] = [:]

    private func buildOutlineMarkdown(surah: Int, localized: Bool) -> String? {
        guard let entry = loadedTable()?["\(surah)"] as? [String: Any] else { return nil }
        let overview = (entry["overview"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let sections = entry["sections"] as? [[Any]] ?? []

        var blocks: [String] = []
        if !overview.isEmpty { blocks.append(overview) }
        for row in sections {
            // The whole-surah row IS the overview above it (or a placeholder title where the source
            // wrote none): it exists for the wash, and printing it here would say the lead twice.
            // A passage this app added is not printed either, and one it widened is printed at the
            // range the source gave it: this outline is shown, and read to the on-device model, as
            // Quranpedia's, so it says what Quranpedia wrote.
            guard row.count >= 4, !Self.isWholeSurahRow(row), !Self.isAddedRow(row),
                  let (start, end) = Self.sourceRange(row) else { continue }
            let english = (row[2] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let arabic = (row[3] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let range: String
            if localized {
                range = start == end ? String(localized: "Ayah \(start)") : String(localized: "Ayahs \(start)-\(end)")
            } else {
                range = start == end ? "Ayah \(start)" : "Ayahs \(start)-\(end)"
            }
            var block = "**\(range)**"
            if !english.isEmpty { block += "\n\n\(english)" }
            if !arabic.isEmpty { block += "\n\n\(arabic)" }
            blocks.append(block)
        }
        guard !blocks.isEmpty else { return nil }
        return blocks.joined(separator: "\n\n---\n\n")
    }

    /// A row's optional fifth element, 1, marks the whole-surah passage (see build_quran_themes.py).
    private static func isWholeSurahRow(_ row: [Any]) -> Bool {
        row.count > 4 && (row[4] as? Int) == 1
    }

    /// A fifth element of 2 marks a passage this app added where the outline left ayahs out
    /// (build_quran_themes.py `GAP_FILLS`): every ayah sits in a passage, or the wash skips it.
    private static func isAddedRow(_ row: [Any]) -> Bool {
        row.count > 4 && (row[4] as? Int) == 2
    }

    /// The range the SOURCE gave a row: its own, or, for a passage this app widened to take a
    /// left-out ayah in (a fifth element of 3), the two numbers after the marker.
    private static func sourceRange(_ row: [Any]) -> (Int, Int)? {
        if row.count > 6, (row[4] as? Int) == 3, let start = row[5] as? Int, let end = row[6] as? Int {
            return (start, end)
        }
        guard let start = row[0] as? Int, let end = row[1] as? Int else { return nil }
        return (start, end)
    }

    private func loadedTable() -> [String: Any]? {
        lock.lock()
        if let table { lock.unlock(); return table }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()

        let parsed = ThemesPack.json("SurahSections") as? [String: Any]
        lock.lock(); defer { lock.unlock() }
        if let table { return table }
        if let parsed {
            table = parsed
            return parsed
        }
        loadFailed = true
        return nil
    }
}

// MARK: - Shared pack loading

enum ThemesPack {
    static func url(_ name: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: "json.xz", subdirectory: "Data/Quran")
            ?? Bundle.main.url(forResource: name, withExtension: "json.xz", subdirectory: "Quran")
            ?? Bundle.main.url(forResource: name, withExtension: "json.xz")
    }

    static func json(_ name: String) -> Any? {
        PackTrace.measure(name) { () -> (result: Any?, bytes: Int) in
            guard let json = data(name) else { return (nil, 0) }
            return (try? JSONSerialization.jsonObject(with: json), json.count)
        }
    }

    /// The inflated JSON bytes of a pack, for a store that parses (and measures) them itself.
    static func data(_ name: String) -> Data? {
        url(name).flatMap(data(at:))
    }

    /// The same, for a store that looked its pack up already.
    static func data(at url: URL) -> Data? {
        guard let blob = try? Data(contentsOf: url) else { return nil }
        return inflate(blob)
    }

    /// The payload is an xz stream; `COMPRESSION_LZMA` reads that container directly.
    private static func inflate(_ data: Data) -> Data? {
        SolidPack.xzDecompress(data)
    }
}

// MARK: - Browse by Theme

/// Domains → topics → the topic's ayahs.
///
/// PUSHED, not presented. It used to be a half-height sheet, which cut a three-level browse (domains,
/// topics, ayahs) off at the knees - every list arrived pre-scrolled into a letterbox. As a pushed
/// screen it gets the full height on iPhone, and inside the Quran tab's `NavigationSplitView` it pushes
/// in the LEFT column exactly as a hadith book's chapters do: the topic list stays on the left while
/// the ayah you pick opens in the reader on the right.
///
/// That is also why this owns no NavigationView of its own - it must inherit whichever column it was
/// pushed into. "Open in reader" hands the ayah back to QuranView through `onOpenAyah`, which routes it
/// via `push(surahID:ayahID:)` and therefore does the right thing in both layouts for free.
/// The four corpora Browse by Theme walks: the app's QSAC themes, and the Quranic Universal
/// Library's thematic topics, concepts and A-Z index (see `QuranTopicsStore`).
enum ThemeBrowseFamily: String, CaseIterable, Identifiable {
    case themes, topics, concepts, index

    var id: String { rawValue }

    var title: String {
        switch self {
        case .themes: return String(localized: "Themes")
        case .topics: return String(localized: "Topics")
        case .concepts: return String(localized: "Concepts")
        case .index: return String(localized: "Index")
        }
    }

    var qulFamily: QuranTopicsStore.Family? {
        switch self {
        case .themes: return nil
        case .topics: return .thematic
        case .concepts: return .ontology
        case .index: return .index
        }
    }

    var footnote: String {
        qulFamily?.footnote ?? String(localized: "Topics from the Quran Semantic Annotation Corpus (CC BY 4.0).")
    }

    var searchPlaceholder: String {
        switch self {
        case .themes: return String(localized: "Search themes")
        case .topics: return String(localized: "Search topics")
        case .concepts: return String(localized: "Search concepts")
        case .index: return String(localized: "Search the index")
        }
    }
}

struct ThemesBrowseView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var themeHighlights = ThemeHighlights.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let onOpenAyah: (Int, Int) -> Void

    @State private var searchText = ""
    /// Which corpus the list shows. The QSAC themes are the app's own and open first; the other
    /// three exist only while the QUL topics pack is bundled.
    @State private var family: ThemeBrowseFamily = .themes
    /// Domains the user folded shut. Stored as the EXCEPTION set so every section starts expanded.
    @State private var collapsedDomains = Set<String>()
    /// Domains whose "Show All" was tapped - those sections list every topic instead of the first 10.
    @State private var showAllDomains = Set<String>()
    #if DEBUG
    /// Drives the hidden "-openThemeTopic" link, which only exists when the argument was passed.
    /// DEBUG builds only.
    @State private var debugOpenFirstTopic = false
    private static let debugWantsTopic = ProcessInfo.processInfo.arguments.contains("-openThemeTopic")
    #endif

    /// How many topics a section shows before the "Show All" button takes over. Big domains carry
    /// 40+ topics; ten keeps the browse scannable without hiding the small domains at all.
    private static let topicsPerSection = 10

    private var trimmedQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Each corpus's groups, and each topic's words folded for the search: made once for the page (2026-12-28).
    /// Every letter folded them all again, up to 6,000 folds in the Index.
    private final class Corpus {
        var groups: [ThemeBrowseFamily: [(domain: String, topics: [ThemeTopic])]] = [:]
        var folds: [String: (words: [String], arabic: String)] = [:]
    }
    @State private var corpus = Corpus()

    private var familyGroups: [(domain: String, topics: [ThemeTopic])] {
        if let kept = corpus.groups[family] { return kept }
        let made: [(domain: String, topics: [ThemeTopic])]
        if let qul = family.qulFamily {
            let store = QuranTopicsStore.shared
            made = store.sections(for: qul).map { section in
                (section.title, section.topics.map { $0.asThemeTopic(parentName: store.parent(of: $0)?.name) })
            }
        } else {
            made = ThematicTopicsStore.shared.topicsByDomain()
        }
        if !made.isEmpty { corpus.groups[family] = made }
        return made
    }

    private func folds(of topic: ThemeTopic) -> (words: [String], arabic: String) {
        if let kept = corpus.folds[topic.id] { return kept }
        let made = (words: [topic.name, topic.description, topic.category].map { settings.cleanSearch($0, whitespace: true) },
                    arabic: topic.arabicName.isEmpty ? "" : settings.cleanSearch(topic.arabicName, whitespace: true))
        corpus.folds[topic.id] = made
        return made
    }

    /// The memoized store grouping of the chosen family, filtered in the view (the store's comment:
    /// never re-group per render). Searching matches a topic's name, description, category, or its
    /// domain's name.
    private var displayedGroups: [(domain: String, topics: [ThemeTopic])] {
        let groups = familyGroups
        let query = settings.cleanSearch(trimmedQuery, whitespace: true)
        guard !query.isEmpty else { return groups }
        let spellings = LatinSpelling.alternatives(of: query)

        return groups.compactMap { group in
            if settings.cleanSearch(group.domain, whitespace: true).containsAny(of: spellings) {
                return group
            }
            let topics = group.topics.filter { topic in
                let fold = folds(of: topic)
                // The last is the QUL topics' Arabic name, now on the row itself: قلب finds Heart.
                return fold.words.contains { $0.containsAny(of: spellings) }
                    || (!fold.arabic.isEmpty && fold.arabic.contains(query))
            }
            return topics.isEmpty ? nil : (group.domain, topics)
        }
    }

    var body: some View {
        let isSearching = !trimmedQuery.isEmpty
        let groups = displayedGroups

        List {
            // What this screen is, said here rather than as a caption on the door that opens it
            // (Abu, 2026-09-07), as the hero card the Hadith tab's Browse by Topic and every Islam
            // resource open with (2026-10-26; a plain paragraph before). Hidden while searching - the
            // results are the answer then.
            if !isSearching {
                ResourceHeroSection(ResourceHero(
                    eyebrow: String(localized: "BROWSE BY THEME"),
                    systemImage: "highlighter",
                    headline: String(localized: "What the ayahs speak about"),
                    message: String(localized: "Ayahs grouped by what they speak about. Open a subject to read its ayahs, and light it up to see it marked in the reader as you read.")
                ).folding(.message))

                Section {
                    // The passages and the legend: every theme here is lit in its meaning's colour, and
                    // that screen says what the colours mean and washes whole surahs by passage.
                    NavigationLink(destination: LazyDestination { ThemeHighlightsView(onOpenAyah: onOpenAyah) }) {
                        SettingsRowLabel(
                            title: String(localized: "Highlight Themes"),
                            systemImage: "paintpalette.fill",
                            subtitle: themeHighlights.isEmpty ? String(localized: "Color-coded passages and what each color means") : themeHighlights.summary,
                            chip: AnyView(ThemeLegendChip(size: 29))
                        )
                    }
                    .tint(settings.accentColor.color)
                }
            }

            // What is lit in the reader right now, with a way to put each one (or all) out.
            if !isSearching, !themeHighlights.lit.isEmpty {
                Section(header: SectionHeaderLine(String(localized: "LIT IN THE READER")) {
                    SectionHeaderAction(String(localized: "Clear All")) {
                        withAnimation(.easeInOut) { themeHighlights.clear() }
                    }
                }) {
                    ForEach(themeHighlights.lit) { theme in
                        HStack(spacing: 10) {
                            Circle()
                                .fill(theme.color.color)
                                .frame(width: 12, height: 12)
                            Text(theme.name)
                                .font(.subheadline)
                            Spacer()
                            Text("\(theme.count)")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.secondary)
                                .hiddenInSimple(.sectionCounts)
                            Button {
                                settings.hapticFeedback()
                                withAnimation(.easeInOut) { themeHighlights.remove(theme.id) }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.tertiary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Put out \(theme.name)")
                        }
                    }
                }
            }

            ForEach(groups, id: \.domain) { group in
                themeSection(group, isSearching: isSearching)
            }

            if isSearching && groups.isEmpty {
                Section {
                    EmptyStateView("Nothing here matches your search.", symbol: "magnifyingglass", size: .page)
                }
            }

            // The credits hide while searching, the app's convention for trailing footers.
            if !isSearching {
                Section(footer:
                    Text(family.footnote.localizedDigits)
                ) { EmptyView() }
            }
        }
        .applyConditionalListStyle()
        #if DEBUG
        // "-openThemeTopic" pushes the first topic on launch, so the ayah rows (which are the reader's
        // own AyahRow) can be verified headlessly. Through the List's own destination (see
        // `DebugPushDestination`), never a hidden link row. DEBUG builds only.
        .debugPushDestination(isPresented: $debugOpenFirstTopic) {
            if let first = displayedGroups.first?.topics.first {
                ThemeTopicDetailView(topic: first, onOpenAyah: onOpenAyah)
            }
        }
        .onAppear {
            // "-themesFamily topics|concepts|index" opens that corpus, for headless screenshots.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-themesFamily"), i + 1 < args.count,
               let wanted = ThemeBrowseFamily(rawValue: args[i + 1]) {
                family = wanted
            }
            guard Self.debugWantsTopic else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { debugOpenFirstTopic = true }
        }
        #endif
        .dismissKeyboardOnScroll()
        // The four corpora as one segmented switch: the app's themes, then the Quranic Universal
        // Library's thematic topics, concepts and A-Z index. Only with the QUL pack bundled. Pinned
        // under the bar rather than a row of the list: it switches hundreds of rows, and changing
        // corpus from deep in one must not mean scrolling back up (Abu, 2026-09-28).
        .safeAreaInset(edge: .top, spacing: 0) {
            if QuranTopicsStore.isBundled {
                Picker("Corpus", selection: $family) {
                    ForEach(ThemeBrowseFamily.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: family) { _ in
                    settings.hapticFeedback()
                    collapsedDomains.removeAll()
                    showAllDomains.removeAll()
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .heldToReadingColumn()
                .background(.ultraThinMaterial)
                .overlay(Divider(), alignment: .bottom)
            }
        }
        // The app's own bottom search bar, not `.searchable` - the same inset the surah picker and
        // the Quran/Hadith readers use, so every search in the app sits in the same place.
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut), placeholder: family.searchPlaceholder)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        .scrollDownHost($searchText)
        .navigationTitle("Browse by Theme")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// One domain's section: a fold-able pill header, the first ten topics, and a "Show All" row for
    /// the rest. While searching every match shows (no fold, no truncation) - a search that hid its
    /// own results inside collapsed sections would read as broken.
    @ViewBuilder
    private func themeSection(_ group: (domain: String, topics: [ThemeTopic]), isSearching: Bool) -> some View {
        let isExpanded = isSearching || !collapsedDomains.contains(group.domain)
        let showsAll = isSearching || showAllDomains.contains(group.domain)
        let shown = showsAll ? group.topics : Array(group.topics.prefix(Self.topicsPerSection))

        // The domain is English data (and the fold key below): only the shown title is translated.
        Section(header: SectionPillHeader(
            title: group.domain.localizedDisplay.localizedUppercase,
            count: group.topics.count,
            isExpanded: isSearching ? nil : Binding(
                get: { !collapsedDomains.contains(group.domain) },
                set: { expanded in
                    if expanded {
                        collapsedDomains.remove(group.domain)
                    } else {
                        collapsedDomains.insert(group.domain)
                    }
                }
            )
        )) {
            if isExpanded {
                ForEach(shown) { topic in
                    NavigationLink {
                        LazyDestination {
                            ThemeTopicDetailView(topic: topic, onOpenAyah: onOpenAyah)
                        }
                    } label: {
                        topicLabel(topic)
                    }
                    .scrollDownRow(topic.id, isResult: isSearching) {
                        // Its section open, and past the first ten.
                        collapsedDomains.remove(group.domain)
                        showAllDomains.insert(group.domain)
                    }
                }

                if !showsAll && group.topics.count > Self.topicsPerSection {
                    Button {
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) {
                            _ = showAllDomains.insert(group.domain)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.down.circle")
                                .font(.subheadline)

                            Text("Show All \(group.topics.count) Topics")
                                .font(.subheadline.weight(.semibold))

                            Spacer()
                        }
                        .foregroundColor(settings.accentColor.color)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func topicLabel(_ topic: ThemeTopic) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                // The meaning's colour, the colour the theme lights up in (Tilawa's category dot).
                Circle()
                    .fill(ThemeColorGuide.color(for: topic).color)
                    .frame(width: 10, height: 10)

                // Highlighted like every other search surface, so a match shows WHY it matched.
                HighlightedSnippet(
                    source: topic.name,
                    term: trimmedQuery,
                    font: .headline,
                    accent: settings.accentColor.color,
                    fg: .primary
                )

                Spacer(minLength: 8)

                // The Arabic word on the same row (Abu, 2026-11-27: "Browse by index should mention Arabic
                // word same page"): the Index, the Topics and the Concepts carry one from the QUL pack,
                // and it was seen only on the topic's own screen. The app's themes have none.
                if !topic.arabicName.isEmpty {
                    Text(Surah.arabicLabel(topic.arabicName))
                        .font(Font.arabic(settings.nonQuranArabicFontName, size: 20))
                        .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                        .foregroundColor(settings.accentColor.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }

                // The ayah count as a pill rather than bare grey digits - it is the row's one piece of
                // quantitative information and it reads as a tag, not as trailing punctuation.
                Text("\(topic.ayahs.count)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(settings.accentColor.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule().fill(settings.accentColor.color.opacity(0.12))
                    )
                    .hiddenInSimple(.sectionCounts)
            }

            if !topic.description.isEmpty {
                HighlightedSnippet(
                    source: topic.description,
                    term: trimmedQuery,
                    font: .caption,
                    accent: settings.accentColor.color,
                    fg: .secondary,
                    lineLimit: 2
                )
                // The topic's English description keeps the left edge in the Arabic interface.
                .frame(maxWidth: .infinity, alignment: .leading)
                .leftToRightContent()
            }
        }
        // English content, dot and name included: the whole label keeps its left-to-right order in the
        // Arabic interface, not only the description under it.
        .leftToRightContent()
        .padding(.vertical, 2)
    }
}

/// One topic's ayahs: the app's QSAC themes and the QUL topics alike (a QUL topic's id carries the
/// "qul-" prefix, and its Arabic name, subtopics, related topics and reference link come from
/// `QuranTopicsStore`). Pushed from Browse by Theme (rows open the reader through `onOpenAyah`) and
/// from the topic chips under an ayah in its sheets (no reader to open there: `onOpenAyah` is nil,
/// and the rows keep their own menus).
struct ThemeTopicDetailView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var themeHighlights = ThemeHighlights.shared

    let topic: ThemeTopic
    let onOpenAyah: ((Int, Int) -> Void)?
    /// The rows' sheet host (Phase 5 step 6): the reader's row presents nothing itself any more.
    @State private var rowSheet: AyahRowSheetRequest?
    /// Compact, at the top of the ayahs (Abu, 2026-12-01: "for all those places that have ayah row or
    /// Hadith row have an option at the top of each section to be compact"). The reader's own switch
    /// (`SurahView.compactRows`), so an ayah row is compact everywhere or nowhere.
    @AppStorage("quranSurahSearchCompact") private var compactRows = false

    /// The QUL topic behind a "qul-N" id, for the extras the QSAC rows do not have.
    private var qulTopic: QuranTopicsStore.Topic? {
        guard topic.id.hasPrefix("qul-"), let id = Int(topic.id.dropFirst(4)) else { return nil }
        return QuranTopicsStore.shared.topic(id: id)
    }

    var body: some View {
        let qul = qulTopic
        let store = QuranTopicsStore.shared
        let subtopics = qul.map { store.children(of: $0) } ?? []
        let related = qul.map { $0.related.compactMap { store.topic(id: $0) } } ?? []
        let ancestors = qul.map { store.ancestors(of: $0) } ?? []

        // The title block only where it says more than the bar's title: an Arabic name, a place in
        // the tree, or ayahs to count. A bare heading ("Adversity", over its subtopics) repeated it.
        let heading = qul.flatMap { !$0.arabic.isEmpty || !ancestors.isEmpty || !topic.ayahs.isEmpty ? $0 : nil }
        let wiki = qul.flatMap { $0.wiki.isEmpty ? nil : URL(string: $0.wiki) }
        let counts = Dictionary(grouping: topic.ayahs.compactMap { $0.split(separator: ":").first.flatMap { Int($0) } }, by: { $0 }).mapValues(\.count)

        ScrollViewReader { proxy in
        List {
            if heading != nil || !topic.description.isEmpty || wiki != nil {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        if let heading {
                            qulHeading(heading, ancestors: ancestors)
                        }
                        if !topic.description.isEmpty {
                            Text(topic.description)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .leftToRightContent()
                        }
                        if let url = wiki {
                            Link(destination: url) {
                                Label("Read more on Wikipedia", systemImage: "safari")
                                    .font(.caption.weight(.medium))
                            }
                            .tint(settings.accentColor.color)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            // Light the theme in the reader: every ayah it names takes a faint wash of one color, in
            // both readers, until it is put out here or in Browse by Theme.
            if !topic.ayahs.isEmpty {
                let color = themeHighlights.color(for: topic.id) ?? ThemeColorGuide.color(for: topic)
                let isLit = themeHighlights.isLit(topic.id)
                Section {
                    Toggle(isOn: Binding(
                        get: { themeHighlights.isLit(topic.id) },
                        set: { _ in
                            settings.hapticFeedback()
                            withAnimation(.easeInOut) { themeHighlights.toggle(topic) }
                        }
                    )) {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(color.color)
                                .frame(width: 14, height: 14)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Highlight in the Reader")
                                    .font(.subheadline.weight(.semibold))
                                // The meaning keeps its capitals: lowercasing it wrote "signs of allah", "the
                                // prophet" (and the same in every translation, Turkish İ included).
                                Text(isLit
                                     ? String(localized: "Lit in \(color.name) (\(color.meaning)) across \(topic.ayahs.count) ayahs")
                                     : String(localized: "A faint \(color.name) wash, the color of \(color.meaning), on its \(topic.ayahs.count) ayahs"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tint(settings.accentColor.color)
                } footer: {
                    Text("Up to \(ThemeHighlights.limit) themes can be lit at once, each in the color of what it speaks about, in the list and page readers. Put them out here, at the top of Browse by Theme, or under Highlight Themes, which also says what every color means.")
                }
            }

            if !subtopics.isEmpty {
                Section(header: SectionPillHeader(title: String(localized: "SUBTOPICS"), count: subtopics.count)) {
                    ForEach(subtopics) { child in
                        NavigationLink {
                            LazyDestination {
                                ThemeTopicDetailView(topic: child.asThemeTopic(parentName: topic.name), onOpenAyah: onOpenAyah)
                            }
                        } label: {
                            HStack {
                                Text(child.name)
                                    .font(.subheadline)
                                Spacer()
                                if !child.ayahs.isEmpty {
                                    Text("\(child.ayahs.count)")
                                        .font(.caption.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(settings.accentColor.color)
                                        .hiddenInSimple(.sectionCounts)
                                }
                            }
                        }
                    }
                }
            }

            if !related.isEmpty {
                Section(header: Text("RELATED")) {
                    TopicChipFlow(topics: related.map { $0.asThemeTopic(parentName: store.parent(of: $0)?.name) })
                        .padding(.vertical, 4)
                }
            }

            // Where it is spoken of, over the list it leads into.
            if SurahSpread.isWorthDrawing(counts) {
                Section {
                    SurahSpread(counts: counts, unit: { $0 == 1 ? String(localized: "\($0) ayah") : String(localized: "\($0) ayahs") }) { surah in
                        guard let first = topic.ayahs.first(where: { $0.hasPrefix("\(surah):") }) else { return }
                        withAnimation(.easeInOut) { proxy.scrollTo(first, anchor: .top) }
                    }
                }
            }

            // Not for a topic that only gathers subtopics: it was an "AYAHS 0" header over nothing.
            if !topic.ayahs.isEmpty {
                Section {
                    ForEach(topic.ayahs.paired { surahAndAyah($0) }, id: \.item) { pair in
                        ayahRow(pair.item, surah: pair.found.surah, ayah: pair.found.ayah)
                    }
                } header: {
                    SectionPillHeader(title: String(localized: "AYAHS"), count: topic.ayahs.count, compactToggle: $compactRows)
                }
            }
        }
        .applyConditionalListStyle()
        }
        .navigationTitle(topic.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .listedAyahSheets($rowSheet)
    }

    /// A QUL topic's title block, centered: where it sits in its family, the Arabic name large, the
    /// English name under it as its meaning, and how many ayahs and surahs it gathers.
    ///
    /// It was the Arabic name alone, small, in the card's top corner, over a band of empty card (Abu,
    /// 2026-12-08, a screenshot of Balance: "the lone arabic word why so hideous??? can we put
    /// translation up there"). 701 of the 2,512 QUL topics have nothing else to show here, and 127
    /// have no Arabic either, which left their card empty; the name and the count fill both.
    private func qulHeading(_ qul: QuranTopicsStore.Topic, ancestors: [QuranTopicsStore.Topic]) -> some View {
        VStack(spacing: 4) {
            if !ancestors.isEmpty {
                Text((["\(topic.domain.localizedDisplay)"] + ancestors.map(\.name)).joined(separator: " › "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 2)
            }
            if !qul.arabic.isEmpty {
                Text(Surah.arabicLabel(qul.arabic))
                    .font(.custom(settings.quranArabicFontName(for: nil), size: 34))
                    .arabicFontDesign(custom: true)
                    .foregroundColor(settings.accentColor.color)
                    .environment(\.layoutDirection, .rightToLeft)
                    // The Quran face's line is tall above the letters (room for stacked marks these
                    // mostly bare names do not carry): without this the block sat low in its card.
                    .padding(.top, ancestors.isEmpty ? -10 : 0)
            }
            Text(topic.name)
                .font(qul.arabic.isEmpty ? .title2.weight(.semibold) : .title3.weight(.semibold))
                .leftToRightContent()
            if !topic.ayahs.isEmpty {
                Text(verbatim: ayahAndSurahCount)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    /// "22 ayahs · 14 surahs", or "3 ayahs · Al-Baqarah" when they are all in one surah.
    private var ayahAndSurahCount: String {
        let count = topic.ayahs.count
        let ayahs = count == 1 ? String(localized: "\(count) ayah") : String(localized: "\(count) ayahs")
        let surahs = Set(topic.ayahs.compactMap { key in key.split(separator: ":").first.flatMap { Int($0) } })
        if surahs.count == 1, let only = surahs.first, let surah = quranData.surah(only) {
            return "\(ayahs) · \(surah.displayName)"
        }
        return "\(ayahs) · \(String(localized: "\(surahs.count) surahs"))"
    }

    /// The surah and the ayah a "2:255" key names, found BEFORE the ForEach (`paired`), so a row is
    /// never an `if let`: a row that may be nothing is one the List has to build to count, all 267
    /// of a long topic each time this page's body ran (see `OneRow`). Both lookups indexed:
    /// `surah.ayahs.first(where:)` was a linear walk per row.
    private func surahAndAyah(_ key: String) -> (surah: Surah, ayah: Ayah)? {
        let parts = key.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, let surah = quranData.surah(parts[0]),
              let ayah = quranData.ayah(surah: parts[0], ayah: parts[1]) else { return nil }
        return (surah, ayah)
    }

    /// The reader's OWN row, not a copy of it.
    ///
    /// This screen used to draw its own three `Text`s, which meant it quietly ignored every Arabic
    /// setting the reader honours: tajweed colours, hide-tashkeel, hide-dots, beginner mode, the
    /// chosen riwayah, the font face and size, word-by-word, which translations are on. Reading the
    /// same ayah here and in the reader gave you two different-looking verses. `AyahRow` takes only
    /// `surah` and `ayah` as required inputs, so the fix is to use it: everything else follows from
    /// the same settings, for free, and stays right when a new setting is added.
    ///
    /// Now through `ListedAyahRow`, which every ayah list outside the reader shares. The row's tap
    /// opens the ayah in the reader instead of toggling the reader's highlight, which is what this
    /// screen has always done.
    private func ayahRow(_ key: String, surah: Surah, ayah: Ayah) -> some View {
        ListedAyahRow(surah: surah, ayah: ayah, compact: compactRows, onOpen: onOpenAyah, sheet: $rowSheet)
    }
}
#endif
