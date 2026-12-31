#if os(iOS)
import SwiftUI

// What every root of the Quran means, and every dictionary word of it (Abu, 2026-12-30: "when we show a
// root explain what it means"; 2026-12-31: "have a place where I can view all roots and all words and which
// ones are most common in the Quran and allow me to see words with other than 3 letters like 2 or 4").
//
// Two packs, built and checked by Scripts/build_quran_roots.py: `QuranRoots.json.xz` has a line for each of
// the 1,642 roots, and a second one, how the meaning runs through its words, for a root with three forms or
// more. `QuranWordList.json.xz` has all the dictionary words, counted as Quran Words counts its 500, so a word
// has one count everywhere. The lines are the app's own, checked against Ibn Faris and ar-Raghib. A place that
// shows a root reads its meaning here and nowhere else.

// MARK: - What a root means

struct RootMeaning: Hashable {
    /// "To cover a thing; so to disbelieve, covering over the truth."
    let meaning: String
    /// How it runs through the root's words, or empty: "kāfir covers the truth; kaffārah covers a sin".
    let words: String
}

final class RootMeaningStore: @unchecked Sendable {
    static let shared = RootMeaningStore()
    private init() {}

    private let lock = NSLock()
    private var byID: [RootMeaning]?
    private var idByLetters: [String: Int] = [:]
    private var failed = false

    /// The meaning of a root by its id in the morphology table.
    func meaning(ofRoot id: Int) -> RootMeaning? {
        guard id >= 1, let all = load(), id <= all.count else { return nil }
        return all[id - 1]
    }

    /// By its letters, however a page spells its hamza ("ء م ن", "أ م ن", "ا م ن"). The names of Allah and the
    /// letters' pages keep their roots as text.
    func id(ofLetters letters: String) -> Int? {
        guard load() != nil else { return nil }
        lock.lock(); defer { lock.unlock() }
        return idByLetters[Self.key(letters)]
    }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        byID = nil
        idByLetters = [:]
        failed = false
    }

    private static func key(_ letters: String) -> String {
        String(letters.compactMap { character -> Character? in
            switch character {
            case "ء", "أ", "إ", "ؤ", "ئ", "آ": return "ا"
            case "ى": return "ي"
            case " ": return nil
            default: return character
            }
        })
    }

    @discardableResult
    private func load() -> [RootMeaning]? {
        lock.lock()
        if let byID { lock.unlock(); return byID }
        if failed { lock.unlock(); return nil }
        lock.unlock()
        let rows = (ThemesPack.json("QuranRoots") as? [String: Any])?["roots"] as? [[String]]
        let parsed = rows.map { $0.map { RootMeaning(meaning: $0.count > 1 ? $0[1] : "", words: $0.count > 2 ? $0[2] : "") } }
        lock.lock(); defer { lock.unlock() }
        if let byID { return byID }
        guard let rows, let parsed, !parsed.isEmpty else { failed = true; return nil }
        idByLetters = Dictionary(rows.enumerated().map { (Self.key($1.first ?? ""), $0 + 1) }, uniquingKeysWith: { first, _ in first })
        byID = parsed
        return parsed
    }
}

/// A root's meaning as every page shows it: what it means, then how that runs through its words. English in
/// every interface language, so it keeps its own direction.
struct RootMeaningLines: View {
    let rootID: Int
    var showsWords = true

    var body: some View {
        if let root = RootMeaningStore.shared.meaning(ofRoot: rootID) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: root.meaning)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                if showsWords, !root.words.isEmpty {
                    Text(verbatim: root.words)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
            .leftToRightContent()
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Every root and every word

/// A dictionary word of the Quran with what the browse page filters and searches by.
struct ListedWord: Identifiable, Hashable {
    let word: QuranWord
    /// Its root's id in the morphology table; 0 for a particle, a pronoun or a name.
    let rootID: Int
    /// How many letters it is spelled with, a doubled one counted twice (رَبّ has three).
    let letters: Int
    /// How it is read where it first comes ("al-kitābu"): searched, never shown.
    let reading: String

    var id: String { word.key }
}

struct ListedRoot: Identifiable, Hashable {
    /// 1 for the root the most words carry.
    let rank: Int
    let id: Int
    /// "ك ت ب"
    let letters: String
    let letterCount: Int
    let meaning: RootMeaning
    /// Words of the Quran that carry it.
    let uses: Int
}

/// Both lists, most used first.
struct QuranLexicon {
    let roots: [ListedRoot]
    let words: [ListedWord]
    private let wordsOfRoot: [Int: [ListedWord]]

    init(roots: [ListedRoot], words: [ListedWord]) {
        self.roots = roots
        self.words = words
        wordsOfRoot = Dictionary(grouping: words.filter { $0.rootID != 0 }, by: \.rootID)
    }

    /// The dictionary words a root grew into, most used first.
    func words(ofRoot id: Int) -> [ListedWord] { wordsOfRoot[id] ?? [] }
}

final class QuranLexiconStore: @unchecked Sendable {
    static let shared = QuranLexiconStore()
    private init() {}

    static let isBundled: Bool = ThemesPack.url("QuranWordList") != nil && MorphologyStore.isBundled

    private let lock = NSLock()
    private var cached: QuranLexicon?
    private var failed = false

    var ifLoaded: QuranLexicon? {
        lock.lock(); defer { lock.unlock() }
        return cached
    }

    /// Read on the calling thread the first time; safe from any.
    @discardableResult
    func load() -> QuranLexicon? {
        lock.lock()
        if let cached { lock.unlock(); return cached }
        if failed { lock.unlock(); return nil }
        lock.unlock()
        let made = Self.make()
        lock.lock(); defer { lock.unlock() }
        if let cached { return cached }
        if let made { cached = made } else { failed = true }
        return made
    }

    func loaded() async -> QuranLexicon? {
        if let ifLoaded { return ifLoaded }
        return await Task.detached(priority: .userInitiated) { self.load() }.value
    }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        cached = nil
        failed = false
    }

    private static func make() -> QuranLexicon? {
        let everyRoot = MorphologyStore.shared.everyRoot()
        guard !everyRoot.isEmpty, let rows = (ThemesPack.json("QuranWordList") as? [String: Any])?["words"] as? [[Any]] else { return nil }
        var words: [ListedWord] = []
        words.reserveCapacity(rows.count)
        for (index, row) in rows.enumerated() {
            guard row.count == 10, let key = row[0] as? String, let arabic = row[1] as? String, let meaning = row[2] as? String,
                  let root = row[3] as? Int, let uses = row[4] as? Int, let surah = row[5] as? Int, let ayah = row[6] as? Int,
                  let token = row[7] as? Int, let letters = row[8] as? Int, let reading = row[9] as? String else { return nil }
            let shownRoot = everyRoot.indices.contains(root - 1) ? everyRoot[root - 1].root.letters : ""
            words.append(ListedWord(word: QuranWord(rank: index + 1, key: key, arabic: arabic, meaning: meaning, root: shownRoot,
                                                    count: uses, uses: uses, surah: surah, ayah: ayah, token: token),
                                    rootID: root, letters: letters, reading: reading))
        }
        let roots = everyRoot.sorted { $0.words != $1.words ? $0.words > $1.words : $0.id < $1.id }.enumerated().map { index, entry in
            ListedRoot(rank: index + 1, id: entry.id, letters: entry.root.letters, letterCount: entry.root.joined.count,
                       meaning: RootMeaningStore.shared.meaning(ofRoot: entry.id) ?? RootMeaning(meaning: "", words: ""), uses: entry.words)
        }
        return QuranLexicon(roots: roots, words: words)
    }
}

// MARK: - What the page lists

/// What the browse page has been asked for: which list, how many letters, in what order, which words.
struct LexiconQuery: Equatable {
    enum Side: String, CaseIterable {
        case roots, words

        var title: String { self == .roots ? String(localized: "All Roots") : String(localized: "All Words") }
        var systemImage: String { self == .roots ? "leaf.fill" : "text.book.closed.fill" }
        var caption: String {
            self == .roots ? String(localized: "What each one means, and the words it grew into")
                : String(localized: "Every dictionary word, by how often it comes or how many letters it has")
        }
    }

    enum Order: String, CaseIterable {
        case most, fewest, alphabetical

        var title: String {
            switch self {
            case .most: return String(localized: "Most Common")
            case .fewest: return String(localized: "Least Common")
            case .alphabetical: return String(localized: "Alphabetical")
            }
        }

        var systemImage: String {
            switch self {
            case .most: return "arrow.down.right"
            case .fewest: return "arrow.up.right"
            case .alphabetical: return "textformat.abc"
            }
        }
    }

    var side = Side.roots
    /// Nil for any number of letters; `longest` stands for itself and everything longer.
    var letters: Int?
    var order = Order.most
    var text = ""

    static let longest = 7

    /// The numbers of letters offered: a root of the Quran has three or four, a word two and up.
    static func letterChoices(_ side: Side) -> [Int] { side == .roots ? [3, 4] : Array(2...longest) }

    fileprivate func fits(_ count: Int) -> Bool {
        guard let letters else { return true }
        return letters == Self.longest ? count >= letters : count == letters
    }
}

/// The two lists folded once for the search and the alphabet, and one answer a query.
final class LexiconShelf: @unchecked Sendable {
    struct Answer {
        var roots: [ListedRoot] = []
        var words: [ListedWord] = []
        /// How many the other list has for the same words, offered where this one has none.
        var onTheOtherSide = 0
    }

    let lexicon: QuranLexicon
    private let rootKeys: [String]
    private let wordKeys: [String]
    private let rootAlphabet: [String]
    private let wordAlphabet: [String]

    init(_ lexicon: QuranLexicon) {
        self.lexicon = lexicon
        wordKeys = lexicon.words.map {
            Self.fold([$0.word.arabic, $0.word.meaning, $0.reading, $0.word.root, $0.word.root.replacingOccurrences(of: " ", with: "")])
        }
        // A root is found by its letters, its meaning and any of its words: "book" and كتاب both find ك ت ب.
        rootKeys = lexicon.roots.map { root in
            Self.fold([root.letters, root.letters.replacingOccurrences(of: " ", with: ""), root.meaning.meaning, root.meaning.words]
                + lexicon.words(ofRoot: root.id).flatMap { [$0.word.arabic, $0.word.meaning] })
        }
        rootAlphabet = lexicon.roots.map { Self.alphabetical($0.letters) }
        wordAlphabet = lexicon.words.map { Self.alphabetical($0.word.arabic) }
    }

    func answer(_ query: LexiconQuery) -> Answer {
        var answer = Answer()
        let terms = IslamArticles.fold(query.text).split(separator: " ").map(String.init)
        switch query.side {
        case .roots:
            answer.roots = ordered(lexicon.roots, keys: rootKeys, alphabet: rootAlphabet, letters: \.letterCount, uses: \.uses, query, terms) {
                [$0.letters.replacingOccurrences(of: " ", with: ""), $0.meaning.meaning]
            }
            if answer.roots.isEmpty, !terms.isEmpty { answer.onTheOtherSide = Self.count(wordKeys, terms) }
        case .words:
            answer.words = ordered(lexicon.words, keys: wordKeys, alphabet: wordAlphabet, letters: \.letters, uses: \.word.uses, query, terms) {
                [$0.word.meaning, $0.word.arabic]
            }
            if answer.words.isEmpty, !terms.isEmpty { answer.onTheOtherSide = Self.count(rootKeys, terms) }
        }
        return answer
    }

    /// The items that fit, in the order asked for. The lists arrive most used first, so that order and every tie
    /// keep it. A search ranks its best match first unless another order was chosen.
    private func ordered<Item>(_ items: [Item], keys: [String], alphabet: [String], letters: KeyPath<Item, Int>, uses: KeyPath<Item, Int>,
                               _ query: LexiconQuery, _ terms: [String], names: (Item) -> [String]) -> [Item] {
        let kept = items.indices.filter { index in
            query.fits(items[index][keyPath: letters]) && terms.allSatisfy { keys[index].contains($0) }
        }
        switch query.order {
        case .most:
            let found = kept.map { items[$0] }
            return terms.isEmpty ? found : SearchRank.sorted(found, by: query.text, names: names)
        case .fewest:
            return kept.sorted { a, b in
                let (left, right) = (items[a][keyPath: uses], items[b][keyPath: uses])
                return left != right ? left < right : a < b
            }.map { items[$0] }
        case .alphabetical:
            return kept.sorted { alphabet[$0] != alphabet[$1] ? alphabet[$0] < alphabet[$1] : $0 < $1 }.map { items[$0] }
        }
    }

    private static func count(_ keys: [String], _ terms: [String]) -> Int {
        keys.reduce(0) { $0 + (terms.allSatisfy($1.contains) ? 1 : 0) }
    }

    private static func fold(_ parts: [String]) -> String { IslamArticles.fold(parts.joined(separator: " ")) }

    /// The letters alone in an order that sorts as the alphabet does: every hamza with the alif, ة with the haa,
    /// ى with the yaa. The rest already stand in Unicode as they stand in the alphabet.
    static func alphabetical(_ arabic: String) -> String {
        var letters = String.UnicodeScalarView()
        for scalar in arabic.unicodeScalars {
            switch scalar.value {
            case 0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626, 0x0671, 0x0670: letters.append("\u{0627}")
            case 0x0629: letters.append("\u{0647}")
            case 0x0649: letters.append("\u{064A}")
            case 0x0621...0x064A where scalar.value != 0x0640: letters.append(scalar)
            default: break
            }
        }
        return String(letters)
    }
}

// MARK: - The page

/// All Roots and Words: every root of the Quran, or every dictionary word of it, the most common first.
struct QuranLexiconView: View {
    @Environment(\.appearance) private var appearance

    @State private var query: LexiconQuery
    @State private var shelf: LexiconShelf?
    @State private var answer = LexiconShelf.Answer()
    @State private var studied: QuranWord?

    init(side: LexiconQuery.Side = .roots) {
        var query = LexiconQuery(side: side)
        #if DEBUG
        // `-lexiconSide words -lexiconLetters 4 -lexiconOrder alphabetical -lexiconSearch mercy`, for screenshots.
        let arguments = ProcessInfo.processInfo.arguments
        func argument(_ name: String) -> String? {
            arguments.firstIndex(of: name).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
        }
        if let side = argument("-lexiconSide").flatMap(LexiconQuery.Side.init) { query.side = side }
        if let order = argument("-lexiconOrder").flatMap(LexiconQuery.Order.init) { query.order = order }
        query.letters = argument("-lexiconLetters").flatMap(Int.init)
        query.text = argument("-lexiconSearch") ?? ""
        #endif
        _query = State(initialValue: query)
    }

    var body: some View {
        List {
            Group {
                if shelf != nil {
                    controls
                    switch query.side {
                    case .roots: rootsSection
                    case .words: wordsSection
                    }
                } else {
                    Section { LoadingRows(symbol: "character.book.closed") }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .dismissKeyboardOnScroll()
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: $query.text, placeholder: query.side == .roots ? String(localized: "Search roots") : String(localized: "Search words"))
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        .islamPageBar(resource: "quranWords")
        .navigationTitle("All Roots and Words")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $studied) { QuranWordStudySheet(word: $0) }
        .task {
            guard shelf == nil else { return }
            QuranData.shared.ensureLoading()
            guard let lexicon = await QuranLexiconStore.shared.loaded() else { return }
            let made = await Task.detached(priority: .userInitiated) { LexiconShelf(lexicon) }.value
            answer = made.answer(query)
            shelf = made
        }
        .onChange(of: query) { new in
            if let shelf { answer = shelf.answer(new) }
        }
    }

    // MARK: Which list

    /// Roots or words, then how many letters. The two are one question each, so they stand together above the list.
    private var controls: some View {
        Section {
            VStack(spacing: 12) {
                Picker(String(localized: "All Roots and Words"), selection: Binding(
                    get: { query.side },
                    set: { new in
                        Settings.shared.hapticFeedback()
                        var next = query
                        next.side = new
                        // A number the other list does not have (a root of six letters) would show nothing.
                        if let letters = next.letters, !LexiconQuery.letterChoices(new).contains(letters) { next.letters = nil }
                        query = next
                    }
                )) {
                    Text("Roots").tag(LexiconQuery.Side.roots)
                    Text("Words").tag(LexiconQuery.Side.words)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                ChoiceChipRow(choices: letterChoices, selection: Binding(
                    get: { query.letters ?? 0 },
                    set: { new in
                        Settings.shared.hapticFeedback()
                        query.letters = new == 0 ? nil : new
                    }
                ), animatesSelection: false)
                // The other list has its own numbers: a new row, from its start.
                .id(query.side)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }

    private var letterChoices: [ChoiceChipRow<Int>.Choice] {
        [.init(id: 0, title: String(localized: "All"))] + LexiconQuery.letterChoices(query.side).map { count in
            .init(id: count, title: count == LexiconQuery.longest ? String(localized: "\(count) or More") : String(localized: "\(count) Letters"))
        }
    }

    private var sortPill: AnyView {
        AnyView(ListSortPill(query.order.title) {
            MenuChoiceRows(String(localized: "Order"),
                           choices: LexiconQuery.Order.allCases.map { MenuChoice($0, $0.title, systemImage: $0.systemImage) },
                           selection: query.order) { query.order = $0 }
        })
    }

    // MARK: The lists

    /// The places are the most common's, so another order and a search go without them.
    private var showsRanks: Bool { query.order == .most && query.text.isEmpty }

    private var rootsSection: some View {
        Section {
            ForEach(answer.roots) { root in
                NavigationLink(destination: LazyDestination {
                    RootOccurrencesView(title: String(localized: "Root \(root.letters)"),
                                        locations: MorphologyStore.shared.occurrences(ofRoot: root.id), rootID: root.id)
                }) {
                    QuranRootRow(root: root, showsRank: showsRanks)
                }
            }
            if answer.roots.isEmpty { nothing }
        } header: {
            SectionPillHeader(title: String(localized: "ROOTS"), count: answer.roots.count, icon: "leaf", sortPill: sortPill)
        } footer: {
            Text("The count is how many words of the Quran carry the root. Most Arabic roots have three letters. In the Quran \(fourLetterRoots) have four, and none has two.")
        }
    }

    private var wordsSection: some View {
        Section {
            ForEach(answer.words) { entry in
                QuranWordRow(word: entry.word, isKnown: false, showsRank: showsRanks) { studied = entry.word }
            }
            if answer.words.isEmpty { nothing }
        } header: {
            SectionPillHeader(title: String(localized: "WORDS"), count: answer.words.count, icon: "character.book.closed", sortPill: sortPill)
        } footer: {
            Text(query.letters == 2
                 ? "Most words of two letters are small ones that have no root, like مِن and قَدۡ. A few lost a letter: أَب and يَد have two, and their roots three."
                 : "Every form of a word counts as that word: \u{201C}they said\u{201D} and \u{201C}he says\u{201D} are both \u{201C}he said\u{201D}. A doubled letter is two letters, so رَبّ has three.")
        }
    }

    private var fourLetterRoots: Int { shelf?.lexicon.roots.reduce(0) { $0 + ($1.letterCount == 4 ? 1 : 0) } ?? 0 }

    /// Nothing here for what was typed; and the way to the other list where that one has it.
    @ViewBuilder
    private var nothing: some View {
        EmptyStateView(query.side == .roots ? "No roots match your search." : "No words match your search.", symbol: "magnifyingglass", size: .page)
        if answer.onTheOtherSide > 0 {
            Button {
                Settings.shared.hapticFeedback()
                query = LexiconQuery(side: query.side == .roots ? .words : .roots, order: query.order, text: query.text)
            } label: {
                HStack {
                    Text(query.side == .roots ? "Look in Words" : "Look in Roots").fontWeight(.semibold)
                    Spacer()
                    CountPill(count: answer.onTheOtherSide, inRow: true)
                }
                .foregroundColor(appearance.accent)
            }
        }
    }
}

/// One root of the list, laid out as a word of Quran Words is: its place, what it means and how often it comes,
/// then its letters.
struct QuranRootRow: View {
    @Environment(\.appearance) private var appearance

    let root: ListedRoot
    var showsRank = true

    var body: some View {
        HStack(spacing: 10) {
            if showsRank { ListedRank(root.rank) }
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: root.meaning.meaning)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
                Text(root.uses == 1 ? "Once in the Quran" : "\(root.uses) times")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(verbatim: root.letters)
                .font(Font.arabic(appearance.quranDisplayFace, size: 24))
                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                .foregroundColor(appearance.accent)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// An item's place in a list ordered by how often it comes, as a word of Quran Words shows its own.
struct ListedRank: View {
    let rank: Int

    init(_ rank: Int) { self.rank = rank }

    var body: some View {
        Text(rank.formatted())
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(minWidth: 26, alignment: .leading)
    }
}
#endif
