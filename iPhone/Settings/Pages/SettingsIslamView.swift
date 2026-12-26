import SwiftUI

#if os(iOS)

// MARK: - Islam settings

/// The fourth area of the Settings tab: everything that is NOT about the Quran, the prayer times, or the
/// hadith books (Abu, 2026-09-19).
///
/// Those three areas each own a screen already, and each wears one colour. What was left over had no home:
/// the Arabic face used by the duas, the dhikr, the 99 Names and the alphabet lived only as a floating
/// segmented picker repeated on SIX reading screens, all writing one `settings.islamArabicFace`. The
/// alphabet's size slider and its two practice switches were reachable only from the screens they affect.
/// Duplicating a control six times is how the six copies drift; one of them is a setting, not a reading
/// control, so it belongs here and the reading screens are now clean.
///
/// It wears the Islam tab's red (`SettingsTint.islam`), as the other three wear their tabs' colours.
struct SettingsIslamView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The size this screen reads at: the device's own. The alphabet's slider counts its steps from it.
    @Environment(\.dynamicTypeSize) private var deviceSize
    /// True when presented as a sheet (its own NavigationView + dismiss X); false when PUSHED from the
    /// Settings tab, where the surrounding navigation already provides the chrome.
    var presentedAsSheet: Bool = false
    /// One sub-screen shown ON ITS OWN, as the root of its stack: how every door into a sub-screen
    /// opens (a search result, a tip, a Need a Hand? door), never this root with the page pushed a beat
    /// later (`SettingsSearchDestinationView`).
    var standalonePage: SettingsIslamPage? = nil

    /// The alphabet size step while its slider's thumb is down, for the preview above it; nil reads
    /// the setting.
    @State private var liveLetterSteps: Int?
    /// The Arabic size position while its slider's thumb is down, for the dua above it; nil reads the setting.
    @State private var liveArabicSize: Int?

    #if DEBUG
    /// Headless visual verification (no tap access on the dev machine): `-launchIslamSettingsArabic`
    /// lands directly on the Arabic Text subpage. DEBUG builds only.
    @State private var autoOpenArabicText =
        ProcessInfo.processInfo.arguments.contains("-launchIslamSettingsArabic")
    #endif

    var body: some View {
        if let standalonePage {
            islamPageDestination(standalonePage)
        } else if presentedAsSheet {
            SettingsSheetStack {
                settingsList
                    .navigationTitle("Islam Settings")
                    .navigationBarTitleDisplayMode(.inline)
                    .sheetDismissToolbar()
                    #if DEBUG
                    .debugPushDestination(isPresented: $autoOpenArabicText) { arabicTextDestination }
                    #endif
            }
        } else {
            settingsList
                #if DEBUG
                .debugPushDestination(isPresented: $autoOpenArabicText) { arabicTextDestination }
                #endif
                .navigationTitle("Islam Settings")
        }
    }

    /// The root, in Quran Settings' order (Docs/Product/Settings Redesign Design.md, 2026-12-13):
    /// ESSENTIALS, the doors, then Help & Tips; on the page-search scaffold, so "arabic font" typed
    /// here finds the face picker.
    private var settingsList: some View {
        SettingsScopedSearch(scope: .islam, resolve: resolveSearchDestination) {
            EssentialsSection {
                // The Arabic Text page's face picker, as a menu. (A Text Size for the whole tab led this
                // card until 2026-12-20; the tab follows the phone's text size, and the Arabic Text page
                // sizes the Arabic.)
                SettingsMenuRow(String(localized: "Arabic Font"), systemImage: "character.book.closed.ar",
                                tint: SettingsTint.islam, selection: arabicFace) {
                    Text("Uthmani").tag(Settings.IslamArabicFace.uthmani)
                    Text("IndoPak").tag(Settings.IslamArabicFace.indopak)
                    Text("Hijazi").tag(Settings.IslamArabicFace.hijazi)
                    Text("Kufi").tag(Settings.IslamArabicFace.kufi)
                    Text("Basic").tag(Settings.IslamArabicFace.basic)
                }

                // Libraries' ARTICLES choice: which version an article opens in.
                SettingsMenuRow(String(localized: "Article Length"), systemImage: "doc.text.fill",
                                tint: SettingsTint.islam,
                                selection: $islamSettings.islamArticleLengthRaw) {
                    Text("Short").tag(ArticleLength.short.rawValue)
                    Text("Full").tag(ArticleLength.long.rawValue)
                    Text("Diagrams").tag(ArticleLength.diagrams.rawValue)
                }

                SettingsToggle(String(localized: "Grid Mode"), systemImage: "square.grid.2x2.fill",
                               chipTint: SettingsTint.islam,
                               isOn: Binding(get: { settings.islamGridMode }, set: { settings.islamGridMode = $0 }))
            }

            Section(header: Text("READING")) {
                islamPageLink(.arabicText) { arabicTextDestination }
                islamPageLink(.alphabet) { alphabetDestination }
                islamPageLink(.libraries) { librariesDestination }
            }

            // The card that is about the person, not the pages. It was MORE until 2026-12-21, with Libraries
            // in it, which is how the pages read (Design Grammar, section 8a: a header names what it holds).
            Section(header: Text("FOR YOU")) {
                // The same screen Quran Settings and Notifications open (Abu, 2026-09-20: "sunnah
                // reminders should also be in islam settings"). The reminders are acts of worship
                // across the whole day, not only Quran reading, so this is a door they were missing,
                // not a copy: one `SunnahRemindersView`, three ways in.
                #if HAS_QURAN
                islamPageLink(.sunnahReminders) { SunnahRemindersView() }
                #endif

                // The same screen the Settings tab opens from its top card: the welcome's answer,
                // the Start Here guide it switches on at the top of the Islam tab, and the replay.
                AboutYouSettingsRow(tint: SettingsTint.brand, secondaryTint: SettingsTint.brandSecondary)
            }

            // The tutorial, the tips and the Need a Hand? questions, one door down (they took half
            // the page).
            HelpAndTipsRow(area: .islam, resolve: resolveSearchDestination)
        }
    }

    /// The face, written plainly: the menu row sounds the haptic.
    private var arabicFace: Binding<Settings.IslamArabicFace> {
        Binding(
            get: { settings.islamArabicFace },
            set: { newValue in
                guard newValue != settings.islamArabicFace else { return }
                settings.islamArabicFace = newValue
            }
        )
    }

    private func islamPageLink<Destination: View>(
        _ page: SettingsIslamPage,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink(destination: LazyDestination(build: destination)) {
            SettingsRowLabel(title: page.title, systemImage: page.systemImage, subtitle: page.caption,
                             tint: SettingsTint.islam)
        }
        .tint(settings.accentColor.color)
    }

    /// The sub-screen behind each root row, for the deep links and the page search.
    @ViewBuilder
    private func islamPageDestination(_ page: SettingsIslamPage) -> some View {
        switch page {
        case .arabicText: arabicTextDestination
        case .alphabet: alphabetDestination
        case .libraries: librariesDestination
        #if HAS_QURAN
        case .sunnahReminders: SunnahRemindersView()
        #endif
        }
    }

    private func resolveSearchDestination(_ destination: SettingsSearchEntry.Destination) -> AnyView? {
        if case .islamPage(let page) = destination { return AnyView(islamPageDestination(page)) }
        return nil
    }

    // MARK: Arabic Text

    /// The one Arabic face for every non-Quran, non-hadith Arabic surface. This screen is now the ONLY
    /// place it is set: the six floating pickers that used to ride above those screens' search bars are
    /// gone (Abu, 2026-09-19), so there is one control for one setting.
    private var arabicTextDestination: some View {
        List {
            Group {
                // Where each face comes from is a door, as on the Quran's and the hadith books' Arabic
                // Text pages (it was this footer, about ten lines). The footer keeps only the one thing
                // a reader could get wrong: the Quran and the hadith books do not follow this face.
                Section {
                    #if os(iOS) && HAS_QURAN
                    OneArabicFontToggle()
                    #endif
                    // The picker over a dhikr in the face it picks (Abu, 2026-12-13: previews everywhere).
                    // Following the Quran's font, there is nothing here to pick.
                    VStack(alignment: .leading, spacing: 8) {
                        if !islamSettings.oneArabicFont { IslamArabicFontTiles() }
                        SettingsPreviewTiles([
                            SettingsPreviewSample(0, label: String(localized: "Preview"),
                                                  attributed: Text.islamHighlighted(Self.dhikrSample,
                                                                                    highlightAllah: islamSettings.highlightAllahNamesIslam)
                                                      ?? AttributedString(Self.dhikrSample),
                                                  fontName: settings.nonQuranArabicFontName),
                        ], size: 28)
                    }
                    #if os(iOS) && HAS_QURAN
                    // The preview's centered words, on their own, drew the line under them half-way across.
                    .rowSeparatorAtTitle(inset: 0)
                    #endif
                    #if os(iOS)
                    ArabicScriptsHistoryLink(tint: SettingsTint.islam)
                    #endif
                } header: {
                    Text("FONT")
                } footer: {
                    // Same Font Everywhere already says it in its own caption.
                    if !islamSettings.oneArabicFont { Text(IslamSettingsCopy.ownFonts) }
                }

                // The size of the Arabic a person reads on the tab (Abu, 2026-12-20: "an Arabic font size could
                // be good for duas and dhikr and whatnot similar to Arabic alphabet"): a dua as the preview,
                // moving with the thumb, the slider and its read-out, then the device-size switch, the shape
                // of the Quran's and the hadith books' size controls. The alphabet keeps its own.
                Section(header: Text("SIZE"), footer: Text(IslamSettingsCopy.ownArabicSizes)) {
                    VStack(alignment: .leading, spacing: 12) {
                        IslamArabicSizePreview(scale: Settings.islamArabicScales[min(max(liveArabicSize ?? islamSettings.islamArabicSizeIndex, 0),
                                                                                      Settings.islamArabicScales.count - 1)])
                            .onChange(of: islamSettings.islamArabicSizeIndex) { _ in liveArabicSize = nil }

                        FontSizeSlider(String(localized: "Arabic Size"), value: arabicSizeBinding,
                                       in: 0...Double(Settings.islamArabicScales.count - 1),
                                       sample: nil,
                                       fontName: settings.nonQuranArabicFontName, glyph: "\u{0628}",
                                       label: { Settings.islamArabicSizeName(Int($0.rounded())) },
                                       onLiveChange: { liveArabicSize = Int($0.rounded()) })

                        SettingsToggle(String(localized: "Use Device Text Size"), isOn: arabicSizeFollowsDeviceBinding)
                    }
                }

                // The Islam tab's own switch (Abu, 2026-09-20), beside the Quran's and the hadith
                // books': each area of the app decides for itself.
                Section(header: Text("HIGHLIGHTS")) {
                    SettingsPreviewToggle(String(localized: "Highlight Allah"),
                                          caption: String(localized: "Draws the name of Allah in red in the duas, names and articles of the Al-Islam tab."),
                                          isOn: $islamSettings.highlightAllahNamesIslam,
                                          offAttributed: AttributedString(Self.bismillahSample),
                                          onAttributed: Text.islamHighlighted(Self.bismillahSample, highlightAllah: true)
                                              ?? AttributedString(Self.bismillahSample),
                                          fontName: settings.nonQuranArabicFontName, size: 28)

                    #if os(iOS) && HAS_QURAN
                    // The reader's colors in the ayahs an article quotes, while the reader has them on.
                    let sample = Self.quoteSample
                    SettingsPreviewToggle(String(localized: "Tajweed Colors in Quotes"),
                                          caption: quranDisplay.showTajweedColors
                                              ? String(localized: "Colors the ayahs quoted in articles the way the Quran tab does.")
                                              : String(localized: "Colors the ayahs quoted in articles while the Quran tab's tajweed colors are on. They are off now."),
                                          isOn: $islamSettings.quotesShowTajweed,
                                          offAttributed: AttributedString(String(sample.characters)), onAttributed: sample,
                                          fontName: settings.quranDisplayFontName, size: 28)
                        .disabled(!quranDisplay.showTajweedColors)
                    #endif
                }

                // The Quran's and the hadith books' switch of the same name, last here as it is there. Tashkeel
                // and Marks, on the Settings home, moves all three.
                Section(header: Text("LETTERS AND MARKS")) {
                    SettingsPreviewToggle(String(localized: "Hide Tashkeel and Signs"),
                                          caption: String(localized: "Takes off the vowel marks and signs, leaving bare letters. Not recommended for new readers."),
                                          isOn: $islamSettings.hideIslamTashkeel,
                                          off: Self.markedDhikr, on: Self.markedDhikr.removingArabicDiacriticsAndSigns,
                                          fontName: settings.nonQuranArabicFontName, size: 24)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Arabic Text")
    }

    private var arabicSizeBinding: Binding<Double> {
        Binding(
            get: { Double(min(max(islamSettings.islamArabicSizeIndex, 0), Settings.islamArabicScales.count - 1)) },
            set: { islamSettings.islamArabicSizeIndex = min(max(Int($0.rounded()), 0), Settings.islamArabicScales.count - 1) }
        )
    }

    /// Position 0 is each screen's own size. Off starts one step up, as the alphabet's switch does.
    private var arabicSizeFollowsDeviceBinding: Binding<Bool> {
        Binding(
            get: { islamSettings.islamArabicSizeIndex <= 0 },
            set: { islamSettings.islamArabicSizeIndex = $0 ? 0 : 1 }
        )
    }

    /// بِسمِ اللَّهِ: Highlight Allah's Off and On, short enough for two tiles side by side.
    #if os(iOS) && HAS_QURAN
    /// The last two words of Al-Fatihah in the reader's tajweed colors: Tajweed Colors in Quotes.
    private static var quoteSample: AttributedString {
        guard let ayah = QuranData.shared.ayah(surah: 1, ayah: 7) else { return AttributedString(bismillahSample) }
        let text = ayah.displayArabicText(surahId: 1, clean: false, qiraahOverride: "")
        let words = text.split(separator: " ").suffix(2).joined(separator: " ")
        guard let painted = TajweedStore.shared.attributedText(surah: 1, ayah: 7, text: ayah.rawArabicText(surahId: 1, qiraahOverride: ""),
                                                               displayText: text, cleanDisplayText: false),
              let range = painted.range(of: words, options: .backwards) else { return AttributedString(words) }
        return AttributedString(painted[range])
    }
    #endif

    // Both as the reader has the marks: a sample shows what the pages will.
    private static var bismillahSample: String { "\u{0628}\u{0650}\u{0633}\u{0645}\u{0650} \u{0627}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}".shownTashkeel }
    /// سُبحَانَ اللَّهِ وَبِحَمدِهِ: the font preview, and with its marks whatever the reader chose, the "off" side of the
    /// switch that takes them away.
    private static var dhikrSample: String { markedDhikr.shownTashkeel }
    private static let markedDhikr = "\u{0633}\u{064F}\u{0628}\u{062D}\u{064E}\u{0627}\u{0646}\u{064E} \u{0627}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650} \u{0648}\u{064E}\u{0628}\u{0650}\u{062D}\u{064E}\u{0645}\u{062F}\u{0650}\u{0647}\u{0650}"

    // MARK: Arabic Alphabet

    /// The alphabet screens' own three controls: the size floor, and the two practice switches. They were
    /// reachable only from the screens they affect, which is fine for the slider (you want to see the
    /// letters grow) and wrong for the other two, which are preferences you set once.
    private var alphabetDestination: some View {
        List {
            Group {
                // The same control as every other size in Settings (Abu, 2026-10-25: the Islam tab's
                // sizes were "different from all"): the alphabet's own rows as the preview
                // (`AlphabetReadingPreview`, moving with the thumb), the slider and its read-out, then
                // the device-size switch. The alphabet screens keep their own glass pill, where watching
                // the letters grow is the point.
                Section(header: Text("SIZE"),
                        footer: Text("How large the letters read on the alphabet screens")) {
                    VStack(alignment: .leading, spacing: 12) {
                        AlphabetReadingPreview(steps: liveLetterSteps ?? settings.arabicLetterSizeIndex)
                            .onChange(of: islamSettings.arabicLetterSizeIndex) { _ in liveLetterSteps = nil }

                        FontSizeSlider(String(localized: "Arabic Size"), value: letterStepsBinding, in: 0...Double(Settings.arabicLetterSizeSteps),
                                       sample: nil,
                                       fontName: settings.nonQuranArabicFontName, glyph: "ب",
                                       label: { letterTypeSize(steps: Int($0.rounded())).settingsName },
                                       onLiveChange: { liveLetterSteps = Int($0.rounded()) })

                        SettingsToggle(String(localized: "Use Device Text Size"), isOn: letterFollowsDeviceBinding)
                    }
                }

                Section(header: Text("PRACTICE")) {
                    SettingsPictureToggle(String(localized: "Hide English Readings"), caption: String(localized: "Hides the \u{201C}ba, bi, bu\u{201D} under the practice letters, so you read them from the Arabic alone."), isOn: $islamSettings.hideEnglishInArabicLetters, picture: .letterReadings)

                    // مِنْ with the round sukoon, then with the mushaf's (U+06E1).
                    SettingsPreviewToggle(String(localized: "Use Quranic Sukoon"),
                                          caption: String(localized: "Draws the sukoon the way the mushaf prints it, a small curved mark, instead of a round circle."),
                                          isOn: $islamSettings.quranicSukoonInLetterPractice,
                                          off: "\u{0645}\u{0650}\u{0646}\u{0652}", on: "\u{0645}\u{0650}\u{0646}\u{06E1}",
                                          fontName: settings.nonQuranArabicFontName, size: 34)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Arabic Alphabet")
    }

    /// The floor one slider position sets over the device's size, as the size the letters then read at.
    private func letterTypeSize(steps: Int) -> DynamicTypeSize {
        Settings.arabicLetterTypeSize(steps: steps, above: deviceSize)
    }

    private var letterStepsBinding: Binding<Double> {
        Binding(
            get: { Double(min(max(settings.arabicLetterSizeIndex, 0), Settings.arabicLetterSizeSteps)) },
            set: { settings.arabicLetterSizeIndex = min(max(Int($0.rounded()), 0), Settings.arabicLetterSizeSteps) }
        )
    }

    /// Position 0 is no floor at all. Off starts one step up, so the switch visibly moves and nothing
    /// else does until the slider does.
    private var letterFollowsDeviceBinding: Binding<Bool> {
        Binding(
            get: { settings.arabicLetterSizeIndex <= 0 },
            set: { settings.arabicLetterSizeIndex = $0 ? 0 : 1 }
        )
    }

    // MARK: The tab

    /// How the Al-Islam tab itself presents its libraries. The grid/list choice is per-screen everywhere
    /// in the app (each screen's own toolbar button writes it), so this screen reads the Islam tab's and
    /// says where the others are rather than pretending to own them all.
    private var librariesDestination: some View {
        List {
            Group {
                // Every article is written twice (Abu, 2026-11-25) and has its diagrams as a third
                // reading (2026-11-29): which one a page opens on. The switch at the top of each article
                // reads the others for that visit (ArticleLength.swift). An article with no diagrams
                // opens short under Diagrams.
                // The footer reads the chosen version only, one line, as every segmented picker in
                // Settings does; the switch atop each article says the rest.
                Section(header: Text("ARTICLES"), footer: Text(articleLengthCaption)) {
                    SettingsChoiceTiles([.init(ArticleLength.short, String(localized: "Short")),
                                         .init(.long, String(localized: "Full")),
                                         .init(.diagrams, String(localized: "Diagrams"))],
                                        selected: ArticleLength(rawValue: islamSettings.islamArticleLengthRaw) ?? .short,
                                        choose: { islamSettings.islamArticleLengthRaw = $0.rawValue }) { length in
                        ArticleLengthPicture(length: length)
                    }
                }

                Section(header: Text("LAYOUT")) {
                    SettingsPictureToggle(String(localized: "Grid Mode"),
                                          caption: String(localized: "This tab and its pages as tiles instead of rows"),
                                          isOn: Binding(get: { settings.islamGridMode }, set: { settings.islamGridMode = $0 }),
                                          picture: .grid)
                }

                // A reader, 2026-12-01: the streaks on the counter made dhikr feel like a game. The
                // numbers stay in Your Progress, so turning this off loses nothing.
                Section(header: Text("DHIKR AND DUA")) {
                    SettingsPictureToggle(String(localized: "Show Tasbih Stats"),
                                          caption: String(localized: "Counts and streaks on the Tasbih Counter"),
                                          isOn: $islamSettings.showTasbihStats, picture: .tasbihStats)
                }

                // DAILY: Word of the Day where the Quran ships, the Fajr turnover where the prayer times
                // do (it needs a Fajr).
                #if HAS_QURAN || HAS_ADHAN
                Section(header: Text("DAILY")) {
                    #if HAS_QURAN
                    wordOfTheDayToggle
                    #endif
                    #if HAS_ADHAN
                    fajrTurnoverToggle
                    #endif
                }
                #endif
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Libraries")
    }

    #if HAS_QURAN
    private var wordOfTheDayToggle: some View {
        SettingsPictureToggle(String(localized: "Show Word of the Day"), caption: String(localized: "A new word atop the Al-Islam tab each day"), isOn: $quranDisplay.showWordOfTheDay, picture: .dailyCard)
    }
    #endif

    #if HAS_ADHAN
    private var fajrTurnoverToggle: some View {
        SettingsToggle(String(localized: "Turn Over at Fajr"), caption: String(localized: "Every daily card in the app, on every tab, changes at Fajr instead of at midnight."), isOn: $systemSettings.dailyRolloverAtFajr)
            .onChange(of: settings.dailyRolloverAtFajr) { _ in settings.dailyRolloverSwitchChanged() }
    }
    #endif

    /// What the chosen article version holds, for the ARTICLES footer.
    private var articleLengthCaption: String {
        switch ArticleLength(rawValue: islamSettings.islamArticleLengthRaw) {
        case .long: return String(localized: "The whole of each article")
        case .diagrams: return String(localized: "Only each article's diagrams and key terms")
        default: return String(localized: "Each article's core and its key evidence")
        }
    }
}

// MARK: - Sizes, by name

extension DynamicTypeSize {
    /// A Dynamic Type size as the size sliders read it out ("Default", "Larger", "Accessibility 2").
    var settingsName: String {
        switch self {
        case .xSmall: return String(localized: "Extra Small")
        case .small: return String(localized: "Small")
        case .medium: return String(localized: "Medium")
        case .large: return String(localized: "Default")
        case .xLarge: return String(localized: "Large")
        case .xxLarge: return String(localized: "Larger")
        case .xxxLarge: return String(localized: "Largest")
        case .accessibility1: return String(localized: "Accessibility 1").localizedDigits
        case .accessibility2: return String(localized: "Accessibility 2").localizedDigits
        case .accessibility3: return String(localized: "Accessibility 3").localizedDigits
        case .accessibility4: return String(localized: "Accessibility 4").localizedDigits
        case .accessibility5: return String(localized: "Accessibility 5").localizedDigits
        default: return String(localized: "Accessibility")
        }
    }
}

extension Settings {
    /// Islam Settings' Arabic size as its slider reads it out: "Default" at each screen's own size, then
    /// how much larger, as a percentage ("130%").
    static func islamArabicSizeName(_ index: Int) -> String {
        let clamped = min(max(index, 0), islamArabicScales.count - 1)
        guard clamped > 0 else { return String(localized: "Default") }
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: Double(islamArabicScales[clamped]))) ?? "\(Int(islamArabicScales[clamped] * 100))%"
    }
}

// MARK: - The way in from the Al-Islam tab

/// The Islam Settings gear at the top right of the Al-Islam tab and of every resource it opens (Abu,
/// 2026-09-20), the way the Quran and Hadith tabs carry theirs. Before this the screen could only be
/// reached by leaving for the Settings tab, which is a long way to go to change the face of the dua
/// you are reading.
///
/// One modifier rather than a button per screen: `IslamView` applies it at the single door every
/// resource is opened through, so a new resource gets the gear without being told to. It reads the
/// accent from the appearance snapshot instead of observing `Settings`, because it sits on the
/// article pages too, and those are the trees a Settings publish must not re-diff.
///
/// The same right end on every page (Abu, 2026-12-26: "I want consistency everywhere whether top bar bottom
/// bar everywhere articles foundations courses practices"): the page's own button if it has one, then the
/// gear, together in ONE glass, the gear always last. Each page places its own gear: the article pages through
/// `selectableArticleList` and `searchablePage`, the rest with `islamPageBar()` (until then only the page a
/// resource opened on had one, put on at the tab's door, and everything opened from it had none). An outer
/// `.toolbar`'s items land BEFORE an inner one's, so a page's own `.toolbar` goes after `islamPageBar()`, or its
/// button is handed in as `own`. No gear inside a sheet, whose bar closes it.
struct IslamSettingsToolbar<Own: View>: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(\.isSidebarColumn) private var isSidebarColumn
    @Environment(\.nowPlayingInSheet) private var inSheet
    @State private var showIslamSettings = false
    /// The screen's own trailing button, nil when it has none.
    let own: (() -> Own)?

    func body(content: Content) -> some View {
        toolbar(on: content)
            .sheet(isPresented: $showIslamSettings) {
                SettingsIslamView(presentedAsSheet: true)
                    .smallMediumSheetPresentation()
            }
    }

    /// Two shapes and no `if` inside the toolbar builder: conditional toolbar content needs iOS 16. No spacer
    /// between the two, so iOS 26 draws them in one glass, as on the Quran reader's bar.
    @ViewBuilder
    private func toolbar(on content: Content) -> some View {
        if let own {
            content.toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { own() }
                ToolbarItem(placement: .navigationBarTrailing) { gearButton }
            }
        } else {
            content.toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { gearButton }
            }
        }
    }

    @ViewBuilder
    private var gearButton: some View {
        // iPad and Mac: the resource open beside the sidebar carries the gear, so the sidebar's own
        // was the same button twice in one row (the Quran and Hadith tabs' rule).
        if !isSidebarColumn && !inSheet {
            Button {
                Settings.shared.hapticFeedback()
                showIslamSettings = true
            } label: {
                Image(systemName: "gear")
            }
            .accessibilityLabel("Islam settings")
            // The other tabs' gears' ink: a tool of the bar, quiet beside the page's own color.
            .tint(Settings.shared.adhanInk(.words))
        }
    }
}

extension View {
    /// The gear alone, for a screen with no trailing button of its own.
    func islamSettingsToolbar() -> some View {
        modifier(IslamSettingsToolbar<EmptyView>(own: nil))
    }

    /// The screen's own trailing button, then the gear.
    func islamSettingsToolbar<Own: View>(@ViewBuilder own: @escaping () -> Own) -> some View {
        modifier(IslamSettingsToolbar(own: own))
    }
}

// MARK: - Settings-search entries (kept in THIS file, next to the screens they describe)
extension SettingsSearchEntry {
    static let islamEntries: [SettingsSearchEntry] = [
        .init(title: "Islam Settings", path: "Al-Islam", keywords: "islam arabic font dua dhikr names alphabet libraries sunnah reminders", destination: .islamSettings),
        .init(title: "Need a Hand? on the Islam Tab", path: "Islam Settings → Help & Tips", keywords: "need a hand help shortcuts questions show hide islam tab getting started arabic size fajr day begin", destination: .helpAndTips(.islam), isAvailable: { !Settings.shared.hides(.pageHelpDoors) }),
        .init(title: "Hide Tashkeel and Signs (Islam)", path: "Islam Settings → Arabic Text", keywords: "hide tashkeel harakat diacritics vowels marks fatha kasra damma clean plain dua dhikr names arabic", destination: .islamPage(.arabicText)),
        .init(title: "Highlight Allah (Islam)", path: "Islam Settings → Arabic Text", keywords: "highlight allah name red color dua dhikr adhkar tasbih articles islam", destination: .islamPage(.arabicText)),
        .init(title: "Arabic Size (Islam)", path: "Islam Settings → Arabic Text", keywords: "arabic size text size font bigger smaller larger dua dhikr adhkar tasbih names quotes islam reading device sample", destination: .islamPage(.arabicText)),
        .init(title: "Arabic Font (Islam)", path: "Islam Settings → Arabic Text", keywords: "arabic font face uthmani indopak hijazi kufi basic dua dhikr adhkar names alphabet islam", destination: .islamPage(.arabicText)),
        .init(title: "Arabic Size (Alphabet)", path: "Islam Settings → Arabic Alphabet", keywords: "arabic size slider letters alphabet bigger larger floor device sample", destination: .islamPage(.alphabet)),
        .init(title: "Hide English Readings", path: "Islam Settings → Arabic Alphabet", keywords: "hide english transliteration readings tashkeel letters practice ba bi bu", destination: .islamPage(.alphabet)),
        .init(title: "Use Quranic Sukoon", path: "Islam Settings → Arabic Alphabet", keywords: "quranic sukoon uthmani jazm letter practice mark", destination: .islamPage(.alphabet)),
        .init(title: "Grid Mode (Al-Islam)", path: "Islam Settings → Libraries", keywords: "grid list tiles rows islam resources layout alphabet letters 99 names dua hisn", destination: .islamPage(.libraries)),
        .init(title: "Show Tasbih Stats", path: "Islam Settings → Libraries", keywords: "tasbih tasbeeh counter dhikr stats streak best lifetime today count hide game focus", destination: .islamPage(.libraries)),
        .init(title: "Article Length", path: "Islam Settings → Libraries", keywords: "article length short full long version read summary articles stories diagrams key terms cards", destination: .islamPage(.libraries)),
    ] + quranIslamEntries + prayerIslamEntries

    /// The Libraries and Reminders controls of the domains an app may not ship.
    #if HAS_QURAN
    private static let quranIslamEntries: [SettingsSearchEntry] = [
        .init(title: "Same Font Everywhere", path: "Islam Settings → Arabic Text", keywords: "same font everywhere one font match sync share quran hadith dua names articles uthmani indopak", destination: .islamPage(.arabicText)),
        .init(title: "Tajweed Colors in Quotes", path: "Islam Settings → Arabic Text", keywords: "tajweed colors articles quotes ayahs verses islam resources", destination: .islamPage(.arabicText)),
        .init(title: "Word of the Day", path: "Islam Settings → Libraries", keywords: "word of the day arabic daily vocabulary root", destination: .islamPage(.libraries)),
        .init(title: "Sunnah Reminders (Islam)", path: "Islam Settings → Sunnah Reminders", keywords: "al-kahf friday al-mulk sleep muawwidhat reminder notification dua", destination: .islamPage(.sunnahReminders)),
    ]
    #else
    private static let quranIslamEntries: [SettingsSearchEntry] = []
    #endif
    #if HAS_ADHAN
    private static let prayerIslamEntries: [SettingsSearchEntry] = [
        .init(title: "Turn Over at Fajr", path: "Islam Settings → Libraries", keywords: "daily rollover fajr midnight day boundary of the day", destination: .islamPage(.libraries)),
    ]
    #else
    private static let prayerIslamEntries: [SettingsSearchEntry] = []
    #endif
}

#endif

/// The readers that keep their own font and size, named by what this app ships: the hadith
/// books are HAS_HADITH (Al-Quran and Al-Adhan have no Hadith Settings to point at), the Quran
/// reader HAS_QURAN.
enum IslamSettingsCopy {
    #if HAS_QURAN && HAS_HADITH
    static let ownFonts = String(localized: "The hadith books use this font too.")
    static let ownArabicSizes = String(localized: "For the duas, the dhikr and the 99 Names. The Quran, the hadith books and the alphabet keep their own sizes.")
    #elseif HAS_QURAN
    static let ownFonts = ""
    static let ownArabicSizes = String(localized: "For the duas, the dhikr and the 99 Names. The Quran and the alphabet keep their own sizes.")
    #else
    static let ownFonts = ""
    static let ownArabicSizes = String(localized: "For the duas, the dhikr and the 99 Names. The alphabet keeps its own size.")
    #endif
}
