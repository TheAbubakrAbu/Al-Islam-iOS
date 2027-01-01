import SwiftUI

// Quran Words' screens: the five tiers, one tier's words, and the test that asks them. The model
// (the pack, the progress, the known marks, the quiz) is in QuranWords.swift; the pieces shared with
// the Reading Test and the Tajweed Test are in StudyKit.swift.

// MARK: - Formatting

enum QuranWordsFormat {
    /// "58.1%", in the reader's locale (its digits, its percent sign).
    static func percent(_ value: Double) -> String {
        (value / 100).formatted(.percent.precision(.fractionLength(1)))
    }

    /// The dictionary-word count to the nearest hundred ("about 4,800"): the exact figure depends on
    /// how a corpus draws the line between two words.
    static func roundedLemmas(_ count: Int) -> String {
        (Int((Double(count) / 100).rounded()) * 100).formatted()
    }
}

// MARK: - The tiers

struct QuranWordsView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var progress = QuranWordsProgress.shared
    @ObservedObject private var known = QuranWordsKnown.shared

    @State private var vocabulary: QuranVocabulary? = QuranVocabularyStore.shared.ifLoaded
    @State private var session: QuranWordsSessionView.Mode?
    /// A word tapped on the most-common chart: its card, as a row of a tier opens it.
    @State private var studied: QuranWord?
    @State private var confirmReset = false
    #if HAS_QURAN
    /// How many roots and words the two doors hold.
    @State private var lexiconCounts: [LexiconQuery.Side: Int] = [:]
    #endif

    #if DEBUG
    @State private var debugTier: QuranWordsTier?
    @State private var debugRouteFired = false
    private static func debugArgument(_ name: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }
    #endif

    private var accent: Color { appearance.accent }

    var body: some View {
        List {
            Group {
                if let vocabulary {
                    heroSection(vocabulary)
                    startSection(vocabulary)
                    #if HAS_QURAN
                    InPicturesSection(warm: { await QuranWordsPicturesView.warm() }) {
                        NavigationLink(destination: LazyDestination { QuranWordsPicturesView(vocabulary: vocabulary) }) {
                            PictureDoorLabel(title: String(localized: "Words in Pictures"),
                                             caption: String(localized: "The word sky, what you can read, and roots grown into trees")) {
                                WordSkyPlate()
                            }
                        }
                    }
                    #endif
                    tiersSection(vocabulary)
                    #if HAS_QURAN
                    lexiconSection
                    tajweedSection
                    #endif
                    reviewSection(vocabulary)
                    numbersSection(vocabulary)
                    moreSection
                } else {
                    Section {
                        LoadingRows(symbol: "character.book.closed")
                    }
                }
            }
            .themedListRowBackground()
        }
        .pageFindBar(String(localized: "Search words")) { query in
            wordResults(query)
        }
        .islamPageBar(resource: "quranWords")
        .navigationTitle("Quran Words")
        .navigationBarTitleDisplayMode(.inline)
        .openScreen(.quranWords)
        .sheet(item: $studied) { word in
            QuranWordStudySheet(word: word)
        }
        .task {
            guard let loaded = await QuranVocabularyStore.shared.loaded() else { return }
            if vocabulary == nil { vocabulary = loaded }
            if !progress.missed.isEmpty { progress.forgetUnlisted(in: loaded) }
            #if DEBUG
            fireDebugRoute(loaded)
            #endif
        }
        .pushDestination(isPresented: Binding(get: { session != nil }, set: { if !$0 { session = nil } })) {
            if let session, let vocabulary { QuranWordsSessionView(mode: session, vocabulary: vocabulary) }
        }
        #if DEBUG
        .debugPushDestination(isPresented: Binding(get: { debugTier != nil }, set: { if !$0 { debugTier = nil } })) {
            if let debugTier, let vocabulary { QuranWordsTierView(tier: debugTier, vocabulary: vocabulary) }
        }
        #endif
    }

    #if DEBUG
    /// `-quranWordsKnown <n>` marks the first n words known, `-quranWordsSeed <n>` passes the first n
    /// tiers, `-quranWordsTier <n>` pushes a tier, `-quranWordsTest <n>` starts its test: screenshots
    /// of a list in use, headlessly. Nothing is written for the seed; the known marks are real.
    private func fireDebugRoute(_ vocabulary: QuranVocabulary) {
        guard !debugRouteFired else { return }
        debugRouteFired = true
        if let count = Self.debugArgument("-quranWordsKnown").flatMap(Int.init) {
            known.mark(Array(vocabulary.words.prefix(count)))
        }
        if let seed = Self.debugArgument("-quranWordsSeed").flatMap(Int.init) {
            progress.debugSeed(passed: seed, in: vocabulary.tiers.map(\.id))
        }
        let tierNumber = { (name: String) in Self.debugArgument(name).flatMap(Int.init).flatMap { n in vocabulary.tiers.first { $0.number == n } } }
        if let tier = tierNumber("-quranWordsTier") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { debugTier = tier }
        } else if let tier = tierNumber("-quranWordsTest") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { session = .test(tier) }
        }
    }
    #endif

    // MARK: Search

    /// The words of the list by their Arabic, their meaning or their root. A tap opens the word's card, as in
    /// its tier.
    @ViewBuilder
    private func wordResults(_ query: String) -> some View {
        let found = Self.words(matching: query, in: vocabulary)
        if found.isEmpty {
            Section {
                EmptyStateView("No words match \"\(query)\".", symbol: "magnifyingglass", size: .page)
                #if HAS_QURAN
                everyWordDoor(query)
                #endif
            }
        } else {
            Section(header: SectionPillHeader(title: String(localized: "THE WORDS"), count: found.count, icon: "character.book.closed")) {
                ForEach(found) { word in
                    QuranWordRow(word: word, isKnown: known.contains(word)) {
                        studied = word
                    } toggleKnown: {
                        withAnimation(.easeInOut(duration: 0.2)) { known.toggle(word) }
                    }
                }
                #if HAS_QURAN
                everyWordDoor(query)
                #endif
            }
        }
    }

    #if HAS_QURAN
    /// This page's search stays in its 500 words: the same search over every word of the Quran.
    private func everyWordDoor(_ query: String) -> some View {
        NavigationLink(destination: LazyDestination { QuranLexiconView(side: .words, text: query) }) {
            TajweedLinkLabel(systemImage: LexiconQuery.Side.words.systemImage, title: String(localized: "Search All Words"),
                             caption: String(localized: "Every word of the Quran, not only these 500"))
        }
    }
    #endif

    private static func words(matching query: String, in vocabulary: QuranVocabulary?) -> [QuranWord] {
        let terms = IslamArticles.fold(query).split(separator: " ").map(String.init)
        guard let vocabulary, !terms.isEmpty else { return [] }
        let matched = vocabulary.words.filter { word in
            let root = word.root.replacingOccurrences(of: "ء", with: "ا")
            let key = IslamArticles.fold([word.meaning, root, root.replacingOccurrences(of: " ", with: "")].joined(separator: " "))
                + "\n" + IslamArticles.foldedArabicLanes(word.arabic)
            return terms.allSatisfy { key.contains($0) }
        }
        return SearchRank.sorted(matched, by: query) { [$0.meaning, $0.arabic] }
    }

    // MARK: Sections

    private func heroSection(_ vocabulary: QuranVocabulary) -> some View {
        let totals = vocabulary.totals
        let knownCount = known.knownCount(in: vocabulary.words)
        let share = vocabulary.share(of: known.known)
        let hundred = vocabulary.milestones.first { $0.words == 100 }?.percent ?? vocabulary.share(of: vocabulary.words.prefix(100).map(\.key))
        let all = vocabulary.share(of: vocabulary.words.map(\.key))
        let passed = progress.passedCount(in: vocabulary.tiers)
        let lemmas = QuranWordsFormat.roundedLemmas(totals.lemmas)
        return ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "QURAN WORDS"),
            systemImage: "character.book.closed.fill",
            headline: String(localized: "You do not need all \(lemmas) words"),
            message: String(localized: "The Quran's \(totals.words.formatted()) words come from about \(lemmas) dictionary words, and a few hundred of them carry most of it. The 100 most common make up \(QuranWordsFormat.percent(hundred)) of everything you recite; the \(vocabulary.words.count) here make up \(QuranWordsFormat.percent(all)). Learn them a hundred at a time."),
            stats: knownCount > 0 || passed > 0 ? [
                ResourceHeroStat("\(knownCount.formatted())", String(localized: "words known")),
                ResourceHeroStat(QuranWordsFormat.percent(share), String(localized: "of the Quran's words")),
                ResourceHeroStat("\(passed.formatted())", String(localized: "of \(vocabulary.tiers.count) tiers passed")),
            ] : []
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if knownCount > 0 {
                    // The bar runs to the whole Quran: what the known words cover of every word in it.
                    ProgressView(value: min(share, 100), total: 100)
                        .tint(accent)
                        .accessibilityLabel(Text("You know \(QuranWordsFormat.percent(share)) of the Quran's words"))
                }
            }
        }.folding(.message))
    }

    /// Where to begin, under the hero: START HERE before the first tier is passed, CONTINUE after, one
    /// row (Design Grammar section 9). It was a solid button inside the hero until 2026-12-13, which the
    /// glass rule forbids (a call to action is never a solid accent fill).
    @ViewBuilder
    private func startSection(_ vocabulary: QuranVocabulary) -> some View {
        if let next = progress.nextTier(in: vocabulary.tiers) {
            let started = progress.passedCount(in: vocabulary.tiers) > 0
            Section {
                StudyActionRow(title: next.title, systemImage: "character.book.closed",
                               caption: String(localized: "Tier \(next.number): learn its \(next.words.count) words, then test yourself")) {
                    session = .test(next)
                }
            } header: {
                ResourceSectionHeader(started ? String(localized: "CONTINUE") : String(localized: "START HERE"),
                                      icon: started ? "arrow.forward.circle" : "flag", accentTitle: true)
            }
        }
    }

    private func tiersSection(_ vocabulary: QuranVocabulary) -> some View {
        let next = progress.nextTier(in: vocabulary.tiers)
        return Section {
            ForEach(vocabulary.tiers) { tier in
                NavigationLink(destination: LazyDestination { QuranWordsTierView(tier: tier, vocabulary: vocabulary) }) {
                    StudyTierRow(number: tier.number, specimen: tier.words.first?.arabic,
                                 title: tier.title,
                                 summary: String(localized: "\(QuranWordsFormat.percent(vocabulary.share(of: tier))) of the Quran \u{00B7} \(known.knownCount(in: tier.words)) of \(tier.words.count) known"),
                                 record: progress.record(for: tier), isNext: next == tier,
                                 path: .of(tier, in: vocabulary.tiers) { progress.record(for: $0).passed })
                }
                .studyPathRow()
            }
        } header: {
            StudySectionHeader(String(localized: "THE WORDS"), systemImage: "list.number")
        } footer: {
            Text("Most common first. A tier's share counts each word of the Quran it stands for once: قَالَ stands for قَالُوا, يَقُولُ and قُلۡ too.")
        }
    }

    #if HAS_QURAN
    /// Beyond the 500: every root of the Quran and every dictionary word, right under the tiers (Abu, 2026-12-31:
    /// "have a place where I can view all roots and all words and which ones are most common in the Quran").
    private var lexiconSection: some View {
        Section {
            ForEach(LexiconQuery.Side.allCases, id: \.self) { side in
                NavigationLink(destination: LazyDestination { QuranLexiconView(side: side) }) {
                    HStack(spacing: 8) {
                        TajweedLinkLabel(systemImage: side.systemImage, title: side.title, caption: side.caption)
                        Spacer(minLength: 0)
                        if let count = lexiconCounts[side] { CountPill(count: count, inRow: true) }
                    }
                }
            }
        } header: {
            StudySectionHeader(String(localized: "LOOK THEM ALL UP"), systemImage: "text.magnifyingglass")
        }
        .task {
            guard lexiconCounts.isEmpty, let lexicon = await QuranLexiconStore.shared.loaded() else { return }
            lexiconCounts = [.roots: lexicon.roots.count, .words: lexicon.words.count]
        }
    }

    /// The rules of tajweed counted the way the words are, right under the words (Abu, 2026-11-30,
    /// making Quran Words an Islam resource: "learn common words of the quran (include the tajweed
    /// stuff)"). It sat at the foot of THE NUMBERS before, under the chart.
    private var tajweedSection: some View {
        Section {
            OpenScreenLink(screen: .tajweedRuleFrequency) {
                TajweedRuleFrequencyView()
            } label: {
                TajweedLinkLabel(systemImage: "chart.bar.fill", title: String(localized: "How Often Each Tajweed Rule Comes"),
                                 caption: String(localized: "The same pattern in tajweed: a few rules on every line"))
            }
        } header: {
            StudySectionHeader(String(localized: "TAJWEED"), systemImage: "waveform")
        }
    }
    #endif

    @ViewBuilder
    private func reviewSection(_ vocabulary: QuranVocabulary) -> some View {
        let missed = progress.missed.filter { vocabulary.word(key: $0.id) != nil }
        if !missed.isEmpty {
            Section {
                StudyActionRow(title: String(localized: "Practice Missed Words"), systemImage: "arrow.uturn.backward.circle",
                               caption: String(localized: "The words you missed in tier tests, until you get them right"),
                               detail: "\(missed.count)") {
                    session = .missed(nil)
                }
            } header: {
                StudySectionHeader(String(localized: "REVIEW"), systemImage: "arrow.triangle.2.circlepath")
            }
        }
    }

    private func numbersSection(_ vocabulary: QuranVocabulary) -> some View {
        Section {
            // The milestones below as one curve, and the words at its steep start (Abu, 2026-12-06:
            // "diagrams and histograms ... the words of the quran resource").
            DataChartBlock(title: String(localized: "The curve: each word added, and how much more of the Quran you know"),
                           note: String(localized: "Steep at first, then flat: the first hundred words carry more than the next four hundred together.")) {
                DataCoverageChart(points: Self.coverage(vocabulary),
                                  marked: Self.coverage(vocabulary).filter { [10, 100, 200, 300, 500].contains(Int($0.x)) },
                                  xTitle: String(localized: "The most common words, in order"))
            }

            DataChartBlock(title: String(localized: "The 15 most common words")) {
                DataRowChart(bars: vocabulary.words.prefix(15).map { word in
                    let meaning = word.meaning.split(separator: ";").first.map(String.init) ?? word.meaning
                    return DataBar(id: word.key, label: "\(word.arabic)  \(meaning)", value: Double(word.uses),
                                   spoken: String(localized: "\(word.uses) times"))
                }, rowHeight: 28, labelFont: .callout, select: { bar in
                    // A bar is a word of the list, so it opens that word's card (Abu, 2026-12-22: "let me
                    // actually see it").
                    studied = vocabulary.words.first { $0.key == bar.id }
                })
            }

            QuranWordsCoverageChart(vocabulary: vocabulary)
                .padding(.vertical, 6)

            QuranWordsFigures(totals: vocabulary.totals)
                .padding(.vertical, 4)

            ArticleDoorRow(door: .article("QuranWordsPillarView"))
        } header: {
            StudySectionHeader(String(localized: "THE NUMBERS"), systemImage: "chart.bar")
        } footer: {
            Text("Counted with the Quranic Arabic Corpus, which lists every word of the Quran with its dictionary form and root. It counts \(vocabulary.totals.corpusWords.formatted()) words to this mushaf's \(vocabulary.totals.words.formatted()): it joins and splits a few words differently.")
        }
    }

    /// The share of the Quran's words the first n headwords make up, n = 1 ... the list's length.
    static func coverage(_ vocabulary: QuranVocabulary) -> [DataPoint] {
        guard vocabulary.totals.corpusWords > 0 else { return [] }
        var running = 0
        return vocabulary.words.enumerated().map { index, word in
            running += word.count
            return DataPoint(x: Double(index + 1), y: 100 * Double(running) / Double(vocabulary.totals.corpusWords))
        }
    }

    @ViewBuilder
    private var moreSection: some View {
        if !progress.records.isEmpty || !progress.missed.isEmpty || !known.known.isEmpty {
            Section {
                StudyActionRow(title: String(localized: "Reset Progress"), systemImage: "arrow.counterclockwise",
                               caption: String(localized: "Start the list again from nothing"), tint: .red, trailingSymbol: nil) {
                    confirmReset = true
                }
                // On the row that asks, so the dialog comes out of it (Abu, 2026-12-12).
                .holdToConfirm(String(localized: "Reset your Quran Words progress?"), isPresented: $confirmReset,
                               action: String(localized: "Reset Progress"),
                               message: String(localized: "Every tier goes back to not passed, every word loses its known mark, and the words kept for review are forgotten. This cannot be undone.")) {
                    withAnimation(.easeInOut) {
                        progress.reset()
                        if let vocabulary { known.unmark(vocabulary.words) }
                    }
                }
            } header: {
                StudySectionHeader(String(localized: "MORE"), systemImage: "ellipsis.circle")
            }
        }
    }
}

/// How much of the Quran the most common words make up, as bars: the 10, 50, 100 ... most common.
struct QuranWordsCoverageChart: View {
    @Environment(\.appearance) private var appearance

    let vocabulary: QuranVocabulary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("The most common words, and how much of the Quran they make up")
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)

            ForEach(vocabulary.milestones, id: \.self) { milestone in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("The \(milestone.words) most common")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Text(QuranWordsFormat.percent(milestone.percent))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundColor(appearance.accent)
                    }
                    ProgressView(value: milestone.percent, total: 100)
                        .tint(appearance.accent)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// The counts behind the list, two to a row.
struct QuranWordsFigures: View {
    @Environment(\.appearance) private var appearance

    let totals: QuranVocabulary.Totals

    private struct Figure: Identifiable {
        let value: Int
        let label: String
        var id: String { label }
    }

    private var figures: [Figure] {
        [Figure(value: totals.words, label: String(localized: "words in the Quran")),
         Figure(value: totals.lemmas, label: String(localized: "dictionary words")),
         Figure(value: totals.roots, label: String(localized: "roots")),
         Figure(value: totals.usedOnce, label: String(localized: "dictionary words used only once"))]
    }

    var body: some View {
        SummaryTileGrid(columns: 2, spacing: 8) {
            ForEach(figures) { figure in
                VStack(alignment: .leading, spacing: 2) {
                    Text(figure.value.formatted())
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundColor(appearance.accent)
                    Text(figure.label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // As tall as the row: a label that wraps to two lines grows the tile beside it too.
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(appearance.accent.opacity(0.08)))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - One tier

struct QuranWordsTierView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var progress = QuranWordsProgress.shared
    @ObservedObject private var known = QuranWordsKnown.shared

    let tier: QuranWordsTier
    let vocabulary: QuranVocabulary

    @State private var studied: QuranWord?
    @State private var session: QuranWordsSessionView.Mode?

    /// Every word of the Quran as one bar: a slice a tier, this one lit, then the words no tier has.
    private var slices: [DataSplitBar.Part] {
        let shares = vocabulary.tiers.map { (tier: $0, share: vocabulary.share(of: $0)) }
        let rest = max(100 - shares.reduce(0) { $0 + $1.share }, 0)
        return shares.map { entry in
            DataSplitBar.Part(id: entry.tier.id, value: entry.share,
                              color: entry.tier.id == tier.id ? appearance.accent : appearance.accent.opacity(0.25),
                              spoken: QuranWordsFormat.percent(entry.share), heading: entry.tier.title)
        } + [DataSplitBar.Part(id: "rest", value: rest, color: Color.primary.opacity(0.1),
                               spoken: QuranWordsFormat.percent(rest), heading: String(localized: "All the other words"))]
    }

    var body: some View {
        let knownCount = known.knownCount(in: tier.words)
        let record = progress.record(for: tier)
        List {
            Group {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(QuranWordsFormat.percent(vocabulary.share(of: tier)))
                                .font(.largeTitle.weight(.bold))
                                .monospacedDigit()
                                .foregroundColor(appearance.accent)
                            Text("of the Quran's words")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        DataSplitBar(parts: slices, height: 22)
                        Text("These \(tier.words.count) words, with every form of each, make up this share of everything you recite. You know \(knownCount) of them.")
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                        ProgressView(value: Double(knownCount), total: Double(max(tier.words.count, 1)))
                            .tint(appearance.accent)
                    }
                    .padding(.vertical, 4)

                    StudyResultButton(title: record.passed ? String(localized: "Test This Tier Again") : String(localized: "Test This Tier"),
                                      systemImage: "play.fill", prominent: !record.passed) {
                        session = .test(tier)
                    }
                    .listRowSeparator(.hidden)

                    StudyResultButton(title: knownCount == tier.words.count ? String(localized: "Clear the Known Marks") : String(localized: "Mark All Known"),
                                      systemImage: knownCount == tier.words.count ? "circle" : "checkmark.circle") {
                        withAnimation(.easeInOut) {
                            if knownCount == tier.words.count { known.unmark(tier.words) } else { known.mark(tier.words) }
                        }
                    }
                    .listRowSeparator(.hidden)
                } header: {
                    HStack {
                        StudySectionHeader(tier.title.localizedUppercase, systemImage: "list.number")
                        Spacer()
                        StudyRecordBadge(record: record, isNext: false)
                    }
                } footer: {
                    Text("Passing the test (\(QuranWordsQuiz.size) questions, eight in ten right) marks every word you answered right as known.")
                }

                Section {
                    ForEach(tier.words) { word in
                        QuranWordRow(word: word, isKnown: known.contains(word)) {
                            studied = word
                        } toggleKnown: {
                            withAnimation(.easeInOut(duration: 0.2)) { known.toggle(word) }
                        }
                    }
                } header: {
                    StudySectionHeader(String(localized: "THE WORDS"), systemImage: "character.book.closed")
                } footer: {
                    Text("Tap a word to see it where it first comes in the Quran, with its root and every ayah it is in. The count is how many words of the Quran it appears in.")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "quranWords")
        .navigationTitle(tier.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $studied) { word in
            QuranWordStudySheet(word: word)
        }
        .pushDestination(isPresented: Binding(get: { session != nil }, set: { if !$0 { session = nil } })) {
            if let session { QuranWordsSessionView(mode: session, vocabulary: vocabulary) }
        }
        #if DEBUG
        // `-quranWordsStudy <rank>`: that word's Word Study card, as a tap on its row opens it.
        // `-quranWordsStudyAt <surah:ayah:token>`: the card of any word of the Quran.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if let index = arguments.firstIndex(of: "-quranWordsStudyAt"), arguments.indices.contains(index + 1) {
                let place = arguments[index + 1].split(separator: ":").compactMap { Int($0) }
                guard place.count == 3 else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    studied = QuranWord(rank: 0, key: arguments[index + 1], arabic: "", meaning: "", root: "-", count: 0, uses: 0,
                                        surah: place[0], ayah: place[1], token: place[2])
                }
                return
            }
            guard let index = arguments.firstIndex(of: "-quranWordsStudy"), arguments.indices.contains(index + 1),
                  let rank = Int(arguments[index + 1]), let word = tier.words.first(where: { $0.rank == rank }) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { studied = word }
        }
        #endif
    }
}

/// One word of a tier: its rank, meaning, root and count, the Arabic, and the known mark. Two
/// borderless buttons, so a tap on the mark never opens the word.
struct QuranWordRow: View {
    @Environment(\.appearance) private var appearance

    let word: QuranWord
    let isKnown: Bool
    /// Its place among the most common, left out where the list is in another order.
    var showsRank = true
    /// Left out on the page of the root itself.
    var showsRoot = true
    let open: () -> Void
    /// Nil where the list is for looking up, not for learning (All Roots and Words): no mark to set.
    var toggleKnown: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            Button {
                Settings.shared.hapticFeedback()
                open()
            } label: {
                HStack(spacing: 10) {
                    if showsRank {
                        Text(word.rank.formatted())
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            // A color, not the style: in a borderless button the style is a pale accent.
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(minWidth: 26, alignment: .leading)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(word.meaning)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            if !word.root.isEmpty, showsRoot {
                                // The reader's Islam-tab face, not the system one (Abu, 2026-12-09).
                                Text(word.root)
                                    .islamArabicFace(base: 12, relativeTo: .caption)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(appearance.accent)
                                    .environment(\.layoutDirection, .rightToLeft)
                            } else if word.isPronoun {
                                Text("Pronoun")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(appearance.accent)
                            } else if let kind = RootMeaningStore.shared.rootlessWord(key: word.key)?.kind {
                                // No root to show: what the word is stands there, a foreign name above all.
                                Text(kind.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(appearance.accent)
                            }
                            Text(word.uses == 1 ? String(localized: "Once in the Quran") : String(localized: "\(word.uses) times"))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer(minLength: 8)

                    Text(word.arabic)
                        .font(Font.arabic(appearance.quranDisplayFace, size: 28))
                        .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                        .foregroundColor(isKnown ? appearance.accent : .primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(word.arabic), \(word.meaning), \(word.uses) times"))
            .accessibilityHint(Text("Opens the word in the Quran"))

            if let toggleKnown {
                Button {
                    Settings.shared.hapticFeedback()
                    toggleKnown()
                } label: {
                    Image(systemName: isKnown ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundColor(isKnown ? appearance.accent : .secondary.opacity(0.6))
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text(isKnown ? "Known" : "Not marked known"))
                .accessibilityHint(Text(isKnown ? "Removes the known mark" : "Marks the word known"))
            }
        }
        .padding(.vertical, 2)
        .contextMenu {
            MenuRow {
                MenuRowButton(String(localized: "Copy Arabic"), systemImage: "doc.on.doc", columns: 2) {
                    AppClipboard.copy(word.arabic)
                }
                MenuRowButton(String(localized: "Share Word"), systemImage: "square.and.arrow.up", columns: 2) {
                    AppLinkShare.share(shared)
                }
            }
        }
    }

    private var rootMeaning: String? {
        #if HAS_QURAN
        return RootMeaningStore.shared.id(ofLetters: word.root).flatMap(RootMeaningStore.shared.meaning(ofRoot:))?.meaning
        #else
        return nil
        #endif
    }

    /// The word as Share Word sends it: the Arabic and its meaning, its root and what that means, how often the Quran
    /// uses it, and the link to the ayah it first appears in (it opens the reader there).
    private var shared: PageShare {
        PageShare(link: .ayah(surah: word.surah, ayah: word.ayah), title: word.meaning, sheetTitle: String(localized: "Share Word"),
                  source: String(localized: "First Found: \(QuranSurahNames.naming("Quran \(word.surah):\(word.ayah)").localizedDigits)"),
                  arabic: word.arabic, words: { [word, rootMeaning] in
                      [word.root.isEmpty ? nil : String(localized: "Root: \(word.root)"), rootMeaning, String(localized: "\(word.uses) times in the Quran")]
                          .compactMap { $0 }.joined(separator: "\n")
                  })
    }
}

/// The Word Study card on a word's first occurrence, opened on its Root page (every ayah the root
/// is in). Hafs, whatever riwayah the reader shows: the list is counted on Hafs.
struct QuranWordStudySheet: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let word: QuranWord

    var body: some View {
        if let surah = QuranData.shared.surah(word.surah),
           let ayah = QuranData.shared.ayah(surah: word.surah, ayah: word.ayah) {
            let tokens = WordTokens.tokens(in: ayah.rawArabicText(surahId: word.surah, qiraahOverride: ""))
            // `total` is the RAW token count, so the card reads `position` as a raw index (ornaments
            // counted), which is what the pack stores.
            WordMeaningSheet(surah: surah, ayah: ayah,
                             word: tokens.indices.contains(word.token) ? tokens[word.token] : word.arabic,
                             meaning: "", position: word.token + 1, total: tokens.count,
                             startTab: word.root.isEmpty ? .meaning : .root, countedUses: word.uses)
                .environmentObject(Settings.shared)
        } else {
            EmptyStateView("The Quran is still loading. Try again in a moment.", symbol: "book", tint: .orange, size: .page)
                .padding()
                .smallMediumSheetPresentation()
        }
    }
}

// MARK: - The test

struct QuranWordsSessionView: View {
    enum Mode: Equatable {
        case test(QuranWordsTier)
        /// These missed words, or the whole missed bank when nil.
        case missed([String]?)
    }

    @Environment(\.appearance) private var appearance
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var progress = QuranWordsProgress.shared
    @ObservedObject private var known = QuranWordsKnown.shared

    let vocabulary: QuranVocabulary

    @State private var mode: Mode
    @State private var questions: [QuranWordsQuestion] = []
    @State private var index = 0
    @State private var chosen: Int?
    @State private var right = 0
    /// Each answer as it was given, right or not, for the dots of the results page.
    @State private var marks: [Bool] = []
    @State private var streak = 0
    @State private var missed: [QuranWord] = []
    @State private var answeredRight: [QuranWord] = []
    @State private var finished = false
    @State private var newlyKnown = 0
    @State private var studied: QuranWord?

    init(mode: Mode, vocabulary: QuranVocabulary) {
        _mode = State(initialValue: mode)
        self.vocabulary = vocabulary
    }

    private var title: String {
        switch mode {
        case .test(let tier): return tier.title
        case .missed: return String(localized: "Practice Missed Words")
        }
    }

    private var tier: QuranWordsTier? {
        if case .test(let tier) = mode { return tier }
        return nil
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
                            LoadingRows(symbol: "character.book.closed")
                        }
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .onChange(of: scrollCue) { cue in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    withAnimation(.easeInOut) {
                        proxy.scrollTo(cue.hasSuffix("answered") ? Self.nextID : Self.promptID, anchor: cue.hasSuffix("answered") ? .bottom : .top)
                    }
                }
            }
        }
        .islamPageBar(resource: "quranWords")
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if questions.isEmpty, !finished { start() } }
        .sheet(item: $studied) { word in
            QuranWordStudySheet(word: word)
        }
    }

    private static let promptID = "quranWordsPrompt"
    private static let nextID = "quranWordsNext"

    private var scrollCue: String {
        "\(index)-\(finished ? "finished" : chosen != nil ? "answered" : "asking")"
    }

    // MARK: Asking

    @ViewBuilder
    private func questionSections(_ question: QuranWordsQuestion) -> some View {
        let answered = chosen != nil
        Section {
            VStack(spacing: 8) {
                Text(question.word.arabic)
                    .font(Font.arabic(appearance.quranDisplayFace, size: 48))
                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                    .foregroundColor(appearance.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.top, 4)

                Text(question.word.isPronoun ? "What does this pronoun mean?" : "What does this word mean?")
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .id(Self.promptID)
        } header: {
            StudyQuestionHeader(title: String(localized: "QUESTION \(index + 1) OF \(questions.count)"), streak: streak)
        }

        Section {
            let long = question.choices.contains { $0.count > 18 }
            SummaryTileGrid(columns: long ? 1 : 2) {
                ForEach(Array(question.choices.enumerated()), id: \.offset) { choiceIndex, choice in
                    StudyChoiceButton(state: StudyChoiceState(answered: answered, isAnswer: choiceIndex == question.answer, picked: chosen == choiceIndex),
                                      long: long) {
                        choose(choiceIndex, in: question)
                    } label: {
                        Text(choice)
                            .font(long ? .subheadline.weight(.semibold) : .headline)
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.center)
                    }
                    .accessibilityLabel(choice)
                }
            }
            .padding(.vertical, 4)

            if answered {
                feedback(question)

                StudyAdvanceButton(title: index + 1 == questions.count ? String(localized: "See Results") : String(localized: "Next")) {
                    advance()
                }
                .id(Self.nextID)
            }
        }
    }

    private func feedback(_ question: QuranWordsQuestion) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            StudyVerdictLine(wasRight: chosen == question.answer)

            QuotedArabicText(String(localized: "\(question.word.arabic) means \u{201C}\(question.word.meaning)\u{201D}. It is in \(question.word.uses) words of the Quran."), .subheadline)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                Settings.shared.hapticFeedback()
                studied = question.word
            } label: {
                StudyIconText(String(localized: "See It in the Quran"), systemImage: "book")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(appearance.accent)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }

    // MARK: Running

    private func start() {
        index = 0
        right = 0
        marks = []
        streak = 0
        missed = []
        answeredRight = []
        newlyKnown = 0
        chosen = nil
        switch mode {
        case .test(let tier):
            questions = QuranWordsQuiz.round(for: tier, all: vocabulary.words)
        case .missed(let keys):
            let wanted = keys ?? progress.missed.map(\.id)
            let words = wanted.compactMap(vocabulary.word(key:))
            questions = QuranWordsQuiz.review(of: Array(words.prefix(20)), vocabulary: vocabulary)
        }
        finished = questions.isEmpty
    }

    private func choose(_ choice: Int, in question: QuranWordsQuestion) {
        guard chosen == nil else { return }
        chosen = choice
        marks.append(choice == question.answer)
        if choice == question.answer {
            right += 1
            streak += 1
            if !answeredRight.contains(question.word) { answeredRight.append(question.word) }
        } else {
            streak = 0
            if !missed.contains(question.word) { missed.append(question.word) }
        }
    }

    private func advance() {
        if index + 1 >= questions.count {
            finish()
        } else {
            chosen = nil
            index += 1
        }
    }

    private func finish() {
        let total = questions.count
        switch mode {
        case .test(let tier):
            progress.finish(tier, right: right, of: total, missed: missed, answeredRight: answeredRight)
            if progress.record(for: tier).passed, total > 0,
               Int((Double(right) / Double(total) * 100).rounded()) >= QuranWordsProgress.passMark {
                let fresh = answeredRight.filter { !known.contains($0) }
                newlyKnown = fresh.count
                known.mark(fresh)
            }
        case .missed:
            let pairs = { (words: [QuranWord]) -> [(id: String, tier: String)] in
                words.compactMap { word in vocabulary.tier(of: word).map { (id: word.key, tier: $0.id) } }
            }
            progress.finishReview(missedIDs: pairs(missed), rightIDs: pairs(answeredRight))
        }
        withAnimation(.easeInOut) { finished = true }
        AppReviewManager.shared.noteFinishedRun(correct: right, attempts: total)
    }

    // MARK: Results

    @ViewBuilder
    private var resultsSections: some View {
        let total = questions.count
        let percent = total == 0 ? 0 : Int((Double(right) / Double(total) * 100).rounded())
        let passed = percent >= QuranWordsProgress.passMark
        let outcome: StudyOutcome? = tier == nil || total == 0 ? nil : right == total ? .mastered : passed ? .passed : .failed
        let nextTier = tier.flatMap { current in vocabulary.tiers.first { $0.number == current.number + 1 } }

        Section {
            StudyScoreCard(right: right, total: total, marks: marks, outcome: outcome,
                           message: total == 0 ? String(localized: "Nothing is waiting for review.")
                               : StudyScoreCard.message(right: right, total: total, outcome: outcome, passMark: QuranWordsProgress.passMark))
                .id(Self.promptID)

            if newlyKnown > 0 {
                StudyIconText(newlyKnown == 1 ? String(localized: "1 word marked known") : String(localized: "\(newlyKnown) words marked known"),
                              systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .frame(maxWidth: .infinity)
                    .listRowSeparator(.hidden)
            }

            if tier != nil, passed, let nextTier {
                StudyResultButton(title: String(localized: "Next: \(nextTier.title)"), systemImage: "arrow.forward.circle.fill", prominent: true) {
                    mode = .test(nextTier)
                    start()
                }
            }

            if !missed.isEmpty {
                StudyResultButton(title: String(localized: "Practice What You Missed"), systemImage: "arrow.uturn.backward.circle",
                                  prominent: tier != nil && !passed) {
                    mode = .missed(missed.map(\.key))
                    start()
                }
            }

            if total > 0 {
                StudyResultButton(title: tier != nil && !passed ? String(localized: "Try Again") : String(localized: "Go Again"),
                                  systemImage: "arrow.clockwise", prominent: tier != nil && !passed && missed.isEmpty) {
                    start()
                }
            }

            StudyResultButton(title: String(localized: "Back"), systemImage: "chevron.backward") {
                dismiss()
            }
        } header: {
            StudySectionHeader(String(localized: "RESULTS"), systemImage: "chart.bar")
        }

        if !missed.isEmpty {
            Section {
                ForEach(missed) { word in
                    QuranWordRow(word: word, isKnown: known.contains(word)) {
                        studied = word
                    } toggleKnown: {
                        withAnimation(.easeInOut(duration: 0.2)) { known.toggle(word) }
                    }
                }
            } header: {
                StudySectionHeader(String(localized: "LOOK AT THESE AGAIN"), systemImage: "eye")
            } footer: {
                if tier != nil {
                    Text("These words are kept under Practice Missed Words until you answer them right.")
                }
            }
        }
    }
}
