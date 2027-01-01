#if os(iOS)
import SwiftUI

// Root and lemma of every word of the Quran, from `Resources/Data/Quran/Morphology.json.xz`
// (Scripts/build_qul_packs.py): the Quranic Arabic Corpus morphology (Kais Dukes), as redistributed
// by the Quranic Universal Library. Two things use it: the word card names the tapped word's root and
// dictionary form and lists every other word of that root, and the Quran tab's search answers a bare
// root (رحم, سلم) with every ayah that carries it.
//
// THE INVARIANT: like the gloss pack, one entry per whitespace token of THIS APP's Hafs text, in the
// app's own token order (the alignment against Quran.com's word positions is done at build time and
// gated by Scripts/verify_qul_packs.py). Index n is the nth token; 0 means "no root" (particles,
// the ۞ mark). The reader never matches or normalizes.

/// One word of the Quran: the ayah and the 0-based index of the token inside its raw Hafs text.
struct WordLocation: Hashable, Identifiable {
    let surah: Int
    let ayah: Int
    let token: Int

    var id: String { "\(surah):\(ayah):\(token)" }
    var ayahKey: String { "\(surah):\(ayah)" }
}

final class MorphologyStore: @unchecked Sendable {
    static let shared = MorphologyStore()
    private init() {}

    struct Root: Equatable {
        /// The letters with spaces between them, the way lexicons print a root: "ر ب ب", a hamza as
        /// ء ("ء خ ر", "س ء ل").
        let letters: String
        /// Buckwalter transliteration of the same letters ("rbb"), kept for Latin-typed lookups.
        let buckwalter: String
        /// The letters as the pack spells them, a hamza as a bare alif ("ا خ ر"): what the search fold
        /// compares, since the fold drops a bare ء and turns every hamza seat into ا.
        let packLetters: String

        init(packLetters: String, buckwalter: String) {
            self.packLetters = packLetters
            self.buckwalter = buckwalter
            self.letters = Self.shownLetters(packLetters)
        }

        var joined: String { packLetters.replacingOccurrences(of: " ", with: "") }

        /// The corpus writes a root's hamza as a bare alif (Buckwalter `A`), and a root never holds a
        /// long alif (a word's long alif comes from a waaw, a yaa or a hamza), so every alif in a root
        /// is its hamza: shown as ء, the letter it is (Abu, 2026-12-12, on آخِرَة: the root is ء خ ر,
        /// filed under the hamza in Mukhtaar as-SiHaaH and Lisaan al-'Arab; the card said ا خ ر).
        static func shownLetters(_ packLetters: String) -> String {
            packLetters.replacingOccurrences(of: "\u{0627}", with: "\u{0621}")
        }
    }

    struct Lemma: Equatable {
        /// The dictionary form with its marks: رَبّ.
        let text: String
        /// The same without marks: رب.
        let clean: String
    }

    private struct Table {
        let roots: [Root]
        let lemmas: [Lemma]
        /// surah id → ayahs in id order → one id per token (0 = none).
        let rootIDs: [Int: [[Int]]]
        let lemmaIDs: [Int: [[Int]]]
    }

    private struct Occurrences {
        let byRoot: [Int: [WordLocation]]
        let byLemma: [Int: [WordLocation]]
    }

    private let lock = NSLock()
    private var table: Table?
    private var occurrences: Occurrences?
    private var loadFailed = false

    static let isBundled: Bool = ThemesPack.url("Morphology") != nil

    // MARK: Lookups

    func root(id: Int) -> Root? {
        guard id >= 1, let table = loadedTable(), id <= table.roots.count else { return nil }
        return table.roots[id - 1]
    }

    func lemma(id: Int) -> Lemma? {
        guard id >= 1, let table = loadedTable(), id <= table.lemmas.count else { return nil }
        return table.lemmas[id - 1]
    }

    /// The root and lemma ids of every token of the ayah's RAW Hafs text (0 = none), or nil when the
    /// pack is missing or does not cover the ayah.
    func ids(surah: Int, ayah: Int) -> (roots: [Int], lemmas: [Int])? {
        guard let table = loadedTable(),
              let roots = table.rootIDs[surah], let lemmas = table.lemmaIDs[surah],
              ayah >= 1, ayah <= roots.count, ayah <= lemmas.count else { return nil }
        return (roots[ayah - 1], lemmas[ayah - 1])
    }

    /// The root of one token of the raw Hafs text.
    func root(surah: Int, ayah: Int, token: Int) -> (id: Int, root: Root)? {
        guard let ids = ids(surah: surah, ayah: ayah), ids.roots.indices.contains(token) else { return nil }
        let id = ids.roots[token]
        guard let root = root(id: id) else { return nil }
        return (id, root)
    }

    /// The lemma of one token of the raw Hafs text.
    func lemma(surah: Int, ayah: Int, token: Int) -> (id: Int, lemma: Lemma)? {
        guard let ids = ids(surah: surah, ayah: ayah), ids.lemmas.indices.contains(token) else { return nil }
        let id = ids.lemmas[token]
        guard let lemma = lemma(id: id) else { return nil }
        return (id, lemma)
    }

    /// Every root of the Quran with how many words carry it, for the pictures that count them all.
    func everyRoot() -> [(id: Int, root: Root, words: Int)] {
        guard let table = loadedTable(), let places = loadedOccurrences()?.byRoot else { return [] }
        return table.roots.enumerated().map { ($0 + 1, $1, places[$0 + 1]?.count ?? 0) }
    }

    /// Every dictionary form of the Quran with how many words carry it.
    func everyLemma() -> [(id: Int, lemma: Lemma, words: Int)] {
        guard let table = loadedTable(), let places = loadedOccurrences()?.byLemma else { return [] }
        return table.lemmas.enumerated().map { ($0 + 1, $1, places[$0 + 1]?.count ?? 0) }
    }

    /// Every word of the Quran carrying this root, in mushaf order.
    func occurrences(ofRoot id: Int) -> [WordLocation] {
        loadedOccurrences()?.byRoot[id] ?? []
    }

    /// Every word of the Quran carrying this lemma, in mushaf order.
    func occurrences(ofLemma id: Int) -> [WordLocation] {
        loadedOccurrences()?.byLemma[id] ?? []
    }

    /// The fold both a typed query and the tables are compared under: the search fold (hamza
    /// seats, dagger alif, teh marbuta) with every space and mark gone.
    static func fold(_ text: String) -> String {
        Settings.shared.cleanSearch(text.removingArabicDiacriticsAndSigns, whitespace: true)
            .replacingOccurrences(of: " ", with: "")
    }

    /// Roots whose letters, run together, are exactly the folded query - a bare 2-5 letter Arabic
    /// word typed into the search (رحم, سلم, كتب). Nothing for anything longer or with spaces.
    func roots(matching query: String) -> [(id: Int, root: Root)] {
        let folded = Self.fold(query)
        guard (2...5).contains(folded.count), folded.allSatisfy(\.isArabicLetterForMorphology),
              let table = loadedTable() else { return [] }
        // The Quran search's body asked this per pass while a query was typed; the table is immutable
        // and the fold pure, so the last answer is kept (Phase 10.8). `foldedRoots` is built once.
        lock.lock()
        if let memo = rootsMemo, memo.folded == folded { lock.unlock(); return memo.hits }
        if foldedRoots == nil { foldedRoots = table.roots.map { Self.fold($0.joined) } }
        let foldedList = foldedRoots ?? []
        lock.unlock()
        var hits: [(id: Int, root: Root)] = []
        for (index, candidate) in foldedList.enumerated() where candidate == folded {
            hits.append((index + 1, table.roots[index]))
        }
        lock.lock(); rootsMemo = (folded, hits); lock.unlock()
        return hits
    }

    /// Lemmas whose bare form is exactly the folded query (كتاب, صلاة).
    func lemmas(matching query: String) -> [(id: Int, lemma: Lemma)] {
        let folded = Self.fold(query)
        guard folded.count >= 2, folded.allSatisfy(\.isArabicLetterForMorphology),
              let table = loadedTable() else { return [] }
        lock.lock()
        if let memo = lemmasMemo, memo.folded == folded { lock.unlock(); return memo.hits }
        if foldedLemmas == nil { foldedLemmas = table.lemmas.map { Self.fold($0.clean.isEmpty ? $0.text : $0.clean) } }
        let foldedList = foldedLemmas ?? []
        lock.unlock()
        var hits: [(id: Int, lemma: Lemma)] = []
        for (index, candidate) in foldedList.enumerated() where candidate == folded {
            hits.append((index + 1, table.lemmas[index]))
        }
        lock.lock(); lemmasMemo = (folded, hits); lock.unlock()
        return hits
    }

    /// The folded forms the two matchers compare against (built once per load) and their last answers.
    private var foldedRoots: [String]?
    private var foldedLemmas: [String]?
    private var rootsMemo: (folded: String, hits: [(id: Int, root: Root)])?
    private var lemmasMemo: (folded: String, hits: [(id: Int, lemma: Lemma)])?

    /// Warms the parse (and the inverted index) off the calling thread's critical path.
    static func prewarm() {
        guard isBundled else { return }
        Task.detached(priority: .utility) {
            _ = MorphologyStore.shared.loadedOccurrences()
            _ = RootMeaningStore.shared.meaning(ofRoot: 1)
        }
    }

    func unload() {
        RootMeaningStore.shared.unload()
        QuranLexiconStore.shared.unload()
        lock.lock(); defer { lock.unlock() }
        table = nil
        occurrences = nil
        loadFailed = false
        foldedRoots = nil
        foldedLemmas = nil
        rootsMemo = nil
        lemmasMemo = nil
    }

    // MARK: Loading

    private func loadedTable() -> Table? {
        lock.lock()
        if let table { lock.unlock(); return table }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()

        guard let parsed = Self.load() else {
            lock.lock(); loadFailed = true; lock.unlock()
            return nil
        }
        lock.lock(); defer { lock.unlock() }
        if let table { return table }
        table = parsed
        return parsed
    }

    private func loadedOccurrences() -> Occurrences? {
        lock.lock()
        if let occurrences { lock.unlock(); return occurrences }
        lock.unlock()
        guard let table = loadedTable() else { return nil }

        var byRoot: [Int: [WordLocation]] = [:]
        var byLemma: [Int: [WordLocation]] = [:]
        for surah in table.rootIDs.keys.sorted() {
            let roots = table.rootIDs[surah] ?? []
            let lemmas = table.lemmaIDs[surah] ?? []
            for (ayahIndex, tokens) in roots.enumerated() {
                for (token, id) in tokens.enumerated() where id != 0 {
                    byRoot[id, default: []].append(WordLocation(surah: surah, ayah: ayahIndex + 1, token: token))
                }
            }
            for (ayahIndex, tokens) in lemmas.enumerated() {
                for (token, id) in tokens.enumerated() where id != 0 {
                    byLemma[id, default: []].append(WordLocation(surah: surah, ayah: ayahIndex + 1, token: token))
                }
            }
        }
        let built = Occurrences(byRoot: byRoot, byLemma: byLemma)
        lock.lock(); defer { lock.unlock() }
        if let occurrences { return occurrences }
        occurrences = built
        return built
    }

    private static func load() -> Table? {
        guard let root = ThemesPack.json("Morphology") as? [String: Any],
              let rootRows = root["roots"] as? [[String]],
              let lemmaRows = root["lemmas"] as? [[String]],
              let rootIDs = root["r"] as? [String: [[Int]]],
              let lemmaIDs = root["l"] as? [String: [[Int]]] else { return nil }
        let roots = rootRows.map { Root(packLetters: $0.first ?? "", buckwalter: $0.count > 1 ? $0[1] : "") }
        let lemmas = lemmaRows.map { Lemma(text: $0.first ?? "", clean: $0.count > 1 ? $0[1] : "") }
        func keyed(_ raw: [String: [[Int]]]) -> [Int: [[Int]]] {
            var out: [Int: [[Int]]] = [:]
            for (key, rows) in raw {
                if let sid = Int(key) { out[sid] = rows }
            }
            return out
        }
        let table = Table(roots: roots, lemmas: lemmas, rootIDs: keyed(rootIDs), lemmaIDs: keyed(lemmaIDs))
        return table.roots.isEmpty || table.rootIDs.isEmpty ? nil : table
    }
}

private extension Character {
    var isArabicLetterForMorphology: Bool {
        guard let scalar = unicodeScalars.first else { return false }
        return (0x0621...0x064A).contains(scalar.value)
    }
}

// MARK: - The word card's morphology section

/// Root, dictionary form and counts for one tapped word, with the way into every other word of the
/// same root. Sits in the word card under the meaning; silent when the pack has nothing for the word.
struct WordMorphologySection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let surah: Surah
    let ayah: Ayah
    /// The token index inside the ayah's RAW Hafs text (the index the pack is aligned to).
    let tokenIndex: Int

    private var rootInfo: (id: Int, root: MorphologyStore.Root)? {
        MorphologyStore.shared.root(surah: surah.id, ayah: ayah.id, token: tokenIndex)
    }

    private var lemmaInfo: (id: Int, lemma: MorphologyStore.Lemma)? {
        MorphologyStore.shared.lemma(surah: surah.id, ayah: ayah.id, token: tokenIndex)
    }

    var body: some View {
        let rootInfo = WordCardTrace.measure("morphology.root") { self.rootInfo }
        let lemmaInfo = WordCardTrace.measure("morphology.lemma") { self.lemmaInfo }
        let rootCount = WordCardTrace.measure("morphology.rootOccurrences") {
            rootInfo.map { MorphologyStore.shared.occurrences(ofRoot: $0.id).count } ?? 0
        }
        if MorphologyStore.isBundled, rootInfo != nil || lemmaInfo != nil {
            VStack(alignment: .leading, spacing: 10) {
                Divider()
                    .padding(.bottom, 4)

                Text("ROOT AND FORM")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)

                HStack(alignment: .top, spacing: 12) {
                    if let rootInfo {
                        morphologyTile(title: String(localized: "Root"), value: rootInfo.root.letters, count: rootCount)
                    }
                    if let lemmaInfo {
                        morphologyTile(title: String(localized: "Dictionary form"), value: lemmaInfo.lemma.text, count: MorphologyStore.shared.occurrences(ofLemma: lemmaInfo.id).count)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                if let rootInfo {
                    let locations = MorphologyStore.shared.occurrences(ofRoot: rootInfo.id)
                    NavigationLink {
                        LazyDestination {
                            RootOccurrencesView(
                                title: String(localized: "Root \(rootInfo.root.letters)"),
                                locations: locations,
                                highlight: WordLocation(surah: surah.id, ayah: ayah.id, token: tokenIndex)
                            )
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "text.magnifyingglass")
                            Text("Every Word From This Root")
                                .fontWeight(.medium)
                            Spacer()
                            CountPill(count: locations.count, inRow: true)
                            Image(systemName: "chevron.forward")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .font(.subheadline)
                        .foregroundColor(settings.accentColor.color)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(settings.accentColor.color.opacity(0.10))
                        )
                    }
                    .buttonStyle(.plain)
                }

                Text("Roots and dictionary forms from the Quranic Arabic Corpus (Kais Dukes), via the Quranic Universal Library.")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 8)
        }
    }

    private func morphologyTile(title: String, value: String, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.localizedUppercase)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.custom(settings.quranArabicFontName(for: nil), size: 22))
                .arabicFontDesign(custom: true)
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(count == 1 ? "1 word in the Quran" : "\(count) words in the Quran")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        // The two tiles one height, whichever title or count wraps (the row is `fixedSize`).
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }
}

// MARK: - Every word of one root

/// The ayahs carrying a root (or a dictionary form), the carrying word tinted in each. Pushed inside a
/// sheet (the word card) or from the Quran tab's search; with `onOpenAyah` set, tapping a row opens
/// the ayah in the reader.
struct RootOccurrencesView: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let title: String
    let locations: [WordLocation]
    /// The word the list was opened from, marked so the reader can find their place in a long list.
    var highlight: WordLocation? = nil
    /// The root the words share, on a root's own page: what it means and the dictionary words it grew into stand
    /// above its ayahs.
    var rootID: Int? = nil
    /// Off when a word card opened the page: each of those words opens a card, which has this page behind it.
    var showsWords = true
    var onOpenAyah: ((Int, Int) -> Void)? = nil

    @State private var words: [ListedWord] = []
    @State private var showsEveryWord = false
    @State private var studied: QuranWord?
    @State private var searchText = ""
    /// The ayah rows' sheet host (`ListedAyahRow`): the ⋯ menu's and the hold's sheets.
    @State private var rowSheet: AyahRowSheetRequest?
    /// The reader's Compact switch (`SurahView.compactRows`, the same key), at the top of the ayahs.
    @AppStorage("quranSurahSearchCompact") private var compactRows = false

    private struct Row: Identifiable {
        let surah: Surah
        let ayah: Ayah
        let tokens: [Int]
        let id: String
    }

    /// The rows, and what each says folded for the search, made once: the root of the Name of Allah has 1,879
    /// ayahs, and every letter typed read, folded and searched the whole text of all of them.
    private final class Shelf: ObservableObject {
        var rows: [Row] = []
        var keys: [(surah: String, text: String)] = []
        /// What the rows were made for: another riwayah on screen, or other words, makes them again.
        var source = ""
    }
    @StateObject private var shelf = Shelf()

    private func rows() -> [Row] {
        let source = "\(settings.displayQiraah)|\(locations.count)"
        if shelf.rows.isEmpty || shelf.source != source {
            shelf.rows = makeRows()
            shelf.keys = []
            shelf.source = source
        }
        return shelf.rows
    }

    /// One row per ayah (a root can occur twice in an ayah), in mushaf order.
    private func makeRows() -> [Row] {
        var order: [String] = []
        var tokens: [String: [Int]] = [:]
        for location in locations {
            if tokens[location.ayahKey] == nil { order.append(location.ayahKey) }
            tokens[location.ayahKey, default: []].append(location.token)
        }
        return order.compactMap { key in
            let parts = key.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2, let surah = quranData.surah(parts[0]),
                  let ayah = quranData.ayah(surah: parts[0], ayah: parts[1]) else { return nil }
            return Row(surah: surah, ayah: ayah, tokens: tokens[key] ?? [], id: key)
        }
    }

    private func filtered(_ all: [Row]) -> [Row] {
        let query = settings.cleanSearch(searchText, whitespace: true)
        guard !query.isEmpty else { return all }
        if shelf.keys.count != all.count {
            shelf.keys = all.map { row in
                (settings.cleanSearch(row.surah.nameTransliteration),
                 settings.cleanSearch(row.ayah.textEnglishSaheeh) + "\n" + settings.cleanSearch(row.ayah.textHafs))
            }
        }
        let names = LatinSpelling.alternatives(of: query)
        return zip(all, shelf.keys).filter { row, key in
            key.surah.containsAny(of: names) || row.id.contains(query) || key.text.contains(query)
        }.map(\.0)
    }

    var body: some View {
        let all = rows()
        let shown = filtered(all)
        let ayahCount = all.count
        let counts = Dictionary(grouping: locations, by: \.surah).mapValues(\.count)

        ScrollViewReader { proxy in
        List {
            if searchText.isEmpty, let rootID, RootMeaningStore.shared.meaning(ofRoot: rootID) != nil {
                Section {
                    RootMeaningLines(rootID: rootID)
                        .padding(.vertical, 2)
                    LaneEntryDoor(rootID: rootID, letters: MorphologyStore.shared.root(id: rootID)?.letters ?? "")
                } header: {
                    ResourceSectionHeader(String(localized: "WHAT IT MEANS"), icon: "leaf")
                }
            }
            if searchText.isEmpty, !words.isEmpty { wordsSection }
            if searchText.isEmpty, SurahSpread.isWorthDrawing(counts) {
                Section {
                    SurahSpread(counts: counts, unit: { $0 == 1 ? String(localized: "\($0) time") : String(localized: "\($0) times") }) { surah in
                        guard let first = shown.first(where: { $0.surah.id == surah }) else { return }
                        withAnimation(.easeInOut) { proxy.scrollTo(first.id, anchor: .top) }
                    }
                }
            }

            Section(header: SectionPillHeader(title: String(localized: "AYAHS"), count: shown.count, compactToggle: $compactRows)) {
                ForEach(shown) { row in
                    occurrenceRow(row)
                        .id(row.id)
                }
                if shown.isEmpty {
                    EmptyStateView("No ayahs match your search.", symbol: "text.magnifyingglass", size: .page)
                }
            }

            if searchText.isEmpty {
                Section(footer:
                    // Two counts, each with its own singular: most dictionary forms come once.
                    Text(verbatim: [String(localized: "\(locations.count) words"), String(localized: "\(ayahCount) ayahs")].joined(separator: JoinSeparator.dot)
                        + "\n" + String(localized: "The tinted word carries the root; roots come from the Quranic Arabic Corpus via the Quranic Universal Library.")
                        + (rootID == nil ? "" : "\n" + String(localized: "What each root means was written for this app, after Ibn F\u{0101}ris and ar-R\u{0101}ghib.")))
                ) { EmptyView() }
            }
        }
        .applyConditionalListStyle()
        }
        .dismissKeyboardOnScroll()
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut), placeholder: String(localized: "Search these ayahs"))
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .listedAyahSheets($rowSheet)
        .sheet(item: $studied) { QuranWordStudySheet(word: $0) }
        .task(id: rootID) {
            guard let rootID, showsWords, words.isEmpty else { return }
            words = await QuranLexiconStore.shared.loaded()?.words(ofRoot: rootID) ?? []
        }
    }

    private static let firstWords = 5

    /// The dictionary words the root grew into, most used first; one opens its card.
    private var wordsSection: some View {
        Section {
            ForEach(showsEveryWord || words.count <= Self.firstWords + 1 ? words : Array(words.prefix(Self.firstWords))) { entry in
                QuranWordRow(word: entry.word, isKnown: false, showsRank: false, showsRoot: false) { studied = entry.word }
            }
            if words.count > Self.firstWords + 1 {
                ShowMoreRow(expanded: $showsEveryWord, total: words.count, noun: "", translated: true)
            }
        } header: {
            SectionPillHeader(title: String(localized: "WORDS FROM THIS ROOT"), count: words.count, icon: "character.book.closed")
        }
    }

    /// The reader's own row (`ListedAyahRow`), the root's words painted in the accent: the ⋯ and the
    /// hold carry Share, Copy, Tafsir and the rest, as in the Quran tab. Tapping the row opens the ayah.
    private func occurrenceRow(_ row: Row) -> some View {
        let isOrigin = highlight?.surah == row.surah.id && highlight?.ayah == row.ayah.id
        return ListedAyahRow(surah: row.surah, ayah: row.ayah,
                             caption: isOrigin ? String(localized: "This ayah") : nil,
                             markedWords: row.tokens, compact: compactRows, onOpen: onOpenAyah, sheet: $rowSheet)
    }
}
#endif
