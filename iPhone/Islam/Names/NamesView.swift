import SwiftUI

struct NameOfAllah: Identifiable, Equatable {
    let number: Int
    let id: String
    let name: String
    let transliteration: String
    let found: String
    let meaning: String
    let otherNames: [String]
    let desc: String
    let numberArabic: String
    let displayArabicName: String
    let searchTokens: [String]
    /// The transliteration folded for spelling (`SpellingFold`): "rahmaan", "rehman" and "rahman"
    /// are one name, and so are "kareem" and the "Al-Karim" the data happens to carry.
    let spelling: SpellingFold.Entry
    let firstFoundSurah: Int?
    let firstFoundAyah: Int?

    /// Every stored property that isn't a raw source field is derived here, in the one init.
    init(number: Int, name: String, transliteration: String, found: String,
         meaning: String, otherNames: [String], desc: String) {
        self.number = number
        self.name = name
        self.transliteration = transliteration
        self.found = found
        self.meaning = meaning
        self.otherNames = otherNames
        self.desc = desc

        id = "\(number)"
        numberArabic = arabicNumberString(from: number)
        let deacriticizedName = name.removeDiacriticsFromLastLetter()
        displayArabicName = deacriticizedName.contains(" ")
            ? deacriticizedName.split(separator: " ").joined(separator: "\n")
            : deacriticizedName
        // No Quran references in an app without the Quran domain (`HAS_QURAN` is defined by the
        // projects that ship it; companions define nothing and all of this compiles out): the
        // first-found ayah would be a link to nowhere, so it is never derived - which is also what
        // hides every "First Found" line and "View First Found" button downstream (they key off
        // these). The found string is likewise dropped from search - "(2:255)" should match nothing
        // in an app with no Quran to resolve it in; the empty token keeps the array's index contract.
        #if HAS_QURAN
        let firstFound = Self.parseFirstFound(found)
        let foundToken = Self.clean(found)
        #else
        let firstFound: (surah: Int, ayah: Int)? = nil
        let foundToken = ""
        #endif
        firstFoundSurah = firstFound?.surah
        firstFoundAyah = firstFound?.ayah

        spelling = SpellingFold.Entry(names: [transliteration])
        searchTokens = [
            Self.clean(name),
            Self.clean(transliteration),
            Self.clean(meaning),
            otherNames.map(Self.clean).joined(separator: " "),
            Self.clean(desc),
            foundToken,
            "\(number)",
            numberArabic
        ]
    }

    private static func clean(_ s: String) -> String {
        let unwanted: Set<Character> = ["[", "]", "(", ")", "-", "'", "\""]
        let stripped = s
            .normalizingArabicIndicDigitsToWestern
            .filter { !unwanted.contains($0) }
        // The Latin marks first: stripping accents alone leaves ʿ and ʾ standing in "Al-ʿAlīm".
        let plain = stripped.foldingLatinDiacritics
        return (plain.applyingTransform(.stripDiacritics, reverse: false) ?? plain).lowercased()
    }

    private static func parseFirstFound(_ found: String) -> (surah: Int, ayah: Int)? {
        let pattern = #"\((\d+)\s*:\s*(\d+)\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let fullRange = NSRange(found.startIndex..<found.endIndex, in: found)
        guard let match = regex.firstMatch(in: found, range: fullRange), match.numberOfRanges >= 3,
              let surahRange = Range(match.range(at: 1), in: found),
              let ayahRange = Range(match.range(at: 2), in: found),
              let surah = Int(found[surahRange]),
              let ayah = Int(found[ayahRange]) else {
            return nil
        }
        return (surah, ayah)
    }

    var firstFoundShort: String {
        guard let closingParen = found.firstIndex(of: ")") else { return found }
        return String(found[...closingParen])
    }

    /// Which of the three *displayed* fields (Arabic name, transliteration, meaning) actually contain the
    /// query. A name can also match on hidden fields (`desc`, `otherNames`, `found`), in which case all three
    /// are false and the collapsed row shows no highlight - correct, since the match isn't visible. When a
    /// displayed field does match, its flag drives `guaranteeMatch` so that field always shows at least one
    /// highlight even if the highlighter's normalization differs from this search's (e.g. `ḥ` vs `h`).
    /// Indices mirror `searchTokens`: [0] = Arabic name, [1] = transliteration, [2] = meaning.
    /// One-entry memo for the cleaned query: during a search, every visible row cleans the SAME raw
    /// query per keystroke - up to ~99 identical diacritic-strips per character typed. Main-thread only,
    /// like the row bodies that call it.
    private static var cleanedQueryMemo: (raw: String, cleaned: String) = ("", "")

    private static func cleanedQuery(_ raw: String) -> String {
        if cleanedQueryMemo.raw == raw { return cleanedQueryMemo.cleaned }
        let cleaned = clean(raw)
        cleanedQueryMemo = (raw, cleaned)
        return cleaned
    }

    func displayedFieldMatches(query rawQuery: String) -> (arabic: Bool, transliteration: Bool, meaning: Bool) {
        let q = Self.cleanedQuery(rawQuery)
        guard !q.isEmpty, searchTokens.count >= 3 else { return (false, false, false) }
        return (
            arabic: searchTokens[0].contains(q),
            transliteration: searchTokens[1].contains(q),
            meaning: searchTokens[2].contains(q)
        )
    }
}

/// The NamesOfAllah.json shapes: the data path for apps without the Quran domain's pack reader,
/// and the fallback for the ones with it (`NamesOfAllahFallback.json` is this shape). Handles both
/// historical layouts: a bare array or the {code, status, data} wrapper, with the translation flat
/// or nested under "en".
private struct JSONNamesRoot: Decodable {
    let code: Int
    let status: String
    let data: [JSONNameRecord]
}

private struct JSONNameRecord: Decodable {
    let number: Int
    let name: String
    let transliteration: String
    let found: String
    let meaning: String
    let desc: String
    let otherNames: [String]

    private struct Translation: Decodable {
        let meaning: String
        let desc: String
    }

    private enum CodingKeys: String, CodingKey {
        case name, transliteration, number, found, meaning, desc, en, otherNames
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        number = try c.decode(Int.self, forKey: .number)
        name = try c.decode(String.self, forKey: .name)
        transliteration = try c.decode(String.self, forKey: .transliteration)
        found = try c.decode(String.self, forKey: .found)
        otherNames = try c.decodeIfPresent([String].self, forKey: .otherNames) ?? []

        if let flatMeaning = try c.decodeIfPresent(String.self, forKey: .meaning),
           let flatDesc = try c.decodeIfPresent(String.self, forKey: .desc) {
            meaning = flatMeaning
            desc = flatDesc
        } else {
            let en = try c.decode(Translation.self, forKey: .en)
            meaning = en.meaning
            desc = en.desc
        }
    }
}

final class NamesViewModel: ObservableObject {
    enum LoadState: Equatable {
        case idle
        case loading
        case ready
        case failed
    }

    static let shared: NamesViewModel = {
        let model = NamesViewModel()
        // The watch loads the names when the page is first opened (`retryIfNeeded` handles `.idle`),
        // not at launch: the pack parse was on the cold-launch path of an app opened for prayer times.
        #if !os(watchOS)
        model.startLoading()
        #endif
        return model
    }()

    @Published var namesOfAllah: [NameOfAllah] = []
    /// A name the list should scroll to and open as it appears (a Reminder of the Day card's door).
    @Published var pendingNameNumber: Int?
    @Published private(set) var firstFoundTargetsByNameNumber: [Int: (surahID: Int, ayahID: Int)] = [:]
    @Published private(set) var loadState: LoadState = .idle
    /// Why the last load failed, for the Try Again row: a user report that says "the pack was not in
    /// the bundle" or "the pack could not be read" is one that can be acted on.
    @Published private(set) var failureReason: String?
    private var filterCache = [String: [NameOfAllah]]()
    private var loadTask: Task<Void, Never>?

    private init() {}

    private func startLoading() {
        guard loadTask == nil else { return }
        // .userInitiated, not .utility: the LAUNCH SCREEN's reveal awaits `waitUntilLoaded`, and
        // .utility is the QoS tier Low Power Mode throttles hardest - under LPM a tiny 100-entry
        // parse could ride the throttle toward the 8s cap while the launch sat on it.
        loadTask = Task(priority: .userInitiated) { [weak self] in
            await self?.loadNames()
        }
    }

    var isReadyForUI: Bool {
        loadState == .ready
    }

    /// Re-runs a load that failed (or somehow never ran). Called as the page appears and from its
    /// Try Again row, so a one-off failure at launch is retried the moment someone actually looks for
    /// the names, instead of the page opening on its header and description with no names under
    /// them for the rest of the session. Main thread only (it publishes).
    func retryIfNeeded() {
        switch loadState {
        case .failed:
            // The finished task's own nil-out hops through the main queue; don't wait for it.
            loadTask = nil
            loadState = .loading
            startLoading()
        case .idle:
            startLoading()
        case .loading, .ready:
            break
        }
    }

    /// Wall-clock capped: this gates the LAUNCH SCREEN reveal (LaunchScreen awaits it with no cap of
    /// its own), and the uncapped loop had no escape if the load task never ran or wedged before
    /// setting `.ready`/`.failed` - a permanently stranded launch. Eight seconds is far beyond any
    /// real parse of a 100-entry JSON; past it, launching with the names still loading beats a hang.
    func waitUntilLoaded() async {
        for _ in 0..<320 {
            let state = await MainActor.run { self.loadState }
            if state == .ready || state == .failed {
                return
            }
            // Never started (the watch defers the load past the reveal): nothing to wait for.
            if state == .idle, loadTask == nil {
                return
            }
            try? await Task.sleep(nanoseconds: 25_000_000)
        }
    }

    private func loadNames() async {
        await MainActor.run {
            loadState = .loading
        }

        #if DEBUG
        // `-failNamesLoad`: every attempt fails on purpose while the flag is present, so the page's
        // failed state and its Try Again row can be screenshotted. (Without the flag, the same
        // retry path was verified end to end: two forced failures, then the names appeared.)
        if ProcessInfo.processInfo.arguments.contains("-failNamesLoad") {
            await MainActor.run { self.loadState = .failed }
            return
        }
        #endif

        defer {
            Task { @MainActor in
                self.loadTask = nil
            }
        }

        // Three sources, tried in order; the first that yields records wins.
        //   1. namesofallah.qpk (7 KB against the 25.9 KB JSON it replaced; the Quran packs'
        //      container, verified field-for-field). Apps without the Quran domain (no `HAS_QURAN`)
        //      compile no Quran symbol and start at 2.
        //   2. NamesOfAllah.json, where an app still bundles it.
        //   3. `NamesOfAllahFallback.json`, compiled into the executable. One install in the wild kept
        //      failing on the pack (never reproduced here; the reason is now logged and shown on the
        //      page), and a string literal cannot go missing from a bundle, refuse to map, or fail
        //      to decode - so the page can no longer come up empty because of one file.
        var records: [NameRecord] = []
        var source = ""
        var packProblem: String?

        #if HAS_QURAN
        var packURL = QuranPackLoader.url("namesofallah")
        #if DEBUG
        // `-namesPackUnreadable`: pretend the pack is gone, so the fallbacks can be exercised.
        if ProcessInfo.processInfo.arguments.contains("-namesPackUnreadable") { packURL = nil }
        #endif
        if let url = packURL {
            // Mapped first (free), then a plain copy into memory: a file that will not map on some
            // storage still reads, and a 7 KB pack costs nothing to copy.
            if let pack = NamesPack(url: url) ?? NamesPack(url: url, mapped: false) {
                records = pack.records.map {
                    (number: $0.number, name: $0.name, transliteration: $0.transliteration,
                     found: $0.found, meaning: $0.meaning, otherNames: $0.otherNames, desc: $0.desc)
                }
                source = "namesofallah.qpk"
            } else {
                packProblem = NamesPack.failureDescription(url: url)
            }
        } else {
            packProblem = String(localized: "namesofallah.qpk is not in the bundle")
        }
        #endif

        if records.isEmpty,
           let url = Bundle.main.url(forResource: "NamesOfAllah", withExtension: "json"),
           let data = try? Data(contentsOf: url, options: .mappedIfSafe),
           let decoded = Self.decodeJSONNames(data) {
            records = decoded
            source = "NamesOfAllah.json"
        }
        if records.isEmpty, let decoded = Self.decodeJSONNames(Data(NamesOfAllahFallback.json.utf8)) {
            records = decoded
            source = "the built-in copy"
        }

        if let packProblem {
            // Loud on purpose: the page still works, but this is the line that explains a report.
            logger.error("⚠️ 99 Names: the pack could not be used (\(packProblem)); loaded \(records.count) names from \(source).")
        }

        guard !records.isEmpty else {
            let reason = packProblem ?? String(localized: "No copy of the names could be read.")
            logger.error("❌ 99 Names: no source produced any names. \(reason)")
            await MainActor.run {
                self.failureReason = reason
                self.loadState = .failed
            }
            return
        }

        let names = records.map {
            NameOfAllah(number: $0.number, name: $0.name, transliteration: $0.transliteration,
                        found: $0.found, meaning: $0.meaning, otherNames: $0.otherNames, desc: $0.desc)
        }
        var targets = [Int: (surahID: Int, ayahID: Int)]()
        targets.reserveCapacity(names.count)
        for name in names {
            guard let surah = name.firstFoundSurah,
                  let ayah = name.firstFoundAyah else { continue }
            targets[name.number] = (surahID: surah, ayahID: ayah)
        }
        let finalizedTargets = targets

        await MainActor.run {
            self.namesOfAllah = names
            self.firstFoundTargetsByNameNumber = finalizedTargets
            self.filterCache.removeAll(keepingCapacity: true)
            self.failureReason = nil
            self.loadState = .ready
        }
    }

    private typealias NameRecord = (number: Int, name: String, transliteration: String, found: String,
                                    meaning: String, otherNames: [String], desc: String)

    /// Either historical JSON shape: a bare array or the {code, status, data} wrapper.
    private static func decodeJSONNames(_ data: Data) -> [NameRecord]? {
        let decoder = JSONDecoder()
        let decoded: [JSONNameRecord]
        if let array = try? decoder.decode([JSONNameRecord].self, from: data) {
            decoded = array
        } else if let root = try? decoder.decode(JSONNamesRoot.self, from: data) {
            decoded = root.data
        } else {
            return nil
        }
        return decoded.map {
            (number: $0.number, name: $0.name, transliteration: $0.transliteration,
             found: $0.found, meaning: $0.meaning, otherNames: $0.otherNames, desc: $0.desc)
        }
    }

    func filteredNames(cleanedQuery: String) -> [NameOfAllah] {
        guard !cleanedQuery.isEmpty else { return namesOfAllah }

        if let cached = filterCache[cleanedQuery] {
            return cached
        }

        let spellings = LatinSpelling.alternatives(of: cleanedQuery)
        let direct = namesOfAllah.filter { name in
            if cleanedQuery.allSatisfy(\.isNumber), let n = Int(cleanedQuery) {
                return name.number == n
            }
            return name.searchTokens.contains { $0.contains(cleanedQuery) || $0.containsAny(of: spellings) }
                || Int(cleanedQuery) == name.number
        }
        // Nothing spelled that way: fold the spelling and ask again. A fallback only, so every query
        // that already finds a name returns exactly what it did before.
        let found = direct.isEmpty
            ? SpellingFold.matches(cleanedQuery, in: namesOfAllah, entry: \.spelling)
            : direct
        // The name that was typed leads the names whose description merely mentions it ("malik"
        // listed every name glossed with "king" in number order). A number is not a name.
        let matches = cleanedQuery.allSatisfy(\.isNumber) ? found
            : SearchRank.sorted(found, by: cleanedQuery) { [$0.transliteration, $0.name, $0.meaning] + $0.otherNames }
        // Every distinct prefix a user ever types lands here; without a bound the cache grows for the
        // app's lifetime. Recomputing a miss is a filter over 99 names, so wholesale eviction is fine.
        if filterCache.count >= 128 {
            filterCache.removeAll(keepingCapacity: true)
        }
        filterCache[cleanedQuery] = matches
        return matches
    }
}

struct NamesView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Two names across at the accessibility text sizes, where three squeezed each name's line.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var nameGridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: dynamicTypeSize.isAccessibilitySize ? 2 : 3)
    }
    /// Six names across on an iPad's or a Mac's wide page, twice the phone's three.
    private var wideNameColumns: WideColumns? {
        dynamicTypeSize.isAccessibilitySize ? nil : .init(6, tile: 108)
    }
    private var nameGridChunk: Int {
        tileGridChunk(columns: nameGridColumns.count, wide: wideNameColumns?.count ?? 0)
    }
    #if HAS_QURAN
    @ObservedObject var quranData = QuranData.shared
    #endif
    @ObservedObject var namesData = NamesViewModel.shared

    @State private var searchText = ""
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    @State private var expandedNameNumbers = Set<Int>()
    #if os(iOS)
    /// How the names are listed, chosen on the pill beside their title.
    private enum Order: String {
        case number, alphabetical, theme

        var title: String {
            switch self {
            case .number: return String(localized: "By Number")
            case .alphabetical: return String(localized: "Alphabetical")
            case .theme: return String(localized: "By Theme", comment: "The 99 Names of Allah in groups: mercy, power, knowledge")
            }
        }

        var systemImage: String {
            switch self {
            case .number: return "list.number"
            case .alphabetical: return "textformat.abc"
            case .theme: return "tag"
            }
        }
    }

    @AppStorage("namesOrder") private var orderRaw = Order.number.rawValue
    private var order: Order {
        let stored = Order(rawValue: orderRaw) ?? .number
        return stored == .theme && !NamesDetailsStore.isBundled ? .number : stored
    }
    /// The theme the list is narrowed to (`NameThemeChips`), in any order: nil is all 99.
    @State private var activeTheme: String?
    /// The themes parse off the main thread: the list turns to them when they are in.
    @ObservedObject private var themesReady = NamesDetailsStore.shared.readiness
    #if DEBUG
    /// `-openNameDetail <number>`: that name's page pushed as the list appears, for screenshots.
    @State private var debugOpenName = false
    private static var debugNameNumber: Int? {
        guard let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-openNameDetail"),
              ProcessInfo.processInfo.arguments.indices.contains(idx + 1) else { return nil }
        return Int(ProcessInfo.processInfo.arguments[idx + 1])
    }
    #endif
    #endif
    
    /// Cached so the diacritic-stripping `clean()` only runs when the query changes - not on every `body`
    /// re-eval (expand/collapse, favorite toggles, font switches all re-run body but leave the query alone).
    @State private var cleanedSearch = ""

    private static func clean(_ s: String) -> String {
        let unwanted: Set<Character> = ["[", "]", "(", ")", "-", "'", "\""]
        let stripped = s
            .normalizingArabicIndicDigitsToWestern
            .filter { !unwanted.contains($0) }
        // The Latin marks first: stripping accents alone leaves ʿ and ʾ standing in "Al-ʿAlīm".
        let plain = stripped.foldingLatinDiacritics
        return (plain.applyingTransform(.stripDiacritics, reverse: false) ?? plain).lowercased()
    }

    private var filteredNames: [NameOfAllah] {
        // Typed with tashkeel: the names carrying the typed marks first (`TashkeelRank`); the cleaned
        // query has dropped them.
        let names = TashkeelRank.sorted(namesData.filteredNames(cleanedQuery: cleanedSearch), by: searchText) { [$0.name] }
        #if os(iOS)
        let chosen: [NameOfAllah]
        if let activeTheme, NamesDetailsStore.shared.themesIfLoaded != nil {
            chosen = names.filter { NamesDetailsStore.shared.detail($0.number)?.theme == activeTheme }
        } else {
            chosen = names
        }
        // By Theme keeps the numbers' order here: `themedSections` gives each theme its own title.
        return order == .alphabetical ? Self.alphabetical(chosen) : chosen
        #else
        return names
        #endif
    }

    #if os(iOS)
    /// By the name itself, past its "the": every one of them would stand under A otherwise. In an Arabic
    /// script, by the Arabic letters.
    private static func alphabetical(_ names: [NameOfAllah]) -> [NameOfAllah] {
        let arabic = AppLanguage.isArabicScript
        func key(_ name: NameOfAllah) -> String {
            if arabic {
                let word = name.name.applyingTransform(.stripDiacritics, reverse: false) ?? name.name
                return word.hasPrefix("ال") ? String(word.dropFirst(2)) : word
            }
            let word = name.transliteration.foldingLatinDiacritics.lowercased()
            guard let dash = word.firstIndex(of: "-"), word.distance(from: word.startIndex, to: dash) <= 3 else { return word }
            return String(word[word.index(after: dash)...])
        }
        let locale = Locale(identifier: arabic ? "ar" : "en")
        return names.map { ($0, key($0)) }
            .sorted { $0.1.compare($1.1, locale: locale) == .orderedAscending }
            .map(\.0)
    }

    /// The themes on show with their names, once the pack is in memory: all of them, or the one a chip
    /// narrowed the list to.
    private func themedNames(_ names: [NameOfAllah]) -> [ThemedNames]? {
        guard order == .theme, let themes = NamesDetailsStore.shared.themesIfLoaded, !themes.isEmpty else { return nil }
        let byTheme = Dictionary(grouping: names) { NamesDetailsStore.shared.detail($0.number)?.theme ?? "" }
        return themes.compactMap { theme in byTheme[theme.id].map { ThemedNames(theme: theme, names: $0) } }
    }

    private struct ThemedNames: Identifiable {
        let theme: NamesDetailsStore.Theme
        let names: [NameOfAllah]
        var id: String { theme.id }
    }

    /// By Theme: each theme's names under its own title.
    private func themedSections(_ groups: [ThemedNames], favoriteSet: Set<Int>, hasActiveSearch: Bool, proxy: ScrollViewProxy) -> some View {
        ForEach(groups) { group in
            Section(header: SectionPillHeader(title: group.theme.label.localizedDisplay.localizedUppercase, count: group.names.count,
                                              icon: "tag")) { }
                .padding(.bottom, -12)
            namesSections(filteredNames: group.names, favoriteSet: favoriteSet, hasActiveSearch: hasActiveSearch, proxy: proxy, theme: group.id)
        }
    }

    /// The AI matches' own order, for as long as the page is open: nil is best match first, as the search ranked them.
    /// This list opens first on a search and had no sort at all, where the names' should always stand (Abu, 2026-12-30).
    @State private var matchOrder: Order?

    private var orderedAIHits: [NameOfAllah] {
        switch matchOrder {
        case .number: return aiHits.sorted { $0.number < $1.number }
        case .alphabetical: return Self.alphabetical(aiHits)
        case .theme, nil: return aiHits
        }
    }

    private var matchSortPill: some View {
        let best = String(localized: "Best Match")
        return ListSortPill(matchOrder?.title ?? best) {
            MenuChoiceRows(String(localized: "Order"),
                           choices: [MenuChoice(Order?.none, best, systemImage: "star")]
                               + [Order.number, .alphabetical].map { MenuChoice(Optional($0), $0.title, systemImage: $0.systemImage) },
                           selection: matchOrder) { chosen in
                withAnimation(.easeInOut(duration: 0.22)) { matchOrder = chosen }
            }
        }
    }

    private var sortPill: some View {
        ListSortPill(order.title) {
            MenuChoiceRows(String(localized: "Order"),
                           choices: ([.number, .alphabetical] + (NamesDetailsStore.isBundled ? [.theme] : [])).map { (order: Order) in
                               MenuChoice(order, order.title, systemImage: order.systemImage)
                           },
                           selection: order) { chosen in
                withAnimation(.easeInOut(duration: 0.22)) { orderRaw = chosen.rawValue }
            }
        }
    }
    #endif

    /// Collapse state for the favorites section, same as the Quran tab's Favorite Surahs.
    @AppStorage("showFavoriteNames") private var showFavoriteNames = true

    private func favoriteNames(in favoriteSet: Set<Int>) -> [NameOfAllah] {
        namesData.namesOfAllah
            .filter { favoriteSet.contains($0.number) }
            .sorted { $0.number < $1.number }
    }

    #if os(iOS)
    // AI (semantic) name search - the hadith book search's exact grammar, over the 99 names:
    // on-device meaning matching over the transliteration/meaning/description, shown automatically
    // above the keyword matches. No mode to enter; the section appears (with one-time build
    // progress the first time) whenever it can help.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var aiHits: [NameOfAllah] = []
    @State private var aiSearchTask: Task<Void, Never>?

    private static let semanticCorpusID = "names-en"

    /// True when the live query is one the semantic engine can answer (English text, long enough).
    private var aiQueryEligible: Bool {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return SemanticSearchEngine.isSupported
            && trimmed.count >= 3
            && !trimmed.containsArabicScript
    }

    private func prepareSemanticCorpus() {
        guard SemanticSearchEngine.isSupported, !semanticEngine.isReady(Self.semanticCorpusID) else { return }
        let names = namesData.namesOfAllah
        guard !names.isEmpty else { return }
        // Every English-meaning field per name; a tiny corpus, so this is cheap to hand over.
        let texts = names.map { "\($0.transliteration) \($0.meaning) \($0.otherNames.joined(separator: " ")) \($0.desc)" }
        // Keyed by the name's number, so index -> name resolution survives any reorder of the source.
        let keys = names.map { String($0.number) }
        // v5 (2026-12-22): respelled with marks (Scripts/transliteration_marks.py), which the engine folds away
        // before it embeds a word, so an earlier build in Caches holds stale texts.
        semanticEngine.prepare(corpusID: Self.semanticCorpusID, version: "v5-\(texts.count)", texts: texts, keys: keys)
    }

    private func runAISearch(query: String) {
        aiSearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SemanticSearchEngine.isSupported, trimmed.count >= 3, !trimmed.containsArabicScript,
              !namesData.namesOfAllah.isEmpty else {
            if !aiHits.isEmpty { aiHits = [] }
            return
        }
        prepareSemanticCorpus()

        aiSearchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            let results = await semanticEngine.search(corpusID: Self.semanticCorpusID, query: trimmed, limit: 10)
            guard !Task.isCancelled else { return }
            // Resolve through the corpus KEYS (the name's number), falling back to position only
            // for a corpus persisted before keys existed.
            let keys = await MainActor.run { semanticEngine.corpus(Self.semanticCorpusID)?.itemKeys }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
                let names = namesData.namesOfAllah
                // Plain apply: an animated section insert racing another async apply is the
                // collection-view assertion crash the Quran search hit.
                aiHits = results.compactMap { result in
                    if let keys, keys.indices.contains(result.index), let number = Int(keys[result.index]) {
                        return names.first(where: { $0.number == number })
                    }
                    return names.indices.contains(result.index) ? names[result.index] : nil
                }
            }
        }
    }

    // Ask AI: the on-device chat (`AskAIChatView`), opened from the ASK AI row above the matches
    // with the typed query as its first question - the Quran search's rule. Exists only on Apple
    // Intelligence devices (`OnDeviceAsk.isAvailable`).
    @State private var showAskAI = false
    /// The AI-vs-keyword segmented switch, shown only when BOTH result kinds exist. Reset to the
    /// AI list on every new query.
    @State private var showKeywordResults = false

    /// "ASK AI" with the sparkles glyph in the header gray, as the Quran search's `askAIHeader` draws it.
    private var askAIHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
            Text("ASK AI")

            Spacer()
        }
    }

    private var askPromptRow: some View {
        Button {
            settings.hapticFeedback()
            showAskAI = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.caption)

                Text("Ask AI about \u{201C}\(searchText.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}")
                    .font(.caption.weight(.semibold))

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundColor(settings.accentColor.color)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .contentSurface(clear: true, rectangle: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The ASK AI section: the one-tap row that opens the chat with the query as its first question.
    @ViewBuilder
    private func askAISection(hasResults: Bool, favoriteSet: Set<Int>, hasActiveSearch: Bool, proxy: ScrollViewProxy) -> some View {
        if OnDeviceAsk.isAvailable {
            Section(header: askAIHeader) { askPromptRow }
        }
    }

    private var resultsPickerSection: some View {
        Section {
            Picker("Results", selection: $showKeywordResults) {
                Text("AI Results").tag(false)
                Text("Keyword Results").tag(true)
            }
            .pickerStyle(.segmented)
        }
    }

    /// The AI (semantic) matches for the live query, shown automatically: build progress the first
    /// time, then the ranked matches - the same rows/tiles the keyword results use. Deliberately
    /// SILENT otherwise (Arabic query, build failed, no semantic matches): an automatic section
    /// must never nag.
    @ViewBuilder
    private func aiMatchesSection(favoriteSet: Set<Int>, hasActiveSearch: Bool, proxy: ScrollViewProxy) -> some View {
        if aiQueryEligible {
            if semanticEngine.isReady(Self.semanticCorpusID) {
                if !aiHits.isEmpty {
                    let hits = orderedAIHits
                    Section(header: SectionPillHeader(title: String(localized: "AI MATCHES"), count: hits.count, icon: "sparkles",
                                                      sortPill: AnyView(matchSortPill))) {
                        if showsGrid {
                            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different
                            // height on each self-sizing pass, which iOS 26 traps on. Ten matches at most.
                            SummaryTileGrid(columns: nameGridColumns.count, wide: wideNameColumns, spacing: 8) {
                                ForEach(hits, id: \.id) { name in
                                    NameGridTile(
                                        name: name,
                                        isFavorite: favoriteSet.contains(name.number),
                                        accentColor: settings.accentColor,
                                        useFontArabic: settings.useFontArabic,
                                        fontArabic: settings.nonQuranArabicFontName
                                    )
                                    .equatable()
                                }
                            }
                            .padding(.horizontal, -8)
                        } else {
                            ForEach(hits, id: \.id) { name in
                                NameRow(
                                    name: name,
                                    firstFoundTarget: namesData.firstFoundTargetsByNameNumber[name.number],
                                    showDescription: settings.showDescription,
                                    isExpanded: expandedNameNumbers.contains(name.number),
                                    isFavorite: favoriteSet.contains(name.number),
                                    accentColor: settings.accentColor,
                                    useFontArabic: settings.useFontArabic,
                                    fontArabic: settings.nonQuranArabicFontName,
                                    searchQuery: searchText
                                ) {
                                    handleNameTap(name: name, hasActiveSearch: hasActiveSearch, proxy: proxy)
                                }
                                .equatable()
                            }
                        }
                    }
                }
            } else if !semanticEngine.failedCorpora.contains(Self.semanticCorpusID) {
                Section { AISearchStatusRow(corpusID: Self.semanticCorpusID, failed: false) }
            }
        }
    }
    #endif

    #if os(iOS)
    /// A card's or a widget's door into one name: opens it the way a tap does, once the names are up.
    private func openPendingName(_ number: Int?) {
        guard let number, namesData.isReadyForUI else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            // Cleared here, a turn later, not inside the publisher's own delivery: a value is
            // delivered while it is still being stored, so a clear made during the delivery was
            // written over by the value itself, and the same name opened again on the next visit
            // to this page (2026-12-25).
            guard namesData.pendingNameNumber == number else { return }
            namesData.pendingNameNumber = nil
            if let name = namesData.namesOfAllah.first(where: { $0.number == number }) {
                FocusOverlayPresenter.shared.present(.name(name, withDetails: true))
            }
        }
    }
    #endif

    var body: some View {
        let hasActiveSearch = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        // One pass per render: the favorite set used to be rebuilt (`Set(...)`) at every row's
        // contains-check - ~100 allocations per body pass - and the favorites list was
        // filtered+sorted three times (gate, count, ForEach).
        let favoriteSet = Set(settings.favoriteNameNumbers)
        let favorites = favoriteNames(in: favoriteSet)
        let names = filteredNames

        // Both result kinds landed: ONE segmented switch decides which list fills the page (the
        // hadith book search's rule). With only one kind present, no picker - it just shows.
        #if os(iOS)
        let showResultsPicker = hasActiveSearch && !aiHits.isEmpty && !names.isEmpty
        let keywordVisible = !showResultsPicker || showKeywordResults
        #else
        let keywordVisible = true
        #endif
        #if os(iOS)
        // The names' numbers down the edge, in the list and the grid alike; not while searching.
        let railItems = !hasActiveSearch && keywordVisible && order == .number && activeTheme == nil ? Self.nameRailItems(names) : []
        #endif

        ScrollViewReader { proxy in
            List {
                Group {
                    #if os(iOS)
                    if !hasActiveSearch {
                        ResourceHeroSection(ResourceHero(
                            eyebrow: String(localized: "ASMA UL-HUSNA"),
                            systemImage: "signature",
                            headline: String(localized: "And to Allah belong the best names, so invoke Him by them."),
                            source: String(localized: "Quran 7:180"),
                            message: String(localized: "Each of His names with its meaning, so that you come to know the One you worship, and call on Him by the name that answers your need."),
                            stats: [
                                ResourceHeroStat("99".localizedDigits, String(localized: "names")),
                                ResourceHeroStat("\(favoriteSet.count)".localizedDigits,
                                                 favoriteSet.count == 1 ? String(localized: "favorite") : String(localized: "favorites")),
                            ]
                        ) {
                            NamesRosetteArt(favorites: favoriteSet)
                        }.folding(.message).learnMore(proxy))
                        if NamesDetailsStore.isBundled {
                            InPicturesSection(warm: { NamesDetailsStore.shared.prewarm() }) {
                                NavigationLink(destination: LazyDestination { NamesPicturesView() }) {
                                    PictureDoorLabel(title: String(localized: "The Names in Pictures"),
                                                     caption: String(localized: "The ninety-nine by theme, the names the Quran sets side by side, and the names that share a root")) {
                                        SunflowerPlate()
                                    }
                                }
                            }
                        }
                    }
                    #endif
                    // The name Allah comes first, above the names it gathers (Abu, 2026-12-12: "For 99
                    // names put Allah above the 99 names"); from 2026-12-05 until then it sat at the
                    // foot, after the list ("a lot of yap ... before getting to the meat"). The hadith on the ninety-nine and the
                    // closing ayat still follow the list.
                    allahSection(hasActiveSearch: hasActiveSearch)
                    favoriteNamesSection(favorites, hasActiveSearch: hasActiveSearch, proxy: proxy)
                    #if os(iOS)
                    if hasActiveSearch {
                        askAISection(hasResults: !aiHits.isEmpty || !names.isEmpty, favoriteSet: favoriteSet, hasActiveSearch: hasActiveSearch, proxy: proxy)
                        if showResultsPicker { resultsPickerSection }
                        // AI matches appear AUTOMATICALLY above the keyword results - no mode to enter.
                        if !showResultsPicker || !showKeywordResults {
                            aiMatchesSection(favoriteSet: favoriteSet, hasActiveSearch: hasActiveSearch, proxy: proxy)
                        }
                    }
                    #endif
                    if keywordVisible {
                        namesHeaderSection(resultCount: names.count, hasActiveSearch: hasActiveSearch, proxy: proxy)
                        #if os(iOS)
                        // In every order (Abu, 2026-12-30: "bring back 99 names sort always there"): from 2026-12-26
                        // until then the themes showed only under By Theme.
                        if !hasActiveSearch, NamesDetailsStore.isBundled {
                            Section { NameThemeChips(active: $activeTheme) }
                        }
                        #endif
                        if names.isEmpty, !namesData.isReadyForUI {
                            namesLoadStateSection
                        } else {
                            #if os(iOS)
                            if !names.isEmpty, let groups = themedNames(names) {
                                themedSections(groups, favoriteSet: favoriteSet, hasActiveSearch: hasActiveSearch, proxy: proxy)
                            } else {
                                namesSections(filteredNames: names, favoriteSet: favoriteSet, hasActiveSearch: hasActiveSearch, proxy: proxy)
                            }
                            #else
                            namesSections(filteredNames: names, favoriteSet: favoriteSet, hasActiveSearch: hasActiveSearch, proxy: proxy)
                            #endif
                        }
                    }
                    // What the ninety-nine are, where the card's Learn More lands, then the closing ayat.
                    if !hasActiveSearch {
                        descriptionSection
                    }
                    finalInvocationSection
                    #if os(iOS)
                    // The article FIRST: this screen is the names themselves, and the article is the
                    // half that explains what they are and what the hadith about them actually says.
                    AlsoInTheAppSection(doors: [.article("NamesOfAllahPillarView"), .article("AllahPillarView"),
                                                .article("TawhidView"), .article("GodPillarView")])
                    #endif
                }
                .themedListRowBackground()
            }
            #if os(iOS)
            .jumpIndexRailRoom(railItems)
            .jumpIndexRail(railItems, accessibilityName: String(localized: "Name index"), proxy: proxy) { item -> String? in
                guard names.indices.contains(item.id) else { return nil }
                let chunk = nameGridChunk
                return showsGrid
                    ? Self.nameGridRowID(item.id - item.id % chunk)
                    : "name_\(names[item.id].number)"
            }
            #endif
        }
        #if os(watchOS)
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search"))
        // The watch has no floating bottom bar to order against, so it is styled here (the iOS branch
        // styles before its bottom bar; the 2026-10-07 reorder had dropped the watch's call).
        .applyConditionalListStyle()
        #else
        // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
        .collapseBarsOnScroll($barsCollapsed)
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it. With the bar first, the
        // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            // The Arabic face picker used to float here, above the search bar. One control on six
            // screens writing one `settings.islamArabicFace` is a SETTING, not a reading control: it
            // now lives once, in Settings -> Islam Settings -> Arabic Text (Abu, 2026-09-19).
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                          placeholder: String(localized: "Search the 99 Names"))
                    .givesWayToSavedSelection(.names)
                    .minimizedBarStyle(barsCollapsed)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        #endif
        .compactListSectionSpacing()
        #if os(iOS)
        // On the LIST, not on a row: a lazy row's own sheet does not exist until it scrolls on
        // screen, and the grid puts many tiles in one row (see `NameSharePresenter`).
        .nameShareHost()
        #endif
        .navigationTitle("99 Names of Allah")
        // A load that failed at launch gets another go the moment the page is actually opened.
        .onAppear { namesData.retryIfNeeded() }
        #if os(iOS)
        // A card's door into one name: open it the way a tap does, once the names are up.
        .onReceive(namesData.$pendingNameNumber) { openPendingName($0) }
        // Asked for before the names were up (a widget's tap on a cold launch): answered once they are.
        .onChange(of: namesData.isReadyForUI) { ready in
            if ready { openPendingName(namesData.pendingNameNumber) }
        }
        #if DEBUG
        .debugPushDestination(isPresented: $debugOpenName) {
            if let number = Self.debugNameNumber,
               let name = namesData.namesOfAllah.first(where: { $0.number == number }) {
                NameDetailView(name: name)
            }
        }
        .onChange(of: namesData.loadState) { state in
            if state == .ready, Self.debugNameNumber != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { debugOpenName = true }
            }
        }
        .onAppear {
            if namesData.loadState == .ready, Self.debugNameNumber != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpenName = true }
            }
            // `-focusName <number>`: that name opened the way a row's tap opens it (the overlay
            // with its details), through the same pending-name door a card uses.
            if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-focusName"),
               ProcessInfo.processInfo.arguments.indices.contains(idx + 1),
               let number = Int(ProcessInfo.processInfo.arguments[idx + 1]) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { namesData.pendingNameNumber = number }
            }
        }
        #endif
        #endif
        .onChange(of: searchText) { newValue in
            cleanedSearch = Self.clean(newValue)
            #if os(iOS)
            // A new query starts back on the AI list.
            showKeywordResults = false
            runAISearch(query: newValue)
            // A search covers all 99, and a result's tap scrolls to the name in the list under it: with a
            // theme's chip left lit that list did not have the row.
            if activeTheme != nil, !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                activeTheme = nil
            }
            #endif
        }
        #if os(iOS)
        .sheet(isPresented: $showAskAI) {
            if #available(iOS 16.0, *) {
                AskAIChatSheet(initialQuestion: searchText)
            }
        }
        #endif
        #if os(iOS)
        // The one-time vector build finishing mid-query: surface the results without another keystroke.
        .onChange(of: semanticEngine.readyCorpora) { ready in
            guard ready.contains(Self.semanticCorpusID) else { return }
            runAISearch(query: searchText)
        }
        .islamPageBar(resource: "namesOfAllah")
        #endif
    }

    private static var namesDisclaimerText: String {
        var text = String(localized: "Prophet Muhammad ﷺ said, “Allah has 99 names, and whoever believes in their meanings and acts accordingly, will enter Paradise” (Bukhari 6410). The count is established in Bukhari and Muslim; the enumerated list below is the one narrated in Tirmidhi 3507, which scholars note is an addition by a narrator rather than the Prophet's own listing. The hadith does not limit His names to ninety-nine: the Prophet ﷺ asked Allah by every name He has, including those He kept in the knowledge of the unseen with Himself (Musnad Ahmad 3712, graded Sahih by al-Albani).")
        #if HAS_QURAN
        text += " " + String(localized: "Names marked as coming from that list do not appear as names in the Quran.")
        #endif
        return text
    }

    private var descriptionSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "DESCRIPTION"), icon: "text.alignleft")) {
            // The closing sentence explains the "First Found" labels, which only exist in apps that
            // ship the Quran, so it goes with them. Set as the screen's opening card, the article kit's
            // lead (Abu, 2026-10-03); its Highlight Allah is the same `highlightAllahNamesIslam`, read
            // off the appearance snapshot.
            #if os(watchOS)
            ArticleLead(Self.allahIntroText, eyebrow: String(localized: "ALLAH"))
            #if HAS_QURAN
            NavigationLink(destination: LazyDestination { ayahsDestination(for: (surahID: 1, ayahID: 1)) }) {
                WatchIndexRow(String(localized: "View First Ayah (1:1)").localizedDigits, systemImage: "book.closed.fill")
            }
            #endif
            #endif
            ArticleLead(Self.namesDisclaimerText, eyebrow: String(localized: "IN SHORT"))
                .heroInfo()
            #if os(iOS)
            ArticleFigureCard("listGrid").articleCardRow()
            #endif
            // "Show All Descriptions" moved to the names it opens (`namesHeaderSection`) when this
            // section moved to the foot of the page (2026-12-05).
        }
    }

    private var showAllDescriptionsBinding: Binding<Bool> {
        Binding(
            get: { settings.showDescription },
            set: { newValue in
                withAnimation(.easeInOut) {
                    settings.showDescription = newValue
                    if !newValue {
                        // User requested global OFF to force every manual expansion closed.
                        expandedNameNumbers.removeAll()
                    }
                }
            }
        )
    }

    /// The name itself, above the 99: Allah is the proper name the 99 names all describe, so it gets
    /// its own row rather than a place in the enumerated list. Hidden while searching - it is not one
    /// of the searchable names.
    @ViewBuilder
    private func allahSection(hasActiveSearch: Bool) -> some View {
        if !hasActiveSearch {
            #if os(watchOS)
            // The name on its card, and the ninety-nine right under it. What the phone's card goes on to
            // say is at the foot of the page here (`descriptionSection`).
            Section {
                VStack(spacing: 0) {
                    Text.islamArabic("اللَّه", highlightAllah: settings.highlightAllahNamesIslam)
                        .font(settings.useFontArabic ? Font.arabic(settings.nonQuranArabicFontName, size: 36) : .system(size: 32, weight: .semibold))
                        .arabicFontDesign(custom: settings.useFontArabic && settings.nonQuranArabicFontName != Settings.systemArabicFontName)
                        .foregroundColor(settings.accentColor.color)

                    Text("The One True God")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(ArticleCardGround(accent: settings.accentColor.color, strength: 1.25, radius: 18))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(String(localized: "Allah")), \(String(localized: "The One True God"))"))
                .articleCardRow()
            }
            #else
            Section(header: ResourceSectionHeader(String(localized: "ALLAH"), icon: "signature")) {
                VStack(alignment: .leading, spacing: 8) {
                    // The name itself, set large and centred like calligraphy on a wall, with a soft
                    // accent wash behind it - the one name the ninety-nine describe deserves the room.
                    // Vowelled, and with no case ending on the final haa - the same treatment every one
                    // of the 99 names gets (`displayArabicName` strips only the last letter's diacritic).
                    VStack(spacing: 6) {
                        Text.islamArabic("اللَّه", highlightAllah: settings.highlightAllahNamesIslam)
                            .font(settings.useFontArabic ? Font.arabic(settings.nonQuranArabicFontName, size: 56) : .system(size: 48, weight: .semibold))
                            .arabicFontDesign(custom: settings.useFontArabic && settings.nonQuranArabicFontName != Settings.systemArabicFontName)
                            .foregroundColor(settings.accentColor.color)
                            .shadow(color: settings.accentColor.color.opacity(0.25), radius: 12)
                            .padding(.top, 6)

                        Text("Allah")
                            .font(.headline)

                        Text("The One True God")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        // No "First Found" line here, unlike the 99 name rows: the paragraph below says
                        // this name opens the Quran and the button under it goes straight to 1:1, so the
                        // header was stating the same reference a third time.
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [settings.accentColor.color.opacity(0.16), settings.accentColor.color.opacity(0.05)],
                                    startPoint: .top, endPoint: .bottom
                                )
                            )
                    )
                    .padding(.bottom, 4)

                    // The Quran tail of the paragraph, the 1:1 quote and the link into the mushaf
                    // only exist where the Quran does.
                    Text.islamText(Self.allahIntroText.localizedDigits.shownProseTashkeel, highlightAllah: settings.highlightAllahNamesIslam)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    #if HAS_QURAN
                    Text.islamText(String(localized: "“In the name of Allah, the Entirely Merciful, the Especially Merciful.” (Quran 1:1)").localizedDigits, highlightAllah: settings.highlightAllahNamesIslam)
                        .font(.footnote.italic())
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(String(localized: "View First Ayah (1:1)").localizedDigits)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                        .conditionalGlassEffect(useColor: 0.2, chip: .caption)
                        .padding(.top, 2)
                        .background(
                            NavigationLink("", destination: LazyDestination { ayahsDestination(for: (surahID: 1, ayahID: 1)) })
                                .opacity(0)
                        )
                    #endif
                }
            }
            #endif
        }
    }

    private static var allahIntroText: String {
        var text = String(localized: "Allah (اللَّه) is the proper name of the One True God, His greatest name, and the one every other name describes. Unlike other words, it has no plural and no feminine form, and it was never used for anything or anyone else.")
        #if HAS_QURAN
        text += " " + String(localized: "It appears in the Quran more than 2,600 times, beginning with the very first ayah:")
        #endif
        return text
    }

    /// The names' header. "Show All Descriptions" lives here since 2026-12-05, on the names it opens,
    /// where it was a row of the DESCRIPTION card above them; that card moved to the foot of the page.
    /// On the phone it is the readers' searches' Compact switch beside the count (on = the short rows,
    /// the default), in list mode only: a grid tile has no description.
    @ViewBuilder
    private func namesHeaderSection(resultCount: Int, hasActiveSearch: Bool, proxy: ScrollViewProxy) -> some View {
        #if os(iOS)
        Section(header: namesHeader(resultCount: resultCount, hasActiveSearch: hasActiveSearch, proxy: proxy)) { }
            .padding(.bottom, -12)
        #endif
    }

    private func namesHeader(resultCount: Int, hasActiveSearch: Bool, proxy: ScrollViewProxy) -> some View {
        SectionPillHeader(
            title: hasActiveSearch ? String(localized: "NAME SEARCH RESULTS") : String(localized: "NAMES OF ALLAH"),
            count: resultCount,
            icon: hasActiveSearch ? "magnifyingglass" : "list.number",
            // Shuffle expands and scrolls to a random name - list rows only; grid tiles carry no ids.
            onShuffle: (hasActiveSearch || showsGrid) ? nil : { shuffleToRandomName(proxy: proxy) },
            compactToggle: isWatch || showsGrid ? nil : compactNamesBinding,
            sortPill: sortControl
        )
    }

    private var sortControl: AnyView? {
        #if os(iOS)
        return AnyView(sortPill)
        #else
        return nil
        #endif
    }

    private var isWatch: Bool {
        #if os(watchOS)
        return true
        #else
        return false
        #endif
    }

    /// Compact on = the descriptions off: the names' rows short, as every Compact switch makes them.
    private var compactNamesBinding: Binding<Bool> {
        Binding(get: { !settings.showDescription },
                set: { showAllDescriptionsBinding.wrappedValue = !$0 })
    }

    /// What the list shows while the model has nothing to list: the load still running, or a load that
    /// failed, with a way to try again. Before this row existed, both states left the page looking
    /// finished with no names on it.
    @ViewBuilder
    private var namesLoadStateSection: some View {
        Section {
            if namesData.loadState == .failed {
                VStack(alignment: .leading, spacing: 10) {
                    EmptyStateView(message: namesData.failureReason.map { Text($0) }, symbol: "signature",
                                   title: Text("The names could not be loaded."), tint: .orange)

                    Button {
                        settings.hapticFeedback()
                        namesData.retryIfNeeded()
                    } label: {
                        Label("Try Again", systemImage: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(settings.accentColor.color)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            } else {
                LoadingRows(spoken: "Loading the names…", symbol: "signature")
            }
        }
    }

    /// Scrolls a random name to the top and opens it, the way a tap does (the header's shuffle button).
    private func shuffleToRandomName(proxy: ScrollViewProxy) {
        // From the names on the page: with a theme chosen, a name outside it had no row to scroll to.
        guard let name = filteredNames.randomElement() ?? namesData.namesOfAllah.randomElement() else { return }
        withAnimation {
            proxy.scrollTo("name_\(name.number)", anchor: .top)
            #if !os(iOS)
            expandedNameNumbers.insert(name.number)
            #endif
        }
        #if os(iOS)
        FocusOverlayPresenter.shared.present(.name(name, withDetails: true))
        #endif
    }

    @ViewBuilder
    private func favoriteNamesSection(_ favorites: [NameOfAllah], hasActiveSearch: Bool, proxy: ScrollViewProxy) -> some View {
        if !hasActiveSearch && !favorites.isEmpty {
            Section(header: SectionPillHeader(
                title: String(localized: "FAVORITES"),
                count: favorites.count,
                icon: "star.fill",
                accentTitle: true,
                isExpanded: $showFavoriteNames,
                selectButton: SavedSelectButton(.names, ids: favorites.map { String($0.number) })
            )) {
                if !showFavoriteNames {
                    EmptyView()
                } else if showsGrid {
                    // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different
                    // height on each self-sizing pass, which iOS 26 traps on. At most 99 tiles.
                    let chunk = nameGridChunk
                    ForEach(Array(stride(from: 0, to: favorites.count, by: chunk)), id: \.self) { start in
                        SummaryTileGrid(columns: nameGridColumns.count, wide: wideNameColumns, spacing: 8) {
                            ForEach(favorites[start..<min(start + chunk, favorites.count)], id: \.id) { name in
                                NameGridTile(
                                    name: name,
                                    isFavorite: true,
                                    accentColor: settings.accentColor,
                                    useFontArabic: settings.useFontArabic,
                                    fontArabic: settings.nonQuranArabicFontName
                                )
                                .equatable()
                                .picksSaved(.names, id: String(name.number), name: name.transliteration, isTile: true)
                            }
                        }
                        // The grid's 8 pt gaps, its tiles 8 pt inside the card (the -8 it used to pad out of the
                        // default inset), and the default vertical air at its ends.
                        .tileGridChunkRow(start: start, count: favorites.count, chunk: chunk, spacing: 8,
                                          horizontalInset: 8, outerInset: listRowDefaultVerticalInset)
                    }
                } else {
                    ForEach(favorites, id: \.id) { name in
                        NameRow(
                            name: name,
                            firstFoundTarget: namesData.firstFoundTargetsByNameNumber[name.number],
                            showDescription: settings.showDescription,
                            isExpanded: expandedNameNumbers.contains(name.number),
                            isFavorite: true,
                            accentColor: settings.accentColor,
                            useFontArabic: settings.useFontArabic,
                            fontArabic: settings.nonQuranArabicFontName,
                            searchQuery: searchText
                        ) {
                            handleNameTap(name: name, hasActiveSearch: hasActiveSearch, proxy: proxy)
                        }
                        .equatable()
                        .picksSaved(.names, id: String(name.number), name: name.transliteration)
                        .id("favorite_name_\(name.number)")
                    }
                }
            }
        }
    }

    /// A names grid row's id: the index of its first tile.
    private static func nameGridRowID(_ start: Int) -> String { "name_row_\(start)" }

    #if os(iOS)
    /// The name rail's stops (1, 5, 10 ... 95, 99), for 40 names or more: the whole list, or a theme
    /// that big. Each stop's id is its name's index in `names`.
    private static func nameRailItems(_ names: [NameOfAllah]) -> [JumpIndexItem] {
        guard names.count >= 40 else { return [] }
        return JumpIndexItem.numberedStops(names.map(\.number),
                                           title: { AppLanguage.isArabicScript ? names[$0].displayArabicName.shownTashkeel : names[$0].transliteration },
                                           subtitle: { AppLanguage.isArabicScript ? nil : names[$0].meaning })
    }
    #endif

    @ViewBuilder
    private func namesSections(filteredNames: [NameOfAllah], favoriteSet: Set<Int>, hasActiveSearch: Bool, proxy: ScrollViewProxy,
                               theme: String? = nil) -> some View {
        if showsGrid, !(filteredNames.isEmpty && hasActiveSearch) {
            Section {
                // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different
                // height on each self-sizing pass, which iOS 26 traps on. At most 99 tiles.
                let chunk = nameGridChunk
                ForEach(Array(stride(from: 0, to: filteredNames.count, by: chunk)), id: \.self) { start in
                    SummaryTileGrid(columns: nameGridColumns.count, wide: wideNameColumns, spacing: 8) {
                        ForEach(filteredNames[start..<min(start + chunk, filteredNames.count)], id: \.id) { name in
                            NameGridTile(
                                name: name,
                                isFavorite: favoriteSet.contains(name.number),
                                accentColor: settings.accentColor,
                                useFontArabic: settings.useFontArabic,
                                fontArabic: settings.nonQuranArabicFontName
                            )
                            .equatable()
                        }
                    }
                    // The grid's 8 pt gaps, its tiles 8 pt inside the card (the -8 it used to pad out of the
                    // default inset), and the default vertical air at its ends.
                    .tileGridChunkRow(start: start, count: filteredNames.count, chunk: chunk, spacing: 8,
                                      horizontalInset: 8, outerInset: listRowDefaultVerticalInset)
                    // Each theme's rows count from nought, so the theme is part of the id.
                    .id(theme.map { "\($0)_\(start)" } ?? Self.nameGridRowID(start))
                }
            }
        } else if filteredNames.isEmpty, hasActiveSearch {
            Section {
                #if os(iOS)
                EmptyStateView(aiHits.isEmpty
                               ? String(localized: "No names match your search.")
                               : String(localized: "No keyword matches; see the AI results above."),
                               symbol: "magnifyingglass")
                #else
                EmptyStateView("No names match your search.", symbol: "magnifyingglass")
                #endif
            }
        } else {
        #if os(watchOS)
        // One section, not one a name: the watch lays its sections out together, and ninety-nine of
        // them made the page slow to open and to scroll (memory: list sections are quadratic).
        Section(header: namesHeader(resultCount: filteredNames.count, hasActiveSearch: hasActiveSearch, proxy: proxy)) {
            ForEach(filteredNames, id: \.id) { name in
                NameRow(
                    name: name,
                    firstFoundTarget: namesData.firstFoundTargetsByNameNumber[name.number],
                    showDescription: settings.showDescription,
                    isExpanded: expandedNameNumbers.contains(name.number),
                    isFavorite: favoriteSet.contains(name.number),
                    accentColor: settings.accentColor,
                    useFontArabic: settings.useFontArabic,
                    fontArabic: settings.nonQuranArabicFontName,
                    searchQuery: searchText
                ) {
                    handleNameTap(name: name, hasActiveSearch: hasActiveSearch, proxy: proxy)
                }
                .equatable()
                .id("name_\(name.number)")
            }

            if !hasActiveSearch {
                SettingsToggle(String(localized: "Show All Descriptions"), isOn: showAllDescriptionsBinding)
            }
        }
        #else
        ForEach(filteredNames, id: \.id) { name in
            Section {
                NameRow(
                    name: name,
                    firstFoundTarget: namesData.firstFoundTargetsByNameNumber[name.number],
                    showDescription: settings.showDescription,
                    isExpanded: expandedNameNumbers.contains(name.number),
                    isFavorite: favoriteSet.contains(name.number),
                    accentColor: settings.accentColor,
                    useFontArabic: settings.useFontArabic,
                    fontArabic: settings.nonQuranArabicFontName,
                    searchQuery: searchText
                ) {
                    handleNameTap(name: name, hasActiveSearch: hasActiveSearch, proxy: proxy)
                }
                .equatable()
            }
            .id("name_\(name.number)")
        }
        #endif
        }
    }

    /// The grid is the phone's: a tile opens the name in an overlay the watch does not have, so there the
    /// tiles would do nothing, where a row opens in place.
    private var showsGrid: Bool {
        #if os(watchOS)
        return false
        #else
        return settings.islamGridMode
        #endif
    }

    #if HAS_QURAN
    @ViewBuilder
    private func ayahsDestination(for target: (surahID: Int, ayahID: Int)) -> some View {
        if let surah = quranData.surah(target.surahID) {
            // The Name's ayah is kept by Hafs's count; the reader opens at its own number for those words
            // (2026-12-25: under Warsh "View First Found" landed one ayah late in al-Baqarah).
            SurahView(surah: surah, ayah: QiraahComparison.readerNumber(forHafs: target.ayahID, surahID: target.surahID))
        } else {
            EmptyStateView("Reference not found", symbol: "book", size: .page)
        }
    }
    #endif

    private func handleNameTap(name: NameOfAllah, hasActiveSearch: Bool, proxy: ScrollViewProxy) {
        if hasActiveSearch {
            let targetID = "name_\(name.number)"
            withAnimation {
                searchText = ""
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                withAnimation {
                    proxy.scrollTo(targetID, anchor: .top)
                }
            }
        } else {
            #if os(iOS)
            // The same thing a grid tile's tap does (Abu, 2026-09-25: "for list view instead of
            // opening that below just do the same thing of opening the same way as grid mode"):
            // the name full screen, with Other Names, the description and the two doors under it.
            FocusOverlayPresenter.shared.present(.name(name, withDetails: true))
            #else
            // The watch has no overlay, so a row still opens in place there.
            RowGrowth.toggle {
                if expandedNameNumbers.contains(name.number) {
                    expandedNameNumbers.remove(name.number)
                } else {
                    expandedNameNumbers.insert(name.number)
                }
            }
            #endif
        }
    }

    /// Quranic content wholesale (an ayah and the four Al-Hashr reflections) - it only exists in
    /// apps that ship the Quran.
    @ViewBuilder
    private var finalInvocationSection: some View {
        #if HAS_QURAN
        Section(header: ResourceSectionHeader(String(localized: "MOST BEAUTIFUL NAMES"), icon: "quote.opening")) {
            VStack(alignment: .leading, spacing: WatchMetric.pick(10, watch: 2)) {
                Text.islamText(String(localized: "Call upon Allah or call upon Ar-RaHmaan (The Entirely Merciful). Whichever Name you call, to Him belong the Most Beautiful Names."), highlightAllah: settings.highlightAllahNamesIslam)
                    .font(WatchMetric.pick(Font.headline, watch: Font.caption2.weight(.semibold)))
                    .foregroundStyle(.primary)
                
                Text(String(localized: "Surah Al-Israa 17:110").localizedDigits)
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                    .foregroundStyle(.secondary)
            }

            VerseReflectionCard(
                title: String(localized: "Surah Al-Hashr 59:21"),
                contentText: String(localized: "If this Quran were sent upon a mountain, it would humble and break from awe of Allah. These examples are given so people reflect.")
            )

            VerseReflectionCard(
                title: String(localized: "Surah Al-Hashr 59:22"),
                contentText: String(localized: "He is Allah, none is worthy of worship except Him. Knower of the seen and unseen, the Most Compassionate, the Most Merciful.")
            )

            VerseReflectionCard(
                title: String(localized: "Surah Al-Hashr 59:23"),
                contentText: String(localized: "He is Allah: the King, the Most Holy, the Source of Peace, the Granter of Security, the Guardian, the Almighty, the Compeller, the Supreme. Exalted is He above all partners.")
            )

            VerseReflectionCard(
                title: String(localized: "Surah Al-Hashr 59:24"),
                contentText: String(localized: "He is Allah, the Creator, the Originator, the Fashioner. To Him belong the Most Beautiful Names; all in the heavens and earth glorify Him.")
            )
        }
        #endif
    }
}

private struct NameRow: View, Equatable {
    // Deliberately NOT observing Settings: every input this body reads is passed in and folded into `==`,
    // so with `.equatable()` a Settings publish (favorite toggle, accent change elsewhere) skips every
    // row whose inputs didn't change. Actions reach Settings.shared directly - they don't need observation.
    @Environment(\.layoutDirection) private var layoutDirection
    let name: NameOfAllah
    let firstFoundTarget: (surahID: Int, ayahID: Int)?
    let showDescription: Bool
    let isExpanded: Bool
    let isFavorite: Bool
    let accentColor: AccentColor
    /// Compared alongside `accentColor`: for the `.custom` accent, `.color` resolves through this hex,
    /// so an edit to it must fail `==` - this row observes nothing, and comparing only the enum case
    /// left visible rows on the old tint until they scrolled off (the `ReciterRow` fix, applied here).
    let customAccentHex: String
    let useFontArabic: Bool
    let fontArabic: String
    /// Islam Settings' Arabic size, captured and compared like the face.
    let arabicScale: CGFloat
    /// Islam Settings' "Highlight Allah", captured like every other appearance input and folded
    /// into `==` (this row observes nothing).
    let highlightAllah: Bool
    let hidesTashkeel: Bool
    let arabicWriting: ArabicWriting.Style
    let searchQuery: String
    let onTap: () -> Void

    init(
        name: NameOfAllah,
        firstFoundTarget: (surahID: Int, ayahID: Int)? = nil,
        showDescription: Bool,
        isExpanded: Bool,
        isFavorite: Bool,
        accentColor: AccentColor = Settings.shared.accentColor,
        useFontArabic: Bool = Settings.shared.useFontArabic,
        fontArabic: String = Settings.shared.nonQuranArabicFontName,
        searchQuery: String = "",
        onTap: @escaping () -> Void
    ) {
        self.name = name
        self.firstFoundTarget = firstFoundTarget
        self.showDescription = showDescription
        self.isExpanded = isExpanded
        self.isFavorite = isFavorite
        self.accentColor = accentColor
        self.customAccentHex = Settings.shared.customAccentColorHex
        self.useFontArabic = useFontArabic
        self.fontArabic = fontArabic
        self.arabicScale = Settings.shared.islamArabicScale
        self.highlightAllah = Settings.shared.highlightAllahNamesIslam
        self.hidesTashkeel = Settings.shared.hideIslamTashkeel
        self.arabicWriting = Settings.shared.arabicWriting
        self.searchQuery = searchQuery
        self.onTap = onTap
    }

    var body: some View {
        #if os(iOS)
        content
            // The same items the grid tile offers through `GridTileMenu` - one menu, both modes.
            // While searching, the row's tap already clears the search and scrolls to the name
            // (`handleNameTap`); the menu and the leading swipe say so explicitly, the reader's way.
            .contextMenu {
                nameContextItems(
                    name,
                    isFavorite: isFavorite,
                    onScrollTo: searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : onTap
                )
            }
            .swipeActions(edge: .leading) {
                if !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { ScrollDownButton(action: onTap) }

                Button {
                    Settings.shared.hapticFeedback()
                    withAnimation(.easeInOut) {
                        Settings.shared.toggleNameFavoriteOrConfirm(number: name.number, transliteration: name.transliteration)
                    }
                } label: {
                    Label(isFavorite ? "Unfavorite" : "Favorite", systemImage: isFavorite ? "star.fill" : "star")
                }
                .tint(accentColor.color)
            }
            .swipeActions(edge: .trailing) {
                Button {
                    Settings.shared.hapticFeedback()
                    withAnimation(.easeInOut) {
                        Settings.shared.toggleNameFavoriteOrConfirm(number: name.number, transliteration: name.transliteration)
                    }
                } label: {
                    Label(isFavorite ? "Unfavorite" : "Favorite", systemImage: isFavorite ? "star.fill" : "star")
                }
                .tint(accentColor.color)
            }
        #else
        content
        #endif
    }

    #if os(watchOS)
    /// The Quran tab's surah row: the number in the accent (a tap favorites the name, as the pill does
    /// on the phone), the name over its meaning, the Arabic at the far edge. Where the name is first
    /// found is inside, with the description.
    private var content: some View {
        let fieldMatches = name.displayedFieldMatches(query: searchQuery)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 5) {
                Group {
                    if isFavorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11, weight: .bold))
                    } else {
                        Text("\(name.number)".localizedDigits)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                }
                .foregroundColor(accentColor.color)
                .frame(width: 18)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {
                    Settings.shared.hapticFeedback()
                    Settings.shared.toggleNameFavoriteOrConfirm(number: name.number, transliteration: name.transliteration)
                }
                .accessibilityAddTraits(.isButton)

                VStack(alignment: .leading, spacing: 0) {
                    // The Arabic shares the name's line, so the meaning under them has the whole width.
                    HStack(alignment: .center, spacing: 4) {
                        HighlightedSnippet(
                            source: name.transliteration,
                            term: searchQuery,
                            font: .caption2.weight(.semibold),
                            accent: accentColor.color,
                            fg: .primary,
                            // One word stays on one line: "Ar-RaHmaan" broke at its hyphen. Told to the
                            // snippet itself, which overrides a limit set on it from outside.
                            lineLimit: name.transliteration.contains(" ") ? 2 : 1,
                            guaranteeMatch: fieldMatches.transliteration
                        )
                        .minimumScaleFactor(0.75)
                        .leftToRightContent()
                        .frame(maxWidth: .infinity, alignment: .leading)

                        HighlightedSnippet(
                            source: displayArabicName,
                            term: searchQuery,
                            font: useFontArabic ? Font.arabic(fontArabic, size: WatchMetric.pick(17, watch: WatchScreen.isNarrow ? 15 : 17)) : .caption,
                            accent: accentColor.color,
                            fg: .primary,
                            highlightAllahNames: highlightAllah,
                            guaranteeMatch: fieldMatches.arabic
                        )
                        .arabicFontDesign(custom: useFontArabic && fontArabic != Settings.systemArabicFontName)
                        .lineLimit(3)
                        .multilineTextAlignment(layoutDirection == .rightToLeft ? .leading : .trailing)
                        .fixedSize()
                    }

                    HighlightedSnippet(
                        source: name.meaning,
                        term: searchQuery,
                        font: .footnote,
                        accent: accentColor.color,
                        fg: .secondary,
                        highlightAllahNames: highlightAllah,
                        guaranteeMatch: fieldMatches.meaning
                    )
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
            .onTapGesture {
                if !showDescription {
                    Settings.shared.hapticFeedback()
                    onTap()
                }
            }
            .opensBelow(showDescription || isExpanded, spacing: 4) {
                NameRowDetails(
                    name: name,
                    firstFoundTarget: firstFoundTarget,
                    showDescription: showDescription,
                    isExpanded: isExpanded
                )
            }
        }
    }
    #else
    private var content: some View {
        let fieldMatches = name.displayedFieldMatches(query: searchQuery)
        return Group {
            HStack(alignment: .center, spacing: 12) {
                numberPill

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HighlightedSnippet(
                            source: name.transliteration,
                            term: searchQuery,
                            font: .subheadline.weight(.semibold),
                            accent: accentColor.color,
                            fg: .primary,
                            guaranteeMatch: fieldMatches.transliteration
                        )
                            .lineLimit(1)
                            .leftToRightContent()

                        HighlightedSnippet(
                            source: name.meaning,
                            term: searchQuery,
                            font: .caption,
                            accent: accentColor.color,
                            fg: .secondary,
                            highlightAllahNames: highlightAllah,
                            guaranteeMatch: fieldMatches.meaning
                        )
                            .fixedSize(horizontal: false, vertical: true)
                            .leftToRightContent()

                        // A Quran reference - it only exists in apps that ship the Quran.
                        #if HAS_QURAN
                        Text("First Found: \(name.firstFoundShort.localizedDigits)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        #endif
                    }

                    Spacer(minLength: 8)

                    HStack {
                        HighlightedSnippet(
                            source: displayArabicName,
                            term: searchQuery,
                            font: useFontArabic ? Font.arabic(fontArabic, size: (24 * arabicScale).rounded())
                                                : Font.arabicStyle(.title3, scale: arabicScale),
                            accent: accentColor.color,
                            fg: .primary,
                            highlightAllahNames: highlightAllah,
                            guaranteeMatch: fieldMatches.arabic
                        )
                            .arabicFontDesign(custom: useFontArabic && fontArabic != Settings.systemArabicFontName)
                            // One word a line (`displayArabicName`): Dhul-Jalaali-Wal-Ikram needs three.
                            .lineLimit(3)
                            // A two-word name's lines align on the right, as Arabic does: in a
                            // right-to-left interface that is the leading edge.
                            .multilineTextAlignment(layoutDirection == .rightToLeft ? .leading : .trailing)
                            .fixedSize(horizontal: false, vertical: true)

                        // Always the Uthmani face: it renders the number as the circled-flower ornament.
                        Text(name.numberArabic)
                            .font(.custom(Settings.hafsUthmaniFontName, size: 28))
                            .arabicFontDesign(custom: true)
                            .foregroundColor(accentColor.color)
                            .lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if !showDescription {
                        Settings.shared.hapticFeedback()
                        onTap()
                    }
                }
            }
            
            if showDescription || isExpanded {
                NameRowDetails(
                    name: name,
                    firstFoundTarget: firstFoundTarget,
                    showDescription: showDescription,
                    isExpanded: isExpanded
                )
            }
        }
    }
    #endif

    private var displayArabicName: String {
        name.displayArabicName.shownTashkeel(searched: !searchQuery.isEmpty)
    }

    @ViewBuilder
    private var numberPill: some View {
        ZStack(alignment: .topTrailing) {
            Text("\(name.number)")
                .font(.subheadline.weight(.bold))
                .foregroundColor(accentColor.color)
                .frame(minWidth: 40)
                .frame(maxHeight: .infinity)
                .contentSurface(
                    useColor: isFavorite ? 0.3 : nil,
                    customTint: isFavorite ? accentColor.color : nil,
                    inRow: true
                )

            if isFavorite {
                Image(systemName: "star.fill")
                    .font(.caption2)
                    .foregroundStyle(accentColor.color)
                    .confirmPulse(.name(name.number), color: accentColor.color)
                    .padding(4)
                    .offset(x: 8, y: -6)
            }
        }
        .onTapGesture {
            Settings.shared.hapticFeedback()
            Settings.shared.toggleNameFavoriteOrConfirm(number: name.number, transliteration: name.transliteration)
        }
        .padding(.vertical, {
            if #available(iOS 26, *) { 0 } else { 8 }
        }())
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name &&
        lhs.firstFoundTarget?.surahID == rhs.firstFoundTarget?.surahID &&
        lhs.firstFoundTarget?.ayahID == rhs.firstFoundTarget?.ayahID &&
        lhs.showDescription == rhs.showDescription &&
        lhs.isExpanded == rhs.isExpanded &&
        lhs.isFavorite == rhs.isFavorite &&
        lhs.accentColor == rhs.accentColor &&
        lhs.customAccentHex == rhs.customAccentHex &&
        lhs.useFontArabic == rhs.useFontArabic &&
        lhs.fontArabic == rhs.fontArabic &&
        lhs.arabicScale == rhs.arabicScale &&
        lhs.highlightAllah == rhs.highlightAllah &&
        lhs.hidesTashkeel == rhs.hidesTashkeel &&
        lhs.arabicWriting == rhs.arabicWriting &&
        lhs.searchQuery == rhs.searchQuery
    }
}

private struct NameRowDetails: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    #if HAS_QURAN
    @ObservedObject var quranData = QuranData.shared
    #endif

    let name: NameOfAllah
    let firstFoundTarget: (surahID: Int, ayahID: Int)?
    let showDescription: Bool
    let isExpanded: Bool

    var body: some View {
        VStack(alignment: .leading) {
            // Always whole: a row that is closing still shows what it is putting away (`GrowsInPlace`).
            Group {
                if !name.otherNames.isEmpty {
                    // Baseline-aligned and free to wrap: a name with many alternates used to clip to
                    // whatever fit on the label's line.
                    otherNamesLine {
                        Text("Other Names:")
                            .font(WatchMetric.pick(Font.subheadline, watch: Font.footnote).weight(.semibold))
                            .foregroundColor(settings.accentColor.color)

                        Text(name.otherNames.joined(separator: ", "))
                            .font(WatchMetric.pick(Font.subheadline, watch: Font.footnote))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                            .leftToRightContent()
                    }
                    .transition(.opacity)
                }

                Text.islamText(name.desc, highlightAllah: settings.highlightAllahNamesIslam)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .leftToRightContent()
                    .transition(.opacity)
                    .padding(.top, 2)

                #if os(iOS)
                if NamesDetailsStore.isBundled {
                    NameDetailLink(name: name)
                }
                #endif

                #if HAS_QURAN
                if let target = firstFoundTarget {
                    Text("View First Found")
                        .font(WatchMetric.pick(Font.caption, watch: Font.footnote).weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                        .conditionalGlassEffect(useColor: 0.2, inRow: true, chip: .caption)
                        .padding(.top, WatchMetric.pick(6, watch: 2))
                        .background(
                            NavigationLink("", destination: LazyDestination { ayahsDestination(for: target) })
                                .opacity(0)
                        )
                }
                #endif
            }
        }
    }

    /// The label beside the names on the phone, over them on the watch, where the two shared a line
    /// and the names were a column one word wide.
    @ViewBuilder
    private func otherNamesLine<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        #if os(watchOS)
        VStack(alignment: .leading, spacing: 0) { content() }
        #else
        HStack(alignment: .firstTextBaseline) { content() }
        #endif
    }

    #if HAS_QURAN
    @ViewBuilder
    private func ayahsDestination(for target: (surahID: Int, ayahID: Int)) -> some View {
        if let surah = quranData.surah(target.surahID) {
            // The Name's ayah is kept by Hafs's count; the reader opens at its own number for those words
            // (2026-12-25: under Warsh "View First Found" landed one ayah late in al-Baqarah).
            SurahView(surah: surah, ayah: QiraahComparison.readerNumber(forHafs: target.ayahID, surahID: target.surahID))
        } else {
            EmptyStateView("Reference not found", symbol: "book", size: .page)
        }
    }
    #endif
}

private struct VerseReflectionCard: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    let title: String
    let contentText: String

    var body: some View {
        content
    }
    
    var content: some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(6, watch: 1)) {
            Text(title.localizedDigits)
                .font(WatchMetric.pick(Font.subheadline, watch: Font.footnote).weight(.semibold))
                .foregroundColor(settings.accentColor.color)

            Text.islamText(contentText, highlightAllah: settings.highlightAllahNamesIslam)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The watch's row is the card.
        .padding(WatchMetric.pick(10, watch: 0))
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.secondary.opacity(WatchMetric.pick(0.1, watch: 0)))
        )
        .padding(WatchMetric.pick(-4, watch: 0))
    }
}

#if os(iOS)
/// The 99 Names menu, shared by `NameRow`'s `contextMenu` and `NameGridTile`'s press-and-hold
/// `GridTileMenu`: one list of actions, in one order, whichever mode the screen is in.
@ViewBuilder
func nameContextItems(_ name: NameOfAllah, isFavorite: Bool, onScrollTo: (() -> Void)? = nil) -> some View {
    MenuRow(String(localized: "Name Actions")) {
        MenuRowToggle(String(localized: "Favorite"), systemImage: isFavorite ? "star.fill" : "star", isOn: isFavorite) {
            withAnimation(.easeInOut) {
                Settings.shared.toggleNameFavoriteOrConfirm(number: name.number, transliteration: name.transliteration)
            }
        }
        // ONE entry where six Copy items used to sit (Abu, 2026-09-23). The sheet asks which parts you
        // want, previews them, and its own Copy button is what replaced "Copy All" and the rest - so
        // this is both the share AND the copy door. See `NameShareSheet`.
        MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up") {
            NameSharePresenter.shared.present(name)
        }
        MenuRowButton(String(localized: "Full Screen"), systemImage: "arrow.up.left.and.arrow.down.right") {
            FocusOverlayPresenter.shared.present(.name(name))
        }
    }

    // Only while searching: the row's own tap already does this, and the grid tile has no other way.
    if let onScrollTo {
        Divider()

        Button {
            Settings.shared.hapticFeedback()
            onScrollTo()
        } label: {
            Label("Scroll To Name", systemImage: "arrow.down.circle")
        }
    }
}

#endif

/// Press-and-hold opens the same menu the row carries (`GridTileMenu`); a tap opens the name
/// fullscreen WITH the second half the list row expands to (Other Names, the description, and the
/// two doors under it) - see `FocusNameDetails`. Expanding in place is a list-row idea, so the
/// overlay is where a tile shows it.
private struct NameGridTile: View, Equatable {

    let name: NameOfAllah
    let isFavorite: Bool
    let accentColor: AccentColor
    let useFontArabic: Bool
    let fontArabic: String
    /// The `.custom` accent resolves `.color` through this hex, so an edit to it must fail `==` -
    /// comparing only the enum case left tiles on the old tint (the `ReciterRow` fix, applied here).
    var customAccentHex: String = Settings.shared.customAccentColorHex
    /// Islam Settings' "Highlight Allah", captured and compared like the rest.
    var highlightAllah: Bool = Settings.shared.highlightAllahNamesIslam
    var hidesTashkeel: Bool = Settings.shared.hideIslamTashkeel
    var arabicWriting: ArabicWriting.Style = Settings.shared.arabicWriting
    /// Islam Settings' Arabic size, captured and compared like the rest.
    var arabicScale: CGFloat = Settings.shared.islamArabicScale

    /// Every appearance input is a stored value, so equality of the values means the drawn tile is identical.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name &&
        lhs.highlightAllah == rhs.highlightAllah &&
        lhs.hidesTashkeel == rhs.hidesTashkeel &&
        lhs.arabicWriting == rhs.arabicWriting &&
        lhs.isFavorite == rhs.isFavorite &&
        lhs.accentColor == rhs.accentColor &&
        lhs.customAccentHex == rhs.customAccentHex &&
        lhs.useFontArabic == rhs.useFontArabic &&
        lhs.fontArabic == rhs.fontArabic &&
        lhs.arabicScale == rhs.arabicScale
    }

    var body: some View {
        #if os(iOS)
        GridTileMenu {
            Settings.shared.hapticFeedback()
            // `withDetails`: a tile has no way to expand in place, so its tap opens the name with
            // everything the list row shows expanded (Abu, 2026-09-23).
            FocusOverlayPresenter.shared.present(.name(name, withDetails: true))
        } menu: {
            nameContextItems(name, isFavorite: isFavorite)
        } label: {
            tile
        }
        // OUTSIDE the menu's label: inside, the star's tap target fights the long press.
        .gridFavoriteStar(
            isFavorite: isFavorite,
            accent: accentColor.color,
            accessibilityName: name.transliteration,
            showsOutline: false
        ) {
            Settings.shared.toggleNameFavoriteOrConfirm(number: name.number, transliteration: name.transliteration)
        }
        #else
        tile
            .gridFavoriteStar(
                isFavorite: isFavorite,
                accent: accentColor.color,
                accessibilityName: name.transliteration,
                showsOutline: false
            ) {
                Settings.shared.toggleNameFavoriteOrConfirm(number: name.number, transliteration: name.transliteration)
            }
        #endif
    }

    private var tile: some View {
        VStack(spacing: 3) {
            Text.islamArabic(name.displayArabicName, highlightAllah: highlightAllah)
                .font(useFontArabic ? Font.arabic(fontArabic, size: (20 * arabicScale).rounded()) : Font.arabicStyle(.title3, scale: arabicScale))
                .arabicFontDesign(custom: useFontArabic && fontArabic != Settings.systemArabicFontName)
                .foregroundColor(accentColor.color)
                .multilineTextAlignment(.center)
                // `displayArabicName` puts each word on its own line, and Dhul-Jalaali-Wal-Ikram has
                // three: a two-line cap cut it to "ذُو / الجَلَالِ..." (Abu, 2026-11-16).
                .lineLimit(3)
                .minimumScaleFactor(0.7)

            Text(name.transliteration)
                .font(.caption.weight(.semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text("\(name.number)")
                .font(.caption2)
                .foregroundColor(.secondaryOnGlass)
        }
        // As tall as its row (Abu, 2026-12-07: tiles side by side the same height): a name of one word
        // stands beside one of three, and the grid offers every tile the taller one's height.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
        // Only a favorite is tinted; every other tile is clear. A grid where all 99 boxes are filled is just a
        // wall of color, and the favorites disappear into it.
        .contentSurface(
            clear: !isFavorite,
            rectangle: true,
            useColor: isFavorite ? 0.25 : nil,
            customTint: isFavorite ? accentColor.color : nil,
            inRow: true
        )
    }
}

#Preview {
    AlIslamPreviewContainer {
        NamesView()
    }
}
