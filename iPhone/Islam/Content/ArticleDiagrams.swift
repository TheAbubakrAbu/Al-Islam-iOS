import SwiftUI

// The diagrams of 2026-11-29 and the contents at the top of every article (Abu: "At the top of each
// article I want a table of content that allows me to jump down. I want more diagrams and explanations
// and prettier stuff rather than a wall of text. ... When explaining big important Arabic terms that are
// core relevant to the article ... break down the word").
//
// Four cards join the design kit (ArticleDesign.swift), each a block of a data-backed article and a
// view a view-based page writes with the same arguments:
//
//     .root("salah")                              ArticleRootCard("salah")
//     .table("Title", columns: [...], rows: [[...]])   ArticleTableCard("Title", columns: ..., rows: ...)
//     .tree("Trunk", branches: [ArticleBranch(...)])   ArticleTreeCard("Trunk", branches: ...)
//     .timeline([ArticleMoment(...)], title: "...")    ArticleTimelineCard([...], title: "...")
//
// The corpus builder (Scripts/build_islam_corpus.py) reads every one into sentences for the search and
// the Ask AI, and writes the tables the top of the page reads: each page's contents
// (`ArticleLengths.contents`), how many diagrams and key terms it has (`ArticleLengths.visuals`), and a
// view-based page's cards as blocks (`ArticleVisuals`), which is what its Diagrams version draws.

// MARK: - Contents

/// A page's sections as its contents list them.
enum ArticleContents {
    struct Entry: Hashable {
        /// The section's heading as the page writes it, which is what the jump lands on.
        let heading: String
        /// The heading as the contents show it, in sentence capitals and the tab's transliteration.
        let title: String
    }

    /// Fewer sections than this and the page is short enough to see whole: no contents.
    static let minimum = 3

    /// The sections `length` shows of `article`, in the page's order, SUMMARY left out (it is the card
    /// right under the contents). Read from the builder's table, one section a line:
    /// "LSV|HEADING|Title", the letters saying which versions show it (Long, Short) and whether it has
    /// a diagram or a key term (V), which is what the Diagrams version lists.
    static func entries(for article: String, in length: ArticleLength, headings: [String] = []) -> [Entry] {
        guard let table = ArticleLengths.contents[article] else {
            // A page outside the builder's table lists its own headings (`headings`), each once.
            var seen = Set<String>()
            return headings.filter { seen.insert($0).inserted }.map { Entry(heading: $0, title: title($0)) }
        }
        let flag: Character = length == .diagrams ? "V" : length == .short ? "S" : "L"
        return table.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3, parts[0].contains(flag), parts[1] != "SUMMARY" else { return nil }
            #if os(watchOS)
            // The videos are the phone's: the watch opens no web page (`WebLink`).
            if parts[1] == "WATCH" { return nil }
            #endif
            return Entry(heading: String(parts[1]), title: String(parts[2]))
        }
    }
}

extension ArticleContents {
    /// A heading in sentence capitals, for a page whose contents the builder did not write: "WHAT CAME
    /// OF IT" -> "What Came of It". The builder's own titles also carry the tab's transliteration
    /// (Scripts/build_islam_corpus.py, `contents_title`); these pages' headings are plain English.
    static func title(_ heading: String) -> String {
        let small: Set<String> = ["a", "an", "and", "as", "at", "but", "by", "for", "from", "in", "into", "nor", "of", "on",
                                  "or", "the", "to", "with"]
        let words = heading.lowercased().split(separator: " ")
        return words.enumerated().map { index, word in
            let text = String(word)
            // After a colon a small word opens a title of its own: "Salafiyyah: The Way of the Salaf".
            if index > 0, index < words.count - 1, small.contains(text), !words[index - 1].hasSuffix(":") { return text }
            // Both halves of a hyphenated name: "As-Sunnah".
            return text.split(separator: "-", omittingEmptySubsequences: false).map { half in
                guard let first = half.firstIndex(where: \.isLetter) else { return String(half) }
                return half.replacingCharacters(in: first...first, with: half[first].uppercased())
            }.joined(separator: "-")
        }.joined(separator: " ")
    }
}

/// The contents of an article, under its switch and above its SUMMARY: every section of the version on
/// screen, numbered, each a jump to its heading. Drawn by `ArticleLengthSection`; nothing on a page of
/// a section or two, or one with no article id.
struct ArticleContentsSection: View {
    @Environment(\.articleLengthControl) private var control

    var body: some View {
        // A branch round a whole Section: the List still counts the page's rows off their types.
        if let control {
            let entries = ArticleContents.entries(for: control.article, in: control.length, headings: control.headings)
            if entries.count >= ArticleContents.minimum {
                Section {
                    ArticleContentsCard(entries: entries, jump: control.jump)
                        // A new list for another version: it opens folded again.
                        .id(control.length)
                }
            }
        }
    }
}

/// The contents' card: the first few sections, and the rest behind "Show All" on a long page, so the
/// summary under it stays on the first screen.
private struct ArticleContentsCard: View {
    @Environment(\.appearance) private var appearance

    let entries: [ArticleContents.Entry]
    let jump: (String) -> Void

    @State private var expanded = false

    /// A page of up to this many sections lists them all; a longer one folds after `folded`. The watch
    /// opens on its title line alone: five rows of contents were the whole first screen there.
    #if os(watchOS)
    private static let unfolded = 0
    private static let folded = 0
    #else
    private static let unfolded = 7
    private static let folded = 5
    #endif

    private var folds: Bool { entries.count > Self.unfolded }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 0) {
            #if os(watchOS)
            Button {
                Settings.shared.hapticFeedback()
                RowGrowth.toggle { expanded.toggle() }
            } label: {
                HStack(spacing: 6) {
                    ArticleEyebrow(text: AppLanguage.article("CONTENTS"), systemImage: "list.bullet", accent: accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    CountPill(count: entries.count)
                        .accessibilityLabel(Text(verbatim: "\(entries.count) \(AppLanguage.article("sections"))"))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            #else
            HStack(alignment: .firstTextBaseline) {
                ArticleEyebrow(text: AppLanguage.article("CONTENTS"), systemImage: "list.bullet", accent: accent)
                Spacer(minLength: 8)
                CountPill(count: entries.count, countText: "\(entries.count) \(AppLanguage.article("sections"))")
            }
            .padding(.bottom, 6)
            #endif

            let first = folds ? Self.folded : entries.count
            ForEach(Array(entries.prefix(first).enumerated()), id: \.element) { index, entry in
                row(entry, number: index + 1, accent: accent)
            }
            if folds {
                GrowsInPlace(isOpen: expanded) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(entries.enumerated().dropFirst(first)), id: \.element) { index, entry in
                            row(entry, number: index + 1, accent: accent)
                        }
                    }
                }
            }

            #if !os(watchOS)
            if folds {
                Button {
                    Settings.shared.hapticFeedback()
                    RowGrowth.toggle { expanded.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Text(verbatim: expanded ? AppLanguage.article("Show Less")
                                                : "\(AppLanguage.article("Show All")) \(entries.count)")
                            .font(.footnote.weight(.semibold))
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.bold))
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .foregroundColor(accent)
                    .padding(.top, 8)
                    .padding(.bottom, 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
            }
            #endif
        }
        .padding(.top, WatchMetric.pick(12, watch: 2))
        .padding(.bottom, WatchMetric.pick(10, watch: expanded ? 6 : 2))
        .padding(.horizontal, WatchMetric.pick(14, watch: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .padding(.vertical, WatchMetric.pick(2, watch: 0))
        .articleCardRow()
    }

    private func row(_ entry: ArticleContents.Entry, number: Int, accent: Color) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            jump(entry.heading)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: WatchMetric.pick(10, watch: 6)) {
                Text(verbatim: "\(number)")
                    .font(.footnote.weight(.bold).monospacedDigit())
                    .foregroundColor(accent)
                    .frame(minWidth: WatchMetric.pick(20, watch: 14), alignment: .trailing)

                Text(verbatim: entry.title)
                    .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                #if !os(watchOS)
                Image(systemName: "arrow.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary.opacity(0.7))
                #endif
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(verbatim: entry.title))
        .accessibilityHint(Text(verbatim: AppLanguage.article("Jumps to this section")))
    }
}

// MARK: - The diagrams of a view-based page

#if os(iOS)
/// A view-based page in its Diagrams version: the page's own List gives way to the list of its cards
/// the corpus builder wrote (`ArticleVisuals`), drawn as any data-backed article is, and closed by the
/// page's own sources and its Previous and Next. A data-backed page needs none of this (its
/// `ArticleSectionsView` leaves its prose out itself) and has no table here, so it stays as it is.
struct ArticleVisualsPage: ViewModifier {
    let article: String

    @Environment(\.articleLength) private var length

    func body(content: Content) -> some View {
        if length == .diagrams, let sections = ArticleVisuals.sections(for: article) {
            List {
                Group {
                    ArticleSectionsView(sections: sections)
                    ArticleSourcesSection(article: article)
                }
                .themedListRowBackground()
            }
            .englishArticle()
            // Half the pages put their title on the List this one stands in for.
            .navigationTitle(Text(verbatim: ArticleVisuals.titles[article]?.englishDisplay ?? ""))
        } else {
            content
        }
    }
}

/// A row a view-based page draws in its own words (a video link, a door to a screen, a link, a picture),
/// as ArticleVisuals.swift carries it into the page's Diagrams version: the code is the page's, copied
/// by the corpus builder, and this hands it the one name of the page's own such a row may use.
struct ArticleCopiedRow<Content: View>: View {
    @Environment(\.appearance) private var appearance

    private let content: (AppearanceEnvironment) -> Content

    init(@ViewBuilder _ content: @escaping (AppearanceEnvironment) -> Content) {
        self.content = content
    }

    var body: some View {
        content(appearance)
    }
}

extension ArticleVisuals {
    /// A section's blocks where a loop of links stands among them (the Qiraat page's imams and their
    /// narrators): the blocks before and after it, and the loop's own, a row a link, as the page runs it.
    static func blocks(_ parts: [ArticleBlock]...) -> [ArticleBlock] {
        parts.flatMap { $0 }
    }
}
#endif

// MARK: - Word roots

/// Where an Arabic term comes from, as a diagram of its own (Abu, 2026-11-29: "for what is salah i want
/// u to break down the word salah comes from s l w and it means this ... like a diagram or a square or
/// rectangle ... show its big and important and not just part of the text"): the word, its root letters
/// one to a tile, what the root means, then the two meanings the scholars give every term, in the
/// language and in Islam, and the words that grow from the same root. The words are `ArticleWordRoots`'
/// (ArticleWordRoots.swift), named by key so a term reads the same on every page that explains it.
struct ArticleRootCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize

    let key: String

    init(_ key: String) {
        self.key = key
    }

    var body: some View {
        // One container round the lookup, so the row is one view whether the table has the key or not.
        ZStack {
            if let entry = ArticleWordRoots.named(key) {
                card(entry)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The card is its row, as the lead is: no row ground behind it, edge to edge. On the outermost
        // view, where the List's cell reads it.
        .articleCardRow()
    }

    private func card(_ entry: ArticleWordRoot) -> some View {
        let accent = appearance.accent
        return VStack(alignment: .leading, spacing: WatchMetric.pick(14, watch: 6)) {
            ArticleEyebrow(text: AppLanguage.article("WORD ORIGIN"), systemImage: "character.book.closed.fill", accent: accent)

            // The Arabic under the word when the two won't share a line, never shrunk beside it.
            ArticleNameBesideArabic(gap: 32) {
                Text(verbatim: entry.word)
                    .font(WatchMetric.pick(Font.title2, watch: Font.caption).weight(.bold))
                    .foregroundColor(.primary)
            } arabic: {
                Text.islamArabic(entry.arabic, highlightAllah: appearance.highlightAllahIslam)
                    .font(appearance.islamArabicFont(base: WatchMetric.pick(38, watch: 22), relativeTo: .largeTitle))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(accent)
            }

            rootTiles(entry, accent: accent)

            VStack(alignment: .leading, spacing: 0) {
                meaning(AppLanguage.article("IN THE LANGUAGE"), entry.language, accent: accent, last: false)
                meaning(AppLanguage.article("IN ISLAM"), entry.islam, accent: accent, last: true)
            }

            if !entry.family.isEmpty {
                family(entry, accent: accent)
            }
        }
        .padding(.vertical, WatchMetric.pick(16, watch: 8))
        .padding(.horizontal, WatchMetric.pick(15, watch: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 1.1, radius: WatchMetric.pick(20, watch: 18)))
        .padding(.vertical, WatchMetric.pick(3, watch: 0))
        .accessibilityElement(children: .contain)
    }

    /// The root, one letter to a tile, read right to left as it is written, its Latin letter under
    /// each, and what the root means beside them (under them where the text is large or the screen
    /// narrow).
    private func rootTiles(_ entry: ArticleWordRoot, accent: Color) -> some View {
        let letters = entry.letters
        let latin = entry.latinLetters
        let tiles = HStack(spacing: WatchMetric.pick(7, watch: 5)) {
            ForEach(Array(letters.enumerated()), id: \.offset) { index, letter in
                VStack(spacing: 3) {
                    Text(verbatim: letter)
                        .font(appearance.islamArabicFont(base: WatchMetric.pick(30, watch: 17), relativeTo: .title))
                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: Self.tile, height: Self.tile)
                        .background(
                            RoundedRectangle(cornerRadius: WatchMetric.pick(13, watch: 8), style: .continuous)
                                .fill(LinearGradient(colors: [accent.opacity(0.95), accent.opacity(0.68)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                        )
                    // Monospaced: its small l has a foot, so "l" is not read as a capital I.
                    Text(verbatim: index < latin.count ? latin[index] : "")
                        .font(.system(.footnote, design: .monospaced).weight(.bold))
                        .foregroundColor(accent)
                }
            }
        }
        // The first letter of the root on the right, as Arabic is read.
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(AppLanguage.article("Root letters")) \(entry.rootLatin)"))

        let sense = VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: AppLanguage.article("THE ROOT MEANS"))
                .font(WatchMetric.pick(Font.caption2, watch: Font.footnote).weight(.bold))
                .tracking(AppLanguage.letterSpacing(WatchMetric.pick(1.1, watch: 0.4)))
                .foregroundColor(.secondary)
            Text(verbatim: entry.rootMeaning)
                .font(WatchMetric.pick(Font.headline, watch: Font.caption2.weight(.semibold)))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)

        // Chosen from the size and the platform, never measured (`ViewThatFits` in a List row sizes the
        // row for its taller choice).
        let layout = Self.stacks(typeSize) ? AnyLayout(VStackLayout(alignment: .leading, spacing: WatchMetric.pick(10, watch: 5)))
                                           : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        return layout {
            tiles
            sense
        }
        .padding(WatchMetric.pick(12, watch: 8))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: WatchMetric.pick(16, watch: 12), style: .continuous).fill(accent.opacity(0.09)))
    }

    #if os(watchOS)
    private static let tile: CGFloat = 26
    private static func stacks(_ size: DynamicTypeSize) -> Bool { true }
    #else
    private static let tile: CGFloat = 46
    private static func stacks(_ size: DynamicTypeSize) -> Bool { size >= .xxLarge }
    #endif

    /// One of the term's two meanings, on the rail that runs from the language to the religion. The dot
    /// and the rail are the row's background, so they are exactly as tall as its words: as a sibling in
    /// an HStack the rail was only offered the row's share of the card, and stopped short beside a long
    /// paragraph.
    private func meaning(_ label: String, _ text: String, accent: Color, last: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: label)
                .font(WatchMetric.pick(Font.caption2, watch: Font.footnote).weight(.bold))
                .tracking(AppLanguage.letterSpacing(WatchMetric.pick(1.1, watch: 0.4)))
                .foregroundColor(last ? accent : .secondary)
            ArticleParagraph(verbatim: text, textStyle: .subheadline, highlightsAllah: true)
        }
        .padding(.bottom, last ? 0 : WatchMetric.pick(12, watch: 6))
        .padding(.leading, WatchMetric.pick(21, watch: 14))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topLeading) {
            VStack(spacing: 0) {
                Circle()
                    .fill(last ? accent : accent.opacity(0.45))
                    .frame(width: WatchMetric.pick(10, watch: 7), height: WatchMetric.pick(10, watch: 7))
                    .padding(.top, WatchMetric.pick(3, watch: 5))
                if !last {
                    Rectangle()
                        .fill(accent.opacity(0.3))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: WatchMetric.pick(10, watch: 7))
        }
    }

    private func familyArabic(_ arabic: String, accent: Color) -> some View {
        Text.islamArabic(arabic, highlightAllah: appearance.highlightAllahIslam)
            .font(appearance.islamArabicFont(base: WatchMetric.pick(22, watch: 16), relativeTo: .title3))
            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            .foregroundColor(accent)
    }

    /// The words that grow from the same root, each with its Arabic and what it means.
    private func family(_ entry: ArticleWordRoot, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(7, watch: 4)) {
            Text(verbatim: AppLanguage.article("FROM THE SAME ROOT"))
                .font(WatchMetric.pick(Font.caption2, watch: Font.footnote).weight(.bold))
                .tracking(AppLanguage.letterSpacing(WatchMetric.pick(1.1, watch: 0.4)))
                .foregroundColor(.secondary)

            // Each word's Arabic whole beside it, and under it at the accessibility sizes: shrunk,
            // each row's came out a size of its own (Abu, 2026-12-10: "it's chopped").
            let arabicUnder = typeSize.isAccessibilitySize
            ForEach(entry.family, id: \.self) { relative in
                #if os(watchOS)
                VStack(alignment: .leading, spacing: 0) {
                    BesideOrBelow(spacing: 6, lineSpacing: 0) {
                        Text(verbatim: relative.word)
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.primary)
                    } value: {
                        familyArabic(relative.arabic, accent: accent)
                    }
                    Text(verbatim: relative.meaning)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(accent.opacity(0.07)))
                .accessibilityElement(children: .combine)
                #else
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: relative.word)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Text(verbatim: relative.meaning)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if arabicUnder {
                            familyArabic(relative.arabic, accent: accent)
                                .multilineTextAlignment(.trailing)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }

                    if !arabicUnder {
                        Spacer(minLength: 8)

                        familyArabic(relative.arabic, accent: accent)
                            .wholeArabicBesideWords()
                    }
                }
                .padding(.vertical, 7)
                .padding(.horizontal, 11)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(0.07)))
                .accessibilityElement(children: .combine)
                #endif
            }
        }
    }
}

// MARK: - A card's title

extension View {
    /// Lets an article's card be sent as a picture from the button at the end of its title (ShareChart.swift).
    /// The watch has neither.
    func sharesArticleCard(_ title: String) -> some View {
        #if os(iOS)
        sharesChart(title)
        #else
        self
        #endif
    }
}

/// The title over a table or a timeline, written as its article wrote it (a sentence, with the tab's
/// transliteration: "The conditions of wuDu"), so not the tracked capitals of an eyebrow, which a
/// spelling like that does not survive. The checklist's title is the same weight and colour.
struct ArticleCardTitle: View {
    let text: String
    let systemImage: String
    let accent: Color

    var body: some View {
        #if os(iOS)
        // The share button of a card that can be sent as a picture (`sharesChart`), at the end of its title.
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            title.frame(maxWidth: .infinity, alignment: .leading)
            ShareChartButton()
        }
        #else
        title
        #endif
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: WatchMetric.pick(7, watch: 5)) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.bold))
            Text(verbatim: text.articleDisplayDigits)
                .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2).weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(accent)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Table

/// A small table: what a paragraph listing "this one is two, that one four" is trying to be. A title,
/// the header cells, then the rows, the first cell of each naming the row. Where a grid cannot hold its
/// columns (the largest text sizes, the watch) each row is set as its name over "Header: value" lines.
struct ArticleTableCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize

    let title: String
    let columns: [String]
    let rows: [[String]]
    var note: String?

    init(_ title: String, columns: [String], rows: [[String]], note: String? = nil) {
        self.title = title
        self.columns = columns
        self.rows = rows
        self.note = note
    }

    private var stacks: Bool {
        #if os(watchOS)
        return true
        #else
        return typeSize.isAccessibilitySize
        #endif
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 10) {
            ArticleCardTitle(text: title, systemImage: "tablecells", accent: accent)

            // One container round the two layouts, chosen from the size.
            ZStack(alignment: .topLeading) {
                if stacks {
                    stacked(accent: accent)
                } else {
                    grid(accent: accent)
                }
            }

            if let note, !note.isEmpty {
                ArticleParagraph(articleMarkdown: note, textStyle: .caption, secondary: true)
            }
        }
        .padding(.vertical, WatchMetric.pick(13, watch: 8))
        .padding(.horizontal, WatchMetric.pick(14, watch: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.55))
        .sharesArticleCard(title)
        .articleCardMargin()
    }

    private func cell(_ row: [String], _ column: Int) -> String {
        column < row.count ? row[column] : ""
    }

    /// The columns that hold only short cells (a name, a number): each takes the width of its longest
    /// cell and never wraps, and the rest share what is left. A Grid offers every column an equal
    /// share and gives none of it back, so without this a column of numbers sat on a third of the card
    /// while the sentence beside it wrapped. Never all of them: the last one then fills the card.
    private var tight: Set<Int> {
        let limit = columns.count > 3 ? 7 : 12
        var found = Set(columns.indices.filter { column in
            ([columns[column]] + rows.map { cell($0, column) }).allSatisfy { $0.replacingOccurrences(of: "**", with: "").count <= limit }
        })
        if found.count == columns.count, let last = columns.indices.last { found.remove(last) }
        return found
    }

    private func grid(accent: Color) -> some View {
        let tight = tight
        #if os(iOS)
        let counted = ArticleCountDots.columns(columns.count, rows: rows)
        #endif
        return Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                ForEach(Array(columns.enumerated()), id: \.offset) { index, column in
                    Text(verbatim: column.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(AppLanguage.letterSpacing(0.8))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: tight.contains(index), vertical: true)
                        .frame(maxWidth: tight.contains(index) ? nil : .infinity, alignment: .leading)
                }
            }

            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Rectangle()
                    .fill(accent.opacity(0.18))
                    .frame(height: 1)
                    .gridCellColumns(max(columns.count, 1))
                    .gridCellUnsizedAxes(.horizontal)

                GridRow {
                    ForEach(columns.indices, id: \.self) { column in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ArticleMarkdownCache.attributed(cell(row, column)))
                                .font(column == 0 ? .subheadline.weight(.semibold) : .subheadline)
                                .foregroundColor(column == 0 ? accent : .primary)
                                .fixedSize(horizontal: tight.contains(column), vertical: true)
                            #if os(iOS)
                            if counted.contains(column), let count = Int(cell(row, column)) {
                                ArticleCountDots(count: count, accent: accent)
                            }
                            #endif
                        }
                        .frame(maxWidth: tight.contains(column) ? nil : .infinity, alignment: .leading)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stacked(accent: Color) -> some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(10, watch: 6)) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                VStack(alignment: .leading, spacing: WatchMetric.pick(2, watch: 0)) {
                    Text(ArticleMarkdownCache.attributed(cell(row, 0)))
                        .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2).weight(.semibold))
                        .foregroundColor(accent)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(columns.indices.dropFirst(), id: \.self) { column in
                        if !cell(row, column).isEmpty {
                            Text(ArticleMarkdownCache.attributed("**\(columns[column]):** \(cell(row, column))"))
                                .font(.footnote)
                                .foregroundColor(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - Tree

/// One kind of the thing a tree divides: its name, its Arabic when it is a term, and a line about it.
struct ArticleBranch: Hashable {
    let name: String
    let arabic: String?
    let note: String

    init(_ name: String, arabic: String? = nil, _ note: String = "") {
        self.name = name
        self.arabic = arabic
        self.note = note
    }
}

/// One thing and the kinds it divides into: TawHeed and its three, the reports and their grades, the
/// rulings and their five. The trunk in a filled plate, a branch each under it. Two branches, or three
/// short ones, stand side by side under a crossbar; the rest, and the large text sizes, hang down one
/// rail.
struct ArticleTreeCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize

    let trunk: String
    var arabic: String?
    var note: String?
    let branches: [ArticleBranch]

    init(_ trunk: String, arabic: String? = nil, note: String? = nil, branches: [ArticleBranch]) {
        self.trunk = trunk
        self.arabic = arabic
        self.note = note
        self.branches = branches
    }

    /// Side by side only where the tiles have room for their words: two branches, or three whose
    /// names and notes are short (a long transliterated name in a third of the card broke mid-word,
    /// "Ar-Ru-boobiyyah"). Chosen from the words and the text size, never measured.
    private var spreads: Bool {
        #if os(watchOS)
        return false
        #else
        guard typeSize < .xLarge else { return false }
        switch branches.count {
        case 2: return branches.allSatisfy { $0.name.count <= 22 }
        case 3: return branches.allSatisfy { $0.name.count <= 10 && $0.note.count <= 44 }
        default: return false
        }
        #endif
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 0) {
            plate(accent: accent)

            // One container round the two layouts, chosen from the count and the size.
            ZStack(alignment: .topLeading) {
                if spreads {
                    spread(accent: accent)
                } else {
                    rail(accent: accent)
                }
            }
        }
        .padding(.vertical, WatchMetric.pick(13, watch: 8))
        .padding(.horizontal, WatchMetric.pick(14, watch: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.55))
        .sharesArticleCard(trunk)
        .articleCardMargin()
    }

    private func plate(accent: Color) -> some View {
        VStack(spacing: 3) {
            let trunkText = Text(verbatim: trunk)
                .font(WatchMetric.pick(Font.headline, watch: Font.caption2.weight(.bold)))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            if let arabic, !arabic.isEmpty {
                // The Arabic under the name when the two won't share a line, never shrunk beside it
                // (Abu, 2026-12-10: "it's chopped").
                ArticleNameBesideArabic(gap: 10, centered: true) {
                    trunkText
                } arabic: {
                    Text(verbatim: appearance.tashkeel(arabic))
                        .font(appearance.islamArabicFont(base: WatchMetric.pick(22, watch: 16), relativeTo: .title3))
                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                        .foregroundColor(.white.opacity(0.92))
                }
            } else {
                trunkText
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let note, !note.isEmpty {
                Text(verbatim: note)
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                    .foregroundColor(.white.opacity(0.88))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, WatchMetric.pick(10, watch: 6))
        // Room at both ends for the share button in the corner, so the centred name never runs under it.
        .padding(.horizontal, WatchMetric.pick(32, watch: 8))
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: [accent.opacity(0.95), accent.opacity(0.7)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .accessibilityElement(children: .combine)
        #if os(iOS)
        .overlay(alignment: .topTrailing) {
            ShareChartButton(ink: .white.opacity(0.85)).padding(.top, 8).padding(.trailing, 7)
        }
        #endif
    }

    /// Two or three branches under a crossbar: each cell draws its own piece of the bar (the half
    /// toward a neighbour) and the drop to its tile, so the bar needs no measuring.
    private func spread(accent: Color) -> some View {
        let line = accent.opacity(0.45)
        return VStack(spacing: 0) {
            Rectangle()
                .fill(line)
                .frame(width: 2, height: 12)
                .frame(maxWidth: .infinity)

            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(branches.enumerated()), id: \.offset) { index, branch in
                    VStack(spacing: 0) {
                        ZStack(alignment: .top) {
                            HStack(spacing: 0) {
                                Rectangle().fill(index > 0 ? line : .clear).frame(height: 2)
                                Rectangle().fill(index < branches.count - 1 ? line : .clear).frame(height: 2)
                            }
                            Rectangle().fill(line).frame(width: 2, height: 12)
                        }

                        tile(branch, accent: accent)
                            .padding(.horizontal, 4)
                    }
                }
            }
            // The outer tiles line up with the plate's edges.
            .padding(.horizontal, -4)
        }
    }

    private func tile(_ branch: ArticleBranch, accent: Color) -> some View {
        VStack(spacing: 4) {
            if let arabic = branch.arabic, !arabic.isEmpty {
                // Wraps rather than shrinking: the tiles stand side by side, and one shrunk beside
                // the others read as chopped (Abu, 2026-12-10).
                Text(verbatim: appearance.tashkeel(arabic))
                    .font(appearance.islamArabicFont(base: 21, relativeTo: .title3))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(accent)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(verbatim: branch.name)
                .font(.subheadline.weight(.bold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if !branch.note.isEmpty {
                Text(ArticleMarkdownCache.attributed(branch.note))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(accent.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(accent.opacity(0.22), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    /// Any number of branches down one rail, an elbow to each. The rail is each row's background (see
    /// `ArticleRootCard.meaning`): it runs the row's whole height, however tall the branch's note is.
    private func rail(accent: Color) -> some View {
        let line = accent.opacity(0.45)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(branches.enumerated()), id: \.offset) { index, branch in
                let last = index == branches.count - 1
                // The name and its Arabic on one line, the note under both at the tile's full width:
                // beside a long Arabic phrase the note was squeezed into a narrow column.
                VStack(alignment: .leading, spacing: 3) {
                    let name = Text(verbatim: branch.name)
                        .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2).weight(.bold))
                        .foregroundColor(.primary)
                    if let arabic = branch.arabic, !arabic.isEmpty {
                        // The Arabic under the name when the two won't share a line, never shrunk
                        // beside it (Abu, 2026-12-10: "it's chopped").
                        ArticleNameBesideArabic(gap: 26, firstTextBaseline: true) {
                            name
                        } arabic: {
                            Text(verbatim: appearance.tashkeel(arabic))
                                .font(appearance.islamArabicFont(base: WatchMetric.pick(20, watch: 16), relativeTo: .title3))
                                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                .foregroundColor(accent)
                        }
                    } else {
                        name
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !branch.note.isEmpty {
                        Text(ArticleMarkdownCache.attributed(branch.note))
                            .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, WatchMetric.pick(8, watch: 4))
                .padding(.horizontal, WatchMetric.pick(11, watch: 7))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: WatchMetric.pick(12, watch: 10), style: .continuous).fill(accent.opacity(0.1)))
                .accessibilityElement(children: .combine)
                .padding(.top, WatchMetric.pick(8, watch: 4))
                .padding(.leading, WatchMetric.pick(28, watch: 14))
                .background(alignment: .topLeading) {
                    // Down to this branch's elbow, and on past it to the next.
                    ZStack(alignment: .topLeading) {
                        Rectangle()
                            .fill(line)
                            .frame(width: 2)
                            .frame(maxHeight: last ? WatchMetric.pick(23, watch: 17) : .infinity, alignment: .top)
                        Rectangle()
                            .fill(line)
                            .frame(width: WatchMetric.pick(16, watch: 10), height: 2)
                            .padding(.top, WatchMetric.pick(22, watch: 16))
                    }
                    .padding(.leading, WatchMetric.pick(12, watch: 4))
                }
            }
        }
    }
}

// MARK: - Timeline

/// One event of a timeline: when (a year, an age, a stage), what happened, and a line about it.
struct ArticleMoment: Hashable {
    let when: String
    let title: String
    let detail: String

    init(_ when: String, _ title: String, _ detail: String = "") {
        self.when = when
        self.title = title
        self.detail = detail
    }
}

/// Events in order down a rail, each under its date: a life, a revelation's stages, the steps a
/// compilation took. Unlike `ArticleChainDiagram` (people handing a report on), every stop carries when.
struct ArticleTimelineCard: View {
    @Environment(\.appearance) private var appearance

    let moments: [ArticleMoment]
    var title: String?

    init(_ moments: [ArticleMoment], title: String? = nil) {
        self.moments = moments
        self.title = title
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 0) {
            if let title, !title.isEmpty {
                ArticleCardTitle(text: title, systemImage: "calendar.day.timeline.left", accent: accent)
                    .padding(.bottom, WatchMetric.pick(12, watch: 6))
            }

            #if os(iOS)
            if let ruler = ArticleYearRuler(moments: moments, accent: accent) {
                ruler.padding(.bottom, 14)
            }
            #endif

            ForEach(Array(moments.enumerated()), id: \.offset) { index, moment in
                let last = index == moments.count - 1
                VStack(alignment: .leading, spacing: WatchMetric.pick(3, watch: 1)) {
                    Text(verbatim: moment.when)
                        .font(WatchMetric.pick(Font.caption, watch: Font.footnote).weight(.bold).monospacedDigit())
                        .foregroundColor(accent)
                        .padding(.vertical, WatchMetric.pick(2, watch: 1))
                        .padding(.horizontal, WatchMetric.pick(8, watch: 6))
                        .background(Capsule().fill(accent.opacity(0.14)))

                    Text(ArticleMarkdownCache.attributed(moment.title))
                        .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2).weight(.semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !moment.detail.isEmpty {
                        Text(ArticleMarkdownCache.attributed(moment.detail))
                            .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.bottom, last ? 0 : WatchMetric.pick(14, watch: 8))
                .padding(.leading, WatchMetric.pick(26, watch: 15))
                .frame(maxWidth: .infinity, alignment: .leading)
                // The stop and the rail to the next one, as tall as the moment's own words (see
                // `ArticleRootCard.meaning`).
                .background(alignment: .topLeading) {
                    VStack(spacing: 0) {
                        // The rail fills as it goes: the first stop lightest, the last one full.
                        Circle()
                            .strokeBorder(accent, lineWidth: WatchMetric.pick(3, watch: 2))
                            .background(Circle().fill(accent.opacity(0.15 + 0.85 * Double(index + 1) / Double(max(moments.count, 1)))))
                            .frame(width: WatchMetric.pick(14, watch: 9), height: WatchMetric.pick(14, watch: 9))
                            .padding(.top, 4)
                        if !last {
                            Rectangle()
                                .fill(accent.opacity(0.35))
                                .frame(width: 2)
                                .frame(maxHeight: .infinity)
                        }
                    }
                    .frame(width: WatchMetric.pick(14, watch: 9))
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, WatchMetric.pick(13, watch: 8))
        .padding(.horizontal, WatchMetric.pick(14, watch: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesArticleCard(title ?? "")
        .articleCardMargin()
    }
}

#if os(iOS)
/// A timeline's years on one line, true to scale: how long each stretch between its stops was, which the list
/// under it cannot show. Drawn only when at least three stops, and all but two of them, say a year of one era.
struct ArticleYearRuler: View {
    let years: [Double]
    let era: String
    let accent: Color

    init?(moments: [ArticleMoment], accent: Color) {
        self.accent = accent
        // A story that begins before the common era would start, on this line, at its first CE year.
        guard !moments.contains(where: { $0.when.contains("BCE") }) else { return nil }
        for era in ["AH", "CE"] {
            let years = moments.compactMap { Self.year(in: $0.when, era: era) }
            guard years.count >= 3, years.count >= moments.count - 2, years == years.sorted(), let first = years.first, let last = years.last, last > first else { continue }
            self.years = years
            self.era = era
            return
        }
        return nil
    }

    /// The year a stop says: the digits right before its era ("c. 25 AH", "To 11 AH", "12 AH (633 CE)").
    static func year(in when: String, era: String) -> Double? {
        guard let end = when.range(of: " " + era) else { return nil }
        let digits = when[..<end.lowerBound].reversed().prefix { $0.isASCII && $0.isNumber }
        return Double(String(digits.reversed()))
    }

    var body: some View {
        let first = years.first ?? 0, last = years.last ?? 1
        VStack(spacing: 3) {
            Canvas { context, size in
                let inset: CGFloat = 7, wide = size.width - inset * 2, middle = size.height / 2
                func x(_ year: Double) -> CGFloat { inset + wide * CGFloat((year - first) / (last - first)) }
                context.fill(Path(roundedRect: CGRect(x: inset, y: middle - 2, width: wide, height: 4), cornerRadius: 2),
                             with: .linearGradient(Gradient(colors: [accent.opacity(0.25), accent]), startPoint: CGPoint(x: inset, y: 0), endPoint: CGPoint(x: inset + wide, y: 0)))
                for year in years {
                    let dot = CGRect(x: x(year) - 5.5, y: middle - 5.5, width: 11, height: 11)
                    context.fill(Path(ellipseIn: dot), with: .color(Color(uiColor: .secondarySystemGroupedBackground)))
                    context.stroke(Path(ellipseIn: dot.insetBy(dx: 1.2, dy: 1.2)), with: .color(accent), lineWidth: 2.4)
                }
            }
            .frame(height: 14)
            HStack {
                Text(verbatim: "\(Int(first)) \(era)")
                Spacer(minLength: 6)
                let span = Int(last - first)
                Text(verbatim: span == 1 ? "1 year, to scale" : "\(span) years, to scale").foregroundColor(.secondary)
                Spacer(minLength: 6)
                Text(verbatim: "\(Int(last)) \(era)")
            }
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundColor(accent)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "From \(Int(first)) to \(Int(last)) \(era)"))
    }
}

/// A small count drawn as that many dots, for a table's column of counts (rak'ahs, how many times).
struct ArticleCountDots: View {
    let count: Int
    let accent: Color

    /// The columns whose every cell is a count of ten or less: the ones worth seeing as well as reading.
    static func columns(_ count: Int, rows: [[String]]) -> Set<Int> {
        guard rows.count >= 3 else { return [] }
        return Set((1 ..< max(count, 1)).filter { column in
            rows.allSatisfy { row in column < row.count && (Int(row[column]).map { (1 ... 10).contains($0) } ?? false) }
        })
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0 ..< count, id: \.self) { _ in Circle().fill(accent).frame(width: 6, height: 6) }
        }
        .accessibilityHidden(true)
    }
}
#endif
