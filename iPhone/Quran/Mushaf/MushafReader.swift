import SwiftUI
import UIKit
import CoreText

#if os(iOS)
import PDFKit
#endif

#if os(iOS)

/// The window the reader is in, as far as the app can tell without a view in hand: the key window of a
/// foreground scene. With several scenes up (iPad Split View or Stage Manager, two windows on a Mac)
/// each has a key window, so the WIDEST foreground one is taken. Its width only ever rejects a band
/// wider than any window and caps a stale measurement, so the widest window is the one bound that is
/// safe for every reader (the first scene found clipped a wider second window's text to a column).
func mushafKeyWindow() -> UIWindow? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let foreground = scenes.filter { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }
    return (foreground.isEmpty ? scenes : foreground)
        .flatMap(\.windows)
        .filter(\.isKeyWindow)
        .max { $0.bounds.width < $1.bounds.width }
}

/// `mushafKeyWindow()`'s width; zero when no scene is on screen.
fileprivate func mushafWindowWidth() -> CGFloat {
    mushafKeyWindow()?.bounds.width ?? 0
}

struct MushafPage: Identifiable {
    struct Segment: Identifiable {
        let surah: Surah
        let ayahs: [Ayah]
        /// The surah's last ayah is in this segment (the paginator sets it): the segment's closing
        /// line is then the surah's own last line, never a page cut - the print-matched composer
        /// justifies it per the print instead of leaving it natural.
        var endsSurah: Bool = false

        var id: Int { surah.id }
    }

    let page: Int
    let segments: [Segment]
    /// Which pagination built this page (`MushafPagination.paginationKey`: the riwayah and the Quran it
    /// was walked from). The render cache composes pages of the DISPLAYED riwayah's pagination only.
    let paginationKey: String

    init(page: Int, segments: [Segment], paginationKey: String, juz: Int? = nil) {
        self.page = page
        self.segments = segments
        self.paginationKey = paginationKey
        self.juz = juz ?? segments.first?.ayahs.first?.juz
        if let first = segments.first, let a = first.ayahs.first,
           let last = segments.last, let z = last.ayahs.last {
            contentSpan = "\(first.surah.id):\(a.id)-\(last.surah.id):\(z.id)"
        } else {
            contentSpan = ""
        }
    }

    var id: Int { page }

    /// The ayahs this page carries, "surah:first-surah:last": the page's CONTENT identity, which its
    /// NUMBER is not. Every riwayah paginates on the Madinah page boundaries, but a Madani-count riwayah
    /// numbers its ayahs one off from Hafs through most of al-Baqarah, so ITS page 13 carries ids 83-87
    /// where Hafs's carries 84-88. Every store keyed by page number (the render cache, the persisted fit
    /// numbers, the last-render fallback) keys on this too, so a page composed from one pagination can
    /// never be served for, or sized by, another's. (2026-09-15, "different sizes and widths": after a
    /// riwayah switch back to Hafs, a ring composed Warsh's page boundaries with Hafs text under the Hafs
    /// keys, and the persisted numbers for Hafs's 84-88 sized a page holding 83-87.)
    /// Stored (Phase 10.8): every render-cache key, fit key and fallback-map write built this string
    /// on every body pass of every mounted page.
    let contentSpan: String

    var firstSurah: Surah? { segments.first?.surah }
    var firstAyah: Ayah? { segments.first?.ayahs.first }
    /// The juz the page opens in, by page NUMBER (`MushafPagination.build`). It was the first row's
    /// `juz`, which is the HAFS juz of that row's id: under the Madani and Makki counts the id names
    /// another verse, so Warsh's page 22 said "Juz 1" and Go to Juz 2 landed a page late, and a page
    /// opening with an id only the riwayah has (13:44 on page 255) had no juz at all (2026-10-04).
    let juz: Int?

    /// The surah a page is labelled with (footer meter, find scope): always the **top** surah on the
    /// page - the one the page opens with. On a page holding Al-Ikhlas, Al-Falaq and An-Nas, that is
    /// Al-Ikhlas (112), not whichever happens to have the most ayahs. The toolbar title and the pinned
    /// header follow the READING POSITION instead (`MushafPagination.readingPosition`): the surah a
    /// navigation landed on while nothing has been turned since, else this.
    var displayedSurah: Surah? { firstSurah }

    /// Every ayah printed on this page, as (surah, ayah) refs. Used to scope the per-ayah beginner overrides
    /// to the page they affect, so a toggle anywhere else in the mushaf can't evict this page's render or
    /// discard its measured fit.
    var ayahRefs: [HighlightedAyahRef] {
        segments.flatMap { segment in
            segment.ayahs.map { HighlightedAyahRef(surahID: segment.surah.id, ayahID: $0.id) }
        }
    }
}

/// The whole mushaf as swipeable pages: each page holds every ayah printed on it - across surah boundaries - 
/// as one continuous block of Arabic, the way a printed mushaf sets them. Shown in place of the ayah list
/// when `settings.quranPageMode` is on. Swiping left/right moves through the mushaf continuously; reaching the
/// end of a surah simply carries you into the next one.
/// Mushaf pagination, kept OUTSIDE the (generic) reader: a generic type cannot hold static stored properties,
/// and the page cache must be shared across every instantiation anyway.
@MainActor
enum MushafPagination {
    /// Paginating all 6,236 ayahs is not free, so do it once per (qiraah, quran-size) and reuse. Keyed by
    /// qiraah because ayahs missing from a qiraah are dropped, which changes what lands on each page.
    /// A few entries rather than one: comparison mode flips between qiraat, and a single slot re-paginated
    /// the whole Quran on every flip. The ayah data inside a page is copy-on-write, so an entry costs
    /// pointers, not text.
    private static var pageCache: [(key: String, pages: [MushafPage])] = []
    private static let pageCacheLimit = 4

    /// The pagination cache key, also stamped on every page it builds (`MushafPage.paginationKey`).
    nonisolated static func paginationKey(qiraah: String?, quranCount: Int) -> String {
        "\(qiraah ?? "Hafs")|\(quranCount)" + betaMark(qiraah)
    }

    /// For a BETA riwayah, whether its text is unlocked: locked, every reader of its text falls back
    /// to Hafs, so a pagination, a render or a fit made in one state is wrong in the other. All three
    /// page caches carry this (Quality Guide A7: after "Use Beta Text" the reader kept the Hafs-fallback
    /// pagination, merged rows showing Hafs words and minted rows empty). Empty for every other tag.
    nonisolated static func betaMark(_ qiraah: String?) -> String {
        guard let qiraah, Settings.Riwayah.isBeta(qiraah) else { return "" }
        return UserDefaults.standard.bool(forKey: "betaQiraatEnabled") ? "|beta" : "|locked"
    }

    static func pages(quran: [Surah], qiraah: String?) -> [MushafPage] {
        let key = paginationKey(qiraah: qiraah, quranCount: quran.count)
        if let index = pageCache.firstIndex(where: { $0.key == key }) {
            // Refresh on use, so eviction sheds the least-recently-READ entry - plain FIFO would evict the
            // default Hafs pagination (always inserted first) the moment a fifth qiraah was compared.
            let hit = pageCache.remove(at: index)
            pageCache.append(hit)
            return hit.pages
        }

        let pages = build(quran: quran, qiraah: qiraah, pageTable: hafsPageTable(quran: quran, qiraah: qiraah))
        if pageCache.count >= pageCacheLimit { pageCache.removeFirst() }
        pageCache.append((key, pages))
        return pages
    }

    /// Whether `pages` would be a cache hit - i.e. whether page mode can open with no pagination pause.
    static func isBuilt(quran: [Surah], qiraah: String?) -> Bool {
        pageCache.contains { $0.key == paginationKey(qiraah: qiraah, quranCount: quran.count) }
    }

    /// Paginate off the main actor and seed the cache - so the page-mode TOGGLE can show its brief loading
    /// state instead of freezing the tap while all ~6,236 ayahs are walked. The build reads only value-type
    /// surah data, so it is safe anywhere; only the cache write returns to the main actor.
    static func buildInBackground(quran: [Surah], qiraah: String?) async {
        let key = paginationKey(qiraah: qiraah, quranCount: quran.count)
        guard !pageCache.contains(where: { $0.key == key }) else { return }
        // The ayah alignment is MainActor state, so resolve it into a plain table up front;
        // the detached pass then only reads value types.
        let pageTable = hafsPageTable(quran: quran, qiraah: qiraah)
        let pages = await Task.detached(priority: .userInitiated) {
            build(quran: quran, qiraah: qiraah, pageTable: pageTable)
        }.value
        guard !pageCache.contains(where: { $0.key == key }) else { return }
        if pageCache.count >= pageCacheLimit { pageCache.removeFirst() }
        pageCache.append((key, pages))
    }

    /// Non-Hafs riwayat paginate on the SAME Madinah page boundaries as Hafs: page N holds the
    /// riwayah text whose ayahs ALIGN with Hafs page N's ayahs (`QiraahComparison`), so page
    /// numbers, juz starts and "one page is one page" hold across every riwayah - a page just
    /// runs a line or two longer or shorter where the riwayah merges/splits ayahs or spells
    /// differently, and the fitter absorbs that. Keyed riwayah-ayah-id -> Hafs page.
    /// (Direct `ayah.page` was wrong for them: their OWN ayah numbering drifts from the Hafs
    /// rows mid-surah, which is what broke half the pages on other qiraat.)
    private static func hafsPageTable(quran: [Surah], qiraah: String?) -> [Int: [Int: Int]]? {
        guard let qiraah, !qiraah.isEmpty, qiraah != "Hafs" else { return nil }
        let tag = Settings.Riwayah.canonicalTag(qiraah)
        guard !tag.isEmpty else { return nil }
        var out: [Int: [Int: Int]] = [:]
        for surah in quran {
            guard let alignment = QiraahComparison.alignment(surahID: surah.id, tag: tag, quranData: QuranData.shared) else { continue }
            var pageByHafsID: [Int: Int] = [:]
            pageByHafsID.reserveCapacity(surah.ayahs.count)
            for ayah in surah.ayahs where ayah.page != nil {
                pageByHafsID[ayah.id] = ayah.page
            }
            var table: [Int: Int] = [:]
            for (riwayahID, span) in alignment.hafsRangeForRiwayah {
                if let page = pageByHafsID[span.lowerBound] {
                    table[riwayahID] = page
                }
            }
            if !table.isEmpty { out[surah.id] = table }
        }
        return out.isEmpty ? nil : out
    }

    /// The pagination pass itself: pure function of the inputs, no shared state.
    /// Accumulates each segment's ayahs IN PLACE and flushes at page/surah boundaries - the old pass
    /// rebuilt the trailing segment with `ayahs + [ayah]` on every ayah, a full copy of the growing
    /// array each time (O(n²) per page, ~135k array allocations across the book).
    nonisolated private static func build(quran: [Surah], qiraah: String?,
                                          pageTable: [Int: [Int: Int]]? = nil) -> [MushafPage] {
        let paginationKey = paginationKey(qiraah: qiraah, quranCount: quran.count)
        // Every riwayah shares the Madinah pages, so a page's juz is the juz of the first HAFS ayah
        // printed on it, whatever riwayah fills the page (see `MushafPage.juz`).
        var juzByPage: [Int: Int] = [:]
        for surah in quran {
            for ayah in surah.ayahs where !ayah.textHafs.isEmpty {
                if let page = ayah.page, let juz = ayah.juz, juzByPage[page] == nil { juzByPage[page] = juz }
            }
        }
        var pages: [MushafPage] = []
        var currentPage: Int?
        var currentSegments: [MushafPage.Segment] = []
        var currentSurah: Surah?
        var currentAyahs: [Ayah] = []
        // Set once a surah's ayah loop has run out: the segment flushed next is that surah's last.
        var currentEndsSurah = false

        func flushSegment() {
            if let surah = currentSurah, !currentAyahs.isEmpty {
                currentSegments.append(MushafPage.Segment(surah: surah, ayahs: currentAyahs, endsSurah: currentEndsSurah))
            }
            currentAyahs = []
            currentEndsSurah = false
        }
        func flushPage() {
            flushSegment()
            if let page = currentPage, !currentSegments.isEmpty {
                pages.append(MushafPage(page: page, segments: currentSegments, paginationKey: paginationKey,
                                        juz: juzByPage[page]))
            }
            currentSegments = []
        }

        // Surahs and their ayahs are already in mushaf order, so a page's segments accumulate in order
        // too: extend the current run while the page and surah repeat, flush at each boundary.
        for surah in quran {
            var lastPageInSurah: Int?
            let surahPageTable = pageTable?[surah.id]
            for ayah in surah.ayahs where ayah.existsInQiraah(qiraah, surahID: surah.id) {
                // Ayahs that exist only in this riwayah's counting (a split past the Hafs range,
                // e.g. al-Ikhlas 5 in the Shami count) carry NO Hafs page - they belong on the page
                // of the ayah before them, not on no page at all. Skipping them was the page-mode
                // "missing last verse" bug.
                guard let page = surahPageTable?[ayah.id] ?? ayah.page ?? lastPageInSurah else { continue }
                lastPageInSurah = page

                if page != currentPage {
                    flushPage()
                    currentPage = page
                    currentSurah = surah
                } else if currentSurah?.id != surah.id {
                    flushSegment()
                    currentSurah = surah
                }
                currentAyahs.append(ayah)
            }
            currentEndsSurah = true
        }
        flushPage()
        return pages
    }

    /// The index of the page holding this surah's ayah - or, when the ayah isn't given or found, the surah's
    /// first page. Where every "open the mushaf at ..." lands, so the reader and the launch prewarm agree.
    static func pageIndex(surahID: Int, ayahID: Int?, in pages: [MushafPage]) -> Int? {
        if let ayahID,
           let index = pages.firstIndex(where: { page in
               page.segments.contains { $0.surah.id == surahID && $0.ayahs.contains { $0.id == ayahID } }
           }) {
            return index
        }
        return pages.firstIndex { $0.segments.contains { $0.surah.id == surahID } }
    }

    /// Where the reader IS on `page`: the surah and ayah a navigation landed on, when the page holds that
    /// surah (the named ayah if the page has it, else that surah's first ayah on the page), otherwise the
    /// page's first row.
    ///
    /// The distinction is the whole point. 58 of the 114 surahs begin partway down a page (al-Falaq opens
    /// on page 604 under al-Ikhlas's last ayahs), and the page's first row is the PREVIOUS surah there.
    /// Reporting that row after Choose Surah picked al-Falaq titled the page al-Ikhlas, saved al-Ikhlas as
    /// the last read, and sent Read as List to al-Ikhlas (Abu, 2026-10-20: "it's a 50/50" - a surah that
    /// opens its page never showed it). A swipe names no landing and reads the page's first row, as a
    /// page turn always has. Pure and static so `ReadingModeLandingTests` can run it over every surah.
    static func readingPosition(on page: MushafPage,
                                landing: (surahID: Int, ayahID: Int?)?) -> (surah: Surah, ayah: Ayah)? {
        if let landing, let segment = page.segments.first(where: { $0.surah.id == landing.surahID }) {
            let named = landing.ayahID.flatMap { id in segment.ayahs.first { $0.id == id } }
            if let ayah = named ?? segment.ayahs.first { return (segment.surah, ayah) }
        }
        guard let surah = page.firstSurah, let ayah = page.firstAyah else { return nil }
        return (surah, ayah)
    }

    /// The ayah to select when a surah is opened from its top: its first ayah, when the page it opens
    /// on holds another surah as well (Abu, 2026-11-23: "If I open a Surah in page mode and there are
    /// multiple surahs on that page select the first ayah of that surah"). Al-Ma'idah opens under the
    /// last ayah of an-Nisa on page 106 and al-Falaq between two surahs on page 604: the title named
    /// the surah, and nothing on the page said where it begins. Nil on a page that holds one surah,
    /// and on a page that does not hold the surah's opening (a surah opened where it was last read).
    /// Pure and static, like `readingPosition`, so the tests can run it over every surah.
    static func openingSelection(on page: MushafPage, surahID: Int) -> (surahID: Int, ayahID: Int)? {
        guard page.segments.contains(where: { $0.surah.id != surahID }),
              let segment = page.segments.first(where: { $0.surah.id == surahID }),
              let first = segment.ayahs.first, first.id == 1 else { return nil }
        return (surahID, first.id)
    }

    /// Memo for `juzRanges`: it sits in the page footer, which re-renders on every page turn, and walking all
    /// ~604 pages each time added a full sweep per swipe. Keyed by the qiraah, the same thing that keys the
    /// pagination itself - two qiraat could coincidentally paginate to the same page count and endpoints while
    /// laying their juz starts on different page ordinals, so a shape fingerprint isn't a safe key.
    /// The same small LRU shape as `pageCache`: a single slot re-swept all ~604 pages on EVERY footer
    /// render while comparison mode flipped between qiraat.
    private static var juzCache: [(key: String, count: Int, ranges: [Int: (start: Int, count: Int)])] = []
    private static var ayahPageCache: [(key: String, count: Int, pageOf: [Int: Int])] = []

    /// The index of the page each ayah STARTS on, by `QuranSearchScope.key(surah:ayah:)`: the find's
    /// whole-Quran matches are thousands of ayahs, and `pageIndex(surahID:ayahID:in:)` walks the
    /// pages for each one. Built once per pagination and kept like the juz ranges.
    static func ayahPages(_ pages: [MushafPage]) -> [Int: Int] {
        let key = pages.first?.paginationKey ?? ""
        if let index = ayahPageCache.firstIndex(where: { $0.key == key && $0.count == pages.count }) {
            let hit = ayahPageCache.remove(at: index)
            ayahPageCache.append(hit)
            return hit.pageOf
        }
        var map: [Int: Int] = [:]
        map.reserveCapacity(6400)
        for (index, page) in pages.enumerated() {
            for segment in page.segments {
                for ayah in segment.ayahs {
                    let ayahKey = QuranSearchScope.key(surah: segment.surah.id, ayah: ayah.id)
                    if map[ayahKey] == nil { map[ayahKey] = index }
                }
            }
        }
        if ayahPageCache.count >= pageCacheLimit { ayahPageCache.removeFirst() }
        ayahPageCache.append((key, pages.count, map))
        return map
    }

    /// For each juz, the ordinal of its first page and how many pages it spans, so a page can show its
    /// position within the current juz. Pages are in mushaf order, so the first occurrence is the start.
    /// Pass the same `qiraah` the pages were built with.
    static func juzRanges(_ pages: [MushafPage], qiraah: String?) -> [Int: (start: Int, count: Int)] {
        let key = "\(qiraah ?? "Hafs")"
        if let index = juzCache.firstIndex(where: { $0.key == key && $0.count == pages.count }) {
            let hit = juzCache.remove(at: index)
            juzCache.append(hit)
            return hit.ranges
        }

        var map: [Int: (start: Int, count: Int)] = [:]
        for (index, page) in pages.enumerated() {
            guard let juz = page.juz else { continue }
            if let existing = map[juz] {
                map[juz] = (existing.start, existing.count + 1)
            } else {
                map[juz] = (index, 1)
            }
        }
        if juzCache.count >= pageCacheLimit { juzCache.removeFirst() }
        juzCache.append((key, pages.count, map))
        return map
    }
}

/// One find match, carrying the page it sits on: widening the find to a whole surah means stepping through
/// matches turns pages, so the destination has to travel with the ayah.
struct MushafFindMatch {
    let pageIndex: Int
    let ref: HighlightedAyahRef
}

/// The live find, as the pages paint it: every matching ayah, the typed term, the Match rule the
/// paint follows, and under Root each ayah's own words by place (`MushafWideFind.words`).
typealias MushafLiveSearch = (matches: [HighlightedAyahRef], term: String, rule: SearchWordRule, words: [Int: [Int]])

/// How far the find reaches: the page on screen, the surah it shows, or the whole Quran (Abu,
/// 2026-12-21: "make mushaf search better whether searching on page or surah or global"). One
/// switch in the find's card names all three, each with its count, and all three are stepped
/// through in place with the same arrows.
enum MushafFindScope: Hashable {
    case page, surah, quran
}

/// What the find asks the whole-Quran engines (`ReaderQuranSearch`), as one value for `.task(id:)`:
/// the root search when the switch is on Root, else the exact scan for the Quran scope, and the
/// typed words' roots for offering the switch at all. Empty = nothing to ask.
struct MushafWideAsk: Equatable {
    /// The typed Arabic words, for their roots.
    var words = ""
    var byRoot = false
    /// The exact scan's term (the filters folded in), or empty when no scan is wanted.
    var term = ""
    var lane = QuranSearchFilters.Lane.all
    var letters: SearchLetters?
    var anyWord = false
    var without = ""
    var riwayah = ""

    var isEmpty: Bool { words.isEmpty && term.isEmpty }
}

/// The engines' answer: every match in the Quran, in the mushaf's order. Under Root each ayah
/// also names the words that answered, by their place in it (`Outcome.rowWords`), which the page
/// lights where they stand.
struct MushafWideFind {
    var ask = MushafWideAsk()
    var refs: [HighlightedAyahRef] = []
    /// By `QuranSearchScope.key(surah:ayah:)`.
    var words: [Int: [Int]] = [:]
    /// Counts the answers that have landed: the memo's key, cheaper than comparing the lists.
    var stamp = 0
}

/// The find fold's memo (file-scope: `SurahPageReader` is generic, and generic types can't hold static
/// stored state). A few slots, by (scope, page, query): the card counts all three scopes on every
/// evaluation, and one slot made each of them throw the others' fold away.
@MainActor
private enum PageFindMemo {
    static var matches: [String: [MushafFindMatch]] = [:]

    static func keep(_ found: [MushafFindMatch], for key: String) {
        if matches.count >= 8 { matches.removeAll(keepingCapacity: true) }
        matches[key] = found
    }
}

/// Everything that names where the page reader should land, as ONE `onChange` value (see the handler).
/// Where the page reader last stood, for page mode to re-open on (`QuranView.openMushafWhereLeftOff`).
///
/// Not the last-read ayah: that one was a DISPLAY preference ("Show Last Read Ayah", a switch until
/// 2026-10-25), and with it off nothing was recorded at all, so
/// every re-open - leaving the tab, the app, a relaunch - landed back on al-Fatiha (Abu, 2026-10-14:
/// "I go to Tawbah then leave the app then come back it goes to Fatiha"). Plain defaults, no publish:
/// nothing on screen shows it, so it is written on every page turn without the debounce last read needs.
enum MushafResumePosition {
    private static let surahKey = "mushafResumeSurah"
    private static let ayahKey = "mushafResumeAyah"

    static func save(surah: Int, ayah: Int) {
        guard surah > 0, ayah > 0 else { return }
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: surahKey) != surah || defaults.integer(forKey: ayahKey) != ayah else { return }
        defaults.set(surah, forKey: surahKey)
        defaults.set(ayah, forKey: ayahKey)
    }

    static func load() -> (surah: Int, ayah: Int)? {
        let defaults = UserDefaults.standard
        let surah = defaults.integer(forKey: surahKey)
        let ayah = defaults.integer(forKey: ayahKey)
        return surah > 0 && ayah > 0 ? (surah, ayah) : nil
    }
}

private struct ReseedKey: Equatable {
    let surahID: Int
    let ayahID: Int?
    let token: Int
}

/// The surah and ayah a PROGRAMMATIC landing named, bound to the page it is for. The initial seed, an
/// in-place surah swap (Choose Surah, Previous/Next, a search hit, "go to what's playing") and a
/// repagination arm one before they move the index; the next `.onChange(of: pageIndex)` consumes it and
/// reports the position from it (`MushafPagination.readingPosition`). See `SurahPageReader.pendingLanding`.
private struct MushafPageLanding {
    let pageIndex: Int
    let surahID: Int
    let ayahID: Int?
    /// The navigation asked for the surah and named no ayah (a row of the surah list, Choose Surah,
    /// Previous / Next): where the page it lands on holds another surah too, the reader selects the
    /// surah's first ayah (`MushafPagination.openingSelection`). False for a landing on a named ayah
    /// and for a repagination, which keep whatever was selected.
    var opensSurah = false
}

/// The stored fold: whether page mode was left with its bars folded away. Written only by the reader's own
/// chevron (`setBarsCollapsed`) and read as the reader opens, so the page comes back the way it was left
/// (Abu, 2026-12-21: "Make collapse page app storage dont have it reset every time").
///
/// It was stored once before (2026-09-19) and stopped being on 2026-10-07, because a fold hid the shared
/// tab bar and the navigation bar then, so a reader mounted folded could hide the tab bar in other tabs.
/// The fold touches neither bar now, only the reader's own header and controls, and its chevron is always
/// on the page. File scope: the reader is generic and cannot hold a static stored constant.
private let mushafBarsCollapsedKey = "mushafBottomBarsCollapsed"

/// Whether the reader opens folded: as it was left, or `-mushafCollapseBars` (DEBUG screenshots, which
/// fold without storing it).
private var mushafOpensCollapsed: Bool {
    #if DEBUG
    if ProcessInfo.processInfo.arguments.contains("-mushafCollapseBars") { return true }
    #endif
    return UserDefaults.standard.bool(forKey: mushafBarsCollapsedKey)
}

/// The fold itself, as one modifier: height to nothing, clipped, faded, and untappable - with the view
/// still MOUNTED. An `if` removal snapshots a Liquid Glass background as a hard black box on the way out
/// (Liquid Glass cannot participate in a removal transition), which is the artifact SurahView's list bars
/// hit. Used by the top surah header and by the bottom CONTROLS; the footer row never folds.
/// Where the page reader's controls row sits, for the find bar drawn over it (`findBarOverlay`).
private struct FindBarSlotKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

private struct MushafFoldedChrome: ViewModifier {
    let folded: Bool
    let faded: Bool

    func body(content: Content) -> some View {
        content
            // `maxHeight`, not `height`. A plain `.frame(height: 0)` only PROPOSES zero, and a child
            // that refuses the proposal still lays out at its own size - which is what the injected
            // controls do: `ReaderLegendMenu` and `ArabicTextRiwayahPicker` both carry
            // `.layoutPriority(1)` (SurahView's `pageBottomControlsBar`), so the row resolved at its
            // natural height and `.clipped()`, which clips to the RESOLVED frame, had nothing to take
            // away. The legend, search and riwayah controls stayed on screen through a collapse while
            // the rest of the chrome went (Abu, 2026-10-06, with the folded screenshot). A `maxHeight`
            // clamp is a limit rather than a suggestion, so a high-priority child cannot grow past it.
            .frame(maxHeight: folded ? 0 : nil)
            .clipped()
            // ...and then pin the RESULT to zero too. The clamp above limits the content, but the row
            // it is applied to carries its own `.padding(.top/.bottom, 8)` (SurahView's
            // `bottomControls`), and padding sits OUTSIDE a child's frame where no `maxHeight` on
            // that child can reach it. Folded, the row measured zero and still reserved 16pt, which
            // stacked under the page as a band of dead space above the footer: the "so much extra
            // space when collapsed" that the page's own centering could never account for, because it
            // was never inside the page at all (Abu, 2026-10-07).
            //
            // A fixed `height: 0` rather than another clamp: this outer frame must CONTRIBUTE nothing
            // to the VStack, not merely permit zero.
            .frame(height: folded ? 0 : nil)
            .clipped()
            .opacity(faded ? 0 : 1)
            .allowsHitTesting(!faded)
    }
}

/// THE PAGE READER NO LONGER TOUCHES THE ROOT TAB BAR. Reverted 2026-10-07 to the Save 1 behaviour
/// (Abu: revert the collapse "from like save 1 of version 4.6.5"), where collapsing folded the reader's
/// OWN chrome and left the shared Adhan / Quran / Hadith / Islam / Settings bar alone.
///
/// DO NOT REINTRODUCE IT WITHOUT READING THIS. `.toolbar(.hidden, for: .tabBar)` addresses the ENCLOSING
/// TabView that all five tabs share, so a stale `true` leaking out of this reader strands the user in the
/// Quran tab. That happened three times in three days:
/// - 2026-10-05: "bring back the bottom bar always cause it gets stuck and i cant switch outside of
///   quran" - keyed to `isQuranTabActive`, which defaults to TRUE, so any path that mounted the reader
///   without `MainTabView` feeding a live value hid the bar with no way out.
/// - 2026-10-04: "tab bar keeps randomly hiding its hidden in adhan i just opened the app" - the launch
///   warm (`MainTabView.warmUnderCover`) selects the Quran tab for a few frames, which mounted this
///   reader and hid the shared bar before the app revealed on Adhan.
/// - 2026-10-07: "after leaving the Quran reader it sometimes glitches even in other tabs" - the fold was
///   seeded from PERSISTED defaults, so a reader left folded mounted FOLDED and hid the bar with no
///   chevron on screen to reverse it.
///
/// All three are about the shared bar being this reader's to hide at all. It is not. Collapsing now buys
/// the page the reader's own bands only, which is what lets the fold be remembered again (2026-12-21,
/// `mushafBarsCollapsedKey`): a reader that opens folded takes nothing from any other tab.

/// The pager's last measured band (`SurahPageReader.updatePagerSize`). A class so writing it is not a
/// state change: nothing in the reader's body reads the band itself.
/// Reports the pager's size: once as it appears, then on every change. iOS 16+ reads it with
/// `onGeometryChange`; the GeometryReader + `onChange(of: CGSize)` pair it replaces faulted "onChange(of:
/// CGSize) action tried to update multiple times per frame" each time the find bar opened, because the
/// band takes two sizes in quick succession there (the bar's room, then the keyboard) (Quality Guide G5).
private struct MushafPagerSizeReader: ViewModifier {
    let report: (CGSize) -> Void

    /// The interface orientation, as a width. A rotation changes it, and watching it is what makes the
    /// band report survive one (Abu, 2026-10-07: rotating back to portrait left the reader showing the
    /// LANDSCAPE two-page spread, clipped on both sides).
    ///
    /// The geometry readers below are attached to a paged `TabView`, and traced across a real
    /// portrait -> landscape -> portrait round trip they simply STOP: the last band this modifier ever
    /// reported was `824x556`, mid-resize, and nothing arrived once the interface was portrait again.
    /// `spreadRule` (width > height) therefore still said "spread", so the pager kept the two-page
    /// layout, its text clipped at both edges and its footer running off the right.
    ///
    /// `interfaceWidth` is read from the key WINDOW, not `screen.bounds` - the screen's bounds are the
    /// physical panel and do not change on a rotation.
    @State private var interfaceWidth: CGFloat = MushafPagerSizeReader.windowWidth

    private static var windowWidth: CGFloat {
        mushafWindowWidth()
    }

    func body(content: Content) -> some View {
        measured(content)
            // A rotation that the geometry reader missed. The device-orientation notification is NOT
            // enough: a programmatic `requestGeometryUpdate` (and an iPad split-view resize) changes
            // the interface without it. Watching the SCENE's own size-change notification catches
            // every one of them.
            .onReceive(NotificationCenter.default.publisher(
                for: UIScene.didActivateNotification)) { _ in syncInterfaceWidth() }
            .onReceive(NotificationCenter.default.publisher(
                for: UIDevice.orientationDidChangeNotification)) { _ in syncInterfaceWidth() }
            // The backstop that actually catches a programmatic rotation: the ROOT geometry, measured
            // outside the paged TabView. The TabView's own reader stops reporting across a rotation
            // (traced: its last band was 824x556, mid-resize), but an overlay on the whole reader keeps
            // reporting, and its width IS the interface width.
            .overlay {
                GeometryReader { proxy in
                    Color.clear
                        .onChange(of: proxy.size.width) { _ in syncInterfaceWidth() }
                }
                .allowsHitTesting(false)
            }
    }

    private func syncInterfaceWidth() {
        let width = Self.windowWidth
        guard width > 0, width != interfaceWidth else { return }
        interfaceWidth = width
        // Report the band the new orientation gives DIRECTLY. Changing `.id` alone does not make a
        // paged TabView re-measure (verified: the id changed and no geometry callback followed), so the
        // band has to be handed over rather than waited for. The pager fills the region between the
        // bars, which is what `report` expects, so the window's size minus the safe-area insets the
        // scene reports is the band - and `updatePagerSize` rounds and de-duplicates it anyway, so a
        // slightly early value is corrected by the geometry pass that follows.
        // The same window `windowWidth` measured (see `mushafKeyWindow`), not the first scene found.
        if let window = mushafKeyWindow() {
            let insets = window.safeAreaInsets
            report(CGSize(width: window.bounds.width - insets.left - insets.right,
                          height: window.bounds.height - insets.top - insets.bottom))
        }
    }

    @ViewBuilder
    private func measured(_ content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content
                .onGeometryChange(for: CGSize.self, of: { Self.band(of: $0) }, action: report)
                // Re-run the reader on a rotation the geometry pass missed: a changed id rebuilds the
                // modifier, which re-measures and reports the band the new orientation gives.
                .id(interfaceWidth)
        } else {
            content
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { report(Self.band(of: proxy)) }
                            .onChange(of: proxy.size) { _ in report(Self.band(of: proxy)) }
                    }
                )
                .id(interfaceWidth)
        }
    }

    /// The pager's band: its frame. (Measured 2026-10-12 on the 13-inch iPad: in a split view this
    /// proxy's `safeAreaInsets.leading` is the WHOLE sidebar column, not the floating sidebar's overlap,
    /// so it must not be subtracted here.)
    private static func band(of proxy: GeometryProxy) -> CGSize {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-pageFitLog") {
            let frame = proxy.frame(in: .global)
            NSLog("PAGEFIT pager geo %.1fx%.1f global x=%.1f...%.1f safe l=%.1f r=%.1f",
                  proxy.size.width, proxy.size.height, frame.minX, frame.maxX,
                  proxy.safeAreaInsets.leading, proxy.safeAreaInsets.trailing)
        }
        #endif
        return proxy.size
    }
}

/// See the reader's `.modifier(ReaderSidebarClearance())`. The pad idiom only: a phone has no sidebar,
/// and its landscape housing is `readerLandscapeWidth`'s.
///
/// Measured in UIKit, not SwiftUI: in an iPadOS 26 split view the detail column is the whole window
/// with the floating sidebar's width (330 pt on the 13-inch) as its leading safe-area inset, and the
/// SwiftUI layout under it settles on a stale mid-animation geometry (a root 12 pt wider than the
/// window with an inset 11 pt short of the sidebar's edge) that a GeometryReader faithfully reports
/// (`.ignoresSafeArea` + `safeAreaInsets` padded nothing and spread the pager under the sidebar).
/// UIKit's own safe-area propagation knows the truth: the probe's `safeAreaInsets` say how far it
/// lies under the sidebar, and its frame against the window says how far it runs past the edge. The
/// reader pads itself by exactly those, measured on the frame OUTSIDE the padding (the probe is the
/// padded view's background), so the pads never feed back into their own measurement. Zero on an
/// iPad without a split (Slide Over, Stage Manager's compact windows) and in a Mac window that fits.
private struct ReaderSidebarClearance: ViewModifier {
    private static let applies: Bool = UIDevice.current.userInterfaceIdiom != .phone
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var clearance = SidebarClearance()

    func body(content: Content) -> some View {
        if Self.applies {
            content
                .padding(.leading, layoutDirection == .rightToLeft ? clearance.right : clearance.left)
                .padding(.trailing, layoutDirection == .rightToLeft ? clearance.left : clearance.right)
                .background(SidebarClearanceProbe { measured in
                    if measured != clearance { clearance = measured }
                })
        } else {
            content
        }
    }
}

/// How far a view lies under the window's unsafe region on each side, in points, rounded.
private struct SidebarClearance: Equatable {
    var left: CGFloat = 0
    var right: CGFloat = 0
}

/// See `ReaderSidebarClearance`. Inert: no size of its own, no touches.
private struct SidebarClearanceProbe: UIViewRepresentable {
    let report: (SidebarClearance) -> Void

    final class ProbeView: UIView {
        var report: (SidebarClearance) -> Void = { _ in }
        private var last: SidebarClearance?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            measure()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            measure()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            measure()
        }

        private func measure() {
            guard let window else { return }
            let frame = convert(bounds, to: window)
            // Under the sidebar (or any leading inset): UIKit hands every view the part of its
            // ancestors' safe-area inset that overlaps it. Past the window's edge: no inset says so,
            // the frame does.
            let left = max(safeAreaInsets.left, -frame.minX, 0).rounded()
            let right = max(safeAreaInsets.right, frame.maxX - window.bounds.width, 0).rounded()
            let measured = SidebarClearance(left: left, right: right)
            guard measured != last else { return }
            last = measured
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-pageFitLog") {
                NSLog("PAGEFIT clearance left=%.0f right=%.0f (frame x=%.1f...%.1f window=%.1f safe l=%.1f r=%.1f)",
                      left, right, frame.minX, frame.maxX, window.bounds.width, safeAreaInsets.left, safeAreaInsets.right)
            }
            #endif
            // Off the layout pass: a state write during it is the "modifying state during view
            // update" fault.
            DispatchQueue.main.async { [report] in report(measured) }
        }
    }

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.report = report
        return view
    }

    func updateUIView(_ view: ProbeView, context: Context) {
        view.report = report
    }
}

private final class MushafPagerBandBox {
    var size: CGSize = .zero
    /// The band the pager had just before a chrome change it takes in ONE step (the fold, the find bar,
    /// the mini player, select mode), which change it was, and when, until the pager reports the band it
    /// lands on (`updatePagerSize`). Nil otherwise. The time is what lets a report tell a landing from an
    /// unrelated size change that arrives long after: a change whose room sat inside a FOLDED band moved
    /// nothing, so its note would otherwise wait here for the next rotation or unfold and teach that pair.
    var bandBeforeJump: (size: CGSize, kind: MushafChromeJump, at: CFTimeInterval)?
    /// The last such change, for a moment after it lands: a change can settle a point further on its
    /// next report, and that second report is where the page actually rests, so it is the twin that has
    /// to be learned. The find field did exactly this (401 then 400 on the 17 Pro, focusing made it a
    /// point taller) until its height was fixed (`findFieldHeight`); this keeps any other such settle
    /// from teaching a twin the page never rests at.
    var recentJump: (from: CGSize, kind: MushafChromeJump, at: CFTimeInterval)?
    /// Bumped by every fold and every find-bar open or close: a change's delayed second half (the room
    /// going once the chrome has faded) checks it, so a quicker tap that overtook it wins.
    var foldGeneration = 0
    var findGeneration = 0
    /// The mini player's changes (mounting, leaving, small / big) share one counter: a stop that lands
    /// mid-expand must win over the expand's delayed half, and the other way round.
    var playerGeneration = 0
    var selectGeneration = 0
    /// Bumped by every programmatic turn (`turnPage`), every page change, and a find step that settles
    /// on the page already showing: a turn still waiting on its landing page's render checks it, so a
    /// newer turn, a swipe or such a step overtakes it. Checking only "not on that page yet" let an
    /// overtaken turn land anyway: the find bar stepping down to a cold page and back up to a match on
    /// this one slid the reader to the cold page with no match lit, and over the facsimile (every turn
    /// waits out the render's 0.4 s) the left then the right arrow went forward one and back two.
    var turnGeneration = 0
    /// The page the latest programmatic turn is headed for, with its generation, while it waits: the
    /// next arrow press steps on from there, not from the page it is about to leave.
    var turnTarget: (index: Int, generation: Int)?
    /// The page the reader OPENED on, until it turns away from it: the one page whose render is made
    /// before its first frame instead of behind a spinner (`MushafPageRenderCache.renderNow`).
    var openingIndex: Int?
}

/// The chrome changes the pager takes in one step, each with its own learned twin geometry
/// (`MushafPageRenderCache.noteTwins`): the fold, the find bar, the mini player mounting or leaving
/// (`player`), the mini player switching between its small and big card (`playerSize`). `select` was
/// select mode's bulk-action bar replacing the controls row; since 2026-11-25 that swap keeps the band
/// (`SurahPageReader.applySelecting`), so nothing notes it any more. The case stays for the twins it
/// stored on devices before that.
enum MushafChromeJump: CaseIterable {
    case fold, find, player, playerSize, select

    /// For the fit trace and the twin stores' defaults keys.
    var label: String {
        switch self {
        case .fold: return "fold"
        case .find: return "find"
        case .player: return "player"
        case .playerSize: return "playerSize"
        case .select: return "select"
        }
    }

    /// `mushaf.foldTwins`, `mushaf.findTwins`, ... (device-only in `CloudManifest`: this screen's geometry).
    var twinsDefaultsKey: String { "mushaf.\(label)Twins" }

    /// Whether `MushafPageRenderCache.prewarm` fits the visible page for this change's twin ahead of
    /// time. Select mode is rare (a title-menu action), so its landing is learned and marked settled but
    /// not kept warm: its first frames show the clipped fallback for one fit instead.
    var isPrewarmed: Bool { self != .select }
}

/// Page-mode chrome that LEAVES fades out where it stands before its room goes; chrome that ARRIVES
/// fades into a room the page has already left (`SurahPageReader.applyBarsCollapsed`, `showFindBar`).
/// File scope: the reader is generic and cannot hold static stored constants.
private let mushafChromeFadeOut: Double = 0.14
private let mushafChromeFadeIn: Double = 0.2

/// The page pill's percentages in the Arabic interface ("٧٪"): the locale's digits and sign, where a
/// "7%" glued to Arabic text read as "%7".
private let mushafPercentFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .percent
    formatter.maximumFractionDigits = 0
    return formatter
}()

/// No animation at all, for the one-step half of a chrome change: the pager and every page in it take
/// the new band at once, whatever transaction the tap that caused it was in.
private var mushafStillTransaction: Transaction {
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    return transaction
}

struct SurahPageReader<Controls: View>: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    /// Playback STATE comes from the coalesced `NowPlayingState` (one publish per main-queue turn, only
    /// when a read field changed); the raw player published five or six times per ayah advance and each
    /// re-ran this reader and every mounted page (Phase 10.4). Actions stay on the un-observed player.
    @ObservedObject private var nowPlaying = QuranPlayer.shared.nowPlaying
    private var quranPlayer: QuranPlayer { .shared }

    /// The surah the reader was opened from, and the ayah within it (a bookmark, a search hit, last-read).
    /// Together they decide the starting page; after that the reader is no longer bound to this surah.
    let surah: Surah
    var initialAyah: Int?
    /// Bumped by the parent on every in-place surah navigation. The `surah.id` onChange alone can't
    /// re-seed when the picked surah EQUALS the prop (after the reader paged away from it) - the token
    /// change is what forces the jump then.
    var jumpToken: Int = 0
    /// Whether the current `jumpToken` re-seed should TURN the page (animated, like a swipe) instead of
    /// swapping the index. Playback-driven jumps ("go to what's playing") turn; a surah/search jump - which
    /// is a deliberate "take me there now" - stays instant.
    /// Fires ONLY when the visible page's top surah actually changes, so the navigation title can follow the
    /// reader across surah boundaries instead of naming the surah it was opened from forever. Page turns
    /// WITHIN one surah report nothing at all - see `reportSurah`.
    var onSurahChange: ((Surah) -> Void)?
    /// Fires with the first surah + ayah of the page on screen. That's the anchor the list reader opens at
    /// when the user switches back out of page mode.
    var onPageAnchor: ((Int, Int) -> Void)?
    /// The shared attention-highlight, so a marked ayah survives a switch to/from the list reader.
    @Binding var highlightedAyah: HighlightedAyahRef?
    /// Whether the in-page find bar is open (toggled by the search button in the parent's bottom bar).
    @Binding var searchActive: Bool
    /// Mirrors the fold out to the host, which owns the navigation bar.
    ///
    /// HELD FALSE since 2026-10-05: the navigation bar NEVER folds. It carries the surah name, the
    /// settings gear and - the reason this changed - the BACK BUTTON, which folded was the only way out
    /// of the reader ("also show the top wht the surah name and the butotns and the back button cause
    /// tahts the only way to get out"). Folding it left unfolding as the single escape from a screen whose
    /// only other gesture, a tap on the page, is already the ayah mark. That is the same stranding the
    /// root tab bar was fixed for twice (see `MushafRootTabBarHidden`), one layer up.
    ///
    /// Kept as a binding rather than deleted: the host still owns the bar, and the reader's `.onDisappear`
    /// safety net that clears it is what stops the bars arriving "chopped" on a swipe-back. Supersedes the
    /// same morning's "it gets rid of the top bar and the liquid glass tab bar" for the TOP bar only; the
    /// tab bar still folds, because the chevron that hid it stays on screen to bring it back.
    @Binding var chromeCollapsed: Bool
    /// The search-arrival snippet: the ayah the navigation targeted plus the term that matched it. The
    /// page colors the matched substring in accent until the reader's first touch clears it.
    var arrivalHighlight: (ref: HighlightedAyahRef, term: String, words: [Int])? = nil
    var onClearArrival: (() -> Void)? = nil
    /// Multi-select (parent-owned): while on, taps toggle ayahs instead of marking them. Keyed by
    /// (surah, ayah) and NOT cleared on a page turn, so a selection can be built across several pages -
    /// including across a surah boundary, which a page routinely straddles.
    var isSelecting: Bool = false
    var selectedAyahs: Set<HighlightedAyahRef> = []
    var onToggleSelection: ((Int, Int) -> Void)? = nil
    /// A hold in select mode: the run from the ayah checked last through the held one, whatever
    /// pages lie between (`SurahView.extendSelection`).
    var onExtendSelection: ((Int, Int) -> Void)? = nil
    /// Fires on a real page turn (not the initial seed) - the parent clears its selections and snippet.
    var onPageTurned: (() -> Void)? = nil
    /// Every ayah on screen, in reading order (the page, or both pages of a spread), reported with the
    /// anchor: select mode's Select All covers these (Abu, 2026-11-29: "Select all in page mode should
    /// only select the whole page"). Called before `onPageAnchor`, whose write re-renders the host.
    var onScreenAyahs: (([HighlightedAyahRef]) -> Void)? = nil
    /// Ask the HOST (`SurahView`) to present a sheet for an ayah on the page. A page NEVER presents a
    /// sheet of its own: a mushaf page is mounted only while it sits inside the pager's window, and
    /// unmounting the view that owns a live `.sheet` dismisses that sheet. Every sheet a page used to
    /// present itself - the actions sheet, tafsir and the other secondaries, the word cards - could
    /// therefore vanish on a page turn, including the automatic turn that follows the recitation. The
    /// host outlives every page, exactly as it does for the list rows (`AyahRow.onRequestSheet`, Phase 5
    /// step 6). See `Docs/Quran/Page Mode Sheet Ownership.md`.
    var onRequestSheet: ((AyahRowSheetKind, Surah, Ayah) -> Void)? = nil
    /// The ayah whose ACTIONS sheet the host has up, if any: the page keeps it tinted while the sheet is
    /// open. It used to read the page's own sheet state; the host owns that state now.
    var actionsSheetAyah: HighlightedAyahRef? = nil
    /// Opens the reciter picker (the parent owns the sheet). Page mode had no way to change reciter
    /// without leaving to list mode; the footer play menu offers it through this hook.
    var onChooseReciter: (() -> Void)? = nil
    /// Opens the Choose Surah picker (the parent owns the sheet). A tap anywhere on the footer's
    /// Surah/Juz info pill - outside the page/juz jump buttons - goes here, so the pill that names
    /// the position is also the way to jump to a different surah.
    var onChooseSurah: (() -> Void)? = nil
    /// Opens the custom-range sheet for the surah the footer is showing. The parent owns the sheet; the
    /// play menu (`SurahPlaybackMenuItems`) offers it, as the list reader's does.
    var onPlayCustomRange: (() -> Void)? = nil
    /// The optional tajweed/qiraah controls and the mini player. The reader owns the ordering: these sit
    /// ABOVE the page-navigation footer, which is applied last so it stays pinned at the very bottom.
    /// It asks for them by part (`PageReaderControlsPart`): a wide reader lays the mini player across
    /// its whole width and the rest beside the footer.
    /// Whether the controls row carries BOTH flanking controls (the legend and the riwayah picker)
    /// beside its search button, so the footer should leave it more room (`wideFooterWidth`). Only the
    /// host knows which of them apply to the page on screen.
    var controlsRowIsCrowded: Bool = false

    @ViewBuilder var bottomControls: (PageReaderControlsPart) -> Controls


    @Environment(\.layoutDirection) private var layoutDirection

    /// Which jump-to picker is unfolded above the footer, if any.
    enum PickerTarget { case page, juz }

    @State private var pageIndex = 0
    @State private var didSetInitialPage = false
    /// The reader's own width, for the wide-layout bottom bars (see `bottomBars`).
    @State private var readerWidth: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Compact height (a phone in landscape): the find bar folds to one row (`pageFindBar`).
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// Whether the band the PAGER gets (the reader minus every bar) is wide enough for two pages side by
    /// side (`spreadActive`). The ONLY part of that band the body reads, so it is the only part held as
    /// state: the band itself moves on every frame of an animated chrome change (the bars folding, the
    /// mini player mounting), and holding it in state re-ran this whole reader once per frame.
    @State private var spreadRuleMet = false
    /// The pager's band as last measured, for `updatePagerSize` to drop repeats. A reference, so the
    /// per-frame writes during a fold re-render nothing.
    @State private var pagerBand = MushafPagerBandBox()
    /// The page the last turn LEFT, so the ring can be ordered ahead of the direction of travel.
    @State private var previousPageIndex = -1
    /// The surah named by the pinned header at the top of the reader, and the ONLY thing that decides when
    /// the header (and the parent's toolbar title) re-renders. It is written by `reportSurah` and only when
    /// the position's surah actually changes, so paging within one surah leaves it - and the header - alone.
    /// The position's surah: the one a navigation landed on, else the page's top surah (see
    /// `MushafPagination.readingPosition`).
    @State private var headerSurah: Surah?
    /// The header's own surah-info sheet - and the one a surah heading tapped in the page TEXT opens
    /// (`MushafPageContent.onShowSurahInfo`). Reader-level, not page-level: the header no longer lives
    /// inside a page, and a page must not own a sheet at all, or a page turn tears it down.
    @State private var headerInfoSurah: Surah?
    /// The reading position on the page on screen - the (surah, ayah) a navigation landed on, else the
    /// page's first row - which a repagination re-seeds to and the parent lands a mode switch on.
    @State private var currentAnchor: (surahID: Int, ayahID: Int)?
    /// That page's NUMBER, which a repagination re-seeds to first (see `reseedAfterRepagination`).
    @State private var currentAnchorPage: Int?
    /// The landing the next `.onChange(of: pageIndex)` reports the position from, when the page it is bound
    /// to is the one that arrives: the surah and ayah a seed, an in-place swap or a repagination named.
    /// Armed by them before they move the index, consumed (cleared) by the first index change after,
    /// whatever page that is - a swipe that beats the turn reads its own page's first row, and a landing
    /// is never applied to a page it was not bound to. Without it the position was always the page's
    /// first row, which for the 58 surahs that open partway down a page is the surah BEFORE the one
    /// just navigated to (the title, header, last read and the list-mode landing all said so).
    @State private var pendingLanding: MushafPageLanding?
    /// Set when `pageIndex` is about to be moved PROGRAMMATICALLY (initial seed, in-place surah swap),
    /// consumed by the next `.onChange(of: pageIndex)`. The `didSetInitialPage` flag alone can't tell the
    /// seed from a real page turn - `.onAppear` finishes (flag already true) before the seed's `onChange`
    /// is delivered, so the seed used to be treated as a turn and wiped the arrival highlight (the reason
    /// opening "5:6" in page mode showed no selection).
    @State private var suppressNextPageTurnClear = false
    @State private var activePicker: PickerTarget?
    @State private var pagePickerSelection = 0
    /// The page wheel's row count for as long as it is open. The wheel's rows must not follow the live
    /// pagination: a Mac window resize (the spread flips, the count halves) or a qiraah switch while
    /// the wheel is still spinning rebuilt the picker with fewer rows, and when the spin ended UIKit
    /// reported the old row to SwiftUI's picker coordinator, which indexed its options out of range
    /// (`CoreCoordinator.pickerView(_:didSelectRow:)`, Index out of range; the Mac stress walk,
    /// 2026-10-12). Seeded where the wheel is opened (the jump buttons' `seed`, the script hook) and
    /// again when it appears; the commit clamps against the live pages anyway.
    @State private var pickerPageCount = 0
    /// The wheel's rows: the pinned count, or the live one for a first frame that beat the seeding
    /// (a 0 here built a one-row wheel under a selection it did not hold, "Page 1" for a frame, and
    /// then a 1-to-604 row rebuild: the very mismatch the pin exists to avoid).
    private func pickerRowCount(_ pages: [MushafPage]) -> Int { pickerPageCount > 0 ? pickerPageCount : max(pages.count, 1) }
    @State private var juzPickerSelection = 1
    /// Bottom chrome folded away for a taller page (task: "collapse the bottom and bring it back").
    /// It folds the pinned surah header too - collapsed means the PAGE, nothing else.
    ///
    /// PERSISTED (Abu, 2026-09-19: "for collapsed in page make that app storage dont always reset", and
    /// again on 2026-12-21, after it had been session state from 2026-10-07): a reader who wants the
    /// whole screen for the mushaf should not have to fold it on every open. It is stored like any
    /// standing preference: read here when the reader opens, written back by `setBarsCollapsed`.
    ///
    /// Plain state that SEEDS from the stored preference, not the `@AppStorage` value itself
    /// (2026-09-23). Folded straight off `@AppStorage`, the fold never animated: the bars popped in one
    /// frame. On state the header and bars animate; the pager itself deliberately does not (it takes
    /// the new band in one step, see `applyBarsCollapsed`).
    ///
    /// `-mushafCollapseBars` (DEBUG) forces it collapsed for headless screenshots on the state alone, so a
    /// screenshot run never writes the user's real preference.
    @State private var bottomBarsCollapsed = mushafOpensCollapsed
    /// The header and bars' OPACITY, held apart from their room (`bottomBarsCollapsed` is the room): a
    /// fold fades the chrome out first and only then takes its room away, an unfold gives the room back
    /// first and then fades the chrome into it (`applyBarsCollapsed`). It flips at the tap, so it is
    /// also the fold's intent, which the chevron shows.
    ///
    /// Kept as a SEPARATE state from the room even though Save 1 had only one: the split is what makes a
    /// fold one ordered band change instead of a pop, and collapsing the two back together would undo
    /// the page-refit work it was introduced for ([[page-mode-chrome-bands]]).
    @State private var barsFaded = mushafOpensCollapsed
    /// The typed-number fast path: a number pad in a popover at the button that asked for it
    /// (`TypedJumpCard`), for jumping without scrolling the wheel. Not an inline field, because the whole
    /// reader ignores the keyboard inset by design (the page must never resize), so a field at the bottom
    /// would be covered by the keyboard it raises; the popover keeps clear of the keyboard by itself. It
    /// was an alert in the middle of the screen until Abu asked for every prompt to come out of the
    /// thing it is about (2026-12-12).
    @State private var showTypedJump = false
    @State private var typedJumpText = ""
    /// The page geometry captured as the jump picker OPENS; the wheel's predictive warms compose at
    /// THIS geometry. It dates from when the picker sat in the bottom inset and shrank the live page
    /// (fits at the shrunken height all near-missed once it closed). The picker is an overlay now and
    /// the page keeps its height, so this equals the live geometry unless something else (the mini
    /// player mounting) moves the inset while the wheel is open - the case it still covers.
    @State private var pickerBaseGeometry: (width: CGFloat, height: CGFloat)?

    // In-page find: the query, and which of the current matches is active.
    @State private var pageSearchText = ""
    /// The find bar's filter buttons (Match, Words, Without, Search In). This find only, never saved.
    @State private var findFilters = QuranSearchFilters.readerSession()
    @State private var showFindFilterSheet = false
    @State private var currentMatchIndex = 0
    @FocusState private var pageSearchFocused: Bool
    /// The find field's height, fixed (see `pageFindBar`), and scaled with the body text it holds.
    @ScaledMetric(relativeTo: .body) private var findFieldHeight: CGFloat = 22
    /// The find bar's room at the top (layout) and its opacity, split like the fold's (`barsFaded`):
    /// opening gives the page its band in one step and then fades the bar in, closing fades the bar out
    /// and then takes its room away (`showFindBar`, `hideFindBar`). `searchActive` is the intent.
    @State private var findBarRoom = false
    @State private var findBarVisible = false
    /// Non-nil when the find has been widened from THIS PAGE to a whole surah - it holds which surah, captured
    /// when the reader asked for it. Captured rather than re-read from the visible page, because widening then
    /// stepping through the matches turns pages, which would otherwise keep moving the target underfoot.
    @State private var findSurahID: Int?
    /// The find reaches the whole Quran (`MushafFindScope.quran`): every match in the mushaf, stepped
    /// through in place as a surah's are. Like the surah scope it is this search's alone, and the
    /// find reopens on the page.
    @State private var findWide = false
    /// What the whole-Quran engines last answered for the find (`landWideFind`): the Quran scope's
    /// matches, or under Root every scope's.
    @State private var wideFind = MushafWideFind()
    /// What the corpus knows of the typed Arabic words' roots: the Word | Root switch is offered on them.
    @State private var findRoots: QuranRankedSearch.Outcome?

    /// The mini player's ROOM in the bottom band and its OPACITY, split like the fold's and the find bar's
    /// (`barsFaded`, `findBarVisible`), with playback itself (`playerActive`) as the intent. Playback
    /// starting gives the bar its room in one step - the page switches to its layout for the shorter band
    /// at once, normally fitted already (`MushafPageRenderCache.noteTwins`, kind `.player`) - and then
    /// fades the bar into it; playback stopping fades the bar out where it stands and only then takes its
    /// room away (`applyPlayerRoom`).
    ///
    /// Until 2026-10-11 the host inserted the bar itself, with an opacity transition, and the reader
    /// learned nothing from it: the band it landed on had never been fitted and counted as unsettled, so
    /// every start of playback showed the page SCALED to about 80% in a narrow column for the 220 ms
    /// settle debounce plus the fit, then cut to its refit (Abu: "now playing view showing up and then
    /// ugly shrinks the page for a second before fitting in"; recorded at 60 fps, 0.3 s on the simulator).
    /// Seeded from the player, so a reader opened mid-recitation mounts with its bar in place.
    @State private var playerRoom = QuranPlayer.shared.nowPlaying.isPlaying || QuranPlayer.shared.nowPlaying.isPaused
    @State private var playerVisible = QuranPlayer.shared.nowPlaying.isPlaying || QuranPlayer.shared.nowPlaying.isPaused
    /// The SIZE the bar has room for (small or the big card): `settings.nowPlayingExpanded` is the intent,
    /// and this follows it a beat late so the card can fade out at its old size, snap to the new one in a
    /// still transaction (the page switching with it, kind `.playerSize`) and fade back in
    /// (`applyPlayerExpanded`). The card's own size animation is off in page mode (`NowPlayingView`'s
    /// `expanded` override): animated, its height swept the band and the page rode the sweep scaled.
    @State private var playerExpandedRoom = Settings.shared.nowPlayingExpanded
    /// Select mode's bar in the controls row's place: `isSelecting` is the host's intent, this is the
    /// swap itself, made the same ordered way (`applySelecting`). The bar takes the row's own size,
    /// so the band and the page stay put. `selectVisible` is the row's opacity through the swap.
    @State private var selectRoom = false
    @State private var selectVisible = true
    /// The player band's height, FROZEN per mount and size (`playerBand`): measured once when the card
    /// lands and held until its room goes, its size changes or its lines change (`applyPlayerLines`),
    /// so nothing else the card does to its own content can move the band. It needed this: the big
    /// card hid its progress bar the moment the player was torn down (`transportRowWithProgress`,
    /// `if total > 0`; it keeps the bar's slot now), 9 pt before the state the reader watches flips, so
    /// the band reported a height the page never rests at (432 then 526 on the 17 Pro), the page
    /// bounced under the fading card, and the pair learned on a stop was off by it.
    private struct PlayerBandFreeze: Equatable {
        let singleRow: Bool
        let expanded: Bool
        let height: CGFloat
    }
    @State private var playerBandFreeze: PlayerBandFreeze?
    /// The card's lines (`NowPlayingView.TitleLines`) as the band was last made for them. When the live
    /// lines differ while the bar is up, the band is measured again (`applyPlayerLines`): the freeze
    /// above held the old height, and a range started over a recitation already playing squeezed its
    /// four lines into the two-line card's room (2026-11-21).
    @State private var playerLines = NowPlayingView.titleLines(QuranPlayer.shared.nowPlaying)

    /// How far the find reaches now (`MushafFindScope`).
    private var findScope: MushafFindScope {
        findWide ? .quran : (findSurahID != nil ? .surah : .page)
    }

    /// The ayahs matching the find query in the scope in force, in reading order.
    private func matchesOnPage(_ pages: [MushafPage]) -> [MushafFindMatch] {
        matches(in: pages, scope: findScope, surahID: findSurahID)
    }

    /// The same for any scope, which is how the card counts all three. The page and the surah are
    /// folded here, from the text on screen (`scannedMatches`). The whole Quran, and every scope of
    /// a Root search, come from the engines the Quran tab runs (`wideMatches`).
    private func matches(in pages: [MushafPage], scope: MushafFindScope, surahID: Int?) -> [MushafFindMatch] {
        guard pages.indices.contains(pageIndex) else { return [] }
        let compiled = findFilters.compile(pageSearchText)
        if compiled.root != nil || scope == .quran {
            return wideMatches(in: pages, scope: scope, surahID: surahID)
        }
        return scannedMatches(in: pages, compiled: compiled, surahID: scope == .surah ? surahID : nil)
    }

    /// What the find asks the whole-Quran engines for the text and filters in hand.
    private func wideFindAsk() -> MushafWideAsk {
        guard searchActive || findBarRoom else { return MushafWideAsk() }
        let compiled = findFilters.compile(pageSearchText)
        guard !compiled.navigation.isEmpty else { return MushafWideAsk() }
        let arabic = compiled.semantic.containsArabicLetters
        var ask = MushafWideAsk()
        ask.riwayah = settings.displayQiraahForArabic ?? ""
        if let root = compiled.root {
            ask.words = root
            ask.byRoot = true
            ask.anyWord = findFilters.combine == .anyWord
            ask.without = findFilters.excluded
        } else {
            ask.words = arabic ? compiled.semantic : ""
            // The Quran scope's matches, and its count on the switch. Simple Mode has no Quran
            // scope (`.findWholeQuran`), so it asks for no scan.
            if !settings.hides(.findWholeQuran) {
                ask.term = compiled.exact
                ask.lane = arabic ? .all : findFilters.lane
                ask.letters = findFilters.letters(for: pageSearchText)
            }
        }
        return ask
    }

    /// True while the scope in force waits on the engines for the text now in the field: the list
    /// in hand answers an older text, so the find shows it and acts on nothing until the new one lands.
    private var widePending: Bool {
        let compiled = findFilters.compile(pageSearchText)
        guard compiled.root != nil || findScope == .quran else { return false }
        return wideFind.ask != wideFindAsk()
    }

    /// Asks the engines and lands their answer (`.task(id:)`: a newer ask cancels this one).
    /// Debounced like the Quran tab's own search. When the scope in force reads the answer, the
    /// find takes its first match from it, as it does for newly typed text.
    @MainActor
    private func landWideFind(_ ask: MushafWideAsk, pages: [MushafPage]) async {
        guard !ask.isEmpty else {
            if findRoots != nil { findRoots = nil }
            if !wideFind.ask.isEmpty || !wideFind.refs.isEmpty { wideFind = MushafWideFind(stamp: wideFind.stamp + 1) }
            return
        }
        try? await Task.sleep(nanoseconds: 150_000_000)
        guard !Task.isCancelled else { return }
        var answer = MushafWideFind(ask: ask, stamp: wideFind.stamp + 1)
        var roots: QuranRankedSearch.Outcome?
        if ask.byRoot {
            guard let outcome = await ReaderQuranSearch.roots(ask.words, filters: findFilters) else { return }
            answer.refs = outcome.hits.map { HighlightedAyahRef(surahID: $0.surah, ayahID: $0.ayah) }
            for hit in outcome.hits {
                if let places = outcome.rowWords[hit.id] {
                    answer.words[QuranSearchScope.key(surah: hit.surah, ayah: hit.ayah)] = places
                }
            }
            roots = outcome
        } else {
            if !ask.term.isEmpty {
                answer.refs = await ReaderQuranSearch.scan(ask.term, lane: ask.lane, letters: ask.letters)
                    .map { HighlightedAyahRef(surahID: $0.surah, ayahID: $0.ayah) }
            }
            if !ask.words.isEmpty { roots = await ReaderQuranSearch.typedRoots(ask.words) }
        }
        guard !Task.isCancelled, ask == wideFindAsk() else { return }
        answer.stamp = wideFind.stamp + 1
        findRoots = roots
        wideFind = answer
        if ask.byRoot || findScope == .quran {
            // After this update: the match list reads the answer just stored.
            DispatchQueue.main.async { syncMatch(pages: pages, resetIndex: true) }
        }
    }

    /// The engines' matches (`wideFind`), cut to the scope: the whole Quran as it stands, the surah
    /// by its number, the page by the pages on screen. Each carries the page it starts on.
    private func wideMatches(in pages: [MushafPage], scope: MushafFindScope, surahID: Int?) -> [MushafFindMatch] {
        guard !wideFind.refs.isEmpty else { return [] }
        let onScreen = visiblePageIndices(around: pageIndex, in: pages)
        let scopeKey: String
        switch scope {
        case .quran: scopeKey = "quran"
        case .surah: scopeKey = "surah\(surahID ?? 0)"
        case .page: scopeKey = "page\(onScreen.map(String.init).joined(separator: "+"))"
        }
        let memoKey = "wide\(wideFind.stamp)|\(scopeKey)|\(pages[0].paginationKey)|\(pages.count)"
        if let kept = PageFindMemo.matches[memoKey] { return kept }
        let pageOf = MushafPagination.ayahPages(pages)
        var result: [MushafFindMatch] = []
        for ref in wideFind.refs {
            if scope == .surah, ref.surahID != surahID { continue }
            guard let index = pageOf[QuranSearchScope.key(surah: ref.surahID, ayah: ref.ayahID)] else { continue }
            if scope == .page, !onScreen.contains(index) { continue }
            result.append(MushafFindMatch(pageIndex: index, ref: ref))
        }
        PageFindMemo.keep(result, for: memoKey)
        return result
    }

    /// The ayahs matching the find query, in reading order - on the visible page, or across one whole
    /// surah (`surahID`). Matching is diacritic-insensitive over Arabic +
    /// transliteration + both English translations, so it finds the ayah whatever the page is showing.
    /// Memoized by (scope, page, folded query, qiraah): the body evaluates this on EVERY re-render while the
    /// find bar is open (including each recitation tick - the reader observes the player), and `syncMatch` /
    /// `goToMatch` ask again per event. The fold runs once per scope+page+query; every repeat is a hit.
    private func scannedMatches(in pages: [MushafPage], compiled: QuranSearchFilters.Compiled,
                                surahID findSurahID: Int?) -> [MushafFindMatch] {
        // The filter buttons compile into the query; typed operator symbols are dropped on the way.
        let query = settings.cleanSearch(compiled.navigation, whitespace: true)
            .removingArabicDiacriticsAndSigns
        guard !query.isEmpty, pages.indices.contains(pageIndex) else { return [] }
        let booleanQuery = QuranBooleanQuery(compiled.exact)
        // Search In: a Latin query reads one lane alone.
        let lane = compiled.navigation.containsArabicLetters ? .all : findFilters.lane
        // Vocative-joined twin ("يا نساء" → "يانساء") tried alongside the typed form - the mushaf glues
        // يا onto the word it calls, so the spaced typing alone can never substring-match.
        let joinedQuery: String? = {
            let joined = query.joiningVocativeYaForSearch
            return joined == query ? nil : joined
        }()
        // The mushaf's own spelling of its waw nouns (الزكاة is ٱلزَّكَوٰةَ on the page), tried beside
        // the typed one (`SearchFoldTables.mushafReading`).
        let mushafQuery = SearchFoldTables.mushafReading(ofFolded: query)
        // A typed hamza means it: without this, نساء and نسى fold alike and يانساء found يَنسَىٰ.
        let hamzaFilter = Settings.HamzaPrecisionFilter(query: pageSearchText)
        // Exact Letters: what the ayah's own text has to hold as typed (`SearchLetters`).
        let letters = findFilters.letters(for: pageSearchText)

        // The hamza-preserving fold goes in the key too: `query` has the hamza folded AWAY, so ينساء and
        // ينسا produce the same `query` while now yielding different results - one key, two answers.
        // The page index is part of the key ONLY for a page-scoped find. A surah-wide result doesn't depend
        // on which page is showing - and stepping through its matches TURNS pages, so keying on the page
        // there re-folded the entire surah (48 pages for al-Baqarah) on every single step.
        // A spread's "this page" is both pages on screen, and the key names the mode with them.
        let onScreen = visiblePageIndices(around: pageIndex, in: pages)
        let scopeKey = findSurahID.map { "surah\($0)" } ?? "page\(onScreen.map(String.init).joined(separator: "+"))"
        let memoKey = "\(scopeKey)|\(settings.displayQiraahForArabic ?? "")|\(query)|\(compiled.exact)|\(lane.rawValue)|"
            + "\(settings.quranTranslationStamp)|"
            + (hamzaFilter != nil ? settings.cleanSearchKeepingHamza(pageSearchText, whitespace: true) : "")
            + (letters.map { "|letters" + $0.key + findFilters.excluded } ?? "")
        if let kept = PageFindMemo.matches[memoKey] { return kept }

        // Widened to a surah: every page that carries any of that surah, in page order. Otherwise just the
        // page on screen - the find bar's default, and what the reader gets before asking for more.
        let scanned: [Int] = {
            guard let findSurahID else { return onScreen }
            return pages.indices.filter { i in
                pages[i].segments.contains { $0.surah.id == findSurahID }
            }
        }()

        // The chosen translation in another language, searched with the English ones.
        let otherText = settings.otherTranslation?.text
        func otherMeaning(_ surah: Surah, _ ayah: Ayah) -> [String] {
            otherText?.text(surah: surah.id, ayah: ayah.id).map { [QuranTranslationText.withoutNoteMarks($0)] } ?? []
        }

        var result: [MushafFindMatch] = []
        for index in scanned {
          for segment in pages[index].segments where findSurahID == nil || segment.surah.id == findSurahID {
            for ayah in segment.ayahs {
                // RAW Arabic first: the global index folds the raw text too, so the dagger-alif lanes
                // ("يانسا" via dagger→ا, plus the dagger-dropped "ينسا"/"ابرهيم") match here exactly like
                // they do in the whole-Quran search. The clean text alone had the dagger pre-stripped,
                // which is why pasted Uthmani ("ٱسۡتَوَىٰ") and alif spellings used to miss on-page.
                let rawArabic = ayah.rawArabicText(surahId: segment.surah.id, qiraahOverride: settings.displayQiraahForArabic)
                let arabicSources = [
                    rawArabic,
                    rawArabic.removingDaggerAlifForSearch,
                    ayah.displayArabicText(surahId: segment.surah.id, clean: true, qiraahOverride: settings.displayQiraahForArabic)
                ]
                let sources: [String]
                switch lane {
                case .all: sources = arabicSources + [ayah.textTransliteration, ayah.textEnglishSaheeh, ayah.textEnglishMustafa] + otherMeaning(segment.surah, ayah)
                case .translation: sources = [ayah.textEnglishSaheeh, ayah.textEnglishMustafa] + otherMeaning(segment.surah, ayah)
                case .transliteration: sources = [ayah.textTransliteration, settings.foldedTransliterationForSearch(ayah.textTransliteration)]
                }
                let foldedSources = sources.map { settings.cleanSearch($0, whitespace: true).removingArabicDiacriticsAndSigns }
                let matched: Bool
                if let booleanQuery {
                    // A shaped query (Whole Word, All Words, Without...) reads the ayah as ONE text, so
                    // "every word" can find its words in different lanes and "without" sees them all.
                    let haystack = foldedSources.joined(separator: " ")
                    matched = booleanQuery.matches(
                        haystack: haystack,
                        tokens: QuranBooleanQuery.tokens(of: haystack),
                        hamzaLanes: { Settings.HamzaPrecisionFilter.corpusLanes(for: [rawArabic]) },
                        tashkeel: { QuranBooleanQuery.tashkeelBlob(rawArabic) },
                        exactEnglish: {
                            QuranBooleanQuery.exactPhraseBlob([ayah.textTransliteration, ayah.textEnglishSaheeh, ayah.textEnglishMustafa].joined(separator: " "))
                        }
                    )
                } else {
                    matched = foldedSources.contains { folded in
                        folded.contains(query) || (joinedQuery.map(folded.contains) ?? false)
                            || (mushafQuery.map(folded.contains) ?? false)
                    }
                }
                guard matched else { continue }
                // A hamza the reader actually typed has to be present in the ayah, not folded away.
                if let hamzaFilter, !hamzaFilter.matches(anyOf: [rawArabic]) { continue }
                if let letters, !letters.hold(in: letters.isArabic ? rawArabic : sources.joined(separator: " ")) { continue }
                result.append(MushafFindMatch(
                    pageIndex: index,
                    ref: HighlightedAyahRef(surahID: segment.surah.id, ayahID: ayah.id)
                ))
            }
          }
        }
        PageFindMemo.keep(result, for: memoKey)
        return result
    }

    /// Where to land when the reader opens: the page holding `initialAyah` of the surah we came from, else
    /// the page holding the last-read ayah, else that surah's first page.
    private func startingPageIndex(in pages: [MushafPage]) -> Int {
        startingPageIndex(in: pages, surahID: surah.id, ayahID: initialAyah)
    }

    /// The same, for a landing named explicitly (see the `ReseedKey` handler: an `onChange` action
    /// must not read the landing off `self`).
    private func startingPageIndex(in pages: [MushafPage], surahID: Int, ayahID: Int?) -> Int {
        MushafPagination.pageIndex(surahID: surahID, ayahID: landingAyah(surahID: surahID, ayahID: ayahID),
                                   in: pages) ?? 0
    }

    /// The ayah a landing resolves to: the one named, else the last-read ayah when it is in this surah.
    private func landingAyah(surahID: Int, ayahID: Int?) -> Int? {
        ayahID ?? (settings.lastReadSurah == surahID && settings.lastReadAyah > 0 ? settings.lastReadAyah : nil)
    }

    /// The landing for the page `startingPageIndex` picks, to report the position from (see `pendingLanding`).
    private func startingLanding(in pages: [MushafPage], surahID: Int, ayahID: Int?) -> MushafPageLanding {
        MushafPageLanding(pageIndex: startingPageIndex(in: pages, surahID: surahID, ayahID: ayahID),
                          surahID: surahID,
                          ayahID: landingAyah(surahID: surahID, ayahID: ayahID),
                          opensSurah: ayahID == nil)
    }

    /// Selects the first ayah of a surah that was opened from its top onto a page it shares with
    /// another surah (`MushafPagination.openingSelection`); nothing for any other landing, and nothing
    /// unless `index` is the page the landing was bound for. The selection is the reader's ordinary
    /// one: a tap on it, a tap elsewhere or a page turn clears it.
    private func selectSurahOpening(_ landing: MushafPageLanding?, on index: Int, in pages: [MushafPage]) {
        guard let landing, landing.opensSurah, landing.pageIndex == index, pages.indices.contains(index),
              let opening = MushafPagination.openingSelection(on: pages[index], surahID: landing.surahID) else { return }
        let mark = HighlightedAyahRef(surahID: opening.surahID, ayahID: opening.ayahID)
        // Only when it changes: the mark is the parent's state (see the page-turn clear below).
        if highlightedAyah != mark { highlightedAyah = mark }
    }

    // MARK: Two-page spread

    /// Whether the pager shows the mushaf as an open book, two pages side by side (Abu, 2026-09-21:
    /// "on mac/ipad if certain width/height aspect ratio support 2 pages rather than just 1").
    ///
    /// The rule is the PAGE AREA's shape and nothing else (Abu, 2026-09-26: "Only show 2 pages if
    /// horizontal (width is greater than height). So not just on mac/ipad. Also dimensions of the
    /// page not the whole device"): the band the pager gets, bars and header already taken out, opens
    /// the book when it is wider than it is tall, on every device. A phone or an iPad in landscape and
    /// a wide Mac window open it; anything portrait-shaped, a narrow split view or Stage Manager window
    /// included, shows one page. It used to also demand an 800 pt band, half of it at least 0.56 of its
    /// height, and never a phone, which kept a landscape iPhone and a squarish Mac window on one page.
    ///
    /// `pageIndex` stays a REAL page index in both modes (footer, find, last read and every jump
    /// read it as one). Only the pager differs: it mounts spreads, tagged by their leading page,
    /// behind `pagerSelection`.
    private var spreadActive: Bool {
        settings.mushafTwoPageSpread && spreadRuleMet
    }

    /// A measured width, clamped to the window. Across a rotation these readers deliver their last
    /// LANDSCAPE width LATE (Abu, 2026-10-07: the footer ran off the right edge after rotating back),
    /// and nothing on screen can be wider than the window, so an over-wide report belongs to the
    /// orientation we just left. The correct width arrives a pass later.
    fileprivate static func clampedToWindow(_ width: CGFloat) -> CGFloat {
        let window = windowWidth
        return window > 0 ? min(width, window) : width
    }

    /// The key window's width, for discarding a stale band from the other orientation. NOT
    /// `screen.bounds.width`, which is the physical panel and does not change on a rotation.
    fileprivate static var windowWidth: CGFloat {
        mushafWindowWidth()
    }

    /// The spread rule on a measured band (see `spreadActive`): wider than it is tall, in a window that
    /// is itself wider than tall. The window clause is from 2026-10-23: on a portrait 17 Pro the find bar
    /// took the band from 526 to 402 pt, exactly square, and the Now Playing bar under it to 280, so
    /// searching while listening opened the two-page book on a 402 pt wide screen (Abu: "makes it two
    /// pages on mobile and its just annoying"). "Horizontal" means the reader is turned sideways, never
    /// a page squeezed short by its own chrome. Inside a landscape window the band still decides, so a
    /// narrow split-view column stays one page.
    private static func spreadRule(_ band: CGSize) -> Bool {
        guard band.height > 0, band.width > band.height else { return false }
        guard let window = mushafKeyWindow()?.bounds, window.height > 0 else { return true }
        return window.width > window.height
    }

    /// The first page of the spread holding `index`: the ODD page, which sits on the right the way
    /// the Madinah print has it (al-Fatihah on the right facing the opening of al-Baqarah). Paired
    /// by page NUMBER, not index parity, so a pagination with a gap still pairs true neighbours.
    private func spreadLeading(_ index: Int, in pages: [MushafPage]) -> Int {
        guard spreadActive, pages.indices.contains(index), index > 0,
              pages[index].page % 2 == 0,
              pages[index - 1].page == pages[index].page - 1 else { return index }
        return index - 1
    }

    /// The left-hand (even) page facing the leading page at `leading`, if the book has one.
    private func spreadPartner(of leading: Int, in pages: [MushafPage]) -> Int? {
        guard spreadActive, pages.indices.contains(leading), pages.indices.contains(leading + 1),
              pages[leading].page % 2 == 1,
              pages[leading + 1].page == pages[leading].page + 1 else { return nil }
        return leading + 1
    }

    /// The page indices on screen, in reading order: the one page, or both pages of the spread.
    private func visiblePageIndices(around index: Int, in pages: [MushafPage]) -> [Int] {
        guard pages.indices.contains(index) else { return [] }
        let leading = spreadLeading(index, in: pages)
        return [leading] + (spreadPartner(of: leading, in: pages).map { [$0] } ?? [])
    }

    /// Whether `target` is the physical page right before or right after what is on screen.
    private func isNextToScreen(_ target: Int, onScreen: [Int]) -> Bool {
        guard let first = onScreen.first, let last = onScreen.last else { return false }
        return target == first - 1 || target == last + 1
    }

    /// The pager's selection. One page at a time it IS `$pageIndex`, untouched, so the phone pager
    /// keeps the exact binding its page-turn tuning was measured with. In a spread the pager's tags
    /// are leading pages: the getter names the spread holding `pageIndex`, and a swipe lands
    /// `pageIndex` on the new spread's first page (a write naming the spread already showing is
    /// dropped, so it cannot knock the reader off the second page of it).
    private func pagerSelection(in pages: [MushafPage]) -> Binding<Int> {
        guard spreadActive else { return $pageIndex }
        return Binding(
            get: { spreadLeading(pageIndex, in: pages) },
            set: { leading in
                #if DEBUG
                MushafPagerProbe.trace("select leading=\(leading) idx=\(pageIndex)")
                #endif
                guard leading != spreadLeading(pageIndex, in: pages) else { return }
                pageIndex = leading
            }
        )
    }

    /// A programmatic landing (initial seed, in-place surah swap): the pager shows the page at once, no
    /// slide (`MushafPagerView` slides only inside an animated transaction; see `turnPage`).
    private func seedPageIndex(_ index: Int) {
        pageIndex = index
    }

    /// The leading index one step from `index` in reading order, for the pager's data source
    /// (`MushafPagerView.neighbour`): the next page, or with the book open the next spread's leading
    /// page; nil past either cover.
    private func pagerNeighbour(of index: Int, step: Int, in pages: [MushafPage]) -> Int? {
        guard pages.indices.contains(index) else { return nil }
        let target = step > 0 ? (spreadPartner(of: index, in: pages) ?? index) + 1 : index - 1
        guard pages.indices.contains(target) else { return nil }
        return spreadLeading(target, in: pages)
    }

    /// One child of the pager at a leading index: the page, or with the book open the spread it leads.
    @ViewBuilder
    private func pagerChild(_ index: Int, pages: [MushafPage],
                            liveSearch: MushafLiveSearch?) -> some View {
        if spreadActive {
            // The open book. `index` is the spread's leading (odd) page, which sits on the RIGHT; its
            // partner faces it on the left. Pinned to a left-to-right stack so "right" means right
            // whatever the app's direction; each page restores its own direction inside.
            HStack(spacing: 0) {
                if let partner = spreadPartner(of: index, in: pages) {
                    pagerPage(partner, pages: pages, liveSearch: liveSearch)
                } else {
                    // A leaf with no facing page (an odd page count's last one).
                    Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                pagerPage(index, pages: pages, liveSearch: liveSearch)
            }
            .environment(\.layoutDirection, .leftToRight)
            .overlay { spreadSpine }
        } else {
            pagerPage(index, pages: pages, liveSearch: liveSearch)
        }
    }

    /// One page of the pager: the printed facsimile or the composed page. Shared by the single
    /// page and by both halves of a spread, which take half the band each.
    @ViewBuilder
    private func pagerPage(_ index: Int, pages: [MushafPage],
                           liveSearch: MushafLiveSearch?) -> some View {
        Group {
            // The facsimile swaps only the page BODY. Everything the reader wraps around it -
            // the pinned surah header, the page/juz pickers and meters in the footer, search,
            // the play control - is shared, so the printed mushaf behaves like the composed
            // one everywhere except the ink.
            if let facsimile = facsimileDocument {
                MushafPDFPageBody(document: facsimile, mushafPage: pages[index].page)
            } else if !facsimileKey.isEmpty {
                // The edition is still extracting (first open of a `.pdf.xz`).
                LoadingStateView(message: nil, symbol: "book", size: .page)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                MushafPageContent(
                    page: pages[index],
                    onRequestSheet: onRequestSheet,
                    actionsSheetAyah: actionsSheetAyah,
                    onShowSurahInfo: { headerInfoSurah = $0 },
                    highlightedAyah: $highlightedAyah,
                    arrivalHighlight: arrivalHighlight,
                    onClearArrival: onClearArrival,
                    searchHighlight: liveSearch,
                    isSelecting: isSelecting,
                    selectedAyahs: selectedAyahs,
                    onToggleSelection: onToggleSelection,
                    onExtendSelection: onExtendSelection,
                    bottomBarsCollapsed: bottomBarsCollapsed,
                    // In a spread the ONE spine is the gutter between the pages (`spreadSpine`).
                    showsSpine: !spreadActive,
                    // The page the reader opened on, or with the book open either page of that spread.
                    opensReader: pagerBand.openingIndex.map {
                        spreadActive ? spreadLeading($0, in: pages) == spreadLeading(index, in: pages) : $0 == index
                    } ?? false
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Each page's own contents keep the app's reading direction; only the *paging* is
        // flipped (and, in a spread, the side each page sits on).
        .environment(\.layoutDirection, layoutDirection)
    }

    /// The open book's gutter, drawn once down the middle of the spread: a soft fold shadow that
    /// darkens towards the spine (the way facing pages curve into a binding) with the single-page
    /// spine hairline on top. The hairline alone read as two columns of text with a stripe between
    /// them (Abu, 2026-09-27: the spread "looks a little chopped"); the shading is what makes the pair
    /// read as one open book. The shadow lives entirely in the two pages' own horizontal padding
    /// (12 pt each side of the spine), so it never touches the ink.
    private var spreadSpine: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.primary.opacity(0),
                    Color.primary.opacity(0.10),
                    Color.primary.opacity(0.16),
                    Color.primary.opacity(0.10),
                    Color.primary.opacity(0),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 22)
            LinearGradient(
                colors: [
                    settings.accentColor.color.opacity(0.1),
                    settings.accentColor.color.opacity(0.6),
                    settings.accentColor.color.opacity(0.6),
                    settings.accentColor.color.opacity(0.1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(width: 1.5)
        }
        .padding(.vertical, 6)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: The pager's band

    /// Whole points only: a Mac window being dragged reports fractional sizes every frame, and the
    /// spread rule has no use for them. Called on every frame of an animated chrome change (the band
    /// sweeps through each height between the two states), so it writes state only when the spread
    /// rule flips; the render cache takes the band itself (`noteVisibleGeometry`).
    private func updatePagerSize(_ size: CGSize) {
        let rounded = CGSize(width: size.width.rounded(), height: size.height.rounded())
        // Drop a band that belongs to the OTHER orientation (Abu, 2026-10-07: rotating back to portrait
        // left the reader in the landscape two-page spread). Across a rotation the paged TabView's
        // geometry reader delivers its last LANDSCAPE bands LATE - traced, 809x556 and 824x556 arriving
        // after the interface was already 402pt wide - and each one re-armed `spreadRule` (width >
        // height), putting the spread back. A band can never be wider than the window, so one that is
        // belongs to the orientation we just left.
        if Self.windowWidth > 0, rounded.width > Self.windowWidth + 1 { return }
        guard rounded != pagerBand.size else { return }
        // A note older than half a second belongs to a change that moved nothing (see `bandBeforeJump`).
        let beforeJump = pagerBand.bandBeforeJump.flatMap { CACurrentMediaTime() - $0.at < 0.5 ? $0 : nil }
        pagerBand.bandBeforeJump = nil
        pagerBand.size = rounded
        // The rule on the NEW size: `spreadActive` still reads the old state in this call.
        let ruleMet = Self.spreadRule(rounded)
        if ruleMet != spreadRuleMet { spreadRuleMet = ruleMet }
        // The render cache's "current geometry" is the band ONE page gets: half of it across a spread.
        let pageBand = onePageBand(in: rounded, ruleMet: ruleMet)
        // PLAIN: no transient chrome in the band. Only a plain band is persisted for the next launch's
        // prewarm (see `noteVisibleGeometry`): a session that ended with the mini player up, the find
        // bar open, the bars folded or select mode on persisted THAT band, the next launch fitted the
        // last-read pages for it, and the first open showed one of them scaled into the real band
        // until the exact fit replaced it (Abu, 2026-10-20: "the first time i open it weird refitting").
        // (The find bar is not in the list since 2026-11-29: it takes no room of the band.)
        // The fold is `bottomBarsCollapsed`. This read `chromeCollapsed` until 2026-12-12, which has
        // been held false since the navigation bar stopped folding (2026-10-07): every folded band
        // counted as plain, a session that ended folded persisted it, and the next launch fitted the
        // last-read pages for a band the reader does not open in.
        // Since 2026-12-21 the reader opens as it was left, so the band the next launch opens in is the
        // one with the bars as they are STORED: folded for a reader left folded, whole for the others.
        let opensAsNow = bottomBarsCollapsed == mushafOpensCollapsed
        let plain = !playerActive && opensAsNow && !chromeCollapsed && !isSelecting
        MushafPageRenderCache.noteVisibleGeometry(band: pageBand, plain: plain)
        // The band a fold (or the find bar) lands on. The pager takes either change in one step (see
        // its `.animation(nil, value:)` pair), so this one report is the whole change, and the page band
        // it came from is its twin across that change.
        var jump = beforeJump
        if let beforeJump {
            pagerBand.recentJump = (beforeJump.size, beforeJump.kind, CACurrentMediaTime())
        } else if let recent = pagerBand.recentJump, CACurrentMediaTime() - recent.at < 0.15 {
            // The same change settling a point further (`recentJump`): it lands HERE.
            jump = (recent.from, recent.kind, recent.at)
        }
        if let jump, jump.size.width == rounded.width {
            MushafPageRenderCache.noteTwins(
                jump.kind,
                from: onePageBand(in: jump.size, ruleMet: Self.spreadRule(jump.size)),
                to: pageBand
            )
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-pageFitLog") {
            NSLog("PAGEFIT pager band %.0fx%.0f spreadRule=%d", rounded.width, rounded.height, ruleMet ? 1 : 0)
        }
        #endif
    }

    /// Notes the band the pager has right now as the one a one-step chrome change of `kind` is about to
    /// leave, for `updatePagerSize` to pair with the band it lands on (`MushafPageRenderCache.noteTwins`).
    /// Callers skip it while the bottom chrome is FOLDED: a change whose room is inside the folded band
    /// (the mini player, select mode) moves nothing, and there is no pair to learn.
    private func noteJump(_ kind: MushafChromeJump, from band: CGSize? = nil) {
        pagerBand.bandBeforeJump = (band ?? pagerBand.size, kind, CACurrentMediaTime())
    }

    /// The band ONE page gets from a pager band: half of it across an open spread.
    private func onePageBand(in band: CGSize, ruleMet: Bool) -> CGSize {
        let opens = settings.mushafTwoPageSpread && ruleMet
        return opens ? CGSize(width: band.width / 2, height: band.height) : band
    }

    /// Folds the bottom chrome (and the pinned header) away, or brings it back.
    ///
    /// The chevron's own path, and the one place the fold is stored, so the next open starts as this one
    /// was left. `applyBarsCollapsed` never stores it: the DEBUG `-pageTurnScript` "collapse" step uses
    /// that alone.
    private func setBarsCollapsed(_ collapsed: Bool) {
        // The find bar sits over the controls row, which the fold takes away: folding ends the find.
        if collapsed, searchActive {
            withTransaction(mushafStillTransaction) { pageSearchFocused = false }
            searchActive = false
        }
        UserDefaults.standard.set(collapsed, forKey: mushafBarsCollapsedKey)
        applyBarsCollapsed(collapsed)
    }

    /// The fold itself, without the stored preference (the DEBUG `-pageTurnScript` "collapse" step
    /// uses it too, and must never write the user's real setting).
    ///
    /// Only the CHROME animates, and never over the text. The page takes its new band in ONE step, so it
    /// switches layout once and never rides a sweep: the fold used to sweep the pager through every height
    /// between the two bands, and the page, kept at its old layout, sat small over an empty strip for half a
    /// second on a fold and shrank into a narrow column on an unfold before jumping. The two layouts have
    /// different line breaks, so no scale of one ever matches the other (Abu, 2026-09-23: "collapsing and
    /// uncollapsing the animation is horrible").
    ///
    /// Since 2026-09-25 the room and the chrome move in ORDER (Abu: "When I collapse and uncollapse it's
    /// okay but it can be better"). Recorded at 60 fps, the one-step fold switched the page on its first
    /// frame while the bars were still fading, so for five frames the bars' glass faded over the new
    /// layout's last lines. Now a fold fades the header and bars out where they stand, over a page that
    /// has not moved (`mushafChromeFadeOut`), and only then takes their room, the page switching once into
    /// the whole band; an unfold gives the room back first (the page switches to its smaller layout at the
    /// tap) and the chrome then fades into the room the page has left (`mushafChromeFadeIn`). Nothing
    /// ever draws over the text, and nothing ever squeezes it.
    ///
    /// The layout for the new band is normally fitted already: `MushafPageRenderCache` learns each fold's
    /// band pair (`noteTwins`) and fits the visible page for its twin while the reader rests.
    private func applyBarsCollapsed(_ collapsed: Bool) {
        guard collapsed != barsFaded else { return }
        pagerBand.foldGeneration &+= 1
        let generation = pagerBand.foldGeneration
        // The navigation bar does NOT fold (see `chromeCollapsed`): it carries the Back button, the only
        // way out of the reader. Held false so a reader that opened folded from a previous session, or
        // one whose host still has a stale true, gets its bar back on the first fold either way.
        if chromeCollapsed { chromeCollapsed = false }
        if collapsed {
            withAnimation(.easeIn(duration: mushafChromeFadeOut)) {
                barsFaded = true
                // The wheel hangs off the footer being folded away; it goes with it.
                activePicker = nil
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + mushafChromeFadeOut) {
                // A quicker unfold overtook this fold before its room went: nothing to take away.
                guard pagerBand.foldGeneration == generation else { return }
                noteJump(.fold)
                withTransaction(mushafStillTransaction) { bottomBarsCollapsed = true }
            }
        } else {
            // A folded page's wheel hangs off the strip's folded controls, which leave with the fold.
            if activePicker != nil { withAnimation(.easeOut(duration: mushafChromeFadeIn)) { activePicker = nil } }
            // Still folded (not an unfold that overtook a fold mid-fade): the room comes back first.
            if bottomBarsCollapsed {
                noteJump(.fold)
                withTransaction(mushafStillTransaction) { bottomBarsCollapsed = false }
            }
            withAnimation(.easeOut(duration: mushafChromeFadeIn)) { barsFaded = false }
        }
    }

    /// Opens the find bar over the controls row (`findBarOverlay`): mounted in one step, then faded in as
    /// the row fades out under it. It takes no room, so the page does not move for it (until 2026-11-29 it
    /// was a top inset, and the page took a shorter band at the tap; `MushafChromeJump.find` stays for
    /// twins already stored on devices).
    private func showFindBar() {
        pagerBand.findGeneration &+= 1
        if !findBarRoom {
            withTransaction(mushafStillTransaction) { findBarRoom = true }
        }
        withAnimation(.easeOut(duration: mushafChromeFadeIn)) { findBarVisible = true }
    }

    /// Closes the find bar: it fades out where it stands (the controls row fading back in under it), then
    /// it unmounts and the query goes. `immediately` skips the fade, for a close that turns the page at
    /// the same moment (`jumpToReference`).
    private func hideFindBar(immediately: Bool = false) {
        pagerBand.findGeneration &+= 1
        let generation = pagerBand.findGeneration
        func removeRoom() {
            guard findBarRoom else { return }
            withTransaction(mushafStillTransaction) {
                findBarVisible = false
                findBarRoom = false
                pageSearchText = ""
                // The find always REOPENS scoped to the page you are on - widening to the surah or
                // the Quran is a deliberate per-search choice, not a mode that quietly persists into
                // the next one.
                findSurahID = nil
                findWide = false
            }
        }
        if immediately {
            removeRoom()
            return
        }
        withAnimation(.easeIn(duration: mushafChromeFadeOut)) { findBarVisible = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + mushafChromeFadeOut) {
            // Reopened before the fade finished: the room stays.
            guard pagerBand.findGeneration == generation else { return }
            removeRoom()
        }
    }

    /// Whether the mini player belongs on screen: playing or paused (the bar stays up through a pause).
    private var playerActive: Bool { nowPlaying.isPlaying || nowPlaying.isPaused }

    /// The lines the card stacks right now (`NowPlayingView.TitleLines`).
    private var liveLines: NowPlayingView.TitleLines { NowPlayingView.titleLines(nowPlaying) }

    /// Mounts the mini player the way an unfold brings the bars back (its room first, in one step, then
    /// the bar fades into it), and removes it the way a fold clears them (the bar fades out where it
    /// stands, then its room goes). The page switches ONCE either way, to a layout normally fitted
    /// already (`MushafPageRenderCache.noteTwins`, kind `.player`); the first time ever at a geometry it
    /// shows the clipped fallback for one fit. The bar stays out of the fold (`bottomBars`, 2026-12-12),
    /// so its room moves the page folded or not, and the pair is noted either way.
    private func applyPlayerRoom(_ active: Bool) {
        pagerBand.playerGeneration &+= 1
        let generation = pagerBand.playerGeneration
        if active {
            if !playerRoom {
                noteJump(.player)
                withTransaction(mushafStillTransaction) {
                    playerRoom = true
                    // The size the card was last left at, wherever it was toggled (the list reader, the
                    // Quran tab): it mounts at that size with its room, never grows into it afterwards.
                    playerExpandedRoom = settings.nowPlayingExpanded
                    playerLines = liveLines
                }
            } else if playerLines != liveLines {
                // Playback came back inside the fade-out, so the room never went, and the card's lines
                // changed while it was down, when `applyPlayerLines` does not act: a repeating range
                // started over a recitation stops it, fetches, then plays, and a fetch quicker than the
                // fade lands here. The band is measured again under the fade.
                noteJump(.playerSize)
                withTransaction(mushafStillTransaction) {
                    playerLines = liveLines
                    playerBandFreeze = nil
                }
            }
            withAnimation(.easeOut(duration: mushafChromeFadeIn)) { playerVisible = true }
        } else {
            // The band the bar is leaving, taken at the intent rather than after the fade: anything the
            // card does to its height while it fades (the list reader's card drops its progress row the
            // moment playback ends; page mode's keeps it now, `NowPlayingView.expandedOverride`) would
            // otherwise be the band paired with the landing, a twin the page never rests at.
            let bandBefore = pagerBand.size
            withAnimation(.easeIn(duration: mushafChromeFadeOut)) { playerVisible = false }
            DispatchQueue.main.asyncAfter(deadline: .now() + mushafChromeFadeOut) {
                // Playback resumed (or a size change began) before the fade finished: the room stays.
                guard pagerBand.playerGeneration == generation, playerRoom else { return }
                noteJump(.player, from: bandBefore)
                withTransaction(mushafStillTransaction) {
                    playerRoom = false
                    playerBandFreeze = nil
                }
            }
        }
    }

    /// The small / big card switch (`settings.nowPlayingExpanded`, the card's own corner button): the
    /// card fades out at its old size, takes its new size and room in one step - the page switching
    /// with it (kind `.playerSize`) - and fades back in. With no bar on screen the new size simply waits
    /// for the next mount.
    private func applyPlayerExpanded(_ expanded: Bool) {
        guard expanded != playerExpandedRoom else { return }
        guard playerRoom, playerVisible else {
            withTransaction(mushafStillTransaction) {
                playerExpandedRoom = expanded
                playerBandFreeze = nil
            }
            return
        }
        pagerBand.playerGeneration &+= 1
        let generation = pagerBand.playerGeneration
        withAnimation(.easeIn(duration: mushafChromeFadeOut)) { playerVisible = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + mushafChromeFadeOut) {
            guard pagerBand.playerGeneration == generation, playerRoom else { return }
            noteJump(.playerSize)
            // The intent as it stands now, not as it was: two quick taps land on the latest. The frozen
            // height goes with the old size; the new one is measured as the card lands.
            withTransaction(mushafStillTransaction) {
                playerExpandedRoom = settings.nowPlayingExpanded
                playerBandFreeze = nil
                playerLines = liveLines
            }
            withAnimation(.easeOut(duration: mushafChromeFadeIn)) { playerVisible = true }
        }
    }

    /// The card gaining or losing a line while it is up, taken the way a size change is: the card fades
    /// out, its band is measured again with the page switching in one step (kind `.playerSize`), and it
    /// fades back in. Without this the band kept the height it was frozen at (`PlayerBandFreeze`), and a
    /// range started over a recitation already playing drew its title, reciter and range line at half
    /// size in the old two-line room (Abu, 2026-11-21). A change while the bar is leaving is not one:
    /// stopping clears a range's lines as the card fades, and the band holds through that fade, which
    /// is what the freeze is for.
    private func applyPlayerLines(_ lines: NowPlayingView.TitleLines) {
        guard lines != playerLines, playerActive else { return }
        guard playerRoom, playerVisible else {
            // No card on screen to fade (not mounted yet, or fading out with playback already back):
            // the band is simply measured again when it shows.
            withTransaction(mushafStillTransaction) {
                playerLines = lines
                playerBandFreeze = nil
            }
            return
        }
        pagerBand.playerGeneration &+= 1
        let generation = pagerBand.playerGeneration
        withAnimation(.easeIn(duration: mushafChromeFadeOut)) { playerVisible = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + mushafChromeFadeOut) {
            guard pagerBand.playerGeneration == generation, playerRoom, playerActive else { return }
            noteJump(.playerSize)
            // The lines as they stand now: a burst of changes lands on the latest.
            withTransaction(mushafStillTransaction) {
                playerLines = liveLines
                playerBandFreeze = nil
            }
            withAnimation(.easeOut(duration: mushafChromeFadeIn)) { playerVisible = true }
        }
    }

    /// Select mode's bar replacing the controls row (and back): the row fades out, the bar takes the
    /// row's place in one step and fades in. The host flips `isSelecting` inside its own
    /// `withAnimation`; the swap itself happens here, in a still transaction.
    ///
    /// The page does not move for it. The bar is drawn over the controls row at the row's own size
    /// (`SurahView.pageReaderControls`), so the band is the same in and out of select mode and there
    /// is no jump to note for the render cache. Until 2026-11-25 the bar brought its own height, the
    /// band lost 19 pt on the 17 Pro and the page was re-fitted across the swap (kind `.select`),
    /// every line landing somewhere else just as the reader went to pick an ayah.
    private func applySelecting(_ selecting: Bool) {
        guard selecting != selectRoom else { return }
        pagerBand.selectGeneration &+= 1
        let generation = pagerBand.selectGeneration
        withAnimation(.easeIn(duration: mushafChromeFadeOut)) { selectVisible = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + mushafChromeFadeOut) {
            guard pagerBand.selectGeneration == generation else { return }
            withTransaction(mushafStillTransaction) { selectRoom = selecting }
            withAnimation(.easeOut(duration: mushafChromeFadeIn)) { selectVisible = true }
        }
    }

    var body: some View {
        let _ = RenderCounter.hit("SurahPageReader")
        let _ = ChangePrinter.hit(Self.self)
        let pages = MushafPagination.pages(quran: quranData.quran, qiraah: settings.displayQiraahForArabic)

        // The live find state, computed ONCE per evaluation and shared by the find bar and the pages:
        // every matching ayah on the page gets its matched substrings in accent, and the whole page drops
        // its tajweed colors while the query is live (see `MushafPageTextView.searchHighlight`).
        // Live while the bar is on screen, its fade-out included (`findBarRoom` outlasts `searchActive`
        // by the fade): the bar keeps exactly what it showed until its room goes. Keyed on the intent
        // alone, the close's first pass had the query but no matches, and "No matches on this page."
        // grew the fading bar by 21 pt for a frame, the page's band dipping with it.
        let findShown = searchActive || findBarRoom
        let findMatches: [MushafFindMatch] = findShown ? matchesOnPage(pages) : []
        let liveSearch: MushafLiveSearch? = {
            guard findShown else { return nil }
            // Plain words: a typed symbol is inert in the search, so it must not reach the paint either.
            let term = QuranSearchFilters.plainWords(pageSearchText)
            guard !term.isEmpty else { return nil }
            // Every match, whichever page it is on: a page only ever paints the refs it actually contains,
            // so a surah-wide match set lights each page's own hits and nothing else. A longer list (the
            // whole Quran's can be thousands) is cut to the pages around the one on screen, which is
            // every page that is mounted: each page keys its repaint on the list it is handed.
            let near = findMatches.count > 60 ? findMatches.filter { abs($0.pageIndex - pageIndex) <= 16 } : findMatches
            // Root: each match's own words, by place (`MushafWideFind.words`).
            var words: [Int: [Int]] = [:]
            if !wideFind.words.isEmpty, findFilters.compile(pageSearchText).root != nil {
                for match in near {
                    let key = QuranSearchScope.key(surah: match.ref.surahID, ayah: match.ref.ayahID)
                    if let places = wideFind.words[key] { words[key] = places }
                }
            }
            return (near.map(\.ref), term, findFilters.highlightWordRule(for: pageSearchText), words)
        }()

        Group {
            if pages.isEmpty {
                EmptyStateView("No ayahs to display", symbol: "book", size: .page)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // A mushaf is bound on the right: page 1 sits at the far RIGHT, and you turn leftward
                // through it. The pager's geometry is pinned left-to-right (`MushafPagerView`), so forward
                // is the child on the left in every interface language, and selection, jumps and the
                // prewarm ring all work in REAL page indices (a spread's child is its leading page).
                // `MushafPageContent` is a view struct, not an inline builder, so a page's (expensive)
                // Arabic body is evaluated for the hosts the pager holds and nothing else.
                MushafPagerView(
                    count: pages.count,
                    layoutKey: "\(pages[0].paginationKey)|\(pages.count)|\(spreadActive ? 2 : 1)",
                    selection: pagerSelection(in: pages),
                    reach: spreadActive ? 4 : 2,
                    neighbour: { index, step in pagerNeighbour(of: index, step: step, in: pages) },
                    content: { index in AnyView(pagerChild(index, pages: pages, liveSearch: liveSearch)) },
                    // A hardware keyboard's arrows turn the page (iPad, Mac, a keyboard on the phone),
                    // taken by the pager itself in UIKit (`MushafPageViewController`). They stand down
                    // while the find field is typing (the arrows move its caret) or a wheel is up.
                    arrowKeysEnabled: activePicker == nil && !pageSearchFocused,
                    onArrowKey: { forward in arrowKeyTurn(forward: forward, in: pages) }
                )
                // Finds the UIKit scroll view inside the pager, so a programmatic turn can wait for a
                // slide to end (`MushafPagerView.Coordinator.show`) and the find bar's keyboard goes on a
                // drag. Inert: no size of its own, no touches.
                .background(MushafPagerProbeView())
                #if DEBUG
                .background { if MushafBlankProbe.isEnabled { MushafBlankProbeView() } }
                #endif
                // The pager's own band, for `spreadActive`: a paged TabView is laid out INSIDE the
                // safe area, so its frame is already the region between the bars that a page gets
                // (the proxy's safe-area insets describe the bars around it, not a slice of it).
                .modifier(MushafPagerSizeReader { updatePagerSize($0) })
                // A fold moves the chrome, never the page: the pager (and every page in it) takes the
                // new band in one step while the header and bars animate. See `applyBarsCollapsed`. The
                // find bar's room the same way (`showFindBar`).
                .animation(nil, value: bottomBarsCollapsed)
                .animation(nil, value: findBarRoom)
                // The mini player's room and size, and select mode's bar, the same way (`applyPlayerRoom`,
                // `applyPlayerExpanded`, `applySelecting`).
                .animation(nil, value: playerRoom)
                .animation(nil, value: playerExpandedRoom)
                .animation(nil, value: selectRoom)
            }
        }
        // A settings page's own animated write (SettingsControls.swift, `withSettingsPageAnimation`)
        // reaches the pages WITHOUT its animation: every mounted page used to recompose and re-lay
        // itself out inside that ease-in-out on every flip of a switch in the sheet above it.
        .ignoresSettingsPageAnimation()
        // A phone in LANDSCAPE reads the page across the sensor housing's safe area. Measured
        // 2026-10-05: the pager's band came out 750x169 on an 874 pt screen, so 62 pt of each side
        // went to the housing - 124 pt, 14% of the width, on the axis a landscape mushaf has least of
        // (Abu, 2026-10-05: "it just takes up horizontal padding"). The pager takes the full width and
        // re-applies the REAL per-side clearance itself, so the notch side still keeps its room and
        // the other side reads to the edge. Portrait and the iPad/Mac are untouched.
        .readerLandscapeWidth(verticalSizeClass == .compact)
        // An iPad split view: the detail column is the whole window with the floating sidebar's width
        // as a leading safe-area inset, and the SwiftUI layout under it settles 11 pt off (measured
        // 2026-10-12 on the 13-inch iPad: the pager 724.5 pt wide, centred in the 702 pt visible region,
        // so the page ran 11 pt under the sidebar and 11 pt past the screen's right edge). The reader
        // measures that overlap in UIKit and pads itself by it, pages and bars alike.
        .modifier(ReaderSidebarClearance())
        // Over the PAGE only (before the insets), so the bars and the wheel itself stay tappable.
        .overlay { jumpPickerDismissScrim }
        // The surah header, PINNED AT THE TOP again (user rule, final position) - but tiny: caption2
        // text (`micro`), clamped dynamic type, and almost no air above or below, so the page loses as
        // little height as possible. One header for the whole pager (it only re-renders when
        // `headerSurah` names a different surah).
        //
        // It does NOT fold any more (Abu, 2026-11-30: "Should collapse stop collapsing the top bar and
        // only the bottom?"): a folded page keeps it, and it becomes the reader's one bar, with where you
        // are, the jump menu and play on its right (`topSurahHeader`), so reading folded never means
        // unfolding to play or to turn somewhere and folding again.
        //
        // Over it, as wide as the strip, the progress bar the footer used to hold (`mushafProgressBar`).
        // It floats in the gap above the strip and takes no height (`topSurahHeader`), so the strip
        // sits exactly where it sat before the bar came (Abu, 2026-11-30: "make sure the banner didn't
        // move at all so the height never changed cause of the progress view"). Only where it cannot
        // float (`progressBarFloats`) is it a row of its own, at the strip's width all the same.
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                if !progressBarFloats {
                    mushafProgressBar(pages: pages)
                        .padding(.horizontal, settings.defaultView ? 20 : 16)
                        .padding(.bottom, verticalSizeClass == .compact ? 0 : TopProgressBar.readerExtra)
                }
                topSurahHeader(pages: pages)
            }
            // A folded page's Go to Page wheel hangs under the strip, over the page: downward from
            // a line of no height along the strip's bottom edge. (An alignment guide on the card
            // was not honoured through the overlay's `if`, and the card hung UPWARD over the
            // navigation bar and the clock; 2026-12-12.)
            .overlay(alignment: .bottom) {
                Color.clear
                    .frame(height: 0)
                    .overlay(alignment: .topTrailing) { foldedJumpPickerOverlay(pages: pages) }
            }
        }
        // The fold takes the WHOLE band - controls row AND footer, so the surah/juz pill and the play
        // button go with it (Abu, 2026-10-07: revert the collapse to "save 1 of version 4.6.5", where
        // collapsed meant the PAGE and nothing else). That supersedes 2026-10-05's "for collapse it
        // shouldnt collapse the play button": the chevron strip below is what a folded page keeps, and
        // it is the way back, so nothing is stranded by this.
        // The page does not ride the fold: it is already at its new band, underneath
        // (`applyBarsCollapsed`).
        // The mini player is the one exception, since 2026-12-12: it stays up through the fold
        // (`bottomBars`).
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBars(pages: pages)
                // The page / juz wheel floats up from the footer instead of sitting in this inset,
                // so the page is never re-fit around it. Outside the fold's clip on purpose.
                .overlay(alignment: wideBottomBars ? .bottomTrailing : .bottom) {
                    jumpPickerOverlay(pages: pages)
                }
        }
        // The collapse / restore strip: ALWAYS mounted, always visible, below everything else at the
        // screen's bottom edge - the Save 1 arrangement Abu asked for again on 2026-10-07 ("put collapse
        // at the bottom rather than at the right, the same as it is when collapsed"). Because the band
        // above it folds completely (but for the mini player while a recitation is up), this strip IS
        // the whole bottom chrome of a collapsed page, and the one control that brings the rest back ("if you dont do chevron how do i bring it back??").
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBarsToggleStrip }
        // The reader's width decides whether the two bottom bars share a row (`bottomBars`).
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { readerWidth = Self.clampedToWindow(proxy.size.width) }
                    .onChange(of: proxy.size.width) { readerWidth = Self.clampedToWindow($0) }
            }
        )
        // Page mode turns the page itself to follow the reciter, so the display must stay up for the
        // same reason the list reader's does (Abu, 2026-10-07) - more so here, where the chrome can be
        // folded away and there is nothing on screen to touch. Any tracked, playing ayah counts: unlike
        // the list this view is not scoped to one surah, and playback rolling into the next one is still
        // the highlight moving on screen. See `ScreenWakeLock`.
        .keepScreenAwake(while: nowPlaying.isPlaying && nowPlaying.currentAyahNumber != nil)
        // The keyboard OVERLAYS the page - it must never resize it. A mushaf page is typeset to the height it
        // is given (`MushafPageContent` measures `geo.size.height` and fits the whole page's Arabic into it),
        // so the default keyboard avoidance handed it a half-height box and it re-fit the entire page to that:
        // raising the keyboard visibly shrank the text, and dismissing it grew it back. Ignoring the keyboard
        // inset keeps the page at its real height and lets the keyboard cover the bottom of it instead.
        //
        // The only text field in page mode is the find bar's, and it is drawn by the overlay below, which
        // DOES see the keyboard and rises above it. The rest of the bottom chrome being covered while
        // typing is the intent.
        .ignoresSafeArea(.keyboard, edges: .bottom)
        // The find bar takes the controls row's PLACE, select mode's way (Abu, 2026-11-29: "Search in page
        // mode should be like select ayahs should be at the bottom and just take up over other stuff and
        // shouldn't change the page format at all"). The row stays in the layout, unseen (`controlsRow`),
        // and reports its slot; the bar is drawn over that slot, so the band the page is fitted into is the
        // same to the point with the find open or shut. Until then the bar was a TOP inset of its own
        // height, the band lost it, and every page re-fitted to a shorter box the moment Search was tapped.
        // Attached OUTSIDE the keyboard-ignoring frame above, so this overlay alone sees the keyboard: its
        // height (`room`) ends at the keyboard while one is up, and the bar is lifted to sit just above it.
        .overlayPreferenceValue(FindBarSlotKey.self) { slot in
            if findBarRoom, let slot {
                GeometryReader { proxy in
                    findBarOverlay(pages: pages, matches: findMatches, slot: proxy[slot], room: proxy.size)
                }
            }
        }
        .sheet(item: $headerInfoSurah) { surah in
            SurahInfoSheet(surahName: surah.nameTransliteration, surahNumber: surah.id)
                .environmentObject(settings)
                .environmentObject(quranData)
        }
        .task(id: facsimileKey) {
            let key = facsimileKey
            guard !key.isEmpty else {
                if facsimileDocument != nil { facsimileDocument = nil }
                return
            }
            let edition = Self.facsimileEdition(of: key)
            let document = await MushafPDFLibrary.loadDocument(for: edition.tag, hafsEdition: edition.hafsEdition)
            guard !Task.isCancelled, facsimileKey == key else { return }
            facsimileDocument = document
        }
        .onAppear {
            // Page mode's launch readiness: the Quran tab auto-pushes this reader behind the launch cover,
            // and the under-cover warm waits for the pager to exist rather than for a fixed settle.
            LaunchWarmup.shared.markQuranTabLaidOut()
            // The fold is a STANDING preference, so a reader opened while it is on starts folded - but
            // the navigation bar is NOT part of the fold any more (see `chromeCollapsed`): it carries the
            // Back button. Seeded false so a reader opening folded still shows its bar.
            if chromeCollapsed { chromeCollapsed = false }
            // The rooms the reader owns match their intents from the first frame (the player seeded its
            // own; select mode can only be entered with a reader up, but a mode switch mid-selection
            // mounts one selecting).
            if playerRoom != playerActive {
                playerRoom = playerActive
                playerVisible = playerActive
            }
            if selectRoom != isSelecting { selectRoom = isSelecting }
            #if DEBUG
            // "-mushafCollapseBars": start collapsed for a headless screenshot. Applied here rather than
            // as the @AppStorage default, so a screenshot run cannot leave the flag written into a real
            // preference the way a default-value read would.
            if ProcessInfo.processInfo.arguments.contains("-mushafCollapseBars"), !bottomBarsCollapsed {
                bottomBarsCollapsed = true
                barsFaded = true
                // Not `chromeCollapsed`: the navigation bar no longer folds.
            }
            // "-mushafTypedJump": the page wheel, 4 s in, and a second later the typed Go to Page
            // popover at its keyboard button, for a headless screenshot. The footer's wheel, or with
            // -mushafCollapseBars the folded strip's.
            if ProcessInfo.processInfo.arguments.contains("-mushafTypedJump") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                    typedJumpText = ""
                    pagePickerSelection = pageIndex
                    pickerPageCount = max(pages.count, 1)
                    withAnimation(.easeInOut) { activePicker = .page }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { showTypedJump = true }
                }
            }
            // "-pageTurns <n>": n animated forward turns 0.25 s apart, starting 3 s in - faster than
            // the 0.35 s slide, so turns overlap the way quick swipes do. The screenshot afterwards
            // must show a whole page (never two halves) and the footer must read start + n.
            if let flag = ProcessInfo.processInfo.arguments.firstIndex(of: "-pageTurns"),
               ProcessInfo.processInfo.arguments.indices.contains(flag + 1),
               let turns = Int(ProcessInfo.processInfo.arguments[flag + 1]) {
                for i in 0..<max(turns, 0) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3 + 0.25 * Double(i)) {
                        // One SWIPE forward: a whole spread when the book is open.
                        withAnimation(.easeInOut(duration: 0.35)) { pageIndex += spreadActive ? 2 : 1 }
                    }
                }
            }
            // "-pageTurnScript <step>[,<step>...]": scripted reader driving for headless repros of the
            // page-turn fallbacks (2026-09-15, "different sizes and widths" after turns). Each step is
            // "<action>@<seconds>": "+n" / "-n" turn n pages like a swipe (the animated selection write),
            // "=i" turns to page INDEX i through `turnPage` (the picker's path), "picker" opens the page
            // wheel exactly as the jump button does (seeding `pickerBaseGeometry`), "pick=i" moves the
            // wheel to index i, "confirm" is the wheel's checkmark, "collapse" toggles the bottom chrome,
            // "play" / "stop" start (the visible page's first ayah, repeated forever) and stop playback so
            // the Now Playing bar mounts and leaves, "expand" toggles the small / big player, "search" /
            // "unsearch" open and close the find bar the way its button and X do, "left" / "right"
            // press that arrow key (`arrowKeyTurn`, the keyboard shortcut's own action), "type=N" is the
            // typed Go to Page card committing page NUMBER N, and "memwarn" is memory pressure (the page
            // cache empties and the fallback renders go).
            if let flag = ProcessInfo.processInfo.arguments.firstIndex(of: "-pageTurnScript"),
               ProcessInfo.processInfo.arguments.indices.contains(flag + 1) {
                for step in ProcessInfo.processInfo.arguments[flag + 1].split(separator: ",") {
                    let parts = step.split(separator: "@", maxSplits: 1).map(String.init)
                    guard parts.count == 2, let delay = Double(parts[1]) else { continue }
                    let action = parts[0]
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        NSLog("SCRIPT %@ at %.3f", action, CACurrentMediaTime())
                        if action == "picker" {
                            pagePickerSelection = pageIndex
                            pickerBaseGeometry = MushafPageRenderCache.currentGeometry
                            pickerPageCount = max(pages.count, 1)
                            withAnimation(.easeInOut) { activePicker = .page }
                        } else if action.hasPrefix("pick="), let i = Int(action.dropFirst(5)) {
                            pagePickerSelection = i
                        } else if action == "confirm" {
                            turnPage(to: min(max(pagePickerSelection, 0), max(pages.count - 1, 0)), in: pages,
                                     suppressClear: false)
                            withAnimation(.easeInOut) { activePicker = nil }
                        } else if action.hasPrefix("type="), Int(action.dropFirst(5)) != nil {
                            // "type=N": the typed Go to Page card's commit for page NUMBER N (the card
                            // at the wheel's keyboard button, over the footer or under the folded strip).
                            typedJumpText = String(action.dropFirst(5))
                            commitTypedJump(target: .page, pages: pages)
                        } else if action == "memwarn" {
                            MushafPageRenderCache.debugSimulateMemoryPressure()
                        } else if action == "collapse" {
                            applyBarsCollapsed(!barsFaded)
                        } else if action == "play" {
                            // The visible page's first ayah, repeated forever: what the recording wants is
                            // the Now Playing bar mounting, not the audio.
                            if pages.indices.contains(pageIndex), let first = pages[pageIndex].ayahRefs.first {
                                _ = QuranPlayer.shared.playAyah(surahNumber: first.surahID, ayahNumber: first.ayahID,
                                                                repeatCount: QuranPlayer.infiniteRepeat)
                            }
                        } else if action == "stop" {
                            QuranPlayer.shared.stop()
                        } else if action == "expand" {
                            // The card's own expand button, exactly: no animation transaction of its own.
                            settings.nowPlayingExpanded.toggle()
                        } else if action == "search" || action == "unsearch" {
                            // The Search button and the find bar's X, exactly (each wraps the intent in
                            // `withAnimation(.easeInOut)`).
                            withAnimation(.easeInOut) { searchActive = action == "search" }
                        } else if action == "left" || action == "right" {
                            arrowKeyTurn(forward: action == "left", in: pages)
                        } else if action.hasPrefix("="), let i = Int(action.dropFirst()) {
                            turnPage(to: i, in: pages, suppressClear: false)
                        } else if let n = Int(action) {
                            withAnimation(.easeInOut(duration: 0.35)) { pageIndex += n * (spreadActive ? 2 : 1) }
                        }
                    }
                }
            }
            // Headless verification: `-mushafFindBar <query>` opens the in-page find pre-filled, the
            // only way to drive it from `simctl launch` (no tap injection in that harness).
            if let flag = ProcessInfo.processInfo.arguments.firstIndex(of: "-mushafFindBar"),
               ProcessInfo.processInfo.arguments.indices.contains(flag + 1),
               !searchActive {
                searchActive = true
                showFindBar()
                pageSearchText = ProcessInfo.processInfo.arguments[flag + 1]
                // "-mushafFindJump": tap the find bar's first "Go to" row (a typed reference such as
                // "20:6") two seconds later, the way a finger would.
                if ProcessInfo.processInfo.arguments.contains("-mushafFindJump") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        let scopeSurah = pages.indices.contains(pageIndex) ? pages[pageIndex].displayedSurah : nil
                        if let target = referenceJumpTargets(scope: scopeSurah).first {
                            NSLog("FINDJUMP to %d:%d from page %d", target.surah.id, target.ayahID ?? -1, pageIndex)
                            jumpToReference(target, pages: pages)
                        }
                    }
                }
                // "-mushafFindStep <n>": search the whole surah on screen, then step n matches (negative
                // wraps backwards to the surah's far end, a page outside the mounted window: G6).
                if let stepFlag = ProcessInfo.processInfo.arguments.firstIndex(of: "-mushafFindStep"),
                   ProcessInfo.processInfo.arguments.indices.contains(stepFlag + 1),
                   let steps = Int(ProcessInfo.processInfo.arguments[stepFlag + 1]) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        findSurahID = pages.indices.contains(pageIndex) ? pages[pageIndex].displayedSurah?.id : nil
                        syncMatch(pages: pages, resetIndex: true)
                        goToMatch(steps, pages: pages)
                        let target = matchesOnPage(pages).indices.contains(currentMatchIndex)
                            ? matchesOnPage(pages)[currentMatchIndex].pageIndex : -1
                        NSLog("FINDSTEP %d: match %d on page %d, reader on page %d", steps, currentMatchIndex, target, pageIndex)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            NSLog("FINDSTEP settled: reader on page %d, highlighted %d:%d", pageIndex,
                                  highlightedAyah?.surahID ?? -1, highlightedAyah?.ayahID ?? -1)
                        }
                    }
                }
            }
            #endif
            // Seed the index once. Re-deriving it on every render (font change, qiraah switch) would yank the
            // reader back to the page it was opened at.
            guard !didSetInitialPage else { return }
            didSetInitialPage = true
            let landing = startingLanding(in: pages, surahID: surah.id, ayahID: initialAyah)
            let target = landing.pageIndex
            // Only latch when the index actually changes - an unfired onChange would leave the latch
            // armed and silently swallow the first REAL page turn's clear. The landing is armed on the
            // same condition for the same reason; the index change's handler reports from it.
            if target != pageIndex {
                suppressNextPageTurnClear = true
                pendingLanding = landing
            }
            // Before the seed: the pager builds the landing page's host from it.
            pagerBand.openingIndex = target
            seedPageIndex(target)
            reportPosition(on: pageIndex, in: pages, landing: landing)
            selectSurahOpening(landing, on: pageIndex, in: pages)
            MushafPageRenderCache.prewarm(pages: pages, around: pageIndex, includeCenter: true)
            // The whole book's fit numbers, for the settings this reader has (a no-op once swept;
            // a launch onto the Quran tab never reaches the launch prewarm's own call). After this
            // reader's own ring has had the cores to itself.
            Task {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                await MushafPageRenderCache.prewarmBookMetrics()
            }
        }
        // The surah was swapped in place (surah picker, next-surah, a search hit). The reader used to be
        // torn down and recreated via `.id(surah.id)` for this - a full rebuild of the 604-page pager on
        // the main thread. Re-seeding the index in the LIVE pager is the cheap equivalent.
        //
        // The picked surah can equal the `surah` prop after the reader paged away from it - no id change.
        // The parent bumps the token on EVERY navigation, so the key always changes.
        //
        // ONE key, and the landing is read from the value the handler is GIVEN (2026-09-21). These were
        // two handlers that read `surah` and `initialAyah` off `self`, and an `onChange` action runs
        // with the view value of the pass that installed it, not the pass that fired it: a Choose Surah
        // pick of 2:255 from al-Kahf re-seeded once as (18, ayah 10) and once as (2, no ayah), and
        // landed on al-Baqarah's first page instead of Ayat al-Kursi's (logged).
        .onChange(of: ReseedKey(surahID: surah.id, ayahID: initialAyah, token: jumpToken)) { key in
            #if DEBUG
            MushafPagerProbe.trace("reseed key surah=\(key.surahID) ayah=\(key.ayahID ?? 0) token=\(key.token) pages=\(pages.count) idx=\(pageIndex)")
            #endif
            reseedToStartingPage(in: pages, surahID: key.surahID, ayahID: key.ayahID)
        }
        .onChange(of: pageIndex) { index in
            #if DEBUG
            MushafPagerProbe.trace("pageIndex \(previousPageIndex) -> \(index) spread=\(spreadActive ? 1 : 0) turning=\(MushafPagerProbe.shared.isTurning ? 1 : 0)")
            #endif
            // The landing this index change was bound for, if a seed, swap or repagination armed one
            // (see `pendingLanding`). Consumed here whatever the page: a swipe that got in first reads
            // its own page, and the landing never outlives the change that follows it.
            let landing = pendingLanding
            if landing != nil { pendingLanding = nil }
            // Off the page the reader opened on (the seed's own change lands ON it): from here every
            // cold page is a turn's, and a turn never fits on the main thread.
            if pagerBand.openingIndex != index { pagerBand.openingIndex = nil }
            // The page moved (a swipe, a seed, a turn's own write): a programmatic turn still waiting on
            // its render is overtaken and must not pull the reader somewhere else after it.
            pagerBand.turnGeneration &+= 1
            // Which way the reader is moving, for the ring's order: a run of swipes keeps the pages
            // AHEAD of it warm first. A seed or a far jump (no previous page yet) stays symmetric.
            let direction = previousPageIndex >= 0 ? (index - previousPageIndex).signum() : 0
            previousPageIndex = index
            // Leaving a page resets its pinch zoom to the fitted view (user rule: same as the PDF) -
            // otherwise the adjacent page stays mounted zoomed-in and greets you magnified on return.
            NotificationCenter.default.post(name: PageZoomScrollView.resetZoomNotification, object: nil)
            reportPosition(on: index, in: pages, landing: landing)
            // `includeCenter` is load-bearing for far jumps (page/juz/surah picker): this onChange runs
            // BEFORE the landing page's body, so without the center the ring's 10 fits were enqueued
            // first on the serial fit queue and the landing page's own fit ran LAST behind all of them -
            // a 5-10 second wait to see the picked page. Center-first makes the landing page the first
            // fit; an ordinary swipe is unaffected (its center is already cached and skips instantly).
            MushafPageRenderCache.prewarm(pages: pages, around: index, includeCenter: true, direction: direction)
            // Turning the page clears every selection: the tap-mark, the multi-select set, and any
            // search-arrival snippet - a new page is a fresh start. Programmatic seeds (initial open,
            // in-place surah swap) are NOT turns - they consume the latch instead of clearing.
            if suppressNextPageTurnClear {
                suppressNextPageTurnClear = false
            } else if didSetInitialPage {
                // Only write when there is something to clear: `highlightedAyah` is the parent's state, so
                // assigning nil over nil re-runs SurahView (and re-installs its toolbar title) on every
                // single swipe.
                if highlightedAyah != nil { highlightedAyah = nil }
                onPageTurned?()
            }
            // Whatever turned the page, a mark the pages now on screen do not hold is dropped. The
            // suppressed clear above exists so that a search hit's or an ayah pick's OWN mark survives
            // the turn that lands on it - and that mark is on the landing page. The mark of the ayah the
            // reader OPENED at is not: it outlived every Choose Surah pick and every recitation-driven
            // turn, and a mode switch lands on the marked ayah first, so Read as List after picking
            // Ibrahim from al-Baqarah reopened al-Baqarah (2026-10-20, the "50/50").
            if let mark = highlightedAyah, pages.indices.contains(index),
               !visiblePageIndices(around: index, in: pages).contains(where: { pages[$0].ayahRefs.contains(mark) }) {
                highlightedAyah = nil
            }
            // A surah opened from its top onto a page it shares: its first ayah is selected, so the
            // page says where the surah asked for begins.
            selectSurahOpening(landing, on: index, in: pages)
            // Page-scoped matches are per-page, so turning the page re-runs the find against the new one. A
            // surah-wide find already holds every match and turning pages is how you STEP through it -
            // resyncing there would throw the position back to the first match on every step.
            if searchActive, findScope == .page { syncMatch(pages: pages, resetIndex: true) }
            // The last read is the position too: picking al-Falaq used to record al-Ikhlas.
            guard let position = readingPosition(on: index, in: pages, landing: landing) else { return }
            saveLastRead(surahID: position.surah.id, ayahID: position.ayah.id)
        }
        .onChange(of: pageSearchText) { _ in syncMatch(pages: pages, resetIndex: true) }
        .onChange(of: findFilters) { _ in syncMatch(pages: pages, resetIndex: true) }
        // The whole-Quran engines, for the Quran scope and a Root search (`landWideFind`).
        .task(id: wideFindAsk()) { await landWideFind(wideFindAsk(), pages: pages) }
        // Follow the recitation ACROSS page boundaries - the list reader's rule (SurahView scrolls on
        // every ayah advance). Without this the accent follow-along vanished the moment recitation
        // crossed onto the next page, and the reader had to be swiped by hand.
        // No hold while a sheet is up (this used to consult the shared sheet-presence counter): the host
        // presents every page-mode sheet now, so a turn under one no longer dismisses it, and the reader
        // keeps following the recitation behind an open tafsir the way the feature promises.
        //
        // It does hold while ayahs are being selected (2026-11-19): the page turning itself between two
        // taps took the ayahs being picked away. The selection is kept either way; the reader follows
        // again from the next boundary after Done.
        .onChange(of: nowPlaying.currentAyahNumber) { ayahID in
            guard didSetInitialPage,
                  !isSelecting,
                  let ayahID,
                  let surahID = nowPlaying.currentSurahNumber,
                  pages.indices.contains(pageIndex) else { return }
            func contains(_ page: MushafPage) -> Bool {
                page.segments.contains { segment in
                    segment.surah.id == surahID && segment.ayahs.contains { $0.id == ayahID }
                }
            }
            // "On screen" is both pages of an open spread: the recitation crossing from the right
            // page to the left one is not a page turn.
            let onScreen = visiblePageIndices(around: pageIndex, in: pages)
            guard !onScreen.contains(where: { contains(pages[$0]) }) else { return }
            guard let target = pages.firstIndex(where: contains), !onScreen.contains(target) else { return }
            // Only follow a NATURAL progression: the next/previous physical page, or a jump within a
            // surah this page already shows. Listening to some unrelated far-away surah from the mini
            // player must not yank the reader across the book.
            let showsPlayingSurah = onScreen.contains { pages[$0].segments.contains { $0.surah.id == surahID } }
            guard isNextToScreen(target, onScreen: onScreen) || showsPlayingSurah else { return }
            // Recitation crossing a page boundary TURNS the page, it doesn't cut to it.
            turnPage(to: target, in: pages)
        }
        // Follow WHOLE-SURAH playback across surah boundaries too. Surah files carry no per-ayah
        // position (`currentAyahNumber` stays nil), so when playback rolls into the next surah the
        // handler above never fires - the reader sat on the finished surah's page. Keyed on the surah:
        // when the new surah starts on another page, turn to it, under the same natural-progression
        // guard (the next/previous physical page, or a page already showing it) so listening to some
        // far-away surah from the mini player never yanks the reader across the book.
        .onChange(of: nowPlaying.currentSurahNumber) { surahID in
            guard didSetInitialPage,
                  !isSelecting,
                  let surahID,
                  nowPlaying.isPlayingSurah,
                  pages.indices.contains(pageIndex) else { return }
            func containsStart(_ page: MushafPage) -> Bool {
                page.segments.contains { $0.surah.id == surahID && $0.ayahs.contains { $0.id == 1 } }
            }
            let onScreen = visiblePageIndices(around: pageIndex, in: pages)
            guard !onScreen.contains(where: { pages[$0].segments.contains { $0.surah.id == surahID } }),
                  let target = pages.firstIndex(where: containsStart),
                  !onScreen.contains(target) else { return }
            guard isNextToScreen(target, onScreen: onScreen) else { return }
            turnPage(to: target, in: pages)
        }
        // A qiraah switch re-paginates the book. Keyed on the QIRAAH, not `pages.count`: dropping ayahs
        // absent from a qiraah never changes the page COUNT (page numbers are per-ayah metadata), so a
        // count-based onChange usually never fired - leaving the prewarm ring and its stored context on
        // the OLD qiraah's pages, which a later geometry change would then compose and cache under the
        // NEW qiraah's signature (wrong page content served from cache).
        .onChange(of: settings.displayQiraahForArabic) { _ in
            reseedAfterRepagination()
        }
        // Kept as a safety net for any other source of a count change (an index past the new end leaves
        // the TabView with no selected tag - a blank pager).
        .onChange(of: pages.count) { count in
            guard count > 0 else { return }
            reseedAfterRepagination()
        }
        .onChange(of: searchActive) { active in
            if active {
                showFindBar()
                pageSearchFocused = true
            } else {
                // Outside whatever animation closed the find: a keyboard dropped inside one drags the
                // chips' scroll view along with it (the X and the whole-Quran button drop it first).
                withTransaction(mushafStillTransaction) { pageSearchFocused = false }
                // The query and the scope are cleared when the bar's room goes, not here: the bar
                // fades out showing what it showed (`hideFindBar`).
                hideFindBar()
            }
        }
        // The mini player, its size and select mode's bar are one-step band changes too, ordered the
        // same way as the fold and the find bar (room before an arrival's fade, a departure's fade
        // before its room goes). The intents live elsewhere (the player, `settings`, the host); the
        // reader owns their ROOM so the pager can take each change in one step.
        .onChange(of: playerActive) { applyPlayerRoom($0) }
        .onChange(of: settings.nowPlayingExpanded) { applyPlayerExpanded($0) }
        .onChange(of: liveLines) { applyPlayerLines($0) }
        .onChange(of: isSelecting) { applySelecting($0) }
        // Folding (or restoring) the bottom bars changes every page's height budget. No handling here:
        // the fold animates the visible page's geometry, and `lastGeometry`'s debounced settle sweep
        // re-warms the ring at the height the pages come to rest at - the same path that covers
        // every bottom-inset change the reader does not take in one step (the mini player's room
        // is one of its own since 2026-10-11, `applyPlayerRoom`). (A fixed post-toggle delay lived
        // here before, and it raced the fold: transient-height fits started mid-animation overwrote
        // the neighbours' fallback renders, which is exactly the "page shows up uncollapsed for a
        // beat" flash it was meant to fix.)
        // Warm the wheel's CANDIDATE while the user is still scrolling it: by the time they tap the
        // checkmark, the page they settled on is usually already composed and the jump lands instantly.
        // Radius 1 keeps each detent to the candidate and its neighbours, and the generation bump inside
        // `prewarm` retires the previous detent's unstarted fits - spinning the wheel fast stays cheap.
        .onChange(of: pagePickerSelection) { candidate in
            guard activePicker == .page, pages.indices.contains(candidate) else { return }
            MushafPageRenderCache.prewarm(pages: pages, around: candidate, radius: 1, includeCenter: true,
                                          at: pickerBaseGeometry)
        }
        .onChange(of: juzPickerSelection) { candidate in
            guard activePicker == .juz,
                  let start = MushafPagination.juzRanges(pages, qiraah: settings.displayQiraahForArabic)[candidate]?.start,
                  pages.indices.contains(start) else { return }
            MushafPageRenderCache.prewarm(pages: pages, around: start, radius: 1, includeCenter: true,
                                          at: pickerBaseGeometry)
        }
        .onChange(of: activePicker) { picker in
            // Picker closed (jump or cancel): re-point the prewarm context at the page on screen.
            // Wheel-browsing moved it to the last CANDIDATE, and a later geometry change re-warms around
            // the stored context - a ring around a page the user never went to, while the real
            // neighbourhood stayed cold. Everything already composed is a cache hit, so this is ~free.
            guard picker == nil else { return }
            MushafPageRenderCache.prewarm(pages: pages, around: pageIndex, includeCenter: true)
        }
    }

    /// Move the pager to `target` the way a SWIPE does: an animated page turn, not an index teleport.
    ///
    /// The `withAnimation` is the whole mechanism, and it is not decorative. A paged `TabView` slides
    /// between pages only when the selection change carries an animation in its transaction; the identical
    /// assignment made outside one swaps the page within a single frame. (Verified frame-by-frame on an
    /// iOS 26 simulator recording: animated = ~10 intermediate frames at 30fps, bare = zero.)
    ///
    /// Used for every PLAYBACK-driven page change - following the recitation across a boundary, and
    /// starting playback on an ayah that lives on another page - so the reader turns the page and reading
    /// carries on, instead of the page being swapped out from under the reciter.
    private func turnPage(to target: Int, in pages: [MushafPage], suppressClear: Bool = true) {
        #if DEBUG
        MushafPagerProbe.trace("turn to=\(target) from=\(pageIndex) spread=\(spreadActive ? 1 : 0)")
        #endif
        // Every request overtakes a turn still waiting on its render, a request for the page already
        // showing included (`turnGeneration`).
        pagerBand.turnGeneration &+= 1
        let generation = pagerBand.turnGeneration
        guard pages.indices.contains(target), target != pageIndex else { return }
        // The other page of the spread already open: nothing turns, the reader's position just moves
        // onto it (footer, last read). Same latch contract as a real turn.
        if spreadActive, spreadLeading(target, in: pages) == spreadLeading(pageIndex, in: pages) {
            if suppressClear { suppressNextPageTurnClear = true }
            pageIndex = target
            return
        }
        pagerBand.turnTarget = (target, generation)
        // Compose the destination BEFORE the turn starts, so the page that slides in is already made.
        // (`.onChange(of: pageIndex)` prewarms too, but that runs as the turn begins.)
        MushafPageRenderCache.prewarm(pages: pages, around: target, radius: 1, includeCenter: true)
        // The turn WAITS for the landing page's render, bounded: prewarming it as the turn began still
        // slid an unmade page in whenever the fit outlasted the slide, which on a far jump (a page the
        // ring never reached) was every time. A cached landing page turns at once; a cold one turns
        // the moment its fit lands, or after 0.4 s regardless: the page is then made on the spot as it
        // comes on screen (`MushafPageRenderCache.renderNow`), so a slow fit costs a beat's pause and
        // never a jump that does not come, or a page with nothing on it.
        MushafPageRenderCache.whenRendered(page: pages[target], within: 0.4) {
            #if DEBUG
            MushafPagerProbe.trace("turn fired to=\(target) idx=\(pageIndex)")
            #endif
            // The reader may have moved on while the fit ran (a swipe, a newer jump).
            guard pagerBand.turnGeneration == generation, pages.indices.contains(target), target != pageIndex
            else { return }
            // A follow/seed is not a user page turn - it must not wipe the mark or the selections. A
            // DELIBERATE jump (the page/juz pickers) passes false: there a new page is a fresh start,
            // exactly as if it had been swiped to. Latched HERE, not before the wait: a turn that the
            // guard above abandons must not leave the latch armed to swallow the next real turn's clear.
            if suppressClear { suppressNextPageTurnClear = true }
            // A tick later, outside whichever update this callback arrived in (`scheduleTurnWrite`): a
            // cache hit calls back synchronously, inside the handler's own update. Over the printed
            // facsimile any PDFKit view still holding first responder is resigned first; a first responder
            // resigned under the slide used to cycle (see `FitFlooredPDFView.releaseFirstResponder`).
            if facsimileDocument != nil {
                DispatchQueue.main.async { MushafFacsimileFocus.release() }
            }
            scheduleTurnWrite(to: target, generation: generation)
        }
    }

    /// The animated selection write of a programmatic turn, one run-loop tick later. Deferred
    /// deliberately: `turnPage` is called from `.onChange` handlers running INSIDE the player
    /// publish's own update pass, and a selection write made there reached the UIPageViewController
    /// without the animated transaction - the page SNAPPED instead of sliding (verified
    /// frame-by-frame: one giant scene step, zero intermediates). Hopping to the next tick puts the
    /// write in a fresh transaction whose animation the pager honors.
    private func scheduleTurnWrite(to target: Int, generation: Int) {
        DispatchQueue.main.async {
            // The reader may have moved on meanwhile (a swipe, a newer jump: `turnGeneration`).
            guard pagerBand.turnGeneration == generation, target != pageIndex else { return }
            withAnimation(.easeInOut(duration: 0.35)) { pageIndex = target }
            #if DEBUG
            MushafPagerProbe.trace("turn wrote to=\(target) idx=\(pageIndex)")
            #endif
        }
    }

    /// Left and right arrow keys turn the page (Abu, 2026-10-02: "allow me to use arrow keys left and
    /// right to skip pages"). A mushaf is bound on the right and read leftward, so the next page lies to
    /// the LEFT: left arrow goes forward, right arrow goes back, the way the key points being the way the
    /// page you land on lies, exactly as a swipe would carry you. In an open book it moves a whole spread.
    ///
    /// The keys arrive through the pager (`MushafPageViewController`). They used to be SwiftUI keyboard
    /// shortcuts on zero-size buttons, and on an iPad those never fired: measured on an iPad simulator
    /// 2026-12-01, every press reached the app and none reached the shortcut, with nothing first
    /// responder and even with a reader view first responder (Abu: "sometimes it works it sometimes
    /// doesnt").
    ///
    /// A press while a turn is still sliding turns again from where that turn is headed: the pager
    /// slides on at its next rest (`MushafPagerView.Coordinator.show`). Only a finger on the page (or a
    /// trackpad swipe still running) holds a press back.
    private func arrowKeyTurn(forward: Bool, in pages: [MushafPage]) {
        guard !pages.isEmpty, activePicker == nil, !pageSearchFocused,
              !MushafPagerProbe.shared.isMoving else { return }
        // From the page a turn still waiting on its render is headed for, when one is (`turnTarget`):
        // from the page on screen, a left then a right before the first landed went forward one and
        // back two. Back at the page on screen, `turnPage` turns nothing and drops the waiting turn.
        let waiting = pagerBand.turnTarget.flatMap {
            $0.generation == pagerBand.turnGeneration && pages.indices.contains($0.index) ? $0.index : nil
        }
        let onScreen = visiblePageIndices(around: waiting ?? pageIndex, in: pages)
        guard let first = onScreen.first, let last = onScreen.last else { return }
        // Back lands on the previous spread's FIRST page, where a swipe back lands.
        let target = forward ? last + 1 : spreadLeading(first - 1, in: pages)
        guard pages.indices.contains(target) else { return }
        // A deliberate turn, as a swipe is: the page's selections clear as they would after one.
        turnPage(to: target, in: pages, suppressClear: false)
    }

    /// Jump the live pager to this `surah`'s starting page (shared by the `surah.id` and `jumpToken`
    /// onChange handlers - an in-place surah swap from the picker, next-surah, a search hit, or "go to
    /// what's playing"). EVERY jump turns the page like a real swipe now, in whichever direction the
    /// target lies (user rule: "as if I was actually swiping, whether it goes back or forward") - the
    /// old instant landing for deliberate navigation is gone. `turnPage` keeps the arrival highlight a
    /// search hit or picker set (its suppressed page-turn clear).
    private func reseedToStartingPage(in pages: [MushafPage], surahID: Int, ayahID: Int?) {
        let landing = startingLanding(in: pages, surahID: surahID, ayahID: ayahID)
        let target = landing.pageIndex
        #if DEBUG
        MushafPagerProbe.trace("reseed target=\(target) idx=\(pageIndex) landing=\(landing.surahID):\(landing.ayahID ?? 0)")
        #endif
        if target != pageIndex {
            pendingLanding = landing
            turnPage(to: target, in: pages)
            // `.onChange(of: pageIndex)` reports (from the landing) + prewarms + saves.
        } else {
            // The same page (al-Falaq picked while on the page al-Ikhlas opens): nothing turns, and the
            // position moves onto the picked surah: title, header, anchor and last read alike. Its
            // first ayah is selected, as it is when the pick turns the page.
            reportPosition(on: target, in: pages, landing: landing)
            selectSurahOpening(landing, on: target, in: pages)
            if let position = readingPosition(on: target, in: pages, landing: landing) {
                saveLastRead(surahID: position.surah.id, ayahID: position.ayah.id)
            }
        }
    }

    /// After a repagination (qiraah switch): keep the READING POSITION - re-resolve the page holding the
    /// current anchor ayah in the NEW pages - clamp if it can't be resolved, and re-prewarm so the ring
    /// (and its stored context) is composed from the new pages under the new settings signature.
    private func reseedAfterRepagination() {
        // Re-derived HERE, never taken from the handler's capture: an `onChange` action runs with the
        // `pages` of the body pass that installed it, which after a riwayah switch is still the OLD
        // riwayah's pagination (fit trace, 2026-09-15). Re-prewarming from that array composed the old
        // page boundaries with the new riwayah's text under the new signature - Hafs page 13 holding
        // Warsh's 83-87, sized by the persisted fit numbers of 84-88 - and resolved the anchor in the
        // wrong book. The lookup is free: the body pass that fired this handler just built it.
        let pages = MushafPagination.pages(quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
        guard !pages.isEmpty else { return }
        // The page NUMBER first. Every riwayah sets the same 604 Madinah pages, while the first row's id
        // names another verse in another count: Hafs page 107 (which opens with 5:3) became Warsh's 106,
        // whose 5:3 is Hafs's 5:2 (2026-10-04; 92 of 604 pages moved from Hafs to Warsh, 166 back). The
        // ayah anchor stays the fallback, for a page the new pagination does not have.
        let byNumber = currentAnchorPage.flatMap { number in pages.firstIndex { $0.page == number } }
        let byAnchor = currentAnchor.flatMap {
            MushafPagination.pageIndex(surahID: $0.surahID, ayahID: $0.ayahID, in: pages)
        }
        if let target = byNumber ?? byAnchor,
           pages.indices.contains(target), target != pageIndex {
            // A re-seed is not a user page turn - don't wipe the mark/selections. The pageIndex change
            // reports + prewarms via its own onChange, from the anchor where the new page still holds
            // its surah, so a riwayah switch keeps the position's surah rather than the page's top one.
            suppressNextPageTurnClear = true
            if let anchor = currentAnchor {
                pendingLanding = MushafPageLanding(pageIndex: target, surahID: anchor.surahID, ayahID: anchor.ayahID)
            }
            seedPageIndex(target)
        } else {
            if pageIndex >= pages.count { seedPageIndex(pages.count - 1) }
            // Index unchanged (the common case - page boundaries rarely shift): still refresh the ring
            // and its context against the NEW pages. Center included: the new settings signature made the
            // VISIBLE page cold too, and without the center its refit would queue behind the whole ring.
            MushafPageRenderCache.prewarm(pages: pages, around: pageIndex, includeCenter: true)
        }
    }

    /// Recompute the current page's matches and light up the active one (via the shared highlight).
    private func syncMatch(pages: [MushafPage], resetIndex: Bool) {
        // The engines have not answered this text yet: the list in hand is an older text's, and
        // nothing is lit or turned to from it (`landWideFind` calls back here).
        guard !widePending else { return }
        let matches = matchesOnPage(pages)
        if resetIndex {
            // A find that reaches past the page starts from where the reader IS: its first match on
            // this page or after it, wrapping to the first of all. From the far start it threw the
            // reader to the top of the surah, and of the whole Quran it would be al-Fatihah.
            currentMatchIndex = findScope == .page ? 0 : (matches.firstIndex { $0.pageIndex >= pageIndex } ?? 0)
        }
        guard !matches.isEmpty else {
            // A LIVE query with zero matches clears the selection outright - keeping the previous
            // keystroke's ayah lit read as "this still matches" when nothing does. An EMPTY query
            // (bar just opened, text cleared, bar closing) leaves the selection alone, so closing
            // the find bar still keeps whatever the search had landed on.
            if !pageSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, highlightedAyah != nil {
                withAnimation(.easeInOut(duration: 0.15)) { highlightedAyah = nil }
            }
            return
        }
        currentMatchIndex = min(currentMatchIndex, matches.count - 1)
        let match = matches[currentMatchIndex]
        highlightedAyah = match.ref
        // A surah-wide find can land its first match on a page other than the one on screen - take the
        // reader there, the way tapping through the matches does. Through `turnPage`, which composes the
        // landing page before the animated write and defers the write out of this update (Quality
        // Guide G6).
        if findScope != .page, match.pageIndex != pageIndex, pages.indices.contains(match.pageIndex) {
            turnPage(to: match.pageIndex, in: pages, suppressClear: true)
        } else if findScope != .page, match.pageIndex == pageIndex {
            // The match is on this page: a turn to an earlier match, still waiting on its render, must
            // not carry the reader off it (`turnGeneration`).
            pagerBand.turnGeneration &+= 1
        }
    }

    /// Changes how far the find reaches, and takes its first match there. The surah is the one on
    /// screen, captured (see `findSurahID`). Not animated: an animated selection makes a segmented
    /// control's indicator slide, snap back and slide again.
    private func setFindScope(_ scope: MushafFindScope, pages: [MushafPage]) {
        guard scope != findScope else { return }
        settings.hapticFeedback()
        findWide = scope == .quran
        findSurahID = scope == .surah && pages.indices.contains(pageIndex) ? pages[pageIndex].displayedSurah?.id : nil
        syncMatch(pages: pages, resetIndex: true)
    }

    /// Step to the previous/next match, wrapping around, and light it up. In a surah-wide find the match may
    /// be on another page, so this turns to it - and suppresses the page-turn clear, which would otherwise
    /// wipe the very selection the step just made.
    private func goToMatch(_ delta: Int, pages: [MushafPage]) {
        let matches = matchesOnPage(pages)
        guard !matches.isEmpty, !widePending else { return }
        settings.hapticFeedback()
        currentMatchIndex = (currentMatchIndex + delta + matches.count) % matches.count
        let match = matches[currentMatchIndex]
        withAnimation(.easeInOut(duration: 0.15)) {
            highlightedAyah = match.ref
        }
        if match.pageIndex != pageIndex, pages.indices.contains(match.pageIndex) {
            turnPage(to: match.pageIndex, in: pages, suppressClear: true)
        } else {
            // Back on this page: the step to a match elsewhere, if its turn still waits on the render,
            // is overtaken (`turnGeneration`).
            pagerBand.turnGeneration &+= 1
        }
    }

    /// The typed query understood as a REFERENCE rather than text - the list search's `getSurahAndAyah`
    /// lanes, brought to page mode: "2:255", "Baqarah:255", "Baqarah 255", Arabic numerals, and every
    /// English surah spelling `resolveSurahIdentifier` knows. A bare surah name resolves to the surah
    /// alone (ayah nil = its first page); a bare NUMBER offers the ayah in the surah on screen first
    /// ("255" while reading al-Baqarah) and the surah with that number second - both rows when both
    /// parse, so "2" can mean 2:2 here or Surah al-Baqarah without the reader losing either. Additive:
    /// the text matches below keep working - this only decides which "Go to" rows are offered above them.
    private func referenceJumpTargets(scope: Surah?) -> [(surah: Surah, ayahID: Int?)] {
        let raw = pageSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return [] }

        // An ayah the DISPLAYED riwayah numbers: checked against Hafs, "2:286" passed in Warsh (285
        // ayahs in al-Baqarah) and landed on the surah's first page with a non-existent ayah marked
        // (Quality Guide A6).
        let qiraah = settings.displayQiraahForArabic
        func exists(_ surahID: Int, _ ayahID: Int) -> Bool {
            quranData.ayah(surah: surahID, ayah: ayahID)?.existsInQiraah(qiraah, surahID: surahID) ?? false
        }

        // Western AND Arabic-Indic/Eastern digits - `applyingTransform(.toLatin)` does not touch
        // digits, so the mapping is explicit (the same lane the list's `arabicToEnglishNumber` covers).
        func number(_ token: String) -> Int? {
            if let n = Int(token) { return n }
            let digitMap: [Character: Character] = [
                "٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4",
                "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9",
                "۰": "0", "۱": "1", "۲": "2", "۳": "3", "۴": "4",
                "۵": "5", "۶": "6", "۷": "7", "۸": "8", "۹": "9"
            ]
            guard token.contains(where: { digitMap[$0] != nil }) else { return nil }
            return Int(String(token.map { digitMap[$0] ?? $0 }))
        }

        // "S:A" - surah by name or number before the colon, ayah number after it.
        let colonParts = raw.split(separator: ":").map { String($0).trimmingCharacters(in: .whitespaces) }
        if colonParts.count == 2 {
            guard let surah = quranData.resolveSurahIdentifier(colonParts[0]),
                  let ayah = number(colonParts[1]),
                  exists(surah.id, ayah) else { return [] }
            return [(surah, ayah)]
        }
        guard colonParts.count == 1 else { return [] }

        // A bare number: this surah's ayah first, the surah with that number second.
        if let n = number(raw) {
            var targets: [(surah: Surah, ayahID: Int?)] = []
            if let scope, exists(scope.id, n) {
                targets.append((scope, n))
            }
            if (1...114).contains(n), let surah = quranData.surah(n) {
                targets.append((surah, nil))
            }
            return targets
        }

        // "Baqarah 255" - the colon form with a space, since that's how it gets typed half the time.
        let words = raw.split(separator: " ").map(String.init)
        if words.count >= 2, let ayah = number(words[words.count - 1]),
           let surah = quranData.resolveSurahIdentifier(words.dropLast().joined(separator: " ")),
           exists(surah.id, ayah) {
            return [(surah, ayah)]
        }

        // A bare surah name: offer the surah itself. Requiring a resolvable name keeps ordinary
        // word searches from sprouting a bogus jump row. PLAINLY named: the resolver alone accepts any
        // run of letters inside any alias, which offered al-Hijr (also called ربما) for the word رب.
        if let surah = quranData.resolveSurahIdentifier(raw), quranData.plainlyNames(raw, surah: surah) {
            return [(surah, nil)]
        }
        return []
    }

    /// Take the reader to a typed reference: the same move a search hit makes - turn to the page,
    /// light the ayah (kept after the bar closes, exactly like a find selection), close the find.
    ///
    /// The turn goes through `turnPage`, like every other programmatic jump, and the find bar closes
    /// in a transaction of its own. This used to `seedPageIndex` inside ONE `withAnimation` with
    /// `searchActive = false`: the mounted window and the pager's selection changed together in the
    /// same animated transaction that removed the find bar and dropped the keyboard, and SwiftUI never
    /// converged - the departure page stayed alive for its removal transition, the two pages laid out
    /// at bands a point apart, and the render loop re-ran every few milliseconds at 100% CPU until
    /// the watchdog killed the app (Abu, 2026-09-22: "20:6", Go to, crash; reproduced with idb taps
    /// on the 17 Pro simulator, `sample` showed one `_UIHostingView.layoutSubviews` that never
    /// returned). `turnPage` mounts the destination first and animates the selection on the next
    /// tick, with the mounted set held still through the slide.
    private func jumpToReference(_ target: (surah: Surah, ayahID: Int?), pages: [MushafPage]) {
        guard let index = MushafPagination.pageIndex(surahID: target.surah.id, ayahID: target.ayahID, in: pages) else { return }
        settings.hapticFeedback()
        // The keyboard goes first, on its own: the field resigns before the bar that holds it leaves.
        pageSearchFocused = false
        // The bar's room goes NOW, without the usual fade: the band must be settled before the turn's
        // slide starts, never change underneath it.
        hideFindBar(immediately: true)
        withAnimation(.easeInOut) { searchActive = false }
        if let ayahID = target.ayahID {
            withAnimation(.easeInOut(duration: 0.15)) {
                highlightedAyah = HighlightedAyahRef(surahID: target.surah.id, ayahID: ayahID)
            }
        }
        // `suppressClear`: the arrival highlight is the point of the jump, so the turn must not wipe it.
        turnPage(to: index, in: pages, suppressClear: true)
    }

    /// The find bar's side margin inside the controls row's slot: the row's own (`pageBottomControlsBar`
    /// and the footer pill both pad 24), so the three line up.
    private static var findBarSideMargin: CGFloat { 24 }

    /// The find bar over the controls row's slot (`FindBarSlotKey`, in this overlay's space), lifted while
    /// the keyboard is up to sit just above it. `room` is the overlay's own size, which the keyboard
    /// shortens (the page's never does). Centered on the slot, so the bar covers the row it replaces.
    private func findBarOverlay(pages: [MushafPage], matches: [MushafFindMatch], slot: CGRect, room: CGSize) -> some View {
        let lift = max(0, slot.maxY - (room.height - 4))
        return pageFindBar(pages: pages, matches: matches)
            .frame(width: slot.width)
            .position(x: slot.midX, y: slot.midY - lift)
            .opacity(findBarVisible ? 1 : 0)
            .allowsHitTesting(findBarVisible)
    }

    /// The in-page find bar: a text field, a match counter with up/down and a close button. How far
    /// it reaches (this page, the surah, the whole Quran) is one switch in the card that hangs over
    /// it while the field is focused (`findCard`), each scope with its count, so a page with nothing
    /// on it is never a dead end: the switch says where the matches are.
    /// `matches` comes from the body's shared fold, so it runs once per keystroke.
    private func pageFindBar(pages: [MushafPage], matches: [MushafFindMatch]) -> some View {
        let hasQuery = !pageSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        // The surah to widen INTO: the one the page on screen is showing.
        let scopeSurah = pages.indices.contains(pageIndex) ? pages[pageIndex].displayedSurah : nil
        let refTargets = hasQuery ? referenceJumpTargets(scope: scopeSurah) : []
        let scope = findScope
        // A phone in landscape has no height to spare (the page band under the bars is about 150 pt,
        // and the full three-row bar took 120 of it, leaving the pages on their spinners): the card
        // goes, and its choices join the field's row as one chip with a menu (`findScopeMenu`), so
        // the bar is one row there.
        let compact = verticalSizeClass == .compact
        let placeholder: LocalizedStringKey = scope == .quran ? "Search the whole Quran"
            : scope == .surah ? "Search this surah" : "Search this page"

        // ONE row: the field, its counter and arrows, and the X, drawn over the controls row
        // (`findBarOverlay`). The card HANGS above it, over the page, while the field is focused
        // (`findHangingRows`); once the keyboard goes, this row alone stays.
        // Landscape: the row is about 240 pt (measured on the 17 Pro), so it is drawn tight and
        // without the magnifier, and what is left goes to the field.
        return HStack(spacing: compact ? 6 : 10) {
            if !compact {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
            }

            TextField(placeholder, text: $pageSearchText)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .focused($pageSearchFocused)
                .submitLabel(.search)
                // One height, focused or not: an editing field is a point taller (125.67 against
                // 126.67 for the bar, measured), and the page's band followed it, so every time the
                // keyboard came or went the page refitted by a point.
                .frame(height: findFieldHeight)

            if hasQuery {
                Text("\(matches.isEmpty ? 0 : currentMatchIndex + 1)/\(matches.count)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(matches.isEmpty ? .secondary : .primary)
                    // One line, at its own width: squeezed in landscape it broke into "0", "/", "0".
                    .lineLimit(1)
                    .fixedSize()

                Button { goToMatch(-1, pages: pages) } label: {
                    Image(systemName: "chevron.up").font(.body.weight(.semibold))
                }
                .disabled(matches.isEmpty)

                Button { goToMatch(1, pages: pages) } label: {
                    Image(systemName: "chevron.down").font(.body.weight(.semibold))
                }
                .disabled(matches.isEmpty)
            }

            if compact {
                findScopeMenu(pages: pages, scopeSurah: scopeSurah, hasQuery: hasQuery)
            }

            Button {
                settings.hapticFeedback()
                // The keyboard goes first, outside the close's animation (see `searchActive`'s
                // onChange): dropped inside it, the chips below slid out of their row and over
                // the page as the keyboard went.
                pageSearchFocused = false
                withAnimation(.easeInOut) { searchActive = false }
            } label: {
                Image(systemName: "xmark").font(.body.weight(.semibold))
            }
            .accessibilityLabel("Close search")
        }
        .foregroundStyle(settings.accentColor.color)
        .padding(.horizontal, compact ? 10 : 14)
        .padding(.vertical, 8)
        .conditionalGlassEffect(rectangle: true)
        // The controls row's own side margin, so the bar lines up with the footer pill under it.
        .padding(.horizontal, Self.findBarSideMargin)
        // What comes and goes (the card with the keyboard, the "Go to" rows and the no-matches note
        // as you type) HANGS above the bar, over the page, the bar's own size never changing: the
        // page-mode rule for anything transient (`jumpPickerOverlay` is the other).
        .overlay(alignment: .top) {
            findHangingRows(pages: pages, scopeSurah: scopeSurah, matches: matches,
                            targets: refTargets, hasQuery: hasQuery, compact: compact)
                .padding(.bottom, 6)
                .alignmentGuide(.top) { $0[.bottom] }
        }
        .sheet(isPresented: $showFindFilterSheet) {
            QuranSearchFilterSheet(filters: $findFilters, surahs: [], inReader: true)
                .smallMediumSheetPresentation()
        }
    }

    /// How many matches each scope holds, for the switch: the page, the surah on screen (the one the
    /// find was widened into, once it was), and the whole Quran. Nil where there is nothing to say
    /// yet (the engines' answer for this text still on its way) or no such scope.
    private func findCounts(in pages: [MushafPage], scopeSurah: Surah?) -> (page: Int?, surah: Int?, quran: Int?) {
        let ask = wideFindAsk()
        let answered = !ask.isEmpty && wideFind.ask == ask
        // Under Root every scope reads the engines' answer.
        let local = !ask.byRoot || answered
        let surahID = findSurahID ?? scopeSurah?.id
        return (
            page: local ? matches(in: pages, scope: .page, surahID: nil).count : nil,
            surah: local && surahID != nil ? matches(in: pages, scope: .surah, surahID: surahID).count : nil,
            quran: answered && (ask.byRoot || !ask.term.isEmpty) ? wideMatches(in: pages, scope: .quran, surahID: nil).count : nil
        )
    }

    /// Everything that hangs over the find bar, over the page, never growing the bar's room. Always:
    /// the typed-reference "Go to" rows and the no-matches note (`findResultRows`). While the field
    /// is focused: the card (`findCard`), the typing-time choices. In compact height the choices
    /// ride in the field's row as one menu (`findScopeMenu`) and there is no card.
    @ViewBuilder
    private func findHangingRows(pages: [MushafPage], scopeSurah: Surah?, matches: [MushafFindMatch],
                                 targets: [(surah: Surah, ayahID: Int?)], hasQuery: Bool,
                                 compact: Bool) -> some View {
        let showsCard = !compact && pageSearchFocused
        let counts = hasQuery && (showsCard || matches.isEmpty) ? findCounts(in: pages, scopeSurah: scopeSurah) : nil
        // Read from the bar upward: the card sits on it, and the typed-reference rows and the
        // no-matches note on top, where they come and go without moving it.
        VStack(spacing: 5) {
            // With the card up, its switch already says it ("Page 0") and where the matches are
            // instead: the note and the widen button are for the bar alone.
            let cameUpEmpty = hasQuery && matches.isEmpty && !widePending && !showsCard
            findResultRows(pages: pages, targets: targets,
                           // Not beside a reference jump ("Go to 2:255" plus "no matches" reads as a
                           // shrug); the widen button stays, since it is a way on, not a verdict.
                           showsNoMatches: cameUpEmpty && targets.isEmpty,
                           offersWiden: cameUpEmpty,
                           counts: showsCard ? nil : counts,
                           showsList: showsCard && findScope == .quran && !matches.isEmpty)

            if showsCard {
                findCard(pages: pages, scopeSurah: scopeSurah, counts: counts)
            }
        }
        // The rows come and go with the keyboard on a fade of their own: the focus writes around them
        // run in the reader's still transaction (no animation), right for the band and wrong for a row
        // appearing over the page.
        .animation(.easeInOut(duration: 0.15), value: pageSearchFocused)
    }

    /// The find's choices, in ONE card over the bar (Abu, 2026-12-21: "make mushaf search better
    /// whether searching on page or surah or global"). Where: the scope switch, with the filters
    /// button that opens the Search Filters sheet. What: Word or Root, when the typed Arabic word
    /// has a root. It replaced two scope buttons that named the OTHER state ("Search this Surah"
    /// while on the page), a button that left the reader for the Quran tab, and a row of filter
    /// chips: four separate pieces of glass with the page showing between them.
    private func findCard(pages: [MushafPage], scopeSurah: Surah?, counts: (page: Int?, surah: Int?, quran: Int?)?) -> some View {
        let known = findRoots?.asked == wideFindAsk().words ? findRoots : nil
        // As soon as Arabic is typed, never waiting on the roots: a row that arrives late grows
        // the card under the finger (`QuranWordRootSwitch.offered`).
        let offersRoot = QuranWordRootSwitch.offered(for: pageSearchText)
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                findFiltersButton
                findScopeSwitch(pages: pages, scopeSurah: scopeSurah, counts: counts)
            }
            if offersRoot {
                QuranWordRootSwitch(filters: $findFilters, known: known,
                                    typedWords: QuranWordRootSwitch.wordCount(pageSearchText), drawn: true)
            }
        }
        .padding(8)
        .conditionalGlassEffect(rectangle: true)
        .padding(.horizontal, Self.findBarSideMargin)
    }

    /// Where the find looks: Page, Surah, Quran, each with how many matches it holds. A state, shown
    /// (`searching.md`: "Clearly display the current scope of a search"), where the old buttons
    /// were actions named for the scope you were NOT in. Surah needs a surah on screen; Simple Mode
    /// leaves the whole Quran to the Quran tab's own search (`.findWholeQuran`).
    private func findScopeSwitch(pages: [MushafPage], scopeSurah: Surah?,
                                 counts: (page: Int?, surah: Int?, quran: Int?)?) -> some View {
        var segments: [DrawnSegmentedSwitch<MushafFindScope>.Segment] = [
            .init(value: .page, title: String(localized: "Page"), count: counts?.page)
        ]
        if scopeSurah != nil || findSurahID != nil {
            segments.append(.init(value: .surah, title: String(localized: "Surah"), count: counts?.surah))
        }
        if !settings.hides(.findWholeQuran) {
            segments.append(.init(value: .quran, title: String(localized: "Quran"), count: counts?.quran))
        }
        // Drawn, not a native segmented `Picker`: the card hangs over the page, outside the bar,
        // and a native one took no touches there (`DrawnSegmentedSwitch`).
        return DrawnSegmentedSwitch(label: "Where to Search", segments: segments, selection: findScope) {
            setFindScope($0, pages: pages)
        }
    }

    /// A phone in landscape: the find's choices in ONE chip, a menu (`pop-up-buttons.md`: a
    /// pop-up button "when space is limited"). The bar's row there is about 240 pt, and the switch,
    /// the filters button and the field did not fit it together: the field was squeezed to nothing
    /// and the bar ran off the screen (measured 2026-12-21). The chip is the scope's own symbol
    /// (its name would cost the field a third of what is left); its menu holds the three scopes by
    /// name with their counts, Word or Root, and the door to the filters.
    private func findScopeMenu(pages: [MushafPage], scopeSurah: Surah?, hasQuery: Bool) -> some View {
        let scope = findScope
        let name = scope == .quran ? String(localized: "Quran")
            : scope == .surah ? String(localized: "Surah") : String(localized: "Page")
        func title(_ name: String, _ count: Int?) -> String {
            count.map { "\(name) (\($0))".localizedDigits } ?? name
        }
        return Menu {
            let counts = hasQuery ? findCounts(in: pages, scopeSurah: scopeSurah) : nil
            MenuChoiceRows(
                String(localized: "Where to Search"),
                choices: [
                    MenuChoice(MushafFindScope.page, title(String(localized: "Page"), counts?.page), systemImage: "doc"),
                ] + (scopeSurah != nil || findSurahID != nil
                     ? [MenuChoice(.surah, title(String(localized: "Surah"), counts?.surah), systemImage: "book.closed")] : [])
                  + (settings.hides(.findWholeQuran)
                     ? [] : [MenuChoice(.quran, title(String(localized: "Quran"), counts?.quran), systemImage: "books.vertical")]),
                selection: findScope
            ) { setFindScope($0, pages: pages) }
            if QuranWordRootSwitch.offered(for: pageSearchText) {
                MenuChoiceRows(String(localized: "Word or Root"), choices: [
                    MenuChoice(false, String(localized: "Word"), systemImage: "character.ar"),
                    MenuChoice(true, String(localized: "Root"), systemImage: "arrow.branch"),
                ], selection: findFilters.byRoot) { findFilters.byRoot = $0 }
            }
            Button { showFindFilterSheet = true } label: {
                Label("Search Filters", systemImage: "slider.horizontal.3")
            }
        } label: {
            Image(systemName: scope == .quran ? "books.vertical" : scope == .surah ? "book.closed" : "doc.text")
                .font(.footnote.weight(.semibold))
                .frame(width: 30, height: 30)
                .background(Circle().fill(settings.accentColor.color.opacity(0.14)))
                .contentShape(Circle())
        }
        // The keyboard first: a menu whose label changes over a live keyboard aborted (`endsEditingOnTouch`).
        .endsEditingOnTouch()
        .accessibilityLabel("Where to Search")
        .accessibilityValue(name)
    }

    /// The door to the find's Search Filters sheet (Match, Several Words, Without, Search In, and
    /// Word or Root): the filter row's own first button, with how many filters are set.
    private var findFiltersButton: some View {
        let active = findFilters.activeCount
        return Button {
            settings.hapticFeedback()
            showFindFilterSheet = true
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "slider.horizontal.3")
                if active > 0 {
                    Text("\(active)")
                        .monospacedDigit()
                }
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .frame(height: 32)
            .foregroundStyle(active > 0 ? Color.white : settings.accentColor.color)
            .background(Capsule().fill(active > 0 ? settings.accentColor.color : settings.accentColor.color.opacity(0.14)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("All search filters")
    }

    /// The find bar's transient rows, hung over it (`pageFindBar`). The typed-reference rows: "2:255" /
    /// "Baqarah 255" / a bare surah name offers a direct jump, the way the list search's SURAH / AYAH
    /// result sections answer the same queries, first because when one appears it is almost always what
    /// was meant. Then the dead-end note, once the reader has actually come up empty on whatever they
    /// scoped to; not beside a reference jump ("Go to 2:255" plus "no matches" reads as a shrug). With
    /// the card away (`counts`), the note comes with the one tap that widens the find to the nearest
    /// scope that does hold a match. `showsList`: the whole Quran's matches, as the Quran tab's list.
    /// On glass, since they sit over the page's text.
    @ViewBuilder
    private func findResultRows(pages: [MushafPage], targets: [(surah: Surah, ayahID: Int?)],
                                showsNoMatches: Bool, offersWiden: Bool,
                                counts: (page: Int?, surah: Int?, quran: Int?)?,
                                showsList: Bool) -> some View {
        let scope = findScope
        // The nearest wider scope that holds a match, one tap away.
        let widenToSurah = offersWiden && scope == .page ? counts?.surah.flatMap { $0 > 0 ? $0 : nil } : nil
        let widenToQuran = offersWiden && widenToSurah == nil && scope != .quran && !settings.hides(.findWholeQuran)
            ? counts?.quran.flatMap { $0 > 0 ? $0 : nil } : nil
        if !targets.isEmpty || showsNoMatches || showsList || widenToSurah != nil || widenToQuran != nil {
            VStack(spacing: 5) {
                ForEach(Array(targets.enumerated()), id: \.offset) { _, target in
                    Button {
                        jumpToReference(target, pages: pages)
                    } label: {
                        scopeButtonLabel(
                            target.ayahID.map { String(localized: "Go to \(target.surah.displayName) \(target.surah.id):\($0)") }
                                ?? String(localized: "Go to Surah \(target.surah.displayName)"),
                            systemImage: "arrow.turn.down.right",
                            color: settings.accentColor.color
                        )
                    }
                    .buttonStyle(.plain)
                }

                if showsList {
                    // Every match as a list: the Quran tab's own search, with the text handed over.
                    Button {
                        settings.hapticFeedback()
                        let query = pageSearchText
                        pageSearchFocused = false
                        QuranSearchHandoff.shared.request(query)
                        // The bar leaves with the reader. Closing it here fitted the page again under the pop's
                        // slide; beside the search on an iPad, where the reader stays, it closes a moment later.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            withAnimation(.easeInOut) { searchActive = false }
                        }
                    } label: {
                        scopeButtonLabel(String(localized: "See All as a List"), systemImage: "list.bullet",
                                         color: settings.accentColor.color)
                    }
                    .buttonStyle(.plain)
                }

                if showsNoMatches {
                    Text(scope == .quran ? "No matches in the Quran."
                         : scope == .surah ? "No matches in this surah." : "No matches on this page.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .conditionalGlassEffect()
                }

                if let found = widenToSurah {
                    Button { setFindScope(.surah, pages: pages) } label: {
                        scopeButtonLabel("\(String(localized: "Search this Surah")) (\(found))".localizedDigits,
                                         systemImage: "book.closed", color: settings.accentColor.color)
                    }
                    .buttonStyle(.plain)
                } else if let found = widenToQuran {
                    Button { setFindScope(.quran, pages: pages) } label: {
                        scopeButtonLabel("\(String(localized: "Search the whole Quran")) (\(found))".localizedDigits,
                                         systemImage: "text.magnifyingglass", color: settings.accentColor.color)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Self.findBarSideMargin)
        }
    }

    /// `fillsRowHeight`: the scope row's pair, one height when either title wraps.
    private func scopeButtonLabel(_ title: String, systemImage: String, color: Color,
                                  maxWidth: CGFloat = .infinity, fillsRowHeight: Bool = false) -> some View {
        let capped = maxWidth != .infinity
        return Label(title, systemImage: systemImage)
            .font(.caption)
            // Capped beside the field (a compact height) the bar holds one line, so the title shrinks
            // there. At full width it takes a second line instead, the pair never at two sizes (Abu,
            // 2026-12-10: "it's chopped").
            .lineLimit(capped ? 1 : 2)
            .minimumScaleFactor(capped ? 0.6 : 1)
            .multilineTextAlignment(.center)
            .foregroundColor(color)
            .frame(maxWidth: maxWidth, maxHeight: fillsRowHeight ? .infinity : nil)
            .padding(.vertical, 7)
            .padding(.horizontal, maxWidth == .infinity ? 0 : 10)
            .conditionalGlassEffect(rectangle: true)
    }

    /// The single gate on "which surah am I in": the position's surah (`MushafPagination.readingPosition`).
    /// Every page turn reports, but only one whose position is in a different surah gets past the id
    /// check - so an intra-surah turn writes nothing, re-renders nothing, and notifies nobody. Doing the
    /// comparison HERE (rather than in the parent's callback) is the point: the parent's guard could only
    /// ever fire after the reader had already pushed a value at it on every single swipe.
    private func reportSurah(_ surah: Surah) {
        guard headerSurah?.id != surah.id else { return }
        headerSurah = surah
        onSurahChange?(surah)
    }

    /// The position on the page at `index` - `landing` honoured only when it is bound to that page.
    private func readingPosition(on index: Int, in pages: [MushafPage],
                                 landing: MushafPageLanding?) -> (surah: Surah, ayah: Ayah)? {
        guard pages.indices.contains(index) else { return nil }
        let bound = landing.flatMap { $0.pageIndex == index ? (surahID: $0.surahID, ayahID: $0.ayahID) : nil }
        return MushafPagination.readingPosition(on: pages[index], landing: bound)
    }

    /// Reports the position on the page at `index`: its surah to the header and the parent's title, its
    /// (surah, ayah) as the anchor.
    private func reportPosition(on index: Int, in pages: [MushafPage], landing: MushafPageLanding?) {
        guard let position = readingPosition(on: index, in: pages, landing: landing) else { return }
        #if DEBUG
        MushafPagerProbe.trace("report idx=\(index) page=\(pages[index].page) position=\(position.surah.id):\(position.ayah.id) landing=\(landing.map { "\($0.pageIndex)/\($0.surahID):\($0.ayahID ?? 0)" } ?? "none") first=\(pages[index].firstSurah?.id ?? 0):\(pages[index].firstAyah?.id ?? 0)")
        #endif
        reportSurah(position.surah)
        if let onScreenAyahs {
            onScreenAyahs(visiblePageIndices(around: index, in: pages).flatMap { i in
                pages[i].segments.flatMap { segment in
                    segment.ayahs.map { HighlightedAyahRef(surahID: segment.surah.id, ayahID: $0.id) }
                }
            })
        }
        reportAnchor(surah: position.surah, ayah: position.ayah, page: pages[index])
    }

    /// The reader's pinned surah header, in its smallest form: revelation symbol, ayah/page summary at
    /// caption2, favourite star - hugging the navigation bar with a hair of padding. Tap for the surah
    /// info sheet; the star keeps its own tap.
    ///
    /// Folded, it is the reader's only bar, so it carries what the folded-away footer did (Abu,
    /// 2026-11-30): the summary and the star move left, and on the right sit the page (the footer's page
    /// line) as a jump menu (Choose Surah, Go to Page, Go to Juz), then the play button with the footer's
    /// menu, last. It changes with the fold's ROOM (`bottomBarsCollapsed`), never its fade. Folded or not it
    /// is ONE height: the controls are drawn at the strip's line size, so the fold never moves it.
    @ViewBuilder
    private func topSurahHeader(pages: [MushafPage]) -> some View {
        if let surah = headerSurah {
            let folded = bottomBarsCollapsed && pages.indices.contains(pageIndex)
            SurahSectionHeader(surah: surah, compact: true, micro: true,
                               trailingControls: folded ? AnyView(foldedStripControls(surah: surah, pages: pages)) : nil)
                .padding(.horizontal, folded ? 8 : 10)
                // The same 1 pt folded or not: the strip keeps one height (Abu, 2026-11-30: "make sure
                // the height is the same before and after"), its controls drawn at the line's size.
                .padding(.vertical, 1)
                // Keep the tapped header lit while its info sheet is open; the accent tint marks the
                // surah loaded in the player.
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(headerInfoSurah?.id == surah.id
                              ? Color.secondary.opacity(0.18)
                              : nowPlaying.currentSurahNumber == surah.id
                                ? settings.accentColor.color.opacity(0.18)
                                : .clear)
                )
                .conditionalGlassEffect(rectangle: true)
                // The progress bar, exactly as wide as the strip, centred in the air between the strip
                // and the title pill above it: 4 pt over the glass, about 3.7 under the pill (measured
                // on the iPhone 17 Pro). An overlay, so it adds no height (see the top inset in `body`).
                .overlay(alignment: .top) {
                    if progressBarFloats {
                        mushafProgressBar(pages: pages)
                            .offset(y: -(3 + 4))
                    }
                }
                // SYMMETRIC air, and always positive: the collapse wrapper clips this inset, and
                // pre-iOS-26 the safe area starts flush at the navigation bar's bottom edge - so a
                // negative pull (or the emoji's ink overshooting its line box) was SHEARED there
                // ("top is cut off"), and 1pt read as the strip being glued to the bar. 3pt above =
                // 3pt below (user rule: "spacing between the top and bottom even"); the strip stays
                // small through its micro fonts, not by starving its margins.
                .padding(.top, 3)
                .padding(.bottom, 3)
                .padding(.horizontal, settings.defaultView ? 20 : 16)
                .contentShape(Rectangle())
                .onTapGesture {
                    settings.hapticFeedback()
                    headerInfoSurah = surah
                }
                .animation(.easeInOut(duration: 0.15), value: headerInfoSurah?.id == surah.id)
                .dynamicTypeSize(.small)
        }
    }

    /// The folded strip's right side (`topSurahHeader`): the jump menu, then play.
    @ViewBuilder
    private func foldedStripControls(surah: Surah, pages: [MushafPage]) -> some View {
        let page = pages[pageIndex]
        // The surah play acts on: the header's while the page holds it, else the page's top surah (the
        // footer's rule, `pageFooter`).
        let playSurah = page.segments.contains { $0.surah.id == surah.id } ? surah : (page.displayedSurah ?? surah)
        HStack(spacing: 6) {
            foldedJumpMenu(page: page, pages: pages)

            pagePlayControl(surah: playSurah, onScreen: surahsOnScreen(pages: pages)) {
                foldedPlayLabel
            }
            // The label's finger-sized target, taken back out of the row (`foldedPlayLabel`).
            .padding(.vertical, -Self.foldedHitOutset)
            .padding(.horizontal, -3)
        }
    }

    /// How far the folded strip's controls reach past their frames, above and below: they are drawn at
    /// the strip's 10 pt line so the strip keeps its height, and a 12 pt target would be a speck.
    private static var foldedHitOutset: CGFloat { 8 }

    /// Where the page sits, as the footer's page line says it ("Page 42 / 604  7%"), and the way to go
    /// somewhere else: Choose Surah, Go to Page (the wheel, `foldedJumpPickerOverlay`), and every juz. The page alone: the juz line
    /// under it made the strip twice as tall (Abu, 2026-11-30: "remove juz just keep it page and make
    /// sure the height is the same before and after"). Go to Juz stays in the menu.
    private func foldedJumpMenu(page: MushafPage, pages: [MushafPage]) -> some View {
        let ranges = MushafPagination.juzRanges(pages, qiraah: settings.displayQiraahForArabic)
        let juz = page.juz ?? 1

        return Menu {
            MenuRow {
                if let onChooseSurah {
                    MenuRowButton(String(localized: "Choose Surah"), systemImage: "list.bullet", columns: 2) { onChooseSurah() }
                }

                MenuRowButton(String(localized: "Go to Page"), systemImage: "number", columns: 2) {
                    // The footer's wheel, hung under this strip (`foldedJumpPickerOverlay`) and seeded
                    // where the reader stands, as the footer's page pill seeds it.
                    pagePickerSelection = pageIndex
                    pickerBaseGeometry = MushafPageRenderCache.currentGeometry
                    pickerPageCount = max(pages.count, 1)
                    withAnimation(.easeInOut) { activePicker = .page }
                }
            }

            Menu {
                ForEach(ranges.keys.sorted(), id: \.self) { number in
                    Button {
                        settings.hapticFeedback()
                        if let start = ranges[number]?.start {
                            turnPage(to: start, in: pages, suppressClear: false)
                        }
                    } label: {
                        let title = String(localized: "Juz \(number)").localizedDigits
                        if number == juz {
                            Label(title, systemImage: "checkmark")
                        } else {
                            Text(title)
                        }
                    }
                }
            } label: {
                Label("Go to Juz", systemImage: "square.stack.3d.up")
            }
        } label: {
            HStack(spacing: 3) {
                Text(pageLine(for: page, in: pages).localizedDigits)
                    .foregroundStyle(settings.accentColor.accent1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 7, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 10, weight: .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .padding(.horizontal, 6)
            // The tint stands 1 pt above and below the line, inside the strip's glass, without making
            // the line (and so the strip) any taller: a background never sizes its view.
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    // Deeper while its wheel is open, as the footer's page pill is (`jumpButton`).
                    .fill(settings.accentColor.accent1.opacity(activePicker == .page ? 0.22 : 0.12))
                    .padding(.vertical, -1)
            )
            // Never truncated ("Page 42 / 604..." lost its percentage): the summary on the left is the
            // one that gives way, scaling down as it already does in a tight strip.
            .fixedSize()
            .padding(.vertical, Self.foldedHitOutset)
            .contentShape(Rectangle())
        }
        .fixedMenuOrder()
        // The finger-sized target above, taken back out of the row.
        .padding(.vertical, -Self.foldedHitOutset)
        // The jump buttons' own label ("%@. Jump to").
        .accessibilityLabel("\(pageLine(for: page, in: pages)). Jump to")
    }

    /// The page wheel of a FOLDED page, hanging under the top strip whose Go to Page opened it, the
    /// way the footer's floats above the footer (`jumpPickerOverlay`): over the page, which is never
    /// re-fit around it. The same card, so the keyboard button for typing a number comes with it.
    ///
    /// Until 2026-12-12 the folded strip's Go to Page was the typed card alone, the wheel having gone
    /// with the footer it hung from (Abu: "for the top page it only has keyboard", then "yes add the
    /// wheel to the top page menu too").
    ///
    /// Hung from the strip's bottom edge by the top inset (`body`), 8 pt under it whatever the
    /// strip's height. On the trailing side, under the page line, and no wider than a phone's page
    /// where the strip is (iPad, landscape).
    @ViewBuilder
    private func foldedJumpPickerOverlay(pages: [MushafPage]) -> some View {
        if let target = activePicker, bottomBarsCollapsed {
            inlinePicker(target: target, pages: pages, hangsBelow: true)
                .frame(maxWidth: 420)
                // Its own height, not the zero-height line it hangs from.
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, settings.defaultView ? 20 : 16)
                .padding(.top, 8)
        }
    }

    /// The folded strip's play glyph: the footer's play / stop / loading states, small, in a tinted
    /// circle no taller than the strip's line (the circle stands 1 pt past its frame, as the jump
    /// menu's tint does). Its target reaches `foldedHitOutset` above and below and 3 pt to the sides,
    /// which `foldedStripControls` takes back out of the row.
    private var foldedPlayLabel: some View {
        Group {
            if nowPlaying.isLoading {
                RotatingGearView()
                    .transition(.opacity)
            } else {
                Image(systemName: nowPlaying.isPlaying || nowPlaying.isPaused ? "stop.fill" : "play.fill")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .foregroundColor(settings.accentColor.accent2)
                    .transition(.opacity)
            }
        }
        .frame(width: 7, height: 7)
        .frame(width: 12, height: 12)
        .background(Circle().fill(settings.accentColor.accent2.opacity(0.12)).padding(-1))
        .padding(.vertical, Self.foldedHitOutset)
        .padding(.horizontal, 3)
        .contentShape(Rectangle())
        .accessibilityLabel(nowPlaying.isPlaying || nowPlaying.isPaused ? "Stop" : "Play")
    }

    /// The home indicator's bottom inset for the window this reader is in, or 0 where there is none
    /// (an older phone, the iPad in some presentations).
    ///
    /// Read off the scene rather than a `GeometryReader`: the value is needed by `pageFooter`, deep in the
    /// bottom inset, and threading a proxy down to it would re-measure on every page turn. It only
    /// changes with the device and the orientation, both of which re-run this body anyway.
    private var bottomSafeAreaInset: CGFloat {
        #if os(iOS)
        (UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?
            .windows.first { $0.isKeyWindow }?
            .safeAreaInsets.bottom) ?? 0
        #else
        0
        #endif
    }

    /// The collapse / restore strip: a full-width chevron row at the very bottom of the screen, below
    /// everything - ordinary layout, nothing floating over the page. One control for both directions, so
    /// collapsing and restoring happen in the same place (the chevron just turns over).
    ///
    /// Restored 2026-10-07 to the Save 1 arrangement (Abu: revert the collapse "from like save 1 of
    /// version 4.6.5"). Between 2026-10-04 and then it was a small button inside the footer row instead,
    /// which only worked while that row stayed up through a fold; now the whole band folds, so the
    /// control has to live outside it. It is ALWAYS mounted and ALWAYS visible - it is the single way
    /// back from a collapsed page ("if you dont do chevron how do i bring it back??").
    private var bottomBarsToggleStrip: some View {
        // Collapsed, the tap target grows UPWARD toward the Arabic - without moving the chevron or any
        // spacing: the extra height is added INSIDE the label and cancelled by the outer negative
        // padding, so the button's frame (and its full-width contentShape) reaches ~18pt into the
        // page's bottom air while everything draws exactly where it did (user rule: keep the chevron
        // small, make the clickable height bigger). Expanded keeps the plain target - reaching up
        // there would steal taps from the footer pill's lower edge.
        let hitExtension: CGFloat = barsFaded ? 18 : 0

        return Button {
            settings.hapticFeedback()
            setBarsCollapsed(!barsFaded)
        } label: {
            // The intent (`barsFaded`), from the tap on: the room follows a beat later on a fold.
            Image(systemName: barsFaded ? "chevron.up" : "chevron.down")
                .font(.caption.weight(.bold))
                .foregroundColor(settings.accentColor.color)
                // Asymmetric on purpose: the tap target keeps its height, but almost all of it hangs
                // BELOW the glyph, so the chevron sits tight under the bar above it instead of floating
                // in a band of its own (user: "the chevron has too much spacing above it").
                .padding(.top, 1 + hitExtension)
                // Collapsed, the strip is the screen's last band - a tighter cushion gives the page the
                // difference (user: "still some more space at the bottom" when collapsed).
                .padding(.bottom, barsFaded ? 3 : 7)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Pulls the strip up into the padding the footer above it already leaves - but only while the
        // footer is there. Collapsed, the base -2 keeps the drawn strip where it was and the extra
        // `hitExtension` cancels the invisible tap-target growth above.
        .padding(.top, (barsFaded ? -2 : -8) - hitExtension)
        .accessibilityLabel(barsFaded ? "Show the reader controls and surah header"
                                      : "Hide the reader controls and surah header")
    }

    private func reportAnchor(surah: Surah, ayah: Ayah, page: MushafPage) {
        currentAnchor = (surah.id, ayah.id)
        currentAnchorPage = page.page
        onPageAnchor?(surah.id, ayah.id)
    }

    private func saveLastRead(surahID: Int, ayahID: Int) {
        // Where page mode re-opens, kept whatever "Show Last Read Ayah" says (see `MushafResumePosition`).
        MushafResumePosition.save(surah: surahID, ayah: ayahID)
        // Debounced: the AppStorage write + widget snapshot + reloadAllTimelines ran inline on every page
        // turn, which was the single biggest per-swipe cost in page mode. Only where the flipping STOPS
        // matters, so page turns just note the position and the write settles ~0.8s after the last one.
        settings.noteLastRead(surah: surahID, ayah: ayahID)
    }

    // MARK: - Bottom page-navigation footer (pinned below the tajweed/qiraah controls and the mini player)

    /// The bundled printed mushaf to draw instead of composing the page, or nil to compose as usual.
    ///
    /// nil unless the reader asked for the facsimile AND this riwayah has one bundled - so a riwayah without
    /// a PDF silently keeps the composed text rather than showing blank pages.
    /// The facsimile edition to show, loaded by `.task(id: facsimileKey)` (Phase 5 step 7): nil while
    /// the edition is extracting, or when page mode shows the composed text.
    @State private var facsimileDocument: PDFDocument?

    /// Non-empty exactly when page mode resolves to the printed mushaf: the riwayah whose edition to load.
    ///
    /// Prefixed, because the Hafs tag is the EMPTY string: keyed on the bare tag, Hafs (the default
    /// everyone starts on) produced "" here, which the loader below read as "not the facsimile", and
    /// "Read Pages as Printed Mushaf" silently kept composing text for Hafs while every other
    /// riwayah opened its print (2026-09-12).
    /// The Hafs edition rides along after a "|", so picking another edition reloads the document.
    private var facsimileKey: String {
        guard settings.resolvedMushafPageLanguage.isPDF else { return "" }
        return "pdf:" + (settings.displayQiraahForArabic ?? Settings.Riwayah.hafsTag)
            + "|" + settings.resolvedMushafHafsPDFEdition.rawValue
    }

    /// The riwayah tag and Hafs edition inside a non-empty `facsimileKey`.
    private static func facsimileEdition(of key: String) -> (tag: String, hafsEdition: MushafHafsPDFEdition) {
        let body = key.hasPrefix("pdf:") ? String(key.dropFirst(4)) : key
        let parts = body.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
        let tag = parts.first.map(String.init) ?? ""
        let edition = parts.count > 1 ? MushafHafsPDFEdition(rawValue: String(parts[1])) ?? .alIslam : .alIslam
        return (tag, edition)
    }

    /// A wide reader has the room to put the legend / search / riwayah row BESIDE the footer instead of
    /// stacking them, which gives the page the stacked row's height back (Abu, 2026-09-06: "more
    /// vertical wasted space on iPad/Mac, use all of that").
    ///
    /// Any reader at least 640 pt across (2026-09-27), whatever the device: it used to take an iPad or
    /// Mac window of 900 pt at regular width, which left every landscape PHONE on the stack. There the
    /// page area is the scarcest thing on the screen (a 17 Pro in landscape gave the two-page spread a
    /// band 111 pt tall under the stacked bars), and a 750 pt reader holds the two rows side by side as
    /// easily as an iPad does. An iPad's 702 pt detail column beside its sidebar qualifies too; the
    /// narrowest phones in landscape (an SE, 667 pt) do. Portrait phones keep the stack.
    private var wideBottomBars: Bool {
        readerWidth >= 640
    }

    /// The footer's share of a wide reader's bottom row. Half the reader once that is roomy, but never
    /// under 392 pt: the pill's meters and jump buttons need about 260 pt beside the 62 pt play
    /// control and the row's 48 pt of side padding, and a plain half of a 702 pt iPad column (or a
    /// 750 pt landscape phone) truncated "Surah 5/48" to "Surah..." (2026-09-27). The legend / search
    /// row takes the rest, and it shrinks gracefully (its search field scales down first). 404, not 392:
    /// "Pages 21–22 / 604  3%" beside "Surah 20/48" needed the twelve more points (measured).
    ///
    /// 460 rather than 404 once the collapse chevron rides in this row BESIDE the play control: those
    /// two plus the row's padding take about 110 pt before the pill gets any, and at 404 the meter
    /// truncated to "Pages 603-604 / 604 1..." (2026-10-06).
    ///
    /// It gives those points back when the controls row is CROWDED (`controlsRowIsCrowded`: a legend
    /// AND a riwayah picker beside the search). Three controls in the space left by a 460 pt footer
    /// squeezed the search button down to a bare magnifying glass with a clipped label. The footer's
    /// own text degrades more gracefully than that, so the crowded case keeps the old 404.
    private var wideFooterWidth: CGFloat {
        let base: CGFloat = controlsRowIsCrowded ? 404 : 460
        // The controls row's floor beside it. Crowded (legend + "Search" + riwayah picker without
        // its "(default)" suffix), the row wants ~400 pt with its own 48 pt of side padding, which a
        // 744 pt iPad mini or a 700 pt Mac window cannot give it without truncating the footer
        // ("Surah 1...", "Page 312 / 604..." at 344 pt, measured 2026-10-20). 340 keeps the footer
        // whole there and the search pill drops to its magnifier (`ViewThatFits` in the host's bar)
        // instead of a clipped "Sea..."; the word comes back once the reader is ~800 pt wide
        // (Abu, 2026-10-20: "so much space but search is getting eaten off").
        let controlsFloor: CGFloat = controlsRowIsCrowded ? 340 : 240
        return min(max(readerWidth / 2, base * footerScale), max(readerWidth - controlsFloor, 0))
    }

    /// Wide, the mini player takes the reader's whole width above the bottom row, as one horizontal bar
    /// (Abu, 2026-09-29, of the two-page spread: "now playing view should be all horizontal and take up
    /// both sides"). It used to ride above the legend / search row in the row's leading part, about 300
    /// pt of a 1,000 pt spread, where its title cut to "Surah 2: Al..." and the big player stacked three
    /// rows high.
    @ViewBuilder
    /// The bottom band: the controls row (legend / search / riwayah, and the mini player on a wide
    /// layout) above the footer (the surah/juz pill and the play button).
    ///
    /// The fold takes everything under the mini player: the controls row and the footer, the surah/juz
    /// pill and the play button with them (the Save 1 arrangement restored on 2026-10-07, where a folded
    /// page kept nothing but itself and the chevron strip). The mini player stays while a recitation is
    /// up (Abu, 2026-12-12: "Should now playing view show up even when page is compact?"): it is the one
    /// control a reader listening along still needs, and it shows only while something plays. Until
    /// then the fold took it too, and a folded page could only stop, from its top strip.
    private func bottomBars(pages: [MushafPage]) -> some View {
        if wideBottomBars {
            VStack(spacing: 0) {
                playerBand(singleRow: true)
                HStack(alignment: .bottom, spacing: 0) {
                    controlsRow
                        .padding(.bottom, BottomBarCushion.standard)
                        .frame(maxWidth: .infinity)
                    pageFooter(pages: pages)
                        .frame(width: wideFooterWidth)
                }
                .modifier(MushafFoldedChrome(folded: bottomBarsCollapsed, faded: barsFaded))
            }
        } else {
            VStack(spacing: 0) {
                playerBand(singleRow: false)
                VStack(spacing: 0) {
                    controlsRow
                    pageFooter(pages: pages)
                }
                .modifier(MushafFoldedChrome(folded: bottomBarsCollapsed, faded: barsFaded))
            }
        }
    }

    /// The mini player, mounted with its room and faded on its own (`applyPlayerRoom`): no insertion
    /// transition, which would fade it in over a page still at its old layout, and no room while it is
    /// not up. `singleRow` is the wide reader's one-row bar; `playerExpandedRoom` the size it has room for.
    @ViewBuilder
    private func playerBand(singleRow: Bool) -> some View {
        if playerRoom {
            // The height this layout was measured at, if this is still that layout (`PlayerBandFreeze`).
            let frozen = playerBandFreeze.flatMap {
                $0.singleRow == singleRow && $0.expanded == playerExpandedRoom ? $0.height : nil
            }
            bottomControls(.nowPlaying(singleRow: singleRow, expanded: playerExpandedRoom))
                .frame(height: frozen)
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { freezePlayerBand(proxy.size.height, singleRow: singleRow) }
                            .onChange(of: proxy.size.height) { freezePlayerBand($0, singleRow: singleRow) }
                    }
                )
                .opacity(playerVisible ? 1 : 0)
                .allowsHitTesting(playerVisible)
        }
    }

    /// The FIRST measurement of the player band per layout becomes its frozen height; later ones are the
    /// card's content moving, which the band must not follow. A still transaction: the frame it sets is
    /// the height the band already has, so nothing should animate or re-fit for it.
    private func freezePlayerBand(_ height: CGFloat, singleRow: Bool) {
        guard height > 0 else { return }
        if let current = playerBandFreeze, current.singleRow == singleRow, current.expanded == playerExpandedRoom {
            return
        }
        withTransaction(mushafStillTransaction) {
            playerBandFreeze = PlayerBandFreeze(singleRow: singleRow, expanded: playerExpandedRoom,
                                                height: height.rounded())
        }
    }

    /// The legend / search row, or select mode's bar once the reader has given it the row's place
    /// (`applySelecting`); faded through the swap.
    private var controlsRow: some View {
        bottomControls(.bar(selecting: selectRoom))
            // Under the find bar (`findBarOverlay`) the row keeps its place and gives up its looks: it
            // fades out as the bar fades in over it, and back.
            .opacity(selectVisible && !findBarVisible ? 1 : 0)
            .allowsHitTesting(selectVisible && !findBarRoom)
            .accessibilityHidden(findBarRoom)
            .anchorPreference(key: FindBarSlotKey.self, value: .bounds) { $0 }
    }

    @ViewBuilder
    private func pageFooter(pages: [MushafPage]) -> some View {
        if pages.indices.contains(pageIndex) {
            let page = pages[pageIndex]
            let ranges = MushafPagination.juzRanges(pages, qiraah: settings.displayQiraahForArabic)
            let jr = page.juz.flatMap { ranges[$0] }
            let juzPosition = jr.map { pageIndex - $0.start + 1 } ?? 0
            let juzTotal = jr?.count ?? 0

            // The meter's surah is the POSITION's (the header's and the title's) while the page holds
            // it, else the page's top surah: after Choose Surah picked Ibrahim, the title said Ibrahim
            // while this meter counted ar-Ra'd's pages ("Surah 7/7" for Ibrahim's first page).
            let footerSurah = headerSurah.flatMap { header in
                page.segments.contains { $0.surah.id == header.id } ? header : nil
            } ?? page.displayedSurah
            let surahTotal = max(footerSurah?.pageCount ?? 1, 1)
            let surahPosition = min(
                max((page.page - (footerSurah?.pageStart ?? page.page)) + 1, 1),
                surahTotal
            )

            // The page / juz wheel is NOT in this stack any more: it floats above the footer as an
            // overlay (`jumpPickerOverlay`), so opening it no longer grows the bottom inset and
            // re-fits the page.
            //
            // The collapse control moved OUT of this row to the strip at the screen's bottom edge,
            // so the pill and the play control sit at their plain 8pt apart again.
            // The collapse control sits HERE, at the right of the pill, so a folded page is one row:
            // where you are, play, and the way back to the controls, together (Abu, 2026-10-04).
            HStack(spacing: 8) {
                pageInfoPill(page: page, surah: footerSurah, pages: pages,
                             surahPosition: surahPosition, surahTotal: surahTotal,
                             juzPosition: juzPosition, juzTotal: juzTotal)

                // NEVER folded (Abu, 2026-10-05, superseding the same morning's "get rid of
                // everything except for the surah/juz thing": "for collapse it shouldnt collapse the
                // play button"). A folded page is where you are, play, and the way back - the two
                // things you still reach for while reading with the chrome out of the way.
                //
                // Costs the band nothing: this row's height is set by the pill and the chevron, which
                // never fold, so the play button rides in space the row already occupies and the fold
                // stays ONE band change.
                if let footerSurah {
                    pageFooterPlayButton(surah: footerSurah, onScreen: surahsOnScreen(pages: pages))
                }

            }
            // 24, matching the legend / search row stacked directly above this one
            // (`pageBottomControlsBar`, also 24). It was briefly 16 when the collapse control moved
            // into this row, which left the two bars visibly out of line: the pill's left edge sat
            // ~8pt wider than the Legend pill above it, and the chevron's right edge likewise
            // (Abu, 2026-10-07, measured 28pt above vs 21pt here). Two stacked floating bars must
            // share one side margin or neither looks deliberate.
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            // No fold offset any more: the reader stopped hiding the root tab bar on 2026-10-07 (see the
            // note where `MushafRootTabBarHidden` used to be), so the tab bar always absorbs the home
            // indicator's safe area and this row sits on the app's standard 25.5pt ground in both
            // states. The offset existed only to undo the inset a hidden tab bar handed back
            // ([[floating-glass-bar-ground]]); with the bar always present it would push the footer
            // DOWN off its ground.
        }
    }

    /// The page / juz wheel, floating just above the footer pill that opened it (Abu, 2026-09-20:
    /// "make it take over an overlay rather than shrinking the quran like for page/juz").
    ///
    /// It used to sit INSIDE the bottom inset, above the pill. A mushaf page is typeset to the height
    /// it is given, so unfolding ~150 pt of picker there re-fit the whole page smaller, and closing it
    /// grew it back. As an overlay it covers the row above the footer (legend / search / riwayah, and
    /// the mini player when one is up) and the bottom of the page for as long as it is open, and the
    /// page underneath never moves.
    ///
    /// Attached to the bottom bars OUTSIDE their `.clipped()`: the wheel is taller than the bars, and
    /// the fold's clip would cut it off at their top edge.
    @ViewBuilder
    private func jumpPickerOverlay(pages: [MushafPage]) -> some View {
        if let target = activePicker, !bottomBarsCollapsed {
            inlinePicker(target: target, pages: pages)
                // Wide layout: the footer is the trailing part of the row, so the wheel stays over it.
                .frame(maxWidth: wideBottomBars ? max(wideFooterWidth - 48, 0) : .infinity)
                .padding(.horizontal, 24)
                .padding(.bottom, footerHeight + BottomBarCushion.standard + 8)
        }
    }

    /// While the wheel floats over the page, a tap anywhere on the page closes it (the way a tap
    /// outside a menu does) instead of marking an ayah underneath something the reader is not looking
    /// at. It also holds the page still under the wheel: the wheel was seeded from the page on
    /// screen, and a swipe underneath would leave it pointing at a page the reader has left.
    @ViewBuilder
    private var jumpPickerDismissScrim: some View {
        // Folded too: the wheel then hangs under the top strip (`foldedJumpPickerOverlay`).
        if activePicker != nil {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.easeInOut) { activePicker = nil }
                }
                .accessibilityHidden(true)
        }
    }

    /// "Page 5", or "Pages 5–6" while both are on screen as a spread.
    /// The footer's page line: "Page 42 / 604  7%", or "Pages 42–43 / 604  7%" for an open spread.
    private func pageLine(for page: MushafPage, in pages: [MushafPage]) -> String {
        let share = percent(page.page, of: pages.count)
        let onScreen = visiblePageIndices(around: pageIndex, in: pages)
        guard onScreen.count == 2, let first = onScreen.first, let last = onScreen.last else {
            return String(localized: "Page \(page.page) / \(pages.count)  \(share)")
        }
        return String(localized: "Pages \(pages[first].page)–\(pages[last].page) / \(pages.count)  \(share)")
    }

    /// Simple Mode's page pill: "Page 6/604", or "Pages 6–7/604" for an open spread. No spaces round
    /// the slash, unlike Full Mode's `pageLine`: the pill's 14 pt type has to fit beside the juz pill
    /// on a phone in all fourteen languages.
    private func pageCount(for page: MushafPage, in pages: [MushafPage]) -> String {
        let onScreen = visiblePageIndices(around: pageIndex, in: pages)
        guard onScreen.count == 2, let first = onScreen.first, let last = onScreen.last else {
            return String(localized: "Page \(page.page)/\(pages.count)")
        }
        return String(localized: "Pages \(pages[first].page)–\(pages[last].page)/\(pages.count)")
    }

    /// The footer row's height. The info panel and the play control both take it, so the two read as one bar
    /// rather than a tall block next to a small button. (A computed property, not a `static let`: a generic type
    /// can't hold static stored properties.)
    ///
    /// 50 in both modes: the list reader's search row and play button, so the two readers' bottom rows
    /// and play buttons are one size. It was 62 while the progress bar rode under the meters; the bar
    /// went to the top (Abu, 2026-11-30: "Should progress view at the bottom for page be taken to the
    /// top so it can shrink and be same size as list and also make more room for page?",
    /// `mushafProgressBar`) and the page has the 12 pt. Simple Mode's was 44 from 2026-10-11 ("make the
    /// height of the button and the page/juz thing smaller") until the list's play button was the
    /// measure (Abu, 2026-11-30, asked whether the play button matched list mode: "Yes pls").
    private var footerHeight: CGFloat { (50 * footerScale).rounded() }

    /// The footer's size under a two-page spread on an iPad or in a Mac window: 1.3 times, so its 10 pt
    /// figures become 13 (they read as specks under two full pages; Abu, 2026-09-29: "the page/juz thing
    /// needs to be bigger"). A phone's landscape spread keeps the plain size: its band is about 160 pt
    /// tall, and every point of footer comes out of the page.
    private var footerScale: CGFloat {
        spreadActive && verticalSizeClass != .compact ? 1.3 : 1
    }

    /// Only what the toolbar title doesn't already say. The surah's name is up top, so this is purely position:
    /// how big the surah is, how far into it and into the juz this page sits, and the two jump-to pickers.
    private func pageInfoPill(page: MushafPage, surah footerSurah: Surah?, pages: [MushafPage],
                              surahPosition: Int, surahTotal: Int,
                              juzPosition: Int, juzTotal: Int) -> some View {
        VStack(spacing: 6 * footerScale) {
            if settings.hides(.mushafMeters) {
                // Simple Mode: where this page is, as the two jumps, each with its count and a ring;
                // the meter lines, the percentages and the whole-mushaf bar step aside
                // (Docs/Product/Simple Mode Guide.md). The pill keeps Full Mode's height
                // (`footerHeight`), the list reader's bottom row.
                //
                // The ring in the page pill is how far into the SURAH this page is, the one in the juz
                // pill how far into the juz: Full Mode's two meters, drawn the way Full Mode draws them
                // (`meter`), without their words. The words carry the place in the whole mushaf, "Page
                // 6/604" and "Juz 1/30" (Abu, 2026-11-30: "F is how simple mode should look like but
                // also mention juz x/y and page x/y").
                HStack(spacing: 8 * footerScale) {
                    jumpButton(
                        title: pageCount(for: page, in: pages),
                        target: .page,
                        color: settings.accentColor.accent1,
                        prominent: true,
                        ring: surahTotal > 0 ? CGFloat(surahPosition) / CGFloat(surahTotal) : nil,
                        seed: {
                            pagePickerSelection = pageIndex
                            pickerBaseGeometry = MushafPageRenderCache.currentGeometry
                            pickerPageCount = max(pages.count, 1)
                        }
                    )

                    jumpButton(
                        title: String(localized: "Juz \(page.juz ?? 1)/30"),
                        target: .juz,
                        color: settings.accentColor.accent2,
                        prominent: true,
                        ring: juzTotal > 0 ? CGFloat(juzPosition) / CGFloat(juzTotal) : nil,
                        seed: {
                            juzPickerSelection = page.juz ?? 1
                            pickerBaseGeometry = MushafPageRenderCache.currentGeometry
                        }
                    )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(alignment: .center, spacing: 10 * footerScale) {
                    VStack(alignment: .leading, spacing: 4 * footerScale) {
                        // Plain "Surah", deliberately (user rule: names run too long here); the row
                        // above names it.
                        meter(text: meterLine(.surah, position: surahPosition, total: surahTotal),
                              position: surahPosition, total: surahTotal, color: settings.accentColor.accent1)

                        if juzTotal > 0 {
                            meter(text: meterLine(.juz, position: juzPosition, total: juzTotal),
                                  position: juzPosition, total: juzTotal, color: settings.accentColor.accent2)
                        }
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 4 * footerScale) {
                        jumpButton(
                            // One sentence for the catalog with the numbers as numbers, like the juz line below:
                            // nesting the page label as an argument left Arabic nothing to order the parts by.
                            title: pageLine(for: page, in: pages),
                            target: .page,
                            color: settings.accentColor.accent1,
                            seed: {
                                pagePickerSelection = pageIndex
                                pickerBaseGeometry = MushafPageRenderCache.currentGeometry
                                pickerPageCount = max(pages.count, 1)
                            }
                        )

                        jumpButton(
                            title: String(localized: "Juz \(page.juz ?? 1) / 30  \(percent(page.juz ?? 1, of: 30))"),
                            target: .juz,
                            color: settings.accentColor.accent2,
                            seed: {
                                juzPickerSelection = page.juz ?? 1
                                pickerBaseGeometry = MushafPageRenderCache.currentGeometry
                            }
                        )
                    }
                }
                // The progress through the whole mushaf that closed this pill is at the top of the
                // reader now (`mushafProgressBar`).
            }
        }
        .padding(.horizontal, 12 * footerScale)
        .padding(.vertical, 7 * footerScale)
        .frame(height: footerHeight)
        .frame(maxWidth: .infinity)
        .conditionalGlassEffect(rectangle: true)
        // HOLD the pill to open Choose Surah, and a plain tap does nothing (Abu, 2026-09-19). It used
        // to be a tap, and this footer is pinned along the bottom edge of a full-screen reader: a tap
        // meant to turn the page, or land near the jump buttons, or just a thumb resting on the bezel,
        // threw the reader into a modal surah picker. A long press cannot be triggered by accident, and
        // the haptic fires when it takes so the gesture still confirms itself.
        //
        // The jump BUTTONS are real Buttons and keep winning their own taps; only the rest of the pill
        // falls through to this.
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0.4) {
            guard let onChooseSurah else { return }
            settings.hapticFeedback()
            onChooseSurah()
        }
        // The accessibility action stays: a hold is not a gesture VoiceOver users perform on the pill,
        // and this is the only route to the picker from page mode.
        .accessibilityAction(named: "Choose Surah") { onChooseSurah?() }
        .accessibilityHint("Touch and hold to choose a surah")
    }

    /// "43%" - how far through the mushaf (or through the 30 juz) this page sits.
    private func percent(_ position: Int, of total: Int) -> String {
        guard total > 0 else { return "" }
        let whole = Int((Double(position) / Double(total) * 100).rounded())
        if AppLanguage.isArabicScript, let localized = mushafPercentFormatter.string(from: NSNumber(value: Double(whole) / 100)) {
            return localized
        }
        return "\(whole)%"
    }

    /// Which of the footer's two meters (`meterLine`).
    private enum MeterKind { case surah, juz }

    /// A meter's words: "Surah page 12 of 48", "Juz page 6 of 21" (Abu, 2026-11-30: "For Surah/juz
    /// pages where it says X/20 how can we make it clearer?"). It said "Surah 12/48" and "Juz 6/21"
    /// beside the jump button's "Juz 1 / 30": one word for two different counts, this page among the
    /// juz's pages and the juz among the thirty, and nothing to say the 48 were pages. Naming the
    /// unit says which.
    private func meterLine(_ kind: MeterKind, position: Int, total: Int) -> String {
        switch kind {
        case .surah: return String(localized: "Surah page \(position) of \(total)")
        case .juz: return String(localized: "Juz page \(position) of \(total)")
        }
    }

    /// "Surah page 12 of 48" led by a small ring of how far in that is: the two positions the reader
    /// actually cares about.
    ///
    /// A ring, not the 44 pt bar it replaced (Abu, 2026-11-30, choosing among seven footers: "C and D
    /// are beautiful idk up to u as long as height doesn't increase"). It takes the row's text height
    /// and a third of the bar's width, and it is the ring Simple Mode's two pills carry
    /// (`pageInfoPill`), so both modes draw progress one way. It fills counterclockwise from the top,
    /// the way the page text and the page turns run (`MushafMeterRing`).
    private func meter(text: String, position: Int, total: Int, color: Color) -> some View {
        HStack(spacing: 5 * footerScale) {
            MushafMeterRing(
                fraction: total > 0 ? CGFloat(position) / CGFloat(total) : 0,
                color: color,
                size: 11 * footerScale,
                lineWidth: 2.2 * footerScale
            )
            meterText(text)
        }
    }

    private func meterText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10 * footerScale, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
            // A tight footer (the wide layout's share on a landscape phone) scales this a little
            // before it would truncate to "Surah...", the way the jump buttons beside it do.
            .minimumScaleFactor(0.8)
    }

    /// A fill over a visible track, so a low value still reads as "a little way in" rather than as nothing.
    /// Always right-to-left here: a mushaf is read - and paged - from right to left, so a fill that grew
    /// leftward-to-rightward was progress running backwards against everything else on the screen.
    private func trackedBar(fraction: CGFloat, height: CGFloat, color: Color) -> some View {
        TrackedBar(fraction: fraction, height: height, color: color, rightToLeft: true)
    }

    /// How far through the whole mushaf the page sits, as a 3 pt bar across the top of the reader under
    /// the navigation bar: the list reader's bar, in its place and at its size (Abu, 2026-11-30: "Should
    /// progress view at the bottom for page be taken to the top so it can shrink and be same size as
    /// list and also make more room for page?"). It was a 5 pt bar inside the footer, which made the
    /// footer 12 pt taller than the list's bottom row (`footerHeight`).
    ///
    /// Each reader's bar measures what that reader holds: the list one surah, this one the mushaf (it
    /// pages on past the surah's end). It fills right to left like every bar on this screen (`trackedBar`).
    /// It stays when the bars fold, as the header under it does; Simple Mode drops it with the meters
    /// (`.mushafMeters`).
    ///
    /// As wide as the strip under it, with its round ends showing, and no height of its own: it floats
    /// in the air above the strip (Abu, 2026-11-30: "instead of taking up whole row should it be the
    /// same as the actual top banner and make sure it's round also make sure the banner didn't move at
    /// all"). The callers place it (`progressBarFloats`).
    @ViewBuilder
    private func mushafProgressBar(pages: [MushafPage]) -> some View {
        if !settings.hides(.mushafMeters), pages.indices.contains(pageIndex) {
            trackedBar(
                fraction: CGFloat(pages[pageIndex].page) / CGFloat(max(pages.count, 1)),
                height: 3,
                color: settings.accentColor.color
            )
            .accessibilityHidden(true)
        }
    }

    /// Whether the progress bar floats in the air above the strip (an overlay of `topSurahHeader`) or
    /// takes a row of its own over it. It floats on iOS 26 in portrait, where the strip has 14 pt
    /// between it and the title pill. Not on a phone in landscape, whose shorter navigation bar leaves
    /// no such gap, nor before iOS 26, where the safe area starts flush at the navigation bar's bottom
    /// edge and that air belongs to the bar's own background.
    private var progressBarFloats: Bool {
        guard verticalSizeClass != .compact else { return false }
        if #available(iOS 26.0, *) { return true }
        return false
    }

    /// The page / juz readouts double as the buttons that open their picker. `seed` sets the wheel to where you
    /// currently are, so opening it and confirming without touching it is a no-op.
    /// `prominent` is Simple Mode's pill, where the two jumps are all it holds and read at a glance.
    /// `ring`, a fraction, leads the title with a small progress ring (Simple Mode's, `pageInfoPill`).
    /// A prominent pill's 8 pt sides and 2 pt after the ring are what let the pair fit side by side on a
    /// phone in every language with the counts in them ("Page 604/604", "Juz 30/30").
    private func jumpButton(title: String, target: PickerTarget, color: Color, prominent: Bool = false,
                            ring: CGFloat? = nil, seed: @escaping () -> Void) -> some View {
        let isOpen = activePicker == target
        let size: CGFloat = prominent ? 14 : 10

        return Button {
            settings.hapticFeedback()
            if !isOpen { seed() }
            withAnimation(.easeInOut) {
                activePicker = isOpen ? nil : target
            }
        } label: {
            HStack(spacing: 3 * footerScale) {
                if let ring {
                    MushafMeterRing(fraction: ring, color: color, size: size * footerScale, lineWidth: 2.2 * footerScale)
                        .padding(.trailing, 2 * footerScale)
                }
                Text(title.localizedDigits)
                Image(systemName: isOpen ? "chevron.down" : "chevron.up.chevron.down")
                    .font(.system(size: size * 0.6 * footerScale))
            }
            .font(.system(size: size * footerScale, weight: .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(color)
            .padding(.horizontal, (prominent ? 8 : 6) * footerScale)
            .padding(.vertical, (prominent ? 5 : 2) * footerScale)
            .background(
                RoundedRectangle(cornerRadius: prominent ? 8 : 5, style: .continuous)
                    .fill(color.opacity(isOpen ? 0.22 : 0.12))
            )
            .contentShape(RoundedRectangle(cornerRadius: prominent ? 8 : 5, style: .continuous))
        }
        .accessibilityLabel("\(title). Jump to")
    }

    /// The page and juz pickers, in place rather than as a sheet - jumping somewhere shouldn't cost a modal.
    /// Both use the same chrome; only what's being picked differs.
    /// `hangsBelow`: under the folded top strip instead of over the footer (`foldedJumpPickerOverlay`).
    private func inlinePicker(target: PickerTarget, pages: [MushafPage], hangsBelow: Bool = false) -> some View {
        let ranges = MushafPagination.juzRanges(pages, qiraah: settings.displayQiraahForArabic)
        let juzList = ranges.keys.sorted()

        return VStack(spacing: 0) {
            HStack {
                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { activePicker = nil }
                } label: {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Cancel")
                .accessibilityIdentifier("jumpWheelCancel")

                Spacer()

                Text(target == .page ? "Go to Page" : "Go to Juz")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                if #available(iOS 16.0, *) {
                    Button {
                        settings.hapticFeedback()
                        typedJumpText = ""
                        showTypedJump = true
                    } label: {
                        Image(systemName: "keyboard")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(settings.accentColor.accent2)
                    }
                    .accessibilityLabel(target == .page ? "Type a page number" : "Type a juz number")
                    // The typed number, in a popover that points at this button (`TypedJumpCard`).
                    .cardPopover(isPresented: $showTypedJump, switches: false) {
                        TypedJumpCard(title: target == .page ? "Go to Page" : "Go to Juz",
                                      range: (target == .page ? "1 – \(pages.last?.page ?? pages.count)" : "1 – 30").localizedDigits,
                                      text: $typedJumpText, tint: settings.accentColor.accent2) {
                            showTypedJump = false
                            commitTypedJump(target: target, pages: pages)
                        }
                    }
                    .padding(.trailing, 14)
                }

                Button {
                    settings.hapticFeedback()
                    switch target {
                    case .page:
                        // Clamped: the selection was seeded against the pagination it was OPENED with, and a
                        // qiraah switch mid-pick can shrink it - an out-of-range TabView selection blanks the
                        // pager. Turned, not teleported (user rule: every jump slides like a swipe); the
                        // picker jump is a fresh start, so the page-turn clear runs as usual.
                        turnPage(to: min(max(pagePickerSelection, 0), max(pages.count - 1, 0)), in: pages,
                                 suppressClear: false)
                    case .juz:
                        // A juz is picked by number, but the reader navigates by page - turn to the page the
                        // juz opens on.
                        if let start = ranges[juzPickerSelection]?.start {
                            turnPage(to: start, in: pages, suppressClear: false)
                        }
                    }
                    withAnimation(.easeInOut) { activePicker = nil }
                } label: {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(settings.accentColor.accent2)
                }
                .accessibilityLabel("Go")
                .accessibilityIdentifier("jumpWheelGo")
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)

            Group {
                switch target {
                case .page:
                    Picker("Page", selection: $pagePickerSelection) {
                        // A plain range, not `Array(...)`: materializing a 604-element array on every
                        // picker render was pure allocation waste.
                        ForEach(0..<pickerRowCount(pages), id: \.self) { i in
                            Text("Page \(pages.indices.contains(i) ? pages[i].page : i + 1)").tag(i)
                        }
                    }
                case .juz:
                    Picker("Juz", selection: $juzPickerSelection) {
                        ForEach(juzList, id: \.self) { juz in
                            Text("Juz \(juz)").tag(juz)
                        }
                    }
                }
            }
            .labelsHidden()
            .pickerStyle(.wheel)
            .frame(height: 110)
            .clipped()
            // The row count the wheel opened with (see `pickerPageCount`).
            .onAppear { pickerPageCount = max(pages.count, 1) }
        }
        .frame(maxWidth: .infinity)
        .conditionalGlassEffect(rectangle: true)
        // Grows out of the footer it hangs above, or out of the folded strip's page line. It slid up
        // from the bottom edge while it was part of the inset; as an overlay that slide would cross
        // the pill.
        .transition(.scale(scale: 0.92, anchor: hangsBelow ? .topTrailing : .bottom).combined(with: .opacity))
    }

    /// Jump from a typed number. Page numbers are what the footer displays (`pages[i].page`), not indices;
    /// out-of-range input clamps to the nearest end rather than being dropped.
    private func commitTypedJump(target: PickerTarget, pages: [MushafPage]) {
        guard let n = Int(typedJumpText.normalizingArabicIndicDigitsToWestern.trimmingCharacters(in: .whitespaces)), !pages.isEmpty else { return }
        switch target {
        // Turned, as the wheel's checkmark turns (`turnPage`): the landing page is composed first and
        // then slides in. Until 2026-12-12 a typed number moved the index at once, onto a page nothing
        // had composed, and every typed jump landed on the loading placeholder (Abu: the folded strip's
        // Go to Page "always has progress view whenever I jump", while the wheel showed none).
        case .page:
            // `max(n, 1) - 1`, not `n - 1`: a typed "-9223372036854775808" (Mac or iPad keyboard) overflowed.
            turnPage(to: pages.firstIndex { $0.page == n } ?? min(max(n, 1) - 1, pages.count - 1), in: pages,
                     suppressClear: false)
        case .juz:
            let ranges = MushafPagination.juzRanges(pages, qiraah: settings.displayQiraahForArabic)
            let clamped = min(max(n, 1), 30)
            if let start = ranges[clamped]?.start {
                turnPage(to: start, in: pages, suppressClear: false)
            } else if let nearest = ranges.keys.sorted().min(by: { abs($0 - clamped) < abs($1 - clamped) }),
                      let start = ranges[nearest]?.start {
                turnPage(to: start, in: pages, suppressClear: false)
            }
        }
        withAnimation(.easeInOut) { activePicker = nil }
    }

    /// Every surah with ayahs on the page(s) now on screen, in reading order: the one page, or both
    /// pages of the open spread. More than one, and the play menu asks which one (Abu, 2026-10-21:
    /// "when I click play surah in page mode and there are multiple surahs on the screen have me
    /// choose via a menu").
    private func surahsOnScreen(pages: [MushafPage]) -> [Surah] {
        var seen = Set<Int>()
        return visiblePageIndices(around: pageIndex, in: pages)
            .flatMap { pages[$0].segments.map(\.surah) }
            .filter { seen.insert($0.id).inserted }
    }

    /// The footer's play control: the shared surah play menu (`SurahPlaybackMenuItems`, the list
    /// reader's and the About this Surah sheet's too) while nothing plays, Stop while something does.
    /// It acts on the surah the FOOTER is showing, which in page mode is wherever the reader has paged
    /// to; with more than one surah on screen (`onScreen`) Play Surah and Play Ayah by Ayah ask which.
    private func pageFooterPlayButton(surah: Surah, onScreen: [Surah]) -> some View {
        pagePlayControl(surah: surah, onScreen: onScreen) { playControlLabel }
    }

    /// The page reader's play control with any label: the footer's square, or the folded top strip's
    /// small glyph (`foldedStrip`). One menu for both, so a folded page plays exactly as an open one.
    /// A tap opens the menu at once: no double-tap shortcut since 2026-11-01 (it made every tap wait,
    /// see `ShortcutMenu`); the hold is the one shortcut.
    private func pagePlayControl<PlayLabel: View>(surah: Surah, onScreen: [Surah],
                                                  @ViewBuilder label: @escaping () -> PlayLabel) -> some View {
        let idle = !nowPlaying.isLoading && !nowPlaying.isPlaying && !nowPlaying.isPaused

        return Group {
            if idle {
                ShortcutMenu(
                    hold: settings.isHafsDisplay && onPlayCustomRange != nil
                        ? MenuShortcut(String(localized: "Play Custom Range")) {
                            settings.hapticFeedback()
                            onPlayCustomRange?()
                        }
                        : onChooseReciter.map { choose in
                            MenuShortcut(String(localized: "Choose Reciter")) {
                                settings.hapticFeedback()
                                choose()
                            }
                        }
                ) {
                    SurahPlaybackMenuItems(
                        surah: surah,
                        onScreen: onScreen,
                        onChooseReciter: onChooseReciter,
                        onPlayCustomRange: onPlayCustomRange
                    )
                } label: {
                    label()
                }
                // Declared order is visual order, whichever way the menu opens: up from the footer,
                // down from the folded strip.
                .fixedMenuOrder()
            } else {
                Button {
                    settings.hapticFeedback()
                    quranPlayer.stop()
                } label: {
                    label()
                }
            }
        }
        .animation(.easeInOut, value: nowPlaying.isPlaying)
        // Animate the swap into the loading spinner too (isLoading flips before isPlaying on play).
        .animation(.easeInOut, value: nowPlaying.isLoading)
    }

    private var playControlLabel: some View {
        Group {
            if nowPlaying.isLoading {
                RotatingGearView()
                    .transition(.opacity)
            } else {
                // `stop.fill`, not `xmark.circle.fill`. Both glyphs are resized to 26pt here, but a
                // circled symbol spends most of that box on its ring and renders the mark inside it
                // tiny, so beside the clean `play.fill` triangle it read as a heavy blob with a
                // shrunken x in it (Abu, 2026-10-07: "WHAT IS THIS UGLY X"). `stop.fill` is a solid
                // square on the same optical weight as the triangle - the standard transport pairing,
                // and the shape this button's glass circle already supplies a ring for.
                Image(systemName: nowPlaying.isPlaying || nowPlaying.isPaused ? "stop.fill" : "play.fill")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .foregroundColor(settings.accentColor.accent2)
                    .transition(.opacity)
            }
        }
        // 26, the list reader's play glyph (`playbackMenuControlLabel` in SurahView), in the same 50 pt
        // button, so the two readers' play buttons match (Abu, 2026-11-30). It was 22.
        .frame(width: 26 * footerScale, height: 26 * footerScale)
        // Square, and exactly as tall as the info panel it sits beside.
        .frame(width: footerHeight, height: footerHeight)
        .contentShape(Rectangle())
        .conditionalGlassEffect(rectangle: true)
    }
}

/// Which of the host's bottom controls `SurahPageReader` is placing (see `bottomControls`). The reader
/// places each on its own, because it owns their ROOM: the mini player is mounted only while
/// `playerRoom` holds (and at the size the reader has made room for), and the selection bar takes the
/// controls row's place only once `selectRoom` has - each in one step, faded by the reader
/// (`applyPlayerRoom`, `applySelecting`). The host reads the part, never the live intent, for both.
enum PageReaderControlsPart {
    /// The mini player: one row across a wide reader's whole width (`singleRow`), the stacked card over
    /// the controls row on a narrow one. `expanded` is the size the reader has given it room for.
    case nowPlaying(singleRow: Bool, expanded: Bool)
    /// The legend / search row, or select mode's bulk-action bar while `selecting`.
    case bar(selecting: Bool)
}

/// One page of the mushaf. Its body is only built when the page scrolls into view.
private struct MushafPageContent: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The lit themes' washes on this page (see `ThemeHighlights`).
    @ObservedObject private var themeHighlights = ThemeHighlights.shared
    // Deliberately NOT @ObservedObject: this page only hands quranData to its secondary sheets as an
    // environment object. Observing it made every mounted page re-render on every QuranData publish.
    private let quranData = QuranData.shared
    /// The coalesced playback snapshot (see `SurahPageReader`), not the raw player (Phase 10.4).
    @ObservedObject private var nowPlaying = QuranPlayer.shared.nowPlaying
    private var quranPlayer: QuranPlayer { .shared }
    /// Play Word by Word's run (WordClipPlayer; publishes on start and stop only): its ayah takes the
    /// recitation tint while the clips sound.
    @ObservedObject private var wordClips = WordClipPlayer.shared
    /// Observed so pinning an ayah's display choices (beginner spacing, tajweed, tashkeel, dots, ...)
    /// re-evaluates this page: the composed text changes, and the render cache key (which folds in this
    /// page's pins) has to be recomputed to pick it up.
    @ObservedObject private var displayOverrides = AyahDisplayOverrides.shared
    /// Test Mode (see `QuranTestMode`): which of this page's ayahs draw in clear ink.
    @ObservedObject private var testMode = QuranTestMode.shared

    let page: MushafPage
    /// Route a sheet request to the reader's HOST instead of presenting it here: a page is mounted only
    /// while it is inside the pager's window, and unmounting a view that owns a live `.sheet` dismisses
    /// that sheet. This page owns NO sheet - see `SurahPageReader.onRequestSheet`.
    var onRequestSheet: ((AyahRowSheetKind, Surah, Ayah) -> Void)? = nil
    /// The ayah whose actions sheet the host has up (tinted while it is open).
    var actionsSheetAyah: HighlightedAyahRef? = nil
    /// A tapped surah heading in the page TEXT (the name/basmala where a surah begins mid-page): the
    /// READER presents the surah info sheet (`SurahPageReader.headerInfoSurah`), never this page.
    var onShowSurahInfo: ((Surah) -> Void)? = nil

    /// The ayah the app is drawing attention to, shared with the list reader so a highlight survives a
    /// switch between reading modes. Tapping an ayah toggles it; opening to an ayah (last-read / search) or
    /// switching modes sets it. It stays lit until another ayah is selected or it is tapped again - a reading
    /// aid for keeping your place, deliberately sticky and NOT tied to the actions sheet.
    @Binding var highlightedAyah: HighlightedAyahRef?
    /// The search-arrival snippet (target ayah + matched term), colored in accent within the page text
    /// until the reader's first touch clears it.
    var arrivalHighlight: (ref: HighlightedAyahRef, term: String, words: [Int])? = nil
    var onClearArrival: (() -> Void)? = nil
    /// The in-page find, while its query is live: every matching ayah's matched substrings in accent,
    /// tajweed flattened for the whole page (see `MushafPageTextView.searchHighlight`).
    var searchHighlight: MushafLiveSearch? = nil
    /// Multi-select: while on, taps toggle whichever ayah was touched - of EITHER surah the page carries -
    /// instead of marking it; selected ayahs take the accent tint.
    var isSelecting: Bool = false
    var selectedAyahs: Set<HighlightedAyahRef> = []
    var onToggleSelection: ((Int, Int) -> Void)? = nil
    var onExtendSelection: ((Int, Int) -> Void)? = nil
    /// Whether the reader's chrome is folded away - the fitted page's centering nudge applies only
    /// then (collapsed, the visible band's top edge hides navigation-bar dead space; uncollapsed,
    /// both edges are real chrome and plain centering is already visually even).
    var bottomBarsCollapsed: Bool = false
    /// Off inside a two-page spread, where the reader draws one spine down the gutter instead.
    var showsSpine: Bool = true
    /// This is the page the reader OPENED on and has not turned away from: with nothing composed for
    /// it yet, its render is made before its first frame (`MushafPageRenderCache.renderNow`) instead of
    /// behind the spinner (Abu, 2026-11-13: "When page first opens there's a progress view I don't
    /// want that should be preprocessed before it opens").
    var opensReader: Bool = false
    /// On screen or sliding onto it, as the pager says (`MushafPageOnScreenKey`): such a page draws
    /// itself on the spot when nothing is composed for it. False only for a neighbour the pager has
    /// typeset ahead of a swipe, which may wait for its fit out of sight.
    @Environment(\.mushafPageOnScreen) private var onScreen

    /// Padding around the ayah block; the composer measures fit against the same text width and height.
    /// No slack constants beyond these: the fit verifies against the real TextKit layout, so the text gets
    /// every point the paddings don't take. Vertically almost nothing - the Quranic faces carry generous
    /// line-box air above the first ink and below the last (room for stacked marks), which reads as the
    /// page's visual margin on its own; real padding on top of it just shrank the font.
    /// Narrow on purpose (they were 20/6): every point of margin is paid for twice horizontally and
    /// once per page vertically, and the maximize-font rule says the text takes it instead. The faces'
    /// own line-box air keeps the page from touching the chrome even at these values.
    fileprivate static let textPadding: CGFloat = 12
    fileprivate static let verticalPadding: CGFloat = 2

    /// The page-TEXT geometry a pager band of `band` gives a page: what the render cache keys on, and
    /// what the reader's measured band becomes for the prewarm (`MushafPageRenderCache.noteVisibleGeometry`).
    fileprivate static func textGeometry(in band: CGSize) -> (width: CGFloat, height: CGFloat) {
        (max(band.width - textPadding * 2, 1), max(band.height - verticalPadding * 2, 1))
    }

    #if DEBUG
    /// "-openPageSheet" fires once per launch, on the first page that carries the target ayah.
    private static var debugPageSheetFired = false
    #endif

    /// Bumped when an async render lands so the body re-reads the cache (see `renderAsync`).
    @State private var renderTick = 0

    /// The key window's width, for clamping a stale band from the other orientation (see `body`). NOT
    /// `screen.bounds.width`, which is the physical panel and does not change on a rotation.
    fileprivate static var windowWidth: CGFloat {
        mushafWindowWidth()
    }

    // (No sheet state here, on purpose. The long-press actions sheet, the secondaries it asks for, the
    // surah-info sheet and the double-tapped word cards are all presented by the HOST through
    // `onRequestSheet` / `onShowSurahInfo`: a page that owned a `.sheet` lost it whenever it left the
    // pager's window - on a manual swipe, or on the turn that follows the recitation - which was "the
    // sheet dismissed itself" in every one of its forms. See `Docs/Quran/Page Mode Sheet Ownership.md`.)

    private func ayahRef(surahID: Int, ayahID: Int) -> (Surah, Ayah)? {
        for segment in page.segments where segment.surah.id == surahID {
            if let ayah = segment.ayahs.first(where: { $0.id == ayahID }) {
                return (segment.surah, ayah)
            }
        }
        return nil
    }

    /// The ayah being recited right now, if it's on this page - it gets an accent-tinted background.
    private var playingAyah: (surahID: Int, ayahID: Int)? {
        // Play Word by Word lights its ayah the same way while its clips sound.
        if let words = wordClips.current, ayahRef(surahID: words.surah, ayahID: words.ayah) != nil {
            return (words.surah, words.ayah)
        }
        guard let surahID = nowPlaying.currentSurahNumber,
              let ayahID = nowPlaying.currentAyahNumber,
              ayahRef(surahID: surahID, ayahID: ayahID) != nil else { return nil }
        return (surahID, ayahID)
    }

    /// The recited ayah, tinted in the accent. This is the follow-along, and it keeps working while an ayah is
    /// marked - the mark is a separate, quieter tint (below), so marking an ayah never costs you the ability to
    /// see where the reciter is.
    private var recitingAyah: (surahID: Int, ayahID: Int)? {
        playingAyah
    }

    /// The shared highlight (tap-marked, or opened-to / mode-switched onto), tinted grey. Suppressed while it
    /// IS the recited ayah, so the two tints can't fight over the same range.
    private var markedAyah: (surahID: Int, ayahID: Int)? {
        guard let highlightedAyah, ayahRef(surahID: highlightedAyah.surahID, ayahID: highlightedAyah.ayahID) != nil else { return nil }
        let marked = (surahID: highlightedAyah.surahID, ayahID: highlightedAyah.ayahID)
        if let playingAyah, playingAyah == marked { return nil }
        return marked
    }

    /// The long-pressed ayah, tinted while its actions sheet is open (task: keep the selection lit until the
    /// sheet is gone). The host owns the sheet and names its ayah (`actionsSheetAyah`); only an ayah on
    /// THIS page tints. Suppressed when it coincides with the reciting/marked tints.
    private var sheetAyahTint: (surahID: Int, ayahID: Int)? {
        guard let actionsSheetAyah,
              ayahRef(surahID: actionsSheetAyah.surahID, ayahID: actionsSheetAyah.ayahID) != nil else { return nil }
        let ref = (surahID: actionsSheetAyah.surahID, ayahID: actionsSheetAyah.ayahID)
        if let playingAyah, playingAyah == ref { return nil }
        return ref
    }

    /// The ayahs of this page Test Mode is hiding, when the page's text is one it hides (see
    /// `QuranTestMode.hides(pageLanguage:)`): drawn in clear ink over a faint bar, number ornaments kept.
    private var testHiddenOnPage: [(surahID: Int, ayahID: Int)] {
        guard testMode.isOn, testMode.hides(pageLanguage: settings.resolvedMushafPageLanguage) else { return [] }
        return page.segments.flatMap { segment in
            segment.ayahs.compactMap { ayah in
                testMode.isHidden(surah: segment.surah.id, ayah: ayah.id) ? (segment.surah.id, ayah.id) : nil
            }
        }
    }

    /// Tap an ayah to mark it, tap it again to clear it. Tapping a different ayah moves the mark. Writes the
    /// shared highlight so the mark carries over to the list reader.
    private func toggleHighlight(surahID: Int, ayahID: Int) {
        settings.hapticFeedback()
        let tapped = HighlightedAyahRef(surahID: surahID, ayahID: ayahID)
        withAnimation(.easeInOut(duration: 0.15)) {
            highlightedAyah = highlightedAyah == tapped ? nil : tapped
        }
    }

    /// A printed mushaf is a spread, and the spine rule marks the inner edge so you can tell at a glance
    /// which side of the spread you're on. The book opens right-to-left: page 1 carries its rule on the
    /// RIGHT (the edge you turn from), even pages on the left.
    private var spineIsLeading: Bool { page.page % 2 == 0 }

    var body: some View {
        RenderCounter.hit("MushafPageContent")
        ChangePrinter.hit(Self.self)
        return GeometryReader { geo in
            // iPadOS 26 floats a split view's sidebar over the detail column's leading edge and hands
            // the overlap down as a horizontal safe-area inset. A page in the paged TabView is laid out
            // UNDER that inset (a List is not), so it comes out of the band here and the page is padded
            // clear of it below: without this the 13-inch iPad's page ran 12 pt past the screen's right
            // edge and its first 12 pt sat under the sidebar (2026-10-12). Zero everywhere else.
            let sideInsets = geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing
            let fullWidth = max(geo.size.width - sideInsets, 1)
            // Clamp to the window: across a rotation this reader delivers its last LANDSCAPE width
            // LATE (Abu, 2026-10-07 - the page stayed laid out at 678pt inside a 402pt portrait screen
            // and its text ran off both edges). A page can never be wider than the window, so a report
            // that is belongs to the orientation we just left; the correct width follows a pass later.
            let band = Self.windowWidth > 0 ? min(fullWidth, Self.windowWidth) : fullWidth
            let width = max(band - Self.textPadding * 2, 1)
            #if DEBUG
            let _ = Self.logGeometry(page: page.page, size: geo.size, insets: geo.safeAreaInsets,
                                     frame: geo.frame(in: .global))
            #endif
            // The page's FRAME is the region it can show - every piece of reader chrome is already subtracted
            // from it. Measured on an iPhone 16 Pro (points, screen 874 tall) with the reader open:
            //
            //   plain page mode   frame 144...697   safeAreaInsets top 44, bottom 0
            //   comparison mode   frame 144...664   safeAreaInsets top 44, bottom 0
            //
            // The pinned surah header sits ABOVE 144 and the controls/footer/tab bar BELOW the frame's bottom
            // (which moves up by exactly the riwayah bar's height when comparison mode adds it). So the bars
            // reduce the frame; they are NOT handed down as insets. The 44 is the navigation bar, which is
            // nowhere near this view - subtracting it took 44pt off every page's budget for chrome that
            // covers nothing, and because a ScrollView TOP-pins content shorter than its viewport, all 44
            // landed as dead space BELOW the page. That was the "page sits too high" bug: the block was
            // centered correctly, but inside a band 44pt shorter than the one it was drawn in.
            let visibleHeight = max(geo.size.height, 1)
            // The height the TEXT actually gets: the visible region minus its own vertical padding, nothing
            // else. The fit verifies against the real TextKit layout, so no slack is reserved on top.
            let textHeight = max(visibleHeight - Self.verticalPadding * 2, 1)
            // The cache first. The fits behind it run on background lanes, ahead of the reader (the
            // ring, the chrome twins, the whole book's numbers), so that a turn finds its page here.
            // `renderTick` is the re-read signal an async render fires when it lands.
            let _ = renderTick
            let cached = MushafPageRenderCache.renderedIfAvailable(page: page, width: width, height: textHeight)
            // The height budget moved (a bar appeared/disappeared, the mini player mounted, a transition
            // is mid-flight): keep the render this page was showing on screen while the exact fit lands
            // in the background: content over a loading flash. Same width and settings, so the text
            // re-wraps identically; a render for a taller band is drawn scaled into this one, a shorter
            // one sits centred in it (`renderedPageBody`), so the page rides an animated band smoothly.
            let standIn = cached == nil ? MushafPageRenderCache.nearestRendered(page: page, width: width, height: textHeight) : nil
            // "Cache-only" holds for a page nobody can see. A page ON SCREEN with nothing at all to
            // show is made here, now (`renderNow`): the reader's opening page since 2026-11-13, every
            // page since 2026-12-12 (Abu: "I NEVER WANT PROGRESS VIEW TO HAPPEN"). First, though, a
            // render of this page at another WIDTH, drawn scaled (`resizedStandIn`): a rotation or a
            // window being resized hands the page a new width on every frame, and a fit for each would
            // hold the resize. Only where the composer fits the page to its band; a page that scrolls
            // composes at once and has no size search to spare. A neighbour out of sight takes a
            // lane's finished product if there is one, and otherwise waits as it always has.
            let seen = onScreen || opensReader
            let resized = cached == nil && standIn == nil && seen && settings.mushafFitPage
                && Self.composerShrinksPages(settings)
                ? MushafPageRenderCache.resizedStandIn(page: page, width: width) : nil
            let exact = cached ?? (standIn == nil && resized == nil
                ? MushafPageRenderCache.renderNow(page: page, width: width, height: textHeight, onScreen: seen) : nil)
            // A band a page is actually shown at: its renders may stand in for a neighbouring band's
            // later (`nearestRendered`, `shownGeometries`).
            let _ = exact == nil ? () : MushafPageRenderCache.noteShown(width: width, height: textHeight)
            let shown = exact ?? standIn ?? resized?.rendered
            ZStack {
                if let shown {
                    // ONE text view for every render this page shows, the exact fit and the fallback
                    // alike, so a swap between them re-typesets that view in place, in a single frame.
                    // Never a SwiftUI identity swap: that left the old page gone a frame or two before
                    // the new UITextView had drawn, a blank blink on every re-wrap (measured 2026-09-21).
                    renderedPageBody(rendered: shown, width: width, visibleHeight: visibleHeight,
                                     layoutWidth: exact == nil && standIn == nil ? resized?.width : nil)
                } else {
                    // Nothing to draw, and nothing drawn: no loading placeholder (until 2026-12-12 a
                    // pulsing book, and a spinner before that). Reached by a neighbour the pager has
                    // typeset ahead and keeps out of sight, for the beat its fit takes on a lane, and
                    // by what is not a page at all (a collapsed frame mid-navigation, a page of a
                    // pagination no longer shown). A page on screen never comes here: `renderNow`
                    // makes it above, and the trace line below says so if one ever does.
                    let _ = MushafPageRenderCache.fitTrace("BLANK \(MushafPageRenderCache.traceLabel(page)) \(Int(width.rounded()))x\(Int(textHeight.rounded())) seen=\(seen ? 1 : 0)")
                    #if DEBUG
                    let _ = seen ? MushafBlankProbe.shared.note(\.blanks) : ()
                    #endif
                    Color.clear
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            // Clear of the floating sidebar's overlap (see `sideInsets` above).
            .padding(.leading, geo.safeAreaInsets.leading)
            .padding(.trailing, geo.safeAreaInsets.trailing)
            .overlay {
                if exact == nil {
                    // `.task(id:)`, NOT `.onAppear`: if the geometry changes while the fit is in flight
                    // (rotation, a bar appearing), the finished render lands under the OLD key, the body
                    // re-checks under the NEW one and misses - and an onAppear that already fired would
                    // never request the new-geometry render, leaving the spinner up forever. The id re-runs
                    // this whenever the geometry the page needs actually changes; renderAsync dedupes by
                    // key, so repeats are free.
                    // The page's content span is part of the id: a repagination hands this view a page
                    // with the same number and different ayahs, and the running task still holds the old
                    // one - it must restart with the page actually on screen.
                    Color.clear
                        .allowsHitTesting(false)
                        // And the settings signature with the page's pins (`renderToken`): keyed on the
                        // geometry and content alone, a second settings change that arrived while the
                        // first fit was in flight (a font size slider drag) was never requested, and the
                        // page sat on a spinner or on the first change's render (2026-10-04).
                        .task(id: "\(width)|\(textHeight)|\(MushafPageRenderCache.renderToken(page: page, width: width, height: textHeight))") {
                            // Debounced: during a chrome transition (a picker collapsing after a jump, the
                            // mini player mounting) the height SWEEPS through intermediate values frame by
                            // frame, and composing for each transient fitted the page to heights it never
                            // rests at - the first one to land showed the page briefly fitted SHORT before
                            // the settled fit grew it back (the shrink-then-grow flash on every picker
                            // jump), while churning the fit queues with throwaway work. The task id cancels
                            // this on every geometry change, so the sleep lets only a geometry that has
                            // held still for a beat reach the fit queue; the last good render of this page
                            // stays up meanwhile.
                            // A geometry some page has already finished a fit at is proven to be one the
                            // reader rests at, so the debounce would only add 150 ms of blank page to every
                            // cold swipe during an ordinary read. It applies to UNPROVEN geometries only.
                            let settled = MushafPageRenderCache.hasSettledRender(width: width, height: textHeight)
                            if !settled {
                                // 220 ms: the find bar's slide eases in so gently that its first
                                // few frames held one transient height past a 150 ms wait.
                                try? await Task.sleep(nanoseconds: 220_000_000)
                                guard !Task.isCancelled else { return }
                            }
                            MushafPageRenderCache.fitTrace("TASK \(MushafPageRenderCache.traceLabel(page)) \(Int(width.rounded()))x\(Int(textHeight.rounded())) settled=\(settled)")
                            MushafPageRenderCache.renderAsync(page: page, width: width, height: textHeight) {
                                renderTick &+= 1
                            }
                        }
                }
            }
        }
        .overlay(alignment: spineIsLeading ? .leading : .trailing) { if showsSpine { spineRule } }
        // No pinned surah header here: it belongs to the READER (`SurahPageReader.pinnedSurahHeader`), one
        // for the whole pager. A header per page rode INSIDE the pager, so every turn - including one
        // between two pages of the SAME surah - slid it out and slid an identical copy in.
        // A mushaf page is fixed-size: the Arabic uses absolute point sizes, and the chrome must not grow with
        // Dynamic Type either, or it would eat the space the text was fitted into.
        .dynamicTypeSize(.large)
        // No `.sheet` on a page - see the note by `renderTick`. Every sheet goes to the host.
        #if DEBUG
        // "-openPageSheet actions|tafsir|customRange|share|word" opens that sheet for the "-lastRead"
        // ayah once its page is on screen (the list reader has "-openRowSheet"): a long press cannot be
        // driven headlessly. "word" is the double-tapped word card for the "-wordIndex <n>" token.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            guard !Self.debugPageSheetFired,
                  let i = args.firstIndex(of: "-openPageSheet"), i + 1 < args.count,
                  let j = args.firstIndex(of: "-lastRead"), j + 1 < args.count else { return }
            let parts = args[j + 1].split(separator: ":")
            guard parts.count == 2, let surahID = Int(parts[0]), let ayahID = Int(parts[1]),
                  let ref = ayahRef(surahID: surahID, ayahID: ayahID) else { return }
            Self.debugPageSheetFired = true
            let kind = args[i + 1]
            let wordIndex = args.firstIndex(of: "-wordIndex")
                .flatMap { args.indices.contains($0 + 1) ? Int(args[$0 + 1]) : nil } ?? 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if kind == "word" {
                    presentWordMeaning(surahID: surahID, ayahID: ayahID, wordIndex: wordIndex)
                    return
                }
                let request: AyahRowSheetKind = kind == "tafsir" ? .secondary(.tafsir)
                    : kind == "customRange" ? .secondary(.customRange)
                    : kind == "share" ? .secondary(.share)
                    : .actions
                onRequestSheet?(request, ref.0, ref.1)
            }
        }
        #endif
    }

    /// Double tap on a word: open its meaning card - the gloss + tajweed card on Hafs, the riwayah
    /// word card on a non-Hafs riwayah with a bundled pack (the same routing as the actions sheet's
    /// word tap). The word index arrives over the COMPOSED page's tokens; the ayah's trailing number
    /// ornament is one extra final token, dropped here by the bounds check against the display text.
    private func presentWordMeaning(surahID: Int, ayahID: Int, wordIndex: Int) {
        // The same switch as the list reader's word tap: "Tap a Word for Its Meaning" covers both
        // modes (its caption says so), so with it off a double tap here does nothing.
        guard settings.wordByWordMeanings, !isSelecting,
              let (surah, ayah) = ayahRef(surahID: surahID, ayahID: ayahID) else { return }
        // Test Mode: a hidden ayah's word is the answer, so no card for it (the list reader turns its word
        // taps off the same way). The double tap cancels the single tap's reveal, so this does nothing.
        guard !(testMode.hides(pageLanguage: settings.resolvedMushafPageLanguage)
                && testMode.isHidden(surah: surahID, ayah: ayahID)) else { return }
        // The ayah's own pins shape the composed text the tap landed on; beginner spacing splits every
        // letter into a token, so no word index can be trusted there (the list rows opt out the same way).
        let choices = displayOverrides.choices(surah: surah.id, ayah: ayah.id, settings: settings)
        guard !choices.beginner else { return }
        let displayText = ayah.displayArabicText(
            surahId: surah.id,
            clean: choices.hideTashkeel,
            removeDots: choices.hideDots,
            qiraahOverride: settings.displayQiraahForArabic
        )
        let tokens = WordTokens.tokens(in: displayText)
        guard tokens.indices.contains(wordIndex) else { return }

        if settings.isHafsDisplay {
            WordCardTrace.stamp("request")
            let glosses = WordByWordStore.shared.glosses(
                surah: surah.id, ayah: ayah.id,
                rawText: ayah.rawArabicText(surahId: surah.id, qiraahOverride: nil),
                displayText: displayText
            ) ?? []
            settings.hapticFeedback()
            // Presented by the HOST, never by this page: see `SurahPageReader.onRequestSheet`.
            onRequestSheet?(.word(TappedWord(
                index: wordIndex,
                word: tokens[wordIndex],
                meaning: glosses.indices.contains(wordIndex) ? glosses[wordIndex] : "",
                total: glosses.isEmpty ? tokens.count : glosses.count
            )), surah, ayah)
        } else {
            let tag = Settings.Riwayah.canonicalTag(settings.displayQiraahForArabic ?? "")
            guard !tag.isEmpty, QiraahTajweedStore.shared.isAvailable(tag: tag) else { return }
            settings.hapticFeedback()
            onRequestSheet?(.riwayahWord(RiwayahTappedWord(
                index: wordIndex,
                word: tokens[wordIndex],
                total: tokens.count,
                tag: tag
            )), surah, ayah)
        }
    }

    /// Tap a surah's name/basmala in the page text to read about the surah. The READER presents the
    /// sheet (`SurahPageReader.headerInfoSurah`): a page must not own one.
    private func showSurahInfo(surahID: Int) {
        guard let surah = quranData.surah(surahID) else { return }
        settings.hapticFeedback()
        onShowSurahInfo?(surah)
    }

    /// The bookmarked ayahs among the ones this page shows - each gets a bookmark glyph over its number
    /// ornament.
    ///
    /// ONE walk of the bookmark list, not one per ayah: `settings.isBookmarked` is a linear scan, and this is
    /// evaluated on every body pass - which during recitation means every player tick, on all three mounted
    /// pages. Asking it per ayah made that ~45 full scans a tick.
    /// Every ayah on the page a lit theme names, with its wash - one dictionary hit per ayah.
    private var themeWashesOnPage: [(surahID: Int, ayahID: Int, color: ThemeWashColor)] {
        guard !themeHighlights.isEmpty else { return [] }
        return page.ayahRefs.compactMap { ref in
            themeHighlights.wash(surah: ref.surahID, ayah: ref.ayahID).map { (ref.surahID, ref.ayahID, $0) }
        }
    }

    /// The page colour a light theme wash steps away from: the theme's own on Sepia, Gray and Custom,
    /// nil (white or black) otherwise.
    private var themeWashGround: UIColor? {
        guard !themeHighlights.isEmpty, settings.hasCustomThemeColors,
              let ground = settings.themeBackgroundColor else { return nil }
        return UIColor(ground)
    }

    private var bookmarkedAyahsOnPage: [(surahID: Int, ayahID: Int, highlight: AyahHighlightColor?)] {
        guard !page.ayahRefs.isEmpty else { return [] }
        // One dictionary hit per ayah on the page (Phase 10.8) instead of a walk of every bookmark per
        // mounted page per pass (hundreds of bookmarks for a long-time reader, 13-29 pages). Ordered by
        // bookmark index, which is the order the walk produced. The highlight rides along: it lives on
        // the bookmark record.
        var found: [(index: Int, surahID: Int, ayahID: Int, highlight: AyahHighlightColor?)] = []
        for ref in page.ayahRefs {
            guard let index = settings.bookmarkIndex(surah: ref.surahID, ayah: ref.ayahID),
                  let bookmark = settings.bookmarkedAyah(surah: ref.surahID, ayah: ref.ayahID) else { continue }
            found.append((index, ref.surahID, ref.ayahID, bookmark.highlight))
        }
        found.sort { $0.index < $1.index }
        return found.map { (surahID: $0.surahID, ayahID: $0.ayahID, highlight: $0.highlight) }
    }

    /// Fit-to-page typesets the WHOLE page into the band the reader can see, so there is nothing below the
    /// fold to scroll to - and a live scroll view there only lets the page be dragged off its own margins and
    /// rubber-banded back (user report: "if fit to page don't allow me to scroll up or down"). So once the
    /// page genuinely fits, the scroll container is dropped entirely. A page that still overflows keeps it:
    /// the composer refuses to shrink English pages, the system font and the opening spread (see
    /// `MushafPageComposer.fittedFontSize`), and those must remain reachable.
    ///
    /// `layoutWidth`: the width `rendered` was laid out at when that is not this band's (a stand-in
    /// across a rotation or a window resize, `MushafPageRenderCache.resizedStandIn`). The text view
    /// keeps that layout and the whole page is drawn smaller, to fit this band both ways.
    @ViewBuilder
    private func renderedPageBody(rendered: MushafRenderedPage, width: CGFloat, visibleHeight: CGFloat,
                                  layoutWidth: CGFloat? = nil) -> some View {
        #if DEBUG
        let _ = Self.logFit(page: page.page, rendered: rendered, width: width, visibleHeight: visibleHeight,
                            collapsed: bottomBarsCollapsed,
                            scales: settings.mushafFitPage && Self.composerShrinksPages(settings))
        #endif
        // The 1pt tolerance absorbs layout-height ceil rounding: a page fitted flush to its budget
        // must never fall into the scroll branch over a fraction of a point (user rule: fit-to-page
        // must never scroll or rubber-band).
        let fits = rendered.height + Self.verticalPadding * 2 <= visibleHeight + 1
        if let layoutWidth, layoutWidth > 0 {
            // Another width's render (the caller sends one only where the composer fits pages): the
            // same branch and the same text view as the fitted page below, so the exact fit that
            // follows re-typesets it in place.
            let scale = max(min(width / layoutWidth,
                                (visibleHeight - Self.verticalPadding * 2) / max(rendered.height, 1), 1), 0.05)
            pageTextBody(rendered: rendered, width: layoutWidth, visibleHeight: visibleHeight, zoomable: true,
                         scale: scale)
        } else if settings.mushafFitPage, fits || Self.composerShrinksPages(settings) {
            // The fitted page zooms like the facsimile: pinch in and it stays, the fit is the floor.
            //
            // Fit Page is on and the composer DOES shrink this kind of page, so a render taller than
            // the band can only be one fitted for a different band: the last good render shown while
            // a refit is in flight (a bar mounting, a rotation, a Mac window being resized), or a
            // refit that never landed. It used to fall into the scroll container below, where its
            // bottom lines sat under the legend/search bar until dragged (Mac report, 2026-09-06:
            // "the page goes underneath the buttons on certain pages"). Scale it into the band
            // instead, top-anchored, the way a PDF viewer treats a page mid-resize: nothing hides,
            // and the exact refit replaces it the moment it lands.
            //
            // One branch for both (2026-09-23): an animated band sweeps across the render's own height
            // (the bars folding back, the mini player mounting), and two branches swapped the page's
            // view for a new one right there, mid-animation. Here the scale just follows the band.
            //
            // Except on a band the reader is KNOWN to rest at (`hasSettledRender`: the landing of a
            // one-step chrome change, or a geometry some page has finished a fit at): there the exact fit
            // is already on its way with no settle debounce, and a Hafs page's refit differs from this
            // render only in its line pitch (print-matched pages are width-bound, the font does not
            // change). Scaled, the whole page shrank into a narrow column for that fit and grew back
            // (Abu, 2026-10-11: "ugly shrinks the page for a second before fitting in"); kept at its
            // size, top-anchored and clipped to the band, it loses a line or two under the bottom edge
            // for a few frames and then settles. Mid-sweep bands (a Mac window being resized) are not
            // settled, so they keep the scaled follow.
            let landing = !fits && MushafPageRenderCache.hasSettledRender(width: width,
                                                                          height: visibleHeight - Self.verticalPadding * 2)
            let scale = fits || landing ? 1 : max(min((visibleHeight - Self.verticalPadding * 2) / max(rendered.height, 1), 1), 0.05)
            pageTextBody(rendered: rendered, width: width, visibleHeight: visibleHeight, zoomable: true, scale: scale,
                         clipsToBand: landing)
        } else {
            ScrollView {
                pageTextBody(rendered: rendered, width: width, visibleHeight: visibleHeight, zoomable: false)
            }
        }
    }

    /// The pages `MushafPageComposer.fittedSize` actually shrinks to the height budget: the Arabic
    /// page in a Quranic face. English pages and the system face keep their size and scroll.
    private static func composerShrinksPages(_ settings: Settings) -> Bool {
        let language = settings.resolvedMushafPageLanguage
        return !language.isEnglish && !settings.quranUsesSystemArabicFont
    }

    #if DEBUG
    /// "-pageFitLog": one line per page body pass in the system log (`log show --predicate
    /// 'eventMessage CONTAINS "PAGEFIT"'`), naming the render's height against the band it was
    /// given and which branch it took - the fitted page or the overflow scroller. Written for the
    /// Mac report "the page goes under the bottom controls on certain pages", which no simulator
    /// geometry reproduced: run the Mac build with this argument and read the lines for the page.
    private static let pageFitLogEnabled = ProcessInfo.processInfo.arguments.contains("-pageFitLog")

    /// With `-pageFitLog`: the page's proposed size and the safe-area insets it was handed, one line per
    /// body pass (a floating iPad sidebar shows up here as a leading inset).
    private static func logGeometry(page: Int, size: CGSize, insets: EdgeInsets, frame: CGRect) {
        guard pageFitLogEnabled else { return }
        NSLog("PAGEFIT geo page=%d size=%.1fx%.1f global x=%.1f...%.1f safe l=%.1f r=%.1f t=%.1f b=%.1f",
              page, size.width, size.height, frame.minX, frame.maxX,
              insets.leading, insets.trailing, insets.top, insets.bottom)
    }

    private static func logFit(page: Int, rendered: MushafRenderedPage, width: CGFloat, visibleHeight: CGFloat,
                               collapsed: Bool, scales: Bool) {
        guard pageFitLogEnabled else { return }
        let fits = rendered.height + verticalPadding * 2 <= visibleHeight + 1
        let branch = fits ? "FITTED" : (scales ? "SCALED-TO-BAND" : "OVERFLOW-SCROLL")
        NSLog("PAGEFIT page=%d rendered=%.1f visible=%.1f width=%.1f font=%.2f print=%d collapsed=%d %@",
              page, rendered.height, visibleHeight, width, rendered.fontSize,
              rendered.printMatched ? 1 : 0, collapsed ? 1 : 0, branch)
    }
    #endif

    private func pageTextBody(rendered: MushafRenderedPage, width: CGFloat, visibleHeight: CGFloat,
                              zoomable: Bool, scale: CGFloat = 1, clipsToBand: Bool = false) -> some View {
                // The recited word reaches the page through this host, which re-renders the text view
                // alone on each word (an attribute edit in place, see `updateUIView`), never this reader.
                PlayingWordHost(keys: Set(rendered.ranges.filter { $0.ayahID > 0 }.map {
                    PlayingWordLink.AyahKey(surah: $0.surahID, ayah: $0.ayahID)
                })) { playingWord in
                MushafPageTextView(
                    pageNumber: page.page,
                    attributed: rendered.text,
                    ranges: rendered.ranges,
                    width: width,
                    height: rendered.height,
                    // Not while selecting: the reciting ayah's accent IS the selected ayah's tint, and
                    // the page has no circle to tell the two apart (2026-11-19). The recited word keeps
                    // its own, stronger tint, and the playing surah's name stays lit.
                    highlight: isSelecting ? nil : recitingAyah,
                    highlightColor: settings.accentColor.color,
                    playingWord: playingWord.map { (surahID: $0.surah, ayahID: $0.ayah, index: $0.index, count: $0.count) },
                    playingSurahID: nowPlaying.currentSurahNumber,
                    // Select mode shows the selection's tint and nothing else, as the list rows do
                    // (`AyahRow.wash`): a grey mark beside the checked ayahs reads as one more of them.
                    mark: isSelecting ? nil : (markedAyah ?? sheetAyahTint),
                    termHighlight: arrivalHighlight.map { (surahID: $0.ref.surahID, ayahID: $0.ref.ayahID, term: $0.term, words: $0.words) },
                    searchHighlight: searchHighlight.map { highlight in
                        (matches: highlight.matches.map { (surahID: $0.surahID, ayahID: $0.ayahID) }, term: highlight.term,
                         rule: highlight.rule, words: highlight.words)
                    },
                    selected: isSelecting ? selectedAyahs.map { (surahID: $0.surahID, ayahID: $0.ayahID) } : [],
                    bookmarked: bookmarkedAyahsOnPage,
                    themeWashes: themeWashesOnPage,
                    washGround: themeWashGround,
                    testHidden: testHiddenOnPage,
                    baselineOffset: rendered.baselineOffset,
                    baselineBand: rendered.baselineBand,
                    zoomsLikePDF: zoomable
                ) { surahID, ayahID in
                    guard ayahRef(surahID: surahID, ayahID: ayahID) != nil else { return }
                    // Select mode: taps build the selection - ANY ayah on the page, whichever of the (up to
                    // two) surahs it belongs to - and never touch the reading mark.
                    if isSelecting {
                        settings.hapticFeedback()
                        onToggleSelection?(surahID, ayahID)
                        return
                    }
                    // Test Mode: the tap that marks an ayah is the one that shows it, as in the list.
                    testMode.select(surah: surahID, ayah: ayahID)
                    // A search arrival clears in ONE tap: touching the arrived ayah removes the accent
                    // snippet AND its selection together. A tap elsewhere clears the snippet and acts
                    // on the tapped ayah as usual.
                    if let arrival = arrivalHighlight {
                        settings.hapticFeedback()
                        onClearArrival?()
                        if arrival.ref.surahID == surahID, arrival.ref.ayahID == ayahID {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                highlightedAyah = nil
                            }
                            return
                        }
                    }
                    toggleHighlight(surahID: surahID, ayahID: ayahID)
                } onLongPressAyah: { surahID, ayahID in
                    guard let ref = ayahRef(surahID: surahID, ayahID: ayahID) else { return }
                    settings.hapticFeedback()
                    // Select mode: a hold (or a right click) selects, the run from the ayah checked
                    // last through this one, or this ayah alone when there is none. It never opens
                    // the actions sheet over the selection: that sheet acted on its one ayah while
                    // the bar under it acted on the picked ones, and the list reader's hold has
                    // never opened it mid-selection (2026-11-19).
                    if isSelecting {
                        withAnimation(.easeInOut(duration: 0.1)) {
                            (onExtendSelection ?? onToggleSelection)?(surahID, ayahID)
                        }
                        return
                    }
                    // A long press on a DIFFERENT ayah while one is selected moves the selection
                    // there. The tint precedence is `markedAyah ?? sheetAyahTint`, so without this
                    // the old mark stayed lit behind the new ayah's actions sheet - the "long-press
                    // doesn't move the selection" bug. No selection, or the same ayah pressed again:
                    // nothing to move, current behavior kept.
                    let pressed = HighlightedAyahRef(surahID: surahID, ayahID: ayahID)
                    if highlightedAyah != nil, highlightedAyah != pressed {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            highlightedAyah = pressed
                        }
                    }
                    onRequestSheet?(.actions, ref.0, ref.1)
                } onTapHeading: { surahID in
                    showSurahInfo(surahID: surahID)
                } onDoubleTapWord: { surahID, ayahID, wordIndex in
                    presentWordMeaning(surahID: surahID, ayahID: ayahID, wordIndex: wordIndex)
                }
                }
                .frame(width: width, height: rendered.height)
                // `scale` < 1 only for a render fitted to a taller band (see `renderedPageBody`): the
                // text view keeps its own layout box and is drawn smaller, and the layout takes the
                // scaled box so the page's centering and padding see the size that is on screen.
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: width * scale, height: rendered.height * scale, alignment: .topLeading)
                .padding(.horizontal, Self.textPadding)
                .padding(.vertical, Self.verticalPadding)
                // Fill the visible region so a page that fits sits centered in what the reader can SEE (balanced
                // top/bottom spacing); a page that overflows stays its natural height and scrolls.
                // A print-matched page sits at the TOP instead: it is sized by its widest printed line, so
                // on a phone it runs well short of the screen, and the printed page it mirrors leaves that
                // room below its last line, not above its first.
                //
                // A print-matched page is CENTERED once the spread has taken what it can and a real
                // band is still left over (`printMatchedCentres`). Pinned to the top, all of that
                // surplus fell below the last line, and a FOLDED page - which hands back the whole
                // controls row - showed it as a hole under the text while the top sat tight against
                // the pill (Abu, 2026-10-07: "so much extra space... make it the same top and
                // bottom"). Centering splits it, so the page reads the same way folded or not. A page
                // that only just fits keeps the top pin, where the print's own look is right.
                .frame(maxWidth: .infinity, minHeight: visibleHeight,
                       alignment: rendered.printMatched && !Self.printMatchedCentres(rendered: rendered,
                                                                                     visibleHeight: visibleHeight)
                           ? .top : .center)
                // No nudge, folded or not: plain centering is what evens the air above the first line
                // and below the last (user rule both times: make the two gaps look the same; fit-only,
                // a scrolling page has no centering to bias).
                //
                // A folded page rode up 4 pt until 2026-12-12. That dated from when the fold took the
                // top strip as well (2026-10-07): the band's top edge then hid 7 to 8 pt of
                // navigation-bar dead space under the title pill while its bottom edge was real chrome,
                // and the nudge split the difference. Since 2026-11-30 the strip stays through the
                // fold, so a folded band starts 3 pt under the strip exactly as an unfolded one does,
                // and the nudge only pushed a page that fills its band PAST the band's top, where the
                // clip below sheared the top of the first line's box and every mark over it (Abu,
                // 2026-12-12: "top left got cut off I thought we fixed that": the pause sign over
                // the first line of page 6, a 638 pt page in a 642.7 pt band, its top 1.65 pt above
                // the band; 3 pt of air above the first ink against 9.7 pt under the last).
                // The 2 pt of `verticalPadding` is the first line's room for its marks: they rise
                // about 0.03 of the font size past the squeezed line box (1.7 pt at 60 pt, see
                // `ArabicInkBleedHost.verticalBleed`), so do not bring a negative offset back here.
                // A render taller than a settled band, kept at its size while its refit lands
                // (`renderedPageBody`): pinned to the band's top and clipped at its bottom. Modifiers,
                // not a branch, so the text view keeps its identity when the refit replaces it.
                .frame(height: clipsToBand ? visibleHeight : nil, alignment: .top)
                .clipped()
    }

    /// Whether a print-matched page has enough band left over to be worth centering rather than pinned
    /// to the top. The spread (`fitMetrics`) already pours what it can into the line gaps up to the print
    /// pitch; what survives that is surplus the width-bound font can never take. Below the threshold the
    /// page keeps the print's own look, room left under the last line; above it the leftover is a visible
    /// band, and splitting it top and bottom is what makes a folded page match an unfolded one.
    ///
    /// 24pt: under a full line's worth of slack reads as the print's natural bottom margin, so only a gap
    /// bigger than that gets split.
    fileprivate static func printMatchedCentres(rendered: MushafRenderedPage, visibleHeight: CGFloat) -> Bool {
        visibleHeight - (rendered.height + verticalPadding * 2) > 24
    }

    /// The spine: a hairline that fades out at both ends, drawn down the inner edge of the leaf.
    private var spineRule: some View {
        LinearGradient(
            colors: [
                settings.accentColor.color.opacity(0),
                settings.accentColor.color.opacity(0.55),
                settings.accentColor.color.opacity(0),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(width: 2)
        .padding(.vertical, 24)
        .allowsHitTesting(false)
        .accessibilityLabel(spineIsLeading ? "Right-hand page" : "Left-hand page")
    }
}

// MARK: - Page mode: tappable text rendering + per-ayah actions

/// A single ayah's character range within the composed page text, so a tap can be mapped back to an ayah.
/// `ayahID == 0` is the surah HEADING (name/basmala) rather than an ayah - tapping it opens the surah info
/// sheet instead of marking an ayah. `ayahID == surahNameID` is the NAME subrange inside a heading (no
/// bismillah), recorded after its heading range so hit-testing never resolves to it - it exists only so
/// playback can tint the playing surah's name.
struct MushafAyahRange {
    /// Sentinel `ayahID` for a heading's name-only subrange.
    static let surahNameID = -1
    /// Sentinel `ayahID` for an ayah's number-ornament subrange (kept accent while a search flattens
    /// the rest of the page to the label color).
    static let ayahMarkerID = -2

    let range: NSRange
    let surahID: Int
    let ayahID: Int

    var isHeading: Bool { ayahID == 0 }
}

/// Everything the composer reads, captured on the main actor in one place. The composer used to read
/// `Settings.shared` live from inside every pass, which pinned all ~12 fit/measure passes per page to the
/// main thread; with the snapshot they are pure functions of their inputs, so the prewarm can run them on
/// a background queue. Only the tajweed-colored final pass still requires the main thread (TajweedStore).
/// Where one riwayah's printed mushaf (the Islamweb volume the app's PDF page mode shows) breaks
/// its lines, in the composer's own token model: for an ayah, the token offsets at which a printed
/// line STARTS (an offset equal to the ayah's word count is the ayah-number ornament itself), each
/// with whether that printed line fills the measure. Built by
/// `Quran-Tajweed-Engine/sources/Qiraat/_staging-riwayat/pipeline/printlines_build.py` off the same
/// PDFs, keyed on the app's ayah ids, and shipped as `Lines<Riwayah>` members of `lines.solidpack`.
/// Immutable after init, so it can ride inside the compose config across the fit queues.
final class MushafPrintLineTable: @unchecked Sendable {
    struct Start {
        let offset: Int
        /// The printed line fills the measure (justify it); false = the print's short closing line.
        let full: Bool
    }

    private let table: [Int: [Start]]
    let lineCount: Int

    init?(json: Data) {
        guard let raw = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              let surahs = raw["s"] as? [String: [String: [Int]]] else { return nil }
        var out: [Int: [Start]] = [:]
        var count = 0
        for (surahKey, ayahs) in surahs {
            guard let surah = Int(surahKey) else { continue }
            for (ayahKey, packed) in ayahs {
                guard let ayah = Int(ayahKey), !packed.isEmpty else { continue }
                let starts = packed.map { Start(offset: $0 >> 1, full: $0 & 1 == 1) }
                    .sorted { $0.offset < $1.offset }
                out[surah * 1000 + ayah] = starts
                count += starts.count
            }
        }
        guard !out.isEmpty else { return nil }
        table = out
        lineCount = count
    }

    /// The printed line starts inside this ayah, by token offset - nil when no line opens in it.
    func starts(surah: Int, ayah: Int) -> [Start]? {
        table[surah * 1000 + ayah]
    }
}

/// The printed-line tables, one per riwayah, loaded once and kept (a table is a few thousand ints).
enum MushafPrintLines {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var loaded: [String: MushafPrintLineTable] = [:]
    nonisolated(unsafe) private static var missing: Set<String> = []

    /// `Lines<Riwayah>` - the same suffixes the tajweed packs use, plus Hafs.
    static func fileName(for tag: String?) -> String? {
        guard let tag, !Settings.Riwayah.canonicalTag(tag).isEmpty else { return "LinesHafs" }
        return QiraahTajweedStore.fileName(for: tag)?.replacingOccurrences(of: "Tajweed", with: "Lines")
    }

    /// Memory-warning purge (AppLifecycle); a table re-parses in ~20 ms off the prewarm queue.
    static func purge() {
        lock.lock(); defer { lock.unlock() }
        loaded.removeAll()
    }

    static func table(for tag: String?) -> MushafPrintLineTable? {
        guard let name = fileName(for: tag) else { return nil }
        lock.lock()
        if let hit = loaded[name] { lock.unlock(); return hit }
        if missing.contains(name) { lock.unlock(); return nil }
        lock.unlock()
        let parsed = SolidPack.json(named: name, inPack: "lines").flatMap { MushafPrintLineTable(json: $0) }
        lock.lock(); defer { lock.unlock() }
        if let parsed {
            // A table is ~0.5 MB parsed; cycling through the riwayat must not pile up twenty of
            // them. Keep the newest few - a re-parse is ~20 ms off the prewarm queue.
            if loaded.count >= 3 { loaded.removeAll() }
            loaded[name] = parsed
        } else {
            missing.insert(name)
        }
        return parsed
    }
}

extension NSAttributedString.Key {
    /// Marks a composed line the print leaves SHORT (its closing lines): `spaceJustified` skips it.
    static let mushafNaturalLine = NSAttributedString.Key("MushafNaturalLine")
}

struct MushafComposeConfig {
    let pageLanguage: MushafPageLanguage
    /// The text of a `.translation` page, which way it runs, and which text it is (for the fit's key).
    var translation: QuranTranslationText? = nil
    var translationIsRightToLeft = false
    var translationStamp = ""
    let removeArabicDots: Bool
    /// English Ayah Numbers: "﴿22﴾" closes each ayah instead of the ringed "٢٢" (`AyahNumberGlue.number`).
    /// Captured here so the off-main fit passes never read Settings.
    var westernAyahNumbers = false
    let quranUsesSystemArabicFont: Bool
    let arabicFontName: String
    /// nil means Hafs. Threaded into `displayArabicText(qiraahOverride:)` so the compose never falls back
    /// to reading Settings off-main.
    let displayQiraah: String?
    /// The hamzat al-wasl notation, resolved for `displayQiraah` on main (`Settings.waslSign(for:)`),
    /// threaded the same way.
    let waslSign: Settings.WaslSignStyle
    let cleanArabicText: Bool
    let beginnerMode: Bool
    /// Individual ayahs pinning their own display choices (the per-ayah "Apply Settings" menu, or the
    /// multi-select bulk menu) over the global toggles above. Captured here with the rest of the snapshot
    /// so the off-main fit passes never reach back to the main actor for it; `choices(surahID:ayahID:)`
    /// resolves one ayah.
    let ayahOverrides: [HighlightedAyahRef: AyahDisplayOverride]
    /// The global tajweed toggle. An ayah may pin its own - see `choices(surahID:ayahID:)`.
    let showTajweed: Bool
    /// Whether tajweed CAN paint on this page at all: Hafs, Arabic text shown, an Arabic page. English
    /// pages never paint tajweed.
    let tajweedAvailable: Bool
    /// Non-nil = this non-Hafs riwayah's print-derived colors are available (pack bundled, Arabic page);
    /// each ayah's tajweed toggle decides whether they paint.
    let riwayahTajweedTag: String?
    /// Non-nil = this non-Hafs riwayah's pack is bundled, so khilaf-NUMBERED ayahs (its counting
    /// merges/splits vs Hafs) tint their number medallion magenta the way the print rings them.
    /// Independent of the tajweed toggle: numbering khilaf is a fact of the riwayah, not a color rule.
    let khilafMarkerTag: String?
    /// Rule keys the reader has hidden in the riwayah legend.
    let riwayahHiddenRules: Set<String>
    /// "Highlight Allah" - the composed page paints the divine name red, exactly like the list rows
    /// (English pages included: the list highlights "Allah" in translations too).
    let highlightAllahNames: Bool
    let fontSize: CGFloat
    let fitPage: Bool
    /// DISABLED - always nil. Non-nil would break the page's lines where this riwayah's printed
    /// mushaf does, and size the page so its widest printed line fits the measure. That is what a
    /// print-matched page cost: sized off the print's widest line, it ran well short of a phone
    /// screen (half the height on most pages), and the lines the print leaves short were set
    /// natural, so the closing ayahs dangled instead of justifying to the measure.
    ///
    /// Matching the print means matching WHICH AYAHS open and close each page - nothing else. The
    /// paginator already does exactly that: every one of the twenty prints is a standard 604-page
    /// Madani mushaf, and `hafsPageTable` maps each riwayah onto those same page boundaries through
    /// `QiraahComparison`. The print's line breaks, its measure, and its type size are the print's
    /// own business and are not reproduced. The table machinery below is left in place, inert.
    let printLines: MushafPrintLineTable?
    let accent: UIColor

    @MainActor
    static func current() -> MushafComposeConfig {
        let s = Settings.shared
        let language = s.resolvedMushafPageLanguage
        // Read once: it resolves the tag and asks the tajweed store whether a pack exists.
        let packTag = s.riwayahTajweedPackTag
        let riwayahTajweedTag: String? = (s.showArabicText && language == .arabic) ? packTag : nil
        let other = language == .translation ? s.otherTranslation : nil
        return MushafComposeConfig(
            pageLanguage: language,
            translation: other?.text,
            translationIsRightToLeft: other?.info.isRightToLeft ?? false,
            translationStamp: other == nil ? "" : s.quranTranslationStamp,
            removeArabicDots: s.removeArabicDots,
            westernAyahNumbers: s.westernAyahNumbers,
            quranUsesSystemArabicFont: s.quranUsesSystemArabicFont,
            arabicFontName: s.quranArabicFontName(for: s.displayQiraahForArabic),
            displayQiraah: s.displayQiraahForArabic,
            waslSign: s.waslSign(for: s.displayQiraahForArabic),
            cleanArabicText: s.cleanArabicText,
            beginnerMode: s.beginnerMode,
            ayahOverrides: AyahDisplayOverrides.shared.overrides,
            showTajweed: s.showTajweedColors,
            tajweedAvailable: s.showArabicText && s.isHafsDisplay && language == .arabic,
            riwayahTajweedTag: riwayahTajweedTag,
            khilafMarkerTag: packTag,
            riwayahHiddenRules: s.riwayahTajweedHiddenRuleSet,
            highlightAllahNames: s.highlightAllahNames,
            fontSize: CGFloat(s.fontArabicSize),
            fitPage: s.mushafFitPage,
            printLines: nil,
            accent: UIColor(s.accentColor.color)
        )
    }

    /// What one ayah composes with: its pins over the global toggles. Pure over the snapshot, so the
    /// off-main fit lanes resolve it too.
    struct AyahChoices {
        let beginner: Bool
        let clean: Bool
        let dots: Bool
        /// Paint the Hafs tajweed colors (available AND on for this ayah).
        let tajweed: Bool
        /// Paint this riwayah's print-derived colors (available AND on for this ayah).
        let riwayahTag: String?
        let highlightAllah: Bool
    }

    func choices(surahID: Int, ayahID: Int) -> AyahChoices {
        let pin = ayahOverrides[HighlightedAyahRef(surahID: surahID, ayahID: ayahID)] ?? .none
        let clean = pin.hideTashkeel ?? cleanArabicText
        let tajweedOn = pin.tajweed ?? showTajweed
        return AyahChoices(
            beginner: pin.beginner ?? beginnerMode,
            clean: clean,
            // Independent of the tashkeel (2026-09-11 settings, applied here 2026-09-28): the page
            // measured dotted while the tajweed compose read the global flag, and the two lengths
            // differed (Quality Guide C1, A2).
            dots: pin.hideDots ?? removeArabicDots,
            tajweed: tajweedAvailable && tajweedOn,
            riwayahTag: tajweedOn ? riwayahTajweedTag : nil,
            highlightAllah: pin.highlightAllah ?? highlightAllahNames
        )
    }
}

/// The page reader footer's small progress ring (Full Mode's meters, `meter`, and Simple Mode's two
/// pills, `pageInfoPill`): a track with the fill over it, from the top and counterclockwise, the way a mushaf runs (`TrackedBar` fills
/// its bars right to left here for the same reason).
private struct MushafMeterRing: View {
    let fraction: CGFloat
    let color: Color
    let size: CGFloat
    let lineWidth: CGFloat

    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        ZStack {
            Circle()
                .stroke(color.opacity(0.22), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .ringFromTop()
                .scaleEffect(x: -1, y: 1)
        }
        .padding(lineWidth / 2)
        .frame(width: size, height: size)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Builds the whole mushaf page as one `NSAttributedString` - honouring clean text, beginner letter-spacing,
/// the chosen Arabic font (including the Basic/system font), and tajweed colours - and measures it so the page
/// can be shrunk to fit. Rendering through UIKit (rather than a merged SwiftUI `Text`) is what lets individual
/// ayahs be tapped, and lets the fit be measured against exactly what is drawn.
///
/// With an English `pageLanguage`, the page's body is the transliteration / Clear Quran / Saheeh text instead
/// of the Arabic - same canonical page boundaries, same fit-to-page, ayah markers kept - set left-to-right in
/// the system face.
struct MushafPageComposer {
    let page: MushafPage
    let config: MushafComposeConfig
    /// Each short section's word widths and the settings already settled for it, shared by every pass
    /// this composer runs (see `segmentSettings`).
    let sectionScratch = SectionScratch()

    private var isEnglish: Bool { config.pageLanguage.isEnglish }
    /// A prose page in a language that runs from right to left (Urdu, Persian).
    private var proseIsRightToLeft: Bool { isEnglish && config.translationIsRightToLeft }

    /// Dots-removed text renders in the chosen Quranic face: the bundled ttfs carry real dotless
    /// skeleton glyphs (ٮ ٯ ڡ ں with full joining forms - added by `Scripts/patch_dotless_glyphs.py`),
    /// so the old forced system-face fallback is gone everywhere (`AyahRow`/`SurahHeaders` match).
    private var usesSystemFont: Bool { isEnglish || config.quranUsesSystemArabicFont }
    private var arabicFontName: String { config.arabicFontName }

    private func arabicFont(_ size: CGFloat) -> UIFont {
        usesSystemFont ? .roundedSystemFont(ofSize: size)
                       : (QuranFontCache.font(name: arabicFontName, size: size) ?? .roundedSystemFont(ofSize: size))
    }

    /// Always the Uthmani face, even when the reader picked "Basic": that font is what draws the ayah number as the
    /// circled-flower ornament, so the system fallback would print bare digits mid-page.
    private func markerFont(_ size: CGFloat) -> UIFont {
        QuranFontCache.font(name: Settings.hafsUthmaniFontName, size: size) ?? .roundedSystemFont(ofSize: size)
    }

    /// Mushaf pages 1 and 2 (al-Fatihah, and the opening of al-Baqarah). They used to be set fully centered
    /// (short framed pages); now their body justifies like every other page - each line flush to both
    /// margins EXCEPT the paragraph's last (user rule) - and only the English/system-font renders (which
    /// can't justify, see `paragraph`) keep the centered setting.
    private var isOpeningSpread: Bool { page.page <= 2 }

    /// Whether this page's body can be space-justified at all: only the Arabic set in a real Quranic face.
    private var isJustifiable: Bool { !isEnglish && !usesSystemFont }

    /// Whether this page is set on the print's line breaks: a table is bundled and Fit Page is on, the
    /// page is justifiable Arabic, and no beginner letter-spacing is in play (that multiplies the
    /// tokens, so the print's word offsets no longer mean anything on it).
    var usesPrintLines: Bool {
        guard let table = config.printLines, isJustifiable,
              !page.ayahRefs.contains(where: { config.choices(surahID: $0.surahID, ayahID: $0.ayahID).beginner })
        else { return false }
        // A page the table knows nothing about (a damaged pack; every page of every riwayah has
        // entries today) would compose as unbreakable "lines" and drive the fit to its floor:
        // such a page takes the ordinary fit instead.
        return page.segments.contains { segment in
            segment.ayahs.contains { table.starts(surah: segment.surah.id, ayah: $0.id) != nil }
        }
    }

    /// Justified everywhere (the opening spread exempts only its LAST line - see `spaceJustified`), so every
    /// line reaches BOTH margins - that's what makes a trailing-aligned page look set rather than ragged.
    ///
    /// NOT justified when the text is in the system face. Justifying Arabic works by elongating the glyphs
    /// (kashida), and only the Quranic faces carry the elongation forms; with the system face the layout engine
    /// has nothing to stretch, so it dumps ALL the slack into the word gaps instead - which is the "weird spaces
    /// between words" in Basic/no-dots mode. Trailing-aligned with natural spacing is the honest rendering there.
    /// Those renders also keep the opening spread centered, its old framed look.
    /// Base leading between the page's lines. With Fit Page on, the Arabic page is measured TIGHT: zero
    /// added spacing, the Quranic faces' own line box (~1.76x the point size, carrying all the air stacked
    /// marks need) is the only leading, so the size search converts what the old scaled-12pt gap reserved
    /// on every line into font instead (user rule: MAXIMIZE the font first). Whatever height the maximized
    /// size leaves over comes back as `extraLineSpacing` (see `fitMetrics`): spacing is paid out of the
    /// LEFTOVER, never out of the font. English prose and fit-off pages keep the classic scaled rule.
    func baseLineSpacing(for size: CGFloat) -> CGFloat {
        config.fitPage && !isEnglish
            ? 0
            : MushafPageFitter.lineSpacing(for: size, baseSize: config.fontSize)
    }

    /// How much of the body face's natural line box the fitted Arabic page keeps. The KFGQPC faces
    /// reserve ~1.76x the point size per line, sized for the rare full-height mark stack over a deep
    /// descender - and at natural leading that reservation is the single biggest thing still capping
    /// the font (maximize-font user rule: every line's saving compounds across ~15 lines). At 0.90,
    /// baselines sit 1.58x the point size apart - the pitch a printed mushaf runs - and the overflow
    /// splits evenly above and below (`bodyBaselineOffset`), where the neighbouring lines' own air
    /// absorbs it. The first and last lines have no neighbour there, and a text view never draws past
    /// its own bounds, so the page's text view hangs past its box above and below
    /// (`ArabicInkBleedHost.verticalBleed`); without that the ۖ over a first line's word lost its top.
    /// Only the fitted Quranic-face page: English prose and the system face have no air to give, and
    /// fit-off pages keep their classic setting.
    private var lineBoxScale: CGFloat {
        config.fitPage && !isEnglish && !usesSystemFont ? 0.90 : 1
    }

    /// The pinned height of one body line under `lineBoxScale`.
    func lineBox(for size: CGFloat) -> CGFloat {
        let body = usesSystemFont ? UIFont.roundedSystemFont(ofSize: size) : arabicFont(size)
        return body.lineHeight * lineBoxScale
    }

    private func paragraph(_ size: CGFloat, extraLineSpacing: CGFloat = 0, centered: Bool? = nil) -> NSParagraphStyle {
        let p = NSMutableParagraphStyle()
        if centered ?? (isOpeningSpread && !isJustifiable) {
            p.alignment = .center
        } else {
            // English pages are set natural (left-aligned): justified Latin text without hyphenation
            // opens rivers of whitespace, the very artifact the Arabic justification below avoids.
            //
            // Arabic pages are set RIGHT-aligned here and justified afterwards by `spaceJustified`, NOT with
            // `.justified`: TextKit justifies Arabic by inserting kashida elongations, and when one lands in
            // a line's final letter, that letter's tashkeel slides off the letter body onto the end of the
            // stretched tail. Widening the word gaps ourselves reaches both margins with the marks intact.
            p.alignment = usesSystemFont ? .natural : .right
        }
        p.baseWritingDirection = isEnglish && !proseIsRightToLeft ? .leftToRight : .rightToLeft
        p.lineSpacing = baseLineSpacing(for: size) + extraLineSpacing
        // Pin every line box to the BODY font's height. The inline ayah ornaments come from the Uthmani
        // marker face, whose line metrics differ - without the pin, only the lines that happen to carry an
        // ornament grew taller, and the page read as unevenly leaded (worst in English, where the body face
        // is much shorter than the ornament's). Ornament ink taller than the box just draws into the line
        // gap - the leftover spread (or, fit off, the classic lineSpacing) leaves one, and the body face's
        // own line-box air absorbs the rest.
        let box = lineBox(for: size)
        p.minimumLineHeight = box
        p.maximumLineHeight = box
        return p
    }

    /// The English body text for an ayah under the current page language.
    private func englishText(for ayah: Ayah, surah: Surah) -> String {
        switch config.pageLanguage {
        case .translation:     return config.translation?.text(surah: surah.id, ayah: ayah.id) ?? ""
        case .transliteration: return ayah.textTransliteration
        case .clearQuran:      return ayah.textEnglishMustafa
        case .saheeh:          return ayah.textEnglishSaheeh
        // Neither composes English body text: Arabic draws the mushaf itself, and the PDF is a page image
        // that never reaches this composer at all (`SurahView` swaps in the facsimile reader instead).
        case .arabic, .pdf:    return ""
        }
    }

    private func ayahText(_ ayah: Ayah, surah: Surah, size: CGFloat, colored: Bool,
                          extraLineSpacing: CGFloat = 0) -> NSAttributedString {
        let para = paragraph(size, extraLineSpacing: extraLineSpacing)
        // The global toggles, or this one ayah's own pins (the per-ayah "Apply Settings" menu and the
        // multi-select bulk menu) - so a pinned ayah reads exactly as pinned, on the page as in the list.
        let choice = config.choices(surahID: surah.id, ayahID: ayah.id)

        if isEnglish {
            // No tajweed, no beginner letter-spacing - both are Arabic-script concepts.
            let ns = NSMutableAttributedString(
                string: englishText(for: ayah, surah: surah),
                attributes: [
                    .font: UIFont.roundedSystemFont(ofSize: size),
                    .foregroundColor: UIColor.label,
                    .paragraphStyle: para,
                ]
            )
            if colored { paintAllahNames(in: ns, enabled: choice.highlightAllah) }
            return ns
        }

        let clean = choice.clean
        let beginner = choice.beginner
        let qiraahOverride = config.displayQiraah ?? "Hafs"
        let base = ayah.displayArabicText(surahId: surah.id, clean: clean, removeDots: choice.dots,
                                          qiraahOverride: qiraahOverride, waslSign: config.waslSign)
        let display = beginner ? base.beginnerSpaced : base
        let font = arabicFont(size)

        if colored, choice.tajweed,
           let styled = TajweedStore.shared.attributedText(
               surah: surah.id,
               ayah: ayah.id,
               // The RAW text: fully vocalized and dotted. The projection applies this ayah's own clean
               // and dots choices; reading the global Hide Dots here produced a shorter string than
               // the page was measured with, and `finalize` aborted (Quality Guide C1).
               text: ayah.displayArabicText(surahId: surah.id, clean: false, removeDots: false, qiraahOverride: qiraahOverride, waslSign: .print),
               displayText: display,
               cleanDisplayText: clean,
               beginnerSpacing: beginner,
               removeArabicDots: choice.dots,
               waslSign: config.waslSign
           ) {
            // The tajweed colours are already UIColor; overlay the font/paragraph without touching them.
            let ns = NSMutableAttributedString(attributedString: NSAttributedString(styled))
            ns.addAttributes([.font: font, .paragraphStyle: para], range: NSRange(location: 0, length: ns.length))
            paintAllahNames(in: ns, enabled: choice.highlightAllah)
            return ns
        }

        // Non-Hafs riwayat: the print-derived word colors of THAT mushaf. Beginner spacing keeps
        // its colors: the store re-tokenizes the spaced text by the 2+ space original word gaps.
        if colored, let tag = choice.riwayahTag,
           let styled = QiraahTajweedStore.shared.attributedText(
               tag: tag, surah: surah.id, ayah: ayah.id, displayText: display,
               beginnerSpacing: beginner,
               hiddenRules: config.riwayahHiddenRules,
               // "Hide Tashkeel and Signs": the store paints the FULL text and projects the runs
               // onto the stripped page, so the print's coloring survives the strip here too.
               // The full text is the vocalized, DOTTED one: the store strips (and un-dots) it itself.
               fullText: clean
                   ? (beginner
                      ? ayah.displayArabicText(surahId: surah.id, clean: false, removeDots: false, qiraahOverride: qiraahOverride, waslSign: config.waslSign).beginnerSpaced
                      : ayah.displayArabicText(surahId: surah.id, clean: false, removeDots: false, qiraahOverride: qiraahOverride, waslSign: config.waslSign))
                   : nil
           ) {
            let ns = NSMutableAttributedString(attributedString: NSAttributedString(styled))
            ns.addAttributes([.font: font, .paragraphStyle: para], range: NSRange(location: 0, length: ns.length))
            paintAllahNames(in: ns, enabled: choice.highlightAllah)
            return ns
        }

        let ns = NSMutableAttributedString(
            string: display,
            attributes: [.font: font, .foregroundColor: UIColor.label, .paragraphStyle: para]
        )
        if colored { paintAllahNames(in: ns, enabled: choice.highlightAllah) }
        return ns
    }

    /// "Highlight Allah" on the composed page - the list rows' red divine name, page-mode edition.
    /// Painted AFTER the tajweed/riwayah colors, and only on the letters no rule colored, exactly like
    /// the list (`HighlightedSnippet` and `AllahNameInk`): the name's heavy laam keeps its tajweed color.
    /// Arabic goes through the SAME shared scanner the list and word-by-word renderers use - one detector, and it already
    /// stops the red before a trailing stop-sign ornament; English matches "Allah" case-insensitively.
    /// A foreground color never moves a glyph, so the fitted layout is untouched.
    private func paintAllahNames(in ns: NSMutableAttributedString, enabled: Bool) {
        guard enabled else { return }
        let text = ns.string
        if isEnglish {
            var searchStart = text.startIndex
            while searchStart < text.endIndex,
                  let match = text.range(of: "Allah", options: [.caseInsensitive, .diacriticInsensitive],
                                         range: searchStart..<text.endIndex) {
                ns.addAttribute(.foregroundColor, value: UIColor.systemRed, range: NSRange(match, in: text))
                searchStart = match.upperBound
            }
            return
        }
        for range in HighlightedSnippet.arabicAllahRanges(in: text) {
            AllahNameInk.paint(ns, range: NSRange(range, in: text), color: .systemRed)
        }
    }

    /// The header a surah gets where it BEGINS, mid-page: a rule, then ONE line carrying the bracketed name
    /// (number included, inside the brackets) followed by the bismillah ornament, then a closing rule. Always
    /// centered, whatever the rest of the page does.
    ///
    /// The name and the bismillah shared a line's worth of height each before, which is a lot of a page to give
    /// up on a mushaf that already fits its text exactly. Al-Fatihah counts its basmala as ayah 1 and at-Tawbah
    /// has none, so both show the isti'adhah in the ornament's place instead (see `firstAyahIsBasmala`).
    /// How many box-drawing glyphs it takes to span `width` at `ruleSize`. The rule used to be a hardcoded 10
    /// glyphs, so it was a short dash floating in the middle of the column no matter how wide the page was.
    private func ruleString(width: CGFloat, ruleSize: CGFloat) -> String {
        let glyph = "\u{2500}"   // ─
        let glyphWidth = (glyph as NSString)
            .size(withAttributes: [.font: UIFont.systemFont(ofSize: ruleSize, weight: .light)])
            .width
        guard glyphWidth > 0 else { return String(repeating: glyph, count: 10) }
        return String(repeating: glyph, count: max(Int((width / glyphWidth).rounded(.down)), 8))
    }

    private func surahOpeningHeading(_ surah: Surah, size: CGFloat, width: CGFloat,
                                     extraLineSpacing: CGFloat, leadingBreak: Bool,
                                     firstAyahIsBasmala: Bool = false) -> (text: NSAttributedString, nameRange: NSRange) {
        let accent = config.accent
        let heading = NSMutableAttributedString()

        // The heading gets its OWN paragraph style, and deliberately not the page's. The page's carries the
        // fit's `extraLineSpacing` - the leftover height spread between lines - and a heading of three short
        // lines was being handed three helpings of it, which is why the rules ended up marooned so far from the
        // name. Here the spacing is a fixed hair, so the block is as tall as its content and no taller.
        //
        // Direction follows the heading's language: an English heading ("1. Al-Fatihah - The Opener") in an
        // RTL paragraph gets bidi-reordered - the leading "1." migrated to the far end and rendered as
        // "Al-Fatihah - The Opener .1".
        let tight = NSMutableParagraphStyle()
        tight.alignment = .center
        tight.baseWritingDirection = isEnglish ? .leftToRight : .rightToLeft
        tight.lineSpacing = 1

        // Full-column rules frame the heading: one above the name and one below it, so the surah opening
        // reads as a closed block - the bottom rule is also what separates the previous surah's last ayah
        // from this one's name. The fitter measures the same composed string, so the extra line box is
        // budgeted for automatically.
        let ruleSize = max(size * 0.3, 8)
        let rule = ruleString(width: width, ruleSize: ruleSize)
        let ruleAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: ruleSize, weight: .light),
            .foregroundColor: accent.withAlphaComponent(0.4),
            .paragraphStyle: tight,
        ]

        heading.append(NSAttributedString(string: (leadingBreak ? "\n" : "") + rule + "\n",
                                          attributes: ruleAttributes))

        let nameSize = size * 0.8 * Self.headingScale
        let arabicAttributes: [NSAttributedString.Key: Any] = [
            .font: arabicFont(nameSize),
            .foregroundColor: accent,
            .paragraphStyle: tight,
        ]

        // The name run's bounds within the heading (brackets + number + name, but NOT the bismillah) - the
        // composer records it as its own range so playback can tint just the name.
        let nameStart = heading.length

        if isEnglish {
            // English headings: number, transliterated name, and its meaning. No ornate brackets - those are
            // Arabic typography and read as debris around Latin text.
            heading.append(NSAttributedString(
                string: "\(surah.id). \(surah.nameTransliteration) - \(surah.nameEnglish)",
                attributes: [
                    .font: UIFont.systemFont(ofSize: nameSize * 0.62, weight: .semibold),
                    .foregroundColor: accent,
                    .paragraphStyle: tight,
                ]
            ))
        } else {
            // The whole thing sits inside the ornate brackets - number and name together, not just the name.
            heading.append(NSAttributedString(string: "\u{FD3F} ", attributes: arabicAttributes))

            // The Arabic-Indic numeral in the SYSTEM face, not the Quranic one: the Quranic fonts draw their
            // digits as ayah-marker ornaments, which is the wrong thing entirely for a surah number. Light
            // weight: next to the calligraphic name a semibold numeral read far too heavy.
            heading.append(NSAttributedString(string: surah.idArabic, attributes: [
                .font: UIFont.systemFont(ofSize: nameSize * 0.8, weight: .light),
                .foregroundColor: accent,
                .paragraphStyle: tight,
            ]))

            // The gap between the numeral and the name has to be a FIXED-width space, for the same reason as
            // the bismillah gap below: an ordinary space between two Arabic runs collapses to almost nothing,
            // leaving "١٤إبراهيم" reading as one word. A full em quad (\u{2001}) overshot the other way, so
            // this is an en quad - half an em - widened by kerning to land between the two. Tune `nameGap`,
            // not the character. The brackets keep their plain spaces; those already sit clear.
            let nameGap = -nameSize * 0.125        // en quad (0.5 em) + this = 0.375 em of separation
            var gapAttributes = arabicAttributes
            gapAttributes[.kern] = nameGap
            heading.append(NSAttributedString(string: "\u{2000}", attributes: gapAttributes))

            // The name honours Hide Tashkeel / Hide Dots like every other surah-name surface (list rows,
            // toolbar title). Through the config snapshot, not Settings.shared - the composer runs off-main.
            var headingName = surah.nameArabic
            if config.cleanArabicText { headingName = headingName.removingArabicDiacriticsAndSigns }
            if config.removeArabicDots { headingName = headingName.removingArabicDots }
            heading.append(NSAttributedString(string: "\(headingName) \u{FD3E}", attributes: arabicAttributes))
        }

        let nameRange = NSRange(location: nameStart, length: heading.length - nameStart)

        // What follows the name on its line. An ordinary surah gets the basmala ornament. Al-Fatihah whose
        // first NUMBERED ayah IS the basmala (Hafs and most countings - the basmala prints right below as
        // ayah 1), and at-Tawbah (no basmala at all), get the isti'adhah instead - the same headers the
        // list reader shows. A Fatiha text whose first numbered ayah is alhamdu (its basmala unnumbered)
        // gets the basmala, again matching the list rule.
        //
        // On the SAME line as the name. Em quads (not spaces): a run of ordinary spaces between two Arabic
        // runs collapses to almost nothing, which is why the ornament was sitting right up against the name.
        heading.append(NSAttributedString(string: "\u{2001}\u{2001}\u{2001}", attributes: [
            .font: arabicFont(nameSize),
            .foregroundColor: accent,
            .paragraphStyle: tight,
        ]))
        let showsTaawwudh = surah.id == 9 || (surah.id == 1 && firstAyahIsBasmala)
        let ornament: (text: String, font: UIFont)
        if showsTaawwudh {
            // The phrase in the reader's own Arabic face (user rule: "just say audhubillahi mina... in
            // the arabic font"). Its spaces are NO-BREAK, so it can never split mid-phrase: when the
            // name's line can't hold it, it drops WHOLE onto the next centered line (the break happens
            // at the breakable em quads above) instead of leaving ٱلرَّجِيمِ orphaned below.
            ornament = (Self.taawwudhText.replacingOccurrences(of: " ", with: "\u{00A0}"),
                        arabicFont(nameSize * 0.85))
        } else {
            let bismillahFont = QuranFontCache.font(name: QuranGlyphFont.commonName, size: nameSize)
            ornament = (bismillahFont != nil ? QuranGlyphFont.bismillahOrnament : Self.basmalaText,
                        bismillahFont ?? arabicFont(nameSize * 0.85))
        }
        heading.append(NSAttributedString(string: ornament.text, attributes: [
            .font: ornament.font,
            .foregroundColor: accent,
            .paragraphStyle: tight,
        ]))

        // The closing rule under the heading line.
        heading.append(NSAttributedString(string: "\n" + rule + "\n", attributes: ruleAttributes))
        return (heading, nameRange)
    }

    /// Fallback only - used if `QuranCommon` isn't installed and the ornament can't be drawn.
    private static var basmalaText: String {
        // From the Quran the app ships, never a copy here.
        Ayah.openingBasmalah
    }

    /// The isti'adhah, shown in place of the basmala for al-Fatihah and at-Tawbah (the same text the list
    /// reader's header row shows).
    private static let taawwudhText = "أَعُوذُ بِٱللَّهِ مِنَ ٱلشَّيۡطَانِ ٱلرَّجِيمِ"

    /// What ties an ayah's number ornament to the ayah's last word, so a line can never OPEN with the
    /// number (Abu, 2026-11-30: "Never let an ayah number be the first thing on the next line. Either
    /// put the whole ayah on one line or push the last word on the next line too but try ur best to
    /// always squeeze it to one line"): a space followed by a word joiner (`AyahNumberGlue.tracked`).
    /// TextKit will not break in front of the joiner, and the space stays an ordinary space, so every
    /// pass that stretches or tightens the gaps treats it like any other (a no-break space would not
    /// do: TextKit ignores tracking on it). The joiner has no width and belongs to the number's own
    /// token, which carries no letter, so the word counts and tap indices are what they were.
    ///
    /// The glue alone is the fallback half of the rule: the last word goes down with its number. The
    /// preferred half is `balanceParagraph`'s: it tightens the line above, within `squeezeFloor`, so
    /// the pair stays on it.
    static let ayahMarkerGlueString = AyahNumberGlue.tracked

    /// The least a word gap keeps of its font's own space when a line is tightened to hold an ayah's
    /// number (`balanceParagraph`). Any page-wide loosening sitting on the gap can go entirely.
    static let squeezeFloor = AyahNumberGlue.squeezeFloor

    /// The composed page text plus each ayah's character range for hit-testing.
    /// `width` is the column width, needed only so a surah heading's rule can span the full page. It is
    /// optional because the measurement passes don't have a meaningful one yet and don't care.
    ///
    /// `planWidth` is the measure the page's short sections are set against (`segmentSettings`): the
    /// measurement passes hand it over on its own, because a section set smaller or larger changes the
    /// page's height and every pass has to see the same page. It defaults to `width`.
    func attributed(size: CGFloat, colored: Bool = true, extraLineSpacing: CGFloat = 0,
                    width: CGFloat = 0, spaceTracking: CGFloat = 0,
                    justified: Bool = true,
                    planWidth: CGFloat? = nil) -> (text: NSAttributedString, ranges: [MushafAyahRange]) {
        let result = NSMutableAttributedString()
        var ranges: [MushafAyahRange] = []
        let accent = config.accent
        let para = paragraph(size, extraLineSpacing: extraLineSpacing)
        // How each section is set: all but a short, sparse one at the page's own size.
        let settings = segmentSettings(size: size, width: planWidth ?? width)
        // The sections whose closing line is centered instead of stretched (`centerClosingLine`).
        var centeredSegments: [NSRange] = []
        // Each segment's full ayah-text range (headings excluded), for the balance pass: it re-breaks
        // the segment so every line - the closing one included - holds its fair share of words before
        // `spaceJustified` stretches them all to the margins.
        var fillableSegments: [NSRange] = []
        // Set on the print's breaks (see `applyPrintBreaks`): the balance pass then stands down.
        var printApplied = false

        for (i, segment) in page.segments.enumerated() {
            // A surah OPENING on this page gets the printed treatment: a full-width rule, the name line, and
            // the basmala. A surah merely *continuing* onto the page after another one ends gets just its name -
            // and the page's own opening surah is titled by the pinned header, so it gets nothing.
            if segment.ayahs.first?.id == 1 {
                let headingStart = result.length
                // Fatiha only: whether its first NUMBERED ayah is the basmala (Hafs) or alhamdu (countings
                // that leave the basmala unnumbered) decides isti'adhah vs basmala in the heading - the
                // same check the list reader makes. Raw text + sign-strip rather than `textCleanArabic`,
                // which folds dots away under "Hide Arabic Dots" and would break the بسم prefix match.
                let firstAyahIsBasmala = segment.surah.id == 1 && (segment.ayahs.first?
                    .textArabic(for: config.displayQiraah, surahID: segment.surah.id)
                    .removingArabicDiacriticsAndSigns
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .hasPrefix("بسم") ?? false)
                let heading = surahOpeningHeading(segment.surah, size: size, width: width,
                                                  extraLineSpacing: extraLineSpacing, leadingBreak: i > 0,
                                                  firstAyahIsBasmala: firstAyahIsBasmala)
                result.append(heading.text)
                // The heading (rule + name + basmala) is tappable: `ayahID: 0` marks it as a heading range so a
                // tap opens the surah info sheet instead of trying to mark an ayah.
                ranges.append(MushafAyahRange(
                    range: NSRange(location: headingStart, length: result.length - headingStart),
                    surahID: segment.surah.id,
                    ayahID: 0
                ))
                // The NAME subrange, recorded AFTER the heading range (hit-testing takes the first hit, so
                // taps keep resolving to the heading) - it lets playback tint the name and only the name.
                if heading.nameRange.length > 0 {
                    ranges.append(MushafAyahRange(
                        range: NSRange(location: headingStart + heading.nameRange.location,
                                       length: heading.nameRange.length),
                        surahID: segment.surah.id,
                        ayahID: MushafAyahRange.surahNameID
                    ))
                }
            } else if i > 0 {
                // The Arabic interface names the continuing surah in Arabic on the Arabic page, cleaned
                // through the config snapshot like the opening heading (the composer runs off-main).
                var continuingName = segment.surah.nameTransliteration
                if !isEnglish && AppLanguage.isArabicScript {
                    continuingName = segment.surah.nameArabic
                    if config.cleanArabicText { continuingName = continuingName.removingArabicDiacriticsAndSigns }
                    if config.removeArabicDots { continuingName = continuingName.removingArabicDots }
                }
                let name = isEnglish
                    ? "\n\(segment.surah.id). \(segment.surah.nameTransliteration)\n"
                    : "\n﴿ \(continuingName) ﴾\n"
                let headingStart = result.length
                result.append(NSAttributedString(string: name, attributes: [
                    .font: UIFont.systemFont(ofSize: max(size * 0.5, 12), weight: .semibold),
                    .foregroundColor: accent,
                    .paragraphStyle: paragraph(size, extraLineSpacing: extraLineSpacing, centered: true)
                ]))
                ranges.append(MushafAyahRange(
                    range: NSRange(location: headingStart, length: result.length - headingStart),
                    surahID: segment.surah.id,
                    ayahID: 0
                ))
                // The continuing name is all name - same playback tint hook as the opening heading.
                ranges.append(MushafAyahRange(
                    range: NSRange(location: headingStart, length: result.length - headingStart),
                    surahID: segment.surah.id,
                    ayahID: MushafAyahRange.surahNameID
                ))
            }

            let segmentTextStart = result.length
            // The print's line breaks inside this segment, as (character to turn into a line
            // separator, whether the line it opens fills the measure) - see `applyPrintBreaks`.
            var printBreaks: [(position: Int, full: Bool)] = []
            // The segment's first line: full/short per the print when its first ayah opens a printed
            // line. Otherwise (resolved below) a surah's opening line counts as complete - its heading
            // precedes it, so the line is whole even where the table lacks the entry (at-Tawbah's
            // vector-art banner in six prints) - but a page that opens MID-surah on an ayah the print
            // set mid-line (the ~30 pages a riwayah where the two page tables differ by one ayah)
            // opens with the TAIL of a printed line, which is set natural: stretching its three words
            // across the measure was the page-121 first-line bug.
            var firstLineFull: Bool? = nil
            let printTable = usesPrintLines ? config.printLines : nil

            let setting = settings[i]
            let bodySize = size * setting.scale
            let bodyPara = setting.scale == 1 ? para : paragraph(bodySize, extraLineSpacing: extraLineSpacing)
            for ayah in segment.ayahs {
                let start = result.length
                result.append(ayahText(ayah, surah: segment.surah, size: bodySize, colored: colored,
                                       extraLineSpacing: extraLineSpacing))
                let markerStart = result.length
                if let printTable, let starts = printTable.starts(surah: segment.surah.id, ayah: ayah.id) {
                    let tokenStarts = Self.tokenStarts(
                        in: result.attributedSubstring(from: NSRange(location: start, length: markerStart - start)).string as NSString)
                    for entry in starts {
                        if entry.offset == 0 {
                            // The ayah opens a printed line: break on the previous ornament's trailing
                            // space; the segment's first ayah opens its line anyway.
                            if start == segmentTextStart { firstLineFull = entry.full }
                            else { printBreaks.append((start - 1, entry.full)) }
                        } else if entry.offset < tokenStarts.count {
                            printBreaks.append((start + tokenStarts[entry.offset] - 1, entry.full))
                        }
                        // (An offset equal to the token count is a printed line that OPENS with the
                        // ayah's number. No such break is taken: the number stays with its word.)
                    }
                }
                // The prints ring an ayah's number medallion in magenta when its NUMBERING differs
                // from Hafs (a merge/split point of this riwayah's counting) - mirror that on the
                // composed page. Number khilaf is a fact of the riwayah's text, not a tajweed color,
                // so it shows whenever a non-Hafs riwayah with a pack is displayed (same philosophy
                // as the always-on word diff tint), independent of the tajweed toggle. Colors never
                // move a glyph, so the plain and colored composes still lay out identically.
                let markerColor: UIColor
                if let tag = config.khilafMarkerTag,
                   QiraahTajweedStore.shared.isKhilafNumbered(tag: tag, surah: segment.surah.id, ayah: ayah.id) {
                    markerColor = QiraahTajweedStore.khilafNumberColor
                } else {
                    markerColor = accent
                }
                // The number is GLUED to the ayah's last word (`ayahMarkerGlueString`): no line can
                // open with it.
                result.append(markerText(for: ayah, size: bodySize, color: markerColor, paragraph: bodyPara))
                ranges.append(MushafAyahRange(
                    range: NSRange(location: start, length: result.length - start),
                    surahID: segment.surah.id,
                    ayahID: ayah.id
                ))
                // The ayah-number ornament's own range, recorded AFTER the ayah range (so a tap still
                // resolves to the ayah) - it lets the search flatten keep the number accent-colored, the
                // way the list rows always show it, instead of graying it out with the rest of the ayah.
                ranges.append(MushafAyahRange(
                    range: NSRange(location: markerStart, length: result.length - markerStart),
                    surahID: segment.surah.id,
                    ayahID: MushafAyahRange.ayahMarkerID
                ))
            }

            if let printTable {
                // The segment's closing line is only a COMPLETE printed line when the surah ends in
                // it or the print also breaks right after this segment's last ayah; otherwise the
                // page cut a printed line short (the app's page boundary sits a line off the print's
                // on ~30 pages), and a truncated line is set natural rather than stretched across
                // the measure.
                var closingComplete = segment.endsSurah
                if !closingComplete, let last = segment.ayahs.last {
                    closingComplete = printTable.starts(surah: segment.surah.id, ayah: last.id + 1)?
                        .contains { $0.offset == 0 } ?? false
                }
                Self.applyPrintBreaks(to: result, breaks: printBreaks,
                                      segment: NSRange(location: segmentTextStart, length: result.length - segmentTextStart),
                                      firstLineFull: firstLineFull ?? (i > 0 || segment.ayahs.first?.id == 1),
                                      closingComplete: closingComplete)
                printApplied = true
            }
            let segmentRange = NSRange(location: segmentTextStart, length: result.length - segmentTextStart)
            fillableSegments.append(segmentRange)
            if segmentRange.length > 0 {
                // An inert mark: the text view sets these lines' baseline by it.
                if setting.scale != 1 {
                    result.addAttribute(.mushafLineScale, value: setting.scale, range: segmentRange)
                }
                if setting.centersClosingLine { centeredSegments.append(segmentRange) }
            }
        }

        // The opening spread's LAST page line is set CENTERED - the classic framed look of the mushaf's
        // first two pages (user rule: "first two pages make the last line centered always"). Done in BOTH
        // compose paths (the justified plain compose and the `justified: false` colored one) with a swap
        // that never changes the character count, so the transplant below and the ayah hit-test ranges
        // stay index-aligned by construction.
        var centeredClosingLine = false
        if isOpeningSpread, isJustifiable, width > 0 {
            centeredClosingLine = Self.centerLastLine(of: result, width: width)
        }

        // Justify the final compose in three passes: the page-wide loosening (`spaceTracking`, which DOES
        // move line breaks - it was fitted against the same budget, see `balancedSpaceTracking`), then the
        // balance pass that re-breaks each segment so EVERY line can be filled with even gaps, then the
        // per-line top-up to the exact margins, which only ever consumes slack inside a line and moves
        // nothing. Tracking attributes don't shift character indices, so the ayah hit-test ranges stay valid.
        // `justified: false` skips all of it - the render pipeline computes the justification OFF the main
        // thread on the plain compose and transplants it (see `justification(size:...)`), so the colored
        // main-thread compose must not pay for it again.
        if justified, width > 0, isJustifiable {
            let balanced = NSMutableAttributedString(attributedString: result)
            if spaceTracking > 0 { Self.addSpaceTracking(spaceTracking, to: balanced) }
            // A short section that closes its surah and can't be made to fill its lines: its closing
            // line is centered at its natural gaps. Before the balance pass, which then evens the
            // lines above it as a paragraph of their own.
            for segment in centeredSegments {
                Self.centerClosingLine(of: balanced, segment: segment, width: width, bodySize: size)
            }
            // The opening spread justifies too (user rule: its lines fill the measure like any page) but
            // classically - greedy breaks - so the balance pass, which exists to make a STRETCHED closing
            // line sane, stands down there.
            if !isOpeningSpread, !printApplied {
                Self.balanceLineBreaks(balanced, width: width, segments: fillableSegments, bodySize: size)
            }
            // Once the last line is its own centered paragraph, every remaining right-aligned line - the
            // body's new closing line included - fills to both margins like any other page; the centered
            // tail is skipped by alignment. Only if the swap didn't land does the old exemption hold.
            return (Self.spaceJustified(balanced, width: width,
                                        exemptClosingLines: isOpeningSpread && !centeredClosingLine), ranges)
        }

        return (result, ranges)
    }

    // MARK: Short sections

    /// How one surah section of the page is set.
    ///
    /// The page's size is fitted to its whole text, so a SHORT section on it (a surah's last ayahs at
    /// the head of a page, a surah's opening at the foot, a whole short surah) holds whatever lines
    /// that size happens to give it. Two ayahs the print sets as one full line come out as a line and
    /// a fifth, and the balance pass and the top-up then stretch both lines to the margins: page 589's
    /// closing ayahs of al-Mutaffifin, five words flung across each line, and page 520's opening of
    /// adh-Dhariyat (Abu, 2026-12-12: "so spaced out how can we fix this in any way"). A long section
    /// spreads a short last line over a dozen lines and nobody sees it; a short one has nowhere to
    /// put it.
    ///
    /// So a section that would be set sparse is set the way a typesetter would set it: a little
    /// smaller, in one line fewer, or a little larger, so that the lines it has are full. Where
    /// neither is within reach and the section closes its surah, its lines stay full and the last one
    /// is centered at its natural gaps, the printed mushaf's own look for a short closing line.
    struct SegmentSetting: Equatable {
        /// The section's type size against the page's.
        var scale: CGFloat = 1
        /// The section's closing line is centered at its natural gaps instead of stretched.
        var centersClosingLine = false
    }

    /// A section is left as it is while stretching its lines to the margins opens its word gaps by
    /// no more than this on average, in ems. Ordinary pages sit at 0.15 (median) to 0.3 (ninth
    /// decile); the sections this exists for measured 0.6 to 2.
    private static let sparseGap = tuned("sectionSparseGap", 0.4)
    /// What a section grown to fill its lines may still need per gap to count as cured.
    private static let settledGap = tuned("sectionSettledGap", 0.3)
    /// The sizes a section may take against the page's. A change inside the near pair is taken
    /// first, whichever way it goes; the far pair is the limit.
    private static let nearShrink = tuned("sectionNearShrink", 0.93)
    private static let nearGrowth = tuned("sectionNearGrowth", 1.08)
    private static let shrinkFloor = tuned("sectionShrinkFloor", 0.86)
    private static let growthCeiling = tuned("sectionGrowthCeiling", 1.12)
    /// How small a section the surah runs on from may be set when nothing gentler fills its lines.
    /// Its closing line has to reach the margin (the text carries on over the page), so it cannot
    /// take the centered line a surah's end takes; one line fewer, as the print sets it, is what is
    /// left. Page 520's opening of adh-Dhariyat needs 0.83 to sit on the print's two lines.
    private static let deepShrinkFloor = tuned("sectionDeepShrinkFloor", 0.80)
    /// How large a surah heading's name line is set, as a share of what it has always been (0.8 of
    /// the page's text). One value for every heading, so the headings of a page always match.
    private static let headingScale = tuned("surahHeadingScale", 1)

    /// The thresholds above, each overridable from a launch argument of its name in DEBUG
    /// (`-sectionShrinkFloor 0.9`), so a change can be measured with `-auditPageStretch` and looked
    /// at without a rebuild. `-sectionSettingsOff YES` sets every section the old way.
    private static func tuned(_ key: String, _ value: CGFloat) -> CGFloat {
        #if DEBUG
        if UserDefaults.standard.object(forKey: key) != nil {
            return CGFloat(UserDefaults.standard.double(forKey: key))
        }
        #endif
        return value
    }
    #if DEBUG
    private static let sectionSettingsOff = UserDefaults.standard.bool(forKey: "sectionSettingsOff")
    #endif
    /// What a persisted fit has to be told apart by: nothing in a shipped build, the overrides in
    /// a DEBUG one, so numbers fitted under one tuning are never read back under another.
    static let sectionTuningSalt: String = {
        #if DEBUG
        let keys = ["sectionSparseGap", "sectionSettledGap", "sectionNearShrink", "sectionNearGrowth",
                    "sectionShrinkFloor", "sectionGrowthCeiling", "sectionDeepShrinkFloor", "sectionSettingsOff",
                    "surahHeadingScale"]
        return keys.compactMap { key in
            UserDefaults.standard.object(forKey: key).map { "\(key)=\($0)" }
        }.joined(separator: ",")
        #else
        return ""
        #endif
    }()
    /// The size a section's words are measured at, once; every other size is that times a factor.
    private static let referenceSize: CGFloat = 40
    /// Sections longer than this many words and numbers are never sparse enough to act on (about
    /// eight phone lines), so their words are not measured at all.
    private static let shortSectionTokens = 110

    /// Scratch shared by one composer's passes: each short section's word widths, measured once, and
    /// the settings already settled per size and measure. A class so the value-type composer's passes
    /// share it; locked because a fit's composer is read on its fit lane and then on the main thread.
    final class SectionScratch: @unchecked Sendable {
        fileprivate struct Key: Hashable {
            let size: CGFloat
            let width: CGFloat
        }
        fileprivate let lock = NSLock()
        fileprivate var models: [Int: SectionModel] = [:]
        fileprivate var unmodelled: Set<Int> = []
        fileprivate var settings: [Key: [SegmentSetting]] = [:]
    }

    /// A short section's words at `referenceSize`, as the line breaker sees them.
    fileprivate struct SectionModel {
        /// The advance of each unbreakable unit: a word, or an ayah's last word with its number.
        let units: [CGFloat]
        /// The gap after each unit but the last.
        let between: [CGFloat]
        /// Words and numbers: one fewer than this is the section's gaps.
        let tokens: Int
    }

    /// An ayah's number ornament with the glue that ties it to the ayah's last word and the space
    /// that follows it.
    private func markerText(for ayah: Ayah, size: CGFloat, color: UIColor,
                            paragraph: NSParagraphStyle) -> NSAttributedString {
        NSAttributedString(
            string: "\(Self.ayahMarkerGlueString)\(AyahNumberGlue.number(ayah.id, western: config.westernAyahNumbers)) ",
            attributes: [.font: markerFont(size), .foregroundColor: color, .paragraphStyle: paragraph]
        )
    }

    /// One section's running text exactly as `attributed` composes it, uncolored, at `size`.
    private func plainSectionText(_ segment: MushafPage.Segment, size: CGFloat) -> NSAttributedString {
        let text = NSMutableAttributedString()
        let style = paragraph(size)
        for ayah in segment.ayahs {
            text.append(ayahText(ayah, surah: segment.surah, size: size, colored: false))
            text.append(markerText(for: ayah, size: size, color: .label, paragraph: style))
        }
        return text
    }

    /// The lines `text` wraps into at `width`, on the stack the page renders with.
    private static func lineCount(of text: NSAttributedString, width: CGFloat) -> Int {
        // Bound as a whole: NSLayoutManager does not retain its NSTextStorage.
        let stack = layoutStack(for: text, width: width)
        var lines = 0
        var glyph = 0
        while glyph < stack.manager.numberOfGlyphs {
            var range = NSRange()
            stack.manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &range)
            glyph = NSMaxRange(range)
            lines += 1
        }
        return lines
    }

    /// The word model of section `index`, or nil for a section too long to ever be sparse.
    private func sectionModel(_ index: Int) -> SectionModel? {
        sectionScratch.lock.lock()
        if let cached = sectionScratch.models[index] {
            sectionScratch.lock.unlock()
            return cached
        }
        let known = sectionScratch.unmodelled.contains(index)
        sectionScratch.lock.unlock()
        if known { return nil }

        func remember(_ model: SectionModel?) -> SectionModel? {
            sectionScratch.lock.lock()
            if let model { sectionScratch.models[index] = model } else { sectionScratch.unmodelled.insert(index) }
            sectionScratch.lock.unlock()
            return model
        }

        let text = plainSectionText(page.segments[index], size: Self.referenceSize)
        let string = text.string as NSString
        var end = string.length
        while end > 0, string.character(at: end - 1) == 0x20 { end -= 1 }
        var words: [NSRange] = []
        var gaps: [NSRange] = []
        var scan = 0
        while scan < end {
            let isSpace = string.character(at: scan) == 0x20
            var runEnd = scan + 1
            while runEnd < end, (string.character(at: runEnd) == 0x20) == isSpace { runEnd += 1 }
            if isSpace { gaps.append(NSRange(location: scan, length: runEnd - scan)) }
            else { words.append(NSRange(location: scan, length: runEnd - scan)) }
            scan = runEnd
        }
        guard words.count >= 2, words.count <= Self.shortSectionTokens, gaps.count == words.count - 1,
              words[0].location == 0 else { return remember(nil) }

        // Each word measured standalone: a space breaks Arabic joining, so a word shapes alone as it
        // does in its line and the advances add up (the same model `balanceParagraph` rests on).
        let widths = words.map { text.attributedSubstring(from: $0).size().width }
        var spaces: [UIFont: CGFloat] = [:]
        let gapWidths: [CGFloat] = gaps.map { gap in
            var advance: CGFloat = 0
            for c in gap.location..<NSMaxRange(gap) {
                let font = (text.attribute(.font, at: c, effectiveRange: nil) as? UIFont)
                    ?? UIFont.systemFont(ofSize: Self.referenceSize)
                if spaces[font] == nil { spaces[font] = (" " as NSString).size(withAttributes: [.font: font]).width }
                advance += spaces[font] ?? 0
            }
            return advance
        }
        var units: [CGFloat] = []
        var between: [CGFloat] = []
        var current = widths[0]
        for g in gaps.indices {
            // Nothing breaks in front of the glue's joiner: the number rides with its word.
            if string.character(at: words[g + 1].location) == AyahNumberGlue.joiner {
                current += gapWidths[g] + widths[g + 1]
            } else {
                units.append(current)
                between.append(gapWidths[g])
                current = widths[g + 1]
            }
        }
        units.append(current)
        return remember(SectionModel(units: units, between: between, tokens: words.count))
    }

    /// The lines a section's units break into, greedily, with every advance scaled by `factor`, and
    /// the room those lines leave short of `measure` between them.
    private static func greedyLines(_ model: SectionModel, factor: CGFloat,
                                    measure: CGFloat) -> (lines: Int, slack: CGFloat) {
        var lines = 1
        var line = model.units[0] * factor
        var slack: CGFloat = 0
        for i in 1..<max(model.units.count, 1) {
            let more = (model.between[i - 1] + model.units[i]) * factor
            if line + more <= measure {
                line += more
            } else {
                slack += max(measure - line, 0)
                lines += 1
                line = model.units[i] * factor
            }
        }
        return (lines, slack + max(measure - line, 0))
    }

    /// How every section of the page is set at `size` on a measure of `width`. A pure function of the
    /// two (and the page and its settings), so the fit's measurements, the justification and the
    /// colored compose all set the same page; settled once per pair and remembered.
    func segmentSettings(size: CGFloat, width: CGFloat) -> [SegmentSetting] {
        let plain = [SegmentSetting](repeating: SegmentSetting(), count: page.segments.count)
        guard config.fitPage, isJustifiable, !isOpeningSpread, !usesPrintLines, width > 1, size > 0
        else { return plain }
        #if DEBUG
        if Self.sectionSettingsOff { return plain }
        #endif
        let key = SectionScratch.Key(size: size, width: width)
        sectionScratch.lock.lock()
        let cached = sectionScratch.settings[key]
        sectionScratch.lock.unlock()
        if let cached { return cached }

        let settled = page.segments.indices.map { index -> SegmentSetting in
            // Beginner letter-spacing multiplies the tokens; such a section keeps the page's setting.
            let segment = page.segments[index]
            if segment.ayahs.contains(where: { config.choices(surahID: segment.surah.id, ayahID: $0.id).beginner }) {
                return SegmentSetting()
            }
            return sectionSetting(index, size: size, width: width)
        }
        sectionScratch.lock.lock()
        sectionScratch.settings[key] = settled
        sectionScratch.lock.unlock()
        return settled
    }

    /// One section's setting: nothing for a section whose lines fill well enough as they are (nearly
    /// all of them), otherwise the first of these that works: a small change of size either way, a
    /// larger one, the centered closing line of a section that ends its surah (under lines grown as
    /// far as they hold), and for a section the surah runs on from, one line fewer at a smaller
    /// size still or as much growth as its lines hold.
    private func sectionSetting(_ index: Int, size: CGFloat, width: CGFloat) -> SegmentSetting {
        guard let model = sectionModel(index) else { return SegmentSetting() }
        let segment = page.segments[index]
        // The same headroom the balance pass fills to: narrower than any word, wider than any
        // advance-rounding disagreement with TextKit.
        let measure = width - 2
        let base = size / Self.referenceSize
        func lines(at scale: CGFloat) -> (lines: Int, slack: CGFloat) {
            Self.greedyLines(model, factor: base * scale, measure: measure)
        }
        /// What stretching every line to the margin opens each gap by, on average.
        func opening(_ set: (lines: Int, slack: CGFloat)) -> CGFloat {
            set.slack / CGFloat(max(model.tokens - set.lines, 1))
        }
        let natural = lines(at: 1)
        guard opening(natural) > Self.sparseGap * size else { return SegmentSetting() }

        /// The largest scale from `low` to `high` at which the section takes no more than `target` lines.
        func largestScale(from low: CGFloat, to high: CGFloat, lines target: Int) -> CGFloat? {
            guard lines(at: low).lines <= target else { return nil }
            if lines(at: high).lines <= target { return high }
            var lo = low
            var hi = high
            for _ in 0..<12 {
                let mid = (lo + hi) / 2
                if lines(at: mid).lines <= target { lo = mid } else { hi = mid }
            }
            return (lo * 1000).rounded(.down) / 1000
        }
        /// The model's answer checked against the stack the page renders with, stepping down a
        /// little where an ayah's number or a mark lays out wider in its line than alone.
        func verified(_ scale: CGFloat, lines target: Int) -> CGFloat? {
            var k = scale
            for _ in 0..<4 {
                if Self.lineCount(of: plainSectionText(segment, size: size * k), width: width) <= target { return k }
                k -= 0.012
            }
            return nil
        }
        // The model has to agree with the real page about where the section stands now, or its
        // answers about any other size mean nothing: such a section keeps the page's setting.
        guard Self.lineCount(of: plainSectionText(segment, size: size), width: width) == natural.lines
        else { return SegmentSetting() }

        let shrink = natural.lines > 1
            ? largestScale(from: Self.shrinkFloor, to: 0.999, lines: natural.lines - 1) : nil
        /// Growth within `ceiling` that leaves the section's own lines full, if there is any.
        func growth(within ceiling: CGFloat) -> CGFloat? {
            guard let k = largestScale(from: 1, to: ceiling, lines: natural.lines), k >= 1.01,
                  opening(lines(at: k)) <= Self.settledGap * size * k else { return nil }
            return k
        }
        var ladder: [(scale: CGFloat, lines: Int)] = []
        if let shrink, shrink >= Self.nearShrink { ladder.append((shrink, natural.lines - 1)) }
        if let k = growth(within: Self.nearGrowth) { ladder.append((k, natural.lines)) }
        if let shrink, shrink < Self.nearShrink { ladder.append((shrink, natural.lines - 1)) }
        if let k = growth(within: Self.growthCeiling) { ladder.append((k, natural.lines)) }
        for step in ladder {
            if let scale = verified(step.scale, lines: step.lines) { return SegmentSetting(scale: scale) }
        }
        /// As much growth as the section's lines hold, whether or not it leaves them full.
        func fullest() -> CGFloat? {
            guard let k = largestScale(from: 1, to: Self.growthCeiling, lines: natural.lines), k >= 1.01
            else { return nil }
            return verified(k, lines: natural.lines)
        }
        if segment.endsSurah {
            // The closing line is centered at its natural gaps; the lines above it still reach the
            // margin, so they take what growth they hold and open that much less.
            return SegmentSetting(scale: natural.lines > 1 ? (fullest() ?? 1) : 1, centersClosingLine: true)
        }
        // The surah runs on from here, so the closing line has to reach the margin: one line fewer
        // at a smaller size still, and failing that the growth the lines hold, the rest stretched.
        if natural.lines > 1,
           let k = largestScale(from: Self.deepShrinkFloor, to: Self.shrinkFloor, lines: natural.lines - 1),
           let scale = verified(k, lines: natural.lines - 1) {
            return SegmentSetting(scale: scale)
        }
        if let scale = fullest() { return SegmentSetting(scale: scale) }
        return SegmentSetting()
    }

    /// Centers the closing line of the section at `segment` in `text` at its natural gaps, the way
    /// the printed mushaf sets a surah's short last line, and returns that line's range.
    ///
    /// The lines above keep their greedy breaks, full; the closing line takes what is left. Where
    /// that is only a word or two, words come down from the line above for as long as the lines
    /// above can spare them without their gaps opening visibly, so the centered line reads as a
    /// line and not as a stranded word. The break is then made real (`applyCenteredTail`).
    @discardableResult
    private static func centerClosingLine(of text: NSMutableAttributedString, segment: NSRange,
                                          width: CGFloat, bodySize: CGFloat) -> NSRange? {
        guard segment.length > 0, NSMaxRange(segment) <= text.length else { return nil }
        let sub = text.attributedSubstring(from: segment)
        let string = sub.string as NSString
        var contentEnd = string.length
        while contentEnd > 0, [0x20, 0x0A].contains(string.character(at: contentEnd - 1)) { contentEnd -= 1 }
        guard contentEnd > 0 else { return nil }

        // Bound as a whole: NSLayoutManager does not retain its NSTextStorage.
        let stack = layoutStack(for: sub, width: width)
        var lineStarts: [Int] = []
        var glyph = 0
        while glyph < stack.manager.numberOfGlyphs {
            var glyphs = NSRange()
            stack.manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &glyphs)
            let start = stack.manager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil).location
            if start < contentEnd { lineStarts.append(start) }
            glyph = NSMaxRange(glyphs)
        }
        guard var tailStart = lineStarts.last else { return nil }

        if lineStarts.count > 1 {
            func natural(from start: Int) -> CGFloat {
                sub.attributedSubstring(from: NSRange(location: start, length: contentEnd - start)).size().width
            }
            // The gaps of the lines above: what a borrowed word's width is spread over.
            var headGaps = 0
            for c in 0..<tailStart where string.character(at: c) == 0x20 { headGaps += 1 }
            let greedyTail = natural(from: tailStart)
            let lineAbove = lineStarts[lineStarts.count - 2]
            while natural(from: tailStart) < width * 0.4 {
                // The word before the tail: back over the break space, then to the space before it.
                var candidate = tailStart - 1
                while candidate > lineAbove, string.character(at: candidate - 1) != 0x20 { candidate -= 1 }
                // An ayah's number comes down with its word (the glue's joiner opens that token):
                // back over the glue's space to the word in front of it.
                if candidate > lineAbove, string.character(at: candidate) == AyahNumberGlue.joiner {
                    candidate -= 1
                    while candidate > lineAbove, string.character(at: candidate - 1) != 0x20 { candidate -= 1 }
                }
                // Never past the line above, and never leaving it a lone word.
                guard candidate > lineAbove, string.character(at: candidate) != AyahNumberGlue.joiner
                else { break }
                var wordsLeftAbove = 0
                for c in lineAbove..<candidate where string.character(at: c) == 0x20 { wordsLeftAbove += 1 }
                let longer = natural(from: candidate)
                guard wordsLeftAbove >= 2, longer <= width * 0.9,
                      (longer - greedyTail) / CGFloat(max(headGaps - 1, 1)) <= bodySize * 0.2
                else { break }
                tailStart = candidate
            }
            // The tail may not open with a number either way (greedy never leaves one there).
            guard string.character(at: tailStart) != AyahNumberGlue.joiner else { return nil }
        }

        let tail = NSRange(location: segment.location + tailStart, length: segment.length - tailStart)
        applyCenteredTail(to: text, tail: tail)
        return tail
    }

    /// Makes `tail` a centered line of its own: the space it wrapped off becomes a line break in
    /// place (the character count never changes, so every ayah range and the justification
    /// transplant stay aligned), and the line takes the centered style. The same edit lands on the
    /// justified plain compose and, through `justification`'s `centeredTails`, on the colored one.
    static func applyCenteredTail(to text: NSMutableAttributedString, tail: NSRange) {
        guard tail.length > 0, tail.location >= 0, NSMaxRange(tail) <= text.length else { return }
        let string = text.string as NSString
        // A tail that already opens its paragraph (a one-line section) has no break to make.
        let wrapped = tail.location > 0 && string.character(at: tail.location - 1) == 0x20
        if wrapped {
            text.replaceCharacters(in: NSRange(location: tail.location - 1, length: 1), with: "\n")
        }
        var styles: [(NSRange, NSParagraphStyle)] = []
        text.enumerateAttribute(.paragraphStyle, in: tail) { value, range, _ in
            guard let style = (value as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle else { return }
            // Nothing but the alignment: the line above keeps its `lineSpacing` across the new
            // break (measured: adding it back as paragraph spacing made the page that much taller
            // than its fit), so the line sits where it did and the page keeps its height.
            style.alignment = .center
            styles.append((range, style))
        }
        for (range, style) in styles { text.addAttribute(.paragraphStyle, value: style, range: range) }
        // Inert marks: the wash of a lit ayah runs out to the margins on this line
        // (`MushafPageLayoutManager`), and `justification` finds the tail by the second.
        text.addAttribute(.mushafWashFillsMeasure, value: true, range: tail)
        text.addAttribute(.mushafCenteredTail, value: true, range: tail)
    }

    /// Opening spread only: turns the page's final soft wrap into a hard break and centers the tail.
    ///
    /// The break SPACE is REPLACED, in place, by a newline - same character count, so every ayah
    /// hit-test range and the off-main justification transplant's indices survive untouched. The new
    /// tail paragraph keeps the pinned line box and the page's line spacing, and takes nothing more:
    /// TextKit sets `lineSpacing` under every line, a paragraph's last included, so the split removes
    /// none of it and the last line sits exactly where it did. (Until 2026-12-12 the tail also
    /// carried `paragraphSpacingBefore` equal to the line spacing, to make up for spacing the split
    /// was thought to remove. That was one gap too many: page 2 drew its last line that much lower
    /// and stood that much taller than the height it had been fitted to.)
    /// Returns whether the swap landed - a single-line paragraph, or a last line that opens a paragraph
    /// of its own already, has no break space to absorb and keeps its natural setting.
    @discardableResult
    private static func centerLastLine(of text: NSMutableAttributedString, width: CGFloat) -> Bool {
        // Bound as a whole: NSLayoutManager does not retain its NSTextStorage.
        let stack = layoutStack(for: text, width: width)
        let manager = stack.manager
        guard manager.numberOfGlyphs > 0 else { return false }

        var lastLineRange = NSRange()
        var glyph = 0
        while glyph < manager.numberOfGlyphs {
            var lineGlyphRange = NSRange()
            manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &lineGlyphRange)
            lastLineRange = manager.characterRange(forGlyphRange: lineGlyphRange, actualGlyphRange: nil)
            glyph = NSMaxRange(lineGlyphRange)
        }

        let string = text.string as NSString
        let lineStart = lastLineRange.location
        // Only a RUNNING-TEXT last line (right-aligned body) that wrapped off a space is centered.
        guard lineStart > 0, lineStart < string.length,
              [0x20, 0x2028].contains(string.character(at: lineStart - 1)),
              let style = text.attribute(.paragraphStyle, at: lineStart, effectiveRange: nil) as? NSParagraphStyle,
              style.alignment == .right,
              let centered = style.mutableCopy() as? NSMutableParagraphStyle else { return false }

        text.replaceCharacters(in: NSRange(location: lineStart - 1, length: 1), with: "\n")

        centered.alignment = .center
        let tail = NSRange(location: lineStart, length: text.length - lineStart)
        text.addAttribute(.paragraphStyle, value: centered, range: tail)
        // A color attribute only: it tells `MushafPageLayoutManager` to run this line's washes out to
        // the margins, and moves no glyph.
        text.addAttribute(.mushafWashFillsMeasure, value: true, range: tail)
        return true
    }

    /// The page-wide justification - loosening, balanced re-breaks, margin top-up - computed on the PLAIN
    /// compose so it can run off the main thread, packaged as the final `.tracking` runs plus the exact
    /// laid-out height. `finalize` transplants the runs onto the tajweed-colored compose instead of
    /// re-running the pipeline on the main thread (segment layouts, break probes and verification made
    /// that a per-page main-thread stall during every prewarm ring). Valid because color attributes never
    /// move a glyph: the same invariant the whole fit pipeline already rests on - pages are FITTED plain
    /// and DRAWN colored - and tracking is keyed by character index, which the two composes share.
    ///
    /// `centeredTails` are the closing lines the pass centered (`centerClosingLine`): the colored
    /// compose has to make the same line breaks, or its text would not be the text that was measured.
    func justification(size: CGFloat, extraLineSpacing: CGFloat, width: CGFloat,
                       spaceTracking: CGFloat) -> Justification {
        let text = attributed(size: size, colored: false, extraLineSpacing: extraLineSpacing,
                              width: width, spaceTracking: spaceTracking).text
        let whole = NSRange(location: 0, length: text.length)
        var runs: [(range: NSRange, value: CGFloat)] = []
        text.enumerateAttribute(.tracking, in: whole) { value, range, _ in
            if let value = value as? CGFloat { runs.append((range, value)) }
        }
        var tails: [NSRange] = []
        text.enumerateAttribute(.mushafCenteredTail, in: whole) { value, range, _ in
            if value != nil { tails.append(range) }
        }
        return (runs, Self.layoutHeight(of: text, width: width), tails)
    }

    /// What `justification` hands the colored compose.
    typealias Justification = (tracking: [(range: NSRange, value: CGFloat)], height: CGFloat, centeredTails: [NSRange])

    /// The TextKit-1 stack `MushafPageTextView` renders with (`lineFragmentPadding = 0`, unbounded height),
    /// laid out and ready to query. Shared by every measurement in this type so they can't drift from each
    /// other - or from what the text view actually draws.
    static func layoutStack(
        for text: NSAttributedString,
        width: CGFloat
    ) -> (storage: NSTextStorage, manager: NSLayoutManager, container: NSTextContainer) {
        let storage = NSTextStorage(attributedString: text)
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)
        return (storage, manager, container)
    }

    /// Justifies right-aligned Arabic by distributing each line's leftover width across the word gaps (as
    /// tracking on the spaces). This is what `.justified` would do MINUS kashida glyph elongation, which
    /// TextKit is free to place inside a line's final letter - detaching that letter's tashkeel onto the
    /// stretched tail, the mushaf reader's "floating haraka at the margin" artifact. EVERY line takes the
    /// full measure - each paragraph's closing line (a surah ending mid-page, the page's own last line)
    /// included, deliberately: `balanceLineBreaks` has already re-broken each segment so the closing line
    /// holds its fair share of words, and whatever sparseness remains is stretched anyway - a mushaf page
    /// wants every line flush to both margins, never centered, never left short. Headings keep their own
    /// centering; the only line left untouched is one with no gaps at all (a single word, nothing to
    /// stretch - it sits at the right margin, where reading starts).
    /// `exemptClosingLines` (the opening spread): each right-aligned paragraph's LAST line keeps its natural
    /// setting instead of being stretched - classic justification, where only full lines reach the margin.
    private static func spaceJustified(_ source: NSAttributedString, width: CGFloat,
                                       exemptClosingLines: Bool = false) -> NSAttributedString {
        // The whole stack stays bound: NSLayoutManager does NOT retain its NSTextStorage, so discarding the
        // storage would tear the layout down under the queries below.
        let stack = layoutStack(for: source, width: width)
        let manager = stack.manager
        let string = source.string as NSString

        var spaceAdvances: [UIFont: CGFloat] = [:]
        func spaceAdvance(of font: UIFont) -> CGFloat {
            if let cached = spaceAdvances[font] { return cached }
            let advance = (" " as NSString).size(withAttributes: [.font: font]).width
            spaceAdvances[font] = advance
            return advance
        }

        /// One full justification build. `reclaimTrailing` zeroes each line's break-space and gives its
        /// width to the content - see the note inside - and also reports the source layout's line count
        /// so the caller can verify the reclaim never moved a break.
        func justify(reclaimTrailing: Bool) -> (text: NSMutableAttributedString, sourceLines: Int) {
            let justified = NSMutableAttributedString(attributedString: source)
            var sourceLines = 0
            var glyphIndex = 0
            while glyphIndex < manager.numberOfGlyphs {
                var lineGlyphRange = NSRange()
                let usedRect = manager.lineFragmentUsedRect(forGlyphAt: glyphIndex, effectiveRange: &lineGlyphRange)
                glyphIndex = NSMaxRange(lineGlyphRange)
                sourceLines += 1

                let charRange = manager.characterRange(forGlyphRange: lineGlyphRange, actualGlyphRange: nil)
                guard charRange.length > 0 else { continue }

                // Only the running right-aligned Arabic participates; headings and rules are centered on purpose.
                let style = source.attribute(.paragraphStyle, at: charRange.location, effectiveRange: nil) as? NSParagraphStyle
                guard style?.alignment == .right else { continue }

                // A line the print leaves short (print-matched pages): keep it natural.
                if source.attribute(.mushafNaturalLine, at: charRange.location, effectiveRange: nil) != nil { continue }

                // Opening spread: the paragraph's closing line keeps its natural setting.
                if exemptClosingLines {
                    let para = string.paragraphRange(for: NSRange(location: charRange.location, length: 0))
                    var paraContentEnd = NSMaxRange(para)
                    while paraContentEnd > para.location,
                          let scalar = Unicode.Scalar(string.character(at: paraContentEnd - 1)),
                          CharacterSet.whitespacesAndNewlines.contains(scalar) {
                        paraContentEnd -= 1
                    }
                    if NSMaxRange(charRange) >= paraContentEnd { continue }
                }

                let lineEnd = NSMaxRange(charRange)

                // Stretch every space in the line except the trailing whitespace at the break - widening
                // that would move the break itself.
                var contentEnd = lineEnd
                while contentEnd > charRange.location,
                      let scalar = Unicode.Scalar(string.character(at: contentEnd - 1)),
                      CharacterSet.whitespacesAndNewlines.contains(scalar) {
                    contentEnd -= 1
                }
                var spaceLocations: [Int] = []
                for i in charRange.location..<contentEnd where string.character(at: i) == 0x20 {
                    spaceLocations.append(i)
                }

                // The line's used rect INCLUDES its trailing break-space, so slack measured from the used
                // width alone leaves every line short of the left margin by exactly one tracked space -
                // a phantom spacer at each line's end. Add the trailing space's advance back (its font's
                // space plus its tracking, known exactly), and let the stretched content push the invisible
                // space out past the margin instead. Only for lines the used rect reports honestly: a rect
                // sitting at the container width has been CLAMPED - the trailing space already overflowed -
                // and reclaiming there would overfill the line and cascade re-breaks; a jammed line is
                // already flush anyway.
                // In this configuration the break-space is NOT hung outside the measure: TextKit sets it
                // INSIDE the line, between the content and the left margin - a literal phantom spacer at
                // the end of every line, which is why lines used to stop one tracked space short of the
                // edge. Its width is reclaimed below: the space's advance is zeroed outright (tracking
                // adds to the advance, so minus the space's own width is exactly zero) and the content is
                // topped up into the freed room. Both edits land together, so the line still fills the
                // measure exactly and no break can move. The slack itself needs no width arithmetic: in
                // container coordinates the left margin is x = 0 and the content's left edge is its
                // leftmost glyph's origin, so that origin's x IS the slack - exact whether or not the
                // used rect was clamped. The scan covers the line's whole last word (not just its final
                // glyph) because a multi-digit ayah marker is a left-to-right run inside the
                // right-to-left line, where the logically last glyph can sit a digit's width right of
                // the block's true edge.
                var slack = width - usedRect.width
                if reclaimTrailing {
                    var lastWordStart = contentEnd - 1
                    while lastWordStart > charRange.location,
                          string.character(at: lastWordStart - 1) != 0x20,
                          string.character(at: lastWordStart - 1) != 0x2028 {
                        lastWordStart -= 1
                    }
                    var leftEdge = CGFloat.greatestFiniteMagnitude
                    for c in lastWordStart..<contentEnd {
                        let glyph = manager.glyphIndexForCharacter(at: c)
                        leftEdge = min(leftEdge, manager.location(forGlyphAt: glyph).x)
                    }
                    if leftEdge < .greatestFiniteMagnitude { slack = leftEdge }
                }

                guard !spaceLocations.isEmpty else { continue }
                guard slack > 1.5 else { continue }

                // Zero the break-space only on a line that is being topped up: the two edits are what
                // keep each other break-stable. A zeroed space on an un-stretched line would instead
                // free room the next word could jump back up into.
                if reclaimTrailing {
                    for i in contentEnd..<lineEnd where string.character(at: i) == 0x20 {
                        let font = (source.attribute(.font, at: i, effectiveRange: nil) as? UIFont)
                            ?? UIFont.systemFont(ofSize: UIFont.systemFontSize)
                        justified.addAttribute(.tracking, value: -spaceAdvance(of: font),
                                               range: NSRange(location: i, length: 1))
                    }
                }
                // Fill to a fixed 1pt short of the margin, not a percentage: a proportional factor leaves a
                // margin that shrinks with the slack (2% of a 1pt slack is nothing), and a line that lands even
                // a rounding error past the container re-breaks - which would shift every break below it and put
                // all the following lines' widened gaps on the wrong spaces. An absolute point of headroom is
                // bigger than any advance-rounding difference TextKit produces at these sizes.
                let perSpace = (slack - 1.0) / CGFloat(spaceLocations.count)

                // `.tracking`, deliberately NOT `.kern`: kern participates in glyph shaping, and an attribute
                // boundary it introduces at a space could perturb how the neighbouring cluster's marks attach -
                // the "tashkeel drifts off the letter" artifact, worst on an ayah's final letter where the marker
                // run already changes fonts. Tracking is applied after shaping, so it widens the space's advance
                // and can touch nothing else.
                for location in spaceLocations {
                    let existing = (justified.attribute(.tracking, at: location, effectiveRange: nil) as? CGFloat) ?? 0
                    justified.addAttribute(.tracking, value: existing + perSpace, range: NSRange(location: location, length: 1))
                }
            }
            return (justified, sourceLines)
        }

        // The reclaim can push a line's content to the exact margin, where a mis-read edge would mean
        // an overfilled line and cascading re-breaks - so verify with one layout: same line count out
        // as in, or fall back to the conservative used-width measure (which can only ever run short).
        let (corrected, sourceLines) = justify(reclaimTrailing: true)
        let verify = layoutStack(for: corrected, width: width)
        var correctedLines = 0
        var glyph = 0
        while glyph < verify.manager.numberOfGlyphs {
            var lineRange = NSRange()
            verify.manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &lineRange)
            glyph = NSMaxRange(lineRange)
            correctedLines += 1
        }
        return correctedLines == sourceLines ? corrected : justify(reclaimTrailing: false).text
    }

    /// Re-breaks every right-aligned paragraph of each segment so that EVERY line - the closing one
    /// included - can take the full measure with moderate, even gaps once `spaceJustified` tops it up.
    ///
    /// The problem this solves: TextKit breaks lines greedily, so a paragraph's closing line gets whatever
    /// is left over - three words, say, where the lines above hold twelve. Justifying that flings a handful
    /// of words across the whole measure, and centring it instead leaves one line neither full nor trailing.
    /// The typesetter's fix is to borrow: pull a word down from the line above, which may leave THAT line
    /// short, so the borrowing cascades upward line by line until the deficit lands where it costs nothing.
    /// The old pass ran that cascade literally - one word per step, each step an escalating ladder of probe
    /// relayouts, up to ~a hundred incremental layouts per segment - and only ever started from the closing
    /// line, so it stopped at "not ugly" rather than at "even".
    ///
    /// This pass solves the whole cascade at once. One layout measures every word's advance width (shaping
    /// never crosses a space, so a line's width is additive in its words and gaps); a dynamic program then
    /// picks, among ALL ways of breaking the same words into the SAME number of lines (the page was fitted
    /// at that count and the line boxes are pinned - a different count is a different page height), the
    /// breaks that minimize the summed squared per-gap widening. That is every line borrowing from every
    /// line above it simultaneously, with the evenest result the words allow. The chosen breaks are then
    /// FORCED: each line's gaps are widened until the line reaches just short of the measure, so TextKit's
    /// greedy pass has no choice but to break where the program chose. `spaceJustified` afterwards tops
    /// every line up to the exact margin - full and trailing, on every line.
    ///
    /// There is NO sparseness cap and no centered fallback: however few words a segment ends with, the
    /// evenest breaks win and `spaceJustified` stretches every line - the closing one included - to the
    /// full measure. The squared objective is what keeps that sane: it hates one wide-gapped line far more
    /// than many slightly-loose ones, so the sparseness a short tail forces is always spread across the
    /// whole segment rather than dumped on the last line.
    ///
    /// EFFICIENCY. A paragraph whose closing line is already nearly full skips everything after one
    /// measurement. Otherwise: one word-width sweep feeds the model (gap advances come from a per-font
    /// cache, no typesetting), the dynamic program runs in microseconds over prefix sums, and ONE
    /// relayout normally verifies the forced breaks. A line that comes back broken a word early is truly
    /// wider in-context than it measures alone (ayah markers, bidi digit runs) - it earns a doubling
    /// width surcharge and the probe repeats, converging in a couple of rounds; a paragraph that never
    /// converges reverts to its greedy breaks. Runs once per cached render, off the main thread.
    private static func balanceLineBreaks(_ text: NSMutableAttributedString, width: CGFloat,
                                          segments: [NSRange], bodySize: CGFloat) {
        guard width > 0, bodySize > 0 else { return }

        // Space advance per font, measured once per pass and shared by every gap on the page.
        var spaceAdvances: [UIFont: CGFloat] = [:]
        func spaceAdvance(of font: UIFont) -> CGFloat {
            if let cached = spaceAdvances[font] { return cached }
            let advance = (" " as NSString).size(withAttributes: [.font: font]).width
            spaceAdvances[font] = advance
            return advance
        }

        for segment in segments where segment.length > 0 {
            // The segment lays out alone: line breaking never crosses a paragraph boundary, so the
            // substring's breaks are exactly the page's, and measuring it is far cheaper.
            let sub = text.attributedSubstring(from: segment)
            let subString = sub.string as NSString
            // The whole stack stays bound: NSLayoutManager does not retain its NSTextStorage.
            let stack = layoutStack(for: sub, width: width)

            // Each right-aligned paragraph balances independently (in practice a segment is one; the
            // headings and basmala are centered paragraphs and skip).
            var cursor = 0
            while cursor < subString.length {
                let paragraph = subString.paragraphRange(for: NSRange(location: cursor, length: 0))
                cursor = max(NSMaxRange(paragraph), cursor + 1)
                guard paragraph.length > 0,
                      let style = sub.attribute(.paragraphStyle, at: paragraph.location, effectiveRange: nil) as? NSParagraphStyle,
                      style.alignment == .right else { continue }
                balanceParagraph(paragraph, segment: segment, sub: sub, subString: subString,
                                 stack: stack, pageText: text, width: width, bodySize: bodySize,
                                 spaceAdvance: spaceAdvance)
            }
        }
    }

    /// One paragraph of `balanceLineBreaks`: model the words, solve for the balanced breaks, force them,
    /// verify against a real relayout, and commit the winning tracking to the page text.
    ///
    /// THE AYAH NUMBER RULE (Abu, 2026-11-30: "Never let an ayah number be the first thing on the next
    /// line. Either put the whole ayah on one line or push the last word on the next line too but try ur
    /// best to always squeeze it to one line"). The glue (`ayahMarkerGlueString`) already keeps a number off
    /// the head of a line: greedy carries the ayah's last word down with it. This pass does the
    /// preferred thing where the words allow: a line that closes on an ayah's number may run OVER the
    /// measure by what its gaps can give (`squeezeFloor`) and is then tightened to fit, so the pair
    /// stays on the line the word was on; and carrying the pair down when the word alone had room
    /// costs `carryPenalty`, so the program takes the squeeze, or a break somewhere better, first.
    private static func balanceParagraph(_ paragraph: NSRange, segment: NSRange,
                                         sub: NSAttributedString, subString: NSString,
                                         stack: (storage: NSTextStorage, manager: NSLayoutManager, container: NSTextContainer),
                                         pageText: NSMutableAttributedString, width: CGFloat,
                                         bodySize: CGFloat,
                                         spaceAdvance: (UIFont) -> CGFloat) {
        let manager = stack.manager

        // The paragraph terminator and any trailing whitespace hang outside the last line.
        var contentEnd = NSMaxRange(paragraph)
        while contentEnd > paragraph.location,
              let scalar = Unicode.Scalar(subString.character(at: contentEnd - 1)),
              CharacterSet.whitespacesAndNewlines.contains(scalar) {
            contentEnd -= 1
        }
        guard contentEnd > paragraph.location else { return }

        // Words (maximal space-free runs; an ayah's number ornament is a word of its own) and the gap
        // runs between them.
        var words: [NSRange] = []
        var gaps: [NSRange] = []
        var scan = paragraph.location
        while scan < contentEnd {
            let isSpace = subString.character(at: scan) == 0x20
            var runEnd = scan + 1
            while runEnd < contentEnd, (subString.character(at: runEnd) == 0x20) == isSpace { runEnd += 1 }
            if isSpace {
                gaps.append(NSRange(location: scan, length: runEnd - scan))
            } else {
                words.append(NSRange(location: scan, length: runEnd - scan))
            }
            scan = runEnd
        }
        // Strictly interior gaps: a paragraph opening with a space (never composed, but cheap to refuse)
        // would break the word/gap pairing the model rests on.
        guard words.count >= 3, gaps.count == words.count - 1 else { return }
        let n = words.count
        // `breakable[g]`: a line may end after word g. Not when word g + 1 is an ayah's number: the
        // glue's joiner opens that token (`ayahMarkerGlueString`), and nothing breaks in front of it.
        let breakable: [Bool] = gaps.indices.map { g in
            subString.character(at: words[g + 1].location) != AyahNumberGlue.joiner
        }
        /// Whether a line may END with word `b`: the paragraph's last word, or one a space follows.
        func mayEnd(_ b: Int) -> Bool { b >= n - 1 || breakable[b] }
        /// Word `b` is an ayah's number (the glue ties it to the word before it).
        func isNumber(_ b: Int) -> Bool { b >= 1 && !breakable[b - 1] }

        /// The word index opening each laid-out line of the paragraph, or nil on a layout the model
        /// can't represent (a line starting mid-word).
        func lineStartWords() -> [Int]? {
            let content = NSRange(location: paragraph.location, length: contentEnd - paragraph.location)
            let paragraphGlyphs = manager.glyphRange(forCharacterRange: content, actualCharacterRange: nil)
            var starts: [Int] = []
            var wordCursor = 0
            var glyph = paragraphGlyphs.location
            while glyph < NSMaxRange(paragraphGlyphs) {
                var lineGlyphRange = NSRange()
                manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &lineGlyphRange)
                let charRange = manager.characterRange(forGlyphRange: lineGlyphRange, actualGlyphRange: nil)
                glyph = NSMaxRange(lineGlyphRange)
                while wordCursor < words.count, words[wordCursor].location < charRange.location { wordCursor += 1 }
                guard wordCursor < words.count else { break }
                if starts.last == wordCursor { return nil }
                starts.append(wordCursor)
            }
            return starts.first == 0 ? starts : nil
        }

        guard let greedyStarts = lineStartWords(), greedyStarts.count > 1,
              words.count > greedyStarts.count else { return }
        let lineCount = greedyStarts.count

        // An ayah's last word that greedy carried down with its number (the glue's doing: before it,
        // the number alone opened that line). The full pass gets the chance to tighten the line above
        // and keep the pair there, so the fast path below stands down for this paragraph.
        let greedyCarries = greedyStarts.dropFirst().contains { $0 < n - 1 && !breakable[$0] }

        // Already-even fast path, before any modeling: greedy fills every line but the last, so when
        // stretching the LAST line to the margin needs no more than a hair per gap, the paragraph is
        // already as even as its words allow - skip the model, the program and the probes outright.
        // One measurement decides it. (Marker-heavy lines read a little narrow standalone, which only
        // OVERSTATES the slack and falls through to the full pass - the safe direction.)
        let lastStart = greedyStarts[lineCount - 1]
        let lastContent = NSRange(location: words[lastStart].location,
                                  length: contentEnd - words[lastStart].location)
        let lastSlack = width - 1 - sub.attributedSubstring(from: lastContent).size().width
        if !greedyCarries, lastSlack / CGFloat(max(words.count - 1 - lastStart, 1)) <= 2.5 { return }

        // Measured advance width of every word: each word measured STANDALONE from its attributed
        // substring. Valid because a space breaks Arabic joining, so a word shapes identically alone
        // and in the line, and `size()` is typographic (advance-based) - the widths are additive.
        // (Measuring through the layout manager's boundingRect is NOT valid here: glyphs sit in visual
        // order inside an RTL line, so a logical word's glyph range spans most of the line's extent.)
        var wordWidths: [CGFloat] = []
        wordWidths.reserveCapacity(words.count)
        for word in words {
            let w = sub.attributedSubstring(from: word).size().width
            // A word as wide as the measure wraps mid-word - no gap model can place that; leave the
            // paragraph on its greedy breaks.
            guard w < width - 1 else { return }
            wordWidths.append(w)
        }
        // A gap's advance is its font's space plus the tracking already sitting on it (the page-wide
        // loosening) - a cache lookup and an attribute read, no typesetting. Measuring every gap in
        // context (word-gap-word pairs) came out identical to this sum on the shipped faces, so the
        // cheap model IS the accurate one; whatever in-context drift remains is the probe loop's job.
        var gapWidths: [CGFloat] = []
        // What each gap can GIVE when its line is tightened to hold an ayah's number: everything
        // above `squeezeFloor` of its font's bare space (the page-wide loosening on it included).
        var gapGives: [CGFloat] = []
        gapWidths.reserveCapacity(gaps.count)
        gapGives.reserveCapacity(gaps.count)
        for gap in gaps {
            var advance: CGFloat = 0
            var bare: CGFloat = 0
            for c in gap.location..<NSMaxRange(gap) {
                let font = (sub.attribute(.font, at: c, effectiveRange: nil) as? UIFont)
                    ?? UIFont.systemFont(ofSize: UIFont.systemFontSize)
                let tracking = (sub.attribute(.tracking, at: c, effectiveRange: nil) as? CGFloat) ?? 0
                let own = spaceAdvance(font)
                bare += own
                advance += own + tracking
            }
            gapWidths.append(advance)
            gapGives.append(max(advance - bare * squeezeFloor, 0))
        }

        // Prefix sums, so any candidate line's natural width is O(1).
        var prefixWord = [CGFloat](repeating: 0, count: words.count + 1)
        for k in 0..<words.count { prefixWord[k + 1] = prefixWord[k] + wordWidths[k] }
        var prefixGap = [CGFloat](repeating: 0, count: words.count)
        var prefixGive = [CGFloat](repeating: 0, count: words.count)
        for k in 1..<words.count {
            prefixGap[k] = prefixGap[k - 1] + gapWidths[k - 1]
            prefixGive[k] = prefixGive[k - 1] + gapGives[k - 1]
        }
        /// Natural (unwidened) width of a line holding words `a...b`.
        func natural(_ a: Int, _ b: Int) -> CGFloat {
            prefixWord[b + 1] - prefixWord[a] + (prefixGap[b] - prefixGap[a])
        }
        /// What the gaps of a line holding words `a...b` can give up between them.
        func give(_ a: Int, _ b: Int) -> CGFloat { prefixGive[b] - prefixGive[a] }
        // How far short of the measure a forced line is filled (or a tightened one closed up): the
        // headroom that absorbs any advance-rounding disagreement with TextKit.
        let forceHeadroom: CGFloat = 2.0

        // A two-line paragraph (a surah's short tail on the page) reads best print-style, not evened
        // out: evening spreads BOTH lines' gaps wide - the same segment could read tight in one
        // riwayah and "exploded" in another whose slightly different word widths flipped the model's
        // optimum. Keep the first line as full as it fits, moving down only what the closing line
        // needs to hold something worth stretching (about a quarter measure of natural content -
        // greedy alone could strand a lone ayah marker at the margin). Longer paragraphs keep the
        // balancing model; across many lines the even spread is what makes the page look uniform.
        var overrideStarts: [Int]?
        if lineCount == 2 {
            // Fullest first line whose closing line still holds at least TWO tokens - one word plus
            // the ayah marker at minimum. That is the greedy (print-style) break in almost every
            // case; it only shifts a word down when greedy would strand the marker alone.
            var k = n - 1
            while k >= 2 {
                if natural(0, k - 1) <= width, n - k >= 2, mayEnd(k - 1) {
                    overrideStarts = [0, k]
                    break
                }
                k -= 1
            }
            guard var printStyle = overrideStarts else { return }
            // The closing line would open with an ayah's last word and its number: keep the pair on
            // the first line instead when tightening it can (the number rule's preferred half), as
            // long as the closing line still has words of its own.
            let carried = printStyle[1]
            if carried < n - 1, !breakable[carried], n - (carried + 2) >= 2, mayEnd(carried + 1),
               natural(0, carried + 1) - (width - forceHeadroom) <= give(0, carried + 1) {
                printStyle = [0, carried + 2]
                overrideStarts = printStyle
            }
            // Print-style only while the closing line still reads as a SET line. A short surah tail
            // (al-Kawthar's lone closing word plus its marker) left the closing line one word and its
            // marker, and the top-up then stretched that pair across the whole measure - a single
            // enormous gap, the exact unevenness this pass exists to remove. The limit is FONT-relative
            // (like the page-wide tracking ceiling), not measure-relative: whether a gap reads as a set
            // line depends on its size against the type, and a measure-relative cut both re-admitted
            // huge gaps on wide (iPad) measures and flipped fine print-style paragraphs to the balanced
            // model at large type on narrow ones. Roughly: more than ~1.25em of top-up per gap reads
            // as a hole, not a gap - hand the paragraph to the DP and both lines spread evenly.
            let tail = printStyle[1]
            let tailGaps = CGFloat(max(n - 1 - tail, 1))
            if max(width - 1 - natural(tail, n - 1), 0) / tailGaps > bodySize * 1.25 {
                overrideStarts = nil
            }
        }

        // What tightening costs against stretching, point for point of per-gap change: a line closed
        // up by a point reads worse than one opened by a point, so the program reaches for the squeeze
        // only where it keeps a number with its word.
        let squeezeWeight: CGFloat = 2
        // What carrying an ayah's last word down with its number costs when the word alone had room on
        // the line above: half an em of stretch on every gap of a line. High enough that a squeeze
        // within `squeezeFloor` always wins, finite so the carry stays the fallback.
        let carryPenalty = (bodySize * 0.5) * (bodySize * 0.5)

        /// The dynamic program: minimal summed squared per-gap change over every way to set the first
        /// `j` words in `k` lines. A line is admissible when it FITS (natural width within the measure).
        /// There is no upper cap on the widening: every line gets stretched to the margin regardless, so
        /// the objective's whole job is to spread the sparseness as evenly as the words allow instead of
        /// leaving it piled on the closing line. With `squeeze`, a line that closes on an ayah's number
        /// may also run over the measure by what its gaps can give. Nil when no setting exists (a
        /// single word that cannot share a line): the paragraph keeps its greedy breaks.
        func solve(squeeze: Bool) -> [Int]? {
            let columns = n + 1
            let unreachable = CGFloat.greatestFiniteMagnitude
            var cost = [CGFloat](repeating: unreachable, count: (lineCount + 1) * columns)
            var parent = [Int](repeating: 0, count: (lineCount + 1) * columns)
            cost[0] = 0
            for k in 1...lineCount {
                // Leave at least one word for every line still to come, and one for every line before.
                // A line never ends on a word the glue ties to the number after it.
                for j in k...(n - (lineCount - k)) where mayEnd(j - 1) {
                    var a = j - 1
                    while a >= k - 1 {
                        let lineNatural = natural(a, j - 1)
                        var tighten: CGFloat = 0
                        // Admit lines up to the FULL measure, not the top-up's 1pt guard: greedy lines sit
                        // flush against it, and refusing them over a sub-point model disagreement declared
                        // perfectly settable paragraphs unsolvable. The verification relayout is the
                        // arbiter of whether a chosen break truly holds.
                        if lineNatural > width {
                            // Over the measure: only a line that closes on an ayah's number may be
                            // tightened to hold it, and only as far as its gaps can give. Growing the
                            // line only overfills it further, so the scan stops here either way.
                            guard squeeze, isNumber(j - 1) else { break }
                            let over = lineNatural - (width - forceHeadroom)
                            guard over <= give(a, j - 1) else { break }
                            tighten = over / CGFloat(max(j - 1 - a, 1))
                        }
                        // A line holding a single token has no gap to stretch: it can never reach
                        // the full measure, so it is not admissible (step #1: every line fills the
                        // whole space, no more, no less).
                        if j - a < 2 { a -= 1; continue }
                        let before = cost[(k - 1) * columns + a]
                        if before < unreachable {
                            var candidate = before
                            if tighten > 0 {
                                candidate += (tighten * squeezeWeight) * (tighten * squeezeWeight)
                            } else {
                                let gapCount = j - 1 - a
                                // What the top-up will widen each gap by once the line is stretched to the margin.
                                let widen = max(width - 1 - lineNatural, 0) / CGFloat(max(gapCount, 1))
                                candidate += widen * widen
                            }
                            // The next line would open with an ayah's last word and its number although
                            // the word had room here: the fallback, priced so the squeeze comes first.
                            if j < n - 1, !breakable[j], natural(a, j) <= width { candidate += carryPenalty }
                            if candidate < cost[k * columns + j] {
                                cost[k * columns + j] = candidate
                                parent[k * columns + j] = a
                            }
                        }
                        a -= 1
                    }
                }
            }
            guard cost[lineCount * columns + n] < unreachable else { return nil }

            var starts = [Int](repeating: 0, count: lineCount)
            var wordEnd = n
            var lineIndex = lineCount
            while lineIndex > 0 {
                let a = parent[lineIndex * columns + wordEnd]
                starts[lineIndex - 1] = a
                wordEnd = a
                lineIndex -= 1
            }
            return starts
        }

        let baseTracking: [CGFloat] = gaps.map {
            (sub.attribute(.tracking, at: $0.location, effectiveRange: nil) as? CGFloat) ?? 0
        }
        // Absolute values (base + extra), so successive attempts overwrite instead of accumulating;
        // the extra goes on the gap run's FIRST character only - one advance bump per gap, exactly
        // what the model counted.
        func writeToStorage(_ writes: [(gap: Int, extra: CGFloat)]) {
            stack.storage.beginEditing()
            for g in gaps.indices {
                stack.storage.addAttribute(.tracking, value: baseTracking[g],
                                           range: NSRange(location: gaps[g].location, length: 1))
            }
            for write in writes {
                stack.storage.addAttribute(.tracking, value: baseTracking[write.gap] + write.extra,
                                           range: NSRange(location: gaps[write.gap].location, length: 1))
            }
            stack.storage.endEditing()
            manager.ensureLayout(for: stack.container)
        }

        /// Forces `target`'s breaks and returns the per-gap extras that hold them, or nil when no
        /// setting of the gaps makes TextKit break there.
        ///
        /// Each line (except the last, which is the top-up's) is filled to just short of the
        /// measure, so no following word can still fit on it; a line the program set OVER the measure
        /// (tightened to hold an ayah's number, the closing line included) has its gaps closed up to
        /// the same mark instead. The headroom absorbs any advance-rounding disagreement with TextKit
        /// while staying far narrower than any word; the surcharge absorbs everything bigger.
        ///
        /// Probe with feedback. A line that comes back broken one word EARLY is truly wider in-context
        /// than any standalone measurement of it (ayah markers and bidi digit runs lay out wider inside
        /// a line than they measure alone), so that line earns a width surcharge (its fill backs off)
        /// and the probe repeats. Backing off never costs fullness: the `spaceJustified` top-up works
        /// from the line's real laid-out slack, so a backed-off line still ends flush at the margin.
        func force(_ target: [Int]) -> [(gap: Int, extra: CGFloat)]? {
            var surcharge = [CGFloat](repeating: 0, count: lineCount)
            for _ in 0..<8 {
                var writes: [(gap: Int, extra: CGFloat)] = []
                for line in 0..<lineCount {
                    let a = target[line]
                    let b = (line + 1 < lineCount ? target[line + 1] : n) - 1
                    guard b > a else { continue }
                    let lineNatural = natural(a, b)
                    let extra = (width - forceHeadroom - lineNatural - surcharge[line]) / CGFloat(b - a)
                    if lineNatural > width {
                        // Tightened to hold an ayah's number: never past what the gaps can give (a
                        // probe's surcharge may ask a little more of them than the model did).
                        guard -extra * CGFloat(b - a) <= give(a, b) + 6 else { return nil }
                    } else {
                        // The closing line is the top-up's; a line already jammed against the measure
                        // holds its break by itself.
                        guard line + 1 < lineCount, extra > 0 else { continue }
                    }
                    for g in a..<b { writes.append((gap: g, extra: extra)) }
                }
                writeToStorage(writes)
                guard let got = lineStartWords() else { return nil }
                if got == target { return writes }
                // The first line START that diverges names the line above it as the mis-filled one.
                if let i = (1..<min(got.count, lineCount)).first(where: { got[$0] != target[$0] }) {
                    if got[i] < target[i] {
                        // Broke early: the line is wider than measured. Double the surcharge each round so a
                        // large in-context divergence converges in a few probes (a tightened line has
                        // little left to give, so it steps finer).
                        let tightened = natural(target[i - 1], target[i] - 1) > width
                        surcharge[i - 1] += max(surcharge[i - 1], tightened ? 3 : 8)
                    } else {
                        // The next word came back UP: the line lays out NARROWER in context than its words
                        // measure standalone, so its fill has to reach PAST the nominal measure: let the
                        // surcharge go negative rather than give up. (Giving up here reverted the whole
                        // paragraph to greedy breaks, the stranded two-word closing line stretched across
                        // the full measure, the exact unevenness this pass exists to remove, and it hit
                        // precisely the riwayat whose glyph metrics drift most from Hafs's.) The relayout
                        // check above stays the arbiter, and the 8-round cap bounds any oscillation.
                        surcharge[i - 1] -= 4
                    }
                } else if got.count > lineCount, natural(target[lineCount - 1], n - 1) > width {
                    // Every start agrees and there is a line too many: the tightened closing line ran over.
                    surcharge[lineCount - 1] += max(surcharge[lineCount - 1], 3)
                } else {
                    return nil
                }
            }
            return nil
        }

        // The breaks to force: the two-line print style when it applies; otherwise the program's,
        // first with the squeeze and, should TextKit refuse those breaks, without it.
        var winning: [(gap: Int, extra: CGFloat)]?
        var wrote = false
        if let forced = overrideStarts {
            // Greedy already is the print style: nothing to force, the top-up alone finishes the page.
            guard forced != greedyStarts else { return }
            wrote = true
            winning = force(forced)
        } else {
            var tried: [Int]?
            for squeeze in [true, false] {
                guard let starts = solve(squeeze: squeeze), starts != tried else { continue }
                tried = starts
                // Greedy already optimal: nothing to force, the top-up alone finishes the page.
                if starts == greedyStarts { break }
                wrote = true
                if let writes = force(starts) {
                    winning = writes
                    break
                }
            }
        }
        guard let winning else {
            // Back to the greedy layout for any later paragraph in this segment.
            if wrote { writeToStorage([]) }
            return
        }

        // Commit to the page text with the same absolute values the verified layout used.
        for write in winning {
            pageText.addAttribute(.tracking, value: baseTracking[write.gap] + write.extra,
                                  range: NSRange(location: segment.location + gaps[write.gap].location, length: 1))
        }
    }

    private func height(of text: NSAttributedString, width: CGFloat) -> CGFloat {
        ceil(text.boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        ).height)
    }

    /// Rendered height of the page at `size` and `width`. Colours don't affect layout, so the cheaper plain
    /// string is measured.
    func measuredHeight(size: CGFloat, width: CGFloat, extraLineSpacing: CGFloat = 0) -> CGFloat {
        height(of: attributed(size: size, colored: false, extraLineSpacing: extraLineSpacing,
                              planWidth: width).text, width: width)
    }

    /// The height an already-composed page actually lays out to, measured with the SAME TextKit stack the
    /// `UITextView` uses (a real `NSLayoutManager`, `lineFragmentPadding = 0`), rather than with
    /// `boundingRect`. The two disagree on justified right-to-left text that mixes fonts, and the text view
    /// clips anything past the height it was given - so this is what stops a dense page from silently losing
    /// its last line.
    static func layoutHeight(of text: NSAttributedString, width: CGFloat) -> CGFloat {
        // Bound as a whole: NSLayoutManager does not retain its NSTextStorage.
        let stack = layoutStack(for: text, width: width)
        return ceil(stack.manager.usedRect(for: stack.container).height)
    }

    /// How many lines the page wraps into at `size`. Needed to spread leftover height across the gaps between
    /// lines - see `MushafPageRenderCache`.
    func lineCount(size: CGFloat, width: CGFloat, tracking: CGFloat = 0) -> Int {
        let text = NSMutableAttributedString(
            attributedString: attributed(size: size, colored: false, planWidth: width).text)
        if tracking > 0 { Self.addSpaceTracking(tracking, to: text) }
        // Bound as a whole: NSLayoutManager does not retain its NSTextStorage.
        let stack = Self.layoutStack(for: text, width: width)
        let manager = stack.manager

        var lines = 0
        var glyph = 0
        while glyph < manager.numberOfGlyphs {
            var lineRange = NSRange()
            manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &lineRange)
            glyph = NSMaxRange(lineRange)
            lines += 1
        }
        return lines
    }

    // MARK: Print-matched lines

    /// UTF-16 offsets at which each space-separated token of an ayah's composed text starts.
    static func tokenStarts(in string: NSString) -> [Int] {
        var starts: [Int] = []
        var inToken = false
        for i in 0..<string.length {
            let isSpace = string.character(at: i) == 0x20
            if !isSpace, !inToken { starts.append(i) }
            inToken = !isSpace
        }
        return starts
    }

    /// Turns each collected break character (always a word gap's space) into a LINE SEPARATOR
    /// (U+2028): TextKit breaks the line there but the segment stays ONE paragraph, so line
    /// spacing, the pinned line boxes, the forced baselines, the hit-test ranges and the
    /// justification all behave exactly as on a soft wrap - the character count never changes.
    /// Lines the print leaves short are tagged `mushafNaturalLine` so the margin top-up skips them.
    static func applyPrintBreaks(to text: NSMutableAttributedString, breaks: [(position: Int, full: Bool)],
                                 segment: NSRange, firstLineFull: Bool, closingComplete: Bool) {
        let string = text.string as NSString
        let sorted = breaks.filter { $0.position >= segment.location && $0.position < NSMaxRange(segment)
                                     && string.character(at: $0.position) == 0x20 }
                           .sorted { $0.position < $1.position }
        var lineStart = segment.location
        var lineFull = firstLineFull
        var lines: [(range: NSRange, full: Bool)] = []
        for brk in sorted {
            guard brk.position > lineStart else { continue }
            text.replaceCharacters(in: NSRange(location: brk.position, length: 1), with: "\u{2028}")
            lines.append((NSRange(location: lineStart, length: brk.position - lineStart), lineFull))
            lineStart = brk.position + 1
            lineFull = brk.full
        }
        lines.append((NSRange(location: lineStart, length: max(NSMaxRange(segment) - lineStart, 0)),
                      lineFull && closingComplete))
        for line in lines where !line.full && line.range.length > 0 {
            text.addAttribute(.mushafNaturalLine, value: true, range: line.range)
        }
    }

    /// Whether every printed line holds as ONE laid-out line: a right-aligned (body) fragment may
    /// only open at its paragraph's start or right after a line separator - anywhere else means a
    /// printed line was too wide for the measure at this size and wrapped.
    static func printLinesHold(text: NSAttributedString,
                               stack: (storage: NSTextStorage, manager: NSLayoutManager, container: NSTextContainer)) -> Bool {
        let manager = stack.manager
        let string = text.string as NSString
        var glyph = 0
        while glyph < manager.numberOfGlyphs {
            var lineGlyphRange = NSRange()
            manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &lineGlyphRange)
            let charRange = manager.characterRange(forGlyphRange: lineGlyphRange, actualGlyphRange: nil)
            glyph = NSMaxRange(lineGlyphRange)
            guard charRange.length > 0, charRange.location > 0,
                  let style = text.attribute(.paragraphStyle, at: charRange.location, effectiveRange: nil) as? NSParagraphStyle,
                  style.alignment == .right else { continue }
            let before = string.character(at: charRange.location - 1)
            if before != 0x2028, before != 0x0A { return false }
        }
        return true
    }

    /// The widest printed line's natural width in a composed page, each line measured as the single run it is.
    static func widestPrintLine(in text: NSAttributedString) -> CGFloat {
        let string = text.string as NSString
        var widest: CGFloat = 0
        var cursor = 0
        while cursor < string.length {
            let paragraph = string.paragraphRange(for: NSRange(location: cursor, length: 0))
            cursor = max(NSMaxRange(paragraph), cursor + 1)
            guard paragraph.length > 0,
                  let style = text.attribute(.paragraphStyle, at: paragraph.location, effectiveRange: nil) as? NSParagraphStyle,
                  style.alignment == .right else { continue }
            var lineStart = paragraph.location
            for i in paragraph.location...NSMaxRange(paragraph) {
                let atEnd = i == NSMaxRange(paragraph)
                if atEnd || string.character(at: i) == 0x2028 {
                    var end = i
                    while end > lineStart, let scalar = Unicode.Scalar(string.character(at: end - 1)),
                          CharacterSet.whitespacesAndNewlines.contains(scalar) { end -= 1 }
                    if end > lineStart {
                        widest = max(widest, text.attributedSubstring(from: NSRange(location: lineStart, length: end - lineStart)).size().width)
                    }
                    lineStart = i + 1
                }
            }
        }
        return widest
    }

    #if DEBUG
    /// Layout passes spent by `printFittedSize`, for the audit's cost line (the fit is the prewarm's
    /// whole bill: a page composes and lays out once per pass).
    nonisolated(unsafe) static var printFitLayouts = 0
    #endif

    /// The fit for a print-matched page: the largest size at which the page's height fits the
    /// budget AND every printed line still holds as one line. Widths scale linearly with the size,
    /// so the widest line measured once at a reference size caps the search from above; the layout
    /// at that cap then either holds (the phone's usual case: done in two passes) or overflows the
    /// height, and since heights scale linearly too once every line holds, its ratio gives the
    /// height-bound size directly (the tablet's, and the 15-line prints' on a phone). Only when the
    /// real layout misses those estimates by a hair (markers and digit runs can set wider in context
    /// than they measure; headings don't scale exactly) does a search run, over the band just under
    /// the estimate - the old whole-range search paid fourteen passes on every height-bound page.
    private func printFittedSize(availableWidth: CGFloat, availableHeight: CGFloat) -> CGFloat {
        let floor: CGFloat = 9
        let reference: CGFloat = 20
        func rounded(_ size: CGFloat) -> CGFloat { (size * 100).rounded(.down) / 100 }
        func layout(_ size: CGFloat) -> (holds: Bool, height: CGFloat) {
            #if DEBUG
            Self.printFitLayouts += 1
            #endif
            let text = attributed(size: size, colored: false).text
            let stack = Self.layoutStack(for: text, width: availableWidth)
            let height = ceil(stack.manager.usedRect(for: stack.container).height)
            return (Self.printLinesHold(text: text, stack: stack), height)
        }
        func fits(_ size: CGFloat) -> Bool {
            let laid = layout(size)
            return laid.holds && laid.height <= availableHeight
        }

        var cap = fitCeiling
        let widest = Self.widestPrintLine(in: attributed(size: reference, colored: false).text)
        if widest > 0 {
            cap = min(cap, reference * (availableWidth - 2) / widest * 0.99)
        }
        cap = max(cap, floor)

        var hi = cap
        let atCap = layout(cap)
        if atCap.holds {
            if atCap.height <= availableHeight { return rounded(cap) }
            // Every line holds at the cap and only the height overflows: scale straight to it.
            hi = max(cap * availableHeight / atCap.height * 0.995, floor)
            if fits(hi) { return rounded(hi) }
        }
        // The estimate missed by a hair: search the band just under it, and the whole range only
        // if even that band's floor fails (never seen; kept so the fit can't return an overflow).
        var lo = max(hi * 0.85, floor)
        if !fits(lo) { lo = floor }
        for _ in 0..<8 {
            let mid = (lo + hi) / 2
            if fits(mid) { lo = mid } else { hi = mid }
        }
        return rounded(lo)
    }

    /// The largest size a mushaf page can be set at without overflowing.
    ///
    /// Practically UNCAPPED (user rule, restated hard: "MAXIMIZE the Arabic font, even for a 0.01pt
    /// difference - number one priority"). The old `min(fontSize * 2.5, 64)` ceiling existed so a short
    /// page wouldn't blow up; the height budget itself bounds every real page, so the only cap kept is
    /// an absurdity guard far above anything a phone page can actually fit.
    private var fitCeiling: CGFloat { 120 }

    /// The font size the page renders at. With "Fit Page to Screen" on, the page takes up as much of the height
    /// as it can WITHOUT overflowing - it grows into empty space as readily as it shrinks out of an overflow.
    /// (It used to search only *downwards* from the user's chosen size, so a page that had room to spare simply
    /// kept the small size and left the rest of the screen empty.) With the setting off, the chosen size stands.
    /// Adds `t` points of advance to every word gap in the running (right-aligned) text - headings and the
    /// centered opening spread keep their natural setting. The same targeting `spaceJustified` uses, so the
    /// two passes compose: this one loosens the whole page, that one tops each line up to the exact margin.
    static func addSpaceTracking(_ t: CGFloat, to text: NSMutableAttributedString) {
        let string = text.string as NSString
        for i in 0..<string.length where string.character(at: i) == 0x20 {
            let style = text.attribute(.paragraphStyle, at: i, effectiveRange: nil) as? NSParagraphStyle
            guard style?.alignment == .right else { continue }
            let existing = (text.attribute(.tracking, at: i, effectiveRange: nil) as? CGFloat) ?? 0
            text.addAttribute(.tracking, value: existing + t, range: NSRange(location: i, length: 1))
        }
    }

    /// Real laid-out height of the page with `tracking` on its word gaps.
    func balancedLayoutHeight(size: CGFloat, width: CGFloat, tracking: CGFloat, extraLineSpacing: CGFloat = 0) -> CGFloat {
        ceil(balancedLayoutExtent(size: size, width: width, tracking: tracking, extraLineSpacing: extraLineSpacing))
    }

    /// `balancedLayoutHeight` before it is rounded up to a whole point. The fit works its line
    /// spacing out from this one: a rounded height hides up to a point of what the spacing did.
    func balancedLayoutExtent(size: CGFloat, width: CGFloat, tracking: CGFloat, extraLineSpacing: CGFloat = 0) -> CGFloat {
        let text = NSMutableAttributedString(
            attributedString: attributed(size: size, colored: false, extraLineSpacing: extraLineSpacing,
                                         planWidth: width).text
        )
        if tracking > 0 { Self.addSpaceTracking(tracking, to: text) }
        // Bound as a whole: NSLayoutManager does not retain its NSTextStorage.
        let stack = Self.layoutStack(for: text, width: width)
        return stack.manager.usedRect(for: stack.container).height
    }

    /// The page-wide word-gap loosening that fills the last line the way a real mushaf does. Fitting the font
    /// leaves the final line holding whatever words are left over - sometimes just two or three, which
    /// per-line justification could only stretch into a few enormous gaps. A typesetter fixes that by setting
    /// the WHOLE page a little looser, so each line carries one word fewer and the surplus cascades down into
    /// the last line. This finds the loosest such setting that still fits the height budget: word gaps grow
    /// uniformly, lines break earlier, the last line fills, and `spaceJustified` then tops every line up to
    /// the exact margins - moderate, even gaps everywhere instead of a sparse orphan line.
    func balancedSpaceTracking(size: CGFloat, width: CGFloat, budget: CGFloat) -> CGFloat {
        guard config.fitPage, !isEnglish, !usesSystemFont, !isOpeningSpread, !usesPrintLines else { return 0 }
        // A page with a section set to hold its lines (`segmentSettings`) is not loosened: the
        // loosening would land on its other sections alone, and on a short one a single word pushed
        // down is a whole new line to stretch (page 603: al-Masad's three lines became four, 1.3 em
        // between words). Such a page's leftover height goes to its leading instead.
        guard !segmentSettings(size: size, width: width).contains(where: { $0 != SegmentSetting() }) else { return 0 }

        // Compose the page ONCE at this size: every probe below varies only the word-gap tracking attribute,
        // so re-composing the whole attributed page per bisection step (9 full composes per fit, times every
        // page in a prewarm ring) was the single biggest slice of the fit cost. Copy the base and re-track.
        let base = attributed(size: size, colored: false, planWidth: width).text
        func heightWithTracking(_ tracking: CGFloat) -> CGFloat {
            let text = NSMutableAttributedString(attributedString: base)
            if tracking > 0 { Self.addSpaceTracking(tracking, to: text) }
            return Self.layoutHeight(of: text, width: width)
        }

        // A page missing less than a line and a half of fill reads best left tight: the line-spacing
        // settle and the centered band absorb the sliver. Cascading the whole page's word gaps to
        // chase a single line makes that page's setting visibly looser than its neighbours' (a hair
        // of per-riwayah text-width difference was enough to flip a page across this boundary).
        let natural = heightWithTracking(0)
        guard budget - natural >= lineBox(for: size) * 1.5 else { return 0 }

        // Loosening beyond this reads as broken setting, not justification. The old ceiling of 0.9x
        // the font size mattered on exactly the pages that hit it: non-Hafs riwayat hold the reader's
        // own size (`fitCeiling`), so any page their text leaves short by a few lines blew straight
        // past every reasonable value and landed at the ceiling - nearly a full em of extra advance
        // on EVERY word gap, the "huge word spacing" pages. At ~0.4x the gaps top out around two and
        // a half natural spaces - visibly loosened, still a set line; whatever height that can't
        // absorb stays as the quiet bottom band the centered layout and the line-spacing settle share.
        var lo: CGFloat = 0
        var hi = size * 0.4

        guard heightWithTracking(hi) > budget else { return hi }
        for _ in 0..<8 {
            let mid = (lo + hi) / 2
            if heightWithTracking(mid) <= budget {
                lo = mid
            } else {
                hi = mid
            }
        }
        return (lo * 20).rounded(.down) / 20
    }

    /// Where every line's baseline sits, measured from the top of its line fragment - the body face's own
    /// ascent, which is exactly where TextKit puts it on lines that contain only body text. Handed to the
    /// text view so ornament-carrying lines can't move it (see `MushafRenderedPage.baselineOffset`).
    /// When the line box is compressed (`lineBoxScale`), the baseline drops by half the overflow so the
    /// squeeze splits evenly between the ink above and below - each side leans into the neighbouring
    /// line's own air instead of one side taking the whole loss.
    func bodyBaselineOffset(size: CGFloat) -> CGFloat {
        let body = usesSystemFont ? UIFont.roundedSystemFont(ofSize: size) : arabicFont(size)
        let overflow = body.lineHeight - lineBox(for: size)
        return ceil(body.ascender - overflow / 2)
    }

    /// The fragment heights that count as "a running text line" - the pinned body box, alone or with the
    /// line spacing the paragraph adds, with a little tolerance for rounding. The baseline is forced only
    /// inside this band, so surah-heading lines (own smaller styles, natural heights) keep their own
    /// baselines instead of having the body's - which could sit below their whole fragment - imposed on them.
    func uniformLineFragmentBand(size: CGFloat, extraLineSpacing: CGFloat) -> ClosedRange<CGFloat> {
        let box = lineBox(for: size)
        let spacing = baseLineSpacing(for: size) + extraLineSpacing
        return (box - 2)...(box + spacing + 2)
    }

    func fittedSize(availableWidth: CGFloat, availableHeight: CGFloat) -> CGFloat {
        let base = config.fontSize
        guard config.fitPage, availableWidth > 1, availableHeight > 1 else { return base }

        let budget = availableHeight
        if usesPrintLines {
            return printFittedSize(availableWidth: availableWidth, availableHeight: budget)
        }

        // Binary-search on the fast `boundingRect` measurement, then ACCEPT on the real TextKit stack.
        // boundingRect and NSLayoutManager disagree by a few points on RTL text that mixes fonts, and every
        // point of disagreement used to be paid for twice: once as a slack constant reserved on every page
        // (shrinking pages that didn't need it - the "lost lines"), and once as clipping on the pages where
        // the constants weren't enough. Verifying the winner against the same layout the text view runs
        // makes the fit exact, so the slack constants are gone.
        let ceiling = fitCeiling
        var candidate = ceiling

        if measuredHeight(size: ceiling, width: availableWidth) > budget {
            // The floor is a legibility limit - a page that can't fit even at 9pt keeps 9pt and scrolls.
            var low: CGFloat = 9
            var high = ceiling
            // 14 iterations resolve the full 9…120 range to under 0.01pt - the user rule is that even a
            // hundredth of a point of font is worth taking.
            for _ in 0..<14 {
                let mid = (low + high) / 2
                if measuredHeight(size: mid, width: availableWidth) <= budget {
                    low = mid
                } else {
                    high = mid
                }
            }
            // Floored to a hundredth, not a half point: half a point of font across ~15 lines is a visibly
            // smaller page. Take every fraction we're entitled to.
            candidate = (low * 100).rounded(.down) / 100
        }

        // Exact acceptance: step down until the REAL layout fits. Usually zero or one step; bounded so a
        // pathological page degrades to the floor and scrolls rather than looping.
        while candidate > 9,
              Self.layoutHeight(of: attributed(size: candidate, colored: false, planWidth: availableWidth).text,
                                width: availableWidth) > budget {
            candidate = max(candidate - 0.5, 9)
        }

        // Then take back every fraction the coarse measurement gave away. `boundingRect` tends to
        // OVER-estimate against pinned line heights, so the search above settles small and the page wastes
        // its bottom - and stepping down can only ever shrink. Binary-search the REAL layout upward toward
        // the ceiling: the page ends at the biggest size that truly fits, down to the hundredth of a point
        // (14 iterations cover the full 9…120 range at that resolution - the maximize-font user rule).
        var lo = candidate
        var hi = ceiling
        if lo < hi {
            for _ in 0..<14 {
                let mid = (lo + hi) / 2
                if Self.layoutHeight(of: attributed(size: mid, colored: false, planWidth: availableWidth).text,
                                     width: availableWidth) <= budget {
                    lo = mid
                } else {
                    hi = mid
                }
            }
        }
        // Rounded down to the hundredth. A smaller size was always a shorter page until short
        // sections took sizes of their own (`segmentSettings`): a hair smaller can now set one a
        // step larger and the page a point taller (page 587 came out 0.7pt over its budget). Only
        // on such a page, the rounded size is laid out too, and the proven one kept if it does not fit.
        let rounded = (lo * 100).rounded(.down) / 100
        if rounded != lo,
           segmentSettings(size: rounded, width: availableWidth).contains(where: { $0 != SegmentSetting() }),
           Self.layoutHeight(of: attributed(size: rounded, colored: false, planWidth: availableWidth).text,
                             width: availableWidth) > budget {
            return lo
        }
        return rounded
    }
}

/// One page, composed and measured. Reference type so it can live in an `NSCache`.
final class MushafRenderedPage {
    let fontSize: CGFloat
    let text: NSAttributedString
    let ranges: [MushafAyahRange]
    /// Exact laid-out height - this IS the text view's frame.
    let height: CGFloat
    /// Distance from a line fragment's top to its baseline, derived from the BODY font. The text view forces
    /// this on every running-text line: the paragraph style already pins the line BOX height, but TextKit
    /// still derives the baseline's position within the box from the tallest font on the line - so lines
    /// carrying an Uthmani ayah ornament (deep descender) sat their text visibly higher than their neighbours.
    let baselineOffset: CGFloat
    /// The fragment heights the forced baseline applies to - running text lines only, not headings.
    let baselineBand: ClosedRange<CGFloat>
    /// Set on the print's line breaks (`MushafPageComposer.usesPrintLines`): the page view sits such a
    /// page at the top of the screen, like the printed page it mirrors, instead of centering it.
    let printMatched: Bool

    init(fontSize: CGFloat, text: NSAttributedString, ranges: [MushafAyahRange], height: CGFloat,
         baselineOffset: CGFloat, baselineBand: ClosedRange<CGFloat>, printMatched: Bool = false) {
        self.fontSize = fontSize
        self.text = text
        self.ranges = ranges
        self.height = height
        self.baselineOffset = baselineOffset
        self.baselineBand = baselineBand
        self.printMatched = printMatched
    }
}

/// Composing a page is expensive - fitting it alone measures the whole page up to nine times - and SwiftUI
/// re-evaluates a page's body on every swipe (its own, and its two neighbours'). Doing that work on the main
/// thread mid-gesture is what made paging stutter. Keyed by page + geometry + everything that changes what is
/// drawn, so a page is composed once and every later visit is a dictionary hit.
@MainActor
enum MushafPageRenderCache {
    private static let cache: NSCache<NSString, MushafRenderedPage> = {
        let c = NSCache<NSString, MushafRenderedPage>()
        // Room for the live pages plus a radius-5 prewarm ring on both sides of them without self-eviction,
        // still cheap in memory (a rendered page is one attributed string). NSCache sheds under pressure anyway.
        c.countLimit = 48
        return c
    }()

    #if DEBUG
    /// "p13[2:84-88]": the page number with the surah:ayah span it carries, so a trace line shows
    /// WHICH pagination a page came from, not just its number.
    nonisolated static func traceLabel(_ page: MushafPage) -> String {
        "p\(page.page)[\(page.contentSpan)]"
    }
    /// "-pageFitLog" (the flag `MushafPageContent.logFit` reads too): one line per fit-pipeline event
    /// in the system log - geometry changes, ring sweeps, render requests, lane starts and landings,
    /// and every stale fallback served - so a "wrong size after a turn" report can be read off the
    /// sequence (`log show --predicate 'eventMessage CONTAINS "FITTRACE"'`) instead of guessed at.
    nonisolated private static let fitTraceEnabled = ProcessInfo.processInfo.arguments.contains("-pageFitLog")
    /// Main-actor callers; the message is built only when the flag is on.
    static func fitTrace(_ message: @autoclosure () -> String) {
        guard fitTraceEnabled else { return }
        NSLog("FITTRACE %@", message())
    }
    /// Fit-lane callers (off main): the message must not touch main-actor state.
    nonisolated static func fitTraceLane(_ message: @autoclosure () -> String) {
        guard fitTraceEnabled else { return }
        NSLog("FITTRACE %@", message())
    }
    /// "-slowFits <ms>": every fit on a lane takes this much longer. The Mac behind a simulator fits a
    /// page several times faster than a phone does under load or in Low Power Mode, so a run of page
    /// turns never outruns the ring there and the cold paths go unseen.
    nonisolated private static let debugSlowFitSeconds: TimeInterval = {
        let args = ProcessInfo.processInfo.arguments
        guard let flag = args.firstIndex(of: "-slowFits"), args.indices.contains(flag + 1),
              let ms = Double(args[flag + 1]) else { return 0 }
        return max(ms, 0) / 1000
    }()

    /// What memory pressure does on a phone, for the reader's script (`-pageTurnScript "memwarn@t"`):
    /// the cache empties itself, and the warning drops the fallback renders (`purgeFallbackRenders`).
    static func debugSimulateMemoryPressure() {
        debugEmptyCache()
        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification,
                                        object: UIApplication.shared)
    }

    /// The cache shedding everything it holds, as it does by itself under pressure (and for the tests).
    static func debugEmptyCache() {
        cache.removeAllObjects()
    }
    #else
    @inline(__always) static func fitTrace(_ message: @autoclosure () -> String) {}
    @inline(__always) nonisolated static func fitTraceLane(_ message: @autoclosure () -> String) {}
    /// The trace messages are autoclosures, so their `traceLabel(page)` calls are still type-checked in
    /// Release even though the stubs above never evaluate them: without this stub a Release build (an
    /// Xcode Cloud archive) failed on every fit-trace line (2026-09-16).
    @inline(__always) nonisolated static func traceLabel(_ page: MushafPage) -> String { "" }
    #endif

    /// Everything that changes the rendering but isn't the page or the geometry. Memoized on the
    /// main thread until the next Settings publish (`mushafSignatureCache`, Phase 5 step 5): every
    /// mounted page rebuilt this from ~20 defaults reads on every publish.
    private static var settingsSignature: String {
        let s = Settings.shared
        if Thread.isMainThread, let cached = s.mushafSignatureCache { return cached }
        let signature = computeSettingsSignature(s)
        if Thread.isMainThread { s.mushafSignatureCache = signature }
        return signature
    }

    private static func computeSettingsSignature(_ s: Settings) -> String {
        return [
            s.fontArabic,
            // Was missing: `fontArabic` is only the reader's PICK (Uthmani/IndoPak/Basic) - which of the two
            // Uthmani faces actually draws the page is decided by the script style on top of it. Without this
            // the key never moved when Automatic -> Maghribi did, so every composed page kept its old face and
            // the setting looked dead. It appeared to work only when the riwayah changed too, because THAT
            // moved `displayQiraahForArabic` below and busted the key as a side effect.
            s.arabicScriptStyle.rawValue,
            // Full precision, matching the CGFloat the composer actually fits with (and the list-mode
            // signature). Truncating to Int would collide two fractional sizes onto one cache key.
            "\(s.fontArabicSize)",
            s.displayQiraahForArabic ?? "Hafs",
            MushafPagination.betaMark(s.displayQiraahForArabic),
            s.showTajweedColors ? "t" : "-",
            // Per-category tajweed visibility. The master switch alone meant toggling a single legend
            // category kept serving already-composed pages with the old colors until cache eviction.
            s.tajweedCategoryVisibilitySignature,
            s.riwayahTajweedHiddenRules,
            // Toggling "Highlight Allah" repaints the composed page (red divine names), so it keys the cache.
            s.highlightAllahNames ? "h" : "-",
            s.showArabicText ? "a" : "-",
            s.cleanArabicText ? "c" : "-",
            // Was missing: toggling "Hide Arabic Dots" did not change the key, so every already-composed page
            // kept serving its dotted text until the 24-entry cache happened to evict it.
            s.removeArabicDots ? "d" : "-",
            // The numbers' digits change the text (and the brackets its widths).
            s.westernAyahNumbers ? "w" : "-",
            // The hamzat al-wasl notation the composer splices in (`MushafComposeConfig.waslSign`), the
            // RESOLVED one (the Warsh face keeps the print's dot whatever the picker says). Missing, a
            // switch of the picker kept serving every composed page in the old notation while pages
            // composed afterwards took the new one; the fit numbers (`metricsKey`) already carried it.
            s.waslSign(for: s.displayQiraahForArabic).rawValue,
            s.beginnerMode ? "b" : "-",
            s.mushafFitPage ? "f" : "-",
            s.mushafPageLanguage,
            // Which text a page in another language is set in: changing it, or its arrival, recomposes.
            s.mushafPageLanguage == MushafPageLanguage.translation.rawValue ? s.quranTranslationStamp : "",
            s.accentColor.rawValue,
            s.customAccentColorHex,
        ].joined(separator: "|")
    }

    /// The geometry the visible page was last laid out at, so neighbouring pages can be composed ahead of time
    /// without a `GeometryReader` of their own. Persisted so the NEXT launch can prewarm the last-read pages
    /// before the reader has ever been on screen - but only while it is a PLAIN band (`lastGeometryIsPlain`):
    /// the reader opens plain, so a band the mini player, the find bar, a fold or select mode had shrunk
    /// is exactly what the first render will NOT ask for, and a prewarm fitted to it stood in for the
    /// first page at the wrong size (2026-10-20). Geometry otherwise only changes on rotation or a new
    /// device, so the persisted value is almost always exactly what the first render asks for (and when
    /// it isn't, the misses were composed off-main and simply go unused - `nearestRendered` never serves
    /// a render for a band no page was shown at).
    private static var lastGeometry: (width: CGFloat, height: CGFloat)? {
        didSet {
            guard let g = lastGeometry, g != (oldValue ?? (0, 0)) else { return }
            fitTrace("GEO \(Int(g.width.rounded()))x\(Int(g.height.rounded())) was \(oldValue.map { "\(Int($0.width.rounded()))x\(Int($0.height.rounded()))" } ?? "nil") plain=\(lastGeometryIsPlain ? 1 : 0)")
            // Rotation / iPad split-resize / the bottom bars folding: every page in the prewarm ring
            // was fitted for the OLD geometry, so the first swipe in each direction landed on a cold
            // spinner (or the stale fallback). Re-warm the ring - but DEBOUNCED to the value that holds
            // still. An animated chrome fold sweeps the height through transient values frame by frame,
            // and sweeping the ring per transient didn't just churn the generation counter: a transient
            // fit that had already STARTED ran to completion and overwrote `latestByPage` with a render
            // fitted to a height the page never rests at, and THAT is what `nearestRendered` served on
            // the next swipe - the "bars are collapsed but the incoming page shows up sized for
            // uncollapsed, then grows" flash. Only a geometry that has held still for a beat may sweep.
            //
            // The persisted copy is written from the SAME settled beat, never here. This setter used to
            // run inside a page's body (`renderedIfAvailable`), and a UserDefaults write inside a render
            // pass is a SwiftUI publish: every `@AppStorage` inside `Settings` re-publishes the whole
            // object on any defaults change. With two pages mounted a point apart in height (the
            // departure page and the landing page of a far jump, mid-slide) the geometry flipped on
            // every pass, each flip wrote, each write re-rendered both pages, and the render loop never
            // returned: 100% CPU, frozen chrome, the watchdog kill behind "Go to 20:6 crashed"
            // (Abu, 2026-09-22; reproduced with idb taps, traced with `-publishStacks`).
            let hadPrevious = oldValue != nil
            geometrySettleWork?.cancel()
            let work = DispatchWorkItem {
                persistGeometryIfPlain()
                guard hadPrevious, let context = lastPrewarmContext else { return }
                // Center included: a geometry change makes the VISIBLE page cold too, and its refit
                // must lead the ring, not trail it.
                prewarm(pages: context.pages, around: context.index, includeCenter: true)
            }
            geometrySettleWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
            // And the book's fit numbers for this band, once the reader has stayed in it a while
            // (`prewarmBookMetrics`): reading folded, or under the mini player, is a band of its own.
            bookSweepWork?.cancel()
            let sweep = DispatchWorkItem {
                guard hadPrevious else { return }
                Task { await prewarmBookMetrics() }
            }
            bookSweepWork = sweep
            DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: sweep)
        }
    }

    /// The pending settled-geometry ring sweep; every geometry change supersedes the last.
    private static var geometrySettleWork: DispatchWorkItem?

    /// What the most recent prewarm sweep covered, so a geometry change can re-run it unprompted.
    private static var lastPrewarmContext: (pages: [MushafPage], index: Int)?

    /// The geometry the next render will ask for. Callers composing PREDICTIVE fits snapshot this before
    /// transient chrome (the jump picker) shrinks the live geometry - the fits must match the height the
    /// page returns to once that chrome closes, or every predictive warm lands one refit short.
    static var currentGeometry: (width: CGFloat, height: CGFloat)? { lastGeometry }

    /// The band ONE page gets from the reader's pager, as the reader lays it out (`SurahPageReader
    /// .updatePagerSize`): the one source of the geometry the visible page asks for. A mid-transition
    /// collapsed frame never becomes the prewarm seed - a ring swept at degenerate geometry is 10+
    /// wasted (or wedging) fits on the serial lane.
    ///
    /// Taken once the band has held still for a beat, not on every report (2026-09-23). The reader
    /// reports each height an animated chrome change sweeps through, and opening the reader lays the
    /// pager out at 749 and then 728 pt before the bars mount and settle it at 529. Taken at once,
    /// those passing heights seeded the reader's own opening sweeps: two rings of eight fits for pages
    /// no one would see at those sizes, on every open, each landing with a main-thread compose while
    /// the push was still animating (measured on the 17 Pro simulator). A launch straight into the
    /// reader can report before `prewarmAtLaunch` has run, so the persisted geometry is the baseline
    /// then too; only with nothing known at all (a first launch) is the first report taken at once.
    static func noteVisibleGeometry(band: CGSize, plain: Bool) {
        let text = MushafPageContent.textGeometry(in: band)
        guard !isDegenerate(width: text.width, height: text.height) else { return }
        reportedGeometry = text
        visibleGeometryWork?.cancel()
        visibleGeometryWork = nil
        if lastGeometry == nil { lastGeometry = persistedGeometry }
        guard let last = lastGeometry else {
            lastGeometryIsPlain = plain
            lastGeometry = text
            return
        }
        guard last != text else {
            // The same band, reported plain now (the chrome that shrank it left without moving the
            // band): it may be persisted after all. Deferred like the settle write, never inline.
            if plain, !lastGeometryIsPlain {
                lastGeometryIsPlain = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { persistGeometryIfPlain() }
            }
            return
        }
        let work = DispatchWorkItem {
            lastGeometryIsPlain = plain
            lastGeometry = text
        }
        visibleGeometryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
    }

    /// Whether `lastGeometry` is a PLAIN band (no mini player or select mode, the bars as stored), as the
    /// reader reports it. Only a plain band is persisted for the next launch. The persisted seed itself
    /// was plain, so the flag starts true.
    private static var lastGeometryIsPlain = true

    /// The launch seed: the settled geometry, written only while it is a plain band.
    private static func persistGeometryIfPlain() {
        guard lastGeometryIsPlain, let settled = lastGeometry else { return }
        UserDefaults.standard.set([Double(settled.width), Double(settled.height)], forKey: geometryDefaultsKey)
    }

    /// The pending `noteVisibleGeometry`; every newer band report supersedes it.
    private static var visibleGeometryWork: DispatchWorkItem?

    /// The band the pager reported last, taken the moment it arrives. `lastGeometry` waits for a band
    /// to hold still, so on a reader's first frame this is the one that already knows the band the
    /// page is being laid out in (`isFirstBand`).
    private static var reportedGeometry: (width: CGFloat, height: CGFloat)?
    private static let geometryDefaultsKey = "mushaf.lastPageGeometry"

    private static var persistedGeometry: (width: CGFloat, height: CGFloat)? {
        guard let stored = UserDefaults.standard.array(forKey: geometryDefaultsKey) as? [Double],
              stored.count == 2, stored[0] > 1, stored[1] > 1 else { return nil }
        return (CGFloat(stored[0]), CGFloat(stored[1]))
    }

    /// The fit numbers for a page - everything the heavy passes produce. Computing these is ~12 full
    /// compose+layout passes and is PURE given a `MushafComposeConfig`, so the prewarm runs it off-main.
    struct FitMetrics {
        let size: CGFloat
        let extraSpacing: CGFloat
        let measured: CGFloat
        /// Page-wide word-gap loosening that fills the last line - see `balancedSpaceTracking`.
        let spaceTracking: CGFloat
    }

    // MARK: Persistent fit metrics
    //
    // The fit numbers are a PURE function of (page, geometry, settings signature) - ~25-30 compose/measure
    // passes whose entire output is four floats - so a result computed on ANY previous launch is exactly
    // the result this launch would recompute. Persisting them turns every previously-fitted page's cold
    // path into just its final colored compose: cross-launch, the whole binary-search cost is paid once
    // per (page, geometry, settings) EVER instead of once per session.
    //
    // Keys are the render cache's own keys (they already encode all three inputs); the file additionally
    // carries a salt of app build + OS version, because a font, fitter-code, or TextKit change across
    // either could legitimately move the numbers - a stale file then misses wholesale instead of
    // mis-fitting pages. Lives in Caches (purgeable: losing it only costs recompute). Both fit lanes read
    // and record, so state is lock-guarded; saves are debounced onto a utility queue, one per burst.

    nonisolated(unsafe) private static var persistedMetricsEntries: [String: [Double]] = [:]
    nonisolated(unsafe) private static var persistedMetricsLoaded = false
    nonisolated(unsafe) private static var persistedMetricsDirty = false
    // `nonisolated` on the constants: the file builds under default MainActor isolation, and these are
    // read from the fit lanes - immutable Sendable values, so plain nonisolated (no `unsafe`) is exact.
    nonisolated private static let persistedMetricsLock = NSLock()
    nonisolated private static let persistedMetricsSaveQueue = DispatchQueue(label: "mushaf.fitmetrics.save", qos: .utility)
    /// Well past 604 pages × a handful of live signatures (`prewarmBookMetrics` stores the whole book
    /// for each band the reader rests in). A store this full is mostly dead signatures (old font
    /// sizes, old geometries); entries are so cheap to remake that starting over beats bookkeeping
    /// an eviction order.
    nonisolated private static let persistedMetricsLimit = 12000

    nonisolated private static var persistedMetricsURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("mushaf-fit-metrics.plist")
    }

    /// Bumped whenever the fit ALGORITHM itself changes (ceilings, tracking caps, balance rules):
    /// the persisted numbers are pure over (page, geometry, settings) only for a FIXED fitter, and
    /// the build number alone can't see a code change on a dev install that reuses its version.
    /// v3: uncapped fit ceiling (maximize-font user rule), 0.01pt search resolution, uncapped
    /// line-spacing spread (full vertical fill).
    // 6: Uthmani.ttf keeps ONLY the حۡمَٰنِ (Rahmaani) ligature removed - the other five dagger-alif
    // word bakes were restored (user: the non-ligated forms "look awful"), so those words' glyph
    // advances changed back and fits computed under v5 must recompute.
    // 9: fit measures Arabic pages with ZERO base line spacing (the leftover spread supplies the gaps
    // afterwards), the page margins tightened 20/6 -> 12/2, and the fitted Quranic-face line box
    // compressed to 0.90x natural (`lineBoxScale`), so every persisted size moves up.
    // 10: print-matched lines withdrawn (`MushafComposeConfig.printLines` is always nil). Every
    // page composes and fits the ordinary way again, so every fit persisted by a print-matched
    // build measured a page that no longer exists - those pages stood at half height.
    // 11: the key carries the page's content span (`MushafPage.contentSpan`). Keyed by page number
    // alone, a store could hold - and after a riwayah switch did hold - numbers measured against
    // another pagination's ayahs for that page number, sizing the real page short or tall for good.
    // 12: Hide Dots no longer waits for Hide Tashkeel, and the dotless map keeps every harakah and
    // maddah (scalar-wise): a page fitted with dots on and tashkeel shown measured another text.
    // 13: the baked ٱللَّه (Allah) word-ligature was removed from Uthmani.ttf, so the name shapes from
    // its component letters (the laam has to be its own glyph for the heavy/light laam rule to paint
    // it). The components are 1946 units against the bake's 1746, so every word carrying the name got
    // wider and every page holding one fits differently.
    // 14: the print-matched spread cap went from 2.6x to 3.2x the size, so every print-matched page
    // short of its band takes more of the leftover into its line gaps (the folded page's dead band).
    // 15: the baked بِـَٔا ligature (gly025) was removed from Uthmani.ttf, so the baa stays plain and
    // only the hamza and alif carry the madd (`Scripts/patch_bi_hamza_alif_ligature.py`). The unmerged
    // بِـَٔايَٰتِ is 4223 units against the bake's 3820, so every page holding one of its 119 words fits differently.
    // 16: an ayah's number is glued to its last word (`MushafPageComposer.ayahMarkerGlueString`), so a line that
    // used to open with a number now takes the word down with it and every line below re-breaks; and
    // 36 pages hold other ayahs since quran.qpk follows the Hafs PDF's pages (the content span covers
    // that part by itself).
    // 17, 18: a short, sparse section is set smaller or larger than its page so its lines fill
    // (`MushafPageComposer.segmentSettings`), which changes its line count and so the page's size.
    // (18 only so that builds run while the rule was being tuned miss their own stored numbers.)
    // 19: (builds of 2026-12-12 that put a page's spare height above its surah headings, with a
    // fifth stored number.)
    // 20: the line gaps of a page that holds surah headings take all of its spare height
    // (`fitMetrics`), and the opening spread's centered last line no longer adds a gap of its own.
    nonisolated private static let fitterVersion = 20

    nonisolated private static let persistedMetricsSalt: String = {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
        // The bundled faces and text packs move the fit numbers WITHOUT a build bump (dev installs
        // patch fonts/packs in place under one CFBundleVersion) - and a stale store then serves fits
        // measured against outlines that no longer exist, pages standing short or overflowing until
        // eviction ("the page doesn't take full height"). Fingerprint their byte sizes so any font or
        // pack change misses the whole store instead. Sizes, not mtimes: reinstalls re-stamp every
        // file's date, and salting on that would discard the store on each dev build for nothing.
        let fm = FileManager.default
        // Solidpacks and loose deflates too, not just fonts and qpk: the beta qiraah TEXTS and the
        // riwayah page tables ship in those, and both move the fit (different words on a page, and
        // different ayahs on it). They were the one unfingerprinted input - a pack rebuild under an
        // unchanged CFBundleVersion kept serving fits measured against the old text.
        let fingerprint = ((Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [])
                           + (Bundle.main.urls(forResourcesWithExtension: "qpk", subdirectory: nil) ?? [])
                           + (Bundle.main.urls(forResourcesWithExtension: "solidpack", subdirectory: nil) ?? [])
                           + (Bundle.main.urls(forResourcesWithExtension: "deflate", subdirectory: nil) ?? [])
                           + (Bundle.main.urls(forResourcesWithExtension: "xz", subdirectory: nil) ?? []))
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { url -> String? in
                guard let size = (try? fm.attributesOfItem(atPath: url.path))?[.size] as? NSNumber else { return nil }
                return "\(url.lastPathComponent):\(size.int64Value)"
            }
            .joined(separator: ",")
        return "f\(fitterVersion)\(MushafPageComposer.sectionTuningSalt)|\(build)|\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)|\(fingerprint)"
    }()

    /// Callers hold `persistedMetricsLock`.
    nonisolated private static func loadPersistedMetricsIfNeeded_locked() {
        guard !persistedMetricsLoaded else { return }
        persistedMetricsLoaded = true
        guard let url = persistedMetricsURL,
              let data = try? Data(contentsOf: url),
              let raw = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any],
              raw["salt"] as? String == persistedMetricsSalt,
              let stored = raw["entries"] as? [String: [Double]] else { return }
        persistedMetricsEntries = stored
    }

    nonisolated private static func persistedMetrics(for key: String) -> FitMetrics? {
        persistedMetricsLock.lock()
        defer { persistedMetricsLock.unlock() }
        loadPersistedMetricsIfNeeded_locked()
        guard let v = persistedMetricsEntries[key], v.count == 4 else { return nil }
        return FitMetrics(size: CGFloat(v[0]), extraSpacing: CGFloat(v[1]),
                          measured: CGFloat(v[2]), spaceTracking: CGFloat(v[3]))
    }

    nonisolated private static func recordPersistedMetrics(_ metrics: FitMetrics, for key: String) {
        persistedMetricsLock.lock()
        loadPersistedMetricsIfNeeded_locked()
        if persistedMetricsEntries.count >= persistedMetricsLimit {
            persistedMetricsEntries.removeAll(keepingCapacity: false)
        }
        persistedMetricsEntries[key] = [Double(metrics.size), Double(metrics.extraSpacing),
                                        Double(metrics.measured), Double(metrics.spaceTracking)]
        let firstInBurst = !persistedMetricsDirty
        persistedMetricsDirty = true
        persistedMetricsLock.unlock()
        guard firstInBurst else { return }
        persistedMetricsSaveQueue.asyncAfter(deadline: .now() + 2) { savePersistedMetrics() }
    }

    nonisolated private static func savePersistedMetrics() {
        persistedMetricsLock.lock()
        persistedMetricsDirty = false
        let snapshot = persistedMetricsEntries
        persistedMetricsLock.unlock()
        guard let url = persistedMetricsURL,
              let data = try? PropertyListSerialization.data(
                fromPropertyList: ["salt": persistedMetricsSalt, "entries": snapshot],
                format: .binary, options: 0
              ) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// The persisted-metrics key: geometry plus ONLY the config that moves layout. Deliberately NOT the
    /// render cache key: that one also carries the colors (accent, tajweed painting), which repaint glyphs
    /// without moving them - the fit already banks on that, searching sizes on the UNCOLORED compose and
    /// rendering colored - so keying metrics per tint would discard every persisted fit on a retheme and
    /// fill the store with duplicate entries holding identical numbers. Complete by construction: the
    /// composer reads nothing but (page, config), so every layout input is a field here.
    /// Built from the immutable config snapshot, never Settings, so it is safe on the fit lanes.
    nonisolated private static func metricsKey(
        page: MushafPage, width: CGFloat, height: CGFloat, config: MushafComposeConfig
    ) -> String {
        [
            "\(page.page)", page.contentSpan, "\(Int(width.rounded()))", "\(Int(height.rounded()))",
            String(describing: config.pageLanguage) + config.translationStamp,
            config.removeArabicDots ? "d" : "-",
            config.westernAyahNumbers ? "w" : "-",
            config.waslSign.rawValue,
            config.quranUsesSystemArabicFont ? "s" : "-",
            config.arabicFontName,
            config.displayQiraah ?? "Hafs",
            MushafPagination.betaMark(config.displayQiraah),
            config.cleanArabicText ? "c" : "-",
            config.beginnerMode ? "b" : "-",
            // Per-ayah pins that move glyphs (beginner spacing, tashkeel, dots) change the composed text, so
            // they change the fit. Scoped to THIS page's ayahs: a pin elsewhere in the mushaf must not throw
            // away this page's measured fit. Color pins repaint without relayout and stay out of this key.
            AyahDisplayOverrides.signature(config.ayahOverrides, limitedTo: page.ayahRefs, layoutOnly: true),
            "\(config.fontSize)",
            config.fitPage ? "f" : "-",
        ].joined(separator: "|")
    }

    /// The fit for this (page, geometry, config): the persisted numbers when any previous launch (or this
    /// one) already searched them out, else the full search - recorded so no launch pays for it again.
    nonisolated private static func fitMetricsUsingStore(
        composer: MushafPageComposer, width: CGFloat, height: CGFloat
    ) -> FitMetrics {
        let key = metricsKey(page: composer.page, width: width, height: height, config: composer.config)
        if let stored = persistedMetrics(for: key) { return stored }
        let metrics = fitMetrics(composer: composer, width: width, height: height)
        recordPersistedMetrics(metrics, for: key)
        return metrics
    }

    /// The serial queue the prewarm fits pages on. Serial on purpose: TextKit objects are safe off the main
    /// thread only when confined to one thread at a time, and a single lane keeps the background CPU cost
    /// bounded no matter how fast the user flips.
    private static let prewarmQueue = DispatchQueue(label: "mushaf.page.prewarm", qos: .userInitiated)

    /// The lane for the page the user is LOOKING AT. Its fit must never wait behind the ring: a cold jump,
    /// or a geometry settle right after the reader opens, used to enqueue the visible page's must-run fit
    /// LAST behind up to ten same-generation ring fits on the single serial queue - a many-second wait to
    /// see the page you're on (the "opens at half size, fixes itself ten seconds later" bug). Safe as a
    /// second lane: every fit builds its own TextKit stack inside its own block (nothing is shared between
    /// lanes), and `pendingRenders` - main-confined - already guarantees one fit per key ever runs.
    private static let visibleFitQueue = DispatchQueue(label: "mushaf.page.visiblefit", qos: .userInitiated)

    /// Compose the pages on either side of `index` before they're swiped to, so a page turn is a cache hit
    /// even the first time you reach it.
    ///
    /// The expensive part - fitting the font size, ~12 full compose+measure passes - runs on a background
    /// queue with a settings snapshot; only the final tajweed-colored compose (TajweedStore is main-thread
    /// state) and the cache insert hop back to main, one short block per page. The previous design ran the
    /// ENTIRE fit on the main thread (one page per runloop hop), and swiping faster than it drained meant
    /// the swipe itself paid for a cold page - the page-turn lag.
    private static var prewarmGeneration = 0

    /// Warm the last-read pages at app launch, before the reader has ever rendered - using the geometry
    /// persisted from the previous session. Includes the center page itself: nothing has rendered it yet,
    /// and it is precisely the page the reader will open on, the one cold fit the user actually feels.
    /// A tighter ring than the in-reader prewarm: at launch the win is the landing page and its immediate
    /// neighbours, not a deep flip run.
    static func prewarmAtLaunch(pages: [MushafPage], around index: Int) {
        if lastGeometry == nil { lastGeometry = persistedGeometry }
        prewarm(pages: pages, around: index, radius: 3, includeCenter: true)
    }

    /// Queue-confined mirror of `prewarmGeneration`: published onto the fit queue when a sweep starts, and
    /// read only there - so a queued ring fit can notice the user has swiped on BEFORE paying ~30 passes,
    /// without a cross-thread race on the main-thread counter. `nonisolated(unsafe)` because the safety
    /// invariant is the QUEUE (every touch happens on `prewarmQueue`), which the compiler can't see.
    nonisolated(unsafe) private static var queueGeneration = 0

    static func prewarm(pages: [MushafPage], around index: Int, radius: Int = 5, includeCenter: Bool = false,
                        at geometryOverride: (width: CGFloat, height: CGFloat)? = nil, direction: Int = 0) {
        // `(1...radius)` below traps on a non-positive radius - guard it rather than trusting every caller.
        guard let geometry = geometryOverride ?? lastGeometry, !pages.isEmpty, radius >= 1,
              !isDegenerate(width: geometry.width, height: geometry.height) else { return }
        // The printed-mushaf facsimile draws no composed text: every turn still ran 11 to 13 text fits
        // and main-thread composes for pages nobody would see (Quality Guide F8).
        guard !Settings.shared.resolvedMushafPageLanguage.isPDF else { return }
        // Only the DISPLAYED riwayah's pagination is composed. Every caller hands over a `pages` array
        // some closure captured, and after a riwayah switch the repagination handler's capture was
        // still the OLD riwayah's array (fit trace, 2026-09-15): this ring then composed those page
        // boundaries with the NEW riwayah's text, keyed and sized as the new riwayah's pages - Hafs
        // page 13 came up holding Warsh's 83-87. A stale array is refused whole (and never becomes
        // the settle sweep's context); the reader re-derives its pages and warms again.
        guard pages[0].paginationKey == displayedPaginationKey else {
            fitTrace("RING refused: pages \(pages[0].paginationKey), displayed \(displayedPaginationKey)")
            return
        }
        lastPrewarmContext = (pages, index)
        // A book sweep under way follows the reader (`prewarmBookMetrics`). Not a predictive warm at
        // an override geometry, whose centre is a wheel's candidate.
        if geometryOverride == nil { noteBookSweepCentre(index) }
        // The background fit is nearly free for the main thread, but each warmed page still costs a colored
        // compose on main - in Low Power Mode keep that to the immediate neighbours.
        let radius = AppPerformance.isLowPowerMode ? min(radius, 1) : radius

        prewarmGeneration &+= 1
        let generation = prewarmGeneration
        prewarmQueue.async { queueGeneration = generation }
        let config = MushafComposeConfig.current()
        let signature = settingsSignature

        // Nearest neighbours first (the pages a swipe reaches next), then the outer ring. With a
        // direction of travel the pages AHEAD lead, two to one, and the ring reaches further ahead
        // than behind (8 and 3 at the default radius: the same eleven fits as the symmetric ring,
        // placed where the next swipes go). In a flip run the pages behind were just read (cached),
        // and a symmetric ring spent half its serial lane on them while the run outran its five
        // pages ahead, which is when a swipe lands on a page still to be made. Low Power Mode (radius 1) keeps
        // its immediate-neighbours-only contract.
        var ring: [Int] = []
        if direction == 0 {
            ring = (1...radius).flatMap { [index + $0, index - $0] }
        } else {
            let ahead = direction > 0 ? 1 : -1
            let reachAhead = radius >= 3 ? radius + 3 : radius
            let reachBehind = radius >= 3 ? max(radius - 2, 1) : radius
            var aheadSteps = Array(1...reachAhead)
            var behindSteps = Array(1...reachBehind)
            while !aheadSteps.isEmpty || !behindSteps.isEmpty {
                for _ in 0..<2 where !aheadSteps.isEmpty { ring.append(index + ahead * aheadSteps.removeFirst()) }
                if !behindSteps.isEmpty { ring.append(index - ahead * behindSteps.removeFirst()) }
            }
        }
        let ordered = ((includeCenter ? [index] : []) + ring)
            .filter { pages.indices.contains($0) && (includeCenter || $0 != index) }
        fitTrace("RING gen=\(generation) at \(Int(geometry.width.rounded()))x\(Int(geometry.height.rounded())) around=\(traceLabel(pages[min(max(index, 0), pages.count - 1)])) dir=\(direction) r=\(radius) sig=\(signature.hashValue % 10000) pages=\(ordered.map { pages[$0].page })")

        var jobs: [(index: Int, width: CGFloat, height: CGFloat, twin: MushafChromeJump?)] =
            ordered.map { ($0, geometry.width, geometry.height, nil) }
        // The page on screen fitted for the other side of each one-step chrome change it has a twin
        // for (`twinStores`: the fold, the find bar, the mini player mounting or leaving, its small / big
        // switch), so any of them shows its new layout on its first frame. After the two nearest
        // neighbours, which a swipe needs sooner, in `MushafChromeJump`'s order (the fold first, the more
        // frequent tap). A geometry only ever has the twins of the changes that can happen from it: the
        // plain page has no size twin, the page under a big player no mount twin. The regular ring only
        // (a predictive warm at an override geometry has no twin), and not in Low Power Mode, where a
        // change may simply show its fit a beat late.
        if geometryOverride == nil, !AppPerformance.isLowPowerMode, pages.indices.contains(index) {
            var slot = min(jobs.count, (includeCenter ? 1 : 0) + 2)
            for kind in MushafChromeJump.allCases where kind.isPrewarmed {
                guard let twin = twin(kind, of: geometry) else { continue }
                jobs.insert((index, twin.width, twin.height, kind), at: slot)
                slot += 1
            }
        }

        for job in jobs {
            let page = pages[job.index]
            let key = cacheKey(page: page, width: job.width, height: job.height, signature: signature)
            // One fit per key, EVER in flight: overlapping rings used to re-enqueue duplicate fits for the
            // same pages because this check couldn't see queued work - the `pendingRenders` claim can.
            guard cache.object(forKey: key) == nil, pendingRenders[key] == nil else { continue }
            let twinNote = job.twin.map { " \($0.label) twin \(Int(job.width.rounded()))x\(Int(job.height.rounded()))" } ?? ""
            fitTrace("RING queue \(traceLabel(page))\(twinNote) gen=\(generation)")
            pendingRenders[key] = []
            enqueueFit(page: page, width: job.width, height: job.height, key: key, config: config,
                       signature: signature, generation: generation, notesLatest: job.twin == nil)
        }
    }

    /// The single fit executor shared by the prewarm ring and the visible page's `renderAsync`. Whoever asks
    /// first claims the key in `pendingRenders`; later askers attach a completion instead of re-fitting.
    ///
    /// Two rules fixed the page-flip churn that made swiping "lag like hell":
    /// 1. A COMPLETED fit is always cached. The key encodes page + geometry + settings, so a finished result
    ///    can never be wrong - the old code discarded any fit whose ring had been superseded by a newer
    ///    swipe, which during a flip run meant nothing ever landed and the queue refit the same pages
    ///    forever.
    /// 2. Staleness only skips fits that HAVEN'T STARTED (and only when no visible page is waiting on them):
    ///    a cheap early-exit, not thrown-away work.
    ///
    /// `notesLatest` false (a chrome twin): the render is cached but never becomes the page's fallback in
    /// `latestByPage`. It belongs to the other side of that change, and a sweep on THIS side (a Mac window
    /// being resized) must keep falling back to this side's layout.
    private static func enqueueFit(
        page: MushafPage,
        width: CGFloat,
        height: CGFloat,
        key: NSString,
        config: MushafComposeConfig,
        signature: String,
        generation: Int?,
        notesLatest: Bool = true
    ) {
        // NSString isn't Sendable; the String bridge is - it crosses the queue hops and is re-wrapped
        // into an NSString cache key on the other side.
        let keyString = key as String
        // Must-run fits (generation nil - the user is looking at this page, or a waiter upgraded it) take
        // the visible lane; ring fits keep the prewarm lane. The generation-skip branch below only runs
        // for ring fits, so `queueGeneration`'s prewarm-queue confinement is preserved.
        let lane = generation == nil ? visibleFitQueue : prewarmQueue
        lane.async {
            let started = Date()
            // A ring fit from an abandoned sweep skips the expensive fit - unless the user has since landed
            // on this very page (a waiter attached), which upgrades it to must-run.
            if let generation, queueGeneration != generation {
                DispatchQueue.main.async {
                    let key = keyString as NSString
                    guard let waiters = pendingRenders[key] else { return }
                    fitTrace("SKIP \(traceLabel(page)) \(Int(width.rounded()))x\(Int(height.rounded())) gen=\(generation) waiters=\(waiters.count)")
                    if waiters.isEmpty {
                        pendingRenders.removeValue(forKey: key)
                        upgradedClaims.remove(key)
                    } else {
                        enqueueFit(page: page, width: width, height: height, key: key, config: config,
                                   signature: signature, generation: nil)
                    }
                }
                return
            }
            fitTraceLane("START \(traceLabel(page)) \(Int(width.rounded()))x\(Int(height.rounded())) lane=\(generation == nil ? "visible" : "prewarm")")
            productsCondition.lock()
            fitsUnderWay.insert(keyString)
            productsCondition.unlock()
            #if DEBUG
            // "-slowFits <ms>": a phone under load, on a Mac's simulator (see `debugSlowFitSeconds`).
            if debugSlowFitSeconds > 0 { Thread.sleep(forTimeInterval: debugSlowFitSeconds) }
            #endif

            let composer = MushafPageComposer(page: page, config: config)
            let metrics = fitMetricsUsingStore(composer: composer, width: width, height: height)
            let fitted = Date()
            // The justification (segment layouts, break probes, margin top-ups) is the expensive half of
            // the final compose and depends on metrics only, never on colors - compute it HERE on the fit
            // lane so the main-thread tail is just the colored compose plus attribute transplants.
            let justification = composer.justification(size: metrics.size, extraLineSpacing: metrics.extraSpacing,
                                                       width: width, spaceTracking: metrics.spaceTracking)
            let justified = Date()
            // Everything but the main-thread tail, where the opening page can pick it up at once
            // (`renderNow`) instead of waiting for the hop below.
            productsCondition.lock()
            products[keyString] = FitProduct(composer: composer, metrics: metrics, justification: justification)
            fitsUnderWay.remove(keyString)
            productsCondition.broadcast()
            productsCondition.unlock()
            DispatchQueue.main.async {
                let key = keyString as NSString
                let onMain = Date()
                productsCondition.lock()
                products.removeValue(forKey: keyString)
                productsCondition.unlock()
                if cache.object(forKey: key) == nil {
                    let rendered = finalize(composer: composer, metrics: metrics, width: width,
                                            justification: justification)
                    cache.setObject(rendered, forKey: key)
                    // Stamped with the signature it was REQUESTED under, not the one current when it
                    // lands (2026-10-04): a fit that landed after a second settings change was recorded
                    // as current, and the page showed the first change's render as the final one.
                    if notesLatest { noteLatest(page: page, width: width, budget: height, rendered: rendered, key: key, signature: signature) }
                }
                settledGeometries.insert(geometryToken(width: width, height: height))
                upgradedClaims.remove(key)
                let waiters = pendingRenders.removeValue(forKey: key) ?? []
                // The parts too: the size search (0 when its numbers were stored), the justification,
                // the wait for the main thread, and the coloured compose on it.
                fitTrace("LAND \(traceLabel(page)) \(Int(width.rounded()))x\(Int(height.rounded())) lane=\(generation == nil ? "visible" : "prewarm") ms=\(Int(Date().timeIntervalSince(started) * 1000)) fit=\(Int(fitted.timeIntervalSince(started) * 1000)) just=\(Int(justified.timeIntervalSince(fitted) * 1000)) hop=\(Int(onMain.timeIntervalSince(justified) * 1000)) main=\(Int(Date().timeIntervalSince(onMain) * 1000)) waiters=\(waiters.count)")
                waiters.forEach { $0() }
            }
        }
    }


    private static func cacheKey(page: MushafPage, width: CGFloat, height: CGFloat, signature: String) -> NSString {
        // Geometry is rounded so a sub-point layout jitter can't miss the cache on every frame.
        // The per-ayah pins join in PER PAGE rather than through `settingsSignature`: they change the
        // composed text or its colors, but pinning one ayah must only evict the page that ayah is on.
        let pins = AyahDisplayOverrides.signature(AyahDisplayOverrides.shared.overrides, limitedTo: page.ayahRefs)
        // The content span too (`MushafPage.contentSpan`): the same page NUMBER holds different ayahs
        // under another riwayah's pagination, and a render of one must never be served for the other.
        return "\(page.page)|\(page.contentSpan)|\(Int(width.rounded()))|\(Int(height.rounded()))|\(signature)|\(pins)" as NSString
    }

    /// The pure, heavy part: fit the size, spread the leftover height, measure. Runs on the prewarm queue
    /// for neighbours and inline on main for the visible page. `nonisolated`: it touches nothing of the
    /// main actor - the composer carries its own settings snapshot.
    nonisolated static func fitMetrics(composer: MushafPageComposer, width: CGFloat, height: CGFloat) -> FitMetrics {
        let size = composer.fittedSize(availableWidth: width, availableHeight: height)

        // With the size fixed, loosen the whole page's word gaps until the leftover words cascade down and
        // fill the last line (mushaf behavior; see `balancedSpaceTracking`). All later measurements carry it,
        // because it moves the line breaks.
        let tracking = composer.balancedSpaceTracking(size: size, width: width, budget: height)

        // Real layout, not boundingRect: this number becomes the text view's frame, so it must be the height
        // the text view actually lays out to.
        var extraSpacing: CGFloat = 0
        // The unrounded heights are kept beside it: the second helping below works out how many
        // line gaps carry the spacing from how far the first one moved the page.
        let bareExtent = composer.balancedLayoutExtent(size: size, width: width, tracking: tracking)
        var spacedExtent = bareExtent
        var measured = ceil(bareExtent)

        // Sizing alone can never fill the page exactly: line wrapping is quantized, so one point more font
        // pushes a whole extra line and overflows. The leftover is spread across the line gaps so the text
        // SPANS THE FULL HEIGHT (user rule: after maximizing the font, take the whole vertical space - a
        // per-page rhythm difference is accepted for it; the old 0.2×size cap left a dead band instead).
        // English pages skip the spread entirely: prose reads on constant leading, and it was the English
        // pages where wandering spacing was most obvious.
        if composer.config.fitPage, !composer.config.pageLanguage.isEnglish, measured < height {
            let lines = composer.lineCount(size: size, width: width, tracking: tracking)
            if lines > 1 {
                // One point of the budget is deliberately left on the table: filling it EXACTLY, with
                // ceil-rounded layout heights on top, could land the final measure a fraction past the
                // budget - which flips the page into the scroll container and lets a fitted page be
                // dragged and rubber-banded (user rule: fit-to-page must never scroll).
                extraSpacing = max((height - measured - 1) / CGFloat(lines - 1), 0)
                // A print-matched page is sized by its widest printed LINE - a WIDTH bound - so on a
                // phone it is far shorter than the screen and the surplus height cannot be turned into
                // font. Spreading all of it would float ten lines across the page, so the pitch is
                // capped; but at the print's own 2.6x the leftover pooled as one dead band, which is
                // what a FOLDED page shows most (the fold hands back ~100pt that the width-bound font
                // cannot absorb - Abu, 2026-10-07: "when collapsed the space from surah/juz there's so
                // much extra space... at least up the space between each line"). 3.2x keeps the lines
                // reading as set text while taking enough of the surplus that the band stops being a
                // hole; whatever is still left over is split evenly above and below by the centered
                // layout, so the page's top and bottom air stay equal.
                if composer.usesPrintLines {
                    extraSpacing = min(extraSpacing, max(3.2 * size - composer.lineBox(for: size), 0))
                }
                spacedExtent = composer.balancedLayoutExtent(
                    size: size, width: width, tracking: tracking, extraLineSpacing: extraSpacing
                )
                measured = ceil(spacedExtent)
            }
        }

        // The first helping cannot fill a page that holds a surah heading. It is budgeted over every
        // line gap, and a heading's own lines keep their fixed hair of spacing (`surahOpeningHeading`),
        // so their share is never spent. On most pages that was a few points, which the centered
        // layout split above and below unseen. On a page of short surahs it was a visible band
        // (pages 602 and 603: 29 and 35 points, once a short surah was set on one line fewer,
        // `segmentSettings`), and the page stood clear of its top and bottom edges while its
        // neighbours reached theirs. So the running text's line gaps take the rest as well. (Abu,
        // 2026-12-12, shown page 603 as real screens with the spare above and below, above each
        // surah heading, and in the line gaps, chose the line gaps: "Layout 4".) How far the first
        // helping moved the page says how many gaps carry the spacing, and so how much of it fills
        // the page. Worked out on the unrounded heights: on a page of headings the first helping
        // can be half a point a line, and whole points then misjudge the count by enough to
        // overshoot and be turned down (page 604 with its bars folded kept 6 points that way).
        // Never a print-matched page, whose pitch is capped on purpose (above).
        let taken = spacedExtent - bareExtent
        if composer.config.fitPage, !composer.usesPrintLines, extraSpacing > 0, taken > 0.25,
           height - 1 - measured >= 1 {
            let full = extraSpacing * (height - 1 - bareExtent) / taken
            let filled = composer.balancedLayoutHeight(size: size, width: width, tracking: tracking,
                                                       extraLineSpacing: full)
            if filled <= height {
                extraSpacing = full
                measured = filled
            }
        }

        return FitMetrics(size: size, extraSpacing: extraSpacing, measured: measured, spaceTracking: tracking)
    }

    /// The main-thread tail: the tajweed-colored compose (TajweedStore has main-confined state), with the
    /// off-main justification transplanted onto it. The height comes from the justified plain compose,
    /// which lays out identically to the colored one (colors never move a glyph - the invariant the whole
    /// fit pipeline rests on): this number IS the text view's frame, and measuring anything else (or
    /// padding it "to be safe") either clips the last line or shrinks every page for slack it doesn't need.
    private static func finalize(composer: MushafPageComposer, metrics: FitMetrics, width: CGFloat,
                                 justification: MushafPageComposer.Justification) -> MushafRenderedPage {
        let built = composer.attributed(size: metrics.size, extraLineSpacing: metrics.extraSpacing,
                                        width: width, justified: false)
        let text = NSMutableAttributedString(attributedString: built.text)
        // The closing lines the justification centered: the same breaks, made in place.
        for tail in justification.centeredTails {
            MushafPageComposer.applyCenteredTail(to: text, tail: tail)
        }
        // The tracking runs were measured on the plain compose. Should the coloured compose ever come
        // out a different length again, the page is drawn unjustified rather than aborting on a run
        // past the end of the text (NSRangeException, Quality Guide C1).
        let fits = justification.tracking.allSatisfy { $0.range.location >= 0 && NSMaxRange($0.range) <= text.length }
        if fits {
            for run in justification.tracking {
                text.addAttribute(.tracking, value: run.value, range: run.range)
            }
        } else {
            #if DEBUG
            NSLog("MUSHAF FINALIZE page %d: tracking runs past the text (%d units); drawn unjustified", composer.page.page, text.length)
            #endif
        }

        return MushafRenderedPage(
            fontSize: metrics.size,
            text: text,
            ranges: built.ranges,
            height: justification.height,
            baselineOffset: composer.bodyBaselineOffset(size: metrics.size),
            baselineBand: composer.uniformLineFragmentBand(size: metrics.size, extraLineSpacing: metrics.extraSpacing),
            printMatched: composer.usesPrintLines
        )
    }

    /// Cache-only lookup for the render path: never fits inline. The old behavior - a cache miss running the
    /// full fit synchronously in `body` - was the swipe lurch: outrun the prewarm ring and the swipe itself
    /// paid ~30 compose/measure passes on the main thread. A miss returns nil and the page shows its
    /// last-known render while `renderAsync` fits on a lane; only a page ON SCREEN with no render of
    /// any kind is then made on the spot (`renderNow`), never drawn as a loading placeholder.
    static func renderedIfAvailable(page: MushafPage, width: CGFloat, height: CGFloat) -> MushafRenderedPage? {
        // (No `lastGeometry` write here any more. The reader reports the band it lays the pager out
        // in - `noteVisibleGeometry`, from `SurahPageReader.updatePagerSize` - so the prewarm seed is
        // the band the VISIBLE page has. This lookup runs for every page body, and the pager keeps a
        // page it has already turned away from alive for a while after a far jump, still laid out at
        // the band it last had: with the find bar open that page reported 372 pt while the landing
        // page had 529, the seed flipped between them on every pass, and every settle re-warmed the
        // ring at the wrong band and woke the pages again - a 0.3 s cycle at 20-30% CPU that never
        // ended (2026-09-22, the "Go to 20:6" report).)
        // One signature build per call: this runs per mounted page per body pass (and the pager re-evals
        // on every playback tick), and it used to be rebuilt again inside noteLatest.
        let signature = settingsSignature
        let key = cacheKey(page: page, width: width, height: height, signature: signature)
        var hit = cache.object(forKey: key)
        // The cache sheds on its own (its count limit, memory pressure, the app going to the
        // background); the fallback map holds its few renders strongly. One of those made for exactly
        // this page, band and settings IS the render asked for, so it goes back in the cache.
        if hit == nil, let kept = latestByPage[page.page], kept.key == key {
            hit = kept.rendered
            cache.setObject(kept.rendered, forKey: key)
            fitTrace("KEPT \(traceLabel(page)) \(Int(width.rounded()))x\(Int(height.rounded()))")
        }
        if let hit { noteLatest(page: page, width: width, budget: height, rendered: hit, key: key, signature: signature) }
        return hit
    }

    /// The most recent render each page produced or served, by page number. The HEIGHT budget jitters
    /// constantly (a bar appears, the mini player mounts, a transition mid-flight), and every jitter is
    /// a new cache key; without this map each jitter flashed the loading spinner over a page that was
    /// JUST on screen. Held STRONGLY but tightly bounded at 12: the mounted pages plus their immediate
    /// ring, which is all the fallback exists for. (Weak references were tried and reverted: NSCache
    /// count-limit churn during an ordinary flip run evicted a mounted page's older-height render while
    /// it was still the only fallback for the next jitter, and the spinner came back. Twelve attributed
    /// pages is small; the old bound of 64 was what undercut memory-pressure eviction.)
    ///
    /// ONE render per page, the latest (2026-09-23, back from the 2026-09-21 "chrome twins"). That
    /// version held five budgets per page, warmed the bands one chrome change away in the background and
    /// swapped every page to its destination render the moment a chrome change began, crossfading two
    /// typesettings of different sizes over each other: the page changed size before the bars had moved,
    /// through a double image, plus the extra fits' CPU. Abu, comparing with Al-Quran's reader (this
    /// logic): "less laggy and less weird like where it has to keep resizing". The exceptions since are
    /// the chrome twins (`twinStores`: fold, find bar, mini player, its size, select mode): cache only, never
    /// recorded here.
    private static var latestByPage: [Int: (width: CGFloat, budget: CGFloat, signature: String, span: String, key: NSString, rendered: MushafRenderedPage)] = [:]
    /// Insertion order for eviction, oldest first.
    private static var latestOrder: [Int] = []
    private static let latestLimit = 12

    /// The renders a memory warning leaves: the pages the pager has mounted, which note themselves
    /// on every body pass and so are the newest (one page or a spread, and a neighbour each side).
    private static let latestKeptThroughPurge = 6

    /// Memory-warning purge (AppLifecycle): all but the newest few (`latestKeptThroughPurge`). The
    /// cache empties itself under the same pressure, and until 2026-12-12 this dropped every
    /// fallback as well, so the next body pass of the page being READ found nothing at all and drew
    /// the loading placeholder over it (reproduced: `-pageTurnScript "+1@5,memwarn@8"`). The mounted
    /// pages keep their renders now, and `renderedIfAvailable` puts them back in the cache.
    static func purgeFallbackRenders() {
        while latestOrder.count > latestKeptThroughPurge {
            let evicted = latestOrder.removeFirst()
            latestByPage.removeValue(forKey: evicted)
        }
    }

    private static func noteLatest(page: MushafPage, width: CGFloat, budget: CGFloat, rendered: MushafRenderedPage,
                                   key: NSString? = nil, signature: String? = nil) {
        let signature = signature ?? settingsSignature
        let key = key ?? cacheKey(page: page, width: width, height: budget, signature: signature)
        if latestByPage[page.page] != nil {
            latestOrder.removeAll { $0 == page.page }
        }
        latestByPage[page.page] = (width, budget, signature, page.contentSpan, key, rendered)
        latestOrder.append(page.page)
        while latestOrder.count > latestLimit {
            let evicted = latestOrder.removeFirst()
            latestByPage.removeValue(forKey: evicted)
        }
    }

    /// A same-page render fitted for a DIFFERENT height budget, shown while the exact fit runs. Same width and same settings only: the text re-wraps identically at the same width
    /// (so nothing clips), while a different width or changed settings would show genuinely wrong content.
    ///
    /// Close-enough budgets only. The fallback exists for height jitters (a bar mounting, the mini
    /// player appearing) AND the bottom-chrome collapse, whose band is up to ~40% of the page - the
    /// old 30%-of-new-height bound refused the collapse jump, so toggling the chevron flashed the
    /// spinner over a page that was JUST on screen (user report). The reader's FIRST layout pass
    /// mid-launch can still report around half the final height, and serving that fit showed a
    /// visibly shrunken page squatting in half the screen - so the bound stays, measured against the
    /// LARGER of the two budgets (collapse: ~38%, accepted; mid-launch: ~50%, still refused). A page
    /// on screen at a budget that far off is made on the spot instead (`renderNow`); it showed a loading
    /// placeholder until 2026-12-12. The refit itself is fast (see `visibleFitQueue`).
    static func nearestRendered(page: MushafPage, width: CGFloat, height: CGFloat) -> MushafRenderedPage? {
        guard let entry = latestByPage[page.page],
              Int(entry.width.rounded()) == Int(width.rounded()),
              entry.signature == settingsSignature,
              // Same ayahs: page 13 of another riwayah's pagination is not this page (`contentSpan`).
              entry.span == page.contentSpan,
              abs(entry.budget - height) <= max(entry.budget, height) * 0.45 else { return nil }
        // Only a render for a band some page has been SHOWN at (see `shownGeometries`).
        guard shownGeometries.contains(geometryToken(width: entry.width, height: entry.budget)) else {
            fitTrace("UNSHOWN \(traceLabel(page)) want=\(Int(width.rounded()))x\(Int(height.rounded())) have=\(Int(entry.width.rounded()))x\(Int(entry.budget.rounded()))")
            return nil
        }
        fitTrace("STALE \(traceLabel(page)) want=\(Int(width.rounded()))x\(Int(height.rounded())) have=\(Int(entry.width.rounded()))x\(Int(entry.budget.rounded())) rendered=\(Int(entry.rendered.height.rounded()))")
        return entry.rendered
    }

    /// A same-page render fitted for ANOTHER WIDTH, with the width it was laid out at: what a page
    /// shows, scaled down whole into its new band, while a rotation, an iPad window or a Mac window
    /// being resized hands it a width nothing was composed for (`MushafPageContent`). The way a PDF
    /// viewer treats a page mid-resize: the exact fit replaces it once the band holds still.
    ///
    /// The other choice for a page with nothing at its width is a fit on the spot (`renderNow`), and
    /// a window being dragged hands every mounted page a new width on every frame. Same settings and
    /// same ayahs only, and only a render for a band some page was shown at (`shownGeometries`).
    static func resizedStandIn(page: MushafPage, width: CGFloat) -> (rendered: MushafRenderedPage, width: CGFloat)? {
        guard let entry = latestByPage[page.page],
              Int(entry.width.rounded()) != Int(width.rounded()),
              entry.signature == settingsSignature,
              entry.span == page.contentSpan,
              shownGeometries.contains(geometryToken(width: entry.width, height: entry.budget)) else { return nil }
        fitTrace("RESIZED \(traceLabel(page)) want width \(Int(width.rounded())) have=\(Int(entry.width.rounded()))x\(Int(entry.budget.rounded()))")
        return (entry.rendered, entry.width)
    }

    /// Geometries (width x height, rounded like the cache key) at which at least one fit has COMPLETED.
    /// A completed fit proves the frame is one the reader actually rests at, not a transient of a chrome
    /// fold or a launch layout pass - so a page asking for a proven geometry can skip the settle debounce
    /// (`MushafPageContent`) and go straight to the fit lane. Main-confined, like the cache bookkeeping.
    private static var settledGeometries: Set<String> = []

    /// Whether a page has ever finished a fit at exactly this geometry (see `settledGeometries`).
    static func hasSettledRender(width: CGFloat, height: CGFloat) -> Bool {
        settledGeometries.contains(geometryToken(width: width, height: height))
    }

    /// Geometries at which a page body has DISPLAYED an exact render this session. `nearestRendered`
    /// serves a stand-in only from one of these. A render fitted for a band no page was ever shown at
    /// is the launch prewarm's guess at a persisted geometry that turned out stale (the last session
    /// ended with other chrome up, or on another device), and serving it put a page fitted for a
    /// 419 pt band into the 526 pt band, smaller, until the exact fit replaced it a beat later: the
    /// refit on a first open (2026-10-20, reproduced with a seeded stale geometry). A spinner for that
    /// beat is honest; a page that changes size under the reader is not.
    private static var shownGeometries: Set<String> = []

    /// A page body displayed an exact render at this geometry (`MushafPageContent`).
    static func noteShown(width: CGFloat, height: CGFloat) {
        shownGeometries.insert(geometryToken(width: width, height: height))
    }

    private static func geometryToken(width: CGFloat, height: CGFloat) -> String {
        "\(Int(width.rounded()))x\(Int(height.rounded()))"
    }

    /// Each page geometry the reader rests at, mapped to the one the bottom-chrome fold takes it to (and
    /// back), as `[width, height]` keyed like `geometryToken`. Learned from real folds (`noteTwins`)
    /// and persisted, so `prewarm` can fit the visible page for the other side of the fold while the user
    /// reads, and a fold shows the page's new layout on its first frame.
    ///
    /// Not the 2026-09-21 "chrome twins": one extra fit, for the page on screen and the fold only, kept
    /// in the cache and never in `latestByPage`, and shown only once the fold has actually happened (the
    /// pager takes its new band in one step, so there is no sweep for it to stand in during).
    ///
    /// One store per change (`MushafChromeJump.twinsDefaultsKey`): the find bar since 2026-09-25, the
    /// mini player (mounting / leaving, and small / big) and select mode since 2026-10-11. Separate
    /// stores because one geometry has a twin across EACH of them: the plain page's fold twin, find twin
    /// and player twin are three different bands.
    private static var twinStores: [MushafChromeJump: [String: [Double]]] = {
        var stores: [MushafChromeJump: [String: [Double]]] = [:]
        for kind in MushafChromeJump.allCases { stores[kind] = storedTwins(forKey: kind.twinsDefaultsKey) }
        return stores
    }()

    private static func storedTwins(forKey key: String) -> [String: [Double]] {
        #if DEBUG
        // `-resetChromeTwins`: start with nothing learned, for recording a first-ever fold or find.
        if ProcessInfo.processInfo.arguments.contains("-resetChromeTwins") { return [:] }
        #endif
        return (UserDefaults.standard.dictionary(forKey: key) as? [String: [Double]]) ?? [:]
    }
    /// Twelve pairs per store: one per chrome configuration (the other bars up or not, the window size)
    /// is plenty.
    private static let twinsLimit = 24
    private static var twinsSaveWork: DispatchWorkItem?

    /// A one-step chrome change of `kind` took the page band `from` to `to` (`SurahPageReader.updatePagerSize`).
    static func noteTwins(_ kind: MushafChromeJump, from: CGSize, to: CGSize) {
        let a = MushafPageContent.textGeometry(in: from)
        let b = MushafPageContent.textGeometry(in: to)
        let keyA = geometryToken(width: a.width, height: a.height)
        let keyB = geometryToken(width: b.width, height: b.height)
        guard !isDegenerate(width: a.width, height: a.height), !isDegenerate(width: b.width, height: b.height),
              keyA != keyB else { return }
        // The landing band is final the moment it is reported (the pager does not sweep through either
        // change), so the landing page's own fit skips the settle debounce that exists for sweeping chrome.
        settledGeometries.insert(keyB)
        let valueA = [Double(a.width.rounded()), Double(a.height.rounded())]
        let valueB = [Double(b.width.rounded()), Double(b.height.rounded())]
        var twins = twinStores[kind] ?? [:]
        guard twins[keyA] != valueB || twins[keyB] != valueA else { return }
        if twins.count >= twinsLimit { twins.removeAll() }
        twins[keyA] = valueB
        twins[keyB] = valueA
        twinStores[kind] = twins
        fitTrace("\(kind.label.uppercased())TWIN \(keyA) <-> \(keyB)")
        // Written well after the change's frames: a defaults write republishes `Settings`, and every
        // mounted page re-evaluates for it.
        twinsSaveWork?.cancel()
        let work = DispatchWorkItem {
            for (kind, store) in twinStores {
                UserDefaults.standard.set(store, forKey: kind.twinsDefaultsKey)
            }
        }
        twinsSaveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }

    /// The learned twin of a text geometry across a chrome change of `kind`, if any.
    private static func twin(_ kind: MushafChromeJump, of geometry: (width: CGFloat, height: CGFloat)) -> (width: CGFloat, height: CGFloat)? {
        guard let value = twinStores[kind]?[geometryToken(width: geometry.width, height: geometry.height)],
              value.count == 2 else { return nil }
        return (CGFloat(value[0]), CGFloat(value[1]))
    }

    /// In-flight async renders, keyed like the cache, each holding the completions to run when it lands -
    /// re-evaluations of a waiting page's body pile onto the same render instead of starting another.
    private static var pendingRenders: [NSString: [() -> Void]] = [:]
    /// Claims that already got their one visible-lane duplicate (see `renderAsync`).
    private static var upgradedClaims: Set<NSString> = []

    /// Fit + compose off-main, store, then tell every waiting page to re-read the cache. If the prewarm ring
    /// already queued this page's fit, the completion just attaches to it - one fit per key, ever.
    /// Geometry a real reader can never have. Mid-navigation (a pop, a search-result push) SwiftUI can
    /// report a collapsed frame for a beat; fitting a page into it is at best wasted ~30 passes and at
    /// worst a degenerate fit that wedges the serial fit lane - after which every later page waits behind
    /// it forever (the "spins forever after going back / tapping a search result" hang). The page's
    /// `.task(id:)` re-fires when the geometry becomes real, so refusing here loses nothing.
    ///
    /// The height floor was 160 until 2026-09-26, and a real reader DOES get less: an iPhone in landscape
    /// leaves the page a band 111 pt tall under its bars (107 of text), so every page there, one or a
    /// spread, sat on its spinner for good. The collapsed frames this guards against are a few points.
    private static func isDegenerate(width: CGFloat, height: CGFloat) -> Bool {
        width < 80 || height < 60
    }

    // MARK: The opening page, before its first frame

    /// What a fit lane has made of a page before its main-thread tail (`finalize`): the page's
    /// composer, its fit numbers and its justification.
    private struct FitProduct {
        let composer: MushafPageComposer
        let metrics: FitMetrics
        let justification: MushafPageComposer.Justification
    }

    /// Guards `products` and `fitsUnderWay`, and wakes `renderNow` when a product lands.
    nonisolated private static let productsCondition = NSCondition()
    /// The products of fits whose main-thread tail has not run yet, keyed like the cache.
    nonisolated(unsafe) private static var products: [String: FitProduct] = [:]
    /// The keys a lane has STARTED and not finished: worth a short wait, where a fit still queued
    /// behind others is not.
    nonisolated(unsafe) private static var fitsUnderWay: Set<String> = []

    /// Whether a text geometry is one the reader RESTS at, as far as is known: the band last settled
    /// (the persisted one before any reader has opened), a learned chrome twin of it (the reader
    /// opening under the mini player), or a band some fit has completed at. Never a height an
    /// animated chrome change is passing through, which no page should be fitted to on the spot.
    private static func isRestingGeometry(width: CGFloat, height: CGFloat) -> Bool {
        let token = geometryToken(width: width, height: height)
        if settledGeometries.contains(token) { return true }
        guard let rest = lastGeometry ?? persistedGeometry else { return false }
        if geometryToken(width: rest.width, height: rest.height) == token { return true }
        return MushafChromeJump.allCases.contains { kind in
            twin(kind, of: rest).map { geometryToken(width: $0.width, height: $0.height) == token } ?? false
        }
    }

    /// Whether a text geometry is the band the reader is opening into when nothing has proven it yet:
    /// the band the pager has just reported, at a width no page has been shown at this session. That
    /// is the first open of a launch whose persisted band went stale: an update moved the reader's
    /// chrome by a few points, or the last session ended on other chrome. `isRestingGeometry` alone
    /// turned that open away, and the page it was opening onto spun once, every first open after an
    /// update (Abu, 2026-12-09: "PROGRESS VIEW STILL APPEARS FIRST TIME I OPEN PAGE"; reproduced with
    /// the band seeded 12 pt short, 378x522 for 378x534: a 306 ms spinner on the 17 Pro simulator).
    ///
    /// Not a transient. The bands an open passes through (759, then 737, then 538 on the 17 Pro as the
    /// bars mount) are reported while the reader is laid out outside the window, before the push, and
    /// a page host builds nothing out of the window; its first pass is at the settled band (traced
    /// with `-pageFitLog -windowTrace` through the launch open, the tab-return open and a link). The
    /// guards keep everything else out: only the band reported LAST; nothing shown at this width yet,
    /// so after the first page appears every chrome change and every turn takes its old path; and
    /// the width of the band last known, within the stand-in's height bound (`nearestRendered`), so a
    /// rotation or the half-height pass a launch can report still waits for its fit.
    private static func isFirstBand(width: CGFloat, height: CGFloat) -> Bool {
        guard let reported = reportedGeometry,
              geometryToken(width: reported.width, height: reported.height) == geometryToken(width: width, height: height)
        else { return false }
        let widthPrefix = "\(Int(width.rounded()))x"
        guard !shownGeometries.contains(where: { $0.hasPrefix(widthPrefix) }) else { return false }
        guard let rest = lastGeometry ?? persistedGeometry else { return true }
        return Int(rest.width.rounded()) == Int(width.rounded())
            && abs(rest.height - height) <= max(rest.height, height) * 0.45
    }

    /// The render for a page a reader can SEE, made on the spot when none is cached and nothing can
    /// stand in for it, so a page is always drawn as itself and never as a loading placeholder. First
    /// for the page a reader OPENS on (Abu, 2026-11-13: "When page first opens there's a progress
    /// view I don't want that should be preprocessed before it opens"), and since 2026-12-12 for every
    /// page on screen ("I NEVER WANT PROGRESS VIEW TO HAPPEN"). Called from the page's body
    /// (`MushafPageContent`), on the main thread.
    ///
    /// The placeholder had three ordinary ways onto the screen, each reproduced on the simulator
    /// with `-pageFitLog` (and `-slowFits`, since a Mac fits a page several times faster than a
    /// phone under load): a typed Go to Page, which moved the index onto a page nothing had composed
    /// (every time; `commitTypedJump` turns the page now); a run of turns quicker than the ring's
    /// fits (11 placeholder pages in 20 turns at 0.35 s with 350 ms fits); and any pass over a page
    /// after memory pressure had emptied the cache and the fallback renders, a fold included (the
    /// page being read dropped to the placeholder; `purgeFallbackRenders` keeps the newest now).
    ///
    /// And the placeholder on an open was never a slow fit. The reader's seed queues the landing
    /// page first on the prewarm lane as it appears, and by the page's first body pass the lane is
    /// done or nearly; what the page then waited on was the lane's hop back to a main thread busy
    /// building the reader (measured on the 17 Pro simulator, Debug: fit 119 ms, justification 42,
    /// the hop 73, the coloured compose 7). So this takes the lane's product where it stands and
    /// runs that last compose itself: no hop, no second fit. A fit a lane has under way is waited
    /// for, briefly (it is ahead of one started here); one no lane has started is done here, with
    /// the numbers from the store when any launch has searched them out before
    /// (`prewarmBookMetrics` searches the whole book out ahead), else with the search itself.
    /// That last case is the one that holds the main thread for a whole fit, on any phone: it is
    /// what replaces the placeholder, once for a page and a band, ever.
    ///
    /// `onScreen` false is a neighbour the pager typeset ahead of a swipe and keeps out of sight
    /// (`MushafPageOnScreenKey`). It takes a lane's FINISHED product and nothing more, so a page
    /// nobody can see never holds the main thread; the moment a swipe begins the pager says so
    /// (`willTransitionTo`) and the page comes back here on screen.
    ///
    /// Nil on screen only for what is not a page: a collapsed frame, the printed facsimile, a page
    /// of a pagination no longer shown.
    static func renderNow(page: MushafPage, width: CGFloat, height: CGFloat, onScreen: Bool = true) -> MushafRenderedPage? {
        guard !isDegenerate(width: width, height: height),
              !Settings.shared.resolvedMushafPageLanguage.isPDF,
              page.paginationKey == displayedPaginationKey else { return nil }
        let signature = settingsSignature
        let key = cacheKey(page: page, width: width, height: height, signature: signature)
        if let hit = cache.object(forKey: key) { return hit }
        let keyString = key as String
        let started = Date()

        productsCondition.lock()
        var product = products[keyString]
        let underWay = fitsUnderWay.contains(keyString)
        productsCondition.unlock()
        // Out of sight: what is ready, or nothing.
        guard product != nil || onScreen else { return nil }

        var config: MushafComposeConfig?
        if product == nil, underWay {
            // A lane is on this very page. With the numbers stored it is one justification from
            // done, as a compose started here would be; without them it is somewhere inside its
            // size search, ahead of one started now. Either way the lane is the shorter road, for
            // about as long as the rest would take here; past that, the page is made here beside it
            // (each fit builds its own TextKit stack, and the lane's landing finds the cache full).
            let current = MushafComposeConfig.current()
            config = current
            let stored = persistedMetrics(for: metricsKey(page: page, width: width, height: height, config: current)) != nil
            let deadline = Date().addingTimeInterval(stored ? 0.08 : 0.3)
            productsCondition.lock()
            while products[keyString] == nil, fitsUnderWay.contains(keyString),
                  productsCondition.wait(until: deadline) {}
            product = products[keyString]
            productsCondition.unlock()
        }
        let joined = product != nil

        if product == nil {
            let config = config ?? MushafComposeConfig.current()
            let composer = MushafPageComposer(page: page, config: config)
            let metrics = fitMetricsUsingStore(composer: composer, width: width, height: height)
            let justification = composer.justification(size: metrics.size, extraLineSpacing: metrics.extraSpacing,
                                                       width: width, spaceTracking: metrics.spaceTracking)
            product = FitProduct(composer: composer, metrics: metrics, justification: justification)
        }
        guard let product else { return nil }
        let rendered = finalize(composer: product.composer, metrics: product.metrics, width: width,
                                justification: product.justification)
        cache.setObject(rendered, forKey: key)
        noteLatest(page: page, width: width, budget: height, rendered: rendered, key: key, signature: signature)
        // A band the reader is known to rest at, or the first one it opens into, is proven by this
        // render as a lane's landing would prove it. Any other band (a height some chrome change is
        // passing through) is not: the page asked while nothing could stand in for it, that is all.
        let resting = isRestingGeometry(width: width, height: height)
        let first = !resting && isFirstBand(width: width, height: height)
        if resting || first { settledGeometries.insert(geometryToken(width: width, height: height)) }
        fitTrace("INLINE \(traceLabel(page)) \(Int(width.rounded()))x\(Int(height.rounded())) joined=\(joined ? 1 : 0) band=\(resting ? "rest" : first ? "first" : "other") seen=\(onScreen ? 1 : 0) ms=\(Int(Date().timeIntervalSince(started) * 1000))")
        #if DEBUG
        if onScreen { MushafBlankProbe.shared.note(\.made) }
        #endif
        return rendered
    }

    // MARK: The whole book's fit numbers, searched out ahead

    /// The sweep last started, as pagination, geometry and settings: the same one never runs twice.
    private static var landingSweepToken: String?
    nonisolated private static let landingQueue = DispatchQueue(label: "mushaf.page.landings", qos: .utility)
    nonisolated private static let landingLock = NSLock()
    /// Bumped by every sweep (under `landingLock`): one a newer sweep has overtaken stops at its next page.
    nonisolated(unsafe) private static var landingSweepGeneration = 0

    /// A new sweep's generation (a plain function: a lock may not be taken in an async one).
    nonisolated private static func nextLandingSweep() -> Int {
        landingLock.lock()
        defer { landingLock.unlock() }
        landingSweepGeneration &+= 1
        return landingSweepGeneration
    }

    /// The sweep for a band the reader has come to rest in (a fold, the mini player): started once
    /// the band has held a few seconds, so a band only passed through is never searched.
    private static var bookSweepWork: DispatchWorkItem?

    /// The generation of the sweep under way, 0 when none is (under `landingLock`).
    nonisolated(unsafe) private static var landingSweepRunning = 0
    /// A sweep that was stopped, or not started, because the app was off screen: made up on the way back.
    private static var bookSweepOwed = false

    nonisolated private static func setLandingSweepRunning(_ generation: Int, ifRunning current: Int? = nil) {
        landingLock.lock()
        if current == nil || landingSweepRunning == current { landingSweepRunning = generation }
        landingLock.unlock()
    }

    nonisolated private static func isLandingSweepRunning() -> Bool {
        landingLock.lock()
        defer { landingLock.unlock() }
        return landingSweepRunning != 0
    }

    /// Stops the sweep when the app leaves the screen and takes it up again when it comes back (the store keeps
    /// what was searched, so nothing is done twice). A recitation keeps the app running behind a locked screen,
    /// and iOS ends a background app that holds about 80% of a core for a minute (`cpu_resource_fatal`), which is
    /// what a whole sweep is: 59 s at one full core, optimized build, 2026-12-22. That was a crash "while playing".
    private static let bookSweepFollowsTheApp: Void = {
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                guard isLandingSweepRunning() else { return }
                _ = nextLandingSweep()
                landingSweepToken = nil
                bookSweepOwed = true
            }
        }
        center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                guard bookSweepOwed else { return }
                bookSweepOwed = false
                Task { await prewarmBookMetrics() }
            }
        }
    }()

    /// Where the reader is NOW, for a sweep under way (under `landingLock`): the centre of its last
    /// ring. A sweep searches outward from here page by page, so it stays ahead of a reader who is
    /// turning pages while it runs instead of working outward from where it happened to start.
    nonisolated(unsafe) private static var bookSweepCentre = 0

    nonisolated private static func noteBookSweepCentre(_ index: Int) {
        landingLock.lock()
        bookSweepCentre = index
        landingLock.unlock()
    }

    /// How far around the reader a sweep searches before it turns to the surahs' opening pages.
    nonisolated private static let bookSweepNeighbourhood = 40

    /// Search out, ahead of the reader, the fit numbers of EVERY page of the book for the band the
    /// reader rests at and the settings in force, and store them (`fitMetricsUsingStore`). The size
    /// search is most of a cold page's fit (measured on the 17 Pro simulator, Debug: search 80 to
    /// 110 ms, justification 40, the coloured compose under 25). With it done a page needs only its
    /// justification: the ring's fits land in a third of the time, so a run of quick turns stops
    /// outrunning them, and a page that has to be made on the spot (`renderNow`) holds the main
    /// thread for one justification instead of a whole search.
    ///
    /// The pages around the reader first, wherever the reader is by then (`bookSweepCentre`), then
    /// the page each surah opens on (the surah list's taps; until 2026-12-12 those were all this
    /// searched), then the rest of the book outward from the reader. Nothing is composed or cached
    /// and nothing touches the main thread: up to 604 searches
    /// on a utility queue, once per build, geometry and settings (the store keeps them across
    /// launches), and 604 lookups after that. Page mode only, never the printed facsimile, never on
    /// a weak or power-saving phone, and only while the app is on screen (`bookSweepFollowsTheApp`).
    static func prewarmBookMetrics() async {
        let settings = Settings.shared
        guard settings.quranPageMode, !settings.resolvedMushafPageLanguage.isPDF,
              !AppPerformance.shouldAvoidBroadPrewarm,
              let geometry = lastGeometry ?? persistedGeometry,
              !isDegenerate(width: geometry.width, height: geometry.height) else { return }
        _ = bookSweepFollowsTheApp
        let quranData = QuranData.shared
        await quranData.waitUntilCoreLoaded()
        let qiraah = settings.displayQiraahForArabic
        await MushafPagination.buildInBackground(quran: quranData.quran, qiraah: qiraah)
        // Off screen (a page turned by the recitation, or the screen locked during the waits above): later.
        guard UIApplication.shared.applicationState != .background else {
            bookSweepOwed = true
            return
        }
        let pages = MushafPagination.pages(quran: quranData.quran, qiraah: qiraah)
        guard let first = pages.first, first.paginationKey == displayedPaginationKey else { return }
        let token = "\(first.paginationKey)|\(geometryToken(width: geometry.width, height: geometry.height))|\(settingsSignature)"
        guard landingSweepToken != token else { return }
        landingSweepToken = token

        // Where the reader is: the page its ring was last swept around, else the last-read page.
        let ringCentre = lastPrewarmContext.flatMap { context in
            context.pages.first?.paginationKey == first.paginationKey ? context.index : nil
        }
        let centre = ringCentre ?? MushafPagination.pageIndex(
            surahID: settings.lastReadSurah, ayahID: settings.lastReadAyah > 0 ? settings.lastReadAyah : nil, in: pages
        ) ?? 0
        var seen = Set<Int>()
        let landings = quranData.quran
            .compactMap { MushafPagination.pageIndex(surahID: $0.id, ayahID: nil, in: pages) }
            .filter { seen.insert($0).inserted }
        let config = MushafComposeConfig.current()
        let generation = nextLandingSweep()
        setLandingSweepRunning(generation)
        noteBookSweepCentre(centre)
        fitTrace("BOOK \(pages.count) pages at \(Int(geometry.width.rounded()))x\(Int(geometry.height.rounded())) from \(traceLabel(pages[min(max(centre, 0), pages.count - 1)]))")
        landingQueue.async {
            defer { setLandingSweepRunning(0, ifRunning: generation) }
            let started = Date()
            var searched = 0
            var remaining = Set(pages.indices)
            var landingsLeft = landings[...]
            while !remaining.isEmpty {
                landingLock.lock()
                let current = landingSweepGeneration
                let centre = bookSweepCentre
                landingLock.unlock()
                guard current == generation else {
                    fitTraceLane("BOOK overtaken searched=\(searched) ms=\(Int(Date().timeIntervalSince(started) * 1000))")
                    return
                }
                // The page nearest the reader that is still to do. Once the reader's neighbourhood is
                // done, a surah's opening page comes first while any is left (the surah list's taps).
                guard var pick = remaining.min(by: { abs($0 - centre) < abs($1 - centre) }) else { break }
                if abs(pick - centre) > bookSweepNeighbourhood {
                    while let landing = landingsLeft.first, !remaining.contains(landing) { landingsLeft.removeFirst() }
                    if let landing = landingsLeft.first { pick = landing }
                }
                remaining.remove(pick)
                let page = pages[pick]
                let key = metricsKey(page: page, width: geometry.width, height: geometry.height, config: config)
                guard persistedMetrics(for: key) == nil else { continue }
                // A pool per page: the whole sweep is ONE block, and a queue drains nothing until its block
                // returns, so every page's TextKit leftovers (about 0.8 MB each, measured 2026-12-22) stayed
                // until page 604, in the reader's first minutes, with the player already running beside it.
                autoreleasepool {
                    let composer = MushafPageComposer(page: page, config: config)
                    _ = fitMetricsUsingStore(composer: composer, width: geometry.width, height: geometry.height)
                }
                searched += 1
            }
            fitTraceLane("BOOK done searched=\(searched) ms=\(Int(Date().timeIntervalSince(started) * 1000))")
        }
    }

    /// Run `completion` once `page` has a render at the current geometry: at once if it is cached (or no
    /// geometry is known yet), otherwise when its fit lands or after `timeout` seconds, whichever is
    /// first. Exactly once, on main. The reader's programmatic turns wait on this so the page that
    /// slides in is already made (`SurahPageReader.turnPage`).
    static func whenRendered(page: MushafPage, within timeout: TimeInterval, completion: @escaping () -> Void) {
        guard let geometry = lastGeometry, !isDegenerate(width: geometry.width, height: geometry.height) else {
            completion()
            return
        }
        var fired = false
        let fireOnce = {
            guard !fired else { return }
            fired = true
            completion()
        }
        // A cache hit calls back synchronously; a miss claims (or joins) the fit on the visible lane.
        renderAsync(page: page, width: geometry.width, height: geometry.height, onReady: fireOnce)
        if !fired {
            // A main-actor Task rather than `asyncAfter(execute:)`: `fireOnce` captures `fired`, and
            // handing that non-Sendable closure to GCD is a data-race warning under Swift 6.
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(max(timeout, 0) * 1_000_000_000))
                fireOnce()
            }
        }
    }

    /// The pagination the reader is showing (`MushafPagination.paginationKey`): the displayed riwayah
    /// over the loaded Quran. A page from any other pagination is refused by `prewarm`/`renderAsync`.
    private static var displayedPaginationKey: String {
        MushafPagination.paginationKey(qiraah: Settings.shared.displayQiraahForArabic,
                                       quranCount: QuranData.shared.quran.count)
    }

    static func renderAsync(page: MushafPage, width: CGFloat, height: CGFloat, onReady: @escaping () -> Void) {
        guard !isDegenerate(width: width, height: height) else { return }
        guard !Settings.shared.resolvedMushafPageLanguage.isPDF else { return }
        // A page of another pagination (see `prewarm`): a closure's stale capture. Not composed - the
        // page view's task is keyed on the page's content, so the page actually on screen asks again.
        guard page.paginationKey == displayedPaginationKey else {
            fitTrace("REQ refused \(traceLabel(page)): pagination \(page.paginationKey)")
            return
        }
        let signature = settingsSignature
        let key = cacheKey(page: page, width: width, height: height, signature: signature)
        if cache.object(forKey: key) != nil { onReady(); return }

        if pendingRenders[key] != nil {
            pendingRenders[key]?.append(onReady)
            fitTrace("REQ \(traceLabel(page)) \(Int(width.rounded()))x\(Int(height.rounded())) joined waiters=\(pendingRenders[key]?.count ?? 0) upgraded=\(upgradedClaims.contains(key))")
            // The claim may belong to a ring fit queued deep in the serial prewarm lane (or behind a
            // wedged one). The user is LOOKING at this page: enqueue ONE must-run duplicate on the
            // visible lane rather than waiting our turn. Safe: the completion path stores only if the
            // cache is still empty and flushing waiters removes the key once - the loser's main-hop is
            // a no-op. `upgradedClaims` bounds it to one duplicate per claim, not one per body pass.
            if upgradedClaims.insert(key).inserted {
                enqueueFit(page: page, width: width, height: height, key: key,
                           config: MushafComposeConfig.current(), signature: signature, generation: nil)
            }
            return
        }
        pendingRenders[key] = [onReady]
        fitTrace("REQ \(traceLabel(page)) \(Int(width.rounded()))x\(Int(height.rounded())) claimed sig=\(settingsSignature.hashValue % 10000)")

        // generation nil = must-run: the user is looking at this page.
        enqueueFit(page: page, width: width, height: height, key: key,
                   config: MushafComposeConfig.current(), signature: signature, generation: nil)
    }

    /// The identity of the render a page needs now: its cache key (page, content, geometry, settings
    /// signature, the page's own pins). The cold page's request task is keyed on it, so a settings
    /// change while a fit is in flight requests the new render instead of waiting on the old one.
    static func renderToken(page: MushafPage, width: CGFloat, height: CGFloat) -> String {
        cacheKey(page: page, width: width, height: height, signature: settingsSignature) as String
    }

    // (The old synchronous `rendered(page:width:height:)` - a cold visible page paying the full fit inline
    // on the main thread - is gone: every render path now goes through `renderedIfAvailable`/`renderAsync`,
    // and keeping an unused main-thread full-fit entry point around invites exactly the freeze it caused.)
}

/// The composed page in a non-scrolling `UITextView`. A merged SwiftUI `Text` can't hit-test an individual
/// run, so the mushaf page uses UIKit and maps a tap to the ayah whose range contains the tapped character.
extension AyahHighlightColor {
    /// The page wash as a DYNAMIC UIColor. The alpha has to differ between light and dark (the same hue is
    /// invisible on the dark page at the light theme's weight), and a dynamic color lets TextKit resolve it
    /// against the text view's own traits - so a theme switch repaints the page for free, without the
    /// composed-page cache key having to carry the color scheme.
    /// Built once per color, not once per wash: `updateUIView` resolves this for every highlighted ayah
    /// on the page, on every page update, and a dynamic UIColor allocates a closure box each time.
    private static var pageWashCache: [AyahHighlightColor: UIColor] = [:]

    var pageWashUIColor: UIColor {
        if let cached = Self.pageWashCache[self] { return cached }
        let base = UIColor(color)
        // Kept in step with `tintOpacity` (the list rows' wash): the highlight is a standing margin
        // note, deliberately faint (user rule: "make highlighting opacity wayyy less").
        let wash = UIColor { traits in
            base.withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.14 : 0.10)
        }
        Self.pageWashCache[self] = wash
        return wash
    }
}

// MARK: - Page mode: the pager

/// Whether a mushaf page is on screen or sliding onto it, set by the pager for each page it hosts
/// (`MushafPagerView.Coordinator.rootView`). False only for a neighbour the pager has typeset ahead of
/// a swipe and keeps out of sight: that one may wait for its fit in the background, where a page a
/// reader can see never may (`MushafPageContent`). True by default, so a page hosted any other way
/// counts as seen.
#if DEBUG
/// "-pageBlankProbe": counts what a UI test cannot see for itself, for `MushafPageSwipeTests`, which
/// turns pages with REAL swipes (a scripted turn goes through `Coordinator.show`, never the gesture)
/// and reads the counts off an invisible accessibility element on the pager.
///
/// * `blanks`: a page drawn with nothing in it while on screen. Must stay 0 (Abu, 2026-12-12: "I
///   NEVER WANT PROGRESS VIEW TO HAPPEN").
/// * `swipes`: a page the gesture began bringing in (`willTransitionTo`), so a run whose swipes
///   turned nothing cannot pass by default.
/// * `made`: a page made on the spot because it was on screen with nothing composed, so a run in
///   which the prepared pages kept ahead of the finger cannot pass by default either.
@MainActor
final class MushafBlankProbe: ObservableObject {
    static let shared = MushafBlankProbe()
    nonisolated static let isEnabled = ProcessInfo.processInfo.arguments.contains("-pageBlankProbe")
    @Published fileprivate(set) var blanks = 0
    @Published fileprivate(set) var swipes = 0
    @Published fileprivate(set) var made = 0

    /// Counted on the next main-loop pass: both callers are inside a view update or a UIKit callback.
    fileprivate func note(_ counter: ReferenceWritableKeyPath<MushafBlankProbe, Int>) {
        guard Self.isEnabled else { return }
        DispatchQueue.main.async { self[keyPath: counter] += 1 }
    }
}

private struct MushafBlankProbeView: View {
    @ObservedObject private var probe = MushafBlankProbe.shared

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .accessibilityElement()
            .accessibilityIdentifier("mushafBlankProbe")
            .accessibilityLabel("blank page probe")
            .accessibilityValue("blanks=\(probe.blanks) swipes=\(probe.swipes) made=\(probe.made)")
            .allowsHitTesting(false)
    }
}
#endif

private struct MushafPageOnScreenKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    fileprivate var mushafPageOnScreen: Bool {
        get { self[MushafPageOnScreenKey.self] }
        set { self[MushafPageOnScreenKey.self] = newValue }
    }
}

/// The pager behind page mode: UIKit's `UIPageViewController` (scroll style) over a PULL-BASED data
/// source, hosting one SwiftUI page (or one spread) per child.
///
/// It replaced a paged `TabView` over a mounted WINDOW of pages (2026-10-26). A `TabView` evaluates every
/// child it is given on every publish, so the reader could only hand it a ring of pages around the
/// selection, and that ring had to MOVE; but SwiftUI's pager rebuilds its cells whenever the set changes,
/// which mid-slide blanked the outgoing page, mispaired a spread or jumped pages, so the ring could only
/// move while the pager rested (`Docs/Quran/Mushaf Page Turn Glitch.md`). A run of swipes too quick to
/// ever rest then ran the ring out: past its last page every swipe bounced, the bounce never settled under
/// the next swipe, and the reader sat stuck until the thumb paused (Abu, 2026-10-26: "every 3 pages if I
/// go too fast it fully pauses"; measured on the simulator at a 0.45 s cadence: pages 3 to 9 turned,
/// swipes 7 to 12 all bounced, the window followed 3 s later). A page view controller has no set to
/// change: it asks `neighbour` for the next page as a gesture begins and keeps only the page on screen
/// and the ones beside it, so nothing ever reloads under a slide and a run goes on as long as the thumb.
///
/// The reader's state still reaches every mounted page: `updateUIViewController` hands each live host a
/// fresh root view on every publish (a handful of bodies, against the ring's thirteen). The selection is
/// a plain binding: a finished slide writes it; a write from the reader turns the pager, sliding inside
/// an animated transaction (`turnPage`) and at once otherwise; and a write that lands mid-slide waits for
/// the pager to rest rather than cutting into the gesture.
struct MushafPagerView: UIViewControllerRepresentable {
    /// Leading indices the book has: `neighbour` and `content` are asked for `0..<count` only.
    let count: Int
    /// Everything that changes what an index MEANS: the pagination and whether the book is open (a
    /// spread's child is a pair of pages). A change drops every host and shows `selection` afresh.
    let layoutKey: String
    /// The leading index on screen (the spread's leading page with the book open).
    @Binding var selection: Int
    /// Hosts kept to either side of the shown index, in leading indices (which step by two in a spread).
    let reach: Int
    /// The leading index one step (+1 forward, -1 back) from `index` in reading order; nil past a cover.
    let neighbour: (_ index: Int, _ step: Int) -> Int?
    /// The page (or spread) at a leading index.
    let content: (_ index: Int) -> AnyView
    /// Whether a hardware keyboard's left and right arrows may turn the page now.
    var arrowKeysEnabled = true
    /// A left (`true`, forward in a mushaf) or right (`false`) arrow press.
    var onArrowKey: (_ forward: Bool) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let pager = MushafPageViewController(transitionStyle: .scroll, navigationOrientation: .horizontal,
                                             options: [.interPageSpacing: 0])
        pager.dataSource = context.coordinator
        pager.delegate = context.coordinator
        pager.view.backgroundColor = .clear
        let coordinator = context.coordinator
        pager.arrowsEnabled = { [weak coordinator] in coordinator?.parent.arrowKeysEnabled ?? false }
        pager.onArrow = { [weak coordinator] forward in coordinator?.parent.onArrowKey(forward) }
        // A mushaf is bound on the right, page 1 at the far right, and forward lies to the LEFT in every
        // interface language. UIKit mirrors a page view controller in a right-to-left interface (its
        // "before" page then sits on the right, and it does so whatever semantic attribute its view is
        // forced to; measured in the Arabic interface, 2026-10-26), so the data source maps "before" and
        // "after" by the view's effective direction (`Coordinator.forwardIsBefore`).
        context.coordinator.pager = pager
        context.coordinator.environment = context.environment
        context.coordinator.layoutKey = layoutKey
        #if DEBUG
        MushafPagerProbe.trace("pager made key=\(layoutKey) idx=\(selection)")
        #endif
        context.coordinator.show(selection, animated: false)
        return pager
    }

    func updateUIViewController(_ pager: UIPageViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        coordinator.environment = context.environment
        if coordinator.layoutKey != layoutKey {
            coordinator.layoutKey = layoutKey
            coordinator.rebuild(at: selection)
            return
        }
        coordinator.refreshHosts()
        if selection != coordinator.current {
            let animated = context.transaction.animation != nil && !context.transaction.disablesAnimations
            coordinator.show(selection, animated: animated)
        }
    }

    /// One child of the pager: a SwiftUI page (or spread) and the leading index it shows.
    final class PageHost: UIHostingController<AnyView> {
        let index: Int

        init(index: Int, rootView: AnyView) {
            self.index = index
            super.init(rootView: rootView)
            view.backgroundColor = .clear
            // The page takes the whole band it is given. The reader has already laid the pager out clear
            // of the bars and, in landscape, of the sensor housing (`safeAreaPadding` on its band), so the
            // window's safe area must not apply AGAIN inside each page: UIKit hands a hosting controller
            // the window's insets, and every spread page came out 124 pt narrower than its half, cold at a
            // width the ring had never composed (every page a spinner; 2026-10-26). The keyboard neither:
            // a hosting controller of its own avoids it by default, and the page would refit to the
            // half-height box left above the find bar's keyboard (the reader ignores it too). The root
            // view ignores every region as well (`Coordinator.rootView`), which covers iOS 16.0 to 16.3.
            if #available(iOS 16.4, *) { safeAreaRegions = [] }
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }
    }

    @MainActor
    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: MushafPagerView
        weak var pager: UIPageViewController?
        /// The reader's environment, handed whole to every host (`rootView`).
        var environment: EnvironmentValues?
        var layoutKey = ""
        /// The leading index the pager shows, or is sliding to; -1 before the first `show`.
        private(set) var current = -1
        /// Live hosts by leading index: the page on screen and a few to either side, so a swipe back finds
        /// its page typeset. Pruned after every landing (`parent.reach`).
        private var hosts: [Int: PageHost] = [:]
        /// A programmatic slide of this pager's own is running (`setViewControllers(animated: true)`).
        private var sliding = false
        /// A selection that arrived while the pager was moving: shown at its next rest.
        private var pending: Int?
        /// Leading indices a swipe has begun to bring onto the screen (`willTransitionTo`), until it
        /// lands or springs back. With `current` they are the pages a reader can SEE, which draw
        /// themselves whatever it takes (`isOnScreen`, `MushafPageOnScreenKey`).
        private var arriving: Set<Int> = []
        /// The page view controller's own scroll view, watched as it moves (`watchScroll`).
        private weak var watchedScroll: UIScrollView?
        private var scrollWatch: NSKeyValueObservation?

        init(parent: MushafPagerView) { self.parent = parent }

        /// Watches the pager's scroll view, once it exists: `willTransitionTo` names the page a drag
        /// begins to bring in, but a page can come into view without it (a second flick before the
        /// first has landed, a trackpad's scroll), and a page that is visible is on screen whatever
        /// brought it there. So the offset itself is watched (`noteVisiblePages`).
        private func watchScroll() {
            guard let pager, watchedScroll == nil else { return }
            guard let scroll = pager.view.subviews.lazy.compactMap({ $0 as? UIScrollView }).first else { return }
            watchedScroll = scroll
            scrollWatch = scroll.observe(\.contentOffset) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.noteVisiblePages() }
            }
        }

        /// Whether a host's page has any part inside the pager's frame. A neighbour waiting in the
        /// stage (laid over the pager, invisible) is not in the scroll view and never counts.
        private func isInView(_ host: PageHost) -> Bool {
            guard let pager, let scroll = watchedScroll, let view = host.viewIfLoaded,
                  view.window != nil, view.isDescendant(of: scroll) else { return false }
            return view.convert(view.bounds, to: pager.view).intersection(pager.view.bounds).width > 0.5
        }

        /// Every move of the pager: a page that has come into view is on screen from this frame, and
        /// draws itself if it was still waiting on its fit. A few frame conversions a frame, while
        /// the pager moves and at no other time.
        private func noteVisiblePages() {
            guard watchedScroll != nil else { return }
            for (index, host) in hosts where !isOnScreen(index) && isInView(host) {
                arriving.insert(index)
                host.rootView = rootView(for: index)
                #if DEBUG
                MushafPagerProbe.trace("in view idx=\(index)")
                #endif
            }
            // At rest with no landing reported (a bounce at a cover, a drag let go in place).
            if !arriving.isEmpty, let scroll = watchedScroll,
               !scroll.isTracking, !scroll.isDragging, !scroll.isDecelerating {
                settleArriving()
            }
        }

        /// Whether the page at a leading index is on screen or sliding onto it, as against a neighbour
        /// typeset ahead of a swipe and waiting out of sight (`warmNeighbours`).
        private func isOnScreen(_ index: Int) -> Bool {
            index == current || arriving.contains(index)
        }

        // MARK: Showing a page

        /// Whether the next page in reading order is the page view controller's "before" child: the one
        /// on the LEFT in a left-to-right interface, where UIKit lays "before" out; on the right, which is
        /// "after", once UIKit has mirrored the pager for a right-to-left interface.
        private var forwardIsBefore: Bool {
            (pager?.view.effectiveUserInterfaceLayoutDirection ?? .leftToRight) == .leftToRight
        }

        /// Shows `target`: sliding to it when `animated`, else at once. Never under a finger or a running
        /// slide (a page view controller cannot stack transitions, and a reload under a gesture is the
        /// very thing the window pager suffered from): then it waits for the rest (`pending`).
        func show(_ target: Int, animated: Bool) {
            guard let pager, parent.count > 0 else { return }
            let target = min(max(target, 0), parent.count - 1)
            guard target != current || (pager.viewControllers ?? []).isEmpty else { return }
            if sliding || MushafPagerProbe.shared.isMoving {
                pending = target
                scheduleFlush()
                return
            }
            // Forward in reading order is a slide to the "before" child (UIKit's reverse direction) in a
            // left-to-right interface, to the "after" child in a right-to-left one (`forwardIsBefore`).
            let forward = current < 0 || target > current
            let direction: UIPageViewController.NavigationDirection = forward == forwardIsBefore ? .reverse : .forward
            let slides = animated && current >= 0
            // The shown page before its host is made or reused: a host that waited out of sight as a
            // neighbour is the page on screen from here, and is told so before it slides in. The page
            // it replaces is still in view until the slide has carried it off.
            let outgoing = current
            current = target
            arriving = slides && outgoing >= 0 ? [outgoing] : []
            let waiting = hosts[target]
            let host = host(for: target)
            if waiting != nil { host.rootView = rootView(for: target) }
            sliding = slides
            pending = nil
            #if DEBUG
            MushafPagerProbe.trace("show idx=\(target) animated=\(slides ? 1 : 0) hosts=\(hosts.keys.sorted())")
            #endif
            guard slides else {
                pager.setViewControllers([host], direction: direction, animated: false)
                watchScroll()
                prune(around: target)
                warmNeighbours(of: target)
                return
            }
            watchScroll()
            pager.setViewControllers([host], direction: direction, animated: true) { [weak self] _ in
                // The page view controller's own neighbour cache can go stale after an animated jump
                // (the next swipe shows a page from before the jump); setting the shown page again
                // without animation, a tick later, is the standard remedy.
                DispatchQueue.main.async {
                    guard let self else { return }
                    guard let pager = self.pager, self.current == target else {
                        self.sliding = false
                        self.flushPending()
                        return
                    }
                    pager.setViewControllers([host], direction: direction, animated: false) { _ in
                        self.sliding = false
                        self.settleArriving()
                        self.prune(around: target)
                        self.flushPending()
                        self.warmNeighbours(of: target)
                    }
                }
            }
        }

        /// A new pagination, or the book opening or closing: nothing a host shows means the same any more.
        func rebuild(at index: Int) {
            #if DEBUG
            MushafPagerProbe.trace("rebuild key=\(layoutKey) idx=\(index)")
            #endif
            stage?.subviews.forEach { $0.removeFromSuperview() }
            hosts.removeAll()
            arriving.removeAll()
            current = -1
            pending = nil
            show(index, animated: false)
        }

        /// Every live host re-reads the reader's state (highlights, the find, select mode, the theme...).
        func refreshHosts() {
            for (index, host) in hosts { host.rootView = rootView(for: index) }
        }

        /// The pending selection, shown once the pager rests. Polled rather than left to a delegate
        /// callback alone: a bounce at a cover, or a drag let go in place, ends with no callback.
        private func scheduleFlush() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0 / 30.0) { [weak self] in self?.flushPending() }
        }

        private func flushPending() {
            guard let target = pending else { return }
            // Stale once the selection has moved on: a swipe that landed meanwhile wrote the binding
            // (the reader's state is the truth, and the pager already shows it). Applying it anyway
            // slid the pager to a page the reader no longer named (seen in a scripted run, 2026-10-26).
            guard target == parent.selection else {
                pending = nil
                return
            }
            if sliding || MushafPagerProbe.shared.isMoving {
                scheduleFlush()
                return
            }
            pending = nil
            show(target, animated: true)
        }

        private func host(for index: Int) -> PageHost {
            if let host = hosts[index] { return host }
            #if DEBUG
            MushafPagerProbe.trace("host idx=\(index) hosts=\(hosts.keys.sorted())")
            #endif
            let host = PageHost(index: index, rootView: rootView(for: index))
            hosts[index] = host
            return host
        }

        private func rootView(for index: Int) -> AnyView {
            // Inside the reader's whole environment below, so this one value is the page's own.
            let page = parent.content(index).environment(\.mushafPageOnScreen, isOnScreen(index))
            // The reader's environment, whole: its objects, direction, color scheme and type size. A
            // hosting controller of its own would start from UIKit's traits, not from the tree it sits in.
            // Every safe-area region is ignored here as well as on the host (see `PageHost`).
            guard let environment else { return AnyView(page.ignoresSafeArea()) }
            return AnyView(page.environment(\.self, environment).ignoresSafeArea())
        }

        /// Hosts beyond `reach` of the shown page go; the page view controller keeps the ones it holds.
        private func prune(around centre: Int) {
            let reach = parent.reach
            for (index, host) in hosts where abs(index - centre) > reach && host.view.superview === stage {
                host.view.removeFromSuperview()
            }
            hosts = hosts.filter { abs($0.key - centre) <= reach }
        }

        /// Where a warmed neighbour waits (`warmNeighbours`): an invisible, untouchable view at the back of
        /// the pager's own view, so the page is IN the window, the only place SwiftUI builds a hosting
        /// view's content (laid out off-window, it built nothing: measured). The page view controller takes
        /// the page from here for a swipe; adding it to its scroll view moves it, nothing is built again.
        private weak var stage: UIView?

        private func stageView(in pager: UIPageViewController) -> UIView {
            if let stage, stage.superview === pager.view { return stage }
            let view = UIView(frame: pager.view.bounds)
            view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.alpha = 0
            view.isUserInteractionEnabled = false
            view.accessibilityElementsHidden = true
            pager.view.insertSubview(view, at: 0)
            stage = view
            return view
        }

        /// The pages a swipe or an arrow key reveals next, built and laid out while the pager rests. A page
        /// view controller asks for its neighbour only as a gesture begins, and the neighbour's text view was
        /// made and laid out right then, inside the drag: one 45 to 75 ms frame at the start of every swipe,
        /// trackpad swipe and arrow-key turn (measured on an iPad simulator 2026-12-01; Abu: "even swiping
        /// with a trackpad so laggy"). Forward first, each in a run-loop turn of its own and a beat after the
        /// landing, so neither adds to the landing's frame; a turn that starts meanwhile cancels the warm-up.
        private func warmNeighbours(of index: Int) {
            for (order, step) in [1, -1].enumerated() {
                guard let neighbour = parent.neighbour(index, step), (0..<parent.count).contains(neighbour) else { continue }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08 * Double(order + 1)) { [weak self] in
                    guard let self, let pager = self.pager, pager.view.window != nil, self.current == index,
                          !self.sliding, !MushafPagerProbe.shared.isMoving else { return }
                    let bounds = pager.view.bounds
                    guard bounds.width > 0, bounds.height > 0 else { return }
                    let host = self.host(for: neighbour)
                    // In the pager's scroll view already (it keeps the last page it showed), or staged.
                    guard host.view.superview == nil else { return }
                    host.view.frame = bounds
                    self.stageView(in: pager).addSubview(host.view)
                    host.view.layoutIfNeeded()
                    #if DEBUG
                    MushafPagerProbe.trace("warmed idx=\(neighbour) around=\(index)")
                    #endif
                }
            }
        }

        // MARK: Data source

        func pageViewController(_ pageViewController: UIPageViewController,
                                viewControllerBefore viewController: UIViewController) -> UIViewController? {
            // The next page of the mushaf in a left-to-right interface (the child on the left), the
            // previous one in a right-to-left interface (`forwardIsBefore`).
            neighbourHost(of: viewController, step: forwardIsBefore ? 1 : -1)
        }

        func pageViewController(_ pageViewController: UIPageViewController,
                                viewControllerAfter viewController: UIViewController) -> UIViewController? {
            neighbourHost(of: viewController, step: forwardIsBefore ? -1 : 1)
        }

        private func neighbourHost(of viewController: UIViewController, step: Int) -> UIViewController? {
            guard let host = viewController as? PageHost,
                  let index = parent.neighbour(host.index, step),
                  (0..<parent.count).contains(index) else { return nil }
            return self.host(for: index)
        }

        // MARK: Delegate

        /// A swipe has begun: the page it brings in is on screen from this moment. A neighbour that
        /// was typeset ahead and is still waiting on its fit draws itself now, before any of it shows
        /// (`MushafPageContent`, `MushafPageRenderCache.renderNow`).
        func pageViewController(_ pageViewController: UIPageViewController,
                                willTransitionTo pendingViewControllers: [UIViewController]) {
            watchScroll()
            for case let host as PageHost in pendingViewControllers where !isOnScreen(host.index) {
                arriving.insert(host.index)
                host.rootView = rootView(for: host.index)
                #if DEBUG
                MushafPagerProbe.trace("arriving idx=\(host.index)")
                MushafBlankProbe.shared.note(\.swipes)
                #endif
            }
        }

        /// After a landing, or a swipe let go in place: only a page still in view keeps its claim (a
        /// second swipe begun before the first had landed). Before the scroll view is known, a page
        /// beside the shown one does.
        private func settleArriving() {
            guard !arriving.isEmpty else { return }
            if watchedScroll != nil {
                arriving = arriving.filter { index in hosts[index].map(isInView) ?? false }
            } else {
                let beside = [parent.neighbour(current, 1), parent.neighbour(current, -1)].compactMap { $0 }
                arriving = arriving.filter { beside.contains($0) }
            }
        }

        func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            guard completed, let host = pageViewController.viewControllers?.first as? PageHost else {
                settleArriving()
                flushPending()
                return
            }
            current = host.index
            settleArriving()
            prune(around: current)
            #if DEBUG
            MushafPagerProbe.trace("landed idx=\(current) hosts=\(hosts.keys.sorted())")
            #endif
            if parent.selection != current { parent.selection = current }
            flushPending()
            warmNeighbours(of: current)
        }
    }
}

/// The pager's page view controller, which also takes a hardware keyboard's left and right arrows (iPad,
/// Mac, a keyboard on the phone; `SurahPageReader.arrowKeyTurn` says which way each one turns).
///
/// UIKit looks for a key command along the FIRST RESPONDER's chain and nowhere else. On an iPad or a Mac
/// nothing is first responder most of the time (measured 2026-12-01: every arrow press reached the app
/// with no first responder at all), so the reader's old SwiftUI shortcuts went unheard, and a press only
/// landed when some view in the reader happened to hold first responder (Abu: "sometimes it works it
/// sometimes doesnt"). So this controller makes itself first responder whenever nobody is typing: as it
/// appears, when a text field or text view stops editing, when its window becomes key or its scene
/// active, and on a tap or click on the page. It never takes the keyboard from a text input (the find
/// field, the sidebar's search), and a page's text view that holds a selection still sends the arrows
/// here, since its chain runs through the pager.
///
/// The commands take priority over the system's own use of the arrows (focus movement, keyboard
/// scrolling), and they are not mirrored in a right-to-left interface: the pager keeps forward on the
/// LEFT in every interface language (`MushafPagerView`).
final class MushafPageViewController: UIPageViewController, UIGestureRecognizerDelegate {
    var arrowsEnabled: () -> Bool = { false }
    var onArrow: (_ forward: Bool) -> Void = { _ in }
    private var observers: [NSObjectProtocol] = []

    private lazy var arrowCommands: [UIKeyCommand] = [
        arrowCommand(UIKeyCommand.inputLeftArrow, title: String(localized: "Next Page")),
        arrowCommand(UIKeyCommand.inputRightArrow, title: String(localized: "Previous Page")),
    ]

    private func arrowCommand(_ input: String, title: String) -> UIKeyCommand {
        let command = UIKeyCommand(title: title, action: #selector(arrowPressed(_:)), input: input, modifierFlags: [])
        command.wantsPriorityOverSystemBehavior = true
        command.allowsAutomaticMirroring = false
        command.allowsAutomaticLocalization = false
        return command
    }

    override var canBecomeFirstResponder: Bool { true }

    /// First responder for the arrow keys alone, never to type. With no input view of its own, iOS slid the
    /// on-screen keyboard up under any menu opened over the page on a phone with no hardware keyboard (seen
    /// on the iOS 27 simulator, 2026-12-22).
    override var inputView: UIView? { noKeyboard }
    private let noKeyboard = UIView(frame: .zero)

    override var keyCommands: [UIKeyCommand]? { (super.keyCommands ?? []) + arrowCommands }

    @objc private func arrowPressed(_ command: UIKeyCommand) {
        onArrow(command.input == UIKeyCommand.inputLeftArrow)
    }

    /// Declined, a press falls through to whatever else wants it.
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(arrowPressed(_:)) { return isFrontmost && arrowsEnabled() }
        return super.canPerformAction(action, withSender: sender)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // A tap or click on the page takes the arrows back (after the find field or the sidebar had
        // them). Alongside every other gesture, cancelling no touches: the page's own taps are untouched.
        let tap = UITapGestureRecognizer(target: self, action: #selector(pageTapped))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesEnded = false
        tap.delegate = self
        view.addGestureRecognizer(tap)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if observers.isEmpty { observeKeyboardHandOffs() }
        claimArrowKeys()
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    @objc private func pageTapped() { claimArrowKeys() }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }

    private func observeKeyboardHandOffs() {
        let center = NotificationCenter.default
        let names: [Notification.Name] = [UITextField.textDidEndEditingNotification,
                                          UITextView.textDidEndEditingNotification,
                                          UIWindow.didBecomeKeyNotification,
                                          UIScene.didActivateNotification]
        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.claimArrowKeys() }
            }
        }
    }

    /// First responder for this pager, a tick later (outside whichever update or responder change asked),
    /// unless it is off screen, under a sheet, in a window that is not key, or someone is typing.
    func claimArrowKeys() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.view.window, window.isKeyWindow, self.isFrontmost,
                  !self.isFirstResponder else { return }
            if MushafFirstResponder.current is UIKeyInput { return }
            self.becomeFirstResponder()
        }
    }

    /// Nothing presented over the reader (a sheet, an alert, a popover), where the arrows would turn the
    /// page under it.
    private var isFrontmost: Bool {
        guard let window = view.window else { return false }
        var top = window.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed { top = presented }
        var ancestor: UIViewController? = self
        while let controller = ancestor {
            if controller === top { return true }
            ancestor = controller.parent
        }
        return false
    }
}

/// The app's current first responder, if any (the nil-targeted action lands on it).
@MainActor
private enum MushafFirstResponder {
    static weak var found: UIResponder?

    static var current: UIResponder? {
        found = nil
        UIApplication.shared.sendAction(#selector(UIResponder.mushafReportFirstResponder(_:)), to: nil, from: nil, for: nil)
        return found
    }
}

private extension UIResponder {
    @objc func mushafReportFirstResponder(_ sender: Any?) {
        MainActor.assumeIsolated { MushafFirstResponder.found = self }
    }
}

/// The scroll view hosting a composed mushaf page. UIScrollView never lays out its content on its own, so
/// this keeps the text view pinned to the box SwiftUI gives the page - and resets the zoom whenever that
/// box changes size (a rotation, a bars-fold): the page refits to the new box anyway, so a held-over
/// magnification would be anchored to a layout that no longer exists.
// MARK: - Page mode: the pager's rest state

/// Whether the UIKit scroll view inside the reader's pager is mid-turn, for the programmatic turns that
/// must wait for it (`MushafPagerView.Coordinator.show`; `Docs/Quran/Mushaf Page Turn Glitch.md`). The
/// pager's scroll view is found in the view hierarchy from a probe the reader plants behind the pager
/// (`MushafPagerProbeView`), and rest is read off it: no finger down, no deceleration or slide running,
/// and the content sitting exactly on a page boundary. Main-thread only (UIKit).
@MainActor
final class MushafPagerProbe {
    static let shared = MushafPagerProbe()
    private init() {}

    private(set) weak var pager: UIScrollView?

    /// The pager is a horizontal paging scroll view (UIKit's `_UIQueuingScrollView` under the page view
    /// controller). Found by walking up from the probe and searching each ancestor's subtree, nearest
    /// first - the probe sits beside the pager, not inside it.
    ///
    /// Only a scroll view laid over the probe's own frame counts: the probe is the pager's background,
    /// so the pager covers exactly the same rect. Any paging scroll view used to do, and on iPad and Mac
    /// the first one found was the floating tab bar's (`_UIFloatingTabBarCollectionView`, logged
    /// 2026-09-26): the probe can land before the pager's subtree exists, the walk then climbed to the
    /// tab bar, and it latched on for good. That tab bar never turns, so every window change the rest
    /// gate should hold for a slide ran mid-slide instead, the iPhone-only glitch the gate had fixed
    /// back on every iPad and Mac (Abu: "laggy ... sometimes it jumps back").
    func locate(from probe: UIView) {
        if let pager, pager.window != nil { return }
        // In a window BEFORE any conversion: converting from a detached view went through the
        // screen's space and UIKit faulted "Invalid UIScreen coordinate space conversion" while the
        // pager was being rebuilt (Quality Guide G5). `ProbeView.layoutSubviews` asks again.
        guard probe.window != nil else { return }
        let probeRect = probe.convert(probe.bounds, to: nil)
        // Not laid out yet: nothing to match against.
        guard probeRect.width > 1, probeRect.height > 1 else { return }
        var ancestor = probe.superview
        while let root = ancestor {
            if let found = Self.pagingScrollView(under: root, depth: 0, covering: probeRect) {
                pager = found
                Self.attachKeyboardDismissal(to: found)
                #if DEBUG
                Self.trace("pager=\(NSStringFromClass(type(of: found))) under=\(NSStringFromClass(type(of: root)))")
                startMotionTrace()
                #endif
                return
            }
            ancestor = root.superview
        }
    }

    /// The find bar's keyboard goes the moment a finger drags the page, whichever way (Abu, 2026-09-25:
    /// "support dismiss keyboard on scroll for page mode"). The pager's own `keyboardDismissMode` covers
    /// a page turn; a horizontal pager's pan never begins on a VERTICAL drag, so a second pan, recognizing
    /// alongside every other gesture and cancelling no touches, covers the rest. Only the keyboard goes:
    /// the find stays open, with its matches lit on whatever page the drag lands on.
    private static func attachKeyboardDismissal(to pager: UIScrollView) {
        pager.keyboardDismissMode = .onDrag
        guard !(pager.gestureRecognizers ?? []).contains(where: { $0 is MushafKeyboardDismissPan }) else { return }
        pager.addGestureRecognizer(MushafKeyboardDismissPan())
    }

    private static func pagingScrollView(under view: UIView, depth: Int, covering probeRect: CGRect) -> UIScrollView? {
        guard depth < 16 else { return nil }
        for sub in view.subviews {
            if let scroll = sub as? UIScrollView, !(scroll is PageZoomScrollView),
               scroll.isPagingEnabled || NSStringFromClass(type(of: scroll)).contains("Queuing"),
               covers(scroll, probeRect) {
                return scroll
            }
            if let found = pagingScrollView(under: sub, depth: depth + 1, covering: probeRect) { return found }
        }
        return nil
    }

    /// Whether `scroll` sits over the probe's rect: the same width and horizontal position, and over its
    /// vertical middle (the pager's height may run under the bars a point or two differently).
    private static func covers(_ scroll: UIScrollView, _ probeRect: CGRect) -> Bool {
        guard let container = scroll.superview, container.window != nil else { return false }
        let rect = container.convert(scroll.frame, to: nil)
        return abs(rect.width - probeRect.width) <= 2
            && abs(rect.minX - probeRect.minX) <= 2
            && rect.minY <= probeRect.midY && probeRect.midY <= rect.maxY
    }

    /// Mid-turn: a finger on the pager, or the content sitting anywhere but on a page boundary (a slide
    /// or deceleration still running). A deceleration that has already ARRIVED on its boundary counts as
    /// rest even if the scroll view still flags it: the outgoing page is off screen by then, so a reload
    /// at that instant is invisible - and in a brisk run that instant is the only rest there is. False
    /// when the pager was never found, which leaves the window logic exactly as it was before the probe.
    var isTurning: Bool {
        guard let pager, pager.window != nil else { return false }
        if pager.isTracking || pager.isDragging { return true }
        // A landing deceleration creeps up on its boundary: the last few points take longer than the
        // rest of the slide, and at 0.5 pt a quick run's next finger was down before the pager ever
        // counted as resting (measured 2026-09-27: 4.6 pt out, 16 ms later the touch). Two points is
        // still a page fully in place to the eye.
        return distanceToBoundary > 2
    }

    /// Whether a finger is on the pager or a deceleration is running, by the scroll view's own flags.
    /// The one reading a programmatic turn may never override (`MushafPagerView.Coordinator.show`).
    var isMoving: Bool {
        guard let pager, pager.window != nil else { return false }
        return pager.isTracking || pager.isDragging || pager.isDecelerating
    }

    /// Points from the nearest page boundary; 0 when resting on a page.
    private var distanceToBoundary: CGFloat {
        guard let pager else { return 0 }
        let width = pager.bounds.width
        guard width > 0 else { return 0 }
        let offset = abs(pager.contentOffset.x.truncatingRemainder(dividingBy: width))
        return min(offset, width - offset)
    }

    #if DEBUG
    /// "-windowTrace": the pager found, every host the pager creates, every page shown or landed on, and
    /// every selection change (`log show --predicate 'eventMessage CONTAINS "WINDOWTRACE"'`).
    static let traceEnabled = ProcessInfo.processInfo.arguments.contains("-windowTrace")

    static func trace(_ message: String) {
        guard traceEnabled else { return }
        NSLog("WINDOWTRACE %@", message)
    }

    /// "-pagerMotion": one PAGERMOTION line per display frame while the pager moves (its offset in
    /// pages, finger/deceleration flags, and the frame's real duration), so a hitch reads as a long
    /// frame and a jump back as the offset reversing with no finger down.
    static let motionEnabled = ProcessInfo.processInfo.arguments.contains("-pagerMotion")
    private var motionLink: CADisplayLink?
    private var lastMotionOffset: CGFloat = .nan
    private var lastMotionTime: CFTimeInterval = 0

    private func startMotionTrace() {
        guard Self.motionEnabled, motionLink == nil else { return }
        let link = CADisplayLink(target: MotionTarget(self), selector: #selector(MotionTarget.tick(_:)))
        link.add(to: .main, forMode: .common)
        motionLink = link
    }

    fileprivate func motionTick(_ link: CADisplayLink) {
        guard let pager, pager.window != nil else { return }
        let now = link.timestamp
        let dt = lastMotionTime > 0 ? now - lastMotionTime : 0
        lastMotionTime = now
        let width = max(pager.bounds.width, 1)
        let offset = pager.contentOffset.x / width
        defer { lastMotionOffset = offset }
        guard !lastMotionOffset.isNaN, abs(offset - lastMotionOffset) > 0.0005 || pager.isTracking else { return }
        NSLog("PAGERMOTION off=%.4f d=%+.4f dt=%.1fms trk=%d drg=%d dec=%d",
              offset, offset - lastMotionOffset, dt * 1000,
              pager.isTracking ? 1 : 0, pager.isDragging ? 1 : 0, pager.isDecelerating ? 1 : 0)
    }

    private final class MotionTarget {
        weak var probe: MushafPagerProbe?
        init(_ probe: MushafPagerProbe) { self.probe = probe }
        @objc func tick(_ link: CADisplayLink) { MainActor.assumeIsolated { probe?.motionTick(link) } }
    }
    #endif
}

/// An empty view that hands its UIKit ancestry to `MushafPagerProbe` once it is in a window.
/// See `MushafPagerProbe.attachKeyboardDismissal`.
private final class MushafKeyboardDismissPan: UIPanGestureRecognizer, UIGestureRecognizerDelegate {
    init() {
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(dismissKeyboard))
        delegate = self
        cancelsTouchesInView = false
    }

    @objc private func dismissKeyboard() {
        guard state == .began else { return }
        view?.window?.endEditing(true)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

struct MushafPagerProbeView: UIViewRepresentable {
    final class ProbeView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            // The pager's subtree can be assembled a beat after this probe lands: look now, and again
            // once the current layout pass has finished.
            MushafPagerProbe.shared.locate(from: self)
            DispatchQueue.main.async { [weak self] in
                if let self, self.window != nil { MushafPagerProbe.shared.locate(from: self) }
            }
        }

        // The probe gets its frame (the one the pager is matched against) in layout, which can come
        // after it lands in the window; a returned-early `locate` costs nothing.
        override func layoutSubviews() {
            super.layoutSubviews()
            if window != nil { MushafPagerProbe.shared.locate(from: self) }
            #if DEBUG
            dumpChainIfAsked()
            #endif
        }

        #if DEBUG
        private static var lastChainDump = ""
        private static let dumpsChain = ProcessInfo.processInfo.arguments.contains("-pageFitLog")

        /// "-pageFitLog": the UIKit view chain over the pager, each frame in window coordinates with its
        /// safe-area insets, once per change: which layer a split view offsets the pager in.
        private func dumpChainIfAsked() {
            guard Self.dumpsChain, let window else { return }
            var lines: [String] = []
            var view: UIView? = self
            var depth = 0
            while let v = view, depth < 14 {
                let f = v.convert(v.bounds, to: window)
                let i = v.safeAreaInsets
                lines.append(String(format: "%@ x=%.1f...%.1f w=%.1f safe l=%.1f r=%.1f",
                                    String(describing: type(of: v)), f.minX, f.maxX, f.width, i.left, i.right))
                view = v.superview
                depth += 1
            }
            let dump = lines.joined(separator: " | ")
            guard dump != Self.lastChainDump else { return }
            Self.lastChainDump = dump
            NSLog("PAGEFIT chain window=%.1f %@", window.bounds.width, dump)
        }
        #endif
    }

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ view: ProbeView, context: Context) {
        // Cheap: returns at once while the pager is known and on screen.
        if view.window != nil { MushafPagerProbe.shared.locate(from: view) }
    }
}

final class PageZoomScrollView: UIScrollView {
    weak var pageView: UIView?
    /// The mushaf page this view shows (set by `MushafPageTextView`).
    var pageNumber = 0
    private var lastSize: CGSize = .zero

    /// Posted by the reader on every page turn: a zoomed-in page resets to its fitted view the
    /// moment you leave it, exactly as the facsimile does - coming back always lands on the fit.
    static let resetZoomNotification = Notification.Name("MushafPageResetZoom")

    override init(frame: CGRect) {
        super.init(frame: frame)
        observeResetZoom()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        observeResetZoom()
    }

    private func observeResetZoom() {
        NotificationCenter.default.addObserver(self, selector: #selector(resetZoomToFit),
                                               name: Self.resetZoomNotification, object: nil)
    }

    /// The pager destroys page views constantly (`MushafPagerView`: any host beyond its reach
    /// goes), and each one registered for `resetZoomNotification` in its init. Without this the
    /// registrations accumulated for every page ever visited: NotificationCenter zeroes its weak
    /// refs so nothing crashed, but the notification is posted on EVERY page turn, so the fan-out
    /// grew the longer the mushaf stayed open. That is the shape of "page mode gets laggier the
    /// more you read".
    deinit {
        NotificationCenter.default.removeObserver(self, name: Self.resetZoomNotification, object: nil)
    }

    @objc private func resetZoomToFit() {
        guard zoomScale != 1 else { return }
        setZoomScale(1, animated: false)
        setContentOffset(.zero, animated: false)
        bounces = false
        clipsToBounds = false
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let pageView, bounds.size != lastSize else { return }
        lastSize = bounds.size
        if zoomScale != 1 {
            setZoomScale(1, animated: false)
            bounces = false
            clipsToBounds = false
        }
        // The page box (`ArabicInkBleedHost`, with the text view inside it) normally has this size already
        // (`MushafPageTextView.updateUIView` gives it its box before its text). A text view's frame change
        // resizes its text container, which throws the page's whole typesetting away and lays it out again,
        // so a frame that differs only by SwiftUI's pixel rounding of the same box is left alone.
        let size = pageView.frame.size
        if abs(size.width - bounds.width) > 0.5 || abs(size.height - bounds.height) > 0.5 {
            pageView.frame = CGRect(origin: .zero, size: bounds.size)
        }
        contentSize = bounds.size
    }
}

extension NSAttributedString.Key {
    /// On a centered closing line (the opening spread's, and a short section's that ends its surah):
    /// its background washes fill to the margins.
    static let mushafWashFillsMeasure = NSAttributedString.Key("mushafWashFillsMeasure")
    /// On a short section's centered closing line (`MushafPageComposer.centerClosingLine`), so the
    /// justification can name the line to the colored compose.
    static let mushafCenteredTail = NSAttributedString.Key("mushafCenteredTail")
    /// On the running text of a section set smaller or larger than its page
    /// (`MushafPageComposer.SegmentSetting.scale`): the factor, a CGFloat.
    static let mushafLineScale = NSAttributedString.Key("mushafLineScale")
    /// On a momentary tint (the tapped ayah's grey, the recited ayah's accent, a selection): the
    /// tint's own color, a UIColor. It tells `MushafPageLayoutManager` a tint from a standing wash.
    /// The recited word keeps its ayah's tint here, under its own stronger color.
    static let mushafTint = NSAttributedString.Key("mushafTint")
    /// On a momentary tint laid over a standing wash: the wash it covers, a UIColor. The wash's
    /// shape runs on under the tint, which is cut out of it.
    static let mushafWashUnderTint = NSAttributedString.Key("mushafWashUnderTint")
}

extension NSLayoutManager {
    /// The ink of the glyphs that draw `characters`, in the text container's coordinates: what is
    /// painted, not the boxes the glyphs advance by. Nil when nothing in the range draws.
    ///
    /// For when a character's box is not its own. An ayah's number is the case that needed it: the
    /// glue that ties the number to its last word (a space and a word joiner,
    /// `AyahNumberGlue.tracked`) shapes into one cluster with the medallion, so every rect TextKit
    /// reports for the number also holds that space, and the space is what a justified line
    /// stretches.
    func inkBounds(forCharacterRange characters: NSRange) -> CGRect? {
        guard let storage = textStorage, characters.length > 0,
              NSMaxRange(characters) <= storage.length else { return nil }
        let glyphs = glyphRange(forCharacterRange: characters, actualCharacterRange: nil)
        var union: CGRect?
        for index in glyphs.location..<NSMaxRange(glyphs) {
            guard !notShownAttribute(forGlyphAt: index),
                  propertyForGlyph(at: index).isDisjoint(with: [.null, .controlCharacter]) else { continue }
            let character = characterIndexForGlyph(at: index)
            guard character < storage.length,
                  let font = storage.attribute(.font, at: character, effectiveRange: nil) as? UIFont else { continue }
            var glyph = cgGlyph(at: index)
            let box = CTFontGetBoundingRectsForGlyphs(font as CTFont, .horizontal, &glyph, nil, 1)
            guard box.width > 0, box.height > 0 else { continue }
            let fragment = lineFragmentRect(forGlyphAt: index, effectiveRange: nil)
            let origin = location(forGlyphAt: index)
            let ink = CGRect(x: fragment.minX + origin.x + box.minX, y: fragment.minY + origin.y - box.maxY,
                             width: box.width, height: box.height)
            union = union.map { $0.union(ink) } ?? ink
        }
        return union
    }
}

/// The composed page's layout manager. It paints what stands behind the text itself: an ayah's
/// `.backgroundColor`, which is a standing wash (a lit theme, a bookmark's highlighter, Test Mode's
/// bar) or a momentary tint (the tapped ayah's grey, the recited ayah's accent, a selection, the
/// recited word). TextKit's own fill is the line's fragment from one end of the range to the
/// other, and on this page that was wrong three ways.
///
/// **Up and down.** A line's fragment is its pinned box plus the leading the fit spreads down the
/// page (`MushafPageRenderCache.fitMetrics`), all of it UNDER the line, and the text does not sit
/// in the middle of its box either: its weight is a little below the middle. So the fill sat high
/// on a tight page and hung low on a loose one. First the leading was taken out of it (Abu,
/// 2026-12-12: "don't add vertical padding to the selection when it is highlighted make it the
/// same both ways"), which left the words standing on the floor of their box (Abu, the same day:
/// "there's NO PADDING and now looks like the bottom is too small"). A fill is now a ROW: as tall
/// as its page's line pitch (box plus leading) and centered on where the weight of the text is
/// (`inkCenter`), so there is as much air over the words as under them, on every page. Rows tile:
/// one ends where the next starts, so an ayah over several lines, or a lit passage, is one block
/// with nothing to join.
///
/// **Side to side.** An ayah's range runs through the word gap after its number, and a justified
/// line stretches that gap, so a tapped ayah's box ran a gap past its number (Abu, 2026-12-12:
/// "make the ayah number be the limit"). Stopped dead on the number and on the first letter it
/// had no air at all. Each end now takes a little padding (`sidePadding`), never more than half
/// the gap it stands in, and at a margin the same padding carries it past the column, so the
/// words do not touch the edge of their own color. Two washes that meet in a gap split it.
///
/// **The corners** are rounded (`cornerRadius`), the inner ones too. The page's paint is worked
/// out whole (`MushafPaintOutline`) and each color is filled once: TextKit fills every run on its
/// own and its fills blend, which drew a brighter hairline wherever two rects of one wash shared a
/// pixel row. The washes share ONE outline: where two of them meet (one theme's passage ending
/// where the next begins) the edge between them is straight and on whole pixels, because two
/// rounded shapes fitted into each other left a dark hair of the page along the curve. A tint has
/// an outline of its own and is cut out of the wash it stands on, so it replaces the wash and does
/// not mix with it, and the wash shows in the tint's rounded corners.
///
/// **The foot of the page.** The last line's row reaches under the line's own box, and so under
/// the text column, by 4 to 7 points. The page's band has 2 to give
/// (`MushafPageContent.verticalPadding`; the pager clips at the band), so the row of a full page's
/// last line stops there
/// (`reachBelowThePage`): shorter under its words than over them, with its corners whole. Cut by
/// the band instead, the block ended square, as if it ran on.
///
/// **The centered closing line** (the opening spread's, a short section's) ends short of both
/// margins. A WASH that reaches the line's ink on a side is carried to that margin, so a lit
/// passage closes square (Abu, 2026-09-20: "broken for first 2 pages cause it's centered"). A TINT
/// keeps to its ayah there as on every other line.
final class MushafPageLayoutManager: NSLayoutManager {
    /// One color's whole shape on the page, in the text container's coordinates.
    struct Shape {
        let color: UIColor
        /// What stands on what: 0 a standing wash, 1 a momentary tint, 2 the recited word.
        let layer: Int
        let rects: [CGRect]
        /// Its outline. A wash's is square: the washes are rounded together (`Paint.ground`).
        let path: CGPath
    }

    /// Everything the page paints behind its text.
    struct Paint {
        /// Washes first, then tints, then the recited word.
        var shapes: [Shape] = []
        /// The rounded outline of all the washes together.
        var ground = CGMutablePath() as CGPath
    }

    /// Set while `drawBackground` runs: TextKit's own fills are skipped, and the page's are made
    /// after it (`backgroundPaint`).
    private var paintsItsOwnFills = false
    /// `inkCenter`, until the text changes.
    private var measuredInkCenter: CGFloat?
    /// The last paint worked out, and what it was worked out for. A page is drawn in bands, one
    /// call each, and every band needs the whole page's shapes.
    private var lastPaint: (key: [CGFloat], paint: Paint)?

    /// How far under the text column the last line's row may reach: the page's own vertical
    /// padding, which is all the band shows under the column.
    static let reachBelowThePage: CGFloat = 2
    /// How far over the column the first line's row may reach: the page's own vertical padding.
    private static let reachAboveThePage: CGFloat = 1.5

    private struct Line {
        let fragment: CGRect
        let used: CGRect
        let glyphs: NSRange
        let characters: NSRange
        /// A line of running text: its box is pinned to the body face (`MushafPageComposer.paragraph`).
        /// A surah heading's lines are not, and are filled whole.
        let isRunningText: Bool
        /// The pinned box's height (the fragment's own, on a heading).
        let box: CGFloat
        /// The leading its paragraph sets under each of its lines but the last.
        let leading: CGFloat
        /// A centered closing line, whose washes fill to the margins.
        let fillsMeasure: Bool
        let leftToRight: Bool
        /// The row its paint fills.
        var top: CGFloat = 0
        var bottom: CGFloat = 0
    }

    /// A stretch of one line that carries one paint.
    private struct Run {
        var range: NSRange
        /// What TextKit would fill it with.
        let color: UIColor
        /// The momentary tint on it, when it is one (the recited word keeps its ayah's here).
        let tint: UIColor?
        /// The standing wash under it: its own color, or the wash its tint covers.
        let ground: UIColor?
    }

    /// How far a painted stretch reaches past its first letter and its number, and past the column
    /// at a margin.
    static func sidePadding(forLineBox box: CGFloat) -> CGFloat { min(max(box * 0.09, 3), 5.5) }

    /// The rounding of a painted shape's corners.
    static func cornerRadius(forLineBox box: CGFloat) -> CGFloat { min(max(box * 0.15, 4.5), 8) }

    /// How near a margin a painted stretch has to end to be carried to it. A justified line ends
    /// within a point or so of each margin, not always on it (its first glyph can sit a point in),
    /// and by a different hair on each line; carried, a lit passage has one straight edge.
    private static let marginSlack: CGFloat = 2.5

    override func processEditing(for textStorage: NSTextStorage, edited editMask: NSTextStorage.EditActions,
                                 range newCharRange: NSRange, changeInLength delta: Int,
                                 invalidatedRange invalidatedCharRange: NSRange) {
        // A tint coming or going edits attributes only, and moves no glyph.
        if editMask.contains(.editedCharacters) { measuredInkCenter = nil }
        lastPaint = nil
        super.processEditing(for: textStorage, edited: editMask, range: newCharRange, changeInLength: delta,
                             invalidatedRange: invalidatedCharRange)
    }

    override func invalidateLayout(forCharacterRange charRange: NSRange, actualCharacterRange actualCharRange: NSRangePointer?) {
        lastPaint = nil
        super.invalidateLayout(forCharacterRange: charRange, actualCharacterRange: actualCharRange)
    }

    override func textContainerChangedGeometry(_ container: NSTextContainer) {
        lastPaint = nil
        super.textContainerChangedGeometry(container)
    }

    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: CGPoint) {
        paintsItsOwnFills = true
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
        paintsItsOwnFills = false
        guard let context = UIGraphicsGetCurrentContext() else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: origin.x, y: origin.y)
        // The whole page's shapes, whichever lines are being drawn: a shape made of those lines
        // alone would round its corners where the drawing happens to be cut. The context is
        // already clipped to the part that is wanted.
        let paint = backgroundPaint(snappedTo: context.userSpaceToDeviceSpaceTransform)
        guard !paint.shapes.isEmpty else { return }
        let everything = context.boundingBoxOfClipPath.insetBy(dx: -16, dy: -16)
        for shape in paint.shapes {
            context.saveGState()
            // Whatever stands on this shape is cut out of it: a tint replaces its wash.
            for above in paint.shapes where above.layer > shape.layer {
                context.beginPath()
                context.addRect(everything)
                context.addPath(above.path)
                context.clip(using: .evenOdd)
            }
            if shape.layer == 0 {
                context.beginPath()
                context.addPath(paint.ground)
                context.clip()
            }
            context.beginPath()
            context.addPath(shape.path)
            context.setFillColor(shape.color.cgColor)
            context.fillPath(using: .winding)
            context.restoreGState()
        }
    }

    override func fillBackgroundRectArray(_ rectArray: UnsafePointer<CGRect>, count rectCount: Int,
                                          forCharacterRange charRange: NSRange, color: UIColor) {
        guard !paintsItsOwnFills else { return }
        super.fillBackgroundRectArray(rectArray, count: rectCount, forCharacterRange: charRange, color: color)
    }

    /// Everything the page paints behind its text: one shape for each color of each layer.
    /// `device` is the drawing context's transform: every edge is set on a whole pixel, so two
    /// shapes that share an edge share it exactly, with no seam between them.
    func backgroundPaint(snappedTo device: CGAffineTransform = .identity) -> Paint {
        // Where the pixels fall: the bands a page is drawn in start on whole pixels, so they agree.
        func part(_ value: CGFloat) -> CGFloat { ((value - value.rounded(.down)) * 64).rounded() }
        let key = [device.a, device.b, device.c, device.d, part(device.tx), part(device.ty)]
        if let lastPaint, lastPaint.key == key { return lastPaint.paint }
        let paint = makePaint(snappedTo: device)
        lastPaint = (key, paint)
        return paint
    }

    private func makePaint(snappedTo device: CGAffineTransform) -> Paint {
        guard let storage = textStorage, let container = textContainers.first, numberOfGlyphs > 0,
              storage.length > 0 else { return Paint() }
        // Most pages carry no paint at all: say so before measuring anything.
        var isPainted = false
        storage.enumerateAttribute(.backgroundColor, in: NSRange(location: 0, length: storage.length),
                                   options: .longestEffectiveRangeNotRequired) { value, _, stop in
            if value != nil {
                isPainted = true
                stop.pointee = true
            }
        }
        guard isPainted else { return Paint() }

        let lines = rows(storage: storage)
        let boxes = lines.filter(\.isRunningText).map(\.box).sorted()
        let body = boxes.isEmpty ? (lines.first?.box ?? 0) : boxes[boxes.count / 2]
        let padding = Self.sidePadding(forLineBox: body)
        let string = storage.string as NSString

        let isStraight = device.b == 0 && device.c == 0 && device.a != 0 && device.d != 0
        func snapX(_ x: CGFloat) -> CGFloat {
            isStraight ? ((device.a * x + device.tx).rounded() - device.tx) / device.a : x
        }
        func snapY(_ y: CGFloat) -> CGFloat {
            isStraight ? ((device.d * y + device.ty).rounded() - device.ty) / device.d : y
        }

        var paints: [(color: UIColor, layer: Int, rects: [CGRect])] = []
        func add(_ minX: CGFloat, _ maxX: CGFloat, on line: Line, _ color: UIColor, _ layer: Int) {
            let left = snapX(minX), right = snapX(maxX), top = snapY(line.top), bottom = snapY(line.bottom)
            guard right > left, bottom > top else { return }
            let rect = CGRect(x: left, y: top, width: right - left, height: bottom - top)
            if let index = paints.firstIndex(where: { $0.layer == layer && Self.sameColor($0.color, color) }) {
                paints[index].rects.append(rect)
            } else {
                paints.append((color, layer, [rect]))
            }
        }
        func isGap(_ character: unichar) -> Bool { character == 0x20 || character == 0xA0 }
        func isBreak(_ character: unichar) -> Bool { [0x0A, 0x0D, 0x2028, 0x2029].contains(character) }
        func width(ofCharacterAt index: Int) -> CGFloat {
            var width: CGFloat = 0
            enumerateEnclosingRects(
                forGlyphRange: glyphRange(forCharacterRange: NSRange(location: index, length: 1), actualCharacterRange: nil),
                withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0), in: container
            ) { rect, _ in width = max(width, rect.width) }
            return width
        }

        /// Where a run's paint ends on one side of its line. `x` is the run's own edge there.
        func edge(_ x: CGFloat, of run: Run, color: UIColor, layer: Int, on line: Line, right: Bool) -> CGFloat {
            let outward: CGFloat = right ? 1 : -1
            let margin = right ? line.fragment.maxX : line.fragment.minX
            // At a margin, and a wash at the end of a centered closing line's ink: past the column.
            if abs(x - margin) < Self.marginSlack { return margin + outward * padding }
            if layer == 0, line.fillsMeasure, (right ? x >= line.used.maxX - 1 : x <= line.used.minX + 1) {
                return margin + outward * padding
            }
            // The line runs right to left: its right side is where the run starts.
            let atStart = right != line.leftToRight
            let own = atStart ? run.range.location : NSMaxRange(run.range) - 1
            let beyond = atStart ? run.range.location - 1 : NSMaxRange(run.range)
            // Nothing but air between here and the end of the line.
            var isOpen = true
            var index = beyond
            while index >= line.characters.location, index < NSMaxRange(line.characters) {
                let character = string.character(at: index)
                if !isGap(character), !isBreak(character) {
                    isOpen = false
                    break
                }
                index += atStart ? -1 : 1
            }
            if isOpen { return x + outward * padding }

            let neighbor = Self.paint(storage.attributes(at: beyond, effectiveRange: nil), layer: layer)
            if isGap(string.character(at: own)) {
                // The gap on this side is the run's own (the paint carries on past it). Another
                // color of its kind on the far side takes half.
                guard let neighbor, !Self.sameColor(neighbor, color) else { return x }
                return x - outward * width(ofCharacterAt: own) / 2
            }
            guard isGap(string.character(at: beyond)) else { return x }
            let gap = width(ofCharacterAt: beyond)
            if let neighbor {
                // The gap carries this very paint, or another wash that gives up half of it.
                if Self.sameColor(neighbor, color) { return x }
                if layer == 0 { return x + outward * gap / 2 }
            }
            return x + outward * min(padding, gap / 2)
        }

        for line in lines {
            for run in runs(of: line, storage: storage) {
                let glyphs = NSIntersectionRange(glyphRange(forCharacterRange: run.range, actualCharacterRange: nil), line.glyphs)
                guard glyphs.length > 0 else { continue }
                var stretches: [(minX: CGFloat, maxX: CGFloat)] = []
                enumerateEnclosingRects(forGlyphRange: glyphs,
                                        withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                                        in: container) { rect, _ in
                    let minX = max(rect.minX, line.fragment.minX), maxX = min(rect.maxX, line.fragment.maxX)
                    if maxX > minX { stretches.append((minX, maxX)) }
                }
                stretches.sort { $0.minX < $1.minX }
                guard let leftmost = stretches.first, let rightmost = stretches.last else { continue }
                for layer in 0...2 {
                    guard let color = Self.paint(color: run.color, tint: run.tint, ground: run.ground, layer: layer) else { continue }
                    let left = edge(leftmost.minX, of: run, color: color, layer: layer, on: line, right: false)
                    let right = edge(rightmost.maxX, of: run, color: color, layer: layer, on: line, right: true)
                    for (index, stretch) in stretches.enumerated() {
                        add(index == 0 ? left : stretch.minX, index == stretches.count - 1 ? right : stretch.maxX,
                            on: line, color, layer)
                    }
                }
            }
        }

        let radius = Self.cornerRadius(forLineBox: body)
        var paint = Paint()
        paint.shapes = (0...2).flatMap { layer in
            paints.filter { $0.layer == layer }.map {
                Shape(color: $0.color, layer: layer, rects: $0.rects,
                      path: MushafPaintOutline.path(around: $0.rects, radius: layer == 0 ? 0 : radius))
            }
        }
        paint.ground = MushafPaintOutline.path(around: paint.shapes.filter { $0.layer == 0 }.flatMap(\.rects), radius: radius)
        return paint
    }

    /// The row the paint of a line fills: its top and bottom in the text container's coordinates,
    /// for the line that holds the glyph at `index`.
    func paintedRow(forGlyphAt index: Int) -> (top: CGFloat, bottom: CGFloat)? {
        guard let storage = textStorage, index < numberOfGlyphs else { return nil }
        return rows(storage: storage).first { NSLocationInRange(index, $0.glyphs) }.map { ($0.top, $0.bottom) }
    }

    /// Where the weight of the page's running text sits in its line box: how far under the middle
    /// of the box, as a share of the box's height. Every glyph's ink box counts by its area, so the
    /// letters decide it and a stray tall mark does not. The squeezed box and the forced baseline
    /// (`MushafPageComposer.bodyBaselineOffset`) put it about a fourteenth of the box low on the
    /// Hafs face; measured from the page itself, another face needs no number of its own.
    var inkCenter: CGFloat {
        guard let storage = textStorage else { return 0 }
        return inkCenter(of: lines(storage: storage), storage: storage)
    }

    private func inkCenter(of lines: [Line], storage: NSTextStorage) -> CGFloat {
        if let measuredInkCenter { return measuredInkCenter }
        var weight: CGFloat = 0
        var moment: CGFloat = 0
        var font: UIFont?
        var fontRange = NSRange(location: 0, length: 0)
        for line in lines where line.isRunningText && line.box > 0 {
            for index in line.glyphs.location..<NSMaxRange(line.glyphs) {
                guard !notShownAttribute(forGlyphAt: index),
                      propertyForGlyph(at: index).isDisjoint(with: [.null, .controlCharacter]) else { continue }
                let character = characterIndexForGlyph(at: index)
                guard character < storage.length else { continue }
                if !NSLocationInRange(character, fontRange) {
                    font = storage.attribute(.font, at: character, effectiveRange: &fontRange) as? UIFont
                }
                guard let font else { continue }
                var glyph = cgGlyph(at: index)
                let ink = CTFontGetBoundingRectsForGlyphs(font as CTFont, .horizontal, &glyph, nil, 1)
                guard ink.width > 0, ink.height > 0 else { continue }
                let area = ink.width * ink.height
                // The middle of the glyph's ink, from the top of its line's fragment.
                let middle = location(forGlyphAt: index).y - ink.midY
                weight += area
                moment += area * (middle - line.box / 2) / line.box
            }
        }
        let center = weight > 0 ? moment / weight : 0
        measuredInkCenter = center
        return center
    }

    private func lines(storage: NSTextStorage) -> [Line] {
        var lines: [Line] = []
        guard numberOfGlyphs > 0 else { return lines }
        enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: numberOfGlyphs)) { fragment, used, _, glyphs, _ in
            let characters = self.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            var isRunningText = false
            var box = fragment.height
            var leading: CGFloat = 0
            var fillsMeasure = false
            var leftToRight = false
            if characters.location < storage.length {
                let attributes = storage.attributes(at: characters.location, effectiveRange: nil)
                fillsMeasure = attributes[.mushafWashFillsMeasure] != nil
                if let style = attributes[.paragraphStyle] as? NSParagraphStyle {
                    leftToRight = style.baseWritingDirection == .leftToRight
                    if style.maximumLineHeight > 0, abs(style.maximumLineHeight - style.minimumLineHeight) < 0.01 {
                        isRunningText = true
                        box = style.maximumLineHeight
                        leading = max(0, style.lineSpacing)
                    }
                }
            }
            lines.append(Line(fragment: fragment, used: used, glyphs: glyphs, characters: characters,
                              isRunningText: isRunningText, box: box, leading: leading,
                              fillsMeasure: fillsMeasure, leftToRight: leftToRight,
                              top: fragment.minY, bottom: fragment.maxY))
        }
        return lines
    }

    /// The page's lines, each with the row its paint fills.
    private func rows(storage: NSTextStorage) -> [Line] {
        var lines = lines(storage: storage)
        let center = inkCenter(of: lines, storage: storage)
        for index in lines.indices where lines[index].isRunningText {
            let line = lines[index]
            // A paragraph's last line has no leading under it, and its row is no shorter for that.
            let middle = line.fragment.minY + line.box * (0.5 + center)
            let pitch = line.box + line.leading
            lines[index].top = middle - pitch / 2
            lines[index].bottom = middle + pitch / 2
        }
        // One line's row ends where the next one's starts. Running text decides the edge it shares
        // with a heading; two paragraphs of running text meet halfway.
        for index in lines.indices.dropLast() {
            let upper = lines[index], lower = lines[index + 1]
            guard abs(lower.fragment.minY - upper.fragment.maxY) < 0.5 else { continue }
            let edge: CGFloat
            switch (upper.isRunningText, lower.isRunningText) {
            case (true, true): edge = (upper.bottom + lower.top) / 2
            case (false, true): edge = lower.top
            default: edge = upper.bottom
            }
            lines[index].bottom = edge
            lines[index + 1].top = edge
        }
        // A page fitted to its band has only so much room over its first line and under its last.
        if let height = textContainers.first?.size.height, height < 100_000 {
            for index in lines.indices {
                lines[index].top = max(lines[index].top, -Self.reachAboveThePage)
                lines[index].bottom = min(lines[index].bottom, height + Self.reachBelowThePage)
            }
        }
        return lines
    }

    /// The painted stretches of `line`, in reading order. The text's attribute runs also break at
    /// every font and tajweed color, which changes nothing here: neighbours of one paint are one run.
    private func runs(of line: Line, storage: NSTextStorage) -> [Run] {
        var runs: [Run] = []
        guard line.characters.length > 0, NSMaxRange(line.characters) <= storage.length else { return runs }
        storage.enumerateAttributes(in: line.characters, options: []) { attributes, range, _ in
            guard let color = attributes[.backgroundColor] as? UIColor else { return }
            let tint = attributes[.mushafTint] as? UIColor
            let ground = tint == nil ? color : attributes[.mushafWashUnderTint] as? UIColor
            if let last = runs.last, NSMaxRange(last.range) == range.location, last.color == color,
               last.tint == tint, last.ground == ground {
                runs[runs.count - 1].range = NSUnionRange(last.range, range)
            } else {
                runs.append(Run(range: range, color: color, tint: tint, ground: ground))
            }
        }
        return runs
    }

    /// A stretch's color in one layer: its wash (or the wash under its tint), its tint, and the
    /// recited word's own color over its ayah's tint.
    private static func paint(color: UIColor?, tint: UIColor?, ground: UIColor?, layer: Int) -> UIColor? {
        switch layer {
        case 0: return tint == nil ? color : ground
        case 1: return tint
        default:
            guard let color, let tint, !sameColor(color, tint) else { return nil }
            return color
        }
    }

    private static func paint(_ attributes: [NSAttributedString.Key: Any], layer: Int) -> UIColor? {
        guard let color = attributes[.backgroundColor] as? UIColor else { return nil }
        let tint = attributes[.mushafTint] as? UIColor
        return paint(color: color, tint: tint,
                     ground: tint == nil ? color : attributes[.mushafWashUnderTint] as? UIColor, layer: layer)
    }

    /// Whether two paints are one color. Two washes of one theme are made separately, and a dynamic
    /// color is only equal to itself, so they are compared as they resolve.
    static func sameColor(_ first: UIColor, _ second: UIColor) -> Bool {
        if first === second || first == second { return true }
        var a: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        var b: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        guard first.getRed(&a.0, green: &a.1, blue: &a.2, alpha: &a.3),
              second.getRed(&b.0, green: &b.1, blue: &b.2, alpha: &b.3) else { return false }
        return abs(a.0 - b.0) < 0.004 && abs(a.1 - b.1) < 0.004 && abs(a.2 - b.2) < 0.004 && abs(a.3 - b.3) < 0.004
    }
}

/// The outline of a painted shape: everything a set of rects covers, as one path with rounded
/// corners. The rects are a color's stretches on the page's rows (`MushafPageLayoutManager`), so
/// their union is a staircase: an ayah that starts mid-line, runs the measure for a few lines and
/// stops mid-line. A staircase has inner corners as well as outer ones, and both are rounded
/// here; a corner between two short steps takes a smaller radius, half the shorter step at most,
/// so two roundings never cross.
enum MushafPaintOutline {
    private struct Corner: Hashable {
        let x: Int
        let y: Int
    }

    static func path(around rects: [CGRect], radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let rects = rects.filter { $0.width > 0 && $0.height > 0 }
        guard !rects.isEmpty else { return path }
        // Every edge of every rect cuts the plane into a grid; each cell is covered or it is not.
        func axis(_ values: [CGFloat]) -> [CGFloat] {
            var kept: [CGFloat] = []
            for value in values.sorted() where kept.last.map({ value - $0 > 0.01 }) ?? true { kept.append(value) }
            return kept
        }
        let xs = axis(rects.flatMap { [$0.minX, $0.maxX] })
        let ys = axis(rects.flatMap { [$0.minY, $0.maxY] })
        func index(of value: CGFloat, in axis: [CGFloat]) -> Int {
            var low = 0, high = axis.count - 1
            while low < high {
                let middle = (low + high) / 2
                if axis[middle] < value - 0.01 { low = middle + 1 } else { high = middle }
            }
            return low
        }
        let columns = xs.count - 1, rows = ys.count - 1
        guard columns > 0, rows > 0 else { return path }
        var covered = [Bool](repeating: false, count: columns * rows)
        for rect in rects {
            let left = index(of: rect.minX, in: xs), right = index(of: rect.maxX, in: xs)
            let top = index(of: rect.minY, in: ys), bottom = index(of: rect.maxY, in: ys)
            for row in top..<bottom {
                for column in left..<right { covered[row * columns + column] = true }
            }
        }
        func isCovered(_ column: Int, _ row: Int) -> Bool {
            column >= 0 && column < columns && row >= 0 && row < rows && covered[row * columns + column]
        }
        // The edges between a covered cell and an uncovered one, each pointing so that the covered
        // cell is on its right: clockwise round a shape, the other way round a hole in it.
        var steps: [Corner: [Corner]] = [:]
        for row in 0..<rows {
            for column in 0..<columns where isCovered(column, row) {
                if !isCovered(column, row - 1) {
                    steps[Corner(x: column, y: row), default: []].append(Corner(x: column + 1, y: row))
                }
                if !isCovered(column + 1, row) {
                    steps[Corner(x: column + 1, y: row), default: []].append(Corner(x: column + 1, y: row + 1))
                }
                if !isCovered(column, row + 1) {
                    steps[Corner(x: column + 1, y: row + 1), default: []].append(Corner(x: column, y: row + 1))
                }
                if !isCovered(column - 1, row) {
                    steps[Corner(x: column, y: row + 1), default: []].append(Corner(x: column, y: row))
                }
            }
        }
        /// The next edge out of `corner`. Where two covered cells touch only at a corner there are
        /// two: the one that turns right keeps each cell to its own loop.
        func step(from corner: Corner, heading: (x: Int, y: Int)?) -> Corner? {
            guard var options = steps[corner], !options.isEmpty else { return nil }
            var pick = 0
            if options.count > 1, let heading {
                let turn = (x: -heading.y, y: heading.x)
                pick = options.firstIndex { ($0.x - corner.x).signum() == turn.x && ($0.y - corner.y).signum() == turn.y } ?? 0
            }
            let taken = options.remove(at: pick)
            steps[corner] = options
            return taken
        }
        for start in steps.keys.sorted(by: { ($0.y, $0.x) < ($1.y, $1.x) }) {
            while let first = step(from: start, heading: nil) {
                var loop = [start]
                var previous = start
                var current = first
                while current != start {
                    loop.append(current)
                    guard let following = step(from: current, heading: (current.x - previous.x, current.y - previous.y)) else { break }
                    previous = current
                    current = following
                }
                // The loop's turns: a corner the outline runs straight through is not one.
                let count = loop.count
                var turns: [CGPoint] = []
                for index in 0..<count {
                    let before = loop[(index + count - 1) % count], here = loop[index], after = loop[(index + 1) % count]
                    let sameWay = (here.x - before.x).signum() == (after.x - here.x).signum()
                        && (here.y - before.y).signum() == (after.y - here.y).signum()
                    if !sameWay { turns.append(CGPoint(x: xs[here.x], y: ys[here.y])) }
                }
                guard turns.count >= 4 else { continue }
                func side(_ index: Int) -> CGFloat {
                    let from = turns[(index + turns.count) % turns.count], to = turns[(index + 1) % turns.count]
                    return abs(to.x - from.x) + abs(to.y - from.y)
                }
                let last = turns[turns.count - 1]
                path.move(to: CGPoint(x: (last.x + turns[0].x) / 2, y: (last.y + turns[0].y) / 2))
                for index in turns.indices {
                    let rounding = min(radius, side(index - 1) / 2, side(index) / 2)
                    if rounding < 0.05 {
                        path.addLine(to: turns[index])
                    } else {
                        path.addArc(tangent1End: turns[index], tangent2End: turns[(index + 1) % turns.count], radius: rounding)
                    }
                }
                path.closeSubpath()
            }
        }
        return path
    }
}

struct MushafPageTextView: UIViewRepresentable {
    /// The mushaf page number this view shows, for the trace (and the view pool).
    var pageNumber: Int = 0
    let attributed: NSAttributedString
    let ranges: [MushafAyahRange]
    /// The wrap width. A non-scrolling `UITextView` whose text container isn't pinned to a width lays the
    /// whole page out on ONE infinitely-wide line (SwiftUI then sizes it from that intrinsic width), so the
    /// container width must be set explicitly - this is what makes the page wrap into lines at all.
    let width: CGFloat
    /// The height of the box the reader lays this view out in (the render's height). The text view takes
    /// its final frame BEFORE its text (see `updateUIView`), so the page is typeset once, not twice.
    let height: CGFloat
    /// The ayah currently being recited, if it is on this page.
    /// The ayah being recited, if it is on this page - tinted in the accent.
    var highlight: (surahID: Int, ayahID: Int)?
    var highlightColor: Color = .accentColor
    /// The word being recited inside `highlight`'s ayah (WordHighlight.swift): washed stronger than
    /// the ayah, found as word `index` of the ayah's run when that run holds exactly `count` words.
    var playingWord: (surahID: Int, ayahID: Int, index: Int, count: Int)? = nil
    /// The surah currently loaded in the player, if any: its heading NAME (not the bismillah) carries the
    /// accent tint while it plays, so the page shows which surah the recitation belongs to.
    var playingSurahID: Int? = nil
    /// The ayah the reader marked by tapping it - tinted grey, and independent of the recitation highlight so
    /// both can be on screen at once.
    var mark: (surahID: Int, ayahID: Int)?
    /// A search-arrival term: the matched substrings WITHIN the given ayah render in the accent color -
    /// the page-mode equivalent of the list's HighlightedSnippet coloring. `words`: the same words by
    /// their place in the ayah, when the search knew them that way (a Match: Root row); the page
    /// then lights those words, whatever their spelling (`placeRanges`).
    var termHighlight: (surahID: Int, ayahID: Int, term: String, words: [Int])? = nil
    /// The in-page find, while its query is live: EVERY matching ayah gets its matched substrings in the
    /// accent, and the WHOLE page drops its tajweed colors so the matches are the only color on it - the
    /// page-mode twin of how matched list rows render (accent snippet, tajweed off).
    /// `words`: under Root, each matching ayah's own words by their place in it, by
    /// `QuranSearchScope.key`; the page lights those where they stand (`placeRanges`), as it does
    /// for an arrival, and looks for the term's spelling only where it cannot line them up.
    var searchHighlight: (matches: [(surahID: Int, ayahID: Int)], term: String, rule: SearchWordRule, words: [Int: [Int]])? = nil
    /// Multi-select: every listed ayah carries the accent selection tint.
    var selected: [(surahID: Int, ayahID: Int)] = []
    /// Bookmarked ayahs on this page: each gets a small bookmark glyph drawn just ABOVE its number ornament,
    /// so page mode shows the same "this one is saved" mark the list rows do (user rule). Drawn as an overlay
    /// subview rather than as text: the fit/justification pipeline composes the page PLAIN and transplants
    /// its tracking runs onto the colored compose BY CHARACTER INDEX, so inserting so much as one glyph into
    /// the colored pass would slide every index after it out of alignment.
    /// `highlight` is the highlighter's color when the bookmark carries one: it paints the badge AND washes
    /// the ayah's range on the page, so the mark you left in the list reader is the same mark you see here.
    var bookmarked: [(surahID: Int, ayahID: Int, highlight: AyahHighlightColor?)] = []
    /// The lit themes' washes on this page (see `ThemeHighlights`): painted under the bookmark washes.
    var themeWashes: [(surahID: Int, ayahID: Int, color: ThemeWashColor)] = []
    /// The page's own colour on a custom theme, which a light theme wash is a step away from (see
    /// `ThemeWashColor.washPaint`). Nil on Light, Dark and System: white or black.
    var washGround: UIColor? = nil
    /// Test Mode's hidden ayahs on this page (`QuranTestMode`). Each draws in clear ink over a faint bar,
    /// with its number ornament still showing: ink and background are attributes that change no layout,
    /// so the page keeps every line where it was, and the ornament says where each ayah is to be tapped.
    var testHidden: [(surahID: Int, ayahID: Int)] = []
    /// Forced distance from each line fragment's top to its baseline - see `MushafRenderedPage.baselineOffset`.
    var baselineOffset: CGFloat = 0
    /// Fragment heights the forced baseline applies to (running text lines, not headings).
    var baselineBand: ClosedRange<CGFloat> = 0...0
    /// PDF-style zoom (user rule: "text page zoom in and out should be the same as PDF"): pinch zooms the
    /// page in and it STAYS zoomed, pan moves around it, and pinching back out stops at the fitted page -
    /// the fit is the maximum zoom-out, exactly like the facsimile. On only for the fitted page; a page
    /// that overflows into a scroll container keeps the old transient magnifier instead (a persistent
    /// zoom inside a vertical scroller fights its pan).
    var zoomsLikePDF: Bool = false
    let onTapAyah: (Int, Int) -> Void
    let onLongPressAyah: (Int, Int) -> Void
    /// A tap on a surah heading (name/basmala) - passes the surah's id.
    var onTapHeading: ((Int) -> Void)? = nil
    /// A DOUBLE tap on a word: (surahID, ayahID, word index over whitespace-split tokens of the
    /// ayah's composed text - the same splitting `WordTokens.tokens` uses). The single-tap
    /// recognizer deliberately does NOT wait for this one to fail: a double tap toggles the ayah
    /// mark twice (a visual no-op) and then opens the word card, which keeps single taps instant.
    var onDoubleTapWord: ((Int, Int, Int) -> Void)? = nil

    private func range(of ayah: (surahID: Int, ayahID: Int)?) -> NSRange? {
        guard let ayah else { return nil }
        return ranges.first { $0.surahID == ayah.surahID && $0.ayahID == ayah.ayahID }?.range
    }

    /// The tints are painted on top of the cached, composed page rather than recomposing it - a background
    /// attribute doesn't change layout, so nothing has to be re-measured as playback moves down the page.
    /// Clamps, sorts and merges overlapping ranges, so the in-place edit touches each run once.
    private static func mergedRanges(_ ranges: [NSRange], limit: Int) -> [NSRange] {
        let clamped = ranges.compactMap { range -> NSRange? in
            let start = max(0, range.location)
            let end = min(limit, range.location + range.length)
            return end > start ? NSRange(location: start, length: end - start) : nil
        }.sorted { $0.location < $1.location }
        var merged: [NSRange] = []
        for range in clamped {
            if let last = merged.last, range.location <= last.location + last.length {
                let end = max(last.location + last.length, range.location + range.length)
                merged[merged.count - 1] = NSRange(location: last.location, length: end - last.location)
            } else {
                merged.append(range)
            }
        }
        return merged
    }

    /// The page with its momentary tints, plus every range the pass painted (for the in-place edit).
    private func highlighted(_ text: NSAttributedString) -> (NSAttributedString, [NSRange]) {
        var tints: [(NSRange, Color)] = [
            (range(of: mark), Color.secondary),
            (range(of: highlight), highlightColor),
        ].compactMap { r, color in r.map { ($0, color) } }

        // Multi-select: every selected ayah carries the accent tint.
        for ayah in selected {
            if let r = range(of: ayah) {
                tints.append((r, highlightColor))
            }
        }

        // The playing surah's heading NAME (never the bismillah - the composer records the name as its own
        // subrange) lights up while that surah is loaded in the player.
        if let playingSurahID, let nameRange = range(of: (playingSurahID, MushafAyahRange.surahNameID)) {
            tints.append((nameRange, highlightColor))
        }

        // The search-arrival snippet: the matched substrings inside the target ayah, in accent FOREGROUND -
        // the page-mode twin of the list's HighlightedSnippet coloring. ONLY a substring that is actually
        // present in the text THIS page shows gets colored. When the term matched through something the
        // page isn't showing (an English query that hit the translation while the page shows Arabic, or a
        // DIFFERENT English translation than the one on the page), there is nothing here to color - so we
        // color nothing. Painting the whole ayah in that case was the "it highlights the whole ayah instead
        // of just the word" bug; the arrival already grey-marks the ayah, so the reader still sees where
        // they landed.
        let termTarget: (ayahRange: NSRange, matches: [NSRange])? = {
            guard let termHighlight,
                  let ayahRange = range(of: (termHighlight.surahID, termHighlight.ayahID)) else { return nil }
            // By place first: a root's words are not one spelling, and a page with its marks hidden
            // spells some of them another way than the term does.
            if !termHighlight.words.isEmpty,
               let placed = Self.placeRanges(of: termHighlight.words, surahID: termHighlight.surahID, ayahID: termHighlight.ayahID,
                                             in: text.string, within: ayahRange), !placed.isEmpty {
                return (ayahRange, placed)
            }
            let exact = Self.matchRanges(of: termHighlight.term, in: text.string, within: ayahRange)
            guard !exact.isEmpty else { return nil }
            return (ayahRange, exact)
        }()

        // The in-page find: the matched substrings for every matching ayah whose match is ON this page.
        // Same rule as the arrival term - an ayah that matched through a script/translation the page isn't
        // showing has no substring here, so it is dropped rather than washed whole (its current-match
        // position is grey-marked separately via `highlightedAyah`).
        let searchTerm = searchHighlight?.term.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let searchIsActive = searchHighlight != nil && !searchTerm.isEmpty
        let searchTargets: [(ayahRange: NSRange, matches: [NSRange])] = {
            guard searchIsActive, let searchHighlight else { return [] }
            return searchHighlight.matches.compactMap { match in
                guard let ayahRange = range(of: (match.surahID, match.ayahID)) else { return nil }
                // By place first (a Root search): a root's words are not one spelling.
                if let places = searchHighlight.words[QuranSearchScope.key(surah: match.surahID, ayah: match.ayahID)],
                   let placed = Self.placeRanges(of: places, surahID: match.surahID, ayahID: match.ayahID,
                                                 in: text.string, within: ayahRange), !placed.isEmpty {
                    return (ayahRange, placed)
                }
                let exact = Self.matchRanges(of: searchTerm, in: text.string, within: ayahRange,
                                             wordRule: searchHighlight.rule)
                guard !exact.isEmpty else { return nil }
                return (ayahRange, exact)
            }
        }()

        // The highlighter's standing washes, resolved before the momentary tints so those paint OVER them:
        // the reciting/marked/selected tint has to win on the ayah it is on, exactly as it does in the list
        // reader, and the highlight comes back when it moves away.
        // Theme washes first, the bookmark highlighter's over them: a highlighted ayah keeps its own
        // color where a lit theme also names it.
        var highlightWashes: [(NSRange, UIColor)] = themeWashes.compactMap { wash in
            guard let range = range(of: (wash.surahID, wash.ayahID)) else { return nil }
            return (range, wash.color.washUIColor(ground: washGround))
        }
        highlightWashes += bookmarked.compactMap { ref in
            guard let color = ref.highlight,
                  let range = range(of: (ref.surahID, ref.ayahID)) else { return nil }
            return (range, color.pageWashUIColor)
        }

        // Test Mode's hidden ayahs, each with its number ornament: the marker that ENDS where its ayah ends
        // (the composer appends the number last; see `updateBookmarkBadges`).
        let markerEntries = testHidden.isEmpty ? [] : ranges.filter { $0.ayahID == MushafAyahRange.ayahMarkerID }
        let hidden: [(ayah: NSRange, marker: NSRange?)] = testHidden.compactMap { ref in
            guard let ayahRange = range(of: ref), NSMaxRange(ayahRange) <= text.length else { return nil }
            let marker = markerEntries.first {
                $0.surahID == ref.surahID && NSMaxRange($0.range) == NSMaxRange(ayahRange)
            }?.range
            return (ayahRange, marker)
        }

        // The recited word's run inside its ayah's run, when the page's tokens agree with the source.
        let wordTint: NSRange? = playingWord.flatMap { word in
            range(of: (word.surahID, word.ayahID)).flatMap { ayahRange in
                QuranWords.range(ofWord: word.index, in: ayahRange, of: text.string as NSString, expecting: word.count)
            }
        }

        guard !tints.isEmpty || !highlightWashes.isEmpty || termTarget != nil || searchIsActive
                || !hidden.isEmpty || wordTint != nil else { return (text, []) }

        var touched: [NSRange] = []
        let mutable = NSMutableAttributedString(attributedString: text)
        // Test Mode's bar goes down FIRST, so every wash and tint below still paints over it: the
        // recitation tint has to show on a hidden ayah for the listener to follow along. It stops short
        // of the ornament, which stays as it always looks.
        for entry in hidden {
            let words = entry.marker.map {
                NSRange(location: entry.ayah.location, length: max(0, $0.location - entry.ayah.location))
            } ?? entry.ayah
            mutable.addAttribute(.backgroundColor, value: Self.testVeilColor, range: words)
            touched.append(entry.ayah)
        }
        Self.layPaint(
            on: mutable,
            washes: highlightWashes,
            tints: tints.map { ($0.0, UIColor($0.1).withAlphaComponent(0.22)) },
            // The recited word, over its ayah's tint.
            word: wordTint.map { ($0, UIColor(highlightColor).withAlphaComponent(0.42)) }
        )
        touched += highlightWashes.map { $0.0 } + tints.map { $0.0 }
        if let wordTint { touched.append(wordTint) }
        // Only when at least one match is actually located ON this page: flatten the page's tajweed to the
        // label color (headings keep their own styling; `> 0` skips the name-only subranges so the heading
        // accent survives) so the accent matches are the only color, exactly like the list's matched rows.
        // If nothing on this page matches (the query hit a script/translation the page isn't showing), the
        // page is left untouched rather than flattened to a plain grey slab with nothing lit.
        if searchIsActive, !searchTargets.isEmpty {
            for entry in ranges where entry.ayahID > 0 && NSMaxRange(entry.range) <= mutable.length {
                mutable.addAttribute(.foregroundColor, value: UIColor.label, range: entry.range)
                touched.append(entry.range)
            }
            for target in searchTargets {
                for range in target.matches {
                    mutable.addAttribute(.foregroundColor, value: UIColor(highlightColor), range: range)
                }
            }
        }
        if let termTarget {
            // The matched ayah drops its tajweed colors while the match is lit - exactly like the list's
            // matched rows - otherwise the accent snippet disappears into the rainbow of rule colors.
            // `termTarget` only exists when a substring was actually located, so this never fires on a
            // cross-translation miss.
            mutable.addAttribute(.foregroundColor, value: UIColor.label, range: termTarget.ayahRange)
            touched.append(termTarget.ayahRange)
            for range in termTarget.matches {
                mutable.addAttribute(.foregroundColor, value: UIColor(highlightColor), range: range)
            }
        }
        // Whatever a flatten just grayed out, the ayah-number ornaments stay accent - the list rows always
        // show them colored. `UIColor(highlightColor)` is the exact color the composer painted them
        // (`config.accent`), so this restores, not recolors; it's a no-op for markers never flattened.
        if (searchIsActive && !searchTargets.isEmpty) || termTarget != nil {
            for entry in ranges where entry.ayahID == MushafAyahRange.ayahMarkerID
                && NSMaxRange(entry.range) <= mutable.length {
                mutable.addAttribute(.foregroundColor, value: UIColor(highlightColor), range: entry.range)
                touched.append(entry.range)
            }
        }
        // Test Mode's clear ink goes on LAST, over every colour above (tajweed, a search's accent, an
        // arrival's snippet), so nothing can paint a hidden word back in. The ornament then gets back the
        // colour the composer drew it in, read off the composed text: usually the accent, but a riwayah's
        // khilaf-numbered ornament has its own (`QiraahTajweedStore.khilafNumberColor`).
        for entry in hidden {
            mutable.addAttribute(.foregroundColor, value: UIColor.clear, range: entry.ayah)
            if let marker = entry.marker {
                text.enumerateAttribute(.foregroundColor, in: marker, options: []) { color, run, _ in
                    if let color {
                        mutable.addAttribute(.foregroundColor, value: color, range: run)
                    } else {
                        mutable.removeAttribute(.foregroundColor, range: run)
                    }
                }
            }
        }
        return (mutable, touched)
    }

    /// Lays the standing washes, then the momentary tints over them, then the recited word.
    ///
    /// Each stops at its ayah's NUMBER. An ayah's range runs on through the word gap after its
    /// number, and on a justified line that gap is stretched, so a tapped ayah's box ran a gap past
    /// the number into the next ayah's side of the line (Abu, 2026-12-12: "look at how it's longer
    /// than the ayah number make the ayah number be the limit"). The gap is given a paint only when
    /// the ayah after it is painted too: any wash for a wash, the same tint for a tint, so a lit
    /// passage or a selection of several ayahs is still one block. What an end is given past its
    /// number and before its first letter is padding, and `MushafPageLayoutManager` adds it.
    ///
    /// A tint replaces the wash on its own ayah (it has to win there) and notes the wash beside it,
    /// because the wash's shape runs on under the tint.
    static func layPaint(on text: NSMutableAttributedString, washes: [(NSRange, UIColor)],
                         tints: [(NSRange, UIColor)], word: (NSRange, UIColor)?) {
        let string = text.string as NSString
        let length = text.length
        func clamped(_ range: NSRange) -> NSRange {
            let start = min(max(0, range.location), length)
            return NSRange(location: start, length: min(length, max(start, NSMaxRange(range))) - start)
        }
        let washStarts = Set(washes.map { $0.0.location })
        for (range, color) in washes {
            let painted = clamped(washStarts.contains(NSMaxRange(range)) ? range : closingAtTheNumber(range, in: string))
            guard painted.length > 0 else { continue }
            text.addAttribute(.backgroundColor, value: color, range: painted)
        }
        for (range, color) in tints {
            let carriesOn = tints.contains {
                $0.0.location == NSMaxRange(range) && MushafPageLayoutManager.sameColor($0.1, color)
            }
            layTint(color, over: clamped(carriesOn ? range : closingAtTheNumber(range, in: string, evenAtItsEnd: true)),
                    in: text)
        }
        if let word {
            layTint(word.1, over: clamped(word.0), in: text, keepingTheTintUnder: true)
        }
    }

    /// `range` without the word gap that follows its ayah's number, when the line runs on after it.
    /// A WASH that ends its paragraph or the page is left whole: nothing shows past the number on
    /// a justified line, and a centered closing line's wash is carried to the margins by its end
    /// (`MushafPageLayoutManager`). A TINT gives the gap up there too (`evenAtItsEnd`), so it keeps
    /// to its ayah on a centered line as it does on every other.
    static func closingAtTheNumber(_ range: NSRange, in text: NSString, evenAtItsEnd: Bool = false) -> NSRange {
        let end = NSMaxRange(range)
        guard range.length > 1, end <= text.length, text.character(at: end - 1) == 0x20 else { return range }
        if !evenAtItsEnd {
            guard end < text.length, ![0x0A, 0x0D, 0x2028, 0x2029].contains(text.character(at: end)) else { return range }
        }
        return NSRange(location: range.location, length: range.length - 1)
    }

    private static func layTint(_ paint: UIColor, over range: NSRange, in text: NSMutableAttributedString,
                                keepingTheTintUnder: Bool = false) {
        guard range.length > 0 else { return }
        var covered: [(NSRange, UIColor)] = []
        var untinted: [NSRange] = []
        text.enumerateAttributes(in: range, options: []) { attributes, run, _ in
            guard attributes[.mushafTint] == nil else { return }
            untinted.append(run)
            if let wash = attributes[.backgroundColor] as? UIColor { covered.append((run, wash)) }
        }
        for (run, wash) in covered {
            text.addAttribute(.mushafWashUnderTint, value: wash, range: run)
        }
        text.addAttribute(.backgroundColor, value: paint, range: range)
        // The recited word sits ON its ayah's tint: the ayah's tint stays the one its lines are
        // joined by, so the gap under the word is the ayah's, not a notch in it.
        for run in keepingTheTintUnder ? untinted : [range] {
            text.addAttribute(.mushafTint, value: paint, range: run)
        }
    }

    /// Test Mode's faint bar where a hidden ayah's words are (see `testHidden`): a neutral tint that reads
    /// on every reading theme, a touch stronger on a dark page.
    private static let testVeilColor = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 1, alpha: 0.10)
            : UIColor(white: 0, alpha: 0.07)
    }

    /// The page's ranges of an ayah's words named by PLACE: `places` count the words of the ayah's
    /// Hafs text (`MorphologyStore`'s numbering, `Outcome.rowWords`). Both sides are read as the
    /// recited word's tint reads them (`QuranWords`): the tokens that carry a letter, so the number
    /// ornament and a standalone ۞ count on neither. Nil when the page does not show those same
    /// words (a translation, a riwayah worded another way, an ayah that runs on to the next page):
    /// the caller then looks for the spelling.
    static func placeRanges(of places: [Int], surahID: Int, ayahID: Int, in fullText: String,
                            within ayahRange: NSRange) -> [NSRange]? {
        let full = fullText as NSString
        guard !places.isEmpty, ayahRange.location >= 0, NSMaxRange(ayahRange) <= full.length,
              let raw = QuranData.shared.ayah(surah: surahID, ayah: ayahID)?.textHafs else { return nil }
        let shown = QuranWords.ranges(in: full.substring(with: ayahRange))
        let wanted = Set(places)
        var lit: [NSRange] = []
        var word = 0
        for (place, token) in WordTokens.tokens(in: raw).enumerated()
        where token.unicodeScalars.contains(where: QuranWords.isArabicLetter) {
            if wanted.contains(place), shown.indices.contains(word) {
                lit.append(NSRange(location: ayahRange.location + shown[word].location, length: shown[word].length))
            }
            word += 1
        }
        return word == shown.count ? lit : nil
    }

    /// Where `term` matches inside `ayahRange` of the page's plain text - using the EXACT SAME range ladder
    /// the list snippet uses (`HighlightedSnippet.matchRanges`: exact normalized substring → Arabic
    /// alef-insensitive skeleton → phrase-prefix), so a real match colors its word in page mode exactly as
    /// it does in the list. `guaranteeMatch` is deliberately OFF: a term that genuinely isn't on the text
    /// this page shows (an English query while the page shows Arabic, or a different translation) yields
    /// no ranges - the caller then leaves the ayah un-painted (just the arrival mark), instead of the old
    /// whole-ayah wash.
    static func matchRanges(of term: String, in fullText: String, within ayahRange: NSRange,
                            wordRule: SearchWordRule = .anywhere) -> [NSRange] {
        let full = fullText as NSString
        guard ayahRange.location >= 0, ayahRange.location + ayahRange.length <= full.length else { return [] }
        // A print-matched page carries its line breaks as U+2028 in place of word spaces; fold them
        // back so a phrase that straddles a printed line still matches. Same UTF-16 length, so the
        // ranges below stay exact.
        // A centered closing line opens on a line break set in place of the space it wrapped off
        // (`applyCenteredTail`): folded back the same way.
        let ayahText = full.substring(with: ayahRange)
            .replacingOccurrences(of: "\u{2028}", with: " ")
            .replacingOccurrences(of: "\n", with: " ")

        return HighlightedSnippet.matchRanges(of: term, in: ayahText, wordRule: wordRule).map { range in
            // `range` is into `ayahText`; convert to a UTF-16 NSRange there, then shift by the ayah's
            // offset within the whole page (both are UTF-16 offsets, so the shift is exact).
            let local = NSRange(range, in: ayahText)
            return NSRange(location: ayahRange.location + local.location, length: local.length)
        }
    }

    func makeUIView(context: Context) -> UIScrollView {
        #if DEBUG
        MushafPagerProbe.trace("makeUIView p\(pageNumber) \(ranges.first.map { "\($0.surahID):\($0.ayahID)" } ?? "?")")
        #endif
        // The page's own TextKit-1 stack, for `MushafPageLayoutManager` (the centered closing line's
        // wash). The text view takes its storage and layout manager from the container it is given.
        let storage = NSTextStorage()
        let manager = MushafPageLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        // NSLayoutManager does not retain its NSTextStorage; the coordinator lives as long as the view.
        context.coordinator.textStorage = storage
        let tv = UITextView(frame: .zero, textContainer: container)
        tv.isEditable = false
        tv.isSelectable = false
        tv.isScrollEnabled = false
        // Never scrolls (above), so it doesn't clip its subviews - but `clipsToBounds` was never what
        // sheared the tashkeel: the text is the view's OWN drawing, rasterised within its bounds whatever
        // this says. A justified line ends flush at both margins, and the ink of a line-initial alif
        // wasla (its ṣād) or a line-final mark routinely overhangs the glyph advance, so the view has to
        // be wider than the column: `ArabicInkBleedHost` (below) makes it so, with the container insets
        // that keep every line exactly where the fitter put it, and the ink draws into the page's
        // horizontal padding, which is what the padding is for (Abu, 2026-10-21: "look at hamzatul wasl
        // its broken").
        tv.clipsToBounds = false
        tv.backgroundColor = .clear
        tv.textContainer.lineFragmentPadding = 0
        tv.adjustsFontForContentSizeCategory = false
        tv.textContainer.widthTracksTextView = false
        tv.textContainer.size = CGSize(width: width, height: .greatestFiniteMagnitude)
        // Don't let the text view's (single-line) intrinsic width fight the SwiftUI frame.
        tv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tv.setContentHuggingPriority(.defaultLow, for: .horizontal)
        // Touch the TextKit-1 layout manager so hit-testing is consistent on iOS 16+ (which defaults to TextKit 2).
        // The delegate is what holds every line's baseline at the body font's position - without it, a line
        // carrying an Uthmani ayah ornament derives its baseline from the ornament font's deeper metrics and
        // its text rides visibly higher than the lines around it.
        tv.layoutManager.delegate = context.coordinator

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tv.addGestureRecognizer(tap)

        // Double tap on a word opens its meaning card (user rule: page mode should offer the word
        // check too). No `tap.require(toFail:)` on purpose - see `onDoubleTapWord`.
        if onDoubleTapWord != nil {
            let doubleTap = UITapGestureRecognizer(target: context.coordinator,
                                                   action: #selector(Coordinator.handleDoubleTap(_:)))
            doubleTap.numberOfTapsRequired = 2
            tv.addGestureRecognizer(doubleTap)
        }

        // A tap only marks an ayah; the actions sheet is the deliberate gesture, so it takes a press. The tap
        // must not also fire when the press wins, hence the dependency.
        let press = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleLongPress(_:))
        )
        tv.addGestureRecognizer(press)
        tap.require(toFail: press)

        // A pointer's secondary (right / two-finger) click - on a Mac running the app as Designed for iPad,
        // or an iPad trackpad - is the natural "act on this ayah" gesture, so it opens the same actions
        // sheet as the long press without the hold. Touches never carry the secondary button, so this
        // recognizer is inert on iPhone/iPad touch input (the plain tap above stays primary-only).
        let secondaryClick = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleSecondaryClick(_:))
        )
        secondaryClick.buttonMaskRequired = .secondary
        // Pointer input ONLY: without this, direct touches can satisfy the recognizer too (the
        // button mask alone does not exclude them on every OS), so a plain fingertip tap opened
        // the actions sheet alongside its selection. Finger taps must select; only a real
        // right/two-finger CLICK (Mac, iPad trackpad) opens the sheet without a hold.
        secondaryClick.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
        // And never after a press: the grid tiles' twin of this recognizer also took a finger held
        // about a second on iPadOS 26.5 (GridTileHoldLayer), which here would present the sheet twice.
        secondaryClick.require(toFail: press)
        tv.addGestureRecognizer(secondaryClick)

        // A right click on a Mac (Designed for iPad) or an iPad trackpad never reaches the recognizer
        // above: the app does not opt into indirect input events, so UIKit hands a secondary click only
        // to a context-menu interaction. This one shows no menu of its own; it routes the click to the
        // long press's actions sheet, and stands aside for a finger (`Coordinator.contextMenuInteraction`).
        if UIDevice.current.userInterfaceIdiom == .pad {
            context.coordinator.pressRecognizer = press
            tv.addInteraction(UIContextMenuInteraction(delegate: context.coordinator))
        }

        if !zoomsLikePDF {
            // The overflowing page keeps the old transient magnifier: the text scales around the fingers
            // and springs back when they lift. A persistent zoom would fight the surrounding vertical
            // scroll container's pan, so it is reserved for the fitted page below.
            let pinch = UIPinchGestureRecognizer(target: context.coordinator,
                                                 action: #selector(Coordinator.handlePinch(_:)))
            tv.addGestureRecognizer(pinch)
        }

        // The page always ships inside a scroll view; on the fitted page it IS the zoomer (PDF-style
        // persistent pinch zoom), on an overflowing page it is inert (no scroll, no zoom) and just holds
        // the text view for the SwiftUI scroll container around it.
        // The page box that the scroll view, the zoom and the SwiftUI frame all see; the text view
        // inside it overhangs by the bleed on each side, and above and below too: the fitted page's
        // squeezed line box puts its first line's tallest marks above the box (see `verticalBleed`).
        let host = ArabicInkBleedHost(textView: tv, verticalBleed: ArabicInkBleedHost.bleed)
        let scroll = PageZoomScrollView()
        scroll.pageView = host
        scroll.pageNumber = pageNumber
        scroll.backgroundColor = .clear
        scroll.showsVerticalScrollIndicator = false
        scroll.showsHorizontalScrollIndicator = false
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.delegate = context.coordinator
        scroll.clipsToBounds = false
        scroll.minimumZoomScale = 1
        if zoomsLikePDF {
            scroll.maximumZoomScale = 5
            scroll.bouncesZoom = true
            // No give at rest: the fitted page must never rubber-band (user rule). Panning while
            // zoomed re-enables the bounce, and clipping turns on only while zoomed too (at rest the
            // page's overhanging tashkeel ink must keep drawing into the horizontal padding - see
            // `tv.clipsToBounds` above) - both in `scrollViewDidZoom`.
            scroll.bounces = false
        } else {
            scroll.maximumZoomScale = 1
            scroll.isScrollEnabled = false
        }
        scroll.addSubview(host)

        context.coordinator.textView = tv
        context.coordinator.pageHost = host
        context.coordinator.scrollView = scroll
        return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) {
        guard let tv = context.coordinator.textView, let host = context.coordinator.pageHost else { return }
        context.coordinator.ranges = ranges
        context.coordinator.onTapAyah = onTapAyah
        context.coordinator.onLongPressAyah = onLongPressAyah
        context.coordinator.onTapHeading = onTapHeading
        context.coordinator.onDoubleTapWord = onDoubleTapWord
        // Before any text assignment below, so the relayout it triggers already sees the new values.
        context.coordinator.forcedBaselineOffset = baselineOffset
        context.coordinator.baselineBand = baselineBand

        // Reassigning `attributedText` forces a full TextKit relayout of the page. This view's parent observes
        // the player, so during recitation EVERY tick re-runs this update for every mounted page - three page
        // relayouts per tick, competing with swipe gestures for the main thread. The composed page is a cached
        // immutable instance and the highlight is a value pair, so "did anything actually change" is an
        // identity + equality check; skip the relayout when nothing did.
        let key: ((surahID: Int, ayahID: Int)?) -> String = { $0.map { "\($0.surahID):\($0.ayahID)" } ?? "" }
        let termKey = termHighlight.map { "\($0.surahID):\($0.ayahID):\($0.term):\($0.words)" } ?? ""
        let selectedKey = selected.map { "\($0.surahID):\($0.ayahID)" }.sorted().joined(separator: ",")
        let searchKey = searchHighlight.map { "\($0.term)#\($0.rule.rawValue)#\($0.matches.map { "\($0.surahID):\($0.ayahID)" }.joined(separator: ","))#\($0.words.keys.sorted().map { "\($0)=\(searchHighlight?.words[$0] ?? [])" }.joined(separator: ","))" } ?? ""
        // The color is part of the key: recoloring a highlight changes the page's wash and its badge while
        // the bookmark set itself is unchanged, and without the color that repaint would be skipped.
        let bookmarkKey = bookmarked
            .map { "\($0.surahID):\($0.ayahID):\($0.highlight?.rawValue ?? "")" }
            .sorted()
            .joined(separator: ",")
        // The theme washes belong in the key for the same reason the bookmark colors do: lighting a
        // theme (or Thematic Highlighting as a whole) changes this page's wash while the text, the
        // bookmarks and the selection all stay put. Leaving it out is what made a toggled highlight
        // appear only after leaving the reader and coming back, which rebuilt the view from scratch.
        let themeKey = themeWashes
            .map { "\($0.surahID):\($0.ayahID):\($0.color.rawValue)" }
            .sorted()
            .joined(separator: ",")
        // The ground too: switching between two light themes (Light and Sepia) changes no trait, so the
        // dynamic wash cannot notice it; only this key can.
        let groundKey = washGround.map { WashRGB($0).key } ?? ""
        // Test Mode's hidden ayahs, for the same reason: revealing one changes nothing else on the page.
        let testKey = testHidden.map { "\($0.surahID):\($0.ayahID)" }.joined(separator: ",")
        // The recited word moves a few times a second; its key change takes the in-place edit path below.
        let wordKey = playingWord.map { "\($0.surahID):\($0.ayahID):\($0.index)/\($0.count)" } ?? ""
        let highlightKey = "\(key(highlight))|\(playingSurahID.map(String.init) ?? "")|\(key(mark))|\(termKey)|\(selectedKey)|\(searchKey)|\(bookmarkKey)|\(themeKey)|\(groundKey)|\(testKey)|\(wordKey)"
        let sameText = context.coordinator.lastAssignedText === attributed
            && context.coordinator.lastWidth == width
            && context.coordinator.lastHeight == height
        if sameText, context.coordinator.lastHighlightKey == highlightKey {
            return
        }
        context.coordinator.lastAssignedText = attributed
        context.coordinator.lastHighlightKey = highlightKey
        context.coordinator.lastWidth = width
        context.coordinator.lastHeight = height

        let (tinted, touched) = highlighted(attributed)
        if sameText, tv.attributedText.length == tinted.length {
            // Only the tints moved (a recitation advance, a tap-mark, a selection): edit the attributes
            // of the ranges that changed IN PLACE, on the existing storage, instead of reassigning the
            // page (Phase 5 step 5). A reassignment regenerated every glyph on the page and re-laid it
            // out on every ayah advance; an attribute edit invalidates the touched lines only.
            let ranges = Self.mergedRanges(context.coordinator.lastTouchedRanges + touched, limit: tinted.length)
            let storage = tv.textStorage
            storage.beginEditing()
            for range in ranges {
                tinted.enumerateAttributes(in: range, options: []) { attributes, run, _ in
                    storage.setAttributes(attributes, range: run)
                }
            }
            storage.endEditing()
            // A highlight is drawn past the lines it is on: its row sits a little lower than the
            // line's fragment, its ends reach past the column, and its corners change when the ayah
            // beside it is lit or let go (`MushafPageLayoutManager`). So more than the edited
            // lines is drawn again.
            for range in ranges { context.coordinator.redrawPaint(around: range) }
        } else {
            // A new typesetting of the page (a refit after the band changed, a rotation): the same text
            // view takes it in place, a clean cut in one frame. (A snapshot crossfade stood here from
            // 2026-09-21 to 09-23: two typesettings of different sizes faded over each other read as a
            // blurred double page on every refit, and it is gone. The blank frames it was meant to
            // cover came from a SwiftUI identity swap of this view, which `MushafPageContent` no longer
            // makes.)
            //
            // The text view takes its final box FIRST, and its text last (2026-09-26). A non-scrolling
            // UITextView resizes its text container to its frame whenever the frame changes, and a
            // container resize discards the whole typesetting. The text used to go in first, typeset in an
            // endless container, and the frame arrived after it (`PageZoomScrollView.layoutSubviews`): the
            // container was cut to the frame's height and every page was shaped and laid out a second
            // time. Measured on the iPad simulator, the two passes were 241 and 213 ms of main thread
            // over eight swipes, about 30 ms per page, landing in the first frames of a drag as the
            // incoming page (two in a spread) mounted: the "laggy" turn. With the box set first, a fresh
            // page's resize happens while it is still empty, and a refit empties the outgoing text before
            // resizing, so nothing but the new text is ever typeset. A zoomed page keeps the old order:
            // its frame is the zoom's, and the scroll view resets the zoom when its size changes.
            let box = CGSize(width: width, height: height)
            if scroll.zoomScale == 1, height > 0, host.frame.size != box {
                if tv.textStorage.length > 0 { tv.textStorage.setAttributedString(NSAttributedString()) }
                host.frame = CGRect(origin: .zero, size: box)
                // The text view's own box NOW, not at the host's next layout pass: the text assigned
                // below must find its final frame already set, which is the whole point of this order.
                tv.frame = host.textFrame(in: host.bounds)
            }
            // Re-pin on every real update: the width changes on rotation / size-class changes.
            tv.textContainer.widthTracksTextView = false
            tv.textContainer.size = host.frame.size == box
                ? box
                : CGSize(width: width, height: .greatestFiniteMagnitude)
            tv.attributedText = tinted
        }
        context.coordinator.lastTouchedRanges = touched
        context.coordinator.updateBookmarkBadges(bookmarked, color: UIColor(highlightColor))
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    static func dismantleUIView(_ uiView: UIScrollView, coordinator: Coordinator) {
        #if DEBUG
        MushafPagerProbe.trace("dismantleUIView p\((uiView as? PageZoomScrollView)?.pageNumber ?? -1)")
        #endif
    }

    final class Coordinator: NSObject, NSLayoutManagerDelegate, UIScrollViewDelegate, UIContextMenuInteractionDelegate {
        /// How long a single tap's ayah mark waits for a possible second tap. UIKit's own double-tap
        /// window is ~0.3 s; this is deliberately a little under it, short enough that a single tap
        /// still feels immediate and long enough that a real double tap always cancels the mark.
        static let doubleTapGrace: TimeInterval = 0.25

        weak var textView: UITextView?
        /// The page box around the text view (`ArabicInkBleedHost`): what the scroll view zooms.
        weak var pageHost: ArabicInkBleedHost?
        weak var scrollView: UIScrollView?
        /// The page's long press, so the right-click interaction can tell a finger's press from a click.
        weak var pressRecognizer: UILongPressGestureRecognizer?
        /// When the actions sheet was last asked for here, so two routes answering one press (the long
        /// press, then the context-menu interaction's own hold) never present it twice.
        private var actedAt: Date = .distantPast
        private var actedSurah = 0
        private var actedAyah = 0
        /// Held for the text view: a layout manager does not retain its storage.
        var textStorage: NSTextStorage?
        var ranges: [MushafAyahRange] = []

        // MARK: PDF-style zoom (fitted page only - the host enables zooming there)

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { pageHost ?? textView }

        /// Bounce and clipping only exist while actually zoomed in: panning a magnified page should feel
        /// like the facsimile's PDFView (and must not slide over the reader's chrome, hence the clip),
        /// but at rest (scale 1) the fitted page stays perfectly still - no rubber-banding (user rule:
        /// fit-to-page never scrolls) - and its overhanging tashkeel ink keeps drawing into the page's
        /// horizontal padding unclipped.
        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            let zoomed = scrollView.zoomScale > 1.001
            scrollView.bounces = zoomed
            scrollView.clipsToBounds = zoomed

            // Keep the page CENTERED whenever it is smaller than the viewport - the below-floor
            // rubber-band included. UIScrollView pins an undersized zoom view to the content origin
            // (top-leading), which is what made pinching out anchor to the far left; PDFView centers
            // its document view itself, and this is the same behavior for the text page.
            let offsetX = max((scrollView.bounds.width - scrollView.contentSize.width) * 0.5, 0)
            let offsetY = max((scrollView.bounds.height - scrollView.contentSize.height) * 0.5, 0)
            scrollView.contentInset = UIEdgeInsets(top: offsetY, left: offsetX, bottom: offsetY, right: offsetX)
        }
        var onTapAyah: ((Int, Int) -> Void)?
        var onLongPressAyah: ((Int, Int) -> Void)?
        var onTapHeading: ((Int) -> Void)?
        var onDoubleTapWord: ((Int, Int, Int) -> Void)?
        var forcedBaselineOffset: CGFloat = 0
        var baselineBand: ClosedRange<CGFloat> = 0...0

        /// The first tap's ayah mark, held for `doubleTapGrace` so a second tap can cancel it.
        var pendingMark: DispatchWorkItem?

        /// Uniform baselines: the paragraph style pins every running-text line BOX to the body font's height,
        /// and this pins where the baseline sits inside that box. TextKit otherwise derives it per line from
        /// the tallest font present, so the Uthmani ornament's deep descender lifted its line's text. Lines
        /// outside the band (surah headings, with their own smaller styles) keep their natural baselines.
        func layoutManager(
            _ layoutManager: NSLayoutManager,
            shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<CGRect>,
            lineFragmentUsedRect: UnsafeMutablePointer<CGRect>,
            baselineOffset: UnsafeMutablePointer<CGFloat>,
            in textContainer: NSTextContainer,
            forGlyphRange glyphRange: NSRange
        ) -> Bool {
            guard forcedBaselineOffset > 0 else { return false }
            // A section set smaller or larger than its page carries its factor on its text: its line
            // boxes scale with it, so its baseline does too. Only running text carries the mark, so
            // no band is needed to tell these lines from a heading's.
            if let storage = layoutManager.textStorage, glyphRange.length > 0 {
                let index = layoutManager.characterIndexForGlyph(at: glyphRange.location)
                if index < storage.length,
                   let scale = storage.attribute(.mushafLineScale, at: index, effectiveRange: nil) as? CGFloat {
                    baselineOffset.pointee = (forcedBaselineOffset * scale).rounded(.up)
                    return true
                }
            }
            guard baselineBand.contains(lineFragmentRect.pointee.height) else { return false }
            baselineOffset.pointee = forcedBaselineOffset
            return true
        }

        // What the text view currently displays, so `updateUIView` can skip the full TextKit relayout when
        // nothing visible changed (see the note there).
        var lastAssignedText: NSAttributedString?
        var lastHighlightKey = ""
        var lastWidth: CGFloat = 0
        var lastHeight: CGFloat = 0
        /// The ranges the last tint pass painted, so the next in-place pass can restore them.
        var lastTouchedRanges: [NSRange] = []

        /// The bookmark glyphs currently drawn over the page, so each update can clear the previous set.
        private var bookmarkBadges: [UIImageView] = []

        /// Marks the lines of `range` for redrawing, with a line's height over and under them and
        /// the page's side padding beside them.
        func redrawPaint(around range: NSRange) {
            guard let tv = textView, range.length > 0, NSMaxRange(range) <= tv.textStorage.length else { return }
            let manager = tv.layoutManager
            let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            guard glyphs.length > 0 else { return }
            let first = manager.lineFragmentRect(forGlyphAt: glyphs.location, effectiveRange: nil)
            let last = manager.lineFragmentRect(forGlyphAt: NSMaxRange(glyphs) - 1, effectiveRange: nil)
            let area = first.union(last)
                .insetBy(dx: -ArabicInkBleedHost.bleed, dy: -max(first.height, last.height))
                .offsetBy(dx: tv.textContainerInset.left, dy: tv.textContainerInset.top)
            // The text is drawn by a view inside the text view, not by the text view itself.
            tv.setNeedsDisplay(area)
            for view in tv.subviews where !(view is UIImageView) {
                view.setNeedsDisplay(tv.convert(area, to: view))
            }
        }

        /// Draws a small bookmark just above each bookmarked ayah's number ornament.
        ///
        /// The ornament's own character range is already recorded by the composer (`ayahMarkerID`), but ALL
        /// of a page's markers share that sentinel id - so a marker is matched to its ayah by the fact that it
        /// is the tail of that ayah's range (the composer appends the number last, then records both ranges).
        /// The badge is a plain non-interactive subview: it must not intercept the taps and presses that
        /// select the ayah underneath it.
        /// `color` is the fallback for a plain bookmark; a highlighted one paints in its own color instead.
        func updateBookmarkBadges(_ refs: [(surahID: Int, ayahID: Int, highlight: AyahHighlightColor?)],
                                  color: UIColor) {
            for badge in bookmarkBadges { badge.removeFromSuperview() }
            bookmarkBadges.removeAll()

            guard let tv = textView, !refs.isEmpty, tv.textStorage.length > 0 else { return }
            let markerRanges = ranges.filter { $0.ayahID == MushafAyahRange.ayahMarkerID }
            guard !markerRanges.isEmpty else { return }
            tv.layoutManager.ensureLayout(for: tv.textContainer)

            for ref in refs {
                guard let ayahRange = ranges.first(where: {
                    $0.surahID == ref.surahID && $0.ayahID == ref.ayahID
                })?.range else { continue }
                // The marker that ENDS where this ayah ends is this ayah's number.
                guard let marker = markerRanges.first(where: {
                    NSMaxRange($0.range) == NSMaxRange(ayahRange) && $0.surahID == ref.surahID
                })?.range, NSMaxRange(marker) <= tv.textStorage.length else { continue }

                // The ornament ITSELF, not the composer's " ٢ " with its padding spaces - the badge points at
                // the number.
                let ornament = marker.length > 2
                    ? NSRange(location: marker.location + 1, length: marker.length - 2)
                    : marker
                let glyphs = tv.layoutManager.glyphRange(forCharacterRange: ornament, actualCharacterRange: nil)
                guard glyphs.length > 0 else { continue }
                // `enumerateEnclosingRects`, NOT `boundingRect`: the page is right-to-left with LTR number
                // runs inside it, and `boundingRect` returns the UNION over the bidi runs - which on a mushaf
                // line came out as the whole ayah's extent, so every badge sat centred over its ayah instead
                // of over its number. The enclosing rects follow the real visual runs (this is how selection
                // highlights are drawn), and the first one is the ornament's own box.
                var found: CGRect?
                tv.layoutManager.enumerateEnclosingRects(
                    forGlyphRange: glyphs,
                    withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                    in: tv.textContainer
                ) { candidate, stop in
                    found = candidate
                    stop.pointee = true
                }
                guard var rect = found, rect.height > 0, rect.width > 0 else { continue }
                rect.origin.x += tv.textContainerInset.left
                rect.origin.y += tv.textContainerInset.top
                // `rect` places the badge on its LINE; the number's own ink centers it. The glue that
                // ties a number to its last word (a space and a word joiner) shapes into one cluster
                // with the medallion, so `rect` is the medallion AND that space, and a justified line
                // stretches the space: the badge sat half a gap off its number, further the looser
                // the line (Abu, 2026-12-12: "why is the bookmark logo off and not centered").
                let ink = tv.layoutManager.inkBounds(forCharacterRange: marker)
                let center = ink.map { $0.midX + tv.textContainerInset.left } ?? rect.midX

                // Deliberately TINY - a hint, not a second ornament. Sized off the line box so it still
                // scales with the page's fitted font, but kept well under the ayah number's own size (user
                // rule: "keep it small, like a very small thing above it") and tucked close in above it.
                var side = min(max(rect.height * 0.15, 4), 7)
                // It stands in the air over the number, inside the row the ayah's highlight fills
                // (`MushafPageLayoutManager.paintedRow`), so a tapped or colored ayah's box holds
                // its bookmark and does not cut through it. `rect` is the line's FRAGMENT, whose
                // top is not the row's: placed off the fragment, the mark stood half out of the box.
                var top = rect.minY - side * 0.25
                if let ink, let row = (tv.layoutManager as? MushafPageLayoutManager)?.paintedRow(forGlyphAt: glyphs.location) {
                    let air = ink.minY - row.top
                    side = min(side, max(4, air - 2))
                    top = row.top + max(1, (air - side) / 2) + tv.textContainerInset.top
                }
                let image = UIImage(systemName: "bookmark.fill")?
                    .withConfiguration(UIImage.SymbolConfiguration(pointSize: side, weight: .semibold))
                guard let image else { continue }

                let badge = UIImageView(image: image)
                badge.tintColor = ref.highlight.map { UIColor($0.color) } ?? color
                badge.contentMode = .scaleAspectFit
                badge.isUserInteractionEnabled = false
                badge.frame = CGRect(x: center - side / 2, y: top, width: side, height: side)
                tv.addSubview(badge)
                bookmarkBadges.append(badge)
            }
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let (surahID, ayahID) = ayah(at: gesture.location(in: textView)) else { return }
            // `<= 0` also covers the name-only subrange sentinel, should a hit ever resolve to it.
            if ayahID <= 0 {
                onTapHeading?(surahID)
                return
            }
            guard onDoubleTapWord != nil else {
                onTapAyah?(surahID, ayahID)
                return
            }
            // A double tap must not disturb the ayah mark (Abu, 2026-09-16: "when i double tap a word
            // dont affect select"). The single-tap recognizer cannot use `require(toFail:)` here
            // without making EVERY tap wait for the double-tap timeout, so the mark is deferred by
            // that much instead and cancelled when the second tap lands: one tap still marks with no
            // perceptible delay, two taps open the word card and leave the mark exactly as it was.
            // (The earlier code let both taps through, on the theory that two toggles cancel out; they
            // are two separate writes, so the ayah visibly flickered and any interleaving left it wrong.)
            pendingMark?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.pendingMark = nil
                self.onTapAyah?(surahID, ayahID)
            }
            pendingMark = work
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.doubleTapGrace, execute: work)
        }

        /// Double tap on a word: resolves which whitespace-split token of the ayah's composed text
        /// sits under the fingers and hands (surah, ayah, word index) up. The index is over the SAME
        /// splitting `WordTokens.tokens` uses, so the presenter's tokens/glosses line up; the ayah's
        /// trailing number ornament is one extra final token, which the presenter's bounds check drops.
        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            // The first tap's deferred mark: drop it, whatever this double tap resolves to. A double
            // tap that lands between words opens nothing, and it must still not toggle the ayah.
            pendingMark?.cancel()
            pendingMark = nil
            guard gesture.state == .ended, let tv = textView, tv.textStorage.length > 0 else { return }
            let point = gesture.location(in: tv)
            let location = CGPoint(x: point.x - tv.textContainerInset.left, y: point.y - tv.textContainerInset.top)
            var fraction: CGFloat = 0
            let index = tv.layoutManager.characterIndex(
                for: location,
                in: tv.textContainer,
                fractionOfDistanceBetweenInsertionPoints: &fraction
            )
            guard index >= 0, index < tv.textStorage.length else { return }
            guard let entry = ranges.first(where: { NSLocationInRange(index, $0.range) }),
                  entry.ayahID > 0 else { return }
            let storage = tv.textStorage.string as NSString
            // A double tap on the space between words picks nothing - same rule as the list's word tap.
            let tappedChar = storage.substring(with: storage.rangeOfComposedCharacterSequence(at: index))
            guard tappedChar.rangeOfCharacter(from: .whitespacesAndNewlines.inverted) != nil else { return }
            // The word's index = tokens in the ayah's text up to and including the tapped character, minus one.
            let upToTap = storage.substring(
                with: NSRange(location: entry.range.location, length: index - entry.range.location + 1)
            )
            let wordIndex = upToTap.split(whereSeparator: { $0.isWhitespace }).count - 1
            guard wordIndex >= 0 else { return }
            onDoubleTapWord?(entry.surahID, entry.ayahID, wordIndex)
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            // Fire once, when the press is recognized - not on every move that follows.
            guard gesture.state == .began else { return }
            actOnAyah(at: gesture.location(in: textView))
        }

        /// A pointer's secondary (right / two-finger) click: the Mac-and-trackpad twin of the long press,
        /// routed to the exact same per-ayah actions sheet.
        @objc func handleSecondaryClick(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended else { return }
            actOnAyah(at: gesture.location(in: textView), dedupe: true)
        }

        /// A right click on a Mac or an iPad trackpad (see where the interaction is added). No menu: the
        /// click opens the actions sheet. A finger's press belongs to the long press, so while it holds a
        /// touch, or just acted, this stands aside.
        func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                    configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
            if let press = pressRecognizer,
               press.numberOfTouches > 0 || press.state == .began || press.state == .changed {
                return nil
            }
            let point = textView.map { $0.convert(location, from: interaction.view) } ?? location
            DispatchQueue.main.async { [weak self] in self?.actOnAyah(at: point, dedupe: true) }
            return nil
        }

        /// The long press's work: the ayah's actions sheet, or a heading's tap (there are no per-ayah
        /// actions to offer on a heading).
        /// `dedupe`: a right click arrives here twice (the secondary-click recognizer AND the context
        /// menu interaction fire for one press), so a second arrival for the SAME ayah within a moment
        /// is dropped. Keyed to the ayah, not to time alone: a flat 1.5 s window also swallowed a right
        /// click on the NEXT ayah once the first sheet was dismissed.
        private func actOnAyah(at point: CGPoint, dedupe: Bool = false) {
            guard let (surahID, ayahID) = ayah(at: point) else { return }
            if dedupe, actedSurah == surahID, actedAyah == ayahID, Date().timeIntervalSince(actedAt) < 1.5 { return }
            actedAt = Date()
            actedSurah = surahID
            actedAyah = ayahID
            if ayahID <= 0 {
                onTapHeading?(surahID)
            } else {
                onLongPressAyah?(surahID, ayahID)
            }
        }

        /// Pinch-to-magnify (composed pages only - the PDF facsimile zooms through PDFKit). The transform
        /// anchors at the pinch centre and follows it as the fingers move, so the reader can pan while
        /// zoomed by dragging the pinch; lifting the fingers springs the page back to rest. Transient by
        /// design: a persistent zoom would fight the pager's swipe, the tap targets, and the fit-to-page
        /// layout all at once.
        @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            guard let tv = textView else { return }
            switch gesture.state {
            case .began, .changed:
                // Zoom out is meaningless on a page fitted to its box - clamp to [1, 5].
                let currentScale = tv.transform.a
                var factor = gesture.scale
                if currentScale * factor < 1 { factor = 1 / currentScale }
                if currentScale * factor > 5 { factor = 5 / currentScale }
                // `location(in:)` converts through the current transform, so the anchor stays under the
                // fingers across updates. Draw the zoomed page over its neighbours' chrome, not under it.
                let center = gesture.location(in: tv)
                let anchor = CGPoint(x: center.x - tv.bounds.midX, y: center.y - tv.bounds.midY)
                tv.transform = tv.transform
                    .translatedBy(x: anchor.x, y: anchor.y)
                    .scaledBy(x: factor, y: factor)
                    .translatedBy(x: -anchor.x, y: -anchor.y)
                gesture.scale = 1
                tv.layer.zPosition = 1
            case .ended, .cancelled, .failed:
                UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.85,
                               initialSpringVelocity: 0, options: [.allowUserInteraction]) {
                    tv.transform = .identity
                } completion: { _ in
                    tv.layer.zPosition = 0
                }
            default:
                break
            }
        }

        /// The ayah whose glyphs sit under `point`, in the text view's coordinates.
        private func ayah(at point: CGPoint) -> (surahID: Int, ayahID: Int)? {
            guard let tv = textView, tv.textStorage.length > 0 else { return nil }
            let location = CGPoint(x: point.x - tv.textContainerInset.left, y: point.y - tv.textContainerInset.top)
            var fraction: CGFloat = 0
            let index = tv.layoutManager.characterIndex(
                for: location,
                in: tv.textContainer,
                fractionOfDistanceBetweenInsertionPoints: &fraction
            )
            guard index >= 0, index < tv.textStorage.length else { return nil }
            for entry in ranges where NSLocationInRange(index, entry.range) {
                return (entry.surahID, entry.ayahID)
            }
            return nil
        }
    }
}

/// A sheet the actions sheet hands OFF to its parent rather than presenting itself - see `AyahActionsSheet`.

/// The one-time broad Quran warm the app kicks under the launch cover. Moved out of the app entry file so
/// the warming lives with the Quran module (Al-Quran's entry can call it too) - it lives here because it
/// warms the mushaf render caches, which are defined in this file's iOS-only section.
enum QuranLaunchWarmup {
    private static var didScheduleStudyPacks = false

    /// The topic and morphology packs (574 KB and 835 KB of JSON, and a root and lemma index of about
    /// 77k word locations), parsed off-main 5 s after the reveal on the full tier only. They used to
    /// parse for every user under the launch cover, from the Quran tab's task, competing with the Quran
    /// decode (Quality Guide F5), and then for every user 5 s after it; they wait for the Quran tab to be
    /// opened now (`TabVisits`). On the reduced tier the Quran search field's focus warms them, and
    /// anything else that reads them first parses them then. Once per session.
    @MainActor
    static func scheduleStudyPacksAfterReveal() {
        guard !didScheduleStudyPacks else { return }
        didScheduleStudyPacks = true
        Task { @MainActor in
            await AppReveal.waitUntilRevealed()
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            await TabVisits.waitForVisit(to: [.quran])
            guard !AppPerformance.shouldAvoidBroadPrewarm else { return }
            QuranTopicsStore.prewarm()
            MorphologyStore.prewarm()
            // The word card's Grammar page (a double tap away in either reader).
            WordGrammarStore.prewarm()
        }
    }

    /// Warms the most-likely-first surahs (reading position, a bookmark, a favorite, al-Fatihah/al-Baqarah)
    /// before the rest, composes the last-read mushaf pages when page mode is on, then fills in every
    /// remaining surah - yielding + sleeping between each so the Adhan tab stays responsive. Runs on the
    /// main actor (it reads `settings`) and once per session (the shared `didBroadPrewarm` flag).
    @MainActor
    static func prewarmAll() async {
        let quranData = QuranData.shared
        let settings = Settings.shared

        await quranData.waitUntilCoreLoaded()
        if Task.isCancelled || QuranData.didBroadPrewarm { return }

        // Warm the most-likely-first surahs (reading position, a bookmark, a favorite, al-Fatihah/al-Baqarah)
        // before the rest, so the surah a user is most likely to open is ready first.
        let priority = [
            settings.lastReadSurah > 0 ? settings.lastReadSurah : 1,
            settings.bookmarkedAyahs.first?.surah,
            settings.favoriteSurahs.first,
            1, 2
        ].compactMap { $0 }

        var seen = Set<Int>()
        for id in priority where seen.insert(id).inserted {
            if Task.isCancelled { return }
            if let surah = quranData.surah(id) {
                // Priority surahs (the ones a user actually opens first) also warm their search blobs,
                // so the first in-surah search keystroke never pays the one-time build.
                SurahView.prewarm(surah: surah, settings: settings, includeSearchBlobs: true)
                await Task.yield()
            }
        }

        // The last-read surah's neighbours (the likely next taps) join the priority set on every
        // tier, off the main actor. [2026-09-04, Phase 5 step 9: this is where the sweep now STOPS.
        // The all-114-surah walk that followed pushed 6,236 strings through a 5,000-entry cache that
        // evicted itself mid-sweep, and cost every launch a utility-queue pass over surahs most
        // sessions never open. A cold surah builds its own caches on the way in, off the reveal.]
        let last = settings.lastReadSurah
        let neighbours = [last - 1, last + 1, last - 2, last + 2].filter { (1...114).contains($0) }
        var neighbourSurahs: [Surah] = []
        for id in neighbours where seen.insert(id).inserted {
            if let surah = quranData.surah(id) { neighbourSurahs.append(surah) }
        }
        // Claimed here so the Quran tab's own prewarm never starts a second pass.
        QuranData.didBroadPrewarm = true
        if !neighbourSurahs.isEmpty {
            await SurahView.prewarmOffMain(surahs: neighbourSurahs, settings: settings)
        }
        if Task.isCancelled { return }

        // Composing a ring of mushaf pages is exactly the class of work a reduced-tier device can't
        // afford at launch.
        guard !AppPerformance.shouldAvoidBroadPrewarm else { return }

        // Page mode means the Quran tab opens straight into the mushaf, so also compose the last-read pages
        // now - with the geometry persisted from the last session - instead of making the reveal pay for the
        // first page's ~12 fit passes. The fits run on the prewarm queue; the pagination itself is the only
        // main-actor piece, so give the runloop a turn first and keep it off the current transaction.
        if settings.quranPageMode, settings.lastReadSurah > 0 {
            await Task.yield()
            // Compose OFF the main actor (the same path QuranView's own .task uses; the builder is
            // idempotent), then read the cached result. The old direct `pages(...)` call ran the
            // full 6,236-ayah pagination ON the main actor, squarely inside the under-cover tab
            // walk - on older hardware that contention stretched the launch far past the settles.
            await MushafPagination.buildInBackground(quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
            if Task.isCancelled { return }
            let pages = MushafPagination.pages(quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
            if let index = MushafPagination.pageIndex(
                surahID: settings.lastReadSurah,
                ayahID: settings.lastReadAyah > 0 ? settings.lastReadAyah : nil,
                in: pages
            ) {
                MushafPageRenderCache.prewarmAtLaunch(pages: pages, around: index)
            }
            await Task.yield()
            // And the fit numbers of the rest of the book, so any page turned or jumped to is one
            // cheap compose from drawn.
            await MushafPageRenderCache.prewarmBookMetrics()
        }
    }
}

#if DEBUG
extension MushafPagination {
    /// "-dumpPrintTokens": every riwayah's pages, ayah by ayah, with the number of space-separated
    /// tokens the composer will set for that ayah (its words; the ayah-number ornament is one more
    /// token, added by the composer). Written to Documents/printtokens.json. This is the ground truth
    /// the printed-line tables are built against (pipeline/printlines_build.py), so the tables index
    /// the app's OWN tokens and ayah ids - never a re-derivation of either from the raw texts.
    static func dumpPrintTokens(quranData: QuranData) {
        var out: [String: [[Any]]] = [:]
        for option in Settings.Riwayah.allOptions {
            let tag = Settings.Riwayah.canonicalTag(option.tag)
            let key = tag.isEmpty
                ? "Hafs"
                : (QiraahTajweedStore.fileName(for: tag)?.replacingOccurrences(of: "Tajweed", with: "") ?? tag)
            let qiraah: String? = tag.isEmpty ? nil : tag
            var pageList: [[Any]] = []
            for page in pages(quran: quranData.quran, qiraah: qiraah) {
                var ayahs: [[Int]] = []
                for segment in page.segments {
                    for ayah in segment.ayahs {
                        let text = ayah.rawArabicText(surahId: segment.surah.id, qiraahOverride: qiraah ?? "Hafs")
                        let tokens = text.split(separator: " ", omittingEmptySubsequences: true).count
                        ayahs.append([segment.surah.id, ayah.id, tokens])
                    }
                }
                pageList.append([page.page, ayahs])
            }
            out[key] = pageList
            print("PRINT TOKENS: \(key) \(pageList.count) pages")
        }
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
              let data = try? JSONSerialization.data(withJSONObject: out) else {
            print("PRINT TOKENS: write failed")
            return
        }
        let url = documents.appendingPathComponent("printtokens.json")
        try? data.write(to: url)
        print("PRINT TOKENS: wrote \(url.path) (\(data.count) bytes)")
        fflush(stdout)
    }
}
#endif

#if DEBUG
extension MushafPageRenderCache {
    /// "-auditPageStretch [width height]": fits every page of the displayed riwayah at one text
    /// geometry (the iPhone 17 Pro's full-chrome page by default) and writes one row per line of
    /// running text to Documents/page-stretch.tsv: how full the line is at its natural gaps, and
    /// how far each gap was opened to reach the margin, in ems. The measure behind any change to
    /// the balance pass: sort by `gapEm` and the worst-set lines of the whole mushaf are on top.
    static func auditPageStretch(quranData: QuranData) {
        let args = ProcessInfo.processInfo.arguments
        var width: CGFloat = 378, height: CGFloat = 522.3
        if let i = args.firstIndex(of: "-auditPageStretch"), i + 2 < args.count,
           let w = Double(args[i + 1]), let h = Double(args[i + 2]) {
            width = CGFloat(w); height = CGFloat(h)
        }
        let config = MushafComposeConfig.current()
        let pages = MushafPagination.pages(quran: quranData.quran, qiraah: config.displayQiraah)
        var rows = ["page\tline\tlines\tsurah\tayah\tclosing\tcentered\tgaps\tfill\tgapEm\tsize\ttracking\textraSpacing\theight\tscale\tfitted"]
        for page in pages {
            let composer = MushafPageComposer(page: page, config: config)
            let metrics = fitMetrics(composer: composer, width: width, height: height)
            let composed = composer.attributed(size: metrics.size, colored: false,
                                               extraLineSpacing: metrics.extraSpacing, width: width,
                                               spaceTracking: metrics.spaceTracking)
            let text = composed.text
            let string = text.string as NSString
            let stack = MushafPageComposer.layoutStack(for: text, width: width)
            var lines: [(range: NSRange, used: CGFloat)] = []
            var glyph = 0
            while glyph < stack.manager.numberOfGlyphs {
                var glyphs = NSRange()
                let used = stack.manager.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: &glyphs)
                lines.append((stack.manager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil), used.width))
                glyph = NSMaxRange(glyphs)
            }
            let pageHeight = MushafPageComposer.layoutHeight(of: text, width: width)
            for (index, line) in lines.enumerated() where line.range.length > 0 {
                guard let ayah = composed.ranges.first(where: { $0.ayahID > 0 && NSLocationInRange(line.range.location, $0.range) })
                else { continue }
                let style = text.attribute(.paragraphStyle, at: line.range.location, effectiveRange: nil) as? NSParagraphStyle
                var contentEnd = NSMaxRange(line.range)
                while contentEnd > line.range.location,
                      [0x20, 0x0A, 0x2028].contains(string.character(at: contentEnd - 1)) { contentEnd -= 1 }
                var gaps = 0
                var opened: CGFloat = 0
                var bare: CGFloat = 0
                for c in line.range.location..<contentEnd where string.character(at: c) == 0x20 {
                    gaps += 1
                    opened += (text.attribute(.tracking, at: c, effectiveRange: nil) as? CGFloat) ?? 0
                    if let font = text.attribute(.font, at: c, effectiveRange: nil) as? UIFont {
                        bare += (" " as NSString).size(withAttributes: [.font: font]).width
                    }
                }
                let content = NSMutableAttributedString(attributedString: text.attributedSubstring(
                    from: NSRange(location: line.range.location, length: contentEnd - line.range.location)))
                content.removeAttribute(.tracking, range: NSRange(location: 0, length: content.length))
                let natural = content.size().width
                // The gap is read against the line's own type, which a sized section sets apart from the page's.
                let lineSize = (text.attribute(.font, at: line.range.location, effectiveRange: nil) as? UIFont)?.pointSize ?? metrics.size
                let paragraph = string.paragraphRange(for: NSRange(location: line.range.location, length: 0))
                let closing = NSMaxRange(line.range) >= NSMaxRange(paragraph)
                rows.append([
                    "\(page.page)", "\(index + 1)", "\(lines.count)", "\(ayah.surahID)", "\(ayah.ayahID)",
                    closing ? "1" : "0", style?.alignment == .center ? "1" : "0", "\(gaps)",
                    String(format: "%.3f", natural / width),
                    String(format: "%.3f", gaps > 0 ? opened / CGFloat(gaps) / lineSize : 0),
                    String(format: "%.2f", metrics.size), String(format: "%.2f", metrics.spaceTracking),
                    String(format: "%.2f", metrics.extraSpacing), String(format: "%.1f", pageHeight),
                    String(format: "%.3f", (text.attribute(.mushafLineScale, at: line.range.location, effectiveRange: nil) as? CGFloat) ?? 1),
                    String(format: "%.1f", metrics.measured)
                ].joined(separator: "\t"))
                _ = bare
            }
            if page.page % 50 == 0 { NSLog("PAGESTRETCH fitted %d of %d", page.page, pages.count) }
        }
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let url = documents.appendingPathComponent("page-stretch.tsv")
        try? rows.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        NSLog("PAGESTRETCH wrote %@ (%d rows, %.0fx%.1f)", url.path, rows.count - 1, Double(width), Double(height))
    }
}
#endif


#if DEBUG
/// The page reader on a REAL page of the shipped mushaf - Al-Kahf (18), whose long prose lines are
/// where the fit's line-breaking actually shows. Nothing here is mocked: the segments come out of
/// `QuranData.shared`, so the text, the ayah numbering and the print line table are the shipped ones.
///
/// `-pageFitLog` is the companion to these: the numbers (rendered height vs visible band, font size,
/// FITTED / SCALED-TO-BAND / OVERFLOW-SCROLL) print to the console in a simulator run.
private struct MushafReaderPreviewHost: View {
    /// Starts folded, which is the state the 2026-10-07 spacing work was about.
    var collapsed: Bool
    var fitPage: Bool = true

    @State private var highlighted: HighlightedAyahRef?
    @State private var searchActive = false
    @State private var chromeCollapsed = false

    var body: some View {
        let surah = AlIslamPreviewData.quranData.quran.first(where: { $0.id == 18 })
            ?? AlIslamPreviewData.surah
        SurahPageReader(
            surah: surah,
            initialAyah: 1,
            highlightedAyah: $highlighted,
            searchActive: $searchActive,
            chromeCollapsed: $chromeCollapsed
        ) { part in
            // The host owns the bottom controls. A stand-in row of the right HEIGHT is what matters
            // for a fit preview: the band it leaves is what the page is typeset into.
            switch part {
            case .bar:
                HStack(spacing: 12) {
                    Image(systemName: "list.bullet.rectangle")
                    Image(systemName: "magnifyingglass")
                    Spacer()
                    Text("Hafs").font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 20)
                .frame(height: 38)
            case .nowPlaying:
                EmptyView()
            }
        }
        // Seeded through `seedPersisted` (restored on disappear), NOT written directly: the canvas
        // shares its defaults with ordinary runs of the app on the same simulator, and a `quranPageMode`
        // or fold flag left behind by a preview is a real state change to the installed app.
        .onAppear {
            AlIslamPreviewData.seedPersisted("quranPageMode", true)
            AlIslamPreviewData.seedPersisted("mushafFitPage", fitPage)
            AlIslamPreviewData.seedPersisted(mushafBarsCollapsedKey, collapsed)
        }
        .onDisappear { AlIslamPreviewData.restoreSeededDefaults() }
    }
}

/// FOLDED. The fold hands back the controls row, and because an ordinary Hafs page is print-matched it
/// is WIDTH-bound - the font cannot grow into that height. Before 2026-10-07 the surplus pooled under
/// the last line while the top sat tight against the pill. Check here that the air above the first
/// line and below the last now match (`printMatchedCentres` + the -4 nudge).
#Preview("Mushaf - folded (even top/bottom air)") {
    AlIslamPreviewContainer {
        MushafReaderPreviewHost(collapsed: true)
    }
}

/// UNFOLDED, the same page. The two previews side by side are the real test of the 10-07 change: the
/// page should read the same way in both, not tight-top-with-a-hole-below in one of them.
#Preview("Mushaf - unfolded") {
    AlIslamPreviewContainer {
        MushafReaderPreviewHost(collapsed: false)
    }
}

/// Fit Page OFF: the page keeps the reader's own font size and SCROLLS. The scroll container only
/// exists on this path - a fitted page must never scroll or rubber-band - so it is worth seeing.
#Preview("Mushaf - fit off (scrolls)") {
    AlIslamPreviewContainer {
        MushafReaderPreviewHost(collapsed: false, fitPage: false)
    }
}
#endif

/// The reader's typed jump (Go to Page, Go to Juz): a number pad in a card, in a popover at the
/// button that asked for it. It was an alert in the middle of the screen; Abu wants every prompt to
/// come out of the thing it is about (2026-12-12). A popover keeps clear of the keyboard by itself,
/// which is what the alert was for: the reader ignores the keyboard inset so the page never resizes.
private struct TypedJumpCard: View {
    let title: LocalizedStringKey
    /// "1 – 604", the numbers the field takes, in the reader's digits.
    let range: String
    @Binding var text: String
    let tint: Color
    let onGo: () -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    private var number: Int? {
        Int(text.normalizingArabicIndicDigitsToWestern.trimmingCharacters(in: .whitespaces))
    }

    var body: some View {
        VStack(spacing: 12) {
            Text(title)
                .font(.headline)
            TextField(range, text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.title3.monospacedDigit())
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .focused($focused)
                .submitLabel(.go)
                .onSubmit { if number != nil { onGo() } }
            HStack(spacing: 10) {
                Button { dismiss() } label: {
                    Text("Cancel").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Button { onGo() } label: {
                    Text("Go").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                // Dimmed, not `.disabled`: a disabled prominent button turned into a black pill on
                // the popover's glass.
                .opacity(number == nil ? 0.45 : 1)
                .allowsHitTesting(number != nil)
            }
        }
        .tint(tint)
        .padding(16)
        .popoverCardWidth(250)
        .qiraahCardPresentation()
        .onAppear { focused = true }
    }
}

#endif
