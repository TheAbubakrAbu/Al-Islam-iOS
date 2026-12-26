import Foundation

// Each hadith's chain of narrators, drawn from its own Arabic (Abu, 2026-10-27: "for each Hadith ... see
// chain and then we show the chain in Arabic and then write an image that we can share").
//
// Nothing here reads Arabic. Scripts/build_hadith_chains.py read the chains of the eleven books whose
// rows carry them, kept only the ones it could read cleanly (27,650 of them; see its header for what is
// left out and why), and shipped each as token ranges into the row's own text:
// Resources/Data/Hadith/HadithChains.qpk. This file slices those ranges out of the narration the
// reader is looking at and builds the isnad diagram (IsnadDiagram.swift): every narrator as the
// narration names him, and above him the word by which he received it from the one above (حدثنا,
// أخبرنا, عن, سمعت). `HadithChainSamples` (generated with the pack) holds the two sides together.
//
// Since later the same day, a code also names each narrator's id in the shelf's narrator index
// ("@id" on a node) and the group of chains this one is the same as ("~id" at the end), both read by
// HadithNarrators.swift from HadithNarrators.qpk: a tap on a narrator opens every narration naming
// him, and a chain lists the narrations carried by exactly the same chain. Nothing here is computed:
// the script numbered them.
//
// Since 2026-12-01 the chains and the narrator ids are Hadith-JSON-Engine's (Scripts/
// import_engine_chains.py): sunnah.com's hand tagging of the six books and a tagger learned from it,
// 76,032 chains in 18 books. A code carries three marks more: "s" after the token count when the
// compiler gives no link of his own to the first narrator (Mishkat's "عن أبي هريرة", al-Bukhari's
// "وقال الليث"), drawn with a gap above the compiler; "f<a>.<b>" there when the chain's foot is the man
// those tokens name, not the book's compiler (Abdullah ibn Ahmad's own additions to the Musnad); and
// "p" on a narrator written "وعنه" (and from him), shown by his name.

/// HadithChains.qpk in the app's pack container (`QuranPackContainer`): the eager section names the
/// books (slug, compiler, chain count), and each book is one LZMA block of its chains, sorted by
/// `idInBook` (`book_block` in the script): u32 ids, u32 offsets into the codes, the ASCII codes.
/// Mapped, not read; a block is decompressed the first time a row of its book asks, cached by the
/// container, and searched where it lies, so no chain becomes an object until its sheet opens.
/// Since 2026-12-05 one block more follows the books': the English of what a chain writes where the
/// narrator index has no name to give (`phrase`). Since 2026-12-08 one more follows that: the row
/// each row carries on from (`carriesOn`); and one after it, the chains joined across rows and the
/// further chains a row gives beside its own (`joined`).
final class HadithChainPack: @unchecked Sendable {
    /// Where a chain goes on in another row's (the engine's db/isnad/joins.json, docs/16): row `from`
    /// of the same book, from its shared generation `at` up; `at` nil when the row names no one and
    /// its chain is all of that row's. `roads`: the chain code of the roads the row writes below that
    /// generation ("وحدثناه إسحاق، أخبرنا جرير ... بهذا الإسناد"), nothing after its "=".
    struct Link: Equatable {
        let from: Int
        let at: Int?
        let roads: String?
    }

    /// A row's join, when its chain goes on in another row's, and the further chains it gives beside
    /// its own (a second Companion's road, roads that add a narrator, the roads al-Bukhari cites),
    /// each a chain code from the row's own words, joined where it goes on in another row's.
    struct Joined: Equatable {
        let join: Link?
        let also: [(link: Link?, code: String)]

        static func == (a: Joined, b: Joined) -> Bool {
            a.join == b.join && a.also.map(\.code) == b.also.map(\.code) && a.also.map(\.link) == b.also.map(\.link)
        }
    }

    struct Book {
        let block: Int
        let compilerArabic: String
        let count: Int
    }

    let books: [String: Book]
    /// Every book's chains together: the header's unit count.
    let chainCount: Int
    private let container: QuranPackContainer
    /// The block after the books', when the pack carries it: `phrase`'s table.
    private let phraseBlock: Int?
    private let phraseLock = NSLock()
    private var phrases: [String: String]?
    /// The block after the phrases', when the pack carries it: `carriesOn`'s table.
    private let carriesBlock: Int?
    private var carries: [String: [Int: Int]]?
    /// The same links the other way round: `carriedOnBy`'s table, made with `carries`.
    private var carriers: [String: [Int: [Int]]]?
    /// The block after the carries', when the pack carries it: `joined`'s table.
    private let joinsBlock: Int?
    private var joins: [String: [Int: Joined]]?

    static func bundledURL() -> URL? {
        Bundle.main.url(forResource: "HadithChains", withExtension: "qpk", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithChains", withExtension: "qpk", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithChains", withExtension: "qpk")
    }

    /// The whole file decompressed comes to 5.1 MB (76,153 chains; it was 1.5 MB for the 27,650 the app
    /// read itself, and the 2 MB budget kept from then made a list across books, search or bookmarks,
    /// inflate a book again for every other row). Every book stays in the cache once read
    /// (`keepsEveryBlock`, so the next growth cannot bring that back: 4.9 MB of the old fixed 6 MB on
    /// 2026-12-13), and a memory warning still empties it (`purge`).
    init?(url: URL) {
        guard let container = QuranPackContainer(url: url, keepsEveryBlock: true) else { return nil }
        var reader = QuranPackReader(bytes: container.eager)
        let count = reader.u32()
        // A block per book, and at most three after them: the phrases', the rows that carry on, the joins.
        guard count > 0, count == container.recordCount,
              container.blockCount >= count, container.blockCount <= count + 3 else { return nil }
        var books: [String: Book] = [:]
        var total = 0
        for block in 0..<count {
            let slug = reader.string()
            let compiler = reader.string()
            let chains = reader.u32()
            guard !slug.isEmpty, chains > 0 else { return nil }
            books[slug] = Book(block: block, compilerArabic: compiler, count: chains)
            total += chains
        }
        guard reader.remaining == 0, total == container.unitCount else { return nil }
        self.books = books
        self.chainCount = total
        self.container = container
        self.phraseBlock = container.blockCount > count ? count : nil
        self.carriesBlock = container.blockCount > count + 1 ? count + 1 : nil
        self.joinsBlock = container.blockCount > count + 2 ? count + 2 : nil
    }

    /// The row's join and further chains (`Joined`), nil for a row with neither: about sixty rows, the
    /// block UTF-8 lines "slug<TAB>idInBook<TAB>join<TAB>also...", read once and kept. A join is "R",
    /// "R.g" or "R.g>code"; a further chain "code" or "R.g>code" (Scripts/import_engine_chains.py).
    func joined(slug: String, idInBook: Int) -> Joined? {
        phraseLock.lock()
        defer { phraseLock.unlock() }
        if joins == nil {
            var table: [String: [Int: Joined]] = [:]
            if let joinsBlock, let bytes = container.block(joinsBlock) {
                for line in String(decoding: bytes, as: UTF8.self).split(separator: "\n") {
                    let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
                    guard fields.count >= 3, let row = Int(fields[1]) else { continue }
                    let join = fields[2].isEmpty ? nil : Self.link(fields[2])
                    let also = fields.dropFirst(3).map { field -> (link: Link?, code: String) in
                        guard let arrow = field.firstIndex(of: ">") else { return (nil, field) }
                        return (Self.link(String(field[..<arrow])), String(field[field.index(after: arrow)...]))
                    }
                    table[fields[0], default: [:]][row] = Joined(join: join, also: also)
                }
            }
            joins = table
        }
        return joins?[slug]?[idInBook]
    }

    /// The rows of a book with a join or further chains, in book order.
    func joinedRows(slug: String) -> [Int] {
        _ = joined(slug: slug, idInBook: 0)
        phraseLock.lock()
        defer { phraseLock.unlock() }
        return (joins?[slug]?.keys).map { $0.sorted() } ?? []
    }

    /// "R", "R.g" or "R.g>code" as a `Link`.
    private static func link(_ field: String) -> Link? {
        var head = Substring(field)
        var roads: String?
        if let arrow = field.firstIndex(of: ">") {
            roads = String(field[field.index(after: arrow)...])
            head = field[..<arrow]
        }
        let numbers = head.split(separator: ".").compactMap { Int($0) }
        guard let from = numbers.first, numbers.count <= 2 else { return nil }
        return Link(from: from, at: numbers.count == 2 ? numbers[1] : nil, roads: roads)
    }

    /// The row this row carries on from, when it does not give its whole chain itself: al-Bukhari
    /// writes one chain and then eight reports "وأن عبد الله بن عمر حدثه" under it (485 to 492), Muslim
    /// a second road "عن الأعمش بهذا الإسناد مثله". The engine names the row that holds the rest
    /// (Hadith-JSON-Engine, tools/build_carries.py); the block is UTF-8 lines
    /// "slug<TAB>idInBook<TAB>idInBook", about a thousand, read once and kept.
    func carriesOn(slug: String, idInBook: Int) -> Int? {
        phraseLock.lock()
        defer { phraseLock.unlock() }
        readCarries()
        return carries?[slug]?[idInBook]
    }

    /// The rows that carry on from this one, in book order: al-Bukhari 484 (row 475) has the eight
    /// reports "وأن عبد الله بن عمر حدثه" under its chain (Abu, 2026-12-08, decision J: "list a hadith
    /// under the one it carries on from"). Empty for most rows.
    func carriedOnBy(slug: String, idInBook: Int) -> [Int] {
        phraseLock.lock()
        defer { phraseLock.unlock() }
        readCarries()
        return carriers?[slug]?[idInBook] ?? []
    }

    /// Reads the links block once, both ways. Called under `phraseLock`.
    private func readCarries() {
        guard carries == nil else { return }
        var table: [String: [Int: Int]] = [:]
        var reverse: [String: [Int: [Int]]] = [:]
        if let carriesBlock, let bytes = container.block(carriesBlock) {
            for line in String(decoding: bytes, as: UTF8.self).split(separator: "\n") {
                let fields = line.split(separator: "\t")
                guard fields.count == 3, let row = Int(fields[1]), let source = Int(fields[2]) else { continue }
                table[String(fields[0]), default: [:]][row] = source
                reverse[String(fields[0]), default: [:]][source, default: []].append(row)
            }
        }
        for (slug, rows) in reverse {
            for (source, carried) in rows {
                reverse[slug]?[source] = carried.sorted()
            }
        }
        carries = table
        carriers = reverse
    }

    /// How many rows carry on from another: for the tests.
    var carriesCount: Int {
        phraseLock.lock()
        defer { phraseLock.unlock() }
        readCarries()
        return carries?.values.reduce(0) { $0 + $1.count } ?? 0
    }

    /// How many rows the other way round, counted from the rows they list: for the tests.
    var carriedCount: Int {
        phraseLock.lock()
        defer { phraseLock.unlock() }
        readCarries()
        return carriers?.values.reduce(0) { $0 + $1.values.reduce(0) { $0 + $1.count } } ?? 0
    }

    /// The English of a narrator a chain describes and does not name ("رَجُلٍ مِنْ بَنِي أَسَدٍ": "a man
    /// of Banu Asad"), by the folded words (`HadithIsnadEnglish.key`), and of a narrator a chain
    /// writes by a name his page's title does not carry ("الزُّهْرِيِّ" on Ibn Shihab's page:
    /// "az-Zuhri"), by "<id>|<folded words>". Written by Scripts/chain_phrases.py as UTF-8 lines
    /// "key<TAB>English" (a few hundred of them), read once and kept: a memory warning empties the
    /// container's blocks, not this.
    func phrase(_ key: String) -> String? {
        phraseLock.lock()
        defer { phraseLock.unlock() }
        if phrases == nil {
            var table: [String: String] = [:]
            if let phraseBlock, let bytes = container.block(phraseBlock) {
                for line in String(decoding: bytes, as: UTF8.self).split(separator: "\n") {
                    guard let tab = line.firstIndex(of: "\t") else { continue }
                    table[String(line[..<tab])] = String(line[line.index(after: tab)...])
                }
            }
            phrases = table
        }
        return phrases?[key]
    }

    /// The row's chain code, or nil when the script drew none for it.
    func code(slug: String, idInBook: Int) -> String? {
        withBlock(slug) { block, count in
            block.index(of: idInBook, count: count).flatMap { block.code(at: $0, count: count) }
        } ?? nil
    }

    /// A binary search and nothing more: what a row asks on every render.
    func contains(slug: String, idInBook: Int) -> Bool {
        withBlock(slug) { block, count in block.index(of: idInBook, count: count) != nil } ?? false
    }

    /// Every chain of a book in `idInBook` order: for the tests, which hold each one to its narration.
    func chains(slug: String) -> [(idInBook: Int, code: String)] {
        withBlock(slug) { block, count in
            (0..<count).compactMap { index in
                block.code(at: index, count: count).map { (idInBook: block.u32(4 * index), code: $0) }
            }
        } ?? []
    }

    func purge() { container.purge() }

    /// `QuranPackContainer.holdsEveryBlock`, for the test that holds the pack to it.
    var cacheHoldsEveryBlock: Bool { container.holdsEveryBlock }

    private func withBlock<T>(_ slug: String, _ body: (HadithRowBlock, Int) -> T) -> T? {
        guard let book = books[slug], let bytes = container.block(book.block),
              // The ids, the offsets, and at least the codes' start: anything shorter is not this layout.
              bytes.count >= 8 * book.count + 4 else { return nil }
        return body(HadithRowBlock(bytes: bytes), book.count)
    }
}

/// One decompressed book block of a per-row hadith pack (HadithChains.qpk, SimilarHadiths.qpk), read in
/// place: u32 row ids ascending, u32 byte offsets (one more than the rows) into the payload, then the
/// rows' payloads back to back. Integers are assembled byte by byte, as everywhere in the packs, and
/// every read is bounds-checked against the block.
struct HadithRowBlock {
    let bytes: [UInt8]

    func u32(_ at: Int) -> Int {
        guard at >= 0, at + 4 <= bytes.count else { return -1 }
        return Int(bytes[at]) | Int(bytes[at + 1]) << 8 | Int(bytes[at + 2]) << 16 | Int(bytes[at + 3]) << 24
    }

    /// The row's position among `count` rows, by binary search of the ids.
    func index(of id: Int, count: Int) -> Int? {
        var low = 0
        var high = count - 1
        while low <= high {
            let middle = (low + high) / 2
            let value = u32(4 * middle)
            if value == id { return middle }
            if value < id { low = middle + 1 } else { high = middle - 1 }
        }
        return nil
    }

    /// The id of the row at `index`.
    func id(at index: Int) -> Int { u32(4 * index) }

    /// The payload bytes of the row at `index`, or nil when the offsets do not fit the block.
    func payload(at index: Int, count: Int) -> ArraySlice<UInt8>? {
        let start = u32(4 * (count + index))
        let end = u32(4 * (count + index + 1))
        let base = 8 * count + 4
        guard start >= 0, start <= end, base + end <= bytes.count else { return nil }
        return bytes[(base + start)..<(base + end)]
    }

    /// The row's payload as ASCII text (the chains' codes); nil for an empty or ill-placed payload.
    func code(at index: Int, count: Int) -> String? {
        guard let slice = payload(at: index, count: count), !slice.isEmpty else { return nil }
        return String(decoding: slice, as: UTF8.self)
    }
}

/// The shipped chains, opened on first use. Opening maps the file and reads its header (eleven books,
/// 0.15 ms warm); a book's block is decompressed once (2 ms for al-Bukhari's 5,246 chains, measured on
/// the simulator), and from then on a row's question is a binary search. The book screen inflates its
/// book off the main thread as it appears (`prewarm(slug:)`), a chapter before any row asks; a row that
/// gets there first (search, bookmarks) inflates it itself. Either way a row drawn at any moment gets
/// the true answer, so nothing is published and no row observes this.
final class HadithChainStore: @unchecked Sendable {
    static let shared = HadithChainStore()
    private init() {}

    private let lock = NSLock()
    private var opened = false
    private var openedPack: HadithChainPack?

    /// The pack, opened once; nil for good when it is missing or does not parse (no chain is offered).
    var pack: HadithChainPack? {
        lock.lock()
        defer { lock.unlock() }
        if !opened {
            opened = true
            openedPack = HadithChainPack.bundledURL().flatMap(HadithChainPack.init(url:))
        }
        return openedPack
    }

    /// Opens the pack and inflates one book's chains off the main thread. The container decompresses
    /// outside its lock, so a row asking meanwhile never waits on this; at worst both inflate the block.
    func prewarm(slug: String) {
        DispatchQueue.global(qos: .utility).async {
            _ = self.pack?.contains(slug: slug, idInBook: 0)
            // The narrators' names too: a row's English chain line reads them (`englishLine`), and the
            // table of the names a chain writes its own way (`phrase`, read once and kept).
            _ = HadithNarratorStore.shared.profile(id: 1)
            _ = self.pack?.phrase("")
        }
    }

    /// Whether the row has a chain to open: its own, or the chain of the row it carries on from
    /// ("وبهذا الإسناد": a row that names no one has all its chain there).
    func hasChain(slug: String, idInBook: Int) -> Bool {
        guard let pack else { return false }
        return pack.contains(slug: slug, idInBook: idInBook) || pack.carriesOn(slug: slug, idInBook: idInBook) != nil
            || pack.joined(slug: slug, idInBook: idInBook)?.join != nil
    }

    /// The row this row's chain goes on in, when the engine joined the two (`HadithChainPack.Link`):
    /// Muslim 875 (432b) "وحدثناه إسحاق، أخبرنا جرير ... بهذا الإسناد" goes on in 874 (432a).
    func joinedFrom(slug: String, idInBook: Int) -> Int? {
        pack?.joined(slug: slug, idInBook: idInBook)?.join?.from
    }

    /// A row of the same book as the chain store needs it: its Arabic, and its number as the reader
    /// sees it ("432a"), for the line under the collector.
    typealias SourceRow = (arabic: String, number: String)

    /// The row's whole chain where it goes on in another row's (Abu, 2026-12-08: "Build joined
    /// chains"): its own generations and the other row's above them, one diagram. Nil for a row with
    /// no join, or when either row's words no longer match the pack. `row` gives a row by `idInBook`.
    func joinedChain(slug: String, idInBook: Int, arabic: String, bookTitle: String, english: Bool = false,
                     row: (Int) -> SourceRow?) -> IsnadChain? {
        guard let pack, let book = pack.books[slug], let link = pack.joined(slug: slug, idInBook: idInBook)?.join else { return nil }
        var own: HadithChainDecoder.Parsed?
        if let roads = link.roads {
            own = HadithChainDecoder.parse(roads, roadsOnly: true)
            guard own != nil else { return nil }
        } else if link.at != nil {
            guard let code = pack.code(slug: slug, idInBook: idInBook) else { return nil }
            own = HadithChainDecoder.parse(code)
            guard own != nil else { return nil }
        }
        return drawJoined(own, link: link, slug: slug, idInBook: idInBook, arabic: arabic, book: book, bookTitle: bookTitle,
                          english: english, row: row)
    }

    /// The further chains the row gives beside its own, each drawn whole (`joinedChain`'s way where it
    /// goes on in another row's), in the row's order; empty for most rows.
    func furtherChains(slug: String, idInBook: Int, arabic: String, bookTitle: String, english: Bool = false,
                       row: (Int) -> SourceRow?) -> [IsnadChain] {
        guard let pack, let book = pack.books[slug], let joined = pack.joined(slug: slug, idInBook: idInBook) else { return [] }
        return joined.also.compactMap { link, code in
            guard let link else {
                return HadithChainDecoder.chain(code: code, arabic: arabic, compilerArabic: book.compilerArabic, bookTitle: bookTitle,
                                                english: english ? HadithIsnadEnglish(slug: slug) : nil,
                                                footArabic: HadithIsnadEnglish.feet[slug]?.arabic)
            }
            guard let own = HadithChainDecoder.parse(code) else { return nil }
            return drawJoined(own, link: link, slug: slug, idInBook: idInBook, arabic: arabic, book: book, bookTitle: bookTitle,
                              english: english, row: row)
        }
    }

    private func drawJoined(_ own: HadithChainDecoder.Parsed?, link: HadithChainPack.Link, slug: String, idInBook: Int,
                            arabic: String, book: HadithChainPack.Book, bookTitle: String, english: Bool,
                            row: (Int) -> SourceRow?) -> IsnadChain? {
        guard let pack, let sourceCode = pack.code(slug: slug, idInBook: link.from),
              let source = HadithChainDecoder.parse(sourceCode) else { return nil }
        // A road joined to its own row's chain ("وتابعه أسود بن عامر عن إسرائيل") is in its own words.
        let sourceRow: SourceRow? = link.from == idInBook ? (arabic, "") : row(link.from)
        guard let sourceRow, let parsed = HadithChainDecoder.joining(own, onto: source, at: link.at) else { return nil }
        let words = HadithChainDecoder.tokens(arabic)
        guard own.map({ $0.tokenCount == words.count }) ?? true else { return nil }
        return HadithChainDecoder.chain(joined: parsed, texts: [words, HadithChainDecoder.tokens(sourceRow.arabic)],
                                        compilerArabic: book.compilerArabic, bookTitle: bookTitle,
                                        english: english ? HadithIsnadEnglish(slug: slug) : nil,
                                        footArabic: HadithIsnadEnglish.feet[slug]?.arabic,
                                        carriesOnFrom: link.from == idInBook ? nil : sourceRow.number)
    }

    /// The row this row carries on from (`HadithChainPack.carriesOn`), by its `idInBook`.
    func carriesOn(slug: String, idInBook: Int) -> Int? {
        pack?.carriesOn(slug: slug, idInBook: idInBook)
    }

    /// The rows that carry on from this row (`HadithChainPack.carriedOnBy`), by their `idInBook`.
    func carriedOnBy(slug: String, idInBook: Int) -> [Int] {
        pack?.carriedOnBy(slug: slug, idInBook: idInBook) ?? []
    }

    /// The chain of this narration, or nil when it has none the app can draw. With `english`, every
    /// chip and every word of transmission carries its English too (`HadithIsnadEnglish`): the
    /// narrators' names from the narrator index, so this reads that pack as well (off the main thread).
    /// `carriesOnFrom` is the number of the hadith this one carries on from, as the reader sees it:
    /// a chain that starts midway then says so under the compiler, where a citation says "cited
    /// without his own chain".
    func chain(slug: String, idInBook: Int, arabic: String, bookTitle: String, english: Bool = false,
               carriesOnFrom: String? = nil) -> IsnadChain? {
        guard let pack, let book = pack.books[slug], let code = pack.code(slug: slug, idInBook: idInBook) else { return nil }
        return HadithChainDecoder.chain(code: code, arabic: arabic, compilerArabic: book.compilerArabic, bookTitle: bookTitle,
                                        english: english ? HadithIsnadEnglish(slug: slug) : nil,
                                        footArabic: HadithIsnadEnglish.feet[slug]?.arabic,
                                        carriesOnFrom: carriesOnFrom)
    }

    /// Where the narration's own words begin after its chain (Abu, 2026-11-02: "Put Hadith chain back
    /// at the bottom so it matches with English"): the UTF-16 offset of the word of transmission before
    /// the final narrator, so the Arabic can open `عَنْ أَبِي هُرَيْرَةَ قَالَ...` as the English line
    /// does, with the chain drawn beneath it. Nil when the app read no chain for the row, or the code
    /// no longer fits the text. A binary search and a short parse, what a row asks on every render.
    func matnStart(slug: String, idInBook: Int, arabic: String) -> Int? {
        guard let code = pack?.code(slug: slug, idInBook: idInBook),
              let parsed = HadithChainDecoder.parse(code) else { return nil }
        return HadithChainDecoder.matnStart(parsed, arabic: arabic)
    }

    /// The chain as one line of English for the row to draw beside its English text, as the Arabic
    /// chain is drawn beside the Arabic (Abu, 2026-11-15: "show the chain of narrators in English in
    /// the Hadith itself like how it is for Arabic"): `HadithChainDecoder.englishLine`. Nil when the
    /// row has no chain or the chain is its last narrator alone: every narration whose Arabic is cut
    /// at its chain has the line (Abu, 2026-12-05: "Every arabic chain should have english chain").
    /// `includingTop` for a row with no English text of its own, where nothing else names the last
    /// narrator. Remembered per narration, since a row asks on every render and the answer walks the
    /// narrator index.
    func englishLine(slug: String, idInBook: Int, arabic: String, includingTop: Bool = false) -> String? {
        let key = "\(slug):\(idInBook)\(includingTop ? "+" : "")" as NSString
        if let cached = englishLines.object(forKey: key) { return cached.length == 0 ? nil : cached as String }
        var line: String?
        if let code = pack?.code(slug: slug, idInBook: idInBook), let parsed = HadithChainDecoder.parse(code) {
            line = HadithChainDecoder.englishLine(parsed, arabic: arabic, english: HadithIsnadEnglish(slug: slug),
                                                  includingTop: includingTop)
        }
        englishLines.setObject((line ?? "") as NSString, forKey: key)
        return line
    }

    /// `englishLine`'s answers, "" for a narration that has none.
    private let englishLines: NSCache<NSString, NSString> = {
        let cache = NSCache<NSString, NSString>()
        cache.countLimit = 2000
        return cache
    }()

    /// The group of chains this narration's is the same as (HadithNarrators.qpk), or nil when no other
    /// narration on the shelf is carried by exactly this chain. A binary search and a short parse.
    func chainGroup(slug: String, idInBook: Int) -> Int? {
        guard let code = pack?.code(slug: slug, idInBook: idInBook),
              let tilde = code.firstIndex(of: "~") else { return nil }
        return Int(code[code.index(after: tilde)...])
    }

    /// Memory pressure (`MemoryTrim`): the decompressed books go; the next row to ask inflates its own again.
    func purge() {
        lock.lock()
        let loaded = openedPack
        lock.unlock()
        loaded?.purge()
        englishLines.removeAllObjects()
    }
}

/// A narration cut at `HadithChainStore.matnStart`: the chain and the hadith as two strings, with any
/// highlight spans of the whole text re-based onto the part they fall in. Nil when a span straddles
/// the cut (the row then draws the text whole, as a searched row must show its match).
enum HadithChainCut {
    /// The cut, moved back over a quote or bracket that opens right before it: قَالَ " / إِنَّمَا الأَعْمَالُ. The mark belongs to
    /// the words it opens, and left on the chain it parted from the one that closes it.
    private static func openingQuote(in text: NSString, before cut: Int) -> Int {
        func isAir(_ unit: unichar) -> Bool { [0x20, 0xA0, 0x0A, 0x200E, 0x200F].contains(unit) }
        var mark = cut - 1
        while mark > 0, isAir(text.character(at: mark)) { mark -= 1 }
        guard mark > 0, [0x22, 0x201C, 0x201D, 0xAB, 0x7B, 0x28, 0x5B, 0xFD3F].contains(text.character(at: mark)) else { return cut }
        // One that leans on the word before it closes what came before.
        var before = mark - 1
        while before > 0, [0x200E, 0x200F].contains(text.character(at: before)) { before -= 1 }
        return isAir(text.character(at: before)) || text.character(at: before) == 0x3A ? before + 1 : cut
    }

    struct Parts {
        let chain: String
        let matn: String
        let chainSpans: [NSRange]
        let matnSpans: [NSRange]
    }

    static func split(_ text: String, at cut: Int, spans: [NSRange]) -> Parts? {
        let ns = text as NSString
        guard cut > 0, cut < ns.length else { return nil }
        let cut = openingQuote(in: ns, before: cut)
        guard cut > 0 else { return nil }
        var chainSpans: [NSRange] = []
        var matnSpans: [NSRange] = []
        for span in spans {
            if NSMaxRange(span) <= cut {
                chainSpans.append(span)
            } else if span.location >= cut {
                matnSpans.append(NSRange(location: span.location - cut, length: span.length))
            } else {
                return nil
            }
        }
        // The cut sits at a token's start, so the hadith opens on its word; the chain keeps its own
        // offsets and only loses the air before the cut.
        var chain = ns.substring(to: cut)
        while let last = chain.unicodeScalars.last, last.properties.isWhitespace { chain.unicodeScalars.removeLast() }
        guard !chain.isEmpty else { return nil }
        return Parts(chain: chain, matn: ns.substring(from: cut), chainSpans: chainSpans, matnSpans: matnSpans)
    }
}

/// A chain code turned back into names: the mirror of `encode` and `layers_top_down` in
/// Scripts/build_hadith_chains.py.
enum HadithChainDecoder {
    struct Node {
        let first: Int
        let last: Int
        let verb: Int?
        let aside: ClosedRange<Int>?
        /// Joined to the narrator before it by "، و": its first word carries the و.
        let joint: Bool
        /// His row in HadithNarrators.qpk; nil for a relation ("أبيه", "عمه"), who is no one's profile.
        let narrator: Int?
        /// Written "وعنه" / "وعنها" (and from him): the narrator of the row before, shown by his name.
        var pronoun = false
        /// Which narration's words the ranges are into: 0 the row's own, 1 the row its chain goes on in
        /// (`joining`). Its word of transmission is in the same words.
        var text = 0
    }

    typealias Layer = [Node]

    struct Parsed {
        let tokenCount: Int
        /// Each road below the meeting point, layers upward, and the word its top received by.
        let branches: [(layers: [Layer], topVerb: Int?)]
        /// From the meeting point (or the collector's teacher) up to the last narrator.
        let shared: [Layer]
        let prophet: Bool
        let prophetVerb: Int?
        /// The group of chains this one is the same as (HadithNarrators.qpk), when another has it too.
        let group: Int?
        /// The compiler gives no link of his own to the first narrator ("s"): a gap, not a word, above him.
        var suspended = false
        /// The tokens naming who stands at the foot instead of the book's compiler ("f<a>.<b>").
        var foot: ClosedRange<Int>? = nil
        /// Which narration's words `foot` is in (`Node.text`).
        var footText = 0
    }

    /// The narration's words as Python's `str.split()` counts them: runs of non-whitespace scalars.
    static func tokens(_ text: String) -> [String] {
        var out: [String] = []
        var current = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            if scalar.properties.isWhitespace {
                if !current.isEmpty { out.append(String(current)); current = String.UnicodeScalarView() }
            } else {
                current.append(scalar)
            }
        }
        if !current.isEmpty { out.append(String(current)) }
        return out
    }

    /// `tokens(_:)` as UTF-16 ranges into `text`, the same cut (runs of non-whitespace scalars).
    static func tokenRanges(_ text: String) -> [NSRange] {
        var out: [NSRange] = []
        var offset = 0
        var start: Int?
        for scalar in text.unicodeScalars {
            let width = scalar.utf16.count
            if scalar.properties.isWhitespace {
                if let s = start { out.append(NSRange(location: s, length: offset - s)); start = nil }
            } else if start == nil {
                start = offset
            }
            offset += width
        }
        if let s = start { out.append(NSRange(location: s, length: offset - s)) }
        return out
    }

    /// The UTF-16 offset where the hadith opens after its chain: the word by which the last narrator
    /// (the top of the chain, the Companion) received it, or his name when the text gives no such word.
    /// Nil when the code's token count no longer matches the text, when nothing precedes the cut, and
    /// when the chain is its last narrator alone (Riyad as-Salihin's "١٢٧٨- وعن أبي هريرة"): what
    /// stands before him there is a number or a "قال", no chain to set apart, and the row had a
    /// chain card with no narrator in it and no English beside it.
    static func matnStart(_ parsed: Parsed, arabic: String) -> Int? {
        let ranges = tokenRanges(arabic)
        guard ranges.count == parsed.tokenCount, let top = parsed.shared.last, !top.isEmpty,
              parsed.shared.count > 1 || !parsed.branches.isEmpty else { return nil }
        let cut = top.map { min($0.verb ?? $0.first, $0.first) }.min() ?? 0
        guard cut > 0, ranges.indices.contains(cut) else { return nil }
        return ranges[cut].location
    }

    private static let stripped: Set<UInt32> = [0x060C, 0x2C, 0x200F, 0x200E, 0x22, 0x201C, 0x201D, 0x3A, 0x061B, 0x3B, 0x2E]

    static func clean(_ text: String) -> String {
        var kept = String.UnicodeScalarView()
        for scalar in text.unicodeScalars where !stripped.contains(scalar.value) {
            kept.append(scalar)
        }
        return tokens(String(kept)).joined(separator: " ")
    }

    /// "وَحَرْمَلَةُ" -> "حَرْمَلَةُ": the و (or ف) that joins a word, with its vowel.
    static func droppingConjunction(_ text: String) -> String {
        let scalars = Array(text.unicodeScalars)
        guard let first = scalars.first, first.value == 0x0648 || first.value == 0x0641 else { return text }
        var index = 1
        while index < scalars.count, (0x064B...0x065F).contains(scalars[index].value) || scalars[index].value == 0x0670 {
            index += 1
        }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars[index...])
        return String(view)
    }

    /// A name whose first word carries the letter that joined it to the sentence, without it: the و
    /// of "وَحَجَّاجٌ" (and Hajjaj), the ل of "لِأَنَسٍ" ("قلت لأنس", I said to Anas). The script's
    /// `drop_joined`.
    static func droppingJoinedLetter(_ text: String) -> String {
        let scalars = Array(text.unicodeScalars)
        guard let first = scalars.first, first.value == 0x0648 || first.value == 0x0641 || first.value == 0x0644 else { return text }
        var index = 1
        while index < scalars.count, (0x064B...0x065F).contains(scalars[index].value) || scalars[index].value == 0x0670 {
            index += 1
        }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars[index...])
        return String(view)
    }

    static func parse(_ code: String) -> Parsed? {
        parse(code, roadsOnly: false)
    }

    /// `roadsOnly`: a join's roads (`HadithChainPack.Link.roads`), which have nothing after their "=".
    static func parse(_ code: String, roadsOnly: Bool) -> Parsed? {
        var code = Substring(code)
        var group: Int?
        if let tilde = code.firstIndex(of: "~") {
            group = Int(code[code.index(after: tilde)...])
            code = code[..<tilde]
        }
        guard let colon = code.firstIndex(of: ":") else { return nil }
        // "<tokens>[s][f<a>.<b>]": the count, then the marks.
        var head = code[..<colon]
        var foot: ClosedRange<Int>?
        if let f = head.firstIndex(of: "f") {
            let bounds = head[head.index(after: f)...].split(separator: ".").compactMap { Int($0) }
            guard bounds.count == 2, bounds[0] <= bounds[1] else { return nil }
            foot = bounds[0]...bounds[1]
            head = head[..<f]
        }
        let suspended = head.hasSuffix("s")
        if suspended { head = head.dropLast() }
        guard let count = Int(head) else { return nil }
        var body = String(code[code.index(after: colon)...])
        var prophet = false
        var prophetVerb: Int?
        if let bang = body.firstIndex(of: "!") {
            prophet = true
            prophetVerb = Int(body[body.index(after: bang)...])
            body = String(body[..<bang])
        }
        var branches: [(layers: [Layer], topVerb: Int?)] = []
        var sharedPart = body
        if let equals = body.firstIndex(of: "=") {
            sharedPart = String(body[body.index(after: equals)...])
            for road in body[..<equals].split(separator: "#") {
                let pieces = road.split(separator: "^", omittingEmptySubsequences: false)
                guard let layers = parseLayers(String(pieces[0])) else { return nil }
                branches.append((layers, pieces.count > 1 ? Int(pieces[1]) : nil))
            }
        }
        if roadsOnly {
            guard sharedPart.isEmpty, !branches.isEmpty else { return nil }
            return Parsed(tokenCount: count, branches: branches, shared: [], prophet: false, prophetVerb: nil,
                          group: nil, suspended: suspended, foot: foot)
        }
        guard let shared = parseLayers(sharedPart), !shared.isEmpty else { return nil }
        return Parsed(tokenCount: count, branches: branches, shared: shared, prophet: prophet, prophetVerb: prophetVerb,
                      group: group, suspended: suspended, foot: foot)
    }

    /// A chain that goes on in another row's (`HadithChainPack.Link`), as one: `own`'s generations
    /// (its roads, or its chain up to its top), then `source`'s from its shared generation `at` up,
    /// their ranges into the source's words (`Node.text` 1). `at` nil: the row names no one, and the
    /// chain is all of the source's, its roads, foot and gap too. It reaches the Prophet ﷺ as the
    /// source does. Nil when `at` is not one of the source's generations.
    static func joining(_ own: Parsed?, onto source: Parsed, at: Int?) -> Parsed? {
        func borrowed(_ layers: [Layer]) -> [Layer] {
            layers.map { $0.map { var node = $0; node.text = 1; return node } }
        }
        guard let at, let own else {
            guard at == nil else { return nil }
            var whole = Parsed(tokenCount: source.tokenCount,
                               branches: source.branches.map { (layers: borrowed($0.layers), topVerb: $0.topVerb) },
                               shared: borrowed(source.shared), prophet: source.prophet, prophetVerb: source.prophetVerb,
                               group: nil, suspended: source.suspended, foot: source.foot)
            whole.footText = 1
            return whole
        }
        guard source.shared.indices.contains(at) else { return nil }
        return Parsed(tokenCount: own.tokenCount, branches: own.branches,
                      shared: own.shared + borrowed(Array(source.shared[at...])),
                      prophet: source.prophet, prophetVerb: source.prophetVerb, group: nil,
                      suspended: own.suspended, foot: own.foot)
    }

    private static func parseLayers(_ text: String) -> [Layer]? {
        var layers: [Layer] = []
        for layerText in text.split(separator: "|") {
            var layer: Layer = []
            for nodeText in layerText.split(separator: "+") {
                var fields = String(nodeText)
                var narrator: Int?
                if let at = fields.firstIndex(of: "@") {
                    narrator = Int(fields[fields.index(after: at)...])
                    fields = String(fields[..<at])
                }
                let pronoun = fields.hasSuffix("p")
                if pronoun { fields.removeLast() }
                let joint = fields.hasSuffix("j")
                if joint { fields.removeLast() }
                let numbers = fields.split(separator: ".").compactMap { Int($0) }
                guard numbers.count == 3 || numbers.count == 5 else { return nil }
                // A word index inside the narrator's own name says the text gives no word of
                // transmission before him (the engine writes his first word there): none, where the
                // diagram used to print a word of his name as the word he received by.
                let verb: Int? = numbers[2] >= numbers[0] && numbers[2] <= numbers[1] ? nil : numbers[2]
                layer.append(Node(first: numbers[0], last: numbers[1], verb: verb,
                                  aside: numbers.count == 5 ? numbers[3]...numbers[4] : nil, joint: joint,
                                  narrator: narrator, pronoun: pronoun))
            }
            guard !layer.isEmpty else { return nil }
            layers.append(layer)
        }
        return layers
    }

    static func name(_ node: Node, _ words: [String]) -> String {
        let text = clean(words[node.first...node.last].joined(separator: " "))
        return node.joint ? droppingJoinedLetter(text) : text
    }

    static func verb(_ index: Int?, _ words: [String]) -> String {
        guard let index, words.indices.contains(index) else { return "" }
        return droppingConjunction(clean(words[index]))
    }

    /// (title, names) top to bottom, the Prophet ﷺ and the collector left out: what the samples test
    /// compares with the script.
    static func columns(_ parsed: Parsed, _ words: [String]) -> (top: [(String, [String])], branches: [[(String, [String])]]) {
        func column(_ layers: [Layer], topVerb: Int?) -> [(String, [String])] {
            layers.indices.map { index -> (String, [String]) in
                let above = index + 1 < layers.count ? layers[index + 1][0].verb : topVerb
                return (verb(above, words), layers[index].map { name($0, words) })
            }.reversed()
        }
        let top = column(parsed.shared, topVerb: parsed.prophet ? parsed.prophetVerb : nil)
        return (top, parsed.branches.map { column($0.layers, topVerb: $0.topVerb) })
    }

    private static func fits(_ parsed: Parsed, count: Int) -> Bool {
        guard parsed.tokenCount == count else { return false }
        return fits(parsed, counts: [count])
    }

    /// Every range inside the words it is into (`Node.text`): `counts` are each narration's word counts.
    private static func fits(_ parsed: Parsed, counts: [Int]) -> Bool {
        guard counts.indices.contains(parsed.footText),
              parsed.foot.map({ $0.upperBound < counts[parsed.footText] }) ?? true else { return false }
        let nodes = (parsed.branches.flatMap(\.layers) + parsed.shared).flatMap { $0 }
        return nodes.allSatisfy { node in
            guard counts.indices.contains(node.text) else { return false }
            let count = counts[node.text]
            return node.first >= 0 && node.first <= node.last && node.last < count
                && (node.verb.map { $0 < count } ?? true)
                && (node.aside.map { $0.upperBound < count } ?? true)
        }
    }

    /// The diagram's chain. Nil when the narration's words no longer match what the code was read
    /// from (a rebuilt pack): a misplaced name is never drawn. With `english`, each node's `name` is
    /// its English and each layer's `subtitle` the English of its word of transmission.
    static func chain(code: String, arabic: String, compilerArabic: String, bookTitle: String,
                      english: HadithIsnadEnglish? = nil, footArabic: String? = nil,
                      carriesOnFrom: String? = nil) -> IsnadChain? {
        guard let parsed = parse(code) else { return nil }
        let words = tokens(arabic)
        guard fits(parsed, count: words.count) else { return nil }
        return draw(parsed, texts: [words], compilerArabic: compilerArabic, bookTitle: bookTitle, english: english,
                    footArabic: footArabic, carriesOnFrom: carriesOnFrom)
    }

    /// A joined chain's diagram (`joining`): `texts` are the row's own words and the source row's.
    /// `carriesOnFrom`, the source's number as the reader sees it, is said under the collector.
    static func chain(joined parsed: Parsed, texts: [[String]], compilerArabic: String, bookTitle: String,
                      english: HadithIsnadEnglish? = nil, footArabic: String? = nil,
                      carriesOnFrom: String? = nil) -> IsnadChain? {
        guard fits(parsed, counts: texts.map(\.count)) else { return nil }
        return draw(parsed, texts: texts, compilerArabic: compilerArabic, bookTitle: bookTitle, english: english,
                    footArabic: footArabic, carriesOnFrom: carriesOnFrom, joined: carriesOnFrom != nil)
    }

    /// The diagram, every range into `texts[node.text]` and every word of transmission into the words
    /// of the node it stands above. `joined`: part of the chain is another row's, which the collector's
    /// line says even where he gives his own link.
    private static func draw(_ parsed: Parsed, texts: [[String]], compilerArabic: String, bookTitle: String,
                             english: HadithIsnadEnglish?, footArabic: String?, carriesOnFrom: String?,
                             joined: Bool = false) -> IsnadChain? {
        let meets = !parsed.branches.isEmpty
        func nodes(_ layer: Layer, role: IsnadNode.Role) -> [IsnadNode] {
            layer.map { node in
                let words = texts[node.text]
                // "وعنه": the narrator of the row before, by his own name from the narrator index.
                let arabic = node.pronoun
                    ? (node.narrator.flatMap { HadithNarratorStore.shared.profile(id: $0)?.name } ?? name(node, words))
                    : name(node, words)
                // Beneath the name: the chain's own aside ("على المنبر"), or who a relation is.
                let aside = node.aside.map { clean(words[$0].joined(separator: " ")) }
                return IsnadNode(name: english?.narrator(arabic: arabic, id: node.narrator) ?? "", arabic: arabic,
                                 detail: aside ?? english?.relative(arabic: arabic, id: node.narrator),
                                 role: role, narratorID: node.narrator)
            }
        }
        func layer(title: String, nodes: [IsnadNode]) -> IsnadLayer {
            var out = IsnadLayer(title: title, nodes: nodes)
            out.subtitle = english?.transmission(title)
            return out
        }
        func layers(_ column: [Layer], topVerb: Int?, isShared: Bool) -> [IsnadLayer] {
            column.indices.map { index -> IsnadLayer in
                // The word the generation received by stands above it, in the words of the one that
                // wrote it: the generation above's, or the column's top's for the word above it.
                let source = index + 1 < column.count ? column[index + 1][0] : column[index][0]
                let above = index + 1 < column.count ? column[index + 1][0].verb : topVerb
                let isTop = isShared && index == column.count - 1
                let role: IsnadNode.Role = isTop && parsed.prophet ? .companion
                    : (isShared && meets && index == 0 ? .imam : .link)
                return layer(title: verb(above, texts[source.text]), nodes: nodes(column[index], role: role))
            }.reversed()
        }

        var top: [IsnadLayer] = []
        if parsed.prophet {
            top.append(IsnadLayer(title: "", nodes: [IsnadNode(name: english == nil ? "" : HadithIsnadEnglish.prophet,
                                                               arabic: "رَسُولُ اللَّهِ ﷺ", role: .prophet)]))
        }
        top += layers(parsed.shared, topVerb: parsed.prophet ? parsed.prophetVerb : nil, isShared: true)
        let branches = parsed.branches.enumerated().map { index, road in
            IsnadBranch(id: "road-\(index)", highlighted: true, layers: layers(road.layers, topVerb: road.topVerb, isShared: false))
        }
        let firstRoad = parsed.branches.first?.layers ?? parsed.shared
        // Who stands at the foot: the book's compiler, or the man the code names there (Abdullah ibn
        // Ahmad, under his own additions to his father's Musnad).
        let footWords = texts[parsed.footText]
        let footName = parsed.foot.map { footArabic ?? clean(footWords[$0].joined(separator: " ")) }
        // A foot the book's own table does not name is a transmitter the chain names there (Muslim's
        // Abu Ishaq Ibrahim, under the road he adds of his own).
        let footEnglish = parsed.foot != nil
            ? (english == nil ? "" : (HadithIsnadEnglish.transmitters[HadithIsnadEnglish.key(footName ?? "")] ?? english?.foot ?? ""))
            : (english?.compiler ?? "")
        let collector = layer(title: verb(firstRoad[0][0].verb, texts[firstRoad[0][0].text]),
                              nodes: [IsnadNode(name: footEnglish, arabic: footName ?? compilerArabic,
                                                detail: parsed.suspended || joined
                                                    ? bookTitle + " · " + (carriesOnFrom.map(HadithIsnadEnglish.carriesOn) ?? HadithIsnadEnglish.noChainOfHisOwn)
                                                    : bookTitle,
                                                role: .narrator)])
        var drawn = IsnadChain(top: top, branches: branches, bottom: [collector])
        drawn.suspended = parsed.suspended
        return drawn
    }

    /// The chain as one English sentence, in the order the Arabic gives it, from the collector's
    /// teacher up to the narrator below the last one: "Qutaibah narrated to us, Hammad narrated to
    /// us, from Kathir, from Ata'". The last narrator is left out because the hadith itself opens
    /// with him ("Narrated Jabir bin Abdullah:"), exactly where `matnStart` cuts the Arabic; with
    /// `includingTop` he closes the line, for a row that has no English text to name him.
    ///
    /// More than one road reads road by road, as the text does: each road up to the narrator where
    /// they meet, "; and" between them. When the text names that narrator once for all of them
    /// ("كلهم عن هشام") the line does too: "...; all from Hisham ibn Urwah".
    ///
    /// Every chain the row sets apart has its line (Abu, 2026-12-05: "Every arabic chain should have
    /// english chain"). Until then the line was left out whenever one piece had no English, 1,799
    /// chains; now each piece says what it can. A narrator the text describes is in the pack's
    /// phrases ("a man of Banu Asad"), and one with no English at all is "an unnamed narrator"; a
    /// word of transmission the table does not know leaves the name alone; two names the narrator
    /// doubts between read "Abu Sa'id or Abu Hurairah", as the Arabic's "أو" does. Nil only when the
    /// code no longer fits the text or nothing stands below the last narrator.
    static func englishLine(_ parsed: Parsed, arabic: String, english: HadithIsnadEnglish, includingTop: Bool = false) -> String? {
        let words = tokens(arabic)
        guard fits(parsed, count: words.count) else { return nil }

        // Whether the text joins this narrator to the one before him by "أو" (or "أو عن"): a doubt
        // between two names, which the engine sets side by side in one generation.
        func doubted(_ node: Node) -> Bool {
            var index = node.first - 1
            var passedFrom = false
            while index >= 0 {
                let word = HadithIsnadEnglish.fold(words[index])
                if word.isEmpty { index -= 1; continue }
                if word == "عن", !passedFrom { passedFrom = true; index -= 1; continue }
                return word == "او"
            }
            return false
        }
        // "Hannad and Mahmud ibn Ghailan": one generation's narrators.
        func names(_ layer: Layer) -> String {
            var text = ""
            for (index, node) in layer.enumerated() {
                var found = english.narrator(arabic: name(node, words), id: node.narrator)
                if found.isEmpty { found = node.narrator == nil ? HadithIsnadEnglish.unnamedNarrator : HadithIsnadEnglish.someNarrator }
                if index == 0 {
                    text = found
                } else if doubted(node) {
                    text += " or " + found
                } else {
                    text += (index == layer.count - 1 ? " and " : ", ") + found
                }
            }
            return text
        }
        // The English of the word at a token; "" when the chain gives no word there or gives one
        // the table does not know (the name then stands alone).
        func transmission(_ index: Int?) -> String {
            let written = verb(index, words)
            return written.isEmpty ? "" : (english.transmission(written) ?? "")
        }
        func phrase(_ layer: Layer, received index: Int?) -> String {
            HadithIsnadEnglish.phrase(names(layer), transmission: transmission(index))
        }

        // The top generation opens the hadith itself.
        let below = Array(parsed.shared.dropLast())
        guard !below.isEmpty || !parsed.branches.isEmpty else { return nil }
        var parts: [String] = []
        var rest = below[...]
        if !parsed.branches.isEmpty {
            let roads = parsed.branches.map { road in road.layers.map { phrase($0, received: $0[0].verb) } }
            let joined = roads.map { $0.joined(separator: ", ") }.joined(separator: "; and ")
            if let meeting = below.first {
                let who = names(meeting)
                let tops = parsed.branches.map(\.topVerb)
                let word = transmission(tops[0])
                if parsed.branches.count > 1, Set(tops).count == 1, !word.isEmpty {
                    // Named once for every road: "كلاهما عن", "كلهم عن", "قالوا حدثنا".
                    let all = parsed.branches.count == 2 ? "both" : "all"
                    let meets = HadithIsnadEnglish.phrase(who, transmission: word)
                    parts.append(joined + "; " + (HadithIsnadEnglish.leads(word) ? "\(all) \(meets)" : "\(all) said: \(meets)"))
                } else if meeting.count == 1 || parsed.branches.count == 1 {
                    // Named in each road, each by its own word.
                    let lines = zip(roads, tops).map { road, top in
                        (road + [HadithIsnadEnglish.phrase(who, transmission: transmission(top))]).joined(separator: ", ")
                    }
                    parts.append(lines.joined(separator: "; and "))
                } else {
                    // The roads meet at several narrators the text names road by road: which road
                    // heard which of them is not in the code, so the roads are read and then the
                    // narrators they reach together, with no word that would say more.
                    parts.append(joined + "; " + who)
                }
                rest = below.dropFirst()
            } else {
                // The roads meet at the last narrator, who opens the hadith.
                parts.append(joined)
            }
        }
        for layer in rest {
            parts.append(phrase(layer, received: layer[0].verb))
        }
        if includingTop, let top = parsed.shared.last {
            // Whom every road reaches when they meet at him: named once, by the first road's word.
            let received = below.isEmpty ? parsed.branches.first?.topVerb : top[0].verb
            let closing = phrase(top, received: received)
            if below.isEmpty, parsed.branches.count > 1 {
                parts[parts.count - 1] += "; " + closing
            } else {
                parts.append(closing)
            }
        }
        let line = parts.filter { !$0.isEmpty }.joined(separator: ", ")
        guard let first = line.first else { return nil }
        return first.uppercased() + line.dropFirst()
    }
}

// MARK: - The chain in English

/// The English of a hadith chain (Abu, 2026-10-31: "would be fire if we can also translate the chain
/// for English and the chain of narrators"): a narrator's name from the narrator index, where the
/// script transliterated it (Scripts/arabic_translit.py), a relation ("أبيه") and a word of
/// transmission ("حدثنا") from the two short tables here, the compiler by his book. Looked up while
/// the chain is decoded, off the main thread; nothing is translated at render.
struct HadithIsnadEnglish {
    static let prophet = String(localized: "The Messenger of Allah ﷺ")

    /// Who stands at the foot of each book's chains, as Scripts/build_hadith_chains.py names him.
    private static let compilers: [String: String] = [
        "bukhari": "al-Bukhārī", "muslim": "Muslim", "abudawud": "Abū Dāwūd", "tirmidhi": "at-Tirmidhī",
        "nasai": "an-Nasāʾī", "ibnmajah": "Ibn Mājah", "malik": "Yaḥyā al-Laythī", "darimi": "ad-Dārimī",
        "ahmed": "Aḥmad ibn Ḥanbal", "aladab_almufrad": "al-Bukhārī", "shamail_muhammadiyah": "at-Tirmidhī",
        "thulathiyyat": "Aḥmad ibn Ḥanbal", "mishkat_almasabih": "al-Khaṭīb at-Tabrīzī", "riyad_assalihin": "an-Nawawī",
        "bulugh_almaram": "Ibn Ḥajar al-ʿAsqalānī", "nawawi40": "an-Nawawī", "qudsi40": "Forty Hadith Qudsī",
        "virtues_quran": "Suleiman Hani",
    ]

    /// Who stands at the foot of a chain that names him there ("f" in the code), by book: in the
    /// Musnad, Ahmad's son Abdullah, under the narrations he added to his father's book.
    static let feet: [String: (english: String, arabic: String)] = [
        "ahmed": ("ʿAbdullāh ibn Aḥmad", "عَبدُ اللَّهِ بنُ أَحمَدَ"),
    ]

    /// Who stands at the foot of one chain by name, by `key`: a book's transmitter who adds a road of
    /// his own beside the compiler's ("قال أبو إسحاق إبراهيم: حدثنا الحسن بن بشر", Muslim 1474c).
    static let transmitters: [String: String] = [
        "ابو اسحاق ابراهيم": "Abū Isḥāq Ibrāhīm ibn Sufyān",
    ]

    /// Under the compiler of a chain he gives without a link of his own to its first narrator.
    static let noChainOfHisOwn = String(localized: "cited without his own chain")
    /// Under the compiler of a chain that starts midway because the hadith carries on from the one
    /// before it (al-Bukhari 485, "وأن عبد الله بن عمر حدثه", under the chain of 484): his chain is there.
    static func carriesOn(_ number: String) -> String { String(localized: "carries on from hadith \(number)") }

    /// The words a narrator receives a narration by, as the script's `key` folds them (marks off,
    /// hamza seats to alef, ى to ي, ة to ه), with the و or ف that joins them to the sentence dropped.
    private static let transmissions: [String: String] = [
        "حدثنا": "narrated to us", "حدثني": "narrated to me", "حدثناه": "narrated it to us", "حدثنيه": "narrated it to me",
        "حدثه": "narrated to him", "حدثهم": "narrated to them", "حدثهما": "narrated to the two of them",
        "حدثتني": "she narrated to me", "حدثتنا": "she narrated to us", "حدثها": "narrated to her",
        "حدثته": "she narrated to him", "حدثتها": "she narrated to her", "حدثتهم": "she narrated to them",
        "حدثكم": "narrated to you", "حدثك": "narrated to you", "حدث": "narrated",
        "اخبركم": "informed you", "اخبرك": "informed you", "اخبر": "informed",
        "حدثتهما": "she narrated to the two of them", "حدثاه": "the two narrated to him", "حدثوه": "they narrated to him",
        "حدثونا": "they narrated to us", "حدثوهم": "they narrated to them", "ثنا": "narrated to us",
        // The Musnad's short "أخبرنا" ("حدثنا عبد الرزاق، أنا معمر"): 36 links, each read (2026-12-07).
        "انا": "informed us",
        "اخبرنا": "informed us", "اخبرني": "informed me", "اخبرناه": "informed us of it", "اخبرنيه": "informed me of it",
        "اخبره": "informed him", "اخبرهم": "informed them", "اخبرهما": "informed the two of them",
        "اخبرتني": "she informed me", "اخبرتنا": "she informed us", "اخبرها": "informed her",
        "اخبرته": "she informed him", "اخبرتها": "she informed her", "اخبرتهم": "she informed them",
        "اخبراه": "the two informed him", "اخبروه": "they informed him", "اخبرونا": "they informed us",
        "انبانا": "told us", "انباني": "told me", "نبانا": "told us",
        "سمعت": "I heard", "سمع": "heard", "سمعنا": "we heard", "سمعا": "the two heard",
        "سمعته": "I heard him", "سمعاه": "the two heard him", "سمعوا": "they heard",
        // "سألت أنسا", "لقيت جابرا", "كتب إلي فلان", "زعم عطاء": how the one below came by it.
        "سالت": "I asked", "لقيت": "I met", "كتب": "wrote", "زعم": "claimed", "من": "from",
        // "قال: سأل قتادةُ أنسًا": the one below asked the one above (5 links, 2026-12-07).
        "سال": "asked", "يسال": "asks",
        // The ح that turns to another road, where the engine left it as a narrator's word.
        "ح": "",
        "سمعه": "heard it", "سمعها": "heard it", "سمعهم": "heard them", "سمعهما": "heard the two of them",
        "قرات": "I read to", "قرئ": "it was read to", "قراه": "he read it to", "قرانا": "we read to",
        "عن": "from", "ان": "that", "انه": "that he", "انها": "that she", "انهم": "that they", "انهما": "that the two",
        "قال": "said", "قالت": "she said", "قالا": "the two said", "قالوا": "they said", "يقول": "says",
        "تقول": "she says", "يقولان": "the two say", "يحدث": "narrates", "تحدث": "she narrates",
        "يخبر": "informs", "يحدثه": "narrates to him", "يذكر": "mentions", "ذكر": "mentioned", "فقال": "then said",
        // al-Bukhari's "وقال لنا آدم" (heard in a sitting): the word above the name is the one spoken to.
        "لنا": "said to us", "لي": "said to me",
        // al-Bukhari's ta'liq "رواه أبان بن صالح": the chain he cites without his own link to it.
        "رواه": "narrated it", "رواها": "narrated it", "روي": "it was narrated",
        // "وزادنا عمرو": one who adds to the narration; "فسمعني": who heard the narrator below.
        "زاد": "added", "زادنا": "added for us", "زادني": "added for me", "سمعني": "heard me",
        // A road that meets an earlier row's chain ("... حدثنا ابن عيينة، بهذا الإسناد", Muslim 432b),
        // and al-Bukhari's "تابعه بشر": one who narrated it the same way (docs/16, 2026-12-08).
        "بهذا": "by this chain", "باسناد": "by the chain of", "باسناده": "by his chain", "بالاسناد": "by the chain",
        "تابعه": "narrated it likewise",
        // A chain whose next generation the text joins by no word of transmission ("كان عروة يحدث",
        // "مع"): the line reads the name alone.
        "كان": "", "كانت": "", "مع": "with",
    ]

    /// A narrator named by his relation to the one below him.
    private static let relations: [String: String] = [
        "ابيه": "his father", "ابيها": "her father", "امه": "his mother", "امها": "her mother",
        "جده": "his grandfather", "جدته": "his grandmother", "جدها": "her grandfather", "جديه": "his two grandfathers",
        "عمه": "his paternal uncle", "عمها": "her paternal uncle", "عمته": "his paternal aunt",
        "خاله": "his maternal uncle", "خالها": "her maternal uncle", "خالته": "his maternal aunt",
        "اخيه": "his brother", "اخيها": "her brother", "اخوه": "his brother", "اخته": "his sister",
        "ابنه": "his son", "ابنته": "his daughter", "ابويه": "his parents",
        "مولاه": "his mawlā", "مولاته": "her mawlā", "زوجها": "her husband", "زوجته": "his wife",
        "امراته": "his wife", "امراه": "a woman",
        // The same relations in the speaker's own voice and in the accusative ("حدثني أخي", "سمعت عمي",
        // "أن أباه"). Until 2026-11-22 the script gave each of these a narrator's page (every man's
        // brother on one page, named "Akhi"); they are relations, and their English is here.
        "اباه": "his father", "اباها": "her father", "ابيهما": "their father",
        "جدي": "my grandfather", "جدتي": "my grandmother", "عمي": "my paternal uncle", "عمتي": "my paternal aunt",
        "اخي": "my brother",
        // Met in the chains with no English until 2026-12-05.
        "ابوه": "his father", "اباك": "your father", "ابيك": "your father", "ابوك": "your father",
        "امي": "my mother", "خالي": "my maternal uncle", "خالتي": "my maternal aunt",
        "عميه": "his two paternal uncles", "اختها": "her sister", "جدتها": "her grandmother",
        // Met standing alone with no English until 2026-12-13: in the speaker's own voice, or with
        // the letter that joins the word to its sentence ("قَالَ لأَبِيهِ"); ten narrators' pages were
        // titled by one of them ("Walidati", "Khali"). Abu Dawud 575 writes "أبيه أنه" as one word.
        "لابيه": "his father", "والده": "his father", "والدي": "my father", "والدتي": "my mother",
        "امهما": "their mother", "اختي": "my sister", "وجده": "his grandfather", "لامراته": "his wife",
        "مولاي": "my mawlā", "مولاتها": "her mawlā", "عماي": "my two paternal uncles",
        "سيدي": "my master", "صاحبي": "my companion", "صاحبك": "your companion", "ابيهانه": "his father",
    ]

    /// Someone the narration leaves unnamed, as the text writes him (the script's UNNAMED: no
    /// narrator's page). Only the forms that say nothing more; a longer description ("شيخ من بني
    /// تميم") is in the pack's phrases (`HadithChainPack.phrase`, Scripts/chain_phrases.py), which
    /// reads these two tables so as to add nothing they already say.
    private static let unnamed: [String: String] = [
        "غير واحد": "more than one", "غيره": "another", "غيرهما": "others", "غيرهم": "others",
        "شيخ": "a shaykh", "شيخا": "a shaykh", "الثقه": "the trustworthy one", "فلان": "so-and-so",
        "رجلان": "two men", "بعضهم": "one of them", "احدهما": "one of the two", "الاخر": "the other",
        "ناس": "some people", "الناس": "the people", "قوما": "some people", "الانصار": "the Anṣār",
        "اعرابي": "a Bedouin", "اعرابيا": "a Bedouin", "الاعرابي": "the Bedouin",
    ]

    /// In a chain's English line, a narrator the text does not name and no table describes, and one
    /// who has a page but no English name on it: the line says so and goes on.
    static let unnamedNarrator = "an unnamed narrator"
    static let someNarrator = "a narrator"

    let compiler: String
    let foot: String

    init(slug: String) {
        compiler = Self.compilers[slug] ?? HadithCatalogBook.bySlug[slug]?.displayAuthor ?? ""
        foot = Self.feet[slug]?.english ?? ""
    }

    /// The script's `key`: marks off, the hamza seats and alefs to one alef, ى to ي, ة to ه, the
    /// punctuation the names carry out.
    static func fold(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in text.removingArabicDiacriticsAndSigns.unicodeScalars {
            switch scalar.value {
            case 0x0623, 0x0625, 0x0622, 0x0671: out.append(UnicodeScalar(0x0627)!)
            case 0x0649: out.append(UnicodeScalar(0x064A)!)
            case 0x0629: out.append(UnicodeScalar(0x0647)!)
            default:
                if !punctuation.contains(scalar.value) { out.append(scalar) }
            }
        }
        return String(out)
    }

    /// `fold` word by word, as Scripts/chain_phrases.py keys what a chain writes: a comma or a dash
    /// standing apart leaves no word behind ("غَيْرِ، وَاحِدٍ" and "غَيْرِ وَاحِدٍ" are one key).
    static func key(_ text: String) -> String {
        HadithChainDecoder.tokens(fold(text)).joined(separator: " ")
    }

    /// The script's `PUNCT`, whole: the commas, stops and direction marks, and the quotes, brackets,
    /// braces, dashes, tatweel and question marks a word of the shelf can carry. Until 2026-11-15
    /// only the first group was dropped here, so a word the text sets in braces ("{عَنْ أَبِيهِ}",
    /// al-Bukhari 2464) found no English.
    private static let punctuation: Set<UInt32> = [
        0x060C, 0x002C, 0x003A, 0x003B, 0x0022, 0x201C, 0x201D, 0x200F, 0x200E, 0x002E, 0x061B, 0x06D4,
        0x0027, 0x2018, 0x2019, 0x0028, 0x0029, 0x005B, 0x005D, 0x007B, 0x007D, 0x00AB, 0x00BB,
        0x2013, 0x2014, 0x002D, 0x0640, 0x0021, 0x003F, 0x061F,
    ]

    /// The English of a word of transmission; nil when the word is not one the table knows (the
    /// Arabic then stands alone, as it did).
    func transmission(_ arabic: String) -> String? {
        guard !arabic.isEmpty else { return nil }
        let key = Self.fold(HadithChainDecoder.droppingConjunction(arabic))
        if let found = Self.transmissions[key] { return found }
        // "وحدثنا" and "فقال" fold with their conjunction kept when the vowel sat on it.
        for prefix in ["و", "ف"] where key.hasPrefix(prefix) {
            if let found = Self.transmissions[String(key.dropFirst())] { return found }
        }
        return nil
    }

    /// A narrator's English, as the chain beside it writes him (Abu, 2026-12-05: "Make sure they
    /// match too soemtimes they dont match"). In this order:
    ///
    /// 1. a name his page's title does not carry, from the pack's phrases: "الزُّهْرِيِّ" reads
    ///    "az-Zuhri" on the page of Ibn Shihab, where it used to read "Ibn Shihab" beside an Arabic
    ///    that says az-Zuhri (3,495 chains);
    /// 2. a relation, in the text's own words ("عَنْ أَبِيهِ" is "his father"), also when the engine
    ///    knows who the father is: the chip still opens his page, and the English no longer names a
    ///    man the Arabic leaves unnamed (nor the wrong man, where a tag is mistaken);
    /// 3. what the text calls someone it leaves unnamed: the short table here, then the pack's
    ///    phrases ("رَجُلٍ مِنْ بَنِي أَسَدٍ", "a man of Banu Asad");
    /// 4. his page's English name;
    /// 5. nothing ("" : the diagram then shows the Arabic alone, and the line says "a narrator").
    func narrator(arabic: String, id: Int?) -> String {
        let key = Self.key(arabic)
        let pack = HadithChainStore.shared.pack
        if let id, let written = pack?.phrase("\(id)|\(key)") { return written }
        let profile = id.flatMap { HadithNarratorStore.shared.profile(id: $0)?.english } ?? ""
        // "حَدَّثَنَا أَبِي" (1,900 chains) and "عَنْ أُبَيٍّ" (twelve) fold to the same letters, so the
        // vowels decide: a damma is Ubayy, any other mark is "my father", and a bare word is whoever
        // the engine says. Where it names no one the word is the relation: the engine files a bare
        // "أبي" it takes for Ubayy under his page, and joins a kunyah ("عن أبي علي") to its name, so
        // what is left is "حدثني أبي" in a text with no vowels (Riyad as-Salihin 118, ash-Shama'il 216).
        // "قُلْتُ لأَبِي" is the same word with the letter that joins it (at-Tirmidhi 403).
        if key == "ابي" || key == "لابي" {
            let marks = arabic.unicodeScalars.filter { (0x064B...0x0652).contains($0.value) }
            if marks.contains(where: { $0.value == 0x064F }) { return profile.isEmpty ? "Ubayy" : profile }
            return marks.isEmpty && !profile.isEmpty ? profile : "my father"
        }
        if let relation = Self.relations[key] { return relation }
        if let described = Self.unnamed[key] ?? pack?.phrase(key) { return described }
        return profile
    }

    /// Who a relation is, where the engine knows him: the chip reads "his father" as the Arabic
    /// writes it ("عَنْ أَبِيهِ"), and his name follows it, "his father · Urwah ibn az-Zubair" (Abu,
    /// 2026-12-08, choice 1 of Docs/Hadith/Chain Open Questions.md; until then the reader had to
    /// open the page to learn who he was). Nil where the chain names him itself, where the engine
    /// knows no one, and where his page is titled by the relation and so names no one either. The
    /// name is the engine's reading of who he is, not the narration's words: a mistaken tag shows
    /// here, which is why the relation stays the chip's own English.
    func relative(arabic: String, id: Int?) -> String? {
        guard let id else { return nil }
        let key = Self.key(arabic)
        let reading = narrator(arabic: arabic, id: id)
        let isRelation = key == "ابي" || key == "لابي" ? reading == "my father" : (key != "امراه" && Self.relations[key] == reading)
        guard isRelation, let profile = HadithNarratorStore.shared.profile(id: id), !profile.english.isEmpty else { return nil }
        let title = Self.key(profile.name)
        guard title != "ابي", title != key, Self.relations[title] == nil else { return nil }
        return profile.english
    }

    // MARK: The chain as a sentence

    /// Whether a word of transmission stands before the name in English ("from Nafi'", "I heard
    /// Khilas") rather than after it ("Sufyan narrated to us").
    static func leads(_ transmission: String) -> Bool {
        transmission == "from" || transmission.hasPrefix("that") || transmission.contains("heard")
            || transmission.contains("read") || transmission == "I asked" || transmission == "I met"
            || transmission == "with"
    }

    /// One generation of the chain's English line (`HadithChainDecoder.englishLine`): the narrators
    /// with the word they were received by, taken from `transmissions`. The table words a verb as it
    /// stands alone under a diagram's chip ("she narrated to me", "that he"); beside the name the
    /// pronoun is the name itself, so it is dropped: "Amrah narrated to me", "that Urwah".
    static func phrase(_ who: String, transmission: String) -> String {
        guard !transmission.isEmpty else { return who }
        if transmission.hasPrefix("that") { return "that \(who)" }
        if transmission == "heard" { return "he heard \(who)" }
        if transmission == "I heard him" { return "I heard \(who)" }
        // "عن عمرو سمعه من جابر" (62 chains): the word already holds what was heard, so the name
        // follows a "from". Until 2026-12-06 the line read "heard it Jabir ibn Abdullah".
        if transmission == "heard it" { return "he heard it from \(who)" }
        if leads(transmission) { return "\(transmission) \(who)" }
        for pronoun in ["she ", "the two ", "they "] where transmission.hasPrefix(pronoun) {
            return "\(who) \(transmission.dropFirst(pronoun.count))"
        }
        return "\(who) \(transmission)"
    }
}
