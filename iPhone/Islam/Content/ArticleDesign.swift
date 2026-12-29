import SwiftUI

// The article design kit (Abu, 2026-09-29: "add pretty designs all over the place for how-to guides,
// pillars, miracles, prophecies etc so it's not just a blob of text ... big text, fancy design showing
// sahih, da'if").
//
// The Pillars & Beliefs pages, the How-to guides and the signs libraries were built almost entirely
// from one element, a paragraph of body text, with `ScriptureQuote` as the only card. These are the
// other shapes a page needs: a lead that says what the page is in one breath, numbered steps that read
// as steps, bullets with a mark, a closing card, callouts, term cards with the Arabic set large, stat
// tiles, a chain diagram for an isnad, a checklist, a side-by-side comparison, and the scale of hadith
// grades.
//
// Rules every piece keeps:
//   * plain shapes only (no glass, no UIKit): an article carries dozens of them, and the WATCH compiles
//     this file along with every article file that uses it;
//   * the accent and the Arabic faces come from `AppearanceEnvironment`, never from observing
//     `Settings`, the same reason `ScriptureQuoteBody` reads them there;
//   * the words stay in the call site as a plain string literal, so the Ask AI corpus
//     (Scripts/build_islam_corpus.py) reads a step or a lead exactly as it read the `Text` it replaced.

extension String {
    /// Kit text as drawn: a translated page's written-out digits follow the locale (`localizedDigits`),
    /// while an English article keeps its own ("Quran 2:255"). DISPLAY only.
    var articleDisplayDigits: String { isMostlyArabicScript ? localizedDigits : self }
}

// MARK: - Shared ground

/// The card ground every piece here shares with `ScriptureQuoteBody`: the accent falling away corner to
/// corner and a hairline in the same colour. `strength` scales the wash (the lead is the loudest card on
/// a page, a callout the quietest).
struct ArticleCardGround: View {
    let accent: Color
    var strength: Double = 1
    var radius: CGFloat = 16

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape
            .fill(
                LinearGradient(colors: [accent.opacity(0.16 * strength), accent.opacity(0.04 * strength)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .overlay(shape.strokeBorder(accent.opacity(0.2), lineWidth: 1))
    }
}

/// The small tracked capitals over a card ("IN SHORT", "WHY IT IS STRIKING").
struct ArticleEyebrow: View {
    let text: String
    let systemImage: String
    let accent: Color

    var body: some View {
        HStack(spacing: WatchMetric.pick(6, watch: 4)) {
            Image(systemName: systemImage)
            if QuranicInline.isMostlyArabic(text) {
                EitherScriptTitle(text, WatchMetric.pick(.caption, watch: .footnote), weight: .bold)
            } else {
                Text(text.articleDisplayDigits)
                    .tracking(AppLanguage.letterSpacing(WatchMetric.pick(1.1, watch: 0.5)))
            }
        }
        .font(WatchMetric.pick(Font.caption, watch: Font.footnote).weight(.bold))
        .foregroundColor(accent)
        .accessibilityElement(children: .combine)
    }
}

/// The digits or glyph in a filled accent tile, the `AccentIconChip` grammar with text inside.
struct ArticleBadge: View {
    let text: String
    let accent: Color
    var size: CGFloat = 28

    var body: some View {
        Text(text)
            .font(.system(size: size * 0.5, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundColor(.white)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .fill(LinearGradient(colors: [accent.opacity(0.95), accent.opacity(0.7)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
    }
}

extension View {
    /// A card that IS its List row: no row ground behind it, edge to edge with the section cards above
    /// and below, instead of a card framed inside a white row. No separator either: between two
    /// stacked cards (the Dhikr screen's callouts and closing, 2026-10-03) it drew a hairline across
    /// the gap that belonged to neither. On the watch the card takes the place of the native rounded cell:
    /// inside one it was a card in a card, with 18 pt of nothing on each side of the words.
    func articleCardRow() -> some View {
        #if os(iOS)
        self
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
            .listRowSeparator(.hidden)
        #else
        self
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        #endif
    }

    /// `articleCardRow()` for a row that is a card only for some of its data (an article's blocks:
    /// the lead is a card, a paragraph is not). One chain with the values chosen inside it, never
    /// `if isCard { row.articleCardRow() } else { row }`: that branch would make the row one the
    /// List has to build to count (see `OneRow`).
    func articleCardRow(when isCard: Bool) -> some View {
        modifier(ArticleCardRowWhen(isCard: isCard))
    }
}

extension View {
    /// The room between a kit card's edge and its words.
    fileprivate func articleCardPadding(vertical: CGFloat = 12) -> some View {
        padding(.vertical, WatchMetric.pick(vertical, watch: 6))
            .padding(.horizontal, WatchMetric.pick(14, watch: 8))
    }

    /// The air a kit card keeps above and below itself in its row. On the watch the card is the row
    /// itself (`articleCardRow`), and the rows already stand apart.
    func articleCardMargin(_ phone: CGFloat = 3) -> some View {
        #if os(watchOS)
        articleCardRow()
        #else
        padding(.vertical, phone)
        #endif
    }
}

/// See `articleCardRow(when:)`.
private struct ArticleCardRowWhen: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(\.skyPageFill) private var skyPageFill

    let isCard: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            // Not a card: what the List-wide `themedListRowBackground()` gives a row. A row's own
            // background wins over the List-wide one, so a bare nil would wipe the theme's.
            .listRowBackground(isCard ? AnyView(Color.clear) : (skyPageFill ? AnyView(SkyPageCard()) : appearance.themeRowBackground.map { AnyView($0) }))
            .listRowInsets(isCard ? EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0) : nil)
            .listRowSeparator(isCard ? .hidden : .automatic)
        #else
        content
            // nil is the native rounded cell and its own insets.
            .listRowBackground(isCard ? Color.clear : nil)
            .listRowInsets(isCard ? EdgeInsets() : nil)
        #endif
    }
}

// MARK: - Paragraph

/// A paragraph of article prose the reader can drag-select (Abu, 2026-10-19: "make it where I can select
/// text in list for pillars and beliefs, how to guides, miracles of quran, etc"). The `Text(verbatim:)`
/// and `Text(articleMarkdown:)` rows every article page is built from, and the words inside the kit's
/// cards, all draw through this. On iOS it is a read-only text view (`SelectableAttributedProse`,
/// Helpers/UI/SelectableText.swift), so any run of a passage can be highlighted and copied rather than
/// the whole-block "Copy" that is all the List's `.textSelection` can offer. On the watch it is the
/// `Text` it always was.
///
/// The words stay in the call site as the same literal: the corpus builder reads
/// `ArticleParagraph(verbatim: "...")` and `ArticleParagraph(articleMarkdown: "...")` exactly as it read
/// the `Text` forms (Scripts/build_islam_corpus.py, TEXT_RE). Markdown prose keeps its **bold** terms.
/// Islam Settings' Highlight Allah (`Text.islamHighlighted`) is applied exactly where it was before: the
/// kit's cards drew their verbatim text through `Text.islamText` and still do (`highlightsAllah`); a
/// page's plain paragraph was a bare `Text(verbatim:)` and stays unpainted.
struct ArticleParagraph: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let markdown: Bool
    var textStyle: Font.TextStyle = .body
    var weight: Font.Weight = .regular
    var secondary: Bool = false
    /// Verbatim text with the name of Allah painted when the setting is on (markdown never is).
    var highlightsAllah: Bool = false

    /// Plain prose, drawn as written.
    init(verbatim text: String, textStyle: Font.TextStyle = .body, weight: Font.Weight = .regular,
         secondary: Bool = false, highlightsAllah: Bool = false) {
        self.init(text, markdown: false, textStyle: textStyle, weight: weight, secondary: secondary,
                  highlightsAllah: highlightsAllah)
    }

    /// Prose with inline **bold** terms.
    init(articleMarkdown text: String, textStyle: Font.TextStyle = .body, weight: Font.Weight = .regular,
         secondary: Bool = false) {
        self.init(text, markdown: true, textStyle: textStyle, weight: weight, secondary: secondary)
    }

    /// The kit's own cards, which already know which form they hold; their verbatim text is highlighted.
    init(_ text: String, markdown: Bool, textStyle: Font.TextStyle = .body, weight: Font.Weight = .regular,
         secondary: Bool = false, highlightsAllah: Bool = true) {
        self.text = text
        self.markdown = markdown
        self.textStyle = textStyle
        self.weight = weight
        self.secondary = secondary
        self.highlightsAllah = highlightsAllah
    }

    var body: some View {
        #if os(iOS)
        // 4 pt reproduces the `Text` line pitch (measured 2026-10-19 on the Shahadah page: SwiftUI
        // sets body at 24.0 pt a line and the title3 lead at 28.0 pt; the text view's own line height
        // is 20.3 / 23.9, so the same 4 pt lands within 0.3 pt of both and page heights do not move).
        // The ayahs and hadiths the paragraph cites open in their tabs (`ScriptureCitations`): a
        // tap opens one, a long press offers its link too. A paragraph that cites nothing is drawn
        // as it always was, with no link handling at all.
        let base = attributed
        let linked = ScriptureCitations.linked(base, accent: appearance.accent)
        SelectableAttributedProse(
            attributed: linked ?? base,
            textStyle: Self.uiTextStyle(textStyle),
            weight: Self.uiWeight(weight),
            secondary: secondary,
            lineSpacing: 4,
            onLink: linked == nil ? nil : { url in ScriptureCitations.open(url) },
            linkMenu: linked == nil ? nil : { url in ScriptureCitations.menu(for: url) },
            arabicInline: true
        )
        #else
        let drawn = attributed
        QuotedArabicText(String(drawn.characters), marked: drawn, Self.watchTextStyle(textStyle), weight: weight)
            .foregroundColor(secondary ? .secondary : .primary)
        .lineLimit(nil)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        #endif
    }

    private var shown: String {
        appearance.proseTashkeel(text.articleDisplayDigits)
    }

    #if os(watchOS)
    /// The kit's sizes on the wrist: prose at 14 to 15 pt, about 28 letters to a line, where the
    /// phone's body size left 20 and a paragraph took two screens.
    private static func watchTextStyle(_ style: Font.TextStyle) -> Font.TextStyle {
        switch style {
        case .largeTitle, .title, .title2, .title3: return .caption
        case .subheadline, .footnote, .caption, .caption2: return .footnote
        default: return .caption2
        }
    }
    #endif

    private var attributed: AttributedString {
        let drawn = shown
        if markdown { return ArticleMarkdownCache.attributed(drawn) }
        if highlightsAllah,
           let painted = Text.islamHighlighted(drawn, highlightAllah: appearance.highlightAllahIslam) {
            return painted
        }
        return AttributedString(drawn)
    }

    #if os(iOS)
    private static func uiTextStyle(_ style: Font.TextStyle) -> UIFont.TextStyle {
        switch style {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .callout: return .callout
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        default: return .body
        }
    }

    private static func uiWeight(_ weight: Font.Weight) -> UIFont.Weight {
        switch weight {
        case .ultraLight: return .ultraLight
        case .thin: return .thin
        case .light: return .light
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        case .black: return .black
        default: return .regular
        }
    }
    #endif
}

// MARK: - Arabic

/// A passage of Arabic that is neither an ayah nor a narration: the words of the adhan and the iqamah,
/// the takbir, the shahadah. Set as a narration's Arabic is in a `ScriptureQuote` (the Islam tab's face,
/// the accent, trailing, the name of Allah painted when that is on), so every Arabic an article shows
/// reads as one thing (Abu, 2026-10-26: "Arabic text like that maybe should be written the same way as
/// Quran and Hadith with the different font and size and color and everything"). Not the mushaf face:
/// these words are not Quran. The corpus builder reads it as prose (`TEXT_RE` in
/// Scripts/build_islam_corpus.py), as it read the plain `Text` rows these replaced.
struct ArticleArabic: View {
    @Environment(\.appearance) private var appearance

    let text: String

    init(verbatim text: String) { self.text = text }

    var body: some View {
        Text.islamText(appearance.tashkeel(text).decomposingAlefMadda, highlightAllah: appearance.highlightAllahIslam)
            .font(appearance.islamArabicFont(base: WatchMetric.pick(24, watch: 19), relativeTo: .title2))
            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            .lineSpacing(WatchMetric.pick(6, watch: 2))
            .foregroundColor(appearance.accent)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.vertical, 2)
    }
}

// MARK: - Lead

/// The page's opening card: its "In short:" sentence set large, under a small IN SHORT label. Replaces
/// the SUMMARY section's plain paragraph on every article, so each page opens on the one thing to
/// remember before the detail starts. "In short:" is lifted off the front for the eye only; the
/// string itself (and so the corpus and the copy menu) keeps it.
struct ArticleLead: View {
    @Environment(\.appearance) private var appearance

    let text: String
    var markdown: Bool = false
    /// The small label over the lead. The Islam tab is not translated yet, so its pages keep the English
    /// literal; a translated screen (the hadith history) passes its own `String(localized: "IN SHORT")`.
    var eyebrow: String = "IN SHORT"

    init(_ text: String, eyebrow: String = "IN SHORT") {
        self.text = text
        self.eyebrow = eyebrow
    }

    /// A lead with inline **bold** terms, the way some SUMMARY paragraphs were written.
    init(articleMarkdown text: String) {
        self.text = text
        self.markdown = true
    }

    private var display: String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["In short:", "In short,"] where trimmed.hasPrefix(prefix) {
            let rest = trimmed.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
            guard let first = rest.first else { return trimmed }
            return first.uppercased() + rest.dropFirst()
        }
        return trimmed
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: WatchMetric.pick(8, watch: 2)) {
            ArticleEyebrow(text: eyebrow, systemImage: "sparkle", accent: accent)

            // A long lead at title size filled the screen; past ~240 characters it reads at body size.
            ArticleParagraph(display, markdown: markdown,
                             textStyle: display.count > 240 ? .body : .title3, weight: .medium)
        }
        .padding(.vertical, WatchMetric.pick(14, watch: 8))
        .padding(.horizontal, WatchMetric.pick(15, watch: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ArticleCardGround(accent: accent, strength: 1.25, radius: 18)
                .overlay(
                    Image(systemName: "sparkles")
                        .font(.system(size: WatchMetric.pick(58, watch: 36), weight: .bold))
                        .foregroundColor(accent.opacity(0.07))
                        .offset(x: 8, y: 12),
                    alignment: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        )
        .padding(.vertical, WatchMetric.pick(3, watch: 0))
        .articleCardRow()
    }
}

// MARK: - Steps and bullets

/// One numbered step of a how-to: the number in an accent tile, the step beside it. Takes the step as
/// the page always wrote it ("3. Wash both **hands** ..."), so the number stays in the words the corpus
/// reads and only the eye sees it lifted into the tile. A string with no leading number draws as a
/// bullet.
struct ArticleStep: View {
    @Environment(\.appearance) private var appearance

    let source: String
    let markdown: Bool

    /// A step with inline **bold** terms.
    init(_ markdown: String) {
        self.source = markdown
        self.markdown = true
    }

    /// A plain step, drawn verbatim.
    init(verbatim: String) {
        self.source = verbatim
        self.markdown = false
    }

    /// "12. Rest of it" -> ("12", "Rest of it").
    static func split(_ text: String) -> (number: String?, body: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        var digits = ""
        var index = trimmed.startIndex
        while index < trimmed.endIndex, trimmed[index].isNumber, digits.count < 3 {
            digits.append(trimmed[index])
            index = trimmed.index(after: index)
        }
        guard !digits.isEmpty, index < trimmed.endIndex, trimmed[index] == "." || trimmed[index] == ")" else {
            return (nil, trimmed)
        }
        let rest = trimmed[trimmed.index(after: index)...].trimmingCharacters(in: .whitespaces)
        return (digits, rest)
    }

    var body: some View {
        let parts = Self.split(source)
        if let number = parts.number {
            HStack(alignment: .top, spacing: WatchMetric.pick(12, watch: 7)) {
                ArticleBadge(text: source.isMostlyArabicScript ? number.localizedDigits : number,
                             accent: appearance.accent, size: WatchMetric.pick(28, watch: 18))
                    .padding(.top, WatchMetric.pick(1, watch: 0))
                    .accessibilityLabel("Step \(number)")

                ArticleProse(text: parts.body, markdown: markdown)
            }
            .padding(.vertical, WatchMetric.pick(3, watch: 0))
        } else {
            ArticleBullet(source: source, markdown: markdown)
        }
    }
}

/// One bullet: an accent mark in place of the "•" the pages typed, the text beside it.
struct ArticleBullet: View {
    @Environment(\.appearance) private var appearance

    let source: String
    let markdown: Bool

    init(_ markdown: String) {
        self.init(source: markdown, markdown: true)
    }

    init(verbatim: String) {
        self.init(source: verbatim, markdown: false)
    }

    fileprivate init(source: String, markdown: Bool) {
        self.source = source
        self.markdown = markdown
    }

    private var bodyText: String {
        var trimmed = source.trimmingCharacters(in: .whitespaces)
        for mark in ["•", "- ", "–"] where trimmed.hasPrefix(mark) {
            trimmed = String(trimmed.dropFirst(mark.count)).trimmingCharacters(in: .whitespaces)
            break
        }
        return trimmed
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: WatchMetric.pick(10, watch: 5)) {
            Text("\u{25C6}")
                .font(WatchMetric.pick(Font.caption2, watch: Font.system(size: 8)))
                .foregroundColor(appearance.accent)
                .accessibilityHidden(true)

            ArticleProse(text: bodyText, markdown: markdown)
        }
        .padding(.vertical, 1)
    }
}

/// Body prose, markdown or verbatim, with Islam Settings' Highlight Allah applied to the verbatim form
/// (`Text.islamText`), the way the rest of an article's text reads.
private struct ArticleProse: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let markdown: Bool

    var body: some View {
        ArticleParagraph(text, markdown: markdown)
    }
}

// MARK: - Closing and callouts

/// The IN SUMMARY paragraph as the page's closing card: a seal, and the sentence set a little heavier
/// than the prose above it.
struct ArticleClosing: View {
    @Environment(\.appearance) private var appearance

    let text: String
    var markdown: Bool = false

    init(_ text: String) {
        self.text = text
    }

    init(articleMarkdown text: String) {
        self.text = text
        self.markdown = true
    }

    var body: some View {
        let accent = appearance.accent
        HStack(alignment: .top, spacing: WatchMetric.pick(12, watch: 6)) {
            Image(systemName: "checkmark.seal.fill")
                .font(WatchMetric.pick(Font.title3, watch: Font.caption2))
                .foregroundColor(accent)
                .accessibilityHidden(true)

            ArticleParagraph(text, markdown: markdown, weight: .medium)
        }
        .articleCardPadding()
        .background(ArticleCardGround(accent: accent, strength: 0.8))
        .articleCardMargin()
    }
}

/// A point the page wants remembered, set apart: an icon tile, a title, and the text under it. Used for
/// "Why it is striking" on the prophecies, the key idea of a section, a caution.
struct ArticleCallout: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let title: String
    let systemImage: String
    /// Several paragraphs of one callout, drawn as one card (the signs libraries' "WHY IT IS STRIKING"
    /// sections are one to three paragraphs). `text` is the first of them.
    var more: [String] = []
    var markdown: Bool = true
    /// Each paragraph behind the bullet mark (`init(bullets:)`): a card of short quoted lines.
    var bulleted: Bool = false

    init(_ text: String, title: String, systemImage: String = "lightbulb.fill") {
        self.text = text
        self.title = title
        self.systemImage = systemImage
    }

    init(paragraphs: [String], title: String, systemImage: String, markdown: Bool = false) {
        self.text = paragraphs.first ?? ""
        self.more = Array(paragraphs.dropFirst())
        self.title = title
        self.systemImage = systemImage
        self.markdown = markdown
    }

    /// Short lines under one title, each with the bullet mark: the "Quranic Reminders" and
    /// "Prophetic Guidance" cards of the Dhikr and Dua screens (2026-10-03), one ayah or hadith a line.
    init(bullets: [String], title: String, systemImage: String, markdown: Bool = false) {
        self.init(paragraphs: bullets, title: title, systemImage: systemImage, markdown: markdown)
        self.bulleted = true
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: WatchMetric.pick(8, watch: 3)) {
            HStack(spacing: WatchMetric.pick(10, watch: 6)) {
                AccentIconChip(systemImage: systemImage, size: WatchMetric.pick(26, watch: 18))

                QuotedArabicText(title.articleDisplayDigits, WatchMetric.pick(.subheadline, watch: .caption2), weight: .bold)
                    .foregroundColor(accent)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(Array(([text] + more).enumerated()), id: \.offset) { _, paragraph in
                if bulleted {
                    ArticleBullet(source: paragraph, markdown: markdown)
                } else {
                    ArticleProse(text: paragraph, markdown: markdown)
                }
            }
        }
        .articleCardPadding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.7))
        .articleCardMargin()
    }
}

// MARK: - Etymology

/// Where a word comes from, the way the Dhikr and Dua screens open their ETYMOLOGY section
/// (2026-10-03): the word in English and set large in Arabic, its three root letters in a chip, the
/// root's core meaning, and what the word has come to mean.
struct ArticleEtymologyCard: View {
    @Environment(\.appearance) private var appearance

    let word: String
    let arabic: String
    /// The root letters spaced apart ("ذ ك ر") and their Latin spelling ("dh-k-r").
    let root: String
    let rootLatin: String
    /// The root's core meaning ("to remember, to mention, to be mindful").
    let coreMeaning: String
    let text: String

    init(_ word: String, arabic: String, root: String, rootLatin: String, coreMeaning: String, text: String) {
        self.word = word
        self.arabic = arabic
        self.root = root
        self.rootLatin = rootLatin
        self.coreMeaning = coreMeaning
        self.text = text
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: WatchMetric.pick(10, watch: 4)) {
            ArticleNameBesideArabic(gap: WatchMetric.pick(32, watch: 8)) {
                Text(word)
                    .font(WatchMetric.pick(Font.title3, watch: Font.caption).weight(.bold))
                    .foregroundColor(.primary)
            } arabic: {
                Text.islamArabic(arabic, highlightAllah: appearance.highlightAllahIslam)
                    .font(appearance.islamArabicFont(base: WatchMetric.pick(34, watch: 22), relativeTo: .title))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(accent)
            }

            HStack(spacing: 8) {
                Text("ROOT")
                    .font(.caption2.weight(.bold))
                    .tracking(AppLanguage.letterSpacing(1.1))
                    .foregroundColor(accent)

                Text(root)
                    .font(appearance.islamArabicFont(base: WatchMetric.pick(18, watch: 14), relativeTo: .subheadline))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(.primary)

                Text(rootLatin)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 10)
            .background(ChipShape(.caption).fill(accent.opacity(0.12)))
            .accessibilityElement(children: .combine)

            Text(coreMeaning)
                .font(WatchMetric.pick(Font.headline, watch: Font.caption2.weight(.semibold)))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)

            ArticleParagraph(verbatim: text, textStyle: .subheadline, secondary: true, highlightsAllah: true)
        }
        .padding(.vertical, WatchMetric.pick(14, watch: 8))
        .padding(.horizontal, WatchMetric.pick(15, watch: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ArticleCardGround(accent: accent, strength: 1.1, radius: 18)
                .overlay(
                    Image(systemName: "character.book.closed.fill")
                        .font(.system(size: WatchMetric.pick(58, watch: 36), weight: .bold))
                        .foregroundColor(accent.opacity(0.06))
                        .offset(x: 8, y: 12),
                    alignment: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        )
        .padding(.vertical, WatchMetric.pick(3, watch: 0))
        .articleCardRow()
    }
}

/// A name with its Arabic at the card's far edge while the two fit one line at full size, and the
/// Arabic on a line of its own under it, trailing, when they don't: the term card's rule
/// (`ArticleTermCard`). Shrunk beside the name instead, each card's Arabic came out a size of its own
/// and still cut at the largest sizes (Abu, 2026-12-10: "it's chopped"). A `Layout`, not a
/// `ViewThatFits`, because these cards are List rows, where a `ViewThatFits` answers its taller form
/// and draws the shorter. `name` and `arabic` are one view each; the name is measured unwrapped.
/// The watch takes the same rule (`BesideOrBelow`): on one line it broke the name mid-word beside the
/// Arabic ("Improv-ing").
struct ArticleNameBesideArabic<Name: View, Arabic: View>: View {
    /// The least room between the name and the Arabic on one line: the `HStack` spacing on both sides
    /// of the `Spacer` it replaced, and the spacer's own minimum.
    var gap: CGFloat = 28
    /// On one line, the two sit on their first baselines rather than centred.
    var firstTextBaseline = false
    /// The two as one centred group (a plate's title), `gap` apart, and centred one over the other
    /// when stacked, rather than at the two edges.
    var centered = false
    @ViewBuilder let name: () -> Name
    @ViewBuilder let arabic: () -> Arabic

    var body: some View {
        #if os(iOS)
        if #available(iOS 16.0, *) {
            NameBesideArabicLayout(gap: gap, firstTextBaseline: firstTextBaseline, centered: centered) {
                name()
                arabic()
                    .multilineTextAlignment(centered ? .center : .trailing)
            }
        } else {
            oneLine
        }
        #else
        if centered {
            oneLine
        } else {
            BesideOrBelow(spacing: 6, lineSpacing: 0) {
                name()
            } value: {
                arabic()
            }
        }
        #endif
    }

    /// The line before iOS 16, and the watch's centred title, as it always was.
    private var oneLine: some View {
        HStack(alignment: firstTextBaseline ? .firstTextBaseline : .center, spacing: centered ? gap : 0) {
            name()
            if !centered {
                Spacer(minLength: gap)
            }
            arabic()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}

/// A lesson's title in a course's list, with its Arabic name across from it, or under it when the line has no
/// room for both. The two lists and the test squeezed the Arabic to a speck beside a long title, or to "..."
/// (Abu, 2026-12-15: "fits perfectly").
struct LessonTitleLine: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let arabic: String
    let tint: Color

    var body: some View {
        if arabic.isEmpty || arabic == title {
            name.frame(maxWidth: .infinity, alignment: .leading)
        } else {
            ArticleNameBesideArabic(gap: 12, firstTextBaseline: true) {
                name
            } arabic: {
                Text(appearance.tashkeel(arabic))
                    .font(appearance.islamArabicFont(base: 15, relativeTo: .subheadline))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(tint)
                    // What the face's tall line box leaves over the title's.
                    .padding(.vertical, appearance.islamUsesCustomArabicFace ? -3 : 0)
                    .accessibilityHidden(true)
            }
        }
    }

    /// A title can quote the letter it teaches ("The Lam of \u{0627}\u{0644}").
    private var name: some View {
        QuotedArabicText(title, .subheadline, weight: .semibold)
            .foregroundColor(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// Arabic at a row's far edge beside words that wrap round it (a name over its meaning): whole, at
    /// its own size, where it used to shrink to a size of its own row by row (Abu, 2026-12-10: "it's
    /// chopped"). The watch keeps the shrink: beside it there the words would have no room left.
    @ViewBuilder
    func wholeArabicBesideWords() -> some View {
        #if os(watchOS)
        lineLimit(1).minimumScaleFactor(0.6)
        #else
        lineLimit(1).fixedSize()
        #endif
    }
}

#if os(iOS)
/// `ArticleNameBesideArabic`'s two pieces: subview 0 the name, subview 1 the Arabic. One size for one
/// width, so a List row measures the form it draws.
@available(iOS 16.0, *)
struct NameBesideArabicLayout: Layout {
    var gap: CGFloat
    var firstTextBaseline = false
    var centered = false
    var lineSpacing: CGFloat = 4

    /// Whether both fit one line of `width` at their full, unwrapped size.
    private func fitsBeside(_ subviews: Subviews, width: CGFloat?) -> Bool {
        guard let width, width.isFinite else { return true }
        let name = subviews[0].sizeThatFits(.unspecified).width
        let arabic = subviews[1].sizeThatFits(.unspecified).width
        return name + gap + arabic <= width + 0.5
    }

    /// Each piece's top on one line, measured from the line's top, and the line's height.
    private func line(_ subviews: Subviews) -> (name: CGFloat, arabic: CGFloat, height: CGFloat) {
        let name = subviews[0].dimensions(in: .unspecified)
        let arabic = subviews[1].dimensions(in: .unspecified)
        guard firstTextBaseline else {
            let height = max(name.height, arabic.height)
            return ((height - name.height) / 2, (height - arabic.height) / 2, height)
        }
        let nameAscent = name[VerticalAlignment.firstTextBaseline]
        let arabicAscent = arabic[VerticalAlignment.firstTextBaseline]
        let ascent = max(nameAscent, arabicAscent)
        let descent = max(name.height - nameAscent, arabic.height - arabicAscent)
        return (ascent - nameAscent, ascent - arabicAscent, ascent + descent)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else {
            return subviews.first?.sizeThatFits(proposal) ?? .zero
        }
        if fitsBeside(subviews, width: proposal.width) {
            let name = subviews[0].sizeThatFits(.unspecified)
            let arabic = subviews[1].sizeThatFits(.unspecified)
            return CGSize(width: proposal.width ?? (name.width + gap + arabic.width), height: line(subviews).height)
        }
        let column = ProposedViewSize(width: proposal.width, height: nil)
        let name = subviews[0].sizeThatFits(column)
        let arabic = subviews[1].sizeThatFits(column)
        return CGSize(width: proposal.width ?? max(name.width, arabic.width),
                      height: name.height + lineSpacing + arabic.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else {
            subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: proposal)
            return
        }
        if fitsBeside(subviews, width: bounds.width) {
            let tops = line(subviews)
            if centered {
                let name = subviews[0].sizeThatFits(.unspecified).width
                let arabic = subviews[1].sizeThatFits(.unspecified).width
                let start = bounds.midX - (name + gap + arabic) / 2
                subviews[0].place(at: CGPoint(x: start, y: bounds.minY + tops.name), anchor: .topLeading,
                                  proposal: .unspecified)
                subviews[1].place(at: CGPoint(x: start + name + gap, y: bounds.minY + tops.arabic),
                                  anchor: .topLeading, proposal: .unspecified)
            } else {
                subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY + tops.name), anchor: .topLeading,
                                  proposal: .unspecified)
                subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.minY + tops.arabic), anchor: .topTrailing,
                                  proposal: .unspecified)
            }
        } else {
            let column = ProposedViewSize(width: bounds.width, height: nil)
            let name = subviews[0].sizeThatFits(column)
            let below = bounds.minY + name.height + lineSpacing
            if centered {
                subviews[0].place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: column)
                subviews[1].place(at: CGPoint(x: bounds.midX, y: below), anchor: .top, proposal: column)
            } else {
                subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading, proposal: column)
                subviews[1].place(at: CGPoint(x: bounds.maxX, y: below), anchor: .topTrailing, proposal: column)
            }
        }
    }
}
#endif

// MARK: - Fitting columns

/// Equal columns, `columns` at most and as many as the widest cell's ideal width allows: a grid of
/// figures that goes to fewer columns when one would not fit its column, instead of each figure
/// shrinking to a size of its own (Abu, 2026-12-10: "it's chopped"). A `Layout` (one size for one
/// width), so it is safe as a List row, where a `ViewThatFits` answers its taller form. A cell's ideal
/// width is the part that must not be squeezed: give text that may wrap no ideal width of its own
/// (`frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)`).
struct FittingColumnsGrid<Content: View>: View {
    let columns: Int
    var spacing: CGFloat = 10
    var alignment: VerticalAlignment = .center
    @ViewBuilder let content: () -> Content

    var body: some View {
        // One view by its type, as a List row must be (`OneRow`).
        OneRow {
            if #available(iOS 16.0, watchOS 9.0, *) {
                FittingColumnsLayout(columns: columns, spacing: spacing, alignment: alignment) { content() }
            } else {
                SummaryTileGrid(columns: columns, spacing: spacing, alignment: alignment) { content() }
            }
        }
    }
}

/// `FittingColumnsGrid`'s layout: `EqualColumnsLayout` at the most columns that fit.
@available(iOS 16.0, watchOS 9.0, *)
struct FittingColumnsLayout: Layout {
    let columns: Int
    let spacing: CGFloat
    let alignment: VerticalAlignment

    private func grid(_ width: CGFloat?, _ subviews: Subviews) -> EqualColumnsLayout {
        var count = max(columns, 1)
        if let width, width.isFinite, count > 1 {
            let widest = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
            while count > 1, widest * CGFloat(count) + spacing * CGFloat(count - 1) > width + 0.5 {
                count -= 1
            }
        }
        return EqualColumnsLayout(columns: count, spacing: spacing, alignment: alignment)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let layout = grid(proposal.width, subviews)
        var inner = layout.makeCache(subviews: subviews)
        return layout.sizeThatFits(proposal: proposal, subviews: subviews, cache: &inner)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let layout = grid(bounds.width, subviews)
        var inner = layout.makeCache(subviews: subviews)
        layout.placeSubviews(in: bounds, proposal: proposal, subviews: subviews, cache: &inner)
    }
}

// MARK: - Terms

/// A term with its Arabic set large, the way a teacher writes a word on the board before explaining it:
/// the English name, the Arabic, and the meaning under them.
struct ArticleTermCard: View {
    @Environment(\.appearance) private var appearance

    let term: String
    let arabic: String
    let meaning: String

    init(_ term: String, arabic: String, meaning: String) {
        self.term = term
        self.arabic = arabic
        self.meaning = meaning
    }

    /// A word sits beside its term on one line; a phrase (three words or more, a dua's clause) takes
    /// its own line under the term, where it can wrap, instead of shrinking and then truncating.
    private var isPhrase: Bool {
        arabic.split(whereSeparator: \.isWhitespace).count > 2
    }

    var body: some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(6, watch: 1)) {
            if isPhrase {
                stacked
            } else {
                // A word sits beside its term while both fit on one line. When they do not ("Lemma
                // (dictionary word)" beside المَدْخَل المُعْجَمِيّ), the term wrapped to two lines and the
                // Arabic shrank beside it, a card unlike its neighbours (Abu's screenshot, 2026-12-08):
                // the word takes its own line instead, as a phrase does.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: WatchMetric.pick(12, watch: 0)) {
                        title
                            .fixedSize()
                        Spacer(minLength: 8)
                        Text.islamArabic(arabic, highlightAllah: appearance.highlightAllahIslam)
                            .font(appearance.islamArabicFont(base: WatchMetric.pick(30, watch: 19), relativeTo: .title))
                            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                            .foregroundColor(appearance.accent)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    stacked
                }
            }

            ArticleParagraph(articleMarkdown: meaning, textStyle: .subheadline, secondary: true)
        }
        .articleCardPadding(vertical: 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: appearance.accent, strength: 0.6))
        .articleCardMargin(2)
    }

    private var title: some View {
        QuotedArabicText(term.articleDisplayDigits, WatchMetric.pick(.headline, watch: .caption2), weight: .semibold)
            .foregroundColor(.primary)
    }

    /// The term, then its Arabic on a line of its own, where it can wrap.
    private var stacked: some View {
        VStack(alignment: .leading, spacing: WatchMetric.pick(6, watch: 1)) {
            title
                .fixedSize(horizontal: false, vertical: true)

            Text.islamArabic(arabic, highlightAllah: appearance.highlightAllahIslam)
                .font(appearance.islamArabicFont(base: WatchMetric.pick(26, watch: 19), relativeTo: .title2))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .foregroundColor(appearance.accent)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.vertical, 2)
        }
    }
}

// MARK: - Stats

struct ArticleStat: Hashable {
    let value: String
    let label: String

    init(_ value: String, _ label: String) {
        self.value = value
        self.label = label
    }
}

/// Numbers worth seeing at a glance, as tiles: the figure large in the accent, what it counts under it.
struct ArticleStatGrid: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let stats: [ArticleStat]

    init(_ stats: [ArticleStat]) {
        self.stats = stats
    }

    #if os(watchOS)
    /// A line a figure: three tiles across broke "prayers every day" into pieces of words.
    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 3) {
            ForEach(stats, id: \.self) { stat in
                GridRow {
                    Text(stat.value)
                        .font(.system(.body, design: .rounded).weight(.bold))
                        .foregroundColor(appearance.accent)
                        .fixedSize()
                    Text(stat.label)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 3)
    }
    #else
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : (stats.count == 3 ? 3 : 2)
        return Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: count)
    }

    var body: some View {
        let accent = appearance.accent
        // Not lazy (`EqualColumnsLayout`): a lazy grid in a List row can answer a different height on
        // each self-sizing pass, which iOS 26 traps on. `.top`: the columns' own alignment. Fewer
        // columns where a figure would not fit its own, never one figure shrunk beside the others
        // (Abu, 2026-12-10: "it's chopped").
        FittingColumnsGrid(columns: columns.count, spacing: 8, alignment: .top) {
            ForEach(stats, id: \.self) { stat in
                VStack(alignment: .leading, spacing: 3) {
                    Text(stat.value)
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .foregroundColor(accent)
                        .lineLimit(1)

                    Text(stat.label)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        // No ideal width of its own: the label wraps to its column, so how many
                        // columns fit is the figures' question alone.
                        .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 11)
                // As tall as the row: a label that wraps to more lines makes every tile beside it grow too.
                .frame(maxWidth: .infinity, minHeight: 72, maxHeight: .infinity, alignment: .topLeading)
                .background(ArticleCardGround(accent: accent, strength: 0.55, radius: 14))
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 4)
    }
    #endif
}

// MARK: - Chains

struct ArticleChainLink: Hashable {
    let name: String
    let detail: String

    init(_ name: String, _ detail: String = "") {
        self.name = name
        self.detail = detail
    }
}

/// A chain drawn as a chain: one node per link, joined by a rail, top to bottom. An isnad reads from
/// the collector down to the Prophet (peace and blessings be upon him), so the last node carries the
/// seal.
struct ArticleChainDiagram: View {
    @Environment(\.appearance) private var appearance

    let links: [ArticleChainLink]
    var caption: String?

    init(_ links: [ArticleChainLink], caption: String? = nil) {
        self.links = links
        self.caption = caption
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 0) {
            if let caption {
                Text(caption)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
                    .padding(.bottom, 10)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(Array(links.enumerated()), id: \.offset) { index, link in
                let last = index == links.count - 1
                HStack(alignment: .top, spacing: WatchMetric.pick(12, watch: 6)) {
                    VStack(spacing: 0) {
                        ZStack {
                            Circle()
                                .fill(last ? accent : accent.opacity(0.18))
                                .frame(width: 22, height: 22)
                            if last {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                            } else {
                                Circle()
                                    .fill(accent)
                                    .frame(width: 8, height: 8)
                            }
                        }
                        if !last {
                            Rectangle()
                                .fill(accent.opacity(0.35))
                                .frame(width: 2)
                                .frame(minHeight: 18, maxHeight: .infinity)
                        }
                    }
                    .frame(width: 22)

                    VStack(alignment: .leading, spacing: 1) {
                        QuotedArabicText(link.name, WatchMetric.pick(.subheadline, watch: .caption2), weight: last ? .bold : .semibold)
                            .foregroundColor(last ? accent : .primary)
                            .fixedSize(horizontal: false, vertical: true)

                        if !link.detail.isEmpty {
                            QuotedArabicText(link.detail, WatchMetric.pick(.caption, watch: .footnote))
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 1)
                    .padding(.bottom, last ? 0 : WatchMetric.pick(10, watch: 5))

                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .articleCardPadding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .articleCardMargin()
    }
}

// MARK: - Checklist

/// A short list set as one card with a heading: the questions a critic has to answer, the conditions
/// of a sound hadith, the things that break wudhu. Each line leads with the card's own mark.
struct ArticleChecklist: View {
    @Environment(\.appearance) private var appearance

    let items: [String]
    let title: String
    let systemImage: String

    init(_ items: [String], title: String, systemImage: String = "checkmark.circle.fill") {
        self.items = items
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: WatchMetric.pick(9, watch: 4)) {
            QuotedArabicText(title.articleDisplayDigits, WatchMetric.pick(.subheadline, watch: .caption2), weight: .bold)
                .foregroundColor(accent)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: WatchMetric.pick(10, watch: 5)) {
                    Image(systemName: systemImage)
                        .font(WatchMetric.pick(Font.subheadline, watch: Font.footnote))
                        .foregroundColor(accent)
                        .accessibilityHidden(true)

                    ArticleParagraph(articleMarkdown: item)
                }
            }
        }
        .articleCardPadding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.6))
        .articleCardMargin()
    }
}

// MARK: - Side by side

/// Two things set side by side: two spellings of one word in two riwayat, the Bible's word beside the
/// Quran's. Each side has a label, an optional large Arabic line, and a caption.
struct ArticleVersus: View {
    struct Side: Hashable {
        let label: String
        var arabic: String? = nil
        let caption: String

        init(_ label: String, arabic: String? = nil, caption: String) {
            self.label = label
            self.arabic = arabic
            self.caption = caption
        }
    }

    /// The side that is right where the other is wrong.
    enum Correct: Hashable { case left, right }

    @Environment(\.appearance) private var appearance

    let left: Side
    let right: Side
    /// The Arabic is Quran text (set in the Quran face) rather than a term (the Islam face).
    var quranic: Bool = true
    /// Only a pair of right and wrong tints a side: a falsehood beside the truth, a weak report beside a
    /// sound one, a practice to avoid beside the Sunnah. Most pairs set two true things side by side (two
    /// wordings of the Shahaadah, the adhan and the iqaamah, two schools), and both are drawn alike (Abu,
    /// 2026-12-20: a coloured side "generally means that one is correct and the other isn't").
    var correct: Correct? = nil

    init(_ left: Side, _ right: Side, quranic: Bool = true, correct: Correct? = nil) {
        self.left = left
        self.right = right
        self.quranic = quranic
        self.correct = correct
    }

    var body: some View {
        #if os(watchOS)
        // One over the other: half a wrist broke the label itself ("MAKHAAR IJ").
        VStack(spacing: 4) {
            side(left, emphasized: correct == .left)
            side(right, emphasized: correct == .right)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 2)
        #else
        HStack(alignment: .top, spacing: 8) {
            side(left, emphasized: correct == .left)
            side(right, emphasized: correct == .right)
        }
        // Both cards as tall as the taller one (Abu, 2026-12-07: "if u see 2 rows/grids/whatever in the
        // same row make them both the same height"): the row takes its height from the taller side, and
        // each side's frame grows to it before its ground is drawn.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 4)
        #endif
    }

    private func side(_ side: Side, emphasized: Bool) -> some View {
        let accent = appearance.accent
        let label = Text(side.label.uppercased())
            .font(WatchMetric.pick(Font.caption2, watch: Font.footnote).weight(.bold))
            .tracking(AppLanguage.letterSpacing(WatchMetric.pick(1, watch: 0.5)))
            .foregroundColor(emphasized ? accent : .secondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        return VStack(alignment: .leading, spacing: WatchMetric.pick(6, watch: 2)) {
            if let arabic = side.arabic {
                let word = Text(appearance.tashkeel(arabic).decomposingAlefMadda)
                    .font(quranic
                          ? appearance.quranArabicFont(size: WatchMetric.pick(28, watch: 20), relativeTo: .title)
                          : appearance.islamArabicFont(base: WatchMetric.pick(28, watch: 20), relativeTo: .title))
                    .arabicFontDesign(custom: quranic ? appearance.quranUsesCustomArabicFace
                                                      : appearance.islamUsesCustomArabicFace)
                    .foregroundColor(emphasized ? accent : .primary)
                    .multilineTextAlignment(.trailing)
                #if os(watchOS)
                ArticleNameBesideArabic { label } arabic: { word }
                #else
                label
                word
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                #endif
            } else {
                label
            }

            ArticleParagraph(articleMarkdown: side.caption, textStyle: .caption, secondary: true)
        }
        .padding(.vertical, WatchMetric.pick(10, watch: 5))
        .padding(.horizontal, WatchMetric.pick(11, watch: 6))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(ArticleCardGround(accent: accent, strength: emphasized ? 0.9 : 0.35, radius: WatchMetric.pick(14, watch: 10)))
    }
}

// MARK: - One word in the canonical readings

/// One word of an ayah as the canonical readings say it, side by side in Arabic (Abu, 2026-11-28: "For
/// do the qiraat contradict u say what they say in English but also write out the word and compare in
/// Arabic"). The words, what each means and who reads it come from the app's Qiraat table
/// (`QiraatVariantsStore`, QiraatVariants.json.xz), never from a copy in the article. The article names
/// the ayah, which of its differences (`index`, in the table's order for that ayah), and the bare
/// skeleton the readings share when they share one, written plainly and drawn without its dots. The
/// corpus builder reads the same table for the Ask AI text. The watch, which has no table, draws nothing.
struct QiraatReadingsCard: View {
    let reference: String
    let index: Int
    let rasm: String?

    var body: some View {
        #if os(iOS) && HAS_QURAN
        QiraatReadingsCardBody(reference: reference, index: index, rasm: rasm)
        #else
        EmptyView()
        #endif
    }

    /// The Ten in their classical order (Naafi‘ first, Khalaf last), spelled as the articles spell them.
    static let readerOrder = [7, 8, 9, 1, 5, 2, 4, 6, 10, 3]
    static let readerNames: [Int: String] = [
        1: "Ibn ʿĀmir", 2: "Ḥamzah", 3: "Khalaf", 4: "al-Kisāʾī", 5: "ʿĀṣim",
        6: "Abū Jaʿfar", 7: "Nāfiʿ", 8: "Ibn Kathīr", 9: "Abū ʿAmr", 10: "Yaʿqūb",
    ]
    static let transmitterNames: [Int: String] = [
        1: "Ḥafṣ", 2: "Shuʿbah", 3: "Qālūn", 4: "Warsh", 5: "al-Bazzī", 6: "Qunbul", 7: "ad-Dūrī",
        8: "as-Sūsī", 9: "Hishām", 10: "Ibn Dhakwān", 11: "Khalaf", 12: "Khallād", 13: "ad-Dūrī",
        14: "Abū al-Ḥārith", 15: "Ibn Wardān", 16: "Ibn Jammāz", 17: "Ruways", 18: "Rawḥ",
        19: "Isḥāq", 20: "Idrīs",
    ]
}

#if os(iOS) && HAS_QURAN
private struct QiraatReadingsCardBody: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let reference: String
    let index: Int
    let rasm: String?
    @State private var juncture: QiraatVariantsStore.Juncture?

    init(reference: String, index: Int, rasm: String?) {
        self.reference = reference
        self.index = index
        self.rasm = rasm
        // Warm table (the page prewarms it on open): drawn on the first frame, no height change.
        _juncture = State(initialValue: QiraatVariantsStore.shared.isLoaded
                          ? Self.find(reference, index) : nil)
    }

    static func find(_ reference: String, _ index: Int) -> QiraatVariantsStore.Juncture? {
        let parts = reference.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        let junctures = QiraatVariantsStore.shared.junctures(surah: parts[0], ayah: parts[1])
        return junctures.indices.contains(index) ? junctures[index] : nil
    }

    var body: some View {
        Group {
            if let juncture {
                card(juncture)
            } else {
                Color.clear.frame(height: 200)
            }
        }
        .task(id: reference) {
            guard juncture == nil else { return }
            let (reference, index) = (reference, index)
            juncture = await Task.detached(priority: .userInitiated) { Self.find(reference, index) }.value
        }
    }

    private func card(_ juncture: QiraatVariantsStore.Juncture) -> some View {
        let accent = appearance.accent
        let readings = juncture.readings
        let hafs = hafsReading(in: juncture)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Label {
                    Text(verbatim: readings.count == 2 ? "ONE WORD, TWO READINGS" : "ONE WORD, \(readings.count) READINGS")
                } icon: {
                    Image(systemName: "character.book.closed.ar")
                }
                    .font(.caption2.weight(.bold))
                    .tracking(AppLanguage.letterSpacing(1))
                    .foregroundColor(accent)
                Spacer(minLength: 8)
                Text(verbatim: "Quran \(reference)".articleDisplayDigits)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
            }

            // The two columns one height, whichever has the longer gloss or reader list.
            let columns = HStack(alignment: .top, spacing: 8) {
                ForEach(readings) { reading in
                    column(reading, isHafs: reading.id == hafs?.id, accent: accent)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            let rows = VStack(spacing: 8) {
                ForEach(readings) { reading in
                    column(reading, isHafs: reading.id == hafs?.id, accent: accent)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            // Two readings side by side, the way they are compared; stacked past two, or at the
            // accessibility sizes, where a half-width column cannot hold a 34 pt word.
            if readings.count <= 2 && !dynamicTypeSize.isAccessibilitySize {
                columns
            } else {
                rows
            }

            if let rasm {
                skeleton(rasm, count: readings.count, accent: accent)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.6, radius: 16))
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func column(_ reading: QiraatVariantsStore.Reading, isHafs: Bool, accent: Color) -> some View {
        VStack(spacing: 8) {
            // Every column keeps the chip's line, so the words sit level whichever one is Hafs's.
            Text(verbatim: "ḤAFṢ")
                .font(.caption2.weight(.heavy))
                .tracking(AppLanguage.letterSpacing(0.8))
                .foregroundColor(accent)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(ChipShape(.caption2).strokeBorder(accent.opacity(0.5), lineWidth: 1))
                .opacity(isHafs ? 1 : 0)
                .accessibilityHidden(!isHafs)

            Text(reading.text.decomposingAlefMadda)
                .font(appearance.quranArabicFont(size: 34, relativeTo: .title))
                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity)

            Text(verbatim: reading.english)
                .font(.footnote)
                .foregroundColor(.primary.opacity(0.85))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(accent.opacity(0.25))
                .frame(width: 28, height: 1)

            let tags = QiraatVariantsStore.shared.transmitters(following: reading).map(\.tag)
            if tags.isEmpty {
                Text(verbatim: readers(of: reading))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                QiraatReadersFlow(tags: tags, accent: accent, compact: true, showsBeta: false, centered: true)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.04))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(accent.opacity(isHafs ? 0.45 : 0.18), lineWidth: 1))
        )
    }

    /// The bare letters the readings share, drawn as the Companions' copies wrote them: no dots, no
    /// vowels. A dashed frame, like a line set apart in a manuscript.
    private func skeleton(_ rasm: String, count: Int, accent: Color) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: "ONE SKELETON")
                    .font(.caption2.weight(.bold))
                    .tracking(AppLanguage.letterSpacing(1))
                    .foregroundColor(accent)
                Text(verbatim: count == 2
                     ? "Without its dots and vowels, as ʿUthmān’s copies were written, it carries both."
                     : "Without its dots and vowels, as ʿUthmān’s copies were written, it carries every one.")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Text(rasm.removingArabicDots)
                .font(appearance.quranArabicFont(size: 30, relativeTo: .title2))
                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel(Text(verbatim: rasm))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(accent.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        )
    }

    /// "Aasim, al-Kisaa’i, Ya‘qub, Khalaf · Shu‘bah": the imams both of whose transmitters read it, in
    /// the classical order, then any single transmitter (with his imam) where the two part company.
    private func readers(of reading: QiraatVariantsStore.Reading) -> String {
        let imams = QiraatReadingsCard.readerOrder
            .filter { reading.readers.contains($0) }
            .compactMap { QiraatReadingsCard.readerNames[$0] }
        let single = reading.transmitters.compactMap { id -> String? in
            guard let name = QiraatReadingsCard.transmitterNames[id] else { return nil }
            guard let imam = QiraatVariantsStore.shared.transmitter(id: id)?.readerID,
                  let imamName = QiraatReadingsCard.readerNames[imam] else { return name }
            return "\(name) from \(imamName)"
        }
        return (imams + single).joined(separator: ", ")
    }

    /// The reading the Hafs muSHaf prints: named on Hafs himself where the two of Aasim part company,
    /// otherwise the one Aasim reads.
    private func hafsReading(in juncture: QiraatVariantsStore.Juncture) -> QiraatVariantsStore.Reading? {
        juncture.readings.first { $0.transmitters.contains(1) }
            ?? juncture.readings.first { $0.readers.contains(5) && !$0.transmitters.contains(2) }
    }
}
#endif

// MARK: - The grades of hadith

/// One kind within a grade: a Sahih in itself or through another route, a weak report by the way it
/// fails. Its name, its Arabic, and one line on what it means.
struct HadithGradeKind: Hashable {
    let name: String
    let arabic: String
    let meaning: String

    init(_ name: String, _ arabic: String, _ meaning: String) {
        self.name = name
        self.arabic = arabic
        self.meaning = meaning
    }
}

/// One rung of the scale of authenticity. The table below is the ONE copy of these definitions: the
/// ladder draws it, and the corpus builder reads the same literals for the Ask AI text.
struct HadithGrade: Identifiable, Hashable {
    let name: String
    let arabic: String
    let english: String
    let definition: String
    /// Its kinds, in the order the scholars give them.
    let kinds: [HadithGradeKind]
    /// A line set apart under the kinds (markdown): the highest rank of the Sahih, at-Tirmidhi's
    /// "hasan Sahih", what can and cannot lift a weak report.
    let note: String
    /// 0 is the strongest; the colour runs green to red down the ladder.
    let rank: Int

    var id: String { name }

    var color: Color {
        switch rank {
        case 0: return .green
        case 1: return .teal
        case 2: return .orange
        default: return .red
        }
    }
}

/// One of the two verdicts every report ends in (Abu, 2026-11-28: "clarify that they are in 2 sahih and
/// daif and then within that there's hasan sahih mutawaatir mutafaqeen alyh and then for daif daif
/// mawdu etc"). The scholars' own division: a report is accepted (maqbool) or rejected (mardood), and
/// the grades sit inside the two. The early imams named the two sides Sahih and Da‘if; at-Tirmidhi
/// was the first known to make hasan a grade of its own (Ibn Taymiyyah), on the accepted side.
struct HadithVerdict: Identifiable, Hashable {
    /// "Accepted" or "Rejected", set in capitals over the term.
    let name: String
    let term: String
    let arabic: String
    /// What the verdict means for a Muslim, in one line.
    let ruling: String
    let grades: [HadithGrade]

    var id: String { term }
    /// Green for the accepted side, red for the rejected: the side's own colour, not its first grade's
    /// (Da‘if heads the rejected side in orange, and "Mardood" in orange read as half accepted).
    var color: Color { (grades.first?.rank ?? 0) < 2 ? .green : .red }
}

extension HadithGrade {
    static let verdicts: [HadithVerdict] = [
        HadithVerdict(name: "Accepted", term: "Maqbūl", arabic: "مَقبُول",
                      ruling: "Taken as the Prophet’s word: a proof in belief and in law",
                      grades: [
            HadithGrade(name: "Ṣaḥīḥ", arabic: "صَحِيح", english: "Authentic",
                        definition: "An unbroken chain of upright narrators with precise memory from beginning to end, with no irregularity against stronger narrators and no hidden defect.",
                        kinds: [
                            HadithGradeKind("Li-dhātihi", "لِذَاتِهِ", "In itself: its own chain meets every condition"),
                            HadithGradeKind("Li-ghayrihi", "لِغَيرِهِ", "Through another: a ḥasan chain raised by a second route"),
                        ],
                        note: "**Muttafaq ʿalayh (مُتَّفَق عَلَيه)**, “agreed upon”: narrated by both al-Bukhārī and Muslim. The highest rank of the Ṣaḥīḥ.",
                        rank: 0),
            HadithGrade(name: "Ḥasan", arabic: "حَسَن", english: "Good",
                        definition: "The same conditions, except that a narrator's memory is a little lighter than the Ṣaḥīḥ narrator's. Still upright, still connected, still sound.",
                        kinds: [
                            HadithGradeKind("Li-dhātihi", "لِذَاتِهِ", "In itself: its own chain is good"),
                            HadithGradeKind("Li-ghayrihi", "لِغَيرِهِ", "Through another: a mildly weak chain raised by others like it"),
                        ],
                        note: "At-Tirmidhī’s **ḥasan Ṣaḥīḥ** joins the two grades: on Ibn Ḥajar’s reading, Ṣaḥīḥ by one chain and ḥasan by another, or a critic weighing it between the two. It is never below ḥasan.",
                        rank: 1),
        ]),
        HadithVerdict(name: "Rejected", term: "Mardūd", arabic: "مَردُود",
                      ruling: "Not established as his words: not taken as religion",
                      grades: [
            HadithGrade(name: "Ḍaʿīf", arabic: "ضَعِيف", english: "Weak",
                        definition: "Missing one or more of those conditions: a break in the chain, an unknown narrator, a weak memory, or a narrator whose uprightness is in question. Not thereby declared a lie, only not established.",
                        kinds: [
                            HadithGradeKind("Mursal, munqaṭiʿ", "مُرسَل، مُنقَطِع", "A broken chain: a narrator is missing"),
                            HadithGradeKind("Munkar", "مُنكَر", "A weak narrator contradicting reliable ones"),
                            HadithGradeKind("Matrūk", "مَترُوك", "Carried by a narrator accused of lying"),
                        ],
                        note: "A mild weakness, such as a poor memory or a small gap, can be raised to ḥasan li-ghayrihi by routes like it. A **very weak** report (**Ḍaʿīf jiddan, ضَعِيف جِدًّا**), munkar or matrūk, cannot, however many routes it has.",
                        rank: 2),
            HadithGrade(name: "Mawḍūʿ", arabic: "مَوضُوع", english: "Fabricated",
                        definition: "A report invented and attributed to the Prophet (peace and blessings be upon him), usually exposed by a known liar in its chain or by its matn. Ibn aṣ-Ṣalāh called it the worst of the weak.",
                        kinds: [
                            HadithGradeKind("Lā aṣla lahu", "لَا أَصلَ لَهُ", "“It has no basis”: a saying with no chain at all, only on people’s tongues"),
                        ],
                        note: "Never narrated except to expose it. The Prophet ﷺ warned that whoever lies about him deliberately is to take his seat in the Fire.",
                        rank: 3),
        ]),
    ]

    /// Every grade, strongest first.
    static let all: [HadithGrade] = verdicts.flatMap(\.grades)

    /// The line under the scale: how the second question, how many carried it, meets the first.
    static let scaleFootnote = "Mutawātir (مُتَوَاتِر) and āḥād (آحَاد) answer another question: how many carried a report. A mutawātir report is accepted with certainty and needs no weighing of its narrators; every āḥād report, most of the Sunnah among them, is weighed on this scale."

    /// Counted by how many carried it rather than by how strong they were: the second axis every
    /// grading also has, from the fewest to the most (`HadithCountLadder` draws it; the corpus
    /// builder reads these literals, three strings a row).
    static let byNumber: [(name: String, arabic: String, meaning: String)] = [
        ("Gharīb", "غَرِيب", "One narrator at its narrowest level"),
        ("ʿAzīz", "عَزِيز", "Two narrators at its narrowest level"),
        ("Mashhūr", "مَشهُور", "Three or more at its narrowest level"),
        ("Mutawātir", "مُتَوَاتِر", "Too many, at every level, to agree on a lie"),
    ]

    /// The count each of those is named by, in `byNumber`'s order: what its medallion shows.
    static let byNumberMarks = ["1", "2", "3+", "∞"]

    /// The line under the count (the corpus builder reads it): what aaHaad is, as a word and as a
    /// verdict (Abu, 2026-11-28: "Why is ahad spelled that way is it not just أحد or is آحاد"). It is
    /// آحاد, the plural, written with both long vowels: aaHaad.
    static let countFootnote = "Everything short of mutawātir is called āḥād (آحَاد), the plural of aḥad (أَحَد), one: reports carried by ones. Āḥād is a count, not a weakness: most of the Sunnah is āḥād and Ṣaḥīḥ, and it is binding."
}

/// The scale of hadith grades in its two verdicts, accepted above and rejected below: each side's
/// name, its Arabic and what it means for a Muslim, then its grades, strongest first, each with its
/// colour, its Arabic set large, what it means and its kinds. The second axis, how many carried it,
/// is its own card (`HadithCountLadder`).
struct HadithGradeLadder: View {
    @Environment(\.appearance) private var appearance

    init() {}

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 10) {
            ArticleEyebrow(text: "THE SCALE OF AUTHENTICITY", systemImage: "checkmark.shield.fill", accent: accent)

            ArticleParagraph(verbatim: "Every report ends in one of two verdicts: accepted or rejected.",
                             textStyle: .subheadline, secondary: true)

            ForEach(HadithGrade.verdicts) { verdict in
                side(verdict)
            }

            ArticleParagraph(verbatim: HadithGrade.scaleFootnote, textStyle: .caption, secondary: true)
        }
        .articleCardPadding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .articleCardMargin()
    }

    /// One verdict: its heading, what it means, and its grades on a rail of their colours.
    private func side(_ verdict: HadithVerdict) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ArticleNameBesideArabic {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verdict.name.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(AppLanguage.letterSpacing(1.1))
                        .foregroundColor(.secondary)
                    Text(verdict.term)
                        .font(.title2.weight(.bold))
                        .foregroundColor(verdict.color)
                }
            } arabic: {
                Text.islamArabic(verdict.arabic, highlightAllah: false)
                    .font(appearance.islamArabicFont(base: 30, relativeTo: .title))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(verdict.color)
            }
            .accessibilityElement(children: .combine)

            Text(verdict.ruling)
                .font(.caption.weight(.semibold))
                .foregroundColor(verdict.color)
                .padding(.vertical, 3)
                .padding(.horizontal, 8)
                .background(ChipShape(.caption).fill(verdict.color.opacity(0.14)))
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: 10) {
                // The rail: this side of the scale, its strongest grade at the top.
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(LinearGradient(colors: verdict.grades.map(\.color),
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 6)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(verdict.grades) { grade in
                        rung(grade)
                    }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(verdict.color.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(verdict.color.opacity(0.28), lineWidth: 1)
        )
    }

    private func rung(_ grade: HadithGrade) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ArticleNameBesideArabic {
                VStack(alignment: .leading, spacing: 0) {
                    Text(grade.name)
                        .font(.title3.weight(.bold))
                        .foregroundColor(grade.color)
                    Text(grade.english.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(AppLanguage.letterSpacing(1))
                        .foregroundColor(.secondary)
                }
            } arabic: {
                Text.islamArabic(grade.arabic, highlightAllah: false)
                    .font(appearance.islamArabicFont(base: 34, relativeTo: .largeTitle))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(grade.color)
            }

            ArticleParagraph(verbatim: grade.definition, textStyle: .subheadline)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(grade.kinds, id: \.self) { kind in
                    kindRow(kind, color: grade.color)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: grade.rank == 0 ? "star.fill" : "info.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(grade.color)
                    .accessibilityHidden(true)
                ArticleParagraph(articleMarkdown: grade.note, textStyle: .caption, secondary: true)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(grade.color.opacity(0.07))
        )
        .accessibilityElement(children: .combine)
    }

    /// One kind of a grade: its name and Arabic on a line, what it means under them.
    private func kindRow(_ kind: HadithGradeKind, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            ArticleNameBesideArabic(gap: 22) {
                Text(kind.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(color)
            } arabic: {
                Text.islamArabic(kind.arabic, highlightAllah: false)
                    .font(appearance.islamArabicFont(base: 21, relativeTo: .title3))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(color)
            }
            Text(kind.meaning)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(color.opacity(0.08))
        )
    }
}

/// The second axis of every grading: a hadith named by how many carried it, counted where its chain
/// is narrowest (Abu, 2026-11-22, of a card that set the four out as numbered rows: "include those
/// things for hadith science"). One row a class, its count in a medallion, its Arabic at the far
/// edge, from one narrator up to mass transmission. It was four lines of small text at the foot of
/// the scale of authenticity until then, where "aaHaad" was easy to read as a grade of weakness.
struct HadithCountLadder: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init() {}

    /// The Arabic under a row's words rather than beside them: at the accessibility sizes, where
    /// beside them, whole, it left the words a sliver. The watch keeps its line.
    private var arabicUnder: Bool {
        #if os(watchOS)
        false
        #else
        dynamicTypeSize.isAccessibilitySize
        #endif
    }

    private func rowArabic(_ arabic: String, accent: Color) -> some View {
        Text.islamArabic(arabic, highlightAllah: false)
            .font(appearance.islamArabicFont(base: 24, relativeTo: .title2))
            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            .foregroundColor(accent)
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 10) {
            ArticleEyebrow(text: "COUNTED AT THE NARROWEST POINT", systemImage: "person.3.fill", accent: accent)

            VStack(spacing: 6) {
                ForEach(Array(HadithGrade.byNumber.enumerated()), id: \.element.name) { index, item in
                    row(item, mark: HadithGrade.byNumberMarks.indices.contains(index) ? HadithGrade.byNumberMarks[index] : "",
                        accent: accent)
                }
            }

            ArticleParagraph(verbatim: HadithGrade.countFootnote,
                             textStyle: .caption, secondary: true)
        }
        .articleCardPadding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .articleCardMargin()
    }

    private func row(_ item: (name: String, arabic: String, meaning: String), mark: String, accent: Color) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text(mark)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundColor(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 34, height: 34)
                .background(Circle().fill(accent.opacity(0.12)))
                .overlay(Circle().strokeBorder(accent.opacity(0.5), lineWidth: 1))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(.headline)
                    .foregroundColor(.primary)
                Text(item.meaning)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if arabicUnder {
                    rowArabic(item.arabic, accent: accent)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }

            if !arabicUnder {
                Spacer(minLength: 8)

                rowArabic(item.arabic, accent: accent)
                    .wholeArabicBesideWords()
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(accent.opacity(0.18), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Resource hero

/// One figure on a resource hero: the value set large over its label ("17" over "chapters").
struct ResourceHeroStat: Hashable {
    let value: String
    let label: String

    init(_ value: String, _ label: String) {
        self.value = value
        self.label = label
    }
}

/// The card every Islam resource opens on (Abu, 2026-10-02: Proving Islam's header "looks beautiful,
/// can we add that to every islamic resource/tool"). Proving Islam's opening card, generalised: tracked
/// capitals with the resource's symbol, one large line saying what the screen is for, the sentence under
/// it, and up to three figures. The accent wash falls away corner to corner, the symbol sits large and
/// faint in the bottom corner, and a hairline frames it.
///
/// Set small since 2026-11-25 (Abu: "the whole top section be smaller but still just as informative"):
/// the card had grown past a whole screen on most resources, with the tool or the index under it out
/// of sight. Every word and figure is still there: the headline is a size down, the sentence is the
/// footnote size, the figures are one line of text instead of three tiles (`ResourceHeroStats`), and the
/// card's own padding and gaps are tighter.
///
/// A resource puts it in its List through `ResourceHeroSection`, which draws nothing on the watch: the
/// watch compiles every resource that carries one, and a card this size would be the whole screen there.
///
/// Folded on the libraries since 2026-12-05 (`folding(_:)`, Abu: "99 Names of Allah and Arabic alphabet
/// got a lot of yap that isn't very important at the top before getting to the meat of everything. Fix
/// everywhere."): the card still says what the screen is, but its sentence waited behind Show More, so
/// the names, the letters or the chapters start on the first screen. The drawing stays: the same day it
/// became one small strip (`ResourceArtwork.swift`, Abu: "Top artistic views need to be prettier and way
/// smaller and not worthless"), and a strip that says the subject at a glance is the opposite of yap.
///
/// Since 2026-12-12 a folded card has no Show More and no sentence at all (Abu: "Show more for all
/// beginning headers is annoying we don't need that. Just keep the info short and don't have that
/// button"): the eyebrow, the headline, the figures and the strip are the whole card. VoiceOver still
/// hears the sentence, as the card's hint.
///
/// A page that keeps its explanation at its foot says so on the card since 2026-12-23 (`learnMore(_:)`,
/// Abu: "a button at the top graphics saying learn more and it scrolls down to the bottom").
struct ResourceHero<Footer: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// An English article page (`englishArticle()`): outside English, the card opens by saying so.
    @Environment(\.isEnglishArticle) private var isEnglishArticle
    /// What the card leaves out. `.none` by default: an article's, a lesson's or a tool's card whose
    /// sentence is the page's own opening or its instructions stays whole.
    private(set) var fold: ResourceHeroFold = .none
    private(set) var showsWatermark = true
    /// Learn More's scroll, on a page with an explanation at its foot (`learnMore(_:)`).
    private(set) var openInfo: (() -> Void)?

    let eyebrow: String
    let systemImage: String
    let headline: String
    /// The headline's Arabic name, set large in the accent beside it (or under it when the two do not
    /// fit one line): a hadith book's title, a lesson's term.
    var arabic: String?
    /// Where the headline comes from, when it is a quotation ("Quran 40:60"): set under it, small.
    var source: String?
    /// The sentence under the headline; empty draws nothing (a hero whose words sit in its footer).
    let message: String
    var stats: [ResourceHeroStat] = []
    /// Anything the resource adds under the figures: a progress bar, a diagram that opens articles.
    let footer: Footer

    init(eyebrow: String, systemImage: String, headline: String, arabic: String? = nil, source: String? = nil,
         message: String, stats: [ResourceHeroStat] = [], @ViewBuilder footer: () -> Footer) {
        self.eyebrow = eyebrow
        self.systemImage = systemImage
        self.headline = headline
        self.arabic = arabic
        self.source = source
        self.message = message
        self.stats = stats
        self.footer = footer()
    }

    private var headlineText: some View {
        Text(headline)
            .font(.title3.weight(.bold))
            .foregroundColor(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The headline and its Arabic side by side while both fit; the Arabic on its own line, trailing,
    /// when not, and always on the watch and before iOS 16 (`ViewThatFits` is iOS 16+).
    @ViewBuilder
    private func headlineWithArabic(_ arabic: String, accent: Color) -> some View {
        let stacked = VStack(alignment: .leading, spacing: 4) {
            headlineText
            arabicText(arabic, accent: accent)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        #if os(iOS)
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 12) {
                    headlineText.fixedSize()
                    Spacer(minLength: 8)
                    arabicText(arabic, accent: accent).fixedSize()
                }
                stacked
            }
        } else {
            stacked
        }
        #else
        stacked
        #endif
    }

    @ViewBuilder
    private func arabicText(_ arabic: String, accent: Color) -> some View {
        Text.islamText(appearance.tashkeel(arabic), highlightAllah: appearance.highlightAllahIslam)
            .font(appearance.islamArabicFont(base: 23, relativeTo: .title3))
            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            .foregroundColor(accent)
            .multilineTextAlignment(.trailing)
            // On its own line it wraps rather than shrinking (Abu, 2026-12-10: "it's chopped"); beside
            // the headline it is fixed at its size, one line.
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The same card without its sentence (the library heroes, 2026-12-12; until then it waited behind
    /// Show More).
    func folding(_ fold: ResourceHeroFold) -> ResourceHero {
        var copy = self
        copy.fold = fold
        return copy
    }

    /// The same card without the large faint symbol in its corner: for a drawing that runs the card's
    /// width along its foot, which the symbol would show through (the reading ladder).
    func withoutWatermark() -> ResourceHero {
        var copy = self
        copy.showsWatermark = false
        return copy
    }

    /// The same card with Learn More beside its eyebrow, for a page whose explanation follows its list:
    /// it scrolls to the row marked `heroInfo()`.
    func learnMore(_ proxy: ScrollViewProxy) -> ResourceHero {
        var copy = self
        copy.openInfo = { proxy.scrollToHeroInfo() }
        return copy
    }

    private var foldsMessage: Bool { fold != .none && !message.isEmpty }

    private var messageText: some View {
        QuotedArabicText(message.articleDisplayDigits, .footnote)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 9) {
            if isEnglishArticle && EnglishOnly.isShown {
                EnglishOnlyNotice()
            }

            HStack(spacing: 6) {
                Image(systemName: systemImage)
                Text(eyebrow.articleDisplayDigits)
                    .tracking(AppLanguage.letterSpacing(1.3))
                    .lineLimit(2)
                    // A single word wider than the card cannot wrap: at the largest accessibility
                    // sizes "THE FOUNDATIONS" read "THE FOUNDATI..." (2026-10-04). It shrinks first.
                    .minimumScaleFactor(0.6)
                    .fixedSize(horizontal: false, vertical: true)
                if let openInfo, !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 8)
                    HeroLearnMoreButton(action: openInfo)
                }
            }
            .font(.caption.weight(.bold))
            .foregroundColor(accent)

            VStack(alignment: .leading, spacing: 3) {
                if let arabic, !arabic.isEmpty {
                    headlineWithArabic(arabic, accent: accent)
                } else {
                    // Often an ayah's English translation (scripture stays English): it keeps the left
                    // edge and its own direction even on a translated page.
                    headlineText
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .leftToRightContent(!headline.isMostlyArabicScript)
                }

                if let source {
                    // A verse names its surah: "Quran Ar-Ra'd 13:28" (`QuranSurahNames.naming`).
                    Text(QuranSurahNames.naming(source).articleDisplayDigits)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(accent)
                }
            }

            if !message.isEmpty && !foldsMessage {
                messageText
            }

            if !stats.isEmpty {
                ResourceHeroStats(stats)
            }

            // Beside the eyebrow there is no room for it at the accessibility sizes.
            if let openInfo, dynamicTypeSize.isAccessibilitySize {
                HeroLearnMoreButton(action: openInfo)
            }

            footer
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [accent.opacity(0.24), accent.opacity(0.05)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(
                    Image(systemName: systemImage)
                        .font(.system(size: 88, weight: .bold))
                        .foregroundColor(accent.opacity(showsWatermark ? 0.07 : 0))
                        .offset(x: 20, y: 20),
                    alignment: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(accent.opacity(0.22), lineWidth: 1))
        )
        // One element when it is all words; a container when the footer holds buttons (the pillars,
        // the How-to steps), which VoiceOver must still reach one by one.
        .accessibilityElement(children: Footer.self == EmptyView.self && openInfo == nil ? .combine : .contain)
        // The sentence a folded card leaves off the screen, still said to VoiceOver.
        .accessibilityHint(foldsMessage ? Text(message.articleDisplayDigits) : Text(verbatim: ""))
    }
}

/// Learn More on a resource's opening card: a small capsule at the end of its eyebrow line, which it makes
/// no taller. Its 44 point target reaches into the card's padding and the headline's gap.
struct HeroLearnMoreButton: View {
    @Environment(\.appearance) private var appearance
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            HStack(spacing: 4) {
                Text("Learn More")
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .imageScale(.small)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(appearance.accent)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(ChipShape(.caption).fill(appearance.accent.opacity(0.16)))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .padding(.vertical, -14)
    }
}

extension View {
    /// The first row of a page's explanation, where its card's Learn More lands. A row and not the
    /// section's header: a List finds a far header by a guess, and lands with it under the bar.
    func heroInfo() -> some View { id(heroInfoID) }
}

private let heroInfoID = "heroInfo"

extension ScrollViewProxy {
    /// The explanation a little below the bar, so the heading above its first row is on the screen too.
    fileprivate func scrollToHeroInfo() {
        withAnimation(.easeInOut(duration: 0.45)) { scrollTo(heroInfoID, anchor: UnitPoint(x: 0.5, y: 0.12)) }
    }
}

/// What a `ResourceHero` leaves out (`folding(_:)`).
enum ResourceHeroFold {
    /// Nothing: the whole card shows.
    case none
    /// The sentence (behind Show More from 2026-12-05, left out since 2026-12-12). The footer always
    /// stays: a drawing small enough to say the subject at a glance (`ResourceArtwork.swift`), or
    /// something the reader works with (a progress bar, Start).
    case message
}

/// The Show More / Show Less link inside a hero card: the hadith book card's (2026-11-23), where it opens
/// the book's story, its name and its chains. Every library's card folded its sentence behind it from
/// 2026-12-05 until 2026-12-12, when those cards dropped the sentence instead.
///
/// Abu, 2026-12-14: "show more for Hadith STILL LOOKS SO CHOPPED SO BIG HEIGHT WISE AND UGLY". It was a
/// full-width tinted capsule with an info icon, a label and a chevron, 44 points of the card's height
/// for one word, and the card's watermark showed through its right end. Now it is the words and a
/// chevron in the accent, as every other Show More in the app is (a chapter heading's opening, the
/// ayah sheet's translation): about 20 points tall, its 44 point target reaching into the card's
/// spacing above and below.
struct HeroShowMoreButton: View {
    @Environment(\.appearance) private var appearance
    @Binding var isExpanded: Bool
    var hint: (more: LocalizedStringKey, less: LocalizedStringKey)? = nil

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: 5) {
                Text(isExpanded ? "Show Less" : "Show More")
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.bold))
                    .imageScale(.small)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(appearance.accent)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -10)
        .modifier(HeroShowMoreHint(hint: hint.map { isExpanded ? $0.less : $0.more }))
    }
}

private struct HeroShowMoreHint: ViewModifier {
    let hint: LocalizedStringKey?

    func body(content: Content) -> some View {
        if let hint {
            content.accessibilityHint(Text(hint))
        } else {
            content
        }
    }
}

// MARK: - English only

/// What still reads English in every interface language: the Islam tab's ARTICLES, which are Faith &
/// Proofs (the pillars and beliefs, How-To Guides, the miracles, the prophecies, the Sunnahs, Proving
/// Islam), the Hadith tab's pages about the Sunnah and its sciences, and the riwayat page
/// (Docs/Engineering/Localization Guide.md). Abu, 2026-11-24: "For those that don't support other
/// languages ... say it only supports English clearly." So the tiles and rows that open them carry an
/// "English only" tag, and each page's opening card says it in a line of its own. Nothing is drawn in
/// English, where there is nothing to warn about.
enum EnglishOnly {
    static var isShown: Bool { AppLanguage.pinsArticlesEnglish }
}

/// "English only" as a small tinted capsule with a globe: beside a section title or a row's title, and
/// as "EN" in a grid tile's corner, where the words do not fit.
struct EnglishOnlyTag: View {
    @Environment(\.appearance) private var appearance
    var compact = false

    var body: some View {
        HStack(spacing: 3) {
            if compact {
                // A tile's corner has room for the two letters alone (the globe ran into its icon).
                Text(verbatim: "EN")
            } else {
                Image(systemName: "globe")
                    .imageScale(.small)
                Text("English only")
            }
        }
        .font(.caption2.weight(.bold))
        .foregroundColor(appearance.accent)
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, compact ? 5 : 7)
        .padding(.vertical, 2)
        .background(Capsule().fill(appearance.accent.opacity(0.14)))
        .overlay(Capsule().strokeBorder(appearance.accent.opacity(0.3), lineWidth: 0.5))
        // The words, never "EN": a screen reader spells the corner tag out.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("English only"))
    }
}

/// The opening line of an English page's card, in the reader's own language and direction (the page
/// around it is pinned left to right for its English): a globe, "Available in English only", and why.
struct EnglishOnlyNotice: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "globe")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(appearance.accent)
                .frame(width: 30, height: 30)
                .background(Circle().fill(appearance.accent.opacity(0.16)))
            VStack(alignment: .leading, spacing: 2) {
                Text("Available in English only")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Text("This page has not been translated yet, so it reads in English.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(appearance.accent.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(appearance.accent.opacity(0.25), lineWidth: 1))
        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
        .accessibilityElement(children: .combine)
    }
}

/// A hero's figures as one line: each number in the accent, its label after it, a dot between them
/// ("36 chapters · 25 prophets named · 10 parts"). `ResourceHero`'s own line, and the one a hero's
/// footer draws when its figures belong below other lines (a hadith book's, under its compiler).
///
/// One line of text since 2026-11-25, where there were three tiles side by side: the tiles took as
/// much height as the sentence above them to say three numbers. It wraps like any sentence, so a long
/// label is never shrunk or cut, and nothing here is measured.
struct ResourceHeroStats: View {
    @Environment(\.appearance) private var appearance

    let stats: [ResourceHeroStat]

    init(_ stats: [ResourceHeroStat]) {
        self.stats = stats
    }

    var body: some View {
        line
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Simple Mode drops the figures: a hero is a welcome, not a dashboard (spec rule 8).
            .hiddenInSimple(.heroStats)
    }

    /// The figures joined into one `Text`, so the line breaks between figures the way a sentence
    /// breaks between words. A figure and its label are tied by a no-break space.
    private var line: Text {
        let accent = appearance.accent
        var text = Text(verbatim: "")
        for (index, stat) in stats.enumerated() {
            if index > 0 {
                text = text + Text(verbatim: "   \u{00B7}   ").font(.caption).foregroundColor(.secondary)
            }
            text = text
                // Held together like its label: "256 AH" broke after the 256 in an iPad's sidebar.
                + Text(verbatim: stat.value.localizedDigits.replacingOccurrences(of: " ", with: "\u{00A0}"))
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundColor(accent)
                + Text(verbatim: "\u{00A0}" + stat.label.articleDisplayDigits.replacingOccurrences(of: " ", with: "\u{00A0}"))
                    .font(.caption)
                    .foregroundColor(.secondary)
        }
        return text
    }
}

extension ResourceHero where Footer == EmptyView {
    init(eyebrow: String, systemImage: String, headline: String, arabic: String? = nil, source: String? = nil,
         message: String, stats: [ResourceHeroStat] = []) {
        self.init(eyebrow: eyebrow, systemImage: systemImage, headline: headline, arabic: arabic, source: source,
                  message: message, stats: stats) {
            EmptyView()
        }
    }
}

/// A resource's hero as the first section of its List: the card is its own row, edge to edge
/// (`articleCardRow`). Nothing on the watch (see `ResourceHero`).
struct ResourceHeroSection<Footer: View>: View {
    let hero: ResourceHero<Footer>

    init(_ hero: ResourceHero<Footer>) {
        self.hero = hero
    }

    var body: some View {
        #if os(iOS)
        Section {
            hero.articleCardRow()
        }
        #endif
    }
}

// MARK: - Video links

/// A video on YouTube as a row: a red play chip, the video's title, who made it, and the outward
/// arrow. Tapping opens it; holding offers to copy its link (Abu, 2026-11-09: "allow me to copy them
/// with context menu"). The row sits at the TOP of its page, right under the summary or the intro,
/// never at the foot (Abu, the same day: "put YouTube video links at the top of each thing").
///
/// The English articles keep an English caption; a translated page passes `translated: true` and the
/// caption follows the app's language (the "%@, on YouTube" and "YouTube" catalog keys).
///
/// The phone's alone: no web page opens on the watch (`WebLink`), so the WATCH sections stay out of it.
#if os(iOS)
struct ArticleVideoLink: View {
    let title: String
    let url: String
    /// Who made it, for the caption. Empty reads "YouTube" alone.
    var channel: String = "Arabic 101"
    var translated: Bool = false

    var body: some View {
        if let destination = URL(string: url) {
            Link(destination: destination) {
                HStack(spacing: 12) {
                    AccentIconChip(systemImage: "play.fill", tint: .red, size: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        // Explicit greys: inside a Link the hierarchical styles take the link's tint.
                        caption
                            .font(.caption)
                            .foregroundColor(Self.secondaryInk)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "arrow.up.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Self.secondaryInk)
                }
                .padding(.vertical, 2)
            }
            .contextMenu {
                Text("Copy")
                    .foregroundStyle(.secondary)

                Button {
                    Settings.shared.hapticFeedback()
                    AppClipboard.copy(url)
                } label: {
                    Label("Copy Link", systemImage: "doc.on.doc")
                }
            }
        }
    }

    private var caption: Text {
        if channel.isEmpty {
            return translated ? Text("YouTube") : Text(verbatim: "YouTube")
        }
        return translated ? Text("\(channel), on YouTube") : Text(verbatim: "\(channel), on YouTube")
    }

    private static var secondaryInk: Color { Color(UIColor.secondaryLabel) }
}
#endif
