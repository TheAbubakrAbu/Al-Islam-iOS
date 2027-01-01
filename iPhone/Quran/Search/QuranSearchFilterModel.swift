import SwiftUI

// MARK: - The Quran search filters
//
// Everything the Quran tab's search can be told WITHOUT typing syntax (Abu, 2026-09-21: "make them not
// just available via text but also have a row of buttons at the top allowing me to select many").
//
// Two kinds of filter live here:
//
//  1. SHAPING filters compile into the operator grammar the scans read (`QuranBooleanQuery`): Whole
//     Word becomes `=word`, All Words joins with `&`, Without adds `!word`, Go To prepends `page ` /
//     `juz ` / ... That grammar is INTERNAL now (Abu, 2026-09-21: "get rid of the tiny shortcuts
//     through text like ^ = and make it only in the row button"): `compile` strips those symbols
//     from whatever was typed, so the buttons are the only way to ask for them.
//  2. SCOPING filters have no typed twin and travel beside the query as a `QuranSearchScope`:
//     search within chosen surahs or juz, Makkan / Madinan, translation-only or transliteration-only,
//     which result sections show, and mushaf order versus best match.
//
// This file is the MODEL and compiles wherever `QuranData` does (its scan takes a `QuranSearchScope`);
// the bar and the sheet are in QuranSearchFilters.swift, app only.

/// How much of the filter row a search screen shows (Abu, 2026-10-02: search should be "simple and
/// not overwhelming, unless one wants it to be that way"). Off, the default, the row over the results
/// keeps to the few buttons most readers reach for, plus any filter that is set; on, every filter is
/// a button, as the row was before. One preference for the Quran and the Hadith searches; the All
/// Filters sheet always holds everything either way.
enum SearchFilterBar {
    static let everyButtonKey = "searchFilterBarEveryButton"

    /// Which list a search opens on when BOTH the words and the AI (meaning) lane answered. The
    /// words lead by default: they are what was typed, ranked best match first, and the AI's
    /// matches are related by meaning, one tap away (Tilawa's order, where a meaning match joins
    /// the list and never leads it). On, the AI list leads, as it did before 2026-10-02.
    static let aiFirstKey = "searchOpensOnAIResults"

    static var opensOnKeywordResults: Bool {
        !UserDefaults.standard.bool(forKey: aiFirstKey)
    }
}

struct QuranSearchFilters: Equatable {
    /// The result sections, each of which can be switched off.
    enum Kind: String, CaseIterable, Identifiable, Codable {
        case surahs, jumps, topics, ai, ayahs
        var id: String { rawValue }

        var title: String {
            switch self {
            case .surahs: return String(localized: "Surahs")
            case .jumps: return String(localized: "Page & Juz")
            case .topics: return String(localized: "Roots & Topics")
            case .ai: return String(localized: "AI")
            case .ayahs: return String(localized: "Ayahs")
            }
        }

        var systemImage: String {
            switch self {
            case .surahs: return "list.bullet"
            case .jumps: return NewerSymbol.named("book.pages")
            case .topics: return "leaf"
            case .ai: return "sparkles"
            case .ayahs: return "text.quote"
            }
        }

        var detail: String {
            switch self {
            case .surahs: return String(localized: "Surah names, numbers, and size filters")
            case .jumps: return String(localized: "Page, juz, hizb, ruku and manzil jumps")
            case .topics: return String(localized: "Arabic roots, dictionary forms, topics and passages")
            case .ai: return String(localized: "Meaning matches and the Ask AI row")
            case .ayahs: return String(localized: "Ayah text in Arabic, English and transliteration")
            }
        }
    }

    /// How each typed word has to sit in the ayah: by its letters (the first five), or by its root.
    enum Match: String, CaseIterable, Identifiable {
        case contains, wholeWord, startsWith, endsWith, exact
        /// Every word of the typed word's root, whatever its letters (Abu, 2026-12-20: "allow me to
        /// only search just for what I searched or all roots"). Arabic words only (`Compiled.root`);
        /// Latin text reads it as Contains. Chosen with the Word | Root switch (`byRoot`), in the
        /// whole-Quran search, the search inside a surah and page mode's find alike.
        case root
        var id: String { rawValue }

        /// The rules of a search by the WORD, which is what the Match menu lists: Root is the other
        /// side of the Word | Root switch, never a sixth row of this menu (2026-12-21).
        static let wordCases: [Match] = allCases.filter { $0 != .root }

        var title: String {
            switch self {
            case .contains: return String(localized: "Contains")
            case .wholeWord: return String(localized: "Whole Word")
            case .startsWith: return String(localized: "Starts With")
            case .endsWith: return String(localized: "Ends With")
            case .exact: return String(localized: "Exact")
            case .root: return String(localized: "Root")
            }
        }

        var detail: String {
            switch self {
            case .contains: return String(localized: "Anywhere, even inside a longer word: رب also finds ربهم")
            case .wholeWord: return String(localized: "Whole words only: رب finds the word رب, not ربهم")
            case .startsWith: return String(localized: "A word, or the ayah, begins with it")
            case .endsWith: return String(localized: "A word, or the ayah, ends with it")
            case .exact: return String(localized: "Letter for letter: tashkeel in Arabic, capitals in English")
            case .root: return String(localized: "Every word from the same root: العلم also finds يعلمون and عليم. For Arabic words")
            }
        }
    }

    /// How several typed words combine.
    enum Combine: String, CaseIterable, Identifiable {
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
            case .allWords: return String(localized: "Every word, anywhere in the ayah, in any order")
            case .anyWord: return String(localized: "At least one of the words")
            }
        }
    }

    /// A place to go: the typed number (or name) is read as this, and nothing else.
    enum GoTo: String, CaseIterable, Identifiable {
        case surah, page, juz, hizb, ruku, manzil
        var id: String { rawValue }

        var title: String {
            switch self {
            case .surah: return String(localized: "Surah")
            case .page: return String(localized: "Page")
            case .juz: return String(localized: "Juz")
            case .hizb: return String(localized: "Hizb")
            case .ruku: return String(localized: "Ruku")
            case .manzil: return String(localized: "Manzil")
            }
        }

        var placeholder: String {
            switch self {
            case .surah: return String(localized: "Surah number or name (-1 is the last)")
            case .page: return String(localized: "Page number (-1 is the last)")
            case .juz: return String(localized: "Juz number or name (-1 is the last)")
            case .hizb: return String(localized: "Hizb number, 1 to 60")
            case .ruku: return String(localized: "Ruku number")
            case .manzil: return String(localized: "Manzil number, 1 to 7")
            }
        }
    }

    enum Revelation: String, CaseIterable, Identifiable {
        case makkan, madinan
        var id: String { rawValue }
        var title: String { self == .makkan ? String(localized: "Makki") : String(localized: "Madani") }
    }

    /// The reader's own collections a search can be held to (Abu, 2026-10-01: "search bookmarks and
    /// favorites explicitly"). Both on = either one.
    enum Library: String, CaseIterable, Identifiable {
        case bookmarks, favorites
        var id: String { rawValue }
        var title: String { self == .bookmarks ? String(localized: "Bookmarks") : String(localized: "Favorites") }
        var systemImage: String { self == .bookmarks ? "bookmark.fill" : "star.fill" }
        /// What the field says while the search is held to this one.
        var placeholder: String {
            self == .bookmarks ? String(localized: "Search your bookmarks") : String(localized: "Search your favorites")
        }
        var detail: String {
            switch self {
            case .bookmarks: return String(localized: "Only your bookmarked ayahs, and the notes you wrote on them")
            case .favorites: return String(localized: "Only your favorite surahs")
            }
        }
    }

    /// Which text a Latin-script query is read against. (Arabic script always searches the Arabic.)
    enum Lane: String, CaseIterable, Identifiable {
        case all, translation, transliteration
        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: return String(localized: "All Text")
            case .translation: return String(localized: "Translation")
            case .transliteration: return String(localized: "Transliteration")
            }
        }

        var detail: String {
            switch self {
            case .all: return String(localized: "Arabic, both English translations and the transliteration")
            case .translation: return String(localized: "English meaning only, so \u{201C}min\u{201D} stops matching the transliteration")
            case .transliteration: return String(localized: "The Arabic in Latin letters only: \u{201C}rahman\u{201D}, \u{201C}alhamdu\u{201D}")
            }
        }
    }

    enum Sort: String, CaseIterable, Identifiable, Codable {
        case mushaf, relevance
        var id: String { rawValue }

        var title: String { self == .mushaf ? String(localized: "Mushaf Order") : String(localized: "Best Match") }

        var detail: String {
            switch self {
            case .mushaf: return String(localized: "Every match from al-Fatihah to an-Nas, grouped by surah")
            case .relevance: return String(localized: "Closest matches first: whole words, short ayahs and early matches rank higher, and spelling is forgiven")
            }
        }
    }

    // Session filters: they shape ONE search, and reset with the Reset chip.
    var match: Match = .contains
    /// The word rule Root stands in for while the switch is on Root, to go back to (`byRoot`).
    var wordMatch: Match = .contains
    var combine: Combine = .phrase
    /// Words no result may carry, separated by spaces or commas.
    var excluded: String = ""
    var goTo: GoTo?
    var revelation: Revelation?
    var surahs: Set<Int> = []
    var juzs: Set<Int> = []
    var lane: Lane = .all
    var libraries: Set<Library> = []
    /// Exact Letters (`SearchLetters`): no letter stands in for another, so أن does not find ان. Off
    /// by default, and off again with the Reset chip.
    var exactLetters = false

    // Preferences: how results are laid out for EVERY search. Persisted (see `Stored`).
    var hiddenKinds: Set<Kind> = []
    var sort: Sort = .mushaf

    func shows(_ kind: Kind) -> Bool { !hiddenKinds.contains(kind) }

    /// Word or Root, the switch at the top of every Quran search (Abu, 2026-12-21: "shouldnt word
    /// and root also be at the top? by default word?"). Root is Match's own sixth value, so every
    /// engine reads one field; the switch keeps the word rule it replaces and puts it back.
    var byRoot: Bool {
        get { match == .root }
        set {
            guard newValue != byRoot else { return }
            if newValue {
                wordMatch = match
                match = .root
            } else {
                match = wordMatch
                wordMatch = .contains
            }
        }
    }

    /// The Match menu's value: the word rule in force, or the one waiting under Root. Choosing a
    /// rule is asking for the word, so it also puts the switch back on Word.
    var wordRule: Match {
        get { byRoot ? wordMatch : match }
        set {
            match = newValue == .root ? .contains : newValue
            wordMatch = .contains
        }
    }

    var excludedWords: [String] {
        excluded
            .split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == "،" })
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "!&|=#^%$")) }
            .filter { !$0.isEmpty }
    }

    /// Any filter that belongs to the search in hand (the Reset chip's trigger, and what keeps the bar
    /// on screen when the field is empty and unfocused).
    var hasSessionFilters: Bool {
        spellingRulesSet || combine != .phrase || !excludedWords.isEmpty || goTo != nil
            || revelation != nil || !surahs.isEmpty || !juzs.isEmpty || lane != .all || !libraries.isEmpty
    }

    /// Match and Exact Letters, the rules about a word's spelling. They wait while the switch is on
    /// Root (a root is not a spelling): out of the row and the sheet, and out of the count and the
    /// Reset chip, until the switch is back on Word, where they come back as they were left.
    private var spellingRulesSet: Bool {
        !byRoot && (wordRule != .contains || exactLetters)
    }

    /// The one collection the search is held to, where its header's magnifier or its button put it.
    var collection: Library? { libraries.count == 1 ? libraries.first : nil }

    /// A filter besides the collections, which have a way out of their own (`LeaveCollectionChip`).
    var hasOtherSessionFilters: Bool {
        var others = self
        others.libraries = []
        return others.hasSessionFilters
    }

    /// Filters that narrow the SURAH LIST on their own, so they show results with nothing typed.
    var narrowsSurahList: Bool {
        revelation != nil || !surahs.isEmpty || !juzs.isEmpty || !libraries.isEmpty
    }

    var activeCount: Int {
        var count = 0
        // Root is the Word | Root switch's own state, in plain sight where it is set: not a
        // filter to count, and not a reason for the Reset chip.
        if !byRoot, wordRule != .contains { count += 1 }
        if combine != .phrase { count += 1 }
        if !excludedWords.isEmpty { count += 1 }
        if goTo != nil { count += 1 }
        if revelation != nil { count += 1 }
        if !surahs.isEmpty { count += 1 }
        if !juzs.isEmpty { count += 1 }
        if lane != .all { count += 1 }
        if !libraries.isEmpty { count += 1 }
        if !byRoot, exactLetters { count += 1 }
        if !hiddenKinds.isEmpty { count += 1 }
        if sort != .mushaf { count += 1 }
        return count
    }

    mutating func resetSession() {
        // Word | Root is a way of searching, not a filter: Reset leaves the switch where it is.
        let kept = (hiddenKinds, sort, byRoot)
        self = QuranSearchFilters()
        (hiddenKinds, sort) = (kept.0, kept.1)
        byRoot = kept.2
    }

    // MARK: Persistence (preferences only)

    private struct Stored: Codable {
        var hidden: [Kind]
        var sort: Sort
    }

    static let storageKey = "quranSearchFilterPreferences"

    static func restored() -> QuranSearchFilters {
        var filters = QuranSearchFilters()
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let stored = try? JSONDecoder().decode(Stored.self, from: data) {
            filters.hiddenKinds = Set(stored.hidden)
            filters.sort = stored.sort
        }
        #if DEBUG
        filters.applyDebugSeed()
        #endif
        return filters
    }

    /// The filters of a search INSIDE one surah or page (the reader's search bar, page mode's find
    /// bar): only Word or Root, Match, Words, Without and Search In mean anything there, and
    /// nothing is persisted.
    static func readerSession() -> QuranSearchFilters {
        var filters = QuranSearchFilters()
        #if DEBUG
        filters.applyDebugSeed()
        filters = QuranSearchFilters(match: filters.match, combine: filters.combine,
                                     excluded: filters.excluded, lane: filters.lane,
                                     exactLetters: filters.exactLetters)
        #endif
        return filters
    }

    #if DEBUG
    /// "-quranSearchFilters match=wholeWord,combine=allWords,revelation=makkan,juz=29+30,surah=2+18,
    /// lane=translation,sort=relevance,goTo=page,without=fire,hide=ai+topics,library=bookmarks+favorites": the buttons, pressed
    /// headlessly (pair with "-quranSearch <term>"). DEBUG builds only.
    private mutating func applyDebugSeed() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-quranSearchFilters"), arguments.indices.contains(index + 1) else { return }
        for pair in arguments[index + 1].split(separator: ",") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            let values = parts[1].split(separator: "+").map(String.init)
            switch parts[0] {
            case "match": match = Match(rawValue: parts[1]) ?? match
            case "combine": combine = Combine(rawValue: parts[1]) ?? combine
            case "revelation": revelation = Revelation(rawValue: parts[1])
            case "juz": juzs = Set(values.compactMap(Int.init))
            case "surah": surahs = Set(values.compactMap(Int.init))
            case "lane": lane = Lane(rawValue: parts[1]) ?? lane
            case "sort": sort = Sort(rawValue: parts[1]) ?? sort
            case "goTo": goTo = GoTo(rawValue: parts[1])
            case "without": excluded = values.joined(separator: " ")
            case "hide": hiddenKinds = Set(values.compactMap(Kind.init(rawValue:)))
            case "letters": exactLetters = parts[1] == "1"
            case "library": libraries = Set(values.compactMap(Library.init(rawValue:)))
            default: break
            }
        }
    }
    #endif

    func persistPreferences() {
        let stored = Stored(hidden: Array(hiddenKinds).sorted { $0.rawValue < $1.rawValue }, sort: sort)
        if let data = try? JSONEncoder().encode(stored) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    // MARK: Compiling

    /// One search, as each engine wants it.
    struct Compiled: Equatable {
        /// Surah list, references, page / juz / division jumps, count filters: the typed text with the
        /// Go To keyword in front, and no operator shaping (a surah NAME must not be split on `&`).
        let navigation: String
        /// The exact ayah scan: shaping filters folded into the operator grammar.
        let exact: String
        /// The ranked lane reads plain words (it refuses operator syntax), so it runs only when the
        /// shaping is something it already does by itself. Nil = the lane sits this search out.
        let ranked: String?
        /// The semantic lane: the words alone, never the operators.
        let semantic: String
        /// True when the filters changed what the exact scan was asked.
        let isShaped: Bool
        /// Match is Root and the text is Arabic words: the words, for the root search
        /// (`QuranRankedSearch.rootSearch`), which then answers in place of the two lanes above.
        /// Nil for any other search, Latin text under Root included.
        var root: String? = nil
    }

    static let operatorCharacters = Set("&|!#^%$=")

    /// What was typed with the operator symbols taken out: typing them does nothing any more.
    static func plainWords(_ text: String) -> String {
        // A space, not nothing: "mercy&patience" is two words.
        String(text.map { operatorCharacters.contains($0) ? " " : $0 })
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    func compile(_ rawText: String) -> Compiled {
        // An Arabic keyboard types "٢:٢٥٥": references and counts are parsed in Western digits.
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines).arabicDigitsToWestern()
        let empty = Compiled(navigation: "", exact: "", ranked: nil, semantic: "", isShaped: false)
        guard !text.isEmpty else { return empty }

        if let goTo {
            // "page 5" typed with the Page chip on must not become "page page 5".
            let keyword = goTo.rawValue + " "
            let query = text.lowercased().hasPrefix(keyword) ? text : keyword + text
            return Compiled(navigation: query, exact: "", ranked: nil, semantic: "", isShaped: true)
        }

        let words = Self.plainWords(text)
        guard !words.isEmpty else { return empty }

        // References, counts and numbers ("2:255", ">100 ayahs", "==286 ayahs", "50") are not text to
        // shape, and the count grammar's own `==` has to reach the surah list as typed.
        let hasDigits = text.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }
        if hasDigits {
            return Compiled(navigation: text, exact: words, ranked: words, semantic: words, isShaped: false)
        }

        // Terms between commas ("buraq, aisha"): every term, each as typed, anywhere in the ayah
        // (`SearchTags`). The ranked lane matches loose words and falls back to the most of them, which
        // is not what a list of terms asks, so it sits these out and the exact AND list is the answer.
        if let terms = SearchTags.terms(words) {
            let excludedTerms = foldedExcludedWords.map { "!" + $0 }
            let exact = (terms.map(applyingMatch(to:)) + excludedTerms).joined(separator: " & ")
            let plain = SearchTags.plain(words)
            return Compiled(navigation: plain, exact: exact, ranked: nil, semantic: plain, isShaped: true)
        }

        let exact = shapedExactQuery(words)
        // Root: the root search reads the words, and applies Words and Without itself. It ranks
        // too, so Best Match stays on offer (`ranked` is what the order menu asks about).
        if match == .root, words.containsArabicLetters {
            return Compiled(navigation: words, exact: exact, ranked: words, semantic: words,
                            isShaped: exact != words, root: words)
        }
        // The ranked lane matches word by word already (every word first, then the most of them),
        // which IS All Words and Any Word; a match mode or an exclusion is beyond it.
        let rankedEligible = letterMatch == .contains && excludedWords.isEmpty
        return Compiled(navigation: words, exact: exact, ranked: rankedEligible ? words : nil,
                        semantic: words, isShaped: exact != words)
    }

    /// The Match rule as the letter scans read it: Root is theirs to answer as Contains (Latin
    /// text, a list of terms, a search inside one surah).
    private var letterMatch: Match { match == .root ? .contains : match }

    /// The typed words with Match, Combine and Without folded in as operators: an OR of ANDs, the one
    /// shape `QuranBooleanQuery` reads.
    private func shapedExactQuery(_ words: String) -> String {
        let excludedTerms = foldedExcludedWords.map { "!" + $0 }
        guard letterMatch != .contains || combine != .phrase || !excludedTerms.isEmpty else { return words }

        let tokens = Self.tokens(of: words)
        let groups: [[String]]
        switch combine {
        case .phrase: groups = [[words]]
        case .allWords: groups = [tokens]
        case .anyWord: groups = tokens.map { [$0] }
        }

        let built = groups
            .map { $0.map(applyingMatch(to:)) + excludedTerms }
            .filter { !$0.isEmpty }
        guard !built.isEmpty else { return words }
        return built.map { $0.joined(separator: " & ") }.joined(separator: " | ")
    }

    /// Words, with a quoted run kept together as one term.
    private static func tokens(of text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var quoted = false
        for character in text {
            if character == "\"" || character == "\u{201C}" || character == "\u{201D}" {
                if quoted, !current.trimmingCharacters(in: .whitespaces).isEmpty {
                    // A quoted run is a phrase of whole words.
                    tokens.append("=" + current.trimmingCharacters(in: .whitespaces))
                    current = ""
                } else if !quoted, !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
                quoted.toggle()
            } else if character.isWhitespace, !quoted {
                if !current.isEmpty { tokens.append(current); current = "" }
            } else {
                current.append(character)
            }
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty {
            tokens.append(current.trimmingCharacters(in: .whitespaces))
        }
        return tokens
    }

    /// The Match rule as the highlighter reads it, so the paint follows the rule that chose the ayahs.
    /// Exact is about tashkeel and capitals, not word edges, so it paints like Contains. Root's own
    /// rows paint whole words, which is theirs to ask for (`Outcome.wholeWordRows`).
    var highlightWordRule: SearchWordRule {
        highlightWordRule(for: "")
    }

    /// The same for one search: with Exact Letters on, the typed letters go with the rule.
    func highlightWordRule(for text: String) -> SearchWordRule {
        SearchWordRule(edgeRule.edge, letters: letters(for: text))
    }

    private var edgeRule: SearchWordRule {
        switch match {
        case .contains, .exact, .root: return .anywhere
        case .wholeWord: return .wholeWord
        case .startsWith: return .startsWith
        case .endsWith: return .endsWith
        }
    }

    /// A quoted run arrives already marked `=phrase` (see `tokens`) and keeps that marking.
    private func applyingMatch(to term: String) -> String {
        if term.hasPrefix("=") { return term }
        switch match {
        case .contains, .root: return term
        case .wholeWord: return "=" + term
        case .startsWith: return "^" + term
        case .endsWith: return term + "%"
        case .exact: return "#" + term
        }
    }

    // MARK: Exact Letters

    /// The typed letters a result has to hold as typed, or nil: the switch is off, or the text is not
    /// words (a number, a reference, a place to go) or is asked for by its root.
    func letters(for rawText: String) -> SearchLetters? {
        guard exactLetters, goTo == nil else { return nil }
        let words = Self.plainWords(rawText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !words.isEmpty, !words.unicodeScalars.contains(where: { CharacterSet.decimalDigits.contains($0) }) else { return nil }
        if match == .root, words.containsArabicLetters { return nil }

        let starts = match == .wholeWord || match == .startsWith
        let ends = match == .wholeWord || match == .endsWith
        func term(_ text: String) -> SearchLetters.Term? {
            // A quoted run is whole words already (`tokens`).
            let quoted = text.hasPrefix("=")
            return SearchLetters.Term(quoted ? String(text.dropFirst()) : text, startsWord: starts || quoted, endsWord: ends || quoted)
        }
        let excluded = excludedWords.map { SearchLetters.Term($0) }
        if let terms = SearchTags.terms(words) { return SearchLetters(terms.map(term), excluded: excluded) }
        switch combine {
        case .phrase: return SearchLetters([term(words)], excluded: excluded)
        case .allWords: return SearchLetters(Self.tokens(of: words).map(term), excluded: excluded)
        case .anyWord: return SearchLetters(Self.tokens(of: words).map(term), excluded: excluded, any: true)
        }
    }

    /// The Without words the folded scan leaves out. Under Exact Letters it leaves none out, since it
    /// would drop the ayahs with a look-alike too: `SearchLetters` leaves out the ones typed.
    private var foldedExcludedWords: [String] { exactLetters ? [] : excludedWords }

    // MARK: Scope

    /// The scoping filters, resolved against the juz table and the reader's collections (bookmark ayah
    /// keys, favorite surah numbers). Nil when nothing narrows the search.
    func scope(surahs quran: [Surah], bookmarkKeys: Set<Int> = [], favoriteSurahs: Set<Int> = [],
               letters: SearchLetters? = nil) -> QuranSearchScope? {
        guard narrowsSurahList || lane != .all || letters != nil else { return nil }

        var allowed: Set<Int>? = nil
        if let revelation {
            allowed = Set(quran.filter { $0.type == revelation.rawValue }.map(\.id))
        }
        if !surahs.isEmpty {
            allowed = allowed.map { $0.intersection(surahs) } ?? surahs
        }
        let ranges: [ClosedRange<Int>] = QuranData.juzList
            .filter { juzs.contains($0.id) }
            .map { QuranSearchScope.key(surah: $0.startSurah, ayah: $0.startAyah)...QuranSearchScope.key(surah: $0.endSurah, ayah: $0.endAyah) }
        var library: QuranSearchScope.Library?
        if !libraries.isEmpty {
            let keys = libraries.contains(.bookmarks) ? bookmarkKeys : []
            library = QuranSearchScope.Library(
                ayahKeys: keys,
                surahs: libraries.contains(.favorites) ? favoriteSurahs : [],
                bookmarkSurahs: Set(keys.map { $0 / 1000 })
            )
        }
        return QuranSearchScope(surahs: allowed, ranges: ranges, lane: lane, library: library, letters: letters)
    }
}

/// Where a search may look. Plain values, so it crosses into the detached scans.
struct QuranSearchScope: Equatable, Sendable {
    /// Nil = every surah.
    let surahs: Set<Int>?
    /// Ayah-key ranges (the chosen juz). Empty = no range limit.
    let ranges: [ClosedRange<Int>]
    let lane: QuranSearchFilters.Lane
    /// The Bookmarks / Favorites chips. Nil = no collection limit.
    var library: Library? = nil
    /// Exact Letters: what an ayah's own text has to hold, asked of the ayahs the folded search found
    /// (`VerseSearchSnapshot.holdsLetters`). `contains` cannot ask it, having no text.
    var letters: SearchLetters? = nil

    /// What the collection chips allow: a bookmarked ayah, or any ayah of a favorite surah.
    struct Library: Equatable, Sendable {
        let ayahKeys: Set<Int>
        let surahs: Set<Int>
        /// Surahs holding at least one bookmark (the surah list's test).
        let bookmarkSurahs: Set<Int>
    }

    static func key(surah: Int, ayah: Int) -> Int { surah * 1000 + ayah }

    func contains(surah: Int, ayah: Int) -> Bool {
        if let surahs, !surahs.contains(surah) { return false }
        if let library, !library.surahs.contains(surah),
           !library.ayahKeys.contains(Self.key(surah: surah, ayah: ayah)) { return false }
        guard !ranges.isEmpty else { return true }
        let key = Self.key(surah: surah, ayah: ayah)
        return ranges.contains { $0.contains(key) }
    }

    /// Whether any ayah of the surah is in scope (the surah list's test).
    func contains(surah: Int, ayahCount: Int) -> Bool {
        if let surahs, !surahs.contains(surah) { return false }
        if let library, !library.surahs.contains(surah), !library.bookmarkSurahs.contains(surah) { return false }
        guard !ranges.isEmpty else { return true }
        let span = Self.key(surah: surah, ayah: 1)...Self.key(surah: surah, ayah: max(1, ayahCount))
        return ranges.contains { $0.overlaps(span) }
    }
}

// MARK: - The operator grammar

/// A compiled query, parsed: an OR of AND groups whose terms carry `=word` (whole word), `^word`
/// (starts with), `word%` (ends with), `#word` (letter for letter) and `!word` (without). Only
/// `QuranSearchFilters.compile` writes this grammar; the whole-Quran scan, the reader's in-surah
/// search and page mode's find bar all read it here, so the three can never disagree on a button.
struct QuranBooleanQuery {
    struct Term {
        enum MatchMode {
            case contains, startsWith, endsWith, exact
            /// Whole words, or a run of whole words: "رب" matches the word رب but not "ربهم".
            case wholeWord

            var wordRule: SearchWordRule {
                switch self {
                case .contains: return .anywhere
                case .startsWith: return .startsWith
                case .endsWith: return .endsWith
                case .exact, .wholeWord: return .wholeWord
                }
            }
        }

        let value: String
        let isNegated: Bool
        let matchMode: MatchMode
        let requiresTashkeelMatch: Bool
        let tashkeelPattern: String
        let requiresExactEnglishMatch: Bool
        let exactEnglishPhrase: String
        /// Arabic only, the other forms the plain scan asks for the same word: as the mushaf spells
        /// it (`SearchFoldTables.mushafReading`, الزكاة for ٱلزَّكَوٰةَ), with a vocative يا joined on,
        /// and in the silent-letter fold with that fold's own joined twin. Nil where there is none.
        var mushafValue: String? = nil
        var joinedValue: String? = nil
        var silentValue: String? = nil
        var joinedSilentValue: String? = nil
        /// Set when the word was typed with a bare ء: it counts only where the ayah's hamza lane
        /// carries it, or "Without: ماء" would read as the particle ما and empty the list.
        var hamza: Settings.HamzaPrecisionFilter? = nil
        /// The word with its hamza on any seat (`SpelledOtherwise`), for a search that finds nothing.
        var spelled: SpelledOtherwise? = nil
        /// The word as it may have been typed from the ear (`HeardSearch`); nil for a letter-for-letter term.
        var heard: HeardSearch? = nil
    }

    /// Whether any word asked for could be one spelled another way, or typed from the ear: worth a second look when
    /// nothing was found.
    var mayBeHeard: Bool { groups.contains { $0.contains { !$0.isNegated && ($0.heard != nil || $0.spelled != nil) } } }

    /// Empty = a query made of operators alone, which matches nothing.
    let groups: [[Term]]

    /// Nil when the query carries no operator: the caller's plain substring path answers it.
    init?(_ rawQuery: String) {
        let normalized = rawQuery
            .replacingOccurrences(of: "&&", with: "&")
            .replacingOccurrences(of: "||", with: "|")
        guard normalized.contains(where: { QuranSearchFilters.operatorCharacters.contains($0) }) else { return nil }

        groups = normalized
            .split(separator: "|", omittingEmptySubsequences: false)
            .map { part in
                part
                    .split(separator: "&", omittingEmptySubsequences: false)
                    .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                    .compactMap(Self.term(from:))
            }
            .filter { !$0.isEmpty }
    }

    private static func term(from rawTerm: String) -> Term? {
        var term = rawTerm.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return nil }

        func strip(prefix: Character) -> Bool {
            var found = false
            while term.first == prefix {
                found = true
                term.removeFirst()
                term = term.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return found
        }

        var isNegated = false
        while term.first == "!" {
            isNegated.toggle()
            term.removeFirst()
            term = term.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let letterForLetter = strip(prefix: "#")
        let wholeWord = strip(prefix: "=")

        var startsWith = false
        if term.first == "^" {
            startsWith = true
            term.removeFirst()
            term = term.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        var endsWith = false
        if term.last == "%" || term.last == "$" {
            endsWith = true
            term.removeLast()
            term = term.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard !term.isEmpty else { return nil }
        let cleaned = Settings.shared.cleanSearch(term, whitespace: true)
        guard !cleaned.isEmpty else { return nil }

        let matchMode: Term.MatchMode
        if wholeWord {
            matchMode = .wholeWord
        } else if startsWith && endsWith {
            matchMode = .exact
        } else if startsWith {
            matchMode = .startsWith
        } else if endsWith {
            matchMode = .endsWith
        } else {
            matchMode = .contains
        }

        let isArabic = term.containsArabicLetters
        var built = Term(
            value: cleaned,
            isNegated: isNegated,
            matchMode: matchMode,
            requiresTashkeelMatch: letterForLetter && isArabic,
            tashkeelPattern: tashkeelBlob(term),
            requiresExactEnglishMatch: letterForLetter && !isArabic,
            exactEnglishPhrase: exactPhraseBlob(term)
        )
        if isArabic {
            built.mushafValue = SearchFoldTables.mushafReading(ofFolded: cleaned)
            let joined = cleaned.joiningVocativeYaForSearch
            if joined != cleaned { built.joinedValue = joined }
            let silent = Settings.shared.cleanSearchIgnoringSilentArabicLetters(term, whitespace: true)
            if !silent.isEmpty {
                built.silentValue = silent
                let joinedSilent = silent.joiningVocativeYaForSearch
                if joinedSilent != silent { built.joinedSilentValue = joinedSilent }
            }
            built.hamza = Settings.HamzaPrecisionFilter(query: term)
            if !letterForLetter {
                built.heard = HeardSearch(term)
                built.spelled = SpelledOtherwise(term)
            }
        }
        return built
    }

    /// `haystack` is the ayah's cleaned search text and `tokens` its words. The two closures are paid
    /// for by letter-for-letter terms only: the tashkeel of the raw Arabic, and the lowercased English.
    ///
    /// `silent` is the ayah's silent-letter fold when the caller keeps it apart from the haystack (the
    /// whole-Quran index), or the haystack itself when it is folded in (the reader's). `hamzaLanes`
    /// gives the ayah's hamza-keeping fold (`Settings.HamzaPrecisionFilter.corpusLanes`), asked only
    /// by a word typed with a bare ء. With both, a term reads every lane the plain scan reads, so a
    /// word means the same ayahs under Without or All Words as it does typed alone.
    ///
    /// `heard`, the ayah's own Arabic, is given only when a first pass found nothing: a word may then be one
    /// typed from the ear, under Without too.
    func matches(haystack: String, tokens: [String], silent: String? = nil, heard: HeardSearch.Line? = nil,
                 hamzaLanes: (() -> String?)? = nil,
                 tashkeel: () -> String, exactEnglish: () -> String) -> Bool {
        groups.contains { andTerms in
            andTerms.allSatisfy { term in
                var found: Bool
                if term.requiresExactEnglishMatch {
                    let english = exactEnglish()
                    found = !term.exactEnglishPhrase.isEmpty && Self.termMatch(
                        haystack: english, tokens: Self.tokens(of: english),
                        term: term.exactEnglishPhrase, mode: term.matchMode)
                } else {
                    found = Self.carries(term, haystack: haystack, tokens: tokens, silent: silent)
                    if found, let hamza = term.hamza, let hamzaLanes { found = hamza.matches(lanes: hamzaLanes()) }
                    if !found, let heard, let word = term.spelled { found = word.isIn(heard.text, rule: term.matchMode.wordRule) }
                    if !found, let heard, let word = term.heard { found = word.isIn(heard, rule: term.matchMode.wordRule) }
                    if found, term.requiresTashkeelMatch {
                        found = term.tashkeelPattern.isEmpty || tashkeel().contains(term.tashkeelPattern)
                    }
                }
                return term.isNegated ? !found : found
            }
        }
    }

    /// Whether the ayah carries the term's word, in any of the forms the plain scan would accept.
    private static func carries(_ term: Term, haystack: String, tokens: [String], silent: String?) -> Bool {
        if termMatch(haystack: haystack, tokens: tokens, term: term.value, mode: term.matchMode) { return true }
        if let mushaf = term.mushafValue,
           termMatch(haystack: haystack, tokens: tokens, term: mushaf, mode: term.matchMode) { return true }
        // The joined and silent forms know nothing of word edges: they answer Contains alone, as
        // they do in the plain scan (which is Contains).
        guard term.matchMode == .contains else { return false }
        if let joined = term.joinedValue, haystack.contains(joined) { return true }
        guard let silent else { return false }
        if let silentValue = term.silentValue, silent.contains(silentValue) { return true }
        if let joined = term.joinedSilentValue, silent.contains(joined) { return true }
        return false
    }

    private static func termMatch(haystack: String, tokens: [String], term: String, mode: Term.MatchMode) -> Bool {
        switch mode {
        case .contains:
            return haystack.contains(term)
        case .startsWith:
            return haystack.hasPrefix(term) || tokens.contains(where: { $0.hasPrefix(term) })
        case .endsWith:
            return haystack.hasSuffix(term) || tokens.contains(where: { $0.hasSuffix(term) })
        case .exact:
            return haystack == term || tokens.contains(term)
        case .wholeWord:
            return consecutiveTokenMatch(tokens, query: Self.tokens(of: term))
        }
    }

    /// True if `query`'s words appear as a consecutive run of whole words in `haystack`.
    private static func consecutiveTokenMatch(_ haystack: [String], query: [String]) -> Bool {
        guard !query.isEmpty, haystack.count >= query.count else { return false }
        for start in 0...(haystack.count - query.count)
        where query.indices.allSatisfy({ haystack[start + $0] == query[$0] }) {
            return true
        }
        return false
    }

    static func tokens(of cleanedText: String) -> [String] {
        cleanedText.split(separator: " ").map(String.init)
    }

    static func exactPhraseBlob(_ text: String) -> String {
        text.lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static func tashkeelBlob(_ text: String) -> String {
        String(text.unicodeScalars.filter { tashkeelCharacterSet.contains($0) })
    }

    private static let tashkeelCharacterSet: CharacterSet = {
        var set = CharacterSet()
        set.insert(charactersIn: "\u{0610}"..."\u{061A}")
        set.insert(charactersIn: "\u{064B}"..."\u{065F}")
        set.insert(charactersIn: "\u{0670}"..."\u{0670}")
        set.insert(charactersIn: "\u{06D6}"..."\u{06ED}")
        return set
    }()
}
