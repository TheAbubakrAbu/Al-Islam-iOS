import SwiftUI

#if os(iOS)
// MARK: - Word of the Day

/// One curated piece of Quranic vocabulary: the form the card shows (an anchor occurrence), its
/// transliteration and meaning, and every ayah the WORD appears in, whatever is joined to it: and,
/// with, the article, a pronoun ending (ٱلۡمِيزَانَ counts وَٱلۡمِيزَانَ too: 9 times, where its exact
/// spelling stands only 3). 300 words: the first 149 are Tilawa's curation (Jamil Hammoudeh, with
/// permission), the other 151 this app's own (2026-12-01), themes interleaved so consecutive days feel
/// varied (`Scripts/word_of_day_words.tsv`); the occurrences are derived from the Quranic Arabic Corpus
/// and located in this app's own Hafs text by `Scripts/build_word_of_day.py`, so the count on the card
/// and the list behind it are one derivation.
struct WordOfDayEntry: Identifiable, Equatable {
    struct Occurrence: Equatable {
        let surah: Int
        let ayah: Int
        /// 0-based whitespace-token indices into the ayah's raw Hafs text (a word can repeat inside one
        /// ayah: al-mulk three times in 3:26), the same indexing `WordTokens` uses.
        let tokens: [Int]
    }

    let id: String
    let transliteration: String
    let meaning: String
    /// The anchor occurrence: the token whose form the card shows, and whose root and dictionary form
    /// the word's screen lists. Not always the first appearance (`firstSurah`): the bare form can come
    /// after the word first appears with a particle joined to it.
    let surah: Int
    let ayah: Int
    let token: Int
    /// Hits across the whole Quran (the sum of every occurrence's token count).
    let count: Int
    /// Every ayah carrying the word, in mushaf order.
    let occurrences: [Occurrence]

    /// Where the word first appears in the mushaf: the first occurrence, else the anchor.
    var firstSurah: Int { occurrences.first?.surah ?? surah }
    var firstAyah: Int { occurrences.first?.ayah ?? ayah }

    /// The written form: this app's own token at the anchor, read from the Quran text (the pack
    /// stores no copy of a Quranic word, so the form can never differ from the reader's).
    var arabic: String {
        guard let ayahRow = QuranData.shared.ayah(surah: surah, ayah: ayah) else { return "" }
        let tokens = WordTokens.tokens(in: ayahRow.displayArabicText(surahId: surah, clean: false, qiraahOverride: ""))
        return tokens.indices.contains(token) ? tokens[token] : ""
    }
}

/// The bundled corpus (`Resources/Data/Quran/WordOfDay.json.xz`), parsed once off-main (kicked at
/// app init, before the under-cover walk builds the Quran root that reads it) and kept.
final class WordOfDayStore: @unchecked Sendable {
    static let shared = WordOfDayStore()
    private init() {}

    /// Looked up once, on the main thread at app init (`prewarm()` checks `isBundled` first), so the
    /// launch parse never looks the pack up on its background thread: that lookup crashed once for the
    /// Reminder of the Day beside it (`DailyReminderStore.packURL`).
    static let packURL: URL? = ThemesPack.url("WordOfDay")

    /// A cheap URL lookup, so the settings toggle and the summary grid can gate on it without a parse.
    static let isBundled: Bool = packURL != nil

    private let lock = NSLock()
    private var loaded: [WordOfDayEntry]?
    private var loadFailed = false
    /// True while one thread parses the pack; a second asker waits instead of parsing a copy (the
    /// old accessor dropped the lock during the parse, so the root body and the prewarm both parsed).
    private var loading = false
    private let loadDone = DispatchGroup()
    private var waiters: [CheckedContinuation<Void, Never>] = []

    /// The corpus. Parses on the calling thread when nothing has parsed it yet, waits (never parses
    /// twice) when another thread is on it. Never from a view body: `wordsIfLoaded` there.
    var words: [WordOfDayEntry] {
        lock.lock()
        if let loaded { lock.unlock(); return loaded }
        if loadFailed { lock.unlock(); return [] }
        if loading {
            lock.unlock()
            loadDone.wait()
            lock.lock(); defer { lock.unlock() }
            return loaded ?? []
        }
        loading = true
        loadDone.enter()
        lock.unlock()
        let parsed = Self.load()
        finishLoad(parsed)
        return parsed ?? []
    }

    /// The corpus if it is in memory, else nil (kicking the off-main parse if none is running): the
    /// accessor for view bodies, which must never parse.
    var wordsIfLoaded: [WordOfDayEntry]? {
        lock.lock()
        let loaded = loaded
        let failed = loadFailed
        lock.unlock()
        if let loaded { return loaded }
        if failed { return [] }
        prewarm()
        return nil
    }

    /// Whether the corpus is in memory (or failed to parse).
    var isLoaded: Bool {
        lock.lock(); defer { lock.unlock() }
        return loaded != nil || loadFailed
    }

    /// Parses off-main, once; safe to call again from anywhere.
    func prewarm() {
        guard Self.isBundled else { return }
        lock.lock()
        let needed = loaded == nil && !loadFailed && !loading
        if needed {
            loading = true
            loadDone.enter()
        }
        lock.unlock()
        guard needed else { return }
        DispatchQueue.global(qos: .utility).async { self.finishLoad(Self.load()) }
    }

    static func prewarm() { shared.prewarm() }

    /// Suspends until the corpus is in memory (or has failed), kicking the parse if nobody has.
    func waitUntilLoaded() async {
        guard Self.isBundled else { return }
        prewarm()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            lock.lock()
            if loaded != nil || loadFailed {
                lock.unlock()
                continuation.resume()
                return
            }
            waiters.append(continuation)
            lock.unlock()
        }
    }

    private func finishLoad(_ parsed: [WordOfDayEntry]?) {
        lock.lock()
        if let parsed { loaded = parsed } else { loadFailed = true }
        loading = false
        let parked = waiters
        waiters.removeAll()
        lock.unlock()
        loadDone.leave()
        parked.forEach { $0.resume() }
    }

    /// Today's word: the corpus walked in order (its themes are interleaved on purpose, so no
    /// hashing) one entry per daily-rollover day (Fajr by default, shared with every other "of the
    /// day" feature).
    func entry(for date: Date = Date()) -> WordOfDayEntry? {
        Self.word(in: words, for: date)
    }

    /// `entry(for:)` for view bodies: nil until the parse has landed.
    func entryIfLoaded(for date: Date = Date()) -> WordOfDayEntry? {
        guard let all = wordsIfLoaded else { return nil }
        return Self.word(in: all, for: date)
    }

    func entry(id: String) -> WordOfDayEntry? {
        words.first { $0.id == id }
    }

    private static func word(in all: [WordOfDayEntry], for date: Date) -> WordOfDayEntry? {
        guard !all.isEmpty else { return nil }
        let index = ((Settings.shared.dailyDayIndex(for: date) % all.count) + all.count) % all.count
        return all[index]
    }

    private static func load() -> [WordOfDayEntry]? {
        PackTrace.measure("WordOfDay") { () -> (result: [WordOfDayEntry]?, bytes: Int) in
            guard let url = packURL, let json = ThemesPack.data(at: url) else { return (nil, 0) }
            return (parse(json), json.count)
        }
    }

    private static func parse(_ json: Data) -> [WordOfDayEntry]? {
        guard let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any],
              // Version 2: the form is read from the Quran text at the anchor, not carried.
              root["version"] as? Int == 2,
              let rows = root["words"] as? [[String: Any]] else { return nil }
        var out: [WordOfDayEntry] = []
        out.reserveCapacity(rows.count)
        for row in rows {
            guard let id = row["id"] as? String,
                  let surah = row["s"] as? Int, let ayah = row["a"] as? Int, let token = row["p"] as? Int,
                  let count = row["n"] as? Int,
                  let occ = row["occ"] as? [[Any]] else { continue }
            let occurrences: [WordOfDayEntry.Occurrence] = occ.compactMap { item in
                guard item.count == 3, let s = item[0] as? Int, let a = item[1] as? Int,
                      let tokens = item[2] as? [Int] else { return nil }
                return .init(surah: s, ayah: a, tokens: tokens)
            }
            out.append(WordOfDayEntry(
                id: id,
                transliteration: row["tr"] as? String ?? "",
                meaning: row["en"] as? String ?? "",
                surah: surah, ayah: ayah, token: token, count: count,
                occurrences: occurrences
            ))
        }
        return out.isEmpty ? nil : out
    }
}

// MARK: - The word's own screen

/// The Word of the Day's screen: the word, what it means, how it spreads across the mushaf, its
/// root and dictionary form (from the morphology pack, when bundled), and every ayah it appears in
/// with the form tinted, each a tap away from the reader.
struct WordOfDayDetailView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let word: WordOfDayEntry
    var onOpenAyah: ((Int, Int) -> Void)? = nil
    /// The row to every word (`WordOfDayIndexView`). Off when the index itself pushed this screen: the
    /// two would make a corridor you could walk forever (`OpenScreens.swift`).
    var showsIndexDoor: Bool = true

    /// A word like an-nas lands 170+ ayahs here, every one of them full Quranic text: the first batch
    /// fills a screen and the rest arrives on demand.
    private static let firstBatch = 15
    private static let batchStep = 50
    @State private var visibleCount = WordOfDayDetailView.firstBatch
    /// The ayah rows' sheet host (`ListedAyahRow`): the ⋯ menu's and the hold's sheets.
    @State private var rowSheet: AyahRowSheetRequest?
    /// The reader's Compact switch (`SurahView.compactRows`, the same key), at the top of the ayahs.
    @AppStorage("quranSurahSearchCompact") private var compactRows = false

    private struct Row: Identifiable {
        let surah: Surah
        let ayah: Ayah
        let tokens: [Int]
        var id: String { "\(surah.id):\(ayah.id)" }
    }

    private struct Spread {
        var ayahs = 0
        var surahs = 0
        var meccan = 0
        var medinan = 0
        /// How many times in each surah.
        var counts: [Int: Int] = [:]
    }

    /// The anchor token's root and dictionary form with every location of each, from the
    /// morphology pack.
    private struct Morphology {
        var root: (id: Int, root: MorphologyStore.Root)?
        var rootLocations: [WordLocation] = []
        var lemma: (id: Int, lemma: MorphologyStore.Lemma)?
        var lemmaLocations: [WordLocation] = []

        /// What a name or a noun without a root is, in the root's place.
        var rootless: RootlessWord?
        var isEmpty: Bool { root == nil && lemma == nil && rootless == nil }
    }

    /// Everything the screen derives from the word, computed once in `.task` (the ayah lookups on the
    /// main actor, the morphology off it: a root like ق و ل has thousands of locations) and paged
    /// from here, so a "Show more" tap costs one body over a stored array instead of 170 ayah
    /// lookups and a root walk per evaluation.
    @State private var rows: [Row] = []
    @State private var morphology: Morphology?

    /// From the word alone, so the drawing is there on the first frame and not once the ayahs have been looked up.
    private var spread: Spread {
        var out = Spread()
        out.ayahs = word.occurrences.count
        for occurrence in word.occurrences {
            out.counts[occurrence.surah, default: 0] += occurrence.tokens.count
            if QuranData.shared.surah(occurrence.surah)?.type.lowercased().hasPrefix("mad") == true {
                out.medinan += occurrence.tokens.count
            } else {
                out.meccan += occurrence.tokens.count
            }
        }
        out.surahs = out.counts.count
        return out
    }

    private var arabicFontName: String { settings.quranArabicFontName(for: nil) }

    var body: some View {
        let _ = RenderCounter.hit("WordOfDayDetailView")
        let shown = Array(rows.prefix(visibleCount))
        let remaining = rows.count - shown.count
        let counts = spread.counts

        ScrollViewReader { proxy in
        List {
            Section {
                hero
            }

            // Every word the Word of the Day walks through, a tap away (Abu, 2026-11-27: "How to view all
            // words like for word of the day. Is there like a word encyclopedia?").
            if showsIndexDoor, let count = WordOfDayStore.shared.wordsIfLoaded?.count, count > 1 {
                Section {
                    NavigationLink(destination: LazyDestination {
                        WordOfDayIndexView(onOpenAyah: onOpenAyah)
                    }) {
                        SettingsRowLabel(title: String(localized: "All Words"), systemImage: "list.bullet",
                                         subtitle: String(localized: "Every word, A to Z"),
                                         accessory: AnyView(CountPill(count: count, inRow: true)))
                    }
                }
            }

            // Where it falls, drawn (2026-12-30); a word of a few places keeps its three numbers.
            if SurahSpread.isWorthDrawing(counts) {
                Section {
                    SurahSpread(counts: counts, unit: { $0 == 1 ? String(localized: "\($0) time") : String(localized: "\($0) times") }) { surah in
                        go(to: surah, proxy)
                    }
                    makkiAndMadani
                }
            } else {
                Section(header: Text("ACROSS THE QURAN")) {
                    // Three equals: they shrink together, then stack, never one label shrunk alone (Abu,
                    // 2026-12-10: "it's chopped"). Equal columns, so the fit is judged by the widest.
                    ShrinkTogether {
                        SummaryTileGrid(columns: 3, spacing: 0) { stats }
                            .overlay {
                                HStack(spacing: 0) {
                                    Color.clear
                                    Divider()
                                    Color.clear
                                    Divider()
                                    Color.clear
                                }
                            }
                    } fallback: {
                        VStack(spacing: 12) { stats }
                    }
                    .padding(.vertical, 4)

                    makkiAndMadani
                }
            }

            morphologySection

            Section(header: SectionPillHeader(title: String(localized: "WHERE IT APPEARS"), count: rows.count, compactToggle: $compactRows)) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, row in
                    occurrenceRow(row, isFirst: index == 0)
                        .id(row.id)
                }
                if remaining > 0 {
                    Button {
                        settings.hapticFeedback()
                        visibleCount += Self.batchStep
                    } label: {
                        Text("Show \(min(remaining, Self.batchStep)) more")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(settings.accentColor.color)
                            .frame(maxWidth: .infinity)
                    }
                }
            }

            Section(footer:
                Text("Counted wherever the word appears, whatever Arabic joins to it: and, with, the, or a pronoun ending. Its other forms, such as the plural, are under Form above, and its whole root under Root. Curated with Tilawa; the meanings start from Quran.com's word-by-word English.")
            ) { EmptyView() }
        }
        .applyConditionalListStyle()
        }
        // A word opened from the index on any other day is not the word OF the day.
        .navigationTitle(isToday ? String(localized: "Word of the Day") : word.meaning)
        .navigationBarTitleDisplayMode(.inline)
        .listedAyahSheets($rowSheet)
        .task { await derive() }
    }

    private var isToday: Bool {
        WordOfDayStore.shared.entryIfLoaded()?.id == word.id
    }

    /// To a surah's first ayah in the list, its batch drawn first: the list is scrolled a turn after its rows change.
    private func go(to surah: Int, _ proxy: ScrollViewProxy) {
        guard let index = rows.firstIndex(where: { $0.surah.id == surah }) else { return }
        let id = rows[index].id
        if index >= visibleCount { visibleCount = index + Self.firstBatch }
        DispatchQueue.main.async {
            withAnimation(.easeInOut) { proxy.scrollTo(id, anchor: .top) }
        }
    }

    /// The word's uses, split by where the surahs that hold them came down.
    private var makkiAndMadani: some View {
        let spread = spread
        let accent = settings.accentColor.color
        let sides = [(String(localized: "Makki"), accent, spread.meccan), (String(localized: "Madani"), madaniInk, spread.medinan)]
        return VStack(alignment: .leading, spacing: 8) {
            if word.count > 1 {
                Text("\(word.count) times in the Quran")
                    .font(.subheadline.weight(.semibold))
            }
            DataSplitBar(parts: sides.filter { $0.2 > 0 }.map { name, color, count in
                DataSplitBar.Part(id: name, value: Double(count), color: color,
                                  spoken: count == 1 ? String(localized: "\(count) time") : String(localized: "\(count) times"), heading: name)
            })
            FlowLegend(items: sides)
        }
        .padding(.vertical, 6)
    }

    @MainActor
    private func derive() async {
        let data = QuranData.shared
        let resolved: [Row] = word.occurrences.compactMap { occurrence in
            guard let surah = data.surah(occurrence.surah),
                  let ayah = data.ayah(surah: occurrence.surah, ayah: occurrence.ayah) else { return nil }
            return Row(surah: surah, ayah: ayah, tokens: occurrence.tokens)
        }
        rows = resolved
        let word = self.word
        morphology = await Task.detached(priority: .userInitiated) { () -> Morphology in
            let store = MorphologyStore.shared
            var out = Morphology()
            if let root = store.root(surah: word.surah, ayah: word.ayah, token: word.token) {
                out.root = root
                out.rootLocations = store.occurrences(ofRoot: root.id)
            } else {
                out.rootless = RootMeaningStore.shared.rootlessWord(at: WordLocation(surah: word.surah, ayah: word.ayah, token: word.token))
            }
            if let lemma = store.lemma(surah: word.surah, ayah: word.ayah, token: word.token) {
                out.lemma = lemma
                out.lemmaLocations = store.occurrences(ofLemma: lemma.id)
            }
            return out
        }.value
    }

    private var hero: some View {
        VStack(spacing: 8) {
            Text(settings.cleanedQuranArabic(word.arabic))
                .font(Font.arabic(arabicFontName, size: 44))
                .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            Text(word.transliteration)
                .font(.subheadline.italic())
                .foregroundStyle(.secondary)
                .leftToRightContent()

            Text("MEANING")
                .kerning(AppLanguage.letterSpacing(0.8))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.top, 8)

            Text(word.meaning)
                .font(.title3)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .leftToRightContent()

            if let surah = QuranData.shared.surah(word.firstSurah) {
                Text("First appears in \(surah.displayName) \(word.firstSurah):\(word.firstAyah)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }

    /// The word's count, its ayahs and its surahs, each a number over its name.
    @ViewBuilder
    private var stats: some View {
        stat(value: word.count, label: word.count == 1 ? String(localized: "Occurrence") : String(localized: "Occurrences"))
        stat(value: spread.ayahs, label: spread.ayahs == 1 ? String(localized: "Ayah") : String(localized: "Ayahs"))
        stat(value: spread.surahs, label: spread.surahs == 1 ? String(localized: "Surah") : String(localized: "Surahs"))
    }

    private func stat(value: Int, label: String) -> some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(.title2.weight(.bold))
                .monospacedDigit()
            Text(label.localizedUppercase)
                .kerning(AppLanguage.letterSpacing(0.6))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    /// Root and dictionary form of the anchor token, each a door to every ayah that carries it.
    @ViewBuilder
    private var morphologySection: some View {
        if let morphology, !morphology.isEmpty {
            Section(header: Text("ROOT AND FORM")) {
                if let root = morphology.root {
                    NavigationLink(destination: LazyDestination {
                        RootOccurrencesView(
                            title: String(localized: "Root \(root.root.letters)"),
                            locations: morphology.rootLocations,
                            highlight: WordLocation(surah: word.surah, ayah: word.ayah, token: word.token),
                            rootID: root.id,
                            onOpenAyah: onOpenAyah
                        )
                    }) {
                        morphologyRow(label: String(localized: "Root"), arabic: root.root.letters, count: morphology.rootLocations.count,
                                      meaning: RootMeaningStore.shared.meaning(ofRoot: root.id)?.meaning)
                    }
                } else if let rootless = morphology.rootless {
                    rootlessRow(rootless)
                }
                if let lemma = morphology.lemma {
                    NavigationLink(destination: LazyDestination {
                        RootOccurrencesView(
                            title: lemma.lemma.text,
                            locations: morphology.lemmaLocations,
                            highlight: WordLocation(surah: word.surah, ayah: word.ayah, token: word.token),
                            onOpenAyah: onOpenAyah
                        )
                    }) {
                        morphologyRow(label: String(localized: "Form"), arabic: lemma.lemma.text, count: morphology.lemmaLocations.count)
                    }
                }
            }
        }
    }

    /// مُوسَىٰ and زَنجَبِيل: no root, so what the word is and where it comes from.
    private func rootlessRow(_ rootless: RootlessWord) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text("Root")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(rootless.kind.title)
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
            }
            Text(verbatim: rootless.note)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .leftToRightContent()
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private func morphologyRow(label: String, arabic: String, count: Int, meaning: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(arabic)
                    .font(Font.arabic(arabicFontName, size: 22))
                    .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
                    .lineLimit(1)
                Spacer()
                CountPill(count: count)
            }
            if let meaning {
                Text(verbatim: meaning)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
        }
        .padding(.vertical, 2)
    }

    /// The reader's own row (`ListedAyahRow`), the word painted in the accent: the ⋯ and the hold
    /// carry Share, Copy, Tafsir and the rest, as in the Quran tab. Tapping the row opens the ayah.
    private func occurrenceRow(_ row: Row, isFirst: Bool) -> some View {
        let caption: String? = {
            if isFirst { return String(localized: "First appearance") }
            if row.tokens.count > 1 { return String(localized: "\(row.tokens.count) times in this ayah") }
            return nil
        }()
        return ListedAyahRow(surah: row.surah, ayah: row.ayah, caption: caption, markedWords: row.tokens,
                             compact: compactRows, onOpen: onOpenAyah, sheet: $rowSheet)
    }
}

// MARK: - Every word

/// Every word the Word of the Day walks through, A to Z by meaning, each row carrying its Arabic on the
/// same line (Abu, 2026-11-27: "How to view all words like for word of the day. Is there like a word
/// encyclopedia? Browse by index should mention Arabic word same page"). A row opens the word's own
/// screen; the search finds a word by its meaning, its transliteration or its Arabic. Under the list,
/// the 500 most common words of the Quran, the study page, for a reader who wants more than one a day.
struct WordOfDayIndexView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    var onOpenAyah: ((Int, Int) -> Void)? = nil

    private struct Row: Identifiable {
        let word: WordOfDayEntry
        let arabic: String
        /// Meaning, transliteration and the Arabic without its marks, folded once for the search.
        let key: String
        var id: String { word.id }
    }

    @State private var rows: [Row] = []
    @State private var searchText = ""

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var shown: [Row] {
        let folded = settings.cleanSearch(query, whitespace: true)
        guard !folded.isEmpty else { return rows }
        let spellings = LatinSpelling.alternatives(of: folded)
        return rows.filter { $0.key.containsAny(of: spellings) }
    }

    private var todayID: String? { WordOfDayStore.shared.entryIfLoaded()?.id }

    /// Where a gloss files in A to Z: past what the gloss adds in brackets ("(a greeting of) peace",
    /// "(is) Hell", "[the] heart") and a leading article, so "peace" files under P and "the stars" under S.
    static func sortKey(_ meaning: String) -> String {
        var key = meaning.replacingOccurrences(of: #"\([^)]*\)|\[[^\]]*\]"#, with: " ", options: .regularExpression)
        key = key.trimmingCharacters(in: .whitespaces)
        for article in ["the ", "a ", "an "] where key.lowercased().hasPrefix(article) {
            key = String(key.dropFirst(article.count))
            break
        }
        key = key.trimmingCharacters(in: .whitespaces)
        return key.isEmpty ? meaning : key
    }

    var body: some View {
        let shown = shown
        let todayID = todayID
        List {
            if query.isEmpty {
                ResourceHeroSection(ResourceHero(
                    eyebrow: String(localized: "WORD OF THE DAY"),
                    systemImage: "character.book.closed.fill",
                    headline: String(localized: "Every word, A to Z"),
                    message: String(localized: "One word of the Quran a day, and every one of them here. Open a word for its root, its form and every ayah it appears in.")
                ).folding(.message))
            }

            Section(header: SectionPillHeader(title: String(localized: "WORDS"), count: shown.count)) {
                ForEach(shown) { row in
                    NavigationLink(destination: LazyDestination {
                        WordOfDayDetailView(word: row.word, onOpenAyah: onOpenAyah, showsIndexDoor: false)
                    }) {
                        WordIndexRow(word: row.word, arabic: row.arabic, query: query, isToday: row.id == todayID)
                    }
                    .scrollDownRow(row.id, isResult: !query.isEmpty)
                }
                if shown.isEmpty, !query.isEmpty {
                    EmptyStateView("Nothing here matches your search.", symbol: "magnifyingglass", size: .page)
                }
            }

            #if HAS_QURAN
            if query.isEmpty {
                Section {
                    OpenScreenLink(screen: .quranWords) {
                        QuranWordsView()
                    } label: {
                        TajweedLinkLabel(systemImage: "graduationcap.fill", title: String(localized: "Quran Words"),
                                         caption: String(localized: "The 500 most common words make up four in five of the words you recite"))
                    }
                }
            }
            #endif
        }
        .applyConditionalListStyle()
        .dismissKeyboardOnScroll()
        // The app's own bottom search bar, the one every list search sits in (`ThemesBrowseView`).
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                      placeholder: String(localized: "Search words"))
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        .scrollDownHost($searchText)
        .navigationTitle("All Words")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard rows.isEmpty else { return }
            await WordOfDayStore.shared.waitUntilLoaded()
            let words = WordOfDayStore.shared.wordsIfLoaded ?? []
            rows = words.map { word in
                let arabic = word.arabic
                let key = settings.cleanSearch([word.meaning, word.transliteration, arabic.removingArabicDiacriticsAndSigns]
                    .joined(separator: " "), whitespace: true)
                return Row(word: word, arabic: arabic, key: key)
            }
            .sorted { Self.sortKey($0.word.meaning).localizedCaseInsensitiveCompare(Self.sortKey($1.word.meaning)) == .orderedAscending }
        }
    }
}

/// One word in the index: the meaning and its transliteration on the left, how often it appears, and
/// the Arabic on the right in the reader's face, so the list reads as a glossary without opening a row.
private struct WordIndexRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let word: WordOfDayEntry
    let arabic: String
    let query: String
    let isToday: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    HighlightedSnippet(source: word.meaning, term: query, font: .headline,
                                       accent: settings.accentColor.color, fg: .primary, lineLimit: 2)
                    if isToday {
                        Text("Today")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(settings.accentColor.color)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .contentSurface(useColor: 0.25)
                    }
                }
                // The count through the catalog's "%lld times", which carries each language's plural forms
                // (English has none: one is "Once").
                (Text(verbatim: word.transliteration + " · ") + (word.count == 1 ? Text("Once") : Text("\(word.count) times")))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .leftToRightContent()

            Spacer(minLength: 8)

            Text(settings.cleanedQuranArabic(arabic))
                .font(Font.arabic(settings.quranDisplayFontName, size: 26))
                .arabicFontDesign(custom: settings.quranDisplayUsesCustomArabicFace)
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.vertical, 2)
        .environment(\.layoutDirection, .leftToRight)
    }
}
#endif
