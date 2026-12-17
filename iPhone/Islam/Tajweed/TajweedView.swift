import SwiftUI

// The Tajweed Course: the course's home (TajweedCourse.swift).
//
// On 2026-09-23 Al-Islam's fourteen Tajweed Foundations pages and the course Jamil Hammoudeh wrote for
// Tilawa were merged lesson by lesson into one course, in the course's design (Scripts/
// tajweed_foundations.py maps every topic to its lessons), and for ten days this screen was called
// Tajweed Foundations. Abu, 2026-10-03, brought the reference back as its own resource
// (TajweedFoundations.swift) and kept this as the Tajweed Course, with everything the merge put in it.
// This screen is the course's index in Tilawa's layout: what the course is, the quick references,
// then the four stages, each holding its chapters, each holding its lessons, and the articles it
// points to at the end.
//
// The phone draws the full index and lessons (TajweedLessons.swift); the watch reads the same pack
// with a compact index and lesson page, below.

#if os(iOS)
struct TajweedCourseView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var progress = TajweedLessonProgress.shared
    @ObservedObject private var testProgress = TajweedTestProgress.shared

    /// The course, parsed off the main thread in the task below (500 KB); a spinner stands in until
    /// it lands.
    @State private var course: TajweedLessonsStore.Course? = TajweedLessonsStore.shared.courseIfLoaded
    @State private var showTajweedLegend = false
    @State private var searchText = ""
    @State private var barsCollapsed = false

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Each lesson's folded search key (both titles, the transliteration, the summary, the key points
    /// and the rule code), by lesson id. The lessons come off a pack parsed after the screen appears,
    /// so there is no static index to build at launch: a key is folded the first time its lesson is
    /// searched and kept, so a keystroke pays for 58 dictionary lookups, never 58 folds. The store
    /// parses the course once and keeps it, so the keys never go stale. Locked the way
    /// `SettingsSearch.foldedByID` is.
    private static let searchKeysLock = NSLock()
    nonisolated(unsafe) private static var searchKeys: [String: String] = [:]

    private static func searchKey(for lesson: TajweedLesson) -> String {
        searchKeysLock.lock()
        if let key = searchKeys[lesson.id] { searchKeysLock.unlock(); return key }
        searchKeysLock.unlock()
        let english = [lesson.titleEn, lesson.titleAr, lesson.translit, lesson.summary, lesson.ruleCode ?? ""] + lesson.keyPoints
        // The title and summary as a translated interface shows them, after the English, where they differ.
        let shown = [lesson.titleEn.localizedDisplay, lesson.summary.localizedDisplay].filter { !english.contains($0) }
        let key = IslamArticles.fold((english + shown).joined(separator: " "))
        searchKeysLock.lock(); searchKeys[lesson.id] = key; searchKeysLock.unlock()
        return key
    }

    /// Every term has to hit, the rule the Prophecies and Miracles indexes search by.
    private func results(in lessons: [TajweedLesson]) -> [TajweedLesson] {
        let terms = IslamArticles.fold(query).split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return [] }
        let matched = lessons.filter { lesson in
            let key = Self.searchKey(for: lesson)
            return terms.allSatisfy { key.contains($0) }
        }
        return SearchRank.sorted(matched, by: query) { lesson in
            [lesson.titleEn, lesson.titleAr, lesson.translit] + [lesson.titleEn.localizedDisplay].filter { $0 != lesson.titleEn }
        }
    }

    #if DEBUG
    /// `-openTajweedLesson <id>`: that lesson pushed as the course appears, for screenshots.
    @State private var debugOpenLesson = false
    /// `-tajweedTest`: the Tajweed Test ladder pushed as the course appears.
    @State private var debugOpenTest = false
    private static var debugLessonID: String? {
        guard let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-openTajweedLesson"),
              ProcessInfo.processInfo.arguments.indices.contains(idx + 1) else { return nil }
        return ProcessInfo.processInfo.arguments[idx + 1]
    }
    #endif

    private var accent: Color { appearance.accent }

    #if DEBUG
    /// `-tajweedIndexOnly <parts>`: only those parts of the index (overview, test, stages, learnmore), so a
    /// screenshot reaches the chapter cards.
    private static let debugOnly: Set<String>? = {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-tajweedIndexOnly"), args.indices.contains(idx + 1) else { return nil }
        return Set(args[idx + 1].split(separator: ",").map(String.init))
    }()
    #endif

    private func shows(_ part: String) -> Bool {
        #if DEBUG
        return Self.debugOnly?.contains(part) ?? true
        #else
        return true
        #endif
    }

    var body: some View {
        let _ = RenderCounter.hit("TajweedCourseView")
        let lessons = course?.lessons ?? []
        let numbers = Dictionary(lessons.enumerated().map { ($1.id, $0 + 1) }, uniquingKeysWith: { first, _ in first })

        List {
            Group {
                if query.isEmpty {
                    if shows("overview") { overviewSection(lessons: lessons) }

                    if course != nil, shows("pictures") {
                        InPicturesSection {
                            NavigationLink(destination: LazyDestination { TajweedCoursePicturesView() }) {
                                PictureDoorLabel(title: String(localized: "Your Tajweed"),
                                                 caption: String(localized: "Every lesson on one shelf, the test as a climb, and what each rule opens")) {
                                    CourseShelfPlate()
                                }
                            }
                        }
                    }

                    if course != nil, shows("test") { testSection }

                    if course == nil, TajweedLessonsStore.isBundled { loadingSection(.row) }

                    if let course, shows("stages") {
                        ForEach(Array(course.stages.enumerated()), id: \.element.id) { stageIndex, stage in
                            let chapters = course.chapters.filter { $0.stage == stage.id }
                            ForEach(Array(chapters.enumerated()), id: \.element.id) { chapterIndex, chapter in
                                chapterSection(chapter, numbers: numbers,
                                               stage: chapterIndex == 0 ? (stage: stage, number: stageIndex + 1) : nil)
                            }
                        }

                        // Chapters whose stage the pack does not name still list.
                        let known = Set(course.stages.map(\.id))
                        ForEach(course.chapters.filter { !known.contains($0.stage) }) { chapter in
                            chapterSection(chapter, numbers: numbers, stage: nil)
                        }
                    }

                    if shows("learnmore") { alsoInTheAppSection }
                } else if course == nil, TajweedLessonsStore.isBundled {
                    // Typed before the pack landed: the spinner, not "no lessons match".
                    loadingSection(.page)
                } else {
                    let matches = results(in: lessons)
                    if matches.isEmpty {
                        Section {
                            EmptyStateView("No lessons match \"\(query)\".", symbol: "magnifyingglass", size: .page)
                        }
                    } else {
                        Section(header: ResourceSectionHeader(String(localized: "LESSONS"), count: matches.count, icon: "magnifyingglass")) {
                            ForEach(matches) { lessonLink($0, number: numbers[$0.id]) }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        // NO `article:` here: that adds the per-page "Search this article" bar, and this screen is an
        // INDEX with its own lesson search below (two stacked search bars).
        .selectableArticleList()
        .navigationTitle("Tajweed Course")
        .openScreen(.tajweedCourse)
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            // The course's link beside its search (Abu, 2026-11-24: "allow me to share ... tajweed course").
            SearchBarWithShare(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                               placeholder: String(localized: "Search lessons"),
                               share: PageShare(link: .resource("tajweedCourse"), title: String(localized: "Tajweed Course")))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        // Same off-main parse the lessons do: parsing the pack in the body stalled first open.
        .task {
            guard course == nil, TajweedLessonsStore.isBundled else { return }
            course = await Task.detached(priority: .userInitiated) { TajweedLessonsStore.shared.course() }.value
        }
        .sheet(isPresented: $showTajweedLegend) {
            SheetNavigationContainer {
                TajweedLegendView()
            }
            .smallMediumSheetPresentation(startLarge: true)
        }
        #if DEBUG
        // The hook sits on the List itself: a hook on a lesson row only fires once that lazy row
        // scrolls into view.
        .debugPushDestination(isPresented: $debugOpenLesson) {
            if let id = Self.debugLessonID {
                TajweedLessonScreen(lessonID: id)
            }
        }
        .debugPushDestination(isPresented: $debugOpenTest) {
            TajweedTestView()
        }
        .onAppear {
            if Self.debugLessonID != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpenLesson = true }
            } else if ProcessInfo.processInfo.arguments.contains("-tajweedTest") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugOpenTest = true }
            }
        }
        #endif
    }

    // MARK: What the course is

    /// The course's stages for the hero's road (`TajweedCoursePathArt`, Abu, 2026-11-24: "Each Islamic
    /// resource should get one"): each with its lessons done and its finished chapters, and the pack's
    /// four, unfilled, until the pack is parsed, so the card keeps one height.
    private var pathStages: [TajweedPathStage] {
        guard let course, !course.stages.isEmpty else { return TajweedPathStage.placeholder }
        return course.stages.map { stage in
            let chapters = course.chapters.filter { $0.stage == stage.id }
            let stageLessons = chapters.flatMap(\.lessons)
            return TajweedPathStage(
                id: stage.id,
                title: stage.titleEn.localizedDisplay,
                arabic: stage.titleAr,
                lessons: stageLessons.count,
                done: stageLessons.filter { progress.isDone($0.id) }.count,
                chaptersDone: chapters.map { chapter in
                    !chapter.lessons.isEmpty && chapter.lessons.allSatisfy { progress.isDone($0.id) }
                }
            )
        }
    }

    /// The course's opening card (`ResourceHero`), then where to pick up once a lesson is done.
    @ViewBuilder
    private func overviewSection(lessons: [TajweedLesson]) -> some View {
        let doneCount = lessons.filter { progress.isDone($0.id) }.count
        let minutes = lessons.reduce(0) { $0 + $1.minutes }
        // Where to begin, then where to pick up: the first lesson in course order not yet marked done.
        let next = lessons.first(where: { !progress.isDone($0.id) })

        ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "LEARN TAJWEED"),
            systemImage: "graduationcap.fill",
            headline: String(localized: "Recite the Qur\u{2019}an with measured recitation."),
            source: String(localized: "Quran 73:4"),
            message: String(localized: "One course for all of tajweed, Hafs an Aasim by the way of ash-ShaaTibiyyah, taught in the classical order: read the letters, shape them, apply the rules, then read the mushaf. Every lesson explains its rule, shows it in real ayahs you can play, gives you words and patterns to practise, and ends with a self-check."),
            stats: lessons.isEmpty ? [] : [
                ResourceHeroStat(lessons.count.formatted(), String(localized: "lessons")),
                ResourceHeroStat((course?.chapters.count ?? 0).formatted(), String(localized: "chapters")),
                ResourceHeroStat(Self.duration(minutes), String(localized: "in all")),
            ]
        ) {
            TajweedCoursePathArt(stages: pathStages)

            if doneCount > 0, !lessons.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: Double(doneCount), total: Double(max(1, lessons.count)))
                        .tint(accent)
                    Text("\(doneCount) of \(lessons.count) lessons done")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(accent)
                }
            }
        }.folding(.message))

        if let next {
            // START HERE before the first lesson is done, CONTINUE after: one row under its own header,
            // as on every resource you work through (Design Grammar section 9).
            let position = (lessons.firstIndex(where: { $0.id == next.id }) ?? 0) + 1
            Section(header: ResourceSectionHeader(doneCount > 0 ? String(localized: "CONTINUE") : String(localized: "START HERE"),
                                                  icon: doneCount > 0 ? "arrow.forward.circle" : "flag", accentTitle: true)) {
                NavigationLink(destination: LazyDestination { TajweedLessonDetailView(lesson: next) }) {
                    SettingsRowLabel(
                        title: next.titleEn.localizedDisplay,
                        systemImage: "play.fill",
                        subtitle: String(localized: "Lesson \(position) of \(lessons.count)"),
                        tint: accent
                    )
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private static func duration(_ minutes: Int) -> String {
        guard minutes >= 90 else { return String(localized: "\(minutes) minutes") }
        let hours = (Double(minutes) / 60).rounded()
        return String(localized: "\(Int(hours)) hours")
    }

    // MARK: Test yourself

    /// The Tajweed Test (TajweedTestViews.swift): one scored test per chapter, built from the lessons.
    /// Its row shows the ladder's progress once there is some.
    @ViewBuilder
    private var testSection: some View {
        let tiers = course.map(TajweedTestLadder.tiers(in:)) ?? []
        let passed = testProgress.passedCount(in: tiers)
        Section(header: ResourceSectionHeader(String(localized: "TEST YOURSELF"), count: 2, icon: "checkmark.seal")) {
            NavigationLink(destination: LazyDestination { TajweedTestView() }) {
                SettingsRowLabel(
                    title: String(localized: "Tajweed Test"),
                    systemImage: "checkmark.seal.fill",
                    subtitle: passed > 0 ? String(localized: "\(passed) of \(tiers.count) chapters passed")
                        : String(localized: "A scored test for every chapter, built from its lessons"),
                    value: passed > 0 ? "\(passed)/\(tiers.count)" : nil
                )
                .padding(.vertical, 2)
            }

            // The makharij at speed (2026-11-17): the Arabic Alphabet's page, a door from here too.
            NavigationLink(destination: LazyDestination { TongueTwistersView() }) {
                SettingsRowLabel(
                    title: String(localized: "Tongue Twisters"),
                    systemImage: "mouth.fill",
                    subtitle: String(localized: "The letters people mix up, said fast, and four hard Quran phrases")
                )
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: Also in the app

    /// Every door from the course to another screen of the app, closest first: the tools beside the
    /// course, what to learn beside the rules, then the articles (Design Grammar section 9). Three
    /// sections until 2026-12-13 (QUICK REFERENCE, UNDERSTAND WHAT YOU RECITE, LEARN MORE). The credit is
    /// the page's last footer.
    private var alsoInTheAppSection: some View {
        Section {
            referenceRows
            #if HAS_QURAN
            understandRows
            #endif
            learnMoreRows
        } header: {
            AlsoInTheAppHeader(count: Self.alsoInTheAppCount)
        } footer: {
            Text("Curriculum by Jamil Hammoudeh for Tilawa, used with permission, merged lesson by lesson with Al-Islam's Tajweed Foundations. Hafs an Aasim, by the way of ash-ShaaTibiyyah. Example ayahs play in your chosen reciter.")
        }
    }

    /// The rows `alsoInTheAppSection` draws: four tools, the two Quran-reader pages, four articles.
    private static var alsoInTheAppCount: Int {
        #if HAS_QURAN
        return 4 + 2 + 4
        #else
        return 4 + 4
        #endif
    }

    /// The tools that sit beside the course rather than inside a lesson: Tajweed Foundations (every
    /// rule on a page of its own, to look up), the reader's colour legend, and the alphabet's two
    /// indexes of the letters tajweed is about.
    @ViewBuilder
    private var referenceRows: some View {
        Group {
            // Foundations links back here, so the row greys out when it is already on the stack.
            OpenScreenLink(screen: .tajweedFoundations) {
                TajweedFoundationsView()
            } label: {
                HStack(spacing: 12) {
                    AccentIconChip(systemImage: "waveform", size: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tajweed Foundations")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Text("Every rule on a page of its own, to look up")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Button {
                Settings.shared.hapticFeedback()
                showTajweedLegend = true
            } label: {
                HStack(spacing: 12) {
                    AccentIconChip(systemImage: "paintpalette.fill", size: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tajweed Legend")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Text("Every rule the Quran reader colors, for Hafs an Aasim")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Tajweed is about letters before it is about rules, so the alphabet's own index of them
            // is offered here too: where each is made, how it sounds, which rules it triggers.
            NavigationLink(destination: LazyDestination { LetterFamiliesView() }) {
                ArabicTopicLinkLabel(
                    specimen: "ص",
                    title: String(localized: "Letter Families"),
                    caption: String(localized: "Every letter by makhraj, sifaat and rule, in Arabic and English"),
                    preview: "الهَمس  الصَّفِير  القَلقَلَة  الغُنَّة"
                )
            }

            NavigationLink(destination: LazyDestination { SoundAlikeLettersView() }) {
                ArabicTopicLinkLabel(
                    specimen: "ذظ",
                    title: String(localized: "Sound-Alike Letters"),
                    caption: String(localized: "The pairs people mix up, side by side, with what separates them")
                )
            }
        }
    }

    // MARK: Stages and chapters

    /// One chapter as one card: its title, its lesson count and what it covers, then a numbered row
    /// per lesson. The first chapter of a stage carries the stage above it.
    private func chapterSection(_ chapter: TajweedLessonChapter, numbers: [String: Int],
                                stage: (stage: TajweedCourseStage, number: Int)?) -> some View {
        Section(header: stageHeader(stage)) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(chapter.title.localizedDisplay)
                        .font(.headline.weight(.heavy))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Text(chapter.lessons.count == 1 ? String(localized: "1 lesson") : String(localized: "\(chapter.lessons.count) lessons"))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                if !chapter.subtitle.isEmpty {
                    Text(chapter.subtitle.localizedDisplay)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)

            ForEach(chapter.lessons) { lesson in
                lessonLink(lesson, number: numbers[lesson.id])
            }
        }
    }

    /// A lesson's row and its page: the chapter cards and the search results share it, so a result
    /// opens the lesson the way its chapter does.
    private func lessonLink(_ lesson: TajweedLesson, number: Int?) -> some View {
        NavigationLink(destination: LazyDestination { TajweedLessonDetailView(lesson: lesson) }) {
            lessonRow(lesson, number: number)
        }
    }

    /// The spinner that stands in for the course until the pack is parsed: a row among the index's
    /// sections, or the whole page for a search typed before the pack landed.
    private func loadingSection(_ size: EmptyStateView.Size) -> some View {
        Section {
            LoadingStateView(message: nil, symbol: "graduationcap", size: size)
        }
    }

    @ViewBuilder
    private func stageHeader(_ stage: (stage: TajweedCourseStage, number: Int)?) -> some View {
        if let stage {
            VStack(alignment: .leading, spacing: 3) {
                // The stage's number as its symbol, as every header on a resource carries one.
                Label {
                    Text("STAGE \(stage.number)")
                } icon: {
                    Image(systemName: "\(stage.number).circle")
                        .accessibilityHidden(true)
                }
                .font(.caption2.weight(.heavy))
                .tracking(AppLanguage.letterSpacing(0.7))
                .foregroundColor(Color(.secondaryLabel))
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(stage.stage.titleEn.localizedDisplay)
                        .font(.title3.weight(.heavy))
                        .foregroundColor(.primary)
                    Spacer(minLength: 8)
                    Text(stage.stage.titleAr)
                        .font(Font.arabic(appearance.quranDisplayFace, size: 18))
                        .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                        .foregroundColor(accent)
                }
                if !stage.stage.blurb.isEmpty {
                    Text(stage.stage.blurb.localizedDisplay)
                        .font(.footnote)
                        .foregroundColor(Color(.secondaryLabel))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .textCase(nil)
            .padding(.top, 14)
            .padding(.bottom, 4)
        }
    }

    /// One lesson: its number in the course (a check once it is done), its title, and its Arabic name.
    private func lessonRow(_ lesson: TajweedLesson, number: Int?) -> some View {
        let done = progress.isDone(lesson.id)
        return HStack(spacing: 12) {
            Group {
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.subheadline)
                        .foregroundColor(lesson.accent(fallback: accent))
                } else {
                    Text(number.map { String($0).localizedDigits } ?? "")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 26)

            LessonTitleLine(title: lesson.titleEn.localizedDisplay, arabic: lesson.titleAr, tint: .secondary)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? String(localized: "Done") : "")
    }

    // MARK: Understanding

    #if HAS_QURAN
    /// After the chapters: what to learn beside the rules (Abu, 2026-11-16). Quran Words, the most
    /// common words of the Quran, and the rules counted the same way, both guarded against a
    /// corridor (each links to the other).
    @ViewBuilder
    private var understandRows: some View {
        Group {
            OpenScreenLink(screen: .quranWords) {
                QuranWordsView()
            } label: {
                TajweedLinkLabel(systemImage: "character.book.closed.fill", title: String(localized: "Quran Words"),
                                 caption: String(localized: "The 500 most common words make up four in five of the words you recite"))
            }

            OpenScreenLink(screen: .tajweedRuleFrequency) {
                TajweedRuleFrequencyView()
            } label: {
                TajweedLinkLabel(systemImage: "chart.bar.fill", title: String(localized: "How Often Each Rule Comes"),
                                 caption: String(localized: "Five rules are most of the colors on every page"))
            }
        }
    }
    #endif

    // MARK: Learn more

    private var learnMoreRows: some View {
        ForEach([TajweedLessonDoor.tajweedArticle, .quranArticle, .ahrufArticle, .qiraatArticle]) { door in
            TajweedDoorRow(door: door, showLegend: $showTajweedLegend)
        }
    }
}
#endif

#if os(watchOS)
/// The course on the watch: a row a chapter, its lessons opening under it.
struct TajweedCourseView: View {
    @ObservedObject private var progress = TajweedLessonProgress.shared
    @State private var openChapters = WatchOpenGroups()
    @State private var course: TajweedLessonsStore.Course? = TajweedLessonsStore.shared.courseIfLoaded

    var body: some View {
        List {
            if let course {
                // A group per chapter, in the course's order: under the stage's name, every row had to
                // say its chapter again.
                let chapters = course.stages.flatMap { stage in course.chapters.filter { $0.stage == stage.id } }
                // Opens on the chapter the reader has reached.
                let first = (chapters.first { chapter in chapter.lessons.contains { !progress.isDone($0.id) } } ?? chapters.first)?.id
                ForEach(chapters) { chapter in
                    WatchIndexGroup(title: chapter.title.localizedDisplay, count: chapter.lessons.count,
                                    doneCount: chapter.lessons.filter { progress.isDone($0.id) }.count,
                                    isOpen: openChapters.contains(chapter.id, first: first)) {
                        openChapters.toggle(chapter.id, first: first)
                    } rows: {
                        ForEach(Array(chapter.lessons.enumerated()), id: \.element.id) { index, lesson in
                            NavigationLink(destination: LazyDestination { TajweedLessonWatchView(lesson: lesson) }) {
                                WatchIndexRow(lesson.titleEn.localizedDisplay) {
                                    WatchLessonMark(number: index + 1, done: progress.isDone(lesson.id))
                                }
                            }
                        }
                    }
                }
            } else if TajweedLessonsStore.isBundled {
                LoadingStateView(message: nil, symbol: "graduationcap", size: .page)
            } else {
                EmptyStateView("The tajweed course is not available on this watch.", symbol: "graduationcap", size: .page)
            }
        }
        .applyConditionalListStyle()
        .navigationTitle("Tajweed Course")
        .task {
            guard course == nil, TajweedLessonsStore.isBundled else { return }
            course = await Task.detached(priority: .userInitiated) { TajweedLessonsStore.shared.course() }.value
        }
    }
}

/// One lesson on the watch, in the order of the phone's: what it teaches, the rule, its letters, the
/// explanation, words to read and mistakes. The examples, drills, questions and diagrams stay on the
/// phone: their text is left out of the watch app in every language (`WATCH_HIDDEN_COURSE_FIELDS`,
/// Scripts/trim_strings.py). The next lesson opens in place, so Back goes to the course.
struct TajweedLessonWatchView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var progress = TajweedLessonProgress.shared

    @State private var lesson: TajweedLesson

    init(lesson: TajweedLesson) {
        _lesson = State(initialValue: lesson)
    }

    private static let topID = "lesson-top"

    /// The rule's own colour where the reader paints it in one.
    private var accent: Color { lesson.accent(fallback: appearance.accent) }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    ArticleLead(lesson.summary.isEmpty ? lesson.titleEn.localizedDisplay : lesson.summary.localizedDisplay,
                                eyebrow: lesson.titleAr.isEmpty ? String(localized: "IN SHORT") : lesson.titleAr)
                        .id(Self.topID)
                }

                definitionSection
                ruleSection
                letterSections
                explanationSection
                wordSections
                mistakesSection

                let next = TajweedLessonsStore.shared.neighbors(of: lesson.id).next
                WatchLessonFoot(done: progress.isDone(lesson.id), toggle: { progress.toggle(lesson.id) },
                                next: next?.titleEn.localizedDisplay) {
                    guard let next else { return }
                    lesson = next
                    DispatchQueue.main.async { proxy.scrollTo(Self.topID, anchor: .top) }
                }
            }
            .applyConditionalListStyle()
        }
        .navigationTitle(lesson.titleEn.localizedDisplay)
    }

    @ViewBuilder
    private var definitionSection: some View {
        if let definition = lesson.definition {
            Section(header: WatchLessonHeader(title: String(localized: "The Word Itself"), systemImage: "character.book.closed")) {
                VStack(alignment: .leading, spacing: 4) {
                    WatchLessonArabic(text: coloured(definition.termAr), size: 22)
                    if !definition.literal.isEmpty {
                        QuotedArabicText(String(localized: "Literally: \(definition.literal.localizedDisplay)"), .caption2)
                            .foregroundStyle(.secondary)
                    }
                    if !definition.technical.isEmpty {
                        QuotedArabicText(definition.technical.localizedDisplay, .caption2)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
            }
        }
    }

    @ViewBuilder
    private var ruleSection: some View {
        if let card = lesson.ruleCard {
            let lines: [(String, String)] = [
                (String(localized: "When"), card.trigger), (String(localized: "Do"), card.action), (String(localized: "Hold"), card.hold),
            ].filter { !$0.1.isEmpty }
            if !lines.isEmpty {
                Section(header: WatchLessonHeader(title: String(localized: "The Rule"), systemImage: "checklist")) {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(lines, id: \.0) { line in
                            VStack(alignment: .leading, spacing: 0) {
                                Text(line.0)
                                    .font(.footnote.weight(.bold))
                                    .foregroundColor(accent)
                                QuotedArabicText(line.1.localizedDisplay, .caption2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private var letterSections: some View {
        ForEach(lesson.letterSets) { set in
            Section(header: WatchLessonHeader(title: set.label.localizedDisplay, systemImage: HeaderSymbol.arabicLetters)) {
                VStack(alignment: .leading, spacing: 3) {
                    WatchLessonArabic(text: coloured(set.letters.joined(separator: "  ")), size: 22)
                    if !set.note.isEmpty {
                        QuotedArabicText(set.note.localizedDisplay, .footnote)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    /// The explanation and what is worth keeping from it, one card each.
    @ViewBuilder
    private var explanationSection: some View {
        if !lesson.body.isEmpty {
            Section(header: WatchLessonHeader(title: String(localized: "Explanation"), systemImage: "text.alignleft")) {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(Array(lesson.body.enumerated()), id: \.offset) { _, paragraph in
                        QuotedArabicText(paragraph.localizedDisplay, .caption2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }
        }

        if !lesson.keyPoints.isEmpty {
            Section(header: WatchLessonHeader(title: String(localized: "Worth Remembering"), systemImage: "checkmark.circle")) {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(lesson.keyPoints.enumerated()), id: \.offset) { _, point in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Circle()
                                .fill(accent)
                                .frame(width: 4, height: 4)
                                .padding(.bottom, 3)
                                .accessibilityHidden(true)
                            QuotedArabicText(point.localizedDisplay, .caption2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var wordSections: some View {
        ForEach(lesson.words) { group in
            Section(header: WatchLessonHeader(title: group.label.localizedDisplay, systemImage: "speaker.wave.2")) {
                ForEach(group.items) { word in
                    let arabic = word.arabic(in: quranData)
                    Button {
                        Settings.shared.hapticFeedback()
                        ArabicSpeech.shared.speak(arabic)
                    } label: {
                        BesideOrBelow(spacing: 6, lineSpacing: 0) {
                            Text(word.translit)
                                .font(.footnote)
                                .foregroundColor(.secondary)
                                .leftToRightContent()
                        } value: {
                            Text(arabic)
                                .font(Font.arabic(appearance.quranDisplayFace, size: 19, relativeTo: .caption))
                                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                                .foregroundColor(.primary)
                        }
                    }
                    .accessibilityHint("Says it aloud")
                }
            }
        }
    }

    @ViewBuilder
    private var mistakesSection: some View {
        if !lesson.mistakes.isEmpty {
            Section(header: WatchLessonHeader(title: String(localized: "Common Mistakes"), systemImage: "exclamationmark.circle")) {
                ForEach(lesson.mistakes) { mistake in
                    VStack(alignment: .leading, spacing: 3) {
                        mark("xmark.circle.fill", mistake.wrong, .red)
                        mark("checkmark.circle.fill", mistake.right, .green)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func mark(_ systemImage: String, _ text: String, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(color)
                .accessibilityHidden(true)
            QuotedArabicText(text.localizedDisplay, .caption2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func coloured(_ text: String) -> AttributedString {
        var out = AttributedString(text)
        out.foregroundColor = accent
        return out
    }
}
#endif
