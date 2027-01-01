#if os(iOS)
import SwiftUI

// The Grammar Test's screens: the ladder of chapters, one chapter's page, and the session that asks the
// questions, in the Tajweed Test's shape (TajweedTestViews.swift). The model is in GrammarTest.swift; the
// pieces shared with the other tests are in StudyKit.swift.

// MARK: - The ladder

struct GrammarTestView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var progress = GrammarTestProgress.shared

    @State private var session: GrammarTestSessionView.Mode?
    @State private var confirmReset = false

    #if DEBUG
    @State private var debugTierOpen = false
    @State private var debugRouteFired = false
    #endif

    private var started: Bool { !progress.records.isEmpty || progress.placement != nil || !progress.missed.isEmpty }

    var body: some View {
        let toReview = progress.reviewable.count
        List {
            Group {
                introSection(toReview: toReview)
                chaptersSection
                reviewSection(toReview: toReview)
                moreSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "grammarPractice")
        .navigationTitle("Grammar Test")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { progress.forgetUnreachable() }
        .pushDestination(isPresented: Binding(get: { session != nil }, set: { if !$0 { session = nil } })) {
            if let session { GrammarTestSessionView(mode: session) }
        }
        #if DEBUG
        // "-grammarTestSeed n": the first n chapters passed. "-grammarTestTier n": that chapter's page.
        // "-grammarTestPlacement" and "-grammarTestReview": those rounds.
        .debugPushDestination(isPresented: $debugTierOpen) {
            if let tier = GrammarTestDebug.argument("-grammarTestTier").flatMap(GrammarTestTier.tier(id:)) {
                GrammarTestTierView(tier: tier)
            }
        }
        .onAppear {
            guard !debugRouteFired else { return }
            debugRouteFired = true
            if let seed = GrammarTestDebug.argument("-grammarTestSeed").flatMap(Int.init) { progress.debugSeed(passed: seed) }
            let arguments = ProcessInfo.processInfo.arguments
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                if arguments.contains("-grammarTestTier") {
                    debugTierOpen = true
                } else if arguments.contains("-grammarTestPlacement") {
                    session = .placement
                } else if arguments.contains("-grammarTestReview") {
                    session = .review
                }
            }
        }
        #endif
    }

    // MARK: Sections

    /// The ladder's `ResourceHero`: the figures, the progress and the two ways in as its footer.
    private func introSection(toReview: Int) -> some View {
        let total = GrammarTestTier.all.count
        let passed = progress.passedCount
        let next = progress.nextTier
        return ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "GRAMMAR TEST"),
            systemImage: "checkmark.seal.fill",
            headline: String(localized: "Eight chapters, tested the way they were taught"),
            message: String(localized: "One test for each chapter of the course, built from its lessons: their own questions, the job each word of an ayah does, the words they teach, and the Arabic terms. Eight right out of ten passes a chapter."),
            stats: started ? [
                ResourceHeroStat("\(passed)".localizedDigits, String(localized: "of \(total) passed")),
                ResourceHeroStat("\(progress.masteredCount)".localizedDigits, String(localized: "mastered")),
                ResourceHeroStat("\(toReview)".localizedDigits, String(localized: "to review")),
            ] : []
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if passed > 0 {
                    ProgressView(value: Double(passed), total: Double(total))
                        .tint(appearance.accent)
                }

                CardButtonRow {
                    if let next {
                        StudyHeroButton(title: passed == 0 && progress.placement == nil ? String(localized: "Start: \(next.title)") : String(localized: "Continue: \(next.title)"),
                                        systemImage: "play.fill", filled: true) {
                            session = .test(next)
                        }
                    }

                    StudyHeroButton(title: String(localized: "Find My Level"), systemImage: "scope", filled: next == nil) {
                        session = .placement
                    }
                }
            }
        }.folding(.message))
    }

    private var chaptersSection: some View {
        let tiers = GrammarTestTier.all, next = progress.nextTier
        return Section {
            ForEach(tiers) { tier in
                NavigationLink(destination: LazyDestination { GrammarTestTierView(tier: tier) }) {
                    StudyTierRow(number: tier.number, specimen: tier.specimen, title: tier.title,
                                 summary: tier.topics.count == 1 ? String(localized: "1 lesson") : String(localized: "\(tier.topics.count) lessons"),
                                 record: progress.record(for: tier), isNext: next == tier,
                                 path: .of(tier, in: tiers) { progress.record(for: $0).passed })
                }
                .studyPathRow()
            }
        } header: {
            StudySectionHeader(String(localized: "CHAPTERS"), systemImage: "graduationcap")
        }
    }

    private func reviewSection(toReview: Int) -> some View {
        Section {
            StudyActionRow(title: String(localized: "Final Review"), systemImage: "shuffle",
                           caption: progress.passedCount > 0 ? String(localized: "Twenty questions from the chapters you have passed") : String(localized: "Twenty questions from every chapter")) {
                session = .review
            }

            if toReview > 0 {
                StudyActionRow(title: String(localized: "Practice Missed Questions"), systemImage: "arrow.uturn.backward.circle",
                               caption: String(localized: "The questions you missed in scored tests, until you get them right"),
                               detail: "\(toReview)".localizedDigits) {
                    session = .missed(nil)
                }
            }
        } header: {
            StudySectionHeader(String(localized: "REVIEW"), systemImage: "arrow.triangle.2.circlepath")
        } footer: {
            if toReview > 0 {
                Text("A question leaves the review list once you answer it right in a review or a scored test.")
            }
        }
    }

    @ViewBuilder
    private var moreSection: some View {
        if started {
            Section {
                StudyActionRow(title: String(localized: "Reset Progress"), systemImage: "arrow.counterclockwise",
                               caption: String(localized: "Start the ladder again from nothing"), tint: .red, trailingSymbol: nil) {
                    confirmReset = true
                }
                .holdToConfirm(String(localized: "Reset your Grammar Test progress?"), isPresented: $confirmReset,
                               action: String(localized: "Reset Progress"),
                               message: String(localized: "Every chapter goes back to not passed, and the questions kept for review are forgotten. The lessons you marked done stay done. This cannot be undone.")) {
                    withAnimation(.easeInOut) { progress.reset() }
                }
            } header: {
                StudySectionHeader(String(localized: "MORE"), systemImage: "ellipsis.circle")
            }
        }
    }
}

#if DEBUG
enum GrammarTestDebug {
    static func argument(_ name: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }
}
#endif

// MARK: - One chapter

struct GrammarTestTierView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var progress = GrammarTestProgress.shared
    @ObservedObject private var lessonProgress = GrammarLessonProgress.shared

    let tier: GrammarTestTier

    @State private var session: GrammarTestSessionView.Mode?
    #if DEBUG
    @State private var debugStartFired = false
    #endif

    var body: some View {
        let record = progress.record(for: tier)
        List {
            Group {
                heroSection(record)
                lessonsSection
                testSection(record)
                practiceSection(record)
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "grammarPractice")
        .navigationTitle(tier.title)
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(isPresented: Binding(get: { session != nil }, set: { if !$0 { session = nil } })) {
            if let session { GrammarTestSessionView(mode: session) }
        }
        #if DEBUG
        // "-grammarTestStart test|recall|job|spot|word|term": open the session straight away.
        .onAppear {
            guard !debugStartFired, session == nil, let value = GrammarTestDebug.argument("-grammarTestStart") else { return }
            debugStartFired = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                session = GrammarTestSkill(rawValue: value).map { .practice(tier, $0) } ?? .test(tier)
            }
        }
        #endif
    }

    private func heroSection(_ record: StudyRecord) -> some View {
        Section {
            ResourceHero(
                eyebrow: String(localized: "Chapter \(tier.number) of \(GrammarTestTier.all.count)").localizedUppercase,
                systemImage: "checkmark.seal.fill",
                headline: tier.title,
                message: tier.topics.count == 1 ? String(localized: "1 lesson") : String(localized: "\(tier.topics.count) lessons")
            ) {
                if record.attempts > 0 {
                    StudyIconText(record.mastered ? String(localized: "Mastered: every answer right, no hints")
                          : record.passed ? String(localized: "Passed \u{00B7} best \(record.best)%")
                          : String(localized: "Best so far \(record.best)% \u{00B7} \(GrammarTestProgress.passMark)% passes"),
                          systemImage: record.mastered ? "checkmark.seal.fill" : record.passed ? "checkmark.circle.fill" : "chart.bar")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(record.passed ? appearance.accent : .secondary)
                }
            }
            .articleCardRow()
        }
    }

    /// The lessons the test draws on, each a door into the course.
    private var lessonsSection: some View {
        Section {
            ForEach(tier.topics) { topic in
                NavigationLink(destination: LazyDestination { topic.pagedDestination }) {
                    HStack(spacing: 12) {
                        let done = lessonProgress.isDone(topic.rawValue)
                        Image(systemName: done ? "checkmark.circle.fill" : "book")
                            .font(done ? .subheadline : .caption.weight(.bold))
                            .foregroundColor(done ? appearance.accent : .secondary)
                            .frame(width: 26)

                        LessonTitleLine(title: topic.title, arabic: topic.arabic, tint: .secondary)
                    }
                    .padding(.vertical, 3)
                }
            }
        } header: {
            StudySectionHeader(String(localized: "WHAT THIS CHAPTER TESTS"), systemImage: "text.book.closed")
        } footer: {
            Text("Every question comes from one of these lessons. A miss offers the lesson it came from.")
        }
    }

    private func testSection(_ record: StudyRecord) -> some View {
        Section {
            StudyResultButton(title: record.attempts == 0 ? String(localized: "Start the Test") : String(localized: "Take the Test Again"),
                              systemImage: "play.fill", prominent: true) {
                session = .test(tier)
            }
        } header: {
            StudySectionHeader(String(localized: "THE TEST"), systemImage: "checkmark.seal")
        } footer: {
            Text("Ten questions, the skills below mixed together. \(GrammarTestProgress.passMark)% passes. A hint never costs you the answer, but a chapter is only mastered with every answer right and no hints.")
        }
    }

    private func practiceSection(_ record: StudyRecord) -> some View {
        Section {
            ForEach(GrammarTestFactory().skills(for: tier)) { skill in
                StudyActionRow(title: skill.title, systemImage: skill.systemImage, caption: skill.caption,
                               detail: record.skillBest[skill.rawValue].map { "\($0)%" }) {
                    session = .practice(tier, skill)
                }
            }
        } header: {
            StudySectionHeader(String(localized: "PRACTICE ONE SKILL"), systemImage: "figure.walk")
        } footer: {
            Text("Practice rounds are not scored against the chapter. The figure beside a skill is your best practice round of it.")
        }
    }
}

// MARK: - The session

struct GrammarTestSessionView: View {
    enum Mode: Equatable {
        case test(GrammarTestTier)
        case practice(GrammarTestTier, GrammarTestSkill)
        /// One skill over every chapter (Grammar Practice's drills).
        case drill(GrammarTestSkill)
        case placement
        case review
        /// The questions missed before: these ones, or the whole review list when nil.
        case missed([StudyMissedItem]?)
    }

    @Environment(\.appearance) private var appearance
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var progress = GrammarTestProgress.shared

    @State private var mode: Mode
    @State private var questions: [GrammarTestQuestion] = []
    @State private var index = 0
    @State private var chosen: Int?
    @State private var hintShown = false
    @State private var right = 0
    /// Each answer as it was given, right or not, for the dots of the results page.
    @State private var marks: [Bool] = []
    @State private var hints = 0
    @State private var streak = 0
    @State private var missed: [GrammarTestQuestion] = []
    @State private var answeredRight: [GrammarTestQuestion] = []
    @State private var finished = false
    @State private var placementResult: GrammarTestTier?
    @State private var placementCleared = false

    init(mode: Mode) {
        _mode = State(initialValue: mode)
    }

    private var accent: Color { appearance.accent }
    private var isPlacement: Bool { mode == .placement }

    private var title: String {
        switch mode {
        case .test(let tier): return tier.title
        case .practice(_, let skill), .drill(let skill): return skill.title
        case .placement: return String(localized: "Find My Level")
        case .review: return String(localized: "Final Review")
        case .missed: return String(localized: "Practice Missed Questions")
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Group {
                    if finished {
                        resultsSections
                    } else if questions.indices.contains(index) {
                        questionSections(questions[index])
                    } else {
                        Section {
                            LoadingRows(symbol: "checkmark.seal")
                        }
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .onChange(of: scrollCue) { cue in
                let answered = cue.hasSuffix("answered")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    withAnimation(.easeInOut) { proxy.scrollTo(answered ? Self.nextID : Self.promptID, anchor: answered ? .bottom : .top) }
                }
            }
        }
        .islamPageBar(resource: "grammarPractice")
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        // The questions teach the marks, so the marks stay on whatever the reader has chosen elsewhere.
        .keepsTashkeel()
        .onAppear { if questions.isEmpty, !finished { start() } }
        #if DEBUG
        .onChange(of: questions.count) { _ in seedResult() }
        #endif
    }

    private static let promptID = "grammarPrompt"
    private static let nextID = "grammarNext"

    private var scrollCue: String {
        "\(index)-\(finished ? "finished" : chosen != nil ? "answered" : "asking")"
    }

    // MARK: Asking

    private func arabicFont(_ question: GrammarTestQuestion, size: CGFloat) -> Font {
        question.isQuran ? Font.arabic(Settings.hafsUthmaniFontName, size: size, relativeTo: .title)
            : appearance.islamArabicFont(base: size, relativeTo: .title)
    }

    private func customFace(_ question: GrammarTestQuestion) -> Bool {
        question.isQuran || appearance.islamUsesCustomArabicFace
    }

    @ViewBuilder
    private func questionSections(_ question: GrammarTestQuestion) -> some View {
        let answered = chosen != nil
        // The words of these two are the question itself; the others ask the same line every time.
        let asksInWords = question.skill == .recall || question.skill == .spot

        Section {
            VStack(spacing: 10) {
                if !question.prompt.isEmpty { prompt(question) }

                QuotedArabicText(question.ask, .subheadline, weight: asksInWords ? .semibold : .regular)
                    .foregroundColor(asksInWords ? .primary : .secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if hintShown, let hint = question.hint {
                    Text(marked: hint)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
                } else if !answered, !isPlacement, question.hint != nil {
                    StudyHintChip(title: question.skill.hintTitle, systemImage: "lightbulb") {
                        hintShown = true
                        hints += 1
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .id(Self.promptID)
        } header: {
            StudyQuestionHeader(
                title: isPlacement ? String(localized: "Chapter \(question.tier.number) \u{00B7} \(question.tier.title)").localizedUppercase
                    : String(localized: "QUESTION \(index + 1) OF \(questions.count)"),
                streak: isPlacement ? 0 : streak)
        }

        Section {
            if question.skill == .spot {
                StudyWordTapLine(words: question.words, rightWords: question.rightWords, picked: chosen,
                                 fontName: question.isQuran ? Settings.hafsUthmaniFontName : appearance.quranDisplayFace, size: 26) { picked in
                    choose(picked, in: question)
                }
                .padding(.vertical, 6)
            } else {
                choiceArea(question)
            }

            if answered {
                feedback(question)

                StudyAdvanceButton(title: isLast ? String(localized: "See Results") : String(localized: "Next")) {
                    advance()
                }
                .id(Self.nextID)
            }
        }
    }

    private var isLast: Bool { !isPlacement && index + 1 == questions.count }

    /// The Arabic asked about, in the blocks the lesson's cards use: the coloured part wears the accent.
    private func prompt(_ question: GrammarTestQuestion) -> some View {
        let font = arabicFont(question, size: question.promptText.count > 24 ? 28 : 38)
        return WrappingHStack(spacing: 6, lineSpacing: 8, alignment: .center) {
            ForEach(Array(question.prompt.enumerated()), id: \.offset) { _, part in
                GrammarPartBlock(part: part, hasJobs: false, font: font, customFace: customFace(question), accent: accent)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(question.promptText)
        .accessibilityValue(question.prompt.first(where: \.focus)?.text ?? "")
    }

    private func choiceArea(_ question: GrammarTestQuestion) -> some View {
        let long = question.choices.contains { $0.text.count > ($0.isArabic ? 12 : 15) }
        return SummaryTileGrid(columns: long ? 1 : 2) {
            ForEach(question.choices) { choice in
                let state = StudyChoiceState(answered: chosen != nil, isAnswer: choice.id == question.answer, picked: chosen == choice.id)
                StudyChoiceButton(state: state, long: long) {
                    choose(choice.id, in: question)
                } label: {
                    if choice.isArabic {
                        VStack(spacing: 2) {
                            Text(choice.text)
                                .font(arabicFont(question, size: long ? 24 : 30))
                                .arabicFontDesign(custom: customFace(question))
                                .foregroundColor(.primary)
                            if let note = choice.note {
                                Text(note)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        // Two lines fill the tile, which is only as tall as it must be.
                        .padding(.vertical, choice.note == nil ? 0 : 8)
                    } else {
                        QuotedArabicText(choice.text, long ? .subheadline : .title3, weight: .semibold)
                            .foregroundColor(.primary)
                    }
                }
                .accessibilityLabel(choice.note.map { "\(choice.text), \($0)" } ?? choice.text)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: Feedback

    private func wasRight(_ question: GrammarTestQuestion) -> Bool {
        guard let chosen else { return false }
        return question.skill == .spot ? question.rightWords.contains(chosen) : chosen == question.answer
    }

    private func feedback(_ question: GrammarTestQuestion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            StudyVerdictLine(wasRight: wasRight(question), hinted: hintShown)

            if question.skill == .spot, question.rightWords.count > 1 {
                Text("Every word marked green does this job.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            if !question.explain.isEmpty {
                QuotedArabicText(GrammarPaint.translation(question.explain, highlightAllah: appearance.highlightAllahIslam), .subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The lesson's own card: every part of the ayah with its job under it, and the ayah to play.
            if let example = question.example {
                GrammarQuranCard(example: example, accent: accent)
                    .padding(.horizontal, 12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
            }

            NavigationLink(destination: LazyDestination { question.topic.pagedDestination }) {
                HStack(spacing: 10) {
                    AccentIconChip(systemImage: "graduationcap.fill", tint: accent, size: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("From the lesson")
                            .font(.caption2.weight(.heavy))
                            .tracking(AppLanguage.letterSpacing(0.7))
                            .foregroundStyle(.secondary)
                        Text(question.topic.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                    }
                    Spacer(minLength: 8)
                }
            }
        }
        .padding(.vertical, 2)
    }

    #if DEBUG
    private func seedResult() {
        if isPlacement, let number = StudyResultSeed.placed {
            placementResult = GrammarTestTier.all.indices.contains(number - 1) ? GrammarTestTier.all[number - 1] : nil
            placementCleared = placementResult == nil
            finished = true
        } else if !isPlacement, let seed = StudyResultSeed.marks, !questions.isEmpty {
            marks = Array(seed.prefix(questions.count))
            right = marks.filter { $0 }.count
            missed = zip(questions, marks).filter { !$1 }.map { $0.0 }
            finished = true
        }
    }
    #endif

    // MARK: Running

    private func start() {
        index = 0
        right = 0
        marks = []
        hints = 0
        streak = 0
        missed = []
        answeredRight = []
        finished = false
        placementResult = nil
        placementCleared = false
        resetQuestionState()
        if case .placement = mode {
            ask { $0.placementPair(for: $0.tiers[0]) }
            return
        }
        let mode = mode
        let passed = GrammarTestTier.all.filter { progress.record(for: $0).passed }
        let bank = progress.reviewable
        ask { factory in
            switch mode {
            case .test(let tier): return factory.round(for: tier)
            case .practice(let tier, let skill): return factory.round(for: tier, only: skill)
            case .drill(let skill): return factory.drill(skill)
            case .review: return factory.review(of: passed.isEmpty ? GrammarTestTier.all : passed)
            case .missed(let items): return factory.review(ofMissed: (items ?? bank).map { (key: $0.id, tier: $0.tier) })
            case .placement: return []
            }
        }
    }

    /// Builds a round off the main thread (the first one reads all thirty-seven lessons) and shows it.
    private func ask(_ build: @escaping @Sendable (inout GrammarTestFactory) -> [GrammarTestQuestion]) {
        questions = []
        let mode = mode
        Task { @MainActor in
            let built = await Task.detached(priority: .userInitiated) { () -> [GrammarTestQuestion] in
                var factory = GrammarTestFactory()
                return build(&factory)
            }.value
            guard self.mode == mode else { return }
            index = 0
            questions = built
            if built.isEmpty { finish() }
        }
    }

    private func resetQuestionState() {
        chosen = nil
        hintShown = false
    }

    private func choose(_ id: Int, in question: GrammarTestQuestion) {
        guard chosen == nil else { return }
        chosen = id
        marks.append(wasRight(question))
        if wasRight(question) {
            right += 1
            streak += 1
            answeredRight.append(question)
        } else {
            streak = 0
            missed.append(question)
        }
    }

    private func advance() {
        if index + 1 < questions.count, !isPlacement || missed.isEmpty {
            resetQuestionState()
            index += 1
        } else if isPlacement {
            advancePlacement()
        } else {
            finish()
        }
    }

    /// Two questions a chapter: both right moves up the ladder, a miss stops it there.
    private func advancePlacement() {
        let tiers = GrammarTestTier.all
        guard questions.indices.contains(index), missed.isEmpty,
              let here = tiers.firstIndex(of: questions[index].tier) else {
            placementResult = questions.indices.contains(index) ? questions[index].tier : tiers.first
            finish()
            return
        }
        guard here + 1 < tiers.count else {
            placementCleared = true
            finish()
            return
        }
        let next = tiers[here + 1]
        resetQuestionState()
        ask { $0.placementPair(for: next) }
    }

    private func finish() {
        // A round that built no questions scored nothing.
        if !questions.isEmpty {
            switch mode {
            case .test(let tier):
                progress.finish(id: tier.id, right: right, of: questions.count, hints: hints,
                                missedIDs: missed.map(\.sourceKey), rightIDs: answeredRight.map(\.sourceKey))
            case .practice(let tier, let skill):
                progress.recordPractice(id: tier.id, skill: skill.rawValue, right: right, of: questions.count)
            case .drill(let skill):
                progress.recordPractice(id: GrammarTestProgress.drillID, skill: skill.rawValue, right: right, of: questions.count)
            case .placement:
                if let placementResult { progress.setPlacement(id: placementResult.id) }
                // Every tier read: the ladder starts at its last one. It kept an older, lower placement,
                // so "You read every tier" stood over a page that still offered the old tier (2026-12-26).
                else if placementCleared, let last = GrammarTestTier.all.last { progress.setPlacement(id: last.id) }
            case .review, .missed:
                progress.finishReview(missedIDs: missed.map { ($0.sourceKey, $0.tier.id) },
                                      rightIDs: answeredRight.map { ($0.sourceKey, $0.tier.id) })
            }
        }
        withAnimation(.easeInOut) { finished = true }
        // The review prompt hears how the round went (AppReview.swift); the placement is not scored.
        if isPlacement {
            AppReviewManager.shared.notePause()
        } else {
            AppReviewManager.shared.noteFinishedRun(correct: right, attempts: questions.count)
        }
    }

    // MARK: Results

    @ViewBuilder
    private var resultsSections: some View {
        if isPlacement {
            placementResults
        } else {
            scoreSection
        }

        if !missed.isEmpty {
            Section {
                ForEach(missed) { missedRow($0) }
            } header: {
                StudySectionHeader(String(localized: "LOOK AT THESE AGAIN"), systemImage: "eye")
            } footer: {
                if case .test = mode {
                    Text("These questions are kept under Practice Missed Questions on the ladder until you answer them right.")
                }
            }
        }
    }

    private func missedRow(_ question: GrammarTestQuestion) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            QuotedArabicText(question.ask, .subheadline, weight: .semibold)
                .fixedSize(horizontal: false, vertical: true)
            if !question.prompt.isEmpty {
                Text(question.promptText)
                    .font(arabicFont(question, size: 20))
                    .arabicFontDesign(custom: customFace(question))
                    .foregroundColor(accent)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .environment(\.layoutDirection, .leftToRight)
            }
            QuotedArabicText(question.answerText, .caption, weight: .semibold)
                .foregroundColor(.green)
                .fixedSize(horizontal: false, vertical: true)
            Text(question.topic.title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 2)
    }

    private var scoreSection: some View {
        let total = questions.count
        let percent = total == 0 ? 0 : Int((Double(right) / Double(total) * 100).rounded())
        let passed = percent >= GrammarTestProgress.passMark
        let tier: GrammarTestTier? = { if case .test(let tier) = mode { return tier } else { return nil } }()
        let outcome: StudyOutcome? = tier == nil || total == 0 ? nil : (right == total && hints == 0) ? .mastered : passed ? .passed : .failed
        let next = tier.flatMap { GrammarTestTier.tier(id: "\($0.number + 1)") }
        // A missed round with nothing missed goes again over the whole list, which may be empty now.
        let againIsEmpty: Bool = { if case .missed = mode { return missed.isEmpty && progress.reviewable.isEmpty } else { return false } }()

        return Section {
            StudyScoreCard(right: right, total: total, marks: marks, outcome: outcome,
                           message: StudyScoreCard.message(right: right, total: total, outcome: outcome, passMark: GrammarTestProgress.passMark),
                           hints: hints)
                .id(Self.promptID)

            if tier != nil, passed, let next {
                StudyResultButton(title: String(localized: "Next Chapter: \(next.title)"), systemImage: "arrow.forward.circle.fill", prominent: true) {
                    mode = .test(next)
                    start()
                }
            }

            if !missed.isEmpty {
                StudyResultButton(title: String(localized: "Practice What You Missed"), systemImage: "arrow.uturn.backward.circle", prominent: tier != nil && !passed) {
                    mode = .missed(missed.map { StudyMissedItem(id: $0.sourceKey, tier: $0.tier.id, count: 1, last: Date()) })
                    start()
                }
            }

            if !againIsEmpty {
                StudyResultButton(title: tier != nil && !passed ? String(localized: "Try Again") : String(localized: "Go Again"), systemImage: "arrow.clockwise",
                                  prominent: tier != nil && !passed && missed.isEmpty) {
                    if case .missed = mode, missed.isEmpty { mode = .missed(nil) }
                    start()
                }
            }

            StudyResultButton(title: String(localized: "Back"), systemImage: "chevron.backward") {
                dismiss()
            }
        } header: {
            StudySectionHeader(String(localized: "RESULTS"), systemImage: "chart.bar")
        }
    }

    private var placementResults: some View {
        Section {
            VStack(spacing: 8) {
                StudyStartLadder(names: GrammarTestTier.all.map(\.title), start: placementResult.flatMap { GrammarTestTier.all.firstIndex(of: $0) })
                    .padding(.bottom, 4)

                if let tier = placementResult {
                    Text("Start at Chapter \(tier.number)")
                        .font(.title2.weight(.bold))

                    Text(tier.title)
                        .font(.headline)
                        .foregroundColor(accent)

                    Text(tier.number == 1 ? String(localized: "Begin at the beginning. The first chapters go quickly.")
                         : String(localized: "You answered everything below it. This is the first chapter that caught you, so it is where the ladder now starts for you."))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("You know every chapter")
                        .font(.title2.weight(.bold))

                    Text("Nothing on the ladder caught you. Take any chapter's test to put a pass against it.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .listRowSeparator(.hidden)
            .id(Self.promptID)

            if let tier = placementResult {
                StudyResultButton(title: String(localized: "Take the Chapter \(tier.number) Test"), systemImage: "play.fill", prominent: true) {
                    mode = .test(tier)
                    start()
                }
            }

            StudyResultButton(title: String(localized: "Back"), systemImage: "chevron.backward") {
                dismiss()
            }
        } header: {
            StudySectionHeader(String(localized: "YOUR LEVEL"), systemImage: "scope")
        }
    }
}
#endif
