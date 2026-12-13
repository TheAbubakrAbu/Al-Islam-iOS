import SwiftUI

// Arabic Grammar, the course (Docs/Product/Grammar Course Design.md, 2026-12-12; Abu: "make it more
// like the tajweed course, easier and organized, and don't just throw me in there"). The resource was
// a reference of 31 pages in groups (2026-12-06); it is now one course of 35 lessons in 8 chapters, in
// teaching order, in the Tajweed Course's look: the opening card with the chapters as a strip, Continue,
// a card per chapter with its numbered lessons (a check once done), the quick reference, and a search
// of the lessons. The catalog is GrammarCourse.swift; a lesson's page is GrammarLessonKit.swift. Every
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
    #endif

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var accent: Color { appearance.accent }

    /// Each written lesson's reading time, worked out once (a lesson is rebuilt from its strings on
    /// every read, and the rows would read all 35 on every body pass).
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
                    #endif
                    continueSection

                    ForEach(GrammarChapter.allCases) { chapterSection($0) }

                    referenceSection

                    learnMoreSection

                    Section(footer:
                        Text("Every Quran example in these lessons is the Hafs an Aasim text in the mushaf\u{2019}s own spelling, with its surah and ayah beside it. Example ayahs play in your chosen reciter.")
                    ) { EmptyView() }
                } else {
                    let matches = results
                    if matches.isEmpty {
                        Section {
                            EmptyStateView("No lessons match \"\(query)\".", symbol: "magnifyingglass", size: .page)
                        }
                    } else {
                        Section(header: SectionPillHeader(title: String(localized: "LESSONS"), count: matches.count)) {
                            ForEach(matches) { lessonLink($0) }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        #if os(watchOS)
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search lessons"))
        .applyConditionalListStyle()
        #else
        // Before the bottom bar: insets added first sit nearest the content.
        .applyConditionalListStyle()
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBarWithShare(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                               placeholder: String(localized: "Search lessons"),
                               share: PageShare(link: .resource("arabicGrammar"), title: String(localized: "Arabic Grammar")))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #endif
        .navigationTitle("Arabic Grammar")
        // Ask AI at the top right, over the whole course, in place of the Islam Settings gear (Abu,
        // 2026-12-13: "Remove put ask ai like tajweed"); the Islam tab's door leaves this page alone.
        .articleAIButton(article: "Grammar-course") { ArabicGrammarTopic.courseAIArticle() }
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
            message: String(localized: "Thirty-five short lessons in teaching order. Each explains one idea in plain English, names every term in English and Arabic, shows each part of a Quran ayah in its own colour with its job under it, and asks one question after each step."),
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
            Section(header: Text("CONTINUE")) {
                NavigationLink(destination: LazyDestination { next.pagedDestination }) {
                    SettingsRowLabel(
                        title: next.title,
                        systemImage: "play.fill",
                        subtitle: progress.done.isEmpty ? String(localized: "Start with Lesson 1")
                                                        : String(localized: "Lesson \(number) of \(ArabicGrammarTopic.lessons.count)"),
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
        let rows = [ChapterRow.title(chapter)] + topics.map { ChapterRow.lesson($0) }
        return Section(header: Text("CHAPTER \(chapter.rawValue)")) {
            ForEach(rows) { row in
                switch row {
                case .title(let chapter): chapterTitle(chapter, topics: topics)
                case .lesson(let topic): lessonLink(topic)
                }
            }
        }
    }

    private func chapterTitle(_ chapter: GrammarChapter, topics: [ArabicGrammarTopic]) -> some View {
        let done = topics.filter { progress.isDone($0.rawValue) }.count
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(chapter.title)
                .font(.headline.weight(.heavy))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(done > 0 ? String(localized: "\(done) of \(topics.count) done")
                          : (topics.count == 1 ? String(localized: "1 lesson") : String(localized: "\(topics.count) lessons")))
                .font(.caption2.weight(.bold))
                .foregroundColor(done == topics.count ? accent : .secondary)
        }
        .padding(.vertical, 4)
    }

    /// A lesson's row and its page: the chapter cards and the search results share it.
    private func lessonLink(_ topic: ArabicGrammarTopic) -> some View {
        NavigationLink(destination: LazyDestination { topic.pagedDestination }) {
            GrammarLessonRow(topic: topic, done: progress.isDone(topic.rawValue), minutes: Self.minutes[topic])
        }
    }

    // MARK: Quick reference

    /// The glossary, then the alphabet's pages a grammar reader keeps going back to.
    private var referenceSection: some View {
        Section(header: Text("QUICK REFERENCE")) {
            NavigationLink(destination: LazyDestination { ArabicGrammarTopic.terms.pagedDestination }) {
                GrammarTopicRow(topic: .terms)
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

    // MARK: Learn more

    private var learnMoreSection: some View {
        Section(header: Text("LEARN MORE")) {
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
/// across from it, what it teaches, and its minutes. The title takes the width first; the Arabic
/// shrinks beside it, and at the accessibility sizes it is left out.
struct GrammarLessonRow: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let topic: ArabicGrammarTopic
    let done: Bool
    let minutes: Int?

    var body: some View {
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
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(topic.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                    Spacer(minLength: 6)
                    #if os(iOS)
                    if !dynamicTypeSize.isAccessibilitySize {
                        Text(topic.arabic)
                            .font(appearance.islamArabicFont(base: 15, relativeTo: .subheadline))
                            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                            .foregroundColor(appearance.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                            .frame(maxWidth: 120, alignment: .trailing)
                            .accessibilityHidden(true)
                    }
                    #endif
                }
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

/// Pages a grammar page leans on or leads to, at its foot above Previous | Next: one row each, the
/// index's own row. A page already on the stack is greyed, not a door back into itself
/// (`OpenScreenLink`, `no-infinite-nav-chains`), and each opens with its own pager.
struct GrammarRelatedSection: View {
    let topics: [ArabicGrammarTopic]
    var title: String = String(localized: "SEE ALSO")

    init(_ topics: [ArabicGrammarTopic], title: String = String(localized: "SEE ALSO")) {
        self.topics = topics
        self.title = title
    }

    var body: some View {
        Section(header: Text(title)) {
            ForEach(topics) { topic in
                #if os(iOS)
                OpenScreenLink(screen: .arabicGrammar, id: topic.rawValue) {
                    topic.pagedDestination
                } label: {
                    GrammarTopicRow(topic: topic)
                }
                #else
                NavigationLink(destination: LazyDestination { topic.destination }) {
                    GrammarTopicRow(topic: topic)
                }
                #endif
            }
        }
    }
}


#if DEBUG && os(iOS)
// MARK: - THROWAWAY design probe (2026-12-12)
// One course lesson (The Nominal Sentence) in the proposed layout, with three Quran-card styles to choose
// from: `-launchTabIslam -islamDestination arabicGrammar -grammarProbe a|b|c`, and
// `-grammarProbeOnly hero,words,idea,see,remember,check,next` to bring lower cards up for a screenshot.
// Delete this whole block (and its hook in IslamView) once a style is chosen.

enum GrammarProbe {
    static var style: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: "-grammarProbe"), arguments.indices.contains(idx + 1) else { return nil }
        return arguments[idx + 1]
    }

    static var only: Set<String>? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: "-grammarProbeOnly"), arguments.indices.contains(idx + 1) else { return nil }
        return Set(arguments[idx + 1].split(separator: ",").map(String.init))
    }

    enum Role {
        case subject, predicate

        var color: Color {
            switch self {
            case .subject: return .blue
            case .predicate: return .orange
            }
        }

        var english: String {
            switch self {
            case .subject: return "Subject"
            case .predicate: return "Predicate"
            }
        }

        var arabic: String {
            switch self {
            case .subject: return "مُبۡتَدَأ"
            case .predicate: return "خَبَر"
            }
        }

        var reading: String {
            switch self {
            case .subject: return "mubtada\u{2019}"
            case .predicate: return "khabar"
            }
        }

        var gloss: String {
            switch self {
            case .subject: return "what you talk about"
            case .predicate: return "what you say about it"
            }
        }
    }

    struct Part: Identifiable {
        let id = UUID()
        let arabic: String
        let role: Role?
        var ending: String = ""
    }

    struct Piece: Identifiable {
        let id = UUID()
        let text: String
        let role: Role?
    }

    struct Example: Identifiable {
        let id = UUID()
        let parts: [Part]
        let surah: String
        let reference: String
        let reading: String
        let translation: [Piece]
        let why: String

        var arabic: String { parts.map(\.arabic).joined(separator: " ") }
    }

    static let ikhlaas = Example(
        parts: [Part(arabic: "ٱللَّهُ", role: .subject, ending: "damma  ـُ"),
                Part(arabic: "ٱلصَّمَدُ", role: .predicate, ending: "damma  ـُ")],
        surah: "Al-Ikhlaas", reference: "112:2", reading: "allaahu S-Samad",
        translation: [Piece(text: "Allah", role: .subject), Piece(text: ", ", role: nil),
                      Piece(text: "the Eternal Refuge", role: .predicate), Piece(text: ".", role: nil)],
        why: "Both parts end in a damma: allaah-u, aS-Samad-u. That u-sound is raf\u{2019}.")

    static let fath = Example(
        parts: [Part(arabic: "مُّحَمَّدٞ", role: .subject, ending: "tanween  ـٌ"),
                Part(arabic: "رَّسُولُ ٱللَّهِ", role: .predicate, ending: "damma  ـُ")],
        surah: "Al-Fath", reference: "48:29", reading: "muHammadur rasoolu llaah",
        translation: [Piece(text: "Muhammad", role: .subject), Piece(text: " is ", role: nil),
                      Piece(text: "the Messenger of Allah", role: .predicate), Piece(text: ".", role: nil)],
        why: "MuHammad has no al, so its u-sound is doubled into tanween: muHammad-un. Rasool-u has a plain damma.")

    static let faatiha = Example(
        parts: [Part(arabic: "ٱلۡحَمۡدُ", role: .subject, ending: "damma  ـُ"),
                Part(arabic: "لِلَّهِ", role: .predicate, ending: "a phrase")],
        surah: "Al-Faatiha", reference: "1:2", reading: "al-Hamdu lillaah",
        translation: [Piece(text: "All praise", role: .subject), Piece(text: " is due ", role: nil),
                      Piece(text: "to Allah", role: .predicate), Piece(text: ".", role: nil)],
        why: "The predicate here is not one word but a phrase: li, to, with Allah after it.")
}

struct GrammarCourseProbe: View {
    @Environment(\.appearance) private var appearance

    private var style: String { GrammarProbe.style ?? "a" }

    private func shows(_ card: String) -> Bool { GrammarProbe.only?.contains(card) ?? true }

    var body: some View {
        List {
            Group {
                if shows("hero") { hero }
                if shows("words") { newWords }
                if shows("idea") { idea }
                if shows("see") { seeIt }
                if shows("remember") { remember }
                if shows("check") { check }
                if shows("next") { next }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("The Nominal Sentence")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Lesson 23 of 35")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {} label: { Image(systemName: "chevron.backward") }
                Button {} label: { Image(systemName: "chevron.forward") }
            }
        }
    }

    // MARK: Hero

    private var hero: some View {
        Section {
            ResourceHero(eyebrow: "CHAPTER 5 \u{00B7} THE SENTENCE", systemImage: "graduationcap.fill",
                         headline: "The Nominal Sentence", arabic: "الجُملَةُ الاسمِيَّة", source: "al-jumlah al-ismiyyah",
                         message: "A sentence that starts with a noun. It has two parts, and it needs no word for is.") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward.circle")
                        Text("Builds on: The Three Endings, Al and Tanween")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    HStack {
                        Spacer()
                        Text("6 min").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                    }
                }
            }
            .articleCardRow()
        }
    }

    // MARK: New words

    private var newWords: some View {
        Section(header: StudyStageHeader(systemImage: "character.book.closed.ar", title: "New Words",
                                         blurb: "Two words you will meet in every lesson from here on.")) {
            VStack(spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    termCard(.subject)
                    termCard(.predicate)
                }
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.layoutDirection, .rightToLeft)

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("Also used:").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text("مَرۡفُوع")
                        .font(termFont(17))
                        .arabicFontDesign(custom: appearance.useFontArabic && appearance.islamUsesCustomArabicFace)
                    Text("raf\u{2019}, the u-ending (Lesson 8)").font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
            }
            .padding(.vertical, 6)
        }
    }

    private func termFont(_ size: CGFloat) -> Font {
        appearance.useFontArabic ? appearance.islamArabicFont(base: size, relativeTo: .title) : .system(size: size)
    }

    private func termCard(_ role: GrammarProbe.Role) -> some View {
        VStack(spacing: 4) {
            Text(role.arabic)
                .font(termFont(30))
                .arabicFontDesign(custom: appearance.useFontArabic && appearance.islamUsesCustomArabicFace)
                .foregroundColor(role.color)
            Text(role.english)
                .font(.headline)
            Text(role.gloss)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text(role.reading)
                .font(.caption2.italic())
                .foregroundStyle(.tertiary)
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(role.color.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(role.color.opacity(0.35), lineWidth: 1))
    }

    // MARK: The idea

    private var idea: some View {
        Section(header: StudyStageHeader(systemImage: "lightbulb", title: "The Idea")) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Some sentences start with a noun. Arabic calls these nominal sentences, and every one has two parts:")
                formula
                Text("There is no word for is. Put the two parts side by side and the sentence is already complete.")
                Text("Both parts end in the u-sound, raf\u{2019}: a damma, or tanween when the word has no al.")
            }
            .font(.body)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 6)
        }
    }

    /// Subject + predicate = a sentence, right to left like the script.
    private var formula: some View {
        HStack(spacing: 8) {
            formulaBox(.subject)
            Image(systemName: "plus").font(.caption.weight(.heavy)).foregroundStyle(.secondary)
            formulaBox(.predicate)
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func formulaBox(_ role: GrammarProbe.Role) -> some View {
        VStack(spacing: 2) {
            Text(role.arabic)
                .font(termFont(22))
                .arabicFontDesign(custom: appearance.useFontArabic && appearance.islamUsesCustomArabicFace)
                .foregroundColor(role.color)
            Text(role.english).font(.caption.weight(.bold))
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(role.color.opacity(0.12)))
    }

    // MARK: See it

    private var seeIt: some View {
        Group {
            Section(header: StudyStageHeader(systemImage: "book.closed", title: "See It in the Quran",
                                             blurb: "Each colour is one part of the sentence. Tap play to hear it.")) {
                stepLabel(1, "Both parts are raf\u{2019}", "Listen for the u-sound at the end of each part.")
                card(GrammarProbe.ikhlaas)
                card(GrammarProbe.fath)
            }
            Section {
                stepLabel(2, "The predicate can be a phrase", "A little word like li (to) with its noun can be the whole predicate.")
                card(GrammarProbe.faatiha)
            }
        }
    }

    private func stepLabel(_ number: Int, _ title: String, _ line: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(number)")
                .font(.caption.weight(.heavy))
                .foregroundColor(appearance.accent)
                .frame(width: 22, height: 22)
                .background(Circle().fill(appearance.accent.opacity(0.14)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.bold))
                Text(line).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func card(_ example: GrammarProbe.Example) -> some View {
        switch style {
        case "b": ProbeCardB(example: example)
        case "c": ProbeCardC(example: example)
        default: ProbeCardA(example: example)
        }
    }

    // MARK: Remember, check, next

    private var remember: some View {
        Section(header: StudyStageHeader(systemImage: "pin", title: "Remember")) {
            VStack(alignment: .leading, spacing: 10) {
                bullet("A nominal sentence starts with a noun: the subject.")
                bullet("The predicate says something about it. There is no word for is.")
                bullet("Both are raf\u{2019}: they end in the u-sound.")
            }
            .padding(.vertical, 6)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "circle.fill").font(.system(size: 6)).foregroundColor(appearance.accent)
            Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var check: some View {
        Section(header: StudyStageHeader(systemImage: "target", title: "Check Yourself", blurb: "Answer from the lesson, not from a guess.")) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Which word is the subject?").font(.subheadline.weight(.semibold))
                Text("وَٱللَّهُ غَفُورٞ رَّحِيمٞ")
                    .font(Font.arabic(Settings.hafsUthmaniFontName, size: 28, relativeTo: .title2))
                    .arabicFontDesign(custom: true)
                    .frame(maxWidth: .infinity)
                ForEach(["ٱللَّهُ  Allah", "غَفُورٞ  ghafoor", "رَّحِيمٞ  raHeem"], id: \.self) { option in
                    Text(option)
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.12)))
                }
            }
            .padding(.vertical, 6)
        }
    }

    private var next: some View {
        Section(header: StudyStageHeader(systemImage: "arrow.turn.down.right", title: "Next Lesson")) {
            SettingsRowLabel(title: "The Verbal Sentence", systemImage: "arrow.right.circle.fill",
                             subtitle: "A sentence that starts with a verb: who did it, and to what", tint: appearance.accent,
                             showsChevron: true)
        }
    }
}

// MARK: Card pieces shared by the three styles

private struct ProbeCardHeader: View {
    @Environment(\.appearance) private var appearance
    let example: GrammarProbe.Example

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                TajweedCapsLabel("Quran")
                Text("\(example.surah) \u{00B7} \(example.reference)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "play.fill")
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(appearance.accent))
        }
    }
}

private struct ProbeTranslation: View {
    let example: GrammarProbe.Example

    var body: some View {
        example.translation.reduce(Text("")) { line, piece in
            line + Text(piece.text)
                .foregroundColor(piece.role?.color ?? .primary)
                .fontWeight(piece.role == nil ? .regular : .semibold)
        }
        .font(.subheadline)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct ProbeWhy: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lightbulb.fill").font(.caption).foregroundColor(.yellow)
            Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private let probeQuranFont: (CGFloat) -> Font = { Font.arabic(Settings.hafsUthmaniFontName, size: $0, relativeTo: .title) }

// MARK: Style A: word blocks

private struct ProbeCardA: View {
    let example: GrammarProbe.Example

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ProbeCardHeader(example: example)

            HStack(alignment: .top, spacing: 10) {
                ForEach(example.parts) { part in
                    VStack(spacing: 6) {
                        Text(part.arabic)
                            .font(probeQuranFont(30))
                            .arabicFontDesign(custom: true)
                            .foregroundColor(part.role?.color ?? .primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill((part.role?.color ?? .secondary).opacity(0.13)))
                        if let role = part.role {
                            VStack(spacing: 0) {
                                Text(role.english).font(.caption.weight(.bold)).foregroundColor(role.color)
                                Text(role.arabic).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .environment(\.layoutDirection, .leftToRight)
                }
            }
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .rightToLeft)

            VStack(alignment: .leading, spacing: 4) {
                ProbeTranslation(example: example)
                Text(example.reading).font(.caption.italic()).foregroundStyle(.tertiary)
            }
            ProbeWhy(text: example.why)
        }
        .padding(.vertical, 8)
    }
}

// MARK: Style B: the ayah as one line, a coloured bar and label under each part

private struct ProbeCardB: View {
    let example: GrammarProbe.Example

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ProbeCardHeader(example: example)

            HStack(alignment: .top, spacing: 14) {
                ForEach(example.parts) { part in
                    VStack(spacing: 5) {
                        Text(part.arabic)
                            .font(probeQuranFont(34))
                            .arabicFontDesign(custom: true)
                            .foregroundColor(part.role?.color ?? .primary)
                        if let role = part.role {
                            Capsule().fill(role.color).frame(height: 3)
                            Text("\(role.english) \u{00B7} \(role.arabic)")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(role.color)
                                .fixedSize()
                        }
                    }
                    .fixedSize()
                    .environment(\.layoutDirection, .leftToRight)
                }
            }
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .rightToLeft)

            Divider()
            ProbeTranslation(example: example)
            ProbeWhy(text: example.why)
        }
        .padding(.vertical, 8)
    }
}

// MARK: Style C: the ayah, then a word-by-word breakdown

private struct ProbeCardC: View {
    let example: GrammarProbe.Example

    private var ayah: Text {
        example.parts.enumerated().reduce(Text("")) { line, item in
            line + Text((item.offset == 0 ? "" : " ") + item.element.arabic).foregroundColor(item.element.role?.color ?? .primary)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ProbeCardHeader(example: example)

            ayah
                .font(probeQuranFont(34))
                .arabicFontDesign(custom: true)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)

            ProbeTranslation(example: example)

            VStack(spacing: 0) {
                ForEach(example.parts) { part in
                    if let role = part.role {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 2).fill(role.color).frame(width: 4, height: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(role.english)  \(role.arabic)").font(.subheadline.weight(.semibold))
                                Text(part.ending).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Text(part.arabic)
                                .font(probeQuranFont(24))
                                .arabicFontDesign(custom: true)
                                .foregroundColor(role.color)
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
            .padding(.horizontal, 10)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))

            ProbeWhy(text: example.why)
        }
        .padding(.vertical, 8)
    }
}
#endif
