#if os(iOS)
import SwiftUI

/// The word a reader tapped in a riwayah other than Hafs, as its text counts words on the page.
struct RiwayahTappedWord: Identifiable, Equatable {
    let index: Int
    let word: String
    let total: Int
    let tag: String

    var id: Int { index }
}

/// The word card of every riwayah but Hafs, built as the Hafs one is (`WordMeaningSheet`, `WordCardKit`): the word,
/// how it is said and what it means, the ayah's other words one tap away, then pages for its meaning, the word made
/// simple, its tajweed in this riwayah and how every riwayah reads it (Abu, 2027-01-01: "we should incorporate some of
/// the things from other riwayaat to double tap non hafs include simple tajweed and qiraat ... and being able to switch
/// words and stuff").
///
/// No riwayah but Hafs has a word by word translation, so a word is given the meaning of the Hafs word it answers to
/// where the two are one, and where they are not, the reading's own meaning from the published comparison of the ten.
/// An ayah is never translated here: the card says so (`MeaningPage`).
struct RiwayahWordSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var speech = ArabicSpeech.shared

    let surah: Surah
    let ayah: Ayah
    let tag: String
    let word: String
    /// Zero-based DISPLAY token index of the tapped word.
    let index: Int
    let total: Int

    enum Page: String, CaseIterable, Identifiable {
        case meaning, simple, tajweed, qiraat
        var id: String { rawValue }

        var title: String {
            switch self {
            case .meaning: return String(localized: "Meaning")
            case .simple: return String(localized: "Simple")
            case .tajweed: return String(localized: "Tajweed")
            case .qiraat: return String(localized: "Qiraat")
            }
        }
    }

    /// Opens on the page last open in either word card, where this one has it.
    @State private var page: Page = UserDefaults.standard.string(forKey: WordMeaningSheet.lastTabKey).flatMap(Page.init) ?? .meaning
    /// The raw token the card has moved to; nil is the tapped word.
    @State private var current: Int?
    @State private var previewPin = WordPreviewPin()
    @State private var simpleLettersOpen = false
    @State private var rowSheet: AyahRowSheetRequest?
    /// The Hafs word's own card, for its grammar, root and themes.
    @State private var hafsCard: HafsWord?
    /// The Hafs words it answers to and the ayah's readings, once found (`find`).
    @State private var found: Found?
    @ScaledMetric(relativeTo: .caption) private var previewHeight: CGFloat = 60

    private struct Found: Equatable {
        let token: Int
        /// Nil: the word has no counterpart in Hafs.
        let hafs: WordAcrossRiwayat.HafsPlace?
        let site: QiraatSiteFacts?
    }

    /// What the site under the word says of this riwayah's reading.
    private struct QiraatSiteFacts: Equatable {
        /// He reads it as Hafs does, though others do not.
        let asHafs: Bool
        let english: String
        /// The readings are one in meaning.
        let sameMeaning: Bool
    }

    private struct HafsWord: Identifiable {
        let surah: Surah
        let ayah: Ayah
        let word: String
        let meaning: String
        /// 1-based, as the Hafs card counts.
        let position: Int
        let total: Int
        var id: String { "\(surah.id):\(ayah.id):\(position)" }
    }

    /// The word the card is on, in the riwayah's own text.
    private struct Focus {
        let token: Int
        let text: String
        let tokens: [String]
        let range: NSRange
        let isTapped: Bool
        var raw: String { tokens[token] }
    }

    // MARK: The word in the riwayah's text

    /// The tapped word in the RAW (uncleaned) riwayah text, which the pack's word indices and letter extents address.
    /// `index` counts DISPLAY tokens, and clean mode deletes ornament-only ones, so they are skipped where the tapped
    /// text had dropped them; `total` says whether it had (the app's Hide Tashkeel does not: an ayah's own pin, or a
    /// preview card's plain text, draws against it).
    private func focus() -> Focus? {
        let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: tag)
        let ranges = WordTokens.ranges(in: text), tokens = WordTokens.tokens(in: text)
        guard ranges.count == tokens.count else { return nil }
        let dropped = total < tokens.count
        let shown = tokens.indices.filter { !dropped || !WordCardStrip.Word.isOrnament(tokens[$0]) }
        let tapped = shown.indices.contains(index) ? shown[index] : nil
        guard let token = current ?? tapped, tokens.indices.contains(token) else { return nil }
        return Focus(token: token, text: text, tokens: tokens, range: ranges[token], isTapped: token == tapped)
    }

    /// The word painted the way THIS riwayah's print colors it, unconditionally (the card doubles as the word's
    /// legend), honouring only the reader's hidden-rule choices.
    private func styled(_ focus: Focus) -> AttributedString? {
        guard let styled = QiraahTajweedStore.shared.attributedText(
            tag: tag, surah: surah.id, ayah: ayah.id, displayText: focus.text,
            hiddenRules: settings.riwayahTajweedHiddenRuleSet, reading: settings.riwayahReadingRules) else { return nil }
        let ns = NSAttributedString(styled)
        guard NSMaxRange(focus.range) <= ns.length else { return nil }
        return AttributedString(ns.attributedSubstring(from: focus.range))
    }

    private var fontName: String { settings.quranArabicFontName(for: tag) }
    private var hafsFontName: String { settings.quranArabicFontName(for: nil) }
    private var name: String { QiraatProfiles.shortName(of: tag).localizedDisplay }

    // MARK: Beside Hafs

    private func hafsWords(_ at: WordAcrossRiwayat.HafsPlace) -> (ayah: Ayah, tokens: [String], words: String)? {
        guard let ayah = QuranData.shared.ayah(surah: at.surah, ayah: at.ayah) else { return nil }
        let tokens = WordTokens.tokens(in: ayah.rawArabicText(surahId: at.surah, qiraahOverride: ""))
        guard tokens.indices.contains(at.words.upperBound) else { return nil }
        return (ayah, tokens, tokens[at.words].joined(separator: " "))
    }

    private func gloss(_ at: WordAcrossRiwayat.HafsPlace) -> String {
        joined(WordByWordStore.shared.glosses(surah: at.surah, ayah: at.ayah), at.words)
    }

    private func joined(_ entries: [String]?, _ words: ClosedRange<Int>) -> String {
        guard let entries, entries.indices.contains(words.upperBound) else { return "" }
        return entries[words].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// What is known of the word the card is on, and not of the one it has just left.
    private func found(_ focus: Focus) -> Found? { found?.token == focus.token ? found : nil }

    /// What the word means: the reading's own English where it means something else, else the Hafs word's.
    private func meaning(_ focus: Focus) -> String {
        guard let found = found(focus), let at = found.hafs else { return "" }
        if let site = found.site, !site.asHafs, !site.sameMeaning, !site.english.isEmpty { return site.english }
        return gloss(at)
    }

    /// How the word sounds: the published spelling where it is the Hafs word, else spelled from its own letters.
    private func latin(_ focus: Focus, _ writing: QiraatLetters.HafsWriting, startVowel: UInt32?) -> String {
        guard let at = found(focus)?.hafs else { return "" }
        if let hafs = hafsWords(at)?.words, QiraatLetters.soundsAs(focus.raw, hafs) {
            return joined(WordByWordStore.shared.transliterations(surah: at.surah, ayah: at.ayah), at.words)
        }
        return WordSimplifier.latin(writing.text, context: .keepGoing(startVowel)) ?? ""
    }

    private func find(_ focus: Focus) async {
        let key = WordAcrossRiwayat.Key(surah: surah.id, ayah: ayah.id, tag: tag, tokenIndex: focus.token)
        let tokens = focus.tokens
        var at = WordAcrossRiwayat.kept(key)
        if at == nil {
            at = await Task.detached(priority: .userInitiated) { WordAcrossRiwayat.place(key, sourceTokens: tokens) }.value
        }
        guard !Task.isCancelled else { return }
        guard let at else { found = Found(token: focus.token, hafs: nil, site: nil); return }
        let request = QiraatPlaceRequest(surah: at.surah, hafsAyah: at.ayah, everyDifference: false)
        let place: QiraatPlace
        if let kept = request.kept { place = kept } else { place = await request.place() }
        guard !Task.isCancelled else { return }
        let facts = place.sites.first { $0.range.overlaps(at.words) }.flatMap { site in
            site.reading(of: tag).map {
                QiraatSiteFacts(asHafs: $0.readsAsHafs, english: $0.english, sameMeaning: QiraatSiteCopy.meaning(site) != nil)
            }
        }
        found = Found(token: focus.token, hafs: at, site: facts)
    }

    // MARK: Body

    var body: some View {
        let focus = focus()
        SheetNavigationContainer {
            Group {
                if let focus {
                    MadeBehindSkeleton(shape: .article, name: "word") { card(focus) }
                        .task(id: focus.token) { await find(focus) }
                } else {
                    Text(word)
                        .font(.custom(fontName, size: CGFloat(settings.fontArabicSize) + 16))
                        .padding()
                }
            }
            .navigationTitle("Word Study")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .listedAyahSheets($rowSheet)
        }
        .sheet(item: $hafsCard) { word in
            WordMeaningSheet(surah: word.surah, ayah: word.ayah, word: word.word, meaning: word.meaning,
                             position: word.position, total: word.total, startTab: .grammar)
        }
        .smallMediumSheetPresentation()
        .onDisappear { ArabicSpeech.shared.stop() }
        .onChange(of: page) { UserDefaults.standard.set($0.rawValue, forKey: WordMeaningSheet.lastTabKey) }
        #if DEBUG
        .onAppear {
            // "-wordStudyTab meaning|simple|tajweed|qiraat", as the Hafs card reads it.
            let arguments = ProcessInfo.processInfo.arguments
            if let at = arguments.firstIndex(of: "-wordStudyTab"), arguments.indices.contains(at + 1),
               let asked = Page(rawValue: arguments[at + 1]) { page = asked }
        }
        #endif
    }

    private var pages: [Page] { Page.allCases.filter { $0 != .qiraat || settings.showQiraahDetails } }

    private func card(_ focus: Focus) -> some View {
        let styled = styled(focus)
        let hafs = found(focus)?.hafs.flatMap(hafsWords)
        let writing = QiraatLetters.hafsWriting(focus.raw, hafs: hafs?.words)
        let startVowel = startVowel(focus, hafs: hafs?.words)
        let meaning = meaning(focus)
        let strip = WordCardStrip.Word.all(focus.tokens, shown: settings.cleanedQuranArabic)
        let place = strip.firstIndex { $0.token == focus.token }.map { $0 + 1 } ?? index + 1
        let location = WordLocation(surah: surah.id, ayah: ayah.id, token: focus.token)
        let plain = focus.isTapped ? word : settings.cleanedQuranArabic(focus.raw)

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14, pinnedViews: [.sectionHeaders]) {
                    VStack(spacing: 12) {
                        WordCardHeading(reference: "\(surah.displayName) \(surah.id):\(ayah.id)", place: place, total: strip.count)
                        if found(focus) == nil {
                            // Found in a moment: an empty meaning here would say that none is recorded.
                            WordCardHero(styled: styled, plain: plain, fontName: fontName, fontSize: CGFloat(settings.fontArabicSize),
                                         latin: "", meaning: " ", identity: "hero-\(location.id)")
                        } else {
                            WordCardHero(styled: styled, plain: plain, fontName: fontName, fontSize: CGFloat(settings.fontArabicSize),
                                         latin: latin(focus, writing, startVowel: startVowel), meaning: meaning,
                                         identity: "hero-\(location.id)")
                        }
                        chips(focus)
                        actions(focus, meaning: meaning, spoken: writing.text)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal)
                    // Under the band, which is clear until the preview stands in it. On the card itself and not the whole
                    // stack, as the Hafs card has it: a scroll back up then rests where the page opened.
                    .padding(.top, 8 - previewHeight)
                    .id(wordCardTopAnchorID)

                    WordCardStrip(words: strip, selected: location, fontName: fontName) { current = $0 }

                    Section(header: WordCardTabs(pages: pages, title: \.title, selection: $page)) {
                        body(of: page, focus, styled: styled, writing: writing, startVowel: startVowel, hafs: hafs)
                            .id("\(page.rawValue)-\(location.id)")
                            .padding(.horizontal)
                    }
                    #if DEBUG
                    .id(wordTabsAnchorID)
                    #endif

                    Color.clear.frame(height: 1).id(wordCardEndAnchorID)
                }
                .padding(.bottom, 8)
                .scrollsToWordCardEnd(proxy)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                WordPreviewBand(pin: previewPin, height: previewHeight) {
                    preview(focus, styled: styled, plain: plain, meaning: meaning, spoken: writing.text, strip: strip, proxy: proxy)
                }
            }
            .onPreferenceChange(WordCardBottomKey.self) { bottom in
                if let bottom { previewPin.cardBottom = bottom }
            }
            .onPreferenceChange(WordCardTopKey.self) { top in
                if let top { previewPin.top = top }
            }
        }
    }

    // MARK: Under the word

    /// Whose word it is (a tap opens his card), and whether Hafs has the same one.
    private func chips(_ focus: Focus) -> some View {
        CenteredPillFlow(spacing: 7) {
            LegendRiwayahPill(tag: tag)
            if let found = found(focus) {
                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.2)) { page = settings.showQiraahDetails ? .qiraat : .meaning }
                } label: {
                    Text(besideHafs(focus, found))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.85))
                        .padding(.horizontal, 11)
                        .frame(minHeight: 30)
                        .background(ChipShape(.caption).fill(Color.primary.opacity(0.08)))
                        .overlay(ChipShape(.caption).strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func besideHafs(_ focus: Focus, _ found: Found) -> String {
        guard let at = found.hafs, let hafs = hafsWords(at)?.words else { return String(localized: "Not in Hafs") }
        if let site = found.site, !site.asHafs { return String(localized: "Another reading than Hafs") }
        return QiraatLetters.soundsAs(focus.raw, hafs)
            ? String(localized: "The same word in Hafs") : String(localized: "The Hafs word, said his way")
    }

    private func listen(_ spoken: String) -> WordCardPreview.Action? {
        guard ArabicSpeech.shared.isAvailable else { return nil }
        let isOn = speech.currentText == spoken
        return .init(symbol: isOn ? "stop.fill" : "speaker.wave.2.fill", label: isOn ? String(localized: "Stop") : String(localized: "Listen")) {
            settings.hapticFeedback()
            if isOn { ArabicSpeech.shared.stop() } else { ArabicSpeech.shared.speak(spoken) }
        }
    }

    private func copy(_ focus: Focus, meaning: String) -> WordCardPreview.Action {
        .init(symbol: "doc.on.doc", label: String(localized: "Copy")) {
            settings.hapticFeedback()
            let said = meaning.isEmpty ? focus.raw : "\(focus.raw): \(meaning)"
            AppClipboard.copy("\(said)\n\(surah.displayName) \(surah.id):\(ayah.id), \(name)")
        }
    }

    private func actions(_ focus: Focus, meaning: String, spoken: String) -> some View {
        CenteredPillFlow(spacing: 10) {
            ForEach([listen(spoken), copy(focus, meaning: meaning)].compactMap { $0 }, id: \.symbol) { action in
                Button(action: action.run) { Label(action.label, systemImage: action.symbol) }
                    .buttonStyle(.cardButton(hugs: true))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func preview(_ focus: Focus, styled: AttributedString?, plain: String, meaning: String, spoken: String,
                         strip: [WordCardStrip.Word], proxy: ScrollViewProxy) -> some View {
        let beside = WordCardPreview.neighbours(of: focus.token, in: strip)
        return WordCardPreview(
            styled: styled, plain: plain, fontName: fontName, meaning: meaning,
            leading: listen(spoken), trailing: copy(focus, meaning: meaning),
            previous: beside.previous, next: beside.next,
            choose: { current = $0 },
            goUp: { withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(wordCardTopAnchorID, anchor: .top) } }
        )
    }

    // MARK: Pages

    @ViewBuilder
    private func body(of page: Page, _ focus: Focus, styled: AttributedString?, writing: QiraatLetters.HafsWriting,
                      startVowel: UInt32?, hafs: (ayah: Ayah, tokens: [String], words: String)?) -> some View {
        switch page {
        case .meaning: meaningPage(focus, styled: styled, hafs: hafs)
        case .simple: simplePage(focus, writing: writing, startVowel: startVowel, hafs: hafs)
        case .tajweed: tajweedPage(focus)
        case .qiraat:
            WordAcrossRiwayatSection(surah: surah, ayah: ayah, tag: tag, tokenIndex: focus.token, sourceTokens: focus.tokens)
        }
    }

    private func meaningPage(_ focus: Focus, styled: AttributedString?, hafs: (ayah: Ayah, tokens: [String], words: String)?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let found = found(focus) {
                StudyCard(title: String(localized: "IN HAFS AN 'ASIM")) {
                    if let hafs, let at = found.hafs {
                        hafsWord(focus, hafs.words, at, in: hafs.ayah, tokens: hafs.tokens)
                    } else {
                        EmptyStateView("This word has no separate counterpart in the Hafs text.", symbol: "book")
                    }
                }
            }

            StudyCard(title: String(localized: "IN THIS AYAH")) {
                ListedAyahRow(surah: surah, ayah: ayah, readerNumbered: true, markedWords: [focus.token], sheet: $rowSheet)
            }

            Text("Each word's meaning is the Hafs word's, from the Quranic Arabic Corpus, or the reading's own, from Quran.com's published comparison of the ten. No whole ayah is translated from this riwayah: the app has no published translation of one, and writes none itself.")
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            BeginnerLettersSection(styled: styled, word: focus.raw, fontName: fontName, fontSize: CGFloat(settings.fontArabicSize) + 8)
        }
    }

    /// The Hafs word beside it: the word, what it means, what parts the two, and the door to its own card.
    @ViewBuilder
    private func hafsWord(_ focus: Focus, _ hafs: String, _ at: WordAcrossRiwayat.HafsPlace, in hafsAyah: Ayah, tokens: [String]) -> some View {
        let gloss = gloss(at)
        VStack(spacing: 8) {
            Text(hafs)
                .font(Font.arabic(hafsFontName, size: CGFloat(settings.fontArabicSize) + 6))
                .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                .multilineTextAlignment(.center)
            if !gloss.isEmpty { QiraatMeaningText(gloss) }
            Text(parting(focus, from: hafs))
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                settings.hapticFeedback()
                // As the Hafs page would have been tapped: every token counted, the word's own among them.
                hafsCard = HafsWord(surah: surah, ayah: hafsAyah, word: tokens[at.words.lowerBound],
                                    meaning: joined(WordByWordStore.shared.glosses(surah: at.surah, ayah: at.ayah), at.words.lowerBound...at.words.lowerBound),
                                    position: at.words.lowerBound + 1, total: tokens.count)
            } label: {
                AyahSheetPillLabel(title: String(localized: "Its Grammar, Root and Themes"), systemImage: "text.magnifyingglass")
            }
            .buttonStyle(.plain)
            .ayahSheetPillGlass()
        }
        .frame(maxWidth: .infinity)
    }

    private func parting(_ focus: Focus, from hafs: String) -> String {
        if let site = found(focus)?.site, !site.asHafs {
            return site.sameMeaning ? String(localized: "\(name) reads it another way, and the meaning stays.")
                : String(localized: "\(name) reads another word here, with a meaning of its own.")
        }
        if QiraatLetters.soundsAs(focus.raw, hafs) { return String(localized: "The same word, letter for letter.") }
        return String(localized: "The same word, which \(name) says by the rules of their own recitation: the Tajweed page names them.")
    }

    private func simplePage(_ focus: Focus, writing: QiraatLetters.HafsWriting, startVowel: UInt32?,
                            hafs: (ayah: Ayah, tokens: [String], words: String)?) -> some View {
        let spelled = WordSimplifier.simplify(focus.raw, options: .asWritten).text
        let inHafsSigns = WordSimplifier.simplify(writing.text, options: .asWritten).text
        return WordSimplePage(
            word: writing.text,
            transliteration: found(focus)?.hafs.map { joined(WordByWordStore.shared.transliterations(surah: $0.surah, ayah: $0.ayah), $0.words) },
            fontName: hafsFontName,
            startVowel: startVowel,
            readInto: nextWord(focus),
            print: spelled != inHafsSigns || !writing.signs.isEmpty
                ? .init(name: name, word: focus.raw, fontName: fontName, signs: writing.signs) : nil,
            lettersOpen: $simpleLettersOpen
        )
    }

    /// The vowel its joining alef starts on: its own print's dot, else what Hafs's starts on.
    private func startVowel(_ focus: Focus, hafs: String?) -> UInt32? {
        if let own = QiraatLetters.startVowel(of: focus.raw) { return own }
        guard let hafs, hafs.hasPrefix("ٱ"), QiraatLetters.hafsWriting(focus.raw, hafs: hafs).text.hasPrefix("ٱ"), let at = found(focus)?.hafs else { return nil }
        return WaslSignStore.shared.hafsStartVowel(surah: at.surah, ayah: at.ayah, wordIndex: at.words.lowerBound)
    }

    /// The word he reads on to, in the same signs: the next of the ayah, or the first of the next one.
    private func nextWord(_ focus: Focus) -> TajweedStore.NextWord {
        func word(in tokens: ArraySlice<String>) -> String? {
            tokens.first { !WordCardStrip.Word.isOrnament($0) }.map { QiraatLetters.hafsWriting($0).text }
        }
        if let next = word(in: focus.tokens[(focus.token + 1)...]) { return .init(text: next, place: .sameAyah) }
        if let after = QuranData.shared.ayah(surah: surah.id, ayah: ayah.id + 1), after.existsInQiraah(tag, surahID: surah.id),
           let next = word(in: WordTokens.tokens(in: after.rawArabicText(surahId: surah.id, qiraahOverride: tag))[...]) {
            return .init(text: next, place: .nextAyah)
        }
        return TajweedStore.shared.wordReadInto(surah: surah.id, ayah: surah.numberOfAyahs, text: "", from: 0)
    }

    // MARK: Tajweed

    @ViewBuilder
    private func tajweedPage(_ focus: Focus) -> some View {
        let printed = printedRules(focus), reading = readingRules(focus)
        VStack(alignment: .leading, spacing: 14) {
            if !printed.isEmpty {
                StudyCard(title: String(localized: "IN THIS RIWAYAH")) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(printed) { entry in
                            ruleRow(color: entry.color, english: entry.english.localizedDisplay, arabic: entry.arabic,
                                    description: entry.longDescription.isEmpty ? entry.shortDescription : entry.longDescription,
                                    hafs: QiraahTajweedStore.hafsBeside[entry.key])
                        }
                    }
                }
            }
            // What a recording does with the word that the page does not write.
            HamzahStopNote(text: focus.raw, tag: tag)
            if !reading.isEmpty {
                StudyCard(title: String(localized: "READING RULES")) {
                    VStack(alignment: .leading, spacing: 12) {
                        // Worked out, not a print's: beta, as their switch in the Legend says.
                        BetaBadge()
                        ForEach(reading) { category in
                            // The color it has in the word above: softened unless Full Color is on.
                            ruleRow(color: settings.riwayahReadingRulesFullColor ? category.color : ReadingRuleTone.soft(category.color),
                                    english: category.englishTitle, arabic: category.arabicTitle, description: category.shortDescription)
                        }
                    }
                }
            }
            if printed.isEmpty, reading.isEmpty {
                StudyCard(title: String(localized: "TAJWEED IN THIS WORD")) {
                    EmptyStateView("No tajweed rule falls on this word.", symbol: "paintpalette")
                }
            }
        }
    }

    /// The riwayah rules this word carries, through the pack's own legend: the names, the colors and the how-to-recite
    /// descriptions, in legend order.
    private func printedRules(_ focus: Focus) -> [QiraahTajweedStore.LegendEntry] {
        guard let rules = QiraahTajweedStore.shared.wordRules(tag: tag, surah: surah.id, ayah: ayah.id)?[focus.token], !rules.isEmpty else { return [] }
        let hidden = settings.riwayahTajweedHiddenRuleSet
        var seen = Set<String>()
        return QiraahTajweedStore.shared.legend(for: tag).filter { entry in
            !hidden.contains(entry.key) && rules.contains { $0.letter == entry.letter } && seen.insert(entry.key).inserted
        }
    }

    /// The reading rules that show on this word, in the Legend's order: none while Reading Rules are off, and never a
    /// rule whose letter the print's own color covers.
    private func readingRules(_ focus: Focus) -> [TajweedLegendCategory] {
        guard let showing = settings.riwayahReadingRules else { return [] }
        let shown = QiraahTajweedStore.shared.shownReadingRules(
            tag: tag, surah: surah.id, ayah: ayah.id, text: focus.text,
            hiddenRules: settings.riwayahTajweedHiddenRuleSet, reading: showing.rules)
        let end = min(NSMaxRange(focus.range), shown.count)
        guard focus.range.location < end else { return [] }
        let found = Set(shown[focus.range.location..<end].compactMap { $0?.rawValue })
        return TajweedLegendCategory.allCases.filter { found.contains($0.rawValue) }
    }

    /// One rule: its color, its two names, and how it is recited. `hafs`: what Hafs does where another riwayah's rule
    /// stands, under it as on the Legend's cards.
    private func ruleRow(color: Color, english: String, arabic: String, description: String, hafs: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                Circle()
                    .fill(color)
                    .frame(width: 12, height: 12)
                Text(english)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Spacer()
                Text(arabic)
                    .arabicName(.subheadline)
                    .foregroundColor(color)
            }
            if !description.isEmpty {
                Text(description)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let hafs { QiraahHafsLine(text: hafs).padding(.top, 3) }
        }
        .accessibilityElement(children: .combine)
    }
}
#endif
