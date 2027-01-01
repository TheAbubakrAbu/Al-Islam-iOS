import SwiftUI

#if os(iOS)

/// One ayah on from another, in the riwayah being read: across the end of a surah too, and nil past either end
/// of the Quran.
enum AyahStep {
    struct Place: Equatable {
        var surah: Int
        var ayah: Int
    }

    /// `hafsNumbered`: the sheet counts by Hafs whatever the reader shows (the translations). Counted by the
    /// reader's riwayah there, Warsh's 2:285 stepped to 3:1 and "Ayah 286 of 285" stood (2026-12-26).
    static func from(_ place: Place, by step: Int, hafsNumbered: Bool = false) -> Place? {
        let data = QuranData.shared, qiraah = hafsNumbered ? nil : Settings.shared.displayQiraahForArabic
        func numbers(_ surah: Int) -> [Int] {
            data.surah(surah)?.ayahs.filter { $0.existsInQiraah(qiraah, surahID: surah) }.map(\.id) ?? []
        }
        let own = numbers(place.surah)
        if let index = own.firstIndex(of: place.ayah), own.indices.contains(index + step) {
            return Place(surah: place.surah, ayah: own[index + step])
        }
        let other = place.surah + step
        return (step > 0 ? numbers(other).first : numbers(other).last).map { Place(surah: other, ayah: $0) }
    }
}

/// Previous and next ayah at the two ends of a comparison's bottom row, over its search (Abu, 2026-12-24: "at the
/// bottom let me switch ayahs right and left"). What stands between them is the sheet's own.
struct AyahStepRow<Middle: View>: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @Binding var place: AyahStep.Place
    /// The sheet is numbered by Hafs, whatever riwayah the reader shows (the translations).
    var hafsNumbered = false
    @ViewBuilder let middle: () -> Middle

    var body: some View {
        HStack(spacing: 8) {
            button(by: -1, "chevron.backward", String(localized: "Previous Ayah"), id: "previousAyah")
            middle()
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .conditionalGlassEffect()
            button(by: 1, "chevron.forward", String(localized: "Next Ayah"), id: "nextAyah")
        }
    }

    private func button(by step: Int, _ symbol: String, _ name: String, id: String) -> some View {
        let target = AyahStep.from(place, by: step, hafsNumbered: hafsNumbered)
        return Button {
            guard let target else { return }
            Settings.shared.hapticFeedback()
            place = target
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Settings.shared.accentColor.color.opacity(target == nil ? 0.35 : 1))
                .frame(width: 50, height: 50)
                .contentShape(Rectangle())
                .conditionalGlassEffect()
        }
        .buttonStyle(.plain)
        .disabled(target == nil)
        .accessibilityLabel(Text(verbatim: name + (target.map { ", \($0.surah):\($0.ayah)" } ?? "")))
        .accessibilityIdentifier(id)
    }
}

struct AyahQiraahComparisonSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject var quranData = QuranData.shared
    @Environment(\.dismiss) private var dismiss

    /// The ayah on the sheet: the one it was opened on, until the arrows at the bottom move it.
    @State private var ayahPlace: AyahStep.Place
    private var surahNumber: Int { ayahPlace.surah }
    private var ayahNumber: Int { ayahPlace.ayah }
    /// Pushed inside another sheet's stack (the tafsir sheet's comparison doors, Abu, 2026-10-22)
    /// rather than presented as a sheet of its own: no container of its own, no X.
    private let embedded: Bool

    init(surahNumber: Int, ayahNumber: Int, embedded: Bool = false) {
        _ayahPlace = State(initialValue: AyahStep.Place(surah: surahNumber, ayah: ayahNumber))
        self.embedded = embedded
    }

    @State private var searchText = ""
    /// The Arabic size, shared with the Qiraat Explorer (whose options menu offers four steps of the
    /// same value), so the two comparison screens read at one size. Here it is the slider above the
    /// search bar (Abu, 2026-10-27: "the text slider back on top of the search bar").
    @AppStorage("qiraatExplorerFontSize") private var fontSize: Double = 24
    /// The size while the slider's thumb is down (the rows follow it live); nil otherwise. The
    /// slider writes `fontSize` once, on release.
    @State private var liveFontSize: Double?
    /// The width of the rows' Arabic text, measured off the rows themselves, and the band's own: the
    /// pinned current riwayah's text takes exactly the rows' edges, so it starts and wraps where theirs
    /// does (Abu, 2026-10-27: "it doesn't start at the exact same as the others, I want it to start at the
    /// exact same so I can really measure them"). A list centers its rows, so the width says where they
    /// stand. It was their place in the sheet until 2027-01-01, and a row's place is read again with every
    /// frame of a scroll: each row that came in moved the pinned text and drew the whole sheet over.
    /// Nil until a row has laid out; the band pads its text 16 pt until then.
    @State private var rowTextWidth: CGFloat?
    @State private var bandWidth: CGFloat?
    /// What the rows say and how it is drawn, each kept between passes until what decides it changes.
    @State private var texts = ComparisonContents()
    @State private var contents = ComparisonContents()
    /// The heights the pinned text's limit is worked out from (`pinnedTextCap`).
    @State private var sheetParts: [ComparisonSheetPart: CGFloat] = [:]
    @State private var showSummarize = false
    @State private var showUnlock = false
    /// Smart comparison (default ON): rows are aligned through Hafs to the SAME WORDS even where a
    /// riwayah numbers this ayah differently or joins it with a neighbor. Off = each row shows that
    /// riwayah's ayah under this exact NUMBER, unaligned - useful for seeing the numbering itself.
    @AppStorage("qiraahSmartComparison") private var smartComparison = true
    /// Head-to-Head: pick exactly TWO riwayat and read them against each other - the list below
    /// steps aside while it's on. The pair is the Qiraat Explorer's own (`QiraatPair`), so two riwayat
    /// picked on either page are the two on the other.
    @AppStorage("qiraahDuelMode") private var duelMode = false
    @AppStorage("qiraatExplorerDuelA") private var duelATagRaw = QiraatPair.unset
    @AppStorage("qiraatExplorerDuelB") private var duelBTagRaw = QiraatPair.unset
    /// Sheet-local Hide Tashkeel / Hide Dots, independent of the reader's global toggles: with the
    /// tashkeel and dots stripped, most riwayat collapse to the SAME Uthmani rasm skeleton - which
    /// is exactly what this sheet exists to show. Persisted so the exploration survives reopening.
    @AppStorage("qiraahCompareHideTashkeel") private var compareHideTashkeel = false
    @AppStorage("qiraahCompareHideDots") private var compareHideDots = false
    /// The rows' tajweed coloring (each print's khilaf wash). On by default, persisted, and
    /// independent of Hide Tashkeel / Hide Dots: the colors are painted over the full text and
    /// projected onto the stripped skeleton, so hiding the marks no longer hides the coloring.
    @AppStorage("qiraahCompareShowTajweed") private var compareShowTajweed = true
    /// The Explorer's tier, shared with it as the text size is: the words that change form, every
    /// sound, or every mark of the prints. It decides which words of the ayah
    /// get a card in WHAT CHANGES HERE.
    @AppStorage(QiraatTier.key) private var tier = QiraatTier.real
    /// WHAT CHANGES HERE open or folded, remembered.
    @AppStorage("qiraahCompareShowSites") private var showSites = true
    /// A word tapped in the threads: the list moves to its card.
    @State private var soughtCard: String?
    /// This ayah worked out word by word, the Explorer's place: built off the main thread per
    /// ayah, tier and riwayah set (`placeKey`); nil while it builds.
    @State private var place: QiraatPlace?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme

    #if DEBUG
    /// "-openQiraatExplorer": push the explorer as the sheet appears (its row cannot be tapped headlessly).
    @State private var debugOpenExplorer = false
    #endif

    fileprivate struct QiraahDisplay: Identifiable, Equatable {
        let label: String
        let tag: String
        let arabicCaption: String
        let teacher: String
        let teacherArabic: String
        let order: Int
        let beta: Bool

        var id: String { tag.isEmpty ? "Hafs" : tag }

        /// The row's name as shown. The Arabic interface names the riwayah once, in Arabic (the
        /// caption beside it would repeat it); `label` stays English for search and the model's prompt.
        var shownLabel: String { AppLanguage.isArabicScript ? arabicCaption : label.markedName }
        var showsCaption: Bool { !AppLanguage.isArabicScript }
    }

    /// Comparison columns are pure TEXT - there is no facsimile fallback here - so
    /// they list `textOptions`: the beta riwayat appear only once their beta text
    /// has been accepted, never as a silent Hafs stand-in.
    private var options: [QiraahDisplay] {
        Settings.Riwayah.textOptions.map {
            QiraahDisplay(
                label: $0.label,
                tag: $0.tag,
                arabicCaption: $0.arabic,
                teacher: $0.teacher,
                teacherArabic: $0.teacherArabic,
                order: $0.order,
                beta: $0.beta
            )
        }
    }

    private func favoriteOptions(from filtered: [QiraahDisplay]) -> [QiraahDisplay] {
        filtered.filter { settings.isQiraahFavorite(tag: $0.tag) }
            .sorted { $0.order < $1.order }
    }

    private func groupedOptions(from filtered: [QiraahDisplay]) -> [(teacher: String, teacherArabic: String, options: [QiraahDisplay])] {
        Settings.Riwayah.groups.compactMap { group in
            let rows = filtered
                .filter { $0.teacher == group.teacher && !settings.isQiraahFavorite(tag: $0.tag) }
                .sorted { $0.order < $1.order }
            guard !rows.isEmpty else { return nil }
            return (group.teacher, group.teacherArabic, rows)
        }
    }

    private var filteredOptions: [QiraahDisplay] {
        // Accent-blind ("Nāfiʿ" finds Nafi'), the way every other search in the app reads a query.
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).foldingLatinDiacritics
        guard !query.isEmpty else { return options }
        return options.filter { option in
            option.label.localizedStandardContains(query) ||
            option.label.markedName.foldingLatinDiacritics.localizedStandardContains(query) ||
            option.arabicCaption.localizedStandardContains(query) ||
            option.teacher.localizedStandardContains(query) ||
            option.teacherArabic.localizedStandardContains(query) ||
            // The riwayah's own TEXT keeps its marks: a vowelled query here asks which reading carries
            // that vowel, which `localizedStandardContains` (mark-insensitive) cannot answer. The
            // Latin labels above stay accent-blind.
            (qiraahText(for: option)?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    // The riwayah the reader is currently displaying - pinned above the list so every row can be compared
    // against it without scrolling back up.
    private var currentOption: QiraahDisplay? {
        let tag = Settings.normalizeLegacyRiwayahTag(settings.displayQiraah)
        return options.first { $0.tag == tag }
    }

    var body: some View {
        // A NavigationStack on iOS 16+ (`SheetNavigationContainer`): the Qiraat Explorer door pushes
        // from this sheet, and `navigationDestination` needs the stack (a NavigationView drops it).
        // Embedded, the enclosing sheet's stack takes the pushes.
        if embedded {
            measuredContent
        } else {
            SheetNavigationContainer { measuredContent }
        }
    }

    /// The content, with the room it is OFFERED under the title bar kept for `pinnedTextCap`. Read
    /// from a reader around it, not from the content itself: content whose band outgrows the sheet
    /// reports its own size, larger than the sheet (542 pt for 3:19 at a large size at half height).
    private var measuredContent: some View {
        GeometryReader { proxy in
            ScrollViewReader { scroll in
                comparisonContent
                    .onChange(of: soughtCard) { card in
                        guard let card else { return }
                        withAnimation(.easeInOut) { scroll.scrollTo(card, anchor: .top) }
                        soughtCard = nil
                    }
            }
            .onAppear { noteSheetHeight(proxy.size.height) }
            .onChange(of: proxy.size.height) { noteSheetHeight($0) }
        }
    }

    private func noteSheetHeight(_ height: CGFloat) {
        if abs((sheetParts[.sheet] ?? -1) - height) > 0.5 { sheetParts[.sheet] = height }
    }

    /// The sheet's content below its container. The layout is the Qiraat Explorer's, the screen this
    /// one opens (2026-10-26, Abu: "compare qiraat looks so messy"): the options live in the toolbar
    /// menu, the mode is the Explorer's All Riwayat | Compare Two control in the pinned band, the
    /// riwayah rows come first, and the door to the explorer sits under them. Before, four
    /// single-switch sections with long footers and a font slider stood between the title and the
    /// first riwayah.
    private var comparisonContent: some View {
        texts.open(textsKey)
        contents.open(contentsKey)
        return List {
            Group {
                if duelMode {
                    duelSections
                } else {
                    allSections
                }

                moreSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .task(id: placeKey) { await buildPlace() }
        #if DEBUG
        .debugPushDestination(isPresented: $debugOpenExplorer) {
            QiraatExplorerView(surah: surahNumber, ayah: ayahNumber, originTag: originTag)
        }
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-openQiraatExplorer") else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { debugOpenExplorer = true }
        }
        #endif
        // The app's own bottom search bar, not `.searchable` - the same inset the reciter picker
        // (`SettingsQuranView.reciterSearchControlsInset`) and every other search in the app uses.
        .adaptiveSafeArea(edge: .bottom) {
            // The text size slider rides above the search bar. In Compare Two the list is the two
            // cards, so the search bar steps aside with the rows; the slider stays.
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                AyahStepRow(place: $ayahPlace) { textSizeBar }
                if !duelMode {
                    SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                              placeholder: String(localized: "Search riwayat"))
                        .givesWayToSavedSelection(.riwayat)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
            .reportingHeight(of: .bottomBars)
        }
        // A safe-area inset rather than a VStack above the List: with a VStack, the half-height
        // (.medium) sheet detent laid the band out as a blank gap until the sheet was dragged up.
        .safeAreaInset(edge: .top, spacing: 0) { band }
        .onPreferenceChange(ComparisonSheetPartsKey.self) { parts in
            let changed = parts.contains { key, value in abs((sheetParts[key] ?? -1) - value) > 0.5 }
            if changed { sheetParts.merge(parts) { $1 } }
        }
        .onChange(of: fontSize) { _ in liveFontSize = nil }
        .navigationTitle(ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber))
        .sheetSubtitle(embedded ? nil : String(localized: "Qiraah Comparison"), under: ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber))
        .navigationBarTitleDisplayMode(.inline)
        .sheetDismissToolbarIf(!embedded)
        // The list below washes itself; this covers the band above it, so the whole sheet sits on
        // the same light.
        .accentWashedBackground()
        .pageBar(share: pageShare)
        // On-device AI: summarize how the riwayat of this ayah compare. Hidden when Apple
        // Intelligence is unavailable (the Ask pattern).
        #if canImport(FoundationModels)
        .pageBarSummarize(OnDeviceAsk.isAvailable && AyahAISources.qiraahComparisonHasText(surahNumber: surahNumber, ayahNumber: ayahNumber)
                          ? { showSummarize = true } : nil)
        #endif
        .pageBarItems { comparisonOptions }
        .sheet(isPresented: $showUnlock) { QiraatExplorerUnlockSheet() }
        .onChange(of: duelMode) { _ in settings.hapticFeedback() }
        .onChange(of: smartComparison) { _ in settings.hapticFeedback() }
        .onChange(of: compareShowTajweed) { _ in settings.hapticFeedback() }
        .onChange(of: tier) { _ in settings.hapticFeedback() }
        .onChange(of: compareHideTashkeel) { newValue in
            settings.hapticFeedback()
            // Dots without the tashkeel stripped is not a state the reading view offers either.
            if !newValue { compareHideDots = false }
        }
        .onChange(of: compareHideDots) { _ in settings.hapticFeedback() }
        #if canImport(FoundationModels)
        .sheet(isPresented: $showSummarize) {
            SummarizeSheet(
                title: "\(AyahAISources.combinedTitlePrefix) of \(ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber, english: true))",
                displayTitle: AyahAISources.combinedDisplayTitle(of: ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber)),
                sourceText: "",
                multiSource: true,
                gatherSource: {
                    // Every ayah ask reads all three families - riwayat first here, since that is
                    // what this sheet is about. The online translations are fetched best-effort.
                    let anchor = AyahAISources.hafsAnchor(surahNumber: surahNumber, ayahNumber: ayahNumber)
                    let online = await AyahAISources.fetchOnlineTranslations(surahNumber: surahNumber, hafsAyah: anchor)
                    return OnDeviceAsk.combinedSource(
                        AyahAISources.combinedSections(
                            surahNumber: surahNumber,
                            ayahNumber: ayahNumber,
                            emphasis: .qiraah,
                            onlineTranslations: online
                        )
                    )
                },
                excludedNote: AyahAISources.arabicExcludedNote
            )
        }
        #endif
    }

    // MARK: Toolbar

    /// The riwayat still locked behind the beta text notice, if any.
    private var lockedCount: Int {
        max(0, Settings.Riwayah.allOptions.count - options.count)
    }

    /// This sheet's own switches in its menu: what used to be four
    /// single-switch sections above the rows. The text size is the slider above the search bar.
    @ViewBuilder
    private var comparisonOptions: some View {
        // `.automatic`, not the app's padded switch: inside a menu that style draws double-height
        // rows with stray checkmarks (see the memory note on menu toggles).
        Toggle(isOn: $smartComparison) {
            Label("Smart Ayah Matching", systemImage: "wand.and.stars")
            Text("Line every row up to the same words")
        }
        .toggleStyle(.automatic)
        Toggle(isOn: $compareShowTajweed) {
            Label("Show Tajweed", systemImage: "paintpalette")
            Text("Mark where only the tajweed differs too")
        }
        .toggleStyle(.automatic)
        Divider()
        Toggle(isOn: $compareHideTashkeel) {
            Label("Hide Tashkeel and Signs", systemImage: "textformat")
            Text("Compare the bare lettering")
        }
        .toggleStyle(.automatic)
        Toggle(isOn: $compareHideDots) {
            Label("Hide Dots", systemImage: "circle.dotted")
            Text("Down to the Uthmani rasm")
        }
        .toggleStyle(.automatic)
        .disabled(!compareHideTashkeel)
        if lockedCount > 0 {
            Divider()
            Button {
                showUnlock = true
            } label: {
                Label("Compare All 20 Riwayat", systemImage: NewerSymbol.named("flask"))
            }
        }
    }

    // MARK: The band

    /// The pinned band: the mode (the Explorer's All Riwayat | Compare Two), then the current
    /// riwayah's own text, the reference every row is read against, or Compare Two's two sides.
    private var band: some View {
        VStack(spacing: 10) {
            Picker("Mode", selection: $duelMode) {
                Text("All Riwayat").tag(false)
                Text("Compare Two").tag(true)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Comparison Mode")
            .padding(.horizontal)

            if duelMode {
                sidesRow
                    .padding(.horizontal)
            } else if let currentOption {
                currentRiwayah(currentOption)
                    .padding(.horizontal, bandTextInset)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(.ultraThinMaterial)
        .reportingWidth { if abs((bandWidth ?? -1) - $0) > 0.5 { bandWidth = $0 } }
        .reportingHeight(of: .band)
        .overlay(Divider(), alignment: .bottom)
    }

    /// How tall the pinned text may stand before it scrolls inside the band (Abu, 2026-12-08: the
    /// half-height sheet "looks broken when it is shrunk"). Nothing held it, so at a large text size
    /// the band outgrew the half-height sheet, SwiftUI spilled it over the title bar (the mode
    /// switch under the grabber, the close button over the riwayah's name) and the rows had no room
    /// at all. Now it takes at most three quarters of the room the rows and it share, between the
    /// band's own lines and the bottom bars, so the rows always keep a quarter. At full height that
    /// still holds 3:19 whole at a large size, so the full sheet reads as it did; the long ayahs
    /// (2:282 is a page) scroll there too. Nil until the sheet has been measured.
    private var pinnedTextCap: CGFloat? {
        guard let sheet = sheetParts[.sheet], sheet > 0 else { return nil }
        let bandLines = max(0, (sheetParts[.band] ?? 0) - (sheetParts[.pinnedText] ?? 0))
        let room = sheet - (sheetParts[.bottomBars] ?? 0) - bandLines
        return max(0, (room * 0.75).rounded())
    }

    /// The current riwayah's edge on either side: the rows' own while one has laid out, the band's
    /// ordinary 16 pt until then.
    private var bandTextInset: CGFloat {
        guard let text = rowTextWidth, let band = bandWidth, text <= band + 0.5 else { return 16 }
        return max(0, (band - text) / 2)
    }

    private func noteRowWidth(_ width: CGFloat) {
        if width > 0, abs((rowTextWidth ?? -1) - width) > 0.5 { rowTextWidth = width }
    }

    /// The Arabic size as a floating bar: the app's FontSizeSlider without its title row, its two
    /// steps set in the current riwayah's face, reading live into the rows and writing once on
    /// release.
    private var textSizeBar: some View {
        FontSizeSlider(String(localized: "Text Size"), value: $fontSize, in: 15...45, sample: nil,
                       fontName: settings.quranArabicFontName(for: currentOption?.tag ?? Settings.Riwayah.hafsTag),
                       glyph: settings.cleanedQuranArabic("ب"),
                       onLiveChange: { liveFontSize = $0 },
                       compact: true)
            .padding(.horizontal, 14)
    }

    /// What the rows and the pinned text draw at: the thumb's size while it is down.
    private var shownFontSize: Double { liveFontSize ?? fontSize }

    /// The riwayah the reader is displaying, pinned so every row can be compared against it without
    /// scrolling back up.
    private func currentRiwayah(_ option: QiraahDisplay) -> some View {
        let text = qiraahText(for: option)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                QiraatTextHeading(tag: option.tag, accent: settings.accentColor.color)

                Spacer()

                Text("CURRENT")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            // The current riwayah's own khilaf wash paints here too: the same khilaf-only rule as
            // the comparison rows below (all other tajweed stays off in this sheet).
            if let text {
                HeightCappedScroll(maxHeight: pinnedTextCap, step: pinnedLineHeight(for: option)) {
                    ComparisonArabic(text: contents.kept("pinned") {
                        arabicString(text, styled: pinnedStyled(option), option: option, highlightsSearch: false)
                    })
                    .equatable()
                }
                .reportingHeight(of: .pinnedText)
                // What the two kinds of color say, where it stays in view over the rows.
                tintKey(option, by: { Self.pinnedMarks(option, in: $0) })
            } else {
                notSeparateText
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One line of the pinned text: a held text shows whole lines, and at least one.
    private func pinnedLineHeight(for option: QiraahDisplay) -> CGFloat {
        let size = CGFloat(shownFontSize)
        let font = UIFont(name: comparisonArabicFontName(for: option), size: size) ?? .roundedSystemFont(ofSize: size)
        return ceil(font.lineHeight + 6)
    }

    /// Compare Two's sides: the Explorer's band row, so the two screens pick their pair the same
    /// way (the app's one riwayah picker in its compact capsule, a swap between).
    private var sidesRow: some View {
        let accent = settings.accentColor.color
        return HStack(spacing: 8) {
            ArabicTextRiwayahPicker(
                selection: Binding(get: { duelTagA }, set: { duelATagRaw = $0 }),
                sideLabel: "A", compactLabel: true)

            Button {
                settings.hapticFeedback()
                let a = duelTagA, b = duelTagB
                duelATagRaw = b
                duelBTagRaw = a
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.footnote.weight(.bold))
                    .foregroundColor(accent)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(accent.opacity(0.14)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Swap the two riwayat")

            ArabicTextRiwayahPicker(
                selection: Binding(get: { duelTagB }, set: { duelBTagRaw = $0 }),
                sideLabel: "B", compactLabel: true)
        }
    }

    // MARK: The sections

    /// Every riwayah against the current one: the favorites first, then one section per qiraah.
    @ViewBuilder
    private var allSections: some View {
        // Derived ONCE per pass (Phase 10.8): `filteredOptions` resolves every riwayah's text while
        // a query is typed, and the lists below read it several times.
        let filtered = filteredOptions
        let favorites = favoriteOptions(from: filtered)
        let grouped = groupedOptions(from: filtered)

        // The words first, then the whole texts. A search is for a riwayah's row, so it steps aside.
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            sitesSection(place?.sites, tags: place?.threadTags ?? [])
            if let place { QiraatHabitSections(place: place, tags: place.comparedTags, look: look) }
        }

        if !favorites.isEmpty {
            Section(header: SectionPillHeader(title: String(localized: "FAVORITES"), count: favorites.count, icon: "star.fill",
                                              accentTitle: true,
                                              selectButton: SavedSelectButton(.riwayat, ids: favorites.map(\.tag)))) {
                ForEach(favorites) { option in
                    qiraahRow(option)
                        .picksSaved(.riwayat, id: option.tag, name: option.label.markedName)
                }
            }
        }

        ForEach(grouped, id: \.teacher) { group in
            Section(header: HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: group.teacher.markedName.localizedUppercase)
                Text(verbatim: Surah.arabicLabel(group.teacherArabic)).arabicName(.footnote)
            }) {
                ForEach(group.options) { option in
                    qiraahRow(option)
                }
            }
        }

        if filtered.isEmpty {
            Section {
                EmptyStateView("No riwayat found.", symbol: "magnifyingglass", size: .page)
            }
        }
    }

    /// Compare Two: the pair read against each other.
    @ViewBuilder
    private var duelSections: some View {
        Section {
            if let a = duelOptionA {
                duelCard(a, against: duelOptionB)
            }
            if let b = duelOptionB {
                duelCard(b, against: duelOptionA)
            }
        } footer: {
            Text(duelFooterText)
        }

        sitesSection(duel?.sites, tags: [duelTagA, duelTagB], pair: (duelTagA, duelTagB))
        if let place { QiraatHabitSections(place: place, tags: [duelTagA, duelTagB], look: look) }
    }

    /// The door to the whole-Quran view, under the rows as the Explorer keeps its own doors: this
    /// sheet compares one ayah, the explorer finds the next one worth comparing. Its footer is the
    /// one note about what the rows show.
    private var moreSection: some View {
        Section {
            // Compare Two hands its two sides over, so the walk goes on from this pair rather than
            // from the Explorer's last one (2026-11-01).
            let pair = duelMode ? (a: duelTagA, b: duelTagB) : nil
            NavigationLink(destination: LazyDestination {
                if let pair {
                    QiraatExplorerView(surah: surahNumber, ayah: ayahNumber, originTag: originTag, duelA: pair.a, duelB: pair.b)
                } else {
                    QiraatExplorerView(surah: surahNumber, ayah: ayahNumber, originTag: originTag)
                }
            }) {
                SettingsRowLabel(title: String(localized: "Qiraat Explorer"), systemImage: "arrow.left.and.right.text.vertical",
                                 subtitle: pair.map { String(localized: "Step through every place \(sideName($0.a)) and \(sideName($0.b)) part ways") }
                                    ?? String(localized: "Every place the riwayat differ, side by side"))
            }
        } header: {
            Text("MORE")
        } footer: {
            if !comparisonNote.isEmpty {
                Text(comparisonNote)
            }
        }
    }

    /// What the rows show, said once under them: how they are aligned, what the accent tint means
    /// and, with marks hidden, how many riwayat now read alike (the receipt that makes hiding them
    /// worth it). Compare Two carries its own note under the pair.
    private var comparisonNote: String {
        guard !duelMode else { return "" }
        // One sentence on the two kinds of color, over the older one on how the rows are lined up.
        var parts = [smartComparison
            ? String(localized: "Rows are aligned to the same words through Hafs; a note marks a riwayah that numbers this ayah differently or joins it with a neighbor. Words in the accent color differ from the current riwayah.")
            : String(localized: "Smart Ayah Matching is off: each row shows that riwayah's ayah under this exact number, so rows may show different words where the numbering differs.")]
        if compareHideTashkeel || compareHideDots {
            parts.append(rasmFooterText)
        } else if smartComparison, compareShowTajweed {
            parts.append(Self.tajweedNote)
        }
        return parts.joined(separator: " ")
    }

    /// What the second kind of color says.
    private static let tajweedNote = String(localized: "Where the text is the same and only the tajweed differs, the letters wear that rule's own color, lightened.")

    // MARK: What is kept

    /// All a row's words hang on.
    private var textsKey: String {
        "\(surahNumber):\(ayahNumber)|\(originTag)|\(smartComparison)|\(compareHideTashkeel)|\(compareHideDots)|\(options.count)"
    }

    /// And all their look does.
    private var contentsKey: String {
        [textsKey, place?.key ?? "", "\(tier.rawValue)", "\(compareShowTajweed)", "\(shownFontSize)", settings.accentColor.rawValue,
         quranDisplay.fontArabic, "\(duelMode)", duelTagA, duelTagB, "\(colorScheme)",
         searchText.trimmingCharacters(in: .whitespacesAndNewlines)].joined(separator: "|")
    }

    // MARK: What changes here

    /// The riwayat the place is built for: every one whose text may render, Hafs excluded (it is the
    /// reference), exactly the Explorer's set.
    private var placeTags: [String] { QiraatPlacesStore.shared.enabledTags }

    private var placeKey: String {
        "\(surahNumber):\(anchorHafsAyah)|\(tier.everyDifference)|\(placeTags.joined(separator: ","))"
    }

    /// How the pieces every door shares are set here (`QiraatReadings.swift`).
    private var look: QiraatReadingsLook {
        QiraatReadingsLook(accent: settings.accentColor.color, fontSize: shownFontSize, compared: Set(options.map(\.tag)))
    }

    /// The place built off the main thread (the Explorer's builder: the riwayat in parallel, a few
    /// milliseconds a place) and swapped in whole, so the rows under it never animate.
    @MainActor
    private func buildPlace() async {
        // Kept for the Explorer, whose door here opens on this place (`QiraatPlaceCache`).
        let surah = surahNumber, ayah = anchorHafsAyah, tags = placeTags, every = tier.everyDifference, data = quranData
        let key = QiraatPlaceCache.key(surah: surah, ayah: ayah, tags: tags, everyDifference: every)
        let built = await QiraatPlaceCache.shared.place(key) {
            await QiraatPlaceBuilder.build(surah: surah, hafsAyah: ayah, tags: tags, everyDifference: every, quranData: data)
        }
        guard !Task.isCancelled else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { place = built }
    }

    /// Compare Two's place: the words where its two sides part ways, each with their two readings, and those they only
    /// write differently. Nil until the place is built; no sites when the two read the ayah alike.
    private var duel: QiraatDuelPlace? {
        place.map { place in
            contents.kept("duel") { QiraatPlaceBuilder.duel(a: duelTagA, b: duelTagB, place: place) }
        }
    }

    private func sideName(_ tag: String) -> String { look.sideName(tag, marksBeta: false) }

    /// What the Explorer shows of this ayah, the same pieces in the same order (Abu, 2026-11-01: "incorporate
    /// qiraat explorer parts in qiraah comparison"; 2026-12-29: "no matter how I open it I still see the same
    /// thing"): which differences count, the riwayat as threads, and a card for each word. Above the rows,
    /// since it answers the sheet's question first; it folds with the arrow in its header, and the fold
    /// is remembered. `pair`: Compare Two's sides, which name the readings.
    @ViewBuilder
    private func sitesSection(_ sites: [QiraatSite]?, tags: [String], pair: (a: String, b: String)? = nil) -> some View {
        Section {
            if showSites {
                QiraatTierPicker()
                    .padding(.vertical, 4)
                if let sites, let place {
                    if sites.isEmpty {
                        QiraatAlikeNote(place: place, pair: pair, look: look,
                                        next: String(localized: "The Qiraat Explorer, under the rows, steps to the nearest ayah where one does."))
                    } else {
                        QiraatThreadsBlock(model: QiraatThreadsModel(sites: sites, words: place.hafsTokens, tags: tags, face: look.face),
                                           sites: sites, look: look) { site in
                            soughtCard = QiraatSiteCards.row(site, of: place.key)
                        }
                    }
                } else {
                    LoadingRows(spoken: "Lining up the riwayat…", symbol: "text.word.spacing", count: 3, ayahs: true)
                }
            }
        } header: {
            SectionPillHeader(title: String(localized: "WHAT CHANGES HERE"), count: sites?.count ?? 0,
                              icon: "text.word.spacing", isExpanded: $showSites,
                              countText: sites == nil ? "…" : nil)
        } footer: {
            if showSites, pair == nil, let place { QiraatNamedNote(place: place).textCase(nil) }
        }
        if showSites, let sites, let place {
            QiraatSiteCards(place: place.key, sites: sites, bySide: pair != nil, look: look)
            if tier == .marks {
                QiraatSpellingSection(place: place, spellings: pair == nil ? place.spellings : duel?.spellings ?? [],
                                      label: pair == nil ? nil : { sideName($0) }, look: look)
            }
        }
    }

    #if canImport(FoundationModels)
    /// The riwayat block of the summarize source (also the toolbar button's non-empty gate). The full
    /// gathering - tafsirs + riwayat + translations - lives in `AyahAISources`, shared by every ayah
    /// AI entry point.
    private var qiraahSummarizeSource: String {
        AyahAISources.qiraahComparisonText(surahNumber: surahNumber, ayahNumber: ayahNumber)
    }
    #endif

    /// The riwayah the sheet was OPENED from: the tapped ayah number is in THAT riwayah's own
    /// numbering, so every row is anchored through its Hafs equivalent.
    private var originTag: String { Settings.Riwayah.canonicalTag(settings.displayQiraah) }

    private var anchorHafsAyah: Int {
        QiraahComparison.hafsAnchor(surahID: surahNumber, ayahNumber: ayahNumber, tag: originTag, quranData: quranData)
    }

    /// The Hafs ayah a row's words belong to, which is what the variant clips are keyed by. The
    /// buttons were handed the sheet's own `ayahNumber`, the ORIGIN riwayah's number: opened from
    /// Warsh 2:9 (Hafs 2:10) they played Hafs 2:9 under ayah 10's words. With Smart Ayah Matching off
    /// a row shows that riwayah's ayah under the tapped number, so its own anchor applies.
    private func audioHafsAyah(for option: QiraahDisplay) -> Int {
        smartComparison
            ? anchorHafsAyah
            : QiraahComparison.hafsAnchor(surahID: surahNumber, ayahNumber: ayahNumber, tag: option.tag, quranData: quranData)
    }

    /// The receipt for Hide Tashkeel / Hide Dots: how many riwayat now read identically to the
    /// current one, because seeing the shared Uthmani rasm emerge is the whole point of the two.
    /// Part of `comparisonNote` while either is on.
    private var rasmFooterText: String {
        guard compareHideTashkeel || compareHideDots else {
            return String(localized: "Strip the vowel marks (and then the dots) to compare the bare letter skeletons. All qiraat descend from the dotless Uthmani rasm of the copies Uthman ibn Affan sent out, so most differences vanish at the skeleton level.")
        }
        guard let reference = referenceText else { return "" }
        let others = options.filter { $0.id != currentOption?.id }
        let identical = others.filter { resolvedText(for: $0)?.text == reference }.count
        let what = compareHideDots ? String(localized: "letter skeleton (rasm)") : String(localized: "lettering")
        return String(localized: "With these marks hidden, \(identical) of the \(others.count) other riwayat share this ayah's exact \(what) with the current riwayah. Rows tinted in the accent color still differ.")
    }

    /// The sheet's Hide Tashkeel / Hide Dots, applied inside `resolvedText` - the one choke point
    /// every consumer of row text goes through (rows, diff reference, duel cards, search filter) -
    /// so the diff tint and the "identical" checks always operate on exactly what is displayed.
    private func compareTransformed(_ text: String) -> String {
        var out = text
        if compareHideTashkeel { out = out.removingArabicDiacriticsAndSigns }
        if compareHideDots { out = out.removingArabicDots }
        return out
    }

    /// The same WORDS as the tapped ayah, in this riwayah - the shared resolver, so the rows here and
    /// the AI gatherer serve identical text (see `QiraahAyahResolver`). With Smart Ayah Matching off,
    /// the pre-resolver direct read instead: this riwayah's ayah under the tapped NUMBER, unaligned.
    /// Both paths resolve the FULL text (`clean: false`): the sheet's own toggles are the only
    /// cleanup applied here, so unchecking them restores tashkeel even when the reader's global
    /// Hide Tashkeel is on.
    private func resolvedText(for option: QiraahDisplay) -> ResolvedQiraahText? {
        texts.kept("shown " + option.tag) { strippedText(for: option) }
    }

    private func strippedText(for option: QiraahDisplay) -> ResolvedQiraahText? {
        guard let resolved = resolvedBase(for: option) else { return nil }
        guard compareHideTashkeel || compareHideDots else { return resolved }
        // Every field but the text carries over. The split span did not, so with a Hide toggle on
        // Warsh's two pieces of Hafs 1:7 sat under "Ayah 6 in this riwayah" (2026-10-04).
        return ResolvedQiraahText(
            text: compareTransformed(resolved.text),
            ownNumber: resolved.ownNumber,
            mergedSpan: resolved.mergedSpan,
            splitSpan: resolved.splitSpan
        )
    }

    /// The resolver's full (untransformed) text - what `resolvedText` strips its sheet toggles
    /// from, and the projection source that keeps the khilaf wash painting on stripped rows.
    private func resolvedBase(for option: QiraahDisplay) -> ResolvedQiraahText? {
        texts.kept("whole " + option.tag) { wholeText(for: option) }
    }

    private func wholeText(for option: QiraahDisplay) -> ResolvedQiraahText? {
        if smartComparison {
            return QiraahAyahResolver.resolve(
                surahNumber: surahNumber,
                ayahNumber: ayahNumber,
                anchorHafsAyah: anchorHafsAyah,
                optionTag: option.tag,
                clean: false
            )
        }
        let tag = Settings.Riwayah.canonicalTag(option.tag)
        guard let ayah = quranData.ayah(surah: surahNumber, ayah: ayahNumber),
              tag.isEmpty || ayah.existsInQiraah(tag, surahID: surahNumber) else { return nil }
        return ResolvedQiraahText(
            text: ayah.rawArabicText(surahId: surahNumber, qiraahOverride: tag),
            ownNumber: nil,
            mergedSpan: nil
        )
    }

    private func qiraahText(for option: QiraahDisplay) -> String? {
        resolvedText(for: option)?.text
    }

    /// The current riwayah's resolved text - the reference every other row is diffed against.
    private var referenceText: String? {
        currentOption.flatMap { resolvedText(for: $0)?.text }
    }

    /// Differences from the CURRENT riwayah, tinted for `preStyledSource` - nil for the current row
    /// itself and for unavailable rows (an active search term overrides it by the snippet's rule).
    ///
    /// Always on, deliberately: comparing riwayat is the whole point of this sheet, so the diff tint
    /// is never gated on a setting. Do not reintroduce a `highlightQiraahDifferences`-style check here.
    private func diffStyled(for option: QiraahDisplay, resolved: ResolvedQiraahText?) -> AttributedString? {
        guard let resolved, let current = currentOption, option.id != current.id,
              let reference = referenceText, reference != resolved.text else { return nil }
        if let letters = letterDiffStyled(for: option, resolved: resolved, against: current) { return letters }
        return QiraahComparison.diffAttributed(
            text: resolved.text,
            reference: reference,
            baseColor: .primary,
            diffColor: settings.accentColor.color
        )
    }

    /// The letter-level tint for Hafs beside a letter-level riwayah (`QiraatLetterDiff`, Warsh first),
    /// in either direction; nil for every other pair, which keeps the whole-word tint.
    /// Hafs's side: the print's khilaf letters carried over to their Hafs counterparts, in the accent.
    /// The riwayah's side: its own print letters, which `khilafOverlaid` draws in the print's magenta
    /// while the sheet's tajweed is on, and the accent takes over when it is off.
    private func letterDiffStyled(for option: QiraahDisplay, resolved: ResolvedQiraahText,
                                  against other: QiraahDisplay) -> AttributedString? {
        let optionTag = Settings.Riwayah.canonicalTag(option.tag)
        let otherTag = Settings.Riwayah.canonicalTag(other.tag)
        let accent = settings.accentColor.color
        if optionTag.isEmpty, QiraatLetterDiff.isLetterLevel(tag: otherTag) {
            guard let fullHafs = resolvedBase(for: option)?.text,
                  let otherBase = resolvedBase(for: other) else { return nil }
            let ranges = QiraatLetterDiff.hafsLetterRanges(
                hafsText: fullHafs, tag: otherTag, surah: surahNumber,
                ownAyah: otherBase.ownNumber ?? ayahNumber, splitSpan: otherBase.splitSpan
            ) ?? []
            return QiraatLetterDiff.attributed(fullText: fullHafs, ranges: ranges, displayText: resolved.text,
                                               base: .primary, tint: accent)
        }
        if otherTag.isEmpty, QiraatLetterDiff.isLetterLevel(tag: optionTag) {
            var plain = AttributedString(resolved.text)
            plain.foregroundColor = .primary
            return compareShowTajweed ? plain : (khilafLayer(plain, option: option, resolved: resolved, tint: accent) ?? plain)
        }
        return nil
    }

    private func numberNote(_ resolved: ResolvedQiraahText) -> String? {
        QiraahAyahResolver.numberNote(resolved)
    }

    /// The row's coloring: the accent diff tint (vs the current riwayah) with the print's KHILAF
    /// wash layered on top. In comparison every other tajweed rule stays off - the sheet is about
    /// what differs, so only khilaf_word/khilaf_harf paint, always on regardless of the tajweed
    /// toggle, and the khilaf magenta wins where both would color a word.
    private func rowStyled(for option: QiraahDisplay, resolved: ResolvedQiraahText?) -> AttributedString? {
        guard let resolved else { return nil }
        if let current = currentOption, option.id != current.id,
           let marked = marked(option, resolved: resolved, by: { QiraatPairMarks.marks(Self.tag(current), Self.tag(option), in: $0).b }) {
            return marked
        }
        return khilafOverlaid(diffStyled(for: option, resolved: resolved), option: option, resolved: resolved)
    }

    /// The riwayah every row is held against wears the letters any of them reads another way (Abu, 2026-12-30: "you
    /// only highlight one, highlight both").
    private func pinnedStyled(_ option: QiraahDisplay) -> AttributedString? {
        guard let resolved = resolvedText(for: option) else { return nil }
        return marked(option, resolved: resolved, by: { Self.pinnedMarks(option, in: $0) }) ?? rowStyled(for: option, resolved: resolved)
    }

    private static func pinnedMarks(_ option: QiraahDisplay, in place: QiraatPlace) -> QiraatTint.Spec {
        let tag = tag(option)
        return QiraatPairMarks.all(tag, against: place.comparedTags.filter { $0 != tag }, in: place)
    }

    /// The Explorer's key under a text that marks a rule of tajweed.
    @ViewBuilder
    private func tintKey(_ option: QiraahDisplay, by marks: (QiraatPlace) -> QiraatTint.Spec) -> some View {
        if let resolved = resolvedText(for: option), let worn = worn(option, resolved: resolved, by: marks) {
            QiraatTintKey(spec: worn.spec, accent: settings.accentColor.color)
        }
    }

    private static func tag(_ option: QiraahDisplay) -> String { Settings.Riwayah.canonicalTag(option.tag) }

    /// The row's text with what `marks` says of it: the letters that differ in the accent, and, with the sheet's
    /// tajweed on, those only a rule of tajweed changes in the rule's color. It is the Explorer's own reading of the
    /// place, so the cards above and the rows say the same. Nil where the row shows other words than the place has
    /// (Hide Tashkeel, Smart Matching off, an ayah another count divides), or while the place is on its way.
    private func marked(_ option: QiraahDisplay, resolved: ResolvedQiraahText,
                        by marks: (QiraatPlace) -> QiraatTint.Spec) -> AttributedString? {
        worn(option, resolved: resolved, by: marks).map {
            QiraatTint.attributed($0.text, tokens: $0.tokens, spec: $0.spec, base: .primary, tint: settings.accentColor.color)
        }
    }

    private func worn(_ option: QiraahDisplay, resolved: ResolvedQiraahText,
                      by marks: (QiraatPlace) -> QiraatTint.Spec) -> (text: String, tokens: [QiraatWordDiff.Token], spec: QiraatTint.Spec)? {
        guard !compareHideTashkeel, !compareHideDots, let place else { return nil }
        let tag = Self.tag(option)
        guard let shown = tag.isEmpty ? (place.hafsText, place.hafsTokens)
                : place.side(tag)?.change.map({ ($0.riwayahText, $0.diff.riwayah) }), shown.0 == resolved.text else { return nil }
        var spec = marks(place)
        if !compareShowTajweed { spec.rules = [] }
        if tier == .marks { spec.spelled = (duelMode ? duel?.spelled[tag] : place.spelled[tag]) ?? [] }
        return (shown.0, shown.1, spec)
    }

    /// Layers the print's KHILAF wash onto a diff-tinted base (or a plain-primary base) - shared by
    /// the current-vs-all rows and the Head-to-Head cards, so both color khilaf identically.
    /// Stands down entirely while the sheet's Show Tajweed toggle is off.
    private func khilafOverlaid(_ diff: AttributedString?, option: QiraahDisplay, resolved: ResolvedQiraahText) -> AttributedString? {
        guard compareShowTajweed else { return diff }
        return khilafLayer(diff, option: option, resolved: resolved, tint: nil)
    }

    /// The print's khilaf runs over `diff` (or a plain base), in the print's own color or all in `tint`.
    private func khilafLayer(_ diff: AttributedString?, option: QiraahDisplay, resolved: ResolvedQiraahText,
                             tint: Color?) -> AttributedString? {
        let tag = Settings.Riwayah.canonicalTag(option.tag)
        guard !tag.isEmpty else { return diff }
        let allRules = Set(QiraahTajweedStore.shared.legend(for: tag).map(\.key))
        let hidden = allRules.subtracting(["khilaf_word", "khilaf_harf"])
        guard let khilaf = khilafPainted(tag: tag, option: option, resolved: resolved, hidden: hidden) else { return diff }

        // Overlay the khilaf runs onto the diff-tinted base (or a plain-primary base). Both strings
        // are built over `resolved.text`, so UTF-16 offsets transfer exactly.
        var merged = diff ?? {
            var plain = AttributedString(resolved.text)
            plain.foregroundColor = .primary
            return plain
        }()
        let khilafNS = NSAttributedString(khilaf)
        guard khilafNS.string == resolved.text else { return diff }
        khilafNS.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: khilafNS.length)) { value, nsRange, _ in
            guard let color = value as? UIColor, color != .label,
                  let range = Range(nsRange, in: resolved.text) else { return }
            merged.paint(range, of: resolved.text, tint ?? Color(color))
        }
        return merged
    }

    /// The store's paint of the riwayah's resolved text with only the khilaf rules showing. With the
    /// sheet's Hide Tashkeel / Hide Dots on, `resolved.text` is the stripped skeleton; the full text
    /// lets the store paint the real print and project the runs onto it. A Hafs ayah this riwayah
    /// divides (`resolved.splitSpan`) is painted piece by piece and joined the way the resolver joined
    /// its text: laying the first piece's rules over both left the second piece plain (Hisham's
    /// يُكَذِّبُونَ, the rest of Hafs 2:10 in the Shami count, 2026-11-02).
    private func khilafPainted(tag: String, option: QiraahDisplay, resolved: ResolvedQiraahText,
                               hidden: Set<String>) -> AttributedString? {
        let store = QiraahTajweedStore.shared
        let stripped = compareHideTashkeel || compareHideDots
        guard let span = resolved.splitSpan else {
            return store.attributedText(tag: tag, surah: surahNumber, ayah: resolved.ownNumber ?? ayahNumber,
                                        displayText: resolved.text, hiddenRules: hidden,
                                        fullText: stripped ? resolvedBase(for: option)?.text : nil)
        }
        let joined = NSMutableAttributedString()
        var painted = false
        for piece in span {
            guard let ayah = quranData.ayah(surah: surahNumber, ayah: piece) else { return nil }
            let full = ayah.rawArabicText(surahId: surahNumber, qiraahOverride: tag)
            let display = stripped ? compareTransformed(full) : full
            if joined.length > 0 { joined.append(NSAttributedString(string: " ")) }
            if let part = store.attributedText(tag: tag, surah: surahNumber, ayah: piece, displayText: display,
                                               hiddenRules: hidden, fullText: stripped ? full : nil) {
                joined.append(NSAttributedString(part))
                painted = true
            } else {
                joined.append(NSAttributedString(string: display))
            }
        }
        return painted ? AttributedString(joined) : nil
    }

    // MARK: - Head-to-Head (compare exactly two riwayat)

    /// The two sides as tags, Hafs being "".
    private var duelTagA: String { QiraatPair.a(duelATagRaw, enabled: placeTags) }
    private var duelTagB: String { QiraatPair.b(duelBTagRaw, a: duelTagA, enabled: placeTags) }

    private var duelOptionA: QiraahDisplay? { options.first { $0.tag == duelTagA } }
    private var duelOptionB: QiraahDisplay? { options.first { $0.tag == duelTagB } }

    private var duelTextsIdentical: Bool {
        guard let a = duelOptionA, let b = duelOptionB,
              let aText = qiraahText(for: a), let bText = qiraahText(for: b) else { return false }
        // Under the shared spelling key, not byte for byte: Hafs's text alone keeps the silent
        // letter ring (U+0652), so Hafs against a riwayah that reads the ayah alike never said so.
        return QiraahSpelling.key(aText) == QiraahSpelling.key(bText)
    }

    /// The caption under the two picked riwayat. Two riwayat agreeing on ONE ayah is ordinary and the
    /// generic line covers it; two riwayat that agree on EVERY ayah is a fact about the transmission,
    /// and saying so is the difference between the sheet looking broken and the sheet teaching
    /// something. See `QiraatProfiles.sharedTextRiwayat`.
    private var duelFooterText: String {
        if let a = duelOptionA?.tag, let b = duelOptionB?.tag,
           QiraatProfiles.shareOneText(a, b) {
            return QiraatProfiles.sharedTextExplanation
        }
        return duelTextsIdentical
            ? String(localized: "These two riwayat read this ayah with identical wording.")
            : String(localized: "Pick any two riwayat and read them directly against each other. Words tinted in the accent color differ between the two.")
    }

    /// One side of the duel: the riwayah's aligned text, diffed against the OTHER side (not against
    /// the current riwayah), with its khilaf wash layered on top - the same styling stack as the rows.
    private func duelCard(_ option: QiraahDisplay, against other: QiraahDisplay?) -> some View {
        let resolved = resolvedText(for: option)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                QiraatTextHeading(tag: option.tag, accent: settings.accentColor.color)

                Spacer()

                if resolved == nil {
                    Text("Unavailable")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            if let resolved, let note = numberNote(resolved) {
                Text(note)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if let resolved {
                ComparisonArabic(text: contents.kept("duel " + option.tag) {
                    arabicString(resolved.text, styled: duelStyled(for: option, resolved: resolved, against: other),
                                 option: option, highlightsSearch: false)
                }, width: noteRowWidth)
                .equatable()
            } else {
                notSeparateText
            }

            if let other, other.id != option.id {
                tintKey(option, by: { QiraatPairMarks.marks(Self.tag(option), Self.tag(other), in: $0).a })
            }
        }
        .padding(.vertical, 4)
        .opacity(resolved == nil ? 0.55 : 1)
    }

    private func duelStyled(for option: QiraahDisplay, resolved: ResolvedQiraahText, against other: QiraahDisplay?) -> AttributedString? {
        if let other, other.id != option.id,
           let marked = marked(option, resolved: resolved, by: { QiraatPairMarks.marks(Self.tag(option), Self.tag(other), in: $0).a }) {
            return marked
        }
        var diff: AttributedString?
        if let other, other.id != option.id,
           let reference = qiraahText(for: other), reference != resolved.text {
            diff = letterDiffStyled(for: option, resolved: resolved, against: other)
                ?? QiraahComparison.diffAttributed(
                text: resolved.text,
                reference: reference,
                baseColor: .primary,
                diffColor: settings.accentColor.color
            )
        }
        return khilafOverlaid(diff, option: option, resolved: resolved)
    }

    private func comparisonArabicFontName(for option: QiraahDisplay) -> String {
        settings.quranArabicFontName(for: option.tag)
    }

    // MARK: Selectable Arabic

    /// The row's text with its colouring carried over: the diff accent and the khilaf wash from
    /// `styled`, or, while a query is typed into the rows' search, the plain text with the query's
    /// matches in the accent (`HighlightedSnippet`'s rule, which this replaced: a match outranks the
    /// tajweed). The face and size are the rows' own; a Basic face draws in the rounded system font.
    private func arabicString(_ text: String, styled: AttributedString?, option: QiraahDisplay,
                              highlightsSearch: Bool) -> NSAttributedString {
        let fontName = comparisonArabicFontName(for: option)
        let size = CGFloat(shownFontSize)
        let font = fontName == Settings.systemArabicFontName
            ? UIFont.roundedSystemFont(ofSize: size)
            : (UIFont(name: fontName, size: size) ?? .roundedSystemFont(ofSize: size))
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .right
        paragraph.baseWritingDirection = .rightToLeft
        paragraph.lineSpacing = 6
        let result = NSMutableAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: UIColor.label,
            .paragraphStyle: paragraph,
        ])

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if highlightsSearch, !query.isEmpty {
            let accent = UIColor(settings.accentColor.color)
            let whole = text as NSString
            var remaining = NSRange(location: 0, length: whole.length)
            while remaining.length > 0 {
                let found = whole.range(of: query, options: .caseInsensitive, range: remaining)
                guard found.location != NSNotFound, found.length > 0 else { break }
                result.addAttribute(.foregroundColor, value: accent, range: found)
                let next = found.location + found.length
                remaining = NSRange(location: next, length: whole.length - next)
            }
        } else if let styled, String(styled.characters) == text {
            for run in styled.runs {
                guard let color = run.foregroundColor, color != .primary else { continue }
                result.addAttribute(.foregroundColor, value: UIColor(color), range: NSRange(run.range, in: styled))
            }
        }
        return result
    }

    /// The line a row shows when the riwayah does not number these words as an ayah of its own: a
    /// note in the interface's own type, where it used to take the Arabic face at the slider's size.
    private var notSeparateText: some View { ComparisonNotSeparate() }

    /// The sheet's link (it opens this ayah's Qiraah Comparison in the app) and the riwayat on
    /// screen as text, each under its name.
    private var pageShare: PageShare {
        let link = AppLink.qiraah(surah: surahNumber,
                                  ayah: QiraahComparison.hafsSpan(forReader: ayahNumber, surahID: surahNumber).lowerBound)
        let title = ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber)
        return PageShare(link: link, title: String(localized: "Qiraah Comparison of \(title)"), sheetTitle: String(localized: "Share Comparison"), text: {
            let rows = filteredOptions.compactMap { option -> String? in
                guard let text = resolvedText(for: option)?.text, !text.isEmpty else { return nil }
                return "\(option.shownLabel)\n\(text)"
            }
            guard !rows.isEmpty else { return nil }
            return rows.joined(separator: "\n\n")
        })
    }

    private func qiraahRow(_ option: QiraahDisplay) -> some View {
        let resolved = resolvedText(for: option)
        return ComparisonRow(
            option: option,
            arabic: resolved.map { resolved in
                contents.kept("row " + option.tag) {
                    arabicString(resolved.text, styled: rowStyled(for: option, resolved: resolved), option: option, highlightsSearch: true)
                }
            },
            // The smart-alignment receipt: when this riwayah numbers the ayah differently (or joins
            // it with a neighbor), say so plainly - the words below are still the SAME ayah.
            note: resolved.flatMap(numberNote),
            // Scanning the rows, one of them matches the current riwayah word for word in every
            // ayah. Name the reason on the row where it is noticed.
            sameTextAs: QiraatProfiles.shareOneText(option.tag, originTag) ? QiraatProfiles.shortName(of: originTag).localizedDisplay : nil,
            query: searchText.trimmingCharacters(in: .whitespacesAndNewlines),
            isFavorite: settings.isQiraahFavorite(tag: option.tag),
            accent: settings.accentColor.color,
            surah: surahNumber,
            audioAyah: resolved != nil && QiraatVariantAudioStore.isBundled
                ? texts.kept("audio " + option.tag) { audioHafsAyah(for: option) } : nil,
            width: noteRowWidth)
        .equatable()
    }
}

// MARK: - The rows

/// What the sheet shows, worked out once and kept until its key changes. The rows' texts are lined up through Hafs,
/// marked letter by letter and set in their prints' faces; done again at every pass of the sheet, and for each row that
/// came on screen, that was the lag of a scroll (Abu, 2027-01-01: "crazy lag and weirdness when scrolling").
@MainActor
final class ComparisonContents {
    private var key: String?
    private var kept: [String: Any] = [:]

    func open(_ key: String) {
        guard key != self.key else { return }
        self.key = key
        kept = [:]
    }

    func kept<Value>(_ name: String, _ make: () -> Value) -> Value {
        // Looked up, then cast: cast in one step, a name not kept yet reads as a kept nil where `Value` is an optional.
        if let stored = kept[name], let value = stored as? Value { return value }
        let value = make()
        kept[name] = value
        return value
    }
}

/// A riwayah's Arabic in the read-only text view the Select Text sheet uses, so any run of it can
/// be drag-selected and copied (Abu, 2026-10-31: "select text" in Qiraah Comparison). The rows were
/// `Text` with `.textSelection(.enabled)`, which inside a List offers only Copy of the whole block.
private struct ComparisonArabic: View, Equatable {
    let text: NSAttributedString
    /// Told how wide the text stands.
    var width: ((CGFloat) -> Void)? = nil

    static func == (a: Self, b: Self) -> Bool { a.text === b.text }

    var body: some View {
        SelectableTextView(attributed: text)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
            .environment(\.layoutDirection, .leftToRight)
            .reportingWidth { width?($0) }
    }
}

/// The line a row shows when the riwayah does not number these words as an ayah of its own: a
/// note in the interface's own type, where it used to take the Arabic face at the slider's size.
private struct ComparisonNotSeparate: View {
    var body: some View {
        Text("This ayah is not separate in this riwayah.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One riwayah of the list, drawn again only when something on it has changed.
private struct ComparisonRow: View, Equatable {
    let option: AyahQiraahComparisonSheet.QiraahDisplay
    /// Nil where the riwayah has no such ayah.
    let arabic: NSAttributedString?
    let note: String?
    let sameTextAs: String?
    let query: String
    let isFavorite: Bool
    let accent: Color
    let surah: Int
    /// The Hafs ayah whose clips say the difference aloud; nil where there are none.
    let audioAyah: Int?
    let width: (CGFloat) -> Void

    static func == (a: Self, b: Self) -> Bool {
        a.arabic === b.arabic && a.option == b.option && a.note == b.note && a.sameTextAs == b.sameTextAs && a.query == b.query
            && a.isFavorite == b.isFavorite && a.surah == b.surah && a.audioAyah == b.audioAyah
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                if query.isEmpty {
                    QiraatTextHeading(tag: option.tag, accent: accent)
                } else {
                    // Found by what was typed: his name, with the part that matches marked.
                    HStack {
                        HighlightedSnippet(source: option.shownLabel, term: query, font: .subheadline.weight(.semibold),
                                           accent: accent, fg: .primary)
                        if option.showsCaption {
                            HighlightedSnippet(source: option.arabicCaption, term: query, font: .caption, accent: accent, fg: accent)
                        }
                        if option.beta { BetaBadge() }
                    }
                }

                Spacer()

                Button(action: toggleFavorite) {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFavorite ? "Unfavorite Riwayah" : "Favorite Riwayah")

                if arabic == nil {
                    Text("Unavailable")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            if let note { caption(Text(note)) }
            if let sameTextAs {
                caption(Text("Same transmitted text as \(sameTextAs): al-Durrah reports no difference between the two narrators."))
            }

            if let arabic {
                ComparisonArabic(text: arabic, width: width)
            } else {
                ComparisonNotSeparate()
            }

            // Hearing the difference: the same reciter, both readings, where a pair exists.
            if let audioAyah {
                QiraatVariantAudioButtons(tag: option.tag, surah: surah, ayah: audioAyah)
            }
        }
        .padding(.vertical, 4)
        .opacity(arabic == nil ? 0.55 : 1)
    }

    private func caption(_ text: Text) -> some View {
        text
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    private func toggleFavorite() {
        let settings = Settings.shared
        settings.hapticFeedback()
        // Asked first, like every other favorite (2026-12-26).
        if settings.isQiraahFavorite(tag: option.tag) {
            RemovalConfirmation.present(
                title: String(localized: "Remove from favorites?"),
                message: option.shownLabel,
                confirmTitle: String(localized: "Remove from Favorites")
            ) { settings.toggleQiraahFavorite(tag: option.tag) }
        } else {
            withAnimation(.easeInOut) {
                settings.toggleQiraahFavorite(tag: option.tag)
            }
        }
    }
}

/// The parts of the Qiraah Comparison sheet whose heights limit its pinned text.
private enum ComparisonSheetPart: Hashable {
    /// Everything under the title bar (`measuredContent`, not a preference).
    case sheet
    /// The text size slider and the search bar.
    case bottomBars
    /// The pinned band: the mode switch, the riwayah's name and its text.
    case band
    /// The pinned text as shown (held or not).
    case pinnedText
}

private struct ComparisonSheetPartsKey: PreferenceKey {
    static var defaultValue: [ComparisonSheetPart: CGFloat] = [:]
    static func reduce(value: inout [ComparisonSheetPart: CGFloat], nextValue: () -> [ComparisonSheetPart: CGFloat]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Content at its own height up to `maxHeight`, and past it held and scrolled inside. Held, it
/// shows whole `step`s (lines of text, at least one), never a line cut through the middle, with the
/// top of the next one fading out under them to say there is more; its scroll bar flashes as it
/// appears (iOS 17 and later). A nil limit holds nothing. Only an overflowing text is put in a
/// scroll view, so a short one never bounces.
private struct HeightCappedScroll<Content: View>: View {
    let maxHeight: CGFloat?
    let step: CGFloat
    let content: Content
    @State private var naturalHeight: CGFloat = 0

    /// The fade at the held text's foot, and the room under its last line so that line clears it.
    private static var fade: CGFloat { 14 }

    init(maxHeight: CGFloat?, step: CGFloat, @ViewBuilder content: () -> Content) {
        self.maxHeight = maxHeight
        self.step = max(1, step)
        self.content = content()
    }

    var body: some View {
        Group {
            if let maxHeight, naturalHeight > maxHeight + 0.5 {
                ScrollView(.vertical) {
                    measured
                        .padding(.bottom, Self.fade)
                }
                // Whole lines, and under them the fade, which falls on the top of the next line.
                .frame(height: max(1, (maxHeight / step).rounded(.down)) * step + Self.fade)
                .mask(
                    VStack(spacing: 0) {
                        Color.black
                        LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                            .frame(height: Self.fade)
                    }
                )
                .flashingScrollIndicatorsOnAppear()
            } else {
                measured
            }
        }
        .onPreferenceChange(NaturalHeightKey.self) { height in
            if let height, abs(height - naturalHeight) > 0.5 { naturalHeight = height }
        }
    }

    /// The content reporting its own height, which is its natural one in both branches: the band
    /// lays it out whole, and a scroll view offers it all the height it wants.
    private var measured: some View {
        content.background(GeometryReader { geometry in
            Color.clear.preference(key: NaturalHeightKey.self, value: geometry.size.height)
        })
    }
}

/// `HeightCappedScroll`'s content height (a generic view cannot hold the key's static value).
private struct NaturalHeightKey: PreferenceKey {
    static var defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        value = value ?? nextValue()
    }
}

private extension View {
    /// Reports this view's height as `part` of the Qiraah Comparison sheet.
    func reportingHeight(of part: ComparisonSheetPart) -> some View {
        background(GeometryReader { geometry in
            Color.clear.preference(key: ComparisonSheetPartsKey.self, value: [part: geometry.size.height])
        })
    }

    @ViewBuilder
    func flashingScrollIndicatorsOnAppear() -> some View {
        if #available(iOS 17.0, *) {
            scrollIndicatorsFlash(onAppear: true)
        } else {
            self
        }
    }

    /// Reports this view's width, and only when it changes: not its place, which a scroll moves every frame.
    func reportingWidth(_ report: @escaping (CGFloat) -> Void) -> some View {
        onGeometryChange(for: CGFloat.self) { $0.size.width.rounded() } action: { report($0) }
    }
}

private struct EnglishEdition: Identifiable {
    let id: String
    let name: String
}

private let inAppEnglishComparisonEditions: [EnglishEdition] = [
    EnglishEdition(id: "inapp.saheeh", name: "Saheeh International"),
    EnglishEdition(id: "inapp.mustafa", name: "Clear Quran (Mustafa Khattab)")
]

private let englishComparisonEditions: [EnglishEdition] = [
    EnglishEdition(id: "en.ahmedali", name: "Ahmed Ali"),
    EnglishEdition(id: "en.ahmedraza", name: "Ahmed Raza Khan"),
    EnglishEdition(id: "en.arberry", name: "A. J. Arberry"),
    EnglishEdition(id: "en.asad", name: "Muhammad Asad"),
    EnglishEdition(id: "en.daryabadi", name: "Abdul Majid Daryabadi"),
    EnglishEdition(id: "en.hilali", name: "Hilali & Khan"),
    EnglishEdition(id: "en.pickthall", name: "Pickthall"),
    EnglishEdition(id: "en.qaribullah", name: "Qaribullah & Darwish"),
    EnglishEdition(id: "en.sarwar", name: "Muhammad Sarwar"),
    EnglishEdition(id: "en.yusufali", name: "Yusuf Ali"),
    EnglishEdition(id: "en.maududi", name: "Abul Ala Maududi"),
    EnglishEdition(id: "en.shakir", name: "Shakir"),
    EnglishEdition(id: "en.itani", name: "Clear Quran (Talal Itani)"),
    EnglishEdition(id: "en.mubarakpuri", name: "Mubarakpuri"),
    EnglishEdition(id: "en.qarai", name: "Qarai"),
    EnglishEdition(id: "en.wahiduddin", name: "Wahiduddin Khan")
]

private struct AyahEditionResponse: Decodable {
    let data: [AyahEditionData]
}

private struct AyahEditionData: Decodable {
    let text: String
    let edition: AyahEditionMetadata
}

private struct AyahEditionMetadata: Decodable {
    let identifier: String
    let englishName: String?
}

@MainActor
private final class EnglishComparisonViewModel: ObservableObject {
    @Published private(set) var translations: [String: String] = [:]
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    /// The ayah on the sheet, and every ayah it has fetched while open: stepping back to one is instant.
    private var reference = ""
    private var loaded: [String: [String: String]] = [:]

    /// True for the errors a torn-down SwiftUI task produces - never worth showing to the reader.
    /// (Lived on the tafsir view model until tafsir moved to bundled packs and stopped fetching.)
    static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        return (error as NSError).code == NSURLErrorCancelled
    }

    func load(surah: Int, ayah: Int) async {
        let reference = "\(surah):\(ayah)"
        guard self.reference != reference || translations.isEmpty else { return }
        let stepped = !self.reference.isEmpty && self.reference != reference
        self.reference = reference
        errorMessage = nil
        translations = loaded[reference] ?? [:]
        isLoading = translations.isEmpty
        guard isLoading else { return }
        // Stepping through several ayahs asks for the one it stops on.
        if stepped {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard self.reference == reference else { return }
        }

        do {
            let editions = englishComparisonEditions.map(\.id).joined(separator: ",")
            guard let url = URL(string: "https://api.alquran.cloud/v1/ayah/\(reference)/editions/\(editions)") else {
                throw URLError(.badURL)
            }

            // Same insulation as the tafsir sheet: the page reader tears down its hosting view mid-flight,
            // and without the wrapper the resulting task cancellation killed the fetch with "Cancelled".
            let (data, response) = try await Task { try await URLSession.shared.data(from: url) }.value
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }

            let decoded = try JSONDecoder().decode(AyahEditionResponse.self, from: data)
            // Server data: a repeated edition must not trap (the first one wins).
            let found = Dictionary(decoded.data.map { ($0.edition.identifier, $0.text) }, uniquingKeysWith: { first, _ in first })
            loaded[reference] = found
            guard self.reference == reference else { return }
            translations = found
        } catch {
            guard self.reference == reference else { return }
            if !Self.isCancellation(error) {
                errorMessage = error.localizedDescription
            }
        }

        isLoading = false
    }
}

/// Numbered by HAFS, whatever riwayah the reader shows: the app offers this sheet under Hafs
/// only, and a shared link, the one other way in, carries Hafs's number. So its Arabic is Hafs's
/// (`qiraahOverride: ""`): read in the displayed riwayah, a link opened under Warsh set Warsh's
/// ayah of that number over the English of another verse (2026-12-25).
struct AyahEnglishComparisonSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject var quranData = QuranData.shared
    @Environment(\.dismiss) private var dismiss

    /// The ayah on the sheet: the one it was opened on, until the arrows at the bottom move it.
    @State private var ayahPlace: AyahStep.Place
    private var surahNumber: Int { ayahPlace.surah }
    private var ayahNumber: Int { ayahPlace.ayah }
    /// Pushed inside another sheet's stack (the tafsir sheet's comparison doors, Abu, 2026-10-22)
    /// rather than presented as a sheet of its own: no container of its own, no X.
    private let embedded: Bool

    @StateObject private var viewModel = EnglishComparisonViewModel()
    @State private var searchText = ""
    @State private var showSummarize = false

    init(surahNumber: Int, ayahNumber: Int, embedded: Bool = false) {
        _ayahPlace = State(initialValue: AyahStep.Place(surah: surahNumber, ayah: ayahNumber))
        self.embedded = embedded
    }

    private var loadKey: String {
        "\(surahNumber):\(ayahNumber)"
    }

    /// "Ayah 30 of 286": how far through the surah the arrows have got.
    private var stepLabel: String {
        let count = quranData.surah(surahNumber)?.numberOfAyahs(for: nil) ?? ayahNumber
        return String(localized: "Ayah \(ayahNumber) of \(count)")
    }

    private var filteredInAppEditions: [EnglishEdition] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = inAppEnglishComparisonEditions.sorted { lhs, rhs in
            let lhsFavorite = settings.isEnglishTranslationFavorite(id: lhs.id)
            let rhsFavorite = settings.isEnglishTranslationFavorite(id: rhs.id)
            if lhsFavorite != rhsFavorite { return lhsFavorite }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        guard !query.isEmpty else { return sorted }

        let plain = query.foldingLatinDiacritics
        return sorted.filter { edition in
            edition.name.localizedStandardContains(plain) ||
            inAppTranslationText(for: edition.id).localizedStandardContains(plain)
        }
    }

    private var filteredOnlineEditions: [EnglishEdition] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let sorted = englishComparisonEditions.sorted { lhs, rhs in
            let lhsFavorite = settings.isEnglishTranslationFavorite(id: lhs.id)
            let rhsFavorite = settings.isEnglishTranslationFavorite(id: rhs.id)
            if lhsFavorite != rhsFavorite { return lhsFavorite }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        guard !query.isEmpty else { return sorted }

        let plain = query.foldingLatinDiacritics
        return sorted.filter { edition in
            edition.name.localizedStandardContains(plain) ||
            (viewModel.translations[edition.id]?.localizedStandardContains(plain) ?? false)
        }
    }

    private var shouldShowQuranText: Bool {
        guard quranData.ayah(surah: surahNumber, ayah: ayahNumber) != nil else {
            return false
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }

        guard let ayah = quranData.ayah(surah: surahNumber, ayah: ayahNumber) else { return false }
        let arabic = ayah.displayArabicText(surahId: surahNumber, clean: settings.cleanArabicText, qiraahOverride: "")
        let plain = query.foldingLatinDiacritics
        return "Transliteration".localizedStandardContains(plain) ||
            arabic.localizedCaseInsensitiveContains(query) ||
            settings.transliterationSearchLanes(ayah.textTransliteration).contains(settings.cleanSearch(plain, whitespace: true))
    }

    // The translation the reader is currently displaying - pinned above the list so every row can be
    // compared against it without scrolling back up. When both in-app translations are shown in the
    // reader, Saheeh International stands in as "current".
    // A translation in another language is the reader's own choice, so it is the current one while it is on.
    private var currentTranslationName: String {
        quranData.ayah(surah: surahNumber, ayah: ayahNumber).map { settings.oneMeaning(of: $0, surah: surahNumber).name } ?? ""
    }

    private var currentTranslationText: String? {
        guard let ayah = quranData.ayah(surah: surahNumber, ayah: ayahNumber) else { return nil }
        return settings.oneMeaning(of: ayah, surah: surahNumber).text
    }

    var body: some View {
        if embedded {
            comparisonContent
        } else {
            SheetNavigationContainer { comparisonContent }
        }
    }

    /// The sheet's content below its container (indented as the container's closure it was).
    private var comparisonContent: some View {
            // The pinned "current translation" strip rides as a safe-area inset on the List rather
            // than a VStack above it - the exact structure (and reason) of the riwayah comparison's
            // header: with a VStack, the half-height (.medium) sheet detent laid the header out as a
            // blank gap, and the "Saheeh International / CURRENT" strip only appeared once the sheet
            // was dragged to full height.
            comparisonList
            .safeAreaInset(edge: .top, spacing: 0) {
                if let currentTranslationText {
                    VStack(spacing: 0) {
                        currentTranslationHeader(text: currentTranslationText)

                        Divider()
                    }
                    .background(.ultraThinMaterial)
                }
            }
            .navigationTitle(ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber))
            .sheetSubtitle(embedded ? nil : String(localized: "Translation Comparison"), under: ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbarIf(!embedded)
            // Same rule as the riwayah comparison: the list washes itself, this covers the header.
            .accentWashedBackground()
            .task(id: loadKey) {
                await viewModel.load(surah: surahNumber, ayah: ayahNumber)
            }
            // On-device AI: summarize how the translations of this ayah compare, then chat about it -
            // grounded only on the texts below. Hidden when Apple Intelligence is unavailable.
            .pageBar(share: pageShare)
            #if canImport(FoundationModels)
            .pageBarSummarize(OnDeviceAsk.isAvailable && !summarizeSourceText.isEmpty ? { showSummarize = true } : nil)
            .sheet(isPresented: $showSummarize) {
                SummarizeSheet(
                    title: "\(AyahAISources.combinedTitlePrefix) of \(ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber, english: true))",
                    displayTitle: AyahAISources.combinedDisplayTitle(of: ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber)),
                    sourceText: "",
                    multiSource: true,
                    gatherSource: {
                        // Every ayah ask reads all three families - translations first here, since
                        // that is what this sheet is about. The already-loaded online editions are
                        // reused; a fetch only runs if the sheet's own load hasn't landed yet.
                        // Already Hafs's number (see the note on the type).
                        let anchor = ayahNumber
                        let online = viewModel.translations.isEmpty
                            ? await AyahAISources.fetchOnlineTranslations(surahNumber: surahNumber, hafsAyah: anchor)
                            : viewModel.translations
                        return OnDeviceAsk.combinedSource(
                            AyahAISources.combinedSections(
                                surahNumber: surahNumber,
                                ayahNumber: ayahNumber,
                                emphasis: .translations,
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

    /// Everything the sheet is showing, as one labeled text for the summarizer: the in-app
    /// translations plus whichever online editions have loaded.
    private var summarizeSourceText: String {
        guard let ayah = quranData.ayah(surah: surahNumber, ayah: ayahNumber) else { return "" }

        var lines: [String] = []
        for edition in inAppEnglishComparisonEditions {
            let text = inAppTranslationText(for: edition.id, ayah: ayah)
            if !text.isEmpty {
                lines.append("\(edition.name): \(text)")
            }
        }
        for edition in englishComparisonEditions {
            if let text = viewModel.translations[edition.id], !text.isEmpty {
                lines.append("\(edition.name): \(text)")
            }
        }
        return lines.joined(separator: "\n\n")
    }

    private func currentTranslationHeader(text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(currentTranslationName)
                    .font(.subheadline.weight(.semibold))

                Spacer()

                Text("CURRENT")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            SelectableProse(text: text, textStyle: .subheadline)
                .contentDirection(of: text)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }

    private var comparisonList: some View {
        List {
            Group {
                // The same prominent "online" card the tafsir sheet uses, so every online-backed sheet
                // discloses its source identically.
                Section {
                    OnlineNoticeCard(text: String(localized: "Compare this ayah across several English Qur'an translations. The online translations are fetched from alquran.cloud; the downloaded ones are built into the app."))
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                if shouldShowQuranText,
                   let ayah = quranData.ayah(surah: surahNumber, ayah: ayahNumber) {
                    Section(header: Text("QURAN TEXT")) {
                        comparisonRow(
                            title: nil,
                            text: ayah.displayArabicText(surahId: surahNumber, clean: settings.cleanArabicText, qiraahOverride: ""),
                            isArabic: true
                        )

                        if settings.showTransliteration {
                            comparisonRow(title: String(localized: "Transliteration"), text: ayah.textTransliteration)
                        }
                    }
                }

                Section(header: Text("DOWNLOADED TRANSLATIONS")) {
                    if let ayah = quranData.ayah(surah: surahNumber, ayah: ayahNumber) {
                        ForEach(filteredInAppEditions) { edition in
                            comparisonRow(
                                title: edition.name,
                                text: inAppTranslationText(for: edition.id, ayah: ayah),
                                editionID: edition.id,
                                isDownloaded: true
                            )
                        }

                        if filteredInAppEditions.isEmpty {
                            EmptyStateView("No downloaded translations found.", symbol: "character.book.closed")
                        }
                    }
                }

                Section(header: Text("ONLINE TRANSLATIONS")) {
                    if viewModel.isLoading && viewModel.translations.isEmpty {
                        LoadingRows(spoken: "Loading translations...", symbol: "character.book.closed")
                    } else if let errorMessage = viewModel.errorMessage, viewModel.translations.isEmpty {
                        // With a way to ask again: the error stayed for as long as the sheet was open, and
                        // back in range the only way to load them was to close the sheet and open it again
                        // (2026-12-25).
                        VStack(alignment: .leading, spacing: 10) {
                            EmptyStateView(errorMessage, symbol: "wifi.exclamationmark", tint: .orange)
                            Button {
                                settings.hapticFeedback()
                                Task { await viewModel.load(surah: surahNumber, ayah: ayahNumber) }
                            } label: {
                                Label("Try Again", systemImage: "arrow.clockwise")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(settings.accentColor.color)
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        ForEach(filteredOnlineEditions) { edition in
                            comparisonRow(
                                title: edition.name,
                                text: viewModel.translations[edition.id] ?? String(localized: "Unavailable"),
                                editionID: edition.id
                            )
                            .opacity(viewModel.translations[edition.id] == nil ? 0.55 : 1)
                        }

                        if filteredOnlineEditions.isEmpty {
                            EmptyStateView("No translations found.", symbol: "character.book.closed")
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        // The app's own bottom search bar, not `.searchable` - see the riwayah sheet above.
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                AyahStepRow(place: $ayahPlace, hafsNumbered: true) {
                    Text(verbatim: stepLabel.localizedDigits)
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 12)
                }
                SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                          placeholder: String(localized: "Search translations"))
            }
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
    }

    /// The sheet's link (it opens this ayah's Translation Comparison in the app) and the
    /// translations on screen as text, each under its edition's name.
    private var pageShare: PageShare {
        let link = AppLink.translations(surah: surahNumber, ayah: ayahNumber)
        let title = ayahSheetTitle(surahNumber: surahNumber, ayahNumber: ayahNumber)
        return PageShare(link: link, title: String(localized: "Translation Comparison of \(title)"), sheetTitle: String(localized: "Share Comparison"), text: {
            var rows: [String] = []
            if let ayah = quranData.ayah(surah: surahNumber, ayah: ayahNumber) {
                rows.append(ayah.displayArabicText(surahId: surahNumber, clean: settings.cleanArabicText, qiraahOverride: ""))
                for edition in filteredInAppEditions {
                    let text = inAppTranslationText(for: edition.id, ayah: ayah)
                    if !text.isEmpty { rows.append("\(edition.name)\n\(text)") }
                }
            }
            for edition in filteredOnlineEditions {
                if let text = viewModel.translations[edition.id], !text.isEmpty { rows.append("\(edition.name)\n\(text)") }
            }
            guard !rows.isEmpty else { return nil }
            return rows.joined(separator: "\n\n")
        })
    }

    private func inAppTranslationText(for editionID: String, ayah: Ayah? = nil) -> String {
        let resolvedAyah = ayah ?? quranData.ayah(surah: surahNumber, ayah: ayahNumber)
        guard let resolvedAyah else { return "" }
        switch editionID {
        case "inapp.saheeh":
            return resolvedAyah.textEnglishSaheeh
        case "inapp.mustafa":
            return resolvedAyah.textEnglishMustafa
        default:
            return ""
        }
    }

    private func comparisonRow(title: String?, text: String, editionID: String? = nil, isArabic: Bool = false, isDownloaded: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title, !title.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    HighlightedSnippet(
                        source: title,
                        term: searchText,
                        font: .subheadline.weight(.semibold),
                        accent: settings.accentColor.color,
                        fg: .primary
                    )

                    Spacer()

                    if let editionID, !isDownloaded {
                        Button {
                            settings.hapticFeedback()
                            if settings.isEnglishTranslationFavorite(id: editionID) {
                                RemovalConfirmation.present(
                                    title: String(localized: "Remove from favorites?"),
                                    message: title,
                                    confirmTitle: String(localized: "Remove from Favorites")
                                ) { settings.toggleEnglishTranslationFavorite(id: editionID) }
                            } else {
                                withAnimation(.easeInOut) {
                                    settings.toggleEnglishTranslationFavorite(id: editionID)
                                }
                            }
                        } label: {
                            Image(systemName: settings.isEnglishTranslationFavorite(id: editionID) ? "star.fill" : "star")
                                .foregroundStyle(settings.accentColor.color)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(settings.isEnglishTranslationFavorite(id: editionID) ? "Unfavorite Translation" : "Favorite Translation")
                    }
                }
            }

            HighlightedSnippet(
                source: text,
                term: searchText,
                font: isArabic
                    ? Font.arabic(settings.quranDisplayFontName, size: UIFont.preferredFont(forTextStyle: .title3).pointSize)
                    : .subheadline,
                accent: settings.accentColor.color,
                fg: .primary
            )
                .arabicFontDesign(custom: isArabic && settings.quranUsesCustomArabicFace)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(isArabic ? .trailing : .leading)
                .frame(maxWidth: .infinity, alignment: isArabic ? .trailing : .leading)
                // An English translation or transliteration reads left to right in the Arabic interface,
                // and Arabic keeps the right edge there (`.trailing` is the left in a right-to-left layout).
                .leftToRightContent()
        }
        .padding(.vertical, 4)
        .textSelection(.enabled)
    }
}

/// The one key two printed spellings (a word, a phrase or a whole ayah) are compared under: the
/// word card's riwayat block, the explorer's Head-to-Head and this sheet's own all ask "do these
/// two read the same" through it. Marks are kept, because a vowel is a reading; what goes is what
/// is not one:
/// * U+0652, the ring the prints set on a silent letter (كَفَرُواْ). The reader strips it from every
///   riwayah's text but Hafs's (`Ayah.displayArabicText`), so an exact comparison called 3,970 Hafs
///   words different from riwayat that print them identically (Shu'bah: 565 real differences shown
///   as 4,517);
/// * the stop signs and ornaments, which belong to a print's editing, not to the reading;
/// * the tatweel and the zero-width characters, and the order the packs happen to write marks in
///   (canonical composition).
/// A sign that stood as a word of its own leaves only its spaces, so the spacing is evened out too.
enum QiraahSpelling {
    static func key(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.precomposedStringWithCanonicalMapping.unicodeScalars {
            switch scalar.value {
            case 0x0640, 0x0652, 0x200B...0x200F, 0x2060, 0xFEFF: continue
            default:
                if !TajweedRules.stopSignScalars.contains(scalar.value) { scalars.append(scalar) }
            }
        }
        return String(scalars).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
}

struct ResolvedQiraahText {
    let text: String
    /// The riwayah's OWN number for this ayah, when it differs from the number the sheet was
    /// opened with (riwayat count ayahs differently - the words are aligned, the number moves).
    let ownNumber: Int?
    /// The Hafs ayahs this riwayah ayah spans (more than one = it joins neighbors).
    let mergedSpan: ClosedRange<Int>?
    /// The riwayah's own ayah numbers this ONE Hafs ayah is divided into there (a split - al-Fatiha's
    /// last ayah is two in the Madani count). `text` carries every piece, so the row still shows
    /// the same words; nil when the ayah is one ayah there too.
    var splitSpan: ClosedRange<Int>? = nil
}

/// How a given riwayah renders ayah (`surahNumber`, `ayahNumber` in the ORIGIN riwayah's numbering) -
/// anchored through Hafs so merged/shifted numbering never serves the wrong verse (the old direct read
/// did exactly that for every non-Kufi-counted riwayah). File-scope rather than view-local so the
/// comparison rows and the AI summarize gatherer (`AyahAISources`) resolve identical text.
// Not main-actor bound: the word card resolves riwayah text from a detached task (see
// `QiraahComparison`, and QuranData's lock-published lookups, Quality Guide C5).
enum QiraahAyahResolver {
    /// `clean` = strip tashkeel/signs via `displayArabicText`. The comparison sheet passes `false`
    /// and layers its OWN sheet-local Hide Tashkeel / Hide Dots on top (so unchecking them there
    /// restores the full text even when the reader's global setting is on); the AI gatherer passes
    /// the reader's global setting, matching what is on screen.
    static func resolve(
        surahNumber: Int,
        ayahNumber: Int,
        anchorHafsAyah: Int,
        optionTag: String,
        clean: Bool
    ) -> ResolvedQiraahText? {
        let quranData = QuranData.shared
        let tag = Settings.Riwayah.canonicalTag(optionTag)
        let anchor = anchorHafsAyah

        // `clean: false` asks for the FULL text, which is `rawArabicText`. It read
        // `displayArabicText(clean: false)`, which has followed the reader's Hide Dots since
        // 2026-09-11: with that switch on, the comparison rows came out dotless while the sheet's
        // own Hide Dots was off, and the word card compared dotless riwayat against dotted Hafs.
        func text(of ayah: Ayah, in override: String) -> String {
            clean
                ? ayah.displayArabicText(surahId: surahNumber, clean: true, qiraahOverride: override)
                : ayah.rawArabicText(surahId: surahNumber, qiraahOverride: override)
        }

        if tag.isEmpty {
            guard let ayah = quranData.ayah(surah: surahNumber, ayah: anchor) else { return nil }
            return ResolvedQiraahText(
                text: text(of: ayah, in: ""),
                ownNumber: anchor == ayahNumber ? nil : anchor,
                mergedSpan: nil
            )
        }

        if let alignment = QiraahComparison.alignment(surahID: surahNumber, tag: tag, quranData: quranData) {
            // The alignment is the authority: a Hafs ayah it maps to nothing is one this riwayah
            // does not number at all (the basmalah in the Madani count of al-Fatiha) - unavailable
            // here, never the unrelated text that happens to carry the same number.
            guard let ownNumber = alignment.riwayahNumberForHafs[anchor],
                  let ayah = quranData.ayah(surah: surahNumber, ayah: ownNumber),
                  ayah.existsInQiraah(tag, surahID: surahNumber) else { return nil }
            let span = alignment.hafsRangeForRiwayah[ownNumber]
            // A split: `ownNumber` is only the piece that STARTS this Hafs ayah. Every following
            // riwayah ayah that maps to exactly this Hafs ayah is the rest of it.
            var joined = text(of: ayah, in: tag)
            var lastPiece = ownNumber
            while alignment.hafsRangeForRiwayah[lastPiece + 1] == anchor...anchor,
                  let piece = quranData.ayah(surah: surahNumber, ayah: lastPiece + 1),
                  piece.existsInQiraah(tag, surahID: surahNumber) {
                lastPiece += 1
                joined += " " + text(of: piece, in: tag)
            }
            // An ayah of its own that ends inside this one, or starts before it, is handed back with the ones that
            // hold the rest of these words (71:23, 18:86): the row had shown ten riwayat without half of the ayah.
            let whole = QiraahComparison.whole(hafs: span ?? anchor...anchor, owns: ownNumber...lastPiece, surahID: surahNumber,
                                               tag: tag, quranData: quranData)
            if whole.owns != ownNumber...lastPiece {
                joined = whole.owns.compactMap { quranData.ayah(surah: surahNumber, ayah: $0).map { text(of: $0, in: tag) } }.joined(separator: " ")
            }
            let first = whole.owns.lowerBound
            return ResolvedQiraahText(
                text: joined,
                ownNumber: first == ayahNumber ? nil : first,
                mergedSpan: whole.hafs.count > 1 ? whole.hafs : nil,
                splitSpan: whole.owns.count > 1 ? whole.owns : nil
            )
        }

        // No alignment (this riwayah has no text for the surah): the old direct read, else
        // genuinely unavailable.
        guard let ayah = quranData.ayah(surah: surahNumber, ayah: ayahNumber),
              ayah.existsInQiraah(tag, surahID: surahNumber) else { return nil }
        return ResolvedQiraahText(
            text: text(of: ayah, in: tag),
            ownNumber: nil,
            mergedSpan: nil
        )
    }

    /// "Ayah 285 in this riwayah (spans 285\u{2013}286)" - the numbering note under a row's header.
    /// `localized: false` keeps the English wording for the on-device model's source text.
    static func numberNote(_ resolved: ResolvedQiraahText, localized: Bool = true) -> String? {
        if let split = resolved.splitSpan {
            return localized
                ? String(localized: "Ayahs \(split.lowerBound)\u{2013}\(split.upperBound) in this riwayah (divided there)")
                : "Ayahs \(split.lowerBound)\u{2013}\(split.upperBound) in this riwayah (divided there)"
        }
        if let own = resolved.ownNumber {
            if let span = resolved.mergedSpan {
                return localized
                    ? String(localized: "Ayah \(own) in this riwayah (spans \(span.lowerBound)\u{2013}\(span.upperBound))")
                    : "Ayah \(own) in this riwayah (spans \(span.lowerBound)\u{2013}\(span.upperBound))"
            }
            return localized ? String(localized: "Ayah \(own) in this riwayah") : "Ayah \(own) in this riwayah"
        }
        if let span = resolved.mergedSpan {
            return localized
                ? String(localized: "One ayah here (spans \(span.lowerBound)\u{2013}\(span.upperBound))")
                : "One ayah here (spans \(span.lowerBound)\u{2013}\(span.upperBound))"
        }
        return nil
    }
}

#if canImport(FoundationModels)
/// One shared source-gatherer for every ayah "Summarize with AI" entry point. Whichever sheet the ask
/// starts from - tafsir, riwayat, or translations - the model reads ALL THREE families for the ayah
/// (all six bundled tafsirs, every riwayah's aligned reading, and the English translations), with the
/// asking sheet's own family placed first. Lives in this file because the translation edition lists
/// and their fetch shape are file-private here.
@MainActor
enum AyahAISources {
    /// The family the ask came from - its sections lead, so the summary opens on what the user was reading.
    enum Family { case tafsir, qiraah, translations }

    /// Tafsirs and translations are keyed by Hafs numbering, while a sheet opened under another display
    /// riwayah hands over THAT riwayah's own ayah number - anchor through Hafs first.
    static func hafsAnchor(surahNumber: Int, ayahNumber: Int) -> Int {
        QiraahComparison.hafsAnchor(
            surahID: surahNumber,
            ayahNumber: ayahNumber,
            tag: Settings.Riwayah.canonicalTag(Settings.shared.displayQiraah),
            quranData: QuranData.shared
        )
    }

    /// What the combined ayah source covers, for the summarize sheets' titles.
    static var combinedTitlePrefix: String {
        OnDeviceAsk.supportsArabic ? "Tafsir, riwayat & translations" : "English tafsirs & translations"
    }

    /// `combinedTitlePrefix` in the reader's language, for the sheet's own title (the model keeps the English).
    static func combinedDisplayTitle(of subject: String) -> String {
        OnDeviceAsk.supportsArabic
            ? String(localized: "Tafsir, riwayat & translations of \(subject)")
            : String(localized: "English tafsirs & translations of \(subject)")
    }

    /// The note a summarize sheet shows when the Arabic sources were left out (see `combinedSections`).
    static var arabicExcludedNote: String? {
        OnDeviceAsk.supportsArabic ? nil
            : String(localized: "The Arabic tafsir editions and the riwayat readings are left out: Apple Intelligence can\u{2019}t read Arabic on this device yet.")
    }

    static func combinedSections(
        surahNumber: Int,
        ayahNumber: Int,
        emphasis: Family,
        onlineTranslations: [String: String] = [:],
        hafsNumbered: Bool = false
    ) -> [OnDeviceAsk.SummarizeSection] {
        // The tafsir, translation and summary sheets are numbered by Hafs; the qiraah sheet by the reader's
        // riwayah. Taken as the reader's, a Hafs number was converted a second time, and under Warsh the
        // summary titled 2:255 was of 2:256 (2026-12-26).
        let anchor = hafsNumbered ? ayahNumber : hafsAnchor(surahNumber: surahNumber, ayahNumber: ayahNumber)
        let readerAyah = hafsNumbered ? QiraahComparison.readerNumber(forHafs: ayahNumber, surahID: surahNumber) : ayahNumber
        // The model rejects a prompt with a substantial Arabic passage while it has no Arabic
        // (`OnDeviceAsk.supportsArabic`): the three Arabic editions and the riwayat readings (pure
        // Arabic) stay out until it does. Before this gate the six-edition prompt failed outright.
        let readsArabic = OnDeviceAsk.supportsArabic

        // All six bundled tafsir editions - a synchronous pack read (Hafs numbering).
        let tafsirSections = TafsirAuthor.allCases.compactMap { author -> OnDeviceAsk.SummarizeSection? in
            guard readsArabic || !author.isArabic,
                  let entry = TafsirStore.shared.entry(author: author, surah: surahNumber, ayah: anchor) else { return nil }
            return OnDeviceAsk.SummarizeSection(label: author.summarizeSectionLabel, text: entry.prose)
        }

        let qiraahSections = readsArabic ? [OnDeviceAsk.SummarizeSection(
            label: "Riwayat (qiraah readings) of this ayah",
            text: qiraahComparisonText(surahNumber: surahNumber, ayahNumber: readerAyah)
        )].filter { !$0.text.isEmpty } : []

        let translationSections = [OnDeviceAsk.SummarizeSection(
            label: "English translations of this ayah",
            text: translationsText(surahNumber: surahNumber, hafsAyah: anchor, online: onlineTranslations)
        )].filter { !$0.text.isEmpty }

        switch emphasis {
        case .tafsir: return tafsirSections + qiraahSections + translationSections
        case .qiraah: return qiraahSections + tafsirSections + translationSections
        case .translations: return translationSections + tafsirSections + qiraahSections
        }
    }

    /// The riwayat block: the current riwayah's reading first, then every other riwayah's aligned text
    /// with the same numbering/difference notes the comparison rows render.
    /// Whether `qiraahComparisonText` would be non-empty, without resolving every riwayah (Phase 10.8):
    /// the sheet's toolbar asked for the whole text on every body pass (every keystroke, every slider
    /// tick) only to test `.isEmpty`. The text is a line per option other than the current one, plus
    /// the current one's line when it resolves, so it is empty only with no options, or with a single
    /// option that is the current riwayah and does not resolve.
    static func qiraahComparisonHasText(surahNumber: Int, ayahNumber: Int) -> Bool {
        let options = Settings.Riwayah.textOptions
        guard let only = options.first else { return false }
        if options.count > 1 { return true }
        let currentTag = Settings.normalizeLegacyRiwayahTag(Settings.shared.displayQiraah)
        if only.tag != currentTag { return true }
        return QiraahAyahResolver.resolve(
            surahNumber: surahNumber, ayahNumber: ayahNumber,
            anchorHafsAyah: hafsAnchor(surahNumber: surahNumber, ayahNumber: ayahNumber),
            optionTag: only.tag, clean: Settings.shared.cleanArabicText
        ) != nil
    }

    static func qiraahComparisonText(surahNumber: Int, ayahNumber: Int) -> String {
        let anchor = hafsAnchor(surahNumber: surahNumber, ayahNumber: ayahNumber)
        let currentTag = Settings.normalizeLegacyRiwayahTag(Settings.shared.displayQiraah)
        let options = Settings.Riwayah.textOptions

        func resolved(_ tag: String) -> ResolvedQiraahText? {
            QiraahAyahResolver.resolve(
                surahNumber: surahNumber,
                ayahNumber: ayahNumber,
                anchorHafsAyah: anchor,
                optionTag: tag,
                clean: Settings.shared.cleanArabicText
            )
        }

        var lines: [String] = []
        let currentOption = options.first { $0.tag == currentTag }
        let referenceText = currentOption.flatMap { resolved($0.tag)?.text }

        if let currentOption, let referenceText {
            let beta = currentOption.beta ? " [beta text]" : ""
            lines.append("\(currentOption.label) (\(currentOption.teacher))\(beta) [CURRENT riwayah]: \(referenceText)")
        }

        for option in options where option.tag != currentOption?.tag {
            let res = resolved(option.tag)
            var entry = "\(option.label) (\(option.teacher))\(option.beta ? " [beta text]" : ""): "
            if let res {
                entry += res.text
                if let note = QiraahAyahResolver.numberNote(res, localized: false) {
                    entry += " [\(note)]"
                }
                if let referenceText {
                    entry += referenceText == res.text
                        ? " [identical wording to the current riwayah]"
                        : " [wording differs from the current riwayah]"
                }
            } else {
                entry += "This ayah is not separate in this riwayah."
            }
            lines.append(entry)
        }

        return lines.joined(separator: "\n\n")
    }

    /// The translations block: the two bundled editions always, plus whichever online editions arrived.
    static func translationsText(surahNumber: Int, hafsAyah: Int, online: [String: String]) -> String {
        guard let ayah = QuranData.shared.ayah(surah: surahNumber, ayah: hafsAyah) else { return "" }

        var lines: [String] = []
        for edition in inAppEnglishComparisonEditions {
            let text = edition.id == "inapp.saheeh" ? ayah.textEnglishSaheeh : ayah.textEnglishMustafa
            if !text.isEmpty { lines.append("\(edition.name): \(text)") }
        }
        for edition in englishComparisonEditions {
            if let text = online[edition.id], !text.isEmpty {
                lines.append("\(edition.name): \(text)")
            }
        }
        return lines.joined(separator: "\n\n")
    }

    /// Best-effort fetch of the online translation editions, for the asks that start OUTSIDE the
    /// translation sheet (its own view model already holds them). Bounded and non-throwing: on any
    /// failure the summarize still runs with the bundled translations.
    static func fetchOnlineTranslations(surahNumber: Int, hafsAyah: Int) async -> [String: String] {
        let editions = englishComparisonEditions.map(\.id).joined(separator: ",")
        guard let url = URL(string: "https://api.alquran.cloud/v1/ayah/\(surahNumber):\(hafsAyah)/editions/\(editions)") else {
            return [:]
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8

        // Same torn-down-view insulation as `EnglishComparisonViewModel.load`: the wrapper keeps a
        // SwiftUI task cancellation from killing the fetch mid-flight.
        let fetchTask = Task { try await URLSession.shared.data(for: request) }
        guard let (data, response) = try? await fetchTask.value,
              (response as? HTTPURLResponse).map({ (200...299).contains($0.statusCode) }) ?? true,
              let decoded = try? JSONDecoder().decode(AyahEditionResponse.self, from: data) else {
            return [:]
        }
        return Dictionary(decoded.data.map { ($0.edition.identifier, $0.text) }, uniquingKeysWith: { first, _ in first })
    }
}
#endif

#endif
