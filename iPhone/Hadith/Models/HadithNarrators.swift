import Foundation

// The narrators of the shelf's chains, each with every narration that names him, and the groups of
// chains that are the same chain (Abu, 2026-10-27: "click on each person in the chain and see where
// else they are mentioned and see how many they are in, how many sahih, daif, etc and how many
// Hadiths they narrated and show all of them"; "all chains that are the exact same"; "all of this
// preprocessed and efficient and done so beforehand").
//
// Nothing here counts or compares. Scripts/build_hadith_chains.py numbered every narrator of every
// chain it reads (one id per name as the shelf writes it, the written forms of one man joined by the
// rules its `Identities` prints: a title set aside, the accusative alef, at the top of a chain a
// shorter name folded into the one fuller name it fits ten to one and a nisba dropped, and a bare
// name read under its student; a relation like "أبيه" has none), numbered
// the chains that are the same chain narrator for narrator, wrote both ids into the chain codes
// (HadithChains.swift), and shipped the profiles and the lists: Resources/Data/Hadith/HadithNarrators.qpk.
// This file reads a profile, a narrator's list, or a group's members, each a binary search in one
// decompressed block.

/// The six counts a profile carries, in the pack's order (`grade_category` in the script): the
/// strongest word of each grader's verdict, "graders differ" when they disagree, "none" for a book
/// that records no grading. The two Sahihs carry no grade line by design and count as sahih.
enum HadithGradeCategory: Int, CaseIterable {
    case sahih = 0, hasan, daif, differ, other, none

    var title: String {
        switch self {
        case .sahih: return String(localized: "Sahih")
        case .hasan: return String(localized: "Hasan")
        case .daif: return String(localized: "Da'if")
        case .differ: return String(localized: "Graders differ")
        case .other: return String(localized: "Other verdicts")
        case .none: return String(localized: "No grade recorded")
        }
    }
}

/// One narration naming a narrator.
struct HadithNarratorRef: Hashable {
    enum Role: Int {
        /// Somewhere along the chain.
        case link = 0
        /// The top of a chain that names the Prophet ﷺ above it: the one who narrates from him.
        case top = 1
        /// The foot of the chain: the compiler's own teacher.
        case teacher = 2
        /// The top of a chain that does not name the Prophet ﷺ: the chain as written goes no higher
        /// than this narrator, so the narration is his own words or his own account. Its own place
        /// since 2026-11-22; until then such a row read `top`, and the page badged it "From the
        /// Prophet ﷺ" (815 of 'Ali's rows for the 590 that reach the Prophet ﷺ).
        case end = 3
    }

    let slug: String
    let idInBook: Int
    let role: Role
    let grade: HadithGradeCategory
}

/// How a narrator's narrations stand inside one book, or inside some narrations of it (a chapter):
/// how many name him there, and at which place of the chain.
struct HadithNarratorTally: Equatable {
    /// The narrations there whose chain names him.
    var narrations = 0
    /// Those he narrates from the Prophet ﷺ himself (`HadithNarratorRef.Role.top`).
    var fromProphet = 0
    /// Those in which he is the compiler's own teacher.
    var teacher = 0
    /// Those whose chain, as written, stops at him.
    var ends = 0

    /// The middle links: every narration that is none of the three ends.
    var links: Int { narrations - fromProphet - teacher - ends }

    fileprivate mutating func count(_ role: HadithNarratorRef.Role) {
        narrations += 1
        switch role {
        case .top: fromProphet += 1
        case .teacher: teacher += 1
        case .end: ends += 1
        case .link: break
        }
    }
}

/// Who the chains of one book name, narration by narration: the narrators' own lists (the pack's
/// refs) turned the other way round, for the narrators of a book and of a chapter (Abu, 2026-11-23:
/// "Within each book at the bottom have narrators but only include if in the book ... would be nice
/// to have the same thing with each chapter"). Nothing is counted anew: a narration stands here
/// under a narrator exactly when his page lists it, with the place his page gives it, so a count
/// here and his page held to the same book always agree. One walk of the refs blocks
/// (`HadithNarratorsPack.bookIndex`), kept for the book on screen.
struct HadithNarratorBookIndex {
    let slug: String
    /// By narration number: each narrator its chain names, packed as his id times four plus his place.
    fileprivate let byRow: [Int: [UInt32]]
    /// Everyone the book's chains name, with his counts across the whole book.
    let narrators: [Int: HadithNarratorTally]

    /// The narrators of some narrations of the book (a chapter's), with their counts in those alone.
    func narrators(rows: [Int]) -> [Int: HadithNarratorTally] {
        var out: [Int: HadithNarratorTally] = [:]
        for row in rows {
            for packed in byRow[row] ?? [] {
                guard let role = HadithNarratorRef.Role(rawValue: Int(packed & 3)) else { continue }
                out[Int(packed >> 2), default: HadithNarratorTally()].count(role)
            }
        }
        return out
    }
}

/// Where a narrator stands in the chains that reach the Prophet ﷺ: his usual distance from him.
/// 1 is the generation that narrates from the Prophet ﷺ himself (the Companions), 2 the one that
/// narrates from them (the Successors), and so on down to the compilers' teachers; 0 when none of his
/// chains, as written, reaches the Prophet ﷺ. Counted ahead of time by Scripts/build_hadith_chains.py
/// as the most common of his places; a Companion who also narrates from another Companion keeps his.
enum HadithNarratorGeneration {
    static func title(_ generation: Int) -> String {
        switch generation {
        case 0: return String(localized: "Not placed")
        case 1: return String(localized: "Companions")
        case 2: return String(localized: "Successors (Tabi'un)")
        case 3: return String(localized: "Successors of the Successors")
        default: return String(localized: "Generation \(generation)")
        }
    }

    /// The short form a row shows beside a name.
    static func label(_ generation: Int) -> String {
        switch generation {
        case 0: return ""
        case 1: return String(localized: "Companion")
        case 2: return String(localized: "Successor")
        default: return String(localized: "Generation \(generation)")
        }
    }
}

/// A narrator's page: his name as the shelf most often writes it, and his counts.
struct HadithNarratorProfile: Identifiable {
    let id: Int
    let name: String
    /// His name in English letters (Scripts/arabic_translit.py), as the shelf's titles are written.
    let english: String
    /// The folded name the index files him under, for search (marks and hamza seats set aside).
    let key: String
    /// His usual distance from the Prophet ﷺ (`HadithNarratorGeneration`); 0 unknown.
    let generation: Int
    /// The other ways the shelf writes his name, each with how many narrations write it so: a title
    /// set aside ("أم المؤمنين"), a shorter form ("ابن مسعود" for "عبد الله بن مسعود"), a bare name read
    /// under his student ("عبد الله" under Abu Wa'il). Empty when the shelf writes him one way.
    let forms: [(name: String, count: Int)]
    /// Every narration whose chain names him.
    let narrations: Int
    /// The narrations he narrates from the Prophet ﷺ himself (the top of a chain that reaches him).
    let fromProphet: Int
    /// The narrations in which he is the compiler's own teacher (the foot of the chain).
    let teacher: Int
    /// The narrations whose chain, as written, stops at him and names no one above (`Role.end`).
    let ends: Int
    /// By grade, in `HadithGradeCategory` order.
    let grades: [Int]
    /// By book, in the pack's book order, the books with none left out.
    let books: [(slug: String, count: Int)]

    func count(_ grade: HadithGradeCategory) -> Int {
        grades.indices.contains(grade.rawValue) ? grades[grade.rawValue] : 0
    }
}

/// HadithNarrators.qpk in the app's pack container (`QuranPackContainer`); the layout is in
/// `write_narrators_pack` of the script. The eager section names the books (a ref's book byte), the
/// narrator count, the shard size and count, and the group count. Block 0 is the profiles, a
/// `HadithRowBlock` by narrator id; blocks 1 to S are the lists, shard k holding the ids
/// k*shard+1 ... (k+1)*shard; the last block is the groups, by group id. Mapped, not read; a block is
/// decompressed the first time a page asks for a row of it.
final class HadithNarratorsPack: @unchecked Sendable {
    let slugs: [String]
    let narratorCount: Int
    let shardSize: Int
    let shardCount: Int
    let groupCount: Int
    private let container: QuranPackContainer

    static func bundledURL() -> URL? {
        Bundle.main.url(forResource: "HadithNarrators", withExtension: "qpk", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithNarrators", withExtension: "qpk", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithNarrators", withExtension: "qpk")
    }

    /// Every block stays in the cache once read (`keepsEveryBlock`: 6.6 MB decompressed on
    /// 2026-12-13, 3.95 MB of it the one block of names every chain line reads); a memory warning
    /// still empties it (`purge`). The cache was a fixed 4 MB from the day the pack was 2.3 MB, and
    /// once the pack passed it the names were dropped whenever a book's lists were read and inflated
    /// again by the next row.
    init?(url: URL) {
        guard let container = QuranPackContainer(url: url, keepsEveryBlock: true) else { return nil }
        var reader = QuranPackReader(bytes: container.eager)
        let books = reader.u32()
        guard books > 0, books < 64 else { return nil }
        var slugs: [String] = []
        for _ in 0..<books {
            let slug = reader.string()
            guard !slug.isEmpty else { return nil }
            slugs.append(slug)
        }
        let narrators = reader.u32()
        let shard = reader.u32()
        let shards = reader.u32()
        let groups = reader.u32()
        guard reader.remaining == 0, narrators > 0, shard > 0, shards == (narrators + shard - 1) / shard,
              container.blockCount == shards + 2, container.recordCount == container.blockCount,
              container.unitCount == narrators else { return nil }
        self.slugs = slugs
        self.narratorCount = narrators
        self.shardSize = shard
        self.shardCount = shards
        self.groupCount = groups
        self.container = container
    }

    /// The narrator's page, or nil for an id the pack does not hold.
    func profile(id: Int) -> HadithNarratorProfile? {
        guard id >= 1, id <= narratorCount else { return nil }
        return withBlock(0, count: narratorCount) { block, count -> HadithNarratorProfile? in
            guard let index = block.index(of: id, count: count), let payload = block.payload(at: index, count: count)
            else { return nil }
            return decodeProfile(id: id, payload: payload)
        } ?? nil
    }

    /// Every narrator the pack holds, by id: one walk of the profiles block, for the index of
    /// narrators (HadithNarratorViews.swift). About 7,400 short decodes, off the main thread.
    func allProfiles() -> [HadithNarratorProfile] {
        withBlock(0, count: narratorCount) { block, count -> [HadithNarratorProfile] in
            var out: [HadithNarratorProfile] = []
            out.reserveCapacity(count)
            for index in 0..<count {
                guard let payload = block.payload(at: index, count: count),
                      let profile = decodeProfile(id: block.id(at: index), payload: payload) else { continue }
                out.append(profile)
            }
            return out
        } ?? []
    }

    /// One profile's payload (`narrator_payload` in the script), or nil when it is not this layout.
    private func decodeProfile(id: Int, payload: ArraySlice<UInt8>) -> HadithNarratorProfile? {
        var reader = QuranPackReader(bytes: Array(payload))
        let name = reader.string()
        let narrations = reader.u32()
        let fromProphet = reader.u32()
        let teacher = reader.u32()
        let ends = reader.u32()
        let grades = (0..<HadithGradeCategory.allCases.count).map { _ in reader.u32() }
        let books = reader.u8()
        guard !name.isEmpty, books == slugs.count else { return nil }
        var byBook: [(slug: String, count: Int)] = []
        for slug in slugs {
            let count = reader.u32()
            if count > 0 { byBook.append((slug, count)) }
        }
        let generation = reader.u8()
        let english = reader.string()
        let key = reader.string()
        let formCount = reader.u16()
        var forms: [(name: String, count: Int)] = []
        forms.reserveCapacity(formCount)
        for _ in 0..<formCount {
            let form = reader.string()
            let count = reader.u32()
            guard !form.isEmpty else { return nil }
            forms.append((form, count))
        }
        guard reader.remaining == 0 else { return nil }
        return HadithNarratorProfile(id: id, name: name, english: english, key: key, generation: generation, forms: forms,
                                     narrations: narrations, fromProphet: fromProphet, teacher: teacher, ends: ends,
                                     grades: grades, books: byBook)
    }

    /// Every narration naming the narrator, in the shelf's order (book, then row).
    func refs(id: Int) -> [HadithNarratorRef] {
        guard id >= 1, id <= narratorCount else { return [] }
        let shard = (id - 1) / shardSize
        let count = min(shardSize, narratorCount - shard * shardSize)
        return withBlock(1 + shard, count: count) { block, count -> [HadithNarratorRef] in
            guard let index = block.index(of: id, count: count), let payload = block.payload(at: index, count: count)
            else { return [] }
            let size = 7
            guard payload.count % size == 0 else { return [] }
            var out: [HadithNarratorRef] = []
            out.reserveCapacity(payload.count / size)
            var at = payload.startIndex
            while at + size <= payload.endIndex {
                let book = Int(payload[at])
                let row = Int(payload[at + 1]) | Int(payload[at + 2]) << 8 | Int(payload[at + 3]) << 16 | Int(payload[at + 4]) << 24
                let role = HadithNarratorRef.Role(rawValue: Int(payload[at + 5]))
                let grade = HadithGradeCategory(rawValue: Int(payload[at + 6]))
                at += size
                guard slugs.indices.contains(book), let role, let grade else { continue }
                out.append(HadithNarratorRef(slug: slugs[book], idInBook: row, role: role, grade: grade))
            }
            return out
        } ?? []
    }

    /// The narrations carried by the chains of a group, in the shelf's order.
    func members(group: Int) -> [(slug: String, idInBook: Int)] {
        guard group >= 1, group <= groupCount else { return [] }
        return withBlock(shardCount + 1, count: groupCount) { block, count -> [(slug: String, idInBook: Int)] in
            guard let index = block.index(of: group, count: count), let payload = block.payload(at: index, count: count)
            else { return [] }
            let size = 5
            guard payload.count % size == 0 else { return [] }
            var out: [(slug: String, idInBook: Int)] = []
            var at = payload.startIndex
            while at + size <= payload.endIndex {
                let book = Int(payload[at])
                let row = Int(payload[at + 1]) | Int(payload[at + 2]) << 8 | Int(payload[at + 3]) << 16 | Int(payload[at + 4]) << 24
                at += size
                guard slugs.indices.contains(book) else { continue }
                out.append((slugs[book], row))
            }
            return out
        } ?? []
    }

    /// Every narrator's list read for one book (`HadithNarratorBookIndex`): one pass over the refs
    /// where they lie, nothing made into an object but the answer. Nil for a book the pack does not
    /// know (a collection whose rows carry no chain). Off the main thread: it inflates every shard.
    func bookIndex(slug: String) -> HadithNarratorBookIndex? {
        guard let book = slugs.firstIndex(of: slug) else { return nil }
        var byRow: [Int: [UInt32]] = [:]
        var narrators: [Int: HadithNarratorTally] = [:]
        let size = 7
        for shard in 0..<shardCount {
            let count = min(shardSize, narratorCount - shard * shardSize)
            withBlock(1 + shard, count: count) { block, count in
                for index in 0..<count {
                    guard let payload = block.payload(at: index, count: count), payload.count % size == 0 else { continue }
                    let id = block.id(at: index)
                    guard id >= 1 else { continue }
                    var at = payload.startIndex
                    while at + size <= payload.endIndex {
                        defer { at += size }
                        guard Int(payload[at]) == book,
                              let role = HadithNarratorRef.Role(rawValue: Int(payload[at + 5])) else { continue }
                        let row = Int(payload[at + 1]) | Int(payload[at + 2]) << 8 | Int(payload[at + 3]) << 16 | Int(payload[at + 4]) << 24
                        byRow[row, default: []].append(UInt32(id) << 2 | UInt32(role.rawValue))
                        narrators[id, default: HadithNarratorTally()].count(role)
                    }
                }
            }
        }
        return HadithNarratorBookIndex(slug: slug, byRow: byRow, narrators: narrators)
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

/// The shipped narrators, opened on first use: the chains store's shape (`HadithChainStore`). Not
/// observable; nothing asks on a render, only a page that opens.
final class HadithNarratorStore: @unchecked Sendable {
    static let shared = HadithNarratorStore()
    private init() {}

    private let lock = NSLock()
    private var opened = false
    private var openedPack: HadithNarratorsPack?
    /// Every profile, kept once read (`allProfiles`); let go under memory pressure.
    private var profiles: [HadithNarratorProfile]?
    /// The index of the book last asked for (`bookIndex`): the book on screen, and its chapters.
    private var lastBookIndex: HadithNarratorBookIndex?

    /// The pack, opened once; nil for good when it is missing or does not parse (no profile opens).
    var pack: HadithNarratorsPack? {
        lock.lock()
        defer { lock.unlock() }
        if !opened {
            opened = true
            openedPack = HadithNarratorsPack.bundledURL().flatMap(HadithNarratorsPack.init(url:))
        }
        return openedPack
    }

    func profile(id: Int) -> HadithNarratorProfile? { pack?.profile(id: id) }

    /// Every narrator, for the index page; empty when the pack is missing. The first ask walks
    /// the profiles block (ten thousand short decodes, tens of milliseconds) and the answer is
    /// kept, so the Hadith tab reads them off the main thread as its door appears
    /// (`HadithNarratorsDoor`) and the index opens on its first frame with nothing to wait for.
    func allProfiles() -> [HadithNarratorProfile] {
        lock.lock()
        if let profiles {
            lock.unlock()
            return profiles
        }
        lock.unlock()
        let read = pack?.allProfiles() ?? []
        lock.lock()
        if profiles == nil, !read.isEmpty { profiles = read }
        lock.unlock()
        return read
    }

    /// How many narrators the pack holds, for the door that opens the index (0 without the pack).
    var narratorCount: Int { pack?.narratorCount ?? 0 }

    func refs(id: Int) -> [HadithNarratorRef] { pack?.refs(id: id) ?? [] }

    func members(group: Int) -> [(slug: String, idInBook: Int)] { pack?.members(group: group) ?? [] }

    /// Who one book's chains name, narration by narration; nil for a book that carries no chains.
    /// The first ask of a book walks the pack's lists (off the main thread, please: 3 ms on the
    /// simulator once the shards are inflated, some tens the first time); the answer is kept until
    /// another book is asked for, so a chapter opened from its book finds it made.
    func bookIndex(slug: String) -> HadithNarratorBookIndex? {
        if let cached = cachedBookIndex(slug: slug) { return cached }
        let built = pack?.bookIndex(slug: slug)
        lock.lock()
        if let built { lastBookIndex = built }
        lock.unlock()
        return built
    }

    /// `bookIndex` when it is already made, and nil, never a walk, when it is not.
    func cachedBookIndex(slug: String) -> HadithNarratorBookIndex? {
        lock.lock()
        defer { lock.unlock() }
        return lastBookIndex?.slug == slug ? lastBookIndex : nil
    }

    /// Memory pressure (`MemoryTrim`): the decompressed blocks go; the next page inflates its own again.
    func purge() {
        lock.lock()
        let loaded = openedPack
        profiles = nil
        lastBookIndex = nil
        lock.unlock()
        loaded?.purge()
    }
}
