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
final class HadithChainPack: @unchecked Sendable {
    struct Book {
        let block: Int
        let compilerArabic: String
        let count: Int
    }

    let books: [String: Book]
    /// Every book's chains together: the header's unit count.
    let chainCount: Int
    private let container: QuranPackContainer

    static func bundledURL() -> URL? {
        Bundle.main.url(forResource: "HadithChains", withExtension: "qpk", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithChains", withExtension: "qpk", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithChains", withExtension: "qpk")
    }

    /// The whole file decompressed comes to 1.5 MB, so every book fits the cache at once: the budget
    /// only bounds a corrupt header, and a memory warning still empties it (`purge`).
    init?(url: URL) {
        guard let container = QuranPackContainer(url: url, budget: 2 * 1024 * 1024) else { return nil }
        var reader = QuranPackReader(bytes: container.eager)
        let count = reader.u32()
        guard count > 0, count == container.recordCount, count == container.blockCount else { return nil }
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
            // The narrators' names too: a row's English chain line reads them (`englishLine`).
            _ = HadithNarratorStore.shared.profile(id: 1)
        }
    }

    func hasChain(slug: String, idInBook: Int) -> Bool {
        pack?.contains(slug: slug, idInBook: idInBook) ?? false
    }

    /// The chain of this narration, or nil when it has none the app can draw. With `english`, every
    /// chip and every word of transmission carries its English too (`HadithIsnadEnglish`): the
    /// narrators' names from the narrator index, so this reads that pack as well (off the main thread).
    func chain(slug: String, idInBook: Int, arabic: String, bookTitle: String, english: Bool = false) -> IsnadChain? {
        guard let pack, let book = pack.books[slug], let code = pack.code(slug: slug, idInBook: idInBook) else { return nil }
        return HadithChainDecoder.chain(code: code, arabic: arabic, compilerArabic: book.compilerArabic, bookTitle: bookTitle,
                                        english: english ? HadithIsnadEnglish(slug: slug) : nil,
                                        footArabic: HadithIsnadEnglish.feet[slug]?.arabic)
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
    /// row has no chain, the chain is its last narrator alone, or a name has no English. Remembered
    /// per narration, since a row asks on every render and the answer walks the narrator index.
    func englishLine(slug: String, idInBook: Int, arabic: String) -> String? {
        let key = "\(slug):\(idInBook)" as NSString
        if let cached = englishLines.object(forKey: key) { return cached.length == 0 ? nil : cached as String }
        var line: String?
        if let code = pack?.code(slug: slug, idInBook: idInBook), let parsed = HadithChainDecoder.parse(code) {
            line = HadithChainDecoder.englishLine(parsed, arabic: arabic, english: HadithIsnadEnglish(slug: slug))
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
    struct Parts {
        let chain: String
        let matn: String
        let chainSpans: [NSRange]
        let matnSpans: [NSRange]
    }

    static func split(_ text: String, at cut: Int, spans: [NSRange]) -> Parts? {
        let ns = text as NSString
        guard cut > 0, cut < ns.length else { return nil }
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
    /// Nil when the code's token count no longer matches the text, or when nothing precedes the cut.
    static func matnStart(_ parsed: Parsed, arabic: String) -> Int? {
        let ranges = tokenRanges(arabic)
        guard ranges.count == parsed.tokenCount, let top = parsed.shared.last, !top.isEmpty else { return nil }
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

    static func parse(_ code: String) -> Parsed? {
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
        guard let shared = parseLayers(sharedPart), !shared.isEmpty else { return nil }
        return Parsed(tokenCount: count, branches: branches, shared: shared, prophet: prophet, prophetVerb: prophetVerb,
                      group: group, suspended: suspended, foot: foot)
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
                layer.append(Node(first: numbers[0], last: numbers[1], verb: numbers[2],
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
        return node.joint ? droppingConjunction(text) : text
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
        guard parsed.tokenCount == count, parsed.foot.map({ $0.upperBound < count }) ?? true else { return false }
        let nodes = (parsed.branches.flatMap(\.layers) + parsed.shared).flatMap { $0 }
        return nodes.allSatisfy { node in
            node.first >= 0 && node.first <= node.last && node.last < count
                && (node.verb.map { $0 < count } ?? true)
                && (node.aside.map { $0.upperBound < count } ?? true)
        }
    }

    /// The diagram's chain. Nil when the narration's words no longer match what the code was read
    /// from (a rebuilt pack): a misplaced name is never drawn. With `english`, each node's `name` is
    /// its English and each layer's `subtitle` the English of its word of transmission.
    static func chain(code: String, arabic: String, compilerArabic: String, bookTitle: String,
                      english: HadithIsnadEnglish? = nil, footArabic: String? = nil) -> IsnadChain? {
        guard let parsed = parse(code) else { return nil }
        let words = tokens(arabic)
        guard fits(parsed, count: words.count) else { return nil }

        let meets = !parsed.branches.isEmpty
        func nodes(_ layer: Layer, role: IsnadNode.Role) -> [IsnadNode] {
            layer.map { node in
                // "وعنه": the narrator of the row before, by his own name from the narrator index.
                let arabic = node.pronoun
                    ? (node.narrator.flatMap { HadithNarratorStore.shared.profile(id: $0)?.name } ?? name(node, words))
                    : name(node, words)
                return IsnadNode(name: english?.narrator(arabic: arabic, id: node.narrator) ?? "", arabic: arabic,
                                 detail: node.aside.map { clean(words[$0].joined(separator: " ")) },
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
                let above = index + 1 < column.count ? column[index + 1][0].verb : topVerb
                let isTop = isShared && index == column.count - 1
                let role: IsnadNode.Role = isTop && parsed.prophet ? .companion
                    : (isShared && meets && index == 0 ? .imam : .link)
                return layer(title: verb(above, words), nodes: nodes(column[index], role: role))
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
        let footName = parsed.foot.map { footArabic ?? clean(words[$0].joined(separator: " ")) }
        let footEnglish = parsed.foot != nil ? (english?.foot ?? "") : (english?.compiler ?? "")
        let collector = layer(title: verb(firstRoad[0][0].verb, words),
                              nodes: [IsnadNode(name: footEnglish, arabic: footName ?? compilerArabic,
                                                detail: parsed.suspended ? bookTitle + " · " + HadithIsnadEnglish.noChainOfHisOwn : bookTitle,
                                                role: .narrator)])
        var drawn = IsnadChain(top: top, branches: branches, bottom: [collector])
        drawn.suspended = parsed.suspended
        return drawn
    }

    /// The chain as one English sentence, in the order the Arabic gives it, from the collector's
    /// teacher up to the narrator below the last one: "Qutaibah narrated to us, Hammad narrated to
    /// us, from Kathir, from Ata'". The last narrator is left out because the hadith itself opens
    /// with him ("Narrated Jabir bin Abdullah:"), exactly where `matnStart` cuts the Arabic.
    ///
    /// More than one road reads road by road, as the text does: each road up to the narrator where
    /// they meet, "; and" between them. When the text names that narrator once for all of them
    /// ("كلهم عن هشام") the line does too: "...; all from Hisham ibn Urwah".
    ///
    /// Nil rather than a guess: when a name or a word of transmission has no English, when nothing
    /// stands below the last narrator, and when the roads meet at two narrators the text names road
    /// by road (ten chains), where the code does not say which road heard which of the two.
    static func englishLine(_ parsed: Parsed, arabic: String, english: HadithIsnadEnglish) -> String? {
        let words = tokens(arabic)
        guard fits(parsed, count: words.count) else { return nil }

        // "Hannad and Mahmud ibn Ghailan": one generation's narrators.
        func names(_ layer: Layer) -> String? {
            var names: [String] = []
            for node in layer {
                let found = english.narrator(arabic: name(node, words), id: node.narrator)
                guard !found.isEmpty else { return nil }
                names.append(found)
            }
            switch names.count {
            case 1: return names[0]
            case 2: return names[0] + " and " + names[1]
            default: return names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
            }
        }
        // The English of the word at a token; "" when the chain gives no word there, nil when it
        // gives one the table does not know.
        func transmission(_ index: Int?) -> String? {
            let written = verb(index, words)
            return written.isEmpty ? "" : english.transmission(written)
        }
        func phrase(_ layer: Layer, received index: Int?) -> String? {
            guard let who = names(layer), let word = transmission(index) else { return nil }
            return HadithIsnadEnglish.phrase(who, transmission: word)
        }

        // The top generation opens the hadith itself.
        let below = Array(parsed.shared.dropLast())
        var parts: [String] = []
        var rest = below[...]
        if !parsed.branches.isEmpty {
            var roads: [[String]] = []
            for road in parsed.branches {
                var phrases: [String] = []
                for layer in road.layers {
                    guard let text = phrase(layer, received: layer[0].verb) else { return nil }
                    phrases.append(text)
                }
                roads.append(phrases)
            }
            if let meeting = below.first {
                guard let who = names(meeting) else { return nil }
                let tops = parsed.branches.map(\.topVerb)
                if parsed.branches.count > 1, Set(tops).count == 1 {
                    // Named once for every road: "كلاهما عن", "كلهم عن", "قالوا حدثنا".
                    guard let word = transmission(tops[0]), !word.isEmpty else { return nil }
                    let all = parsed.branches.count == 2 ? "both" : "all"
                    let meets = HadithIsnadEnglish.phrase(who, transmission: word)
                    parts.append(roads.map { $0.joined(separator: ", ") }.joined(separator: "; and ")
                                 + "; " + (HadithIsnadEnglish.leads(word) ? "\(all) \(meets)" : "\(all) said: \(meets)"))
                } else {
                    // Named in each road, each by its own word.
                    guard meeting.count == 1 || parsed.branches.count == 1 else { return nil }
                    var lines: [String] = []
                    for (road, top) in zip(roads, tops) {
                        guard let word = transmission(top), !word.isEmpty else { return nil }
                        lines.append((road + [HadithIsnadEnglish.phrase(who, transmission: word)]).joined(separator: ", "))
                    }
                    parts.append(lines.joined(separator: "; and "))
                }
                rest = below.dropFirst()
            } else {
                // The roads meet at the last narrator, who opens the hadith.
                parts.append(roads.map { $0.joined(separator: ", ") }.joined(separator: "; and "))
            }
        }
        for layer in rest {
            guard let text = phrase(layer, received: layer[0].verb) else { return nil }
            parts.append(text)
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
        "bukhari": "al-Bukhari", "muslim": "Muslim", "abudawud": "Abu Dawud", "tirmidhi": "at-Tirmidhi",
        "nasai": "an-Nasa'i", "ibnmajah": "Ibn Majah", "malik": "Yahya al-Laythi", "darimi": "ad-Darimi",
        "ahmed": "Ahmad ibn Hanbal", "aladab_almufrad": "al-Bukhari", "shamail_muhammadiyah": "at-Tirmidhi",
        "thulathiyyat": "Ahmad ibn Hanbal", "mishkat_almasabih": "al-Khatib at-Tabrizi", "riyad_assalihin": "an-Nawawi",
        "bulugh_almaram": "Ibn Hajar al-Asqalani", "nawawi40": "an-Nawawi", "qudsi40": "Forty Hadith Qudsi",
        "virtues_quran": "Suleiman Hani",
    ]

    /// Who stands at the foot of a chain that names him there ("f" in the code), by book: in the
    /// Musnad, Ahmad's son Abdullah, under the narrations he added to his father's book.
    static let feet: [String: (english: String, arabic: String)] = [
        "ahmed": ("Abdullah ibn Ahmad", "عَبدُ اللَّهِ بنُ أَحمَدَ"),
    ]

    /// Under the compiler of a chain he gives without a link of his own to its first narrator.
    static let noChainOfHisOwn = String(localized: "cited without his own chain")

    /// The words a narrator receives a narration by, as the script's `key` folds them (marks off,
    /// hamza seats to alef, ى to ي, ة to ه), with the و or ف that joins them to the sentence dropped.
    private static let transmissions: [String: String] = [
        "حدثنا": "narrated to us", "حدثني": "narrated to me", "حدثناه": "narrated it to us", "حدثنيه": "narrated it to me",
        "حدثه": "narrated to him", "حدثهم": "narrated to them", "حدثهما": "narrated to the two of them",
        "حدثتني": "she narrated to me", "حدثتنا": "she narrated to us", "حدثها": "narrated to her",
        "حدثته": "she narrated to him", "حدثتها": "she narrated to her", "حدثتهم": "she narrated to them",
        "حدثتهما": "she narrated to the two of them", "حدثاه": "the two narrated to him", "حدثوه": "they narrated to him",
        "حدثونا": "they narrated to us", "حدثوهم": "they narrated to them", "ثنا": "narrated to us",
        "اخبرنا": "informed us", "اخبرني": "informed me", "اخبرناه": "informed us of it", "اخبرنيه": "informed me of it",
        "اخبره": "informed him", "اخبرهم": "informed them", "اخبرهما": "informed the two of them",
        "اخبرتني": "she informed me", "اخبرتنا": "she informed us", "اخبرها": "informed her",
        "اخبرته": "she informed him", "اخبرتها": "she informed her", "اخبرتهم": "she informed them",
        "اخبراه": "the two informed him", "اخبروه": "they informed him", "اخبرونا": "they informed us",
        "انبانا": "told us", "انباني": "told me", "نبانا": "told us",
        "سمعت": "I heard", "سمع": "heard", "سمعنا": "we heard", "سمعا": "the two heard",
        "سمعته": "I heard him", "سمعاه": "the two heard him",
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
        "مولاه": "his mawla", "مولاته": "her mawla", "زوجها": "her husband", "زوجته": "his wife",
        "امراته": "his wife", "امراه": "a woman",
        // The same relations in the speaker's own voice and in the accusative ("حدثني أخي", "سمعت عمي",
        // "أن أباه"). Until 2026-11-22 the script gave each of these a narrator's page (every man's
        // brother on one page, named "Akhi"); they are relations, and their English is here.
        "اباه": "his father", "اباها": "her father", "ابيهما": "their father",
        "جدي": "my grandfather", "جدتي": "my grandmother", "عمي": "my paternal uncle", "عمتي": "my paternal aunt",
        "اخي": "my brother",
    ]

    /// Someone the narration leaves unnamed, as the text writes him (the script's UNNAMED: no
    /// narrator's page). Only the forms that say nothing more; a longer description ("شيخ من بني
    /// تميم") has no English and its chain's English line is left out, as for any unknown name.
    private static let unnamed: [String: String] = [
        "غير واحد": "more than one", "غيره": "another", "غيرهما": "others", "غيرهم": "others",
        "شيخ": "a shaykh", "شيخا": "a shaykh", "الثقه": "the trustworthy one", "فلان": "so-and-so",
        "رجلان": "two men", "بعضهم": "one of them", "احدهما": "one of the two", "الاخر": "the other",
        "ناس": "some people", "الناس": "the people", "قوما": "some people", "الانصار": "the Ansar",
        "اعرابي": "a Bedouin", "اعرابيا": "a Bedouin", "الاعرابي": "the Bedouin",
    ]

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

    /// A narrator's English: his indexed name when he has a profile, his relation when he is named
    /// by one, what the text calls him when it leaves him unnamed ("more than one"), else nothing.
    func narrator(arabic: String, id: Int?) -> String {
        if let id, let profile = HadithNarratorStore.shared.profile(id: id), !profile.english.isEmpty {
            return profile.english
        }
        let key = Self.fold(arabic)
        // "حَدَّثَنَا أَبِي" (1,900 chains) and "عَنْ أُبَيٍّ" (twelve) fold to the same letters, and the
        // script files both as a relation, so the vowels decide: a damma is Ubayy, any other mark
        // is "my father", and a bare word is left unnamed.
        if key == "ابي" {
            let marks = arabic.unicodeScalars.filter { (0x064B...0x0652).contains($0.value) }
            if marks.contains(where: { $0.value == 0x064F }) { return "Ubayy" }
            return marks.isEmpty ? "" : "my father"
        }
        return Self.relations[key] ?? Self.unnamed[key] ?? ""
    }

    // MARK: The chain as a sentence

    /// Whether a word of transmission stands before the name in English ("from Nafi'", "I heard
    /// Khilas") rather than after it ("Sufyan narrated to us").
    static func leads(_ transmission: String) -> Bool {
        transmission == "from" || transmission.hasPrefix("that") || transmission.contains("heard")
            || transmission.contains("read")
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
        if leads(transmission) { return "\(transmission) \(who)" }
        for pronoun in ["she ", "the two ", "they "] where transmission.hasPrefix(pronoun) {
            return "\(who) \(transmission.dropFirst(pronoun.count))"
        }
        return "\(who) \(transmission)"
    }
}
