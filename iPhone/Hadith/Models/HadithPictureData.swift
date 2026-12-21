import Foundation
import Compression

// What the Hadith pictures draw and no other pack already holds (Abu, 2026-12-15: "Go go go more in
// Hadith"): who narrates from whom, the roads most hadiths travelled, how many hadiths two books share,
// and each hadith's length and grade. Counted ahead of time by Scripts/build_hadith_pictures.py, which
// has what each count means; this file only reads them (Resources/Data/Hadith/HadithPictures.bin).

/// HadithPictures.bin, opened on first use and read a part at a time: each part is inflated the first
/// time a picture asks for it (the links are the largest, 222 KB) and kept until memory runs short.
final class HadithPictureData: @unchecked Sendable {
    static let shared = HadithPictureData()

    /// One end of a link: a narrator and how many narrations he has with the one asked about.
    struct Link: Hashable {
        let id: Int
        let count: Int
    }

    /// Three generations from the Prophet ﷺ down that many hadiths travelled together.
    struct Road: Hashable, Identifiable {
        /// The Companion, the Successor, and the one after.
        let narrators: [Int]
        let count: Int
        var id: [Int] { narrators }
    }

    /// Per hadith of a book, by row: the words of its text after the chain, and its grade
    /// (`HadithGradeCategory`) by the grader the reader goes by (`HadithGrader`).
    struct Book: Sendable {
        let words: [UInt16]
        let grades: [UInt8]
    }

    private let lock = NSLock()
    private let file: Data?
    private let parts: [String: (offset: Int, length: Int, rawLength: Int)]
    /// Everyone each narrator heard from and everyone he passed on to, by id, the most first.
    private var links: (heardFrom: [[Link]], passedOn: [[Link]])?
    private var openedRoads: [Road]?
    private var openedShares: [String: [String: Int]]?
    private var books: [String: Book] = [:]

    private init() {
        let url = Bundle.main.url(forResource: "HadithPictures", withExtension: "bin", subdirectory: "Data/Hadith")
            ?? Bundle.main.url(forResource: "HadithPictures", withExtension: "bin", subdirectory: "Hadith")
            ?? Bundle.main.url(forResource: "HadithPictures", withExtension: "bin")
        guard let url, let data = try? Data(contentsOf: url, options: .alwaysMapped), let found = Self.contents(of: data) else {
            file = nil
            parts = [:]
            return
        }
        file = data
        parts = found
    }

    var isBundled: Bool { file != nil }

    /// The header: "HPIC", version 1, the part count, then per part its name, offset and two lengths.
    private static func contents(of data: Data) -> [String: (offset: Int, length: Int, rawLength: Int)]? {
        let head = [UInt8](data.prefix(4096))
        guard head.count > 8, head.prefix(4).elementsEqual(Array("HPIC".utf8)) else { return nil }
        func u16(_ at: Int) -> Int { Int(head[at]) | Int(head[at + 1]) << 8 }
        func u32(_ at: Int) -> Int { u16(at) | u16(at + 2) << 16 }
        guard u16(4) == 1 else { return nil }
        var cursor = 8
        var found: [String: (offset: Int, length: Int, rawLength: Int)] = [:]
        for _ in 0..<u16(6) {
            guard cursor < head.count else { return nil }
            let size = Int(head[cursor])
            guard cursor + 13 + size <= head.count,
                  let name = String(bytes: head[(cursor + 1)..<(cursor + 1 + size)], encoding: .utf8) else { return nil }
            cursor += 1 + size
            let part = (offset: u32(cursor), length: u32(cursor + 4), rawLength: u32(cursor + 8))
            guard part.length > 0, part.rawLength > 0, part.offset + part.length <= data.count else { return nil }
            found[name] = part
            cursor += 12
        }
        return found
    }

    /// One part's bytes, inflated; nil when the file has no such part or it does not inflate whole.
    private func part(_ name: String) -> [UInt8]? {
        guard let file, let part = parts[name] else { return nil }
        var raw = [UInt8](repeating: 0, count: part.rawLength)
        let written = file.withUnsafeBytes { source -> Int in
            guard let base = source.baseAddress else { return 0 }
            return raw.withUnsafeMutableBufferPointer { destination in
                compression_decode_buffer(destination.baseAddress!, part.rawLength,
                                          base.advanced(by: part.offset).assumingMemoryBound(to: UInt8.self), part.length,
                                          nil, COMPRESSION_LZFSE)
            }
        }
        return written == part.rawLength ? raw : nil
    }

    // MARK: Who from whom

    /// Everyone straight above the narrator in some chain, the most narrations first.
    func heardFrom(_ narrator: Int) -> [Link] { opened().heardFrom[safe: narrator] ?? [] }

    /// Everyone straight below the narrator in some chain, the most narrations first.
    func passedOn(_ narrator: Int) -> [Link] { opened().passedOn[safe: narrator] ?? [] }

    /// How many narrations have `student` narrating from `teacher`.
    func count(from teacher: Int, to student: Int) -> Int {
        heardFrom(student).first { $0.id == teacher }?.count ?? 0
    }

    private func opened() -> (heardFrom: [[Link]], passedOn: [[Link]]) {
        lock.lock()
        defer { lock.unlock() }
        if let links { return links }
        let read = readLinks() ?? ([], [])
        links = read
        return read
    }

    private func readLinks() -> (heardFrom: [[Link]], passedOn: [[Link]])? {
        guard let raw = part("links"), raw.count >= 8 else { return nil }
        let narrators = Self.u32(raw, 0), total = Self.u32(raw, 4)
        // The ids are the narrators pack's: a file counted on another build of it names other people.
        guard narrators == HadithNarratorStore.shared.narratorCount,
              raw.count == 8 + 2 * narrators + 4 * total else { return nil }
        var up = [[Link]](repeating: [], count: narrators + 1)
        var down = up
        let ids = 8 + 2 * narrators, counts = ids + 2 * total
        var at = 0
        for student in 1...max(narrators, 1) where student <= narrators {
            let many = Self.u16(raw, 8 + 2 * (student - 1))
            guard at + many <= total else { return nil }
            up[student].reserveCapacity(many)
            for index in at..<(at + many) {
                let teacher = Self.u16(raw, ids + 2 * index), count = Self.u16(raw, counts + 2 * index)
                guard teacher >= 1, teacher <= narrators else { return nil }
                up[student].append(Link(id: teacher, count: count))
                down[teacher].append(Link(id: student, count: count))
            }
            at += many
        }
        for teacher in down.indices where down[teacher].count > 1 {
            down[teacher].sort { ($1.count, $0.id) < ($0.count, $1.id) }
        }
        return (up, down)
    }

    /// The roads the most hadiths travelled, most first.
    var roads: [Road] {
        lock.lock()
        defer { lock.unlock() }
        if let openedRoads { return openedRoads }
        var found: [Road] = []
        if let raw = part("roads"), raw.count >= 2, raw.count == 2 + 8 * Self.u16(raw, 0) {
            found = (0..<Self.u16(raw, 0)).map { index in
                let at = 2 + 8 * index
                return Road(narrators: (0..<3).map { Self.u16(raw, at + 2 * $0) }, count: Self.u16(raw, at + 6))
            }
        }
        openedRoads = found
        return found
    }

    // MARK: The books

    /// How many hadiths of `slug` each other book carries too, in the same words or nearly.
    func shared(_ slug: String) -> [String: Int] {
        lock.lock()
        defer { lock.unlock() }
        if let openedShares { return openedShares[slug] ?? [:] }
        var found: [String: [String: Int]] = [:]
        if let raw = part("shared"), raw.count > 2 {
            let books = Self.u16(raw, 0)
            var slugs: [String] = []
            var at = 2
            while slugs.count < books, at < raw.count, at + 1 + Int(raw[at]) <= raw.count {
                slugs.append(String(bytes: raw[(at + 1)..<(at + 1 + Int(raw[at]))], encoding: .utf8) ?? "")
                at += 1 + Int(raw[at])
            }
            if slugs.count == books, raw.count == at + 2 * books * books {
                for (row, slug) in slugs.enumerated() {
                    for (column, other) in slugs.enumerated() where row != column {
                        found[slug, default: [:]][other] = Self.u16(raw, at + 2 * (row * books + column))
                    }
                }
            }
        }
        openedShares = found
        return found[slug] ?? [:]
    }

    /// A book's lengths and grades, or nil when they were counted on other rows than its `rows`.
    func book(_ slug: String, rows: Int) -> Book? {
        guard let counted = packBook(slug, rows: rows) else { return nil }
        return Book(words: counted.words,
                    grades: HadithGraderTable.shared.categories(slug: slug, pack: counted.grades, grader: .current))
    }

    /// How many hadiths the file counted in a book, for a caller that has not opened it.
    func rowCount(_ slug: String) -> Int? {
        lock.lock()
        defer { lock.unlock() }
        return parts[slug].flatMap { $0.rawLength > 4 ? ($0.rawLength - 4) / 3 : nil }
    }

    /// The book as the file has it, its grades weighed over every grader.
    private func packBook(_ slug: String, rows: Int) -> Book? {
        lock.lock()
        defer { lock.unlock() }
        if let book = books[slug] { return book.words.count == rows ? book : nil }
        guard let raw = part(slug), raw.count >= 4, Self.u32(raw, 0) == rows, raw.count == 4 + 3 * rows else { return nil }
        let book = Book(words: (0..<rows).map { UInt16(Self.u16(raw, 4 + 2 * $0)) }, grades: Array(raw[(4 + 2 * rows)...]))
        books[slug] = book
        return book
    }

    /// Memory pressure (`MemoryTrim`): everything inflated goes; the next picture reads its own again.
    func purge() {
        lock.lock()
        links = nil
        books = [:]
        lock.unlock()
        HadithGraderTable.shared.purge()
    }

    private static func u16(_ raw: [UInt8], _ at: Int) -> Int { Int(raw[at]) | Int(raw[at + 1]) << 8 }
    private static func u32(_ raw: [UInt8], _ at: Int) -> Int { u16(raw, at) | u16(raw, at + 2) << 16 }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}

/// Some narrations told apart by the road they came down, for the pictures whose ribbons open what they
/// stand for: every narration one narrator has from another, every one that came down a road of three,
/// every one he has from the Prophet ﷺ, or every one he taught a compiler.
enum HadithRoad: Hashable {
    case link(teacher: Int, student: Int)
    /// From the Prophet ﷺ down: the Companion, the Successor, the one after.
    case road([Int])
    case fromProphet(Int)
    case taught(Int, slug: String)

    /// Its narrators, from the Prophet's side down.
    var narrators: [Int] {
        switch self {
        case let .link(teacher, student): return [teacher, student]
        case let .road(narrators): return narrators
        case let .fromProphet(narrator), let .taught(narrator, _): return [narrator]
        }
    }

    var startsAtProphet: Bool {
        switch self {
        case .road, .fromProphet: return true
        case .link, .taught: return false
        }
    }

    /// The narrations on the road, in the shelf's order. A link or a road reads the chain of each
    /// narration that names every narrator of it (the fewest of their lists, a thousand or so short
    /// codes), by the rule the counts were made with (`read_links` in the script): straight above one
    /// another on one of the chain's roads.
    func narrations() -> [HadithNarratorRef] {
        let store = HadithNarratorStore.shared
        switch self {
        case let .fromProphet(narrator):
            return store.refs(id: narrator).filter { $0.role == .top }
        case let .taught(narrator, slug):
            return store.refs(id: narrator).filter { $0.role == .teacher && $0.slug == slug }
        case .link, .road:
            guard let pack = HadithChainStore.shared.pack else { return [] }
            let lists = narrators.map { store.refs(id: $0) }
            guard let fewest = lists.min(by: { $0.count < $1.count }) else { return [] }
            let sets = lists.map { list in Set(list.map { Key(slug: $0.slug, row: $0.idInBook) }) }
            return fewest.filter { ref in
                let key = Key(slug: ref.slug, row: ref.idInBook)
                guard sets.allSatisfy({ $0.contains(key) }),
                      let code = pack.code(slug: ref.slug, idInBook: ref.idInBook),
                      let parsed = HadithChainDecoder.parse(code) else { return false }
                return carries(parsed)
            }
        }
    }

    private struct Key: Hashable {
        let slug: String
        let row: Int
    }

    /// Whether some road of the chain has the narrators one straight under the other; for a road from
    /// the Prophet ﷺ, as its first three.
    private func carries(_ chain: HadithChainDecoder.Parsed) -> Bool {
        let below = chain.branches.isEmpty ? [[]] : chain.branches.map { Array($0.layers.reversed()) }
        let top = Array(chain.shared.reversed())
        let wanted = narrators
        func stands(_ layers: [HadithChainDecoder.Layer], at start: Int) -> Bool {
            guard start + wanted.count <= layers.count else { return false }
            return wanted.indices.allSatisfy { index in layers[start + index].contains { $0.narrator == wanted[index] } }
        }
        return below.contains { branch in
            let layers = top + branch
            if startsAtProphet { return chain.prophet && stands(layers, at: 0) }
            return layers.indices.contains { stands(layers, at: $0) }
        }
    }
}
