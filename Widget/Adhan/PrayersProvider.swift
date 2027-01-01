import SwiftUI
import WidgetKit

enum AdhanWidgetDateFormatting {
    static let hijriCalendar: Calendar = {
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.locale = Locale(identifier: "ar")
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    /// The locale of the Latin-script Hijri line: English in English and beside an Arabic-script interface
    /// (where the Latin tile is the explicit English one), the interface's own in every other language,
    /// whose formatters write their own month names ("24 Rabiulawal 1448 H", "24 rabia al awal 1448 AH").
    static var latinLocale: Locale {
        AppLanguage.isEnglish || AppLanguage.isArabicScript ? Locale(identifier: "en") : .current
    }

    static let mediumHijriFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = hijriCalendar
        formatter.dateStyle = .medium
        formatter.locale = latinLocale
        formatter.useMarkedHijriMonths()
        return formatter
    }()

    /// "Rabīʿ I 24, 1448 AH": the full style minus its weekday, which `hijriDate(for:style:)` adds itself.
    static let longHijriFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = hijriCalendar
        formatter.dateStyle = .long
        formatter.locale = latinLocale
        formatter.useMarkedHijriMonths()
        return formatter
    }()

    /// The moment the Hijri WEEKDAY is read for: `entry.date`, pushed a day forward once Maghrib has
    /// passed when the switch-at-Maghrib setting is on (the Islamic day begins at sunset, and so does
    /// its weekday name: after Maghrib on Saturday it is the night of Sunday).
    static func hijriWeekdayDate(for entry: PrayersEntry) -> Date {
        // entry.date, never Date(): WidgetKit archives entry views when the timeline is built, so Date()
        // here is the build time - wrong for every pre-built future entry. entry.date is the moment the
        // entry is actually on screen.
        let now = entry.date
        guard entry.switchHijriDateAtMaghrib,
              let maghrib = entry.fullPrayers.first(where: { $0.nameTransliteration == "Maghrib" })?.time,
              now >= maghrib else { return now }
        return Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
    }

    /// The Hijri day the entry is showing, as a date: the weekday date plus the user's day adjustment.
    /// The adjustment moves the day of the MONTH (the sighting was a day off from Umm al-Qura), never
    /// the day of the week, which is why the weekday is read from the date above and everything else
    /// from this one. Every Hijri string the widgets show comes from these two, so a caption on a
    /// home-screen widget and the lock-screen date widgets can never disagree on the day.
    static func hijriReferenceDate(for entry: PrayersEntry) -> Date {
        let date = hijriWeekdayDate(for: entry)
        return hijriCalendar.date(byAdding: .day, value: entry.hijriOffset, to: date) ?? date
    }

    /// `.medium`: "Rab. I 24, 1448 AH". `.full`: "Sunday, Rabīʿ I 24, 1448 AH", composed rather than
    /// formatted in one go, so the weekday is the weekday date's and the rest the adjusted date's (a
    /// single formatter printed the adjusted date's weekday, a day off under any adjustment).
    ///
    /// In the language the interface is showing (`Language.interface`): an Arabic interface writes the
    /// captions the Arabic lock-screen tile does, "٢٤ ربيع الأول ١٤٤٨ هـ" and "الأحد، ٢٤ ربيع الأول ١٤٤٨ هـ",
    /// where they were English beside Arabic prayer names.
    static func hijriDate(for entry: PrayersEntry, style: DateFormatter.Style) -> String {
        if Language.interface == .arabic {
            let parts = hijriParts(for: entry, language: .arabic)
            // The interface's digits (Western on an `ar_US` or `ur_PK` phone), as the prayer times beside it
            // have; the explicit Arabic Hijri tiles keep Arabic-Indic.
            return (style == .full ? "\(parts.weekday)، \(parts.dayMonthYear)" : parts.dayMonthYear).localizedDigits
        }
        let date = hijriReferenceDate(for: entry)
        guard style == .full else { return mediumHijriFormatter.string(from: date) }
        let weekday = latinWeekdayFormatter.string(from: hijriWeekdayDate(for: entry))
        return "\(weekday), \(longHijriFormatter.string(from: date))"
    }

    // MARK: The lock-screen date widgets' pieces

    /// The language a date widget writes in. Arabic is a widget of its own per layout rather than a
    /// setting: a lock-screen widget can't be configured without an App Intent, and separate kinds put
    /// both in the gallery at once.
    enum Language {
        case english
        case arabic

        /// The language the interface is showing (`AppLanguage`, which reads the widget extension's own
        /// bundle, so it follows the app's language choice): for everything but the Hijri-alone tiles,
        /// whose English and Arabic kinds are explicit.
        static var interface: Language { AppLanguage.isArabicScript ? .arabic : .english }
    }

    /// One Hijri date broken into the pieces the lock-screen date widgets set separately: a circular
    /// shows the day number under the month, a rectangular stacks weekday, day-and-month and year.
    ///
    /// The English month names are the app's own (`hijriMonths`: "Rabīʿ al-Awwal"), the spelling the Hijri
    /// Calendar page uses, not CLDR's "Rabiʻ I". The Arabic ones are the formatter's plain unvowelled
    /// names ("ربيع الأول"), as the Adhan tab's Hijri row shows them: the shared table's vowelled forms
    /// blur at lock-screen sizes. Digits are Arabic-Indic in Arabic, and the year carries its era mark
    /// ("1448 AH" / "١٤٤٨ هـ").
    struct HijriDateParts {
        let language: Language
        let weekday: String
        let day: String
        let month: String
        /// The month as the circular tile names it: "Jumādā II" for "Jumādā al-Ākhirah", where the full
        /// name only fit the circle at about 5pt. English numbers the paired months the way Apple's own
        /// Hijri calendar does (`HijriMonth.englishDateNames`), in the app's spelling otherwise; the rest are short already. Other languages keep `month`.
        let shortMonth: String
        let year: String
        /// The year without its era ("1448" / "١٤٤٨"), for a line too tight for "AH".
        let yearNumber: String

        /// "23 Rabi al-Awwal" / "٢٣ ربيع الأول"
        var dayMonth: String { "\(day) \(month)" }
        /// "23 Rabi al-Awwal 1448 AH" / "٢٣ ربيع الأول ١٤٤٨ هـ"
        var dayMonthYear: String { "\(dayMonth) \(year)" }
        /// "23 Rabi I 1448 AH": `dayMonthYear` with the short month, for a line too narrow for the full one.
        var shortDayMonthYear: String { "\(day) \(shortMonth) \(year)" }
        /// "Saturday, 23 Rabi al-Awwal" / "السبت، ٢٣ ربيع الأول": the inline family's text, which
        /// replaces the lock screen's own date line and so mirrors its shape (weekday, day, month).
        var weekdayDayMonth: String {
            language == .arabic ? "\(weekday)، \(dayMonth)" : "\(weekday), \(dayMonth)"
        }
    }

    private static func hijriFormatter(locale: String, format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = hijriCalendar
        formatter.locale = Locale(identifier: locale)
        formatter.dateFormat = format
        return formatter
    }

    private static let latinWeekdayFormatter: DateFormatter = {
        let formatter = hijriFormatter(locale: "en", format: "EEEE")
        formatter.locale = latinLocale
        return formatter
    }()
    /// Outside English: the locale's month name and its year with era ("1448 H", "Hicri 1448").
    private static let latinMonthFormatter: DateFormatter = {
        let formatter = hijriFormatter(locale: "en", format: "MMMM")
        formatter.locale = latinLocale
        return formatter
    }()
    private static let latinYearFormatter: DateFormatter = {
        let formatter = hijriFormatter(locale: "en", format: "y")
        formatter.locale = latinLocale
        formatter.setLocalizedDateFormatFromTemplate("yG")
        return formatter
    }()
    private static let arabicWeekdayFormatter = hijriFormatter(locale: "ar", format: "EEEE")
    private static let arabicMonthFormatter = hijriFormatter(locale: "ar", format: "MMMM")

    static func hijriParts(for entry: PrayersEntry, language: Language) -> HijriDateParts {
        let date = hijriReferenceDate(for: entry)
        let weekdayDate = hijriWeekdayDate(for: entry)
        let components = hijriCalendar.dateComponents([.day, .month, .year], from: date)
        let day = components.day ?? 1
        let month = components.month ?? 1
        let year = components.year ?? 1

        switch language {
        case .english:
            let isEnglish = latinLocale.identifier == "en"
            // English keeps the app's own spellings ("Rabīʿ al-Awwal"); another language its formatter's.
            let monthName = isEnglish ? hijriMonths.first { $0.number == month }?.english.englishDisplay ?? ""
                : latinMonthFormatter.string(from: date)
            return HijriDateParts(
                language: .english,
                weekday: latinWeekdayFormatter.string(from: weekdayDate),
                day: isEnglish ? String(day) : String(day).localizedDigits,
                month: monthName,
                // The paired months, numbered (see `HijriDateParts.shortMonth`).
                shortMonth: isEnglish && (3...6).contains(month) ? HijriMonth.englishDateNames[month - 1] : monthName,
                year: latinLocale.identifier == "en" ? "\(year) AH" : latinYearFormatter.string(from: date),
                yearNumber: isEnglish ? String(year) : String(year).localizedDigits
            )
        case .arabic:
            return HijriDateParts(
                language: .arabic,
                weekday: arabicWeekdayFormatter.string(from: weekdayDate),
                day: arabicNumberString(from: day),
                month: arabicMonthFormatter.string(from: date),
                shortMonth: arabicMonthFormatter.string(from: date),
                year: "\(arabicNumberString(from: year)) هـ",
                yearNumber: arabicNumberString(from: year)
            )
        }
    }

    // MARK: Gregorian dates and clock times, in the device's own locale (as the app shows them)

    /// "Saturday": the weekday the clock is on. Always from `entry.date`, the civil date - the Hijri day
    /// may already have turned at Maghrib, the clock's has not.
    static let gregorianWeekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        // Gregorian named, not inherited: a device on the Islamic calendar printed a second Hijri date.
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.setLocalizedDateFormatFromTemplate("EEEE")
        return formatter
    }()

    /// "September 5, 2026" (the weekday sits on the line above it).
    static let gregorianLongFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateStyle = .long
        return formatter
    }()

}

struct PrayersProvider: TimelineProvider {
    private static let store = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)
    private var store: UserDefaults? { Self.store }
    private let settings = Settings.shared

    // MARK: Per-process memo
    //
    // Every Adhan kind (`Settings.AdhanWidgetKind`, 39 on iOS; 2 on the watch) has its own provider, and after a reload WidgetKit
    // asks each placed one for a timeline in one burst - each of which re-seeded Settings from the App
    // Group, re-ran the prayer computation and rebuilt the boundary timeline. The inputs are the same
    // for all of them, so the first build is cached and the rest return it. Keyed on every App Group
    // value the build reads, plus a short validity window so an extension process that outlives one
    // burst rebuilds against the current time.
    private struct Inputs: Hashable {
        var prayersData: Data?
        var location: Data?
        var accent: String?
        var customHex: String?
        var travelingMode: Bool
        var hanafiMadhab: Bool
        var prayerCalculation: String?
        var hijriOffset: Int
        var switchHijriDateAtMaghrib: Bool
        var offsets: [Int]
        var customAngles: [Double?]
        var skyGradients: String?
        var showSkyScene: Bool
        // Read only in `Settings.init` before 2026-09-28, so a reused process kept the old rule and
        // names; and the traveling "View Full Prayers" flag was never mirrored at all (P10, P11).
        var highLatitudeRule: String?
        var customPrayerNames: [String: String]
        var prayerNameMarks: Bool
        var travelingShowFullPrayers: Bool
        var widgetOptionalPrayers: [String]
        // The sky's weather (SkyWeather.swift): the app's cached reading and its switch.
        var weather: Data?
        var showsWeather: Bool
        // The flight being followed, if any (FlightMode.swift): its list replaces the ground's.
        var flight: Data?
    }
    private static var memo: (inputs: Inputs, builtAt: Date, entries: [PrayersEntry])?
    private static let memoMaxAge: TimeInterval = 5 * 60

    private func currentInputs() -> Inputs {
        Inputs(
            prayersData: store?.data(forKey: "prayersData"),
            location: store?.data(forKey: "currentLocation"),
            accent: store?.string(forKey: "accentColor"),
            customHex: store?.string(forKey: "customAccentColorHex"),
            travelingMode: store?.bool(forKey: "travelingMode") ?? false,
            hanafiMadhab: store?.bool(forKey: "hanafiMadhab") ?? false,
            prayerCalculation: store?.string(forKey: "prayerCalculation"),
            hijriOffset: store?.integer(forKey: "hijriOffset") ?? 0,
            switchHijriDateAtMaghrib: store?.bool(forKey: "switchHijriDateAtMaghrib") ?? false,
            offsets: Settings.prayerOffsetKeys.map { store?.integer(forKey: $0) ?? 0 },
            customAngles: ["customFajrAngle", "customIshaAngle"].map { store?.object(forKey: $0) as? Double },
            skyGradients: store?.string(forKey: "skyGradients"),
            showSkyScene: store?.object(forKey: "showSkyScene") as? Bool ?? true,
            highLatitudeRule: store?.string(forKey: "highLatitudeRule"),
            customPrayerNames: (store?.dictionary(forKey: "customPrayerNames") as? [String: String]) ?? [:],
            prayerNameMarks: store?.bool(forKey: "prayerNameMarks") ?? false,
            travelingShowFullPrayers: store?.bool(forKey: "travelingShowFullPrayers") ?? false,
            widgetOptionalPrayers: store?.stringArray(forKey: Settings.widgetOptionalPrayersKey) ?? [],
            weather: store?.data(forKey: SkyWeather.storageKey),
            showsWeather: store?.bool(forKey: "skyShowsWeather") ?? false,
            flight: flightPlanData()
        )
    }

    /// The app's last Apple Weather reading, while its switch is on and it is fresh. A widget never
    /// asks Apple itself: the app's half-hourly fetch (and its background location wakes) keep this
    /// current, which is what keeps the family inside the free allowance.
    private func cachedWeather() -> SkyWeather? {
        #if HAS_WEATHER
        guard store?.bool(forKey: "skyShowsWeather") == true,
              let reading = SkyWeather.freshCached(in: store) else { return nil }
        // Another place's reading is no reading (`SkyWeatherStore.freshWeather`): a widget named the
        // new city over the last city's temperature and rain (2026-12-25).
        if let place = Settings.shared.currentLocation, place.latitude != 1000, place.longitude != 1000,
           !reading.describes(latitude: place.latitude, longitude: place.longitude) {
            return nil
        }
        return reading
        #else
        return nil
        #endif
    }

    /// The flight Flight Mode is following (iOS: the watch has no Flight Mode), as the app
    /// mirrored it into the App Group.
    private func flightPlanData() -> Data? {
        #if os(iOS)
        return FlightWidgetFeed.planData(in: store)
        #else
        return nil
        #endif
    }

    /// An entry as a passenger needs it: while a flight is in the air (and after it lands, until
    /// the app has heard where the phone is), the list, the current and next prayer and the place
    /// are the flight's own (`FlightTimeline.widgetDay`), exactly as the app's board has them. The
    /// ground's entry is returned untouched before takeoff and when no flight is on.
    private func inFlight(_ entry: PrayersEntry, timeline: Any?) -> PrayersEntry {
        #if os(iOS)
        guard let timeline = timeline as? FlightTimeline,
              let day = timeline.widgetDay(at: entry.date, settings: settings) else { return entry }
        let weather: SkyWeather? = nil   // the weather was the ground's
        return PrayersEntry(
            date: entry.date,
            accentColor: entry.accentColor,
            currentCity: day.city.cityDisplay.localizedDigits,
            prayers: day.prayers,
            fullPrayers: day.prayers,
            currentPrayer: day.current,
            nextPrayer: day.next,
            hijriOffset: entry.hijriOffset,
            switchHijriDateAtMaghrib: entry.switchHijriDateAtMaghrib,
            skyPeriod: day.skyPeriod,
            skyColors: settings.skyGradientColors(forPrayer: day.skyPeriod, weather: weather),
            weather: weather,
            isPreview: entry.isPreview)
        #else
        return entry
        #endif
    }

    /// The flight's timeline for this build, and the instants its entries must flip at.
    private func flightTimeline() -> (timeline: Any?, flips: [Date]) {
        #if os(iOS)
        guard let timeline = FlightWidgetFeed.timeline(in: store, settings: settings) else { return (nil, []) }
        // Takeoff and landing are flips too: the list changes hands at each.
        return (timeline, timeline.events.map(\.time) + [timeline.takeoff, timeline.landing.addingTimeInterval(1)])
        #else
        return (nil, [])
        #endif
    }

    /// How long before the next prayer the countdown complication's bar goes red ("not much time
    /// left to pray"): 30 minutes, or half the window when the window itself is short, so a short
    /// interval (Maghrib to Isha) isn't red for most of its life. Lives here because the timeline
    /// must flip an entry at exactly this instant for the recolor to render on time - the view and
    /// the provider have to agree on the number.
    static func lowTimeWarningWindow(_ total: TimeInterval) -> TimeInterval {
        min(30 * 60, total / 2)
    }

    // The gallery's preview shows representative sample times (Mecca's), so it never renders blank when the app
    // hasn't cached prayers yet. Everything on the Home and Lock Screen shows only real data: a prayer app must
    // never display fake prayer times as if they were the user's actual schedule.
    //
    // That holds for the placeholder too, which stands on the Home Screen until the first timeline is ready. It was
    // the sample, drawn as the system's gray shapes; it is the reader's own times now, drawn as they are
    // (`widgetContainerBackground`), and the timeline that follows takes the same build from the memo.
    func placeholder(in context: Context) -> PrayersEntry { currentEntry() }

    func getSnapshot(in ctx: Context, completion: @escaping (PrayersEntry)->Void) {
        completion(ctx.isPreview ? sampleEntry() : currentEntry())
    }

    /// The entry that is current NOW out of the shared timeline, so it costs nothing after the first kind has
    /// built it.
    private func currentEntry() -> PrayersEntry {
        let entries = makeTimelineEntries()
        let now = Date()
        return entries.last { $0.date <= now } ?? entries[0]
    }

    func getTimeline(in ctx: Context, completion: @escaping (Timeline<PrayersEntry>)->Void) {
        let entries = makeTimelineEntries()
        // .atEnd also asks for a rebuild once the last pre-built entry is showing, so the chain never
        // stalls; the pre-built boundary entries below are what keep the widget exact when WidgetKit
        // defers that reload (background refresh budget, Low Power Mode).
        // Without prayers (no location yet) the timeline is only the date turning at midnight: keep
        // asking every half hour until there is a location to build the day from.
        let hasPrayers = entries.first?.fullPrayers.isEmpty == false
        completion(Timeline(entries: entries, policy: hasPrayers && entries.count > 1 ? .atEnd : .after(Date().addingTimeInterval(30 * 60))))
    }

    /// The memoized timeline (see `Inputs`). The whole build runs on the main queue: WidgetKit calls
    /// `getTimeline` for each widget KIND on its own background thread, and the build mutates the one
    /// `Settings.shared` singleton - concurrent unsynchronized writes to shared state. Hopping to main
    /// both serializes the providers and puts the mutations on the same thread the rest of Settings lives
    /// on, and it is what makes the memo safe without a lock.
    private func makeTimelineEntries() -> [PrayersEntry] {
        if Thread.isMainThread {
            return memoizedTimelineEntriesOnMain()
        }
        return DispatchQueue.main.sync { memoizedTimelineEntriesOnMain() }
    }

    private func memoizedTimelineEntriesOnMain() -> [PrayersEntry] {
        let inputs = currentInputs()
        if let memo = Self.memo, memo.inputs == inputs, Date().timeIntervalSince(memo.builtAt) < Self.memoMaxAge {
            return memo.entries
        }
        let entries = makeTimelineEntriesOnMain()
        Self.memo = (inputs, Date(), entries)
        // The Control Center control has no timeline of its own: the widgets' rebuild takes it along.
        Settings.reloadPrayerTimesControl()
        return entries
    }

    /// One entry now, plus one at every upcoming prayer boundary in the next ~30 hours with current/next
    /// re-resolved for that moment. A single-entry timeline relied on WidgetKit granting a reload exactly at
    /// the next prayer time; when the system deferred it, the widget kept naming the old current prayer.
    /// Pre-built entries flip on time with no reload at all - reloads only refresh the underlying data.
    private func makeTimelineEntriesOnMain() -> [PrayersEntry] {
        let ground = makeEntryOnMain()
        // After the seed above, so the flight is worked out with the app's calculation settings.
        let flight = flightTimeline()
        let first = inFlight(ground, timeline: flight.timeline)
        guard !ground.fullPrayers.isEmpty else {
            // No prayers to flip on, but the Hijri date widgets read `entry.date`: one more entry at
            // midnight, or they showed yesterday until WidgetKit next granted a reload.
            let calendar = Calendar.current
            guard let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: first.date)) else { return [first] }
            return [first, emptyEntry(accent: first.accentColor, date: midnight)]
        }

        let now = first.date
        let horizon = now.addingTimeInterval(30 * 60 * 60)
        // Same merged yesterday/today/tomorrow timeline (with optional prayers) the app resolves
        // current/next against, so the widget flips exactly when the app would.
        // A day further than the app's: an entry needs the prayer AFTER it, and tomorrow's Isha is
        // followed by a Fajr the day after. Without it that entry was left out.
        let boundaries = settings.prayerBoundaryTimeline(around: now, daysAhead: 2)

        // The entry-flip instants: every prayer boundary, PLUS civil midnight. Nothing else spans the
        // Isha → next-Fajr gap, so without a midnight entry the on-screen entry (and the hijri/date
        // string formatted from `entry.date`) stayed on the PREVIOUS day all night for everyone with
        // the maghrib-switch off - the default.
        var flipTimes = boundaries.filter { $0.time > now && $0.time <= horizon }.map(\.time)

        // ...plus every boundary of the FULL, uncombined set, which is what the sky turns on. While
        // traveling the combined timeline has no Isha boundary at all - Maghrib runs to dawn - so there
        // was no entry at Isha for the gradient to change on, and the home screen kept sunset's colors
        // through the night while the app's card had long since gone dark (Abu, 2026-09-09). Off
        // traveling mode the two sets are identical and this adds nothing (`Set` below dedupes).
        let skyBoundaries = settings.prayerBoundaryTimeline(around: now, forcingFullPrayers: true, daysAhead: 2)
        flipTimes += skyBoundaries.filter { $0.time > now && $0.time <= horizon }.map(\.time)
        var midnight = Calendar.current.startOfDay(for: now)
        while midnight <= horizon {
            if midnight > now { flipTimes.append(midnight) }
            guard let next = Calendar.current.date(byAdding: .day, value: 1, to: midnight) else { break }
            midnight = next
        }
        // ...plus the moment the cached weather goes stale (`SkyWeather.freshFor` after it was read): the
        // entries past it paint a plain sky, as the app's card does, instead of carrying the evening's
        // rain into the morning (a widget never fetches, and an unopened app writes no newer reading).
        if let expiry = ground.weather.map({ $0.fetchedAt.addingTimeInterval(SkyWeather.freshFor) }),
           expiry > now, expiry <= horizon {
            flipTimes.append(expiry)
        }
        // ...plus the flight's own prayers, its takeoff and its landing.
        flipTimes += flight.flips.filter { $0 > now && $0 <= horizon }
        // ...plus each optional time that only "next" counts to (`Settings.nextOnlyStops`, empty with
        // those switches off): there next moves on (midnight to Fajr, Duhaa to Dhuhr) while current stays.
        let stops = settings.nextOnlyStops(around: now)
        flipTimes += stops.map(\.time).filter { $0 > now && $0 <= horizon }
        #if os(watchOS)
        // ...plus one entry shortly BEFORE each boundary, where the countdown complication's bar
        // turns red (`lowTimeWarningWindow`). Watch only: nothing on iOS reads it (every iOS
        // countdown is a self-updating `Text(style: .timer)`), and each of these doubled the number
        // of views WidgetKit archived per iOS widget for an identical render.
        let boundaryTimes = boundaries.map(\.time).sorted()
        for (start, end) in zip(boundaryTimes, boundaryTimes.dropFirst()) {
            let warning = end.addingTimeInterval(-Self.lowTimeWarningWindow(end.timeIntervalSince(start)))
            if warning > now, warning <= horizon { flipTimes.append(warning) }
        }
        #endif

        // The weather an entry paints: the app's cached reading while the entry's moment is still inside
        // its freshness (3 h), none after. One reading used to ride every entry out to the 30-hour
        // horizon, so a phone left closed overnight showed the evening's rain and temperature over Fajr
        // while the app's own card had long dropped them.
        func weather(at moment: Date) -> SkyWeather? {
            guard let reading = ground.weather, reading.isFresh(at: moment) else { return nil }
            return reading
        }

        // The sky gradient per current prayer, resolved once here rather than by every archived entry
        // view (`Settings.skyGradientColors` decodes the palette overrides behind a memo, but the
        // gradient widget and the complication each called it once per entry per kind). Keyed on
        // whether the weather still tints it: the same period paints plain once the reading is stale.
        var skyColorsByKey: [String: [Color]] = [:]
        func skyColors(forPeriod period: String?, weather: SkyWeather?) -> [Color] {
            let key = SkyPalette.editableKey(for: period) + (weather == nil ? "" : "|weather")
            if let cached = skyColorsByKey[key] { return cached }
            let colors = settings.skyGradientColors(forPrayer: period, weather: weather)
            skyColorsByKey[key] = colors
            return colors
        }
        skyColorsByKey[SkyPalette.editableKey(for: ground.skyPeriod) + (ground.weather == nil ? "" : "|weather")] = ground.skyColors

        // The sky period per entry moment, off the full set (see `skyBoundaries`). Resolved from the same
        // list the flip instants came from rather than by re-deriving prayer tables per entry.
        func skyPeriod(at moment: Date) -> String? {
            skyBoundaries.last { $0.time <= moment }?.nameTransliteration
                ?? settings.skyPeriodName(at: moment)
        }

        // Per-day prayer tables, so an entry that is on screen TOMORROW morning lists tomorrow's clock
        // times in the grid/split layouts - copying today's table drifted them by a minute or two.
        var tablesByDay: [Date: (normal: [Prayer], full: [Prayer])] = [:]
        func tables(for date: Date) -> (normal: [Prayer], full: [Prayer]) {
            let day = Calendar.current.startOfDay(for: date)
            if let cached = tablesByDay[day] { return cached }
            let result: (normal: [Prayer], full: [Prayer])
            if Calendar.current.isDate(date, inSameDayAs: now) {
                result = (ground.prayers, ground.fullPrayers)
            } else {
                let table = settings.getPrayerTimesNormalAndFull(for: date) ?? (ground.prayers, ground.fullPrayers)
                result = (settings.showsFullPrayersWhileTraveling ? table.full : table.normal, table.full)
            }
            tablesByDay[day] = result
            return result
        }

        var entries = [first]
        for t in Set(flipTimes).sorted() {
            guard let current = boundaries.last(where: { $0.time <= t }),
                  let next = Settings.nextMoment(after: t, current: current, timeline: boundaries,
                                                 stops: stops) else { continue }
            let table = tables(for: t)
            let period = skyPeriod(at: t)
            let weatherAt = weather(at: t)
            entries.append(inFlight(PrayersEntry(
                date:                       t,
                accentColor:                ground.accentColor,
                currentCity:                ground.currentCity,
                prayers:                    table.normal,
                fullPrayers:                table.full,
                currentPrayer:              current,
                nextPrayer:                 next,
                hijriOffset:                ground.hijriOffset,
                switchHijriDateAtMaghrib:   ground.switchHijriDateAtMaghrib,
                skyPeriod:                  period,
                skyColors:                  skyColors(forPeriod: period, weather: weatherAt),
                weather:                    weatherAt,
                nextFajr:                   nextFajr(after: t)
            ), timeline: flight.timeline))
        }
        return entries
    }

    /// The first Fajr after `moment`, from that day's own table: what a fast's countdown runs to in the
    /// evening. Today's Fajr a day later is an hour out on the night a clock change falls in.
    private func nextFajr(after moment: Date) -> Date? {
        [0, 1].lazy
            .compactMap { Calendar.current.date(byAdding: .day, value: $0, to: moment) }
            .compactMap { settings.getPrayerTimes(for: $0, fullPrayers: true)?.first { $0.nameTransliteration == "Fajr" }?.time }
            .first { $0 > moment }
    }

    /// Mirrors the app's App Group values into this process's `Settings` before any prayer computation.
    /// The widgets' timelines AND the Control Center control read prayer times here; a control read
    /// without this answered from whatever the extension's singleton held at init (the old city, the
    /// old method, no manual offsets), so it could disagree with the tiles beside it.
    func seedSettingsFromAppGroup() {
        // The raw bytes, not a decoded `Prayers`: assigning `settings.prayers` re-encoded what was just
        // decoded (its setter persists through `prayersData`). `prayers` decodes lazily on first read.
        // Gone from a store that can be read means erased in the app: a process still running then kept the old
        // city and its times. The accent is only there once one was picked (2026-12-26); every erase
        // writes the Hijri switch back (`remirrorAppGroupPreferences`).
        let storeIsReadable = store?.object(forKey: "accentColor") != nil || store?.object(forKey: "switchHijriDateAtMaghrib") != nil
        if let data = store?.data(forKey: "prayersData"), !data.isEmpty {
            if settings.prayersData != data { settings.prayersData = data }
        } else if storeIsReadable, !settings.prayersData.isEmpty {
            settings.prayersData = Data()
        }

        if let locData = store?.data(forKey: "currentLocation") {
            if let loc = try? Settings.decoder.decode(Location.self, from: locData) { settings.currentLocation = loc }
        } else if storeIsReadable, settings.currentLocation != nil {
            settings.currentLocation = nil
        }

        settings.accentColor = AccentColor(rawValue: store?.string(forKey: "accentColor") ?? AppIdentifiers.mainColorString) ?? AppIdentifiers.mainColor
        settings.customAccentColorHex = store?.string(forKey: "customAccentColorHex") ?? "34C759"
        settings.travelingMode = store?.bool(forKey: "travelingMode") ?? false
        settings.hanafiMadhab = store?.bool(forKey: "hanafiMadhab") ?? false
        settings.prayerCalculation = store?.string(forKey: "prayerCalculation") ?? "Muslim World League"
        settings.hijriOffset = store?.integer(forKey: "hijriOffset") ?? 0
        settings.switchHijriDateAtMaghrib = store?.bool(forKey: "switchHijriDateAtMaghrib") ?? false
        // Re-seeded on every build (their didSets do nothing in an extension): read once in
        // `Settings.init`, a reused process built tomorrow's table with the old high-latitude rule
        // and the old prayer spellings (P11).
        let rule = store?.string(forKey: "highLatitudeRule") ?? Settings.automaticHighLatitudeRule
        if settings.highLatitudeRule != rule { settings.highLatitudeRule = rule }
        let names = (store?.dictionary(forKey: "customPrayerNames") as? [String: String]) ?? [:]
        if settings.customPrayerNames != names { settings.customPrayerNames = names }
        let marks = store?.bool(forKey: "prayerNameMarks") ?? false
        if settings.prayerNameMarks != marks { settings.prayerNameMarks = marks }

        // The user's manual offsets, mirrored from the app. Written to this process's standard
        // defaults (where @AppStorage reads) rather than assigned through the properties - each
        // offset didSet forces a full recompute, and the fetch below already runs exactly once.
        let extensionDefaults = UserDefaults.standard
        for key in Settings.prayerOffsetKeys {
            let mirrored = store?.integer(forKey: key) ?? 0
            if extensionDefaults.integer(forKey: key) != mirrored {
                extensionDefaults.set(mirrored, forKey: key)
            }
        }
        // The "Custom Angles" method's angles, same mirror: the method LABEL arrives via
        // `prayerCalculation` above, but without the angles behind it this process computed custom
        // times with the 18/17 defaults. Absent key = user never touched them; leave the defaults.
        for key in ["customFajrAngle", "customIshaAngle"] {
            if let mirrored = store?.object(forKey: key) as? Double,
               extensionDefaults.object(forKey: key) as? Double != mirrored {
                extensionDefaults.set(mirrored, forKey: key)
            }
        }
        // Traveling mode's "View Full Prayers" (P10): past Asr the app shows "Asr" while the widgets,
        // never told, said "Dhuhr/Asr". Same mirror as the offsets (it is @AppStorage here too).
        let fullPrayers = store?.bool(forKey: "travelingShowFullPrayers") ?? false
        if extensionDefaults.bool(forKey: "travelingShowFullPrayers") != fullPrayers {
            extensionDefaults.set(fullPrayers, forKey: "travelingShowFullPrayers")
        }
        // "Include Optional Prayers in Widgets" (`Settings.nextIncludesOptionalPrayers`), same mirror:
        // the optional times this person has on, which next here counts to as it does in the app.
        let optionalNext = store?.stringArray(forKey: Settings.widgetOptionalPrayersKey) ?? []
        if extensionDefaults.stringArray(forKey: Settings.widgetOptionalPrayersKey) ?? [] != optionalNext {
            extensionDefaults.set(optionalNext, forKey: Settings.widgetOptionalPrayersKey)
        }
    }

    private func makeEntryOnMain() -> PrayersEntry {
        seedSettingsFromAppGroup()
        settings.fetchPrayerTimes()

        guard let obj = settings.prayers else {
            return emptyEntry(accent: settings.accentColor)
        }

        let now = Date()
        let skyPeriod = settings.skyPeriodName(at: now)
        let weather = cachedWeather()

        return PrayersEntry(
            date:                       now,
            accentColor:                settings.accentColor,
            // The label as the widgets SHOW it (`Location.displayCity`): the entry is display-only.
            currentCity:                settings.currentLocation?.displayCity ?? "",
            // Traveling with View Full Prayers: the five apart, as the app's own list has them.
            prayers:                    settings.showsFullPrayersWhileTraveling ? obj.fullPrayers : obj.prayers,
            fullPrayers:                obj.fullPrayers,
            currentPrayer:              settings.currentPrayer,
            nextPrayer:                 settings.nextPrayer,
            hijriOffset:                settings.hijriOffset,
            switchHijriDateAtMaghrib:   settings.switchHijriDateAtMaghrib,
            // The SKY period, not `currentPrayer`: while traveling the latter is "Maghrib/Isha" from
            // sunset until dawn, which held the home screen on Maghrib's colors all night.
            skyPeriod:                  skyPeriod,
            skyColors:                  settings.skyGradientColors(forPrayer: skyPeriod, weather: weather),
            weather:                    weather,
            nextFajr:                   nextFajr(after: now)
        )
    }

    /// Representative sample prayer times (today, fixed clock times) for the gallery preview, so it is never
    /// blank. Only ever shown there.
    private func sampleEntry() -> PrayersEntry {
        let accent = AccentColor(rawValue: store?.string(forKey: "accentColor") ?? AppIdentifiers.mainColorString) ?? AppIdentifiers.mainColor
        let cal = Calendar.current
        let now = Date()
        func at(_ h: Int, _ m: Int, day: Int = 0) -> Date {
            let time = cal.date(bySettingHour: h, minute: m, second: 0, of: now) ?? now
            return cal.date(byAdding: .day, value: day, to: time) ?? time
        }
        func prayer(_ ar: String, _ tr: String, _ en: String, _ img: String, _ h: Int, _ m: Int, day: Int = 0) -> Prayer {
            Prayer(nameArabic: ar, nameTransliteration: tr, nameEnglish: en, time: at(h, m, day: day),
                   image: img, rakah: "", sunnahBefore: "", sunnahAfter: "")
        }
        let prayers = [
            prayer("الفَجر", "Fajr", "Dawn", NewerSymbol.named("sun.horizon"), 5, 30),
            prayer("الشُّرُوق", "Shurooq", "Sunrise", "sunrise", 6, 45),
            prayer("الظُّهر", "Dhuhr", "Noon", "sun.max", 12, 30),
            prayer("العَصر", "Asr", "Afternoon", "sun.min", 15, 45),
            prayer("المَغرِب", "Maghrib", "Sunset", "sunset", 18, 30),
            prayer("العِشَاء", "Isha", "Night", "moon", 20, 0),
        ]
        // Through the night the current prayer is LAST night's Isha and the next is the coming Fajr,
        // as they are for a real day. Both used to fall back to today's Fajr, so from Isha until dawn
        // the sample's window had no length: every progress bar in the picker stood empty and the
        // Prayer Ring's preview read "Open app to get prayer times" (seen 2026-11-26, 1:38 AM).
        let current = prayers.last { $0.time <= now } ?? prayer("العِشَاء", "Isha", "Night", "moon", 20, 0, day: -1)
        return PrayersEntry(
            date: now,
            accentColor: accent,
            currentCity: String(localized: "Mecca"),
            prayers: prayers,
            fullPrayers: prayers,
            currentPrayer: current,
            nextPrayer: prayers.first { $0.time > now } ?? prayer("الفَجر", "Fajr", "Dawn", NewerSymbol.named("sun.horizon"), 5, 30, day: 1),
            hijriOffset: 0,
            switchHijriDateAtMaghrib: false,
            skyPeriod: current.nameTransliteration,
            skyColors: settings.skyGradientColors(forPrayer: current.nameTransliteration),
            isPreview: true
        )
    }

    private func emptyEntry(accent: AccentColor, date: Date = Date()) -> PrayersEntry {
        // The user's Hijri day adjustment still applies with no location: the date widgets are the
        // one thing an entry without prayers can show, and a zero here put them a day off.
        .init(date: date,
              accentColor: accent,
              currentCity: "",
              prayers: [], fullPrayers: [],
              currentPrayer: nil, nextPrayer: nil,
              hijriOffset: settings.hijriOffset,
              switchHijriDateAtMaghrib: settings.switchHijriDateAtMaghrib,
              skyPeriod: nil,
              skyColors: settings.skyGradientColors(forPrayer: nil))
    }
}

struct PrayersEntry: TimelineEntry {
    let date: Date
    let accentColor: AccentColor
    let currentCity: String
    let prayers: [Prayer]
    let fullPrayers: [Prayer]
    let currentPrayer: Prayer?
    let nextPrayer: Prayer?
    let hijriOffset: Int
    let switchHijriDateAtMaghrib: Bool
    /// The TRUE prayer period this entry's sky is painted from - the full, uncombined set, never
    /// `currentPrayer`'s traveling pair (`Settings.skyPeriodName(at:)`). It is what the app's card uses,
    /// so the two skies turn together; it also keys the star field's night fade.
    let skyPeriod: String?
    /// The sky gradient for `skyPeriod`, resolved by the provider (see `makeTimelineEntriesOnMain`),
    /// already greyed by `weather` when there is one.
    let skyColors: [Color]
    /// The app's last Apple Weather reading, while fresh and switched on (SkyWeather.swift): the sky
    /// layouts draw its clouds or rain and print its temperature beside the city. Nil paints the
    /// plain sky, exactly as before the weather existed.
    var weather: SkyWeather? = nil
    /// The first Fajr after `date`, for the fasting countdown. Nil in a sample and on a flight.
    var nextFajr: Date? = nil
    /// The widget gallery's sample (`sampleEntry`): the inline date shows on its own there, with none of
    /// the lock screen's own date beside it to join (`HijriInlineDate`).
    var isPreview: Bool = false
}
