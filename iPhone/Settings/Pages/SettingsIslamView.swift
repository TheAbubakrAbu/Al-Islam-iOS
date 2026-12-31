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

/// The Islam Settings gear at the top right of the Al-Islam tab, as the Quran and Hadith tabs carry theirs
/// (Abu, 2026-09-20). Before it the screen could only be reached by leaving for the Settings tab, which is a
/// long way to go to change the face of the dua you are reading.
///
/// The tab's own page only: every page it opens has Islam Settings at the foot of its ⋯ (`PageBar`). It reads
/// the accent from the appearance snapshot instead of observing `Settings`, whose publishes must not re-diff
/// the tab.
private struct IslamSettingsGear: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(\.isSidebarColumn) private var isSidebarColumn
    @State private var showIslamSettings = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    // iPad and Mac: the page open beside the sidebar has it, so the sidebar's own was the same
                    // door twice in one row (the Quran and Hadith tabs' rule).
                    if !isSidebarColumn {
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
            .sheet(isPresented: $showIslamSettings) {
                SettingsIslamView(presentedAsSheet: true)
                    .smallMediumSheetPresentation()
            }
    }
}

extension View {
    /// The gear, on the tab's own page only: every page inside it has the same settings in its ⋯ (`PageBar`).
    func islamSettingsToolbar() -> some View { modifier(IslamSettingsGear()) }
}

// MARK: - The bar of every page

extension View {
    /// The same bar on a sheet or a page of another tab: no Islam Settings in its menu (a tafsir, a comparison).
    func pageBar(share: PageShare?, fitsTitle: Bool = true) -> some View {
        modifier(PageBar(share: share, settings: false, fitsTitle: fitsTitle))
    }
}

/// What a page hands its bar from outside it (`View.pageBarShare`, `.pageBarSlides`, `.pageBarHidesEnglish`,
/// `.pageBarItems`), for a page whose bar is put on by the list it is in.
struct PageBarOwn {
    var share: PageShare?
    /// The page has a share screen of its own (a letter's card), opened instead of the page's.
    var shareAction: (() -> Void)?
    /// The page has readings to hide (`Settings.hideEnglishInArabicLetters`).
    var hidesEnglish = false
    /// The page's own summary, for a page the AI reads in its own way (a tafsir's editions, a comparison).
    var summarize: (() -> Void)?
    /// The page's slides (LessonSlides.swift).
    var slides: (() -> Void)?
    /// The page's own rows, above Islam Settings.
    var items: (() -> AnyView)?
}

private struct PageBarOwnKey: EnvironmentKey {
    static let defaultValue = PageBarOwn()
}

extension EnvironmentValues {
    var pageBarOwn: PageBarOwn {
        get { self[PageBarOwnKey.self] }
        set { self[PageBarOwnKey.self] = newValue }
    }
}

extension View {
    /// What the page's Share sends, for a page whose bar does not know it.
    func pageBarShare(_ share: PageShare?, action: (() -> Void)? = nil) -> some View {
        transformEnvironment(\.pageBarOwn) { own in
            if let share { own.share = share }
            if let action { own.shareAction = action }
        }
    }

    /// Show as Slides in the page's menu.
    func pageBarSlides(_ show: @escaping () -> Void) -> some View {
        transformEnvironment(\.pageBarOwn) { $0.slides = show }
    }

    /// Summarize with AI in the page's menu, for a page with a summary of its own. Nil takes the row out.
    func pageBarSummarize(_ summarize: (() -> Void)?) -> some View {
        transformEnvironment(\.pageBarOwn) { $0.summarize = summarize }
    }

    /// Hide English in the page's menu, on a page of letters whose readings it hides.
    func pageBarHidesEnglish(_ offered: Bool = true) -> some View {
        transformEnvironment(\.pageBarOwn) { $0.hidesEnglish = offered }
    }

    /// The page's own rows in its menu: New Rows, Reset, Sort.
    func pageBarItems<Items: View>(@ViewBuilder _ items: @escaping () -> Items) -> some View {
        transformEnvironment(\.pageBarOwn) { $0.items = { AnyView(items()) } }
    }
}

/// The page an article's AI reads (`selectableArticleList(article:)`, `searchablePage`).
struct PageBarArticle {
    let id: String
    /// A generated page's own sections (a prophecy, a prophet's sign), for an id the corpus does not carry.
    var fallback: IslamArticle?
    /// The page's text built on the tap, for a page that would pay to build it on every render.
    var make: (() -> IslamArticle?)?

    /// The corpus's article, or the page's own.
    var text: IslamArticle? { IslamArticles.all.first { $0.id == id } ?? fallback ?? make?() }
}

/// The bar of every page the tabs open: Back on the left, the page's whole name in the middle, one ⋯ on the
/// right (Abu, 2026-12-29: "I want consistency with buttons toolbars and everything, reuse shared components",
/// and the pick of three layouts shown on real pages).
///
/// The menu reads the same on every page, top to bottom: Share and Copy Link, Summarize with AI and Ask AI, what
/// the page alone has, Islam Settings. A row a page has no use for is not there; the order never changes. The foot
/// of the page holds only its tool (a search field, a size slider) and Previous and Next.
///
/// Until then the bar held what each page had thought of: ✦ and a gear on an article, an eye and a gear on a letter,
/// a gear standing LEFT of Share on the pages whose Share was a `.primaryAction`, which takes the corner whatever
/// the order. One button cannot be in the wrong order, and it leaves a long name room.
///
/// `searchablePage` and `selectableArticleList` put it on their pages; the rest take `islamPageBar(share:)`. In a sheet
/// it stands across from the sheet's ✕ and leaves Islam Settings out, as it does on a page of another tab.
struct PageBar: ViewModifier {
    @Environment(\.pageBarOwn) private var own
    @Environment(\.isSidebarColumn) private var isSidebarColumn
    @Environment(\.nowPlayingInSheet) private var inSheet
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var share: PageShare? = nil
    /// The resource of the Islam tab the page belongs to (`IslamDestination`'s raw value), for a page with no
    /// link of its own: Share sends the resource's, under the page's name.
    var resource: String? = nil
    /// Nil for a page the AI has no text of.
    var article: PageBarArticle? = nil
    /// False on a page of another tab, where Islam Settings changes nothing.
    var settings = true
    /// False for a page that writes its own middle ("Lesson 3 of 25").
    var fitsTitle = true

    @State private var showIslamSettings = false
    @State private var title: PageTitleFit?
    /// The page's name as the bar has it, read by the probe.
    @State private var name = PageName()
    /// The open AI sheet and the article it is about, as one item: a value read only inside a
    /// `sheet(isPresented:)` closure is not a dependency of the body, so the sheet was built with the one from
    /// before the tap and opened unfocused.
    @State private var request: Request?

    private struct Request: Identifiable {
        enum Kind { case chat, summary }
        let id = UUID()
        let kind: Kind
        let article: IslamArticle?
    }

    private var link: AppLink? { (share ?? own.share)?.link ?? (own.share == nil ? resource.map { .resource($0) } : nil) }
    private var canShare: Bool { share != nil || own.share != nil || own.shareAction != nil || resource != nil }
    /// Hidden without Apple Intelligence, the OnDeviceAsk rule.
    private var hasAI: Bool { (article != nil || own.summarize != nil) && OnDeviceAsk.isAvailable }
    private var hasSettings: Bool { settings && !inSheet && !isSidebarColumn }
    private var hasOwn: Bool { own.hidesEnglish || own.slides != nil || own.items != nil }

    func body(content: Content) -> some View {
        content
            // For this page's bar and no other: a page opened in a sheet over this one has its own.
            .environment(\.pageBarOwn, PageBarOwn())
            .background(PageTitleProbe(isOn: fitsTitle, name: name, fit: $title))
            .toolbar {
                if let title {
                    ToolbarItem(placement: .principal) { PageTitle(fit: title) }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if canShare || hasAI || hasOwn || hasSettings { menu }
                }
            }
            .sheet(isPresented: $showIslamSettings) {
                SettingsIslamView(presentedAsSheet: true)
                    .smallMediumSheetPresentation()
            }
            .sheet(item: $request) { request in
                switch request.kind {
                case .chat:
                    AskAIChatSheet(focusArticle: request.article)
                case .summary:
                    #if canImport(FoundationModels)
                    if let article = request.article { ArticleSummarySheet(article: article) }
                    #endif
                }
            }
            #if DEBUG
            .onAppear(perform: debugOpen)
            #endif
    }

    private var menu: some View {
        // A plain Menu: it opens on the tap (no double-tap shortcut to wait out).
        Menu {
            if canShare {
                MenuRow {
                    MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up", columns: 2, action: openShare)
                    if let link {
                        MenuRowButton(String(localized: "Copy Link"), systemImage: "link", columns: 2) { AppLinkShare.copy(link) }
                    }
                }
            }
            if hasAI, article == nil, let summarize = own.summarize {
                Button {
                    Settings.shared.hapticFeedback()
                    summarize()
                } label: {
                    Label("Summarize with AI", systemImage: "text.append")
                }
            } else if hasAI {
                MenuRow {
                    #if canImport(FoundationModels)
                    MenuRowButton(String(localized: "Summarize with AI"), systemImage: "text.append", columns: 2) { ask(.summary) }
                    #endif
                    MenuRowButton(String(localized: "Ask AI"), systemImage: "sparkles", columns: 2) { ask(.chat) }
                }
            }
            if let items = own.items { items() }
            if own.hidesEnglish { HideEnglishMenuItem() }
            if let slides = own.slides {
                Button {
                    Settings.shared.hapticFeedback()
                    slides()
                } label: {
                    Label("Show as Slides", systemImage: "play.rectangle")
                }
            }
            if hasSettings {
                if canShare || hasAI || hasOwn { Divider() }
                Button {
                    Settings.shared.hapticFeedback()
                    showIslamSettings = true
                } label: {
                    Label("Islam Settings", systemImage: "gear")
                }
            }
        } label: {
            MoreGlyph()
        }
        .fixedMenuOrder()
        // The tabs' gears' ink: a tool of the bar, quiet beside the page's own color.
        .tint(Settings.shared.adhanInk(.words))
        .accessibilityLabel("More")
        .accessibilityIdentifier("pageMoreMenu")
    }

    private func openShare() {
        if let action = own.shareAction {
            Settings.shared.hapticFeedback()
            action()
        } else if let sent = share ?? own.share {
            AppLinkShare.share(sent)
        } else if let resource {
            AppLinkShare.share(.resource(resource, title: name.title))
        }
    }

    /// Summarize hands the whole page to `SummarizeSheet`, with follow-up questions grounded on the same text; Ask AI
    /// opens the chat on the article, every answer reading its sections first (`AskAIChatView.focusArticle`). A
    /// page whose text is still loading (a hadith's explanation, read off the main thread) has nothing to
    /// summarize yet: the summary waits for the next tap rather than open empty.
    private func ask(_ kind: Request.Kind) {
        let text = article?.text
        if kind == .summary, text == nil { return }
        request = Request(kind: kind, article: text)
    }

    #if DEBUG
    private static var debugOpened = false
    private static var debugShare = 0

    /// `-articleAskAI`, `-articleSummarize`, `-pageShare`: open the chat, the summary or the share screen as the page
    /// appears (with `-islamOpenArticle <id>`; `-askAI "q"` then asks inside the chat). Once per launch:
    /// onAppear runs again on every pop.
    private func debugOpen() {
        let arguments = ProcessInfo.processInfo.arguments
        guard !Self.debugOpened else { return }
        if arguments.contains("-pageShare"), canShare {
            // The page asked for is the last to appear: the library it is in comes first.
            Self.debugShare += 1
            let mine = Self.debugShare
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                guard mine == Self.debugShare else { return }
                Self.debugOpened = true
                openShare()
            }
        } else if hasAI, arguments.contains("-articleSummarize") || arguments.contains("-articleAskAI") {
            Self.debugOpened = true
            debugAsk(arguments.contains("-articleSummarize") ? .summary : .chat, tries: 8)
        }
    }

    /// A second at a time until the page's text has loaded.
    private func debugAsk(_ kind: Request.Kind, tries: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            if article?.text != nil || tries <= 1 { ask(kind) } else { debugAsk(kind, tries: tries - 1) }
        }
    }
    #endif
}

/// The ⋯ of every bar in the app: the three dots alone, inside the circle the system draws for a bar's button
/// (icons.md: "More" is `ellipsis`). `ellipsis.circle` drew a second circle inside that one.
struct MoreGlyph: View {
    var body: some View { Image(systemName: "ellipsis") }
}

/// Hide English or Show English, as a row of a page's menu. One setting, so hiding the readings on any page of
/// letters hides them on all; Islam Settings has the same switch. A view of its own, so the flag redraws it alone.
private struct HideEnglishMenuItem: View {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    var body: some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { settings.hideEnglishInArabicLetters.toggle() }
        } label: {
            Label(settings.hideEnglishInArabicLetters ? String(localized: "Show English") : String(localized: "Hide English"),
                  systemImage: settings.hideEnglishInArabicLetters ? "eye" : "eye.slash")
        }
    }
}

#if canImport(FoundationModels)
/// "Summarize with AI" on an article page: `SummarizeSheet` over the whole page. The model reads
/// English (`OnDeviceAsk.supportsArabic`), so while it has no Arabic the page's Arabic words are left
/// out of what it reads; the reader sees only the summary, never the source, so nothing on screen
/// changes. A Tajweed Foundations page is translated, so its title is shown in the reader's language;
/// the articles are English and keep theirs.
private struct ArticleSummarySheet: View {
    let article: IslamArticle

    var body: some View {
        // The whole page, every section under its heading: the sheet reads a long one in parts.
        let source = article.summarySource(limit: .max, keepArabic: OnDeviceAsk.supportsArabic)
        SummarizeSheet(
            title: article.title,
            displayTitle: TajweedTopic.topic(pageID: article.id) != nil || article.id.hasPrefix(IslamArticle.lessonPrefix)
                ? article.title.localizedDisplay : nil,
            sourceText: source.text,
            isPage: true
        )
    }
}
#endif

// MARK: - A name that fits

/// How a page's name is set where the bar would cut it: the type, the lines, and the width it is given.
struct PageTitleFit: Equatable {
    let title: String
    let font: UIFont
    let lines: Int
    let width: CGFloat

    /// Nil when the bar holds `title` on one line at its own size, and the system's title is left alone. Otherwise the
    /// largest type that keeps every word: a little smaller on one line, then on two (a bar is 44 points tall:
    /// two lines of 14), in the narrowest width that still does, so the two come out about even.
    static func fitting(_ title: String, in room: CGFloat, font: UIFont) -> PageTitleFit? {
        guard !title.isEmpty, room > 60 else { return nil }
        func lines(_ font: UIFont, _ width: CGFloat) -> Int {
            let box = (title as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                                       options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                       attributes: [.font: font], context: nil)
            return Int((box.height / font.lineHeight).rounded())
        }
        if lines(font, room) <= 1 { return nil }
        for (step, most) in [(1, 1), (2, 1), (3, 2), (4, 2), (5, 2), (6, 2)] as [(CGFloat, Int)] {
            let smaller = font.withSize(font.pointSize - step)
            guard lines(smaller, room - 2) <= most else { continue }
            guard most == 2 else { return PageTitleFit(title: title, font: smaller, lines: 1, width: room) }
            var width = room
            while width > 90, lines(smaller, width - 8) <= 2 { width -= 6 }
            return PageTitleFit(title: title, font: smaller, lines: 2, width: width)
        }
        return PageTitleFit(title: title, font: font.withSize(font.pointSize - 6), lines: 2, width: room)
    }
}

/// A page's name, whole. The bar offers its middle one line of height, so two lines take their own
/// (`fixedSize`), and `minimumScaleFactor` alone would only shrink them into it.
private struct PageTitle: View {
    let fit: PageTitleFit

    var body: some View {
        Text(verbatim: fit.title)
            .font(Font(fit.font))
            .lineLimit(fit.lines)
            .multilineTextAlignment(.center)
            .frame(maxWidth: fit.width)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The page's name, kept for Share without redrawing the page.
private final class PageName { var title = "" }

/// Reads the name the page gave its bar and the bar's width, and says when the two do not fit. Read from UIKit
/// so that every page has it without naming itself twice: 419 pages write `.navigationTitle`, in fifteen languages,
/// and which of them are too long is only known on the screen.
private struct PageTitleProbe: UIViewRepresentable {
    let isOn: Bool
    let name: PageName
    @Binding var fit: PageTitleFit?

    func makeUIView(context: Context) -> Probe { Probe() }

    func updateUIView(_ probe: Probe, context: Context) {
        probe.name = name
        probe.report = { next in
            let next = isOn ? next : nil
            if fit != next { fit = next }
        }
        probe.measure()
    }

    final class Probe: UIView {
        var report: ((PageTitleFit?) -> Void)?
        weak var name: PageName?
        private var measured: (title: String, room: CGFloat)?
        private var waiting = false

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            measure()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            measure()
        }

        /// A turn later: SwiftUI hands the bar its title after the page's views are made, and a state is not set
        /// from inside an update.
        func measure() {
            guard report != nil, window != nil, !waiting else { return }
            waiting = true
            DispatchQueue.main.async { [weak self] in
                self?.waiting = false
                self?.measureNow()
            }
        }

        private func measureNow() {
            guard let report, window != nil else { return }
            let screens = sequence(first: self as UIResponder, next: \.next).lazy.compactMap { $0 as? UIViewController }
            guard let screen = screens.first(where: { $0.parent is UINavigationController }),
                  let bar = screen.navigationController?.navigationBar,
                  let title = screen.navigationItem.title, !title.isEmpty else { return }
            name?.title = title
            // Back on one side and ⋯ on the other, and the title centred between them, so it has what is left
            // of the wider side twice. Before iOS 26, Back wears a word.
            var sides: CGFloat = 142
            if #unavailable(iOS 26.0) { sides = 200 }
            let room = bar.bounds.width - bar.safeAreaInsets.left - bar.safeAreaInsets.right - sides
            guard measured?.title != title || measured?.room != room else { return }
            measured = (title, room)
            let own = bar.standardAppearance.titleTextAttributes[.font] as? UIFont ?? .systemFont(ofSize: 17, weight: .semibold)
            // The font answers at the reader's text size, but a bar never draws its title above 17: measured at the
            // largest sizes, a short name came out as two lines three times as tall as the bar.
            report(PageTitleFit.fitting(title, in: room, font: own.withSize(min(own.pointSize, 17))))
        }
    }
}

// MARK: - Settings-search entries (kept in THIS file, next to the screens they describe)
extension SettingsSearchEntry {
    static let islamEntries: [SettingsSearchEntry] = [
        .init(title: "Islam Settings", path: "Al-Islam", keywords: "islam arabic font dua dhikr names alphabet libraries sunnah reminders", destination: .islamSettings),
        .init(title: "Need a Hand? on the Islam Tab", path: "Islam Settings → Help & Tips", keywords: "need a hand help shortcuts questions show hide islam tab getting started arabic size fajr day begin", destination: .helpAndTips(.islam)),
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
