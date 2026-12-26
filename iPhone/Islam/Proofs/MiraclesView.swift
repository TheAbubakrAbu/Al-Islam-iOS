#if os(iOS)
import SwiftUI
import ImageIO
import UIKit

// Miracles of the Quran: the miracles-of-quran.com library (73 of its 202 articles; the 2026-10-18 review
// withheld the rest at build time, see WITHHELD in Scripts/build_miracles_pack.py; Milk came back on
// 2026-10-26 with its letter-count half cut),
// ported from the Tilawa app by Jamil Hammoudeh, with permission. The data is
// `Resources/Data/Islam/Miracles.json.xz` (Scripts/build_miracles_pack.py): the site's own prose, which
// it waives copyright on; third-party excerpts trimmed at import to a short attributed quote that links
// out; Quran verses as references, drawn from the app's own text here so the mushaf face, the tashkeel
// choices and the Saheeh International translation match the rest of the app; and the illustrations
// (mostly animated diagrams) fetched from Tilawa's CDN on demand rather than bundled (about 100 MB).
//
// The genre (i'jaz 'ilmi) is uneven, and the library says so: the index carries a note that these are
// one site's arguments, not tafsir, and that the meaning of an ayah rests with the classical scholars.

// MARK: - Model

struct MiracleLink: Hashable {
    let label: String
    var slug: String? = nil
    var category: String? = nil
    var url: String? = nil
}

enum MiracleBlock {
    /// The one line the article argues ("Have roots."), set large under the title.
    case claim(String, [MiracleLink])
    /// The opening paragraph, a shade heavier than the body.
    case lead(String, [MiracleLink])
    case text(String, [MiracleLink])
    /// The rhetorical line the article closes on.
    case closer(String, [MiracleLink])
    /// A cited verse or short range; the text comes from `QuranData` at render time.
    case ayah(surah: Int, ayah: Int, endAyah: Int?)
    /// A trimmed excerpt from another publisher, with its source.
    case quote(text: String, sourceLabel: String, sourceURL: String)
    /// An illustration on the CDN; `alt` is the site's caption (often its page builder's default).
    case image(path: String, alt: String)

    /// The claim is drawn with the title, not as a row of the article's blocks.
    var isClaim: Bool {
        if case .claim = self { return true }
        return false
    }
}

enum MiracleLevel: String, CaseIterable, Identifiable {
    case simple, intermediate, advanced

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    /// The level's symbol, for a header that draws one (`ResourceSectionHeader`): a circle filling up.
    var systemImage: String {
        switch self {
        case .simple: return "circle"
        case .intermediate: return "circle.lefthalf.filled"
        case .advanced: return "circle.fill"
        }
    }

    /// The source site grades one physiology article "extreme"; it folds into Advanced rather than
    /// earning a tier of its own.
    init(sourceValue: String) {
        self = MiracleLevel(rawValue: sourceValue == "extreme" ? "advanced" : sourceValue) ?? .intermediate
    }
}

/// ORDER IS THE INDEX: grouped by how much background a subject assumes, easiest first, which is how
/// the source site sequences them and the right order for someone browsing rather than searching.
enum MiracleCategory: String, CaseIterable, Identifiable {
    case history, egyptology, zoology, botany, mathematics
    case biology, physiology, geology, hydrology, meteorology
    case embryology, chemistry, physics, astronomy, cosmology

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var level: MiracleLevel {
        switch self {
        case .history, .egyptology, .zoology, .botany, .mathematics: return .simple
        case .biology, .physiology, .geology, .hydrology, .meteorology: return .intermediate
        case .embryology, .chemistry, .physics, .astronomy, .cosmology: return .advanced
        }
    }

    var systemImage: String {
        switch self {
        case .history: return "scroll"
        case .egyptology: return "building.columns"
        case .zoology: return "pawprint"
        case .botany: return "leaf"
        case .mathematics: return "number"
        case .biology: return "allergens"
        case .physiology: return "heart"
        case .geology: return "square.stack.3d.up"
        case .hydrology: return "drop"
        case .meteorology: return "cloud.rain"
        case .embryology: return "figure.and.child.holdinghands"
        case .chemistry: return "flame"
        case .physics: return "bolt"
        case .astronomy: return "star"
        case .cosmology: return "sparkles"
        }
    }
}

struct MiracleArticle: Identifiable {
    let slug: String
    let title: String
    let category: MiracleCategory
    let level: MiracleLevel
    let blocks: [MiracleBlock]
    /// The claim line, or the first sentence of the opening paragraph: what a list row shows under the
    /// title, because "Mountains" says nothing and "Have roots" says the whole argument.
    let summary: String
    /// Title and summary, folded once for the library search.
    let searchKey: String

    var id: String { slug }

    init(slug: String, title: String, category: MiracleCategory, level: MiracleLevel, blocks: [MiracleBlock]) {
        self.slug = slug
        self.title = title
        self.category = category
        self.level = level
        self.blocks = blocks
        var summary = ""
        for block in blocks {
            if case .claim(let text, _) = block { summary = text; break }
        }
        if summary.isEmpty {
            for block in blocks {
                switch block {
                case .lead(let text, _), .text(let text, _):
                    summary = Self.firstSentence(of: text)
                default:
                    continue
                }
                if !summary.isEmpty { break }
            }
        }
        self.summary = summary
        self.searchKey = IslamArticles.fold(title + " " + summary)
    }

    private static func firstSentence(of text: String) -> String {
        var end = text.endIndex
        for (index, character) in zip(text.indices, text) where ".!?".contains(character) {
            let next = text.index(after: index)
            if next == text.endIndex || text[next].isWhitespace { end = next; break }
        }
        let sentence = String(text[..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        if sentence.count > 120 {
            return String(sentence.prefix(117)).trimmingCharacters(in: .whitespaces) + "…"
        }
        return sentence
    }

    /// The whole article as plain text, for copying and sharing: every block in reading order, quotes
    /// with their source (an excerpt that travels without its attribution stops being a citation),
    /// verses with their reference in the app's own wording.
    func plainText(quranData: QuranData) -> String {
        var parts: [String] = [title]
        for block in blocks {
            switch block {
            case .claim(let text, _), .lead(let text, _), .text(let text, _), .closer(let text, _):
                parts.append(text)
            case .ayah(let surah, let first, let endAyah):
                let last = min(endAyah ?? first, first + 4)
                var lines: [String] = []
                // Clamped like the rendered block: an end before the start must not trap.
                for number in first...max(first, last) {
                    guard let ayah = quranData.ayah(surah: surah, ayah: number) else { continue }
                    lines.append(ayah.displayArabicText(surahId: surah, clean: false, qiraahOverride: ""))
                    lines.append(ayah.textEnglishSaheeh)
                }
                guard !lines.isEmpty else { break }
                let name = quranData.surah(surah)?.nameTransliteration ?? "Sūrah \(surah)"
                lines.append(last > first ? "\(name) \(surah):\(first)-\(last)" : "\(name) \(surah):\(first)")
                parts.append(lines.joined(separator: "\n"))
            case .quote(let text, let sourceLabel, let sourceURL):
                let source = [sourceLabel, sourceURL].filter { !$0.isEmpty }.joined(separator: ", ")
                parts.append(source.isEmpty ? text : "\(text)\n(\(source))")
            case .image:
                break
            }
        }
        parts.append("Shared from \(AppIdentifiers.appName)")
        return parts.joined(separator: "\n\n")
    }

    /// The article as the AI reads it (Abu, 2026-11-23: "support ai summary" across Faith & Proofs):
    /// one section per block, in order, English only. A verse is its Saheeh International translation
    /// and reference (the Arabic would sink the prompt, see `OnDeviceAsk.supportsArabic`); an image is
    /// left out. Each block is a section so the chat's focus lane can pick the paragraphs that answer
    /// a question; "Summarize with AI" reads them all.
    ///
    /// It is also what the page's search bar reads (Abu, 2026-11-24): each section lands on its
    /// block's row (`anchor(_:)`), and a match shows as the paragraph's words, there being no headings.
    /// Al-Islam only: it reads the verses from `QuranData`, which Al-Adhan does not ship.
    #if HAS_QURAN
    func aiArticle(quranData: QuranData) -> IslamArticle {
        var sections: [IslamArticle.Section] = []
        var index = 0
        func add(_ text: String) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            sections.append(IslamArticle.Section(heading: "", text: trimmed, folded: IslamArticles.fold(trimmed),
                                                 anchor: Self.anchor(index)))
        }
        for (blockIndex, block) in blocks.enumerated() {
            index = blockIndex
            switch block {
            case .claim(let text, _), .lead(let text, _), .text(let text, _), .closer(let text, _):
                add(text)
            case .ayah(let surah, let first, let endAyah):
                let last = min(endAyah ?? first, first + 4)
                let english = (first...max(first, last)).compactMap {
                    quranData.ayah(surah: surah, ayah: $0)?.textEnglishSaheeh
                }.joined(separator: " ")
                guard !english.isEmpty else { break }
                add("\u{201C}\(english)\u{201D} (Quran \(last > first ? "\(surah):\(first)-\(last)" : "\(surah):\(first)"))")
            case .quote(let text, let sourceLabel, _):
                add(sourceLabel.isEmpty ? text : "\(text) (\(sourceLabel))")
            case .image:
                break
            }
        }
        return IslamArticle(id: "Miracle-\(slug)", title: title, sections: sections, foldedTitle: IslamArticles.fold(title))
    }
    #endif

    /// The anchor on the row of the block at `index` in `blocks` (`articleAnchor`), for the search.
    static func anchor(_ index: Int) -> String { "miracle-block-\(index)" }
}

// MARK: - Store

/// Same load pattern as `SimilarAyahsStore`: lazy, lock-guarded, parsed off the hot path on first use.
final class MiraclesStore: @unchecked Sendable {
    static let shared = MiraclesStore()
    private init() {}

    /// The handful worth reading first, in this order (Abu, 2026-09-19: "a section for strongest
    /// miracles ... that you think are best").
    ///
    /// Chosen on ONE test: how little room the argument leaves for coincidence or hindsight. A claim
    /// scores highly when the Quran's wording is specific rather than poetic, when the fact was
    /// genuinely unknown in 7th-century Arabia, and when the confirmation is a hard find rather than a
    /// reading that only works once you already know the answer. The 2026-10-18 review withheld six
    /// of the old picks (Ubar, Petra, the mummy, iron, internal mountains, fetal development: see
    /// WITHHELD in Scripts/build_miracles_pack.py), so the list now leads with the ruler's title in
    /// Yusuf's and Musa's stories, then the cosmology, embryology and sea entries whose wording is
    /// unusually concrete.
    ///
    /// Deliberately short: a "best of" that runs to forty entries is just the library again. These
    /// are the app's own editorial pick, not the source site's - it publishes no ranking.
    static let strongestSlugs = [
        "pharaoh", "haman",
        "expanding_universe", "big_bang_crunch", "primordial_smoke",
        "human_embryo", "bones",
        "mountains", "internal_waves", "photic_zone", "halocline",
        "fingerprints",
    ]

    struct Library {
        let articles: [MiracleArticle]
        let bySlug: [String: MiracleArticle]
        let imageBase: URL?

        /// `strongestSlugs`, in that order, skipping any the pack no longer carries.
        var strongest: [MiracleArticle] {
            MiraclesStore.strongestSlugs.compactMap { bySlug[$0] }
        }

        func articles(in category: MiracleCategory) -> [MiracleArticle] {
            articles.filter { $0.category == category }
        }

        func count(in category: MiracleCategory) -> Int {
            articles.reduce(0) { $0 + ($1.category == category ? 1 : 0) }
        }
    }

    private let lock = NSLock()
    private var loaded: Library?
    private var loadFailed = false

    static let isBundled: Bool = packURL() != nil

    func library() -> Library? {
        lock.lock()
        if let loaded { lock.unlock(); return loaded }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()

        guard let parsed = Self.load() else {
            lock.lock(); loadFailed = true; lock.unlock()
            return nil
        }
        lock.lock(); defer { lock.unlock() }
        if let loaded { return loaded }
        loaded = parsed
        return parsed
    }

    func article(slug: String) -> MiracleArticle? {
        library()?.bySlug[slug]
    }

    func imageURL(path: String) -> URL? {
        library()?.imageBase.map { $0.appendingPathComponent(path) }
    }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        loaded = nil
        loadFailed = false
    }

    private static func packURL() -> URL? {
        Bundle.main.url(forResource: "Miracles", withExtension: "json.xz", subdirectory: "Data/Islam")
            ?? Bundle.main.url(forResource: "Miracles", withExtension: "json.xz", subdirectory: "Islam")
            ?? Bundle.main.url(forResource: "Miracles", withExtension: "json.xz")
    }

    private static func load() -> Library? {
        PackTrace.measure("Miracles") { () -> (result: Library?, bytes: Int) in
            guard let url = packURL(),
                  let blob = try? Data(contentsOf: url),
                  let json = SolidPack.xzDecompress(blob) else { return (nil, 0) }
            return (parse(json), json.count)
        }
    }

    private static func parse(_ json: Data) -> Library? {
        guard let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any],
              let rows = root["articles"] as? [[String: Any]] else { return nil }

        var articles: [MiracleArticle] = []
        articles.reserveCapacity(rows.count)
        for row in rows {
            guard let slug = row["slug"] as? String,
                  let title = row["title"] as? String,
                  let categoryRaw = row["category"] as? String,
                  let category = MiracleCategory(rawValue: categoryRaw),
                  let levelRaw = row["level"] as? String,
                  let rawBlocks = row["blocks"] as? [[String: Any]] else { continue }
            let blocks = rawBlocks.compactMap(parseBlock)
            guard !blocks.isEmpty else { continue }
            articles.append(MiracleArticle(slug: slug, title: title, category: category,
                                           level: MiracleLevel(sourceValue: levelRaw), blocks: blocks))
        }
        guard !articles.isEmpty else { return nil }
        let bySlug = Dictionary(articles.map { ($0.slug, $0) }, uniquingKeysWith: { first, _ in first })
        let imageBase = (root["imageBase"] as? String).flatMap(URL.init(string:))
        return Library(articles: articles, bySlug: bySlug, imageBase: imageBase)
    }

    private static func parseBlock(_ raw: [String: Any]) -> MiracleBlock? {
        guard let kind = raw["kind"] as? String else { return nil }
        switch kind {
        case "claim", "lead", "text", "closer":
            guard let text = raw["text"] as? String, !text.isEmpty else { return nil }
            let links = (raw["links"] as? [[String: Any]] ?? []).compactMap { link -> MiracleLink? in
                guard let label = link["label"] as? String, !label.isEmpty else { return nil }
                return MiracleLink(label: label, slug: link["slug"] as? String,
                                   category: link["category"] as? String, url: link["url"] as? String)
            }
            switch kind {
            case "claim": return .claim(text, links)
            case "lead": return .lead(text, links)
            case "closer": return .closer(text, links)
            default: return .text(text, links)
            }
        case "ayah":
            guard let surah = raw["surah"] as? Int, let ayah = raw["ayah"] as? Int else { return nil }
            return .ayah(surah: surah, ayah: ayah, endAyah: raw["endAyah"] as? Int)
        case "quote":
            guard let text = raw["text"] as? String, !text.isEmpty else { return nil }
            return .quote(text: text, sourceLabel: raw["sourceLabel"] as? String ?? "",
                          sourceURL: raw["sourceUrl"] as? String ?? "")
        case "image":
            guard let path = raw["path"] as? String, !path.isEmpty else { return nil }
            var alt = raw["alt"] as? String ?? ""
            // The site's page builder stamps its own name on captionless images.
            if alt == "Mobirise" { alt = "" }
            return .image(path: path, alt: alt)
        default:
            return nil
        }
    }
}

// MARK: - The library

/// The door into the library: browse by subject (grouped by the background it assumes) or search,
/// because 202 articles need both.
struct MiraclesView: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @State private var library: MiraclesStore.Library?
    @State private var searchText = ""
    /// The articles matching the settled query: from `.onChange` (150 ms after the last keystroke)
    /// and the library's arrival, never from the body, which used to re-fold 202 keys per evaluation.
    @State private var results: [MiracleArticle] = []
    @State private var filterTask: Task<Void, Never>?
    @State private var barsCollapsed = false
    #if DEBUG
    @State private var debugArticle: MiracleArticle?
    @State private var debugOpen = false
    #endif

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Every term has to hit, so "mountain root" finds the one article that "mountain" alone would bury.
    /// `MiracleCategoryView` runs the same filter over one subject's articles.
    static func filter(_ articles: [MiracleArticle], query: String) -> [MiracleArticle] {
        let terms = IslamArticles.fold(query).split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return [] }
        let matched = articles.filter { article in terms.allSatisfy { article.searchKey.contains($0) } }
        return SearchRank.sorted(matched, by: query) { [$0.title] }
    }

    private func scheduleFilter(_ text: String) {
        filterTask?.cancel()
        filterTask = Task { @MainActor in
            // Nothing on screen yet: answer at once, or the empty page flashed before the first results (2026-12-26).
            if !results.isEmpty { try? await Task.sleep(nanoseconds: 150_000_000) }
            guard !Task.isCancelled else { return }
            results = Self.filter(library?.articles ?? [], query: text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    var body: some View {
        let _ = RenderCounter.hit("MiraclesView")
        List {
            if let library {
                if query.isEmpty {
                    ResourceHeroSection(ResourceHero(
                        eyebrow: "SIGNS IN CREATION",
                        systemImage: "sparkle.magnifyingglass",
                        headline: "We will show them Our signs in the horizons and within themselves until it becomes clear to them that it is the truth.",
                        source: "Quran 41:53",
                        message: "Short articles arguing that the Quran describes the world as science and history later found it: mountains with roots, the expanding universe, the stages of the embryo. Each argument is the site's own; the meaning of an āyah rests with the classical scholars of tafsīr, and a scientific claim can move on. Articles that rest on counting letters or numbers, or that pull an āyah away from its context, are left out. Read the rest as invitations to reflect.",
                        stats: [
                            ResourceHeroStat("\(library.articles.count)", "articles"),
                            ResourceHeroStat("\(MiracleCategory.allCases.filter { library.count(in: $0) > 0 }.count)", "fields"),
                            ResourceHeroStat("\(library.strongest.count)", "strongest"),
                        ]
                    ) {
                        MiraclesHorizonsArt()
                    }.folding(.message))

                    FaithPicturesSection(pictures: .quranMiracles)

                    StrongestSection(
                        noun: "Miracles",
                        items: library.strongest,
                        footer: "Where the Quran's wording is most specific and the fit with later findings closest: a ruler's title, the stages of the embryo, the darkness of the deep sea. The app's own pick, not the source's, and still a reading rather than tafsīr."
                    ) { article in
                        NavigationLink(destination: LazyDestination {
                            MiracleArticleView(article: article)
                        }) {
                            // Looked up, not read in order: the subject's symbol leads (Design Grammar section 9).
                            ResourcePageRowLabel(leading: .symbol(article.category.systemImage),
                                                 title: article.title, caption: article.summary)
                        }
                    }

                    ForEach(MiracleLevel.allCases) { level in
                        // A subject the review left empty (Mathematics: every article was a counting code) is not listed.
                        let categories = MiracleCategory.allCases.filter { $0.level == level && library.count(in: $0) > 0 }
                        Section(header: ResourceSectionHeader(level.title.uppercased(), count: categories.count, icon: level.systemImage)) {
                            ForEach(categories) { category in
                                NavigationLink(destination: LazyDestination {
                                    MiracleCategoryView(category: category)
                                }) {
                                    ResourcePageRowLabel(leading: .symbol(category.systemImage), title: category.title,
                                                         count: library.count(in: category))
                                }
                            }
                        }
                    }

                    // Every door on to the rest of the app, closest first: Proving Islam's chapters on the
                    // Quran (the signs in it this library does not carry, from its language and its
                    // preservation to what it knows of earlier scripture), then the questions behind the
                    // library (Design Grammar section 9).
                    AlsoInTheAppSection(doors: [
                        .article("ProvingScienceView"),
                        .article("ProvingIjazView"),
                        .article("ProvingPreservationView"),
                        .article("ProvingFingerprintView"),
                        .article("ProvingStylometryView"),
                        .article("ProvingSourcesView"),
                        .article("ProvingScriptureView"),
                        .article("QuranPillarView"),
                        .article("ProphetPillarView"),
                        .article("GodPillarView"),
                        .provingIslam,
                    ], footer: MiracleCreditFooter.text)
                } else {
                    let matches = results
                    if matches.isEmpty {
                        Section {
                            EmptyStateView("No articles match \"\(query)\". Try a different word, or browse the subjects.",
                                           symbol: "magnifyingglass", size: .page)
                        }
                    } else {
                        Section(header: ResourceSectionHeader("ARTICLES", count: matches.count, icon: "magnifyingglass")) {
                            ForEach(matches) { article in
                                NavigationLink(destination: LazyDestination {
                                    MiracleArticleView(article: article)
                                }) {
                                    MiracleArticleRow(article: article, showCategory: true, query: query).equatable()
                                }
                            }
                        }
                    }
                }
            } else {
                Section {
                    LoadingStateView(message: nil, symbol: "sparkles", size: .page)
                }
            }
        }
        .englishArticle()
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle("Miracles of the Quran")
        .onChange(of: searchText) { text in scheduleFilter(text) }
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBarWithShare(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                               placeholder: "Search miracles",
                               share: PageShare(link: .resource("miraclesOfQuran"), title: AppLanguage.article("Miracles of the Quran")))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #if DEBUG
        .pushDestination(isPresented: $debugOpen) {
            if let debugArticle { MiracleArticleView(article: debugArticle) }
        }
        #endif
        .task {
            guard library == nil else { return }
            let loaded = await Task.detached(priority: .userInitiated) { MiraclesStore.shared.library() }.value
            library = loaded
            results = Self.filter(loaded?.articles ?? [], query: query)
            #if DEBUG
            // "-miracleArticle <slug>" pushes one article on top of the index, the only headless way in.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-miracleArticle"), i + 1 < args.count,
               let article = loaded?.bySlug[args[i + 1]] {
                debugArticle = article
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpen = true }
            }
            #endif
        }
    }
}

/// The list styling the three library screens share.
/// One subject's articles, grouped by level only when the subject spans more than one: a single header
/// over the whole list would be noise, not structure.
struct MiracleCategoryView: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let category: MiracleCategory

    @State private var articles: [MiracleArticle]?
    @State private var searchText = ""
    /// The subject's articles matching the settled query: the index's rule, from `.onChange` 150 ms
    /// after the last keystroke and the articles' arrival, never from the body.
    @State private var results: [MiracleArticle] = []
    @State private var filterTask: Task<Void, Never>?
    @State private var barsCollapsed = false

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func scheduleFilter(_ text: String) {
        filterTask?.cancel()
        filterTask = Task { @MainActor in
            if !results.isEmpty { try? await Task.sleep(nanoseconds: 150_000_000) }
            guard !Task.isCancelled else { return }
            results = MiraclesView.filter(articles ?? [], query: text.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    @ViewBuilder
    private func row(_ article: MiracleArticle, query: String) -> some View {
        NavigationLink(destination: LazyDestination {
            MiracleArticleView(article: article)
        }) {
            MiracleArticleRow(article: article, showCategory: false, query: query).equatable()
        }
    }

    var body: some View {
        let _ = RenderCounter.hit("MiracleCategoryView")
        List {
            if let articles {
                if query.isEmpty {
                    let levels = MiracleLevel.allCases.map { level in (level, articles.filter { $0.level == level }) }
                        .filter { !$0.1.isEmpty }
                    if levels.count > 1 {
                        ForEach(levels, id: \.0) { level, rows in
                            Section(header: SectionPillHeader(title: level.title.uppercased(), count: rows.count)) {
                                ForEach(rows) { row($0, query: "") }
                            }
                        }
                    } else {
                        Section(header: SectionPillHeader(title: "ARTICLES", count: articles.count)) {
                            ForEach(articles) { row($0, query: "") }
                        }
                    }
                    Section(footer: MiracleCreditFooter()) { EmptyView() }
                } else {
                    let matches = results
                    if matches.isEmpty {
                        Section {
                            EmptyStateView("No \(category.title) articles match \"\(query)\". Try a different word, or search the whole library.",
                                           symbol: "magnifyingglass", size: .page)
                        }
                    } else {
                        Section(header: SectionPillHeader(title: "ARTICLES", count: matches.count)) {
                            ForEach(matches) { row($0, query: query) }
                        }
                    }
                }
            } else {
                Section {
                    LoadingStateView(message: nil, symbol: category.systemImage, size: .page)
                }
            }
        }
        .englishArticle()
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle(category.title)
        #if os(iOS)
        .openScreen(.miracleCategory, id: category.rawValue)
        #endif
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: searchText) { text in scheduleFilter(text) }
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBarWithShare(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                               placeholder: "Search \(category.title)",
                               share: PageShare(link: .resource("miraclesOfQuran"), title: "Miracles of the Quran"))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        .task {
            guard articles == nil else { return }
            let category = self.category
            let loaded = await Task.detached(priority: .userInitiated) {
                MiraclesStore.shared.library()?.articles(in: category) ?? []
            }.value
            articles = loaded
            results = MiraclesView.filter(loaded, query: query)
        }
    }
}

/// A row in a list of articles: the title, and under it the one line saying what the article argues.
struct MiracleArticleRow: View, Equatable {
    let article: MiracleArticle
    let showCategory: Bool
    let query: String
    private let accent: Color

    init(article: MiracleArticle, showCategory: Bool, query: String) {
        self.article = article
        self.showCategory = showCategory
        self.query = query
        accent = Settings.shared.accentColor.color
    }

    static func == (lhs: MiracleArticleRow, rhs: MiracleArticleRow) -> Bool {
        lhs.article.slug == rhs.article.slug && lhs.showCategory == rhs.showCategory && lhs.query == rhs.query && lhs.accent == rhs.accent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HighlightedSnippet(
                source: article.title,
                term: query,
                font: .body.weight(.semibold),
                accent: accent,
                fg: .primary,
                lineLimit: 2
            )

            if !article.summary.isEmpty {
                HighlightedSnippet(
                    source: article.summary,
                    term: query,
                    font: .subheadline,
                    accent: accent,
                    fg: .secondary,
                    lineLimit: 2
                )
            }

            if showCategory {
                Text("\(article.category.title) · \(article.level.title)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(accent)
            }
        }
        .padding(.vertical, 2)
    }
}

/// The library's credit: the footer of ALSO IN THE APP on the index (the sources line every signs library
/// ends with), and its own footer under a category's articles.
private struct MiracleCreditFooter: View {
    static let text = "Articles from miracles-of-quran.com, whose authors waive copyright on their own writing; quoted passages from other publishers are shortened to short attributed excerpts that link to the original. Brought to the app from Tilawa, by Jamil Hammoudeh, with permission."

    var body: some View {
        Text(verbatim: Self.text)
            .font(.caption2)
    }
}

// MARK: - One article

/// One Miracles of the Quran article, turned in place by its Previous | Next pair: the pair swaps
/// the page for its neighbour in the subject instead of pushing it (Abu, 2026-11-26: "don't make it
/// open a new page make it like Quran where it just changes the page"). Back returns to the index.
struct MiracleArticleView: View {
    @State private var article: MiracleArticle

    init(article: MiracleArticle) {
        _article = State(initialValue: article)
    }

    var body: some View {
        // Rebuilt whole on a turn, so the new page opens at its top with its own neighbours.
        MiracleArticlePage(article: article, turn: { article = $0 })
            .id(article.slug)
    }
}

/// The article's blocks under its claim, with its cards (`MiracleCard`) after the blocks they belong to.
/// In the Diagrams version only the cards and the pictures are left: the claim above them says what the
/// page argues, and the cards set it out.
private struct MiracleArticleRows: View {
    @Environment(\.articleLength) private var length

    let article: MiracleArticle

    private enum Row {
        case block(MiracleBlock)
        case card(ArticleBlock)

        var isEdgeCard: Bool {
            if case .card(.root) = self { return true }
            return false
        }
    }

    /// Every row in reading order, each keyed by the block it is or follows ("3", "3.1"), so a switch
    /// between the versions inserts and removes rows instead of redrawing them.
    private var rows: [(id: String, anchor: Int, row: Row)] {
        let cards = MiracleArticle.cards[article.slug] ?? [], figures = MiracleArticle.figures[article.slug] ?? []
        // The figures follow the opening paragraph.
        let opening = article.blocks.firstIndex { !$0.isClaim } ?? 0
        let diagrams = length == .diagrams
        var out: [(id: String, anchor: Int, row: Row)] = []
        for (index, block) in article.blocks.enumerated() {
            // The claim is set with the title above and draws nothing here.
            if !block.isClaim {
                let keeps: Bool
                if case .image = block { keeps = true } else { keeps = !diagrams }
                if keeps { out.append(("\(index)", index, .block(block))) }
            }
            if index == opening {
                for (n, figure) in figures.enumerated() { out.append(("\(index).f\(n)", index, .card(figure))) }
            }
            for (n, card) in cards.enumerated() where card.after == index {
                out.append(("\(index).\(n)", index, .card(card.block)))
            }
        }
        return out
    }

    var body: some View {
        Section {
            // Each row is one view by its type (see `OneRow`).
            ForEach(rows, id: \.id) { item in
                OneRow {
                    switch item.row {
                    case .block(let block): MiracleBlockView(block: block)
                    case .card(let block): ArticleBlockView(block: block)
                    }
                }
                .articleCardRow(when: item.row.isEdgeCard)
                // A block lands the page's search on itself; a card has a key of its own.
                .articleAnchor(item.id.contains(".") ? "miracle-card-\(item.id)" : MiracleArticle.anchor(item.anchor))
            }
        }
    }
}

/// One page of `MiracleArticleView`.
struct MiracleArticlePage: View {
    @Environment(\.appearance) private var appearance
    /// Which miracle categories are already on the stack, so an in-prose category link cannot
    /// push one the reader is standing in. See `OpenScreens.swift`.
    @Environment(\.openScreenInstances) private var openScreenInstances
    @ObservedObject private var quranData = QuranData.shared

    let article: MiracleArticle
    /// Swaps the page for a neighbour (`MiracleArticleView`).
    let turn: (MiracleArticle) -> Void

    /// Previous and next within the same subject, so an article is a place in a list rather than a
    /// cul-de-sac the reader has to back out of.
    @State private var siblings: (previous: MiracleArticle?, next: MiracleArticle?) = (nil, nil)
    /// Previous | Next side by side, the Quran reader's own pair (`SurahView.surahNavigationButtonPair`)
    /// rather than two stacked full-width rows (Abu, 2026-09-19). BOTH slots always render: at the
    /// subject's ends the dead direction stays visible but dimmed, reading "First"/"Last" where a title
    /// would be, so it says "there is nothing before this" instead of quietly going missing.
    @ViewBuilder
    private var siblingNavigationPair: some View {
        HStack(spacing: 10) {
            siblingNavigationButton(title: "Previous", target: siblings.previous,
                                    endNote: "First", systemImage: "chevron.backward", trailing: false)
            siblingNavigationButton(title: "Next", target: siblings.next,
                                    endNote: "Last", systemImage: "chevron.forward", trailing: true)
        }
    }

    @ViewBuilder
    private func siblingNavigationButton(title: String, target: MiracleArticle?, endNote: String,
                                         systemImage: String, trailing: Bool) -> some View {
        let label = HStack(spacing: 10) {
            if !trailing { siblingNavigationChevron(systemImage, enabled: target != nil) }

            VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(target != nil ? .primary : .secondary)

                Text(target?.title ?? endNote)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: trailing ? .trailing : .leading)

            if trailing { siblingNavigationChevron(systemImage, enabled: target != nil) }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())

        if let target {
            // A BUTTON, not a link: two links in one List row activate TOGETHER on any tap, and a
            // `NavigationLink` in a row draws its own grey chevron beside the accent disc. Since
            // 2026-11-26 it swaps the page in place (`MiracleArticleView`) rather than pushing one.
            Button {
                // Not while a prose link's push is in flight: the page under it would change.
                guard linkDoor == nil else { return }
                Settings.shared.hapticFeedback()
                turn(target)
            } label: {
                label
            }
            .buttonStyle(.plain)
        } else {
            label.opacity(0.55)
        }
    }

    /// The chevron in a soft accent disc - the reader's `surahNavigationChevron`, so the two pairs
    /// read as the same control.
    private func siblingNavigationChevron(_ systemImage: String, enabled: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.footnote.weight(.bold))
            .foregroundColor(enabled ? appearance.accent : .secondary)
            .frame(width: 28, height: 28)
            .background(
                Circle().fill((enabled ? appearance.accent : Color.secondary).opacity(0.16))
            )
    }

    /// An in-app link followed from the prose: another article, or a subject's index. One state for
    /// the target AND the push (`pushDestination(item:)`): a flag beside two targets built the page
    /// before the target was readable (the Settings doors' 2026-10-11 blank push).
    private enum LinkDoor {
        case article(MiracleArticle)
        case category(MiracleCategory)
    }
    @State private var linkDoor: LinkDoor?

    /// The one line the article argues, with its links.
    private var claim: (text: String, links: [MiracleLink])? {
        for block in article.blocks {
            if case .claim(let text, let links) = block { return (text, links) }
        }
        return nil
    }

    /// The subject and level ("Botany · Simple"): in the accent on its own, grey beside the lead's
    /// accent eyebrow.
    private func categoryLine(_ color: Color) -> some View {
        Text("\(article.category.title) · \(article.level.title)")
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
    }

    /// The claim as the page's IN SHORT card, the article kit's `ArticleLead` (Abu, 2026-10-03: "make
    /// it pretty like pillars and beliefs"). Drawn here rather than with `ArticleLead` itself because
    /// the claim is `MiracleProse`, which carries the article's in-prose links; the ground, the eyebrow
    /// and the faint sparkles are the lead's own. The subject line rides on the eyebrow's row, and
    /// under it when the two do not fit one line.
    private func claimLead(_ claim: (text: String, links: [MiracleLink])) -> some View {
        let accent = appearance.accent
        let eyebrow = HStack(spacing: 6) {
            Image(systemName: "sparkle")
            Text(verbatim: AppLanguage.article("IN SHORT"))
                .tracking(AppLanguage.letterSpacing(1.1))
        }
        .font(.caption.weight(.bold))
        .foregroundColor(accent)
        .accessibilityElement(children: .combine)

        let stacked = VStack(alignment: .leading, spacing: 4) {
            eyebrow
            categoryLine(.secondary)
        }

        return VStack(alignment: .leading, spacing: 8) {
            if #available(iOS 16.0, *) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        eyebrow
                        Spacer(minLength: 8)
                        categoryLine(.secondary).lineLimit(1)
                    }
                    stacked
                }
            } else {
                stacked
            }

            MiracleProse(text: claim.text, links: claim.links, style: .claim)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ArticleCardGround(accent: accent, strength: 1.25, radius: 18)
                .overlay(
                    Image(systemName: "sparkles")
                        .font(.system(size: 58, weight: .bold))
                        .foregroundColor(accent.opacity(0.07))
                        .offset(x: 8, y: 12),
                    alignment: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        )
        .padding(.vertical, 3)
        .articleCardRow()
    }

    var body: some View {
        let _ = RenderCounter.hit("MiracleArticleView")
        ScrollViewReader { proxy in
        List {
            Group {
                // The switch between the article and its diagrams (`MiracleCard`), on a page that has
                // cards; nothing on one without.
                ArticleLengthSection()

                Section {
                    if let claim {
                        claimLead(claim)
                            .articleAnchor(MiracleArticle.anchor(article.blocks.firstIndex { $0.isClaim } ?? 0))
                    } else {
                        // Two of the 202 articles argue no single claim: the subject line alone.
                        categoryLine(appearance.accent)
                            .padding(.vertical, 2)
                    }
                }

                MiracleArticleRows(article: article)

                if siblings.previous != nil || siblings.next != nil {
                    Section(header: Text("IN \(article.category.title.uppercased())")) {
                        siblingNavigationPair
                            .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                            .id("siblings")
                    }
                }

                Section(footer: MiracleCreditFooter()) { EmptyView() }
            }
            .themedListRowBackground()
        }
        .englishArticle()
        // Its search bar at the foot, the share circle beside it (the link, the article as text) and
        // the AI alone at the top right (Abu, 2026-11-24: "add a search bar to those pages with no
        // search bar like ... miracles"). The text is built when it is first needed, from the blocks
        // as they read.
        // An app without the Quran (Al-Adhan) has no verse text to search or share: the plain list,
        // as the page was before (Abu, 2026-11-24: "if it doesn't exist it's similar to what it
        // was before").
        #if HAS_QURAN
        .searchablePage(id: "Miracle-\(article.slug)", kind: .article,
                        share: PageShare(link: .miracle(article.slug), title: article.title,
                                         text: { [article] in article.plainText(quranData: QuranData.shared) },
                                         textLabel: AppLanguage.article("Share Article"),
                                         copyLabel: AppLanguage.article("Copy Article")),
                        page: { [article] in article.aiArticle(quranData: QuranData.shared) },
                        ai: { [article] in article.aiArticle(quranData: QuranData.shared) },
                        visuals: MiracleArticle.visuals(article.slug))
        #else
        .selectableArticleList()
        #endif
        #if DEBUG
        // `-miracleScrollToSiblings`: the Previous|Next pair sits under the whole article, and there
        // is no scroll tooling in the simulator, so a screenshot run needs a way to reach it.
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-miracleScrollToSiblings") else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                withAnimation { proxy.scrollTo("siblings", anchor: .center) }
            }
        }
        #endif
        .navigationTitle(article.title)
        .navigationBarTitleDisplayMode(.inline)
        // The prose's in-app links land here: `MiracleProse` routes them through `openURL` with the
        // app's own scheme, and the push happens on the List (a lazy row's destination never fires).
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == MiracleProse.scheme else { return .systemAction }
            if url.host == "article", let slug = url.pathComponents.dropFirst().first,
               let target = MiraclesStore.shared.article(slug: slug) {
                Settings.shared.hapticFeedback()
                linkDoor = .article(target)
            } else if url.host == "category", let raw = url.pathComponents.dropFirst().first,
                      let category = MiracleCategory(rawValue: raw) {
                // Not if that category is already on the stack: a category lists its articles and an
                // article's prose can link back to a category, so pushing one you are already inside
                // builds Category -> Article -> Category -> Article without end (Abu, 2026-09-19).
                // A prose link has no row to grey out, so the guard is here: the tap is simply
                // ignored, which is what "you are already there" means for an inline link.
                guard !openScreenInstances.contains(
                    OpenScreenInstance(screen: .miracleCategory, id: category.rawValue)
                ) else { return .handled }
                Settings.shared.hapticFeedback()
                linkDoor = .category(category)
            }
            return .handled
        })
        .pushDestination(item: $linkDoor) { door in
            switch door {
            case .article(let article): MiracleArticleView(article: article)
            case .category(let category): MiracleCategoryView(category: category)
            }
        }
        .task {
            #if DEBUG
            MemoryFootprint.log("Miracles article open")
            MemoryFootprint.logLater("Miracles article", delay: 12)
            #endif
            let category = article.category, slug = article.slug
            let pair = await Task.detached(priority: .utility) { () -> (MiracleArticle?, MiracleArticle?) in
                let rows = MiraclesStore.shared.library()?.articles(in: category) ?? []
                guard let at = rows.firstIndex(where: { $0.slug == slug }) else { return (nil, nil) }
                return (at > 0 ? rows[at - 1] : nil, at + 1 < rows.count ? rows[at + 1] : nil)
            }.value
            siblings = pair
        }
        }
    }
}

/// One block of an article as a list row.
struct MiracleBlockView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var quranData = QuranData.shared

    let block: MiracleBlock

    var body: some View {
        switch block {
        case .claim:
            // Set with the title above the blocks, not here.
            EmptyView()
        case .lead(let text, let links):
            MiracleProse(text: text, links: links, style: .lead)
        case .text(let text, let links):
            MiracleProse(text: text, links: links, style: .body)
        case .closer(let text, let links):
            // The closing line as the article kit's closing card (ArticleDesign.swift): a seal and a
            // soft accent ground, the way every Pillars and How-to page now ends.
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.title3)
                    .foregroundColor(appearance.accent)
                    .accessibilityHidden(true)

                MiracleProse(text: text, links: links, style: .closer)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(LinearGradient(colors: [appearance.accent.opacity(0.13), appearance.accent.opacity(0.03)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(appearance.accent.opacity(0.2), lineWidth: 1))
            )
            .padding(.top, 4)
        case .ayah(let surah, let first, let endAyah):
            // A cited range is capped at five: the point is the verse the article argues from.
            let last = min(endAyah ?? first, first + 4)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(first...max(first, last)), id: \.self) { number in
                    if let ayah = quranData.ayah(surah: surah, ayah: number) {
                        ScriptureQuote(
                            text: "“\(ayah.textEnglishSaheeh)” (Quran \(surah):\(number)).",
                            arabic: ayah.displayArabicText(surahId: surah, clean: appearance.cleanArabicText, qiraahOverride: "")
                        )
                    }
                }
            }
        case .quote(let text, let sourceLabel, let sourceURL):
            MiracleQuoteView(text: text, sourceLabel: sourceLabel, sourceURL: sourceURL)
        case .image(let path, let alt):
            MiracleImageView(path: path, alt: alt)
        }
    }
}

/// Prose with its links made tappable. The importer keeps a link only when its label survives verbatim
/// into the paragraph, so each label is located by search; labels are matched left to right and never
/// overlap. An in-app link (another article, a subject) carries the app's own scheme and is routed by
/// the article view; a citation to somebody else's site opens outward.
struct MiracleProse: View {
    enum Style { case claim, lead, body, closer }

    static let scheme = "alislam-miracle"

    let text: String
    let links: [MiracleLink]
    let style: Style
    /// The linked, tinted paragraph, built once per (text, links, accent): it was rebuilt on every
    /// body evaluation of every paragraph (a `range(of:)` per link), and the article's rows
    /// re-evaluate on every Settings publish.
    private let attributed: AttributedString

    private final class Box {
        let value: AttributedString
        init(_ value: AttributedString) { self.value = value }
    }
    nonisolated(unsafe) private static let memo: NSCache<NSString, Box> = {
        let cache = NSCache<NSString, Box>()
        cache.countLimit = 400
        return cache
    }()

    init(text: String, links: [MiracleLink], style: Style) {
        self.text = text
        self.links = links
        self.style = style
        let accent = Settings.shared.accentColor.color
        // The hex rides beside the case: `.custom` resolves through it, so the case alone does not
        // move while the Appearance color picker is dragged and the memo kept the old color.
        let key = "\(text.hashValue):\(links.count):\(Settings.shared.accentColor.rawValue):\(Settings.shared.customAccentColorHex)" as NSString
        if let cached = Self.memo.object(forKey: key) {
            attributed = cached.value
        } else {
            let built = Self.build(text: text, links: links, accent: accent)
            Self.memo.setObject(Box(built), forKey: key)
            attributed = built
        }
    }

    @Environment(\.openURL) private var openURL

    var body: some View {
        #if os(iOS)
        // Drag-selectable (Abu, 2026-10-19), the same text view the article kit's paragraphs use. The
        // in-prose links keep working: a tap goes to the page's `openURL` handler, the route the `Text`
        // form took, and the string's own accent + underline draw them.
        SelectableAttributedProse(
            attributed: attributed,
            textStyle: style == .claim ? .title2 : .body,
            weight: uiWeight,
            italic: style == .closer,
            lineSpacing: 4,   // the `Text` line pitch, see `ArticleParagraph`
            onLink: { openURL($0) }
        )
        #else
        plainText
        #endif
    }

    #if os(iOS)
    private var uiWeight: UIFont.Weight {
        switch style {
        case .claim: return .bold
        case .lead, .closer: return .semibold
        case .body: return .regular
        }
    }
    #else
    private var plainText: some View {
        let base = Text(attributed)
        return (style == .closer ? base.italic() : base)
            .font(font)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var font: Font {
        switch style {
        case .claim: return .title2.weight(.bold)
        case .lead: return .body.weight(.semibold)
        case .body: return .body
        case .closer: return .body.weight(.semibold)
        }
    }
    #endif

    private static func build(text: String, links: [MiracleLink], accent: Color) -> AttributedString {
        var result = AttributedString(text)
        guard !links.isEmpty else { return result }
        var claimed: [Range<String.Index>] = []
        for link in links {
            var from = text.startIndex
            var found: Range<String.Index>?
            while from < text.endIndex, let range = text.range(of: link.label, range: from..<text.endIndex) {
                if !claimed.contains(where: { $0.overlaps(range) }) { found = range; break }
                from = text.index(after: range.lowerBound)
            }
            guard let range = found, let url = destination(for: link) else { continue }
            claimed.append(range)
            guard let lower = AttributedString.Index(range.lowerBound, within: result),
                  let upper = AttributedString.Index(range.upperBound, within: result) else { continue }
            result[lower..<upper].link = url
            result[lower..<upper].foregroundColor = accent
            result[lower..<upper].underlineStyle = .single
        }
        return result
    }

    private static func destination(for link: MiracleLink) -> URL? {
        if let slug = link.slug { return URL(string: "\(Self.scheme)://article/\(slug)") }
        if let category = link.category { return URL(string: "\(Self.scheme)://category/\(category)") }
        if let url = link.url { return URL(string: url) }
        return nil
    }
}

/// A short excerpt from an outside publisher, with its source one tap away. The passage was trimmed at
/// import, so this row's job is to keep the attribution visible.
private struct MiracleQuoteView: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let sourceLabel: String
    let sourceURL: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text)
                .font(.body)
                .italic()
                .foregroundStyle(.secondary)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)

            if let url = URL(string: sourceURL), !sourceURL.isEmpty {
                Link(destination: url) {
                    Label(sourceLabel.isEmpty ? sourceURL : sourceLabel, systemImage: "safari")
                        .font(.caption.weight(.semibold))
                        .lineLimit(2)
                }
                .tint(appearance.accent)
            } else if !sourceLabel.isEmpty {
                Text(sourceLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 12)
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 2)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Illustrations

/// An article illustration from the CDN. The frame says whether it is loading or failed rather than
/// sitting as an empty box (some of these are multi-megabyte animations; four are already gone
/// upstream), and an animated GIF plays, because the diagrams are the point of the picture.
private struct MiracleImageView: View {
    @StateObject private var loader = MiracleImageLoader()

    let path: String
    let alt: String

    var body: some View {
        VStack(spacing: 6) {
            switch loader.state {
            case .loaded(let image, let aspect):
                MiracleAnimatedImage(image: image)
                    .aspectRatio(aspect, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            case .failed:
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.secondary.opacity(0.08))
                    .frame(height: 96)
                    .overlay(
                        Label("Image unavailable", systemImage: "photo")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    )
                    // A tap asks again: the frame stayed "unavailable" for as long as the page was open,
                    // back in range or not, and only leaving the page and returning tried it again
                    // (2026-12-25).
                    .contentShape(Rectangle())
                    .onTapGesture { Task { await loader.load(path: path) } }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(Text("Try Again"))
            case .loading:
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.secondary.opacity(0.08))
                    .aspectRatio(4 / 3, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .overlay(LoadingStateView(message: nil, symbol: "photo", size: .page))
            }

            if !alt.isEmpty {
                Text(alt)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
        .task(id: path) { await loader.load(path: path) }
    }
}

/// A `UIImageView`, so an animated `UIImage` actually animates (`Image` shows the first frame only).
private struct MiracleAnimatedImage: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView(image: image)
        view.contentMode = .scaleAspectFit
        view.clipsToBounds = true
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return view
    }

    func updateUIView(_ view: UIImageView, context: Context) {
        if view.image !== image { view.image = image }
    }
}

@MainActor
final class MiracleImageLoader: ObservableObject {
    enum State {
        case loading
        case loaded(UIImage, CGFloat)
        case failed
    }

    @Published var state: State = .loading

    /// Decoded images, shared across the library and dropped under memory pressure; the bytes
    /// themselves sit in the URL cache, so a re-open re-decodes without re-downloading. Bounded:
    /// 48 MB on the full tier, 16 MB on the reduced one (a 40-frame animation at 480 px is ~27 MB,
    /// and an article with several used to hold well over 100 MB until the system evicted).
    private static let decoded: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 48 << 20
        return cache
    }()

    /// At most two illustrations downloading and decoding at once per process, so the first one
    /// appears before the sixth is requested (every image of an article used to start together).
    private actor LoadGate {
        private var slots = 2
        private var waiters: [CheckedContinuation<Void, Never>] = []

        func acquire() async {
            if slots > 0 {
                slots -= 1
                return
            }
            await withCheckedContinuation { waiters.append($0) }
        }

        func release() {
            if waiters.isEmpty {
                slots += 1
            } else {
                waiters.removeFirst().resume()
            }
        }
    }
    private static let gate = LoadGate()

    /// Drops every decoded illustration (the shared memory-warning trim, `MemoryTrim`); a visible
    /// image re-decodes from the URL cache on its next appearance.
    static func purgeDecodedImages() {
        decoded.removeAllObjects()
    }
    private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.urlCache = URLCache(memoryCapacity: 16 << 20, diskCapacity: 256 << 20, diskPath: "miracles-images")
        // Fail fast: an offline reader sees "Image unavailable" in 20 s, not after the default
        // minute per image, and the placeholder never spins waiting for connectivity.
        config.timeoutIntervalForRequest = 20
        // The whole picture gets two minutes. At twenty seconds for all of it, a large animation on a slow
        // connection was cut off while it was still arriving and read "Image unavailable" every time
        // (2026-12-25). A connection that stops answering still fails in twenty seconds (the line above).
        config.timeoutIntervalForResource = 120
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    func load(path: String) async {
        if let cached = Self.decoded.object(forKey: path as NSString) {
            state = .loaded(cached, Self.aspect(of: cached))
            return
        }
        guard let url = MiraclesStore.shared.imageURL(path: path) else {
            state = .failed
            return
        }
        state = .loading
        let reduced = AppPerformance.shouldAvoidBroadPrewarm
        Self.decoded.totalCostLimit = reduced ? 16 << 20 : 48 << 20
        let maxFrames = reduced ? 24 : Self.maxFrames
        let maxPixels = reduced ? 360 : Self.maxPixels
        await Self.gate.acquire()
        defer { Task { await Self.gate.release() } }
        do {
            let (data, response) = try await Self.session.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                state = .failed
                return
            }
            let image = await Task.detached(priority: .userInitiated) { Self.decode(data, maxFrames: maxFrames, maxPixels: maxPixels) }.value
            guard let image else {
                state = .failed
                return
            }
            Self.decoded.setObject(image, forKey: path as NSString, cost: Self.cost(of: image))
            state = .loaded(image, Self.aspect(of: image))
        } catch {
            state = .failed
        }
    }

    private static func aspect(of image: UIImage) -> CGFloat {
        image.size.height > 0 ? image.size.width / image.size.height : 4 / 3
    }

    private static func cost(of image: UIImage) -> Int {
        let frames = image.images?.count ?? 1
        return Int(image.size.width * image.size.height * image.scale * image.scale * 4) * frames
    }

    /// Frame cap and size cap keep a 288-frame animation from decoding into hundreds of megabytes: the
    /// frames are sampled evenly and rendered at most 480 points wide, which is what the column shows
    /// (24 frames at 360 points on the reduced tier).
    nonisolated private static let maxFrames = 40
    nonisolated private static let maxPixels = 480

    nonisolated private static func decode(_ data: Data, maxFrames: Int, maxPixels: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return UIImage(data: data) }
        let count = CGImageSourceGetCount(source)
        // A still is decoded here, off the main thread (2026-12-26): left as data it was decoded on the
        // main thread in the frame that first drew it.
        guard count > 1 else { return UIImage(data: data).map { $0.preparingForDisplay() ?? $0 } }

        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        let step = max(1, Int((Double(count) / Double(maxFrames)).rounded(.up)))
        var frames: [UIImage] = []
        var duration: Double = 0
        var index = 0
        while index < count {
            guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, index, thumbnailOptions as CFDictionary) else {
                index += step
                continue
            }
            frames.append(UIImage(cgImage: cgImage))
            // The sampled frame stands in for the ones skipped, so it holds their delays too.
            var stepDuration: Double = 0
            for offset in 0..<step where index + offset < count {
                stepDuration += frameDelay(source, index + offset)
            }
            duration += stepDuration
            index += step
        }
        guard !frames.isEmpty else { return UIImage(data: data) }
        if frames.count == 1 { return frames[0] }
        return UIImage.animatedImage(with: frames, duration: max(0.1, duration))
    }

    nonisolated private static func frameDelay(_ source: CGImageSource, _ index: Int) -> Double {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] else { return 0.1 }
        let containers: [CFString] = [kCGImagePropertyGIFDictionary, kCGImagePropertyPNGDictionary, kCGImagePropertyWebPDictionary]
        for key in containers {
            guard let dict = properties[key] as? [CFString: Any] else { continue }
            let unclamped = (dict[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
                ?? (dict[kCGImagePropertyAPNGUnclampedDelayTime] as? Double)
                ?? (dict[kCGImagePropertyWebPUnclampedDelayTime] as? Double)
            let clamped = (dict[kCGImagePropertyGIFDelayTime] as? Double)
                ?? (dict[kCGImagePropertyAPNGDelayTime] as? Double)
                ?? (dict[kCGImagePropertyWebPDelayTime] as? Double)
            let delay = unclamped ?? clamped ?? 0.1
            // Browsers treat a zero or near-zero delay as 100 ms; so does this.
            return delay < 0.011 ? 0.1 : delay
        }
        return 0.1
    }
}
#endif
