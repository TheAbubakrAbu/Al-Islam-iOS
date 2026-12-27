import SwiftUI

#if os(iOS)
import Charts

@MainActor
final class AyahTafsirViewModel: ObservableObject {
    /// Every edition's entry for this ayah, in author order, read straight out of the bundled packs.
    /// All six are bundled, so this is synchronous and complete from the first render - no loading
    /// states, no error states, no network, no session cache to rehydrate.
    @Published private(set) var tafsirs: [AyahTafsirEntry] = []

    private let surah: Int
    private let ayah: Int

    init(surah: Int, ayah: Int) {
        self.surah = surah
        self.ayah = ayah
    }

    func loadIfNeeded() {
        guard tafsirs.isEmpty else { return }
        tafsirs = TafsirAuthor.allCases.compactMap {
            TafsirStore.shared.entry(author: $0, surah: surah, ayah: ayah)
        }
    }

    func hasEntry(for author: TafsirAuthor) -> Bool {
        tafsirs.contains { author.matches($0.author) }
    }
}

#if canImport(FoundationModels)
extension TafsirAuthor {
    /// The "=== ... ===" section heading this edition gets in the multi-source summarize source -
    /// language spelled out so the model knows what it is reading. Internal (not private): the shared
    /// gatherer `AyahAISources` labels the same six editions for every ayah AI entry point.
    var summarizeSectionLabel: String {
        switch self {
        case .ibnKathir:       return "Tafsir Ibn Kathir (English)"
        case .maarifUlQuran:   return "Maarif Ul Quran (English)"
        case .tazkirulQuran:   return "Tazkirul Quran (English)"
        case .ibnKathirArabic: return "Tafsir Ibn Kathir (Arabic)"
        case .tabariArabic:    return "Tafsir al-Tabari (Arabic)"
        case .saadiArabic:     return "Tafsir as-Sa'di (Arabic)"
        }
    }

    /// `summarizeSectionLabel` in the reader's language, for the summarize sheet's own title.
    var summarizeSectionDisplayLabel: String {
        switch self {
        case .ibnKathir:       return String(localized: "Tafsir Ibn Kathir (English)")
        case .maarifUlQuran:   return String(localized: "Maarif Ul Quran (English)")
        case .tazkirulQuran:   return String(localized: "Tazkirul Quran (English)")
        case .ibnKathirArabic: return String(localized: "Tafsir Ibn Kathir (Arabic)")
        case .tabariArabic:    return String(localized: "Tafsir al-Tabari (Arabic)")
        case .saadiArabic:     return String(localized: "Tafsir as-Sa'di (Arabic)")
        }
    }
}
#endif

struct AyahTafsirSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// NOT @ObservedObject: the sheet only reads the long-loaded quran array. Observing it meant every
    /// background publish (search-index rebuilds, prewarm state) re-rendered the whole sheet mid-read.
    let quranData = QuranData.shared
    @Environment(\.dismiss) private var dismiss

    let surahName: String
    let surahNumber: Int
    let ayahNumber: Int

    @StateObject private var viewModel: AyahTafsirViewModel
    @State private var searchText = ""
    @State private var matchCount = 0
    @State private var currentMatchIndex = 0
    @State private var showSummarize = false
    #if canImport(FoundationModels)
    /// A summary of ONE edition - the one on screen - in English or Arabic (the top-right button
    /// summarizes all six plus the riwayat and translations).
    @State private var singleSummary: SingleTafsirSummary?
    #endif
    @AppStorage("quran.tafsir.author") private var selectedAuthorRawValue = TafsirAuthor.ibnKathir.rawValue

    init(surahName: String, surahNumber: Int, ayahNumber: Int) {
        self.surahName = surahName
        self.surahNumber = surahNumber
        self.ayahNumber = ayahNumber
        _viewModel = StateObject(wrappedValue: AyahTafsirViewModel(surah: surahNumber, ayah: ayahNumber))
    }

    private var selectedAuthor: TafsirAuthor {
        get { TafsirAuthor(rawValue: selectedAuthorRawValue) ?? .ibnKathir }
        nonmutating set { selectedAuthorRawValue = newValue.rawValue }
    }

    private var selectedAuthorBinding: Binding<TafsirAuthor> {
        Binding(
            get: { selectedAuthor },
            set: { selectedAuthor = $0 }
        )
    }

    private var selectedTafsirEntry: AyahTafsirEntry? {
        if let match = viewModel.tafsirs.first(where: { selectedAuthor.matches($0.author) }) {
            return match
        }
        // Falling back to an English entry under an Arabic heading would show the wrong tafsir -
        // an Arabic edition with no entry shows the placeholder instead.
        return selectedAuthor.isArabic ? nil : viewModel.tafsirs.first
    }

    private var selectedTafsirText: String? {
        selectedTafsirEntry?.content
    }

    private var hasActiveSearch: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// No `ScrollViewProxy` any more: the body is one text view, so there are no per-block view ids to
    /// scroll to. Moving the current index is enough - `TafsirMarkdownView` boxes that match and scrolls
    /// the enclosing scroll view to it.
    private func recomputeMatches() {
        matchCount = TafsirMarkdownView.matchCount(markdown: selectedTafsirText ?? "", query: searchText)
        currentMatchIndex = 0
    }

    private func goToMatch(_ delta: Int) {
        guard matchCount > 0 else { return }
        currentMatchIndex = (currentMatchIndex + delta + matchCount) % matchCount
    }

    private var tafsirAyahRange: ClosedRange<Int> {
        // The pack's own run of ayahs for this passage, not the numbers read out of the source's sentence:
        // "8:75 to 9:1" read as 8:1-75, and a title that changed with the ayah tapped (2026-12-26).
        // The Arabic editions carry no group sentence and stay on the tapped ayah.
        guard let entry = selectedTafsirEntry, entry.groupVerse != nil else { return ayahNumber...ayahNumber }
        return entry.passageAyahs
    }

    private var tafsirArabicAyahs: [Ayah] {
        quranData.surah(surahNumber)?.ayahs.filter {
            // Hafs ayahs: a tafsir explains Hafs's numbering, and the card draws Hafs (`drawsHafs`).
            tafsirAyahRange.contains($0.id) && $0.existsInQiraah(nil, surahID: surahNumber)
        } ?? []
    }

    private var tafsirRangeTitle: String {
        // Same reference format as every other ayah sheet (e.g. "Al-Baqarah 1:1-5"), so the tafsir card's
        // heading matches the page actions sheet and the rest.
        ayahSheetTitle(surahNumber: surahNumber, ayahNumber: tafsirAyahRange.lowerBound,
                       endAyah: tafsirAyahRange.upperBound == tafsirAyahRange.lowerBound ? nil : tafsirAyahRange.upperBound)
    }

    /// `tafsirRangeTitle` with the transliteration, for the titles the on-device model reads.
    private var tafsirRangeModelTitle: String {
        ayahSheetTitle(surahNumber: surahNumber, ayahNumber: tafsirAyahRange.lowerBound,
                       endAyah: tafsirAyahRange.upperBound == tafsirAyahRange.lowerBound ? nil : tafsirAyahRange.upperBound,
                       english: true)
    }

    /// Compiled once (Phase 10.8): the parse ran on every body pass of the tafsir sheet, several times.
    private static let groupVerseRegex = try? NSRegularExpression(pattern: #"(\d{1,3})\s*:\s*(\d{1,3})"#)
    private func parsedAyahRange(from groupVerse: String?) -> ClosedRange<Int>? {
        guard let groupVerse else { return nil }
        let trimmed = groupVerse.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // The API sends a full SENTENCE: "You are reading a tafsir for the group of verses 27:15 to
        // 27:19". The old parse split on ":" and took the LAST piece - just "19" - which collapsed a
        // five-ayah group to one and mistitled the card ("27:19" for a tap on 16). Pull every
        // surah:ayah pair instead and span their AYAH numbers.
        var ayahNumbers: [Int] = []
        if let regex = Self.groupVerseRegex {
            let matches = regex.matches(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed))
            for match in matches {
                if let range = Range(match.range(at: 2), in: trimmed), let ayah = Int(trimmed[range]) {
                    ayahNumbers.append(ayah)
                }
            }
        }
        // No S:A pairs at all (some editions send bare numbers): fall back to every number present.
        if ayahNumbers.isEmpty {
            ayahNumbers = trimmed
                .components(separatedBy: CharacterSet.decimalDigits.inverted)
                .compactMap { Int($0) }
                .filter { $0 != surahNumber }   // a stray surah number isn't an ayah bound
        }
        guard var lower = ayahNumbers.min(), var upper = ayahNumbers.max() else { return nil }

        // The tapped ayah is, by definition, part of this tafsir's group - the shown range must
        // always contain it, whatever the sentence said.
        lower = min(lower, ayahNumber)
        upper = max(upper, ayahNumber)

        let maxAyah = quranData.surah(surahNumber)?.numberOfAyahs(for: nil) ?? upper
        let clampedLower = min(max(lower, 1), maxAyah)
        let clampedUpper = min(max(upper, clampedLower), maxAyah)
        return clampedLower...clampedUpper
    }

    /// Two-level author choice, pinned under the bar (see `body`): `TafsirEditionPickers`, which the
    /// whole-surah tafsir shares.
    private var editionPickers: some View {
        TafsirEditionPickers(selection: selectedAuthorBinding)
    }

    var body: some View {
        // A NavigationStack on iOS 16+ (`SheetNavigationContainer`): the comparison doors under the
        // ayah card push their pages inside this sheet (Abu, 2026-10-22).
        SheetNavigationContainer {
            // The ScrollView is ALWAYS mounted - the loading skeleton overlays it instead of replacing
            // it. A structural swap here gave the ScrollView a fresh identity whenever the state
            // flipped, which reset the reader's scroll position mid-read.
            Group {
                    ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            arabicAyahsCard
                            comparisonLinks
                            // Under the ayah, not over it (Abu, 2026-11-30: the notice "should either be
                            // removed or placed underneath ... same thing with tafsir built into the
                            // app"): the ayah is what the sheet opens on.
                            noticeCard

                            if let tafsirText = selectedTafsirText {
                                VStack(alignment: selectedAuthor.isArabic ? .trailing : .leading, spacing: 12) {
                                    EitherScriptTitle(selectedAuthor.displayTitle, .headline)
                                        .frame(maxWidth: .infinity, alignment: selectedAuthor.isArabic ? .trailing : .leading)

                                    // Summarize JUST this edition (Abu, 2026-09-05: "maybe I just want that
                                    // tafsir summarized"); the toolbar's sparkles button does all of them.
                                    // An Arabic edition offers English and, when the on-device model can
                                    // write it, Arabic.
                                    // An Arabic edition gets its chips only once the model can read Arabic
                                    // (`OnDeviceAsk.supportsArabic`): until then the prompt is rejected
                                    // whatever language the answer is asked in.
                                    #if canImport(FoundationModels)
                                    if OnDeviceAsk.isAvailable, !selectedAuthor.isArabic || OnDeviceAsk.supportsArabic {
                                        let author = selectedAuthor
                                        HStack(spacing: 8) {
                                            SummarizeChip(title: author.isArabic ? String(localized: "Summarize in English") : String(localized: "Summarize This Tafsir")) {
                                                singleSummary = SingleTafsirSummary(author: author, language: .english)
                                            }
                                            if author.isArabic {
                                                SummarizeChip(title: "لَخِّص بِالعَرَبِيَّة".shownTashkeel) {
                                                    singleSummary = SingleTafsirSummary(author: author, language: .arabic)
                                                }
                                            }
                                        }
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: author.isArabic ? .trailing : .leading)
                                    }
                                    #endif

                                    tafsirContentView(for: tafsirText)
                                        .frame(maxWidth: .infinity, alignment: selectedAuthor.isArabic ? .trailing : .leading)
                                }
                                .frame(maxWidth: .infinity, alignment: selectedAuthor.isArabic ? .trailing : .leading)
                                // Same trap as the ayah card above, on the tafsir PROSE: the Arabic branch
                                // asked for `.trailing` and then set an RTL environment, which resolves
                                // `.trailing` to the LEFT edge - so an Arabic tafsir (Ibn Kathir, al-Tabari,
                                // as-Sa'di) rendered leading. Pinned left-to-right so `.trailing` is the
                                // right edge and `.leading` the left, matching how `TafsirMarkdownView`'s
                                // `textAlignment` is read on the Surah Info sheet, which sets no override.
                                .environment(\.layoutDirection, .leftToRight)
                                .id(selectedAuthor.rawValue)
                                .textSelection(.enabled)
                            } else {
                                tafsirPlaceholder(
                                    title: String(localized: "No Tafsir Found"),
                                    systemImage: "text.book.closed",
                                    message: String(localized: "This edition has no tafsir for this ayah.")
                                )
                            }
                        }
                        .padding()
                    }
                    // The edition pickers ride as a safe-area inset ABOVE the scroll view, not as its
                    // first rows: a reader deep in a long tafsir switches language or author without
                    // scrolling back to the top (Abu, 2026-09-28). Same build as the comparison sheets'
                    // pinned strips (a material band under the bar, a divider at its foot).
                    .safeAreaInset(edge: .top, spacing: 0) { editionPickers }
                    .onChange(of: searchText) { _ in recomputeMatches() }
                    .onChange(of: selectedTafsirText) { _ in recomputeMatches() }
                    #if DEBUG
                    // "-scrollTafsirToText" scrolls the selected edition's title to the top a beat after
                    // the sheet appears, so a headless screenshot shows the per-edition summarize chips.
                    .onAppear {
                        guard ProcessInfo.processInfo.arguments.contains("-scrollTafsirToText") else { return }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            withAnimation { proxy.scrollTo(selectedAuthor.rawValue, anchor: .top) }
                        }
                    }
                    #endif
                    }
            }
            .countsOpening(.tafsir)
            // Title reflects the tafsir's FULL range: when the selected tafsir groups several ayahs (Ibn
            // Kathir often does) it reads e.g. "Al-Baqarah 1:1-5", not just the tapped ayah.
            .navigationTitle(ayahSheetTitle(surahNumber: surahNumber, ayahNumber: tafsirAyahRange.lowerBound, endAyah: tafsirAyahRange.upperBound))
            .navigationBarTitleDisplayMode(.inline)
            // The app's own bottom search bar, not `.searchable` - matching the reciter picker
            // (`SettingsQuranView.reciterSearchControlsInset`) and every other search in the app.
            // Behavior is unchanged: the same `searchText` still drives `recomputeMatches` and the find bar.
            // `spacing: 0`: the find bar stacked above carries its own cushion; pre-26 `safeAreaInset`
            // added a default 8pt on top of it that iOS 26's `safeAreaBar` does not.
            .adaptiveSafeArea(edge: .bottom, spacing: 0) {
                // The find bar rides in the search bar's own inset, right above the field, so a sheet's
                // Now Playing bar (drawn at the top of this inset, see `SheetBottomBarPlayer`) sits over
                // both instead of between them.
                VStack(spacing: 2) {
                    if hasActiveSearch {
                        TafsirFindBar(
                            current: currentMatchIndex,
                            total: matchCount,
                            onPrevious: { goToMatch(-1) },
                            onNext: { goToMatch(1) }
                        )
                    }
                    // Share beside the field, the AI at the top right (Abu, 2026-11-24).
                    SearchBarWithShare(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                                       placeholder: String(localized: "Search tafsir"), share: pageShare)
                        .padding(.horizontal, 24)
                        .padding(.bottom, BottomBarCushion.standard)
                }
                .background(Color.white.opacity(0.00001))
            }
            .dismissKeyboardOnScroll()
            .sheetDismissToolbar()
            .accentWashedBackground()
            // On-device AI: summarize EVERYTHING the app has for this ayah - all six tafsir editions
            // plus the riwayat readings and the English translations (the shared `AyahAISources`
            // gathering), then chat about them, grounded only on those texts. Hidden entirely when
            // Apple Intelligence is unavailable (the Ask pattern).
            #if canImport(FoundationModels)
            .toolbar {
                // The availability check lives INSIDE the item (ViewBuilder, iOS 15-safe):
                // conditional toolbar items need the iOS 16 ToolbarContentBuilder.
                ToolbarItem(placement: .primaryAction) {
                    if OnDeviceAsk.isAvailable, !viewModel.tafsirs.isEmpty {
                        SummarizeToolbarButton { showSummarize = true }
                    }
                }
            }
            .sheet(item: $singleSummary) { request in
                // The English section label ("Tafsir Ibn Kathir (Arabic)"), not the Arabic display title:
                // an Arabic title inside an English sentence reorders under bidi ("on 2:2 تفسير ابن كثير").
                let title = "\(request.author.summarizeSectionLabel) on \(tafsirRangeModelTitle)"
                let displayTitle = String(localized: "\(request.author.summarizeSectionDisplayLabel) on \(tafsirRangeTitle)")
                let content = viewModel.tafsirs.first(where: { request.author.matches($0.author) })?.prose ?? ""
                if request.author.isArabic {
                    // An Arabic edition cannot go in alone: the model rejects a prompt that is mostly
                    // Arabic ("Unsupported language", seen 2026-09-05). It travels as the FOCUSED
                    // section of a multi-source prompt, with the ayah's English translations and an
                    // English commentary (Ibn Kathir's English edition) as context - see
                    // `OnDeviceAsk.streamSummary(focus:)`.
                    let combined = Self.focusedArabicSource(
                        author: request.author, content: content,
                        surahNumber: surahNumber, ayahNumber: ayahNumber, tafsirs: viewModel.tafsirs
                    )
                    SummarizeSheet(
                        title: title,
                        displayTitle: displayTitle,
                        sourceText: combined.text,
                        multiSource: true,
                        sourceTruncated: combined.truncated,
                        language: request.language,
                        focus: request.author.summarizeSectionLabel
                    )
                } else {
                    SummarizeSheet(title: title, displayTitle: displayTitle, sourceText: content, language: request.language)
                }
            }
            .sheet(isPresented: $showSummarize) {
                SummarizeSheet(
                    title: "\(AyahAISources.combinedTitlePrefix) of \(tafsirRangeModelTitle)",
                    displayTitle: AyahAISources.combinedDisplayTitle(of: tafsirRangeTitle),
                    sourceText: "",
                    multiSource: true,
                    gatherSource: {
                        // The tafsirs and riwayat are instant local reads; the online translation
                        // editions are fetched best-effort (bundled ones go in regardless).
                        let online = await AyahAISources.fetchOnlineTranslations(surahNumber: surahNumber, hafsAyah: ayahNumber)
                        return OnDeviceAsk.combinedSource(
                            AyahAISources.combinedSections(
                                surahNumber: surahNumber,
                                ayahNumber: ayahNumber,
                                emphasis: .tafsir,
                                onlineTranslations: online,
                                hafsNumbered: true
                            )
                        )
                    },
                    excludedNote: AyahAISources.arabicExcludedNote
                )
            }
            #endif
        }
        // `.task`, not `.onAppear`: the sheet's first frame presents empty and the entries fill it a
        // turn later, so the lookup no longer sits inside the presentation transaction (Phase 5 step 11).
        .task {
            viewModel.loadIfNeeded()
            #if DEBUG && canImport(FoundationModels)
            // "-summarizeTafsir en|ar" opens the single-edition summary of the selected tafsir a beat
            // after the sheet appears (its chip cannot be tapped headlessly).
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-summarizeTafsir"), i + 1 < args.count {
                let language: OnDeviceAsk.SummaryLanguage = args[i + 1] == "ar" ? .arabic : .english
                if !OnDeviceAsk.supportsArabic {
                    NSLog("SUMMARIZE TAFSIR: Arabic unsupported on this model")
                }
                // "-summarizeDelay <seconds>": how long the tafsir is "read" first (default 1).
                let delay = args.firstIndex(of: "-summarizeDelay").flatMap { $0 + 1 < args.count ? Double(args[$0 + 1]) : nil } ?? 1
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                if args[i + 1] == "all" {
                    showSummarize = true
                } else {
                    singleSummary = SingleTafsirSummary(author: selectedAuthor, language: language)
                }
            }
            #endif
        }
    }

    #if canImport(FoundationModels)
    /// The focused multi-source text for an Arabic edition: the edition itself (first, the focus),
    /// the ayah's bundled English translations, and Ibn Kathir's English edition as an orienting
    /// commentary. Pre-clipped so the English outweighs the Arabic for the model's language check
    /// while the whole stays inside its context window (Arabic tokenizes denser than English).
    static func focusedArabicSource(author: TafsirAuthor, content: String, surahNumber: Int, ayahNumber: Int,
                                    tafsirs: [AyahTafsirEntry]) -> (text: String, truncated: Bool) {
        let arabicLimit = 3000
        let englishLimit = 4000
        var truncated = false
        func clipped(_ text: String, _ limit: Int) -> String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count > limit else { return trimmed }
            truncated = true
            return String(trimmed.prefix(limit)) + "…"
        }
        var sections = [OnDeviceAsk.SummarizeSection(label: author.summarizeSectionLabel, text: clipped(content, arabicLimit))]
        // The sheet is numbered by Hafs (offered under Hafs only; a shared link carries Hafs's
        // number), so its own number is the anchor: mapped again under another riwayah it gave
        // the summary a neighbouring ayah's English (2026-12-25).
        let anchor = ayahNumber
        let translations = AyahAISources.translationsText(surahNumber: surahNumber, hafsAyah: anchor, online: [:])
        if !translations.isEmpty {
            sections.append(OnDeviceAsk.SummarizeSection(label: "English translations of this ayah (context only)", text: translations))
        }
        if let english = tafsirs.first(where: { TafsirAuthor.ibnKathir.matches($0.author) })?.content {
            sections.append(OnDeviceAsk.SummarizeSection(
                label: "\(TafsirAuthor.ibnKathir.summarizeSectionLabel), for orientation only",
                text: clipped(english, englishLimit)
            ))
        }
        let combined = OnDeviceAsk.combinedSource(sections)
        return (combined.text, truncated || combined.truncated)
    }
    #endif

    /// The sheet's link (it opens this ayah's tafsir in the app) and the edition on screen as text:
    /// its name, the ayahs it covers, the tafsir itself, and the link to read it in the app.
    private var pageShare: PageShare {
        let link = AppLink.tafsir(surah: surahNumber, ayah: ayahNumber)
        let title = String(localized: "Tafsir of \(tafsirRangeTitle)")
        let author = selectedAuthor
        let content = selectedTafsirEntry?.prose
        return PageShare(link: link, title: title, text: {
            guard let content else { return nil }
            let prose = AskAIText.stripMarkdown(TafsirMarkdownView.normalizedMarkdown(content))
                .replacingOccurrences(of: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !prose.isEmpty else { return nil }
            return [author.displayTitle, tafsirRangeTitle, prose, link.url.absoluteString].joined(separator: "\n\n")
        }, textLabel: String(localized: "Share Tafsir"))
    }

    private var noticeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Built Into the App", systemImage: "internaldrive")
                .font(.subheadline.weight(.semibold))

            Text("Every tafsir is built into the app and works offline: three English editions (Ibn Kathir, Maarif Ul Quran, Tazkirul Quran) and three Arabic (Ibn Kathir, al-Tabari, as-Sa'di). Nothing is downloaded.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.secondary.opacity(0.1))
        )
    }

    // The SAME card the page actions sheet shows for a tapped ayah (Abu, 2026-09-05: "make it use the
    // same exact code ... so it looks and acts the exact same"): the group's ayahs as one run in the
    // reader's rendering, every word opening its card on one tap, the plain-text toggle, the
    // reference caption, the translation of every ayah the tafsir covers, and any notes.
    @ViewBuilder
    private var arabicAyahsCard: some View {
        if let surah = quranData.surah(surahNumber) {
            // No size stepper here (Abu, 2026-10-22: "for tafsir dont have + or -"), and a FIXED 80%
            // (Abu, 2026-10-28: "it is so big make it like 80% and make it fixed not able to be
            // changed"): it no longer follows the actions sheet's remembered scale.
            AyahPreviewCard(surah: surah, ayahs: tafsirArabicAyahs, fixedScale: 0.8, drawsHafs: true)
                .animation(.easeInOut, value: tafsirRangeTitle)
        }
    }

    /// The doors to the tapped ayah's two comparison pages, pushed INSIDE this sheet (Abu,
    /// 2026-10-22: "for tafsir have a button to see english comparison within it to open another
    /// page in it ... and show qiraah comparison too if show qiraah is true"). The same titles and
    /// icons as the ayah menus' Study Ayah entries, and the same gate on the riwayat door.
    private var comparisonLinks: some View {
        HStack(spacing: 8) {
            if settings.isHafsDisplay {
                comparisonLink(title: String(localized: "Translation Comparison"), systemImage: "character.book.closed") {
                    AyahEnglishComparisonSheet(surahNumber: surahNumber, ayahNumber: ayahNumber, embedded: true)
                }
            }

            if settings.showQiraahDetails {
                comparisonLink(title: String(localized: "Qiraah Comparison"), systemImage: "character.book.closed.fill.ar") {
                    // The comparison is asked for by the reader's number; this sheet holds Hafs's (2026-12-25).
                    AyahQiraahComparisonSheet(surahNumber: surahNumber,
                                              ayahNumber: QiraahComparison.readerNumber(forHafs: ayahNumber, surahID: surahNumber),
                                              embedded: true)
                }
            }
        }
        // One height for both, though the longer title shrinks to fit.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func comparisonLink<Destination: View>(
        title: String,
        systemImage: String,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink(destination: LazyDestination(build: destination)) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(settings.accentColor.accent1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 9)
                .padding(.horizontal, 10)
                .background(
                    Capsule(style: .continuous)
                        .fill(settings.accentColor.accent1.opacity(0.12))
                )
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture().onEnded { settings.hapticFeedback() })
    }

    @ViewBuilder
    private func tafsirContentView(for content: String) -> some View {
        TafsirMarkdownView(
            markdown: content,
            searchText: searchText,
            accent: settings.accentColor.color,
            textAlignment: selectedAuthor.isArabic ? .trailing : .leading,
            currentMatchIndex: currentMatchIndex
        )
    }

    private func tafsirPlaceholder(title: String, systemImage: String, message: String) -> some View {
        EmptyStateView(message, symbol: systemImage, title: title, size: .page)
    }
}

/// The tafsir edition choice in two levels: language first, then the three editions of that language
/// (six segments in one control were unreadably cramped). A material band with a divider at its foot,
/// pinned under the bar by its host: the ayah tafsir sheet and the whole-surah tafsir.
///
/// The same two levels as About this Surah's band, in the same controls: a segment for the language,
/// chips for the editions (Abu, 2026-11-30: "Either use double picker for all or use picker then
/// button make it consistent"). The editions were a second segmented control; chips because About
/// this Surah's four sources cannot be segments ("the picker is too crowded", 2026-09-07), and a
/// two-way language choice is what a segment is for.
private struct TafsirEditionPickers: View {
    private let settings = Settings.shared
    @Binding var selection: TafsirAuthor

    /// Flipping languages jumps to the counterpart edition (Ibn Kathir stays Ibn Kathir across the
    /// flip; the others land on their language's first edition).
    private var languageBinding: Binding<Bool> {
        Binding(
            get: { selection.isArabic },
            set: { wantsArabic in
                guard wantsArabic != selection.isArabic else { return }
                if wantsArabic {
                    selection = selection == .ibnKathir ? .ibnKathirArabic : (TafsirAuthor.arabicCases.first ?? .ibnKathirArabic)
                } else {
                    selection = selection == .ibnKathirArabic ? .ibnKathir : (TafsirAuthor.englishCases.first ?? .ibnKathir)
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 8) {
            Picker("Language", selection: languageBinding) {
                Text("English").tag(false)
                ArabicSegmentLabel("العَرَبِيَّة").tag(true)
            }
            .pickerStyle(.segmented)

            ChoiceChipRow(
                choices: (selection.isArabic ? TafsirAuthor.arabicCases : TafsirAuthor.englishCases)
                    .map { ChoiceChipRow<TafsirAuthor>.Choice(id: $0, title: $0.shortTitle) },
                selection: $selection,
                // The tafsir under the band is one long text view: swapped in one step, not faded
                // across a spring (the chip's own fill still eases).
                animatesSelection: false
            )
            // A new language is a new row of chips: rebuilt, so it starts at its own selection.
            .id(selection.isArabic)
            .onChange(of: selection) { _ in settings.hapticFeedback() }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .overlay(Divider(), alignment: .bottom)
    }
}

/// The second level under a language segment, as a row of scrolling chips rather than a segmented
/// control: About this Surah's sources and the tafsir editions (`TafsirEditionPickers`) wear the same
/// row. Five surah info sources crushed segments into "Outline (…" and "Passage…" (Abu, 2026-09-07:
/// "the picker is too crowded"). The selected chip scrolls into view when the row appears, since the
/// remembered choice may be the last one.
private struct ChoiceChipRow<ID: Hashable>: View {
    struct Choice: Identifiable {
        let id: ID
        let title: String
    }

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let choices: [Choice]
    @Binding var selection: ID
    /// Whether the new selection lands inside an animation, carrying the content that hangs on it.
    var animatesSelection = true

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(choices) { choice in
                        let selected = choice.id == selection
                        Button {
                            if animatesSelection {
                                withAnimation(.easeInOut) { selection = choice.id }
                            } else {
                                selection = choice.id
                            }
                        } label: {
                            // The Arabic editions are named in Arabic, in an English interface too.
                            EitherScriptTitle(choice.title, .subheadline)
                                .lineLimit(1)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .foregroundStyle(selected ? Color.white : settings.accentColor.color)
                                .background(
                                    Capsule()
                                        .fill(selected ? settings.accentColor.color : settings.accentColor.color.opacity(0.12))
                                )
                                .contentShape(Capsule())
                                .animation(.easeInOut(duration: 0.15), value: selected)
                        }
                        .buttonStyle(.plain)
                        .id(choice.id)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
            }
            // Next turn: on appear the strip's chips are not laid out yet, and an immediate scrollTo
            // left the chosen choice uncentred (Quality Guide G12).
            .onAppear { DispatchQueue.main.async { proxy.scrollTo(selection, anchor: .center) } }
            .onChange(of: selection) { id in
                withAnimation(.easeInOut) { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }
}

private extension SurahInfoSource {
    /// "Outline (Quranpedia)" → "Outline": the chip drops the parenthetical, the heading keeps it.
    var shortName: String {
        name.replacingOccurrences(of: #"\s*\([^)]*\)\s*$"#, with: "", options: .regularExpression)
    }

    /// The name as the reader sees it (`short`: the chip's). Ibn Ashur ships twice, an English
    /// translation and the Arabic original, and the Arabic interface translated both names to the
    /// same "ابن عاشور": when another source would read the same, the name carries its language.
    func displayName(short: Bool, among sources: [SurahInfoSource]) -> String {
        let shown = (short ? shortName : name).localizedDisplay
        let clashes = sources.contains {
            $0.name != name && (short ? $0.shortName : $0.name).localizedDisplay == shown
        }
        guard clashes else { return shown }
        let language = name.isMostlyArabicScript ? String(localized: "Arabic") : String(localized: "English")
        return String(localized: "\(shown) (\(language))")
    }
}

/// "About this Surah" sheet - bundled surah background, mirroring the Tafsir sheet: a source picker
/// (Maududi / Ibn Ashur), searchable content, and the same accent-foreground search match (no highlight box).
struct SurahInfoSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    /// "Your Stats": the opened and played counts.
    @ObservedObject private var quranCounts = QuranCounts.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject var quranData = QuranData.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.dismiss) private var dismiss

    let surahName: String
    let surahNumber: Int

    /// `surahName` stays the transliteration (playback stores it, the model reads it); the sheet's
    /// own titles show the interface's name.
    private var displaySurahName: String { Surah.displayName(id: surahNumber, stored: surahName) }

    @State private var searchText = ""
    @State private var matchCount = 0
    @State private var currentMatchIndex = 0
    @State private var showSummarize = false
    #if canImport(FoundationModels)
    /// A summary of ONE source - the one on screen (the toolbar button summarizes every source).
    @State private var singleSummary: SingleSourceSummary?
    #endif
    @AppStorage("quran.surahInfo.source") private var selectedSourceName = ""
    /// The English | Arabic picker's side (Abu, 2026-11-30: "Add an English Arabic picker for Surah
    /// info just like tafsir"). Its own value rather than the selected source's language: the outline
    /// carries both languages and sits on both sides, so it cannot say which side is up.
    @AppStorage("quran.surahInfo.arabic") private var arabicSide = false
    #if DEBUG
    @State private var debugOpenSurahTafsir = false
    #endif
    /// The topic whose page the themes card pushed.
    @State private var themeTopic: ThemeTopic?

    /// The sources as the sheet DRAWS them: the outlines' ayah headings in the interface's language.
    private var sources: [SurahInfoSource] { sourceList(localized: true) }

    /// The same sources as the on-device model reads them: the outlines' headings and credit stay
    /// English, whatever the interface's language. Same names, same order as `sources`.
    private var modelSources: [SurahInfoSource] { sourceList(localized: false) }

    /// One source's text as the model reads it (`modelSources`), by its name.
    private func modelContents(of source: SurahInfoSource) -> String {
        modelSources.first(where: { $0.name == source.name })?.contents ?? source.contents
    }

    private func sourceList(localized: Bool) -> [SurahInfoSource] {
        var list = quranData.surahInfoSources(for: surahNumber)
        // Quranpedia's passage outline rides in as one more source: this sheet's picker, search,
        // and markdown handling all apply to it unchanged. Appended HERE (not in QuranData) so
        // targets that compile QuranData without the themes pack - the widget - never need the
        // store symbol.
        if let outline = SurahSectionsStore.shared.outlineMarkdown(surah: surahNumber, localized: localized) {
            list.append(SurahInfoSource(name: "Outline (Quranpedia)", contents: outline))
        }
        // The Quranic Universal Library's passage themes, one sentence per run of ayahs, the same way.
        if let themes = AyahThemesStore.shared.outlineMarkdown(surah: surahNumber, localized: localized) {
            list.append(SurahInfoSource(name: "Passage Themes (QUL)", contents: themes))
        }
        return list
    }

    /// Quranpedia's outline gives every passage in English AND Arabic, so it belongs to both sides.
    private static func isBilingual(_ source: SurahInfoSource) -> Bool {
        source.name.hasPrefix("Outline")
    }

    /// An Arabic source: its name is (ابن عاشور), or its text opens in Arabic. Only the opening is read:
    /// this runs on every pass, and a whole source is tens of thousands of letters.
    private static func isArabicSource(_ source: SurahInfoSource) -> Bool {
        source.name.isMostlyArabicScript || isArabic(String(source.contents.prefix(400)))
    }

    /// Whether the surah has sources on both sides; with only one language the picker stays away.
    private var hasBothLanguages: Bool {
        let single = sources.filter { !Self.isBilingual($0) }
        return single.contains(where: Self.isArabicSource) && single.contains { !Self.isArabicSource($0) }
    }

    /// The sources on the picker's side, in the bundled order: the chips and the text come from these.
    private var sideSources: [SurahInfoSource] {
        guard hasBothLanguages else { return sources }
        return sources.filter { Self.isBilingual($0) || Self.isArabicSource($0) == arabicSide }
    }

    private var selectedSource: SurahInfoSource? {
        sideSources.first(where: { $0.name == selectedSourceName }) ?? sideSources.first
    }

    /// The language segment. A flip keeps Ibn Ashur on Ibn Ashur (he ships in both languages) and the
    /// outline on the outline (it is on both sides); anything else lands on the new side's first source.
    private var languageBinding: Binding<Bool> {
        Binding(
            get: { arabicSide },
            set: { wantsArabic in
                guard wantsArabic != arabicSide else { return }
                let current = selectedSource
                arabicSide = wantsArabic
                settings.hapticFeedback()
                if let current, Self.isBilingual(current) { return }
                let side = sideSources
                let isIbnAshur: (SurahInfoSource) -> Bool = { $0.name.contains("Ashur") || $0.name.contains("عاشور") }
                if let current, isIbnAshur(current), let counterpart = side.first(where: isIbnAshur) {
                    selectedSourceName = counterpart.name
                } else if let first = side.first {
                    selectedSourceName = first.name
                }
            }
        )
    }

    /// The side the remembered source is on, once, as the sheet opens: a reader who last chose
    /// ابن عاشور opens on the Arabic side with it still chosen.
    private func seedLanguageSide() {
        guard hasBothLanguages,
              let remembered = sources.first(where: { $0.name == selectedSourceName }),
              !Self.isBilingual(remembered) else { return }
        let arabic = Self.isArabicSource(remembered)
        if arabic != arabicSide { arabicSide = arabic }
    }

    private var selectedSourceBinding: Binding<String> {
        Binding(
            get: { selectedSource?.name ?? "" },
            set: { selectedSourceName = $0 }
        )
    }

    /// Starting the surah from this sheet closes it: you asked to LISTEN to the surah, so the reader - not
    /// the background info you were reading - is what should be on screen. Deferred by one runloop turn so
    /// the action (including one taken from the Repeat menu, whose own dismissal is still animating) has
    /// fully completed before its host goes away.
    private func dismissAfterStartingPlayback() {
        DispatchQueue.main.async { dismiss() }
    }

    /// True when the text is mostly Arabic script, so the sheet can lay it out right-to-left.
    private static func isArabic(_ text: String) -> Bool {
        var arabic = 0, latin = 0
        for scalar in text.unicodeScalars {
            let v = scalar.value
            if (0x0600...0x06FF).contains(v) || (0x0750...0x077F).contains(v) || (0x08A0...0x08FF).contains(v) {
                arabic += 1
            } else if (0x41...0x5A).contains(v) || (0x61...0x7A).contains(v) {
                latin += 1
            }
        }
        return arabic > latin
    }

    private var hasActiveSearch: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// No `ScrollViewProxy` any more: the body is one text view, so there are no per-block view ids to
    /// scroll to. Moving the current index is enough - `TafsirMarkdownView` boxes that match and scrolls
    /// the enclosing scroll view to it.
    private func recomputeMatches() {
        matchCount = TafsirMarkdownView.matchCount(markdown: selectedSource?.contents ?? "", query: searchText)
        currentMatchIndex = 0
    }

    private func goToMatch(_ delta: Int) {
        guard matchCount > 0 else { return }
        currentMatchIndex = (currentMatchIndex + delta + matchCount) % matchCount
    }

    var body: some View {
        SheetNavigationContainer {
            Group {
                if sources.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            // Even with no bundled info, the sheet still offers playback.
                            #if os(iOS)
                            SurahInfoPlaybackCard(surahNumber: surahNumber, surahName: surahName,
                                                  onStartedPlaying: dismissAfterStartingPlayback)
                            #endif

                            infoPlaceholder
                        }
                        .padding()
                    }
                } else {
                    ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            // Listen from here: the page-mode header opens this sheet, so "play this
                            // surah" (once or on repeat) leads the sheet. Deliberately NOT gated on the
                            // displayed riwayah (isHafsDisplay): playback follows the selected reciter,
                            // which works whatever Arabic text is on screen - hiding the button under
                            // other qiraat display was wrong.
                            #if os(iOS)
                            SurahInfoPlaybackCard(surahNumber: surahNumber, surahName: surahName,
                                                  onStartedPlaying: dismissAfterStartingPlayback)
                            #endif

                            surahHeaderCard
                            // Its themes as pictures, under its facts (Abu, 2026-12-23: "Surah info and
                            // theme charts and graphics like showing how the themes change").
                            surahThemesCard
                                .id(Self.themesAnchor)
                            // Under the surah, not over it (Abu, 2026-11-30: "About this Surah ... should
                            // either be removed or placed underneath Surah row").
                            noticeCard
                            surahTafsirDoor

                            if let source = selectedSource {
                                let arabic = Self.isArabic(source.contents)
                                VStack(alignment: arabic ? .trailing : .leading, spacing: 12) {
                                    EitherScriptTitle(source.displayName(short: false, among: sources), .headline)
                                        .frame(maxWidth: .infinity, alignment: arabic ? .trailing : .leading)

                                    // Summarize JUST this source - the same per-text button the tafsir
                                    // sheet has; the toolbar's sparkles button does every source.
                                    #if canImport(FoundationModels)
                                    if OnDeviceAsk.isAvailable, !arabic || OnDeviceAsk.supportsArabic {
                                        HStack(spacing: 8) {
                                            SummarizeChip(title: arabic ? String(localized: "Summarize in English") : String(localized: "Summarize This Source")) {
                                                singleSummary = SingleSourceSummary(name: source.name, contents: modelContents(of: source), language: .english)
                                            }
                                            if arabic {
                                                SummarizeChip(title: "لَخِّص بِالعَرَبِيَّة".shownTashkeel) {
                                                    singleSummary = SingleSourceSummary(name: source.name, contents: modelContents(of: source), language: .arabic)
                                                }
                                            }
                                        }
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: arabic ? .trailing : .leading)
                                    }
                                    #endif

                                    TafsirMarkdownView(
                                        markdown: source.contents,
                                        searchText: searchText,
                                        accent: settings.accentColor.color,
                                        textAlignment: arabic ? .trailing : .leading,
                                        currentMatchIndex: currentMatchIndex
                                    )
                                    .frame(maxWidth: .infinity, alignment: arabic ? .trailing : .leading)
                                }
                                .frame(maxWidth: .infinity, alignment: arabic ? .trailing : .leading)
                                // Pinned left to right like the tafsir prose above, so in the Arabic
                                // interface an English source keeps the left edge and `.trailing` still
                                // means the right edge for an Arabic one.
                                .leftToRightContent()
                                .id(source.name)
                                .textSelection(.enabled)
                            }
                        }
                        .padding()
                    }
                    // The source chips are pinned under the bar, like the tafsir sheet's edition
                    // pickers: Maududi, Ibn Ashur and the outlines are long reads, and switching
                    // between them should never mean scrolling back to the top (Abu, 2026-09-28).
                    // The language segment sits over them, the tafsir sheet's two levels (language,
                    // then source); the chips list the chosen language's sources only.
                    .safeAreaInset(edge: .top, spacing: 0) {
                        if hasBothLanguages || sideSources.count > 1 {
                            VStack(spacing: 8) {
                                if hasBothLanguages {
                                    Picker("Language", selection: languageBinding) {
                                        Text("English").tag(false)
                                        ArabicSegmentLabel("العَرَبِيَّة").tag(true)
                                    }
                                    .pickerStyle(.segmented)
                                }

                                if sideSources.count > 1 {
                                    ChoiceChipRow(
                                        choices: sideSources.map {
                                            ChoiceChipRow<String>.Choice(id: $0.name, title: $0.displayName(short: true, among: sideSources))
                                        },
                                        selection: selectedSourceBinding
                                    )
                                        .onChange(of: selectedSourceName) { _ in settings.hapticFeedback() }
                                        // A new side is a new row of chips: rebuilt, so it scrolls to its
                                        // own selection instead of keeping the last side's offset.
                                        .id(arabicSide)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(.ultraThinMaterial)
                            .overlay(Divider(), alignment: .bottom)
                        }
                    }
                    .onChange(of: searchText) { _ in recomputeMatches() }
                    .onChange(of: selectedSourceName) { _ in recomputeMatches() }
                    .onChange(of: arabicSide) { _ in recomputeMatches() }
                    .onAppear { seedLanguageSide() }
                    #if DEBUG
                    // "-openSurahTafsir" pushes the whole-surah tafsir a beat after the sheet appears
                    // (the door cannot be tapped headlessly).
                    .navigationDestination(isPresented: $debugOpenSurahTafsir) {
                        if let surah = quranData.surah(surahNumber) { SurahTafsirView(surah: surah) }
                    }
                    .onAppear {
                        guard ProcessInfo.processInfo.arguments.contains("-openSurahTafsir") else { return }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { debugOpenSurahTafsir = true }
                    }
                    // "-surahInfoThemes" brings the themes card to the top a beat after the sheet appears
                    // (a sheet cannot be scrolled headlessly); with "-sheetLarge" the whole card shows.
                    .onAppear {
                        guard ProcessInfo.processInfo.arguments.contains("-surahInfoThemes") else { return }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { proxy.scrollTo(Self.themesAnchor, anchor: .top) }
                    }
                    #endif
                    }
                }
            }
            .navigationTitle("Surah \(surahNumber): \(displaySurahName)")
            .navigationBarTitleDisplayMode(.inline)
            // The app's own bottom search bar, not `.searchable` - see the tafsir sheet above.
            .adaptiveSafeArea(edge: .bottom, spacing: 0) {
                // The find bar rides in the search bar's own inset, right above the field, so a sheet's
                // Now Playing bar (drawn at the top of this inset, see `SheetBottomBarPlayer`) sits over
                // both instead of between them.
                VStack(spacing: 2) {
                    if hasActiveSearch {
                        TafsirFindBar(
                            current: currentMatchIndex,
                            total: matchCount,
                            onPrevious: { goToMatch(-1) },
                            onNext: { goToMatch(1) }
                        )
                    }
                    SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut), placeholder: String(localized: "Search info"))
                        .padding(.horizontal, 24)
                        .padding(.bottom, BottomBarCushion.standard)
                }
                .background(Color.white.opacity(0.00001))
            }
            .dismissKeyboardOnScroll()
            .accentWashedBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                    }
                }

                // Favorite the surah from its own info (Abu, 2026-11-30: "Why is there no option to
                // favorite Surah in Surah info sheet"): the reader's strip star, the same toggle and the
                // same confirmation before a removal.
                ToolbarItem(placement: .primaryAction) {
                    let isFavorite = settings.isSurahFavorite(surah: surahNumber)
                    Button {
                        settings.hapticFeedback()
                        settings.toggleSurahFavoriteOrConfirm(surah: surahNumber)
                    } label: {
                        Image(systemName: isFavorite ? "star.fill" : "star")
                    }
                    .tint(settings.accentColor.color)
                    .accessibilityLabel(isFavorite ? "Unfavorite Surah" : "Favorite Surah")
                }
            }
            // On-device AI: summarize the surah's FULL background - every bundled source (Maududi,
            // Ibn Ashur, ...), not just the one on screen - then chat about it, grounded only on
            // those texts. Hidden entirely when Apple Intelligence is unavailable.
            #if canImport(FoundationModels)
            .toolbar {
                // The availability check lives INSIDE the item (ViewBuilder, iOS 15-safe):
                // conditional toolbar items need the iOS 16 ToolbarContentBuilder.
                ToolbarItem(placement: .primaryAction) {
                    if OnDeviceAsk.isAvailable,
                       sources.contains(where: { !$0.contents.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                        SummarizeToolbarButton { showSummarize = true }
                    }
                }
            }
            .sheet(isPresented: $showSummarize) {
                // Arabic sources stay out while the model has no Arabic (the prompt is rejected
                // otherwise; see `OnDeviceAsk.supportsArabic`). The model reads `modelSources`:
                // the outlines' headings in English, not as the sheet draws them.
                let readable = modelSources.filter { OnDeviceAsk.supportsArabic || !Self.isArabic($0.contents) }
                let combined = OnDeviceAsk.combinedSource(readable.map {
                    OnDeviceAsk.SummarizeSection(label: "\($0.name) - About this Surah", text: $0.contents)
                })
                SummarizeSheet(
                    title: "About Surah \(surahNumber): \(surahName)",
                    displayTitle: String(localized: "About Surah \(surahNumber): \(displaySurahName)"),
                    sourceText: combined.text,
                    multiSource: true,
                    sourceTruncated: combined.truncated,
                    excludedNote: readable.count < sources.count
                        ? String(localized: "The Arabic sources are left out: Apple Intelligence can\u{2019}t read Arabic on this device yet.")
                        : nil
                )
            }
            .sheet(item: $singleSummary) { request in
                SummarizeSheet(
                    title: "\(request.name) - About Surah \(surahNumber): \(surahName)",
                    displayTitle: String(localized: "\(request.name.localizedDisplay): About Surah \(surahNumber): \(displaySurahName)"),
                    sourceText: request.contents,
                    language: request.language
                )
            }
            #endif
        }
        .modifier(SheetPresentationModifier())
    }

    private var noticeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("About this Surah", systemImage: "book.closed")
                .font(.subheadline.weight(.semibold))

            Text("Background on this surah: its name, period of revelation, and themes. Switch between sources with the picker.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.secondary.opacity(0.1))
        )
    }

    /// The door to the whole surah's tafsir, every ayah in order (`SurahTafsirView`), pushed inside
    /// this sheet like the tafsir sheet's comparison doors (Abu, 2026-11-30: "a button to open tafsir of
    /// full surah").
    @ViewBuilder
    private var surahTafsirDoor: some View {
        if let surah = quranData.surah(surahNumber) {
            NavigationLink(destination: LazyDestination { SurahTafsirView(surah: surah) }) {
                Label("Tafsir of the Whole Surah", systemImage: "text.book.closed")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(settings.accentColor.accent1)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .background(
                        Capsule(style: .continuous)
                            .fill(settings.accentColor.accent1.opacity(0.12))
                    )
                    .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(.plain)
            .simultaneousGesture(TapGesture().onEnded { settings.hapticFeedback() })
        }
    }

    /// The themes card's place in the scroll view.
    private static let themesAnchor = "surahInfoThemes"

    /// The surah's themes as two pictures (`SurahThemesCard`): its passages from the first ayah to the last,
    /// and where its most-named topics fall. A passage closes the sheet and opens its first ayah in the
    /// reader; a topic's page is pushed inside the sheet, like the topic chips of an ayah's sheet.
    @ViewBuilder
    private var surahThemesCard: some View {
        if SurahSectionsStore.isBundled || ThematicTopicsStore.isBundled, let surah = quranData.surah(surahNumber) {
            SurahThemesCard(surah: surah.id, ayahCount: surah.numberOfAyahs, accent: settings.accentColor.color,
                            openAyah: { ayah in
                                dismiss()
                                AppNavigation.shared.openHafsAyah(surahNumber, ayah)
                            },
                            openTopic: { themeTopic = $0 })
                .pushDestination(item: $themeTopic) { ThemeTopicDetailView(topic: $0, onOpenAyah: nil) }
        }
    }

    /// Every ayah's length in words as a column, in order (Abu, 2026-12-07: "theres gotta be even more
    /// places"), the longest in full ink and named. The words as read (`Ayah.spokenWordCount`: the Hafs
    /// text split at its spaces, without the ۞ the pack's own count took for a word). Not for a surah
    /// of under five ayahs, where the sentence alone says it.
    ///
    /// Each column runs from zero (2026-12-14): `BarMark(xStart:xEnd:y:)` drew only a dash at the
    /// ayah's height, so the chart read as floating blocks. A `RectangleMark` names all four edges.
    /// "1 word", "12 words".
    private func ayahWordsText(_ count: Int) -> String {
        count == 1 ? String(localized: "1 word") : String(localized: "\(count) words")
    }

    @ViewBuilder
    private func ayahLengths(_ surah: Surah) -> some View {
        // Hafs's own ayahs: the list also holds the places another riwayah numbers an ayah Hafs does
        // not (al-Baqarah's 287th), which carry no Hafs text and no words.
        let ayahs = surah.ayahs.filter { $0.existsInQiraah(nil) }
        let words = Dictionary(uniqueKeysWithValues: ayahs.map { ($0.id, $0.spokenWordCount) })
        if ayahs.count >= 5,
           let longest = ayahs.max(by: { (words[$0.id] ?? 0) < (words[$1.id] ?? 0) }),
           let shortest = ayahs.min(by: { (words[$0.id] ?? 0) < (words[$1.id] ?? 0) }) {
            let accent = settings.accentColor.color
            VStack(alignment: .leading, spacing: 6) {
                Label("Ayah Lengths", systemImage: "chart.bar.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accent)

                Chart(ayahs, id: \.id) { ayah in
                    let count: Int = words[ayah.id] ?? 0
                    let from: Double = Double(ayah.id) - 0.42
                    let to: Double = Double(ayah.id) + 0.42
                    let ink: Color = ayah.id == longest.id ? accent : accent.opacity(0.5)
                    let spoken: String = ayahWordsText(count)
                    let name: String = String(localized: "Ayah \(ayah.id)")
                    let zero: Double = 0
                    let height: Double = Double(count)
                    RectangleMark(xStart: .value("From", from), xEnd: .value("To", to),
                                  yStart: .value("Words", zero), yEnd: .value("Words", height))
                        .foregroundStyle(ink)
                        .accessibilityLabel(name)
                        .accessibilityValue(spoken)
                }
                .chartXScale(domain: 0.5...(Double(ayahs.count) + 0.5))
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { value in
                        AxisValueLabel(anchor: .top) {
                            if let number = value.as(Double.self), number >= 1 { Text(Int(number).formatted()) }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        AxisValueLabel(anchor: .trailing) {
                            if let number = value.as(Int.self) { Text(number.formatted()) }
                        }
                    }
                }
                .dataChartScrub { proxy, location in
                    guard let near = proxy.dataNearest(ayahs, toX: location.x, at: { Double($0.id) }) else { return nil }
                    let ayah = near.item
                    return DataScrubPoint(id: ayah.id, x: near.x,
                                          callout: DataCallout(String(localized: "Ayah \(ayah.id)"),
                                                               value: ayahWordsText(words[ayah.id] ?? 0)))
                }
                .frame(height: 96)

                Text(String(localized: "Words in each ayah, in order. The longest is ayah \(longest.id), with \(words[longest.id] ?? 0) words; the shortest is ayah \(shortest.id), with \(words[shortest.id] ?? 0).").localizedDigits)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6)
        }
    }

    @ViewBuilder
    private var surahHeaderCard: some View {
        if let surah = quranData.surah(surahNumber) {
            VStack(alignment: .leading, spacing: 10) {
                // Always show the full surah row details.
                SurahRow(surah: surah, hideInfo: false).equatable()

                Divider()

                VStack(alignment: .leading, spacing: 4) {
                    Label("Revelation Info", systemImage: "book.closed")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(settings.accentColor.color)

                    Text("Revelation order: #\(surah.revelationOrder.map { String($0).localizedDigits } ?? String(localized: "Unknown"))")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let exceptions = surah.revelationExceptions?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !exceptions.isEmpty {
                        Text("Exceptions: \(exceptions)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    // Where it stands, as two strips (Abu, 2026-12-14: "diagrams galore for Quran"):
                    // its pages among the 30 juz, and its place in the order of revelation.
                    SurahPlaceStrips(surah: surah, quran: quranData.quran, accent: settings.accentColor.color)
                }

                // Precomputed at build time (Scripts/generate_surah_stats.py) and bundled as
                // surah-stats.json - decoded once into SurahStatsStore, never counted at runtime.
                if let stats = SurahStatsStore.stats(for: surahNumber) {
                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        Label("Surah Facts", systemImage: "number")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(settings.accentColor.color)

                        Text("Ayahs: \(stats.ayahs.formatted())")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text("Words: \(stats.words.formatted())")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text("Letters: \(stats.letters.formatted())")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text(stats.juzLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text("Revelation: \(stats.revelationLabel)")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        // The mushaf's heading, where the essays above it on this page hold the other view.
                        if [13, 55, 76, 99].contains(surahNumber) {
                            Text("The mushaf heads it Madinan; many scholars hold that it is Makkan.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    ayahLengths(surah)
                }

                Divider()

                VStack(alignment: .leading, spacing: 4) {
                    Label("Your Stats", systemImage: "chart.bar")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(settings.accentColor.color)

                    Text(settings.surahOpenCount(surahNumber) == 1 ? String(localized: "Opened: \(settings.surahOpenCount(surahNumber)) time") : String(localized: "Opened: \(settings.surahOpenCount(surahNumber)) times"))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text(settings.surahPlayCount(surahNumber) == 1 ? String(localized: "Played: \(settings.surahPlayCount(surahNumber)) time") : String(localized: "Played: \(settings.surahPlayCount(surahNumber)) times"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentSurface(rectangle: true, useColor: 0.08)
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(settings.accentColor.color.opacity(0.18), lineWidth: 1)
            )
            .textSelection(.enabled)
        }
    }

    private var infoPlaceholder: some View {
        EmptyStateView("No background information is available for this surah.", symbol: "text.book.closed",
                       title: "No Info Found", size: .page)
    }
}

/// A whole surah's tafsir, every ayah in order, opened from About this Surah (Abu, 2026-11-30: "a
/// button to open tafsir of full surah where it just gets the tafsir of EVERY ayah in the Surah ...
/// different tafsirs have different groupings but I want ALL the ayahs and each time a new ayah is
/// placed just put the new one below it").
///
/// It follows the edition's own groups (`TafsirStore.surahGroups`): the ayahs a passage explains,
/// one under the next, then that passage, read once. Ibn Kathir explains 2:1-2 together, so 2:1 and
/// 2:2 stand together above it; as-Sa'di may take them one at a time, and then each ayah has its own.
/// An ayah the edition says nothing about still appears, with a line saying so: none is skipped. The
/// edition pickers are the ayah tafsir sheet's, and share its remembered edition.
struct SurahTafsirView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let surah: Surah

    @AppStorage("quran.tafsir.author") private var selectedAuthorRawValue = TafsirAuthor.ibnKathir.rawValue

    private var selectedAuthor: TafsirAuthor {
        TafsirAuthor(rawValue: selectedAuthorRawValue) ?? .ibnKathir
    }

    private var selectedAuthorBinding: Binding<TafsirAuthor> {
        Binding(
            get: { selectedAuthor },
            set: { selectedAuthorRawValue = $0.rawValue }
        )
    }

    /// The groups for the edition on screen: the pack's resident index only, so building them never
    /// waits on a passage and the page needs no spinner (each passage decodes as its group appears).
    private var groups: [TafsirSurahGroup] {
        TafsirStore.shared.surahGroups(author: selectedAuthor, surah: surah.id, ayahCount: surah.numberOfAyahs)
    }

    var body: some View {
        let groups = groups
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    ForEach(groups) { group in
                        SurahTafsirGroupView(surah: surah, group: group, author: selectedAuthor)
                            .id(group.id)
                    }
                }
                .padding()
                // A new edition is a new set of groups: rebuilt from the top rather than diffed.
                .id(selectedAuthor)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                TafsirEditionPickers(selection: selectedAuthorBinding)
            }
            .toolbar {
                // Al-Baqarah runs to 286 ayahs: a jump to any group, by the ayahs it holds.
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        ForEach(groups) { group in
                            Button {
                                settings.hapticFeedback()
                                withAnimation(.easeInOut) { proxy.scrollTo(group.id, anchor: .top) }
                            } label: {
                                Text(Self.rangeLabel(group).localizedDigits)
                            }
                        }
                    } label: {
                        Image(systemName: "list.number")
                    }
                    .tint(settings.accentColor.color)
                    .accessibilityLabel("Go to Ayah")
                }
            }
        }
        .navigationTitle("Tafsir of the Whole Surah")
        .navigationBarTitleDisplayMode(.inline)
        .accentWashedBackground()
    }

    /// "Ayah 7" or "Ayahs 1-5", the outline's own words.
    static func rangeLabel(_ group: TafsirSurahGroup) -> String {
        group.start == group.end ? String(localized: "Ayah \(group.start)")
                                 : String(localized: "Ayahs \(group.start)-\(group.end)")
    }
}

/// One group of the whole-surah tafsir: its ayahs one under the next (the tafsir sheet's card, at its
/// fixed 80%, which names the reference), then the passage. A view of its own so the passage is read only
/// once the group is on screen.
private struct SurahTafsirGroupView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let surah: Surah
    let group: TafsirSurahGroup
    let author: TafsirAuthor

    private var ayahs: [Ayah] {
        surah.ayahs.filter {
            // Hafs ayahs: a tafsir explains Hafs's numbering, and the card draws Hafs. Under Warsh the passage
            // on Hafs 2:255 stood under Warsh's 2:255, another verse (2026-12-26).
            group.range.contains($0.id) && $0.existsInQiraah(nil, surahID: surah.id)
        }
    }

    private var content: String? {
        guard group.hasTafsir,
              let text = TafsirStore.shared.entry(author: author, surah: surah.id, ayah: group.start)?.content,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }

    var body: some View {
        let arabic = author.isArabic
        VStack(alignment: .leading, spacing: 12) {
            // The card names the reference itself ("Al-Baqarah 2:1-5"), so no heading over it.
            AyahPreviewCard(surah: surah, ayahs: ayahs, fixedScale: 0.8, drawsHafs: true)

            if let content {
                TafsirMarkdownView(
                    markdown: content,
                    searchText: "",
                    accent: settings.accentColor.color,
                    textAlignment: arabic ? .trailing : .leading
                )
                .frame(maxWidth: .infinity, alignment: arabic ? .trailing : .leading)
                // Pinned left to right, as on the tafsir sheet, so `.trailing` is the right edge for
                // an Arabic edition whatever the interface's direction.
                .environment(\.layoutDirection, .leftToRight)
                .textSelection(.enabled)
            } else {
                Text(group.start == group.end
                     ? "This edition has no tafsir for this ayah."
                     : "This edition has no tafsir for these ayahs.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#if os(iOS)
/// The surah info sheet's playback: who will recite, and the play button with the readers' own menu
/// (`SurahPlaybackMenuItems`). It was a card of its own (a wide Play Surah, a Repeat menu of "Play 2×"
/// rows, a RECITER box with "Change"), and none of it matched the play button the reader puts beside
/// it (Abu, 2026-11-30: "Needs to be consistency in play Surah button as well as choose reciter like
/// genuinely"). Now it is the page footer's arrangement: a pill on the left, the square play button
/// on the right, the same menu behind it, and Stop while anything plays. A separate struct so the
/// player's per-ayah ticks only re-render this row, not the whole markdown sheet.
private struct SurahInfoPlaybackCard: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Playback state from the coalesced snapshot, actions on the player (Phase 10.4).
    @ObservedObject private var nowPlaying = QuranPlayer.shared.nowPlaying
    private var quranPlayer: QuranPlayer { .shared }

    let surahNumber: Int
    let surahName: String
    /// Called right after playback STARTS (from any row of the menu, or a custom range) - never on stop.
    /// The sheet uses it to close itself, so starting a surah leaves you looking at the surah instead of
    /// at the info you just read.
    var onStartedPlaying: () -> Void = {}

    @State private var showReciterPicker = false
    @State private var showCustomRange = false
    /// A range started from the custom range sheet: this sheet closes once that one has gone.
    @State private var closeAfterRange = false

    /// The row's height: the pill and the square play button share it, as the footer's do.
    private static let rowHeight = ChooseReciterRowLabel.height

    var body: some View {
        HStack(spacing: 8) {
            reciterRow
            playControl
        }
        .reciterPickerSheet(isPresented: $showReciterPicker)
        .sheet(isPresented: $showCustomRange, onDismiss: {
            guard closeAfterRange else { return }
            closeAfterRange = false
            onStartedPlaying()
        }) {
            if let surah = QuranData.shared.surah(surahNumber) {
                PlayCustomRangeSheet(
                    surah: surah,
                    initialStartAyah: 1,
                    initialEndAyah: PlayCustomRangeSheet.defaultEndAyah(
                        startAyah: 1,
                        surah: surah,
                        displayQiraah: settings.displayQiraahForArabic
                    ),
                    onPlay: { selection in
                        quranPlayer.playCustomRange(selection)
                        closeAfterRange = true
                    },
                    onCancel: { showCustomRange = false }
                )
                .environmentObject(settings)
            }
        }
    }

    /// Who will recite, in the play menus' own words: "Choose Reciter" over the reciter's name, with the
    /// headphones (`ChooseReciterMenuLabel`). Opens the reciter list as a sheet over this one.
    private var reciterRow: some View {
        Button {
            settings.hapticFeedback()
            showReciterPicker = true
        } label: {
            ChooseReciterRowLabel()
        }
        .buttonStyle(.plain)
        .conditionalGlassEffect(rectangle: true)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Reciter: \(settings.currentReciterDisplayName)")
        .accessibilityHint("Opens the reciter list")
    }

    /// The readers' play button: the shared menu while nothing plays, Stop while anything plays.
    ///
    /// Without the menu's Choose Reciter row: the reciter button is right beside it (Abu, 2026-11-30:
    /// "we don't need another choose reciter cause the button is there"). For the same reason the hold
    /// is Play Custom Range in Hafs and nothing otherwise, where the readers' hold opens the reciter list.
    @ViewBuilder
    private var playControl: some View {
        let idle = !nowPlaying.isLoading && !nowPlaying.isPlaying && !nowPlaying.isPaused
        if idle, let surah = QuranData.shared.surah(surahNumber) {
            ShortcutMenu(
                hold: settings.isHafsDisplay
                    ? MenuShortcut(String(localized: "Play Custom Range")) {
                        settings.hapticFeedback()
                        showCustomRange = true
                    }
                    : nil
            ) {
                SurahPlaybackMenuItems(
                    surah: surah,
                    onChooseReciter: nil,
                    onPlayCustomRange: { showCustomRange = true },
                    onStarted: onStartedPlaying
                )
            } label: {
                playLabel
            }
            .fixedMenuOrder()
        } else {
            Button {
                settings.hapticFeedback()
                quranPlayer.stop()
            } label: {
                playLabel
            }
        }
    }

    /// The footer's play square: play, stop or the loading gear, at the footer's 22 pt.
    private var playLabel: some View {
        Group {
            if nowPlaying.isLoading {
                RotatingGearView()
                    .transition(.opacity)
            } else {
                Image(systemName: nowPlaying.isPlaying || nowPlaying.isPaused ? "stop.fill" : "play.fill")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .foregroundColor(settings.accentColor.accent2)
                    .transition(.opacity)
            }
        }
        .frame(width: 22, height: 22)
        .frame(width: Self.rowHeight, height: Self.rowHeight)
        .contentShape(Rectangle())
        .conditionalGlassEffect(rectangle: true)
        .animation(.easeInOut, value: nowPlaying.isPlaying)
        .animation(.easeInOut, value: nowPlaying.isLoading)
        .accessibilityLabel(nowPlaying.isPlaying || nowPlaying.isPaused ? "Stop" : "Play")
    }
}
#endif

struct TafsirMarkdownView: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let markdown: String
    let searchText: String
    let accent: Color
    /// Text/line alignment for the rendered blocks. Pass `.trailing` for Arabic so it reads right-to-left.
    var textAlignment: TextAlignment = .leading
    /// Index of the find-in-page "current" match in document order. It gets a background box, and the
    /// text view scrolls it into view - the sheet no longer drives that through a `ScrollViewProxy`,
    /// because with one text container there are no per-block view ids left to scroll to.
    var currentMatchIndex: Int? = nil

    /// The note a tap on its number opened.
    @State private var openNote: OpenNote?
    private struct OpenNote: Identifiable {
        let id: Int
    }

    @Environment(\.sizeCategory) private var sizeCategory

    private var frameAlignment: Alignment {
        switch textAlignment {
        case .leading:  return .leading
        case .center:   return .center
        case .trailing: return .trailing
        }
    }

    private var stackAlignment: HorizontalAlignment {
        switch textAlignment {
        case .leading:  return .leading
        case .center:   return .center
        case .trailing: return .trailing
        }
    }

    /// The text views draw their own paragraphs, so the SwiftUI `.multilineTextAlignment` below no
    /// longer reaches the text - the same choice has to be handed to the paragraph style. `.natural`
    /// rather than `.left` for leading, so Arabic tafsir laid out leading still reads correctly.
    private var nsTextAlignment: NSTextAlignment {
        switch textAlignment {
        case .leading:  return .natural
        case .center:   return .center
        case .trailing: return .right
        }
    }

    static func normalizedMarkdown(_ markdown: String) -> String {
        markdown
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(
                of: #"(?m)^\\-\s+"#,
                with: "- ",
                options: .regularExpression
            )
    }

    /// Parsed blocks per tafsir text. `blocks` is read from `body` (and from search recomputes), which
    /// SwiftUI re-evaluates on every keystroke of the find bar - without this cache each evaluation re-ran a
    /// whole-document regex plus a split/trim/parse of every block, which is exactly the tafsir-sheet lag.
    private static let blocksCache: NSCache<NSString, TafsirBlocksBox> = {
        let cache = NSCache<NSString, TafsirBlocksBox>()
        cache.countLimit = 12
        return cache
    }()

    private static func parsed(_ markdown: String) -> TafsirBlocksBox {
        let key = markdown as NSString
        if let hit = blocksCache.object(forKey: key) { return hit }
        let passage = TafsirNotes.split(normalizedMarkdown(markdown))
        var blocks: [TafsirMarkdownBlock] = []
        for block in passage.text.components(separatedBy: "\n\n") {
            let raw = block.trimmingCharacters(in: .whitespacesAndNewlines)
            // A full stop left on a line of its own, and a divider with nothing before it to part.
            guard !raw.isEmpty, raw != "." else { continue }
            let next = TafsirMarkdownBlock(raw: raw)
            if next.kind == .divider, blocks.last.map({ $0.kind == .divider }) ?? true { continue }
            blocks.append(next)
        }
        if blocks.last?.kind == .divider { blocks.removeLast() }
        let box = TafsirBlocksBox(blocks, notes: passage.notes)
        blocksCache.setObject(box, forKey: key)
        return box
    }

    static func notes(in markdown: String) -> [String] { parsed(markdown).notes }

    /// The whole entry as ONE attributed string, plus the ordered ranges of the search matches in it.
    ///
    /// Joining the blocks is the entire point of this type now. Selection on iOS can only ever span a
    /// single text container - a drag that starts in one text view has no notion of the next one - so
    /// rendering a paragraph per view capped every selection at one paragraph. Apple News reads as one
    /// continuous document because it IS one: headings are runs with a heavier font and paragraph breaks
    /// are `paragraphSpacing`, not gaps between views. Same here, so a drag now runs from a heading
    /// through the paragraphs beneath it.
    ///
    /// Matches are found on the RENDERED text, not on the raw markdown. That also fixes a quiet bug in
    /// the old per-block highlighter: it searched `displayText` (with the `**` markers still in) and then
    /// applied those offsets to the PARSED string, which has the markers stripped - so in any block
    /// containing bold, every highlight after it landed a couple of characters to the left.
    static func document(
        markdown: String,
        searchText: String,
        accent: Color,
        alignment: NSTextAlignment,
        currentMatchIndex: Int?
    ) -> (text: NSAttributedString, currentRange: NSRange?) {
        painted(baseDocument(markdown: markdown, alignment: alignment), ranges: finds(markdown: markdown, query: searchText).text,
                current: currentMatchIndex, isSearching: isSearching(searchText), accent: accent)
    }

    /// The notes under the passage, the same way: `current` counts on from the passage's own matches.
    static func notesDocument(
        markdown: String,
        searchText: String,
        accent: Color,
        alignment: NSTextAlignment,
        currentMatchIndex: Int?
    ) -> (text: NSAttributedString, currentRange: NSRange?) {
        let found = finds(markdown: markdown, query: searchText)
        return painted(baseNotes(markdown: markdown, alignment: alignment), ranges: found.notes,
                       current: currentMatchIndex.map { $0 - found.text.count }, isSearching: isSearching(searchText), accent: accent)
    }

    private static func isSearching(_ query: String) -> Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func painted(_ base: NSAttributedString, ranges: [NSRange], current: Int?, isSearching: Bool,
                                accent: Color) -> (text: NSAttributedString, currentRange: NSRange?) {
        let accentColor = UIColor(accent)
        let page = NSMutableAttributedString(attributedString: base)
        let whole = NSRange(location: 0, length: page.length)
        // The references are links in the accent: the text view draws a link in its run's own colour. A note's link lies
        // under its word too, for a finger to find, and only the number is coloured.
        page.enumerateAttribute(.link, in: whole) { value, range, _ in
            if let url = value as? URL, url.scheme != FootnoteStyle.linkScheme {
                page.addAttribute(.foregroundColor, value: accentColor, range: range)
            }
        }
        page.enumerateAttribute(.noteNumber, in: whole) { value, range, _ in
            if value != nil { page.addAttribute(.foregroundColor, value: accentColor, range: range) }
        }
        // The ayahs too, as a printed tafsir sets them in colour, until a search needs the colour for what it found.
        if !isSearching {
            page.enumerateAttribute(.quotedAyah, in: whole) { value, range, _ in
                if value != nil { page.addAttribute(.foregroundColor, value: accentColor, range: range) }
            }
        }
        for range in ranges { page.addAttribute(.foregroundColor, value: accentColor, range: range) }
        // The find bar's "current" hit also gets a soft box, so the up/down arrows are followable.
        guard let current, ranges.indices.contains(current) else { return (page, nil) }
        page.addAttribute(.backgroundColor, value: accentColor.withAlphaComponent(0.25), range: ranges[current])
        return (page, ranges[current])
    }

    /// Whether the entry refers to any ayah (a link run in the document).
    static func hasLinks(_ text: NSAttributedString) -> Bool {
        var found = false
        text.enumerateAttribute(.link, in: NSRange(location: 0, length: text.length)) { value, _, stop in
            if value != nil { found = true; stop.pointee = true }
        }
        return found
    }

    /// How many matches the find bar should report. Counted on the same rendered text `document` uses, so
    /// the count and the highlights can never disagree.
    static func matchCount(markdown: String, query: String) -> Int {
        let found = finds(markdown: markdown, query: query)
        return found.text.count + found.notes.count
    }

    /// The last search and its answer (2026-12-26): the find bar counts the matches and the page colours them,
    /// both for the same words, and each tap on an arrow asked for them again. The text is the entry as it is
    /// written, so the key is the entry and how its Arabic is written (`baseDocument`'s own key).
    private static let findLock = NSLock()
    nonisolated(unsafe) private static var lastFind: (markdown: String, writing: Int, query: String, ranges: Finds)?
    typealias Finds = (text: [NSRange], notes: [NSRange])

    private static func finds(markdown: String, query: String) -> Finds {
        guard isSearching(query) else { return ([], []) }
        let writing = IslamTashkeel.hidden ? -1 : Settings.shared.arabicWriting.rawValue
        findLock.lock()
        if let lastFind, lastFind.writing == writing, lastFind.query == query, lastFind.markdown == markdown {
            let ranges = lastFind.ranges
            findLock.unlock()
            return ranges
        }
        findLock.unlock()
        let ranges: Finds = (matchRanges(in: baseDocument(markdown: markdown, alignment: .natural).string, query: query),
                             notes(in: markdown).isEmpty ? []
                                 : matchRanges(in: baseNotes(markdown: markdown, alignment: .natural).string, query: query))
        findLock.lock()
        lastFind = (markdown, writing, query, ranges)
        findLock.unlock()
        return ranges
    }

    private static func matchRanges(in text: String, query: String) -> [NSRange] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        if trimmed.containsArabicLetters { return ArabicFind.ranges(of: trimmed, in: text) }

        var ranges: [NSRange] = []
        let nsText = text as NSString
        var searchStart = 0
        while searchStart < nsText.length {
            let found = nsText.range(
                of: trimmed,
                options: [.caseInsensitive, .diacriticInsensitive],
                range: NSRange(location: searchStart, length: nsText.length - searchStart)
            )
            guard found.location != NSNotFound else { break }
            ranges.append(found)
            searchStart = found.location + max(1, found.length)
        }
        return ranges
    }

    /// The unhighlighted document. Cached because find-in-page rebuilds this on every keystroke, and the
    /// markdown parse plus the run walk over ~76 blocks is the expensive half - only the cheap highlight
    /// pass above should run per character typed.
    private static let documentCache: NSCache<NSString, TafsirDocumentBox> = {
        let cache = NSCache<NSString, TafsirDocumentBox>()
        cache.countLimit = 8
        return cache
    }()

    private static func baseDocument(markdown: String, alignment: NSTextAlignment) -> NSAttributedString {
        let bodyFont = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .body).pointSize)
        let headingFont = UIFont.roundedSystemFont(
            ofSize: UIFont.preferredFont(forTextStyle: .title3).pointSize,
            weight: .bold
        )
        // Keyed on the resolved type size too: the fonts are baked into the document here, so a Dynamic
        // Type change has to miss the cache rather than be served one set at the old size. And on the
        // reader's Arabic face, which its Arabic is set in, and on how that Arabic is written.
        let arabicFace = Settings.shared.nonQuranArabicFontName
        let writing = IslamTashkeel.hidden ? -1 : Settings.shared.arabicWriting.rawValue
        let key = "\(alignment.rawValue)|\(bodyFont.pointSize)|\(arabicFace)|\(writing)|\(markdown)" as NSString
        if let hit = documentCache.object(forKey: key) { return hit.value }

        let document = NSMutableAttributedString()
        for block in parsed(markdown).value.map(\.written) {
            if block.kind == .divider {
                document.append(divider(font: bodyFont))
                continue
            }
            let isHeading = block.kind == .heading
            let font = isHeading ? headingFont : bodyFont
            // An Arabic edition's paragraph, or an English one that quotes Arabic.
            let isArabic = QuranicInline.isMostlyArabic(block.displayText)

            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = alignment
            if isArabic, alignment == .natural {
                // The Arabic an English edition sets on a line of its own: at the right edge, as an ayah is over its translation.
                paragraph.alignment = .right
                paragraph.baseWritingDirection = .rightToLeft
            }
            // The Arabic faces carry their own air between the lines.
            paragraph.lineSpacing = isArabic && arabicFace != Settings.systemArabicFontName ? 0 : isHeading ? 2 : 5
            // What used to be the VStack's 14pt spacing, now carried by the text itself.
            paragraph.paragraphSpacing = 14
            if isHeading, document.length > 0 { paragraph.paragraphSpacingBefore = 6 }

            let attributed: AttributedString = isHeading
                ? block.highlightedDisplayText(searchText: "", accent: .primary)
                : (block.attributedText(searchText: "", accent: .primary) ?? AttributedString(block.displayText))

            if document.length > 0 {
                document.append(NSAttributedString(string: "\n", attributes: [
                    .font: font,
                    .paragraphStyle: paragraph,
                ]))
            }
            let prose = NSMutableAttributedString(attributedString: .selectableProse(
                attributed,
                baseFont: font,
                baseColor: .label,
                paragraph: paragraph,
                arabicInline: !isArabic
            ))
            if isArabic {
                ArabicPassage.apply(to: prose, size: font.pointSize, face: arabicFace, isAyah: block.isAyah)
            } else {
                // Its short phrases have no-break spaces by now (`ArabicInline`), which would end a run.
                let page = prose.string.replacingOccurrences(of: "\u{00A0}", with: " ")
                for (index, run) in QuranicInline.arabicRuns(in: page).enumerated() where block.ayahRuns.contains(index) {
                    prose.addAttribute(.quotedAyah, value: true, range: run.range)
                }
            }
            document.append(prose)
        }
        raiseNumbers(in: document, size: bodyFont.pointSize)

        // The ayahs the prose refers to ("(41:39)") open in the reader (`ScriptureCitations`).
        for hit in ScriptureCitations.tafsirHits(in: document.string) {
            if let url = hit.link.schemeURL { document.addAttribute(.link, value: url, range: hit.range) }
        }

        documentCache.setObject(TafsirDocumentBox(document), forKey: key)
        return document
    }

    /// The line between two sections of the Arabic editions ("* *"): three quiet dots, with the text's own space round them.
    private static func divider(font: UIFont) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.paragraphSpacing = 14
        return NSAttributedString(string: "\n\u{2022}   \u{2022}   \u{2022}", attributes: [
            .font: font, .foregroundColor: UIColor.tertiaryLabel, .paragraphStyle: paragraph,
        ])
    }

    /// Sets the notes' numbers: a little larger than a raised number is by itself, and a link, which lies under the word before
    /// it too. The number alone is a third of the width a finger needs.
    private static func raiseNumbers(in document: NSMutableAttributedString, size: CGFloat) {
        let text = document.string as NSString
        let font = UIFont.roundedSystemFont(ofSize: size * 1.1, weight: .semibold)
        for (range, number) in TafsirNotes.numbers(in: document.string) {
            document.addAttributes([.font: font, .noteNumber: true], range: range)
            document.removeAttribute(.quotedAyah, range: range)
            var start = range.location
            while start > 0, let scalar = Unicode.Scalar(text.character(at: start - 1)), !CharacterSet.whitespacesAndNewlines.contains(scalar),
                  document.attribute(.noteNumber, at: start - 1, effectiveRange: nil) == nil { start -= 1 }
            guard let url = URL(string: "\(FootnoteStyle.linkScheme):\(number)") else { continue }
            document.addAttribute(.link, value: url, range: NSRange(location: start, length: NSMaxRange(range) - start))
        }
    }

    /// One note as the page writes it, its number before it.
    private static func note(_ text: String, number: Int?, size: CGFloat, color: UIColor, alignment: NSTextAlignment) -> NSAttributedString {
        let arabicFace = Settings.shared.nonQuranArabicFontName
        let font = UIFont.roundedSystemFont(ofSize: size)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineSpacing = arabicFace == Settings.systemArabicFontName ? 3 : 0
        paragraph.paragraphSpacing = 6
        let written = ArabicPassage.bracketed(text.components(separatedBy: "\n\n").filter { !TafsirNotes.isDivider($0) }
            .joined(separator: "\n").shownTashkeel.decomposingAlefMadda)
        let string = NSMutableAttributedString(string: written, attributes: [
            .font: font, .foregroundColor: color, .paragraphStyle: paragraph,
        ])
        ArabicPassage.apply(to: string, size: size, face: arabicFace)
        if let number {
            string.insert(NSAttributedString(string: FootnoteStyle.raised(number) + " ", attributes: [
                .font: UIFont.roundedSystemFont(ofSize: size * 1.1, weight: .semibold), .foregroundColor: color,
                .paragraphStyle: paragraph, .noteNumber: true,
            ]), at: 0)
        }
        return string
    }

    private static func baseNotes(markdown: String, alignment: NSTextAlignment) -> NSAttributedString {
        let size = notesSize
        let writing = IslamTashkeel.hidden ? -1 : Settings.shared.arabicWriting.rawValue
        let key = "notes|\(alignment.rawValue)|\(size)|\(Settings.shared.nonQuranArabicFontName)|\(writing)|\(markdown)" as NSString
        if let hit = documentCache.object(forKey: key) { return hit.value }
        let document = NSMutableAttributedString()
        for (index, text) in notes(in: markdown).enumerated() {
            if index > 0 { document.append(NSAttributedString(string: "\n", attributes: [.font: UIFont.roundedSystemFont(ofSize: size)])) }
            document.append(note(text, number: index + 1, size: size, color: .secondaryLabel, alignment: alignment))
        }
        documentCache.setObject(TafsirDocumentBox(document), forKey: key)
        return document
    }

    /// Under the passage's own size, as the notes under an ayah and a hadith are.
    private static var notesSize: CGFloat { UIFont.preferredFont(forTextStyle: .body).pointSize * 0.82 }

    var body: some View {
        let document = Self.document(
            markdown: markdown,
            searchText: searchText,
            accent: accent,
            alignment: nsTextAlignment,
            currentMatchIndex: currentMatchIndex
        )

        let linked = Self.hasLinks(document.text)
        VStack(alignment: stackAlignment, spacing: 14) {
            SelectableTextView(attributed: document.text, scrollTarget: document.currentRange,
                               onLink: linked ? { url in open(url) } : nil,
                               linkMenu: linked ? { url in ScriptureCitations.menu(for: url) } : nil)
                // The fonts are resolved into the document above, so a type-size change must rebuild it.
                .id(sizeCategory)
                .frame(maxWidth: .infinity, alignment: frameAlignment)

            if !Self.notes(in: markdown).isEmpty {
                FootnotesDisclosure(alignment: stackAlignment, size: Self.notesSize, accent: accent,
                                    startsOpen: !Self.finds(markdown: markdown, query: searchText).notes.isEmpty) {
                    let notes = Self.notesDocument(markdown: markdown, searchText: searchText, accent: accent,
                                                   alignment: nsTextAlignment, currentMatchIndex: currentMatchIndex)
                    SelectableTextView(attributed: notes.text, scrollTarget: notes.currentRange)
                        .id(sizeCategory)
                        .frame(maxWidth: .infinity, alignment: frameAlignment)
                }
            }
        }
        .sheet(item: $openNote) { open in
            noteSheet(open.id)
        }
        #if DEBUG
        // "-tafsirNote 3" opens a note a beat after the page: a number in a text view cannot be tapped headlessly.
        .task {
            let arguments = ProcessInfo.processInfo.arguments
            guard let at = arguments.firstIndex(of: "-tafsirNote"), at + 1 < arguments.count, let number = Int(arguments[at + 1]),
                  Self.notes(in: markdown).indices.contains(number - 1) else { return }
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            openNote = OpenNote(id: number)
        }
        #endif
    }

    private func open(_ url: URL) {
        guard url.scheme == FootnoteStyle.linkScheme else { return ScriptureCitations.open(url) }
        guard let number = Int(url.absoluteString.dropFirst(FootnoteStyle.linkScheme.count + 1)) else { return }
        Settings.shared.hapticFeedback()
        openNote = OpenNote(id: number)
    }

    /// One note by itself, over the line it belongs to: the list of them can be some two hundred notes further down.
    @ViewBuilder
    private func noteSheet(_ number: Int) -> some View {
        let notes = Self.notes(in: markdown)
        if notes.indices.contains(number - 1) {
            let text = Self.painted(Self.note(notes[number - 1], number: nil, size: UIFont.preferredFont(forTextStyle: .body).pointSize,
                                              color: .label, alignment: nsTextAlignment),
                                    ranges: [], current: nil, isSearching: false, accent: accent).text
            SheetNavigationContainer {
                ScrollView {
                    SelectableTextView(attributed: text)
                        .frame(maxWidth: .infinity, alignment: frameAlignment)
                        .leftToRightContent()
                        .padding()
                }
                .navigationTitle(String(localized: "Footnote \(number)"))
                .navigationBarTitleDisplayMode(.inline)
                .sheetDismissToolbar()
                .accentWashedBackground()
            }
            .smallMediumSheetPresentation()
        }
    }
}

private extension NSAttributedString.Key {
    /// On the raised number of a note (`TafsirNotes`): the page gives it the accent.
    static let noteNumber = NSAttributedString.Key("AlIslamNoteNumber")
}

/// Find in a page of Arabic, where an ayah has the mushaf's spelling and the words round it have everyday spelling. What is
/// typed finds both: الصلاة finds ٱلصَّلَوٰةَ, الرحمن finds ٱلرَّحۡمَٰنِ, ادم finds ءَادَمَ and آدم, يا أيها finds يَٰٓأَيُّهَا. The vowels and the
/// signs are never asked for. `diacriticInsensitive` alone, which this replaced for Arabic, keeps every hamza apart: a reader
/// who typed الايمان or الاخرة found nothing.
enum ArabicFind {
    private struct Letter {
        var code: UInt16
        /// Another letter it may be typed as: the waw of ٱلصَّلَوٰةَ is typed as an alif.
        var other: UInt16 = 0
        /// The mushaf writes it and everyday spelling may not (the small alif of هَٰذَا), or a space it does not write.
        var optional = false
        var doubled = false
        let start: Int
        var end: Int
    }

    private static let space: UInt16 = 0x20, alif: UInt16 = 0x0627, laam: UInt16 = 0x0644, waw: UInt16 = 0x0648
    private static let yaa: UInt16 = 0x064A, dotless: UInt16 = 0x0649, haa: UInt16 = 0x0647, taa: UInt16 = 0x062A

    /// The letters of a text, each with where it stands and the marks on it.
    private static func letters(_ text: String) -> [Letter] {
        let units = Array(ArabicWriting.dottingYaas(text).utf16)
        var out: [Letter] = []
        out.reserveCapacity(units.count)
        var carrier: UInt16 = 0
        for (i, unit) in units.enumerated() {
            defer { if !isMark(unit), unit != 0x0651, unit != 0x0670 { carrier = unit } }
            func add(_ code: UInt16, or other: UInt16 = 0, optional: Bool = false) {
                out.append(Letter(code: code, other: other, optional: optional, start: i, end: i + 1))
            }
            switch unit {
            case 0x0622, 0x0623, 0x0625, 0x0627, 0x0671: add(alif)
            case 0x0621: add(0x0621, optional: true)
            // إسرائيل and مسؤول have a letter for the hamza where إِسۡرَٰٓءِيلَ and مَسۡـُٔولٗا have none.
            case 0x0624: add(waw, optional: true)
            case 0x0626: add(yaa, optional: true)
            // The alif of هُدَى: typed ى, or by some as a plain alif.
            case dotless: add(dotless, or: alif)
            case 0x0629: add(haa, or: taa)
            case 0x0670:
                guard let last = out.last, last.end == i || units[last.end..<i].allSatisfy(isMark) else { continue }
                if last.code == dotless {
                    out[out.count - 1].end = i + 1
                } else if last.code == waw, last.end == i, last.start == i - 1 {
                    (out[out.count - 1].other, out[out.count - 1].end) = (alif, i + 1)
                } else {
                    add(alif, optional: true)
                }
            case 0x06E5: add(waw, optional: true)
            case 0x06E6, 0x06E7: add(yaa, optional: true)
            case 0x0651:
                if !out.isEmpty { (out[out.count - 1].doubled, out[out.count - 1].end) = (true, i + 1) }
            case 0x0654 where carrier == 0x0640: add(yaa, or: alif, optional: true)
            // The number of a note and the mark before it stand in the middle of a phrase (`TafsirNotes`).
            case 0x0640, 0x200C...0x200F, 0x2060, 0xB9, 0xB2, 0xB3, 0x2070, 0x2074...0x2079: break
            case _ where isMark(unit):
                if !out.isEmpty, out[out.count - 1].code != space { out[out.count - 1].end = i + 1 }
            case 0x20, 0x0A, 0x0D, 0x09, 0xA0, 0x2028, 0x2029:
                guard let last = out.last, last.code != space else { continue }
                // يَا أَيُّهَا is one word in the mushaf.
                let vocative = out.count > 1 && last.code == alif && out[out.count - 2].code == yaa
                    && (out.count == 2 || out[out.count - 3].code == space || out[out.count - 3].code == waw)
                add(space, optional: vocative)
            case 0x41...0x5A: add(unit + 0x20)
            default: add(unit)
            }
        }
        return out
    }

    private static func isMark(_ unit: UInt16) -> Bool {
        switch unit {
        case 0x064B...0x065F, 0x06D6...0x06E4, 0x06E8, 0x06EA...0x06ED, 0x08D3...0x08FF: return true
        default: return false
        }
    }

    /// Where `query` stands in `text`, in UTF-16, each place with the marks on its last letter.
    static func ranges(of query: String, in text: String) -> [NSRange] {
        // An optional letter in the query is one the reader typed: only a hamza by itself and a space may still be dropped.
        let wanted = letters(query).filter { $0.code != 0x0621 }
        guard let first = wanted.first(where: { !$0.optional }) else { return [] }
        let source = letters(text)

        func same(_ typed: Letter, _ letter: Letter) -> Bool {
            if typed.code == letter.code || typed.code == letter.other || (typed.other != 0 && typed.other == letter.code) { return true }
            // A ى that nothing says is an alif may be a yaa typed without its dots.
            return typed.code == dotless && letter.code == yaa
        }
        /// Where the match from `s` on ends in the source, or nil.
        func end(_ q: Int, _ s: Int) -> Int? {
            var q = q, s = s
            while q < wanted.count {
                guard s < source.count else { return wanted[q...].allSatisfy(\.optional) ? s : nil }
                if same(wanted[q], source[s]) {
                    if source[s].optional || wanted[q].optional, let other = source[s].optional ? end(q, s + 1) : end(q + 1, s) { return other }
                    // ٱلَّيۡلِ has one laam for the two of الليل.
                    if wanted[q].code == laam, source[s].doubled, q + 1 < wanted.count, wanted[q + 1].code == laam,
                       !(s + 1 < source.count && source[s + 1].code == laam) { q += 1 }
                    q += 1
                    s += 1
                } else if source[s].optional {
                    s += 1
                } else if wanted[q].optional {
                    q += 1
                } else {
                    return nil
                }
            }
            return s
        }

        var found: [NSRange] = []
        var s = 0
        while s < source.count {
            guard !source[s].optional || source[s].code == first.code, same(wanted[0], source[s]), var stop = end(0, s), stop > s else {
                s += 1
                continue
            }
            // الأنبياء ends with its hamza, which was not asked for.
            while stop < source.count, source[stop].code == 0x0621 { stop += 1 }
            // آدم typed in the mushaf's way begins with the hamza before its alif.
            let start = s > 0 && source[s - 1].code == 0x0621 && (s == 1 || source[s - 2].code == space) ? s - 1 : s
            found.append(NSRange(location: source[start].start, length: source[stop - 1].end - source[start].start))
            s = stop
        }
        return found
    }
}

/// NSCache holds objects, so the built document rides in a box (same shape as `TafsirBlocksBox`).
private final class TafsirDocumentBox {
    let value: NSAttributedString
    init(_ value: NSAttributedString) { self.value = value }
}

private final class TafsirBlocksBox {
    let value: [TafsirMarkdownBlock]
    let notes: [String]
    init(_ value: [TafsirMarkdownBlock], notes: [String]) {
        self.value = value
        self.notes = notes
    }
}

private final class TafsirAttributedBox {
    let value: AttributedString
    init(_ value: AttributedString) { self.value = value }
}

private struct TafsirMarkdownBlock {
    enum Kind {
        case heading
        case body
        /// "* *" between two sections.
        case divider
    }

    let kind: Kind
    let rawText: String
    /// Computed once at init - this used to be a computed var running a regex on EVERY access, and it is
    /// accessed several times per block per render.
    let displayText: String

    /// The block as the reader has the Arabic outside the Quran (`ArabicWriting`): an Arabic edition's paragraph, or the
    /// Arabic an English one quotes. The ayahs in both are stored in the mushaf's spelling (Scripts/tafsir_quran_words.py),
    /// which this leaves alone. What is shared is the stored text.
    var written: TafsirMarkdownBlock {
        guard displayText.containsArabicLetters else { return self }
        let isArabic = QuranicInline.isMostlyArabic(displayText)
        let text = isArabic ? ArabicPassage.bracketed(displayText).shownTashkeel : displayText.shownProseTashkeel
        return TafsirMarkdownBlock(kind: kind, text: text.decomposingAlefMadda, isAyah: isArabic && ArabicPassage.isAyah(displayText),
                                   ayahRuns: isArabic ? [] : QuranicInline.arabicRuns(in: displayText.replacingOccurrences(of: "\u{00A0}", with: " "))
                                       .enumerated().filter(\.element.quranic).map(\.offset))
    }

    /// Of a `written` block, told from the stored text, since the writer gives the scholars' own Arabic the mushaf's sukoon:
    /// whether it is an ayah and nothing else, and in English which of its runs of Arabic are ayahs.
    private(set) var isAyah = false
    private(set) var ayahRuns: [Int] = []

    private init(kind: Kind, text: String, isAyah: Bool, ayahRuns: [Int]) {
        self.kind = kind
        rawText = text
        displayText = text
        self.isAyah = isAyah
        self.ayahRuns = ayahRuns
    }

    init(raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        if TafsirNotes.isDivider(trimmed) {
            kind = .divider
            rawText = trimmed
        } else if trimmed.hasPrefix("## ") {
            kind = .heading
            rawText = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespacesAndNewlines)
        } else if trimmed.hasPrefix("# ") {
            kind = .heading
            rawText = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            kind = .body
            rawText = trimmed
        }
        displayText = rawText.replacingOccurrences(of: #"\\-"#, with: "-", options: .regularExpression)
    }

    /// The markdown parse is the expensive part (AttributedString(markdown:) on every block of a long Ibn
    /// Kathir entry), and it doesn't depend on the search state - so parse each block once, cache it, and
    /// apply the (cheap) search highlight to a value-copy per render.
    private static let baseParseCache: NSCache<NSString, TafsirAttributedBox> = {
        let cache = NSCache<NSString, TafsirAttributedBox>()
        cache.countLimit = 400
        return cache
    }()

    private func baseAttributed() -> AttributedString? {
        guard kind == .body else { return nil }
        let key = displayText as NSString
        if let hit = Self.baseParseCache.object(forKey: key) {
            return hit.value
        }
        guard var attributed = try? AttributedString(markdown: displayText) else { return nil }
        for run in attributed.runs {
            if let intent = run.inlinePresentationIntent, intent.contains(.code) {
                attributed[run.range].inlinePresentationIntent = nil
            }
        }
        Self.baseParseCache.setObject(TafsirAttributedBox(attributed), forKey: key)
        return attributed
    }

    func attributedText(searchText: String, accent: Color, currentOccurrence: Int? = nil) -> AttributedString? {
        guard var attributed = baseAttributed() else { return nil }
        applySearchHighlight(to: &attributed, searchText: searchText, accent: accent, currentOccurrence: currentOccurrence)
        return attributed
    }

    func highlightedDisplayText(searchText: String, accent: Color, currentOccurrence: Int? = nil) -> AttributedString {
        var attributed = AttributedString(displayText)
        applySearchHighlight(to: &attributed, searchText: searchText, accent: accent, currentOccurrence: currentOccurrence)
        return attributed
    }

    private func applySearchHighlight(to attributed: inout AttributedString, searchText: String, accent: Color, currentOccurrence: Int?) {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var searchStart = displayText.startIndex
        var occurrence = 0
        while searchStart < displayText.endIndex,
              let found = displayText.range(
                of: trimmed,
                options: [.caseInsensitive, .diacriticInsensitive],
                range: searchStart..<displayText.endIndex
              ) {
            if let lower = AttributedString.Index(found.lowerBound, within: attributed),
               let upper = AttributedString.Index(found.upperBound, within: attributed) {
                // Tint every match with the accent foreground; the find-in-page "current" match also gets a
                // soft background box so the user can see which hit the up/down arrows landed on.
                attributed[lower..<upper].foregroundColor = accent
                if occurrence == currentOccurrence {
                    attributed[lower..<upper].backgroundColor = accent.opacity(0.25)
                }
            }
            occurrence += 1
            searchStart = found.upperBound
        }
    }
}

/// Find-in-page control bar: "current/total" plus up/down arrows, styled to match the app. Shown over the
/// Tafsir / Surah Info sheets while a search query is active.
private struct TafsirFindBar: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let current: Int   // 0-based index of the active match
    let total: Int
    let onPrevious: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: 18) {
            Text("\(total == 0 ? 0 : current + 1)/\(total)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(total == 0 ? .secondary : .primary)

            Button {
                settings.hapticFeedback()
                onPrevious()
            } label: {
                Image(systemName: "chevron.up")
                    .font(.body.weight(.semibold))
            }
            .disabled(total == 0)

            Button {
                settings.hapticFeedback()
                onNext()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
            }
            .disabled(total == 0)
        }
        .foregroundStyle(settings.accentColor.color)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .conditionalGlassEffect(rectangle: true)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

#if canImport(FoundationModels)
/// A request to summarize ONE tafsir edition (the one on screen), in English or Arabic.
private struct SingleTafsirSummary: Identifiable {
    let author: TafsirAuthor
    let language: OnDeviceAsk.SummaryLanguage
    var id: String { "\(author.rawValue).\(language.rawValue)" }
}

/// A request to summarize ONE surah-info source (the one on screen), in English or Arabic.
private struct SingleSourceSummary: Identifiable {
    let name: String
    let contents: String
    let language: OnDeviceAsk.SummaryLanguage
    var id: String { "\(name).\(language.rawValue)" }
}

/// The small capsule button under a tafsir's or source's title that summarizes JUST that text (Abu,
/// 2026-09-05: "maybe I just want that tafsir summarized"); the toolbar's sparkles button summarizes
/// everything the app has. Callers gate it on `OnDeviceAsk.isAvailable`, like the toolbar button.
private struct SummarizeChip: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let title: String
    let action: () -> Void

    var body: some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            Label {
                // "Summarize in Arabic" is written in Arabic, in an English interface too.
                EitherScriptTitle(title, .caption)
            } icon: {
                Image(systemName: "sparkles")
            }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                // English beside Arabic, whose line is taller: the pair share one height.
                .frame(maxHeight: .infinity)
                .background(Capsule().fill(settings.accentColor.color.opacity(0.12)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(settings.accentColor.color)
    }
}
#endif

#endif
