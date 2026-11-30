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
    #if os(iOS)
    /// The "About" card's single open door (one @State + one destination on the List:
    /// every chip lives in the SAME List row, and two links in one row both fire).
    @State private var aboutDoor: SignsAboutDoor?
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

    /// The List carries three `navigationDestination(isPresented:)` (the grid's letter, `door`, the About
    /// card), the hazard `SettingsView.anyDoorOpen` documents: a second door raised before the first push
    /// settles leaves the stack blank, then crashes. One at a time; a second tap is dropped.
    private var anyDoorOpen: Bool {
        #if os(iOS)
        return gridSelection != nil || door != nil || aboutDoor != nil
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
    private enum Grouping: Equatable {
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

        var title: String {
            switch self {
            case .alphabetical: return String(localized: "Alphabetical Order")
            case .shape: return String(localized: "Similar Shapes")
            case .axis(let axis): return axis.title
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
        let st = searchText.foldingLatinDiacritics.lowercased()
        // The letter NAMED for the query leads the ones that match by a trait ("ba" before every
        // letter whose family or sound mentions it).
        return SearchRank.sorted(standardArabicLetters.filter { matchesSearch($0, st) }, by: searchText) {
            [$0.name, $0.transliteration, $0.letter]
        }
    }

    private var filteredOther: [LetterData] {
        let allOtherLetters = otherArabicLetters + nonArabicArabicScriptLetters
        guard !searchText.isEmpty else { return allOtherLetters }
        let st = searchText.foldingLatinDiacritics.lowercased()
        return allOtherLetters.filter {
            $0.letter.lowercased().contains(st)
                || $0.name.lowercased().contains(st)
                || $0.transliteration.lowercased().contains(st)
        }
    }

    private func matchesSearch(_ letter: LetterData, _ st: String) -> Bool {
        var parts: [String] = [
            letter.letter.lowercased(),
            letter.name.lowercased(),
            letter.transliteration.lowercased()
        ]

        // The alphabet spells this letter "nuun", and every tajweed page in the app calls it "noon"
        // (noon sakinah): either spelling has to find it.
        if letter.transliteration == "nuun" { parts += ["noon", "nun"] }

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
            parts.append(rule)
        }

        // Every family the letter belongs to: "whistling", "safeer", "hams", "throat", "sun",
        // "ikhfaa"... so the search doubles as a filter by tajweed trait.
        parts += LetterTraits.searchTerms(for: letter.letter)

        return parts.contains { $0.contains(st) }
    }

    /// Families whose own name matches the query, offered above the letters: typing "safeer" should
    /// lead to the whistling family itself, not only to its three letters.
    private var matchingFamilies: [LetterFamily] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).foldingLatinDiacritics.lowercased()
        guard query.count >= 3 else { return [] }
        return LetterTraits.allFamilies.filter { family in
            family.name.lowercased().contains(query)
                || family.meaning.lowercased().contains(query)
                || family.arabic.contains(query)
                || family.keywords.contains { $0.contains(query) }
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
        case .heavy: parts.append("A heavy (tafkhim, isti'la) letter.")
        case .light: parts.append("A light (tarqiq) letter.")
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
                parts.append("After noon sakinah or tanween it causes \(rule.name) (\(rule.meaning.lowercased())).")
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
        semanticEngine.prepare(corpusID: Self.semanticCorpusID, version: "v2-\(texts.count)", texts: texts, keys: keys)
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
            systemImage: "textformat.size.ar",
            headline: String(localized: "Indeed, We have sent it down as an Arabic Qur\u{2019}an that you might understand."),
            source: String(localized: "Quran 12:2"),
            message: String(localized: "Start with the letters: how each is written at the start, middle and end of a word, where in the mouth its sound begins, and the marks that give it a vowel. Then test your reading, one tier at a time."),
            stats: [
                ResourceHeroStat("\(standardArabicLetters.count)".localizedDigits, String(localized: "letters")),
                ResourceHeroStat("\(LetterTraits.makharij.count)".localizedDigits, String(localized: "makharij")),
                ResourceHeroStat("\(ReadingTier.all.count)".localizedDigits, String(localized: "reading tiers")),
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
                #if os(watchOS)
                arabicFontPickerSection
                #endif
                #if os(iOS)
                if searchText.isEmpty { ResourceHeroSection(Self.hero) }
                #endif
                // The study tools lead the page, above the favorite letters (Abu, 2026-10-20: "make
                // explore above favorites").
                if searchText.isEmpty { exploreSection }
                favoriteLettersSection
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
                AboutSignsSection(heading: String(localized: "About Arabic & the Quran"),
                                  systemImage: "textformat.size.ar",
                                  doors: [.quran, .tajweed],
                                  openDoor: Binding(get: { aboutDoor },
                                                    set: { new in if new == nil || !anyDoorOpen { aboutDoor = new } }))
                #endif
            }
            .themedListRowBackground()

        }
        #if os(watchOS)
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search letters"))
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
                HStack(spacing: 8) {
                    SearchBar(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), placeholder: String(localized: "Search letters"))

                    Menu {
                        groupingMenuItems
                    } label: {
                        adaptiveMenuButtonLabel {
                            Image(systemName: grouping.icon)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .foregroundColor(settings.accentColor.color)
                                .transition(.opacity)
                        }
                    }
                    .fixedMenuOrder()
                    .accessibilityLabel("Group the alphabet")
                }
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
        .aboutSignsDestination($aboutDoor)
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
        // The grid toggle, then the Islam Settings gear at the far right, in ONE toolbar (see
        // `IslamSettingsToolbar` for why this screen places the gear itself).
        .islamSettingsToolbar {
            // The one app-wide grid toggle - flipping it here flips Quran, Names, and Islam too.
            Button {
                settings.hapticFeedback()
                withAnimation { settings.arabicGridMode.toggle() }
            } label: {
                Image(systemName: isGridMode ? "list.bullet" : "square.grid.2x2")
            }
            .accessibilityLabel(isGridMode ? String(localized: "Show list") : String(localized: "Show grid"))
            .tint(settings.accentColor.accent2)
        }
        #endif
        }
    }

    private func adaptiveMenuButtonLabel<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(width: 26, height: 26)
            .frame(width: 50, height: 50)
            .contentShape(Rectangle())
            .conditionalGlassEffect()
    }

    /// A letter section with the shared counted header. `shuffle` adds the random button (iOS only -
    /// it pushes through the grid's hidden navigation link, which the watch list doesn't have).
    @ViewBuilder
    private func countedLetterSection(_ title: String, _ letters: [LetterData], shuffle: Bool = false, footer: String? = nil) -> some View {
        #if os(iOS)
        Section {
            letterCollection(letters)
        } header: {
            SectionPillHeader(
                title: title,
                count: letters.count,
                onShuffle: shuffle ? { openDoor { if let letter = letters.randomElement() { gridSelection = letter } } } : nil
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

    /// Which languages the six letters belong to, right under them: "non-Arabic" alone named nobody (user
    /// rule, 2026-09-15). Each letter's page says the same in full (`nonArabicLetterOrigins`).
    private static let nonArabicLettersFooter =
        String(localized: "Not Arabic letters: other languages added them to the Arabic script for sounds Arabic does not have. پ, چ, گ and ژ come from Persian, Urdu, Kurdish and Pashto (p, ch, g, zh); ڤ from Kurdish and Arabic dialect writing (v); ڭ from Uyghur, Kazakh and Ottoman Turkish (ng). Open a letter for where it is used.")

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
        .conditionalGlassEffect(interactive: false)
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
        return settings.arabicGridMode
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
        default: ArabicBasicsView()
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
        #if os(iOS)
        if isGridMode {
            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
            // each self-sizing pass, which iOS 26 traps on. At most 46 tiles.
            SummaryTileGrid(columns: letterGridColumns.count, spacing: 6) {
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

    /// The numbers follow the letters' display mode, so the screen is either all rows or all tiles.
    @ViewBuilder
    private var numberCollection: some View {
        #if os(iOS)
        if isGridMode {
            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
            // each self-sizing pass, which iOS 26 traps on. Eleven numerals.
            SummaryTileGrid(columns: letterGridColumns.count, spacing: 6) {
                ForEach(numbers, id: \.number) { ArabicNumberGridTile(numberData: $0) }
            }
            .padding(.horizontal, -8)
            // Negative for the same reason the horizontal inset is: the row's own vertical inset
            // is ~15pt, which put the tiles 17pt below the container's top edge against the 9pt
            // the -8 leaves at the sides. -6 squares all four up at 9pt.
            .padding(.vertical, -6)
        } else {
            ForEach(numbers, id: \.number) { ArabicNumberRow(numberData: $0) }
        }
        #else
        ForEach(numbers, id: \.number) { ArabicNumberRow(numberData: $0) }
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

    @ViewBuilder
    private var mainLetterSections: some View {
        if searchText.isEmpty {
            standardLetterSections

            countedLetterSection(String(localized: "SPECIAL ARABIC LETTERS"), otherArabicLetters)

            letterShapesSection

            #if os(iOS)
            vowelLettersSection
            #endif

            hamzatulWaslSection

            grammarSection

            #if os(iOS) && HAS_QURAN
            quranWordsSection
            #endif

            #if os(iOS)
            tongueTwistersSection
            #endif

            // Tashkeel, Default Tashkeel and Basic Grammar used to be link rows here too. They are
            // Explore tiles at the top now (Abu, 2026-09-22), so everything there is to STUDY is in
            // one place; the two shape pages stayed behind, next to the letters they are made of.
            // The two sections a search result scrolls to carry their id on the HEADER: a Section has
            // no scroll identity of its own, and the header is the first row of it.
            Section(header: SectionPillHeader(title: String(localized: "ARABIC NUMBERS"), count: numbers.count).id(ArabicTopicRowID.numbers)) {
                numberCollection
            }

            tajweedSection

            countedLetterSection(String(localized: "NON-ARABIC LETTERS"), nonArabicArabicScriptLetters, footer: Self.nonArabicLettersFooter)
        }
    }

    /// The shape pages, under the letters they are made of (Abu, 2026-09-22: "take baa on haa
    /// and laam alif and put it after special letters"). They were Explore tiles for a few hours,
    /// which put them among the study TOOLS; they are not tools, they are two particular shapes the
    /// script makes, so they belong beside Special Arabic Letters, not above the alphabet.
    ///
    /// One NavigationLink per List ROW here - two links in ONE row would both fire on any tap (see
    /// `one-link-per-list-row`) - so these are ordinary links, not `door` buttons like the tiles.
    private var letterShapesSection: some View {
        Section {
            // The shape a final yaa and alif maqSoorah share in the mushaf comes after the two
            // ligatures (Abu, 2026-10-24). Plain print in its tile: there the dots still tell them apart.
            ForEach(ArabicTopicCatalog.shapes) { topicRow($0) }
        } header: {
            Text("LETTER SHAPES")
        }
    }

    /// One topic of the catalogue as a link row: the row every section below the letters is made
    /// of, and the row a search result draws (with the section it sits in as its eyebrow). The same
    /// `ArabicTopic` feeds both, so a row and its search result can never say different things.
    private func topicRow(_ topic: ArabicTopic, inSearch: Bool = false) -> some View {
        NavigationLink(destination: LazyDestination { ArabicTopicDestination(id: topic.id) }) {
            ArabicTopicLinkLabel(specimen: topic.specimen, title: topic.title, caption: topic.caption,
                                 eyebrow: inSearch ? topic.section.title : nil, face: topic.face)
        }
        .tint(settings.accentColor.color)
    }

    #if os(iOS)
    /// Alif, waaw and yaa as vowels or consonants, after the letter shapes (Abu, 2026-10-28: "make a
    /// section for vowel letters"). The page, then its practice, one link per row. iPhone only, like
    /// the Reading Test bank every example on it comes from.
    private var vowelLettersSection: some View {
        Section {
            ForEach(ArabicTopicCatalog.vowelLetterTopics) { topicRow($0) }
        } header: {
            Text("VOWEL LETTERS")
        }
    }
    #endif

    /// Hamzatul waSl and its drills, after the letter shapes (Abu, 2026-10-27: "have a whole hamzatul
    /// wasl section in Arabic alphabet with exercises especially tanween then hamzatul wasl"). The page
    /// first, then each drill on a row of its own, so the practice is one tap from the alphabet.
    private var hamzatulWaslSection: some View {
        Section {
            topicRow(ArabicTopicCatalog.wasl)
            ForEach(ArabicTopicCatalog.waslDrills) { topicRow($0) }
        } header: {
            Text("HAMZATUL WASL")
        }
    }

    /// The grammar pages, after hamzatul waSl (Abu, 2026-10-28: "Create another section in Arabic
    /// Alphabet that is focused on pronouns and endings. And basic noun ... Basic verb. Basic harf").
    /// One link per row; Basic Grammar stays the Explore tile it was, and each page links to it.
    private var grammarSection: some View {
        Section {
            ForEach(ArabicGrammarTopic.allCases) { topic in
                NavigationLink(destination: LazyDestination { topic.destination }) {
                    ArabicTopicLinkLabel(specimen: topic.specimen, title: topic.title, caption: topic.caption,
                                         preview: topic.preview)
                }
                .tint(settings.accentColor.color)
            }
        } header: {
            Text("GRAMMAR")
        }
    }

    #if os(iOS) && HAS_QURAN
    /// The Quran's most common words, after the grammar (Abu, 2026-11-16, after a reel on how few
    /// words carry the Quran: "do something about this in tajweed and arabic"). A section of its
    /// own, not an Explore tile: the shelf stays two rows of three.
    private var quranWordsSection: some View {
        Section {
            ForEach(ArabicTopicCatalog.quranWordsTopics) { topicRow($0) }
        } header: {
            Text("QURAN WORDS")
        }
    }
    #endif

    #if os(iOS)
    /// Tongue twisters (Abu, 2026-11-17: "could be a fun exercise to put in tajweed or arabic"): a
    /// section of its own like Quran Words, so the Explore shelf stays two rows of three.
    private var tongueTwistersSection: some View {
        Section {
            ForEach(ArabicTopicCatalog.tongueTwisterTopics) { topicRow($0) }
        } header: {
            Text("TONGUE TWISTERS")
        }
    }
    #endif

    /// One study tool on the Explore shelf.
    private struct ExploreTile: Identifiable {
        let id: String
        let title: String
        let caption: String
        /// An Arabic specimen, or a symbol for a tool with no Arabic to show.
        var specimen: String? = nil
        var systemImage: String? = nil
        /// Which face draws the specimen: the reader's, or the Uthmani hand for a shape only it draws.
        var face: ArabicTopicLinkLabel.Face = .reader
        let door: ArabicDoor
    }

    #if os(iOS)
    /// The Reading Test tile's caption shows the ladder's progress once there is some.
    @ObservedObject private var readingProgress = ReadingTestProgress.shared

    private var readingTestCaption: String {
        let total = ReadingTier.all.count
        let passed = readingProgress.passedCount
        return passed > 0 ? String(localized: "\(passed) of \(total) tiers passed") : String(localized: "\(total) tiers \u{00B7} letter quiz")
    }
    #endif

    /// Every study tool, in the order they are met: the letters' families and look-alikes, the
    /// test, then the script's own topics, and grammar last.
    private var exploreTiles: [ExploreTile] {
        var tiles: [ExploreTile] = [
            ExploreTile(id: "families", title: String(localized: "Letter Families"), caption: String(localized: "Makhaarij, sifaat, rules"),
                        specimen: "ص س ز", door: .families),
            ExploreTile(id: "soundAlikes", title: String(localized: "Sound-Alikes"), caption: String(localized: "Pairs people mix up"),
                        specimen: "س ص", door: .soundAlikes),
        ]
        #if os(iOS)
        // The Letter Quiz lives on the test's page (one tile opens both); the watch has neither.
        tiles.append(ExploreTile(id: "readingTest", title: String(localized: "Reading Test"), caption: readingTestCaption,
                                 systemImage: "text.book.closed.fill", door: .readingTest))
        #endif
        // Tashkeel, then Default Tashkeel, then Basic Grammar (Abu, 2026-09-22): the two tashkeel
        // screens read as a pair, and grammar stays last. Baa on Haa and Laam Alif left the shelf
        // the same day - they are letter SHAPES, so they sit under the letters, after Special
        // Arabic Letters (see `letterShapesSection`).
        tiles += [
            ExploreTile(id: "tashkeel", title: String(localized: "Tashkeel"), caption: String(localized: "Every mark on every letter"),
                        specimen: "\u{0628}\u{064E}", door: .tashkeel),
            ExploreTile(id: "defaultTashkeel", title: String(localized: "Default Tashkeel"), caption: String(localized: "Which mark a letter carries"),
                        specimen: "\u{0628}\u{064F}", door: .defaultTashkeel),
            ExploreTile(id: "basics", title: String(localized: "Basic Grammar"), caption: String(localized: "Gender, duals, plurals, and case endings"),
                        specimen: "ال", door: .basics),
        ]
        return tiles
    }

    /// Three to a row on the phone, two on the watch and at the accessibility text sizes (three
    /// across truncated every title there: "Letter Fami...", "Default Tas...", 2026-09-27). A row
    /// left with a single tile draws it wide.
    private var exploreRows: [[ExploreTile]] {
        #if os(watchOS)
        return exploreTiles.chunked(into: 2)
        #else
        return exploreTiles.chunked(into: dynamicTypeSize.isAccessibilitySize ? 2 : 3)
        #endif
    }

    /// The study tools, as tiles at the very top: below twenty-eight letters nobody would find them,
    /// and ALL of them are here now (Abu, 2026-09-22: "put them all with basic grammar at the top in
    /// explore"), where the reading topics used to be a section of link rows further down. Two pairs
    /// were merged the same day so the shelf stays two rows of three and one wide tile: the Letter
    /// Quiz is on the Reading Test's page, Default Tashkeel on the Tashkeel table's. Buttons writing
    /// the one `door`, not links: the tiles of a row share a List row.
    private var exploreSection: some View {
        Section {
            ForEach(Array(exploreRows.enumerated()), id: \.offset) { _, row in
                // One view by its type, as a List row must be (see `OneRow`).
                OneRow {
                    if row.count == 1, let tile = row.first {
                        wideExploreTile(tile)
                    } else {
                        HStack(alignment: .top, spacing: 8) {
                            ForEach(row) { tile in
                                exploreTile(tile)
                            }
                        }
                        // Equal heights when one caption wraps and its neighbours do not.
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 2)
                    }
                }
            }
        } header: {
            Text("EXPLORE")
        }
    }

    private func exploreTile(_ tile: ExploreTile) -> some View {
        Button {
            settings.hapticFeedback()
            openDoor { door = tile.door }
        } label: {
            VStack(spacing: 3) {
                exploreSpecimen(tile, base: 22, relativeTo: .title3)
                    .frame(height: 30)

                Text(tile.title)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    // A second line at the accessibility sizes, where even two tiles across cannot
                    // hold "Default Tashkeel" on one.
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.6)

                // Two lines at one size: on one line shrinking to fit, the captions of a row came
                // out at three different sizes and "Gender, duals, plurals, and case endings" still
                // cut off (2026-09-27).
                Text(tile.caption)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
                    // Wrap first, then a light shrink, so the longest caption still fits its two lines.
                    .minimumScaleFactor(0.8)
            }
            // The row fixes its height at the tallest tile; each tile fills it (top-aligned).
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.vertical, 8)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
            // The same clear glass as the letter tiles under it: a flat accent wash made the shelf
            // read as foreign to the page (Abu, 2026-10-20: "why they look so different").
            .contentSurface(clear: true, rectangle: true, inRow: true)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tile.title). \(tile.caption)")
        .accessibilityAddTraits(.isButton)
    }

    /// A tile on a row of its own, laid out sideways so the width is used: the specimen in its box,
    /// the title and the caption beside it, a chevron at the end.
    private func wideExploreTile(_ tile: ExploreTile) -> some View {
        Button {
            settings.hapticFeedback()
            openDoor { door = tile.door }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                exploreSpecimen(tile, base: 24, relativeTo: .title2)
                    .frame(width: 46, height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(settings.accentColor.color.opacity(0.12))
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(tile.title)
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)

                    Text(tile.caption)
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
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tile.title). \(tile.caption)")
        .accessibilityAddTraits(.isButton)
    }

    /// The tile's specimen (or symbol), accent-tinted, in the face the tile asks for.
    private func exploreSpecimen(_ tile: ExploreTile, base: CGFloat, relativeTo style: Font.TextStyle) -> some View {
        Group {
            if let specimen = tile.specimen {
                Text(specimen)
                    .font(exploreFont(tile.face, base: base, relativeTo: style))
                    .arabicFontDesign(custom: exploreUsesCustomFace(tile.face))
            } else if let systemImage = tile.systemImage {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
            }
        }
        .foregroundColor(settings.accentColor.color)
        .lineLimit(1)
        .minimumScaleFactor(0.4)
    }

    private func exploreFont(_ face: ArabicTopicLinkLabel.Face, base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        switch face {
        case .uthmani: return Font.arabic(Settings.hafsUthmaniFontName, size: base, relativeTo: style)
        case .reader where settings.useFontArabic: return settings.scalableIslamArabicFont(base: base, relativeTo: style)
        case .reader, .plain: return .system(style)
        }
    }

    private func exploreUsesCustomFace(_ face: ArabicTopicLinkLabel.Face) -> Bool {
        switch face {
        case .uthmani: return true
        case .reader: return settings.useFontArabic && settings.islamUsesCustomArabicFace
        case .plain: return false
        }
    }

    @ViewBuilder
    private var standardLetterSections: some View {
        switch grouping {
        case .alphabetical:
            countedLetterSection(String(localized: "STANDARD ARABIC LETTERS"), standardArabicLetters, shuffle: true)
        case .shape:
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
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(family.displayName.localizedUppercase) \u{00B7} \(family.displayMeaning.localizedUppercase)")

                    Text(family.arabic)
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
            }
            .padding(.vertical, 4)
            .id(Self.groupingTopID)
        } header: {
            // The shelf's name joins the heading when the banner carries its chips ("GROUPED BY ·
            // TAJWEED RULES"); a lone axis keeps the plain heading.
            Text(axis.shelf.axes.count > 1
                 ? String(localized: "GROUPED BY \u{00B7} \(axis.shelf.transliteration.localizedUppercase)")
                 : String(localized: "GROUPED BY"))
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

                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundColor(settings.accentColor.color)
            .frame(maxWidth: .infinity)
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
        Text("Group the Alphabet")
            .foregroundStyle(.secondary)

        groupingButton(.alphabetical)
        groupingButton(.shape)
        ForEach(Self.quickAxes) { axis in
            groupingButton(.axis(axis))
        }

        Divider()

        ForEach(LetterAxis.Shelf.allCases) { shelf in
            shelfButton(shelf)
        }
    }

    private func shelfButton(_ shelf: LetterAxis.Shelf) -> some View {
        Button {
            setGrouping(.axis(preferredAxis(of: shelf)))
        } label: {
            Label("\(shelf.transliteration) \u{00B7} \(shelf.arabic)",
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

    /// The groupings above the divider read in ENGLISH ALONE (Abu, 2026-09-22: "for arabic
    /// heavy versus light dont include arabic for just the menu there, keep it everywhere else"):
    /// they sit beside Alphabetical Order and Similar Shapes, which have no Arabic term, and the one
    /// Arabic name in the group read as a fourth kind of entry. The Arabic is still on the banner,
    /// the family header, the axis page and every shelf button below the divider. An axis goes by its
    /// chip name: "Sun and Moon Letters" took two lines beside the one-line rest.
    private func groupingButton(_ option: Grouping) -> some View {
        Button {
            setGrouping(option)
        } label: {
            Label(
                option.axis?.shortTitle ?? option.title,
                systemImage: option == grouping ? "checkmark" : option.icon
            )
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
                Section(header: SectionPillHeader(title: String(localized: "TOPICS"), count: topics.count)) {
                    ForEach(topics) { topic in
                        // One view by its type, as a List row must be (see `OneRow`).
                        OneRow {
                            switch topic.opens {
                            case .page:
                                topicRow(topic, inSearch: true)
                            case .scroll(let rowID):
                                // A section of this screen: the row clears the search and scrolls to it,
                                // the way a letter result's "Scroll To Letter" does.
                                Button {
                                    settings.hapticFeedback()
                                    withAnimation { searchText = "" }
                                    scrollTarget = rowID
                                } label: {
                                    ArabicTopicLinkLabel(specimen: topic.specimen, title: topic.title, caption: topic.caption,
                                                         eyebrow: topic.section.title, face: topic.face, trailingSymbol: "arrow.down.to.line")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            if !families.isEmpty {
                Section(header: SectionPillHeader(title: String(localized: "LETTER FAMILIES"), count: families.count)) {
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
                        Text(aiHits.isEmpty
                             ? String(localized: "No letters match your search.")
                             : String(localized: "No keyword matches. See the AI results above."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        #else
                        Text("No letters match your search.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        #endif
                    } else {
                        letterCollection(results)
                    }
                } header: {
                    HStack {
                        Text("ARABIC SEARCH RESULTS")

                        Spacer()

                        CountPill(count: results.count)
                            .opacity(searchText.isEmpty ? 0 : 1)
                    }
                }
            }
        }
    }

    private func letterData(for glyph: String) -> LetterData? {
        standardArabicLetters.first { $0.letter == glyph }
            ?? otherArabicLetters.first { $0.letter == glyph }
            ?? nonArabicArabicScriptLetters.first { $0.letter == glyph }
    }

    @ViewBuilder
    private var tajweedSection: some View {
        Section {
            QuranSignsSectionContent(accentColor: settings.accentColor.color)
        } header: {
            Text("QURAN SIGNS").id(ArabicTopicRowID.signs)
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