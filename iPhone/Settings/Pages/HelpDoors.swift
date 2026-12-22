#if os(iOS)
import SwiftUI

// Need a Hand? (Abu, 2026-09-27: "Add Need Help Praying in adhan view (nagging mode), need help
// reading in quran view (arabic beginner mode). add that to other cool unique settings too").
//
// Every tab keeps a short run of questions, each a thing a reader on that tab might be asking, and
// the one setting that answers it: "Need Help Praying?" opens Nagging Mode from the prayer times,
// "Need Help Reading?" answers with Arabic Beginner Mode on the Quran. The settings are the ones the
// Settings tab's spotlight cards and the settings search already reach, so a door is a shortcut and
// never a second copy of a screen. Each card reads the setting's state out in a pill ("On", "Off",
// "Paused"), so the door is also a glance at where the setting stands.
//
// 2026-09-28 (Abu: "make them look better and act better and make them collapsible (if collapsed
// remove them completely) and mention parts of it in each respective settings"):
// - The rows are clear-glass cards, the family the tabs' grid tiles and the Ask AI banner belong to,
//   in one List row (so a press-and-hold is a `GridTileMenu`, never a `.contextMenu`, which would lift
//   the whole row with every card in it).
// - The header is the app's collapsible `SectionPillHeader`: its arrow folds the cards away, and folded
//   they are REMOVED from the List, not hidden in place, so nothing is left behind but the header.
// - A door lands on its answer. It used to open the settings ROOT, which pushed the page a beat
//   later, and Beginner Mode was then the tenth control down a long page. Now a door opens either a
//   focused screen, a settings page on its own (`SettingsSearchDestinationView.view(for:)`), or the
//   one control that answers it with the page one row below (`Landing.answer`).
// - Holding a card offers its quick switch ("Turn On Arabic Beginner Mode"), collapse, and Hide on
//   This Tab.
// - Each tab's settings page names that tab's questions and carries its switch
//   (`HelpDoorsSettingsSection`); Appearance > Look and Feel switches all four at once.
//
// Each card presented its own sheet from its own state until 2026-12-01 (a `.sheet` on the Section
// would be one Bool with two presenters, see `sheet-on-section-double-bridge`).
//
// 2026-12-01 (Abu, who had called the section "lowkey mad chopped and annoying", on the choices for it:
// "Do whatever u think is best"): the section left the tabs. Each tab's capsule row (Tutorial, About,
// then the tab's own doors; `TabCapsuleRow`) carries a Need a Hand? capsule, and the questions live in
// the ONE sheet it opens (`HelpDoorsSheet`, raised from the tab bar root by `HelpDoorsPresenter`). A
// question pushes its answer inside that sheet rather than raising a second one. "New to This Tab?" is
// gone: the Tutorial capsule leads the same row and is the tab's nudge now, so the run no longer
// starts with the tutorial. The collapse arrow and its trash went with the section.
//
// Later the same day (Abu: "Have more things on it too as well as unique features and beginner
// features and whatnot have that be a section"): each tab has a few more questions (Flight Mode, the
// adhan's sound and the mosque's offsets; Test Mode and the reciters; the hadith's sizes; the Islam
// tab's Arabic font), and the sheet goes on past them: the tab's Unique Features and Beginner Features
// (`HelpDoorFeatures`, its own tips), then MORE (the tab's tutorial and its tips).
//
// No em dashes and no spaced hyphens in any of this text (house rule); quoted labels are the app's own.

/// The tab a run of doors belongs to.
/// Each app lists only the tabs it has: Al-Adhan and Al-Quran share this file.
enum HelpDoorArea: String, CaseIterable, Identifiable {
    #if HAS_ADHAN
    case adhan
    #endif
    #if HAS_QURAN
    case quran
    #endif
    #if HAS_HADITH
    case hadith
    #endif
    case islam

    var id: String { rawValue }

    /// The tab's name as its tab bar item reads.
    var tabName: String {
        switch self {
        #if HAS_ADHAN
        case .adhan: return String(localized: "Adhan")
        #endif
        #if HAS_QURAN
        case .quran: return String(localized: "Quran")
        #endif
        #if HAS_HADITH
        case .hadith: return String(localized: "Hadith")
        #endif
        case .islam: return String(localized: "Islam")
        }
    }

    /// The settings page that carries this tab's switch.
    var settingsPageName: String {
        switch self {
        #if HAS_ADHAN
        case .adhan: return String(localized: "Prayer Settings")
        #endif
        #if HAS_QURAN
        case .quran: return String(localized: "Quran Settings")
        #endif
        #if HAS_HADITH
        case .hadith: return String(localized: "Hadith Settings")
        #endif
        case .islam: return String(localized: "Islam Settings")
        }
    }
}

struct HelpDoor: Identifiable {
    /// Where a door opens, pushed inside the Need a Hand? sheet (`HelpDoorsSheet`).
    enum Landing {
        /// A screen of its own: Nagging Mode, Sunnah Reminders, About You, Text Size, Sky Colors.
        case screen(() -> AnyView)
        /// A settings page by itself, never behind its settings root (`SettingsSearchDestinationView.view(for:)`).
        case page(SettingsSearchEntry.Destination)
        /// The one control that answers the question, first, and the pages that hold the rest one row
        /// below it. For a setting that sits deep in a long page (Beginner Mode, on Arabic Text), that
        /// is split across two (one language: Arabic Text and English Text), or that is one switch on
        /// a page about something else (the Fajr turnover, on Libraries).
        case answer(() -> AnyView, pages: [SettingsSearchEntry.Destination])
    }

    let id: String
    /// The tip (TipsAndTricks.swift) that tells of the same setting, which the sheet's Unique Features
    /// and Beginner Features sections then leave out: the question above already answers it.
    var tipID: String? = nil
    /// The question, as the card's title: "Need Help Praying?".
    let title: String
    /// What the setting does, under the title (two lines at most at the default sizes).
    let caption: String
    /// The setting the question opens, by name: "Nagging Mode". The settings page lists it beside the
    /// question, and a quick switch is named after it.
    let answerName: String
    let systemImage: String
    let tint: Color
    var secondaryTint: Color? = nil
    let landing: Landing
    /// The setting's state right now, in the card's pill: "On", "Off", "Paused", "2 on".
    var value: String? = nil
    /// The value reads as switched on, so its pill wears the accent.
    var isOn = false
    /// What the press-and-hold menu can do without opening anything.
    var actions: [HelpDoorAction] = []
}

/// A one-tap answer in a card's press-and-hold menu.
struct HelpDoorAction: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    /// One of several choices (the hadith language, the day's turnover): the current one wears a
    /// checkmark in place of its symbol.
    var isChosen = false
    let perform: () -> Void

    /// "Turn On Arabic Beginner Mode" or "Turn Off ...", for a door that is one switch.
    static func toggle(_ name: String, isOn: Bool, systemImage: String, set: @escaping (Bool) -> Void) -> HelpDoorAction {
        HelpDoorAction(id: "toggle", title: isOn ? String(localized: "Turn Off \(name)") : String(localized: "Turn On \(name)"),
                       systemImage: systemImage) { set(!isOn) }
    }
}

// MARK: - What each tab shows, and whether it shows it

extension Settings {
    private static func helpAreas(_ raw: String) -> Set<String> {
        Set(raw.split(separator: ",").map(String.init))
    }

    /// Stored in the tabs' own order, so the raw value is stable whichever order they were set in.
    private static func helpRaw(_ areas: Set<String>) -> String {
        HelpDoorArea.allCases.map(\.rawValue).filter(areas.contains).joined(separator: ",")
    }

    /// Whether this tab's capsule row carries Need a Hand? (its settings page's switch).
    func showsHelpDoors(_ area: HelpDoorArea) -> Bool {
        !Self.helpAreas(helpDoorsHiddenRaw).contains(area.rawValue)
    }

    func setShowsHelpDoors(_ area: HelpDoorArea, _ shown: Bool) {
        var hidden = Self.helpAreas(helpDoorsHiddenRaw)
        if shown { hidden.remove(area.rawValue) } else { hidden.insert(area.rawValue) }
        let raw = Self.helpRaw(hidden)
        if raw != helpDoorsHiddenRaw { helpDoorsHiddenRaw = raw }
    }

    /// The first open of a tab's Need a Hand? sheet puts that tab's capsule away, as the Tutorial capsule
    /// goes once its tutorial is taken (Abu, 2026-12-12: "Need a hand should also disappear after I open
    /// it the first time"). It goes the way the tab's settings switch would take it, so that switch says
    /// what the row shows and turning it back on keeps the capsule for good: the tab is remembered as
    /// opened (`needAHandOpenedRaw`), and later opens change nothing. The ⋯ menu keeps Need a Hand?
    /// either way. From the presenter's `open` only, which only buttons call.
    func noteNeedAHandOpened(_ area: HelpDoorArea) {
        var opened = Self.helpAreas(needAHandOpenedRaw)
        guard !opened.contains(area.rawValue) else { return }
        opened.insert(area.rawValue)
        needAHandOpenedRaw = Self.helpRaw(opened)
        setShowsHelpDoors(area, false)
    }

    /// Look and Feel's one switch for all four: on while any tab still shows its questions; turning
    /// it off puts every tab's away, turning it on brings every tab's back.
    var showHelpShortcuts: Bool {
        get { HelpDoorArea.allCases.contains { showsHelpDoors($0) } }
        set {
            let raw = newValue ? "" : HelpDoorArea.allCases.map(\.rawValue).joined(separator: ",")
            if raw != helpDoorsHiddenRaw { helpDoorsHiddenRaw = raw }
        }
    }

    /// The tabs that are not showing their questions, by name, for Look and Feel's caption.
    var hiddenHelpDoorTabs: [String] {
        HelpDoorArea.allCases.filter { !showsHelpDoors($0) }.map(\.tabName)
    }
}

// MARK: - The catalogue

/// Main actor: the doors are built inside a view body, and the Sunnah store they read is main-actor bound.
@MainActor
enum HelpDoorCatalog {
    /// The tab's questions. "New to This Tab?" led them from 2026-10-31 until 2026-12-01, when the
    /// Tutorial capsule took over the tab's nudge from the same row the Need a Hand? capsule sits in.
    static func doors(for area: HelpDoorArea, settings: Settings) -> [HelpDoor] {
        tabDoors(for: area, settings: settings)
    }

    private static func tabDoors(for area: HelpDoorArea, settings: Settings) -> [HelpDoor] {
        switch area {
        #if HAS_ADHAN
        case .adhan: return adhan(settings)
        #endif
        #if HAS_QURAN
        case .quran: return quran(settings, sunnah: SunnahReminderStore.shared)
        #endif
        #if HAS_HADITH
        case .hadith: return hadith(settings)
        #endif
        case .islam: return islam(settings)
        }
    }

    private static func onOff(_ on: Bool) -> String { on ? String(localized: "On") : String(localized: "Off") }

    #if HAS_ADHAN
    /// Prayer times: praying on time, praying away from home, and the sky above the times (or, with
    /// the sky off, the names the prayers go by).
    private static func adhan(_ settings: Settings) -> [HelpDoor] {
        let nagging = NaggingOptionsView.statusValue(settings)
        var travelActions: [HelpDoorAction] = []
        // With Automatic Traveling Mode on, the switch is the location's to flip, not the reader's
        // (its page disables it the same way).
        if !settings.travelAutomatic {
            travelActions.append(.toggle(String(localized: "Traveling Mode"), isOn: settings.travelingMode, systemImage: "airplane") { on in
                settings.setTravelingModeManually(on)
            })
        }

        var doors: [HelpDoor] = [
            HelpDoor(id: "adhan.nagging", tipID: "notif.nagging", title: String(localized: "Need Help Praying?"),
                     caption: String(localized: "Asks \u{201C}Did you pray?\u{201D} until you answer."),
                     answerName: String(localized: "Nagging Mode"),
                     systemImage: "exclamationmark.bubble.fill", tint: SettingsTint.notifications,
                     landing: .screen { AnyView(MoreNotificationView()) },
                     value: nagging, isOn: nagging == String(localized: "On")),
            HelpDoor(id: "adhan.travel", tipID: "adhan.travel", title: String(localized: "Traveling?"),
                     caption: String(localized: "Shorter, combined prayers away from home."),
                     answerName: settings.travelAutomatic ? String(localized: "Traveling Mode, set automatically") : String(localized: "Traveling Mode"),
                     systemImage: "airplane", tint: SettingsTint.prayer,
                     landing: .page(.prayerPage(.travelingMode)),
                     value: onOff(settings.travelingMode), isOn: settings.travelingMode,
                     actions: travelActions),
            // In the air (2026-12-01, with the sheet's longer run of questions). No pill: Flight Mode's
            // state belongs to its own store, which this list does not watch.
            HelpDoor(id: "adhan.flight", title: String(localized: "On a Plane?"),
                     caption: String(localized: "Prayer times that follow your flight."),
                     answerName: String(localized: "Flight Mode"),
                     systemImage: "airplane.departure", tint: SettingsTint.prayer,
                     landing: .page(.prayerPage(.flightMode))),
        ]
        // Which call each prayer gets, and the clock of the reader's own mosque (2026-12-01).
        let moved = [settings.offsetFajr, settings.offsetSunrise, settings.offsetDhuhr, settings.offsetAsr,
                     settings.offsetMaghrib, settings.offsetIsha].filter { $0 != 0 }.count
        doors.append(HelpDoor(id: "adhan.sound", tipID: "notif.perprayer", title: String(localized: "Want a Different Adhan?"),
                              caption: String(localized: "The full adhan, a short part of it, or a tone, prayer by prayer."),
                              answerName: String(localized: "Prayer Notifications"),
                              systemImage: "bell.and.waves.left.and.right.fill", tint: SettingsTint.notifications,
                              landing: .page(.notificationsPage(.prayerReminders))))
        doors.append(HelpDoor(id: "adhan.offsets", tipID: "adhan.offsets", title: String(localized: "Match Your Mosque?"),
                              caption: String(localized: "Move any prayer a few minutes, as your mosque does."),
                              answerName: String(localized: "Manual Offsets"),
                              systemImage: "slider.horizontal.3", tint: SettingsTint.prayer,
                              landing: .page(.prayerPage(.manualOffsets)),
                              value: moved == 0 ? String(localized: "Default") : String(localized: "\(moved) moved"), isOn: moved > 0))
        if settings.showSkyView {
            doors.append(HelpDoor(id: "adhan.skycolors", tipID: "adhan.skycolors", title: String(localized: "Want Your Own Sky?"),
                                  caption: String(localized: "Your own two colors for every prayer's sky."),
                                  answerName: String(localized: "Sky Colors"),
                                  systemImage: "paintpalette.fill", tint: SettingsTint.sky,
                                  landing: .screen { AnyView(SkyColorsView()) },
                                  value: settings.hasCustomSkyGradients ? String(localized: "Custom") : String(localized: "Default"),
                                  isOn: settings.hasCustomSkyGradients))
            #if HAS_WEATHER
            // The weather is opt-in (it sends the location to Apple Weather), so this is its door.
            // Al-Islam only, like iCloud Backup.
            doors.append(HelpDoor(id: "adhan.weather", tipID: "adhan.weather", title: String(localized: "Want the Weather on the Sky?"),
                                  caption: String(localized: "Clouds and rain on the sky, with the temperature, UV and humidity."),
                                  answerName: String(localized: "Weather"),
                                  systemImage: "cloud.sun.fill", tint: SettingsTint.sky,
                                  landing: .page(.prayerPage(.sky)),
                                  value: onOff(settings.skyShowsWeather), isOn: settings.skyShowsWeather,
                                  actions: [.toggle(String(localized: "Weather"), isOn: settings.skyShowsWeather, systemImage: "cloud.sun.fill") { on in
                                      withAnimation(.easeInOut) { settings.skyShowsWeather = on }
                                  }]))
            #endif
        } else {
            let renamed = Settings.renameablePrayerNames.filter { settings.customPrayerName(for: $0) != nil }.count
            doors.append(HelpDoor(id: "adhan.names", tipID: "adhan.names", title: String(localized: "Prefer Other Prayer Names?"),
                                  caption: String(localized: "Call the prayers what you call them."),
                                  answerName: String(localized: "Custom Prayer Names"),
                                  systemImage: "character.cursor.ibeam", tint: SettingsTint.prayer,
                                  landing: .page(.prayerPage(.customPrayerNames)),
                                  value: renamed == 0 ? String(localized: "Default") : String(localized: "\(renamed) renamed"), isOn: renamed > 0))
        }
        return doors
    }
    #endif

    #if HAS_QURAN
    /// The Quran: reading the script, reading along before knowing it, and the surahs of the week.
    private static func quran(_ settings: Settings, sunnah: SunnahReminderStore) -> [HelpDoor] {
        // Beginner Mode spaces out the Arabic, so with the Arabic hidden it has nothing to do (its
        // switch goes dead on Arabic Text); transliteration is Hafs an Asim's only.
        let beginner = settings.showArabicText && settings.beginnerMode
        let transliteration = settings.isHafsDisplay && settings.showTransliteration
        var beginnerActions: [HelpDoorAction] = []
        if settings.showArabicText {
            beginnerActions.append(.toggle(String(localized: "Arabic Beginner Mode"), isOn: settings.beginnerMode,
                                           systemImage: "text.word.spacing") { on in
                withAnimation(.easeInOut) { settings.beginnerMode = on }
            })
        }
        var transliterationActions: [HelpDoorAction] = []
        if settings.isHafsDisplay {
            transliterationActions.append(.toggle(String(localized: "Transliteration"), isOn: settings.showTransliteration,
                                                  systemImage: "character.textbox") { on in
                withAnimation(.easeInOut) { settings.showTransliteration = on }
            })
        }

        return [
            HelpDoor(id: "quran.beginner", tipID: "quran.beginnermode", title: String(localized: "Need Help Reading?"),
                     caption: String(localized: "Puts a space between every Arabic letter."),
                     answerName: String(localized: "Arabic Beginner Mode"),
                     systemImage: "text.word.spacing", tint: SettingsTint.quran,
                     landing: .answer({ AnyView(BeginnerModeAnswer()) }, pages: [.quranPage(.arabicText)]),
                     value: onOff(beginner), isOn: beginner, actions: beginnerActions),
            HelpDoor(id: "quran.transliteration", tipID: "quran.transliteration", title: String(localized: "Want Transliteration?"),
                     caption: String(localized: "Latin letters beneath the Arabic."),
                     answerName: String(localized: "Transliteration, on English Text"),
                     systemImage: "character.textbox", tint: SettingsTint.quran,
                     landing: .page(.quranPage(.englishText)),
                     value: onOff(transliteration), isOn: transliteration, actions: transliterationActions),
            HelpDoor(id: "quran.sunnah", tipID: "notif.sunnah", title: String(localized: "Want Al-Kahf Every Friday?"),
                     caption: String(localized: "Al-Kahf on Friday, al-Mulk before sleep."),
                     answerName: String(localized: "Sunnah Reminders"),
                     systemImage: "bell.badge", tint: SettingsTint.notifications,
                     landing: .screen { AnyView(SunnahRemindersView()) },
                     value: sunnah.enabledCount == 0 ? String(localized: "Off") : String(localized: "\(sunnah.enabledCount) on"),
                     isOn: sunnah.enabledCount > 0),
            // Memorizing and listening (2026-12-01, with the sheet's longer run of questions).
            HelpDoor(id: "quran.memorize", tipID: "quran.testmode", title: String(localized: "Memorizing?"),
                     caption: String(localized: "Test Mode hides the text so you recite from memory."),
                     answerName: String(localized: "Test Mode"),
                     systemImage: "eye.slash", tint: SettingsTint.quran,
                     landing: .page(.quranPage(.testMode))),
            HelpDoor(id: "quran.reciter", tipID: "quran.download", title: String(localized: "Want Another Reciter?"),
                     caption: String(localized: "Reciter: \(settings.currentReciterDisplayName)"),
                     answerName: String(localized: "Reciters"),
                     systemImage: "headphones", tint: SettingsTint.quran,
                     landing: .page(.reciters)),
        ]
    }
    #endif

    #if HAS_HADITH
    /// The hadith books: one language or both, and the name of Allah in red.
    private static func hadith(_ settings: Settings) -> [HelpDoor] {
        let language = HadithReadingLanguage.current(settings)
        return [
            HelpDoor(id: "hadith.language", tipID: "hadith.onelanguage", title: String(localized: "Reading in One Language?"),
                     caption: String(localized: "Read only the Arabic, or only the English."),
                     answerName: String(localized: "Arabic and English, or one of them"),
                     systemImage: "textformat", tint: SettingsTint.hadith,
                     landing: .answer({ AnyView(HadithLanguageAnswer()) },
                                      pages: [.hadithPage(.arabicText), .hadithPage(.englishText)]),
                     value: language.shortTitle, isOn: language != .both,
                     actions: HadithReadingLanguage.allCases.map { choice in
                         HelpDoorAction(id: choice.rawValue, title: choice.menuTitle, systemImage: choice.systemImage,
                                        isChosen: choice == language) {
                             withAnimation(.easeInOut) { choice.apply(to: settings) }
                         }
                     }),
            HelpDoor(id: "hadith.allah", tipID: "hadith.allah", title: String(localized: "Want Allah's Name in Red?"),
                     caption: String(localized: "His name in red, in Arabic and English."),
                     answerName: String(localized: "Highlight Allah, on Reading View"),
                     systemImage: "paintbrush.fill", tint: SettingsTint.hadith,
                     landing: .page(.hadithPage(.readingView)),
                     value: onOff(settings.highlightAllahNamesHadith), isOn: settings.highlightAllahNamesHadith,
                     actions: [.toggle(String(localized: "Highlight Allah"), isOn: settings.highlightAllahNamesHadith,
                                       systemImage: "paintbrush.fill") { on in
                         withAnimation(.easeInOut) { settings.highlightAllahNamesHadith = on }
                     }]),
            // The two sizes, which the settings keep on two pages (2026-12-01).
            HelpDoor(id: "hadith.textsize", title: String(localized: "Text Too Small?"),
                     caption: String(localized: "Larger Arabic, larger English, or both."),
                     answerName: String(localized: "Font sizes, on Arabic Text and English Text"),
                     systemImage: "textformat.size", tint: SettingsTint.hadith,
                     landing: .answer({ AnyView(HadithTextSizeAnswer()) },
                                      pages: [.hadithPage(.arabicText), .hadithPage(.englishText)])),
        ]
    }
    #endif

    /// The Islam tab: getting started (only while the Start Here guide is not already on the tab),
    /// the tab's own text size, and when its day turns over.
    private static func islam(_ settings: Settings) -> [HelpDoor] {
        var doors: [HelpDoor] = []
        if !StartHere.isShown(settings) {
            doors.append(HelpDoor(id: "islam.aboutyou", tipID: "app.aboutyou", title: String(localized: "Need Help Getting Started?"),
                                  caption: String(localized: "A Start Here guide, tailored to you."),
                                  answerName: String(localized: "About You"),
                                  systemImage: "sparkles", tint: SettingsTint.islam,
                                  secondaryTint: SettingsTint.islamSecondary,
                                  landing: .screen { AnyView(AboutYouSettingsView()) }))
        }
        // Simple Mode (Abu, 2026-10-10: "its too cluttered and too complex easy to get overwhelemd").
        // Never seen in Simple Mode itself: this whole section steps aside there.
        doors.append(HelpDoor(id: "islam.simple", tipID: "app.simple", title: String(localized: "Too Much on Screen?"),
                              caption: String(localized: "Simple Mode keeps each tab to its essentials."),
                              answerName: String(localized: "Simple Mode"),
                              systemImage: "rectangle.compress.vertical", tint: SettingsTint.islam,
                              secondaryTint: SettingsTint.islamSecondary,
                              landing: .screen { AnyView(SimpleModeSettingsView()) },
                              value: settings.simpleMode ? String(localized: "On") : String(localized: "Off"), isOn: settings.simpleMode,
                              actions: [.toggle(String(localized: "Simple Mode"), isOn: settings.simpleMode,
                                                systemImage: "rectangle.compress.vertical") { on in
                                  withAnimation(.easeInOut) { settings.simpleMode = on }
                              }]))
        // Islam Settings' Arabic size (2026-12-20); it took the place of a Text Size for the whole tab.
        let arabicSized = settings.islamArabicSizeIndex > 0
        doors.append(HelpDoor(id: "islam.textsize", title: String(localized: "Text Too Small?"),
                              caption: String(localized: "Make the Arabic of the duas, dhikr and Names larger."),
                              answerName: String(localized: "Arabic Text"),
                              systemImage: "textformat.size", tint: SettingsTint.islam,
                              secondaryTint: SettingsTint.islamSecondary,
                              landing: .page(.islamPage(.arabicText)),
                              value: arabicSized ? Settings.islamArabicSizeName(settings.islamArabicSizeIndex)
                                  : String(localized: "Device"),
                              isOn: arabicSized))
        // The face the duas, dhikr, Names and letters share (2026-12-01).
        doors.append(HelpDoor(id: "islam.font", tipID: "islam.font", title: String(localized: "Want Another Arabic Font?"),
                              caption: String(localized: "One Arabic font for the duas, dhikr, Names and letters."),
                              answerName: String(localized: "Arabic Text"),
                              systemImage: NewerSymbol.named("textformat.ar"), tint: SettingsTint.islam,
                              secondaryTint: SettingsTint.islamSecondary,
                              landing: .page(.islamPage(.arabicText))))
        #if HAS_ADHAN
        let atFajr = settings.dailyRolloverAtFajr
        doors.append(HelpDoor(id: "islam.fajr", tipID: "islam.fajr", title: String(localized: "When Does Your Day Begin?"),
                              caption: String(localized: "Daily cards turn over at Fajr, or midnight."),
                              answerName: String(localized: "Turn Over at Fajr"),
                              systemImage: "sunrise.fill", tint: SettingsTint.islam,
                              secondaryTint: SettingsTint.islamSecondary,
                              landing: .answer({ AnyView(DayBeginsAnswer()) }, pages: [.islamPage(.libraries)]),
                              value: atFajr ? String(localized: "Fajr") : String(localized: "Midnight"), isOn: atFajr,
                              actions: [
                                HelpDoorAction(id: "fajr", title: String(localized: "At Fajr"), systemImage: "sunrise",
                                               isChosen: atFajr) {
                                    withAnimation(.easeInOut) { settings.dailyRolloverAtFajr = true }
                                    settings.dailyRolloverSwitchChanged()
                                },
                                HelpDoorAction(id: "midnight", title: String(localized: "At Midnight"), systemImage: "moon",
                                               isChosen: !atFajr) {
                                    withAnimation(.easeInOut) { settings.dailyRolloverAtFajr = false }
                                    settings.dailyRolloverSwitchChanged()
                                },
                              ]))
        #endif
        return doors
    }
}

// MARK: - The features under the questions

/// The Unique Features and Beginner Features sections of a tab's Need a Hand? sheet (Abu, 2026-12-01:
/// "Have more things on it too as well as unique features and beginner features and whatnot have that
/// be a section"). Each is a hand-picked run of the tab's own tips, by id: every line is one the tips
/// already checked against the code (TipsAndTricks.swift) and already carry in every language, so no
/// feature is described twice in two wordings. A tip a question above already answers is left out
/// (`HelpDoor.tipID`), and so is one this app or this device does not have.
///
/// Unique is what few other apps do; Beginner is what helps someone new to praying, to reading Arabic,
/// or to the tab itself. A tip marked `beginner` or carrying a Settings tab card belongs in one of the
/// two, or behind a question (`TabTutorialsTests` checks it).
@MainActor
enum HelpDoorFeatures {
    enum Kind: String, CaseIterable, Identifiable {
        case unique, beginner
        var id: String { rawValue }

        /// The section header: the settings pages' two lists by the same names (`FeatureList`).
        var title: String {
            switch self {
            case .unique: return FeatureList.unique.title
            case .beginner: return FeatureList.beginner.title
            }
        }
    }

    /// The tip ids, in the order the section lists them.
    static func ids(_ kind: Kind, for area: HelpDoorArea) -> [String] {
        switch (kind, area) {
        #if HAS_ADHAN
        case (.unique, .adhan):
            return ["adhan.menses", "adhan.skycolors", "adhan.names", "adhan.scrub", "adhan.moon3d",
                    "adhan.hijri", "adhan.maghribdate"]
        case (.beginner, .adhan):
            return ["adhan.rowdetail", "adhan.rakaah", "adhan.compass", "notif.meanings", "adhan.autocalc",
                    "adhan.trackerhold"]
        #endif
        #if HAS_QURAN
        case (.unique, .quran):
            return ["quran.testmode", "quran.tajweedcolors", "quran.compare", "quran.themes", "quran.similar",
                    "quran.semantic", "quran.planner"]
        case (.beginner, .quran):
            return ["quran.wordtap", "quran.legend", "quran.holdayah", "quran.surahinfo", "quran.speed",
                    "quran.refs"]
        #endif
        #if HAS_HADITH
        case (.unique, .hadith):
            return ["hadith.grades", "hadith.crosslanguage", "hadith.semantic", "hadith.ai", "hadith.doors"]
        case (.beginner, .hadith):
            return ["hadith.reference", "hadith.pills", "hadith.rowmenu", "hadith.titlemenu", "hadith.daily"]
        #endif
        case (.unique, .islam):
            return ["islam.askai", "islam.session", "islam.inheritance", "islam.zakah", "islam.letterprofile"]
        case (.beginner, .islam):
            return ["islam.letters", "islam.course", "islam.letterquiz", "islam.readingtest", "islam.tasbih",
                    "islam.names"]
        }
    }

    /// Every tip by id, made once.
    private static let byID: [String: AppTip] = Dictionary(TipCatalog.all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    /// The section's tips: the ones this app has and this device can do, without those a question in
    /// `doors` already answers.
    static func tips(_ kind: Kind, for area: HelpDoorArea, answeredBy doors: [HelpDoor]) -> [AppTip] {
        let answered = Set(doors.compactMap(\.tipID))
        return ids(kind, for: area).compactMap { byID[$0] }.filter { !answered.contains($0.id) && $0.isAvailable() }
    }

    /// The tip lists the sheet's last section opens: the tab's own, and for the Adhan tab the
    /// notifications' too, since the adhan is heard through them.
    static func tipAreas(for area: HelpDoorArea) -> [TipArea] {
        switch area {
        #if HAS_ADHAN
        case .adhan: return [.adhan, .notifications]
        #endif
        #if HAS_QURAN
        case .quran: return [.quran]
        #endif
        #if HAS_HADITH
        case .hadith: return [.hadith]
        #endif
        case .islam: return [.islam]
        }
    }
}

#if HAS_HADITH
/// The hadith books' two languages as ONE choice: the answer to "Reading in One Language?". On the
/// settings pages they are two switches on two pages that refuse to both be off; here they are the
/// three states those switches can actually be in.
enum HadithReadingLanguage: String, CaseIterable, Identifiable {
    case both, arabic, english

    var id: String { rawValue }

    static func current(_ settings: Settings) -> HadithReadingLanguage {
        switch (settings.showHadithArabic, settings.showHadithEnglish) {
        case (true, false): return .arabic
        case (false, true): return .english
        default: return .both
        }
    }

    var shortTitle: String {
        switch self {
        case .both: return String(localized: "Both")
        case .arabic: return String(localized: "Arabic")
        case .english: return String(localized: "English")
        }
    }

    var menuTitle: String {
        switch self {
        case .both: return String(localized: "Arabic and English")
        case .arabic: return String(localized: "Arabic Only")
        case .english: return String(localized: "English Only")
        }
    }

    var systemImage: String {
        switch self {
        case .both: return "textformat"
        case .arabic: return NewerSymbol.named("textformat.ar")
        case .english: return "textformat.abc"
        }
    }

    /// Never both off: each case turns on what it reads. Not animated here: the segmented picker
    /// must receive its new value outside an animation (it slid, snapped back and slid again under
    /// one), so only the hold menu wraps this in `withAnimation`.
    func apply(to settings: Settings) {
        let arabic = self != .english
        let english = self != .arabic
        if settings.showHadithArabic != arabic { settings.showHadithArabic = arabic }
        if settings.showHadithEnglish != english { settings.showHadithEnglish = english }
    }
}
#endif

// MARK: - The sheet the capsule opens

/// Raises a tab's Need a Hand? sheet from the tab bar root, the way `TabTutorialPresenter` raises a
/// tutorial. The capsule that asks for it sits in a row that comes and goes with the tab's state (the
/// Quran tab draws one under its summary and another in Simple Mode), and "Too Much on Screen?" turns
/// Simple Mode on from inside the sheet, which takes the capsule away mid-tap. A presenter on the root
/// outlives both.
@MainActor
final class HelpDoorsPresenter: ObservableObject {
    static let shared = HelpDoorsPresenter()

    @Published var showing: HelpDoorArea?

    /// How many windows carry the presenter (`helpDoorsPresenter()`). With none (a companion app's root
    /// before its port) a request would set `showing` with nothing to present it, and every later one
    /// would be dropped.
    fileprivate var mountedPresenters = 0

    private init() {}

    /// A request while this sheet or a tutorial is up is dropped: a second sheet raised over the first
    /// is refused, and SwiftUI then holds it for the rest of the session. The first open from a tab
    /// puts that tab's capsule away (`Settings.noteNeedAHandOpened`), under the sheet as it rises.
    func open(_ area: HelpDoorArea) {
        guard showing == nil, TabTutorialPresenter.shared.showing == nil, mountedPresenters > 0 else { return }
        showing = area
        Settings.shared.noteNeedAHandOpened(area)
    }
}

private struct HelpDoorsPresenterModifier: ViewModifier {
    @ObservedObject private var presenter = HelpDoorsPresenter.shared

    func body(content: Content) -> some View {
        content
            .sheet(item: $presenter.showing) { area in
                HelpDoorsSheet(area: area)
            }
            // In memory only. The last window to close takes an open request with it, as the
            // tutorial's presenter does.
            .onAppear { presenter.mountedPresenters += 1 }
            .onDisappear {
                presenter.mountedPresenters -= 1
                if presenter.mountedPresenters <= 0, presenter.showing != nil { presenter.showing = nil }
            }
            #if DEBUG
            // "-needAHand adhan|quran|hadith|islam" opens that tab's sheet after the reveal.
            .task {
                let args = ProcessInfo.processInfo.arguments
                guard let i = args.firstIndex(of: "-needAHand"), args.indices.contains(i + 1),
                      let area = HelpDoorArea(rawValue: args[i + 1]) else { return }
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 900_000_000)
                presenter.open(area)
            }
            #endif
    }
}

extension View {
    /// The tab bar root's one presenter for every tab's Need a Hand? sheet (Al-IslamApp.swift).
    func helpDoorsPresenter() -> some View {
        modifier(HelpDoorsPresenterModifier())
    }
}

/// One tab's Need a Hand? sheet, opened by its capsule. Four sections since 2026-12-01 (Abu: "Have
/// more things on it too as well as unique features and beginner features and whatnot have that be a
/// section"):
/// - QUESTIONS: the cards. A card pushes its answer inside this sheet (a screen, a settings page on its
///   own, or the one control that answers it), so a question never raises a second sheet over the first.
/// - UNIQUE FEATURES and BEGINNER FEATURES: the tab's own tips (`HelpDoorFeatures`), one line each; a
///   tap unfolds how it works, and one that is a setting opens it.
/// - MORE: the tab's tutorial (which stays here once its capsule has left the row), the tab's Tips &
///   Tricks, and every tab's.
/// It opens large: at the medium height only the questions showed, and nothing said there was more.
struct HelpDoorsSheet: View {
    /// Observed whole: the cards' pills read settings from several slices, and an answer pushed over
    /// the list changes one of them while the list waits underneath. One short list, so a publish is cheap.
    @ObservedObject private var settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    #if HAS_QURAN
    /// The Quran run's Sunnah Reminders count belongs to the store, not to Settings.
    @ObservedObject private var sunnah = SunnahReminderStore.shared
    #endif

    let area: HelpDoorArea

    /// What a tap pushed inside the sheet.
    private enum Pushed {
        /// A question's answer, as the door was when tapped. Held here, not by its card: a door's own
        /// choice can take it off the catalog ("Need Help Getting Started?" leaves once About You turns
        /// the Start Here guide on), and its answer stays pushed until the reader comes back.
        case door(HelpDoor)
        /// The setting a feature's Open the Setting names.
        case setting(AppTip, SettingsSearchEntry.Destination)
    }

    @State private var pushed: Pushed?
    /// The features unfolded to how they work, by tip id.
    @State private var unfolded: Set<String> = []

    var body: some View {
        let doors = HelpDoorCatalog.doors(for: area, settings: settings)
        // Only the sections with something in them: a row that may be nothing is one the List has to
        // build to count (see `OneRow`).
        let features = HelpDoorFeatures.Kind.allCases.compactMap { kind -> (kind: HelpDoorFeatures.Kind, tips: [AppTip])? in
            let tips = HelpDoorFeatures.tips(kind, for: area, answeredBy: doors)
            return tips.isEmpty ? nil : (kind, tips)
        }
        SheetNavigationContainer {
            List {
                Group {
                    Section {
                        // One row, 8 pt between cards like the grid tiles, and 1 pt of vertical padding so
                        // the row's own inset lands the cards 17 pt from the section's edges on every side
                        // (the Islam grid's measured rule).
                        VStack(spacing: 8) {
                            ForEach(doors) { door in
                                HelpDoorCard(door: door, area: area) {
                                    pushed = .door(door)
                                }
                            }
                        }
                        .padding(.vertical, 1)
                        .listRowSeparator(.hidden)
                    } header: {
                        Text("QUESTIONS")
                    } footer: {
                        Text("Hold a question for a quick switch. \(area.settingsPageName) can take this button off the \(area.tabName) tab.")
                    }

                    ForEach(features, id: \.kind) { section in
                        Section(header: Text(section.kind.title.localizedUppercase)) {
                            ForEach(section.tips) { tip in
                                HelpFeatureRow(tip: tip, unfolded: unfolded.contains(tip.id)) {
                                    settings.hapticFeedback()
                                    withAnimation(AppPerformance.shouldReduceAnimations ? nil : .easeInOut(duration: 0.2)) {
                                        if unfolded.contains(tip.id) { unfolded.remove(tip.id) } else { unfolded.insert(tip.id) }
                                    }
                                } open: { destination in
                                    settings.hapticFeedback()
                                    pushed = .setting(tip, destination)
                                }
                            }
                        }
                    }

                    Section(header: Text("TUTORIAL AND TIPS")) {
                        TutorialDoorRow(tab: TutorialTab(helpDoorArea: area))

                        ForEach(HelpDoorFeatures.tipAreas(for: area)) { tipArea in
                            NavigationLink(destination: LazyDestination { TipsView(area: tipArea) }) {
                                SettingsRowLabel(title: tipArea.listTitle, systemImage: "lightbulb.fill",
                                                 subtitle: String(localized: "\(TipCatalog.tips(in: tipArea).count) things that are easy to miss"),
                                                 tint: tipArea.tint, secondaryTint: tipArea.secondaryTint)
                            }
                            .tint(settings.accentColor.color)
                        }

                        NavigationLink(destination: LazyDestination { TipsHubView() }) {
                            SettingsRowLabel(title: String(localized: "All Tips & Tricks"), systemImage: "lightbulb.fill",
                                             subtitle: String(localized: "\(TipCatalog.all.filter { $0.isAvailable() }.count) things that are easy to miss"),
                                             tint: SettingsTint.appearance)
                        }
                        .tint(settings.accentColor.color)
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .compactListSectionSpacing()
            .navigationTitle(Text("Need a Hand?"))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .navigationDestination(isPresented: Binding(get: { pushed != nil }, set: { if !$0 { pushed = nil } })) {
                switch pushed {
                case .door(let openDoor):
                    // The door's current form, so its choices show their live state; the tapped one if
                    // its own choice just took it off the catalog.
                    HelpDoorLanding(door: doors.first(where: { $0.id == openDoor.id }) ?? openDoor)
                case .setting(let tip, let destination):
                    SettingsSearchDestinationView.view(for: destination)
                        .revealsAdvancedSettings(tip.advanced)
                case nil:
                    EmptyView()
                }
            }
        }
        .smallMediumSheetPresentation(startLarge: true)
    }
}

/// One feature in the sheet's Unique Features or Beginner Features: the tip's chip, its title and where
/// it is, folded; a tap unfolds what it does and, for a setting, Open the Setting. Two buttons in one
/// row, each plain, so the List does not turn the whole row into one tap.
private struct HelpFeatureRow: View {
    let tip: AppTip
    let unfolded: Bool
    let toggle: () -> Void
    let open: (SettingsSearchEntry.Destination) -> Void

    @Environment(\.appearance) private var appearance

    private static let chipSize: CGFloat = 29

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: toggle) {
                HStack(spacing: 12) {
                    AccentIconChip(systemImage: tip.systemImage, tint: tip.area.tint, secondaryTint: tip.area.secondaryTint,
                                   size: Self.chipSize)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(tip.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(tip.place)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(unfolded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(unfolded ? .isSelected : [])

            if unfolded {
                VStack(alignment: .leading, spacing: 8) {
                    Text(tip.detail.localizedDigits)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let destination = tip.destination {
                        Button {
                            open(destination)
                        } label: {
                            HStack(spacing: 4) {
                                Text("Open the Setting")
                                Image(systemName: "chevron.forward")
                                    .font(.caption.weight(.semibold))
                            }
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(appearance.accent)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .padding(.leading, Self.chipSize + 12)
                .transition(.opacity)
            }
        }
        .padding(.vertical, 2)
    }
}

/// One door as a clear-glass card: the chip, the question, the caption under it, and the setting's
/// state in a pill. Tap pushes the door's answer; press and hold opens its menu (`GridTileMenu`).
private struct HelpDoorCard: View {
    let door: HelpDoor
    let area: HelpDoorArea
    /// Pushes the door's answer, which the sheet holds (`HelpDoorsSheet.openDoor`).
    let open: () -> Void

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// At the accessibility sizes the question wraps to several lines and a pill beside it would be a
    /// sliver, so the pill goes under the caption.
    private var stacks: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        GridTileMenu {
            Settings.shared.hapticFeedback()
            open()
        } menu: {
            menuItems
        } label: {
            card
        }
    }

    private var card: some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: door.systemImage, tint: door.tint, secondaryTint: door.secondaryTint, size: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(door.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(door.caption)
                    .font(.caption)
                    .foregroundColor(.secondaryOnGlass)
                    .lineLimit(stacks ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)

                if stacks, let value = door.value {
                    statePill(value)
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !stacks, let value = door.value {
                statePill(value)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        // Clear glass, the tiles' own surface; nothing is tinted, so the pill alone says what is on.
        .contentSurface(clear: true, rectangle: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(door.title)
        .accessibilityValue(door.value ?? "")
        .accessibilityHint(door.caption)
    }

    /// The state, accent while the setting is on and quiet while it is not. A capsule fill rather than
    /// a second layer of glass: glass on glass reads as a smudge.
    private func statePill(_ value: String) -> some View {
        Text(value)
            .font(.caption.weight(.semibold))
            .foregroundStyle(door.isOn ? appearance.accent : Color.secondaryOnGlass)
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(door.isOn ? appearance.accent.opacity(0.16) : Color.primary.opacity(0.08))
            )
            .fixedSize()
    }

    @ViewBuilder
    private var menuItems: some View {
        ForEach(door.actions) { action in
            Button {
                Settings.shared.hapticFeedback()
                action.perform()
            } label: {
                Label(action.title, systemImage: action.isChosen ? "checkmark" : action.systemImage)
            }
        }

        if !door.actions.isEmpty {
            Divider()
        }

        // The capsule leaves the tab's row and the sheet closes; the tab's settings page (and Look and
        // Feel) bring it back.
        Button {
            Settings.shared.hapticFeedback()
            HelpDoorsPresenter.shared.showing = nil
            withAnimation(.easeInOut) { Settings.shared.setShowsHelpDoors(area, false) }
        } label: {
            Label("Hide on This Tab", systemImage: "eye.slash")
        }
    }
}

/// A door's answer, pushed inside the Need a Hand? sheet.
private struct HelpDoorLanding: View {
    let door: HelpDoor

    var body: some View {
        switch door.landing {
        case .screen(let screen):
            screen()
        case .page(let destination):
            SettingsSearchDestinationView.view(for: destination)
        case .answer(let answer, let pages):
            HelpDoorAnswerPage(door: door, answer: answer, pages: pages)
        }
    }
}

/// The question answered on one screen: the control that answers it, then the pages that hold the
/// rest of that setting's options.
private struct HelpDoorAnswerPage: View {
    let door: HelpDoor
    let answer: () -> AnyView
    let pages: [SettingsSearchEntry.Destination]

    var body: some View {
        List {
            Group {
                Section {
                    answer()
                }

                Section(header: Text("MORE OPTIONS")) {
                    ForEach(pages.indices, id: \.self) { index in
                        NavigationLink(destination: LazyDestination {
                            SettingsSearchDestinationView.view(for: pages[index])
                        }) {
                            HelpDoorPageLabel(destination: pages[index], tint: door.tint,
                                              secondaryTint: door.secondaryTint)
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(door.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A settings page as the row the settings roots draw for it: its icon, its title, its caption.
private struct HelpDoorPageLabel: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let destination: SettingsSearchEntry.Destination
    let tint: Color
    var secondaryTint: Color? = nil

    var body: some View {
        let page = Self.describe(destination)
        SettingsRowLabel(title: page.title, systemImage: page.systemImage, subtitle: page.caption,
                         tint: tint, secondaryTint: secondaryTint)
            .tint(settings.accentColor.color)
    }

    private static func describe(_ destination: SettingsSearchEntry.Destination) -> (title: String, systemImage: String, caption: String?) {
        switch destination {
        #if HAS_QURAN
        case .quranPage(let page): return (page.title, page.systemImage, page.caption)
        #endif
        #if HAS_HADITH
        case .hadithPage(let page): return (page.title, page.systemImage, page.caption)
        #endif
        case .islamPage(let page): return (page.title, page.systemImage, page.caption)
        #if HAS_ADHAN
        case .prayerPage(let page): return (page.title, page.systemImage, page.caption)
        case .notificationsPage(let page): return (page.title, page.systemImage, page.caption)
        #endif
        default: return (String(localized: "More Settings"), destination.icon, nil)
        }
    }
}

// MARK: - The answers

#if HAS_QURAN
/// "Need Help Reading?": Arabic Beginner Mode, the switch Arabic Text keeps below its fonts and sizes.
private struct BeginnerModeAnswer: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    var body: some View {
        SettingsToggle(String(localized: "Enable Arabic Beginner Mode"),
                       caption: settings.showArabicText
                           ? String(localized: "Puts a space between each Arabic letter to make it easier for beginners to read the Quran.")
                           : String(localized: "The Arabic is hidden, so there is nothing to space out. Arabic Text, below, shows it again."),
                       isOn: $quranDisplay.beginnerMode)
            .disabled(!settings.showArabicText)
    }
}
#endif

#if HAS_HADITH
/// "Reading in One Language?": the hadith's Arabic and English as one three-way choice.
private struct HadithLanguageAnswer: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Plain, never animated: an animated selection binding makes the segmented indicator slide, snap
    /// back and slide again. The change itself animates inside `apply`.
    private var selection: Binding<HadithReadingLanguage> {
        Binding(
            get: { HadithReadingLanguage.current(settings) },
            set: { choice in
                guard choice != HadithReadingLanguage.current(settings) else { return }
                settings.hapticFeedback()
                choice.apply(to: settings)
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Read Each Hadith In")
                .font(.subheadline)

            Picker("Read Each Hadith In", selection: selection) {
                ForEach(HadithReadingLanguage.allCases) { choice in
                    Text(choice.shortTitle).tag(choice)
                }
            }
            .pickerStyle(.segmented)

            Text("Arabic hides the translation and its narrator line; English hides the Arabic. Both stays the way the books are printed here.")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 2)
        }
    }
}

/// "Text Too Small?" on the Hadith tab: the hadith as it reads, then the two sliders the settings keep
/// on two pages (Arabic Text and English Text), the same controls with the same ranges. A language
/// the reader has hidden has no slider here, as its page has none.
private struct HadithTextSizeAnswer: View {
    private let settings = Settings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    /// The sizes while a thumb is down, so the preview follows it.
    @State private var liveArabicSize: Double?
    @State private var liveEnglishSize: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HadithReadingPreview(arabicSize: liveArabicSize, englishSize: liveEnglishSize)
                .onChange(of: hadithSettings.hadithArabicFontSize) { _ in liveArabicSize = nil }
                .onChange(of: hadithSettings.hadithEnglishFontSize) { _ in liveEnglishSize = nil }

            if settings.showHadithArabic {
                FontSizeSlider(String(localized: "Arabic Font Size"), value: $hadithSettings.hadithArabicFontSize, in: 15...40,
                               sample: nil,
                               fontName: settings.hadithArabicWantsCustomFace ? settings.nonQuranArabicFontName : nil,
                               glyph: "ب",
                               onLiveChange: { liveArabicSize = $0 })
            }

            if settings.showHadithEnglish {
                FontSizeSlider(String(localized: "English Font Size"), value: $hadithSettings.hadithEnglishFontSize, in: 10...32,
                               sample: nil,
                               onLiveChange: { liveEnglishSize = $0 })
            }
        }
    }
}
#endif

#if HAS_ADHAN
/// "When Does Your Day Begin?": the daily cards' turnover, one switch on the Libraries page.
/// Answered here, so the question opens on its own answer rather than on that page.
private struct DayBeginsAnswer: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    var body: some View {
        SettingsToggle(String(localized: "Turn Over at Fajr"), caption: String(localized: "Every daily card in the app, on every tab, changes at Fajr instead of at midnight."), isOn: $systemSettings.dailyRolloverAtFajr)
            .onChange(of: settings.dailyRolloverAtFajr) { _ in settings.dailyRolloverSwitchChanged() }
    }
}
#endif

// MARK: - On each tab's settings page

/// A tab's questions, named on that tab's own settings page, with the switch that shows or hides them
/// there (Abu, 2026-09-28: "mention parts of it in each respective settings"). Look and Feel keeps one
/// switch for all four.
struct HelpDoorsSettingsSection: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The Quran and Hadith tabs' Quick Search Help, which its own trash can put away: this page is
    /// where it comes back (`QuranView.quranSearchHelpRemoved`, `HadithView.hadithSearchHelpRemoved`).
    @AppStorage("quranSearchHelpRemoved") private var quranSearchHelpRemoved = false
    @AppStorage("hadithSearchHelpRemoved") private var hadithSearchHelpRemoved = false

    let area: HelpDoorArea

    /// The search help's switch on the two tabs that have one, nil elsewhere.
    private var searchHelpShown: Binding<Bool>? {
        switch area {
        #if HAS_QURAN
        case .quran:
            return Binding(get: { !quranSearchHelpRemoved },
                           set: { shown in settings.hapticFeedback(); quranSearchHelpRemoved = !shown })
        #endif
        #if HAS_HADITH
        case .hadith:
            return Binding(get: { !hadithSearchHelpRemoved },
                           set: { shown in settings.hapticFeedback(); hadithSearchHelpRemoved = !shown })
        #endif
        default:
            // The Adhan and Islam tabs have no search help.
            return nil
        }
    }

    private var shown: Binding<Bool> {
        Binding(
            get: { settings.showsHelpDoors(area) },
            set: { newValue in
                settings.hapticFeedback()
                settings.setShowsHelpDoors(area, newValue)
            }
        )
    }

    var body: some View {
        // Only the titles are read here, so the Sunnah store is not observed.
        let doors = HelpDoorCatalog.doors(for: area, settings: settings)
        Section(header: Text("NEED A HAND?")) {
            VStack(alignment: .leading, spacing: 10) {
                SettingsToggle(String(localized: "Show on the \(area.tabName) Tab"), caption: String(localized: "Questions, and the settings that answer them"), isOn: shown)

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(doors) { door in
                        HStack(spacing: 10) {
                            AccentIconChip(systemImage: door.systemImage, tint: door.tint,
                                           secondaryTint: door.secondaryTint, size: 22)

                            VStack(alignment: .leading, spacing: 0) {
                                Text(door.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.primary)

                                Text(door.answerName)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .opacity(settings.showsHelpDoors(area) ? 1 : 0.5)
                .padding(.bottom, 2)
            }

            if let searchHelpShown {
                SettingsToggle(String(localized: "Quick Search Help"), caption: String(localized: "Tips over the search before you type"), isOn: searchHelpShown)
            }
        }
        // Simple Mode keeps Need a Hand? off every tab and draws Quick Search Help without its stored
        // flags, so neither switch here would change anything on screen: the whole section steps aside.
        .hiddenInSimple(.pageHelpDoors)
    }
}
#endif
