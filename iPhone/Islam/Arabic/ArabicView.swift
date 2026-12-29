import SwiftUI

struct ArabicView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Two tiles across at the accessibility text sizes: four kept every line FITTING (the tile rule)
    /// by shrinking the names to about 6 pt, e.g. "yaa madd" (2026-09-27).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var letterGridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 6), count: dynamicTypeSize.isAccessibilitySize ? 2 : 4)
    }
    #if DEBUG
    /// `-arabicSearch <text>`: start with the search field filled, the only headless way to reach a
    /// section below the fold (the simulator cannot be scrolled from a script).
    @State private var searchText = ProcessInfo.processInfo.arguments.firstIndex(of: "-arabicSearch")
        .flatMap { ProcessInfo.processInfo.arguments.indices.contains($0 + 1) ? ProcessInfo.processInfo.arguments[$0 + 1] : nil } ?? ""
    #else
    @State private var searchText = ""
    #endif
    /// The letter a result asked to scroll to ("Scroll To Letter"), consumed once the search clears.
    @State private var scrollTarget: String?
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    @AppStorage("arabicFilterMode") private var filterModeRaw: String = "normal"
    /// The ONE family the active grouping is narrowed to (a chip in the banner), nil for all of them.
    /// Not stored: it belongs to the grouping it was picked under, and resets with it.
    @State private var focusedFamilyID: String?
    /// Where a tile or chip on this screen leads: the Explore row, the banner's About link, a family
    /// header's info button. One state and one destination, because they share List rows.
    @State private var door: ArabicDoor?

    /// The List carries two `navigationDestination(isPresented:)` (the grid's letter, `door`), the hazard
    /// `SettingsView.anyDoorOpen` documents: a second door raised before the first push settles leaves
    /// the stack blank, then crashes. One at a time; a second tap is dropped.
    private var anyDoorOpen: Bool {
        #if os(iOS)
        return gridSelection != nil || door != nil
        #else
        return door != nil
        #endif
    }

    private func openDoor(_ raise: () -> Void) {
        guard !anyDoorOpen else { return }
        raise()
    }

    /// How the 28 letters are laid out: in order, by shared shape, or by one of the tajweed axes
    /// (`LetterAxis`: where letters are made, how they sound, which rules they trigger).
    ///
    /// Stored as a string. "normal", "similarity" and "heavyLight" are the three raw values this
    /// screen has always written, so an existing choice survives; an axis stores its own raw value
    /// ("qalqalah" among them: it was a grouping of its own for a day, 2026-10-22, and is now the
    /// first axis of the Tajweed Rules shelf, so a saved choice lands on the same letters).
    private enum Grouping: Hashable {
        case alphabetical
        case shape
        case axis(LetterAxis)

        init(raw: String) {
            switch raw {
            case "similarity": self = .shape
            case "heavyLight": self = .axis(.weight)
            default: self = LetterAxis(rawValue: raw).map(Grouping.axis) ?? .alphabetical
            }
        }

        var raw: String {
            switch self {
            case .alphabetical: return "normal"
            case .shape: return "similarity"
            case .axis(let axis): return axis.rawValue
            }
        }

        /// The pill's words, so an axis goes by its chip name: "Sun and Moon Letters" is two lines in a menu.
        var title: String {
            switch self {
            case .alphabetical: return String(localized: "Alphabetical")
            case .shape: return String(localized: "Similar Shapes")
            case .axis(let axis): return axis.shortTitle
            }
        }

        var icon: String {
            switch self {
            case .alphabetical: return "square.grid.2x2"
            case .shape: return "square.grid.3x3"
            case .axis(let axis): return axis.systemImage
            }
        }

        var axis: LetterAxis? {
            if case .axis(let axis) = self { return axis }
            return nil
        }
    }

    private var grouping: Grouping { Grouping(raw: filterModeRaw) }

    private func setGrouping(_ option: Grouping) {
        settings.hapticFeedback()
        // The grouping regroups the LETTERS: chosen from the menu on the Learn side, it brings them back.
        paneRaw = Pane.letters.rawValue
        withAnimation(.easeInOut) {
            filterModeRaw = option.raw
            focusedFamilyID = nil
        }
        if let axis = option.axis { remember(axis) }
    }

    /// The axes a shelf's MENU button stands for: where it lands, what it remembers, when it shows
    /// its check. Heavy or Light is the exception: it is one of the rules, but it was a grouping of
    /// its own before the shelves existed and keeps its own menu button (Abu, 2026-09-22:
    /// "alphabetical order, similar shapes and heavy versus light"), so the Tajweed Rules button
    /// never lands on it and never shows a second check for it. The banner's chip row is the one
    /// place every rule sits together, Heavy or Light included (`axisBanner`). Sun and Moon Letters
    /// joined it on 2026-11-30 (Abu: "we should do solar versus lunar as an easy filter").
    private static func shelfAxes(_ shelf: LetterAxis.Shelf) -> [LetterAxis] {
        shelf.axes.filter { !quickAxes.contains($0) }
    }

    /// The rules with a menu button of their own, above the divider.
    private static let quickAxes: [LetterAxis] = [.weight, .lamOfAl]

    /// True when the active grouping is one of `shelf`'s own axes (its menu button then shows a check).
    private func isOnShelf(_ shelf: LetterAxis.Shelf) -> Bool {
        guard let axis = grouping.axis else { return false }
        return Self.shelfAxes(shelf).contains(axis)
    }

    /// The last axis chosen on each shelf, so the shelf's menu button lands where the reader left it
    /// (the shelf's first axis until then).
    @AppStorage("arabicShelfAxisPlace") private var rememberedPlaceAxis: String = ""
    @AppStorage("arabicShelfAxisQualities") private var rememberedQualitiesAxis: String = ""
    @AppStorage("arabicShelfAxisRules") private var rememberedRulesAxis: String = ""

    private func preferredAxis(of shelf: LetterAxis.Shelf) -> LetterAxis {
        let axes = Self.shelfAxes(shelf)
        let remembered: String
        switch shelf {
        case .place: remembered = rememberedPlaceAxis
        case .qualities: remembered = rememberedQualitiesAxis
        case .rules: remembered = rememberedRulesAxis
        }
        if let axis = LetterAxis(rawValue: remembered), axes.contains(axis) { return axis }
        return axes.first ?? .makhraj
    }

    private func remember(_ axis: LetterAxis) {
        guard Self.shelfAxes(axis.shelf).contains(axis) else { return }
        switch axis.shelf {
        case .place: rememberedPlaceAxis = axis.rawValue
        case .qualities: rememberedQualitiesAxis = axis.rawValue
        case .rules: rememberedRulesAxis = axis.rawValue
        }
    }

    private let similarityGroups: [[String]] = [
        ["ا", "و", "ي"], ["ب", "ت", "ث"], ["ج", "ح", "خ"], ["د", "ذ"],
        ["ر", "ز"], ["س", "ش"], ["ص", "ض"], ["ط", "ظ"], ["ع", "غ"],
        ["ف", "ق"], ["ك", "ل"], ["م", "ن"], ["ه", "ة"]
    ]

    /// What the letters in a similarity group have in COMMON - the shared skeleton, with the dots stripped off.
    /// The letters themselves are right there in the section, so listing them again in the header ("ب - ت - ث")
    /// said nothing; the dotless form is the actual point of the grouping. Where the letters don't merely differ
    /// by dots (kaaf/laam, meem/nuun), there's no shared skeleton to show, so the group falls back to naming them.
    private static let dotlessSkeletons: [String: String] = [
        "بتث": "\u{066E}",   // dotless beh
        "جحخ": "ح",          // the letters are haa + a dot above / below
        "دذ": "د",
        "رز": "ر",
        "سش": "س",
        "صض": "ص",
        "طظ": "ط",
        "عغ": "ع",
        "فق": "\u{066F}",    // dotless qaf
        "هة": "ه",           // taa marbuutah is a haa with two dots
    ]

    private static func similarityHeader(for group: [String]) -> String {
        dotlessSkeletons[group.joined()] ?? group.joined(separator: " - ")
    }

    private var filteredStandard: [LetterData] {
        guard !searchText.isEmpty else { return standardArabicLetters }
        let st = LatinSpelling.alternatives(of: searchText.trimmingCharacters(in: .whitespacesAndNewlines))
        // The letter NAMED for the query leads the ones that match by a trait ("ba" before every
        // letter whose family or sound mentions it).
        return SearchRank.sorted(standardArabicLetters.filter { matchesSearch($0, st) }, by: searchText) {
            [$0.name, $0.transliteration, $0.letter]
        }
    }

    private var filteredOther: [LetterData] {
        let allOtherLetters = otherArabicLetters + nonArabicArabicScriptLetters
        guard !searchText.isEmpty else { return allOtherLetters }
        let st = LatinSpelling.alternatives(of: searchText.trimmingCharacters(in: .whitespacesAndNewlines))
        return allOtherLetters.filter {
            $0.letter.containsAny(of: st) || $0.name.foldedForLatinSearch.containsAny(of: st)
                || $0.transliteration.foldedForLatinSearch.containsAny(of: st)
        }
    }

    private func matchesSearch(_ letter: LetterData, _ st: [String]) -> Bool {
        var parts: [String] = [
            letter.letter,
            letter.name.foldedForLatinSearch,
            letter.transliteration.foldedForLatinSearch
        ]

        // The names people know the letters by, where they are not the app's own with its marks off
        // ("noon", "seen", "ha'", "dhad"): either has to find the letter.
        parts += Self.otherLetterNames[letter.letter] ?? []

        if let weight = letter.weight {
            switch weight {
            case .followsPrevious:
                parts += ["follows previous", "follows", "previous"]
            case .conditional:
                parts += ["conditional"]
            case .heavy:
                parts += ["heavy", "tafkhim", "istila", "isti'la"]
            case .light:
                parts += ["light", "tarqiq"]
            }
        }

        if let rule = letter.weightRule?.lowercased() {
            parts.append(rule.foldedForLatinSearch)
        }

        // Every family the letter belongs to: "whistling", "safeer", "hams", "throat", "sun",
        // "ikhfaa"... so the search doubles as a filter by tajweed trait.
        parts += LetterTraits.searchTerms(for: letter.letter)

        return parts.contains { $0.containsAny(of: st) }
    }

    private static let otherLetterNames: [String: [String]] = [
        "ب": ["baa", "beh"], "ت": ["taa", "teh"], "ث": ["thaa", "theh"], "ج": ["jeem", "geem"], "ح": ["haa", "hha"],
        "خ": ["khaa"], "د": ["daal"], "ذ": ["dhaal", "thal", "zal"], "ر": ["raa", "reh"], "ز": ["zaay", "zai", "zayn"],
        "س": ["seen"], "ش": ["sheen"], "ص": ["saad", "swad"], "ض": ["daad", "dhad", "dhaad", "dwad"], "ط": ["taa", "tah"],
        "ظ": ["dhaa", "zaa", "zah"], "ع": ["ain", "ayin"], "غ": ["ghain", "gain"], "ف": ["faa", "feh"], "ق": ["qaaf"],
        "ك": ["kaaf"], "ل": ["laam"], "م": ["meem"], "ن": ["noon", "nuun"], "ه": ["haa", "heh"], "و": ["waaw", "waw"],
        "ي": ["yaa", "yeh"], "ا": ["alef"], "ة": ["taa marbutah", "ta marbuta"], "ٱ": ["hamzatul wasl", "hamzat wasl"],
        "ى": ["alif maqsura", "alef maksura"],
    ]

    /// Families whose own name matches the query, offered above the letters: typing "safeer" should
    /// lead to the whistling family itself, not only to its three letters.
    private var matchingFamilies: [LetterFamily] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).foldedForLatinSearch
        guard query.count >= 3 else { return [] }
        let spellings = LatinSpelling.alternatives(of: query)
        return LetterTraits.allFamilies.filter { family in
            family.name.foldedForLatinSearch.containsAny(of: spellings)
                || family.meaning.foldedForLatinSearch.containsAny(of: spellings)
                || family.arabic.contains(query)
                || family.keywords.contains { $0.foldedForLatinSearch.containsAny(of: spellings) }
        }
    }

    /// The screen's own sections and pages that answer the query (Abu, 2026-11-08: "I'll say hamzatul
    /// wasl and only the letter will show up not the section"), offered above the families and letters.
    private var matchingTopics: [ArabicTopic] {
        ArabicTopicCatalog.matching(searchText)
    }

    private var filteredStandardForMode: [LetterData] { filteredStandard }

    #if os(iOS)
    // AI (semantic) letter search - the hadith book search's exact grammar, over the alphabet:
    // on-device meaning matching over each letter's English facts (name, sound, weight rule),
    // shown automatically above the keyword matches. No mode to enter; the section appears (with
    // one-time build progress the first time) whenever it can help.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var aiHits: [LetterData] = []
    @State private var aiSearchTask: Task<Void, Never>?

    private static let semanticCorpusID = "letters-en"
    /// Every letter the keyword search covers, in one stable order - the corpus rows.
    private static let semanticCorpusItems: [LetterData] =
        standardArabicLetters + otherArabicLetters + nonArabicArabicScriptLetters

    /// One English sentence per letter - the corpus text AND the Ask passage (letters carry no
    /// long-form description, so the searchable facts are the name, sound, and weight rule).
    private static func letterEnglishText(_ letter: LetterData) -> String {
        var parts = ["The Arabic letter \(letter.transliteration), pronounced with the sound \"\(letter.sound)\"."]
        switch letter.weight {
        case .heavy: parts.append("A heavy (tafkhīm, istiʿlāʾ) letter.")
        case .light: parts.append("A light (tarqīq) letter.")
        case .conditional: parts.append("Its weight is conditional.")
        case .followsPrevious: parts.append("It follows the previous letter's weight.")
        case nil: break
        }
        if let rule = letter.weightRule { parts.append(rule) }
        if let glyph = LetterTraits.profileLetter(for: letter) {
            if let zone = LetterTraits.makharij(of: glyph).last.flatMap({ LetterTraits.family(id: $0.zoneID) }) {
                parts.append("It is made at \(zone.meaning.lowercased()) (\(zone.name)).")
            }
            let qualities = LetterTraits.sifaat(of: glyph).map { "\($0.name) (\($0.meaning.lowercased()))" }
            if !qualities.isEmpty { parts.append("Its qualities: \(qualities.joined(separator: ", ")).") }
            if let rule = LetterTraits.family(of: glyph, on: .noonSakinah) {
                parts.append("After nūn sākinah or tanwīn it causes \(rule.name) (\(rule.meaning.lowercased())).")
            }
            if let lam = LetterTraits.family(of: glyph, on: .lamOfAl) {
                parts.append("It is one of the \(lam.meaning.lowercased()).")
            }
        }
        return parts.joined(separator: " ")
    }

    /// True when the live query is one the semantic engine can answer (English text, long enough).
    private var aiQueryEligible: Bool {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return SemanticSearchEngine.isSupported
            && trimmed.count >= 3
            && !trimmed.containsArabicScript
    }

    private func prepareSemanticCorpus() {
        guard SemanticSearchEngine.isSupported, !semanticEngine.isReady(Self.semanticCorpusID) else { return }
        let texts = Self.semanticCorpusItems.map { Self.letterEnglishText($0) }
        // Keyed by the letter's id, so index -> letter resolution survives any reorder of the source.
        let keys = Self.semanticCorpusItems.map { String($0.id) }
        semanticEngine.prepare(corpusID: Self.semanticCorpusID, version: "v3-\(texts.count)", texts: texts, keys: keys)
    }

    private func runAISearch(query: String) {
        aiSearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SemanticSearchEngine.isSupported, trimmed.count >= 3, !trimmed.containsArabicScript else {
            if !aiHits.isEmpty { aiHits = [] }
            return
        }
        prepareSemanticCorpus()

        aiSearchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            let results = await semanticEngine.search(corpusID: Self.semanticCorpusID, query: trimmed, limit: 10)
            guard !Task.isCancelled else { return }
            // Resolve through the corpus KEYS (the letter's id), falling back to position only for
            // a corpus persisted before keys existed.
            let keys = await MainActor.run { semanticEngine.corpus(Self.semanticCorpusID)?.itemKeys }
            await MainActor.run {
                guard trimmed == searchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
                // Plain apply: an animated section insert racing another async apply is the
                // collection-view assertion crash the Quran search hit.
                aiHits = results.compactMap { result in
                    if let keys, keys.indices.contains(result.index), let id = Int(keys[result.index]) {
                        return Self.semanticCorpusItems.first(where: { $0.id == id })
                    }
                    return Self.semanticCorpusItems.indices.contains(result.index) ? Self.semanticCorpusItems[result.index] : nil
                }
            }
        }
    }

    // Ask AI: the on-device chat (`AskAIChatView`), opened from the ASK AI row above the matches
    // with the typed query as its first question - the Quran search's rule. Exists only on Apple
    // Intelligence devices (`OnDeviceAsk.isAvailable`).
    @State private var showAskAI = false
    /// The AI-vs-keyword segmented switch, shown only when BOTH result kinds exist. Reset to the
    /// AI list on every new query.
    @State private var showKeywordResults = false

    /// "ASK AI" with the sparkles glyph in the header gray, as the Quran search's `askAIHeader` draws it.
    private var askAIHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
            Text("ASK AI")

            Spacer()
        }
    }

    private var askPromptRow: some View {
        Button {
            settings.hapticFeedback()
            showAskAI = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.caption)

                Text("Ask AI about \u{201C}\(searchText.trimmingCharacters(in: .whitespacesAndNewlines))\u{201D}")
                    .font(.caption.weight(.semibold))

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundColor(settings.accentColor.color)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .contentSurface(clear: true, rectangle: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// The ASK AI section: the one-tap row that opens the chat with the query as its first question.
    @ViewBuilder
    private func askAISection(hasResults: Bool) -> some View {
        if OnDeviceAsk.isAvailable {
            Section(header: askAIHeader) { askPromptRow }
        }
    }

    private var resultsPickerSection: some View {
        Section {
            Picker("Results", selection: $showKeywordResults) {
                Text("AI Results").tag(false)
                Text("Keyword Results").tag(true)
            }
            .pickerStyle(.segmented)
        }
    }

    /// The AI (semantic) matches for the live query, shown automatically: build progress the first
    /// time, then the ranked matches - the same rows/tiles the keyword results use. Deliberately
    /// SILENT otherwise (Arabic query, build failed, no semantic matches): an automatic section
    /// must never nag.
    @ViewBuilder
    private var aiMatchesSection: some View {
        if aiQueryEligible {
            if semanticEngine.isReady(Self.semanticCorpusID) {
                if !aiHits.isEmpty {
                    Section(header: SectionPillHeader(title: String(localized: "AI MATCHES"), count: aiHits.count, icon: "sparkles")) {
                        letterCollection(aiHits)
                    }
                }
            } else if !semanticEngine.failedCorpora.contains(Self.semanticCorpusID) {
                Section { AISearchStatusRow(corpusID: Self.semanticCorpusID, failed: false) }
            }
        }
    }
    #endif

    #if os(iOS)
    /// The card the alphabet opens on (`ResourceHero`).
    private static var hero: ResourceHero<ArabicAlphabetArt> {
        ResourceHero(
            eyebrow: String(localized: "THE LANGUAGE OF THE QURAN"),
            systemImage: "character.book.closed.fill.ar",
            headline: String(localized: "Indeed, We have sent it down as an Arabic Qur\u{2019}an that you might understand."),
            source: String(localized: "Quran 12:2"),
            // The Reading Test moved to Arabic Practice on 2026-12-01, so the card points there and counts
            // what this screen holds instead of its tiers.
            message: String(localized: "Start with the letters: how each is written at the start, middle and end of a word, where in the mouth its sound begins, and the marks that give it a vowel. Then test your reading in Arabic Practice."),
            stats: [
                ResourceHeroStat("\(standardArabicLetters.count)".localizedDigits, String(localized: "letters")),
                ResourceHeroStat("\(LetterTraits.makharij.count)".localizedDigits, String(localized: "makharij")),
                ResourceHeroStat("\(otherArabicLetters.count)".localizedDigits, String(localized: "special letters")),
            ]
        ) {
            ArabicAlphabetArt()
        }
    }
    #endif

    var body: some View {
        // Both result kinds landed: ONE segmented switch decides which list fills the page (the
        // hadith book search's rule). With only one kind present, no picker - it just shows.
        #if os(iOS)
        let keywordResults = searchText.isEmpty ? [] : filteredStandardForMode + filteredOther
        let showResultsPicker = !searchText.isEmpty && !aiHits.isEmpty && !keywordResults.isEmpty
        let keywordVisible = !showResultsPicker || showKeywordResults
        #else
        let keywordVisible = true
        #endif

        return ScrollViewReader { proxy in
        List {
            Group {
                #if os(iOS)
                if searchText.isEmpty { ResourceHeroSection(Self.hero.folding(.message)) }
                #endif
                // The study tools lead the page, above the favorite letters (Abu, 2026-10-20: "make
                // explore above favorites"), as titled grids since 2026-11-30 (`shelfSections`), and on
                // the phone behind the Letters | Learn switch since 2026-12-08 (`topSections`). On the watch
                // the letters lead, as on the phone's Letters side, and the pages follow them.
                #if os(iOS)
                if searchText.isEmpty { topSections }
                #endif
                if pane == .letters { favoriteLettersSection }
                #if os(iOS)
                if !searchText.isEmpty {
                    askAISection(hasResults: !aiHits.isEmpty || !keywordResults.isEmpty)
                    if showResultsPicker { resultsPickerSection }
                    // AI matches appear AUTOMATICALLY above the keyword results - no mode to enter.
                    if !showResultsPicker || !showKeywordResults { aiMatchesSection }
                }
                #endif
                mainLetterSections
                if keywordVisible {
                    searchResultsSection
                }
                #if os(iOS)
                AlsoInTheAppSection(doors: [.article("QuranPillarView"), .article("TajweedView")])
                #else
                if searchText.isEmpty { arabicFontPickerSection }
                #endif
            }
            .themedListRowBackground()

        }
        #if os(watchOS)
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search"))
        // The watch has no floating bottom bar to order against, so it is styled here (the iOS branch
        // styles before its bottom bar; the 2026-10-07 reorder had dropped the watch's call).
        .applyConditionalListStyle()
        #else
        // Every grid section's tile tap and shuffle land here: one push for the one letter. On the List,
        // not a row (a lazy row's destination never fires, see `PushDestination`). It was a hidden
        // `NavigationLink(isActive:)`, deprecated once the floor moved to iOS 16 (2026-10-09).
        .pushDestination(isPresented: Binding(
            get: { gridSelection != nil },
            set: { if !$0 { gridSelection = nil } }
        )) {
            if let gridSelection {
                ArabicLetterView(letterData: gridSelection)
            }
        }
        #if DEBUG
        // "-islamOpenLetter <letter>": push that letter's detail screen once the list is up. The grid's
        // push is the only way into `ArabicLetterView` and a tile tap cannot be scripted, so
        // without this the letter page has no headless route at all - and it is where the size slider
        // and the two practice toggles live. Pair it with "-settingsProbe arabicLetterSizeIndex=6@8".
        .onAppear {
            guard let letter = Self.debugOpenLetter,
                  let match = (standardArabicLetters + otherArabicLetters + nonArabicArabicScriptLetters)
                    .first(where: { $0.letter == letter }) else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { gridSelection = match }
        }
        // "-arabicTopic tashkeel|defaultTashkeel|baaHaa|laamAlif|maqsurahYaa|maqsurahPractice|maqsurahLength|basics|pronouns|noun|verb|harf|families|soundAlikes|quiz|readingTest|vowelLetters|vowelPractice|vowelPracticeWaaw|family:<id>",
        // and "-arabicGrouping <axis raw value>" to land on a grouping (every raw value goes through
        // `Grouping(raw:)`, "-arabicFamily <id>" narrows it to one family): push one of the topic pages.
        // Their rows sit below the fold of a list that cannot be scrolled from a script.
        .debugPushDestination(isPresented: $debugTopicOpen) { debugTopicDestination }
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            // "-arabicSearch" seeds the field before the first render, so the onChange that starts
            // the AI search never fires for it: start it here, as typing would have.
            if !searchText.isEmpty { runAISearch(query: searchText) }
            if let idx = arguments.firstIndex(of: "-arabicGrouping"), arguments.indices.contains(idx + 1) {
                filterModeRaw = arguments[idx + 1]
                if let idx = arguments.firstIndex(of: "-arabicFamily"), arguments.indices.contains(idx + 1) {
                    focusedFamilyID = arguments[idx + 1]
                }
            }
            // "-arabicScrollGrouping": scroll the grouping's banner to the top once the list has laid out,
            // since the alphabet sits under the hero and the Explore shelf, below the fold.
            if arguments.contains("-arabicScrollGrouping") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { scrollTarget = Self.groupingTopID }
            }
            // "-arabicPane letters|learn": open on that side of the switch.
            if let idx = arguments.firstIndex(of: "-arabicPane"), arguments.indices.contains(idx + 1) {
                paneRaw = arguments[idx + 1]
            }
            // "-arabicScrollTo <id>": any row id, e.g. "pronouns" (the GRAMMAR section's ForEach ids).
            if let idx = arguments.firstIndex(of: "-arabicScrollTo"), arguments.indices.contains(idx + 1) {
                let target = arguments[idx + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { scrollTarget = target }
            }
            guard Self.debugTopic != nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { debugTopicOpen = true }
        }
        #endif
        // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
        .collapseBarsOnScroll($barsCollapsed)
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it. With the bar first, the
        // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
        .applyConditionalListStyle()
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                // No size slider here. It lives on the per-letter detail screen (`ArabicLetterView`), which is
                // where you are actually looking at a letter big enough to want it resized. The size it sets is
                // global (`settings.arabicLetterSizeIndex`), and these rows and tiles already honour it through
                // `arabicLetterTypeFloor(steps:)`, so the alphabet list still resizes - it just doesn't carry the
                // control, which was crowding the bottom bar alongside the font picker and the search field.
                //
                // The Arabic face picker is gone from here too (Abu, 2026-09-19): the same control on six
                // screens, all writing one `settings.islamArabicFace`, is a SETTING. It lives once now, in
                // Settings -> Islam Settings -> Arabic Text. The watch keeps its own in-list section
                // (`arabicFontPickerSection`, above) - it has no Settings page to move it to.
                // Share beside the search field, as on every resource (Design Grammar section 9). The
                // grouping sat here too, then in the toolbar; since 2026-12-26 it stands beside the letters'
                // own title (`groupingPill`), as the Quran's sort stands beside its surahs.
                SearchBarWithShare(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                                   placeholder: String(localized: "Search letters"),
                                   share: PageShare(link: .resource("arabicAlphabet"), title: String(localized: "Arabic Alphabet")))
                .minimizedBarStyle(barsCollapsed)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        #endif
        .arabicDoorDestination($door)
        #if os(iOS)
        // The letters' Share Letter sheet, for their rows and tiles (ShareLetter.swift).
        .letterShareHost()
        #endif
        .navigationTitle("Arabic Alphabet")
        .onDisappear {
            ArabicSpeech.shared.stop()
            ArabicPracticeSelection.shared.clear()
        }
        .onChange(of: scrollTarget) { target in
            guard let target else { return }
            // The result rows are still animating out; scroll once the alphabet is back.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation { proxy.scrollTo(target, anchor: .top) }
                // Spent, so asking for the same one again scrolls again.
                scrollTarget = nil
            }
        }
        #if os(iOS)
        .onChange(of: searchText) { text in
            // A new query starts back on the AI list.
            showKeywordResults = false
            runAISearch(query: text)
        }
        .sheet(isPresented: $showAskAI) {
            if #available(iOS 16.0, *) {
                AskAIChatSheet(initialQuestion: searchText)
            }
        }
        // The one-time vector build finishing mid-query: surface the results without another keystroke.
        .onChange(of: semanticEngine.readyCorpora) { ready in
            guard ready.contains(Self.semanticCorpusID) else { return }
            runAISearch(query: searchText)
        }
        .islamSettingsToolbar()
        #endif
        }
    }

    /// A letter section with the shared counted header. `shuffle` adds the random button (iOS only -
    /// it pushes through the grid's hidden navigation link, which the watch list doesn't have).
    @ViewBuilder
    private func countedLetterSection(_ title: String, _ letters: [LetterData], icon: String = HeaderSymbol.arabicLetters,
                                      shuffle: Bool = false, sorts: Bool = false, footer: String? = nil) -> some View {
        #if os(iOS)
        Section {
            letterCollection(letters)
        } header: {
            SectionPillHeader(
                title: title,
                count: letters.count,
                icon: icon,
                onShuffle: shuffle ? { openDoor { if let letter = letters.randomElement() { gridSelection = letter } } } : nil,
                sortPill: sorts ? AnyView(groupingPill) : nil
            )
        } footer: {
            if let footer { Text(footer) }
        }
        #else
        Section {
            letterCollection(letters)
        } header: {
            SectionPillHeader(title: title, count: letters.count)
        } footer: {
            if let footer { Text(footer) }
        }
        #endif
    }

    /// Which languages the letters belong to, right under them: "non-Arabic" alone named nobody (user
    /// rule, 2026-09-15). Each letter's page says the same in full (`nonArabicLetterOrigins`). Urdu's six
    /// (2026-12-25) are a paragraph of their own, so the first one keeps its translations.
    static let nonArabicLettersFooter =
        String(localized: "Not Arabic letters: other languages added them to the Arabic script for sounds Arabic does not have. پ, چ, گ and ژ come from Persian, Urdu, Kurdish and Pashto (p, ch, g, zh); ڤ from Kurdish and Arabic dialect writing (v); ڭ from Uyghur, Kazakh and Ottoman Turkish (ng). Open a letter for where it is used.")
        + "\n\n"
        + String(localized: "Urdu added six more. The small ط over ٹ, ڈ and ڑ marks a t, d and r said with the tongue curled back; ں makes the vowel before it nasal; ھ adds a puff of breath to the letter before it; and ے is the long e that ends a word.")

    @ViewBuilder
    private var favoriteLettersSection: some View {
        if searchText.isEmpty, !settings.favoriteLetters.isEmpty {
            let favorites = settings.favoriteLetters.sorted()
            #if os(iOS)
            Section(header: SectionPillHeader(
                title: String(localized: "FAVORITES"),
                count: favorites.count,
                icon: "star.fill",
                accentTitle: true,
                isExpanded: $showFavoriteLetters,
                onShuffle: { openDoor { if let letter = favorites.randomElement() { gridSelection = letter } } }
            )) {
                if showFavoriteLetters {
                    letterCollection(favorites)
                }
            }
            #else
            Section(header: SectionPillHeader(title: String(localized: "FAVORITES"), count: favorites.count)) {
                letterCollection(favorites)
            }
            #endif
        }
    }

    @ViewBuilder
    private var arabicFontPickerSection: some View {
        Section {
            arabicFontPicker
        } header: {
            Text("ARABIC FONT")
        }
    }

    @ViewBuilder
    private var arabicFontPicker: some View {
        #if os(watchOS)
        // The watch keeps the simple two-way choice; the richer three-way face picker is a phone thing.
        Picker("Arabic Font", selection: $quranDisplay.useFontArabic) {
            Text("Quranic Font").tag(true)
            Text("Basic Font").tag(false)
        }
        .onChange(of: settings.useFontArabic) { _ in settings.hapticFeedback() }
        #else
        IslamArabicFontPicker()
            // A content surface since 2026-11-22, so no glass here. `interactive: false` stays for the one
            // place a surface is glass (the Adhan tab's sky): interactive Liquid Glass steals per-segment taps
            // on real iOS 26 hardware.
            .contentSurface(interactive: false)
        #endif
    }

    private var isGridMode: Bool {
        #if os(iOS)
        return settings.islamGridMode
        #else
        return false
        #endif
    }

    #if os(iOS)
    /// The letter a grid tile asked to open. Every grid section shares the one push on the List, so exactly
    /// one letter is ever pushed.
    @State private var gridSelection: LetterData?

    #if DEBUG
    /// "-islamOpenLetter <letter>" - see the `.onAppear` that consumes it.
    private static var debugOpenLetter: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: "-islamOpenLetter"), arguments.indices.contains(idx + 1) else { return nil }
        return arguments[idx + 1]
    }
    #endif

    #if DEBUG
    /// "-arabicTopic <name>" - see the `.onAppear` that consumes it.
    private static var debugTopic: String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: "-arabicTopic"), arguments.indices.contains(idx + 1) else { return nil }
        return arguments[idx + 1]
    }

    @State private var debugTopicOpen = false

    @ViewBuilder
    private var debugTopicDestination: some View {
        switch Self.debugTopic {
        // The search catalogue's ids ("wasl", "waslTanween", "tier:tanween", ...) open through the one
        // switch the search rows use; only the screens with no row of their own are listed here.
        case let topic? where ArabicTopicCatalog.topic(id: topic) != nil: ArabicTopicDestination(id: topic)
        case "maqsurahPractice": MaqsurahPracticeView(mode: .letter)
        case "maqsurahLength": MaqsurahPracticeView(mode: .length)
        #if os(iOS)
        case "vowelPracticeWaaw": VowelOrConsonantPracticeView(letter: VowelLetterRoles.waaw)
        #endif
        case let topic? where topic.hasPrefix("family:"):
            // "-arabicTopic family:safeer": one family's page.
            if let family = LetterTraits.family(id: String(topic.dropFirst("family:".count))) {
                LetterFamilyView(family: family)
            }
        default: ArabicTopicDestination(id: "basics")
        }
    }
    #endif

    /// Collapse state for the favorites section, same as the Quran tab's Favorite Surahs.
    @AppStorage("showFavoriteLetters") private var showFavoriteLetters = true

    #endif

    /// Every letter section renders through here, so list and grid can never fall out of sync on *which*
    /// letters a section contains - only on how they're drawn.
    @ViewBuilder
    private func letterCollection(_ letters: [LetterData]) -> some View {
        #if os(watchOS)
        // Tiles, right to left as the alphabet runs: 28 rows were nine screens of it. The whole grid is
        // one List row, so its tiles write the one `door`.
        // Wider tiles where a name needs them: "Marbūṭah" and "Maqṣūrah" were cut short in four.
        let hasLongWord = letters.contains { letter in
            letter.transliteration.split(separator: " ").contains { $0.count > 7 }
        }
        SummaryTileGrid(columns: (WatchScreen.isNarrow ? 3 : 4) - (hasLongWord ? 1 : 0), spacing: 4, rightToLeft: true) {
            ForEach(letters) { letter in
                Button {
                    settings.hapticFeedback()
                    openDoor { door = .letter(letter) }
                } label: {
                    LetterGlyphTile(letter: letter, tint: settings.isLetterFavorite(letterData: letter) ? .yellow : nil)
                }
                .buttonStyle(.plain)
            }
        }
        .watchBareRow()
        #elseif os(iOS)
        if isGridMode {
            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
            // each self-sizing pass, which iOS 26 traps on. At most 46 tiles. Right to left, in
            // either interface: alif on the right, as every Arabic grid in the alphabet runs.
            // Seven across on a wide page for the alphabet, in four full rows.
            SummaryTileGrid(columns: letterGridColumns.count,
                            wide: dynamicTypeSize.isAccessibilitySize ? WideColumns(4, tile: 150) : .letters(letters.count),
                            spacing: 6, rightToLeft: true) {
                ForEach(letters) { letter in
                    ArabicLetterGridTile(
                        letterData: letter,
                        isFavorite: settings.isLetterFavorite(letterData: letter),
                        accentColor: settings.accentColor,
                        useFontArabic: settings.useFontArabic,
                        fontArabic: settings.nonQuranArabicFontName,
                        onTap: { openDoor { gridSelection = letter } }
                    )
                    .equatable()
                }
            }
            .padding(.horizontal, -8)
            // Negative for the same reason the horizontal inset is: the row's own vertical inset
            // is ~15pt, which put the tiles 17pt below the container's top edge against the 9pt
            // the -8 leaves at the sides. -6 squares all four up at 9pt.
            .padding(.vertical, -6)
        } else {
            ForEach(letters) { letterRow(for: $0) }
        }
        #else
        ForEach(letters) { letterRow(for: $0) }
        #endif
    }

    private func letterRow(for letterData: LetterData) -> some View {
        ArabicLetterRow(
            letterData: letterData,
            isFavorite: settings.isLetterFavorite(letterData: letterData),
            accentColor: settings.accentColor,
            useFontArabic: settings.useFontArabic,
            fontArabic: settings.nonQuranArabicFontName,
            searchQuery: searchText,
            // Only search-result rows scroll: with the alphabet showing, the row is where it lives.
            onScrollTo: searchText.isEmpty ? nil : {
                withAnimation { searchText = "" }
                scrollTarget = Self.letterRowID(letterData)
            }
        )
        .equatable()
        .id(Self.letterRowID(letterData))
    }

    private static func letterRowID(_ letterData: LetterData) -> String { "letter_\(letterData.letter)" }

    /// The scroll anchor on the active grouping's banner (the first row under the Explore shelf).
    private static let groupingTopID = "grouping_top"

    /// The phone's alphabet in two sides under one switch (2026-12-08). Four shelves of small tiles
    /// above the letters had pushed the alphabet itself almost two screens down (Abu: "arabic alphabet
    /// needs to be completely revamped its so messy and chopped and ugly and overwhelming"). Shown
    /// three layouts as real screens, he chose "Mix of B and C": B's Letters | Learn switch, with C's
    /// compact two-across buttons on the Learn side. Letters is the alphabet as it was, the numbers,
    /// signs and non-Arabic letters still at its foot ("Keep them at the bottom"); Learn is every
    /// study page, a section per shelf. The watch keeps the shelves above its letters.
    private enum Pane: String {
        case letters, learn
    }

    /// Remembered, so the screen opens on the side it was left on.
    @AppStorage("arabicAlphabetPane") private var paneRaw = Pane.letters.rawValue

    private var pane: Pane {
        #if os(iOS)
        return Pane(rawValue: paneRaw) ?? .letters
        #else
        return .letters
        #endif
    }

    @ViewBuilder
    private var topSections: some View {
        #if os(iOS)
        paneSwitch
        if pane == .learn { learnSections }
        #else
        shelfSections
        #endif
    }

    #if os(iOS)
    /// The switch itself, on the page's ground rather than in a card: a plain binding, because an
    /// animated one makes the segmented indicator slide, snap back and slide again
    /// (`SettingsQuranView.arabicFontPicker`).
    private var paneSwitch: some View {
        Section {
            Picker(String(localized: "Arabic Alphabet"), selection: Binding(
                get: { pane },
                set: { new in
                    settings.hapticFeedback()
                    paneRaw = new.rawValue
                }
            )) {
                Text("Letters").tag(Pane.letters)
                Text("Learn").tag(Pane.learn)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }

    /// Every study page, a section per shelf, its pages as compact buttons two across (one across
    /// at the accessibility sizes). The ids sit on the headers: `-arabicScrollTo shelf_<first page>`.
    @ViewBuilder
    private var learnSections: some View {
        InPicturesSection(warm: { await QuranLettersView.warm() }) {
            NavigationLink(destination: LazyDestination { ArabicTopicDestination(id: ArabicTopicCatalog.quranLettersID) }) {
                PictureDoorLabel(title: String(localized: "Letters in the Quran"),
                                 caption: String(localized: "The wall of letters, the mouth, and how every ayah ends")) {
                    LetterWallPlate(accent: settings.accentColor.color)
                }
            }
        }

        ForEach(ArabicTopicCatalog.shelves) { shelf in
            Section {
                ArabicTopicPillGrid(topics: shelf.topics,
                                    columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2) { topic in
                    openDoor { door = .topic(topic.id) }
                }
            } header: {
                SectionIconHeader(shelf.section.title.localizedUppercase, icon: shelf.systemImage)
                    .id("shelf_" + (shelf.topics.first?.id ?? ""))
            }
        }
    }
    #endif

    @ViewBuilder
    private var mainLetterSections: some View {
        if searchText.isEmpty, pane == .letters {
            standardLetterSections

            countedLetterSection(String(localized: "SPECIAL ARABIC LETTERS"), otherArabicLetters, icon: "sparkles")

            // On the watch the pages follow the letters, and the numbers, the signs and the non-Arabic letters
            // are three of those pages: drawn again under their own rows they were four more screens.
            #if os(watchOS)
            shelfSections
            #else
            // The numbers and the Quran signs are back under the special letters, where they were until
            // 2026-11-30 (Abu, 2026-12-01: "After special Arabic letters return to what it was how there
            // were numbers and signs but now there's an easier way to reach it"): their buttons in the
            // NUMBERS & SIGNS section of the Learn side stay as the short way to them, and the non-Arabic
            // letters got one too. They stayed here through the 2026-12-08 redesign ("Keep them at the
            // bottom"). The shapes, the vowel letters and hamzatul waSl are Learn pages only, and the
            // practice, the grammar and Quran Words are Islam resources of their own.
            Section {
                ArabicNumberCollection(gridMode: isGridMode)
            } header: {
                ResourceSectionHeader(String(localized: "ARABIC NUMBERS"), count: numbers.count, icon: HeaderSymbol.arabicNumbers)
            }

            Section {
                QuranSignsSectionContent(accentColor: settings.accentColor.color)
            } header: {
                ResourceSectionHeader(String(localized: "QURAN SIGNS"), icon: "book.closed")
            }

            countedLetterSection(String(localized: "NON-ARABIC LETTERS"), nonArabicArabicScriptLetters, icon: "globe",
                                 footer: Self.nonArabicLettersFooter)
            #endif
        }
    }

    /// One topic of the catalogue as a link row: the row a search result draws, with the shelf it
    /// sits on as its eyebrow. The same `ArabicTopic` feeds the shelf's tile, so a tile and its
    /// search result can never say different things.
    private func topicRow(_ topic: ArabicTopic, inSearch: Bool = false) -> some View {
        NavigationLink(destination: LazyDestination { ArabicTopicDestination(id: topic.id) }) {
            ArabicTopicLinkLabel(specimen: topic.specimen, title: topic.title, caption: topic.caption,
                                 eyebrow: inSearch ? topic.section.title : nil, face: topic.face)
        }
        .tint(settings.accentColor.color)
    }

    /// Three tiles to a row on the phone, two on the watch and at the accessibility text sizes (three
    /// across truncated every title there: "Letter Fami...", "Default Tas...", 2026-09-27).
    private var shelfColumns: Int {
        #if os(watchOS)
        return 2
        #else
        return dynamicTypeSize.isAccessibilitySize ? 2 : 3
        #endif
    }

    /// Everything on the screen that is not a letter, as titled grids at the very top
    /// (`ArabicTopicCatalog.shelves`; Abu, 2026-11-30: "put it above at the top ... make them pretty
    /// and make them grid"). Below twenty-eight letters nobody found them. Buttons writing the one
    /// `door`, not links: the tiles of a row share a List row. The watch's: the phone moved them to
    /// the Learn side of its switch on 2026-12-08 (`learnSections`).
    private var shelfSections: some View {
        ForEach(ArabicTopicCatalog.shelves) { shelf in
            Section {
                #if os(watchOS)
                // A row a page, the watch's one index row: two tiles across cut every caption short.
                ForEach(shelf.topics) { topicRow($0) }
                #else
                ArabicShelfRows(topics: shelf.topics, columns: shelfColumns) { topic in
                    openDoor { door = .topic(topic.id) }
                }
                #endif
            } header: {
                // The id on the HEADER, the one row a Section has: `-arabicScrollTo shelf_<first tile>`
                // brings a shelf to the top (a Section has no scroll identity of its own).
                SectionIconHeader(shelf.section.title.localizedUppercase, icon: shelf.systemImage)
                    .id("shelf_" + (shelf.topics.first?.id ?? ""))
            }
        }
    }

    @ViewBuilder
    private var standardLetterSections: some View {
        switch grouping {
        case .alphabetical:
            countedLetterSection(String(localized: "LETTERS"), standardArabicLetters, shuffle: true, sorts: true)
        case .shape:
            // The families have titles of their own: the letters' title stays over them, for the pill.
            #if os(iOS)
            Section(header: SectionPillHeader(title: String(localized: "LETTERS"), count: standardArabicLetters.count,
                                              icon: HeaderSymbol.arabicLetters, sortPill: AnyView(groupingPill))) { }
            #endif
            ForEach(similarityGroups.indices, id: \.self) { idx in
                let group = similarityGroups[idx]
                let header = idx == 0 ? String(localized: "VOWEL LETTERS") : Self.similarityHeader(for: group)
                countedLetterSection(header, group.compactMap { letterData(for: $0) })
            }
        case .axis(let axis):
            axisBanner(axis)

            ForEach(shownFamilies(of: axis)) { family in
                familySection(family)
            }

            // The letters no family of this axis claims, so the alphabet is always all there.
            if focusedFamilyID == nil {
                let rest = LetterTraits.unclaimedLetters(of: axis).compactMap { letterData(for: $0) }
                if !rest.isEmpty {
                    countedLetterSection(axis.restTitle.localizedUppercase, rest, footer: axis.restNote)
                }
            }
        }
    }

    /// The families of `axis` on show: all of them, or the one a banner chip narrowed it to.
    private func shownFamilies(of axis: LetterAxis) -> [LetterFamily] {
        guard let focusedFamilyID, axis.families.contains(where: { $0.id == focusedFamilyID }) else {
            return axis.families
        }
        return axis.families.filter { $0.id == focusedFamilyID }
    }

    /// One family of the active grouping: its name in both languages over its letters, with what
    /// the letters share underneath and an info button that opens the family's own page.
    private func familySection(_ family: LetterFamily) -> some View {
        Section {
            letterCollection(family.letters.compactMap { letterData(for: $0) })
        } header: {
            HStack(alignment: .center, spacing: 8) {
                // The family's symbol, as every header on a resource carries one (Design Grammar section 9).
                Image(systemName: family.systemImage)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text("\(family.displayName.localizedUppercase) \u{00B7} \(family.displayMeaning.localizedUppercase)")

                    Text(family.arabic)
                        .islamArabicFace(base: 13, relativeTo: .footnote)
                        .font(.footnote)
                        .foregroundColor(family.legendColor ?? settings.accentColor.color)
                        .textCase(nil)
                }

                Spacer(minLength: 8)

                CountPill(count: family.letters.count)

                Image(systemName: "info")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(settings.accentColor.color)
                    .frame(width: SectionPillHeader.pillHeight, height: SectionPillHeader.pillHeight)
                    .contentSurface(circle: true)
                    .onTapGesture {
                        settings.hapticFeedback()
                        openDoor { door = .family(family) }
                    }
                    .accessibilityLabel("About \(family.displayName)")
                    .accessibilityAddTraits(.isButton)
            }
        } footer: {
            Text(family.summary)
        }
    }

    /// What the active grouping IS, above the letters it regroups: its name in both languages, a
    /// chip per axis of its shelf (the rule picker), the question it asks, a chip per family to
    /// narrow the alphabet to just that one, and the way back.
    private func axisBanner(_ axis: LetterAxis) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                bannerHeading(axis)

                // The shelf's axes, as chips (Abu, 2026-09-22: the menu names the shelf, the page
                // picks the axis, "one can customize it in that row"). EVERY axis of the shelf, Heavy
                // or Light included: it keeps its own menu button, but the Tajweed Rules row is the
                // one place all the rules sit together (Abu, 2026-10-22: "a tajweed filter and it has
                // like qalqalah nuun sakinah meem sakinah etc").
                let siblings = axis.shelf.axes
                if siblings.count > 1 {
                    chipRow(selected: axis.id) {
                        ForEach(siblings) { sibling in
                            axisChip(sibling, isOn: sibling == axis) {
                                setGrouping(.axis(sibling))
                            }
                            .id(sibling.id)
                        }
                    }
                }

                Text(axis.question)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                chipRow(selected: focusedFamilyID ?? Self.allFamiliesChipID) {
                    familyChip(title: String(localized: "All"), systemImage: "square.grid.2x2", isOn: focusedFamilyID == nil, tint: nil) {
                        focusedFamilyID = nil
                    }
                    .id(Self.allFamiliesChipID)

                    ForEach(axis.families) { family in
                        familyChip(title: family.displayName, systemImage: family.systemImage,
                                   isOn: focusedFamilyID == family.id, tint: family.legendColor) {
                            focusedFamilyID = focusedFamilyID == family.id ? nil : family.id
                        }
                        .id(family.id)
                    }
                }

                // Inside the banner, not rows of their own: as two more rows the banner was taller
                // than the letters it introduces.
                HStack(spacing: 8) {
                    bannerAction(String(localized: "About These Families"), systemImage: "book") {
                        openDoor { door = .axes(title: axis.title, axes: [axis]) }
                    }

                    bannerAction(String(localized: "Alphabetical"), systemImage: "arrow.uturn.backward") {
                        setGrouping(.alphabetical)
                    }
                }
                // The two buttons one height when a title takes two lines.
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 4)
            .id(Self.groupingTopID)
        } header: {
            // The pill says what they are grouped by; the shelf's name joins it while the banner carries
            // the shelf's chips ("GROUPED BY · TAJWEED RULES").
            SectionHeaderLine(axis.shelf.axes.count > 1
                              ? String(localized: "GROUPED BY \u{00B7} \(axis.shelf.transliteration.localizedUppercase)")
                              : String(localized: "GROUPED BY"),
                              icon: "rectangle.3.group") {
                #if os(iOS)
                groupingPill
                #endif
            }
        }
    }

    /// The "All" chip's scroll id on the family row.
    private static let allFamiliesChipID = "all-families"

    /// The axis's names: the English title over the transliteration beside the icon, with the Arabic
    /// term opposite them when the three fit on one line and under them when they do not. Beside
    /// the title a long one (the noon sakinah's) squeezed the English into a two-word column; alone
    /// on a trailing line of its own it left a gap the width of the banner.
    ///
    /// Phone only, as `LetterTraitRow`'s heading is: `ViewThatFits` with two children does not
    /// back-deploy on the watch.
    @ViewBuilder
    private func bannerHeading(_ axis: LetterAxis) -> some View {
        #if os(iOS)
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 12) {
                    AccentIconChip(systemImage: axis.systemImage, size: 34)
                    bannerNames(axis)
                    Spacer(minLength: 16)
                    bannerArabic(axis)
                }

                stackedBannerHeading(axis)
            }
        } else {
            stackedBannerHeading(axis)
        }
        #else
        stackedBannerHeading(axis)
        #endif
    }

    private func stackedBannerHeading(_ axis: LetterAxis) -> some View {
        HStack(alignment: .top, spacing: 12) {
            AccentIconChip(systemImage: axis.systemImage, size: 34)

            VStack(alignment: .leading, spacing: 4) {
                bannerNames(axis)
                bannerArabic(axis)
            }

            Spacer(minLength: 0)
        }
    }

    private func bannerNames(_ axis: LetterAxis) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(axis.title)
                .font(.headline)

            Text(axis.transliteration)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private func bannerArabic(_ axis: LetterAxis) -> some View {
        Text(axis.arabic)
            .font(settings.useFontArabic ? settings.scalableIslamArabicFont(base: 21, relativeTo: .title3) : .title3)
            .arabicFontDesign(custom: settings.useFontArabic && settings.islamUsesCustomArabicFace)
            .foregroundColor(settings.accentColor.color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    /// A row of chips that keeps the selected one in view. The row scrolls, and the chip the menu
    /// or last time's choice lands on can sit past the trailing edge: on the Madd page the two
    /// chips in view were both unselected, which read as nothing chosen.
    private func chipRow<Content: View>(selected: String, @ViewBuilder content: () -> Content) -> some View {
        let chips = content()
        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) { chips }
                    .padding(.vertical, 1)
            }
            // A hop: at onAppear the chips are not laid out yet, and on a change the new chips are
            // not either.
            .onAppear { DispatchQueue.main.async { proxy.scrollTo(selected, anchor: .center) } }
            .onChange(of: selected) { id in
                DispatchQueue.main.async { withAnimation(.easeInOut) { proxy.scrollTo(id, anchor: .center) } }
            }
        }
    }

    private func bannerAction(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.caption.weight(.semibold))

                // The pair are equals: a long title wraps rather than shrinking beside the short one
                // (Abu, 2026-12-10: "it's chopped").
                Text(title)
                    .font(.caption.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .wrapOnPhone(watchScale: 0.7)
            }
            .foregroundColor(settings.accentColor.color)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 8)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .conditionalGlassEffect(clear: true, rectangle: true)
        }
        .buttonStyle(.plain)
    }

    private func familyChip(title: String, systemImage: String, isOn: Bool, tint: Color?, action: @escaping () -> Void) -> some View {
        let color = tint ?? settings.accentColor.color
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { action() }
        } label: {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundColor(isOn ? .white : color)
                .background(Capsule().fill(isOn ? color : color.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// A chip for one axis of the active shelf: outlined, unlike the tinted family chips under it,
    /// because the two rows ask different questions (which axis, then which family).
    private func axisChip(_ axis: LetterAxis, isOn: Bool, action: @escaping () -> Void) -> some View {
        let color = settings.accentColor.color
        return Button {
            action()
        } label: {
            Label(axis.shortTitle, systemImage: axis.systemImage)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundColor(isOn ? .white : color)
                .background(Capsule().fill(isOn ? color : Color.clear))
                .overlay(Capsule().strokeBorder(color.opacity(isOn ? 0 : 0.45), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    #if os(iOS)
    /// How the letters are ordered, beside their title (Abu, 2026-12-26: "bring back the sort ... or let's do it
    /// similar to how Quran sort works").
    private var groupingPill: some View {
        ListSortPill(grouping.title) { groupingMenuItems }
    }

    /// The grouping menu, FLAT (Abu, 2026-09-22: "don't make them a menu in a menu"): the quick
    /// groupings, alphabetical, similar shapes, heavy or light and (since 2026-11-30) sun and moon
    /// letters, then one button per tajweed shelf (Makharij, Sifaat, Tajweed Rules). A shelf button lands on the
    /// shelf's remembered axis, and the banner above the letters carries a chip for each axis on that
    /// shelf, so the choice inside a shelf is made on the page, not in a submenu. Each SHELF is named
    /// in English AND Arabic (Abu, 2026-09-20): the Arabic term is the one a teacher will use. The
    /// groupings above the divider are English only, see `groupingButton`.
    ///
    /// Qalqalah was a button of its own here for a day (2026-10-22, "add qalqalah section"); the same
    /// day Abu asked for "a tajweed filter and it has like qalqalah nuun sakinah meem sakinah etc"
    /// instead, which is the Tajweed Rules shelf with Qalqalah as its first axis.
    @ViewBuilder
    private var groupingMenuItems: some View {
        MenuChoiceRows(String(localized: "Order"),
                       choices: ([.alphabetical, .shape] + Self.quickAxes.map(Grouping.axis)).map {
                           MenuChoice($0, $0.title, systemImage: $0.icon)
                       },
                       selection: grouping, choose: setGrouping)

        Section(String(localized: "Tajweed")) {
            ForEach(LetterAxis.Shelf.allCases) { shelf in
                shelfButton(shelf)
            }
        }
    }

    private func shelfButton(_ shelf: LetterAxis.Shelf) -> some View {
        Button {
            setGrouping(.axis(preferredAxis(of: shelf)))
        } label: {
            Label("\(shelf.transliteration.shownMarks) \u{00B7} \(shelf.arabic)",
                  systemImage: isOnShelf(shelf) ? "checkmark" : shelfIcon(shelf))
        }
    }

    private func shelfIcon(_ shelf: LetterAxis.Shelf) -> String {
        switch shelf {
        case .place: return "mouth"
        case .qualities: return "waveform"
        case .rules: return "text.book.closed"
        }
    }

    #endif

    @ViewBuilder
    private var searchResultsSection: some View {
        if !searchText.isEmpty {
            // ONE scan per pass: the rows and the count pill share the same merged result list -
            // as two separate accesses each computed property re-filtered every letter per keystroke.
            let results = filteredStandardForMode + filteredOther
            let topics = matchingTopics
            let families = matchingFamilies
            if !topics.isEmpty {
                Section(header: ResourceSectionHeader(String(localized: "TOPICS"), count: topics.count, icon: "magnifyingglass")) {
                    ForEach(topics) { topic in
                        topicRow(topic, inSearch: true)
                    }
                }
            }
            if !families.isEmpty {
                Section(header: ResourceSectionHeader(String(localized: "LETTER FAMILIES"), count: families.count,
                                                      icon: "magnifyingglass")) {
                    ForEach(families) { family in
                        LetterFamilyLink(family: family) {
                            LetterTraitRow(
                                systemImage: family.systemImage,
                                tint: family.legendColor,
                                title: family.title,
                                arabic: family.arabic,
                                caption: family.summary,
                                letters: family.letters
                            )
                        }
                    }
                }
            }
            // A query that found a topic or a family but no letter has its answer above: no empty
            // letters section under it saying so.
            if !results.isEmpty || (topics.isEmpty && families.isEmpty) {
                Section {
                    if results.isEmpty {
                        #if os(iOS)
                        EmptyStateView(aiHits.isEmpty
                                       ? String(localized: "No letters match your search.")
                                       : String(localized: "No keyword matches. See the AI results above."),
                                       symbol: "magnifyingglass", size: aiHits.isEmpty ? .page : .row)
                        #else
                        EmptyStateView("No letters match your search.", symbol: "magnifyingglass", size: .page)
                        #endif
                    } else {
                        letterCollection(results)
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "ARABIC SEARCH RESULTS"), count: results.count,
                                          icon: "magnifyingglass")
                }
            }
        }
    }

    private func letterData(for glyph: String) -> LetterData? {
        standardArabicLetters.first { $0.letter == glyph }
            ?? otherArabicLetters.first { $0.letter == glyph }
            ?? nonArabicArabicScriptLetters.first { $0.letter == glyph }
    }
}

/// The bottom bar of an Arabic study page: the letters' size, and the page's Share beside it, where every
/// page's Share stands (`SearchBarWithShare`).
struct ArabicSizeBar: View {
    /// The page's topic (`ArabicTopicCatalog`), whose link Share sends.
    let topicID: String

    /// The slider's height, so what stands beside it is as tall.
    static let height: CGFloat = 42

    var body: some View {
        HStack(spacing: 8) {
            ArabicSizeSlider()

            #if os(iOS)
            if let topic = ArabicTopicCatalog.topic(id: topicID), let link = AppLink(key: "arabic", value: topicID) {
                ShareCircleButton(share: PageShare(link: link, title: topic.title), side: Self.height)
            }
            #endif
        }
    }
}

/// Bottom size control shared by the Arabic Alphabet list and the per-letter detail. Drives
/// `settings.arabicLetterSizeIndex`, which both screens apply as a Dynamic-Type floor that many steps ABOVE
/// the size they already read at (`arabicLetterTypeFloor(steps:)`). Position 0 is no floor at all - the
/// alphabet then renders at whatever size the device is set to.
struct ArabicSizeSlider: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    private var maxIndex: Int { Settings.arabicLetterSizeSteps }

    private var indexBinding: Binding<Double> {
        Binding(
            get: { Double(min(max(settings.arabicLetterSizeIndex, 0), maxIndex)) },
            set: { settings.arabicLetterSizeIndex = min(max(Int($0.rounded()), 0), maxIndex) }
        )
    }

    private func step(by delta: Int) {
        let next = min(max(settings.arabicLetterSizeIndex + delta, 0), maxIndex)
        guard next != settings.arabicLetterSizeIndex else { return }
        settings.hapticFeedback()
        settings.arabicLetterSizeIndex = next
    }

    var body: some View {
        HStack(spacing: 10) {
            sizeStepButton(systemImage: "textformat.size.smaller", delta: -1, enabled: settings.arabicLetterSizeIndex > 0)

            Slider(value: indexBinding, in: 0...Double(maxIndex), step: 1) { editing in
                if !editing { settings.hapticFeedback() }
            }
            .tint(settings.accentColor.color)

            sizeStepButton(systemImage: "textformat.size.larger", delta: 1, enabled: settings.arabicLetterSizeIndex < maxIndex)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .conditionalGlassEffect()
        // Keep the control itself a stable size regardless of the floor it sets for the content.
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Letter size")
    }

    private func sizeStepButton(systemImage: String, delta: Int, enabled: Bool) -> some View {
        Button {
            step(by: delta)
        } label: {
            Image(systemName: systemImage)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(enabled ? settings.accentColor.color : Color.secondary)
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// The alphabet seen through one harakah at a time - the transpose of the per-letter detail, which shows one
/// letter carrying every harakah. Pick a mark and all 28 letters (plus the hamza) are rendered with it.
///
/// Shaddah is the exception: on its own it only says "double this letter", and in real words it always carries
/// a vowel with it, so selecting it reveals the four readings (bare, then with fatha / damma / kasra) and every
/// letter becomes tappable to see its own three side by side.
// MARK: - Shelves

/// A shelf's tiles in rows: the alphabet's grids and the Arabic Grammar resource's (2026-11-30).
/// `columns` to a row; a shelf shorter than a row, and a row left with a single tile, draws its tiles
/// wide, one to a row, laid out sideways so the width is used. The whole shelf is ONE List row: as
/// rows of their own, each pair of them showed a hairline seam between their backgrounds even with
/// the separator hidden (the Islam tab's grid shares one row with its banner for the same reason).
struct ArabicShelfRows: View {
    let topics: [ArabicTopic]
    let columns: Int
    /// The tile's caption: the topic's own, unless the screen has a live one (the Reading Test's).
    var caption: (ArabicTopic) -> String = { $0.caption }
    let open: (ArabicTopic) -> Void

    var body: some View {
        let rows: [[ArabicTopic]] = topics.count < columns ? topics.map { [$0] } : topics.chunked(into: columns)
        VStack(spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                if row.count == 1, let topic = row.first {
                    ArabicShelfTile(topic: topic, caption: caption(topic), wide: true) { open(topic) }
                } else {
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(row) { topic in
                            ArabicShelfTile(topic: topic, caption: caption(topic)) { open(topic) }
                        }
                    }
                    // Equal heights when one caption wraps and its neighbours do not.
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// One topic as a tile: its specimen in the accent over its title and caption, on the same clear glass
/// as the letter tiles under it (a flat accent wash made the shelf read as foreign to the page, Abu,
/// 2026-10-20). Wide, it lies sideways: the specimen in its box, the words beside it, a chevron.
/// A Button, not a link: the tiles of a row share one List row, and a row may hold only one link.
struct ArabicShelfTile: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let topic: ArabicTopic
    let caption: String
    var wide = false
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            if wide { wideLabel } else { tileLabel }
        }
        .buttonStyle(.plain)
        .pointerHighlight()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(topic.title). \(caption)")
        .accessibilityAddTraits(.isButton)
    }

    private var tileLabel: some View {
        VStack(spacing: 3) {
            specimen(base: 22, relativeTo: .title3)
                .frame(height: 30)

            // Wrap, never shrink: on one line shrinking to fit, "Alif MaqSoorah or Yaa" came out a size
            // smaller than its neighbours, and a caption cut off mid-sentence (2026-11-30). A row
            // takes the height of its tallest tile.
            Text(topic.title)
                .font(.caption.weight(.semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
                .minimumScaleFactor(0.9)
                .fixedSize(horizontal: false, vertical: true)

            Text(caption)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 3)
                .minimumScaleFactor(0.9)
                .fixedSize(horizontal: false, vertical: true)
        }
        // The row fixes its height at the tallest tile; each tile fills it (top-aligned).
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .contentSurface(clear: true, rectangle: true, inRow: true)
    }

    private var wideLabel: some View {
        HStack(alignment: .center, spacing: 12) {
            specimen(base: 24, relativeTo: .title2)
                .frame(width: 46, height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(appearance.accent.opacity(0.12))
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(topic.title)
                    .font(.body.weight(.semibold))
                    .foregroundColor(.primary)

                Text(caption)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundColor(Color.secondary.opacity(0.6))
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .contentSurface(clear: true, rectangle: true, inRow: true)
        .contentShape(Rectangle())
    }

    /// The specimen, accent-tinted, in the face the topic asks for.
    private func specimen(base: CGFloat, relativeTo style: Font.TextStyle) -> some View {
        Text(topic.specimen)
            .font(font(base: base, relativeTo: style))
            .arabicFontDesign(custom: usesCustomFace)
            .foregroundColor(appearance.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
    }

    private func font(base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        switch topic.face {
        case .uthmani: return Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
        case .reader where appearance.useFontArabic: return appearance.islamArabicFont(base: base, relativeTo: style)
        case .dotted where dottedUsesReaderFace: return appearance.islamArabicFont(base: base, relativeTo: style)
        case .reader, .plain, .dotted: return .system(style)
        }
    }

    /// `.dotted` in the reader's face: only when that face keeps a final yaa's dots.
    private var dottedUsesReaderFace: Bool {
        appearance.useFontArabic && arabicFaceDrawsEveryDot(appearance.islamArabicFontName)
    }

    private var usesCustomFace: Bool {
        switch topic.face {
        case .uthmani: return true
        case .reader: return appearance.useFontArabic && appearance.islamUsesCustomArabicFace
        case .plain: return false
        case .dotted: return dottedUsesReaderFace && appearance.islamUsesCustomArabicFace
        }
    }
}

// MARK: - The Learn side

/// The Arabic of a topic in the face it asks for: the mushaf's for a shape only that face draws, the
/// reader's chosen face, or the plain system face for digits and letters outside Arabic. Unmarked text
/// whose point is a final yaa's dots (`.dotted`) takes the reader's face when it dots a final ي.
private struct ArabicSpecimenText: View {
    @Environment(\.appearance) private var appearance
    let text: String
    let face: ArabicTopicLinkLabel.Face
    let base: CGFloat
    let style: Font.TextStyle

    var body: some View {
        Text(text)
            .font(font)
            .arabicFontDesign(custom: usesCustomFace)
            .foregroundColor(appearance.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
    }

    private var font: Font {
        switch face {
        case .uthmani: return Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
        case .reader where appearance.useFontArabic: return appearance.islamArabicFont(base: base, relativeTo: style)
        case .dotted where dottedUsesReaderFace: return appearance.islamArabicFont(base: base, relativeTo: style)
        case .reader, .plain, .dotted: return .system(style)
        }
    }

    private var dottedUsesReaderFace: Bool {
        appearance.useFontArabic && arabicFaceDrawsEveryDot(appearance.islamArabicFontName)
    }

    private var usesCustomFace: Bool {
        switch face {
        case .uthmani: return true
        case .reader: return appearance.useFontArabic && appearance.islamUsesCustomArabicFace
        case .plain: return false
        case .dotted: return dottedUsesReaderFace && appearance.islamUsesCustomArabicFace
        }
    }
}

/// A section's pages as compact buttons, `columns` across, the whole grid ONE List row (as rows of
/// their own, each pair showed a hairline seam, see `ArabicShelfRows`). A short last row keeps its
/// buttons their width rather than stretching one across: every button on the side is the same size.
struct ArabicTopicPillGrid: View {
    let topics: [ArabicTopic]
    let columns: Int
    let open: (ArabicTopic) -> Void

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(topics.chunked(into: columns).enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 8) {
                    ForEach(row) { topic in
                        ArabicTopicPill(topic: topic) { open(topic) }
                    }
                    ForEach(row.count..<columns, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
                // Equal heights when one title wraps and its neighbour does not.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}

/// One page as a compact button: its Arabic in a small tinted box beside its title, no caption. The
/// small shelf tiles carried a caption of up to three lines at the smallest size, and cut it off
/// ("When alif, waaw and yaa are vowels, and when conson..."); the page itself says what it holds.
/// A Button, not a link: the buttons of a section share one List row.
struct ArabicTopicPill: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let topic: ArabicTopic
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            HStack(spacing: 10) {
                ArabicSpecimenText(text: topic.specimen, face: topic.face, base: 18, style: .title3)
                    // The box is a fixed size: at the accessibility sizes three letters ran past even
                    // the 0.4 shrink floor and truncated ("...ص").
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .frame(width: 32, height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(appearance.accent.opacity(0.12))
                    )
                    .accessibilityHidden(true)

                // Wraps, never shrinks: a title shrunk to fit came out a size smaller than its
                // neighbours ("Alif MaqSoorah or Yaa", 2026-11-30).
                Text(topic.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 3)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(8)
            .contentShape(Rectangle())
            .contentSurface(clear: true, rectangle: true, inRow: true)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(topic.title). \(topic.caption)")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Numbers and signs

/// The Arabic digits, a page of their own since 2026-11-30 (the NUMBERS & SIGNS shelf opens it), and a
/// section under the special letters again since 2026-12-01. Rows or tiles, as the alphabet is.
struct ArabicNumbersView: View {
    private let settings = Settings.shared
    /// The letters' size, Hide English and the font, which the example rows are handed (2026-12-27): changed in
    /// Settings, they stayed as they were on this page.
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        List {
            Section {
                ArabicNumberCollection(gridMode: settings.islamGridMode)
            } header: {
                ResourceSectionHeader(String(localized: "ZERO TO TEN"), icon: HeaderSymbol.arabicNumbers)
            }
            .themedListRowBackground()

            // Past ten (Abu, 2026-12-25: "add Arabic numbers in Arabic alphabet"): the same rows and tiles,
            // then how a number is put together, and numbers as the Quran says them.
            Section {
                ArabicNumberCollection(gridMode: settings.islamGridMode, items: largerNumbers)
            } header: {
                ResourceSectionHeader(String(localized: "ELEVEN AND BEYOND"), icon: "plus.circle")
            } footer: {
                Text("Thirteen to nineteen are a unit and then ten: thalāthata ʿashar, thirteen. The tens end in -ūn, which becomes -īn in the a-case and the i-case: ʿishrūn, ʿishrīn.")
            }
            .themedListRowBackground()

            writtenAndSaidSection
                .themedListRowBackground()

            inTheQuranSection
                .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle("Arabic Numbers")
    }

    /// How a number is written (digits left to right) and said (units before tens).
    private var writtenAndSaidSection: some View {
        Section {
            ArabicExampleRow(arabic: "١٤٤٧", transliteration: "1447",
                             note: String(localized: "The digits run left to right, thousands first, even in the middle of a line that runs right to left"))
            ArabicExampleRow(arabic: "خَمسَةٌ وَعِشرُون", transliteration: "khamsatun wa-ʿishrūn",
                             note: String(localized: "Twenty-five is said five and twenty: the unit comes before the ten"))
            ArabicExampleRow(arabic: "مِئَةٌ وَخَمسَةٌ وَعِشرُون", transliteration: "miʾatun wa-khamsatun wa-ʿishrūn",
                             note: String(localized: "One hundred and twenty-five: the hundred first, then the unit, then the ten"))

            VStack(alignment: .leading, spacing: 6) {
                ArticleBullet(String(localized: "- **One and two** follow the noun like an adjective, and the noun alone is usually enough: kitāb is one book, and kitābān is two."))
                ArticleBullet(String(localized: "- **Three to ten** go before a plural: thalāthatu kutub, three books."))
                ArticleBullet(String(localized: "- **Eleven and up** go before a singular: ʿishrūna kitāban, twenty books."))
            }
            .font(.prose)
        } header: {
            ResourceSectionHeader(String(localized: "WRITTEN AND SAID"), icon: "pencil.line")
        } footer: {
            Text("These digits are the ones the Arab East writes. Persian and Urdu draw four, five and six differently (۴ ۵ ۶), and the Arab West writes 1 2 3, the shapes Europe learned from it.")
        }
    }

    /// Numbers the way the Quran says them, each the Hafs text's own letters.
    private var inTheQuranSection: some View {
        Section {
            quranNumber("\u{0633}\u{064E}\u{0628}\u{06E1}\u{0639}\u{064E} \u{0644}\u{064E}\u{064A}\u{064E}\u{0627}\u{0644}\u{0656} \u{0648}\u{064E}\u{062B}\u{064E}\u{0645}\u{064E}\u{0670}\u{0646}\u{0650}\u{064A}\u{064E}\u{0629}\u{064E} \u{0623}\u{064E}\u{064A}\u{0651}\u{064E}\u{0627}\u{0645}\u{064D}",
                        reading: "sabʿa layālin wa-thamāniyata ayyām",
                        note: String(localized: "Seven nights and eight days (69:7): three to ten take the opposite gender, so the number has no ة before a feminine word and has one before a masculine word"),
                        surah: 69, ayah: 7)
            quranNumber("\u{0623}\u{064E}\u{062D}\u{064E}\u{062F}\u{064E} \u{0639}\u{064E}\u{0634}\u{064E}\u{0631}\u{064E} \u{0643}\u{064E}\u{0648}\u{06E1}\u{0643}\u{064E}\u{0628}\u{0657}\u{0627}",
                        reading: "aḥada ʿashara kawkabā",
                        note: String(localized: "Eleven stars (12:4): after eleven to ninety-nine the counted word is singular, with the fatḥah tanwīn"),
                        surah: 12, ayah: 4)
            quranNumber("\u{0671}\u{062B}\u{06E1}\u{0646}\u{064E}\u{0627} \u{0639}\u{064E}\u{0634}\u{064E}\u{0631}\u{064E} \u{0634}\u{064E}\u{0647}\u{06E1}\u{0631}\u{0657}\u{0627}",
                        reading: "ithnā ʿashara shahrā",
                        note: String(localized: "Twelve months (9:36)"),
                        surah: 9, ayah: 36)
            quranNumber("\u{062A}\u{0650}\u{0633}\u{06E1}\u{0639}\u{064E}\u{0629}\u{064E} \u{0639}\u{064E}\u{0634}\u{064E}\u{0631}\u{064E}",
                        reading: "tisʿata ʿashar",
                        note: String(localized: "Nineteen (74:30): nine, then ten"),
                        surah: 74, ayah: 30)
            quranNumber("\u{0623}\u{064E}\u{0631}\u{06E1}\u{0628}\u{064E}\u{0639}\u{0650}\u{064A}\u{0646}\u{064E} \u{0644}\u{064E}\u{064A}\u{06E1}\u{0644}\u{064E}\u{0629}\u{0657}",
                        reading: "arbaʿīna laylah",
                        note: String(localized: "Forty nights (7:142): a ten in the a-case ends in -īn"),
                        surah: 7, ayah: 142)
            quranNumber("\u{062B}\u{064E}\u{0644}\u{064E}\u{0670}\u{062B}\u{064E} \u{0645}\u{0650}\u{0627}\u{0652}\u{0626}\u{064E}\u{0629}\u{0656} \u{0633}\u{0650}\u{0646}\u{0650}\u{064A}\u{0646}\u{064E}",
                        reading: "thalātha miʾatin sinīn",
                        note: String(localized: "Three hundred years (18:25): the muṣḥaf writes a hundred with an alif that is not read"),
                        surah: 18, ayah: 25)
            quranNumber("\u{0623}\u{064E}\u{0644}\u{06E1}\u{0641}\u{064E} \u{0633}\u{064E}\u{0646}\u{064E}\u{0629}\u{064D} \u{0625}\u{0650}\u{0644}\u{0651}\u{064E}\u{0627} \u{062E}\u{064E}\u{0645}\u{06E1}\u{0633}\u{0650}\u{064A}\u{0646}\u{064E} \u{0639}\u{064E}\u{0627}\u{0645}\u{0657}\u{0627}",
                        reading: "alfa sanatin illā khamsīna ʿāmā",
                        note: String(localized: "A thousand years less fifty (29:14): after a thousand the counted word is singular, with a kasrah"),
                        surah: 29, ayah: 14)

            // The grammar behind the rows above, one page of Grammar Foundations. A row of its own (one link a row).
            NavigationLink(destination: LazyDestination { GrammarFoundationPageView(topic: .numbers) }) {
                Label("Why the Counted Word Changes", systemImage: "book")
                    .font(.prose)
                    .foregroundColor(settings.accentColor.color)
            }
        } header: {
            ResourceSectionHeader(String(localized: "NUMBERS IN THE QURAN"), icon: "book.closed")
        }
    }

    /// One counted phrase from the Quran in the mushaf's hand, said by the reciter.
    private func quranNumber(_ arabic: String, reading: String, note: String, surah: Int, ayah: Int) -> some View {
        ArabicExampleRow(arabic: arabic, transliteration: reading, note: note,
                         fontName: Settings.hafsUthmaniFontName,
                         recited: RecitedPlace(surah: surah, ayah: ayah, words: arabic))
    }
}

/// The eleven numerals: the Arabic Numbers page's one section and the alphabet's ARABIC NUMBERS
/// section, one view so the two never disagree.
struct ArabicNumberCollection: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// The alphabet's grid toggle, passed in rather than read here: a view with no input that changes
    /// would keep its old layout when the toggle flips.
    let gridMode: Bool
    /// Which numbers: the eleven numerals, or the page's eleven and beyond.
    var items = numbers
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Tiles in the alphabet's grid mode, rows otherwise.
    var body: some View {
        #if os(iOS)
        if gridMode {
            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
            // each self-sizing pass, which iOS 26 traps on. Eleven numerals, right to left like the
            // letters.
            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 2 : 4,
                            wide: dynamicTypeSize.isAccessibilitySize ? WideColumns(4, tile: 150) : .letters(items.count),
                            spacing: 6, rightToLeft: true) {
                ForEach(items, id: \.number) { ArabicNumberGridTile(numberData: $0) }
            }
            .padding(.horizontal, -8)
            // Negative for the same reason the horizontal inset is: the row's own vertical inset
            // is ~15pt, which put the tiles 17pt below the container's top edge against the 9pt
            // the -8 leaves at the sides. -6 squares all four up at 9pt.
            .padding(.vertical, -6)
        } else {
            ForEach(items, id: \.number) { ArabicNumberRow(numberData: $0) }
        }
        #else
        // Tiles like the letters', the numeral and its value over its name ("thamaaniyah" needs the width).
        SummaryTileGrid(columns: WatchScreen.isNarrow ? 2 : 3, spacing: 4, rightToLeft: true) {
            ForEach(items, id: \.number) { WatchNumberTile(numberData: $0) }
        }
        .watchBareRow()
        #endif
    }
}

#if os(watchOS)
/// One numeral on the watch's alphabet: the numeral with its value beside it, and its name under them.
private struct WatchNumberTile: View {
    @Environment(\.appearance) private var appearance
    let numberData: (number: String, name: String, transliteration: String, englishNumber: String)

    var body: some View {
        VStack(spacing: 0) {
            // The system face: the Hafs face draws a digit as an ayah medallion (`ArabicNumberRow`).
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(numberData.number)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(appearance.accent)
                Text(numberData.englishNumber)
                    .font(.footnote.weight(.semibold))
            }
            Text(numberData.transliteration)
                .font(.footnote)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 4)
        .padding(.horizontal, 3)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(appearance.accent.opacity(0.09)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(numberData.englishNumber), \(numberData.transliteration)")
    }
}
#endif

/// The mushaf's stop and pause marks, a page of their own since 2026-11-30 (the QURAN SIGNS section
/// under the letters before; the NUMBERS & SIGNS shelf opens it).
struct QuranSignsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        List {
            Section {
                QuranSignsSectionContent(accentColor: settings.accentColor.color)
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle("Quran Signs")
    }
}

/// The letters other languages added to the script, a page of their own since 2026-12-01 (the
/// NUMBERS & SIGNS shelf opens it; Abu: "For numbers and signs also put non Arabic letters"). The same
/// rows or tiles as the alphabet's NON-ARABIC LETTERS section, with the same footer naming the languages.
struct NonArabicLettersView: View {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The tile a grid tap asked to open: one push on the List, as on the alphabet (a lazy row's
    /// destination never fires, see `PushDestination`).
    @State private var gridSelection: LetterData?

    var body: some View {
        List {
            Section {
                letters
            } footer: {
                Text(ArabicView.nonArabicLettersFooter)
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle("Non-Arabic Letters")
        .pushDestination(isPresented: Binding(
            get: { gridSelection != nil },
            set: { if !$0 { gridSelection = nil } }
        )) {
            if let gridSelection {
                ArabicLetterView(letterData: gridSelection)
            }
        }
    }

    @ViewBuilder
    private var letters: some View {
        #if os(iOS)
        if settings.islamGridMode {
            // Right to left, as every Arabic grid in the alphabet runs.
            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 2 : 4,
                            wide: dynamicTypeSize.isAccessibilitySize ? WideColumns(4, tile: 150) : .letters(nonArabicArabicScriptLetters.count),
                            spacing: 6, rightToLeft: true) {
                ForEach(nonArabicArabicScriptLetters) { letter in
                    ArabicLetterGridTile(
                        letterData: letter,
                        isFavorite: settings.isLetterFavorite(letterData: letter),
                        accentColor: settings.accentColor,
                        useFontArabic: settings.useFontArabic,
                        fontArabic: settings.nonQuranArabicFontName,
                        onTap: { if gridSelection == nil { gridSelection = letter } }
                    )
                    .equatable()
                }
            }
            .padding(.horizontal, -8)
            .padding(.vertical, -6)
        } else {
            ForEach(nonArabicArabicScriptLetters) { ArabicLetterRow(letterData: $0).equatable() }
        }
        #else
        // The alphabet's own tiles (`ArabicView.letterCollection`).
        SummaryTileGrid(columns: WatchScreen.isNarrow ? 2 : 3, spacing: 4, rightToLeft: true) {
            ForEach(nonArabicArabicScriptLetters) { letter in
                Button {
                    settings.hapticFeedback()
                    if gridSelection == nil { gridSelection = letter }
                } label: {
                    LetterGlyphTile(letter: letter, tint: settings.isLetterFavorite(letterData: letter) ? .yellow : nil)
                }
                .buttonStyle(.plain)
            }
        }
        .watchBareRow()
        #endif
    }
}
