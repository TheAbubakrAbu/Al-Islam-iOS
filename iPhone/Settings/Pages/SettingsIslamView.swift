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
/// It wears BOTH of Al-Islam's colours (yellow into green, `SettingsTint.islam`) because unlike the other
/// three it is not one tab: it is the whole of the rest of the app.
struct SettingsIslamView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The size this screen reads at: the device's own, or the Islam tab's Text Size when the gear's
    /// sheet opened it from there (the sheet inherits the tab's `dynamicTypeSize`).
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

    /// The root: a table of contents, the Quran and Hadith settings pattern exactly - the controls live one
    /// push away - on the page-search scaffold, so "arabic font" typed here finds the face picker.
    private var settingsList: some View {
        SettingsScopedSearch(scope: .islam, resolve: resolveSearchDestination) {
            Section(header: Text("READING")) {
                islamPageLink(.arabicText) { arabicTextDestination }
                islamPageLink(.textSize) { IslamTextSizeSettingsView() }
                islamPageLink(.alphabet) { alphabetDestination }
            }

            // READING, then MORE, as on Quran Settings (2026-11-25, Design Grammar section 8). The
            // second card was headed ISLAM TAB, the words the Adhan and Hadith pages use for their
            // section of switches (ON THE ADHAN TAB), over a card of doors; and Sunnah Reminders
            // stood alone under REMINDERS, a header for one row.
            Section(header: Text("MORE")) {
                islamPageLink(.libraries) { librariesDestination }

                // The same screen Quran Settings and Notifications open (Abu, 2026-09-20: "sunnah
                // reminders should also be in islam settings"). The reminders are acts of worship
                // across the whole day, not only Quran reading, so this is a door they were missing,
                // not a copy: one `SunnahRemindersView`, three ways in.
                #if HAS_QURAN
                islamPageLink(.sunnahReminders) { SunnahRemindersView() }
                #endif

                // The same screen the Settings tab opens from its top card: the welcome's answer,
                // the Start Here guide it switches on at the top of the Islam tab, and the replay.
                AboutYouSettingsRow(tint: SettingsTint.islam, secondaryTint: SettingsTint.islamSecondary)
            }

            // Last on the page (Abu, 2026-10-10): a page opens on its own settings, and the tips and
            // the Need a Hand? switch wait at the foot.
            TipsSection(area: .islam, resolve: resolveSearchDestination)
            // The Islam tab's Need a Hand? questions, named here with their switch (HelpDoors.swift).
            HelpDoorsSettingsSection(area: .islam)
        }
    }

    private func islamPageLink<Destination: View>(
        _ page: SettingsIslamPage,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink(destination: LazyDestination(build: destination)) {
            SettingsRowLabel(title: page.title, systemImage: page.systemImage, subtitle: page.caption,
                             tint: SettingsTint.islam, secondaryTint: SettingsTint.islamSecondary)
        }
        .tint(settings.accentColor.color)
    }

    /// The FONT section's footer: what the face covers, then where the chosen hand comes from.
    private var arabicFontFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("The Arabic face used by the duas, the dhikr and remembrances, the 99 Names of Allah, and the Arabic alphabet. \(IslamSettingsCopy.ownFonts)")
            Text(settings.islamArabicFace.historyCaption.localizedDigits)
        }
    }

    /// The sub-screen behind each root row, for the deep links and the page search.
    @ViewBuilder
    private func islamPageDestination(_ page: SettingsIslamPage) -> some View {
        switch page {
        case .arabicText: arabicTextDestination
        case .textSize: IslamTextSizeSettingsView()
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
                // The footer is the chosen face's own story - the same caption the Quran and hadith
                // font pickers show, from `IslamArabicFace.historyCaption`.
                Section(header: Text("FONT"), footer: arabicFontFooter) {
                    IslamArabicFontPicker()
                }

                // The Islam tab's own switch (Abu, 2026-09-20), beside the Quran's and the hadith
                // books': each area of the app decides for itself.
                Section(header: Text("HIGHLIGHTS")) {
                    SettingsToggle(String(localized: "Highlight Allah"), caption: String(localized: "The name of Allah in red across the duas, dhikr, tasbih, 99 Names, daily cards and article quotes. \(IslamSettingsCopy.ownSwitches)"), isOn: $islamSettings.highlightAllahNamesIslam)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Arabic Text")
    }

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
                        footer: Text("How much larger the Arabic reads on the alphabet screens. A floor: the letters never render smaller than your device's own text size.")) {
                    VStack(alignment: .leading, spacing: 12) {
                        AlphabetReadingPreview(size: letterTypeSize(steps: liveLetterSteps ?? settings.arabicLetterSizeIndex))
                            .onChange(of: islamSettings.arabicLetterSizeIndex) { _ in liveLetterSteps = nil }

                        FontSizeSlider(String(localized: "Arabic Size"), value: letterStepsBinding, in: 0...Double(Settings.arabicLetterSizeSteps),
                                       sample: nil,
                                       fontName: settings.nonQuranArabicFontName, glyph: "ب",
                                       label: { IslamTextSize.name(letterTypeSize(steps: Int($0.rounded()))) },
                                       onLiveChange: { liveLetterSteps = Int($0.rounded()) })

                        SettingsToggle(String(localized: "Use Device Text Size"), isOn: letterFollowsDeviceBinding)
                    }
                }

                Section(header: Text("PRACTICE")) {
                    SettingsToggle(String(localized: "Hide English Readings"), caption: String(localized: "Hides the transliterations (\"ba\", \"bi\", \"bu\") under the tashkeel glyphs, so the marks can be practised from the Arabic alone."), isOn: $islamSettings.hideEnglishInArabicLetters)

                    SettingsToggle(String(localized: "Use Quranic Sukoon"), caption: String(localized: "Writes the practice syllables with the Uthmani sukoon (\u{06E1}) instead of the plain one (\u{0652}), the exact mark shape the mushaf prints."), isOn: $islamSettings.quranicSukoonInLetterPractice)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Arabic Alphabet")
    }

    /// The size the alphabet screens read at before their floor: the Al-Islam tab's Text Size, or
    /// the device's own while that follows the device.
    private var alphabetBaseSize: DynamicTypeSize { IslamTextSize.size(for: settings.islamTextSize) ?? deviceSize }

    /// The floor one slider position sets, as the size the letters then read at.
    private func letterTypeSize(steps: Int) -> DynamicTypeSize {
        Settings.arabicLetterTypeSize(steps: steps, above: alphabetBaseSize)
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
                Section(header: Text("ARTICLES"),
                        footer: Text("Short keeps each article's core and its key evidence; Full is the whole article; Diagrams shows only an article's diagrams and key terms. Articles open in the version you pick here, and the switch at the top of each article shows the others.")) {
                    Picker("Article Length", selection: $islamSettings.islamArticleLengthRaw) {
                        Text("Short").tag(ArticleLength.short.rawValue)
                        Text("Full").tag(ArticleLength.long.rawValue)
                        Text("Diagrams").tag(ArticleLength.diagrams.rawValue)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: settings.islamArticleLengthRaw) { _ in settings.hapticFeedback() }
                }

                Section(header: Text("LAYOUT")) {
                    SettingsToggle(String(localized: "Grid Mode"),
                                   caption: String(localized: "Shows the Islamic resources as tiles instead of rows. The 99 Names and the Arabic alphabet keep their own grid switches, in each screen's toolbar."),
                                   isOn: Binding(get: { settings.islamGridMode }, set: { settings.islamGridMode = $0 }))
                }

                // A reader, 2026-12-01: the streaks on the counter made dhikr feel like a game. The
                // numbers stay in Your Progress, so turning this off loses nothing.
                Section(header: Text("DHIKR AND DUA")) {
                    SettingsToggle(String(localized: "Show Tasbih Stats"),
                                   caption: String(localized: "Today's count, your day streak, your best streak and the lifetime total, on the Tasbih Counter. Your Progress shows them either way."),
                                   isOn: $islamSettings.showTasbihStats)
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
        SettingsToggle(String(localized: "Show Word of the Day"), caption: String(localized: "One Arabic word a day on the Al-Islam tab, with its root and where it appears in the Quran."), isOn: $quranDisplay.showWordOfTheDay)
    }
    #endif

    #if HAS_ADHAN
    private var fajrTurnoverToggle: some View {
        SettingsToggle(String(localized: "Turn Over at Fajr"), caption: String(localized: "Every daily feature changes at Fajr rather than at midnight, so the day begins with the prayer. Without a location set, the boundary is midnight."), isOn: $systemSettings.dailyRolloverAtFajr)
            .onChange(of: settings.dailyRolloverAtFajr) { _ in settings.dailyRolloverSwitchChanged() }
    }
    #endif
}

// MARK: - Text Size

/// The sizes the Islam tab can be set to, smallest first: the standard Dynamic Type steps and the
/// first two accessibility sizes. The Quran and hadith readers size their text in points, from their
/// own settings; the Islam tab's hundreds of article pages use text STYLES, so the one control that
/// sizes all of them is a Dynamic Type override (Abu, 2026-09-25: "for settings in Islam have a text
/// size").
enum IslamTextSize {
    static let steps: [DynamicTypeSize] = [
        .xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge, .accessibility1, .accessibility2,
    ]

    /// The stored index as a size; nil (index -1) follows the device.
    static func size(for index: Int) -> DynamicTypeSize? {
        steps.indices.contains(index) ? steps[index] : nil
    }

    static func name(_ size: DynamicTypeSize) -> String {
        switch size {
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

extension View {
    /// Renders the Al-Islam tab at Islam Settings' Text Size. Applied once, at `IslamView`'s root:
    /// every resource and article opens inside that stack, so one modifier covers them all.
    func islamTextSize() -> some View {
        modifier(IslamTextSizeModifier())
    }
}

/// Reads its own `@AppStorage` rather than observing `Settings`, so the tab root does not re-render
/// on every Settings publish for one integer. It always applies ONE `dynamicTypeSize` (the chosen
/// size, or the environment's own when following the device) so switching between the two never
/// changes the tab's view identity, which would throw away its navigation stack.
private struct IslamTextSizeModifier: ViewModifier {
    @AppStorage("islamTextSize") private var index = -1
    @Environment(\.dynamicTypeSize) private var inherited
    @Environment(\.unboostedDynamicTypeSize) private var unboosted

    func body(content: Content) -> some View {
        let chosen = IslamTextSize.size(for: index)
        content
            .dynamicTypeSize(chosen ?? inherited)
            // A size the reader chose here is theirs everywhere on the tab: the iPad sidebar restores
            // `unboostedDynamicTypeSize` (`splitSidebarColumn`), which would otherwise hand it the
            // device's size instead. Following the device, the sidebar still sheds the pad boost.
            .environment(\.unboostedDynamicTypeSize, chosen ?? unboosted)
    }
}

/// Islam Settings -> Text Size: the slider with its sample, then the device-size switch, exactly the
/// shape of the Quran's and the hadith books' size controls (Abu, 2026-10-25: "needs to be like how it
/// works everywhere else: the toggle resets it but the slider is still there, and show an example").
/// The slider never leaves: following the device, it rests at the device's own step, and the switch
/// is what sends it back there.
struct IslamTextSizeSettingsView: View {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @Environment(\.dynamicTypeSize) private var deviceSize
    /// The slider's step while its thumb is down, for the article preview above it; nil reads the setting.
    @State private var liveIndex: Int?

    private var followsDevice: Bool { IslamTextSize.size(for: settings.islamTextSize) == nil }
    /// The device's own size as a slider step: where the thumb rests while following it, and where
    /// the switch leaves it when turned off, so nothing jumps until the slider moves. Read only while
    /// following: with a size chosen, the gear's sheet inherits that size as its environment.
    private var deviceIndex: Int { IslamTextSize.steps.firstIndex(of: deviceSize) ?? 3 }

    private var indexBinding: Binding<Double> {
        Binding(
            get: { Double(followsDevice ? deviceIndex : settings.islamTextSize) },
            set: { settings.islamTextSize = Int($0.rounded()) }
        )
    }

    private var followsDeviceBinding: Binding<Bool> {
        Binding(
            get: { followsDevice },
            set: { settings.islamTextSize = $0 ? -1 : deviceIndex }
        )
    }

    var body: some View {
        List {
            Group {
                Section(header: Text("SIZE"),
                        footer: Text("Applies to everything on the Al-Islam tab: the articles and guides, the duas and dhikr, the 99 Names and the libraries. \(IslamSettingsCopy.ownTextSizes)")) {
                    VStack(alignment: .leading, spacing: 12) {
                        // An article of the tab as the preview (`IslamReadingPreview`), moving with the
                        // thumb; following the device it reads at the device's size.
                        IslamReadingPreview(size: liveIndex.map { IslamTextSize.size(for: $0) ?? .large }
                                                ?? IslamTextSize.size(for: settings.islamTextSize))
                            .onChange(of: islamSettings.islamTextSize) { _ in liveIndex = nil }

                        FontSizeSlider(String(localized: "Text Size"), value: indexBinding, in: 0...Double(IslamTextSize.steps.count - 1),
                                       sample: nil,
                                       label: { IslamTextSize.name(IslamTextSize.size(for: Int($0.rounded())) ?? .large) },
                                       onLiveChange: { liveIndex = Int($0.rounded()) })

                        SettingsToggle(String(localized: "Use Device Text Size"), isOn: followsDeviceBinding)
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Text Size")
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
/// A screen with a trailing button of its OWN (the alphabet's and the 99 Names' grid toggles, the
/// calculator's Reset) hands that button in as `own` and is skipped at the door
/// (`IslamDestination.placesOwnSettingsGear`). Both then sit in ONE toolbar, own button first, which
/// is the only way to declare their order: an outer `.toolbar`'s items land BEFORE an inner one's, so
/// the door's gear came out on the wrong side of the grid toggle, and with no spacer between them
/// iOS 26 merged the pair into a single capsule (seen on the iPhone 17 Pro, 2026-09-20).
struct IslamSettingsToolbar<Own: View>: ViewModifier {
    @Environment(\.appearance) private var appearance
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

    /// Four shapes and no `if` inside the toolbar builder: conditional toolbar content needs iOS 16,
    /// and the spacer needs iOS 26. The spacer is what keeps the gear its own circle beside the
    /// screen's button (the Hadith tab's trailing toolbar has the same one for the same reason).
    @ViewBuilder
    private func toolbar(on content: Content) -> some View {
        if let own {
            if #available(iOS 26.0, *) {
                content.toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) { own() }
                    ToolbarSpacer(.fixed, placement: .navigationBarTrailing)
                    ToolbarItem(placement: .navigationBarTrailing) { gearButton }
                }
            } else {
                content.toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) { own() }
                    ToolbarItem(placement: .navigationBarTrailing) { gearButton }
                }
            }
        } else {
            content.toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { gearButton }
            }
        }
    }

    private var gearButton: some View {
        Button {
            Settings.shared.hapticFeedback()
            showIslamSettings = true
        } label: {
            Image(systemName: "gear")
        }
        .accessibilityLabel("Islam settings")
        .tint(appearance.accent)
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
        .init(title: "Need a Hand? on the Islam Tab", path: "Islam Settings", keywords: "need a hand help shortcuts questions show hide islam tab getting started text size fajr day begin", destination: .islamSettings, isAvailable: { !Settings.shared.hides(.pageHelpDoors) }),
        .init(title: "Highlight Allah (Islam)", path: "Islam Settings → Arabic Text", keywords: "highlight allah name red color dua dhikr adhkar tasbih articles islam", destination: .islamPage(.arabicText)),
        .init(title: "Text Size (Islam)", path: "Islam Settings → Text Size", keywords: "text size font bigger smaller larger dynamic type articles guides duas islam reading device sample", destination: .islamPage(.textSize)),
        .init(title: "Arabic Font (Islam)", path: "Islam Settings → Arabic Text", keywords: "arabic font face uthmani indopak hijazi kufi basic dua dhikr adhkar names alphabet islam", destination: .islamPage(.arabicText)),
        .init(title: "Arabic Size (Alphabet)", path: "Islam Settings → Arabic Alphabet", keywords: "arabic size slider letters alphabet bigger larger floor device sample", destination: .islamPage(.alphabet)),
        .init(title: "Hide English Readings", path: "Islam Settings → Arabic Alphabet", keywords: "hide english transliteration readings tashkeel letters practice ba bi bu", destination: .islamPage(.alphabet)),
        .init(title: "Use Quranic Sukoon", path: "Islam Settings → Arabic Alphabet", keywords: "quranic sukoon uthmani jazm letter practice mark", destination: .islamPage(.alphabet)),
        .init(title: "Grid Mode (Al-Islam)", path: "Islam Settings → Libraries", keywords: "grid list tiles rows islam resources layout", destination: .islamPage(.libraries)),
        .init(title: "Show Tasbih Stats", path: "Islam Settings → Libraries", keywords: "tasbih tasbeeh counter dhikr stats streak best lifetime today count hide game focus", destination: .islamPage(.libraries)),
        .init(title: "Article Length", path: "Islam Settings → Libraries", keywords: "article length short full long version read summary articles stories diagrams key terms cards", destination: .islamPage(.libraries)),
    ] + quranIslamEntries + prayerIslamEntries

    /// The Libraries and Reminders controls of the domains an app may not ship.
    #if HAS_QURAN
    private static let quranIslamEntries: [SettingsSearchEntry] = [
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

/// The readers that keep their own font and text size, named by what this app ships: the hadith
/// books are HAS_HADITH (Al-Quran and Al-Adhan have no Hadith Settings to point at), the Quran
/// reader HAS_QURAN.
enum IslamSettingsCopy {
    #if HAS_QURAN && HAS_HADITH
    static let ownFonts = String(localized: "The Quran and the hadith books keep their own fonts, in Quran Settings and Hadith Settings.")
    static let ownTextSizes = String(localized: "The Quran and the hadith books keep their own text sizes, in Quran Settings and Hadith Settings.")
    static let ownSwitches = String(localized: "The Quran and the hadith books have their own switches, in Quran Settings and Hadith Settings.")
    #elseif HAS_QURAN
    static let ownFonts = String(localized: "The Quran keeps its own fonts, in Quran Settings.")
    static let ownTextSizes = String(localized: "The Quran keeps its own text sizes, in Quran Settings.")
    static let ownSwitches = String(localized: "The Quran has its own switch, in Quran Settings.")
    #else
    static let ownFonts = ""
    static let ownTextSizes = ""
    static let ownSwitches = ""
    #endif
}
