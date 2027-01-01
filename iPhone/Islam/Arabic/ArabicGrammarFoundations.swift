import SwiftUI

// The Grammar Course (Docs/Product/Grammar Course Design.md, 2026-12-12; Abu: "make it more
// like the tajweed course, easier and organized, and don't just throw me in there"). The resource was
// a reference of 31 pages in groups (2026-12-06); it is now one course of 37 lessons in 8 chapters, in
// teaching order, in the Tajweed Course's look: the opening card with the chapters as a strip, Continue,
// a card per chapter with its numbered lessons (a check once done), the quick reference, and a search
// of the lessons. It was named Arabic Grammar until 2026-12-24, when Grammar Foundations (the pages that
// explain) and Grammar Practice (the test) joined it; its raw value and its links stay `arabicGrammar`.
// The catalog is GrammarCourse.swift; a lesson's page is GrammarLessonKit.swift. Every
// Quran phrase is the Hafs text at its reference, byte for byte (Scripts/verify_grammar_quotes.py).
// Phone and watch; the watch lists the chapters and lessons plainly.

// MARK: - The course

struct ArabicGrammarView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var progress = GrammarLessonProgress.shared

    @State private var searchText = ""

    #if os(iOS)
    @State private var barsCollapsed = false
    /// The chapter a capsule in the card asked for: the List scrolls to its card.
    @State private var scrollTarget: GrammarChapter?
    #else
    @State private var openChapters = WatchOpenGroups()
    #endif

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var accent: Color { appearance.accent }

    /// Each lesson's reading time, worked out once, so a body pass does not walk all 37 lessons' text.
    private static let minutes: [ArabicGrammarTopic: Int] = Dictionary(
        uniqueKeysWithValues: ArabicGrammarTopic.lessons.compactMap { topic in topic.lesson.map { (topic, $0.minutes) } })

    /// Every lesson with its folded search key (title, caption, Arabic name, reading, keywords, the
    /// chapter, and the terms it teaches in English and Arabic), built once, never per keystroke.
    private static let searchIndex: [(topic: ArabicGrammarTopic, key: String)] = ArabicGrammarTopic.allCases.map { topic in
        var words = [topic.title, topic.caption, topic.arabic, topic.specimen, topic.reading,
                     topic.chapter?.title ?? ""] + topic.keywords
        for term in topic.lesson?.terms ?? [] { words += [term.english, term.arabic, term.reading] }
        return (topic: topic, key: IslamArticles.fold(words.joined(separator: " ")))
    }

    /// Every word has to hit, the rule the Tajweed Course searches by.
    private var results: [ArabicGrammarTopic] {
        let terms = IslamArticles.fold(query).split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return [] }
        let matched = Self.searchIndex.filter { item in terms.allSatisfy { item.key.contains($0) } }.map(\.topic)
        return SearchRank.sorted(matched, by: query) { topic in [topic.title, topic.arabic] }
    }

    #if DEBUG
    /// `-grammarTopic <id>` (any lesson id, link key or old page id): that lesson pushed as the course
    /// appears, for screenshots.
    @State private var debugOpenTopic = false
    private static var debugTopic: ArabicGrammarTopic? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: "-grammarTopic"), arguments.indices.contains(idx + 1) else { return nil }
        return ArabicGrammarTopic.named(arguments[idx + 1])
    }
    #endif

    var body: some View {
        #if os(iOS)
        ScrollViewReader { proxy in
            list
                .onChange(of: scrollTarget) { target in
                    guard let target else { return }
                    withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.3)) {
                        proxy.scrollTo(Self.chapterAnchor(target), anchor: .top)
                    }
                    scrollTarget = nil
                }
        }
        #else
        list
        #endif
    }

    private var list: some View {
        List {
            Group {
                if query.isEmpty {
                    #if os(iOS)
                    heroSection

                    WhoItIsForSection(text: String(localized: "A full course for beginners. Start at lesson one with no grammar at all, and go through it in order.")) {
                        OpenScreenLink(screen: .grammarFoundations) {
                            GrammarFoundationsView()
                        } label: {
                            foundationsLabel
                        }
                    }
                    #endif
                    continueSection

                    #if os(iOS) && HAS_QURAN
                    InPicturesSection(warm: { await GrammarPicturesView.warm() }) {
                        NavigationLink(destination: LazyDestination { GrammarPicturesView() }) {
                            PictureDoorLabel(title: String(localized: "Grammar in Pictures"),
                                             caption: String(localized: "The Quran\u{2019}s nouns, verbs and little words, drawn")) {
                                GrammarRingPlate()
                            }
                        }
                    }
                    #endif

                    ForEach(GrammarChapter.allCases) { chapterSection($0) }

                    alsoInTheAppSection
                } else {
                    let matches = results
                    if matches.isEmpty {
                        Section {
                            EmptyStateView("No lessons match \"\(query)\".", symbol: "magnifyingglass", size: .page)
                        }
                    } else {
                        Section(header: SectionPillHeader(title: String(localized: "LESSONS"), count: matches.count)) {
                            ForEach(matches) { lessonLink($0).scrollDownRow($0.id) }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        #if os(watchOS)
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search"))
        .applyConditionalListStyle()
        #else
        // Before the bottom bar: insets added first sit nearest the content.
        .applyConditionalListStyle()
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                      placeholder: String(localized: "Search lessons"))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #endif
        .scrollDownHost($searchText)
        .islamPageBar(resource: "arabicGrammar")
        .navigationTitle("Grammar Course")
        .openScreen(.grammarCourse)
        #if DEBUG
        // On the List itself: a hook on a lesson row only fires once that lazy row scrolls into view.
        .debugPushDestination(isPresented: $debugOpenTopic) {
            if let topic = Self.debugTopic { topic.pagedDestination }
        }
        .onAppear {
            if Self.debugTopic != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpenTopic = true }
            }
        }
        #endif
    }

    // MARK: The card

    #if os(iOS)
    /// The course's opening card: what it is, its size, and the chapters as a strip of numbered
    /// capsules (each scrolls to its chapter, filled once every lesson in it is done).
    private var heroSection: some View {
        let lessons = ArabicGrammarTopic.lessons
        let doneCount = lessons.filter { progress.isDone($0.rawValue) }.count
        let written = Self.minutes.count == lessons.count
        let total = Self.minutes.values.reduce(0, +)
        var stats = [
            ResourceHeroStat(lessons.count.formatted(), String(localized: "lessons")),
            ResourceHeroStat(GrammarChapter.allCases.count.formatted(), String(localized: "chapters")),
        ]
        if written { stats.append(ResourceHeroStat(Self.duration(total), String(localized: "in all"))) }
        return ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "LEARN ARABIC GRAMMAR"),
            systemImage: "graduationcap.fill",
            headline: String(localized: "Understand the Quran\u{2019}s Arabic, one step at a time"),
            message: String(localized: "Thirty-seven short lessons in teaching order. Each explains one idea in plain English, names every term in English and Arabic, shows each part of a Quran āyah in its own color with its job under it, and asks one question after each step."),
            stats: stats
        ) {
            VStack(alignment: .leading, spacing: 10) {
                chapterStrip
                if doneCount > 0 {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: Double(doneCount), total: Double(lessons.count))
                            .tint(accent)
                        Text("\(doneCount) of \(lessons.count) lessons done")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(accent)
                    }
                }
            }
        }.folding(.message))
    }

    private var chapterStrip: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("CHAPTERS")
                .font(.system(size: 9, weight: .heavy))
                .tracking(AppLanguage.letterSpacing(1.4))
                .foregroundColor(accent)
            WrappingHStack(spacing: 6, lineSpacing: 6) {
                ForEach(GrammarChapter.allCases) { chapter in
                    let topics = chapter.topics
                    let complete = topics.allSatisfy { progress.isDone($0.rawValue) }
                    Button {
                        Settings.shared.hapticFeedback()
                        scrollTarget = chapter
                    } label: {
                        Text("\(chapter.rawValue)".localizedDigits)
                            .font(.subheadline.weight(.heavy))
                            .monospacedDigit()
                            .foregroundColor(complete ? .white : accent)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(complete ? accent : accent.opacity(0.13)))
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(String(localized: "Chapter \(chapter.rawValue), \(chapter.title)"))
                }
            }
        }
    }
    #endif

    private static func duration(_ minutes: Int) -> String {
        guard minutes >= 90 else { return String(localized: "\(minutes) minutes") }
        let hours = (Double(minutes) / 60).rounded()
        return String(localized: "\(Int(hours)) hours")
    }

    // MARK: Continue

    @ViewBuilder
    private var continueSection: some View {
        if let next = ArabicGrammarTopic.continueLesson(done: progress.done), let number = next.number {
            // START HERE before the first lesson is done, CONTINUE after, as the Tajweed Course has it.
            let started = !progress.done.isEmpty
            Section(header: ResourceSectionHeader(started ? String(localized: "CONTINUE") : String(localized: "START HERE"),
                                                  icon: started ? "arrow.forward.circle" : "flag", accentTitle: true)) {
                NavigationLink(destination: LazyDestination { next.pagedDestination }) {
                    SettingsRowLabel(
                        title: next.title,
                        systemImage: "play.fill",
                        subtitle: String(localized: "Lesson \(number) of \(ArabicGrammarTopic.lessons.count)"),
                        tint: accent
                    )
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: Chapters

    /// A chapter's rows: its title card, then its lessons. One ForEach, so the strip's scroll finds the
    /// title by the ForEach's own id.
    private enum ChapterRow: Identifiable {
        case title(GrammarChapter)
        case lesson(ArabicGrammarTopic)

        var id: String {
            switch self {
            case .title(let chapter): return ArabicGrammarView.chapterAnchor(chapter)
            case .lesson(let topic): return topic.rawValue
            }
        }
    }

    static func chapterAnchor(_ chapter: GrammarChapter) -> String { "grammar-chapter-\(chapter.rawValue)" }

    private func chapterSection(_ chapter: GrammarChapter) -> some View {
        let topics = chapter.topics
        #if os(watchOS)
        // A row a chapter, its lessons opening under it: thirty-seven lessons would be eleven screens.
        let id = Self.chapterAnchor(chapter)
        let reached = GrammarChapter.allCases.first { $0.topics.contains { !progress.isDone($0.rawValue) } }
        let first = (reached ?? GrammarChapter.allCases.first).map(Self.chapterAnchor)
        return WatchIndexGroup(title: chapter.title, count: topics.count,
                               doneCount: topics.filter { progress.isDone($0.rawValue) }.count,
                               isOpen: openChapters.contains(id, first: first)) {
            openChapters.toggle(id, first: first)
        } rows: {
            ForEach(topics) { lessonLink($0) }
        }
        #else
        let rows = [ChapterRow.title(chapter)] + topics.map { ChapterRow.lesson($0) }
        return Section(header: Text("CHAPTER \(chapter.rawValue)")) {
            ForEach(rows) { row in
                switch row {
                case .title(let chapter): chapterTitle(chapter, topics: topics)
                case .lesson(let topic): lessonLink(topic)
                }
            }
        }
        #endif
    }

    private func chapterTitle(_ chapter: GrammarChapter, topics: [ArabicGrammarTopic]) -> some View {
        let done = topics.filter { progress.isDone($0.rawValue) }.count
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(chapter.title)
                .font(.headline.weight(.heavy))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            CountPill(count: topics.count, countText: done > 0 ? String(localized: "\(done) of \(topics.count) done")
                        : (topics.count == 1 ? String(localized: "1 lesson") : String(localized: "\(topics.count) lessons")))
        }
        .padding(.vertical, 4)
    }

    /// A lesson's row and its page: the chapter cards and the search results share it.
    private func lessonLink(_ topic: ArabicGrammarTopic) -> some View {
        NavigationLink(destination: LazyDestination { topic.pagedDestination }) {
            GrammarLessonRow(topic: topic, done: progress.isDone(topic.rawValue), minutes: Self.minutes[topic])
        }
    }

    // MARK: Also in the app

    /// Every door from the course to another screen, closest first: the pages that explain the same ideas and
    /// the practice that asks them, then the glossary and the alphabet's pages a grammar reader keeps going
    /// back to (Design Grammar section 9). Two sections until 2026-12-24 (QUICK REFERENCE, LEARN MORE).
    private var alsoInTheAppSection: some View {
        Section {
            grammarRows
            referenceRows
            learnMoreRows
        } header: {
            AlsoInTheAppHeader(count: Self.alsoInTheAppCount)
        } footer: {
            Text("Every Quran example in these lessons is the Hafs an Aasim text in the mushaf\u{2019}s own spelling, with its surah and ayah beside it. Example ayahs play in your chosen reciter.")
        }
    }

    /// The rows `alsoInTheAppSection` draws on this platform.
    private static var alsoInTheAppCount: Int {
        #if os(iOS) && HAS_QURAN
        return 1 + 4 + 4
        #elseif os(iOS)
        return 1 + 3 + 4
        #else
        return 1 + 3 + 2
        #endif
    }

    /// The other two grammar resources: what explains, and what asks.
    @ViewBuilder
    private var grammarRows: some View {
        // On the phone Foundations' door stands at the top, in WHO IT IS FOR.
        #if os(iOS)
        OpenScreenLink(screen: .grammarPractice) {
            GrammarPracticeView()
        } label: {
            TajweedLinkLabel(systemImage: "checkmark.seal.fill", title: String(localized: "Grammar Practice"),
                             caption: String(localized: "The Grammar Test, and a drill for each skill"))
        }
        #else
        NavigationLink(destination: LazyDestination { GrammarFoundationsView() }) { foundationsLabel }
        #endif
    }

    private var foundationsLabel: some View {
        TajweedLinkLabel(systemImage: "lightbulb.fill",
                         title: WatchMetric.pick(String(localized: "Know Some Already? See Foundations"), watch: String(localized: "Grammar Foundations")),
                         caption: String(localized: "A quick overview: every idea on a page of its own, to look up or to teach from"))
    }

    @ViewBuilder
    private var referenceRows: some View {
        Group {
            NavigationLink(destination: LazyDestination { ArabicGrammarTopic.terms.pagedDestination }) {
                TajweedLinkLabel(systemImage: ArabicGrammarTopic.terms.systemImage, title: ArabicGrammarTopic.terms.title,
                                 caption: ArabicGrammarTopic.terms.caption)
            }

            #if os(iOS) && HAS_QURAN
            NavigationLink(destination: LazyDestination { QuranWordsView() }) {
                TajweedLinkLabel(systemImage: "text.book.closed", title: String(localized: "Quran Words"),
                                 caption: String(localized: "The 500 most common words, four in five of what you recite"))
            }
            #endif

            NavigationLink(destination: LazyDestination { DefaultTashkeelView() }) {
                TajweedLinkLabel(systemImage: "character.cursor.ibeam", title: String(localized: "Default Tashkeel"),
                                 caption: String(localized: "Which mark a letter carries"))
            }

            NavigationLink(destination: LazyDestination { HamzatulWaslView() }) {
                TajweedLinkLabel(systemImage: "link", title: String(localized: "Hamzatul WaSl"),
                                 caption: String(localized: "The hamza you only say at a start"))
            }
        }
    }

    @ViewBuilder
    private var learnMoreRows: some View {
        Group {
            NavigationLink(destination: LazyDestination { ArabicView() }) {
                TajweedLinkLabel(systemImage: "character.textbox.ar", title: String(localized: "Arabic Alphabet"),
                                 caption: String(localized: "Every letter, its shapes, its marks and its sound"))
            }

            #if os(iOS)
            NavigationLink(destination: LazyDestination { ArabicPracticeView() }) {
                TajweedLinkLabel(systemImage: "checklist", title: String(localized: "Arabic Practice"),
                                 caption: String(localized: "The Reading Test, the drills and the tongue twisters"))
            }
            #endif

            NavigationLink(destination: LazyDestination { TajweedFoundationsView() }) {
                TajweedLinkLabel(systemImage: "waveform", title: String(localized: "Tajweed Foundations"),
                                 caption: String(localized: "Every rule of tajweed, one page each"))
            }

            // The old Overview's door (its WHO WROTE IT DOWN section): how the dots and marks came to be
            // written, the story Lesson 1 tells in short.
            #if os(iOS)
            ArticleDoorRow(door: .article("PreservationScriptView"))
            #endif
        }
    }
}

/// One lesson in the course: its number (a check once it is done), the title with its Arabic name
/// across from it (under it when the line is short of room), what it teaches, and its minutes.
struct GrammarLessonRow: View {
    @Environment(\.appearance) private var appearance

    let topic: ArabicGrammarTopic
    let done: Bool
    let minutes: Int?

    var body: some View {
        #if os(watchOS)
        WatchIndexRow(topic.title, detail: minutes.map { String(localized: "\($0) min") }) {
            WatchLessonMark(number: topic.number, done: done)
        }
        #else
        phoneBody
        #endif
    }

    private var phoneBody: some View {
        HStack(alignment: .center, spacing: 12) {
            Group {
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.subheadline)
                        .foregroundColor(appearance.accent)
                } else {
                    Text(topic.number.map { String($0).localizedDigits } ?? "")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 26)

            VStack(alignment: .leading, spacing: 2) {
                LessonTitleLine(title: topic.title, arabic: topic.arabic, tint: appearance.accent)
                Text(minutes.map { String(localized: "\(topic.caption) \u{00B7} \($0) min") } ?? topic.caption)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? String(localized: "Done") : "")
    }
}

/// One page of the index: an accent chip, the title with the page's Arabic name across from it, and
/// what the page covers under both, the row Tajweed Foundations lists its pages with. The Arabic is
/// never cut: the title wraps first, and at the accessibility sizes the Arabic is left out.
struct GrammarTopicRow: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let topic: ArabicGrammarTopic

    var body: some View {
        #if os(watchOS)
        WatchIndexRow(topic.title, systemImage: topic.systemImage, arabic: topic.arabic)
        #else
        phoneBody
        #endif
    }

    private var phoneBody: some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: topic.systemImage, size: 30)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 8) {
                    Text(topic.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 4)

                    if !dynamicTypeSize.isAccessibilitySize {
                        Text(topic.arabic)
                            .font(appearance.islamArabicFont(base: 15, relativeTo: .subheadline))
                            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                            .foregroundColor(appearance.accent)
                            .lineLimit(1)
                            .fixedSize()
                            .accessibilityHidden(true)
                    }
                }

                Text(topic.caption)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 3)
    }
}
