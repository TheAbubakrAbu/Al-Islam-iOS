import SwiftUI

// The open-books cache over the app's bundled hadith packs (every collection ships inside the app -
// nothing is downloaded, and there is no cache to manage), plus favorites, bookmarks, last-read, and
// the Hadith of the Day engine.

#if os(iOS)

// MARK: - User collections (favorites, bookmarks, notes)

/// The reader's own marks - favorite books/chapters, bookmarks, and their notes - split OUT of
/// HadithStore's `objectWillChange`: the store used to publish constantly (bulk downloads, per-book
/// decode ticks), and every row observing it just for bookmark state re-rendered on each tick. This object publishes only on actual user edits, so the rows that
/// render marks observe THIS instead. HadithStore forwards its old accessor API here, which keeps
/// call sites unchanged - but note the forwards do NOT publish: any view that RENDERS this state
/// must observe `HadithUserData.shared` itself.
@MainActor
final class HadithUserData: ObservableObject {
    static let shared = HadithUserData()

    private static let favoritesKey = "hadithFavoriteBooks"
    private static let chapterFavoritesKey = "hadithFavoriteChapters"
    private static let bookmarksKey = "hadithBookmarks"

    private init() {
        favoriteSlugs = Set(UserDefaults.standard.stringArray(forKey: Self.favoritesKey) ?? [])
        favoriteChapterKeys = Set(UserDefaults.standard.stringArray(forKey: Self.chapterFavoritesKey) ?? [])
        if let data = UserDefaults.standard.data(forKey: Self.bookmarksKey),
           let decoded = UserDataRescue.decodeList(HadithBookmark.self, from: data, key: Self.bookmarksKey) {
            bookmarks = decoded
            // didSet does not fire inside init - seed the lookup index and the ordered list by hand.
            bookmarksByKey = Dictionary(
                decoded.map { ("\($0.slug)|\($0.idInBook)", $0) },
                uniquingKeysWith: { first, _ in first }
            )
            bookmarksInCollectionOrder = Self.inCollectionOrder(decoded)
        }
        storageObserver = StoredContentObserver(reload: { HadithUserData.shared.reloadFromStorage() })
    }

    private var storageObserver: StoredContentObserver?

    /// The marks on disk changed underneath this object (a restore, an erase). Every write here is
    /// eager, so nothing is pending; but each one writes the WHOLE set, so a stale copy kept past a
    /// restore would overwrite it with the next star tapped. `bookmarks`' didSet rebuilds the index.
    private func reloadFromStorage() {
        let defaults = UserDefaults.standard
        favoriteSlugs = Set(defaults.stringArray(forKey: Self.favoritesKey) ?? [])
        favoriteChapterKeys = Set(defaults.stringArray(forKey: Self.chapterFavoritesKey) ?? [])
        bookmarks = defaults.data(forKey: Self.bookmarksKey)
            .flatMap { UserDataRescue.decodeList(HadithBookmark.self, from: $0, key: Self.bookmarksKey) } ?? []
    }

    /// Favorited book slugs, pinned to the top of the catalog. Persisted in UserDefaults.
    @Published private(set) var favoriteSlugs: Set<String> = []

    /// Favorited chapters, keyed "slug|chapterId" - the chapter rows' counterpart to book favorites.
    @Published private(set) var favoriteChapterKeys: Set<String> = []

    /// Bookmarked individual hadiths, newest first. Each carries enough text to render its row without
    /// loading the (large) book it came from. Persisted in UserDefaults.
    @Published private(set) var bookmarks: [HadithBookmark] = [] {
        didSet {
            bookmarksByKey = Dictionary(
                bookmarks.map { ("\($0.slug)|\($0.idInBook)", $0) },
                uniquingKeysWith: { first, _ in first }
            )
            bookmarksInCollectionOrder = Self.inCollectionOrder(bookmarks)
        }
    }

    /// The bookmarks as the Hadith tab lists them: book by book in the shelf's order, each book's in
    /// its own order, the way the Quran tab lists its bookmarks in mushaf order (2026-12-13; the tab
    /// listed them newest first until then). Kept beside `bookmarks`, so no view body sorts.
    private(set) var bookmarksInCollectionOrder: [HadithBookmark] = []

    private static func inCollectionOrder(_ bookmarks: [HadithBookmark]) -> [HadithBookmark] {
        let shelf = Dictionary(uniqueKeysWithValues: HadithCatalogBook.all.enumerated().map { ($1.slug, $0) })
        return bookmarks.sorted {
            let (left, right) = (shelf[$0.slug] ?? Int.max, shelf[$1.slug] ?? Int.max)
            return left != right ? left < right : $0.idInBook < $1.idInBook
        }
    }

    /// O(1) bookmark/note lookups. `isBookmarked`/`note` run per visible row per body pass (and 4x in
    /// the paged reader's header), so linear scans over `bookmarks` degraded with every saved
    /// bookmark. Rebuilt on the rare mutations instead.
    private var bookmarksByKey: [String: HadithBookmark] = [:]

    // MARK: Favorites

    func isFavorite(_ slug: String) -> Bool { favoriteSlugs.contains(slug) }

    func toggleFavorite(_ slug: String) {
        if favoriteSlugs.contains(slug) {
            favoriteSlugs.remove(slug)
        } else {
            favoriteSlugs.insert(slug)
        }
        UserDefaults.standard.set(Array(favoriteSlugs), forKey: Self.favoritesKey)
    }

    func isChapterFavorite(slug: String, chapterId: Int) -> Bool {
        favoriteChapterKeys.contains("\(slug)|\(chapterId)")
    }

    func toggleChapterFavorite(slug: String, chapterId: Int) {
        let key = "\(slug)|\(chapterId)"
        if favoriteChapterKeys.contains(key) {
            favoriteChapterKeys.remove(key)
        } else {
            favoriteChapterKeys.insert(key)
        }
        UserDefaults.standard.set(Array(favoriteChapterKeys), forKey: Self.chapterFavoritesKey)
    }

    // MARK: Bulk removal (Hadith Settings > Favorites and Bookmarks, the Quran editors' twin)

    /// Drops these favorite books, or every one with `nil`.
    func removeFavorites(_ slugs: Set<String>? = nil) {
        if let slugs { favoriteSlugs.subtract(slugs) } else { favoriteSlugs.removeAll() }
        UserDefaults.standard.set(Array(favoriteSlugs), forKey: Self.favoritesKey)
    }

    /// Drops these favorite chapters ("slug|chapterId"), or every one with `nil`.
    func removeChapterFavorites(_ keys: Set<String>? = nil) {
        if let keys { favoriteChapterKeys.subtract(keys) } else { favoriteChapterKeys.removeAll() }
        UserDefaults.standard.set(Array(favoriteChapterKeys), forKey: Self.chapterFavoritesKey)
    }

    /// Drops these bookmarks ("slug|idInBook"), their notes and highlights with them, or every one
    /// with `nil`.
    func removeBookmarks(_ keys: Set<String>? = nil) {
        if let keys {
            bookmarks.removeAll { keys.contains("\($0.slug)|\($0.idInBook)") }
        } else {
            bookmarks.removeAll()
        }
        persistBookmarks()
    }

    // MARK: Bookmarks

    func isBookmarked(slug: String, idInBook: Int) -> Bool {
        bookmarksByKey["\(slug)|\(idInBook)"] != nil
    }

    func toggleBookmark(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        if let index = bookmarks.firstIndex(where: { $0.slug == book.slug && $0.idInBook == hadith.idInBook }) {
            bookmarks.remove(at: index)
        } else {
            bookmarks.insert(Self.bookmark(of: hadith, in: book), at: 0)
        }
        persistBookmarks()
    }

    private static func bookmark(of hadith: HadithBookData.Hadith, in book: HadithCatalogBook) -> HadithBookmark {
        let preview = hadith.english.text.isEmpty ? hadith.arabic : hadith.english.text
        return HadithBookmark(
            slug: book.slug,
            idInBook: hadith.idInBook,
            reference: "\(book.englishTitle) \(hadith.displayNumber)",
            preview: String(preview.prefix(140)),
            chapterId: hadith.chapterId,
            arabicPreview: String(hadith.arabic.prefix(120)),
            englishPreview: String(hadith.english.text.prefix(140)),
            citation: hadith.citation,
            createdAt: Date()
        )
    }

    // MARK: Many at once (a chapter's select mode)

    // One change to the list and one save, however many are picked. A hadith at a time rebuilt the
    // lookup, sorted the whole list and wrote every bookmark once for each, so Select All in a big
    // chapter, then Bookmark or Highlight, held the screen still for seconds (2026-12-25).

    /// Bookmarks each of `hadiths` that is not one yet, the last picked on top, as one tap at a time leaves them.
    func mark(_ hadiths: [HadithBookData.Hadith], in book: HadithCatalogBook) {
        change(hadiths, in: book, adding: true) { _ in }
    }

    /// `setNote(book:hadith:note:)` for each of them: the same note on every one.
    func setNote(_ note: String, on hadiths: [HadithBookData.Hadith], in book: HadithCatalogBook) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        change(hadiths, in: book, adding: true) { $0.note = trimmed.isEmpty ? nil : trimmed }
    }

    /// `setHighlight(book:hadith:color:)` for each of them: no color leaves a hadith with no bookmark as it is.
    func setHighlight(_ color: AyahHighlightColor?, on hadiths: [HadithBookData.Hadith], in book: HadithCatalogBook) {
        change(hadiths, in: book, adding: color != nil) { $0.highlight = color }
    }

    private func change(_ hadiths: [HadithBookData.Hadith], in book: HadithCatalogBook, adding: Bool,
                        _ edit: (inout HadithBookmark) -> Void) {
        let picked = Set(hadiths.map(\.idInBook))
        var changed = bookmarks
        for index in changed.indices where changed[index].slug == book.slug && picked.contains(changed[index].idInBook) {
            edit(&changed[index])
        }
        if adding {
            var added: [HadithBookmark] = []
            for hadith in hadiths where !isBookmarked(slug: book.slug, idInBook: hadith.idInBook) {
                var new = Self.bookmark(of: hadith, in: book)
                edit(&new)
                added.append(new)
            }
            changed.insert(contentsOf: added.reversed(), at: 0)
        }
        guard changed != bookmarks else { return }
        bookmarks = changed
        persistBookmarks()
    }

    // MARK: Notes (the bookmarked-ayah rule: a note lives on a bookmark)

    func note(slug: String, idInBook: Int) -> String? {
        let note = bookmarksByKey["\(slug)|\(idInBook)"]?.note
        return (note?.isEmpty ?? true) ? nil : note
    }

    /// Attach/replace the note on this hadith's bookmark - bookmarking it first when needed, exactly like
    /// notes on ayahs. An empty note clears it (the bookmark itself stays).
    func setNote(book: HadithCatalogBook, hadith: HadithBookData.Hadith, note: String) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if bookmarks.firstIndex(where: { $0.slug == book.slug && $0.idInBook == hadith.idInBook }) == nil {
            toggleBookmark(book: book, hadith: hadith)
        }
        guard let index = bookmarks.firstIndex(where: { $0.slug == book.slug && $0.idInBook == hadith.idInBook }) else { return }
        bookmarks[index].note = trimmed.isEmpty ? nil : trimmed
        persistBookmarks()
    }

    func removeNote(slug: String, idInBook: Int) {
        guard let index = bookmarks.firstIndex(where: { $0.slug == slug && $0.idInBook == idInBook }) else { return }
        bookmarks[index].note = nil
        persistBookmarks()
    }

    /// A deleted note put back (its Undo). Not over a note written since, and not onto a hadith whose
    /// bookmark has gone since.
    func restoreNote(_ note: String, slug: String, idInBook: Int) {
        guard let index = bookmarks.firstIndex(where: { $0.slug == slug && $0.idInBook == idInBook }),
              (bookmarks[index].note ?? "").isEmpty else { return }
        bookmarks[index].note = note
        persistBookmarks()
    }

    // MARK: Highlights (the bookmarked-ayah rule: a highlight is a color ON a bookmark)

    func highlight(slug: String, idInBook: Int) -> AyahHighlightColor? {
        bookmarksByKey["\(slug)|\(idInBook)"]?.highlight
    }

    /// Sets (or with `nil`, clears) the highlight, `Settings.setBookmarkHighlight` for a hadith:
    /// a hadith that isn't bookmarked is bookmarked first, and clearing keeps the bookmark.
    func setHighlight(book: HadithCatalogBook, hadith: HadithBookData.Hadith, color: AyahHighlightColor?) {
        if !isBookmarked(slug: book.slug, idInBook: hadith.idInBook) {
            guard color != nil else { return }
            toggleBookmark(book: book, hadith: hadith)
        }
        setHighlight(slug: book.slug, idInBook: hadith.idInBook, color: color)
    }

    /// The same on a hadith already bookmarked (the bookmark rows, which hold no full hadith).
    func setHighlight(slug: String, idInBook: Int, color: AyahHighlightColor?) {
        guard let index = bookmarks.firstIndex(where: { $0.slug == slug && $0.idInBook == idInBook }),
              bookmarks[index].highlight != color else { return }
        bookmarks[index].highlight = color
        persistBookmarks()
    }

    private func persistBookmarks() {
        if let data = try? JSONEncoder().encode(bookmarks) {
            UserDefaults.standard.set(data, forKey: Self.bookmarksKey)
        }
        #if os(iOS)
        // The Chosen Hadith widget picks from the bookmarks, notes included.
        HadithWidgetFeed.refresh(.bookmarks)
        #endif
    }

    // MARK: One-shot citation refresh (driven by HadithStore's migration)

    /// Rewrite each bookmark's stored citation and frozen reference string in place, persisting once
    /// if anything changed. `resolve` returns nil to leave a bookmark untouched (its book failed to
    /// load, or its hadith no longer exists).
    func refreshCitations(_ resolve: (HadithBookmark) -> (citation: String?, reference: String)?) {
        // On a copy: each write to the list itself rebuilt the index and sorted every bookmark again (2026-12-26).
        var renewed = bookmarks
        for index in renewed.indices {
            let old = renewed[index]
            guard let update = resolve(old),
                  old.citation != update.citation || old.reference != update.reference else { continue }
            // `reference` is a let - rebuild the record, carrying every other field across.
            renewed[index] = HadithBookmark(
                slug: old.slug,
                idInBook: old.idInBook,
                reference: update.reference,
                preview: old.preview,
                chapterId: old.chapterId,
                arabicPreview: old.arabicPreview,
                englishPreview: old.englishPreview,
                note: old.note,
                citation: update.citation,
                createdAt: old.createdAt,
                highlightRaw: old.highlightRaw
            )
        }
        guard renewed != bookmarks else { return }
        bookmarks = renewed
        persistBookmarks()
    }

    /// Reads each bookmark's saved lines again (`HadithStore.refreshSavedTexts`), persisting once if any moved.
    func refreshTexts(_ text: (HadithBookmark) -> HadithSavedText?) {
        var renewed = bookmarks
        for index in renewed.indices {
            let old = renewed[index]
            guard let now = text(old) else { continue }
            renewed[index] = HadithBookmark(
                slug: old.slug,
                idInBook: old.idInBook,
                reference: old.reference,
                preview: now.english.isEmpty ? now.arabic : now.english,
                chapterId: old.chapterId,
                arabicPreview: now.arabic,
                englishPreview: now.english,
                note: old.note,
                citation: old.citation,
                createdAt: old.createdAt,
                highlightRaw: old.highlightRaw
            )
        }
        guard renewed != bookmarks else { return }
        bookmarks = renewed
        persistBookmarks()
    }
}

/// The first words of a hadith, as a saved row keeps them so it can be drawn without its book.
struct HadithSavedText: Equatable {
    let arabic: String
    let english: String

    init(arabic: String, english: String) {
        self.arabic = String(arabic.prefix(120))
        self.english = String(english.prefix(140))
    }
}

// MARK: - Store

/// The open books, over the packs bundled in the app: favorites, bookmarks, last read, and Hadith of
/// the Day. Every collection is present on the device from the moment the app is installed, so there
/// is no download state, no cache directory, and no "not available offline" anywhere in the tab.
@MainActor
final class HadithStore: ObservableObject {
    static let shared = HadithStore()

    private init() {
        #if os(iOS)
        // Everything the reader holds is rebuildable from the bundle in milliseconds: the decompressed
        // blocks, the per-book Hadith arrays, the pager's derived text. Under real pressure all of it
        // goes rather than letting jetsam make the decision.
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                HadithStore.shared.trimCachesForMemoryPressure()
            }
        }
        #endif
        storageObserver = StoredContentObserver(
            flush: { HadithStore.shared.viewedLog.flushSynchronously() },
            reload: { HadithStore.shared.reloadFromStorage() }
        )
    }

    private var storageObserver: StoredContentObserver?

    /// The reading positions, the History log, the daily-hadith history and the recorded book
    /// shapes all load once; after a restore or an erase each is read again. `loadLastRead()`
    /// returns early on a non-empty table, so the table is emptied first.
    private func reloadFromStorage() {
        Self.dailyHistoryCache = nil
        recordedCounts = (UserDefaults.standard.dictionary(forKey: "hadithBookCounts") as? [String: [Int]]) ?? [:]
        viewedLog.reloadFromStorage()
        lastReadByBook = [:]
        loadLastRead()
        UserDefaults.standard.removeObject(forKey: Self.savedTextsKey)
        UserDefaults.standard.removeObject(forKey: Self.citationsKey)
        #if os(iOS)
        // The widgets' cards were made from what was here before: Last Read Hadith and Chosen
        // Hadith went on showing the replaced place and bookmarks, or erased ones, until the
        // reader next moved in a book (2026-12-25). Written a moment from now, once the bookmarks
        // have reloaded too.
        HadithWidgetFeed.refresh(.all)
        #endif
    }

    /// Drops every decompressed block and all but the most recently opened books. The packs themselves
    /// stay mapped - a memory map is not resident memory, and dropping it would only cost a re-open.
    func trimCachesForMemoryPressure() {
        // The book screen's per-book chapter statistics are rebuilt in one pass over the chapter table.
        HadithBookView.clearDerivedCaches()
        HadithBlockCache.shared.purge()
        let keep = 2
        guard openOrder.count > keep else { return }
        let dropped = Array(openOrder.prefix(openOrder.count - keep))
        openOrder.removeFirst(dropped.count)
        for slug in dropped { books.removeValue(forKey: slug) }
    }

    /// Packs, mapped once and kept for the life of the app - each is a file mapping plus its id table.
    /// The shelf's tables are ~9-10 MB resident all told (50,884 `Hadith` records plus the pack
    /// rows and citation maps), opened off the main actor by the post-reveal sweep.
    private var packs: [String: HadithPack] = [:]

    /// The `HadithBookData` built over each open pack (its chapter list and per-hadith records), and
    /// the order they were opened in, newest last, for the memory-pressure trim.
    private var books: [String: HadithBookData] = [:]
    private var openOrder: [String] = []

    // MARK: User collections (forwarded to HadithUserData)

    // Favorites/bookmarks/notes live in `HadithUserData` - their own publisher, so download/prewarm
    // ticks here no longer re-render every mark-showing row. These forwards keep the store's old API
    // for call sites; they read live data but do NOT publish - a view that RENDERS this state must
    // observe `HadithUserData.shared` itself.

    var bookmarks: [HadithBookmark] { HadithUserData.shared.bookmarks }

    func isFavorite(_ slug: String) -> Bool { HadithUserData.shared.isFavorite(slug) }

    func toggleFavorite(_ slug: String) { HadithUserData.shared.toggleFavorite(slug) }

    func isChapterFavorite(slug: String, chapterId: Int) -> Bool {
        HadithUserData.shared.isChapterFavorite(slug: slug, chapterId: chapterId)
    }

    func toggleChapterFavorite(slug: String, chapterId: Int) {
        HadithUserData.shared.toggleChapterFavorite(slug: slug, chapterId: chapterId)
    }

    func isBookmarked(slug: String, idInBook: Int) -> Bool {
        HadithUserData.shared.isBookmarked(slug: slug, idInBook: idInBook)
    }

    func toggleBookmark(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        HadithUserData.shared.toggleBookmark(book: book, hadith: hadith)
    }

    func note(slug: String, idInBook: Int) -> String? {
        HadithUserData.shared.note(slug: slug, idInBook: idInBook)
    }

    func setNote(book: HadithCatalogBook, hadith: HadithBookData.Hadith, note: String) {
        HadithUserData.shared.setNote(book: book, hadith: hadith, note: note)
    }

    func removeNote(slug: String, idInBook: Int) {
        HadithUserData.shared.removeNote(slug: slug, idInBook: idInBook)
    }

    // MARK: Book shape (chapter / hadith counts)

    /// Live counts recorded whenever a book decodes, persisted so the catalog rows show a book's real
    /// shape across launches. The static catalog table seeds books never opened on this device.
    @Published private(set) var recordedCounts: [String: [Int]] = {
        (UserDefaults.standard.dictionary(forKey: "hadithBookCounts") as? [String: [Int]]) ?? [:]
    }()

    func recordCounts(slug: String, chapters: Int, hadiths: Int) {
        recordCounts([slug: [chapters, hadiths]])
    }

    /// Several books' shapes in ONE publish - the shelf sweep records all 17 together instead of
    /// re-rendering the catalog once per book.
    func recordCounts(_ updates: [String: [Int]]) {
        var merged = recordedCounts
        for (slug, value) in updates where merged[slug] != value { merged[slug] = value }
        guard merged != recordedCounts else { return }
        recordedCounts = merged
        UserDefaults.standard.set(merged, forKey: "hadithBookCounts")
    }

    /// The book's shape for display: from the open book when it is open, else from the counts
    /// recorded the last time it was. NEVER opens a book - this is read from catalog row bodies,
    /// and on a first launch under Low Power Mode the old body-path open used to map and parse all
    /// 17 packs synchronously before the sweep reached them (performance plan, Phase 7 step 6). A
    /// never-opened book shows no chips until the post-reveal sweep records it, one publish for all.
    func counts(for book: HadithCatalogBook) -> (chapters: Int, hadiths: Int)? {
        if let open = books[book.slug] {
            return (open.chapters.count, open.hadiths.count)
        }
        if let known = recordedCounts[book.slug], known.count == 2 {
            return (known[0], known[1])
        }
        return nil
    }

    // MARK: Last read

    /// Per-BOOK last-read hadiths, persisted: every book remembers its own spot (shown at the top of
    /// its screen), and the tab-level "Last Read" is simply the LATEST across all of them - the Quran's
    /// Last Read Ayah counterpart, per book.
    @Published private(set) var lastReadByBook: [String: HadithLastRead] = [:]

    private static let lastReadKey = "hadithLastRead"              // pre-4.7 single global entry (migrated)
    private static let lastReadByBookKey = "hadithLastReadByBook"

    /// The tab's Last Read: the most recent spot across every book.
    var lastRead: HadithLastRead? {
        lastReadByBook.values.max(by: { $0.timestamp < $1.timestamp })
    }

    /// The book's own remembered spot.
    func lastRead(for slug: String) -> HadithLastRead? {
        lastReadByBook[slug]
    }

    func loadLastRead() {
        viewedLog.loadIfNeeded()
        guard lastReadByBook.isEmpty else { return }
        if let data = UserDefaults.standard.data(forKey: Self.lastReadByBookKey),
           let decoded = UserDataRescue.decode([String: HadithLastRead].self, from: data, key: Self.lastReadByBookKey),
           !decoded.isEmpty {
            // Only something is assigned. With the one Last Read removed the stored table is an empty
            // one, assigning it published all the same, and the profile tiles (which ask for this load
            // whenever the table is empty) redrew, asked again and published again, for as long as the
            // Settings tab stood open (2026-12-26).
            lastReadByBook = decoded
        }
        // Migrate the old single global entry into its book's slot (once - it then lives in the dict).
        if let data = UserDefaults.standard.data(forKey: Self.lastReadKey),
           let legacy = try? JSONDecoder().decode(HadithLastRead.self, from: data) {
            if lastReadByBook[legacy.slug] == nil {
                lastReadByBook[legacy.slug] = legacy
                persistLastRead()
            }
            UserDefaults.standard.removeObject(forKey: Self.lastReadKey)
        }
    }

    // MARK: Viewed log (the History screen)

    struct ViewedEntry: Codable, Identifiable, Equatable {
        let slug: String
        let idInBook: Int
        let reference: String
        let arabicPreview: String
        let englishPreview: String
        let viewedAt: Date
        var chapterId: Int? = nil

        var id: String { "\(slug)-\(idInBook)-\(viewedAt.timeIntervalSince1970)" }
    }

    /// Every hadith opened, newest first, capped: its own observable object, so an open never
    /// publishes the store (the tab root, the book screen and every row helper observe it, and a
    /// publish mid-transition was the pop hazard Phase 7 of the Performance Guide closed) and its
    /// defaults write is debounced off the main thread. The History screen observes this.
    final class ViewedLog: ObservableObject {
        static let key = "hadithViewedLog"
        static let cap = 200

        @Published private(set) var entries: [ViewedEntry] = []
        private var didLoad = false
        private var saveWork: DispatchWorkItem?
        /// The debounce timer for `scheduleSave`, and nothing else. It does NOT carry the defaults
        /// write: unlike `ActivityLog.ioQueue`, which writes files, a write here would post
        /// `didChangeNotification` from a background queue, and the main thread used to wait for
        /// this queue to drain. That pair deadlocked and got the app killed on Mac
        /// (2026-10-05, iPhone-2026-10-05-004500.ips). `writeNow` is the only writer and is
        /// main-actor isolated; keep it that way.
        private static let ioQueue = DispatchQueue(label: "HadithViewedLog.io", qos: .utility)

        init() {
            ObjectPublishCounter.attach(self, label: "HadithViewedLog")
        }

        /// Decodes the stored log on first use (main thread; it publishes).
        func loadIfNeeded() {
            guard !didLoad else { return }
            didLoad = true
            if let data = UserDefaults.standard.data(forKey: Self.key),
               let decoded = UserDataRescue.decodeList(ViewedEntry.self, from: data, key: Self.key) {
                entries = decoded
            }
        }

        /// False when this is the visit already on top of the log, which adds nothing.
        @discardableResult
        func record(_ entry: ViewedEntry) -> Bool {
            loadIfNeeded()
            // The same hadith re-opened within the hour is one visit, not two.
            if let last = entries.first, last.slug == entry.slug, last.idInBook == entry.idInBook,
               entry.viewedAt.timeIntervalSince(last.viewedAt) < 3_600 { return false }
            entries.insert(entry, at: 0)
            if entries.count > Self.cap { entries.removeLast(entries.count - Self.cap) }
            scheduleSave()
            return true
        }

        /// Reads each entry's saved lines again (`HadithStore.refreshSavedTexts`).
        func refreshTexts(_ text: (ViewedEntry) -> HadithSavedText?) {
            loadIfNeeded()
            let renewed = entries.map { old -> ViewedEntry in
                guard let now = text(old) else { return old }
                return ViewedEntry(slug: old.slug, idInBook: old.idInBook, reference: old.reference, arabicPreview: now.arabic,
                                   englishPreview: now.english, viewedAt: old.viewedAt, chapterId: old.chapterId)
            }
            guard renewed != entries else { return }
            entries = renewed
            scheduleSave()
        }

        /// Debounced by a second. The timer runs on `ioQueue`; the write itself does not.
        ///
        /// `UserDefaults.set` posts `didChangeNotification`, so a defaults write left on `ioQueue`
        /// is a notification post left on `ioQueue`, and `flushSynchronously`/`reloadFromStorage`
        /// both call `ioQueue.sync {}` from the main thread, which is how this froze and then got
        /// the app killed on Mac (2026-10-05, iPhone-2026-10-05-004500.ips). Cancelling `saveWork`
        /// is not enough on its own: a work item already RUNNING cannot be cancelled, so the write
        /// can be mid-flight exactly when the guard calls `sync`.
        ///
        /// So the work item only schedules; `writeNow` runs on main, where the post it triggers is
        /// already on the thread everything else waits for and so can block nothing. Ordering is
        /// kept because the guards cancel this item AND write the current `entries` themselves: a
        /// hop that slips through writes `entries`, not a captured snapshot, so the bytes are the
        /// same ones and a late arrival cannot resurrect an older log.
        private func scheduleSave() {
            saveWork?.cancel()
            let work = DispatchWorkItem {
                DispatchQueue.main.async { HadithStore.shared.viewedLog.writeNow() }
            }
            saveWork = work
            Self.ioQueue.asyncAfter(deadline: .now() + 1, execute: work)
        }

        /// Encodes and stores the log as it is RIGHT NOW. The ONE place this log's defaults write
        /// happens, and it is main-actor isolated like the rest of the store, so the
        /// `didChangeNotification` it posts always goes out on the main thread.
        func writeNow() {
            // Only a LOADED log may write. Before `loadIfNeeded` ran, `entries` is the empty default,
            // and a backgrounding in the first second of a launch (CloudSnapshot.capture ->
            // flushAllPendingWrites -> flushSynchronously) wrote that [] over the stored History, then
            // backed the emptied log up. Nothing of ours can be pending before a load: `record` loads first.
            guard didLoad else { return }
            guard let data = try? JSONEncoder().encode(entries) else { return }
            UserDefaults.standard.set(data, forKey: Self.key)
        }

        /// Writes now (the app is leaving the foreground).
        ///
        /// Through `writeNow`, i.e. on the main actor, like `flushSynchronously`, and for the same
        /// reason: nothing of this log's may write `UserDefaults` on `ioQueue`. `UserDefaults.set` posts
        /// `didChangeNotification`, so a write sitting on `ioQueue` is a notification post sitting
        /// on `ioQueue`, and anything that then does `ioQueue.sync {}` from the main thread is
        /// waiting on a post it could be asked to deliver. This one was the last such writer, and
        /// it was invisible to the guards: the work item went out with a bare `ioQueue.async` and
        /// was never stored in `saveWork`, so neither `flushSynchronously` nor `reloadFromStorage`
        /// could cancel it, and both call `ioQueue.sync {}`. Backgrounding runs exactly that pair
        /// in order (`AppLifecycle.hadithScenePhaseChanged` calls this, then `automaticSaveIfDue`
        /// reaches `flushSynchronously` through `CloudSnapshot.capture`).
        ///
        /// This is called from main at `scenePhase` change, where the encode is a few KB (the log
        /// is capped), so keeping it here costs nothing worth a queue hop.
        func flush() {
            guard saveWork != nil else { return }
            saveWork?.cancel()
            saveWork = nil
            writeNow()
        }

        /// `flush()`, and the log is in the defaults when it returns.
        ///
        /// The write happens HERE, on the caller's thread, instead of being handed to `ioQueue` and
        /// waited for. `UserDefaults.set` posts `didChangeNotification`, and any main-queue observer
        /// of it turns that post into a blocking hop to the main thread; doing the write on `ioQueue`
        /// and then sitting in `ioQueue.sync {}` meant the main thread waited for the queue while the
        /// queue waited for the main thread. That deadlock froze the app and got it killed on Mac
        /// (2026-10-05, iPhone-2026-10-05-004500.ips, via `CloudSnapshot.capture` ->
        /// `Settings.flushAllPendingWrites`). Writing on the caller keeps the notification on the
        /// caller's thread, where it cannot block anything this function is waiting for.
        ///
        /// There is deliberately NO `ioQueue.sync {}` drain here. It used to be the last line, on
        /// the grounds that cancelling `saveWork` left nothing of ours on the queue; that was not
        /// true, and the drain was itself the surviving half of the deadlock. `flush()` wrote
        /// through a bare `ioQueue.async` that was never stored in `saveWork` and so could not be
        /// cancelled, and backgrounding calls `flush()` and then this (AppLifecycle:180, then
        /// `automaticSaveIfDue` -> `CloudSnapshot.capture`), putting a defaults write on the queue
        /// a moment before main sat down to wait for it. Even with that writer gone, a `saveWork`
        /// item already RUNNING cannot be cancelled, so the drain could always wait on a post.
        /// Nothing on `ioQueue` touches the defaults any more (`scheduleSave` only schedules,
        /// `writeNow` is main-only), so there is nothing left to drain and no reason to block.
        func flushSynchronously() {
            saveWork?.cancel()
            saveWork = nil
            writeNow()
        }

        /// The stored log changed underneath this object: forget what was loaded and read it again.
        /// Only when it HAD been loaded; an untouched log loads the new bytes on first use as it is.
        ///
        /// No `ioQueue.sync {}` drain, for the reason spelled out on `flushSynchronously`: nothing
        /// on that queue writes the defaults any more, and the drain was a main-thread wait on a
        /// `didChangeNotification` post. Cancelling `saveWork` is what matters: it stops a pending
        /// debounce from writing the pre-restore log back over the restored bytes.
        func reloadFromStorage() {
            saveWork?.cancel()
            saveWork = nil
            guard didLoad else { return }
            didLoad = false
            entries = []
            loadIfNeeded()
        }
    }

    let viewedLog = ViewedLog()

    /// The log's rows, loaded on first read (main thread).
    var viewed: [ViewedEntry] {
        viewedLog.loadIfNeeded()
        return viewedLog.entries
    }

    private func recordViewed(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        let isNewVisit = viewedLog.record(ViewedEntry(slug: book.slug, idInBook: hadith.idInBook,
                                     reference: "\(book.englishTitle) \(hadith.displayNumber)",
                                     arabicPreview: String(hadith.arabic.prefix(120)),
                                     englishPreview: String(hadith.english.text.prefix(140)),
                                     viewedAt: Date(), chapterId: hadith.chapterId))
        // One visit, one count. The same hadith back on screen (a page pushed over it and closed,
        // the app left and reopened) is the visit the log already holds, and it added one to
        // "hadiths opened" in Your Stats every time (2026-12-25). The day's own log followed the
        // next day: "Hadiths opened" said 11 over a By Book chart that said 1. A visit that runs on
        // into a new day still makes that day an active one.
        let activity = ActivityLog.shared
        if isNewVisit || activity.count(.hadith, on: activity.todayKey) == 0 { activity.record(.hadith) }
        if isNewVisit { UsageLog.count(.hadithBook(book.slug)) }
    }

    func recordLastRead(book: HadithCatalogBook, hadith: HadithBookData.Hadith) {
        recordViewed(book: book, hadith: hadith)
        // Re-recording the position already held is a NO-OP, publish included. Opening "Last Read" (or
        // the auto-open landing on the remembered chapter) records the very hadith the store already
        // holds - and that publish re-rendered the screens hosting the programmatic navigation links
        // mid-push, whose reconciliation is what popped the just-opened chapter back to the chapter
        // list. Deliberate trade-off: the entry's timestamp is NOT refreshed on a same-spot re-read,
        // so the cross-book "latest" pick can lag until the reader actually moves to a new hadith.
        if let existing = lastReadByBook[book.slug],
           existing.idInBook == hadith.idInBook, existing.chapterId == hadith.chapterId {
            return
        }
        let entry = HadithLastRead(
            slug: book.slug,
            idInBook: hadith.idInBook,
            reference: "\(book.englishTitle) \(hadith.displayNumber)",
            arabicPreview: String(hadith.arabic.prefix(120)),
            englishPreview: String(hadith.english.text.prefix(140)),
            timestamp: Date(),
            chapterId: hadith.chapterId,
            place: cachedBook(book.slug)?.readingPlace(of: hadith)
        )
        lastReadByBook[book.slug] = entry
        persistLastRead()
        #if os(iOS)
        HadithWidgetFeed.refresh(.lastRead)
        #endif
    }

    /// How far into its book a place last read is, for the Continue Reading bar: the stored count,
    /// or the open book's. An entry from an older build, with its book closed, has only `idInBook`:
    /// good outside an introduction (a few hadiths short at most), and nothing to go by inside one,
    /// where the pack's order and the book's part ways, so no bar is drawn there until the place moves.
    func readingPlace(of lastRead: HadithLastRead) -> Int? {
        if let place = lastRead.place { return place }
        if let data = cachedBook(lastRead.slug), let hadith = data.hadith(numbered: lastRead.idInBook) {
            return data.readingPlace(of: hadith)
        }
        return lastRead.chapterId == 0 ? nil : lastRead.idInBook
    }

    /// Forgets where one book was left; the tab's Last Read is then the book before it.
    func forgetLastRead(slug: String) {
        lastReadByBook[slug] = nil
        persistLastRead()
        #if os(iOS)
        HadithWidgetFeed.refresh(.lastRead)
        #endif
    }

    private func persistLastRead() {
        if let data = try? JSONEncoder().encode(lastReadByBook) {
            UserDefaults.standard.set(data, forKey: Self.lastReadByBookKey)
        }
    }

    // MARK: Prewarm (instant book opens)

    private var didPrewarmBooks = false

    /// Open EVERY collection at launch - most recent last-reads first, then favorites, then the rest
    /// of the shelf - so opening any of them is instant. This used to mean decoding 75 MB of JSON and
    /// holding the whole library's text in memory; over the packs it is a memory map and an id table
    /// per book, about 20 ms and a megabyte for all 17, with none of their text touched.
    func prewarmBooks() {
        guard !didPrewarmBooks else { return }
        didPrewarmBooks = true
        loadLastRead()
        Self.purgeLegacyDownloadCache()

        var ordered: [String] = lastReadByBook.values
            .sorted { $0.timestamp > $1.timestamp }
            .map(\.slug)
        ordered += HadithUserData.shared.favoriteSlugs.sorted()
        ordered += HadithCatalogBook.all.map(\.slug)

        var seen = Set<String>()
        let targets = ordered
            .compactMap { HadithCatalogBook.bySlug[$0] }
            .filter { seen.insert($0.slug).inserted }
        guard !targets.isEmpty else { return }

        Self.purgeLegacyBookCorpora()

        Task {
            // Never under the launch cover, whoever calls: the sweep's main-actor slices are the
            // launch window's worst competitor.
            await AppReveal.waitUntilRevealed()
            var counts: [String: [Int]] = [:]
            for book in targets where self.books[book.slug] == nil {
                guard let data = await self.openOffMain(book, priority: .utility) else { continue }
                counts[book.slug] = [data.chapters.count, data.hadiths.count]
                // Old / throttled devices get air between books so the background parse never
                // saturates the one or two cores the user's taps are sharing.
                if AppPerformance.shouldAvoidBroadPrewarm {
                    try? await Task.sleep(nanoseconds: 30_000_000)
                }
            }
            // One publish for the whole shelf: the catalog rows re-render once, not seventeen times.
            self.recordCounts(counts)
            // The whole shelf has been offered a chance to open - now the saved records' frozen
            // reference strings can be refreshed to the standard citations, once.
            self.refreshCitationReferences()
            await self.refreshSavedTexts()
            // The tab root's Last Read card opens straight into its chapter: have that text decoded.
            self.prewarmLastReadText()
            // Each grader's verdicts, read out of the packs once for the counts and lists of grades.
            if !AppPerformance.shouldAvoidBroadPrewarm {
                Task.detached(priority: .utility) { HadithGraderTable.shared.prewarm() }
            }
        }
    }

    /// Decode the text the Last Read card opens on (a block, two at a seam) off the main thread, so
    /// its chapter opens with its rows. `HadithBookView` does the same for a book's chapters.
    private func prewarmLastReadText() {
        guard let lastRead else { return }
        // And what its rows read beside their text: that chapter opens with no book screen before it.
        // Not on a weak or power-saving phone, which may never open it: its first row inflates them.
        // Once the Hadith tab has been opened, like every other load only one tab uses (`TabVisits`,
        // 2026-12-26): the chains and the narrators' names are 4.7 MB, and they were inflated a few
        // seconds into every launch, for someone who came for a prayer time too. The card cannot be
        // tapped before its tab is on the screen, and the iPad's column asks for itself.
        if !AppPerformance.shouldAvoidBroadPrewarm {
            let slug = lastRead.slug
            Task { @MainActor in
                await TabVisits.waitForVisit(to: [.hadith])
                Self.prewarmRowPacks(slug: slug)
            }
        }
        guard let data = books[lastRead.slug],
              let hadith = data.hadiths.first(where: { $0.idInBook == lastRead.idInBook }),
              let chapter = data.chapter(of: hadith) else { return }
        let landing = data.landingRows(of: chapter, at: hadith)
        Task.detached(priority: .utility) { data.prewarmLandingText([landing]) }
    }

    /// One book's per-row packs, inflated off the main thread before a row of it is drawn: its chains
    /// with the narrators' names (HadithChains.swift), its similar narrations (SimilarHadiths.swift),
    /// its links to the explanations (HadithExplanations.swift) and the counts each row says under its
    /// reference (HadithIsnadTrees.swift). A row reads all four in its body, and the first row to ask
    /// inflates the block where it stands, on the main thread.
    ///
    /// The book screen asks as it appears. So must every road into a chapter that passes no book
    /// screen: the Hadith tab's Last Read card (`prewarmLastReadText`) and the iPad's and the Mac's
    /// right-hand column, which opens on the last-read chapter by itself
    /// (`HadithColumnSelection.openLastReadIfIdle`). Measured 2026-12-13 on that column's first open
    /// (Sahih Muslim, a CPU sample of the main thread): 66 of its 1,007 busy samples were these four
    /// packs being inflated under `HadithRow.body`, 43 of them the narrators' names alone. A list
    /// across books (search, bookmarks) still inflates a book as its first row arrives.
    nonisolated static func prewarmRowPacks(slug: String) {
        HadithChainStore.shared.prewarm(slug: slug)
        SimilarHadithsStore.shared.prewarm(slug: slug)
        HadithExplanationStore.shared.prewarm(slug: slug)
        HadithIsnadTreeStore.shared.prewarm(slug: slug)
    }

    /// Delete the per-book AI corpora (`hadith-<slug>-*.vec3`, ~10 MB each, up to 17 of them) that
    /// earlier builds wrote to Caches. Book and chapter AI search query the one all-books corpus now
    /// (performance plan, Phase 7 step 3); those files would never be read again. Once, off-main.
    private static func purgeLegacyBookCorpora() {
        let flag = "hadithBookCorporaPurged1"
        guard !UserDefaults.standard.bool(forKey: flag) else { return }
        Task.detached(priority: .background) {
            guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
            let directory = caches.appendingPathComponent("SemanticVectors", isDirectory: true)
            let allBooksPrefix = "\(HadithSemanticCorpus.id)-"
            if let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
                for file in files where file.pathExtension == "vec3" {
                    let name = file.lastPathComponent
                    guard name.hasPrefix("hadith-"), !name.hasPrefix(allBooksPrefix) else { continue }
                    try? FileManager.default.removeItem(at: file)
                }
            }
            await MainActor.run { UserDefaults.standard.set(true, forKey: flag) }
        }
    }

    /// One-shot refresh of every frozen reference string saved before citations existed: bookmarks
    /// (their badge number and "Sahih Muslim 8a" reference line), each book's last-read record, and
    /// the Hadith of the Day history. The flag is set only once every book the saved data references
    /// actually loaded, so a failed load retries on the next launch. The records' idInBook KEYS are
    /// untouched - only the display strings move to the standard numbering.
    private func refreshCitationReferences() {
        // 2 (2026-10-05): an uncited row of a book that cites the rest is named "C:N" now (H4).
        let flag = Self.citationsKey
        guard !UserDefaults.standard.bool(forKey: flag) else { return }
        var allBooksLoaded = true

        // A saved record back to its live hadith. An unknown slug or vanished hadith has nothing to
        // rewrite (and never will, so it doesn't block the flag) - only a book that failed to OPEN does.
        func resolve(slug: String, idInBook: Int) -> (book: HadithCatalogBook, hadith: HadithBookData.Hadith)? {
            guard let book = HadithCatalogBook.bySlug[slug] else { return nil }
            guard let data = self.book(book) else {
                allBooksLoaded = false
                return nil
            }
            guard let hadith = data.hadiths.first(where: { $0.idInBook == idInBook }) else { return nil }
            return (book, hadith)
        }

        // Bookmarks, through the user-data object's own save path.
        HadithUserData.shared.refreshCitations { bookmark in
            guard let (book, hadith) = resolve(slug: bookmark.slug, idInBook: bookmark.idInBook) else { return nil }
            return (hadith.citation, "\(book.englishTitle) \(hadith.displayNumber)")
        }

        // Each book's last-read record (its fields are lets - rebuild, keeping the timestamp).
        var lastReadChanged = false
        for (slug, entry) in lastReadByBook {
            guard let (book, hadith) = resolve(slug: slug, idInBook: entry.idInBook) else { continue }
            let reference = "\(book.englishTitle) \(hadith.displayNumber)"
            guard entry.reference != reference else { continue }
            lastReadByBook[slug] = HadithLastRead(
                slug: entry.slug,
                idInBook: entry.idInBook,
                reference: reference,
                arabicPreview: entry.arabicPreview,
                englishPreview: entry.englishPreview,
                timestamp: entry.timestamp,
                chapterId: entry.chapterId,
                place: entry.place
            )
            lastReadChanged = true
        }
        if lastReadChanged { persistLastRead() }

        // The Hadith of the Day history rows ("dayKey|slug|idInBook" keys stay exactly as they are).
        var history = Self.loadDailyHistory()
        var historyChanged = false
        for index in history.indices {
            let entry = history[index]
            guard let (book, hadith) = resolve(slug: entry.slug, idInBook: entry.idInBook) else { continue }
            let reference = "\(book.englishTitle) \(hadith.displayNumber)"
            guard entry.reference != reference else { continue }
            history[index] = DailyHadithEntry(
                dayKey: entry.dayKey,
                slug: entry.slug,
                idInBook: entry.idInBook,
                reference: reference,
                arabicPreview: entry.arabicPreview,
                englishPreview: entry.englishPreview,
                date: entry.date
            )
            historyChanged = true
        }
        if historyChanged { Self.saveDailyHistory(history) }

        if allBooksLoaded { UserDefaults.standard.set(true, forKey: flag) }
    }

    private static let savedTextsKey = "hadithSavedTexts3"
    private static let citationsKey = "hadithCitationRefresh2"

    /// One-shot refresh of the saved copies of the hadiths' text. A bookmark, each book's last read, History and the
    /// past Hadiths of the Day keep a hadith's first words as they were when it was saved, so a release that rewrites
    /// the books' own text leaves them in the old spelling (1: the marks of 2026-12-25, "Tawus" to "Ṭāwūs", and the
    /// vowels before them; 2: one spelling of each name, "Abū Huraira" to "Abū Hurayrah"; 3: typing slips corrected,
    /// "GlorioUS" to "Glorious"). They are read again from the books, off the main thread; what the books do not hold
    /// any more stays as it was saved. Asked again after a restore, whose copies can be older than this build.
    func refreshSavedTexts() async {
        guard !UserDefaults.standard.bool(forKey: Self.savedTextsKey) else { return }
        loadLastRead()
        var wanted: [String: Set<Int>] = [:]
        for mark in HadithUserData.shared.bookmarks { wanted[mark.slug, default: []].insert(mark.idInBook) }
        for (slug, entry) in lastReadByBook { wanted[slug, default: []].insert(entry.idInBook) }
        for entry in viewed { wanted[entry.slug, default: []].insert(entry.idInBook) }
        for entry in Self.loadDailyHistory() { wanted[entry.slug, default: []].insert(entry.idInBook) }

        var texts: [String: [Int: HadithSavedText]] = [:], allBooksLoaded = true
        for (slug, numbers) in wanted {
            guard let book = HadithCatalogBook.bySlug[slug] else { continue }
            guard let data = await openOffMain(book, priority: .utility) else {
                allBooksLoaded = false
                continue
            }
            texts[slug] = await Task.detached(priority: .utility) {
                let hadiths = numbers.compactMap { data.hadith(numbered: $0) }
                let read = HadithBookData.Hadith.textsReadOnce(hadiths)
                var found: [Int: HadithSavedText] = [:]
                for hadith in hadiths {
                    if let text = read[hadith.row] { found[hadith.idInBook] = HadithSavedText(arabic: text.arabic, english: text.text) }
                }
                return found
            }.value
        }

        // Everything is read from here as it stands NOW: a bookmark made while the books were being read is kept.
        HadithUserData.shared.refreshTexts { texts[$0.slug]?[$0.idInBook] }
        viewedLog.refreshTexts { texts[$0.slug]?[$0.idInBook] }

        let spots = lastReadByBook.mapValues { old -> HadithLastRead in
            guard let now = texts[old.slug]?[old.idInBook] else { return old }
            return HadithLastRead(slug: old.slug, idInBook: old.idInBook, reference: old.reference, arabicPreview: now.arabic,
                                  englishPreview: now.english, timestamp: old.timestamp, chapterId: old.chapterId,
                                  place: old.place)
        }
        if spots != lastReadByBook {
            lastReadByBook = spots
            persistLastRead()
        }

        let past = Self.loadDailyHistory()
        let days = past.map { old -> DailyHadithEntry in
            guard let now = texts[old.slug]?[old.idInBook] else { return old }
            return DailyHadithEntry(dayKey: old.dayKey, slug: old.slug, idInBook: old.idInBook, reference: old.reference,
                                    arabicPreview: now.arabic, englishPreview: now.english, date: old.date)
        }
        if days != past { Self.saveDailyHistory(days) }
        // Today's card took its two lines from that history.
        if let daily, let now = texts[daily.book.slug]?[daily.hadith.idInBook],
           now != HadithSavedText(arabic: daily.arabicPreview, english: daily.englishPreview) {
            self.daily = DailyPick(book: daily.book, hadith: daily.hadith, arabicPreview: now.arabic, englishPreview: now.english)
        }

        if allBooksLoaded { UserDefaults.standard.set(true, forKey: Self.savedTextsKey) }
        #if os(iOS)
        HadithWidgetFeed.refresh(.all)
        #endif
    }

    /// Delete the pre-4.7 download cache, once. Before the books shipped inside the app they were
    /// fetched to `Application Support/HadithCache`, and a reader who had downloaded the shelf is
    /// carrying up to 75 MB there that nothing will ever read again - and with the Downloads screen
    /// gone, no way to find it. Runs off-main at launch, and only until it succeeds.
    private static func purgeLegacyDownloadCache() {
        let flag = "hadithLegacyCachePurged"
        guard !UserDefaults.standard.bool(forKey: flag) else { return }
        Task.detached(priority: .background) {
            guard let base = try? FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false
            ) else { return }
            let directory = base.appendingPathComponent("HadithCache", isDirectory: true)
            if FileManager.default.fileExists(atPath: directory.path) {
                try? FileManager.default.removeItem(at: directory)
            }
            await MainActor.run { UserDefaults.standard.set(true, forKey: flag) }
        }
    }

    // MARK: Books

    /// The book, opened over its bundled pack. Synchronous and cheap by construction - the pack is
    /// mapped, not read, and none of its text is decompressed until a view asks for a hadith - so
    /// callers no longer need a loading state at all.
    @discardableResult
    func book(_ book: HadithCatalogBook) -> HadithBookData? {
        if let open = books[book.slug] {
            if let index = openOrder.firstIndex(of: book.slug) {
                openOrder.remove(at: index)
                openOrder.append(book.slug)
            }
            return open
        }
        #if DEBUG
        let started = RenderCounter.enabled ? CFAbsoluteTimeGetCurrent() : 0
        #endif
        guard let pack = pack(book.slug) else { return nil }
        let data = HadithBookData(pack: pack)
        #if DEBUG
        if RenderCounter.enabled {
            NSLog("HADITH OPEN main %@ %.1f ms", book.slug, (CFAbsoluteTimeGetCurrent() - started) * 1000)
        }
        #endif
        books[book.slug] = data
        openOrder.append(book.slug)
        // Deliberately deferred to the next main-actor turn: opening a book is now synchronous, so
        // this runs from view `init`s and body paths, and `recordCounts` publishes. Publishing from
        // inside a view update is exactly what SwiftUI warns about. It is a no-op after the first
        // time each book is opened, on the first launch that opens it.
        if recordedCounts[book.slug] != [data.chapters.count, data.hadiths.count] {
            let slug = book.slug
            let chapters = data.chapters.count
            let hadiths = data.hadiths.count
            Task { @MainActor in
                self.recordCounts(slug: slug, chapters: chapters, hadiths: hadiths)
            }
        }
        return data
    }

    /// The book, opened OFF the main actor when it is not open yet: the map, the eager-section
    /// inflate and the 7,000-row table build run in a detached task and what crosses back is two
    /// references, so the main thread's share is a dictionary insert. The shelf sweep and the
    /// all-books search sweep use this; `book(_:)` stays the synchronous body-path fallback
    /// (performance plan, Phase 7 step 6).
    func openOffMain(_ book: HadithCatalogBook, priority: TaskPriority = .userInitiated) async -> HadithBookData? {
        if let open = books[book.slug] { return open }
        let slug = book.slug
        let existingPack = packs[slug]
        let opened = await Task.detached(priority: priority) { () -> (HadithPack, HadithBookData)? in
            if let existingPack { return (existingPack, HadithBookData(pack: existingPack)) }
            guard let url = HadithPack.bundledURL(slug), let pack = HadithPack(slug: slug, url: url) else {
                return nil
            }
            return (pack, HadithBookData(pack: pack))
        }.value
        guard let (pack, data) = opened else { return nil }
        // A body path may have opened the same book synchronously meanwhile - its copy wins.
        if let open = books[slug] { return open }
        packs[slug] = pack
        books[slug] = data
        openOrder.append(slug)
        return data
    }

    /// The book if it is already open - the synchronous path a view body can take without opening
    /// anything. (Kept distinct from `book(_:)` so a render pass can never trigger a map.)
    func cachedBook(_ slug: String) -> HadithBookData? {
        books[slug]
    }

    private func pack(_ slug: String) -> HadithPack? {
        if let open = packs[slug] { return open }
        guard let url = HadithPack.bundledURL(slug), let pack = HadithPack(slug: slug, url: url) else {
            return nil
        }
        packs[slug] = pack
        return pack
    }

    // MARK: Hadith of the Day

    /// Today's pick with the two previews the summary tile draws, so the tile never asks the pack
    /// for text: reading `hadith.arabic` from the tile body was a 130 ms main-thread LZMA inflate
    /// under the launch cover, every launch (performance plan, Phase 7 step 5).
    struct DailyPick {
        let book: HadithCatalogBook
        let hadith: HadithBookData.Hadith
        let arabicPreview: String
        let englishPreview: String
    }

    /// Today's hadith, resolved BEFORE the tab ever opens (`prepareDailyHadith()` runs at launch) so
    /// the card renders instantly. Picked ONLY from collections available on this device; nil when
    /// nothing is available at all.
    @Published private(set) var daily: DailyPick?

    private var dailyPreparedForDay: String?
    /// Whether today's pick has been resolved: a nil `daily` after this means no collection is
    /// available, not "still resolving" (the Reminder of the Day resolver waits on the difference).
    var isDailyResolved: Bool { dailyPreparedForDay == Settings.shared.dailyDayKey() }
    private static let dailyOverrideKey = "hadithOfTheDayOverride"
    private static let dailyResolvedKey = "hadithOfTheDayResolved"

    /// The fingerprint of THIS build's blocked-word list. The packs carry the fingerprint of the list
    /// they were built from; when the two agree, every hadith's `dailyGentle` flag is already correct
    /// and choosing a daily hadith reads no text at all.
    nonisolated static let appBlockedWordFingerprint: UInt64 =
        HadithFold.wordListFingerprint(Settings.dailyCardBlockedWords)

    /// Whether a book's precomputed daily flags can be taken at face value - i.e. whether the word
    /// list was the same when the packs were built. If it wasn't, nothing breaks: the length flag is
    /// still objective, and the words get rechecked live for the few hadiths that pass it.
    nonisolated static func trustsDailyFlags(_ data: HadithBookData) -> Bool {
        data.pack.blockedWordFingerprint == appBlockedWordFingerprint
    }

    /// Whether this hadith belongs in the daily rotation: short enough in both scripts, English text
    /// present, and free of the words that keep the daily cards gentle (the same list Ayah of the Day
    /// uses - "slave", "hit", "beat" and family). Both halves were decided when the pack was built.
    // nonisolated: the fallback path runs this over a whole book from a detached task, and the store
    // is @MainActor. It reads only the pack, which is thread-safe by construction.
    nonisolated static func isDailyWorthy(_ hadith: HadithBookData.Hadith, trustingFlags: Bool) -> Bool {
        // The length gate is objective and always precomputed - no text, no decompression.
        guard hadith.flags & HadithPack.Flag.dailyLength != 0 else { return false }
        if trustingFlags { return hadith.flags & HadithPack.Flag.dailyGentle != 0 }
        // The app's list has moved since the packs were built: recheck, but only for the ~24% of
        // hadiths that passed the length gate.
        let strings = hadith.allText
        return !Settings.containsDailyBlockedWord(strings.text + " " + strings.narrator)
    }

    struct DailyHadithEntry: Codable, Equatable {
        let dayKey: String
        let slug: String
        let idInBook: Int
        let reference: String
        let arabicPreview: String
        let englishPreview: String
        let date: Date
    }

    /// Memoized decode: the Hadith tab reads the history from body paths (2-3 accesses per body
    /// pass), and a store publish re-runs those bodies
    /// - without this cache each access was a fresh UserDefaults read + JSONDecoder pass on main.
    private static var dailyHistoryCache: [DailyHadithEntry]?

    static func loadDailyHistory() -> [DailyHadithEntry] {
        if let cached = dailyHistoryCache { return cached }
        guard let data = UserDefaults.standard.data(forKey: "hadithOfTheDayHistory"),
              let decoded = try? JSONDecoder().decode([DailyHadithEntry].self, from: data) else {
            dailyHistoryCache = []
            return []
        }
        let unique = uniqueDays(decoded)
        dailyHistoryCache = unique
        return unique
    }

    /// One entry per day, the newest kept: the lists key their rows by `dayKey`, and a clock set back
    /// (or a flight west across midnight) filed the same day twice, a duplicate id inside a List.
    private static func uniqueDays(_ entries: [DailyHadithEntry]) -> [DailyHadithEntry] {
        var seen = Set<String>()
        return entries.filter { seen.insert($0.dayKey).inserted }
    }

    private static func saveDailyHistory(_ entries: [DailyHadithEntry]) {
        let trimmed = Array(uniqueDays(entries).prefix(5))
        dailyHistoryCache = trimmed
        if let data = try? JSONEncoder().encode(trimmed) {
            UserDefaults.standard.set(data, forKey: "hadithOfTheDayHistory")
        }
    }

    /// Kick off today's resolution. Called at APP LAUNCH (and again by the tab as a cheap no-op) so the
    /// pick is ready before the Hadith tab is ever opened.
    /// One resolve at a time. The Reminder of the Day's resolver asks again on every Settings publish
    /// while the pick is still pending (several a second at launch), and each ask used to start another
    /// full-book worthiness scan beside the first. A forced ask (a shuffle) queues behind the running
    /// pass and then runs its own, so the override it wrote is what ends up shown.
    @discardableResult
    func prepareDailyHadith(force: Bool = false) -> Task<Void, Never>? {
        if let running = dailyResolveTask, !force { return running }
        let previous = dailyResolveTask
        let task = Task { @MainActor [weak self] in
            await previous?.value
            await self?.resolveDaily(force: force)
        }
        dailyResolveTask = task
        Task { @MainActor [weak self] in
            await task.value
            if self?.dailyResolveTask == task { self?.dailyResolveTask = nil }
        }
        return task
    }

    private var dailyResolveTask: Task<Void, Never>?

    private func parseDailyRef(_ raw: String?, dayKey: String) -> (book: HadithCatalogBook, idInBook: Int)? {
        guard let raw else { return nil }
        let parts = raw.split(separator: "|")
        guard parts.count == 3, String(parts[0]) == dayKey,
              let id = Int(parts[2]),
              let book = HadithCatalogBook.bySlug[String(parts[1])] else { return nil }
        return (book, id)
    }

    private func resolveDaily(force: Bool) async {
        let dayKey = Settings.shared.dailyDayKey()
        if !force, dailyPreparedForDay == dayKey, daily != nil { return }
        #if os(iOS)
        // A resolve that got this far set the day's pick (a new day, a shuffle, a launch): the Hadith
        // of the Day widget follows. Past the early return, so a same-day ask writes nothing.
        defer { HadithWidgetFeed.refresh(.daily) }
        #endif

        // 1. A shuffle override for today wins.
        if let ref = parseDailyRef(UserDefaults.standard.string(forKey: Self.dailyOverrideKey), dayKey: dayKey),
           let data = book(ref.book),
           let hadith = data.hadiths.first(where: { $0.idInBook == ref.idInBook }) {
            let previews = await Self.previews(of: hadith, book: ref.book, dayKey: dayKey)
            daily = DailyPick(book: ref.book, hadith: hadith, arabicPreview: previews.arabic, englishPreview: previews.english)
            dailyPreparedForDay = dayKey
            recordDailyHistory(book: ref.book, hadith: hadith, dayKey: dayKey, previews: previews)
            return
        }

        // 2. Today's already-resolved pick: one book load, instant thereafter (memory cache). The
        //    previews come from the day's history entry, written when the pick was made - no text.
        if !force,
           let ref = parseDailyRef(UserDefaults.standard.string(forKey: Self.dailyResolvedKey), dayKey: dayKey),
           let data = book(ref.book),
           let hadith = data.hadiths.first(where: { $0.idInBook == ref.idInBook }) {
            let previews = await Self.previews(of: hadith, book: ref.book, dayKey: dayKey)
            daily = DailyPick(book: ref.book, hadith: hadith, arabicPreview: previews.arabic, englishPreview: previews.english)
            dailyPreparedForDay = dayKey
            return
        }

        // 3. Deterministic pick across the whole library - the day chooses the book, then the hadith
        //    within it, so only ONE book ever has to open.
        // The daily day's number, not the calendar day's: a first resolve before Fajr filed today's
        // pick under yesterday's key and the hadith repeated (A10).
        let day = Settings.shared.dailyDayIndex()
        if let found = await dailyPick(forDay: day) {
            let (candidate, pick) = (found.book, found.hadith)
            let previews = await Self.previews(of: pick, book: candidate, dayKey: dayKey)
            daily = DailyPick(book: candidate, hadith: pick, arabicPreview: previews.arabic, englishPreview: previews.english)
            dailyPreparedForDay = dayKey
            UserDefaults.standard.set("\(dayKey)|\(candidate.slug)|\(pick.idInBook)", forKey: Self.dailyResolvedKey)
            recordDailyHistory(book: candidate, hadith: pick, dayKey: dayKey, previews: previews)
            return
        }
        daily = nil
        dailyPreparedForDay = dayKey
    }

    /// The day's own pick, with no shuffle and nothing stored: the day chooses the book, then the
    /// hadith within it, so only ONE book ever has to open. Today's card (`resolveDaily`) and the
    /// Hadith of the Day widget's days ahead (`HadithWidgetFeed`) both come from here, so the widget
    /// shows tomorrow what the app will.
    func dailyPick(forDay day: Int) async -> (book: HadithCatalogBook, hadith: HadithBookData.Hadith)? {
        let available = HadithCatalogBook.all
        guard !available.isEmpty else { return nil }
        for offset in 0..<available.count {
            let candidate = available[(((day + offset) % available.count) + available.count) % available.count]
            guard let data = book(candidate) else { continue }
            // OFF-MAIN, always: the worthiness filter reads the text of every hadith in the book, and
            // over the packs that means decompressing all of it. On the main actor this ran at launch,
            // behind the first frame. It returns a row, not a hadith, so nothing crosses back but an Int.
            guard let pickedRow = await Self.dailyWorthyRow(in: data, index: day) else { continue }
            return (candidate, data.hadiths[pickedRow])
        }
        return nil
    }

    /// The card's two previews: from today's history entry when it already names this hadith (the
    /// common relaunch), else read from the pack in a detached task - never on the main actor.
    private static func previews(of hadith: HadithBookData.Hadith, book: HadithCatalogBook,
                                 dayKey: String) async -> (arabic: String, english: String) {
        if let entry = loadDailyHistory().first(where: {
            $0.dayKey == dayKey && $0.slug == book.slug && $0.idInBook == hadith.idInBook
        }) {
            return (entry.arabicPreview, entry.englishPreview)
        }
        return await Task.detached(priority: .userInitiated) {
            let strings = hadith.allText
            return (String(strings.arabic.prefix(120)), String(strings.text.prefix(140)))
        }.value
    }

    /// A GENUINELY random hadith from any collection, stored as today's override.
    func shuffleDailyHadith() async {
        guard let (candidate, pick) = await randomHadith() else { return }
        // Filed under the DAILY day `resolveDaily` compares against: under the calendar day a
        // shuffle before Fajr did nothing, and after Fajr yesterday's shuffle replaced the new
        // day's hadith (Quality Guide A10).
        UserDefaults.standard.set("\(Settings.shared.dailyDayKey())|\(candidate.slug)|\(pick.idInBook)", forKey: Self.dailyOverrideKey)
        await prepareDailyHadith(force: true)?.value
    }

    /// A random hadith from the daily pool (short, gentle, with text in every script), in a random
    /// collection: the shuffle's pick, and the Random Hadith action's (HadithShortcuts.swift).
    func randomHadith() async -> (book: HadithCatalogBook, hadith: HadithBookData.Hadith)? {
        for candidate in HadithCatalogBook.all.shuffled() {
            guard let data = book(candidate) else { continue }
            guard let pickedRow = await Self.dailyWorthyRow(in: data, index: nil) else { continue }
            return (candidate, data.hadiths[pickedRow])
        }
        return nil
    }

    /// Any chapter as likely as any other: a book first would make a short book's few chapters come up as often as the
    /// thousands of a long one. A book whose count is not known yet counts as one chapter; a chapter with no hadith under
    /// it is passed over.
    func randomChapter() -> (book: HadithCatalogBook, data: HadithBookData, chapter: HadithBookData.Chapter)? {
        var left = HadithCatalogBook.all.map { (book: $0, chapters: max(counts(for: $0)?.chapters ?? 1, 1)) }
        while !left.isEmpty {
            var place = Int.random(in: 0..<left.reduce(0) { $0 + $1.chapters })
            let index = left.firstIndex { place -= $0.chapters; return place < 0 } ?? 0
            let book = left.remove(at: index).book
            if let data = self.book(book), let chapter = data.chapters.filter({ $0.rowCount > 0 }).randomElement() {
                return (book, data, chapter)
            }
        }
        return nil
    }

    /// The row of a daily-worthy hadith in this book: the `index`-th one deterministically, or a
    /// random one when `index` is nil.
    private static func dailyWorthyRow(in data: HadithBookData, index: Int?) async -> Int? {
        // Always detached: the flag walk itself is microseconds, but `pickDisplayable` reads the
        // PICKED row's text (one block inflate) - and that ran on the main actor under the launch
        // cover. The fallback (word list changed without a repack) reads many rows' text.
        let trusting = trustsDailyFlags(data)
        return await Task.detached(priority: .userInitiated) { () -> Int? in
            var worthy: [Int] = []
            for (row, hadith) in data.hadiths.enumerated()
            where isDailyWorthy(hadith, trustingFlags: trusting) {
                worthy.append(row)
            }
            return pickDisplayable(worthy, index: index, data: data)
        }.value
    }

    /// The `index`-th worthy row deterministically, or a random one when `index` is nil.
    // nonisolated: the fallback above calls this from a detached task.
    private nonisolated static func pick(_ worthy: [Int], index: Int?) -> Int? {
        guard !worthy.isEmpty else { return nil }
        guard let index else { return worthy.randomElement() }
        // Never negative, as the book's own pick above it already was (2026-12-25): the index is whole days
        // since 1970, and a phone whose clock came back at zero, before Fajr, makes it -1.
        return worthy[((index % worthy.count) + worthy.count) % worthy.count]
    }

    /// A daily card must have text in every script the reader displays. The length flag already
    /// guarantees English, but 125 Malik rows carry no Arabic at all - showing one of those with
    /// Arabic enabled makes a half-empty card. Checked on the PICKED row only (one text read),
    /// never during the flag walk, so choosing the day's hadith stays a bit-scan.
    private nonisolated static func hasDisplayableText(_ hadith: HadithBookData.Hadith) -> Bool {
        let showsArabic = UserDefaults.standard.object(forKey: "showHadithArabic") == nil
            ? true : UserDefaults.standard.bool(forKey: "showHadithArabic")
        guard showsArabic else { return true }        // English presence is the dailyLength flag's job
        return !hadith.arabic.isEmpty
    }

    /// `pick`, retried past rows whose text can't fill the card as currently configured.
    private nonisolated static func pickDisplayable(_ worthy: [Int], index: Int?, data: HadithBookData) -> Int? {
        var pool = worthy
        while let row = pick(pool, index: index) {
            if hasDisplayableText(data.hadiths[row]) { return row }
            pool.removeAll { $0 == row }
        }
        return nil
    }

    /// Keeps the last 5 days on record, one entry per day (a shuffle REPLACES today's entry).
    private func recordDailyHistory(book: HadithCatalogBook, hadith: HadithBookData.Hadith, dayKey: String,
                                    previews: (arabic: String, english: String)) {
        var history = Self.loadDailyHistory()
        let entry = DailyHadithEntry(
            dayKey: dayKey,
            slug: book.slug,
            idInBook: hadith.idInBook,
            reference: "\(book.englishTitle) \(hadith.displayNumber)",
            arabicPreview: previews.arabic,
            englishPreview: previews.english,
            date: Date()
        )
        if let first = history.first, first.dayKey == dayKey {
            history[0] = entry
        } else {
            history.insert(entry, at: 0)
        }
        Self.saveDailyHistory(history)
    }

}

/// The Hadith tab's trailing toolbar, split with iOS 26 ToolbarSpacers so Liquid Glass doesn't merge
/// the buttons into one capsule - the same treatment the Quran tab's trailing toolbar has.
#endif
