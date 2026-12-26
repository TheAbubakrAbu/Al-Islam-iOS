import Foundation
import Compression

// The reader for the app's bundled hadith packs (.hpk) - every collection ships INSIDE the app, so
// nothing is ever downloaded, and nothing the reader isn't looking at is ever in memory.
//
// Why a pack and not the raw JSON: the 17 books are 75 MB of JSON. Bundled as-is that is 75 MB of
// install footprint, and opening one meant decoding megabytes of JSON into Swift Strings on the
// device - the whole shelf resident at once once the launch prewarm had run. The packs are 24 MB
// total, and reading is: map the file (no resident cost), decompress ONE block (1.6-2.1 MB raw,
// `blockTargetBytes` 2 MiB in the packer), hand back the strings inside it.
//
// FILE LAYOUT (little-endian throughout; written by Hadith-JSON-Engine/tools/pack/pack-hadith.swift)
//
//   header, 48 bytes
//     u32  magic "HDPK"
//     u16  format version (4)
//     u8   eager codec, u8 text codec, u8 search codec, u8 reserved
//     u16  block count
//     u32  chapter count
//     u32  hadith count
//     u32  eager offset, u32 eager compressed length, u32 eager raw length
//     u64  fold fingerprint        - the packer's HadithFold, so a drifted copy is caught
//     u64  blocked-word fingerprint - the daily-card word list the flags were computed from
//
//   block table, 28 bytes per block, immediately after the header
//     u32  first row
//     u32  text offset, u32 text compressed length, u32 text raw length
//     u32  search offset, u32 search compressed length, u32 search raw length
//
//   eager section (compressed once, read whole when the book opens - it is small)
//     4 strings: Arabic title, Arabic author, English title, English author
//     u32 chapter count, then per chapter:
//       i32 id, u32 first row, u32 row count, arabic, english, arabic fold, english fold
//     u32 hadith count, then per hadith:
//       u32 id, u32 idInBook, i32 chapterId, u32 citation base, u8 citation suffix,
//       u16 block index, u8 flags
//     (citation = the standard sunnah.com number, "2950" or "8a"; base 0 = none exists,
//      suffix 0 = none, 1...26 = "a"..."z", 27...52 = "aa"..."az")
//
//   per block: the display payload, then the search payload
//     display: the block's strings back to back, length-prefixed, FOUR per hadith in row order
//              (arabic, narrator, text, grades) - so hadith `row` is at slot (row - firstRow) * 4.
//              `grades` holds the scholar verdicts as "name U+001F grade" records joined by
//              U+001E, empty when ungraded - see Hadith-JSON-Engine docs/03-gradings.md
//     search:  u32 count, u32 arabic section length, then count u32 Arabic lengths and count u32
//              English lengths, then the Arabic folds NUL-terminated, then the English folds
//
// Strings are u32 length + UTF-8 bytes.

#if os(iOS)

// MARK: - Block cache

/// The decompressed blocks currently worth keeping, shared by every open pack and bounded in BYTES,
/// not in entries - one global ceiling instead of 17 books each quietly holding their own few
/// megabytes. Display and search keep separate budgets on purpose: a search sweep streams through
/// every search block in the library, and it must not be able to evict the chapter the reader is
/// looking at.
/// `@unchecked Sendable`: every mutable field is reached only under `lock`, and what it hands back
/// are value types (arrays and ranges) the caller then owns outright.
final class HadithBlockCache: @unchecked Sendable {
    static let shared = HadithBlockCache()

    /// Decompressed display strings for one block: four per hadith (arabic, narrator, text, grades), in row order.
    typealias TextBlock = [String]

    /// One decompressed search block: the folds as raw UTF-8, with each record's byte range, so
    /// matching is a byte compare inside this buffer and never allocates a String.
    struct SearchBlock {
        let bytes: [UInt8]
        /// Byte range of each record's Arabic fold, indexed by (row - firstRow).
        let arabic: [Range<Int>]
        /// Byte range of each record's English fold (narration + narrator).
        let english: [Range<Int>]
    }

    private let lock = NSLock()

    /// Keyed by the book's SLUG, not by the pack object's identity: a released pack's address can be
    /// handed straight back to the next one allocated, and an `ObjectIdentifier` key then serves the
    /// old book's block to the new book. (Found by the pack verifier, which read the books in order
    /// and got Hadith Qudsi's text out of an-Nawawi's Forty.)
    private struct Key: Hashable {
        let slug: String
        let block: Int
    }

    private var textEntries: [Key: TextBlock] = [:]
    private var textOrder: [Key] = []
    private var textBytes = 0
    /// Enough for a long chapter and the ones on either side of it (blocks inflate to 1.6-2.1 MB each,
    /// so 6 MB is about three). On a 4 GB-class device the budget is 16 MB: memory there is not the
    /// constraint, and every eviction is another main-thread-visible LZMA inflate when the reader
    /// scrolls back. Abu approved the raise on 2026-09-04 (performance plan, Phase 7).
    private let textBudget = PerformanceProfile.isLowEndDevice ? 6 * 1024 * 1024 : 16 * 1024 * 1024

    private var searchEntries: [Key: SearchBlock] = [:]
    private var searchOrder: [Key] = []
    private var searchBytes = 0
    /// A sweep only ever needs the block it is on; the budget just keeps the next query's first
    /// blocks warm and covers a reader flicking between results in the same neighbourhood. 16 MB on a
    /// 4 GB-class device holds the whole library's search payload (~11.7 MB LZFSE across 17 books),
    /// so the all-books sweep stops re-inflating it on every settled query and every Load More.
    private let searchBudget = PerformanceProfile.isLowEndDevice ? 3 * 1024 * 1024 : 16 * 1024 * 1024

    /// The text budget in bytes, for a prewarm to stay inside (`HadithPack.prefetchText(landings:)`):
    /// past it, every block decoded evicts one decoded a moment before.
    var textRoom: Int { textBudget }

    /// What a block of `rawLength` bytes holding `rows` hadiths will cost (`textCost`, before the
    /// block is decoded): its text, and a header for each of its four strings a hadith.
    static func textCostEstimate(rawLength: Int, rows: Int) -> Int { rawLength + rows * 4 * 24 }

    private func textCost(_ block: TextBlock) -> Int {
        block.reduce(0) { $0 + $1.utf8.count + 24 }
    }

    private func searchCost(_ block: SearchBlock) -> Int {
        block.bytes.count + block.arabic.count * 32
    }

    func text(pack: HadithPack, block: Int, build: () -> TextBlock?) -> TextBlock? {
        let key = Key(slug: pack.slug, block: block)
        lock.lock()
        if let hit = textEntries[key] {
            touch(&textOrder, key)
            lock.unlock()
            return hit
        }
        lock.unlock()

        // Built OUTSIDE the lock: decompression is milliseconds, and holding the lock across it
        // would serialise every reader in the app behind one block. Two threads can therefore build
        // the same block at once - they produce identical content, and the accounting below charges
        // for exactly one of them (charging twice would leak bytes and evict a live chapter).
        let started = Self.decodeClock()
        guard let built = build() else { return nil }
        Self.logDecode("text", pack: pack, block: block, since: started)
        let cost = textCost(built)

        lock.lock()
        if let existing = textEntries.updateValue(built, forKey: key) {
            textBytes -= textCost(existing)
        }
        touch(&textOrder, key)
        textBytes += cost
        while textBytes > textBudget, textOrder.count > 1, let oldest = textOrder.first {
            textOrder.removeFirst()
            if let dropped = textEntries.removeValue(forKey: oldest) {
                textBytes -= textCost(dropped)
            }
        }
        lock.unlock()
        return built
    }

    func search(pack: HadithPack, block: Int, build: () -> SearchBlock?) -> SearchBlock? {
        let key = Key(slug: pack.slug, block: block)
        lock.lock()
        if let hit = searchEntries[key] {
            touch(&searchOrder, key)
            lock.unlock()
            return hit
        }
        lock.unlock()

        let started = Self.decodeClock()
        guard let built = build() else { return nil }
        Self.logDecode("search", pack: pack, block: block, since: started)
        let cost = searchCost(built)

        lock.lock()
        if let existing = searchEntries.updateValue(built, forKey: key) {
            searchBytes -= searchCost(existing)
        }
        touch(&searchOrder, key)
        searchBytes += cost
        while searchBytes > searchBudget, searchOrder.count > 1, let oldest = searchOrder.first {
            searchOrder.removeFirst()
            if let dropped = searchEntries.removeValue(forKey: oldest) {
                searchBytes -= searchCost(dropped)
            }
        }
        lock.unlock()
        return built
    }

    /// The block if it is resident, without counting as a use: for a pass that reads scattered rows
    /// once (`HadithPack.stringsReadOnce`) and must not reorder what a reader has open.
    func residentText(pack: HadithPack, block: Int) -> TextBlock? {
        lock.lock()
        defer { lock.unlock() }
        return textEntries[Key(slug: pack.slug, block: block)]
    }

    /// Whether this block is already decoded and resident - the prefetch paths ask before spending a
    /// background thread on it.
    func hasText(pack: HadithPack, block: Int) -> Bool {
        let key = Key(slug: pack.slug, block: block)
        lock.lock()
        defer { lock.unlock() }
        return textEntries[key] != nil
    }

    /// `-renderCounter` evidence for the performance plan (Phase 7): every block decode, with the
    /// thread it ran on. A "MAIN" line is a main-thread LZMA/LZFSE inflate a view body paid for.
    @inline(__always) private static func decodeClock() -> CFAbsoluteTime {
        #if DEBUG
        return RenderCounter.enabled ? CFAbsoluteTimeGetCurrent() : 0
        #else
        return 0
        #endif
    }

    private static func logDecode(_ kind: String, pack: HadithPack, block: Int, since started: CFAbsoluteTime) {
        #if DEBUG
        guard RenderCounter.enabled else { return }
        let ms = (CFAbsoluteTimeGetCurrent() - started) * 1000
        NSLog("HADITH BLOCK %@ %@#%d %.1f ms %@", kind, pack.slug, block, ms, Thread.isMainThread ? "MAIN" : "bg")
        #endif
    }

    private func touch(_ order: inout [Key], _ key: Key) {
        if let index = order.firstIndex(of: key) { order.remove(at: index) }
        order.append(key)
    }

    /// Everything here is rebuildable from the bundle - under memory pressure it all goes.
    func purge() {
        lock.lock()
        textEntries.removeAll()
        textOrder.removeAll()
        textBytes = 0
        searchEntries.removeAll()
        searchOrder.removeAll()
        searchBytes = 0
        lock.unlock()
    }
}

// MARK: - Pack

/// One bundled collection, memory-mapped. Opening a pack costs the eager section (titles, chapters,
/// and the id table - under 100 KB compressed for the largest book); the 12 MB of text behind it
/// stays on disk until something asks for a hadith.
///
/// `@unchecked Sendable`: every stored property is a `let` set during init and never touched again -
/// the mapped file, the tables, the codecs. It is read from the main actor and from the detached
/// search scans at the same time by design, and the only shared mutable state it reaches is the
/// block cache, which is locked.
final class HadithPack: @unchecked Sendable {

    enum Codec: UInt8 {
        case lzfse = 1
        case lzma = 2

        var algorithm: compression_algorithm {
            switch self {
            case .lzfse: return COMPRESSION_LZFSE
            case .lzma: return COMPRESSION_LZMA
            }
        }
    }

    struct Block {
        let firstRow: Int
        let textOffset: Int
        let textLength: Int
        let textRawLength: Int
        let searchOffset: Int
        let searchLength: Int
        let searchRawLength: Int
    }

    /// A chapter, with the search folds built at pack time beside its display text - and the RANGE of
    /// rows it owns. The books lay their hadiths out in chapter order, one unbroken run per chapter
    /// (an invariant the packer checks and refuses to violate), so a chapter's hadiths are a slice of
    /// the row table rather than a filter over the whole book.
    struct Chapter {
        let id: Int
        let arabic: String
        let english: String
        let foldArabic: String
        let foldEnglish: String
        let firstRow: Int
        let rowCount: Int
    }

    /// The per-hadith facts small enough to keep resident for the whole library: 50,884 of these is
    /// about 1 MB, and it is what lets any book open instantly with none of its text loaded.
    struct Row {
        let id: Int32
        let idInBook: Int32
        let chapterId: Int32
        /// The standard sunnah.com citation number - the number readers cite and search with,
        /// which is NOT `idInBook` (upstream's row index has known drift; Jami` at-Tirmidhi
        /// 2950 sits at idInBook 3033). 0 = no standard citation exists for this row.
        let citationBase: Int32
        /// 0 = none, 1...26 = "a"..."z" - Sahih Muslim cites variant narrations as "8a", "8b".
        let citationSuffix: UInt8
        let block: UInt16
        /// Precomputed answers to questions that would otherwise need the hadith's TEXT. See `Flag`.
        let flags: UInt8

        /// "2950" or "8a", or nil where sunnah.com has no collection-level number (Muwatta
        /// Malik, most of Bulugh al-Maram) - callers fall back to `idInBook` for display.
        var citation: String? {
            guard citationBase > 0 else { return nil }
            // 1...26 is "a"..."z"; 27...52 is "aa"..."az", sunnah.com's run past "z" on two Sahih
            // Muslim numbers (1211aa...1211ah, 715aa...715ad). Anything else renders as the base.
            if citationSuffix >= 1, citationSuffix <= 26 {
                return String(citationBase) + String(UnicodeScalar(96 + citationSuffix))
            }
            if citationSuffix >= 27, citationSuffix <= 52 {
                return String(citationBase) + "a" + String(UnicodeScalar(96 + citationSuffix - 26))
            }
            return String(citationBase)
        }
    }

    /// Bits in `Row.flags`, written by the packer.
    enum Flag {
        /// Short enough for a daily card in both scripts, with English text present. Objective.
        static let dailyLength: UInt8 = 1 << 0
        /// Free of the daily-card blocked words. Policy - trust it only when the fingerprints agree.
        static let dailyGentle: UInt8 = 1 << 1
    }

    let slug: String
    let arabicTitle: String
    let arabicAuthor: String
    let englishTitle: String
    let englishAuthor: String
    let chapters: [Chapter]
    let rows: [Row]

    /// The index in `chapters` of an introduction that opens the book: chapter id 0, which five
    /// books (Sahih Muslim, Ibn Majah, ad-Darimi, Riyad as-Salihin, Mishkat al-Masabih) store LAST
    /// upstream although it comes first and its hadiths are numbered first (Ibn Majah 1 to 266).
    /// Nil when there is none, or when it is the book's only chapter (the forty-hadith books).
    let introductionChapterIndex: Int?
    /// Whether any row carries a standard citation. In such a book an uncited row is named by its
    /// place, "C:N" (`HadithBookData.Hadith.displayNumber`): its row number could be another
    /// row's citation (197 of Bulugh al-Maram's uncited rows did, 217 rows across five books).
    let citesAnyRow: Bool

    /// The number a reader calls the chapter at `index` of `chapters`: 1-based in book order, and
    /// 0 for an introduction that opens the book, so every numbered chapter keeps its position.
    func chapterPosition(atIndex index: Int) -> Int {
        guard let introduction = introductionChapterIndex else { return index + 1 }
        if index == introduction { return 0 }
        return index < introduction ? index + 1 : index
    }

    /// A row's place in the book: its chapter's position and its own 1-based position there.
    func place(ofRow row: Int) -> (chapter: Int, hadith: Int)? {
        guard let index = chapters.firstIndex(where: { row >= $0.firstRow && row < $0.firstRow + $0.rowCount }) else {
            return nil
        }
        return (chapterPosition(atIndex: index), row - chapters[index].firstRow + 1)
    }

    /// The fingerprint of the fold the packer used, and of the blocked-word list the daily flags came
    /// from. The app compares its own against these before trusting prebuilt work - see
    /// `HadithPack.foldMatchesApp` and `HadithStore.isDailyWorthy`.
    let foldFingerprint: UInt64
    let blockedWordFingerprint: UInt64

    /// True when this pack's search text was folded by the same rules this build folds queries with.
    /// False means the two copies of `HadithFold.swift` drifted, and prebuilt search text cannot be
    /// trusted - the packs must be rebuilt with `tools/pack/build.sh`.
    var foldMatchesApp: Bool { foldFingerprint == HadithFold.foldFingerprint }

    private let data: Data
    private let blocks: [Block]
    private let textCodec: Codec
    private let searchCodec: Codec

    // MARK: Opening

    /// The pack file for a slug, wherever Xcode put it in the bundle (flat, or under the Data
    /// group's folder). Probed once per slug by the store, never from a render path.
    static func bundledURL(_ slug: String) -> URL? {
        Bundle.main.url(forResource: slug, withExtension: "hpk")
            ?? Bundle.main.url(forResource: slug, withExtension: "hpk", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: slug, withExtension: "hpk", subdirectory: "Data/Hadith")
    }

    init?(slug: String, url: URL) {
        // Mapped, not read: the file's 12 MB of compressed text never enters the app's footprint,
        // and the pages that do get touched are clean file-backed pages the OS can evict for free.
        guard let mapped = try? Data(contentsOf: url, options: [.mappedIfSafe]), mapped.count >= 48 else {
            return nil
        }
        self.slug = slug
        self.data = mapped

        var header = PackReader(data: mapped, cursor: 0)
        guard header.u32() == 0x4B50_4448, header.u16() == 4 else { return nil }
        let eagerCodecID = header.u8()
        let textCodecID = header.u8()
        let searchCodecID = header.u8()
        _ = header.u8()
        let blockCount = header.u16()
        _ = header.u32()                       // chapter count - the eager section repeats it
        _ = header.u32()                       // hadith count - likewise
        let eagerOffset = header.u32()
        let eagerLength = header.u32()
        let eagerRawLength = header.u32()
        foldFingerprint = header.u64()
        blockedWordFingerprint = header.u64()

        guard let eagerCodec = Codec(rawValue: UInt8(truncatingIfNeeded: eagerCodecID)),
              let text = Codec(rawValue: UInt8(truncatingIfNeeded: textCodecID)),
              let search = Codec(rawValue: UInt8(truncatingIfNeeded: searchCodecID)) else { return nil }
        self.textCodec = text
        self.searchCodec = search

        // Counts are bounded by what the buffer could actually hold before anything reserves against
        // them. A truncated or corrupted file would otherwise hand `reserveCapacity` a number read
        // out of garbage - a 4-billion-element reserve is an allocation failure, not a bad read.
        var table: [Block] = []
        let blocksAvailable = max(0, (mapped.count - 48) / 28)
        let readableBlocks = min(blockCount, blocksAvailable)
        table.reserveCapacity(readableBlocks)
        var reader = PackReader(data: mapped, cursor: 48)
        for _ in 0..<readableBlocks {
            table.append(Block(
                firstRow: reader.u32(),
                textOffset: reader.u32(), textLength: reader.u32(), textRawLength: reader.u32(),
                searchOffset: reader.u32(), searchLength: reader.u32(), searchRawLength: reader.u32()
            ))
        }
        self.blocks = table

        guard let eager = Self.decompress(mapped, offset: eagerOffset, length: eagerLength,
                                          rawLength: eagerRawLength, codec: eagerCodec) else { return nil }
        var eagerReader = PackReader(bytes: eager)
        arabicTitle = eagerReader.string()
        arabicAuthor = eagerReader.string()
        englishTitle = eagerReader.string()
        englishAuthor = eagerReader.string()

        var chapterList: [Chapter] = []
        // A chapter is an id, a row range, and four length-prefixed strings: 28 bytes even if all
        // four strings are empty.
        let chapterCount = min(eagerReader.u32(), eagerReader.remaining / 28)
        chapterList.reserveCapacity(chapterCount)
        for _ in 0..<chapterCount {
            let id = eagerReader.i32()
            let firstRow = eagerReader.u32()
            let rowCount = eagerReader.u32()
            chapterList.append(Chapter(
                id: id,
                arabic: eagerReader.string(),
                english: eagerReader.string(),
                foldArabic: eagerReader.string(),
                foldEnglish: eagerReader.string(),
                firstRow: firstRow,
                rowCount: rowCount
            ))
        }

        var rowList: [Row] = []
        // Each id record is exactly 20 bytes.
        let hadithCount = min(eagerReader.u32(), eagerReader.remaining / 20)
        rowList.reserveCapacity(hadithCount)
        for _ in 0..<hadithCount {
            rowList.append(Row(
                id: Int32(truncatingIfNeeded: eagerReader.u32()),
                idInBook: Int32(truncatingIfNeeded: eagerReader.u32()),
                chapterId: Int32(truncatingIfNeeded: eagerReader.i32()),
                citationBase: Int32(truncatingIfNeeded: eagerReader.u32()),
                citationSuffix: UInt8(truncatingIfNeeded: eagerReader.u8()),
                block: UInt16(truncatingIfNeeded: eagerReader.u16()),
                flags: UInt8(truncatingIfNeeded: eagerReader.u8())
            ))
        }
        rows = rowList

        // A corrupt or truncated eager section can leave a chapter pointing outside the row table.
        // Clamp here, once, so no caller ever has to bounds-check a slice it was handed.
        let rowTotal = rowList.count
        chapters = chapterList.map { chapter in
            guard chapter.firstRow >= 0, chapter.firstRow <= rowTotal,
                  chapter.rowCount >= 0, chapter.firstRow + chapter.rowCount <= rowTotal else {
                return Chapter(id: chapter.id, arabic: chapter.arabic, english: chapter.english,
                               foldArabic: chapter.foldArabic, foldEnglish: chapter.foldEnglish,
                               firstRow: 0, rowCount: 0)
            }
            return chapter
        }
        introductionChapterIndex = chapters.count > 1 ? chapters.firstIndex(where: { $0.id == 0 }) : nil
        citesAnyRow = rowList.contains { $0.citation != nil }
    }

    // MARK: Display text

    /// The three display strings of one hadith: arabic, narrator, text. Serving them together means
    /// one block lookup for a row a view is about to render all of.
    func strings(row: Int) -> (arabic: String, narrator: String, text: String) {
        guard row >= 0, row < rows.count else { return ("", "", "") }
        let blockIndex = Int(rows[row].block)
        guard blockIndex < blocks.count, let strings = textBlock(blockIndex) else { return ("", "", "") }
        let slot = (row - blocks[blockIndex].firstRow) * 4
        guard slot >= 0, slot + 2 < strings.count else { return ("", "", "") }
        return (strings[slot], strings[slot + 1], strings[slot + 2])
    }

    /// The display strings of rows scattered across the book, for a background pass that takes a few
    /// words from each and never comes back: the rows are read block by block, and a block that had to
    /// be unpacked goes when its rows are done. Through `strings(row:)` the same pass left the cache
    /// full of blocks nobody was reading (the reminder corpus at launch: 33 blocks, 12 MB of narrations
    /// held for the session, 2026-12-15).
    func stringsReadOnce(rows wanted: [Int]) -> [Int: (arabic: String, narrator: String, text: String)] {
        var result: [Int: (arabic: String, narrator: String, text: String)] = [:]
        for (index, group) in Dictionary(grouping: wanted, by: { textBlockIndex(ofRow: $0) ?? -1 }) where index >= 0 {
            autoreleasepool {
                guard let strings = HadithBlockCache.shared.residentText(pack: self, block: index)
                        ?? decodeTextBlock(index) else { return }
                for row in group {
                    let slot = (row - blocks[index].firstRow) * 4
                    guard slot >= 0, slot + 2 < strings.count else { continue }
                    result[row] = (strings[slot], strings[slot + 1], strings[slot + 2])
                }
            }
        }
        return result
    }

    func string(row: Int, field: Int) -> String {
        guard row >= 0, row < rows.count else { return "" }
        let blockIndex = Int(rows[row].block)
        guard blockIndex < blocks.count, let strings = textBlock(blockIndex) else { return "" }
        let slot = (row - blocks[blockIndex].firstRow) * 4 + field
        guard slot >= 0, slot < strings.count else { return "" }
        return strings[slot]
    }

    /// The scholar gradings of one hadith, parsed from the fourth display string: every named
    /// verdict the data carries, in its stored order. Empty means "no grading is known" - never
    /// "ungraded by scholars" (and Bukhari/Muslim carry none by design; the collections are sahih).
    func grades(row: Int) -> [(name: String, grade: String)] {
        Self.gradings(in: string(row: row, field: 3))
    }

    private static func gradings(in raw: String) -> [(name: String, grade: String)] {
        guard !raw.isEmpty else { return [] }
        return raw.split(separator: "\u{1E}").compactMap { entry in
            let parts = entry.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false)
            guard let grade = parts.last, !grade.isEmpty else { return nil }
            let name = parts.count == 2 ? String(parts[0]) : ""
            return (name, String(grade))
        }
    }

    /// The gradings of every row `wanted` asks for, for a background pass over a whole book
    /// (`HadithGraderTable`): a block with no such row is never unpacked, only the grade strings are
    /// made, and nothing is left in the cache.
    func readGradings(where wanted: (Int) -> Bool, _ found: (Int, [(name: String, grade: String)]) -> Void) {
        for index in blocks.indices {
            let block = blocks[index]
            let lower = max(block.firstRow, 0)
            let upper = min(index + 1 < blocks.count ? blocks[index + 1].firstRow : rows.count, rows.count)
            guard lower < upper, (lower..<upper).contains(where: wanted) else { continue }
            autoreleasepool {
                guard let raw = Self.decompress(data, offset: block.textOffset, length: block.textLength,
                                                rawLength: block.textRawLength, codec: textCodec) else { return }
                var reader = PackReader(bytes: raw)
                for row in lower..<upper {
                    for _ in 0..<3 { reader.skipString() }
                    let line = reader.string()
                    if wanted(row) { found(row, Self.gradings(in: line)) }
                }
            }
        }
    }

    /// The block a row's text lives in, for the prefetch paths.
    func textBlockIndex(ofRow row: Int) -> Int? {
        guard row >= 0, row < rows.count else { return nil }
        let index = Int(rows[row].block)
        return index < blocks.count ? index : nil
    }

    /// Whether every text block the rows in `range` touch is resident in the cache right now.
    func hasText(rows range: Range<Int>) -> Bool {
        let lower = max(0, range.lowerBound)
        let upper = min(rows.count, range.upperBound)
        guard lower < upper else { return true }
        var row = lower
        while row < upper {
            let index = Int(rows[row].block)
            guard index < blocks.count else { return false }
            if !HadithBlockCache.shared.hasText(pack: self, block: index) { return false }
            let next = index + 1 < blocks.count ? blocks[index + 1].firstRow : upper
            row = max(next, row + 1)
        }
        return true
    }

    /// Decode (into the shared cache) every text block the rows in `range` touch, skipping the ones
    /// already resident. Called from a detached task BEFORE a chapter's rows render, so the LZMA
    /// inflate - 130 ms per block on the simulator, several times that on an A12 - never runs inside
    /// a view body on the main thread (performance plan, Phase 7 step 1).
    func prefetchText(rows range: Range<Int>) {
        guard !range.isEmpty, !rows.isEmpty else { return }
        let lower = max(0, range.lowerBound)
        let upper = min(rows.count, range.upperBound)
        guard lower < upper else { return }
        var seen = Set<Int>()
        var row = lower
        while row < upper {
            let index = Int(rows[row].block)
            guard index < blocks.count else { break }
            if seen.insert(index).inserted, !HadithBlockCache.shared.hasText(pack: self, block: index) {
                _ = textBlock(index)
            }
            // Jump to the next block's first row instead of walking every row of this one.
            let next = index + 1 < blocks.count ? blocks[index + 1].firstRow : upper
            row = max(next, row + 1)
        }
    }

    /// Decode the text blocks behind each of `landings` (the rows a chapter opens on), in the order
    /// given, for as long as the blocks they touch fit `allowance` bytes of the cache: the blocks
    /// already resident count, so a prewarm never decodes past what the cache keeps. The first
    /// block is always decoded. Called from a detached task, AHEAD of the tap that opens one of them.
    func prefetchText(landings: [Range<Int>], allowance: Int) {
        guard !rows.isEmpty else { return }
        var seen = Set<Int>()
        var spent = 0
        for range in landings {
            var row = max(0, range.lowerBound)
            let upper = min(rows.count, range.upperBound)
            while row < upper {
                let index = Int(rows[row].block)
                guard index < blocks.count else { break }
                let next = index + 1 < blocks.count ? blocks[index + 1].firstRow : rows.count
                if !seen.contains(index) {
                    let cost = HadithBlockCache.textCostEstimate(rawLength: blocks[index].textRawLength,
                                                                 rows: next - blocks[index].firstRow)
                    guard seen.isEmpty || spent + cost <= allowance else { return }
                    seen.insert(index)
                    spent += cost
                    if !HadithBlockCache.shared.hasText(pack: self, block: index) { _ = textBlock(index) }
                }
                row = max(next, row + 1)
            }
        }
    }

    private func textBlock(_ index: Int) -> HadithBlockCache.TextBlock? {
        HadithBlockCache.shared.text(pack: self, block: index) { [self] in decodeTextBlock(index) }
    }

    private func decodeTextBlock(_ index: Int) -> HadithBlockCache.TextBlock? {
        let block = blocks[index]
        guard let raw = Self.decompress(data, offset: block.textOffset, length: block.textLength,
                                        rawLength: block.textRawLength, codec: textCodec) else { return nil }
        var reader = PackReader(bytes: raw)
        var strings: [String] = []
        strings.reserveCapacity(1024)
        while reader.remaining >= 4 {
            // Once per block (cached), never per row: the Hafs face has no precomposed آ,
            // so it is swapped for its canonical parts here - see `decomposingAlefMadda`.
            // (That pass, not the LZMA inflate, was most of a block's cost until 2026-10-04.)
            strings.append(reader.string().decomposingAlefMadda)
        }
        return strings
    }

    #if DEBUG
    /// Test hooks (`AlefMaddaEquivalenceTests`): how many text blocks the pack has, and one block's
    /// display strings exactly as stored, BEFORE the `decomposingAlefMadda` pass `textBlock(_:)` applies.
    var textBlockCountForTests: Int { blocks.count }

    func rawTextBlockForTests(_ index: Int) -> [String]? {
        guard index >= 0, index < blocks.count else { return nil }
        let block = blocks[index]
        guard let raw = Self.decompress(data, offset: block.textOffset, length: block.textLength,
                                        rawLength: block.textRawLength, codec: textCodec) else { return nil }
        var reader = PackReader(bytes: raw)
        var strings: [String] = []
        strings.reserveCapacity(1024)
        while reader.remaining >= 4 { strings.append(reader.string()) }
        return strings
    }
    #endif

    // MARK: Search

    /// Whether this hadith's prebuilt fold contains the folded query. No String is created and no
    /// normalization runs: the work that used to happen per keystroke happened once, at pack time.
    /// `part`: the chain or the text alone (`HadithSearchParts.narrow`), the whole hadith by default.
    /// A name is found however it is typed (`HadithFold.Query.needles`), here and in every sweep below.
    func matches(row: Int, query: HadithFold.Query, part: HadithTextPart = .whole) -> Bool {
        guard !query.bytes.isEmpty, row >= 0, row < rows.count else { return false }
        let needles = query.needles()
        let blockIndex = Int(rows[row].block)
        guard blockIndex < blocks.count, let block = searchBlock(blockIndex) else { return false }
        let slot = row - blocks[blockIndex].firstRow
        let ranges = query.isArabic ? block.arabic : block.english
        guard slot >= 0, slot < ranges.count else { return false }
        let whole = ranges[slot]
        // The ranges are validated when the block is built, but this is the one place that walks raw
        // memory - it re-checks rather than trust an index into a pointer.
        guard whole.lowerBound >= 0, whole.upperBound <= block.bytes.count else { return false }
        let cuts = part == .whole ? nil : HadithSearchParts.shared.book(slug, rows: rows.count)

        return block.bytes.withUnsafeBufferPointer { haystack in
            let range = HadithSearchParts.narrow(whole, to: part, row: row, isArabic: query.isArabic, book: cuts, in: haystack)
            guard let base = haystack.baseAddress else { return false }
            let fold = UnsafeBufferPointer(start: base + range.lowerBound, count: range.count)
            return needles.contains { $0.withUnsafeBufferPointer { HadithMatchRule.contains.occurs($0, in: fold) } }
        }
    }

    /// The rows in `range` (book order) whose prebuilt fold contains the query, at most `limit` of
    /// them. One search-block fetch per BLOCK, not per row - `matches(row:)` took the cache lock and
    /// re-touched the LRU order for every one of Bukhari's 7,277 rows on a sweep. The scan is
    /// cancellation-aware (checked once per block) so an abandoned query stops at a block boundary.
    func matchingRows(in range: Range<Int>, query: HadithFold.Query, limit: Int, part: HadithTextPart = .whole) -> [Int] {
        guard !query.bytes.isEmpty, limit > 0, !rows.isEmpty else { return [] }
        let lower = max(0, range.lowerBound)
        let upper = min(rows.count, range.upperBound)
        guard lower < upper else { return [] }
        var found: [Int] = []
        var row = lower
        let needles = query.needles()
        let cuts = part == .whole ? nil : HadithSearchParts.shared.book(slug, rows: rows.count)
        while row < upper {
            if Task.isCancelled { break }
            let blockIndex = Int(rows[row].block)
            guard blockIndex < blocks.count else { break }
            let block = blocks[blockIndex]
            let blockEnd = blockIndex + 1 < blocks.count ? blocks[blockIndex + 1].firstRow : rows.count
            let scanEnd = min(upper, blockEnd)
            guard let search = searchBlock(blockIndex) else {
                row = max(scanEnd, row + 1)
                continue
            }
            let ranges = query.isArabic ? search.arabic : search.english
            search.bytes.withUnsafeBufferPointer { haystack in
                guard let base = haystack.baseAddress else { return }
                var current = row
                while current < scanEnd {
                    let slot = current - block.firstRow
                    if slot >= 0, slot < ranges.count, ranges[slot].lowerBound >= 0,
                       ranges[slot].upperBound <= haystack.count {
                        let range = HadithSearchParts.narrow(ranges[slot], to: part, row: current,
                                                             isArabic: query.isArabic, book: cuts, in: haystack)
                        let fold = UnsafeBufferPointer(start: base + range.lowerBound, count: range.count)
                        if needles.contains(where: { $0.withUnsafeBufferPointer { HadithMatchRule.contains.occurs($0, in: fold) } }) {
                            found.append(current)
                            if found.count >= limit { return }
                        }
                    }
                    current += 1
                }
            }
            if found.count >= limit { break }
            row = max(scanEnd, row + 1)
        }
        return found
    }

    /// `matchingRows` for the search filters: several needles (All Words needs every one in the row,
    /// Any Word one of them; they must share a script, which words of one query do), the Match
    /// button's word-edge rule, and a row test run on TEXT matches only. The test is the grade filter
    /// (and Exact's letter-for-letter check), which inflates the row's display block, so it is asked
    /// last and only of rows that already carry the words.
    func matchingRows(in range: Range<Int>, queries: [HadithFold.Query], requireAll: Bool, limit: Int,
                      rule: HadithMatchRule = .contains, accept: ((Int) -> Bool)?,
                      part: HadithTextPart = .whole) -> [Int] {
        // One group per typed word or phrase: any spelling of it stands for it.
        let needles = queries.filter { !$0.isEmpty }.map { $0.needles(under: rule) }
        guard let first = queries.first, !needles.isEmpty, limit > 0, !rows.isEmpty else { return [] }
        let lower = max(0, range.lowerBound)
        let upper = min(rows.count, range.upperBound)
        guard lower < upper else { return [] }
        var found: [Int] = []
        var row = lower
        let cuts = part == .whole ? nil : HadithSearchParts.shared.book(slug, rows: rows.count)
        while row < upper {
            if Task.isCancelled { break }
            let blockIndex = Int(rows[row].block)
            guard blockIndex < blocks.count else { break }
            let block = blocks[blockIndex]
            let blockEnd = blockIndex + 1 < blocks.count ? blocks[blockIndex + 1].firstRow : rows.count
            let scanEnd = min(upper, blockEnd)
            guard let search = searchBlock(blockIndex) else {
                row = max(scanEnd, row + 1)
                continue
            }
            let ranges = first.isArabic ? search.arabic : search.english
            search.bytes.withUnsafeBufferPointer { haystack in
                guard let base = haystack.baseAddress else { return }
                var current = row
                while current < scanEnd {
                    let slot = current - block.firstRow
                    if slot >= 0, slot < ranges.count {
                        if ranges[slot].lowerBound >= 0, ranges[slot].upperBound <= haystack.count {
                            let span = HadithSearchParts.narrow(ranges[slot], to: part, row: current,
                                                                isArabic: first.isArabic, book: cuts, in: haystack)
                            let fold = UnsafeBufferPointer(start: base + span.lowerBound, count: span.count)
                            func carries(_ spellings: [[UInt8]]) -> Bool {
                                spellings.contains { $0.withUnsafeBufferPointer { rule.occurs($0, in: fold) } }
                            }
                            let matched = requireAll ? needles.allSatisfy(carries) : needles.contains(where: carries)
                            if matched, accept?(current) ?? true {
                                found.append(current)
                                if found.count >= limit { return }
                            }
                        }
                    }
                    current += 1
                }
            }
            if found.count >= limit { break }
            row = max(scanEnd, row + 1)
        }
        return found
    }

    /// `matchingRows` for ONE row: whether this hadith's prebuilt fold carries the needles the way
    /// the Match rule asks. The ranked lane's hits are re-tested with it under a rule, because that
    /// lane ranks stems and corrected spellings, which a word-edge rule must not let through.
    func matches(row: Int, queries: [HadithFold.Query], requireAll: Bool, rule: HadithMatchRule,
                 part: HadithTextPart = .whole) -> Bool {
        // One group per typed word or phrase: any spelling of it stands for it.
        let needles = queries.filter { !$0.isEmpty }.map { $0.needles(under: rule) }
        guard let first = queries.first, !needles.isEmpty, row >= 0, row < rows.count else { return false }
        let blockIndex = Int(rows[row].block)
        guard blockIndex < blocks.count, let block = searchBlock(blockIndex) else { return false }
        let slot = row - blocks[blockIndex].firstRow
        let ranges = first.isArabic ? block.arabic : block.english
        guard slot >= 0, slot < ranges.count else { return false }
        let whole = ranges[slot]
        guard whole.lowerBound >= 0, whole.upperBound <= block.bytes.count else { return false }
        let cuts = part == .whole ? nil : HadithSearchParts.shared.book(slug, rows: rows.count)
        return block.bytes.withUnsafeBufferPointer { haystack -> Bool in
            guard let base = haystack.baseAddress else { return false }
            let span = HadithSearchParts.narrow(whole, to: part, row: row, isArabic: first.isArabic, book: cuts, in: haystack)
            let fold = UnsafeBufferPointer(start: base + span.lowerBound, count: span.count)
            func carries(_ spellings: [[UInt8]]) -> Bool {
                spellings.contains { $0.withUnsafeBufferPointer { rule.occurs($0, in: fold) } }
            }
            return requireAll ? needles.allSatisfy(carries) : needles.contains(where: carries)
        }
    }

    /// Visits every row in `range` (book order) with its prebuilt fold as raw bytes: the ranked search's
    /// scanner (`HadithRankedSearch`), which scores each hadith on several words at once and therefore
    /// cannot stop at a first match the way `matchingRows` does. One search-block fetch per BLOCK, the
    /// same cost as a full sweep; cancellation is checked once per block.
    ///
    /// `blockFilter`, when given, sees each block's rows and the one contiguous span holding every
    /// fold of the language in that block before any row is visited; returning false skips the
    /// block. The ranked search pre-tests its query words against the span with one `memmem` each,
    /// so a rare word visits a handful of blocks instead of every row of the library.
    func scanSearchFolds(in range: Range<Int>, isArabic: Bool, part: HadithTextPart = .whole,
                         blockFilter: ((_ rows: Range<Int>, _ span: UnsafeBufferPointer<UInt8>) -> Bool)? = nil,
                         _ body: (_ row: Int, _ fold: UnsafeBufferPointer<UInt8>) -> Void) {
        guard !rows.isEmpty else { return }
        let lower = max(0, range.lowerBound)
        let upper = min(rows.count, range.upperBound)
        guard lower < upper else { return }
        var row = lower
        // The block filter still sees whole folds: a block without the words in any part has none in one.
        let cuts = part == .whole ? nil : HadithSearchParts.shared.book(slug, rows: rows.count)
        while row < upper {
            if Task.isCancelled { break }
            let blockIndex = Int(rows[row].block)
            guard blockIndex < blocks.count else { break }
            let block = blocks[blockIndex]
            let blockEnd = blockIndex + 1 < blocks.count ? blocks[blockIndex + 1].firstRow : rows.count
            let scanEnd = min(upper, blockEnd)
            guard let search = searchBlock(blockIndex) else {
                row = max(scanEnd, row + 1)
                continue
            }
            let ranges = isArabic ? search.arabic : search.english
            search.bytes.withUnsafeBufferPointer { haystack in
                guard let base = haystack.baseAddress else { return }
                if let blockFilter {
                    // The language's records are laid out one after another, so the rows about to be
                    // visited are one span from the first record's start to the last one's end.
                    let firstSlot = max(0, row - block.firstRow)
                    let lastSlot = min(ranges.count, scanEnd - block.firstRow)
                    if firstSlot < lastSlot {
                        let start = ranges[firstSlot].lowerBound
                        let end = ranges[lastSlot - 1].upperBound
                        if start >= 0, end <= haystack.count, start < end,
                           !blockFilter(row..<scanEnd, UnsafeBufferPointer(start: base + start, count: end - start)) {
                            return
                        }
                    }
                }
                var current = row
                while current < scanEnd {
                    let slot = current - block.firstRow
                    if slot >= 0, slot < ranges.count {
                        if ranges[slot].lowerBound >= 0, ranges[slot].upperBound <= haystack.count {
                            let range = HadithSearchParts.narrow(ranges[slot], to: part, row: current,
                                                                 isArabic: isArabic, book: cuts, in: haystack)
                            body(current, UnsafeBufferPointer(start: base + range.lowerBound, count: range.count))
                        }
                    }
                    current += 1
                }
            }
            row = max(scanEnd, row + 1)
        }
    }

    private func searchBlock(_ index: Int) -> HadithBlockCache.SearchBlock? {
        HadithBlockCache.shared.search(pack: self, block: index) { [self] in
            let block = blocks[index]
            guard let raw = Self.decompress(data, offset: block.searchOffset, length: block.searchLength,
                                            rawLength: block.searchRawLength, codec: searchCodec) else { return nil }
            var reader = PackReader(bytes: raw)
            // Bounded before it is reserved against, same rule as the eager section: each record
            // costs 8 bytes of lengths and two NUL terminators.
            let count = min(reader.u32(), max(0, reader.remaining - 4) / 10)
            let arabicSectionLength = reader.u32()
            var arabicLengths: [Int] = []
            arabicLengths.reserveCapacity(count)
            for _ in 0..<count { arabicLengths.append(reader.u32()) }
            var englishLengths: [Int] = []
            englishLengths.reserveCapacity(count)
            for _ in 0..<count { englishLengths.append(reader.u32()) }

            // Each record is NUL-terminated, so a match can never straddle two hadiths. Any range
            // that would run past the buffer fails the whole block rather than being handed out.
            var arabicRanges: [Range<Int>] = []
            arabicRanges.reserveCapacity(count)
            var cursor = reader.cursor
            for length in arabicLengths {
                guard length >= 0, cursor + length <= raw.count else { return nil }
                arabicRanges.append(cursor..<(cursor + length))
                cursor += length + 1
            }
            guard arabicSectionLength >= 0, reader.cursor + arabicSectionLength <= raw.count,
                  cursor <= reader.cursor + arabicSectionLength else { return nil }

            var englishRanges: [Range<Int>] = []
            englishRanges.reserveCapacity(count)
            cursor = reader.cursor + arabicSectionLength
            for length in englishLengths {
                guard length >= 0, cursor + length <= raw.count else { return nil }
                englishRanges.append(cursor..<(cursor + length))
                cursor += length + 1
            }
            guard cursor <= raw.count else { return nil }
            return HadithBlockCache.SearchBlock(bytes: raw, arabic: arabicRanges, english: englishRanges)
        }
    }

    // Chapters match through `HadithBookData.matches(_:_:)` - their folds ride in the eager section,
    // so that path needs no block at all and never comes through here.

    // MARK: Decompression

    private static func decompress(_ data: Data, offset: Int, length: Int,
                                   rawLength: Int, codec: Codec) -> [UInt8]? {
        guard length > 0, rawLength > 0, offset >= 0, offset + length <= data.count else { return nil }
        var output = [UInt8](repeating: 0, count: rawLength)
        let written = data.withUnsafeBytes { source -> Int in
            guard let base = source.baseAddress else { return 0 }
            return output.withUnsafeMutableBufferPointer { destination in
                compression_decode_buffer(
                    destination.baseAddress!, rawLength,
                    base.advanced(by: offset).assumingMemoryBound(to: UInt8.self), length,
                    nil, codec.algorithm
                )
            }
        }
        return written == rawLength ? output : nil
    }
}

// MARK: - Spellings

extension HadithFold.Query {
    /// The query in every spelling the hadiths' English may hold it in, the typed one first. The books write a
    /// name one way ("Abū Hurayrah", "ʿAbd ar-Raḥmān ibn ʿAwf"), readers in many ("abu huraira", "abdur rahman bin
    /// awf"), so each is looked up as the app writes it too (`LatinSpelling`). Arabic is read as typed, except a ى
    /// that may be a yaa without its dots: رضى looks for رضي as well (`ArabicWriting.yaaSpellings`).
    var spellings: [String] {
        isArabic ? [folded] + ArabicWriting.yaaSpellings(of: typed).map(HadithFold.arabic) : [folded] + LatinSpelling.alternatives(of: folded, hyphensDropped: true).dropFirst().filter { $0 != folded }
    }

    /// `spellings` as the bytes a sweep looks for under a Match rule. A spelling the typed letters are part of
    /// ("aishah" for "aisha") finds nothing more where any place in a word will do, so it is left out there.
    /// A sweep asks once per book and a list once per row: the last answer is kept.
    func needles(under rule: HadithMatchRule = .contains) -> [[UInt8]] {
        guard !isArabic || ArabicWriting.hasDotlessYaa(typed) else { return [bytes] }
        let key = (typed, rule)
        Self.lock.lock()
        if let last = Self.last, last.key == key { Self.lock.unlock(); return last.needles }
        Self.lock.unlock()
        let other = spellings.dropFirst().filter { rule != .contains || !$0.contains(folded) }
        let needles = [bytes] + other.map { Array($0.utf8) }
        Self.lock.lock()
        Self.last = (key, needles)
        Self.lock.unlock()
        return needles
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var last: (key: (String, HadithMatchRule), needles: [[UInt8]])?
}

// MARK: - Match rule

/// How a needle has to sit against the fold's word edges: the search filters' Match button
/// (`HadithSearchFilters.Match`), as the byte sweep reads it. Exact arrives here as `wholeWord`; its
/// letter-for-letter half is the row test the caller hands the sweep as `accept`.
enum HadithMatchRule: Sendable, Equatable {
    case contains, wholeWord, startsWith, endsWith

    /// A word edge inside the prebuilt folds: whitespace. The Arabic fold is single spaces; the
    /// English fold keeps its newlines and tabs, and a no-break space survives it as C2 A0.
    static func isWordEdge(_ byte: UInt8) -> Bool {
        byte == 0x20 || byte == 0x0A || byte == 0x09 || byte == 0x0D
    }

    /// Whether `needle` occurs in `fold` the way this rule asks: anywhere, or with a word edge (the
    /// fold's edge or whitespace) before it, after it, or both. A hit the rule turns down is stepped
    /// over by ONE byte, not by its length, so a real hit overlapping it is still found (the
    /// highlighter's `SearchWordRule` does the same over characters).
    func occurs(_ needle: UnsafeBufferPointer<UInt8>, in fold: UnsafeBufferPointer<UInt8>) -> Bool {
        guard needle.count > 0, fold.count >= needle.count,
              let needleBase = needle.baseAddress, let base = fold.baseAddress else { return false }
        if self == .contains {
            return memmem(base, fold.count, needleBase, needle.count) != nil
        }
        var offset = 0
        while fold.count - offset >= needle.count {
            guard let hit = memmem(base + offset, fold.count - offset, needleBase, needle.count) else { return false }
            let start = UnsafeRawPointer(hit).assumingMemoryBound(to: UInt8.self) - base
            let end = start + needle.count
            let leading = start == 0 || Self.isWordEdge(fold[start - 1])
                || (start >= 2 && fold[start - 1] == 0xA0 && fold[start - 2] == 0xC2)
            let trailing = end == fold.count || Self.isWordEdge(fold[end])
                || (end + 1 < fold.count && fold[end] == 0xC2 && fold[end + 1] == 0xA0)
            switch self {
            case .contains: return true
            case .wholeWord: if leading && trailing { return true }
            case .startsWith: if leading { return true }
            case .endsWith: if trailing { return true }
            }
            offset = start + 1
        }
        return false
    }

    /// The same test over arrays, for callers (and tests) that hold the bytes.
    func occurs(_ needle: [UInt8], in fold: [UInt8]) -> Bool {
        needle.withUnsafeBufferPointer { needlePointer in
            fold.withUnsafeBufferPointer { foldPointer in occurs(needlePointer, in: foldPointer) }
        }
    }

    /// The same test over folded text (UTF-8).
    func occurs(_ needle: String, in fold: String) -> Bool {
        occurs(Array(needle.utf8), in: Array(fold.utf8))
    }
}

// MARK: - Reader

/// A cursor over pack bytes. Every integer is assembled byte by byte - the records are 20 and 28
/// bytes wide, so nothing in the file is guaranteed to land on its natural alignment.
private struct PackReader {
    private let data: Data?
    private let bytes: [UInt8]
    private(set) var cursor: Int

    init(data: Data, cursor: Int) {
        self.data = data
        self.bytes = []
        self.cursor = cursor
    }

    init(bytes: [UInt8]) {
        self.data = nil
        self.bytes = bytes
        self.cursor = 0
    }

    var count: Int { data?.count ?? bytes.count }
    var remaining: Int { count - cursor }

    private func byte(_ index: Int) -> UInt8 {
        if let data { return data[data.startIndex + index] }
        return bytes[index]
    }

    mutating func u8() -> Int {
        guard cursor < count else { return 0 }
        defer { cursor += 1 }
        return Int(byte(cursor))
    }

    mutating func u16() -> Int {
        guard cursor + 2 <= count else { cursor = count; return 0 }
        defer { cursor += 2 }
        return Int(byte(cursor)) | Int(byte(cursor + 1)) << 8
    }

    mutating func u32() -> Int {
        guard cursor + 4 <= count else { cursor = count; return 0 }
        defer { cursor += 4 }
        return Int(byte(cursor)) | Int(byte(cursor + 1)) << 8
            | Int(byte(cursor + 2)) << 16 | Int(byte(cursor + 3)) << 24
    }

    mutating func i32() -> Int {
        Int(Int32(truncatingIfNeeded: u32()))
    }

    mutating func u64() -> UInt64 {
        let low = UInt64(UInt32(truncatingIfNeeded: u32()))
        let high = UInt64(UInt32(truncatingIfNeeded: u32()))
        return low | (high << 32)
    }

    /// Past the string at the cursor, without making it.
    mutating func skipString() {
        let length = u32()
        cursor = min(cursor + max(length, 0), count)
    }

    mutating func string() -> String {
        let length = u32()
        guard length > 0, cursor + length <= count else {
            cursor = min(cursor + max(length, 0), count)
            return ""
        }
        defer { cursor += length }
        if let data {
            let start = data.startIndex + cursor
            return String(decoding: data[start..<(start + length)], as: UTF8.self)
        }
        return String(decoding: bytes[cursor..<(cursor + length)], as: UTF8.self)
    }
}

#endif
