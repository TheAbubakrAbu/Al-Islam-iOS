import SwiftUI
import UIKit

struct SettingsQuranView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject var quranData = QuranData.shared
    @Environment(\.dismiss) private var dismiss

    @State private var confirmHideQiraahDetails = false
    /// Gates turning ON beta qiraat behind the warning dialog (see `betaQiraatGroup`).
    private let presentedAsSheet: Bool
    /// One sub-screen shown ON ITS OWN, as the root of its stack: how every door into a sub-screen
    /// opens (a search result, a tip, a Need a Hand? door), never this root with the page pushed a beat
    /// later (`SettingsSearchDestinationView`).
    private let standalonePage: SettingsQuranPage?

    init(presentedAsSheet: Bool = false, standalonePage: SettingsQuranPage? = nil) {
        self.presentedAsSheet = presentedAsSheet
        self.standalonePage = standalonePage
    }

    private var includeEnglish: Binding<Bool> {
        Binding(
            get: {
                settings.isHafsDisplay && quranDisplay.showsAnyEnglish
            },
            set: { newValue in
                // If not on Hafs, English settings don't apply (toggle is disabled in UI).
                guard settings.isHafsDisplay else { return }
                quranDisplay.showsAnyEnglish = newValue
            }
        )
    }

    private var pageJuzDividers: Binding<Bool> {
        Binding(
            get: { settings.showPageJuzDividers },
            set: { settings.showPageJuzDividers = $0 }
        )
    }

    
    #if DEBUG && os(iOS)
    /// Headless visual verification (no tap access on the dev machine): `-launchQuranSettingsArabic`
    /// lands directly on the Arabic Text subpage, the Hadith tab's `-launchHadithSettingsReading`
    /// pattern. DEBUG builds only.
    @State private var autoOpenArabicText =
        ProcessInfo.processInfo.arguments.contains("-launchQuranSettingsArabic")
    /// `-launchQuranSettingsEnglish` lands on the English Text subpage. DEBUG builds only.
    @State private var autoOpenEnglishText =
        ProcessInfo.processInfo.arguments.contains("-launchQuranSettingsEnglish")
    /// `-launchQuranSettingsLanguages` lands on the Other Languages page. DEBUG builds only.
    @State private var autoOpenLanguages =
        ProcessInfo.processInfo.arguments.contains("-launchQuranSettingsLanguages")
    /// `-launchQuranSettingsReciters` lands on the reciter list, for verifying the rows' limits and
    /// a partial reciter's coverage. DEBUG builds only.
    @State private var autoOpenReciters =
        ProcessInfo.processInfo.arguments.contains("-launchQuranSettingsReciters")
    /// `-launchQuranSettingsSunnah` lands on the Sunnah Reminders screen. DEBUG builds only.
    @State private var autoOpenSunnah =
        ProcessInfo.processInfo.arguments.contains("-launchQuranSettingsSunnah")
    /// `-launchQuranSettingsThemes` lands on the Highlight Themes screen. DEBUG builds only.
    @State private var autoOpenThemes =
        ProcessInfo.processInfo.arguments.contains("-launchQuranSettingsThemes")
    /// `-launchQuranSettingsReading` lands on the Reading View screen. DEBUG builds only.
    @State private var autoOpenReadingView =
        ProcessInfo.processInfo.arguments.contains("-launchQuranSettingsReading")
    #endif
    #if os(iOS)
    @ObservedObject private var themeHighlights = ThemeHighlights.shared
    /// The Arabic size while its slider's thumb is down, for the reading preview above the slider;
    /// nil reads the setting (cleared when the released value lands).
    @State private var liveArabicSize: Double?
    /// The same for the English size.
    @State private var liveEnglishSize: Double?
    #endif

    var body: some View {
        #if os(iOS)
        if let standalonePage {
            quranPageDestination(standalonePage)
                .toolbar { closeButton }
        } else {
            rootBody
        }
        #else
        rootBody
        #endif
    }

    private var rootBody: some View {
        rootList
        #if DEBUG && os(iOS)
        // On the List, not a row (a lazy row's destination never fires, see `PushDestination`). The
        // readers' sheets host this page in `SettingsSheetStack`, a `NavigationStack`, so these push
        // there as in the Settings tab.
        .debugPushDestination(isPresented: $autoOpenArabicText) { arabicTextDestination }
        .debugPushDestination(isPresented: $autoOpenEnglishText) { englishTextDestination }
        .debugPushDestination(isPresented: $autoOpenLanguages) { TranslationLanguagesView() }
        .debugPushDestination(isPresented: $autoOpenReciters) { ReciterListView().environmentObject(settings) }
        .debugPushDestination(isPresented: $autoOpenSunnah) { SunnahRemindersView() }
        .debugPushDestination(isPresented: $autoOpenThemes) { ThemeHighlightsView() }
        .debugPushDestination(isPresented: $autoOpenReadingView) { readingViewsDestination }
        #endif
        .navigationTitle("Quran Settings")
        #if os(iOS)
        .toolbar { closeButton }
        #endif
    }

    #if os(iOS)
    /// The way out of this page (or the one sub-screen it stands for) when a reader opened it as a sheet.
    @ToolbarContentBuilder
    private var closeButton: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            if presentedAsSheet {
                Button {
                    settings.hapticFeedback()
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                }
                .tint(settings.accentColor.color)
            }
        }
    }
    #endif

    /// The reader layout a setting belongs to, for the four that only one layout reads (Abu, 2026-11-10:
    /// "hide/disable certain settings if on page compared to list"): Word by Word and the page and juz
    /// dividers are the List's, Fit Page to Screen and Two-Page Spread the Pages'. Under the other
    /// layout the row goes dead and its caption says why, the way the word features do off Hafs.
    /// Nothing is hidden, so the page search and the tips still land on the row.
    ///
    /// Every other switch stays live under both: the page draws one text of its own (its Language), but
    /// the ayah sheets, the search results and the history rows read the same settings under either
    /// layout, so those pages carry a footer note instead (`arabicTextPagesNote`, `englishTextPagesNote`).
    private enum ReaderLayout {
        case list, pages

        /// The watch has no page reader and never receives the key, so the List is always on screen there.
        func isOnScreen(_ settings: Settings) -> Bool {
            (self == .pages) == settings.quranPageMode
        }

        /// The caption of a row whose layout is not the one on screen.
        var elsewhereCaption: String {
            switch self {
            case .list: return String(localized: "List layout only. You are reading in Pages.")
            case .pages: return String(localized: "Pages layout only. You are reading in List.")
            }
        }
    }

    /// The English Text page's note to a Pages reader: none of its switches reach the page itself.
    private var englishTextPagesNote: String? {
        guard ReaderLayout.pages.isOnScreen(settings) else { return nil }
        return String(localized: "You are reading in Pages. A page shows one text, chosen under Reading Options at the top of the reader. The settings here do not change the page; they still apply to ayah sheets, search results and the List layout.")
    }

    /// The Arabic Text page's note to a Pages reader. An Arabic page reads everything here but the
    /// Show Arabic switch it sits under; a printed or an English page reads none of the Arabic
    /// options (the size is left out of the sentence: an English page is set at it).
    private var arabicTextPagesNote: String? {
        guard ReaderLayout.pages.isOnScreen(settings) else { return nil }
        let pageText = settings.resolvedMushafPageLanguage
        if pageText == .arabic {
            return String(localized: "You are reading in Pages, and a page always shows its own text, chosen under Reading Options at the top of the reader. This switch is for ayah sheets, search results and the List layout.")
        }
        return String(localized: "Your pages are set to \(pageText.displayName) under Reading Options in the reader, so the Arabic font, tajweed colors and marks set here do not change your pages. They still apply to ayah sheets, search results and the List layout.")
    }

    /// The root's sections, on the page-search scaffold (iOS) or a plain list (the watch).
    @ViewBuilder
    private var rootList: some View {
        #if os(iOS)
        SettingsScopedSearch(scope: .quran, resolve: resolveSearchDestination) { rootSections }
        #else
        List {
            Group { rootSections }
                .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        #endif
    }

    /// ESSENTIALS, then the doors in two cards, then Help & Tips (Docs/Product/Settings Redesign
    /// Design.md, 2026-12-13): the four choices most people open this page for come first, each a
    /// shortcut to the setting's own page, and the tutorial, tips and Need a Hand? wait one door down
    /// (they took half the page). Sunnah Reminders sit ABOVE Favorites and Bookmarks (Abu, 2026-09-12).
    @ViewBuilder
    private var rootSections: some View {
        #if os(iOS)
        EssentialsSection {
            NavigationLink(destination: LazyDestination { ReciterListView().environmentObject(settings) }) {
                SettingsRowLabel(title: String(localized: "Reciter"), systemImage: "headphones",
                                 tint: SettingsTint.quran, value: reciterValue)
            }

            // The same choice as the Quran tab's book button, without its confirmation: coming here
            // and choosing IS the deliberate act that dialog guards.
            SettingsMenuRow(String(localized: "Layout"), systemImage: NewerSymbol.named("book.pages.fill"), tint: SettingsTint.quran,
                            selection: $quranDisplay.quranPageMode) {
                Text("Text List").tag(false)
                Text("Mushaf Pages").tag(true)
            }

            if QuranTranslation.own != nil {
                // A reader whose language has a translation: the meaning they read is this one, not the English.
                NavigationLink(destination: LazyDestination { TranslationLanguagesView() }) {
                    SettingsRowLabel(title: SettingsQuranPage.otherLanguages.title, systemImage: "character.bubble.fill",
                                     tint: SettingsTint.quran, value: translationValue)
                }
            } else {
                // The English Text page's own switch and rule: off Hafs there is no English to show.
                SettingsToggle(String(localized: "Show English"), systemImage: "character.bubble.fill",
                               chipTint: SettingsTint.quran, isOn: includeEnglish)
                    .disabled(!settings.isHafsDisplay)
            }

            SettingsToggle(String(localized: "Show Tajweed Colors"), systemImage: "paintbrush.pointed.fill",
                           chipTint: SettingsTint.quran, isOn: tajweedColorsShown)
                .disabled(!tajweedCanRenderNow)
        }
        #endif

        Section(header: Text("READING").phoneHeader()) {
            quranPageLink(.readingView) { readingViewsDestination }
            quranPageLink(.arabicText) { arabicTextDestination }
            quranPageLink(.englishText) { englishTextDestination }
            if offersLanguagesBelow {
                // While one is chosen the caption says which, as Highlight Themes' does.
                quranPageLink(.otherLanguages, caption: chosenLanguageName) { TranslationLanguagesView() }
            }
            #if os(iOS)
            // Highlight Themes: the colour-coded passages, the legend, and the lit themes (ported from
            // Tilawa). While anything is lit the caption says what, so "why is my page tinted" has an
            // answer here (a trailing value truncated beside the caption).
            quranPageLink(.highlightThemes,
                          caption: themeHighlights.isEmpty ? nil : themeHighlights.summary) { ThemeHighlightsView() }
            #endif
        }

        Section(header: Text("LISTENING AND PRACTICE").phoneHeader()) {
            quranPageLink(.recitation) { recitationDestination }
            #if os(iOS)
            quranPageLink(.testMode) { QuranTestModeSettingsView() }
            #endif
        }

        #if os(iOS)
        // Named for what it holds. It was MORE, with Highlight Themes in it, until 2026-12-21 (Abu: "there's
        // reading then more ... I'm not a huge fan of that"; Design Grammar, section 8a).
        Section(header: Text("SAVED AND REMINDERS")) {
            quranPageLink(.favorites) { favoritesAndBookmarksDestination }
            quranPageLink(.sunnahReminders) { SunnahRemindersView() }
        }

        // The tab's foldable sections, a switch each (TabSections.swift): YOUR SUMMARY, here because
        // a section put away from the tab comes back only here (Hadith Settings' place for its own).
        TabSectionsSettingsSection(area: .quran)

        HelpAndTipsRow(area: .quran, resolve: resolveSearchDestination)
        #endif
    }

    /// The chosen translation, where it is in another language: an English one is English Text's.
    private var chosenLanguageName: String? {
        QuranTranslation.find(quranDisplay.quranTranslationID).flatMap { $0.isEnglish ? nil : $0.displayName }
    }

    /// The languages have their row under READING, unless the essentials above already hold it (the watch has
    /// no essentials).
    private var offersLanguagesBelow: Bool {
        #if os(iOS)
        return QuranTranslation.own == nil
        #else
        return true
        #endif
    }

    #if os(iOS)
    /// The Translation row's value: the language the meaning is read in.
    private var translationValue: String {
        if let chosen = QuranTranslation.find(quranDisplay.quranTranslationID) { return chosen.languageInfo.displayName }
        return quranDisplay.showEnglishSaheeh || quranDisplay.showEnglishMustafa
            ? QuranLanguage.english.displayName : String(localized: "None")
    }

    /// The Reciter row's value: the reciter's name without its style ("Muhammad Al-Minshawi" for
    /// "... (Murattal)"), which the reciters page shows in full.
    private var reciterValue: String {
        if settings.reciter == Settings.randomReciterName { return Settings.randomReciterDisplayName }
        let name = settings.resolvedSelectedReciterIgnoringRandom()?.displayName ?? settings.reciter
        guard let open = name.firstIndex(of: "(") else { return name }
        return name[..<open].trimmingCharacters(in: .whitespaces)
    }

    /// Whether the text on screen can carry tajweed colors: Hafs paints them from its rule tree, any
    /// other riwayah from its own printed mushaf's pack (the Arabic Text page's rule).
    private var tajweedCanRenderNow: Bool {
        arabicIsRead && (settings.isHafsDisplay || settings.riwayahTajweedPackTag != nil)
    }

    private var tajweedColorsShown: Binding<Bool> {
        Binding(
            get: { settings.showTajweedColors && tajweedCanRenderNow },
            set: { settings.showTajweedColors = $0 }
        )
    }
    #endif

    private func quranPageLink<Destination: View>(
        _ page: SettingsQuranPage,
        caption: String? = nil,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink(destination: LazyDestination(build: destination)) {
            SettingsRowLabel(title: page.title, systemImage: page.systemImage, subtitle: caption ?? page.caption,
                             tint: SettingsTint.quran)
        }
        .tint(settings.accentColor.color)
    }

    #if os(iOS)
    /// The sub-screen behind each root row, for the deep links and the page search.
    @ViewBuilder
    private func quranPageDestination(_ page: SettingsQuranPage) -> some View {
        switch page {
        case .recitation: recitationDestination
        case .readingView: readingViewsDestination
        case .arabicText: arabicTextDestination
        case .englishText: englishTextDestination
        case .englishTranslations: EnglishTranslationsView()
        case .otherLanguages: TranslationLanguagesView()
        case .testMode: QuranTestModeSettingsView()
        case .highlightThemes: ThemeHighlightsView()
        case .sunnahReminders: SunnahRemindersView()
        case .favorites: favoritesAndBookmarksDestination
        case .readingViewMore: readingViewMoreDestination
        case .arabicTextMore: arabicTextMoreDestination
        }
    }

    /// The page search's results land on THIS page's sub-screens; the app-wide mapping would push a
    /// second Quran Settings root first.
    private func resolveSearchDestination(_ destination: SettingsSearchEntry.Destination) -> AnyView? {
        switch destination {
        case .quranPage(let page): return AnyView(quranPageDestination(page))
        case .reciters: return AnyView(ReciterListView().environmentObject(settings))
        default: return nil
        }
    }

    /// Bulk-management screens for the user's saved items: the four editors live behind one row
    /// rather than taking four rows of the root list.
    private var favoritesAndBookmarksDestination: some View {
        quranSettingsSubList(title: String(localized: "Favorites and Bookmarks")) {
            Section {
                favoritesLink(title: String(localized: "Edit Favorite Surahs"), systemImage: "star.fill", type: .surah)
                favoritesLink(title: String(localized: "Edit Bookmarked Ayahs"), systemImage: "bookmark.fill", type: .ayah)
                favoritesLink(title: String(localized: "Edit Favorite Letters"), systemImage: "character", type: .letter)
                favoritesLink(title: String(localized: "Edit Khatm Progress"), systemImage: "checkmark.circle.fill", type: .khatm)
            } header: {
                Text("SAVED ITEMS")
            } footer: {
                Text("These are kept when you reset your settings, unless you choose to erase everything.")
            }
        }
    }

    private func favoritesLink(title: String, systemImage: String, type: FavoriteType) -> some View {
        NavigationLink {
            LazyDestination {
                FavoritesView(type: type)
                    .environmentObject(quranData)
                    .environmentObject(settings)
                    .accentColor(settings.accentColor.color)
            }
        } label: {
            SettingsRowLabel(title: title, systemImage: systemImage, tint: SettingsTint.quran)
        }
        .tint(settings.accentColor.color)
    }
    #endif

    /// Shared scaffold for each Quran settings sub-screen: themed list + standard style + title.
    @ViewBuilder
    private func quranSettingsSubList<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        List {
            Group {
                content()
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(title)
    }

    private var recitationDestination: some View {
        quranSettingsSubList(title: String(localized: "Recitation")) {
            recitationSection
        }
    }

    /// What the Quran tab and the reader show, then More Options for the daily cards' turnover and
    /// the ayah actions sheet (Settings Redesign Design.md, Reading View option A: the page ran three
    /// screens). The watch keeps one page.
    private var readingViewsDestination: some View {
        quranSettingsSubList(title: String(localized: "Reading View")) {
            #if os(iOS)
            quranTabViewSection
            #endif
            surahReadingSection
            #if os(iOS)
            MoreOptionsSection(caption: SettingsQuranPage.readingViewMore.caption, tint: SettingsTint.quran) {
                readingViewMoreDestination
            }
            #endif
            // No Ayah Actions section on the Watch: its one switch there, Keep Sheet Open, is about a sheet
            // the Watch does not have, so it did nothing (2026-12-25).
        }
    }

    #if os(iOS)
    private var readingViewMoreDestination: some View {
        quranSettingsSubList(title: String(localized: "More Options")) {
            // Fajr comes from the prayer calculation, which only an app with prayer times has.
            #if HAS_ADHAN
            Section(header: Text("DAILY CARDS")) {
                fajrTurnoverToggle
            }
            #endif
            ayahActionsSection
        }
    }
    #endif

    private var englishTextDestination: some View {
        quranSettingsSubList(title: String(localized: "English Text")) {
            englishTextSections
        }
    }

    /// What most readers set (the face, the size, tajweed, the learning aids), then More Options for
    /// the font details, the Pages layout's switches, the letters and marks and the riwayat (Settings
    /// Redesign Design.md: the page ran eight screens). The watch keeps one page.
    private var arabicTextDestination: some View {
        List {
            Group {
                arabicTextSections
                #if os(iOS)
                MoreOptionsSection(caption: SettingsQuranPage.arabicTextMore.caption, tint: SettingsTint.quran) {
                    arabicTextMoreDestination
                }
                #endif
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Arabic Text")
    }

    #if os(iOS)
    /// Arabic Text's More Options. Qiraah/Riwayah details and comparison mode live here, with the
    /// qiraah-reset confirmation dialog on their switch; the watch has neither.
    private var arabicTextMoreDestination: some View {
        quranSettingsSubList(title: String(localized: "More Options")) {
            arabicTextMoreSections
            qiraahSection
        }
    }

    @ViewBuilder
    private var arabicTextMoreSections: some View {
        if arabicIsRead {
            // The refinements of the face chosen on Arabic Text, each drawn only under its own face.
            if Settings.isUthmaniArabicFont(settings.fontArabic) || Settings.isHijaziFontName(settings.fontArabic)
                || settings.usesUthmaniArabicFont {
                Section(header: Text("FONT")) {
                    lastYaaDotsToggle
                    lettersApartToggle
                    hijaziMarkStylePicker
                    arabicScriptStylePicker
                }
            }

            // The two switches the Pages layout alone reads, in a section named for it (2026-11-25).
            Section(header: Text("PAGES")) {
                fitPageControls
            }

            Section(header: Text("LETTERS AND MARKS")) {
                waslSignPicker
                // Last on purpose (user rule): Hide Tashkeel is the page's most drastic, least
                // recommended option, so it sits at the bottom of the list rather than leading it.
                cleanArabicTextGroup
            }
        }
    }
    #endif

    /// Two cards (2026-11-25): who recites, a door, with the note on streaming and downloads under
    /// it; then how a recitation plays. One card held the door, a picker and a switch.
    @ViewBuilder
    private var recitationSection: some View {
        Section {
            reciterSelection
        } header: {
            Text("RECITER").phoneHeader()
        } footer: {
            recitationCaption
        }

        // The switch is for the ordinary recitation, not Play Word by Word, which always lights the word it
        // plays (Abu, 2026-12-20: "when is that used? when play word by word?"). It follows quran.com's word
        // timings, which match the streamed ayah files and the downloaded surahs, never the mp3quran
        // stream a whole surah plays from before it is downloaded: the footer says so.
        // Phone only: no word lights up on the Watch, so there the switch and its footer did nothing
        // (2026-12-25).
        Section {
            recitationEndingPicker
            #if os(iOS)
            SettingsPictureToggle(String(localized: "Highlight Words While Playing"),
                                  caption: String(localized: "Each word lights up as the reciter says it"),
                                  isOn: $quranDisplay.highlightPlayingWords, picture: .wordHighlight)
            #endif
        } header: {
            Text("RECITATION").phoneHeader()
        } footer: {
            #if os(iOS)
            Text("Words light up for reciters with word timings, ayah by ayah, or a whole surah once it is downloaded. Play Word by Word lights its words either way.")
            #endif
        }
    }

    /// The door to the reciters, in the row grammar every settings link uses: the chosen reciter is
    /// the row's caption, where the Nagging Mode and Highlight Themes rows put their state.
    private var reciterSelection: some View {
        NavigationLink(destination: LazyDestination { ReciterListView().environmentObject(settings) }) {
            SettingsRowLabel(title: String(localized: "Choose Reciter"), systemImage: "headphones",
                             subtitle: settings.currentReciterDisplayName,
                             tint: SettingsTint.quran)
        }
        .tint(settings.accentColor.color)
    }

    private var recitationEndingPicker: some View {
        Picker("After Surah Recitation Ends", selection: $quranDisplay.reciteType) {
            Section {
                Text("Go to Next").tag("Continue to Next")
                Text("Go to Previous").tag("Continue to Previous")
                Text("End Recitation").tag("End Recitation")
            } header: {
                Text("Recitation End")
                    .foregroundStyle(.secondary)
            }
        }
        .onChange(of: settings.reciteType) { _ in settings.hapticFeedback() }
    }

    /// The section's footer (the watch has no downloads to explain).
    @ViewBuilder
    private var recitationCaption: some View {
        #if os(iOS)
        Text("The Quran recitations are streamed online by default. You can open Choose Reciter to download full surahs per reciter for offline playback and reduced data use.")
        #endif
    }

    // Options that affect the main Quran tab / surah list screen.
    private var quranTabViewSection: some View {
        Section(header: Text("QURAN TAB")) {
            // NOT behind Advanced (Abu, 2026-10-05: "show full surah details should not be in
            // advanced settings"): it changes what every row of the main surah list shows, which is
            // the first screen of the tab, so it belongs with the ordinary options.
            // Over the list's own row for Al-Fatihah, which grows and shrinks with the switch.
            VStack(alignment: .leading, spacing: 8) {
                SettingsToggle(String(localized: "Show Full Surah Details"), caption: String(localized: "Adds each surah's ayah count, pages and more to the surah list, not just its name."), isOn: $quranDisplay.showFullSurahRow)
                #if os(iOS)
                SettingsToggle(String(localized: "Show Revelation Number"), caption: String(localized: "Adds where each surah came in the order of revelation, such as #87, beside its Makkah or Madinah sign."), isOn: $quranDisplay.showRevelationNumber)
                SurahDetailsPreview()
                #endif
            }

            dailyCardsGroup
        }
    }

    // Options that affect the in-surah reading screen.
    private var surahReadingSection: some View {
        Section(header: Text("READING").phoneHeader()) {
            #if os(iOS)
            // The book's Background in the reader: the Quran's alone, the app's own being in Appearance.
            VStack(alignment: .leading, spacing: 4) {
                SettingsMenuRow(String(localized: "Quran Background"), systemImage: "circle.lefthalf.filled", tint: SettingsTint.quran,
                                selection: $quranDisplay.quranBackground) {
                    ForEach(QuranGround.allCases) { Text(verbatim: $0.name).tag($0.rawValue) }
                }
                Text("Only for the Quran. The whole app's is in Appearance.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            #endif
            highlightAllahGroup
            pageAndJuzDividersGroup
            #if os(iOS)
            similarAyahCountsGroup
            #endif
        }
    }

    /// The ayah actions sheet's switches, a section of their own (Abu, 2026-10-25: a long section
    /// splits), on Reading View's More Options page.
    private var ayahActionsSection: some View {
        Section(header: Text("AYAH ACTIONS")) {
            keepAyahSheetOpenGroup
        }
    }

    /// The ayah actions sheet's three switches. Keep Sheet Open: whether a sheet opened FROM it stacks
    /// on top of it or replaces it. The other two are also in the sheet itself (Abu, 2026-10-25): whether
    /// playing from it closes it, and whether the screen stays awake while it is up.
    /// A row each (2026-11-25, Design Grammar section 3): the three shared one row, so no line ran
    /// between them, while the switches of the section above each had their own.
    @ViewBuilder
    private var keepAyahSheetOpenGroup: some View {
        SettingsToggle(String(localized: "Keep Sheet Open"), caption: String(localized: "Tafsir and the other tools you open from an ayah's actions open on top of them, so you come back to the actions."), isOn: $quranDisplay.keepAyahSheetOpen)

        #if os(iOS)
        SettingsToggle(String(localized: "Keep Sheet Open While Playing"), caption: String(localized: "Playing or repeating an ayah from its actions leaves them open instead of closing them."), isOn: $quranDisplay.keepAyahSheetOpenOnPlay)

        SettingsToggle(String(localized: "Keep Screen On"), caption: String(localized: "Stops the screen dimming or locking while an ayah's actions are open."), isOn: $quranDisplay.ayahSheetKeepsScreenOn)
        #endif
    }

    /// The daily cards. The three Show Last Listened / Last Read switches that followed them are gone
    /// (Abu, 2026-10-25: "get rid of all of those settings, too many things"): the cards are always on,
    /// and each card's own Remove clears it until the next listen or read. The Word of the Day's switch
    /// lives in Islam Settings, Libraries: the word left this tab for the Islam tab's TODAY section
    /// (Abu, 2026-11-27: "Remove word of the day from Quran keep it in Islam").
    private var dailyCardsGroup: some View {
        SettingsPictureToggle(String(localized: "Show Ayah of the Day"), caption: String(localized: "A different ayah at the top of the Quran tab every day, to read and reflect on."), isOn: $quranDisplay.showAyahOfTheDay, picture: .dailyCard)
    }

    #if os(iOS) && HAS_ADHAN
    /// When the daily cards turn over, on Reading View's More Options page.
    private var fajrTurnoverToggle: some View {
        SettingsToggle(String(localized: "Daily Cards Turn Over at Fajr"), caption: String(localized: "Every daily card in the app, on every tab, changes at Fajr instead of at midnight."), isOn: $systemSettings.dailyRolloverAtFajr)
            .onChange(of: settings.dailyRolloverAtFajr) { _ in settings.dailyRolloverSwitchChanged() }
    }
    #endif

    #if os(iOS)
    /// The count under each ayah of the list (Abu, 2026-11-28: "in list view for Quran you should
    /// mention how many similar ayahs in how many surahs ... Add a setting ... by default turn it on").
    /// The list's alone, like the dividers; the hold menu says it in every layout.
    private var similarAyahCountsGroup: some View {
        let inList = ReaderLayout.list.isOnScreen(settings)
        return SettingsPictureToggle(String(localized: "Show Similar Ayah Counts"),
                                     caption: !inList ? ReaderLayout.list.elsewhereCaption
                                         : settings.isHafsDisplay
                                         ? String(localized: "Shows beside each ayah how many ayahs are worded like it, and in how many surahs.")
                                         : String(localized: "Hafs an Asim only"),
                                     isOn: $quranDisplay.showSimilarAyahCounts, picture: .similarCounts)
            .disabled(!inList || !settings.isHafsDisplay)
    }
    #endif

    /// The List's alone (`ReaderLayout`): a page is its own divider, and its chrome names the page and juz.
    private var pageAndJuzDividersGroup: some View {
        let inList = ReaderLayout.list.isOnScreen(settings)
        return SettingsPictureToggle(String(localized: "Show Page and Juz Dividers"),
                                     caption: inList
                                         ? String(localized: "Draws a line in the list where each page of the printed mushaf and each juz begins.")
                                         : ReaderLayout.list.elsewhereCaption,
                                     isOn: pageJuzDividers, picture: .pageDividers)
            .disabled(!inList)
    }

    /// "Use Device Text Size" for the Arabic text only - pins the Arabic size to the device's Dynamic Type
    /// body size (+10, the reading-comfortable default). Split out from the English control so each script
    /// can follow the device size independently.
    private var useSystemArabicFontSize: Binding<Bool> {
        Binding(
            get: {
                let systemBodySize = Double(UIFont.preferredFont(forTextStyle: .body).pointSize)
                return settings.fontArabicSize == systemBodySize + 10
            },
            set: { newValue in
                let systemBodySize = Double(UIFont.preferredFont(forTextStyle: .body).pointSize)
                settings.fontArabicSize = newValue ? systemBodySize + 10 : systemBodySize + 11
            }
        )
    }

    /// "Use Device Text Size" for the English text only - pins the English size to the device's Dynamic
    /// Type body size.
    private var useSystemEnglishFontSize: Binding<Bool> {
        Binding(
            get: {
                let systemBodySize = Double(UIFont.preferredFont(forTextStyle: .body).pointSize)
                return settings.englishFontSize == systemBodySize
            },
            set: { newValue in
                let systemBodySize = Double(UIFont.preferredFont(forTextStyle: .body).pointSize)
                settings.englishFontSize = newValue ? systemBodySize : systemBodySize + 1
            }
        )
    }

    /// The page, one section per idea (Abu, 2026-10-25: "split up Arabic text into multiple
    /// sections"): it was ten rows under one header. The font, size and letter sections draw only
    /// while the Arabic is shown; hidden, they would be empty headers.
    @ViewBuilder
    private var arabicTextSections: some View {
        Section {
            arabicVisibilityToggle
        } header: {
            Text("ARABIC TEXT").phoneHeader()
        } footer: {
            if let note = arabicTextPagesNote {
                Text(note)
            }
        }

        if arabicIsRead {
            Section(header: Text("FONT")) {
                arabicFontPicker
                #if os(iOS)
                OneArabicFontToggle()
                // Where each face comes from: it was this section's footer, about fifteen lines long.
                ArabicScriptsHistoryLink(tint: SettingsTint.quran)
                #else
                hijaziMarkStylePicker
                arabicScriptStylePicker
                #endif
            }

            Section(header: Text("SIZE")) {
                arabicFontSizeControls
            }
        }

        Section(header: Text("TAJWEED"), footer: tajweedFooter) {
            tajweedSettingsGroup
        }

        #if os(iOS)
        // The three aids for someone learning to read, together: Beginner Mode's letter spacing also
        // turns the two word features off (`wordFeaturesAvailable`), which reads plainly side by side.
        Section(header: Text("LEARNING")) {
            tapWordGroup
            wordByWordGroup
            beginnerModeGroup
        }
        #else
        if settings.showArabicText {
            Section(header: Text("LETTERS AND MARKS")) {
                waslSignPicker
                beginnerModeGroup
                cleanArabicTextGroup
            }
        }
        #endif
    }

    #if os(iOS)
    /// Whether the two word-level features can do anything here. Gated the same way tajweed colors
    /// are: the glosses are indexed against Hafs an Asim's wording, and beginner mode's
    /// letter-spacing breaks the word boundaries they are counted in - so the toggles go dead
    /// (rather than silently doing nothing) in those modes.
    /// Beginner Mode no longer turns the two off (Abu, 2026-12-13: "Word by word and beginner mode are
    /// mutually exclusive"): the spaced text still parts into its words (`WordTokens.ranges(in:
    /// beginnerSpaced:)`), so each word keeps its meaning, its card and its light while recited.
    private var wordFeaturesAvailable: Bool {
        arabicIsRead && settings.isHafsDisplay && WordByWordStore.isBundled
    }

    /// Tap a word to open its card. Its own row: it shares the gloss pack with the study layout
    /// below, but neither switch turns the other on, so nesting them in one block only suggested a
    /// dependency that is not there.
    private var tapWordGroup: some View {
        VStack(alignment: .leading) {
            let canRenderNow = wordFeaturesAvailable
            let binding = Binding<Bool>(
                get: { settings.wordByWordMeanings && canRenderNow },
                set: { settings.wordByWordMeanings = $0 }
            )

            SettingsToggle(String(localized: "Tap a Word for Its Meaning"),
                           caption: canRenderNow || !settings.showArabicText
                               ? String(localized: "Tap a word twice for its meaning, grammar, root, and themes.")
                               : String(localized: "Hafs an Asim only"),
                           isOn: binding)
                .disabled(!canRenderNow)
                .onChange(of: settings.wordByWordMeanings) { enabled in
                    // A megabyte of glosses has no business staying resident once the mode is off -
                    // unless the study layout below is still reading from it.
                    if !enabled && !settings.wordByWordInline { WordByWordStore.shared.unload() }
                    // Turning it on parses the pack off-main now, not in the first row's body.
                    if enabled { WordByWordStore.shared.prewarm() }
                }
        }
    }

    /// The study layout, and the two lines it can write under each word. The List's alone
    /// (`ReaderLayout`): the page keeps the mushaf's lines, so in Pages the whole group goes dead.
    /// A row each (2026-11-25): the two lines hang under the switch on the dependent rail, as
    /// Remind a Day Before hangs under its switch on the Notifications page. Each line is disabled
    /// while it is the only one still on: a word-by-word layout with neither line is the ayah with
    /// gaps in it, so the switch that would empty it does not move.
    @ViewBuilder
    private var wordByWordGroup: some View {
        let inList = ReaderLayout.list.isOnScreen(settings)
        let canRenderNow = wordFeaturesAvailable
        let inlineBinding = Binding<Bool>(
            get: { settings.wordByWordInline && canRenderNow },
            set: { settings.wordByWordInline = $0 }
        )

        SettingsPictureToggle(String(localized: "Word by Word"),
                              caption: !inList
                                  ? ReaderLayout.list.elsewhereCaption
                                  : canRenderNow || !settings.showArabicText
                                      ? String(localized: "Sets each ayah out word by word, with every word's meaning and pronunciation beneath it.")
                                      : String(localized: "Hafs an Asim only"),
                              isOn: inlineBinding, picture: .wordByWord)
            .disabled(!canRenderNow || !inList)
            .onChange(of: settings.wordByWordInline) { enabled in
                if !enabled && !settings.wordByWordMeanings { WordByWordStore.shared.unload() }
                if enabled { WordByWordStore.shared.prewarm() }
            }

        if settings.wordByWordInline && canRenderNow {
            SettingsToggle(String(localized: "Translation"), caption: String(localized: "Each word's meaning on its own"), isOn: $quranDisplay.wordByWordInlineTranslation)
                .disabled(!settings.wordByWordInlineTransliteration || !inList)
                .settingsDependent()

            SettingsToggle(String(localized: "Transliteration"), caption: String(localized: "How each word is pronounced"), isOn: $quranDisplay.wordByWordInlineTransliteration)
                .disabled(!settings.wordByWordInlineTranslation || !inList)
                .settingsDependent()
        }
    }
    #endif

    private var arabicIsRead: Bool { settings.arabicIsRead }

    private var arabicVisibilityToggle: some View {
        SettingsToggle(String(localized: "Show Arabic"), isOn: $quranDisplay.showArabicText)
            .disabled(!quranDisplay.showsAnyEnglish && quranDisplay.quranTranslationID.isEmpty)
    }

    @ViewBuilder
    private var highlightAllahGroup: some View {
        #if os(iOS)
        SettingsPreviewToggle(String(localized: "Highlight Allah"),
                              caption: String(localized: "Draws the name of Allah in red wherever it appears in the Quran."),
                              isOn: $quranDisplay.highlightAllahNames,
                              offAttributed: readerSample(1, 1, .first(2), fallback: Self.tashkeelSample, allah: false),
                              onAttributed: readerSample(1, 1, .first(2), fallback: Self.tashkeelSample, allah: true),
                              fontName: previewQuranFace, size: previewArabicSize)
        #else
        SettingsToggle(String(localized: "Highlight Allah"), isOn: $quranDisplay.highlightAllahNames)
        #endif
        // Never locked (2026-12-26): it paints the name in the transliteration and the translations too.
    }

    /// The switch, then the door to its colors, a row each (2026-11-25: they shared one row, so the
    /// door had no line above it and no row of its own to tap).
    @ViewBuilder
    private var tajweedSettingsGroup: some View {
        // Hafs paints from the computed rule tree; every other riwayah paints the
        // word colors of its own printed mushaf (QiraahTajweedStore pack).
        let tajweedCanRenderNow = arabicIsRead
            && (settings.isHafsDisplay || settings.riwayahTajweedPackTag != nil)
        let tajweedToggleBinding = Binding<Bool>(
            get: { settings.showTajweedColors && tajweedCanRenderNow },
            set: { settings.showTajweedColors = $0 }
        )

        #if os(iOS)
        if let painted = readerSample(1, 7, .last(2), tajweed: true) {
            SettingsPreviewToggle(String(localized: "Show Tajweed Colors"),
                                  caption: String(localized: "Colors the letters a tajweed rule applies to, so you see how to recite them."),
                                  isOn: tajweedToggleBinding,
                                  offAttributed: readerSample(1, 7, .last(2), tajweed: false) ?? AttributedString(String(painted.characters)),
                                  onAttributed: painted,
                                  fontName: previewQuranFace, size: previewArabicSize)
                .disabled(!tajweedCanRenderNow)
        } else {
            SettingsToggle(String(localized: "Show Tajweed Colors"),
                           caption: String(localized: "Colors the letters a tajweed rule applies to, so you see how to recite them."),
                           isOn: tajweedToggleBinding)
                .disabled(!tajweedCanRenderNow)
        }
        #else
        SettingsToggle(String(localized: "Show Tajweed Colors"), isOn: tajweedToggleBinding)
            .disabled(!tajweedCanRenderNow)
        #endif

        #if os(iOS)
        NavigationLink(destination: LazyDestination { TajweedLegendView(showsDismissButton: false, opensFullLegend: true) }) {
            SettingsRowLabel(title: String(localized: "Customize Tajweed Colors"), systemImage: "paintpalette.fill", tint: SettingsTint.quran)
        }
        .tint(settings.accentColor.color)
        .disabled(!settings.showTajweedColors)
        #endif
    }

    /// The TAJWEED section's footer: how a riwayah other than Hafs is colored, for readers who have
    /// the riwayat on screen.
    @ViewBuilder
    private var tajweedFooter: some View {
        #if os(watchOS)
        // The printed mushafs' colors are the phone's (`QiraahTajweedStore`), and so is their legend: the
        // wrist says why the switch is off, and nothing while it works.
        if !settings.isHafsDisplay {
            Text("On the watch, tajweed colors are for Hafs an Asim.")
        }
        #else
        if settings.showQiraahDetails {
            Text(settings.isHafsDisplay
                 ? String(localized: "Hafs an Asim colors every rule from the tajweed rule engine. The other qiraat and riwayat color words the way their own printed mushaf does, each with its own legend.")
                 : String(localized: "This riwayah colors words the way its printed mushaf does (differences from Hafs, idgham, imalah, ...). See its legend in Customize Tajweed Colors."))
        }
        #endif
    }

    // The printed-mushaf (PDF) switch used to live here too; it is a reading MODE, so its only
    // home now is the reader's own reading menu (Printed, and a page's Language),
    // where the night-mode toggle also lives.

    @ViewBuilder
    private var cleanArabicTextGroup: some View {
        // Clean/no-dots applies to every riwayah now: the skeleton is derived at render time from
        // the fully vocalized text, so the toggles show regardless of the selected reading.
        cleanArabicTextToggles
    }

    // The two switches are INDEPENDENT, and that is the fix (2026-09-11). Hide Dots used to be
    // rendered only `if cleanArabicText || removeArabicDots`, and turning Hide Tashkeel off also
    // force-cleared it, so the pair behaved like nothing else in the app: the second box appeared
    // and disappeared as you touched the first, and switching the first off silently unchecked the
    // second. Between them that made "dots hidden, tashkeel shown" - the closest thing to an early
    // manuscript, which is the whole point of the option - unreachable, with no way to tell that
    // from a bug. They read the same text through two independent transforms, so they belong on
    // screen as two independent switches.
    //
    // No `.disabled(!showArabicText)` on either: the LETTERS AND MARKS section already renders this
    // whole group only while Show Arabic is on, so the modifier could never fire and only
    // suggested that a disabled-but-ticked state existed somewhere.
    //
    // A row each, and the names the reader's own menus use for the same two things (the ayah's
    // display menu, the comparison sheet, Share Ayah): "Hide Tashkeel and Signs" and "Hide Dots".
    // They were "Hide Arabic Tashkeel (Vowel Diacritics) and Signs", two lines of title, and
    // "Hide Arabic Dots" until 2026-11-25.
    @ViewBuilder
    private var cleanArabicTextToggles: some View {
        // Each over its Off and On preview in the reader's own face and size (Abu, 2026-12-13).
        SettingsPreviewToggle(String(localized: "Hide Tashkeel and Signs"),
                              caption: String(localized: "Takes off the vowel marks and the mushaf's signs, leaving bare letters. Not recommended for reciting."),
                              isOn: $quranDisplay.cleanArabicText,
                              offAttributed: readerSample(1, 1, .first(2), fallback: Self.tashkeelSample, tashkeel: false),
                              onAttributed: readerSample(1, 1, .first(2), fallback: Self.tashkeelSample.removingArabicDiacriticsAndSigns, tashkeel: true),
                              fontName: previewQuranFace, size: previewArabicSize)

        // No `.settingsDependent()` rail any more: that indent marks a row as belonging to the
        // one above it, which is exactly the relationship this row no longer has.
        SettingsPreviewToggle(String(localized: "Hide Dots"),
                              caption: String(localized: "Draws the letters without their dots, the way the first mushafs were written."),
                              isOn: $quranDisplay.removeArabicDots,
                              offAttributed: readerSample(2, 3, .at(2), fallback: Self.dotsSample, dots: false),
                              onAttributed: readerSample(2, 3, .at(2), fallback: Self.dotsSample.removingArabicDots, dots: true),
                              fontName: previewQuranFace, size: previewArabicSize)

        // How each ayah's Arabic ends (Abu, 2026-12-01: "a setting off by default where instead of at
        // the end of an ayah in arabic its arabic make it english"). Every reader, the ayah sheet and
        // Share Ayah follow it (`AyahNumberGlue.number`); the printed mushaf's numbers are its own.
        // The caption names no bracket or Arabic digit: in a left-to-right line the bidi algorithm
        // turned "﴿1﴾" inside out and "١, ٢, ٣" into "٣ ,٢ ,١".
        SettingsPreviewToggle(String(localized: "English Ayah Numbers"),
                              caption: String(localized: "Ends each ayah with its number in English digits instead of Arabic ones in a ring."),
                              isOn: $quranDisplay.westernAyahNumbers,
                              offAttributed: readerSample(1, 1, .last(1), fallback: Self.ayahNumberSample)
                                  + AttributedString(AyahNumberGlue.suffix(AyahNumberGlue.number(1, western: false))),
                              onAttributed: readerSample(1, 1, .last(1), fallback: Self.ayahNumberSample)
                                  + AttributedString(AyahNumberGlue.suffix(AyahNumberGlue.number(1, western: true))),
                              fontName: previewQuranFace, size: previewArabicSize)
    }

    private var arabicFontPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Every Hijazi mark style reads as "Hijazi" here; the style itself is chosen on the row
            // below, which exists only while Hijazi is selected (five segments is all an iPhone
            // width fits). Order: the two printed-mushaf hands, then the two historical scripts
            // oldest first, then the system font.
            //
            // No `.animation` on the selection (app-wide rule for pickers, 2026-09-07): an animated
            // transaction on a segmented control's binding made the indicator slide to the tapped
            // segment, snap back to the old one and slide again, landing ~0.6 s after the tap while
            // the caption below had already changed (frame capture on the iPhone 17 Pro simulator).
            //
            // The phone shows the faces themselves (2026-12-23): the same word in each, a tap picks one.
            #if os(iOS)
            ArabicFaceTiles(faces: [(Settings.hafsUthmaniFontName, String(localized: "Uthmani"), Settings.hafsUthmaniFontName),
                                    (Settings.indopakFontName, String(localized: "Indopak"), Settings.indopakFontName),
                                    (Settings.hijaziFontName, String(localized: "Hijazi"), Settings.currentHijaziFontName),
                                    (Settings.kufiFontName, String(localized: "Kufi"), Settings.kufiFontName),
                                    (Settings.systemArabicFontName, String(localized: "Basic"), Settings.systemArabicFontName)],
                            selected: Settings.pickerFaceName(for: settings.fontArabic),
                            choose: { settings.fontArabic = $0 })
                .disabled(!arabicIsRead)
                .rowSeparatorAtTitle(inset: 0)
            #else
            Picker("Arabic Font", selection: Binding(
                get: {
                    #if os(watchOS)
                    // A face this watch cannot draw (a synced Hijazi or Kufi) shows as the Uthmani it falls back to.
                    return Settings.drawableArabicFontName(Settings.pickerFaceName(for: settings.fontArabic))
                    #else
                    return Settings.pickerFaceName(for: settings.fontArabic)
                    #endif
                },
                set: { settings.fontArabic = $0 }
            )) {
                Text("Uthmani").tag(Settings.hafsUthmaniFontName)
                Text("Indopak").tag(Settings.indopakFontName)
                #if !os(watchOS)
                // The hand of the earliest mushafs themselves (Al-Islam Hijazi, built from hijazifont).
                // Not on the watch: its bundle ships neither file (A9).
                Text("Hijazi").tag(Settings.hijaziFontName)
                // The angular script of the early Abbasid mushafs (Noto Kufi Arabic).
                Text("Kufi").tag(Settings.kufiFontName)
                #endif
                Text("Basic").tag(Settings.systemArabicFontName)
            }
            .disabled(!settings.showArabicText)
            .onChange(of: settings.fontArabic) { _ in settings.hapticFeedback() }
            #endif
        }
    }

    #if os(iOS)
    /// The same Uthmani face with the dots under a word's last yaa (Abu, 2026-12-09: "Add Arabic font
    /// with yaa with two dots"). A refinement of Uthmani, so it shows only under it, on More Options.
    @ViewBuilder
    private var lastYaaDotsToggle: some View {
        if Settings.isUthmaniArabicFont(settings.fontArabic) {
            // فِي ٱلۡأَرۡضِ (2:11): the yaa of فِي, in both faces.
            SettingsPreviewToggle(String(localized: "Dots Under the Last Yaa"),
                                  caption: String(localized: "The Madinah mushaf writes a yaa at the end of a word without its two dots. This puts them back."),
                                  isOn: Binding(
                                    get: { Settings.hasLastYaaDots(settings.fontArabic) },
                                    set: { settings.fontArabic = uthmaniFace(dots: $0) }
                                  ),
                                  off: Self.lastYaaSample, on: Self.lastYaaSample,
                                  fontName: uthmaniFace(dots: false), onFontName: uthmaniFace(dots: true),
                                  size: previewArabicSize)
        }
    }

    /// The same Uthmani face without a letter on top of the next (Abu, 2026-12-30: "Look at like al jinn or the ba
    /// haa shape. Should we turn those off? Or have them like settings like dots under yaa"). Off as the mushaf is.
    @ViewBuilder
    private var lettersApartToggle: some View {
        if Settings.isUthmaniArabicFont(settings.fontArabic) {
            // مِّنَ ٱلۡجِنِّ (72:1): the laam of ٱلۡجِنِّ, in both faces.
            SettingsPreviewToggle(String(localized: "Letters Side by Side"),
                                  caption: String(localized: "The Madinah mushaf writes some letters on top of the next one. This writes them side by side."),
                                  isOn: Binding(
                                    get: { Settings.hasLettersApart(settings.fontArabic) },
                                    set: { settings.fontArabic = uthmaniFace(apart: $0) }
                                  ),
                                  off: Self.lettersApartSample, on: Self.lettersApartSample,
                                  fontName: uthmaniFace(apart: false), onFontName: uthmaniFace(apart: true),
                                  size: previewArabicSize)
        }
    }

    /// The reader's Uthmani with one of its two refinements set and the other as it is.
    private func uthmaniFace(dots: Bool? = nil, apart: Bool? = nil) -> String {
        Settings.hafsUthmaniFontName(dots: dots ?? Settings.hasLastYaaDots(settings.fontArabic),
                                     apart: apart ?? Settings.hasLettersApart(settings.fontArabic))
    }
    #endif

    /// The Hijazi face's three mark styles (`Settings.HijaziMarkStyle`): one typeface to the picker
    /// above, three builds of it here. Shown only while Hijazi is the Quran face.
    @ViewBuilder
    private var hijaziMarkStylePicker: some View {
        if Settings.isHijaziFontName(settings.fontArabic) {
            #if os(iOS)
            // Tiles, each mark style drawing the same word (Abu, 2026-12-13: previews everywhere).
            VStack(alignment: .leading, spacing: 8) {
                SettingsControlLabel(title: String(localized: "Hijazi Marks"),
                                     caption: String(localized: "The same Hijazi letters with three kinds of vowel marks. Dot Vowels writes them as dots, as the earliest mushafs did."))
                SettingsPreviewTiles(Settings.HijaziMarkStyle.allCases.map { style in
                    SettingsPreviewSample(style.fontName, label: style.label, text: Self.hijaziMarksSample,
                                          fontName: style.fontName)
                }, selected: settings.fontArabic, size: previewArabicSize) { settings.fontArabic = $0 }
            }
            .disabled(!arabicIsRead)
            #else
            Picker("Hijazi Marks", selection: $quranDisplay.fontArabic) {
                ForEach(Settings.HijaziMarkStyle.allCases) { style in
                    Text(style.label).tag(style.fontName)
                }
            }
            .disabled(!settings.showArabicText)
            #endif
        }
    }

    /// Sits under the Arabic Font picker because it only refines the Uthmani choice - IndoPak
    /// and Basic ignore it entirely, so with either of those selected the row isn't rendered at
    /// all rather than shown dead. It stays for every reader otherwise: the two scripts are a
    /// real choice even for someone reading Hafs alone. What the riwayat gate is the SHAPE of
    /// the choice - with them hidden there is no Automatic to follow, and the captions describe
    /// the scripts without naming a riwayah the reader has never been shown.
    @ViewBuilder
    private var arabicScriptStylePicker: some View {
        if settings.usesUthmaniArabicFont {
            let showQiraah = settings.showQiraahDetails
            VStack(alignment: .leading, spacing: 8) {
                #if os(iOS)
                // Tiles, one word in each script: the faa and qaaf of يُنفِقُونَ are where they differ
                // most (the Maghribi faa has its dot below, the qaaf one dot above).
                SettingsControlLabel(title: String(localized: "Uthmani Script"),
                                     caption: String(localized: "The shape of the letters. Maghribi, the North African script, puts the faa's dot below and gives the qaaf one dot."))
                SettingsPreviewTiles(Settings.ArabicScriptStyle.options(showQiraah: showQiraah).map { style in
                    SettingsPreviewSample(style, label: style.label, text: Self.scriptSample,
                                          fontName: Settings.quranArabicFontName(selectedFontName: settings.fontArabic,
                                                                                 qiraah: settings.displayQiraahForArabic,
                                                                                 style: style))
                }, selected: settings.arabicScriptStyle, size: previewArabicSize) { settings.arabicScriptStyle = $0 }
                #else
                Picker("Uthmani Script", selection: Binding(
                    get: { settings.arabicScriptStyle },
                    set: { newValue in
                        settings.hapticFeedback()
                        settings.arabicScriptStyle = newValue
                    }
                )) {
                    ForEach(Settings.ArabicScriptStyle.options(showQiraah: showQiraah)) { style in
                        Text(style.label).tag(style)
                    }
                }
                #endif

                SettingsCaption(settings.arabicScriptStyle.detail(namingRiwayat: showQiraah))

                // Only for readers who have the qiraat on screen: what the script choice is really
                // choosing between, named by the ten rather than the twenty (both riwayat of a
                // qiraah always mark wasl the same way - verified across all twenty texts). The phone's:
                // it ran two screens of a 40 mm watch.
                #if os(iOS)
                if showQiraah {
                    SettingsCaption(Settings.waslNotationNote)
                }
                #endif
            }
            .padding(.vertical, 2)
        }
    }

    /// The reader's own row as the preview (`QuranReadingPreview`: the face, the tajweed colors, beginner
    /// spacing, the English lines, everything this page sets), moving with the thumb, then the size
    /// control (`FontSizeSlider`: small ب to big ب, one write on release), then the system-size switch.
    /// The watch keeps the slider's sample line: it has no row to preview.
    private var arabicFontSizeControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            #if os(iOS)
            QuranReadingPreview(arabicSize: liveArabicSize)
                .onChange(of: quranDisplay.fontArabicSize) { _ in liveArabicSize = nil }

            FontSizeSlider(String(localized: "Arabic Font Size"), value: $quranDisplay.fontArabicSize, in: 15...75,
                           sample: nil,
                           fontName: settings.quranArabicFontName(for: settings.displayQiraahForArabic),
                           glyph: settings.cleanedQuranArabic("ب"),
                           onLiveChange: { liveArabicSize = $0 })
            #else
            FontSizeSlider(String(localized: "Arabic Font Size"), value: $quranDisplay.fontArabicSize, in: 15...75,
                           sample: settings.cleanedQuranArabic(Settings.arabicSizeSample),
                           fontName: settings.quranArabicFontName(for: settings.displayQiraahForArabic),
                           glyph: settings.cleanedQuranArabic("ب"))
            #endif

            SettingsToggle(String(localized: "Use Device Text Size"), isOn: useSystemArabicFontSize)
        }
    }

    #if os(iOS)
    /// The Pages' alone (`ReaderLayout`): in the List both go dead, keeping the value they hold.
    @ViewBuilder
    private var fitPageControls: some View {
        let inPages = ReaderLayout.pages.isOnScreen(settings)
        SettingsPictureToggle(String(localized: "Fit Page to Screen"),
                              caption: inPages
                                  ? String(localized: "Each page as printed, as large as fits")
                                  : ReaderLayout.pages.elsewhereCaption,
                              isOn: $quranDisplay.mushafFitPage, picture: .fitPage)
            .disabled(!inPages)

            // An @AppStorage flip that changes the READER's page layout behind this sheet. It used to
            // be the one switch here with NO `.animation` on its binding, because an animated write
            // made every mounted mushaf page re-evaluate INSIDE the animation (the trap recorded in
            // `page-mode-chrome-bands`). Every switch is a `SettingsToggle` now: its write is flagged
            // and the pager strips the animation from it (`ignoresSettingsPageAnimation`), so this
            // row animates the sheet like its neighbours while the reader animates its own spread change.
        SettingsPictureToggle(String(localized: "Two-Page Spread"),
                              caption: inPages
                                  ? String(localized: "Facing pages whenever the screen is wide")
                                  : ReaderLayout.pages.elsewhereCaption,
                              isOn: $quranDisplay.mushafTwoPageSpread, picture: .twoPages)
            .disabled(!inPages)
    }
    #endif

    /// Hamzat al-wasl: the saad of the Madinah prints or the Maghribi dot, on every riwayah; Follow
    /// the Print keeps each text as its mushaf writes it (Abu, 2026-10-26). The divine name in both
    /// notations, set in the reader's own Quran face, previews the choice. The codes behind it ship
    /// precomputed (WaslSigns.swift), so the picker only changes which splice the rows apply.
    private var waslSignPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            #if os(iOS)
            // Tiles in the Quran face (Abu, 2026-12-13: "dot versus saad for hamzatul wasl use Arabic
            // font"): the divine name as each choice writes it. Follow the Print shows what the
            // riwayah on screen prints, so on Hafs it is the saad.
            SettingsControlLabel(title: String(localized: "Hamzat al-Wasl"),
                                 caption: String(localized: "The sign on a connecting alef, the one you pass over when you join words."))
            SettingsPreviewTiles(Settings.WaslSignStyle.allCases.map { style in
                SettingsPreviewSample(style, label: style.label, text: waslSample(for: style),
                                      fontName: waslSampleFontName(for: style))
            }, selected: settings.waslSignStyle, size: previewArabicSize) { settings.waslSignStyle = $0 }
            #else
            Picker("Hamzat al-Wasl", selection: Binding(
                get: { settings.waslSignStyle },
                set: { newValue in
                    settings.hapticFeedback()
                    settings.waslSignStyle = newValue
                }
            )) {
                ForEach(Settings.WaslSignStyle.allCases) { style in
                    Text(style.label).tag(style)
                }
            }
            #endif

            // The phone's: on the wrist the choice names itself, and this ran eight lines under it.
            #if os(iOS)
            SettingsCaption(settings.waslSignStyle.detail)
            #endif
        }
        .disabled(!arabicIsRead)
    }

    /// ٱللَّهِ with the saad on its alef, and the Maghribi spelling: a bare alef carrying the kasra you
    /// arrive on, with the dot that says to start it with a fatha.
    private static let waslSaadSample = "\u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}"
    private static let waslDotSample = "\u{0627}\u{0650}\u{06EC}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}"

    /// The word as `style` writes it for the riwayah on screen.
    private func waslSample(for style: Settings.WaslSignStyle) -> String {
        switch style {
        case .saad: return Self.waslSaadSample
        case .dot: return Self.waslDotSample
        case .print:
            let printsDot = settings.quranArabicFontName(for: settings.displayQiraahForArabic) == Settings.warshUthmaniFontName
                || Settings.dotWaslRiwayahTags.contains(
                    Settings.normalizeLegacyRiwayahTag(settings.displayQiraahForArabic ?? Settings.Riwayah.hafsTag))
            return printsDot ? Self.waslDotSample : Self.waslSaadSample
        }
    }

    /// The reader's Quran face, except that the saad needs a face that has it (the Warsh face has no
    /// glyph for U+0671, so the Saad tile borrows the Hafs one there).
    private func waslSampleFontName(for style: Settings.WaslSignStyle) -> String {
        let face = settings.quranArabicFontName(for: settings.displayQiraahForArabic)
        if face == Settings.warshUthmaniFontName, waslSample(for: style) == Self.waslSaadSample {
            return Settings.hafsUthmaniFontName
        }
        return face
    }

    /// The face every Off and On preview draws in: the reader's own.
    private var previewQuranFace: String {
        settings.quranArabicFontName(for: settings.displayQiraahForArabic)
    }

    /// Which words of an ayah a preview shows.
    enum SampleWords {
        case first(Int), at(Int), last(Int)
    }

    /// Words of `surah:ayah` as the reader draws them NOW (Abu, 2026-12-20: "have previews actually
    /// reflect current arabic text? even for tajweed and arabic beginner mode?"): Hide Tashkeel, Hide
    /// Dots, Beginner Mode, the tajweed colors and Highlight Allah each as set, except the ones named
    /// here. Every Off and On preview on the page is a pair of these with only its own switch changed,
    /// so turning on Hide Dots shows the Beginner Mode preview without its dots too. The text is Hafs,
    /// the words the samples were chosen from, in the reader's face (`previewQuranFace`). Nil when the
    /// ayah is missing.
    private func readerSample(_ surah: Int, _ ayah: Int, _ words: SampleWords,
                              tashkeel: Bool? = nil, dots: Bool? = nil, beginner: Bool? = nil,
                              tajweed: Bool? = nil, allah: Bool? = nil) -> AttributedString? {
        guard let verse = QuranData.shared.ayah(surah: surah, ayah: ayah) else { return nil }
        let clean = tashkeel ?? settings.cleanArabicText
        let noDots = dots ?? settings.removeArabicDots
        let spaced = beginner ?? settings.beginnerMode
        let wasl = settings.waslSign(for: nil)
        let base = verse.displayArabicText(surahId: surah, clean: clean, removeDots: noDots, qiraahOverride: "", waslSign: wasl)
        let display = spaced ? base.beginnerSpaced : base
        var attributed = AttributedString(display)
        var painted = false
        #if os(iOS)
        if tajweed ?? (settings.showTajweedColors && arabicIsRead),
           let styled = TajweedStore.shared.attributedText(
               surah: surah, ayah: ayah, text: verse.rawArabicText(surahId: surah, qiraahOverride: ""),
               displayText: display, cleanDisplayText: clean, beginnerSpacing: spaced,
               removeArabicDots: noDots, waslSign: wasl) {
            attributed = styled
            painted = true
        }
        #endif
        let plain = String(attributed.characters)
        if allah ?? settings.highlightAllahNames {
            for range in HighlightedSnippet.arabicAllahRanges(in: plain) {
                let name = attributed.scalarRange(range, of: plain)
                #if os(iOS)
                // As the reader paints it over tajweed: a letter a rule colored keeps its rule color.
                if painted {
                    let runs = attributed[name].runs
                        .filter { !AllahNameInk.isRuleColor($0.uiKit.foregroundColor) }
                        .map(\.range)
                    for run in runs { attributed[run].foregroundColor = .red }
                    continue
                }
                #endif
                attributed[name].foregroundColor = .red
            }
        }
        // The words: a beginner's letters are one space apart, its words three (`beginnerSpaced`).
        let gap = spaced ? "   " : " "
        var tokens: [Range<String.Index>] = []
        var cursor = plain.startIndex
        while cursor < plain.endIndex {
            let next = plain.range(of: gap, range: cursor..<plain.endIndex)
            let end = next?.lowerBound ?? plain.endIndex
            let token = cursor..<end
            if !plain[token].trimmingCharacters(in: .whitespaces).isEmpty { tokens.append(token) }
            guard let next else { break }
            cursor = next.upperBound
        }
        guard !tokens.isEmpty else { return attributed }
        let picked: ClosedRange<Int>
        switch words {
        case .first(let count): picked = 0...min(max(count, 1), tokens.count) - 1
        case .at(let index): picked = min(index, tokens.count - 1)...min(index, tokens.count - 1)
        case .last(let count): picked = max(tokens.count - max(count, 1), 0)...(tokens.count - 1)
        }
        guard let start = AttributedString.Index(tokens[picked.lowerBound].lowerBound, within: attributed),
              let end = AttributedString.Index(tokens[picked.upperBound].upperBound, within: attributed) else { return attributed }
        return AttributedString(attributed[start..<end])
    }

    /// `readerSample`, or `fallback` as plain text when the ayah is missing.
    private func readerSample(_ surah: Int, _ ayah: Int, _ words: SampleWords, fallback: String,
                              tashkeel: Bool? = nil, dots: Bool? = nil, beginner: Bool? = nil,
                              tajweed: Bool? = nil, allah: Bool? = nil) -> AttributedString {
        readerSample(surah, ayah, words, tashkeel: tashkeel, dots: dots, beginner: beginner, tajweed: tajweed, allah: allah)
            ?? AttributedString(fallback)
    }

    /// بِسۡمِ ٱللَّهِ (1:1): Hide Tashkeel and Highlight Allah.
    private static let tashkeelSample = "\u{0628}\u{0650}\u{0633}\u{06E1}\u{0645}\u{0650} \u{0671}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}"
    /// بِٱلۡغَيۡبِ (2:3): Hide Dots, five dotted letters in one word.
    private static let dotsSample = "\u{0628}\u{0650}\u{0671}\u{0644}\u{06E1}\u{063A}\u{064E}\u{064A}\u{06E1}\u{0628}\u{0650}"
    /// ٱلرَّحۡمَٰنِ (1:3): Beginner Mode.
    private static let beginnerSample = "\u{0671}\u{0644}\u{0631}\u{0651}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{0670}\u{0646}\u{0650}"
    /// ٱلرَّحِيمِ, the last word of 1:1: English Ayah Numbers, with the number 1 after it.
    private static let ayahNumberSample = "\u{0671}\u{0644}\u{0631}\u{0651}\u{064E}\u{062D}\u{0650}\u{064A}\u{0645}\u{0650}"

    /// فِي ٱلۡأَرۡضِ (2:11), the preview of Dots Under the Last Yaa: فِي ends in a yaa.
    private static let lastYaaSample = "\u{0641}\u{0650}\u{064A} \u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}"
    /// مِّنَ ٱلۡجِنِّ (72:1), the preview of Letters Side by Side: the mushaf stands the laam on the jeem.
    private static let lettersApartSample = "\u{0645}\u{0651}\u{0650}\u{0646}\u{064E} \u{0671}\u{0644}\u{06E1}\u{062C}\u{0650}\u{0646}\u{0651}\u{0650}"
    /// ٱلۡحَمۡدُ (1:2), the Hijazi marks' preview: a fatha, a damma and two sukuns.
    private static let hijaziMarksSample = "\u{0671}\u{0644}\u{06E1}\u{062D}\u{064E}\u{0645}\u{06E1}\u{062F}\u{064F}"
    /// يُنفِقُونَ (2:3), the scripts' preview: a faa and a qaaf.
    private static let scriptSample = "\u{064A}\u{064F}\u{0646}\u{0641}\u{0650}\u{0642}\u{064F}\u{0648}\u{0646}\u{064E}"

    /// The Arabic size the previews outside the SIZE section draw at: the slider's while its thumb is
    /// down, the setting otherwise (the watch's slider previews in its own sample line).
    private var previewArabicSize: CGFloat {
        #if os(iOS)
        CGFloat(liveArabicSize ?? settings.fontArabicSize)
        #else
        CGFloat(settings.fontArabicSize)
        #endif
    }

    /// One word of the preview: the Quran face the reader has chosen, at the reader's own Arabic size
    /// (Abu, 2026-11-10: it was a fixed 30 pt), over a small label. One line, shrinking before it
    /// wraps: two words at 75 pt are wider than a small phone's row.
    private func waslSignPreview(_ word: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(word)
                .font(Font.arabic(settings.quranArabicFontName(for: settings.displayQiraahForArabic), size: previewArabicSize))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .environment(\.layoutDirection, .rightToLeft)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }

    private var beginnerModeGroup: some View {
        SettingsPreviewToggle(String(localized: "Enable Arabic Beginner Mode"),
                              caption: String(localized: "Puts a space between the letters of every word, so a new reader can tell each one apart."),
                              isOn: $quranDisplay.beginnerMode,
                              offAttributed: readerSample(1, 3, .first(1), fallback: Self.beginnerSample, beginner: false),
                              onAttributed: readerSample(1, 3, .first(1), fallback: Self.beginnerSample.beginnerSpaced, beginner: true),
                              fontName: previewQuranFace, size: previewArabicSize)
            .disabled(!arabicIsRead)
    }

    /// The page in two sections (2026-10-25): what shows, then how large. The size section exists only
    /// while some English line is on; there is nothing for it to size otherwise.
    @ViewBuilder
    private var englishTextSections: some View {
        Section {
            includeEnglishToggle
            englishDisplayToggles
        } header: {
            Text("ENGLISH TEXT").phoneHeader()
        } footer: {
            englishTextFooter
        }

        // Right under the two it adds to, not in a More Options at the end: the SIZE block between would put
        // it a screen away.
        Section {
            quranPageLink(.englishTranslations,
                          caption: QuranTranslation.englishSummary(chosen: QuranTranslation.find(quranDisplay.quranTranslationID))) {
                EnglishTranslationsView()
            }
        }

        if englishSizeApplies {
            Section(header: Text("SIZE")) {
                englishFontSizeControls
            }
        }
    }

    /// The ENGLISH TEXT section's footer: why the two translations are the recommended ones, the riwayah
    /// scope for readers who have the riwayat on screen, then the note a Pages reader needs
    /// (`englishTextPagesNote`).
    @ViewBuilder
    private var englishTextFooter: some View {
        let pagesNote = englishTextPagesNote
        let listsTranslations = settings.isHafsDisplay && includeEnglish.wrappedValue
        if listsTranslations || settings.showQiraahDetails || pagesNote != nil {
            VStack(alignment: .leading, spacing: 6) {
                // Abu, 2026-12-16: "I recommend the two we have in the app ... both are good and using them
                // both together complement each other perfectly".
                if listsTranslations {
                    Text("Both translations are recommended, and they complement each other: Saheeh International for what the ayah says, the Clear Quran for what it means.")
                }
                if settings.showQiraahDetails {
                    Text("Transliteration, translations, and all English text apply only to default Hafs an Asim. For other riwayat, only the Arabic text is shown.")
                }
                if let pagesNote {
                    Text(pagesNote)
                }
            }
        }
    }

    /// The size is the other language's too: it is set like the English.
    private var englishSizeApplies: Bool {
        settings.isHafsDisplay && (quranDisplay.showsAnyEnglish || !quranDisplay.quranTranslationID.isEmpty)
    }

    private var includeEnglishToggle: some View {
        SettingsToggle(String(localized: "Show English"), isOn: includeEnglish)
            .disabled(!settings.isHafsDisplay)
    }

    @ViewBuilder
    private var englishDisplayToggles: some View {
        if settings.isHafsDisplay && includeEnglish.wrappedValue {
            VStack(alignment: .leading, spacing: 8) {
                SettingsToggle(String(localized: "Show Transliteration"), isOn: $quranDisplay.showTransliteration)
                englishSample(\.textTransliteration, isOn: quranDisplay.showTransliteration, step: $quranDisplay.transliterationSizeStep)
            }
            .disabled(!settings.showArabicText && !settings.showEnglishSaheeh && !settings.showEnglishMustafa && quranDisplay.quranTranslationID.isEmpty)
            .settingsDependent()

            // Named, and told apart by what each is good at: both used to be called Show English Translation.
            VStack(alignment: .leading, spacing: 8) {
                SettingsToggle(String(localized: "Saheeh International"),
                               caption: String(localized: "More literal: close to the wording of the Arabic."),
                               isOn: $quranDisplay.showEnglishSaheeh)
                englishSample(\.textEnglishSaheeh, isOn: quranDisplay.showEnglishSaheeh, step: $quranDisplay.saheehSizeStep)
            }
            .disabled(!settings.showArabicText && !settings.showTransliteration && !settings.showEnglishMustafa && quranDisplay.quranTranslationID.isEmpty)
            .settingsDependent()

            VStack(alignment: .leading, spacing: 8) {
                SettingsToggle(String(localized: "Clear Quran (Mustafa Khattab)"),
                               caption: String(localized: "Explains more: what the ayah means, in clear English."),
                               isOn: $quranDisplay.showEnglishMustafa)
                englishSample(\.textEnglishMustafa, isOn: quranDisplay.showEnglishMustafa, step: $quranDisplay.clearQuranSizeStep)
            }
            .disabled(!settings.showArabicText && !settings.showTransliteration && !settings.showEnglishSaheeh && quranDisplay.quranTranslationID.isEmpty)
            .settingsDependent()

            // For both of them. On the phone alone: the watch's rows have no room for a note.
            #if os(iOS)
            if quranDisplay.showEnglishSaheeh || quranDisplay.showEnglishMustafa {
                SettingsToggle(String(localized: "Footnotes"),
                               caption: String(localized: "The translators\u{2019} own notes, behind small numbers in the text."),
                               isOn: $quranDisplay.showTranslationFootnotes)
                    .settingsDependent()
            }
            #endif
        }
    }

    /// One short ayah (94:6) as this line of the reader has it, under the line's switch: the two translations
    /// are told apart by their own words, each in the size it is read in. A line that is on can be set larger or smaller
    /// than the others under it. Not on the watch, whose rows have no room for it.
    @ViewBuilder
    private func englishSample(_ text: KeyPath<Ayah, String>, isOn: Bool, step: Binding<Int>) -> some View {
        #if os(iOS)
        let size = max(settings.englishFontSize + Double(step.wrappedValue), 8)
        if let ayah = QuranData.shared.ayah(surah: 94, ayah: 6) {
            SettingsSampleLine(ayah[keyPath: text].localizedDigits, size: size)
        }
        if isOn {
            Stepper(value: step, in: Settings.englishLineSizeSteps) {
                SettingsStepperLabel(title: String(localized: "Size"),
                                     value: step.wrappedValue == 0 ? String(localized: "Normal")
                                         : (step.wrappedValue > 0 ? "+" : "\u{2212}") + "\(abs(step.wrappedValue))".localizedDigits)
            }
            .onChange(of: step.wrappedValue) { _ in settings.hapticFeedback() }
        }
        #endif
    }

    /// The reader's row again, its English lines at the live size (the Arabic at its own).
    private var englishFontSizeControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            #if os(iOS)
            QuranReadingPreview(englishSize: liveEnglishSize)
                .onChange(of: quranDisplay.englishFontSize) { _ in liveEnglishSize = nil }

            FontSizeSlider(String(localized: "English Font Size"), value: $quranDisplay.englishFontSize, in: Settings.quranEnglishSizeRange,
                           sample: nil,
                           onLiveChange: { liveEnglishSize = $0 })
            #else
            FontSizeSlider(String(localized: "English Font Size"), value: $quranDisplay.englishFontSize, in: Settings.quranEnglishSizeRange,
                           sample: Settings.englishSizeSample)
            #endif

            SettingsToggle(String(localized: "Use Device Text Size"), isOn: useSystemEnglishFontSize)
        }
    }

    /// Two sections (2026-11-25). The riwayah's own controls: the switch that brings the riwayat
    /// into the app, what it adds and the riwayah on screen, whose card has the beta riwayat's switch. Then
    /// ABOUT QIRAAT: the three doors. What a qiraah is reads as the first section's footer, directly
    /// over the doors it sends the reader to; the app's own notes close the second.
    ///
    /// It was one card: an accent row with an arrow, the picker, a switch, three paragraphs of
    /// caption, the three doors, a bold line, another switch, and three more paragraphs under it.
    @ViewBuilder
    private var qiraahSection: some View {
        Section {
            SettingsPictureToggle(String(localized: "Show Riwayah / Qiraah"),
                                  caption: String(localized: "Read the Quran in the other recognized readings besides Hafs an Asim, and compare them across the app."),
                                  isOn: showQiraahDetailsBinding, picture: .qiraahComparison)
                // On the switch that asks, so the dialog comes out of it (Abu, 2026-12-12).
                .confirmationDialog("Convert Qiraah to Hafs an Asim?", isPresented: $confirmHideQiraahDetails, titleVisibility: .visible) {
                    Button("Convert to Hafs") {
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) {
                            settings.displayQiraah = Settings.Riwayah.hafsTag
                            settings.showQiraahDetails = false
                        }
                    }

                    Button("Cancel", role: .cancel) {}
                }

            // On or off: what the switch brings, before it is turned on (Abu, 2026-12-28).
            #if os(iOS) && HAS_QURAN
            NavigationLink(destination: LazyDestination { QiraatAcrossAppView() }) {
                SettingsRowLabel(title: String(localized: "What This Adds"), systemImage: "square.grid.2x2.fill",
                                 subtitle: String(localized: "Every place in the app the qiraat appear"), tint: SettingsTint.quran)
            }
            .tint(settings.accentColor.color)
            #endif

            if settings.showQiraahDetails {
                // The switch for the beta riwayat is on the card this raises (`QiraahPickerCard`). Until 2026-12-30 a
                // Comparison Mode switch stood here, and all it did was uncover the beta one.
                qiraahPicker
            }
        } header: {
            Text("RIWAYAH / QIRAAH")
        } footer: {
            // With riwayah/qiraah hidden the footer stays empty: the section is just the switch,
            // not a pitch.
            if settings.showQiraahDetails {
                qiraahExplanation
            }
        }

        if settings.showQiraahDetails {
            Section {
                qiraahLinks
            } header: {
                Text("ABOUT QIRAAT")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(String(localized: "This app supports all 20 riwayat, 12 of them in beta.\n\nThe riwayat printed in the Maghribi script use the official King Fahd Complex Warsh typeface; the others share the Uthmani (Madani) script typeface. You can override this under Arabic Text → Uthmani Script.\n\nPlay Ayahs is unsupported for other qiraat. For full surahs, you can choose reciters by riwayah. If you play a surah while viewing a different qiraah on screen, the reciter may be in another riwayah, so the audio may not match the text you see. For beginners, staying with Hafs an Asim for both reading and listening is recommended.").localizedDigits)
                    qiraahHighlight
                }
            }
        }
    }

    /// The switch that shows the riwayat across the app. Turning it off while another riwayah is on
    /// screen asks first (the page's dialog), because it also takes the text back to Hafs an Asim:
    /// the switch stays on until that is answered.
    private var showQiraahDetailsBinding: Binding<Bool> {
        Binding(
            get: { settings.showQiraahDetails },
            set: { show in
                if show || settings.isHafsDisplay {
                    settings.showQiraahDetails = show
                } else {
                    confirmHideQiraahDetails = true
                }
            }
        )
    }

    private var qiraahPicker: some View {
        // Menu-row form: `choose(_:)` inside the picker already fires the haptic, so no `.onChange`
        // echo here (the old flat Picker needed one).
        ArabicTextRiwayahPicker(
            selection: $quranDisplay.displayQiraah,
            useMenuRow: true
        )
    }

    private var qiraahExplanation: some View {
        Text("""
        The Quran was revealed by Allah in seven Ahruf (modes) to make recitation easy for the Muslims. From these, the 10 Qiraat (recitations) were preserved, where they are all mass-transmitted and authentically traced back to the Prophet ﷺ through unbroken chains of narration.

        The Qiraat are not different Qurans; they are different prophetic ways of reciting the same Quran, letter for letter, word for word, agreeing in meaning and message, never contradicting one another.

        To learn more about the 7 Ahruf and the 10 Qiraat, see below and in Al-Islam View > Islamic Pillars and Basics.
        """)
    }

    /// Three doors in the row grammar every settings link uses (they were caption-sized text links).
    private var qiraahLinks: some View {
        Group {
            NavigationLink(destination: LazyDestination { AhrufView() }) {
                SettingsRowLabel(title: String(localized: "The 7 Ahruf (Modes)"), systemImage: "text.book.closed.fill", tint: SettingsTint.quran)
            }
            .tint(settings.accentColor.color)

            NavigationLink(destination: LazyDestination { QiraatView() }) {
                SettingsRowLabel(title: String(localized: "The 10 Qiraat (Recitations)"), systemImage: "books.vertical.fill", tint: SettingsTint.quran)
            }
            .tint(settings.accentColor.color)

            // The explorer beside the two articles it grew out of (Abu, 2026-09-26: "show qiraat
            // explorer in qiraat settings"): every place the riwayat differ, ayah by ayah.
            #if os(iOS)
            NavigationLink(destination: LazyDestination { QiraatExplorerView() }) {
                SettingsRowLabel(title: String(localized: "Qiraat Explorer"), systemImage: "arrow.left.and.right.text.vertical", tint: SettingsTint.quran)
            }
            .tint(settings.accentColor.color)
            // Builds the place the Explorer opens on (where it was left) as the row comes on screen.
            .onAppear { QiraatExplorerView.prewarm() }
            #endif
        }
    }

    private var qiraahHighlight: some View {
        Text("***Hafs an Asim* is the most common and widespread Qiraah in the world today.**")
    }
}

/// Section header for qiraat reciter groups: title and Arabic on one row (same idea as `JuzHeader`).

#Preview {
    AlIslamPreviewContainer(embedInNavigation: true) {
        SettingsQuranView()
    }
}

#if os(iOS)
enum FavoriteType: Identifiable {
    case surah, ayah, letter, khatm
    var id: Self { self }
}

/// Bulk editor for the user's saved Quran items - favorite surahs, bookmarked ayahs, favorite letters, and
/// khatm progress - with swipe-to-delete, EditButton, and a "Delete All". Reachable from Quran Settings.
struct FavoritesView: View {
    @ObservedObject var quranData = QuranData.shared
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @State private var editMode: EditMode = .inactive
    @State private var confirmingDeleteAll = false

    let type: FavoriteType

    var body: some View {
        List {
            Group {
            switch type {
            case .surah:
                if settings.favoriteSurahs.isEmpty {
                    EmptyStateView("No favorite surahs here, long tap a surah to favorite it.", symbol: "star", size: .page)
                } else {
                    // Each favourite's surah is looked up before the ForEach, so a row is one view by
                    // its type and never an `if let` (see `OneRow`). A swipe's offsets index THESE
                    // rows, so the delete reads its ids from them.
                    let rows = settings.favoriteSurahs.sorted().paired { quranData.surah($0) }
                    ForEach(rows, id: \.item) { row in
                        SurahRow(surah: row.found, isFavorite: true).equatable()
                    }
                    .onDelete { offsets in removeSurahs(offsets.map { rows[$0].item }) }
                }
            case .ayah:
                if settings.bookmarkedAyahs.isEmpty {
                    EmptyStateView("No bookmarked ayahs here, long tap an ayah to bookmark it.", symbol: "bookmark", size: .page)
                } else {
                    // Memoized order + indexed lookups: this list re-sorted itself and then walked
                    // all 114 surahs (and the surah's ayahs) for EVERY row on every body pass.
                    // Looked up before the ForEach, as the favourites above are, and the delete
                    // reads its ids from the rows on screen.
                    let rows = settings.bookmarkedAyahsInMushafOrder.paired { bookmark in
                        quranData.surah(bookmark.surah).flatMap { surah in
                            quranData.ayah(surah: bookmark.surah, ayah: bookmark.ayah).map { (surah: surah, ayah: $0) }
                        }
                    }
                    ForEach(rows, id: \.item.id) { row in
                        SurahAyahRow(surah: row.found.surah, ayah: row.found.ayah)
                            .equatable()
                            #if os(iOS)
                            .swipeToDelete(asks: row.item.hasNote) { removeAyahs([row.item.id]) }
                            #endif
                    }
                    .onDelete { offsets in removeAyahs(Set(offsets.map { rows[$0].item.id })) }
                }
            case .letter:
                if settings.favoriteLetters.isEmpty {
                    EmptyStateView("No favorite letters here, long tap a letter to favorite it.", symbol: "character", size: .page)
                } else {
                    ForEach(settings.favoriteLetters.sorted(), id: \.id) { favorite in
                        ArabicLetterRow(letterData: favorite).equatable()
                    }
                    .onDelete(perform: removeLetters)
                }
            case .khatm:
                if settings.khatmCompletedAyahCount == 0 {
                    EmptyStateView("No khatm progress yet. Open a surah while Khatm mode is selected to mark ayahs as viewed.", symbol: "checkmark.circle", size: .page)
                } else if !settings.isHafsDisplay {
                    // The marks are Hafs's and count as nothing under another riwayah, so every row below was
                    // dropped: the page was blank but for a Delete All that erased progress it never showed
                    // (2026-12-25). It says why instead, and `isListEmpty` hides the button.
                    EmptyStateView("Khatm progress is only tracked on Hafs an Asim. Switch back to the default riwayah in Quran settings to track your reading.", symbol: "checkmark.circle", size: .page)
                } else {
                    ForEach(quranData.quran.filter { settings.khatmCompletedCount(for: $0) > 0 }, id: \.id) { surah in
                        SurahRow(
                            surah: surah,
                            khatmCompletedAyahs: settings.khatmCompletedCount(for: surah),
                            khatmTotalAyahs: surah.numberOfAyahs
                        )
                        .equatable()
                        #if os(iOS)
                        .swipeToDelete(asks: true) { askToReset([surah]) }
                        #endif
                    }
                    .onDelete(perform: removeKhatmSurahs)
                }
            }

            Section {
                if !isListEmpty {
                    Button("Delete All") {
                        settings.hapticFeedback()
                        confirmingDeleteAll = true
                    }
                    .foregroundColor(.red)
                    // Held, like every erase nothing brings back (`holdToConfirm`): one tap used to empty the
                    // list, notes and highlights included (2026-12-13).
                    .holdToConfirm(String(localized: "Delete everything on this list?"), isPresented: $confirmingDeleteAll,
                                   action: String(localized: "Delete All"), message: deleteAllMessage, perform: deleteAll)
                }
            }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(titleForFavoriteType(type))
        .toolbar {
            #if os(iOS)
            // The system's EditButton writes "Edit" and "Done" in the bar. The pencil and the check
            // say the same without the words (Abu, 2026-11-29: no text in a toolbar, no "Done"), the
            // pair the Quran tab's khatm editor already toggles between.
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    settings.hapticFeedback()
                    withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                } label: {
                    Image(systemName: editMode.isEditing ? "checkmark" : "square.and.pencil")
                        .font(.body.weight(editMode.isEditing ? .semibold : .regular))
                }
                .tint(settings.accentColor.color)
                .accessibilityLabel(editMode.isEditing ? "Done" : "Edit")
            }
            #else
            EditButton()
            #endif
        }
        .environment(\.editMode, $editMode)
        #if os(iOS)
        // The favourite letters' Share Letter sheet (ShareLetter.swift).
        .letterShareHost()
        #endif
        #if DEBUG
        // `-notedBookmarkSeed`: a bookmark with a note, for the tap test of the swipe that asks first.
        .onAppear {
            guard type == .ayah, ProcessInfo.processInfo.arguments.contains("-notedBookmarkSeed") else { return }
            settings.setBookmarkNote(surah: 112, ayah: 1, note: "Seeded note")
        }
        #endif
    }

    private var isListEmpty: Bool {
        switch type {
        case .surah: return settings.favoriteSurahs.isEmpty
        case .ayah: return settings.bookmarkedAyahs.isEmpty
        case .letter: return settings.favoriteLetters.isEmpty
        case .khatm: return settings.khatmCompletedAyahCount == 0 || !settings.isHafsDisplay
        }
    }

    private var deleteAllMessage: String {
        let noted = type == .ayah && settings.bookmarkedAyahs.contains { !($0.note ?? "").isEmpty || $0.highlight != nil }
        return noted ? String(localized: "Their notes and highlights are deleted too.") : String(localized: "This cannot be undone.")
    }

    private func deleteAll() {
        switch type {
        case .surah:
            settings.favoriteSurahs.removeAll()
        case .ayah:
            settings.removeAllBookmarks()
        case .letter:
            settings.favoriteLetters.removeAll()
        case .khatm:
            settings.resetAllKhatmProgress()
        }
    }

    private func removeSurahs(_ idsToRemove: [Int]) {
        settings.favoriteSurahs.removeAll { idsToRemove.contains($0) }
    }

    /// A note goes with its bookmark, so it is asked first, as everywhere else: a swipe here took the
    /// reader's own words with no question and no Undo (2026-12-26).
    private func removeAyahs(_ idsToRemove: Set<String>) {
        if idsToRemove.count == 1,
           let only = settings.bookmarkedAyahs.first(where: { idsToRemove.contains($0.id) }), only.hasNote {
            settings.toggleBookmarkOrConfirm(surah: only.surah, ayah: only.ayah)
        } else {
            settings.removeBookmarks(idsToRemove)
        }
    }

    private func removeLetters(at offsets: IndexSet) {
        let sorted = settings.favoriteLetters.sorted()
        let lettersToRemove = Set(offsets.map { sorted[$0].letter })
        settings.favoriteLetters.removeAll { lettersToRemove.contains($0.letter) }
    }

    private func removeKhatmSurahs(at offsets: IndexSet) {
        let surahsWithProgress = quranData.quran.filter { settings.khatmCompletedCount(for: $0) > 0 }
        askToReset(offsets.map { surahsWithProgress[$0] })
    }

    /// The marks go for good, so it asks, as the whole khatm's reset does (2026-12-26).
    private func askToReset(_ going: [Surah]) {
        RemovalConfirmation.present(
            title: String(localized: "Reset Khatm Progress?"),
            message: going.map(\.displayName).joined(separator: ", "),
            confirmTitle: String(localized: "Reset Progress")
        ) {
            for surah in going { settings.resetKhatmProgress(for: surah) }
        }
    }

    private func titleForFavoriteType(_ type: FavoriteType) -> String {
        switch type {
        case .surah:  return String(localized: "Favorite Surahs")
        case .ayah:   return String(localized: "Bookmarked Ayahs")
        case .letter: return String(localized: "Favorite Letters")
        case .khatm:  return String(localized: "Khatm Progress")
        }
    }
}
#endif


#if os(iOS)
// MARK: - Settings-search entries (kept in THIS file, next to the screens they describe)
extension SettingsSearchEntry {
    static let quranEntries: [SettingsSearchEntry] = [
        .init(title: "Keep Sheet Open", path: "Quran Settings → Reading View → More Options", keywords: "ayah actions sheet stay open stack tafsir custom range underneath second", destination: .quranPage(.readingViewMore)),
        .init(title: "Keep Sheet Open While Playing", path: "Quran Settings → Reading View → More Options", keywords: "ayah actions sheet stay open play this ayah repeat close dismiss read while playing", destination: .quranPage(.readingViewMore)),
        .init(title: "Keep Screen On With Ayah Actions", path: "Quran Settings → Reading View → More Options", keywords: "ayah actions sheet screen awake sleep dim lock idle display", destination: .quranPage(.readingViewMore)),
        .init(title: "Ayah Card Size", path: "Ayah actions sheet", keywords: "preview card arabic bigger smaller plus minus percent remember size", destination: .quranSettings),
        .init(title: "Quran Settings", path: "Al-Quran", keywords: "mushaf reading", destination: .quranSettings),
        .init(title: "Your Summary on the Quran Tab", path: "Quran Settings", keywords: "your summary show hide remove collapse fold put away ayah of the day last read last listened today quran tab", destination: .quranSettings),
        .init(title: "Need a Hand? on the Quran Tab", path: "Quran Settings → Help & Tips", keywords: "need a hand help shortcuts questions show hide quran tab need help reading beginner transliteration kahf friday", destination: .helpAndTips(.quran)),
        .init(title: "Reciter", path: "Quran Settings → Recitation", keywords: "reciters audio download favorite minshawi husary sudais qari listen", destination: .reciters),
        .init(title: "Download a Surah", path: "Quran Settings → Recitation → Reciter", keywords: "download one single surah surahs choose pick some offline without internet save audio recitation reciter storage", destination: .reciters),
        .init(title: "Recitation Type & Random Reciter", path: "Quran Settings → Recitation", keywords: "murattal mujawwad muallim random ayah recitation", destination: .reciters),
        .init(title: "After Surah Recitation Ends", path: "Quran Settings → Recitation", keywords: "next surah previous end stop continue autoplay recitation end", destination: .quranPage(.recitation)),
        .init(title: "Quran Background", path: "Quran Settings → Reading View", keywords: "sepia gray dark light black white paper cream theme color colour background reader page only quran", destination: .quranPage(.readingView)),
        .init(title: "Reading View (Text List / Mushaf Pages)", path: "Quran Settings", keywords: "page mode mushaf pages text list mode grid last read layout read as", destination: .quranSettings),
        .init(title: "Show Full Surah Details", path: "Quran Settings → Reading View", keywords: "revelation type ayah count page count surah list details", destination: .quranPage(.readingView)),
        .init(title: "Show Revelation Number", path: "Quran Settings → Reading View", keywords: "revelation order number makkah madinah makki madani surah list", destination: .quranPage(.readingView)),
        .init(title: "Show Ayah of the Day", path: "Quran Settings → Reading View", keywords: "daily ayah quran tab summary hide shuffle", destination: .quranPage(.readingView)),
        .init(title: "Daily Cards Turn Over at Fajr", path: "Quran Settings → Reading View → More Options", keywords: "midnight fajr rollover day change hadith dua reminder name", destination: .quranPage(.readingViewMore)),
        .init(title: "Page and Juz Dividers", path: "Quran Settings → Reading View", keywords: "divider juz page label floating reading", destination: .quranPage(.readingView)),
        .init(title: "Show Similar Ayah Counts", path: "Quran Settings → Reading View", keywords: "similar ayahs count surahs mutashabihat alike verses repeated list", destination: .quranPage(.readingView)),
        .init(title: "Arabic Text (Quran)", path: "Quran Settings → Arabic Text", keywords: "font size uthmani indopak script clean dots beginner mode spacing", destination: .quranPage(.arabicText)),
        .init(title: "Arabic Font & Size", path: "Quran Settings → Arabic Text", keywords: "uthmani indopak kufi hijazi face font size slider system device", destination: .quranPage(.arabicText)),
        .init(title: "Hijazi Marks & Uthmani Script Style", path: "Quran Settings → Arabic Text → More Options", keywords: "hijazi marks style uthmani script madani maghribi warsh typeface variant", destination: .quranPage(.arabicTextMore)),
        .init(title: "Dots Under the Last Yaa & Letters Side by Side", path: "Quran Settings → Arabic Text → More Options", keywords: "yaa ya dots final uthmani ligature ligatures stacked joined shapes baa haa jinn on top side by side", destination: .quranPage(.arabicTextMore)),
        .init(title: "Tajweed Colors", path: "Quran Settings → Arabic Text", keywords: "tajwid rules colors ghunnah qalqalah madd legend", destination: .quranPage(.arabicText)),
        .init(title: "Tap a Word & Word by Word", path: "Quran Settings → Arabic Text", keywords: "word by word gloss meaning pronunciation transliteration inline tap", destination: .quranPage(.arabicText)),
        .init(title: "Hide Tashkeel & Dots", path: "Quran Settings → Arabic Text → More Options", keywords: "clean arabic tashkeel harakat diacritics dots beginner spacing", destination: .quranPage(.arabicTextMore)),
        .init(title: "Highlight Allah (Quran)", path: "Quran Settings → Reading View", keywords: "highlight name of allah red color quran", destination: .quranPage(.readingView)),
        .init(title: "Riwayah & Qiraat", path: "Quran Settings → Arabic Text → More Options", keywords: "hafs warsh qaloon riwayah qiraat ahruf readings", destination: .quranPage(.arabicTextMore)),
        .init(title: "Test Mode", path: "Quran Settings → Test Mode", keywords: "test memorize memorization hifz hide text recite from memory quiz check reveal tap ayah", destination: .quranPage(.testMode)),
        .init(title: "Transliteration & English Translations", path: "Quran Settings → English Text", keywords: "saheeh international mustafa khattab translation english transliteration footnotes notes numbers", destination: .quranPage(.englishText)),
        .init(title: "More English Translations", path: "Quran Settings → English Text", keywords: "english translation download fetch online hilali khan noble quran yusuf ali pickthall rowwad mubarakpuri literal recommended footnotes", destination: .quranPage(.englishTranslations)),
        .init(title: "Quran in Other Languages", path: "Quran Settings → Other Languages", keywords: "translation language languages urdu french turkish indonesian bangla bengali spanish german russian persian farsi hindi tamil malay chinese somali swahili hausa bosnian albanian uzbek kurdish pashto tafsir meaning quranenc", destination: .quranPage(.otherLanguages)),
        .init(title: "Translation Audio", path: "Quran Settings → Reciters", keywords: "translation audio voice read aloud listen language urdu french english spoken meaning reciter arabic first", destination: .reciters),
        .init(title: "English Font Size", path: "Quran Settings → English Text", keywords: "english font size translation slider system device", destination: .quranPage(.englishText)),
        .init(title: "Highlight Themes (Color-Coded Passages)", path: "Quran Settings → Highlight Themes", keywords: "thematic highlighting colors legend passages sections topics wash lit themes browse by theme tilawa", destination: .quranPage(.highlightThemes)),
        .init(title: "Sunnah Reminders", path: "Quran Settings → Sunnah Reminders", keywords: "al-kahf friday al-mulk sleep muawwidhat reminder notification", destination: .quranPage(.sunnahReminders)),
        .init(title: "Favorites and Bookmarks (Quran)", path: "Quran Settings → Favorites and Bookmarks", keywords: "manage favorites bookmarks notes surahs ayahs letters khatm", destination: .quranPage(.favorites)),
    ]
}
#endif

// MARK: - Reciter list (merged from ReciterListView.swift: same file as the Quran settings that link to it)

private struct QiraahReciterSectionHeader: View {
    let title: String
    let arabic: String
    /// Reciters in this riwayah section - shown as the app's standard trailing count pill.
    let count: Int

    var body: some View {
        #if os(iOS)
        // The names beside the count while they fit, the count under them where they don't, the
        // names then free to wrap: they used to shrink, each on its own, and then cut (Abu,
        // 2026-12-10: "it's chopped").
        AdaptiveSectionHeader {
            HStack(spacing: 6) {
                // In the Arabic interface the riwayah's Arabic name is the title, so the Latin one
                // and the "- " line beside it are left out.
                if arabicTitle {
                    Text(arabic)
                } else {
                    Text(title)
                    arabicLine
                }
            }
        } controls: {
            CountPill(count: count)
        }
        #else
        // Both names need the whole line here ("Al-Duri an Abi 'Amr" and its Arabic), so the Arabic one
        // sits under the other. Beside each other they wrapped to two lines each.
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text(arabicTitle ? arabic : title)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                CountPill(count: count)
            }

            if !arabicTitle {
                arabicLine
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        #endif
    }

    private var arabicTitle: Bool { AppLanguage.isArabicScript && !arabic.isEmpty }

    private var arabicLine: some View {
        Text(verbatim: Surah.arabicLabel(arabic))
            .arabicName(WatchMetric.pick(.caption, watch: .footnote))
            .foregroundStyle(.secondary)
            .padding(.vertical, 2)
    }
}

/// Qiraat-level header above a qiraah's riwayah sections: the imam's name and Arabic, with a
/// riwayat-count pill in the `CountPill` idiom (accent caption on glass; text instead of a bare
/// number because the data distinguishes riwayat from reciters). Accent title marks it as the
/// higher grouping level, the same move `SectionPillHeader`'s `accentTitle` makes.
private struct QiraahGroupSectionHeader: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let teacher: String
    let teacherArabic: String
    let riwayahCount: Int

    /// The imam's Arabic name in the Arabic interface, which then needs no second line.
    private var arabicTitle: Bool { AppLanguage.isArabicScript && !teacherArabic.isEmpty }

    private var title: some View {
        Text("QIRAAH OF \(arabicTitle ? teacherArabic : teacher.shownMarks.localizedUppercase)")
            .foregroundStyle(settings.accentColor.color)
    }

    private var arabicLine: some View {
        Text(verbatim: Surah.arabicLabel(teacherArabic))
            .arabicName(WatchMetric.pick(.caption, watch: .footnote))
            .foregroundStyle(.secondary)
            .padding(.vertical, 2)
    }

    var body: some View {
        #if os(iOS)
        // The names beside the count while they fit, the count under them where they don't, the
        // names then free to wrap: they used to shrink, each on its own, and then cut (Abu,
        // 2026-12-10: "it's chopped").
        AdaptiveSectionHeader {
            HStack(spacing: 6) {
                title
                if !arabicTitle {
                    arabicLine
                }
            }
        } controls: {
            riwayatPill
        }
        #else
        // The name alone: its riwayat are the next two headers, so the pill that counts them
        // ("1 riwayah", broken into syllables on this screen) says nothing here.
        title
            .fixedSize(horizontal: false, vertical: true)
        #endif
    }

    #if os(iOS)
    private var riwayatPill: some View {
        Text(riwayahCount == 1 ? String(localized: "\(riwayahCount) riwayah") : String(localized: "\(riwayahCount) riwayat"))
            .textCase(nil)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(settings.accentColor.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .contentSurface()
    }
    #endif
}

/// The accent header over the Murattal groups, as `QiraahGroupSectionHeader` is over a qiraah's riwayat
/// (Abu, 2026-12-23: "do it like qiraat where we make the section header accent color then u have all the
/// other ones"). Until then a button switched between one long section and the groups.
private struct MurattalStyleHeader: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let count: Int

    private var title: some View {
        Text("NORMAL (MURATTAL)")
            .foregroundStyle(settings.accentColor.color)
    }

    var body: some View {
        #if os(iOS)
        AdaptiveSectionHeader {
            title
        } controls: {
            CountPill(count: count)
        }
        #else
        title
            .fixedSize(horizontal: false, vertical: true)
        #endif
    }
}

private struct MurattalSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading) {
            Text(title)

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.vertical, 2)
        }
        // Wraps rather than shrinking, then cutting (Abu, 2026-12-10: "it's chopped").
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
    }
}

#if os(iOS)
extension View {
    /// What a sheet about one ayah or one hadith shows, as a grey line under the reference that titles it: Tafsir,
    /// Chain of Narrators, Select Text. Half a dozen sheets carry the same title ("Al-Baqarah 2:255"). Nil says nothing.
    @ViewBuilder
    func sheetSubtitle(_ name: String?, under title: String) -> some View {
        if let name { currentReciterSubtitle(name, under: title) } else { self }
    }

    /// Who recites now, as a grey line under the reciter list's title (Abu, 2026-12-13: "for choose
    /// reciter tell me who the current reciter is"): the menus' Choose Reciter row carries the same line
    /// (`ReciterCaptionedMenuLabel`), and the list's checkmark can be a long scroll away. iOS 26's
    /// navigation subtitle; before it, the title and the line as the bar's principal item. `title` is the page's
    /// own, for the page of one reciter's surahs.
    @ViewBuilder
    func currentReciterSubtitle(_ name: String, under title: String = String(localized: "Select Reciter")) -> some View {
        if #available(iOS 26.0, *) {
            navigationSubtitle(Text(verbatim: name))
        } else {
            toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 1) {
                        Text(verbatim: title)
                            .font(.headline)
                        Text(verbatim: name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
#endif

struct ReciterListView: View {
    /// When `true`, dismisses the sheet (or pops navigation) after the user picks a reciter or Random.
    /// Dismissal still waits until any confirmation dialog (qiraah change / Minshawi fallback) is resolved.
    var dismissAfterSelectingReciter = true
    /// When `false`, list opens at top without scrolling to the selected reciter.
    var autoScrollToInitialSelection = true
    @Environment(\.pageOpening) private var pageOpening

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @ObservedObject private var quranContent = QuranContent.shared

    @ObservedObject private var quranDisplay = QuranDisplay.shared

    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.presentationMode) private var presentationMode
    @State private var didAutoScrollToSelection = false
    @State private var searchText = ""
    #if os(watchOS)
    @State private var pendingQiraahReciter: Reciter?
    @State private var pendingDisplayQiraahTag: String?
    #endif
    @State private var pendingMinshawiReciter: Reciter?
    @State private var pendingMurattalStyleReciter: Reciter?
    @State private var pendingScrollToReciterID: String? = nil
    @State private var confirmDeleteAllDownloads = false
    @State private var confirmHideQiraahDetails = false
    #if os(iOS)
    @StateObject private var downloadManager = ReciterDownloadManager.shared
    @State private var showDownloadedOnly = false
    /// The reciter whose surahs are being picked one by one. The list's, not the row's: with Downloaded Only on,
    /// removing the last surah takes the row away, and a sheet of its own would go with it.
    @State private var surahsOf: Reciter?
    #endif

    private struct MurattalReciterGroup: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let reciters: [Reciter]
    }

    // MARK: The meaning read aloud

    private var translationVoice: TranslationVoice? { TranslationVoice.find(quranDisplay.translationVoiceID) }

    private var chosenVoice: Binding<String> {
        Binding(get: { quranDisplay.translationVoiceID }, set: { id in
            guard id != quranDisplay.translationVoiceID else { return }
            settings.hapticFeedback()
            withSettingsPageAnimation { quranDisplay.translationVoiceID = id }
        })
    }

    @ViewBuilder
    private var voiceChoices: some View {
        Text("Arabic Only").tag("")
        if let suggested = TranslationVoice.suggested {
            Section { Text(suggested.languageName).tag(suggested.id) }
        }
        Section {
            ForEach(TranslationVoice.all.filter { $0 != TranslationVoice.suggested }) { voice in
                Text(voice.languageName).tag(voice.id)
            }
        }
    }

    #if os(iOS)
    /// The same choice in the bar: the page opens scrolled to the reciter who recites now, with the section
    /// far above him, so the language would be somewhere nobody looks.
    private var translationAudioMenu: some View {
        Menu {
            Section("Translation Audio") {
                Picker("Language", selection: chosenVoice) { voiceChoices }
                    .pickerStyle(.inline)
                    .labelsHidden()
            }
        } label: {
            Image(systemName: "globe")
        }
        .fixedMenuOrder()
        .tint(settings.accentColor.color)
        .accessibilityLabel("Translation Audio")
        .accessibilityValue(translationVoice?.languageName ?? String(localized: "Arabic Only"))
    }
    #endif

    /// The language picker over the reciters (Abu, 2026-12-15: "put a language picker at the top allowing us
    /// to change language"): a reciter recites the Arabic, and with a language chosen here each ayah's meaning
    /// is read after it. "Translation", never "recitation": the Quran is recited in Arabic.
    private var translationAudioSection: some View {
        Section {
            Picker(selection: chosenVoice) {
                voiceChoices
            } label: {
                SettingsControlLabel(title: String(localized: "Language"),
                                     caption: String(localized: "Hear each ayah's meaning read aloud."))
            }
            #if os(iOS)
            .pickerStyle(.menu)
            #endif
            .tint(settings.accentColor.color)

            if let voice = translationVoice {
                SettingsToggle(String(localized: "Recite the Arabic First"),
                               caption: String(localized: "Each ayah is recited, then its meaning is read. Off plays the meaning alone."),
                               isOn: $quranDisplay.translationVoiceArabicFirst)

                // The words being heard, on screen: only where the app has that very text, and it is not
                // the one already showing.
                if let text = QuranTranslation.find(voice.textID ?? ""), quranDisplay.quranTranslationID != text.id {
                    Button {
                        settings.hapticFeedback()
                        QuranTranslationStore.shared.choose(text)
                    } label: {
                        Text("Show This Translation While Reading")
                            .font(WatchMetric.pick(Font.body, watch: Font.caption2))
                            .foregroundColor(settings.accentColor.color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                }
            }
        } header: {
            Text("TRANSLATION AUDIO").phoneHeader()
        } footer: {
            if let voice = translationVoice {
                let streamed = Text("\(voice.detail). It is streamed, so it needs a connection.")
                // A reciter of whole surahs alone: with a meaning after each ayah, a surah too is Al-Minshawi's.
                if quranDisplay.translationVoiceArabicFirst,
                   settings.resolvedSelectedReciterIgnoringRandom()?.defaultToMinshawi == true {
                    streamed + Text(verbatim: " ") + Text("Ayahs default to \(Reciter.minshawiAyahFallbackName.markedName).")
                } else {
                    streamed
                }
            }
        }
    }

    #if os(watchOS)
    private var qiraahChangeDialogTitle: String {
        pendingRequestedQiraahIsUnsupported ? String(localized: "Qiraah Text Not Supported") : String(localized: "Change Quran Text?")
    }

    private var qiraahChangeDialogMessage: String {
        if pendingRequestedQiraahIsUnsupported {
            let qiraahName = pendingQiraahReciter?.qiraah?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let qiraahName, !qiraahName.isEmpty {
                return String(localized: "This reciter uses \(qiraahName). This qiraah text form is not supported right now. Keep your current Quran text and continue?")
            }
            return String(localized: "This reciter's qiraah text form is not supported right now. Keep your current Quran text and continue?")
        }

        if pendingDisplayQiraahTag == nil {
            return String(localized: "This reciter uses Hafs an Asim (default). Would you like to switch the Quran text to match it?")
        }

        guard let pendingQiraahReciter,
              let qiraah = pendingQiraahReciter.qiraah,
              !qiraah.isEmpty else {
            return String(localized: "This reciter uses a different riwayah. Would you like to switch the Quran text to match it?")
        }

        return String(localized: "This reciter uses \(qiraah.markedName). Would you like to switch the Quran text to match it?")
    }

    private func resolvedQiraahTag(for reciter: Reciter) -> String? {
        if let qiraah = reciter.qiraah, !qiraah.isEmpty {
            return qiraah
        }

        // Hafs reciters are represented by nil/empty qiraah in these primary sections.
        return nil
    }

    private func isSupportedQiraahForText(_ qiraahTag: String?) -> Bool {
        guard let qiraahTag, !qiraahTag.isEmpty else { return true }
        // The beta riwayat have no text on the Watch: asked there, a yes became Hafs, and the sync took the
        // phone's reader to Hafs with it (2026-12-26).
        return Settings.Riwayah.textOptions.contains(where: { $0.tag == qiraahTag })
    }

    private var pendingRequestedQiraahIsUnsupported: Bool {
        !isSupportedQiraahForText(pendingDisplayQiraahTag)
    }
    #endif

    private struct ReciterSectionGroup: Identifiable {
        let id: String
        let title: String
        let arabic: String?
        let reciters: [Reciter]
        let isQiraah: Bool

        func withReciters(_ reciters: [Reciter]) -> ReciterSectionGroup {
            ReciterSectionGroup(id: id, title: title, arabic: arabic, reciters: reciters, isQiraah: isQiraah)
        }
    }

    private static let qiraahSearchKeywords = [
        "qiraah",
        "qiraat",
        "riwayah",
        "riwayaat",
        "recitation",
        "recitations"
    ]

    private static let hafsSearchKeywords = [
        "hafs",
        "asim",
        "aasim",
        "asim",
        "حفص",
        "عاصم"
    ]

    private func isSelectedReciter(_ reciter: Reciter) -> Bool {
        guard settings.reciter != Settings.randomReciterName else { return false }
        if !settings.reciterId.isEmpty {
            return settings.reciterId == reciter.id
        }
        return false
    }

    private var orderedUniqueReciters: [Reciter] {
        var seen = Set<String>()
        return allReciterSections
            .flatMap(\.reciters)
            .filter { seen.insert($0.id).inserted }
    }

    private var favoriteReciters: [Reciter] {
        let memo = memoizedSections()
        if let held = memo.favorites { return held }
        let favorites = orderedUniqueReciters.filter { settings.isReciterFavorite(reciterID: $0.id) }
        memo.favorites = favorites
        return favorites
    }

    private static let favoriteRowIDPrefix = "favorite"

    /// Matches row `.id(...)` for `ScrollViewReader.scrollTo`. A favorited reciter lands on its
    /// FAVORITES row: that copy is the one at the top of the list, where the reader keeps it.
    private var reciterListScrollTargetID: String {
        if settings.reciter == Settings.randomReciterName {
            return Settings.randomReciterName
        }
        let id = settings.resolvedSelectedReciterIgnoringRandom()?.id ?? settings.reciterId
        guard !id.isEmpty else { return settings.reciter }
        if settings.isReciterFavorite(reciterID: id) {
            return "\(Self.favoriteRowIDPrefix)|\(id)"
        }
        return id
    }

    private var normalizedSearchText: String {
        normalized(searchText)
    }

    private var isSearchingReciters: Bool {
        !normalizedSearchText.isEmpty
    }

    private var primaryReciterSections: [ReciterSectionGroup] {
        [
            ReciterSectionGroup(
                id: "minshawi",
                title: String(localized: "MUHAMMAD SIDDIQ AL-MINSHAWI"),
                arabic: nil,
                reciters: filteredReciters(recitersMinshawi),
                isQiraah: false
            ),
            ReciterSectionGroup(
                id: "mujawwad",
                title: String(localized: "SLOW & MELODIC (MUJAWWAD)"),
                arabic: nil,
                reciters: filteredReciters(recitersMujawwad, excludingFeaturedMinshawi: shouldHideDuplicateMinshawiEntries),
                isQiraah: false
            ),
            ReciterSectionGroup(
                id: "muallim",
                title: String(localized: "TEACHING (MUALLIM)"),
                arabic: nil,
                reciters: filteredReciters(recitersMuallim, excludingFeaturedMinshawi: shouldHideDuplicateMinshawiEntries),
                isQiraah: false
            ),
            ReciterSectionGroup(
                id: "murattal",
                title: String(localized: "NORMAL (MURATTAL)"),
                arabic: nil,
                reciters: filteredReciters(recitersMurattal, excludingFeaturedMinshawi: shouldHideDuplicateMinshawiEntries),
                isQiraah: false
            )
        ]
    }

    private var qiraahReciterSections: [ReciterSectionGroup] {
        let sections = [
            // Shubah leads the riwayah sections: it shares Asim with Hafs (the default every other
            // list is implicitly "about"), mirroring `Riwayah.Option.order`. It was missing entirely,
            // which stranded its only reciter in the OTHER GROUP catch-all at the bottom.
            ReciterSectionGroup(
                id: "shubah",
                title: Settings.Riwayah.shubah.markedName.localizedUppercase,
                arabic: Settings.Riwayah.shubahArabic,
                reciters: filteredReciters(recitersShubah),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "khalaf",
                title: Settings.Riwayah.khalaf.markedName.localizedUppercase,
                arabic: Settings.Riwayah.khalafArabic,
                reciters: filteredReciters(recitersKhalaf),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "warsh",
                title: Settings.Riwayah.warsh.markedName.localizedUppercase,
                arabic: Settings.Riwayah.warshArabic,
                reciters: filteredReciters(recitersWarsh),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "qaloon",
                title: Settings.Riwayah.qaloon.markedName.localizedUppercase,
                arabic: Settings.Riwayah.qaloonArabic,
                reciters: filteredReciters(recitersQaloon),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "buzzi",
                title: Settings.Riwayah.buzzi.markedName.localizedUppercase,
                arabic: Settings.Riwayah.buzziArabic,
                reciters: filteredReciters(recitersBuzzi),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "qunbul",
                title: Settings.Riwayah.qunbul.markedName.localizedUppercase,
                arabic: Settings.Riwayah.qunbulArabic,
                reciters: filteredReciters(recitersQunbul),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "duri",
                title: Settings.Riwayah.duri.markedName.localizedUppercase,
                arabic: Settings.Riwayah.duriArabic,
                reciters: filteredReciters(recitersDuri),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "susi",
                title: Settings.Riwayah.susi.markedName.localizedUppercase,
                arabic: Settings.Riwayah.susiArabic,
                reciters: filteredReciters(recitersSusi),
                isQiraah: true
            ),
            // The remaining riwayat of the Ten Qiraat - one verified complete reciter each,
            // so every riwayah the app can display also has full-surah audio.
            ReciterSectionGroup(
                id: "hisham",
                title: Settings.Riwayah.hisham.markedName.localizedUppercase,
                arabic: Settings.Riwayah.hishamArabic,
                reciters: filteredReciters(recitersHisham),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "ibnDhakwan",
                title: Settings.Riwayah.ibnDhakwan.markedName.localizedUppercase,
                arabic: Settings.Riwayah.ibnDhakwanArabic,
                reciters: filteredReciters(recitersIbnDhakwan),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "khallad",
                title: Settings.Riwayah.khallad.markedName.localizedUppercase,
                arabic: Settings.Riwayah.khalladArabic,
                reciters: filteredReciters(recitersKhallad),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "abuHarith",
                title: Settings.Riwayah.abuHarith.markedName.localizedUppercase,
                arabic: Settings.Riwayah.abuHarithArabic,
                reciters: filteredReciters(recitersAbuHarith),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "duriKisai",
                title: Settings.Riwayah.duriKisai.markedName.localizedUppercase,
                arabic: Settings.Riwayah.duriKisaiArabic,
                reciters: filteredReciters(recitersDuriKisai),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "ibnWardan",
                title: Settings.Riwayah.ibnWardan.markedName.localizedUppercase,
                arabic: Settings.Riwayah.ibnWardanArabic,
                reciters: filteredReciters(recitersIbnWardan),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "ibnJammaz",
                title: Settings.Riwayah.ibnJammaz.markedName.localizedUppercase,
                arabic: Settings.Riwayah.ibnJammazArabic,
                reciters: filteredReciters(recitersIbnJammaz),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "ruways",
                title: Settings.Riwayah.ruways.markedName.localizedUppercase,
                arabic: Settings.Riwayah.ruwaysArabic,
                reciters: filteredReciters(recitersRuways),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "rawh",
                title: Settings.Riwayah.rawh.markedName.localizedUppercase,
                arabic: Settings.Riwayah.rawhArabic,
                reciters: filteredReciters(recitersRawh),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "ishaq",
                title: Settings.Riwayah.ishaq.markedName.localizedUppercase,
                arabic: Settings.Riwayah.ishaqArabic,
                reciters: filteredReciters(recitersIshaq),
                isQiraah: true
            ),
            ReciterSectionGroup(
                id: "idris",
                title: Settings.Riwayah.idris.markedName.localizedUppercase,
                arabic: Settings.Riwayah.idrisArabic,
                reciters: filteredReciters(recitersIdris),
                isQiraah: true
            )
        ]

        if let uncategorizedReciterSection {
            return sections + [uncategorizedReciterSection]
        }

        return sections
    }

    /// Made once: the lists are constants, and the filter below asks once per reciter. As a computed property
    /// it joined the 23 lists and built their 98 ids again for each of about 94 reciters, on every pass of the
    /// list, and the list is drawn again several times a second while a download reports its progress (2026-12-26).
    private static let categorizedReciterIDs: Set<String> = {
        Set((
            recitersMinshawi +
            recitersMurattal +
            recitersMujawwad +
            recitersMuallim +
            recitersShubah +
            recitersKhalaf +
            recitersWarsh +
            recitersQaloon +
            recitersBuzzi +
            recitersQunbul +
            recitersDuri +
            recitersSusi +
            recitersHisham +
            recitersIbnDhakwan +
            recitersKhallad +
            recitersAbuHarith +
            recitersDuriKisai +
            recitersIbnWardan +
            recitersIbnJammaz +
            recitersRuways +
            recitersRawh +
            recitersIshaq +
            recitersIdris
        ).map(\.id))
    }()

    private var uncategorizedReciterSection: ReciterSectionGroup? {
        let unmatched = filteredReciters(reciters)
            .filter { !Self.categorizedReciterIDs.contains($0.id) }

        guard !unmatched.isEmpty else { return nil }
        return ReciterSectionGroup(
            id: "other-uncategorized",
            title: String(localized: "OTHER GROUP"),
            arabic: nil,
            reciters: unmatched,
            isQiraah: false
        )
    }

    private var allReciterSections: [ReciterSectionGroup] {
        primaryReciterSections + murattalGroupedSections.map { section in
            ReciterSectionGroup(id: section.id, title: section.title, arabic: nil, reciters: section.reciters, isQiraah: false)
        } + qiraahReciterSections
    }

    private var availableQiraahSections: [ReciterSectionGroup] {
        settings.showQiraahDetails ? qiraahReciterSections : []
    }

    private var searchResultTitle: String {
        isSearchingReciters ? String(localized: "SEARCH RESULTS") : ""
    }

    private var searchableReciterSections: [ReciterSectionGroup] {
        var sections = primaryReciterSections.filter { $0.id != "murattal" }

        sections += murattalGroupedSections.map { group in
            ReciterSectionGroup(id: group.id, title: group.title, arabic: nil, reciters: group.reciters, isQiraah: false)
        }

        sections.append(primaryReciterSections.first { $0.id == "murattal" } ?? ReciterSectionGroup(id: "murattal", title: String(localized: "NORMAL (MURATTAL)"), arabic: nil, reciters: [], isQiraah: false))
        sections += availableQiraahSections
        return sections.filter { !$0.reciters.isEmpty }
    }

    /// Memo for the three grouped-section derivations below. Each was a computed property re-run on every
    /// body pass - and the body reads `searchResultSections` three times per pass - while this view
    /// observes the download manager, whose progress publishes several times a second during a
    /// download: every tick regrouped every reciter. Keyed on the inputs the groupings read; the
    /// download state only enters the key while the "downloaded only" filter is on.
    private final class SectionMemo {
        var key = ""
        var search: [ReciterSectionGroup] = []
        var murattal: [MurattalReciterGroup] = []
        var qiraah: [QiraahSectionCluster] = []
        /// The favorites row, made when first asked for under this key (the key holds the favorite ids).
        var favorites: [Reciter]?
    }
    @State private var sectionMemo = SectionMemo()

    private var sectionMemoKey: String {
        var parts = [
            searchText,
            settings.showQiraahDetails ? "1" : "0",
            settings.betaQiraatEnabled ? "1" : "0",
            settings.reciter,
            settings.reciterId,
            settings.displayQiraah,
            settings.favoriteReciterIDs.joined(separator: ","),
            "\(reciters.count)"
        ]
        #if os(iOS)
        parts.append(showDownloadedOnly ? "1" : "0")
        if showDownloadedOnly {
            parts.append(downloadManager.statesByReciterID.filter { $0.value.completedSurahs > 0 }.keys.sorted().joined(separator: ","))
        }
        #endif
        return parts.joined(separator: "|")
    }

    private func memoizedSections() -> SectionMemo {
        let key = sectionMemoKey
        if sectionMemo.key != key {
            sectionMemo.key = key
            sectionMemo.favorites = nil
            sectionMemo.murattal = computeMurattalGroupedSections()
            sectionMemo.qiraah = computeQiraahGroupedSections()
            // Last: it reads the murattal groups made above, and read those from before the change (2026-12-26).
            sectionMemo.search = computeSearchResultSections()
        }
        return sectionMemo
    }

    private var searchResultSections: [ReciterSectionGroup] { memoizedSections().search }
    private var murattalGroupedSections: [MurattalReciterGroup] { memoizedSections().murattal }
    private var qiraahGroupedSections: [QiraahSectionCluster] { memoizedSections().qiraah }

    private func computeSearchResultSections() -> [ReciterSectionGroup] {
        guard isSearchingReciters else { return [] }

        // The same RECORDING (one reciter id) can live in several browse sections - Minshawi (Murattal)
        // is in his featured section, the Classical Egyptian murattal group, AND the flat Murattal
        // section - and search used to show a row per section, which read as three different reciters
        // (user report). So search DEDUPES by reciter id and names every section the entry belongs to
        // in ONE combined header ("... / ..."). Genuinely different recordings (Mujawwad vs Murattal,
        // another riwayah, the 1387 AH archival mushaf) are distinct ids and keep their own rows.
        struct SearchEntry {
            let reciter: Reciter
            var sections: [ReciterSectionGroup]
        }
        var order: [String] = []
        var entries: [String: SearchEntry] = [:]

        func collect(_ matches: (ReciterSectionGroup) -> [Reciter]) {
            for section in searchableReciterSections {
                for reciter in matches(section) {
                    if entries[reciter.id] == nil {
                        entries[reciter.id] = SearchEntry(reciter: reciter, sections: [])
                        order.append(reciter.id)
                    }
                    if entries[reciter.id]?.sections.contains(where: { $0.id == section.id }) == false {
                        entries[reciter.id]?.sections.append(section)
                    }
                }
            }
        }

        collect { section in
            matchesSectionTitle(section, query: normalizedSearchText)
                ? section.reciters
                : section.reciters.filter { reciterMatchesSearch($0, query: normalizedSearchText) }
        }

        // Nothing spelled that way: ask again with the spelling folded ("ayoub", "ayyoub", "ayub"
        // are all Ayyub). Only ever a fallback, so a query that already works is untouched.
        if order.isEmpty {
            let everyone = searchableReciterSections.flatMap(\.reciters)
            let found = Set(SpellingFold.matches(searchText, in: everyone, entry: ReciterSpelling.entry).map(\.id))
            if !found.isEmpty {
                collect { section in section.reciters.filter { found.contains($0.id) } }
            }
        }

        // Reciters sharing the same section membership share one result section (first-appearance
        // order). A single-membership group keeps its original section verbatim - title, Arabic
        // riwayah header, qiraah styling; only multi-membership entries get a synthesized combined
        // header, joined in the sections' browse order.
        var result: [ReciterSectionGroup] = []
        var indexBySignature: [String: Int] = [:]

        for id in order {
            guard let entry = entries[id] else { continue }
            let signature = entry.sections.map(\.id).joined(separator: "|")
            if let idx = indexBySignature[signature] {
                result[idx] = result[idx].withReciters(result[idx].reciters + [entry.reciter])
                continue
            }
            indexBySignature[signature] = result.count
            if entry.sections.count == 1, let only = entry.sections.first {
                result.append(only.withReciters([entry.reciter]))
            } else {
                result.append(ReciterSectionGroup(
                    id: "search-combined-\(signature)",
                    title: entry.sections.map(\.title).joined(separator: " / "),
                    arabic: nil,
                    reciters: [entry.reciter],
                    isQiraah: entry.sections.allSatisfy(\.isQiraah)
                ))
            }
        }
        return result
    }

    private var searchResultCount: Int {
        searchResultSections.reduce(0) { $0 + $1.reciters.count }
    }

    private func requestScrollToReciter(_ reciter: Reciter) {
        withAnimation {
            searchText = ""
            pendingScrollToReciterID = reciter.id
            endEditing()
        }
    }

    private var murattalRecitersFiltered: [Reciter] {
        filteredReciters(recitersMurattal, excludingFeaturedMinshawi: shouldHideDuplicateMinshawiEntries)
    }

    private func computeMurattalGroupedSections() -> [MurattalReciterGroup] {
        var groups: [MurattalReciterGroup] = []

        let all = murattalRecitersFiltered

        func matches(_ reciter: Reciter, containsAny values: [String]) -> Bool {
            let n = normalized(reciter.name)
            return values.contains { n.contains($0) }
        }

        func group(id: String, title: String, subtitle: String, containsAny values: [String]) -> [Reciter] {
            all.filter { reciter in matches(reciter, containsAny: values) }
        }

        let haramain = group(
            id: "haramain",
            title: "HARAMAIN (MAKKAH & MADINAH)",
            subtitle: "Most recognized globally",
            containsAny: [
                "abdul rahman al-sudais",
                "saud al-shuraim",
                "maher al-muaiqly",
                "abdullah al-juhany",
                "bandar baleela",
                "yasser al-dosari",
                "badr al-turki"
            ]
        )

        let classicalEgyptian = group(
            id: "classical-egypt",
            title: "CLASSICAL EGYPTIAN SCHOOL",
            subtitle: "Deep tajweed and slower murattal",
            containsAny: [
                "abdul basit",
                "mahmoud al-hussary",
                "muhammad al-minshawi",
                "mustafa ismail",
                "mahmoud ali al-banna"
            ]
        )

        let contemporary = group(
            id: "contemporary",
            title: "FAMOUS CONTEMPORARY RECITERS",
            subtitle: "Well-known and widely listened to",
            containsAny: [
                "mishary alafasy",
                "ahmad al-ajmy",
                "saad al-ghamdi",
                "hani al-rifai",
                "abu bakr al-shatri",
                "muhammad al-luhaidan",
                "hazza al-balushi",
                "ahmad al-nufais",
            ]
        )

        let classicHaramain = group(
            id: "classic-haramain",
            title: "CLASSIC HARAMAIN & OLDER IMAMS",
            subtitle: "Older but iconic voices",
            containsAny: [
                "ali jaber",
                "muhammad ayyub"
            ]
        )

        let usedIDs = Set((haramain + classicalEgyptian + contemporary + classicHaramain).map(\.id))
        let other = all.filter { !usedIDs.contains($0.id) }

        if !haramain.isEmpty {
            groups.append(.init(id: "haramain", title: String(localized: "HARAMAIN (MAKKAH & MADINAH)"), subtitle: String(localized: "Most recognized globally"), reciters: haramain))
        }
        if !classicalEgyptian.isEmpty {
            groups.append(.init(id: "classical-egypt", title: String(localized: "CLASSICAL EGYPTIAN SCHOOL"), subtitle: String(localized: "Deep tajweed and slower murattal"), reciters: classicalEgyptian))
        }
        if !contemporary.isEmpty {
            groups.append(.init(id: "contemporary", title: String(localized: "FAMOUS CONTEMPORARY RECITERS"), subtitle: String(localized: "Well-known and widely listened to"), reciters: contemporary))
        }
        if !classicHaramain.isEmpty {
            groups.append(.init(id: "classic-haramain", title: String(localized: "CLASSIC HARAMAIN & OLDER IMAMS"), subtitle: String(localized: "Older but iconic voices"), reciters: classicHaramain))
        }
        if !other.isEmpty {
            groups.append(.init(id: "other", title: String(localized: "OTHER RECITERS"), subtitle: String(localized: "Less mainstream or distinct styles"), reciters: other))
        }

        return groups
    }

    private var searchableQiraahSections: [ReciterSectionGroup] {
        qiraahReciterSections.filter { !$0.reciters.isEmpty }
    }

    /// Riwayah section id -> `Settings.Riwayah` tag, so each riwayah section can be grouped under
    /// its qiraah imam (`Option.teacher`). Ids match `qiraahReciterSections`.
    private static let riwayahTagBySectionID: [String: String] = [
        "shubah": Settings.Riwayah.shubah,
        "khalaf": Settings.Riwayah.khalaf,
        "warsh": Settings.Riwayah.warsh,
        "qaloon": Settings.Riwayah.qaloon,
        "buzzi": Settings.Riwayah.buzzi,
        "qunbul": Settings.Riwayah.qunbul,
        "duri": Settings.Riwayah.duri,
        "susi": Settings.Riwayah.susi,
        "hisham": Settings.Riwayah.hisham,
        "ibnDhakwan": Settings.Riwayah.ibnDhakwan,
        "khallad": Settings.Riwayah.khallad,
        "abuHarith": Settings.Riwayah.abuHarith,
        "duriKisai": Settings.Riwayah.duriKisai,
        "ibnWardan": Settings.Riwayah.ibnWardan,
        "ibnJammaz": Settings.Riwayah.ibnJammaz,
        "ruways": Settings.Riwayah.ruways,
        "rawh": Settings.Riwayah.rawh,
        "ishaq": Settings.Riwayah.ishaq,
        "idris": Settings.Riwayah.idris
    ]

    /// One qiraah imam and the riwayah sections (each with its reciters) the list has for him.
    /// `teacher == nil` is the catch-all bucket (OTHER GROUP), which has no qiraah-level header.
    private struct QiraahSectionCluster: Identifiable {
        let id: String
        let teacher: String?
        let teacherArabic: String?
        var sections: [ReciterSectionGroup]
    }

    /// The qiraat area regrouped two-level: riwayah sections clustered under their qiraah imam,
    /// in the sections' existing order (imams ordered by first appearance, so the visible reciter
    /// order is exactly what the flat list showed).
    private func computeQiraahGroupedSections() -> [QiraahSectionCluster] {
        var clusters: [QiraahSectionCluster] = []
        var indexByTeacher: [String: Int] = [:]

        for section in searchableQiraahSections {
            if section.isQiraah,
               let tag = Self.riwayahTagBySectionID[section.id],
               let option = Settings.Riwayah.allOptions.first(where: { $0.tag == tag }) {
                if let index = indexByTeacher[option.teacher] {
                    clusters[index].sections.append(section)
                } else {
                    indexByTeacher[option.teacher] = clusters.count
                    clusters.append(QiraahSectionCluster(
                        id: "qiraah-group-\(option.teacher)",
                        teacher: option.teacher,
                        teacherArabic: option.teacherArabic,
                        sections: [section]
                    ))
                }
            } else {
                clusters.append(QiraahSectionCluster(id: "qiraah-group-\(section.id)", teacher: nil, teacherArabic: nil, sections: [section]))
            }
        }

        return clusters
    }

    /// The qiraat reciter list, grouped by qiraah: each imam's first riwayah section carries the
    /// qiraah-level header (name + riwayat-count pill) stacked above its own riwayah header, so
    /// the sections, row identities, and scroll targets stay exactly as the flat list had them.
    @ViewBuilder
    private var qiraahGroupedReciterSections: some View {
        ForEach(qiraahGroupedSections) { cluster in
            ForEach(Array(cluster.sections.enumerated()), id: \.element.id) { index, section in
                if section.isQiraah {
                    Section(header: VStack(alignment: .leading, spacing: 10) {
                        if index == 0, let teacher = cluster.teacher {
                            QiraahGroupSectionHeader(
                                teacher: teacher,
                                teacherArabic: cluster.teacherArabic ?? "",
                                riwayahCount: cluster.sections.count
                            )
                        }

                        QiraahReciterSectionHeader(title: section.title, arabic: section.arabic ?? "", count: section.reciters.count)
                    }, footer: Group {
                        // Hafs stays at the top of the list in its own style sections rather than
                        // under this Asim header - this footer is what says so.
                        if section.id == "shubah" {
                            Text("All reciters above are Hafs an 'Asim (default).")
                        }
                        #if os(iOS)
                        // Why these are heard without a hamzah the page writes (Abu, 2026-12-29).
                        if let note = Self.riwayahTagBySectionID[section.id].flatMap(QiraatHamzah.recordingNote) {
                            Text(note)
                        }
                        #endif
                    }) {
                        reciterButtons(section.reciters, qiraah: true)
                    }
                    .id("search-qiraah-\(section.id)")
                } else {
                    reciterSection(section)
                }
            }
        }
    }

    #if os(watchOS)
    private func watchQiraatToggle(_ title: LocalizedStringKey, open: Bool) -> some View {
        HStack(spacing: WatchScreen.chipGap) {
            AccentIconChip(systemImage: "character.book.closed.fill.ar")

            Text(title)
                .font(.caption2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.secondary)
                .rotationEffect(.degrees(open ? 180 : 0))
                .accessibilityHidden(true)
        }
        .foregroundColor(settings.accentColor.color)
        .contentShape(Rectangle())
    }
    #endif

    private func searchResultsBanner() -> some View {
        HStack(spacing: 10) {
            Text(searchResultTitle)

            Spacer()

            Text("\(searchResultCount)")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(settings.accentColor.color)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .contentSurface()
                .padding(.vertical, -16)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var noSearchResultsView: some View {
        EmptyStateView("No reciters matched your search.", symbol: "magnifyingglass", size: .page)

        // What may be hiding the reciter, since neither switch is on screen during a search: "Warsh" found
        // nobody until Other Qiraat Reciters had been opened (2026-12-26).
        #if os(iOS)
        if showDownloadedOnly {
            Button {
                settings.hapticFeedback()
                withAnimation(.easeInOut) { showDownloadedOnly = false }
            } label: {
                Label("All Reciters", systemImage: "person.2")
                    .foregroundColor(settings.accentColor.color)
            }
        }
        #endif
        if !settings.showQiraahDetails {
            Button {
                settings.hapticFeedback()
                withAnimation(.easeInOut) { settings.showQiraahDetails = true }
            } label: {
                Label("Show Other Qiraat Reciters", systemImage: "character.book.closed.fill.ar")
                    .foregroundColor(settings.accentColor.color)
            }
        }
    }

    private var reciterSearchControlsInset: some View {
        #if os(iOS)
        SearchBar(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), placeholder: String(localized: "Search reciters"))
            .givesWayToSavedSelection(.reciters)
        #else
        EmptyView()
        #endif
    }

    private func normalized(_ value: String) -> String {
        let folded = value
            .foldedForLatinSearch
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // Foundation's diacritic folding leaves Arabic's harakat in place, so a typed "ورش" never
        // found the riwayah header "وَرش عَن نَافِع". Arabic takes the app's search fold instead (the
        // marks dropped, the hamza carriers and alif forms made one), on the query and on every name
        // it is held against alike.
        return folded.containsArabicScript ? settings.cleanSearch(folded, whitespace: true) : folded
    }

    private func isGeneralQiraahSearch(_ query: String) -> Bool {
        Self.qiraahSearchKeywords.contains { query.contains($0) }
    }

    private func isGeneralHafsSearch(_ query: String) -> Bool {
        Self.hafsSearchKeywords.contains { query.contains($0) }
    }

    private func matchesSectionTitle(_ section: ReciterSectionGroup, query: String) -> Bool {
        guard !query.isEmpty else { return false }
        return normalized(section.title).containsAny(of: LatinSpelling.alternatives(of: query))
            || normalized(section.arabic ?? "").contains(query)
    }

    private func reciterMatchesSearch(_ reciter: Reciter, query: String) -> Bool {
        guard !query.isEmpty else { return false }
        let spellings = LatinSpelling.alternatives(of: query)
        if normalized(reciter.name).containsAny(of: spellings) || normalized(reciter.displayName).containsAny(of: spellings) { return true }
        // The other names he is known and searched by (see `ReciterSpelling`).
        if ReciterSpelling.otherNames(for: reciter).contains(where: { normalized($0).containsAny(of: spellings) }) { return true }
        return riwayahMatchesSearch(of: reciter, query: query)
    }

    /// The riwayah a reciter reads, by name (Abu, 2026-10-31: "allow me to search Arabic riwayaat for
    /// reciters"). In Arabic, the riwayah and its imam: "ورش" or "نافع" find Warsh's reciters, and
    /// "حفص" or "عاصم" the Hafs ones, which sit in sections with no Arabic header to match. In Latin
    /// only the narrator's own name ("hafs"), from three letters: the other riwayat are found by their
    /// section titles ("WARSH AN NAFI"), and "asi" listing every Hafs reciter would bury the names.
    private func riwayahMatchesSearch(of reciter: Reciter, query: String) -> Bool {
        let riwayah = Settings.Riwayah.option(for: reciter.qiraah ?? Settings.Riwayah.hafsTag)
        if query.containsArabicScript {
            return normalized(riwayah.arabic).contains(query) || normalized(riwayah.teacherArabic).contains(query)
        }
        guard query.count >= 3, let narrator = normalized(riwayah.label).split(separator: " ").first else { return false }
        return LatinSpelling.alternatives(of: query).contains(where: narrator.hasPrefix)
    }

    /// Entry point for a reciter tap. A reciter with no ayah feed (ayahs fall back to Minshawi) is
    /// explained ONCE, here at selection time - never again while playing. Everything else applies
    /// immediately.
    private func handleReciterTap(_ reciter: Reciter) {
        if QuranPlayer.shared.needsMinshawiFallbackNotice(for: reciter) {
            pendingMinshawiReciter = reciter
        } else if reciter.ayahMurattalStyleNote != nil {
            // Mujawwad/Muallim variant with no true per-ayah recording in that style - confirm the ayah
            // audio will be this reciter's own Murattal.
            pendingMurattalStyleReciter = reciter
        } else {
            applyReciterSelection(reciter)
        }
    }

    private func applyReciterSelection(_ reciter: Reciter) {
        withAnimation {
            let selectedImmediately = selectReciter(reciter)
            if selectedImmediately && dismissAfterSelectingReciter {
                presentationMode.wrappedValue.dismiss()
            }
        }
    }

    @discardableResult
    private func selectReciter(_ reciter: Reciter) -> Bool {
        settings.setSelectedReciter(reciter)

        #if os(iOS)
        // A card at the row that was tapped, the same one Play raises (`RiwayahQuestion`).
        if let mismatch = RiwayahQuestion.mismatch(of: reciter) {
            RiwayahQuestion.ask(mismatch, reciter: reciter, plays: false) {
                if dismissAfterSelectingReciter { presentationMode.wrappedValue.dismiss() }
            }
            return false
        }
        return true
        #else
        let targetQiraahTag = resolvedQiraahTag(for: reciter)
        if !isSupportedQiraahForText(targetQiraahTag) {
            pendingQiraahReciter = reciter
            pendingDisplayQiraahTag = targetQiraahTag
            return false
        }

        if settings.displayQiraahForArabic != targetQiraahTag {
            pendingQiraahReciter = reciter
            pendingDisplayQiraahTag = targetQiraahTag
            return false
        }

        pendingQiraahReciter = nil
        pendingDisplayQiraahTag = nil
        return true
        #endif
    }

    #if os(watchOS)
    private func confirmPendingQiraahSelection() {
        guard pendingQiraahReciter != nil else { return }

        if pendingRequestedQiraahIsUnsupported {
            self.pendingQiraahReciter = nil
            self.pendingDisplayQiraahTag = nil

            if dismissAfterSelectingReciter {
                presentationMode.wrappedValue.dismiss()
            }
            return
        }

        settings.displayQiraah = pendingDisplayQiraahTag ?? Settings.Riwayah.hafsTag
        self.pendingQiraahReciter = nil
        self.pendingDisplayQiraahTag = nil

        if dismissAfterSelectingReciter {
            presentationMode.wrappedValue.dismiss()
        }
    }

    private func declinePendingQiraahSelection() {
        pendingQiraahReciter = nil
        pendingDisplayQiraahTag = nil

        if dismissAfterSelectingReciter {
            presentationMode.wrappedValue.dismiss()
        }
    }
    #endif

    private func hideQiraahDetails() {
        if settings.isHafsDisplay {
            withAnimation(.easeInOut) {
                settings.showQiraahDetails = false
            }
        } else {
            settings.showQiraahDetails = true
            confirmHideQiraahDetails = true
        }
    }

    /// `hideQiraahDetails`'s question, on the Hide Other Qiraat Reciters button that asks it, so the
    /// dialog comes out of it (Abu, 2026-12-12).
    private func convertToHafsDialog<Anchor: View>(on anchor: Anchor) -> some View {
        anchor.confirmationDialog("Convert Qiraah to Hafs an Asim?", isPresented: $confirmHideQiraahDetails, titleVisibility: .visible) {
            Button("Convert to Hafs") {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    settings.displayQiraah = Settings.Riwayah.hafsTag
                    settings.showQiraahDetails = false
                }
            }

            Button("Cancel", role: .cancel) {}
        }
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            List {
                Group {
                if !isSearchingReciters { translationAudioSection }
                if isSearchingReciters {
                    searchResultsBanner()

                    if searchResultSections.isEmpty {
                        noSearchResultsView
                    } else {
                        ForEach(searchResultSections) { section in
                            reciterSection(section)
                        }
                    }
                } else {
                    if !favoriteReciters.isEmpty {
                        Section(header: SectionPillHeader(title: String(localized: "FAVORITES"), count: favoriteReciters.count,
                                                          icon: "star.fill", accentTitle: true,
                                                          selectButton: SavedSelectButton(.reciters, ids: favoriteReciters.map(\.id)))) {
                            // Prefixed like the featured Minshawi rows: a favorite is ALSO listed in its
                            // own section further down, and two rows sharing one view id is what made
                            // `scrollTo` unreliable for a favorited reciter.
                            reciterButtons(favoriteReciters, idPrefix: Self.favoriteRowIDPrefix, saved: .reciters)
                        }
                    }

                    Section {
                        randomReciterButton
                    }

                    #if os(iOS)
                    Section(header: Text("DOWNLOADED SURAHS")) {
                        Picker("Reciter Filter", selection: $showDownloadedOnly) {
                            Text("All Reciters").tag(false)
                            Text("Downloaded Only").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: showDownloadedOnly) { _ in settings.hapticFeedback() }

                        VStack(alignment: .leading, spacing: 10) {
                            Text(String(localized: "Downloads are full-reciter packages (all 114 surahs).").localizedDigits)
                                .font(.caption)
                                .foregroundColor(.primary)
                                .padding(.vertical, 2)

                            Text("Ayah download is not supported, only surah download.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.vertical, 2)
                        }

                        let downloadedCount = uniqueDownloadedReciterCount
                        Text("Downloaded reciters: \(downloadedCount)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 2)

                        if downloadedCount > 0 {
                            Button(role: .destructive) {
                                settings.hapticFeedback()
                                confirmDeleteAllDownloads = true
                            } label: {
                                Label("Delete All Downloads", systemImage: "trash.fill")
                                    .frame(maxWidth: .infinity)
                                    .foregroundColor(.red)
                                    .tint(.red)
                            }
                            .buttonStyle(.borderless)
                            .font(.caption.weight(.semibold))
                            .confirmationDialog("Delete All Downloads", isPresented: $confirmDeleteAllDownloads, titleVisibility: .visible) {
                                Button("Remove Downloads", role: .destructive) {
                                    settings.hapticFeedback()
                                    withAnimation(.easeInOut) { downloadManager.deleteAllDownloads() }
                                }
                            } message: {
                                Text("Every downloaded recitation is removed. You can still stream them, or download again at any time.")
                            }
                        }
                    }
                    #endif

                    if !filteredReciters(recitersMinshawi).isEmpty {
                        Section(header: Text("MUHAMMAD SIDDIQ AL-MINSHAWI")) {
                            // Prefixed ids: these same reciters also appear in their style sections below, so
                            // the featured copies must carry distinct view identities.
                            reciterButtons(filteredReciters(recitersMinshawi), idPrefix: "featured-minshawi")
                        }
                    }
                    
                    if !filteredReciters(recitersMujawwad, excludingFeaturedMinshawi: shouldHideDuplicateMinshawiEntries).isEmpty {
                        Section(header: Text("SLOW & MELODIC (MUJAWWAD)")) {
                            reciterButtons(filteredReciters(recitersMujawwad, excludingFeaturedMinshawi: shouldHideDuplicateMinshawiEntries))
                        }
                    }

                    if !filteredReciters(recitersMuallim, excludingFeaturedMinshawi: shouldHideDuplicateMinshawiEntries).isEmpty {
                        Section(header: Text("TEACHING (MUALLIM)")) {
                            reciterButtons(filteredReciters(recitersMuallim, excludingFeaturedMinshawi: shouldHideDuplicateMinshawiEntries))
                        }
                    }

                    // The first group carries the style's own header above its own, as a qiraah's first
                    // riwayah does (`qiraahGroupedReciterSections`).
                    ForEach(murattalGroupedSections) { group in
                        Section(header: VStack(alignment: .leading, spacing: 10) {
                            if group.id == murattalGroupedSections.first?.id {
                                MurattalStyleHeader(count: murattalRecitersFiltered.count)
                            }

                            MurattalSectionHeader(title: group.title, subtitle: group.subtitle)
                        }) {
                            reciterButtons(group.reciters)
                        }
                    }
                    
                    #if os(iOS)
                    if !showDownloadedOnly {
                        if settings.showQiraahDetails {
                            Section {
                                convertToHafsDialog(on: Button {
                                    settings.hapticFeedback()
                                    hideQiraahDetails()
                                } label: {
                                    HStack {
                                        Label("Hide Other Qiraat Reciters", systemImage: "character.book.closed.fill.ar")

                                        Spacer()

                                        Image(systemName: "chevron.up")
                                    }
                                    .foregroundColor(settings.accentColor.color)
                                })
                            }
                            
                            Section(header: Text("ABOUT QIRAAT"), footer: Text("Play Ayahs is unsupported for other qiraat. For full surahs, you can choose reciters by riwayah. If you play a surah while viewing a different qiraah on screen, the reciter may be in another riwayah, so the audio may not match the text you see. For beginners, staying with Hafs an Asim for both reading and listening is recommended.")) {
                                Text("""
                                The Quran was revealed by Allah in seven Ahruf (modes) to make recitation easy for the Muslims. From these, the 10 Qiraat (recitations) were preserved, where they are all mass-transmitted and authentically traced back to the Prophet ﷺ through unbroken chains of narration.

                                The Qiraat are not different Qurans; they are different prophetic ways of reciting the same Quran, letter for letter, word for word, agreeing in meaning and message, never contradicting one another.

                                To learn more about the 7 Ahruf and the 10 Qiraat, see below and in Al-Islam View > Islamic Pillars and Basics.
                                """)
                                .font(.subheadline)
                                .foregroundColor(.primary)

                                NavigationLink(destination: LazyDestination { AhrufView() }) {
                                    Text("The 7 Ahruf (Modes)")
                                }
                                .font(.subheadline)

                                NavigationLink(destination: LazyDestination { QiraatView() }) {
                                    Text("The 10 Qiraat (Recitations)")
                                }
                                .font(.subheadline)

                                Text("**All recitations above are *Hafs an Asim*, the most common and widespread Qiraah in the world today.**")
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                                    .padding(.top, 4)
                                
                                Text("All reciters below are available only for full surahs. Play Ayahs is unsupported for other qiraat.")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .padding(.top, 4)
                            }
                            
                            qiraahGroupedReciterSections
                        } else {
                            Section {
                                Button {
                                    settings.hapticFeedback()
                                    withAnimation(.easeInOut) {
                                        settings.showQiraahDetails = true
                                    }
                                } label: {
                                    HStack {
                                        Label("Show Other Qiraat Reciters", systemImage: "character.book.closed.fill.ar")
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.down")
                                    }
                                    .foregroundColor(settings.accentColor.color)
                                }
                            }
                        }
                    } else {
                        // Downloaded Only: the downloaded reciters of the other riwayat too, without the
                        // page's words about the qiraat. The whole block was left out, so the page said
                        // "1 downloaded reciter" over a list with none (2026-12-26).
                        qiraahGroupedReciterSections
                    }
                    #else
                    // The readings' own story is the two pages these rows open. Told here it was four
                    // screens of text in the middle of a list of names.
                    if settings.showQiraahDetails {
                        Section(header: Text("OTHER QIRAAT"), footer: Text("All reciters below are available only for full surahs. Play Ayahs is unsupported for other qiraat.")) {
                            convertToHafsDialog(on: Button {
                                settings.hapticFeedback()
                                hideQiraahDetails()
                            } label: {
                                watchQiraatToggle("Hide Other Qiraat Reciters", open: true)
                            })

                            NavigationLink(destination: LazyDestination { AhrufView() }) {
                                WatchIndexRow(String(localized: "The 7 Ahruf (Modes)"), systemImage: "7.circle.fill")
                            }

                            NavigationLink(destination: LazyDestination { QiraatView() }) {
                                WatchIndexRow(String(localized: "The 10 Qiraat (Recitations)"), systemImage: "10.circle.fill")
                            }
                        }

                        qiraahGroupedReciterSections
                    } else {
                        Section {
                            Button {
                                settings.hapticFeedback()
                                withAnimation(.easeInOut) {
                                    settings.showQiraahDetails = true
                                }
                            } label: {
                                watchQiraatToggle("Show Other Qiraat Reciters", open: false)
                            }
                        }
                    }
            #endif
                }
            }
            .themedListRowBackground()
        }
            .navigationTitle("Select Reciter")
            #if os(iOS)
            .currentReciterSubtitle(settings.currentReciterDisplayName)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { translationAudioMenu }
            }
            .sheet(item: $surahsOf) { ReciterSurahsView(reciter: $0) }
            #if DEBUG
            // `-openReciterSurahs` opens the first reciter's surahs over the list.
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-openReciterSurahs") else { return }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                surahsOf = recitersMinshawi.first
            }
            #endif
            // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
            // added first sits nearest the content and later ones go underneath it. With the bar first, the
            // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
            .applyConditionalListStyle()
            .adaptiveSafeArea(edge: .bottom) {
                reciterSearchControlsInset
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
            #elseif os(watchOS)
            .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search"))
            #endif
            #if os(watchOS)
            // The watch has no floating bottom bar to order against, so it is styled here.
            .applyConditionalListStyle()
            #endif
            #if os(watchOS)
            .questionDialog(qiraahChangeDialogTitle, isPresented: Binding(
                get: { pendingQiraahReciter != nil },
                set: {
                    if !$0 {
                        pendingQiraahReciter = nil
                        pendingDisplayQiraahTag = nil
                    }
                }
            ), titleVisibility: .visible) {
                Button(pendingRequestedQiraahIsUnsupported ? String(localized: "Yes, Keep Current Quran Text") : String(localized: "Confirm and Change")) {
                    settings.hapticFeedback()
                    confirmPendingQiraahSelection()
                }

                Button(pendingRequestedQiraahIsUnsupported ? String(localized: "Cancel Selection") : String(localized: "No, Don't Change Qiraah")) {
                    settings.hapticFeedback()
                    declinePendingQiraahSelection()
                }
            } message: {
                Text(qiraahChangeDialogMessage)
            }
            #endif
            .questionDialog("Ayahs Will Use Minshawi (Murattal)", isPresented: Binding(
                get: { pendingMinshawiReciter != nil },
                set: { if !$0 { pendingMinshawiReciter = nil } }
            ), titleVisibility: .visible) {
                Button("Select This Reciter") {
                    settings.hapticFeedback()
                    if let reciter = pendingMinshawiReciter {
                        pendingMinshawiReciter = nil
                        // Recorded on CONFIRM only - a cancelled pick must ask again next time.
                        QuranPlayer.shared.confirmMinshawiFallbackNotice(for: reciter)
                        applyReciterSelection(reciter)
                    }
                }

                Button("Cancel", role: .cancel) {
                    pendingMinshawiReciter = nil
                }
            } message: {
                Text(QuranPlayer.shared.minshawiFallbackNoticeMessage(for: pendingMinshawiReciter))
            }
            .questionDialog("Ayahs Play in Murattal", isPresented: Binding(
                get: { pendingMurattalStyleReciter != nil },
                set: { if !$0 { pendingMurattalStyleReciter = nil } }
            ), titleVisibility: .visible) {
                Button("Select This Reciter") {
                    settings.hapticFeedback()
                    if let reciter = pendingMurattalStyleReciter {
                        pendingMurattalStyleReciter = nil
                        applyReciterSelection(reciter)
                    }
                }

                Button("Cancel", role: .cancel) {
                    pendingMurattalStyleReciter = nil
                }
            } message: {
                Text("\(pendingMurattalStyleReciter?.displayName ?? String(localized: "This reciter")) has no separate ayah-by-ayah recording in this style, so individual ayahs and custom ranges will play in \(pendingMurattalStyleReciter?.ayahMurattalStyleNote?.markedName ?? String(localized: "Murattal")). Full-surah playback is unaffected.")
            }
            .onChange(of: pendingScrollToReciterID) { id in
                guard let id else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation {
                        scrollProxy.scrollTo(id, anchor: .top)
                        pendingScrollToReciterID = nil
                    }
                }
            }
            .onAppear {
                settings.migrateLegacyReciterIdIfNeeded()

                _ = withAnimation {
                    settings.revertToDefaultReciterIfMissing()
                }

                #if os(iOS)
                // In this order each reciter's folder is read once: the first refreshes the reciters already
                // known, the second loads the ones that are not. The other way round, a first opening read
                // every folder twice (2026-12-26).
                downloadManager.purgeIncompleteReciterDownloads()
                downloadManager.ensureStatesLoaded(for: reciters)
                #endif

                if autoScrollToInitialSelection && !didAutoScrollToSelection {
                    let target = reciterListScrollTargetID
                    didAutoScrollToSelection = true

                    pageOpening.whenBuilt {
                        withAnimation {
                            scrollProxy.scrollTo(target, anchor: .top)
                        }
                    }
                }
            }
        }
    }

    private func filteredReciters(_ list: [Reciter], excludingFeaturedMinshawi: Bool = false) -> [Reciter] {
        let baseList = excludingFeaturedMinshawi
            ? list.filter { !recitersMinshawi.contains($0) }
            : list

        #if os(iOS)
        guard showDownloadedOnly else { return baseList }
        return baseList.filter { downloadManager.stateSnapshot(for: $0).completedSurahs > 0 }
        #else
        return baseList
        #endif
    }

    #if os(iOS)
    private var uniqueDownloadedReciterCount: Int {
        var seen = Set<String>()
        return reciters.reduce(into: 0) { count, reciter in
            guard downloadManager.stateSnapshot(for: reciter).completedSurahs > 0 else { return }
            guard seen.insert(reciter.id).inserted else { return }
            count += 1
        }
    }

    private var shouldHideDuplicateMinshawiEntries: Bool {
        // Minshawi is shown BOTH in his own featured section AND in the Mujawwad/Muallim/Murattal style
        // section his variant belongs to (each variant naturally lives in exactly one style section). The
        // featured section's rows carry a section-prefixed view id (see `reciterButtons(idPrefix:)`) so the
        // two copies never collide in the List; selection/favorites stay keyed on the bare reciter id, so
        // toggling either instance lights up both.
        false
    }
    #else
    private var shouldHideDuplicateMinshawiEntries: Bool {
        false
    }
    #endif

    /// A reciter tagged with a section-scoped view id. Minshawi appears in his own featured section AND in
    /// his style section, so the two copies must carry distinct SwiftUI identities (`idPrefix`) even though
    /// they wrap the same `Reciter` (selection/favorites stay keyed on the bare `reciter.id`).
    private struct KeyedReciterRow: Identifiable {
        let id: String
        let reciter: Reciter
    }

    @ViewBuilder
    private func reciterButtons(_ list: [Reciter], qiraah: Bool = false, idPrefix: String = "", saved: SavedKind? = nil) -> some View {
        ForEach(list.map { KeyedReciterRow(id: idPrefix.isEmpty ? $0.id : "\(idPrefix)|\($0.id)", reciter: $0) }) { item in
            reciterRow(item.reciter, qiraah: qiraah)
                .picksSaved(saved, id: item.reciter.id, name: item.reciter.name)
                .id(item.id)
        }
    }

    @ViewBuilder
    private func reciterSection(_ section: ReciterSectionGroup) -> some View {
        if section.isQiraah {
            Section(header: QiraahReciterSectionHeader(title: section.title, arabic: section.arabic ?? "", count: section.reciters.count)) {
                reciterButtons(section.reciters, qiraah: true)
            }
            .id("search-qiraah-\(section.id)")
        } else {
            Section(header: Text(section.title)) {
                // The featured Minshawi section's rows are prefixed so they never collide with the same
                // reciters shown in their style sections.
                reciterButtons(section.reciters, idPrefix: section.id == "minshawi" ? "featured-minshawi" : "")
            }
        }
    }

    private var randomReciterButton: some View {
        Button {
            settings.hapticFeedback()
            withAnimation {
                settings.setRandomReciterMode()
            }
            #if os(watchOS)
            presentationMode.wrappedValue.dismiss()
            #elseif os(iOS)
            if dismissAfterSelectingReciter {
                presentationMode.wrappedValue.dismiss()
            }
            #endif
        } label: {
            VStack(alignment: .leading) {
                HStack {
                    Label(Settings.randomReciterDisplayName, systemImage: "shuffle")
                        .foregroundColor(settings.reciter == Settings.randomReciterName ? settings.accentColor.color : .primary)
                    
                    Spacer()
                    
                    Image(systemName: "checkmark")
                        .foregroundColor(settings.accentColor.color)
                        .opacity(settings.reciter == Settings.randomReciterName ? 1 : 0)
                }
                .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
                .padding(.vertical, WatchMetric.pick(4, watch: 0))
                
                Text("A new reciter is chosen at random for every session.")
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, WatchMetric.pick(2, watch: 0))
            }
        }
        .id(Settings.randomReciterName)
    }

    @ViewBuilder
    private func reciterRow(_ reciter: Reciter, qiraah: Bool) -> some View {
        #if os(iOS)
        ReciterRow(
            reciter: reciter,
            qiraah: qiraah,
            isFavorite: settings.isReciterFavorite(reciterID: reciter.id),
            isSelected: isSelectedReciter(reciter),
            downloadState: downloadManager.stateSnapshot(for: reciter),
            accentColor: settings.accentColor,
            searchQuery: searchText,
            onSelect: {
                settings.hapticFeedback()
                handleReciterTap(reciter)
            },
            onScrollToReciter: {
                settings.hapticFeedback()
                requestScrollToReciter(reciter)
            },
            onChooseSurahs: {
                settings.hapticFeedback()
                surahsOf = reciter
            }
        )
        .equatable()
        #else
        WatchReciterRow(
            reciter: reciter,
            qiraah: qiraah,
            isSelected: isSelectedReciter(reciter),
            accentColor: settings.accentColor,
            onSelect: {
                settings.hapticFeedback()
                withAnimation {
                    let selectedImmediately = selectReciter(reciter)
                    if selectedImmediately {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            },
            onToggleFavorite: {
                settings.hapticFeedback()
                settings.toggleReciterFavorite(reciterID: reciter.id)
            }
        )
        #endif
    }
}

#if os(iOS)
/// One thing a reciter in the list cannot do (`ReciterRow.limits`).
private enum ReciterLimit: Identifiable {
    case surahsOnly, murattalAyahs, incomplete
    var id: Self { self }

    var color: Color {
        switch self {
        case .surahsOnly: return .red
        case .murattalAyahs: return .orange
        case .incomplete: return .purple
        }
    }

    /// The name of its explanation, in the row's menu and on the card.
    var title: String {
        switch self {
        case .surahsOnly, .murattalAyahs: return String(localized: "Reciter Type")
        case .incomplete: return String(localized: "Incomplete Mushaf")
        }
    }
}

private struct ReciterRow: View, Equatable {
    // Plain references, NOT @ObservedObject: every value this row RENDERS arrives as an input (the
    // `downloadState` snapshot included), and the manager/settings are only touched from tap actions.
    // Observing the manager here meant every progress byte-tick re-rendered every visible row - the
    // Equatable snapshot the parent already passes couldn't skip anything.
    private var settings: Settings { .shared }
    private var downloadManager: ReciterDownloadManager { .shared }

    let reciter: Reciter
    let qiraah: Bool
    let isFavorite: Bool
    let isSelected: Bool
    let downloadState: ReciterDownloadManager.DownloadState
    let accentColor: AccentColor
    /// Compared alongside `accentColor`: for the `.custom` accent, `.color` resolves through this hex,
    /// so an edit to it must fail `==` - this row observes nothing, and comparing only the enum case
    /// left visible rows on the old tint until they scrolled off.
    var customAccentHex: String = Settings.shared.customAccentColorHex
    let searchQuery: String
    let onSelect: () -> Void
    let onScrollToReciter: () -> Void
    /// Opens the page that downloads surahs one by one (ReciterSurahsView.swift).
    let onChooseSurahs: () -> Void

    @State private var confirmDownload = false
    @State private var confirmRemoval = false
    /// The limit whose explanation is up, from the row's menu.
    @State private var explainedLimit: ReciterLimit?

    /// The closures are recreated per parent pass; identity lives in the value inputs. This is what
    /// lets the one row whose snapshot changed re-render while the rest skip their bodies.
    static func == (lhs: ReciterRow, rhs: ReciterRow) -> Bool {
        lhs.reciter.id == rhs.reciter.id
            && lhs.qiraah == rhs.qiraah
            && lhs.isFavorite == rhs.isFavorite
            && lhs.isSelected == rhs.isSelected
            && lhs.downloadState == rhs.downloadState
            && lhs.accentColor == rhs.accentColor
            && lhs.customAccentHex == rhs.customAccentHex
            && lhs.searchQuery == rhs.searchQuery
    }

    /// RECITER-LIST-ONLY caption (user rule: nowhere else). Minshawi has two Murattal recordings: the
    /// standard one, mp3quran's plain "minsh" mushaf, recorded in 1381 AH and the app's default reciter,
    /// and a later one recorded in 1387 AH, "(Alternate)" in its name. The years used to be in the titles;
    /// a caption under each says what the year and the default are (Abu, 2026-12-13: "put it as a caption
    /// and say what that is").
    private var listCaption: String? {
        guard reciter.qiraah == nil else { return nil }
        switch reciter.name {
        case Reciter.minshawiAyahFallbackName:
            return String(localized: "The reciter the app starts with. Recorded in 1381 AH (1961 CE).")
        case Reciter.minshawiAlternateName:
            return String(localized: "Another recording of his, made in 1387 AH (1967 CE).")
        default:
            return nil
        }
    }

    var body: some View {
        let hasDownloads = downloadState.completedSurahs > 0
        let isDownloading = downloadState.isDownloading
        let picked = downloadState.singleSurahs
        // Picked surahs measure themselves; only a whole reciter is measured against all of them.
        let overallProgress = picked.isEmpty
            ? min(max((Double(downloadState.completedSurahs) + downloadState.currentSurahProgress) / Double(max(downloadState.totalSurahs, 1)), 0), 1)
            : picked.reduce(0) { $0 + (downloadState.progressBySurah[$1] ?? 0) } / Double(picked.count)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .accessibilityLabel(isFavorite ? Text("Unfavorite") : Text("Favorite"))
                    .accessibilityAddTraits(.isButton)
                    .font(.body.weight(.semibold))
                    .foregroundColor(accentColor.color)
                    .onTapGesture {
                        settings.hapticFeedback()
                        // Asked first, like every other favorite (`RemovalConfirmation`, 2026-12-26).
                        if isFavorite {
                            RemovalConfirmation.present(
                                title: String(localized: "Remove from favorites?"),
                                message: reciter.displayName,
                                confirmTitle: String(localized: "Remove from Favorites")
                            ) { settings.toggleReciterFavorite(reciterID: reciter.id) }
                        } else {
                            withAnimation {
                                settings.toggleReciterFavorite(reciterID: reciter.id)
                            }
                        }
                    }

                VStack(alignment: .leading, spacing: 4) {
                    VStack(alignment: .leading, spacing: 2) {
                        HighlightedSnippet(
                            source: reciter.displayName,
                            term: searchQuery,
                            font: .subheadline,
                            accent: accentColor.color,
                            fg: isSelected ? accentColor.color : .primary
                        )
                            .multilineTextAlignment(.leading)

                        // The Settings caption's style (`SettingsCaption`): gray, wrapping. A
                        // snippet, so a search for the year lights it here too.
                        if let listCaption {
                            HighlightedSnippet(
                                source: listCaption.localizedDigits,
                                term: searchQuery,
                                font: .caption,
                                accent: accentColor.color,
                                fg: .secondary
                            )
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        limitLines
                    }

                    if isDownloading {
                        ProgressView(value: overallProgress)
                            .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)

                VStack(alignment: .trailing, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark")
                            .font(.body.weight(.semibold))
                            .foregroundColor(accentColor.color)
                            .opacity(isSelected ? 1 : 0)

                        if isDownloading {
                            // A few picked surahs on their way leave room to ask for more.
                            if !picked.isEmpty, missingSurahs > picked.count { downloadButton }
                            // Stops, and keeps every surah that has landed: it used to delete them too.
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.red)
                                .onTapGesture {
                                    settings.hapticFeedback()
                                    withAnimation { downloadManager.cancelDownload(for: reciter) }
                                }
                                .accessibilityLabel(Text("Stop"))
                                .accessibilityAddTraits(.isButton)
                        } else {
                            // The surahs still missing, whether or not some are here: a download stopped halfway
                            // had only the red button, and starting over was the way to finish it.
                            if missingSurahs > 0 { downloadButton }
                            if hasDownloads { removeButton }
                        }
                    }
                }
                .padding(.top, 4)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                onSelect()
            }
            .swipeActions(edge: .leading) {
                if !searchQuery.isEmpty { ScrollDownButton(action: onScrollToReciter) }
            }
            .swipeActions(edge: .trailing) {
                Button {
                    onScrollToReciter()
                } label: {
                    Label("Scroll to Reciter", systemImage: "arrow.down.circle")
                }
                .tint(.secondary)
            }
            .contextMenu {
                Text("Reciter Actions")
                    .foregroundStyle(.secondary)

                Button {
                    settings.hapticFeedback()
                    AppClipboard.copy(reciter.displayNameWithEnglishQiraah)
                } label: {
                    Label("Copy Name", systemImage: "doc.on.doc")
                }

                Button {
                    onScrollToReciter()
                } label: {
                    Label("Scroll to Reciter", systemImage: "arrow.down.circle")
                }

                if !reciter.surahLink.isEmpty {
                    Button(action: onChooseSurahs) {
                        Label("Choose Surahs to Download", systemImage: "icloud.and.arrow.down")
                    }
                }

                if !limits.isEmpty { Divider() }

                ForEach(limits) { limit in
                    Button {
                        settings.hapticFeedback()
                        explainedLimit = limit
                    } label: {
                        Label(limit.title, systemImage: "info.circle")
                    }
                }
            }

            if isDownloading {
                // The surah's place in this run, never its own number: surah 67 of the 24 still to fetch read
                // "Downloading surah 67 of 24" (2026-12-25).
                Text(pickedLine ?? String(localized: "Downloading surah \(min(max(downloadState.completedSurahs + 1, 1), max(downloadState.totalSurahs, 1))) of \(downloadState.totalSurahs) (\(Int(overallProgress * 100))%)"))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 2)
            }

            if hasDownloads {
                Text(verbatim: [
                    String(localized: "Storage used: \(downloadManager.storageText(bytes: downloadState.totalBytes))"),
                    isDownloading || missingSurahs == 0 ? nil
                        : String(localized: "\(downloadState.completedSurahs) of \(reciter.carriedSurahCount) surahs").localizedDigits,
                ].compactMap { $0 }.joined(separator: JoinSeparator.dot))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 2)
            }

            if let errorMessage = downloadState.errorMessage, !errorMessage.isEmpty {
                Text("Download error: \(errorMessage)")
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(.vertical, 2)
            }
        }
        .onAppear {
            downloadManager.ensureStateLoaded(for: reciter)
        }
    }

    private var missingSurahs: Int { max(0, reciter.carriedSurahCount - downloadState.completedSurahs) }

    /// What is on its way when surahs were picked one by one: the one by name, more by their number.
    private var pickedLine: String? {
        let picked = downloadState.singleSurahs
        guard let first = picked.first else { return nil }
        guard picked.count == 1, let surah = QuranData.shared.surah(first) else {
            return String(localized: "Downloading \(picked.count) surahs").localizedDigits
        }
        return String(localized: "Downloading \(surah.displayName) (\(Int((downloadState.progressBySurah[first] ?? 0) * 100))%)").localizedDigits
    }

    private var downloadButton: some View {
        Image(systemName: "icloud.and.arrow.down")
            .foregroundColor(.secondary)
            .padding(.trailing, downloadState.completedSurahs > 0 ? 6 : 0)
            .contentShape(Rectangle())
            .onTapGesture {
                settings.hapticFeedback()
                confirmDownload = true
            }
            .accessibilityLabel(Text("Download \(reciter.displayName)"))
            .accessibilityAddTraits(.isButton)
            // On the download button that asks, so the dialog comes out of it (Abu, 2026-12-12).
            .confirmationDialog("Download \(reciter.displayName)?", isPresented: $confirmDownload, titleVisibility: .visible) {
                Button(downloadState.completedSurahs > 0
                    ? String(localized: "Download the Other \(missingSurahs) Surahs")
                    : String(localized: "Download All \(reciter.carriedSurahCount) Surahs")) {
                    settings.hapticFeedback()
                    withAnimation {
                        downloadManager.beginDownloadAll(for: reciter)
                    }
                }

                if !reciter.surahLink.isEmpty {
                    Button("Choose Surahs", action: onChooseSurahs)
                }

                Button("Cancel", role: .cancel) {}
            } message: {
                Text(downloadState.completedSurahs > 0
                    ? String(localized: "\(downloadState.completedSurahs) of \(reciter.carriedSurahCount) surahs are already here. The rest download in the background and may use significant data and storage.")
                    : reciter.supportsAyahSegments
                    ? String(localized: "This downloads all \(reciter.carriedSurahCount) full-surah recitations for offline playback. This reciter also supports ayah segments, so individual ayahs and custom ranges then play offline too, cut from the downloaded surah. It runs in the background and may use significant data and storage.")
                    : String(localized: "This downloads all \(reciter.carriedSurahCount) full-surah recitations for offline playback; it does not download ayah-by-ayah audio. It runs in the background and may use significant data and storage."))
            }
    }

    /// Asks first, in the Storage page's words: a gigabyte that took an evening to download went at one tap.
    private var removeButton: some View {
        Image(systemName: "minus.circle")
            .foregroundColor(.red)
            .onTapGesture {
                settings.hapticFeedback()
                confirmRemoval = true
            }
            .accessibilityLabel(Text("Remove \(reciter.displayName)"))
            .accessibilityAddTraits(.isButton)
            .confirmationDialog("Remove \(reciter.displayName)?", isPresented: $confirmRemoval, titleVisibility: .visible) {
                Button("Remove Downloads", role: .destructive) {
                    settings.hapticFeedback()
                    withAnimation { downloadManager.deleteDownloads(for: reciter) }
                }
                Button("Choose Surahs", action: onChooseSurahs)
            } message: {
                Text("This frees \(downloadManager.storageText(bytes: downloadState.totalBytes)). You can still stream the reciter, or download again at any time.")
            }
    }

    /// What this reciter cannot do, a short line each under the name. A reciter whose surahs and single
    /// ayahs all play in their own voice has none, which is most of the list.
    ///
    /// Until 2026-12-21 this was a colored dot on every row and a key of five colors at the top (blue, green,
    /// orange, red, purple); Abu: "kind of confusing how can we make it simpler". Blue and green only said
    /// that everything works, so they are gone, and the other three say it in words beside their color.
    private var limits: [ReciterLimit] {
        var found: [ReciterLimit] = []
        // A riwayah's own sections never explain ayah playback: their ayahs play from the surahs.
        if !qiraah {
            if reciter.defaultToMinshawi {
                found.append(.surahsOnly)
            } else if reciter.ayahMurattalStyleNote != nil {
                found.append(.murattalAyahs)
            }
        }
        if reciter.carriedSurahCount < 114 { found.append(.incomplete) }
        return found
    }

    @ViewBuilder
    private var limitLines: some View {
        ForEach(limits) { limit in
            HStack(spacing: 5) {
                Circle()
                    .fill(limit.color)
                    .frame(width: 7, height: 7)

                Text(limitText(limit))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            // On the line that is explained, so the card comes out of it (Abu, 2026-12-12). A card and not a
            // dialog: it only explains, and its one button was an OK (2026-12-29).
            .cardPopover(isPresented: Binding(
                get: { explainedLimit == limit },
                set: { if !$0 { explainedLimit = nil } }
            )) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(limit.title)
                        .font(.headline)
                    Text(limitExplanation(limit).localizedDigits)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .popoverCardWidth(300)
            }
        }
    }

    private func limitText(_ limit: ReciterLimit) -> String {
        switch limit {
        case .surahsOnly: return String(localized: "Surahs only")
        case .murattalAyahs: return String(localized: "Ayahs play in Murattal")
        case .incomplete: return String(localized: "\(reciter.carriedSurahCount) of 114 surahs").localizedDigits
        }
    }

    private func limitExplanation(_ limit: ReciterLimit) -> String {
        switch limit {
        case .surahsOnly:
            return String(localized: "This reciter supports surahs only. Ayahs default to Minshawi (Murattal).")
        case .murattalAyahs:
            let style = reciter.ayahMurattalStyleNote?.markedName ?? String(localized: "Murattal")
            return reciter.supportsAyahSegments
                ? String(localized: "Streamed ayahs play in \(style). Download the surah to hear ayahs in this reciter's own voice, cut as offline ayah segments.")
                : String(localized: "Individual ayahs and custom ranges play in \(style).")
        case .incomplete:
            return String(localized: "This reciter has recorded \(reciter.carriedSurahCount) of the 114 surahs.\n\nSupports surahs \(reciter.carriedSurahRangesDescription.localizedDigits).")
        }
    }

}
#else
private struct WatchReciterRow: View {
    private let settings = Settings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let reciter: Reciter
    let qiraah: Bool
    let isSelected: Bool
    let accentColor: AccentColor
    let onSelect: () -> Void
    let onToggleFavorite: () -> Void

    /// The name, then a small line: its style ("Murattal"), which the names are stored with in
    /// parentheses, and "Surahs only" for a reciter who has no ayahs of their own. That used to be a
    /// sentence of four lines under each of them; choosing one still asks about exactly that first.
    private var nameParts: (name: String, detail: String?) {
        let full = reciter.displayName
        var name = full
        var details: [String] = []
        if full.hasSuffix(")"), let open = full.lastIndex(of: "("), open != full.startIndex {
            name = full[..<open].trimmingCharacters(in: .whitespaces)
            details.append(String(full[full.index(after: open)...].dropLast()))
        }
        if !qiraah && reciter.defaultToMinshawi { details.append(String(localized: "Surahs only")) }
        return (name, details.isEmpty ? nil : details.joined(separator: JoinSeparator.dot))
    }

    var body: some View {
        let parts = nameParts
        Button {
            onSelect()
        } label: {
            HStack(spacing: 6) {
                Button {
                    settings.hapticFeedback()
                    onToggleFavorite()
                } label: {
                    Image(systemName: settings.isReciterFavorite(reciterID: reciter.id) ? "star.fill" : "star")
                        .font(.footnote)
                        .foregroundColor(settings.isReciterFavorite(reciterID: reciter.id) ? .yellow : accentColor.color)
                        .frame(width: 24, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 0) {
                    Text(parts.name)
                        .font(.caption2)
                        .foregroundColor(isSelected ? accentColor.color : .primary)
                    if let detail = parts.detail {
                        Text(detail)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(accentColor.color)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

}
#endif
