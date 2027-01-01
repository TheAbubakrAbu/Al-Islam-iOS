import SwiftUI

// MARK: - The hadith search filters
//
// The Hadith tab's twin of the Quran search's button row (QuranSearchFilterModel.swift): which
// collections to search, which gradings to keep, how several words combine, which result sections
// show, and whether hadiths list in collection order or by best match. None of it could be typed
// before, so there is no grammar to compile into: the filters travel beside the query.

struct HadithSearchFilters: Equatable {
    /// Where the button row is mounted. Inside one book there are no collections to choose (so no
    /// Books menu and no presets), and a chapter has no chapter titles to match; everything else
    /// (grading, words, order) is the same row on all three screens.
    enum Scope {
        case allBooks, oneBook, oneChapter

        var choosesBooks: Bool { self == .allBooks }
        /// The result sections that exist on the screen, in the row's order.
        var kinds: [Kind] { self == .oneChapter ? [.ai, .hadiths] : Kind.allCases }
    }

    enum Kind: String, CaseIterable, Identifiable, Codable {
        case chapters, ai, hadiths
        var id: String { rawValue }

        var title: String {
            switch self {
            case .chapters: return String(localized: "Chapters")
            case .ai: return String(localized: "AI")
            case .hadiths: return String(localized: "Hadiths")
            }
        }

        var systemImage: String {
            switch self {
            case .chapters: return "list.bullet.indent"
            case .ai: return "sparkles"
            case .hadiths: return "text.quote"
            }
        }

        var detail: String {
            switch self {
            case .chapters: return String(localized: "Chapter titles, in Arabic or English")
            case .ai: return String(localized: "Meaning matches and the Ask AI row")
            case .hadiths: return String(localized: "The narration, its narrator line and its Arabic")
            }
        }

        func detail(in scope: Scope) -> String {
            self == .ai && scope == .oneChapter ? String(localized: "Meaning matches from this chapter") : detail
        }
    }

    /// How each typed word has to sit in the hadith: the Quran search's Match button (Abu, 2026-10-31:
    /// "Hadith search should support some things that Quran search supports like exact match").
    /// The first four are word-edge rules the byte sweep applies to the prebuilt fold
    /// (`HadithMatchRule`); Exact is Whole Word plus a letter-for-letter check on the row's own text
    /// (`LetterMatch`), since the fold has already folded hamza forms, taa marbutah and capitals away.
    enum Match: String, CaseIterable, Identifiable {
        case contains, wholeWord, startsWith, endsWith, exact
        var id: String { rawValue }

        var title: String {
            switch self {
            case .contains: return String(localized: "Contains")
            case .wholeWord: return String(localized: "Whole Word")
            case .startsWith: return String(localized: "Starts With")
            case .endsWith: return String(localized: "Ends With")
            case .exact: return String(localized: "Exact")
            }
        }

        var detail: String {
            switch self {
            case .contains: return String(localized: "Anywhere, even inside a longer word: رب also finds ربهم")
            case .wholeWord: return String(localized: "Whole words only: رب finds the word رب, not ربهم")
            case .startsWith: return String(localized: "A word, or the hadith, begins with it")
            case .endsWith: return String(localized: "A word, or the hadith, ends with it")
            case .exact: return String(localized: "Letter for letter: hamza, taa marbutah and alif maqsurah forms in Arabic, capitals in English")
            }
        }

        /// The rule as the byte sweep reads it. Exact is whole words first; its letters are checked
        /// by the row test, on rows that already carry the words.
        var byteRule: HadithMatchRule {
            switch self {
            case .contains: return .contains
            case .wholeWord, .exact: return .wholeWord
            case .startsWith: return .startsWith
            case .endsWith: return .endsWith
            }
        }
    }

    enum Words: String, CaseIterable, Identifiable {
        case phrase, allWords, anyWord
        var id: String { rawValue }

        var title: String {
            switch self {
            case .phrase: return String(localized: "As a Phrase")
            case .allWords: return String(localized: "All Words")
            case .anyWord: return String(localized: "Any Word")
            }
        }

        var detail: String {
            switch self {
            case .phrase: return String(localized: "The words together, in the order typed")
            case .allWords: return String(localized: "Every word, anywhere in the hadith: \u{201C}anger control\u{201D} finds both apart")
            case .anyWord: return String(localized: "At least one of the words")
            }
        }
    }

    /// A grading class. A hadith belongs to the class of the grade the app goes by (`HadithGrader`), and by
    /// All Graders to every class any of its graders gave it.
    enum Grade: String, CaseIterable, Identifiable {
        case sahih, hasan, daif
        var id: String { rawValue }

        var title: String {
            switch self {
            case .sahih: return String(localized: "Sahih")
            case .hasan: return String(localized: "Hasan")
            case .daif: return String(localized: "Da'if")
            }
        }

        var detail: String {
            switch self {
            case .sahih: return String(localized: "Graded authentic. Everything in Sahih al-Bukhari and Sahih Muslim counts.")
            case .hasan: return String(localized: "Graded good")
            case .daif: return String(localized: "Graded weak, including munkar and fabricated reports")
            }
        }
    }

    enum Sort: String, CaseIterable, Identifiable, Codable {
        case collection, relevance
        var id: String { rawValue }

        var title: String { self == .collection ? String(localized: "Collection Order") : String(localized: "Best Match") }

        var detail: String {
            switch self {
            case .collection: return String(localized: "Every match, book by book, in the order of the shelf")
            case .relevance: return String(localized: "Closest matches first: chapter titles and whole words rank higher, and spelling is forgiven")
            }
        }

        func detail(in scope: Scope) -> String {
            switch (self, scope) {
            case (.collection, .oneBook): return String(localized: "Every match, in the order of the book")
            case (.collection, .oneChapter): return String(localized: "Every match, in the order of the chapter")
            case (.relevance, .oneChapter): return String(localized: "Closest matches first: whole words rank higher, and spelling is forgiven")
            default: return detail
            }
        }
    }

    // Session filters.
    /// Book slugs. Empty = every collection.
    var books: Set<String> = []
    /// Every letter as typed (Abu, 2026-12-20: "if I search up أن I don't want example of ان showing up"),
    /// off by default, on all three searches.
    var exactLetters = false
    /// Empty = any grading, and ungraded hadiths too.
    var grades: Set<Grade> = []
    /// Whose grading `grades` reads: the reader's Hadith Grades choice. Held here, and not read by the row
    /// test, so choosing another grader is a change of the filters and searches again as one.
    var grader: HadithGrader = .current
    /// The names by the narrowest point (ghareeb to mutawaatir) to keep; empty keeps every hadith,
    /// counted or not (Abu, 2026-11-29: "Allow filtering ads sorting and searching of mutawaatir").
    var narrowness: Set<HadithNarrowness> = []
    /// Whose words to keep: marfoo‘, mawqoof, maqToo‘; empty keeps every hadith, placed or not.
    var attribution: Set<HadithAttribution> = []
    var match: Match = .contains
    var words: Words = .phrase
    /// Search In: the chain, the text, or both (`HadithTextPart`, `HadithSearchParts`). It narrows where
    /// the typed words are read; Without still reads the whole hadith.
    var part: HadithTextPart = .whole
    /// Words no result may carry, separated by spaces or commas: the Quran search's Without
    /// (2026-12-13). Read with Contains, as there.
    var excluded: String = ""
    /// The Bookmarks button (the Quran search's, 2026-12-13): the bookmarked hadiths by book, idInBook
    /// in each, and nil while the button is off. A copy, not a switch, so the scans that test rows off
    /// the main actor carry it with them; the tab refreshes it whenever a bookmark changes while it is on.
    var bookmarked: [String: Set<Int>]? = nil

    // Preferences, persisted.
    var hiddenKinds: Set<Kind> = []
    var sort: Sort = .collection

    func shows(_ kind: Kind) -> Bool { !hiddenKinds.contains(kind) }

    /// `shows` for one screen. The hidden kinds are one shared preference, so the all-books search can
    /// have hidden everything a chapter is able to show; a screen left with nothing shows all of it.
    func shows(_ kind: Kind, in scope: Scope) -> Bool {
        scope.kinds.allSatisfy(hiddenKinds.contains) ? scope.kinds.contains(kind) : !hiddenKinds.contains(kind)
    }

    /// One press of a Show button: at least one of the screen's sections always stays on.
    mutating func toggle(_ kind: Kind, in scope: Scope) {
        if scope.kinds.allSatisfy(hiddenKinds.contains) { hiddenKinds.subtract(scope.kinds) }
        if hiddenKinds.contains(kind) {
            hiddenKinds.remove(kind)
        } else if scope.kinds.filter({ !hiddenKinds.contains($0) }).count > 1 {
            hiddenKinds.insert(kind)
        }
    }
    func includes(_ book: HadithCatalogBook) -> Bool {
        (books.isEmpty || books.contains(book.slug)) && (bookmarked.map { $0[book.slug] != nil } ?? true)
    }

    var excludedWords: [String] {
        excluded
            .split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == "\u{060C}" })
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    /// Any filter that belongs to the search in hand (the Reset chip's trigger). Kept, not reset, when
    /// the field empties: the row comes back carrying them the next time the field is focused.
    var hasSessionFilters: Bool {
        exactLetters || !books.isEmpty || !grades.isEmpty || !narrowness.isEmpty || !attribution.isEmpty || match != .contains || words != .phrase
            || part != .whole || !excludedWords.isEmpty || bookmarked != nil
    }

    var activeCount: Int {
        [exactLetters, !books.isEmpty, !grades.isEmpty, !narrowness.isEmpty, !attribution.isEmpty, match != .contains, words != .phrase,
         part != .whole, !excludedWords.isEmpty, bookmarked != nil, !hiddenKinds.isEmpty, sort != .collection]
            .filter { $0 }.count
    }

    /// `activeCount` for one screen: only the controls that screen carries are counted.
    func activeCount(in scope: Scope) -> Int {
        let hidesSomething = scope.kinds.contains { !shows($0, in: scope) }
        return [exactLetters, scope.choosesBooks && !books.isEmpty, !grades.isEmpty, !narrowness.isEmpty, !attribution.isEmpty,
                match != .contains, words != .phrase, part != .whole, !excludedWords.isEmpty, scope.choosesBooks && bookmarked != nil,
                hidesSomething, sort != .collection]
            .filter { $0 }.count
    }

    /// A filter besides the Bookmarks button, which has a way out of its own (`LeaveCollectionChip`).
    var hasOtherSessionFilters: Bool {
        var others = self
        others.bookmarked = nil
        return others.hasSessionFilters
    }

    mutating func resetSession() {
        exactLetters = false
        books = []
        grades = []
        narrowness = []
        attribution = []
        match = .contains
        words = .phrase
        part = .whole
        excluded = ""
        bookmarked = nil
    }

    // MARK: Bookmarks

    /// The bookmarks as the button holds them: idInBook by book.
    static func bookmarkIndex(_ bookmarks: [HadithBookmark]) -> [String: Set<Int>] {
        bookmarks.reduce(into: [:]) { $0[$1.slug, default: []].insert($1.idInBook) }
    }

    /// The row test of the Bookmarks button (off main): the row's idInBook among the book's
    /// bookmarks. Nil while the button is off.
    func bookmarkTest(for book: HadithCatalogBook, data: HadithBookData) -> (@Sendable (Int) -> Bool)? {
        guard let bookmarked else { return nil }
        let ids = bookmarked[book.slug] ?? []
        let pack = data.pack
        return { row in pack.rows.indices.contains(row) && ids.contains(Int(pack.rows[row].idInBook)) }
    }

    /// Of a book's bookmarks, the ones the other filters keep: a grade, the narrowest point, whose words, and
    /// Without, by the same test the hadiths under them pass. Off the main actor: it reads the rows' text blocks.
    func kept(_ ids: Set<Int>, of book: HadithCatalogBook, data: HadithBookData) -> Set<Int> {
        guard let passes = narrowingTest(for: book, data: data) else { return ids }
        return ids.filter { id in data.hadith(numbered: id).map { passes($0.row) } ?? false }
    }

    /// The chapters holding a bookmarked hadith, for the chapter matches under the Bookmarks button
    /// (the Quran search's surah list keeps to the surahs holding one). Nil while the button is off.
    func bookmarkedChapters(for book: HadithCatalogBook, data: HadithBookData) -> Set<Int>? {
        guard let bookmarked else { return nil }
        return Set((bookmarked[book.slug] ?? []).compactMap { data.hadith(numbered: $0)?.chapterId })
    }

    /// The row test of Without (off main): no word to leave out anywhere in the row, Arabic or English.
    /// Nil with nothing to leave out.
    func exclusionTest(for book: HadithCatalogBook, data: HadithBookData) -> (@Sendable (Int) -> Bool)? {
        let words = excludedWords
        guard !words.isEmpty else { return nil }
        // Under Exact Letters, Without أن keeps the hadiths that have only ان.
        if exactLetters, let letters = SearchLetters(words.map { SearchLetters.Term($0) }, any: true) {
            let pack = data.pack
            return { row in
                let strings = pack.strings(row: row)
                return !letters.hold(in: [strings.arabic, strings.narrator, strings.text].joined(separator: " "))
            }
        }
        let queries = words.map { HadithFold.query($0) }
        return { row in !data.matches(row: row, queries: queries, requireAll: false, rule: .contains) }
    }

    // MARK: Book presets

    static var sixBooks: Set<String> {
        Set(HadithCatalogBook.all.filter { $0.group == .six }.map(\.slug))
    }
    static let sahihayn: Set<String> = ["bukhari", "muslim"]

    // MARK: Grades

    /// The classes a row's stored verdicts put it in. Verdicts are sunnah.com's strings ("Sahih",
    /// "Hasan Sahih", "Da'if (Darussalam)"), each read for the one rung it names, as the row colours
    /// it (`HadithVerdictTier`). By one grader (`HadithGrader`) only the verdict the app goes by counts, so
    /// Sahih never brings back a hadith whose row says Da'if; by All Graders none is preferred, and where
    /// they disagree the hadith sits in every class one of them gave it. A fabricated report is in the weak class. The two Sahihs carry
    /// no verdicts by design. Until 2026-11-30 every word counted, so "Hasan because of corroborating
    /// evidence; this is a Da'if isnad" sat among the weak too.
    static func classes(slug: String, grades: [(name: String, grade: String)], grader: HadithGrader = .all) -> Set<Grade> {
        if sahihayn.contains(slug) { return [.sahih] }
        var found: Set<Grade> = []
        for entry in grader.pick(grades).map({ [grades[$0]] }) ?? grades {
            switch HadithVerdictTier.of(entry.grade) {
            case .sahih:
                found.insert(.sahih)
                // At-Tirmidhi's "hasan sahih" is both, as the filter always had it.
                if entry.grade.lowercased().contains("hasan") { found.insert(.hasan) }
            case .hasan: found.insert(.hasan)
            case .daif, .mawdoo: found.insert(.daif)
            case nil: break
            }
        }
        return found
    }

    /// The row test the scans run (off main: it reads the row's text block). Nil with no grade filter.
    func gradeTest(for book: HadithCatalogBook, data: HadithBookData) -> (@Sendable (Int) -> Bool)? {
        guard !grades.isEmpty else { return nil }
        let wanted = grades, grader = grader
        let slug = book.slug
        if Self.sahihayn.contains(slug) {
            let passes = wanted.contains(.sahih)
            // Muslim's Introduction is his own words, not of the hadiths he vouched for: no badge, no grade.
            guard slug == "muslim" else { return { _ in passes } }
            return { row in passes && !HadithGraderTable.muslimIntroduction.contains(row) }
        }
        let pack = data.pack
        return { row in
            !Self.classes(slug: slug, grades: pack.grades(row: row), grader: grader).isDisjoint(with: wanted)
        }
    }

    /// The row test of the narrowest point and the attribution (off main): the pack's counts by the
    /// row's idInBook, a binary search, and two bits by its row. Nil when neither is asked for.
    func reachTest(for book: HadithCatalogBook, data: HadithBookData) -> (@Sendable (Int) -> Bool)? {
        guard !narrowness.isEmpty || !attribution.isEmpty else { return nil }
        let names = narrowness, kinds = attribution, slug = book.slug
        let pack = data.pack
        return { row in
            if !kinds.isEmpty {
                guard let kind = HadithAttributionIndex.shared.attribution(slug: slug, row: row), kinds.contains(kind) else { return false }
            }
            if !names.isEmpty {
                guard pack.rows.indices.contains(row),
                      let name = HadithIsnadTreeStore.shared.reach(slug: slug, idInBook: Int(pack.rows[row].idInBook))?.narrowness,
                      names.contains(name) else { return false }
            }
            return true
        }
    }

    /// Whether a filter narrows rows after they are found: a grading, a name by the narrowest point, an
    /// attribution, the bookmarks, words to leave out. The AI and ranked lanes over-fetch then.
    var narrowsRows: Bool {
        exactLetters || !grades.isEmpty || !narrowness.isEmpty || !attribution.isEmpty || bookmarked != nil || !excludedWords.isEmpty
    }

    /// Whether one of them narrows the Bookmarks button's own list too. Exact Letters is about the words typed,
    /// which that list reads against a note or a reference.
    var narrowsBookmarks: Bool {
        !grades.isEmpty || !narrowness.isEmpty || !attribution.isEmpty || !excludedWords.isEmpty
    }

    /// The letters every result has to carry as typed (`SearchLetters`), nil with the button off, for a
    /// number, and under Exact, which holds the letters already. The words count as `needles` reads them.
    func letters(for query: String) -> SearchLetters? {
        guard exactLetters, match != .exact,
              !query.unicodeScalars.contains(where: { CharacterSet.decimalDigits.contains($0) }) else { return nil }
        let starts = match == .wholeWord || match == .startsWith
        let ends = match == .wholeWord || match == .endsWith
        func term(_ text: String) -> SearchLetters.Term? { .init(text, startsWord: starts, endsWord: ends) }
        if let terms = SearchTags.terms(query) { return SearchLetters(terms.map(term)) }
        guard words != .phrase else { return SearchLetters([term(query)]) }
        let parts = query.split(whereSeparator: { $0.isWhitespace }).map(String.init).filter { $0.count >= 2 }
        return SearchLetters(parts.count > 1 ? parts.map(term) : [term(query)], any: words == .anyWord)
    }

    /// The grading, the narrowest point, the attribution, the bookmarks and Without as one row test
    /// (the AI lanes, which match no words of their own): nil when none is asked for.
    func narrowingTest(for book: HadithCatalogBook, data: HadithBookData) -> (@Sendable (Int) -> Bool)? {
        both(both(gradeTest(for: book, data: data), reachTest(for: book, data: data)),
             both(bookmarkTest(for: book, data: data), exclusionTest(for: book, data: data)))
    }

    /// Two row tests as one: both must pass; either alone stands for itself.
    private func both(_ first: (@Sendable (Int) -> Bool)?, _ second: (@Sendable (Int) -> Bool)?) -> (@Sendable (Int) -> Bool)? {
        guard let first else { return second }
        guard let second else { return first }
        return { first($0) && second($0) }
    }

    // MARK: Words

    /// The query as the byte sweep reads it: one needle for a phrase, one per word otherwise, and
    /// the Match button's word-edge rule for every needle.
    /// Terms between commas ("buraq, aisha", `SearchTags`) are one needle each, every one required,
    /// whatever the words button says: the commas already said how they combine.
    func needles(for query: String) -> (queries: [HadithFold.Query], requireAll: Bool, rule: HadithMatchRule) {
        let rule = match.byteRule
        if let terms = SearchTags.terms(query) { return (terms.map { HadithFold.query($0) }, true, rule) }
        let whole = HadithFold.query(query)
        guard words != .phrase else { return ([whole], true, rule) }
        let parts = query.split(whereSeparator: { $0.isWhitespace }).map(String.init).filter { $0.count >= 2 }
        guard parts.count > 1 else { return ([whole], true, rule) }
        // "bin" between two names is ibn; alone it is the start of "bint" and "binding" as well, so only here.
        return (parts.map { HadithFold.query($0.lowercased() == "bin" ? "ibn" : $0) }, words == .allWords, rule)
    }

    /// The row test the sweeps run on text matches (off main: it reads the row's text block): the
    /// grading, and under Exact the letter-for-letter check of the typed words against the row's own
    /// text. Nil when neither is asked for, so the plain sweep stays the plain sweep.
    func rowTest(for book: HadithCatalogBook, data: HadithBookData, query: String) -> (@Sendable (Int) -> Bool)? {
        let grade = narrowingTest(for: book, data: data)
        let typed = letters(for: query)
        guard match == .exact || typed != nil else { return grade }
        let exact = LetterMatch(query, words: words)
        let letters = RowLetters(isArabic: typed?.isArabic ?? exact.isArabic) { typed?.hold(in: $0) ?? exact.matches($0) }
        let pack = data.pack
        let part = part, slug = book.slug
        return { row in
            guard grade?(row) ?? true else { return false }
            let strings = pack.strings(row: row)
            guard part != .whole else {
                return letters.matches(arabic: strings.arabic, english: [strings.narrator, strings.text])
            }
            // Search In: the letters have to be in the same part the sweep found the words in.
            let cuts = HadithSearchParts.shared
            let rows = pack.rows.count
            if letters.isArabic {
                let range = cuts.arabicDisplayRange(of: part, slug: slug, rows: rows, row: row, arabic: strings.arabic)
                return letters.matches(range.map { (strings.arabic as NSString).substring(with: $0) } ?? strings.arabic)
            }
            let range = cuts.englishDisplayRange(of: part, slug: slug, rows: rows, row: row, text: strings.text,
                                                 hasNarrator: !strings.narrator.isEmpty)
            let text = range.map { (strings.text as NSString).substring(with: $0) } ?? strings.text
            return letters.matches(arabic: "", english: part == .chain ? [strings.narrator, text] : [text])
        }
    }

    /// The letters a row's own text is held to, by whichever of the two asks for them: Exact, or the
    /// Exact Letters button. The script picks the field: an Arabic query is read against the Arabic, a
    /// Latin one against the English lines together (the narrator line is part of the English text, as in
    /// the fold).
    private struct RowLetters: Sendable {
        let isArabic: Bool
        let holds: @Sendable (String) -> Bool

        func matches(arabic: String, english: [String]) -> Bool {
            holds(isArabic ? arabic : english.joined(separator: " "))
        }

        func matches(_ text: String) -> Bool { holds(text) }
    }

    /// The row test the RANKED lane runs on its hits (off main). That lane ranks stems, the other
    /// spelling and corrected words, so under a Match rule each hit is re-tested against the fold
    /// with the rule's word edges, then put through `rowTest`. Nil when nothing narrows the lane.
    func rankedRowTest(for book: HadithCatalogBook, data: HadithBookData, query: String) -> (@Sendable (Int) -> Bool)? {
        let rows = rowTest(for: book, data: data, query: query)
        let needles = needles(for: query)
        let part = part
        // Terms between commas are re-tested as well: the lane reads them as loose words.
        guard needles.rule != .contains || SearchTags.terms(query) != nil else { return rows }
        return { row in
            data.matches(row: row, queries: needles.queries, requireAll: needles.requireAll, rule: needles.rule, part: part)
                && (rows?(row) ?? true)
        }
    }

    /// The Match rule as the highlighter reads it, so the paint follows the rule that chose the rows.
    /// Exact is whole words, letter for letter, so it paints like Whole Word.
    /// Under Exact Letters it lights what was typed and nothing that merely folds to it.
    func highlightWordRule(for query: String) -> SearchWordRule {
        var rule: SearchWordRule
        switch match {
        case .contains: rule = .anywhere
        case .wholeWord, .exact: rule = .wholeWord
        case .startsWith: rule = .startsWith
        case .endsWith: rule = .endsWith
        }
        rule.letters = letters(for: query)
        return rule
    }

    // MARK: Exact

    /// The letter-for-letter half of Exact: the typed words against a row's own text, both with the
    /// marks removed (tashkeel, Quranic signs, punctuation) but every letter kept as written, so أ and
    /// ا, ة and ه, ى and ي, and a capital and its small letter all stay distinct, as whole words in a
    /// row. Runs only on rows the folded sweep already matched, so it is never the hot path.
    struct LetterMatch {
        /// Groups of consecutive words; the words rule decides whether all groups or one must land.
        private let groups: [[String]]
        private let requireAll: Bool
        let isArabic: Bool

        init(_ query: String, words: Words) {
            isArabic = HadithFold.isArabicScript(query)
            let tokens = Self.tokens(query)
            if let terms = SearchTags.terms(query) {
                // Terms between commas: each a run of words, every one required.
                groups = terms.map(Self.tokens).filter { !$0.isEmpty }
                requireAll = true
            } else if words == .phrase || tokens.count < 2 {
                groups = tokens.isEmpty ? [] : [tokens]
                requireAll = true
            } else {
                groups = tokens.map { [$0] }
                requireAll = words == .allWords
            }
        }

        /// The script picks the field: an Arabic query is read against the Arabic, a Latin one against
        /// the English lines together (the narrator line is part of the English text, as in the fold).
        func matches(arabic: String, english: [String]) -> Bool {
            matches(isArabic ? arabic : english.joined(separator: " "))
        }

        func matches(_ text: String) -> Bool {
            guard !groups.isEmpty else { return false }
            let words = Self.tokens(text)
            guard !words.isEmpty else { return false }
            let found: ([String]) -> Bool = { group in
                guard words.count >= group.count else { return false }
                for start in 0...(words.count - group.count)
                where group.indices.allSatisfy({ words[start + $0] == group[$0] }) {
                    return true
                }
                return false
            }
            return requireAll ? groups.allSatisfy(found) : groups.contains(where: found)
        }

        /// Tashkeel, the Quranic annotation signs and the loose marks: the same set the fold strips.
        private static let strippedMarks: Set<UInt32> = {
            var set = Set<UInt32>(0x064B...0x065F)
            set.formUnion(0x06D6...0x06ED)
            set.formUnion([0x0670, 0x0656, 0x0657, 0x0674, 0x0640])
            // The open tanweens as they come back from another app (`QuranSigns`).
            set.formUnion(0x08F0...0x08F2)
            return set
        }()

        private static let dropped: CharacterSet = CharacterSet.punctuationCharacters.union(.symbols)

        /// The text's words with marks and punctuation gone and letters untouched. Composed first, so
        /// a decomposed accent and its precomposed twin read the same.
        static func tokens(_ text: String) -> [String] {
            var kept = String.UnicodeScalarView()
            for scalar in ArabicWriting.dottingYaas(text.precomposedStringWithCanonicalMapping).unicodeScalars {
                if strippedMarks.contains(scalar.value) || dropped.contains(scalar) { continue }
                kept.append(scalar)
            }
            return String(kept).split(whereSeparator: { $0.isWhitespace || $0.isNewline }).map(String.init)
        }
    }

    // MARK: Persistence (preferences only)

    private struct Stored: Codable {
        var hidden: [Kind]
        var sort: Sort
    }

    static let storageKey = "hadithSearchFilterPreferences"

    /// The remembered preferences, re-read: the three search screens each hold their own filters, so
    /// an order chosen inside a book reaches the screen under it when that screen comes back. So does the
    /// grader chosen in Hadith Settings.
    mutating func adoptStoredPreferences() {
        if grader != .current { grader = .current }
        #if DEBUG
        // The launch argument below outranks the stored preferences for the whole run.
        if ProcessInfo.processInfo.arguments.contains("-hadithSearchFilters") { return }
        #endif
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else {
            // Nothing stored: a reset took the preferences away, and the screen holding its copy
            // from before went on showing them, then saved them back at the next button (2026-12-25).
            let fresh = HadithSearchFilters()
            if hiddenKinds != fresh.hiddenKinds { hiddenKinds = fresh.hiddenKinds }
            if sort != fresh.sort { sort = fresh.sort }
            return
        }
        let hidden = Set(stored.hidden)
        if hiddenKinds != hidden { hiddenKinds = hidden }
        if sort != stored.sort { sort = stored.sort }
    }

    static func restored(scope: Scope = .allBooks) -> HadithSearchFilters {
        var filters = HadithSearchFilters()
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let stored = try? JSONDecoder().decode(Stored.self, from: data) {
            filters.hiddenKinds = Set(stored.hidden)
            filters.sort = stored.sort
        }
        #if DEBUG
        // "-hadithSearchFilters books=bukhari+muslim,grade=sahih+hasan,match=wholeWord,words=allWords,
        // sort=relevance,hide=ai,without=camel,in=chain,library=bookmarks": the buttons, pressed headlessly (pair
        // with "-hadithSearch <term>").
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-hadithSearchFilters"), arguments.indices.contains(index + 1) {
            for pair in arguments[index + 1].split(separator: ",") {
                let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
                guard parts.count == 2 else { continue }
                let values = parts[1].split(separator: "+").map(String.init)
                switch parts[0] {
                case "books": filters.books = Set(values)
                case "grade": filters.grades = Set(values.compactMap(Grade.init(rawValue:)))
                case "narrow": filters.narrowness = Set(HadithNarrowness.allCases.filter { values.contains(String(describing: $0)) })
                case "attribution": filters.attribution = Set(HadithAttribution.allCases.filter { values.contains(String(describing: $0)) })
                case "letters": filters.exactLetters = parts[1] == "1"
                case "match": filters.match = Match(rawValue: parts[1]) ?? .contains
                case "words": filters.words = Words(rawValue: parts[1]) ?? .phrase
                case "in": filters.part = HadithTextPart(rawValue: parts[1]) ?? .whole
                case "without": filters.excluded = values.joined(separator: " ")
                // On, and empty: the tab fills in the bookmarks as it does for every change to them.
                case "library" where values.contains("bookmarks"): filters.bookmarked = [:]
                case "sort": filters.sort = Sort(rawValue: parts[1]) ?? .collection
                case "hide": filters.hiddenKinds = Set(values.compactMap(Kind.init(rawValue:)))
                default: break
                }
            }
        }
        #endif
        if !scope.choosesBooks {
            filters.books = []
            filters.bookmarked = nil
        }
        return filters
    }

    func persistPreferences() {
        let stored = Stored(hidden: Array(hiddenKinds).sorted { $0.rawValue < $1.rawValue }, sort: sort)
        if let data = try? JSONEncoder().encode(stored) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}

// MARK: - The filter bar

struct HadithSearchFilterBar: View {
    @Environment(\.appearance) private var appearance
    /// Shared with the Quran search's row (`SearchFilterBar`): off, the common buttons only.
    @AppStorage(SearchFilterBar.everyButtonKey) private var showsEveryButton = false
    @Binding var filters: HadithSearchFilters
    /// Which screen the row rides on: a book or a chapter drops the collection buttons.
    var scope: HadithSearchFilters.Scope = .allBooks
    let onOpenSheet: () -> Void

    var body: some View {
        let activeCount = filters.activeCount(in: scope)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Where you are and the way out of it, first, as in the Quran search's row.
                if scope.choosesBooks, filters.bookmarked != nil {
                    LeaveCollectionChip(title: String(localized: "Bookmarks"), systemImage: "bookmark.fill") { filters.bookmarked = nil }
                }

                Button {
                    Settings.shared.hapticFeedback()
                    onOpenSheet()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "slider.horizontal.3")
                        if activeCount > 0 {
                            Text("\(activeCount)").monospacedDigit()
                        }
                    }
                    .modifier(ChipStyle(isOn: activeCount > 0))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("All search filters")

                // First, and always in the row, as on the Quran and Islam searches.
                chipButton(SearchLetters.title, systemImage: "equal", isOn: filters.exactLetters) {
                    filters.exactLetters.toggle()
                }
                .accessibilityHint(SearchLetters.detail)

                if filters.hasOtherSessionFilters {
                    chipButton(String(localized: "Reset"), systemImage: "xmark", isOn: false) { filters.resetSession() }
                }

                // Where the words are read, the chain or the text (Abu, 2026-12-14: "allow me to search
                // by just chain or by text"), first on the short row too: it answers "who narrated it"
                // and "what was said" apart, and the row must not have to be scrolled to find it.
                divider
                partMenu

                // The Quran search's order (2026-12-13): the full row leads with the words, Match,
                // Words and Without; then the reader's own collection, the books, and the rest.
                if showsEveryButton {
                    matchMenu
                    wordsMenu
                    withoutChip
                }

                if scope.choosesBooks {
                    // "Search my bookmarks" first, as the Quran's row leads with the reader's collections.
                    divider
                    if filters.bookmarked == nil {
                        bookmarksChip
                        divider
                    }
                    booksMenu
                    // The short row keeps the one preset most readers want; the other shows once it is on.
                    if showsEveryButton || filters.books == HadithSearchFilters.sixBooks {
                        chipButton(String(localized: "The Six Books"), systemImage: nil, isOn: filters.books == HadithSearchFilters.sixBooks) {
                            filters.books = filters.books == HadithSearchFilters.sixBooks ? [] : HadithSearchFilters.sixBooks
                        }
                    }
                    chipButton(String(localized: "Bukhari & Muslim"), systemImage: nil, isOn: filters.books == HadithSearchFilters.sahihayn) {
                        filters.books = filters.books == HadithSearchFilters.sahihayn ? [] : HadithSearchFilters.sahihayn
                    }
                }

                divider
                ForEach(HadithSearchFilters.Grade.allCases) { grade in
                    chipButton(grade.title, systemImage: nil, isOn: filters.grades.contains(grade)) {
                        if filters.grades.contains(grade) { filters.grades.remove(grade) } else { filters.grades.insert(grade) }
                    }
                }

                // How widely each is carried and whose words it ends with (Abu, 2026-11-29: "Allow
                // filtering ... of mutawaatir and whatnot"), beside the gradings they sit with.
                divider
                narrownessMenu
                attributionMenu

                // The order is chosen beside the results' count since 2026-11-29 (`ResultsSortMenu`),
                // and in the sheet: not here.
                if showsEveryButton {
                    divider
                    ForEach(scope.kinds) { kind in
                        chipButton(kind.title, systemImage: kind.systemImage, isOn: filters.shows(kind, in: scope)) {
                            filters.toggle(kind, in: scope)
                        }
                    }
                } else if filters.match != .contains || filters.words != .phrase || !filters.excludedWords.isEmpty {
                    // The Match, Words and Without rules only once set.
                    divider
                    if filters.match != .contains { matchMenu }
                    if filters.words != .phrase { wordsMenu }
                    if !filters.excludedWords.isEmpty { withoutChip }
                }

                divider
                chipButton(showsEveryButton ? String(localized: "Fewer") : String(localized: "More"),
                           systemImage: showsEveryButton ? "chevron.backward" : "ellipsis", isOn: false) {
                    showsEveryButton.toggle()
                }
                .accessibilityHint(showsEveryButton ? "Shows only the common filters" : "Shows every filter as a button")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        // The keyboard first: a menu here updated over a live keyboard aborted (`endsEditingOnTouch`).
        .endsEditingOnTouch()
    }

    private var divider: some View {
        Capsule().fill(Color.secondary.opacity(0.3)).frame(width: 1, height: 18)
    }

    /// The Quran row's Bookmarks: the search held to the bookmarked hadiths, every one of them with
    /// nothing typed.
    private var bookmarksChip: some View {
        chipButton(String(localized: "Bookmarks"), systemImage: "bookmark.fill", isOn: false) {
            filters.bookmarked = HadithSearchFilters.bookmarkIndex(HadithUserData.shared.bookmarks)
        }
    }

    /// The Quran row's Without: the words to leave out are typed in the sheet.
    private var withoutChip: some View {
        chipButton(filters.excludedWords.isEmpty ? String(localized: "Without")
                                                 : String(localized: "Without: \(filters.excludedWords.joined(separator: ", "))"),
                   systemImage: "minus.circle", isOn: !filters.excludedWords.isEmpty, action: onOpenSheet)
    }

    private var partMenu: some View {
        Menu {
            MenuChoiceRows(String(localized: "Search In"), choices: HadithTextPart.allCases.map {
                MenuChoice($0, $0.menuTitle, systemImage: $0.systemImage)
            }, selection: filters.part) { filters.part = $0 }
        } label: {
            chipLabel(filters.part.title, systemImage: filters.part.systemImage, isOn: filters.part != .whole, isMenu: true)
        }
        .accessibilityLabel("Search In")
        .accessibilityValue(filters.part.title)
    }

    private var matchMenu: some View {
        Menu {
            Picker("Match", selection: $filters.match) {
                ForEach(HadithSearchFilters.Match.allCases) { Text($0.title).tag($0) }
            }
        } label: {
            chipLabel(filters.match == .contains ? String(localized: "Match") : filters.match.title,
                      systemImage: "character.cursor.ibeam", isOn: filters.match != .contains, isMenu: true)
        }
    }

    private var wordsMenu: some View {
        Menu {
            Picker("Several Words", selection: $filters.words) {
                ForEach(HadithSearchFilters.Words.allCases) { Text($0.title).tag($0) }
            }
        } label: {
            chipLabel(filters.words == .phrase ? String(localized: "Several Words") : filters.words.title,
                      systemImage: "text.word.spacing", isOn: filters.words != .phrase, isMenu: true)
        }
    }

    private var narrownessMenu: some View {
        Menu {
            Section("Narrowest Point") {
                ForEach(HadithNarrowness.allCases.reversed()) { name in
                    Toggle(isOn: Binding(
                        get: { filters.narrowness.contains(name) },
                        set: { isOn in
                            if isOn { filters.narrowness.insert(name) } else { filters.narrowness.remove(name) }
                        }
                    )) {
                        Text(name.title)
                        Text(name.definition)
                    }
                    .toggleStyle(.automatic)
                }
            }
        } label: {
            chipLabel(Self.title(filters.narrowness.sorted { $0.rawValue > $1.rawValue }.map(\.title),
                                 none: String(localized: "Narrowest Point")),
                      systemImage: "arrow.triangle.branch", isOn: !filters.narrowness.isEmpty, isMenu: true)
        }
        .modifier(KeepMenuOpen())
    }

    private var attributionMenu: some View {
        Menu {
            Section("Attribution") {
                ForEach(HadithAttribution.allCases) { kind in
                    Toggle(isOn: Binding(
                        get: { filters.attribution.contains(kind) },
                        set: { isOn in
                            if isOn { filters.attribution.insert(kind) } else { filters.attribution.remove(kind) }
                        }
                    )) {
                        Text(kind.title)
                        Text(kind.meaning)
                    }
                    .toggleStyle(.automatic)
                }
            }
        } label: {
            chipLabel(Self.title(filters.attribution.sorted { $0.rawValue < $1.rawValue }.map(\.title),
                                 none: String(localized: "Attribution")),
                      systemImage: "person.line.dotted.person", isOn: !filters.attribution.isEmpty, isMenu: true)
        }
        .modifier(KeepMenuOpen())
    }

    /// A menu chip's title: what it holds when it holds one or two, else how many.
    private static func title(_ picked: [String], none: String) -> String {
        switch picked.count {
        case 0: return none
        case 1, 2: return picked.joined(separator: AppLanguage.isArabicScript ? "\u{060C} " : ", ")
        default: return String(localized: "\(picked.count) Chosen")
        }
    }

    private var booksTitle: String {
        switch filters.books.count {
        case 0: return String(localized: "Books")
        case 1: return HadithCatalogBook.bySlug[filters.books.first ?? ""]?.displayTitle ?? String(localized: "1 Book")
        default: return String(localized: "\(filters.books.count) Books")
        }
    }

    private var booksMenu: some View {
        Menu {
            if !filters.books.isEmpty {
                Button("Every Collection") { filters.books = [] }
            }
            // One submenu per group of the Hadith tab (the Six Books, the early collections, the
            // forties, the rest), not seventeen rows in one (Abu, 2026-10-21: menus "not too long"). A
            // submenu's label counts what it holds, so a filter set inside it still shows from outside.
            ForEach(HadithCatalogBook.Group.allCases, id: \.self) { group in
                let books = HadithCatalogBook.all.filter { $0.group == group }
                if !books.isEmpty {
                    let picked = books.filter { filters.books.contains($0.slug) }.count
                    Menu {
                        ForEach(books, id: \.slug) { book in
                            Toggle(book.displayTitle, isOn: Binding(
                                get: { filters.books.contains(book.slug) },
                                set: { isOn in
                                    if isOn { filters.books.insert(book.slug) } else { filters.books.remove(book.slug) }
                                }
                            ))
                            // The root PaddedSwitchToggleStyle draws double-height menu rows on iOS 26.
                            .toggleStyle(.automatic)
                        }
                    } label: {
                        let title = group.rawValue.localizedDisplay.localizedCapitalized
                        Label(picked > 0 ? "\(title) (\(String(picked).localizedDigits))" : title,
                              systemImage: picked > 0 ? "checkmark" : group.systemImage)
                    }
                }
            }
        } label: {
            chipLabel(booksTitle, systemImage: "books.vertical", isOn: !filters.books.isEmpty, isMenu: true)
        }
        .modifier(KeepMenuOpen())
    }

    private func chipButton(_ title: String, systemImage: String?, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            chipLabel(title, systemImage: systemImage, isOn: isOn, isMenu: false)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func chipLabel(_ title: String, systemImage: String?, isOn: Bool, isMenu: Bool) -> some View {
        HStack(spacing: 5) {
            if let systemImage { Image(systemName: systemImage) }
            Text(title).lineLimit(1)
            if isMenu {
                Image(systemName: "chevron.down").font(.caption2.weight(.bold)).opacity(0.7)
            }
        }
        .modifier(ChipStyle(isOn: isOn))
    }

    private struct ChipStyle: ViewModifier {
        @Environment(\.appearance) private var appearance
        let isOn: Bool

        func body(content: Content) -> some View {
            content
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .foregroundStyle(isOn ? Color.white : appearance.accent)
                .background(isOn ? Capsule().fill(appearance.accent) : nil)
                .conditionalGlassEffect(useColor: isOn ? nil : 0.25, themeTint: false)
                .contentShape(Capsule())
        }
    }

    private struct KeepMenuOpen: ViewModifier {
        func body(content: Content) -> some View {
            if #available(iOS 16.4, *) {
                content.menuActionDismissBehavior(.disabled)
            } else {
                content
            }
        }
    }
}

// MARK: - The filter sheet

/// The Hadith search's settings, in the grammar every search's settings share (the kit in
/// QuranSearchFilters.swift, Design Grammar section 14; Abu, 2026-12-20: "change search settings all
/// over ... make things easy to understand"). It was one page of fourteen sections; now the first
/// page is a dozen rows in four cards, each saying where it stands: the WORDS, WHERE TO LOOK, WHICH
/// HADITHS, and the RESULTS. The lists (the books, the gradings and their long notes, the result
/// sections) are one door down, where each choice keeps its line of explanation. Nothing was removed.
struct HadithSearchFilterSheet: View {
    @Environment(\.appearance) private var appearance
    @Binding var filters: HadithSearchFilters
    /// Which screen opened the sheet: a book or a chapter has no WHERE TO LOOK card.
    var scope: HadithSearchFilters.Scope = .allBooks

    private let tint = SettingsTint.hadith

    var body: some View {
        SheetNavigationContainer {
            SearchSettingsPage(String(localized: "Search Filters")) {
                wordsSection
                if scope.choosesBooks { whereSection }
                whichSection
                resultsSection
                MoreOptionsSection(caption: String(localized: "Which results open first, the row of buttons"), tint: tint) {
                    HadithSearchMoreOptionsPage()
                }
                SearchSettingsReset(title: String(localized: "Reset All Filters"), isEnabled: filters.activeCount(in: scope) > 0) {
                    filters = HadithSearchFilters()
                }
            }
            .sheetDismissToolbar()
        }
        .tint(appearance.accent)
    }

    private var wordsSection: some View {
        Section {
            SearchSettingsMenuRow(String(localized: "Match"), systemImage: "character.cursor.ibeam", tint: tint,
                            value: filters.match.title,
                            selection: $filters.match) {
                ForEach(HadithSearchFilters.Match.allCases) { Text($0.title).tag($0) }
            }
            SearchSettingsLettersRow(isOn: $filters.exactLetters, tint: tint)
            SearchSettingsMenuRow(String(localized: "Several Words"), systemImage: "text.word.spacing", tint: tint,
                            value: filters.words.title,
                            selection: $filters.words) {
                ForEach(HadithSearchFilters.Words.allCases) { Text($0.title).tag($0) }
            }
            SearchSettingsWithoutRow(text: $filters.excluded, tint: tint)
            SearchSettingsMenuRow(String(localized: "Search In"), systemImage: "link", tint: tint, value: filters.part.title,
                            selection: $filters.part) {
                ForEach(HadithTextPart.allCases) { Text($0.title).tag($0) }
            }
        } header: {
            Text("WORDS")
        } footer: {
            // The chain's caveat only once a search is held to the chain or the text.
            SearchSettingsWordsFooter(match: filters.match.detail,
                                      more: filters.part == .whole ? [] : [String(localized: "A chain the app could not tell from its text is searched as text.")])
        }
    }

    private var whereSection: some View {
        Section {
            SettingsToggle(String(localized: "Bookmarks"), systemImage: "bookmark.fill", chipTint: tint, isOn: Binding(
                get: { filters.bookmarked != nil },
                set: { isOn in
                    filters.bookmarked = isOn ? HadithSearchFilters.bookmarkIndex(HadithUserData.shared.bookmarks) : nil
                }
            ))
            SearchSettingsDoor(title: String(localized: "Books"), systemImage: "books.vertical.fill", tint: tint, value: booksValue) {
                HadithSearchBooksPage(filters: $filters)
            }
        } header: {
            Text("WHERE TO LOOK")
        } footer: {
            Text("Bookmarks keeps a search to your own. With nothing typed, it lists every one of them.")
        }
    }

    /// The two shelves by their names, one book by its title, more as a count.
    private var booksValue: String {
        if filters.books.isEmpty { return SearchSettingsValue.all }
        if filters.books == HadithSearchFilters.sixBooks { return String(localized: "The Six Books") }
        if filters.books == HadithSearchFilters.sahihayn { return String(localized: "Bukhari & Muslim") }
        if filters.books.count == 1, let title = HadithCatalogBook.bySlug[filters.books.first ?? ""]?.displayTitle { return title }
        return String(localized: "\(filters.books.count) Books")
    }

    private var whichSection: some View {
        Section {
            SearchSettingsDoor(title: String(localized: "Grading"), systemImage: "checkmark.seal.fill", tint: tint,
                               value: SearchSettingsValue.picked(HadithSearchFilters.Grade.allCases.filter(filters.grades.contains).map(\.title))) {
                HadithSearchGradingPage(filters: $filters, scope: scope)
            }
            SearchSettingsDoor(title: String(localized: "Narrowest Point"), systemImage: "arrow.triangle.branch", tint: tint,
                               value: SearchSettingsValue.picked(filters.narrowness.sorted { $0.rawValue > $1.rawValue }.map(\.title))) {
                HadithSearchNarrownessPage(filters: $filters)
            }
            SearchSettingsDoor(title: String(localized: "Attribution"), systemImage: "person.line.dotted.person.fill", tint: tint,
                               value: SearchSettingsValue.picked(filters.attribution.sorted { $0.rawValue < $1.rawValue }.map(\.title))) {
                HadithSearchAttributionPage(filters: $filters)
            }
        } header: {
            Text("WHICH HADITHS")
        }
    }

    private var resultsSection: some View {
        Section {
            SearchSettingsMenuRow(String(localized: "Order"), systemImage: "arrow.up.arrow.down", tint: tint,
                            value: filters.sort.title,
                            selection: $filters.sort) {
                ForEach(HadithSearchFilters.Sort.allCases) { Text($0.title).tag($0) }
            }
            SearchSettingsDoor(title: String(localized: "Show"), systemImage: "eye.fill", tint: tint,
                               value: SearchSettingsValue.shown(scope.kinds.filter { filters.shows($0, in: scope) }.count,
                                                                of: scope.kinds.count)) {
                HadithSearchShowPage(filters: $filters, scope: scope)
            }
        } header: {
            Text("RESULTS")
        } footer: {
            Text("Remembered between searches.")
        }
    }
}

/// Behind Books: the two shelves most searches want, then every book.
private struct HadithSearchBooksPage: View {
    @Binding var filters: HadithSearchFilters

    var body: some View {
        SearchSettingsPage(String(localized: "Books")) {
            Section {
                SearchSettingsOption(title: String(localized: "Every Collection"), detail: String(localized: "All \(HadithCatalogBook.all.count) books on the shelf"),
                                     isOn: filters.books.isEmpty) { filters.books = [] }
                SearchSettingsOption(title: String(localized: "The Six Books"), detail: String(localized: "Bukhari, Muslim, Abu Dawud, at-Tirmidhi, an-Nasa'i, Ibn Majah"),
                                     isOn: filters.books == HadithSearchFilters.sixBooks) { filters.books = HadithSearchFilters.sixBooks }
                SearchSettingsOption(title: String(localized: "Bukhari & Muslim"), detail: String(localized: "The two Sahihs only"),
                                     isOn: filters.books == HadithSearchFilters.sahihayn) { filters.books = HadithSearchFilters.sahihayn }
            } footer: {
                Text("Chapters, hadiths and AI matches all come from the chosen books only.")
            }

            Section {
                ForEach(HadithCatalogBook.all, id: \.slug) { book in
                    SearchSettingsOption(title: book.displayTitle, detail: book.displayAuthor, isOn: filters.books.contains(book.slug)) {
                        if filters.books.contains(book.slug) { filters.books.remove(book.slug) } else { filters.books.insert(book.slug) }
                    }
                }
            }
        }
    }
}

/// Behind Grading: the three classes, and whose gradings they are.
private struct HadithSearchGradingPage: View {
    @Binding var filters: HadithSearchFilters
    let scope: HadithSearchFilters.Scope

    var body: some View {
        SearchSettingsPage(String(localized: "Grading")) {
            Section {
                ForEach(HadithSearchFilters.Grade.allCases) { grade in
                    SearchSettingsOption(title: grade.title, detail: grade.detail, isOn: filters.grades.contains(grade)) {
                        if filters.grades.contains(grade) { filters.grades.remove(grade) } else { filters.grades.insert(grade) }
                    }
                }
            } footer: {
                Text(footer)
            }
        }
    }

    /// Whose gradings the choices read, and what a grading leaves out.
    private var footer: String {
        let whose = filters.grader == .all
            ? String(localized: "Pick any number. The gradings are the named scholars' own, as the collections record them; where they differ, a hadith counts under each. With a grading chosen, hadiths that carry no grading are left out. ")
            : String(localized: "Pick any number. The grading is \(filters.grader.title)'s, as chosen in Hadith Settings, and the next grader's where there is none. With a grading chosen, hadiths that carry no grading are left out. ")
        let numbers = scope.choosesBooks
            ? String(localized: "A reference such as \u{201C}tirmidhi 2516\u{201D} always answers, whatever is chosen here.")
            : String(localized: "A hadith looked up by its number always answers, whatever is chosen here.")
        return (whose + numbers).localizedDigits
    }
}

/// Behind Narrowest Point: how widely a hadith is carried.
private struct HadithSearchNarrownessPage: View {
    @Binding var filters: HadithSearchFilters

    var body: some View {
        SearchSettingsPage(String(localized: "Narrowest Point")) {
            Section {
                ForEach(HadithNarrowness.allCases.reversed()) { name in
                    SearchSettingsOption(title: name.title, detail: name.definition, isOn: filters.narrowness.contains(name)) {
                        if filters.narrowness.contains(name) { filters.narrowness.remove(name) } else { filters.narrowness.insert(name) }
                    }
                }
            } footer: {
                Text("Pick any number. Each hadith is named by the fewest narrators every chain of it passes through, counted from the chains in this app's books: a count of narrators, not a grade. Mutawaatir from ten at every level, as-Suyuti's measure. With a name chosen, hadiths the app could not count are left out.")
            }
        }
    }
}

/// Behind Attribution: whose words a report ends with.
private struct HadithSearchAttributionPage: View {
    @Binding var filters: HadithSearchFilters

    var body: some View {
        SearchSettingsPage(String(localized: "Attribution")) {
            Section {
                ForEach(HadithAttribution.allCases) { kind in
                    SearchSettingsOption(title: kind.title, detail: kind.meaning, isOn: filters.attribution.contains(kind)) {
                        if filters.attribution.contains(kind) { filters.attribution.remove(kind) } else { filters.attribution.insert(kind) }
                    }
                }
            } footer: {
                Text("Whose words a report ends with: the Prophet ﷺ, a Companion, or a Successor or someone later. Read by the app from each chain and its words, and left unsaid where the two do not agree; with one chosen, those hadiths are left out.")
            }
        }
    }
}

/// Behind Show: which kinds of result a search lists on this screen.
private struct HadithSearchShowPage: View {
    @Binding var filters: HadithSearchFilters
    let scope: HadithSearchFilters.Scope

    var body: some View {
        SearchSettingsPage(String(localized: "Show")) {
            Section {
                ForEach(scope.kinds) { kind in
                    SearchSettingsOption(title: kind.title, detail: kind.detail(in: scope), isOn: filters.shows(kind, in: scope)) {
                        filters.toggle(kind, in: scope)
                    }
                }
            } footer: {
                Text("Which kinds of result a search lists. Remembered between searches.")
            }
        }
    }
}

/// Behind More Options: which list a search opens on, and how much of the row of buttons over the
/// results shows. Both are the Quran search's too.
private struct HadithSearchMoreOptionsPage: View {
    var body: some View {
        SearchSettingsPage(String(localized: "More Options")) {
            SearchSettingsOpenOnSection(
                keywordDetail: String(localized: "The hadiths carrying your words, closest match first"),
                aiDetail: String(localized: "The hadiths closest in meaning, found on this device"),
                footer: String(localized: "When both answer a search, one switch chooses between them. This is the side it starts on. For the Quran search too."))

            SearchSettingsButtonRowSection(
                footer: String(localized: "Off, the row keeps to the chain or the text, your bookmarks, the books, the gradings, the narrowest point and the attribution, plus any filter set here. The More button in the row does the same. For the Quran search too."))
        }
    }
}
