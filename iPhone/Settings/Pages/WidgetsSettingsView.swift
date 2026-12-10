import SwiftUI
import WidgetKit

#if os(iOS)
// MARK: - Settings › Widgets

/// Every widget the app ships on one page (Abu, 2026-12-06: "Create a widgets section in settings"):
/// how to place one, the settings that change what they show, a way to make them all draw again, and
/// the whole catalog with each widget's sizes. The catalog mirrors Widget/Widgets.swift; a widget
/// added there is added here too.
struct WidgetsSettingsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    #if HAS_ADHAN
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    #endif

    /// The Refresh row says "Refreshed" for a moment after a tap, so the tap is seen to have landed.
    @State private var refreshed = false

    var body: some View {
        List {
            howToSection
            #if HAS_ADHAN
            prayerSettingsSection
            #endif
            refreshSection
            ForEach(WidgetCatalog.groups) { group in
                Section {
                    ForEach(group.widgets) { widget in
                        WidgetCatalogRow(widget: widget)
                    }
                } header: {
                    SectionPillHeader(title: group.title, count: group.widgets.count, icon: group.systemImage)
                } footer: {
                    if let footer = group.footer { Text(footer) }
                }
            }
        }
        .applyConditionalListStyle()
        .navigationTitle("Widgets")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: How to add one

    private var howToSection: some View {
        Section {
            howToRow(String(localized: "Home Screen"), systemImage: "apps.iphone",
                     steps: String(localized: "Touch and hold an empty spot until the apps jiggle, tap Edit at the top, then Add Widget. Search for Al-Islam, swipe to the size you want and tap Add Widget."))
            howToRow(String(localized: "Lock Screen"), systemImage: "lock.iphone",
                     steps: String(localized: "Touch and hold the Lock Screen, tap Customize, then Lock Screen. Tap the row under the clock, or the line above it, and choose Al-Islam."))
            if #available(iOS 18.0, *) {
                howToRow(String(localized: "Control Center"), systemImage: "switch.2",
                         steps: String(localized: "Swipe down from the top right corner, touch and hold an empty spot, tap Add a Control, and search for Al-Islam. The same controls fit the Lock Screen's bottom corners and the Action button."))
            }
            howToRow(String(localized: "Change a Widget"), systemImage: "slider.horizontal.3",
                     steps: String(localized: "Touch and hold a widget you placed and tap Edit Widget, where it has choices (the Chosen Ayah widget does). To move between widgets of the same size, add another to the same spot and stack them."))
        } header: {
            SectionIconHeader(String(localized: "ADD A WIDGET"), icon: "plus.app.fill")
        }
    }

    private func howToRow(_ title: String, systemImage: String, steps: String) -> some View {
        SettingsRowLabel(title: title, systemImage: systemImage, subtitle: steps, subtitleLineLimit: 6)
            .accessibilityElement(children: .combine)
    }

    // MARK: What the widgets show

    #if HAS_ADHAN
    /// The settings the prayer widgets read: two switches here, and doors to the pages that own the
    /// rest. Each is the same control as on its own page, so the two places can never disagree.
    private var prayerSettingsSection: some View {
        Section {
            SettingsToggle(String(localized: "Include Optional Prayers in Widgets"),
                           caption: String(localized: "Widgets and the Apple Watch complications count down to the optional prayers you turned on in Optional Prayers, without listing them."),
                           systemImage: "timer",
                           isOn: $adhanSettings.nextIncludesOptionalPrayers)
            SettingsToggle(String(localized: "Weather"),
                           caption: String(localized: "Clouds, rain, snow and fog on the sky; temperature, UV, humidity and wind on the card and the widgets. Sends your location to Apple Weather about twice an hour while the tab is open; off, it never leaves your device."),
                           systemImage: "cloud.sun.fill",
                           isOn: $adhanSettings.skyShowsWeather)
            settingDoor(String(localized: "Optional Prayers"), systemImage: SettingsAdhanPage.optionalPrayers.systemImage,
                        subtitle: String(localized: "Duha, Islamic midnight, last third"),
                        destination: .prayerPage(.optionalPrayers))
            settingDoor(String(localized: "Custom Prayer Names"), systemImage: SettingsAdhanPage.customPrayerNames.systemImage,
                        subtitle: String(localized: "Your names for the prayers, on every prayer widget"),
                        destination: .prayerPage(.customPrayerNames))
            settingDoor(String(localized: "Sky and Skyline"), systemImage: SettingsAdhanPage.sky.systemImage,
                        subtitle: String(localized: "The skyline on the Solar Arc and Day & Night widgets"),
                        destination: .prayerPage(.sky))
            settingDoor(String(localized: "Sky Colors"), systemImage: SettingsAdhanPage.skyColors.systemImage,
                        subtitle: String(localized: "Each prayer's two colors, on every Sky widget"),
                        destination: .prayerPage(.skyColors))
            settingDoor(String(localized: "Manual Offsets"), systemImage: SettingsAdhanPage.manualOffsets.systemImage,
                        subtitle: String(localized: "Prayer times and the Hijri date, as the widgets show them"),
                        destination: .prayerPage(.manualOffsets))
            settingDoor(String(localized: "Accent Color"), systemImage: "paintpalette.fill",
                        subtitle: String(localized: "The color the widgets are drawn in"),
                        destination: .appearance)
        } header: {
            SectionIconHeader(String(localized: "WHAT THE WIDGETS SHOW"), icon: "slider.horizontal.below.rectangle")
        } footer: {
            Text("The widgets follow your city, your prayer calculation and these settings. A change here reaches them within a few seconds.")
        }
    }
    #endif

    /// One link per row (`one-link-per-list-row`): the page each setting lives on, as settings search
    /// opens it.
    private func settingDoor(_ title: String, systemImage: String, subtitle: String,
                             destination: SettingsSearchEntry.Destination) -> some View {
        NavigationLink(destination: LazyDestination { SettingsSearchDestinationView.view(for: destination) }) {
            SettingsRowLabel(title: title, systemImage: systemImage, subtitle: subtitle)
        }
        .tint(settings.accentColor.color)
    }

    // MARK: Refresh

    private var refreshSection: some View {
        Section {
            Button {
                settings.hapticFeedback()
                Self.refreshAll()
                withAnimation(.easeInOut(duration: 0.2)) { refreshed = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    withAnimation(.easeInOut(duration: 0.2)) { refreshed = false }
                }
            } label: {
                SettingsRowLabel(title: refreshed ? String(localized: "Widgets Refreshed") : String(localized: "Refresh Widgets"),
                                 systemImage: refreshed ? "checkmark.circle.fill" : "arrow.clockwise",
                                 subtitle: String(localized: "Every Al-Islam widget and control draws again now"))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(refreshed)
        } footer: {
            Text("Widgets update on their own through the day. If one still shows an old city, old times or an old ayah, this asks all of them to draw again.")
        }
    }

    /// Everything a widget reads is written fresh first (the Quran widgets' snapshot), then every
    /// timeline and every control reloads.
    static func refreshAll() {
        #if HAS_QURAN
        Settings.shared.refreshQuranWidgets()
        #endif
        Settings.shared.reloadWidgets(deferred: false, scope: .all)
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadAllControls()
        }
    }
}

// MARK: - The catalog

/// A widget's sizes, in the order iOS offers them.
enum WidgetSize: CaseIterable {
    case small, medium, large, circular, rectangular, inline

    var title: String {
        switch self {
        case .small: return String(localized: "Small")
        case .medium: return String(localized: "Medium")
        case .large: return String(localized: "Large")
        case .circular: return String(localized: "Circular")
        case .rectangular: return String(localized: "Rectangular")
        case .inline: return String(localized: "Inline")
        }
    }
}

struct WidgetCatalogEntry: Identifiable {
    let name: String
    let detail: String
    let systemImage: String
    let sizes: [WidgetSize]
    /// Also comes on the current prayer's sky (the "Sky" twin in the gallery).
    var hasSkyTwin = false
    /// The iOS version the widget needs, when it is newer than the app's own.
    var needs: String? = nil

    var id: String { name + sizes.map(\.title).joined() }
}

struct WidgetCatalogGroup: Identifiable {
    let title: String
    let systemImage: String
    let widgets: [WidgetCatalogEntry]
    var footer: String? = nil

    var id: String { title }
}

/// The widgets of Widget/Widgets.swift by where they go. A prayer widget and its Sky twin are one
/// entry: the gallery lists both, side by side in the same order.
enum WidgetCatalog {
    static var groups: [WidgetCatalogGroup] {
        var groups: [WidgetCatalogGroup] = []
        #if HAS_ADHAN
        groups.append(WidgetCatalogGroup(
            title: String(localized: "PRAYER TIMES"),
            systemImage: "clock.fill",
            widgets: [
                .init(name: String(localized: "Prayer Glance"), detail: String(localized: "The current prayer and time remaining, on the standard widget background."), systemImage: "clock", sizes: [.small, .medium], hasSkyTwin: true),
                .init(name: String(localized: "Prayer Countdown"), detail: String(localized: "The current prayer, its live countdown and progress, and today's Hijri date"), systemImage: "timer", sizes: [.small, .medium], hasSkyTwin: true),
                .init(name: String(localized: "Simple Countdown"), detail: String(localized: "The current prayer and time remaining, nothing else"), systemImage: "hourglass", sizes: [.small], hasSkyTwin: true),
                .init(name: String(localized: "Prayer Ring"), detail: String(localized: "A ring that fills as the next prayer comes, with its time, countdown and your city"), systemImage: "circle.dashed", sizes: [.small], hasSkyTwin: true),
                .init(name: String(localized: "Prayer List"), detail: String(localized: "All of today's prayer times as a compact list"), systemImage: "list.bullet", sizes: [.small], hasSkyTwin: true),
                .init(name: String(localized: "Current Prayer"), detail: String(localized: "The current prayer with a live countdown beside the full day's times"), systemImage: "rectangle.split.2x1", sizes: [.medium], hasSkyTwin: true),
                .init(name: String(localized: "Prayer Day"), detail: String(localized: "Every prayer of the day, with the current prayer's live countdown and progress"), systemImage: "calendar.day.timeline.left", sizes: [.medium], hasSkyTwin: true),
                .init(name: String(localized: "Prayer Grid"), detail: String(localized: "All of today's prayer times in a grid; the large size adds the current and next prayer"), systemImage: "square.grid.3x2", sizes: [.medium, .large], hasSkyTwin: true),
                .init(name: String(localized: "Prayer Tiles"), detail: String(localized: "All of today's prayer times as tiles, with the current prayer filled in"), systemImage: "square.grid.3x1.below.line.grid.1x2", sizes: [.medium], hasSkyTwin: true),
                .init(name: String(localized: "Prayer Split"), detail: String(localized: "Today's prayer times in two columns, with the current prayer's live countdown"), systemImage: "rectangle.split.2x1.fill", sizes: [.medium], hasSkyTwin: true),
                .init(name: String(localized: "Fasting Countdown"), detail: String(localized: "Counts down to iftar while fasting, and to suhoor's end overnight"), systemImage: "fork.knife", sizes: [.medium], hasSkyTwin: true),
                .init(name: String(localized: "Prayer Tracker"), detail: String(localized: "Today's five prayers as a ring, and a tap to mark one prayed"), systemImage: "checklist", sizes: [.small, .medium]),
            ],
            footer: String(localized: "Each one but the Prayer Tracker also comes as a Sky widget, drawn on the current prayer's sky, the same colors as the Adhan tab. The gallery shows the Sky widgets first.")
        ))
        groups.append(WidgetCatalogGroup(
            title: String(localized: "SUN AND MOON"),
            systemImage: "sun.horizon.fill",
            widgets: [
                .init(name: String(localized: "Solar Arc"), detail: String(localized: "The sun's path across the day with a dot per prayer, and the current prayer's countdown"), systemImage: "sun.haze.fill", sizes: [.medium], hasSkyTwin: true),
                .init(name: String(localized: "Moon Phase"), detail: String(localized: "Tonight's moon with its phase and illumination; the medium size adds the Hijri date and current prayer"), systemImage: "moonphase.waxing.gibbous", sizes: [.small, .medium], hasSkyTwin: true),
                .init(name: String(localized: "Day & Night"), detail: String(localized: "The solar arc, tonight's moon, and every prayer of the day on one board"), systemImage: "sun.and.horizon.fill", sizes: [.large], hasSkyTwin: true),
            ]
        ))
        groups.append(WidgetCatalogGroup(
            title: String(localized: "LOCK SCREEN"),
            systemImage: "lock.fill",
            widgets: [
                .init(name: String(localized: "Prayer Progress Ring"), detail: String(localized: "A ring that fills as the current prayer time passes"), systemImage: "circle.circle", sizes: [.circular]),
                .init(name: String(localized: "Current Prayer Countdown"), detail: String(localized: "The current prayer and the time remaining in it"), systemImage: "timer", sizes: [.circular]),
                .init(name: String(localized: "Current Prayer Time"), detail: String(localized: "Shows the current prayer and when it started"), systemImage: "clock", sizes: [.circular]),
                .init(name: String(localized: "Prayer Ring"), detail: String(localized: "A ring that fills as the next prayer comes, with its time, countdown and your city"), systemImage: "circle.dashed", sizes: [.rectangular]),
                .init(name: String(localized: "Prayer Wave"), detail: String(localized: "The day's prayers on the solar arc, with the current prayer's countdown"), systemImage: "water.waves", sizes: [.rectangular]),
                .init(name: String(localized: "Current & Next Prayer"), detail: String(localized: "The current prayer and the next one, with their times and the time left"), systemImage: "arrow.right.circle", sizes: [.rectangular]),
                .init(name: String(localized: "Current Prayer Progress"), detail: String(localized: "The current prayer with a live countdown, progress bar, and what's up next"), systemImage: "chart.bar.fill", sizes: [.rectangular]),
                .init(name: String(localized: "Prayer Row"), detail: String(localized: "All of today's prayers in one row, with the current one highlighted"), systemImage: "ellipsis.rectangle", sizes: [.rectangular]),
                .init(name: String(localized: "First 3 Prayer Times"), detail: String(localized: "Shows the first three prayer times of the day"), systemImage: "list.number", sizes: [.rectangular]),
                .init(name: String(localized: "Last 3 Prayer Times"), detail: String(localized: "Shows the last three prayer times of the day"), systemImage: "list.number", sizes: [.rectangular]),
                .init(name: String(localized: "Next Prayer & Date"), detail: String(localized: "The next prayer and its time, with today's Hijri date and your city"), systemImage: "calendar.badge.clock", sizes: [.rectangular, .inline]),
                .init(name: String(localized: "Hijri & Gregorian"), detail: String(localized: "Today's date in both calendars"), systemImage: "calendar", sizes: [.rectangular]),
                .init(name: String(localized: "Hijri Date"), detail: String(localized: "Today's Hijri date on its own; the inline size sits beside the date above the clock"), systemImage: "moon", sizes: [.circular, .rectangular, .inline]),
                .init(name: String(localized: "Hijri Date (Arabic)"), detail: String(localized: "Today's Hijri date in Arabic script and numerals; the inline size sits beside the date above the clock"), systemImage: "character.book.closed.ar", sizes: [.circular, .rectangular, .inline]),
                .init(name: String(localized: "Prayer Tracker"), detail: String(localized: "Today's five prayers as a ring: which are prayed, and which is next"), systemImage: "checklist", sizes: [.circular, .rectangular]),
            ],
            footer: String(localized: "In Ramadan a fasting countdown also comes to the Lock Screen and the Dynamic Island by itself, an hour before suhoor ends and an hour before iftar. Turn it off under Live Activities in the iPhone's Settings › Al-Islam.")
        ))
        #endif
        #if HAS_QURAN
        groups.append(WidgetCatalogGroup(
            title: String(localized: "QURAN AND REMINDERS"),
            systemImage: "book.fill",
            widgets: [
                .init(name: String(localized: "Ayah of the Day"), detail: String(localized: "Shows a different safe ayah from the Quran each day"), systemImage: "sun.max.fill", sizes: [.small, .medium, .rectangular]),
                .init(name: String(localized: "Reminder of the Day"), detail: String(localized: "A verse, a hadith, a Sunnah, a dua, a dhikr or a Name of Allah, one each day"), systemImage: "sparkles", sizes: [.small, .medium, .rectangular]),
                .init(name: String(localized: "Name of Allah"), detail: String(localized: "One of the ninety-nine names each day, and what living by it asks"), systemImage: "star.fill", sizes: [.small, .medium, .rectangular]),
                .init(name: String(localized: "Chosen Ayah"), detail: String(localized: "An ayah you choose, a list that takes turns, a random bookmark or a random ayah. Hold the widget and choose Edit Widget."), systemImage: "bookmark.fill", sizes: [.small, .medium, .rectangular, .inline], needs: "iOS 17"),
                .init(name: String(localized: "Last Read Ayah"), detail: String(localized: "Shows the ayah you last read"), systemImage: "book.closed.fill", sizes: [.small, .medium, .rectangular]),
                .init(name: String(localized: "Last Listened Surah"), detail: String(localized: "Shows the last surah you listened to, with a button that plays it on from where you stopped"), systemImage: "play.circle.fill", sizes: [.small, .rectangular]),
                .init(name: String(localized: "Last Listened Ayah"), detail: String(localized: "Shows the last single ayah or custom range you listened to"), systemImage: "headphones", sizes: [.small, .medium, .rectangular]),
            ]
        ))
        #endif
        var controls: [WidgetCatalogEntry] = []
        #if HAS_ADHAN
        controls.append(.init(name: String(localized: "Prayer Times"), detail: String(localized: "The next prayer and its time; opens today's times."), systemImage: "clock.fill", sizes: [], needs: "iOS 18"))
        controls.append(.init(name: String(localized: "Qiblah"), detail: String(localized: "Opens the compass pointing to the Kaaba."), systemImage: "location.north.line.fill", sizes: [], needs: "iOS 18"))
        #endif
        #if HAS_QURAN
        controls.append(.init(name: String(localized: "Resume Recitation"), detail: String(localized: "Plays the last surah you were listening to, from where you left off."), systemImage: "play.fill", sizes: [], needs: "iOS 18"))
        #endif
        if !controls.isEmpty {
            groups.append(WidgetCatalogGroup(
                title: String(localized: "CONTROL CENTER"),
                systemImage: "switch.2",
                widgets: controls,
                footer: String(localized: "Controls also fit the Lock Screen's two bottom corners and the Action button.")
            ))
        }
        return groups
    }
}

/// One widget in the catalog: its symbol, name and what it shows, and its sizes as small capsules.
/// Not a door: a widget is placed from the Home Screen, which the ADD A WIDGET section explains.
private struct WidgetCatalogRow: View {
    private let settings = Settings.shared
    let widget: WidgetCatalogEntry

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AccentIconChip(systemImage: widget.systemImage)
            VStack(alignment: .leading, spacing: 4) {
                Text(widget.name)
                    .font(.body)
                    .foregroundColor(.primary)
                Text(widget.detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !widget.sizes.isEmpty || widget.hasSkyTwin || widget.needs != nil {
                    sizeCapsules
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    private var sizeCapsules: some View {
        // Wraps to a second line rather than squeezing: Hijri Date's three sizes and a Sky mark.
        WrappingHStack(spacing: 5, lineSpacing: 5) {
            ForEach(widget.sizes, id: \.self) { size in
                capsule(size.title, filled: false)
            }
            if widget.hasSkyTwin {
                capsule(String(localized: "Sky"), filled: true)
            }
            if let needs = widget.needs {
                capsule(needs, filled: false, muted: true)
            }
        }
    }

    private func capsule(_ text: String, filled: Bool, muted: Bool = false) -> some View {
        let accent = settings.accentColor.color
        return Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(muted ? .secondary : (filled ? .white : accent))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(muted ? Color.primary.opacity(0.08) : (filled ? accent : accent.opacity(0.14))))
    }
}

// MARK: - The Settings root's section

/// The Settings root's WIDGETS section, under Simple Mode: one door to `WidgetsSettingsView`. The
/// iPad/Mac split root passes its own row, a selection that fills the detail column.
struct WidgetsSettingsSection: View {
    private let settings = Settings.shared
    var splitRow: AnyView? = nil

    static let rowTitle = String(localized: "Widgets")
    static let rowImage = "apps.iphone"
    static var rowSubtitle: String { String(localized: "How to add them, every widget, and what they show") }

    var body: some View {
        Section(header: SectionIconHeader(String(localized: "WIDGETS"), icon: "square.grid.2x2.fill")) {
            if let splitRow {
                splitRow
            } else {
                NavigationLink(destination: LazyDestination { WidgetsSettingsView() }) {
                    SettingsRowLabel(title: Self.rowTitle, systemImage: Self.rowImage, subtitle: Self.rowSubtitle)
                }
                .tint(settings.accentColor.color)
            }
        }
    }
}

// MARK: - Settings-search entries (kept in THIS file, next to the screen they describe)

extension SettingsSearchEntry {
    static let widgetEntries: [SettingsSearchEntry] = [
        .init(title: "Widgets", path: "Settings", keywords: "widget widgets home screen lock screen control center add widget sizes small medium large circular rectangular inline sky refresh reload", destination: .widgets),
        .init(title: "Refresh Widgets", path: "Settings → Widgets", keywords: "widget reload refresh update old stale times not updating wrong city", destination: .widgets),
    ]
}
#endif
