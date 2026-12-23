#if os(iOS)
import SwiftUI
import CoreText

// The pieces the reader Legend's three pages are built from (Tajweed, Signs, Themes; Abu, 2026-12-21:
// "Consistency between all 3" and "add some consistency and standardized between long mode of tajweed
// and signs"). One lead card, one heading, one tile, one card: a page brings its own words and colors
// and nothing of its own shape.
//
//   LegendLead          the page's first card: what it is, and its switch or its door
//   LegendHeading       a group's heading, with a line under it where the group needs one
//   LegendKeyTile       one entry of a page of many: a small mark beside its name, one screen for them all
//   LegendTile          one entry of a page of few: its plate over its words
//   LegendTileRows      tiles two a row, both as tall as the taller
//   LegendCardHeader    a card's plate, names and counts, in the popover and on the long page alike
//   legendCard(_:)      the long page's card around that same content
//   LegendPageBody      the page itself: margins, spacing, scrolling

enum LegendMetrics {
    static let tile = RoundedRectangle(cornerRadius: 16, style: .continuous)
    static let margin: CGFloat = 16
    static let spacing: CGFloat = 8
    /// A card's width in a popover.
    static let cardWidth: CGFloat = 340
    /// The plate of a card, of a small tile, and of a rule's row in a color's card.
    static let cardPlate: CGFloat = 68
    static let keyPlate: CGFloat = 36
    static let rowPlate: CGFloat = 40
    /// A small tile's plate where a whole word stands on it (a riwayah's print colors words).
    static let wordPlate = CGSize(width: 56, height: 46)
    /// The plate of a tile whose words stand under it.
    static let topPlate: CGFloat = 60
}

// MARK: - The page

/// A legend page's column. Lazy: the long pages hold some fifty cards, most of them far below the fold.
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
        }
        if #available(iOS 16.4, *) {
            page.scrollBounceBehavior(compact ? .basedOnSize : .automatic)
        } else {
            page
        }
    }
}

/// The page's first card: an icon, what the page is and one line on it, then its switch or its door.
struct LegendLead<Icon: View, Trailing: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    let caption: String
    @ViewBuilder let icon: () -> Icon
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        // At the accessibility sizes the words take the card's width, the switch or the door under them.
        let stacks = typeSize.isAccessibilitySize
        let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            HStack(spacing: 12) {
                icon()
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if !stacks { Spacer(minLength: 0) }
            trailing()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentSurface(rectangle: true)
    }
}

/// The lead's icon: a symbol on a round wash of the accent.
struct LegendLeadIcon: View {
    let systemImage: String
    let accent: Color

    var body: some View {
        // A fixed size, as its circle is.
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(accent)
            .frame(width: 32, height: 32)
            .background(Circle().fill(accent.opacity(0.14)))
            .accessibilityHidden(true)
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
/// words on the page: as two small letters on white they were all but gone, and the dark red on black.
/// The plate behind the mark, the tile and its number keep the color as the mushaf has it.
@MainActor
enum LegendInk {
    private static var known: [Color: Color] = [:]

    static func legible(_ color: Color) -> Color {
        // The text's own colors already read.
        if color == .primary || color == .secondary { return color }
        if let ink = known[color] { return ink }
        let ink = AccentContrast.legibleColor(UIColor(color))
        known[color] = ink
        return ink
    }
}

/// A tile's plate: the letters, the sign or the color, on a wash of the entry's color.
struct LegendPlate<Content: View>: View {
    let color: Color
    var radius: CGFloat = 11
    @ViewBuilder let content: () -> Content

    var body: some View {
        // The plate decides its size, not what stands on it: some signs draw in a line taller than the
        // plate, and a background would grow out of the card with them.
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(LinearGradient(colors: [color.opacity(0.24), color.opacity(0.11)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { content().foregroundStyle(LegendInk.legible(color)) }
    }
}

/// The letters on a plate, in the reader's Quran face and the plate's color: the mark that tells one entry
/// from another where several share a color. Sized and centered by their INK: a line of the Quran face is
/// nearly twice its letters' height and hangs off the middle of it, so "ٱ", "ن لّ" and "ـَآلّ" laid out as text
/// came out three sizes, some of them on the plate's floor.
struct LegendLetters: View {
    @Environment(\.appearance) private var appearance
    let text: String
    /// The side of the plate they stand on.
    var plate: CGFloat = LegendMetrics.cardPlate

    /// The reader's face, except the Hafs mushaf face, which writes a lone ي bare (the mushaf's final
    /// ya): its prose twin dots it, so a letter shown alone is the letter the rule is about.
    static func face(_ appearance: AppearanceEnvironment) -> String {
        let face = appearance.quranDisplayFace
        return face == Settings.hafsUthmaniFontName
            ? Settings.drawableArabicFontName(Settings.hafsUthmaniProseFontName) : face
    }

    var body: some View {
        let face = appearance.quranUsesCustomArabicFace ? Self.face(appearance) : nil
        let fit = Self.fit(text, face: face, plate: plate)
        // A fixed size: the plate it stands on is sized by the layout, not by the text size.
        Text(text)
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

    /// The font size at which the letters' ink fills the plate, up to a size that keeps one thin alif from
    /// growing into a bar, and how far the line moves to stand that ink in the plate's middle.
    private static func fit(_ text: String, face: String?, plate: CGFloat) -> Fit {
        let key = "\(face ?? "")|\(plate)|\(text)"
        if let known = fits[key] { return known }
        let reference: CGFloat = 100
        let largest = plate * (plate < 50 ? 0.62 : 0.52)
        let font = face.flatMap { UIFont(name: $0, size: reference) } ?? .systemFont(ofSize: reference)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        var fit = Fit(size: largest * 0.8, offset: .zero)
        if !ink.isNull, ink.width > 0, ink.height > 0 {
            let scale = min(largest / reference, plate * 0.78 / ink.width, plate * 0.74 / ink.height)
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
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(Color.primary.opacity(0.85))
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(Capsule(style: .continuous).fill(color.opacity(0.24)))
            .fixedSize()
            .accessibilityLabel(spoken)
    }
}

/// How much, in a capsule washed with the entry's color: "2 counts", "1,267 words", "511 times". The words
/// are the text's own color: in the rule's (a pale green, a pale blue) they were too faint to read.
struct LegendCount: View {
    let text: String
    let color: Color
    var large = false

    var body: some View {
        Text(text)
            .font((large ? Font.caption : .caption2).weight(.semibold))
            .foregroundStyle(Color.primary.opacity(0.8))
            .multilineTextAlignment(.leading)
            .padding(.horizontal, large ? 10 : 7)
            .padding(.vertical, large ? 5 : 3)
            .background(Capsule(style: .continuous).fill(color.opacity(0.2)))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The tile's ground and edge: a wash of its color, grey while the color is switched off.
private struct LegendTileGround: ViewModifier {
    let color: Color
    let dimmed: Bool

    func body(content: Content) -> some View {
        let shape = LegendMetrics.tile
        content
            .background(shape.fill(dimmed ? Color.primary.opacity(0.04) : color.opacity(0.09)))
            .overlay(shape.strokeBorder(dimmed ? Color.primary.opacity(0.1) : color.opacity(0.26), lineWidth: 1))
            .contentShape(shape)
    }
}

/// The eye that says a tile's color is switched off.
private struct LegendHiddenMark: View {
    var body: some View {
        Image(systemName: "eye.slash")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Color.secondaryOnGlass)
            .accessibilityHidden(true)
    }
}

/// One entry of a page of many, small enough that they all stand on one screen: its mark on a plate, its
/// name, and under it a few words with the number that belongs to them. The mark is what tells the entries
/// apart, since four of them are grey and five green (Abu, 2026-12-22: "not just a color but also give it a
/// marker sign").
struct LegendKeyTile<Mark: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    var arabic: String? = nil
    var subtitle: String? = nil
    var pill: LegendPill? = nil
    let color: Color
    var dimmed = false
    var plate = CGSize(width: LegendMetrics.keyPlate, height: LegendMetrics.keyPlate)
    /// The lines its name may take at the standard text size; past it, as many as it needs.
    var titleLines = 1
    @ViewBuilder let mark: () -> Mark

    var body: some View {
        let ink = dimmed ? Color.secondary : color
        let grows = typeSize > .large
        HStack(spacing: 8) {
            LegendPlate(color: ink, radius: 10, content: mark)
                .frame(width: plate.width, height: plate.height)
            VStack(alignment: .leading, spacing: 0) {
                LegendTileName(title: title, dimmed: dimmed, alignment: .topLeading, scale: 0.85) { _ in grows ? nil : titleLines }
                // One line, as under the large tiles. Text a step or two larger would wrap or cut it in half a
                // row, so there it waits on the card; the largest sizes give the tile the whole row.
                if let arabic, !grows || typeSize.isAccessibilitySize {
                    Text(arabic)
                        .arabicName(.caption2)
                        .foregroundStyle(Color.secondaryOnGlass)
                        .lineLimit(grows ? nil : 1)
                        .minimumScaleFactor(0.8)
                }
                HStack(spacing: 4) {
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(Color.secondaryOnGlass)
                            .lineLimit(grows ? nil : 1)
                            .minimumScaleFactor(0.85)
                    }
                    Spacer(minLength: 0)
                    if dimmed { LegendHiddenMark() } else { pill }
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            // Larger text can wrap the line under one name alone: from the top, the two names stay level.
            .frame(maxWidth: .infinity, maxHeight: grows ? .infinity : nil, alignment: .topLeading)
        }
        .padding(5)
        .padding(.trailing, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .modifier(LegendTileGround(color: color, dimmed: dimmed))
    }
}

/// One entry of a page of few, which has the room to be large: the plate over its words.
struct LegendTile<Plate: View>: View {
    @Environment(\.legendRowNames) private var rowNames
    let title: String
    var subtitle: String? = nil
    /// The number that ends the subtitle's line.
    var pill: LegendPill? = nil
    var arabic: String? = nil
    var count: String? = nil
    let color: Color
    /// Its color is switched off: grey, with the eye that says so.
    var dimmed = false
    var plateHeight = LegendMetrics.topPlate
    @ViewBuilder let plate: () -> Plate

    private var ink: Color { dimmed ? .secondary : color }

    var body: some View {
        VStack(spacing: 6) {
            LegendPlate(color: ink, content: plate)
                .frame(height: plateHeight)
            words
                .padding(.horizontal, 4)
        }
        .padding(6)
        .padding(.bottom, 2)
        // As tall as the tile beside it, the words at the top.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .modifier(LegendTileGround(color: color, dimmed: dimmed))
    }

    private var words: some View {
        VStack(spacing: 2) {
            // Two words take two lines; a single word wider than the tile shrinks a little instead of breaking
            // with a hyphen.
            LegendTileName(title: title, dimmed: dimmed, alignment: .top, scale: 0.8) { $0.contains(" ") ? nil : 1 }
            if let arabic {
                LegendLevelWords(text: arabic, row: rowNames.arabic, alignment: .top) { text in
                    Text(text)
                        .arabicName(.caption)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
            }
            if let subtitle {
                // The number under the words where the two miss one line.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 5) {
                        subtitleText(subtitle).lineLimit(1)
                        pill
                    }
                    VStack(spacing: 2) {
                        subtitleText(subtitle)
                        pill
                    }
                }
            }
            if count != nil || dimmed {
                HStack(spacing: 6) {
                    if let count { LegendCount(text: count, color: ink) }
                    if dimmed { LegendHiddenMark() }
                }
                .padding(.top, 2)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func subtitleText(_ text: String) -> some View {
        QuotedArabicText(text, .caption)
            .foregroundStyle(Color.secondaryOnGlass)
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
private struct LegendTileName: View {
    @Environment(\.legendRowNames) private var rowNames
    let title: String
    let dimmed: Bool
    let alignment: Alignment
    let scale: CGFloat
    let lines: (String) -> Int?

    var body: some View {
        LegendLevelWords(text: title, row: rowNames.names, alignment: alignment) { text in
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(dimmed ? Color.secondary : Color.primary)
                .lineLimit(lines(text))
                .minimumScaleFactor(scale)
        }
    }
}

/// Tiles two a row (one a row at the accessibility text sizes), both as tall as the taller, and an odd
/// last tile the whole row, so no row ends in a hole. `name` and `arabic`: what each tile is called, so the
/// words under the names stay level where one takes more lines than the other.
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

    private var rows: [Row] {
        let columns = typeSize.isAccessibilitySize ? 1 : 2
        return stride(from: 0, to: items.count, by: columns).map { Row(items: Array(items[$0 ..< min($0 + columns, items.count)])) }
    }

    var body: some View {
        ForEach(rows) { row in
            HStack(spacing: LegendMetrics.spacing) {
                ForEach(row.items) { tile($0) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.legendRowNames, LegendRowNames(names: row.items.map { $0[keyPath: name] },
                                                          arabic: arabic.map { path in row.items.map { $0[keyPath: path] } } ?? []))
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

    /// Scrolls where the screen has less room above or below the tile than the card is tall: a popover
    /// clips what does not fit. The scroll bar flashes as it opens, so a card cut at the edge reads as
    /// one that scrolls.
    private var popoverCard: some View {
        let body = card()
            .padding(16)
            .popoverCardWidth(LegendMetrics.cardWidth)
            .fixedSize(horizontal: false, vertical: true)
        return ViewThatFits(in: .vertical) {
            body
            if #available(iOS 17.0, *) {
                ScrollView { body }.scrollIndicatorsFlash(onAppear: true)
            } else {
                ScrollView { body }
            }
        }
    }
}

// MARK: - Cards

/// A card's top: the entry's plate, its names, and how long or how often under them.
struct LegendCardHeader<Plate: View>: View {
    let title: String
    var arabic: String? = nil
    var subtitle: String? = nil
    var counts: [String] = []
    let color: Color
    @ViewBuilder let plate: () -> Plate

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            LegendPlate(color: color, radius: LegendMetrics.cardPlate * 0.28, content: plate)
                .frame(width: LegendMetrics.cardPlate, height: LegendMetrics.cardPlate)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3.weight(.semibold))
                if let arabic, !arabic.isEmpty {
                    Text(arabic)
                        .arabicName(.subheadline)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
                if !counts.isEmpty {
                    // Side by side where they fit, else one under the other.
                    WrappingHStack(spacing: 6, lineSpacing: 5) {
                        ForEach(counts, id: \.self) { LegendCount(text: $0, color: color, large: true) }
                    }
                    .padding(.top, 5)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// "How to tell": what to look for on the page, set apart from what the rule is.
struct LegendTip: View {
    let text: String
    let color: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "eye")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(color)
                .accessibilityHidden(true)
            QuotedArabicText(text, .footnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.09)))
    }
}

extension View {
    /// The long page's card, around what the tile's popover shows.
    func legendCard(_ color: Color) -> some View {
        padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LegendMetrics.tile.fill(color.opacity(0.06)))
            .overlay(LegendMetrics.tile.strokeBorder(color.opacity(0.18), lineWidth: 1))
    }
}
#endif
