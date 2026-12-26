import SwiftUI
import AVFoundation

/// Searching a list of remembrances: the duas, the adhkar, the Fortress. Their Arabic is vowelled to the last
/// letter, and much of it is the Quran's own, spelled as the mushaf spells it; a reader types bare letters in
/// today's spelling.
enum RemembranceSearch {
    /// What a row is found by: its English, folded, and its Arabic by the letters alone. `typed` is the ordinary
    /// spelling of an Arabic the mushaf spells its own way, where there is one.
    static func blob(_ english: String, arabic: String, typed: String? = nil) -> String {
        ([english.foldedForLatinSearch] + [arabic, typed ?? ""].flatMap(lanes)).joined(separator: "\n")
    }

    /// A name or a title, in whichever script the interface shows it.
    static func blob(_ text: String) -> String {
        blob(text, arabic: text.containsArabicScript ? text : "")
    }

    /// The query's own spellings (`LatinSpelling`), and an Arabic one by its letters.
    static func spellings(of query: String) -> [String] {
        let latin = LatinSpelling.alternatives(of: query)
        guard query.containsArabicScript else { return latin }
        let letters = folded(query)
        return letters.isEmpty || latin.contains(letters) ? latin : latin + [letters]
    }

    private static func folded(_ arabic: String) -> String {
        SearchFoldTables.fold(arabic.removingArabicDiacriticsAndSigns, map: SearchFoldTables.canonical, trim: true)
    }

    /// The letters, and where the mushaf writes a small alif the letters with that alif written out: both
    /// الرحمن (ٱلرَّحۡمَٰنِ) and الكتاب (ٱلۡكِتَٰبِ) are typed. Over a yaa it only says how the yaa is read (عَلَىٰ),
    /// and over a bare waw it stands for the waw (ٱلصَّلَوٰةَ). The small yaa of إِبۡرَٰهِـۧمَ is written out too.
    private static func lanes(_ arabic: String) -> [String] { spelledOut(arabic).map(folded) }

    /// The Arabic as it is written, and with its small letters written out where it has any (`lanes`).
    static func spelledOut(_ arabic: String) -> [String] {
        guard !arabic.isEmpty else { return [] }
        let small = UnicodeScalar(0x0670)!
        guard arabic.unicodeScalars.contains(small) else { return [arabic] }
        var written = String.UnicodeScalarView()
        for scalar in arabic.unicodeScalars {
            switch (scalar, written.last?.value) {
            case (small, 0x0649): continue
            case (small, 0x0648):
                written.removeLast()
                written.append("\u{0627}")
            case (small, _): written.append("\u{0627}")
            case ("\u{06E7}", _): written.append("\u{064A}")
            default: written.append(scalar)
            }
        }
        return [arabic, String(written)]
    }
}

struct DuaItem: Identifiable, Sendable {
    let arabicText: String
    let transliteration: String
    let translation: String
    let reference: String?
    let displayTranslation: String
    let searchBlob: String
    /// A recitation to stream (the Hisn al-Muslim entries), shown as a play pill under the row.
    var audioURL: URL? = nil
    /// A stable id for entries that have one (Hisn's "hisn-12"); the text-derived id otherwise.
    var identity: String? = nil
    /// Hisn al-Muslim's own number for the dua ("12"), its card's citation capsule. Nil elsewhere.
    var bookNumber: String? = nil
    /// How many times the book says to recite it (Hisn al-Muslim's), its card's capsule above one.
    var repeatCount: Int = 1
    /// The citation the card's bottom row shows where it is not `reference`: a Hisn dua's reference
    /// alone, its repeat count being a capsule on the card ("Recite 3x · Muslim 4/2083" elsewhere).
    var cardReference: String? = nil

    /// `typed` is the ordinary spelling of an Arabic the mushaf spells its own way, for the search alone.
    init(arabicText: String, transliteration: String, translation: String, reference: String? = nil, typed: String? = nil) {
        self.arabicText = arabicText
        self.transliteration = transliteration
        self.translation = translation
        self.reference = reference
        self.displayTranslation = reference.map { "\(translation)\n- \($0) -" } ?? translation
        self.searchBlob = RemembranceSearch.blob(transliteration + " " + self.displayTranslation, arabic: arabicText,
                                                 typed: typed)
    }

    /// Where a referenced dua's words come from, when it is one: resolved as the screen builds its
    /// rows (`DuaCollection.resolved()`), never stored here, so a dua written as a reference cannot
    /// be baked in empty by a list built before the Quran finished loading.
    enum Source: Equatable {
        /// The Quran this app ships (`QuranQuote.swift`): the cited ayahs, narrowed to the dua's own
        /// words by a 0-based inclusive token range (nil = the whole ayah).
        case quran(reference: String, words: ClosedRange<Int>?)
        /// A narration on the app's own shelf (`HadithQuote.swift`): token ranges of the row's matn
        /// and of its translation. More than one range skips a narrator's aside in the middle of the
        /// dua; the pieces are read in order and joined by an ellipsis.
        case shelf(link: String, arabic: [ClosedRange<Int>], english: [ClosedRange<Int>])
    }

    /// Set when the dua's words are a reference; nil when they are its own text.
    var source: Source? = nil
    /// The whole text a Hisn al-Muslim dua comes from, for its citation's sheet (`DuaSourceSheet`).
    var narration: DuaNarration? = nil
    /// How the graders grade the narration a Hisn al-Muslim dua stands in, under its citation.
    var grades: [DuaGrade] = []

    /// What the citation opens (Abu, 2026-12-01: "only include the dua part for all duas but if u
    /// wanna see a source then click on it and it will show u full Hadith or Quran verse"): the whole
    /// narration a Hisn dua sits in, the whole ayah a Quran dua quotes, the whole narration on the
    /// shelf a hadith dua quotes. Nil for a dua with nothing behind its citation.
    var sourceTarget: DuaSourceTarget? {
        if let narration { return .narration(narration) }
        switch source {
        case let .quran(reference, _)?: return .quran(reference: reference)
        case let .shelf(link, _, _)?: return .shelf(link: link, cite: displayReference ?? reference ?? "")
        case nil: return nil
        }
    }
    /// The app's own line about when or how often the dua is said ("Three times, morning and
    /// evening"), shown after the translation in parentheses. Kept apart from `translation` so a
    /// referenced dua's English stays exactly the shelf's or the Quran's words.
    var note: String? = nil

    /// A dua that is Quran: the words come from the Quran this app ships, never from a copy here.
    /// `translation` is Tilawa's own rendering where it has one, and nil where the reader's own
    /// translation is what the dua says.
    init(quran reference: String, words: ClosedRange<Int>? = nil, transliteration: String,
         translation: String? = nil, note: String? = nil) {
        self.init(arabicText: "", transliteration: transliteration, translation: translation ?? "",
                  reference: reference)
        source = .quran(reference: reference, words: words)
        self.note = note
    }

    /// A dua that is a narration on the app's own shelf. `cite` is the citation the row displays;
    /// the Arabic and the English are both the shelf's words, read by token range.
    init(hadith link: String, cite: String, arabic: ClosedRange<Int>, english: ClosedRange<Int>,
         transliteration: String, note: String? = nil) {
        self.init(hadith: link, cite: cite, arabic: [arabic], english: [english],
                  transliteration: transliteration, note: note)
    }

    /// The same, for a dua the narration interrupts (a narrator's "I think he said" mid-dua).
    init(hadith link: String, cite: String, arabic: [ClosedRange<Int>], english: [ClosedRange<Int>],
         transliteration: String, note: String? = nil) {
        self.init(arabicText: "", transliteration: transliteration, translation: "", reference: cite)
        source = .shelf(link: link, arabic: arabic, english: english)
        self.note = note
    }


    /// The same dua with its referenced words filled in from the app's own Quran and shelf. Called
    /// off the main actor: reading a narration decompresses a block of its pack.
    func resolved() -> DuaItem {
        guard let source else { return self }
        var arabic = arabicText
        var english = translation
        switch source {
        case let .quran(reference, words):
            guard let parsed = QuranQuoteReference(reference), let text = QuranQuoteSource.resolve(parsed) else { return self }
            arabic = words.map { WordRange.words(text.arabic, $0) } ?? text.arabic
            if english.isEmpty { english = text.english }
        case let .shelf(link, arabicRanges, englishRanges):
            guard let parsed = HadithQuoteReference(link), let row = HadithQuoteSource.read(parsed) else { return self }
            // A dua is recited from the page: a narrator's aside in the middle of it ("or he said ...",
            // which the shelf sets between dashes) goes in parentheses, so the reader knows those
            // words are not theirs to say. The words themselves are the shelf's, untouched.
            arabic = WordRange.parenthesizingAsides(WordRange.words(row.arabic, arabicRanges))
            english = englishRanges.map { WordRange.tidiedSentence(WordRange.words(row.text, $0)) }
                .filter { !$0.isEmpty }
                .joined(separator: " \u{2026} ")
        }
        if let note, !english.isEmpty { english += " (\(note))" }
        var filled = DuaItem(arabicText: arabic, transliteration: transliteration, translation: english,
                             reference: reference)
        filled.audioURL = audioURL
        filled.narration = narration
        filled.identity = id       // the id the unresolved item had, so rows and search keys hold
        filled.source = source      // the note is in `translation` now, so `filled.note` stays nil
        return filled
    }

    /// The citation as the reader sees it. `reference` stays the English it is stored as (it is part
    /// of the row's id, its search text and the on-device model's provenance); the Arabic interface
    /// shows a Quran reference in its own digits, and a single narration ("Sahih Muslim 2739") under
    /// the book's Arabic title. A citation carrying a grading or a second source reads as written.
    var displayReference: String? {
        guard let reference else { return nil }
        switch source {
        case .quran?:
            return reference.localizedDigits
        case let .shelf(link, _, _)?:
            #if os(iOS) && HAS_HADITH
            guard !reference.contains(";"), let slug = link.split(separator: ":").first else { return reference }
            return HadithCatalogBook.displayReference(stored: reference, slug: String(slug))
            #else
            _ = link
            return reference
            #endif
        case nil:
            return reference
        }
    }

    /// The value a `dua=` link carries (AppLink.swift): a Hisn al-Muslim entry's own id ("hisn-12"),
    /// or the transliteration as a slug, cut at a word within 48 letters
    /// ("allahumma-inni-as-aluka-al-afiyah"). A public key once shared: a respelt transliteration
    /// sends its old links to the Dua page itself instead of the dua. Nil for a dua with neither.
    var linkKey: String? {
        // Filled in, a referenced dua holds the row's own id as its identity (`resolved()`). That is no
        // name for a link: its key stays the one it had before its words were read.
        if let identity, source == nil || identity != referencedID {
            // A link carries letters, digits and - _ . only: "rabbana-2:201" travels as "rabbana-2-201".
            return String(identity.lowercased().unicodeScalars.map { scalar -> Character in
                let plain = scalar.isASCII && (scalar.properties.isAlphabetic || ("0"..."9").contains(Character(scalar)))
                return plain || scalar == "-" || scalar == "_" || scalar == "." ? Character(scalar) : "-"
            })
        }
        let slug = Self.linkSlug(transliteration)
        return slug.isEmpty ? nil : slug
    }

    static func linkSlug(_ text: String) -> String {
        let folded = text.foldedForLatinSearch
        var slug = ""
        var pendingHyphen = false
        for scalar in folded.unicodeScalars {
            if scalar.isASCII, scalar.properties.isAlphabetic || ("0"..."9").contains(Character(scalar)) {
                if pendingHyphen, !slug.isEmpty { slug.append("-") }
                slug.unicodeScalars.append(scalar)
                pendingHyphen = false
            } else {
                pendingHyphen = true
            }
        }
        guard slug.count > 48 else { return slug }
        let cut = slug.prefix(48)
        if let lastHyphen = cut.lastIndex(of: "-"), slug[slug.index(slug.startIndex, offsetBy: 48)] != "-" {
            return String(cut[..<lastHyphen])
        }
        return String(cut)
    }

    private var referencedID: String { "\(reference ?? "")-\(transliteration)" }

    /// Stable whether or not the words have been filled in: a reference names itself by its
    /// reference and transliteration, never by text that arrives later.
    var id: String {
        if let identity { return identity }
        if source != nil { return referencedID }
        return "\(reference ?? transliteration)-\(arabicText)"
    }
}

/// The whole text behind a Hisn al-Muslim dua's citation: the narration the book gives it in (where the
/// row shows only the words said, `Scripts/hisn_dua_words.py`), or the entry as the book has it.
struct DuaNarration: Equatable, Sendable {
    let arabic: String
    let transliteration: String
    let translation: String
    let reference: String
    /// The book's own line on its virtue, where it has one.
    let benefits: String
    /// True where the row shows a part of this text: the sheet then says it is the whole narration.
    let isExcerpt: Bool
    /// The narration on the app's own shelf the dua stands in, and its graders' verdicts.
    var shelf: String? = nil
    var grades: [DuaGrade] = []
}

/// One scholar's verdict on the narration a dua stands in, as the hadith packs write it.
struct DuaGrade: Equatable, Sendable {
    let name: String
    let grade: String
}

/// What a dua's citation opens (`DuaItem.sourceTarget`, `DuaSourceSheet`).
enum DuaSourceTarget: Equatable, Sendable {
    case narration(DuaNarration)
    /// "2:201", as the dua cites it.
    case quran(reference: String)
    /// "bukhari:6306", and the citation as the row shows it.
    case shelf(link: String, cite: String)
}

struct DuaCollection: Identifiable, Sendable {
    /// English DATA, like `subtitle`: the id, the resume key, the search text, the Ask AI match and
    /// source line all read it. Screens show `displayTitle`.
    let title: String
    let subtitle: String
    let systemImage: String
    let introductionTitle: String
    let introduction: String
    let items: [DuaItem]
    /// The title in the reader's language when the source carries one (Hisn al-Muslim's own Arabic
    /// chapter titles); nil looks `title` up in the catalog.
    var localTitle: String? = nil
    /// The Hisn al-Muslim chapter (situation) this page is, by its id ("hisn-category-1"): its page
    /// reads like a hadith chapter, numbered, with the chapters before and after it a tap away.
    var hisnChapterID: String? = nil
    /// The Fortress of the Muslim shelf this page is, by the shelf's own id; nil for every other collection.
    var hisnShelfID: String? = nil

    /// The title, as it always was, so the place a session was left at is still found. One case differs
    /// (2026-12-25): a Fortress shelf named like one of the Dua page's own collections ("Travel") is not
    /// that collection. With one id between them the shelf's page swapped itself for the Dua page's copy
    /// (`DuaCollectionView.current`), so the tile promising eleven travel duas opened six others, and the
    /// shelf's own could not be reached from it.
    var id: String {
        if let hisnShelfID, DuaLibrary.authoredTitles.contains(title) { return "hisn-shelf-" + hisnShelfID }
        return title
    }

    /// The title as the screens show it.
    var displayTitle: String { localTitle ?? title.localizedDisplay }

    /// The collection with every referenced dua's words filled in from the app's own Quran and shelf.
    func resolved() -> DuaCollection {
        DuaCollection(title: title, subtitle: subtitle, systemImage: systemImage,
                      introductionTitle: introductionTitle, introduction: introduction,
                      items: items.map { $0.resolved() }, localTitle: localTitle, hisnChapterID: hisnChapterID,
                      hisnShelfID: hisnShelfID)
    }
}

/// Fills the Dua screen's referenced duas with their words, once, off the main thread.
///
/// The collections below are written as references (`DuaItem(quran:)`, `DuaItem(hadith:)`): the dua
/// screen carries no copy of an ayah or of a narration the app already ships. Resolving them reads
/// `QuranData` and decompresses a block of a hadith pack, so it happens in one detached pass and the
/// filled collections are published; until it finishes (a moment on a cold launch, nothing at all
/// once the Quran is warm) the screen shows the same rows with their words still empty.
@MainActor
final class DuaLibrary: ObservableObject {
    static let shared = DuaLibrary()

    /// The collections as the screen shows them: the authored ones until the referenced words land.
    @Published private(set) var collections: [DuaCollection]
    /// One flat list across the collections, in the collections' own order.
    @Published private(set) var allItems: [DuaItem]

    private var resolving: Task<Void, Never>?
    private var resolvedSaheeh: Bool?

    private init(_ source: [DuaCollection] = DuaLibrary.authored) {
        collections = source
        allItems = source.flatMap(\.items)
    }

    /// The collections exactly as written: the source of truth for ids and ordering.
    ///
    /// `nonisolated` because it is read from off the main actor (the detached pass that resolves the
    /// referenced duas) and from a nonisolated static (`DuaView.collection(of:)`). That is safe here
    /// and not merely silenced: this is a `let` of immutable value types, written once at first use
    /// and never mutated, so there is nothing to race. Without it this is a warning today and an
    /// error under the Swift 6 language mode. Both types are `Sendable` (plain values), so this is
    /// a plain `nonisolated`, checked by the compiler rather than asserted.
    nonisolated static let authored: [DuaCollection] = [
        DuaCollections.common,
        DuaCollections.morningEvening,
        DuaCollections.sleepWaking,
        DuaCollections.distress,
        DuaCollections.travel,
        DuaCollections.homeMosque,
        DuaCollections.foodDrink,
        DuaCollections.forgiveness,
        DuaCollections.prophets,
        DuaCollections.rabbana,
    ]

    /// The authored collections' titles, which are their ids (`DuaCollection.id`).
    nonisolated static let authoredTitles = Set(authored.map(\.title))

    #if os(watchOS) || !HAS_HADITH
    private static var firstNarration: String? {
        for item in authored.flatMap(\.items) {
            if case let .shelf(link, _, _)? = item.source { return link }
        }
        return nil
    }
    #endif

    /// Resolve once, and again when the reader has taken another translation of the Quran. Safe to call
    /// from every appearance: a second call while one is in flight, or after one finished, does nothing.
    func load() {
        let saheeh = QuranQuoteSource.readsSaheeh
        guard resolving == nil || resolvedSaheeh != saheeh else { return }
        resolvedSaheeh = saheeh
        resolving = Task { @MainActor [weak self] in
            // The Quran text is what most of these duas are; wait for it rather than resolve to
            // nothing. (Already loaded on any launch that has shown the Quran tab: returns at once.)
            await QuranQuoteSource.waitUntilReady()
            #if os(watchOS) || !HAS_HADITH
            // The narrations are one packed file here: unpacked off the main actor on this first ask, so
            // the pass below only looks them up.
            if let link = DuaLibrary.firstNarration, let reference = HadithQuoteReference(link) {
                _ = await HadithQuoteSource.resolve(reference)
            }
            #else
            // The narrations come out of the books' packed blocks (about fifty, in some twenty blocks of
            // five books): read off the main actor first, so the pass below only looks them up. Every
            // block was unpacked on the main thread as the page opened (2026-12-26).
            await Task.detached(priority: .userInitiated) {
                for case let .shelf(link, _, _)? in DuaLibrary.authored.flatMap(\.items).map(\.source) {
                    if let reference = HadithQuoteReference(link) { _ = HadithQuoteSource.read(reference) }
                }
            }.value
            #endif
            // On the main actor: the resolution reads `QuranData`'s arrays and Settings, which the
            // main actor reassigns, and a detached read of them raced those writes (Quality Guide
            // C5). It is a few dozen dictionary lookups, not worth a thread.
            let filled = DuaLibrary.authored.map { $0.resolved() }
            guard let self else { return }
            self.collections = filled
            self.allItems = filled.flatMap(\.items)
            #if os(iOS)
            DuaSearch.forget()
            #endif
        }
    }

    /// The collections with every referenced dua's words in them.
    func loaded() async -> [DuaCollection] {
        load()
        await resolving?.value
        return collections
    }
}

struct DuaView: View {
    private let settings = Settings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @State private var searchText = ""
    #if os(iOS)
    /// The "About" card's single open door (one @State + one destination on the List:
    /// every chip lives in the SAME List row, and two links in one row both fire).
    @State private var aboutDoor: SignsAboutDoor?
    /// The Dua of the Day card's two doors (the Today pill, "More duas for this situation"): one
    /// state and one destination on the List. Two links in the card's one row both fired on any tap,
    /// and Back revealed the second screen (Quality Guide G1).
    @State private var hisnCardDoor: HisnDuaCardDoor?
    #endif
    #if os(iOS)
    /// Hisn al-Muslim, loaded off the main thread for the front page's dua of the day.
    @State private var hisnLibrary: HisnDuasStore.Library?
    /// The dua of the day is worked out in the body: observed, so the card turns with the day while the page
    /// is open (2026-12-26).
    @ObservedObject private var day = DailyTurn.shared
    #if DEBUG
    /// "-openHisnLibrary": push the Fortress at launch.
    @State private var debugOpenHisn = false
    #endif
    #endif
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// The collection row a result asked to scroll to ("Scroll To Collection"), consumed once the search clears.
    @State private var scrollTarget: String?
    #if os(iOS)
    /// The collections as tiles or as rows, as the Islam tab's resources are (Abu, 2026-11-26: "Support grid
    /// mode for dua and Hisn al Muslim"; 2026-12-26: one choice for a tab). The duas themselves are passages
    /// and stay rows in both.
    @AppStorage(Settings.islamGridKey) private var islamGridRaw = -1
    private var gridMode: Bool { islamGridRaw != 0 }
    #endif

    /// The collections with their referenced duas' words filled in (`DuaLibrary`). The screen reads
    /// them through the library, never from the authored literals, so a dua written as a reference
    /// shows the app's own text.
    @ObservedObject private var library = DuaLibrary.shared

    private var collections: [DuaCollection] { library.collections }

    private var normalizedQuery: String {
        searchText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .foldedForLatinSearch
    }

    /// Collection rows filter IN PLACE while searching, the reading lists' rule.
    private func filteredCollections(for normalizedQuery: String) -> [DuaCollection] {
        guard !normalizedQuery.isEmpty else { return collections }
        let spellings = RemembranceSearch.spellings(of: normalizedQuery)
        let matched = collections.filter { collection in
            ([collection.title, collection.subtitle] + Self.translatedNames(collection))
                .contains { RemembranceSearch.blob($0).containsAny(of: spellings) }
        }
        // The collection named for the query leads the ones whose subtitle mentions it.
        return SearchRank.sorted(matched, by: searchText) { [$0.title, $0.subtitle] + Self.translatedNames($0) }
    }

    /// The title and subtitle as a translated interface shows them, after the English, where they differ.
    private static func translatedNames(_ collection: DuaCollection) -> [String] {
        [collection.displayTitle, collection.subtitle.localizedDisplay]
            .filter { $0 != collection.title && $0 != collection.subtitle }
    }

    /// Every dua in EVERY collection matching the query - so a search here finds the supplication
    /// itself, not just the folder it lives in.
    private func matchingDuas(for normalizedQuery: String) -> [DuaItem] {
        guard !normalizedQuery.isEmpty else { return [] }
        let spellings = RemembranceSearch.spellings(of: normalizedQuery)
        let matched = collections.flatMap { collection in
            collection.items.filter { $0.searchBlob.containsAny(of: spellings) }
        }
        // Typed with tashkeel: the duas carrying the typed marks first (`TashkeelRank`). The typed text,
        // not the fold, which has dropped them.
        return TashkeelRank.sorted(matched, by: searchText) { [$0.arabicText] }
    }

    #if os(iOS)
    // AI (semantic) dua search - the hadith book search's exact grammar, over every dua in every
    // collection: on-device meaning matching over the English translations, shown automatically
    // above the keyword matches. No mode to enter; the section appears (with one-time build
    // progress the first time) whenever it can help.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var aiHits: [DuaItem] = []
    @State private var aiSearchTask: Task<Void, Never>?

    fileprivate static let semanticCorpusID = "duas-en"
    /// One flat list across the collections - the corpus rows, in a stable order.
    /// One flat list across the collections, in a stable order (the library's, resolved).
    static var allDuaItems: [DuaItem] { DuaLibrary.shared.allItems }

    /// True when the live query is one the semantic engine can answer (English text, long enough).
    private var aiQueryEligible: Bool {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return SemanticSearchEngine.isSupported
            && trimmed.count >= 3
            && !trimmed.containsArabicScript
    }

    fileprivate static func prepareSemanticCorpus(_ engine: SemanticSearchEngine) {
        guard SemanticSearchEngine.isSupported, !engine.isReady(semanticCorpusID) else { return }
        // The transliterated "title" plus the English text; the Arabic embeds to nothing anyway.
        let texts = allDuaItems.map { "\($0.transliteration) \($0.translation)" }
        // Keyed by the dua's own id, so index -> dua resolution survives any reorder of the source.
        let keys = allDuaItems.map(\.id)
        // v5 (2026-12-22): respelled with marks (Scripts/transliteration_marks.py), which the engine folds away
        // before it embeds a word, so an earlier build in Caches holds stale texts.
        engine.prepare(corpusID: semanticCorpusID, version: "v5-\(texts.count)", texts: texts, keys: keys)
    }

    private func prepareSemanticCorpus() {
        Self.prepareSemanticCorpus(semanticEngine)
    }

    private func runAISearch(query: String) {
        aiSearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SemanticSearchEngine.isSupported, trimmed.count >= 3, !trimmed.containsArabicScript else {
            if !aiHits.isEmpty { aiHits = [] }
            return
        }
        aiSearchTask = Task {
            // The duas' words first (2026-12-26): they are read off the main thread now, and an index made
            // before they land is kept on disk under the same version, without the meaning of any narrated dua.
            _ = await DuaLibrary.shared.loaded()
            guard !Task.isCancelled else { return }
            await MainActor.run { prepareSemanticCorpus() }
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            let results = await semanticEngine.search(corpusID: Self.semanticCorpusID, query: trimmed, limit: 10)
            guard !Task.isCancelled else { return }
            // Resolve through the corpus KEYS (the dua's id), falling back to position only for a
            // corpus persisted before keys existed.
            let keys = await MainActor.run { semanticEngine.corpus(Self.semanticCorpusID)?.itemKeys }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
                // Plain apply: an animated section insert racing another async apply is the
                // collection-view assertion crash the Quran search hit.
                aiHits = results.compactMap { result in
                    if let keys, keys.indices.contains(result.index) {
                        let key = keys[result.index]
                        return Self.allDuaItems.first(where: { $0.id == key })
                    }
                    return Self.allDuaItems.indices.contains(result.index) ? Self.allDuaItems[result.index] : nil
                }
            }
        }
    }

    // Ask AI: the on-device chat (`AskAIChatView`), opened from the ASK AI row above the matches
    // with the typed query as its first question - the Quran search's rule. Exists only on Apple
    // Intelligence devices (`OnDeviceAsk.isAvailable`).
    @State private var showAskAI = false
    /// The AI-vs-keyword segmented switch, shown only when BOTH result kinds exist. Reset to the
    /// AI list on every new query.
    @State private var showKeywordResults = false

    /// "ASK AI" with the sparkles glyph in the header gray, as the Quran search's `askAIHeader` draws it.
    private var askAIHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
            Text("ASK AI")

            Spacer()
        }
    }

    private var askPromptRow: some View {
        Button {
            settings.hapticFeedback()
            showAskAI = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.caption)

                Text("Ask AI about \u{201C}\(searchText.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}")
                    .font(.caption.weight(.semibold))

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundColor(settings.accentColor.color)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .contentSurface(clear: true, rectangle: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The ASK AI section: the one-tap row that opens the chat with the query as its first question.
    @ViewBuilder
    private func askAISection(hasResults: Bool) -> some View {
        if OnDeviceAsk.isAvailable {
            Section(header: askAIHeader) { askPromptRow }
        }
    }

    private var resultsPickerSection: some View {
        Section {
            Picker("Results", selection: $showKeywordResults) {
                Text("AI Results").tag(false)
                Text("Keyword Results").tag(true)
            }
            .pickerStyle(.segmented)
        }
    }

    /// The AI (semantic) matches for the live query, shown automatically: build progress the first
    /// time, then the ranked matches - the same rows the keyword matches use. Deliberately SILENT
    /// otherwise (Arabic query, build failed, no semantic matches): an automatic section must
    /// never nag.
    @ViewBuilder
    private var aiMatchesSection: some View {
        if aiQueryEligible {
            if semanticEngine.isReady(Self.semanticCorpusID) {
                if !aiHits.isEmpty {
                    Section {
                        ForEach(aiHits, id: \.id) { item in
                            AdhkarRow(
                                arabicText: item.arabicText,
                                transliteration: item.transliteration,
                                translation: item.translation,
                                useQuranicFont: settings.useFontArabic,
                                searchQuery: searchText,
                                speechEnabled: true,
                                source: item.displayReference,
                                sourceTarget: item.sourceTarget
                            )
                            .shared(item.linkKey.map { .dua($0) }, as: .dua)
                            .equatable()
                            .spokenRowWash(item.arabicText)
                        }
                    } header: {
                        SectionPillHeader(title: String(localized: "AI MATCHES"), count: aiHits.count, icon: "sparkles")
                    }
                }
            } else if !semanticEngine.failedCorpora.contains(Self.semanticCorpusID) {
                Section { AISearchStatusRow(corpusID: Self.semanticCorpusID, failed: false) }
            }
        }
    }
    #endif

    var body: some View {
        // One scan per body pass. As computed properties these were re-evaluated at every access
        // site (the section gate, the ForEach, the listen-all pill, and the count pill) - four full
        // walks over every dua in every collection on each search keystroke.
        let query = normalizedQuery
        let shownCollections = filteredCollections(for: query)
        let matching = matchingDuas(for: query)

        // Both result kinds landed: ONE segmented switch decides which list fills the page (the
        // hadith book search's rule). With only one kind present, no picker - it just shows.
        #if os(iOS)
        let showResultsPicker = !query.isEmpty && !aiHits.isEmpty && (!matching.isEmpty || !shownCollections.isEmpty)
        let keywordVisible = !showResultsPicker || showKeywordResults
        #else
        let keywordVisible = true
        #endif

        return ScrollViewReader { proxy in
        List {
            Group {
            if query.isEmpty {
            #if os(iOS)
            ResourceHeroSection(ResourceHero(
                eyebrow: String(localized: "SUPPLICATION"),
                systemImage: "text.book.closed.fill",
                headline: String(localized: "Call upon Me; I will respond to you."),
                source: String(localized: "Quran 40:60"),
                message: HisnDuasStore.isBundled
                    ? String(localized: "Short, daily supplications that keep your heart connected to Allah in every situation, each with its source, and the whole of Hisn al-Muslim beside them.")
                    : String(localized: "Short, daily supplications that keep your heart connected to Allah in every situation, each with its source."),
                stats: [
                    ResourceHeroStat("\(DuaLibrary.shared.allItems.count)".localizedDigits, String(localized: "duas")),
                    ResourceHeroStat("\(DuaLibrary.shared.collections.count)".localizedDigits, String(localized: "collections")),
                ] + (hisnLibrary.map { [ResourceHeroStat("\($0.entries.count)".localizedDigits, String(localized: "in Hisn al-Muslim"))] } ?? [])
            ) {
                DuaAnswerHoursArt()
            }.folding(.message).learnMore(proxy))

            InPicturesSection(warm: { await DuaPicturesView.warm() }) {
                NavigationLink(destination: LazyDestination { DuaPicturesView() }) {
                    PictureDoorLabel(title: String(localized: "Duas in Pictures"),
                                     caption: String(localized: "When a dua is answered, how one goes, and al-Fatihah answered ayah by ayah")) {
                        DuaRoadPlate()
                    }
                }
            }
            #endif

            #if os(iOS)
            // Hisn al-Muslim: the whole Fortress, and today's dua from it.
            if HisnDuasStore.isBundled {
                if let hisnLibrary, let today = HisnDuasStore.shared.duaOfTheDay() {
                    Section {
                        HisnDuaOfTheDayCard(entry: today, category: hisnLibrary.categories.first { $0.id == today.categoryID },
                                            library: hisnLibrary) { door in
                            // One door at a time: the About card's push is the List's other destination.
                            if aboutDoor == nil { hisnCardDoor = door }
                        }
                    }
                }
                // The two libraries DO overlap, and the footer says so rather than leaving a reader to
                // wonder why a dua they just read turns up again (Abu asked, 2026-09-19; measured:
                // about two thirds of the hadith-sourced duas in the collections below are also
                // somewhere in Hisn's 268). They are different cuts of the same sunnah, so the overlap
                // is not a defect: the collections are a short curated set arranged by SITUATION, and
                // Hisn is al-Qahtani's complete book arranged by his own 132 chapters, with audio.
                Section(header: SectionIconHeader(String(localized: "HISN AL-MUSLIM"), icon: "shield.lefthalf.filled"),
                        footer: Text("Many of the duas below also appear here. The collections are a short set for everyday situations; Hisn al-Muslim is the complete book, with its own chapters, references and recitations.")) {
                    NavigationLink(destination: LazyDestination { HisnDuaLibraryView() }) {
                        SettingsRowLabel(
                            title: String(localized: "Fortress of the Muslim"),
                            systemImage: "shield.lefthalf.filled",
                            subtitle: String(localized: "268 duas for 132 situations").localizedDigits,
                            accessory: AnyView(
                                Text(verbatim: "حِصنُ المُسلِمِ".shownTashkeel)
                                    .font(.custom(settings.nonQuranArabicFontName, size: 16))
                                    .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                                    .foregroundStyle(settings.accentColor.color)
                            )
                        )
                    }
                }
            }
            #endif
            }

            #if os(iOS)
            if !query.isEmpty {
                askAISection(hasResults: !aiHits.isEmpty || !matching.isEmpty || !shownCollections.isEmpty)
                if showResultsPicker { resultsPickerSection }
                // AI matches appear AUTOMATICALLY above the keyword results - no mode to enter.
                if !showResultsPicker || !showKeywordResults { aiMatchesSection }
            }
            #endif

            if keywordVisible {
                Section {
                    if shownCollections.isEmpty, matching.isEmpty {
                        #if os(iOS)
                        EmptyStateView(aiHits.isEmpty
                                       ? String(localized: "No duas match your search.")
                                       : String(localized: "No keyword matches; see the AI results above."),
                                       symbol: "magnifyingglass")
                        #else
                        EmptyStateView("No duas match your search.", symbol: "magnifyingglass")
                        #endif
                    }

                    #if os(iOS)
                    // Tiles while nothing is typed; a search filters ROWS in place, as search
                    // results are rows everywhere.
                    if gridMode, query.isEmpty {
                        collectionTiles(shownCollections)
                    } else {
                        collectionRows(shownCollections, query: query)
                    }
                    #else
                    collectionRows(shownCollections, query: query)
                    #endif
                } header: {
                    SectionPillHeader(title: String(localized: "DUA COLLECTIONS"), count: shownCollections.count, icon: "square.stack")
                }

            if !matching.isEmpty {
                Section {
                    // Keyed by the dua's own id, not position: positional identity meant a narrowing
                    // query reused row N's measured Arabic height for a DIFFERENT dua for a frame.
                    ForEach(matching, id: \.id) { item in
                        AdhkarRow(
                            arabicText: item.arabicText,
                            transliteration: item.transliteration,
                            translation: item.translation,
                            useQuranicFont: settings.useFontArabic,
                            searchQuery: searchText,
                            speechEnabled: true,
                            source: item.displayReference,
                            sourceTarget: item.sourceTarget,
                            onScrollTo: Self.collection(of: item).map { collection in
                                { scrollToCollection(collection) }
                            },
                            scrollLabel: String(localized: "Scroll To Collection")
                        )
                        #if os(iOS)
                        .shared(item.linkKey.map { .dua($0) }, as: .dua)
                        #endif
                        .equatable()
                        .spokenRowWash(item.arabicText)
                    }
                } header: {
                    SectionHeaderLine(String(localized: "MATCHING DUAS"), icon: "magnifyingglass") {
                        // Count pill first: it sits at the far left of every trailing cluster
                        // (the SectionPillHeader rule).
                        CountPill(count: matching.count)

                        ListenAllPill(texts: matching.map(\.arabicText))
                    }
                }
            }
            }

            if query.isEmpty {
            // The article kit's cards (Abu, 2026-10-03: "make it pretty like pillars and beliefs"): the
            // word and its root as an etymology card, the virtues as a lead and two quoted callouts.
            Section(header: SectionIconHeader(String(localized: "ETYMOLOGY"), icon: "character.book.closed")) {
                ArticleEtymologyCard("Dua", arabic: "دُعَاء", root: "د ع و", rootLatin: "d-ʿ-w",
                                     coreMeaning: String(localized: "to call, to invite, to summon"),
                                     text: String(localized: "Dua literally means calling out, especially calling upon Allah. In Islam it is not just asking for things; it is an act of worship, turning to Him with need, hope, fear, and love."))
                    .heroInfo()
            }

            Section(header: SectionIconHeader(String(localized: "VIRTUES OF DUA"), icon: "sparkles")) {
                ArticleLead(String(localized: "Dua is an act of worship and a direct connection with Allah. No sincere call is lost: it is answered soon, stored as reward in the Hereafter, or an equal harm is turned away by it."),
                            eyebrow: String(localized: "IN SHORT"))

                ArticleCallout(
                    bullets: [
                        String(localized: "And your Lord says, \"Call upon Me; I will respond to you.\" (Quran 40:60)"),
                        String(localized: "And when My servants ask you concerning Me, indeed I am near. I respond to the invocation of the supplicant when he calls upon Me. (Quran 2:186)"),
                        String(localized: "Is He [not best] who responds to the desperate one when he calls upon Him and removes evil and makes you inheritors of the earth? (Quran 27:62)")
                    ],
                    title: String(localized: "Quranic Promise"),
                    systemImage: "book.closed.fill"
                )
                .articleCardRow()

                ArticleCallout(
                    bullets: [
                        String(localized: "Dua is worship. (Abu Dawud 1479; Tirmidhi 3247, Sahih)"),
                        String(localized: "No Muslim supplicates, so long as it is not for sin or for severing kinship, but Allah gives him one of three: the answer is hastened, it is stored for him in the Hereafter, or an equivalent evil is turned away from him. (Musnad Ahmad 11133, hasan)")
                    ],
                    title: String(localized: "Prophetic Guidance"),
                    systemImage: "quote.bubble.fill"
                )
                .articleCardRow()
            }

                Section {
                    SpeechQualityHint()
                }
            }
                #if os(iOS)
                AboutSignsSection(heading: String(localized: "About Dua"),
                                  systemImage: "text.book.closed",
                                  doors: [.makeDua, .allah, .tawhid],
                                  openDoor: Binding(get: { aboutDoor },
                                                    set: { new in if new == nil || hisnCardDoor == nil { aboutDoor = new } }))
                #endif
            }
            .themedListRowBackground()
        }
        #if os(iOS)
        // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
        .collapseBarsOnScroll($barsCollapsed)
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it. With the bar first, the
        // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            // The Arabic face picker used to float here, above the search bar. One control on six
            // screens writing one `settings.islamArabicFace` is a SETTING, not a reading control: it
            // now lives once, in Settings -> Islam Settings -> Arabic Text (Abu, 2026-09-19).
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                SearchBarWithShare(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)),
                                   placeholder: String(localized: "Search duas"),
                                   share: PageShare(link: .resource("commonDuas"), title: String(localized: "Dua & Supplications")))
                    .minimizedBarStyle(barsCollapsed)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        #else
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search"))
        #endif
        #if os(watchOS)
        // The watch has no floating bottom bar to order against, so it is styled here.
        .applyConditionalListStyle()
        #endif
        .compactListSectionSpacing()
        #if os(iOS)
        .aboutSignsDestination($aboutDoor)
        .pushDestination(isPresented: Binding(get: { hisnCardDoor != nil }, set: { if !$0 { hisnCardDoor = nil } })) {
            switch hisnCardDoor {
            case .dailyHub: DailyHubView()
            case .collection(let collection): DuaCollectionView(collection: collection)
            case nil: EmptyView()
            }
        }
        #endif
        #if os(watchOS)
        .navigationTitle("Dua")
        #else
        .navigationTitle("Dua & Supplications")
        #endif
        #if os(iOS)
        .islamSettingsToolbar()
        .task {
            // The referenced duas' words, from the app's own Quran and hadith shelf.
            library.load()
            guard hisnLibrary == nil, HisnDuasStore.isBundled else { return }
            hisnLibrary = await Task.detached(priority: .userInitiated) { HisnDuasStore.shared.loaded() }.value
        }
        #if DEBUG
        .debugPushDestination(isPresented: $debugOpenHisn) { HisnDuaLibraryView() }
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-openHisnLibrary") else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { debugOpenHisn = true }
        }
        #endif
        .onChange(of: searchText) { text in
            // A new query starts back on the AI list.
            showKeywordResults = false
            runAISearch(query: text)
        }
        .sheet(isPresented: $showAskAI) {
            if #available(iOS 16.0, *) {
                AskAIChatSheet(initialQuestion: searchText)
            }
        }
        // The one-time vector build finishing mid-query: surface the results without another keystroke.
        .onChange(of: semanticEngine.readyCorpora) { ready in
            guard ready.contains(Self.semanticCorpusID) else { return }
            runAISearch(query: searchText)
        }
        #else
        // The watch reads the same referenced duas, so it asks for their words too. It never did: the call
        // above is the phone's, and every dua that cites an ayah or a narration showed only its
        // transliteration there (2026-12-15).
        .task { library.load() }
        #endif
        .onDisappear { DuaVoices.stop() }
        .onChange(of: scrollTarget) { target in
            guard let target else { return }
            // The search rows are still animating out; scroll once the collection rows are back.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation { proxy.scrollTo(target, anchor: .top) }
                // Spent, so asking for the same one again scrolls again.
                scrollTarget = nil
            }
        }
        }
    }

    /// The collections as the door rows they have always been.
    @ViewBuilder
    private func collectionRows(_ shown: [DuaCollection], query: String) -> some View {
        ForEach(shown) { collection in
            NavigationLink {
                LazyDestination {
                    DuaCollectionView(collection: collection)
                }
            } label: {
                // The app's door row: an accent chip for the icon, the title and its
                // subtitle, and the collection's size as the count pill every counted row
                // wears - so the shelf reads as a set of books rather than a plain menu.
                // Title and subtitle are the collection's English DATA (its id, its search
                // text, the on-device model's source line): translated here only.
                SettingsRowLabel(
                    title: collection.displayTitle,
                    systemImage: collection.systemImage,
                    subtitle: collection.subtitle.localizedDisplay,
                    // Its own width, always: beside a two-line caption the row squeezed the
                    // pill until a two-figure count stood one figure over the other ("1 / 1").
                    accessory: AnyView(CountPill(count: collection.items.count, inRow: true).fixedSize()),
                    subtitleLineLimit: 2
                )
            }
            .id(Self.collectionRowID(collection))
            #if os(iOS)
            .contextMenu {
                Text(collection.displayTitle)
                    .foregroundStyle(.secondary)

                if !query.isEmpty {
                    Button {
                        settings.hapticFeedback()
                        scrollToCollection(collection)
                    } label: {
                        Label("Scroll To Collection", systemImage: "arrow.down.circle")
                    }
                }

                Button {
                    settings.hapticFeedback()
                    AppClipboard.copy(collection.displayTitle)
                } label: {
                    Label("Copy Title", systemImage: "doc.on.doc")
                }
            }
            .swipeActions(edge: .leading) {
                if !query.isEmpty { ScrollDownButton { scrollToCollection(collection) } }
            }
            #endif
        }
    }

    #if os(iOS)
    /// The collection grid's columns on a phone, and on a wide page: the ten collections in two full rows.
    private static let collectionGridColumns = 2
    private static let collectionWideColumns = WideColumns(5, tile: 140)
    private static var collectionGridChunk: Int { tileGridChunk(columns: collectionGridColumns, wide: collectionWideColumns.count) }

    /// A collection grid row's id: the index of its first tile.
    private static func collectionGridRowID(_ start: Int) -> String { "collection_row_\(start)" }

    /// The collections as tiles, one grid row per List row (`tileGridChunk`), each with an id
    /// "Scroll To Collection" can land on. A tile pushes through the screen's one door state: a link
    /// per tile would push every tile of its row at once.
    @ViewBuilder
    private func collectionTiles(_ shown: [DuaCollection]) -> some View {
        let chunk = Self.collectionGridChunk
        ForEach(Array(stride(from: 0, to: shown.count, by: chunk)), id: \.self) { start in
            SummaryTileGrid(columns: Self.collectionGridColumns, wide: Self.collectionWideColumns) {
                ForEach(shown[start..<min(start + chunk, shown.count)]) { collection in
                    DuaShelfTile(title: collection.displayTitle,
                                 systemImage: collection.systemImage,
                                 caption: collection.subtitle.localizedDisplay,
                                 count: collection.items.count,
                                 scene: DuaScenes.titled[collection.title]) {
                        // One door at a time: the About card's push is the List's other destination.
                        if aboutDoor == nil, hisnCardDoor == nil { hisnCardDoor = .collection(collection) }
                    }
                }
            }
            .tileGridChunkRow(start: start, count: shown.count, chunk: chunk)
            .id(Self.collectionGridRowID(start))
        }
    }
    #endif

    /// The row id of a collection in the root list.
    private static func collectionRowID(_ collection: DuaCollection) -> String { "collection_\(collection.id)" }

    /// The collection a dua belongs to - a matching dua's home on this screen, since the duas
    /// themselves are listed only inside their collections.
    private static func collection(of item: DuaItem) -> DuaCollection? {
        // Membership is by id, and a referenced dua's id does not change when its words arrive, so
        // the authored collections answer this without waiting for the library to resolve.
        DuaLibrary.authored.first { $0.items.contains { $0.id == item.id } }
    }

    private func scrollToCollection(_ collection: DuaCollection) {
        withAnimation { searchText = "" }
        #if os(iOS)
        // With the search cleared the collections are tiles again in grid mode: land on the grid
        // row that holds this one.
        if gridMode, let index = collections.firstIndex(where: { $0.id == collection.id }) {
            let chunk = Self.collectionGridChunk
            scrollTarget = Self.collectionGridRowID(index - index % chunk)
            return
        }
        #endif
        scrollTarget = Self.collectionRowID(collection)
    }
}

/// What a page of duas silences as it goes, or as another chapter takes its place: the voice reading aloud and
/// the recorded recitation, which played on with no control in sight (2026-12-25).
@MainActor
enum DuaVoices {
    static func stop() {
        ArabicSpeech.shared.stop()
        #if os(iOS)
        HisnDuaPlayer.shared.stop()
        #endif
    }
}

/// Internal, not private: the Today screen (DailyHub.swift) opens the Dua of the Day's category here.
#if os(iOS)
private extension DuaCollection {
    /// The whole collection as text, each dua as the page draws it: the Arabic, its meaning, its source.
    var shareText: String {
        ([displayTitle] + items.map { item in
            [item.arabicText, item.translation, item.displayReference].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
        }).joined(separator: "\n\n")
    }
}
#endif

struct DuaCollectionView: View {
    private let settings = Settings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @Environment(\.appearance) private var appearance
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @State private var searchText = ""
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// The dua a result asked to scroll to ("Scroll To Dua"), consumed once the search clears.
    @State private var scrollTarget: String?
    /// The chapter a Previous / Next swapped in, in place, as a hadith chapter's pair does. Nil shows
    /// the one the page opened on, which keeps following `collection`: the Dua screen hands this page
    /// its collection again once the referenced words have been filled in.
    @State private var swapped: DuaCollection?

    let collection: DuaCollection
    /// The dua the page opens on, by its id: a search result's. Spent once it has landed.
    @State private var opening: String?

    init(collection: DuaCollection, opening: String? = nil) {
        self.collection = collection
        _opening = State(initialValue: opening)
    }

    /// The collection on screen: the library's copy where it has one, whose referenced words land a moment
    /// after the Dua screen first opens. The watch never hands a pushed page its collection again, so a
    /// collection opened in that moment kept the empty copy: no Arabic and no meaning, only the
    /// transliteration (2026-12-15).
    private var current: DuaCollection {
        // Only the Dua page's own collections have a copy in the library: a Fortress chapter or shelf is
        // itself, whatever it is called.
        let ownCopy = collection.hisnChapterID == nil && collection.hisnShelfID == nil
            ? library.collections.first { $0.id == collection.id } : nil
        return swapped ?? ownCopy ?? collection
    }

    @ObservedObject private var library = DuaLibrary.shared

    /// The Previous / Next pair above the first dua, where a swap lands.
    private static let topID = "dua-collection-top"

    #if os(iOS)
    // The root Dua screen's AI search, scoped to this collection: same "duas-en" corpus (one vector
    // cache), hits filtered to the collection's own items.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var aiHits: [DuaItem] = []
    @State private var aiSearchTask: Task<Void, Never>?

    private func runAISearch(query: String) {
        aiSearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SemanticSearchEngine.isSupported, trimmed.count >= 3, !trimmed.containsArabicScript else {
            if !aiHits.isEmpty { aiHits = [] }
            return
        }
        aiSearchTask = Task {
            // As on the Dua page (2026-12-26): never an index of duas whose words have not landed.
            _ = await DuaLibrary.shared.loaded()
            guard !Task.isCancelled else { return }
            await MainActor.run { DuaView.prepareSemanticCorpus(semanticEngine) }
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            let results = await semanticEngine.search(corpusID: DuaView.semanticCorpusID, query: trimmed, limit: 24)
            guard !Task.isCancelled else { return }
            let keys = await MainActor.run { semanticEngine.corpus(DuaView.semanticCorpusID)?.itemKeys }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
                let byID = Dictionary(current.items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                aiHits = results.compactMap { result -> DuaItem? in
                    if let keys, keys.indices.contains(result.index) { return byID[keys[result.index]] }
                    guard DuaView.allDuaItems.indices.contains(result.index) else { return nil }
                    return byID[DuaView.allDuaItems[result.index].id]
                }
                .prefix(8).map { $0 }
            }
        }
    }

    /// Where a Hisn al-Muslim chapter stands in the book. Nil on every other collection.
    private struct HisnPlace {
        let category: HisnDuasStore.Category
        /// al-Qahtani's number for the chapter (its place, should a number ever be missing).
        let number: Int
        let total: Int
        let previous: HisnDuasStore.Category?
        let next: HisnDuasStore.Category?
    }

    private var hisnPlace: HisnPlace? {
        guard let id = current.hisnChapterID, let library = HisnDuasStore.shared.libraryIfLoaded,
              let index = library.categories.firstIndex(where: { $0.id == id }) else { return nil }
        let categories = library.categories
        return HisnPlace(category: categories[index],
                         number: Int(categories[index].number) ?? index + 1,
                         total: categories.count,
                         previous: index > 0 ? categories[index - 1] : nil,
                         next: index + 1 < categories.count ? categories[index + 1] : nil)
    }
    #endif

    var body: some View {
        let current = self.current
        // Fold the query and filter ONCE per body pass: matching used to be re-decided per item at
        // two sites (the rows and the header's count/listen pills), re-folding the query inside
        // every single per-item check.
        let query = searchText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .foldedForLatinSearch
        let spellings = RemembranceSearch.spellings(of: query)
        let shown = query.isEmpty
            ? current.items
            : current.items.filter { $0.searchBlob.containsAny(of: spellings) }
        // A card's place is its place on the page, searching or not (a hadith card's "3 of 51").
        let places = Dictionary(current.items.enumerated().map { ($1.id, $0 + 1) }, uniquingKeysWith: { first, _ in first })
        #if os(iOS)
        let place = hisnPlace
        #endif

        return ScrollViewReader { proxy in
        List {
            Group {
            #if os(iOS)
            // A Hisn al-Muslim chapter reads like a hadith chapter: the chapters on either side at the
            // top and at the foot, every dua its own card, numbered as the book numbers it.
            if query.isEmpty, let place {
                Section { hisnChapterNavPair(place, proxy: proxy) }
                    .id(Self.topID)
            }
            // The place or the thing these duas are said at, with the chapter's Arabic title on it.
            if query.isEmpty, let scene = DuaScenes.scene(for: current) {
                Section {
                    SceneBanner(scene: scene, title: bannerTitle(current), isArabic: current.subtitle.containsArabicScript)
                        .articleCardRow()
                }
            }
            // Above the introduction, and only when not searching: a search is a lookup, and the last
            // thing a lookup wants is an invitation to start a twelve-step walkthrough.
            if query.isEmpty, !current.items.isEmpty {
                Section {
                    DuaSessionStartButton(collection: current)
                }
            }
            // A chapter's page opens on its duas: its introduction only said its title and count again.
            if place == nil {
                introductionSection(current)
            }
            if !query.isEmpty, !aiHits.isEmpty {
                duaCards(aiHits, header: SectionPillHeader(title: String(localized: "AI MATCHES"), count: aiHits.count, icon: "sparkles"),
                         places: places, total: current.items.count, scrollable: false)
            }
            duaCards(shown, header: duasHeader(shown, place: place), places: places, total: current.items.count,
                     scrollable: true, searching: !query.isEmpty)
            if query.isEmpty, let place, !shown.isEmpty {
                Section { hisnChapterNavPair(place, proxy: proxy) }
            }
            #else
            // The duas first; what the collection is about closes the page.
            duaCards(shown, header: duasHeader(shown), places: places, total: current.items.count,
                     scrollable: true, searching: !query.isEmpty)
            if query.isEmpty { introductionSection(current) }
            #endif
            }
            .themedListRowBackground()
        }
        #if os(iOS)
        .onChange(of: searchText) { text in
            runAISearch(query: text)
        }
        .onChange(of: semanticEngine.readyCorpora) { ready in
            guard ready.contains(DuaView.semanticCorpusID), !searchText.isEmpty else { return }
            runAISearch(query: searchText)
        }
        #endif
        #if os(iOS)
        // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
        .collapseBarsOnScroll($barsCollapsed)
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it. With the bar first, the
        // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            // The Arabic face picker used to float here, above the search bar. One control on six
            // screens writing one `settings.islamArabicFace` is a SETTING, not a reading control: it
            // now lives once, in Settings -> Islam Settings -> Arabic Text (Abu, 2026-09-19).
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                SearchBarWithShare(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)),
                                   placeholder: String(localized: "Search \(current.displayTitle)"),
                                   share: PageShare(link: .resource("commonDuas"), title: String(localized: "Dua & Supplications"),
                                                    text: { [current] in current.shareText }))
                    .minimizedBarStyle(barsCollapsed)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        #else
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search"))
        #endif
        #if os(watchOS)
        // The watch has no floating bottom bar to order against, so it is styled here.
        .applyConditionalListStyle()
        #endif
        .compactListSectionSpacing()
        .islamPageBar()
        .navigationTitle(current.displayTitle)
        .onDisappear { DuaVoices.stop() }
        .onAppear {
            guard let dua = opening else { return }
            opening = nil
            // Under the push: the page arrives already on its dua.
            DispatchQueue.main.async { proxy.scrollTo(dua, anchor: .top) }
        }
        #if DEBUG
        // `-scrollToDua <index>`: scrolls to the collection's dua at that place (from 0), for
        // screenshots below the fold.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            guard let at = args.firstIndex(of: "-scrollToDua"), args.indices.contains(at + 1),
                  let index = Int(args[at + 1]), collection.items.indices.contains(index) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { scrollTarget = collection.items[index].id }
        }
        #endif
        .onChange(of: scrollTarget) { target in
            guard let target else { return }
            // The filtered rows are still animating out; scroll once the whole collection is back.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation { proxy.scrollTo(target, anchor: .top) }
                // Spent, so asking for the same dua again scrolls again.
                scrollTarget = nil
            }
        }
        }
    }

    private func introductionSection(_ collection: DuaCollection) -> some View {
        // "ABOUT", not the collection's own name again - the navigation title directly above already says
        // "Sleep & Waking"; a header shouting "SLEEP & WAKING DUAS" right under it was saying it twice.
        Section(header: SectionIconHeader(String(localized: "ABOUT"), icon: "info.circle")) {
            ArticleLead(collection.introduction, eyebrow: String(localized: "IN SHORT"))
        }
    }

    /// Every dua in a card of its own, as every hadith of a chapter is (Abu, 2026-12-13: "hisn Muslim
    /// chapters look so chopped make it more like Hadith chapters"). They used to share one card,
    /// split by hairlines, with each recitation in a strip of its own between two duas. The header
    /// rides on the first card's Section: an empty Section of its own would open a gap under it.
    /// The branch is round the Section, never round the row (memory: list rows must be one view).
    @ViewBuilder
    private func duaCards<Header: View>(_ items: [DuaItem], header: Header, places: [String: Int], total: Int,
                                        scrollable: Bool, searching: Bool = false) -> some View {
        if items.isEmpty {
            Section(header: header) {
                if searching {
                    EmptyStateView("No duas match your search.", symbol: "magnifyingglass")
                }
            }
        } else {
            let first = items[0].id
            // Identified by the dua's own id: what "Scroll To Dua" hands the scroll proxy.
            ForEach(items, id: \.id) { item in
                if item.id == first {
                    Section(header: header) {
                        duaCard(item, place: places[item.id], total: total, scrollable: scrollable, searching: searching)
                    }
                    .readerSectionSpacing(compact: false)
                } else {
                    Section {
                        duaCard(item, place: places[item.id], total: total, scrollable: scrollable, searching: searching)
                    }
                    .readerSectionSpacing(compact: false)
                }
            }
        }
    }

    private func duaCard(_ item: DuaItem, place: Int?, total: Int, scrollable: Bool, searching: Bool) -> some View {
        // Duas are always trailing, however short. They are quoted Quran, and a line of Quran
        // should sit where Arabic prose sits - not flush left like a UI label. (Dhikr keeps the
        // measured behavior: leading while it fits on one line, trailing once it wraps.)
        AdhkarRow(
            arabicText: item.arabicText,
            transliteration: item.transliteration,
            translation: item.translation,
            useQuranicFont: settings.useFontArabic,
            searchQuery: searchText,
            speechEnabled: true,
            // A Hisn dua's card carries its repeat count as a capsule, so its citation is the reference alone.
            source: item.bookNumber != nil ? item.cardReference : item.displayReference,
            badges: item.bookNumber.map {
                DuaCardBadges(number: $0, position: place ?? 1, count: total, repeatCount: item.repeatCount)
            },
            recitation: item.audioURL,
            sourceTarget: item.sourceTarget,
            grades: item.grades,
            rowID: scrollable ? item.id : nil,
            // Only while searching: with the whole collection showing, the row is already where it lives.
            onScrollTo: (searching && scrollable) ? {
                withAnimation { searchText = "" }
                scrollTarget = item.id
            } : nil,
            scrollLabel: String(localized: "Scroll To Dua")
        )
        #if os(iOS)
        .shared(item.linkKey.map { .dua($0) }, as: .dua)
        #endif
        .equatable()
        // On the row, where the List holds it.
        .spokenRowWash(item.arabicText)
    }

    #if os(iOS)
    /// The words on the page's picture: a Hisn al-Muslim chapter's or shelf's own Arabic title, a collection's
    /// line, and nothing in the Arabic interface where the page is already named in Arabic.
    private func bannerTitle(_ collection: DuaCollection) -> String? {
        let line = collection.subtitle.containsArabicScript ? appearance.tashkeel(collection.subtitle) : collection.subtitle.localizedDisplay
        return line.isEmpty || line == collection.displayTitle ? nil : line
    }

    /// The section header over the first card: "SUPPLICATIONS" with its count and Listen All, and on a
    /// Hisn al-Muslim chapter its place, "CHAPTER 1 OF 132", as a hadith chapter names its own.
    private func duasHeader(_ shown: [DuaItem], place: HisnPlace?) -> some View {
        duasHeaderLine(shown, title: place.map { Text("Chapter \($0.number) of \($0.total)") } ?? Text("SUPPLICATIONS"))
    }
    #else
    private func duasHeader(_ shown: [DuaItem]) -> some View {
        HStack(spacing: 5) {
            SectionIconHeader(String(localized: "SUPPLICATIONS"), icon: nil)
                .layoutPriority(1)

            Spacer(minLength: 0)

            CountPill(count: shown.count)

            ListenAllPill(texts: shown.map(\.arabicText))
        }
    }
    #endif

    #if os(iOS)
    /// The title with the count pill the Quran and Arabic screens put on their section headers.
    /// While searching, the pill counts the matches instead.
    private func duasHeaderLine(_ shown: [DuaItem], title: Text) -> some View {
        HStack(spacing: 8) {
            title
                .textCase(.uppercase)

            Spacer()

            // Count pill first (the SectionPillHeader rule); the pill plays every dua shown, in order.
            CountPill(count: shown.count)

            ListenAllPill(texts: shown.map(\.arabicText))
        }
    }

    /// The hadith chapter's Previous | Next pair (and the surah reader's): both slots always shown,
    /// the dead end dimmed and named, the chevron in a soft accent disc. A tap swaps the chapter in
    /// place and lands at the top of the new one.
    private func hisnChapterNavPair(_ place: HisnPlace, proxy: ScrollViewProxy) -> some View {
        HStack(spacing: 10) {
            hisnNavButton(title: String(localized: "Previous"), target: place.previous,
                          endNote: String(localized: "First Chapter"), systemImage: "chevron.backward", trailing: false, proxy: proxy)
            hisnNavButton(title: String(localized: "Next"), target: place.next,
                          endNote: String(localized: "Last Chapter"), systemImage: "chevron.forward", trailing: true, proxy: proxy)
        }
    }

    private func hisnNavButton(title: String, target: HisnDuasStore.Category?, endNote: String,
                               systemImage: String, trailing: Bool, proxy: ScrollViewProxy) -> some View {
        let enabled = target != nil
        let subtitle = target.map { "\($0.number.localizedDigits). \($0.displayLabel)" } ?? endNote
        return Button {
            guard let target, let library = HisnDuasStore.shared.libraryIfLoaded else { return }
            settings.hapticFeedback()
            DuaVoices.stop()
            searchText = ""
            swapped = HisnDuaLibraryView.collection(for: target, library: library)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation { proxy.scrollTo(Self.topID, anchor: .top) }
            }
        } label: {
            HStack(spacing: 10) {
                if !trailing {
                    hisnNavChevron(systemImage, enabled: enabled)
                }

                VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(enabled ? .primary : .secondary)
                        // One word on one line: at the largest text sizes it broke as "Previ-ous" (2026-12-25).
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(trailing ? .trailing : .leading)
                }
                .frame(maxWidth: .infinity, alignment: trailing ? .trailing : .leading)

                if trailing {
                    hisnNavChevron(systemImage, enabled: enabled)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
    }

    private func hisnNavChevron(_ systemImage: String, enabled: Bool) -> some View {
        Image(systemName: systemImage)
            .font(.footnote.weight(.bold))
            .foregroundColor(enabled ? appearance.accent : .secondary)
            .frame(width: 28, height: 28)
            .background(
                Circle()
                    .fill((enabled ? appearance.accent : Color.secondary).opacity(0.16))
            )
    }
    #endif

    // (The tab-level DuaView carries the ETYMOLOGY and VIRTUES sections; per-collection copies were
    // never referenced from this view's body and were removed as dead code.)
}

private enum DuaCollections {
    static let common = DuaCollection(
        title: "Common Duas",
        subtitle: "Daily supplications for protection, ease, and blessing",
        systemImage: "text.book.closed",
        introductionTitle: "Supplications to Allah",
        introduction: String(localized: "Short, daily supplications that keep your heart connected to Allah in every situation. \"Call upon Me; I will respond to you.\" (Quran 40:60)"),
        items: [
            DuaItem(hadith: "muslim:2739", cite: "Ṣaḥīḥ Muslim 2739", arabic: 42...54, english: 1...34, transliteration: "Allāhumma innī aʿūdhu bika min zawāli niʿmatika wa-taḥawwuli ʿāfiyatika wa-fujāʾati niqmatika wa-jamīʿi sakhaṭik"),
            DuaItem(hadith: "ibnmajah:3871", cite: "Sunan Ibn Mājah 3871", arabic: 44...51, english: 59...74, transliteration: "Allāhumma innī asʾaluka l-ʿafwa wa-l-ʿāfiyata fī d-dunyā wa-l-ākhirah"),
            DuaItem(hadith: "muslim:2721a", cite: "Ṣaḥīḥ Muslim 2721", arabic: 34...40, english: 1...17, transliteration: "Allāhumma innī asʾaluka l-hudā wa-t-tuqā wa-l-ʿafāfa wa-l-ghinā"),
            DuaItem(hadith: "abudawud:5090", cite: "Sunan Abī Dāwūd 5090; its chain graded ḥasan by al-Albānī", arabic: 85...102, english: 92...120, transliteration: "Allāhumma innī aʿūdhu bika mina l-kufri wa-l-faqr, Allāhumma innī aʿūdhu bika min ʿadhābi l-qabr, lā ilāha illā ant", note: "Three times in the morning and three times in the evening"),
            DuaItem(quran: "20:25-26", words: 1...7, transliteration: "Rabbi shraḥ lī ṣadrī wa-yassir lī amrī", translation: "My Lord, expand for me my breast [with assurance] And ease for me my task"),
            DuaItem(hadith: "abudawud:1522", cite: "Sunan Abī Dāwūd 1522", arabic: 67...73, english: 22...36, transliteration: "Allāhumma aʿinnī ʿalā dhikrika wa-shukrika wa-ḥusni ʿibādatik", note: "Taught to Muʿādh to say after every prayer"),
            DuaItem(quran: "2:201", words: 3...13, transliteration: "Rabbanā ātinā fī d-dunyā ḥasanatan wa-fī l-ākhirati ḥasanatan wa-qinā ʿadhāba n-nār", translation: "Our Lord, give us in this world [that which is] good and in the Hereafter [that which is] good and protect us from the punishment of the Fire."),
            DuaItem(hadith: "muslim:2706a", cite: "Ṣaḥīḥ Muslim 2706", arabic: 26...44, english: 1...37, transliteration: "Allāhumma innī aʿūdhu bika mina l-ʿajzi wa-l-kasal, wa-l-jubni wa-l-haram, wa-l-bukhl, wa-aʿūdhu bika min ʿadhābi l-qabr, wa-min fitnati l-maḥyā wa-l-mamāt"),
            DuaItem(hadith: "ibnmajah:925", cite: "Sunan Ibn Mājah 925; graded Ṣaḥīḥ by al-Albānī", arabic: 39...47, english: 11...23, transliteration: "Allāhumma innī asʾaluka ʿilman nāfiʿan, wa-rizqan ṭayyiban, wa-ʿamalan mutaqabbalā", note: "Said after the salām of the Fajr prayer"),
            DuaItem(hadith: "abudawud:1529", cite: "Sunan Abī Dāwūd 1529", arabic: 42...48, english: 3...19, transliteration: "Raḍītu bi-llāhi rabban, wa-bi-l-islāmi dīnan, wa-bi-muḥammadin rasūlā", note: "Whoever says it, Paradise is his due"),
            DuaItem(quran: "2:255", transliteration: "Allāhu lā ilāha illā huwa, al-ḥayyu l-qayyūm. Lā taʾkhudhuhū sinatun wa-lā nawm. Lahū mā fī s-samāwāti wa-mā fī l-arḍ. Man dhā lladhī yashfaʿu ʿindahū illā bi-idhnih? Yaʿlamu mā bayna aydīhim wa-mā khalfahum, wa-lā yuḥīṭūna bi-shayʾin min ʿilmihī illā bi-mā shāʾ. Wasiʿa kursiyyuhu s-samāwāti wa-l-arḍ, wa-lā yaʾūduhū ḥifẓuhumā, wa-huwa l-ʿaliyyu l-ʿaẓīm.")
        ]
    )

    // Every entry below was checked against its cited source (sunnah.com numbering for hadith; surah:ayah
    // for Quran) before inclusion - references are load-bearing here, not decoration. When adding to these,
    // verify the collection + number actually carries the dua, and prefer Bukhari/Muslim, then the Four
    // Sunan with an explicit sahih/hasan grading.
    static let morningEvening = DuaCollection(
        title: "Morning & Evening",
        subtitle: "The Prophet's daily adhkaar for morning and evening",
        systemImage: NewerSymbol.named("sun.horizon"),
        introductionTitle: "Morning & Evening Adhkār",
        introduction: String(localized: "Remembrances the Prophet ﷺ said at the start and end of every day, seeking Allah's protection, provision, and pleasure before the day makes its own claims. \"And exalt [Allah] with praise of your Lord before the rising of the sun and before its setting.\" (Quran 20:130)"),
        items: [
            DuaItem(hadith: "bukhari:6306", cite: "Ṣaḥīḥ al-Bukhārī 6306", arabic: 39...75, english: 15...84, transliteration: "Allāhumma anta rabbī lā ilāha illā anta, khalaqtanī wa-anā ʿabduka, wa-anā ʿalā ʿahdika wa-waʿdika mā, istaṭaʿtu, aʿūdhu bika min sharri mā ṣanaʿtu, abūʾu laka bi-niʿmatika ʿalayya, wa-abūʾu laka bi-dhanbī fa-ghfir lī, fa-innahu lā yaghfiru dh-dhunūba illā ant", note: "The best way of seeking forgiveness; said in the morning and in the evening"),
            DuaItem(hadith: "tirmidhi:3390", cite: "Jāmiʿ at-Tirmidhī 3390; Ṣaḥīḥ Muslim 2723", arabic: [34...47, 51...90], english: [11...44, 66...152], transliteration: "Amsaynā wa-amsā l-mulku li-llāh, wa-l-ḥamdu li-llāh, lā ilāha illā llāhu waḥdahu lā sharīka lah, lahu l-mulku wa-lahu l-ḥamdu wa-huwa ʿalā kulli shayʾin qadīr. Rabbi asʾaluka khayra mā fī hādhihi l-laylati wa-khayra mā baʿdahā, wa-aʿūdhu bika min sharri mā fī hādhihi l-laylati wa-sharri mā baʿdahā", note: "In the evening; in the morning it begins: Aṣbaḥnā wa-aṣbaḥa l-mulku li-llāh"),
            DuaItem(hadith: "tirmidhi:3391", cite: "Jāmiʿ at-Tirmidhī 3391", arabic: [36...46, 51...61], english: [22...52, 76...106], transliteration: "Allāhumma bika aṣbaḥnā wa-bika amsaynā wa-bika naḥyā wa-bika namūtu wa-ilayka l-maṣīr … Allāhumma bika amsaynā wa-bika aṣbaḥnā wa-bika naḥyā wa-bika namūtu wa-ilayka n-nushūr", note: "The first in the morning, the second in the evening"),
            DuaItem(hadith: "abudawud:5088", cite: "Sunan Abī Dāwūd 5088", arabic: 34...49, english: 25...50, transliteration: "Bismi llāhi lladhī lā yaḍurru maʿa smihi shayʾun fī l-arḍi wa-lā fī s-samāʾi wa-huwa s-samīʿu l-ʿalīm", note: "Three times, morning and evening"),
            // Opens as Common Duas' shorter wording of it does, so its link needs a name of its own.
            { var dua = DuaItem(hadith: "ibnmajah:3871", cite: "Sunan Ibn Mājah 3871; Sunan Abī Dāwūd 5074", arabic: 44...84, english: 59...130, transliteration: "Allāhumma innī asʾaluka l-ʿafwa wa-l-ʿāfiyata fī d-dunyā wa-l-ākhirah. Allāhumma innī asʾaluka l-ʿafwa wa-l-ʿāfiyata fī dīnī wa-dunyāya wa-ahlī wa-mālī. Allāhumma stur ʿawrātī wa-āmin rawʿātī. Wa-ḥfaẓnī min bayni yadayya wa-min khalfī wa-ʿan yamīnī wa-ʿan shimālī wa-min fawqī, wa-aʿūdhu bika an ughtāla min taḥtī", note: "Every morning and evening; the Prophet ﷺ never left these words"); dua.identity = "afiyah-morning-evening"; return dua }(),
            DuaItem(hadith: "muslim:2692", cite: "Ṣaḥīḥ Muslim 2692", arabic: 37...39, english: 12...26, transliteration: "Subḥāna llāhi wa-bi-ḥamdih", note: "One hundred times, morning and evening"),
            DuaItem(hadith: "muslim:2726a", cite: "Ṣaḥīḥ Muslim 2726", arabic: 91...101, english: 51...94, transliteration: "Subḥāna llāhi wa-bi-ḥamdihi ʿadada khalqihi wa-riḍā nafsihi wa-zinata ʿarshihi wa-midāda kalimātih", note: "Three times"),
            DuaItem(hadith: "tirmidhi:3529", cite: "Jāmiʿ at-Tirmidhī 3529", arabic: 82...114, english: 85...149, transliteration: "Allāhumma fāṭira s-samāwāti wa-l-arḍ, ʿālima l-ghaybi wa-sh-shahādah, lā ilāha illā ant, rabba kulli shayʾin wa-malīkah, aʿūdhu bika min sharri nafsī wa-min sharri sh-shayṭāni wa-sharakih, wa-an aqtarifa ʿalā nafsī sūʾan aw ajurrahu ilā muslim", note: "Taught to Abū Bakr for the morning and the evening")
        ]
    )

    static let sleepWaking = DuaCollection(
        title: "Sleep & Waking",
        subtitle: "What the Prophet said lying down to sleep and on waking",
        systemImage: "moon.zzz",
        introductionTitle: "Sleep & Waking Duʿāʾs",
        introduction: String(localized: "The Prophet ﷺ closed each day surrendering his soul to Allah and opened each morning with gratitude for its return. \"And it is He who has made the night for you as clothing and sleep [a means for] rest.\" (Quran 25:47)"),
        items: [
            DuaItem(hadith: "bukhari:6324", cite: "Ṣaḥīḥ al-Bukhārī 6324", arabic: 29...32, english: 17...26, transliteration: "Bismika llāhumma amūtu wa-aḥyā", note: "When going to bed"),
            DuaItem(hadith: "bukhari:6324", cite: "Ṣaḥīḥ al-Bukhārī 6324", arabic: 40...48, english: 47...69, transliteration: "Al-ḥamdu li-llāhi lladhī aḥyānā baʿda mā amātanā wa-ilayhi n-nushūr", note: "On waking"),
            DuaItem(hadith: "muslim:2714a", cite: "Ṣaḥīḥ Muslim 2714; Ṣaḥīḥ al-Bukhārī 6320", arabic: 63...83, english: 71...145, transliteration: "Subḥānaka llāhumma rabbī, bika waḍaʿtu janbī wa-bika arfaʿuh, in amsakta nafsī fa-ghfir lahā, wa-in arsaltahā fa-ḥfaẓhā bi-mā taḥfaẓu bihi ʿibādaka ṣ-ṣāliḥīn", note: "Lying down on the right side, after dusting the bed"),
            DuaItem(hadith: "muslim:2710a", cite: "Ṣaḥīḥ Muslim 2710; Ṣaḥīḥ al-Bukhārī 6311", arabic: 51...78, english: 21...77, transliteration: "Allāhumma innī aslamtu wajhī ilayk, wa-fawwaḍtu amrī ilayk, wa-aljaʾtu ẓahrī ilayk, raghbatan wa-rahbatan ilayk, lā maljaʾa wa-lā manjā minka illā ilayk, āmantu bi-kitābika lladhī anzalt, wa-bi-nabiyyika lladhī arsalt", note: "The last words before sleep; whoever dies that night dies upon the fiṭrah"),
            DuaItem(hadith: "muslim:2727a", cite: "Ṣaḥīḥ Muslim 2727; Ṣaḥīḥ al-Bukhārī 5362", arabic: 96...119, english: 38...85, transliteration: "Allāhu akbar (34 times), Subḥāna llāh (33 times), Al-ḥamdu li-llāh (33 times)", note: "Taught to ʿAlī and Fāṭimah at bedtime, in place of the servant they asked for"),
            DuaItem(hadith: "abudawud:5045", cite: "Sunan Abī Dāwūd 5045", arabic: 43...48, english: 25...40, transliteration: "Allāhumma qinī ʿadhābaka yawma tabʿathu ʿibādak", note: "Three times, with the right hand under the cheek"),
            DuaItem(hadith: "muslim:2715", cite: "Ṣaḥīḥ Muslim 2715", arabic: 33...46, english: 6...37, transliteration: "Al-ḥamdu li-llāhi lladhī aṭʿamanā wa-saqānā wa-kafānā wa-āwānā, fa-kam mimman lā kāfiya lahu wa-lā muʾwī", note: "On going to bed"),
            DuaItem(hadith: "muslim:2712", cite: "Ṣaḥīḥ Muslim 2712", arabic: 37...55, english: 1...50, transliteration: "Allāhumma khalaqta nafsī wa-anta tawaffāhā, laka mamātuhā wa-maḥyāhā, in aḥyaytahā fa-ḥfaẓhā, wa-in amattahā fa-ghfir lahā. Allāhumma innī asʾaluka l-ʿāfiyah", note: "On going to bed")
        ]
    )

    static let distress = DuaCollection(
        title: "Distress & Anxiety",
        subtitle: "The Prophet's duas for worry, grief, and hardship",
        systemImage: "heart",
        introductionTitle: "Duʿāʾs for Distress & Anxiety",
        introduction: String(localized: "Supplications the Prophet ﷺ said (and taught) for the moments when the heart is tight and the way out is hidden. \"Is He [not best] who responds to the desperate one when he calls upon Him and removes evil?\" (Quran 27:62)"),
        items: [
            DuaItem(hadith: "muslim:2730a", cite: "Ṣaḥīḥ Muslim 2730; Ṣaḥīḥ al-Bukhārī 6346", arabic: 43...66, english: 1...42, transliteration: "Lā ilāha illā llāhu l-ʿaẓīmu l-ḥalīm, lā ilāha illā llāhu rabbu l-ʿarshi l-ʿaẓīm, lā ilāha illā llāhu rabbu s-samāwāti wa-rabbu l-arḍi wa-rabbu l-ʿarshi l-karīm", note: "The Prophet's duʿāʾ at times of distress"),
            DuaItem(hadith: "tirmidhi:3524", cite: "Jāmiʿ at-Tirmidhī 3524", arabic: 37...42, english: 11...22, transliteration: "Yā ḥayyu yā qayyūm, bi-raḥmatika astaghīth", note: "Said by the Prophet ﷺ whenever a matter distressed him"),
            DuaItem(hadith: "tirmidhi:3505", cite: "Jāmiʿ at-Tirmidhī 3505", arabic: 42...50, english: 17...34, transliteration: "Lā ilāha illā anta subḥānaka innī kuntu mina ẓ-ẓālimīn", note: "The duʿāʾ of Yūnus in the belly of the whale; no Muslim asks with it for anything except that Allah answers him"),
            DuaItem(hadith: "bukhari:6369", cite: "Ṣaḥīḥ al-Bukhārī 6369", arabic: 25...39, english: 6...36, transliteration: "Allāhumma innī aʿūdhu bika mina l-hammi wa-l-ḥazan, wa-l-ʿajzi wa-l-kasal, wa-l-jubni wa-l-bukhl, wa-ḍalaʿi d-dayni wa-ghalabati r-rijāl"),
            DuaItem(arabicText: "اللَّهُمَّ إِنِّي عَبدُكَ ابنُ عَبدِكَ ابنُ أَمَتِكَ نَاصِيَتِي بِيَدِكَ مَاضٍ فِيَّ حُكمُكَ عَدلٌ فِيَّ قَضَاؤُكَ أَسأَلُكَ بِكُلِّ اسمٍ هُوَ لَكَ سَمَّيتَ بِهِ نَفسَكَ أَو أَنزَلتَهُ فِي كِتَابِكَ أَو عَلَّمتَهُ أَحَدًا مِن خَلقِكَ أَوِ استَأثَرتَ بِهِ فِي عِلمِ الغَيبِ عِندَكَ أَن تَجعَلَ القُرآنَ رَبِيعَ قَلبِي وَنُورَ صَدرِي وَجِلَاءَ حُزنِي وَذَهَابَ هَمِّي", transliteration: "Allāhumma innī ʿabduk, ibnu ʿabdik, ibnu amatika, nāṣiyatī bi-yadika, māḍin fiyya ḥukmuka, ʿadlun fiyya qaḍāʾuka, asʾaluka bi-kulli smin huwa laka, sammayta bihi nafsaka, aw anzaltahu fī kitābika, aw ʿallamtahu aḥadan min khalqika, awi staʾtharta bihi fī ʿilmi l-ghaybi ʿindaka, an tajʿala l-qurʾāna rabīʿa qalbī, wa-nūra ṣadrī, wa-jilāʾa ḥuznī, wa-dhahāba hammī", translation: "O Allah, I am Your servant, son of Your servant, son of Your maidservant. My forelock is in Your hand, Your command over me is ever executed, and Your decree over me is just. I ask You by every name that is Yours (with which You named Yourself, or revealed in Your Book, or taught to any of Your creation, or kept with Yourself in the knowledge of the unseen) that You make the Quran the spring of my heart, the light of my chest, the departure of my sorrow, and the passing of my worry. (Whoever says it, Allah removes his sorrow and grief and replaces them with joy)", reference: "Musnad Aḥmad 3712; graded Ṣaḥīḥ by al-Albānī, as-Silsilah aṣ-Ṣaḥīḥah 199"),
            DuaItem(quran: "3:173", words: 13...16, transliteration: "Ḥasbunā llāhu wa-niʿma l-wakīl", translation: "Sufficient for us is Allah, and [He is] the best Disposer of affairs.", note: "Said by Ibrāhīm when he was thrown into the fire, and by Muḥammad ﷺ when told that the people had gathered against him (Ṣaḥīḥ al-Bukhārī 4563)"),
            DuaItem(hadith: "muslim:2704a", cite: "Ṣaḥīḥ Muslim 2704; Ṣaḥīḥ al-Bukhārī 6384", arabic: 96...101, english: 124...134, transliteration: "Lā ḥawla wa-lā quwwata illā bi-llāh", note: "A treasure from the treasures of Paradise")
        ]
    )

    static let travel = DuaCollection(
        title: "Travel",
        subtitle: "Duas for setting out, the road, and returning home",
        systemImage: "airplane",
        introductionTitle: "Travel Duʿāʾs",
        introduction: String(localized: "From mounting the ride to returning home, the Prophet ﷺ wrapped the whole journey in remembrance. \"...that you may settle yourselves upon their backs and then remember the favor of your Lord.\" (Quran 43:13)"),
        items: [
            DuaItem(hadith: "muslim:1342", cite: "Ṣaḥīḥ Muslim 1342", arabic: 44...56, english: 0...30, transliteration: "Subḥāna lladhī sakhkhara lanā hādhā wa-mā kunnā lahu muqrinīn, wa-innā ilā rabbinā la-munqalibūn", note: "Said after Allāhu akbar three times, when mounted for travel"),
            DuaItem(hadith: "muslim:1342", cite: "Ṣaḥīḥ Muslim 1342", arabic: 57...84, english: 31...78, transliteration: "Allāhumma innā nasʾaluka fī safarinā hādhā l-birra wa-t-taqwā, wa-mina l-ʿamali mā tarḍā. Allāhumma hawwin ʿalaynā safaranā hādhā wa-ṭwi ʿannā buʿdah. Allāhumma anta ṣ-ṣāḥibu fī s-safari wa-l-khalīfatu fī l-ahl"),
            DuaItem(hadith: "muslim:1342", cite: "Ṣaḥīḥ Muslim 1342", arabic: 85...98, english: 79...105, transliteration: "Allāhumma innī aʿūdhu bika min waʿthāʾi s-safari, wa-kaʾābati l-manẓari, wa-sūʾi l-munqalabi fī l-māli wa-l-ahl"),
            DuaItem(hadith: "muslim:1342", cite: "Ṣaḥīḥ Muslim 1342", arabic: 108...112, english: 120...129, transliteration: "Āyibūna, tāʾibūna, ʿābidūna, li-rabbinā ḥāmidūn", note: "Added when returning from the journey"),
            DuaItem(hadith: "muslim:2708a", cite: "Ṣaḥīḥ Muslim 2708", arabic: 63...70, english: 16...32, transliteration: "Aʿūdhu bi-kalimāti llāhi t-tāmmāti min sharri mā khalaq", note: "Whoever says it when stopping at a place, nothing will harm him until he moves on"),
            DuaItem(hadith: "abudawud:2600", cite: "Sunan Abī Dāwūd 2600", arabic: 35...40, english: 20...34, transliteration: "Astawdiʿu llāha dīnaka wa-amānataka wa-khawātīma ʿamalik", note: "The Prophet's farewell to a departing traveler")
        ]
    )

    static let homeMosque = DuaCollection(
        title: "Home & Mosque",
        subtitle: "Duas for stepping out, coming home, and the masjid",
        systemImage: "door.left.hand.open",
        introductionTitle: "Home & Mosque Duʿāʾs",
        introduction: String(localized: "The Prophet ﷺ marked every threshold with remembrance: leaving in Allah's care, returning with His name, and entering His house asking for His mercy."),
        items: [
            DuaItem(hadith: "abudawud:5095", cite: "Sunan Abī Dāwūd 5095", arabic: 38...48, english: 14...32, transliteration: "Bismi llāh, tawakkaltu ʿalā llāh, lā ḥawla wa-lā quwwata illā bi-llāh", note: "On leaving the home; it is said to him: you are guided, defended and protected"),
            DuaItem(hadith: "abudawud:5094", cite: "Sunan Abī Dāwūd 5094; graded Ṣaḥīḥ by al-Albānī", arabic: 32...52, english: 20...54, transliteration: "Allāhumma innī aʿūdhu bika an aḍilla aw uḍall, aw azilla aw uzall, aw aẓlima aw uẓlam, aw ajhala aw yujhala ʿalayy", note: "On leaving the home"),
            DuaItem(hadith: "muslim:713a", cite: "Ṣaḥīḥ Muslim 713", arabic: 43...47, english: 11...20, transliteration: "Allāhumma ftaḥ lī abwāba raḥmatik", note: "On entering the masjid"),
            DuaItem(hadith: "muslim:713a", cite: "Ṣaḥīḥ Muslim 713", arabic: 52...56, english: 29...36, transliteration: "Allāhumma innī asʾaluka min faḍlik", note: "On leaving the masjid"),
            DuaItem(hadith: "abudawud:466", cite: "Sunan Abī Dāwūd 466", arabic: 51...60, english: 34...54, transliteration: "Aʿūdhu bi-llāhi l-ʿaẓīm, wa-bi-wajhihi l-karīm, wa-sulṭānihi l-qadīm, mina sh-shayṭāni r-rajīm", note: "On entering the masjid; the devil says: he is protected from me all the day long")
        ]
    )

    static let foodDrink = DuaCollection(
        title: "Food & Drink",
        subtitle: "Duas before, during, and after eating and drinking",
        systemImage: "fork.knife",
        introductionTitle: "Food & Drink Duʿāʾs",
        introduction: String(localized: "\"O messengers, eat from the good foods and work righteousness.\" (Quran 23:51) The sunnah surrounds every meal with Allah's name and gratitude for His provision."),
        items: [
            DuaItem(hadith: "bukhari:5376", cite: "Ṣaḥīḥ al-Bukhārī 5376", arabic: 49...57, english: 31...53, transliteration: "Yā ghulām, sammi llāh, wa-kul bi-yamīnik, wa-kul mimmā yalīk", note: "Before eating: say Bismi llāh"),
            DuaItem(hadith: "abudawud:3767", cite: "Sunan Abī Dāwūd 3767", arabic: 64...67, english: 29...42, transliteration: "Bismi llāhi awwalahu wa-ākhirah", note: "If one forgot to say Bismi llāh before starting"),
            DuaItem(hadith: "abudawud:4023", cite: "Sunan Abī Dāwūd 4023", arabic: 43...55, english: 11...34, transliteration: "Al-ḥamdu li-llāhi lladhī aṭʿamanī hādhā ṭ-ṭaʿāma wa-razaqanīhi min ghayri ḥawlin minnī wa-lā quwwah", note: "After eating"),
            DuaItem(hadith: "tirmidhi:3455", cite: "Jāmiʿ at-Tirmidhī 3455; graded ḥasan by al-Albānī", arabic: 100...105, english: 125...136, transliteration: "Allāhumma bārik lanā fīhi wa-zidnā minh", note: "On drinking milk"),
            DuaItem(hadith: "abudawud:2357", cite: "Sunan Abī Dāwūd 2357", arabic: 51...59, english: 32...46, transliteration: "Dhahaba ẓ-ẓamaʾu wa-btallati l-ʿurūqu wa-thabata l-ajru in shāʾa llāh", note: "When breaking the fast")
        ]
    )

    static let forgiveness = DuaCollection(
        title: "Forgiveness & Repentance",
        subtitle: "Seeking Allah's pardon, as the Prophet did daily",
        systemImage: "arrow.uturn.backward.circle",
        introductionTitle: "Forgiveness & Repentance Duʿāʾs",
        introduction: String(localized: "The Prophet ﷺ, though forgiven, sought Allah's forgiveness dozens of times a day, and taught his companions to do the same. \"And whoever does a wrong or wrongs himself but then seeks forgiveness of Allah will find Allah Forgiving and Merciful.\" (Quran 4:110)"),
        items: [
            DuaItem(hadith: "abudawud:1516", cite: "Sunan Abī Dāwūd 1516", arabic: 37...45, english: 16...29, transliteration: "Rabbi ghfir lī wa-tub ʿalayya, innaka anta t-tawwābu r-raḥīm", note: "The Prophet ﷺ was counted saying it a hundred times in a single gathering"),
            DuaItem(hadith: "bukhari:834", cite: "Ṣaḥīḥ al-Bukhārī 834", arabic: 47...67, english: 49...82, transliteration: "Allāhumma innī ẓalamtu nafsī ẓulman kathīran, wa-lā yaghfiru dh-dhunūba illā anta, fa-ghfir lī maghfiratan min ʿindika, wa-rḥamnī, innaka anta l-ghafūru r-raḥīm", note: "Taught by the Prophet ﷺ to Abū Bakr to say in prayer"),
            DuaItem(hadith: "abudawud:1517", cite: "Sunan Abī Dāwūd 1517", arabic: 46...56, english: 7...28, transliteration: "Astaghfiru llāha lladhī lā ilāha illā huwa l-ḥayyu l-qayyūmu wa-atūbu ilayh", note: "Whoever says it is forgiven, even if he had fled from battle"),
            DuaItem(hadith: "muslim:483", cite: "Ṣaḥīḥ Muslim 483", arabic: 43...53, english: 11...26, transliteration: "Allāhumma ghfir lī dhanbī kullah, diqqahu wa-jillah, wa-awwalahu wa-ākhirah, wa-ʿalāniyatahu wa-sirrah", note: "Said by the Prophet ﷺ in prostration"),
            DuaItem(hadith: "abudawud:4859", cite: "Sunan Abī Dāwūd 4859", arabic: 48...59, english: 20...51, transliteration: "Subḥānaka llāhumma wa-bi-ḥamdika, ashhadu an lā ilāha illā anta, astaghfiruka wa-atūbu ilayk", note: "Said on rising from a gathering, an expiation for whatever happened in it")
        ]
    )

    static let prophets = DuaCollection(
        title: "Duas of the Prophets",
        subtitle: "Supplications of the prophets recorded in the Quran",
        systemImage: "sparkles",
        introductionTitle: "Duas of the Prophets",
        introduction: String(localized: "The Quran preserves the very words the prophets called upon their Lord with (in illness, loneliness, need, and gratitude), and every one was answered. \"So We responded to him...\" (Quran 21:84)"),
        items: [
            DuaItem(quran: "21:83", words: 5...10, transliteration: "Annī massaniya ḍ-ḍurru wa-anta arḥamu r-rāḥimīn", translation: "Indeed, adversity has touched me, and you are the Most Merciful of the merciful.", note: "Ayyūb, in his affliction; Allah answered him and removed it"),
            DuaItem(quran: "21:89", words: 4...10, transliteration: "Rabbi lā tadharnī fardan wa-anta khayru l-wārithīn", translation: "My Lord, do not leave me alone [with no heir], while you are the best of inheritors.", note: "Zakariyyā, asking for a child; and he was given Yaḥyā"),
            DuaItem(quran: "27:19", words: 5...23, transliteration: "Rabbi awziʿnī an ashkura niʿmataka llatī anʿamta ʿalayya wa-ʿalā wālidayya wa-an aʿmala ṣāliḥan tarḍāhu wa-adkhilnī bi-raḥmatika fī ʿibādika ṣ-ṣāliḥīn", translation: "My Lord, enable me to be grateful for Your favor which You have bestowed upon me and upon my parents and to do righteousness of which You approve. And admit me by Your mercy into [the ranks of] Your righteous servants.", note: "Sulaymān, on hearing the ant"),
            DuaItem(quran: "28:24", words: 7...14, transliteration: "Rabbi innī li-mā anzalta ilayya min khayrin faqīr", translation: "My Lord, indeed I am, for whatever good You would send down to me, in need.", note: "Mūsā, alone and destitute in Madyan; and he was soon given shelter, work, and family"),
            DuaItem(quran: "71:28", words: 0...9, transliteration: "Rabbi ghfir lī wa-li-wālidayya wa-li-man dakhala baytiya muʾminan wa-li-l-muʾminīna wa-l-muʾmināt", translation: "My Lord, forgive me and my parents and whoever enters my house a believer and the believing men and believing women.", note: "Nuh"),
            DuaItem(quran: "26:83", transliteration: "Rabbi hab lī ḥukman wa-alḥiqnī bi-ṣ-ṣāliḥīn", note: "Ibrahim")
        ]
    )

    static let rabbana = DuaCollection(
        title: "40 Rabbana Duas",
        subtitle: "Quranic duas beginning with Rabbana",
        systemImage: "40.circle",
        introductionTitle: "40 Rabbana Duas",
        introduction: String(localized: "رَبَّنَا (Rabbana) means \"Our Lord.\" These Quranic supplications begin by calling on Allah with that intimate address, then ask for forgiveness, guidance, mercy, patience, protection, victory, provision, and success in this life and the Hereafter."),
        // Each entry carries ONLY its own supplication, not the whole ayah it sits in. Many of these duas are a
        // clause inside a longer verse ("and among them are those who say..."), and three ayahs (2:286, 3:193,
        // 59:10) hold more than one dua. Storing the full ayah on every entry made the same Arabic render two or
        // three times in a row, and made the block long enough to be cut off.
        items: [
            DuaItem(quran: "2:127", words: 7...13, transliteration: "Rabbanā taqabbal minnā innaka anta s-samīʿu l-ʿalīm", translation: "Our Lord, accept [this] from us. Indeed You are the Hearing, the Knowing."),
            DuaItem(quran: "2:128", transliteration: "Rabbanā wa-jʿalnā muslimayni laka wa-min dhurriyyatinā ummatan muslimatan laka wa-arinā manāsikanā wa-tub ʿalaynā innaka anta t-tawwābu r-raḥīm"),
            // The same ayah as Common Duas' 2:201, in the same words: its own identity keeps the two rows apart
            // wherever every dua is listed at once (search).
            { var dua = DuaItem(quran: "2:201", words: 3...13, transliteration: "Rabbanā ātinā fī d-dunyā ḥasanatan wa-fī l-ākhirati ḥasanatan wa-qinā ʿadhāba n-nār", translation: "Our Lord, give us in this world [that which is] good and in the Hereafter [that which is] good and protect us from the punishment of the Fire."); dua.identity = "rabbana-2:201"; return dua }(),
            DuaItem(quran: "2:250", words: 5...14, transliteration: "Rabbanā afrigh ʿalaynā ṣabran wa-thabbit aqdāmanā wa-nṣurnā ʿalā l-qawmi l-kāfirīn", translation: "Our Lord, pour upon us patience and plant firmly our feet and give us victory over the disbelieving people."),
            DuaItem(quran: "2:286", words: 12...18, transliteration: "Rabbanā lā tuʾākhidhnā in nasīnā aw akhṭaʾnā", translation: "Our Lord, do not impose blame upon us if we have forgotten or erred."),
            DuaItem(quran: "2:286", words: 19...29, transliteration: "Rabbanā wa-lā taḥmil ʿalaynā iṣran ka-mā ḥamaltahū ʿalā lladhīna min qablinā", translation: "Our Lord, and lay not upon us a burden like that which You laid upon those before us."),
            DuaItem(quran: "2:286", words: 30...48, transliteration: "Rabbanā wa-lā tuḥammilnā mā lā ṭāqata lanā bihī; wa-ʿfu ʿannā wa-ghfir lanā wa-rḥamnā; anta mawlānā fa-nṣurnā ʿalā l-qawmi l-kāfirīn", translation: "Our Lord, and burden us not with that which we have no ability to bear. And pardon us; and forgive us; and have mercy upon us. You are our protector, so give us victory over the disbelieving people."),
            DuaItem(quran: "3:8", transliteration: "Rabbanā lā tuzigh qulūbanā baʿda idh hadaytanā wa-hab lanā min ladunka raḥmatan; innaka anta l-wahhāb"),
            DuaItem(quran: "3:9", transliteration: "Rabbanā innaka jāmiʿu n-nāsi li-yawmin lā rayba fīhi; inna llāha lā yukhlifu l-mīʿād"),
            DuaItem(quran: "3:16", words: 2...10, transliteration: "Rabbanā innanā āmannā fa-ghfir lanā dhunūbanā wa-qinā ʿadhāba n-nār", translation: "Our Lord, indeed we have believed, so forgive us our sins and protect us from the punishment of the Fire"),
            DuaItem(quran: "3:53", transliteration: "Rabbanā āmannā bi-mā anzalta wa-ttabaʿnā r-rasūla fa-ktubnā maʿa sh-shāhidīn"),
            DuaItem(quran: "3:147", words: 6...18, transliteration: "Rabbanā ghfir lanā dhunūbanā wa-isrāfanā fī amrinā wa-thabbit aqdāmanā wa-nṣurnā ʿalā l-qawmi l-kāfirīn", translation: "Our Lord, forgive us our sins and the excess [committed] in our affairs and plant firmly our feet and give us victory over the disbelieving people."),
            DuaItem(quran: "3:191", words: 12...20, transliteration: "Rabbanā mā khalaqta hādhā bāṭilan subḥānaka fa-qinā ʿadhāba n-nār", translation: "Our Lord, You did not create this aimlessly; exalted are You [above such a thing]; then protect us from the punishment of the Fire."),
            DuaItem(quran: "3:192", transliteration: "Rabbanā innaka man tudkhili n-nāra fa-qad akhzaytahū; wa-mā li-ẓ-ẓālimīna min anṣār"),
            DuaItem(quran: "3:193", words: 0...9, transliteration: "Rabbanā innanā samiʿnā munādiyan yunādī li-l-īmāni an āminū bi-rabbikum fa-āmannā", translation: "Our Lord, indeed we have heard a caller calling to faith, [saying], 'Believe in your Lord,' and we have believed."),
            DuaItem(quran: "3:193", words: 10...19, transliteration: "Rabbanā fa-ghfir lanā dhunūbanā wa-kaffir ʿannā sayyiʾātinā wa-tawaffanā maʿa l-abrār", translation: "Our Lord, so forgive us our sins and remove from us our misdeeds and cause us to die with the righteous."),
            DuaItem(quran: "3:194", transliteration: "Rabbanā wa-ātinā mā waʿadtanā ʿalā rusulika wa-lā tukhzinā yawma l-qiyāmati; innaka lā tukhlifu l-mīʿād"),
            DuaItem(quran: "5:83", words: 16...20, transliteration: "Rabbanā āmannā fa-ktubnā maʿa sh-shāhidīn", translation: "Our Lord, we have believed, so register us among the witnesses."),
            DuaItem(quran: "5:114", words: 4...21, transliteration: "Alāhumma rabbanā anzil ʿalaynā māʾidatan mina s-samāʾi takūnu lanā ʿīdan li-awwalinā wa-ākhirinā wa-āyatan minka wa-rzuqnā wa-anta khayru r-rāziqīn", translation: "O Allah, our Lord, send down to us a table [spread with food] from the heaven to be for us a festival for the first of us and the last of us and a sign from You. And provide for us, and You are the best of providers."),
            DuaItem(quran: "7:23", words: 1...11, transliteration: "Rabbanā ẓalamnā anfusanā wa-in lam taghfir lanā wa-tarḥamnā la-nakūnanna mina l-khāsirīn", translation: "Our Lord, we have wronged ourselves, and if You do not forgive us and have mercy upon us, we will surely be among the losers."),
            DuaItem(quran: "7:47", words: 8...13, transliteration: "Rabbanā lā tajʿalnā maʿa l-qawmi ẓ-ẓālimīn", translation: "Our Lord, do not place us with the wrongdoing people."),
            DuaItem(quran: "7:89", words: 33...41, transliteration: "Rabbanā ftaḥ baynanā wa-bayna qawminā bi-l-ḥaqqi wa-anta khayru l-fātiḥīn", translation: "Our Lord, decide between us and our people in truth, and You are the best of those who give decision."),
            DuaItem(quran: "7:126", words: 10...15, transliteration: "Rabbanā afrigh ʿalaynā ṣabran wa-tawaffanā muslimīn", translation: "Our Lord, pour upon us patience and let us die as Muslims [in submission to You]."),
            DuaItem(quran: "10:85-86", words: 4...14, transliteration: "Rabbanā lā tajʿalnā fitnatan li-l-qawmi ẓ-ẓālimīn; wa-najjinā bi-raḥmatika mina l-qawmi l-kāfirīn", translation: "Our Lord, make us not [objects of] trial for the wrongdoing people And save us by Your mercy from the disbelieving people."),
            DuaItem(quran: "14:38", transliteration: "Rabbanā innaka taʿlamu mā nukhfī wa-mā nuʿlinu; wa-mā yakhfā ʿalā llāhi min shayʾin fī l-arḍi wa-lā fī s-samāʾ"),
            DuaItem(quran: "14:40", transliteration: "Rabbi jʿalnī muqīma ṣ-ṣalāti wa-min dhurriyyatī, rabbanā wa-taqabbal duʿāʾ"),
            DuaItem(quran: "14:41", transliteration: "Rabbanā ghfir lī wa-li-wālidayya wa-li-l-muʾminīna yawma yaqūmu l-ḥisāb"),
            DuaItem(quran: "18:10", words: 6...15, transliteration: "Rabbanā ātinā min ladunka raḥmatan wa-hayyiʾ lanā min amrinā rashadā", translation: "Our Lord, grant us from Yourself mercy and prepare for us from our affair right guidance."),
            DuaItem(quran: "20:45", words: 1...9, transliteration: "Rabbanā innanā nakhāfu an yafruṭa ʿalaynā aw an yaṭghā", translation: "Our Lord, indeed we are afraid that he will hasten [punishment] against us or that he will transgress."),
            DuaItem(quran: "23:109", words: 6...13, transliteration: "Rabbanā āmannā fa-ghfir lanā wa-rḥamnā wa-anta khayru r-rāḥimīn", translation: "Our Lord, we have believed, so forgive us and have mercy upon us, and You are the best of the merciful."),
            DuaItem(quran: "25:65-66", words: 2...14, transliteration: "Rabbanā ṣrif ʿannā ʿadhāba jahannama; inna ʿadhābahā kāna gharāmā; innahā sāʾat mustaqarran wa-muqāmā", translation: "Our Lord, avert from us the punishment of Hell. Indeed, its punishment is ever adhering; Indeed, it is evil as a settlement and residence."),
            DuaItem(quran: "25:74", words: 2...12, transliteration: "Rabbanā hab lanā min azwājinā wa-dhurriyyātinā qurrata aʿyunin wa-jʿalnā li-l-muttaqīna imāmā", translation: "Our Lord, grant us from among our wives and offspring comfort to our eyes and make us an example for the righteous."),
            DuaItem(quran: "35:34", words: 7...10, transliteration: "Inna rabbanā la-ghafūrun shakūr", translation: "Indeed, our Lord is Forgiving and Appreciative"),
            DuaItem(quran: "40:7", words: 13...26, transliteration: "Rabbanā wasiʿta kulla shayʾin raḥmatan wa-ʿilman fa-ghfir li-lladhīna tābū wa-ttabaʿū sabīlaka wa-qihim ʿadhāba l-jaḥīm", translation: "Our Lord, You have encompassed all things in mercy and knowledge, so forgive those who have repented and followed Your way and protect them from the punishment of Hellfire."),
            DuaItem(quran: "40:8-9", words: 0...17, transliteration: "Rabbanā wa-adkhilhum jannāti ʿadnini llatī waʿadtahum wa-man ṣalaḥa min ābāʾihim wa-azwājihim wa-dhurriyyātihim, innaka anta l-ʿazīzu l-ḥakīm, wa-qihimu s-sayyiʾāt", translation: "Our Lord, and admit them to gardens of perpetual residence which You have promised them and whoever was righteous among their fathers, their spouses and their offspring. Indeed, it is You who is the Exalted in Might, the Wise. And protect them from the evil consequences [of their deeds]."),
            DuaItem(quran: "59:10", words: 5...18, transliteration: "Rabbanā ghfir lanā wa-li-ikhwāninā lladhīna sabaqūnā bi-l-īmāni wa-lā tajʿal fī qulūbinā ghillan li-lladhīna āmanū", translation: "Our Lord, forgive us and our brothers who preceded us in faith and put not in our hearts [any] resentment toward those who have believed."),
            DuaItem(quran: "59:10", words: 19...22, transliteration: "Rabbanā innaka raʾūfun raḥīm", translation: "Our Lord, indeed You are Kind and Merciful."),
            DuaItem(quran: "60:4", words: 45...51, transliteration: "Rabbanā ʿalayka tawakkalnā wa-ilayka anabnā wa-ilayka l-maṣīr", translation: "Our Lord, upon You we have relied, and to You we have returned, and to You is the destination."),
            DuaItem(quran: "60:5", transliteration: "Rabbanā lā tajʿalnā fitnatan li-lladhīna kafarū wa-ghfir lanā rabbanā, innaka anta l-ʿazīzu l-ḥakīm"),
            DuaItem(quran: "66:8", words: 34...44, transliteration: "Rabbanā atmim lanā nūranā wa-ghfir lanā, innaka ʿalā kulli shayʾin qadīr", translation: "Our Lord, perfect for us our light and forgive us. Indeed, You are over all things competent.")
        ]
    )
}

#Preview {
    AlIslamPreviewContainer {
        DuaView()
    }
}

// MARK: - Hisn al-Muslim

#if os(iOS)
/// The Fortress of the Muslim (Hisn al-Muslim, Sa'id ibn Ali ibn Wahf al-Qahtani): 268 supplications
/// in 132 situations, with the 14 collections the day is read by (morning, evening, after salah,
/// before sleep, travel, food...). From `Resources/Data/Islam/HisnDuas.json.xz`
/// (Scripts/build_hisn_duas.py), the islamic.app Dhikr API import Tilawa ships, with hisnmuslim.com
/// recitations. Ported from Tilawa (Jamil Hammoudeh, with permission).
final class HisnDuasStore: @unchecked Sendable {
    static let shared = HisnDuasStore()
    private init() {}

    struct Category: Identifiable {
        let id: String
        let number: String
        let label: String
        let arabic: String
        let count: Int

        /// The label as the reader sees it: the book's own Arabic chapter title in the Arabic
        /// interface (as the Today screen shows it). `label` stays the English data.
        var displayLabel: String { AppLanguage.isArabicScript && !arabic.isEmpty ? arabic : label.localizedDisplay }
        /// The situation's row id in the library's list, where the situation rail jumps.
        var railRowID: String { "hisn-situation-\(id)" }
    }

    struct Collection: Identifiable {
        let id: String
        let label: String
        let arabic: String
        let subtitle: String
        let icon: String
        let entryIDs: [String]
        let categoryNumbers: [String]

        /// The label as the reader sees it (`Category.displayLabel`'s rule).
        var displayLabel: String { AppLanguage.isArabicScript && !arabic.isEmpty ? arabic : label.localizedDisplay }

        /// The shelf's SF symbol (the pack carries Tilawa's icon keys).
        var systemImage: String {
            switch icon {
            case "sunrise": return "sunrise.fill"
            case "sunset": return "sunset.fill"
            case "prayer": return NewerSymbol.named("hands.and.sparkles.fill")
            case "moon": return "moon.stars.fill"
            case "book": return "book.fill"
            case "landmark": return "building.columns.fill"
            case "travel": return "airplane"
            case "food": return "fork.knife"
            case "home": return "house.fill"
            case "heart": return "heart.fill"
            case "shield": return "shield.fill"
            case "hand": return "hand.raised.fill"
            case "compass": return "location.north.circle.fill"
            default: return "text.book.closed.fill"
            }
        }
    }

    struct Entry: Identifiable {
        let id: String
        let number: String
        let categoryID: String
        let title: String
        let arabic: String
        let transliteration: String
        let translation: String
        let notes: String
        let benefits: String
        let repeatCount: Int
        let reference: String
        let audio: URL?
        /// The words a reader says, where the book gives the dua inside the narration that teaches it
        /// (`Scripts/hisn_dua_words.py`, 2026-12-01): every dua row shows these, and the citation
        /// opens the whole narration. Nil where the entry is its own dua. The three texts above stay
        /// the book's whole entry: search and Ask AI read the narration too.
        var duaArabic: String? = nil
        var duaTransliteration: String? = nil
        var duaTranslation: String? = nil
        /// The ordinary spelling of `arabic` where that quotes the Quran and spells it as the mushaf does
        /// (`Scripts/hisn_quran_words.py`): the search reads it, nothing shows it.
        var typed: String? = nil
        /// The narration on this app's own shelf the dua stands in ("tirmidhi:3388"), where it is there: what
        /// Open in Hadith opens, and whose grades `grades` are (Scripts/hisn_grades.py, 2026-12-22).
        var shelf: String? = nil
        /// Every grader's verdict on it, as a hadith carries them; none for a dua of the Quran.
        var grades: [DuaGrade] = []

        /// Whether al-Albani graded its narration weak or fabricated.
        var isWeak: Bool {
            grades.first { $0.name == "Al-Albani" }.map { $0.grade.contains("Da'if") || $0.grade.contains("Mawdu") } ?? false
        }

        /// Whether the rows show a part of the entry (the words said) rather than all of it.
        var isExcerpt: Bool { duaArabic != nil }
        /// What a search of the whole book finds it by: the narration too, not only the words said.
        var searchBlob: String {
            RemembranceSearch.blob(translation + " " + transliteration, arabic: arabic, typed: typed)
        }

        /// The dua as a row shows it.
        var saidArabic: String { duaArabic ?? arabic }
        /// The said words' transliteration; none where the excerpt has none (the entry's own would
        /// be the narration's).
        var saidTransliteration: String { isExcerpt ? (duaTransliteration ?? "") : transliteration }
        var saidTranslation: String { duaTranslation ?? translation }

        /// The whole entry, for the citation's sheet.
        var narration: DuaNarration {
            DuaNarration(arabic: arabic, transliteration: transliteration, translation: translation,
                         reference: reference, benefits: benefits, isExcerpt: isExcerpt, shelf: shelf, grades: grades)
        }

        /// "Recite 3x · Muslim 4/2083": what the row prints under the dua. Display only (the pack's
        /// `reference` stays as written).
        var sourceLine: String {
            var parts: [String] = []
            if repeatCount > 1 { parts.append(String(localized: "Recite \(repeatCount)x")) }
            else if !notes.isEmpty, notes != "Recite 1x" { parts.append(notes) }
            if !reference.isEmpty { parts.append(reference) }
            return parts.joined(separator: " · ")
        }

        var asDuaItem: DuaItem {
            var item = DuaItem(arabicText: saidArabic, transliteration: saidTransliteration, translation: saidTranslation,
                               reference: sourceLine.isEmpty ? nil : sourceLine, typed: isExcerpt ? nil : typed)
            item.audioURL = audio
            item.identity = id
            item.narration = narration
            item.bookNumber = number.isEmpty ? nil : number
            item.repeatCount = repeatCount
            item.cardReference = reference
            item.grades = grades
            return item
        }
    }

    struct Library {
        let categories: [Category]
        let collections: [Collection]
        let entries: [Entry]
        let entriesByCategory: [String: [Entry]]
        let entryByID: [String: Entry]

        /// The entries' folded words, in their order: made by the first search and kept with the library
        /// (2026-12-26). Every pause in typing folded all 268 narrations again, on the main thread.
        var searchBlobs: [String] {
            folds.lock.lock(); defer { folds.lock.unlock() }
            if let blobs = folds.blobs { return blobs }
            let blobs = entries.map(\.searchBlob)
            folds.blobs = blobs
            return blobs
        }

        private final class Folds: @unchecked Sendable {
            let lock = NSLock()
            var blobs: [String]?
        }
        private let folds = Folds()
    }

    private let lock = NSLock()
    private var library: Library?
    private var loadFailed = false
    /// The entries the day's dua is drawn from (none graded weak), kept with the library: the Islam tab's
    /// TODAY section asked four or five times a pass, and each filtered and copied the whole book (2026-12-26).
    private var soundEntries: [Entry]?

    /// The pack lands flat in the bundle (Xcode copies loose resources without their folder), so the
    /// lookup falls through the same chain the Miracles pack uses.
    static var packURL: URL? {
        Bundle.main.url(forResource: "HisnDuas", withExtension: "json.xz", subdirectory: "Data/Islam")
            ?? Bundle.main.url(forResource: "HisnDuas", withExtension: "json.xz", subdirectory: "Islam")
            ?? Bundle.main.url(forResource: "HisnDuas", withExtension: "json.xz")
    }

    static let isBundled: Bool = packURL != nil

    /// The library if it is in memory, else nil: for the main thread, which must never parse (the
    /// Reminder of the Day resolver kicks the parse off-main itself and asks again when it lands).
    var libraryIfLoaded: Library? {
        lock.lock(); defer { lock.unlock() }
        return library
    }

    func loaded() -> Library? {
        lock.lock()
        if let library { lock.unlock(); return library }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()
        let parsed = Self.load()
        lock.lock(); defer { lock.unlock() }
        if let library { return library }
        if let parsed { library = parsed } else { loadFailed = true }
        return parsed
    }

    /// The day's dua, rotating through the whole book.
    func duaOfTheDay() -> Entry? {
        // Never one graded weak: the book gives nine that al-Albani does, and the app puts forward only what
        // is sound. They stay in the book, under their grade.
        guard let library = loaded() else { return nil }
        lock.lock()
        let entries = soundEntries ?? library.entries.filter { !$0.isWeak }
        soundEntries = entries
        lock.unlock()
        guard !entries.isEmpty else { return nil }
        // The daily-rollover day (Fajr by default), shared with every other "of the day" feature.
        return entries[Self.place(onDay: Settings.shared.dailyDayIndex(), of: entries.count)]
    }

    /// Which of `count` duas a day gets: a stride of seven or a little more, so neighbours in the book do not
    /// follow each other, and one that shares no factor with the count, so every dua has its day. Seven alone
    /// went round 37 of the 259 and never reached the other 222 (2026-12-25).
    static func place(onDay day: Int, of count: Int) -> Int {
        func divisor(_ a: Int, _ b: Int) -> Int { b == 0 ? a : divisor(b, a % b) }
        var stride = 7
        while divisor(stride, count) != 1 { stride += 1 }
        return ((day * stride) % count + count) % count
    }

    private static func load() -> Library? {
        PackTrace.measure("HisnDuas") { () -> (result: Library?, bytes: Int) in
            guard let url = packURL,
                  let blob = try? Data(contentsOf: url),
                  let json = SolidPack.xzDecompress(blob) else { return (nil, 0) }
            return (parse(json), json.count)
        }
    }

    /// The source's "transliteration" is, for some twenty of the 268 entries, not a transliteration
    /// at all but a second English rendering with the Arabic phrases transliterated inline ("The most
    /// excellent invocation is: Alhamdulillah and the most excellent words of remembrance are: La
    /// ilaha illallah"), so the Dua screen and the Reminder of the Day showed the same text twice
    /// (Abu, 2026-09-16: "why are there 2 of the same texts?"). One is dropped when, bracketed notes
    /// aside, it carries English function words and most of its words also appear in the translation.
    static func genuineTransliteration(_ transliteration: String, translation: String) -> String {
        let bare = transliteration.replacingOccurrences(of: #"\[[^\]]*\]"#, with: " ", options: .regularExpression)
        let words = bare.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { $0.count >= 3 }
        guard !words.isEmpty else { return transliteration }
        let english: Set<String> = ["the", "and", "for", "you", "who", "when", "whoever", "said", "say",
                                    "then", "should", "his", "him", "will", "that", "this", "one", "any",
                                    "with", "from", "are", "was", "used", "not", "your"]
        let functionWords = words.filter { english.contains($0) }.count
        guard functionWords >= 3 else { return transliteration }
        let translated = Set(translation.lowercased().components(separatedBy: CharacterSet.letters.inverted))
        let shared = words.filter { translated.contains($0) }.count
        return Double(shared) / Double(words.count) > 0.5 ? "" : transliteration
    }

    private static func parse(_ json: Data) -> Library? {
        guard let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return nil }
        let categories = (root["categories"] as? [[String: Any]] ?? []).compactMap { row -> Category? in
            guard let id = row["id"] as? String, let label = row["label"] as? String else { return nil }
            return Category(id: id, number: row["number"] as? String ?? "", label: label,
                            arabic: row["arabic"] as? String ?? "", count: row["count"] as? Int ?? 0)
        }
        let collections = (root["collections"] as? [[String: Any]] ?? []).compactMap { row -> Collection? in
            guard let id = row["id"] as? String, let label = row["label"] as? String else { return nil }
            return Collection(id: id, label: label, arabic: row["arabic"] as? String ?? "",
                              subtitle: row["subtitle"] as? String ?? "", icon: row["icon"] as? String ?? "",
                              entryIDs: row["entryIds"] as? [String] ?? [],
                              categoryNumbers: row["categoryNumbers"] as? [String] ?? [])
        }
        let entries = (root["entries"] as? [[String: Any]] ?? []).compactMap { row -> Entry? in
            guard let id = row["id"] as? String, let arabic = row["arabic"] as? String, !arabic.isEmpty else { return nil }
            return Entry(id: id, number: row["number"] as? String ?? "", categoryID: row["category"] as? String ?? "",
                         title: row["title"] as? String ?? "", arabic: arabic,
                         transliteration: Self.genuineTransliteration(row["transliteration"] as? String ?? "",
                                                                     translation: row["translation"] as? String ?? ""),
                         translation: row["translation"] as? String ?? "", notes: row["notes"] as? String ?? "",
                         benefits: row["benefits"] as? String ?? "", repeatCount: row["repeat"] as? Int ?? 1,
                         reference: row["reference"] as? String ?? "",
                         audio: (row["audio"] as? String).flatMap { $0.isEmpty ? nil : URL(string: $0) },
                         duaArabic: (row["duaArabic"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                         duaTransliteration: (row["duaTransliteration"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                         duaTranslation: (row["duaTranslation"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                         typed: row["typed"] as? String,
                         shelf: row["shelf"] as? String,
                         grades: (row["grades"] as? [[String]] ?? []).compactMap { $0.count == 2 ? DuaGrade(name: $0[0], grade: $0[1]) : nil })
        }
        guard !entries.isEmpty else { return nil }
        var byCategory: [String: [Entry]] = [:]
        for entry in entries { byCategory[entry.categoryID, default: []].append(entry) }
        return Library(categories: categories, collections: collections, entries: entries,
                       entriesByCategory: byCategory,
                       entryByID: Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }))
    }
}

/// One recitation at a time, streamed from hisnmuslim.com; the play button on a dua row.
@MainActor
final class HisnDuaPlayer: ObservableObject {
    static let shared = HisnDuaPlayer()
    @Published private(set) var playingURL: URL?
    @Published private(set) var isLoading = false
    private var player: AVPlayer?
    private var endObserver: Any?
    private var failObserver: Any?
    private var statusObservation: NSKeyValueObservation?

    private init() {
        ObjectPublishCounter.attach(self, label: "HisnDuaPlayer")
    }

    func toggle(_ url: URL) {
        if playingURL == url {
            stop()
            return
        }
        stop()
        // A playing surah pauses and the qiraat clip stops first (`AuxiliaryAudio`); a dua is short.
        AuxiliaryAudio.prepareToPlay(stopping: { QiraatClipPlayer.shared.stop() })
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        self.player = player
        playingURL = url
        isLoading = true
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.stop() }
        }
        // The spinner follows the item's status (a fixed 0.8 s used to clear it while a slow stream
        // was still buffering, and hold it after a fast one had begun).
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            Task { @MainActor in
                guard let self, self.player?.currentItem === item else { return }
                if item.status == .failed { self.gaveOut(item.error) }
                if item.status == .readyToPlay { self.isLoading = false }
            }
        }
        // A stream that breaks partway never reaches its end: without this the button stayed on Stop.
        failObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] note in
            let error = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
            Task { @MainActor in
                guard let self, self.player?.currentItem === item else { return }
                self.gaveOut(error)
            }
        }
        player.play()
    }

    func stop() {
        player?.pause()
        player = nil
        let wasPlaying = playingURL != nil
        playingURL = nil
        isLoading = false
        statusObservation = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        if let failObserver { NotificationCenter.default.removeObserver(failObserver) }
        failObserver = nil
        if wasPlaying { AuxiliaryAudio.finished() }
    }

    /// The recitation would not load, or broke off: stopped, and said (2026-12-25). With no connection the
    /// button used to turn to Stop and back to Play with no sound and no word.
    private func gaveOut(_ error: Error?) {
        stop()
        let offline: Bool = {
            var next = error as NSError?
            for _ in 0..<4 {
                guard let found = next else { break }
                if found.domain == NSURLErrorDomain,
                   [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed,
                    NSURLErrorInternationalRoamingOff].contains(found.code) { return true }
                next = found.userInfo[NSUnderlyingErrorKey] as? NSError
            }
            return false
        }()
        AppNotice.shared.failed(offline ? String(localized: "No Internet Connection")
                                        : String(localized: "Unable to load this recitation right now. Please try again."))
    }
}

/// The play control under a Hisn dua: the recitation from hisnmuslim.com, streamed on demand.
struct HisnDuaAudioButton: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var player = HisnDuaPlayer.shared
    let url: URL
    /// The ayah row's round button (`RowPlayGlyph`) for the top line of a dua's card; the worded pill where
    /// it stands among worded buttons (the Today screen).
    var round = false

    var body: some View {
        let playing = player.playingURL == url
        Button {
            settings.hapticFeedback()
            player.toggle(url)
        } label: {
            // It stands where the Listen button stands on a dua's card, and the two are one control to
            // the reader.
            if round {
                RowPlayGlyph(playing: playing)
            } else {
                ListenChipLabel(title: playing ? String(localized: "Stop") : String(localized: "Recitation"),
                                systemImage: playing ? "stop.fill" : "play.fill",
                                active: playing)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(playing ? String(localized: "Stop the recitation") : String(localized: "Play the recitation"))
    }
}

// MARK: - Grid mode

/// A shelf of duas as a grid tile (a collection on the Dua screen, one of Hisn al-Muslim's shelves of
/// the day): the row's own chip, title, caption and count, stacked and centred like every tile that
/// is not a passage. A tap opens it, a hold offers the row's menu.
struct DuaShelfTile: View {
    let title: String
    let systemImage: String
    let caption: String?
    let count: Int
    /// Lines the caption may take: a collection's is a sentence, a shelf's its name in Arabic.
    var captionLines = 3
    /// The painted scene across the top of the tile, in place of the symbol (`DuaScenes`).
    var scene: String? = nil
    let open: () -> Void

    var body: some View {
        GridTileMenu {
            Settings.shared.hapticFeedback()
            open()
        } menu: {
            DuaTileMenuItems(title: title)
        } label: {
            VStack(spacing: 5) {
                if let scene {
                    SceneThumb(scene: scene).padding(.bottom, 2)
                } else {
                    AccentIconChip(systemImage: systemImage, size: 32)
                }

                // Wraps, never shrinks: tiles of one board shrunk one at a time came out at two sizes
                // side by side (Abu, 2026-12-10: "it's chopped").
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.primary)
                    .lineLimit(3)

                if let caption, !caption.isEmpty {
                    Text(caption)
                        .font(.caption2)
                        .foregroundColor(.secondaryOnGlass)
                        .lineLimit(captionLines)
                }
            }
            .multilineTextAlignment(.center)
            // Its lines are the tile's height: a row of tiles is as tall as its tallest (the grid's
            // own rule) and each fills it from the top, so a caption is never squeezed to fit a
            // fixed box and the chips of a row stand level whatever their captions run to.
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.top, scene == nil ? 10 : 7)
            .padding(.bottom, 10)
            .padding(.horizontal, scene == nil ? 8 : 7)
            // The count in the trailing corner, where the row keeps it. A bare figure, as a tile
            // writes its counts (a hadith chapter's): three across, the row's pill sat on the chip.
            .overlay(alignment: .topTrailing) {
                Text("\(count)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundColor(scene == nil ? .secondaryOnGlass : .white)
                    // On a picture the figure needs a ground of its own to be read.
                    .padding(.horizontal, scene == nil ? 0 : 6)
                    .padding(.vertical, scene == nil ? 0 : 1.5)
                    .background(Capsule().fill(Color.black.opacity(scene == nil ? 0 : 0.45)))
                    .padding(.top, scene == nil ? 9 : 11)
                    .padding(.trailing, 11)
                    .hiddenInSimple(.sectionCounts)
            }
            .contentShape(Rectangle())
        }
        .contentSurface(clear: true, rectangle: true, inRow: true)
    }
}

/// One of Hisn al-Muslim's 132 situations as a grid tile: its number and its count in the corners
/// the row keeps them at, the title on as many lines as it needs (half of them run past thirty
/// letters), the book's own Arabic chapter title beneath.
struct HisnSituationTile: View {
    @Environment(\.appearance) private var appearance
    let category: HisnDuasStore.Category
    let open: () -> Void

    var body: some View {
        GridTileMenu {
            Settings.shared.hapticFeedback()
            open()
        } menu: {
            DuaTileMenuItems(title: category.displayLabel)
        } label: {
            VStack(spacing: 3) {
                HStack {
                    Text(category.number.localizedDigits)
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundColor(appearance.accent)

                    Spacer(minLength: 4)

                    Text("\(category.count)")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundColor(.secondaryOnGlass)
                        .hiddenInSimple(.sectionCounts)
                }

                Spacer(minLength: 0)

                // On as many lines as it needs, never shrunk: tiles of one board shrunk one at a time
                // came out at two sizes side by side (Abu, 2026-12-10: "it's chopped").
                Text(category.displayLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                // The Arabic title once: in the Arabic interface it IS the title.
                if category.displayLabel != category.arabic, !category.arabic.isEmpty {
                    Text(appearance.tashkeel(category.arabic))
                        .arabicName(.caption)
                        .foregroundColor(.secondaryOnGlass)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(minHeight: 78)
            .contentShape(Rectangle())
        }
        .contentSurface(clear: true, rectangle: true, inRow: true)
    }
}

/// What a dua tile's hold offers: its name, and the name to copy (the collection row's own menu).
private struct DuaTileMenuItems: View {
    let title: String

    var body: some View {
        Text(title)
            .foregroundStyle(.secondary)

        Button {
            Settings.shared.hapticFeedback()
            AppClipboard.copy(title)
        } label: {
            Label("Copy Title", systemImage: "doc.on.doc")
        }
    }
}

/// The library's root: the 14 collections of the day, then every situation the book covers.
struct HisnDuaLibraryView: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @State private var searchText = ""
    /// The book, from the first frame when it is in memory, which it is by the time the Dua page's
    /// row can be tapped (that page loads it to show the row at all). It used to start nil and be
    /// fetched from `.task` regardless, so every open drew a spinner first (Abu, 2026-11-13: "When
    /// page first opens there's a progress view I don't want"). Only a door that reaches this page
    /// before the Dua page ever loaded (Ask AI's) still waits on the parse, off the main thread.
    @State private var library: HisnDuasStore.Library? = HisnDuasStore.shared.libraryIfLoaded
    /// The situations and duas matching the settled query: from `.onChange` (150 ms after the last
    /// keystroke) and the library's arrival, never from the body, which re-folded every row per evaluation.
    @State private var shownCategories: [HisnDuasStore.Category] = HisnDuasStore.shared.libraryIfLoaded?.categories ?? []
    @State private var shownMatches: [HisnDuasStore.Entry] = []
    @State private var filterTask: Task<Void, Never>?
    /// The shelves and the situations as tiles or as rows, as the Islam tab's resources are.
    @AppStorage(Settings.islamGridKey) private var islamGridRaw = -1
    private var gridMode: Bool { islamGridRaw != 0 }
    /// The shelf or situation a tile opened. One door for the whole grid: a link per tile would
    /// push every tile of its row at once.
    @State private var pushedCollection: DuaCollection?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Tiles while nothing is typed; a search shows ROWS, as search results are everywhere.
    private var showsGrid: Bool { gridMode && query.isEmpty }
    /// The shelves of the day run three across like the Islam tab's resources (their names are a
    /// word or two), two at the accessibility sizes.
    private var shelfColumns: Int { dynamicTypeSize.isAccessibilitySize ? 2 : 3 }
    /// The situations' columns on a phone, and on a wide page: their names are sentences, so a tile is
    /// never narrower than a phone's.
    private static let situationColumns = 2
    private static let situationWideColumns = WideColumns(4, tile: 160)
    private static var situationChunk: Int { tileGridChunk(columns: situationColumns, wide: situationWideColumns.count) }
    /// A situation grid row's id, where the situation rail lands in grid mode: the index of its
    /// first tile.
    private static func situationGridRowID(_ start: Int) -> String { "hisn-situation-row-\(start)" }

    private var accent: Color { settings.accentColor.color }
    private var query: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).foldedForLatinSearch
    }

    /// A category as one of the dua screen's collections, so its page is the same page every other
    /// collection opens (rows, search, listen-all, the walkthrough).
    static func collection(for category: HisnDuasStore.Category, library: HisnDuasStore.Library) -> DuaCollection {
        let entries = library.entriesByCategory[category.id] ?? []
        return DuaCollection(
            title: category.label,
            subtitle: category.arabic,
            systemImage: "text.book.closed.fill",
            introductionTitle: "From Ḥiṣn al-Muslim",
            // The situation's label is the pack's English (the collection's title and id): shown in
            // the reader's language, the sentence around it as a whole.
            introduction: entries.count == 1
                ? String(localized: "\(category.displayLabel): one supplication from the Fortress of the Muslim, with the reference each is narrated from. Tap the play pill under a dua to hear it recited.")
                : String(localized: "\(category.displayLabel): \(entries.count) supplications from the Fortress of the Muslim, with the reference each is narrated from. Tap the play pill under a dua to hear it recited."),
            items: entries.map(\.asDuaItem),
            localTitle: category.displayLabel,
            hisnChapterID: category.id
        )
    }

    static func collection(for shelf: HisnDuasStore.Collection, library: HisnDuasStore.Library) -> DuaCollection {
        let entries = shelf.entryIDs.compactMap { library.entryByID[$0] }
        return DuaCollection(
            title: shelf.label,
            subtitle: shelf.arabic,
            systemImage: shelf.systemImage,
            introductionTitle: shelf.label,
            introduction: shelf.subtitle.isEmpty
                ? String(localized: "\(entries.count) supplications from Hisn al-Muslim.")
                : shelf.subtitle.localizedDisplay,
            items: entries.map(\.asDuaItem),
            localTitle: shelf.displayLabel,
            hisnShelfID: shelf.id
        )
    }

    var body: some View {
        let _ = RenderCounter.hit("HisnDuaLibraryView")
        #if os(iOS)
        // The situations' numbers down the edge (1, 5, 10 ... 130, 132); not while searching.
        let railItems = query.isEmpty ? Self.situationRailItems(shownCategories) : []
        #endif
        ScrollViewReader { proxy in
        List {
            Group {
                if let library {
                    if query.isEmpty {
                        Section(header: SectionIconHeader(String(localized: "THE FORTRESS OF THE MUSLIM"), icon: "shield.lefthalf.filled")) {
                            SceneBanner(scene: "fortress", title: AppLanguage.isArabicScript ? nil : appearance.tashkeel("حِصنُ المُسلِمِ"), isArabic: true)
                                .articleCardRow()
                            ArticleLead(String(localized: "Hisn al-Muslim, the pocket book of supplications compiled by Sa‘id ibn Ali ibn Wahf al-QaHTaani from the Quran and the authentic Sunnah: \(library.entries.count) duas for \(library.categories.count) situations, each with its reference, and a recitation to follow along with."),
                                        eyebrow: String(localized: "IN SHORT"))
                        }

                        Section(header: SectionPillHeader(title: String(localized: "THROUGH THE DAY"), count: library.collections.count, icon: "sunrise")) {
                            if showsGrid {
                                shelfTiles(library)
                            } else {
                                ForEach(library.collections) { shelf in
                                    NavigationLink(destination: LazyDestination { DuaCollectionView(collection: Self.collection(for: shelf, library: library)) }) {
                                        // The Arabic title once: in the Arabic interface it IS the title.
                                        SettingsRowLabel(
                                            title: shelf.displayLabel,
                                            systemImage: shelf.systemImage,
                                            subtitle: shelf.displayLabel != shelf.arabic ? appearance.tashkeel(shelf.arabic) : nil,
                                            accessory: AnyView(CountPill(count: shelf.entryIDs.count, inRow: true))
                                        )
                                    }
                                }
                            }
                        }
                    }

                    let categories = shownCategories
                    let matches = shownMatches

                    if !query.isEmpty, !matches.isEmpty {
                        Section(header: SectionPillHeader(title: String(localized: "MATCHING DUAS"), count: matches.count, icon: "magnifyingglass")) {
                            // Every match, as the header counts them (the first 30 only, until 2026-12-26), and
                            // each opens its chapter AT the dua, as a match from the tab's own search does.
                            ForEach(matches) { entry in
                                NavigationLink(destination: LazyDestination {
                                    DuaCollectionView(collection: Self.collection(for: library.categories.first { $0.id == entry.categoryID } ?? HisnDuasStore.Category(id: entry.categoryID, number: "", label: entry.title, arabic: "", count: 1), library: library), opening: entry.id)
                                }) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(library.categories.first { $0.id == entry.categoryID }?.displayLabel ?? entry.title)
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(accent)
                                        HighlightedSnippet(source: entry.translation, term: searchText, font: .subheadline, accent: accent, fg: .primary)
                                            .lineLimit(3)
                                            .leftToRightContent()
                                    }
                                }
                            }
                        }
                    }

                    Section(header: SectionPillHeader(title: String(localized: "EVERY SITUATION"), count: categories.count, icon: "square.grid.2x2")) {
                        if categories.isEmpty, matches.isEmpty {
                            EmptyStateView("No duas match your search.", symbol: "magnifyingglass")
                        }
                        if showsGrid {
                            situationTiles(categories, library: library)
                        } else {
                            // Identified by the rail's row id: an `.id` on the link itself never
                            // reached the List, so a jump to it did nothing.
                            ForEach(categories, id: \.railRowID) { category in
                                NavigationLink(destination: LazyDestination { DuaCollectionView(collection: Self.collection(for: category, library: library)) }) {
                                    HStack(spacing: 10) {
                                        Text(category.number.localizedDigits)
                                            .font(.caption2.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .frame(width: 30, alignment: .leading)
                                        VStack(alignment: .leading, spacing: 2) {
                                            HighlightedSnippet(source: category.displayLabel, term: searchText, font: .subheadline, accent: accent, fg: .primary)
                                            // The Arabic title once, in the Arabic interface.
                                            if category.displayLabel != category.arabic {
                                                Text(appearance.tashkeel(category.arabic))
                                                    .arabicName(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Spacer(minLength: 8)
                                        Text("\(category.count)")
                                            .font(.caption2.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .hiddenInSimple(.sectionCounts)
                                    }
                                }
                                .scrollDownRow(situationRowID(category, library: library), isResult: !query.isEmpty)
                            }
                        }
                    }

                    if query.isEmpty {
                        Section(footer:
                            Text("Hisn al-Muslim texts and references from the islamic.app Dhikr API; recitations by hisnmuslim.com. Ported from the Tilawa app by Jamil Hammoudeh, with permission.")
                        ) { EmptyView() }
                    }
                } else {
                    Section {
                        LoadingStateView(message: nil, symbol: "text.book.closed", size: .page)
                    }
                }
            }
            .themedListRowBackground()
        }
        #if os(iOS)
        .jumpIndexRailRoom(railItems)
        #endif
        .applyConditionalListStyle(disableNowPlayingInset: true)
        .compactListSectionSpacing()
        #if os(iOS)
        .jumpIndexRail(railItems, accessibilityName: String(localized: "Situation index"), proxy: proxy) { item -> String? in
            guard shownCategories.indices.contains(item.id) else { return nil }
            let chunk = Self.situationChunk
            return showsGrid
                ? Self.situationGridRowID(item.id - item.id % chunk)
                : shownCategories[item.id].railRowID
        }
        #endif
        }
        .adaptiveSafeArea(edge: .bottom) {
            SearchBarWithShare(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                               placeholder: String(localized: "Search Hisn al-Muslim"),
                               share: PageShare(link: .resource("commonDuas"), title: String(localized: "Dua & Supplications")))
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        .navigationTitle("Hisn al-Muslim")
        .navigationBarTitleDisplayMode(.inline)
        .islamSettingsToolbar()
        .pushDestination(item: $pushedCollection) { DuaCollectionView(collection: $0) }
        #if DEBUG
        // `-openHisnSituation <number>`: lands on one situation's page (al-Qahtani's chapter number),
        // the only way to screenshot one without a tap.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            guard let at = args.firstIndex(of: "-openHisnSituation"), args.indices.contains(at + 1) else { return }
            let number = args[at + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                guard let library = HisnDuasStore.shared.loaded(),
                      let category = library.categories.first(where: { $0.number == number }) else { return }
                pushedCollection = Self.collection(for: category, library: library)
            }
        }
        #endif
        .scrollDownHost($searchText)
        .onChange(of: searchText) { _ in scheduleFilter() }
        .task {
            guard library == nil else { return }
            library = await Task.detached(priority: .userInitiated) { HisnDuasStore.shared.loaded() }.value
            applyFilter()
        }
    }

    /// The row a situation has once the search is over: its own, or in the grid the row its tile sits in.
    private func situationRowID(_ category: HisnDuasStore.Category, library: HisnDuasStore.Library) -> String {
        guard gridMode, let place = library.categories.firstIndex(where: { $0.id == category.id }) else { return category.railRowID }
        return Self.situationGridRowID(place - place % Self.situationChunk)
    }

    /// The shelves of the day as tiles, one grid row per List row (`tileGridChunk`).
    @ViewBuilder
    private func shelfTiles(_ library: HisnDuasStore.Library) -> some View {
        let shelves = library.collections
        let columns = shelfColumns
        // Six shelves across on a wide page, twice the phone's three.
        let wide = dynamicTypeSize.isAccessibilitySize ? nil : WideColumns(6, tile: 108)
        let chunk = tileGridChunk(columns: columns, wide: wide?.count ?? 0)
        ForEach(Array(stride(from: 0, to: shelves.count, by: chunk)), id: \.self) { start in
            SummaryTileGrid(columns: columns, wide: wide) {
                ForEach(shelves[start..<min(start + chunk, shelves.count)]) { shelf in
                    DuaShelfTile(title: shelf.displayLabel,
                                 systemImage: shelf.systemImage,
                                 // The Arabic title once: in the Arabic interface it IS the title.
                                 caption: shelf.displayLabel != shelf.arabic ? appearance.tashkeel(shelf.arabic) : nil,
                                 count: shelf.entryIDs.count,
                                 captionLines: 1,
                                 scene: DuaScenes.titled[shelf.label]) {
                        if pushedCollection == nil { pushedCollection = Self.collection(for: shelf, library: library) }
                    }
                }
            }
            .tileGridChunkRow(start: start, count: shelves.count, chunk: chunk)
        }
    }

    /// Every situation as a tile, one grid row per List row, each row with an id the situation
    /// rail lands on (a tile's own id is unknown to the List until its row is built).
    @ViewBuilder
    private func situationTiles(_ categories: [HisnDuasStore.Category], library: HisnDuasStore.Library) -> some View {
        let chunk = Self.situationChunk
        ForEach(Array(stride(from: 0, to: categories.count, by: chunk)), id: \.self) { start in
            SummaryTileGrid(columns: Self.situationColumns, wide: Self.situationWideColumns) {
                ForEach(categories[start..<min(start + chunk, categories.count)]) { category in
                    HisnSituationTile(category: category) {
                        if pushedCollection == nil { pushedCollection = Self.collection(for: category, library: library) }
                    }
                }
            }
            .tileGridChunkRow(start: start, count: categories.count, chunk: chunk)
            .id(Self.situationGridRowID(start))
        }
    }

    #if os(iOS)
    /// The situation rail's stops by al-Qahtani's chapter numbers, for 40 situations or more. Counted
    /// by place instead should a number ever be missing or out of order.
    private static func situationRailItems(_ categories: [HisnDuasStore.Category]) -> [JumpIndexItem] {
        guard categories.count >= 40 else { return [] }
        let printed = categories.compactMap { Int($0.number) }
        let numbers = printed.count == categories.count && printed == printed.sorted() ? printed : Array(1...categories.count)
        return JumpIndexItem.numberedStops(numbers) { categories[$0].displayLabel }
    }
    #endif

    /// `typed` is the search as typed, marks and all, for `TashkeelRank` (`query` is folded).
    private static func filter(_ library: HisnDuasStore.Library?, query: String, typed: String) -> (categories: [HisnDuasStore.Category], matches: [HisnDuasStore.Entry]) {
        guard let library else { return ([], []) }
        guard !query.isEmpty else { return (library.categories, []) }
        let spellings = RemembranceSearch.spellings(of: query)
        let categories = SearchRank.sorted(library.categories.filter { category in
            RemembranceSearch.blob(category.label + " " + category.displayLabel + " " + category.arabic).containsAny(of: spellings)
        }, by: typed) { [$0.label, $0.arabic] }
        let matches = zip(library.entries, library.searchBlobs).filter { $0.1.containsAny(of: spellings) }.map { $0.0 }
        return (categories, TashkeelRank.sorted(matches, by: typed) { [$0.arabic] })
    }

    private func applyFilter() {
        let result = Self.filter(library, query: query, typed: searchText)
        shownCategories = result.categories
        shownMatches = result.matches
    }

    private func scheduleFilter() {
        filterTask?.cancel()
        filterTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }
            applyFilter()
        }
    }
}

/// The day's dua from Hisn al-Muslim, on the dua screen's front page.
/// Where the Dua of the Day card's buttons lead; the host List pushes it (one destination per List).
enum HisnDuaCardDoor {
    case dailyHub
    case collection(DuaCollection)
}

struct HisnDuaOfTheDayCard: View {
    private let settings = Settings.shared
    @Environment(\.layoutDirection) private var layoutDirection
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let entry: HisnDuasStore.Entry
    let category: HisnDuasStore.Category?
    let library: HisnDuasStore.Library
    /// Opens a door; the card holds no links of its own (a List row may hold one at most).
    let open: (HisnDuaCardDoor) -> Void

    var body: some View {
        // The dua rows' own layout (`AdhkarRow`) under the card's name: the situation's capsule and the play
        // button, the Arabic, the meaning, the citation. The capsule is the door to the situation's other
        // duas; a worded link at the foot of the card said the same thing again (until 2026-12-14).
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                cardName
                Spacer(minLength: 8)
                // Everything of the day on one screen (2026-09-16): the door every daily card carries,
                // chevron-less so the row keeps its edge clean.
                Button {
                    settings.hapticFeedback()
                    open(.dailyHub)
                } label: {
                    DailyHubDoorLabel()
                }
                .buttonStyle(.borderless)
                .hiddenInSimple(.cardTodayPills)
            }
            .font(.caption2.weight(.bold))
            .foregroundColor(settings.accentColor.color)

            #if os(iOS)
            if let scene = category.flatMap({ DuaScenes.chapter($0.id) }) {
                SceneBanner(scene: scene, corner: 14)
            }
            #endif

            if category != nil || entry.audio != nil {
                HStack(alignment: .top, spacing: 8) {
                    if let category {
                        situationDoor(category)
                    }
                    Spacer(minLength: 0)
                    if let audio = entry.audio {
                        HisnDuaAudioButton(url: audio, round: true)
                    }
                }
            }

            Text.islamArabic(entry.saidArabic, highlightAllah: settings.highlightAllahNamesIslam)
                .font(.custom(settings.nonQuranArabicFontName, size: settings.islamArabicSize(28)))
                .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                // The Arabic sits on the right in both interfaces: there the leading edge is the right.
                .multilineTextAlignment(layoutDirection == .rightToLeft ? .leading : .trailing)
                .frame(maxWidth: .infinity, alignment: layoutDirection == .rightToLeft ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)

            Text(entry.saidTranslation)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                .leftToRightContent()

            if !entry.sourceLine.isEmpty {
                #if os(iOS)
                DuaSourceButton(target: .narration(entry.narration)) {
                    Text(entry.sourceLine)
                        .font(.caption)
                        .lineLimit(2)
                }
                #else
                Text(entry.sourceLine)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                #endif
            }
            DuaGradeLine(grades: entry.grades)
        }
        .padding(.vertical, 6)
        .textSelection(.enabled)
    }

    /// The situation the dua belongs to, as the capsule that opens the rest of its duas.
    private func situationDoor(_ category: HisnDuasStore.Category) -> some View {
        Button {
            settings.hapticFeedback()
            open(.collection(HisnDuaLibraryView.collection(for: category, library: library)))
        } label: {
            HStack(spacing: 5) {
                Text(category.displayLabel)
                    .font(.caption.weight(.semibold))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.bold))
                    .accessibilityHidden(true)
            }
            .foregroundColor(settings.accentColor.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .frame(minHeight: 28)
            .contentSurface(interactive: false, inRow: true, chip: .caption2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityHint(Text("More duas for this situation"))
    }

    /// The card's name, beside the Today pill.
    private var cardName: some View {
        HStack(spacing: 6) {
            Image(systemName: "sun.max.fill")
            Text("DUA OF THE DAY")
        }
    }
}
#endif

#if os(iOS)
// MARK: - A dua's source

/// A dua's citation as a button that opens its source (`DuaSourceSheet`): the row shows only the words
/// said, and the citation is the way to the whole narration or ayah. The sheet hangs on this one
/// button, never on a Section (`sheet-on-section-double-bridge`). Borderless, so a row with a Listen
/// button beside it keeps both taps.
struct DuaSourceButton<Label: View>: View {
    @Environment(\.appearance) private var appearance
    let target: DuaSourceTarget
    /// The round chevron after the citation. A label that draws its own (the row's capsule) turns it off.
    var showsMark = true
    @ViewBuilder let label: () -> Label

    @State private var showing = false

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            showing = true
        } label: {
            HStack(spacing: 4) {
                // A button centres its lines; a citation that wraps reads from its leading edge.
                // `Color.secondary`, not `.secondary`: inside a borderless button the bare style is a
                // faded tint, and the citation came out in dim green.
                label()
                    .foregroundStyle(Color.secondary)
                    .multilineTextAlignment(.leading)
                if showsMark {
                    Image(systemName: "chevron.forward.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(appearance.accent)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityHint(Text("Shows the full source"))
        .sheet(isPresented: $showing) {
            DuaSourceSheet(target: target)
        }
    }
}

/// How a dua's narration is graded, in the hadith rows' own line: the verdict of the grader the app goes by
/// first and in its colour. Nothing where the words are not a hadith: their note says whose they are. A tap
/// explains the grade and the graders' terms, as under a hadith.
struct DuaGradeLine: View {
    let grades: [DuaGrade]
    var font: Font = .caption

    @Environment(\.appearance) private var appearance

    var body: some View {
        #if HAS_HADITH
        if !grades.isEmpty {
            let given = grades.map { (name: $0.name, grade: $0.grade) }
            // A dua from one of the two Sahihs names its book in the grader's place: the grade is the book's.
            let isFromSahih = grades.allSatisfy { $0.name == "Al-Bukhari" || $0.name == "Muslim" }
            HadithGradeExplainer(grades: given,
                                 verdicts: HadithVerdicts(slug: isFromSahih ? "bukhari" : "", grades: given, grader: .current),
                                 accent: appearance.accent) {
                HadithGradeLine(grades: given, font: font)
            }
        }
        #endif
    }
}

/// The whole text behind a dua's citation: the narration a Hisn al-Muslim dua is taught in, the ayah
/// a Quran dua quotes, the narration on the shelf a hadith dua quotes, each with Open in Quran or Open
/// in Hadith where the app has the tab.
struct DuaSourceSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let target: DuaSourceTarget

    /// A Quran or shelf source's words, read on appear (a hadith pack decompresses a block).
    @State private var quran: QuranQuoteText?
    @State private var hadith: HadithQuoteText?
    @State private var looked = false

    var body: some View {
        SheetNavigationContainer {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    content
                }
                .padding(20)
                .textSelection(.enabled)
            }
            .navigationTitle("Source")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        .smallMediumSheetPresentation()
        .task { await look() }
    }

    @ViewBuilder
    private var content: some View {
        switch target {
        case .narration(let narration):
            eyebrow(narration.isExcerpt ? String(localized: "THE FULL NARRATION") : String(localized: "AS HISN AL-MUSLIM GIVES IT"))
            arabic(Text.islamArabic(narration.arabic, highlightAllah: settings.highlightAllahNamesIslam)
                    .font(.custom(settings.nonQuranArabicFontName, size: settings.islamArabicSize(24))),
                   custom: settings.islamUsesCustomArabicFace)
            if !narration.transliteration.isEmpty, narration.transliteration != "--" {
                Text(narration.transliteration)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
            }
            Text(narration.translation)
                .font(.prose)
                .fixedSize(horizontal: false, vertical: true)
                .leftToRightContent()
            if !narration.benefits.isEmpty {
                Text(narration.benefits)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
            }
            citation(narration.reference, prefix: String(localized: "Hisn al-Muslim"))
            DuaGradeLine(grades: narration.grades, font: .footnote)
            if let shelf = narration.shelf { shelfDoor(shelf) }

        case .quran(let reference):
            eyebrow(String(localized: "THE FULL AYAH"))
            if let quran {
                arabic(Text(settings.cleanedQuranArabic(quran.arabic))
                        .font(Font.arabic(settings.quranDisplayFontName, size: 26)),
                       custom: settings.quranDisplayUsesCustomArabicFace)
                Text(quran.english)
                    .font(.prose)
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
            } else if looked {
                missing
            }
            citation(QuranSurahNames.naming("Quran \(reference)"), prefix: nil)
            if let parsed = QuranQuoteReference(reference),
               let link = AppLink(key: "quran", value: "\(parsed.surah):\(parsed.runs.first?.lowerBound ?? 1)") {
                OpenInTabButton(link: link)
            }

        case let .shelf(link, cite):
            eyebrow(String(localized: "THE FULL NARRATION"))
            if let hadith {
                arabic(Text.islamArabic(hadith.arabic, highlightAllah: settings.highlightAllahNamesIslam)
                        .font(.custom(settings.nonQuranArabicFontName, size: settings.islamArabicSize(22))),
                       custom: settings.islamUsesCustomArabicFace)
                if !hadith.narrator.isEmpty {
                    Text(hadith.narrator)
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .leftToRightContent()
                }
                Text(hadith.text)
                    .font(.prose)
                    .fixedSize(horizontal: false, vertical: true)
                    .leftToRightContent()
            } else if looked {
                missing
            }
            citation(cite, prefix: nil)
            shelfDoor(link)
        }
    }

    /// Open in Hadith, on the narration `link` names.
    @ViewBuilder
    private func shelfDoor(_ link: String) -> some View {
        if let parsed = HadithQuoteReference(link),
           let appLink = AppLink(key: "hadith", value: "\(parsed.slug):\(parsed.numbered.map { "id-\($0)" } ?? parsed.citation.lowercased())") {
            OpenInTabButton(link: appLink)
        }
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.bold))
            .tracking(AppLanguage.letterSpacing(0.8))
            .foregroundColor(settings.accentColor.color)
    }

    /// The Arabic on the right in both interfaces.
    private func arabic(_ text: some View, custom: Bool) -> some View {
        text
            .arabicFontDesign(custom: custom)
            .multilineTextAlignment(.trailing)
            .lineSpacing(8)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, .leftToRight)
    }

    private func citation(_ text: String, prefix: String?) -> some View {
        Text(prefix.map { "\($0) · \(text)" } ?? text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .leftToRightContent(!text.isMostlyArabicScript)
    }

    private var missing: some View {
        Text("The source's text is not in this app.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    private func look() async {
        switch target {
        case .narration:
            break
        case .quran(let reference):
            if let parsed = QuranQuoteReference(reference) {
                quran = await Task.detached(priority: .userInitiated) { QuranQuoteSource.resolve(parsed) }.value
            }
        case .shelf(let link, _):
            if let parsed = HadithQuoteReference(link) {
                hadith = await HadithQuoteSource.resolve(parsed)
            }
        }
        looked = true
    }
}
#endif

#if os(iOS)
// MARK: - Duas in the Islam tab's search

/// The Islam tab's search over the duas themselves (Abu, 2026-12-24, of finding a dua there by its words: "Yes"):
/// the Dua page's collections and the whole Fortress, by their Arabic, their transliteration or their meaning.
enum DuaSearch {
    /// The page a dua stands on.
    enum Place {
        case collection(DuaCollection)
        case chapter(HisnDuasStore.Category)

        /// "Duas \u{203A} Travel", "Fortress of the Muslim \u{203A} When waking up".
        var caption: String {
            switch self {
            case .collection(let collection): return String(localized: "Duas") + " \u{203A} " + collection.displayTitle
            case .chapter(let category): return String(localized: "Fortress of the Muslim") + " \u{203A} " + category.displayLabel
            }
        }
    }

    struct Hit: Identifiable {
        let item: DuaItem
        let place: Place
        /// The dua cut around the match, and the line under it: the meaning, or the transliteration where that is
        /// what was typed.
        let arabic: String
        let latin: String
        let matchesArabic: Bool

        var id: String { item.id }
    }

    /// A dua ready to be asked: its words as the tab's articles are folded. Not its citation: a search for "Muslim"
    /// is not a search for every dua Muslim narrates.
    private struct Row {
        let item: DuaItem
        let place: Place
        let latin: String
        let arabic: String
    }

    nonisolated(unsafe) private static var kept: [Row]?
    private static let lock = NSLock()

    /// The duas' words were read again (another translation): the rows are folded from the new ones.
    static func forget() {
        lock.lock(); defer { lock.unlock() }
        kept = nil
    }

    /// `collections`: `DuaLibrary.loaded()`. The Fortress gives many of the same duas; one said word for word the
    /// same is listed once, on the Dua page's own shelf.
    private static func rows(_ collections: [DuaCollection]) -> [Row] {
        lock.lock(); defer { lock.unlock() }
        if let kept { return kept }
        var seen = Set<String>()
        var rows: [Row] = []
        func add(_ item: DuaItem, _ place: Place, typed: String?) {
            let arabic = [item.arabicText, typed ?? ""].flatMap(RemembranceSearch.spelledOut).map(IslamArticles.fold)
            guard let said = arabic.first?.filter(\.isLetter), seen.insert(said).inserted else { return }
            rows.append(Row(item: item, place: place, latin: [item.translation, item.transliteration].map(IslamArticles.fold).joined(separator: "\n"),
                            arabic: arabic.joined(separator: "\n")))
        }
        for collection in collections {
            for item in collection.items { add(item, .collection(collection), typed: nil) }
        }
        if HisnDuasStore.isBundled, let library = HisnDuasStore.shared.loaded() {
            let chapters = Dictionary(library.categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for entry in library.entries {
                guard let chapter = chapters[entry.categoryID] else { continue }
                add(entry.asDuaItem, .chapter(chapter), typed: entry.isExcerpt ? nil : entry.typed)
            }
        }
        kept = rows
        return rows
    }

    /// The duas that carry the query by the tab's own rules, the ones that say it word for word first. Parses the
    /// Fortress on first use: never on the main thread.
    static func hits(_ typed: String, collections: [DuaCollection], filters: IslamSearchFilters = IslamSearchFilters()) -> [Hit] {
        // A library or a topic picked under Search In is a search of the articles.
        guard filters.shows(.duas), filters.homes.isEmpty, filters.groups.isEmpty else { return [] }
        let query = IslamSearchQuery(typed, filters: filters)
        guard !query.words.isEmpty, query.reference == nil else { return [] }
        var whole: [Row] = [], scattered: [Row] = []
        for row in rows(collections) {
            if Task.isCancelled { return [] }
            if let letters = query.letters,
               !letters.hold(in: [row.item.arabicText, row.item.transliteration, row.item.translation].joined(separator: " \u{2013} ")) { continue }
            guard query.matches(row.latin, row.arabic) else { continue }
            if query.words.count > 1, query.saysWhole(row.latin) || query.saysWhole(row.arabic) {
                whole.append(row)
            } else {
                scattered.append(row)
            }
        }
        // Typed with its marks: the duas that carry the same marks first, as on the Dua page.
        return [whole, scattered].flatMap { TashkeelRank.sorted($0, by: typed) { [$0.item.arabicText] } }.map { hit($0, for: query) }
    }

    private static func hit(_ row: Row, for query: IslamSearchQuery) -> Hit {
        func flat(_ text: String) -> String { text.replacingOccurrences(of: "\n", with: " ") }
        let arabic = flat(row.item.arabicText), translation = flat(row.item.translation), transliteration = flat(row.item.transliteration)
        // The spelling that has the words together, where one does: سُبۡحَٰنَ ٱلَّذِي is typed with a full alif, and the first
        // سبحان as it is written may be another line's.
        let written = query.saysWhole(IslamArticles.fold(arabic.replacingOccurrences(of: "\u{0670}", with: "\u{0627}")))
        let said = IslamArticleSearch.locate(query, in: arabic, daggerAsAlif: written) ?? IslamArticleSearch.locate(query, in: arabic, daggerAsAlif: !written)
        let meant = IslamArticleSearch.locate(query, in: translation)
        let sounded = meant == nil && said == nil ? IslamArticleSearch.locate(query, in: transliteration) : nil
        return Hit(item: row.item, place: row.place,
                   arabic: IslamArticleSearch.window(arabic, around: said, radius: 60),
                   latin: sounded != nil || translation.isEmpty ? IslamArticleSearch.window(transliteration, around: sounded, radius: 80)
                                                                : IslamArticleSearch.window(translation, around: meant, radius: 80),
                   matchesArabic: said != nil)
    }
}

/// The duas a search on the Islam tab found: the first few, and the rest a tap away.
struct DuaSearchSection: View {
    let query: String
    let hits: [DuaSearch.Hit]
    let wordRule: SearchWordRule
    let onScrollTo: () -> Void

    private static let few = 3
    @State private var showsAll = false

    var body: some View {
        if !hits.isEmpty {
            Section(header: SectionPillHeader(title: String(localized: "Duas").localizedUppercase, count: hits.count,
                                              icon: "magnifyingglass", countText: SearchResultCount.text(hits.count, .dua))) {
                ForEach(showsAll ? hits : Array(hits.prefix(Self.few))) { hit in
                    DuaSearchRow(hit: hit, query: query, onScrollTo: onScrollTo)
                        .environment(\.searchWordRule, wordRule)
                }
                if hits.count > Self.few {
                    ShowMoreRow(expanded: $showsAll, total: hits.count, noun: "", translated: true)
                }
            }
            .onChange(of: query) { _ in showsAll = false }
        }
    }
}

/// One dua found: where it stands, the words around the match, and what they mean. Opens its page on it.
private struct DuaSearchRow: View {
    @Environment(\.appearance) private var appearance

    let hit: DuaSearch.Hit
    let query: String
    let onScrollTo: () -> Void

    var body: some View {
        ColumnLink {
            destination
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(hit.place.caption)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .lineLimit(2)

                if !hit.arabic.isEmpty {
                    HighlightedSnippet(source: appearance.tashkeel(hit.arabic, searched: true).decomposingAlefMadda, term: query,
                                       font: appearance.islamArabicFont(base: 18, relativeTo: .body),
                                       accent: appearance.accent, fg: .primary, lineLimit: 2, guaranteeMatch: hit.matchesArabic)
                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                HighlightedSnippet(source: hit.latin, term: query, font: .subheadline, accent: appearance.accent,
                                   fg: .secondary, lineLimit: 3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .leftToRightContent()
            .padding(.vertical, 4)
        }
        .contextMenu {
            Button {
                Settings.shared.hapticFeedback()
                AppClipboard.copy(hit.item.arabicText.sentTashkeel)
            } label: {
                Label("Copy Arabic", systemImage: "doc.on.doc")
            }
            Button {
                Settings.shared.hapticFeedback()
                AppClipboard.copy(hit.item.translation)
            } label: {
                Label("Copy Translation", systemImage: "doc.on.doc")
            }
        }
        .swipeActions(edge: .leading) { ScrollDownButton(action: onScrollTo) }
    }

    @ViewBuilder
    private var destination: some View {
        switch hit.place {
        case .collection(let collection):
            DuaCollectionView(collection: collection, opening: hit.item.id)
        case .chapter(let category):
            // In memory: the search that found the dua read the book.
            if let library = HisnDuasStore.shared.libraryIfLoaded {
                DuaCollectionView(collection: HisnDuaLibraryView.collection(for: category, library: library), opening: hit.item.id)
            }
        }
    }
}
#endif
