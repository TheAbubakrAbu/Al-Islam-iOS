import Foundation

// One narration's tree of narrators: every chain of it and of the narrations that carry its text (or
// nearly), merged from the Prophet ﷺ down through every fork to each compiler (Abu, 2026-10-27: "in
// similar chains and similar Hadiths and show/share chain create one big chain from prophet Muhammad
// and all the different forks and all the other chains ... all of this preprocessed").
//
// Nothing here merges. Scripts/build_isnad_trees.py read the chains (HadithChains.qpk) of every
// narration and of its similar narrations (SimilarHadiths.qpk), merged them where they name the same
// narrator (its header says exactly when two spellings are taken for one man, and when they are not),
// and shipped the trees: Resources/Data/Hadith/HadithIsnadTrees.qpk. This file reads a row's tree; the
// page lays it out and draws it (HadithIsnadTreeView.swift).

/// A tree as the pack holds it: the nodes in preorder, the root first, each naming its children.
struct HadithIsnadTree {
    enum Kind: Int {
        /// The Prophet ﷺ, at the root.
        case root = 0
        /// A narrator (or a relation to the one below, "أبيه", who has no profile).
        case narrator = 1
        /// A compiler, at a leaf, with the narrations this road reaches in his book.
        case compiler = 2
    }

    struct Ref: Hashable {
        let idInBook: Int
        /// The chain, as written, names the Prophet ﷺ.
        let raised: Bool
    }

    struct Node {
        let kind: Kind
        /// The narrator ids joined into this node (HadithNarrators.qpk), the fullest name first;
        /// empty at the root and for a relation.
        let narratorIDs: [Int]
        /// A relation's text as a narration writes it ("أَبِيهِ"); "" elsewhere.
        let text: String
        /// A narration beneath this narrator names the Prophet ﷺ; the page draws the link from the
        /// root dashed where none does.
        let raised: Bool
        /// Indices into `nodes`.
        let children: [Int]
        /// The compiler's book, at a leaf.
        let slug: String
        let refs: [Ref]

        var narratorID: Int? { narratorIDs.first }
    }

    let id: Int
    let nodes: [Node]

    /// The paths from the root to a compiler: what the page calls roads.
    var roads: Int { nodes.lazy.filter { $0.kind == .compiler }.count }

    /// Every narration the tree reaches, by book, in the tree's order.
    var refs: [(slug: String, idInBook: Int)] {
        var seen: Set<String> = []
        var out: [(slug: String, idInBook: Int)] = []
        for node in nodes where node.kind == .compiler {
            for ref in node.refs where seen.insert("\(node.slug):\(ref.idInBook)").inserted {
                out.append((node.slug, ref.idInBook))
            }
        }
        return out
    }

    /// The tree with only the narrations `keep` answers true for: a compiler keeps those of his
    /// narrations, a narrator stays while a road beneath him does. Nil when nothing is left.
    func pruned(keeping keep: (String, Int) -> Bool) -> HadithIsnadTree? {
        var out: [Node] = []
        func copy(_ index: Int) -> Int? {
            let node = nodes[index]
            if node.kind == .compiler {
                let refs = node.refs.filter { keep(node.slug, $0.idInBook) }
                guard !refs.isEmpty else { return nil }
                out.append(Node(kind: .compiler, narratorIDs: [], text: "", raised: refs.contains { $0.raised },
                                children: [], slug: node.slug, refs: refs))
                return out.count - 1
            }
            let place = out.count
            out.append(node)
            let children = node.children.compactMap(copy)
            guard node.kind == .root || !children.isEmpty else {
                out.removeSubrange(place...)
                return nil
            }
            let raised = children.contains { out[$0].raised }
            out[place] = Node(kind: node.kind, narratorIDs: node.narratorIDs, text: node.text, raised: raised,
                              children: children, slug: "", refs: [])
            return place
        }
        guard !nodes.isEmpty, copy(0) != nil, out.count > 1 else { return nil }
        return HadithIsnadTree(id: id, nodes: out)
    }

    /// The pack's preorder (`serialize` in the script), or nil for bytes that are not a tree.
    static func decode(id: Int, _ payload: ArraySlice<UInt8>) -> HadithIsnadTree? {
        var at = payload.startIndex
        var nodes: [Node] = []
        func varint() -> Int? {
            var value = 0
            var shift = 0
            while at < payload.endIndex, shift < 35 {
                let byte = Int(payload[at])
                at += 1
                value |= (byte & 0x7F) << shift
                if byte & 0x80 == 0 { return value }
                shift += 7
            }
            return nil
        }
        func node(depth: Int) -> Int? {
            guard depth < 64, nodes.count < 50_000, at < payload.endIndex else { return nil }
            let flags = Int(payload[at])
            at += 1
            guard let kind = Kind(rawValue: flags & 3) else { return nil }
            let place = nodes.count
            if kind == .compiler {
                guard at < payload.endIndex else { return nil }
                let book = Int(payload[at])
                at += 1
                guard let count = varint() else { return nil }
                var refs: [Ref] = []
                for _ in 0..<count {
                    guard let idInBook = varint(), at < payload.endIndex else { return nil }
                    refs.append(Ref(idInBook: idInBook, raised: payload[at] != 0))
                    at += 1
                }
                // The book index is resolved by the pack, which knows the slugs: kept in `text` for now.
                nodes.append(Node(kind: .compiler, narratorIDs: [], text: String(book), raised: refs.contains { $0.raised },
                                  children: [], slug: "", refs: refs))
                return place
            }
            var ids: [Int] = []
            var text = ""
            if kind == .narrator {
                guard let count = varint() else { return nil }
                if count == 0 {
                    guard at < payload.endIndex else { return nil }
                    let length = Int(payload[at])
                    at += 1
                    guard at + length <= payload.endIndex else { return nil }
                    text = String(decoding: payload[at..<(at + length)], as: UTF8.self)
                    at += length
                }
                for _ in 0..<count {
                    guard let narrator = varint() else { return nil }
                    ids.append(narrator)
                }
            }
            guard let count = varint() else { return nil }
            nodes.append(Node(kind: kind, narratorIDs: ids, text: text, raised: flags & 4 != 0, children: [], slug: "", refs: []))
            var children: [Int] = []
            for _ in 0..<count {
                guard let child = node(depth: depth + 1) else { return nil }
                children.append(child)
            }
            nodes[place] = Node(kind: kind, narratorIDs: ids, text: text, raised: flags & 4 != 0, children: children,
                                slug: "", refs: [])
            return place
        }
        guard node(depth: 0) == 0, at == payload.endIndex, nodes.first?.kind == .root else { return nil }
        return HadithIsnadTree(id: id, nodes: nodes)
    }

    /// The compilers' book indices turned into slugs; a leaf naming no book of the pack is not a tree.
    func naming(_ slugs: [String]) -> HadithIsnadTree? {
        var out: [Node] = []
        out.reserveCapacity(nodes.count)
        for node in nodes {
            guard node.kind == .compiler else {
                out.append(node)
                continue
            }
            guard let book = Int(node.text), slugs.indices.contains(book) else { return nil }
            out.append(Node(kind: .compiler, narratorIDs: [], text: "", raised: node.raised, children: [],
                            slug: slugs[book], refs: node.refs))
        }
        return HadithIsnadTree(id: id, nodes: out)
    }
}

/// HadithIsnadTrees.qpk in the app's pack container (`QuranPackContainer`); the layout is in
/// `write_pack` of the script. The eager section names the books (a compiler's book byte) and the
/// counts; block n (one per book) maps the book's rows to their trees (a `HadithRowBlock` by
/// idInBook: varint tree id, narrations, books, chains, narrowest point, then the ends, the narrations
/// counted, the own chain's length and who stands at the narrowest point); the blocks after hold the trees,
/// `shardSize` to a block by tree id; the last block lists the rows with the most chains, the
/// shelf's and each book's. Mapped, not read; a block is decompressed the first time a page asks.
final class HadithIsnadTreesPack: @unchecked Sendable {
    /// What a row's door says before the tree is read.
    struct Summary: Equatable {
        let tree: Int
        /// The narrations whose chains the tree merges, and the books they are from.
        let narrations: Int
        let books: Int
        /// How many different chains the hadith comes down by on the shelf: a chain is the
        /// narrators as written down to one compiler, counted once however many narrations repeat
        /// it. Zero for a row whose own text only points at another narration ("مثله"). The script
        /// counts it over a narrower family than the tree's (its header says which rows it leaves
        /// out and why), so it can be less than `narrations`.
        let chains: Int
        /// How few narrators carry it at its narrowest point: the most of its chains that share no
        /// narrator (the script's `narrowest_all`), never more than `chains`; 0 where the pack counted
        /// none (a row that only points at another narration). What names it ghareeb, azeez,
        /// mashhoor or mutawaatir (`HadithNarrowness`).
        var narrowest: Int = 0
        /// What the explanation draws around the narrowest point (Abu, 2026-11-30: "Should we show
        /// narrowest and widest point too? Like how many companions after the prophet (or if no
        /// prophet then the first guy in the chain) and how many of the last guys in the chain"): how
        /// many different narrators head the counted chains (the Companions, where they reach the
        /// Prophet ﷺ) and how many foot them (the compilers' own teachers). Both are levels every
        /// chain passes, so neither is below `narrowest`; 0 where the pack leaves them unsaid.
        var top: Int = 0
        var bottom: Int = 0
        /// How many narrations the narrowest point was counted over: this one and those with its
        /// wording. `chains` also takes in similar wording (another Companion's narration of the same
        /// meaning, a separate hadith to the scholars of hadith), so it can be more.
        var counted: Int = 0
        /// The narrators on this narration's own counted road, the Prophet ﷺ and the compiler left
        /// out (Abu: "how many people in the chain?"); 0 where the app reads no chain. `raised` when
        /// the chain names the Prophet ﷺ above them; `whole` when the road runs from the compiler's
        /// own teacher up to a Companion, so its count can stand on the Shortest Chains page (the
        /// script's `whole_road`: a road that stops at a Successor was cut short where it was read).
        var length: Int = 0
        var raised: Bool = false
        var whole: Bool = false
        /// Who stands at the narrowest point, nearest the Prophet ﷺ, where three or fewer do: their
        /// ids in the narrators pack (0 for a relation, "أبيه").
        var narrowestIDs: [Int] = []

        /// The tree the row opens, or 0: a row with one chain in its family has none (the chain sheet
        /// draws its chain), and the pack lists it only for its counts.
        var hasTree: Bool { tree > 0 }

        /// Whether the ends can be drawn around the narrowest point.
        var hasEnds: Bool { top >= narrowest && bottom >= narrowest && top > 0 && bottom > 0 && narrowest > 0 }

        /// The name the books of the science give a hadith carried by this many at its narrowest point.
        var narrowness: HadithNarrowness? { HadithNarrowness(narrowest) }

        /// The order of a list sorted by the most chains: the script's own (`rank`), so a list the
        /// app sorts stands as the lists the pack ships do.
        static func mostChainsFirst(_ a: Summary?, _ b: Summary?) -> Bool? {
            let left = (a?.chains ?? 0, a?.books ?? 0, a?.narrations ?? 0)
            let right = (b?.chains ?? 0, b?.books ?? 0, b?.narrations ?? 0)
            return left == right ? nil : left > right
        }
    }

    let slugs: [String]
    /// Each book's rows with a tree: its block's row count.
    let counts: [Int]
    let rowCount: Int
    let treeCount: Int
    let shardSize: Int
    let shardCount: Int
    /// How many hadiths the shelf's list of the most chains holds (`mostChains`).
    let rankedCount: Int
    private let container: QuranPackContainer

    static func bundledURL() -> URL? {
        Bundle.main.url(forResource: "HadithIsnadTrees", withExtension: "qpk", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithIsnadTrees", withExtension: "qpk", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithIsnadTrees", withExtension: "qpk")
    }

    /// Every block stays in the cache once read (`keepsEveryBlock`: 7.1 MB decompressed on
    /// 2026-12-13, past the fixed 6 MB written here when it was about 2.3 MB); a memory warning
    /// still empties it (`purge`).
    init?(url: URL) {
        guard let container = QuranPackContainer(url: url, keepsEveryBlock: true) else { return nil }
        var reader = QuranPackReader(bytes: container.eager)
        let books = reader.u32()
        guard books > 0, books < 64 else { return nil }
        var slugs: [String] = []
        var counts: [Int] = []
        for _ in 0..<books {
            let slug = reader.string()
            let count = reader.u32()
            guard !slug.isEmpty, count >= 0 else { return nil }
            slugs.append(slug)
            counts.append(count)
        }
        let rows = reader.u32()
        let trees = reader.u32()
        let shard = reader.u32()
        let shards = reader.u32()
        let ranked = reader.u32()
        guard reader.remaining == 0, rows > 0, trees > 0, shard > 0, shards == (trees + shard - 1) / shard,
              ranked >= 0, ranked <= rows,
              container.blockCount == books + shards + 1, container.recordCount == container.blockCount,
              container.unitCount == rows, counts.reduce(0, +) == rows else { return nil }
        self.slugs = slugs
        self.counts = counts
        self.rowCount = rows
        self.treeCount = trees
        self.shardSize = shard
        self.shardCount = shards
        self.rankedCount = ranked
        self.container = container
    }

    /// The narrators on chains the script misread, counted by hand (2026-12-22), by the hadith's number in
    /// its book. With them al-Bukhari has the twenty-two three-narrator chains his commentators count and
    /// at-Tirmidhi the one. Al-Bukhari 497 and 3041 are Salamah's own account of the Prophet's ﷺ mosque
    /// and camels, read as his words alone; 6097 is five ("I said to Abu Usamah: did al-A‘mash tell you")
    /// and at-Tirmidhi 227 four, both read as three. In Ahmad's three-narrator chains a man inside the story
    /// ("Anas, that Abu Musa asked"), a hadith read out to its teacher ("it was read to Sufyan: I heard
    /// ‘Asim") or a second road was counted as another narrator.
    private static let readByHand: [String: [Int: Int]] = [
        "bukhari": [488: 3, 2916: 3, 5865: 5],
        "tirmidhi": [227: 4],
        "thulathiyyat": [56: 3, 76: 3, 148: 3, 165: 3, 166: 3, 207: 3, 264: 3],
    ]

    /// The row's tree and counts, or nil when the script built none for it (fewer than two chains in
    /// its family). A binary search in the book's block.
    func summary(slug: String, idInBook: Int) -> Summary? {
        guard let found = reach(slug: slug, idInBook: idInBook), found.hasTree else { return nil }
        return found
    }

    /// The row's counts, with or without a tree: every row with a chain is listed (one chain, one
    /// narration, one book where no other narration of it has a chain), and the rows with none that
    /// have a tree of their sources (a compilation's). Nil for a row the pack counted nothing for.
    func reach(slug: String, idInBook: Int) -> Summary? {
        guard let book = slugs.firstIndex(of: slug) else { return nil }
        return withBlock(book, count: counts[book]) { block, count -> Summary? in
            guard let index = block.index(of: idInBook, count: count), let payload = block.payload(at: index, count: count)
            else { return nil }
            var at = payload.startIndex
            var values: [Int] = []
            while at < payload.endIndex {
                guard let value = Self.varint(payload, &at), values.count < 64 else { return nil }
                values.append(value)
            }
            guard values.count >= 5, at == payload.endIndex, values[0] >= 0, values[0] <= treeCount else { return nil }
            var summary = Summary(tree: values[0], narrations: values[1], books: values[2], chains: values[3], narrowest: values[4])
            // The ends, the narrations counted, the own chain and who stands at the narrowest point
            // (2026-11-30): a pack without them reads as before.
            if values.count >= 10, values.count == 10 + values[9] {
                summary.top = values[5]
                summary.bottom = values[6]
                summary.counted = values[7]
                summary.length = values[8] / 4
                summary.whole = values[8] & 2 != 0
                summary.raised = values[8] & 1 != 0
                summary.narrowestIDs = Array(values[10...])
            }
            if let read = Self.readByHand[slug]?[idInBook] {
                summary.length = read
                summary.whole = true
                summary.raised = true
            }
            return summary
        } ?? nil
    }

    /// The rows with the most chains, most first, one row for each hadith: a book's own list, or
    /// with no book the whole shelf's. The script chose and ordered them (`rank`); nothing is
    /// counted here. Empty for a book the pack does not name.
    func mostChains(slug: String?) -> [(slug: String, idInBook: Int)] {
        var row = 0
        if let slug {
            guard let book = slugs.firstIndex(of: slug) else { return [] }
            row = book + 1
        }
        return withBlock(slugs.count + shardCount, count: slugs.count + 1) { block, count -> [(slug: String, idInBook: Int)] in
            guard let index = block.index(of: row, count: count), let payload = block.payload(at: index, count: count)
            else { return [] }
            var at = payload.startIndex
            var out: [(slug: String, idInBook: Int)] = []
            while at < payload.endIndex {
                var named = slug
                if named == nil {
                    let book = Int(payload[at])
                    at += 1
                    guard slugs.indices.contains(book) else { return [] }
                    named = slugs[book]
                }
                guard let named, let idInBook = Self.varint(payload, &at) else { return [] }
                out.append((named, idInBook))
            }
            return out
        } ?? []
    }

    /// One LEB128 number at `at`, which moves past it; nil when the bytes end inside it.
    private static func varint(_ payload: ArraySlice<UInt8>, _ at: inout Int) -> Int? {
        var value = 0
        var shift = 0
        while at < payload.endIndex, shift < 35 {
            let byte = Int(payload[at])
            at += 1
            value |= (byte & 0x7F) << shift
            if byte & 0x80 == 0 { return value }
            shift += 7
        }
        return nil
    }

    /// Every row of a book the pack counted, with or without a tree, in `idInBook` order: the lists of
    /// one name by the narrowest point (`HadithClass`) read them.
    func reachRows(slug: String) -> [(idInBook: Int, summary: Summary)] {
        guard let book = slugs.firstIndex(of: slug) else { return [] }
        return withBlock(book, count: counts[book]) { block, count in
            (0..<count).compactMap { index in
                reach(slug: slug, idInBook: block.id(at: index)).map { (idInBook: block.id(at: index), summary: $0) }
            }
        } ?? []
    }

    /// Every row of a book that has a tree, in `idInBook` order: for the tests.
    func rows(slug: String) -> [(idInBook: Int, summary: Summary)] {
        guard let book = slugs.firstIndex(of: slug) else { return [] }
        return withBlock(book, count: counts[book]) { block, count in
            (0..<count).compactMap { index in
                summary(slug: slug, idInBook: block.id(at: index)).map { (idInBook: block.id(at: index), summary: $0) }
            }
        } ?? []
    }

    /// The tree, decoded from its shard; nil for an id the pack does not hold or bytes that are not a tree.
    func tree(id: Int) -> HadithIsnadTree? {
        guard id >= 1, id <= treeCount else { return nil }
        let shard = (id - 1) / shardSize
        let count = min(shardSize, treeCount - shard * shardSize)
        return withBlock(slugs.count + shard, count: count) { block, count -> HadithIsnadTree? in
            guard let index = block.index(of: id, count: count), let payload = block.payload(at: index, count: count)
            else { return nil }
            return HadithIsnadTree.decode(id: id, payload)?.naming(slugs)
        } ?? nil
    }

    func purge() { container.purge() }

    /// `QuranPackContainer.holdsEveryBlock`, for the test that holds the pack to it.
    var cacheHoldsEveryBlock: Bool { container.holdsEveryBlock }

    private func withBlock<T>(_ block: Int, count: Int, _ body: (HadithRowBlock, Int) -> T) -> T? {
        guard count > 0, let bytes = container.block(block),
              // The ids, the offsets, and at least the payloads' start: anything shorter is not this layout.
              bytes.count >= 8 * count + 4 else { return nil }
        return body(HadithRowBlock(bytes: bytes), count)
    }
}

/// The shipped trees, opened on first use: the chains store's shape (`HadithChainStore`). Not
/// observable; a sheet asks once when it opens.
final class HadithIsnadTreeStore: @unchecked Sendable {
    static let shared = HadithIsnadTreeStore()
    private init() {}

    private let lock = NSLock()
    private var opened = false
    private var openedPack: HadithIsnadTreesPack?

    /// The pack, opened once; nil for good when it is missing or does not parse (no door is offered).
    var pack: HadithIsnadTreesPack? {
        lock.lock()
        defer { lock.unlock() }
        if !opened {
            opened = true
            openedPack = HadithIsnadTreesPack.bundledURL().flatMap(HadithIsnadTreesPack.init(url:))
        }
        return openedPack
    }

    func summary(slug: String, idInBook: Int) -> HadithIsnadTreesPack.Summary? {
        pack?.summary(slug: slug, idInBook: idInBook)
    }

    /// The row's chains, narrations, books and narrowest point, with or without a tree
    /// (`HadithIsnadTreesPack.reach`): what a hadith row says under its reference.
    func reach(slug: String, idInBook: Int) -> HadithIsnadTreesPack.Summary? {
        pack?.reach(slug: slug, idInBook: idInBook)
    }

    /// The book's block inflated off the main thread as the book opens, so its rows' first question
    /// is a lookup (the chains store's `prewarm`).
    func prewarm(slug: String) {
        DispatchQueue.global(qos: .utility).async {
            _ = self.pack?.reach(slug: slug, idInBook: 0)
        }
    }

    func tree(id: Int) -> HadithIsnadTree? { pack?.tree(id: id) }

    /// The hadiths with the most chains, most first: a book's, or with no book the shelf's
    /// (`HadithIsnadTreesPack.mostChains`). Read once and kept: a door asks before its page does.
    func mostChains(slug: String? = nil) -> [(slug: String, idInBook: Int)] {
        let key = slug ?? ""
        lock.lock()
        let kept = ranked[key]
        lock.unlock()
        if let kept { return kept }
        // A book the pack still ranks but the shelf has left (Hisn al-Muslim, now on the Dua screen
        // only, 2026-12-06) lists nothing: its rows would open nowhere.
        let found = (pack?.mostChains(slug: slug) ?? []).filter { HadithCatalogBook.bySlug[$0.slug] != nil }
        lock.lock()
        ranked[key] = found
        lock.unlock()
        return found
    }

    /// How many hadiths the shelf's list holds: the pack header's count, which decompresses nothing,
    /// while the shelf carries every book the pack ranks; otherwise the list itself, read once and kept.
    var mostChainsCount: Int {
        guard let pack else { return 0 }
        if pack.slugs.allSatisfy({ HadithCatalogBook.bySlug[$0] != nil }) { return pack.rankedCount }
        return mostChains().count
    }

    private var ranked: [String: [(slug: String, idInBook: Int)]] = [:]

    /// Memory pressure (`MemoryTrim`): the decompressed blocks go; the next page inflates its own again.
    func purge() {
        lock.lock()
        let loaded = openedPack
        ranked = [:]
        lock.unlock()
        loaded?.purge()
    }
}

/// What the books of the science call a hadith by how few carry it at its narrowest level (Ibn Hajar,
/// Nukhbat al-Fikar; the Sciences of Hadith article's `HadithCountLadder` draws the same four): the
/// count is the pack's (`Summary.narrowest`), over the chains on this shelf, so it describes these
/// books and is no ruling. Mutawaatir from ten at every level, as-Suyuti's floor; the majority set
/// no number, so the app says which measure it used wherever it explains the name.
enum HadithNarrowness: Int, CaseIterable, Identifiable {
    case ghareeb = 1, azeez, mashhoor, mutawaatir

    /// Ten at every level: as-Suyuti's floor for mutawaatir (al-Azhar al-Mutanaathirah).
    static let mutawaatirFrom = 10

    init?(_ narrowest: Int) {
        switch narrowest {
        case ..<1: return nil
        case 1: self = .ghareeb
        case 2: self = .azeez
        case 3..<Self.mutawaatirFrom: self = .mashhoor
        default: self = .mutawaatir
        }
    }

    var id: Int { rawValue }

    /// The term in the house transliteration (the article's spellings).
    var title: String {
        switch self {
        case .ghareeb: return String(localized: "Ghareeb")
        case .azeez: return String(localized: "Azeez")
        case .mashhoor: return String(localized: "Mashhoor")
        case .mutawaatir: return String(localized: "Mutawaatir")
        }
    }

    var arabic: String {
        switch self {
        case .ghareeb: return "غَرِيب"
        case .azeez: return "عَزِيز"
        case .mashhoor: return "مَشهُور"
        case .mutawaatir: return "مُتَوَاتِر"
        }
    }

    /// Every name short of mutawaatir is aaHaad: carried by ones.
    var isAaHaad: Bool { self != .mutawaatir }

    /// What the books of the science mean by the name (Nukhbat al-Fikar's ladder).
    var definition: String {
        switch self {
        case .ghareeb: return String(localized: "Carried by a single narrator at some level of its chains.")
        case .azeez: return String(localized: "Carried by no fewer than two narrators at every level.")
        case .mashhoor: return String(localized: "Carried by three or more at every level, yet short of mutawaatir.")
        case .mutawaatir: return String(localized: "Carried at every level by so many that they could not have agreed upon a lie.")
        }
    }

    /// The ladder's count for the name, as its step reads: "1", "2", "3+", "10+".
    var step: String {
        switch self {
        case .ghareeb: return "1"
        case .azeez: return "2"
        case .mashhoor: return "3+"
        case .mutawaatir: return "\(Self.mutawaatirFrom)+"
        }
    }

    /// What the name means, with the count the pack found: "One narrator at its narrowest point".
    func meaning(_ narrowest: Int) -> String {
        switch self {
        case .ghareeb: return String(localized: "One narrator at its narrowest point")
        case .azeez: return String(localized: "Two narrators at its narrowest point")
        case .mashhoor: return String(localized: "\(narrowest) narrators at its narrowest point")
        case .mutawaatir: return String(localized: "\(narrowest) narrators even at its narrowest point")
        }
    }
}

/// Whose words a report ends with, the first division the books of the science make (Ibn Hajar,
/// Nukhbat al-Fikar; the Science of Hadith library's terms): marfoo‘, raised to the Prophet ﷺ;
/// mawqoof, stopped at a Companion; maqToo‘, cut off at a Successor or one after him. It names the
/// speaker, never the strength: a marfoo‘ report can be sahih or fabricated, and a mawqoof one can
/// have a flawless chain (Abu, 2026-11-29: "Can we also divide Hadiths by the three? Marfu mawquf and
/// then the third one and if u touch it it explains what it means").
///
/// Read for every row of the shelf by Scripts/build_hadith_attribution.py (HadithAttribution.bin),
/// erring toward saying nothing: marfoo‘ where the row's chain reaches the Prophet ﷺ or its text
/// names him (a Companion telling what he said, did or approved, or what he looked like); mawqoof
/// where the chain stops at a Companion and the text names no Prophet; maqToo‘ where it stops at a
/// Successor or later and the text names neither the Prophet nor a Companion. A row the script
/// cannot place carries none.
enum HadithAttribution: Int, CaseIterable, Identifiable {
    case marfoo = 1, mawqoof, maqtoo

    var id: Int { rawValue }

    /// The term in the house transliteration (the Science of Hadith library's spellings).
    var title: String {
        switch self {
        case .marfoo: return String(localized: "Marfoo‘")
        case .mawqoof: return String(localized: "Mawqoof")
        case .maqtoo: return String(localized: "MaqToo‘")
        }
    }

    var arabic: String {
        switch self {
        case .marfoo: return "مَرفُوع"
        case .mawqoof: return "مَوقُوف"
        case .maqtoo: return "مَقطُوع"
        }
    }

    /// What the books of the science mean by it.
    var meaning: String {
        switch self {
        case .marfoo: return String(localized: "Raised to the Prophet ﷺ: his saying, his action, his approval, or a description of him.")
        case .mawqoof: return String(localized: "Stopped at a Companion: his own saying or deed, not the Prophet's ﷺ.")
        case .maqtoo: return String(localized: "Cut off at a Successor (taabi‘i) or someone after him: his own saying or deed. It says where the report ends, not that its chain has a gap.")
        }
    }

    /// How the app placed this hadith under it.
    var reason: String {
        switch self {
        case .marfoo: return String(localized: "Its chain reaches the Prophet ﷺ, or its words tell of him.")
        case .mawqoof: return String(localized: "Its chain stops at a Companion, and its words do not name the Prophet ﷺ.")
        case .maqtoo: return String(localized: "Its chain stops at a Successor or someone later, and its words name neither the Prophet ﷺ nor a Companion.")
        }
    }
}

/// Every row's `HadithAttribution`, and whether it is a hadith qudsi, four bits a row in its book's
/// order, mapped and read in place: Resources/Data/Hadith/HadithAttribution.bin, written by
/// Scripts/build_hadith_attribution.py. Layout (little endian): "HAT2", u8 books; per book u8 slug
/// length, the slug, u32 rows, u32 where its bits start (from the file's start); then the bits, row r
/// of a book at byte r / 2, bits (r % 2) * 4: the low two 0 none, 1 marfoo‘, 2 mawqoof, 3 maqToo‘,
/// bit 2 a hadith qudsi, bit 3 agreed upon. ("HAT1", two bits a row with neither, is still read.) A book whose row count
/// is not the one the app opened reads as none, so a stale file says nothing rather than the wrong thing.
final class HadithAttributionIndex: @unchecked Sendable {
    static let shared = HadithAttributionIndex()

    private let data: Data?
    private let books: [String: (rows: Int, start: Int)]
    /// Bits a row: 4 ("HAT2", with the qudsi bit) or 2 ("HAT1").
    private let width: Int

    private init() {
        let url = Bundle.main.url(forResource: "HadithAttribution", withExtension: "bin", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithAttribution", withExtension: "bin", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithAttribution", withExtension: "bin")
        guard let url, let mapped = try? Data(contentsOf: url, options: .alwaysMapped), mapped.count > 5,
              mapped.prefix(4) == Data("HAT2".utf8) || mapped.prefix(4) == Data("HAT1".utf8) else {
            data = nil
            books = [:]
            width = 2
            return
        }
        let width = mapped.prefix(4) == Data("HAT2".utf8) ? 4 : 2
        self.width = width
        let perByte = 8 / width
        var found: [String: (rows: Int, start: Int)] = [:]
        let parsed: Bool = mapped.withUnsafeBytes { raw in
            var at = 4
            let count = Int(raw[at])
            at += 1
            for _ in 0..<count {
                guard at < raw.count else { return false }
                let length = Int(raw[at])
                at += 1
                guard at + length + 8 <= raw.count,
                      let slug = String(bytes: raw[at..<(at + length)], encoding: .utf8) else { return false }
                at += length
                let rows = Int(raw.loadUnaligned(fromByteOffset: at, as: UInt32.self).littleEndian)
                let start = Int(raw.loadUnaligned(fromByteOffset: at + 4, as: UInt32.self).littleEndian)
                at += 8
                guard start + (rows + perByte - 1) / perByte <= raw.count else { return false }
                found[slug] = (rows, start)
            }
            return true
        }
        data = parsed ? mapped : nil
        books = parsed ? found : [:]
    }

    var isBundled: Bool { data != nil }

    /// How many rows the file holds for a book: the tests hold it to the book's own count.
    func rowCount(slug: String) -> Int? { books[slug]?.rows }

    /// The row's bits (`HadithBookData.Hadith.row`, its place in its book): nil out of range.
    private func bits(_ raw: UnsafeRawBufferPointer, start: Int, row: Int) -> UInt8 {
        let perByte = 8 / width
        return (raw[start + row / perByte] >> UInt8((row % perByte) * width)) & UInt8((1 << width) - 1)
    }

    private func bits(slug: String, row: Int) -> UInt8? {
        guard let data, let book = books[slug], row >= 0, row < book.rows else { return nil }
        return data.withUnsafeBytes { bits($0, start: book.start, row: row) }
    }

    /// The row's attribution (`HadithBookData.Hadith.row`, its place in its book); nil for none.
    func attribution(slug: String, row: Int) -> HadithAttribution? {
        bits(slug: slug, row: row).flatMap { HadithAttribution(rawValue: Int($0 & 0b11)) }
    }

    /// Whether the row is a hadith qudsi: the Prophet ﷺ relating Allah's words, not the Quran's (Abu,
    /// 2026-11-30: "if a Hadith is Hadith qudsi put that as a label"). The script's rule, erring toward
    /// no: the qudsi book, "فيما يرويه عن ربه", or "Allah said" followed by His words in the first person.
    func isQudsi(slug: String, row: Int) -> Bool {
        width == 4 && (bits(slug: slug, row: row) ?? 0) & 0b100 != 0
    }

    /// Whether the row is agreed upon (muttafaq ‘alayh): a hadith al-Bukhari and Muslim both narrated
    /// from the same Companion (Abu, 2026-11-30: "Yes agreed upon is fire"). The anthologies' own word
    /// where they give it (an-Nawawi, Ibn Hajar, at-Tabrizi), else the script's matching of wording and
    /// Companion across the two Sahihs; Muslim's Introduction counts for neither.
    func isAgreedUpon(slug: String, row: Int) -> Bool {
        width == 4 && (bits(slug: slug, row: row) ?? 0) & 0b1000 != 0
    }

    /// How many rows of a book carry each value, by raw value: [none, marfoo‘, mawqoof, maqToo‘].
    func counts(slug: String) -> [Int] {
        var counts = [0, 0, 0, 0]
        guard let data, let book = books[slug] else { return counts }
        data.withUnsafeBytes { raw in
            for row in 0..<book.rows {
                counts[Int(bits(raw, start: book.start, row: row) & 0b11)] += 1
            }
        }
        return counts
    }

    /// The rows of a book that carry any of `kinds`, in the book's order.
    func rows(slug: String, _ kinds: Set<HadithAttribution>) -> [Int] {
        guard let data, let book = books[slug], !kinds.isEmpty else { return [] }
        let wanted = Set(kinds.map { UInt8($0.rawValue) })
        return data.withUnsafeBytes { raw in
            (0..<book.rows).filter { row in
                wanted.contains(bits(raw, start: book.start, row: row) & 0b11)
            }
        }
    }

    /// The rows of a book that are hadith qudsi, in the book's order.
    func qudsiRows(slug: String) -> [Int] { rows(slug: slug, .qudsi) }

    /// The rows of a book that carry a mark (agreed upon, qudsi), in the book's order.
    func rows(slug: String, _ mark: HadithClass.Mark) -> [Int] {
        guard width == 4, let data, let book = books[slug] else { return [] }
        let bit = mark.bit
        return data.withUnsafeBytes { raw in
            (0..<book.rows).filter { bits(raw, start: book.start, row: $0) & bit != 0 }
        }
    }
}

/// A kind of hadith a search can name and a page can list (Abu, 2026-11-29: "Allow filtering ads
/// sorting and searching of mutawaatir and whatnot like how we search up ayahs abs pages"): the names
/// by the narrowest point (aaHaad standing for the three short of mutawaatir) or an attribution.
/// Typed alone, "mutawaatir", "mawqoof", "aahaad" or "متواتر" offer the page of that kind, as "page 5"
/// opens a page of the Quran.
struct HadithClass: Hashable, Identifiable {
    let names: Set<HadithNarrowness>
    let attribution: HadithAttribution?
    /// A mark of the attribution file's own (Abu, 2026-11-30: "when sorting by marfu and mutawaatir and
    /// hadith qudsi and stuff put agreed upon there too as its own section").
    var mark: Mark? = nil
    /// The shortest chains: narrations whose own chain runs whole to the Prophet ﷺ, by how many
    /// narrators it has, a length at a time and the fewest first (Abu, 2026-12-06: "show shortest link
    /// in chain as an option ... like how I can see marfu and whatnot", then "doesn't have to just be 3
    /// ... have different groupings ... 3 4 5 6 7 and the highest we have"). Read from the trees pack's
    /// own length of each row (`Summary.length`, `raised`, `whole`), the count the "N narrators" chip
    /// shows.
    var shortest = false

    /// What HadithAttribution.bin marks beside the attribution: bit 3 agreed upon, bit 2 a hadith qudsi.
    enum Mark: String, Hashable, CaseIterable {
        case agreed, qudsi

        var bit: UInt8 { self == .agreed ? 0b1000 : 0b100 }
    }

    var id: String {
        if shortest { return "shortest" }
        if let mark { return "mark-\(mark.rawValue)" }
        return attribution.map { "attribution-\($0.rawValue)" }
            ?? "narrow-" + names.map { String($0.rawValue) }.sorted().joined(separator: "-")
    }

    static let aaHaad = HadithClass(names: [.ghareeb, .azeez, .mashhoor], attribution: nil)

    static let shortestChains: HadithClass = {
        var kind = HadithClass(names: [], attribution: nil)
        kind.shortest = true
        return kind
    }()

    /// Whether a row stands on the Shortest Chains page, under its length: its own chain runs whole
    /// from the compiler's teacher to a Companion and names the Prophet ﷺ. Measured 2026-12-06: 51,711
    /// narrations from three narrators to ten (three: 1,053, the thulaathiyyaat of al-Bukhari, Ahmad,
    /// ad-Darimi and Ibn Majah and the shorter chains of Malik's Muwatta'; five the most, 23,070).
    static func isWholeChain(_ summary: HadithIsnadTreesPack.Summary) -> Bool {
        summary.raised && summary.whole && summary.length > 0
    }

    init(names: Set<HadithNarrowness>, attribution: HadithAttribution?) {
        self.names = names
        self.attribution = attribution
    }

    init(_ name: HadithNarrowness) { self.init(names: [name], attribution: nil) }
    init(_ kind: HadithAttribution) { self.init(names: [], attribution: kind) }
    init(_ mark: Mark) {
        self.init(names: [], attribution: nil)
        self.mark = mark
    }

    var isAaHaad: Bool { !shortest && mark == nil && attribution == nil && names == Self.aaHaad.names }

    /// A kind read from the attribution file (whose words, or a mark), listed in the books' order;
    /// a name by the narrowest point lists by the most chains.
    var isLabel: Bool { attribution != nil || mark != nil }

    var title: String {
        if shortest { return String(localized: "Shortest Chains") }
        switch mark {
        case .agreed: return String(localized: "Agreed Upon")
        case .qudsi: return String(localized: "Hadith Qudsi")
        case nil: break
        }
        if let attribution { return attribution.title }
        if isAaHaad { return String(localized: "AaHaad") }
        return names.sorted { $0.rawValue > $1.rawValue }.map(\.title).joined(separator: ", ")
    }

    var arabic: String {
        if shortest { return "الإِسنَادُ العَالِي" }
        switch mark {
        case .agreed: return "مُتَّفَقٌ عَلَيْهِ"
        case .qudsi: return "حَدِيث قُدسِي"
        case nil: break
        }
        if let attribution { return attribution.arabic }
        if isAaHaad { return "آحَاد" }
        return names.sorted { $0.rawValue > $1.rawValue }.map(\.arabic).joined(separator: "، ")
    }

    var definition: String {
        if shortest { return String(localized: "By how many narrators stand between the compiler and the Prophet ﷺ, the fewest first. Three is the highest chain, ‘aalee.") }
        switch mark {
        case .agreed: return String(localized: "Narrated by al-Bukhari and Muslim both, from the same Companion.")
        case .qudsi: return String(localized: "The Prophet ﷺ relating what Allah said, in words that are not the Quran.")
        case nil: break
        }
        if let attribution { return attribution.meaning }
        if isAaHaad { return String(localized: "Every hadith short of mutawaatir: ghareeb, azeez and mashhoor, carried by ones. Most of the Sunnah is aaHaad, and Sahih.") }
        return names.count == 1 ? names.first!.definition : ""
    }

    /// What the kind's page says under its title: the chip's card for a mark, the definition otherwise.
    var explanation: String {
        if shortest {
            return String(localized: "The hadiths by how many narrators stand between the compiler and the Prophet ﷺ, a length at a time, the fewest first. The scholars call a short chain ‘aalee, high: fewer links, fewer chances of error, and they travelled far to hear one. Al-Bukhari's highest chains have three, his thulaathiyyaat; a long chain is naazil, low.")
        }
        switch mark {
        case .agreed: return String(localized: "A hadith al-Bukhari and Muslim both narrated, from the same Companion. The scholars rank it highest among sahih hadiths: the two books the Ummah holds most authentic after the Quran agree on it.")
        case .qudsi: return String(localized: "The Prophet ﷺ relating what Allah said, in words that are not the Quran: its meaning is from Allah and, as most scholars hold, its wording from the Prophet ﷺ. It is not recited in the prayer as the Quran is, and like any hadith it is graded by its chain.")
        case nil: return definition
        }
    }

    /// How the app knows, at the foot of the kind's page.
    var footnote: String {
        if shortest {
            return String(localized: "Counted from each narration's own chain as the app reads it, by its shortest road, and only where that road runs whole from the compiler's teacher to a Companion who names the Prophet ﷺ. A chain read with a narrator missing can look shorter than it is, and one read with a story's names in it longer, so the very shortest and the very longest are worth checking in their chains.")
        }
        switch mark {
        case .agreed: return String(localized: "Taken from the compiler's own word where the book gives it (an-Nawawi, Ibn Hajar, at-Tabrizi); otherwise found by matching the wording and the Companion across the two books. A hadith the two word very differently may be left unmarked.")
        case .qudsi: return String(localized: "Marked from its words: \u{201C}from what he relates from his Lord\u{201D}, or \u{201C}Allah said\u{201D} followed by His own words. A qudsi hadith worded otherwise may be left unmarked.")
        case nil: break
        }
        return attribution != nil
            ? String(localized: "Read by the app from each chain and its words, and left unsaid where the two do not agree. It names the speaker, not the strength: a marfoo‘ report can be sahih or fabricated, and a mawqoof one can have a flawless chain.")
            : String(localized: "Each hadith is named by the fewest narrators every chain of it passes through, counted from the chains in this app's books: a count of narrators, not a grade. Mutawaatir from ten at every level, as-Suyuti's measure.")
    }

    var systemImage: String {
        if shortest { return "arrow.down.right.and.arrow.up.left" }
        switch mark {
        case .agreed: return "books.vertical.fill"
        case .qudsi: return "sparkles"
        case nil: return attribution == nil ? "arrow.triangle.branch" : "person.line.dotted.person"
        }
    }

    /// The search's door to the kind's page ("Every Mutawaatir Hadith").
    var everyTitle: String {
        if shortest { return String(localized: "Every Hadith With the Shortest Chains") }
        switch mark {
        case .agreed: return String(localized: "Every Agreed-Upon Hadith")
        case .qudsi: return String(localized: "Every Hadith Qudsi")
        case nil: return String(localized: "Every \(title) Hadith")
        }
    }

    /// The words a search may type for each kind, folded (`fold`): transliterations however spelled,
    /// and the Arabic.
    private static let words: [(HadithClass, [String])] = [
        (HadithClass(.mutawaatir), ["mutawaatir", "mutawatir", "mutawaatar", "mutawatar", "mutawwatir", "tawatur", "tawaatur", "متواتر", "المتواتر"]),
        (HadithClass(.mashhoor), ["mashhoor", "mashhur", "mashoor", "mashur", "mashhuur", "مشهور", "المشهور"]),
        (HadithClass(.azeez), ["azeez", "aziz", "aziiz", "عزيز", "العزيز"]),
        (HadithClass(.ghareeb), ["ghareeb", "gharib", "ghareb", "ghariib", "غريب", "الغريب"]),
        (HadithClass.aaHaad, ["aahaad", "ahaad", "ahad", "aahad", "ahaadeeth ahad", "احاد", "الاحاد", "آحاد"]),
        (HadithClass(.marfoo), ["marfoo", "marfu", "marfuu", "marfoo'", "marfu'", "مرفوع", "المرفوع"]),
        (HadithClass(.mawqoof), ["mawqoof", "mawquf", "mauquf", "mawqouf", "mowquf", "موقوف", "الموقوف"]),
        (HadithClass(.maqtoo), ["maqtoo", "maqtu", "maqtuu", "maqtoo'", "maqtu'", "مقطوع", "المقطوع"]),
        (HadithClass(.agreed), ["agreed upon", "agreed", "muttafaq alayh", "muttafaq alaih", "muttafaq alaihi", "muttafaqun alayh",
                                "muttafaqun alaihi", "mutafaq alayh", "mutafaq alaih", "متفق عليه", "المتفق عليه"]),
        (HadithClass(.qudsi), ["qudsi", "qudsee", "qudsy", "kudsi", "قدسي", "القدسي", "قدسيه", "القدسيه", "قدسية", "القدسية"]),
        (HadithClass.shortestChains, ["shortest chain", "shortest chains", "shortest isnad", "short chain", "short chains",
                                      "aalee", "aali", "ali isnad", "isnad aali", "high chain", "high chains",
                                      "عالي", "العالي", "اسناد عالي", "الاسناد العالي", "العلو"]),
    ]

    /// Words that may stand beside the kind's name without changing what is asked.
    private static let filler: Set<String> = ["hadith", "hadiths", "hadeeth", "ahadith", "ahaadeeth", "narration", "narrations",
                                               "report", "reports", "the", "a", "حديث", "الحديث", "احاديث", "الاحاديث"]

    /// The kind a query names when it names nothing else ("mutawaatir", "mawqoof hadiths", "حديث
    /// متواتر"); nil for any other query, which searches the words as always.
    static func parse(_ query: String) -> HadithClass? {
        let words = fold(query).split(separator: " ").map(String.init).filter { !filler.contains($0) }
        guard !words.isEmpty, words.count <= 2 else { return nil }
        let typed = words.joined(separator: " ")
        return Self.words.first { $0.1.contains(typed) }?.0
    }

    /// Lowercased, marks and apostrophes off, hamza seats as bare alif: what `words` holds.
    private static func fold(_ text: String) -> String {
        let lowered = text.foldingLatinDiacritics.lowercased()
            .replacingOccurrences(of: "\u{2018}", with: "").replacingOccurrences(of: "\u{2019}", with: "")
            .replacingOccurrences(of: "'", with: "").replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "\u{02BF}", with: "").replacingOccurrences(of: "\u{02BE}", with: "")
        let scalars = lowered.unicodeScalars.filter { !(0x064B...0x065F).contains($0.value) && $0.value != 0x0670 && $0.value != 0x0640 }
        return String(String.UnicodeScalarView(scalars))
            .replacingOccurrences(of: "أ", with: "ا").replacingOccurrences(of: "إ", with: "ا")
            .split(whereSeparator: { $0.isWhitespace || $0 == "-" }).joined(separator: " ")
    }

    /// The rows of a book of this kind, by `idInBook`, in the book's order: the pack's counts for a
    /// name, the attribution file's bits for an attribution.
    @MainActor
    func rows(in book: HadithCatalogBook) -> [Int] {
        if shortest {
            // Found in the shelf's one pass (`HadithKindCounts.shelf`), which the doors make off the
            // main thread while they are on screen.
            return HadithKindCounts.shelf().wholeChainRows(in: book.slug)
        }
        if isLabel {
            let index = HadithAttributionIndex.shared
            let rows = mark.map { index.rows(slug: book.slug, $0) } ?? attribution.map { index.rows(slug: book.slug, [$0]) } ?? []
            guard !rows.isEmpty, let data = HadithStore.shared.cachedBook(book.slug) ?? HadithStore.shared.book(book) else { return [] }
            return rows.compactMap { row in
                data.hadiths.indices.contains(row) ? data.hadiths[row].idInBook : nil
            }
        }
        guard let pack = HadithIsnadTreeStore.shared.pack else { return [] }
        return pack.reachRows(slug: book.slug).compactMap { row in
            row.summary.narrowness.map { names.contains($0) } == true ? row.idInBook : nil
        }
    }
}

/// How many hadiths of each kind the shelf holds: the Kinds of Hadith page under Hadiths With the
/// Most Chains (`HadithKindsView`). Counted once, a pass over every row of the trees pack and the
/// attribution file (its door does it off the main thread while it is on screen), then kept.
struct HadithKindCounts: Sendable {
    var narrowness: [HadithNarrowness: Int] = [:]
    var attribution: [HadithAttribution: Int] = [:]
    /// Agreed upon and qudsi, by book slug.
    var marks: [HadithClass.Mark: [String: Int]] = [:]
    /// The shortest chains (`HadithClass.shortestChains`), by length, then by book slug, each book's
    /// rows in its order.
    var lengthRows: [Int: [String: [Int]]] = [:]
    /// Rows the pack has no narrowest point for, and rows the attribution file leaves unplaced.
    var notCounted = 0
    var unplaced = 0

    /// Every hadith on the shelf: each is placed by whose words it is, or left unplaced.
    var total: Int { attribution.values.reduce(unplaced, +) }

    func count(_ kind: HadithClass) -> Int {
        if kind.shortest { return lengths.reduce(0) { $0 + $1.count } }
        if let mark = kind.mark { return marks[mark]?.values.reduce(0, +) ?? 0 }
        if let attribution = kind.attribution { return self.attribution[attribution] ?? 0 }
        return kind.names.reduce(0) { $0 + (narrowness[$1] ?? 0) }
    }

    /// The Shortest Chains page's lengths, fewest narrators first, with how many hadiths each holds.
    var lengths: [(length: Int, count: Int)] {
        lengthRows.keys.sorted().map { length in
            (length, lengthRows[length]?.values.reduce(0) { $0 + $1.count } ?? 0)
        }
    }

    /// A book's rows on the Shortest Chains page, every length, in the book's order.
    func wholeChainRows(in slug: String) -> [Int] {
        lengthRows.values.flatMap { $0[slug] ?? [] }.sorted()
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var cached: HadithKindCounts?

    /// The counts, counted on the first call.
    static func shelf() -> HadithKindCounts {
        lock.lock()
        if let cached {
            lock.unlock()
            return cached
        }
        lock.unlock()
        var counts = HadithKindCounts()
        let index = HadithAttributionIndex.shared
        let pack = HadithIsnadTreeStore.shared.pack
        for book in HadithCatalogBook.all {
            let byAttribution = index.counts(slug: book.slug)
            counts.unplaced += byAttribution[0]
            for kind in HadithAttribution.allCases {
                counts.attribution[kind, default: 0] += byAttribution[kind.rawValue]
            }
            for mark in HadithClass.Mark.allCases {
                counts.marks[mark, default: [:]][book.slug] = index.rows(slug: book.slug, mark).count
            }
            var named = 0
            for row in pack?.reachRows(slug: book.slug) ?? [] {
                if HadithClass.isWholeChain(row.summary) {
                    counts.lengthRows[row.summary.length, default: [:]][book.slug, default: []].append(row.idInBook)
                }
                guard let name = row.summary.narrowness else { continue }
                counts.narrowness[name, default: 0] += 1
                named += 1
            }
            counts.notCounted += max(0, (index.rowCount(slug: book.slug) ?? 0) - named)
        }
        lock.lock()
        cached = counts
        lock.unlock()
        return counts
    }
}
