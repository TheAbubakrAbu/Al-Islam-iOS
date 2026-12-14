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

                SettingsToggle(String(localized: "Show Hadith of the Day"), systemImage: "sun.max.fill",
                               chipTint: SettingsTint.hadith, isOn: $hadithSettings.showHadithOfTheDay)
            }

            Section(header: Text("READING")) {
                hadithPageLink(.readingView) { readingViewDestination }
                hadithPageLink(.arabicText) { arabicTextDestination }
                hadithPageLink(.englishText) { englishTextDestination }
            }

            // The tab's foldable sections, a switch each (TabSections.swift): YOUR SUMMARY and ABOUT
            // HADITH & THE SUNNAH, here because a section put away from the tab comes back only here.
            TabSectionsSettingsSection(area: .hadith)

            // The tutorial, the tips and the Need a Hand? questions, one door down (they took half
            // the page).
            HelpAndTipsRow(area: .hadith, resolve: resolveSearchDestination)
        }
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
        }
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
                    SettingsToggle(String(localized: "Show Hadith of the Day"), isOn: $hadithSettings.showHadithOfTheDay)

                    // The Quran settings' switch, here too (2026-12-13): it already turns the Hadith
                    // of the Day over, and a reader looking for that looks here. One stored value.
                    // Fajr comes from the prayer calculation, which only an app with prayer times has.
                    #if HAS_ADHAN
                    SettingsToggle(String(localized: "Daily Cards Turn Over at Fajr"), caption: String(localized: "The daily cards change at Fajr, not midnight"), isOn: $systemSettings.dailyRolloverAtFajr)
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
                        SettingsToggle(String(localized: "Show Grading in Arabic"),
                                       caption: String(localized: "Each grading in Arabic too, above the English"),
                                       isOn: $hadithSettings.showHadithArabicGrade)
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
                    Picker("Chain of Narrators", selection: chainPlacement) {
                        Text("Above").tag(ChainPlacement.above)
                        Text("Below").tag(ChainPlacement.below)
                        Text("Hidden").tag(ChainPlacement.hidden)
                    }
                    #if os(iOS)
                    .pickerStyle(.segmented)
                    #endif
                }

                if settings.showHadithArabic {
                    // Where each face comes from is a door, as on the Quran's Arabic Text page: it was this
                    // section's footer, about ten lines long.
                    Section(header: Text("FONT")) {
                        IslamArabicFontPicker()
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

                            FontSizeSlider(String(localized: "Arabic Font Size"), value: $hadithSettings.hadithArabicFontSize, in: 15...40,
                                           sample: nil,
                                           fontName: settings.hadithArabicWantsCustomFace ? settings.nonQuranArabicFontName : nil,
                                           glyph: "ب",
                                           onLiveChange: { liveArabicSize = $0 })

                            SettingsToggle(String(localized: "Use Device Text Size"), isOn: useSystemArabicFontSize)
                        }
                    }

                    // The Quran's Arabic Text page ends the same way (2026-12-13, the Quran and Hadith
                    // consistency pass): its most drastic, least recommended switch, last, under the
                    // same header and in the same words.
                    Section(header: Text("LETTERS AND MARKS")) {
                        SettingsToggle(String(localized: "Hide Tashkeel and Signs"), caption: String(localized: "No vowels or signs. Not recommended."), isOn: $hadithSettings.hideHadithTashkeel)
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Arabic Text")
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

                            FontSizeSlider(String(localized: "English Font Size"), value: $hadithSettings.hadithEnglishFontSize, in: 10...32,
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

// MARK: - Settings-search entries (kept in THIS file, next to the screens they describe)
extension SettingsSearchEntry {
    static let hadithEntries: [SettingsSearchEntry] = [
        .init(title: "Hadith Settings", path: "Al-Hadith", keywords: "bukhari muslim books", destination: .hadithSettings),
        .init(title: "Your Summary on the Hadith Tab", path: "Hadith Settings", keywords: "your summary tiles show hide remove collapse fold put away hadith of the day last read today hadith tab", destination: .hadithSettings),
        .init(title: "Need a Hand? on the Hadith Tab", path: "Hadith Settings → Help & Tips", keywords: "need a hand help shortcuts questions show hide hadith tab one language arabic english allah red", destination: .helpAndTips(.hadith), isAvailable: { !Settings.shared.hides(.pageHelpDoors) }),
        .init(title: "Show Hadith Arabic", path: "Hadith Settings → Arabic Text", keywords: "hadith arabic text toggle display", destination: .hadithPage(.arabicText)),
        .init(title: "Show Hadith Grading in Arabic", path: "Hadith Settings → Arabic Text", keywords: "grade grading graded verdict ruling authenticity sahih hasan daif da'if albani arabic الدرجة حكم صحيح حسن ضعيف", destination: .hadithPage(.arabicText)),
        .init(title: "Chain of Narrators: Above, Below or Hidden", path: "Hadith Settings → Arabic Text", keywords: "chain isnad narrators hide hidden show above below before after top bottom sanad", destination: .hadithPage(.arabicText)),
        .init(title: "Hadith Arabic Font & Size", path: "Hadith Settings → Arabic Text", keywords: "hadith arabic font face size slider system device", destination: .hadithPage(.arabicText)),
        .init(title: "Hide Tashkeel and Signs (Hadith)", path: "Hadith Settings → Arabic Text", keywords: "hide tashkeel harakat diacritics vowels marks fatha kasra damma clean plain hadith arabic", destination: .hadithPage(.arabicText)),
        .init(title: "Show Hadith English", path: "Hadith Settings → English Text", keywords: "hadith english translation narrator toggle display", destination: .hadithPage(.englishText)),
        .init(title: "Hadith English Font Size", path: "Hadith Settings → English Text", keywords: "hadith english font size slider system device", destination: .hadithPage(.englishText)),
        .init(title: "Highlight Allah (Hadith)", path: "Hadith Settings → Reading View", keywords: "highlight name of allah red color hadith arabic english", destination: .hadithPage(.readingView)),
        .init(title: "Show Hadith of the Day", path: "Hadith Settings → Reading View", keywords: "hadith of the day daily tile summary show hide", destination: .hadithPage(.readingView)),
        .init(title: "Daily Cards Turn Over at Fajr (Hadith)", path: "Hadith Settings → Reading View", keywords: "midnight fajr rollover day change hadith of the day daily", destination: .hadithPage(.readingView)),
        .init(title: "Show Chain Counts", path: "Hadith Settings → Reading View", keywords: "chains narrators books count ghareeb gharib azeez aziz mashhoor mashhur mutawaatir mutawatir ahad aahaad narrowest isnad", destination: .hadithPage(.readingView)),
        .init(title: "Show Chapter Headings", path: "Hadith Settings → Reading View", keywords: "chapter headings titles abwab bab baab babs sections kitab opening words bukhari tarajim tarjamah", destination: .hadithPage(.readingView)),
    ]
}

#endif
