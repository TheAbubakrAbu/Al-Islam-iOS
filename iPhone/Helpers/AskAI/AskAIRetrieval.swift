import Foundation

// Ask AI - the chat's own retrieval: every question runs the app's lanes, and their results are
// fused into ONE ranked list of sources the model is handed.
//
// Lanes: what the question NAMES (a verse with its tafsir, a surah's background, a hadith by number,
// a Name of Allah), the Quran's meaning search and its ranked keyword search, the Quran topic and
// passage indexes, the all-books hadith meaning search and the ranked hadith search over the major
// collections, the curated hadith topics, the Islam tab's articles, the Names, the duas (the app's
// collections and Hisn al-Muslim), the Tips & Tricks catalogue (how to use THIS app), and today's
// prayer times. Each lane scores its hits by rank; the question's intent weights the lanes
// (a how-to leans on the articles, a hadith question on the collections, an app question on the
// tips alone); the scores are summed per source (reciprocal-rank fusion), the subject always leads,
// and a diversity cap keeps one family from crowding the others out of the budget.
//
// Nothing here reads a search field or a results list: the answer never depends on what happened to
// be typed or retrieved elsewhere.

#if os(iOS)

@MainActor
enum AskAIRetriever {
    enum Lane: String, CaseIterable {
        case subject, surahName, carried, prayer, tips, settings, articles
        /// The evidence the question's topic is settled on (`keyEvidence`), above every search hit.
        case keyEvidence
        /// The article the chat was opened from (its page's Ask AI button): `retrieve(focus:)`.
        case focus
        case quranSemantic, quranKeyword, quranTopics
        /// The Quran searched by what a verse SAYS, in the reader's own words (`QuranDescribedSearch`).
        case quranDescribed
        case hadithSemantic, hadithRanked, hadithTopics
        /// The major collections searched by what a narration SAYS (`HadithDescribedSearch`).
        case hadithDescribed
        case names, duas
        /// The libraries with pages of their own (`AskAILibrary`): the Sunnahs, the Prophecies, the
        /// Miracles, the lessons, the letters and the Alphabet's pages.
        case library
        /// The Hadith Encyclopedia's narrations with their explanations.
        case encyclopedia
        /// The Theme Atlas (ThemeAtlas.swift): the key verses and the key narrations of the subject
        /// the question is about, found by its labels and not by the words the passages share.
        case quranThemes, hadithThemes
    }

    struct Outcome {
        var sources: [AskAISource] = []
        /// Per lane, how many candidates it contributed (for the debug log).
        var laneCounts: [Lane: Int] = [:]
        /// The fused ranking, best first (reference and score), for the debug log.
        var ranking: [(reference: String, score: Double)] = []
        var searchText = ""
        var elapsed: TimeInterval = 0
        /// A passage the reader described and the search is confident it found: how many of the
        /// leading sources make it up (1, or 2 for a verse and the one beside it). 0 when the
        /// question looks for none, or nothing carries enough of the description.
        var passageSources = 0
        /// Whether the source right after the passage is a second match nearly as close as it (the
        /// search could not tell the two apart): it is quoted beneath the first, not just named.
        var hasCloseSecond = false
        /// The described-passage lanes' own order, best first, for the debug log.
        var described: [String] = []
        /// What the Theme Atlas made of the question, for the debug log: "sure" or "unsure", then
        /// the best shelves' names.
        var themes = ""
        /// The Atlas's reading of the question (its shelves, best first), for the answer to open:
        /// the app's own when it is sure of the subject, else the one theme the model filed it under.
        var themeResolution = ThemeAtlas.Resolution()
        /// The key of the hand-written theme the answer was built from, or nil.
        var openedTheme: String? {
            guard themeResolution.isConfident, let first = themeResolution.matches.first,
                  let key = ThemeAtlas.shared.shelf(first.shelf)?.key, !key.isEmpty else { return nil }
            return key
        }
        /// What the model's theme pick came to, for the debug log: the theme's name, or why none.
        var themePick = ""
        /// The sections of the theme that lead ("Women going to the mosque (0.3 s)"), for the log.
        var themeSections = ""
        #if HAS_ADHAN
        /// What a prayer-times turn asked for (place, day, topics): the next follow-up inherits it.
        var prayerRequest: AskAIPrayerRequest?
        #endif

        /// All of it on one line, for the debug log.
        var log: String {
            var log = String(format: "%.0f ms; lanes ", elapsed * 1000)
                + laneCounts.map { "\($0.key.rawValue)=\($0.value)" }.sorted().joined(separator: " ")
                + "; ranking " + ranking.prefix(16).map { String(format: "%@ %.2f", $0.reference, $0.score) }.joined(separator: " | ")
            if !described.isEmpty { log += "; described " + described.joined(separator: " | ") }
            if !themes.isEmpty { log += "; themes " + themes }
            if !themePick.isEmpty { log += "; pick " + themePick }
            if !themeSections.isEmpty { log += "; sections " + themeSections }
            return log
        }

        /// The Atlas's reading of the question, set down for the debug log.
        mutating func note(_ reading: ThemeReading) {
            let atlas = ThemeAtlas.shared
            func name(_ shelf: Int) -> String { AskAISource.clip(atlas.title(of: shelf), to: 60) }
            themes = ([reading.resolution.isConfident ? "sure" : "unsure"] + reading.resolution.matches.prefix(4).map { name($0.shelf) })
                .joined(separator: " | ")
            if let pick = reading.pick {
                // "+ Backbiting (1.6 s)" for a theme opened, "- none (1.4 s)" when the model filed it nowhere.
                themePick = String(format: "%@ (%.1f s)", pick.shelf.map { "+ " + name($0) } ?? "- " + pick.note, pick.seconds)
            }
            if let lead = reading.lead, let theme = atlas.shelf(lead.shelf) {
                themeSections = String(format: "%@ (%.1f s)", lead.facets.map { theme.facets[$0].label }.joined(separator: " | "),
                                       reading.leadSeconds)
            }
        }
    }

    /// The budget for one turn: how many sources, how much of each, how much of a subject text, and
    /// how much is read WITH the verses and hadiths (their notes, AskAIDepth.swift): the characters
    /// all the notes may take together, and how many sources besides the subject carry any.
    struct Budget {
        var limit: Int
        var sourceCharacters: Int
        var subjectCharacters: Int
        var noteCharacters: Int = 0
        var notedSources: Int = 0
    }

    // MARK: - Lane weights

    /// How much a lane's hits are worth for this kind of question. Summed per source over the lanes
    /// it appears in, each hit worth `weight / (2 + rank)`.
    static func weights(for question: AskAIQuestion) -> [Lane: Double] {
        var w: [Lane: Double] = [
            .subject: 24, .surahName: 1.6, .carried: 0.6, .prayer: 12, .tips: 0.15, .settings: 0.15, .articles: 1.1,
            .focus: 3.2, .keyEvidence: 8,
            .quranSemantic: 1.0, .quranKeyword: 0.95, .quranTopics: 0.7, .quranDescribed: 1.0,
            .hadithSemantic: 0.9, .hadithRanked: 0.9, .hadithTopics: 0.85, .hadithDescribed: 0.95,
            .names: 0.8, .duas: 0.8,
            // A subject's key evidence leads every lane that scores words: its first passage is
            // worth 3, a word lane's first is worth half of one.
            .quranThemes: 6, .hadithThemes: 6,
        ]
        func scale(_ lanes: [Lane], _ factor: Double) { for lane in lanes { w[lane, default: 0] *= factor } }
        switch question.intent {
        case .appHelp:
            w[.tips] = 30
            w[.settings] = 34
            scale([.articles, .focus, .quranSemantic, .quranKeyword, .quranTopics, .quranDescribed, .hadithSemantic, .hadithRanked, .hadithTopics, .hadithDescribed, .names, .duas, .surahName, .keyEvidence, .quranThemes, .hadithThemes], 0.05)
        case .scripture:
            scale([.quranSemantic, .quranKeyword, .quranTopics, .quranDescribed, .quranThemes], 1.3)
            // What scripture says on a subject is what the described-passage search reads best:
            // it leads the lanes that score the typed words. (Not for a how-to or a ruling, where
            // the app's own article is the answer: at this weight a narration that merely shares
            // the question's words outranked the wudhu guide's steps, 2026-11-25.)
            scale([.quranDescribed, .hadithDescribed], 1.9)
        case .hadith:
            scale([.hadithSemantic, .hadithRanked, .hadithTopics, .hadithDescribed, .hadithThemes], 1.5)
            scale([.quranSemantic, .quranKeyword, .quranTopics, .quranDescribed, .quranThemes], 0.75)
            scale([.hadithDescribed], 1.9)
        case .define:
            scale([.articles], 1.6)
            scale([.names], 1.3)
        case .story:
            scale([.articles], 1.7)
            scale([.quranSemantic, .quranKeyword, .quranDescribed], 1.1)
            scale([.quranDescribed, .hadithDescribed], 1.4)
        case .howTo:
            scale([.articles], 1.8)
            scale([.hadithRanked, .hadithTopics, .hadithDescribed], 1.15)
        case .ruling:
            scale([.articles], 1.4)
            scale([.hadithRanked, .hadithSemantic, .hadithDescribed], 1.2)
        case .dua:
            w[.duas] = 4
            scale([.articles], 0.6)
        case .reference:
            scale([.quranSemantic, .quranKeyword, .quranTopics, .quranDescribed, .hadithSemantic, .hadithRanked, .hadithTopics, .hadithDescribed, .articles], 0.55)
            // A named verse or hadith is its own subject: no theme is opened beside it.
            scale([.quranThemes, .hadithThemes], 0)
        case .prayerTimes:
            scale([.quranSemantic, .quranKeyword, .quranTopics, .quranDescribed, .hadithSemantic, .hadithRanked, .hadithTopics, .hadithDescribed], 0.5)
            scale([.quranThemes, .hadithThemes], 0)
            scale([.articles, .tips], 0.9)
        default:
            break
        }
        if question.leansQuran, question.intent != .hadith { scale([.quranSemantic, .quranKeyword, .quranTopics, .quranDescribed], 1.2) }
        if question.leansHadith, question.intent != .hadith { scale([.hadithSemantic, .hadithRanked, .hadithTopics, .hadithDescribed], 1.2) }
        // "What does the Quran say about ..." opens the theme's verses, and "what did the Prophet say
        // about ..." its narrations: the other half of the theme stays behind them.
        if question.leansQuran, !question.leansHadith { scale([.hadithThemes], 0.3) }
        if question.leansHadith, !question.leansQuran { scale([.quranThemes], 0.3) }
        if question.mentionsApp, question.intent != .appHelp { w[.tips] = 0.6; w[.settings] = 0.7 }
        #if DEBUG
        if AskAIQuestion.describedSearchOff { w[.quranDescribed] = 0; w[.hadithDescribed] = 0 }
        #endif
        if ThemeAtlas.isOff { w[.quranThemes] = 0; w[.hadithThemes] = 0 }
        // A passage being looked for by its description: the lanes that read a description lead,
        // the lanes that score the typed words and the subject trail, and the library asked of
        // (a verse, a hadith) is the one searched.
        if question.findsPassage {
            scale([.quranDescribed, .hadithDescribed], 1.7)
            scale([.quranSemantic, .quranKeyword, .quranTopics, .hadithSemantic, .hadithRanked, .hadithTopics], 0.55)
            // One passage is being looked for, not a subject opened.
            scale([.quranThemes, .hadithThemes], 0)
            scale([.articles, .names, .duas, .surahName], 0.4)
            if question.leansQuran, !question.leansHadith { scale([.hadithSemantic, .hadithRanked, .hadithTopics, .hadithDescribed], 0.35) }
            if question.leansHadith, !question.leansQuran { scale([.quranSemantic, .quranKeyword, .quranTopics, .quranDescribed], 0.35) }
        }
        // The libraries' pages are the app's own writing, like the articles, and weigh as they do
        // for each kind of question; the encyclopedia's narrations weigh as the hadith search's.
        w[.library] = (w[.articles] ?? 1.1) * 0.95
        w[.encyclopedia] = (w[.hadithRanked] ?? 0.9) * 0.8
        return w
    }

    /// The theme's shelf, the sections picked, and what is known so far, for the debug log.
    typealias ThemeHook = @MainActor (_ shelf: Int, _ sections: [Int], _ outcome: Outcome) async -> Bool

    // MARK: - Retrieval

    /// The sources for `question`. `carried` are the previous turn's sources and `carriedCited` the
    /// ones its answer actually used: a follow-up keeps them in the pool ("why?" is about THOSE).
    /// `focus` is the article the chat was opened from: its sections that answer the question (its
    /// opening ones when none scores) join every turn, so "what breaks it?" asked from the wudhu
    /// guide answers from the guide.
    /// `scope` is the library the reader chose (`AskAIScope`): only its sources enter the pool, its
    /// own lanes reach deeper, and the other libraries' lanes are not run at all.
    /// `onTheme` is told the theme the question opened and the sections picked for it (none when the
    /// question is about all of it), before the other lanes are read. When it says it has answered, the
    /// search ends there.
    static func retrieve(_ question: AskAIQuestion, budget: Budget,
                         carried: [AskAISource] = [], carriedCited: [AskAISource] = [],
                         focus: IslamArticle? = nil, scope: AskAIScope = .everything,
                         previousPrayer: PreviousPrayer = nil, onTheme: ThemeHook? = nil) async -> Outcome {
        let started = CFAbsoluteTimeGetCurrent()
        var outcome = Outcome()
        outcome.searchText = question.searchText
        guard question.raw.count >= 2 else { return outcome }
        let openedFrom = focus?.id
        // A passage being looked for: the search's own order is the answer, so the model is handed
        // its best few and nothing to choose among. Handed twelve to read and pick from, it passed
        // over 81:8 and 16:58-59, first and second for "burying baby girls alive", for 2:49
        // ("keeping your females alive"), and explained that one with a practice it does not
        // mention (2026-11-25). The search has the passage first for 34 of 40 descriptions.
        var budget = budget
        if question.findsPassage {
            budget.limit = min(budget.limit, 5)
            budget.notedSources = min(budget.notedSources, 2)
        }

        #if HAS_QURAN
        let quranData = QuranData.shared
        await quranData.waitUntilCoreLoaded()
        #endif
        let weights = weights(for: question)
        // An app question is answered from the tips and the settings whatever library was chosen.
        var pool = Pool(weights: weights, scope: question.intent == .appHelp ? .everything : scope)
        let wantsQuran = scope == .everything || scope == .quran
        let wantsHadith = scope == .everything || scope == .hadith
        let narrowed = scope != .everything

        // Lane 0: what the question NAMES, always first; a surah named only by a bare word
        // ("tell me about yusuf") is support, not the subject.
        let named = await subjectSources(for: question, budget: budget)
        for (rank, source) in named.subjects.enumerated() { pool.add(source, lane: .subject, rank: rank) }
        // "what does al-wadud mean": the Name and its verses answer it; a hadith lane fed the bare
        // words ("al", "wadud") returned narrators' names and a hadith about garlic.
        let nameOnly = named.subjects.contains(where: { if case .name = $0.kind { return true } else { return false } })
            && question.contentWords.count <= 2
        for (rank, source) in named.support.enumerated() { pool.add(source, lane: .surahName, rank: rank) }
        // Lane: the evidence the question's topic is settled on, ranked above every search hit.
        var keyEvidence = Set<String>()
        for (rank, source) in (await keyEvidenceSources(for: question, budget: budget)).enumerated() {
            pool.add(source, lane: .keyEvidence, rank: rank)
            keyEvidence.insert(source.reference)
        }
        if question.isFollowUp {
            // The previous turn's sources stay in the pool ("why?" is about THOSE), stripped of
            // their subject mark: a subject belongs to the question that named it.
            func carriedForm(_ source: AskAISource, quotedBefore: Bool) -> AskAISource? {
                switch source.kind {
                case .prayer, .cityPrayer: return nil
                case .tip, .setting: return question.mentionsApp ? source : nil
                default:
                    var copy = source
                    copy.isSubject = false
                    copy.wasQuotedBefore = quotedBefore
                    return copy
                }
            }
            for (rank, source) in carriedCited.compactMap({ carriedForm($0, quotedBefore: true) }).prefix(4).enumerated() { pool.add(source, lane: .carried, rank: rank, boost: 0.8) }
            for (rank, source) in carried.compactMap({ carriedForm($0, quotedBefore: false) }).prefix(6).enumerated() { pool.add(source, lane: .carried, rank: rank) }
        }
        #if HAS_ADHAN
        var timetable: AskAISource?
        if question.intent == .prayerTimes {
            // Another place or another day (`AskAIPrayerRequest`) is computed the way City Prayer
            // Times computes it; "today, here" is the Adhan tab's own timetable.
            // A follow-up keeps the place and the day of the question before it ("And in Cairo?").
            var request = AskAIPrayerRequest.parse(question.raw)
            if question.isFollowUp, let previousPrayer { request = request.inheriting(previousPrayer) }
            outcome.prayerRequest = request
            // "Fajr in Makkah and Cairo": a timetable for each place named, in the order written.
            var others: [AskAISource] = []
            if request.place != nil, !request.topics.contains(.week) {
                for other in request.morePlaces {
                    var single = request
                    single.place = other
                    single.morePlaces = []
                    if let source = await AskAISourceFactory.prayerTimes(for: single), case .cityPrayer = source.kind { others.append(source) }
                }
            }
            if let asked = await AskAISourceFactory.prayerTimes(for: request) {
                pool.add(asked, lane: .prayer, rank: 0)
                timetable = asked
                if !others.isEmpty, case .cityPrayer = asked.kind {
                    outcome.laneCounts = [.prayer: others.count + 1]
                    // In the order the question named them (`request.place` is the last).
                    outcome.sources = others + [asked]
                    outcome.ranking = outcome.sources.map { ($0.reference, 1) }
                    outcome.elapsed = CFAbsoluteTimeGetCurrent() - started
                    return outcome
                }
            }
        }
        #else
        let timetable: AskAISource? = nil
        #endif
        if Task.isCancelled { return outcome }
        // Prayer Times chosen, or a prayer-times question the app has computed the answer to: the
        // timetable is the whole answer. Seven verses and articles beside it (2026-11-25: the surah
        // named Al-Asr for "how long until Asr") doubled the wait for the first word and gave the
        // model somewhere else to look, and it said the times were not in its sources.
        if let timetable, scope != .prayerTimes, question.intent != .appHelp {
            outcome.laneCounts = [.prayer: 1]
            outcome.sources = [timetable]
            outcome.ranking = [(timetable.reference, 1)]
            outcome.elapsed = CFAbsoluteTimeGetCurrent() - started
            return outcome
        }
        if scope == .prayerTimes, question.intent != .appHelp {
            outcome.laneCounts = pool.counts
            (outcome.sources, outcome.ranking) = pool.select(limit: budget.limit)
            outcome.elapsed = CFAbsoluteTimeGetCurrent() - started
            return outcome
        }

        // An app question is answered from the settings index and the tips alone: no verse can say
        // where a setting is.
        if question.intent == .appHelp {
            for (rank, source) in settingSources(for: question, limit: 4).enumerated() { pool.add(source, lane: .settings, rank: rank) }
            #if HAS_TIPS
            for (rank, source) in tipSources(for: question, limit: 4).enumerated() { pool.add(source, lane: .tips, rank: rank) }
            #endif
            outcome.laneCounts = pool.counts
            (outcome.sources, outcome.ranking) = pool.select(limit: budget.limit)
            outcome.elapsed = CFAbsoluteTimeGetCurrent() - started
            return outcome
        }

        /// What the described-passage lanes are confident the description means (their first hit
        /// each), and for a verse the ayah beside it that shares the description.
        var describedLeads: [AskAISource] = []
        var describedPartner: Int?
        /// Per lead (by reference), the next different passage when it scored nearly as well.
        var describedSeconds: [String: AskAISource] = [:]
        let semantic = !question.isArabic && SemanticSearchEngine.isSupported
        let engine = SemanticSearchEngine.shared
        let searchText = question.searchText
        let contentWords = question.contentWords
        let semanticQuery = semanticQueryText(for: question)
        // The article index scores plain substrings, so "wudu" must also try "wudhu" and "zakat"
        // "zakah": the articles are searched with the synonyms folded in.
        let articleQuery = question.isArabic ? searchText : keywordQueryText(for: question)

        // The Theme Atlas's reading of the question: most questions open a theme, and a theme with
        // words of its own for the question is the answer, with nothing else searched. A subject the
        // app is sure of by the question's words is therefore opened before the other lanes start.
        // Otherwise the on-device model is asked to file the question under a theme, and the second
        // or two that takes is spent while the lanes search. A follow-up is not sent to the model:
        // it is about the turn before it, whose sources are already carried.
        let atlas = ThemeAtlas.shared
        let usesThemes = !ThemeAtlas.isOff && ThemeAtlas.hasPassages && !question.isArabic && !nameOnly && (wantsQuran || wantsHadith)
            && (weights[.quranThemes] ?? 0) + (weights[.hadithThemes] ?? 0) > 0
        let themeQuestion = question.isFollowUp ? question.searchText : question.raw
        let asksModel = AskAIThemeResolver.asks(question.intent) && !question.isFollowUp
        let resolved = usesThemes
            ? await Task.detached(priority: .userInitiated) { atlas.resolve(themeQuestion) }.value : ThemeAtlas.Resolution()
        let isSureOfTheme = usesThemes && writtenTheme(in: resolved) != nil
        // A story ("Who was Khadijah?", "The battle of Badr") is a theme's only when the question names it:
        // it is not filed under one by the model.
        let opensTheme = asksModel || (question.intent == .story && !question.isFollowUp && isSureOfTheme)
        var themesRead = ThemeReading()
        /// The reading, noted for the log; true when the theme has answered the question.
        func isAnswered(by reading: ThemeReading) async -> Bool {
            themesRead = reading
            outcome.note(reading)
            guard opensTheme, let shelf = reading.opened, let onTheme, !Task.isCancelled else { return false }
            // A story the theme does not tell as a whole must at least have a section that does.
            if question.intent == .story, reading.lead == nil,
               AskAIThemeReader.wholeTheme(of: question, resolution: resolved, scope: scope) != shelf { return false }
            return await onTheme(shelf, reading.lead?.facets ?? [], outcome)
        }
        if isSureOfTheme {
            let reading = await themeReading(of: themeQuestion, resolution: resolved, question: question, scope: scope, asksModel: opensTheme)
            if await isAnswered(by: reading) || Task.isCancelled { return outcome }
        }

        // The indexes this turn needs, kicked off together. The verse index and the Quran vectors
        // load from the bundle in well under a second on a warm launch; a cold one waits a little
        // rather than answer a Quran question with no Quran (which is what happened when the lanes
        // were skipped the moment they were not ready).
        #if HAS_QURAN
        if wantsQuran {
            quranData.ensureVerseSearchIndex()
            if semantic { QuranSemanticCorpus.prepare(quranData: quranData, engine: engine) }
        }
        #endif
        #if HAS_HADITH
        let store = HadithStore.shared
        var hadithReady = false
        if semantic, wantsHadith {
            hadithReady = await HadithSemanticCorpus.probeDisk(engine: engine)
            if !hadithReady { Task { await HadithSemanticCorpus.prepare(engine: engine, store: store) } }
        }
        #endif

        // Unsure of the theme: the model is asked while the other lanes search.
        async let themesPicked = usesThemes && !isSureOfTheme
            ? Self.themeReading(of: themeQuestion, resolution: resolved, question: question, scope: scope, asksModel: asksModel) : ThemeReading()

        // The detached scans run concurrently; each is pure work on immutable data.
        let articleLimit = scope == .articles ? 8 : 4
        async let articleHits = Task.detached(priority: .userInitiated) {
            IslamArticles.search(articleQuery, limit: articleLimit)
        }.value
        let wantsLibrary = scope == .everything || scope == .articles
        async let libraryHits = wantsLibrary
            ? AskAILibrary.search(articleQuery, limit: scope == .articles ? 6 : 3)
            : []
        #if HAS_HADITH
        // English words only: the encyclopedia's index here is its English layer.
        let encyclopediaCharacters = budget.sourceCharacters + 300
        async let encyclopediaHits = (scope == .everything || scope == .hadith) && !question.isArabic
            ? AskAILibrary.encyclopediaSources(words: contentWords, limit: scope == .hadith ? 3 : 2,
                                               maxCharacters: encyclopediaCharacters)
            : []
        #endif
        #if HAS_HADITH
        let books = keywordBookOrder.compactMap { slug -> (HadithCatalogBook, HadithBookData)? in
            guard let book = HadithCatalogBook.bySlug[slug], let data = store.book(book) else { return nil }
            return (book, data)
        }
        let hadithLimit = scope == .hadith ? 10 : (wantsHadith ? 6 : 0)
        async let rankedHadiths = Task.detached(priority: .userInitiated) { () -> [(bookIndex: Int, row: Int)] in
            hadithLimit == 0 ? [] : Self.rankHadiths(query: searchText, books: books, limit: hadithLimit)
        }.value
        async let topicHadiths = Task.detached(priority: .userInitiated) { () -> [HadithTopicEntry] in
            hadithLimit == 0 ? [] : Self.topicHadiths(words: contentWords, limit: scope == .hadith ? 5 : 3)
        }.value
        #endif
        if usesThemes, !isSureOfTheme {
            let reading = await themesPicked
            if await isAnswered(by: reading) || Task.isCancelled { return outcome }
        }
        #if HAS_QURAN
        let quranLimit = scope == .quran ? 10 : 6
        async let topicAyahs = Task.detached(priority: .userInitiated) { () -> [(surah: Int, ayah: Int)] in
            wantsQuran ? Self.topicAyahs(terms: question.searchTerms, limit: scope == .quran ? 8 : 5) : []
        }.value

        // Lane: the Quran's ranked keyword search (the only Quran lane an Arabic question has).
        if wantsQuran { await waitUntilVerseIndexReady(quranData, timeout: 4) }
        if wantsQuran, !Task.isCancelled, let snapshot = quranData.verseSearchSnapshot() {
            let keywordQuery = question.isArabic ? question.raw : keywordQueryText(for: question)
            let scan = Task.detached(priority: .userInitiated) {
                QuranRankedSearch.search(keywordQuery, snapshot: snapshot, limit: quranLimit).hits
            }
            let hits = await withTaskCancellationHandler { await scan.value } onCancel: { scan.cancel() }
            for (rank, hit) in hits.enumerated() {
                if let source = AskAISourceFactory.ayah(surah: hit.surah, ayah: hit.ayah, quranData: quranData,
                                                        maxCharacters: budget.sourceCharacters) {
                    pool.add(source, lane: .quranKeyword, rank: rank)
                }
            }
        }
        if Task.isCancelled { return outcome }

        // Lane: the Quran searched by what a verse says, in the reader's own words: each word as a
        // concept, over the translations, the neighbouring verses and the tafsirs' words.
        if wantsQuran, !question.isArabic, let described = await QuranDescribedSearch.index(quranData: quranData) {
            let description = question.isFollowUp ? question.searchText : question.raw
            let describedLimit = scope == .quran ? 12 : 8
            let hits = await Task.detached(priority: .userInitiated) { described.search(description, limit: describedLimit) }.value
            if let lead = hits.first, lead.isConfident,
               let source = AskAISourceFactory.ayah(surah: lead.surah, ayah: lead.ayah, quranData: quranData,
                                                    maxCharacters: budget.sourceCharacters) {
                describedLeads.append(source)
                describedPartner = lead.partner
                // The next passage, not the lead's own neighbour, within a fifth of its score.
                if let second = hits.dropFirst().first(where: { !($0.surah == lead.surah && abs($0.ayah - lead.ayah) <= 1) }),
                   second.score >= lead.score * Self.closeSecondShare,
                   let other = AskAISourceFactory.ayah(surah: second.surah, ayah: second.ayah, quranData: quranData,
                                                       maxCharacters: budget.sourceCharacters) {
                    describedSeconds[source.reference] = other
                }
            }
            outcome.described += hits.prefix(6).map { String(format: "%d:%d %.1f/%.2f", $0.surah, $0.ayah, $0.score, $0.coverage) }
            var rank = 0
            for hit in hits {
                // A passage being looked for is read with the verse beside it when that verse holds
                // part of the description ("the girl buried alive" is 81:8, "for what sin she was
                // killed" 81:9): the two follow each other in the ranking.
                for ayah in [hit.ayah] + (question.findsPassage ? [hit.partner].compactMap { $0 } : []) {
                    guard let source = AskAISourceFactory.ayah(surah: hit.surah, ayah: ayah, quranData: quranData,
                                                               maxCharacters: budget.sourceCharacters) else { continue }
                    pool.add(source, lane: .quranDescribed, rank: rank)
                    rank += 1
                }
            }
        }
        if Task.isCancelled { return outcome }

        // Lane: the Quran's meaning search.
        if semantic, wantsQuran {
            await engine.awaitDiskLoad(QuranSemanticCorpus.id)
            if engine.isReady(QuranSemanticCorpus.id) {
                let hits = await engine.search(corpusID: QuranSemanticCorpus.id, query: semanticQuery, limit: scope == .quran ? 10 : 7)
                for (rank, hit) in hits.enumerated() where QuranSemanticCorpus.ayahMap.indices.contains(hit.index) {
                    let ref = QuranSemanticCorpus.ayahMap[hit.index]
                    if let source = AskAISourceFactory.ayah(surah: ref.surah, ayah: ref.ayah, quranData: quranData,
                                                            maxCharacters: budget.sourceCharacters) {
                        pool.add(source, lane: .quranSemantic, rank: rank)
                    }
                }
            }
        }
        if Task.isCancelled { return outcome }
        #endif

        #if HAS_HADITH
        // Lane: the all-books hadith meaning search (only when a persisted build answers now).
        if semantic, wantsHadith, !nameOnly, hadithReady || engine.isReady(HadithSemanticCorpus.id),
           let keys = engine.corpus(HadithSemanticCorpus.id)?.itemKeys {
            let hits = await engine.search(corpusID: HadithSemanticCorpus.id, query: semanticQuery, limit: scope == .hadith ? 10 : 6)
            var found: [(rank: Int, book: HadithCatalogBook, data: HadithBookData, hadith: HadithBookData.Hadith)] = []
            for (rank, hit) in hits.enumerated() where keys.indices.contains(hit.index) {
                let parts = keys[hit.index].split(separator: "|")
                guard parts.count >= 2, let idInBook = Int(parts[1]),
                      let book = HadithCatalogBook.bySlug[String(parts[0])],
                      let data = store.book(book),
                      let hadith = data.hadiths.first(where: { $0.idInBook == idInBook }) else { continue }
                found.append((rank, book, data, hadith))
            }
            await prewarmHadithText(found.map { ($0.data, $0.hadith.row) })
            for entry in found {
                guard let source = AskAISourceFactory.hadith(book: entry.book, data: entry.data, hadith: entry.hadith,
                                                             maxCharacters: budget.sourceCharacters + 100) else { continue }
                pool.add(source, lane: .hadithSemantic, rank: entry.rank)
            }
        }
        if Task.isCancelled { return outcome }

        // The concurrent scans.
        for (rank, hit) in (await rankedHadiths).enumerated() where !nameOnly && books.indices.contains(hit.bookIndex) {
            let (book, data) = books[hit.bookIndex]
            guard data.hadiths.indices.contains(hit.row),
                  let source = AskAISourceFactory.hadith(book: book, data: data, hadith: data.hadiths[hit.row],
                                                         maxCharacters: budget.sourceCharacters + 100) else { continue }
            pool.add(source, lane: .hadithRanked, rank: rank)
        }
        // Lane: the major collections searched by what a narration says, in the reader's own words.
        // The same narration sits in several collections: one telling of it is enough.
        if hadithLimit > 0, !question.isArabic, !nameOnly,
           let described = await HadithDescribedSearch.index(
               rowCounts: Dictionary(books.map { ($0.0.slug, $0.1.hadiths.count) }, uniquingKeysWith: { first, _ in first })) {
            let description = question.isFollowUp ? question.searchText : question.raw
            let hits = await Task.detached(priority: .userInitiated) { described.search(description, limit: hadithLimit * 2) }.value
            var found: [(book: HadithCatalogBook, data: HadithBookData, hadith: HadithBookData.Hadith)] = []
            for hit in hits {
                guard let entry = books.first(where: { $0.0.slug == hit.slug }), entry.1.hadiths.indices.contains(hit.row) else { continue }
                found.append((entry.0, entry.1, entry.1.hadiths[hit.row]))
            }
            await prewarmHadithText(found.map { ($0.data, $0.hadith.row) })
            var told: [Set<String>] = []
            var rank = 0
            var leadReference: String?
            let scores = Dictionary(hits.map { ("\($0.slug)|\($0.row)", $0.score) }, uniquingKeysWith: { first, _ in first })
            for entry in found where rank < hadithLimit {
                guard let source = AskAISourceFactory.hadith(book: entry.book, data: entry.data, hadith: entry.hadith,
                                                             maxCharacters: budget.sourceCharacters + 100) else { continue }
                let words = Set(AskAIWords.stems(source.text))
                if told.contains(where: { AskAIWords.overlap($0, words) >= 0.6 }) { continue }
                told.append(words)
                if rank == 0, let lead = hits.first, lead.isConfident, lead.slug == entry.book.slug, lead.row == entry.hadith.row {
                    describedLeads.append(source)
                    leadReference = source.reference
                } else if rank == 1, let leadReference, let lead = hits.first,
                          (scores["\(entry.book.slug)|\(entry.hadith.row)"] ?? 0) >= lead.score * Self.closeSecondShare {
                    describedSeconds[leadReference] = source
                }
                pool.add(source, lane: .hadithDescribed, rank: rank)
                rank += 1
            }
        }
        if Task.isCancelled { return outcome }

        var topicFound: [(rank: Int, book: HadithCatalogBook, data: HadithBookData, hadith: HadithBookData.Hadith)] = []
        for (rank, entry) in (await topicHadiths).enumerated() where !nameOnly {
            let parts = entry.citationParts
            guard let book = HadithCatalogBook.bySlug[entry.slug], let data = store.book(book),
                  let hadith = data.hadith(referenced: parts.number, suffix: parts.suffix) else { continue }
            topicFound.append((rank, book, data, hadith))
        }
        await prewarmHadithText(topicFound.map { ($0.data, $0.hadith.row) })
        for entry in topicFound {
            guard let source = AskAISourceFactory.hadith(book: entry.book, data: entry.data, hadith: entry.hadith,
                                                         maxCharacters: budget.sourceCharacters + 100) else { continue }
            pool.add(source, lane: .hadithTopics, rank: entry.rank)
        }
        #endif
        // Lanes: the Theme Atlas. The question's subject, found among the labels the app already
        // ships and the themes written by hand, opened wide: its key evidence, best first, outranks
        // every lane that only scores words. When the app is not sure of the subject by its words,
        // the lanes open the one theme the model filed the question under (`AskAIThemeResolver`), a
        // little more quietly; with neither they stay quiet (a wrong shelf's passages are worse
        // than none), as they do for an Arabic question (the labels are English).
        var themeLabels: [String: String] = [:]
        if usesThemes {
            let reading = themesRead
            let resolution = reading.resolution
            var opened = resolution
            var themeScale = 1.0
            if let shelf = reading.pick?.shelf {
                opened = atlas.resolution(opening: shelf)
                themeScale = AskAIThemeResolver.pickedWeight
            }
            opened.lead = reading.lead
            outcome.themeResolution = opened
            if opened.isConfident {
                let found = atlas.candidates(for: opened, verses: 8, narrations: 8)
                func label(_ shelf: Int) -> String {
                    let title = AskAISource.clip(atlas.title(of: shelf), to: 90)
                    guard !title.isEmpty, let entry = atlas.shelf(shelf) else { return "" }
                    switch entry.kind {
                    case .chapter:
                        // The heading is the chapter's in the book (Sahih Muslim's are an-Nawawi's),
                        // never the compiler's own statement.
                        return "Under the chapter heading: " + title
                    case .kitab: return ""
                    default: return "Theme: " + title
                    }
                }
                #if HAS_QURAN
                if wantsQuran {
                    for (rank, candidate) in found.verses.enumerated() {
                        guard case .verse(let surah, let ayah) = candidate.passage,
                              var source = AskAISourceFactory.ayah(surah: surah, ayah: ayah, quranData: quranData,
                                                                   maxCharacters: budget.sourceCharacters) else { continue }
                        source.focusStart = candidate.start
                        pool.add(source, lane: .quranThemes, rank: rank, scale: themeScale)
                        themeLabels[source.reference] = label(candidate.shelf)
                    }
                }
                #endif
                #if HAS_HADITH
                if wantsHadith {
                    var themed: [(rank: Int, shelf: Int, start: String?, book: HadithCatalogBook, data: HadithBookData, hadith: HadithBookData.Hadith)] = []
                    for (rank, candidate) in found.narrations.enumerated() {
                        guard case .narration(let slug, let row) = candidate.passage,
                              let book = HadithCatalogBook.bySlug[slug], let data = await store.openOffMain(book),
                              data.hadiths.indices.contains(row) else { continue }
                        themed.append((rank, candidate.shelf, candidate.start, book, data, data.hadiths[row]))
                    }
                    await prewarmHadithText(themed.map { ($0.data, $0.hadith.row) })
                    for entry in themed {
                        guard var source = AskAISourceFactory.hadith(book: entry.book, data: entry.data, hadith: entry.hadith,
                                                                     maxCharacters: budget.sourceCharacters + 100) else { continue }
                        source.focusStart = entry.start
                        pool.add(source, lane: .hadithThemes, rank: entry.rank, scale: themeScale)
                        themeLabels[source.reference] = label(entry.shelf)
                    }
                }
                #endif
            }
        }
        #if HAS_QURAN
        // The Quran topics' first few verses, by the topic's name: what there was before the Atlas,
        // kept for every turn the Atlas gave no verse (no theme opened, only a hadith chapter's
        // heading matched, no pack in the build). Where it did, it opened the same topics, ranked.
        if (pool.counts[.quranThemes] ?? 0) == 0 {
            for (rank, ref) in (await topicAyahs).enumerated() {
                if let source = AskAISourceFactory.ayah(surah: ref.surah, ayah: ref.ayah, quranData: quranData,
                                                        maxCharacters: budget.sourceCharacters) {
                    pool.add(source, lane: .quranTopics, rank: rank)
                }
            }
        } else {
            _ = await topicAyahs
        }
        #endif
        for (rank, hit) in (await articleHits).enumerated() {
            // A how-to wants the article's steps, whichever section scored the words, and the
            // steps get a subject's room: they ARE the answer. Otherwise a section whose HEADING
            // carries a question word ("What breaks wudhu") beats the section that merely scored.
            let steps = question.intent == .howTo ? stepSection(of: hit.article) : nil
            let headed = steps == nil ? headingSection(of: hit.article, for: question) : nil
            pool.add(AskAISourceFactory.article(hit.article, section: steps ?? headed ?? hit.section,
                                                maxCharacters: steps != nil ? budget.subjectCharacters : budget.sourceCharacters + 200),
                     lane: .articles, rank: rank)
        }
        // Lane: the libraries' pages. A question that names the library ("the sunnah of ...", "a
        // prophecy") or carries a page's title words has that page lead the lane by more than its bare
        // rank gives: the Sunnah library's own page on waking up is the answer to "what is the sunnah
        // when waking up", where before the chat had only a weak hadith that mentions the word.
        if wantsLibrary {
            // The question's own words: "sunnah" and "letter" are stop words, gone from `contentWords`.
            let asked = AskAILibrary.shelvesNamed(in: question.raw.lowercased()
                .components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty })
            let titleWords = question.contentWords.filter { $0.count >= 4 }
            for (rank, hit) in (await libraryHits).enumerated() {
                var boost = 0.0
                if let shelf = AskAILibrary.shelf(of: hit.article.id), asked.contains(shelf) { boost += [1.4, 0.7, 0.35][min(rank, 2)] }
                boost += min(1.0, Double(titleWords.filter { hit.article.foldedTitle.contains($0) }.count) * 0.4)
                let section = (question.intent == .howTo ? stepSection(of: hit.article) : nil)
                    ?? headingSection(of: hit.article, for: question) ?? hit.section
                pool.add(AskAILibrary.source(hit.article, section: section, maxCharacters: budget.sourceCharacters + 200),
                         lane: .library, rank: rank, boost: boost)
            }
            // A letter written on its own ("how is ض said?") is its page: one character is under
            // what the search reads.
            if let letter = await AskAILibrary.letterPage(asked: question.raw), let section = letter.sections.first {
                pool.add(AskAILibrary.source(letter, section: section, maxCharacters: budget.sourceCharacters),
                         lane: .library, rank: 0, boost: 2)
            }
        }
        #if HAS_HADITH
        for (rank, source) in (await encyclopediaHits).enumerated() { pool.add(source, lane: .encyclopedia, rank: rank) }
        #endif
        if let focus {
            for (rank, section) in focusSections(of: focus, for: question, limit: 3).enumerated() {
                pool.add(AskAISourceFactory.article(focus, section: section, maxCharacters: budget.sourceCharacters + 200),
                         lane: .focus, rank: rank)
            }
        }
        // A follow-up about an article the previous answer used ("how much is it?" after zakat):
        // the section of THAT article that answers the new words, which a fresh search across all
        // the articles scores too low to surface.
        if question.isFollowUp {
            // The ARTICLES the previous answer cited (not its first three sources of any kind, which
            // skipped the zakat guide behind two hadiths and a verse).
            let citedArticles = carriedCited.filter { if case .article = $0.kind { return true } else { return false } }
            for source in citedArticles.prefix(3) {
                guard case .article(let id, let heading) = source.kind,
                      let article = IslamArticles.all.first(where: { $0.id == id }) else { continue }
                for (rank, hit) in bestSections(of: article, for: question, excludingHeading: heading, limit: 2).enumerated() {
                    // A section whose heading answers the question's shape ("3. Calculate 2.5%" for
                    // "how much") is the answer: it must not be cut by a near-namesake guide.
                    let boost = hit.headingAnswersShape ? 1.2 : (rank == 0 ? 0.4 : 0.2)
                    pool.add(AskAISourceFactory.article(article, section: hit.section, maxCharacters: budget.sourceCharacters + 200),
                             lane: .articles, rank: rank, boost: boost)
                }
            }
        }
        if Task.isCancelled { return outcome }

        // Lanes with small, in-memory data.
        for (rank, source) in nameSources(for: question, limit: scope == .duas ? 4 : 2).enumerated() { pool.add(source, lane: .names, rank: rank) }
        if scope == .duas || question.intent == .dua
            || question.contentWords.contains(where: { ["dua", "duas", "dhikr", "adhkar", "supplication"].contains($0) }) {
            // Hisn al-Muslim parses from its xz pack on first use: off the main actor.
            let hisn = HisnDuasStore.shared.libraryIfLoaded == nil
                ? await Task.detached(priority: .userInitiated) { HisnDuasStore.shared.loaded() }.value
                : HisnDuasStore.shared.libraryIfLoaded
            for (rank, source) in duaSources(for: question, limit: scope == .duas ? 8 : 4, hisn: hisn).enumerated() { pool.add(source, lane: .duas, rank: rank) }
        }
        if question.mentionsApp {
            for (rank, source) in settingSources(for: question, limit: 2).enumerated() { pool.add(source, lane: .settings, rank: rank) }
            #if HAS_TIPS
            for (rank, source) in tipSources(for: question, limit: 2).enumerated() { pool.add(source, lane: .tips, rank: rank) }
            #endif
        }
        #if HAS_ADHAN
        if question.intent != .prayerTimes, mentionsTodaysPrayer(question), let prayer = AskAISourceFactory.prayerTimes(asking: question.raw) {
            pool.add(prayer, lane: .prayer, rank: 0)
        }
        #endif
        _ = (semantic, engine, semanticQuery, nameOnly, wantsQuran, wantsHadith, narrowed)

        outcome.laneCounts = pool.counts
        // "The verse about ..." is answered by a verse and "the hadith about ..." by a hadith: the
        // candidates are all of the library asked of, with no share kept for the others.
        let oneLibrary = question.findsPassage && question.leansQuran != question.leansHadith
        (outcome.sources, outcome.ranking) = pool.select(limit: budget.limit, capped: !oneLibrary)
        // The passage found: what a described-passage lane is confident the description means
        // leads the turn, whatever the other lanes ranked above it (they score the typed words:
        // "wives" and "garments" both stand in 33:59, and it led 2:187, "your spouses are a garment
        // for you"). A verse is read with the one beside it when that one shares the description,
        // or when the verse stops mid-sentence ("And when the girl buried alive is asked" is 81:8;
        // "for what sin she was killed" is 81:9), the two in the Quran's order.
        if question.findsPassage, !describedLeads.isEmpty {
            func position(_ source: AskAISource) -> Int {
                outcome.sources.firstIndex(where: { $0.reference == source.reference }) ?? Int.max
            }
            var leads = describedLeads
            if oneLibrary { leads = leads.filter { $0.kind.isAyah == question.leansQuran } }
            if let lead = leads.min(by: { position($0) < position($1) }) {
                outcome.sources.removeAll { $0.reference == lead.reference }
                outcome.sources.insert(lead, at: 0)
                outcome.passageSources = 1
                #if HAS_QURAN
                if case .ayah(let surah, let ayah) = lead.kind {
                    // A short ayah with no full stop is a clause of a sentence the next ayah ends.
                    let text = lead.text.trimmingCharacters(in: .whitespacesAndNewlines)
                    let fragment = text.count < 70 && !(text.last.map { ".!?\u{201D}\"')".contains($0) } ?? true)
                    if let beside = describedPartner ?? (fragment ? ayah + 1 : nil) {
                        let reference = "\(surah):\(beside)"
                        let partner = outcome.sources.first(where: { $0.reference == reference })
                            ?? AskAISourceFactory.ayah(surah: surah, ayah: beside, quranData: quranData, maxCharacters: budget.sourceCharacters)
                        if let partner {
                            outcome.sources.removeAll { $0.reference == reference }
                            outcome.sources.insert(partner, at: beside < ayah ? 0 : 1)
                            outcome.passageSources = 2
                        }
                    }
                }
                #endif
                // A second match the search could not tell from the first follows it, to be quoted.
                if let second = describedSeconds[lead.reference],
                   !outcome.sources.prefix(outcome.passageSources).contains(where: { $0.reference == second.reference }) {
                    outcome.sources.removeAll { $0.reference == second.reference }
                    outcome.sources.insert(second, at: outcome.passageSources)
                    outcome.hasCloseSecond = true
                }
                if outcome.sources.count > budget.limit { outcome.sources.removeLast(outcome.sources.count - budget.limit) }
            }
        }
        // A long source is clipped around the sentence that matched, not from its opening; a
        // subject is the whole point of the question, so it keeps its opening. A passage the Atlas
        // brought says which shelf it came from (the theme, or the chapter heading in its book).
        let focus = question.searchTerms
        outcome.sources = outcome.sources.map { source in
            var focused = source
            if let shelf = themeLabels[source.reference], !shelf.isEmpty, !focused.provenance.contains(shelf) {
                focused.provenance.append(shelf)
            }
            guard !source.isSubject else { return focused }
            focused.focusTerms = focus
            return focused
        }
        // The verses and hadiths that lead the turn are read with what else the app holds on them:
        // the other translation, the tafsir, the readings, the explanation, the other narrations.
        outcome.sources = await AskAIDepth.attach(to: outcome.sources, question: question, budget: budget)
        outcome.elapsed = CFAbsoluteTimeGetCurrent() - started
        return outcome
    }

    /// A hand-written theme is the question's own from this share of the best label's score.
    private static let closeThemeShare = 0.8

    /// A second passage is "nearly as close" from this share of the first one's score.
    private static let closeSecondShare = 0.8

    // MARK: - Fusion

    /// What the Theme Atlas makes of a question: its own reading by the words, and when that is
    /// not sure of the subject, what the on-device model's pick came to (nil when it was not asked).
    struct ThemeReading: Sendable {
        var resolution = ThemeAtlas.Resolution()
        var pick: AskAIThemeResolver.Pick?
        /// The sections of the theme opened that answer a specific question, and how long that took.
        var lead: ThemeAtlas.Lead?
        var leadSeconds = 0.0
        /// The hand-written theme the question opened, by its own words or the model's filing.
        var opened: Int?
    }

    /// The best hand-written theme of a sure reading, when it is about as close as the best label.
    /// "The expiation for breaking an oath" is surely under the books' chapters on oaths, and the
    /// written theme next in line was the broken fast's: the model files such a question too.
    private static func writtenTheme(in resolution: ThemeAtlas.Resolution) -> Int? {
        guard resolution.isConfident, let best = resolution.matches.first?.score else { return nil }
        return resolution.matches.first { ThemeAtlas.shared.shelf($0.shelf)?.kind == .authored && $0.score >= closeThemeShare * best }?.shelf
    }

    private static func themeReading(of text: String, resolution: ThemeAtlas.Resolution, question: AskAIQuestion, scope: AskAIScope,
                                     asksModel: Bool) async -> ThemeReading {
        var reading = ThemeReading()
        reading.resolution = resolution
        let written = writtenTheme(in: resolution)
        if written == nil, asksModel, !Task.isCancelled {
            reading.pick = await AskAIThemeResolver.pick(for: text)
        }
        // The theme opened, and unless the question is about all of it, the sections that answer it.
        let opened = reading.pick?.shelf ?? written
        reading.opened = opened
        if asksModel, let opened, !Task.isCancelled,
           AskAIThemeReader.wholeTheme(of: question, resolution: reading.resolution, scope: scope) == nil {
            let started = CFAbsoluteTimeGetCurrent()
            let facets = await AskAIThemeResolver.sections(of: opened, for: text)
            reading.leadSeconds = CFAbsoluteTimeGetCurrent() - started
            if !facets.isEmpty { reading.lead = ThemeAtlas.Lead(shelf: opened, facets: facets) }
        }
        return reading
    }

    private struct Pool {
        let weights: [Lane: Double]
        /// The reader's chosen library: a source outside it never enters.
        let scope: AskAIScope
        private var scores: [String: Double] = [:]
        private var sources: [String: AskAISource] = [:]
        private var order: [String] = []
        private(set) var counts: [Lane: Int] = [:]

        init(weights: [Lane: Double], scope: AskAIScope = .everything) {
            self.weights = weights
            self.scope = scope
        }

        mutating func add(_ source: AskAISource, lane: Lane, rank: Int, boost: Double = 0, scale: Double = 1) {
            guard scope.admits(source.kind) else { return }
            let weight = (weights[lane] ?? 0) * scale
            guard weight > 0 else { return }
            counts[lane, default: 0] += 1
            let key = source.reference
            scores[key, default: 0] += weight / Double(2 + rank) + boost
            if var existing = sources[key] {
                // A source found by several lanes keeps its richest form and its marks.
                if source.isSubject { existing.isSubject = true }
                if source.wasQuotedBefore { existing.wasQuotedBefore = true }
                if source.maxCharacters > existing.maxCharacters { existing.maxCharacters = source.maxCharacters }
                if existing.focusStart == nil { existing.focusStart = source.focusStart }
                sources[key] = existing
            } else {
                sources[key] = source
                order.append(key)
            }
        }

        /// Best first, subjects always leading, with a diversity cap: no family takes more than
        /// three fifths of the budget while another family still has candidates.
        func select(limit: Int, capped: Bool = true) -> ([AskAISource], [(reference: String, score: Double)]) {
            let ranked = order.map { ($0, scores[$0] ?? 0) }
                .sorted { a, b in
                    let sa = sources[a.0]?.isSubject ?? false, sb = sources[b.0]?.isSubject ?? false
                    if sa != sb { return sa }
                    return a.1 > b.1
                }
            let cap = capped ? max(2, Int((Double(limit) * 0.6).rounded(.up))) : limit
            var perFamily: [AskAISource.Family: Int] = [:]
            var chosen: [AskAISource] = []
            var skipped: [AskAISource] = []
            for (key, _) in ranked where chosen.count < limit {
                guard let source = sources[key] else { continue }
                if source.isSubject || (perFamily[source.family] ?? 0) < cap {
                    chosen.append(source)
                    perFamily[source.family, default: 0] += 1
                } else {
                    skipped.append(source)
                }
            }
            // Room left (the other families ran dry): the capped family's best fill it.
            for source in skipped where chosen.count < limit { chosen.append(source) }
            return (chosen, ranked.map { (reference: $0.0, score: $0.1) })
        }
    }

    // MARK: - Query shaping

    /// The meaning lanes score the mean over query words, so "what does the Quran say about"
    /// dilutes the topic: the semantic query is the content words with a few synonyms.
    private static func semanticQueryText(for question: AskAIQuestion) -> String {
        let terms = Array(question.searchTerms.prefix(question.contentWords.count + 3))
        return terms.isEmpty ? question.searchText : terms.joined(separator: " ")
    }

    /// The ranked keyword and article searches match words independently and score where they
    /// land, so they get the content words, their synonyms and the phrase hints, up to eight.
    private static func keywordQueryText(for question: AskAIQuestion) -> String {
        let terms = Array(question.searchTerms.prefix(8))
        return terms.isEmpty ? question.searchText : terms.joined(separator: " ")
    }

    #if HAS_ADHAN
    typealias PreviousPrayer = AskAIPrayerRequest?
    #else
    typealias PreviousPrayer = Never?
    #endif

    /// Whether a non-clock question still names today's schedule ("did I miss asr", "how many
    /// rakahs is dhuhr" without a clock word): a named prayer with prayer-general words.
    private static func mentionsTodaysPrayer(_ question: AskAIQuestion) -> Bool {
        let words = Set(AskAILexicon.fold(question.raw).split(separator: " ").map(String.init))
        return !words.isDisjoint(with: AskAILexicon.prayerNames) && !words.isDisjoint(with: AskAILexicon.clockWords)
    }

    #if HAS_QURAN
    private static func waitUntilVerseIndexReady(_ quranData: QuranData, timeout: TimeInterval) async {
        let deadline = CFAbsoluteTimeGetCurrent() + timeout
        while !quranData.isVerseSearchReady, CFAbsoluteTimeGetCurrent() < deadline, !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }
    #endif

    // MARK: - Lane: what the question names

    private static let ayahReferenceRegex = try! NSRegularExpression(pattern: #"(?<![\d:])(\d{1,3})\s*:\s*(\d{1,3})(?![\d:])"#)
    /// "surah al-kahf", "Surat Yusuf", "chapter 18", "sura al baqarah" - the name (one or two words)
    /// or number after the word. Case-insensitive; apostrophes bind.
    private static let surahMentionRegex = try! NSRegularExpression(
        pattern: #"(?i)\b(?:surah|surat|soorah|sura|chapter)\s+([\p{L}'’\-]+|\d{1,3}\b)(?:\s+([\p{L}'’\-]+))?"#)
    private static let ayahMentionRegex = try! NSRegularExpression(pattern: #"(?i)\b(?:ayah|ayat|aya|verse)\s+(\d{1,3})\b"#)
    /// Household names for specific verses that no regex catches.
    private static let namedAyahs: [(names: [String], surah: Int, ayah: Int)] = [
        (["ayat al-kursi", "ayatul kursi", "ayat ul kursi", "ayat al kursi", "ayatul-kursi", "ayat alkursi", "ayatul-kursi",
          "throne verse", "verse of the throne"], 2, 255),
        (["verse of light", "ayat an-nur", "ayat al-nur", "ayat an nur", "light verse"], 24, 35),
        (["verse of the sword", "sword verse"], 9, 5),
        (["verse of debt", "debt verse", "longest verse"], 2, 282),
    ]

    /// Words that are also surah names but almost always mean the ordinary word ("light", "the
    /// cow" never come up here, but "muhammad", "yusuf", "maryam" name people): a bare person's
    /// name adds the surah as SUPPORT, not as the subject, unless the question says "surah".
    private static let surahWordStop: Set<String> = [
        "the", "and", "for", "with", "from", "that", "this", "what", "when", "where", "which", "about", "does", "mean",
        "time", "light", "cow", "women", "table", "cattle", "spoils", "thunder", "bee", "cave", "poets", "ants", "spider",
        "smoke", "star", "moon", "iron", "pen", "jinn", "dawn", "sun", "night", "morning", "fig", "clot", "elephant",
        "quraysh", "people", "men", "man", "help", "rome", "story", "stories", "ranks", "friday", "mutual", "divorce",
        "prohibition", "kingdom", "reality", "ways", "resurrection", "human", "news", "overwhelming", "city", "town",
        "declaration", "clear", "evidence", "earthquake", "chargers", "calamity", "competition", "afternoon", "slanderer",
        "kindness", "abundance", "disbelievers", "victory", "flame", "sincerity", "daybreak", "mankind", "opening", "family",
        "repentance", "prophets", "believers", "criterion", "wise", "creator", "groups", "forgiver", "consultation",
        "ornaments", "crouching", "dunes", "chambers", "scatterer", "mount", "beneficent", "event", "gathering", "exile",
        "examined", "ranks", "hypocrites", "loss", "sovereignty", "ascending", "wrapped", "cloaked", "tidings", "frowned",
        "splitting", "cleaving", "sky", "traveller", "most", "high", "morning", "brightness", "relief", "consolation",
        // "Hadith about ..." is the reader asking for a narration, not Al-Ghashiyah by its opening
        // words (2026-11-25: Surah 88 rode along with every question that began that way).
        "hadith", "hadiths", "hadeeth", "verse", "verses", "ayah", "ayat", "narration",
    ]

    private static func subjectSources(for question: AskAIQuestion, budget: Budget) async -> (subjects: [AskAISource], support: [AskAISource]) {
        var out: [AskAISource] = []
        var support: [AskAISource] = []
        var seen = Set<String>()
        // A time of day ("I prayed isha at 11:30") is not Hud 11:30: the times are blanked first.
        let text = AskAILexicon.maskingClockTimes(question.raw)
        #if HAS_QURAN
        let quranData = QuranData.shared
        let ns = text as NSString
        let whole = NSRange(location: 0, length: ns.length)
        var ayahs: [(surah: Int, ayah: Int)] = []
        var surahs: [(id: Int, subject: Bool)] = []

        // "Bukhari 1:4" is a chapter and a hadith in it, not al-Fatihah 1:4.
        #if HAS_HADITH
        var hadithPlace = hadithReference(in: text).flatMap { named in named.chapter.map { ($0, named.hadith) } }
        #else
        var hadithPlace: (Int, Int)?
        #endif
        for match in ayahReferenceRegex.matches(in: text, range: whole) {
            if let place = hadithPlace, Int(ns.substring(with: match.range(at: 1))) == place.0,
               Int(ns.substring(with: match.range(at: 2))) == place.1 {
                hadithPlace = nil
                continue
            }
            guard let surahID = Int(ns.substring(with: match.range(at: 1))),
                  let ayahID = Int(ns.substring(with: match.range(at: 2))),
                  quranData.ayah(surah: surahID, ayah: ayahID) != nil else { continue }
            ayahs.append((surahID, ayahID))
        }
        let lowered = AskAILexicon.fold(text)
        for named in namedAyahs where named.names.contains(where: { lowered.contains(AskAILexicon.fold($0)) }) {
            ayahs.append((named.surah, named.ayah))
        }
        for match in surahMentionRegex.matches(in: text, range: whole) {
            let first = ns.substring(with: match.range(at: 1))
            let second = match.range(at: 2).location != NSNotFound ? ns.substring(with: match.range(at: 2)) : nil
            var resolved: Surah?
            if let second { resolved = quranData.resolveSurahIdentifier(first + " " + second) }
            if resolved == nil { resolved = quranData.resolveSurahIdentifier(first) }
            guard let surah = resolved else { continue }
            // "surah al-kahf ayah 10" names the ayah; "surah al-kahf" alone names the surah.
            if let ayahMatch = ayahMentionRegex.firstMatch(in: text, range: whole),
               let ayahID = Int(ns.substring(with: ayahMatch.range(at: 1))),
               quranData.ayah(surah: surah.id, ayah: ayahID) != nil {
                ayahs.append((surah.id, ayahID))
            } else {
                surahs.append((surah.id, true))
            }
        }
        // A surah named WITHOUT the word: "what is al-kahf about", "explain yaseen", "tell me about
        // yusuf". Only an exact spelling of one surah's name counts, never a substring; a person's
        // name adds the surah as support, so the prophet's own article can still lead.
        // Not while a passage is being described: its words are the description's ("the bird that
        // told Solomon about a queen" is not a question about Surah An-Naml by name).
        if surahs.isEmpty, !question.isArabic, !question.findsPassage {
            let described = QuranDescribedSearch.builtIndex
            let words = lowered.split(separator: " ").map(String.init)
            for (index, word) in words.enumerated() where word.count >= 3 && !surahWordStop.contains(word) && !AskAILexicon.stopWords.contains(word) {
                var candidates = [word]
                if index + 1 < words.count { candidates.insert(word + " " + words[index + 1], at: 0) }
                for candidate in candidates {
                    // Whole-key matches only: the looser tier read "wudu" as Ad-Duhaa.
                    let matches = SurahSpelling.matches(candidate, in: quranData.quran, wholeKeyOnly: true)
                    if matches.count == 1, let surah = matches.first {
                        // An ordinary English word is not a surah by its consonants: the spelling
                        // fold read "road" as Ar-Ra'd, "water" as Wat-Tur and "man" as Al-Mani'ah
                        // (2026-11-25, one of them riding along with most questions). A word the
                        // translations use counts only when it IS the surah's name.
                        if let described, candidate.split(separator: " ").allSatisfy({ described.knows(String($0)) }),
                           !isName(candidate, of: surah) { continue }
                        let saysSurah = question.leansQuran
                        if !surahs.contains(where: { $0.id == surah.id }) { surahs.append((surah.id, saysSurah)) }
                        break
                    }
                }
                if !surahs.isEmpty { break }
            }
        }

        for (surahID, ayahID) in ayahs.prefix(2) {
            let reference = "\(surahID):\(ayahID)"
            guard seen.insert(reference).inserted,
                  let source = AskAISourceFactory.ayah(surah: surahID, ayah: ayahID, quranData: quranData,
                                                       isSubject: true, maxCharacters: budget.sourceCharacters + 200) else { continue }
            out.append(source)
            if let tafsir = AskAISourceFactory.tafsir(surah: surahID, ayah: ayahID, quranData: quranData,
                                                      maxCharacters: budget.subjectCharacters) {
                out.append(tafsir)
            }
        }
        for entry in surahs.prefix(1) {
            if let source = AskAISourceFactory.surah(entry.id, quranData: quranData, isSubject: entry.subject,
                                                     maxCharacters: entry.subject ? budget.subjectCharacters : budget.sourceCharacters + 300),
               seen.insert(source.reference).inserted {
                if entry.subject { out.append(source) } else { support.append(source) }
            }
        }
        #endif

        #if HAS_HADITH
        // A hadith by number: "bukhari 6114", "sahih muslim 8a", "nawawi 40 hadith 1", and the same
        // inside a sentence ("Explain Bukhari 1").
        if let reference = hadithReference(in: text), let data = HadithStore.shared.book(reference.book) {
            let hadith: HadithBookData.Hadith? = reference.chapter.map { data.hadith(chapterPosition: $0, position: reference.hadith) }
                ?? data.hadith(referenced: reference.hadith, suffix: reference.suffix, introduction: reference.introduction)
            if let hadith { await prewarmHadithText([(data, hadith.row)]) }
            if let hadith, let source = AskAISourceFactory.hadith(book: reference.book, data: data, hadith: hadith,
                                                                  maxCharacters: budget.subjectCharacters, isSubject: true),
               seen.insert(source.reference).inserted {
                out.append(source)
            }
        }
        #endif

        // A Name of Allah spelled as the app spells it ("al-wadud", "ar-rahman"): the subject. The
        // looser spelling fold stays for the names LANE; as a subject it read "al-fatiha" as Al-Fattah.
        for name in typedNames(in: question).prefix(1) {
            let source = AskAISourceFactory.name(name, isSubject: true)
            if seen.insert(source.reference).inserted { out.append(source) }
        }
        return (out, support)
    }

    #if HAS_QURAN
    private static let nameArticlesAndThe: Set<String> = ["al", "ar", "as", "an", "ad", "at", "ash", "az", "adh", "ath", "the"]

    /// Whether `candidate` is the surah's own name as the app writes it, in transliteration or in
    /// English, the article aside ("yusuf", "the cave", "maryam").
    private static func isName(_ candidate: String, of surah: Surah) -> Bool {
        func bare(_ text: String) -> String {
            var words = AskAILexicon.fold(text).split(separator: " ").map(String.init)
            if let first = words.first, words.count > 1, nameArticlesAndThe.contains(first) { words.removeFirst() }
            return words.joined(separator: " ")
        }
        let asked = bare(candidate)
        return !asked.isEmpty && (asked == bare(surah.nameTransliteration) || asked == bare(surah.nameEnglish))
    }
    #endif

    #if HAS_HADITH
    /// The hadith a question names by collection and number. `HadithReferenceParser` reads a whole
    /// search field ("bukhari 6114"), so a sentence around the reference defeated it: "Explain
    /// Bukhari 1" named no subject, and the turn opened on Bukhari 4485 with Bukhari 1 second among
    /// eight guesses. The question is tried whole first, then as the few words that END at each
    /// number ("Bukhari 1", "Sahih Muslim 2564a", "Abu Dawud 3:12"), longest first: the words right
    /// before the number must name exactly one collection, so "pray 5 times" names none. The
    /// intent reads it too (`AskAIQuestion.classify`): a question that names a hadith is a reference.
    nonisolated static func hadithReference(in text: String) -> HadithReferenceParser.Reference? {
        if let whole = HadithReferenceParser.parse(text) { return whole }
        let edges = CharacterSet(charactersIn: "?!.,;()[]\"\u{201C}\u{201D}")
        let words = text.split(whereSeparator: { $0.isWhitespace })
            .map { String($0).trimmingCharacters(in: edges) }
            .filter { !$0.isEmpty }
        for (index, word) in words.enumerated() where index > 0 && word.first?.isNumber == true {
            for count in stride(from: min(4, index), through: 1, by: -1) {
                let candidate = words[(index - count)...index].joined(separator: " ")
                if let reference = HadithReferenceParser.parse(candidate) { return reference }
            }
        }
        return nil
    }
    #endif

    private static let nameArticles: Set<String> = ["al", "ar", "as", "an", "ad", "at", "ash", "az", "adh", "ath"]
    /// Words that say the question is about a Name: "the name salam", "asma ul husna". Not "asma"
    /// alone: it is a woman's name too (Asma bint Abi Bakr was sent to the 99 Names overview).
    private static let nameCues: Set<String> = ["name", "names", "husna", "asmaul", "attribute", "attributes"]

    /// Names whose transliteration (article dropped) is a word of the question, exactly as folded,
    /// AND written the way a Name is meant: with its article ("as-salam", "al wali", "assalam") or
    /// beside a Names cue ("what does the name wali mean"). Bare, the word is usually the ordinary
    /// one: "how should I reply to salam" made As-Salam the subject and skipped every hadith lane,
    /// "what is a wali" was told to explain a Name (salam, mumin, malik, wali, haqq, karim).
    private static func typedNames(in question: AskAIQuestion) -> [NameOfAllah] {
        let names = NamesViewModel.shared.namesOfAllah
        guard !names.isEmpty, !question.isArabic else { return [] }
        // Read with single vowels on both sides: "al-wadood" and "al-wadud" both name Al-Wadūd.
        let folded = AskAILexicon.fold(question.raw)
        let allWords = folded.split(separator: " ").map(String.init)
        let words = Set(allWords.filter { $0.count >= 4 }.map(singleVowels))
        guard !words.isEmpty else { return [] }
        let cued = !Set(allWords).isDisjoint(with: nameCues)
        let padded = " " + singleVowels(folded) + " "
        return names.filter { name in
            var parts = AskAILexicon.fold(name.transliteration).split(separator: " ").map(String.init)
            var article: String?
            if let first = parts.first, nameArticles.contains(first) { article = first; parts.removeFirst() }
            let key = singleVowels(parts.joined(separator: " "))
            guard key.count >= 3, words.contains(key) else { return false }
            if cued { return true }
            guard let article else { return false }
            return padded.contains(" \(article) \(key) ") || padded.contains(" \(article)\(key) ")
        }
    }

    // MARK: - Warm-up

    /// Readies the indexes a first question needs (the verse index, the Quran vectors, the hadith
    /// vectors from disk), so the first answer does not also pay for them. The chat calls this on
    /// appear; every step no-ops once done.
    static func prewarm() {
        AskAILibrary.prewarm()
        Task { @MainActor in
            #if HAS_QURAN
            let quranData = QuranData.shared
            await quranData.waitUntilCoreLoaded()
            quranData.ensureVerseSearchIndex(priority: .utility)
            QuranDescribedSearch.prewarm(quranData: quranData)
            #endif
            guard SemanticSearchEngine.isSupported else { return }
            let engine = SemanticSearchEngine.shared
            #if HAS_QURAN
            QuranSemanticCorpus.prepare(quranData: quranData, engine: engine)
            #endif
            #if HAS_HADITH
            _ = await HadithSemanticCorpus.probeDisk(engine: engine)
            #endif
            _ = engine
        }
        // What a verse or a hadith is read with (AskAIDepth.swift): the readings table parses from
        // its pack and the explanations and parallel narrations open theirs, off the main thread.
        DispatchQueue.global(qos: .utility).async {
            #if HAS_QURAN
            if QiraatVariantsStore.isBundled { QiraatVariantsStore.shared.prewarm() }
            #endif
            #if HAS_HADITH
            // The encyclopedia's English index, for its lane (`AskAILibrary.encyclopediaSources`).
            let started = CFAbsoluteTimeGetCurrent()
            _ = HadeethEncStore.shared.ranked(words: ["intention"], limit: 1)
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-askAILog") {
                print(String(format: "askai: encyclopedia index in %.0f ms", (CFAbsoluteTimeGetCurrent() - started) * 1000))
            }
            #else
            _ = started
            #endif
            _ = HadithExplanationStore.shared.pack
            _ = SimilarHadithsStore.shared.pack
            #endif
        }
    }

    /// The section of a how-to article that carries its steps, if it has one.
    private static func stepSection(of article: IslamArticle) -> IslamArticle.Section? {
        article.sections.first { section in
            let heading = AskAILexicon.fold(section.heading)
            return heading.contains("step") || heading.hasPrefix("how to") || heading.contains("the way")
        }
    }

    /// Headings that name no subject ("Summary", "Overview", "In summary").
    private static let genericHeadings: Set<String> = ["summary", "overview", "in summary", "introduction", "conclusion", "sources", "see also"]

    /// A section whose heading carries one of the question's own words or hints ("What breaks
    /// wudhu" for "what breaks wudu"), or nil.
    private static func headingSection(of article: IslamArticle, for question: AskAIQuestion) -> IslamArticle.Section? {
        let terms = question.searchTerms.filter { $0.count >= 4 }
        guard !terms.isEmpty else { return nil }
        var best: (IslamArticle.Section, Int)?
        for section in article.sections {
            let heading = AskAILexicon.fold(section.heading)
            guard !heading.isEmpty, !genericHeadings.contains(heading) else { continue }
            let hits = terms.filter { heading.contains($0) }.count
            if hits > 0, hits > (best?.1 ?? 0) { best = (section, hits) }
        }
        return best?.0
    }

    /// The focused article's sections for this question: the ones its words score in, else the
    /// article's opening sections with text (a "summarize" or "what are the main points" names no
    /// section, and the article's start is where it says what it is about).
    private static func focusSections(of article: IslamArticle, for question: AskAIQuestion, limit: Int) -> [IslamArticle.Section] {
        let scored = bestSections(of: article, for: question, excludingHeading: nil, limit: limit).map(\.section)
        if !scored.isEmpty { return scored }
        return Array(article.sections.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.prefix(limit))
    }

    /// The sections of `article` that best match the question's search terms, other than the one
    /// already carried, best first; empty when no section carries any of them.
    private static func bestSections(of article: IslamArticle, for question: AskAIQuestion, excludingHeading: String?,
                                     limit: Int) -> [(section: IslamArticle.Section, headingAnswersShape: Bool)] {
        let terms = question.searchTerms.filter { $0.count >= 3 }
        guard !terms.isEmpty else { return [] }
        let hints = Set(question.hintTerms)
        var scored: [(IslamArticle.Section, Int, Bool)] = []
        for section in article.sections where section.heading != excludingHeading {
            var score = 0
            var headingHint = false
            let heading = AskAILexicon.fold(section.heading)
            guard !genericHeadings.contains(heading) else { continue }
            for term in terms {
                // A heading that answers the question's SHAPE ("3. Calculate 2.5%" for "how much")
                // outranks a section that merely repeats the topic word many times.
                if heading.contains(term) {
                    if hints.contains(term) { score += 10; headingHint = true } else { score += 4 }
                }
                score += min(hints.contains(term) ? 3 : 2, section.folded.components(separatedBy: term).count - 1)
            }
            if score > 0 { scored.append((section, score, headingHint)) }
        }
        return scored.sorted { $0.1 > $1.1 }.prefix(limit).map { (section: $0.0, headingAnswersShape: $0.2) }
    }

    // MARK: - Lane: key evidence

    /// One piece of the evidence a topic is settled on.
    enum KeyEvidence: Equatable {
        /// A verse. `tafsir` adds Ibn Kathir's commentary on it, for a verse whose bearing on the
        /// topic is in the commentary (31:6 says "the amusement of speech"; in Ibn Kathir, Ibn
        /// Mas'ud swears by Allah that it means singing).
        case ayah(surah: Int, ayah: Int, tafsir: Bool)
        /// A hadith by its collection's slug and its printed number (sunnah.com's).
        case hadith(slug: String, number: Int)
    }

    /// The evidence a topic is settled on, ranked above every search result: the smallest version of
    /// the 2026-11-05 review's recommendation 10 (a topic index). Keyed by the lexicon's canonical
    /// topic, so every word in the topic's lexicon row reaches it ("music", "singing", "instruments").
    ///
    /// Searching cannot find these on its own. No verse says "music", so the Quran lanes handed the
    /// model 2:121 and 6:17, and Bukhari 5590 (the ma'azif hadith) lost to the Eid hadiths on all four
    /// music questions of the 2026-11-16 replay: "Is music haram?" was answered "Music is not outright
    /// forbidden", with Abu Bakr's "musical instruments of Satan" put in the Prophet's mouth. A topic
    /// goes in only with the sources a scholar opens first, each checked in this app's own text.
    ///
    /// A topic's list is also long enough to fill most of the turn's sources: with two entries, the
    /// rest of the slots still went to the meaning search's guesses (6:17, the letter to Caesar), and
    /// Bukhari 949 came in clipped at "Leave them.", which the model read as the Prophet forbidding
    /// the girls' singing. Bukhari 952 is the same Eid report in words that cannot be misread ("There
    /// is an Id for every nation and this is our Id"), and it is the exception every ruling on music
    /// discusses, so it belongs in the list on its own merits.
    static let keyEvidence: [String: [KeyEvidence]] = [
        "music": [
            .hadith(slug: "bukhari", number: 5590),     // people who will make musical instruments lawful
            .ayah(surah: 31, ayah: 6, tafsir: true),    // "the amusement of speech"; Ibn Mas'ud: singing
            .hadith(slug: "ibnmajah", number: 4020),    // instruments and singing girls, the earth swallows them
            .hadith(slug: "bukhari", number: 952),      // the girls on Eid: "this is our Id"
        ],
    ]

    /// The key evidence for the question's topic, as sources, in the table's order.
    private static func keyEvidenceSources(for question: AskAIQuestion, budget: Budget) async -> [AskAISource] {
        guard let topic = AskAILexicon.canonicalTopic(in: question.contentWords),
              let evidence = keyEvidence[topic] else { return [] }
        var out: [AskAISource] = []
        for item in evidence {
            switch item {
            case .ayah(let surah, let ayah, let tafsir):
                #if HAS_QURAN
                let quranData = QuranData.shared
                if let source = AskAISourceFactory.ayah(surah: surah, ayah: ayah, quranData: quranData,
                                                        maxCharacters: budget.sourceCharacters) {
                    out.append(source)
                }
                if tafsir, let source = AskAISourceFactory.tafsir(surah: surah, ayah: ayah, quranData: quranData,
                                                                  maxCharacters: budget.sourceCharacters + 200) {
                    out.append(source)
                }
                #else
                _ = (surah, ayah, tafsir)
                #endif
            case .hadith(let slug, let number):
                #if HAS_HADITH
                guard let book = HadithCatalogBook.bySlug[slug], let data = HadithStore.shared.book(book),
                      let hadith = data.hadith(referenced: number) else { continue }
                await prewarmHadithText([(data, hadith.row)])
                if let source = AskAISourceFactory.hadith(book: book, data: data, hadith: hadith,
                                                          maxCharacters: budget.sourceCharacters + 100) {
                    out.append(source)
                }
                #else
                _ = (slug, number)
                #endif
            }
        }
        return out
    }

    // MARK: - Lane: hadith, ranked over the major collections

    #if HAS_HADITH

    /// The books the ranked hadith lane scores, most authoritative first.
    private static let keywordBookOrder = ["bukhari", "muslim", "nawawi40", "riyad_assalihin", "tirmidhi", "abudawud", "nasai", "ibnmajah"]

    nonisolated private static func rankHadiths(query: String, books: [(HadithCatalogBook, HadithBookData)], limit: Int) -> [(bookIndex: Int, row: Int)] {
        guard !books.isEmpty else { return [] }
        HadithVocabulary.shared.buildIfNeeded(books: books.map(\.1))
        guard !Task.isCancelled, let parsed = HadithRankedSearch.parse(query, vocabulary: HadithVocabulary.shared) else { return [] }
        struct Scored { let bookIndex: Int; let row: Int; let score: Int }
        var strictHits: [Scored] = []
        var relaxedHits: [Scored] = []
        let tokenCount = parsed.tokens.count
        for (index, entry) in books.enumerated() {
            if Task.isCancelled { break }
            for hit in HadithRankedSearch.rank(book: entry.0, data: entry.1, query: parsed) {
                if hit.matched == tokenCount {
                    strictHits.append(Scored(bookIndex: index, row: hit.row, score: hit.score))
                } else if tokenCount > 1 {
                    relaxedHits.append(Scored(bookIndex: index, row: hit.row, score: hit.score + HadithRankedSearch.relaxedBonus(matched: hit.matched)))
                }
            }
        }
        let chosen = strictHits.isEmpty ? relaxedHits : strictHits
        let top = chosen.sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            if a.bookIndex != b.bookIndex { return a.bookIndex < b.bookIndex }
            return a.row < b.row
        }.prefix(limit).map { (bookIndex: $0.bookIndex, row: $0.row) }
        // The winners' text blocks inflated here, off the main actor, so the sources the main actor
        // then builds from them read the cache instead of decompressing a block each.
        for hit in top where !Task.isCancelled { books[hit.bookIndex].1.prewarmText(rows: hit.row..<(hit.row + 1)) }
        return top
    }

    /// Inflates the text blocks behind these hadiths off the main actor (about 130 ms a block on
    /// the simulator, several times that on an older phone), so building their sources afterwards,
    /// on the main actor, reads the cache ("HADITH BLOCK ... MAIN" no longer fires for Ask AI).
    static func prewarmHadithText(_ items: [(HadithBookData, Int)]) async {
        let cold = items.filter { $0.1 >= 0 && !$0.0.hasText(rows: $0.1..<($0.1 + 1)) }
        guard !cold.isEmpty else { return }
        await withTaskGroup(of: Void.self) { group in
            for (data, row) in cold {
                group.addTask(priority: .userInitiated) { data.prewarmText(rows: row..<(row + 1)) }
            }
        }
    }

    // MARK: - Lane: curated hadith topics

    nonisolated private static func topicHadiths(words: [String], limit: Int) -> [HadithTopicEntry] {
        let terms = words.filter { $0.count >= 4 }
        guard !terms.isEmpty else { return [] }
        var scored: [(HadithTopicEntry, Int)] = []
        for entry in HadithTopicsStore.shared.entries {
            let haystack = AskAILexicon.fold(entry.title + " " + entry.topic + " " + entry.tags.joined(separator: " "))
            var score = 0
            for term in terms where haystack.contains(term) {
                score += entry.tags.contains(where: { AskAILexicon.fold($0) == term }) ? 3 : 2
                if AskAILexicon.fold(entry.topic).contains(term) { score += 2 }
            }
            if score > 0 { scored.append((entry, score)) }
        }
        return scored.sorted { a, b in a.1 != b.1 ? a.1 > b.1 : a.0.rank < b.0.rank }.prefix(limit).map(\.0)
    }

    #endif

    // MARK: - Lane: Quran topics and passage themes

    #if HAS_QURAN

    nonisolated private static func topicAyahs(terms: [String], limit: Int) -> [(surah: Int, ayah: Int)] {
        var out: [(surah: Int, ayah: Int)] = []
        var seen = Set<String>()
        func parse(_ key: String) -> (Int, Int)? {
            let parts = key.split(separator: ":")
            guard parts.count == 2, let s = Int(parts[0]), let a = Int(parts[1]) else { return nil }
            return (s, a)
        }
        for term in terms.prefix(4) where term.count >= 4 {
            for topic in QuranTopicsStore.shared.search(term, limit: 2) {
                for key in topic.ayahs.prefix(3) where seen.insert(key).inserted {
                    if let ref = parse(key) { out.append((ref.0, ref.1)) }
                    if out.count >= limit { return out }
                }
            }
            for theme in AyahThemesStore.shared.search(term, limit: 2) {
                let key = "\(theme.surah):\(theme.start)"
                if seen.insert(key).inserted { out.append((theme.surah, theme.start)) }
                if out.count >= limit { return out }
            }
        }
        return out
    }

    #endif

    // MARK: - Lane: the Names of Allah

    /// Names the question spells out as Names. A word is a Name when (a) the word before it is an
    /// article and the pair folds onto exactly one Name ("ar rahman", "al wadood"); (b) the article
    /// is glued on and the rest is three letters or more ("assalam", "alwadud"); or (c) the question
    /// holds a Names cue and the word IS a Name's transliteration, article dropped ("the name
    /// wadud", "is aziz a good name"). A bare word never counts: spelling-folded, "mother" was
    /// Al-Musawwir, "mahr" Al-Muakhkhir, "money" Al-Mani, "game" Al-Jami and "Imam Malik" Al-Malik,
    /// so the Names lane fired on 9 of 20 everyday questions, 7 of them about something else.
    static func exactNames(in question: AskAIQuestion) -> [NameOfAllah] {
        let names = NamesViewModel.shared.namesOfAllah
        guard !names.isEmpty, !question.isArabic else { return [] }
        let lowered = AskAILexicon.fold(question.raw)
        let words = lowered.split(separator: " ").map(String.init)
        let cued = !Set(words).isDisjoint(with: nameCues)
        var out: [NameOfAllah] = []
        func exactMatch(_ candidate: String) -> NameOfAllah? {
            guard let query = SpellingFold.Query(candidate) else { return nil }
            let hits = SpellingFold.matches(candidate, in: names) { $0.spelling }
                .filter { name in
                    // Exact whole-key matches only: "rahman" finds Ar-Rahman, "rah" finds nothing.
                    let strength = SpellingFold.strength(of: query, in: name.spelling)
                    return strength == .keyExact || strength == .skeletonExact
                }
            return hits.count == 1 ? hits.first : nil
        }
        for (index, word) in words.enumerated() {
            guard !nameArticles.contains(word), !AskAILexicon.stopWords.contains(word), word.count >= 3 else { continue }
            var found: NameOfAllah?
            if index > 0, nameArticles.contains(words[index - 1]) {
                found = exactMatch(words[index - 1] + " " + word)
            }
            if found == nil, word.count >= 5,
               nameArticles.contains(where: { word.hasPrefix($0) && word.count - $0.count >= 3 }) {
                found = exactMatch(word)
            }
            if found == nil, cued, word.count >= 4 {
                found = cuedNameKeys(for: names)[singleVowels(word)]
            }
            if let found, !out.contains(found) { out.append(found) }
        }
        return out
    }

    /// Rule (c)'s keys: each Name's folded transliteration with its article dropped ("wadud" for
    /// Al-Wadud), folded once per Names list rather than 99 times per cued word.
    private static var cuedNameKeyCache: (count: Int, keys: [String: NameOfAllah])?
    private static func cuedNameKeys(for names: [NameOfAllah]) -> [String: NameOfAllah] {
        if let cached = cuedNameKeyCache, cached.count == names.count { return cached.keys }
        var keys: [String: NameOfAllah] = [:]
        for name in names {
            var parts = AskAILexicon.fold(name.transliteration).split(separator: " ").map(String.init)
            if let first = parts.first, nameArticles.contains(first) { parts.removeFirst() }
            let key = singleVowels(parts.joined(separator: " "))
            if keys[key] == nil { keys[key] = name }
        }
        cuedNameKeyCache = (names.count, keys)
        return keys
    }

    /// A word with its long vowels single and dh as z: the Names are written Al-ʿAzīz, Al-Wadūd and
    /// Al-ʿAẓīm, and a question writes "aziz" or "azeez", "azeem" or "adheem" alike (SpellingFold folds
    /// dh/z the same way).
    private static func singleVowels(_ word: String) -> String {
        word.replacingOccurrences(of: "ee", with: "i")
            .replacingOccurrences(of: "oo", with: "u")
            .replacingOccurrences(of: "aa", with: "a")
            .replacingOccurrences(of: "dh", with: "z")
    }

    private static func nameSources(for question: AskAIQuestion, limit: Int) -> [AskAISource] {
        let lowered = AskAILexicon.fold(question.raw)
        let asksNames = !Set(lowered.split(separator: " ").map(String.init)).isDisjoint(with: nameCues)
        var out: [AskAISource] = []
        for name in exactNames(in: question).prefix(limit) { out.append(AskAISourceFactory.name(name)) }
        guard asksNames, out.count < limit else { return out }
        // "which name of Allah means the most loving": the meaning matched against the content words.
        for name in NamesViewModel.shared.namesOfAllah where out.count < limit {
            let meaning = AskAILexicon.fold(name.meaning + " " + name.otherNames.joined(separator: " "))
            let hits = question.contentWords.filter { $0.count >= 4 && !["name", "names", "allah", "means", "meaning"].contains($0) && meaning.contains($0) }
            if !hits.isEmpty, !out.contains(where: { $0.reference == name.transliteration }) {
                out.append(AskAISourceFactory.name(name))
            }
        }
        return out
    }

    // MARK: - Lane: duas

    /// The dua catalogues folded once, keyed by the text they were folded from: every question
    /// re-folded all ~900 entries on the main actor (about 60 ms on a Mac). The app's collections
    /// fill in their referenced duas once after launch, which changes the key and refolds them.
    private struct FoldedDuaIndex {
        var key = -1
        var duas: [(collection: Int, item: Int, title: String, blob: String)] = []
        var hisnKey = -1
        var hisn: [(entry: Int, category: String, head: String, body: String)] = []
        /// The Dhikr & Remembrances list (`commonDhikrItems`): what it is called, and what it means.
        var dhikr: [(number: Int, head: String, body: String)] = []
    }
    private static var foldedDuas = FoldedDuaIndex()

    /// The topics the app has a dua for: the folded words (four letters or more, no stop words) of
    /// every Hisn al-Muslim entry title and category, and every dua collection's title and subtitle,
    /// expanded once through the lexicon. The chips offer "Is there a dua for X?" only when X is
    /// here. Cached; rebuilt when Hisn finishes loading (it parses off the main actor on first use).
    private static var cachedDuaTopics: (hisnCount: Int, words: Set<String>)?
    static func duaTopicWords() -> Set<String> {
        let hisn = HisnDuasStore.shared.libraryIfLoaded
        let hisnCount = hisn?.entries.count ?? 0
        if let cached = cachedDuaTopics, cached.hisnCount == hisnCount { return cached.words }
        var texts: [String] = []
        if let hisn {
            texts += hisn.entries.map(\.title)
            texts += hisn.categories.map(\.label)
        }
        let library = DuaLibrary.shared
        library.load()
        texts += library.collections.map { $0.title + " " + $0.subtitle }
        var words = Set<String>()
        for text in texts {
            for word in AskAILexicon.fold(text).split(separator: " ").map(String.init)
            where word.count >= 4 && !AskAILexicon.stopWords.contains(word) {
                words.insert(word)
            }
        }
        words.formUnion(AskAILexicon.expand(Array(words)))
        cachedDuaTopics = (hisnCount, words)
        return words
    }

    static func duaSources(for question: AskAIQuestion, limit: Int, hisn: HisnDuasStore.Library?) -> [AskAISource] {
        let terms = question.searchTerms.filter { $0.count >= 3 && !["dua", "duas", "dhikr", "adhkar", "supplication", "say", "recite"].contains($0) }
        guard !terms.isEmpty else { return [] }
        var scored: [(AskAISource, Int)] = []
        let library = DuaLibrary.shared
        library.load()
        let collections = library.collections
        let key = collections.reduce(0) { $0 + $1.items.reduce(0) { $0 + $1.searchBlob.utf8.count } }
        if key != foldedDuas.key {
            var folded: [(collection: Int, item: Int, title: String, blob: String)] = []
            for (c, collection) in collections.enumerated() {
                let title = AskAILexicon.fold(collection.title + " " + collection.subtitle)
                for (i, item) in collection.items.enumerated() {
                    folded.append((c, i, title, AskAILexicon.fold(item.searchBlob)))
                }
            }
            foldedDuas.duas = folded
            foldedDuas.key = key
        }
        for entry in foldedDuas.duas {
            var score = 0
            for term in terms {
                if entry.title.contains(term) { score += 3 }
                if entry.blob.contains(term) { score += 1 }
            }
            guard score > 0 else { continue }
            let collection = collections[entry.collection]
            if let source = AskAISourceFactory.dua(collection.items[entry.item], collection: collection) { scored.append((source, score)) }
        }
        if let hisn {
            if hisn.entries.count != foldedDuas.hisnKey {
                let categoryLabel = Dictionary(hisn.categories.map { ($0.id, $0.label) }, uniquingKeysWith: { first, _ in first })
                foldedDuas.hisn = hisn.entries.enumerated().map { index, entry in
                    let category = categoryLabel[entry.categoryID] ?? ""
                    return (index, category, AskAILexicon.fold(entry.title + " " + category), AskAILexicon.fold(entry.translation))
                }
                foldedDuas.hisnKey = hisn.entries.count
            }
            for entry in foldedDuas.hisn {
                var score = 0
                for term in terms {
                    if entry.head.contains(term) { score += 3 }
                    if entry.body.contains(term) { score += 1 }
                }
                if score > 0, let source = AskAISourceFactory.hisn(hisn.entries[entry.entry], category: entry.category) { scored.append((source, score)) }
            }
        }
        // The dhikr list, scored like Hisn al-Muslim: its name ("SubhanAllah") over its meaning.
        if foldedDuas.dhikr.count != commonDhikrItems.count {
            foldedDuas.dhikr = commonDhikrItems.enumerated().map { index, dhikr in
                (index + 1, AskAILexicon.fold(dhikr.transliteration), AskAILexicon.fold(dhikr.translation + " " + dhikr.searchBlob))
            }
        }
        for entry in foldedDuas.dhikr {
            var score = 0
            for term in terms {
                if entry.head.contains(term) { score += 3 }
                if entry.body.contains(term) { score += 1 }
            }
            if score > 0, let source = AskAISourceFactory.dhikr(commonDhikrItems[entry.number - 1], number: entry.number) {
                scored.append((source, score))
            }
        }
        // Beside a dua filed under the question's own occasion, one that only says a word of it
        // somewhere is not an answer: "What should I say when someone dies?" was answered with the
        // dua before sleep, whose note reads "whoever dies that night".
        let best = scored.map(\.1).max() ?? 0
        return scored.filter { $0.1 * 3 > best }.sorted { $0.1 > $1.1 }.prefix(limit).map(\.0)
    }

    // MARK: - Lane: the settings index (where a setting lives)

    private static func settingSources(for question: AskAIQuestion, limit: Int) -> [AskAISource] {
        let terms = question.searchTerms.filter { $0.count >= 3 && !["app", "setting", "settings", "change", "turn", "use", "find", "open"].contains($0) }
        guard !terms.isEmpty else { return [] }
        var scored: [(SettingsSearchEntry, Int)] = []
        // English in every interface language (`englishTitle`): the question's terms are matched against
        // the text the model will read.
        for entry in SettingsSearchEntry.available() {
            let title = AskAILexicon.fold(entry.englishTitle)
            let path = AskAILexicon.fold(entry.path)
            let keywords = AskAILexicon.fold(entry.keywords)
            var score = 0
            for term in terms {
                if title.contains(term) { score += 4 }
                if path.contains(term) { score += 2 }
                if keywords.contains(term) { score += 1 }
            }
            if score > 0 { scored.append((entry, score)) }
        }
        return scored.sorted { $0.1 > $1.1 }.prefix(limit).map { AskAISourceFactory.setting($0.0) }
    }

    // MARK: - Lane: Tips & Tricks (how to use this app)

    #if HAS_TIPS

    private static func tipSources(for question: AskAIQuestion, limit: Int) -> [AskAISource] {
        let terms = question.contentWords.filter { $0.count >= 3 && !["app", "setting", "settings", "change", "turn", "use"].contains($0) }
        guard !terms.isEmpty else { return [] }
        var scored: [(AppTip, Int)] = []
        // The tip's English (`AppTip.english`), whatever the interface shows.
        for tip in TipCatalog.all where tip.isAvailable() {
            let title = AskAILexicon.fold(tip.english.title + " " + tip.english.group)
            let body = AskAILexicon.fold(tip.english.detail + " " + tip.english.place)
            var score = 0
            for term in terms {
                if title.contains(term) { score += 3 }
                if body.contains(term) { score += 1 }
            }
            if score > 0 { scored.append((tip, score)) }
        }
        return scored.sorted { $0.1 > $1.1 }.prefix(limit).map { AskAISourceFactory.tip($0.0) }
    }
    #endif
}

#endif
