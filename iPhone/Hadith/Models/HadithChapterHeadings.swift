import SwiftUI

/// The compilers' chapter headings (abwab) over the hadiths of nine books (HadithChapterHeadings.bin,
/// built by Scripts/build_hadith_chapter_headings.py from the engine's db/babs; Abu, 2026-12-13: "Should we
/// include chapter headings?", then "I'm sure go ahead"). A book's chapters in the app are its kitabs
/// ("Belief"); inside each, the compilers divide again: al-Bukhari's "How the Divine Revelation started",
/// often opened by a verse or a Companion's saying (its opening words), and some holding no hadith at all,
/// which stand with the heading after them. Bulugh al-Maram is left out (its headings cover a fifth of it).
///
/// The file ships compressed and is unpacked once to Caches, then read in place (`ShippedFile.mappableURL`).
/// Per book: the heading each row belongs to (two bytes a row), the rows a heading stands above, the
/// closing notes after a row, then each heading's six texts.
final class HadithChapterHeadingIndex: @unchecked Sendable {
    static let shared = HadithChapterHeadingIndex()

    struct Heading: Equatable, Hashable, Identifiable {
        /// Its place among its book's headings.
        let id: Int
        let arabic: String
        let english: String
        /// The words that open it (al-Bukhari's verse or saying under his heading); "" for none.
        let openingArabic: String
        let openingEnglish: String
        /// The note that closes it, after its last hadith; "" for none.
        let closingArabic: String
        let closingEnglish: String

        var hasOpening: Bool { !openingArabic.isEmpty || !openingEnglish.isEmpty }
        var hasClosing: Bool { !closingArabic.isEmpty || !closingEnglish.isEmpty }
    }

    /// What stands round one row of a chapter: the headings above it, in order, and after it the closing
    /// notes of the headings that end on it (`closing`) and any heading with no hadith that closes the
    /// kitab (`trailing`, al-Bukhari's last heading of his Book of Slaughtering).
    struct Placement: Equatable {
        var above: [Heading] = []
        var closing: [Heading] = []
        var trailing: [Heading] = []

        var hasFooter: Bool { !closing.isEmpty || !trailing.isEmpty }
    }

    private struct Book {
        let rows: Int
        let headings: Int
        let anchors: Int
        let footers: Int
        let start: Int
        var anchorsStart: Int { start + 2 * rows }
        var footersStart: Int { anchorsStart + 8 * anchors }
        var offsetsStart: Int { footersStart + 8 * footers }
        var textsStart: Int { offsetsStart + 4 * (headings + 1) }
    }

    private let data: Data?
    private let books: [String: Book]
    private static let none = 0xFFFF

    /// Each chapter's placements, built once per chapter shown (a chapter swap asks again).
    private var placementCache: [String: [Int: Placement]] = [:]
    private let lock = NSLock()

    private init() {
        var found: [String: Book] = [:]
        var mapped: Data?
        let subdirectories: [String?] = ["Data/Hadith", "Hadith", nil]
        if let shipped = ShippedFile.url("HadithChapterHeadings", "bin", subdirectories: subdirectories) {
            let file = ShippedFile.mappableURL(for: shipped).flatMap { try? Data(contentsOf: $0, options: .alwaysMapped) }
                ?? ShippedFile.data(at: shipped)
            if let file, file.count > 5, file.prefix(4) == Data("HCH1".utf8) {
                let parsed: Bool = file.withUnsafeBytes { raw in
                    var at = 5
                    for _ in 0..<Int(raw[4]) {
                        guard at < raw.count else { return false }
                        let length = Int(raw[at])
                        at += 1
                        guard at + length + 20 <= raw.count,
                              let slug = String(bytes: raw[at..<(at + length)], encoding: .utf8) else { return false }
                        at += length
                        func u32(_ offset: Int) -> Int {
                            Int(raw.loadUnaligned(fromByteOffset: at + offset, as: UInt32.self).littleEndian)
                        }
                        let book = Book(rows: u32(0), headings: u32(4), anchors: u32(8), footers: u32(12), start: u32(16))
                        at += 20
                        guard book.textsStart <= raw.count else { return false }
                        let textsLength = Int(raw.loadUnaligned(fromByteOffset: book.offsetsStart + 4 * book.headings,
                                                                as: UInt32.self).littleEndian)
                        guard book.textsStart + textsLength <= raw.count else { return false }
                        found[slug] = book
                    }
                    return true
                }
                if parsed { mapped = file }
            }
        }
        data = mapped
        books = mapped == nil ? [:] : found
    }

    var isBundled: Bool { data != nil }

    /// Whether the book has chapter headings at all.
    func covers(slug: String) -> Bool { books[slug] != nil }

    /// The tests hold these to the builder's own counts.
    func rowCount(slug: String) -> Int? { books[slug]?.rows }
    func headingCount(slug: String) -> Int? { books[slug]?.headings }
    func anchorCount(slug: String) -> Int? { books[slug]?.anchors }

    /// The heading with this place among its book's headings.
    func heading(slug: String, index: Int) -> Heading? {
        guard let data, let book = books[slug], index >= 0, index < book.headings else { return nil }
        return data.withUnsafeBytes { raw in Self.heading(index, in: book, raw) }
    }

    /// The heading a row belongs to (`HadithBookData.Hadith.row`, its place in its book): the last one
    /// standing above it in its chapter. Nil for a row under none.
    func heading(slug: String, row: Int) -> Heading? {
        guard let data, let book = books[slug], row >= 0, row < book.rows else { return nil }
        return data.withUnsafeBytes { raw in
            let index = Int(raw.loadUnaligned(fromByteOffset: book.start + 2 * row, as: UInt16.self).littleEndian)
            return index == Self.none ? nil : Self.heading(index, in: book, raw)
        }
    }

    /// The headings standing above a row, in order (empty for most rows).
    func headingsAbove(slug: String, row: Int) -> [Heading] {
        placements(slug: slug, rows: row..<(row + 1))[row]?.above ?? []
    }

    /// Every row in `rows` that has a heading above it or a note after it, with what stands there.
    /// Built once per range and kept: the reader asks for its chapter on every pass of its body.
    /// `keeps: false` for a whole book asked once (the book search's folds): kept, every heading of al-Bukhari
    /// stayed twice, here and folded, until twelve chapters pushed it out (2026-12-26).
    func placements(slug: String, rows: Range<Int>, keeps: Bool = true) -> [Int: Placement] {
        guard let data, let book = books[slug], !rows.isEmpty else { return [:] }
        let key = "\(slug):\(rows.lowerBound):\(rows.upperBound)"
        lock.lock()
        if let cached = placementCache[key] {
            lock.unlock()
            return cached
        }
        lock.unlock()
        var result: [Int: Placement] = [:]
        data.withUnsafeBytes { raw in
            func entry(_ base: Int, _ index: Int) -> (row: Int, first: Int, second: Int) {
                let at = base + 8 * index
                return (Int(raw.loadUnaligned(fromByteOffset: at, as: UInt32.self).littleEndian),
                        Int(raw.loadUnaligned(fromByteOffset: at + 4, as: UInt16.self).littleEndian),
                        Int(raw.loadUnaligned(fromByteOffset: at + 6, as: UInt16.self).littleEndian))
            }
            // Both tables are sorted by row: the first entry at or after the range's start, then on.
            func firstEntry(_ base: Int, count: Int) -> Int {
                var low = 0, high = count
                while low < high {
                    let middle = (low + high) / 2
                    if entry(base, middle).row < rows.lowerBound { low = middle + 1 } else { high = middle }
                }
                return low
            }
            var index = firstEntry(book.anchorsStart, count: book.anchors)
            while index < book.anchors {
                let anchor = entry(book.anchorsStart, index)
                guard anchor.row < rows.upperBound else { break }
                let headings = (anchor.first..<(anchor.first + anchor.second)).compactMap { Self.heading($0, in: book, raw) }
                result[anchor.row, default: Placement()].above = headings
                index += 1
            }
            index = firstEntry(book.footersStart, count: book.footers)
            while index < book.footers {
                let footer = entry(book.footersStart, index)
                guard footer.row < rows.upperBound else { break }
                if let heading = Self.heading(footer.first, in: book, raw) {
                    if footer.second == 0 {
                        result[footer.row, default: Placement()].closing.append(heading)
                    } else {
                        result[footer.row, default: Placement()].trailing.append(heading)
                    }
                }
                index += 1
            }
        }
        guard keeps else { return result }
        lock.lock()
        // A reader holds one chapter at a time; a few are kept for a swap back and forth.
        if placementCache.count > 12 { placementCache.removeAll() }
        placementCache[key] = result
        lock.unlock()
        return result
    }

    /// Every heading of a book with the row it stands above (a closing heading with no hadith: the row it
    /// follows), in the book's order: what the book search looks through.
    func allHeadings(slug: String) -> [(heading: Heading, row: Int)] {
        guard let book = books[slug] else { return [] }
        return placements(slug: slug, rows: 0..<book.rows, keeps: false)
            .sorted { $0.key < $1.key }
            .flatMap { row, placement in (placement.above + placement.trailing).map { (heading: $0, row: row) } }
    }

    /// A memory warning: the next search of a book folds its titles again, off the main thread.
    func purgeFolds() { lock.lock(); foldCache.removeAll(); lock.unlock() }

    /// A heading the book search found, with the row it stands above.
    struct Match: Identifiable, Equatable {
        let heading: Heading
        let row: Int
        var id: Int { heading.id }
    }

    /// Each book's heading titles folded for search (`HadithFold`), built on the first search of it.
    private var foldCache: [String: [(index: Int, row: Int, english: String, arabic: String)]] = [:]

    /// The headings whose title holds the query, in the book's order, up to `limit`, and how many there
    /// are in all. The titles only, Arabic for an Arabic query and English otherwise (the chapter
    /// search's rule): an opening verse matches as the hadiths' own text does, in the hadith search.
    /// Off the main thread: the first search of a book folds its titles (al-Bukhari's 4,083).
    /// `letters` (Exact Letters) holds a title to the letters as typed.
    func search(slug: String, query: HadithFold.Query, letters: SearchLetters? = nil, limit: Int) -> (matches: [Match], total: Int) {
        guard !query.isEmpty, books[slug] != nil else { return ([], 0) }
        lock.lock()
        var folded = foldCache[slug]
        lock.unlock()
        if folded == nil {
            let built = allHeadings(slug: slug).map {
                (index: $0.heading.id, row: $0.row, english: HadithFold.english($0.heading.english), arabic: HadithFold.arabic($0.heading.arabic))
            }
            lock.lock()
            foldCache[slug] = built
            lock.unlock()
            folded = built
        }
        var matches: [Match] = []
        var total = 0
        let spellings = query.spellings
        for entry in folded ?? [] where (query.isArabic ? entry.arabic : entry.english).containsAny(of: spellings) {
            if let letters {
                guard let title = heading(slug: slug, index: entry.index),
                      letters.hold(in: query.isArabic ? title.arabic : title.english) else { continue }
            }
            total += 1
            if matches.count < limit, let heading = heading(slug: slug, index: entry.index) {
                matches.append(Match(heading: heading, row: entry.row))
            }
        }
        return (matches, total)
    }

    private static func heading(_ index: Int, in book: Book, _ raw: UnsafeRawBufferPointer) -> Heading? {
        guard index >= 0, index < book.headings else { return nil }
        var at = book.textsStart + Int(raw.loadUnaligned(fromByteOffset: book.offsetsStart + 4 * index, as: UInt32.self).littleEndian)
        var texts: [String] = []
        texts.reserveCapacity(6)
        for _ in 0..<6 {
            guard at + 2 <= raw.count else { return nil }
            let length = Int(raw.loadUnaligned(fromByteOffset: at, as: UInt16.self).littleEndian)
            at += 2
            guard at + length <= raw.count else { return nil }
            texts.append(String(decoding: UnsafeRawBufferPointer(rebasing: raw[at..<(at + length)]), as: UTF8.self))
            at += length
        }
        return Heading(id: index, arabic: texts[0], english: texts[1], openingArabic: texts[2], openingEnglish: texts[3],
                       closingArabic: texts[4], closingEnglish: texts[5])
    }
}

// MARK: - The headings in the reader

/// One chapter heading as the reader shows it, above the first hadith it holds: a divider, drawn as the
/// surah reader draws its page and juz dividers (Abu, 2026-12-15: "replace Hadith headings with something
/// similar to Surah page/juz dividers"). The title stands between two accent hairlines, in the accent,
/// with its English under it in gray, which is how a page divider sets its page beside its juz, on a
/// slim card of its own between the hadiths' (`HadithHeadingCard`). The big centred type and the star
/// rule over it, a day old, went with that: a heading says where a chapter opens, and the narration
/// under it is what is being read. A title is never cut: a long one wraps between the hairlines with
/// its lines evened out (`BalancedLines`), and one that runs to a paragraph drops them (`HeadingTitleRow`).
///
/// Both languages follow Show Arabic and Show English, the reader's text sizes and its Compact switch.
/// Opening words, al-Bukhari's verse or saying under the heading, wait behind a Show More: 1,224 of his
/// headings carry them, some a page long, and the hadiths are what the reader came for. The whole
/// heading is the button then, so the two words can be as small as a divider's label. Those and the
/// closing notes are paragraphs, so they keep the text's own alignment.
struct HadithChapterHeadingView: View {
    let heading: HadithChapterHeadingIndex.Heading
    /// The reader's Compact switch: the type drops with the rows'.
    var dense: Bool = false

    @Environment(\.appearance) private var appearance
    @ObservedObject private var hadithSettings = HadithSettings.shared
    private let settings = Settings.shared
    #if DEBUG
    /// `-hadithHeadingsOpen`: every heading's opening words shown, for a screenshot (no tap tooling).
    @State private var showsOpening = ProcessInfo.processInfo.arguments.contains("-hadithHeadingsOpen")
    #else
    @State private var showsOpening = false
    #endif

    private var scale: CGFloat { dense ? 0.8 : 1 }
    private var showsArabic: Bool { hadithSettings.showHadithArabic }
    /// English when it is on, and always when the Arabic is off: a heading never shows nothing.
    private var showsEnglish: Bool { hadithSettings.showHadithEnglish || !hadithSettings.showHadithArabic }
    /// Three of al-Bukhari's chapters open on "باب" with no title, only his words (Ibn Ishaq on the raid
    /// of Uyaynah; word glosses in his Tafsir): those words are the heading, shown as they are.
    private var isUntitled: Bool { heading.arabic.isEmpty && heading.english.isEmpty }

    var body: some View {
        VStack(alignment: .center, spacing: 4) {
            if isUntitled {
                // In Arabic only, all three: shown whatever Show Arabic says, so the heading is never empty.
                HeadingDividerLine()
                HadithChapterNote(arabic: showsArabic || heading.openingEnglish.isEmpty ? heading.openingArabic : "",
                                  english: showsEnglish || heading.openingArabic.isEmpty ? heading.openingEnglish : "",
                                  dense: dense)
            } else if heading.hasOpening {
                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.2)) { showsOpening.toggle() }
                } label: {
                    VStack(alignment: .center, spacing: 4) {
                        title
                        HStack(spacing: 4) {
                            Text(showsOpening ? "Show Less" : "Show More")
                            Image(systemName: showsOpening ? "chevron.up" : "chevron.down")
                                .imageScale(.small)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(appearance.accent)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("The words that open this chapter"))
                if showsOpening {
                    HadithChapterNote(arabic: showsArabic ? heading.openingArabic : "",
                                      english: showsEnglish ? heading.openingEnglish : "", dense: dense)
                        .padding(.top, 2)
                        .transition(.opacity)
                }
            } else {
                title
            }
        }
        .textCase(nil)
        .frame(maxWidth: .infinity, alignment: .center)
        .accessibilityElement(children: .contain)
    }

    /// English between the lines where there is no Arabic to lead it: with Show Arabic off, and where the
    /// heading has none (a few, and 238 whose Arabic is "باب" alone, which the builder clears).
    @ViewBuilder
    private var title: some View {
        let leadsInArabic = showsArabic && !heading.arabic.isEmpty
        HeadingTitleRow {
            Group {
                if leadsInArabic {
                    HadithChapterHeadingArabic(text: heading.arabic, size: hadithSettings.hadithArabicFontSize * 0.72 * scale,
                                               alignment: .center)
                } else {
                    english(heading.english, ink: appearance.accent)
                }
            }
            HeadingDividerLine()
            HeadingDividerLine()
        }
        if leadsInArabic, showsEnglish, !heading.english.isEmpty {
            english(heading.english, ink: HeadingInk.translation)
        }
    }

    private func english(_ text: String, ink: Color) -> some View {
        BalancedLines {
            HeadingNoteMarks.text(text, accent: appearance.accent)
                .font(.system(size: hadithSettings.hadithEnglishFontSize * 0.78 * scale, weight: .medium))
                .foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A title between its two hairlines (the title first, then the lines): the title takes its own width
/// and the lines what is left on either side. A title of more than three lines, a whole verse as
/// al-Bukhari sets one for a chapter, stands without them and takes the full width: beside a paragraph
/// they were two dashes a few points long, floating halfway down it.
struct HeadingTitleRow: Layout {
    struct Cache {
        var width: CGFloat = -1
        var title: CGSize = .zero
        var isParagraph = false
    }

    private static let spacing: CGFloat = 10
    private static let shortestLine: CGFloat = 14

    func makeCache(subviews: Subviews) -> Cache { Cache() }
    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = Cache() }

    private func measure(_ width: CGFloat, _ subviews: Subviews, _ cache: inout Cache) {
        guard cache.width != width, let title = subviews.first else { return }
        let inner = max(width - 2 * (Self.spacing + Self.shortestLine), 1)
        let oneLine = title.sizeThatFits(.unspecified)
        let beside = title.sizeThatFits(ProposedViewSize(width: inner, height: nil))
        cache.width = width
        cache.isParagraph = beside.height > oneLine.height * 3.4
        cache.title = cache.isParagraph ? title.sizeThatFits(ProposedViewSize(width: width, height: nil)) : beside
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        guard let title = subviews.first else { return .zero }
        guard let width = proposal.width, width.isFinite, width > 0 else {
            let ideal = title.sizeThatFits(.unspecified)
            return CGSize(width: ideal.width + 2 * (Self.spacing + Self.shortestLine), height: ideal.height)
        }
        measure(width, subviews, &cache)
        return CGSize(width: width, height: cache.title.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        guard let title = subviews.first else { return }
        measure(bounds.width, subviews, &cache)
        title.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(cache.title))
        let line = cache.isParagraph ? 0 : max((bounds.width - cache.title.width) / 2 - Self.spacing, 0)
        for (index, hairline) in subviews.dropFirst().enumerated() {
            hairline.place(at: CGPoint(x: index == 0 ? bounds.minX : bounds.maxX, y: bounds.midY),
                           anchor: index == 0 ? .leading : .trailing,
                           proposal: ProposedViewSize(width: line, height: 1))
        }
    }
}

/// A heading's hairline: the surah reader's own (`SurahView.boundaryDivider`), the accent at 0.45.
struct HeadingDividerLine: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        Rectangle()
            .fill(appearance.accent.opacity(0.45))
            .frame(maxWidth: .infinity, maxHeight: 1)
            .accessibilityHidden(true)
    }
}

/// The note marks printed in a heading's English. Sunan an-Nasa'i's "[1]" leads to a note under the hadith below
/// (`EnglishHadithNotes`), so it is raised like that note's own number. Those whose note the source lost, all of
/// al-Bukhari's "(1)" and three more, lead nowhere and are not drawn.
enum HeadingNoteMarks {
    private static let sign = try! NSRegularExpression(pattern: #"[ \t]*(?:\[(\d)\]|\(\d\))"#)
    private static let lost = ["Charity From Ghul", "Concerning That[2]", "Years Ahead [1]"]

    static func split(_ text: String) -> (text: String, marks: [FootnoteMark]) {
        guard text.utf8.contains(where: { $0 == UInt8(ascii: "[") || $0 == UInt8(ascii: "(") }) else { return (text, []) }
        let stored = text as NSString
        let signs = sign.matches(in: text, range: NSRange(location: 0, length: stored.length))
        guard !signs.isEmpty else { return (text, []) }
        let leadsNowhere = lost.contains { text.contains($0) }
        var out = "", from = 0, marks: [FootnoteMark] = []
        for found in signs {
            out += stored.substring(with: NSRange(location: from, length: found.range.location - from))
            from = NSMaxRange(found.range)
            if !leadsNowhere, found.range(at: 1).location != NSNotFound, let number = Int(stored.substring(with: found.range(at: 1))) {
                marks.append(FootnoteMark(offset: out.utf16.count, number: number))
            }
        }
        return (out + stored.substring(from: from), marks)
    }

    static func text(_ text: String, accent: Color) -> Text {
        let shown = split(text)
        guard !shown.marks.isEmpty else { return Text(verbatim: shown.text) }
        return Text(FootnoteStyle.marked(AttributedString(shown.text), source: shown.text, marks: shown.marks, accent: accent))
    }
}

/// The headings' ink under the accent of the title: steps of the label colour, stated outright. The
/// headings stand in a List's section header or a row dressed as one, where `.secondary` is a step down
/// from a colour that is already secondary: that is how they came out at 2.3:1 on black (measured
/// 2026-12-14; text this size needs 4.5:1). `Color.primary` is the label colour wherever it stands, so
/// these are what they say: the faintest reads 5:1 or better in light and dark.
enum HeadingInk {
    static let translation = Color.primary.opacity(0.68)
    static let note = Color.primary.opacity(0.64)
}

/// One wrapping text set to the narrowest width that takes no more lines than the full one, so its lines
/// come out about even. A centred heading otherwise fills its first line and leaves a word or two under
/// it ("باب كيف كان بدء الوحي إلى رسول الله صلى الله" over "عليه وسلم"), which read as a heading cut
/// in half. A text of one line is left as it is.
struct BalancedLines: Layout {
    struct Cache {
        /// What the last proposed width came to: a List asks for the same one several times over.
        var width: CGFloat = -1
        var size: CGSize = .zero
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }
    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = Cache() }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        guard let text = subviews.first else { return .zero }
        guard let width = proposal.width, width.isFinite, width > 0 else { return text.sizeThatFits(proposal) }
        if cache.width == width { return cache.size }
        let full = text.sizeThatFits(ProposedViewSize(width: width, height: nil))
        var best = full
        if text.sizeThatFits(.unspecified).width > width {
            var low = width * 0.5
            var high = width
            while high - low > 4 {
                let middle = (low + high) / 2
                let size = text.sizeThatFits(ProposedViewSize(width: middle, height: nil))
                if size.height <= full.height + 0.5, size.width <= middle + 0.5 {
                    high = middle
                    best = CGSize(width: middle, height: size.height)
                } else {
                    low = middle
                }
            }
        }
        cache.width = width
        cache.size = best
        return best
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

/// A heading's Arabic: right to left in every interface, as the hadith's Arabic is, right-aligned (a
/// note) or centred (a heading's title), in the hadith reader's face, with its marks shown or hidden as
/// the hadiths' are.
struct HadithChapterHeadingArabic: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let text: String
    let size: CGFloat
    var weight: Font.Weight = .regular
    /// `.trailing` (the right edge) or `.center`.
    var alignment: TextAlignment = .trailing
    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared

    var body: some View {
        let custom = settings.hadithArabicWantsCustomFace
        // A heading takes Hide Tashkeel and Hide Dots but keeps its letters joined: Beginner Mode spaces
        // out the narrations a person practises reading, not the titles over them.
        let words = Text(verbatim: HadithTashkeel.shown(text, spacing: false))
            .font(custom ? Font.arabic(settings.nonQuranArabicFontName, size: size) : .system(size: size, weight: weight))
            .arabicFontDesign(custom: custom)
            // A title is the divider's label; a note's Arabic is a paragraph, as quiet as its own.
            .foregroundStyle(alignment == .center ? appearance.accent : HeadingInk.note)
            .multilineTextAlignment(alignment)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
        Group {
            if alignment == .center {
                BalancedLines { words }
            } else {
                words
            }
        }
            // A title takes only its own width, and the divider's lines take the rest.
            .frame(maxWidth: alignment == .center ? nil : .infinity, alignment: alignment == .center ? .center : .trailing)
            // `.trailing` is the right edge only left to right: the Arabic hugs the right edge in the
            // Arabic interface too.
            .environment(\.layoutDirection, .leftToRight)
            .environment(\.locale, Locale(identifier: "ar"))
    }
}

/// A heading's opening words or closing note: the Arabic, then the English, smaller than the heading
/// and secondary. Paragraphs kept (al-Bukhari's openings can run to several).
struct HadithChapterNote: View {
    let arabic: String
    let english: String
    var dense: Bool = false
    @Environment(\.appearance) private var appearance
    @ObservedObject private var hadithSettings = HadithSettings.shared

    private var scale: CGFloat { dense ? 0.76 : 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !arabic.isEmpty {
                HadithChapterHeadingArabic(text: arabic, size: hadithSettings.hadithArabicFontSize * 0.72 * scale)
            }
            if !english.isEmpty {
                HeadingNoteMarks.text(english, accent: appearance.accent)
                    .font(.system(size: hadithSettings.hadithEnglishFontSize * 0.82 * scale))
                    .foregroundStyle(HeadingInk.note)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .textCase(nil)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The slim card a heading stands on, as the surah reader's page and juz dividers stand on theirs: the
/// reading theme's own row ground and the hadith cards' corner. The heading keeps the margins of the
/// words in the cards round it, so the card reaches past it by that margin (`outset`) on each side. No
/// card where the list's rows are not cards themselves (the plain list style), nor in a preview, which
/// is a card already (`outset` nil): the lines alone divide there.
struct HadithHeadingCard: ViewModifier {
    @Environment(\.listUsesDefaultView) private var usesDefaultView
    let outset: CGFloat?
    let dense: Bool

    func body(content: Content) -> some View {
        if let outset, usesDefaultView {
            content
                .padding(.vertical, dense ? 8 : 12)
                .background {
                    RowWashBackground(wash: nil, cardRadius: HadithChapterCards.cornerRadius)
                        .padding(.horizontal, -outset)
                }
        } else {
            content
        }
    }
}

/// The headings standing above one hadith, in order (al-Bukhari opens some kitabs on two or three).
struct HadithChapterHeadingStack: View {
    let headings: [HadithChapterHeadingIndex.Heading]
    var dense: Bool = false
    /// See `HadithHeadingCard`.
    var cardOutset: CGFloat? = nil

    var body: some View {
        VStack(alignment: .center, spacing: dense ? 10 : 14) {
            ForEach(headings) { heading in
                HadithChapterHeadingView(heading: heading, dense: dense)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .modifier(HadithHeadingCard(outset: cardOutset, dense: dense))
    }
}

/// What stands after one hadith: the closing notes of the headings that end on it, then a heading with
/// no hadith that closes the kitab, shown as a heading.
struct HadithChapterFooterStack: View {
    let placement: HadithChapterHeadingIndex.Placement
    var dense: Bool = false
    /// See `HadithHeadingCard`.
    var cardOutset: CGFloat? = nil
    @ObservedObject private var hadithSettings = HadithSettings.shared

    var body: some View {
        let showsArabic = hadithSettings.showHadithArabic
        let showsEnglish = hadithSettings.showHadithEnglish || !showsArabic
        VStack(alignment: .leading, spacing: 10) {
            ForEach(placement.closing) { heading in
                HadithChapterNote(arabic: showsArabic ? heading.closingArabic : "",
                                  english: showsEnglish ? heading.closingEnglish : "", dense: dense)
            }
            ForEach(placement.trailing) { heading in
                HadithChapterHeadingView(heading: heading, dense: dense)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(HadithHeadingCard(outset: cardOutset, dense: dense))
            }
        }
        .padding(.top, 2)
    }
}
