import SwiftUI

#if os(iOS)

// MARK: - Hadith settings

/// What a hadith row shows: Arabic, English, the narrator line, and which Arabic face. Small enough to live
/// in a sheet off the Hadith tab rather than the app settings tree.
struct SettingsHadithView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The daily cards' Fajr switch, shared with Quran Settings (`dailyRolloverAtFajr`).
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// True when presented as a sheet (its own NavigationView + dismiss X); false when PUSHED from the
    /// Settings tab, where the surrounding navigation already provides the chrome.
    var presentedAsSheet: Bool = true
    /// One sub-screen shown ON ITS OWN, as the root of its stack: how every door into a sub-screen
    /// opens (a search result, a tip, a Need a Hand? door), never this root with the page pushed a beat
    /// later (`SettingsSearchDestinationView`).
    var standalonePage: SettingsHadithPage? = nil

    /// The sizes while a slider's thumb is down, for the hadith preview above it; nil reads the setting.
    @State private var liveArabicSize: Double?
    @State private var liveEnglishSize: Double?

    #if DEBUG
    /// Headless visual verification (no tap access on the dev machine): `-launchHadithSettingsReading`
    /// lands directly on the Reading View subpage. DEBUG builds only.
    @State private var autoOpenReadingView =
        ProcessInfo.processInfo.arguments.contains("-launchHadithSettingsReading")
    /// `-launchHadithSettingsArabic` / `-launchHadithSettingsEnglish`: the two font pages.
    @State private var autoOpenArabicText =
        ProcessInfo.processInfo.arguments.contains("-launchHadithSettingsArabic")
    @State private var autoOpenEnglishText =
        ProcessInfo.processInfo.arguments.contains("-launchHadithSettingsEnglish")
    #endif

    var body: some View {
        if let standalonePage {
            hadithPageDestination(standalonePage)
        } else if presentedAsSheet {
            SettingsSheetStack {
                settingsList
                    .navigationTitle("Hadith Settings")
                    .navigationBarTitleDisplayMode(.inline)
                    .sheetDismissToolbar()
                    #if DEBUG
                    .debugPushDestination(isPresented: $autoOpenReadingView) { readingViewDestination }
                    .debugPushDestination(isPresented: $autoOpenArabicText) { arabicTextDestination }
                    .debugPushDestination(isPresented: $autoOpenEnglishText) { englishTextDestination }
                    #endif
            }
        } else {
            settingsList
                .navigationTitle("Hadith Settings")
        }
    }

    /// "Use Device Text Size" for the hadith Arabic - pins it to the device's Dynamic Type body size
    /// (+2, the hadith default: `Settings.hadithArabicBodyOffset`), the Quran settings' exact pattern.
    /// Where the chain of narrators goes: the two switches behind the one picker.
    private enum ChainPlacement: Hashable { case above, below, hidden }

    private var chainPlacement: Binding<ChainPlacement> {
        Binding(
            get: {
                hadithSettings.hadithChainHidden ? .hidden : (hadithSettings.hadithChainFirst ? .above : .below)
            },
            set: { placement in
                settings.hapticFeedback()
                applyChainPlacement(placement)
            }
        )
    }

    /// The CHAIN OF NARRATORS footer: one line for the chosen place, as every segmented picker in
    /// Settings reads (Settings redesign phase 2).
    private var chainPlacementCaption: String {
        switch chainPlacement.wrappedValue {
        case .above: return String(localized: "Above the hadith, in smaller text")
        case .below: return String(localized: "Below the hadith, in smaller text")
        case .hidden: return String(localized: "Left out; the hadith's menu still opens it")
        }
    }

    private func applyChainPlacement(_ placement: ChainPlacement) {
        hadithSettings.hadithChainHidden = placement == .hidden
        if placement != .hidden { hadithSettings.hadithChainFirst = placement == .above }
    }

    /// The English Text page's Show English rule: one language always stays on.
    private var showEnglish: Binding<Bool> {
        Binding(
            get: { settings.showHadithEnglish },
            set: { newValue in
                settings.showHadithEnglish = newValue
                if !newValue && !settings.showHadithArabic {
                    settings.showHadithArabic = true
                }
            }
        )
    }

    private var useSystemArabicFontSize: Binding<Bool> {
        Binding(
            get: {
                let deviceSize = Double(UIFont.preferredFont(forTextStyle: .body).pointSize + Settings.hadithArabicBodyOffset)
                return settings.hadithArabicFontSize == deviceSize
            },
            set: { newValue in
                let deviceSize = Double(UIFont.preferredFont(forTextStyle: .body).pointSize + Settings.hadithArabicBodyOffset)
                settings.hadithArabicFontSize = newValue ? deviceSize : deviceSize + 1
            }
        )
    }

    /// "Use Device Text Size" for the hadith English - pins it to the device's Dynamic Type body size.
    private var useSystemEnglishFontSize: Binding<Bool> {
        Binding(
            get: {
                let systemBodySize = Double(UIFont.preferredFont(forTextStyle: .body).pointSize)
                return settings.hadithEnglishFontSize == systemBodySize
            },
            set: { newValue in
                let systemBodySize = Double(UIFont.preferredFont(forTextStyle: .body).pointSize)
                settings.hadithEnglishFontSize = newValue ? systemBodySize : systemBodySize + 1
            }
        )
    }

    /// The root, in Quran Settings' order (Docs/Product/Settings Redesign Design.md, 2026-12-13):
    /// ESSENTIALS, the doors, ON THE HADITH TAB, then Help & Tips; on the page-search scaffold, so
    /// "font" here finds the size sliders.
    private var settingsList: some View {
        SettingsScopedSearch(scope: .hadith, resolve: resolveSearchDestination) {
            EssentialsSection {
                SettingsToggle(String(localized: "Show English"), systemImage: "character.bubble.fill",
                               chipTint: SettingsTint.hadith, isOn: showEnglish)

                // The segmented control on Arabic Text, as a menu; its own binding sounds no haptic,
                // the row does.
                SettingsMenuRow(String(localized: "Chain of Narrators"), systemImage: "link",
                                tint: SettingsTint.hadith,
                                selection: Binding(get: { chainPlacement.wrappedValue }, set: { applyChainPlacement($0) })) {
                    Text("Above").tag(ChainPlacement.above)
                    Text("Below").tag(ChainPlacement.below)
                    Text("Hidden").tag(ChainPlacement.hidden)
                }

                // Explained on Reading View, where it stands again over its footer.
                gradesPicker

                SettingsToggle(String(localized: "Show Hadith of the Day"), systemImage: "sun.max.fill",
                               chipTint: SettingsTint.hadith, isOn: $hadithSettings.showHadithOfTheDay)
            }

            Section(header: Text("READING")) {
                hadithPageLink(.readingView) { readingViewDestination }
                hadithPageLink(.arabicText) { arabicTextDestination }
                hadithPageLink(.englishText) { englishTextDestination }
            }

            // The saved items to edit in bulk (2026-12-13), under what they are. This card was headed MORE
            // until 2026-12-21, as was one on every settings page (Design Grammar, section 8a).
            Section(header: Text("SAVED")) {
                hadithPageLink(.favorites) { favoritesAndBookmarksDestination }
            }

            // The tab's foldable sections, a switch each (TabSections.swift): YOUR SUMMARY and ABOUT
            // HADITH & THE SUNNAH, here because a section put away from the tab comes back only here.
            TabSectionsSettingsSection(area: .hadith)

            // The tutorial, the tips and the Need a Hand? questions, one door down (they took half
            // the page).
            HelpAndTipsRow(area: .hadith, resolve: resolveSearchDestination)
        }
    }

    /// Whose grading the app goes by (Abu, 2026-12-20: "can we make it where i can choose which person
    /// graded it like albani or maybe just have albani be the default?").
    private var gradesPicker: some View {
        SettingsMenuRow(String(localized: "Hadith Grades"), systemImage: "checkmark.seal.fill", tint: SettingsTint.hadith,
                        selection: HadithGrader.choice) {
            HadithGraderOptions()
        }
    }

    /// The HADITH GRADES footer: what the choice made does.
    private var gradesCaption: String {
        let grader = HadithGrader(rawValue: hadithSettings.hadithGrader) ?? .albani
        let rule = grader == .all
            ? String(localized: "Every grader counts. Where they differ, a hadith shows the range, from the lowest grade to the highest.")
            : String(localized: "Where graders differ, the app goes by \(grader.title), and by the next grader where \(grader.title) gave no grade. This is the grade the labels, filters and charts use.")
        return rule + " " + String(localized: "A hadith still lists every grader's own words. Sahih al-Bukhari and Sahih Muslim are sahih whoever you choose.")
    }

    private func hadithPageLink<Destination: View>(
        _ page: SettingsHadithPage,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink(destination: LazyDestination(build: destination)) {
            SettingsRowLabel(title: page.title, systemImage: page.systemImage, subtitle: page.caption, tint: SettingsTint.hadith)
        }
        .tint(settings.accentColor.color)
    }

    /// The sub-screen behind each root row, for the deep links and the page search.
    @ViewBuilder
    private func hadithPageDestination(_ page: SettingsHadithPage) -> some View {
        switch page {
        case .readingView: readingViewDestination
        case .arabicText: arabicTextDestination
        case .englishText: englishTextDestination
        case .favorites: favoritesAndBookmarksDestination
        }
    }

    /// The saved books, chapters and hadiths behind one row, a list each to edit: Quran Settings'
    /// Favorites and Bookmarks page for the Hadith side (Abu, 2026-12-13: consistency between the
    /// Quran and the Hadith). Hadith saves survive a settings reset as the Quran's do
    /// (`Settings.contentStorageKeys`), so the footer is the Quran page's.
    private var favoritesAndBookmarksDestination: some View {
        List {
            Group {
                Section {
                    hadithFavoritesLink(title: String(localized: "Edit Favorite Books"), systemImage: "star.fill", type: .book)
                    hadithFavoritesLink(title: String(localized: "Edit Favorite Chapters"), systemImage: "star.fill", type: .chapter)
                    hadithFavoritesLink(title: String(localized: "Edit Bookmarked Hadiths"), systemImage: "bookmark.fill", type: .hadith)
                } header: {
                    Text("SAVED ITEMS")
                } footer: {
                    Text("These are kept when you reset your settings, unless you choose to erase everything.")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(String(localized: "Favorites and Bookmarks"))
    }

    private func hadithFavoritesLink(title: String, systemImage: String, type: HadithFavoriteType) -> some View {
        NavigationLink {
            LazyDestination {
                HadithFavoritesView(type: type)
                    .accentColor(settings.accentColor.color)
            }
        } label: {
            SettingsRowLabel(title: title, systemImage: systemImage, tint: SettingsTint.hadith)
        }
        .tint(settings.accentColor.color)
    }

    private func resolveSearchDestination(_ destination: SettingsSearchEntry.Destination) -> AnyView? {
        if case .hadithPage(let page) = destination { return AnyView(hadithPageDestination(page)) }
        return nil
    }

    private var readingViewDestination: some View {
        List {
            Group {
                // The Quran tab's "Show Ayah of the Day", for the Hadith tab's tile (2026-09-21). This
                // is also where the tile's "Delete Forever" sends you to bring it back.
                Section(header: Text("HADITH TAB")) {
                    SettingsPictureToggle(String(localized: "Show Hadith of the Day"), isOn: $hadithSettings.showHadithOfTheDay, picture: .dailyCard)

                    // The Quran settings' switch, here too (2026-12-13): it already turns the Hadith
                    // of the Day over, and a reader looking for that looks here. One stored value.
                    // Fajr comes from the prayer calculation, which only an app with prayer times has.
                    #if HAS_ADHAN
                    SettingsToggle(String(localized: "Daily Cards Turn Over at Fajr"), caption: String(localized: "Every daily card in the app, on every tab, changes at Fajr instead of at midnight."), isOn: $systemSettings.dailyRolloverAtFajr)
                        .onChange(of: settings.dailyRolloverAtFajr) { _ in settings.dailyRolloverSwitchChanged() }
                    #endif
                }

                // In Reading View - not under Arabic Text - because it colors the name in BOTH scripts:
                // the Arabic الله and "Allah" in the English translation and narrator lines, like the Quran.
                Section(header: Text("READING")) {
                    SettingsToggle(String(localized: "Highlight Allah"), caption: String(localized: "The name of Allah in red, in Arabic and English"), isOn: $hadithSettings.highlightAllahNamesHadith)

                    // Abu, 2026-11-28: "for every Hadith mention how many chains and book it's in ...
                    // Add a setting ... to turn it off though but by default turn it on".
                    SettingsToggle(String(localized: "Show Chain Counts"), caption: String(localized: "How many chains and books carry each hadith"), isOn: $hadithSettings.showHadithChainCounts)

                    // Abu, 2026-12-13: "Should we include chapter headings?", then "I'm sure go ahead".
                    SettingsToggle(String(localized: "Show Chapter Headings"), caption: String(localized: "The compilers' chapter titles, in nine books"), isOn: $hadithSettings.showHadithChapterHeadings)
                }

                // The three switches above, on a hadith and the heading over it: the chapter reader's
                // own rows, so what it shows is what they do (Abu, 2026-12-14).
                Section(header: Text("PREVIEW")) {
                    HadithReadingPreview(showsHeading: true)
                        .padding(.vertical, 4)
                }

                Section(header: Text("HADITH GRADES"), footer: Text(gradesCaption)) {
                    gradesPicker
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Reading View")
    }

    private var arabicTextDestination: some View {
        List {
            Group {
                Section(header: Text("ARABIC TEXT")) {
                    SettingsToggle(String(localized: "Show Arabic"), isOn: Binding(
                        get: { settings.showHadithArabic },
                        set: { newValue in
                            settings.showHadithArabic = newValue
                            // Never allow both off - there would be nothing left to read.
                            if !newValue && !settings.showHadithEnglish {
                                settings.showHadithEnglish = true
                            }
                        }
                    ))

                    // Abu, 2026-12-13: "For hadith grading arabic by default have it off but people can
                    // turn it on". Under Show Arabic and gone with it, as the font and size are: the
                    // line stands with the Arabic it grades.
                    if settings.showHadithArabic {
                        SettingsPictureToggle(String(localized: "Show Grading in Arabic"),
                                              caption: String(localized: "Each grading in Arabic too, above the English"),
                                              isOn: $hadithSettings.showHadithArabicGrade, picture: .arabicGrading)
                    }
                }

                // Where the isnad sits (Abu, 2026-11-15: "For chain of narration put it at the top
                // not the bottom"): on, the default, the chain stands above the hadith, smaller and
                // secondary, in both languages; off, beneath it, as from 2026-11-02 until then.
                // Abu, 2026-12-01: "u think we should have an option to hide the chain? Not just for
                // sharing but overall": a third place for it, nowhere. One picker over the two
                // switches behind it (`hadithChainFirst`, `hadithChainHidden`). Outside the Arabic-only
                // block (2026-12-13): it moves the English chain too, so it stays with Arabic off.
                Section(header: Text("CHAIN OF NARRATORS"), footer: Text(chainPlacementCaption)) {
                    SettingsChoiceTiles([.init(ChainPlacement.above, String(localized: "Above")),
                                         .init(.below, String(localized: "Below")),
                                         .init(.hidden, String(localized: "Hidden"))],
                                        selected: chainPlacement.wrappedValue, choose: applyChainPlacement) { placement in
                        switch placement {
                        case .above: HadithChainPicture(place: .above)
                        case .below: HadithChainPicture(place: .below)
                        case .hidden: HadithChainPicture(place: .hidden)
                        }
                    }

                    if !hadithSettings.hadithChainHidden {
                        SettingsToggle(String(localized: "One-Line Chains"), caption: String(localized: "Only the start of each chain; a tap opens all of it"),
                                       isOn: $hadithSettings.hadithChainOneLine)
                    }
                }

                if settings.showHadithArabic {
                    // Where each face comes from is a door, as on the Quran's Arabic Text page: it was this
                    // section's footer, about ten lines long.
                    Section(header: Text("FONT")) {
                        #if os(iOS) && HAS_QURAN
                        OneArabicFontToggle()
                        if !islamSettings.oneArabicFont { IslamArabicFontTiles() }
                        #else
                        IslamArabicFontTiles()
                        #endif
                        #if os(iOS)
                        ArabicScriptsHistoryLink(tint: SettingsTint.hadith)
                        #endif
                    }

                    // The Quran settings' size controls, one for one: the hadith row as the preview
                    // (`HadithReadingPreview`, moving with the thumb), the slider, then the device-size
                    // switch, in a section of their own as on Arabic Text there.
                    Section(header: Text("SIZE")) {
                        VStack(alignment: .leading, spacing: 12) {
                            HadithReadingPreview(arabicSize: liveArabicSize)
                                .onChange(of: hadithSettings.hadithArabicFontSize) { _ in liveArabicSize = nil }

                            FontSizeSlider(String(localized: "Arabic Font Size"), value: $hadithSettings.hadithArabicFontSize, in: Settings.hadithArabicSizeRange,
                                           sample: nil,
                                           fontName: settings.hadithArabicWantsCustomFace ? settings.nonQuranArabicFontName : nil,
                                           glyph: "ب",
                                           onLiveChange: { liveArabicSize = $0 })

                            SettingsToggle(String(localized: "Use Device Text Size"), isOn: useSystemArabicFontSize)
                        }
                    }

                    // The Quran's Arabic Text page ends the same way (2026-12-13, the Quran and Hadith
                    // consistency pass): its most drastic, least recommended switches, last, under the
                    // same header and in the same words. Beginner Mode and Hide Dots joined Hide Tashkeel
                    // (Abu, 2026-12-20), the Quran's three letter switches for the hadith books: the aid
                    // first, then the two that take something away.
                    Section(header: Text("LETTERS AND MARKS")) {
                        // Each over its Off and On preview, in the hadith face and size, as on the Quran's
                        // page (2026-12-13), and with the other two switches as they are now: a preview is
                        // the hadiths' own Arabic with only its own switch changing (Abu, 2026-12-20).
                        SettingsPreviewToggle(String(localized: "Enable Arabic Beginner Mode"),
                                              caption: String(localized: "Puts a space between the letters of every word, so a new reader can tell each one apart."),
                                              isOn: $hadithSettings.hadithBeginnerMode,
                                              off: letters(Self.wordSample, beginner: false), on: letters(Self.wordSample, beginner: true),
                                              fontName: lettersPreviewFace, size: lettersPreviewSize)

                        // الأَعْمَالُ بِالنِّيَّاتِ: actions are by their intentions.
                        SettingsPreviewToggle(String(localized: "Hide Tashkeel and Signs"),
                                              caption: String(localized: "Takes off the vowel marks and signs, leaving bare letters. Not recommended for new readers."),
                                              isOn: $hadithSettings.hideHadithTashkeel,
                                              off: letters(Self.tashkeelSample, tashkeel: false), on: letters(Self.tashkeelSample, tashkeel: true),
                                              fontName: lettersPreviewFace, size: lettersPreviewSize)

                        // بِالنِّيَّاتِ: five dotted letters in one word.
                        SettingsPreviewToggle(String(localized: "Hide Dots"),
                                              caption: String(localized: "Draws the letters without their dots, the way the first manuscripts were written."),
                                              isOn: $hadithSettings.hideHadithDots,
                                              off: letters(Self.wordSample, dots: false), on: letters(Self.wordSample, dots: true),
                                              fontName: lettersPreviewFace, size: lettersPreviewSize)
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Arabic Text")
    }

    private static let tashkeelSample = "\u{0627}\u{0644}\u{0623}\u{064E}\u{0639}\u{0652}\u{0645}\u{064E}\u{0627}\u{0644}\u{064F} \u{0628}\u{0650}\u{0627}\u{0644}\u{0646}\u{0651}\u{0650}\u{064A}\u{0651}\u{064E}\u{0627}\u{062A}\u{0650}"
    /// بِالنِّيَّاتِ, the sample's second word: Hide Dots and Beginner Mode, one word so its spaced
    /// letters fit a tile.
    private static let wordSample = "\u{0628}\u{0650}\u{0627}\u{0644}\u{0646}\u{0651}\u{0650}\u{064A}\u{0651}\u{064E}\u{0627}\u{062A}\u{0650}"

    /// `sample` as the hadiths draw it now, with the one switch named set to Off or On.
    private func letters(_ sample: String, tashkeel: Bool? = nil, dots: Bool? = nil, beginner: Bool? = nil) -> String {
        Settings.hadithLetters(sample, tashkeel: tashkeel ?? hadithSettings.hideHadithTashkeel,
                               dots: dots ?? hadithSettings.hideHadithDots,
                               beginner: beginner ?? hadithSettings.hadithBeginnerMode)
    }

    private var lettersPreviewFace: String {
        settings.hadithArabicWantsCustomFace ? settings.nonQuranArabicFontName : Settings.systemArabicFontName
    }

    private var lettersPreviewSize: CGFloat {
        CGFloat(liveArabicSize ?? hadithSettings.hadithArabicFontSize)
    }

    private var englishTextDestination: some View {
        List {
            Group {
                // No separate narrator toggle: the narrator is part of the English text and
                // simply shows whenever English does - one less switch to reason about.
                Section(header: Text("ENGLISH TEXT")) {
                    SettingsToggle(String(localized: "Show English"), isOn: Binding(
                        get: { settings.showHadithEnglish },
                        set: { newValue in
                            settings.showHadithEnglish = newValue
                            if !newValue && !settings.showHadithArabic {
                                settings.showHadithArabic = true
                            }
                        }
                    ))
                }

                if settings.showHadithEnglish {
                    Section(header: Text("SIZE")) {
                        VStack(alignment: .leading, spacing: 12) {
                            HadithReadingPreview(englishSize: liveEnglishSize)
                                .onChange(of: hadithSettings.hadithEnglishFontSize) { _ in liveEnglishSize = nil }

                            FontSizeSlider(String(localized: "English Font Size"), value: $hadithSettings.hadithEnglishFontSize, in: Settings.hadithEnglishSizeRange,
                                           sample: nil,
                                           onLiveChange: { liveEnglishSize = $0 })

                            SettingsToggle(String(localized: "Use Device Text Size"), isOn: useSystemEnglishFontSize)
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("English Text")
    }

    // No "Fit Page" toggle anywhere here: hadith pages ALWAYS fit the screen (the pagination packs
    // whole hadiths per page at the chosen sizes) - unlike the mushaf, where fixed text per page
    // makes fitting a real choice.

}

// MARK: - Favorites and Bookmarks (Hadith)

enum HadithFavoriteType: Identifiable {
    case book, chapter, hadith
    var id: Self { self }
}

/// Bulk editor for the saved hadith items, the Quran's `FavoritesView` for the Hadith side (Abu,
/// 2026-12-13): favorite books, favorite chapters and bookmarked hadiths, with swipe to delete, the
/// pencil, and a Delete All that asks first, as every removal of a saved mark does
/// (`RemovalConfirmation`, `holdToConfirm`).
struct HadithFavoritesView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var userData = HadithUserData.shared
    @State private var editMode: EditMode = .inactive
    @State private var confirmingDeleteAll = false

    let type: HadithFavoriteType

    /// A favorite chapter, resolved before the ForEach so each row is one view by its type
    /// (see `OneRow`); a chapter whose book did not open keeps its row, named by the book.
    private struct ChapterLine: Identifiable {
        let key: String
        let book: HadithCatalogBook
        let title: String
        var id: String { key }
    }

    private var favoriteBooks: [HadithCatalogBook] {
        HadithCatalogBook.all.filter { userData.favoriteSlugs.contains($0.slug) }
    }

    /// In the shelf's order, then each book's chapter order.
    private var favoriteChapters: [ChapterLine] {
        let order = Dictionary(uniqueKeysWithValues: HadithCatalogBook.all.enumerated().map { ($1.slug, $0) })
        return userData.favoriteChapterKeys.compactMap { key -> (line: ChapterLine, rank: Int, chapter: Int)? in
            let parts = key.split(separator: "|")
            guard parts.count == 2, let chapterId = Int(parts[1]),
                  let book = HadithCatalogBook.bySlug[String(parts[0])] else { return nil }
            let chapter = HadithStore.shared.book(book)?.chapters.first { $0.id == chapterId }
            let title = chapter.map { $0.displayTitle(in: book) } ?? book.displayTitle
            return (ChapterLine(key: key, book: book, title: title), order[book.slug] ?? .max, chapterId)
        }
        .sorted { ($0.rank, $0.chapter) < ($1.rank, $1.chapter) }
        .map(\.line)
    }

    var body: some View {
        List {
            Group {
                switch type {
                case .book:
                    let books = favoriteBooks
                    if books.isEmpty {
                        EmptyStateView("No favorite books here, long tap a book to favorite it.", symbol: "star", size: .page)
                    } else {
                        ForEach(books, id: \.slug) { book in
                            savedLine(title: book.displayTitle, detail: AppLanguage.isArabicScript ? nil : book.arabicTitle,
                                      detailIsArabic: true)
                        }
                        .onDelete { offsets in userData.removeFavorites(Set(offsets.map { books[$0].slug })) }
                    }
                case .chapter:
                    let chapters = favoriteChapters
                    if chapters.isEmpty {
                        EmptyStateView("No favorite chapters here, long tap a chapter to favorite it.", symbol: "star", size: .page)
                    } else {
                        ForEach(chapters) { line in
                            savedLine(title: line.title, detail: line.book.displayTitle)
                        }
                        .onDelete { offsets in userData.removeChapterFavorites(Set(offsets.map { chapters[$0].key })) }
                    }
                case .hadith:
                    let marks = userData.bookmarksInCollectionOrder
                    if marks.isEmpty {
                        EmptyStateView("No bookmarked hadiths here, long tap a hadith to bookmark it.", symbol: "bookmark", size: .page)
                    } else {
                        ForEach(marks) { mark in
                            savedLine(title: mark.displayReference,
                                      detail: mark.englishPreview.flatMap { $0.isEmpty ? nil : $0 } ?? mark.preview,
                                      titleIsAccent: true)
                        }
                        .onDelete { offsets in
                            let going = offsets.map { marks[$0] }
                            let remove = { userData.removeBookmarks(Set(going.map { "\($0.slug)|\($0.idInBook)" })) }
                            // A note goes with its bookmark: asked first, as everywhere else (2026-12-26).
                            if going.count == 1, let only = going.first, !(only.note ?? "").isEmpty {
                                let name = only.displayReference
                                RemovalConfirmation.present(
                                    title: String(localized: "Remove bookmark and delete note?"),
                                    message: String(localized: "\(name) will be removed from your bookmarks, and its note will be deleted."),
                                    confirmTitle: String(localized: "Remove Bookmark"),
                                    onConfirm: remove
                                )
                            } else {
                                remove()
                            }
                        }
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
        .navigationTitle(title)
        .toolbar {
            // The Quran editor's pencil and check, no words in the bar.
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
        }
        .environment(\.editMode, $editMode)
    }

    /// One saved item: its name, and under it the Arabic title, the book, or the start of the hadith.
    private func savedLine(title: String, detail: String?, detailIsArabic: Bool = false, titleIsAccent: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(titleIsAccent ? settings.accentColor.color : .primary)
            if let detail, !detail.isEmpty {
                Text(verbatim: HadithTashkeel.name(detail))
                    .font(detailIsArabic ? .subheadline : .footnote)
                    .foregroundStyle(detailIsArabic ? AnyShapeStyle(settings.accentColor.color) : AnyShapeStyle(.secondary))
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: String {
        switch type {
        case .book: return String(localized: "Favorite Books")
        case .chapter: return String(localized: "Favorite Chapters")
        case .hadith: return String(localized: "Bookmarked Hadiths")
        }
    }

    private var isListEmpty: Bool {
        switch type {
        case .book: return userData.favoriteSlugs.isEmpty
        case .chapter: return userData.favoriteChapterKeys.isEmpty
        case .hadith: return userData.bookmarks.isEmpty
        }
    }

    private var deleteAllMessage: String {
        let noted = type == .hadith && userData.bookmarks.contains { !($0.note ?? "").isEmpty || $0.highlight != nil }
        return noted ? String(localized: "Their notes and highlights are deleted too.") : String(localized: "This cannot be undone.")
    }

    private func deleteAll() {
        switch type {
        case .book: userData.removeFavorites()
        case .chapter: userData.removeChapterFavorites()
        case .hadith: userData.removeBookmarks()
        }
    }
}

// MARK: - Settings-search entries (kept in THIS file, next to the screens they describe)
extension SettingsSearchEntry {
    static let hadithEntries: [SettingsSearchEntry] = [
        .init(title: "Hadith Settings", path: "Al-Hadith", keywords: "bukhari muslim books", destination: .hadithSettings),
        .init(title: "Your Summary on the Hadith Tab", path: "Hadith Settings", keywords: "your summary tiles show hide remove collapse fold put away hadith of the day last read today hadith tab", destination: .hadithSettings),
        .init(title: "Grades Chart on the Hadith Tab", path: "Hadith Settings", keywords: "grades chart graded how each book is graded sahih hasan daif weak show hide remove collapse fold put away hadith tab stats", destination: .hadithSettings),
        .init(title: "The Shelf on the Hadith Tab", path: "Hadith Settings", keywords: "shelf bookshelf books spines picture every book thick size show hide remove collapse fold put away hadith tab stats", destination: .hadithSettings),
        .init(title: "Need a Hand? on the Hadith Tab", path: "Hadith Settings → Help & Tips", keywords: "need a hand help shortcuts questions show hide hadith tab one language arabic english allah red", destination: .helpAndTips(.hadith), isAvailable: { !Settings.shared.hides(.pageHelpDoors) }),
        .init(title: "Show Hadith Arabic", path: "Hadith Settings → Arabic Text", keywords: "hadith arabic text toggle display", destination: .hadithPage(.arabicText)),
        .init(title: "Show Hadith Grading in Arabic", path: "Hadith Settings → Arabic Text", keywords: "grade grading graded verdict ruling authenticity sahih hasan daif da'if albani arabic الدرجة حكم صحيح حسن ضعيف", destination: .hadithPage(.arabicText)),
        .init(title: "Chain of Narrators: Above, Below or Hidden", path: "Hadith Settings → Arabic Text", keywords: "chain isnad narrators hide hidden show above below before after top bottom sanad", destination: .hadithPage(.arabicText)),
        .init(title: "Hadith Arabic Font & Size", path: "Hadith Settings → Arabic Text", keywords: "hadith arabic font face size slider system device", destination: .hadithPage(.arabicText)),
        .init(title: "Hide Tashkeel and Signs (Hadith)", path: "Hadith Settings → Arabic Text", keywords: "hide tashkeel harakat diacritics vowels marks fatha kasra damma clean plain hadith arabic", destination: .hadithPage(.arabicText)),
        .init(title: "Hide Dots (Hadith)", path: "Hadith Settings → Arabic Text", keywords: "hide dots dotless rasm skeleton manuscript letters hadith arabic", destination: .hadithPage(.arabicText)),
        .init(title: "Arabic Beginner Mode (Hadith)", path: "Hadith Settings → Arabic Text", keywords: "beginner mode letters spaced apart separate learn read new reader hadith arabic", destination: .hadithPage(.arabicText)),
        .init(title: "Show Hadith English", path: "Hadith Settings → English Text", keywords: "hadith english translation narrator toggle display", destination: .hadithPage(.englishText)),
        .init(title: "Hadith English Font Size", path: "Hadith Settings → English Text", keywords: "hadith english font size slider system device", destination: .hadithPage(.englishText)),
        .init(title: "Highlight Allah (Hadith)", path: "Hadith Settings → Reading View", keywords: "highlight name of allah red color hadith arabic english", destination: .hadithPage(.readingView)),
        .init(title: "Show Hadith of the Day", path: "Hadith Settings → Reading View", keywords: "hadith of the day daily tile summary show hide", destination: .hadithPage(.readingView)),
        .init(title: "Daily Cards Turn Over at Fajr (Hadith)", path: "Hadith Settings → Reading View", keywords: "midnight fajr rollover day change hadith of the day daily", destination: .hadithPage(.readingView)),
        .init(title: "Hadith Grades", path: "Hadith Settings → Reading View", keywords: "grade grades grader graders grading graded verdict differ albani al-albani zubair ali zai darussalam shuaib arnaut abu ghuddah shakir sahih hasan daif da'if weak authentic strongest choose who", destination: .hadithPage(.readingView)),
        .init(title: "Show Chain Counts", path: "Hadith Settings → Reading View", keywords: "chains narrators books count ghareeb gharib azeez aziz mashhoor mashhur mutawaatir mutawatir ahad aahaad narrowest isnad", destination: .hadithPage(.readingView)),
        .init(title: "Favorites and Bookmarks (Hadith)", path: "Hadith Settings → Favorites and Bookmarks", keywords: "manage edit delete remove favorites bookmarks notes highlights books chapters hadiths saved", destination: .hadithPage(.favorites)),
        .init(title: "Show Chapter Headings", path: "Hadith Settings → Reading View", keywords: "chapter headings titles abwab bab baab babs sections kitab opening words bukhari tarajim tarjamah", destination: .hadithPage(.readingView)),
    ]
}

#endif
