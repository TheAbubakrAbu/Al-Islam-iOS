#if os(iOS)
import SwiftUI

// What both word cards are made of: the Hafs word study (`WordMeaningSheet`) and the card of a word in another
// riwayah (`RiwayahWordSheet`). One look, so a reader who knows the one knows the other (Abu, 2027-01-01).

// MARK: - The head of the card

/// The ayah the word is in, and which of its words it is.
struct WordCardHeading: View {
    @Environment(\.appearance) private var appearance
    let reference: String
    let place: Int
    let total: Int

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(reference)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(appearance.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 12)
                .frame(minHeight: 30)
                .background(Capsule().fill(appearance.accent.opacity(0.15)))
            Spacer(minLength: 6)
            Text("Word \(place) of \(total)")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(minHeight: 26)
                .background(Capsule().fill(Color.primary.opacity(0.08)))
        }
    }
}

/// The word, how it is said, then what it means (the order a reader works in), on one lit card (Abu, 2026-12-09:
/// "make it look prettier and more pills and capsules").
struct WordCardHero: View {
    @Environment(\.appearance) private var appearance
    let styled: AttributedString?
    let plain: String
    let fontName: String
    /// The reader's Arabic size, which the word stands over.
    let fontSize: CGFloat
    let latin: String
    /// "" says that none is recorded.
    let meaning: String
    /// The word and how it is painted: a new one is a new text view.
    let identity: String

    var body: some View {
        VStack(spacing: 10) {
            SelectableWordText(
                styled: styled,
                plain: plain,
                font: UIFont(name: fontName, size: fontSize + 18) ?? .roundedSystemFont(ofSize: fontSize + 18),
                lineSpacing: 6
            )
            .id(identity)

            if !latin.isEmpty {
                Text(latin)
                    .font(.subheadline.italic().weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 30)
                    .background(ChipShape(.subheadline).fill(appearance.accent.opacity(0.15)))
                    .leftToRightContent()
            }
            // The English gloss keeps its own direction in the Arabic interface (its parentheses, "(of) Allah",
            // would mirror otherwise); the empty notice follows the interface.
            Text(meaning.isEmpty ? String(localized: "No meaning recorded for this word.") : meaning)
                .font(.title3.weight(.semibold))
                .foregroundColor(meaning.isEmpty ? .secondary : .primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .leftToRightContent(!meaning.isEmpty)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [appearance.accent.opacity(0.17), appearance.accent.opacity(0.04)],
                                     startPoint: .top, endPoint: .bottom))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(appearance.accent.opacity(0.22), lineWidth: 1)
        )
        .background(GeometryReader { geometry in
            Color.clear.preference(key: WordCardBottomKey.self, value: geometry.frame(in: .global).maxY)
        })
    }
}

// MARK: - The ayah's words

/// One chip per word of the ayah (ornaments like ۞ skipped), word 1 on the RIGHT as the line reads; the card's word is
/// filled and kept centred.
struct WordCardStrip: View {
    struct Word: Identifiable {
        let token: Int
        let text: String
        var id: Int { token }

        /// The ayah's words as the strip and the steps count them.
        static func all(_ tokens: [String], shown: (String) -> String) -> [Word] {
            tokens.enumerated().compactMap { index, token in
                isOrnament(token) ? nil : Word(token: index, text: shown(token))
            }
        }

        static func isOrnament(_ token: String) -> Bool {
            token.removingArabicDiacriticsAndSigns.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    @Environment(\.appearance) private var appearance
    let words: [Word]
    let selected: WordLocation
    let fontName: String
    let choose: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("WORDS IN THIS AYAH")
                .font(.caption2.weight(.semibold))
                .tracking(AppLanguage.letterSpacing(0.8))
                .foregroundStyle(.secondary)
                .padding(.horizontal)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(words) { word in
                            let isOn = word.token == selected.token
                            Button {
                                Settings.shared.hapticFeedback()
                                choose(word.token)
                            } label: {
                                Text(word.text)
                                    .font(.custom(fontName, size: 22))
                                    .arabicFontDesign(custom: true)
                                    .foregroundColor(isOn ? .white : .primary)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 2)
                                    .frame(minHeight: 46)
                                    .background(
                                        Capsule()
                                            .fill(isOn ? appearance.accent : Color.primary.opacity(0.07))
                                    )
                                    .overlay(Capsule().strokeBorder(Color.primary.opacity(isOn ? 0 : 0.08), lineWidth: 0.5))
                            }
                            .buttonStyle(.plain)
                            .id(word.token)
                            .accessibilityLabel(word.text)
                            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                    .padding(.horizontal)
                }
                .environment(\.layoutDirection, .rightToLeft)
                .onAppear { proxy.scrollTo(selected.token, anchor: .center) }
                .onChange(of: selected) { location in
                    withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(location.token, anchor: .center) }
                }
            }
        }
    }
}

// MARK: - The pages

/// The pinned tab pills, on the bar material so the pages scroll cleanly under them. Titles only (icons pushed the
/// fifth tab off the edge), and the chosen one is scrolled into view.
struct WordCardTabs<Page: Hashable & Identifiable>: View {
    @Environment(\.appearance) private var appearance
    let pages: [Page]
    let title: (Page) -> String
    @Binding var selection: Page

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(pages) { item in
                        let isOn = item == selection
                        Button {
                            Settings.shared.hapticFeedback()
                            withAnimation(.easeInOut(duration: 0.2)) { selection = item }
                        } label: {
                            Text(title(item))
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .foregroundColor(isOn ? .white : appearance.accent)
                                .padding(.horizontal, 13)
                                .frame(minHeight: 36)
                                .background(
                                    Capsule().fill(isOn ? appearance.accent : appearance.accent.opacity(0.12))
                                )
                        }
                        .buttonStyle(.plain)
                        .id(item)
                        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { item in
                withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo(item, anchor: .center) }
            }
        }
        .background(.bar)
    }
}

// MARK: - The pinned preview

/// The word kept in sight once its own card has scrolled off (Abu, 2026-12-29: "when I scroll down I still want the
/// preview to show at the top but we obviously have to shrink the preview so I can always see the word then play and
/// share buttons and allow me to switch words"): the word and its meaning, small, between its two actions, and the
/// words on either side of it at the two ends. The next word is on the left, where the line has it. A tap on the word
/// goes back up to its card.
struct WordCardPreview: View {
    struct Action {
        let symbol: String
        let label: String
        let run: () -> Void
    }

    @Environment(\.appearance) private var appearance
    /// The two actions' discs.
    @ScaledMetric(relativeTo: .caption) private var disc: CGFloat = 44

    let styled: AttributedString?
    let plain: String
    let fontName: String
    let meaning: String
    /// Listen, before the word; nil where nothing can say it.
    var leading: Action? = nil
    /// Share or Copy, after it.
    var trailing: Action? = nil
    /// The token of the word before and of the word after; nil at the ayah's ends.
    let previous: Int?
    let next: Int?
    let choose: (Int) -> Void
    let goUp: () -> Void

    /// The words either side of `token`, as the strip has them.
    static func neighbours(of token: Int, in words: [WordCardStrip.Word]) -> (previous: Int?, next: Int?) {
        guard let place = words.firstIndex(where: { $0.token == token }) else { return (nil, nil) }
        return (place > 0 ? words[place - 1].token : nil, place + 1 < words.count ? words[place + 1].token : nil)
    }

    var body: some View {
        HStack(spacing: 2) {
            step("chevron.left", label: String(localized: "Next Word"), to: next)
            if let leading { button(leading) }
            Button {
                Settings.shared.hapticFeedback()
                goUp()
            } label: {
                VStack(spacing: 0) {
                    // The Quran face's line is taller than its letters: it keeps its own height (or the word
                    // would shrink to fit a short slot) and stands centred in a slot the letters fill.
                    Text(styled ?? AttributedString(plain))
                        .font(.custom(fontName, size: 24))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(height: 34)
                    if !meaning.isEmpty {
                        Text(meaning)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .leftToRightContent()
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(meaning.isEmpty ? plain : "\(plain), \(meaning)"))
            .accessibilityHint(Text("Goes back up to the word"))
            if let trailing { button(trailing) }
            step("chevron.right", label: String(localized: "Previous Word"), to: previous)
        }
        // The line's own order whatever the interface's: the next word stays on the left.
        .environment(\.layoutDirection, .leftToRight)
        .padding(.horizontal, 6)
        .frame(maxHeight: .infinity)
        .background(.bar)
    }

    /// The disc is the whole 44 point target, and it grows with the text as its symbol does. At 36 with a small symbol
    /// the two looked cut off by their own discs (Abu, 2026-12-29: "Share and play look kinda small with padding like
    /// padding cutting it off").
    private func button(_ action: Action) -> some View {
        Button(action: action.run) {
            Image(systemName: action.symbol)
                .font(.system(size: disc * 0.45, weight: .semibold))
                .foregroundColor(appearance.accent)
                .frame(width: disc, height: disc)
                .background(Circle().fill(appearance.accent.opacity(0.15)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(action.label))
    }

    /// The words either side, at the two ends: a bare chevron, so the two actions beside the word stand out.
    private func step(_ system: String, label: String, to token: Int?) -> some View {
        Button {
            guard let token else { return }
            Settings.shared.hapticFeedback()
            choose(token)
        } label: {
            Image(systemName: system)
                .font(.body.weight(.semibold))
                .foregroundColor(token != nil ? appearance.accent : Color.secondary.opacity(0.4))
                .frame(width: 38, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(token == nil)
        .accessibilityLabel(Text(label))
    }
}

/// Bottom-of-card anchor for headless verification. The across-the-riwayat and by-qiraah blocks
/// sit well below the fold of both word cards, and the simulator cannot be scrolled from a script,
/// so `-scrollWordCardToEnd` parks the card at its end once it has laid out. DEBUG only; in
/// release both the anchor and the modifier compile away to the view itself.
let wordCardEndAnchorID = "wordCardEnd"
/// The top of the Tajweed page's LETTER BY LETTER card and of the Simple page, for `-scrollWordCardToPage`.
let wordPageAnchorID = "wordPageTop"
/// The top of the LETTERS IN THIS WORD card, for `-scrollWordCardToLetters`.
let wordLettersAnchorID = "wordLettersTop"
/// The tab bar and the page under it, for `-scrollWordCardToTabs` (any page: the anchors above sit
/// inside pages the lazy stack has not built while they are off screen).
let wordTabsAnchorID = "wordTabsTop"
/// The word's own card at the head of the word card: the pinned preview's word scrolls back to it.
let wordCardTopAnchorID = "wordCardTop"

/// Whether the word's own card has scrolled off the top of the word card, so the small preview stands in for
/// it. Only that preview watches this, so a flip redraws one row and not the whole card.
final class WordPreviewPin: ObservableObject {
    @Published private(set) var isOn = false

    /// The bottom of the word's card and the top of the scrolling area, both in the screen's coordinates.
    var cardBottom: CGFloat = .greatestFiniteMagnitude { didSet { update() } }
    var top: CGFloat = 0 { didSet { update() } }

    /// In once the card's words have gone under the bar: the band is a see-through material, and brought in
    /// sooner it showed the card's large meaning through its own small one. Two lines a little apart, so a card
    /// resting on one cannot flick the preview in and out.
    private func update() {
        let showing = cardBottom - top
        if !isOn, showing < 18 {
            withAnimation(.easeOut(duration: 0.15)) { isOn = true }
        } else if isOn, showing > 28 {
            withAnimation(.easeOut(duration: 0.15)) { isOn = false }
        }
    }
}

/// The bottom edge of the word's own card on the screen; nil while the lazy stack has let the card go, which
/// it only does far above the fold, so the last answer stands.
struct WordCardBottomKey: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = nextValue() ?? value }
}

/// The top edge of the word card's scrolling area on the screen, under its bar.
struct WordCardTopKey: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = nextValue() ?? value }
}

/// The band over the word card's pages, where the small preview stands once the word's own card has gone. It is
/// always there and always as tall, clear and out of the finger's way until then, so the pages never move when
/// the preview comes or goes (an inset that appeared pushed them down by its height). Its top edge is the top
/// of the scrolling area.
struct WordPreviewBand<Preview: View>: View {
    @ObservedObject var pin: WordPreviewPin
    let height: CGFloat
    @ViewBuilder let preview: () -> Preview

    var body: some View {
        // Empty until then, and not merely unseen: a row at no opacity still stood in VoiceOver's list.
        ZStack {
            if pin.isOn {
                preview()
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(GeometryReader { geometry in
            Color.clear.preference(key: WordCardTopKey.self, value: geometry.frame(in: .global).minY)
        })
    }
}

extension View {
    func scrollsToWordCardEnd(_ proxy: ScrollViewProxy) -> some View {
        #if DEBUG
        return onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-scrollWordCardToPage") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    proxy.scrollTo(wordPageAnchorID, anchor: .top)
                }
            }
            if arguments.contains("-scrollWordCardToTabs") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    proxy.scrollTo(wordTabsAnchorID, anchor: .top)
                }
            }
            if arguments.contains("-scrollWordCardToLetters") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    proxy.scrollTo(wordLettersAnchorID, anchor: .top)
                }
            }
            guard arguments.contains("-scrollWordCardToEnd") else { return }
            // Again once the riwayat comparison has landed and grown the card: one scroll at 1.5 s
            // left a slow comparison's blocks below the fold.
            for delay in [1.5, 4, 8] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    proxy.scrollTo(wordCardEndAnchorID, anchor: .bottom)
                }
            }
        }
        #else
        return self
        #endif
    }
}

/// Pills in rows, each row centred and one height: the word card's facts under its hero, and its buttons.
struct CenteredPillFlow: Layout {
    var spacing: CGFloat = 6

    private func rows(_ subviews: Subviews, width: CGFloat) -> [[(index: Int, size: CGSize)]] {
        var rows: [[(index: Int, size: CGSize)]] = [[]]
        var x: CGFloat = 0
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if !rows[rows.count - 1].isEmpty, x + size.width > width {
                rows.append([])
                x = 0
            }
            rows[rows.count - 1].append((index, size))
            x += size.width + spacing
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var height: CGFloat = 0
        var widest: CGFloat = 0
        let all = rows(subviews, width: width)
        for (index, row) in all.enumerated() {
            var rowWidth: CGFloat = 0
            var rowHeight: CGFloat = 0
            for item in row {
                rowWidth += item.size.width
                rowHeight = max(rowHeight, item.size.height)
            }
            rowWidth += spacing * CGFloat(max(row.count - 1, 0))
            widest = max(widest, rowWidth)
            height += rowHeight + (index > 0 ? spacing : 0)
        }
        return CGSize(width: proposal.width ?? widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            var rowWidth: CGFloat = 0
            var rowHeight: CGFloat = 0
            for item in row {
                rowWidth += item.size.width
                rowHeight = max(rowHeight, item.size.height)
            }
            rowWidth += spacing * CGFloat(max(row.count - 1, 0))
            var x = bounds.minX + (bounds.width - rowWidth) / 2
            for item in row {
                subviews[item.index].place(at: CGPoint(x: x, y: y + rowHeight / 2), anchor: .leading,
                                           proposal: ProposedViewSize(width: item.size.width, height: rowHeight))
                x += item.size.width + spacing
            }
            y += rowHeight + spacing
        }
    }
}
#endif
