import SwiftUI

/// The Pillars & Beliefs index. Its rows come from `IslamArticleCatalog` (the one list of articles the
/// search also reads), grouped into the sections the screen has always shown. Searching swaps the
/// index for two kinds of match: ARTICLES (row titles) and IN THE ARTICLES (a section of prose,
/// labelled with the article and the heading it sits under, which opens scrolled to that heading).
struct PillarsView: View {
    /// An article to push on top of the index as it appears: a result on the Islam tab's root. Nil opens
    /// the plain index (a DEBUG build may still take one from `-pillarsArticle`, see `ArticleAutoOpen`).
    var openArticle: IslamArticleOpenRequest?

    init(openArticle: IslamArticleOpenRequest? = nil) {
        self.openArticle = openArticle
    }

    /// The folded groups opened with "Show All". See `IslamArticleIndexSections`. (None folds since the
    /// 25 prophets' pages moved to Stories of the Prophets, 2026-11-25; the index keeps the mechanism.)
    @State private var unfoldedGroups: Set<String> = []

    #if os(iOS)
    @State private var searchText = ""
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// The index row a result asked to scroll to ("Scroll To Article"), consumed once the search clears.
    @State private var scrollTarget: String?
    @StateObject private var search = IslamArticleSearchModel()
    /// The filter row over the results (`IslamSearchFilterBar`): Topics, Match, Words, Without, Best Match.
    @State private var searchFilters = IslamSearchFilters.remembered()
    /// The pillar the hero's building opened (a catalog id).
    @State private var heroArticle: String?
    #endif

    var body: some View {
        #if os(iOS)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        ScrollViewReader { proxy in
            List {
                Group {
                    if query.isEmpty {
                        Section {
                            IslamPillarsHero(open: $heroArticle)
                                .articleCardRow()
                        }

                        FaithPicturesSection(pictures: .pillars)

                        IslamArticleIndexSections(groups: IslamArticleCatalog.pillarsGroups, unfolded: $unfoldedGroups)

                        // The libraries that carry these beliefs on: the case that they are true, the
                        // prophets' own pages, and his daily practice (Design Grammar section 9).
                        AlsoInTheAppSection(doors: [.provingIslam, .home(.stories), .library(.sunnahsOfProphet)])
                    } else {
                        if searchFilters.shows(.askAI) {
                            SearchTermsSection(searchText: $searchText)
                            AskAISearchSection(query: query)
                        }

                        IslamArticleSearchSections(
                            query: query,
                            homes: [.pillars],
                            contentHits: search.contentHits,
                            isSearching: search.isSearching,
                            onScrollTo: { entry in
                                withAnimation { searchText = "" }
                                // A row folded away behind "Show All": open its group so it is there
                                // to scroll to.
                                unfoldedGroups.insert("\(entry.home.rawValue)/\(entry.group)")
                                scrollTarget = entry.listID
                            },
                            filters: searchFilters,
                            reference: search.reference
                        )
                    }
                }
                .themedListRowBackground()
            }
            .englishArticle()
            .applyConditionalListStyle()
            .autoOpenArticle(openArticle, home: .pillars)
            // The hero's columns are Buttons in ONE List row writing this, with one destination on
            // the List (the one-link-per-row rule).
            .pushDestination(isPresented: Binding(
                get: { heroArticle != nil },
                set: { if !$0 { heroArticle = nil } }
            )) {
                if let heroArticle { IslamArticleCatalog.destination(id: heroArticle) }
            }
            .islamSearchFilterChrome($searchFilters, isSearching: !query.isEmpty, homes: [.pillars],
                                     kinds: [.scripture, .articles, .passages, .askAI])
            .islamArticleIndexSearch(.pillars, searchText: $searchText, barsCollapsed: $barsCollapsed,
                                     scrollTarget: scrollTarget, proxy: proxy)
        }
        .islamPageBar(resource: "pillarsAndBasics")
        .navigationTitle("Pillars & Beliefs")
        .onAppear {
            IslamArticleSearchModel.prewarm()
            #if DEBUG
            if let seeded = IslamSearchDebug.launchQuery("-pillarsSearch"), searchText.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { searchText = seeded }
            }
            #endif
        }
        .onChange(of: searchText) { text in
            search.update(query: text, homes: [.pillars], filters: searchFilters)
            if !text.isEmpty { scrollTarget = nil }
        }
        .onChange(of: searchFilters) { filters in
            search.update(query: searchText, homes: [.pillars], filters: filters)
        }
        #else
        List {
            IslamArticleIndexSections(groups: IslamArticleCatalog.pillarsGroups, unfolded: $unfoldedGroups)
                .themedListRowBackground()
        }
        .englishArticle()
        .applyConditionalListStyle()
        .islamPageBar(resource: "pillarsAndBasics")
        .navigationTitle("Pillars & Beliefs")
        #endif
    }
}

/// Pushes one article on top of its index as the index appears: what a result on the Islam tab's root
/// asks for (`IslamArticleOpenRequest`), so the article stacks on Pillars & Beliefs or the How-to Guides
/// and Back returns to the index, the way a hadith opened from the Hadith tab's search stacks on its
/// book and chapter. In DEBUG builds the launch argument `-pillarsArticle <key>` (or `-guidesArticle
/// <key>`, with `-articleSection <HEADING>` alongside) makes the same request: the only headless route
/// into these pages for screenshot checks. Attached to the index List and pushed through the List's own
/// `navigationDestination(isPresented:)` (see `PushDestination`); it used to be an invisible
/// `NavigationLink(isActive:)` row, deprecated on watchOS 9 and the pattern that crashed the Quran tab.
struct ArticleAutoOpen: ViewModifier {
    let home: IslamArticleHome
    let request: IslamArticleOpenRequest?
    @State private var isActive = false
    /// Once: the index's `onAppear` fires again when the reader comes Back from the article.
    @State private var didOpen = false

    private var resolved: IslamArticleOpenRequest? { request ?? Self.launchRequest(for: home) }

    func body(content: Content) -> some View {
        content
            .pushDestination(isPresented: $isActive) {
                if let resolved {
                    // `long` too: a search hit in words only the full article has opened the short one, where
                    // they are not on the page (2026-12-26).
                    IslamArticleCatalog.destination(id: resolved.id, section: resolved.section, long: resolved.long)
                }
            }
            .onAppear {
                guard let resolved, !didOpen else { return }
                didOpen = true
                #if DEBUG
                NSLog("ARTICLEOPEN home=%@ article=%@ section=%@", home.rawValue, resolved.id, resolved.section ?? "")
                #endif
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { isActive = true }
            }
    }

    /// The DEBUG launch arguments' request: nil in Release, and when none was passed.
    static func launchRequest(for home: IslamArticleHome) -> IslamArticleOpenRequest? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        let argument = home.debugArticleArgument
        // By key ("adam"), or by link key where two pages of one home share a key: Stories of the
        // Prophets has Adam's story and his own page ("pillars.adam").
        let rows = IslamArticleCatalog.groups(for: home).flatMap(\.entries)
        guard let idx = arguments.firstIndex(of: argument), arguments.indices.contains(idx + 1),
              let entry = rows.first(where: { $0.debugKey == arguments[idx + 1] })
                ?? rows.first(where: { $0.linkKey == arguments[idx + 1] }) else { return nil }
        var section: String?
        if let sectionIdx = arguments.firstIndex(of: "-articleSection"), arguments.indices.contains(sectionIdx + 1) {
            section = arguments[sectionIdx + 1]
        }
        return IslamArticleOpenRequest(id: entry.id, section: section)
        #else
        return nil
        #endif
    }
}

extension View {
    func autoOpenArticle(_ request: IslamArticleOpenRequest?, home: IslamArticleHome) -> some View {
        modifier(ArticleAutoOpen(home: home, request: request))
    }
}

/// A quoted ayah or hadith in the Pillars, Beliefs and How-to guides: the original Arabic above its
/// English, in the accent colour, as one reusable view with a context menu that copies both, source
/// included (the citation is part of the English itself, e.g. "(Quran 2:43)" or "(Sahih al-Bukhari 631)").
///
/// The Arabic is the app's own text, not retyped: ayat are read from the bundled mushaf and hadith
/// from the bundled collection as the quote renders (`QuranQuote.swift`, `HadithQuote.swift`), so what
/// the reader sees here is what they find when they open the same reference in the Quran or Hadith tabs.
struct ScriptureQuote: View {
    let text: String
    var arabic: String? = nil
    var dimmed: Bool = false
    /// The reference form: a Quran quote whose words come from the Quran the app ships, never from
    /// a copy in the article (see `QuranQuote.swift`). `words` narrows it to the quoted words.
    var reference: QuranQuoteReference? = nil
    var words: ClosedRange<Int>? = nil
    /// The shelf form: a narration whose words come from the bundled collection (see
    /// `HadithQuote.swift`), the Arabic and the English each a token range of the row, or the
    /// literal `arabic` / `text` above when the article's wording is not the shelf's.
    var hadith: HadithQuoteReference? = nil
    var cite: String = ""
    var hadithArabic: ClosedRange<Int>? = nil
    var hadithEnglish: [ClosedRange<Int>] = []

    /// The literal form: the words of the Companions and scholars, and anything else the app's
    /// packs do not carry. Quran quotes use `init(quran:words:)`; hadith use `init(hadith:cite:)`.
    init(text: String, arabic: String? = nil, dimmed: Bool = false) {
        self.text = text
        self.arabic = arabic
        self.dimmed = dimmed
    }

    /// The reference is one surah's ayahs: 2:255, 52:35-36 or 2:43, 110. A reference that does not
    /// parse renders as its citation alone, which the corpus gate (Scripts/verify_islam_corpus.py)
    /// refuses to ship in the first place.
    init(quran reference: String, words: ClosedRange<Int>? = nil) {
        self.text = "(Quran \(reference))"
        self.reference = QuranQuoteReference(reference)
        self.words = words
    }

    /// A narration on the shelf, "bukhari:6306", cited as written ("Sahih al-Bukhari 6306, Sahih
    /// Muslim 2705"). `arabic` is the matn's token range in the row's Arabic and `english` the quoted
    /// sentence's in its translation; a side the shelf does not have in the article's words is
    /// carried literally instead (`arabicText`, or `text` with its quote marks and no citation).
    init(hadith link: String, cite: String, arabic: ClosedRange<Int>? = nil, english: ClosedRange<Int>? = nil,
         text: String? = nil, arabicText: String? = nil) {
        self.init(hadith: link, cite: cite, arabic: arabic, english: english.map { [$0] } ?? [],
                  text: text, arabicText: arabicText)
    }

    /// The same with an English quote that skips part of the narration: one range per piece.
    init(hadith link: String, cite: String, arabic: ClosedRange<Int>? = nil, english: [ClosedRange<Int>],
         text: String? = nil, arabicText: String? = nil) {
        self.text = text ?? ""
        self.arabic = arabicText
        self.dimmed = true
        self.hadith = HadithQuoteReference(link)
        self.cite = cite
        self.hadithArabic = arabic
        self.hadithEnglish = english
    }

    // Two layers: this thin wrapper takes the call site's plain inputs and hands them to an Equatable
    // body behind `.equatable()`, so the 1,400+ quotes across the article pages do not re-evaluate when
    // their article's body runs again with the same words (a section reveal, a deep-link scroll). The
    // accent and the Arabic faces come from `AppearanceEnvironment`, not from observing `Settings`, so
    // a location tick or a countdown never reaches a quote at all.
    var body: some View {
        quote
            // On the watch the quote's card is its List row, not a card inside the native one. Here and
            // not on the card: a row modifier does not reach the List through `.equatable()`.
            #if os(watchOS)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            #endif
    }

    @ViewBuilder
    private var quote: some View {
        if let reference {
            QuranQuoteView(reference: reference, words: words)
        } else if let hadith {
            HadithQuoteView(reference: hadith, cite: cite, arabic: hadithArabic, english: hadithEnglish,
                            literalText: text, literalArabic: arabic)
        } else {
            ScriptureQuoteBody(text: text, arabic: arabic, dimmed: dimmed).equatable()
        }
    }
}

/// A referenced hadith quote: the row's texts come from `HadithQuoteSource`, synchronously when the
/// row is warm (a quote scrolled back into view) and after one off-main read the first time, during
/// which the citation shows alone. A link the shelf cannot resolve keeps showing the citation (and
/// whichever side is literal), which the corpus gate refuses to ship in the first place.
private struct HadithQuoteView: View {
    let reference: HadithQuoteReference
    let cite: String
    let arabic: ClosedRange<Int>?
    let english: [ClosedRange<Int>]
    let literalText: String
    let literalArabic: String?

    @State private var late: HadithQuoteText?

    var body: some View {
        let row = late ?? HadithQuoteSource.cached(reference)
        let englishText: String = english.isEmpty
            ? literalText
            : row.map { QuoteMarks.wrapped(WordRange.words($0.text, english)) } ?? ""
        let arabicText: String? = arabic.map { range in row.map { WordRange.words($0.arabic, range) } } ?? literalArabic
        ScriptureQuoteBody(text: englishText.isEmpty ? "(\(cite))" : "\(englishText) (\(cite))",
                           arabic: arabicText, dimmed: true, opens: .hadith(reference))
            .equatable()
            .task(id: reference) {
                if row == nil { late = await HadithQuoteSource.resolve(reference) }
            }
    }
}

/// A quote card's curly quotation marks around a translation. Saheeh International sets speech in
/// straight quotes, so an ayah that is all speech printed two pairs: ""Peace upon Elias."" (37:130,
/// in Abu's screenshot of the Words of the Quran, 2026-12-08). A text that is one quotation from end
/// to end loses its own marks; speech inside a text takes single quotes, as a quote within a quote is
/// set. Apostrophes are left alone.
enum QuoteMarks {
    private static let opening: Set<Character> = ["\"", "\u{201C}"]
    private static let closing: Set<Character> = ["\"", "\u{201D}"]

    static func wrapped(_ text: String) -> String {
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if body.count > 1, let first = body.first, let last = body.last, opening.contains(first), closing.contains(last) {
            let inner = body.dropFirst().dropLast()
            if !inner.contains(where: { opening.contains($0) || closing.contains($0) }) {
                body = String(inner)
            }
        }
        return "\u{201C}" + nested(body) + "\u{201D}"
    }

    /// Double quotation marks inside the text as single ones: a straight mark opens at the start or
    /// after a space or bracket, and closes anywhere else.
    private static func nested(_ text: String) -> String {
        var out = ""
        var previous: Character?
        for character in text {
            switch character {
            case "\u{201C}": out.append("\u{2018}")
            case "\u{201D}": out.append("\u{2019}")
            case "\"":
                let opens = previous.map { $0.isWhitespace || "([{".contains($0) } ?? true
                out.append(opens ? "\u{2018}" : "\u{2019}")
            default: out.append(character)
            }
            previous = character
        }
        return out
    }
}

/// A referenced Quran quote: resolved from the app's own text as it renders (a dictionary lookup,
/// not an observation of `QuranData`, so a load step never re-evaluates every quote on a page). In
/// the one case the text is not there yet, an article opened in the first moments of a cold launch,
/// the citation shows alone and the words follow once the Quran has loaded.
#if os(iOS) && HAS_QURAN
private enum QuranQuoteTajweed {
    /// The cited ayahs painted from the cache, or nil after asking for the ones that are not in it.
    @MainActor
    static func text(_ reference: QuranQuoteReference, ready: @escaping @MainActor () -> Void) -> AttributedString? {
        var whole = AttributedString()
        var isWhole = true
        for number in reference.ayahs {
            guard let ayah = QuranData.shared.ayah(surah: reference.surah, ayah: number) else { return nil }
            // The same Hafs line `QuranQuoteSource` quotes.
            let raw = ayah.rawArabicText(surahId: reference.surah, qiraahOverride: "")
            let shown = ayah.displayArabicText(surahId: reference.surah, clean: false, qiraahOverride: "")
            if !whole.characters.isEmpty { whole.append(AttributedString(" ")) }
            switch TajweedStore.shared.cachedAttributedText(surah: reference.surah, ayah: number, text: raw, displayText: shown) {
            case .painted(let text): whole.append(text)
            case .nothing: whole.append(AttributedString(shown))
            case nil:
                isWhole = false
                TajweedStore.shared.paintOffMain(surah: reference.surah, ayah: number, text: raw, displayText: shown, completion: ready)
            }
        }
        return isWhole ? whole : nil
    }
}
#endif

private struct QuranQuoteView: View {
    let reference: QuranQuoteReference
    let words: ClosedRange<Int>?

    @State private var late: QuranQuoteText?
    #if os(iOS) && HAS_QURAN
    @ObservedObject private var colors = QuoteTajweedColors.shared
    /// Bumped when a paint this quote was waiting for is ready.
    @State private var paints = 0
    #endif

    /// The Arabic in the reader's tajweed colors, or nil for the plain line (they are off, or the paint has
    /// not run yet: it runs off the main thread and the quote draws again when it is done, as a row of the
    /// reader does).
    private var painted: AttributedString? {
        #if os(iOS) && HAS_QURAN
        guard !colors.signature.isEmpty else { return nil }
        // Read here, or a bump would not draw the quote again.
        _ = paints
        return QuranQuoteTajweed.text(reference) { paints &+= 1 }
        #else
        return nil
        #endif
    }

    var body: some View {
        let resolved = late ?? QuranQuoteSource.resolve(reference)
        if let resolved {
            ScriptureQuoteBody(text: "\(QuoteMarks.wrapped(resolved.english)) (\(reference.citation))",
                               arabic: resolved.arabic, painted: painted, dimmed: false, emphasis: words, opens: .quran(reference))
                .equatable()
        } else {
            ScriptureQuoteBody(text: "(\(reference.citation))", arabic: nil, dimmed: false, opens: .quran(reference))
                .equatable()
                .task {
                    await QuranQuoteSource.waitUntilReady()
                    late = QuranQuoteSource.resolve(reference)
                }
        }
    }
}

private struct ScriptureQuoteBody: View, Equatable {
    @Environment(\.appearance) private var appearance

    /// The English rendering with its citation.
    let text: String
    /// The Arabic original: the ayah, or the hadith's matn (the Prophet's words, or the Companion's
    /// report), without the chain of narrators.
    let arabic: String?
    /// The same words in the reader's tajweed colors, drawn instead of `arabic`: the letters no rule colors
    /// are in full ink, as in the reader, since the accent would read as one more rule.
    var painted: AttributedString? = nil
    /// Hadith and the words of the Companions render slightly softened (0.85 opacity) so ayat keep
    /// the fullest accent, and their Arabic is set in the Islam tab's face rather than the mushaf face.
    let dimmed: Bool
    /// The words the article is about, as a token range of `arabic`: those keep the full accent and
    /// the rest of the ayah steps back. Nil quotes the whole text evenly.
    var emphasis: ClosedRange<Int>? = nil
    /// What the quote opens in its tab (Abu, 2026-11-24: "for each Quran verse or ayah to have an
    /// option to open it and then it opens it in the Quran or Hadith tab"): a referenced quote's own
    /// reference; a literal quote's citation is read for one instead (`ScriptureCitations`).
    var opens: ScriptureQuoteTarget? = nil

    #if os(iOS)
    #if HAS_QURAN
    /// The ayah's own sheets from the quote's menu (Share Ayah, See Tafsir), the reader's.
    @State private var ayahSheet: AyahRowSheetRequest?
    #endif
    #if HAS_HADITH
    /// The narration's own sheets from the quote's menu (Share Hadith, Chain of Narrators).
    @State private var hadithSheet: QuoteHadithSheet?
    #endif
    #endif

    static func == (lhs: ScriptureQuoteBody, rhs: ScriptureQuoteBody) -> Bool {
        lhs.text == rhs.text && lhs.arabic == rhs.arabic && lhs.dimmed == rhs.dimmed && lhs.emphasis == rhs.emphasis
            && lhs.opens == rhs.opens && lhs.painted == rhs.painted
    }

    /// The painted line, its words outside `emphasis` at half strength.
    private func paintedText(_ painted: AttributedString) -> Text {
        #if os(iOS)
        guard let emphasis else { return Text(painted) }
        var line = painted
        var token = 0
        var start: AttributedString.Index?
        func soften(_ range: Range<AttributedString.Index>) {
            for run in painted[range].runs {
                // The painter writes its colors in UIKit's scope.
                let ink = run.swiftUI.foregroundColor ?? run.uiKit.foregroundColor.map { Color(uiColor: $0) } ?? .primary
                line[run.range].uiKit.foregroundColor = nil
                line[run.range].swiftUI.foregroundColor = ink.opacity(0.45)
            }
        }
        for index in painted.characters.indices {
            if painted.characters[index] == " " {
                if let begin = start {
                    if !emphasis.contains(token) { soften(begin..<index) }
                    token += 1
                    start = nil
                }
            } else if start == nil {
                start = index
            }
        }
        if let begin = start, !emphasis.contains(token) { soften(begin..<painted.endIndex) }
        return Text(line)
        #else
        return Text(painted)
        #endif
    }

    /// The Arabic as one `Text`: plain, or with the tokens outside `emphasis` lightened.
    private func arabicText(_ arabic: String) -> Text {
        guard let emphasis else {
            return Text.islamText(appearance.tashkeel(arabic).decomposingAlefMadda, highlightAllah: appearance.highlightAllahIslam)
        }
        let tokens = arabic.split(separator: " ", omittingEmptySubsequences: true)
        var out = Text("")
        for (index, token) in tokens.enumerated() {
            var piece = Text(appearance.tashkeel(String(token)).decomposingAlefMadda)
            if !emphasis.contains(index) { piece = piece.foregroundColor(accent.opacity(0.5)) }
            out = index == 0 ? piece : out + Text(" ") + piece
        }
        return out
    }

    private var accent: Color { appearance.accent.opacity(dimmed ? 0.85 : 1) }

    /// Ayat follow the Quran font picker (they ARE Quran, with its pause marks and Uthmani spelling);
    /// everything else follows the Islam tab's Arabic face, the same one the duas and adhkar use.
    private var arabicFont: Font {
        dimmed
            ? appearance.islamArabicFont(base: WatchMetric.pick(22, watch: 18), relativeTo: .title2)
            : appearance.quranArabicFont(size: WatchMetric.pick(24, watch: 20), relativeTo: .title2)
    }

    private var arabicUsesCustomFace: Bool {
        dimmed ? appearance.islamUsesCustomArabicFace : appearance.quranUsesCustomArabicFace
    }

    private var copyText: String {
        var pieces: [String] = []
        if let arabic, !arabic.isEmpty { pieces.append(arabic) }
        pieces.append(text)
        return pieces.joined(separator: "\n\n")
    }

    /// `text` with its closing citation lifted out: "“...” (Quran 7:180)" reads as the quote and,
    /// under it, "Quran 7:180". A closing parenthetical counts when it carries a number, or when it
    /// stands right after the closing quotation mark, where it can only be the attribution: "“...”
    /// (Ibn Taymiyyah, al-Uboodiyyah)" (Abu, 2026-12-08: "so many quotes without sources", when the
    /// source sat inside the words instead of on the source line). An aside such as "(peace be upon
    /// him)" inside the quotation stays in the sentence. `text` itself is untouched: it is what the
    /// copy menu hands over, citation included.
    private var quoteAndCitation: (quote: String, citation: String?) {
        let whole = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // A sentence's full stop after the citation ("... (Quran 2:255)." on the Miracles pages)
        // goes with it into the footer; anything else keeps its own.
        let trimmed = whole.hasSuffix(").") ? String(whole.dropLast()) : whole
        guard trimmed.hasSuffix(")") else { return (whole, nil) }
        var depth = 0
        var open: String.Index?
        var index = trimmed.endIndex
        while index > trimmed.startIndex {
            index = trimmed.index(before: index)
            let character = trimmed[index]
            if character == ")" { depth += 1 }
            if character == "(" {
                depth -= 1
                if depth == 0 { open = index; break }
            }
        }
        guard let open else { return (whole, nil) }
        let citation = String(trimmed[trimmed.index(after: open)..<trimmed.index(before: trimmed.endIndex)])
        let quote = trimmed[..<open].trimmingCharacters(in: .whitespacesAndNewlines)
        let followsQuotation = quote.last.map { "\u{201D}\"".contains($0) } ?? false
        guard citation.contains(where: \.isNumber) || (followsQuotation && !citation.isEmpty) else { return (whole, nil) }
        return (quote, citation)
    }

    /// The card's ground: the accent falling away corner to corner, a hairline in the same color, a
    /// solid bar down the leading edge (the blockquote's oldest sign), and a large faint glyph in
    /// the far corner that says which kind of text this is, a book for the Quran and a quotation
    /// mark for a narration. Plain shapes on purpose: an article carries dozens of these, and the
    /// watch compiles this file.
    /// `glyph` is off under a surah footer, whose own book disc says it, and whose Arabic name sits
    /// in that corner.
    private func cardBackground(glyph: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return shape
            .fill(
                LinearGradient(colors: [accent.opacity(0.17), accent.opacity(0.05)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .overlay(
                Image(systemName: dimmed ? "quote.closing" : "book.closed.fill")
                    .font(.system(size: WatchMetric.pick(64, watch: 38), weight: .bold))
                    .foregroundColor(accent.opacity(glyph ? 0.07 : 0))
                    .rotationEffect(.degrees(dimmed ? 0 : -12))
                    .offset(x: 10, y: 14),
                alignment: .bottomTrailing
            )
            .overlay(
                Rectangle()
                    .fill(accent.opacity(0.85))
                    .frame(width: 3),
                alignment: .leading
            )
            .clipShape(shape)
            .overlay(shape.strokeBorder(accent.opacity(0.2), lineWidth: 1))
    }

    var body: some View {
        let _ = RenderCounter.hit("ScriptureQuote")
        let parts = quoteAndCitation
        let quote = VStack(alignment: .leading, spacing: WatchMetric.pick(10, watch: 4)) {
            if let arabic, !arabic.isEmpty {
                ((appearance.hidesTashkeel ? nil : painted).map(paintedText) ?? arabicText(arabic))
                    .font(arabicFont)
                    .arabicFontDesign(custom: arabicUsesCustomFace)
                    .lineSpacing(WatchMetric.pick(6, watch: 2))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .foregroundColor(painted == nil ? accent : .primary)
                    // The AyahRow rule: a long Arabic line must WRAP, never clamp to "…". Inside a List
                    // row the text is otherwise free to take a single-line height and truncate.
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The size of the prose around it (Abu, 2026-09-20: "the same size as everything
            // else"). It was `.title3` in the accent, which made every quote shout over its article;
            // the card now does the setting-apart, so the words can read like the rest of the page.
            if !parts.quote.isEmpty {
                Text.islamText(parts.quote, highlightAllah: appearance.highlightAllahIslam)
                    .font(WatchMetric.pick(Font.body, watch: Font.caption2))
                    .foregroundColor(.primary)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let citation = parts.citation {
                citationLine(citation)
            }
        }
        .padding(.vertical, WatchMetric.pick(12, watch: 7))
        .padding(.leading, WatchMetric.pick(15, watch: 11))
        .padding(.trailing, WatchMetric.pick(12, watch: 8))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground(glyph: dimmed || parts.citation.flatMap(QuranSurahNames.cited) == nil))
        .padding(.vertical, WatchMetric.pick(3, watch: 0))
        // An English rendering (scripture stays English) reads left to right on a translated page too,
        // card and all, the Arabic original still on the right; inside an article it already does.
        .leftToRightContent(!parts.quote.isEmpty && !parts.quote.isMostlyArabicScript)
        #if os(iOS)
        // Kept as `Text`s rather than a `SelectableProse`: the context menu below already covers
        // "copy the whole quote, citation included", which is what a quote is normally wanted for,
        // and swapping in a text view per quote would put a UITextView in every article row to
        // duplicate a path that already works.
        quote
            .textSelection(.enabled)
            // The hold and the footer's ⋯ show the same menu, as an ayah or a hadith row's do.
            .contextMenu { quoteMenuItems(citation: parts.citation) }
            #if HAS_QURAN
            .listedAyahSheets($ayahSheet)
            #endif
            #if HAS_HADITH
            .sheet(item: $hadithSheet) { sheet in
                switch sheet.kind {
                case .share:
                    HadithShareSheet(book: sheet.book, hadith: sheet.hadith)
                        .smallMediumSheetPresentation(startLarge: HadithShareSheet.opensLarge())
                case .chain:
                    HadithChainSheet(book: sheet.book, hadith: sheet.hadith)
                }
            }
            #endif
        #else
        quote
        #endif
    }

    /// The citation under the quote. On the phone it is a button when the quote cites something the
    /// app carries: a tap opens the ayah in the Quran tab or the narration in the Hadith tab, where
    /// it can be read in full, played, bookmarked and shared.
    @ViewBuilder
    private func citationLine(_ citation: String) -> some View {
        #if os(watchOS)
        // One line on the watch: the surah's name with the reference. Its meaning and its Arabic name
        // took a third of the card.
        if !dimmed, let cited = QuranSurahNames.cited(citation) {
            plainCitationLine("\(cited.names.transliteration) \(cited.reference.text)")
        } else {
            plainCitationLine(citation)
        }
        #else
        if !dimmed, let cited = QuranSurahNames.cited(citation) {
            surahFooter(cited.reference, cited.names, citation: citation)
        } else {
            plainCitationLine(citation)
        }
        #endif
    }

    /// A Quran quote's citation with its surah named (Abu, 2026-11-24: "I want to hear the surha name
    /// like Quran Maidah 5:3 but make it pretty"): "Quran Al-Ma'idah 5:3" over the surah's meaning,
    /// its Arabic name set large on the far side, under a hairline that sets it apart from the words,
    /// the way the Share Ayah card heads each block with the surah. On the phone the whole line opens
    /// the ayah in the Quran tab.
    @ViewBuilder
    private func surahFooter(_ reference: QuranQuoteReference, _ names: QuranSurahNames, citation: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle()
                .fill(accent.opacity(0.18))
                .frame(height: 1)
            #if os(iOS)
            if let link = openLink(citation: citation) {
                HStack(alignment: .center, spacing: 10) {
                    Button {
                        Settings.shared.hapticFeedback()
                        AppLinkRouter.open(link)
                    } label: {
                        surahRow(reference, names, opens: true)
                            .contentShape(Rectangle())
                    }
                    // Only the footer takes the tap: the rest of the card stays text to select.
                    .buttonStyle(.borderless)
                    .accessibilityHint(link.openTitle)

                    quoteActionsButton(citation: citation)
                }
            } else {
                surahRow(reference, names, opens: false)
            }
            #else
            surahRow(reference, names, opens: false)
            #endif
        }
        .padding(.top, 2)
    }

    /// The footer's one line (see `surahFooter`); `opens` adds the arrow of a line that opens.
    private func surahRow(_ reference: QuranQuoteReference, _ names: QuranSurahNames, opens: Bool) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "book.closed.fill")
                .font(.caption.weight(.semibold))
                .foregroundColor(accent)
                .frame(width: 26, height: 26)
                .background(Circle().fill(accent.opacity(0.14)))

            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    (Text(verbatim: "Quran ").foregroundColor(accent.opacity(0.75))
                        + Text(verbatim: "\(names.transliteration) \(reference.text)").foregroundColor(accent))
                        .font(.caption.weight(.bold))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    if opens {
                        Image(systemName: "arrow.up.forward")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(accent.opacity(0.8))
                    }
                }
                Text(verbatim: names.english)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 8)

            Text(verbatim: appearance.tashkeel(names.arabic))
                .font(appearance.quranArabicFont(size: 22, relativeTo: .title3))
                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                .foregroundColor(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "Quran, \(names.transliteration), \(names.english), \(reference.text)"))
    }

    @ViewBuilder
    private func plainCitationLine(_ citation: String) -> some View {
        let line = HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: dimmed ? "text.book.closed.fill" : "book.closed.fill")
                .font(WatchMetric.pick(Font.caption2, watch: Font.system(size: 10)))
            Text(citation)
                .font(WatchMetric.pick(Font.caption, watch: Font.footnote).weight(.semibold))
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(accent)
        // A Button centers a label's wrapped lines; a two-line citation reads from the leading edge
        // like the quote above it (Abu, 2026-11-30: "when multiple lines it's centered make it leading").
        .multilineTextAlignment(.leading)
        #if os(iOS)
        if let link = openLink(citation: citation) {
            HStack(alignment: .center, spacing: 8) {
                Button {
                    Settings.shared.hapticFeedback()
                    AppLinkRouter.open(link)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        line
                        Image(systemName: "arrow.up.forward")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(accent.opacity(0.8))
                    }
                    .contentShape(Rectangle())
                }
                // Only the line takes the tap: the rest of the card stays text to select.
                .buttonStyle(.borderless)
                .accessibilityHint(link.openTitle)

                Spacer(minLength: 0)

                quoteActionsButton(citation: citation)
            }
        } else {
            line
        }
        #else
        line
        #endif
    }

    #if os(iOS)
    /// The ⋯ at the end of the footer (Abu, 2026-12-08: "i want to click the 3 dots or hold it down and
    /// share ayah"): the rows' own button, opening the same menu the hold does (`quoteMenuItems`).
    private func quoteActionsButton(citation: String) -> some View {
        Menu {
            quoteMenuItems(citation: citation)
        } label: {
            Image(systemName: "ellipsis.circle")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 25, height: 25)
                .foregroundColor(accent)
                // The glass at the pill's 28pt height, as every row's (`HadithRow.actionsControl`).
                .frame(width: 28, height: 28)
                .contentSurface(inRow: true)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(verbatim: AppLanguage.article(dimmed ? "Hadith Actions" : "Āyah Actions")))
    }

    /// What the quote's ⋯ and its hold offer: the ayah's or the narration's own actions under the same
    /// names as in the reader and the Hadith tab, then the quote's copy, its tab and its link.
    @ViewBuilder
    private func quoteMenuItems(citation: String?) -> some View {
        let link = openLink(citation: citation)
        #if HAS_QURAN
        if let ayah = singleQuotedAyah(link: link, citation: citation) {
            // Copy and Share first, then study, then playback: the order of every item's menu (Design Grammar 16).
            MenuRow {
                copyQuoteButton(inRow: true)
                MenuRowButton(String(localized: "Share Ayah"), systemImage: "square.and.arrow.up", columns: 2) {
                    ayahSheet = AyahRowSheetRequest(surah: ayah.surah,
                                                   ayah: ReaderNumbering.ayah(forHafs: ayah.ayah, in: ayah.surah, opening: .secondary(.share)),
                                                   kind: .secondary(.share))
                }
            }

            Button {
                Settings.shared.hapticFeedback()
                ayahSheet = AyahRowSheetRequest(surah: ayah.surah,
                                               ayah: ReaderNumbering.ayah(forHafs: ayah.ayah, in: ayah.surah, opening: .secondary(.tafsir)),
                                               kind: .secondary(.tafsir))
            } label: {
                Label("See Tafsir", systemImage: "text.book.closed")
            }

            Button {
                Settings.shared.hapticFeedback()
                QuranPlayer.shared.playAyah(surahNumber: ayah.surah.id, ayahNumber: ayah.ayah.id)
            } label: {
                Label("Play This Ayah", systemImage: "play.circle")
            }
        }
        #endif
        #if HAS_HADITH
        if let link, case .hadith = link {
            MenuRow {
                copyQuoteButton(inRow: true)
                MenuRowButton(String(localized: "Share Hadith"), systemImage: "square.and.arrow.up", columns: 2) {
                    presentHadith(.share, link: link)
                }
            }

            Button {
                Settings.shared.hapticFeedback()
                presentHadith(.chain, link: link)
            } label: {
                Label("Chain of Narrators", systemImage: "point.3.connected.trianglepath.dotted")
            }
        }
        #endif

        if !copiesInRow(link: link, citation: citation) { copyQuoteButton(inRow: false) }

        if let link {
            Button {
                Settings.shared.hapticFeedback()
                AppLinkRouter.open(link)
            } label: {
                Label(link.openTitle, systemImage: link.openSystemImage)
            }

            Button {
                AppLinkShare.share(link, title: citation ?? link.citationTitle)
            } label: {
                Label("Share Link", systemImage: "link")
            }
        }
    }

    @ViewBuilder
    private func copyQuoteButton(inRow: Bool) -> some View {
        if inRow {
            MenuRowButton(String(localized: "Copy Quote"), systemImage: "doc.on.doc", columns: 2) { AppClipboard.copy(copyText) }
        } else {
            Button {
                Settings.shared.hapticFeedback()
                AppClipboard.copy(copyText)
            } label: {
                Label("Copy Quote", systemImage: "doc.on.doc")
            }
        }
    }

    /// An ayah's and a hadith's menu lead with Copy beside Share; any other quote has the one line.
    private func copiesInRow(link: AppLink?, citation: String?) -> Bool {
        #if HAS_QURAN
        if singleQuotedAyah(link: link, citation: citation) != nil { return true }
        #endif
        #if HAS_HADITH
        if let link, case .hadith = link { return true }
        #endif
        return false
    }

    #if HAS_QURAN
    /// The one ayah the quote is, for the ayah's own actions. Nil for a quote of several ayahs
    /// ("52:35-36", "2:43, 110"): Share Ayah and the tafsir would answer for the first one alone.
    private func singleQuotedAyah(link: AppLink?, citation: String?) -> (surah: Surah, ayah: Ayah)? {
        guard let link, case .ayah(let surahID, let ayahID) = link else { return nil }
        switch opens {
        case .quran(let reference):
            guard reference.runs.count == 1, reference.runs[0].count == 1 else { return nil }
        case .hadith:
            return nil
        case nil:
            // A literal quote: its citation names one ayah, with no range after it.
            let cited = citation ?? text
            let hits = ScriptureCitations.hits(in: cited)
            guard hits.count == 1 else { return nil }
            let words = (cited as NSString).substring(with: hits[0].range)
            guard !words.contains("-"), !words.contains("\u{2013}") else { return nil }
        }
        guard let surah = QuranData.shared.surah(surahID),
              let ayah = QuranData.shared.ayah(surah: surahID, ayah: ayahID) else { return nil }
        return (surah, ayah)
    }
    #endif

    #if HAS_HADITH
    /// Resolves the cited narration on the tap (its book may need opening) and presents its sheet;
    /// a narration the shelf cannot find opens in the Hadith tab instead.
    private func presentHadith(_ kind: QuoteHadithSheet.Kind, link: AppLink) {
        guard case .hadith(let slug, let reference) = link,
              let book = HadithCatalogBook.bySlug[slug],
              let data = HadithStore.shared.book(book),
              let hadith = AppLink.resolve(reference: reference, in: data) else {
            AppLinkRouter.open(link)
            return
        }
        hadithSheet = QuoteHadithSheet(kind: kind, book: book, hadith: hadith)
    }
    #endif

    /// The link the quote opens: its reference, or the first ayah or hadith its citation names. None
    /// in an app without that tab (`AppLink.opensInThisApp`): the citation is then words, as before.
    private func openLink(citation: String?) -> AppLink? {
        guard let link = citedLink(citation: citation), link.opensInThisApp else { return nil }
        return link
    }

    private func citedLink(citation: String?) -> AppLink? {
        switch opens {
        case .quran(let reference):
            return AppLink(key: "quran", value: "\(reference.surah):\(reference.runs.first?.lowerBound ?? 1)")
        case .hadith(let reference):
            let cited = reference.numbered.map { "id-\($0)" } ?? reference.citation.lowercased()
            return AppLink(key: "hadith", value: "\(reference.slug):\(cited)")
        case nil:
            return ScriptureCitations.firstLink(in: citation ?? text)
        }
    }
    #endif
}

/// What a quote card opens (see `ScriptureQuoteBody.opens`).
enum ScriptureQuoteTarget: Equatable {
    case quran(QuranQuoteReference)
    case hadith(HadithQuoteReference)
}

#if os(iOS) && HAS_HADITH
/// A narration's sheet from a quote card's menu (`ScriptureQuoteBody.quoteMenuItems`).
struct QuoteHadithSheet: Identifiable {
    enum Kind: String { case share, chain }
    let kind: Kind
    let book: HadithCatalogBook
    let hadith: HadithBookData.Hadith
    var id: String { "\(kind.rawValue)-\(book.slug)-\(hadith.idInBook)" }
}
#endif

/// The words and the symbol of "open this in its tab", one pair wherever an ayah or a hadith is
/// shown outside its own reader (Abu, 2026-11-24: "add consistency for what opening an ayah or
/// Hadith looks like in all tabs"): a reminder, the Daily hub, a tajweed lesson's example, the
/// Tajweed Test, the Qiraat Explorer, a hadith study sheet, a quote's menu, an Ask AI source. The
/// words name the tab it lands on and the symbol is that tab's own (MainTabView's), so the button
/// says where it goes before it is tapped. `OpenInTabButton` (AppLink.swift) draws it as a button.
enum OpenInTab {
    static var quranTitle: String { String(localized: "Open in Quran") }
    static var hadithTitle: String { String(localized: "Open in Hadith") }
    static let quranSymbol = "character.book.closed.ar"
    static let hadithSymbol = "books.vertical"
}

#if os(iOS)
/// The Pillars & Beliefs index's opening card (Abu, 2026-09-29: "pretty designs ... for pillars"): the
/// hadith of the five, drawn the way it is worded, as a building. The roof is Islam, the five pillars
/// hold it up, and it stands on the six of iman. Every column and every foundation stone opens its
/// article. They are Buttons writing one binding, because the whole card is ONE List row and two
/// NavigationLinks in one row both fire on any tap.
struct IslamPillarsHero: View {
    @Environment(\.appearance) private var appearance
    @Binding var open: String?

    private struct Pillar: Identifiable {
        let id: String
        let name: String
        let arabic: String
        let systemImage: String
    }

    private static let five: [Pillar] = [
        Pillar(id: "ShahadahView", name: "Shahādah", arabic: "الشَّهَادَة", systemImage: "quote.bubble"),
        Pillar(id: "SalahView", name: "Ṣalāh", arabic: "الصَّلَاة", systemImage: "sun.max"),
        Pillar(id: "ZakahView", name: "Zakāh", arabic: "الزَّكَاة", systemImage: "heart.circle"),
        Pillar(id: "SawmView", name: "Ṣawm", arabic: "الصَّوم", systemImage: "moon.stars"),
        Pillar(id: "HajjView", name: "Ḥajj", arabic: "الحَجّ", systemImage: "house"),
    ]

    private static let six: [Pillar] = [
        Pillar(id: "GodView", name: "Allah", arabic: "", systemImage: "circle.hexagongrid"),
        Pillar(id: "AngelsView", name: "Angels", arabic: "", systemImage: "wind"),
        Pillar(id: "BooksView", name: "Books", arabic: "", systemImage: "book.closed"),
        Pillar(id: "ProphetsView", name: "Prophets", arabic: "", systemImage: "person.2"),
        Pillar(id: "DayView", name: "Last Day", arabic: "", systemImage: "hourglass"),
        Pillar(id: "QadarView", name: "Qadar", arabic: "", systemImage: "scalemass"),
    ]

    /// The resource's card (`ResourceHero`), with the building as its picture: the five columns and
    /// the six beliefs under them each open their article.
    var body: some View {
        // The words are `IslamIndexHero`'s, which the Islam tab's search also reads.
        let hero = IslamIndexHero.pillars
        return ResourceHero(
            eyebrow: hero.eyebrow,
            systemImage: "moon.stars.fill",
            headline: hero.headline,
            source: hero.source,
            message: hero.message
        ) {
            building
        }.folding(.message)
    }

    /// Half its old height since 2026-12-05 (Abu: "Top artistic views need to be prettier and way smaller
    /// and not worthless"): a lower roof, columns of a sign and a name (their Arabic is on each pillar's
    /// own page), and the six of iman as one course of stones under them.
    private var building: some View {
        let accent = appearance.accent
        return VStack(spacing: 4) {
            // The roof.
            ZStack {
                PillarsRoof()
                    .fill(LinearGradient(colors: [accent.opacity(0.95), accent.opacity(0.7)],
                                         startPoint: .top, endPoint: .bottom))
                VStack(spacing: 0) {
                    Text(verbatim: appearance.tashkeel("الإِسلَام"))
                        .font(appearance.islamArabicFont(base: 17, relativeTo: .headline))
                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                        .lineLimit(1)
                    Text("ISLAM IS BUILT ON FIVE")
                        .font(.system(size: 7.5, weight: .heavy))
                        .tracking(AppLanguage.letterSpacing(1.2))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundColor(.white)
                .padding(.top, 12)
            }
            .frame(height: 48)
            .accessibilityElement(children: .combine)

            // The five columns.
            HStack(spacing: 5) {
                ForEach(Self.five) { pillar in
                    Button {
                        Settings.shared.hapticFeedback()
                        open = pillar.id
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: pillar.systemImage)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(accent)
                            Text(pillar.name)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(accent.opacity(0.12))
                                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(accent.opacity(0.3), lineWidth: 1))
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(pillar.name.shownMarks), a pillar of Islam")
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            // The foundation: the six of iman, one course of stones.
            VStack(spacing: 4) {
                Text("ON THE SIX PILLARS OF IMAN")
                    .font(.system(size: 7.5, weight: .heavy))
                    .tracking(AppLanguage.letterSpacing(1.2))
                    .foregroundColor(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                HStack(spacing: 4) {
                    ForEach(Self.six) { pillar in
                        Button {
                            Settings.shared.hapticFeedback()
                            open = pillar.id
                        } label: {
                            Text(pillar.name)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                // One height for the six, though "Messengers" shrinks to fit.
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(accent.opacity(0.12)))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Belief in \(pillar.name)")
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(accent.opacity(0.06))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(accent.opacity(0.25), lineWidth: 1))
            )
        }
    }
}

/// A shallow pediment: the roof over the five columns.
private struct PillarsRoof: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
#endif
