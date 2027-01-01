import SwiftUI

/// The Footnotes button, beside the caption that names a translation or under a hadith, and what it opens: the notes
/// in a quiet panel of their own, which unrolls where it stands (`GrowsInPlace`).
///
/// Abu, 2026-12-29: "Footnotes just are weird and glitchy and don't look good and when I open anything and it expands
/// within a list row it does a weird animation ... and when I click on the number nothing happens." Until then the
/// button was a word in the accent, the notes ran on under it in gray at the text's own edge, and the row jumped.
struct FootnotesDisclosure<Caption: View, Notes: View>: View {
    var alignment: HorizontalAlignment = .leading
    /// How many notes there are. None draws the caption alone.
    let count: Int
    /// The caption's size: the button is set in it.
    let size: CGFloat
    let accent: Color
    /// Open until the reader closes them: a search found its words in a note, or the note is a caution.
    var startsOpen = false
    @ViewBuilder let caption: () -> Caption
    @ViewBuilder let notes: () -> Notes

    /// Nil until the button is touched.
    @State private var choice: Bool?
    private var isOpen: Bool { choice ?? (startsOpen || FootnoteStyle.opensAll) }

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                caption()
                if count > 0 { button }
            }
            if count > 0 {
                GrowsInPlace(isOpen: isOpen) {
                    notes()
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(accent.opacity(0.08)))
                        .padding(.top, 6)
                }
            }
        }
        // Closed by hand before a search: they open again when it finds its words in them (2026-12-28).
        .onChange(of: startsOpen) { opens in if opens, choice == false { choice = nil } }
    }

    /// The look of the reader's other small doors (`SimilarAyahCountChip`): the accent on a wash of it.
    private var button: some View {
        Button {
            Settings.shared.hapticFeedback()
            let opens = !isOpen
            RowGrowth.toggle { choice = opens }
        } label: {
            // On the word's baseline: a centered row answers with the chevron's own, and the word then hung under
            // the caption beside it. The chevron stands at half a capital's height.
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("Footnotes")
                if count > 1 {
                    Text(verbatim: String(count).localizedDigits)
                        .monospacedDigit()
                        .opacity(0.7)
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: size * 0.65, weight: .bold))
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + size * 0.35 }
                    .accessibilityHidden(true)
            }
            .font(.system(size: size * 0.92, weight: .semibold))
            .foregroundColor(accent)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, size * 0.6)
            .padding(.vertical, size * 0.24)
            .background(Capsule().fill(accent.opacity(0.12)))
            // A caption-sized word with a finger-sized target.
            .padding(10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .padding(-10)
        .accessibilityValue(isOpen ? Text("Expanded") : Text("Collapsed"))
    }
}

extension FootnotesDisclosure where Caption == EmptyView {
    init(alignment: HorizontalAlignment = .leading, count: Int, size: CGFloat, accent: Color, startsOpen: Bool = false,
         @ViewBuilder notes: @escaping () -> Notes) {
        self.init(alignment: alignment, count: count, size: size, accent: accent, startsOpen: startsOpen, caption: { EmptyView() }, notes: notes)
    }
}

/// The notes themselves: each number in a column of its own, and its note beside it.
struct FootnoteList: View {
    let notes: [Footnote]
    let size: CGFloat
    let accent: Color
    /// What a search paints, and the spans it found in each note.
    var term: String = ""
    var spans: [[NSRange]] = []

    private static func label(_ note: Footnote) -> String? {
        note.mark ?? note.number.map { String($0).localizedDigits }
    }

    /// As wide as the widest number, so the notes stand under one another.
    private var column: CGFloat {
        CGFloat(notes.compactMap { Self.label($0)?.count }.max() ?? 0) * size * 0.6
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(notes.enumerated()), id: \.offset) { index, note in
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    if let label = Self.label(note) {
                        Text(verbatim: label)
                            .font(.system(size: size * 0.92, weight: .semibold))
                            .monospacedDigit()
                            .foregroundColor(accent)
                            .fixedSize()
                            .frame(minWidth: column, alignment: .leading)
                    }
                    HighlightedSnippet(
                        source: note.text, term: term, font: .system(size: size), accent: accent, fg: .secondary,
                        extraHighlightRanges: spans.indices.contains(index) ? spans[index] : []
                    )
                    .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .multilineTextAlignment(.leading)
        .lineLimit(nil)
    }
}

// MARK: - A number that is tapped

extension View {
    /// The raised numbers in this text open their notes, each on a card at its number.
    func opensFootnotes(_ notes: [Footnote], accent: Color) -> some View {
        opensFootnotes(Set(notes.compactMap(\.number)), accent: accent) { number in
            Text(verbatim: notes.first { $0.number == number }?.text ?? "")
                .font(.subheadline)
                .multilineTextAlignment(.leading)
        }
    }

    /// The same for notes drawn another way (Bulugh al-Maram's Arabic).
    @ViewBuilder
    func opensFootnotes<Note: View>(_ numbers: Set<Int>, accent: Color, @ViewBuilder note: @escaping (Int) -> Note) -> some View {
        #if os(iOS)
        if numbers.isEmpty { self } else { modifier(FootnoteOpener(numbers: numbers, accent: accent, note: note)) }
        #else
        self
        #endif
    }
}

#if os(iOS)
/// Hears the links `FootnoteStyle.marked` and `FootnoteStyle.linking` set, and raises the note's card at the number.
private struct FootnoteOpener<Note: View>: ViewModifier {
    let numbers: Set<Int>
    let accent: Color
    let note: (Int) -> Note

    @Environment(\.openURL) private var openElsewhere
    @State private var tapped: FootnoteStyle.Tapped?
    @State private var isShown = false

    func body(content: Content) -> some View {
        content
            .environment(\.openURL, OpenURLAction { url in
                guard let found = FootnoteStyle.tapped(url) else {
                    openElsewhere(url)
                    return .handled
                }
                guard numbers.contains(found.number) else { return .discarded }
                Settings.shared.hapticFeedback()
                // The number that raised the card puts it away.
                isShown = !(isShown && tapped == found)
                tapped = found
                return .handled
            })
            // The card's place is asked for once a number has been tapped, and by a copy of the text laid out in the
            // same room: read on every row, the text's layout would be worked out for each ayah that scrolls by.
            .overlay {
                if let tapped {
                    FootnoteAnchor(place: tapped.place, isShown: $isShown, text: content) {
                        FootnoteCard(number: tapped.number, accent: accent) { note(tapped.number) }
                    }
                    .id(tapped)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
    }
}

/// Stands at one number of the text, for its card to point at. Before iOS 17 a text does not say where its letters are,
/// and the card points at the text.
private struct FootnoteAnchor<Content: View, Card: View>: View {
    let place: Int
    @Binding var isShown: Bool
    let text: Content
    @ViewBuilder let card: () -> Card

    var body: some View {
        if #available(iOS 17.0, *) {
            text
                .opacity(0)
                .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                    GeometryReader { proxy in
                        let spot = Self.spot(of: place, in: layouts, proxy) ?? CGRect(origin: .zero, size: proxy.size)
                        Color.clear
                            .frame(width: spot.width, height: spot.height)
                            .cardPopover(isPresented: $isShown, card: card)
                            .position(x: spot.midX, y: spot.midY)
                    }
                }
        } else {
            Color.clear.cardPopover(isPresented: $isShown, card: card)
        }
    }

    /// Where the letter at `place` is drawn. A letter's index only says how far it is from another's, so the first one of
    /// the text is found first.
    @available(iOS 17.0, *)
    private static func spot(of place: Int, in layouts: Text.LayoutKey.Value, _ proxy: GeometryProxy) -> CGRect? {
        for anchored in layouts {
            let slices = anchored.layout.flatMap { line in line.flatMap { run in Array(run) } }
            guard let first = slices.compactMap({ $0.characterIndices.min() }).min() else { continue }
            guard let slice = slices.first(where: { $0.characterIndices.contains { first.distance(to: $0) == place } }) else { continue }
            let origin = proxy[anchored.origin]
            return slice.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y)
        }
        return nil
    }
}

/// One note on a card, its number above it. Its own height where there is room, and a scroll where there is not.
private struct FootnoteCard<Note: View>: View {
    let number: Int
    let accent: Color
    @ViewBuilder let note: () -> Note

    var body: some View {
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }.padding(.vertical, 1)
        }
        .popoverCardWidth(330)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Footnote \(number)")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(accent)
            note()
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}
#endif
