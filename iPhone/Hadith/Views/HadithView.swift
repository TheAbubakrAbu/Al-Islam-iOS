import SwiftUI

// The Hadith tab root: summary tiles, Hadith of the Day, bookmarks, favorites, the catalog by group,
// reference lookups, and all-books search. Every collection ships inside the app as a pack on
// demand (any book whose JSON is ever bundled into the app is picked up automatically instead).

#if os(iOS)

struct HadithTrailingToolbar: ViewModifier {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The tab root's grid or list, which a hold on its ⋯ switches; a book's screen follows it and has no switch.
    var hadithGridMode: Binding<Bool> = .constant(true)
    @Binding var showHadithSettings: Bool
    @Environment(\.isSidebarColumn) private var isSidebarColumn
    /// A jump's one-visit list (`HadithView.listForJump`).
    var listForJump: Binding<Bool> = .constant(false)
    /// The tab root's ⋯ More menu items (`HadithView.moreMenuItems`), in both modes since 2026-10-11
    /// (Abu: "for settings and hadith too put it on the left as a menu"); nil on a book's screen, which
    /// has the gear alone. While set, the menu leads and the gear keeps its own slot.
    var moreMenuItems: AnyView? = nil

    func body(content: Content) -> some View {
        if let moreMenuItems {
            content.toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    TabMoreMenu(tint: settings.adhanInk(.words), hold: MenuShortcut(hadithGridMode.wrappedValue && !listForJump.wrappedValue ? String(localized: "Show as List") : String(localized: "Show as Grid")) {
                        Settings.shared.hapticFeedback()
                        withAnimation {
                            if listForJump.wrappedValue { listForJump.wrappedValue = false } else { hadithGridMode.wrappedValue.toggle() }
                        }
                    }) { moreMenuItems }
                }
                ToolbarItem(placement: .navigationBarTrailing) { gearButton }
            }
        } else {
            content.toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { gearButton }
            }
        }
    }

    @ViewBuilder
    private var gearButton: some View {
        // iPad and Mac: the chapter beside this column carries the gear, so the sidebar's own was the
        // same button twice in one row (the Quran tab's rule, `QuranTrailingToolbar`).
        if !isSidebarColumn {
            Button {
                settings.hapticFeedback()
                showHadithSettings = true
            } label: {
                Image(systemName: "gear")
            }
            .accessibilityLabel("Hadith settings")
            .tint(settings.adhanInk(.words))
        }
    }
}

// MARK: - The tab root: collections

/// A book screen as the Hadith tab's stack pushes it, made of values SwiftUI can compare. The tab's
/// own page redraws while a book or a chapter is open (the store publishing a last-read position),
/// and the push closure is a new closure on every pass, so the book screen was never equal to the
/// last one: each pass re-ran its whole body, which builds every chapter row of the book. The
/// closure is left out of the comparison: it only appends to the tab's path, which is the same
/// state whichever pass made it.
private struct StackBook: View, Equatable {
    let book: HadithCatalogBook
    let autoOpenHadithID: Int?
    let onPushChapter: (HadithBookData.Chapter, Int?) -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.book == rhs.book && lhs.autoOpenHadithID == rhs.autoOpenHadithID
    }

    var body: some View {
        HadithBookView(book: book, autoOpenHadithID: autoOpenHadithID, onPushChapter: onPushChapter)
    }
}

struct HadithView: View {
    #if DEBUG
    /// `-launchHadithSettings` presents once per launch (see the hook in the body's onAppear).
    private static var debugSettingsHookScheduled = false
    #endif
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// A phone held in landscape: the grids go four across (`gridColumns`).
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ObservedObject private var store = HadithStore.shared
    /// The favorites and bookmark sections render user marks, which the store only FORWARDS (they
    /// live in HadithUserData, their own publisher) - observing it here is what re-renders them.
    @ObservedObject private var userData = HadithUserData.shared

    @State private var searchText = ""
    /// Bumped to focus the field: the BOOKMARKS header's magnifier (the Quran tab's `searchFocusRequestID`).
    @State private var searchFocusRequestID = 0
    @State private var showHadithSettings = false
    /// Grid tiles are plain Buttons (a NavigationLink cell in a List draws a chevron); tapping one sets
    /// this, and the `onChange` on `content` turns it into a `bookPath` push (iOS 16 is the floor since
    /// 2026-10-09, so the hidden `NavigationLink` that once did the push on iOS 15 is gone).
    @State private var pushedBook: HadithCatalogBook?
    /// Which summary door was tapped (Today / Topics / Encyclopedia / History, the About cards). One
    /// piece of state driving one destination: see `SummaryDoor`.
    @State private var openDoor: SummaryDoor?
    #if os(iOS)
    /// The Islam-tab resource a capsule at the end of the summary's row opened (TabAbout.swift).
    @State private var openResource: TabResource?
    /// The part of the GRADES chart tapped: its book's hadiths of that grade.
    @State private var openGrade: GradeDoor?
    /// How the books are graded, by the grader the reader goes by; counted once the tab has settled, and again
    /// when another grader is chosen (`gradesKey`).
    @State private var shelfGrades: HadithShelfGrades?
    #endif
    /// The wide column on iPad and Mac, as the doors and the search rows of this sidebar open pages in it.
    @State private var detailColumn = DetailColumn()
    #if DEBUG
    /// `-launchHadithEncyclopedia`: the Hadith Encyclopedia pushed on launch, the headless way in.
    @State private var debugOpenEncyclopedia = false
    @State private var debugOpenTopics = false
    @State private var debugOpenHistory = false
    #endif

    /// Collapse state for the favorites/bookmarks sections, same as the Quran tab's.
    @AppStorage("showHadithFavoriteBooks") private var showFavoriteBooks = true
    @AppStorage("showHadithBookmarks") private var showHadithBookmarks = true
    /// The Hadith tab's OWN grid/list choice - deliberately decoupled from the app-wide `gridMode`
    /// switch, so flipping the hadith catalog doesn't flip the Quran, 99 Names, and Islam grids too.
    /// Grid by default, like every other catalog (Abu, 2026-09-18).
    @AppStorage("hadithGridMode") private var hadithGridMode = true
    /// Scroll To Book from the grid shows the list for that one visit (a grid tile has no scroll
    /// target), and never writes the stored choice, which until 2026-10-10 it switched off for good.
    @State private var listForJump = false
    private var showsGrid: Bool { hadithGridMode && !listForJump }
    /// "Scroll to book" from a search result: clears the search and lands the catalog on this book.
    @State private var pendingScrollToBookSlug: String? = nil
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// True while the bottom search field has the keyboard - the recent-searches chips only show then.
    @State private var isHadithSearchFocused = false
    /// The filter row was touched with the field empty: kept on screen though the touch drops the
    /// keyboard (`holdsSearchFilterRow`), until the field is focused again.
    @State private var searchFilterRowHeld = false
    /// The last query written to the search history, so editing keystrokes don't rewrite it repeatedly.
    @State private var lastSavedSearchQuery = ""

    // All-books search - automatic, the Quran search's way: books, then chapters (page of 5),
    // then hadiths (page of 5), each with Load More.
    private struct GlobalChapterHit: Identifiable {
        let book: HadithCatalogBook
        let data: HadithBookData
        let chapter: HadithBookData.Chapter
        var id: String { "\(book.slug)-\(chapter.id)" }
    }
    private struct GlobalHadithHit: Identifiable {
        let book: HadithCatalogBook
        let data: HadithBookData
        let hadith: HadithBookData.Hadith
        var id: String { "\(book.slug)-\(hadith.id)" }
    }
    @State private var globalChapterResults: [GlobalChapterHit] = []
    @State private var globalHadithResults: [GlobalHadithHit] = []
    /// The ranked lane (`HadithRankedSearch`): every book scored word by word - stems, spelling
    /// variants, typo correction, chapter titles weighted over narration text - best first. Lands after
    /// the exact sweep's first page, on the same settled query.
    @State private var globalRankedHits: [GlobalHadithHit] = []
    @State private var globalRankedTotal = 0
    /// The query the ranked lane last answered under these filters, "" while it has not: a Load More
    /// tapped before it lands runs it, having cut off the pass that was going to.
    @State private var globalRankedRanFor = ""
    @State private var globalRankedRelaxed = false
    @State private var globalRankedCorrections: [HadithRankedSearch.Correction] = []
    @State private var globalRankedHighlight = ""
    @State private var globalRankedLimit = 6
    private static let rankedHadithCap = 40
    /// How many ranked rows the engine keeps: the forty-row cap until Search All Matches lifts it to
    /// everything (Int.max, clamped to the shelf in `runGlobalSearch`).
    @State private var rankedHadithLimit = HadithView.rankedHadithCap
    /// True from the Best Match Search All tap until the uncapped ranking lands.
    @State private var isGlobalRankingAll = false
    /// More ranked rows may exist than were kept: the engine stopped at its cap, and under a grading
    /// or a Match rule the rows it dropped were never tested, so `globalRankedTotal` is then a floor.
    @State private var globalRankedHasMore = false
    /// How many ranked rows, from the top, match better than the weakest row of the book-ordered list
    /// (`ShelfHit.lead`): the TOP HADITH RESULTS show only these.
    @State private var globalRankedLead = 0
    /// A ranked row's List identity, distinct from the same hadith's row in the book-ordered list.
    private struct RankedHadithRow: Identifiable {
        let hit: GlobalHadithHit
        var id: String { "ranked-" + hit.id }
    }
    // Bare-number search ("10"): chapter N + hadith N across every book (distinct from the
    // "bukhari 10" reference card, which resolves one exact hadith). Reuses the chapter/hadith hit shapes.
    @State private var globalNumberChapters: [GlobalChapterHit] = []
    @State private var globalNumberHadiths: [GlobalHadithHit] = []
    @State private var numberSearchRanFor: Int? = nil
    @State private var isNumberSearching = false
    @State private var globalNumberTask: Task<Void, Never>?
    @State private var globalHasMoreChapters = false
    @State private var globalHasMoreHadiths = false
    @State private var globalChapterLimit = 5
    @State private var globalHadithLimit = 5
    /// EVERY matching chapter for the settled query - chapter names ride in the packs' eager
    /// sections, so all ~1,700 of them are compared in microseconds and Load More is a prefix.
    @State private var globalAllChapterHits: [GlobalChapterHit] = []
    /// Where the hadith sweep stopped: the (catalog index, row) the next Load More resumes from.
    /// It used to restart from book 1 and re-scan everything already shown.
    @State private var globalHadithCursor: (book: Int, row: Int)? = nil
    @State private var isGlobalSearching = false
    /// The button row's filters (HadithSearchFilters.swift): books, gradings, word mode, order, sections.
    @State private var searchFilters = HadithSearchFilters.restored()
    /// The bookmarks the filters keep, by book (`keepBookmarks`). Nil while nothing narrows them.
    @State private var keptBookmarks: [String: Set<Int>]?
    @State private var showSearchFilterSheet = false
    @State private var globalSearchRanFor = ""
    @State private var globalSearchTask: Task<Void, Never>?

    // The tab-wide AI matches: ONE combined corpus over EVERY book (built once and persisted, and
    // the shelf can no longer change under it) - so "controlling anger" searches all
    // hadiths at once, which is what a tab-level search means 9 times out of 10.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var globalAIResults: [GlobalHadithHit] = []

    // Ask AI: the on-device chat (`AskAIChatView`), opened from the ASK AI row above the results with
    // the typed query as its first question - the Quran tab's rule. Exists only on Apple Intelligence
    // devices (`OnDeviceAsk.isAvailable`).
    @State private var showAskAI = false
    /// The help card folded to its title + recent chips (persists; the -/+ on the card).
    @AppStorage("hadithSearchHelpCollapsed") private var hadithSearchHelpCollapsed = false
    /// The folded help put away for good by its trash; the recent searches stay. Hadith Settings
    /// brings it back (the Quran tab's `quranSearchHelpRemoved`, for hadith).
    @AppStorage("hadithSearchHelpRemoved") private var hadithSearchHelpRemoved = false
    /// The trash's confirmation, hung on the list: the card exists only while the field is focused.
    @State private var confirmingSearchHelpRemoval = false
    /// The AI-vs-keyword segmented switch, shown only when BOTH result kinds exist (the Quran search's
    /// `showKeywordResults`). Reset to the AI list on every new query.
    @State private var showHadithKeywordResults = HadithView.opensOnKeywordResults
    /// Which list a new query opens on: the keyword lists unless the reader chose AI first
    /// (`SearchFilterBar.opensOnKeywordResults`). "-hadithKeywordResults" and "-hadithAIResults"
    /// (DEBUG) force one or the other, because a screenshot cannot tap the switch. Re-read on each
    /// typed query: "-hadithSearch" seeds the text a beat after launch, and that seeding is itself a
    /// new query.
    static var opensOnKeywordResults: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-hadithKeywordResults") { return true }
        if ProcessInfo.processInfo.arguments.contains("-hadithAIResults") { return false }
        #endif
        return SearchFilterBar.opensOnKeywordResults
    }
    @State private var globalAITask: Task<Void, Never>?
    /// True while the slow path (reading every book to gather texts) runs, pre-embedding.
    @State private var isGatheringAllBooks = false

    private var allBooksCorpusID: String { HadithSemanticCorpus.id }

    /// Load-or-build the all-books corpus (`HadithSemanticCorpus`, shared with the Ask AI chat). The
    /// disk hit is instant; the cold build reads each book once (off the visible path) and then
    /// embeds a SHARED vocabulary - the books overlap heavily in words, so all-of-them costs little
    /// more than Bukhari alone.
    private func prepareAllBooksCorpus() {
        guard SemanticSearchEngine.isSupported,
              !semanticEngine.isReady(allBooksCorpusID),
              !semanticEngine.isBuilding(allBooksCorpusID),
              !isGatheringAllBooks,
              // The Ask AI chat may own the gather: never re-enter while it runs (a prepare that
              // returns at once would otherwise re-run the search, which re-calls this, forever).
              !HadithSemanticCorpus.isGathering else { return }
        isGatheringAllBooks = true
        Task {
            await HadithSemanticCorpus.prepare(engine: semanticEngine, store: store)
            isGatheringAllBooks = false
            // Re-run only when a corpus actually landed (the disk load); a build started here
            // finishes through `.onChange(of: semanticEngine.readyCorpora)`.
            if semanticEngine.isReady(allBooksCorpusID) { runGlobalAISearch(query: searchText) }
        }
    }

    private func runGlobalAISearch(query: String) {
        globalAITask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filters = searchFilters
        guard SemanticSearchEngine.isSupported, filters.shows(.ai), trimmed.count >= 3, !trimmed.containsArabicScript,
              HadithReferenceParser.parse(trimmed) == nil else {
            if !globalAIResults.isEmpty { globalAIResults = [] }
            return
        }
        prepareAllBooksCorpus()
        // The engine ranks the whole shelf; books and gradings cut what comes back, so ask for more.
        let narrowed = !filters.books.isEmpty || filters.narrowsRows

        globalAITask = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }

            let results = await semanticEngine.search(corpusID: allBooksCorpusID, query: trimmed, limit: narrowed ? 120 : 10)
            guard !Task.isCancelled else { return }
            guard let keys = semanticEngine.corpus(allBooksCorpusID)?.itemKeys else {
                if !globalAIResults.isEmpty {
                    await MainActor.run { globalAIResults = [] }
                }
                return
            }

            var hits: [GlobalHadithHit] = []
            for result in results {
                guard keys.indices.contains(result.index) else { continue }
                let parts = keys[result.index].split(separator: "|")
                guard parts.count >= 2, let idInBook = Int(parts[1]),
                      let book = HadithCatalogBook.bySlug[String(parts[0])], filters.includes(book),
                      let data = store.book(book),
                      // By its number first (2026-12-26): a walk over the book, up to 27,529 rows, for each match.
                      let hadith = data.hadith(numbered: idInBook) else { continue }
                hits.append(GlobalHadithHit(book: book, data: data, hadith: hadith))
                if Task.isCancelled { return }
            }

            // The grading reads each row's text block, so it is asked off the main actor.
            let candidates = hits
            let top: [GlobalHadithHit] = !filters.narrowsRows ? Array(candidates.prefix(10)) : await Task.detached(priority: .userInitiated) {
                Array(candidates.filter { hit in
                    hit.hadith.row < 0 || (filters.narrowingTest(for: hit.book, data: hit.data)?(hit.hadith.row) ?? true)
                }.prefix(10))
            }.value
            // The rows' text blocks, inflated off the main actor before they show (the ranked and
            // sweep rows are warmed the same way; these decoded theirs in their bodies on main).
            await withTaskGroup(of: Void.self) { group in
                for hit in top where hit.hadith.row >= 0 {
                    let data = hit.data
                    let row = hit.hadith.row
                    group.addTask(priority: .userInitiated) { data.prewarmText(rows: row..<(row + 1)) }
                }
            }
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines), filters == searchFilters else { return }
                // Plain apply: an animated section insert racing the keyword sweep's own apply is the
                // collection-view assertion crash the Quran search hit.
                globalAIResults = top
            }
        }
    }

    /// Today's hadith lives in the STORE, resolved at app launch - the tab
    /// renders it instantly. Nil while the tile is hidden for today or turned off (the Ayah of the
    /// Day card's "Hide for Today" / "Remove", 2026-09-21).
    private var dailyHadith: HadithStore.DailyPick? {
        guard settings.showHadithOfTheDay, !settings.isHadithOfTheDayHiddenToday else { return nil }
        return store.daily
    }
    /// Remove on the Hadith of the Day asks first, like the ayah card's.
    @State private var confirmDeleteDailyForever = false
    /// A hidden push target (shuffled bookmark, summary tiles) - HadithReferenceView by slug+number.
    @State private var pushedReference: HadithBookmark? = nil

    private func matches(_ book: HadithCatalogBook) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        if book.englishTitle.foldedForLatinSearch.containsAny(of: LatinSpelling.alternatives(of: query)) ||
            book.arabicTitle.localizedCaseInsensitiveContains(query) {
            return true
        }
        // The cleaned QUERY is identical for all 17 books - normalize it once per filter pass, not per book.
        let cleanedQuery = Self.cleanedQueryCache.query == query
            ? Self.cleanedQueryCache.cleaned
            : {
                let cleaned = settings.cleanSearch(query, whitespace: true)
                Self.cleanedQueryCache = (query, cleaned)
                return cleaned
            }()
        if settings.cleanSearch(book.arabicTitle, whitespace: true).localizedCaseInsensitiveContains(cleanedQuery) {
            return true
        }
        // The reference parser's name resolution as a last resort, so a misspelled book name
        // ("Tirmidi", "Bokhari") still surfaces its book - same aliases, prefixes, and
        // one-edit tolerance the "tirmidi 2950" reference path uses. Resolved once per query.
        let resolvedSlug = Self.resolvedBookCache.query == query
            ? Self.resolvedBookCache.slug
            : {
                let slug = HadithReferenceParser.book(named: query)?.slug
                Self.resolvedBookCache = (query, slug)
                return slug
            }()
        return resolvedSlug == book.slug
    }

    private static var cleanedQueryCache: (query: String, cleaned: String) = ("", "")
    private static var resolvedBookCache: (query: String, slug: String?) = ("", nil)

    private func filteredBooks(in group: HadithCatalogBook.Group) -> [HadithCatalogBook] {
        HadithCatalogBook.books(in: group).filter(matches)
    }

    private var filteredFavorites: [HadithCatalogBook] {
        HadithCatalogBook.all.filter { store.isFavorite($0.slug) && matches($0) }
    }

    private var referenceResult: HadithReferenceParser.Reference? {
        HadithReferenceParser.parse(searchText)
    }

    /// A kind of hadith named alone ("mutawaatir", "mawqoof", "aahaad", "متواتر", "agreed upon",
    /// "qudsi"): a door to every hadith of it, as "page 5" goes to a page in the Quran search (Abu,
    /// 2026-11-29).
    private var classQuery: HadithClass? {
        HadithClass.parse(searchText)
    }

    private func classSection(_ kind: HadithClass) -> some View {
        // The search's header grammar (Abu, 2026-12-13: Quran and Hadith alike): the magnifier GO TO
        // PAGE wears, before the title, as ASK AI draws its sparkles. No count: how many hadiths a
        // kind holds is counted on its own page, and the row below already wears the kind's glyph.
        Section(header: SectionIconHeader(String(localized: "HADITHS OF THIS KIND"), icon: "magnifyingglass")) {
            ColumnLink {
                HadithClassView(kind: kind)
            } label: {
                SettingsRowLabel(title: kind.everyTitle,
                                 systemImage: kind.systemImage,
                                 subtitle: kind.definition, subtitleLineLimit: 3)
            }
        }
    }

    /// A bare-citation query ("10", or "8a" with sunnah.com's variant letter) - drives the
    /// reference-number sweep (chapter N + hadith cited N across every book). Distinct from
    /// `referenceResult` ("bukhari 10"), which names a book and resolves one exact hadith.
    private var citationQuery: (base: Int, suffix: String?)? {
        HadithBookData.citationNumber(inQuery: searchText)
    }

    /// The base number of `citationQuery` - what the section headers and staleness guards key on.
    private var numberQuery: Int? { citationQuery?.base }

    /// The Quran tab's columns (`tabGridColumnCount`): four in landscape, one at the accessibility sizes.
    private var gridColumns: [GridItem] {
        let count = tabGridColumnCount(accessibilitySize: dynamicTypeSize.isAccessibilitySize,
                                       compactHeight: verticalSizeClass == .compact)
        return Array(repeating: GridItem(.flexible(), spacing: 10), count: count)
    }

    /// Heap-box a section subtree - QuranView's stack-overflow fix, applied here preemptively: the
    /// body's one List expression otherwise materializes every section's whole generic view value on a
    /// single stack frame, and this tab builds under the launch cover too.
    private func boxed<V: View>(_ view: V) -> AnyView { AnyView(view) }

    /// The Quran tab's Quick Search Help, for hadith - shown while the search field is focused and
    /// empty. Deliberately terse.
    @ViewBuilder
    private var searchHelpOverlay: some View {
        // With the help removed the card is only the recent searches. With none, no card.
        if isHadithSearchFocused, searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !hadithSearchHelpRemoved || !settings.hadithSearchHistory.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                // The Quran card's grammar: the help folds behind a -/+, the recent chips stay at
                // the bottom, nearest the field. Folded, a trash removes the help for good.
                if !hadithSearchHelpRemoved {
                HStack(spacing: 8) {
                    Text("Quick Search Help")
                        .font(.subheadline.bold())
                        .foregroundStyle(settings.accentColor.color)

                    Spacer(minLength: 0)

                    if hadithSearchHelpCollapsed {
                        Button {
                            settings.hapticFeedback()
                            confirmingSearchHelpRemoval = true
                        } label: {
                            Image(systemName: "trash")
                                .font(.subheadline)
                                .foregroundStyle(settings.accentColor.color)
                                .contentShape(Rectangle().inset(by: -8))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove search help")
                    }

                    Button {
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { hadithSearchHelpCollapsed.toggle() }
                    } label: {
                        Image(systemName: hadithSearchHelpCollapsed ? "plus.circle" : "minus.circle")
                            .font(.subheadline)
                            .foregroundStyle(settings.accentColor.color)
                            .contentShape(Rectangle().inset(by: -8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(hadithSearchHelpCollapsed ? "Show search help" : "Hide search help")
                }

                if !hadithSearchHelpCollapsed {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("• Books, chapters or hadith text, in English or Arabic")
                        Text(String(localized: "• A reference: 'bukhari 5103' or 'muslim 3:12'").localizedDigits)
                        Text("• By meaning: 'controlling anger', or ask a question")
                        Text("• Commas between terms find the hadiths with all of them: 'buraq, gabriel'")
                        Text("• The buttons above narrow it by book and grade")
                    }
                    .font(.caption)
                    .foregroundStyle(.primary)
                }
                }

                HadithRecentSearches(searchText: $searchText)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .conditionalGlassEffect(rectangle: true)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    var body: some View {
        #if DEBUG
        let _ = LaunchClock.markOnce("hadith root: first body")
        #endif
        let _ = RenderCounter.hit("HadithView")
        let _ = ChangePrinter.hit(Self.self)
        navigationContainer
            // The window crossed the compact/regular boundary (iPad Split View drag, Slide Over, Stage
            // Manager) and the container swapped between the split view and the stack. Carry the open
            // book across the swap instead of dropping the reader back on the catalog.
            // Only for a boundary crossing the USER made - backgrounding the app makes iOS flip the
            // window compact and back for its app-switcher snapshots, and this migration empties
            // `bookPath` on the way out, so a round trip closed the open book. See
            // `ColumnLayoutMigration`.
            .columnLayoutMigration(columns: usesColumnNavigation) { columns in
                guard #available(iOS 16.0, *) else { return }
                if columns {
                    // A door the stack had pushed opens in the wide column.
                    if let door = openDoor {
                        openDoor = nil
                        detailColumn.open { summaryDoorDestination(door) }
                    } else if let resource = openResource {
                        openResource = nil
                        detailColumn.open { TabResourceScreen(resource: resource) }
                    } else if let grade = openGrade {
                        openGrade = nil
                        detailColumn.open { HadithGradeListView(book: grade.book, category: grade.category) }
                    }
                    // Stack → columns: a book still pending in the request state becomes the content
                    // column's path. (The interceptors on `content` only fire on assignment, and these
                    // were set BEFORE the flip, so they must be converted here.)
                    if let book = pushedBook {
                        pushedBook = nil
                        bookPath = [.book(slug: book.slug, autoOpenHadithID: nil)]
                    } else if let reference = pushedReference {
                        pushedReference = nil
                        bookPath = [.book(slug: reference.slug, autoOpenHadithID: reference.idInBook)]
                    } else if case .chapter(let slug, _, _) = bookPath.last {
                        // The chapter open in the stack is the reading column's now, and its book the
                        // sidebar's: a chapter left on this path was read in the sidebar.
                        bookPath = [.book(slug: slug, autoOpenHadithID: nil)]
                        if let place = ChapterVisibilityModel.openPlace, place.slug == slug {
                            HadithColumnSelection.shared.open(slug: slug, chapterID: place.chapterID, hadithID: place.hadithID)
                            return
                        }
                    } else if case .book(let slug, .some) = bookPath.last {
                        // A book a bookmark or a link opened still names that hadith on the path. The
                        // book's screen is built afresh for the columns, and went to it again, over the
                        // chapter read since (2026-12-26).
                        bookPath = [.book(slug: slug, autoOpenHadithID: nil)]
                    }
                    // The last place read, not the chapter the column held before the window was narrow.
                    HadithColumnSelection.shared.openLastRead()
                } else if detailColumn.page != nil {
                    // A page open over the reader stays, pushed by the stack's own `detailPages`.
                    bookPath.removeAll()
                } else if let slug = bookPath.last?.slug ?? HadithColumnSelection.shared.readingSlug {
                    // Columns → stack: reopen the book through the request state, which the
                    // interceptors below turn into the stack's path. It opens at the spot the reading
                    // column was on when the store has one (the reader keeps last-read fresh), else at
                    // its chapter list.
                    // Delayed like every other programmatic push here: a push issued during the
                    // container swap lands on the container that is going away.
                    bookPath.removeAll()
                    let place = ChapterVisibilityModel.openPlace.flatMap { $0.slug == slug ? $0.hadithID : nil }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        guard !usesColumnNavigation else { return }
                        if let hadithID = place ?? store.lastRead(for: slug)?.idInBook {
                            pushedReference = HadithBookmark(
                                slug: slug,
                                idInBook: hadithID,
                                reference: "",
                                preview: ""
                            )
                        } else {
                            pushedBook = HadithCatalogBook.bySlug[slug]
                        }
                    }
                }
            }
    }

    /// iPad/Mac read the tab as TWO columns, the Quran tab's shape exactly: the catalog (and, once a book
    /// is open, its chapter list) on the left, the chapter being read on the right. It has to live HERE,
    /// at the tab root, rather than inside the book screen: only a real `NavigationSplitView` composes
    /// both columns' toolbars into the one bar row beside the tab bar - a split improvised further down
    /// leaves the reader's title squeezed into a second row under it.
    private var usesColumnNavigation: Bool {
        guard #available(iOS 16.0, *) else { return false }
        guard horizontalSizeClass == .regular else { return false }
        return UIDevice.current.userInterfaceIdiom == .pad || UIDevice.current.userInterfaceIdiom == .mac
    }

    /// One pushable screen, as a value a `NavigationStack` path can carry - by VALUE, not destination.
    /// In column mode because a legacy `NavigationLink(destination:)` inside a split view's first column
    /// is defined to open in the DETAIL column; in iPhone stack mode (iOS 16+) because path state is what
    /// finally killed the deep-link pop: a hidden `NavigationLink(isActive:)` could be handed a spurious
    /// `false` whenever a store publish re-rendered its host mid-push (the Last Read record, a corpus
    /// build), unwinding the just-opened chapter - no debounce or anchoring choice ever fully stopped it.
    enum BookRoute: Hashable {
        case book(slug: String, autoOpenHadithID: Int?)
        /// Books → Chapters → Hadiths, as path elements: the chapter rides ON TOP of its book's route,
        /// so backing out of a deep-linked hadith still lands on the chapter list, never skipping it.
        case chapter(slug: String, chapterId: Int, scrollToHadithId: Int?)

        var slug: String {
            switch self {
            case .book(let slug, _), .chapter(let slug, _, _): return slug
            }
        }
    }

    @State private var bookPath: [BookRoute] = []

    /// Shared by both iOS 16 containers. `columns` decides the environment flag and whether the book
    /// screen pushes chapters through the path (stack) or swaps the detail column (split).
    @available(iOS 16.0, *)
    @ViewBuilder
    private func routeDestination(_ route: BookRoute, columns: Bool) -> some View {
        switch route {
        case .book(let slug, let autoOpenHadithID):
            if let book = HadithCatalogBook.bySlug[slug] {
                // Set ON the destination: a `navigationDestination` builds its content in its own
                // environment, so a value applied to the stack above never reaches it - the book
                // screen would silently fall back to pushing.
                if columns {
                    // Two columns: the book swaps the detail column itself, so it pushes nothing here.
                    // Its identity is the route: with a book already open, one taking its place on the
                    // path was handed that book's state, its one landing already made (2026-12-25).
                    HadithBookView(book: book, autoOpenHadithID: autoOpenHadithID)
                        .id(route)
                        .environment(\.hadithUsesColumnNavigation, true)
                        .environment(\.detailColumn, detailColumn)
                        .sidebarColumnContent()
                } else {
                    // The stack: this tab's own passes (the store publishing a last-read position,
                    // a search stage landing) stop at a value SwiftUI can compare (`StackBook`).
                    StackBook(book: book, autoOpenHadithID: autoOpenHadithID) { chapter, scrollTo in
                        bookPath.append(.chapter(slug: slug, chapterId: chapter.id, scrollToHadithId: scrollTo))
                    }
                    .equatable()
                    .id(route)
                    .environment(\.hadithUsesColumnNavigation, false)
                }
            }
        case .chapter(let slug, let chapterId, let scrollToHadithId):
            if let book = HadithCatalogBook.bySlug[slug],
               let data = store.book(book),
               let chapter = data.chapters.first(where: { $0.id == chapterId }) {
                HadithChapterDestination(book: book, bookData: data, chapter: chapter, scrollToHadithId: scrollToHadithId)
                    .equatable()
            }
        }
    }

    @ViewBuilder
    private var navigationContainer: some View {
        if #available(iOS 16.0, *), usesColumnNavigation {
            NavigationSplitView {
                // The content column keeps its own stack: opening a book pushes its chapters HERE,
                // replacing the catalog, while the reader stays put on the right.
                NavigationStack(path: $bookPath) {
                    content
                        .environment(\.detailColumn, detailColumn)
                        .navigationDestination(for: BookRoute.self) { route in
                            routeDestination(route, columns: true)
                        }
                }
                .splitSidebarColumn()
            } detail: {
                // Built when the tab is first opened, not behind the launch cover (`DetailColumnGate`).
                DeferredDetailColumn(gate: .hadith) {
                    HadithDetailColumn(column: detailColumn)
                }
            }
            .splitViewFillsWindow()
        } else if #available(iOS 16.0, *) {
            // iPhone: a real NavigationStack, not NavigationView - programmatic pushes live in
            // `bookPath`, which a mid-push re-render cannot spuriously unwind.
            NavigationStack(path: $bookPath) {
                content
                    .navigationDestination(for: BookRoute.self) { route in
                        LazyDestination { routeDestination(route, columns: false) }
                    }
                    // A window made narrow over an open page pushes that page here.
                    .detailPagesInStack(detailColumn)
            }
        } else {
            NavigationView {
                content
            }
            .navigationViewStyle(.stack)
        }
    }

    /// One catalog row's link into a book: by value in the content column, a plain push otherwise.
    @ViewBuilder
    private func bookLink<Label: View>(
        _ book: HadithCatalogBook,
        @ViewBuilder label: () -> Label
    ) -> some View {
        if #available(iOS 16.0, *) {
            // Value link in BOTH iOS 16 containers - the stack branch is a NavigationStack now, and
            // value pushes are what route every book open through `routeDestination` (which is also
            // where the stack-mode chapter-push closure gets attached).
            NavigationLink(value: BookRoute.book(slug: book.slug, autoOpenHadithID: nil)) {
                label()
            }
        } else {
            NavigationLink {
                LazyDestination {
                    HadithBookView(book: book)
                }
            } label: {
                label()
            }
        }
    }

    private var content: some View {
        RenderCounter.hit("HadithView.content")
        return ScrollViewReader { scrollProxy in
            List {
                Group {
                    // Every big subtree heap-boxed - the one-expression List otherwise materializes all
                    // of them on a single stack frame, which is exactly what overflowed the device main
                    // thread's 1MB stack in QuranView (the simulator's 8MB stack hid it). See `boxed`.
                    if !isSearching {
                        // Summary tiles are the only form now (the old full-row sections went with the
                        // removed Summary Mode setting). The doors (History, Topics, the Encyclopedia)
                        // are capsules at the foot of the section (Abu, 2026-11-24; items of the ⋯ menu
                        // from 2026-10-11 until then). Its arrow folds it, doors and all, and its trash
                        // puts it away (TabSections.swift); with no section on screen the capsules keep
                        // the top of the tab on their own.
                        if summaryShown {
                            boxed(summaryTilesSection)
                        } else {
                            boxed(Section { TabCapsuleRow(tab: .hadith, doors: summaryDoorCapsules, openResource: raiseResource, openAbout: openAbout) })
                        }
                    }

                    if let reference = referenceResult {
                        boxed(referenceSection(reference))
                    }

                    if let kind = classQuery {
                        boxed(classSection(kind))
                    }

                    if !searchText.isEmpty {
                        // Terms between commas, above everything they decided (`SearchTags`).
                        boxed(SearchTermsSection(searchText: $searchText))

                        // Ask AI before every result, the Quran search's place for it (2026-12-13; it
                        // sat under MATCHING BOOKS until then).
                        boxed(askAISection)

                        // The Quran search's order: matching books first, then chapters, then hadiths.
                        let results = SearchRank.sorted(HadithCatalogBook.all.filter(matches), by: searchText) {
                            [$0.englishTitle, $0.arabicTitle]
                        }
                        if !results.isEmpty {
                            boxed(bookSection(title: String(localized: "MATCHING BOOKS"), books: results, icon: "magnifyingglass", shuffle: false))
                        } else if referenceResult == nil, numberQuery == nil, classQuery == nil,
                                  globalChapterResults.isEmpty, globalHadithResults.isEmpty,
                                  globalRankedHits.isEmpty, globalAIResults.isEmpty {
                            // Said only while NOTHING else answered: over a page of matching hadiths
                            // the empty block was the first thing on screen and pushed them down.
                            // A bare number never matches a book title - the numbered chapter/hadith
                            // sections below are the answer, so skip the "no books" noise for it.
                            boxed(
                                Section(header: SectionPillHeader(title: String(localized: "MATCHING BOOKS"), count: 0, icon: "magnifyingglass", countText: SearchResultCount.text(0, .book))) {
                                    EmptyStateView("No books match your search.", symbol: "magnifyingglass")
                                }
                            )
                        }
                    }

                    boxed(globalNumberSection)

                    // The Bookmarks button: the bookmarks themselves, matched by reference or note (the
                    // text matches come below, from the lanes held to the same bookmarks).
                    if searchFilters.bookmarked != nil {
                        boxed(bookmarkSearchSection)
                    }

                    boxed(globalSearchSection)

                    if !store.bookmarks.isEmpty && !isSearching {
                        boxed(bookmarksSection)
                    }

                    if !isSearching {
                        let favorites = filteredFavorites
                        if !favorites.isEmpty {
                            boxed(bookSection(
                                title: String(localized: "FAVORITES"),
                                books: favorites,
                                icon: "star.fill",
                                accentTitle: true,
                                isExpanded: $showFavoriteBooks,
                                saved: .books
                            ))
                        }

                        let lastGroup = HadithCatalogBook.Group.allCases.last { !filteredBooks(in: $0).isEmpty }
                        ForEach(HadithCatalogBook.Group.allCases, id: \.self) { group in
                            let books = filteredBooks(in: group)
                            if !books.isEmpty {
                                boxed(bookSection(title: group.rawValue.localizedDisplay, books: books, icon: group.systemImage,
                                                  plainHeader: true, footer: group == lastGroup ? shelfTotalLine : nil))
                            }
                        }

                        if settings.showsTabSection(.hadithGrades) {
                            boxed(gradesSection)
                        }

                        if settings.showsTabSection(.hadithShelf) {
                            boxed(shelfSection)
                        }
                    }

                    // NARRATORS and ABOUT HADITH & THE SUNNAH sat here until 2026-12-01; each is a
                    // capsule under the summary now, opening a page of its own (Abu: "Add an about
                    // button ... rather than having the what is about stuff at the bottom and it opens
                    // a page showing it all. And do the same thing for narrators").
                }
                .themedListRowBackground()
            }
            // Column mode: the reading (detail) column shows its own Now Playing bar - suppress the
            // catalog's copy or recitation puts one identical bar in EACH column (the Quran tab's rule).
            .applyConditionalListStyle(disableNowPlayingInset: usesColumnNavigation)
            // The ONE destination the three summary doors share. On the List, not on the row: a lazy
            // row's own destination never fires (see `PushDestination`).
            .pushDestination(isPresented: Binding(
                get: { openDoor != nil },
                set: { if !$0 { openDoor = nil } }
            )) {
                summaryDoorDestination(openDoor)
            }
            #if os(iOS)
            // The row's Hadith Resources capsule (its page lists the related resources), on the same List.
            .pushDestination(item: $openResource) { TabResourceScreen(resource: $0) }
            #endif
            .pushDestination(item: $openGrade) { HadithGradeListView(book: $0.book, category: $0.category) }
            .compactListSectionSpacing()
            // The grid/list flip animates the whole catalog, same as the Quran tab.
            .animation(.easeInOut, value: showsGrid)
            #if DEBUG
            .debugPushDestination(isPresented: $debugOpenEncyclopedia) { HadithTopicsHubView(family: .encyclopedia) }
            .debugPushDestination(isPresented: $debugOpenTopics) { HadithTopicsHubView() }
            .debugPushDestination(isPresented: $debugOpenHistory) { HadithHistoryView() }
            #endif
            // A recent search tapped in History (a pushed screen, which pops itself): the term goes
            // into the field once the pop has landed, the way the Quran tab's history chips search.
            .onReceive(HadithSearchHandoff.shared.$pendingTerm) { term in
                guard let term else { return }
                // Cleared a turn later: a clear made inside the delivery is written over by the value itself, and
                // the term typed itself in again when an iPad window changed width (2026-12-26).
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    if HadithSearchHandoff.shared.pendingTerm == term { HadithSearchHandoff.shared.pendingTerm = nil }
                    searchText = term
                }
            }
            // Every caller in the tab sets one of these two request vars; here they become `bookPath`
            // values, which both containers navigate by (a legacy `destination` link inside a split
            // view would open in the DETAIL column, the reader's place). Intercepting them keeps every
            // caller unchanged.
            .onChange(of: pushedBook) { book in
                guard #available(iOS 16.0, *), let book else { return }
                pushedBook = nil
                // Both containers navigate by path.
                bookPath = [.book(slug: book.slug, autoOpenHadithID: nil)]
            }
            // A study sheet's "Open in Book" (HadithResolvedList.swift): the narration opened in its
            // chapter through the door the bookmarks use, once the tab switch (and the sheet's
            // dismissal, which the sheet itself waits out) has settled; then the request is cleared
            // so it never replays.
            .onReceive(AppNavigation.shared.$pendingHadith) { target in
                guard let target else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + LinkLanding.settle) {
                    AppNavigation.shared.pendingHadith = nil
                    let reference = HadithBookmark(slug: target.slug, idInBook: target.idInBook, reference: "", preview: "")
                    if #available(iOS 16.0, *), !usesColumnNavigation, !bookPath.isEmpty {
                        // The sheet was opened from inside a book: a book route swapped in place keeps
                        // the book screen's state, so its one-shot auto-open never re-fires (nor would
                        // a chapter route swapped under the reader's own state). Back to the shelf
                        // first, then the fresh push, delayed like every programmatic push here.
                        bookPath.removeAll()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { pushedReference = reference }
                    } else {
                        pushedReference = reference
                    }
                }
            }
            // A shared link to a book itself (AppLink.swift): its chapter list, replacing whatever
            // the tab had open, after the same settle as the narration door above.
            .onReceive(AppNavigation.shared.$pendingHadithBook) { slug in
                guard let slug else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + LinkLanding.settle) {
                    AppNavigation.shared.pendingHadithBook = nil
                    guard #available(iOS 16.0, *) else { return }
                    bookPath = [.book(slug: slug, autoOpenHadithID: nil)]
                }
            }
            .onChange(of: pushedReference) { reference in
                guard #available(iOS 16.0, *), let reference else { return }
                pushedReference = nil
                guard usesColumnNavigation else {
                    // iPhone stack: the book route carries the target; the book screen resolves the
                    // chapter and APPENDS it to this same path (see `routeDestination`), so the stack
                    // is Books → Chapters → Hadiths and back never skips the chapter list.
                    bookPath = [.book(slug: reference.slug, autoOpenHadithID: reference.idInBook)]
                    return
                }
                // Re-tapping a reference into the book whose chapters are ALREADY open: assigning the
                // identical path is a structural no-op (the book screen's one-shot auto-open never
                // re-fires), which used to read as a dead tap. Point the reading column at the hadith
                // directly instead - identical-target re-taps still land via the selection's refresh
                // token (rebuild + re-scroll).
                if bookPath.last?.slug == reference.slug,
                   let book = HadithCatalogBook.bySlug[reference.slug],
                   let data = store.book(book),
                   let hadith = data.hadiths.first(where: { $0.idInBook == reference.idInBook }),
                   let chapter = data.chapters.first(where: { $0.id == hadith.chapterId }) {
                    HadithColumnSelection.shared.select(
                        book: book,
                        bookData: data,
                        chapter: chapter,
                        scrollToHadithId: reference.idInBook,
                        userInitiated: true
                    )
                    return
                }
                bookPath = [.book(slug: reference.slug, autoOpenHadithID: reference.idInBook)]
            }
            // Apple Music-style: the bottom search bar minimizes while scrolling down. On the List
            // itself, BEFORE the help overlay and the filter row join the tree: `onScrollGeometryChange`
            // watches every scroll view under it, and with the filter buttons (a horizontal ScrollView)
            // mounted for a search it logged "Multiple scroll views were found. Picking the first one"
            // on every scroll (the stress walk, 2026-10-13) and could end up watching the chips.
            .collapseBarsOnScroll($barsCollapsed)
            // The search help floats over the list top while the field is focused and empty.
            .overlay(alignment: .top) {
                searchHelpOverlay
                    .animation(.easeInOut, value: isHadithSearchFocused)
            }
            .questionDialog("Remove Quick Search Help?", isPresented: $confirmingSearchHelpRemoval,
                                titleVisibility: .visible) {
                Button("Remove", role: .destructive) {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { hadithSearchHelpRemoved = true }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your recent searches stay. You can bring the help back in Hadith Settings.")
            }
            // The filter buttons ride above the results while a search is live: the field focused or
            // holding text. Not for a filter alone (Abu, 2026-10-31: the row "doesn't disappear when
            // search bar is empty and/or dismissed"); the session filters are KEPT, and the row brings
            // them back the next time the field is focused. The one exception is the Quran search's
            // rule, a narrowed list never hides the control that narrowed it: the Bookmarks button
            // lists the bookmarks with nothing typed (2026-12-13), so its row stays while it is on.
            // Applied after the help card, so the card sits under the row.
            .adaptiveSafeArea(edge: .top, spacing: 0) {
                if isHadithSearchFocused || !searchText.isEmpty || searchFilterRowHeld || searchFilters.bookmarked != nil {
                    HadithSearchFilterBar(filters: $searchFilters) { showSearchFilterSheet = true }
                        .holdsSearchFilterRow($searchFilterRowHeld)
                        .background {
                            if #unavailable(iOS 26.0) {
                                Rectangle().fill(.bar).ignoresSafeArea(edges: .top)
                            }
                        }
                }
            }
            .sheet(isPresented: $showSearchFilterSheet) {
                HadithSearchFilterSheet(filters: $searchFilters)
                    .smallMediumSheetPresentation()
            }
            // The result rows paint by the Match button's rule, not only filter by it (the Quran tab's rule).
            .environment(\.searchWordRule, searchFilters.highlightWordRule(for: searchText))
            .environment(\.hadithSearchPart, searchFilters.part)
            .adaptiveSafeArea(edge: .bottom) {
                // The Quran tab's exact bottom-bar grammar: just the field. (Recent searches used to
                // stack above it as chips; they live in the search-help card over the list now.)
                VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                    SearchBar(
                        // A PLAIN binding, the Quran tab's since its type/delete/type crash: an animated
                        // structural diff per keystroke (books and sections appearing and going) racing
                        // the result lanes' own applies is UICollectionView's update assertion. Until
                        // 2026-12-13 this bar animated outside Low Power Mode and Reduce Motion.
                        text: $searchText,
                        // The BOOKMARKS header's magnifier focuses the field (`startBookmarkSearch`).
                        focusRequestID: searchFocusRequestID,
                        placeholder: searchFilters.bookmarked != nil ? String(localized: "Search your bookmarks") : String(localized: "Search every hadith"),
                        // The ✕ ends a search of the bookmarks, as on the Quran tab.
                        keepsCancel: searchFilters.bookmarked != nil,
                        onCancel: {
                            guard searchFilters.bookmarked != nil else { return }
                            withAnimation(.easeInOut) { searchFilters.bookmarked = nil }
                        },
                        onFocusChanged: { focused in
                            withAnimation { isHadithSearchFocused = focused }
                            if focused { searchFilterRowHeld = false }
                            // A persisted all-books index loads (off-main) the moment the field is
                            // focused, so it is usually ready before the first query. The cold
                            // GATHER + build waits for the first AI-eligible query (`runGlobalAISearch`):
                            // focusing a field must not start a 51k-hadith embedding.
                            if focused {
                                let engine = semanticEngine
                                Task { await HadithSemanticCorpus.probeDisk(engine: engine) }
                            }
                        }
                    )
                    .givesWayToSavedSelection(.hadiths, .books)
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .minimizedBarStyle(barsCollapsed && !isHadithSearchFocused)
                }
                .background(Color.white.opacity(0.00001))
                // Same keyboard-transaction strip as the Quran tab's bottom bar: the keyboard supplies
                // the motion, so the bar tracks it instead of easing on its own colliding curve.
                .transaction { $0.animation = nil }
            }
            .navigationTitle("Al-Hadith")
            // Trailing buttons live in their own modifier so iOS 26 can interleave ToolbarSpacers
            // between them - without spacers, Liquid Glass merges them into ONE capsule (the same
            // treatment the Quran tab's trailing toolbar has).
            .modifier(HadithTrailingToolbar(
                hadithGridMode: $hadithGridMode,
                showHadithSettings: $showHadithSettings,
                listForJump: $listForJump,
                moreMenuItems: AnyView(moreMenuItems)
            ))
            // Closing either sheet is a natural break for the review prompt (AppReview.swift).
            .sheet(isPresented: $showHadithSettings, onDismiss: { AppReviewManager.shared.notePause() }) {
                SettingsHadithView()
                    .smallMediumSheetPresentation()
            }
            .sheet(isPresented: $showAskAI, onDismiss: { AppReviewManager.shared.notePause() }) {
                if #available(iOS 16.0, *) {
                    AskAIChatSheet(initialQuestion: searchText)
                }
            }
            .onAppear {
                // Back from the book a jump opened (or from another tab): the grid again.
                if listForJump { listForJump = false }
                store.loadLastRead()
                // An order or a Show choice changed inside a book or a chapter (their filter rows
                // share the preference) reaches this row when the tab comes back.
                searchFilters.adoptStoredPreferences()
                refreshBookmarkFilter()
                #if DEBUG
                // Headless visual verification (no tap access on the dev machine): land directly on a
                // given hadith, e.g. `-launchHadithOpen muslim:6846`. DEBUG builds only.
                if #available(iOS 16.0, *), bookPath.isEmpty,
                   let flagIndex = ProcessInfo.processInfo.arguments.firstIndex(of: "-launchHadithOpen"),
                   ProcessInfo.processInfo.arguments.indices.contains(flagIndex + 1) {
                    let parts = ProcessInfo.processInfo.arguments[flagIndex + 1].split(separator: ":")
                    if parts.count == 2, let id = Int(parts[1]) {
                        bookPath = [.book(slug: String(parts[0]), autoOpenHadithID: id)]
                    }
                }
                // `-launchHadithEncyclopedia`: the Hadith Encyclopedia's door (pair with
                // `-hadeethEncOpen <id>` or `-hadeethEncSearch <term>` for what lies behind it).
                if ProcessInfo.processInfo.arguments.contains("-launchHadithEncyclopedia") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        if usesColumnNavigation {
                            detailColumn.open { HadithTopicsHubView(family: .encyclopedia) }
                        } else {
                            debugOpenEncyclopedia = true
                        }
                    }
                }
                // `-launchHadithTopics` / `-launchHadithHistory`: the topic library and the history page.
                if ProcessInfo.processInfo.arguments.contains("-launchHadithTopics") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { if usesColumnNavigation { raiseDoor(.topics) } else { debugOpenTopics = true } }
                }
                if ProcessInfo.processInfo.arguments.contains("-launchHadithHistory") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { if usesColumnNavigation { raiseDoor(.history) } else { debugOpenHistory = true } }
                }
                // `-launchHadithNarrators`, `-launchHadithMostChains`, `-launchHadithKinds`: the Narrators
                // & Chains page, which pushes the named door itself (`HadithNarratorsHubView`);
                // `-launchHadithNarratorsHub` stops on the page. `-launchHadithAbout`: About Hadith.
                let args = ProcessInfo.processInfo.arguments
                if args.contains("-launchHadithNarrators") || args.contains("-launchHadithMostChains")
                    || args.contains("-launchHadithKinds") || args.contains("-launchHadithNarratorsHub") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { raiseDoor(.narrators) }
                }
                if args.contains("-launchHadithAbout") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { raiseDoor(.about) }
                }
                // `-openHadithNumbers`: Hadith Stats through the Stats capsule.
                if args.contains("-openHadithNumbers") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { raiseDoor(.numbers) }
                }
                // `-launchHadithBook bukhari`: the book's chapter list itself, no chapter pushed.
                if #available(iOS 16.0, *), bookPath.isEmpty,
                   let flagIndex = ProcessInfo.processInfo.arguments.firstIndex(of: "-launchHadithBook"),
                   ProcessInfo.processInfo.arguments.indices.contains(flagIndex + 1) {
                    bookPath = [.book(slug: ProcessInfo.processInfo.arguments[flagIndex + 1], autoOpenHadithID: nil)]
                }
                // `-hadithSearch <term>` runs the tab-wide search headlessly (typing isn't scriptable
                // in the simulator), on a delay so the search field and its onChange are mounted.
                if let flagIndex = ProcessInfo.processInfo.arguments.firstIndex(of: "-hadithSearch"),
                   ProcessInfo.processInfo.arguments.indices.contains(flagIndex + 1) {
                    let term = ProcessInfo.processInfo.arguments[flagIndex + 1]
                    // `-hadithSearchLimit N` sets the first hadith page size; `-hadithLoadMore` taps
                    // Load More (+5) once the first page has landed - the cursor check.
                    if let limitIndex = ProcessInfo.processInfo.arguments.firstIndex(of: "-hadithSearchLimit"),
                       ProcessInfo.processInfo.arguments.indices.contains(limitIndex + 1),
                       let limit = Int(ProcessInfo.processInfo.arguments[limitIndex + 1]) {
                        // After the onChange reset: raise the page and restart the (debounced) sweep.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                            globalHadithLimit = limit
                            runGlobalSearch(query: term)
                        }
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { searchText = term }
                    if ProcessInfo.processInfo.arguments.contains("-hadithLoadMore") {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 7.0) {
                            globalHadithLimit += 5
                            runGlobalSearch(query: term, loadMore: true)
                        }
                    }
                }
                // Same rule for the settings sheet: `-launchHadithSettings` presents it directly,
                // and `-launchHadithSettingsReading` lands on its Reading View subpage.
                if ProcessInfo.processInfo.arguments.contains(where: {
                    $0 == "-launchHadithSettings" || $0 == "-launchHadithSettingsReading"
                }) {
                    // After the reveal AND the warm walk, like a real tap, and once: this onAppear
                    // runs on every visit of the under-cover tab walk, and a slow launch can lift the
                    // cover (it has a time cap) while the walk still has another tab selected, which
                    // logged "A sheet was presented but its presenter is not yet in the window"
                    // (Quality Guide G12).
                    if !Self.debugSettingsHookScheduled {
                        Self.debugSettingsHookScheduled = true
                        Task { @MainActor in
                            await AppReveal.waitUntilRevealed()
                            await LaunchWarmup.shared.waitUntilWarm(maxWaitNanos: 10_000_000_000)
                            try? await Task.sleep(nanoseconds: 500_000_000)
                            showHadithSettings = true
                        }
                    }
                }
                #endif
            }
            .task {
                // Usually a no-op: the pick was resolved at app launch. This just covers day rollover
                // while the app stays open.
                store.prepareDailyHadith()
                // iPad and Mac: the chapter the right-hand column will open on, chosen now so that
                // column is built standing on it when the tab is first opened (`DetailColumnGate`).
                if usesColumnNavigation { HadithColumnSelection.shared.openLastReadIfIdle() }
                // The 17-book shelf sweep and the cross-language lexicon are the app root's post-reveal
                // work (Al-IslamApp's schedule), not this tab's: the under-cover tab walk realizes this
                // view too, and both used to start here, inside the launch window, un-gated.
            }
            // The GRADES chart, off the main thread and never under the launch cover. No book is opened for it.
            .task(id: gradesKey) {
                guard let gradesKey, shelfGrades?.grader.rawValue != gradesKey else { return }
                await AppReveal.waitUntilRevealed()
                await LaunchWarmup.shared.waitUntilWarm(maxWaitNanos: 10_000_000_000)
                guard !Task.isCancelled else { return }
                // Kept for the session, so Hadith Stats opens on the same count.
                let counted = await HadithShelfGrades.counted(priority: .utility)
                guard !Task.isCancelled else { return }
                shelfGrades = counted
                #if DEBUG
                // Headless visual verification: `-hadithScrollToGrades` lands on the chart, which stands
                // under every book.
                if ProcessInfo.processInfo.arguments.contains("-hadithScrollToGrades") {
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    scrollProxy.scrollTo(HadithShelfGrades.rowID, anchor: .top)
                }
                // `-hadithScrollToShelf` lands on the shelf, the last row of the tab.
                if ProcessInfo.processInfo.arguments.contains("-hadithScrollToShelf") {
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    scrollProxy.scrollTo(HadithShelfPicture.tabRowID, anchor: .bottom)
                }
                #endif
            }
            // Another grader is another question of the grade filters, asked where the choice was made over
            // this screen (its settings sheet); a choice made elsewhere arrives with `onAppear`.
            .onChange(of: hadithSettings.hadithGrader) { _ in searchFilters.adoptStoredPreferences() }
            .onChange(of: searchText) { text in
                // Newly TYPED text starts back on the AI list. Here and not inside `restartSearch`:
                // a filter change re-runs the SAME words, and resetting there threw the reader off
                // Keyword Results every time they flipped Sahih or All Words.
                showHadithKeywordResults = Self.opensOnKeywordResults
                restartSearch(text)
            }
            // A filter is a new question about the same words: the whole fan-out runs again.
            .onChange(of: searchFilters) { filters in
                filters.persistPreferences()
                restartSearch(searchText)
            }
            // The Bookmarks button holds a copy of the bookmarks (the scans carry it off the main
            // actor): a bookmark made or removed while it is on reaches the search here.
            .onChange(of: userData.bookmarks) { _ in refreshBookmarkFilter() }
            .task(id: searchFilters) { await keepBookmarks() }
            // A corpus finishing its build mid-query (from a book view) surfaces here immediately.
            .onChange(of: semanticEngine.readyCorpora) { _ in
                runGlobalAISearch(query: searchText)
            }
            .onChange(of: pendingScrollToBookSlug) { slug in
                guard let slug else { return }
                pendingScrollToBookSlug = nil
                // Grid tiles carry no scroll ids (the Quran list has the same rule), so this visit
                // shows the list, the stored choice untouched; and clear the search so the catalog
                // rows exist, then land on the book.
                if showsGrid { listForJump = true }
                // Out of a search the list lands, it does not slide (the book's chapters have the why).
                let leavingSearch = !searchText.isEmpty
                searchText = ""
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    withAnimation(leavingSearch ? nil : .default) {
                        scrollProxy.scrollTo("hadith-book-\(slug)", anchor: .top)
                    }
                }
            }
        }
    }

    // MARK: Hadith of the Day (engine lives in HadithStore; resolved before this tab opens)

    // MARK: Summary tiles + last read

    /// The Quran tab's summary, row for row (`SummaryRow`): where the reader left off, then the Hadith of the Day.
    /// Earlier days and where each other book was left are the History door's page; they unfolded here from a + the
    /// Quran tab had already lost (Abu, 2026-12-23: "Hadith has + but not Quran"). The Today pill beside the title went
    /// the same day, to the More menu, where the Quran tab has it.
    @ViewBuilder
    private var summaryTilesSection: some View {
        let expanded = settings.tabSectionExpanded(.hadithSummary)
        let shown = expanded && showSummaryTiles
        Section(header: TabSectionHeader(.hadithSummary)) {
            // Each in a ForEach of one or none, so that no row is ever a bare branch (`OneRow`).
            ForEach(shown ? [store.lastRead].compactMap { $0 } : [], id: \.slug) { lastRead in
                summaryRow(lastRead)
            }

            ForEach(shown ? [dailyHadith].compactMap { $0 } : [], id: \.hadith.idInBook) { daily in
                summaryRow(daily, isLead: store.lastRead == nil)
            }

            // The tab's doors, under everything else in the section (Abu, 2026-11-24: "put it in
            // summary underneath the bottom as a bunch of capsule buttons"), after its Tutorial and About.
            if expanded {
                TabCapsuleRow(tab: .hadith, doors: summaryDoorCapsules, underTiles: true, openResource: raiseResource, openAbout: openAbout)
            }
        }
    }

    private func summaryRow(_ lastRead: HadithLastRead) -> some View {
        SummaryRow(
            id: "reading",
            name: lastRead.displayReference,
            kind: String(localized: "Continue Reading"),
            icon: "book.fill",
            // The tab's own blue: a green card in the blue tab read as the other tab's (2026-12-24).
            chip: settings.adhanChip(.hadithReading),
            isLead: true,
            open: { openSummary(slug: lastRead.slug, idInBook: lastRead.idInBook, reference: lastRead.reference) },
            playButton: { SummaryHadithPlayButton(item: "reading", slug: lastRead.slug, idInBook: lastRead.idInBook) },
            menu: { lastReadMenuItems(lastRead) },
            detail: {
                HadithSummaryNarration(arabic: settings.showHadithArabic ? lastRead.arabicPreview : "",
                                       english: settings.showHadithEnglish ? lastRead.englishPreview : "")
                // By the book's own order, not the pack's number (`HadithStore.readingPlace`, 2026-12-25).
                if let total = HadithCatalogBook.bySlug[lastRead.slug].flatMap({ store.counts(for: $0)?.hadiths }),
                   let place = store.readingPlace(of: lastRead), place >= 1, total >= place {
                    SummaryProgress(share: Double(place) / Double(total),
                                    spoken: String(localized: "\(place) of \(total)"))
                }
            }
        )
        .animation(.easeInOut, value: lastRead.reference)
    }

    private func summaryRow(_ daily: HadithStore.DailyPick, isLead: Bool) -> some View {
        SummaryRow(
            id: "hadithOfTheDay",
            name: daily.book.displayReference(daily.hadith.displayNumber),
            kind: String(localized: "Hadith of the Day"),
            icon: "sparkles",
            chip: settings.adhanChip(.stats),
            isLead: isLead,
            open: { openSummary(slug: daily.book.slug, idInBook: daily.hadith.idInBook, reference: "") },
            playButton: { SummaryHadithPlayButton(item: "hadithOfTheDay", slug: daily.book.slug, idInBook: daily.hadith.idInBook) },
            menu: { dailyMenuItems(daily) },
            // The previews were captured when the pick was made: the row never touches a pack.
            detail: {
                HadithSummaryNarration(arabic: settings.showHadithArabic ? daily.arabicPreview : "",
                                       english: settings.showHadithEnglish ? daily.englishPreview : "")
            }
        )
        .confirmationDialog("Remove Hadith of the Day?", isPresented: $confirmDeleteDailyForever, titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                settings.hapticFeedback()
                withAnimation { settings.showHadithOfTheDay = false }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can re-enable Hadith of the Day later in Hadith Settings.")
        }
        .animation(.easeInOut, value: daily.hadith.idInBook)
    }

    private func openSummary(slug: String, idInBook: Int, reference: String) {
        pushedReference = HadithBookmark(slug: slug, idInBook: idInBook, reference: reference, preview: "")
    }

    /// Where the reader left off: the day's menu without what belongs to the day.
    @ViewBuilder
    private func lastReadMenuItems(_ lastRead: HadithLastRead) -> some View {
        summaryHadithRow(slug: lastRead.slug, idInBook: lastRead.idInBook, title: lastRead.displayReference)

        summaryHistoryButton

        Divider()

        Button(role: .destructive) {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { store.forgetLastRead(slug: lastRead.slug) }
        } label: { Label("Remove", systemImage: "minus.circle") }
    }

    private var summaryHistoryButton: some View {
        Button {
            settings.hapticFeedback()
            raiseDoor(.history)
        } label: { Label("History", systemImage: "clock.arrow.circlepath") }
    }

    /// Bookmark and Copy lead, as in every hadith menu; Share is the hadith's own page's. The hadith itself is
    /// fetched at the tap: a menu's rows are built with the page.
    private func summaryHadithRow(slug: String, idInBook: Int, title: String) -> some View {
        let bookmarked = HadithUserData.shared.isBookmarked(slug: slug, idInBook: idInBook)
        func resolved() -> (book: HadithCatalogBook, hadith: HadithBookData.Hadith)? {
            guard let book = HadithCatalogBook.bySlug[slug], let hadith = store.book(book)?.hadith(numbered: idInBook) else { return nil }
            return (book, hadith)
        }
        return MenuRow(title) {
            MenuRowButton(String(localized: "Open"), systemImage: "arrow.up.forward") {
                openSummary(slug: slug, idInBook: idInBook, reference: title)
            }
            MenuRowToggle(String(localized: "Bookmark"), systemImage: bookmarked ? "bookmark.fill" : "bookmark",
                          isOn: bookmarked) {
                guard let found = resolved() else { return }
                withAnimation(.easeInOut) {
                    HadithUserData.shared.toggleBookmarkOrConfirm(book: found.book, hadith: found.hadith)
                }
            }
            MenuRowButton(String(localized: "Copy"), systemImage: "doc.on.doc") {
                guard let found = resolved() else { return }
                HadithShareSheet.copyToPasteboard(book: found.book, hadiths: [found.hadith])
            }
        }
    }

    // MARK: Grades

    /// One book's hadiths of one grade.
    private struct GradeDoor {
        let book: HadithCatalogBook
        let category: HadithGradeCategory
    }

    /// Whose grades the chart is to show, or nil while it is folded or off the tab and nothing need be counted.
    private var gradesKey: String? {
        settings.showsTabSection(.hadithGrades) && settings.tabSectionExpanded(.hadithGrades) ? hadithSettings.hadithGrader : nil
    }

    /// How each book's hadiths are graded, under the books themselves (Abu, 2026-12-20: "for how each books
    /// hadiths are graded that is so sick that should be on the main page"): the first chart of Hadith Stats.
    private var gradesSection: some View {
        let shelves = settings.tabSectionExpanded(.hadithGrades) ? [shelfGrades].compactMap { $0 } : []
        return Section(header: TabSectionHeader(.hadithGrades)) {
            // One row or none, never a bare branch, as in the summary.
            ForEach(shelves) { shelf in
                HadithGradesChart(shelf: shelf, brief: true, open: openGradeList)
            }
        }
    }

    /// Every book on one shelf, last on the tab (Abu, 2026-12-23: "every book on the shelf maybe should also
    /// be at the bottom of Hadith would be cool"): the first picture of Hadith Stats, under a shorter note.
    private var shelfSection: some View {
        let shelf = settings.tabSectionExpanded(.hadithShelf) ? HadithNumbers.shelfOnTab() : []
        let total = shelf.reduce(0) { $0 + $1.hadiths }
        return Section(header: TabSectionHeader(.hadithShelf)) {
            // One row or none, as above.
            ForEach(shelf.isEmpty ? [] : [HadithShelfPicture.tabRowID], id: \.self) { _ in
                DataChartBlock(title: String(localized: "Every book on the shelf"),
                               note: String(localized: "Each spine is a book, as thick as its hadiths: \(total.formatted()) in \(shelf.count) books.")
                                   + " " + String(localized: "Slide a finger along the shelf to read each book, and tap one to open it.")) {
                    HadithShelfPicture(books: shelf, accent: settings.accentColor.color) { slug in
                        guard !bookPushInFlight else { return }
                        pushedBook = HadithCatalogBook.bySlug[slug]
                    }
                }
            }
        }
    }

    /// Pushed on the phone, in the wide column beside a sidebar, as the summary's doors are (`raiseDoor`).
    private func openGradeList(_ slug: String, _ category: HadithGradeCategory) {
        guard !bookPushInFlight, let book = HadithCatalogBook.bySlug[slug] else { return }
        if usesColumnNavigation {
            detailColumn.open { HadithGradeListView(book: book, category: category) }
        } else if openDoor == nil, openResource == nil, openGrade == nil {
            openGrade = GradeDoor(book: book, category: category)
        }
    }

    /// Whether there is anything to put in the tile grid at all; the section renders only then.
    private var showSummaryTiles: Bool {
        dailyHadith != nil || store.lastRead != nil
    }

    /// Whether YOUR SUMMARY, and so its Today pill, is on the tab.
    private var summaryShown: Bool {
        showSummaryTiles && settings.showsTabSection(.hadithSummary)
    }

    /// The summary's doors in their order: Stats first, as on the Quran tab (Abu, 2026-12-14:
    /// "HADITH TIMEEEEEEE", the Quran tab's Stats capsule for the hadith), then History (Abu,
    /// 2026-11-27: "Make history come first for Hadith"), then Topics, then Narrators. Each raises its
    /// door through the one guard.
    ///
    /// Topics is one screen since 2026-12-01: Browse by Topic and the Hadith Encyclopedia behind one
    /// segmented switch, as the Quran tab's Topics holds its four corpora (Abu: "Merge topics and
    /// encyclopedia similar to how Quran does it"). Narrators is the NARRATORS section's three doors
    /// on a page of their own.
    private var summaryDoorCapsules: [TabDoorCapsule] {
        // Under Multicolor a color for each kind of door, the ones the Quran tab's doors wear.
        var doors: [TabDoorCapsule] = [
            capsuleDoor(.numbers, title: String(localized: "Stats"), systemImage: "chart.bar.xaxis", ink: .stats),
            capsuleDoor(.history, title: String(localized: "History"), systemImage: "clock.arrow.circlepath", ink: .night)
        ]
        if HadithTopicsStore.isBundled || HadeethEncStore.isBundled {
            doors.append(capsuleDoor(.topics, title: String(localized: "Topics"), systemImage: "tag.fill", ink: .place))
        }
        doors.append(capsuleDoor(.narrators, title: String(localized: "Narrators"), systemImage: "person.text.rectangle.fill",
                                 ink: .calendar))
        return doors
    }

    #if os(iOS)
    /// A related resource's capsule, through the same guard as the summary doors.
    private func raiseResource(_ resource: TabResource) {
        guard !bookPushInFlight else { return }
        if usesColumnNavigation {
            detailColumn.open { TabResourceScreen(resource: resource) }
            return
        }
        guard openDoor == nil, openResource == nil else { return }
        openResource = resource
    }
    #endif

    /// The About capsule's door, through the one guard (`TabCapsuleRow`, TabAbout.swift).
    private func openAbout() { raiseDoor(.about) }

    /// One of the summary doors: pushed on the phone's stack, opened in the wide column beside a sidebar
    /// (`DetailColumn`), where one page simply takes another's place.
    private func raiseDoor(_ door: SummaryDoor) {
        guard !bookPushInFlight else { return }
        if usesColumnNavigation {
            detailColumn.open { summaryDoorDestination(door) }
        } else {
            openDoor = door
        }
    }

    private func capsuleDoor(_ door: SummaryDoor, title: String, systemImage: String, ink: AdhanInk) -> TabDoorCapsule {
        TabDoorCapsule(title, systemImage: systemImage, tint: settings.adhanInk(ink)) { raiseDoor(door) }
    }

    /// The Ayah of the Day card's own items, for the hadith: Hide for Today and Remove lead
    /// (destructive, then a divider), then the shuffle the today row already offers, and the bookmark.
    @ViewBuilder
    private func dailyMenuItems(_ pick: HadithStore.DailyPick) -> some View {
        summaryHadithRow(slug: pick.book.slug, idInBook: pick.hadith.idInBook,
                         title: pick.book.displayReference(pick.hadith.displayNumber))

        summaryHistoryButton

        Button(role: .destructive) {
            settings.hapticFeedback()
            withAnimation { settings.hadithOfTheDayHiddenDate = settings.dailyDayKey() }
        } label: { Label("Hide for Today", systemImage: "eye.slash") }

        Button(role: .destructive) {
            settings.hapticFeedback()
            confirmDeleteDailyForever = true
        } label: { Label("Remove", systemImage: "minus.circle") }

        Divider()

        Button {
            settings.hapticFeedback()
            Task { await store.shuffleDailyHadith() }
        } label: { Label("Shuffle the Hadith of the Day", systemImage: "shuffle") }
    }


    // MARK: The summary's doors

    /// The screens the summary opens through one `@State` + one destination (`openDoor`,
    /// `summaryDoorDestination`), so exactly one screen opens. History, Topics and the Encyclopedia
    /// were three chips under the summary tiles from 2026-09-07 to 2026-10-11 (one row from
    /// 2026-09-16); they are items of the ⋯ More menu now, in both modes (Abu: "put these top left no
    /// matter simple or normal and remove it from summary"). The one-destination plumbing is older
    /// than the menu: a NavigationLink activates with EVERY other link in the same List row, so three
    /// links in one row pushed all three at once (Abu, 2026-09-19).
    enum SummaryDoor: String, Identifiable, Hashable {
        case topics, history
        /// About Hadith (TabAbout.swift): the five pages the tab's foot carried until 2026-12-01.
        case about
        /// Narrators & Chains (HadithNarratorViews.swift): the index of every narrator, the hadiths
        /// with the most chains and the kinds of hadith, the NARRATORS section's three doors until
        /// 2026-12-01.
        case narrators
        /// Hadith Stats (HadithInNumbersView.swift): the shelf drawn and counted.
        case numbers
        var id: String { rawValue }
    }

    /// A tile's book push still on its way (request set, or the path already non-empty): a door raised
    /// now would be a second push on the same stack in the same frame, so the door tap is dropped.
    private var bookPushInFlight: Bool {
        pushedBook != nil || pushedReference != nil || !bookPath.isEmpty
    }

    /// The tab's ⋯ More menu, the Quran tab's own (Abu, 2026-12-30: "You know how for Quran top left we got rid of today
    /// and made random Hadith look nice and whatnot do the same thing for Hadith and add random book and random chapter
    /// too"): help first, then the three random openings from the largest to the smallest, then how the tab is shown.
    /// Topics, the Encyclopedia and History left it on 2026-11-24 for the capsules under the summary
    /// (`summaryDoorCapsules`; Abu: "so the top left ellipses has as little options as possible"), and Today opens from
    /// the Islam tab and its own card.
    @ViewBuilder
    var moreMenuItems: some View {
        TutorialMenuItem(tab: .hadith)

        Divider()

        randomItem(String(localized: "Random Book"), systemImage: "shuffle") {
            pushedBook = HadithCatalogBook.all.randomElement()
        }
        randomItem(String(localized: "Random Chapter"), systemImage: "shuffle.circle") {
            guard let pick = store.randomChapter() else { return }
            openChapter(pick.chapter, of: pick.book, data: pick.data)
        }
        randomItem(String(localized: "Random Hadith"), systemImage: "dice") {
            guard let pick = await store.randomHadith() else { return }
            openSummary(slug: pick.book.slug, idInBook: pick.hadith.idInBook, reference: "")
        }

        Divider()

        MenuGridSwitch(showsGrid: hadithGridMode && !listForJump) {
            withAnimation {
                if listForJump { listForJump = false } else { hadithGridMode.toggle() }
            }
        }
    }

    private func randomItem(_ title: String, systemImage: String, open: @escaping @MainActor () async -> Void) -> some View {
        TabMoreMenuItem(title, systemImage: systemImage) {
            guard !bookPushInFlight else { return }
            settings.hapticFeedback()
            Task { @MainActor in await open() }
        }
    }

    /// A chapter at its beginning, on top of its book, so Back lands on the book's chapters; beside a wide column the
    /// book opens in the sidebar and the chapter in the column.
    private func openChapter(_ chapter: HadithBookData.Chapter, of book: HadithCatalogBook, data: HadithBookData) {
        guard usesColumnNavigation else {
            bookPath = [.book(slug: book.slug, autoOpenHadithID: nil),
                        .chapter(slug: book.slug, chapterId: chapter.id, scrollToHadithId: nil)]
            return
        }
        bookPath = [.book(slug: book.slug, autoOpenHadithID: nil)]
        HadithColumnSelection.shared.select(book: book, bookData: data, chapter: chapter, userInitiated: true)
    }

    /// The destination for `openDoor`, attached to the LIST (a lazy row's own destination never
    /// fires - the same rule `PushDestination` documents).
    @ViewBuilder
    func summaryDoorDestination(_ door: SummaryDoor?) -> some View {
        switch door {
        case .topics:       HadithTopicsHubView()
        case .history:      HadithHistoryView()
        case .about:        TabAboutView(tab: .hadith)
        case .narrators:    HadithNarratorsHubView()
        case .numbers:      LazyDestination { StatsHost(.hadith) }
        case .none:         EmptyView()
        }
    }

    // MARK: Reference lookup

    /// A search hit's row: its chapter, at its hadith. Pushed on the phone; beside a wide column the
    /// column itself goes there and the results stay in the sidebar, as the Quran's hits do.
    private func hitLink<Label: View>(_ book: HadithCatalogBook, _ data: HadithBookData,
                                      chapter: HadithBookData.Chapter,
                                      @ViewBuilder label: @escaping () -> Label) -> some View {
        ColumnLink(select: {
            HadithColumnSelection.shared.select(book: book, bookData: data, chapter: chapter, userInitiated: true)
            return true
        }, destination: {
            // Equatable, as the other two roads into a chapter are (2026-12-26): the tab observes the
            // store, which publishes the place a second after a chapter opens, and without this the
            // chapter a hit had just opened was built a second time.
            HadithChapterDestination(book: book, bookData: data, chapter: chapter).equatable()
        }, label: label)
    }

    /// The same for a hadith. One that no chapter holds opens on a page of its own.
    private func hitLink<Label: View>(_ book: HadithCatalogBook, _ data: HadithBookData,
                                      hadith: HadithBookData.Hadith,
                                      @ViewBuilder label: @escaping () -> Label) -> some View {
        func chapter() -> HadithBookData.Chapter? { data.chapters.first { $0.id == hadith.chapterId } }
        return ColumnLink(select: {
            guard let chapter = chapter() else { return false }
            HadithColumnSelection.shared.select(book: book, bookData: data, chapter: chapter,
                                                scrollToHadithId: hadith.idInBook, userInitiated: true)
            return true
        }, destination: {
            if let chapter = chapter() {
                HadithChapterDestination(book: book, bookData: data, chapter: chapter, scrollToHadithId: hadith.idInBook)
                    .equatable()
            } else {
                HadithReferenceView(book: book, resolved: hadith)
            }
        }, label: label)
    }

    @ViewBuilder
    private func referenceSection(_ reference: HadithReferenceParser.Reference) -> some View {
        referenceHadithSection(reference)

        // "Bukhari 15" can also mean the book's fifteenth chapter, so offer that door under the
        // hadith (Abu, 2026-09-21). "Bukhari 1:4" and "Muslim 8a" name one hadith and nothing else.
        if reference.chapter == nil, reference.suffix == nil, !reference.introduction,
           let data = HadithStore.shared.book(reference.book),
           let chapter = data.chapter(atPosition: reference.hadith) {
            // The pill the "10" search's CHAPTER 10 section wears, for one chapter of one book.
            Section(header: SectionPillHeader(title: String(localized: "CHAPTER \(reference.hadith)"), count: 1, icon: "book.closed",
                                              countText: SearchResultCount.text(1, .chapter))) {
                hitLink(reference.book, data, chapter: chapter) {
                    globalChapterRow(GlobalChapterHit(book: reference.book, data: data, chapter: chapter))
                }
            }
        }
    }

    private func referenceHadithSection(_ reference: HadithReferenceParser.Reference) -> some View {
        // The pill the Quran's GO TO PAGE and GO TO JUZ wear (2026-12-13), its "1 Hadith" only for a
        // number that names one: an unresolvable number keeps the magnifier and no count, rather than
        // a count over "No hadith numbered ...".
        let resolves = HadithStore.shared.book(reference.book).flatMap { resolvedReferenceHadith(reference, data: $0) } != nil
        return Section(header: Group {
            if resolves {
                SectionPillHeader(title: String(localized: "GO TO REFERENCE"), count: 1, icon: "magnifyingglass",
                                  countText: SearchResultCount.text(1, .hadith))
            } else {
                SectionIconHeader(String(localized: "GO TO REFERENCE"), icon: "magnifyingglass")
            }
        }) {
            // The reference names ONE hadith - show that hadith in full, exactly like a keyword
            // match, instead of a bare "go to" stub. Resolution mirrors HadithReferenceView; the
            // pack is mapped, not read, so the body-path open is cheap. No `searchText` on the row:
            // the number is the row's identity, not a text match (the BY NUMBER sections' rule).
            if let data = HadithStore.shared.book(reference.book),
               let resolved = resolvedReferenceHadith(reference, data: data) {
                // Lands in the chapter, scrolled to the hadith: the keyword matches' arrival.
                hitLink(reference.book, data, hadith: resolved) {
                    HadithRow(book: reference.book, hadith: resolved, compact: true).equatable()
                }
            } else {
                // Unresolvable number: keep the plain jump row - HadithReferenceView explains.
                ColumnLink {
                    HadithReferenceView(book: reference.book, chapter: reference.chapter, hadith: reference.hadith, suffix: reference.suffix, introduction: reference.introduction)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "number")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(settings.accentColor.color)

                        VStack(alignment: .leading, spacing: 2) {
                            // The title of the page it opens (`HadithReferenceView`), in the app's one
                            // reference form: "Sahih al-Bukhari 3:12", "Sahih al-Bukhari 99999". It was
                            // an English-only "Sahih al-Bukhari - Chapter 3, Hadith 12" (2026-12-13).
                            Text(verbatim: reference.book.displayReference(
                                reference.chapter.map { "\($0):\(reference.hadith)" }
                                    ?? "\(reference.introduction ? "Introduction " : "")\(reference.hadith)\(reference.suffix ?? "")"))
                                .font(.subheadline.weight(.semibold))

                            // The Arabic interface names the book once, in the line above.
                            if !AppLanguage.isArabicScript {
                                Text(HadithTashkeel.name(reference.book.arabicTitle))
                                    .arabicName(.caption)
                                    .foregroundColor(settings.accentColor.color)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    /// "book N" resolves the hadith CITED N (standard sunnah.com numbering, falling back to the
    /// internal row number); "book C:N" the Nth hadith of chapter C - the exact rule
    /// `HadithReferenceView.resolved` applies, lifted here so the search list can show the full
    /// hadith row for a reference query.
    private func resolvedReferenceHadith(_ reference: HadithReferenceParser.Reference, data: HadithBookData) -> HadithBookData.Hadith? {
        if let chapter = reference.chapter {
            return data.hadith(chapterPosition: chapter, position: reference.hadith)
        }
        return data.hadith(referenced: reference.hadith, suffix: reference.suffix, introduction: reference.introduction)
    }

    // MARK: All-books search

    /// A bare number ("10") lists the chapter numbered 10 and the hadith numbered 10 (Bukhari 10, Muslim
    /// 10, …) from every book, in two sections reusing the keyword-search layout. The text
    /// sweep is suppressed for a number query - the numbered chapter/hadith is what "10" means.
    @ViewBuilder
    private var globalNumberSection: some View {
        if let citation = citationQuery {
            let number = citation.base
            let citedLabel = "\(number)\(citation.suffix ?? "")"
            // Chapters numbered N - one flat section (each `globalChapterRow` names its own book).
            if !globalNumberChapters.isEmpty {
                Section(header: SectionPillHeader(title: String(localized: "CHAPTER \(number)"), count: globalNumberChapters.count, icon: "book.closed",
                                                  countText: SearchResultCount.grouped(globalNumberChapters.count, .chapter, groups: Set(globalNumberChapters.map { $0.book.slug }).count, .book))) {
                    ForEach(globalNumberChapters) { hit in
                        hitLink(hit.book, hit.data, chapter: hit.chapter) {
                            globalChapterRow(hit)
                        }
                    }
                }
            }

            // Hadiths cited N - one flat section; each compact `HadithRow` shows its own "10 <book>"
            // citation, so no per-book grouping is needed.
            if !globalNumberHadiths.isEmpty {
                Section(header: SectionPillHeader(title: String(localized: "HADITH \(HadithDigits.display(citedLabel))"), count: globalNumberHadiths.count, icon: "magnifyingglass",
                                                  countText: SearchResultCount.grouped(globalNumberHadiths.count, .hadith, groups: Set(globalNumberHadiths.map { $0.book.slug }).count, .book))) {
                    ForEach(globalNumberHadiths) { hit in
                        hitLink(hit.book, hit.data, hadith: hit.hadith) {
                            HadithRow(book: hit.book, hadith: hit.hadith, searchText: searchText, compact: true).equatable()
                        }
                    }
                }
            }

            if isNumberSearching, globalNumberChapters.isEmpty, globalNumberHadiths.isEmpty {
                Section {
                    LoadingRows(spoken: "Searching every collection…", symbol: "number", count: 4, ayahs: true)
                }
            }

            if !isNumberSearching, numberSearchRanFor == number,
               globalNumberChapters.isEmpty, globalNumberHadiths.isEmpty {
                Section(footer: Text("Searches every collection in the app.")) {
                    EmptyStateView("No chapter or hadith is numbered \(HadithDigits.display(citedLabel)) in any collection.",
                                   symbol: "number", size: .page)
                }
            }
        }
    }

    /// Ask AI, the first section of a search, results or none: the ask is an invitation, not a
    /// result. It opens the chat with this query as its first question. One rule with the Quran
    /// search (2026-12-13): from three letters, and never for a bare reference ("bukhari 1", "10"),
    /// which names its hadith and asks nothing.
    @ViewBuilder
    private var askAISection: some View {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.count >= 3, referenceResult == nil, numberQuery == nil, OnDeviceAsk.isAvailable, searchFilters.shows(.ai), searchFilters.bookmarked == nil {
            Section(header: hadithAskAIHeader) {
                hadithAskPromptRow
            }
        }
    }

    /// A search is on screen: words typed, or the Bookmarks button listing the bookmarks with nothing
    /// typed (the Quran search's `isSearching`, which a narrowing filter turns on too).
    private var isSearching: Bool {
        !searchText.isEmpty || searchFilters.bookmarked != nil
    }

    /// The Bookmarks button's copy, made current (see `HadithSearchFilters.bookmarked`).
    private func refreshBookmarkFilter() {
        guard searchFilters.bookmarked != nil else { return }
        let index = HadithSearchFilters.bookmarkIndex(userData.bookmarks)
        if searchFilters.bookmarked != index { searchFilters.bookmarked = index }
    }

    /// Works out `keptBookmarks` for the filters in force, off the main actor. The last answer stays on the
    /// screen until the new one is here, so a grade tapped never blinks the whole list in between.
    private func keepBookmarks() async {
        let filters = searchFilters
        guard let bookmarked = filters.bookmarked, filters.narrowsBookmarks else {
            if keptBookmarks != nil { keptBookmarks = nil }
            return
        }
        var kept: [String: Set<Int>] = [:]
        for (slug, ids) in bookmarked {
            guard let book = HadithCatalogBook.bySlug[slug], let data = await store.openOffMain(book) else { continue }
            kept[slug] = await Task.detached(priority: .userInitiated) { filters.kept(ids, of: book, data: data) }.value
            guard !Task.isCancelled else { return }
        }
        keptBookmarks = kept
    }

    /// The BOOKMARKS header's magnifier: the Bookmarks button on, the field focused (the Quran tab's
    /// `startCollectionSearch`).
    private func startBookmarkSearch() {
        searchFilters.bookmarked = HadithSearchFilters.bookmarkIndex(userData.bookmarks)
        searchFocusRequestID += 1
    }

    /// The bookmarks a search held to them lists: every one with nothing typed, else those whose
    /// reference or note carries what was typed. In collection order, as the tab lists them.
    private var bookmarkSearchMatches: [HadithBookmark] {
        // From the chosen books only, as the Books filter promises of the whole search (2026-12-26), and only
        // what the grade and the other filters keep, as they do of the hadiths below (2026-12-28).
        let books = searchFilters.books
        let kept = searchFilters.narrowsBookmarks ? keptBookmarks : nil
        let all = userData.bookmarksInCollectionOrder.filter { bookmark in
            (books.isEmpty || books.contains(bookmark.slug)) && (kept.map { $0[bookmark.slug]?.contains(bookmark.idInBook) ?? false } ?? true)
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return all }
        let spellings = LatinSpelling.alternatives(of: query)
        return all.filter { bookmark in
            if let note = bookmark.note, note.localizedStandardContains(query) { return true }
            return bookmark.displayReference.foldedForLatinSearch.containsAny(of: spellings)
        }
    }

    /// The Quran search's BOOKMARKS section, for hadiths.
    @ViewBuilder
    private var bookmarkSearchSection: some View {
        let matches = bookmarkSearchMatches
        let typed = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        // Typed with no reference or note match: the hadith lanes below carry the text matches alone.
        if !matches.isEmpty || !typed {
            Section(header: SectionPillHeader(
                title: typed ? String(localized: "BOOKMARKS BY NAME OR NOTE") : String(localized: "BOOKMARKS"),
                count: matches.count,
                icon: "bookmark.fill",
                accentTitle: true
            )) {
                if matches.isEmpty {
                    EmptyStateView(userData.bookmarks.isEmpty
                                   ? String(localized: "No bookmarks yet. Hold a hadith and choose Bookmark to save it here.")
                                   : String(localized: "No chapter or hadith matches with these filters."), symbol: "bookmark")
                } else {
                    ForEach(matches) { bookmark in
                        HadithBookmarkRow(bookmark: bookmark)
                            .equatable()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var globalSearchSection: some View {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.count >= 3, referenceResult == nil, numberQuery == nil {
            // While the one-time all-books index builds, the standard progress row shows in its place.
            if SemanticSearchEngine.isSupported, searchFilters.shows(.ai), !query.containsArabicScript,
               !semanticEngine.isReady(allBooksCorpusID),
               isGatheringAllBooks || HadithSemanticCorpus.isGathering || semanticEngine.isBuilding(allBooksCorpusID) {
                Section { AISearchStatusRow(corpusID: allBooksCorpusID, failed: false) }
            }

            // Matching chapters sit ABOVE the AI/keyword switch, the Quran search's surah-list rule:
            // they are navigation, not a competing result kind, so they show in both modes.
            if !globalChapterResults.isEmpty {
                Section(header: SectionPillHeader(title: String(localized: "MATCHING CHAPTERS"), count: globalChapterResults.count, icon: "magnifyingglass", overflow: globalHasMoreChapters,
                                                  countText: SearchResultCount.grouped(globalChapterResults.count, .chapter, groups: Set(globalChapterResults.map { $0.book.slug }).count, .book, overflow: globalHasMoreChapters))) {
                    ForEach(globalChapterResults) { hit in
                        hitLink(hit.book, hit.data, chapter: hit.chapter) {
                            globalChapterRow(hit)
                        }
                    }

                    HadithLoadMoreControls(label: String(localized: "chapter matches"), hasMore: globalHasMoreChapters, limit: Binding(
                        get: { globalChapterLimit },
                        set: { newValue in
                            globalChapterLimit = newValue
                            // Every chapter hit is already known: a longer prefix, no rescan.
                            globalChapterResults = Array(globalAllChapterHits.prefix(newValue))
                            globalHasMoreChapters = globalAllChapterHits.count > newValue
                        }
                    ))
                }
            }

            // Both HADITH result kinds landed: ONE segmented switch decides which list fills the page
            // - the AI's ranked meaning matches or the exhaustive keyword list - never both stacked.
            // With only one kind present there is nothing to choose, so no picker (the Quran's rule).
            let showResultsPicker = !globalAIResults.isEmpty && (!globalHadithResults.isEmpty || !globalRankedHits.isEmpty)
            if showResultsPicker {
                Section {
                    Picker("Results", selection: $showHadithKeywordResults) {
                        Text("AI Results").tag(false)
                        Text("Keyword Results").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
            }
            let keywordVisible = !showResultsPicker || showHadithKeywordResults

            if !globalAIResults.isEmpty, !showResultsPicker || !showHadithKeywordResults {
                // The keyword matches' grammar for the semantic list too: the sparkles TOTAL pill up
                // top, then one section per book with its own count - AI matches from different books
                // never read as one undifferentiated list.
                Section(header: SectionPillHeader(title: String(localized: "AI MATCHES"), count: globalAIResults.count, icon: "sparkles",
                                                  countText: SearchResultCount.grouped(globalAIResults.count, .hadith, groups: globalAIResultsGroupedByBook.count, .book))) {
                    EmptyView()
                }
                .padding(.bottom, -12)

                ForEach(globalAIResultsGroupedByBook, id: \.book.slug) { group in
                    Section(header: bookSearchSectionHeader(book: group.book, matchCount: group.hits.count)) {
                        ForEach(group.hits) { hit in
                            hitLink(hit.book, hit.data, hadith: hit.hadith) {
                                HadithRow(book: hit.book, hadith: hit.hadith, searchText: searchText, compact: true).equatable()
                            }
                        }
                    }
                }
            }

            if isGlobalSearching && globalChapterResults.isEmpty && globalHadithResults.isEmpty {
                Section {
                    LoadingRows(spoken: "Searching every collection…", symbol: "text.magnifyingglass", count: 4, ayahs: true)
                }
            }

            // The ranked lane above the book-ordered list, when it adds something the list does not: an
            // order (more matches than the page shows), a correction, a partial match, or matches the
            // exact sweep could not reach at all (a stem, a typo, words that do not touch).
            // Best Match (the filter row's order): the ranked list IS the hadith list, always shown,
            // and the book-ordered sweep under it stands down.
            let bestMatch = searchFilters.sort == .relevance && !globalRankedHits.isEmpty
            let rankedRows = bestMatch ? globalRankedHits.map { RankedHadithRow(hit: $0) } : rankedHadithSectionRows
            // Top five, then the rest (Abu, 2026-11-29: "Top 5 then the rest? Let's maybe stick to that
            // with Quran and Hadith"): beside the book-ordered list the ranked section is the best five
            // and nothing more, no Show More of its own. Under Best Match the ranked list IS the list,
            // and it pages on.
            let rankedShown = bestMatch ? min(globalRankedLimit, rankedRows.count) : min(Self.topHadithCount, rankedRows.count)
            if keywordVisible, !rankedRows.isEmpty {
                // The pill counts what can be reached (the engine keeps its best forty), with a + when
                // more matched than that: it used to print the whole tally over forty rows. The top
                // five count five.
                Section(header: SectionPillHeader(title: bestMatch ? String(localized: "MATCHING HADITHS") : String(localized: "TOP HADITH RESULTS"),
                                                  count: bestMatch ? rankedRows.count : rankedShown, icon: "magnifyingglass",
                                                  overflow: bestMatch && (globalRankedTotal > rankedRows.count || globalRankedHasMore),
                                                  countText: SearchResultCount.grouped(bestMatch ? rankedRows.count : rankedShown, .hadith,
                                                      groups: Set(rankedRows.prefix(bestMatch ? rankedRows.count : rankedShown).map { $0.hit.book.slug }).count, .book,
                                                      overflow: bestMatch && (globalRankedTotal > rankedRows.count || globalRankedHasMore)),
                                                  sortMenu: bestMatch ? hadithSortMenu : nil)) {
                    rankedHadithNotice
                    // Under Best Match this list IS the hadith list, so it carries the Search All card:
                    // every ranked row on screen, and the engine's cap lifted when more matched than it kept.
                    // The total is exact when the engine counted past its cap; under a grading or a Match
                    // rule the rows it dropped were never tested, so the total waits for the uncapped run.
                    if bestMatch, rankedRows.count > globalRankedLimit || globalRankedHasMore {
                        let rankedTotal: Int? = globalRankedHasMore && globalRankedTotal <= rankedRows.count ? nil : globalRankedTotal
                        HadithSearchAllRow(shown: min(globalRankedLimit, rankedRows.count), total: rankedTotal,
                                           isLoading: isGlobalRankingAll) {
                            globalRankedLimit = Int.max
                            if globalRankedHasMore {
                                rankedHadithLimit = Int.max
                                isGlobalRankingAll = true
                                runGlobalSearch(query: query, immediate: true)
                            }
                        }
                    }
                    ForEach(rankedRows.prefix(rankedShown)) { row in
                        let hit = row.hit
                        hitLink(hit.book, hit.data, hadith: hit.hadith) {
                            // The ranked rows paint the words the engine matched (a corrected spelling,
                            // say), or a corrected hit would show no highlight at all.
                            HadithRow(book: hit.book, hadith: hit.hadith,
                                      searchText: globalRankedHighlight.isEmpty ? searchText : globalRankedHighlight,
                                      compact: true).equatable()
                        }
                    }
                    if bestMatch, rankedRows.count > globalRankedLimit {
                        Button {
                            settings.hapticFeedback()
                            globalRankedLimit += 6
                        } label: {
                            Text("Show \(min(6, rankedRows.count - globalRankedLimit)) more")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                        .foregroundColor(settings.accentColor.color)
                    }
                }
            }

            if keywordVisible, !bestMatch, !globalHadithResults.isEmpty {
                // Grouped once per pass (2026-12-26): the header's count and the list each walked every hit.
                let resultGroups = globalHadithResultsGroupedByBook
                // The Quran search's grammar: the TOTAL pill up top, then one section per book with its
                // own count - so results from different books never read as one undifferentiated list.
                Section(header: SectionPillHeader(title: String(localized: "MATCHING HADITHS"), count: globalHadithResults.count, icon: "magnifyingglass", overflow: globalHasMoreHadiths,
                                                  countText: SearchResultCount.grouped(globalHadithResults.count, .hadith, groups: resultGroups.count, .book, overflow: globalHasMoreHadiths),
                                                  sortMenu: hadithSortMenu)) {
                    // The Search All card at the head of the list; the Load More card under it stays.
                    // The sweep stops one past its page, so the total is unknown until it has run whole.
                    if globalHasMoreHadiths {
                        HadithSearchAllRow(shown: globalHadithResults.count, isLoading: isGlobalSearching && globalHadithLimit == Int.max) {
                            globalHadithLimit = Int.max
                            runGlobalSearch(query: query, loadMore: true)
                        }
                    } else {
                        EmptyView()
                    }
                }
                .padding(.bottom, globalHasMoreHadiths ? 0 : -12)

                ForEach(resultGroups, id: \.book.slug) { group in
                    Section(header: bookSearchSectionHeader(book: group.book, matchCount: group.hits.count)) {
                        ForEach(group.hits) { hit in
                            hitLink(hit.book, hit.data, hadith: hit.hadith) {
                                HadithRow(book: hit.book, hadith: hit.hadith, searchText: searchText, compact: true).equatable()
                            }
                        }
                    }
                }

                Section {
                    HadithLoadMoreControls(label: String(localized: "hadith matches"), hasMore: globalHasMoreHadiths, limit: Binding(
                        get: { globalHadithLimit },
                        set: { newValue in
                            globalHadithLimit = newValue
                            runGlobalSearch(query: query, loadMore: true)
                        }
                    ))
                }
            }

            if !isGlobalSearching, globalSearchRanFor == query,
               globalChapterResults.isEmpty, globalHadithResults.isEmpty, globalRankedHits.isEmpty {
                // The words were searched side by side: finding them apart is one tap, the Quran
                // search's button (2026-12-13), as is the Words button above.
                let severalWordsAsPhrase = searchFilters.words == .phrase && SearchTags.terms(query) == nil
                    && query.split(whereSeparator: { $0.isWhitespace }).filter { $0.count >= 2 }.count > 1
                Section(footer: Text(searchFilters.hasSessionFilters
                                     ? "The filters above narrow this search. Reset them to search every collection."
                                     : "Searches every collection in the app.")) {
                    if severalWordsAsPhrase {
                        EmptyStateView("No hadith has these words side by side.", symbol: "text.magnifyingglass")
                        Button {
                            settings.hapticFeedback()
                            searchFilters.words = .allWords
                            // Land on what this button found: once both lists have hits the picker
                            // appears, and it would otherwise open on the AI tab.
                            showHadithKeywordResults = true
                        } label: {
                            Label("Search for All Words", systemImage: "text.word.spacing")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(settings.accentColor.color)
                        }
                        .buttonStyle(.plain)
                    } else {
                        EmptyStateView(searchFilters.hasSessionFilters ? "No chapter or hadith matches with these filters."
                                                                       : "No chapter or hadith matches in any collection.",
                                       symbol: "text.magnifyingglass", size: .page)
                    }
                    ExactLettersOffRow(isOn: $searchFilters.exactLetters)
                }
            }
        }
    }

    /// How many ranked hadiths the top section shows above the book-ordered list.
    static let topHadithCount = 5

    /// The hadith list's order beside its count (`ResultsSortMenu`): book by book, or Best Match.
    private var hadithSortMenu: ResultsSortMenu {
        ResultsSortMenu(orderTitle: String(localized: "By Book"), bestMatch: Binding(
            get: { searchFilters.sort == .relevance },
            set: { searchFilters.sort = $0 ? .relevance : .collection }
        ))
    }

    /// "ASK AI" with the sparkles glyph - the Quran search's `askAIHeader`, verbatim.
    private var hadithAskAIHeader: some View {
        SectionIconHeader(String(localized: "ASK AI"), icon: "sparkles")
    }

    /// The one-tap Ask entry: press to open the Ask AI chat with exactly what's typed as its first
    /// question - the Quran search's row, verbatim.
    private var hadithAskPromptRow: some View {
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

    /// Hadith matches bucketed per book, preserving the result order - the Quran search's
    /// `verseHitsGroupedBySurah`, for books.
    /// The ranked rows worth a section of their own (see the section comment in the results list).
    private var rankedHadithSectionRows: [RankedHadithRow] {
        guard !globalRankedHits.isEmpty else { return [] }
        let all = globalRankedHits.map { RankedHadithRow(hit: $0) }
        if globalHadithResults.isEmpty || globalRankedRelaxed || !globalRankedCorrections.isEmpty { return all }
        // Only the hadiths that match BETTER than others in the list below (`ShelfHit.lead`): an order
        // alone is no reason (Abu, 2026-11-30: "ONLY SHOW TOP RESULTS IF THERE IS A NEED"), and
        // neither is a copy of the list's own first rows.
        let better = Array(all.prefix(globalRankedLead))
        guard !better.isEmpty else { return [] }
        let shown = Set(globalHadithResults.prefix(better.count).map(\.id))
        return Set(better.map(\.id)) == shown ? [] : better
    }

    /// One line above the ranked results saying what was searched for when it was not what was typed.
    @ViewBuilder
    private var rankedHadithNotice: some View {
        if !globalRankedCorrections.isEmpty {
            let to = globalRankedCorrections.quotedWords(\.to)
            let from = globalRankedCorrections.quotedWords(\.from)
            Text("Showing results for \(to) instead of \(from).")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if globalRankedRelaxed {
            Text("No hadith carries every word. These carry the most of them.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var globalHadithResultsGroupedByBook: [(book: HadithCatalogBook, hits: [GlobalHadithHit])] {
        var order: [String] = []
        var byBook: [String: [GlobalHadithHit]] = [:]
        for hit in globalHadithResults {
            if byBook[hit.book.slug] == nil { order.append(hit.book.slug) }
            byBook[hit.book.slug, default: []].append(hit)
        }
        return order.compactMap { slug in
            guard let hits = byBook[slug], let book = hits.first?.book else { return nil }
            return (book, hits)
        }
    }

    /// The AI matches bucketed per book, in first-appearance (relevance) order - the keyword results'
    /// `globalHadithResultsGroupedByBook`, for the semantic list.
    private var globalAIResultsGroupedByBook: [(book: HadithCatalogBook, hits: [GlobalHadithHit])] {
        var order: [String] = []
        var byBook: [String: [GlobalHadithHit]] = [:]
        for hit in globalAIResults {
            if byBook[hit.book.slug] == nil { order.append(hit.book.slug) }
            byBook[hit.book.slug, default: []].append(hit)
        }
        return order.compactMap { slug in
            guard let hits = byBook[slug], let book = hits.first?.book else { return nil }
            return (book, hits)
        }
    }

    /// "SAHIH AL-BUKHARI - <arabic>  [count]" - the Quran's per-surah search header, for a book.
    private func bookSearchSectionHeader(book: HadithCatalogBook, matchCount: Int) -> some View {
        HStack(spacing: 6) {
            // The Arabic interface names the book once, by its Arabic title (Arabic has no case).
            if AppLanguage.isArabicScript {
                Text(book.displayTitle)
            } else {
                Text(book.markedTitle.uppercased())

                Text(HadithTashkeel.name(book.arabicTitle))
                    .arabicName(.caption)
            }

            Spacer()

            // How many of the hadith matches live in THIS book - the total pill sits up top.
            CountPill(count: matchCount, countText: SearchResultCount.text(matchCount, .hadith))
        }
    }

    /// A matched chapter from any book: chapter name over the book it belongs to, the
    /// chapter rows' Arabic trailing.
    private func globalChapterRow(_ hit: GlobalChapterHit) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            // In the Arabic interface the Arabic name IS the headline, so the trailing Arabic (the
            // same name again) is left out.
            HighlightedSnippet(
                source: hit.chapter.displayTitle,
                term: searchText,
                font: hit.chapter.arabicStandsAlone
                    ? HadithBookView.chapterTitleArabicFont(.subheadline) : .subheadline.weight(.semibold),
                accent: settings.accentColor.color,
                fg: .primary,
                lineLimit: 1
            )

            HStack(alignment: .firstTextBaseline) {
                Text(hit.book.displayTitle)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .layoutPriority(1)

                Spacer(minLength: 8)

                if !hit.chapter.titleIsArabic, !hit.chapter.arabic.isEmpty {
                    HighlightedSnippet(
                        source: HadithTashkeel.name(hit.chapter.arabic, term: searchText),
                        term: searchText,
                        font: settings.useFontArabic
                            ? Font.arabic(settings.nonQuranArabicFontName, size: UIFont.preferredFont(forTextStyle: .caption1).pointSize + 2)
                            : .caption,
                        accent: settings.accentColor.color,
                        fg: .secondary,
                        lineLimit: 1
                    )
                    .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                    .minimumScaleFactor(0.6)
                }
            }
        }
        .padding(.vertical, 2)
    }

    /// The bare-number sweep: gather the chapter numbered N and every hadith CITED N (standard
    /// sunnah.com numbering - "8" surfaces Sahih Muslim's 8a...8e) from every book, falling back to
    /// the internal row number for the books that carry no citations. The books are all open
    /// already (mirrors `runGlobalSearch`'s staleness-guarded apply).
    private func runGlobalNumberSearch(_ number: Int, suffix: String?) {
        globalNumberTask?.cancel()
        isNumberSearching = true

        globalNumberTask = Task {
            // Small debounce so holding a multi-digit number doesn't sweep on every intermediate value.
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard !Task.isCancelled else { return }

            var chapterHits: [GlobalChapterHit] = []
            var hadithHits: [GlobalHadithHit] = []

            for book in HadithCatalogBook.all {
                if Task.isCancelled { return }
                guard let data = HadithStore.shared.book(book) else { continue }
                // The chapter at that POSITION, the reading "bukhari 1:4" and the in-book search use
                // (five books carry an id-0 chapter, so id and position part ways there). "8a" can
                // only mean a citation, never a chapter.
                if suffix == nil, let chapter = data.chapter(atPosition: number) {
                    chapterHits.append(GlobalChapterHit(book: book, data: data, chapter: chapter))
                }
                // Citation-first: all the variants a base owns; a typed suffix narrows to that one.
                var cited = data.hadiths(citing: number)
                if let suffix {
                    cited = cited.filter { $0.citation == "\(number)\(suffix)" }
                } else if cited.isEmpty, let fallback = data.hadith(uncitedRow: number) {
                    // No citations under this number (Muwatta Malik, most of Bulugh): the internal
                    // row number is what these books show, exactly as before.
                    cited = [fallback]
                }
                for hadith in cited {
                    hadithHits.append(GlobalHadithHit(book: book, data: data, hadith: hadith))
                }
            }

            guard !Task.isCancelled else { return }
            let finalChapters = chapterHits
            let finalHadiths = hadithHits
            await MainActor.run {
                // Still the same citation on screen? (Plain apply - the search-race crash rule.)
                guard citationQuery?.base == number, citationQuery?.suffix == suffix else { return }
                globalNumberChapters = finalChapters
                globalNumberHadiths = finalHadiths
                numberSearchRanFor = number
                isNumberSearching = false
            }
        }
    }

    /// One book's share of the hadith sweep: the matching rows found from `startRow`, at most the
    /// number still needed, and whether the scan reached the end of the book.
    private struct BookScan: Sendable {
        let index: Int
        let rows: [Int]
        let complete: Bool
    }

    /// A new query (or a changed filter) invalidates the last all-books sweep and starts back at page
    /// one - then the sweep runs itself (debounced inside), the Quran search's way.
    private func restartSearch(_ text: String) {
        globalSearchTask?.cancel()
        isGlobalSearching = false
        globalChapterResults = []
        globalHadithResults = []
        globalRankedHits = []
        globalRankedTotal = 0
        globalRankedRanFor = ""
        globalRankedRelaxed = false
        globalRankedCorrections = []
        globalRankedHighlight = ""
        globalRankedLimit = 6
        rankedHadithLimit = Self.rankedHadithCap
        isGlobalRankingAll = false
        globalRankedHasMore = false
        globalRankedLead = 0
        globalHasMoreChapters = false
        globalHasMoreHadiths = false
        globalChapterLimit = 5
        globalHadithLimit = 5
        globalAllChapterHits = []
        globalHadithCursor = nil
        globalSearchRanFor = ""
        // Reset the bare-number sweep too.
        globalNumberTask?.cancel()
        isNumberSearching = false
        globalNumberChapters = []
        globalNumberHadiths = []
        numberSearchRanFor = nil
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let citation = citationQuery {
            // A bare number: only the numbered chapter/hadith sweep - the text sweep, AI, and Ask
            // are all meaningless for "10".
            runGlobalNumberSearch(citation.base, suffix: citation.suffix)
        } else {
            if query.count >= 3, HadithReferenceParser.parse(text) == nil {
                runGlobalSearch(query: query)
            }
            // AI matches ride along automatically (already-built corpora only) - the Quran
            // search's rule: AI adds understanding on top, keyword stays exhaustive below.
            runGlobalAISearch(query: text)
        }
    }

    /// The automatic all-books sweep: debounced, script-aware, and matched against the folds built
    /// into the packs - so a keystroke is a byte search, never a normalization pass over the
    /// library. Chapters are matched in full (their names ride in the eager sections). Hadiths are
    /// scanned book by book in a TaskGroup bounded to the core count, one search-block fetch per
    /// block, until one past the page is in hand; `loadMore` resumes from the cursor the last
    /// sweep left instead of re-scanning the books already shown (Performance Guide, Phase 7 step 4).
    /// `immediate` skips the typing debounce: a tap (Search All Matches under Best Match) is not a keystroke.
    private func runGlobalSearch(query: String, loadMore: Bool = false, immediate: Bool = false) {
        globalSearchTask?.cancel()
        let ranksShelf = !loadMore || globalRankedRanFor != query || isGlobalRankingAll
        isGlobalSearching = true

        // "Load all" sets a limit to Int.max - clamped here so the one-past-the-cap arithmetic below
        // (`cap + 1`) can't overflow and trap.
        let chapterCap = min(globalChapterLimit, Int.max - 1)
        let hadithCap = min(globalHadithLimit, Int.max - 1)
        // Folded exactly as the packs' text was folded (punctuation stripped, script-aware), so
        // "aishah" finds "'A'ishah" - one fold of the query, then byte compares from here on.
        let folded = HadithFold.query(query)
        // A chapter's name carries every term between commas, or the query as typed.
        let chapterNeedles = SearchTags.terms(query)?.map { HadithFold.query($0) } ?? [folded]
        // The filters in force for THIS sweep: the chosen books are the whole library it sees (so the
        // Load More cursor stays an index into the same list), the words become needles with the
        // Match rule's word edges, and the grading (plus Exact's letters) is a row test run on text
        // matches only.
        let filters = searchFilters
        let books = HadithCatalogBook.all.filter(filters.includes)
        let needles = filters.needles(for: query)
        // The ranked lane's cap: forty, or everything once Search All lifted it (clamped to the shelf
        // below, never Int.max: the engine's heap reserves its capacity).
        let rankedLimit = rankedHadithLimit
        let sweepChapters = filters.shows(.chapters)
        let sweepHadiths = filters.shows(.hadiths)
        let existingHits = loadMore ? globalHadithResults : []
        let cursor = loadMore ? globalHadithCursor : nil
        let knownChapters = loadMore ? globalAllChapterHits : []
        // One past the cap: the extra hit is what makes "hasMore" true, and its row is the cursor.
        let needed = max(1, hadithCap + 1 - existingHits.count)
        let maxConcurrent = max(1, min(4, ProcessInfo.processInfo.activeProcessorCount))

        globalSearchTask = Task {
            // Debounce: typing restarts this task, so only a settled query pays for the sweep. A Load
            // More or a Search All is a tap, not a keystroke: it goes straight to the scan.
            if !loadMore, !immediate {
                try? await Task.sleep(nanoseconds: 350_000_000)
                guard !Task.isCancelled else { return }
            }

            // The books, opened (a dictionary hit each after the shelf sweep; a search typed before
            // the sweep reaches a book opens it off-main here instead of on this actor).
            var opened: [(book: HadithCatalogBook, data: HadithBookData)?] = []
            opened.reserveCapacity(books.count)
            for book in books {
                if Task.isCancelled { return }
                opened.append(await HadithStore.shared.openOffMain(book).map { (book, $0) })
            }
            let library = opened

            // Chapters: the whole shelf, off-main, in one pass. Under the Bookmarks button, only the
            // chapters holding a bookmark (the Quran search's surah list keeps to the surahs holding one).
            var chapterHits = knownChapters
            if !loadMore, sweepChapters {
                let heldTo = library.map { entry in entry.flatMap { filters.bookmarkedChapters(for: $0.book, data: $0.data) } }
                let letters = filters.letters(for: query)
                let matched = await Task.detached(priority: .userInitiated) { () -> [(Int, [HadithBookData.Chapter])] in
                    var found: [(Int, [HadithBookData.Chapter])] = []
                    for (index, entry) in library.enumerated() {
                        guard let entry else { continue }
                        let chapters = entry.data.chapters.filter { chapter in
                            (heldTo[index]?.contains(chapter.id) ?? true)
                                && chapterNeedles.allSatisfy { entry.data.matches(chapter, $0) }
                                && (letters?.hold(in: chapter.arabic + " " + chapter.english) ?? true)
                        }
                        if !chapters.isEmpty { found.append((index, chapters)) }
                    }
                    return found
                }.value
                guard !Task.isCancelled else { return }
                for (index, chapters) in matched {
                    guard let entry = library[index] else { continue }
                    for chapter in chapters {
                        chapterHits.append(GlobalChapterHit(book: entry.book, data: entry.data, chapter: chapter))
                    }
                }
                // The page shows five: the chapter NAMED for the query leads, across the shelf, instead
                // of the first five that mention it in catalog order. Ties keep that order.
                chapterHits = SearchRank.sorted(chapterHits, by: query) { [$0.chapter.english, $0.chapter.arabic] }
            }

            // Hadiths: books from the cursor onward, `maxConcurrent` at a time, in catalog order.
            // Each child stops at `needed` hits; the group stops adding books once the assembled
            // contiguous prefix already covers the page.
            let startBook = cursor?.book ?? 0
            let startRow = cursor?.row ?? 0
            let scans: [Int: BookScan] = await withTaskGroup(of: BookScan.self) { group in
                var results: [Int: BookScan] = [:]
                var next = startBook
                var prefixEnd = startBook
                var assembled = 0

                func addNext() {
                    guard sweepHadiths else { return }
                    while next < library.count {
                        let index = next
                        next += 1
                        guard let entry = library[index] else { continue }
                        let from = index == startBook ? startRow : 0
                        let data = entry.data
                        let accept = filters.rowTest(for: entry.book, data: data, query: query)
                        group.addTask {
                            let rows = data.matchingRows(in: from..<data.hadiths.count, queries: needles.queries,
                                                         requireAll: needles.requireAll, limit: needed,
                                                         rule: needles.rule, accept: accept, part: filters.part)
                            return BookScan(index: index, rows: rows, complete: rows.count < needed)
                        }
                        return
                    }
                }
                for _ in 0..<maxConcurrent { addNext() }

                for await scan in group {
                    results[scan.index] = scan
                    var covered = false
                    while let done = results[prefixEnd] {
                        assembled += done.rows.count
                        prefixEnd += 1
                        if assembled >= needed { covered = true; break }
                    }
                    if covered || Task.isCancelled {
                        group.cancelAll()
                        break
                    }
                    addNext()
                }
                return results
            }
            guard !Task.isCancelled else { return }

            // Assemble in catalog order, stopping one past the cap. That overflow hit is NOT shown;
            // its row is the cursor, so the next Load More re-finds it first (a cursor one row past
            // it silently dropped one hadith per page - caught by the `-hadithLoadMore` check).
            var newHits: [GlobalHadithHit] = []
            var nextCursor: (book: Int, row: Int)? = nil
            assembly: for index in startBook..<library.count {
                guard let entry = library[index] else { continue }
                guard let scan = scans[index] else { break }
                for row in scan.rows {
                    newHits.append(GlobalHadithHit(book: entry.book, data: entry.data, hadith: entry.data.hadiths[row]))
                    if newHits.count >= needed {
                        nextCursor = (index, row)
                        break assembly
                    }
                }
                guard scan.complete else { break }
            }
            let hasMore = newHits.count >= needed
            let shownNew = Array(newHits.prefix(needed - 1))
            let finalHadiths = existingHits + shownNew
            let finalChapters = chapterHits
            let resumeCursor = hasMore ? nextCursor : nil

            // Warm what the result rows are about to read, OFF main: the text blocks behind the
            // shown hits (each a ~130 ms LZMA inflate that used to run inside this task on the main
            // actor), then the highlight folds and the cross-language spans for those texts.
            // The first screens before the list is handed over (2026-12-26): after Search All the new hits
            // are every match on the shelf, and the list waited for each of their blocks to be unpacked.
            // The next ones are unpacked and folded behind it.
            let warmHits = Array(shownNew.prefix(20))
            let foldHits = Array(shownNew.prefix(220))
            await withTaskGroup(of: Void.self) { group in
                var seen = Set<String>()
                for hit in warmHits {
                    guard let block = hit.data.pack.textBlockIndex(ofRow: hit.hadith.row),
                          seen.insert("\(hit.book.slug)#\(block)").inserted else { continue }
                    let row = hit.hadith.row
                    let data = hit.data
                    group.addTask(priority: .userInitiated) {
                        data.prewarmText(rows: row..<(row + 1))
                    }
                }
            }
            guard !Task.isCancelled else { return }
            Task.detached(priority: .utility) {
                for hit in foldHits {
                    let strings = hit.hadith.allText
                    HighlightedSnippet.prewarmNormalization(of: [strings.arabic, strings.text, strings.narrator])
                    HadithRow.prewarmCrossLanguageSpans(query: query, text: strings)
                }
            }

            await MainActor.run {
                guard query == searchText.trimmingCharacters(in: .whitespacesAndNewlines), filters == searchFilters else { return }
                // Plain apply: the AI pipeline and this sweep land in separate passes, and an animated
                // structural diff racing another is the collection-view assertion crash the Quran
                // search hit (type/delete/type).
                globalAllChapterHits = finalChapters
                globalChapterResults = Array(finalChapters.prefix(chapterCap))
                globalHadithResults = finalHadiths
                globalHasMoreChapters = finalChapters.count > chapterCap
                globalHasMoreHadiths = hasMore
                globalHadithCursor = resumeCursor
                globalSearchRanFor = query
                isGlobalSearching = false
                #if DEBUG
                if RenderCounter.enabled {
                    let refs = finalHadiths.map { "\($0.book.slug):\($0.hadith.idInBook)" }.joined(separator: " ")
                    NSLog("HADITH SWEEP %@ loadMore=%d chapters=%d hadiths=%d hasMore=%d cursor=%@ [%@]",
                          query, loadMore ? 1 : 0, finalChapters.count, finalHadiths.count, hasMore ? 1 : 0,
                          resumeCursor.map { "\($0.book)/\($0.row)" } ?? "none", refs)
                }
                #endif
                // A settled query that actually FOUND something joins the recent-searches chips - the
                // Quran search history's rule, minus the noise of dead-end queries.
                if !finalChapters.isEmpty || !finalHadiths.isEmpty {
                    persistHadithSearchHistoryIfNeeded(query)
                }
            }

            // The ranked lane, after the exact page has landed so the list never waits on it: every
            // book scored word by word, strict pass then relaxed (see HadithRankedSearch). Skipped on
            // Load More, which only extends the exact list, once the lane has answered this query.
            guard ranksShelf, sweepHadiths else { return }
            let books = library.compactMap { $0 }
            // A grading, and a Match rule's word edges, are tested AFTER the ranking (the grading
            // reads text blocks, and the ranking offers thousands of rows): keep a deeper list, then
            // cut it to the forty (or to everything, after Search All) that pass.
            let shelfRows = books.reduce(0) { $0 + $1.data.hadiths.count }
            let keptAfterGrading = max(1, min(rankedLimit, shelfRows))
            let narrowsRanked = filters.narrowsRows || filters.match != .contains || SearchTags.terms(query) != nil
            let cap = narrowsRanked ? max(1, min(keptAfterGrading * 5, shelfRows)) : keptAfterGrading
            let reduced = AppPerformance.shouldAvoidBroadPrewarm
            // The reduced tier runs the lane only where the exact list cannot answer alone: two or
            // more words, or a single word the sweep found nothing for (a likely typo).
            // Typed tashkeel is the ranked lane's to answer (`TashkeelRank`), so that tier runs it too.
            if reduced, filters.sort != .relevance, !finalHadiths.isEmpty || !finalChapters.isEmpty,
               query.split(whereSeparator: { $0.isWhitespace }).count < 2, !TashkeelRank.carriesMarks(query) { return }
            let scan = Task.detached(priority: reduced ? .utility : .userInitiated) { () -> (top: [HadithRankedSearch.ShelfHit], total: Int, relaxed: Bool, query: HadithRankedSearch.Query, hasMore: Bool, lead: Int)? in
                #if DEBUG
                let vocabStarted = DispatchTime.now().uptimeNanoseconds
                #endif
                // The typo vocabulary first (a file read; on a fresh install the post-reveal schedule
                // walks the packs for it, and a search before that walks them here), so the first
                // search of a session corrects spelling like every later one.
                HadithVocabulary.shared.buildIfNeeded(books: books.map(\.data))
                #if DEBUG
                let vocabMs = Double(DispatchTime.now().uptimeNanoseconds - vocabStarted) / 1_000_000
                let rankStarted = DispatchTime.now().uptimeNanoseconds
                #endif
                guard !Task.isCancelled,
                      let parsed = HadithRankedSearch.parse(query, vocabulary: HadithVocabulary.shared) else { return nil }
                #if DEBUG
                let parseMs = Double(DispatchTime.now().uptimeNanoseconds - rankStarted) / 1_000_000
                #endif
                // One pass over the library (see `HadithRankedSearch.rankShelf`): the rows carrying
                // every word, or, when none does, the ones carrying the most of them, the best `cap`.
                let shelf = HadithRankedSearch.rankShelf(books: books, query: parsed, cap: cap,
                                                         marked: TashkeelRank.Query(query), part: filters.part)
                let relaxed = shelf.relaxed
                #if DEBUG
                if RenderCounter.enabled {
                    NSLog("RANKED hadith %.1f ms (strict %d, partial %d, relaxed %d, parse %.1f ms, vocab %.1f ms)",
                          Double(DispatchTime.now().uptimeNanoseconds - rankStarted) / 1_000_000,
                          shelf.strictCount, shelf.partialCount, relaxed ? 1 : 0, parseMs, vocabMs)
                }
                #endif
                var top = shelf.top
                var total = shelf.total
                // The engine kept its best `cap`: what it dropped was never tested below.
                var hasMore = shelf.total > shelf.top.count
                if narrowsRanked {
                    // One row test per book, built once: the word-edge re-check, the grading, Exact's letters.
                    let tests = books.map { filters.rankedRowTest(for: $0.book, data: $0.data, query: query) }
                    let passed = top.filter { item in tests[item.bookIndex]?(item.row) ?? true }
                    hasMore = hasMore || passed.count > keptAfterGrading
                    top = Array(passed.prefix(keptAfterGrading))
                    total = passed.count
                }
                return (top, total, relaxed, parsed, hasMore, top.prefix { $0.lead }.count)
            }
            let outcome = await withTaskCancellationHandler(operation: { await scan.value },
                                                            onCancel: { scan.cancel() })
            guard !Task.isCancelled else { return }
            guard let ranked = outcome else {
                // Nothing to rank: the Search All spinner must not wait for a list that never comes.
                await MainActor.run {
                    isGlobalRankingAll = false
                    globalRankedRanFor = query
                }
                return
            }
            let parsed = ranked.query
            let rankedHits: [GlobalHadithHit] = ranked.top.compactMap { item in
                let entry = books[item.bookIndex]
                guard entry.data.hadiths.indices.contains(item.row) else { return nil }
                return GlobalHadithHit(book: entry.book, data: entry.data, hadith: entry.data.hadiths[item.row])
            }
            // Warm the first two screens of ranked rows off-main (the cache dedupes the blocks), the
            // way the sweep warms its page; the List realizes more rows than are visible.
            let warmRanked = Array(rankedHits.prefix(20))
            await withTaskGroup(of: Void.self) { group in
                for hit in warmRanked where hit.hadith.row >= 0 {
                    let row = hit.hadith.row
                    let data = hit.data
                    group.addTask(priority: .userInitiated) {
                        data.prewarmText(rows: row..<(row + 1))
                    }
                }
            }
            guard !Task.isCancelled else { return }
            let highlight = parsed.highlightQuery
            Task.detached(priority: .utility) {
                for hit in warmRanked {
                    let strings = hit.hadith.allText
                    HighlightedSnippet.prewarmNormalization(of: [strings.arabic, strings.text, strings.narrator])
                    HadithRow.prewarmCrossLanguageSpans(query: highlight, text: strings)
                }
            }
            await MainActor.run {
                guard query == searchText.trimmingCharacters(in: .whitespacesAndNewlines), filters == searchFilters else { return }
                globalRankedHits = rankedHits
                globalRankedTotal = ranked.total
                globalRankedRelaxed = ranked.relaxed
                globalRankedCorrections = parsed.corrections
                globalRankedHighlight = parsed.highlightQuery
                globalRankedHasMore = ranked.hasMore
                globalRankedLead = ranked.lead
                globalRankedRanFor = query
                isGlobalRankingAll = false
                if !rankedHits.isEmpty { persistHadithSearchHistoryIfNeeded(query) }
                #if DEBUG
                if RenderCounter.enabled {
                    let refs = rankedHits.map { "\($0.book.slug):\($0.hadith.idInBook)" }.joined(separator: " ")
                    NSLog("RANKED hadith refs %@ total=%d relaxed=%d [%@]", query, ranked.total, ranked.relaxed ? 1 : 0, refs)
                }
                #endif
            }
        }
    }

    // MARK: Search history (the Quran tab's chips, for hadith)

    private func persistHadithSearchHistoryIfNeeded(_ rawQuery: String) {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else { return }
        // Avoid repeatedly writing the same query while the user is editing.
        if lastSavedSearchQuery.caseInsensitiveCompare(trimmed) == .orderedSame { return }
        settings.addHadithSearchHistory(trimmed)
        lastSavedSearchQuery = trimmed
    }

    // (The chips row itself is the shared `HadithSearchHistoryChips` - one component for the tab root
    // and the book view, so the two search bars read identically.)

    // MARK: Bookmarks

    private static func bookmarkKey(_ bookmark: HadithBookmark) -> String { "\(bookmark.slug)|\(bookmark.idInBook)" }
    private static func spokenName(_ bookmark: HadithBookmark) -> String {
        (HadithCatalogBook.bySlug[bookmark.slug]?.englishTitle ?? "") + " \(bookmark.idInBook)"
    }

    private var bookmarksSection: some View {
        Section(header: SectionPillHeader(
            title: String(localized: "BOOKMARKS"),
            count: store.bookmarks.count,
            icon: "bookmark.fill",
            accentTitle: true,
            isExpanded: $showHadithBookmarks,
            onShuffle: store.bookmarks.isEmpty ? nil : {
                if let random = store.bookmarks.randomElement() {
                    pushedReference = random
                }
            },
            // The Quran tab's magnifier: a search held to the bookmarks.
            onSearch: { startBookmarkSearch() },
            selectButton: SavedSelectButton(.hadiths, ids: userData.bookmarksInCollectionOrder.map(Self.bookmarkKey))
        )) {
            if showHadithBookmarks {
                // Every bookmark lives right here, Quran-bookmark style - no capped preview with a
                // "View All" push, and no folders above them: bookmarks ARE the filing system
                // (Abu, 2026-09-07). In grid mode they render as tiles, like the Quran's bookmark grid.
                // In collection order, book by book in the shelf's order, the way the Quran tab lists
                // its bookmarks in mushaf order (2026-12-13; newest first until then).
                let bookmarks = userData.bookmarksInCollectionOrder
                if showsGrid {
                    // Chunked non-lazy rows (`tileGridChunk`): a lazy grid in a List row can answer a
                    // different height on each self-sizing pass, which iOS 26 traps on.
                    let chunk = tileGridChunk(columns: gridColumns.count)
                    ForEach(Array(stride(from: 0, to: bookmarks.count, by: chunk)), id: \.self) { start in
                        SummaryTileGrid(columns: gridColumns.count) {
                            ForEach(bookmarks[start..<min(start + chunk, bookmarks.count)]) { bookmark in
                                HadithBookmarkGridTile(bookmark: bookmark, ringsReading: usesColumnNavigation) {
                                    pushedReference = bookmark
                                }
                                .equatable()
                                .picksSaved(.hadiths, id: Self.bookmarkKey(bookmark), name: Self.spokenName(bookmark), isTile: true)
                            }
                        }
                        .tileGridChunkRow(start: start, count: bookmarks.count, chunk: chunk)
                    }
                } else {
                    ForEach(bookmarks) { bookmark in
                        HadithBookmarkRow(bookmark: bookmark)
                            .equatable()
                            .picksSaved(.hadiths, id: Self.bookmarkKey(bookmark), name: Self.spokenName(bookmark))
                    }
                }
            }
        }
    }

    /// Removal only needs the identity fields; the store matches on slug + idInBook.
    private func placeholderHadith(for bookmark: HadithBookmark) -> HadithBookData.Hadith? {
        HadithBookData.Hadith(
            id: -1, idInBook: bookmark.idInBook, chapterId: -1,
            arabic: "", english: HadithBookData.Hadith.EnglishText(narrator: "", text: "")
        )
    }

    // MARK: Catalog sections

    /// A catalog section rendered as a grid of tiles or a list of rows, per the app-wide `gridMode`,
    /// under the shared counted header. Pass `isExpanded` (plus the star icon and accent) for the
    /// collapsible favorites treatment the Quran tab uses. A group of the shelf is its name alone since 2026-12-24, as
    /// SURAHS is: how many books it holds is in plain sight under it.
    @ViewBuilder
    private func bookSection(
        title: String,
        books: [HadithCatalogBook],
        icon: String? = nil,
        accentTitle: Bool = false,
        isExpanded: Binding<Bool>? = nil,
        plainHeader: Bool = false,
        shuffle: Bool = true,
        footer: String? = nil,
        saved: SavedKind? = nil
    ) -> some View {
        let header = plainHeader ? AnyView(SectionIconHeader(title, icon: icon ?? "books.vertical")) : AnyView(SectionPillHeader(
            title: title,
            count: books.count,
            icon: icon,
            accentTitle: accentTitle,
            isExpanded: isExpanded,
            // The SurahsHeader shuffle, for books: open a random one from this section.
            onShuffle: shuffle ? {
                if let random = books.randomElement() {
                    pushedBook = random
                }
            } : nil,
            countText: icon == "magnifyingglass" ? SearchResultCount.text(books.count, .book) : nil,
            selectButton: saved.map { SavedSelectButton($0, ids: books.map(\.slug)) }
        ))
        // The Quran surah list's shape (and the chapter list's): the header stands alone, then each
        // book is its OWN Section - separate glass cards with compact spacing between them.
        Section(header: header) { }
            .padding(.bottom, -12)

        if isExpanded?.wrappedValue ?? true {
            if showsGrid {
                Section {
                    // Centered: a book tile is short labels (Abu, 2026-10-05). The BOOKMARK grid above
                    // keeps .leading - those tiles carry hadith prose.
                    // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different
                    // height on each self-sizing pass, which iOS 26 traps on.
                    SummaryTileGrid(columns: gridColumns.count) {
                        ForEach(books) { book in
                            bookGridTile(book)
                                .picksSaved(saved, id: book.slug, name: book.englishTitle, isTile: true)
                        }
                    }
                    .padding(.vertical, 4)
                } footer: {
                    if let footer { Text(footer) }
                }
            } else {
                ForEach(books) { book in
                    Section {
                        bookLink(book) {
                            bookRow(book)
                        }
                        .picksSaved(saved, id: book.slug, name: book.englishTitle)
                        // iPad/Mac: the book the detail column is reading keeps its bed, the same
                        // promise the grid tiles' ring makes (2026-10-05). The row's whole cell, from a
                        // modifier that alone observes the selection, so a chapter pick never
                        // re-renders the catalog (see `HadithReadingRowHighlight`).
                        .modifier(HadithReadingRowHighlight(slug: book.slug, isActive: usesColumnNavigation))
                        .contextMenu { bookContextMenu(book) }
                        // The surah rows' swipe language: icon-only. Favorite on the leading edge (after
                        // a search result's Scroll Down), scroll-to on the trailing edge.
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            if !searchText.isEmpty { ScrollDownButton { pendingScrollToBookSlug = book.slug } }

                            Button {
                                settings.hapticFeedback()
                                withAnimation(.easeInOut) { store.toggleFavoriteOrConfirm(book) }
                            } label: {
                                Label(store.isFavorite(book.slug) ? "Unfavorite Book" : "Favorite Book", systemImage: store.isFavorite(book.slug) ? "star.fill" : "star")
                            }
                            .tint(settings.accentColor.color)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button {
                                settings.hapticFeedback()
                                pendingScrollToBookSlug = book.slug
                            } label: {
                                Label("Scroll Down", systemImage: "arrow.down.circle")
                            }
                            .tint(.secondary)
                        }
                        .id("hadith-book-\(book.slug)")
                    } footer: {
                        // Under the group's last book only: the cards above stay one card apart.
                        if let footer, book.id == books.last?.id { Text(footer) }
                    }
                }
            }
        }
    }

    /// "The app holds 77,039 hadiths in 17 books.", under the last group of books (Abu, 2026-11-29: "Can you
    /// mention somewhere how many total Hadiths the app has"). Counted from the attribution file's row
    /// counts, which its tests hold to each book's own count, so no book is opened for it.
    private var shelfTotalLine: String? {
        let index = HadithAttributionIndex.shared
        guard index.isBundled else { return nil }
        let books = HadithCatalogBook.all
        let hadiths = books.reduce(0) { $0 + (index.rowCount(slug: $1.slug) ?? 0) }
        guard hadiths > 0 else { return nil }
        return String(localized: "The app holds \(hadiths.formatted()) hadiths in \(books.count) books.")
    }

    @ViewBuilder
    private func bookContextMenu(_ book: HadithCatalogBook) -> some View {
        let isFavorite = store.isFavorite(book.slug)
        MenuRow(book.displayTitle) {
            MenuRowToggle(String(localized: "Favorite"), systemImage: isFavorite ? "star.fill" : "star", isOn: isFavorite) {
                withAnimation(.easeInOut) { store.toggleFavoriteOrConfirm(book) }
            }
            MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up") {
                AppLinkShare.share(bookShare(book))
            }
            MenuRowButton(String(localized: "Full Screen"), systemImage: "arrow.up.left.and.arrow.down.right") {
                FocusOverlayPresenter.shared.present(.hadithBook(book))
            }
        }

        Button {
            settings.hapticFeedback()
            pendingScrollToBookSlug = book.slug
        } label: {
            Text("Scroll To Book")
            Image(systemName: "arrow.down.circle")
        }

    }

    /// Sharing a BOOK sends its identity and story, not megabytes of text.
    private func bookShare(_ book: HadithCatalogBook) -> PageShare {
        let name = book.name
        let fullTitle = String(localized: "Full title: \(HadithTashkeel.sentName(name.fullArabic))")
        var share = FocusItem.hadithBook(book).pageShare
        share.source = "\(book.displayAuthor) (\(book.eraShort))"
        share.words = { PageShare.opening(of: book.longDescription) }
        // The Arabic interface shares the book in Arabic, without the English meaning and transliteration.
        share.text = {
            AppLanguage.isArabicScript ? "\(fullTitle)\n\n\(book.longDescription)"
                : "\u{201C}\(name.meaning)\u{201D}\n\n\(fullTitle)\n\(name.fullTransliteration)\n\u{201C}\(name.fullMeaning)\u{201D}\n\n\(book.longDescription)"
        }
        return share
    }

    /// "97 Ch • 7,277 Ha" - the book's SHAPE (chapters and hadiths). The surah rows lead with ayah
    /// counts; books do the same. Chapters, then hadiths - the one order every hadith surface uses.
    /// When the book was compiled, dated the classical way by its compiler's death ("d. 256 AH"),
    /// under the counts on a list row and a grid tile alike, so the shelf reads in time. One date: his
    /// birth and the CE years are on the book's page (`HadithCatalogBook.eraShort`).
    ///
    /// Neither caption shrinks (Abu, 2026-12-10: "it's chopped"). A line too long for its tile or
    /// row breaks at its separator instead, one half under the other (`bookCaption`).
    private func bookEraLabel(_ book: HadithCatalogBook, alignment: HorizontalAlignment = .leading) -> some View {
        HStack(spacing: 3) {
            Image(systemName: "calendar")
                .imageScale(.small)
            Text(verbatim: book.eraShort)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption2)
        .monospacedDigit()
        .foregroundColor(.secondaryOnGlass)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(book.eraAccessibilityLabel)
    }

    /// The counts under a book's title (see `bookEraLabel` for why it never shrinks).
    private func bookCountsLabel(_ counts: (chapters: Int, hadiths: Int), alignment: HorizontalAlignment = .leading) -> some View {
        bookCaption(bookCountsLine(counts), separator: " • ", alignment: alignment)
            .font(.caption2)
            .foregroundColor(.secondaryOnGlass)
            .monospacedDigit()
    }

    /// `line` on one line while it fits, and otherwise its two halves (split at `separator`, which
    /// is then left out) a line each; a line without the separator wraps where it must.
    private func bookCaption(_ line: String, separator: String, alignment: HorizontalAlignment) -> some View {
        let halves = line.components(separatedBy: separator)
        let textAlignment: TextAlignment = alignment == .center ? .center : .leading
        return ViewThatFits(in: .horizontal) {
            Text(line)
                .lineLimit(1)
            if halves.count == 2 {
                VStack(alignment: alignment, spacing: 0) {
                    Text(halves[0])
                    Text(halves[1])
                }
                .multilineTextAlignment(textAlignment)
            } else {
                Text(line)
                    .multilineTextAlignment(textAlignment)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func arabicTitleFont(_ style: UIFont.TextStyle, bump: CGFloat) -> Font {
        settings.useFontArabic
            ? Font.arabic(settings.nonQuranArabicFontName, size: UIFont.preferredFont(forTextStyle: style).pointSize + bump)
            : Font(UIFont.preferredFont(forTextStyle: style))
    }

    /// The SurahRow number pill's width: enough for a two-digit number in headline type.
    private var bookBadgeWidth: CGFloat {
        // Measured once per text size, not once per book row (2026-12-26).
        BadgeWidthCache.width(template: "100")
    }

    /// The SurahRow number pill, for a book: full row height, tinted when favorited, and the tap
    /// itself toggles the favorite - the same conditional-glass control the surah list has.
    @ViewBuilder
    private func bookNumberPill(_ book: HadithCatalogBook) -> some View {
        let favorite = store.isFavorite(book.slug)
        // The Quran's continue-reading grammar: a book badge (no tint) marks where you left off.
        let isLastRead = store.lastRead?.slug == book.slug
        ZStack(alignment: .topTrailing) {
            Text("\(book.number)")
                .font(.caption.weight(.bold))
                .foregroundColor(settings.accentColor.color)
                .frame(width: bookBadgeWidth)
                .frame(maxHeight: .infinity)
                .contentSurface(
                    useColor: favorite ? 0.3 : nil,
                    customTint: favorite ? settings.accentColor.color : nil,
                    inRow: true
                )
                .onTapGesture {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { store.toggleFavoriteOrConfirm(book) }
                }
                .accessibilityLabel("Book \(book.number)\(isLastRead ? String(localized: ", last read") : "")")

            if favorite {
                Image(systemName: "star.fill")
                    .font(.caption2)
                    .foregroundStyle(settings.accentColor.color)
                    .padding(4)
                    .offset(x: 8, y: -6)
            } else if isLastRead {
                Image(systemName: "book.fill")
                    .font(.caption2)
                    .foregroundStyle(settings.accentColor.color)
                    .padding(4)
                    .offset(x: 8, y: -6)
            }
        }
        .padding(.vertical, {
            if #available(iOS 26, *) { 0 } else { 8 }
        }())
    }

    /// The SurahRow, for a book (2026-10-26, the Quran/Hadith consistency pass): the number pill,
    /// the title over its caption lines (the counts, then the era, in the surah row's glass
    /// secondary), and at the trailing edge the Arabic name in the primary colour with its number
    /// beside it in the accent. Until then the counts were two glass chips and the Arabic name was
    /// painted in the accent, so the two catalogs read as two apps.
    private func bookRow(_ book: HadithCatalogBook) -> some View {
        HStack(alignment: .center) {
            bookNumberPill(book)
                .padding(.trailing, 2)

            VStack(alignment: .leading, spacing: 2) {
                // Two lines reserved for the title, so "Forty Hadith Qudsi" never stacks a word per line.
                // The Arabic interface titles the row by its Arabic name and drops the trailing Arabic
                // column below (the same name twice).
                // A third line before any shrinking, and then only a little (2026-12-10).
                HighlightedSnippet(
                    source: book.displayTitle,
                    term: searchText,
                    font: .subheadline.weight(.semibold),
                    accent: settings.accentColor.color,
                    fg: .primary,
                    lineLimit: 3
                )
                .minimumScaleFactor(0.85)

                if let counts = store.counts(for: book) {
                    bookCountsLabel(counts)
                }

                bookEraLabel(book)
            }
            .layoutPriority(1)
            .frame(maxWidth: .infinity, alignment: .leading)

            if !AppLanguage.isArabicScript {
                HStack(spacing: 6) {
                    HighlightedSnippet(
                        source: HadithTashkeel.name(book.arabicTitle, term: searchText),
                        term: searchText,
                        font: arabicTitleFont(.title3, bump: 0),
                        accent: settings.accentColor.color,
                        fg: .primary,
                        lineLimit: 2
                    )
                    .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                    .multilineTextAlignment(.trailing)

                    bookArabicNumber(book, style: .title3)
                }
                .minimumScaleFactor(0.5)
                .padding(.leading, 8)
            }
        }
        .contentShape(Rectangle())
    }

    /// The book's number in Arabic-Indic digits beside its Arabic name, the surah row's ornament
    /// (the Arabic face draws the digits in the end-of-ayah ring, as the chapter tiles have it).
    private func bookArabicNumber(_ book: HadithCatalogBook, style: UIFont.TextStyle) -> some View {
        // The chapter rows' rule: a number past the face's medallions takes the system face.
        let plainDigits = settings.useFontArabic && !ArabicNumberFace.draws(book.number, in: settings.nonQuranArabicFontName)
        return Text(arabicNumberString(from: book.number))
            .font(settings.useFontArabic && !plainDigits
                ? Font.arabic(settings.nonQuranArabicFontName, size: UIFont.preferredFont(forTextStyle: style).pointSize + 2)
                : Font(UIFont.preferredFont(forTextStyle: style)).weight(.semibold))
            .arabicFontDesign(custom: settings.islamUsesCustomArabicFace && !plainDigits)
            .foregroundColor(settings.accentColor.color)
            .layoutPriority(1)
    }

    /// "97 Chapters • 7,277 Hadiths": the surah row's "286 Ayahs" line, for a book.
    private func bookCountsLine(_ counts: (chapters: Int, hadiths: Int)) -> String {
        let chapters = counts.chapters == 1 ? String(localized: "1 Chapter") : String(localized: "\(counts.chapters) Chapters")
        return String(localized: "\(chapters) • \(counts.hadiths.formatted()) Hadiths")
    }

    /// A compact tile in the 99-Names style: Arabic, English, and the number stacked centered - a
    /// Button that pushes through the hidden `pushedBook` link, so no List chevron ever appears.
    private func bookGridTile(_ book: HadithCatalogBook) -> some View {
        GridTileMenu {
            settings.hapticFeedback()
            pushedBook = book
        } menu: {
            bookContextMenu(book)
        } label: {
            // The surah grid tile's lines (2026-10-26): the Arabic name in the primary colour with
            // its number beside it, "1: Sahih al-Bukhari" with the number in the accent, then the
            // counts and the era in the glass secondary. CENTERED, every line, like every short-label
            // tile (Abu, 2026-10-05).
            VStack(alignment: .center, spacing: 2) {
                HStack(spacing: 4) {
                    bookArabicNumber(book, style: .subheadline)

                    HighlightedSnippet(
                        source: HadithTashkeel.name(book.arabicTitle, term: searchText),
                        term: searchText,
                        font: arabicTitleFont(.title3, bump: 0),
                        accent: settings.accentColor.color,
                        fg: .primary,
                        lineLimit: 2
                    )
                    .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                }
                // A second line before any shrinking: on one line a long name shrank to half
                // beside full-size neighbours and still cut ("صحيح البخ..."; 2026-12-10).
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                // A favorite's star sits in the trailing corner, so this line alone needs room for it,
                // taken from both edges to keep it on the tile's true centre.
                .padding(.horizontal, store.isFavorite(book.slug) ? 20 : 0)

                if !AppLanguage.isArabicScript {
                    // One run, number and title: a two-line title ("The Forty Hadith of Imam Nawawi")
                    // keeps its number on the first line instead of beside a centred block.
                    HighlightedSnippet(
                        source: book.markedTitle,
                        term: searchText,
                        font: .subheadline.weight(.semibold),
                        accent: settings.accentColor.color,
                        fg: .primary,
                        leadingPrefix: "\(book.number). ",
                        leadingPrefixFont: .subheadline.monospacedDigit().weight(.bold),
                        leadingPrefixColor: settings.accentColor.color,
                        lineLimit: 3
                    )
                    .multilineTextAlignment(.center)
                    .leftToRightContent()
                    // A third line before any shrinking ("The Forty Hadith of Imam Nawawi" came out
                    // smaller than "Forty Hadith Qudsi" beside it; 2026-12-10).
                    .minimumScaleFactor(0.85)
                }

                // Both numbers, a line each where the tile is too narrow for one (Abu, 2026-12-24).
                if let counts = store.counts(for: book) {
                    bookCountsLabel(counts, alignment: .center)
                }

                bookEraLabel(book, alignment: .center)

                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.center)
            // Every tile in a row takes the row's height (`SummaryTileGrid`), as the surah tiles do.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            // iPad/Mac: the book the detail column is reading wears the sidebar's ring.
            .overlay {
                if usesColumnNavigation { HadithReadingRing(slug: book.slug) }
            }
        }
        .contentSurface(
            clear: !store.isFavorite(book.slug),
            rectangle: true,
            useColor: store.isFavorite(book.slug) ? 0.25 : nil,
            customTint: store.isFavorite(book.slug) ? settings.accentColor.color : nil,
            inRow: true
        )
        // OUTSIDE the menu's label, so the star's own tap target does not fight the long press that
        // opens it (see `GridTileMenu`).
        .gridFavoriteStar(
            isFavorite: store.isFavorite(book.slug),
            accent: settings.accentColor.color,
            accessibilityName: book.displayTitle,
            showsOutline: false
        ) {
            store.toggleFavoriteOrConfirm(book)
        }
    }
}


#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        HadithView()
    }
}
#endif

// MARK: - The all-books hadith corpus

/// The ONE combined AI-search corpus over EVERY book, shared by the Hadith tab's search and the Ask AI
/// chat: built once (a gather of all ~50k hadiths off the main thread, then the engine's shared
/// embedding) and persisted, so every launch after the first loads it from disk in one read.
@MainActor
enum HadithSemanticCorpus {
    nonisolated static let id = "hadith-all"

    /// Version keyed to the shelf itself - deterministic (never hashValue, which is seeded per
    /// launch), so yesterday's build loads from disk today. The number moves when a book's ROWS
    /// change (all4, 2026-11-10: the Musnad grew from 1,374 rows to the whole book): the slugs alone
    /// stayed the same, a persisted build of the old shelf loaded as this one, and
    /// "-exportSemanticPacks" wrote that 50,884-item build under the new shelf's fingerprint.
    static var version: String {
        "all4-" + HadithCatalogBook.all.map(\.slug).sorted().joined(separator: ".")
    }

    /// True while the slow path (reading every book to gather texts) runs, pre-embedding.
    private(set) static var isGathering = false

    /// What a shipped pack was built from, named without opening a book: every catalog slug with
    /// its pack's byte size. A text correction changes the compressed pack's size in practice, and
    /// the pack rebuild procedure re-exports the vectors regardless (Performance Guide, section 15).
    nonisolated static var fingerprint: String {
        let parts = HadithCatalogBook.all.map(\.slug).sorted().map { slug -> String in
            let size = HadithPack.bundledURL(slug)
                .flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path) }
                .flatMap { $0[.size] as? UInt64 } ?? 0
            return "\(slug):\(size)"
        }
        return "hadith-all:" + parts.joined(separator: ",")
    }

    /// The instant half of `prepare`: load a persisted build from disk (off the main actor, awaited
    /// here) so a caller can search the corpus as soon as this returns. True when the corpus is
    /// ready afterwards. (`texts` is an autoclosure the engine evaluates only when no persisted
    /// build exists, and an empty list starts no build.)
    @discardableResult
    static func probeDisk(engine: SemanticSearchEngine) async -> Bool {
        guard SemanticSearchEngine.isSupported else { return false }
        if !engine.isReady(id), !engine.isBuilding(id) {
            engine.prepare(corpusID: id, version: version, fingerprint: { Self.fingerprint }, texts: [])
        }
        await engine.awaitDiskLoad(id)
        return engine.isReady(id)
    }

    /// Load-or-build. Returns after the disk probe when a persisted build exists (or one is already
    /// building or gathering); otherwise returns once the texts are gathered and handed to the
    /// engine, whose embedding then continues in the background (`readyCorpora` publishes).
    /// True when this call loaded or started something; false when there was nothing to do.
    @discardableResult
    static func prepare(engine: SemanticSearchEngine, store: HadithStore) async -> Bool {
        guard SemanticSearchEngine.isSupported,
              !engine.isReady(id), !engine.isBuilding(id), !isGathering else { return false }

        if await probeDisk(engine: engine) { return true }
        guard !engine.isReady(id), !engine.isBuilding(id), !isGathering else { return false }

        isGathering = true
        defer { isGathering = false }
        // The books are opened on the main actor (that is where the store lives), but the TEXT is
        // gathered off it: this walks every hadith, and over the packs that decompresses the whole
        // library. Inline, it was a second of main thread in ~100 ms hitches. The opens themselves
        // take one runloop turn each (the shelf sweep's rule): seventeen back-to-back maps and index
        // parses read as one stall under Low Power Mode (Performance Guide, Phase 6 step 6).
        var opened: [(String, HadithBookData)] = []
        for book in HadithCatalogBook.all {
            if let data = store.book(book) { opened.append((book.slug, data)) }
            await Task.yield()
        }
        let built = await Task.detached(priority: .utility) { () -> (texts: [String], keys: [String]) in
            var texts: [String] = []
            var keys: [String] = []
            for (slug, data) in opened {
                for hadith in data.hadiths {
                    let strings = hadith.allText
                    texts.append("\(strings.narrator) \(strings.text)")
                    keys.append("\(slug)|\(hadith.idInBook)")
                }
            }
            return (texts, keys)
        }.value
        engine.prepare(corpusID: id, version: version, fingerprint: { Self.fingerprint },
                       texts: built.texts, keys: built.keys)
        return true
    }
}
