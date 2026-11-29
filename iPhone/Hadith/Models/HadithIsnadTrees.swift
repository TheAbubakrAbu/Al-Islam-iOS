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
/// idInBook: varint tree id, narrations, books, chains); the blocks after hold the trees,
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

        /// The tree the row opens, or 0: a row with one chain in its family has none (the chain sheet
        /// draws its chain), and the pack lists it only for its counts.
        var hasTree: Bool { tree > 0 }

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

    /// Every block decompressed comes to about 2.3 MB, so all of them fit the cache at once (the
    /// budget only bounds a corrupt header); a memory warning still empties it (`purge`).
    init?(url: URL) {
        guard let container = QuranPackContainer(url: url, budget: 6 * 1024 * 1024) else { return nil }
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
            for _ in 0..<5 {
                guard let value = Self.varint(payload, &at) else { return nil }
                values.append(value)
            }
            guard at == payload.endIndex, values[0] >= 0, values[0] <= treeCount else { return nil }
            return Summary(tree: values[0], narrations: values[1], books: values[2], chains: values[3], narrowest: values[4])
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
        let found = pack?.mostChains(slug: slug) ?? []
        lock.lock()
        ranked[key] = found
        lock.unlock()
        return found
    }

    /// How many hadiths the shelf's list holds, from the pack's header: nothing is decompressed.
    var mostChainsCount: Int { pack?.rankedCount ?? 0 }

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

/// Every row's `HadithAttribution`, two bits a row in its book's order, mapped and read in place:
/// Resources/Data/Hadith/HadithAttribution.bin, written by Scripts/build_hadith_attribution.py.
/// Layout (little endian): "HAT1", u8 books; per book u8 slug length, the slug, u32 rows, u32 where
/// its bits start (from the file's start); then the bits, row r of a book at byte r / 4, bits
/// (r % 4) * 2 (0 none, 1 marfoo‘, 2 mawqoof, 3 maqToo‘). A book whose row count is not the one the
/// app opened reads as none, so a stale file says nothing rather than the wrong thing.
final class HadithAttributionIndex: @unchecked Sendable {
    static let shared = HadithAttributionIndex()

    private let data: Data?
    private let books: [String: (rows: Int, start: Int)]

    private init() {
        let url = Bundle.main.url(forResource: "HadithAttribution", withExtension: "bin", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithAttribution", withExtension: "bin", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithAttribution", withExtension: "bin")
        guard let url, let mapped = try? Data(contentsOf: url, options: .alwaysMapped), mapped.count > 5,
              mapped.prefix(4) == Data("HAT1".utf8) else {
            data = nil
            books = [:]
            return
        }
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
                guard start + (rows + 3) / 4 <= raw.count else { return false }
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

    /// The row's attribution (`HadithBookData.Hadith.row`, its place in its book); nil for none.
    func attribution(slug: String, row: Int) -> HadithAttribution? {
        guard let data, let book = books[slug], row >= 0, row < book.rows else { return nil }
        let byte = data[data.startIndex + book.start + row / 4]
        return HadithAttribution(rawValue: Int((byte >> UInt8((row % 4) * 2)) & 0b11))
    }

    /// How many rows of a book carry each value, by raw value: [none, marfoo‘, mawqoof, maqToo‘].
    func counts(slug: String) -> [Int] {
        var counts = [0, 0, 0, 0]
        guard let data, let book = books[slug] else { return counts }
        data.withUnsafeBytes { raw in
            for row in 0..<book.rows {
                counts[Int((raw[book.start + row / 4] >> UInt8((row % 4) * 2)) & 0b11)] += 1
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
                wanted.contains((raw[book.start + row / 4] >> UInt8((row % 4) * 2)) & 0b11)
            }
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

    var id: String {
        attribution.map { "attribution-\($0.rawValue)" }
            ?? "narrow-" + names.map { String($0.rawValue) }.sorted().joined(separator: "-")
    }

    static let aaHaad = HadithClass(names: [.ghareeb, .azeez, .mashhoor], attribution: nil)

    init(names: Set<HadithNarrowness>, attribution: HadithAttribution?) {
        self.names = names
        self.attribution = attribution
    }

    init(_ name: HadithNarrowness) { self.init(names: [name], attribution: nil) }
    init(_ kind: HadithAttribution) { self.init(names: [], attribution: kind) }

    var isAaHaad: Bool { attribution == nil && names == Self.aaHaad.names }

    var title: String {
        if let attribution { return attribution.title }
        if isAaHaad { return String(localized: "AaHaad") }
        return names.sorted { $0.rawValue > $1.rawValue }.map(\.title).joined(separator: ", ")
    }

    var arabic: String {
        if let attribution { return attribution.arabic }
        if isAaHaad { return "آحَاد" }
        return names.sorted { $0.rawValue > $1.rawValue }.map(\.arabic).joined(separator: "، ")
    }

    var definition: String {
        if let attribution { return attribution.meaning }
        if isAaHaad { return String(localized: "Every hadith short of mutawaatir: ghareeb, azeez and mashhoor, carried by ones. Most of the Sunnah is aaHaad, and Sahih.") }
        return names.count == 1 ? names.first!.definition : ""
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
        let lowered = text.lowercased()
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
        if let attribution {
            guard let data = HadithStore.shared.cachedBook(book.slug) ?? HadithStore.shared.book(book) else { return [] }
            return HadithAttributionIndex.shared.rows(slug: book.slug, [attribution]).compactMap { row in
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
    /// Rows the pack has no narrowest point for, and rows the attribution file leaves unplaced.
    var notCounted = 0
    var unplaced = 0

    /// Every hadith on the shelf: each is placed by whose words it is, or left unplaced.
    var total: Int { attribution.values.reduce(unplaced, +) }

    func count(_ kind: HadithClass) -> Int {
        if let attribution = kind.attribution { return self.attribution[attribution] ?? 0 }
        return kind.names.reduce(0) { $0 + (narrowness[$1] ?? 0) }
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
            var named = 0
            for row in pack?.reachRows(slug: book.slug) ?? [] {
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
