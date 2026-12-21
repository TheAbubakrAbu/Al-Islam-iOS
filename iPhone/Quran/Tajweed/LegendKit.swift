#if os(iOS)
import SwiftUI

// The pieces the reader Legend's three pages are built from (Tajweed, Signs, Themes; Abu, 2026-12-21:
// "Consistency between all 3" and "add some consistency and standardized between long mode of tajweed
// and signs"). One lead card, one heading, one tile, one card: a page brings its own words and colors
// and nothing of its own shape.
//
//   LegendLead          the page's first card: what it is, and its switch or its door
//   LegendHeading       a group's heading, with a line under it where the group needs one
//   LegendTile          one entry, a plate and its words; a tap opens its card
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
    /// The plate of a card, and of a tile that stands beside its words.
    static let cardPlate: CGFloat = 68
    static let rowPlate: CGFloat = 46
    /// The plate of a tile whose words stand under it.
    static let topPlate: CGFloat = 60
}

// MARK: - The page

/// A legend page's column. Lazy: the long pages hold some fifty cards, most of them far below the fold.
struct LegendPageBody<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: LegendMetrics.spacing) { content() }
                .padding(.horizontal, LegendMetrics.margin)
                .padding(.top, 10)
                .padding(.bottom, 28)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.secondaryOnGlass)
                .textCase(.uppercase)
                .accessibilityAddTraits(.isHeader)
            if let caption {
                QuotedArabicText(caption, .caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 4)
        .padding(.top, 8)
    }
}

// MARK: - Tiles

/// A tile's plate: the letters, the sign or the color, on a wash of the entry's color.
struct LegendPlate<Content: View>: View {
    let color: Color
    var radius: CGFloat = 11
    @ViewBuilder let content: () -> Content

    var body: some View {
        // The plate decides its size, not what stands on it: some signs draw in a line taller than the
        // plate, and a background would grow out of the card with them.
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(color.opacity(0.14))
            .overlay { content().foregroundStyle(color) }
    }
}

/// The letters on a plate, in the reader's Quran face and the plate's color.
struct LegendLetters: View {
    @Environment(\.appearance) private var appearance
    let text: String
    var size: CGFloat = 23

    /// The reader's face, except the Hafs mushaf face, which writes a lone ي bare (the mushaf's final
    /// ya): its prose twin dots it, so a letter shown alone is the letter the rule is about.
    static func face(_ appearance: AppearanceEnvironment) -> String {
        let face = appearance.quranDisplayFace
        return face == Settings.hafsUthmaniFontName
            ? Settings.drawableArabicFontName(Settings.hafsUthmaniProseFontName) : face
    }

    var body: some View {
        // A fixed size: the plate it stands on is sized by the layout, not by the text size.
        Text(text)
            .font(appearance.quranUsesCustomArabicFace ? Font.custom(Self.face(appearance), fixedSize: size) : .system(size: size * 0.8))
            .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 4)
            // The name beside it says it.
            .accessibilityHidden(true)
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

/// One entry of a legend page. `beside`: the plate at the side of its words, for a page of many
/// (every tajweed rule); under the plate, for a page of few, which has the room to be large.
struct LegendTile<Plate: View>: View {
    let title: String
    var subtitle: String? = nil
    var arabic: String? = nil
    var count: String? = nil
    let color: Color
    /// Its color is switched off: grey, with the eye that says so.
    var dimmed = false
    var beside = false
    @ViewBuilder let plate: () -> Plate

    private var ink: Color { dimmed ? .secondary : color }

    var body: some View {
        let shape = LegendMetrics.tile
        Group {
            if beside {
                HStack(alignment: .top, spacing: 9) {
                    LegendPlate(color: ink, content: plate)
                        .frame(width: LegendMetrics.rowPlate, height: LegendMetrics.rowPlate)
                    words(alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(9)
            } else {
                VStack(spacing: 7) {
                    LegendPlate(color: ink, content: plate)
                        .frame(height: LegendMetrics.topPlate)
                    words(alignment: .center)
                        .padding(.horizontal, 4)
                }
                .padding(6)
                .padding(.bottom, 4)
            }
        }
        // As tall as the tile beside it, the words at the top.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: beside ? .topLeading : .top)
        .background(shape.fill(dimmed ? Color.primary.opacity(0.04) : color.opacity(0.08)))
        .overlay(shape.strokeBorder(dimmed ? Color.primary.opacity(0.1) : color.opacity(0.25), lineWidth: 1))
        .contentShape(shape)
    }

    private func words(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(dimmed ? Color.secondary : Color.primary)
                // Two words take two lines; a single word wider than the tile shrinks a little instead of
                // breaking with a hyphen.
                .lineLimit(title.contains(" ") ? nil : 1)
                .minimumScaleFactor(0.8)
            if let arabic {
                Text(arabic)
                    .arabicName(.caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            if let subtitle {
                QuotedArabicText(subtitle, .caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            if count != nil || dimmed {
                HStack(spacing: 6) {
                    if let count { LegendCount(text: count, color: ink) }
                    if dimmed {
                        Image(systemName: "eye.slash")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.secondaryOnGlass)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.top, 3)
            }
        }
        .multilineTextAlignment(alignment == .center ? .center : .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Tiles two a row (one a row at the accessibility text sizes), both as tall as the taller, and an odd
/// last tile the whole row, so no row ends in a hole.
struct LegendTileRows<Item: Identifiable, Tile: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let items: [Item]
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
