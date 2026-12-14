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
    func placements(slug: String, rows: Range<Int>) -> [Int: Placement] {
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
        return placements(slug: slug, rows: 0..<book.rows)
            .sorted { $0.key < $1.key }
            .flatMap { row, placement in (placement.above + placement.trailing).map { (heading: $0, row: row) } }
    }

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
    func search(slug: String, query: HadithFold.Query, limit: Int) -> (matches: [Match], total: Int) {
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
        for entry in folded ?? [] where (query.isArabic ? entry.arabic : entry.english).contains(query.folded) {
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

/// One chapter heading as the reader shows it, above the first hadith it holds (the hadith's Section
/// header): the Arabic in the hadith's Arabic face a step smaller, then the English, both secondary and
/// centred (Abu, 2026-12-13: "make them centered both"), so the heading reads as a heading and still
/// below the narration it introduces. They follow Show Arabic and Show English and the reader's text
/// sizes (and its Compact switch). Opening words, al-Bukhari's verse or saying under the heading, wait
/// behind a Show More: 1,224 of his headings carry them, some a page long, and the hadiths are what the
/// reader came for. Those and the closing notes are paragraphs, so they keep the text's own alignment.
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

    private var scale: CGFloat { dense ? 0.76 : 1 }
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
                HadithChapterNote(arabic: showsArabic || heading.openingEnglish.isEmpty ? heading.openingArabic : "",
                                  english: showsEnglish || heading.openingArabic.isEmpty ? heading.openingEnglish : "",
                                  dense: dense)
            } else {
                title
            }
        }
        .textCase(nil)
        .frame(maxWidth: .infinity, alignment: .center)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var title: some View {
        if showsArabic, !heading.arabic.isEmpty {
            HadithChapterHeadingArabic(text: heading.arabic, size: hadithSettings.hadithArabicFontSize * 0.8 * scale,
                                       alignment: .center)
        }
        // English too where the heading has no Arabic: a few have none, and 238 whose Arabic is "باب"
        // alone carry their title in the English only (the builder clears that Arabic).
        if showsEnglish || !showsArabic || heading.arabic.isEmpty, !heading.english.isEmpty {
            Text(heading.english)
                .font(.system(size: hadithSettings.hadithEnglishFontSize * 0.9 * scale, weight: .semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        if heading.hasOpening {
            if showsOpening {
                HadithChapterNote(arabic: showsArabic ? heading.openingArabic : "",
                                  english: showsEnglish ? heading.openingEnglish : "", dense: dense)
                    .padding(.top, 2)
                    .transition(.opacity)
            }
            Button {
                settings.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.2)) { showsOpening.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Text(showsOpening ? "Show Less" : "Show More")
                    Image(systemName: showsOpening ? "chevron.up" : "chevron.down")
                        .font(.caption2.weight(.bold))
                        .imageScale(.small)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(appearance.accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("The words that open this chapter"))
            // A 44 pt target that sits in about 32 pt of the heading: most of it stays inside the
            // header's bounds, where UIKit delivers its touches.
            .padding(.vertical, -6)
        }
    }
}

/// A heading's Arabic: right to left in every interface, as the hadith's Arabic is, right-aligned (a
/// note) or centred (a heading's title), in the hadith reader's face, with its marks shown or hidden as
/// the hadiths' are.
struct HadithChapterHeadingArabic: View {
    let text: String
    let size: CGFloat
    var weight: Font.Weight = .regular
    /// `.trailing` (the right edge) or `.center`.
    var alignment: TextAlignment = .trailing
    private let settings = Settings.shared

    var body: some View {
        let custom = settings.hadithArabicWantsCustomFace
        Text(verbatim: HadithTashkeel.shown(text))
            .font(custom ? Font.arabic(settings.nonQuranArabicFontName, size: size) : .system(size: size, weight: weight))
            .arabicFontDesign(custom: custom)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(alignment)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .trailing)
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
    @ObservedObject private var hadithSettings = HadithSettings.shared

    private var scale: CGFloat { dense ? 0.76 : 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !arabic.isEmpty {
                HadithChapterHeadingArabic(text: arabic, size: hadithSettings.hadithArabicFontSize * 0.72 * scale)
            }
            if !english.isEmpty {
                Text(english)
                    .font(.system(size: hadithSettings.hadithEnglishFontSize * 0.82 * scale))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .textCase(nil)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The headings standing above one hadith, in order (al-Bukhari opens some kitabs on two or three).
struct HadithChapterHeadingStack: View {
    let headings: [HadithChapterHeadingIndex.Heading]
    var dense: Bool = false

    var body: some View {
        VStack(alignment: .center, spacing: dense ? 8 : 12) {
            ForEach(headings) { heading in
                HadithChapterHeadingView(heading: heading, dense: dense)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        // Up into the header's own top margin, which with the gap between Sections left the heading
        // floating (Abu, 2026-12-13: "there's too much top padding"); 8 pt below it until then.
        .padding(.top, -4)
        .padding(.bottom, 2)
    }
}

/// What stands after one hadith: the closing notes of the headings that end on it, then a heading with
/// no hadith that closes the kitab, shown as a heading.
struct HadithChapterFooterStack: View {
    let placement: HadithChapterHeadingIndex.Placement
    var dense: Bool = false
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
            }
        }
        .padding(.top, 2)
    }
}
