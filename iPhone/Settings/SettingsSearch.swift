import SwiftUI

// Settings search, page by page (2026-09-16). The Settings tab's root search indexes every setting;
// this file gives each settings page (Prayer, Notifications, Quran, Hadith, Appearance) a search bar
// of its own over that page's slice of the same index, with results that push the exact sub-screen
// (Arabic Text, Traveling Mode, ...) instead of landing on the page's root. The sub-screens are named
// by the page enums below, which the root search's deep links use too.

// MARK: - The pages a result can land on

#if HAS_QURAN
/// The Quran settings' sub-screens, each a row on the Quran Settings root.
enum SettingsQuranPage: String, CaseIterable, Hashable {
    case recitation, readingView, arabicText, englishText, otherLanguages, testMode, highlightThemes, sunnahReminders, favorites
    /// The More Options pages behind Reading View and Arabic Text (Settings Redesign Design.md,
    /// section 3), named so a search result or a tip opens them on their own.
    case readingViewMore, arabicTextMore
    /// The translations to fetch behind English Text (2026-12-16).
    case englishTranslations

    var title: String {
        switch self {
        case .readingViewMore, .arabicTextMore: return String(localized: "More Options")
        case .recitation: return String(localized: "Recitation")
        case .readingView: return String(localized: "Reading View")
        case .arabicText: return String(localized: "Arabic Text")
        case .englishText: return String(localized: "English Text")
        case .englishTranslations: return String(localized: "More English Translations")
        // Their own language is not an "other" one to a reader who has it.
        case .otherLanguages: return QuranTranslation.own == nil ? String(localized: "Other Languages") : String(localized: "Translation")
        case .testMode: return String(localized: "Test Mode")
        case .highlightThemes: return String(localized: "Highlight Themes")
        case .sunnahReminders: return String(localized: "Sunnah Reminders")
        case .favorites: return String(localized: "Favorites and Bookmarks")
        }
    }

    var systemImage: String {
        switch self {
        case .readingViewMore, .arabicTextMore: return "ellipsis"
        case .recitation: return "headphones"
        case .readingView: return "book"
        case .arabicText: return NewerSymbol.named("textformat.ar")
        case .englishText: return "textformat"
        case .englishTranslations: return "character.book.closed.fill"
        case .otherLanguages: return "globe"
        case .testMode: return "eye.slash"
        case .highlightThemes: return "paintbrush.pointed.fill"
        case .sunnahReminders: return "bell.badge"
        case .favorites: return "star"
        }
    }

    /// One line of what lives behind the row.
    var caption: String {
        switch self {
        #if HAS_ADHAN
        case .readingViewMore: return String(localized: "Daily cards, ayah actions")
        #else
        // The Fajr turnover is a prayer-times switch, on the page only where prayer times ship.
        case .readingViewMore: return String(localized: "Ayah actions")
        #endif
        case .arabicTextMore: return String(localized: "Font details, pages, marks, riwayat")
        case .recitation: return String(localized: "Reciter, recitation type, what plays next")
        // What the page holds: the List or Pages choice is LAYOUT on the Quran Settings root.
        case .readingView: return String(localized: "The Quran tab, dividers, ayah actions")
        case .arabicText: return String(localized: "Fonts, tajweed, riwayat, word by word")
        case .englishText: return String(localized: "Translations and transliteration")
        case .englishTranslations: return QuranTranslation.englishSummary(chosen: nil)
        case .otherLanguages: return String(localized: "The meaning in 63 languages")
        case .testMode: return String(localized: "Hide the text and recite from memory")
        case .highlightThemes: return String(localized: "Color-coded passages and lit themes")
        case .sunnahReminders: return String(localized: "Al-Kahf on Friday, al-Mulk before sleep")
        case .favorites: return String(localized: "Edit surahs, ayahs, letters, khatm")
        }
    }
}
#endif

#if HAS_ADHAN
/// The prayer settings' sub-screens.
enum SettingsAdhanPage: String, CaseIterable, Hashable {
    case prayerCalculation, travelingMode, flightMode, optionalPrayers, manualOffsets, customPrayerNames, timeFormat, sky, skyColors, layout

    var title: String {
        switch self {
        case .prayerCalculation: return String(localized: "Prayer Calculation")
        case .travelingMode: return String(localized: "Traveling Mode")
        case .flightMode: return String(localized: "Flight Mode")
        case .optionalPrayers: return String(localized: "Optional Prayers")
        case .manualOffsets: return String(localized: "Manual Offsets")
        case .customPrayerNames: return String(localized: "Custom Prayer Names")
        case .timeFormat: return String(localized: "Time Format")
        case .sky: return String(localized: "Sky")
        case .skyColors: return String(localized: "Sky Colors")
        case .layout: return String(localized: "Layout")
        }
    }

    var systemImage: String {
        switch self {
        case .prayerCalculation: return "function"
        case .travelingMode: return "suitcase.fill"
        case .flightMode: return "airplane.departure"
        case .optionalPrayers: return "moon.stars"
        case .manualOffsets: return "slider.horizontal.3"
        case .customPrayerNames: return "character.cursor.ibeam"
        case .timeFormat: return "clock"
        case .sky: return NewerSymbol.named("sun.horizon.fill")
        case .skyColors: return "paintpalette"
        case .layout: return "square.grid.2x2.fill"
        }
    }

    var caption: String {
        switch self {
        case .prayerCalculation: return String(localized: "Method, angles, madhab, high latitude")
        case .travelingMode: return String(localized: "Shorten and combine while away")
        case .flightMode: return String(localized: "Prayer times that follow the plane")
        case .optionalPrayers: return String(localized: "Duha, Islamic midnight, last third")
        case .manualOffsets: return String(localized: "Nudge each prayer and the Hijri date")
        case .customPrayerNames: return String(localized: "Call the prayers what you call them")
        case .timeFormat: return String(localized: "12 or 24 hours, with or without AM and PM")
        case .sky: return String(localized: "Sun arc, moon and stars, skyline, colors")
        case .skyColors: return String(localized: "Two colors per prayer for the sky")
        case .layout: return String(localized: "Prayer Times Layout")
        }
    }
}

/// The notification settings' sub-screens.
enum SettingsNotificationsPage: String, CaseIterable, Hashable {
    /// `naggingMode` is Prayer Notifications too, named for the row a tip or a search result is about; the rest
    /// of what nagging has is `naggingOptions`.
    case prayerReminders, naggingMode, naggingOptions
    /// Prayer Notifications' More Options: the wording switches (Settings Redesign Design.md).
    case prayerRemindersMore
    /// The fasts someone asks to be reminded of (FastingPages.swift).
    case fastingReminders
    /// The mosque's iqamah times, their reminder and the counter after the adhan (IqamahPages.swift).
    case iqamah
    #if HAS_QURAN
    case sunnahReminders
    #endif

    var title: String {
        switch self {
        case .prayerReminders: return String(localized: "Prayer Notifications")
        case .prayerRemindersMore: return String(localized: "More Options")
        case .naggingMode: return String(localized: "Nagging Mode")
        case .naggingOptions: return String(localized: "Nagging Options")
        case .fastingReminders: return String(localized: "Fasting Reminders")
        case .iqamah: return String(localized: "Iqamah")
        #if HAS_QURAN
        case .sunnahReminders: return String(localized: "Sunnah Reminders")
        #endif
        }
    }

    var systemImage: String {
        switch self {
        case .prayerReminders: return "bell.and.waves.left.and.right.fill"
        case .prayerRemindersMore: return "ellipsis"
        case .naggingMode: return "exclamationmark.bubble.fill"
        case .naggingOptions: return "slider.horizontal.3"
        case .fastingReminders: return "moon.stars.fill"
        case .iqamah: return "person.3.fill"
        #if HAS_QURAN
        case .sunnahReminders: return "bell.badge"
        #endif
        }
    }

    var caption: String {
        switch self {
        case .prayerReminders: return String(localized: "Each prayer's alert, lead time and adhan")
        case .prayerRemindersMore: return String(localized: "English meanings, end times")
        case .naggingMode: return String(localized: "Asks \u{201C}Did you pray?\u{201D} until you answer")
        case .naggingOptions: return String(localized: "How often, the tone, a pause")
        case .fastingReminders: return String(localized: "White days, Mondays, days to make up")
        case .iqamah: return String(localized: "Your mosque's times, a reminder, a counter")
        #if HAS_QURAN
        case .sunnahReminders: return String(localized: "Al-Kahf on Friday, al-Mulk before sleep")
        #endif
        }
    }
}
#endif

#if HAS_HADITH
/// The hadith settings' sub-screens.
enum SettingsHadithPage: String, CaseIterable, Hashable {
    case readingView, arabicText, englishText
    /// The saved books, chapters and hadiths, to edit in bulk: Quran Settings' Favorites and
    /// Bookmarks for the Hadith side (2026-12-13).
    case favorites

    var title: String {
        switch self {
        case .readingView: return String(localized: "Reading View")
        case .arabicText: return String(localized: "Arabic Text")
        case .englishText: return String(localized: "English Text")
        case .favorites: return String(localized: "Favorites and Bookmarks")
        }
    }

    var systemImage: String {
        switch self {
        case .readingView: return "book"
        case .arabicText: return NewerSymbol.named("textformat.ar")
        case .englishText: return "textformat"
        case .favorites: return "star"
        }
    }

    var caption: String {
        switch self {
        case .readingView: return String(localized: "The Hadith tab, the name of Allah in red, chain counts")
        case .arabicText: return String(localized: "Show Arabic, face, size, beginner mode")
        case .englishText: return String(localized: "Show English, its size")
        case .favorites: return String(localized: "Edit books, chapters, hadiths")
        }
    }
}
#endif

/// A sub-screen of Islam Settings - the fourth area, for everything that is not the Quran, the prayer
/// times or the hadith books.
enum SettingsIslamPage: String, CaseIterable, Hashable {
    case arabicText, alphabet, libraries
    #if HAS_QURAN
    case sunnahReminders
    #endif

    var title: String {
        switch self {
        case .arabicText: return String(localized: "Arabic Text")
        case .alphabet: return String(localized: "Arabic Alphabet")
        case .libraries: return String(localized: "Libraries")
        #if HAS_QURAN
        case .sunnahReminders: return String(localized: "Sunnah Reminders")
        #endif
        }
    }

    var systemImage: String {
        switch self {
        case .arabicText: return NewerSymbol.named("textformat.ar")
        // An Arabic letter in both languages: "abc" drew Latin letters for the Arabic alphabet.
        case .alphabet: return "character.ar"
        case .libraries: return "square.grid.2x2"
        #if HAS_QURAN
        case .sunnahReminders: return "bell.badge"
        #endif
        }
    }

    var caption: String {
        switch self {
        case .arabicText: return String(localized: "Face and size for duas, dhikr, names; Highlight Allah")
        case .alphabet: return String(localized: "Arabic size, English readings, sukoon")
        #if HAS_ADHAN && HAS_QURAN
        case .libraries: return String(localized: "Article length, grid or rows, Word of the Day, Fajr")
        #elseif HAS_ADHAN
        // Word of the Day is a Quran feature (its switch on the page is HAS_QURAN), so without the
        // Quran the page holds the layout and the Fajr turnover.
        case .libraries: return String(localized: "Article length, grid or rows, the Fajr turnover")
        #else
        // The Fajr turnover is a prayer-times switch, on this page only where prayer times ship.
        case .libraries: return String(localized: "Article length, grid or rows, Word of the Day")
        #endif
        #if HAS_QURAN
        // The same words the Quran and Notifications rows carry: it is the same screen, reached
        // from a third door.
        case .sunnahReminders: return String(localized: "Al-Kahf on Friday, al-Mulk before sleep")
        #endif
        }
    }
}

/// A sub-screen of Appearance. The section sits inline on the Settings tab, and it had grown to a
/// dozen controls there (Abu, 2026-09-21: "parts of the appearance settings should be placed in a
/// navigationlink like other settings"): the theme and the accent swatches stay on the tab, and
/// everything set once and left alone is one push away, the way the other areas are laid out.
enum SettingsAppearancePage: String, CaseIterable, Hashable {
    case customColors, lookAndFeel
    /// Look and Feel's rarer switches, one push down (Settings redesign phase 2): not a row on
    /// Appearance, only Look and Feel's More Options door, the search and the deep links.
    case lookAndFeelMore

    /// The rows Appearance itself lists, in order.
    static let rootPages: [SettingsAppearancePage] = [.customColors, .lookAndFeel]

    /// "Open the App On" is Al-Islam's alone. The companion apps share these files but not their
    /// roots (each has its own tabs, and nothing there reads the choice), so they leave the picker
    /// out: a control the app never reads is exactly what that setting was added to put right.
    static let offersLaunchTab = AppIdentifiers.appName == "Al-Islam"

    var title: String {
        switch self {
        case .customColors: return String(localized: "Custom Colors")
        case .lookAndFeel: return String(localized: "Look and Feel")
        case .lookAndFeelMore: return String(localized: "More Options")
        }
    }

    var systemImage: String {
        switch self {
        case .customColors: return "eyedropper.halffull"
        case .lookAndFeel: return "slider.horizontal.3"
        case .lookAndFeelMore: return "ellipsis"
        }
    }

    var caption: String {
        switch self {
        case .customColors: return String(localized: "Background, accent, the glow")
        case .lookAndFeel: return Self.offersLaunchTab ? String(localized: "Opening tab, Liquid Glass, haptics") : String(localized: "Liquid Glass, haptics, screen")
        case .lookAndFeelMore: return String(localized: "List style, side numbers, the welcome")
        }
    }
}

// MARK: - Row tints

/// The Settings hub's colours, one per area, so a glance finds the row before a word is read (the
/// iOS Settings app's grammar). The three content areas are FIXED whatever accent the user picked
/// (Abu, 2026-09-16): prayer yellow, Quran green, hadith blue, and Islam red since its tab is (2026-12-26).
enum SettingsTint {
    /// Purple, the one hue no tab wears (Abu, 2026-12-28: "Make notifications distinct"). It was a coral red, which
    /// sat beside Islam's red and, for a green-blind reader, the Quran's green: 5.7 at worst, and 8.4 now
    /// (`Scripts/audit_accent_colors.py`).
    static let notifications = Color(red: 130 / 255, green: 80 / 255, blue: 223 / 255)
    static let prayer = Color(red: 0.98, green: 0.75, blue: 0.18)
    static let hadith = Color(red: 0.24, green: 0.56, blue: 0.96)
    static let quran = Color.green
    /// The Islam tab's own red (`AccentColor.placeSwatches`). It wore the pair below until 2026-12-26.
    static let islam = Color(red: 215 / 255, green: 38 / 255, blue: 61 / 255)
    /// Both of Al-Islam's colours, yellow at the top-leading corner into green at the bottom-trailing, for what
    /// belongs to the whole app and no tab (About You). Same two as Al-Islam Glow in Appearance.
    static let brand = Color(red: 0.98, green: 0.75, blue: 0.18)
    static let brandSecondary = Color.green
    static var appearance: Color { Settings.shared.accentColor.color }
    static let credits = Color(white: 0.55)
    static let sky = Color(red: 0.98, green: 0.58, blue: 0.24)
}

/// A settings row in the iOS Settings app's visual grammar: the icon on a small tinted chip, the
/// title, an optional caption under it, and an optional value at the trailing edge. The hub, every
/// settings page's root, and the search results all use it, so the whole Settings tab reads as one.
struct SettingsRowLabel: View {
    let title: String
    let systemImage: String
    var subtitle: String? = nil
    /// The chip's colour; nil is the app accent.
    var tint: Color? = nil
    /// A second chip colour, for a row whose area is not one tab - see `AccentIconChip`.
    var secondaryTint: Color? = nil
    /// A short state read-out ("On", "3 passages") at the trailing edge.
    var value: String? = nil
    /// The value's colour on a row that opens a menu, the accent, as `SettingsMenuRow` draws its choice.
    /// nil is the gray of a door's value.
    var valueTint: Color? = nil
    /// A chip of the row's own in place of the accent symbol chip (the theme legend's rainbow).
    var chip: AnyView? = nil
    /// A trailing accessory after the value: a count pill, a title in Arabic. Every door row in the
    /// app draws through this view (2026-10-26), so a row that carries one more thing passes it
    /// here rather than drawing its own chip, title and caption.
    var accessory: AnyView? = nil
    /// Lines the caption may take, two at the least: a settings row's caption used to keep one line
    /// (the row stayed one height) by shrinking and then cutting, which at the larger text sizes
    /// read as chopped (2026-12-10). A content row whose caption is a sentence may ask for more.
    var subtitleLineLimit: Int = 1
    /// Lines the TITLE may take. One everywhere, except a door whose name is another page's own
    /// title and cannot be shortened (a how-to guide's): "How to Combine Prayers While Tra..." named
    /// nothing a reader could tell from its neighbour.
    var titleLineLimit: Int = 1
    /// The List's own disclosure chevron, for a door drawn as a `Button` (a row that pushes through
    /// one piece of state rather than a `NavigationLink`, see `one-link-per-list-row`): without it
    /// the row read as an action, not a door.
    var showsChevron: Bool = false

    #if os(watchOS)
    private static let chipGap = WatchScreen.chipGap
    #else
    private static let chipGap: CGFloat = 12
    #endif

    #if os(iOS)
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #endif
    /// An iPad sidebar has no room beside the caption: the profile rows' read-outs ("Nothing yet",
    /// "Raised Muslim", "On") squeezed to a single glyph there, so the sidebar shows the title and
    /// caption alone and the detail column carries the value (2026-10-12).
    @Environment(\.isSidebarColumn) private var isSidebarColumn

    /// At the accessibility sizes one line cut every title ("Sunnah Remind...", "Favorites and Bo...")
    /// and squeezed the trailing value to a sliver (Nagging Mode's "Off" drew as "("), so the row
    /// wraps its text and puts the value under the caption, the way iOS Settings stacks a row there.
    private var stacks: Bool {
        #if os(iOS)
        return dynamicTypeSize.isAccessibilitySize
        #else
        return false
        #endif
    }

    /// The title over its caption (and over the value, where the row stacks). The title keeps its
    /// one line; a caption too long for one wraps to a second instead of shrinking and then cutting
    /// ("How to add them, every widget, and wh..." at the largest standard text size, 2026-12-10).
    private var textColumn: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .foregroundColor(.primary)
                // A cut name on the wrist names nothing: it wraps there instead.
                .lineLimit(stacks ? nil : WatchMetric.pick(titleLineLimit, watch: max(titleLineLimit, 2)))

            // The caption column is an iPhone luxury - the 40mm screen has no room for it.
            #if os(iOS)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(stacks ? nil : max(subtitleLineLimit, 2))
            }
            #endif

            if stacks, let value {
                Text(value)
                    .font(valueFont)
                    .foregroundStyle(valueStyle)
            }
        }
    }

    private var valueStyle: AnyShapeStyle { valueTint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.secondary) }

    /// The value at the title's own size, in gray, the way iOS Settings draws a row's value and the
    /// way a menu row (`SettingsMenuRow`) draws its choice: in a caption's size the Reciter door's name
    /// read smaller than Layout's "Mushaf Pages" right under it (Abu, 2026-12-13: "the text is too
    /// small, different from the others"). nil inherits the row's font. The watch keeps the caption
    /// size: its row has no room beside the title.
    private var valueFont: Font? {
        #if os(watchOS)
        return .footnote
        #else
        return nil
        #endif
    }

    var body: some View {
        HStack(spacing: Self.chipGap) {
            if let chip {
                chip
            } else {
                AccentIconChip(systemImage: systemImage, tint: tint, secondaryTint: secondaryTint)
            }

            // The value sits trailing while it fits beside the title and caption at full size, and
            // under the caption when it doesn't, as at the accessibility sizes (`stacks`). Squeezed
            // beside them it shrank and then cut: the Language row's "English" drew as a sliver at
            // the largest standard text size (Abu, 2026-12-10: "it's chopped").
            if !stacks, !isSidebarColumn, let value {
                BesideOrBelow(spacing: 8) {
                    textColumn
                } value: {
                    Text(value)
                        .font(valueFont)
                        .foregroundStyle(valueStyle)
                        .lineLimit(2)
                }
                .layoutPriority(1)
            } else {
                textColumn
                    .layoutPriority(1)
            }

            if let accessory {
                if value == nil || stacks || isSidebarColumn {
                    Spacer(minLength: WatchMetric.pick(8, watch: 2))
                }

                // Held at its size: the words take their room first, and what was left for a count cut its
                // figure in half (Credits, 2026-12-30).
                accessory
                    .fixedSize()
            }

            if showsChevron {
                if value == nil && accessory == nil {
                    Spacer(minLength: 8)
                }

                // UIKit's disclosure indicator: a 13 pt semibold chevron in the tertiary label colour.
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 3)
    }
}

#if os(iOS)
// MARK: - The index, sliced per page

/// Which settings page an entry belongs to: the slice a page's own search bar searches.
enum SettingsSearchScope: Hashable {
    /// `general` is the Settings tab's own root (About You, every Tips & Tricks list): no page
    /// searches that slice, the root's search covers it.
    #if HAS_ADHAN
    case notifications, prayer
    #endif
    #if HAS_QURAN
    case quran
    #endif
    #if HAS_HADITH
    case hadith
    #endif
    case islam, appearance, credits, general

    var placeholder: String {
        switch self {
        #if HAS_ADHAN
        case .notifications: return String(localized: "Search notifications")
        case .prayer: return String(localized: "Search prayer settings")
        #endif
        #if HAS_QURAN
        case .quran: return String(localized: "Search Quran settings")
        #endif
        #if HAS_HADITH
        case .hadith: return String(localized: "Search hadith settings")
        #endif
        case .islam: return String(localized: "Search Islam settings")
        case .appearance: return String(localized: "Search appearance")
        case .credits: return String(localized: "Search credits")
        case .general: return String(localized: "Search settings")
        }
    }

    /// The English title of the entry that IS the page ("Quran Settings"), left out of that page's
    /// results. Compared with `SettingsSearchEntry.englishTitle`, so two titles that share a translation
    /// can never hide each other.
    var rootTitle: String {
        let title: String.LocalizationValue
        switch self {
        #if HAS_ADHAN
        case .notifications: title = "Notifications"
        case .prayer: title = "Prayer Settings"
        #endif
        #if HAS_QURAN
        case .quran: title = "Quran Settings"
        #endif
        #if HAS_HADITH
        case .hadith: title = "Hadith Settings"
        #endif
        case .islam: title = "Islam Settings"
        case .appearance: title = "Appearance"
        case .credits: title = "Credits & Contact"
        case .general: title = "Settings"
        }
        return InterfaceText.english(title)
    }

    /// The breadcrumb prefix a page's results drop, because the reader is already on that page.
    var pathPrefix: String {
        switch self {
        #if HAS_ADHAN
        case .notifications: return "Notifications"
        case .prayer: return "Prayer Settings"
        #endif
        #if HAS_QURAN
        case .quran: return "Quran Settings"
        #endif
        #if HAS_HADITH
        case .hadith: return "Hadith Settings"
        #endif
        case .islam: return "Islam Settings"
        case .appearance: return "Appearance"
        case .credits: return "Credits"
        case .general: return "Settings"
        }
    }
}

extension SettingsSearchEntry.Destination {
    /// A page's root rather than one of its sub-screens: on that page's own search such a result
    /// has nowhere to push and says "this page" instead.
    var isPageRoot: Bool {
        switch self {
        #if HAS_ADHAN
        case .notifications, .prayerSettings: return true
        #endif
        #if HAS_QURAN
        case .quranSettings: return true
        #endif
        #if HAS_HADITH
        case .hadithSettings: return true
        #endif
        case .islamSettings, .appearance, .credits: return true
        default: return false
        }
    }

    var scope: SettingsSearchScope {
        switch self {
        #if HAS_ADHAN
        case .notifications, .notificationReminders, .notificationsPage: return .notifications
        case .prayerSettings, .prayerTracker, .fastingTracker, .travelingMode, .prayerCalculation, .skyColors, .prayerPage: return .prayer
        #endif
        #if HAS_QURAN
        case .quranSettings, .reciters, .quranPage: return .quran
        #endif
        #if HAS_HADITH
        case .hadithSettings, .hadithPage: return .hadith
        #endif
        case .islamSettings, .islamPage: return .islam
        case .appearance, .appearancePage: return .appearance
        case .aboutYou, .simpleMode, .youInNumbers, .usageRecording: return .general
        #if HAS_ICLOUD_BACKUP
        case .cloudBackup, .cloudBackupMore: return .general
        #endif
        // The feature lists span every page, so they are the root's, like the door to all the tips.
        case .featureList: return .general
        // A page's own tips belong to that page's search; the door to all of them, to the root's.
        case .tips(let area):
            switch area {
            #if HAS_ADHAN
            case .adhan: return .prayer
            case .notifications: return .notifications
            #endif
            #if HAS_QURAN
            case .quran: return .quran
            #endif
            #if HAS_HADITH
            case .hadith: return .hadith
            #endif
            case .islam: return .islam
            case .app, .none: return .general
            // The tips of a domain this app does not ship (TipsAndTricks.swift lists none of them).
            #if !HAS_ADHAN
            case .adhan, .notifications: return .general
            #endif
            #if !HAS_QURAN
            case .quran: return .general
            #endif
            #if !HAS_HADITH
            case .hadith: return .general
            #endif
            }
        // A page's Help & Tips is that page's, like its tips.
        case .helpAndTips(let area): return Self.tips(area).scope
        // A tutorial belongs to its tab's settings page, like that tab's tips.
        case .tutorial(let tab):
            switch tab {
            #if HAS_ADHAN
            case .adhan: return .prayer
            #endif
            #if HAS_QURAN
            case .quran: return .quran
            #endif
            #if HAS_HADITH
            case .hadith: return .hadith
            #endif
            case .islam: return .islam
            }
        case .tutorials, .widgets, .storage, .tashkeelAndMarks, .reset: return .general
        case .credits, .credit, .whatsNew: return .credits
        }
    }
}

extension SettingsSearchEntry {
    /// The whole index, composed from the per-screen lists that live next to the screens they describe.
    static let all: [SettingsSearchEntry] = {
        var entries: [SettingsSearchEntry] = []
        #if HAS_ADHAN
        entries += notificationEntries + adhanEntries + prayerCalculationEntries
        #endif
        #if HAS_QURAN
        entries += quranEntries
        #endif
        #if HAS_HADITH
        entries += hadithEntries
        #endif
        return entries + islamEntries + appearanceEntries + aboutYouEntries + youInNumbersEntries + backupEntries + tipsEntries + featureListEntries + tutorialEntries + widgetEntries + storageEntries + resetEntries + creditEntries + whatsNewEntries
    }()

    /// iCloud Backup's entries, which only Al-Islam has (`HAS_ICLOUD_BACKUP`): the companion apps never
    /// receive CloudBackupViews.swift, where `cloudBackupEntries` lives.
    private static var backupEntries: [SettingsSearchEntry] {
        #if HAS_ICLOUD_BACKUP
        return cloudBackupEntries
        #else
        return []
        #endif
    }

    /// The index minus entries that are unavailable right now (the Need a Hand? entries in Simple). The
    /// semantic matches and Ask AI's settings lane read this, since they bypass `rank`.
    static func available() -> [SettingsSearchEntry] {
        all.filter { $0.isAvailable() }
    }

    /// The entry an Ask AI transcript cites as `.setting(id:)`: by `id`, the same in every interface
    /// language, or else by the translated title an id from a pre-release Arabic build was made of.
    static func entry(withID id: String) -> SettingsSearchEntry? {
        if let entry = all.first(where: { $0.id == id }) ?? all.first(where: { $0.path + $0.title == id }) ?? movedDown(id) {
            return entry
        }
        // An id saved before the interface wrote its Arabic words with marks ("Play Adhan Automatically").
        let letters = unmarked(id)
        return all.first { unmarked($0.id) == letters } ?? movedDown(letters, spelled: unmarked)
    }

    /// An id's letters whichever way its Arabic words are spelled: "Hide Tashkeel" is "Hide Tashkīl".
    private static func unmarked(_ id: String) -> String {
        [("aa", "a"), ("ee", "i"), ("oo", "u"), ("dhh", "z"), ("dh", "z")].reduce(id.foldedForLatinSearch) {
            $0.replacingOccurrences(of: $1.0, with: $1.1)
        }
    }

    /// An id saved before its entry moved one page deeper: the title stayed, the path grew past the
    /// old one. The four Need a Hand? entries went from "Quran Settings" to "Quran Settings → Help &
    /// Tips" (2026-12-13), and an Ask AI transcript that cites one keeps the old id.
    private static func movedDown(_ id: String, spelled: (String) -> String = { $0 }) -> SettingsSearchEntry? {
        all.first { entry in
            let title = spelled(entry.englishTitle)
            guard !title.isEmpty, id.hasSuffix(title) else { return false }
            let oldPath = String(id.dropLast(title.count))
            return !oldPath.isEmpty && spelled(entry.path).hasPrefix(oldPath + " → ")
        }
    }

    static func entries(in scope: SettingsSearchScope) -> [SettingsSearchEntry] {
        all.filter { $0.destination.scope == scope }
    }

    /// Ranked keyword results: every query term must match somewhere (title, path, or keywords,
    /// diacritic-insensitive), and results order by WHERE they matched - title prefix first, then
    /// title, then path, then keywords-only - so "not" puts Notifications above rows that merely
    /// mention it. Ties keep the index's hand-authored order.
    /// Each entry's folded title, path and keywords, folded once per entry: `rank` runs in body passes,
    /// and it re-folded every entry's three strings on each one (Quality Guide F10).
    private static let foldLock = NSLock()
    nonisolated(unsafe) private static var foldedByID: [String: (title: String, path: String, keywords: String)] = [:]

    private static func folded(_ entry: SettingsSearchEntry) -> (title: String, path: String, keywords: String) {
        let key = entry.id + "|" + entry.keywords
        foldLock.lock()
        if let hit = foldedByID[key] { foldLock.unlock(); return hit }
        foldLock.unlock()
        func fold(_ text: String) -> String {
            text.foldedForLatinSearch
        }
        let value = (fold(entry.title), fold(entry.path), fold(entry.keywords))
        foldLock.lock(); foldedByID[key] = value; foldLock.unlock()
        return value
    }

    static func rank(_ entries: [SettingsSearchEntry], query rawQuery: String) -> [SettingsSearchEntry] {
        let query = rawQuery
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        let terms = LatinSpelling.terms(of: query)

        let scored: [(entry: SettingsSearchEntry, score: Int, order: Int)] = entries.enumerated().compactMap { order, entry in
            guard entry.isAvailable() else { return nil }
            let (title, path, keywords) = folded(entry)
            var score = 0
            for term in terms {
                if term.contains(where: title.hasPrefix) { score += 40 }
                else if title.split(separator: " ").contains(where: { word in term.contains { word.hasPrefix($0) } }) { score += 24 }
                else if title.containsAny(of: term) { score += 16 }
                else if path.containsAny(of: term) { score += 8 }
                else if keywords.containsAny(of: term) { score += 4 }
                else { return nil }   // every term must land somewhere
            }
            return (entry, score, order)
        }
        return scored
            .sorted { ($0.score, -$0.order) > ($1.score, -$1.order) }
            .map(\.entry)
    }
}

// MARK: - Where a result lands

/// The app-wide mapping from a search destination to its screen: the root search, a page whose own
/// resolver has nothing to say about a destination, the tips, the spotlight cards, Ask AI's links and
/// the Need a Hand? doors. A sub-screen is the ROOT of what opens, never pushed onto its settings root
/// a beat later: that root flashed past and the page slid in over it, mid-slide in a sheet (Abu,
/// 2026-10-31: "it opens glitchy ... fix that everywhere"). Back leads to wherever the reader came from.
enum SettingsSearchDestinationView {
    @ViewBuilder
    static func view(for destination: SettingsSearchEntry.Destination) -> some View {
        switch destination {
        #if HAS_ADHAN
        case .notifications: NotificationView()
        case .notificationReminders: MoreNotificationView()
        case .notificationsPage(.prayerReminders): MoreNotificationView()
        case .notificationsPage(.prayerRemindersMore): PrayerNotificationWordingView()
        case .notificationsPage(.naggingMode): MoreNotificationView()
        case .notificationsPage(.naggingOptions): NaggingOptionsView()
        case .notificationsPage(.fastingReminders): FastingRemindersView()
        case .notificationsPage(.iqamah): IqamahSettingsView()
        #if HAS_QURAN
        case .notificationsPage(.sunnahReminders): SunnahRemindersView()
        #endif
        case .prayerSettings: SettingsAdhanView(showNotifications: false)
        case .prayerTracker: PrayerTrackerView()
        case .fastingTracker: FastingView().openScreen(.fastingTracker)
        case .travelingMode: SettingsAdhanView(showNotifications: false, standalonePage: .travelingMode)
        case .prayerCalculation: SettingsAdhanView(showNotifications: false, standalonePage: .prayerCalculation)
        case .skyColors, .prayerPage(.skyColors): SkyColorsView()
        case .prayerPage(let page): SettingsAdhanView(showNotifications: false, standalonePage: page)
        #endif
        #if HAS_QURAN
        case .quranSettings: SettingsQuranView()
        case .reciters: ReciterListView()
        case .quranPage(let page): SettingsQuranView(standalonePage: page)
        #endif
        #if HAS_HADITH
        case .hadithSettings: SettingsHadithView(presentedAsSheet: false)
        case .hadithPage(let page): SettingsHadithView(presentedAsSheet: false, standalonePage: page)
        #endif
        case .islamSettings: SettingsIslamView()
        case .islamPage(let page): SettingsIslamView(standalonePage: page)
        case .appearance: AppearanceSettingsScreen()
        case .appearancePage(let page): AppearancePageView(page: page)
        case .aboutYou: AboutYouSettingsView()
        case .youInNumbers: StatsHost(.you)
        case .usageRecording: UsageRecordingView()
        case .simpleMode: SimpleModeSettingsView()
        #if HAS_ICLOUD_BACKUP
        case .cloudBackup: CloudBackupSettingsView()
        case .cloudBackupMore: CloudMoreOptionsView()
        #endif
        case .tips(let area):
            if let area { TipsView(area: area) } else { TipsHubView() }
        case .helpAndTips(let area): HelpAndTipsView(area: area)
        case .featureList(let list): FeatureListView(list: list)
        case .tutorial(let tab): TabTutorialView(tab: tab)
        case .tutorials: TutorialsSettingsView()
        case .widgets: WidgetsSettingsView()
        case .storage: StorageView()
        case .tashkeelAndMarks: TashkeelAndMarksView()
        case .reset: ResetSettingsView()
        case .credits: CreditsView(presentedAsSheet: false)
        case .whatsNew: WhatsNewView(releases: WhatsNewCatalog.releases, isSheet: false)
        case .credit(let id): CreditsView(presentedAsSheet: false, scrollTo: id)
        }
    }
}

/// One search result row: the destination's chip, the title with the match lit, and the breadcrumb.
struct SettingsSearchResultRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let entry: SettingsSearchEntry
    let query: String
    /// The breadcrumb's leading segment to drop ("Quran Settings" on the Quran page), or nil for the
    /// root's full "Settings › ..." trail.
    var dropPrefix: String? = nil

    private var breadcrumb: String {
        Self.localizedTrail(englishBreadcrumb)
    }

    /// The index's paths are English data (the page prefixes below compare against them), so the trail
    /// is worked out in English and translated one segment at a time. A right-to-left trail opens on an
    /// RLM, so one whose first segment has no translation still reads from the right.
    private static func localizedTrail(_ trail: String) -> String {
        let segments = trail.components(separatedBy: " › ").map(localizedSegment)
        return (AppLanguage.isRightToLeft ? "\u{200F}" : "") + segments.joined(separator: " › ")
    }

    /// One segment of the trail. The page roots are filed under the apps' names ("Al-Quran"), which
    /// stay Latin in Arabic; there the trail names the section as the Settings root shows it instead.
    private static func localizedSegment(_ segment: String) -> String {
        guard AppLanguage.isArabicScript else { return segment.localizedDisplay }
        switch segment {
        case "Al-Islam": return String(localized: "Islam Settings")
        case "Al-Adhan": return String(localized: "Prayer Settings")
        case "Al-Quran": return String(localized: "Quran Settings")
        case "Al-Hadith": return String(localized: "Hadith Settings")
        default: return segment.localizedDisplay
        }
    }

    private var englishBreadcrumb: String {
        let path = entry.path.replacingOccurrences(of: " → ", with: " › ")
        // "› Advanced" on a control the screen shows only with Advanced Settings on: the tap
        // turns the switch on, and the trail says so before it happens.
        let suffix = entry.advanced && !settings.anyAdvancedSettings ? " › " + String(localized: "Advanced") : ""
        guard let dropPrefix else { return "Settings › \(path)\(suffix)" }
        if path == dropPrefix { return String(localized: "This page") + suffix }
        if path.hasPrefix(dropPrefix + " › ") { return String(path.dropFirst(dropPrefix.count + 3)) + suffix }
        return path + suffix
    }

    var body: some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: entry.destination.icon)

            VStack(alignment: .leading, spacing: 2) {
                HighlightedSnippet(
                    source: entry.title,
                    term: query,
                    font: .subheadline,
                    accent: settings.accentColor.color,
                    fg: .primary
                )

                Text(breadcrumb)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - A settings page with its own search bar

/// The scaffold every settings page root stands on: its sections as the list, the app's floating
/// search bar at the foot, and, while a query is typed, that page's slice of the settings index in
/// place of the sections. `resolve` hands a result to the page's OWN sub-screens (so "Arabic Text"
/// pushes the page's Arabic Text directly); a destination it returns nil for takes the app-wide
/// mapping.
struct SettingsScopedSearch<Content: View>: View {
    let scope: SettingsSearchScope
    let resolve: (SettingsSearchEntry.Destination) -> AnyView?
    @ViewBuilder let content: () -> Content

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @State private var query = ""
    /// Apple Music-style: true while scrolling down, minimizing the floating search bar.
    @State private var barsCollapsed = false

    init(scope: SettingsSearchScope,
         resolve: @escaping (SettingsSearchEntry.Destination) -> AnyView? = { _ in nil },
         @ViewBuilder content: @escaping () -> Content) {
        self.scope = scope
        self.resolve = resolve
        self.content = content
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        List {
            Group {
                if trimmedQuery.isEmpty {
                    content()
                } else {
                    resultsSection
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .collapseBarsOnScroll($barsCollapsed)
        .dismissKeyboardOnScroll()
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                SearchBar(text: AppPerformance.shouldReduceAnimations ? $query : $query.animation(.easeInOut),
                          placeholder: scope.placeholder)
                    .minimizedBarStyle(barsCollapsed)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        #if DEBUG
        // "-settingsPageSearch <query>" seeds this page's bar a moment after it appears (typing is not
        // scriptable in the simulator), the per-page twin of the root's "-settingsSearch".
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if let idx = arguments.firstIndex(of: "-settingsPageSearch"), arguments.indices.contains(idx + 1), query.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { query = arguments[idx + 1] }
            }
        }
        #endif
    }

    @ViewBuilder
    private var resultsSection: some View {
        let root = scope.rootTitle
        let candidates = SettingsSearchEntry.entries(in: scope).filter { $0.englishTitle != root }
        let results = SettingsSearchEntry.rank(candidates, query: trimmedQuery)
        Section(header: SectionPillHeader(title: String(localized: "RESULTS"), count: results.count)) {
            if results.isEmpty {
                EmptyStateView("Nothing on this page matches. The Settings tab's search covers every setting.", symbol: "magnifyingglass", size: .page)
            }

            ForEach(results) { entry in
                // One view by its type, as a List row must be (see `OneRow`).
                OneRow {
                    if entry.destination.isPageRoot, entry.destination.scope == scope {
                        // A control on this very root: nothing to push, so the row just names it.
                        SettingsSearchResultRow(entry: entry, query: trimmedQuery, dropPrefix: scope.pathPrefix)
                    } else {
                        NavigationLink(destination: LazyDestination {
                            Group {
                                if let own = resolve(entry.destination) {
                                    own
                                } else {
                                    AnyView(SettingsSearchDestinationView.view(for: entry.destination))
                                }
                            }
                            .revealsAdvancedSettings(entry.advanced)
                        }) {
                            SettingsSearchResultRow(entry: entry, query: trimmedQuery, dropPrefix: scope.pathPrefix)
                        }
                        .tint(settings.accentColor.color)
                    }
                }
            }
        }
    }
}

// (A `SettingsDeepLink` modifier lived here: it pushed a requested sub-screen onto its settings root a
// beat after the root mounted. Deleted 2026-10-31: the root showed first and the page switched in
// mid-slide. Every door now opens the sub-screen as the root itself; see `SettingsSearchDestinationView`.)

/// The container a settings page sits in when it is presented as a SHEET (the readers' Quran settings,
/// the Hadith and Islam settings): a `NavigationStack` from iOS 16, so the page's
/// `navigationDestination` pushes (`pushDestination`, the DEBUG auto-opens) work in
/// the sheet exactly as in the Settings tab, which a plain `NavigationView` silently ignores. Before
/// iOS 16, the stack-style `NavigationView` these sheets always used (`.stack` matters on iPad: a
/// regular-width sheet would otherwise show two columns with an empty detail pane). Al-Islam's floor is
/// iOS 16 since 2026-10-09; the iOS 15 branch stays for Al-Quran and Al-Adhan, which share this file.
///
/// The sheet container proper (`SheetNavigationContainer`), which also keeps the page clear of the Now
/// Playing bar the sheet host draws around it.
struct SettingsSheetStack<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        SheetNavigationContainer { content() }
    }
}
#endif
