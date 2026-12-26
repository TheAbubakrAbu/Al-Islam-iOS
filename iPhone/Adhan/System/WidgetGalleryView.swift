#if DEBUG
import SwiftUI
import WidgetKit

/// Every Adhan widget layout drawn INSIDE the app at its real widget size, for screenshot runs.
///
/// WidgetKit can't be driven from simctl (nothing places a widget on the simulator's home or lock screen
/// headlessly), so this is how a layout change gets looked at before it ships: `-widgetGallery <page>`
/// opens a page after the reveal (pages: glance, solar, day, grid, tiles, large, largesky, small, lock, round, ring, ringoptions, dates, tracker)
/// and `-widgetCity "<name>"` swaps in a city, since long names are what break footers. The layouts are
/// the widget files' own entry views (the Widget/Adhan sources compile into the app for this), fed an
/// entry built from the app's live prayers the way the provider builds one.
///
/// What a screenshot proves: the SwiftUI layout at the family's size inside WidgetKit's 16pt content
/// margins, on the standard background or the sky gradient, in either appearance (`simctl ui <udid>
/// appearance dark`). What it can't: WidgetKit's own rendering. The lock screen's vibrant treatment is
/// stood in for by white on black, timers tick here but are archived stills in a real widget, and the
/// family comes from `previewWidgetFamily` because WidgetKit's environment value is read-only.
///
/// iOS 16+, for the lock-screen families; the app itself deploys to 15.
@available(iOS 16.0, *)
struct WidgetGalleryView: View {
    let page: String

    @Environment(\.colorScheme) private var colorScheme

    private let entry: PrayersEntry
    private let sizes: WidgetSizes

    init(page: String) {
        self.page = page
        entry = Self.makeEntry()
        sizes = WidgetSizes.forScreen(width: Self.screenWidth)
    }

    var body: some View {
        SheetNavigationContainer {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if items.isEmpty {
                        // Verbatim: a DEBUG line, not for the string catalog or its translators.
                        Text(verbatim: "No page named \"\(page)\". Pages: glance, solar, day, grid, tiles, large, largesky, small, lock, ring, ringoptions, dates, tracker.")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }

                    if page == "dates" {
                        lockScreenLines
                    }

                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(row) { card($0) }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Widgets: \(page)")
            .navigationBarTitleDisplayMode(.inline)
            // The house X, not a text "Done" (Abu, 2026-09-18).
            .sheetDismissToolbar()
        }
    }

    // MARK: The entry

    /// The same entry the provider would build, from the app's live state (`-widgetCity` overrides the city).
    private static func makeEntry() -> PrayersEntry {
        let settings = Settings.shared
        let arguments = ProcessInfo.processInfo.arguments
        var city = settings.currentLocation?.city ?? ""
        if let index = arguments.firstIndex(of: "-widgetCity"), arguments.indices.contains(index + 1) {
            city = arguments[index + 1]
        }
        let prayers = settings.prayers
        // "-skyNow HH:mm" (SkyView) moves the gallery's moment too, so a night moon can be looked at by day.
        let now = SkyView.debugNow ?? Date()
        // The sky's own period, exactly as the provider resolves it: the full, uncombined set, so the
        // gallery shows a traveler the same night sky the real widget will (see `Settings.skyPeriodName`).
        let skyPeriod = settings.skyPeriodName(at: now)
        // The weather as a widget would see it: the app's cached reading (`-fakeWeather` seeds it).
        #if HAS_WEATHER
        let weather = SkyWeatherStore.shared.freshWeather
        #else
        let weather: SkyWeather? = nil
        #endif
        // In the air the widgets show the flight's list (`PrayersProvider.inFlight`): the gallery does too.
        if let day = FlightMode.shared.currentTimeline()?.widgetDay(at: now, settings: settings) {
            return PrayersEntry(
                date: now,
                accentColor: settings.accentColor,
                currentCity: day.city.cityDisplay.localizedDigits,
                prayers: day.prayers,
                fullPrayers: day.prayers,
                currentPrayer: day.current,
                nextPrayer: day.next,
                hijriOffset: settings.hijriOffset,
                switchHijriDateAtMaghrib: settings.switchHijriDateAtMaghrib,
                skyPeriod: day.skyPeriod,
                skyColors: settings.skyGradientColors(forPrayer: day.skyPeriod, weather: nil),
                weather: nil
            )
        }
        return PrayersEntry(
            date: now,
            accentColor: settings.accentColor,
            // As the provider builds it: the label as the widgets show it (`String.cityDisplay`).
            currentCity: city.cityDisplay.localizedDigits,
            prayers: prayers?.prayers ?? [],
            fullPrayers: prayers?.fullPrayers ?? [],
            currentPrayer: settings.currentPrayer,
            nextPrayer: settings.nextPrayer,
            hijriOffset: settings.hijriOffset,
            switchHijriDateAtMaghrib: settings.switchHijriDateAtMaghrib,
            skyPeriod: skyPeriod,
            skyColors: settings.skyGradientColors(forPrayer: skyPeriod, weather: weather),
            weather: weather
        )
    }

    private static var screenWidth: CGFloat {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.screen.bounds.width ?? 393
    }

    // MARK: Sizes

    /// Apple's published widget dimensions by screen width: the 390-402pt class is the 15, 16 and 17 Pro,
    /// the 428+ class the Max and Plus phones, 375 the SE-style widths. Accessory sizes are the lock
    /// screen's; the inline one is only a width to check truncation against. The 390-402pt class's
    /// rectangular widget is 160 x 72, measured off a 17 Pro's own lock screen (2026-11-26): this table
    /// had the Max's 172 x 76 there, which flattered every line that was short of room.
    private struct WidgetSizes {
        let small: CGSize
        let medium: CGSize
        let large: CGSize
        let circular: CGSize
        let rectangular: CGSize
        let inline: CGSize

        static func forScreen(width: CGFloat) -> WidgetSizes {
            if width >= 428 {
                return WidgetSizes(small: CGSize(width: 170, height: 170), medium: CGSize(width: 364, height: 170),
                                   large: CGSize(width: 364, height: 382), circular: CGSize(width: 76, height: 76),
                                   rectangular: CGSize(width: 172, height: 76), inline: CGSize(width: 257, height: 26))
            }
            if width >= 390 {
                return WidgetSizes(small: CGSize(width: 158, height: 158), medium: CGSize(width: 338, height: 158),
                                   large: CGSize(width: 338, height: 354), circular: CGSize(width: 72, height: 72),
                                   rectangular: CGSize(width: 160, height: 72), inline: CGSize(width: 234, height: 26))
            }
            if width >= 375 {
                return WidgetSizes(small: CGSize(width: 155, height: 155), medium: CGSize(width: 329, height: 155),
                                   large: CGSize(width: 329, height: 345), circular: CGSize(width: 72, height: 72),
                                   rectangular: CGSize(width: 160, height: 72), inline: CGSize(width: 234, height: 26))
            }
            return WidgetSizes(small: CGSize(width: 141, height: 141), medium: CGSize(width: 292, height: 141),
                               large: CGSize(width: 292, height: 311), circular: CGSize(width: 72, height: 72),
                               rectangular: CGSize(width: 157, height: 72), inline: CGSize(width: 200, height: 26))
        }

        func size(for family: WidgetFamily) -> CGSize {
            switch family {
            case .systemSmall: return small
            case .systemMedium: return medium
            case .accessoryCircular: return circular
            case .accessoryRectangular: return rectangular
            case .accessoryInline: return inline
            default: return large
            }
        }
    }

    // MARK: Items

    private struct Item: Identifiable {
        let id: String
        let title: String
        let family: WidgetFamily
        let sky: Bool
        let content: AnyView

        init<V: View>(_ title: String, _ family: WidgetFamily, sky: Bool = false, @ViewBuilder content: () -> V) {
            id = "\(title)|\(family)|\(sky)"
            self.title = title
            self.family = family
            self.sky = sky
            self.content = AnyView(content())
        }
    }

    private var isAccessory: (WidgetFamily) -> Bool {
        { [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains($0) }
    }

    private var items: [Item] {
        let entry = entry
        switch page {
        case "glance":
            return [
                Item("Prayer Glance, medium", .systemMedium) { PrayerGradientEntryView(entry: entry, showsSky: false) },
                Item("Prayer Glance Sky, medium", .systemMedium, sky: true) { PrayerGradientEntryView(entry: entry) },
                Item("Current Prayer, medium", .systemMedium) { NextPrayerBoardView(entry: entry) },
                Item("Current Prayer Sky, medium", .systemMedium, sky: true) { NextPrayerBoardView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
            ]
        case "solar":
            return [
                Item("Solar Arc, medium", .systemMedium) { SolarArcEntryView(entry: entry) },
                Item("Solar Arc Sky, medium", .systemMedium, sky: true) { SolarArcEntryView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
                Item("Moon Phase, medium", .systemMedium) { MoonEntryView(entry: entry) },
                Item("Moon Phase Sky, medium", .systemMedium, sky: true) { MoonEntryView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
            ]
        case "day":
            return [
                Item("Prayer Day, medium", .systemMedium) { PrayerDayView(entry: entry) },
                Item("Prayer Day Sky, medium", .systemMedium, sky: true) { PrayerDayView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
                Item("Prayer Split, medium", .systemMedium) { Prayers2EntryView(entry: entry) },
                Item("Prayer Split Sky, medium", .systemMedium, sky: true) { Prayers2EntryView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
            ]
        case "grid":
            return [
                Item("Prayer Grid, medium", .systemMedium) { PrayersEntryView(entry: entry) },
                Item("Prayer Grid Sky, medium", .systemMedium, sky: true) { PrayersEntryView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
                Item("Prayer Countdown, medium", .systemMedium) { CountdownEntryView(entry: entry) },
                Item("Fasting Countdown, medium", .systemMedium) { FastingCountdownView(entry: entry) },
            ]
        case "tiles":
            return [
                Item("Prayer Tiles, medium", .systemMedium) { PrayerTilesEntryView(entry: entry) },
                Item("Prayer Tiles Sky, medium", .systemMedium, sky: true) { PrayerTilesEntryView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
                Item("Prayer Grid, medium", .systemMedium) { PrayersEntryView(entry: entry) },
                Item("Prayer Grid Sky, medium", .systemMedium, sky: true) { PrayersEntryView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
            ]
        case "large":
            return [
                Item("Prayer Grid, large", .systemLarge) { PrayersEntryView(entry: entry) },
                Item("Day & Night, large", .systemLarge) { SolarMoonBoardEntryView(entry: entry) },
            ]
        case "largesky":
            return [
                Item("Prayer Grid Sky, large", .systemLarge, sky: true) { PrayersEntryView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
                Item("Day & Night Sky, large", .systemLarge, sky: true) { SolarMoonBoardEntryView(entry: entry, skyStyle: true).modifier(PrayerSkyChrome(entry: entry)) },
            ]
        case "small":
            return [
                Item("Prayer Glance", .systemSmall) { PrayerGradientEntryView(entry: entry, showsSky: false) },
                Item("Prayer Glance Sky", .systemSmall, sky: true) { PrayerGradientEntryView(entry: entry) },
                Item("Prayer Countdown", .systemSmall) { CountdownEntryView(entry: entry) },
                Item("Simple Countdown", .systemSmall) { SimpleEntryView(entry: entry) },
                Item("Prayer Ring", .systemSmall) { PrayerRingSmallView(entry: entry) },
                Item("Prayer Ring Sky", .systemSmall, sky: true) { PrayerRingSmallView(entry: entry, skyStyle: true) },
                Item("Prayer List", .systemSmall) { PrayerListSmallView(entry: entry) },
                Item("Moon Phase", .systemSmall) { MoonEntryView(entry: entry) },
            ]
        case "lock":
            return [
                Item("Prayer Ring", .accessoryRectangular) { PrayerRingLockView(entry: entry) },
                Item("Current & Next Prayer", .accessoryRectangular) { LockScreen2EntryView(entry: entry) },
                Item("Current & Next Prayer, traveling", .accessoryRectangular) { LockScreen2EntryView(entry: travelingPair) },
                Item("Current & Next Times", .accessoryRectangular) { CurrentNextTimesEntryView(entry: entry) },
                Item("Current & Next Times, traveling", .accessoryRectangular) { CurrentNextTimesEntryView(entry: travelingPair) },
                Item("Current Prayer Progress", .accessoryRectangular) { NextPrayerProgressView(entry: entry) },
                Item("Prayer Wave", .accessoryRectangular) { PrayerWaveView(entry: entry) },
                Item("Prayer Row", .accessoryRectangular) { PrayerRowLockView(entry: entry) },
                Item("First 3 Prayer Times", .accessoryRectangular) { LockScreen3EntryView(entry: entry) },
                Item("Last 3 Prayer Times", .accessoryRectangular) { LockScreen4EntryView(entry: entry) },
                Item("Current Prayer Time", .accessoryCircular) { LockScreen1EntryView(entry: entry) },
                Item("Prayer Progress Ring", .accessoryCircular) { PrayerProgressRingView(entry: entry) },
                Item("Current Prayer Countdown", .accessoryCircular) { PrayerCountdownCircularView(entry: entry) },
            ]
        case "round":
            return roundItems
        case "ring":
            return ringItems
        case "ringoptions":
            return ringOptionItems
        case "tracker":
            return [
                Item("Prayer Tracker", .systemSmall) { PrayerTrackerSmallView(entry: entry) },
                Item("Prayer Tracker, medium", .systemMedium) { PrayerTrackerMediumView(entry: entry) },
                Item("Prayer Tracker", .accessoryRectangular) { PrayerTrackerLockView(entry: entry) },
                Item("Prayer Tracker", .accessoryCircular) { PrayerTrackerLockView(entry: entry) },
            ]
        case "dates":
            return [
                Item("Hijri Date, rectangular", .accessoryRectangular) { HijriDateLockView(entry: entry, language: .english) },
                Item("Hijri Date (Arabic), rectangular", .accessoryRectangular) { HijriDateLockView(entry: entry, language: .arabic) },
                Item("Hijri Date, circular", .accessoryCircular) { HijriDateLockView(entry: entry, language: .english) },
                Item("Hijri Date (Arabic), circular", .accessoryCircular) { HijriDateLockView(entry: entry, language: .arabic) },
                Item("Hijri Date, inline", .accessoryInline) { HijriDateLockView(entry: entry, language: .english) },
                Item("Hijri Date (Arabic), inline", .accessoryInline) { HijriDateLockView(entry: entry, language: .arabic) },
                Item("Hijri & Gregorian, rectangular", .accessoryRectangular) { DualCalendarLockView(entry: entry) },
                Item("Next Prayer & Date, rectangular", .accessoryRectangular) { NextPrayerDateLockView(entry: entry) },
                Item("Next Prayer & Date, inline", .accessoryInline) { NextPrayerDateLockView(entry: entry) },
            ]
        default:
            return []
        }
    }

    // MARK: The Prayer Ring through a day

    /// `entry` as it would stand `minutes` before `next` comes in, `current` having come in `window`
    /// minutes before that. Both prayers are moved so that the moment is NOW: the countdown beside
    /// the ring ticks from the real clock here, and has to agree with the ring.
    private func ringEntry(current: Prayer, next: Prayer, window: Double, minutesLeft: Double) -> PrayersEntry {
        func moved(_ prayer: Prayer, to time: Date) -> Prayer {
            Prayer(nameArabic: prayer.nameArabic, nameTransliteration: prayer.nameTransliteration,
                   nameEnglish: prayer.nameEnglish, time: time, image: prayer.image, rakah: prayer.rakah,
                   sunnahBefore: prayer.sunnahBefore, sunnahAfter: prayer.sunnahAfter,
                   nameCustom: prayer.nameCustom, sunnahNote: prayer.sunnahNote)
        }
        let now = Date()
        let comes = now.addingTimeInterval(minutesLeft * 60)
        return PrayersEntry(
            date: now,
            accentColor: entry.accentColor,
            currentCity: entry.currentCity,
            prayers: entry.prayers,
            fullPrayers: entry.fullPrayers,
            currentPrayer: moved(current, to: comes.addingTimeInterval(-window * 60)),
            nextPrayer: moved(next, to: comes),
            hijriOffset: entry.hijriOffset,
            switchHijriDateAtMaghrib: entry.switchHijriDateAtMaghrib,
            skyPeriod: entry.skyPeriod,
            skyColors: entry.skyColors,
            weather: entry.weather
        )
    }

    /// A Prayer Ring sample with every word of it chosen: the next prayer by name, the clock time it
    /// comes in at (the countdown is then however long that is from now, which is how the long and the
    /// short countdowns both get looked at), how full the ring is, and the city. `entry.prayers` cannot
    /// give these: it is whatever today and this simulator's place happen to hold.
    private func ringSample(_ name: String, arabic: String, image: String, hour: Int, minute: Int,
                            elapsed: Double, city: String) -> PrayersEntry {
        let now = Date()
        let calendar = Calendar.current
        var comes = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now) ?? now
        if comes <= now.addingTimeInterval(60) { comes = calendar.date(byAdding: .day, value: 1, to: comes) ?? comes }
        let left = comes.timeIntervalSince(now)
        let window = left / max(1 - elapsed, 0.02)
        func prayer(_ name: String, _ arabic: String, _ image: String, _ time: Date) -> Prayer {
            Prayer(nameArabic: arabic, nameTransliteration: name, nameEnglish: name, time: time,
                   image: image, rakah: "", sunnahBefore: "", sunnahAfter: "")
        }
        return PrayersEntry(
            date: now,
            accentColor: entry.accentColor,
            currentCity: city,
            prayers: entry.prayers,
            fullPrayers: entry.fullPrayers,
            currentPrayer: prayer("Isha", "العِشَاء", "moon", comes.addingTimeInterval(-window)),
            nextPrayer: prayer(name, arabic, image, comes),
            hijriOffset: entry.hijriOffset,
            switchHijriDateAtMaghrib: entry.switchHijriDateAtMaghrib,
            skyPeriod: entry.skyPeriod,
            skyColors: entry.skyColors,
            weather: entry.weather
        )
    }

    /// What the Prayer Ring has to hold: the shortest and the longest of each of its four parts. The
    /// widest clock (12:45), a traveler's combined name, a countdown past ten hours, and cities from
    /// five letters to one that no lock screen line holds whole.
    private var ringSamples: [(title: String, entry: PrayersEntry)] {
        [
            ("Asr, short city", ringSample("Asr", arabic: "العَصر", image: "sun.min", hour: 15, minute: 45, elapsed: 0.2, city: "Mecca")),
            ("Maghrib, long city", ringSample("Maghrib", arabic: "المَغرِب", image: "sunset", hour: 17, minute: 45, elapsed: 0.85, city: "Rancho Santa Margarita, CA")),
            ("Dhuhr, widest clock", ringSample("Dhuhr", arabic: "الظُّهر", image: "sun.max", hour: 12, minute: 45, elapsed: 0.5, city: "Irvine, CA")),
            ("Fajr", ringSample("Fajr", arabic: "الفَجر", image: NewerSymbol.named("sun.horizon"), hour: 5, minute: 12, elapsed: 0.65, city: "San Francisco, CA")),
            ("Traveling, combined", ringSample("Maghrib/Isha", arabic: "المَغرِب/العِشَاء", image: "sunset", hour: 18, minute: 30, elapsed: 0.4, city: "Thiruvananthapuram, India")),
            ("Shurooq, no city", ringSample("Shurooq", arabic: "الشُّرُوق", image: "sunrise", hour: 6, minute: 38, elapsed: 0.95, city: "")),
        ]
    }

    /// `-widgetGallery round`: the round Current Prayer Time with every name it has to hold.
    private var roundItems: [Item] {
        let names = [
            ("Fajr", NewerSymbol.named("sun.horizon"), 5, 12), ("Shurooq", "sunrise", 6, 38), ("Duhaa", "sun.max", 9, 45),
            ("Dhuhr", "sun.max", 12, 45), ("Jumuah", "sun.max.fill", 12, 45), ("Asr", "sun.min", 15, 45),
            ("Maghrib", "sunset", 17, 45), ("Isha", "moon", 19, 25), ("Islamic Midnight", "moon.stars", 23, 57),
            ("Last Third", "moon.zzz", 1, 38), ("Dhuhr/Asr", "sun.max", 12, 45), ("Maghrib/Isha", "sunset", 17, 45),
        ]
        return names.map { name, image, hour, minute in
            let time = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
            let prayer = Prayer(nameArabic: name, nameTransliteration: name, nameEnglish: name, time: time,
                                image: image, rakah: "", sunnahBefore: "", sunnahAfter: "")
            let sample = PrayersEntry(
                date: Date(), accentColor: entry.accentColor, currentCity: entry.currentCity,
                prayers: entry.prayers.isEmpty ? [prayer] : entry.prayers, fullPrayers: entry.fullPrayers,
                currentPrayer: prayer, nextPrayer: entry.nextPrayer, hijriOffset: entry.hijriOffset,
                switchHijriDateAtMaghrib: entry.switchHijriDateAtMaghrib, skyPeriod: entry.skyPeriod,
                skyColors: entry.skyColors, weather: entry.weather)
            return Item(name, .accessoryCircular) { LockScreen1EntryView(entry: sample) }
        }
    }

    /// `-widgetGallery ring`: the Prayer Ring lock widget over `ringSamples`, then the two home screen
    /// ones five hours and half an hour before a prayer (the ring fills as the prayer nears).
    private var ringItems: [Item] {
        var items = ringSamples.map { sample in
            Item(sample.title, .accessoryRectangular) { PrayerRingLockView(entry: sample.entry) }
        }
        let day = entry.prayers.sorted { $0.time < $1.time }
        if day.count >= 2, let first = day.first, let last = day.last {
            let night = ringEntry(current: last, next: first, window: 600, minutesLeft: 300)
            let soon = ringEntry(current: last, next: first, window: 600, minutesLeft: 30)
            items.append(Item("5 hours away", .systemSmall) { PrayerRingSmallView(entry: night) })
            items.append(Item("30 minutes away", .systemSmall, sky: true) { PrayerRingSmallView(entry: soon, skyStyle: true) })
        }
        return items
    }

    /// `-widgetGallery ringoptions`: each sample in the arrangement the widget ships (the city across
    /// the bottom) beside the other one built on 2026-11-29 (three lines beside the ring), for Abu to
    /// choose between. Delete this page and `PrayerRingLockColumnView` once he has.
    private var ringOptionItems: [Item] {
        ringSamples.flatMap { sample in
            [
                Item("A · \(sample.title)", .accessoryRectangular) { PrayerRingLockView(entry: sample.entry) },
                Item("B · \(sample.title)", .accessoryRectangular) { PrayerRingLockColumnView(entry: sample.entry) },
            ]
        }
    }

    // MARK: Current & Next, a traveler's pair

    /// The Current & Next widget's widest case: a traveler's combined prayers, the next one 95 minutes
    /// away. (Its four other renditions, the `nextoptions` page, were dropped once Abu chose, 2026-12-09.)
    private var travelingPair: PrayersEntry {
        pairSample(current: ("Dhuhr/Asr", "sun.max"), next: ("Maghrib/Isha", "sunset"), window: 300, minutesLeft: 95)
    }

    /// `entry` with its current and next prayer renamed and moved so that the next one comes in
    /// `minutesLeft` from now, `window` minutes after the current one: a traveler's combined names
    /// are the longest the lock widget has to hold.
    private func pairSample(current: (name: String, image: String), next: (name: String, image: String),
                            window: Double, minutesLeft: Double) -> PrayersEntry {
        let now = Date()
        let comes = now.addingTimeInterval(minutesLeft * 60)
        func prayer(_ name: String, _ image: String, _ time: Date) -> Prayer {
            Prayer(nameArabic: name, nameTransliteration: name, nameEnglish: name, time: time,
                   image: image, rakah: "", sunnahBefore: "", sunnahAfter: "")
        }
        return PrayersEntry(
            date: now,
            accentColor: entry.accentColor,
            currentCity: entry.currentCity,
            prayers: entry.prayers,
            fullPrayers: entry.fullPrayers,
            currentPrayer: prayer(current.name, current.image, comes.addingTimeInterval(-window * 60)),
            nextPrayer: prayer(next.name, next.image, comes),
            hijriOffset: entry.hijriOffset,
            switchHijriDateAtMaghrib: entry.switchHijriDateAtMaghrib,
            skyPeriod: entry.skyPeriod,
            skyColors: entry.skyColors,
            weather: entry.weather
        )
    }

    // MARK: The lock screen's date line

    /// The row a person actually reads: iOS's own short date ("Thu 19"), its gap, then the inline slot,
    /// in the line's font and width, white on black. The inline cards show the slot alone at the
    /// family's size; an inline widget is never seen that way on a lock screen. Measured off a 17 Pro
    /// lock screen (2026-11-23): the line is about 350pt wide, its font about 20pt semibold, and the
    /// gap before the slot about 10pt.
    private var lockScreenLines: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Lock screen date line")
                .font(.caption2)
                .foregroundColor(.secondary)

            lockScreenLine("Hijri Date") { HijriDateLockView(entry: entry, language: .english) }
            lockScreenLine("Hijri Date (Arabic)") { HijriDateLockView(entry: entry, language: .arabic) }
        }
    }

    private func lockScreenLine<V: View>(_ title: String, @ViewBuilder slot: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)

            HStack(spacing: 10) {
                Text(Self.lockScreenShortDate.string(from: entry.date))
                slot()
                    .environment(\.previewWidgetFamily, .accessoryInline)
            }
            .font(.system(size: 20, weight: .semibold))
            .lineLimit(1)
            .foregroundColor(.white)
            .frame(width: min(350, Self.screenWidth - 52), height: 40)
            .padding(.horizontal, 10)
            .background(Color.black, in: Capsule())
            .environment(\.colorScheme, .dark)
        }
    }

    /// "Thu 19": the date iOS keeps on the line when an inline widget sits beside it.
    private static let lockScreenShortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.setLocalizedDateFormatFromTemplate("EEEd")
        return formatter
    }()

    /// Items packed into rows by their widths, so the small and lock-screen tiles sit side by side.
    private var rows: [[Item]] {
        let available = Self.screenWidth - 32
        var rows: [[Item]] = []
        var row: [Item] = []
        var used: CGFloat = 0
        for item in items {
            let width = sizes.size(for: item.family).width
            if !row.isEmpty, used + 12 + width > available {
                rows.append(row)
                row = []
                used = 0
            }
            used += row.isEmpty ? width : 12 + width
            row.append(item)
        }
        if !row.isEmpty { rows.append(row) }
        return rows
    }

    // MARK: Cards

    private func card(_ item: Item) -> some View {
        let size = sizes.size(for: item.family)
        let accessory = isAccessory(item.family)
        return VStack(alignment: .leading, spacing: 4) {
            Text(item.title)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .frame(width: size.width, alignment: .leading)

            item.content
                .environment(\.previewWidgetFamily, item.family)
                .appFontDesign()
                .padding(padding(for: item.family))
                .frame(width: size.width, height: size.height)
                // The lock screen draws its widgets white on the wallpaper; a dark scheme on a black
                // card is the nearest still stand-in for that vibrant treatment.
                .environment(\.colorScheme, accessory ? .dark : colorScheme)
                .background(background(for: item))
                .clipShape(shape(for: item.family))
        }
    }

    private func padding(for family: WidgetFamily) -> CGFloat {
        switch family {
        case .accessoryInline: return 0
        case .accessoryCircular, .accessoryRectangular: return 6
        default: return 16
        }
    }

    @ViewBuilder
    private func background(for item: Item) -> some View {
        if isAccessory(item.family) {
            Color.black
        } else if item.sky {
            PrayerSkyBackground.fill(colors: entry.skyColors,
                                     starOpacity: SkyStars.opacity(forPeriod: entry.skyPeriod) * (entry.weather?.look.starFactor ?? 1),
                                     twinkleTime: entry.date.timeIntervalSinceReferenceDate,
                                     weather: entry.weather)
        } else {
            Color(uiColor: .secondarySystemGroupedBackground)
        }
    }

    private func shape(for family: WidgetFamily) -> RoundedRectangle {
        switch family {
        case .accessoryCircular: return RoundedRectangle(cornerRadius: 38, style: .continuous)
        case .accessoryRectangular, .accessoryInline: return RoundedRectangle(cornerRadius: 13, style: .continuous)
        default: return RoundedRectangle(cornerRadius: 22, style: .continuous)
        }
    }
}
#if HAS_WEATHER
/// The Prayer Ring lock widget's OTHER arrangement (2026-11-29), for the `ringoptions` page only: the
/// ring a little larger with the time inside it, and three lines beside it, the city the third. It is
/// the reference photo's shape with the sizes put right, and what it cannot do is hold a long city:
/// the column is about 94 pt, so "Rancho Santa Margarita, CA" loses its region and then its ending.
/// The widget ships `PrayerRingLockView`; delete this once Abu has chosen.
@available(iOS 16.0, *)
private struct PrayerRingLockColumnView: View {
    var entry: PrayersEntry

    var body: some View {
        if let current = entry.currentPrayer, let next = entry.nextPrayer, current.time < next.time {
            HStack(spacing: 8) {
                PrayerWindowRing(current: current, next: next, entryDate: entry.date, diameter: 46, clock: next.time)

                VStack(alignment: .leading, spacing: 0) {
                    Text(next.shortDisplayName.localizedDisplay)
                        .font(.system(size: 16, weight: .semibold))
                        .minimumScaleFactor(0.7)

                    PrayerRingTimer(entry: entry, next: next)
                        .font(.system(size: 15, weight: .medium).monospacedDigit())

                    if !entry.currentCity.isEmpty {
                        WidgetCityText(city: entry.currentCity)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

/// "-weatherGallery": every `-fakeWeather` preset over every prayer's sky, drawn with the widgets' own
/// sky fill (gradient, stars, the weather overlay, the scrim), rendered offscreen to one PNG in the app's
/// Documents folder (the path is printed as "WEATHER GALLERY"). A review sheet for the weather's look
/// (Abu, 2026-10-11: "can I see a preview of what they all look like?"), with no tapping or scrolling.
enum WeatherGalleryExport {
    static let presets = ["clear", "partly", "cloudy", "overcast", "rain", "storm", "snow", "fog", "hot"]
    static let periods = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]

    @MainActor
    static func runIfRequested() async {
        guard ProcessInfo.processInfo.arguments.contains("-weatherGallery") else { return }
        guard #available(iOS 16.0, *) else { return }
        await AppReveal.waitUntilRevealed()
        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 2
        guard let data = renderer.uiImage?.pngData(),
              let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            print("WEATHER GALLERY failed")
            return
        }
        let url = folder.appendingPathComponent("weather-gallery.png")
        try? data.write(to: url)
        print("WEATHER GALLERY \(url.path)")
    }

    @MainActor
    private static var sheet: some View {
        let settings = Settings.shared
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("").frame(width: 90)
                ForEach(periods, id: \.self) { period in
                    Text(period).font(.headline).frame(width: 240)
                }
            }
            ForEach(presets, id: \.self) { preset in
                HStack(spacing: 8) {
                    Text(preset.capitalized).font(.headline).frame(width: 90, alignment: .leading)
                    ForEach(periods, id: \.self) { period in
                        tile(preset: preset, period: period, settings: settings)
                    }
                }
            }
        }
        .padding(16)
        .background(Color.white)
        .foregroundColor(.black)
        .environment(\.colorScheme, .light)
    }

    @MainActor
    private static func tile(preset: String, period: String, settings: Settings) -> some View {
        var weather = SkyWeather.fake(preset: preset, celsius: nil, latitude: 0, longitude: 0)
        weather?.isDaylight = SkyStars.opacity(forPeriod: period) < 0.5
        let stars = SkyStars.opacity(forPeriod: period) * (weather?.look.starFactor ?? 1)
        return PrayerSkyBackground.fill(colors: settings.skyGradientColors(forPrayer: period, weather: weather),
                                        starOpacity: stars, weather: weather)
            .frame(width: 240, height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
#endif
#endif
