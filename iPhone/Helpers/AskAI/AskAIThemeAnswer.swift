#if os(iOS)
import SwiftUI

// A theme's answer on screen (Docs/Product/Ask AI Themes Plan.md, section 11): the layout Abu picked
// from six real screens on 2026-12-22. What it says is `AskAIThemeAnswer`, laid out ahead of the view by
// `AskAIThemeComposer`.

/// The theme's name, its opening, and one section at a time: what its passages teach, in a sentence or
/// two with their numbers, then the passages' own words, each a door to the whole passage, and the
/// answer on IslamQA a view was taken from. Under them, how much of the theme is here, the two doors
/// onward and the themes beside it.
@available(iOS 16.0, *)
struct AskAIThemeAnswerView: View {
    let answer: AskAIThemeAnswer
    let sources: [AskAISource]
    /// The last answer in the conversation: the only one a reader goes on from.
    let isLast: Bool
    /// Carries the help line: written for someone who may be in distress.
    let offersHelp: Bool
    let onDeeper: () async -> Void
    let onRelated: (Int) -> Void
    /// Ask the model to answer instead, when this is not what was asked.
    let onWrite: () -> Void

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    /// The sections whose further passages are shown.
    @State private var unfolded: Set<Int> = []
    @State private var isDeepening = false

    /// Passages in view under a section; the rest fold behind one row.
    private static let rowsAtOnce = 3
    private static let relatedAtOnce = 4

    private var accent: Color { settings.accentColor.color }
    private var shelf: Int? { ThemeAtlas.shared.authoredShelf(key: answer.key) }
    /// For someone in distress, or being hurt at home (a theme that stands alone): no counts, and no
    /// other subject put beside it. "Discord between spouses" was the first theme offered under "Cruelty
    /// in marriage".
    private var isGentle: Bool { offersHelp || shelf.flatMap { ThemeAtlas.shared.shelf($0)?.standsAlone } == true }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            title
            if !answer.opening.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    AskAIAnswerProse(text: AskAIThemeAnswer.prose(answer.opening))
                    if !answer.openingPages.isEmpty {
                        VStack(alignment: .leading, spacing: 0) { pages(answer.openingPages) }
                            .background(card)
                    }
                }
            }
            ForEach(answer.sections) { section in
                VStack(alignment: .leading, spacing: 8) {
                    Text(section.label)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if !section.sentences.isEmpty { AskAIAnswerProse(text: section.prose) }
                    rows(of: section)
                }
            }
            if !isGentle {
                Label("\(answer.shown) of \(max(answer.shown, answer.total)) passages in this theme", systemImage: "books.vertical")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            doors
            if isLast, !answer.isOpened, !isGentle { otherwise }
            if isLast, !isGentle { related }
        }
    }

    // MARK: Parts

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(String(localized: "Theme").localizedUppercase)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(answer.title)
                .font(.title3.weight(.bold))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var card: some View { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)) }

    /// Where a view the sentences give is set out in full, with its evidence: the answer on IslamQA. It
    /// leaves the app, so it carries the arrow a source under an article does.
    private func pages(_ places: [String]) -> some View {
        ForEach(places, id: \.self) { place in
            if let url = AskAIThemeAnswer.IslamQA.url(place) {
                Link(destination: url) {
                    HStack(spacing: 10) {
                        (Text("Explained on IslamQA").foregroundColor(accent).fontWeight(.semibold) + Text(verbatim: "  ")
                         + Text(verbatim: AskAIThemeAnswer.IslamQA.number(place).localizedDigits).foregroundColor(.secondary))
                            .font(.footnote)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.forward")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if place != places.last { Divider().padding(.leading, 12) }
            }
        }
    }

    /// The section's passages: their words first, then the number the sentences point at and where
    /// they are from. The whole passage is one tap away.
    private func rows(of section: AskAIThemeAnswer.Section) -> some View {
        let isOpen = unfolded.contains(section.id)
        // One passage more is shown, not folded: the fold would take its room.
        let runs = section.runs.filter { $0.allSatisfy { sources.indices.contains($0.number - 1) } }
        let folds = runs.count > Self.rowsAtOnce + 1
        let shown = folds && !isOpen ? Array(runs.prefix(Self.rowsAtOnce)) : runs
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(shown, id: \.first?.number) { run in
                passage(run, sources: run.map { sources[$0.number - 1] })
                if run.first?.number != shown.last?.first?.number || (folds && !isOpen) { Divider().padding(.leading, 12) }
            }
            if folds, !isOpen {
                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.2)) { _ = unfolded.insert(section.id) }
                } label: {
                    HStack(spacing: 10) {
                        Text("\(runs.dropFirst(shown.count).joined().count) more passages")
                            .font(.footnote.weight(.semibold))
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(accent)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if !section.pages.isEmpty {
                Divider().padding(.leading, 12)
                pages(section.pages)
            }
        }
        .background(card)
    }

    /// One passage, or verses that make one sentence together: they open at the first.
    @ViewBuilder
    private func passage(_ run: [AskAIThemeAnswer.Row], sources: [AskAISource]) -> some View {
        if let source = sources.first {
            passage(words: run.map(\.words).joined(separator: " "), numbers: run.map { "\($0.number)".localizedDigits }.joined(separator: ", "),
                    title: source.title + Self.range(sources), opens: source,
                    copy: "\u{201C}" + sources.map(\.text).joined(separator: " ") + "\u{201D}\n" + source.reference + Self.range(sources))
        }
    }

    /// "\u{2013}6" after "107:4".
    private static func range(_ sources: [AskAISource]) -> String {
        guard sources.count > 1, case .ayah(_, let last)? = sources.last?.kind else { return "" }
        return "\u{2013}\(last)"
    }

    private func passage(words: String, numbers: String, title: String, opens source: AskAISource, copy: String) -> some View {
        NavigationLink {
            LazyDestination { AskAISourceDestination.view(for: source) }
        } label: {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    // As the app's own text has it: English, whatever the interface's language.
                    Text(verbatim: "\u{201C}" + words + "\u{201D}")
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .leftToRightContent(true)
                    Text(verbatim: numbers + "  " + title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(accent)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                settings.hapticFeedback()
                AppClipboard.copy(copy)
            } label: {
                Label("Copy Passage", systemImage: "doc.on.doc")
            }
        }
    }

    /// Go Deeper brings the theme's next sections (the likelier next step, so it carries the accent);
    /// Browse the Theme opens every passage filed under it. One row, one height; one above the
    /// other when the words do not fit side by side.
    @ViewBuilder
    private var doors: some View {
        if shelf != nil {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { doorButtons }
                    .lineLimit(1)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 8) { doorButtons }.environment(\.lineLimit, nil)
            }
        }
    }

    @ViewBuilder
    private var doorButtons: some View {
        // Words alone: a short label says it more clearly than an icon would (buttons.md).
        if isLast, !answer.remaining.isEmpty {
            Button {
                guard !isDeepening else { return }
                settings.hapticFeedback()
                isDeepening = true
                Task {
                    await onDeeper()
                    isDeepening = false
                }
            } label: {
                doorLabel(Text("Go Deeper"))
            }
            .buttonStyle(.bordered)
            .tint(accent)
        }
        #if HAS_QURAN || HAS_HADITH
        if let shelf {
            NavigationLink {
                LazyDestination { AskAIThemePage(shelf: shelf) }
            } label: {
                doorLabel(Text("Browse the Theme"))
            }
            .buttonStyle(.bordered)
            .tint(.secondary)
        }
        #endif
    }

    private func doorLabel(_ text: Text) -> some View {
        text
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The way out when the theme is not what was asked: a question can be filed under the wrong
    /// one, and the reader sees that before the app does.
    private var otherwise: some View {
        Button {
            settings.hapticFeedback()
            onWrite()
        } label: {
            (Text("Not what you asked?").foregroundColor(.secondary) + Text(verbatim: " ")
             + Text("Let the AI write an answer").foregroundColor(accent).fontWeight(.semibold))
                .font(.footnote)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var related: some View {
        let themes = (shelf.flatMap { ThemeAtlas.shared.shelf($0)?.related } ?? []).prefix(Self.relatedAtOnce)
            .compactMap { index in ThemeAtlas.shared.shelf(index).map { (shelf: index, title: $0.title) } }
        if !themes.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("RELATED")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                AskAIChipFlow(spacing: 8) {
                    ForEach(themes, id: \.shelf) { theme in
                        Button {
                            settings.hapticFeedback()
                            onRelated(theme.shelf)
                        } label: {
                            Text(theme.title)
                                .font(.subheadline)
                                .foregroundStyle(accent)
                                .multilineTextAlignment(.leading)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(accent.opacity(0.14)))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

/// Chips set one after another, wrapping to the next line at the card's edge.
@available(iOS 16.0, *)
private struct AskAIChipFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        place(subviews, in: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, point) in place(subviews, in: bounds.width).points.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y),
                                  proposal: ProposedViewSize(width: min(bounds.width, subviews[index].sizeThatFits(.unspecified).width), height: nil))
        }
    }

    private func place(_ subviews: Subviews, in width: CGFloat) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            var size = subview.sizeThatFits(.unspecified)
            if size.width > width { size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if x > 0, x + size.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            row = max(row, size.height)
            widest = max(widest, x - spacing)
        }
        return (points, CGSize(width: widest, height: y + row))
    }
}

#if DEBUG
/// `-askAIThemeScroll <points>`: once the card has its height, the transcript is scrolled that many
/// points down from its top, for shooting a long card in pages without a finger. The console line
/// says where it landed.
struct AskAIDebugScroll: UIViewRepresentable {
    /// The card holds its answer: its height is final a moment later.
    let isReady: Bool

    final class Coordinator { var scrolled = false }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        let arguments = ProcessInfo.processInfo.arguments
        guard isReady, !context.coordinator.scrolled,
              let index = arguments.firstIndex(of: "-askAIThemeScroll"), arguments.indices.contains(index + 1),
              let points = Double(arguments[index + 1]) else { return }
        context.coordinator.scrolled = true
        // Three times: the transcript pins itself to its foot again when the follow-up chips arrive.
        for delay in [3.0, 6.0, 9.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak view] in
                guard let view else { return }
                var parent = view.superview
                while let current = parent, !(current is UIScrollView) { parent = current.superview }
                guard let scroll = parent as? UIScrollView else { return }
                let limit = max(-scroll.adjustedContentInset.top, scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height)
                scroll.setContentOffset(CGPoint(x: 0, y: min(limit, points - scroll.adjustedContentInset.top)), animated: false)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 9) { [weak view] in
            guard let view else { return }
            var parent = view.superview
            while let current = parent, !(current is UIScrollView) { parent = current.superview }
            guard let scroll = parent as? UIScrollView else { return }
            let top = view.convert(CGPoint.zero, to: scroll).y
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                print("ASKAI THEME CARD: top \(Int(top)) height \(Int(view.bounds.height)) content \(Int(scroll.contentSize.height)) offset \(Int(scroll.contentOffset.y)) inset \(Int(scroll.adjustedContentInset.top)) \(Int(scroll.adjustedContentInset.bottom)) screen \(Int(scroll.bounds.height))")
            }
        }
    }
}
#endif
#endif
