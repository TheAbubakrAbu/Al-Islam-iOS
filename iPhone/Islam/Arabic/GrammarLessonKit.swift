import SwiftUI

// A grammar lesson's page (Docs/Product/Grammar Course Design.md, "A lesson, top to bottom"): the
// Tajweed Course lesson's frame with the grammar course's cards. Hero, New Words, The Idea, numbered
// steps (each with its cards and one check), Remember, Mark as Done and Next Lesson. Previous | Next in
// the bar replace the lesson in place, so the back button goes to the course; Builds On pushes the
// earlier lesson over this one. The watch draws the same lesson with only its tables.

#if os(iOS)

// MARK: - The lesson page

struct GrammarLessonView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var progress = GrammarLessonProgress.shared

    @State private var topic: ArabicGrammarTopic
    /// An earlier lesson opened from Builds On: pushed over this one, so Back returns to the reader's place.
    @State private var reviewing: ArabicGrammarTopic?

    /// The hero's anchor: Previous and Next scroll back to it, and the search lands on it.
    private var topID: String { ArticleHeader.anchorID(GrammarLesson.anchor(topic, "hero")) }

    init(topic: ArabicGrammarTopic) {
        _topic = State(initialValue: topic)
    }

    private var accent: Color { appearance.accent }

    private var lesson: GrammarLesson? {
        #if DEBUG
        if GrammarKitDemo.isOn { return GrammarKitDemo.lesson(for: topic) }
        #endif
        return topic.lesson
    }

    var body: some View {
        Group {
            if let lesson {
                page(lesson)
                    .openScreen(.arabicGrammar, id: topic.rawValue)
            }
        }
        .navigationTitle(topic.title)
        .navigationBarTitleDisplayMode(.inline)
        // An example being read aloud stops with its page, as on the alphabet and practice pages
        // (2026-12-25: it carried on over the next screen until it ended).
        .onDisappear { ArabicSpeech.shared.stop() }
        .toolbar {
            ToolbarItem(placement: .principal) {
                if let number = topic.number {
                    // Between Back and the AI's button and gear, a narrow phone may have room for the numbers alone.
                    ViewThatFits(in: .horizontal) {
                        Text("Lesson \(number) of \(ArabicGrammarTopic.lessons.count)")
                        Text("\(number) of \(ArabicGrammarTopic.lessons.count)")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                }
            }
        }
    }

    private func page(_ lesson: GrammarLesson) -> some View {
        ScrollViewReader { proxy in
            List {
                Group {
                    if shows("hero") { heroSection(lesson) }
                    if shows("words"), !lesson.terms.isEmpty || !lesson.alsoUsed.isEmpty { wordsSection(lesson) }
                    if shows("idea"), !lesson.idea.isEmpty { ideaSection(lesson) }
                    ForEach(keyedSteps(lesson), id: \.id) { item in
                        if shows("step\(item.number)") {
                            stepSection(item.step, number: item.number)
                        } else if shows("check\(item.number)") {
                            stepSection(item.step, number: item.number, checkOnly: true)
                        }
                    }
                    if shows("remember"), !lesson.remember.isEmpty { rememberSection(lesson) }
                    if shows("next") { doneSection; nextSection }
                }
                .themedListRowBackground()
            }
            // Translated into every language since 2026-12-20, so no "English only" notice and no left to
            // right pin: in Arabic and Urdu the lesson reads right to left like the rest of the app.
            // Builds On opens the earlier lesson over this one (one destination for the row's capsules).
            .pushDestination(item: $reviewing) { $0.pagedDestination }
            // The page search at the foot, Share and the AI in its ⋯, as the Tajweed lesson. Its words
            // as the page shows them.
            .searchablePage(id: topic.pageID,
                            share: PageShare(link: .grammar(topic.linkKey), title: topic.title, sheetTitle: String(localized: "Share Lesson"),
                                             source: String(localized: "Grammar Course"),
                                             text: { lesson.searchPage().plainWords }),
                            page: { lesson.searchPage() },
                            ai: { lesson.aiArticle },
                            disableNowPlayingInset: true, steps: steps)
            .onChange(of: topic) { _ in
                withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.25)) {
                    proxy.scrollTo(topID, anchor: .top)
                }
            }
        }
    }

    /// The steps keyed by lesson, so a check answered in one lesson starts fresh in the next.
    private func keyedSteps(_ lesson: GrammarLesson) -> [(id: String, number: Int, step: GrammarStep)] {
        lesson.steps.enumerated().map { (id: Self.stepRowID(topic, $0.offset + 1), number: $0.offset + 1, step: $0.element) }
    }

    /// A step's ForEach id is its search anchor's id: `scrollTo` reaches a row inside a ForEach only by
    /// the ForEach's own id, so the page search lands on the step. Unique per lesson, so a lesson turned
    /// in place still gets fresh checks.
    static func stepRowID(_ topic: ArabicGrammarTopic, _ number: Int) -> String {
        ArticleHeader.anchorID(GrammarLesson.anchor(topic, "step\(number)"))
    }

    private func step(to other: ArabicGrammarTopic?) {
        guard let other else { return }
        topic = other
    }

    /// Previous and Next at the ends of the bottom bar, as on a letter's page.
    private var steps: PageSteps {
        let neighbors = topic.neighbors
        return PageSteps(
            previous: .init(label: String(localized: "Previous lesson"), go: neighbors.previous.map { other in { step(to: other) } }),
            next: .init(label: String(localized: "Next lesson"), go: neighbors.next.map { other in { step(to: other) } })
        )
    }

    #if DEBUG
    /// `-grammarLessonOnly hero,words,idea,step1,step2,...,check1,...,remember,next`: only those parts, so a
    /// screenshot reaches the lower ones (nothing here can scroll the simulator).
    private static let debugOnly: Set<String>? = {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-grammarLessonOnly"), args.indices.contains(idx + 1) else { return nil }
        return Set(args[idx + 1].split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) })
    }()
    #endif

    private func shows(_ part: String) -> Bool {
        #if DEBUG
        return Self.debugOnly?.contains(part) ?? true
        #else
        return true
        #endif
    }

    // MARK: Hero

    private func heroSection(_ lesson: GrammarLesson) -> some View {
        let done = progress.isDone(topic.rawValue)
        let eyebrow: String = {
            guard let chapter = topic.chapter else { return String(localized: "Grammar Course") }
            return String(localized: "Chapter \(chapter.rawValue) \u{00B7} \(chapter.title)", comment: "Grammar lesson eyebrow")
        }()
        return Section {
            ResourceHero(eyebrow: eyebrow.localizedUppercase, systemImage: topic.systemImage, headline: topic.title,
                         arabic: topic.arabic, source: topic.reading, message: lesson.summary) {
                VStack(alignment: .leading, spacing: 10) {
                    if !lesson.buildsOn.isEmpty {
                        WrappingHStack(spacing: 6, lineSpacing: 6) {
                            Text("Builds on:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            ForEach(lesson.buildsOn) { earlier in
                                Button {
                                    Settings.shared.hapticFeedback()
                                    reviewing = earlier
                                } label: {
                                    Text(earlier.title)
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(accent)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(ChipShape(.caption).fill(accent.opacity(0.13)))
                                }
                                .buttonStyle(.borderless)
                                .accessibilityHint("Opens that lesson")
                            }
                        }
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        if done {
                            Label("Done", systemImage: "checkmark.circle.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(accent)
                        }
                        Spacer(minLength: 8)
                        Text("\(lesson.minutes) min")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .articleAnchor(GrammarLesson.anchor(topic, "hero"))
            .articleCardRow()
        }
    }

    // MARK: New words

    private func wordsSection(_ lesson: GrammarLesson) -> some View {
        let earlier = ArabicGrammarTopic.allTerms
        let used = lesson.alsoUsed.compactMap { id in earlier.first { $0.term.id == id } }
        return Section(header: TajweedLessonHeader(systemImage: "character.book.closed", title: String(localized: "New Words"),
                                                   subtitle: lesson.terms.isEmpty ? nil : String(localized: "The words this lesson teaches, in English and Arabic."),
                                                   accent: accent)
                        .articleAnchor(GrammarLesson.anchor(topic, "words"))) {
            if !lesson.terms.isEmpty {
                // Never a `LazyVGrid`: it does not tell a card how tall its row is, so "Subject" stopped
                // short of "Nominal sentence" beside it. Cards side by side are always one height
                // (Design Grammar 4b). The first term on the right, as Arabic reads.
                SummaryTileGrid(columns: 2, spacing: 10, alignment: .top, rightToLeft: true) {
                    ForEach(lesson.terms) { GrammarTermCard(term: $0) }
                }
                .padding(.vertical, 6)
            }
            if !used.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    TajweedCapsLabel(String(localized: "Also used"))
                    ForEach(used, id: \.term.id) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(item.term.arabic)
                                .font(appearance.islamArabicFont(base: 18, relativeTo: .body))
                                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                .foregroundColor(item.term.role?.color ?? accent)
                            Text(item.term.english)
                                .font(.subheadline.weight(.semibold))
                            if let number = item.topic.number {
                                Text("(Lesson \(number))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: The idea

    private func ideaSection(_ lesson: GrammarLesson) -> some View {
        Section(header: TajweedLessonHeader(systemImage: "lightbulb", title: String(localized: "The Idea"), accent: accent)
                    .articleAnchor(GrammarLesson.anchor(topic, "idea"))) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(lesson.idea.enumerated()), id: \.offset) { _, block in
                    switch block {
                    case .text(let text):
                        QuotedArabicText(GrammarPaint.translation(text, highlightAllah: appearance.highlightAllahIslam), WatchMetric.pick(.body, watch: .caption2))
                            .fixedSize(horizontal: false, vertical: true)
                    case .formula(let roles):
                        GrammarFormula(roles: roles)
                    case .figure(let figure):
                        GrammarFigureView(figure: figure)
                    }
                }
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: Steps

    /// `checkOnly` is the `-grammarLessonOnly checkN` screenshot (DEBUG): the step's header and check.
    private func stepSection(_ step: GrammarStep, number: Int, checkOnly: Bool = false) -> some View {
        Section(header: stepHeader(step, number: number)) {
            ForEach(Array((checkOnly ? [] : step.items).enumerated()), id: \.offset) { _, item in
                switch item {
                case .example(let example):
                    GrammarQuranCard(example: example, accent: accent)
                case .words(let words):
                    GrammarWordRows(words: words, accent: accent)
                case .figure(let figure):
                    GrammarFigureView(figure: figure)
                        .padding(.vertical, 6)
                case .text(let text):
                    QuotedArabicText(GrammarPaint.translation(text, highlightAllah: appearance.highlightAllahIslam), WatchMetric.pick(.body, watch: .caption2))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 4)
                }
            }
            GrammarCheckCard(check: step.check, accent: accent)
        }
    }

    private func stepHeader(_ step: GrammarStep, number: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            GrammarStepBadge(number: number, accent: accent)
            VStack(alignment: .leading, spacing: 3) {
                QuotedArabicText(step.title, .headline, weight: .heavy)
                    .foregroundColor(.primary)
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                if !step.look.isEmpty {
                    QuotedArabicText(GrammarPaint.translation(step.look), .caption)
                        .foregroundColor(Color(.secondaryLabel))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .textCase(nil)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .articleAnchor(GrammarLesson.anchor(topic, "step\(number)"))
    }

    // MARK: Remember, done, next

    private func rememberSection(_ lesson: GrammarLesson) -> some View {
        Section(header: TajweedLessonHeader(systemImage: "checkmark.circle", title: String(localized: "Remember"), accent: accent)
                    .articleAnchor(GrammarLesson.anchor(topic, "remember"))) {
            GrammarRememberLines(lines: lesson.remember)
                .padding(.vertical, 6)
        }
    }

    private var doneSection: some View {
        let done = progress.isDone(topic.rawValue)
        return Section {
            Button {
                Settings.shared.hapticFeedback()
                progress.toggle(topic.rawValue)
                // A lesson marked done is a small win for the review prompt (AppReview.swift).
                if progress.isDone(topic.rawValue) { AppReviewManager.shared.celebrate(.small) }
            } label: {
                HStack {
                    Spacer()
                    Label(done ? String(localized: "Marked as Done") : String(localized: "Mark as Done"),
                          systemImage: done ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                }
            }
            .foregroundColor(accent)

            // The chapter's scored test (GrammarTestViews.swift), as every Tajweed Course lesson offers.
            if let tier = topic.chapter.map(GrammarTestTier.init) {
                NavigationLink(destination: LazyDestination { GrammarTestTierView(tier: tier) }) {
                    SettingsRowLabel(title: String(localized: "Test This Chapter"), systemImage: "checkmark.seal.fill",
                                     subtitle: String(localized: "A scored test on \(tier.title): \(tier.topics.count) lessons"),
                                     tint: accent, subtitleLineLimit: 2)
                }
            }
        }
    }

    @ViewBuilder
    private var nextSection: some View {
        if let next = topic.neighbors.next {
            Section(header: TajweedLessonHeader(systemImage: "arrow.turn.down.right", title: String(localized: "Next Lesson"), accent: accent)) {
                Button {
                    step(to: next)
                } label: {
                    SettingsRowLabel(title: next.title, systemImage: next.systemImage, subtitle: next.caption,
                                     tint: accent, showsChevron: true)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Cards

/// A step's number in a small tinted circle (the Tajweed lesson's badge, which is private to its file).
struct GrammarStepBadge: View {
    let number: Int
    let accent: Color

    var body: some View {
        Text("\(number)")
            .font(.caption.weight(.heavy))
            .monospacedDigit()
            .foregroundColor(accent)
            .frame(width: 22, height: 22)
            .background(Circle().fill(accent.opacity(0.14)))
            .accessibilityHidden(true)
    }
}

/// A New Word: the Arabic term large in its job's colour, the English name, a short gloss, the reading.
struct GrammarTermCard: View {
    @Environment(\.appearance) private var appearance
    let term: GrammarTerm

    var body: some View {
        let color = term.role?.color ?? appearance.accent
        VStack(spacing: 4) {
            Text(term.arabic)
                .font(appearance.islamArabicFont(base: 28, relativeTo: .title))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .foregroundColor(color)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(term.english)
                .font(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            QuotedArabicText(term.gloss, .caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(marked: term.reading)
                .font(.caption2.italic())
                .foregroundStyle(.tertiary)
        }
        .environment(\.layoutDirection, .leftToRight)
        // As tall as its row, whichever card's meaning runs longer.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(color.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(color.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// Jobs joined by "+", right to left like the script: subject + predicate, verb + doer + object.
struct GrammarFormula: View {
    @Environment(\.appearance) private var appearance
    let roles: [GrammarRole]

    var body: some View {
        // One row while every name fits whole; otherwise whole parts wrap onto a second line. Five parts in
        // one row (the five objects) squeezed each to "Rea-son", "When or w…" and "مَفْعُول…" (Abu,
        // 2026-12-20: "cant even read anything").
        ViewThatFits(in: .horizontal) {
            FormulaRow(spacing: 6) {
                ForEach(Array(roles.enumerated()), id: \.offset) { index, role in
                    if index > 0 { plus }
                    part(role)
                        // Fills the width and height the row gives it, so every ground is one size.
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(role.color.opacity(0.12)))
                }
            }

            // Each part keeps its "+" before it, so a line that wraps starts with the join it continues.
            // Every part is one Arabic line over one English line, so a line's parts are one height.
            WrappingHStack(spacing: 6, lineSpacing: 8, alignment: .center) {
                ForEach(Array(roles.enumerated()), id: \.offset) { index, role in
                    HStack(spacing: 6) {
                        if index > 0 { plus }
                        part(role)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(role.color.opacity(0.12)))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(roles.map(\.english).joined(separator: " + "))
    }

    private var plus: some View {
        Image(systemName: "plus")
            .font(.caption.weight(.heavy))
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }

    /// A part's Arabic over its English, each on one line and never cut: the row above is only chosen
    /// when every name fits whole.
    private func part(_ role: GrammarRole) -> some View {
        VStack(spacing: 2) {
            Text(role.arabic)
                .font(appearance.islamArabicFont(base: 20, relativeTo: .title3))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .foregroundColor(role.color)
                .lineLimit(1)
                .fixedSize()
            Text(role.english)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .fixedSize()
        }
        .environment(\.layoutDirection, .leftToRight)
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
    }
}

/// A formula's parts in one row: every part one width (the widest part's at least, more when the row is
/// wider) and one height, the "+" between them at its own size. The subviews alternate part, plus, part. An
/// HStack handed its width out part by part, so an early short part could take the room a later long one
/// needed and the row ran off the edge; here the row is never narrower than every part at its full width,
/// which is what lets `ViewThatFits` choose the wrapped lines instead.
private struct FormulaRow: Layout {
    var spacing: CGFloat = 6

    private func widths(_ subviews: Subviews) -> (widestPart: CGFloat, joins: CGFloat, parts: Int) {
        var widest: CGFloat = 0, joins: CGFloat = 0, parts = 0
        for (index, subview) in subviews.enumerated() {
            let width = subview.sizeThatFits(.unspecified).width
            if index.isMultiple(of: 2) { widest = max(widest, width); parts += 1 } else { joins += width }
        }
        return (widest, joins, parts)
    }

    private func naturalWidth(_ subviews: Subviews) -> CGFloat {
        let measured = widths(subviews)
        return measured.widestPart * CGFloat(measured.parts) + measured.joins
            + spacing * CGFloat(max(subviews.count - 1, 0))
    }

    private func partWidth(_ subviews: Subviews, rowWidth: CGFloat) -> CGFloat {
        let measured = widths(subviews)
        guard measured.parts > 0 else { return 0 }
        let room = rowWidth - measured.joins - spacing * CGFloat(max(subviews.count - 1, 0))
        return max(measured.widestPart, room / CGFloat(measured.parts))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let natural = naturalWidth(subviews)
        let width = proposal.width.map { $0.isFinite ? max($0, natural) : natural } ?? natural
        let part = partWidth(subviews, rowWidth: width)
        let height = subviews.enumerated().map { index, subview in
            index.isMultiple(of: 2) ? subview.sizeThatFits(ProposedViewSize(width: part, height: nil)).height
                                    : subview.sizeThatFits(.unspecified).height
        }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let part = partWidth(subviews, rowWidth: bounds.width)
        var x = bounds.minX
        for (index, subview) in subviews.enumerated() {
            if index.isMultiple(of: 2) {
                subview.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading,
                              proposal: ProposedViewSize(width: part, height: bounds.height))
                x += part + spacing
            } else {
                let size = subview.sizeThatFits(.unspecified)
                subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }
}

/// A card's sentence as word blocks (style A): a header with the reference and a play button, each part
/// of the Arabic in a block tinted with its job's colour and named under it in English and Arabic, right
/// to left and wrapping, then the translation in the same colours, the reading and the Why line.
struct GrammarQuranCard: View {
    @Environment(\.appearance) private var appearance
    #if HAS_QURAN
    @ObservedObject private var nowPlaying = QuranPlayer.shared.nowPlaying
    #endif

    let example: GrammarExample
    let accent: Color

    private var isQuran: Bool { example.surah != nil && example.ayah != nil }

    #if HAS_QURAN
    private var isThisAyah: Bool {
        guard let surah = example.surah, let ayah = example.ayah else { return false }
        return nowPlaying.currentSurahNumber == surah && nowPlaying.currentAyahNumber == ayah
    }

    private var isPlayingThis: Bool { isThisAyah && nowPlaying.isPlaying && !nowPlaying.isPaused }
    #else
    private var isPlayingThis: Bool { false }
    #endif

    /// The reader's Arabic size, held to 20...40 as the ayah sheets hold it: the card shows a few words
    /// at a time, and Dynamic Type still scales it (relativeTo).
    private var arabicFont: Font {
        let size = min(max(CGFloat(appearance.fontArabicSize), 20), 40)
        return isQuran ? Font.arabic(Settings.hafsUthmaniFontName, size: size, relativeTo: .title)
                       : appearance.islamArabicFont(base: size, relativeTo: .title)
    }

    private var customFace: Bool { isQuran || appearance.islamUsesCustomArabicFace }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            WrappingHStack(spacing: 8, lineSpacing: 12, alignment: .center) {
                ForEach(Array(example.parts.enumerated()), id: \.offset) { _, part in
                    GrammarPartBlock(part: part, hasJobs: example.hasJobs, font: arabicFont, customFace: customFace, accent: accent)
                }
            }
            .frame(maxWidth: .infinity)
            // The first part on the right, as the ayah reads.
            .environment(\.layoutDirection, .rightToLeft)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(example.arabic)
            .accessibilityValue(example.parts.compactMap { part in part.role.map { "\($0.english): \(part.text)" } }.joined(separator: ", "))

            VStack(alignment: .leading, spacing: 4) {
                QuotedArabicText(GrammarPaint.translation(example.translation, highlightAllah: appearance.highlightAllahIslam), .subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                if !example.reading.isEmpty {
                    Text(marked: example.reading)
                        .font(.caption.italic())
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let why = example.why, !why.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "lightbulb.fill")
                        .font(.caption)
                        .foregroundColor(.yellow)
                        .accessibilityHidden(true)
                    QuotedArabicText(GrammarPaint.translation(why, highlightAllah: appearance.highlightAllahIslam), .caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 8)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                TajweedCapsLabel(isQuran ? String(localized: "Quran") : String(localized: "Example"))
                if let reference = example.reference {
                    Text(referenceLine(reference))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            Button {
                togglePlayback()
            } label: {
                Image(systemName: isPlayingThis ? "pause.fill" : "play.fill")
                    .font(.body.weight(.bold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(accent))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlayingThis ? String(localized: "Pause example") : String(localized: "Play example"))
        }
    }

    private func referenceLine(_ reference: String) -> String {
        #if HAS_QURAN
        if let surah = example.surah, let name = QuranData.shared.surah(surah)?.nameTransliteration {
            return "\(name) \u{00B7} \(reference)"
        }
        #endif
        return reference
    }

    private func togglePlayback() {
        Settings.shared.hapticFeedback()
        #if HAS_QURAN
        if let surah = example.surah, let ayah = example.ayah {
            let player = QuranPlayer.shared
            if isPlayingThis {
                player.pause()
            } else if isThisAyah && nowPlaying.isPaused {
                player.resume()
            } else {
                player.playAyah(surahNumber: surah, ayahNumber: ayah)
            }
            return
        }
        #endif
        ArabicSpeech.shared.speak(example.arabic)
    }
}

/// One part of an example (`GrammarQuranCard`, `GrammarPairFigure`): its Arabic tinted, the English job
/// over the Arabic term under it. A plain part is laid out the same with no tint and no names, so every
/// part's Arabic sits on one line. A focus part (a word whose shape is the point) is tinted in the accent
/// with no names under it.
struct GrammarPartBlock: View {
    @Environment(\.appearance) private var appearance

    let part: GrammarPart
    /// Whether any part of the phrase has a job. A phrase with none (a sign, a root) has no names to line
    /// up, so no empty rows.
    let hasJobs: Bool
    let font: Font
    let customFace: Bool
    let accent: Color

    var body: some View {
        let tint: Color? = part.role?.color ?? (part.focus ? accent : nil)
        VStack(spacing: 4) {
            Text(GrammarPaint.part(part, highlightAllah: appearance.highlightAllahIslam, focus: accent))
                .font(font)
                .arabicFontDesign(custom: customFace)
                // A block wider than the card wraps (WrappingHStack); its lines stay centred.
                .multilineTextAlignment(.center)
                .padding(.horizontal, tint == nil ? 2 : 12)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tint?.opacity(0.13) ?? .clear))
            if hasJobs {
                VStack(spacing: 0) {
                    Text(part.role?.english ?? " ")
                        .font(.caption.weight(.bold))
                        .foregroundColor(part.role?.color ?? .clear)
                    Text(part.role?.arabic ?? " ")
                        .arabicName(.caption2)
                        .foregroundStyle(.secondary)
                }
                .opacity(part.role == nil ? 0 : 1)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A short list of single words (pronouns, plurals, verb forms): the English on the left, the Arabic on
/// the right with its ending in colour, the reading under it. Tap a row to hear it.
struct GrammarWordRows: View {
    @Environment(\.appearance) private var appearance
    let words: [GrammarWord]
    let accent: Color

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                if index > 0 { Divider() }
                row(word)
            }
        }
        .padding(.vertical, 4)
    }

    private func row(_ word: GrammarWord) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(word.english)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 1) {
                Text(painted(word))
                    .font(appearance.islamArabicFont(base: 24, relativeTo: .title2))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                Text(marked: word.reading)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .onTapGesture {
            Settings.shared.hapticFeedback()
            ArabicSpeech.shared.speak(word.arabic)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Says it aloud")
    }

    /// The word in its job's colour (or the accent); with an ending, only the ending coloured.
    private func painted(_ word: GrammarWord) -> AttributedString {
        let color = word.role?.color ?? accent
        if let lights = word.lights {
            return GrammarTint.attributed(word.arabic, ranges: lights.ranges(in: word.arabic), color: color)
        }
        var text = AttributedString(word.arabic)
        guard let ending = word.ending, !ending.isEmpty else {
            text.foregroundColor = color
            return text
        }
        let letters = Array(word.arabic), tail = Array(ending)
        guard tail.count <= letters.count, letters.suffix(tail.count).elementsEqual(tail) else {
            text.foregroundColor = color
            return text
        }
        let split = word.arabic.index(word.arabic.endIndex, offsetBy: -tail.count)
        if let start = AttributedString.Index(split, within: text) {
            text[start..<text.endIndex].foregroundColor = color
        }
        return text
    }
}

/// The one question after a step: tap an answer and the right one shows either way, with why.
struct GrammarCheckCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var layoutDirection

    let check: GrammarCheck
    let accent: Color

    @State private var chosen: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                Image(systemName: "questionmark.circle.fill")
                    .foregroundColor(accent)
                    .accessibilityHidden(true)
                TajweedCapsLabel(String(localized: "Check"))
            }
            .font(.caption2)

            QuotedArabicText(check.prompt, .subheadline, weight: .bold)
                .fixedSize(horizontal: false, vertical: true)

            if let arabic = check.arabic, !arabic.isEmpty {
                Text(Text.islamHighlighted(arabic, highlightAllah: appearance.highlightAllahIslam) ?? AttributedString(arabic))
                    .font(check.reference != nil ? Font.arabic(Settings.hafsUthmaniFontName, size: 26, relativeTo: .title2)
                                                 : appearance.islamArabicFont(base: 26, relativeTo: .title2))
                    .arabicFontDesign(custom: check.reference != nil || appearance.islamUsesCustomArabicFace)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
                    .environment(\.layoutDirection, .rightToLeft)
            }

            VStack(spacing: 7) {
                ForEach(Array(check.choices.enumerated()), id: \.offset) { index, choice in
                    choiceButton(choice, index: index)
                }
            }
            .opensBelow(chosen, spacing: 11) { chosen in
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: chosen == check.answer ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .accessibilityHidden(true)
                        Text(chosen == check.answer ? String(localized: "CORRECT") : String(localized: "NOT QUITE"))
                            .tracking(AppLanguage.letterSpacing(0.7))
                    }
                    .font(.caption2.weight(.heavy))
                    .foregroundColor(chosen == check.answer ? .green : .red)
                    QuotedArabicText(GrammarPaint.translation(check.explain, highlightAllah: appearance.highlightAllahIslam), .caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if chosen != check.answer {
                        Button {
                            Settings.shared.hapticFeedback()
                            RowGrowth.toggle { self.chosen = nil }
                        } label: {
                            Label("Try Again", systemImage: "arrow.counterclockwise")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(accent)
                        }
                        .buttonStyle(.borderless)
                        .padding(.top, 2)
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func choiceButton(_ choice: String, index: Int) -> some View {
        let answered = chosen != nil
        let isAnswer = index == check.answer
        let wrongPick = answered && chosen == index && !isAnswer
        let reveal = answered && isAnswer
        let tint: Color? = reveal ? .green : (wrongPick ? .red : nil)
        let isArabic = choice.containsArabicScript && !choice.contains(where: { $0.isASCII && $0.isLetter })
        return Button {
            guard chosen == nil else { return }
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { chosen = index }
        } label: {
            HStack(spacing: 10) {
                if isArabic {
                    // On the right, as Arabic sits: the leading side in a right-to-left interface.
                    let rightToLeft = layoutDirection == .rightToLeft
                    if !rightToLeft { Spacer(minLength: 0) }
                    Text(choice)
                        .font(check.reference != nil ? Font.arabic(Settings.hafsUthmaniFontName, size: 23)
                                                     : appearance.islamArabicFont(base: 23, relativeTo: .title3))
                        .arabicFontDesign(custom: check.reference != nil || appearance.islamUsesCustomArabicFace)
                        .foregroundColor(tint ?? .primary)
                    if rightToLeft { Spacer(minLength: 0) }
                } else {
                    Text(choice)
                        .font(.subheadline.weight(tint == nil ? .regular : .bold))
                        .foregroundColor(tint ?? .primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                if reveal {
                    Image(systemName: "checkmark").font(.caption.weight(.heavy)).foregroundColor(.green)
                } else if wrongPick {
                    Image(systemName: "xmark").font(.caption.weight(.heavy)).foregroundColor(.red)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill((tint ?? accent).opacity(tint == nil ? 0.07 : 0.14)))
            .opacity(answered && !reveal && !wrongPick ? 0.55 : 1)
            .studyAnswerFeedback(StudyChoiceState(answered: answered, isAnswer: isAnswer, picked: chosen == index), badge: false)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(answered)
        .accessibilityHint(answered ? (isAnswer ? String(localized: "The correct answer") : "") : String(localized: "Choose this answer"))
    }
}

// MARK: - Debug: a lesson before any chapter is written

#if DEBUG
/// `-grammarKitDemo`: every lesson draws this one, so the page and its cards can be seen before the
/// chapters exist (the design probe's three ayahs).
enum GrammarKitDemo {
    static let isOn = ProcessInfo.processInfo.arguments.contains("-grammarKitDemo")

    static func lesson(for topic: ArabicGrammarTopic) -> GrammarLesson {
        GrammarLesson(
            topic: topic,
            summary: "A sentence that starts with a noun. It has two parts, and it needs no word for is.",
            buildsOn: [.endings, .definite].filter { ArabicGrammarTopic.lessons.firstIndex(of: $0)! < (ArabicGrammarTopic.lessons.firstIndex(of: topic) ?? 0) },
            terms: [
                GrammarTerm(id: "demo-subject", arabic: GrammarRole.subject.arabic, english: "Subject",
                            gloss: "what you talk about", reading: GrammarRole.subject.reading, role: .subject),
                GrammarTerm(id: "demo-predicate", arabic: GrammarRole.predicate.arabic, english: "Predicate",
                            gloss: "what you say about it", reading: GrammarRole.predicate.reading, role: .predicate),
            ],
            alsoUsed: [],
            idea: [
                .text("Some sentences start with a noun. Arabic calls these nominal sentences, and every one has two parts: the {subject|subject} and the {predicate|predicate}."),
                .formula([.subject, .predicate]),
                .text("There is no word for is. Put the two parts side by side and the sentence is already complete."),
            ],
            steps: [
                GrammarStep(
                    title: "Both parts are rafʿ",
                    look: "Listen for the u-sound at the end of each part.",
                    items: [
                        .example(.quran(arabic: "ٱللَّهُ ٱلصَّمَدُ", reference: "112:2",
                                        parts: [.job("ٱللَّهُ", .subject), .job("ٱلصَّمَدُ", .predicate, ending: "دُ")],
                                        translation: "{subject|Allah}, {predicate|the Eternal Refuge}.",
                                        reading: "allāhu ṣ-ṣamad",
                                        why: "Both parts end in a ḍammah: allāh-u, aṣ-Ṣamad-u. That u-sound is rafʿ.")),
                        .example(.quran(arabic: "مُّحَمَّدٞ رَّسُولُ ٱللَّهِ", reference: "48:29",
                                        parts: [.job("مُّحَمَّدٞ", .subject, ending: "دٞ"), .job("رَّسُولُ ٱللَّهِ", .predicate)],
                                        translation: "{subject|Muḥammad} is {predicate|the Messenger of Allah}.",
                                        reading: "muḥammadun rasūlu llāh")),
                    ],
                    check: GrammarCheck(prompt: "Which word is the subject?", arabic: "ٱللَّهُ ٱلصَّمَدُ", reference: "112:2",
                                        choices: ["ٱللَّهُ", "ٱلصَّمَدُ"], answer: 0,
                                        explain: "The sentence is about {subject|Allah}: He is the one described.")),
                GrammarStep(
                    title: "The predicate can be a phrase",
                    look: "A little word like li (to) with its noun can be the whole predicate.",
                    items: [
                        .example(.quran(arabic: "ٱلۡحَمۡدُ لِلَّهِ", reference: "1:2",
                                        parts: [.job("ٱلۡحَمۡدُ", .subject), .job("لِلَّهِ", .predicate)],
                                        translation: "{subject|All praise} is due {predicate|to Allah}.",
                                        reading: "al-ḥamdu li-llāh")),
                        .words([GrammarWord(arabic: "رَبُّهُ", reading: "rabbuhu", english: "his Lord", ending: "هُ")]),
                    ],
                    check: GrammarCheck(prompt: "Is there a word for is in Arabic?", choices: ["Yes", "No"], answer: 1,
                                        explain: "The two parts side by side already make the sentence.")),
            ],
            remember: [
                "A nominal sentence starts with a noun: the {subject|subject}.",
                "The {predicate|predicate} says something about it. There is no word for is.",
                "Both are rafʿ: they end in the u-sound.",
            ])
    }
}
#endif

#endif

// MARK: - Watch

#if os(watchOS)
/// A part's heading on a lesson page: its number in a small disc, or a symbol, and the title over as
/// many lines as it needs.
struct WatchLessonHeader: View {
    @Environment(\.appearance) private var appearance

    let title: String
    var number: Int? = nil
    var systemImage: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            if let number {
                Text("\(number)")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(appearance.accent)
                    .accessibilityHidden(true)
            } else if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(appearance.accent)
                    .accessibilityHidden(true)
            }
            QuotedArabicText(title, .footnote, weight: .semibold)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .textCase(nil)
    }
}

/// Arabic on a lesson page, on the right in either interface: Quran in the Uthmani face, teaching
/// Arabic in the tab's.
struct WatchLessonArabic: View {
    @Environment(\.appearance) private var appearance

    let text: AttributedString
    var isQuran = false
    var size: CGFloat = 20
    var alignment: TextAlignment = .trailing

    var body: some View {
        Text(text)
            .font(isQuran ? Font.arabic(Settings.hafsUthmaniFontName, size: size, relativeTo: .caption)
                          : appearance.islamArabicFont(base: size, relativeTo: .caption))
            .arabicFontDesign(custom: isQuran || appearance.islamUsesCustomArabicFace)
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .trailing)
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// One question on the watch: tap an answer and the right one shows either way, with why.
struct WatchQuizCard: View {
    @Environment(\.appearance) private var appearance

    let prompt: String
    var arabic: String? = nil
    var arabicIsQuran = false
    let choices: [String]
    let answer: Int
    let explain: AttributedString

    @State private var chosen: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Image(systemName: "questionmark.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(appearance.accent)
                    .accessibilityHidden(true)
                QuotedArabicText(prompt, .caption2, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let arabic, !arabic.isEmpty {
                WatchLessonArabic(text: Text.islamHighlighted(arabic, highlightAllah: appearance.highlightAllahIslam) ?? AttributedString(arabic),
                                  isQuran: arabicIsQuran, size: 19, alignment: .center)
            }

            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(choices.enumerated()), id: \.offset) { index, choice in
                    choiceButton(choice, index: index)
                }
            }
            .opensBelow(chosen, spacing: 5) { chosen in
                let right = chosen == answer
                Text(right ? String(localized: "CORRECT") : String(localized: "NOT QUITE"))
                    .font(.footnote.weight(.heavy))
                    .foregroundColor(right ? .green : .red)
                QuotedArabicText(explain, .footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !right {
                    Button {
                        Settings.shared.hapticFeedback()
                        RowGrowth.toggle { self.chosen = nil }
                    } label: {
                        Label("Try Again", systemImage: "arrow.counterclockwise")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(appearance.accent)
                            .frame(minHeight: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func choiceButton(_ choice: String, index: Int) -> some View {
        let answered = chosen != nil
        let reveal = answered && index == answer
        let wrong = answered && chosen == index && index != answer
        let tint: Color = reveal ? .green : (wrong ? .red : appearance.accent)
        let isArabic = choice.containsArabicScript && !choice.contains(where: { $0.isASCII && $0.isLetter })
        return Button {
            guard chosen == nil else { return }
            WKInterfaceDevice.current().play(index == answer ? .success : .failure)
            RowGrowth.toggle { chosen = index }
        } label: {
            HStack(spacing: 6) {
                if isArabic {
                    WatchLessonArabic(text: AttributedString(choice), isQuran: arabicIsQuran, size: 17)
                } else {
                    Text(choice)
                        .font(.caption2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if reveal || wrong {
                    Image(systemName: reveal ? "checkmark" : "xmark")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundColor(tint)
                }
            }
            .foregroundColor(reveal || wrong ? tint : .primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(minHeight: 32)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tint.opacity(reveal || wrong ? 0.2 : 0.12)))
            .opacity(answered && !reveal && !wrong ? 0.55 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(answered)
    }
}

/// The foot of a lesson: Mark as Done, and the next lesson in place of this one.
struct WatchLessonFoot: View {
    @Environment(\.appearance) private var appearance

    let done: Bool
    let toggle: () -> Void
    var next: String? = nil
    var openNext: () -> Void = {}

    var body: some View {
        Section {
            Button {
                Settings.shared.hapticFeedback()
                toggle()
            } label: {
                Label(done ? String(localized: "Marked as Done") : String(localized: "Mark as Done"),
                      systemImage: done ? "checkmark.circle.fill" : "circle")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .frame(maxWidth: .infinity)
            }

            if let next {
                Button {
                    Settings.shared.hapticFeedback()
                    openNext()
                } label: {
                    HStack(spacing: 6) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Next Lesson")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                            Text(next)
                                .font(.caption2)
                                .foregroundColor(.primary)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.forward")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }
}

/// An example on the watch (a lesson's, a Foundations page's): the sentence in the colours of its jobs, its
/// meaning in the same colours, and why.
struct WatchGrammarExample: View {
    @Environment(\.appearance) private var appearance

    let example: GrammarExample

    private var arabic: AttributedString {
        var arabic = AttributedString()
        for (index, part) in example.parts.enumerated() {
            if index > 0 { arabic += AttributedString(" ") }
            arabic += GrammarPaint.part(part, highlightAllah: appearance.highlightAllahIslam, focus: appearance.accent)
        }
        return arabic
    }

    private func painted(_ text: String) -> AttributedString {
        GrammarPaint.translation(text, highlightAllah: appearance.highlightAllahIslam)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            WatchLessonArabic(text: arabic, isQuran: example.reference != nil, size: 21)
                .accessibilityLabel(example.arabic)
            QuotedArabicText(painted(example.translation), .caption2)
                .fixedSize(horizontal: false, vertical: true)
            if let reference = example.reference {
                Text(QuranSurahNames.naming(String(localized: "Quran \(reference)")).articleDisplayDigits)
                    .font(.footnote)
                    .foregroundColor(appearance.accent)
            }
            if let why = example.why, !why.isEmpty {
                QuotedArabicText(painted(why), .footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}

/// A lesson's pair on the watch: the same two phrases as two examples, each under the line that names it.
private struct WatchGrammarPair: View {
    let first: GrammarPairSide
    let second: GrammarPairSide

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            side(first)
            Divider()
            side(second)
        }
    }

    private func side(_ side: GrammarPairSide) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(side.label)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            WatchGrammarExample(example: side.example)
        }
    }
}

/// A lesson on the watch, in the order of the phone's: what it teaches, its words, the idea, the steps
/// with their examples in the colours of their jobs and a question each, what to remember. Of the
/// figures only the tables and the pairs are drawn. The next lesson opens in place, so Back goes to the course.
struct GrammarLessonWatchView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var progress = GrammarLessonProgress.shared
    // The tables below take the Arabic size, the Arabic face and Hide English as they are built
    // (`GrammarTableView`), so the lesson that builds them has to hear of a change: a size sent over
    // from the phone left an open lesson's tables at the old one (2026-12-25).
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    @State private var topic: ArabicGrammarTopic

    init(topic: ArabicGrammarTopic) {
        _topic = State(initialValue: topic)
    }

    private static let topID = "lesson-top"

    private var eyebrow: String {
        guard let number = topic.number else { return String(localized: "IN SHORT") }
        return String(localized: "Lesson \(number) of \(ArabicGrammarTopic.lessons.count)")
    }

    private func painted(_ text: String) -> AttributedString {
        GrammarPaint.translation(text, highlightAllah: appearance.highlightAllahIslam)
    }

    var body: some View {
        if let lesson = topic.lesson {
            ScrollViewReader { proxy in
                List {
                    Section {
                        ArticleLead(lesson.summary, eyebrow: eyebrow)
                            .id(Self.topID)
                    }

                    if !lesson.terms.isEmpty {
                        Section(header: WatchLessonHeader(title: String(localized: "New Words"), systemImage: "character.book.closed")) {
                            ForEach(lesson.terms) { term($0) }
                        }
                    }

                    ideaSection(lesson)

                    ForEach(Array(lesson.steps.enumerated()), id: \.offset) { index, step in
                        stepSection(step, number: index + 1)
                    }

                    if !lesson.remember.isEmpty {
                        Section(header: WatchLessonHeader(title: String(localized: "Remember"), systemImage: "checkmark.circle")) {
                            VStack(alignment: .leading, spacing: 5) {
                                ForEach(Array(lesson.remember.enumerated()), id: \.offset) { _, line in
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        Circle()
                                            .fill(appearance.accent)
                                            .frame(width: 4, height: 4)
                                            .padding(.bottom, 3)
                                            .accessibilityHidden(true)
                                        QuotedArabicText(painted(line), .caption2)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    WatchLessonFoot(done: progress.isDone(topic.rawValue),
                                    toggle: { progress.toggle(topic.rawValue) },
                                    next: topic.neighbors.next?.title) {
                        guard let next = topic.neighbors.next else { return }
                        topic = next
                        DispatchQueue.main.async { proxy.scrollTo(Self.topID, anchor: .top) }
                    }
                }
                // A new lesson's questions start unanswered.
                .id(topic)
                .applyConditionalListStyle()
            }
            .navigationTitle(topic.title)
            .onDisappear { ArabicSpeech.shared.stop() }
        }
    }

    private func term(_ term: GrammarTerm) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BesideOrBelow(spacing: 6, lineSpacing: 0) {
                Text(term.english)
                    .font(.caption2.weight(.semibold))
            } value: {
                Text(term.arabic)
                    .font(appearance.islamArabicFont(base: 18, relativeTo: .caption))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(term.role?.color ?? appearance.accent)
            }
            QuotedArabicText(term.gloss, .footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func ideaSection(_ lesson: GrammarLesson) -> some View {
        let idea = lesson.idea.filter { block in
            switch block {
            case .figure(.table), .figure(.pair): return true
            case .figure: return false
            default: return true
            }
        }
        if !idea.isEmpty {
            Section(header: WatchLessonHeader(title: String(localized: "The Idea"), systemImage: "lightbulb")) {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(Array(idea.enumerated()), id: \.offset) { _, block in
                        switch block {
                        case .text(let text):
                            QuotedArabicText(painted(text), .caption2)
                                .fixedSize(horizontal: false, vertical: true)
                        case .formula(let roles):
                            formula(roles)
                        case .figure(.table(let table)):
                            GrammarTableView(table: table)
                        case .figure(.pair(let first, let second)):
                            WatchGrammarPair(first: first, second: second)
                        case .figure:
                            EmptyView()
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    /// The jobs joined by "+", each in its colour: the Arabic over the English, as two lines of words, so
    /// a long formula wraps instead of shrinking.
    private func formula(_ roles: [GrammarRole]) -> some View {
        VStack(spacing: 0) {
            Text(joined(roles, \.arabic))
                .font(appearance.islamArabicFont(base: 18, relativeTo: .caption))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .environment(\.layoutDirection, .rightToLeft)
            Text(joined(roles, \.english))
                .font(.footnote.weight(.semibold))
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 5)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(appearance.accent.opacity(0.12)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(roles.map(\.english).joined(separator: " + "))
    }

    private func joined(_ roles: [GrammarRole], _ name: (GrammarRole) -> String) -> AttributedString {
        var line = AttributedString()
        for (index, role) in roles.enumerated() {
            if index > 0 {
                var plus = AttributedString(" + ")
                plus.foregroundColor = .secondary
                line += plus
            }
            var piece = AttributedString(name(role))
            piece.foregroundColor = role.color
            line += piece
        }
        return line
    }

    private func stepSection(_ step: GrammarStep, number: Int) -> some View {
        Section(header: WatchLessonHeader(title: step.title, number: number)) {
            if !step.look.isEmpty {
                QuotedArabicText(painted(step.look), .footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 6))
            }

            ForEach(Array(step.items.enumerated()), id: \.offset) { _, item in
                switch item {
                case .example(let example):
                    WatchGrammarExample(example: example)
                case .words(let words):
                    ForEach(words) { word($0) }
                case .text(let text):
                    QuotedArabicText(painted(text), .caption2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 2)
                case .figure(.table(let table)):
                    GrammarTableView(table: table)
                case .figure(.pair(let first, let second)):
                    WatchGrammarPair(first: first, second: second)
                case .figure:
                    EmptyView()
                }
            }

            WatchQuizCard(prompt: step.check.prompt, arabic: step.check.arabic,
                          arabicIsQuran: step.check.reference != nil, choices: step.check.choices,
                          answer: step.check.answer, explain: painted(step.check.explain))
        }
    }

    /// Tap to hear it, as on the phone.
    private func word(_ word: GrammarWord) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            ArabicSpeech.shared.speak(word.arabic)
        } label: {
            BesideOrBelow(spacing: 6, lineSpacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(word.english)
                        .font(.caption2)
                        .foregroundColor(.primary)
                    Text(marked: word.reading)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            } value: {
                Text(word.arabic)
                    .font(appearance.islamArabicFont(base: 18, relativeTo: .caption))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundColor(word.role?.color ?? appearance.accent)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Says it aloud")
    }
}
#endif
