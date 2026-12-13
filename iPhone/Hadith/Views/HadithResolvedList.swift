#if os(iOS)
import SwiftUI

// The list the hadith study screens share (Abu, 2026-10-27): the similar narrations of one hadith, the
// narrations carried by the same chain, a road of a tree, and every narration naming a narrator are
// all lists of rows read in place from their books, bookmarkable and openable in the book.
//
// Since 2026-11-22 (Abu: "when I click on a narrator one theres a progress view that loads", "make it
// more powerful and useful and stronger and better filtering", "instead of filtering being at the top
// right put it at the bottom right with a search bar"):
// - A list is ready on the frame its screen opens. An entry holds its row's place in its book and
//   nothing of its text; the row reads its words when it is drawn, one block lookup, as the reader's
//   rows do. Every list used to read all of its text first, behind a spinner: about a second for a
//   narrator of six thousand narrations.
// - What shapes it lives in `HadithListModel`: the order, the groups, the books shown, where the
//   narrator stands in the chain, the grade, and a search of the narrations' own words. The screen
//   that owns the list owns the model, so its header can narrow the list too (a narrator's counts
//   are buttons).
// - The search field sits at the foot of the screen with the options menu at its far side, the
//   Quran and Arabic screens' bar.
//
// Since 2026-11-23 (Abu: "would be fire to see/filter Hadiths with the most amount of chains whether
// in narrators or add as a filter thing or as another navigation link"): every list can be put in the
// order of the most chains (`Sort.chains`), each row then saying how many chains its hadith comes
// down by; the pack counted them (`HadithIsnadTreesPack.Summary.chains`), the list only reads them.
//
// Since 2026-11-28 (Abu: "mention how many Hadiths there are too not just chains", "allow me to filter
// and sort: most books, most chains, most Hadith, allow me to check within a book alone", "list all
// the Hadiths ... and allow me to tap on it and it will open it", "for every Hadith mention how many
// chains and book it's in ... whether ahad or Aziz or mutawaatir"): every row says its chains, hadiths
// and books and its name by the narrowest point (`HadithReachLine`, behind Show Chain Counts), the
// list sorts by the most hadiths and the most books too and filters by that name, and a tap on a row
// opens it in its chapter, pushed where the list stands, so the way back is the back button.

/// One narration of a list: where it stands on the shelf, and what its list decorates it with.
struct HadithListEntry: Identifiable {
    let book: HadithCatalogBook
    /// The book's place on the shelf (`HadithCatalogBook.all`), for the book order and grouping.
    let bookOrder: Int
    let hadith: HadithBookData.Hadith
    /// The match tier, in the similar sheet; nil in the lists that have no tiers.
    let tier: SimilarHadithMatch.Tier?
    /// The match score (100 outside the similar sheet), for the closest-match order.
    let score: Int
    /// The row's badge ("82% similar", "Same text"), and a second, quieter one ("Same English").
    let badge: String?
    let secondaryBadge: String?
    /// What to tint in the row's Arabic, as UTF-16 ranges the pack shipped; empty for no tint.
    let sharedRanges: [NSRange]
    /// A narrator's list: where he stands in this narration's chain, and the grade the pack counted
    /// it under. Nil in the other lists.
    let role: HadithNarratorRef.Role?
    let category: HadithGradeCategory?

    var id: String { "\(book.slug)-\(hadith.idInBook)" }

    /// The row's words, read from its book where they stand: one block lookup, on the row's own
    /// draw. Never kept on the entry, so a list of thousands costs its text only as it is scrolled.
    var text: (arabic: String, narrator: String, text: String) { hadith.allText }

    var grades: [(name: String, grade: String)] { hadith.grades }

    /// The grade line as the row prints it ("Sahih (Al-Albani)"); "" when the book records none.
    var gradeLine: String { HadithGradeLine.joined(grades) }

    /// The line the Grade sort and the Grade grouping file the row under: its verdicts as printed, and
    /// The row's tree of narrators and its counts, when the pack built one: a binary search in its
    /// book's block, read when the row draws its chains or its list is sorted by them, never kept.
    var tree: HadithIsnadTreesPack.Summary? {
        HadithIsnadTreeStore.shared.summary(slug: book.slug, idInBook: hadith.idInBook)
    }

    /// The row's counts with or without a tree (one chain, where it is its family's only one): what
    /// the row says under its reference and what the orders by chains, hadiths and books read.
    var reach: HadithIsnadTreesPack.Summary? {
        HadithIsnadTreeStore.shared.reach(slug: book.slug, idInBook: hadith.idInBook)
    }

    /// Whose words it ends with: marfoo‘, mawqoof or maqToo‘ (`HadithAttributionIndex`), two bits.
    var attribution: HadithAttribution? {
        HadithAttributionIndex.shared.attribution(slug: book.slug, row: hadith.row)
    }

    /// A hadith qudsi (`HadithAttributionIndex.isQudsi`).
    var isQudsi: Bool {
        HadithAttributionIndex.shared.isQudsi(slug: book.slug, row: hadith.row)
    }

    /// Agreed upon (`HadithAttributionIndex.isAgreedUpon`).
    var isAgreedUpon: Bool {
        HadithAttributionIndex.shared.isAgreedUpon(slug: book.slug, row: hadith.row)
    }

    /// "Sahih" for the two Sahihs. They carry no grade line by design, because the collections are
    /// sahih, so their narrations never stand under "No Grade Recorded" (Abu, 2026-11-22: "when it
    /// says no grade reported if it's sahih Bukhari or Muslim that means sahih"). The search filters
    /// (`HadithSearchFilters.classes`) and the narrators' counts already read them so.
    var gradeGroup: String {
        let line = gradeLine
        return line.isEmpty && HadithSearchFilters.sahihayn.contains(book.slug) ? String(localized: "Sahih") : line
    }

    /// What a list asks for: a row by its key, with the decoration the list wants on it.
    struct Request {
        let slug: String
        let idInBook: Int
        var tier: SimilarHadithMatch.Tier? = nil
        var score: Int = 100
        var badge: String? = nil
        var secondaryBadge: String? = nil
        var sharedRanges: [NSRange] = []
        var role: HadithNarratorRef.Role? = nil
        var category: HadithGradeCategory? = nil
    }

    /// Every request as its entry, at once: the shelf's books are open from launch
    /// (`HadithStore.prewarmBooks`, a map and an id table each), and one that is not is opened here,
    /// two or three milliseconds. No text is read. A request whose row is not on the shelf is left out.
    @MainActor
    static func make(_ requests: [Request]) -> [HadithListEntry] {
        var books: [String: (HadithCatalogBook, HadithBookData, Int)] = [:]
        var missing: Set<String> = []
        let order = Dictionary(HadithCatalogBook.all.enumerated().map { ($0.element.slug, $0.offset) },
                               uniquingKeysWith: { first, _ in first })
        var out: [HadithListEntry] = []
        out.reserveCapacity(requests.count)
        for request in requests {
            if books[request.slug] == nil, !missing.contains(request.slug) {
                if let catalog = HadithCatalogBook.bySlug[request.slug],
                   let data = HadithStore.shared.cachedBook(request.slug) ?? HadithStore.shared.book(catalog) {
                    books[request.slug] = (catalog, data, order[request.slug] ?? order.count)
                } else {
                    missing.insert(request.slug)
                }
            }
            guard let (catalog, data, bookOrder) = books[request.slug],
                  let found = data.hadith(numbered: request.idInBook) else { continue }
            out.append(HadithListEntry(book: catalog, bookOrder: bookOrder, hadith: found, tier: request.tier,
                                       score: request.score, badge: request.badge, secondaryBadge: request.secondaryBadge,
                                       sharedRanges: request.sharedRanges, role: request.role, category: request.category))
        }
        return out
    }
}

// MARK: - The model

/// What shapes one list, and the list as shaped: the screen that shows the list makes one, hands it
/// to `HadithResolvedList`, and may narrow the list from its own header through it.
@MainActor
final class HadithListModel: ObservableObject {
    /// The order within a group: the closest match first (the pack's own order), the shelf's order,
    /// by grade, or the hadiths that come down by the most chains first. The verdicts are never
    /// ranked (see `HadithBookData.Hadith.grades`): the grade sort only keeps equal verdicts together.
    enum Sort: String, CaseIterable, Identifiable {
        case match, book, grade, chains, hadiths, books, shortest

        var id: String { rawValue }

        var title: String {
            switch self {
            case .match: return String(localized: "Closest Match")
            case .book: return String(localized: "Book Order")
            case .grade: return String(localized: "Grade")
            case .chains: return String(localized: "Most Chains")
            case .hadiths: return String(localized: "Most Hadiths")
            case .books: return String(localized: "Most Books")
            case .shortest: return String(localized: "Shortest Chain")
            }
        }

        /// The orders read from the pack's counts (`HadithListEntry.reach`). The shortest chain is
        /// one of them: its rows then say their "N narrators", the count they are ordered by.
        var readsCounts: Bool { self == .chains || self == .hadiths || self == .books || self == .shortest }
    }

    enum Grouping: String, CaseIterable, Identifiable {
        case match, book, grade, place, narrowness, attribution, length, none

        var id: String { rawValue }

        var title: String {
            switch self {
            case .match: return String(localized: "By Match")
            case .book: return String(localized: "By Book")
            case .grade: return String(localized: "By Grade")
            case .place: return String(localized: "By Place in the Chain")
            case .narrowness: return String(localized: "By Narrowest Point")
            case .attribution: return String(localized: "By Attribution")
            case .length: return String(localized: "By Chain Length")
            case .none: return String(localized: "No Groups")
            }
        }
    }

    struct Bucket: Identifiable {
        let id: String
        let title: String
        let rows: [HadithListEntry]
    }

    let entries: [HadithListEntry]
    /// The similar sheet's list: the match order and grouping are on offer, and the default.
    let tiered: Bool
    /// A narrator's list: its rows know their place in the chain and their grade, so the list can
    /// be narrowed and grouped by both.
    let narrator: Bool

    @Published var sort: Sort { didSet { if sort != oldValue { rebuild() } } }
    @Published var grouping: Grouping { didSet { if grouping != oldValue { rebuild() } } }
    /// The books taken out through the Books menu; empty shows every book.
    @Published var hiddenBooks: Set<String> = [] { didSet { if hiddenBooks != oldValue { rebuild() } } }
    /// A narrator's list held to one place in the chain; nil shows every place.
    @Published var role: HadithNarratorRef.Role? { didSet { if role != oldValue { rebuild() } } }
    /// A narrator's list held to one grade; nil shows every grade.
    @Published var grade: HadithGradeCategory? { didSet { if grade != oldValue { rebuild() } } }
    /// The list held to the hadiths of one name by the narrowest point (ghareeb, azeez, mashhoor,
    /// mutawaatir); nil shows every one.
    @Published var narrowness: HadithNarrowness? { didSet { if narrowness != oldValue { rebuild() } } }
    /// Whose words the rows end with, marfoo‘, mawqoof or maqToo‘ (Abu, 2026-11-29: "divide Hadiths
    /// by the three"); nil for every row.
    @Published var attribution: HadithAttribution? { didSet { if attribution != oldValue { rebuild() } } }
    /// The search field's text: the list is held to the narrations whose words carry every word of it.
    @Published var query = "" { didSet { if query != oldValue { search() } } }
    /// The list held to some of its rows by the screen it was opened from, by `HadithListEntry.id`,
    /// with what to call them ("This chapter of Sahih al-Bukhari"): a narrator opened from a
    /// chapter's narrators shows his narrations in that chapter. Show All lets go of it.
    @Published var held: (ids: Set<String>, title: String)? { didSet { rebuild() } }

    /// The list as shaped, a section a group.
    @Published private(set) var sections: [Bucket] = []
    /// How many rows the sections hold between them.
    @Published private(set) var shown = 0
    /// A search of the narrations' words is under way (a long list's takes a moment).
    @Published private(set) var searching = false

    /// The rows the search matched, by `HadithListEntry.id`; nil while nothing is searched for.
    private var matched: Set<String>?
    /// The query `matched` answers.
    private(set) var matchedQuery = ""
    private var searchTask: Task<Void, Never>?

    /// `sort` and `grouping`: what the list opens in, when its screen has an order of its own (the
    /// hadiths with the most chains); nil opens it as its kind does.
    init(entries: [HadithListEntry], tiered: Bool = false, narrator: Bool = false,
         sort: Sort? = nil, grouping: Grouping? = nil) {
        self.entries = entries
        self.tiered = tiered
        self.narrator = narrator
        self.sort = sort ?? (tiered ? .match : .book)
        self.grouping = grouping ?? (tiered ? .match : .book)
        rebuild()
    }

    /// The model of a list of rows by their keys (`HadithListEntry.make`).
    convenience init(requests: [HadithListEntry.Request], tiered: Bool = false, narrator: Bool = false,
                     sort: Sort? = nil, grouping: Grouping? = nil) {
        self.init(entries: HadithListEntry.make(requests), tiered: tiered, narrator: narrator, sort: sort, grouping: grouping)
    }

    var sorts: [Sort] { Sort.allCases.filter { tiered || $0 != .match } }

    var groupings: [Grouping] {
        Grouping.allCases.filter { ($0 != .match || tiered) && ($0 != .place || narrator) }
    }

    /// Whether anything narrows the list: a hidden book, a place, a grade, a search.
    var isNarrowed: Bool {
        !hiddenBooks.isEmpty || role != nil || grade != nil || narrowness != nil || attribution != nil || matched != nil || held != nil
    }

    /// Everything shown again: the books, every place and grade, the search field emptied, and
    /// the chapter the list was opened from let go.
    func reset() {
        hiddenBooks = []
        role = nil
        grade = nil
        narrowness = nil
        attribution = nil
        if held != nil { held = nil }
        if !query.isEmpty { query = "" }
    }

    /// The books the rows come from, in the shelf's order, with how many rows each has here.
    private(set) lazy var books: [(book: HadithCatalogBook, count: Int)] = {
        var counts: [String: Int] = [:]
        var found: [String: (HadithCatalogBook, Int)] = [:]
        for row in entries {
            counts[row.book.slug, default: 0] += 1
            found[row.book.slug] = (row.book, row.bookOrder)
        }
        return found.values
            .sorted { $0.1 < $1.1 }
            .map { (book: $0.0, count: counts[$0.0.slug] ?? 0) }
    }()

    /// The four places a narrator can stand in a chain, from the Prophet ﷺ down to the compiler,
    /// with what the page calls each: its tiles, its badges, the groups and the menu.
    static var places: [(role: HadithNarratorRef.Role, title: String)] {
        [(.top, String(localized: "From the Prophet ﷺ")),
         (.end, String(localized: "Top of the Chain")),
         (.link, String(localized: "Middle Links")),
         (.teacher, String(localized: "Taught the compiler"))]
    }

    /// How many of a narrator's rows stand at a place in the chain, for the menu's counts.
    func count(role: HadithNarratorRef.Role) -> Int { entries.reduce(0) { $0 + ($1.role == role ? 1 : 0) } }

    func count(grade: HadithGradeCategory) -> Int { entries.reduce(0) { $0 + ($1.category == grade ? 1 : 0) } }

    /// Every row's name by the narrowest point, read once from the pack (a binary search a row) the
    /// first time the menu or the filter asks: the menu's counts and the filter read it.
    private(set) lazy var narrownessByRow: [String: HadithNarrowness] = {
        var out: [String: HadithNarrowness] = [:]
        for row in entries {
            if let found = row.reach?.narrowness { out[row.id] = found }
        }
        return out
    }()

    /// How many of the rows carry each name, for the menu.
    func count(narrowness: HadithNarrowness) -> Int {
        narrownessByRow.values.reduce(0) { $0 + ($1 == narrowness ? 1 : 0) }
    }

    /// Every row's attribution, read once (two bits a row) when the menu or the filter first asks.
    private(set) lazy var attributionByRow: [String: HadithAttribution] = {
        var out: [String: HadithAttribution] = [:]
        for row in entries {
            if let found = row.attribution { out[row.id] = found }
        }
        return out
    }()

    func count(attribution: HadithAttribution) -> Int {
        attributionByRow.values.reduce(0) { $0 + ($1 == attribution ? 1 : 0) }
    }

    // MARK: Shaping

    private func rebuild() {
        var rows = entries
        if !hiddenBooks.isEmpty { rows = rows.filter { !hiddenBooks.contains($0.book.slug) } }
        if let role { rows = rows.filter { $0.role == role } }
        if let grade { rows = rows.filter { $0.category == grade } }
        if let narrowness {
            let names = narrownessByRow
            rows = rows.filter { names[$0.id] == narrowness }
        }
        if let attribution {
            let kinds = attributionByRow
            rows = rows.filter { kinds[$0.id] == attribution }
        }
        if let held { rows = rows.filter { held.ids.contains($0.id) } }
        if let matched { rows = rows.filter { matched.contains($0.id) } }
        shown = rows.count
        sections = grouped(sorted(rows))
    }

    private func sorted(_ rows: [HadithListEntry]) -> [HadithListEntry] {
        switch sort {
        case .match:
            return rows.sorted {
                ($0.tier?.rawValue ?? 0, -$0.score, $0.bookOrder, $0.hadith.idInBook)
                    < ($1.tier?.rawValue ?? 0, -$1.score, $1.bookOrder, $1.hadith.idInBook)
            }
        case .book:
            return rows.sorted { ($0.bookOrder, $0.hadith.idInBook) < ($1.bookOrder, $1.hadith.idInBook) }
        case .shortest:
            // The fewest narrators first among the chains that reach the Prophet ﷺ, then those that
            // stop short of him, then the rows the pack read no chain for; the most chains within a
            // length, then the shelf's order. The lengths are read once, here.
            let keyed = rows.map { (row: $0, reach: $0.reach) }
            return keyed.sorted { a, b in
                let left = Self.lengthKey(a.reach), right = Self.lengthKey(b.reach)
                if left != right { return left < right }
                return HadithIsnadTreesPack.Summary.mostChainsFirst(a.reach, b.reach)
                    ?? ((a.row.bookOrder, a.row.hadith.idInBook) < (b.row.bookOrder, b.row.hadith.idInBook))
            }.map(\.row)
        case .chains, .hadiths, .books:
            // The pack's counts and, for the chains, the pack's own order (`Summary.mostChainsFirst`);
            // the most hadiths and the most books put their own count first and then the chains. The
            // shelf's order within a tie; a row the pack counted nothing for stands last. The counts
            // are read once, here.
            let keyed = rows.map { (row: $0, reach: $0.reach) }
            let order = sort
            return keyed.sorted { a, b in
                HadithIsnadTreesPack.Summary.first(a.reach, b.reach, by: order)
                    ?? ((a.row.bookOrder, a.row.hadith.idInBook) < (b.row.bookOrder, b.row.hadith.idInBook))
            }.map(\.row)
        case .grade:
            if narrator {
                // The pack's own counts: sahih, hasan, da'if, then the rest, in the shelf's order within.
                return rows.sorted {
                    ($0.category?.rawValue ?? 9, $0.bookOrder, $0.hadith.idInBook)
                        < ($1.category?.rawValue ?? 9, $1.bookOrder, $1.hadith.idInBook)
                }
            }
            // Graded rows first, alphabetically by their line (the two Sahihs under "Sahih"); within a
            // line, the shelf's order. The lines are read once, here.
            let keyed = rows.map { (row: $0, line: $0.gradeGroup) }
            return keyed.sorted {
                ($0.line.isEmpty ? 1 : 0, $0.line, $0.row.tier?.rawValue ?? 0, -$0.row.score, $0.row.bookOrder, $0.row.hadith.idInBook)
                    < ($1.line.isEmpty ? 1 : 0, $1.line, $1.row.tier?.rawValue ?? 0, -$1.row.score, $1.row.bookOrder, $1.row.hadith.idInBook)
            }.map(\.row)
        }
    }

    /// The sorted rows cut into sections; each keeps the rows' order.
    private func grouped(_ rows: [HadithListEntry]) -> [Bucket] {
        guard !rows.isEmpty else { return [] }
        switch grouping {
        case .none:
            return [Bucket(id: "all", title: "", rows: rows)]
        case .match:
            return SimilarHadithMatch.Tier.allCases.compactMap { tier in
                let members = rows.filter { $0.tier == tier }
                return members.isEmpty ? nil : Bucket(id: "tier-\(tier.rawValue)", title: Self.title(for: tier), rows: members)
            }
        case .book:
            var byBook: [String: [HadithListEntry]] = [:]
            for row in rows { byBook[row.book.slug, default: []].append(row) }
            return byBook.values
                .sorted { ($0.first?.bookOrder ?? 0) < ($1.first?.bookOrder ?? 0) }
                .compactMap { members in
                    members.first.map { Bucket(id: "book-\($0.book.slug)", title: $0.book.displayTitle, rows: members) }
                }
        case .narrowness:
            // Mutawaatir first, down the ladder to ghareeb; the rows the pack names nothing for last.
            let names = narrownessByRow
            let buckets = HadithNarrowness.allCases.reversed().compactMap { name -> Bucket? in
                let members = rows.filter { names[$0.id] == name }
                return members.isEmpty ? nil : Bucket(id: "narrow-\(name.rawValue)", title: name.title, rows: members)
            }
            let rest = rows.filter { names[$0.id] == nil }
            return buckets + (rest.isEmpty ? [] : [Bucket(id: "narrow-none", title: String(localized: "Not Counted"), rows: rest)])
        case .attribution:
            let kinds = attributionByRow
            let buckets = HadithAttribution.allCases.compactMap { kind -> Bucket? in
                let members = rows.filter { kinds[$0.id] == kind }
                return members.isEmpty ? nil : Bucket(id: "attribution-\(kind.rawValue)", title: kind.title, rows: members)
            }
            let rest = rows.filter { kinds[$0.id] == nil }
            return buckets + (rest.isEmpty ? [] : [Bucket(id: "attribution-none", title: String(localized: "Not Placed"), rows: rest)])
        case .length:
            // One section a length among the chains that reach the Prophet ﷺ, the shortest first, then
            // the chains that stop short of him and the rows with no chain read. The order within each
            // is the sort's.
            var byLength: [Int: [HadithListEntry]] = [:]
            var unraised: [HadithListEntry] = []
            var unread: [HadithListEntry] = []
            for row in rows {
                guard let reach = row.reach, reach.length > 0 else { unread.append(row); continue }
                if reach.raised { byLength[reach.length, default: []].append(row) } else { unraised.append(row) }
            }
            var buckets = byLength.keys.sorted().compactMap { length -> Bucket? in
                guard let members = byLength[length] else { return nil }
                return Bucket(id: "length-\(length)", title: Self.lengthTitle(length), rows: members)
            }
            if !unraised.isEmpty {
                buckets.append(Bucket(id: "length-unraised", title: String(localized: "Not Reaching the Prophet ﷺ"), rows: unraised))
            }
            if !unread.isEmpty {
                buckets.append(Bucket(id: "length-none", title: String(localized: "Not Counted"), rows: unread))
            }
            return buckets
        case .place:
            // From the Prophet ﷺ down to the compiler: the chain's own order.
            return Self.places.compactMap { place in
                let members = rows.filter { $0.role == place.role }
                return members.isEmpty ? nil : Bucket(id: "place-\(place.role.rawValue)", title: place.title, rows: members)
            }
        case .grade:
            if narrator {
                return HadithGradeCategory.allCases.compactMap { category in
                    let members = rows.filter { $0.category == category }
                    return members.isEmpty ? nil : Bucket(id: "grade-\(category.rawValue)", title: category.title, rows: members)
                }
            }
            var order: [String] = []
            var byGrade: [String: [HadithListEntry]] = [:]
            for row in rows {
                let line = row.gradeGroup
                if byGrade[line] == nil { order.append(line) }
                byGrade[line, default: []].append(row)
            }
            // The largest groups first; the rows whose book records no grade last. Al-Bukhari's and
            // Muslim's are not among those: they stand under "Sahih" (`gradeGroup`).
            return order
                .sorted { a, b in
                    if a.isEmpty != b.isEmpty { return b.isEmpty }
                    let countA = byGrade[a]?.count ?? 0, countB = byGrade[b]?.count ?? 0
                    return countA != countB ? countA > countB : a < b
                }
                .compactMap { line in
                    guard let members = byGrade[line] else { return nil }
                    return Bucket(id: "grade-\(line)", title: line.isEmpty ? String(localized: "No Grade Recorded") : line, rows: members)
                }
        }
    }

    /// A row's place in the shortest-chain order: its length where the chain reaches the Prophet ﷺ,
    /// after every such chain where it stops short of him, and last where no chain was read.
    private static func lengthKey(_ reach: HadithIsnadTreesPack.Summary?) -> Int {
        guard let reach, reach.length > 0 else { return 2_000 }
        return reach.raised ? reach.length : 1_000 + reach.length
    }

    /// "3 Narrators to the Prophet ﷺ", a section of the chain-length grouping.
    static func lengthTitle(_ length: Int) -> String {
        length == 1 ? String(localized: "1 Narrator to the Prophet ﷺ") : String(localized: "\(length) Narrators to the Prophet ﷺ")
    }

    static func title(for tier: SimilarHadithMatch.Tier) -> String {
        switch tier {
        case .sameTextAndChain: return String(localized: "Same Text and Chain")
        case .sameText: return String(localized: "Same Text, Different Chain")
        case .similar: return String(localized: "Similar Wording")
        }
    }

    // MARK: Search

    /// The typed words looked for in the rows' own text, off the main thread, a beat after the last
    /// keystroke: each word folded as the packs fold their text (`HadithFold`) and matched as bytes
    /// in the search blocks the books ship, so nothing is decoded into Strings. A number alone finds
    /// the narration of that number. An emptied field shows the list whole again at once.
    private func search() {
        searchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searching = false
            matchedQuery = ""
            if matched != nil {
                matched = nil
                rebuild()
            }
            return
        }
        searching = true
        let rows = entries
        searchTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 220_000_000)
            guard !Task.isCancelled else { return }
            let found = await Task.detached(priority: .userInitiated) { Self.matches(trimmed, in: rows) }.value
            guard !Task.isCancelled, let self else { return }
            self.matched = found
            self.matchedQuery = trimmed
            self.searching = false
            self.rebuild()
        }
    }

    nonisolated private static func matches(_ raw: String, in rows: [HadithListEntry]) -> Set<String> {
        let words = raw.split(whereSeparator: \.isWhitespace).map { HadithFold.query(String($0)) }.filter { !$0.isEmpty }
        let number = raw.allSatisfy(\.isNumber) ? Int(raw) : nil
        var out: Set<String> = []
        for (index, row) in rows.enumerated() {
            if index % 512 == 0, Task.isCancelled { return out }
            if let number, row.hadith.idInBook == number || HadithCatalogBook.displayNumber(row.hadith.displayNumber) == raw {
                out.insert(row.id)
            } else if !words.isEmpty, words.allSatisfy({ row.hadith.matches($0) }) {
                out.insert(row.id)
            }
        }
        return out
    }
}

// MARK: - The list

/// The rows of a `HadithListModel` under a screen's own sections, with the bar at the foot that
/// searches and shapes them.
struct HadithResolvedList<Header: View>: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    @ObservedObject var model: HadithListModel
    /// Compact, at the top of every section (Abu, 2026-12-01: "for all those places that have ayah row
    /// or Hadith row have an option at the top of each section to be compact"). The chapter reader's
    /// own switch (`HadithChapterView.searchCompact`), so a hadith row is compact everywhere or nowhere.
    @AppStorage("hadithChapterSearchCompact") private var compactRows = false
    /// What an empty list says.
    let emptyText: String
    /// The last section's footnote: where the list came from.
    let footnote: String
    /// The search field's prompt.
    var prompt = String(localized: "Search these narrations")
    /// A row's chains open its tree of narrators (the page of the hadiths with the most chains).
    /// Off everywhere else: a tree lists narrations, and a list of narrations that opened trees
    /// would be a corridor without an end.
    var opensTrees = false
    @ViewBuilder let header: () -> Header

    /// The row whose tree is open: flag and target in one (`PushItemDestination`).
    @State private var pushedTree: HadithListEntry? = nil
    /// The row opened in its chapter by a tap.
    @State private var pushedRow: HadithListEntry? = nil

    var body: some View {
        List {
            Group {
                header()

                if model.entries.isEmpty {
                    Section {
                        EmptyStateView(emptyText, symbol: "book.closed", size: .page)
                    }
                } else {
                    if model.isNarrowed || model.searching {
                        Section {
                            narrowedRow
                        }
                    }

                    if model.sections.count > 1 {
                        Section(header: SectionPillHeader(title: String(localized: "HADITHS"), count: model.shown,
                            countText: SearchResultCount.grouped(model.shown, .hadith,
                                groups: Set(model.sections.flatMap { $0.rows.map { $0.book.slug } }).count, .book))) {
                            EmptyView()
                        }
                        .padding(.bottom, -12)
                    }

                    ForEach(Array(model.sections.enumerated()), id: \.element.id) { index, section in
                        Section {
                            ForEach(section.rows) { row in
                                // Every row says its counts while Show Chain Counts is on, and in an
                                // order read from them whatever it says (on the page of the most chains
                                // the count is the door to the tree). A tap opens the row in its chapter.
                                HadithListRow(entry: row, term: model.matchedQuery,
                                              showsCounts: hadithSettings.showHadithChainCounts || model.sort.readsCounts,
                                              compact: compactRows,
                                              openTree: opensTrees ? { pushedTree = row } : nil,
                                              open: { pushedRow = row })
                            }
                        } header: {
                            // The app's section header: capitals, Compact, and the count in its pill. A
                            // list in one piece (no grouping) is headed HADITHS, so Compact has a place.
                            SectionPillHeader(title: (section.title.isEmpty ? String(localized: "Hadiths") : section.title).localizedUppercase,
                                              count: section.rows.count,
                                              countText: model.grouping == .book
                                                ? SearchResultCount.text(section.rows.count, .hadith)
                                                : SearchResultCount.grouped(section.rows.count, .hadith, groups: Set(section.rows.map { $0.book.slug }).count, .book),
                                              compactToggle: $compactRows)
                        } footer: {
                            if index == model.sections.count - 1 {
                                Text(footnote)
                            }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                HStack(spacing: 8) {
                    SearchBar(text: $model.query, placeholder: prompt)

                    optionsMenu
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        // On the List, not on a row: a lazy row's own destination goes with the row.
        .pushDestination(item: $pushedTree) { entry in
            if let tree = entry.tree {
                HadithIsnadTreeView(book: entry.book, hadith: entry.hadith, summary: tree)
            }
        }
        .pushDestination(item: $pushedRow) { entry in
            HadithEntryReader(entry: entry)
        }
        #if DEBUG
        // "-narrationsQuery <words>": the list searched for them as it appears. Headless
        // verification only (a search field cannot be typed into from a script).
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if model.query.isEmpty, let index = arguments.firstIndex(of: "-narrationsQuery"), arguments.indices.contains(index + 1) {
                model.query = arguments[index + 1]
            }
        }
        #endif
    }

    /// What the list is held to, in one row: how many of its narrations are shown, and the way back
    /// to all of them. While a search runs, that it does.
    private var narrowedRow: some View {
        HStack(spacing: 10) {
            if model.searching {
                ProgressView()
                Text("Searching")
                    .foregroundStyle(.secondary)
            } else if model.shown == 0 {
                EmptyStateView(model.matchedQuery.isEmpty
                               ? String(localized: "No narration fits these filters.")
                               : String(localized: "No narration here carries \u{201C}\(model.matchedQuery)\u{201D}."),
                               symbol: model.matchedQuery.isEmpty ? "line.3.horizontal.decrease.circle" : "text.magnifyingglass")
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Showing \(model.shown) of \(model.entries.count)"))
                        .foregroundStyle(.secondary)
                    // What the screen before held the list to, said in its own words.
                    if let held = model.held {
                        Text(held.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer(minLength: 8)

            if model.isNarrowed {
                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { model.reset() }
                } label: {
                    Text("Show All")
                }
                .buttonStyle(.accentChip)
            }
        }
        .font(.subheadline)
    }

    // MARK: The options menu

    /// What shapes the list, as the menu at the search field's far side: the place in the chain and
    /// the grade (a narrator's list), the order, the grouping, and the books shown.
    private var optionsMenu: some View {
        Menu {
            if model.narrator {
                Section("Place in the Chain") {
                    Picker("Place in the Chain", selection: Binding(get: { model.role }, set: { pick in
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { model.role = pick }
                    })) {
                        Text("Anywhere in the Chain").tag(HadithNarratorRef.Role?.none)
                        ForEach(HadithListModel.places.filter { model.count(role: $0.role) > 0 }, id: \.role) { place in
                            Text(place.title).tag(Optional(place.role))
                        }
                    }
                    .pickerStyle(.inline)
                }

                Section {
                    Picker(selection: Binding(get: { model.grade }, set: { pick in
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { model.grade = pick }
                    })) {
                        Text("All").tag(HadithGradeCategory?.none)
                        ForEach(HadithGradeCategory.allCases.filter { model.count(grade: $0) > 0 }, id: \.rawValue) { category in
                            Text(category.title).tag(Optional(category))
                        }
                    } label: {
                        Label("Grade", systemImage: "checkmark.seal")
                    }
                    .pickerStyle(.menu)
                }
            }

            // The name by the narrowest point, where any row has one.
            let names = HadithNarrowness.allCases.reversed().filter { model.count(narrowness: $0) > 0 }
            if !names.isEmpty {
                Section {
                    Picker(selection: Binding(get: { model.narrowness }, set: { pick in
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { model.narrowness = pick }
                    })) {
                        Text("All").tag(HadithNarrowness?.none)
                        ForEach(names) { name in
                            Text(verbatim: "\(name.title) (\(model.count(narrowness: name).formatted()))").tag(Optional(name))
                        }
                    } label: {
                        Label("Narrowest Point", systemImage: "arrow.triangle.branch")
                    }
                    .pickerStyle(.menu)
                }
            }

            // Whose words the rows end with, where any row is placed.
            let kinds = HadithAttribution.allCases.filter { model.count(attribution: $0) > 0 }
            if !kinds.isEmpty {
                Section {
                    Picker(selection: Binding(get: { model.attribution }, set: { pick in
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { model.attribution = pick }
                    })) {
                        Text("All").tag(HadithAttribution?.none)
                        ForEach(kinds) { kind in
                            Text(verbatim: "\(kind.title) (\(model.count(attribution: kind).formatted()))").tag(Optional(kind))
                        }
                    } label: {
                        Label("Attribution", systemImage: "person.line.dotted.person")
                    }
                    .pickerStyle(.menu)
                }
            }

            // Inline pickers under their own headers, the Ask AI menu's shape.
            Section("Sort By") {
                Picker("Sort By", selection: Binding(get: { model.sort }, set: { pick in
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { model.sort = pick }
                })) {
                    ForEach(model.sorts) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                .pickerStyle(.inline)
            }

            Section("Group") {
                Picker("Group", selection: Binding(get: { model.grouping }, set: { pick in
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { model.grouping = pick }
                })) {
                    ForEach(model.groupings) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
                .pickerStyle(.inline)
            }

            if model.books.count > 1 {
                Section {
                    Menu {
                        ForEach(model.books, id: \.book.slug) { entry in
                            Toggle(isOn: binding(for: entry.book.slug)) {
                                Text(entry.book.displayTitle)
                                Text(String(localized: "\(entry.count) narrations"))
                            }
                            // `.automatic`, not the app's padded switch: inside a menu that style draws
                            // double-height rows with stray checkmarks (the menu toggle memory note).
                            .toggleStyle(.automatic)
                        }
                    } label: {
                        Label("Books", systemImage: "books.vertical")
                    }
                }
            }

            if model.isNarrowed {
                Section {
                    Button {
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { model.reset() }
                    } label: {
                        Label("Reset All Filters", systemImage: "arrow.counterclockwise")
                    }
                }
            }
        } label: {
            // The Arabic screen's menu button: a glass circle the search field's height, filled in
            // while something narrows the list.
            Image(systemName: model.isNarrowed ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundColor(settings.accentColor.color)
                .frame(width: 26, height: 26)
                .frame(width: 50, height: 50)
                .contentShape(Rectangle())
                .conditionalGlassEffect()
        }
        .fixedMenuOrder()
        .accessibilityLabel("Sort and group options")
    }

    private func binding(for slug: String) -> Binding<Bool> {
        Binding(
            get: { !model.hiddenBooks.contains(slug) },
            set: { shown in
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    if shown { model.hiddenBooks.remove(slug) } else { model.hiddenBooks.insert(slug) }
                }
            }
        )
    }
}

// MARK: - Open in Book

/// What a sheet does when a row asks to be opened in its book: the sheet closes itself and hands the
/// narration to the Hadith tab (`AppNavigation.openHadith`), which lands in its chapter. Set by the
/// sheet's root; a row shows "Open in Book" only where it is set.
private struct HadithOpenInBookKey: EnvironmentKey {
    static let defaultValue: ((String, Int) -> Void)? = nil
}

extension EnvironmentValues {
    var hadithOpenInBook: ((String, Int) -> Void)? {
        get { self[HadithOpenInBookKey.self] }
        set { self[HadithOpenInBookKey.self] = newValue }
    }
}

extension View {
    /// The sheet's root: rows beneath it can close it and open their narration in its book. The push
    /// waits for the sheet to be gone, so it lands on the tab's stack, not on a container on its way out.
    func hadithOpenInBook(dismiss: DismissAction) -> some View {
        modifier(HadithOpenInBookRoot(dismiss: dismiss))
    }
}

/// See `hadithOpenInBook(dismiss:)`.
private struct HadithOpenInBookRoot: ViewModifier {
    /// The request of the study sheet this one was opened over (a chain sheet raised from a row of
    /// the similar sheet), nil for the first sheet.
    @Environment(\.hadithOpenInBook) private var outer
    let dismiss: DismissAction

    func body(content: Content) -> some View {
        content.environment(\.hadithOpenInBook) { slug, idInBook in
            // Over another study sheet, the request goes to that one: closing it closes this one too.
            // Closing only this one left the first sheet standing over the book it opened.
            if let outer {
                outer(slug, idInBook)
                return
            }
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                AppNavigation.shared.openHadith(slug: slug, idInBook: idInBook)
            }
        }
    }
}

// MARK: - One row

/// One resolved narration: its reference pill (bookmarkable, like the reader's), its badges, its counts,
/// then the Arabic with the shared words tinted and the English, following the reader's show toggles,
/// and the grade line at its foot (Abu, 2026-11-28: "put the grading back at the bottom rather than at
/// the top"). A tap opens it in its chapter. The menu (ellipsis and long press alike) bookmarks, opens
/// in the book, opens the chain, copies, shares.
struct HadithListRow: View {
    private var settings: Settings { .shared }
    /// Snapshotted at creation, for the parents that re-render: the signature folds every hadith
    /// display setting this body reads (Arabic/English shown, sizes, face, accent, Allah highlight),
    /// so a change to one is a field change (2026-10-28). The row also observes the slices those
    /// settings live in (below, the `HadithRow` rule of 2026-11-29), because a list whose host
    /// observes none of them kept its old sizes until it was left and reopened.
    var renderSettingsSignature: String = Settings.shared.hadithRenderSettingsSignature
    @ObservedObject private var userData = HadithUserData.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.hadithOpenInBook) private var openInBook

    let entry: HadithListEntry
    /// The words the list was searched for, painted where the row carries them; "" paints nothing.
    var term = ""
    /// The row's counts under its reference (`HadithReachLine`): Show Chain Counts, or a list in
    /// an order read from them.
    var showsCounts = false
    /// The list's Compact (`HadithResolvedList.compactRows`): the chapter reader's dense look, the whole
    /// narration a quarter smaller (`HadithRow.dense`'s scale) with less air between its parts.
    var compact = false
    /// Opens the row's tree of narrators from its counts; nil draws them as a plain line.
    var openTree: (() -> Void)? = nil
    /// Opens the row in its chapter: a tap anywhere on it but its pill, its counts and its menu.
    var open: (() -> Void)? = nil

    /// The text's scale under Compact, the dense reader row's.
    private var textScale: CGFloat { compact ? 0.76 : 1 }

    @State private var showShareSheet = false
    @State private var showChainSheet = false

    private var accent: Color { settings.accentColor.color }

    private var isBookmarked: Bool {
        userData.isBookmarked(slug: entry.book.slug, idInBook: entry.hadith.idInBook)
    }

    private var hasChain: Bool {
        HadithChainStore.shared.hasChain(slug: entry.book.slug, idInBook: entry.hadith.idInBook)
    }

    var body: some View {
        // The row's words and verdicts, read here from the book's own blocks (one lookup each): the
        // list keeps none of them, so it opens without reading any.
        let text = entry.text
        let grades = entry.grades
        // Both toggles off still shows the Arabic: a row with nothing on it answers nothing.
        let showsArabic = (settings.showHadithArabic || !settings.showHadithEnglish) && !text.arabic.isEmpty
        let showsEnglish = settings.showHadithEnglish && !(text.narrator.isEmpty && text.text.isEmpty)
        VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            // The citation and the chips as one flow (2026-11-30): the chains and books on the citation's
            // line where it has room, the actions button over the end of it.
            let reach = entry.reach, attribution = entry.attribution
            let verdicts = HadithVerdicts(slug: entry.book.slug, grades: grades, chapterId: entry.hadith.chapterId)
            let qudsi = entry.isQudsi, agreed = entry.isAgreedUpon
            if showsCounts, HadithReachLine.shows(reach, attribution, verdicts: verdicts, qudsi: qudsi, agreed: agreed) {
                HadithReachLine(reach: reach, attribution: attribution, verdicts: verdicts, qudsi: qudsi, agreed: agreed,
                                accent: accent,
                                leading: [AnyView(pill)] + (entry.badge != nil ? [AnyView(badges)] : []),
                                firstLineTrailing: 28 + 8, firstLineSpacing: 8,
                                open: reach?.hasTree == true ? openTree : nil)
                    .overlay(alignment: .topTrailing) { actionsMenu }
            } else {
                HStack(spacing: 8) {
                    pill
                    badges
                    Spacer(minLength: 0)
                    actionsMenu
                }
            }

            if showsArabic { arabicBlock(text.arabic) }
            if showsEnglish { englishBlock(narrator: text.narrator, body: text.text) }

            // The grading in Arabic with the Arabic, as in the reader (`HadithRow.arabicGradeLine`).
            if showsArabic {
                HadithArabicGradeLine(verdicts: HadithArabicGradeIndex.shared.verdicts(slug: entry.book.slug, row: entry.hadith.row),
                                      english: grades, font: .system(size: CGFloat(settings.hadithEnglishFontSize) * textScale * 0.82))
            }
            if !grades.isEmpty {
                // A step under the English it grades, as in the reader (`HadithRow.gradeFontSize`):
                // a text style here outgrew the narration at a small English size.
                HadithGradeLine(grades: grades, font: .system(size: CGFloat(settings.hadithEnglishFontSize) * textScale * 0.82))
            }
        }
        .padding(.vertical, compact ? 0 : 4)
        .contentShape(Rectangle())
        .onTapGesture {
            guard let open else { return }
            settings.hapticFeedback()
            open()
        }
        .accessibilityAction(named: Text("Open Hadith")) { open?() }
        .contextMenu { menuItems }
        .sheet(isPresented: $showShareSheet) {
            HadithShareSheet(book: entry.book, hadith: entry.hadith)
                .smallMediumSheetPresentation(startLarge: HadithShareSheet.opensLarge())
        }
        .sheet(isPresented: $showChainSheet) {
            HadithChainSheet(book: entry.book, hadith: entry.hadith)
        }
    }

    private var actionsMenu: some View {
        Menu {
            menuItems
        } label: {
            Image(systemName: "ellipsis.circle")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 25, height: 25)
                .foregroundColor(accent)
                // The glass at the pill's 28pt height, as every row's (2026-11-16).
                .frame(width: 28, height: 28)
                .contentSurface(inRow: true)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Hadith Actions")
    }

    /// The reader's pill: number, book, tinted when bookmarked, and a tap toggles the bookmark.
    private var pill: some View {
        HStack(spacing: 5) {
            // The book's name on every row, under a book's own header too (Abu, 2026-12-06: "in
            // narrators it has the book name in the section header but not for each hadith so easy
            // to forget"): a long list scrolls its header away, and "26" alone says nothing.
            HadithCitationText(hadith: entry.hadith, book: entry.book,
                               numberFont: .subheadline.monospacedDigit().weight(.semibold),
                               titleFont: .caption.weight(.semibold))
        }
        .foregroundColor(accent)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 8)
        .frame(height: 28)
        .contentSurface(
            useColor: isBookmarked ? 0.3 : nil,
            customTint: isBookmarked ? accent : nil,
            interactive: false,
            inRow: true
        )
        .contentShape(Rectangle())
        .onTapGesture {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { userData.toggleBookmarkOrConfirm(book: entry.book, hadith: entry.hadith) }
        }
        .overlay(alignment: .topTrailing) {
            if isBookmarked {
                Image(systemName: "bookmark.fill")
                    .font(.caption2)
                    .foregroundStyle(accent)
                    .padding(4)
                    .offset(x: 8, y: -6)
            }
        }
    }

    @ViewBuilder
    private var badges: some View {
        if let badge = entry.badge {
            // The match at a glance: a ring filled to the score for similar wording, a seal for the
            // same text, then the words.
            HStack(spacing: 4) {
                if let tier = entry.tier {
                    if tier == .similar, entry.score < 100 {
                        ZStack {
                            Circle()
                                .stroke(accent.opacity(0.25), lineWidth: 2)
                            Circle()
                                .trim(from: 0, to: CGFloat(max(0, min(100, entry.score))) / 100)
                                .stroke(accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                        .frame(width: 11, height: 11)
                        .accessibilityHidden(true)
                    } else {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption2)
                            .accessibilityHidden(true)
                    }
                }

                // No shrink of its own: the two badges are equals, and one shrunk beside the other
                // read as chopped (Abu, 2026-12-10).
                Text(badge)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundColor(accent)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(accent.opacity(0.14)))
        }

        if let secondary = entry.secondaryBadge {
            Text(secondary)
                .font(.caption2.weight(.semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.primary.opacity(0.08)))
                .lineLimit(1)
        }
    }

    private func arabicBlock(_ arabic: String) -> some View {
        let custom = settings.hadithArabicWantsCustomFace
        let size = CGFloat(settings.hadithArabicFontSize) * textScale
        let font: Font = custom ? Font.arabic(settings.nonQuranArabicFontName, size: size) : .system(size: size)
        let lineSpacing: CGFloat = compact ? 3 : 6
        return Group {
            if HadithArabicChunks.needed(arabic) {
                // The longest narrations, in the chosen face: sentence-bounded chunks (`HadithArabicChunks`).
                HadithArabicText(
                    text: arabic,
                    term: term,
                    font: font,
                    lineSpacing: lineSpacing,
                    extraHighlightRanges: entry.sharedRanges
                )
            } else {
                HighlightedSnippet(
                    source: arabic,
                    term: term,
                    font: font,
                    accent: accent,
                    fg: .primary,
                    highlightAllahNames: settings.highlightAllahNamesHadith,
                    extraHighlightRanges: entry.sharedRanges
                )
                .arabicFontDesign(custom: custom)
                .multilineTextAlignment(.trailing)
                .lineSpacing(lineSpacing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // `.trailing` is the RIGHT edge only left to right: the Arabic hugs the right edge in
                // the Arabic interface too.
                .environment(\.layoutDirection, .leftToRight)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func englishBlock(narrator: String, body: String) -> some View {
        let size = CGFloat(settings.hadithEnglishFontSize) * textScale
        if !narrator.isEmpty {
            Text(narrator)
                .font(.system(size: size).italic())
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                // The English reads left to right in the Arabic interface too.
                .leftToRightContent()
        }

        if !body.isEmpty {
            HighlightedSnippet(
                source: body,
                term: term,
                font: .system(size: size),
                accent: accent,
                fg: .primary,
                highlightAllahNames: settings.highlightAllahNamesHadith
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .leftToRightContent()
        }
    }

    /// The reader's menu grammar, for a listed row: reference, bookmark | open in book, chain, copy, share.
    @ViewBuilder
    private var menuItems: some View {
        Text(entry.book.displayReference(entry.hadith.displayNumber))
            .foregroundStyle(.secondary)

        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { userData.toggleBookmarkOrConfirm(book: entry.book, hadith: entry.hadith) }
        } label: {
            Label(isBookmarked ? "Unbookmark Hadith" : "Bookmark Hadith",
                  systemImage: isBookmarked ? "bookmark.fill" : "bookmark")
        }

        Divider()

        if let openInBook {
            Button {
                settings.hapticFeedback()
                openInBook(entry.book.slug, entry.hadith.idInBook)
            } label: {
                // The app's one "open this in its tab" (`OpenInTab`): the narration in its book.
                Label(OpenInTab.hadithTitle, systemImage: OpenInTab.hadithSymbol)
            }
        }

        if hasChain {
            Button {
                settings.hapticFeedback()
                showChainSheet = true
            } label: {
                Label("Chain of Narrators", systemImage: "point.3.connected.trianglepath.dotted")
            }
        }

        // The narration on sunnah.com, as in the reader's menu.
        let sunnahURL = entry.hadith.sunnahComURL(bookSlug: entry.book.slug)
        if let sunnahURL {
            OpenOnSunnahComButton(url: sunnahURL)
        }

        // Where it opens, then the text out: the reader's menu groups.
        if openInBook != nil || hasChain || sunnahURL != nil {
            Divider()
        }

        Button {
            settings.hapticFeedback()
            UIPasteboard.general.string = HadithShareSheet.composedText(book: entry.book, hadith: entry.hadith)
            CopyConfirmation.shared.show()
        } label: {
            Label("Copy Hadith", systemImage: "doc.on.doc")
        }

        Button {
            settings.hapticFeedback()
            showShareSheet = true
        } label: {
            Label("Share Hadith", systemImage: "square.and.arrow.up")
        }
    }
}

// MARK: - A hadith's counts

extension HadithIsnadTreesPack.Summary {
    /// The order of a list sorted by one of the counts: the chains by the pack's own order
    /// (`mostChainsFirst`), the hadiths and the books by their own count, then the chains, then the
    /// other. Nil for a tie, which the list breaks by the shelf's order.
    static func first(_ a: Self?, _ b: Self?, by sort: HadithListModel.Sort) -> Bool? {
        switch sort {
        case .hadiths:
            let left = (a?.narrations ?? 0, a?.chains ?? 0, a?.books ?? 0)
            let right = (b?.narrations ?? 0, b?.chains ?? 0, b?.books ?? 0)
            return left == right ? nil : left > right
        case .books:
            let left = (a?.books ?? 0, a?.chains ?? 0, a?.narrations ?? 0)
            let right = (b?.books ?? 0, b?.chains ?? 0, b?.narrations ?? 0)
            return left == right ? nil : left > right
        default:
            return mostChainsFirst(a, b)
        }
    }
}

/// How widely a hadith is carried, as the pack counted it, under its reference: its chains, the
/// hadiths and the books they are in, and beside them what the scholars of hadith call it by how few
/// carry it at its narrowest point, the count in its medallion. The reading rows and every list of
/// narrations draw it. A door where a tap has somewhere to go (the tree, or the one chain), a plain
/// line elsewhere.
struct HadithReachLine: View {
    /// The row's counts; nil, or no chains, leaves the counts and the name out.
    let reach: HadithIsnadTreesPack.Summary?
    /// Whose words it ends with (`HadithAttributionIndex`); nil leaves the chip out.
    var attribution: HadithAttribution? = nil
    /// What its graders say (Abu, 2026-11-30: "Should we also put grading like if sahih or daif make it
    /// color coded"): one rung in its colour, or the range from the lowest to the highest where they
    /// differ. Nil leaves the chip out (a book that records no grading).
    var verdicts: HadithVerdicts? = nil
    /// A hadith qudsi (`HadithAttributionIndex.isQudsi`): "if a Hadith is Hadith qudsi put that as a label".
    var qudsi: Bool = false
    /// Agreed upon, in al-Bukhari and Muslim both (`HadithAttributionIndex.isAgreedUpon`). Abu, 2026-11-30:
    /// "Yes agreed upon is fire".
    var agreed: Bool = false
    let accent: Color
    /// The chips a size down (22 pt, caption2): a hadith row under the reader's Compact switch.
    var small: Bool = false
    /// Views that open the flow ahead of the chips: a row's citation pill and what stands beside it
    /// (Abu, 2026-11-30: "if we could fit chains and books there could be fire"). The chips then follow
    /// on the citation's line as far as it has room, the chains and books first.
    var leading: [AnyView] = []
    /// Room kept free at the end of the first line, for the row's actions button laid over it.
    var firstLineTrailing: CGFloat = 0
    /// The gap under the first line where `leading` makes it the citation's line.
    var firstLineSpacing: CGFloat? = nil
    /// false in select mode: the chips stand still (the leading views keep their own taps).
    var interactive: Bool = true
    /// Opens the row's tree of narrators, or its one chain, from the explanations; nil leaves that
    /// button out.
    var open: (() -> Void)? = nil

    /// The chips' height and type (`small`).
    private var chipHeight: CGFloat { small ? 22 : 26 }
    private var chipFont: Font { small ? .caption2.weight(.semibold) : .caption.weight(.semibold) }

    /// Which chip's explanation is up (Abu, 2026-11-29: "if u touch it it explains what it means
    /// same as num chains and mutawaatir and stuff"): every chip explains itself, in a card at it.
    @State private var explaining: Term?

    enum Term: String, Identifiable {
        case counts, narrowness, attribution, grade, qudsi, agreed, length
        var id: String { rawValue }
    }

    /// Whether the line has anything to show.
    static func shows(_ reach: HadithIsnadTreesPack.Summary?, _ attribution: HadithAttribution?,
                      verdicts: HadithVerdicts? = nil, qudsi: Bool = false, agreed: Bool = false) -> Bool {
        (reach?.chains ?? 0) > 0 || attribution != nil || verdicts != nil || qudsi || agreed
    }

    /// What the grade chip says: the one rung, or where graders differ the range from the lowest to
    /// the highest ("Da'if to Sahih"). Abu chose the range (2026-11-30, "I guess range is best") over
    /// "Graders differ" and "Lowest: Da'if": it hides no grader's verdict and takes no side.
    static func gradeWords(_ verdicts: HadithVerdicts) -> String {
        if verdicts.agree { return verdicts.lowest.title }
        return String(localized: "\(verdicts.lowest.title) to \(verdicts.highest.title)")
    }

    /// "4 narrators", the narration's own chain at its shortest road.
    static func lengthWords(_ length: Int) -> String {
        length == 1 ? String(localized: "1 narrator") : String(localized: "\(length) narrators")
    }

    /// "43 chains · 52 hadiths · 7 books"; a count of one book is left unsaid, and so are the hadiths
    /// when there are as many as chains. Abu, 2026-11-30: "Is chains the same as Hadiths when mentioning
    /// 5 chains - 5 Hadiths? ... let's only choose one ... unless they do differ then separate them".
    /// They differ on about one row in eight (7,677 of 58,979): where one chain carries more than one
    /// narration (a hadith al-Bukhari gives in two chapters by the same chain, Hammam's forty
    /// narrations by one), or a narration only points at another ("مثله") and counts no chain. The
    /// explanation card says which it is (`HadithTermCard.countsHere`).
    static func words(_ reach: HadithIsnadTreesPack.Summary) -> String {
        // The source language has no plural forms in the catalog: one chain is its own key.
        var parts = [reach.chains == 1 ? String(localized: "1 chain") : String(localized: "\(reach.chains) chains")]
        if reach.narrations > 1, reach.narrations != reach.chains { parts.append(String(localized: "\(reach.narrations) hadiths")) }
        if reach.books > 1 { parts.append(String(localized: "\(reach.books) books")) }
        return parts.joined(separator: JoinSeparator.dot)
    }

    /// The name and what it means: "Ghareeb: One narrator at its narrowest point", in the interface's
    /// punctuation.
    static func named(_ name: HadithNarrowness, _ narrowest: Int) -> String {
        name.title + (AppLanguage.isArabicScript ? "\u{060C} " : ": ") + name.meaning(narrowest)
    }

    /// What VoiceOver reads, and what the hold menus say in two lines.
    static func spoken(_ reach: HadithIsnadTreesPack.Summary?, attribution: HadithAttribution? = nil,
                       verdicts: HadithVerdicts? = nil, qudsi: Bool = false, agreed: Bool = false) -> String {
        var parts: [String] = []
        if let verdicts { parts.append(gradeWords(verdicts)) }
        if agreed { parts.append(String(localized: "Agreed upon")) }
        if qudsi { parts.append(String(localized: "Hadith Qudsi")) }
        if let reach, reach.chains > 0 {
            parts.append(words(reach))
            if let name = reach.narrowness { parts.append(named(name, reach.narrowest)) }
        }
        if let attribution { parts.append(attribution.title) }
        if let reach, reach.length > 0 { parts.append(lengthWords(reach.length)) }
        return parts.joined(separator: JoinSeparator.dot)
    }

    var body: some View {
        let counted = (reach?.chains ?? 0) > 0 ? reach : nil
        // As many rows as the chips need, each chip whole (Abu, 2026-11-30, of the line: "anything else
        // we can put there?"): up to six now, where two arrangements of three used to do.
        // After a row's citation (`leading`) the chains and books come first, so they stand on its
        // line wherever it has room; on a line of its own the grading leads.
        LeadingChipFlow(spacing: 6, firstRowTrailing: firstLineTrailing,
                        firstRowSpacing: leading.isEmpty ? nil : firstLineSpacing, centersRows: !leading.isEmpty) {
            ForEach(leading.indices, id: \.self) { leading[$0] }
            Group {
                if !leading.isEmpty, let counted { countsChip(counted) }
                if let verdicts { gradeChip(verdicts) }
                if agreed { agreedChip }
                if qudsi { qudsiChip }
                if leading.isEmpty, let counted { countsChip(counted) }
                if let name = counted?.narrowness { nameChip(name, counted?.narrowest ?? 0) }
                if let attribution { attributionChip(attribution) }
                if let length = reach?.length, length > 0 { lengthChip(length) }
            }
            .allowsHitTesting(interactive)
        }
        // One card, at the line: the chip that asked fills it (`HadithTermCard`).
        .cardPopover(item: $explaining) { term in
            HadithTermCard(term: term, reach: term == .length ? reach : counted, attribution: attribution,
                           verdicts: verdicts, accent: accent,
                           open: open.map { open in { explaining = nil; open() } })
                .compactPopover()
        }
    }

    private func explain(_ term: Term) -> () -> Void {
        {
            Settings.shared.hapticFeedback()
            explaining = term
        }
    }

    private func countsChip(_ reach: HadithIsnadTreesPack.Summary) -> some View {
        Button(action: explain(.counts)) {
            HStack(spacing: 5) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.caption2.weight(.semibold))
                Text(verbatim: Self.words(reach))
                    .font(chipFont)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundColor(accent)
            .padding(.horizontal, 9)
            .frame(height: chipHeight)
            .background(Capsule().fill(accent.opacity(0.14)))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: Self.words(reach)))
        .accessibilityHint(Text("Explains what the counts mean"))
    }

    /// The name, with the count at the narrowest point in its medallion (the Sciences of Hadith
    /// card's look). The medallion sits in the chip's rounded end, 3 pt in all round, and grows into a
    /// capsule past one digit: a circle drawn around "12" in an 18 pt frame cut into the digits (Abu,
    /// 2026-11-30: "for the numbers like for mutawaatir the padding is off it's too small").
    private func nameChip(_ name: HadithNarrowness, _ narrowest: Int) -> some View {
        Button(action: explain(.narrowness)) {
            HStack(spacing: 5) {
                Text(verbatim: narrowest.formatted())
                    .font(.system(.caption2, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundColor(accent)
                    .padding(.horizontal, 6)
                    .frame(minWidth: chipHeight - 6, minHeight: chipHeight - 6)
                    .background(Capsule().strokeBorder(accent.opacity(0.5), lineWidth: 1.2))
                Text(name.title)
                    .font(chipFont)
                    .foregroundColor(.primary.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(.leading, 3)
            .padding(.trailing, 9)
            .frame(height: chipHeight)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: Self.named(name, narrowest)))
        .accessibilityHint(Text("Explains what it means"))
    }

    /// Marfoo‘, Mawqoof or MaqToo‘, with its Arabic: the speaker the report ends with.
    private func attributionChip(_ kind: HadithAttribution) -> some View {
        Button(action: explain(.attribution)) {
            HStack(spacing: 5) {
                Image(systemName: kind == .marfoo ? "arrow.up.to.line" : "person.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(accent)
                Text(kind.title)
                    .font(chipFont)
                    .foregroundColor(.primary.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .frame(height: chipHeight)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: kind.title + JoinSeparator.dot + kind.reason))
        .accessibilityHint(Text("Explains what it means"))
    }

    /// The grading, in the colour of what it says: one rung in its own tint, or where graders differ
    /// the range, each end in its colour.
    private func gradeChip(_ verdicts: HadithVerdicts) -> some View {
        let lowest = verdicts.lowest, highest = verdicts.highest
        return Button(action: explain(.grade)) {
            HStack(spacing: 5) {
                if verdicts.agree {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.caption2.weight(.semibold))
                    Text(verbatim: lowest.title)
                        .font(chipFont)
                } else {
                    Circle().fill(lowest.color).frame(width: 7, height: 7)
                    (Text(verbatim: lowest.title).foregroundColor(lowest.color)
                     + Text(verbatim: " " + String(localized: "to", comment: "Between two grades: Da'if to Sahih") + " ").foregroundColor(.secondary)
                     + Text(verbatim: highest.title).foregroundColor(highest.color))
                        .font(chipFont)
                    Circle().fill(highest.color).frame(width: 7, height: 7)
                }
            }
            .lineLimit(1)
            .foregroundColor(verdicts.agree ? lowest.color : .primary)
            .padding(.horizontal, 9)
            .frame(height: chipHeight)
            .background(Capsule().fill(verdicts.agree ? lowest.color.opacity(0.14) : Color.primary.opacity(0.07)))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: Self.gradeWords(verdicts)))
        .accessibilityHint(Text("Explains the grading"))
    }

    /// Agreed upon: al-Bukhari and Muslim both narrated it, from the same Companion.
    private var agreedChip: some View {
        Button(action: explain(.agreed)) {
            HStack(spacing: 5) {
                Image(systemName: "books.vertical.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(accent)
                Text("Agreed upon")
                    .font(chipFont)
                    .foregroundColor(.primary.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .frame(height: chipHeight)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Agreed upon"))
        .accessibilityHint(Text("Explains what it means"))
    }

    /// A hadith qudsi: the Prophet ﷺ relating Allah's words.
    private var qudsiChip: some View {
        Button(action: explain(.qudsi)) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(accent)
                Text("Qudsi")
                    .font(chipFont)
                    .foregroundColor(.primary.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .frame(height: chipHeight)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Hadith Qudsi"))
        .accessibilityHint(Text("Explains what it means"))
    }

    /// How many narrators the narration's own chain has (Abu: "how many people in the chain?").
    private func lengthChip(_ length: Int) -> some View {
        Button(action: explain(.length)) {
            HStack(spacing: 5) {
                Image(systemName: "person.3.sequence")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(accent)
                Text(verbatim: Self.lengthWords(length))
                    .font(chipFont)
                    .monospacedDigit()
                    .foregroundColor(.primary.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .frame(height: chipHeight)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
            .contentShape(Capsule())
            .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: Self.lengthWords(length)))
        .accessibilityHint(Text("Explains what it means"))
    }
}

/// What a chip of a hadith's line means, in a card at the chip: the term and its Arabic, what the
/// books of the science mean by it, what this hadith has, and how the app knows. The counts and the
/// name lead to the tree of narrators, where both are seen.
struct HadithTermCard: View {
    let term: HadithReachLine.Term
    let reach: HadithIsnadTreesPack.Summary?
    let attribution: HadithAttribution?
    var verdicts: HadithVerdicts? = nil
    let accent: Color
    let open: (() -> Void)?

    var body: some View {
        // Its own height where the screen has room, and a scroll where it does not: the narrowest
        // point's card, with its diagram, stands taller than the room above a chip low on the screen.
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch term {
            case .counts:
                heading(String(localized: "Chains of Narrators"), arabic: "الأَسَانِيد")
                Text("A chain is the narrators named from the Prophet ﷺ down to one compiler, counted once however many narrations repeat it. The hadiths are the narrations of it on this app's shelf, and the books the collections they are in.")
                    .font(.subheadline)
                if let reach { here(Self.countsHere(reach)) }
                note(String(localized: "Counted from the chains in this app's books, so a scholar's count from every book may be higher."))
            case .narrowness:
                if let reach, let name = reach.narrowness {
                    heading(name.title, arabic: name.arabic)
                    // The answer and its picture first, then what the term means (Abu, 2026-11-30: "I
                    // still don't get what narrower point means does that mean the companion? Explain
                    // what it means simply there and maybe show a diagram").
                    here(Self.narrowestHere(reach, name))
                    if reach.hasEnds {
                        HadithNarrowestDiagram(reach: reach, accent: accent,
                                               companions: reach.raised || attribution == .marfoo)
                    }
                    Text("The narrowest point is the level of its chains with the fewest narrators. It is often the Companions, but it can be lower down.")
                        .font(.subheadline)
                    ladder(HadithNarrowness.allCases.map { ($0.title, $0.step, $0 == name) })
                    if reach.counted > 0 {
                        note(Self.countedNote(reach))
                    }
                    note(name.isAaHaad
                         ? String(localized: "Counted from the chains in this app's books: a count of narrators, not a grade. Every name short of mutawaatir is aaHaad, and most of the Sunnah is aaHaad and Sahih.")
                         : String(localized: "Counted from the chains in this app's books: ten or more at every level, as-Suyuti's measure for mutawaatir. A count of narrators, not a grade."))
                }
            case .grade:
                if let verdicts {
                    if verdicts.agree {
                        heading(verdicts.lowest.title, arabic: verdicts.lowest.arabic, color: verdicts.lowest.color)
                        Text(verbatim: verdicts.lowest.meaning).font(.subheadline)
                    } else {
                        heading(String(localized: "Graders differ"), arabic: "اختَلَفُوا فِيهِ")
                        Text("The scholars who graded it reached different verdicts: from \(verdicts.lowest.title) to \(verdicts.highest.title).")
                            .font(.subheadline)
                    }
                    if verdicts.byBook {
                        here(String(localized: "Its book is one of the two Sahihs: the scholars accept every connected hadith in it as Sahih."))
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Array(verdicts.entries.enumerated()), id: \.offset) { _, entry in
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Circle().fill(entry.tier?.color ?? Color.secondary).frame(width: 7, height: 7)
                                    (Text(verbatim: entry.verdict).fontWeight(.semibold).foregroundColor(entry.tier?.color ?? .secondary)
                                     + Text(verbatim: entry.grader.isEmpty ? "" : "  " + entry.grader).foregroundColor(.secondary))
                                        .font(.subheadline)
                                }
                            }
                        }
                    }
                    gradeLadder(verdicts)
                    note(verdicts.agree
                         ? String(localized: "The verdicts are the graders' own, as sunnah.com records them; the colour is the rung each names.")
                         : String(localized: "Graders weigh a chain differently. The app shows every verdict it has and does not choose between them; the chip runs from the lowest to the highest."))
                }
            case .qudsi:
                heading(String(localized: "Hadith Qudsi"), arabic: "حَدِيث قُدسِي")
                Text("The Prophet ﷺ relating what Allah said, in words that are not the Quran: its meaning is from Allah and, as most scholars hold, its wording from the Prophet ﷺ. It is not recited in the prayer as the Quran is, and like any hadith it is graded by its chain.")
                    .font(.subheadline)
                here(String(localized: "This hadith: the Prophet ﷺ tells what Allah said."))
                note(String(localized: "Marked from its words: \u{201C}from what he relates from his Lord\u{201D}, or \u{201C}Allah said\u{201D} followed by His own words. A qudsi hadith worded otherwise may be left unmarked."))
            case .agreed:
                heading(String(localized: "Agreed Upon"), arabic: "مُتَّفَقٌ عَلَيْهِ")
                Text("A hadith al-Bukhari and Muslim both narrated, from the same Companion. The scholars rank it highest among sahih hadiths: the two books the Ummah holds most authentic after the Quran agree on it.")
                    .font(.subheadline)
                here(String(localized: "This hadith is in Sahih al-Bukhari and Sahih Muslim."))
                note(String(localized: "Taken from the compiler's own word where the book gives it (an-Nawawi, Ibn Hajar, at-Tabrizi); otherwise found by matching the wording and the Companion across the two books. A hadith the two word very differently may be left unmarked."))
            case .length:
                if let reach, reach.length > 0 {
                    heading(String(localized: "Narrators in the Chain"), arabic: "العُلُوّ وَالنُّزُول")
                    Text("How many narrators stand between the compiler and the Prophet ﷺ. Fewer is a high chain (‘aalee): fewer links, fewer chances of error, and the scholars travelled for it. More is a low chain (naazil).")
                        .font(.subheadline)
                    // Raised by its chain, or by its words: a Companion telling what the Prophet ﷺ said or did.
                    let raised = reach.raised || attribution == .marfoo
                    here(raised
                         ? String(localized: "This narration: \(reach.length) between the compiler and the Prophet ﷺ, by its shortest road.")
                         : String(localized: "This narration: \(reach.length) from the compiler up to where its chain stops."))
                    HadithChainLengthDiagram(length: reach.length, raised: raised, accent: accent)
                    note(String(localized: "Al-Bukhari's highest chains have three narrators: his thulaathiyyaat, twenty-two hadiths."))
                }
            case .attribution:
                if let attribution {
                    heading(attribution.title, arabic: attribution.arabic)
                    Text(verbatim: attribution.meaning).font(.subheadline)
                    here(attribution.reason)
                    ladder(HadithAttribution.allCases.map { ($0.title, $0.arabic, $0 == attribution) })
                    note(String(localized: "It names the speaker, not the strength: a marfoo‘ report can be sahih or fabricated, and a mawqoof one can have a flawless chain."))
                    if attribution == .mawqoof {
                        // The app reads the chain and the words; the scholars also read the meaning.
                        note(String(localized: "A Companion telling why an ayah came down, or what was done in the Prophet's time, is marfoo‘ by its meaning for many scholars; the app reads only who is speaking."))
                    }
                }
            }
            if let open, term == .counts || term == .narrowness || term == .length, let reach {
                Button {
                    Settings.shared.hapticFeedback()
                    open()
                } label: {
                    Label(reach.hasTree ? String(localized: "Tree of Narrators") : String(localized: "Chain of Narrators"),
                          systemImage: "arrow.triangle.branch")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .foregroundColor(accent)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(0.14)))
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .popoverCardWidth(320)
    }

    /// "This hadith: 43 chains, over 52 narrations in 7 of this app's books." Where every narration has a
    /// chain of its own the chip gives one number (`HadithReachLine.words`), and this says why.
    static func countsHere(_ reach: HadithIsnadTreesPack.Summary) -> String {
        let chains = reach.chains == 1 ? String(localized: "1 chain") : String(localized: "\(reach.chains) chains")
        if reach.narrations <= 1 { return String(localized: "This hadith: \(chains), in one narration.") }
        if reach.narrations == reach.chains {
            if reach.books <= 1 { return String(localized: "This hadith: \(chains), one for each narration, in one book.") }
            return String(localized: "This hadith: \(chains), one for each narration, in \(reach.books) books.")
        }
        if reach.books <= 1 { return String(localized: "This hadith: \(chains), over \(reach.narrations) narrations in one book.") }
        return String(localized: "This hadith: \(chains), over \(reach.narrations) narrations in \(reach.books) books.")
    }

    private func heading(_ title: String, arabic: String, color: Color? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: title)
                .font(.headline)
                .foregroundColor(color ?? .primary)
            Spacer(minLength: 4)
            // The Arabic beside the transliteration; an Arabic-script interface already writes it.
            if !AppLanguage.isArabicScript {
                Text(verbatim: arabic)
                    .font(.headline)
                    .foregroundColor(color ?? accent)
                    .environment(\.layoutDirection, .rightToLeft)
            }
        }
    }

    /// "One narrator at its narrowest point: al-Bara' ibn Azib." The names are the narrators pack's,
    /// where the pack names who stands there (three or fewer).
    static func narrowestHere(_ reach: HadithIsnadTreesPack.Summary, _ name: HadithNarrowness) -> String {
        let names = reach.narrowestIDs.compactMap { id -> String? in
            guard id > 0, let profile = HadithNarratorStore.shared.profile(id: id) else { return nil }
            let english = profile.english.trimmingCharacters(in: .whitespaces)
            return english.isEmpty || AppLanguage.isArabicScript ? profile.name : english
        }
        let meaning = name.meaning(reach.narrowest)
        guard !names.isEmpty, names.count == reach.narrowestIDs.count else { return meaning + "." }
        return meaning + (AppLanguage.isArabicScript ? "\u{060C} " : ": ")
            + names.joined(separator: AppLanguage.isArabicScript ? "\u{060C} " : ", ") + "."
    }

    /// Which narrations the narrowest point was counted over: this one alone, or those of its wording,
    /// and why the chains count beside it can be more.
    static func countedNote(_ reach: HadithIsnadTreesPack.Summary) -> String {
        let over = reach.counted == 1
            ? String(localized: "Counted over this narration's own chain: the app has no other narration with its wording.")
            : String(localized: "Counted over the \(reach.counted) narrations with this wording.")
        guard reach.chains > reach.counted || reach.narrations > reach.counted else { return over }
        return over + " " + String(localized: "The chains beside it also take in similar wording, such as another Companion's narration of the same meaning: to the scholars of hadith that is a separate hadith (a witness, shaahid), so it is counted apart.")
    }

    /// The four rungs, the ones this hadith's graders name filled in their colours.
    private func gradeLadder(_ verdicts: HadithVerdicts) -> some View {
        let named = Set(verdicts.tiers)
        return rungs(HadithVerdictTier.allCases.count) {
            ForEach(HadithVerdictTier.allCases.reversed()) { tier in
                let current = named.contains(tier)
                VStack(spacing: 1) {
                    Text(verbatim: tier.arabic)
                        .font(.caption2.weight(.bold))
                        .environment(\.layoutDirection, .rightToLeft)
                    Text(verbatim: tier.title)
                        .font(.caption2)
                        .lineLimit(1)
                }
                .foregroundColor(current ? .white : tier.color)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(current ? tier.color : tier.color.opacity(0.12)))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func here(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(accent)
    }

    private func note(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    /// The steps of the division, this hadith's filled: the four names, or the three speakers.
    private func ladder(_ steps: [(title: String, detail: String, current: Bool)]) -> some View {
        rungs(steps.count) {
            ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                VStack(spacing: 1) {
                    Text(verbatim: step.detail)
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                    Text(verbatim: step.title)
                        .font(.caption2)
                        .lineLimit(1)
                }
                .foregroundColor(step.current ? .white : .primary.opacity(0.75))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(step.current ? accent : Color.primary.opacity(0.07)))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Equal rungs in one row, the whole row a size or two smaller where it must and then two to a
    /// row (one for three), never one rung's name shrunk alone (Abu, 2026-12-10: "it's chopped").
    private func rungs<Content: View>(_ count: Int, @ViewBuilder _ content: @escaping () -> Content) -> some View {
        ShrinkTogether {
            SummaryTileGrid(columns: count, spacing: 4) { content() }
        } fallback: {
            SummaryTileGrid(columns: count > 3 ? 2 : 1, spacing: 4) { content() }
        }
    }
}

/// The narrowest point drawn (Abu, 2026-11-30: "maybe show a diagram. Should we show narrowest and widest
/// point too? Like how many companions after the prophet ... and how many of the last guys in the
/// chain"): the Prophet ﷺ at the top, a row of dots for the narrators who head the counted chains, the
/// narrowest level, and a row for those at their feet, the compilers' own teachers. Where the narrowest
/// point is the top or the bottom row itself, that row is the one marked.
struct HadithNarrowestDiagram: View {
    let reach: HadithIsnadTreesPack.Summary
    let accent: Color
    /// The chains reach the Prophet ﷺ (by their chain or their words), so those at their head are
    /// Companions; otherwise they are only the first narrators.
    let companions: Bool

    /// The most dots a row draws; more are written as a number.
    private static let dots = 12

    var body: some View {
        let atTop = reach.narrowest == reach.top
        let atBottom = !atTop && reach.narrowest == reach.bottom
        VStack(spacing: 0) {
            Text("The Prophet ﷺ")
                .font(.caption.weight(.semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(Capsule().fill(accent))
            link
            level(count: reach.top, title: companions
                  ? (reach.top == 1 ? String(localized: "Companion") : String(localized: "Companions"))
                  : (reach.top == 1 ? String(localized: "First narrator") : String(localized: "First narrators")), marked: atTop)
            if !atTop && !atBottom {
                link
                level(count: reach.narrowest, title: String(localized: "Narrowest point"), marked: true, tagged: false)
            }
            link
            level(count: reach.bottom, title: reach.bottom == 1
                  ? String(localized: "Last narrator, the compiler's teacher")
                  : String(localized: "Last narrators, the compilers' teachers"), marked: atBottom)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
        .accessibilityElement(children: .combine)
    }

    private var link: some View {
        Rectangle()
            .fill(accent.opacity(0.4))
            .frame(width: 2, height: 10)
    }

    private func level(count: Int, title: String, marked: Bool, tagged: Bool = true) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 3) {
                ForEach(0..<min(count, Self.dots), id: \.self) { _ in
                    Circle()
                        .fill(marked ? accent : accent.opacity(0.45))
                        .frame(width: 9, height: 9)
                }
                if count > Self.dots {
                    Text(verbatim: "+\(count - Self.dots)")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(accent)
                }
            }
            HStack(spacing: 4) {
                Text(verbatim: count.formatted())
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundColor(marked ? .white : accent)
                    .padding(.horizontal, 6)
                    .frame(minWidth: 20, minHeight: 18)
                    .background(Capsule().fill(marked ? accent : accent.opacity(0.14)))
                Text(verbatim: title)
                    .font(.caption.weight(marked ? .semibold : .regular))
                    .foregroundColor(marked ? .primary : .secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                if marked && tagged {
                    Text("narrowest")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(accent)
                        .textCase(.uppercase)
                }
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
            .strokeBorder(marked ? accent.opacity(0.6) : .clear, lineWidth: 1.5))
    }
}

/// A chain's length drawn: the compiler, a dot for each narrator, and the Prophet ﷺ (or where the
/// chain stops), left to right in reading order.
struct HadithChainLengthDiagram: View {
    let length: Int
    let raised: Bool
    let accent: Color

    var body: some View {
        HStack(spacing: 4) {
            Text("Compiler")
                .font(.caption2.weight(.semibold))
                .foregroundColor(.secondary)
                .lineLimit(1)
            ForEach(0..<min(length, 14), id: \.self) { index in
                Capsule().fill(accent.opacity(0.4)).frame(width: 6, height: 2)
                Circle().fill(accent).frame(width: 9, height: 9)
            }
            Capsule().fill(accent.opacity(0.4)).frame(width: 6, height: 2)
            Text(raised ? String(localized: "The Prophet ﷺ") : String(localized: "Its top"))
                .font(.caption2.weight(.semibold))
                .foregroundColor(raised ? accent : .secondary)
                .lineLimit(1)
        }
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: HadithReachLine.lengthWords(length)))
    }
}

extension View {
    /// A popover that stays a popover on the phone (iOS 16.4), where it would otherwise rise as a
    /// sheet; before 16.4 a sheet at the medium height.
    @ViewBuilder
    func compactPopover() -> some View {
        if #available(iOS 16.4, *) {
            presentationCompactAdaptation(.popover)
        } else {
            presentationDetents([.medium])
        }
    }
}

/// One listed narration opened where its list stands: its chapter, scrolled to it, the reader's own
/// screen. The book is open already (`HadithListEntry.make` opened it).
struct HadithEntryReader: View {
    let entry: HadithListEntry

    var body: some View {
        if let data = HadithStore.shared.cachedBook(entry.book.slug) ?? HadithStore.shared.book(entry.book),
           let chapter = data.chapters.first(where: { $0.id == entry.hadith.chapterId }) {
            HadithChapterView(book: entry.book, bookData: data, chapter: chapter, scrollToHadithId: entry.hadith.idInBook)
        } else {
            EmptyStateView("This hadith could not be opened.", symbol: "book.closed", tint: .orange, size: .page)
        }
    }
}
#endif
