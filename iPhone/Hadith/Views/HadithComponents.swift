import SwiftUI

// Shared hadith pieces: the settings sheet, reference resolution, the hadith row, bookmark rows and
// tiles, the detail screen, immersive full-screen reading, and the Share Hadith sheet.

#if os(iOS)

// MARK: - Reference resolution ("bukhari 5")

/// Loads the book, resolves the reference, and shows the hadith - the landing screen for "bukhari 5"-style
/// lookups and for bookmarked hadiths.
struct HadithReferenceView: View {
    private let settings = Settings.shared
    @ObservedObject private var store = HadithStore.shared

    let book: HadithCatalogBook
    /// 1-based chapter position when the lookup was "book C:N"; nil for a plain hadith number.
    let chapter: Int?
    let hadith: Int
    /// The citation's variant letter when the lookup carried one ("muslim 8a" -> "a"). Only
    /// meaningful without `chapter`.
    var suffix: String? = nil
    /// "muslim introduction 9": the number is the Introduction chapter's own (Sahih Muslim).
    var introduction: Bool = false
    /// Interpret `hadith` as the internal row number (idInBook), never as a citation - for records
    /// saved by row key whose hadith can no longer be resolved directly. Without this, a stale row
    /// key in a drifted book would be read citation-first and could open a DIFFERENT hadith.
    var byRowNumber: Bool = false

    /// The book, opened straight from its bundled pack - synchronous and instant, so this screen has
    /// no loading state and cannot fail for want of a network.
    private var data: HadithBookData? { store.book(book) }

    private var resolved: HadithBookData.Hadith? {
        guard let data else { return nil }
        if let chapter { return data.hadith(chapterPosition: chapter, position: hadith) }
        if byRowNumber { return data.hadith(numbered: hadith) }
        // Citation-first: "muslim 8" is the hadith CITED 8 (standard sunnah.com numbering), falling
        // back to the internal row number for the books that have no citations.
        return data.hadith(referenced: hadith, suffix: suffix, introduction: introduction)
    }

    /// The number as the user asked for it - base plus any variant letter ("8a").
    private var requestedNumber: String { "\(introduction ? String(localized: "Introduction") + " " : "")\(hadith)\(suffix ?? "")" }

    var body: some View {
        Group {
            if let data {
                if let resolved {
                    // The Quran search's way: land in the CHAPTER, scrolled to the hadith itself.
                    if let resolvedChapter = data.chapters.first(where: { $0.id == resolved.chapterId }) {
                        HadithChapterView(
                            book: book,
                            bookData: data,
                            chapter: resolvedChapter,
                            scrollToHadithId: resolved.idInBook
                        )
                    } else {
                        List {
                            Section {
                                HadithRow(book: book, hadith: resolved)
                                    .equatable()
                            }
                            .themedListRowBackground()
                        }
                        .applyConditionalListStyle()
                    }
                } else {
                    EmptyStateView(chapter.map { "No hadith \(hadith) in chapter \($0) of \(book.displayTitle)." }
                                   ?? "No hadith numbered \(HadithCatalogBook.displayNumber(requestedNumber)) in \(book.displayTitle).",
                                   symbol: "number", size: .page)
                        .padding()
                }
            } else {
                // The pack is bundled, so this only shows if its file is missing from the app itself.
                EmptyStateView("\(book.displayTitle) could not be opened.", symbol: "book.closed", tint: .orange, size: .page)
                    .padding()
            }
        }
        .navigationTitle(book.displayReference(chapter.map { "\($0):\(hadith)" } ?? requestedNumber))
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension HadithReferenceView {
    /// A reference screen aimed at exactly this ALREADY-RESOLVED hadith: by its citation when it has
    /// one (the number `hadith(referenced:)` resolves citation-first), by its internal row number
    /// otherwise. The fallback call sites (a hit whose chapter can't be found) used to pass
    /// `idInBook` straight in, which citation-first resolution would now read as a citation.
    init(book: HadithCatalogBook, resolved: HadithBookData.Hadith) {
        if let citation = resolved.citation,
           let parsed = HadithBookData.citationNumber(inQuery: citation) {
            self.init(book: book, chapter: nil, hadith: parsed.base, suffix: parsed.suffix)
        } else {
            // No citation on the source hadith: its idInBook must be read as a ROW number, or an
            // uncited row inside a cited book (Muslim's muqaddimah) could resolve to the hadith
            // that happens to be CITED with that base.
            self.init(book: book, chapter: nil, hadith: resolved.idInBook, byRowNumber: true)
        }
    }
}

// MARK: - One hadith

extension Settings {
    /// One string folding every Settings field a hadith row's body reads - the hadith counterpart of
    /// `ayahRenderSettingsSignature`. Equatable hadith rows compare it so an appearance change still
    /// re-renders them, while an unrelated invalidation of their parent skips the long-text body.
    var hadithRenderSettingsSignature: String {
        // Memoized until the next publish (Phase 10.3): nine `@AppStorage` reads per row init, per
        // parent pass; the Quran twin has had this memo since Phase 1.
        if Thread.isMainThread, let cached = hadithSignatureCache { return cached }
        let signature = computeHadithRenderSettingsSignature()
        if Thread.isMainThread { hadithSignatureCache = signature }
        return signature
    }

    private func computeHadithRenderSettingsSignature() -> String {
        [
            showHadithArabic ? "1" : "0",
            showHadithEnglish ? "1" : "0",
            hadithChainFirst ? "1" : "0",
            hadithChainHidden ? "1" : "0",
            hadithChainOneLine ? "1" : "0",
            showHadithChainCounts ? "1" : "0",
            showHadithArabicGrade ? "1" : "0",
            hadithGrader,
            hideHadithTashkeel ? "1" : "0",
            "\(arabicWriting.rawValue)",
            hideHadithDots ? "1" : "0",
            hadithBeginnerMode ? "1" : "0",
            highlightAllahNamesHadith ? "1" : "0",
            useFontArabic ? "1" : "0",
            nonQuranArabicFontName,
            "\(hadithArabicFontSize)",
            "\(hadithEnglishFontSize)",
            accentColor.rawValue,
            customAccentColorHex
        ].joined(separator: "|")
    }
}

/// What one grader's verdict says, on the four rungs of the scale of authenticity (the Sciences of
/// Hadith ladder, `HadithGrade`), weakest first so a range reads from low to high (Abu, 2026-11-30: "for
/// each rating u know how we have it be accent color? Instead color it based off what it says"). The
/// verdicts stay sunnah.com's own words; this only reads which rung they name, the same way for the
/// colours, the grade chip and the search's grade filter.
enum HadithVerdictTier: Int, Comparable, CaseIterable, Identifiable {
    case mawdoo = 0, daif, hasan, sahih

    var id: Int { rawValue }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    var title: String {
        switch self {
        case .sahih: return String(localized: "Sahih")
        case .hasan: return String(localized: "Hasan")
        case .daif: return String(localized: "Da'if")
        case .mawdoo: return String(localized: "MawDoo‘")
        }
    }

    var arabic: String {
        switch self {
        case .sahih: return "صَحِيح"
        case .hasan: return "حَسَن"
        case .daif: return "ضَعِيف"
        case .mawdoo: return "مَوضُوع"
        }
    }

    /// What the rung means, in a line (the ladder's definitions, shortened).
    var meaning: String {
        switch self {
        case .sahih: return String(localized: "Authentic: an unbroken chain of upright narrators with precise memory, and no hidden defect.")
        case .hasan: return String(localized: "Good: the same, with a narrator's memory a little lighter. Accepted, as the Sahih is.")
        case .daif: return String(localized: "Weak: a condition is missing, such as a break in the chain or a weak narrator. Not established as his words.")
        case .mawdoo: return String(localized: "Fabricated: invented and attributed to the Prophet ﷺ.")
        }
    }

    /// The ladder's colours, green to red down the scale, each made to read as text in light and dark
    /// as the accent is (`AccentContrast`).
    var color: Color {
        switch self {
        case .sahih: return Self.colors.sahih
        case .hasan: return Self.colors.hasan
        case .daif: return Self.colors.daif
        case .mawdoo: return Self.colors.mawdoo
        }
    }

    /// Worked out once: a dynamic colour made per read would equal only itself and fail every row's `==`.
    private static let colors: (sahih: Color, hasan: Color, daif: Color, mawdoo: Color) = {
        #if os(iOS)
        return (AccentContrast.legibleColor(.systemGreen), AccentContrast.legibleColor(.systemTeal),
                AccentContrast.legibleColor(.systemOrange), AccentContrast.legibleColor(.systemRed))
        #else
        return (.green, .teal, .orange, .red)
        #endif
    }()

    // MARK: Reading a verdict

    private static let gradeWords: [String: HadithVerdictTier] = [
        "sahih": .sahih, "saheeh": .sahih, "hasan": .hasan,
        "daif": .daif, "daeef": .daif, "weak": .daif, "munkar": .daif, "shadh": .daif, "matruk": .daif, "matrook": .daif,
    ]
    private static let fabricatedStems = ["mawdu", "maudu", "mawdoo", "fabricat", "batil", "baatil"]
    private static let cacheLock = NSLock()
    nonisolated(unsafe) private static var cache: [String: Int8] = [:]

    /// The rung a verdict names, or nil for one that names none ("Mauquf", "Maqtu"). Where a verdict
    /// grades the chain and the hadith apart, the hadith's grade is the one: "Hasan because of
    /// corroborating evidence; this is a Da'if isnad" is hasan, "Sanad Da'if wal-Hadith Sahih" is sahih;
    /// "Hasan Sahih" is sahih. Otherwise the first grade word, as graders lead with their verdict.
    /// Scripts/build_hadith_attribution.py's audit read every one of the shelf's 2,326 verdicts this way.
    static func of(_ verdict: String) -> HadithVerdictTier? {
        cacheLock.lock()
        let cached = cache[verdict]
        cacheLock.unlock()
        if let cached { return cached < 0 ? nil : HadithVerdictTier(rawValue: Int(cached)) }
        let found = read(verdict)
        cacheLock.lock()
        cache[verdict] = Int8(found?.rawValue ?? -1)
        cacheLock.unlock()
        return found
    }

    private static func read(_ verdict: String) -> HadithVerdictTier? {
        let folded = verdict.lowercased()
            .replacingOccurrences(of: "ī", with: "i").replacingOccurrences(of: "ā", with: "a")
            .filter { $0 != "'" && $0 != "\u{2019}" && $0 != "`" && $0 != "\u{02BB}" }
        let words = folded.split(whereSeparator: { !$0.isLetter }).map(String.init)
        if words.contains(where: { word in fabricatedStems.contains { word.hasPrefix($0) } })
            || folded.contains("no basis") || folded.contains("la asla") {
            return .mawdoo
        }
        func grade(_ index: Int) -> HadithVerdictTier? { words.indices.contains(index) ? gradeWords[words[index]] : nil }
        let isHadith: (String) -> Bool = { $0 == "hadith" || $0 == "hadeeth" }
        // The hadith's own verdict: "hadith (is) X", then "X hadith".
        for index in words.indices where isHadith(words[index]) {
            if let found = grade(index + 1) ?? (words.indices.contains(index + 1) && words[index + 1] == "is" ? grade(index + 2) : nil) {
                return found
            }
        }
        for index in words.indices where isHadith(words[index]) {
            if let found = grade(index - 1) { return found }
        }
        // Raised by other routes: the raised grade.
        for index in words.indices {
            guard let found = grade(index), found >= .hasan else { continue }
            let next = words.indices.contains(index + 1) ? words[index + 1] : ""
            let after = words.indices.contains(index + 2) ? words[index + 2] : ""
            let third = words.indices.contains(index + 3) ? words[index + 3] : ""
            if (next == "because" && after == "of" && third.hasPrefix("corroborat")) || next.hasPrefix("lighairi")
                || (next == "li" && (after.hasPrefix("ghairi") || after.hasPrefix("ghayri"))) {
                return found
            }
        }
        let named = words.compactMap { gradeWords[$0] }
        guard let first = named.first else { return nil }
        let tiers = Set(named)
        if tiers.count == 1 { return first }
        if tiers.isSubset(of: [.hasan, .sahih]) { return .sahih }
        return first
    }
}

/// Every grader's verdict on one hadith, and what they come to: the rung named by the grader the reader goes
/// by (`HadithGrader`), or by All Graders one rung when they agree and a range from the lowest to the highest
/// when they do not. Sahih al-Bukhari and Sahih Muslim carry no grade line by
/// design: the scholars accepted their connected hadiths as sahih, and the app says so as the book's,
/// except in Muslim's Introduction (chapter 0), his own words on narrators and reports, which that
/// acceptance is not of.
struct HadithVerdicts: Equatable {
    struct Entry: Equatable {
        let grader: String
        let verdict: String
        let tier: HadithVerdictTier?
    }

    let entries: [Entry]
    /// The book's own grade (the two Sahihs), not a grader's.
    let byBook: Bool
    /// Whose grading was asked for.
    let grader: HadithGrader
    /// The verdict the app goes by, as its place in `entries`: that grader's, or the next one's in line. Nil
    /// by All Graders, and where the grade is the book's own.
    let chosen: Int?

    init?(slug: String, grades: [(name: String, grade: String)], chapterId: Int? = nil, grader: HadithGrader = .all) {
        self.grader = grader
        if slug == "bukhari" || (slug == "muslim" && chapterId != 0) {
            entries = []
            byBook = true
            chosen = nil
            return
        }
        let entries = grades.map { Entry(grader: $0.name, verdict: $0.grade, tier: HadithVerdictTier.of($0.grade)) }
        guard entries.contains(where: { $0.tier != nil }) else { return nil }
        self.entries = entries
        byBook = false
        chosen = grader.pick(grades)
    }

    /// The rungs the grade comes to, weakest first: one by a chosen grader.
    var tiers: [HadithVerdictTier] {
        if byBook { return [.sahih] }
        if let chosen, let tier = entries[chosen].tier { return [tier] }
        return everyTier
    }
    /// Every rung its graders name, whoever is chosen, weakest first.
    var everyTier: [HadithVerdictTier] { Array(Set(entries.compactMap(\.tier))).sorted() }
    var lowest: HadithVerdictTier { tiers.first ?? .sahih }
    var highest: HadithVerdictTier { tiers.last ?? .sahih }
    var agree: Bool { tiers.count == 1 }
}

/// The sunnah.com grade line ("Grade: Ḍaʿīf (Al-Albānī) · Ṣaḥīḥ (Darussalam)"), rendered wherever a
/// full hadith shows. A verdict is never reworded: its words are sunnah.com's, its Arabic ones in the app's
/// spelling (`HadithGradeSpelling`), each verdict in the colour of the rung it names
/// (`HadithVerdictTier`: Sahih green, Hasan teal, Da'if orange, MawDoo‘ red); one that names no rung
/// ("Mauquf") keeps the secondary colour. Until 2026-11-30 every verdict carried the accent, so a weak
/// grade looked like a strong one. Renders nothing when the hadith carries no grading (Bukhari and
/// Muslim carry none by design).
///
/// Every grader's verdict, always. The one the app goes by (`HadithGrader`) comes first and is the only one
/// in bold, its grader's name in the text's own colour; by All Graders all of them are bold, as before.
struct HadithGradeLine: View {
    let grades: [(name: String, grade: String)]
    /// The callers size it from the English it sits under (`HadithRow.gradeFontSize`), never a text
    /// style, so it cannot outgrow the narration.
    var font: Font = .footnote

    /// "Ḍaʿīf (Al-Albānī) · Ḍaʿīf (Darussalam)" - the parenthetical omitted when the grader is unnamed.
    /// Shared with the Share/Copy composition so the row and the shared text always agree: the verdict the
    /// app goes by first in both.
    static func joined(_ grades: [(name: String, grade: String)]) -> String {
        HadithGrader.current.ordered(grades).verdicts
            .map { entry in
                let verdict = HadithGradeSpelling.verdict(entry.grade)
                return entry.name.isEmpty ? verdict : "\(verdict) (\(HadithGradeSpelling.grader(entry.name)))"
            }
            .joined(separator: " · ")
    }

    /// ONE wrapping line, built from CONCATENATED `Text` runs so the colouring is per segment: each
    /// verdict in its rung's colour, the grader's name in parentheses (and the label and separators)
    /// secondary.
    private var line: Text {
        let (grades, marked) = HadithGrader.current.ordered(self.grades)
        var result = Text("Grade: ").foregroundColor(.secondary)
        if let isolate = Self.verdictRunIsolate { result = result + Text(verbatim: isolate.open) }
        for (index, entry) in grades.enumerated() {
            if index > 0 {
                result = result + Text(" · ").foregroundColor(.secondary)
            }
            let tier = HadithVerdictTier.of(entry.grade)
            let bold = tier != nil && (!marked || index == 0)
            result = result + Text(HadithGradeSpelling.verdict(entry.grade))
                .foregroundColor(tier?.color ?? .secondary).fontWeight(bold ? .semibold : nil)
            if !entry.name.isEmpty {
                result = result + Text(" (\(HadithGradeSpelling.grader(entry.name)))").foregroundColor(marked && index == 0 ? .primary : .secondary)
            }
        }
        if let isolate = Self.verdictRunIsolate { result = result + Text(verbatim: isolate.close) }
        return result
    }

    /// The verdicts are sunnah.com's English, so a right-to-left interface keeps them as ONE left-to-right
    /// run after its translated label (Unicode isolates LRI ... PDI): left to the paragraph's direction,
    /// the verdicts, separators and parentheses were reordered around one another. Nil in a left-to-right
    /// interface, whose line is unchanged. Shared with the share card, which draws the same line.
    static var verdictRunIsolate: (open: String, close: String)? {
        AppLanguage.isRightToLeft ? ("\u{2066}", "\u{2069}") : nil
    }

    var body: some View {
        if !grades.isEmpty {
            line
                .font(font)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A hadith number ("1", "3:12") in the digits the interface draws its numbers with: `Text("\(n)")`
/// formats a number for the locale ("١" in an Arabic-Indic locale) while a citation string is drawn
/// verbatim, so the pill read "Sahih al-Bukhari 1 - ١". Western digits (and English) are unchanged.
enum HadithDigits {
    /// A citation's variant letter ("1849a") in Arabic, in abjad order (أ ب ج د ه و ز ح), so a Latin letter
    /// never trails Arabic-Indic digits.
    private static let variantLetters: [Character: Character] = [
        "a": "أ", "b": "ب", "c": "ج", "d": "د", "e": "ه", "f": "و", "g": "ز", "h": "ح"
    ]

    static func display(_ ascii: String) -> String {
        let digits = ascii.localizedDigits
        guard AppLanguage.isArabicScript, let last = digits.last, let letter = variantLetters[last],
              digits.dropLast().last?.isNumber == true else { return digits }
        return String(digits.dropLast()) + String(letter)
    }
}

struct HadithRow: View, Equatable {
    /// The Match button's rule, so a compact row's WINDOW opens on a hit the rule accepts (the
    /// snippets under it read the same value for the paint). A dynamic property: `==` below need
    /// not fold it, SwiftUI re-renders the row when the environment changes.
    @Environment(\.searchWordRule) private var wordRule
    /// The search filters' Search In, so a result's excerpt opens on a word in the part that was
    /// searched and paints it there only: in a Text Only search the same name in the chain stays plain.
    @Environment(\.hadithSearchPart) private var searchPart
    /// Read wherever this view bakes a text style's size into a fixed font (`textStyleSize`): nothing
    /// else re-renders it when the user's text size changes (Quality Guide G9).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// A text style's point size at the current Dynamic Type size (see `dynamicTypeSize`).
    private func textStyleSize(_ style: UIFont.TextStyle) -> CGFloat {
        textStylePointSize(style, at: dynamicTypeSize)
    }

    /// The row observes the slices its body draws from, as `AyahRow` does. Until 2026-11-29 it
    /// observed nothing and waited for a parent to rebuild it with a fresh `renderSettingsSignature`,
    /// which only works where some ancestor happens to observe the hadith settings: the iPad and Mac
    /// detail column, an opened citation, a sheet holding one hadith and the full-screen reader have
    /// none, so a size change showed only after leaving and coming back (Abu: "English text doesn't
    /// change unless I leave"). A slice publishes for its own few keys, never for a last-read write
    /// or a prayer tick, so `==` still skips this body on everything else (what Phase 7 step 7 was
    /// protecting, back when the only thing to observe was the whole of `Settings`).
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The row renders ONLY bookmark/note state, so it observes the user-data object - not HadithStore,
    /// whose download/prewarm publishes used to re-render every visible row on every tick.
    @ObservedObject private var userData = HadithUserData.shared

    let book: HadithCatalogBook
    let hadith: HadithBookData.Hadith
    var searchText: String = ""
    /// The Quran ayah-search rows' scale: caption-sized type for search results, and the
    /// show-Arabic/English toggles don't apply. With a `searchText` the row is a search RESULT and
    /// shows a snippet, not the narration: the stretch around the first match in each language
    /// (`HadithSearchSnippet`), so a page of results is a page and the match is always in view. The
    /// whole hadith is one tap away. Without a `searchText` the full text renders, as before.
    var compact: Bool = false
    /// The chapter reader's Compact switch while it READS (Abu, 2026-11-29: "a button for list and
    /// Quran view and Hadith to make everything compact"): the hadith itself, whole, its text a quarter
    /// smaller (`denseScale`) with less air between the lines and the parts. Its counts and its chains
    /// stand down (Abu, 2026-12-14: "Compact is a mess. especially in hadith": shrunk with everything
    /// else, they were half of every card); the ⋯ menu still opens both, and a tap on the grade opens
    /// the chain. Not `compact`, which is a search result's snippet.
    var dense: Bool = false
    /// Show the "3 -" within-chapter position before the citation. Only the chapter reading
    /// screens pass true: in search results and standalone cards the ordinal is noise ("3 - 1000
    /// Bukhari" answers a question nobody asked outside the chapter).
    var showsChapterPosition: Bool = false
    /// The paged reader's Fit Page shrink - an overflowing page passes < 1 so its text fits the screen.
    var fontScale: CGFloat = 1
    /// Captured at construction so a parent re-render on an appearance change delivers a fresh value and
    /// fails `==` - see `Settings.hadithRenderSettingsSignature`.
    var renderSettingsSignature: String = Settings.shared.hadithRenderSettingsSignature
    /// Snapshotted at init (the row deliberately doesn't observe HadithStore): this hadith is its
    /// book's last-read position, so the pill gets the book badge - the Quran rows' grammar. A
    /// parent re-render delivers a fresh value and fails `==`, same as `renderSettingsSignature`.
    let isLastRead: Bool
    /// The same fact, followed live, and what the pill draws from. A parent's re-render is not
    /// promised any more: a chapter is pushed as an Equatable value (2026-12-14), so the save of the
    /// position, one second after the chapter appears, no longer re-makes its rows (and in the
    /// iPad's detail column it never did). The pill listens to the store's own publish and only the
    /// rows whose answer changes redraw.
    @State private var lastReadNow: Bool
    /// The citation's room for that book: the number leads the pill flush at its padding, so the
    /// badge on its corner sat on the first digit (the ayah pill centres its number, which leaves
    /// the corner free). Scaled with the badge, which grows with the text size.
    @ScaledMetric(relativeTo: .caption2) private var lastReadBadgeRoom: CGFloat = 8

    /// Multi-select, the chapter reader's Select Hadiths (the ayah row's `isSelecting`): the host's
    /// tap and hold on the row build the selection, so the row's own controls stand down. A circle
    /// takes the ⋯ slot (`selectionMark`), the pill selects instead of bookmarking, the chain cards
    /// and the grade line let their taps through to the row, and the long-press menu and the swipes
    /// are off. They all stayed live mid-selection until 2026-11-19, with no circle to say which
    /// hadiths were picked.
    var isSelecting: Bool = false
    var isSelected: Bool = false
    var onToggleSelection: (() -> Void)? = nil
    /// Set by Hadith Settings' size pages, which show this row as their preview (`ReaderRowPreview`):
    /// the sizes under a slider's thumb, read ahead of the stored ones, and no swipes or menu. Nil
    /// everywhere else.
    var preview: ReaderRowPreview? = nil
    /// A listed narration's extras (`HadithListRow`; Abu, 2026-12-13: "consistency between Quran and
    /// Hadith"): every listed hadith is this row, as every listed ayah is `AyahRow`, with its match
    /// badge after the citation, the words it shares with the hadith it was found from tinted, its
    /// counts shown whatever Show Chain Counts says (a list sorted by them), a tap that opens it in
    /// its chapter, and its counts leading to the list's own tree. All nil/empty everywhere else.
    var match: HadithRowMatch? = nil
    var extraArabicRanges: [NSRange] = []
    var forcesCounts: Bool = false
    /// What the facts line's door is named by (`HadithReachLine.Door`).
    var factsDoor: HadithReachLine.Door = .chains
    var onOpen: (() -> Void)? = nil
    var onOpenTree: (() -> Void)? = nil
    /// A search result in the chapter: the jump to the hadith in the whole chapter, also the first
    /// swipe on the leading edge (a full swipe), the searched ayah rows' Scroll Down.
    var onScrollDown: (() -> Void)? = nil
    /// The chapter reader's select mode, started with this hadith checked: the actions sheet's Select
    /// Hadiths (the ayah sheet's Select Ayahs). Nil where the host has no select mode.
    var onSelectHadiths: (() -> Void)? = nil
    /// Set by a study sheet's root (`hadithOpenInBook(dismiss:)`): the menu then offers Open in Hadith.
    @Environment(\.hadithOpenInBook) private var openInBook

    init(
        book: HadithCatalogBook,
        hadith: HadithBookData.Hadith,
        searchText: String = "",
        compact: Bool = false,
        dense: Bool = false,
        fontScale: CGFloat = 1,
        showsChapterPosition: Bool = false,
        isSelecting: Bool = false,
        isSelected: Bool = false,
        onToggleSelection: (() -> Void)? = nil,
        preview: ReaderRowPreview? = nil,
        match: HadithRowMatch? = nil,
        extraArabicRanges: [NSRange] = [],
        forcesCounts: Bool = false,
        factsDoor: HadithReachLine.Door = .chains,
        onOpen: (() -> Void)? = nil,
        onOpenTree: (() -> Void)? = nil,
        onScrollDown: (() -> Void)? = nil,
        onSelectHadiths: (() -> Void)? = nil
    ) {
        self.book = book
        self.hadith = hadith
        self.searchText = searchText
        self.compact = compact
        self.dense = dense
        self.fontScale = fontScale
        self.showsChapterPosition = showsChapterPosition
        self.isSelecting = isSelecting
        self.isSelected = isSelected
        self.onToggleSelection = onToggleSelection
        self.preview = preview
        self.match = match
        self.extraArabicRanges = extraArabicRanges
        self.forcesCounts = forcesCounts
        self.factsDoor = factsDoor
        self.onOpen = onOpen
        self.onOpenTree = onOpenTree
        self.onScrollDown = onScrollDown
        self.onSelectHadiths = onSelectHadiths
        let lastRead = MainActor.assumeIsolated {
            HadithStore.shared.lastRead(for: book.slug)?.idInBook == hadith.idInBook
        }
        self.isLastRead = lastRead
        self._lastReadNow = State(initialValue: lastRead)
    }

    /// The body lays out the hadith's FULL Arabic and English - the most expensive row in the tab - and
    /// its parents re-render on every publish of objects the row doesn't care about (the last-read save
    /// while reading, any Settings write). Bookmark/note state is deliberately NOT compared:
    /// it lives in observed `HadithUserData`, whose publish invalidates the row directly, bypassing `==`.
    static func == (l: Self, r: Self) -> Bool {
        l.book.slug == r.book.slug &&
        l.hadith.idInBook == r.hadith.idInBook &&
        l.hadith.chapterId == r.hadith.chapterId &&
        l.searchText == r.searchText &&
        l.compact == r.compact &&
        l.dense == r.dense &&
        l.fontScale == r.fontScale &&
        l.renderSettingsSignature == r.renderSettingsSignature &&
        l.isLastRead == r.isLastRead &&
        l.isSelecting == r.isSelecting &&
        l.isSelected == r.isSelected &&
        l.preview == r.preview &&
        l.match == r.match &&
        l.extraArabicRanges == r.extraArabicRanges &&
        l.forcesCounts == r.forcesCounts &&
        l.factsDoor == r.factsDoor &&
        (l.onOpen == nil) == (r.onOpen == nil) &&
        (l.onOpenTree == nil) == (r.onOpenTree == nil) &&
        (l.onScrollDown == nil) == (r.onScrollDown == nil) &&
        (l.onSelectHadiths == nil) == (r.onSelectHadiths == nil)
    }

    @State private var showShareSheet = false
    /// The actions sheet a hold opens (`HadithActionsSheet`), and what it asked to open next: the
    /// row presents that once the actions sheet is down, so a sheet never stacks on a sheet.
    @State private var showActionsSheet = false
    @State private var pendingActionRequest: HadithActionsSheet.Request? = nil
    /// A pinch on the row zooms THIS hadith in place (Abu, 2026-11-01: "zoom in ... Hadith list", not a
    /// sheet): the Arabic and English scale by `fontScale` times this, and pinching back in returns to
    /// the reader's size (`RowZoomPinch`). Row state, so it lasts while the screen is open.
    @State private var zoomScale: CGFloat = 1
    @State private var zoomBase: CGFloat?
    @State private var showNoteSheet = false
    @State private var noteDraft = ""
    @State private var showSummarize = false
    @State private var showSelectTextSheet = false
    @State private var showChainSheet = false
    @State private var showTreeSheet = false
    /// Everything the facts line leaves out (`HadithFactsSheet`), and whether its button asked for the
    /// chains: they open once the sheet is down, so a sheet never stacks on a sheet.
    @State private var showFacts = false
    @State private var opensChainsNext = false
    @State private var showSimilarSheet = false
    @State private var showExplanationSheet = false
    #if DEBUG
    private static var debugChainOpened = false
    private static var debugSimilarOpened = false
    private static var debugActionsOpened = false
    private static var debugExplanationOpened = false
    #endif

    /// This narration has a chain the app can draw (HadithChains.swift): a binary search in its book's
    /// chains, which the book screen inflates as it appears (or the first row to ask, once).
    private var hasChain: Bool {
        HadithChainStore.shared.hasChain(slug: book.slug, idInBook: hadith.idInBook)
    }

    /// How widely it is carried, as the pack counted it (HadithIsnadTrees.qpk): its chains, hadiths,
    /// books and its name by the narrowest point. A binary search in a block inflated once a book.
    private var reach: HadithIsnadTreesPack.Summary? {
        HadithIsnadTreeStore.shared.reach(slug: book.slug, idInBook: hadith.idInBook)
    }

    /// Whose words it ends with, marfoo‘, mawqoof or maqToo‘ (HadithAttribution.bin): two bits read
    /// in place.
    private var attribution: HadithAttribution? {
        HadithAttributionIndex.shared.attribution(slug: book.slug, row: hadith.row)
    }

    /// A hadith qudsi (HadithAttribution.bin's third bit).
    private var isQudsi: Bool {
        HadithAttributionIndex.shared.isQudsi(slug: book.slug, row: hadith.row)
    }

    /// Agreed upon, in al-Bukhari and Muslim both (HadithAttribution.bin's fourth bit).
    private var isAgreedUpon: Bool {
        HadithAttributionIndex.shared.isAgreedUpon(slug: book.slug, row: hadith.row)
    }

    /// This narration has other rows on the shelf carrying its text, or nearly (SimilarHadiths.swift):
    /// the same binary search as `hasChain`, in a book block the book screen inflates as it appears.
    private var hasSimilar: Bool {
        SimilarHadithsStore.shared.hasMatches(slug: book.slug, idInBook: hadith.idInBook)
    }

    /// The Hadith Encyclopedia explains this narration (HadithExplanations.swift): the same binary
    /// search as `hasChain`, in a book block inflated as the book appears.
    private var hasExplanation: Bool {
        HadithExplanationStore.shared.hasExplanation(slug: book.slug, idInBook: hadith.idInBook)
    }

    /// The Arabic the row reads aloud, in the order it shows it: the whole narration when the chain
    /// stands above the hadith (`hadithChainFirst`, the default), the hadith alone when the chain
    /// sits beneath it.
    private func spokenArabic(_ arabic: String) -> String {
        Self.spokenArabic(arabic, book: book, hadith: hadith)
    }

    static func spokenArabic(_ arabic: String, book: HadithCatalogBook, hadith: HadithBookData.Hadith) -> String {
        let settings = Settings.shared
        guard !settings.hadithChainFirst || settings.hadithChainHidden,
              let cut = HadithChainStore.shared.matnStart(slug: book.slug, idInBook: hadith.idInBook, arabic: arabic),
              let parts = HadithChainCut.split(arabic, at: cut, spans: []) else { return arabic }
        return parts.matn
    }

    /// The system voice is reading this narration right now, in either language: what the Play menu
    /// compares to offer Stop Reading, and what lights the row (`HadithReadAloudWash`).
    static func isBeingRead(_ speaking: String?, book: HadithCatalogBook, hadith: HadithBookData.Hadith) -> Bool {
        guard let speaking, !speaking.isEmpty else { return false }
        let text = hadith.allText
        let english = [text.narrator, text.text].filter { !$0.isEmpty }.joined(separator: "\n")
        return speaking == english || speaking == spokenArabic(text.arabic, book: book, hadith: hadith)
    }

    private var chainFont: Font {
        settings.hadithArabicWantsCustomFace
            ? Font.arabic(settings.nonQuranArabicFontName, size: arabicFontSize * 0.82)
            : .system(size: arabicFontSize * 0.82)
    }

    /// The chain line's look in a reading row: one soft accent card the width of the text, the whole
    /// card a button to the chain sheet (Abu, 2026-11-15: "Make the button for the chains look better
    /// looks a little off": it was a small glyph hanging beside grey text, which began further in than
    /// the hadith under it for no reason the eye could see). `leading` is the side the chain starts
    /// on: the left for English, the right for Arabic, in every interface. The chain glyph is part of
    /// the text, at its end (`chainGlyph`); no chevron (Abu, 2026-11-30: "hide the chevron ... it
    /// makes it redundant cause theres a button on both sides").
    private func chainCard<Chain: View>(leading: Bool, @ViewBuilder chain: () -> Chain) -> some View {
        let accent = settings.accentColor.color
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Button {
            settings.hapticFeedback()
            showChainSheet = true
        } label: {
            chain()
            .frame(maxWidth: .infinity, alignment: leading ? .leading : .trailing)
            .padding(.horizontal, dense ? 8 : 10)
            .padding(.vertical, dense ? 5 : 8)
            .background(shape.fill(accent.opacity(0.08)))
            .overlay(shape.strokeBorder(accent.opacity(0.14), lineWidth: 1))
            .contentShape(shape)
            // Sides by name: the card is laid out left to right in every interface.
            .environment(\.layoutDirection, .leftToRight)
        }
        .buttonStyle(.plain)
        // Select mode: the card is part of the row, and its tap selects with it.
        .allowsHitTesting(!isSelecting)
        .accessibilityHint(Text("Shows the chain of narrators"))
    }

    /// The chain glyph at the chain's END, the way an ayah's number closes the ayah (Abu, 2026-11-30:
    /// "put it at the end of the chain similar to how arabic ayah number is at the end ... prevent it
    /// from being alone on a new line"). A no-break space and a word joiner glue it to the last word,
    /// so a line too full for it carries that word down with it. The Arabic's right-to-left mark
    /// keeps it at the LEFT end of the last line whichever way the paragraph runs.
    private func chainGlyph(arabic: Bool, spaceFont: Font) -> Text {
        let glue = Text(verbatim: "\u{00A0}\u{2060}").font(spaceFont)
        let glyph = Text(Image(systemName: "point.3.connected.trianglepath.dotted"))
            .font((dense ? Font.caption : .footnote).weight(.semibold))
            .foregroundColor(settings.accentColor.color)
        return Text("\(glue)\(glyph)\(Text(verbatim: arabic ? "\u{200F}" : ""))")
    }

    /// Select mode's circle, in the slot the ⋯ leaves: that button's glyph in that button's square, so the
    /// header is as tall as it was and nothing under it moves (the ayah row's `selectionMark`). Not
    /// a button to the finger, since the row's own tap selects; VoiceOver gets one all the same
    /// ("Selected, Select Sahih al-Bukhari 5, button").
    private var selectionMark: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: smallChrome ? 19 : 25, height: smallChrome ? 19 : 25)
            .foregroundStyle(isSelected ? settings.accentColor.color : Color.secondary)
            .frame(width: smallChrome ? 22 : 28, height: smallChrome ? 22 : 28)
            .accessibilityElement()
            .accessibilityLabel(Text("Select \(displayReference)"))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { onToggleSelection?() }
            .accessibilityIdentifier("hadithSelectionMark")
    }

    /// The Arabic chain of a row that draws it apart from the hadith: smaller and secondary, in the
    /// chain card, its head at the right edge. Whole by default; folded to its first line with
    /// `hadithChainOneLine` (never where a search is painted in it), the tap opening all of it.
    private func arabicChainLine(_ parts: HadithChainCut.Parts, term: String, usesCustomFace: Bool) -> some View {
        chainCard(leading: false) {
            if settings.hadithChainOneLine, term.isEmpty, parts.chainSpans.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                    Text(verbatim: HadithTashkeel.shown(parts.chain, spans: [], dots: true, spacing: true).text)
                        .font(chainFont)
                        .arabicFontDesign(custom: usesCustomFace)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .environment(\.layoutDirection, .rightToLeft)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            } else {
                arabicText(parts.chain, spans: parts.chainSpans, term: term,
                           guarantee: false, font: chainFont,
                           usesCustomFace: usesCustomFace, color: .secondary,
                           trailing: chainGlyph(arabic: true, spaceFont: chainFont))
            }
        }
        .accessibilityLabel(Text("Chain of Narrators"))
    }

    /// The same chain in English, beside the English text as the Arabic chain is beside the Arabic
    /// (Abu, 2026-11-15: "show the chain of narrators in English in the Hadith itself like how it is
    /// for Arabic (in secondary color)"): one sentence built from the chain the app read
    /// (`HadithChainStore.englishLine`), smaller and secondary, in the same card, its head at the
    /// left. It stops at the narrator below the last one, as the Arabic chain does, because the
    /// English opens with the last one itself ("Narrated Abu Hurairah:").
    private func englishChainLine(_ line: String) -> some View {
        chainCard(leading: true) {
            let font = Font.system(size: englishFontSize * 0.82)
            if settings.hadithChainOneLine {
                HStack(spacing: 8) {
                    Text(verbatim: line).font(font).foregroundColor(.secondary).lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                }
            } else {
                Text("\(Text(verbatim: line).foregroundColor(.secondary))\(chainGlyph(arabic: false, spaceFont: font))\(Text(verbatim: ""))")
                    .font(font)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityLabel(Text("Chain of Narrators"))
        .accessibilityValue(Text(verbatim: line))
    }

    /// The Arabic as the row draws it: the chunked renderer for the longest narrations (the KFGQPC
    /// faces shape only so much at once), the one-Text snippet otherwise. `trailing` closes the
    /// snippet's run (the chain glyph); the chunked renderer, past 4,000 characters, which no chain
    /// reaches, leaves it off. An editor's notes (Bulugh al-Maram's) wait under the hadith behind the Footnotes
    /// button, smaller and secondary as its chain is, and open by themselves where a search found them.
    @ViewBuilder
    private func arabicText(_ source: String, spans: [NSRange], term: String, guarantee: Bool,
                            font: Font, usesCustomFace: Bool, color: Color,
                            trailing: Text? = nil) -> some View {
        if !guarantee, let parts = HadithNotes.split(source, spans: spans) {
            // The right edge in the Arabic interface too, as the Arabic itself keeps it.
            let right: HorizontalAlignment = AppLanguage.isRightToLeft ? .leading : .trailing
            // As the hadith is written, so a note's number is the raised one the hadith shows.
            let written = HadithTashkeel.shown(parts.notes)
            let notes = FootnoteStyle.apart(written, numbers: FootnoteStyle.raisedNumbers(in: written), keepsMark: false)
            VStack(alignment: right, spacing: dense ? 6 : 12) {
                arabicRun(parts.body, spans: parts.bodySpans, term: term, guarantee: false, font: font,
                          usesCustomFace: usesCustomFace, color: color, trailing: trailing, hasNoteNumbers: true)
                    .opensFootnotes(Set(notes.compactMap(\.number)), accent: settings.accentColor.color) { number in
                        Text(verbatim: notes.first { $0.number == number }?.text ?? "")
                            .font(chainFont)
                            .arabicFontDesign(custom: usesCustomFace)
                            .lineSpacing(arabicLineSpacing)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                FootnotesDisclosure(alignment: right, count: notes.count, size: footnoteSize, accent: settings.accentColor.color,
                                    startsOpen: !parts.noteSpans.isEmpty || paints(term, in: parts.notes)) {
                    arabicRun(parts.notes, spans: parts.noteSpans, term: term, guarantee: false, font: chainFont,
                              usesCustomFace: usesCustomFace, color: .secondary, hasNoteNumbers: true)
                }
            }
        } else {
            arabicRun(source, spans: spans, term: term, guarantee: guarantee, font: font,
                      usesCustomFace: usesCustomFace, color: color, trailing: trailing)
        }
    }

    /// The Footnotes button and the English notes: under the hadith's own size, as they are under an ayah's.
    private var footnoteSize: CGFloat { englishFontSize * 0.82 }

    /// Whether the search's own words stand in `text`.
    private func paints(_ term: String, in text: String) -> Bool {
        !term.isEmpty && !HighlightedSnippet.matchSpans(in: text, term: term, guaranteeMatch: false, wordRule: wordRule).isEmpty
    }

    /// `hasNoteNumbers`: its raised numbers lead to notes, and take the accent as the English ones do.
    @ViewBuilder
    private func arabicRun(_ source: String, spans: [NSRange], term: String, guarantee: Bool,
                           font: Font, usesCustomFace: Bool, color: Color,
                           trailing: Text? = nil, hasNoteNumbers: Bool = false) -> some View {
        if HadithArabicChunks.needed(source) {
            HadithArabicText(text: source, term: term, font: font, lineSpacing: arabicLineSpacing, color: color,
                             guaranteeMatch: guarantee, extraHighlightRanges: spans)
        } else {
            // A searched row keeps every dot and joined letter, so its match can be painted.
            let searched = !term.isEmpty || !spans.isEmpty
            let shown = HadithTashkeel.shown(source, spans: spans, dots: !searched, spacing: !searched)
            HighlightedSnippet(
                source: shown.text,
                term: term,
                font: font,
                accent: settings.accentColor.color,
                fg: color,
                trailingText: trailing,
                highlightAllahNames: settings.highlightAllahNamesHadith,
                guaranteeMatch: guarantee,
                extraHighlightRanges: shown.spans,
                noteNumbers: hasNoteNumbers ? FootnoteStyle.raisedNumbers(in: shown.text) : []
            )
            .arabicFontDesign(custom: usesCustomFace)
            .multilineTextAlignment(.trailing)
            .lineSpacing(arabicLineSpacing)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // `.trailing` is the RIGHT edge only left to right: the Arabic hugs the right edge in
            // the Arabic interface too.
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    /// "Sahih al-Bukhari 1234" - the standard way a hadith is cited (the sunnah.com citation when
    /// one exists, the internal row number for the books that have none).
    private var reference: String {
        "\(book.englishTitle) \(hadith.displayNumber)"
    }

    /// `reference` as the reader sees it ("صَحِيح البُخارِي ١" in the Arabic interface). The model's
    /// prompt keeps `reference`.
    private var displayReference: String {
        book.displayReference(hadith.displayNumber)
    }

    #if os(iOS) && canImport(FoundationModels)
    /// What "Summarize with AI" hands the model: the citation, the narrator, then the narration.
    ///
    /// The citation leads because the model is told to ground on this text and nothing else, and a
    /// narration that names its own source is one it cannot quietly attribute elsewhere.
    ///
    /// The ARABIC is deliberately left out while `OnDeviceAsk.supportsArabic` is false, which is
    /// what every other AI entry point in the app does. Apple Intelligence has no Arabic as of
    /// iOS 26 and rejects a prompt carrying a substantial Arabic passage outright
    /// (`unsupportedLanguageOrLocale`), so including the narration's own Arabic would not enrich
    /// the summary - it would fail the request, and fail it hardest on the short narrations where
    /// the Arabic outweighs its translation. `excludedNote` says so on the sheet rather than
    /// letting the reader assume the Arabic was read.
    private var summarizeSource: String {
        let text = hadith.allText
        var parts = [reference]
        if !text.narrator.isEmpty { parts.append(text.narrator) }
        if OnDeviceAsk.supportsArabic, !text.arabic.isEmpty { parts.append(text.arabic) }
        if !text.text.isEmpty { parts.append(text.text) }
        return parts.joined(separator: "\n\n")
    }

    /// The note the sheet shows about what it could not read, or nil once the model gains Arabic.
    private var summarizeExcludedNote: String? {
        OnDeviceAsk.supportsArabic ? nil
            : String(localized: "The narration\u{2019}s Arabic is left out: Apple Intelligence can\u{2019}t read Arabic on this device yet.")
    }

    /// Whether there is anything the model can actually read. A few collections ship no English at
    /// all (Sunan ad-Darimi carries none), and offering a button that can only fail is worse than
    /// not offering it.
    private var canSummarize: Bool {
        let text = hadith.allText
        return OnDeviceAsk.supportsArabic ? !(text.text.isEmpty && text.arabic.isEmpty) : !text.text.isEmpty
    }
    #endif

    private var isBookmarked: Bool {
        userData.isBookmarked(slug: book.slug, idInBook: hadith.idInBook)
    }

    /// The highlight on this hadith's bookmark, if any (`HadithBookmark.highlight`).
    private var hadithHighlight: AyahHighlightColor? {
        userData.highlight(slug: book.slug, idInBook: hadith.idInBook)
    }

    /// The ayah rows' `bookmarkTint`: a highlighted hadith's pill and bookmark mark wear the
    /// highlight's color wherever the row appears, so the color belongs to the saved hadith.
    private var bookmarkTint: Color {
        hadithHighlight?.color ?? settings.accentColor.color
    }

    private var noteText: String? {
        userData.note(slug: book.slug, idInBook: hadith.idInBook)
    }

    /// The citation, in ONE glass capsule (the ayah row's "S:A" pill language): tinted when
    /// bookmarked, and tapping it toggles the bookmark, exactly like the ayah pill.
    private var citationPill: some View {
        HStack(spacing: 5) {
            // In the chapter reader the chapter's header names the Introduction above the row.
            HadithCitationText(hadith: hadith, book: book,
                               numberFont: (smallChrome ? Font.caption2 : .subheadline).monospacedDigit().weight(.semibold),
                               titleFont: (smallChrome ? Font.caption2 : .caption).weight(.semibold),
                               qualifiesIntroduction: !showsChapterPosition)
        }
        .foregroundColor(settings.accentColor.color)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, smallChrome ? 6 : 8)
        .padding(.leading, lastReadNow ? lastReadBadgeRoom : 0)
        .frame(minHeight: smallChrome ? 22 : 28, maxHeight: smallChrome ? 22 : 28)
        .contentSurface(
            useColor: isBookmarked ? 0.3 : nil,
            customTint: isBookmarked ? bookmarkTint : nil,
            interactive: false,
            inRow: true
        )
        .contentShape(Rectangle())
        .onTapGesture {
            settings.hapticFeedback()
            // In select mode the pill is part of the row and selects with it: it used to
            // bookmark the hadith mid-selection.
            if isSelecting {
                onToggleSelection?()
            } else {
                withAnimation(.easeInOut) { userData.toggleBookmarkOrConfirm(book: book, hadith: hadith) }
            }
        }
        // A hold on the pill opens the actions, as a hold on the ayah pill does.
        .highPriorityGesture(actionsHold, including: holdOpensActions ? .all : .subviews)
        // The ayah pill's badge grammar: the bookmark keeps the RIGHT corner (the tinted pill plus
        // this corner mark IS the bookmarked state), and the last-read book takes the LEFT, where the
        // ayah pill puts its last-listened speaker, so a bookmarked hadith that is also where you
        // stopped shows both (2026-12-13). Until then the bookmark hid the book.
        .overlay(alignment: .topTrailing) {
            if isBookmarked {
                Image(systemName: "bookmark.fill")
                    .font(.caption2)
                    .foregroundStyle(bookmarkTint)
                    .confirmPulse(.hadith(slug: book.slug, idInBook: hadith.idInBook), color: bookmarkTint)
                    .padding(4)
                    .offset(x: 8, y: -6)
            }
        }
        .overlay(alignment: .topLeading) {
            if lastReadNow {
                Image(systemName: "book.fill")
                    .font(.caption2)
                    .foregroundStyle(settings.accentColor.color)
                    .padding(4)
                    .offset(x: -6, y: -6)
            }
        }
        .onReceive(HadithStore.shared.$lastReadByBook) { positions in
            let now = positions[book.slug]?.idInBook == hadith.idInBook
            if now != lastReadNow { lastReadNow = now }
        }
    }

    private var showsChapterCapsule: Bool { chapterPlace != nil && !hadith.displayNumber.contains(":") }

    @ViewBuilder
    private var chapterCapsule: some View {
        // Where it sits in its chapter, in a grey capsule of its own after the citation: "3 of
        // 51", the chapter header's count (Abu, 2026-11-30: "Is there a way to clarify for Hadiths
        // that the first number is the number of the Hadith in the chapter?", then "I like option
        // D", then "For chapter X of Y make it come after"). Until then the position led the
        // citation inside the one pill, "3 - 10 Sahih al-Bukhari", and read as part of the
        // reference. A "C:N" number already says where in its chapter the hadith sits (an uncited
        // row of a book that cites the rest, H4); the position would only repeat it. The citation's
        // corner badge reaches 4 pt past it, so the capsule stands a little further off then.
        if showsChapterCapsule, let place = chapterPlace {
            Text(String(localized: "\(place.position) of \(place.count)"))
                .font((smallChrome ? Font.caption2 : .caption).monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.horizontal, smallChrome ? 6 : 8)
                .frame(height: smallChrome ? 22 : 28)
                .contentSurface(interactive: false, inRow: true)
                .padding(.leading, isBookmarked ? 4 : 0)
                .fixedSize()
                .accessibilityLabel(Text("Hadith \(place.position) of \(place.count) in this chapter"))
        }
    }

    /// A listed narration's match at a glance (`HadithRowMatch`), after the citation.
    @ViewBuilder
    private var matchBadges: some View {
        if let match {
            HadithMatchBadges(match: match, accent: settings.accentColor.color)
        }
    }

    /// The row's actions button, or in select mode its selection mark.
    @ViewBuilder
    private var actionsControl: some View {
        // The context menu, reachable without a long-press - the AyahRow actions button's exact
        // sizing (icon in a glass square matching the pill's height). Always the ellipsis:
        // bookmark state lives on the pill (tint + corner badge), the Quran rows' grammar.
        // Tap = menu, hold = share. No double tap since 2026-11-01: it made every plain tap wait
        // before the menu opened (`ShortcutMenu`); Copy Hadith is a row of the menu.
        // Select mode: the circle takes the menu's slot, the same 28 pt square.
        if isSelecting {
            selectionMark
        } else {
            ShortcutMenu(
                hold: MenuShortcut(String(localized: "Share Hadith")) {
                    settings.hapticFeedback()
                    showShareSheet = true
                }
            ) {
                menuContent
            } label: {
                RowCircleIcon("ellipsis.circle", tint: settings.readerControlInk, small: smallChrome)
            }
            .accessibilityLabel("Hadith Actions")
            .accessibilityIdentifier("hadithActionsMenu")
        }
    }

    /// Where the hadith sits in its chapter: its position and how many the chapter holds ("3 of 51"),
    /// the ayah row's within-surah numbering. The chapter's first row was computed when the pack was
    /// built, so this is arithmetic, no scan.
    private var chapterPlace: (position: Int, count: Int)? {
        guard showsChapterPosition, hadith.row >= 0, let data = HadithStore.shared.cachedBook(book.slug),
              let chapter = data.chapter(of: hadith), let position = chapter.position(ofRow: hadith.row) else { return nil }
        return (position, chapter.rowCount)
    }

    private var arabicFontSize: CGFloat {
        // A search result's type is the ayah search row's (Abu, 2026-12-14: search "like I'm searching
        // in Quran view"): footnote English, the Arabic a step over it so its marks stay legible.
        (compact ? textStyleSize(.footnote) + 3 : (preview?.arabicSize ?? settings.hadithArabicFontSize) * denseScale) * fontScale * zoomScale
    }

    /// How much smaller a dense (compact reading) row sets its text: 0.76, the ayah row's compact
    /// scale (`AyahRow.compactScale`, which this file does not reach in every target).
    private var denseScale: CGFloat { dense ? 0.76 : 1 }

    /// The air between the Arabic's lines in a reading row: less with the Compact switch on.
    private var arabicLineSpacing: CGFloat { dense ? 2 : 6 }

    /// The search row's small header and chips: a search result (`compact`) and the reader's Compact
    /// switch (`dense`) alike. Only `compact` cuts the text to its match.
    private var smallChrome: Bool { compact || dense }

    /// The row draws no chain lines: the reader's own setting, or Compact reading. A compact row of a
    /// searched list keeps them, since the words searched for may be in the chain.
    private var hidesChainLines: Bool {
        settings.hadithChainHidden || (dense && searchText.isEmpty)
    }

    private var englishFontSize: CGFloat {
        (compact ? textStyleSize(.footnote) : (preview?.englishSize ?? settings.hadithEnglishFontSize) * denseScale) * fontScale * zoomScale
    }

    /// The grade line's size: the English chain line's, a step under the narration it grades (Abu,
    /// 2026-12-06: "Grade in English bigger than text what the heck weird"). It was a text style
    /// (footnote), which follows the system's text size while the narration follows the reader's own
    /// size, so a reader who chose small English or a large system size read the grade larger than
    /// the hadith. Tied to `englishFontSize`, it shrinks and grows (Compact, pinch) with the text.
    private var gradeFontSize: CGFloat {
        compact ? englishFontSize : englishFontSize * 0.82
    }

    /// The grading in Arabic, over the English line (Abu, 2026-12-13: "I don't see Arabic grading
    /// anywhere"): sunnah.com's own Arabic or the verdict's term (HadithArabicGrades.bin). With the
    /// Arabic it is the grading of, so a reader who turned the Arabic off reads the English line alone.
    /// For a reader who asked for it (`showHadithArabicGrade`, off by default; Abu, the same day:
    /// "by default have it off but people can turn it on").
    @ViewBuilder
    private func arabicGradeLine(_ grades: [(name: String, grade: String)]) -> some View {
        if settings.showHadithArabic, settings.showHadithArabicGrade {
            HadithArabicGradeLine(verdicts: HadithArabicGradeIndex.shared.verdicts(slug: book.slug, row: hadith.row),
                                  english: grades, size: gradeFontSize)
        }
    }

    /// Which fields confidently contain the query, and - when none does - which single field gets
    /// `guaranteeMatch` so the row still shows at least one highlight (the ayah rows'
    /// `SearchVisibility`, for hadiths). The confident test uses the highlighter's OWN fold, so a
    /// `true` here means the snippet will find a real range. All-false happens legitimately: the
    /// search index folds differently than the highlighter, AI/semantic rows match on meaning rather
    /// than substring, and Ask citations aren't substring matches at all - in every one of those a
    /// searched row must still mark SOMETHING, exactly like the Quran's ayah results.
    private struct SearchVisibility {
        var mArabic = false
        var mNarrator = false
        var mText = false
        var guaranteeArabic = false
        var guaranteeNarrator = false
        var guaranteeText = false
    }

    private func searchVisibility(text: (arabic: String, narrator: String, text: String)) -> SearchVisibility {
        var v = SearchVisibility()
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return v }
        // A bare-citation query ("10", "8a") is a hadith NUMBER: the number is the row's identity,
        // not a text match (the BY NUMBER sections' rule) - forcing a closest-word span for "10"
        // would paint noise.
        guard HadithBookData.citationNumber(inQuery: trimmed) == nil else { return v }
        let normalizedTerm = HighlightedSnippet.normalizeForSearchText(searchText, trimWhitespace: true)
        guard !normalizedTerm.isEmpty else { return v }

        v.mArabic = HighlightedSnippet.foldedSourceMatches(
            HighlightedSnippet.cachedNormalizedSource(for: text.arabic),
            normalizedTerm: HighlightedSnippet.normalizedTerm(searchText, in: text.arabic)
        )
        v.mNarrator = HighlightedSnippet.foldedSourceMatches(
            HighlightedSnippet.cachedNormalizedSource(for: text.narrator), normalizedTerm: normalizedTerm
        )
        v.mText = HighlightedSnippet.foldedSourceMatches(
            HighlightedSnippet.cachedNormalizedSource(for: text.text), normalizedTerm: normalizedTerm
        )
        guard !(v.mArabic || v.mNarrator || v.mText) else { return v }

        // Nothing confident: the query's script picks the field that carries the guaranteed span.
        if searchText.containsArabicLetters, !text.arabic.isEmpty {
            v.guaranteeArabic = true
        } else if !text.text.isEmpty {
            v.guaranteeText = true
        } else if !text.narrator.isEmpty {
            v.guaranteeNarrator = true
        } else if !text.arabic.isEmpty {
            v.guaranteeArabic = true
        }
        return v
    }

    /// Cross-language word highlight, for a corpus with NO word-alignment data: an Arabic query also
    /// lights the aligned English words in the narrator/body lines, and an English query lights the
    /// Arabic words - matched through the lexicon the Quran's word-by-word pack yields
    /// (`CrossLanguageWordHighlight`). Classical Arabic vocabulary overlaps heavily between the Quran
    /// and the hadith corpus; a word the Quran never uses simply highlights nothing.
    ///
    /// Runs for BOTH retrieval kinds - the AI (semantic) hits and the keyword hits - because it keys
    /// off the QUERY and the row's own text, never off which lane produced the row.
    private func crossLanguageSpans(text: (arabic: String, narrator: String, text: String))
    -> (arabic: [NSRange], narrator: [NSRange], text: [NSRange]) {
        Self.crossLanguageSpans(query: searchText, text: text)
    }

    /// The search pipelines call this from their detached prewarm for the hits about to render, so
    /// the row body's own call is a cache hit (`CrossLanguageWordHighlight` caches per query + text).
    /// Pure string work over thread-safe caches - safe off the main actor.
    nonisolated static func prewarmCrossLanguageSpans(query: String, text: (arabic: String, narrator: String, text: String)) {
        _ = crossLanguageSpans(query: query, text: text)
    }

    nonisolated private static func crossLanguageSpans(query searchText: String, text: (arabic: String, narrator: String, text: String))
    -> (arabic: [NSRange], narrator: [NSRange], text: [NSRange]) {
        #if HAS_QURAN
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              HadithBookData.citationNumber(inQuery: trimmed) == nil,
              WordByWordStore.isBundled else { return ([], [], []) }

        return CrossLanguageWordHighlight.hadithSpans(
            query: trimmed, arabic: text.arabic, narrator: text.narrator, text: text.text)
        #else
        return ([], [], [])
        #endif
    }

    var body: some View {
        RenderCounter.hit(compact ? "HadithRow.compact" : "HadithRow")
        // One block-cache lookup for all three strings. `hadith.arabic`/`hadith.english` are each a
        // full trip into the (locked) block cache; this body used to make six of those per pass,
        // which is also lock traffic contended against any detached search sweep.
        let text = hadith.allText
        // One block-cache lookup, same rule as `allText`.
        let grades = hadith.grades
        let visibility = searchVisibility(text: text)
        // The words a listed narration shares with the one it was found from ride with the search's own
        // spans (`extraArabicRanges`), so the chain cut and the chunked renderer carry them the same way.
        let searched = crossLanguageSpans(text: text)
        let cross = extraArabicRanges.isEmpty ? searched
            : (arabic: searched.arabic + extraArabicRanges, narrator: searched.narrator, text: searched.text)
        // Decided once per body: `hadithArabicFont(for:)` and `hadithArabicUsesCustomFace(for:)`
        // each walk the Arabic's grapheme count, and the body asked twice.
        // Length-blind now: a long narration renders in chunks (`HadithArabicText`) or, clamped, as a
        // prefix (`HadithArabicChunks.preview`), so the chosen face always applies.
        let arabicUsesCustomFace = settings.hadithArabicWantsCustomFace
        let arabicFont: Font = arabicUsesCustomFace
            ? Font.arabic(settings.nonQuranArabicFontName, size: arabicFontSize)
            : .system(size: arabicFontSize)
        // A search result shows the stretch around its first match (nil: short enough to show whole,
        // or not a search result). The spans are the ones a snippet of the WHOLE text would paint,
        // re-based onto the window, so the highlight survives the cut. The Arabic is windowed only
        // when the match is IN it; otherwise it keeps its opening, clamped to two lines.
        let isSearchResult = compact && !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        // A bare number is the row's identity, not a text match (see `searchVisibility`): its digits
        // inside a narration are no anchor, so such a row shows its opening.
        let anchorTerm = HadithBookData.citationNumber(inQuery: searchText) == nil ? searchText : ""
        // A search in the chain or the text alone keeps each field's spans to that part, and the row then
        // paints those spans and nothing more (`paintTerm` empty).
        let part: HadithTextPart = anchorTerm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .whole : searchPart
        let wantsSpans = isSearchResult || part != .whole
        let arabicSpans = !wantsSpans ? [] : HadithSearchParts.keep(
            HighlightedSnippet.matchSpans(in: text.arabic, term: anchorTerm, guaranteeMatch: visibility.guaranteeArabic,
                                          wordRule: wordRule) + cross.arabic,
            in: HadithSearchParts.shared.arabicDisplayRange(of: part, slug: book.slug, rows: hadith.packRows,
                                                            row: hadith.row, arabic: text.arabic))
        let englishSpans = !wantsSpans ? [] : HadithSearchParts.keep(
            HighlightedSnippet.matchSpans(in: text.text, term: anchorTerm, guaranteeMatch: visibility.guaranteeText,
                                          wordRule: wordRule) + cross.text,
            in: HadithSearchParts.shared.englishDisplayRange(of: part, slug: book.slug, rows: hadith.packRows, row: hadith.row,
                                                             text: text.text, hasNarrator: !text.narrator.isEmpty))
        let paintTerm = part == .whole ? searchText : ""
        let arabicPaint = part == .whole ? cross.arabic : arabicSpans
        let englishPaint = part == .whole ? cross.text : englishSpans
        let guaranteesArabic = part == .whole && visibility.guaranteeArabic
        let arabicCarriesMatch = part == .whole
            ? visibility.mArabic || visibility.guaranteeArabic || !cross.arabic.isEmpty
            : !arabicSpans.isEmpty
        let arabicWindow = isSearchResult && arabicCarriesMatch
            ? HadithSearchSnippet.window(of: text.arabic, spans: arabicSpans, length: HadithSearchSnippet.arabicLength)
            : nil
        let englishWindow = isSearchResult
            ? HadithSearchSnippet.window(of: text.text, spans: englishSpans, length: HadithSearchSnippet.englishLength)
            : nil
        // The ayah row's spacing (2026-12-13): the header a little closer to the text than the text's
        // parts are to each other, 4 and 4 dense.
        return VStack(alignment: .leading, spacing: smallChrome ? 4 : 8) {
            // The reference and the actions, and under them one line of facts (Abu, 2026-12-24, "Maybe do B"):
            // how strong the hadith is and whether both Sahihs have it, then one door to everything else
            // the app knows of it, its chains and books, its name by the narrowest point, whose words it
            // ends with, how long its chain is. Until then each was a chip of its own, up to six in three
            // rows before the hadith's first word. Behind Show Chain Counts; a search result keeps to its match.
            let attributed = self.attribution
            let verdicts = HadithVerdicts(slug: book.slug, grades: grades, chapterId: hadith.chapterId, grader: .current)
            let qudsi = isQudsi, agreed = isAgreedUpon
            if match == nil {
                HStack(spacing: 8) {
                    citationPill
                    chapterCapsule
                    Spacer(minLength: 0)
                    actionsControl
                }
            } else {
                // The badges of a match take a second row where the citation leaves them no room.
                LeadingChipFlow(spacing: 8, firstRowTrailing: (smallChrome ? 22 : 28) + 8, centersRows: true) {
                    citationPill
                    chapterCapsule
                    matchBadges
                }
                .overlay(alignment: .topTrailing) { actionsControl }
            }
            if !compact, (settings.showHadithChainCounts && !dense) || forcesCounts,
               HadithReachLine.shows(reach, attributed, verdicts: verdicts, qudsi: qudsi, agreed: agreed) {
                let tree = reach?.hasTree ?? false
                HadithReachLine(reach: reach, attribution: attributed, verdicts: verdicts, qudsi: qudsi, agreed: agreed,
                                accent: settings.accentColor.color, interactive: !isSelecting, door: factsDoor) {
                    settings.hapticFeedback()
                    showFacts = true
                }
                .sheet(isPresented: $showFacts, onDismiss: {
                    guard opensChainsNext else { return }
                    opensChainsNext = false
                    // A list that shows trees pushes its own (`onOpenTree`); elsewhere the tree's sheet.
                    if tree, let onOpenTree { onOpenTree() } else if tree { showTreeSheet = true } else { showChainSheet = true }
                }) {
                    HadithFactsSheet(reference: displayReference, reach: reach, attribution: attributed, verdicts: verdicts,
                                     qudsi: qudsi, agreed: agreed, accent: settings.accentColor.color,
                                     open: !(tree || hasChain) ? nil : {
                        opensChainsNext = true
                        showFacts = false
                    })
                    .smallMediumSheetPresentation()
                }
            }

            VStack(alignment: .leading, spacing: smallChrome ? 4 : 10) {
                // The note, the ayah row's card above the text (2026-12-13; until then a grey caption under
                // the grading that a tap did nothing to): a tap edits it. A search snippet leaves it out.
                if !compact, let note = noteText {
                    ReaderNoteCard(text: note, accent: settings.accentColor.color,
                                   onTap: isSelecting || preview != nil ? nil : {
                        settings.hapticFeedback()
                        noteDraft = note
                        showNoteSheet = true
                    })
                }

                // A field that matched (or carries the guaranteed span) is forced visible even when its
                // toggle is off - a searched row must never hide the very text that matched, the ayah
                // rows' `showArabicLine` rule.
                if compact || settings.showHadithArabic || visibility.mArabic || visibility.guaranteeArabic
                    || !cross.arabic.isEmpty, !text.arabic.isEmpty {
                    // The chain apart from the hadith: a reading row whose chain the app read draws it
                    // smaller and secondary, a tap on it opening the chain sheet, and the hadith opens at
                    // its final narrator, as the English line does. Above the hadith by default (Abu,
                    // 2026-11-15: "For chain of narration put it at the top not the bottom"), beneath it
                    // with `hadithChainFirst` off, where it sat from 2026-11-02. A compact or windowed
                    // (searched) row keeps the text whole, as does a span that would straddle the cut.
                    let cut = (!compact && arabicWindow == nil)
                        ? HadithChainStore.shared.matnStart(slug: book.slug, idInBook: hadith.idInBook, arabic: text.arabic)
                        : nil
                    if let cut, let parts = HadithChainCut.split(text.arabic, at: cut, spans: arabicPaint) {
                        VStack(alignment: .trailing, spacing: dense ? 5 : 8) {
                            // Hidden (`hidesChainLines`): the hadith alone, from its final narrator.
                            if settings.hadithChainFirst && !hidesChainLines {
                                arabicChainLine(parts, term: paintTerm, usesCustomFace: arabicUsesCustomFace)
                            }
                            arabicText(parts.matn, spans: parts.matnSpans, term: paintTerm,
                                       guarantee: guaranteesArabic, font: arabicFont,
                                       usesCustomFace: arabicUsesCustomFace, color: .primary)
                            if !settings.hadithChainFirst && !hidesChainLines {
                                arabicChainLine(parts, term: paintTerm, usesCustomFace: arabicUsesCustomFace)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                    Group {
                    if !compact {
                        arabicText(text.arabic, spans: arabicPaint, term: paintTerm, guarantee: guaranteesArabic,
                                   font: arabicFont, usesCustomFace: arabicUsesCustomFace, color: .primary)
                    } else {
                    // Hide Tashkeel after the window is chosen: its spans were worked out over the full text.
                    // A searched row keeps every dot and joined letter, so its match can be painted.
                    let searched = arabicWindow != nil || !paintTerm.isEmpty || !arabicPaint.isEmpty
                    let shown = HadithTashkeel.shown(
                        // A clamped row shows two lines, so a giant narration's opening is all it needs,
                        // and the opening is short enough for the chosen face.
                        arabicWindow?.text ?? (compact ? HadithArabicChunks.preview(text.arabic) : text.arabic),
                        spans: arabicWindow?.spans ?? arabicPaint, dots: !searched, spacing: !searched,
                        extent: arabicWindow != nil ? .passage : compact ? .opening : .whole)
                    HighlightedSnippet(
                        source: shown.text,
                        // A window arrives with its spans already worked out over the whole narration.
                        term: arabicWindow == nil ? paintTerm : "",
                        font: arabicFont,
                        accent: settings.accentColor.color,
                        fg: .primary,
                        // A result whose match is in the English keeps the Arabic's opening, two lines of it.
                        lineLimit: isSearchResult && !arabicCarriesMatch ? 2 : nil,
                        highlightAllahNames: settings.highlightAllahNamesHadith,
                        guaranteeMatch: arabicWindow == nil && guaranteesArabic,
                        // The classical faces draw "،" as an ornament circle - commas fall back to the
                        // system face.
                        extraHighlightRanges: shown.spans
                    )
                    .arabicFontDesign(custom: arabicUsesCustomFace)
                    .multilineTextAlignment(.trailing)
                    .lineSpacing(compact ? 0 : arabicLineSpacing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    // `.trailing` is the RIGHT edge only left to right: the Arabic hugs the right edge in
                    // the Arabic interface too.
                    .environment(\.layoutDirection, .leftToRight)
                    }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    }
                }

                // Cross-language spans FORCE the English block visible too: an Arabic hit whose aligned
                // English words were found must show them even with the English toggle off.
                if compact || settings.showHadithEnglish || visibility.mNarrator || visibility.mText
                    || visibility.guaranteeNarrator || visibility.guaranteeText
                    || !cross.narrator.isEmpty || !cross.text.isEmpty {
                    // The chain in English, on the side of the English the Arabic chain is on of the
                    // Arabic: a reading row only, as there (a searched row shows its match, not its chain).
                    // A row with no English text has the line too, whole, up to its last narrator (Abu,
                    // 2026-12-05: "Every arabic chain should have english chain"): 28,700 rows of the
                    // Musnad and ad-Darimi showed an Arabic chain and not a word of English.
                    // Such a row keeps it under Compact too, or with the Arabic off it would show no text.
                    let hasEnglish = !(text.narrator.isEmpty && text.text.isEmpty)
                    let englishChain = (!compact && englishWindow == nil && !settings.hadithChainHidden
                                        && !(hidesChainLines && (hasEnglish || settings.showHadithArabic)))
                        ? HadithChainStore.shared.englishLine(slug: book.slug, idInBook: hadith.idInBook, arabic: text.arabic,
                                                              includingTop: !hasEnglish)
                        : nil
                    if let englishChain, settings.hadithChainFirst {
                        englishChainLine(englishChain)
                    }

                    // The translator's notes come out of the text: a reading row has their numbers and the
                    // notes beneath, a compact one the narration alone. A search result keeps its text whole.
                    let split = compact && !searchText.isEmpty ? nil
                        : EnglishHadithNotes.parts(slug: book.slug, idInBook: hadith.idInBook,
                                                   narrator: text.narrator, text: text.text)
                    let noteSpans = split?.noteLines.map { $0.spans(englishPaint) } ?? []
                    let foundInNotes = noteSpans.contains { !$0.isEmpty }
                        || split?.notes.contains { paints(paintTerm, in: $0.text) } == true

                    // The narrator is PART of the English text - it shows whenever English does (there is no
                    // separate toggle; a hadith without its isnad line reads incomplete).
                    if !text.narrator.isEmpty {
                        HighlightedSnippet(
                            source: split?.narrator.text ?? text.narrator,
                            // The narrator line is the chain: a Text Only search paints nothing in it.
                            term: part == .text ? "" : searchText,
                            font: .system(size: englishFontSize).italic(),
                            accent: settings.accentColor.color,
                            fg: .secondary,
                            // The narrator line is English text like any other - "Allah's Messenger" in an
                            // isnad gets the same red as the body, both scripts, like the Quran.
                            highlightAllahNames: settings.highlightAllahNamesHadith,
                            guaranteeMatch: part != .text && visibility.guaranteeNarrator,
                            extraHighlightRanges: part == .text ? [] : split?.narrator.spans(cross.narrator) ?? cross.narrator,
                            noteMarks: compact ? [] : split?.narrator.marks ?? []
                        )
                        .opensFootnotes(compact ? [] : split?.notes ?? [], accent: settings.accentColor.color)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        // The English narrator line and narration read left to right in the Arabic
                        // interface too.
                        .leftToRightContent()
                    }

                    if !text.text.isEmpty {
                        HighlightedSnippet(
                            source: englishWindow?.text ?? split?.text.text ?? text.text,
                            term: englishWindow == nil ? paintTerm : "",
                            font: .system(size: englishFontSize),
                            accent: settings.accentColor.color,
                            fg: .primary,
                            highlightAllahNames: settings.highlightAllahNamesHadith,
                            guaranteeMatch: englishWindow == nil && part == .whole && visibility.guaranteeText && !foundInNotes,
                            extraHighlightRanges: englishWindow?.spans ?? split?.text.spans(englishPaint) ?? englishPaint,
                            noteMarks: compact ? [] : split?.text.marks ?? []
                        )
                        .opensFootnotes(compact ? [] : split?.notes ?? [], accent: settings.accentColor.color)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .leftToRightContent()
                    }

                    if !compact, let split, !split.notes.isEmpty {
                        FootnotesDisclosure(count: split.notes.count, size: footnoteSize, accent: settings.accentColor.color,
                                            startsOpen: split.startsOpen || foundInNotes) {
                            FootnoteList(notes: split.notes, size: footnoteSize, accent: settings.accentColor.color,
                                         term: paintTerm, spans: noteSpans)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .leftToRightContent()
                    }

                    if let englishChain, !settings.hadithChainFirst {
                        englishChainLine(englishChain)
                    }
                }

                // The scholar verdicts, sunnah.com's way, at the foot of the hadith (Abu, 2026-11-28: "put
                // the grading back at the bottom rather than at the top"; from 2026-10-31 until then they
                // stood under the reference). Deliberately OUTSIDE the Arabic/English blocks above: the
                // grading is part of the hadith, not a display preference, so it renders whenever the
                // hadith has grades, including with both display toggles off.
                // A tap on the grade explains its words (Abu, 2026-12-24: "Explain what lighayri means and all
                // the other terms when I click on it"). Until then it opened the chain the grade rests on
                // (2026-10-27: "if I click on the ruling ... see chain"), which the glyph at its end still does.
                if !compact, !grades.isEmpty {
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        HadithGradeExplainer(grades: grades, verdicts: verdicts, accent: settings.accentColor.color) {
                            VStack(alignment: .leading, spacing: dense ? 3 : 5) {
                                arabicGradeLine(grades)
                                HadithGradeLine(grades: grades, font: .system(size: gradeFontSize))
                            }
                        }
                        if hasChain {
                            Button {
                                settings.hapticFeedback()
                                showChainSheet = true
                            } label: {
                                Image(systemName: "point.3.connected.trianglepath.dotted")
                                    .font(.system(size: gradeFontSize * 0.9))
                                    .foregroundColor(settings.accentColor.color)
                                    // A finger's width, laid over the row's own margin so that nothing moves.
                                    .padding(12)
                                    .contentShape(Rectangle())
                                    .padding(-12)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("Chain of Narrators"))
                            .accessibilityHint(Text("Shows the chain of narrators"))
                        }
                    }
                    .allowsHitTesting(!isSelecting)
                } else {
                    if !compact { arabicGradeLine(grades) }
                    HadithGradeLine(grades: grades, font: .system(size: gradeFontSize))
                }
            }
            // A hold on the hadith opens its actions sheet (`actionsHold`), on the text and what sits
            // with it, never the header's controls: the ⋯ keeps its own hold (Share Hadith).
            .highPriorityGesture(actionsHold, including: holdOpensActions ? .all : .subviews)
        }
        // Compact reading takes back part of the List row's own inset as well, the ayah row's
        // `compactRowTrim`; a reading row sits in the List's inset as the ayah row does.
        .padding(.vertical, compact ? 2 : (dense ? -5 : 0))
        // A pinch zooms this hadith in place (`zoomScale`).
        .simultaneousGesture(RowZoomPinch(scale: $zoomScale, base: $zoomBase))
        // A listed narration opens in its chapter on a tap anywhere its own controls leave free.
        .modifier(HadithRowOpenTap(open: onOpen))
        // The swipes every ayah row has too (2026-12-13): bookmark on the leading edge, share and copy
        // on the trailing one, and a chapter search result's Scroll Down first on the leading edge, so
        // a full swipe jumps to it as a tap does. Inert outside a List (the standalone cards), harmless
        // there. Off while selecting, like the menu.
        .swipeActions(edge: .leading) {
            if !isSelecting, preview == nil {
                if let onScrollDown {
                    ScrollDownButton(action: onScrollDown)
                }

                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { userData.toggleBookmarkOrConfirm(book: book, hadith: hadith) }
                } label: {
                    Label(isBookmarked ? "Unbookmark Hadith" : "Bookmark Hadith",
                          systemImage: isBookmarked ? "bookmark.fill" : "bookmark")
                }
                .tint(settings.accentColor.color)
            }
        }
        .swipeActions(edge: .trailing) {
            if !isSelecting, preview == nil {
                Button {
                    settings.hapticFeedback()
                    showShareSheet = true
                } label: {
                    Label("Share Hadith", systemImage: "square.and.arrow.up")
                }
                .tint(settings.accentColor.color)

                Button {
                    settings.hapticFeedback()
                    HadithShareSheet.copyToPasteboard(book: book, hadiths: [hadith])
                } label: {
                    Label("Copy Hadith", systemImage: "doc.on.doc")
                }
                .tint(.secondary)
            }
        }
        .sheet(isPresented: $showActionsSheet, onDismiss: openPendingActionRequest) {
            HadithActionsSheet(
                book: book, hadith: hadith, offers: actionOffers, openInBook: openInBook,
                onSelectHadiths: onSelectHadiths,
                onRequest: { request in
                    pendingActionRequest = request
                    showActionsSheet = false
                }
            )
            .smallMediumSheetPresentation()
        }
        .sheet(isPresented: $showShareSheet) {
            HadithShareSheet(book: book, hadith: hadith)
                .smallMediumSheetPresentation(startLarge: HadithShareSheet.opensLarge())
        }
        .sheet(isPresented: $showSelectTextSheet) {
            SelectHadithTextSheet(book: book, hadith: hadith)
                .smallMediumSheetPresentation()
        }
        .sheet(isPresented: $showChainSheet) {
            HadithChainSheet(book: book, hadith: hadith)
        }
        .sheet(isPresented: $showTreeSheet) {
            if let summary = HadithIsnadTreeStore.shared.summary(slug: book.slug, idInBook: hadith.idInBook) {
                HadithIsnadTreeSheet(book: book, hadith: hadith, summary: summary)
            }
        }
        .sheet(isPresented: $showSimilarSheet) {
            SimilarHadithsSheet(book: book, hadith: hadith)
        }
        .sheet(isPresented: $showExplanationSheet) {
            HadithExplanationSheet(book: book, hadith: hadith)
        }
        #if DEBUG
        .onAppear {
            // "-openHadithChain bukhari:1" / "-openSimilarHadiths bukhari:1" / "-openHadithExplanation
            // bukhari:1" / "-openHadithActions bukhari:1" (slug:idInBook, with -launchHadithOpen): that row
            // opens its chain, its similar narrations, its explanation, or what a hold opens.
            let arguments = ProcessInfo.processInfo.arguments
            guard !compact else { return }
            let target = "\(book.slug):\(hadith.idInBook)"
            if let index = arguments.firstIndex(of: "-openHadithExplanation"), arguments.indices.contains(index + 1),
               arguments[index + 1] == target, !Self.debugExplanationOpened {
                Self.debugExplanationOpened = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showExplanationSheet = true }
            }
            if let index = arguments.firstIndex(of: "-openHadithChain"), arguments.indices.contains(index + 1),
               arguments[index + 1] == target, !Self.debugChainOpened {
                Self.debugChainOpened = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showChainSheet = true }
            }
            if let index = arguments.firstIndex(of: "-openSimilarHadiths"), arguments.indices.contains(index + 1),
               arguments[index + 1] == target, !Self.debugSimilarOpened {
                Self.debugSimilarOpened = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showSimilarSheet = true }
            }
            if let index = arguments.firstIndex(of: "-openHadithActions"), arguments.indices.contains(index + 1),
               arguments[index + 1] == target, !Self.debugActionsOpened {
                Self.debugActionsOpened = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showActionsSheet = true }
            }
        }
        #endif
        #if os(iOS) && canImport(FoundationModels)
        .sheet(isPresented: $showSummarize) {
            // Single-source: one narration, not a set of editions, so no `multiSource` and no
            // gatherer - the text is already in hand. Follow-up questions re-ground on this same
            // narration, which is what keeps the answers about THIS hadith.
            SummarizeSheet(
                title: reference,
                displayTitle: displayReference,
                sourceText: summarizeSource,
                excludedNote: summarizeExcludedNote
            )
        }
        #endif
        .sheet(isPresented: $showNoteSheet) {
            // The ayah note editor, for a hadith: same sheet, same respect check, saved onto the bookmark.
            NoteEditorSheet(
                title: String(localized: "Note for \(displayReference)"),
                text: $noteDraft,
                onAttemptSave: { text in
                    if textContainsProfanity(text) {
                        return false
                    }
                    withAnimation(.easeInOut) {
                        userData.setNote(book: book, hadith: hadith, note: text)
                    }
                    return true
                },
                onCancel: {},
                onSave: {}
            )
            .smallMediumSheetPresentation()
        }
    }

    /// A hold opens the actions sheet, as a hold on an ayah does (`AyahRow.actionsHoldGesture`; Abu,
    /// 2026-12-13: "Hadith gets Quran-only features"). Until then a hold lifted the row into a context
    /// menu. Off while selecting, where a hold belongs to the host (it selects the run up to this
    /// hadith), and in a settings preview.
    private var actionsHold: some Gesture {
        LongPressGesture(minimumDuration: 0.45).onEnded { _ in
            settings.hapticFeedback()
            showActionsSheet = true
        }
    }

    private var holdOpensActions: Bool { !isSelecting && preview == nil }

    /// What the actions sheet offers, from the questions the menu asks.
    private var actionOffers: HadithActionsSheet.Offers {
        let text = hadith.allText
        return HadithActionsSheet.Offers(
            explanation: hasExplanation,
            chain: hasChain,
            tree: reach?.hasTree == true,
            similar: hasSimilar,
            sunnahURL: hadith.sunnahComURL(bookSlug: book.slug),
            summarize: summarizeOffered,
            arabicToSpeak: spokenArabic(text.arabic),
            englishToSpeak: [text.narrator, text.text].filter { !$0.isEmpty }.joined(separator: "\n")
        )
    }

    /// The sheet the actions sheet asked for, once it is down.
    private func openPendingActionRequest() {
        guard let request = pendingActionRequest else { return }
        pendingActionRequest = nil
        switch request {
        case .note:
            noteDraft = noteText ?? ""
            showNoteSheet = true
        case .share: showShareSheet = true
        case .selectText: showSelectTextSheet = true
        case .explanation: showExplanationSheet = true
        case .chain: showChainSheet = true
        case .tree: showTreeSheet = true
        case .similar: showSimilarSheet = true
        case .summarize:
            #if os(iOS) && canImport(FoundationModels)
            showSummarize = true
            #endif
        }
    }

    /// The row's ellipsis button's menu (a hold opens `HadithActionsSheet` instead since 2026-12-13).
    ///
    /// No title row, and none on the ayah ⋯ either: the reference is on the pill beside the ⋯ (Abu,
    /// 2026-12-13, to make room for Highlight: with it and the title, Share Hadith was cut in half
    /// and the menu scrolled on the iPhone 17 Pro).
    @ViewBuilder
    private var menuContent: some View {
        // The ayah ⋯ menu's words, order and nesting (Abu, 2026-12-13: "consistency and
        // standardization" between the Quran and the Hadith): Bookmark, Copy and Share in one row
        // (`AyahRow.ayahQuickRow`), then the highlight colors and Add Note, or Edit and Remove once a note is
        // saved; then See Explanation where See Tafsir sits, Chain of Narrators beside it (Abu kept it
        // on top), and the rest of the study under Study Hadith, as Study Ayah holds the ayah's.
        //
        // ONE share surface and ONE copy, both driven by the same composition options - the pile of
        // per-field copy actions collapsed into the Share Hadith sheet. Copy takes what Share last
        // made, the card or the words, as Copy Ayah does (2026-12-13).
        MenuRow {
            MenuRowToggle(String(localized: "Bookmark"), systemImage: isBookmarked ? "bookmark.fill" : "bookmark",
                          isOn: isBookmarked) {
                withAnimation(.easeInOut) { userData.toggleBookmarkOrConfirm(book: book, hadith: hadith) }
            }
            MenuRowButton(String(localized: "Copy"), systemImage: "doc.on.doc") {
                HadithShareSheet.copyToPasteboard(book: book, hadiths: [hadith])
            }
            MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up") { showShareSheet = true }
        }

        // Directly under the bookmark, as in the ayah menus, because it IS a bookmark action:
        // picking a color saves the hadith and paints its bookmark in that color.
        highlightMenu

        if noteText == nil {
            Button {
                settings.hapticFeedback()
                noteDraft = ""
                showNoteSheet = true
            } label: {
                Label("Add Note", systemImage: "note.text")
            }
        } else {
            NoteMenuRow {
                noteDraft = noteText ?? ""
                showNoteSheet = true
            } remove: {
                userData.removeNoteWithUndo(slug: book.slug, idInBook: hadith.idInBook)
            }
        }

        Divider()

        // The groups of the ayah menus, in their order (Abu, 2026-11-15: "Split up menus with dividers
        // so it's cleaner all over"): marking above, then study, then reading aloud, then the text
        // out (select, copy, share). A group that is absent takes its divider with it.
        // In a study sheet (a narrator's hadiths, Similar Hadiths, a tree's): the narration in its book,
        // the sheet closing on the way (`hadithOpenInBook`).
        if let openInBook {
            Button {
                settings.hapticFeedback()
                openInBook(book.slug, hadith.idInBook)
            } label: {
                // The app's one "open this in its tab" (`OpenInTab`).
                Label(OpenInTab.hadithTitle, systemImage: OpenInTab.hadithSymbol)
            }
        }

        // The Hadith Encyclopedia's explanation of this narration, when it has one (Abu, 2026-11-02:
        // "bring hadith explanation"; HadithExplanations.swift): the hadith's See Tafsir.
        if hasExplanation {
            Button {
                settings.hapticFeedback()
                showExplanationSheet = true
            } label: {
                Label("See Explanation", systemImage: "text.book.closed")
            }
        }

        // The narration's isnad, drawn in Arabic and shareable (HadithChainSheet).
        if hasChain {
            Button {
                settings.hapticFeedback()
                showChainSheet = true
            } label: {
                Label("Chain of Narrators", systemImage: "point.3.connected.trianglepath.dotted")
            }
        }

        let counted = reach
        let sunnahURL = hadith.sunnahComURL(bookSlug: book.slug)
        let hasStudy = studyMenuHasItems(counted: counted, sunnahURL: sunnahURL)
        if hasStudy {
            studyMenu(counted: counted, sunnahURL: sunnahURL)
        }

        if hasChain || hasExplanation || hasStudy || openInBook != nil {
            Divider()
        }

        // Read aloud by the system voices (Abu, 2026-11-02; Tilawa's Listen button): the Arabic as the
        // row shows it (the chain left out when it sits beneath the hadith), or the English with its
        // narrator line. A hadith being read offers Stop instead; the voices gate each language.
        let text = hadith.allText
        let arabicToSpeak = spokenArabic(text.arabic)
        let englishToSpeak = [text.narrator, text.text].filter { !$0.isEmpty }.joined(separator: "\n")
        if Self.isBeingRead(ArabicSpeech.shared.currentText, book: book, hadith: hadith) {
            Button {
                settings.hapticFeedback()
                ArabicSpeech.shared.stop()
            } label: {
                Label("Stop Reading", systemImage: "stop.fill")
            }

            Divider()
        } else {
            let canArabic = ArabicSpeech.shared.isAvailable && !arabicToSpeak.isEmpty
            let canEnglish = ArabicSpeech.shared.isEnglishAvailable && !englishToSpeak.isEmpty
            if canArabic || canEnglish {
                PlayHadithMenuRow(
                    arabic: canArabic ? { ArabicSpeech.shared.speak(arabicToSpeak, rate: 0.42) } : nil,
                    english: canEnglish ? { ArabicSpeech.shared.speakEnglish(englishToSpeak) } : nil
                )
            }
        }

        // The ayah rows' Select Text (2026-09-21): the narration lifted into a sheet where a drag
        // selects text instead of fighting the list for the scroll.
        Button {
            settings.hapticFeedback()
            showSelectTextSheet = true
        } label: {
            Label("Select Text", systemImage: "selection.pin.in.out")
        }
        // No "Select Hadiths" here, unlike the ayah menu's Select Ayahs: the chapter title's menu starts
        // select mode.
    }

    /// The ayah menus' row of colors, for this hadith.
    private var highlightMenu: some View {
        let current = hadithHighlight
        return HighlightMenuRow(
            current: current,
            settings: settings,
            toggle: { color in
                userData.setHighlight(book: book, hadith: hadith, color: current == color ? nil : color)
            },
            remove: { userData.setHighlight(book: book, hadith: hadith, color: nil) }
        )
    }

    /// Whether Study Hadith has anything to hold, so an empty submenu never shows.
    private func studyMenuHasItems(counted: HadithIsnadTreesPack.Summary?, sunnahURL: URL?) -> Bool {
        if counted?.hasTree == true || hasSimilar || sunnahURL != nil { return true }
        if HadithReachLine.shows(counted, attribution, qudsi: isQudsi, agreed: isAgreedUpon) { return true }
        return summarizeOffered
    }

    /// Summarize with AI's gate: present only where Apple Intelligence runs (the OnDeviceAsk
    /// pattern: absent rather than present and dead).
    private var summarizeOffered: Bool {
        #if os(iOS) && canImport(FoundationModels)
        return OnDeviceAsk.isAvailable && canSummarize
        #else
        return false
        #endif
    }

    /// The deeper study of the hadith as one submenu, Study Ayah's twin: the tree of its chains (or,
    /// for one chain, what it is called), the narrations like it, the narration on sunnah.com, and
    /// the AI summary last, as in Study Ayah.
    @ViewBuilder
    private func studyMenu(counted: HadithIsnadTreesPack.Summary?, sunnahURL: URL?) -> some View {
        Menu {
            // Every chain of it as one tree, the counts and its name by the narrowest point under the
            // title, so a hold says them whatever the row shows.
            if let counted, counted.hasTree {
                Button {
                    settings.hapticFeedback()
                    showTreeSheet = true
                } label: {
                    Label {
                        Text("Tree of Narrators")
                        Text(verbatim: HadithReachLine.spoken(counted, attribution: attribution, qudsi: isQudsi, agreed: isAgreedUpon))
                    } icon: {
                        Image(systemName: "arrow.triangle.branch")
                    }
                }
            } else if HadithReachLine.shows(counted, attribution, qudsi: isQudsi, agreed: isAgreedUpon) {
                // One chain, no tree: what it is called and whose words it ends with, said as a line
                // of the menu.
                Text(verbatim: HadithReachLine.spoken(counted, attribution: attribution, qudsi: isQudsi, agreed: isAgreedUpon))
            }

            // The other narrations on the shelf that carry this text, or nearly (SimilarHadithsSheet).
            if hasSimilar {
                Button {
                    settings.hapticFeedback()
                    showSimilarSheet = true
                } label: {
                    Label {
                        Text("Similar Hadiths")
                        Text(verbatim: HadithActionCounts.hadiths(SimilarHadithsStore.shared.matchCount(slug: book.slug, idInBook: hadith.idInBook)))
                    } icon: {
                        Image(systemName: "doc.text.magnifyingglass")
                    }
                }
            }

            // The narration on sunnah.com, whose numbering and grades the app carries (Abu, 2026-12-12:
            // "For Hadith have a button to open it in sunnah.com"). Absent for a book the site lacks.
            if let sunnahURL {
                Divider()
                OpenOnSunnahComButton(url: sunnahURL)
            }

            #if os(iOS) && canImport(FoundationModels)
            if summarizeOffered {
                Divider()

                Button {
                    settings.hapticFeedback()
                    showSummarize = true
                } label: {
                    Label("Summarize with AI", systemImage: "text.append")
                }
            }
            #endif
        } label: {
            Label("Study Hadith", systemImage: "books.vertical")
        }
    }
}

/// The hadith read aloud, in Arabic and in English side by side (a Play Hadith submenu of the two until
/// 2026-12-22). No caption: with one, the ⋯ menu ran past the screen on the iPhone 17 Pro.
struct PlayHadithMenuRow: View {
    let arabic: (() -> Void)?
    let english: (() -> Void)?

    var body: some View {
        MenuRow {
            if let arabic {
                MenuRowButton(String(localized: "Play Arabic"), systemImage: "speaker.wave.2", columns: 2, action: arabic)
            }
            if let english {
                MenuRowButton(String(localized: "Play English"), systemImage: "speaker.wave.2", columns: 2, action: english)
            }
        }
    }
}

/// "Open on Sunnah.com" in every hadith menu: the narration's own page there, in the browser.
struct OpenOnSunnahComButton: View {
    let url: URL

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            UIApplication.shared.open(url)
        } label: {
            Label("Open on Sunnah.com", systemImage: "safari")
        }
    }
}

/// The hadith searches' recent-queries chips over the shared hadith history: the tab root and the
/// book view both show these inside the search-help card that floats over the list while the field
/// is focused and empty. Picking one re-runs it (and bumps it to the front), the ✕ forgets it.
struct HadithRecentSearches: View {
    private let settings = Settings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @Binding var searchText: String

    var body: some View {
        RecentSearchChips(
            queries: settings.hadithSearchHistory,
            onPick: { query in
                withAnimation {
                    searchText = query
                    settings.addHadithSearchHistory(query)
                }
                endEditing()
            },
            onRemove: { settings.removeHadithSearchHistory($0) }
        )
    }
}

// MARK: - Search-result snippets

extension Array where Element == HadithRankedSearch.Correction {
    /// One side of the corrections (`\.to`, what was searched; `\.from`, what was typed) for the
    /// "Showing results for ... instead of ..." line: curly quotes and commas in English, guillemets
    /// in the Arabic list format in Arabic.
    func quotedWords(_ side: KeyPath<HadithRankedSearch.Correction, String>) -> String {
        let quoted = map { AppLanguage.isArabicScript ? "\u{00AB}\($0[keyPath: side])\u{00BB}" : "\u{201C}\($0[keyPath: side])\u{201D}" }
        return quoted.sentenceList { $0.joined(separator: ", ") }
    }
}

/// The stretch of a narration a compact search row shows: about `length` UTF-16 units around the
/// first match, opened at the sentence the match is in when that sentence starts close by, closed at
/// a sentence end when one is near and at a word otherwise, with "\u{2026}" on each side that was cut.
/// The text itself is never touched: the window is a slice of it, and the ellipses sit outside.
enum HadithSearchSnippet {
    struct Window {
        let text: String
        /// The highlight spans that fall inside the window, re-based onto `text` (UTF-16).
        let spans: [NSRange]
    }

    /// About three or four lines of each script at the row's size.
    static let englishLength = 180
    /// Longer in units, not on screen: vocalized Arabic spends nearly a unit on marks per letter.
    static let arabicLength = 250
    /// How far back a sentence start may sit and still open the window.
    private static let sentenceReach = 120
    /// What stays in front of the match when its sentence started further back than that.
    private static let lead = 70

    private static let sentenceEnds: Set<unichar> = [0x2E, 0x21, 0x3F, 0x0A, 0x061F, 0x06D4]
    private static let whitespace: Set<unichar> = [0x20, 0x0A, 0x09, 0x0D, 0xA0]
    /// What may trail a sentence end before the next sentence begins: closing quotes and brackets.
    private static let closers: Set<unichar> = [0x22, 0x27, 0x29, 0x5D, 0x201D, 0x2019, 0xBB]

    /// Nil when the text is short enough to show whole (the caller keeps its ordinary path).
    /// `spans` are UTF-16 ranges over `source`, in any order; the earliest one is the anchor. With no
    /// span at all (a meaning match) the window is the opening.
    static func window(of source: String, spans: [NSRange], length: Int) -> Window? {
        let text = source as NSString
        let total = text.length
        guard total > length + 60 else { return nil }
        let valid = spans.filter { $0.location >= 0 && $0.length > 0 && NSMaxRange($0) <= total }
            .sorted { $0.location < $1.location }
        let anchorStart = valid.first?.location ?? 0
        let anchorEnd = valid.first.map(NSMaxRange) ?? 0

        var start = 0
        if anchorStart > lead {
            start = sentenceStart(in: text, before: anchorStart)
                ?? wordStart(in: text, from: anchorStart - lead, before: anchorStart)
        }
        while start < anchorStart, whitespace.contains(text.character(at: start)) { start += 1 }
        var end = min(total, max(start + length, anchorEnd))
        if end < total {
            let earliest = max(anchorEnd, start + length * 3 / 5)
            end = sentenceEnd(in: text, from: earliest, to: min(total, start + length + 60))
                ?? wordEnd(in: text, from: end, after: max(anchorEnd, start + 1))
        } else if start > 0, end - start < length {
            // The match sits near the end: spend the unused length in front of it.
            start = min(start, wordStart(in: text, from: max(0, total - length), before: start))
        }
        guard start > 0 || end < total else { return nil }

        // Every cut above lands on whitespace or a sentence mark; this only matters for a text with
        // neither in reach, where a cut must still not split a letter from its marks.
        let cut = text.rangeOfComposedCharacterSequences(for: NSRange(location: start, length: max(0, end - start)))
        var slice = text.substring(with: cut)
        while let last = slice.unicodeScalars.last, CharacterSet.whitespacesAndNewlines.contains(last) {
            slice.unicodeScalars.removeLast()
        }
        let opens = cut.location > 0
        let closes = NSMaxRange(cut) < total
        let shown = NSRange(location: cut.location, length: (slice as NSString).length)
        // A paragraph takes its direction from its first strong character. A window into an English
        // narration that happens to open at ﷺ (an Arabic-script character) laid the whole English
        // passage out right to left, punctuation flipped. When the window's first strong character
        // disagrees with the full text's, an invisible mark restores the text's own direction.
        let mark: String = {
            guard let whole = firstStrongIsRTL(source), let part = firstStrongIsRTL(slice), whole != part else { return "" }
            return whole ? "\u{200F}" : "\u{200E}"
        }()
        let head = mark + (opens ? "\u{2026}" : "")
        let shift = cut.location - (head as NSString).length
        let rebased: [NSRange] = valid.compactMap { span in
            let clipped = NSIntersectionRange(span, shown)
            return clipped.length > 0 ? NSRange(location: clipped.location - shift, length: clipped.length) : nil
        }
        // A window that closes on a finished sentence sets its ellipsis off with a space: "debt. …"
        // says more follows, where "debt.…" read as a typo.
        let endsSentence = (slice as NSString).length > 0 && {
            let last = (slice as NSString).character(at: (slice as NSString).length - 1)
            return sentenceEnds.contains(last) || closers.contains(last)
        }()
        let tail = closes ? (endsSentence ? " \u{2026}" : "\u{2026}") : ""
        return Window(text: head + slice + tail, spans: rebased)
    }

    /// Nil when the text has no letter at all.
    private static func firstStrongIsRTL(_ text: String) -> Bool? {
        for scalar in text.unicodeScalars {
            let value = scalar.value
            // The honorific ligatures (ﷺ and its neighbours) are symbols, not letters, yet they are
            // strongly right-to-left, and they are exactly what opens these windows.
            if (0xFDF0...0xFDFD).contains(value) { return true }
            guard scalar.properties.isAlphabetic else { continue }
            return (0x0590...0x08FF).contains(value) || (0xFB1D...0xFDFF).contains(value) || (0xFE70...0xFEFF).contains(value)
        }
        return nil
    }

    /// Where the sentence holding `location` begins, when that is within `sentenceReach` of it.
    private static func sentenceStart(in text: NSString, before location: Int) -> Int? {
        let floor = max(0, location - sentenceReach)
        var index = location - 1
        while index >= floor {
            if sentenceEnds.contains(text.character(at: index)) {
                var next = index + 1
                while next < location, closers.contains(text.character(at: next)) { next += 1 }
                // A full stop inside a word or a number ("3.5") is not a sentence end; a line break always is.
                let isLineBreak = text.character(at: index) == 0x0A
                if isLineBreak || (next < location && whitespace.contains(text.character(at: next))) {
                    while next < location, whitespace.contains(text.character(at: next)) { next += 1 }
                    return next
                }
            }
            index -= 1
        }
        return floor == 0 ? 0 : nil
    }

    /// The first sentence end in `from..<to`, as the index just past it (closers included).
    private static func sentenceEnd(in text: NSString, from: Int, to: Int) -> Int? {
        guard from < to else { return nil }
        var index = from
        while index < to {
            if sentenceEnds.contains(text.character(at: index)) {
                var next = index + 1
                while next < text.length, closers.contains(text.character(at: next)) { next += 1 }
                if next >= text.length || whitespace.contains(text.character(at: next)) { return next }
            }
            index += 1
        }
        return nil
    }

    /// The first word start at or after `from` (never past `limit`).
    private static func wordStart(in text: NSString, from: Int, before limit: Int) -> Int {
        guard from > 0 else { return 0 }
        var index = from
        while index < limit, !whitespace.contains(text.character(at: index - 1)) { index += 1 }
        return min(index, limit)
    }

    /// The last word end at or before `from`; `from` itself when no word ends after `floor`.
    private static func wordEnd(in text: NSString, from: Int, after floor: Int) -> Int {
        var index = min(from, text.length - 1)
        while index > floor, !whitespace.contains(text.character(at: index)) { index -= 1 }
        return index > floor ? index : from
    }
}

// MARK: - Long narrations in the custom face

/// A long Arabic narration cut into pieces the custom faces shape correctly.
///
/// The KFGQPC faces drop contextual shaping when ONE `Text` lays out a very long string (every letter
/// draws isolated, the "shattered Arabic" of the longest narrations). Falling back to the system face
/// past a length cliff kept the letters joined and threw the hadith font away, which is the wrong
/// trade for a reading screen. The text is instead split at sentence boundaries into runs under
/// `Settings.hadithArabicChunkLimit` characters, each rendered as its own `Text` in the chosen face:
/// a break between two sentences changes nothing a reader sees, and each run is short enough to shape.
/// Highlight spans that were computed over the whole string are re-based onto the chunk they fall in.
enum HadithArabicChunks {
    struct Chunk: Identifiable {
        let index: Int
        let text: String
        /// The chunk's start in the source, in UTF-16 units (what `NSRange` counts).
        let utf16Offset: Int
        var id: Int { index }
    }

    /// Where a sentence may end: the Arabic full stop and comma, the semicolon and question mark, the
    /// Latin full stop, and a line break.
    private static let boundaries: Set<Character> = [".", "\u{06D4}", "\u{060C}", "\u{061B}", "\u{061F}", "\n", "\u{06D6}"]

    private static let closers: Set<Character> = ["\u{00BB}", "\u{201D}", "\"", ")", "]", "}", "\u{200F}"]

    static func needed(_ text: String) -> Bool {
        // Beginner Mode draws each letter and a space: twice the characters to shape.
        text.count * (HadithTashkeel.beginner ? 2 : 1) >= Settings.arabicShapingCharacterLimit
    }

    /// The splits of the narrations on screen, keyed by the text's hash and length (a hadith's
    /// Arabic is immutable): `HadithArabicText` used to walk every character of a long narration on
    /// every body evaluation. Thread-safe, bounded, dropped under a memory warning.
    private final class ChunkList {
        let chunks: [Chunk]
        init(_ chunks: [Chunk]) { self.chunks = chunks }
    }
    nonisolated(unsafe) private static let splitCache: NSCache<NSString, ChunkList> = {
        let cache = NSCache<NSString, ChunkList>()
        cache.countLimit = 300
        return cache
    }()

    static func purgeCache() {
        splitCache.removeAllObjects()
    }

    /// The whole text as one chunk when it is short enough; sentence-bounded runs otherwise.
    static func split(_ text: String, limit: Int = Settings.hadithArabicChunkLimit) -> [Chunk] {
        guard needed(text) else { return [Chunk(index: 0, text: text, utf16Offset: 0)] }
        let key = "\(text.hashValue):\(text.utf8.count):\(limit)" as NSString
        if let cached = splitCache.object(forKey: key) { return cached.chunks }
        let chunks = computeSplit(text, limit: limit)
        splitCache.setObject(ChunkList(chunks), forKey: key)
        return chunks
    }

    private static func computeSplit(_ text: String, limit: Int) -> [Chunk] {
        var chunks: [Chunk] = []
        var start = text.startIndex
        var lastBoundary: String.Index?
        var count = 0
        var index = text.startIndex
        func emit(upTo end: String.Index) {
            let piece = String(text[start..<end])
            chunks.append(Chunk(index: chunks.count, text: piece,
                                utf16Offset: text.utf16.distance(from: text.utf16.startIndex, to: start)))
            start = end
            count = 0
            lastBoundary = nil
        }
        while index < text.endIndex {
            let character = text[index]
            count += 1
            if boundaries.contains(character) {
                lastBoundary = text.index(after: index)
            } else if lastBoundary == index, closers.contains(character) {
                // The quote or bracket a sentence ends in stays with it, never at the head of the next piece.
                lastBoundary = text.index(after: index)
            }
            if count >= limit {
                // Cut at the last sentence end inside the run, else at the last space, else here.
                let cut = lastBoundary
                    ?? text[start..<index].lastIndex(where: { $0 == " " }).map { text.index(after: $0) }
                    ?? text.index(after: index)
                emit(upTo: cut)
                index = cut
                continue
            }
            index = text.index(after: index)
        }
        if start < text.endIndex { emit(upTo: text.endIndex) }
        return chunks
    }

    /// The spans of `ranges` (UTF-16, over the whole text) that fall inside `chunk`, re-based to it.
    static func ranges(_ ranges: [NSRange], in chunk: Chunk) -> [NSRange] {
        guard !ranges.isEmpty else { return [] }
        let length = chunk.text.utf16.count
        let chunkRange = NSRange(location: chunk.utf16Offset, length: length)
        return ranges.compactMap { range in
            let clipped = NSIntersectionRange(range, chunkRange)
            guard clipped.length > 0 else { return nil }
            return NSRange(location: clipped.location - chunk.utf16Offset, length: clipped.length)
        }
    }

    /// The opening of a narration for a clamped preview (two lines of it are shown): short enough for
    /// the custom face, cut at a word. Cheap already (a prefix walk), so not memoized.
    static func preview(_ text: String, limit: Int = Settings.hadithArabicChunkLimit) -> String {
        guard needed(text) else { return text }
        // Beginner Mode doubles what is shaped: half the opening, the same length on screen.
        let head = text.prefix(HadithTashkeel.beginner ? limit / 2 : limit)
        if let space = head.lastIndex(of: " ") { return String(head[..<space]) }
        return String(head)
    }
}

/// A narration's Arabic and the notes its editor wrote on it, which Bulugh al-Maram stores as one text
/// (`ArabicWriting.notesStart`). Ran together, the reader could not see where the hadith ends.
enum HadithNotes {
    struct Parts {
        let body: String
        let notes: String
        let bodySpans: [NSRange]
        let noteSpans: [NSRange]
    }

    /// Nil where there are no notes, and where a span lies across the cut.
    static func split(_ text: String, spans: [NSRange]) -> Parts? {
        guard let cut = ArabicWriting.notesStart(in: text), cut > 0 else { return nil }
        guard !spans.contains(where: { $0.location < cut && NSMaxRange($0) > cut }) else { return nil }
        let ns = text as NSString
        return Parts(body: ns.substring(to: cut), notes: ns.substring(from: cut),
                     bodySpans: spans.filter { $0.location < cut },
                     noteSpans: spans.filter { $0.location >= cut }.map { NSRange(location: $0.location - cut, length: $0.length) })
    }
}

/// Hide Tashkeel and Signs for the hadiths' Arabic (`hideHadithTashkeel`, off by default), the Quran's
/// switch of the same name for the Hadith tab (Abu, 2026-12-13, the Quran and Hadith consistency
/// pass). Applied where the Arabic is drawn, after the chain is cut and the search window chosen, so
/// those still work on the full text. A search paints its term on the stripped text by itself (the
/// snippet folds the marks); the spans worked out beforehand over the full text are moved onto it.
///
/// Hide Dots (`hideHadithDots`) and Beginner Mode (`hadithBeginnerMode`) joined it (Abu, 2026-12-20:
/// "should we support arabic beginner mode and hide dots for hadith too?"), the Quran's switches of the
/// same names, run the same way and in the Quran reader's order: marks, then dots, then the letters
/// spaced apart. Neither runs on text a search paints a term on (`dots`, `spacing` false there): the
/// snippet folds marks, never dots or the spaces between letters, so the match would go unpainted. The
/// Quran's search results keep the full letters for the same reason.
///
/// Before any of them the text is written as `ArabicWriting` has it (2026-12-25): its punctuation set right, and the
/// mushaf's sukoon and madd in it. The madd changes letters, so it waits with the dots where a search paints.
enum HadithTashkeel {
    static var hidden: Bool { Settings.shared.hideHadithTashkeel }
    static var dotsHidden: Bool { Settings.shared.hideHadithDots }
    static var beginner: Bool { Settings.shared.hadithBeginnerMode }

    /// How a text is written before its marks and dots are taken off: without its marks, only what everyone gets.
    private static func writing(letters: Bool) -> ArabicWriting.Style {
        guard !hidden else { return .always }
        return letters ? Settings.shared.arabicWriting : Settings.shared.arabicWriting.subtracting(.madd)
    }

    static func shown(_ text: String, dots: Bool = true, spacing: Bool = true, extent: ArabicWriting.Extent = .whole) -> String {
        var out = ArabicWriting.written(text, writing(letters: dots), extent: extent)
        if hidden { out = out.removingArabicDiacriticsAndSigns }
        if dots && dotsHidden { out = out.removingArabicDots }
        if spacing && beginner { out = out.beginnerSpaced }
        return out
    }

    /// The opening of a narration for a clamped preview (`HadithArabicChunks.preview`), as the reader shows it.
    static func preview(_ text: String) -> String {
        shown(HadithArabicChunks.preview(text), extent: .opening)
    }

    /// A name on the Hadith tab (a book, its author, a narrator, a grade): its marks as the narrations have
    /// theirs, and its dots always, since a dotless name cannot be read. `term`: what a search paints on it.
    static func name(_ text: String, term: String = "") -> String {
        let written = ArabicWriting.written(text, writing(letters: term.isEmpty))
        return hidden ? written.removingArabicDiacriticsAndSigns : written
    }

    /// A name in what is copied or shared: in ordinary spelling, as the shared narrations are.
    static func sentName(_ text: String) -> String { hidden ? text.removingArabicDiacriticsAndSigns : text }

    /// A narration on a shared picture: as the reader shows it, by the sheet's own Hide Tashkeel.
    static func pictured(_ text: String, hideTashkeel: Bool) -> String {
        hideTashkeel ? ArabicWriting.written(text, .always).removingArabicDiacriticsAndSigns
            : ArabicWriting.written(text, Settings.shared.arabicWriting)
    }

    static func shown(_ text: String, spans: [NSRange], dots: Bool = true, spacing: Bool = true,
                      extent: ArabicWriting.Extent = .whole) -> (text: String, spans: [NSRange]) {
        let written = ArabicWriting.written(text, spans: spans, writing(letters: dots), extent: extent)
        var shown = stripped(written.text, spans: written.spans)
        // The dotless skeleton is swapped scalar for scalar: every span stands.
        if dots && dotsHidden { shown.text = shown.text.removingArabicDots }
        if spacing && beginner { shown = spaced(shown.text, spans: shown.spans) }
        return shown
    }

    /// Hide Tashkeel alone, with the spans moved onto the stripped text.
    private static func stripped(_ text: String, spans: [NSRange]) -> (text: String, spans: [NSRange]) {
        guard hidden else { return (text, spans) }
        let stripped = text.removingArabicDiacriticsAndSigns
        let fullLength = text.utf16.count
        // Nothing removed (hamzat al-wasl becoming a plain alif is one unit for one): the spans stand.
        guard !spans.isEmpty, stripped.utf16.count != fullLength else { return (stripped, spans) }
        // Where each unit of the full text lands in the stripped one. The strip only deletes marks and
        // swaps ٱ for ا, and no deleted mark is left in the stripped text, so walking the two side by
        // side pairs every kept character with itself.
        var landing = [Int]()
        landing.reserveCapacity(fullLength + 1)
        var kept = stripped.unicodeScalars.makeIterator()
        var next = kept.next()
        var position = 0
        for scalar in text.unicodeScalars {
            for _ in 0..<scalar.utf16.count { landing.append(position) }
            if let candidate = next, candidate == scalar || (scalar.value == 0x0671 && candidate.value == 0x0627) {
                position += candidate.utf16.count
                next = kept.next()
            }
        }
        landing.append(position)
        return (stripped, spans.compactMap { span in
            guard span.location >= 0, NSMaxRange(span) <= fullLength else { return nil }
            let start = landing[span.location], end = landing[NSMaxRange(span)]
            return end > start ? NSRange(location: start, length: end - start) : nil
        })
    }

    /// Beginner Mode's spacing (`String.beginnerSpaced`, one space between letters), with the spans
    /// moved onto the spaced text: each covers the letters it covered, never the gap after the last.
    private static func spaced(_ text: String, spans: [NSRange]) -> (text: String, spans: [NSRange]) {
        let out = text.beginnerSpaced
        guard !spans.isEmpty else { return (out, []) }
        let length = text.utf16.count
        // Where the letter holding each unit of the text starts and ends in the spaced one.
        var starts = [Int](repeating: 0, count: length)
        var ends = [Int](repeating: 0, count: length)
        var input = 0, output = 0
        for (index, character) in text.enumerated() {
            if index > 0 { output += 1 }
            let width = String(character).utf16.count
            let piece = character == String.beginnerMaddSeat ? String.beginnerMaddWrittenOut : String(character)
            let pieceWidth = piece.utf16.count
            for unit in input..<min(input + width, length) {
                starts[unit] = output
                ends[unit] = output + pieceWidth
            }
            input += width
            output += pieceWidth
        }
        return (out, spans.compactMap { span in
            guard span.length > 0, span.location >= 0, NSMaxRange(span) <= length else { return nil }
            let start = starts[span.location], end = ends[NSMaxRange(span) - 1]
            return end > start ? NSRange(location: start, length: end - start) : nil
        })
    }
}

/// The full Arabic of a hadith in the reading surfaces: one `HighlightedSnippet` per chunk (see
/// `HadithArabicChunks`), all in the chosen face, stacked with the paragraph spacing of a single text.
struct HadithArabicText: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The slices above are the ones this body draws from (the `HadithRow` rule, 2026-11-29): a parent
    /// that happens to observe them is not something a row can count on. They publish for their own
    /// few keys, so the chunks of a long narration are not re-laid out for a last-read write or a
    /// prayer tick, which is what observing all of `Settings` cost before Phase 10.4.
    private var settings: Settings { .shared }
    /// Snapshotted too, for the parents that DO re-render: SwiftUI skips this body when every field
    /// it holds compares equal, and an accent, face or Allah-highlight change leaves `text`, `term`
    /// and `font` as they were. The signature makes that change a field change.
    var renderSettingsSignature: String = Settings.shared.hadithRenderSettingsSignature

    let text: String
    let term: String
    let font: Font
    let lineSpacing: CGFloat
    var color: Color = .primary
    var guaranteeMatch: Bool = false
    var extraHighlightRanges: [NSRange] = []

    var body: some View {
        let searched = !term.isEmpty || !extraHighlightRanges.isEmpty
        let shown = HadithTashkeel.shown(text, spans: extraHighlightRanges, dots: !searched, spacing: !searched)
        let chunks = HadithArabicChunks.split(shown.text)
        let custom = settings.hadithArabicWantsCustomFace
        VStack(alignment: .trailing, spacing: lineSpacing) {
            ForEach(chunks) { chunk in
                HighlightedSnippet(
                    source: chunk.text,
                    term: term,
                    font: font,
                    accent: settings.accentColor.color,
                    fg: color,
                    highlightAllahNames: settings.highlightAllahNamesHadith,
                    // Only the first chunk carries the guarantee: forcing a paint on every piece would
                    // mark a run the term is not in.
                    guaranteeMatch: guaranteeMatch && chunk.index == 0 && chunks.count == 1,
                    extraHighlightRanges: HadithArabicChunks.ranges(shown.spans, in: chunk)
                )
                .arabicFontDesign(custom: custom)
                .multilineTextAlignment(.trailing)
                .lineSpacing(lineSpacing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        // `.trailing` is the RIGHT edge only left to right: the Arabic hugs the right edge in the Arabic
        // interface too.
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// Hadith Arabic in the Islam face, trailing - with commas falling back to the system face (the
/// classical faces draw "\u{060C}" as an ornament circle). Every preview row renders through this so
/// bookmarks, Hadith of the Day, Last Read, and the summary tiles all match the reader.
///
/// Clamped with the space RESERVED (two lines by default; callers pass four when this is the card's
/// only language): a short hadith and a long one produce the same card height, so a bookmark grid and
/// a stack of daily rows line up instead of stair-stepping. The English half of each card reserves
/// its lines the same way (`reservedLineLimit`).
struct HadithArabicPreview: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// Reads through the slices observed above: see `HadithArabicText`.
    private var settings: Settings { .shared }
    /// Snapshotted too: the parent re-rendering is not enough on its own, because SwiftUI skips this
    /// body when every field it holds compares equal, and an accent, face or Allah-highlight change
    /// leaves `text`, `term` and `font` as they were. The signature makes that change a field change.
    var renderSettingsSignature: String = Settings.shared.hadithRenderSettingsSignature

    let text: String
    var size: CGFloat = 15
    var lineLimit: Int = 2
    /// False where the preview stands alone and should be as tall as its text (the Hadith of the
    /// Day under its summary line): there is no neighbouring card to line up with.
    var reservesSpace: Bool = true
    /// True where `size` is already the size to draw at (it follows the text size and is capped,
    /// `SummaryMetrics.arabicSize`): the face is then set at exactly that, where a custom face
    /// otherwise scales with the text size once more.
    var fixedSize: Bool = false

    private var font: Font {
        if fixedSize {
            return settings.useFontArabic && settings.hadithArabicWantsCustomFace
                ? .custom(settings.nonQuranArabicFontName, fixedSize: size)
                : .system(size: size)
        }
        return settings.useFontArabic
            ? (settings.hadithArabicWantsCustomFace ? Font.arabic(settings.nonQuranArabicFontName, size: size) : .system(size: size))
            : .footnote
    }

    var body: some View {
        HighlightedSnippet(
            // A clamped card shows two lines, so a giant narration's opening is all it needs, and the
            // opening is short enough for the chosen face to shape (see `HadithArabicChunks`).
            source: HadithTashkeel.preview(text),
            term: "",
            font: font,
            accent: settings.accentColor.color,
            fg: .primary,
            // The clamp must ride INSIDE the snippet: it applies `.lineLimit` to its own Text, and the
            // innermost value wins - an outer `.reservedLineLimit` here was silently ignored.
            lineLimit: lineLimit,
            reservesSpace: reservesSpace,
            // As in the reader (2026-12-26).
            highlightAllahNames: settings.highlightAllahNamesHadith
        )
        .arabicFontDesign(custom: settings.hadithArabicWantsCustomFace)
        .multilineTextAlignment(.trailing)
        .frame(maxWidth: .infinity, alignment: .trailing)
        // `.trailing` is the RIGHT edge only left to right: the Arabic hugs the right edge in the Arabic
        // interface too.
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A summary row's narration (`SummaryRow`): its opening in
/// the hadith reader's Arabic face and in translation, up to two lines of each, at reading size
/// where the summary tile gave it one line of each at caption size. No space reserved: a short
/// hadith makes a short line. (The stored previews are a narration's first 120 and 140 characters,
/// about what two lines hold, so a long hadith ends in an ellipsis and opens on a tap.)
struct HadithSummaryNarration: View {
    /// Read because the Arabic bakes a text style's size into a fixed font.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let arabic: String
    let english: String

    /// One paragraph: a narration's opening often ends its first line on a line break ("...قَالَ
    /// رَسُولُ اللَّهِ ﷺ:" and then the saying), and under a two-line clamp the break spent the
    /// second line on nothing, leaving a blank band between the Arabic and the translation.
    private static func oneParagraph(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    var body: some View {
        let arabic = Self.oneParagraph(arabic)
        let english = Self.oneParagraph(english)
        let lines = SummaryMetrics.detailLines(at: dynamicTypeSize)
        VStack(alignment: .leading, spacing: 6) {
            if !arabic.isEmpty {
                HadithArabicPreview(text: arabic, size: SummaryMetrics.arabicSize(at: dynamicTypeSize),
                                    lineLimit: lines, reservesSpace: false, fixedSize: true)
            }

            if !english.isEmpty {
                Text(english)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(lines)
                    // The narration's English keeps the left edge in the Arabic interface, like the
                    // Quran tab's verse.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
        }
        .padding(.top, arabic.isEmpty && english.isEmpty ? 0 : 8)
    }
}

/// A Hadith item's ▶, the Quran summary's to look at (`SummaryQuranPlayButton`): the narration read aloud, in Arabic
/// while the tab shows it, else in English.
struct SummaryHadithPlayButton: View {
    @ObservedObject private var hadithSettings = HadithSettings.shared

    let item: String
    let slug: String
    let idInBook: Int
    @ObservedObject private var speech = ArabicSpeech.shared
    @ObservedObject private var playback = SummaryPlayback.shared

    private var speaksArabic: Bool { Settings.shared.showHadithArabic && speech.isAvailable }

    var body: some View {
        let isSpeaking = speech.currentText != nil
        let isOn = isSpeaking && playback.item == item
        if speaksArabic || speech.isEnglishAvailable {
            Button {
                Settings.shared.hapticFeedback()
                if isOn {
                    speech.stop()
                } else {
                    playback.item = item
                    speak()
                }
            } label: {
                SummaryPlayGlyph(phase: isOn ? .playing : .idle, pauses: false)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isOn ? Text("Stop") : Text("Play"))
            .accessibilityIdentifier("summaryPlay.\(item)")
            // Done speaking: what speaks next may be anything on any page.
            .onChange(of: isSpeaking) { speaking in
                if !speaking, playback.item == item { playback.item = nil }
            }
        }
    }

    private func speak() {
        guard let book = HadithCatalogBook.bySlug[slug],
              let hadith = HadithStore.shared.book(book)?.hadith(numbered: idInBook) else { return }
        let text = hadith.allText
        let arabic = HadithRow.spokenArabic(text.arabic, book: book, hadith: hadith)
        if speaksArabic, !arabic.isEmpty {
            speech.speak(arabic, rate: 0.42)
        } else {
            speech.speakEnglish([text.narrator, text.text].filter { !$0.isEmpty }.joined(separator: "\n"))
        }
    }
}

/// The Quran search's Load More card, for hadith matches: a menu offering 5/10/20 more and a
/// load-all row beneath it (see `LoadMoreControls`). Shared by the tab root, the book view and the
/// chapter view.
struct HadithLoadMoreControls: View {
    let label: String
    let hasMore: Bool
    @Binding var limit: Int

    var body: some View {
        if hasMore {
            LoadMoreControls(
                label: label,
                // Saturating: after "Load all" (Int.max) the card stays up until the scan lands.
                onLoad: { limit = min(limit, Int.max - $0) + $0 },
                onLoadAll: { limit = Int.max }
            )
        }
    }
}

/// The one-tap "Search All Matches" card at the HEAD of a truncated hadith result list (Abu,
/// 2026-10-31: "why there no a search all button to find all matches"). The Load More card under the
/// list stays; a reader who wants everything should not have to find it. Reads what is on screen
/// against the total where that is known ("Showing 5 of 212"), or the shown count alone when the
/// sweep stopped at its page. The Load More card's shape, so the two read as one family. Shared by
/// the tab root and the book view (a chapter's search already shows every match).
struct HadithSearchAllRow: View {
    @Environment(\.appearance) private var appearance

    let shown: Int
    /// Nil while the total is unknown: a sweep that stops one past its page.
    var total: Int? = nil
    /// True while the all-matches sweep runs: the count gives way to a spinner.
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            // The count drops under the title when both won't fit, instead of the two shrinking
            // each to a size of its own (Abu, 2026-12-10: "it's chopped").
            BesideOrBelow {
                HStack(spacing: 8) {
                    Image(systemName: "text.magnifyingglass")
                    Text("Search All Matches")
                        .font(.subheadline.weight(.semibold))
                }
            } value: {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text(countText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .foregroundStyle(appearance.accent)
        .conditionalGlassEffect(rectangle: true)
        .listRowSeparator(.hidden)
        .accessibilityLabel(Text("Search All Matches"))
        .accessibilityValue(Text(countText))
    }

    private var countText: String {
        if let total {
            return String(localized: "Showing \(shown) of \(total)").localizedDigits
        }
        return String(localized: "Showing the first \(shown)").localizedDigits
    }
}

// MARK: - Bookmark rows (Quran-style one-line previews) + the full list

/// A bookmarked hadith row in the Quran-bookmark format: reference, ONE line of Arabic (trailing), ONE
/// line of English - never the narrator. Opens the hadith through the reference resolver.
/// The bookmarked-hadith menu and every sheet it opens, in one place so the LIST row and the GRID
/// tile offer exactly the same actions (Abu, 2026-09-19: press-and-hold should work on tiles too).
///
/// `Attachment` decides the entrance (`MenuAttachment`): the row's gives it a `contextMenu`; the
/// tile's wraps it in a `GridTileMenu`, whose tap runs `gridTileAction` and whose long press opens
/// the menu, because a `contextMenu` in a grid lifts the whole List row (every tile at once) as its
/// preview.
struct HadithBookmarkMenu<Attachment: MenuAttachment>: ViewModifier {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var userData = HadithUserData.shared

    let bookmark: HadithBookmark
    let book: HadithCatalogBook
    var gridTileAction: (() -> Void)? = nil

    @State private var showNoteSheet = false
    @State private var noteDraft = ""
    @State private var shareHadith: HadithBookData.Hadith? = nil

    /// Removal and note-setting only need the identity fields; the store matches on slug + idInBook.
    private var placeholderHadith: HadithBookData.Hadith {
        HadithBookData.Hadith(
            id: -1, idInBook: bookmark.idInBook, chapterId: bookmark.chapterId ?? -1,
            arabic: "", english: HadithBookData.Hadith.EnglishText(narrator: "", text: "")
        )
    }

    /// The bookmarked hadith's full row from its book pack - opening a book is synchronous and cheap
    /// (mapped, not read), so resolving on menu tap is fine. Nil only if the pack is missing.
    private var fullHadith: HadithBookData.Hadith? {
        HadithStore.shared.book(book)?.hadith(numbered: bookmark.idInBook)
    }

    @ViewBuilder
    private var menuItems: some View {
        // HadithRow's menu grammar exactly - the reference over Bookmark, Copy and Share, then the
        // highlight and note actions - so a bookmarked hadith's menu reads like every hadith's menu.
        MenuRow(bookmark.displayReference) {
            MenuRowToggle(String(localized: "Bookmark"), systemImage: "bookmark.fill", isOn: true) {
                userData.toggleBookmarkOrConfirm(book: book, hadith: placeholderHadith, reference: bookmark.reference)
            }
            MenuRowButton(String(localized: "Copy"), systemImage: "doc.on.doc") {
                if let hadith = fullHadith {
                    HadithShareSheet.copyToPasteboard(book: book, hadiths: [hadith])
                }
            }
            MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up") { shareHadith = fullHadith }
        }

        // Every hadith menu's Highlight, right under the bookmark (`HadithRow.highlightMenu`).
        HighlightMenuRow(
            current: bookmark.highlight,
            settings: settings,
            toggle: { color in
                userData.setHighlight(slug: bookmark.slug, idInBook: bookmark.idInBook,
                                      color: bookmark.highlight == color ? nil : color)
            },
            remove: { userData.setHighlight(slug: bookmark.slug, idInBook: bookmark.idInBook, color: nil) }
        )

        if bookmark.note == nil {
            Button {
                settings.hapticFeedback()
                noteDraft = ""
                showNoteSheet = true
            } label: {
                Label("Add Note", systemImage: "note.text")
            }
        } else {
            NoteMenuRow {
                noteDraft = bookmark.note ?? ""
                showNoteSheet = true
            } remove: {
                userData.removeNoteWithUndo(slug: bookmark.slug, idInBook: bookmark.idInBook)
            }
        }

        if let url = fullHadith?.sunnahComURL(bookSlug: book.slug) {
            Divider()

            OpenOnSunnahComButton(url: url)
        }
    }

    func body(content: Content) -> some View {
        // Through `Attachment`, a type the caller picked, never an `if` here: on a List row a branch
        // made the row one the List builds to count (see `MenuAttachment`, `OneRow`).
        content.modifier(Attachment(items: AnyView(menuItems), tileAction: gridTileAction))
        .sheet(item: $shareHadith) { hadith in
            HadithShareSheet(book: book, hadith: hadith)
                .smallMediumSheetPresentation(startLarge: HadithShareSheet.opensLarge())
        }
        .sheet(isPresented: $showNoteSheet) {
            NoteEditorSheet(
                title: String(localized: "Note for \(bookmark.displayReference)"),
                text: $noteDraft,
                onAttemptSave: { text in
                    if textContainsProfanity(text) {
                        return false
                    }
                    withAnimation(.easeInOut) {
                        userData.setNote(book: book, hadith: placeholderHadith, note: text)
                    }
                    return true
                },
                onCancel: {},
                onSave: {}
            )
            .smallMediumSheetPresentation()
        }
    }
}

extension View {
    /// See `HadithBookmarkMenu`.
    func hadithBookmarkMenu(bookmark: HadithBookmark, book: HadithCatalogBook) -> some View {
        modifier(HadithBookmarkMenu<RowMenuAttachment>(bookmark: bookmark, book: book, gridTileAction: nil))
    }

    #if os(iOS)
    /// The same menu on a grid TILE (`TileMenuAttachment`): a hold opens it, a tap is `gridTileAction`.
    func hadithBookmarkMenu(
        bookmark: HadithBookmark,
        book: HadithCatalogBook,
        gridTileAction: @escaping () -> Void
    ) -> some View {
        modifier(HadithBookmarkMenu<TileMenuAttachment>(bookmark: bookmark, book: book, gridTileAction: gridTileAction))
    }
    #endif
}

struct HadithBookmarkRow: View, Equatable {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Bookmark rows render only user marks - observe the user-data object, not the whole store.
    @ObservedObject private var userData = HadithUserData.shared

    let bookmark: HadithBookmark
    /// See `Settings.hadithRenderSettingsSignature` - compared so appearance changes re-render the row.
    var renderSettingsSignature: String = Settings.shared.hadithRenderSettingsSignature

    /// The trailing swipe's Share: the hadith, resolved from its book when the swipe is pressed.
    @State private var swipeShareHadith: HadithBookData.Hadith? = nil

    /// These rows sit on the tab root, which stays alive under pushed screens - so while the user reads
    /// a book, every last-read save republishes the store and re-ran these long-text bodies for nothing.
    /// Note edits arrive through observed `HadithUserData` (bypasses `==`) AND through `bookmark` itself.
    static func == (l: Self, r: Self) -> Bool {
        l.bookmark == r.bookmark && l.renderSettingsSignature == r.renderSettingsSignature
    }

    /// The menu, its note editor and its share sheet all live in `HadithBookmarkMenu` now, so this row
    /// and `HadithBookmarkGridTile` cannot drift apart. The badge tap and the leading swipe below
    /// still need the identity-only hadith the store matches on (slug + idInBook).
    private var placeholderHadith: HadithBookData.Hadith {
        HadithBookData.Hadith(
            id: -1, idInBook: bookmark.idInBook, chapterId: bookmark.chapterId ?? -1,
            arabic: "", english: HadithBookData.Hadith.EnglishText(narrator: "", text: "")
        )
    }

    /// Value link on iOS 16, legacy destination push on iOS 15 - see the note at the call site.
    @ViewBuilder
    private func bookmarkLink<Label: View>(book: HadithCatalogBook, @ViewBuilder label: () -> Label) -> some View {
        if #available(iOS 16.0, *) {
            NavigationLink(value: HadithView.BookRoute.book(slug: book.slug, autoOpenHadithID: bookmark.idInBook)) {
                label()
            }
        } else {
            NavigationLink {
                LazyDestination {
                    HadithBookView(book: book, autoOpenHadithID: bookmark.idInBook)
                }
            } label: {
                label()
            }
        }
    }

    var body: some View {
        if let book = HadithCatalogBook.bySlug[bookmark.slug] {
            // Books → Chapters → Hadiths: land in the book, which auto-pushes the hadith's chapter
            // scrolled to it - backing out of the hadith always shows the chapter list. By VALUE on
            // iOS 16 (both hadith containers are NavigationStacks whose `routeDestination` wires the
            // chapter push); a legacy destination push would leave the book's auto-open with no
            // path to append to.
            bookmarkLink(book: book) {
                HStack(spacing: 8) {
                    // The same accent-tinted glass number badge the Quran's bookmarked ayah rows lead
                    // with - and, like theirs, the filled bookmark sits in its corner and tapping the
                    // badge removes the bookmark (after the confirmation every removal asks for).
                    ZStack(alignment: .topTrailing) {
                        Text(HadithCatalogBook.displayNumber(bookmark.displayNumber))
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundColor(settings.accentColor.color)
                            .padding(5)
                            .frame(minWidth: 44)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            // A highlighted hadith's badge and mark wear its highlight, as a
                            // highlighted ayah's bookmark row does (`SurahAyahRow.bookmarkTint`).
                            .contentSurface(
                                useColor: 0.3,
                                customTint: bookmark.highlight?.color ?? settings.accentColor.color,
                                interactive: false,
                                inRow: true
                            )
                            .onTapGesture {
                                settings.hapticFeedback()
                                userData.toggleBookmarkOrConfirm(book: book, hadith: placeholderHadith, reference: bookmark.reference)
                            }
                            .accessibilityLabel("Remove bookmark")

                        Image(systemName: "bookmark.fill")
                            .font(.caption2)
                            .foregroundStyle(bookmark.highlight?.color ?? settings.accentColor.color)
                            .padding(4)
                            .offset(x: 8, y: -6)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(bookmark.displayReference)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(settings.accentColor.color)
                            // Wraps rather than shrinking (Abu, 2026-12-10: "it's chopped").
                            .lineLimit(2)

                        // The reading rows' exact visibility rules: Arabic and English previews follow
                        // the same toggles the reader uses, so a bookmark looks like its hadith. Each
                        // enabled slot reserves its own TWO lines whether or not this bookmark has
                        // that language - an empty string still reserves them - so a hadith missing
                        // Arabic or English keeps the same row height as one that has both, and the
                        // list never stair-steps. Giving the surviving language four lines instead
                        // does NOT square them: four Arabic lines are taller than two Arabic plus two
                        // English, and four English lines are shorter.
                        if settings.showHadithArabic {
                            HadithArabicPreview(text: bookmark.arabicPreview ?? "", lineLimit: 2)
                        }

                        if settings.showHadithEnglish {
                            // A bookmark saved by an older build carries only the combined preview.
                            let english = bookmark.englishPreview ?? ""
                            Text(!english.isEmpty ? english : (bookmark.arabicPreview == nil ? bookmark.preview : ""))
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .reservedLineLimit(2)
                                // English keeps the left edge in the Arabic interface; a legacy
                                // preview in Arabic follows the interface.
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .leftToRightContent(!english.isEmpty || !bookmark.preview.containsArabicScript)
                        } else if bookmark.arabicPreview == nil {
                            // English hidden and nothing else stored: the legacy combined preview is all
                            // this bookmark has, so it shows anyway rather than leaving a blank row.
                            Text(bookmark.preview)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .reservedLineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .leftToRightContent(!bookmark.preview.containsArabicScript)
                        }

                        // The bookmark's note - the Quran bookmark rows' quiet one-liner.
                        if let note = bookmark.note, !note.isEmpty {
                            HStack(alignment: .top, spacing: 4) {
                                Image(systemName: "note.text")
                                    .font(.caption2)
                                    .foregroundStyle(settings.accentColor.color)

                                Text(note)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .hadithBookmarkMenu(bookmark: bookmark, book: book)
            // The Quran bookmark rows' leading swipe: the bookmark itself (after the confirmation).
            .swipeActions(edge: .leading) {
                Button {
                    settings.hapticFeedback()
                    userData.toggleBookmarkOrConfirm(book: book, hadith: placeholderHadith, reference: bookmark.reference)
                } label: {
                    Label("Unbookmark Hadith", systemImage: "bookmark.fill")
                }
                .tint(settings.accentColor.color)
            }
            // The reading rows' trailing swipe (`HadithRow`), Share then Copy (2026-12-13): the
            // bookmark row had only the leading one. The Quran bookmark rows keep Play there; a
            // hadith has no recitation.
            .swipeActions(edge: .trailing) {
                Button {
                    settings.hapticFeedback()
                    swipeShareHadith = HadithStore.shared.book(book)?.hadith(numbered: bookmark.idInBook)
                } label: {
                    Label("Share Hadith", systemImage: "square.and.arrow.up")
                }
                .tint(settings.accentColor.color)

                Button {
                    settings.hapticFeedback()
                    if let hadith = HadithStore.shared.book(book)?.hadith(numbered: bookmark.idInBook) {
                        HadithShareSheet.copyToPasteboard(book: book, hadiths: [hadith])
                    }
                } label: {
                    Label("Copy Hadith", systemImage: "doc.on.doc")
                }
                .tint(.secondary)
            }
            .sheet(item: $swipeShareHadith) { hadith in
                HadithShareSheet(book: book, hadith: hadith)
                    .smallMediumSheetPresentation(startLarge: HadithShareSheet.opensLarge())
            }
        }
    }
}

/// The grid form of a bookmarked hadith - the Quran's bookmark grid tile shape: reference on top,
/// two-line Arabic, two-line English, on clear glass, with the filled bookmark in the top-right corner
/// where tapping it removes the bookmark (after the confirmation) - the ayah tile's corner exactly.
struct HadithBookmarkGridTile: View, Equatable {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let bookmark: HadithBookmark
    /// iPad/Mac catalog: ring the tile while the detail column reads this bookmark (`HadithReadingRing`,
    /// which observes the selection itself, so only the layout flip has to pass `==`).
    var ringsReading = false
    let onTap: () -> Void
    /// See `Settings.hadithRenderSettingsSignature` - compared so appearance changes re-render the tile.
    var renderSettingsSignature: String = Settings.shared.hadithRenderSettingsSignature

    /// `onTap` is excluded from `==`: the call site only assigns the bookmark into parent state through
    /// a binding, which stays valid however stale the captured closure is.
    static func == (l: Self, r: Self) -> Bool {
        l.bookmark == r.bookmark && l.ringsReading == r.ringsReading
            && l.renderSettingsSignature == r.renderSettingsSignature
    }

    /// Removal only needs the identity fields; the store matches on slug + idInBook.
    private var placeholderHadith: HadithBookData.Hadith {
        HadithBookData.Hadith(
            id: -1, idInBook: bookmark.idInBook, chapterId: bookmark.chapterId ?? -1,
            arabic: "", english: HadithBookData.Hadith.EnglishText(narrator: "", text: "")
        )
    }

    var body: some View {
        // Press-and-hold gets the row's full menu (`HadithBookmarkMenu`); a tap opens the hadith.
        // Falls back to a plain Button only if the bookmark's book is missing from the catalog.
        Group {
            if let book = HadithCatalogBook.bySlug[bookmark.slug] {
                tile.hadithBookmarkMenu(bookmark: bookmark, book: book, gridTileAction: {
                    settings.hapticFeedback()
                    onTap()
                })
            } else {
                Button {
                    settings.hapticFeedback()
                    onTap()
                } label: {
                    tile
                }
                .buttonStyle(.plain)
            }
        }
        // The Quran bookmark tile's corner: the filled bookmark on the RIGHT, and tapping it is how the
        // tile is unbookmarked. OUTSIDE the menu (like `gridFavoriteStar`) so the corner tap never
        // opens the hadith and never fights the long press.
        .overlay(alignment: .topTrailing) {
            // In the highlight's color when it has one, as the Quran bookmark tile's corner is.
            Image(systemName: "bookmark.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(bookmark.highlight?.color ?? settings.accentColor.color)
                // The 30pt target is centered on the glyph and sized BEFORE the corner paddings (the
                // `gridFavoriteStar` fix): a target inflated after them swallowed the tile's right side.
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
                .onTapGesture {
                    settings.hapticFeedback()
                    if let book = HadithCatalogBook.bySlug[bookmark.slug] {
                        HadithUserData.shared.toggleBookmarkOrConfirm(
                            book: book, hadith: placeholderHadith, reference: bookmark.reference
                        )
                    }
                }
                .padding(.top, 1)
                .padding(.trailing, 2)
                .accessibilityLabel("Remove bookmark")
        }
    }

    private var tile: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                // Wraps rather than each tile's reference shrinking to a size of its own (Abu,
                // 2026-12-10: "it's chopped"); the row's tiles stretch to match (the frame below).
                Text(bookmark.displayReference)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(settings.accentColor.color)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    // Leaves the corner clear for the tappable bookmark overlay below.
                    Spacer(minLength: 20)
                }

                // The reader's own visibility toggles apply here exactly as in the bookmark list
                // rows, and each enabled slot reserves its own TWO lines whether or not this bookmark
                // has that language - an empty string still reserves them - so tiles keep their
                // neighbours' height instead of hugging shorter. Four lines for the surviving
                // language does NOT square them: four Arabic lines are taller than two Arabic plus
                // two English, and four English lines are shorter.
                // Old saves carry only `preview`: route it to the slot its SCRIPT belongs in, so an
                // Arabic-only book (Darimi, Ahmad) never lands its Arabic in the English slot with
                // the Arabic slot collapsed above it.
                let legacyIsArabic = bookmark.arabicPreview == nil && bookmark.preview.containsArabicScript
                let arabic = bookmark.arabicPreview ?? (legacyIsArabic ? bookmark.preview : "")
                let english = bookmark.englishPreview
                    ?? ((bookmark.arabicPreview == nil && !legacyIsArabic) ? bookmark.preview : "")

                // A blank slot still reserves its two lines: a single SPACE, never the empty string -
                // an empty Text lays out at zero height whatever `reservesSpace` says, which is exactly
                // how the Arabic-only tiles ended up shorter than their neighbours.
                if settings.showHadithArabic {
                    HadithArabicPreview(text: arabic.isEmpty ? " " : arabic, size: 14, lineLimit: 2)
                }

                if settings.showHadithEnglish {
                    Text(english.isEmpty ? " " : english)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .reservedLineLimit(2)
                        // `english` never holds Arabic (the legacy preview is routed by script above).
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .leftToRightContent()
                }
            }
            // Hug the content - the old fixed 78pt frame left a band of dead space whenever the
            // preview ran short. As tall as the grid row (`EqualColumnsLayout`) when a neighbour's
            // reference takes two lines.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(10)
            .contentSurface(clear: true, rectangle: true, inRow: true)
            .overlay {
                if ringsReading { HadithReadingRing(slug: bookmark.slug, hadithID: bookmark.idInBook) }
            }
            .contentShape(Rectangle())
    }
}

// MARK: - Immersive full-screen reading (hadith / chapter / book)

/// Edge-to-edge distraction-free reading: just the hadith text on the system background, with a quiet
/// dismiss control - the hadith counterpart of the Quran's full-screen reading.
struct HadithImmersiveView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.dismiss) private var dismiss

    let title: String
    let book: HadithCatalogBook
    let hadiths: [HadithBookData.Hadith]

    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    ForEach(hadiths) { hadith in
                        HadithRow(book: book, hadith: hadith)
                            .equatable()
                            .textSelection(.enabled)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        settings.hapticFeedback()
                        dismiss()
                    } label: {
                        Image(systemName: "arrow.down.right.and.arrow.up.left")
                    }
                    .accessibilityLabel("Exit full screen")
                    .tint(settings.accentColor.color)
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Focus overlay items (the Quran's "Full Screen", for hadith books and chapters)

extension FocusItem {
    static func hadithBook(_ book: HadithCatalogBook) -> FocusItem {
        // The Arabic interface: the Arabic title is the hero, so the caption under it names the
        // compiler and the date instead of repeating the title in English.
        if AppLanguage.isArabicScript {
            return FocusItem(
                id: "hadith-book-\(book.slug)",
                arabic: HadithTashkeel.name(book.arabicTitle),
                title: book.displayAuthor,
                subtitle: book.eraDisplay,
                shareLabel: String(localized: "Share Book"),
                shareText: "\(book.displayTitle)\n\(book.displayAuthor)\n\(book.eraDisplay)"
            )
            .copying(HadithTashkeel.sentName(book.arabicTitle))
            .linked(to: .hadithBook(slug: book.slug), title: book.displayTitle)
        }
        return FocusItem(
            id: "hadith-book-\(book.slug)",
            arabic: HadithTashkeel.name(book.arabicTitle),
            title: "\(book.number). \(book.markedTitle)",
            subtitle: "\(book.markedAuthor) (\(book.eraDisplay))",
            shareLabel: String(localized: "Share Book"),
            shareText: """
            \(book.markedTitle) (\(HadithTashkeel.sentName(book.arabicTitle)))
            \(book.markedAuthor) (\(book.eraDisplay))
            """
        )
        .copying(HadithTashkeel.sentName(book.arabicTitle))
        .linked(to: .hadithBook(slug: book.slug), title: book.displayTitle)
    }

    static func hadithChapter(book: HadithCatalogBook, chapter: HadithBookData.Chapter, ordinal: Int, rangeText: String?) -> FocusItem {
        // The Arabic interface: the Arabic name is the hero, so the caption under it gives the
        // chapter's number and the book's Arabic title instead of the English names.
        if AppLanguage.isArabicScript {
            let number = ordinal == 0 ? String(localized: "Introduction") : String(localized: "Chapter \(ordinal)")
            let name = chapter.displayTitle(in: book)
            return FocusItem(
                id: "hadith-chapter-\(book.slug)-\(chapter.id)",
                arabic: HadithTashkeel.name(chapter.arabic.isEmpty ? book.arabicTitle : chapter.arabic),
                title: number,
                subtitle: chapter.arabic.isEmpty && !chapter.english.isEmpty ? chapter.english : book.displayTitle,
                footnote: rangeText,
                shareLabel: String(localized: "Share Chapter"),
                shareText: "\(book.displayTitle)\n\(name)\(rangeText.map { "\n\($0)" } ?? "")"
            )
            .copying(HadithTashkeel.sentName(chapter.arabic.isEmpty ? book.arabicTitle : chapter.arabic))
            .linked(to: .hadithChapter(slug: book.slug, chapter: chapter.id), title: "\(book.displayTitle) \u{00B7} \(name)")
        }
        return FocusItem(
            id: "hadith-chapter-\(book.slug)-\(chapter.id)",
            arabic: HadithTashkeel.name(chapter.arabic.isEmpty ? book.arabicTitle : chapter.arabic),
            // With no English name the Arabic one above is the whole of it: the caption gives the number.
            title: chapter.titleIsArabic ? String(localized: "Chapter \(ordinal)")
                : (ordinal == 0 ? "" : "\(ordinal). ") + chapter.displayTitle(in: book),
            subtitle: book.markedTitle,
            footnote: rangeText,
            shareLabel: String(localized: "Share Chapter"),
            shareText: """
            \(book.markedTitle) - \(chapter.titleIsArabic ? HadithTashkeel.sentName(chapter.arabic) : chapter.english)\(chapter.arabic.isEmpty || chapter.titleIsArabic ? "" : " (\(HadithTashkeel.sentName(chapter.arabic)))")\(rangeText.map { "\n\($0)" } ?? "")
            """
        )
        .copying(HadithTashkeel.sentName(chapter.arabic.isEmpty ? book.arabicTitle : chapter.arabic))
        .linked(to: .hadithChapter(slug: book.slug, chapter: chapter.id), title: "\(book.displayTitle) \u{00B7} \(chapter.displayTitle(in: book))")
    }
}

/// A listed narration's tap (`HadithRow.onOpen`): it opens in its chapter. Only where there is one: a
/// tap gesture on every row would take the chapter reader's own row taps (marking, selecting).
private struct HadithRowOpenTap: ViewModifier {
    let open: (() -> Void)?

    func body(content: Content) -> some View {
        if let open {
            content
                .contentShape(Rectangle())
                .onTapGesture {
                    Settings.shared.hapticFeedback()
                    open()
                }
                .accessibilityAction(named: Text("Open Hadith")) { open() }
        } else {
            content
        }
    }
}

/// A hadith being read aloud wears the wash a reciting ayah wears (`AyahRow.wash`), over its whole
/// cell (Abu, 2026-12-13: "consistency between Quran and Hadith"); select mode shows only the
/// selection, as there. Applied by the host, outside the row's `.equatable()`, where a cell
/// background reaches the List. `fallback` is the wash the row wears otherwise.
///
/// `showsHighlight`: the chapter reader's rows also wear the hadith's highlight under all of that,
/// as the surah reader's ayah rows do (`AyahRow.wash`); listed rows, like listed ayahs, don't.
struct HadithReadAloudWash: ViewModifier {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var speech = ArabicSpeech.shared
    @ObservedObject private var userData = HadithUserData.shared
    @Environment(\.colorScheme) private var colorScheme
    private let book: HadithCatalogBook
    private let hadith: HadithBookData.Hadith
    private let isSelecting: Bool
    private let fallback: Color?
    private let showsHighlight: Bool
    /// The row is a card of its own (`rowWash`'s `cardRadius`): the chapter reader's card rows.
    private let cardRadius: CGFloat?

    init(book: HadithCatalogBook, hadith: HadithBookData.Hadith, isSelecting: Bool = false, fallback: Color? = nil,
         showsHighlight: Bool = false, cardRadius: CGFloat? = nil) {
        self.book = book
        self.hadith = hadith
        self.isSelecting = isSelecting
        self.fallback = fallback
        self.showsHighlight = showsHighlight
        self.cardRadius = cardRadius
    }

    func body(content: Content) -> some View {
        let settings = Settings.shared
        let reading = !isSelecting && HadithRow.isBeingRead(speech.currentText, book: book, hadith: hadith)
        let highlight = showsHighlight ? userData.highlight(slug: book.slug, idInBook: hadith.idInBook) : nil
        content.rowWash(reading
            ? ReaderRowTint.accent(settings.accentColor.color, defaultView: settings.defaultView)
            : (fallback ?? highlight?.tint(colorScheme)), cardRadius: cardRadius)
    }
}

// Share Hadith (`HadithShareSheet`, its words and its card) is in ShareHadith.swift.

/// "Select Text" for a hadith - the ayah rows' `SelectAyahTextSheet`, for a narration (2026-09-21).
///
/// The reading row already has "Copy Hadith", but that copies the whole thing in the share sheet's
/// format. Selecting inside a row in the chapter list is fussy at best, because the row competes
/// for the same drag with the list's scroll. Lifting the text into a sheet of its own gives the
/// selection somewhere to live, and each block also gets a one-tap copy for when the whole block
/// is what you wanted.
struct SelectHadithTextSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let book: HadithCatalogBook
    let hadith: HadithBookData.Hadith

    @State private var copiedLabel: String?
    // The sheet's own face and Hide Tashkeel, the ayah sheet's options (2026-12-13): seeded from what
    // the reader shows, and scoped to the text being selected here, never the reader's.
    @State private var face: Settings.IslamArabicFace = Settings.shared.hadithArabicWantsCustomFace
        ? Settings.shared.islamArabicFace : .basic
    @State private var hideTashkeel = Settings.shared.hideHadithTashkeel

    private var reference: String { book.displayReference(hadith.displayNumber) }

    private var arabicFont: UIFont {
        let size = CGFloat(settings.hadithArabicFontSize)
        if face != .basic, let custom = UIFont(name: face.fontName, size: size) {
            return custom
        }
        return .roundedSystemFont(ofSize: size)
    }

    /// What shapes the Arabic block, as the toolbar options menu: the face and the tashkeel switch.
    private var optionsMenu: some View {
        Menu {
            ArabicFaceMenuRows(
                uthmani: String(localized: "Uthmani"), indopak: String(localized: "IndoPak"),
                hijazi: String(localized: "Hijazi"), kufi: String(localized: "Kufi"),
                selection: face
            ) { face = $0 }
            // `.automatic`, not the app's padded switch: inside a menu that style draws double-height
            // rows with stray checkmarks (see the memory note on menu toggles).
            Toggle(isOn: $hideTashkeel) {
                Label("Hide Tashkeel and Signs", systemImage: "textformat")
                Text("Select the bare lettering")
            }
            .toggleStyle(.automatic)
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .fixedMenuOrder()
        .tint(settings.accentColor.color)
        .accessibilityLabel("Text options")
    }

    private var englishFont: UIFont { .roundedSystemFont(ofSize: CGFloat(settings.hadithEnglishFontSize)) }

    var body: some View {
        let text = hadith.allText
        SheetNavigationContainer {
            List {
                Group {
                    if !text.arabic.isEmpty {
                        selectableBlock(title: String(localized: "ARABIC"),
                                        text: hideTashkeel ? text.arabic.removingArabicDiacriticsAndSigns : text.arabic,
                                        font: arabicFont, isArabic: true)
                    }

                    if !text.narrator.isEmpty {
                        selectableBlock(title: String(localized: "NARRATOR"), text: text.narrator, font: englishFont, isArabic: false)
                    }

                    if !text.text.isEmpty {
                        selectableBlock(title: String(localized: "ENGLISH"), text: text.text, font: englishFont, isArabic: false)
                    }

                    Section {
                        Text("Press and drag over any part of the text above to select it, then copy. The button on each block copies that whole block.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .navigationTitle(reference)
            .sheetSubtitle(String(localized: "Select Text"), under: reference)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    // The options only shape the Arabic: nothing to offer without it.
                    if !text.arabic.isEmpty { optionsMenu }
                }
            }
            .sheetDismissToolbar()
        }
    }

    @ViewBuilder
    private func selectableBlock(title: String, text: String, font: UIFont, isArabic: Bool) -> some View {
        Section {
            // A real (read-only) UITextView, not `Text(...).textSelection(.enabled)` - see the note
            // on `SelectableTextView` in Helpers/SelectableText.swift for why the modifier can't do
            // this job inside a List.
            SelectableTextView(text: text, font: font, isArabic: isArabic, lineSpacing: isArabic ? 8 : 2)
                // The narrator line and the English read left to right in the Arabic interface.
                .leftToRightContent(!isArabic)
                .padding(.vertical, 4)
        } header: {
            HStack {
                Text(title)

                Spacer()

                Button {
                    settings.hapticFeedback()
                    UIPasteboard.general.string = text.sentText
                    withAnimation(.easeInOut) { copiedLabel = title }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        withAnimation(.easeInOut) {
                            if copiedLabel == title { copiedLabel = nil }
                        }
                    }
                } label: {
                    Label(
                        copiedLabel == title ? "Copied" : "Copy",
                        systemImage: copiedLabel == title ? "checkmark" : "doc.on.doc"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
                }
                .buttonStyle(.plain)
                .textCase(nil)
            }
        }
    }
}

/// A citation pill's words: the hadith's number, then its book ("10  Sahih al-Bukhari"). A row of Sahih
/// Muslim's Introduction carries the Introduction's own numbering (1-92, which Book 1's numbers repeat
/// from 8 on), so outside its chapter it is qualified as sunnah.com cites it, "Introduction 3  Sahih
/// Muslim". In the chapter reader the chapter's header above says Introduction already, and the pill
/// says only "3  Sahih Muslim" (Abu, 2026-11-30: "Why does it even say the chapter ... it's at the top").
struct HadithCitationText: View {
    let hadith: HadithBookData.Hadith
    let book: HadithCatalogBook
    let numberFont: Font
    let titleFont: Font
    /// false where the chapter's header names the Introduction above the row.
    var qualifiesIntroduction: Bool = true
    // The book is named even under a section header that names it (2026-12-06, reversing 12-01's
    // number-alone pill in lists grouped by book): a header scrolls away, a row's pill does not.

    var body: some View {
        let number = !qualifiesIntroduction && hadith.isIntroduction ? hadith.citation ?? hadith.displayNumber : hadith.displayNumber
        Text(HadithCatalogBook.displayNumber(number)).font(numberFont)
        Text(book.displayTitle).font(titleFont)
    }
}
#endif
