import SwiftUI

// One collection: the chapter list and one chapter, read as a scrolling list. (A right-to-left
// paged reader used to be offered here as well; it was removed - hadith are read as a list.)

#if os(iOS)

fileprivate extension HadithBookData.Hadith {
    /// The BASE of the number a reader would cite for this hadith: the citation with its variant
    /// letter dropped ("8a" -> 8), or `idInBook` for the rows that carry no citation - what the
    /// chapter range labels ("Hadiths 100-200") are built from.
    var citedBaseNumber: Int {
        citation.flatMap { Int($0.prefix(while: { $0.isASCII && $0.isNumber })) } ?? idInBook
    }
}

fileprivate extension HadithCatalogBook {
    /// The book's story as its card draws it: paragraph by paragraph, in the interface's digits,
    /// without the compiler's Arabic name the card has already written (`droppingAuthorInBrackets`).
    var storyParagraphs: [String] {
        Self.droppingAuthorInBrackets(longDescription.localizedDigits, authorArabic: authorArabic)
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

// MARK: - The book's opening card

/// A collection's opening card, the hero every Islam resource opens on (Abu, 2026-10-03: "make it
/// pretty like pillars and beliefs ... and each Hadith book"): its shelf as the eyebrow, the title with
/// its Arabic, the compiler, the figures (chapters, hadiths, and the date the collection is known by),
/// then its story. The story stays selectable, because it is the one paragraph on the screen a reader
/// would quote, and folds away during a search, where it filled the screen and pushed every result
/// below the fold; the title, compiler and figures stay.
private struct HadithBookHero: View {
    @Environment(\.appearance) private var appearance

    let book: HadithCatalogBook
    let chapters: Int
    let hadiths: Int
    let showsStory: Bool
    /// The book's Stats page (`HadithBookNumbersView`).
    let openNumbers: () -> Void
    /// The book's hadiths of one grade.
    let openGrade: (HadithGradeCategory) -> Void
    @State private var showMore = false
    /// Counted here only when the tab has not counted the shelf's already.
    @State private var counted: HadithBookGrades?
    @AppStorage(HadithGrader.settingKey) private var grader = HadithGrader.albani.rawValue

    /// The two Sahihs are sahih throughout, so their bar would say nothing; nor would one most of which is ungraded.
    private var grades: HadithBookGrades? {
        let found = HadithShelfGrades.ifMade.flatMap { shelf in shelf.books.first { $0.id == book.slug } } ?? counted
        return found.flatMap { $0.isWorthDrawing && $0.counts.count > 1 ? $0 : nil }
    }

    var body: some View {
        let era = book.eraStat
        // The Arabic interface titles the card by the Arabic name alone (it would otherwise sit beside
        // itself), and names the compiler once, in Arabic.
        ResourceHero(eyebrow: book.group.rawValue.localizedDisplay,
                     systemImage: "books.vertical.fill",
                     headline: book.displayTitle,
                     arabic: AppLanguage.isArabicScript ? nil : HadithTashkeel.name(book.arabicTitle),
                     message: "") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 10) {
                    AccentIconChip(systemImage: "person.fill", size: 26)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.displayAuthor)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        if !AppLanguage.isArabicScript {
                            Text(HadithTashkeel.name(book.authorArabic))
                                .font(appearance.islamArabicFont(base: 17, relativeTo: .subheadline))
                                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                .foregroundColor(appearance.accent)
                                // Wraps rather than shrinking (Abu, 2026-12-10: "it's chopped").
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        // They are his years, so they stand under his name. Among the book's figures a birth and a
                        // death in two calendars took a second line, broken in the middle of a range.
                        if book.isEraTheCompilers {
                            Text(verbatim: book.eraDisplay)
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .accessibilityElement(children: .combine)

                ResourceHeroStats([
                    ResourceHeroStat(chapters.formatted(), chapters == 1 ? String(localized: "chapter") : String(localized: "chapters")),
                    ResourceHeroStat(hadiths.formatted(), String(localized: "hadiths")),
                ] + (book.isEraTheCompilers ? [] : [ResourceHeroStat(era.value, era.label)]))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(chapters) chapters, \(hadiths) hadiths, \(book.eraAccessibilityLabel)")

                if showsStory, let grades { gradesBar(grades) }

                if showsStory {
                    // Side by side, or one under the other where the text is large.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            showMoreButton
                            Spacer(minLength: 0)
                            numbersButton
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            showMoreButton
                            numbersButton
                        }
                    }
                    .opensBelow(showMore, spacing: 12) { HadithBookAbout(book: book) }
                }
            }
        }
        .articleCardRow()
        .task(id: grader) {
            guard HadithShelfGrades.ifMade == nil else { return }
            let book = book, hadiths = hadiths
            let made = await Task.detached(priority: .userInitiated) { HadithBookGrades.make(book, hadiths: hadiths) }.value
            guard !Task.isCancelled else { return }
            counted = made
        }
    }

    /// How its hadiths are graded and by whom, in one bar: a tap on a part opens its hadiths.
    private func gradesBar(_ grades: HadithBookGrades) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HadithGradeBar(grades: grades, open: openGrade)
            FlowLayout(spacing: 12) {
                ForEach(grades.counts, id: \.category.rawValue) { entry in
                    InkKey(title: entry.category.title) {
                        Circle().fill(HadithNarratorCard.color(entry.category)).frame(width: 8, height: 8)
                    }
                }
                InkKey(title: HadithGrader.current.title) { Image(systemName: "checkmark.seal") }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
        }
    }

    private var showMoreButton: some View {
        HeroShowMoreButton(isExpanded: $showMore,
                           hint: (more: "Shows the book's full name and description.",
                                  less: "Hides the book's full name and description."))
    }

    /// The book's own pictures (Abu, 2026-12-15: "Go go go more in Hadith"), as the Hadith tab's In
    /// Numbers capsule opens the whole shelf's.
    private var numbersButton: some View {
        Button {
            Settings.shared.hapticFeedback()
            openNumbers()
        } label: {
            // Not a `Label`: inside a List it takes the row's own form, its words dropped.
            HStack(spacing: 5) {
                Image(systemName: "chart.bar.xaxis")
                Text("Stats")
            }
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.accentChip)
        .accessibilityHint(Text("Opens this book's hadiths, grades and narrators as charts."))
    }
}

/// What Show More opens: the book's story, then its name (what it means and the title its compiler
/// gave it), then how long its chains are. One column of the card, not boxes set into it.
///
/// Abu, 2026-11-23: "Show more for Hadith book looks so chopped a lot of repeatability colors are
/// off fonts are off": loose lines in five inks and two text engines. That round set each part on a
/// tile of its own. Abu, 2026-12-14: "STILL LOOKS SO CHOPPED SO BIG HEIGHT WISE AND UGLY": four
/// tiles stacked, each with its own padding, the full title three times over (Arabic, transliteration,
/// English), and the chart's figures cut to "3,0..." over its bars. Now: the story first, plain, as the
/// card's own prose; a hairline; the name, its meaning and the full title together under small
/// labels, the Arabic in the accent and its English a size down in grey (the transliteration, the
/// third saying of one title, is gone); a hairline; the chart, lower, with whole figures. Still one
/// text engine (`ArticleParagraph`), and still nothing twice (`hasOwnFullTitle`, `storyParagraphs`).
private struct HadithBookAbout: View {
    @Environment(\.appearance) private var appearance

    let book: HadithCatalogBook
    /// The book's whole chains by how many narrators each has to the Prophet ﷺ (the Shortest Chains
    /// page's count, `HadithKindCounts`), counted off the main thread as the fold opens. Empty for a
    /// book with no chains read (Hisn al-Muslim, the forty).
    @State private var lengths: [(length: Int, count: Int)]?

    var body: some View {
        let name = book.name
        // The meaning and the full title's English are written for a reader who cannot read the
        // Arabic: the Arabic interface keeps the full title alone.
        let showsEnglishName = !AppLanguage.isArabicScript
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(book.storyParagraphs.enumerated()), id: \.offset) { _, paragraph in
                    ArticleParagraph(verbatim: paragraph, textStyle: .subheadline)
                }
            }

            if showsEnglishName || book.hasOwnFullTitle {
                hairline
                VStack(alignment: .leading, spacing: 12) {
                    if showsEnglishName {
                        part(String(localized: "THE NAME MEANS")) {
                            english(name.meaning)
                        }
                    }
                    if book.hasOwnFullTitle {
                        part(String(localized: "FULL TITLE")) {
                            Text.islamArabic(name.fullArabic, highlightAllah: appearance.highlightAllahIslam)
                                .font(appearance.islamArabicFont(base: 19, relativeTo: .body))
                                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                .foregroundColor(appearance.accent)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                                // The right edge in the Arabic interface too (`.trailing` is right only left to right).
                                .environment(\.layoutDirection, .leftToRight)

                            if showsEnglishName {
                                english(name.fullMeaning, textStyle: .footnote, secondary: true)
                            }
                        }
                    }
                }
            }

            #if os(iOS)
            if let lengths, !lengths.isEmpty {
                hairline
                chainPart(lengths)
            }
            #endif
        }
        .padding(.top, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        #if os(iOS)
        .task(id: book.slug) {
            let slug = book.slug
            lengths = await Task.detached(priority: .userInitiated) {
                HadithKindCounts.shelf().lengthRows.compactMap { length, books in
                    books[slug].map { (length: length, count: $0.count) }
                }
                .filter { $0.count > 0 }
                .sorted { $0.length < $1.length }
            }.value
        }
        #endif
    }

    #if os(iOS)
    /// How long the book's chains are, as columns (Abu, 2026-12-06: "add diagrams and whatnot to other
    /// places too everywhere"): the commonest length in full ink, a note on the shortest.
    private func chainPart(_ lengths: [(length: Int, count: Int)]) -> some View {
        let total = lengths.reduce(0) { $0 + $1.count }
        let mean = Double(lengths.reduce(0) { $0 + $1.length * $1.count }) / Double(max(total, 1))
        let usual = lengths.max { $0.count < $1.count }
        let shortest = lengths.first
        return part(String(localized: "NARRATORS IN A CHAIN")) {
            DataColumnChart(bars: lengths.map { entry in
                DataBar(id: "\(entry.length)", label: "\(entry.length)", value: Double(entry.count),
                        spoken: String(localized: "\(entry.count) hadiths"))
            }, selected: usual.map { "\($0.length)" }, height: 104,
               xTitle: String(localized: "Narrators to the Prophet ﷺ"))

            Text(String(localized: "\(total.formatted()) of its hadiths have a whole chain, from the compiler's teacher up to a Companion. They average \(mean.formatted(.number.precision(.fractionLength(1)))) narrators; \((shortest?.count ?? 0).formatted()) have only \(shortest?.length ?? 0), the book's shortest.").localizedDigits)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    #endif

    /// The card's own hairline, between the story, the name and the chart.
    private var hairline: some View {
        Rectangle()
            .fill(appearance.accent.opacity(0.18))
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    /// One part: its label in the hero eyebrow's capitals, then what it holds.
    private func part<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.caption2.weight(.bold))
                .tracking(AppLanguage.letterSpacing(1.1))
                .foregroundColor(appearance.accent)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 6) {
                content()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A line of the catalog's English (a meaning, a translation): left to right in every interface,
    /// as English content is.
    private func english(_ text: String, textStyle: Font.TextStyle = .subheadline, secondary: Bool = false) -> some View {
        ArticleParagraph(verbatim: text, textStyle: textStyle, secondary: secondary)
            .leftToRightContent()
    }
}

// MARK: - One collection: chapters + book search

/// What the foot of a book's chapters waits for: everyone its chains name, and how many of its
/// hadiths stand in the list of the most chains. Counted off the main thread by `HadithBookView`
/// once the book is on screen; published here so only the foot redraws when they arrive.
final class HadithBookFootModel: ObservableObject {
    @Published var narratorScope: HadithNarratorScope?
    @Published var mostChains: (slug: String, count: Int)?
}

/// The NARRATORS section at the foot of a book's chapters (Abu, 2026-11-23). Shows nothing until a
/// count is in, and nothing for a book whose rows carry no chain. The slug is checked because the
/// split view's content column keeps one view identity across books: a count of the book before
/// must not show under this one.
private struct HadithBookNarratorsFoot: View {
    @ObservedObject var model: HadithBookFootModel
    let book: HadithCatalogBook
    let openNarrators: (HadithNarratorScope) -> Void
    let openMostChains: () -> Void

    var body: some View {
        let namedScope = model.narratorScope.flatMap { $0.book.slug == book.slug && !$0.isEmpty ? $0 : nil }
        let rankedCount = model.mostChains.flatMap { $0.slug == book.slug && $0.count > 0 ? $0.count : nil }
        if namedScope != nil || rankedCount != nil {
            Section(header: Text("NARRATORS")) {
                if let namedScope {
                    HadithScopedNarratorsDoor(scope: namedScope) { openNarrators(namedScope) }
                }

                // Under it, the book's hadiths that come down by the most chains.
                if let rankedCount {
                    HadithMostChainsDoor(book: book, count: rankedCount) { openMostChains() }
                }
            }
        }
    }
}

/// A chapter reader as the screen a book pushes, made of values SwiftUI can compare. The book screen
/// redraws while the chapter is open (the last-read position being saved, a count arriving), and
/// each of those passes used to build the chapter view again: its `init` slices the chapter's
/// hadiths out of the book, and the new value re-ran the whole reading body. Compared here, a pass
/// that hands over the same book, chapter and landing stops at this view. The chapter view keeps
/// itself current without its parent: it holds its chapter in state and listens for the one
/// setting it draws from.
struct HadithChapterDestination: View, Equatable {
    let book: HadithCatalogBook
    let bookData: HadithBookData
    let chapter: HadithBookData.Chapter
    var scrollToHadithId: Int? = nil

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.bookData.pack === rhs.bookData.pack && lhs.scrollToHadithId == rhs.scrollToHadithId
            && lhs.chapter == rhs.chapter && lhs.book == rhs.book
    }

    var body: some View {
        HadithChapterView(book: book, bookData: bookData, chapter: chapter, scrollToHadithId: scrollToHadithId)
    }
}

/// The chapter's counterpart of `HadithBookFootModel`: everyone the chapter's chains name, counted
/// as the chapter appears (`HadithChapterView.loadNarratorScope`), published to the door alone. As
/// the chapter view's own state the count's arrival re-ran its body, which builds a Section for
/// every hadith of the chapter.
final class HadithChapterFootModel: ObservableObject {
    @Published var narratorScope: HadithNarratorScope?
}

/// The NARRATORS door under a chapter's last hadith. A scope of another chapter (Previous or Next
/// swapped it and the new count is on its way), or an empty one, shows nothing.
private struct HadithChapterNarratorsFoot: View {
    @ObservedObject var model: HadithChapterFootModel
    let chapterID: Int
    let open: (HadithNarratorScope) -> Void

    var body: some View {
        if let scope = model.narratorScope, scope.chapter?.id == chapterID, !scope.isEmpty {
            Section {
                HadithScopedNarratorsDoor(scope: scope) { open(scope) }
            }
        }
    }
}

struct HadithBookView: View {
    #if DEBUG
    /// Hands a launch argument's value to `apply` once the screen is mounted (typing is not scriptable).
    static func debugSeed(_ flag: String, apply: @escaping (String) -> Void) {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return }
        let value = arguments[index + 1]
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { apply(value) }
    }
    #endif

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @ObservedObject private var hadithSettings = HadithSettings.shared

    @ObservedObject private var islamSettings = IslamSettings.shared

    @ObservedObject private var quranDisplay = QuranDisplay.shared

    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var store = HadithStore.shared
    /// Chapter favorites render through the store's forwards; the data publishes from HadithUserData,
    /// so this observation is what re-renders the pills/tiles when a favorite toggles.
    @ObservedObject private var userData = HadithUserData.shared

    let book: HadithCatalogBook

    @State private var searchText = ""
    /// The chapters look as the books do: tiles while the tab's books are tiles, a list while they are a list
    /// (Abu, 2026-12-26: "just follow books so if books are grid chapters are grid"). One choice for the tab,
    /// made in its ⋯ menu, so this page has no switch of its own. From 2026-10-10 until then it had one.
    @AppStorage("hadithGridMode") private var showsGrid = true
    /// The push target the chapter grid tiles use when no tab path is handed in (a NavigationLink cell
    /// would draw a chevron). See the `pushDestination` pair in `body`.
    @State private var pushedChapter: HadithBookData.Chapter?
    /// "Scroll to chapter": clears the search, then lands the list on this chapter.
    @State private var pendingScrollToChapterId: Int? = nil
    /// The door's push: the scope it opens, flag and target in one (`PushItemDestination`).
    @State private var pushedNarrators: HadithNarratorScope?
    /// What the foot of the chapters waits for (`HadithBookNarratorsFoot`), both counted off the main
    /// thread once the book is on screen. Everyone this book's chains name, for the NARRATORS door
    /// (Abu, 2026-11-23: "Within each book at the bottom have narrators but only include if in the
    /// book"; `loadNarratorScope`): nil until counted, and empty for a book whose rows carry no
    /// chain, which shows no door. And how many of its hadiths the pack lists among those with the
    /// most chains, for the door under the narrators' (Abu, 2026-11-23: "see/filter Hadiths with the
    /// most amount of chains"; `loadMostChains`), with the book it was read for.
    ///
    /// A plain reference held in state, which this view does not observe: the counts arrive after
    /// the book is on screen, and as this view's own state each arrival re-ran its whole body, which
    /// builds every chapter row of the book (measured 2026-12-14: al-Bukhari's 97 rows, built four
    /// times over by one open).
    @State private var foot = HadithBookFootModel()
    @State private var pushedMostChains = false
    /// The book's Stats page, from its card.
    @State private var pushedNumbers = false
    /// The hadiths of one grade, from the bar on its card.
    @State private var pushedGrade: HadithGradeCategory?
    @State private var showHadithSettings = false
    /// The Quran search's page size: matches show 5 at a time until Load More asks for more.
    @State private var chapterMatchLimit = 5
    @State private var hadithMatchLimit = 5
    /// The in-book keyword results, filled by `runInBookSearch` (debounced + off-main).
    @State private var inBookMatches: (shown: [HadithBookData.Hadith], hasMore: Bool) = ([], false)
    @State private var inBookSearchTask: Task<Void, Never>?
    /// The compilers' chapter headings whose title holds the query (`runHeadingSearch`, debounced and
    /// off-main), and how many in all; 5 at a time, as the chapters are.
    @State private var headingMatches: (shown: [HadithChapterHeadingIndex.Match], total: Int) = ([], 0)
    @State private var headingMatchLimit = 5
    @State private var headingSearchTask: Task<Void, Never>?
    /// The tab root's button row (HadithSearchFilters.swift) minus the collection buttons: gradings,
    /// word mode, order, sections. The session filters are this screen's own and never reset by
    /// themselves; the order and the Show choices are the one remembered preference.
    @State private var searchFilters = HadithSearchFilters.restored(scope: .oneBook)
    @State private var showSearchFilterSheet = false
    /// The ranked lane for this book (`HadithRankedSearch.rankedRows`): the hadith list under Best
    /// Match, and what answers instead of an empty list when the exact scan finds nothing (a
    /// misspelling, another word ending, words that do not touch), whatever the order.
    @State private var inBookRanked = HadithRankedSearch.ScopedOutcome()
    @State private var rankedMatchLimit = 5
    private static let rankedHadithCap = 40
    /// How many ranked rows the engine keeps: the forty-row cap until Search All Matches lifts it to
    /// the whole book (`rankedRows` clamps it to the book's row count).
    @State private var rankedHadithLimit = HadithBookView.rankedHadithCap

    // MARK: iPad/Mac two columns - chapters left, hadiths right

    /// True when the Hadith tab is running as a `NavigationSplitView` (iPad/Mac), which makes this screen
    /// the split's CONTENT column: chapters here, the chapter's hadiths in the detail column beside them.
    /// Read from the environment, never from this screen's own size class - a split view's columns report
    /// their own (often compact) width, which would flip these rows back to pushing inside the column.
    @Environment(\.hadithUsesColumnNavigation) private var usesColumnNavigation
    /// Beside a wide column, the book's own pages (its narrators, its numbers) open there, over the
    /// chapter, and the chapter list stays where it is; nil on the phone, which pushes them here.
    @Environment(\.detailColumn) private var detailColumn
    /// The chapter grid's columns follow the tab grids' rule (`chapterGridColumns`).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// What the detail column is reading, shared with the tab root that hosts it.
    @ObservedObject private var columnSelection = HadithColumnSelection.shared

    /// Point the detail column at a chapter. `userInitiated` defaults true because every call here is
    /// a tap (rows, grid tiles, deep-linked references) except the onAppear default below - a re-tap
    /// of the identical chapter must still land (rebuild + re-scroll), never die silently.
    private func selectChapter(_ chapter: HadithBookData.Chapter, data: HadithBookData, scrollToHadithId: Int? = nil, userInitiated: Bool = true) {
        columnSelection.select(book: book, bookData: data, chapter: chapter, scrollToHadithId: scrollToHadithId, userInitiated: userInitiated)
    }

    /// What the detail column reads when this book opens without a chapter picked - the book's remembered
    /// spot, else its first chapter.
    private func selectDefaultChapter(_ data: HadithBookData) {
        // A place saved by an older build has no chapter: its hadith names it. Without that the
        // book opened on its first chapter and the place last read was passed over (2026-12-25).
        if let lastRead = store.lastRead(for: book.slug),
           let chapterID = lastRead.chapterId ?? data.hadith(numbered: lastRead.idInBook)?.chapterId,
           let chapter = data.chapter(id: chapterID) {
            selectChapter(chapter, data: data, scrollToHadithId: lastRead.idInBook, userInitiated: false)
        } else if let first = data.chapters.first {
            selectChapter(first, data: data, userInitiated: false)
        }
    }

    private var isSearchActive: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// True while the bottom search field has the keyboard - the recent-searches chips only show then.
    @State private var isBookSearchFocused = false
    /// The last query written to the shared hadith search history (avoid rewrites while editing).
    @State private var lastSavedSearchQuery = ""

    // AI (semantic) hadith search - the Quran ayah search's AI results, for this book: on-device meaning
    // matching over the hadith English texts, shown automatically above the keyword matches. No mode to
    // enter; the section appears (with one-time build progress the first time) whenever it can help.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var aiHits: [HadithBookData.Hadith] = []
    @State private var aiSearchTask: Task<Void, Never>?
    /// True while this screen owns the all-books gather (the corpus's slow path).
    @State private var isGatheringCorpus = false

    /// The ONE all-books corpus, filtered to this book. There is no per-book corpus any more: each
    /// book used to build and persist its own ~10 MB vector file on open (17 of them, ~100 MB in
    /// Caches, three resident at ~43 MB), while the all-books corpus already keys every row by
    /// "slug|idInBook" (Performance Guide, Phase 7 step 3).
    private var semanticCorpusID: String { HadithSemanticCorpus.id }

    /// True when the live query is one the semantic engine can answer (English text, long enough).
    private var aiQueryEligible: Bool {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return SemanticSearchEngine.isSupported
            && trimmed.count >= 3
            && !trimmed.containsArabicScript
            // "1234" (or "8a", or "1:4") is a hadith citation, not a question - it gets an exact
            // lookup, so there is nothing for the semantic engine (or the Ask row) to be asked about.
            && !HadithBookData.isNumberQuery(localQuery)
    }

    /// The query with this book's own name dropped: "bukhari 1:4" typed inside Sahih al-Bukhari is the
    /// bare "1:4". Every NUMBER reading below goes through this; the keyword scan keeps the raw text.
    private var localQuery: String {
        HadithReferenceParser.localQuery(searchText, in: book)
    }

    /// Load-or-build the all-books corpus, on the first AI-eligible query - never on open.
    private func prepareSemanticCorpus() {
        guard SemanticSearchEngine.isSupported,
              !semanticEngine.isReady(semanticCorpusID),
              !semanticEngine.isBuilding(semanticCorpusID),
              !isGatheringCorpus,
              !HadithSemanticCorpus.isGathering else { return }
        isGatheringCorpus = true
        Task {
            await HadithSemanticCorpus.prepare(engine: semanticEngine, store: store)
            isGatheringCorpus = false
            if semanticEngine.isReady(semanticCorpusID) { runAISearch(query: searchText, data: data) }
        }
    }

    // Ask AI: the on-device chat (`AskAIChatView`), opened from the ASK AI row above the matches
    // with the typed query as its first question - the Quran search's rule. Exists only on Apple
    // Intelligence devices (`OnDeviceAsk.isAvailable`).
    @State private var showAskAI = false
    /// The AI-vs-keyword segmented switch, shown only when BOTH result kinds exist (the Quran search's
    /// `showKeywordResults`). Reset on every new query to the list the reader's preference opens on.
    @State private var showBookKeywordResults = HadithView.opensOnKeywordResults

    private func runAISearch(query: String, data: HadithBookData?) {
        aiSearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filters = searchFilters
        guard SemanticSearchEngine.isSupported, let data, filters.shows(.ai, in: .oneBook),
              trimmed.count >= 3, !trimmed.containsArabicScript,
              // A number reading shows no AI section, so stale hits must not raise the AI/keyword switch.
              !HadithBookData.isNumberQuery(HadithReferenceParser.localQuery(trimmed, in: book)) else {
            if !aiHits.isEmpty { aiHits = [] }
            return
        }
        prepareSemanticCorpus()
        let corpusID = semanticCorpusID
        let slugPrefix = "\(book.slug)|"
        let accept = filters.narrowingTest(for: book, data: data)

        aiSearchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            // Over-fetch from the whole shelf and keep this book's rows - filtering after ranking
            // is what replaced the per-book corpus.
            let results = await semanticEngine.search(corpusID: corpusID, query: trimmed, limit: 60)
            guard !Task.isCancelled else { return }
            let keys = await MainActor.run { semanticEngine.corpus(corpusID)?.itemKeys }
            let candidates = results.compactMap { result -> HadithBookData.Hadith? in
                guard let keys, keys.indices.contains(result.index) else { return nil }
                let key = keys[result.index]
                guard key.hasPrefix(slugPrefix), let idInBook = Int(key.dropFirst(slugPrefix.count)) else { return nil }
                return data.hadith(numbered: idInBook)
            }
            // A grading reads the rows' text blocks, so it is tested off the main thread.
            var kept: Set<Int>? = nil
            if let accept {
                let rows = candidates.map(\.row)
                kept = await Task.detached(priority: .userInitiated) { Set(rows.filter { $0 >= 0 && accept($0) }) }.value
                guard !Task.isCancelled else { return }
            }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines), filters == searchFilters else { return }
                // Plain apply: an animated section insert racing the keyword scan's own apply is the
                // collection-view assertion crash the Quran search hit.
                aiHits = candidates.filter { kept?.contains($0.row) ?? true }.prefix(10).map { $0 }
            }
        }
    }

    /// When set, the book view auto-pushes the hadith's CHAPTER (scrolled to the hadith) as soon as its
    /// data is ready - so a hadith opened from the tab root lands as Books → Chapters → Hadiths, and
    /// backing out of the hadith shows the chapter list instead of skipping it.
    var autoOpenHadithID: Int? = nil
    @State private var didAutoOpen = false
    @State private var autoOpenTarget: HadithBookData.Chapter?

    /// iOS 16 stack mode's push channel: the tab root hands this in and appends a chapter ROUTE to its
    /// `NavigationStack` path. Path state is the fix for the deep-link pop - a hidden
    /// `NavigationLink(isActive:)` could be handed a spurious `false` whenever a store publish
    /// re-rendered these screens mid-push, which unwound the freshly opened chapter no matter how the
    /// publish was debounced or where the link was anchored. Nil in column mode (chapters swap the detail
    /// column instead of pushing) and when the book is opened outside the Hadith tab (the screen then
    /// pushes by itself, see the `pushDestination` pair in `body`).
    var onPushChapter: ((HadithBookData.Chapter, Int?) -> Void)? = nil

    init(book: HadithCatalogBook, autoOpenHadithID: Int? = nil, onPushChapter: ((HadithBookData.Chapter, Int?) -> Void)? = nil) {
        self.book = book
        self.autoOpenHadithID = autoOpenHadithID
        self.onPushChapter = onPushChapter
    }

    /// The open book. Every collection ships in the app, so this is a dictionary hit over an
    /// already-mapped pack - which is why it can be computed rather than loaded into `@State`: it is
    /// always THIS `book`'s data. Held in state, a screen re-created for a different collection (the
    /// split view's content column, which reuses one view identity across pushes) would go on
    /// rendering the previous book's chapters.
    private var data: HadithBookData? { store.book(book) }

    /// Everything the chapter rows read per render, computed ONCE per book. It is now built from the
    /// CHAPTER table alone - each chapter carries the row range the packer measured, so this is one
    /// pass over ~97 chapters instead of the 7,277-hadith walk it used to be (which itself replaced a
    /// walk per row, per render).
    struct ChapterStats {
        let counts: [Int: Int]
        let ranges: [Int: ClosedRange<Int>]
        let ordinals: [Int: Int]

        init(_ data: HadithBookData) {
            var counts: [Int: Int] = [:]
            var ranges: [Int: ClosedRange<Int>] = [:]
            var ordinals: [Int: Int] = [:]
            for chapter in data.chapters {
                counts[chapter.id] = chapter.rowCount
                ordinals[chapter.id] = data.position(of: chapter)
                // Citation BASE numbers - the numbers readers actually cite - with idInBook standing
                // in per row where no citation exists (so books without citations behave exactly as
                // before). Min/max over the WHOLE slice, never first/last: Sahih Muslim's citations
                // are not monotonic within a chapter.
                // In a book that cites some rows, only the cited ones count: an uncited row is named
                // "C:N" there (H4), and its row number is no citation.
                let citing = data.pack.citesAnyRow
                let rows = data.hadiths(in: chapter).filter { !citing || $0.citation != nil }
                if var low = rows.first?.citedBaseNumber {
                    var high = low
                    for hadith in rows.dropFirst() {
                        let number = hadith.citedBaseNumber
                        low = min(low, number)
                        high = max(high, number)
                    }
                    ranges[chapter.id] = low...high
                }
            }
            self.counts = counts
            self.ranges = ranges
            self.ordinals = ordinals
        }
    }

    private static var statsCache: [String: ChapterStats] = [:]

    /// Drops the per-book chapter statistics; the store's memory-pressure trim calls this (they are
    /// one pass over the chapter table to rebuild).
    static func clearDerivedCaches() {
        statsCache.removeAll(keepingCapacity: false)
    }

    private func chapterStats(_ data: HadithBookData) -> ChapterStats { Self.chapterStats(data, slug: book.slug) }

    /// Shared with the Choose Chapter sheet, whose tiles say the same numbers.
    static func chapterStats(_ data: HadithBookData, slug: String) -> ChapterStats {
        if let cached = statsCache[slug] { return cached }
        let stats = ChapterStats(data)
        statsCache[slug] = stats
        return stats
    }

    private var filteredChapters: [HadithBookData.Chapter] {
        guard let data else { return [] }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return data.chapters }
        // The chapter folds ride in the pack's eager section, so this is a plain compare against text
        // that was normalized at build time - no per-chapter Arabic fold on the main thread.
        // (Skipped when the filter row hides chapter matches; a number below still answers.)
        let folded = HadithFold.query(query)
        let letters = searchFilters.letters(for: query)
        let byText = searchFilters.shows(.chapters, in: .oneBook) ? data.chapters.filter {
            data.matches($0, folded) && (letters?.hold(in: $0.arabic + " " + $0.english) ?? true)
        } : []
        // A number names a chapter by its position too: "15" lists chapter 15 above the hadith cited
        // 15, and "1:4" lists chapter 1 above its fourth hadith (Abu, 2026-09-21).
        let local = localQuery
        let position = HadithBookData.chapterHadith(inQuery: local)?.chapter
            ?? HadithBookData.citationNumber(inQuery: local).flatMap { $0.suffix == nil ? $0.base : nil }
        guard let position, let numbered = data.chapter(atPosition: position) else { return byText }
        return [numbered] + byText.filter { $0.id != numbered.id }
    }

    /// Book-wide hadith search (English text/narrator + diacritic-insensitive Arabic), the Quran
    /// search's way: scan only until one PAST the shown page, so finding page one of a common word
    /// in Bukhari never walks all 7,277 hadiths. `hasMore` renders the count pill as "5+".
    /// The debounced, off-main scan feeding `inBookMatches` - the body reads state, never scans.
    private func runInBookSearch(_ data: HadithBookData) {
        inBookSearchTask?.cancel()
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        runHeadingSearch(query)

        // A pure citation ("5", or "8a" with the variant letter) is a hadith NUMBER: the hadith
        // CITED 5 in this book, all its variants when the base owns several, falling back to the
        // internal row number where no citations exist. Answered directly - no scan, and deliberately
        // BEFORE the three-character floor below, which is why typing a one- or two-digit number
        // used to show nothing at all.
        // The filter row never reaches this: a number answers whatever is chosen there.
        if let matches = numberMatches(in: data) {
            inBookMatches = (matches, false)
            if !inBookRanked.isEmpty { inBookRanked = HadithRankedSearch.ScopedOutcome() }
            return
        }

        let filters = searchFilters
        guard query.count >= 3, filters.shows(.hadiths, in: .oneBook) else {
            if !inBookMatches.shown.isEmpty || inBookMatches.hasMore { inBookMatches = ([], false) }
            if !inBookRanked.isEmpty { inBookRanked = HadithRankedSearch.ScopedOutcome() }
            return
        }
        let folded = HadithFold.query(query)
        // "Load all" sets Int.max; clamped so the one-past-the-page `limit + 1` below cannot overflow.
        let limit = min(hadithMatchLimit, Int.max - 1)
        // The filters in force for THIS scan: the words become needles with the Match rule's word
        // edges, and the grading (plus Exact's letters) a row test run on text matches only. With none
        // of them (the row untouched, or only its order changed) the scan is the one-needle sweep it
        // has always been, so the pages come out the same. The ranked lane re-tests its hits under a
        // rule (`rankedRowTest`): it ranks stems and corrected spellings, which a rule must not pass.
        let needles = filters.needles(for: query)
        let accept = filters.rowTest(for: book, data: data, query: query)
        let rankedAccept = filters.rankedRowTest(for: book, data: data, query: query)
        let isPlainScan = accept == nil && needles.queries.count == 1 && needles.rule == .contains
        let wantsRanked = filters.sort == .relevance
        let book = book
        let rankedCap = rankedHadithLimit

        inBookSearchTask = Task {
            // Debounce so typing pays once per settled query; the scan itself runs detached, with
            // cancellation bridged in (detached tasks don't inherit it). One search-block fetch per
            // block, and the shown rows' TEXT blocks are inflated in the same detached pass, so the
            // result rows never decode on the main thread.
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard !Task.isCancelled else { return }
            let scan = Task.detached(priority: .userInitiated) { () -> (shown: [HadithBookData.Hadith], hasMore: Bool, ranked: HadithRankedSearch.ScopedOutcome) in
                let rows = isPlainScan
                    ? data.matchingRows(in: 0..<data.hadiths.count, query: folded, limit: limit + 1, part: filters.part)
                    : data.matchingRows(in: 0..<data.hadiths.count, queries: needles.queries,
                                        requireAll: needles.requireAll, limit: limit + 1,
                                        rule: needles.rule, accept: accept, part: filters.part)
                if Task.isCancelled { return ([], false, HadithRankedSearch.ScopedOutcome()) }
                let shown = rows.prefix(limit).map { data.hadiths[$0] }
                // The first screens before the list is handed over, the next ones behind it (2026-12-26).
                // After Search All `shown` is every hit in the book, thousands for a common word, and the
                // list waited while each one was decoded and folded.
                for hadith in shown.prefix(20) {
                    if Task.isCancelled { break }
                    data.prewarmText(rows: hadith.row..<(hadith.row + 1))
                    let strings = hadith.allText
                    HighlightedSnippet.prewarmNormalization(of: [strings.arabic, strings.text, strings.narrator])
                    HadithRow.prewarmCrossLanguageSpans(query: query, text: strings)
                }
                let later = Array(shown.dropFirst(20).prefix(200))
                if !later.isEmpty, !Task.isCancelled {
                    Task.detached(priority: .utility) {
                        for hadith in later {
                            data.prewarmText(rows: hadith.row..<(hadith.row + 1))
                            let strings = hadith.allText
                            HighlightedSnippet.prewarmNormalization(of: [strings.arabic, strings.text, strings.narrator])
                            HadithRow.prewarmCrossLanguageSpans(query: query, text: strings)
                        }
                    }
                }
                // The ranked lane: asked for (Best Match), or the exact scan came back empty and a
                // forgiving answer beats a blank screen. Never on a plain search that found something.
                var ranked = HadithRankedSearch.ScopedOutcome()
                if wantsRanked || rows.isEmpty {
                    ranked = HadithRankedSearch.rankedRows(query: query, book: book, data: data,
                                                           cap: rankedCap, accept: rankedAccept, part: filters.part) ?? ranked
                    for row in ranked.rows.prefix(12) where data.hadiths.indices.contains(row) {
                        if Task.isCancelled { break }
                        data.prewarmText(rows: row..<(row + 1))
                        let strings = data.hadiths[row].allText
                        HighlightedSnippet.prewarmNormalization(of: [strings.arabic, strings.text, strings.narrator])
                        HadithRow.prewarmCrossLanguageSpans(query: ranked.highlight, text: strings)
                    }
                }
                return (shown, rows.count > limit, ranked)
            }
            let result = await withTaskCancellationHandler {
                await scan.value
            } onCancel: {
                scan.cancel()
            }
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard query == searchText.trimmingCharacters(in: .whitespacesAndNewlines), filters == searchFilters else { return }
                // Plain apply - see the aiHits apply note (collection-view assertion).
                inBookMatches = (result.shown, result.hasMore)
                inBookRanked = result.ranked
            }
        }
    }

    /// The chapter headings matching the query, beside the chapters it matches: words only (a number
    /// is a lookup), from three letters, while Show Chapter Headings is on and the filter row shows
    /// chapters. Up to 200 kept, 5 shown at a time.
    private func runHeadingSearch(_ query: String) {
        headingSearchTask?.cancel()
        guard settings.showHadithChapterHeadings, query.count >= 3, !HadithBookData.isNumberQuery(localQuery),
              searchFilters.shows(.chapters, in: .oneBook) else {
            if !headingMatches.shown.isEmpty || headingMatches.total > 0 { headingMatches = ([], 0) }
            return
        }
        let slug = book.slug
        let folded = HadithFold.query(query)
        let letters = searchFilters.letters(for: query)
        headingSearchTask = Task {
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard !Task.isCancelled else { return }
            let found = await Task.detached(priority: .userInitiated) {
                HadithChapterHeadingIndex.shared.search(slug: slug, query: folded, letters: letters, limit: 200)
            }.value
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard query == searchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
                headingMatchLimit = 5
                headingMatches = (found.matches, found.total)
            }
        }
    }

    /// The headings found, each with the hadith it stands above and that hadith's chapter: resolved
    /// before the rows are built, so each row is one view (memory: list rows must be one view).
    private func headingMatchRows(_ data: HadithBookData) -> [(match: HadithChapterHeadingIndex.Match, hadith: HadithBookData.Hadith, chapter: HadithBookData.Chapter)] {
        headingMatches.shown.prefix(headingMatchLimit).compactMap { match in
            guard data.hadiths.indices.contains(match.row) else { return nil }
            let hadith = data.hadiths[match.row]
            return data.chapter(of: hadith).map { (match, hadith, $0) }
        }
    }

    /// One heading the search found: its title, the book's chapter it stands in under it. A tap opens
    /// that chapter at the heading's first hadith, the heading shown above it.
    private func headingMatchLink(_ match: HadithChapterHeadingIndex.Match, hadith: HadithBookData.Hadith,
                                  chapter: HadithBookData.Chapter, data: HadithBookData) -> some View {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let arabic = HadithFold.isArabicScript(query) || (AppLanguage.isArabicScript && !match.heading.arabic.isEmpty)
        let title = arabic ? HadithTashkeel.shown(match.heading.arabic, dots: false, spacing: false)
            : HeadingNoteMarks.split(match.heading.english).text
        return chapterLink(chapter, data: data, scrollToHadithId: hadith.idInBook) {
            VStack(alignment: arabic ? .trailing : .leading, spacing: 3) {
                HighlightedSnippet(source: title, term: query, font: .subheadline.weight(.semibold),
                                   accent: settings.accentColor.color, fg: .primary, lineLimit: 3, reservesSpace: false)
                    .multilineTextAlignment(arabic ? .trailing : .leading)
                    .frame(maxWidth: .infinity, alignment: arabic ? .trailing : .leading)
                    // Left to right for both: `.trailing` is then the right edge for the Arabic in
                    // every interface, and an English title only shows in a left-to-right one.
                    .environment(\.layoutDirection, .leftToRight)
                Text(chapter.displayTitle(in: book))
                    .font(chapter.arabicStandsAlone ? Self.chapterTitleArabicFont(.caption) : .caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 2)
        }
    }

    /// The citation-first reading of a bare number in THIS book: every variant the base owns
    /// (filtered to one when a suffix was typed), the internal row number when the book carries no
    /// citations under it - shared by the debounced search and its synchronous twin.
    private static func citedMatches(_ citation: (base: Int, suffix: String?), in data: HadithBookData) -> [HadithBookData.Hadith] {
        var cited = data.hadiths(citing: citation.base)
        if let suffix = citation.suffix {
            cited = cited.filter { $0.citation == "\(citation.base)\(suffix)" }
        } else if cited.isEmpty, let fallback = data.hadith(uncitedRow: citation.base) {
            cited = [fallback]
        }
        return cited
    }

    /// Both number readings of the live query, nil when it is words: "1:4" is the fourth hadith of
    /// chapter 1 (empty when the book has no such hadith), "15" / "8a" the citation lookup above.
    private func numberMatches(in data: HadithBookData) -> [HadithBookData.Hadith]? {
        let local = localQuery
        if let reference = HadithBookData.chapterHadith(inQuery: local) {
            return data.hadith(chapterPosition: reference.chapter, position: reference.hadith).map { [$0] } ?? []
        }
        if let citation = HadithBookData.citationNumber(inQuery: local) {
            return Self.citedMatches(citation, in: data)
        }
        return nil
    }

    /// Synchronous variant, kept ONLY for user-gesture paths (Ask's context gather, the focus-loss
    /// history check) - never called per keystroke or from body.
    private func matchingHadiths(_ data: HadithBookData) -> (shown: [HadithBookData.Hadith], hasMore: Bool) {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let matches = numberMatches(in: data) { return (matches, false) }
        guard query.count >= 3 else { return ([], false) }
        // Script-aware: an Arabic query can only live in the Arabic text, a Latin one only in the
        // English - so each query pays for exactly ONE field, matched against the fold the pack
        // already carries.
        let folded = HadithFold.query(query)
        let limit = min(hadithMatchLimit, Int.max - 1)
        let rows = data.matchingRows(in: 0..<data.hadiths.count, query: folded, limit: limit + 1, part: searchFilters.part)
        return (rows.prefix(limit).map { data.hadiths[$0] }, rows.count > limit)
    }

    var body: some View {
        let _ = RenderCounter.hit("HadithBookView")
        let _ = ChangePrinter.hit(Self.self)
        Group {
            if let data {
                loadedBody(data)
            } else {
                // The pack is bundled, so this only shows if its file is missing from the app itself.
                EmptyStateView("\(book.displayTitle) could not be opened.", symbol: "book.closed", tint: .orange, size: .page)
                    .padding()
            }
        }
        // The chapter pushes this screen makes by itself, when no tab path is handed in
        // (`onPushChapter` nil outside column mode): a book opened from somewhere other than the Hadith
        // tab's own stack, such as the Daily Hub's "Open in Hadith". A grid tile sets `pushedChapter`;
        // the auto-open sets `autoOpenTarget` (the hadith's chapter, scrolled to it). Until 2026-10-09
        // these rode on iOS 15 hidden `isActive` links that did not exist on iOS 16, so from the Daily
        // Hub a grid tile did nothing and "Open in Hadith" stopped at the chapter list. On the outer
        // container, not the chapters List: the List re-diffs whenever the pushed chapter records Last
        // Read through the store this screen observes. In the Hadith tab both stay nil.
        .pushDestination(isPresented: Binding(
            get: { pushedChapter != nil },
            set: { if !$0 { pushedChapter = nil } }
        )) {
            if let pushedChapter, let data {
                chapterDestination(pushedChapter, data: data)
            }
        }
        .pushDestination(isPresented: Binding(
            get: { autoOpenTarget != nil },
            set: { if !$0 { autoOpenTarget = nil } }
        )) {
            if let autoOpenTarget, let autoOpenHadithID, let data {
                chapterDestination(autoOpenTarget, data: data, scrollToHadithId: autoOpenHadithID)
            }
        }
        // The NARRATORS door at the foot of the chapters. Out here for the same reason as the two
        // pushes above.
        .pushDestination(item: $pushedNarrators) { scope in
            HadithNarratorsIndexView(scope: scope)
        }
        .pushDestination(isPresented: $pushedMostChains) {
            HadithMostChainsView(book: book)
        }
        .pushDestination(isPresented: $pushedNumbers) {
            if let data { LazyDestination { HadithBookNumbersView(book: book, bookData: data) } }
        }
        .pushDestination(item: $pushedGrade) { HadithGradeListView(book: book, category: $0) }
        #if DEBUG
        // `-openBookNumbers` (with `-launchHadithBook <slug>`): the book's pictures, pushed. Headless
        // verification only.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-openBookNumbers"), !pushedNumbers else { return }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            openNumbers()
        }
        #endif
        .task(id: book.slug) { await loadNarratorScope() }
        .task(id: book.slug) { await loadMostChains() }
        .navigationTitle(book.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        // The gear alone, top right. Fullscreen and sharing live in the rows' context menus, not up here.
        .modifier(HadithTrailingToolbar(showHadithSettings: $showHadithSettings))
        // Another grader chosen in there is another question of the grade filters.
        .sheet(isPresented: $showHadithSettings, onDismiss: { searchFilters.adoptStoredPreferences() }) {
            SettingsHadithView()
                .smallMediumSheetPresentation()
        }
        .sheet(isPresented: $showAskAI) {
            if #available(iOS 16.0, *) {
                AskAIChatSheet(initialQuestion: searchText)
            }
        }
        .sheet(isPresented: $showSearchFilterSheet) {
            HadithSearchFilterSheet(filters: $searchFilters, scope: .oneBook)
                .smallMediumSheetPresentation()
        }
    }

    /// The book's pages about itself, each through one of these three: pushed over the chapter list on
    /// the phone, opened in the wide column beside it (`DetailColumn`).
    private func openNarrators(_ scope: HadithNarratorScope) {
        if let detailColumn {
            detailColumn.open { HadithNarratorsIndexView(scope: scope) }
        } else {
            pushedNarrators = scope
        }
    }

    private func openMostChains() {
        if let detailColumn {
            let book = book
            detailColumn.open { HadithMostChainsView(book: book) }
        } else {
            pushedMostChains = true
        }
    }

    private func openNumbers() {
        if let detailColumn, let data {
            let book = book
            detailColumn.open { HadithBookNumbersView(book: book, bookData: data) }
        } else {
            pushedNumbers = true
        }
    }

    private func openGrade(_ category: HadithGradeCategory) {
        if let detailColumn {
            let book = book
            detailColumn.open { HadithGradeListView(book: book, category: category) }
        } else {
            pushedGrade = category
        }
    }

    /// Counts the book's narrators for the door at the foot of its chapters, off the main thread and
    /// a beat after the push: the foot of a list of ninety chapters is not the first thing read.
    /// At once when the book's index is in hand already (a book come back to). The chapters opened
    /// from here find the index made and count their own narrators as they appear.
    private func loadNarratorScope() async {
        let book = book
        var counted: HadithNarratorScope?
        if let ready = HadithNarratorScope.ready(book: book) {
            counted = ready
        } else {
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            let scope = await Task.detached(priority: .utility) { HadithNarratorScope.make(book: book) }.value
            guard !Task.isCancelled else { return }
            counted = scope
        }
        foot.narratorScope = counted
        #if DEBUG
        // `-openBookNarrators` (with `-launchHadithBook <slug>`): the book's narrators, pushed.
        // Headless verification only.
        if ProcessInfo.processInfo.arguments.contains("-openBookNarrators"), let scope = counted, !scope.isEmpty {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if pushedNarrators == nil { openNarrators(scope) }
        }
        #endif
    }

    /// Reads how many of the book's hadiths stand in its list of the most chains, off the main
    /// thread: the door is at the foot of the chapters, and the list is one small block of the pack.
    private func loadMostChains() async {
        let slug = book.slug
        let count = await Task.detached(priority: .utility) {
            HadithIsnadTreeStore.shared.mostChains(slug: slug).count
        }.value
        guard !Task.isCancelled else { return }
        foot.mostChains = (slug, count)
        #if DEBUG
        // `-openBookMostChains` (with `-launchHadithBook <slug>`): the book's list, pushed.
        // Headless verification only.
        if ProcessInfo.processInfo.arguments.contains("-openBookMostChains"), count > 0 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            openMostChains()
        }
        #endif
    }

    /// Decode, while the reader is choosing a chapter, the text each chapter opens on: this book's
    /// last read first (its own row leads the list), then the chapters in order, within what the
    /// text cache spares (`prewarmLandingText`: every chapter of every book on a 4 GB phone, the
    /// first two blocks on a weak or power-saving one). Off the main thread, about 3 ms a block,
    /// and nothing at all when resident already (every return from a chapter runs this again). A
    /// chapter it did not reach decodes its own landing as it opens.
    private func prewarmChapterLandings(_ data: HadithBookData) {
        var landings: [Range<Int>] = []
        if let lastRead = store.lastRead(for: book.slug),
           let hadith = data.hadiths.first(where: { $0.idInBook == lastRead.idInBook }),
           let chapter = data.chapter(of: hadith) {
            landings.append(data.landingRows(of: chapter, at: hadith))
        }
        landings += data.chapters.map { data.landingRows(of: $0) }
        Task.detached(priority: .utility) { data.prewarmLandingText(landings) }
    }

    private func loadedBody(_ data: HadithBookData) -> some View {
        // Matches come from STATE, filled by `runInBookSearch`'s debounced, off-main scan. Computing
        // them here walked up to the whole book (Bukhari's 7,277 hadiths of `.contains`) synchronously
        // on the main thread on every keystroke - the one search path that never got the global
        // sweep's detached treatment.
        let matches = isSearchActive
            ? inBookMatches
            : (shown: [HadithBookData.Hadith](), hasMore: false)
        let shownChapters = filteredChapters
        #if os(iOS)
        // The chapter numbers down the edge, in the list and the grid alike; not while searching.
        let railItems = isSearchActive ? [] : Self.chapterRailItems(shownChapters, data: data, book: book)
        #endif

        return ScrollViewReader { scrollProxy in
        List {
            Group {
                Section {
                    HadithBookHero(book: book,
                                   chapters: data.chapters.count,
                                   hadiths: data.hadiths.count,
                                   showsStory: !isSearchActive,
                                   openNumbers: openNumbers,
                                   openGrade: openGrade)
                }

                // This book's own remembered spot - the Quran's Last Read Ayah, per book. Jumps into
                // the chapter scrolled to the hadith, arrival-marked.
                if !isSearchActive, let lastRead = store.lastRead(for: book.slug) {
                    Section(header: Text("LAST READ")) {
                        // The chapter resolves lazily through `??`: the fallback's full-book scan only
                        // runs for a record whose chapter id no longer exists in the data.
                        if let chapter = data.chapters.first(where: { $0.id == lastRead.chapterId })
                            ?? data.hadiths.first(where: { $0.idInBook == lastRead.idInBook })
                                .flatMap({ resolved in data.chapters.first { $0.id == resolved.chapterId } }) {
                            chapterLink(chapter, data: data, scrollToHadithId: lastRead.idInBook) {
                                lastReadRow(lastRead)
                            }
                        } else {
                            ColumnLink {
                                // byRowNumber: a stale record's key is a row number, not a citation -
                                // citation-first reading would open a different hadith in drifted books.
                                HadithReferenceView(book: book, chapter: nil, hadith: lastRead.idInBook, byRowNumber: true)
                            } label: {
                                lastReadRow(lastRead)
                            }
                        }
                    }
                }

                // While searching: chapter matches first, then hadith matches - each page-sized with
                // load-more controls, the Quran search's way.
                if isSearchActive {
                    // The Ask AI row - ALWAYS present while searching, results or none - under the
                    // same accent ASK AI header as the Quran search: it opens the chat with this query
                    // as its first question.
                    // (Not for a number reading: "1:4" is a lookup, there is no question in it. And from
                    // three letters, the tabs' and a surah's rule since 2026-12-13.)
                    if OnDeviceAsk.isAvailable, !HadithBookData.isNumberQuery(localQuery),
                       searchText.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3,
                       searchFilters.shows(.ai, in: .oneBook) {
                        Section(header: askAIHeader) {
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
                    }

                    // Matching chapters sit ABOVE the AI/keyword switch (the Quran search's surah-list
                    // rule): navigation, not a competing result kind, so they show in both modes.
                    if !shownChapters.isEmpty {
                        Section(header: SectionPillHeader(title: String(localized: "MATCHING CHAPTERS"), count: shownChapters.count, countText: SearchResultCount.text(shownChapters.count, .chapter))) {
                            ForEach(shownChapters.prefix(chapterMatchLimit)) { chapter in
                                chapterRowLink(chapter, data: data)
                            }

                            HadithLoadMoreControls(label: String(localized: "chapter matches"), hasMore: shownChapters.count > chapterMatchLimit, limit: $chapterMatchLimit)
                        }
                    }

                    // The compilers' own chapter headings inside the book's chapters (al-Bukhari's
                    // "How the Divine Revelation started"), navigation like the chapters above.
                    if !headingMatches.shown.isEmpty {
                        Section(header: SectionPillHeader(title: String(localized: "MATCHING HEADINGS"), count: headingMatches.total,
                                                          countText: SearchResultCount.text(min(headingMatches.shown.count, headingMatches.total), .heading,
                                                                                            total: headingMatches.total))) {
                            ForEach(headingMatchRows(data), id: \.match.id) { row in
                                headingMatchLink(row.match, hadith: row.hadith, chapter: row.chapter, data: data)
                            }

                            HadithLoadMoreControls(label: String(localized: "heading matches"), hasMore: headingMatches.shown.count > headingMatchLimit, limit: $headingMatchLimit)
                        }
                    }

                    // Both HADITH result kinds landed: ONE segmented switch decides which list fills
                    // the page (the Quran search's rule). With only one kind present, no picker.
                    // The ranked list stands in for the exact one under Best Match, and whenever the
                    // exact scan found nothing (see `inBookRanked`).
                    let showsRanked = !inBookRanked.isEmpty && (searchFilters.sort == .relevance || matches.shown.isEmpty)
                    let showResultsPicker = !aiHits.isEmpty && (!matches.shown.isEmpty || showsRanked)
                    if showResultsPicker {
                        Section {
                            Picker("Results", selection: $showBookKeywordResults) {
                                Text("AI Results").tag(false)
                                Text("Keyword Results").tag(true)
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    let keywordVisible = !showResultsPicker || showBookKeywordResults

                    // AI matches appear AUTOMATICALLY at the very top, the Quran ayah search's exact
                    // grammar - no mode to enter.
                    if !showResultsPicker || !showBookKeywordResults {
                        aiMatchesSection(data)
                    }

                    // Hadith matches, the Quran ayah-search way: compact rows grouped per chapter,
                    // each group with its own count pill; tapping one opens the chapter scrolled to it.
                    if keywordVisible {
                        if showsRanked {
                            rankedMatchesSection(data)
                        } else {
                            hadithMatchesSections(data, matches: matches)
                        }
                    }

                    if shownChapters.isEmpty && headingMatches.shown.isEmpty && matches.shown.isEmpty && !showsRanked {
                        Section {
                            EmptyStateView(aiHits.isEmpty
                                           ? (searchFilters.hasSessionFilters ? "No matches with these filters." : "No matches found.")
                                           : "No keyword matches. See the AI results above.",
                                           symbol: "text.magnifyingglass", size: aiHits.isEmpty ? .page : .row)
                            ExactLettersOffRow(isOn: $searchFilters.exactLetters)
                        } footer: {
                            if searchFilters.hasSessionFilters, aiHits.isEmpty {
                                Text("The filters above narrow this search. Reset them to search the whole book.")
                            }
                        }
                    }
                } else {
                    // The Quran surah list's shape: the header stands alone, then each chapter is its own
                    // Section - separate glass cards with compact spacing between them.
                    Section(header: chaptersSectionHeader(data)) { }
                        .padding(.bottom, -12)

                    if showsGrid {
                        Section {
                            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a
                            // different height on each self-sizing pass, which iOS 26 traps on. One
                            // grid row per List row (`tileGridChunk`), each with an id the chapter
                            // rail lands on; it was every chapter in one row (Bukhari's 97 tiles).
                            let chunk = tileGridChunk(columns: chapterGridColumns)
                            ForEach(Array(stride(from: 0, to: shownChapters.count, by: chunk)), id: \.self) { start in
                                SummaryTileGrid(columns: chapterGridColumns) {
                                    ForEach(shownChapters[start..<min(start + chunk, shownChapters.count)]) { chapter in
                                        chapterGridTile(chapter, data: data)
                                    }
                                }
                                .tileGridChunkRow(start: start, count: shownChapters.count, chunk: chunk)
                                .id(Self.chapterGridRowID(start))
                            }
                        }
                    } else {
                        ForEach(shownChapters) { chapter in
                            Section {
                                chapterRowLink(chapter, data: data)
                            }
                        }
                    }

                    // The book's narrators, at its foot: everyone its chains name and no one else,
                    // and under them the book's hadiths that come down by the most chains
                    // (`HadithBookNarratorsFoot`).
                    HadithBookNarratorsFoot(
                        model: foot,
                        book: book,
                        openNarrators: { scope in
                            // One push at a time: not while a tile's chapter is on its way.
                            guard pushedChapter == nil, autoOpenTarget == nil else { return }
                            openNarrators(scope)
                        },
                        openMostChains: {
                            guard pushedChapter == nil, autoOpenTarget == nil else { return }
                            openMostChains()
                        }
                    )
                }
            }
            .themedListRowBackground()
        }
        #if os(iOS)
        .jumpIndexRailRoom(railItems)
        #endif
        // Column mode: this is the CONTENT column and the reading column beside it shows the Now
        // Playing bar - suppress the duplicate here (same rule as the catalog and the Quran sidebar).
        .applyConditionalListStyle(disableNowPlayingInset: usesColumnNavigation)
        .compactListSectionSpacing()
        #if os(iOS)
        .jumpIndexRail(railItems, accessibilityName: String(localized: "Chapter index"), proxy: scrollProxy) { item -> String? in
            guard shownChapters.indices.contains(item.id) else { return nil }
            let chunk = tileGridChunk(columns: chapterGridColumns)
            return showsGrid
                ? Self.chapterGridRowID(item.id - item.id % chunk)
                : "hadith-chapter-\(shownChapters[item.id].id)"
        }
        #endif
        // No pinned book header here: the navigation title already names the book, and the CHAPTERS
        // header carries the counts - a floating bar was pure repetition on this screen.
        // The grid/list flip animates, same as the catalog.
        .animation(.easeInOut, value: showsGrid)
        // NOTE: the screen's own chapter pushes (grid tile, auto-open) deliberately do NOT live here.
        // The pushed chapter's Last Read record publishes through the store THIS screen observes, which
        // re-diffs the List (for a first read it inserts the whole LAST READ section), and a push hung
        // off something that re-diffs is a push that can be torn down. They sit on the outer container
        // in `body` instead, where the List's content can't reach them.
        .onAppear {
            // (No AI index build on open any more: the all-books corpus loads or builds on the first
            // AI-eligible query, from `runAISearch`.)

            // The order and the Show choices are one preference shared with the tab root and the
            // chapter screen; coming back from either picks up what was chosen there.
            searchFilters.adoptStoredPreferences()
            // This book's chains of narrators, its similar-narration lists, its links to the Hadith
            // Encyclopedia's explanations and the counts each row says under its reference, inflated
            // off the main thread while the reader picks a chapter, so its rows' first question is a
            // lookup (`HadithStore.prewarmRowPacks`, which every other road into a chapter calls too).
            HadithStore.prewarmRowPacks(slug: book.slug)
            // And the text each chapter opens on, so the chapter opens with its rows.
            prewarmChapterLandings(data)

            #if DEBUG
            // `-hadithBookSearch <term>` (with `-launchHadithBook <slug>`): the in-book search, headless.
            Self.debugSeed("-hadithBookSearch") { if searchText.isEmpty { searchText = $0 } }
            #endif

            // Resolve and push the target chapter once, after this screen settles (an immediate
            // isActive flip on arrival is unreliable in the pre-NavigationStack containers).
            guard !didAutoOpen, let targetID = autoOpenHadithID else {
                // No deep link: in column mode the detail needs something to read. Only when it isn't
                // already on THIS book - coming back from the books list must not throw away the chapter
                // the reader was on.
                if usesColumnNavigation, columnSelection.bookSlug != book.slug {
                    selectDefaultChapter(data)
                }
                return
            }
            didAutoOpen = true
            guard let hadith = data.hadiths.first(where: { $0.idInBook == targetID }),
                  let chapter = data.chapters.first(where: { $0.id == hadith.chapterId }) else { return }
            // Column mode has no push to make - the deep-linked chapter just becomes the detail column,
            // with the chapter list beside it (which is what the push was protecting on iPhone).
            guard !usesColumnNavigation else {
                selectChapter(chapter, data: data, scrollToHadithId: targetID)
                return
            }
            // The stack takes the chapter as soon as this screen's own push has begun (the two slides
            // still run one after the other). The older push by flag is the one that needs the screen
            // to have settled first.
            DispatchQueue.main.asyncAfter(deadline: .now() + (onPushChapter == nil ? 0.35 : LinkLanding.settle)) {
                if let onPushChapter {
                    // iOS 16 stack: append the chapter to the tab root's path (immune to re-renders).
                    onPushChapter(chapter, targetID)
                } else if pushedChapter == nil {
                    // Never raise both of the screen's push flags: a tile tapped inside the delay wins.
                    autoOpenTarget = chapter
                }
            }
        }
        .onChange(of: searchText) { text in
            // A new query starts back at the first page of matches, on the AI list.
            chapterMatchLimit = 5
            hadithMatchLimit = 5
            rankedMatchLimit = 5
            rankedHadithLimit = Self.rankedHadithCap
            showBookKeywordResults = HadithView.opensOnKeywordResults
            runInBookSearch(data)
            runAISearch(query: text, data: data)
        }
        // A pressed filter button is a new search: back to page one, both lanes re-run.
        .onChange(of: searchFilters) { filters in
            filters.persistPreferences()
            chapterMatchLimit = 5
            rankedMatchLimit = 5
            rankedHadithLimit = Self.rankedHadithCap
            if hadithMatchLimit != 5 {
                // The limit's own onChange below re-runs the scan.
                hadithMatchLimit = 5
            } else {
                runInBookSearch(data)
            }
            runAISearch(query: searchText, data: data)
        }
        // Load-more bumps the limit; re-run the (debounced, off-main) scan for the bigger page.
        .onChange(of: hadithMatchLimit) { _ in
            runInBookSearch(data)
        }
        // Search All Matches under Best Match lifts the engine's cap; the same scan ranks the whole book.
        .onChange(of: rankedHadithLimit) { _ in
            runInBookSearch(data)
        }
        // The one-time vector build finishing mid-query: surface the results without another keystroke.
        .onChange(of: semanticEngine.readyCorpora) { ready in
            guard ready.contains(semanticCorpusID), !searchText.isEmpty else { return }
            runAISearch(query: searchText, data: data)
        }
        .onChange(of: pendingScrollToChapterId) { chapterId in
            guard let chapterId else { return }
            pendingScrollToChapterId = nil
            // Clear the search so the chapters exist, then land on this one: its row, or in the grid the
            // row its tile sits in (a tile's own id is unknown to the List until that row is built).
            let place = data.chapters.firstIndex { $0.id == chapterId } ?? 0
            let target = showsGrid
                ? Self.chapterGridRowID(place - place % tileGridChunk(columns: chapterGridColumns))
                : "hadith-chapter-\(chapterId)"
            // Out of a search the list lands, it does not slide: the whole list has only just come back,
            // unmeasured, and a slide across it shows empty screens and stops short.
            let leavingSearch = !searchText.isEmpty
            searchText = ""
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                withAnimation(leavingSearch ? nil : .default) {
                    scrollProxy.scrollTo(target, anchor: .top)
                }
            }
        }
        // Apple Music-style: the bottom search bar minimizes while scrolling down. The whole bottom
        // bar is the tab root's exact grammar: just the field. On the List itself, before the help
        // card and the filter row (a horizontal ScrollView) join the tree, for the reason the tab
        // root gives: `onScrollGeometryChange` must see one scroll view.
        .collapseBarsOnScroll($barsCollapsed)
        // Recent searches float over the list top while the field is focused and empty (the tab
        // root's help card, minus the help: a book search needs no syntax guide).
        .overlay(alignment: .top) {
            bookSearchHelpOverlay
                .animation(.easeInOut, value: isBookSearchFocused)
        }
        // The tab root's filter buttons, mounted the same way: above the results while a search is
        // live (the field focused or holding text; a filter alone keeps its setting but not the row),
        // applied after the recent-searches card so the card sits under the row.
        .adaptiveSafeArea(edge: .top, spacing: 0) {
            if isBookSearchFocused || isSearchActive {
                HadithSearchFilterBar(filters: $searchFilters, scope: .oneBook) { showSearchFilterSheet = true }
                    .background {
                        if #unavailable(iOS 26.0) {
                            Rectangle().fill(.bar).ignoresSafeArea(edges: .top)
                        }
                    }
            }
        }
        // The result rows paint by the Match button's rule, not only filter by it.
        .environment(\.searchWordRule, searchFilters.highlightWordRule(for: searchText))
        .environment(\.hadithSearchPart, searchFilters.part)
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                SearchBar(
                    text: $searchText,
                    placeholder: String(localized: "Search this book"),
                    onFocusChanged: { focused in
                        withAnimation { isBookSearchFocused = focused }
                        // Leaving the field with a query that found something joins the shared
                        // recent-searches chips (the tab root's rule).
                        if !focused, isSearchActive,
                           !filteredChapters.isEmpty || !inBookRanked.isEmpty || !matchingHadiths(data).shown.isEmpty {
                            persistSearchHistoryIfNeeded()
                        }
                    }
                )
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .minimizedBarStyle(barsCollapsed && !isBookSearchFocused)
            }
            .background(Color.white.opacity(0.00001))
            .transaction { $0.animation = nil }
        }
        }
    }

    @ViewBuilder
    private var bookSearchHelpOverlay: some View {
        if isBookSearchFocused,
           searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !settings.hadithSearchHistory.isEmpty {
            HadithRecentSearches(searchText: $searchText)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .conditionalGlassEffect(rectangle: true)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    private func persistSearchHistoryIfNeeded() {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else { return }
        if lastSavedSearchQuery.caseInsensitiveCompare(trimmed) == .orderedSame { return }
        settings.addHadithSearchHistory(trimmed)
        lastSavedSearchQuery = trimmed
    }

    /// This book's remembered spot, as a row - the reference, how long ago, and both previews.
    private func lastReadRow(_ lastRead: HadithLastRead) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(lastRead.displayReference)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)

                Spacer(minLength: 8)

                // Same "Today 5:30 PM" form as the Quran history rows and the Hadith tab's card -
                // this row used a bare relative age ("5 minutes") and matched neither.
                historyTimestampLabel(lastRead.timestamp)
            }

            if settings.showHadithArabic, !lastRead.arabicPreview.isEmpty {
                HadithArabicPreview(text: lastRead.arabicPreview)
            }

            if settings.showHadithEnglish, !lastRead.englishPreview.isEmpty {
                Text(lastRead.englishPreview)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .reservedLineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
        }
        .padding(.vertical, 2)
    }

    /// CHAPTERS, with how many chapters and hadiths the book has: numbers Abu wants kept (2026-12-24, the
    /// day they were taken off: "I don't like u getting rid of chapters and Hadiths numbers").
    private func chaptersSectionHeader(_ data: HadithBookData) -> some View {
        SectionHeaderLine(String(localized: "CHAPTERS")) {
            // Chapters, then hadiths: the same order as the catalog's counts, abbreviated in the split
            // view's narrow content column so neither ellipsizes.
            if usesColumnNavigation {
                statPill(String(localized: "\(data.chapters.count) Ch"))
                statPill(String(localized: "\(data.hadiths.count) Ha"))
            } else {
                statPill(data.chapters.count == 1 ? String(localized: "\(data.chapters.count) Chapter") : String(localized: "\(data.chapters.count) Chapters"))
                statPill(String(localized: "\(data.hadiths.count) Hadiths"))
            }
        }
        // No group-wide shrink: it shrank each pill to its own size once the header stacked. The
        // header already drops its pills under the title when they don't fit.
    }

    /// A small stat chip on the content surface, in the count-pill language, padded to match the catalog's `statChip`,
    /// which had to tighten to survive the narrow content column.
    private func statPill(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(settings.accentColor.color)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .contentSurface(chip: .caption2)
    }

    /// "ASK AI" with the sparkles glyph in the header gray, as the Quran search's `askAIHeader` draws it, for this book.
    private var askAIHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
            Text("ASK AI")

            Spacer()
        }
    }

    /// The AI (semantic) matches for the live query, shown automatically: build progress the first time,
    /// then the ranked matches - each the standard compact hadith row, landing in its chapter scrolled
    /// to the hadith, exactly like the keyword matches. Deliberately SILENT otherwise (Arabic query,
    /// build failed, no semantic matches): an automatic section must never nag.
    @ViewBuilder
    private func aiMatchesSection(_ data: HadithBookData) -> some View {
        if aiQueryEligible {
            if semanticEngine.isReady(semanticCorpusID) {
                if !aiHits.isEmpty {
                    // The keyword matches' grammar: the sparkles TOTAL pill up top, then one section
                    // per chapter with its own count - the same split `hadithMatchesSections` gives
                    // the keyword hits, so both lists read identically.
                    Section(header: SectionPillHeader(title: String(localized: "AI MATCHES"), count: aiHits.count, icon: "sparkles",
                                                      countText: SearchResultCount.grouped(aiHits.count, .hadith, groups: Set(aiHits.map(\.chapterId)).count, .chapter))) {
                        EmptyView()
                    }
                    .padding(.bottom, -12)

                    ForEach(hadithMatchGroups(data, shown: aiHits)) { group in
                        Section {
                            ForEach(group.shown) { hadith in
                                // Land in the chapter, scrolled to the hadith - the keyword matches' arrival.
                                chapterLink(group.chapter, data: data, scrollToHadithId: hadith.idInBook) {
                                    HadithRow(book: book, hadith: hadith, searchText: searchText, compact: true).equatable()
                                }
                            }
                        } header: {
                            HStack(spacing: 8) {
                                Text(group.chapter.displayTitle.uppercased())
                                    .lineLimit(1)

                                Spacer()

                                CountPill(count: group.shown.count, countText: SearchResultCount.text(group.shown.count, .hadith))
                            }
                        }
                    }
                }
            } else if !semanticEngine.failedCorpora.contains(semanticCorpusID),
                      isGatheringCorpus || HadithSemanticCorpus.isGathering || semanticEngine.isBuilding(semanticCorpusID) {
                Section { AISearchStatusRow(corpusID: semanticCorpusID, failed: false) }
            }
        }
    }

    /// One chapter's slice of the shown match page.
    private struct HadithMatchGroup: Identifiable {
        let chapter: HadithBookData.Chapter
        let shown: [HadithBookData.Hadith]
        var id: Int { chapter.id }
    }

    /// The shown page of hadith matches grouped by chapter in book order - the Quran search's
    /// per-surah grouping.
    private func hadithMatchGroups(
        _ data: HadithBookData,
        shown: [HadithBookData.Hadith]
    ) -> [HadithMatchGroup] {
        var order: [Int] = []
        var byChapter: [Int: [HadithBookData.Hadith]] = [:]
        for hadith in shown {
            if byChapter[hadith.chapterId] == nil { order.append(hadith.chapterId) }
            byChapter[hadith.chapterId, default: []].append(hadith)
        }

        return order.compactMap { chapterId in
            guard let chapter = data.chapters.first(where: { $0.id == chapterId }) else { return nil }
            return HadithMatchGroup(chapter: chapter, shown: byChapter[chapterId] ?? [])
        }
    }

    /// What a match row paints: the typed words, or nothing for a number reading ("1:4", "bukhari
    /// 15"), where the number is the row's identity and a forced closest-word span would be noise.
    private var highlightTerm: String {
        HadithBookData.isNumberQuery(localQuery) ? "" : searchText
    }

    @ViewBuilder
    private func hadithMatchesSections(_ data: HadithBookData, matches: (shown: [HadithBookData.Hadith], hasMore: Bool)) -> some View {
        if !matches.shown.isEmpty {
            let groups = hadithMatchGroups(data, shown: matches.shown)
            ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                Section(header: matchGroupHeader(group, isFirst: index == 0, matches: matches)) {
                    if index == 0 {
                        // The Search All card at the head of the list; the Load More card under it
                        // stays. The scan stops one past its page, so the total is unknown until then.
                        if matches.hasMore {
                            HadithSearchAllRow(shown: matches.shown.count, isLoading: hadithMatchLimit == Int.max) {
                                hadithMatchLimit = Int.max
                            }
                        }
                        // The first group still names its chapter, under the overall header.
                        HStack(spacing: 8) {
                            Text(group.chapter.displayTitle)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(settings.accentColor.color)
                                .lineLimit(1)

                            Spacer()

                            CountPill(count: group.shown.count, countText: SearchResultCount.text(group.shown.count, .hadith))
                        }
                    }

                    ForEach(group.shown) { hadith in
                        chapterLink(group.chapter, data: data, scrollToHadithId: hadith.idInBook) {
                            HadithRow(book: book, hadith: hadith, searchText: highlightTerm, compact: true).equatable()
                        }
                    }

                    if index == groups.count - 1 {
                        HadithLoadMoreControls(label: String(localized: "hadith matches"), hasMore: matches.hasMore, limit: $hadithMatchLimit)
                    }
                }
            }
        }
    }

    /// The ranked list (see `inBookRanked`): best first, so it is NOT grouped by chapter the way the
    /// book-ordered matches are. Each row lands in its chapter, scrolled to the hadith, like theirs.
    @ViewBuilder
    private func rankedMatchesSection(_ data: HadithBookData) -> some View {
        let hadiths = inBookRanked.rows.compactMap { data.hadiths.indices.contains($0) ? data.hadiths[$0] : nil }
        let bestMatch = searchFilters.sort == .relevance
        // Best Match keeps the list's own name (the capsule says the order); the closest-words list
        // under the book's order says what it is.
        Section(header: SectionPillHeader(title: bestMatch ? String(localized: "MATCHING HADITHS") : String(localized: "CLOSEST HADITHS"),
                                          count: hadiths.count, overflow: inBookRanked.total > hadiths.count || inBookRanked.hasMore,
                                          countText: SearchResultCount.grouped(hadiths.count, .hadith, groups: Set(hadiths.map(\.chapterId)).count, .chapter,
                                              overflow: inBookRanked.total > hadiths.count || inBookRanked.hasMore),
                                          sortMenu: inBookSortMenu)) {
            rankedNotice(exactFoundNothing: inBookMatches.shown.isEmpty)

            // The Search All card: every ranked row on screen, and the engine's cap lifted (the
            // whole book re-ranked) when more matched than it kept. Under a grading or a Match rule
            // the total is a floor until then (see `ScopedOutcome.hasMore`), so the card shows none.
            if hadiths.count > rankedMatchLimit || inBookRanked.hasMore {
                let rankedTotal: Int? = inBookRanked.hasMore && inBookRanked.total <= hadiths.count ? nil : inBookRanked.total
                HadithSearchAllRow(shown: min(rankedMatchLimit, hadiths.count), total: rankedTotal,
                                   isLoading: rankedHadithLimit == Int.max && inBookRanked.hasMore) {
                    rankedMatchLimit = Int.max
                    if inBookRanked.hasMore { rankedHadithLimit = Int.max }
                }
            }

            // Each hadith's chapter is found HERE, not by an `if let` in the row: a row that may be
            // nothing is one the List has to build to count (see `OneRow`).
            let placed = hadiths.prefix(rankedMatchLimit).compactMap { hadith in
                data.chapter(of: hadith).map { (hadith: hadith, chapter: $0) }
            }
            ForEach(placed, id: \.hadith.id) { match in
                chapterLink(match.chapter, data: data, scrollToHadithId: match.hadith.idInBook) {
                    // The ranked rows paint the words the engine matched (a corrected spelling,
                    // say), or a corrected hit would show no highlight at all.
                    HadithRow(book: book, hadith: match.hadith,
                              searchText: inBookRanked.highlight.isEmpty ? searchText : inBookRanked.highlight,
                              compact: true).equatable()
                }
            }

            HadithLoadMoreControls(label: String(localized: "hadith matches"), hasMore: hadiths.count > rankedMatchLimit, limit: $rankedMatchLimit)
        }
    }

    /// The in-book list's order beside its count (`ResultsSortMenu`): chapter by chapter, or Best Match.
    private var inBookSortMenu: ResultsSortMenu {
        ResultsSortMenu(orderTitle: String(localized: "By Chapter"), bestMatch: Binding(
            get: { searchFilters.sort == .relevance },
            set: { searchFilters.sort = $0 ? .relevance : .collection }
        ))
    }

    /// One line above the ranked results saying what was searched for when it was not what was typed.
    @ViewBuilder
    private func rankedNotice(exactFoundNothing: Bool) -> some View {
        if !inBookRanked.corrections.isEmpty {
            let to = inBookRanked.corrections.quotedWords(\.to)
            let from = inBookRanked.corrections.quotedWords(\.from)
            Text("Showing results for \(to) instead of \(from).")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if inBookRanked.relaxed {
            Text("No hadith carries every word. These carry the most of them.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if exactFoundNothing {
            Text("No hadith has these exact words. These are the closest: another word ending, or the words apart.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func matchGroupHeader(_ group: HadithMatchGroup, isFirst: Bool, matches: (shown: [HadithBookData.Hadith], hasMore: Bool)) -> some View {
        if isFirst {
            SectionPillHeader(title: String(localized: "MATCHING HADITHS"), count: matches.shown.count,
                              countText: SearchResultCount.grouped(matches.shown.count, .hadith,
                                  groups: Set(matches.shown.map(\.chapterId)).count, .chapter, overflow: matches.hasMore),
                              sortMenu: inBookSortMenu)
        } else {
            SectionPillHeader(title: group.chapter.displayTitle.uppercased(), count: group.shown.count,
                              countText: SearchResultCount.text(group.shown.count, .hadith))
        }
    }

    /// Opening a chapter, in whichever navigation this screen is running: a push on iPhone, a swap of the
    /// detail column on iPad/Mac. The Quran tab's `quranNavigationLink`, for chapters - every row that
    /// opens a chapter (browsing, search matches, AI matches, last read) goes through this one place.
    ///
    /// The branch sits inside `OneRow`: these are List rows, and a bare branch made each of them a row
    /// the List builds to count and re-inserts after a scroll (see `OneRow`). A caller's cell modifiers
    /// (`rowSelectionHighlight`, swipes, `id`) go on what this returns, as they always did.
    private func chapterLink<Label: View>(
        _ chapter: HadithBookData.Chapter,
        data: HadithBookData,
        scrollToHadithId: Int? = nil,
        @ViewBuilder label: () -> Label
    ) -> some View {
        OneRow {
            if usesColumnNavigation {
                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        selectChapter(chapter, data: data, scrollToHadithId: scrollToHadithId)
                    }
                } label: {
                    HStack(spacing: 8) {
                        label()
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink {
                    LazyDestination {
                        chapterDestination(chapter, data: data, scrollToHadithId: scrollToHadithId)
                    }
                } label: {
                    label()
                }
            }
        }
    }

    /// The chapter reader this screen pushes (see `HadithChapterDestination`).
    private func chapterDestination(_ chapter: HadithBookData.Chapter, data: HadithBookData,
                                    scrollToHadithId: Int? = nil) -> some View {
        HadithChapterDestination(book: book, bookData: data, chapter: chapter, scrollToHadithId: scrollToHadithId)
            .equatable()
    }

    /// One chapter row with its full grammar - the link, context menu, swipes, and scroll id - shared by
    /// the browsing list and the search results.
    private func chapterRowLink(_ chapter: HadithBookData.Chapter, data: HadithBookData) -> some View {
        RenderCounter.hit("built.chapterRow")
        let isCurrent = isReaderChapter(chapter)
        return chapterLink(chapter, data: data) {
            chapterRow(chapter, data: data)
        }
        // Column mode only: the left list stays truthful about what fills the right, including
        // after the reader swaps chapters from inside the reader itself. The SHARED row
        // highlight (2026-10-05), not a hand-rolled fill: this one was accent at 0.18 behind a
        // 12 pt corner while the Quran rows drew nothing and the Settings sidebar used the
        // system tint, which is how the three tabs came to mark a selected row three different
        // ways (Abu: "sometimes it gets highlighted then it stops sometimes it doesnt
        // highlight at all"). On the row, not the label: it is the row's whole cell.
        .rowSelectionHighlight(isCurrent, isActive: usesColumnNavigation)
        .contextMenu { chapterContextMenu(chapter, data: data) }
        // The surah rows' swipe language, icon-only: favorite leading (after a search result's Scroll
        // Down), scroll-to trailing.
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            if !searchText.isEmpty { ScrollDownButton { pendingScrollToChapterId = chapter.id } }

            Button {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    store.toggleChapterFavoriteOrConfirm(book: book, chapter: chapter)
                }
            } label: {
                Label(store.isChapterFavorite(slug: book.slug, chapterId: chapter.id) ? "Unfavorite Chapter" : "Favorite Chapter",
                      systemImage: store.isChapterFavorite(slug: book.slug, chapterId: chapter.id) ? "star.fill" : "star")
            }
            .tint(settings.accentColor.color)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button {
                settings.hapticFeedback()
                pendingScrollToChapterId = chapter.id
            } label: {
                Label("Scroll Down", systemImage: "arrow.down.circle")
            }
            .tint(.secondary)
        }
        .id("hadith-chapter-\(chapter.id)")
    }

    /// Column mode: the chapter the detail column is reading, followed through the reader's own
    /// Previous/Next. Shared by the row's tint and the tile's ring so the two can never disagree; the
    /// book check is a backstop, because chapter ids repeat from book to book.
    private func isReaderChapter(_ chapter: HadithBookData.Chapter) -> Bool {
        usesColumnNavigation
            && columnSelection.bookSlug == book.slug
            && columnSelection.currentChapterID == chapter.id
    }

    /// The chapter's place in the book, 1-based (0 for an introduction that opens it): what the
    /// badge and "CHAPTER N" header show.
    private func chapterOrdinal(_ chapter: HadithBookData.Chapter, data: HadithBookData) -> Int {
        chapterStats(data).ordinals[chapter.id] ?? 1
    }

    private var chapterBadgeWidth: CGFloat {
        // Measured once per text size, not once per chapter row (2026-12-26).
        BadgeWidthCache.width(template: "100")
    }

    /// "Hadiths 100-200" - which hadith numbers this chapter spans.
    /// A hadith number as a citation, never grouped ("1302", not "1,302"), in the interface's digits.
    /// A count is grouped; a citation number is a name.
    static func citation(_ number: Int) -> String {
        HadithDigits.display(String(number))
    }

    private func chapterRangeText(_ chapter: HadithBookData.Chapter, data: HadithBookData) -> String? {
        chapterStats(data).ranges[chapter.id].map(Self.chapterRangeText)
    }

    private static func chapterRangeText(_ range: ClosedRange<Int>) -> String {
        range.lowerBound == range.upperBound
            ? String(localized: "Hadith \(citation(range.lowerBound))")
            : String(localized: "Hadiths \(citation(range.lowerBound))-\(citation(range.upperBound))")
    }

    /// "8-58": the same span with no unit, where a count beside it carries the unit (Abu, 2026-12-13:
    /// "say the range of Hadiths with no units then say how many Hadiths like 5-10 • 10 Hadiths").
    private func chapterSpanNumbers(_ chapter: HadithBookData.Chapter, data: HadithBookData) -> String? {
        chapterStats(data).ranges[chapter.id].map(Self.chapterSpanNumbers)
    }

    private static func chapterSpanNumbers(_ range: ClosedRange<Int>) -> String {
        range.lowerBound == range.upperBound
            ? citation(range.lowerBound)
            : "\(citation(range.lowerBound))-\(citation(range.upperBound))"
    }

    /// The SurahRow number pill, for a chapter: full row height, tinted when favorited, and the tap
    /// itself toggles the favorite.
    @ViewBuilder
    private func chapterNumberPill(_ chapter: HadithBookData.Chapter, data: HadithBookData) -> some View {
        let favorite = store.isChapterFavorite(slug: book.slug, chapterId: chapter.id)
        // The Quran's continue-reading grammar: a book badge (no tint) marks where you left off.
        let isLastRead = store.lastRead(for: book.slug)?.chapterId == chapter.id
        ZStack(alignment: .topTrailing) {
            Text("\(chapterOrdinal(chapter, data: data))")
                .font(.caption.weight(.bold))
                .foregroundColor(settings.accentColor.color)
                .frame(width: chapterBadgeWidth)
                .frame(maxHeight: .infinity)
                .contentSurface(
                    useColor: favorite ? 0.3 : nil,
                    customTint: favorite ? settings.accentColor.color : nil,
                    inRow: true
                )
                .onTapGesture {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        store.toggleChapterFavoriteOrConfirm(book: book, chapter: chapter)
                    }
                }
                .accessibilityLabel("Chapter \(chapterOrdinal(chapter, data: data))\(isLastRead ? String(localized: ", last read") : "")")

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

    private func chapterRow(_ chapter: HadithBookData.Chapter, data: HadithBookData) -> some View {
        HStack(alignment: .center) {
            chapterNumberPill(chapter, data: data)
                .padding(.trailing, 2)

            // One name, so one line: centred on its number, the count over the span beside it.
            if chapter.arabicStandsAlone {
                Self.chapterTitle(chapter, book: book, term: searchText)
                    .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing, spacing: 3) {
                    if let count = chapterStats(data).counts[chapter.id] {
                        CountPill(count: count)
                    }
                    chapterSpanLabel(chapter, data: data)
                }
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        // The whole name, on a second line when it needs one (Abu, 2026-12-14: "chapter
                        // headings chopped"): on one line a few hundred of the shelf's chapters ended in "...".
                        Self.chapterTitle(chapter, book: book, term: searchText)

                        Spacer(minLength: 8)

                        if let count = chapterStats(data).counts[chapter.id] {
                            CountPill(count: count)
                        }
                    }

                    // The Arabic name and the span share one row: Arabic under the English title,
                    // the range under the count pill. In the Arabic interface the title above IS the
                    // Arabic name, so the row keeps only the range.
                    HStack(alignment: .firstTextBaseline) {
                        if !chapter.titleIsArabic, !chapter.arabic.isEmpty {
                            // The chapter number in Arabic-Indic digits beside the Arabic name, matching
                            // the grid tile - both scripts carry the number.
                            // The surah row's colours: the number carries the accent, the Arabic name
                            // is content in the primary colour (2026-10-26).
                            // A number the Arabic face cannot ring whole (`ArabicNumberFace`) is set in
                            // the system face, rounded like the rest of the interface.
                            let ordinal = chapterOrdinal(chapter, data: data)
                            let plainDigits = settings.useFontArabic && !ArabicNumberFace.draws(ordinal, in: settings.nonQuranArabicFontName)
                            Text(arabicNumberString(from: ordinal))
                                .font(settings.useFontArabic && !plainDigits
                                    ? Font.arabic(settings.nonQuranArabicFontName, size: UIFont.preferredFont(forTextStyle: .caption1).pointSize + 2)
                                    : .caption.weight(.semibold))
                                .arabicFontDesign(custom: settings.islamUsesCustomArabicFace && !plainDigits)
                                .foregroundColor(settings.accentColor.color)
                                .layoutPriority(1)

                            HighlightedSnippet(
                                source: HadithTashkeel.name(chapter.arabic, term: searchText),
                                term: searchText,
                                font: settings.useFontArabic
                                    ? Font.arabic(settings.nonQuranArabicFontName, size: UIFont.preferredFont(forTextStyle: .caption1).pointSize + 2)
                                    : .caption,
                                accent: settings.accentColor.color,
                                fg: .primary,
                                // A second line before any shrink (Abu, 2026-12-10: "it's chopped").
                                lineLimit: 2
                            )
                            .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                            .minimumScaleFactor(0.85)
                        }

                        Spacer(minLength: 8)

                        chapterSpanLabel(chapter, data: data)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .contentShape(Rectangle())
    }

    /// The numbers alone: the count pill above says how many hadiths.
    @ViewBuilder
    private func chapterSpanLabel(_ chapter: HadithBookData.Chapter, data: HadithBookData) -> some View {
        if let span = chapterSpanNumbers(chapter, data: data) {
            Text(verbatim: span)
                .font(.caption2)
                .foregroundColor(.secondaryOnGlass)
                .monospacedDigit()
                .layoutPriority(1)
                .accessibilityLabel(Text(verbatim: chapterRangeText(chapter, data: data) ?? span))
        }
    }

    /// A grid tile's foot as one text: the span with no unit, then the count with it, "8-58 • 51 Hadiths"
    /// ("Hadiths 8-58 • 51" until 2026-12-13). VoiceOver hears the span with its unit.
    private static func chapterGridSpan(_ chapter: HadithBookData.Chapter, stats: ChapterStats) -> Text? {
        chapterSpanAndCount(range: stats.ranges[chapter.id], count: stats.counts[chapter.id])
    }

    /// The same line for the header pinned over an open chapter.
    fileprivate static func chapterSpanAndCount(range: ClosedRange<Int>?, count: Int?) -> Text? {
        let count = count.map { String(localized: "\($0) Hadiths") }
        let shown = [range.map(chapterSpanNumbers), count].compactMap { $0 }
        guard !shown.isEmpty else { return nil }
        let spoken = [range.map(chapterRangeText), count].compactMap { $0 }
        return Text(verbatim: shown.joined(separator: " • "))
            .accessibilityLabel(Text(verbatim: spoken.joined(separator: ", ")))
    }

    /// The chapter grid's columns: the tab grids' rule (`tabGridColumnCount`), four in landscape and
    /// one at the accessibility sizes. Two on every width until 2026-12-13.
    private var chapterGridColumns: Int {
        tabGridColumnCount(accessibilitySize: dynamicTypeSize.isAccessibilitySize,
                           compactHeight: verticalSizeClass == .compact)
    }

    /// A chapter grid row's id: the index of its first tile.
    private static func chapterGridRowID(_ start: Int) -> String { "hadith-chapter-row-\(start)" }

    #if os(iOS)
    /// The chapter rail's stops by chapter number (1, 5, 10 ... 95, 97 in Bukhari), for a book of 30
    /// chapters or more. An opening introduction (number 0) is the row above chapter 1, not a stop.
    /// Each stop's id is its chapter's index in `chapters`.
    private static func chapterRailItems(_ chapters: [HadithBookData.Chapter], data: HadithBookData,
                                         book: HadithCatalogBook) -> [JumpIndexItem] {
        let offset = chapters.first.map { data.position(of: $0) == 0 ? 1 : 0 } ?? 0
        let numbered = Array(chapters.dropFirst(offset))
        guard numbered.count >= 30 else { return [] }
        return JumpIndexItem.numberedStops(numbered.map { data.position(of: $0) },
                                           title: { String(localized: "Chapter \(data.position(of: numbered[$0]))") },
                                           subtitle: { numbered[$0].displayTitle(in: book) })
            .map { JumpIndexItem(id: $0.id + offset, label: $0.label, title: $0.title, subtitle: $0.subtitle) }
    }
    #endif

    /// A chapter's title line, wherever one stands. English in the row's own text style. Where the Arabic
    /// name is the title in an interface that is not Arabic (`Chapter.arabicStandsAlone`: a book with no
    /// English names), that name in the reader's Arabic face, larger than the line it is under an English title:
    /// it carries the row alone. A function for the tile label's reason.
    @ViewBuilder
    static func chapterTitle(_ chapter: HadithBookData.Chapter, book: HadithCatalogBook, term: String = "",
                             style: Font.TextStyle = .subheadline, weight: Font.Weight = .semibold) -> some View {
        let settings = Settings.shared
        if chapter.arabicStandsAlone {
            HighlightedSnippet(source: HadithTashkeel.name(chapter.arabic, term: term), term: term,
                               font: chapterTitleArabicFont(style), accent: settings.accentColor.color, fg: .primary)
                .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            HighlightedSnippet(source: chapter.displayTitle(in: book), term: term, font: .system(style).weight(weight),
                               accent: settings.accentColor.color, fg: .primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The Arabic faces draw small for their size: four points over the English style they stand in for.
    static func chapterTitleArabicFont(_ style: Font.TextStyle) -> Font {
        let settings = Settings.shared
        guard settings.useFontArabic else { return .system(style).weight(.semibold) }
        let base: UIFont.TextStyle = style == .footnote ? .footnote : (style == .caption ? .caption1 : .subheadline)
        return Font.arabic(settings.nonQuranArabicFontName, size: UIFont.preferredFont(forTextStyle: base).pointSize + (style == .caption ? 2 : 4))
    }

    /// What a chapter's tile says, wherever chapters are tiles: the book page and the Choose Chapter
    /// sheet draw this one label, so the two cannot drift. A function, not a view of its own: the
    /// settings it reads are the ones its caller already observes.
    @ViewBuilder
    static func chapterTileLabel(_ chapter: HadithBookData.Chapter, book: HadithCatalogBook, stats: ChapterStats,
                                 term: String, isCurrent: Bool) -> some View {
        let settings = Settings.shared
        // CENTERED, every line, the same grammar the surah grid tile uses (Abu, 2026-10-05:
        // "everything that isnt a long thing like an AYAH or a HADITH ... everything else
        // center"). A chapter name, its number and its span are short labels, not prose.
        VStack(alignment: .center, spacing: 2) {
            if chapter.arabicStandsAlone {
                // No English name: the Arabic one takes the title's place in the middle of the tile, at a
                // title's size, and the number stands over it in words. Set as the tile below, the title's
                // line was a "4:" with nothing after it (Abu, 2026-12-25).
                Text("Chapter \(stats.ordinals[chapter.id] ?? 1)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
                    // The star's corner, as on the Arabic line below.
                    .padding(.horizontal, 20)

                Spacer(minLength: 0)
                chapterTitle(chapter, book: book, term: term)
                Spacer(minLength: 0)
            } else if !chapter.arabic.isEmpty {
                HStack(spacing: 4) {
                    // The surah grid tile's top-row grammar: the chapter number in Arabic-Indic
                    // digits beside the Arabic name, so both scripts carry the number.
                    // The list row's rule for a number past the face's medallions.
                    let ordinal = stats.ordinals[chapter.id] ?? 1
                    let plainDigits = settings.useFontArabic && !ArabicNumberFace.draws(ordinal, in: settings.nonQuranArabicFontName)
                    Text(arabicNumberString(from: ordinal))
                        .font(settings.useFontArabic && !plainDigits
                            ? Font.arabic(settings.nonQuranArabicFontName, size: UIFont.preferredFont(forTextStyle: .subheadline).pointSize + 2)
                            : .subheadline.weight(.semibold))
                        .arabicFontDesign(custom: settings.islamUsesCustomArabicFace && !plainDigits)
                        .foregroundColor(settings.accentColor.color)
                        .layoutPriority(1)

                    HighlightedSnippet(
                        source: HadithTashkeel.name(chapter.arabic, term: term),
                        term: term,
                        font: settings.useFontArabic
                            ? Font.arabic(settings.nonQuranArabicFontName, size: UIFont.preferredFont(forTextStyle: .subheadline).pointSize + 2)
                            : .subheadline,
                        accent: settings.accentColor.color,
                        fg: .primary,
                        lineLimit: 2
                    )
                    .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                }
                // Two lines before any shrink, as the English title below wraps: shrunk alone,
                // each tile's Arabic came out a size of its own (Abu, 2026-12-10: "it's chopped").
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
                // The star overlay sits in the trailing corner, so this line alone needs room for
                // it. Taking that room from BOTH edges keeps it on the tile's true centre - the
                // same centre the lines below use. A trailing-only inset (the `Spacer(minLength:
                // 20)` this replaced) would clear the star but shift this line left of them.
                .padding(.horizontal, 20)
            }

            // The Arabic interface leaves out the English line when the Arabic one above names
            // the chapter (and its number) already.
            if !chapter.titleIsArabic {
                // One run, number and title, on as many lines as it needs up to three (Abu,
                // 2026-11-15: "grid mode chapter lowkey chopped"). On one line, half the shelf's
                // chapter titles (median 22 letters, a tile holds about 19) were either shrunk,
                // each tile to its own size, or cut ("5. The Book of Mosques and..."). The book
                // tile's grammar: the number rides the first line of a title that wraps.
                Spacer(minLength: 0)

                HighlightedSnippet(
                    source: chapter.english,
                    term: term,
                    font: .subheadline.weight(.semibold),
                    accent: settings.accentColor.color,
                    fg: .primary,
                    // An introduction stands before the first chapter and has no number of its own.
                    leadingPrefix: stats.ordinals[chapter.id] == 0 ? "" : "\(stats.ordinals[chapter.id] ?? 1). ",
                    leadingPrefixFont: .subheadline.monospacedDigit().weight(.bold),
                    leadingPrefixColor: settings.accentColor.color,
                    lineLimit: 3
                )
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.85)
                // Its lines are the tile's height: never squeezed back to one by the frame.
                .fixedSize(horizontal: false, vertical: true)
                // "3: The Book of Faith" is an English line: the number stays before the name in the
                // Arabic interface too.
                .leftToRightContent()

                Spacer(minLength: 0)
            }

            // One run that wraps onto a second line rather than each tile's span shrinking to a
            // size of its own (Abu, 2026-12-10: "it's chopped").
            if let span = chapterGridSpan(chapter, stats: stats) {
                span
                    .font(.caption2)
                    .foregroundColor(.secondaryOnGlass)
                    .monospacedDigit()
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.center)
        // The Arabic at the top and the span at the foot of every tile, the title centred in
        // what lies between: a row of tiles lines up whether a title takes one line or three.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        // As tall as its title needs, never shorter than the one-line tile: the grid gives a
        // row the height of its taller tile (`EqualColumnsLayout`) and each tile fills it. It
        // was one fixed height, which is what held every title to a single line.
        .frame(minHeight: 78)
        .contentShape(Rectangle())
        // The chapter filling the detail column wears the sidebar's ring. It used to get a lighter
        // accent TINT, the favorite's own grammar, so the open chapter "just highlights the back as
        // if its favorited" (Abu, 2026-09-25). The tint is the favorite's alone now; both can show.
        .gridSelectionRing(isCurrent)
    }

    /// The chapter as a grid card - the SurahRow grid tile's shape: Arabic on top, English and the
    /// span below, favorites tinted with the corner star.
    private func chapterGridTile(_ chapter: HadithBookData.Chapter, data: HadithBookData) -> some View {
        let favorite = store.isChapterFavorite(slug: book.slug, chapterId: chapter.id)
        let isCurrent = isReaderChapter(chapter)
        return GridTileMenu {
            settings.hapticFeedback()
            // Column mode swaps the detail; the Hadith tab's stack appends to its path; a book opened
            // anywhere else pushes the chapter itself (the `pushDestination` pair in `body`).
            if usesColumnNavigation {
                withAnimation(.easeInOut) { selectChapter(chapter, data: data) }
            } else if let onPushChapter {
                onPushChapter(chapter, nil)
            } else if autoOpenTarget == nil {
                pushedChapter = chapter
            }
        } menu: {
            chapterContextMenu(chapter, data: data)
        } label: {
            Self.chapterTileLabel(chapter, book: book, stats: chapterStats(data), term: searchText, isCurrent: isCurrent)
        }
        .contentSurface(
            clear: !favorite,
            rectangle: true,
            useColor: favorite ? 0.25 : nil,
            customTint: favorite ? settings.accentColor.color : nil,
            inRow: true
        )
        .gridFavoriteStar(
            isFavorite: favorite,
            accent: settings.accentColor.color,
            accessibilityName: chapter.displayTitle,
            showsOutline: false
        ) {
            store.toggleChapterFavoriteOrConfirm(book: book, chapter: chapter)
        }
    }

    /// A chapter's shared link.
    private func chapterLink(_ chapter: HadithBookData.Chapter) -> AppLink {
        .hadithChapter(slug: book.slug, chapter: chapter.id)
    }

    /// The SurahContextMenu's shape, for a chapter: favorite, share and fullscreen in one row, then copy
    /// and scroll-to.
    @ViewBuilder
    private func chapterContextMenu(_ chapter: HadithBookData.Chapter, data: HadithBookData) -> some View {
        let isFavorite = store.isChapterFavorite(slug: book.slug, chapterId: chapter.id)
        MenuRow(chapter.displayTitle(in: book)) {
            MenuRowToggle(String(localized: "Favorite"), systemImage: isFavorite ? "star.fill" : "star", isOn: isFavorite) {
                withAnimation(.easeInOut) {
                    store.toggleChapterFavoriteOrConfirm(book: book, chapter: chapter)
                }
            }
            // Its name and its link (AppLink.swift, "hadith=bukhari&chapter=11"), which opens the chapter in
            // the app: the whole chapter as text was pages of it in a message. The text and the link are
            // both in the row under this one, to copy.
            MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up") {
                AppLinkShare.share(FocusItem.hadithChapter(book: book, chapter: chapter, ordinal: chapterOrdinal(chapter, data: data),
                                                           rangeText: chapterRangeText(chapter, data: data)).pageShare)
            }
            MenuRowButton(String(localized: "Full Screen"), systemImage: "arrow.up.left.and.arrow.down.right") {
                FocusOverlayPresenter.shared.present(.hadithChapter(
                    book: book,
                    chapter: chapter,
                    ordinal: chapterOrdinal(chapter, data: data),
                    rangeText: chapterRangeText(chapter, data: data)
                ))
            }
        }

        MenuRow {
            Button {
                AppLinkShare.copy(chapterLink(chapter))
            } label: {
                Label("Copy Link", systemImage: "doc.on.doc")
            }

            MenuRowButton(String(localized: "Copy Text"), systemImage: "doc.on.doc", columns: 2) {
                let hadiths = data.hadiths(in: chapter)
                var parts = ["\(book.displayTitle) - \(chapter.displayTitle)"]
                parts.append(contentsOf: hadiths.map { HadithShareSheet.composedText(book: book, hadith: $0, shelf: false) })
                AppClipboard.copy(parts.joined(separator: "\n\n"))
            }
        }

        Button {
            settings.hapticFeedback()
            pendingScrollToChapterId = chapter.id
        } label: {
            Text("Scroll To Chapter")
            Image(systemName: "arrow.down.circle")
        }
    }
}

// MARK: - The detail column (iPad/Mac)

/// Whether the Hadith tab is running as a `NavigationSplitView`, so the screens inside its content column
/// open chapters into the detail column instead of pushing. Set once by `HadithView`; every screen below
/// reads it from here rather than from its own size class, which inside a split column is the column's,
/// not the window's.
private struct HadithColumnNavigationKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var hadithUsesColumnNavigation: Bool {
        get { self[HadithColumnNavigationKey.self] }
        set { self[HadithColumnNavigationKey.self] = newValue }
    }
}

/// What the Hadith tab's detail column is reading on iPad/Mac. It is shared state rather than a binding
/// because the chapter list that writes it sits several pushes deep inside the content column, while the
/// detail column that reads it hangs off the tab root - the Quran's `selectedRoute`, spanning that gap.
@MainActor
final class HadithColumnSelection: ObservableObject {
    static let shared = HadithColumnSelection()

    struct Target {
        let book: HadithCatalogBook
        let bookData: HadithBookData
        let chapter: HadithBookData.Chapter
        let scrollToHadithId: Int?

        /// What re-identifies the reader: a different chapter, or a different landing hadith within one.
        var identity: String { "\(book.slug)-\(chapter.id)-\(scrollToHadithId ?? -1)" }
    }

    @Published private(set) var target: Target?
    /// The chapter the reader is ACTUALLY on. It drifts from `target` whenever the reader swaps chapters
    /// in place (Previous/Next, the picker) - which must NOT re-identify the detail, or every swap would
    /// rebuild the reader and lose its place. Only the chapter list's selected-row tint reads it.
    @Published private(set) var currentChapterID: Int?
    /// Bumped when a USER tap re-selects the identical target: the detail is keyed on it, so the tap
    /// always lands (re-scrolls to the hadith) instead of dying against an unchanged identity.
    @Published private(set) var refreshToken = 0

    var bookSlug: String? { target?.book.slug }

    /// The column opened on its first page by itself, nothing ever read: not a visit to keep as Last Read.
    private(set) var isFirstPage = false

    /// The book somebody is reading here, none while the column only stands on its first page.
    var readingSlug: String? { isFirstPage ? nil : bookSlug }

    func select(
        book: HadithCatalogBook,
        bookData: HadithBookData,
        chapter: HadithBookData.Chapter,
        scrollToHadithId: Int? = nil,
        userInitiated: Bool = false
    ) {
        let newTarget = Target(book: book, bookData: bookData, chapter: chapter, scrollToHadithId: scrollToHadithId)
        // Only USER re-taps force a refresh: programmatic defaults (book onAppear, last-read restore)
        // re-select the same target on every visit and must never rebuild the reader mid-read.
        if userInitiated, let current = target, current.identity == newTarget.identity {
            refreshToken &+= 1
        }
        isFirstPage = false
        target = newTarget
        currentChapterID = chapter.id
    }

    func noteChapterChanged(_ chapter: HadithBookData.Chapter) {
        if chapter.id != target?.chapter.id { isFirstPage = false }
        currentChapterID = chapter.id
    }

    /// Before anything is picked: the Quran's detail column opens on its last read, so this one does too.
    ///
    /// Asked for by the tab itself behind the launch cover as well as by the column: the column is not
    /// built until the tab is first opened (`DetailColumnGate`), and with the chapter already chosen it
    /// opens ON that chapter instead of showing "Choose a chapter" for the moment its own task took.
    /// Cheap: a book's pack is mapped, not read (`HadithStore.book`).
    func openLastReadIfIdle() {
        if target == nil { openLastRead() }
    }

    /// The column on a place in a book by number: where the stack's reader stood as the window grew.
    func open(slug: String, chapterID: Int, hadithID: Int) {
        guard let book = HadithCatalogBook.bySlug[slug], let data = HadithStore.shared.book(book),
              let chapter = data.chapters.first(where: { $0.id == chapterID }) else { return openLastRead() }
        select(book: book, bookData: data, chapter: chapter, scrollToHadithId: hadithID)
    }

    /// The column on the last place read, whatever it held before.
    func openLastRead() {
        let store = HadithStore.shared
        guard store.lastRead != nil else { return openFirstPage() }
        guard let lastRead = store.lastRead,
              let book = HadithCatalogBook.bySlug[lastRead.slug],
              let data = store.book(book),
              // Records saved by older builds carry no chapter id: resolve those through the hadith.
              let chapter = data.chapters.first(where: { $0.id == lastRead.chapterId })
                ?? data.hadiths.first(where: { $0.idInBook == lastRead.idInBook })
                    .flatMap({ resolved in data.chapters.first { $0.id == resolved.chapterId } }) else { return }
        // No book screen stands before this chapter, so nothing has inflated what its rows read
        // beside their text: do it now, off the main thread, while the column is still held back.
        if !AppPerformance.shouldAvoidBroadPrewarm { HadithStore.prewarmRowPacks(slug: book.slug) }
        select(book: book, bookData: data, chapter: chapter, scrollToHadithId: lastRead.idInBook)
    }

    /// Nothing read yet: the first chapter of the first book, as the Quran's column opens on al-Fatihah.
    /// A new reader's Hadith tab was two thirds an empty "Choose a chapter".
    private func openFirstPage() {
        guard target == nil, let book = HadithCatalogBook.all.first, let data = HadithStore.shared.book(book),
              let chapter = data.chapters.first else { return }
        select(book: book, bookData: data, chapter: chapter)
        isFirstPage = true
    }
}

/// The sidebar ring (`gridSelectionRing`) for a CATALOG tile: the book the detail column is reading,
/// or, given a hadith, the bookmark it was opened at. Its own view observing the selection, because
/// nothing above the detail column may (see `HadithDetailColumn`): a chapter pick re-renders these
/// few rings, never the catalog they sit in.
struct HadithReadingRing: View {
    @ObservedObject private var selection = HadithColumnSelection.shared

    let slug: String
    var hadithID: Int? = nil

    private var isReading: Bool {
        guard let target = selection.target, target.book.slug == slug else { return false }
        guard let hadithID else { return true }
        // Until the reader leaves the bookmark's chapter by its own Previous/Next.
        return target.scrollToHadithId == hadithID && selection.currentChapterID == target.chapter.id
    }

    var body: some View {
        Color.clear
            .gridSelectionRing(isReading)
            .allowsHitTesting(false)
    }
}

/// The list-row counterpart of `HadithReadingRing`: the filled bed a CATALOG ROW wears while the
/// detail column is reading that book. Its own view observing the selection for the same reason the
/// ring is - nothing above the detail column may observe it, so a chapter pick re-renders these few
/// beds and never the catalog behind them.
///
/// Grid mode ringed its tiles and list mode drew nothing at all, so on iPad the same screen marked
/// the open book in one shape and not the other (Abu, 2026-10-05).
///
/// A modifier on the row (`rowSelectionHighlight` paints the row's whole cell), and the only thing that
/// observes the selection: a pick re-renders these modifiers, never the catalog. `isActive` is column
/// mode; the iPhone's stack leaves the rows alone.
struct HadithReadingRowHighlight: ViewModifier {
    @ObservedObject private var selection = HadithColumnSelection.shared

    let slug: String
    let isActive: Bool

    func body(content: Content) -> some View {
        content.rowSelectionHighlight(selection.target?.book.slug == slug, isActive: isActive)
    }
}

/// The Hadith tab's detail column: the selected chapter's hadiths, in their own `NavigationStack` so the
/// reader's title menu and gear ride in the detail's own bar - the Quran tab's detail column, exactly.
///
/// Nothing above it observes `HadithColumnSelection`, so picking a chapter re-renders this column alone
/// and never the catalog behind it.
@available(iOS 16.0, *)
struct HadithDetailColumn: View {
    @ObservedObject private var selection = HadithColumnSelection.shared
    @ObservedObject private var store = HadithStore.shared
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    /// The pages the sidebar opens over the reader here.
    let column: DetailColumn

    /// What the reader is keyed on: the target, and the re-taps of it.
    private var landing: String { "\(selection.target?.identity ?? "")#\(selection.refreshToken)" }

    var body: some View {
        NavigationStack {
            Group {
                if let target = selection.target {
                    HadithChapterView(
                        book: target.book,
                        bookData: target.bookData,
                        chapter: target.chapter,
                        scrollToHadithId: target.scrollToHadithId,
                        onChapterChanged: { selection.noteChapterChanged($0) }
                    )
                    // A different chapter (or a different hadith within one) rebuilds the reader so it
                    // lands where it was asked to - the Quran detail column's `.id(route)` rule. Swaps
                    // made INSIDE the reader deliberately don't touch the target, so they don't rebuild.
                    // The refresh token folds in USER re-taps of the identical target (see `select`).
                    .id(landing)
                } else {
                    placeholder
                }
            }
            .detailPages(column)
        }
        // A chapter chosen is what the column shows, whatever page stood over the one before.
        .onChange(of: landing) { _ in column.close() }
        .task {
            // The backstop: the tab asks first, behind the launch cover (HadithView's own task). This
            // covers a column that comes up without that, a window widened into columns later.
            selection.openLastReadIfIdle()
        }
    }

    private var placeholder: some View {
        EmptyStateView("Choose a chapter to start reading.", symbol: "books.vertical", size: .page)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The standard washed background + Now Playing inset: without this, the empty detail column is
        // the one pane in the app with a bare system background - and the only place recitation had no
        // bar at all once the catalog column suppresses its duplicate.
        .applyConditionalListStyle()
    }
}

// MARK: - One chapter: the hadiths

/// Which hadiths are on screen, held OUTSIDE the chapter view's own state. Rows report in on every
/// viewport crossing while scrolling; when this was `@State` on HadithChapterView, each crossing
/// re-ran the entire chapter body (the whole List builder plus the pinned header). Only
/// `ChapterProgressBar` observes it, so a scroll tick now re-renders just that bar.
@MainActor
final class ChapterVisibilityModel: ObservableObject {
    @Published var visibleIDs: Set<Int> = [] { didSet { noteTop() } }

    // Where the open chapter stands, for the tab to carry across an iPad or Mac window's change of
    // layout (the surah reader's `AyahVisibilityModel.readingPlace`): the store's last read is the
    // hadith the chapter was opened at, not the one it was scrolled to.
    private static weak var open: ChapterVisibilityModel?
    private var chapter: (slug: String, id: Int)?
    private var topID: Int?
    private var settledID: Int?
    private var movedAt: CFAbsoluteTime = 0
    private static let settleTime: CFAbsoluteTime = 2

    func noteOpen(slug: String, chapterID: Int) {
        if chapter?.slug != slug || chapter?.id != chapterID { topID = nil; settledID = nil }
        chapter = (slug, chapterID)
        Self.open = self
    }

    /// The topmost hadith on screen, or the one before the run of moves it is in: a window being resized
    /// lays the list out again at every width on the way.
    static var openPlace: (slug: String, chapterID: Int, hadithID: Int)? {
        guard let open, let chapter = open.chapter else { return nil }
        let isMoving = CFAbsoluteTimeGetCurrent() - open.movedAt < settleTime
        guard let hadithID = (isMoving ? open.settledID : nil) ?? open.topID else { return nil }
        return (chapter.slug, chapter.id, hadithID)
    }

    private func noteTop() {
        guard let top = visibleIDs.min(), top != topID else { return }
        let now = CFAbsoluteTimeGetCurrent()
        if now - movedAt > Self.settleTime { settledID = topID }
        movedAt = now
        topID = top
    }
}

/// How far the chapter has been read, as the Quran readers' 3 pt bar over the pinned header. A ring around the
/// chapter's number said it from 2026-12-25, and nobody saw it there (Abu, 2026-12-29: "what happened to progressview
/// showing how far I was in Hadith or Quran?? Bring that back"). The visible-hadith set changes on every scroll tick,
/// so this is the one view that subscribes to it.
struct ChapterProgressBar: View {
    @ObservedObject var visibility: ChapterVisibilityModel
    let firstID: Int?
    let lastID: Int?
    /// False while searching - the filtered list is not the chapter, so progress means nothing.
    let isActive: Bool
    let color: Color

    /// How far the top-visible hadith is through the chapter - the surah reader's ayah progress,
    /// by hadith. Fills continuously as you scroll; full only once the last hadith is on screen.
    private var fraction: CGFloat {
        guard isActive, let firstID, let lastID else { return 0 }
        if visibility.visibleIDs.contains(lastID) { return 1 }
        guard lastID > firstID, let current = visibility.visibleIDs.min() else { return 0 }
        // Never quite full while scrolling: cap below 1 so 100% is reserved for the chapter's end.
        // Nor below empty: a chapter's ids need not rise all the way (the Musnad's fifteen rows of
        // Abu Rimthah keep the low ids they always had, inside a chapter of later ones).
        return min(max(CGFloat(current - firstID) / CGFloat(lastID - firstID), 0), 0.97)
    }

    var body: some View {
        if isActive {
            TrackedBar(fraction: fraction, height: 3, color: color)
                .animation(.easeOut(duration: 0.2), value: fraction)
                .accessibilityHidden(true)
                // Air between the bar and the chapter's card under it.
                .padding(.bottom, 4)
                .transition(.opacity)
        }
    }
}

/// The ONE debounce slot for hadith last-read records, shared by the chapter list and the pager (view
/// structs are recreated per body pass, so instance state can't own it; one reading surface is on screen
/// at a time, so a single slot is enough). 1.0s trailing: always past the push-transition window whose
/// mid-flight store publish used to pop the deep-linked screen, and last-record-wins by construction.
@MainActor
enum HadithLastReadDebounce {
    private static var pending: DispatchWorkItem?
    private static var record: (() -> Void)?

    static func schedule(_ record: @escaping () -> Void) {
        pending?.cancel()
        self.record = record
        let work = DispatchWorkItem { MainActor.assumeIsolated { fire() } }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }

    /// Files the record still waiting, now (the app is leaving the screen: `AppLifecycle`).
    ///
    /// A hadith reached inside the last second before the app was left was never filed when the
    /// app was then closed from the switcher, or put to sleep before the timer ran: Continue
    /// Reading came back on the hadith before it (2026-12-25).
    static func flush() {
        pending?.cancel()
        fire()
    }

    private static func fire() {
        pending = nil
        let waiting = record
        record = nil
        waiting?()
    }
}

// MARK: - Card rows: a chapter's hadiths in one Section

/// A chapter's reading list gives every hadith a card of its own. It got them by giving every hadith a
/// Section of its own (the ayah list's shape), and a List builds every Section before it draws the
/// first: a chapter of 500 hadiths spent a quarter of a second of its opening on Sections nobody
/// had scrolled to (2026-12-14, Performance Guide section 24: al-Bukhari's 499-hadith book 911 ms of
/// main thread down to 654, its worst frame 522 ms down to 222, with the hadiths rows of one Section).
///
/// So where the result is KNOWN to draw the same, the list is one Section, and the rows draw what
/// the Sections drew: a hadith's cell background rounds its own four corners (`rowWash`'s
/// `cardRadius`), and a row between two cards is the gap, with the chapter headings and closing
/// notes that the Sections carried as headers and footers (`HadithCardGap`).
///
/// "Known" is the point. The corner and the gaps are the system's, and a List does not say what
/// they are: the numbers here were measured against the Sections' own drawing, pixel for pixel, on
/// the iOS versions `verified` names (iOS 27.0 on an iPhone 17 Pro and an iPad Pro 13-inch in two
/// columns, iOS 26.5 on an iPhone 17 Pro Max; simulators). Anywhere else (an iOS not yet checked,
/// the Mac, the plain list style, where headers pin and rows are not cards) the list keeps its
/// Sections, exactly as before. A new iOS: run the comparison (the guide has the recipe, section
/// 24, "Card rows"), then widen `verified`.
enum HadithChapterCards {
    /// The iOS major versions the card rows were compared on.
    static let verified = 26...27

    /// Whether this device draws card rows the way it draws Sections.
    static let supported: Bool = {
        #if DEBUG
        // `-hadithCardRows on|off`: either layout in one build, which is how the two are compared
        // on an iOS that is not in `verified` yet (Scripts/qa/card-rows.sh).
        let arguments = ProcessInfo.processInfo.arguments
        if let flag = arguments.firstIndex(of: "-hadithCardRows"), flag + 1 < arguments.count {
            return arguments[flag + 1] == "on"
        }
        #endif
        #if targetEnvironment(macCatalyst)
        return false
        #else
        guard !ProcessInfo.processInfo.isiOSAppOnMac else { return false }
        // An iPad app on a Vision Pro reports an iOS version too, and was never compared there.
        // (The class exists in that system's UIKit only.)
        guard NSClassFromString("UIWindowSceneGeometryPreferencesVision") == nil else { return false }
        return verified.contains(ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
        #endif
    }()

    /// An inset-grouped Section's corner.
    static let cornerRadius: CGFloat = 26

    struct Metrics {
        /// Between two cards with nothing standing between them: the Sections' spacing.
        let gap: CGFloat
        /// Under a heading's card, down to its hadith's: the gap again, so the heading stands evenly
        /// between the two, as a page divider does between two ayahs (2026-12-15; as plain words it
        /// kept a Section header's own 16 above and 10 below).
        let headingBottom: CGFloat
        /// How far under its Section header's own top edge a heading stood: where a landing that
        /// brings the heading down stops (`ListScrollHolder.revealHeadingRow`).
        let headingLanding: CGFloat
        /// Above the closing notes, down from their hadith's card.
        let closingTop: CGFloat
        /// Under the closing notes, above the gap. What follows a Section footer stands 12 pt under
        /// it whatever the Sections' spacing is, so this is what the gap leaves of the 12.
        let closingBottom: CGFloat
    }

    /// `dense`: the chapter's Compact switch, which draws the Sections 6 pt apart, not 12.
    static func metrics(dense: Bool) -> Metrics {
        let gap: CGFloat = dense ? 6 : 12
        return Metrics(gap: gap, headingBottom: gap, headingLanding: 10,
                       closingTop: 8, closingBottom: 12 - gap)
    }

    /// The side margin a List gives a row's words, which a Section's header and footer keep too:
    /// 16 pt on an iPhone, 20 on the largest iPhones and in an iPad's wide column. It is the cell's
    /// own layout margin, so a heading row reads it off its cell (`ListCellMarginProbe`); this is
    /// the last one read, which the next row starts from. Before any has been read it is the
    /// system's margin for the window, which is the same number wherever both were measured
    /// (iPhone 17 Pro, iPhone 17 Pro Max, an iPad's detail column).
    nonisolated(unsafe) static var rowMargin: CGFloat = {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        let root = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
        if let margin = root?.systemMinimumLayoutMargins.leading, margin > 0 { return margin }
        return UIDevice.current.userInterfaceIdiom == .pad ? 20 : 16
    }()

    /// Whether a reading list in this list style (`listUsesDefaultView`) is laid out as card rows.
    static func inUse(defaultView: Bool) -> Bool {
        defaultView && supported
    }

    /// What a Section's header and footer draw their words in. The headings' own `.secondary` is a
    /// step down from it, which is how they came out fainter than the same words in a row
    /// (measured 2026-12-14: with this round them a row's heading is the header's, pixel for pixel,
    /// light and dark; plain `.secondary` round them is not).
    static let headerStyle = Color(uiColor: .secondaryLabel)
}

/// One hadith of the card rows and what stands under its card.
struct HadithCardEntry: Identifiable {
    let hadith: HadithBookData.Hadith
    /// The hadith's own placement, when closing notes stand after it.
    let closing: HadithChapterHeadingIndex.Placement?
    /// The NEXT hadith's placement, when it opens with headings.
    let nextHeadings: HadithChapterHeadingIndex.Placement?
    /// The reading list's scroll id for the hadith, which the jump rail, a landing and Find aim at.
    let id: String

    /// `hadiths` paired with the hadith after each (`next`): every hadith of the list but the last.
    static func entries(_ hadiths: ArraySlice<HadithBookData.Hadith>, next: ArraySlice<HadithBookData.Hadith>,
                        placements: [Int: HadithChapterHeadingIndex.Placement]) -> [HadithCardEntry] {
        zip(hadiths, next).map { hadith, following in
            let own = placements.isEmpty ? nil : placements[hadith.row]
            let after = placements.isEmpty ? nil : placements[following.row]
            return HadithCardEntry(hadith: hadith,
                                   closing: own?.hasFooter == true ? own : nil,
                                   nextHeadings: after?.above.isEmpty == false ? after : nil,
                                   id: "chapter-hadith-\(hadith.idInBook)")
        }
    }
}

/// What stands between two cards of the card rows: the closing notes of the hadith above, the gap,
/// the headings of the hadith below. One view whatever it holds (a row's type must not branch).
struct HadithCardGap: View {
    let closing: HadithChapterHeadingIndex.Placement?
    let headings: HadithChapterHeadingIndex.Placement?
    let dense: Bool
    /// `.top` and `.bottom`: the Section's first or last row, where the Section's own spacing is the
    /// gap. Nil between two cards.
    let edge: VerticalEdge?
    let holder: ListScrollHolder
    /// The side margin its words keep: the List's own for a row (`HadithChapterCards.rowMargin`).
    @State private var side = HadithChapterCards.rowMargin

    var body: some View {
        let metrics = HadithChapterCards.metrics(dense: dense)
        VStack(spacing: 0) {
            if let closing {
                HadithChapterFooterStack(placement: closing, dense: dense, cardOutset: side)
                    .padding(.top, metrics.closingTop)
                    .padding(.bottom, metrics.closingBottom)
                    .padding(.horizontal, side)
            }
            if edge == nil {
                Color.clear.frame(height: metrics.gap)
            }
            if let headings {
                HadithChapterHeadingStack(headings: headings.above, dense: dense, cardOutset: side)
                    .background(ListScrollProbe(holder: holder, marksHeading: true))
                    .padding(.bottom, metrics.headingBottom)
                    .padding(.horizontal, side)
            }
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(HadithChapterCards.headerStyle)
        .background {
            // Only a row with words has a margin to keep.
            if closing != nil || headings != nil {
                ListCellMarginProbe { margin in
                    HadithChapterCards.rowMargin = margin
                    if abs(margin - side) > 0.25 { side = margin }
                }
            }
        }
    }
}

/// Reads the side margin of the List cell it stands in (the cell's own layout margin, which is what
/// a row's words and a Section header's are inset by), when the cell is laid out and again whenever
/// that changes (an iPad window made narrower). Reported on the next turn of the run loop: the
/// answer usually changes nothing, and when it does it must not land inside a layout pass.
struct ListCellMarginProbe: UIViewRepresentable {
    let report: (CGFloat) -> Void

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.report = report
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.report = report
    }

    final class ProbeView: UIView {
        var report: ((CGFloat) -> Void)?
        private var last: CGFloat?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            measure()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            measure()
        }

        private func measure() {
            guard window != nil else { return }
            var ancestor = superview
            while let view = ancestor {
                if let cell = view as? UICollectionViewCell {
                    let margin = cell.directionalLayoutMargins.leading
                    guard margin > 0, margin != last else { return }
                    last = margin
                    DispatchQueue.main.async { [weak self] in self?.report?(margin) }
                    return
                }
                ancestor = view.superview
            }
        }
    }
}

extension View {
    /// A `HadithCardGap`'s cell: no ground, no separator, no margins. (No floor under its height
    /// either, which is the List's to give: `HadithCardRowFloor`.)
    func hadithCardGapCell() -> some View {
        listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

/// On the reading List itself: the gap between two cards is a row a few points tall, and a List
/// holds every row to its minimum height (the row's own environment does not lower it; measured
/// 2026-12-14, the 12 pt gap came out 54). So where the card rows are in use the List's floor
/// goes, for as long as the reading list is what it shows (`reading`: a search's rows keep theirs).
/// Anywhere else it writes nothing at all. The floor it lowered goes down beside it
/// (`hadithRowFloorOutside`), because a row hands its environment to every sheet it presents and
/// those have Lists of their own: `HadithCardRowFloorRestore` on the rows gives it back.
struct HadithCardRowFloor: ViewModifier {
    @Environment(\.listUsesDefaultView) private var usesDefaultView
    @Environment(\.defaultMinListRowHeight) private var systemFloor
    let reading: Bool

    func body(content: Content) -> some View {
        let lowered = reading && HadithChapterCards.inUse(defaultView: usesDefaultView)
        content
            .transformEnvironment(\.defaultMinListRowHeight) { floor in
                if lowered { floor = 1 }
            }
            .environment(\.hadithRowFloorOutside, lowered ? systemFloor : nil)
    }
}

/// The reading List's row floor from before `HadithCardRowFloor` lowered it; nil where it did not.
private struct HadithRowFloorOutsideKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    var hadithRowFloorOutside: CGFloat? {
        get { self[HadithRowFloorOutsideKey.self] }
        set { self[HadithRowFloorOutsideKey.self] = newValue }
    }
}

/// On a row of the reading List: the row floor as it was outside the List, for everything the row
/// presents (a hadith row's sheets have Lists of their own, and a sheet takes its presenter's
/// environment). The row's own height is still the List's business, which does not read a row's
/// environment for it. Writes nothing where the floor was not lowered.
struct HadithCardRowFloorRestore: ViewModifier {
    @Environment(\.hadithRowFloorOutside) private var outside

    func body(content: Content) -> some View {
        content.transformEnvironment(\.defaultMinListRowHeight) { floor in
            if let outside { floor = outside }
        }
    }
}

/// Picks the reading list's layout from the style the List around it was LATCHED in
/// (`listUsesDefaultView`, which only a view inside the List can read): the card rows where they
/// are known to draw the same (`HadithChapterCards.supported`, the card style), a Section a hadith
/// everywhere else. It tells the landing which of the two holds the headings.
struct HadithReadingListLayout<Cards: View, Sections: View>: View {
    @Environment(\.listUsesDefaultView) private var usesDefaultView
    let holder: ListScrollHolder
    @ViewBuilder let cards: () -> Cards
    @ViewBuilder let sections: () -> Sections

    var body: some View {
        let usesCards = HadithChapterCards.inUse(defaultView: usesDefaultView)
        // A plain reference, read by the landing only: nothing observes it.
        let _ = (holder.headingsAreRows = usesCards)
        if usesCards {
            cards()
        } else {
            sections()
        }
    }
}

/// The chapter title menu's text sizes. A view of its own, so the chapter does not run its whole body for a
/// size its rows read themselves (it does not observe `HadithSettings`).
private struct HadithTextSizeMenuRow: View {
    @ObservedObject private var hadithSettings = HadithSettings.shared

    var body: some View {
        MenuTextSizeRow(
            arabic: hadithSettings.showHadithArabic ? .init($hadithSettings.hadithArabicFontSize, in: Settings.hadithArabicSizeRange, step: 1) : nil,
            english: hadithSettings.showHadithEnglish ? .init($hadithSettings.hadithEnglishFontSize, in: Settings.hadithEnglishSizeRange, step: 1) : nil
        )
    }
}

struct HadithChapterView: View {
    /// The skeleton this reader opens on, and goes behind while one chapter's rows change for another's.
    @State private var opening = PageOpening()
    @ObservedObject private var hadithSettings = HadithSettings.shared

    /// For the title pill's room (`titleRoom`).
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    #if DEBUG
    /// `-launchHadithShare` (with `-launchHadithOpen`): the landed hadith's share sheet, presented headlessly.
    @State private var debugShareHadith: HadithBookData.Hadith? = nil
    #endif
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// NOT `@ObservedObject`: this view's render tree never reads a published store property (the three
    /// `store.` uses are inside onChange/button handlers). Observing it re-ran the whole reading body -
    /// List, sections, every row - on every publish the store made while opening books.
    private var store: HadithStore { HadithStore.shared }

    let book: HadithCatalogBook
    let bookData: HadithBookData
    /// A search result or reference landing here scrolls the list to this hadith, the Quran's way.
    let scrollToHadithId: Int?
    /// Column mode (iPad/Mac): report chapter swaps made in HERE - Previous/Next, the picker - so the
    /// chapter list in the left column can follow. Nil everywhere else; it must never re-identify this
    /// view, so the book screen keeps it out of the detail column's selection.
    var onChapterChanged: ((HadithBookData.Chapter) -> Void)? = nil

    // The current chapter and its derived reading data. Held in @State so Previous/Next swaps the chapter
    // IN PLACE (the surah reader's way) rather than pushing a new view. Each is computed once - at init and
    // again only on a chapter swap - so the progress bar never pays an O(hadiths) walk per scroll tick.
    @State private var chapter: HadithBookData.Chapter
    @State private var chapterIndex: Int
    @State private var allChapterHadiths: [HadithBookData.Hadith]
    @State private var chapterRange: ClosedRange<Int>?
    /// Whether the text the reader LANDS on is decoded and resident (`landingRows`): the gate the
    /// rows wait behind. True at init when it already is, which is nearly always (the book screen
    /// and the Hadith tab decode it ahead of the tap, `HadithBookData.prewarmLandingText`, and a
    /// search result has drawn it); otherwise `prefetchText` decodes it as the screen appears, a
    /// 256 KB block of about 3 ms, so the first frame still has its rows.
    ///
    /// It used to ask for the WHOLE chapter, decode it on a detached task and show a spinner
    /// meanwhile (Abu, 2026-11-13: "When page first opens there's a progress view I don't want that
    /// should be preprocessed before it opens"). That was sized for the 2 MB blocks of the time, at
    /// 130 ms each; even at 3 ms the hop to the task and back was a frame or two of spinner on
    /// every chapter's first visit, and forty-odd decodes of it on a long book of the Musnad.
    @State private var textReady: Bool
    /// Index in `allChapterHadiths` of the first row laid out: 0, always, in a chapter shown whole;
    /// the start of the part on screen in a long one (see "A long chapter, a part at a time").
    @State private var partStart: Int
    /// Show Chapter Headings (Hadith Settings > Reading View), held here and refreshed when it flips
    /// (`onReceive` below): this view observes no settings slice, so the whole reading body is not
    /// rebuilt on every hadith setting a slider moves.
    @State private var showsChapterHeadings = Settings.shared.showHadithChapterHeadings
    /// The air between the pinned chapter bar and the first card, the surah reader's.
    private static let listTopMargin: CGFloat = 11
    @ScaledMetric(relativeTo: .footnote) private var chapterNumberSize: CGFloat = 36
    /// The reading list's collection view, handed over by a probe in each heading, so a landing on a
    /// hadith that opens a heading can bring the heading down into view (`revealSectionHeader`).
    @State private var headingListScroll = ListScrollHolder(topMargin: Self.listTopMargin)

    init(
        book: HadithCatalogBook,
        bookData: HadithBookData,
        chapter: HadithBookData.Chapter,
        scrollToHadithId: Int? = nil,
        onChapterChanged: ((HadithBookData.Chapter) -> Void)? = nil
    ) {
        self.book = book
        self.bookData = bookData
        self.scrollToHadithId = scrollToHadithId
        self.onChapterChanged = onChapterChanged
        _chapter = State(initialValue: chapter)
        _chapterIndex = State(initialValue: bookData.chapters.firstIndex(where: { $0.id == chapter.id }) ?? 0)
        let hadiths = Array(bookData.hadiths(in: chapter))
        _allChapterHadiths = State(initialValue: hadiths)
        _chapterRange = State(initialValue: HadithChapterView.range(of: hadiths, citedOnly: bookData.pack.citesAnyRow))
        // Opened ON a hadith: the part that holds it is the one laid out.
        let start = HadithChapterView.partStart(holding: scrollToHadithId, in: hadiths)
        _partStart = State(initialValue: start)
        _textReady = State(initialValue: bookData.hasText(
            rows: HadithChapterView.landingRows(in: hadiths, partStart: start, target: scrollToHadithId)))
        // Opened ON a hadith: it starts marked. `scheduleArrivalScroll` sets the same mark once the
        // rows exist; set only there, the mark arrived after the first render and every hadith of
        // the chapter was built a second time for it (525 rows, for a hadith deep in al-Bukhari).
        if let scrollToHadithId {
            _highlightedHadithID = State(initialValue: scrollToHadithId)
        }
        #if DEBUG
        // Under `-renderCounter`: a chapter screen built before a tap (an eager link) shows here.
        if RenderCounter.enabled { NSLog("HADITH CHAPTER INIT %@ chapter %d", book.slug, chapter.id) }
        #endif
    }

    /// The chapter's rows in the book's row table.
    private static func rowRange(of chapter: HadithBookData.Chapter) -> Range<Int> {
        chapter.firstRow..<(chapter.firstRow + chapter.rowCount)
    }

    // MARK: A long chapter, a part at a time

    /// The longest chapter laid out whole. The list gives every hadith its own Section (the ayah
    /// list's shape), and a List's layout costs the SQUARE of its section count. Measured 2026-11-12
    /// on the 17 Pro simulator, the push to a chapter of 921 hadiths (the longest the shelf had
    /// before the whole Musnad) took under a second, one of 2,924 froze for six, and the 11,737 of
    /// the Musnad's book of the Companions who narrated most had not come back after eighty.
    ///
    /// So a chapter longer than this is laid out a PART at a time, and the Previous | Next pair
    /// steps through its parts before it steps to the neighbouring chapter. Every chapter outside
    /// the Musnad is under the limit and renders whole, exactly as it always did.
    static let wholeChapterLimit = 1_000
    /// The most hadiths a part holds.
    static let partSizeGoal = 500

    /// How many hadiths a part of a chapter `count` long holds: the chapter cut into the fewest
    /// parts of at most `partSizeGoal`, evened out so the last part is never a stub.
    static func partLength(ofChapterWith count: Int) -> Int {
        guard count > wholeChapterLimit else { return max(count, 1) }
        let parts = (count + partSizeGoal - 1) / partSizeGoal
        return (count + parts - 1) / parts
    }

    /// Where the part holding the chapter's hadith at `index` starts: 0 in a chapter shown whole.
    static func partStart(holdingIndex index: Int, count: Int) -> Int {
        guard count > wholeChapterLimit, index >= 0, index < count else { return 0 }
        let length = partLength(ofChapterWith: count)
        return index / length * length
    }

    private static func partStart(holding idInBook: Int?, in hadiths: [HadithBookData.Hadith]) -> Int {
        guard hadiths.count > wholeChapterLimit, let idInBook,
              let index = hadiths.firstIndex(where: { $0.idInBook == idInBook }) else { return 0 }
        return partStart(holdingIndex: index, count: hadiths.count)
    }

    private var isInParts: Bool { allChapterHadiths.count > Self.wholeChapterLimit }

    /// The hadiths laid out, as indices into `allChapterHadiths`: the whole chapter, or its part.
    private var shownRange: Range<Int> {
        let count = allChapterHadiths.count
        guard isInParts else { return 0..<count }
        let start = min(max(0, partStart), count - 1)
        return start..<min(start + Self.partLength(ofChapterWith: count), count)
    }

    private var shownHadiths: [HadithBookData.Hadith] {
        isInParts ? Array(allChapterHadiths[shownRange]) : allChapterHadiths
    }

    /// Where the part before this one starts; nil at the chapter's first part and in a whole chapter.
    private var earlierPartStart: Int? {
        guard isInParts, shownRange.lowerBound > 0 else { return nil }
        return max(0, shownRange.lowerBound - Self.partLength(ofChapterWith: allChapterHadiths.count))
    }

    /// Where the part after this one starts; nil at the chapter's last part and in a whole chapter.
    private var laterPartStart: Int? {
        guard isInParts, shownRange.upperBound < allChapterHadiths.count else { return nil }
        return shownRange.upperBound
    }

    /// "Hadiths 4037-4525": the numbers the part starting at `start` covers, in the chapter list's
    /// own wording for a chapter's span.
    private func partLabel(startingAt start: Int) -> String {
        let count = allChapterHadiths.count
        let end = min(start + Self.partLength(ofChapterWith: count), count)
        guard start >= 0, start < end else { return "" }
        let part = Array(allChapterHadiths[start..<end])
        // The cited rows' span, as the chapter's own; a part with none keeps its rows' numbers.
        guard let range = Self.range(of: part, citedOnly: bookData.pack.citesAnyRow) ?? Self.range(of: part) else { return "" }
        return range.lowerBound == range.upperBound
            ? String(localized: "Hadith \(HadithBookView.citation(range.lowerBound))")
            : String(localized: "Hadiths \(HadithBookView.citation(range.lowerBound))-\(HadithBookView.citation(range.upperBound))")
    }

    /// Step to another part of this chapter: a chapter swap's landing (the literal top, the pair
    /// included, from the list's `onChange(of: partStart)`) and its last-read record.
    private func showPart(startingAt start: Int) {
        guard isInParts, allChapterHadiths.indices.contains(start) else { return }
        settings.hapticFeedback()
        // The part's text was never asked for before it was laid out (the chapter's first visit
        // was trusted to have decoded all of it, and to still hold it): now its landing is, BEFORE
        // the rows change, like a chapter swap's, so a step never decodes inside a row body.
        prefetchText(hadiths: allChapterHadiths, partStart: start, scrollTarget: nil)
        opening.cover(.hadiths, as: Self.pace(allChapterHadiths.count)) {
            partStart = start
            visibility.visibleIDs = []
            highlightedHadithID = nil
        }
        let book = book
        let first = allChapterHadiths[start]
        HadithLastReadDebounce.schedule {
            HadithStore.shared.recordLastRead(book: book, hadith: first)
        }
    }

    /// Lay out the part that holds a hadith about to be scrolled to. Nothing to do in a chapter
    /// shown whole, or when the hadith is in the part already on screen.
    private func showPart(holding idInBook: Int) {
        guard isInParts else { return }
        let start = Self.partStart(holding: idInBook, in: allChapterHadiths)
        guard start != partStart else { return }
        // The match was a row a moment ago, so its text is resident nearly always; the rest of
        // the part decodes behind it.
        prefetchText(hadiths: allChapterHadiths, partStart: start, scrollTarget: idInBook)
        partStart = start
        visibility.visibleIDs = []
    }

    // MARK: Text before rows

    /// The book rows the reader lands on in a chapter's `hadiths` (`HadithBookData.landingRows`):
    /// around the hadith a search or a reference opens on, or else the head of the part laid out.
    static func landingRows(in hadiths: [HadithBookData.Hadith], partStart: Int, target idInBook: Int?) -> Range<Int> {
        guard let first = hadiths.first else { return 0..<0 }
        let index = idInBook.flatMap { id in hadiths.firstIndex { $0.idInBook == id } } ?? partStart
        return HadithBookData.landingRows(firstRow: first.row, count: hadiths.count, index: index)
    }

    /// The book rows of the part laid out: the whole chapter when it is shown whole.
    private static func partRows(in hadiths: [HadithBookData.Hadith], partStart: Int) -> Range<Int> {
        guard let first = hadiths.first else { return 0..<0 }
        let count = hadiths.count
        guard count > wholeChapterLimit else { return first.row..<(first.row + count) }
        let start = min(max(0, partStart), count - 1)
        return (first.row + start)..<(first.row + min(start + partLength(ofChapterWith: count), count))
    }

    /// Have the text the reader lands on resident NOW and open the gate, then decode the rest of
    /// the part laid out off the main thread, so scrolling on through it never decodes inside a
    /// row body. The landing is one block, two at a seam; when the prewarms missed it, it is
    /// decoded right here (about 3 ms a block on the simulator's Debug build, measured 2026-11-13)
    /// instead of on a task the first frame would have to be drawn without. Never the whole of a
    /// long chapter: on a 3 GB phone a long book of the Musnad is twice what the cache keeps.
    private func prefetchText(hadiths: [HadithBookData.Hadith], partStart start: Int, scrollTarget: Int?) {
        let data = bookData
        data.prewarmText(rows: Self.landingRows(in: hadiths, partStart: start, target: scrollTarget))
        if !textReady { textReady = true }
        let part = Self.partRows(in: hadiths, partStart: start)
        guard !data.hasText(rows: part) else { return }
        Task.detached(priority: .userInitiated) { data.prewarmText(rows: part) }
    }

    /// The span of CITED hadith numbers a chapter covers ("1234-1256") - citation base numbers,
    /// falling back to idInBook per row for the books without citations (identical to the old label
    /// there). Min/max over the whole slice, never first/last: Sahih Muslim's citations are not
    /// monotonic within a chapter.
    ///
    /// `citedOnly` is the chapter tile's rule (`ChapterStats`): in a book that cites some rows, only
    /// the cited ones count, since an uncited row's number is its row and no citation. Without it
    /// the heading over a chapter named a wider span than the tile that opened it (2026-12-25).
    static func range(of all: [HadithBookData.Hadith], citedOnly: Bool = false) -> ClosedRange<Int>? {
        let hadiths = citedOnly ? all.filter { $0.citation != nil } : all
        guard var low = hadiths.first?.citedBaseNumber else { return nil }
        var high = low
        for hadith in hadiths.dropFirst() {
            let number = hadith.citedBaseNumber
            low = min(low, number)
            high = max(high, number)
        }
        return low...high
    }

    /// The book-order neighbours of the current chapter - the surah reader's Previous/Next, by chapter.
    private var previousChapter: HadithBookData.Chapter? {
        bookData.chapters.indices.contains(chapterIndex - 1) ? bookData.chapters[chapterIndex - 1] : nil
    }
    private var nextChapter: HadithBookData.Chapter? {
        bookData.chapters.indices.contains(chapterIndex + 1) ? bookData.chapters[chapterIndex + 1] : nil
    }

    /// Whether to show the Previous | Next pair at all. Both slots render whenever there is anywhere
    /// to go, so the test is the BOOK having more than one chapter, not this chapter having a
    /// neighbour: at chapter 1 the Previous slot is the dimmed "First Chapter", not nothing.
    private var showsChapterNav: Bool { bookData.chapters.count > 1 || isInParts }

    /// Swap the chapter in place - recompute its derived reading data, reset the search and visibility,
    /// and record it as Last Read - exactly as the surah reader swaps surahs without a new push.
    /// `recordLastRead: false` is for the page-mode entry jump TO the last read: recording the
    /// chapter's first hadith would overwrite the exact spot the page seed is about to land on.
    /// `landingOn` is the hadith the caller scrolls to next (a number match in another chapter): in a
    /// long chapter its part is the one laid out; a plain swap opens the chapter's first.
    private func navigateToChapter(_ target: HadithBookData.Chapter, recordLastRead: Bool = true, landingOn: Int? = nil) {
        settings.hapticFeedback()
        let hadiths = Array(bookData.hadiths(in: target))
        let start = Self.partStart(holding: landingOn, in: hadiths)
        // The new chapter's landing text first, so its rows are laid out with their text.
        prefetchText(hadiths: hadiths, partStart: start, scrollTarget: landingOn)
        let change = {
            chapter = target
            chapterIndex = bookData.chapters.firstIndex(where: { $0.id == target.id }) ?? 0
            allChapterHadiths = hadiths
            partStart = start
            chapterRange = Self.range(of: hadiths, citedOnly: bookData.pack.citesAnyRow)
            searchText = ""
            visibility.visibleIDs = []
            highlightedHadithID = nil
            // The selection is this chapter's. A Previous/Next swap used to keep select mode on
            // with the old chapter's picks counted in the title and nothing for the bar to act on
            // (`syncChapterFromIndex` already ended it; the surah reader's swap does too).
            isSelectingHadiths = false
            selectedHadithIDs = []
        }
        // Landing on a hadith, the rows change at once and the list goes to it (`openMatch`).
        if landingOn == nil { opening.cover(.hadiths, as: Self.pace(hadiths.count), change) } else { change() }
        onChapterChanged?(target)
        // The hadith landed on, when there is one: a number match in another chapter used to be filed as
        // that chapter's first hadith (2026-12-25).
        if recordLastRead, let first = landingOn.flatMap({ id in hadiths.first { $0.idInBook == id } }) ?? hadiths.first {
            // Through the shared debounce slot, like every other last-read record: an immediate store
            // publish mid-transition re-renders the observing book screen - the pop hazard - and in
            // the chapter list owns the record (single slot: last record wins).
            let book = book
            HadithLastReadDebounce.schedule {
                HadithStore.shared.recordLastRead(book: book, hadith: first)
            }
        }
    }

    @State private var searchText = ""
    /// The book screen's button row, for one chapter: gradings, word mode, order, and the two result
    /// kinds a chapter has. The session filters are this screen's own and never reset by themselves
    /// (a Previous/Next swap keeps them); the order and the Show choices are the shared preference.
    @State private var searchFilters = HadithSearchFilters.restored(scope: .oneChapter)
    @State private var showSearchFilterSheet = false
    @State private var isChapterSearchFocused = false
    /// The Compact switch beside the search's count pill (`CompactResultsToggle`): every match as the
    /// tab-wide search draws it, the stretch of the narration around the match, instead of the whole
    /// hadith. Kept, so it is still on in the next chapter.
    /// Since 2026-11-29 the same switch makes the reading rows compact too (`HadithRow.dense`, also in
    /// the title menu; Abu: "a button for list and Quran view and Hadith to make everything compact").
    @AppStorage("hadithChapterSearchCompact") private var searchCompact = false

    #if os(iOS)
    // Within-chapter AI search: the ONE all-books corpus (no per-book corpus any more - Performance
    // Guide, Phase 7 step 3), hits filtered to this book and chapter.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var chapterAIHits: [HadithBookData.Hadith] = []
    @State private var chapterAISearchTask: Task<Void, Never>?

    private func runChapterAISearch(query: String) {
        chapterAISearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filters = searchFilters
        guard SemanticSearchEngine.isSupported, filters.shows(.ai, in: .oneChapter),
              trimmed.count >= 3, !trimmed.containsArabicScript,
              !HadithBookData.isNumberQuery(HadithReferenceParser.localQuery(trimmed, in: book)) else {
            if !chapterAIHits.isEmpty { chapterAIHits = [] }
            return
        }
        let accept = filters.narrowingTest(for: book, data: bookData)
        let corpusID = HadithSemanticCorpus.id
        if !semanticEngine.isReady(corpusID), !semanticEngine.isBuilding(corpusID), !HadithSemanticCorpus.isGathering {
            // Load-or-build on the first AI-eligible query; `readyCorpora` re-runs this search.
            let engine = semanticEngine
            Task { await HadithSemanticCorpus.prepare(engine: engine, store: HadithStore.shared) }
        }
        let slugPrefix = "\(book.slug)|"
        let chapterID = chapter.id

        chapterAISearchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            // Over-fetch from the whole shelf, keep this chapter's rows - filtering after ranking
            // beats a per-chapter (or per-book) corpus.
            let results = await semanticEngine.search(corpusID: corpusID, query: trimmed, limit: 120)
            guard !Task.isCancelled else { return }
            let keys = await MainActor.run { semanticEngine.corpus(corpusID)?.itemKeys }
            let candidates = results.compactMap { result -> HadithBookData.Hadith? in
                guard let keys, keys.indices.contains(result.index) else { return nil }
                let key = keys[result.index]
                guard key.hasPrefix(slugPrefix), let number = Int(key.dropFirst(slugPrefix.count)),
                      let hadith = bookData.hadith(numbered: number), hadith.chapterId == chapterID else { return nil }
                return hadith
            }
            // A grading reads the rows' text blocks, so it is tested off the main thread.
            var kept: Set<Int>? = nil
            if let accept {
                let rows = candidates.map(\.row)
                kept = await Task.detached(priority: .userInitiated) { Set(rows.filter { $0 >= 0 && accept($0) }) }.value
                guard !Task.isCancelled else { return }
            }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines), filters == searchFilters,
                      chapterID == chapter.id else { return }
                chapterAIHits = candidates.filter { kept?.contains($0.row) ?? true }.prefix(6).map { $0 }
            }
        }
    }
    #endif

    /// The chapter's keyword matches for the settled query - filled by `runChapterKeywordSearch`
    /// (debounced, scanned off-main one search block at a time). The body reads this; it used to
    /// scan the chapter inside `body` on every keystroke and on every corpus progress tick.
    @State private var chapterKeywordMatches: [HadithBookData.Hadith] = []
    @State private var chapterKeywordTask: Task<Void, Never>?
    /// Non-empty when `chapterKeywordMatches` is the RANKED list (`HadithRankedSearch.rankedRows`
    /// over this chapter's rows): Best Match was chosen, or the exact scan found nothing and the
    /// forgiving answer (a misspelling, another word ending, words apart) stands in for it.
    @State private var chapterRanked = HadithRankedSearch.ScopedOutcome()

    private func runChapterKeywordSearch(query: String) {
        chapterKeywordTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filters = searchFilters
        guard !trimmed.isEmpty, filters.shows(.hadiths, in: .oneChapter) else {
            if !chapterKeywordMatches.isEmpty { chapterKeywordMatches = [] }
            if !chapterRanked.isEmpty { chapterRanked = HadithRankedSearch.ScopedOutcome() }
            return
        }
        // Script-aware, same as the book search: one field per query, matched against the fold the
        // pack carries - which is also the fold the highlighter uses, so "Allah's" and "A'ishah"
        // match what gets coloured. Number matches get their own labelled section above; a text
        // match on the same hadith would otherwise draw the identical row twice.
        let folded = HadithFold.query(trimmed)
        let numbered = Set(numberMatches().map(\.hadith.row))
        let data = bookData
        let range = Self.rowRange(of: chapter)
        let chapterID = chapter.id
        // The filters in force for THIS scan (the book screen's rule): words as needles with the Match
        // rule's word edges, the grading (plus Exact's letters) as a row test on text matches only, and
        // the one-needle sweep when none is set. A number reading is answered above, outside all of this.
        let needles = filters.needles(for: trimmed)
        let accept = filters.rowTest(for: book, data: data, query: trimmed)
        let rankedAccept = filters.rankedRowTest(for: book, data: data, query: trimmed)
        let isPlainScan = accept == nil && needles.queries.count == 1 && needles.rule == .contains
        let wantsRanked = filters.sort == .relevance
        let isNumberReading = HadithBookData.isNumberQuery(HadithReferenceParser.localQuery(trimmed, in: book))
        let book = book

        chapterKeywordTask = Task {
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }
            let scan = Task.detached(priority: .userInitiated) { () -> (hits: [HadithBookData.Hadith], ranked: HadithRankedSearch.ScopedOutcome) in
                let rows = isPlainScan
                    ? data.matchingRows(in: range, query: folded, limit: Int.max, part: filters.part)
                    : data.matchingRows(in: range, queries: needles.queries, requireAll: needles.requireAll,
                                        limit: Int.max, rule: needles.rule, accept: accept, part: filters.part)
                if Task.isCancelled { return ([], HadithRankedSearch.ScopedOutcome()) }
                var hits = rows.filter { !numbered.contains($0) }.map { data.hadiths[$0] }
                // The ranked lane over this chapter's rows: asked for (Best Match), or the exact scan
                // came back empty. Its rows REPLACE the list; a number reading has none (it is not words).
                var ranked = HadithRankedSearch.ScopedOutcome()
                if wantsRanked || rows.isEmpty, !isNumberReading {
                    ranked = HadithRankedSearch.rankedRows(query: trimmed, book: book, data: data, within: range,
                                                           cap: max(1, range.count), accept: rankedAccept, part: filters.part) ?? ranked
                    ranked.rows.removeAll { numbered.contains($0) || !data.hadiths.indices.contains($0) }
                    if !ranked.isEmpty { hits = ranked.rows.map { data.hadiths[$0] } }
                }
                let highlight = ranked.isEmpty || ranked.highlight.isEmpty ? trimmed : ranked.highlight
                // The first screenful's highlight folds and cross-language spans, warm before render.
                for hadith in hits.prefix(12) {
                    if Task.isCancelled { break }
                    let strings = hadith.allText
                    HighlightedSnippet.prewarmNormalization(of: [strings.arabic, strings.text, strings.narrator])
                    HadithRow.prewarmCrossLanguageSpans(query: highlight, text: strings)
                }
                return (hits, ranked)
            }
            let result = await withTaskCancellationHandler {
                await scan.value
            } onCancel: {
                scan.cancel()
            }
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines), filters == searchFilters,
                      chapterID == chapter.id else { return }
                chapterKeywordMatches = result.hits
                chapterRanked = result.ranked
            }
        }
    }
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    @State private var showChapterSettings = false
    /// The hadith the reader marked by tapping it - the ayah list's grey attention tint, for hadiths.
    /// Tap to mark (keep your place), tap again to clear; arriving at a searched hadith marks it too.
    @State private var highlightedHadithID: Int? = nil
    /// Set once the chapter has landed on `scrollToHadithId`. The landing runs from the list's
    /// `onAppear`, which runs again every time the tab comes back, and each run scrolled a reader who
    /// had read on back to the hadith they arrived at and marked it again (Abu, 2026-10-09). The surah
    /// reader's `didScrollDown`.
    @State private var didLandOnArrival = false
    /// The tapped match the list lands on once its search has cleared (`openMatch`).
    @State private var pendingMatchLanding: Int?
    /// Which hadiths are on screen - drives the pinned header's progress bar, the surah reader's way.
    /// A plain (NOT observed) reference in @State: rows write into it on every viewport crossing, and
    /// only ChapterProgressBar subscribes - so scrolling no longer invalidates this whole view.
    @State private var visibility = ChapterVisibilityModel()
    /// The chapter's reading mode: the scrolling list unless the reader asks for pages (via the title
    /// menu or Hadith Settings). Same key, same default, as the chapters screen declares.
    /// The title menu's chapter picker sheet.
    @State private var showChapterPicker = false
    /// Everyone this chapter's chains name, for the NARRATORS door at its foot (Abu, 2026-11-23:
    /// "would be nice to have the same thing with each chapter"): counted as the chapter appears
    /// and again when Previous or Next swaps it (`loadNarratorScope`). A scope of another chapter,
    /// or an empty one (no chain here the app reads), shows no door.
    ///
    /// Held as the door reads it (`HadithChapterNarratorsFoot`): a plain reference this view does
    /// not observe, so the count landing redraws the door and not the chapter.
    @State private var foot = HadithChapterFootModel()
    @State private var pushedNarrators: HadithNarratorScope?
    // Multi-select (list mode): pick several hadiths, then copy/share/bookmark them all at once - the
    // surah reader's select mode, for hadiths.
    @State private var isSelectingHadiths = false
    @State private var selectedHadithIDs: Set<Int> = []
    // The select bar's Share and Note, the surah reader's (`SurahView.showBulkShareSheet`).
    @State private var showBulkShareSheet = false
    @State private var showBulkNoteSheet = false
    @State private var bulkNoteDraft = ""
    /// The hadith checked last by hand, which a hold on another runs the selection FROM
    /// (`extendHadithSelection`). Only trusted while it is still selected, so the places that empty
    /// the selection need not clear it.
    @State private var selectionAnchorID: Int?

    private var isSearchActive: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The chapter's hadith search, SurahView's way: filter the reading list itself and show every
    /// match as a FULL row - no paging, no load-more, exactly how the ayah list filters in place.
    /// The matches come from state (`runChapterKeywordSearch`), never from a scan in the body.
    private func chapterMatches() -> [HadithBookData.Hadith] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return allChapterHadiths }
        return chapterKeywordMatches
    }

    private var chapterMatchesTitle: String {
        // Best Match keeps the list's own name: the capsule beside the count says the order.
        if chapterRanked.isEmpty || searchFilters.sort == .relevance { return String(localized: "MATCHING HADITHS") }
        return String(localized: "CLOSEST HADITHS")
    }

    /// The chapter list's order beside its count (`ResultsSortMenu`): by number, or Best Match.
    private var chapterSortMenu: ResultsSortMenu {
        ResultsSortMenu(orderTitle: String(localized: "By Number"), bestMatch: Binding(
            get: { searchFilters.sort == .relevance },
            set: { searchFilters.sort = $0 ? .relevance : .collection }
        ))
    }

    /// One line under the ranked header saying what was searched for when it was not what was typed.
    private var chapterRankedNotice: String? {
        if !chapterRanked.corrections.isEmpty {
            let to = chapterRanked.corrections.quotedWords(\.to)
            let from = chapterRanked.corrections.quotedWords(\.from)
            return String(localized: "Showing results for \(to) instead of \(from).")
        }
        if chapterRanked.relaxed { return String(localized: "No hadith carries every word. These carry the most of them.") }
        if searchFilters.sort != .relevance {
            return String(localized: "No hadith has these exact words. These are the closest: another word ending, or the words apart.")
        }
        return nil
    }

    private var chapterEmptyMessage: String {
        if !searchFilters.shows(.hadiths, in: .oneChapter) { return String(localized: "Hadith matches are turned off in the filters above.") }
        return searchFilters.hasSessionFilters ? String(localized: "No hadiths found with these filters.") : String(localized: "No hadiths found.")
    }

    /// One reading of a pure-number query, with the label that says WHICH reading it is.
    private struct NumberMatch: Identifiable {
        let hadith: HadithBookData.Hadith
        let caption: String
        var id: Int { hadith.row }
    }

    private static let ordinalFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter
    }()

    /// What "5" means while reading a chapter, in both senses a reader could mean it: the 5th hadith of
    /// THIS chapter, and the hadith numbered 5 in the whole book. They are the same row in a
    /// single-chapter book (the forties) and different rows everywhere else; either may not exist, in
    /// which case only the other shows.
    /// A chapter named in a number match's caption: its Arabic name in the Arabic interface. The pieces
    /// join through the catalog's "%@ · %@", whose Arabic reads "،": a "·" beside Arabic-Indic digits
    /// reads as a zero.
    private static func captionName(_ chapter: HadithBookData.Chapter) -> String {
        chapter.displayTitle
    }

    private func numberMatches() -> [NumberMatch] {
        // The book's own name is optional here: "bukhari 1:4" reads as "1:4".
        let local = HadithReferenceParser.localQuery(searchText, in: book)

        // "1:4": the fourth hadith of chapter 1, wherever the reader is now (Abu, 2026-09-21).
        if let reference = HadithBookData.chapterHadith(inQuery: local) {
            guard let hadith = bookData.hadith(chapterPosition: reference.chapter, position: reference.hadith) else { return [] }
            var caption = String(localized: "Chapter \(reference.chapter), Hadith \(reference.hadith)")
            if let home = bookData.chapter(of: hadith), home.id != chapter.id {
                caption = String(localized: "\(caption) · \(Self.captionName(home))")
            }
            return [NumberMatch(hadith: hadith, caption: caption)]
        }

        guard let query = HadithBookData.citationNumber(inQuery: local) else { return [] }
        let number = query.base
        let ordinal = Self.ordinalFormatter.string(from: NSNumber(value: number)) ?? "\(number)"

        var found: [NumberMatch] = []
        // "8a" names a citation variant, not an ordinal - the in-chapter reading is digits-only.
        if query.suffix == nil, number <= allChapterHadiths.count {
            found.append(NumberMatch(hadith: allChapterHadiths[number - 1], caption: String(localized: "\(ordinal) in this chapter")))
        }

        if let overall = bookData.hadith(referenced: number, suffix: query.suffix) {
            var caption = String(localized: "Hadith \(HadithBookView.citation(number)) in this book")
            // It can live in another chapter - name that chapter, since tapping the row goes there.
            if let home = bookData.chapter(of: overall), home.id != chapter.id {
                caption = String(localized: "\(caption) · \(Self.captionName(home))")
            }
            if let existing = found.firstIndex(where: { $0.hadith.row == overall.row }) {
                found[existing] = NumberMatch(hadith: overall, caption: String(localized: "\(found[existing].caption) · \(caption)"))
            } else {
                found.append(NumberMatch(hadith: overall, caption: caption))
            }
        }
        return found
    }

    /// Land on a match: mark it (the ayah list's arrival) and scroll to it. A number match can point
    /// OUTSIDE the current chapter, so the chapter is swapped in place first - Previous/Next's path.
    ///
    /// The landing waits for the rows: `onChange(of: searchText)` runs it once the chapter is back on the
    /// page. It was an animated clear and then one animated scroll 0.3 seconds later, across rows the list
    /// had not measured, so it went dark on the way and stopped short of the hadith (Abu, 2026-12-21).
    private func openMatch(_ hadith: HadithBookData.Hadith) {
        CompactSwitch.hold(for: 0.2) { leaveSearch(landingOn: hadith) }
    }

    private func leaveSearch(landingOn hadith: HadithBookData.Hadith) {
        let target = hadith.idInBook
        pendingMatchLanding = target
        if hadith.chapterId != chapter.id, let home = bookData.chapter(of: hadith) {
            // Clears the search and fires the haptic itself.
            navigateToChapter(home, landingOn: target)
        } else {
            settings.hapticFeedback()
            searchText = ""
            // In a long chapter the match may sit in another part than the one laid out.
            showPart(holding: target)
        }
        highlightedHadithID = target
    }

    /// What the page shows, as one choice - backs the title menu's "Page Text" picker, the mushaf's
    /// page-language picker for hadiths. 0 = Arabic & English, 1 = Arabic only, 2 = English only.
    var body: some View {
        // Whole, bars and all: the chapter finds its hadith as it appears, so it must appear with its rows.
        OpensBehindSkeleton(title: book.displayTitle, name: Self.pace(allChapterHadiths.count), shape: .hadiths, opening: opening) { reader }
    }

    /// Chapters of about a length take about as long (`PagePace`).
    private static func pace(_ hadiths: Int) -> String { "hadiths \(min(hadiths, 400) / 25)" }

    private var reader: some View {
        RenderCounter.hit("HadithChapterView")
        ChangePrinter.hit(Self.self)
        // A chapter is ALWAYS a scrolling list. The right-to-left paged reader this screen used to
        // offer (and its `hadithPageMode` toggle, in the toolbar and in Hadith Settings) was removed:
        // hadith are read as a list, unlike the mushaf, where a page is the unit the text is printed in.
        return chapterList
        // ONE pinned chapter-identity header for BOTH reading modes (the title above carries only the
        // book + chapter number, so nothing repeats). On iOS 26 the title bar's blurred ground runs on behind it: as
        // a plain inset the text stood in full ink between the two, and showed through the glass (Abu, 2026-12-25).
        .adaptiveSafeArea(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                // Only where no numbers run down the right edge, as in the surah reader.
                WithoutJumpRail(items: textReady ? hadithRailItems : []) {
                    ChapterProgressBar(
                        visibility: visibility,
                        firstID: allChapterHadiths.first?.idInBook,
                        lastID: allChapterHadiths.last?.idInBook,
                        isActive: !isSearchActive,
                        color: settings.accentColor.color
                    )
                }

                floatingChapterHeader

                // The book screen's filter buttons, under the chapter header while a search is live
                // (the field focused or holding text; a filter alone keeps its setting but not the
                // row). No bar background: the header above floats as glass too.
                if !isSelectingHadiths, isChapterSearchFocused || isSearchActive {
                    HadithSearchFilterBar(filters: $searchFilters, scope: .oneChapter) { showSearchFilterSheet = true }
                        // Before iOS 26 the row's horizontal scroller took spare height from this
                        // stack and left an empty band under the buttons.
                        .fixedSize(horizontal: false, vertical: true)
                        .heldToReadingColumn()
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        // Select mode takes the bar over the way the surah reader's does (`SurahView.applySurahToolbar`,
        // 2026-11-09): the count where the title was, Select All in the back button's place, Done
        // trailing. The bottom bar then holds only the actions (`selectionActionBar`).
        .navigationBarBackButtonHidden(isSelectingHadiths)
        .toolbar {
            if isSelectingHadiths {
                ToolbarItem(placement: .navigationBarLeading) {
                    selectAllButton
                }

                ToolbarItem(placement: .principal) {
                    selectionTitle
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    selectionDoneButton
                }
            } else {
                // The SurahView toolbar shape, exactly: the title IS the menu (a glass button carrying the
                // chapter identity), the gear top right. The old leading pages/list button lives in the
                // menu now - the chapters screen keeps its own toggle for the default.
                ToolbarItem(placement: .principal) {
                    chapterTitleMenuButton
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        settings.hapticFeedback()
                        showChapterSettings = true
                    } label: {
                        Image(systemName: "gear")
                    }
                    .accessibilityLabel("Hadith settings")
                    .tint(settings.adhanInk(.words))
                }
            }
        }
        .onChange(of: searchText) { text in
            runChapterKeywordSearch(query: text)
            #if os(iOS)
            runChapterAISearch(query: text)
            #endif
        }
        // A pressed filter button is a new search of the same words.
        .onChange(of: searchFilters) { filters in
            filters.persistPreferences()
            runChapterKeywordSearch(query: searchText)
            #if os(iOS)
            runChapterAISearch(query: searchText)
            #endif
        }
        // The order and the Show choices are one preference shared with the tab root and the book.
        .onAppear {
            searchFilters.adoptStoredPreferences()
            #if DEBUG
            // A chapter that lands on a hadith seeds its search after the landing instead
            // (`scheduleArrivalScroll`).
            if scrollToHadithId == nil { seedChapterSearch() }
            #endif
        }
        #if os(iOS)
        .onChange(of: semanticEngine.readyCorpora) { ready in
            guard ready.contains(HadithSemanticCorpus.id), !searchText.isEmpty else { return }
            runChapterAISearch(query: searchText)
        }
        #endif
        .sheet(isPresented: $showSearchFilterSheet) {
            HadithSearchFilterSheet(filters: $searchFilters, scope: .oneChapter)
                .smallMediumSheetPresentation()
        }
        // The match rows paint by the Match button's rule, not only filter by it.
        .environment(\.searchWordRule, searchFilters.highlightWordRule(for: searchText))
        .environment(\.hadithSearchPart, searchFilters.part)
        // Another grader chosen in there is another question of the grade filters.
        .sheet(isPresented: $showChapterSettings, onDismiss: { searchFilters.adoptStoredPreferences() }) {
            SettingsHadithView()
                .smallMediumSheetPresentation()
        }
        .sheet(isPresented: $showBulkShareSheet) {
            // The share editor with the whole selection on one card, in reading order: the surah
            // reader's bulk share. The selection stays as it was, like after the bar's other actions.
            let picked = selectedHadiths
            if !picked.isEmpty {
                HadithShareSheet(book: book, hadiths: picked)
                    .smallMediumSheetPresentation(startLarge: HadithShareSheet.opensLarge(hadithCount: picked.count))
            }
        }
        .sheet(isPresented: $showBulkNoteSheet) {
            // One note on every selected hadith (each becomes a bookmark carrying it), the surah
            // reader's bulk note.
            let picked = selectedHadiths
            NoteEditorSheet(
                title: picked.count == 1 ? String(localized: "Note for \(book.displayReference(picked[0].displayNumber))")
                    : String(localized: "Note for \(picked.count) Hadiths"),
                text: $bulkNoteDraft,
                replacing: HadithUserData.shared.bookmarks.filter { mark in
                    mark.slug == book.slug && !(mark.note ?? "").isEmpty && selectedHadiths.contains { $0.idInBook == mark.idInBook }
                }.count,
                onAttemptSave: { text in
                    if textContainsProfanity(text) {
                        return false
                    }
                    withAnimation(.easeInOut) { HadithUserData.shared.setNote(text, on: selectedHadiths, in: book) }
                    return true
                },
                onCancel: {},
                onSave: {}
            )
            .smallMediumSheetPresentation()
        }
        .sheet(isPresented: $showChapterPicker) {
            HadithChapterPickerSheet(book: book, bookData: bookData, currentChapterID: chapter.id) { picked in
                showChapterPicker = false
                guard picked.id != chapter.id else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    navigateToChapter(picked)
                }
            }
            .smallMediumSheetPresentation()
        }
        #if DEBUG
        // Headless visual verification of the share card (no tap access on the dev machine):
        // `-launchHadithOpen abudawud:120 -launchHadithShare` opens the share sheet for the landed hadith.
        .sheet(item: $debugShareHadith) { hadith in
            HadithShareSheet(book: book, hadith: hadith)
                .smallMediumSheetPresentation(startLarge: HadithShareSheet.opensLarge())
        }
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-launchHadithShare"),
                  let id = scrollToHadithId,
                  let target = allChapterHadiths.first(where: { $0.idInBook == id }) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { debugShareHadith = target }
        }
        #endif
        .onAppear {
            // The landing's text, then the rest of the part laid out, before any row asks for it
            // (nothing at all when resident). The hadith opened on is the landing only while its
            // part is the one on screen: back from a pushed screen after a step, the part's head is.
            let opened = scrollToHadithId.flatMap { id in
                Self.partStart(holding: id, in: allChapterHadiths) == partStart ? id : nil
            }
            prefetchText(hadiths: allChapterHadiths, partStart: partStart, scrollTarget: opened)
            // In LIST mode the chapter is the reading surface, so it owns the Last Read record - routed
            // through the ONE shared debounce slot, deferred past the push transition (`recordLastRead`
            // publishes through the store the PARENT book screen observes and renders, and re-diffing
            // the List hosting the auto-open NavigationLink mid-push is what spuriously popped a
            // deep-linked chapter back to the chapter list).
            // In a chapter shown in parts that is the part on screen: a step to another part, then back
            // from a pushed screen, filed the chapter's first hadith or the one opened on (2026-12-25).
            let target = opened.flatMap { id in allChapterHadiths.first { $0.idInBook == id } }
                ?? (allChapterHadiths.indices.contains(partStart) ? allChapterHadiths[partStart] : allChapterHadiths.first)
            if let target, !(onChapterChanged != nil && HadithColumnSelection.shared.isFirstPage) {
                let book = book
                HadithLastReadDebounce.schedule {
                    HadithStore.shared.recordLastRead(book: book, hadith: target)
                }
            }
        }
        // The paged footer's Previous/Next drives `chapterIndex` directly (it's a Binding into this
        // view) - keep the derived chapter state in lock-step so the title and list follow.
        .onChange(of: chapterIndex) { index in
            syncChapterFromIndex(index)
        }
        .onAppear { visibility.noteOpen(slug: book.slug, chapterID: chapter.id) }
        .onChange(of: chapter.id) { visibility.noteOpen(slug: book.slug, chapterID: $0) }
        // The NARRATORS door at the chapter's foot: counted for the chapter on screen, pushed from
        // out here, where the list's own re-diffing cannot reach the push.
        .onAppear { loadNarratorScope() }
        .onChange(of: chapter.id) { _ in loadNarratorScope() }
        .pushDestination(item: $pushedNarrators) { scope in
            HadithNarratorsIndexView(scope: scope)
        }
    }

    /// Counts this chapter's narrators for the door at its foot. At once, in the pass the chapter
    /// appears in, when the book's index is in hand (the chapter was opened from its book, which
    /// makes it); otherwise off the main thread (a chapter opened from a search result or a
    /// reference), the door arriving under the last hadith a moment later.
    private func loadNarratorScope() {
        let chapterID = chapter.id
        guard foot.narratorScope?.chapter?.id != chapterID else { return }
        let book = book
        let target = HadithNarratorScope.Chapter(id: chapterID, title: chapter.displayTitle(in: book),
                                                 rows: allChapterHadiths.map(\.idInBook))
        if let ready = HadithNarratorScope.ready(book: book, chapter: target) {
            foot.narratorScope = ready
            debugOpenNarrators()
            return
        }
        Task {
            let scope = await Task.detached(priority: .utility) { HadithNarratorScope.make(book: book, chapter: target) }.value
            // Still this chapter: Previous or Next may have swapped it meanwhile.
            guard chapter.id == chapterID else { return }
            foot.narratorScope = scope
            debugOpenNarrators()
        }
    }

    /// `-openChapterNarrators` (with `-launchHadithOpen <slug>:<id>`): the chapter's narrators,
    /// pushed once. Headless verification only.
    private func debugOpenNarrators() {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("-openChapterNarrators"), !Self.debugNarratorsOpened,
              let scope = foot.narratorScope, !scope.isEmpty else { return }
        Self.debugNarratorsOpened = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { pushedNarrators = scope }
        #endif
    }

    #if DEBUG
    private static var debugNarratorsOpened = false
    #endif

    /// Rebuild the derived chapter state when the INDEX moved without `navigateToChapter` (the paged
    /// footer's chevrons). No-op when already in sync.
    private func syncChapterFromIndex(_ index: Int) {
        guard bookData.chapters.indices.contains(index),
              bookData.chapters[index].id != chapter.id else { return }
        let target = bookData.chapters[index]
        let hadiths = Array(bookData.hadiths(in: target))
        prefetchText(hadiths: hadiths, partStart: 0, scrollTarget: nil)
        chapter = target
        allChapterHadiths = hadiths
        partStart = 0
        chapterRange = Self.range(of: hadiths, citedOnly: bookData.pack.citesAnyRow)
        highlightedHadithID = nil
        isSelectingHadiths = false
        selectedHadithIDs = []
        onChapterChanged?(target)
    }

    /// A search result or reference landed here: open on the hadith itself, and MARK
    /// it (the Quran's arrival rule: the selection shows you where you landed; tap to clear). Fired
    /// once the rows exist, which is `textReady` - not the List's appearance.
    private func scheduleArrivalScroll(_ scrollProxy: ScrollViewProxy) {
        guard let target = scrollToHadithId, !didLandOnArrival else { return }
        didLandOnArrival = true
        highlightedHadithID = target
        land(on: target, scrollProxy, isArrival: true)
    }

    /// Puts a hadith of the chapter at the top of the list: an arrival's landing, and a tapped match's.
    private func land(on target: Int, _ scrollProxy: ScrollViewProxy, isArrival: Bool = false) {
        // Landing on the chapter's FIRST hadith lands at the literal top, the Previous/Next pair
        // included (the chapter-swap rule): anchoring hadith 1 itself left the pair's bottom edge
        // peeking out under the bar.
        let landsOnTop = allChapterHadiths.first?.idInBook == target && showsChapterNav
        let anchorID = landsOnTop ? "chapter-top-nav" : "chapter-hadith-\(target)"
        // Opened ON the hadith, the way a searched ayah opens in the surah reader (`scrollToAyah`):
        // plain jumps from the first frame, no animation. The animated scroll a beat after the push
        // rode down past every hadith above the target, a long ride on a long chapter (Abu,
        // 2026-10-31: "for Quran when I search an ayah ... it opens on it but for Hadith it scrolls
        // down"). The List lays rows out as they come on screen, so a far target can land a little
        // off on the first jump; the later ones correct it from the rows measured around it.
        // A search started meanwhile ends the landing: its rows are not the ones the jumps aim at.
        // The row lands at the top with its heading just above it, out of sight: down by the heading's
        // height, so the landing shows where the hadith stands in the book. In the same frame as each
        // jump (`ListScrollHolder.landNow`), never after it: the heading coming down a beat after the
        // landing slid the whole list (Abu, 2026-12-14).
        let opensWithHeading = !landsOnTop && allChapterHadiths.first(where: { $0.idInBook == target }).map { chapterHeadingPlacements[$0.row]?.above.isEmpty == false } == true
        let headingLanding = HadithChapterCards.metrics(dense: searchCompact).headingLanding
        func jump(_ remaining: Int) {
            guard !isSearchActive else { return }
            scrollProxy.scrollTo(anchorID, anchor: .top)
            let landed = opensWithHeading && headingListScroll.landNow(reach: 4_000, rowInset: headingLanding)
            guard remaining > 0 else {
                // When the last jump could not bring it down, it is asked for until the list can answer:
                // on a cold launch the list is out of the window through every jump
                // (`revealHeadingAfterLanding` has how often and why).
                if opensWithHeading, !landed {
                    headingListScroll.revealHeadingAfterLanding(
                        reach: 4_000, rowInset: headingLanding, stillWanted: { !isSearchActive })
                }
                #if DEBUG
                guard isArrival else { return }
                seedChapterSearch()
                // `-hadithChapterEnd`: the chapter's foot (its narrators and the Previous/Next pair),
                // for a screenshot (no tap tooling).
                if ProcessInfo.processInfo.arguments.contains("-hadithChapterEnd"), showsChapterNav {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        scrollProxy.scrollTo("chapter-bottom-nav", anchor: .bottom)
                    }
                }
                #endif
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { jump(remaining - 1) }
        }
        DispatchQueue.main.async { jump(3) }
    }

    #if DEBUG
    /// `-hadithChapterSearch <term>` (with `-launchHadithOpen <slug>:<id>`): the in-chapter search.
    /// After the landing's last jump, never on a clock that can meet one: a jump and the search
    /// landing in the same update crashed the app (2026-12-13). The jump aims at the reading list's
    /// section for the hadith; the search swaps in a list with fewer sections before the jump is
    /// applied, and UIKit raises on a section that is no longer there. A stalled main thread on a
    /// cold launch is what lined the two up.
    private func seedChapterSearch() {
        HadithBookView.debugSeed("-hadithChapterSearch") { if searchText.isEmpty { searchText = $0 } }
    }
    #endif

    /// The SurahView title button, for a chapter: the glass label opens a menu with the chapter picker,
    /// multi-select, the pages/list flip, and - the mushaf's page-language picker - what text the page shows.
    private var chapterTitleMenuButton: some View {
        Menu {
            // The surah title's row and, there being no book button in this bar, the list's text sizes and
            // Compact, as the Quran reader's book menu has them.
            MenuRow {
                MenuRowButton(String(localized: "Choose Chapter"), systemImage: "list.bullet", columns: 2) {
                    showChapterPicker = true
                }

                // Multi-select: pick several hadiths, then copy/share/bookmark them all at once. A list-mode
                // feature - entering it from a page flips to the list first, the surah reader's rule.
                MenuRowButton(String(localized: "Select Hadiths"), systemImage: "checkmark.circle", columns: 2) {
                    withAnimation(.easeInOut) { beginSelectingHadiths() }
                }
            }

            HadithTextSizeMenuRow()

            // The chapter's Compact switch, the search's own (`searchCompact`).
            Toggle(isOn: Binding(get: { searchCompact }, set: { CompactSwitch.set($searchCompact, to: $0) })) {
                Label("Compact", systemImage: "rectangle.compress.vertical")
            }
            .toggleStyle(.automatic)

        } label: {
            TitlePillRoom(width: titleRoom) { chapterTitleLabel }
        }
        .frame(maxWidth: .infinity)
    }

    /// The width the title pill may take on an upright phone: the window less the back button, the gear and the air around
    /// them. No limit where the bar has room to spare.
    private var titleRoom: CGFloat {
        guard horizontalSizeClass == .compact, verticalSizeClass != .compact,
              let window = UIApplication.shared.connectedScenes
                .compactMap({ ($0 as? UIWindowScene)?.keyWindow?.bounds.width }).first
        else { return .infinity }
        return max(120, window - 140)
    }

    /// The title carries the BOOK and the chapter NUMBER only - the chapter's full name (both scripts)
    /// lives in the pinned header below, so the two never repeat each other.
    ///
    /// The surah title's metrics and its way of making room: whole, the letters closer together, then a little smaller. Where
    /// that is not enough (the two Forties) the Arabic name goes to the second line, beside the chapter, before the letters
    /// get too small to read. Until 2026-12-24 a long book's name ran under the gear.
    private var chapterTitleLabel: some View {
        TitlePillText { typeSize in
            ViewThatFits(in: .horizontal) {
                chapterTitlePill(1, tight: false, typeSize)
                chapterTitlePill(1, tight: true, typeSize)
                chapterTitlePill(0.94, tight: true, typeSize)
                chapterTitlePill(0.88, tight: true, typeSize)
                chapterTitlePill(1, tight: false, stacked: true, typeSize)
                chapterTitlePill(1, tight: true, stacked: true, typeSize)
                chapterTitlePill(0.88, tight: true, stacked: true, typeSize)
            }
        }
        // Bar chrome: the pill stops scaling at the extra-large text size (see `NavigationTitlePill`).
        .dynamicTypeSize(...NavigationTitlePill.typeSizeCeiling)
    }

    private func chapterTitlePill(_ scale: CGFloat, tight: Bool, stacked: Bool = false, _ typeSize: DynamicTypeSize) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 10 * scale) {
                // The Arabic interface names the book once, by the Arabic title beside it.
                if !AppLanguage.isArabicScript {
                    Text(book.markedTitle)
                        .font(.system(size: NavigationTitlePill.pointSize(.subheadline, at: typeSize) * scale, weight: .bold)
                            .width(tight ? .condensed : .standard))
                }
                if !stacked || AppLanguage.isArabicScript { chapterTitleArabic(scale, typeSize) }
            }

            HStack(spacing: 8) {
                if stacked, !AppLanguage.isArabicScript { chapterTitleArabic(0.78 * scale, typeSize) }
                Text(bookData.position(of: chapter) == 0
                     ? "Introduction"
                     : "Chapter \(bookData.position(of: chapter)) of \(bookData.chapters.count - (bookData.opensWithIntroduction ? 1 : 0))")
                    .font(.system(size: NavigationTitlePill.pointSize(.caption2, at: typeSize) * scale))
            }
            // -2, NOT the surah pill's pull-up: that is tuned for the Quran faces' contained metrics, but
            // hadith Arabic (full tashkeel, and the Basic face's tall line box) has real descenders here,
            // and pulled further they sat on top of this line with no gap at all.
            .padding(.top, stacked ? 0 : -2)
        }
        .lineLimit(1)
        // The smallest try on the narrowest window, never cut.
        .minimumScaleFactor(0.6)
        .foregroundColor(.primary)
        .contentShape(Rectangle())
        .padding(.horizontal)
        // The Arabic face's own air stands over the first line; a line without it brings some.
        .padding(.top, stacked ? 6 : 0)
        .padding(.bottom, stacked ? 4 : 6)
        .barTitleGlass()
    }

    /// The book's Arabic name, at the surah title's size whatever the Arabic-face setting: the Basic face used to drop
    /// this to plain .headline and scale down to half, which is why this pill sat visibly smaller than the surah reader's.
    private func chapterTitleArabic(_ scale: CGFloat, _ typeSize: DynamicTypeSize) -> some View {
        HighlightedSnippet(
            source: HadithTashkeel.name(book.arabicTitle),
            term: "",
            font: Font.arabic(settings.nonQuranArabicFontName, size: (NavigationTitlePill.pointSize(.headline, at: typeSize) + 2) * scale),
            accent: settings.accentColor.color,
            fg: .primary,
            lineLimit: 1
        )
        .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
    }

    private var chapterList: some View {
        ScrollViewReader { scrollProxy in
        #if os(iOS)
        // The hadiths' places in the chapter down the edge, the surah reader's ayah rail: the
        // numbers the rows lead with, the book's own citation in the bubble.
        let railItems = !isSearchActive && textReady ? hadithRailItems : []
        #endif
        List {
            Group {
                if isSearchActive {
                    // SurahView's search, exactly: the reading list filters IN PLACE - every match as a
                    // FULL row in its own Section, or a short row of one card with Compact on
                    // (`resultRows`), the count pill up top, no paging. Tapping a match clears the
                    // search, scrolls to the hadith, and MARKS it (the ayah list's arrival).
                    let numbered = numberMatches()
                    let allMatches = chapterMatches()
                    // Every match is a full row in its own Section, which a List cannot lay out by
                    // the thousand (`wholeChapterLimit`): a word half of a long chapter carries
                    // lists its first thousand rows and says how many there are.
                    let matches = allMatches.count > Self.wholeChapterLimit ? Array(allMatches.prefix(Self.wholeChapterLimit)) : allMatches

                    // A number query answers first: the labelled hadith(s) that number names, above
                    // whatever the same digits happen to match in the text.
                    if !numbered.isEmpty {
                        Section(header: SectionPillHeader(title: String(localized: "BY NUMBER"), count: numbered.count, countText: SearchResultCount.text(numbered.count, .hadith))) {}
                            .padding(.bottom, -12)

                        resultRows(numbered) { match in
                                selectableRow(
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(match.caption)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                            // Wraps rather than shrinking (Abu, 2026-12-10: "it's chopped").
                                            .lineLimit(2)

                                        // No `searchText`: highlighting the digits inside the narration is
                                        // noise - the number is the row's identity here, not a text match.
                                        chapterRow(match.hadith, compact: searchCompact) {
                                            openMatch(match.hadith)
                                        }
                                    },
                                    for: match.hadith
                                ) { openMatch(match.hadith) }
                        }
                    }

                    #if os(iOS)
                    // AI hits the keyword filter (or the number lookup) already shows would render
                    // twice - the AI section carries only the extras, above the keyword rows.
                    let shownRows = Set(allMatches.map(\.row)).union(numbered.map(\.hadith.row))
                    let aiOnly = chapterAIHits.filter { !shownRows.contains($0.row) }
                    if !aiOnly.isEmpty {
                        Section(header: SectionPillHeader(title: String(localized: "AI MATCHES"), count: aiOnly.count, icon: "sparkles", countText: SearchResultCount.text(aiOnly.count, .hadith))) {}
                            .padding(.bottom, -12)

                        resultRows(aiOnly) { hadith in
                            selectableRow(
                                chapterRow(hadith, compact: searchCompact) { openMatch(hadith) },
                                for: hadith
                            ) { openMatch(hadith) }
                        }
                    }
                    #endif

                    // "No hadiths found" would contradict the rows just above it, so the text-match
                    // section stands down entirely once a number has answered.
                    // The ranked list (see `chapterRanked`) says so in its header, and says why it is
                    // not the exact one.
                    let notice = matches.count < allMatches.count
                        ? String(localized: "Showing \(matches.count) of \(allMatches.count)").localizedDigits
                        : (chapterRanked.isEmpty ? nil : chapterRankedNotice)
                    if !matches.isEmpty || numbered.isEmpty {
                        Section(header: SectionPillHeader(title: chapterMatchesTitle, count: allMatches.count,
                                                          countText: SearchResultCount.text(matches.count, .hadith, total: allMatches.count),
                                                          compactToggle: allMatches.isEmpty ? nil : $searchCompact,
                                                          sortMenu: allMatches.isEmpty ? nil : chapterSortMenu)) {
                            if matches.isEmpty {
                                EmptyStateView(chapterEmptyMessage, symbol: "text.magnifyingglass",
                                               size: chapterAIHits.isEmpty ? .page : .row)
                                ExactLettersOffRow(isOn: $searchFilters.exactLetters)
                            } else if let notice {
                                Text(notice)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.bottom, matches.isEmpty || notice != nil ? 0 : -12)
                    }

                    resultRows(matches) { hadith in
                        // The ranked rows paint the words the engine matched (a corrected spelling, say).
                        selectableRow(
                            chapterRow(hadith, searchText: chapterRanked.isEmpty || chapterRanked.highlight.isEmpty ? searchText : chapterRanked.highlight,
                                       compact: searchCompact) {
                                openMatch(hadith)
                            },
                            for: hadith
                        ) { openMatch(hadith) }
                    }
                } else {
                    // The Quran ayah list's shape: each hadith is its own Section, with a Previous/Next
                    // chapter pair at the top and bottom that swaps the chapter in place (both, 2026-12-24:
                    // Abu missed the top one the day it was gone). The chapter's identity is the pinned
                    // header above; rows report visibility for its progress bar.
                    if showsChapterNav {
                        // Its probe hands the List over before a landing's first jump, so that jump
                        // can bring its heading down in the same frame (`ListScrollHolder.landNow`).
                        Section {
                            chapterNavButtonPair()
                                .background(ListScrollProbe(holder: headingListScroll))
                        }
                        .id("chapter-top-nav")
                    }

                    // No rows until the landing text is resident, which `prefetchText` sees to as
                    // the screen appears (see `textReady`), and nothing in their place: the spinner
                    // that stood here only ever flashed.
                    // The compilers' chapter headings (`HadithChapterHeadingIndex`): a hadith that
                    // opens one carries it as its Section's header, and a closing note as its footer,
                    // so the list keeps one Section a hadith. The rest keep the plain Section.
                    let headingPlacements = chapterHeadingPlacements
                    HadithReadingListLayout(holder: headingListScroll) {
                        // Where it is known to draw the same: ONE Section, each hadith a card of its own
                        // (`HadithChapterCards`), which the List builds as it scrolls.
                        cardRows(textReady ? shownHadiths : [], placements: headingPlacements)
                    } sections: {
                        ForEach(textReady ? shownHadiths : []) { hadith in
                            readingSection(hadith, placement: headingPlacements[hadith.row])
                        }
                    }

                    // The chapter's narrators, under its last hadith: everyone its chains name. (In
                    // a long chapter read a part at a time, the whole chapter's, at each part's foot.)
                    // No header: the door names itself (Abu, 2026-12-13: "just keep the link without the header").
                    if textReady, !isSelectingHadiths {
                        HadithChapterNarratorsFoot(model: foot, chapterID: chapter.id) { pushedNarrators = $0 }
                    }

                    // With its rows: alone under the top pair it would show for a frame and jump away.
                    if showsChapterNav, textReady {
                        Section { chapterNavButtonPair() }
                            .id("chapter-bottom-nav")
                    }
                }
            }
            .themedListRowBackground()
        }
        .modifier(HadithCardRowFloor(reading: !isSearchActive))
        #if os(iOS)
        .jumpIndexRailRoom(railItems)
        #endif
        // The ayah list's fix for a pinned header sitting flush on the first row: breathing room
        // via the list's top content margin, not a phantom spacer row.
        .applyConditionalListStyle(topContentMargin: Self.listTopMargin, readingWidth: true)
        .compactListSectionSpacing()
        #if os(iOS)
        .jumpIndexRail(railItems, accessibilityName: String(localized: "Hadith index"), proxy: scrollProxy, showsProgress: false) { item in
            // The stops index the hadiths laid out (`hadithRailItems`): the whole chapter, or its part.
            let index = shownRange.lowerBound + item.id
            return allChapterHadiths.indices.contains(index) ? "chapter-hadith-\(allChapterHadiths[index].idInBook)" : nil
        }
        #endif
        .onAppear {
            if textReady { scheduleArrivalScroll(scrollProxy) }
        }
        .onChange(of: textReady) { ready in
            if ready { scheduleArrivalScroll(scrollProxy) }
        }
        .onChange(of: searchText) { _ in
            guard !isSearchActive, let target = pendingMatchLanding else { return }
            pendingMatchLanding = nil
            land(on: target, scrollProxy)
        }
        .onReceive(HadithSettings.shared.objectWillChange) { _ in
            // Will-change: the new value lands after this returns.
            DispatchQueue.main.async {
                let shows = Settings.shared.showHadithChapterHeadings
                if shows != showsChapterHeadings { showsChapterHeadings = shows }
            }
        }
        #if DEBUG
        .debugCompactPress($searchCompact)
        // A walk's way into Select mode, which no tap of its reaches (`post:HadithSelect:<n>` picks
        // the chapter's first n hadiths; `:bookmark` is the bar's Bookmark, `:clear` takes the
        // picked hadiths' bookmarks off again without the dialog).
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("AlIslamDebugHadithSelect"))) { note in
            let argument = note.object as? String ?? ""
            switch argument {
            case "bookmark":
                bulkToggleHadithBookmarks()
            case "clear":
                for hadith in selectedHadiths where store.isBookmarked(slug: book.slug, idInBook: hadith.idInBook) {
                    store.toggleBookmark(book: book, hadith: hadith)
                }
            default:
                beginSelectingHadiths()
                selectedHadithIDs = Set(allChapterHadiths.prefix(Int(argument) ?? 2).map(\.idInBook))
            }
        }
        #endif
        // (The pinned chapter header + progress bar live at the BODY level now.)
        .onChange(of: chapterIndex) { _ in
            // A Previous/Next chapter swap lands at the LITERAL top of the new chapter - the nav
            // buttons above the first hadith included - not at hadith 1 with them scrolled away.
            scrollToListTop(scrollProxy)
        }
        // A step to another part of a long chapter lands the same way. (A match that opens in
        // another part moves the part too; its own scroll, a beat later, takes it to the hadith.)
        .onChange(of: partStart) { _ in
            scrollToListTop(scrollProxy)
        }
        // Apple Music-style: the bottom search bar minimizes while scrolling down. Select mode swaps
        // the search for the bulk-action bar, exactly like the surah reader's list.
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            if isSelectingHadiths {
                selectionActionBar
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            } else {
                SearchBar(text: $searchText,
                          placeholder: String(localized: "Search this chapter"),
                          onFocusChanged: { focused in
                              withAnimation { isChapterSearchFocused = focused }
                          })
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
                    .minimizedBarStyle(barsCollapsed)
            }
        }
        }
    }

    /// The literal top of what is laid out: the Previous | Next pair above the first hadith when it
    /// is there, the first hadith otherwise. Where a chapter swap and a step between parts land.
    private func scrollToListTop(_ scrollProxy: ScrollViewProxy) {
        let target: String
        if showsChapterNav {
            target = "chapter-top-nav"
        } else if let first = shownHadiths.first?.idInBook {
            target = "chapter-hadith-\(first)"
        } else {
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation { scrollProxy.scrollTo(target, anchor: .top) }
        }
    }

    #if os(iOS)
    /// The hadith rail's stops, by place in the chapter (1, 10, 20 ...), for a chapter of 20 or more:
    /// over the hadiths laid out, so in a long chapter the rail rules the part on screen (501, 520 ...).
    private var hadithRailItems: [JumpIndexItem] {
        let hadiths = allChapterHadiths
        guard hadiths.count >= 20 else { return [] }
        let shown = shownRange
        return JumpIndexItem.numberedStops(Array((shown.lowerBound + 1)...shown.upperBound),
                                           title: { String(localized: "Hadith \(shown.lowerBound + $0 + 1)") },
                                           subtitle: { book.displayReference(hadiths[shown.lowerBound + $0].displayNumber) })
    }
    #endif

    // MARK: Multi-select (the surah reader's bulk actions, for hadiths)

    /// Turns select mode on with nothing in it (the title menu's Select Hadiths). The surah
    /// reader's `beginSelectingAyahs`: a search keeps its results under select mode but not its
    /// keyboard (the bar it is typed in gives way to the action bar, and a field that leaves the
    /// screen focused never reports losing focus, so the flag is cleared by hand), and the reading
    /// mark goes, a tint that would read as one more pick. Callers wrap this in their own animation.
    private func beginSelectingHadiths() {
        endEditing()
        if isChapterSearchFocused { isChapterSearchFocused = false }
        highlightedHadithID = nil
        selectedHadithIDs = []
        selectionAnchorID = nil
        isSelectingHadiths = true
    }

    /// Toggle one hadith's place in the selection. The one checked last is where a hold runs from
    /// (`extendHadithSelection`); unchecking it leaves nothing to run from.
    private func toggleHadithSelection(_ idInBook: Int) {
        if selectedHadithIDs.contains(idInBook) {
            selectedHadithIDs.remove(idInBook)
            if selectionAnchorID == idInBook { selectionAnchorID = nil }
        } else {
            selectedHadithIDs.insert(idInBook)
            selectionAnchorID = idInBook
        }
    }

    /// A hold in select mode, the surah reader's `extendSelection`: every hadith from the one
    /// checked last through the held one joins the selection, in the order the list shows them
    /// (the chapter's own, across its parts, or a search's results), and the held hadith is where
    /// the next hold runs from. With nothing to run from it is a slow tap and toggles the hadith.
    /// A run only ever adds.
    private func extendHadithSelection(_ idInBook: Int) {
        guard let anchor = selectionAnchorID, anchor != idInBook, selectedHadithIDs.contains(anchor) else {
            toggleHadithSelection(idInBook)
            return
        }
        let order = listedSearchHadithIDs ?? allChapterHadiths.map(\.idInBook)
        guard let from = order.firstIndex(of: anchor), let to = order.firstIndex(of: idInBook) else {
            toggleHadithSelection(idInBook)
            return
        }
        selectedHadithIDs.formUnion(order[min(from, to)...max(from, to)])
        selectionAnchorID = idInBook
    }

    /// The hadiths a search lists that can be picked, in the order the list shows them (by number,
    /// the AI matches, then the matches), nil with no query: what Select All and a hold's run
    /// cover while a search narrows the list, not the chapter behind it. A number match from
    /// another chapter is left out (see `chapterRow`). The same rules the list is built by, from
    /// the same state.
    private var listedSearchHadithIDs: [Int]? {
        guard isSearchActive else { return nil }
        let numbered = numberMatches().map(\.hadith)
        let allMatches = chapterMatches()
        var ids: [Int] = []
        var seen = Set<Int>()
        func add(_ hadith: HadithBookData.Hadith) {
            guard hadith.chapterId == chapter.id, seen.insert(hadith.idInBook).inserted else { return }
            ids.append(hadith.idInBook)
        }
        numbered.forEach(add)
        #if os(iOS)
        let shownRows = Set(allMatches.map(\.row)).union(numbered.map(\.row))
        chapterAIHits.filter { !shownRows.contains($0.row) }.forEach(add)
        #endif
        allMatches.prefix(Self.wholeChapterLimit).forEach(add)
        return ids
    }

    /// A hadith as the reading list and its search draw it, wired for select mode. The selection
    /// is this chapter's, so a number match from ANOTHER chapter takes no part in it.
    /// The Compact switch draws the reading list's hadiths smaller and bare (`HadithRow.dense`), and a
    /// search's matches as the tab-wide search's short rows (`compact`, see `resultRows`).
    /// `onScrollDown`: a search result's leading full swipe, the ayah search's "Scroll Down" (ends the
    /// search on that hadith, as a tap on the result does).
    /// A hadith of the reading list (not a search result), in its own Section, or as a card of its
    /// own among the card rows (`cardRadius`, see `cardRows`).
    private func readingRow(_ hadith: HadithBookData.Hadith, cardRadius: CGFloat? = nil) -> some View {
        // The ayah list's tap grammar: selecting mode builds the selection (accent tint, see
        // `selectableRow`); otherwise tap-to-mark (grey attention tint). Outside select mode the row's
        // own controls (number pill, menu) win their taps.
        selectableRow(chapterRow(hadith, searchText: searchText), for: hadith,
                      isMarked: highlightedHadithID == hadith.idInBook, cardRadius: cardRadius) {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.15)) {
                highlightedHadithID = highlightedHadithID == hadith.idInBook ? nil : hadith.idInBook
            }
        }
            .id("chapter-hadith-\(hadith.idInBook)")
            .onAppear { visibility.visibleIDs.insert(hadith.idInBook) }
            .onDisappear { visibility.visibleIDs.remove(hadith.idInBook) }
            // The landing hadith hands the List to `headingListScroll` itself: landing deep in a chapter,
            // no heading has been on screen yet to do it, and the heading stayed under the bar.
            .background {
                if hadith.idInBook == scrollToHadithId {
                    ListScrollProbe(holder: headingListScroll)
                }
            }
            // The card rows lower the List's row floor; the row's sheets get the List's own back.
            .modifier(HadithCardRowFloorRestore())
    }

    /// The reading list as ONE Section (`HadithChapterCards` has the why and the where). Each hadith
    /// is a row that wears its card as its cell background, and under it a row for what stands
    /// between it and the next card: the closing notes that end on it, the gap, the headings the
    /// next hadith opens. Two rows an element, always, so the List counts its rows from their type
    /// and builds them as they scroll in (memory: list rows must be one view). The ForEach's own id
    /// is the hadith's scroll id, which is the only id `scrollTo` finds on a ForEach row.
    ///
    /// The headings above the FIRST hadith and the notes under the LAST have no card on their other
    /// side, so those rows stand outside the ForEach (an empty row there would still take its
    /// height), and so does the last hadith, whose own `id` then serves `scrollTo`.
    @ViewBuilder
    private func cardRows(_ hadiths: [HadithBookData.Hadith],
                          placements: [Int: HadithChapterHeadingIndex.Placement]) -> some View {
        let dense = searchCompact
        let radius = HadithChapterCards.cornerRadius
        Section {
            if let first = hadiths.first, let lead = placements[first.row], !lead.above.isEmpty {
                HadithCardGap(closing: nil, headings: lead, dense: dense, edge: .top, holder: headingListScroll)
                    .hadithCardGapCell()
            }
            ForEach(HadithCardEntry.entries(hadiths.dropLast(), next: hadiths.dropFirst(), placements: placements)) { entry in
                readingRow(entry.hadith, cardRadius: radius)
                    .listRowSeparator(.hidden)
                HadithCardGap(closing: entry.closing, headings: entry.nextHeadings, dense: dense, edge: nil,
                              holder: headingListScroll)
                    .hadithCardGapCell()
            }
            if let last = hadiths.last {
                readingRow(last, cardRadius: radius)
                    .listRowSeparator(.hidden)
                if let closing = placements[last.row], closing.hasFooter {
                    HadithCardGap(closing: closing, headings: nil, dense: dense, edge: .bottom, holder: headingListScroll)
                        .hadithCardGapCell()
                }
            }
        }
        .readerSectionSpacing(compact: dense)
    }

    /// The hadith's Section, with the chapter headings above it as its header and the closing notes
    /// after it as its footer when it has them. Four arms rather than one Section with headers that
    /// may be empty: an empty header still takes its height in a grouped List. The branch is round the
    /// Section, never round the row, so the List still counts its rows from their type
    /// (memory: list rows must be one view).
    @ViewBuilder
    private func readingSection(_ hadith: HadithBookData.Hadith,
                                placement: HadithChapterHeadingIndex.Placement?) -> some View {
        let dense = searchCompact
        if let placement, !placement.above.isEmpty, placement.hasFooter {
            Section {
                readingRow(hadith)
            } header: {
                HadithChapterHeadingStack(headings: placement.above, dense: dense, cardOutset: HadithChapterCards.rowMargin)
                    .background(ListScrollProbe(holder: headingListScroll))
            } footer: {
                HadithChapterFooterStack(placement: placement, dense: dense, cardOutset: HadithChapterCards.rowMargin)
            }
            .readerSectionSpacing(compact: dense)
        } else if let placement, !placement.above.isEmpty {
            Section {
                readingRow(hadith)
            } header: {
                HadithChapterHeadingStack(headings: placement.above, dense: dense, cardOutset: HadithChapterCards.rowMargin)
                    .background(ListScrollProbe(holder: headingListScroll))
            }
            .readerSectionSpacing(compact: dense)
        } else if let placement, placement.hasFooter {
            Section {
                readingRow(hadith)
            } footer: {
                HadithChapterFooterStack(placement: placement, dense: dense, cardOutset: HadithChapterCards.rowMargin)
            }
            .readerSectionSpacing(compact: dense)
        } else {
            Section {
                readingRow(hadith)
            }
            .readerSectionSpacing(compact: dense)
        }
    }

    /// The chapter headings standing in this chapter, by row (`HadithChapterHeadingIndex.placements`,
    /// built once per chapter and kept). Empty when the switch is off and in a book with none.
    private var chapterHeadingPlacements: [Int: HadithChapterHeadingIndex.Placement] {
        guard showsChapterHeadings else { return [:] }
        return HadithChapterHeadingIndex.shared.placements(slug: book.slug, rows: Self.rowRange(of: chapter))
    }

    /// A search's results: a card each, as the chapter reads, or with Compact on the rows of ONE card,
    /// which is how the tab-wide searches list theirs (Abu, 2026-12-14: "theres so many i can just make
    /// it compact and it would be like im searching in quran view"). The branch is round the ForEach,
    /// never round a row (memory: list rows must be one view).
    @ViewBuilder
    private func resultRows<Item: Identifiable, Row: View>(_ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) -> some View {
        if searchCompact {
            Section {
                ForEach(items) { row($0) }
            }
        } else {
            ForEach(items) { item in
                Section { row(item) }
            }
        }
    }

    private func chapterRow(_ hadith: HadithBookData.Hadith, searchText: String = "", compact: Bool = false,
                            onScrollDown: (() -> Void)? = nil) -> some View {
        let id = hadith.idInBook
        let selectable = hadith.chapterId == chapter.id
        return HadithRow(
            book: book, hadith: hadith, searchText: searchText,
            compact: compact, dense: searchCompact && !compact, showsChapterPosition: !compact,
            isSelecting: isSelectingHadiths && selectable,
            isSelected: isSelectingHadiths && selectedHadithIDs.contains(id),
            onToggleSelection: {
                withAnimation(.easeInOut(duration: 0.1)) { toggleHadithSelection(id) }
            },
            onScrollDown: onScrollDown,
            // The actions sheet's Select Hadiths: select mode, this hadith checked.
            onSelectHadiths: selectable && !isSelectingHadiths ? {
                withAnimation(.easeInOut) {
                    beginSelectingHadiths()
                    toggleHadithSelection(id)
                }
            } : nil
        )
        .equatable()
    }

    /// Select mode's gestures and wash on a row, a reading row or a search result alike: a tap
    /// toggles the hadith, a hold selects the run up to it, and only the selection is tinted (the
    /// ayah row's wash, filling the whole cell: Abu, 2026-10-09, "fix it for hadith"). Outside
    /// select mode the row keeps its own tap (`plainTap`) and its reading mark (`isMarked`), and
    /// the hold is masked off so the row's long-press menu opens. A search result used to jump to
    /// its hadith on a tap in select mode too, which ended the search being picked from.
    private func selectableRow<Row: View>(_ row: Row, for hadith: HadithBookData.Hadith, isMarked: Bool = false,
                                          cardRadius: CGFloat? = nil,
                                          plainTap: @escaping () -> Void) -> some View {
        let id = hadith.idInBook
        let selectable = hadith.chapterId == chapter.id
        let isSelected = isSelectingHadiths && selectedHadithIDs.contains(id)
        let standsAside = isSelectingHadiths && !selectable
        return row
            .contentShape(Rectangle())
            .onTapGesture {
                guard isSelectingHadiths else {
                    plainTap()
                    return
                }
                guard selectable else { return }
                settings.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.1)) { toggleHadithSelection(id) }
            }
            .highPriorityGesture(
                LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                    settings.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.1)) { extendHadithSelection(id) }
                },
                including: isSelectingHadiths && selectable ? .all : .subviews
            )
            .opacity(standsAside ? 0.45 : 1)
            .allowsHitTesting(!standsAside)
            // A hadith being read aloud takes the reciting ayah's wash, and a highlighted one its
            // highlight's (`HadithReadAloudWash`).
            .modifier(HadithReadAloudWash(
                book: book, hadith: hadith, isSelecting: isSelectingHadiths,
                fallback: isSelectingHadiths
                    ? (isSelected ? ReaderRowTint.accent(settings.accentColor.color, defaultView: settings.defaultView) : nil)
                    : (isMarked ? ReaderRowTint.attention : nil),
                showsHighlight: true, cardRadius: cardRadius
            ))
    }

    private var selectedHadiths: [HadithBookData.Hadith] {
        allChapterHadiths.filter { selectedHadithIDs.contains($0.idInBook) }
    }

    /// Every selected hadith is already bookmarked - the bar's bookmark button then removes instead
    /// (the surah reader's `allSelectedBookmarked` rule).
    private var allSelectedBookmarked: Bool {
        !selectedHadithIDs.isEmpty && selectedHadiths.allSatisfy { store.isBookmarked(slug: book.slug, idInBook: $0.idInBook) }
    }

    /// Bookmarks every selected hadith that isn't, or - when all of them are - removes all the
    /// bookmarks after ONE confirmation (every removal asks first; notes on them are lost with them).
    private func bulkToggleHadithBookmarks() {
        let targets = selectedHadiths
        if allSelectedBookmarked {
            // One hadith: the single removal's own question, which names it ("Remove 1 bookmarks?"
            // otherwise).
            if targets.count == 1, let only = targets.first {
                withAnimation(.easeInOut) { store.toggleBookmarkOrConfirm(book: book, hadith: only) }
                return
            }
            let noted = targets.filter { store.note(slug: book.slug, idInBook: $0.idInBook) != nil }.count
            RemovalConfirmation.present(
                title: String(localized: "Remove \(targets.count) bookmarks?"),
                message: noted > 0
                    ? String(localized: "The selected hadiths will be removed from your bookmarks, and their notes will be deleted.")
                    : String(localized: "The selected hadiths will be removed from your bookmarks."),
                confirmTitle: String(localized: "Remove Bookmarks")
            ) {
                withAnimation(.easeInOut) {
                    HadithUserData.shared.removeBookmarks(Set(targets.map { "\(book.slug)|\($0.idInBook)" }))
                }
            }
        } else {
            withAnimation(.easeInOut) { HadithUserData.shared.mark(targets, in: book) }
        }
    }

    /// The bulk actions while selecting, the surah reader's bar exactly (`SurahView.selectionActionBar`,
    /// 2026-11-09): one glass row of bare symbols, Copy, Share, Bookmark, Highlight, Note, where the
    /// search normally sits. Copy and Share make what the ayah bar's do: one card of the whole
    /// selection, or its text (Abu, 2026-12-13: "consistency between Quran and Hadith"); Highlight
    /// came over with hadith highlights. The display settings stay the Quran's: a hadith has no
    /// tajweed to apply. The count, Select All and Done moved up to the navigation bar for the
    /// duration (see the toolbar), so the two readers' select modes read the same.
    private var selectionActionBar: some View {
        HStack(spacing: 0) {
            bulkActionButton(String(localized: "Copy"), systemImage: "doc.on.doc") {
                HadithShareSheet.copyToPasteboard(book: book, hadiths: selectedHadiths)
            }
            bulkActionButton(String(localized: "Share"), systemImage: "square.and.arrow.up") {
                showBulkShareSheet = true
            }
            HadithBulkBookmarkButton(book: book, hadiths: selectedHadiths, hasSelection: !selectedHadithIDs.isEmpty,
                                     tint: settings.accentColor.color) {
                bulkToggleHadithBookmarks()
            }
            HadithBulkHighlightMenu(book: book, hadiths: selectedHadiths)
            bulkActionButton(String(localized: "Note"), systemImage: "note.text") {
                bulkNoteDraft = ""
                showBulkNoteSheet = true
            }
        }
        .disabled(selectedHadithIDs.isEmpty)
        .opacity(selectedHadithIDs.isEmpty ? 0.45 : 1)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .conditionalGlassEffect()
    }

    /// Select mode's navigation bar, in place of the chapter title, the gear and the back button: the
    /// count as the title, Select All leading, Done trailing (the system's edit-mode arrangement).
    private var selectionTitle: some View {
        Text("\(selectedHadithIDs.count) Selected")
            .font(.headline)
            .monospacedDigit()
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
    }

    /// The whole chapter on screen, or none of it. In a long chapter what is on screen is its part:
    /// Select All adds that part to whatever is already picked, and a second tap clears everything.
    /// While a search narrows the list it is the results (`listedSearchHadithIDs`): it used to
    /// take the chapter behind them.
    private var selectAllButton: some View {
        let shown = shownHadiths
        let listed = listedSearchHadithIDs
        let allSelected: Bool
        if let listed {
            allSelected = !listed.isEmpty && listed.allSatisfy { selectedHadithIDs.contains($0) }
        } else if isInParts {
            allSelected = !shown.isEmpty && shown.allSatisfy { selectedHadithIDs.contains($0.idInBook) }
        } else {
            allSelected = !allChapterHadiths.isEmpty && selectedHadithIDs.count >= allChapterHadiths.count
        }

        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) {
                selectedHadithIDs = allSelected ? [] : selectedHadithIDs.union(listed ?? shown.map(\.idInBook))
            }
        } label: {
            Text(allSelected ? "Deselect All" : "Select All")
                .lineLimit(1)
        }
        .tint(settings.accentColor.color)
    }

    private var selectionDoneButton: some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) {
                isSelectingHadiths = false
                selectedHadithIDs = []
            }
        } label: {
            // The check, not the word (Abu, 2026-11-29: "DONT SAY DONE ... have check and x mark"):
            // the sheet toolbar's confirming glyph, in its weight.
            Image(systemName: "checkmark")
                .font(.body.weight(.semibold))
        }
        .tint(settings.accentColor.color)
        .accessibilityLabel("Done")
    }

    /// A bare symbol in an equal-width slot, the title for VoiceOver: the surah reader's
    /// `bulkActionLabel`, so the two bars draw alike.
    private func bulkActionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundColor(settings.accentColor.color)
                .frame(maxWidth: .infinity, minHeight: 36)
                .contentShape(Rectangle())
                .accessibilityLabel(title)
        }
        .buttonStyle(.plain)
    }

    /// The chapter's identity, pinned above the list: its number in glass leading (the surah header's
    /// badge), the name across the whole width beside it, and under the name the Arabic, the hadiths'
    /// numbers and their count.
    ///
    /// The name is never shrunk and never cut (Abu, 2026-12-14: "hadith chapter headings chopped how
    /// can we make it prettier"). It stood in capitals on one line, beside the count: "PROPHETIC
    /// COMMENTARY ON THE QUR'AN (TAFSEER OF TH..." at 60% of its size, and about 250 of the shelf's
    /// chapters have a name too wide for that line. Set as it is written it is narrower, it has the line to
    /// itself, and a long one takes a second. The one-line rule it kept was the paged reader's, where
    /// the header changed with the page and a taller one moved the text mid-read; a chapter is a list
    /// now, and its name stays put for as long as it is open.
    ///
    /// A tap opens Choose Chapter (Abu, 2026-12-25), and the two small arrows say so, as they do on the Quran
    /// reader's page and juz. Not while hadiths are being picked: the title that opens it is away then too.
    private var floatingChapterHeader: some View {
        Button {
            settings.hapticFeedback()
            showChapterPicker = true
        } label: {
            floatingChapterHeaderCard
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!isSelectingHadiths)
        .accessibilityHint(Text("Choose Chapter"))
        .accessibilityIdentifier("hadithChapterHeader")
        .padding(.top, 4)
        .padding(.bottom, 6)
        .padding(.horizontal, settings.defaultView ? 20 : 16)
        .heldToReadingColumn()
        .zIndex(1)
    }

    /// One look, whatever the name's length (Abu, 2026-12-25: "make Hadith floating chapter look better"): the number in
    /// its ring, the name over the span and the count, the Arabic name across from them at a size that can be read.
    /// A longer name takes the width first, and a longer one still a second line. No name is ever shrunk or cut.
    private var floatingChapterHeaderCard: some View {
        HStack(alignment: .center, spacing: 11) {
            Text("\(bookData.position(of: chapter))")
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundColor(settings.accentColor.color)
                .padding(.horizontal, 5)
                .frame(width: chapterNumberSize, height: chapterNumberSize)
                .background(Circle().fill(settings.accentColor.color.opacity(0.14)))

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        chapterHeaderName
                            .fixedSize()
                        chapterHeaderNumbers
                    }
                    Spacer(minLength: 6)
                    chapterHeaderArabic(lines: 1)
                }

                VStack(alignment: .leading, spacing: 2) {
                    chapterHeaderName
                    HStack(spacing: 10) {
                        chapterHeaderNumbers
                        Spacer(minLength: 6)
                        chapterHeaderArabic(lines: 1)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    chapterHeaderName
                    chapterHeaderArabic(lines: nil)
                    chapterHeaderNumbers
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !isSelectingHadiths {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(settings.accentColor.color.opacity(0.8))
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 14)
        .padding(.vertical, 8)
        // Bar chrome, like the title pill above it: a name of three lines at the largest sizes would
        // take the screen from the hadiths.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .contentShape(Rectangle())
        .conditionalGlassEffect(rectangle: true)
    }

    /// The chapter's name, or the Arabic one where a book has no other.
    private var chapterHeaderName: some View {
        HadithBookView.chapterTitle(chapter, book: book)
            .accessibilityAddTraits(.isHeader)
    }

    /// The chapter's Arabic name across from the English one, or nothing where the name already is the Arabic.
    /// Comma-safe via the snippet renderer, like every other Arabic label in this tab.
    @ViewBuilder
    private func chapterHeaderArabic(lines: Int?) -> some View {
        if !chapter.arabicStandsAlone, !chapter.titleIsArabic, !chapter.arabic.isEmpty {
            HighlightedSnippet(
                source: HadithTashkeel.name(chapter.arabic),
                term: "",
                // Anchored to the style, not sized from the phone's setting (`chapterTitleArabicFont`): the header stops
                // growing at accessibility1, and the Arabic has to stop with it.
                font: settings.useFontArabic
                    ? Font.arabic(settings.nonQuranArabicFontName, size: 17, relativeTo: .footnote)
                    : .footnote.weight(.semibold),
                accent: settings.accentColor.color,
                fg: .primary,
                lineLimit: lines
            )
            .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
            .fixedSize(horizontal: lines == 1, vertical: true)
        }
    }

    /// "8-58 • 51 Hadiths", as on the chapter's tile. Never shrunk or cut.
    private var chapterHeaderNumbers: some View {
        HadithBookView.chapterSpanAndCount(range: chapterRange, count: allChapterHadiths.count)?
            .font(.caption)
            .foregroundColor(.secondaryOnGlass)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
    }

    /// Previous | Next chapter, side by side - the surah reader's navigation pair, in ITS order:
    /// Previous on the left, Next on the right. (Only the PAGES turn right-to-left.)
    ///
    /// BOTH slots always render, like the surah reader's pair: at the book's ends the dead direction
    /// stays visible but dimmed, with "First Chapter" / "Last Chapter" where a name would be - so it
    /// reads as "there is nothing before this one", not as a mysteriously missing button (user rule:
    /// make it clear you can't go back/forward there).
    ///
    /// In a long chapter, laid out a part at a time, a slot steps to the part before or after the
    /// one on screen, named by the hadith numbers it holds ("Hadiths 4037-4525"), and only at the
    /// chapter's own first or last part does it name the neighbouring chapter.
    @ViewBuilder
    private func chapterNavButtonPair() -> some View {
        HStack(spacing: 10) {
            if let earlier = earlierPartStart {
                navButton(title: String(localized: "Previous"), subtitle: Text(verbatim: partLabel(startingAt: earlier)), enabled: true,
                          systemImage: "chevron.backward", trailing: false) { showPart(startingAt: earlier) }
            } else {
                chapterNavButton(title: String(localized: "Previous"), chapter: previousChapter, endNote: String(localized: "First Chapter"),
                                 systemImage: "chevron.backward", trailing: false)
            }
            if let later = laterPartStart {
                navButton(title: String(localized: "Next"), subtitle: Text(verbatim: partLabel(startingAt: later)), enabled: true,
                          systemImage: "chevron.forward", trailing: true) { showPart(startingAt: later) }
            } else {
                chapterNavButton(title: String(localized: "Next"), chapter: nextChapter, endNote: String(localized: "Last Chapter"),
                                 systemImage: "chevron.forward", trailing: true)
            }
        }
    }

    private func chapterNavButton(title: String, chapter target: HadithBookData.Chapter?, endNote: String,
                                  systemImage: String, trailing: Bool) -> some View {
        let subtitle = target.map { chapter -> Text in
            let ordinal = bookData.position(of: chapter)
            // An introduction has no number of its own.
            let number = ordinal == 0 ? "" : "\(ordinal). "
            // The Arabic interface names the chapter by its Arabic title, in its own digits.
            if AppLanguage.isArabicScript {
                return Text(verbatim: number.localizedDigits + chapter.displayTitle(in: book))
            }
            // An Arabic name after the number: the mark keeps the number on the left of it.
            if chapter.titleIsArabic {
                return Text(verbatim: "\u{200E}\(number)")
                    + Text(verbatim: HadithTashkeel.name(chapter.arabic)).font(HadithBookView.chapterTitleArabicFont(.caption))
            }
            return Text(verbatim: number + chapter.displayTitle(in: book))
        } ?? Text(verbatim: endNote)
        return navButton(title: title, subtitle: subtitle, enabled: target != nil, systemImage: systemImage, trailing: trailing) {
            if let target { navigateToChapter(target) }
        }
    }

    /// One slot of the pair: where it goes is the caller's (a chapter, or a part of this one).
    private func navButton(title: String, subtitle: Text, enabled: Bool, systemImage: String, trailing: Bool,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if !trailing {
                    chapterNavChevron(systemImage, enabled: enabled)
                }

                VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(enabled ? .primary : .secondary)
                        // One word on one line: at the largest text sizes it broke as "Previ-ous" (2026-12-25).
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)

                    // The pair's subtitles wrap rather than each shrinking to a size of its own
                    // (Abu, 2026-12-10: "it's chopped"), on as many lines as the name needs: two
                    // still cut "64. Military Expeditions led by the Prophet" (2026-12-14).
                    subtitle
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(trailing ? .trailing : .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: trailing ? .trailing : .leading)

                if trailing {
                    chapterNavChevron(systemImage, enabled: enabled)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
    }

    /// The chevron in a soft accent disc - the surah reader's `surahNavigationChevron`, so the pair
    /// reads as tappable on both Liquid Glass and the classic look. The dead direction's disc goes
    /// gray with the rest of its slot.
    private func chapterNavChevron(_ systemImage: String, enabled: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.footnote.weight(.bold))
            .foregroundColor(enabled ? settings.accentColor.color : .secondary)
            .frame(width: 28, height: 28)
            .background(
                Circle()
                    .fill((enabled ? settings.accentColor.color : Color.secondary).opacity(0.16))
            )
    }
}

/// The select bar's Bookmark: Unbookmark, filled, once every picked hadith is saved. Its own view,
/// like `HadithBulkHighlightMenu` below, so the bookmarks it shows are observed here. The chapter
/// screen observes neither the store nor the user data, and its parent's passes no longer rebuild
/// it (`HadithChapterDestination`): drawn from the chapter, the button kept saying Bookmark after
/// the tap that saved them all (as it always had in the iPad's two columns).
private struct HadithBulkBookmarkButton: View {
    private let settings = Settings.shared
    @ObservedObject private var userData = HadithUserData.shared

    let book: HadithCatalogBook
    let hadiths: [HadithBookData.Hadith]
    /// Something is picked. Told apart from `hadiths` being empty, as the chapter's own rule is.
    let hasSelection: Bool
    /// The accent, handed down: the chapter observes it, this view does not.
    let tint: Color
    let action: () -> Void

    var body: some View {
        let allBookmarked = hasSelection
            && hadiths.allSatisfy { userData.isBookmarked(slug: book.slug, idInBook: $0.idInBook) }
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            // `HadithChapterView.bulkActionButton`'s label, so the bar's five slots draw alike.
            Image(systemName: allBookmarked ? "bookmark.fill" : "bookmark")
                .font(.body.weight(.semibold))
                .foregroundColor(tint)
                .frame(maxWidth: .infinity, minHeight: 36)
                .contentShape(Rectangle())
                .accessibilityLabel(allBookmarked ? String(localized: "Unbookmark") : String(localized: "Bookmark"))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Chapter picker (the SurahPickerSheet, for chapters)

/// The title menu's "Choose Chapter": every chapter with its ordinal, names, and count - the current
/// one highlighted - swapping the chapter IN PLACE on selection, the surah picker's exact behavior.
/// The select bar's Highlight (`SurahView.bulkHighlightMenu`): one color for the whole selection,
/// bookmarking whatever wasn't saved; Remove Highlight only when something picked wears one. Its own
/// view so the highlight state it shows is observed here, not by the whole chapter screen.
private struct HadithBulkHighlightMenu: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var userData = HadithUserData.shared

    let book: HadithCatalogBook
    let hadiths: [HadithBookData.Hadith]

    /// The one color every picked hadith wears, or nil for a mixed (or plain) selection.
    private var uniformHighlight: AyahHighlightColor? {
        guard let first = hadiths.first,
              let color = userData.highlight(slug: book.slug, idInBook: first.idInBook) else { return nil }
        return hadiths.allSatisfy { userData.highlight(slug: book.slug, idInBook: $0.idInBook) == color } ? color : nil
    }

    var body: some View {
        let selected = uniformHighlight
        let anyHighlighted = hadiths.contains { userData.highlight(slug: book.slug, idInBook: $0.idInBook) != nil }

        Menu {
            highlightPaletteMenuItems(
                current: selected,
                offersRemove: anyHighlighted,
                settings: settings,
                toggle: { color in
                    userData.setHighlight(color, on: hadiths, in: book)
                },
                remove: {
                    userData.setHighlight(nil, on: hadiths, in: book)
                }
            )
        } label: {
            Image(systemName: "highlighter")
                .font(.body.weight(.semibold))
                .foregroundColor(selected?.color ?? settings.accentColor.color)
                .frame(maxWidth: .infinity, minHeight: 36)
                .contentShape(Rectangle())
                .accessibilityLabel(String(localized: "Highlight"))
        }
        .buttonStyle(.plain)
    }
}

struct HadithChapterPickerSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.dismiss) private var dismiss

    let book: HadithCatalogBook
    let bookData: HadithBookData
    let currentChapterID: Int
    let onPick: (HadithBookData.Chapter) -> Void

    @State private var searchText = ""

    /// Tiles or a list, whichever the tab's books are in (Abu, 2026-12-24: "For Hadith select
    /// chapter support grid mode like Quran"). As in Choose Surah, the page behind holds the choice, so
    /// the sheet has no button of its own for it.
    @AppStorage("hadithGridMode") private var gridMode = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ObservedObject private var store = HadithUserData.shared

    private var gridColumns: Int {
        tabGridColumnCount(accessibilitySize: dynamicTypeSize.isAccessibilitySize,
                           compactHeight: verticalSizeClass == .compact)
    }

    /// Hadith counts per chapter. `Chapter.rowCount` was computed when the pack was built, so this
    /// is O(chapters) - the old whole-book reduce re-ran per body pass of the sheet, per keystroke.
    private var countsByChapter: [Int: Int] {
        bookData.chapters.reduce(into: [:]) { $0[$1.id] = $1.rowCount }
    }

    private var filteredChapters: [(offset: Int, element: HadithBookData.Chapter)] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = Array(bookData.chapters.enumerated())
        guard !query.isEmpty else { return all }
        // Compare against the fold the pack precomputed (like the chapter list's own filter does)
        // instead of live-cleaning every chapter title on main per keystroke.
        let folded = HadithFold.query(query)
        return all.filter { (!folded.isEmpty && bookData.matches($0.element, folded)) || String(bookData.position(of: $0.element)) == query }
    }

    /// Open ALREADY positioned on the current chapter - the surah picker's exact behavior. The
    /// repeated fire covers the sheet transition swallowing a scroll issued mid-presentation.
    private func scrollToCurrentChapter(_ proxy: ScrollViewProxy) {
        guard searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard let index = filteredChapters.firstIndex(where: { $0.element.id == currentChapterID }) else { return }

        // A tile's row is named by its first tile (see `chapterGrid`).
        let chunk = tileGridChunk(columns: gridColumns)
        let target = gridMode ? Self.gridRowID(index - index % chunk) : AnyHashable(currentChapterID)
        let requestScroll = { proxy.scrollTo(target, anchor: .center) }
        DispatchQueue.main.async {
            requestScroll()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { requestScroll() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { requestScroll() }
        }
    }

    private static func gridRowID(_ start: Int) -> AnyHashable { "choose-chapter-row-\(start)" }

    /// The book page's own tiles, one grid row to a List row, the open chapter ringed.
    private var chapterGrid: some View {
        let chapters = filteredChapters.map(\.element)
        let chunk = tileGridChunk(columns: gridColumns)
        let stats = HadithBookView.chapterStats(bookData, slug: book.slug)
        return Section {
            ForEach(Array(stride(from: 0, to: chapters.count, by: chunk)), id: \.self) { start in
                SummaryTileGrid(columns: gridColumns) {
                    ForEach(chapters[start..<min(start + chunk, chapters.count)]) { chapter in
                        chapterTile(chapter, stats: stats)
                    }
                }
                .tileGridChunkRow(start: start, count: chapters.count, chunk: chunk)
                .id(Self.gridRowID(start))
            }
        }
    }

    private func chapterTile(_ chapter: HadithBookData.Chapter, stats: HadithBookView.ChapterStats) -> some View {
        let favorite = store.isChapterFavorite(slug: book.slug, chapterId: chapter.id)
        let isCurrent = chapter.id == currentChapterID
        return Button {
            settings.hapticFeedback()
            onPick(chapter)
        } label: {
            HadithBookView.chapterTileLabel(chapter, book: book, stats: stats, term: searchText, isCurrent: isCurrent)
        }
        .buttonStyle(.plain)
        .contentSurface(
            clear: !favorite,
            rectangle: true,
            useColor: favorite ? 0.25 : nil,
            customTint: favorite ? settings.accentColor.color : nil,
            inRow: true
        )
        .gridFavoriteStar(
            isFavorite: favorite,
            accent: settings.accentColor.color,
            accessibilityName: chapter.displayTitle,
            showsOutline: false
        ) {
            store.toggleChapterFavoriteOrConfirm(book: book, chapter: chapter)
        }
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    var body: some View {
        SheetNavigationContainer {
            ScrollViewReader { proxy in
            List {
                if gridMode {
                    chapterGrid
                        .themedListRowBackground()
                } else {
                let counts = countsByChapter
                ForEach(filteredChapters, id: \.element.id) { _, chapter in
                    Button {
                        settings.hapticFeedback()
                        onPick(chapter)
                    } label: {
                        HStack(spacing: 10) {
                            Text("\(bookData.position(of: chapter))")
                                .font(.caption.weight(.bold))
                                .foregroundColor(settings.accentColor.color)
                                .frame(minWidth: 30)
                                .padding(.vertical, 6)
                                .contentSurface(
                                    useColor: chapter.id == currentChapterID ? 0.3 : nil,
                                    customTint: chapter.id == currentChapterID ? settings.accentColor.color : nil,
                                    inRow: true
                                )

                            VStack(alignment: .leading, spacing: 2) {
                                // The Arabic interface titles the row by the Arabic name and leaves
                                // out the Arabic line under it.
                                // As many lines as it needs, never a shrink or a cut (Abu,
                                // 2026-12-10: "it's chopped").
                                HadithBookView.chapterTitle(chapter, book: book,
                                                            weight: chapter.id == currentChapterID ? .bold : .semibold)

                                if !chapter.titleIsArabic, !chapter.arabic.isEmpty {
                                    HighlightedSnippet(
                                        source: HadithTashkeel.name(chapter.arabic),
                                        term: "",
                                        font: settings.useFontArabic
                                            ? Font.arabic(settings.nonQuranArabicFontName, size: UIFont.preferredFont(forTextStyle: .caption1).pointSize + 2)
                                            : .caption,
                                        accent: settings.accentColor.color,
                                        fg: .secondary
                                    )
                                    .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                                    .fixedSize(horizontal: false, vertical: true)
                                }
                            }

                            Spacer(minLength: 8)

                            if let count = counts[chapter.id] {
                                CountPill(count: count)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .id(chapter.id)
                }
                // On the ForEach, not on each row: the modifier is a branch, and on a row it makes
                // the row one the List builds to count (see `OneRow`). Here it paints the same cells.
                .themedListRowBackground()
                }
            }
            .applyConditionalListStyle()
            .compactListSectionSpacing()
            .navigationTitle("Choose Chapter")
            .navigationBarTitleDisplayMode(.inline)
            .adaptiveSafeArea(edge: .bottom) {
                SearchBar(text: $searchText, placeholder: String(localized: "Search chapters"))
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
            .dismissKeyboardOnScroll()
            .sheetDismissToolbar()
            .onAppear { scrollToCurrentChapter(proxy) }
            }
        }
        .accentColor(settings.accentColor.color)
    }
}

#endif
