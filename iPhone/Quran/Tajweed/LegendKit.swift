#if os(iOS)
import SwiftUI
import CoreText

// The pieces the reader Legend's three pages are built from (Tajweed, Signs, Themes; Abu, 2026-12-21:
// "Consistency between all 3" and "add some consistency and standardized between long mode of tajweed
// and signs"). A page brings its own words and colors and nothing of its own shape.
//
//   LegendPages         a page's two forms, both kept, one shown: the short one and the full one
//   LegendPageBody      one of them: margins, spacing, scrolling
//   LegendLead          the page's first card: what it is, and its switch or its door
//   LegendHeading       a group's heading
//   LegendKeyTile       one entry of a page of many: a small mark beside its name, one screen for them all
//   LegendWordTile      one entry of a full page: a word of the mushaf over its name and what it means
//   LegendTileRows      tiles two a row, both as tall as the taller
//   LegendCardTile      a tile that opens its card, and LegendCardBody the card's own room
//   LegendCardWord, LegendCardHeader, LegendExampleRow, LegendMoreButton: what a card is made of
//
// ONE SURFACE EACH (Abu, 2026-12-23: "tajweed legend and the other legends are chopped"). A tile is one plain
// surface and a card is one plain page: nothing in either stands in a box of its own. A letter chip in a plate
// in a card in a sheet cut every entry into pieces, ten to a card. What a color is says itself: the word is
// painted, and a dot beside the name holds the mushaf's own shade.

enum LegendMetrics {
    static let tileRadius: CGFloat = 16
    static let margin: CGFloat = 16
    static let spacing: CGFloat = 8
    /// A card's width in a popover.
    static let cardWidth: CGFloat = 340
    /// Where a small tile's letters stand, and a whole word where the tile has one (a riwayah's print
    /// colors words).
    static let mark = CGSize(width: 44, height: 38)
    static let word = CGSize(width: 62, height: 44)
    /// How much larger they stand at the accessibility sizes, where a tile has the whole row.
    static func markGrowth(_ typeSize: DynamicTypeSize) -> CGFloat { typeSize.isAccessibilitySize ? 1.6 : 1 }
    /// The mark at the head of a card.
    static let cardMark: CGFloat = 52
    /// A word of the Quran on a tile, in a card's rows, and leading a card.
    static let tileWord: CGFloat = 30
    static let rowWord: CGFloat = 28
    static let cardWord: CGFloat = 46
}

// MARK: - The page

/// A page's two forms: the tiles that stand on one screen, and everything. Both are kept and one is shown, so a
/// switch is a short fade that leaves each where it was read to.
///
/// They were one scroll view whose content was swapped under an animation: for 200 ms the two were drawn over
/// each other while the page slid, the long one jumped to other cards on its way out, and coming back began at
/// the top (Abu, 2026-12-23: "Glitch when switching between full and short"). The one that leaves is gone
/// before the other shows, so no two pages of words ever cross.
struct LegendPages<Short: View, Full: View>: View {
    @Environment(\.cardControlsReachable) private var isReachable
    let showsFull: Bool
    @ViewBuilder let short: () -> Short
    @ViewBuilder let full: () -> Full

    /// The other form is built once the sheet has settled, before anyone asks for it.
    @State private var keepsBoth = false

    var body: some View {
        ZStack {
            if keepsBoth || !showsFull { page(short(), shown: !showsFull) }
            if keepsBoth || showsFull { page(full(), shown: showsFull) }
        }
        .onChange(of: showsFull) { _ in keepsBoth = true }
        .task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            keepsBoth = true
        }
    }

    private func page<Page: View>(_ page: Page, shown: Bool) -> some View {
        page
            .opacity(shown ? 1 : 0)
            .animation(shown ? .easeOut(duration: 0.14).delay(0.07) : .easeIn(duration: 0.07), value: shown)
            .allowsHitTesting(shown)
            .environment(\.cardControlsReachable, shown && isReachable)
            .accessibilityHidden(!shown)
            .zIndex(shown ? 1 : 0)
    }
}

/// Keeps a page that waits behind another out of the accessibility tree. It goes INSIDE the page's scroll view: hidden
/// only from outside, a page seen once stayed in the tree XCUITest reads. A List needs nothing: its cells hide
/// themselves from VoiceOver under the page's own `accessibilityHidden` (read in the running app, 2026-12-23).
struct LegendHiddenPageSilence: ViewModifier {
    @Environment(\.cardControlsReachable) private var isReachable

    func body(content: Content) -> some View {
        content.accessibilityHidden(!isReachable)
    }
}

/// A legend page's column. Lazy: the full pages run a few screens past the fold.
/// `compact`: the page of tiles, made to stand on one screen of the phone (Abu, 2026-12-22: "I liked that
/// short compact look we had before where we didn't need to scroll"), so it does not bounce where it fits.
struct LegendPageBody<Content: View>: View {
    var compact = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        let page = ScrollView {
            LazyVStack(alignment: .leading, spacing: LegendMetrics.spacing) { content() }
                .padding(.horizontal, LegendMetrics.margin)
                .padding(.top, 10)
                .padding(.bottom, compact ? 6 : 28)
                .modifier(LegendHiddenPageSilence())
        }
        if #available(iOS 16.4, *) {
            page.scrollBounceBehavior(compact ? .basedOnSize : .automatic)
        } else {
            page
        }
    }
}

/// The page's first card: what the page is and one line on it (or a control of its own in that line's place),
/// then its switch or its door.
struct LegendLead<Detail: View, Trailing: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    @ViewBuilder let detail: () -> Detail
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        // At the accessibility sizes the words take the card's width, the switch or the door under them.
        let stacks = typeSize.isAccessibilitySize
        let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                detail()
            }
            .fixedSize(horizontal: false, vertical: true)
            if !stacks { Spacer(minLength: 0) }
            trailing()
        }
        .padding(.leading, 14)
        .padding(.trailing, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentSurface(rectangle: true, flat: true, cornerRadius: LegendMetrics.tileRadius)
    }
}

/// The line under a lead's title.
struct LegendCaption: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.secondaryOnGlass)
    }
}

extension LegendLead where Detail == LegendCaption {
    init(title: String, caption: String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, detail: { LegendCaption(text: caption) }, trailing: trailing)
    }
}

/// A lead's switch, its label the lead's own title.
struct LegendLeadToggle: View {
    let title: String
    let isOn: Binding<Bool>
    let accent: Color

    var body: some View {
        Toggle(title, isOn: Binding(
            get: { isOn.wrappedValue },
            set: { on in
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.2)) { isOn.wrappedValue = on }
            }
        ))
        .labelsHidden()
        .tint(accent)
    }
}

struct LegendHeading: View {
    let title: String
    var caption: String? = nil
    /// What the numbers on its tiles are, at the row's end.
    var note: String? = nil
    /// Over the small tiles, where every point counts.
    var tight = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if let note {
                    Text(note)
                        .font(.caption2)
                        .padding(.trailing, 4)
                }
            }
            .foregroundStyle(Color.secondaryOnGlass)
            if let caption {
                QuotedArabicText(caption, .caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 4)
        .padding(.top, tight ? 4 : 8)
    }
}

// MARK: - Tiles

/// A mark in its entry's color, deep enough to read. The mushaf's grey and its pale blue are made for whole
/// words on the page: as two small letters on white they were all but gone, and the dark red on black. The dot
/// beside a name keeps the color as the mushaf has it.
@MainActor
enum LegendInk {
    private static var known: [Color: Color] = [:]
    private static var knownLarge: [UIColor: UIColor] = [:]

    static func legible(_ color: Color) -> Color {
        // The text's own colors already read.
        if color == .primary || color == .secondary { return color }
        if let ink = known[color] { return ink }
        let ink = AccentContrast.legibleColor(UIColor(color))
        known[color] = ink
        return ink
    }

    /// For a word drawn large, which asks for 3:1 and not 4.5:1 (HIG, Accessibility), so it stays as near the
    /// mushaf's shade as it can.
    private static func large(_ color: UIColor) -> UIColor {
        if let ink = knownLarge[color] { return ink }
        func shade(dark: Bool, increased: Bool) -> UIColor {
            let ground = dark ? AccentContrast.darkGround : AccentContrast.lightGround
            return AccentContrast.uiColor(AccentContrast.legible(AccentContrast.resolved(color, dark: dark, increased: increased),
                                                                 against: ground, target: increased ? AccentContrast.textRatio : 3))
        }
        let (light, dark) = (shade(dark: false, increased: false), shade(dark: true, increased: false))
        let (lightHigh, darkHigh) = (shade(dark: false, increased: true), shade(dark: true, increased: true))
        let ink = UIColor { traits in
            let high = traits.accessibilityContrast == .high
            return traits.userInterfaceStyle == .dark ? (high ? darkHigh : dark) : (high ? lightHigh : light)
        }
        knownLarge[color] = ink
        return ink
    }

    /// A painted word or phrase with each of its colors deep enough for its size.
    static func word(_ painted: AttributedString) -> AttributedString {
        var word = painted
        for run in painted.runs {
            guard let color = run.uiKit.foregroundColor, color != .label else { continue }
            word[run.range].uiKit.foregroundColor = large(color)
        }
        return word
    }

    /// The same words with nothing painted: their color is switched off.
    static func plain(_ painted: AttributedString) -> AttributedString { AttributedString(String(painted.characters)) }
}

/// The letters of a small tile, in the reader's Quran face: the mark that tells one entry from another where
/// several share a color. Sized and centered by their INK: a line of the Quran face is nearly twice its
/// letters' height and hangs off the middle of it, so "ٱ", "ن لّ" and "ـَآلّ" laid out as text came out three
/// sizes, some of them on their ground's floor.
struct LegendLetters: View {
    @Environment(\.appearance) private var appearance
    /// Each piece in its own color, nil for the text's.
    private let parts: [(text: String, color: Color?)]
    private let text: String
    /// The side of the square they fill.
    private let side: CGFloat

    init(text: String, color: Color? = nil, side: CGFloat = LegendMetrics.mark.width) {
        parts = [(text, color)]
        self.text = text
        self.side = side
    }

    /// `dimmed`: its color is switched off.
    init(mark: LegendMark, dimmed: Bool, side: CGFloat = LegendMetrics.mark.width) {
        parts = mark.parts.map { part in
            (part.text, dimmed ? .secondary : part.color.flatMap { Settings.shared.isTajweedCategoryVisible($0) ? $0.color : nil })
        }
        text = mark.text
        self.side = side
    }

    /// The reader's face, except the Hafs mushaf face, which writes a lone ي bare (the mushaf's final
    /// ya): its prose twin dots it, so a letter shown alone is the letter the rule is about.
    static func face(_ appearance: AppearanceEnvironment) -> String {
        let face = appearance.quranDisplayFace
        return face == Settings.hafsUthmaniFontName
            ? Settings.drawableArabicFontName(Settings.hafsUthmaniProseFontName) : face
    }

    private var painted: AttributedString {
        parts.reduce(into: AttributedString()) { line, part in
            var piece = AttributedString(part.text)
            piece.foregroundColor = part.color.map(LegendInk.legible) ?? .primary
            line += piece
        }
    }

    var body: some View {
        let face = appearance.quranUsesCustomArabicFace ? Self.face(appearance) : nil
        let fit = Self.fit(text, face: face, plate: side)
        // A fixed size: the place it stands in is sized by the layout, not by the text size.
        Text(painted)
            .font(face.map { Font.custom($0, fixedSize: fit.size) } ?? .system(size: fit.size))
            .arabicFontDesign(custom: face != nil)
            .lineLimit(1)
            .fixedSize()
            .offset(fit.offset)
            // The name beside it says it.
            .accessibilityHidden(true)
    }

    private struct Fit {
        let size: CGFloat
        let offset: CGSize
    }

    private static var fits: [String: Fit] = [:]

    /// The font size at which the letters' ink fills the square, up to a size that keeps one thin alif from
    /// growing into a bar, and how far the line moves to stand that ink in the square's middle.
    private static func fit(_ text: String, face: String?, plate: CGFloat) -> Fit {
        let key = "\(face ?? "")|\(plate)|\(text)"
        if let known = fits[key] { return known }
        let reference: CGFloat = 100
        let largest = plate * 0.6
        let font = face.flatMap { UIFont(name: $0, size: reference) } ?? .systemFont(ofSize: reference)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        var fit = Fit(size: largest * 0.8, offset: .zero)
        if !ink.isNull, ink.width > 0, ink.height > 0 {
            let scale = min(largest / reference, plate * 0.9 / ink.width, plate * 0.66 / ink.height)
            let width = CTLineGetTypographicBounds(line, nil, nil, nil)
            fit = Fit(size: scale * reference,
                      offset: CGSize(width: (width / 2 - ink.midX) * scale,
                                     // Both up from the baseline: the ink's middle, the line box's middle.
                                     height: (ink.midY - (font.ascender + font.descender) / 2) * scale))
        }
        fits[key] = fit
        return fit
    }
}

/// A number that belongs to the line it ends: the counts a madd is held, the times a sign comes. VoiceOver
/// says it in words.
struct LegendPill: View {
    let text: String
    let spoken: String
    var color: Color? = nil

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(color.map(LegendInk.legible) ?? Color.secondaryOnGlass)
            .fixedSize()
            .accessibilityLabel(spoken)
    }
}

extension View {
    /// A tile's one surface.
    func legendTile() -> some View {
        contentSurface(rectangle: true, interactive: false, flat: true, inRow: true, cornerRadius: LegendMetrics.tileRadius)
            .contentShape(RoundedRectangle(cornerRadius: LegendMetrics.tileRadius, style: .continuous))
    }
}

/// What stands before a tile's name: the color as the mushaf has it, a ring where the mushaf gives none, or the
/// eye of a color that is switched off.
enum LegendDot {
    case color(Color)
    case uncolored
    case hidden
}

struct LegendDotMark: View {
    let dot: LegendDot
    @ScaledMetric(relativeTo: .subheadline) private var side: CGFloat = 9

    var body: some View {
        Group {
            switch dot {
            case .color(let color):
                Circle().fill(color).frame(width: side, height: side)
            case .uncolored:
                Circle().strokeBorder(Color.secondaryOnGlass, lineWidth: 1.5).frame(width: side, height: side)
            case .hidden:
                Image(systemName: "eye.slash")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
        .accessibilityHidden(true)
    }
}

/// One entry of a page of many, small enough that they all stand on one screen: its mark, its name, and under
/// it a few words with the number that belongs to them. The mark is what tells the entries apart, since four of
/// them are grey and five green (Abu, 2026-12-22: "not just a color but also give it a marker sign").
struct LegendKeyTile<Mark: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    var arabic: String? = nil
    var subtitle: String? = nil
    var pill: LegendPill? = nil
    var dimmed = false
    var markSize = LegendMetrics.mark
    /// The lines its name may take at the standard text size; past it, as many as it needs.
    var titleLines = 1
    @ViewBuilder let mark: () -> Mark

    var body: some View {
        let grows = typeSize > .large
        /// A name with nothing under it stands in the middle of its tile.
        let isAlone = subtitle == nil && pill == nil && arabic == nil && !dimmed
        let growth = LegendMetrics.markGrowth(typeSize)
        HStack(spacing: 7) {
            mark()
                .frame(width: markSize.width * growth, height: markSize.height * growth)
            VStack(alignment: .leading, spacing: 0) {
                LegendTileName(title: title, dimmed: dimmed, alignment: isAlone ? .leading : .topLeading, lines: grows ? nil : titleLines)
                // One line, as under the large tiles. Text a step or two larger would wrap or cut it in half a
                // row, so there it waits on the card; the largest sizes give the tile the whole row.
                if let arabic, !grows || typeSize.isAccessibilitySize {
                    Text(arabic)
                        .arabicName(.caption2)
                        .foregroundStyle(Color.secondaryOnGlass)
                        .lineLimit(grows ? nil : 1)
                        .minimumScaleFactor(0.8)
                }
                if subtitle != nil || pill != nil || dimmed {
                    HStack(spacing: 4) {
                        if let subtitle {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(Color.secondaryOnGlass)
                                .lineLimit(grows ? nil : 1)
                                .minimumScaleFactor(0.85)
                        }
                        Spacer(minLength: 0)
                        if dimmed { LegendDotMark(dot: .hidden) } else { pill }
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            // Larger text can wrap the line under one name alone: from the top, the two names stay level.
            .frame(maxWidth: .infinity, maxHeight: grows ? .infinity : nil, alignment: isAlone ? .leading : .topLeading)
        }
        .padding(.vertical, 5)
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .legendTile()
    }
}

/// One entry of a full page: a word or two of the mushaf with the entry's color on them, then its name, what it
/// means and its number. A tile with a row to itself sets the word beside the name, so the row is full and no
/// taller than it needs to be.
struct LegendWordTile<Word: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legendRowNames) private var rowNames
    let title: String
    var arabic: String? = nil
    var caption: String? = nil
    var pill: LegendPill? = nil
    /// The number in the corner over the word, where that room is free: beside the caption it broke it in two.
    var pillInCorner = false
    var dot: LegendDot? = nil
    @ViewBuilder let word: () -> Word

    private var dimmed: Bool {
        if case .hidden = dot { return true }
        return false
    }

    var body: some View {
        Group {
            if rowNames.names.count == 1, !typeSize.isAccessibilitySize {
                HStack(spacing: 12) {
                    words.frame(maxWidth: .infinity, alignment: .leading)
                    word().frame(maxWidth: .infinity)
                }
                .padding(.vertical, 6)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    word().frame(maxWidth: .infinity)
                    words
                }
                .padding(.top, 6)
                .padding(.bottom, 10)
            }
        }
        .padding(.horizontal, 12)
        // As tall as the tile beside it, the words at the top.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .topTrailing) {
            if pillInCorner { pill.padding(.top, 8).padding(.trailing, 12) }
        }
        .legendTile()
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let dot { LegendDotMark(dot: dot) }
                LegendTileName(title: title, dimmed: dimmed, alignment: .topLeading, closes: true)
            }
            if let arabic {
                LegendLevelWords(text: arabic, row: rowNames.arabic, alignment: .topLeading) { text in
                    Text(text)
                        .arabicName(.caption)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
            }
            if caption != nil || (pill != nil && !pillInCorner) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if let caption {
                        QuotedArabicText(caption, .caption)
                            .foregroundStyle(Color.secondaryOnGlass)
                    }
                    Spacer(minLength: 0)
                    if !pillInCorner { pill }
                }
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What the tiles of one row are called, in English and in Arabic.
private struct LegendRowNames {
    var names: [String] = []
    var arabic: [String] = []
}

private struct LegendRowNamesKey: EnvironmentKey {
    static let defaultValue = LegendRowNames()
}

private extension EnvironmentValues {
    var legendRowNames: LegendRowNames {
        get { self[LegendRowNamesKey.self] }
        set { self[LegendRowNamesKey.self] = newValue }
    }
}

/// Words in a box as tall as the tallest of their row: beside a name of two lines, a name of one leaves the
/// second empty, so what stands under the names is level across the row (Abu, 2026-12-22: "Look at how words
/// are in different heights bring them same height").
private struct LegendLevelWords<Words: View>: View {
    let text: String
    let row: [String]
    let alignment: Alignment
    @ViewBuilder let words: (String) -> Words

    var body: some View {
        ZStack(alignment: alignment) {
            ForEach(row.filter { $0 != text }, id: \.self) { other in
                words(other)
                    .hidden()
                    .accessibilityHidden(true)
            }
            words(text)
        }
    }
}

/// A tile's name.
struct LegendTileName: View {
    @Environment(\.legendRowNames) private var rowNames
    let title: String
    var dimmed = false
    let alignment: Alignment
    /// The lines it may take, shrinking a little to keep to them; nil for as many as it needs.
    var lines: Int? = nil
    /// A name a hair too long for one line is drawn a point smaller rather than broken in two, which left a
    /// hole under the name beside it.
    var closes = false
    @ScaledMetric(relativeTo: .subheadline) private var smaller: CGFloat = 14

    var body: some View {
        LegendLevelWords(text: title, row: rowNames.names, alignment: alignment) { text in
            Group {
                if closes {
                    ViewThatFits(in: .horizontal) {
                        name(text).lineLimit(1)
                        name(text, .system(size: smaller, weight: .semibold)).lineLimit(1)
                        // A single word shrinks further instead of breaking with a hyphen.
                        name(text).lineLimit(text.contains(" ") ? nil : 1)
                    }
                } else {
                    name(text).lineLimit(lines)
                }
            }
            .minimumScaleFactor(0.85)
            .foregroundStyle(dimmed ? Color.secondary : Color.primary)
        }
    }

    private func name(_ text: String, _ font: Font = .subheadline.weight(.semibold)) -> some View {
        Text(text).font(font)
    }
}

/// One row of tiles, all as tall as the tallest. `name` and `arabic`: what each tile is called, so the words
/// under the names stay level where one takes more lines than the other.
struct LegendTileRow<Item: Identifiable, Tile: View>: View {
    let items: [Item]
    let name: KeyPath<Item, String>
    var arabic: KeyPath<Item, String>? = nil
    @ViewBuilder let tile: (Item) -> Tile

    /// Two a row, one a row at the accessibility text sizes.
    static func rows(_ items: [Item], _ typeSize: DynamicTypeSize) -> [[Item]] {
        let columns = typeSize.isAccessibilitySize ? 1 : 2
        return stride(from: 0, to: items.count, by: columns).map { Array(items[$0 ..< min($0 + columns, items.count)]) }
    }

    var body: some View {
        HStack(spacing: LegendMetrics.spacing) {
            ForEach(items) { tile($0) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.legendRowNames, LegendRowNames(names: items.map { $0[keyPath: name] },
                                                      arabic: arabic.map { path in items.map { $0[keyPath: path] } } ?? []))
    }
}

/// Tiles two a row, and an odd last tile the whole row, so no row ends in a hole.
struct LegendTileRows<Item: Identifiable, Tile: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let items: [Item]
    let name: KeyPath<Item, String>
    var arabic: KeyPath<Item, String>? = nil
    @ViewBuilder let tile: (Item) -> Tile

    private struct Row: Identifiable {
        let items: [Item]
        var id: Item.ID { items[0].id }
    }

    var body: some View {
        ForEach(LegendTileRow<Item, Tile>.rows(items, typeSize).map(Row.init)) { row in
            LegendTileRow(items: row.items, name: name, arabic: arabic, tile: tile)
        }
    }
}

/// A tile that opens its card: the button, the haptic, the popover at the tile, one card at a time.
struct LegendCardTile<Tile: View, Card: View>: View {
    let id: String
    /// The entry whose card is up, shared by the page.
    @Binding var inspected: String?
    let hint: String
    @ViewBuilder let card: () -> Card
    @ViewBuilder let tile: () -> Tile

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            inspected = id
        } label: {
            tile()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(hint)
        .cardPopover(isPresented: Binding(
            get: { inspected == id },
            set: { up in
                if up { inspected = id } else if inspected == id { inspected = nil }
            }
        )) {
            if #available(iOS 16.4, *) {
                popoverCard.presentationCompactAdaptation(.popover)
            } else {
                // Pre-16.4 a popover adapts to a sheet on iPhone anyway: give it a sensible height.
                popoverCard.smallMediumSheetPresentation()
            }
        }
    }

    private var popoverCard: some View {
        LegendCardBody(card: card)
            .popoverCardWidth(LegendMetrics.cardWidth)
    }
}

// MARK: - Cards

/// What a card has open: its Show More, a letter group, and the rule picked from a card of several. Held outside
/// the card, which `LegendCardBody` draws in one of two places: kept inside, opening More on a card that then
/// had to scroll closed it again.
struct LegendCardState {
    let showsMore: Binding<Bool>
    let family: Binding<String?>
    let rule: Binding<String?>
}

private struct LegendCardStateKey: EnvironmentKey {
    static let defaultValue: LegendCardState? = nil
}

extension EnvironmentValues {
    var legendCard: LegendCardState? {
        get { self[LegendCardStateKey.self] }
        set { self[LegendCardStateKey.self] = newValue }
    }
}

/// A card in its popover. Scrolls where the screen has less room above or below the tile than the card is tall:
/// a popover clips what does not fit. The scroll bar flashes as it opens, so a card cut at the edge reads as one
/// that scrolls.
struct LegendCardBody<Card: View>: View {
    @ViewBuilder let card: () -> Card
    @State private var showsMore = LegendCardDebug.opensMore
    @State private var family: String?
    @State private var rule: String?

    var body: some View {
        let body = card()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        ViewThatFits(in: .vertical) {
            body
            Group {
                if #available(iOS 17.0, *) {
                    ScrollView { body }.scrollIndicatorsFlash(onAppear: true)
                } else {
                    ScrollView { body }
                }
            }
            // A point off the card's edges, or the words scroll on into its arrow.
            .padding(.vertical, 1)
        }
        .environment(\.legendCard, LegendCardState(showsMore: $showsMore, family: $family, rule: $rule))
        .onChange(of: rule) { _ in
            showsMore = false
            family = nil
        }
    }
}

enum LegendCardDebug {
    /// "-legendMore" opens every card with its Show More open. Headless screenshots only.
    static var opensMore: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-legendMore")
        #else
        false
        #endif
    }
}

/// The word that leads a card, large, over where it stands in the Quran.
struct LegendCardWord: View {
    let styled: AttributedString
    let fontName: String
    var reference: String? = nil
    var size: CGFloat = LegendMetrics.cardWord
    /// One line for a word or two; nil for a sentence, which takes the lines it needs.
    var lines: Int? = 1

    var body: some View {
        VStack(spacing: 2) {
            LegendQuranWord(styled: styled, fontName: fontName, size: size, lines: lines)
            if let reference {
                Text(reference)
                    .font(.caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Painted words of the Quran, their colors deep enough to read at this size.
struct LegendQuranWord: View {
    let styled: AttributedString
    let fontName: String
    var size: CGFloat = LegendMetrics.tileWord
    var lines: Int? = 1

    var body: some View {
        Text(LegendInk.word(styled))
            .font(Font.arabic(fontName, size: size))
            .arabicFontDesign(custom: fontName != Settings.systemArabicFontName)
            .multilineTextAlignment(.center)
            .lineLimit(lines)
            .minimumScaleFactor(lines == nil ? 1 : 0.5)
            .fixedSize(horizontal: false, vertical: true)
            // Arabic wraps from the right in every language.
            .environment(\.layoutDirection, .rightToLeft)
    }
}

/// A card's names: what it is, how long or how often at the row's end, then what it means and the Arabic.
/// `mark`: what stands before them, where the card has no word to lead with.
struct LegendCardHeader<Mark: View>: View {
    let title: String
    var arabic: String? = nil
    var subtitle: String? = nil
    var counts: [String] = []
    @ViewBuilder let mark: () -> Mark

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if Mark.self != EmptyView.self {
                mark().frame(width: LegendMetrics.cardMark, height: LegendMetrics.cardMark)
            }
            VStack(alignment: .leading, spacing: 3) {
                pair(shows: !counts.isEmpty) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                } value: {
                    Text(counts.joined(separator: " · "))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.secondaryOnGlass)
                }
                if let subtitle, !subtitle.isEmpty {
                    pair(shows: arabic?.isEmpty == false) {
                        QuotedArabicText(subtitle, .footnote)
                    } value: {
                        Text(arabic ?? "").arabicName(.subheadline)
                    }
                    .foregroundStyle(Color.secondaryOnGlass)
                } else if let arabic, !arabic.isEmpty {
                    Text(arabic)
                        .arabicName(.subheadline)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// Two texts on one line, the second at its end, or under the first where the two do not fit; the first
    /// alone where there is no second.
    @ViewBuilder
    private func pair<Name: View, Value: View>(shows: Bool, @ViewBuilder _ name: @escaping () -> Name,
                                               @ViewBuilder value: @escaping () -> Value) -> some View {
        if shows {
            BesideOrBelow(spacing: 10, lineSpacing: 3, name: name, value: value)
        } else {
            name()
        }
    }
}

extension LegendCardHeader where Mark == EmptyView {
    init(title: String, arabic: String? = nil, subtitle: String? = nil, counts: [String] = []) {
        self.init(title: title, arabic: arabic, subtitle: subtitle, counts: counts, mark: { EmptyView() })
    }
}

/// Rows of a card, a hairline over each.
struct LegendCardRows<Item: Identifiable, Row: View>: View {
    let items: [Item]
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                Divider()
                row(item)
                    .padding(.vertical, 6)
            }
        }
    }
}

/// A few painted words on the right; on the left which case of the rule they are, over where they stand.
struct LegendExampleRow: View {
    var type: String? = nil
    let reference: String
    let styled: AttributedString
    let fontName: String

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                if let type {
                    QuotedArabicText(type, .subheadline, weight: .semibold)
                }
                Text(reference)
                    .font(type == nil ? .footnote : .caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            LegendQuranWord(styled: styled, fontName: fontName, size: LegendMetrics.rowWord)
                .layoutPriority(1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// What the rest of a card waits behind: one example is on it, and the others are a tap away (Abu, 2026-12-23:
/// "Don't show multiple examples, unless they're different related examples, click a button to see more").
struct LegendMoreButton: View {
    @Binding var isOpen: Bool

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            isOpen.toggle()
        } label: {
            HStack(spacing: 5) {
                Text(isOpen ? "Show Less" : "Show More")
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Settings.shared.accentColor.color)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The row's own height is a finger's; its words need less of the card.
        .padding(.vertical, -8)
    }
}

/// "How to tell": what to look for on the page.
struct LegendTip: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "eye")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.secondaryOnGlass)
                .accessibilityHidden(true)
            QuotedArabicText(text, .footnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
#endif
