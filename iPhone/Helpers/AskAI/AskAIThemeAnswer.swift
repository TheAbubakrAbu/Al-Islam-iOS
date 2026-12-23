import SwiftUI

// DEBUG only until the layout is chosen (Ask AI Themes Plan, decision 4): the three layouts are
// shown as real screens with `-askAIThemeLayout a|b|c|d|e|f`. Its words are written `verbatim` so the
// string catalog gains nothing from a design that may not ship; they become catalog strings when
// the chosen layout is built.
#if os(iOS) && DEBUG
/// A broad answer laid out by its theme (Docs/Product/Ask AI Themes Plan.md, section 4.4): the
/// theme's name, a short opening, one section per facet with what its passages teach and the
/// passages themselves, how much of the theme was read, and the doors onward.
///
/// Who writes what: the app writes the name, the headings, the quotations and every count; the
/// model writes only the opening and each section's sentences.
struct AskAIThemeAnswer: Equatable {
    struct Sentence: Equatable {
        let text: String
        /// The passages it rests on, by their number in the whole answer (from 1).
        let numbers: [Int]
    }

    struct Section: Identifiable, Equatable {
        let id: Int
        let label: String
        var sentences: [Sentence]
        var sources: [AskAISource]
        /// The number of the section's first passage in the whole answer.
        var firstNumber: Int
        /// The words of each passage that carry the section's point, exactly as the passage has them
        /// (one per source, in order; empty when a passage has none picked out).
        var keyLines: [String] = []

        /// The sentences as the answer's prose is written: each followed by its "[n]" marks.
        var prose: String {
            sentences.map { $0.text + " " + $0.numbers.map { "[\($0)]" }.joined() }.joined(separator: " ")
        }
    }

    var title: String
    var opening: String
    var sections: [Section]
    var readVerses = 0
    var totalVerses = 0
    var readNarrations = 0
    var totalNarrations = 0
    /// The titles of the themes beside this one.
    var related: [String] = []
    /// Facets the theme has that this answer has not read yet: what Go Deeper brings.
    var unread: [String] = []

    /// "Read 5 of 310 verses and 4 of 151 narrations on this theme." Written by the app.
    var countLine: String? {
        var parts: [String] = []
        if readVerses > 0 { parts.append("\(readVerses) of \(max(readVerses, totalVerses)) verses") }
        if readNarrations > 0 { parts.append("\(readNarrations) of \(max(readNarrations, totalNarrations)) narrations") }
        guard !parts.isEmpty else { return nil }
        return "Read \(parts.formatted(.list(type: .and))) on this theme."
    }
}

/// The theme answer's body, inside the answer card (the card keeps its own header and caution).
/// Built from named parts (`titleBlock`, `sectionBody`, `quoteRows`, `doors`, `relatedThemes`) so the
/// layouts differ only in how they arrange them.
@available(iOS 16.0, *)
struct AskAIThemeAnswerView: View {
    /// The arrangements shown to Abu before one is built for real (2026-12-22).
    enum Layout: String {
        /// Every section open: heading, sentences, compact quotations.
        case sections = "a"
        /// Sections fold; the first is open.
        case folding = "b"
        /// The sentences first under their headings, then today's source cards grouped by section.
        case grouped = "c"
        /// Every section's sentences stay in view; its quotations fold under one line of references.
        case quotesFold = "d"
        /// Each passage's own key words, with where they are from: one row each, the whole passage
        /// one tap away. Nothing in a section is written by the model.
        case keyLines = "e"
        /// One or two sentences written and checked ahead of time, each with its passages' numbers,
        /// then those passages' own key words as in `keyLines`.
        case saidAndKeyLines = "f"
    }

    let answer: AskAIThemeAnswer
    let layout: Layout
    var onDeeper: () -> Void = {}
    var onBrowse: () -> Void = {}
    var onRelated: (String) -> Void = { _ in }

    private let settings = Settings.shared
    @State private var open: Set<Int> = [0]
    /// Layout d: the sections whose quotations are unfolded. None to begin with.
    @State private var openQuotes: Set<Int> = []

    private var accent: Color { settings.accentColor.color }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            titleBlock
                .askAIDebugHeight("title")
            AskAIAnswerProse(text: answer.opening)
                .askAIDebugHeight("opening")

            switch layout {
            case .sections:
                ForEach(answer.sections) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        heading(section.label)
                        sectionBody(section)
                    }
                }
            case .folding:
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(answer.sections) { section in
                        foldingSection(section)
                        if section.id != answer.sections.last?.id { Divider().padding(.vertical, 10) }
                    }
                }
                .askAIDebugHeight("folding stack")
            case .grouped:
                ForEach(answer.sections) { section in
                    VStack(alignment: .leading, spacing: 4) {
                        heading(section.label)
                        AskAIAnswerProse(text: section.prose)
                    }
                }
                groupedSources
            case .quotesFold:
                ForEach(answer.sections) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        heading(section.label)
                        AskAIAnswerProse(text: section.prose)
                        quotesFold(section)
                    }
                }
            case .keyLines:
                ForEach(answer.sections) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        heading(section.label)
                        keyLineRows(section)
                    }
                }
            case .saidAndKeyLines:
                ForEach(answer.sections) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        heading(section.label)
                        AskAIAnswerProse(text: section.prose)
                        keyLineRows(section, numbered: true)
                    }
                }
            }

            if let line = answer.countLine {
                Label(line, systemImage: "books.vertical")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .askAIDebugHeight("count line")
            }
            doors
                .askAIDebugHeight("doors")
            relatedThemes
                .askAIDebugHeight("related")
        }
        .askAIDebugHeight("answer view")
    }

    // MARK: Parts

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: "THEME")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(answer.title)
                .font(.title3.weight(.bold))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func heading(_ label: String) -> some View {
        Text(label)
            .font(.headline)
            .foregroundColor(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    /// What the section's passages teach, then the passages.
    private func sectionBody(_ section: AskAIThemeAnswer.Section) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            AskAIAnswerProse(text: section.prose)
                .askAIDebugHeight("prose \(section.id)")
            quoteRows(section)
                .askAIDebugHeight("quotes \(section.id)")
        }
    }

    /// The section's passages as compact rows in one grouped box: number, reference, the words.
    private func quoteRows(_ section: AskAIThemeAnswer.Section) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(section.sources.enumerated()), id: \.element.id) { offset, source in
                NavigationLink {
                    LazyDestination { AskAISourceDestination.view(for: source) }
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Text(verbatim: "\(section.firstNumber + offset)")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(.white)
                            .frame(minWidth: 20, minHeight: 20)
                            .background(Circle().fill(accent))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(source.title)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(accent)
                            Text(verbatim: "\u{201C}" + Self.quotation(of: source) + "\u{201D}")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.forward")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 3)
                    }
                    .padding(.vertical, 9)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .askAIDebugHeight("quote row \(section.firstNumber + offset)")
                if offset < section.sources.count - 1 { Divider().padding(.leading, 42) }
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
    }

    /// The section's passages as their own key words: the words first, where they are from under
    /// them, and the whole passage behind the row. `numbered` puts the passage's number in the answer
    /// before its reference, for a section whose sentences point at it.
    private func keyLineRows(_ section: AskAIThemeAnswer.Section, numbered: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(section.sources.enumerated()), id: \.element.id) { offset, source in
                NavigationLink {
                    LazyDestination { AskAISourceDestination.view(for: source) }
                } label: {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: "\u{201C}" + (section.keyLines.indices.contains(offset) && !section.keyLines[offset].isEmpty
                                                        ? section.keyLines[offset] : Self.quotation(of: source)) + "\u{201D}")
                                .font(.subheadline)
                                .foregroundColor(.primary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(verbatim: (numbered ? "\(section.firstNumber + offset)  " : "") + source.title)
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
                if offset < section.sources.count - 1 { Divider().padding(.leading, 12) }
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
    }

    /// The words to show for a passage in a compact row: from the sentence that carries its point
    /// when the theme points at one, else from its opening.
    static func quotation(of source: AskAISource) -> String {
        if let start = source.focusStart, let range = source.text.range(of: start, options: .caseInsensitive),
           range.lowerBound > source.text.startIndex {
            return "\u{2026} " + AskAISource.clip(String(source.text[range.lowerBound...]), to: 220)
        }
        // A narration that opens "Narrated Anas: The Prophet said, "...": the row shows the saying
        // (who narrates it is on the full card, one tap away).
        if case .hadith = source.kind, let mark = source.text.firstIndex(where: { $0 == "\"" || $0 == "\u{201C}" }),
           source.text.distance(from: source.text.startIndex, to: mark) <= 160 {
            var saying = String(source.text[source.text.index(after: mark)...]).trimmingCharacters(in: .whitespaces)
            if saying.count >= 40 {
                saying = AskAISource.clip(saying, to: 220)
                while let last = saying.last, last == "\"" || last == "\u{201D}" || last == " " { saying.removeLast() }
                return saying
            }
        }
        return AskAISource.clip(source.text, to: 220)
    }

    /// A section's quotations behind one line: closed, the line names the references the section
    /// rests on; open, it counts them and the compact rows follow.
    private func quotesFold(_ section: AskAIThemeAnswer.Section) -> some View {
        let isOpen = openQuotes.contains(section.id)
        let count = section.sources.count
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                settings.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.2)) {
                    if isOpen { openQuotes.remove(section.id) } else { openQuotes.insert(section.id) }
                }
            } label: {
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: isOpen ? "chevron.down" : "chevron.forward")
                        .font(.caption.weight(.semibold))
                        .frame(width: 12)
                    Text(verbatim: isOpen ? (count == 1 ? "1 passage" : "\(count) passages")
                                          : section.sources.map(\.title).joined(separator: " \u{00B7} "))
                        .font(.footnote.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 0)
                    if !isOpen {
                        Text(verbatim: "\(count)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                }
                .foregroundStyle(accent)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: count == 1 ? "1 passage" : "\(count) passages"))
            .accessibilityValue(Text(verbatim: isOpen ? "Open" : "Closed"))

            if isOpen { quoteRows(section) }
        }
    }

    /// A section that folds: the heading is the control, with the chevron at its leading edge
    /// (pointing forward when closed, down when open) and one line of what is inside when closed.
    private func foldingSection(_ section: AskAIThemeAnswer.Section) -> some View {
        let isOpen = open.contains(section.id)
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                settings.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.2)) {
                    if isOpen { open.remove(section.id) } else { open.insert(section.id) }
                }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: isOpen ? "chevron.down" : "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(accent)
                        .frame(width: 14)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(section.label)
                            .font(.headline)
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.leading)
                        if !isOpen, let first = section.sentences.first {
                            Text(first.text)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Text(verbatim: "\(section.sources.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text(verbatim: section.sources.count == 1 ? "1 passage" : "\(section.sources.count) passages"))
                }
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(Text(verbatim: isOpen ? "Open" : "Closed"))
            .askAIDebugHeight("fold \(section.id) heading")

            if isOpen { sectionBody(section) }
        }
        .askAIDebugHeight("fold \(section.id)")
    }

    /// Today's source cards, under the name of the section that cites them.
    private var groupedSources: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: "SOURCES")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(answer.sections) { section in
                Text(section.label)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                ForEach(Array(section.sources.enumerated()), id: \.element.id) { offset, source in
                    AskAISourceCard(number: section.firstNumber + offset, source: source)
                }
            }
        }
    }

    /// Go Deeper reads on (the likelier next step, so it carries the accent); Browse the Theme
    /// opens every verse and narration filed under it. One row, one height; one above the other
    /// when the words do not fit side by side.
    private var doors: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { doorButtons }
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 8) { doorButtons }
        }
    }

    @ViewBuilder
    private var doorButtons: some View {
        // Words alone: a short label says it more clearly than an icon would (buttons.md).
        Button(action: onDeeper) {
            Text(verbatim: "Go Deeper")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(accent)
        Button(action: onBrowse) {
            Text(verbatim: "Browse the Theme")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(.secondary)
    }

    @ViewBuilder
    private var relatedThemes: some View {
        if !answer.related.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: "RELATED")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                AskAIChipFlow(spacing: 8) {
                    ForEach(answer.related, id: \.self) { title in
                        Button { onRelated(title) } label: {
                            Text(title)
                                .font(.subheadline)
                                .foregroundStyle(accent)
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
// MARK: - The layouts as real screens (DEBUG, until Abu has picked one)

extension AskAIThemeAnswerView.Layout {
    /// `-askAIThemeLayout a|b|c|d|e|f`: every answer card shows the sample theme answer in that layout.
    static let debugChoice: AskAIThemeAnswerView.Layout? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-askAIThemeLayout"), arguments.indices.contains(index + 1) else { return nil }
        return AskAIThemeAnswerView.Layout(rawValue: arguments[index + 1].lowercased())
    }()
}

extension AskAIThemeAnswer {
    /// The Mercy theme as a finished answer: its real headings and passages from the Theme Atlas
    /// and the packs, with the sentences the on-device model wrote for them in a Mac trial
    /// (Scripts/qa/askai/probe/facet.swift), tidied by hand where it fumbled.
    @MainActor
    static func sample() async -> AskAIThemeAnswer? {
        #if HAS_QURAN && HAS_HADITH
        let atlas = ThemeAtlas.shared
        guard let index = atlas.authoredShelf(key: "mercy"), let shelf = atlas.shelf(index) else { return nil }
        let written: [[String]] = [
            ["Allah's mercy is universal and reaches all things.",
             "His mercy is there for anyone who does wrong, then repents and puts it right.",
             "Allah's mercy is stronger than His anger."],
            ["The Prophet was sent as a mercy to the worlds.",
             "He cares about what people suffer and is kind and merciful toward the believers.",
             "Being gentle and forgiving kept people around him."],
            ["Believers advise one another to patience and compassion.",
             "Allah will not be merciful to those who are not merciful to people.",
             "Those who show mercy are shown mercy."],
        ]
        // Picked by the same model and checked against the passage: each is a run of its own words.
        let keyWords = ["My mercy encompasses all things.", "Your Lord has decreed upon Himself mercy",
                        "Verily My Mercy overcomes My Anger.", "And We have not sent you, [O Muhammad], except as a mercy to the worlds.",
                        "[he is] concerned over you and to the believers is kind and merciful.",
                        "So by mercy from Allah, [O Muhammad], you were lenient with them.",
                        "advised one another to patience and advised one another to compassion.",
                        "Allah will not be merciful to those who are not merciful to mankind.",
                        "Be merciful on the earth, and you will be shown mercy from Who is above the heavens."]
        var sections: [Section] = []
        var number = 1
        var verses = 0, narrations = 0
        for (place, facet) in shelf.facets.prefix(written.count).enumerated() {
            var sources: [AskAISource] = []
            for member in facet.members.prefix(3) where shelf.members.indices.contains(member) {
                switch shelf.members[member].passage {
                case .verse(let surah, let ayah):
                    if var source = AskAISourceFactory.ayah(surah: surah, ayah: ayah, quranData: QuranData.shared) {
                        if surah == 7, ayah == 156 { source.focusStart = "[Allah] said" }
                        sources.append(source)
                        verses += 1
                    }
                case .narration(let slug, let row):
                    guard let book = HadithCatalogBook.bySlug[slug], let data = HadithStore.shared.book(book),
                          data.hadiths.indices.contains(row) else { continue }
                    await AskAIRetriever.prewarmHadithText([(data, row)])
                    if let source = AskAISourceFactory.hadith(book: book, data: data, hadith: data.hadiths[row]) {
                        sources.append(source)
                        narrations += 1
                    }
                }
            }
            let sentences = zip(written[place], sources.indices).map { Sentence(text: $0, numbers: [number + $1]) }
            sections.append(Section(id: place, label: facet.label, sentences: sentences, sources: sources, firstNumber: number,
                                    keyLines: sources.map { source in
                                        keyWords.first { source.text.contains($0) } ?? ""
                                    }))
            number += sources.count
        }
        // How much the library files under the subject: the largest Quran label that matches the
        // question, and the chapters whose headings do.
        let matches = atlas.resolve("What does Islam say about mercy?").matches.compactMap { atlas.shelf($0.shelf) }
        let totalVerses = matches.filter { $0.kind == .theme || $0.kind == .topic }.map(\.total).max() ?? 0
        let totalNarrations = matches.filter { $0.kind == .chapter }.map(\.total).reduce(0, +)
        return AskAIThemeAnswer(
            title: shelf.title,
            opening: "Islam teaches that Allah's mercy reaches all things and is there for whoever turns back to Him. The Prophet was sent as a mercy, and believers are told to show mercy to one another.",
            sections: sections,
            readVerses: verses, totalVerses: totalVerses, readNarrations: narrations, totalNarrations: totalNarrations,
            related: ["Hope in Allah", "Kindness to animals", "Gentleness", "Raising children"],
            unread: shelf.facets.dropFirst(written.count).map(\.label))
        #else
        return nil
        #endif
    }
}

/// The sample theme answer in the answer card's place, for `-askAIThemeLayout`.
@available(iOS 16.0, *)
struct AskAIThemeAnswerPreviewCard: View {
    let layout: AskAIThemeAnswerView.Layout
    /// The turn has ended: nothing will pin the transcript to its foot again.
    var isSettled = true
    private let settings = Settings.shared
    @State private var answer: AskAIThemeAnswer?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.caption)
                Text("AI")
                    .font(.caption.weight(.semibold))
                Text("On-Device")
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(settings.accentColor.color.opacity(0.14)))
                Spacer()
                Image(systemName: "square.and.arrow.up")
                    .font(.caption.weight(.semibold))
                    .frame(width: 28, height: 22)
            }
            .foregroundStyle(settings.accentColor.color)
            .askAIDebugHeight("card header")

            if let answer {
                AskAIThemeAnswerView(answer: answer, layout: layout)
            } else {
                Text(verbatim: "Reading the theme\u{2026}")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Label("This is AI: useful for quick, simple, general questions, never the final word. For anything that matters, ask a knowledgeable scholar of Ahl as-Sunnah.",
                  systemImage: "exclamationmark.triangle")
                .font(.caption2)
                .foregroundStyle(.secondary)
                // The zero minimum matters. A wrapped text can answer a width a fraction wider
                // than it was offered, and a frame with only a maximum grows to it. The stack then
                // answers that wider width and is laid out at it: the card was measured at the
                // width offered (where a heading needed two lines) and laid out a third of a point
                // wider (where it fits on one), so it kept the taller height with its content
                // floating in it. With a minimum of zero the frame answers exactly the width
                // offered, and the stack with it.
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .askAIDebugHeight("card caution")
        }
        .askAIDebugHeight("card stack")
        .padding(16)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .askAIDebugHeight("card framed")
        .contentSurface(rectangle: true, interactive: false)
        .background(AskAIDebugScroll(isReady: answer != nil && isSettled))
        .task { if answer == nil { answer = await AskAIThemeAnswer.sample() } }
    }
}

extension View {
    /// `-askAIThemeHeights`: prints what this view answers when asked its size and the room it is
    /// then given, to find a stack that keeps more room than it fills.
    @ViewBuilder func askAIDebugHeight(_ name: String) -> some View {
        if ProcessInfo.processInfo.arguments.contains("-askAIThemeHeights") {
            AskAIDebugProbe(name: name) { self }
        } else {
            self
        }
    }
}

struct AskAIDebugProbe: Layout {
    let name: String

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(proposal) ?? .zero
        let width = proposal.width.map { String(format: "%.1f", $0) } ?? "nil"
        let height = proposal.height.map { String(format: "%.1f", $0) } ?? "nil"
        print("ASKAI SIZE \(name): asked \(width) x \(height) answers \(String(format: "%.1f x %.1f", size.width, size.height))")
        return size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        print("ASKAI PLACE \(name): given \(String(format: "%.1f x %.1f", bounds.width, bounds.height))")
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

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
