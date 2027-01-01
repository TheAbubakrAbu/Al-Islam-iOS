#if os(iOS)
import SwiftUI
import Charts
import CoreLocation
import Adhan

// Adhan Stats, the Adhan tab's Stats page (Day and Night until 2026-12-16; the types keep that name): the
// person's progress and achievements in prayer (TabProgress.swift), then the day's charts. Today's sun as a picture (Abu, 2026-12-14: "Add more diagrams and charts all over the app. Let's go
// one at a time and start with just adhan"). At a Glance's four day tiles (Daylight, Fasting, Night,
// Last Third) open it: the sun's height through today with each prayer where it falls on that curve,
// then the four spans those tiles name, on one clock. Every time is the one the prayer list prints
// (`Settings.getPrayerTimes`, the last third from `optionalPrayers`), and the sun's height is the NOAA
// position the Qiblah by the Sun tile already uses (`SunQibla.position`), so the curve and the times
// always agree.
//
// The page can also look at any other city, and set two days side by side (AdhanStatsPlace.swift).

/// Today at one place: the sun's height every five minutes, each prayer on that curve, and the spans.
struct SunDay {
    struct Sample: Identifiable {
        let date: Date
        let altitude: Double
        /// Compass direction, degrees clockwise from true north (the path seen from above).
        let azimuth: Double
        var id: Date { date }
    }

    /// A prayer where it falls on the curve.
    struct Marker: Identifiable {
        let key: String
        let name: String
        let date: Date
        let altitude: Double
        var id: String { key }

        /// Where the name goes: over Dhuhr's peak, and otherwise beside the point on the side away
        /// from the day, before it in the morning and after it in the afternoon, where the curve
        /// falls away from the name. Shurooq and Maghrib sit on the horizon line, so theirs rise a
        /// little above it. Over or under the point, the six collided on a winter day: Asr and
        /// Maghrib are two hours apart and their names met. Near the plot's edge a name turns back
        /// inward (`place`: the share of the day gone).
        func labelPosition(place: Double) -> AnnotationPosition {
            let morning = key == "Fajr" || key == "Shurooq"
            let leading = morning ? place > 0.12 : place > 0.85
            switch key {
            case "Dhuhr": return .top
            case "Shurooq", "Maghrib": return leading ? .topLeading : .topTrailing
            default: return leading ? .leading : .trailing
            }
        }
    }

    /// One of the glance tiles' spans (Daylight, Fasting, Night, Last Third), or a prayer's window.
    struct Span: Identifiable {
        let key: String
        let title: String
        let start: Date
        let end: Date
        /// Where the bar turns faint: Isha's window past the middle of the night.
        var fadesAt: Date? = nil
        var id: String { key }

        func contains(_ date: Date) -> Bool { date >= start && date < end }
    }

    /// The clock both charts share: whole hours, from half an hour before this Fajr to half an hour
    /// after the next, so the night shows whole and each span is one unbroken bar.
    let start: Date
    let end: Date
    /// The day whose prayers these are, at its midnight. Before its Fajr the night under way belongs
    /// to the day before (as the Last Third tile reads it), so before dawn this is yesterday.
    let anchor: Date
    let samples: [Sample]
    let markers: [Marker]
    /// The next morning's Fajr, where the night ends.
    let nextFajr: Date?
    let spans: [Span]
    /// Each prayer's time, from its start until the next begins (Fajr's until sunrise), Isha's
    /// fading at the middle of the night.
    let windows: [Span]
    /// The middle of the night as the prayer list reckons it, nil where it falls outside Isha.
    let midnight: Date?
    let latitude: Double
    let longitude: Double
    /// The Qiblah's bearing, nil within a kilometre of the Kaaba.
    let qibla: Double?
    /// The day's Asr by the school the prayer list does not follow, as the Asr detail gives it.
    var otherAsr: Date? = nil
    /// How far the place's clock stands from the phone's, in seconds: 0 at the reader's own place. Every
    /// date above is already moved by it, so the phone's calendar writes the place's hours, and only the
    /// sun's position asks for the true moment (`sun(at:)`).
    var shift: TimeInterval = 0

    /// A true moment, on this day's clock.
    func wall(_ moment: Date) -> Date { moment.addingTimeInterval(shift) }

    /// Where the sun stands at `date`, read on this day's clock.
    @MainActor
    func sun(at date: Date) -> (altitude: Double, azimuth: Double) {
        let position = SunQibla.position(at: date.addingTimeInterval(-shift), latitude: latitude, longitude: longitude)
        return (position.altitude, position.azimuth)
    }

    /// When the sun stands highest, to the minute, and how high that is.
    @MainActor
    var peak: (date: Date, altitude: Double)? {
        guard let top = samples.max(by: { $0.altitude < $1.altitude })?.date else { return nil }
        return (-5...5).map { top.addingTimeInterval(Double($0) * 60) }
            .map { (date: $0, altitude: sun(at: $0).altitude) }
            .max { $0.altitude < $1.altitude }
    }

    func marker(_ key: String) -> Marker? { markers.first { $0.key == key } }

    /// The sample at `date`, read off the five-minute grid the samples stand on.
    func altitude(at date: Date) -> Double {
        guard !samples.isEmpty else { return 0 }
        let index = Int((date.timeIntervalSince(start) / 300).rounded())
        return samples[min(max(index, 0), samples.count - 1)].altitude
    }

    /// The prayer whose time `date` falls in: the last one begun, or before the first, the night's.
    func period(at date: Date) -> Marker? {
        if let nextFajr, date >= nextFajr, let fajr = markers.first(where: { $0.key == "Fajr" }) { return fajr }
        return markers.last(where: { $0.date <= date }) ?? markers.last
    }

    /// The sample nearest `date`.
    func sample(near date: Date) -> Sample? {
        samples.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    /// Where `date` falls across the clock, 0 to 1.
    func fraction(_ date: Date) -> Double {
        let length = end.timeIntervalSince(start)
        guard length > 0 else { return 0 }
        return min(max(date.timeIntervalSince(start) / length, 0), 1)
    }

    /// The clock's hours every six (12 AM, 6 AM, ...), for both charts' axes.
    /// Read off the calendar, not counted from `start`: that stands on a whole hour of UTC, which is half
    /// past in India, and the "6 AM" line stood at 6:30 there.
    var sixHours: [Date] {
        let calendar = Calendar.current
        return (0...2).compactMap { calendar.date(byAdding: .day, value: $0, to: anchor) }
            .flatMap { day in [0, 6, 12, 18].compactMap { calendar.date(bySettingHour: $0, minute: 0, second: 0, of: day) } }
            .filter { $0 >= start && $0 <= end }
    }

    /// `place`: another city, on its own clock and by its country's method. nil is the reader's own place,
    /// on the phone's clock and by their own method, exactly as the prayer list has it.
    @MainActor
    static func make(settings: Settings, location: Location, place: StatsPlace? = nil, now moment: Date = Date()) -> SunDay? {
        let calendar = Calendar.current
        let shift = place?.shift(at: moment) ?? 0
        let now = moment.addingTimeInterval(shift)
        /// The list for the day `date` falls in, its times moved onto the place's clock.
        func times(_ date: Date) -> [Prayer]? {
            settings.getPrayerTimes(for: date, at: location, fullPrayers: true, calculationOverride: place?.method)
        }
        func prayer(_ name: String, in prayers: [Prayer]) -> Prayer? {
            prayers.first { $0.nameTransliteration == name }
        }
        func time(_ name: String, in prayers: [Prayer]) -> Date? {
            prayer(name, in: prayers)?.time.addingTimeInterval(shift)
        }
        func sun(_ date: Date) -> (altitude: Double, azimuth: Double) {
            let position = SunQibla.position(at: date.addingTimeInterval(-shift), latitude: location.latitude, longitude: location.longitude)
            return (position.altitude, position.azimuth)
        }

        var anchor = calendar.startOfDay(for: now)
        if let todaysFajr = times(now).flatMap({ time("Fajr", in: $0) }),
           now < todaysFajr, let yesterday = calendar.date(byAdding: .day, value: -1, to: anchor) {
            anchor = yesterday
        }
        // Noon of each day, so a clock change at 2 AM cannot tip the lookup into the wrong day.
        guard let anchorNoon = calendar.date(byAdding: .hour, value: 12, to: anchor),
              let nextNoon = calendar.date(byAdding: .day, value: 1, to: anchorNoon),
              let today = times(anchorNoon),
              let tomorrow = times(nextNoon),
              let fajr = time("Fajr", in: today) else { return nil }
        let nextFajr = time("Fajr", in: tomorrow)
        /// The middle of this night, or where its last third begins.
        func nightTime(midnight: Bool) -> Date? {
            settings.optionalPrayers(for: anchorNoon, at: location, calculationOverride: place?.method,
                                     duha: false, islamicMidnight: midnight, lastThird: !midnight).first?.time.addingTimeInterval(shift)
        }

        let last = nextFajr ?? fajr.addingTimeInterval(86_400)
        let start = Date(timeIntervalSinceReferenceDate: (fajr.addingTimeInterval(-1800).timeIntervalSinceReferenceDate / 3600).rounded(.down) * 3600)
        let end = Date(timeIntervalSinceReferenceDate: (last.addingTimeInterval(1800).timeIntervalSinceReferenceDate / 3600).rounded(.up) * 3600)

        var samples: [Sample] = []
        var step = start
        while step <= end {
            let position = sun(step)
            samples.append(Sample(date: step, altitude: position.altitude, azimuth: position.azimuth))
            step = step.addingTimeInterval(300)
        }

        var markers: [Marker] = []
        for key in ["Fajr", "Shurooq", "Dhuhr", "Asr", "Maghrib", "Isha"] {
            // Friday's Dhuhr is listed as Jumuah.
            let found = key == "Dhuhr" ? (prayer("Dhuhr", in: today) ?? prayer("Jumuah", in: today)) : prayer(key, in: today)
            guard let found else { continue }
            let date = found.time.addingTimeInterval(shift)
            guard date >= start, date <= end else { continue }
            markers.append(Marker(key: key, name: found.displayName, date: date, altitude: sun(date).altitude))
        }

        let sunrise = time("Shurooq", in: today)
        let maghrib = time("Maghrib", in: today)
        var spans: [Span] = []
        if let sunrise, let maghrib, maghrib > sunrise {
            spans.append(Span(key: "daylight", title: String(localized: "Daylight"), start: sunrise, end: maghrib))
        }
        if let maghrib, maghrib > fajr {
            spans.append(Span(key: "fasting", title: String(localized: "Fasting"), start: fajr, end: maghrib))
        }
        if let maghrib, let nextFajr, nextFajr > maghrib {
            spans.append(Span(key: "night", title: String(localized: "Night"), start: maghrib, end: nextFajr))
            // The list's own Last Third, rounded as the list rounds it.
            if let third = nightTime(midnight: false),
               third > maghrib, third < nextFajr {
                spans.append(Span(key: "lastThird", title: String(localized: "Last Third"), start: third, end: nextFajr))
            }
        }

        // The middle of the night, as the list's own optional time reckons it.
        let isha = markers.first { $0.key == "Isha" }?.date
        var midnight = nightTime(midnight: true)
        if let found = midnight, isha.map({ found <= $0 }) ?? true || nextFajr.map({ found >= $0 }) ?? true {
            midnight = nil
        }

        // Each prayer's window: until the next prayer begins, Fajr's until sunrise.
        var windows: [Span] = []
        let order: [(key: String, until: String?)] = [("Fajr", "Shurooq"), ("Dhuhr", "Asr"), ("Asr", "Maghrib"),
                                                     ("Maghrib", "Isha"), ("Isha", nil)]
        for (key, until) in order {
            guard let opening = markers.first(where: { $0.key == key }) else { continue }
            let closing = until.flatMap { next in markers.first { $0.key == next }?.date } ?? (until == nil ? nextFajr : nil)
            guard let closing, closing > opening.date else { continue }
            windows.append(Span(key: "window-\(key)", title: opening.name, start: opening.date, end: closing,
                                fadesAt: key == "Isha" ? midnight : nil))
        }

        // No bearing at the Kaaba itself (within a kilometre, as the Qiblah tile counts it).
        let kaaba = CLLocation(latitude: QiblaView.kaabaCoordinate.latitude, longitude: QiblaView.kaabaCoordinate.longitude)
        let qibla: Double? = CLLocation(latitude: location.latitude, longitude: location.longitude).distance(from: kaaba) > 1000
            ? Qibla(coordinates: Coordinates(latitude: location.latitude, longitude: location.longitude)).direction : nil

        guard markers.count >= 2 else { return nil }
        return SunDay(start: start, end: end, anchor: anchor, samples: samples, markers: markers,
                      nextFajr: nextFajr, spans: spans, windows: windows, midnight: midnight,
                      latitude: location.latitude, longitude: location.longitude, qibla: qibla,
                      otherAsr: markers.contains { $0.key == "Asr" }
                          ? settings.otherMadhabAsrTime(onSameDayAs: anchorNoon, at: location, calculationOverride: place?.method)?
                              .addingTimeInterval(shift) : nil,
                      shift: shift)
    }
}

/// The page's four parts.
enum AdhanStatsTopic: String, StatsTopic {
    case today, prayers, seasons, calendar

    /// The painting over each part: the day's road, a stick and its shadow, the two solstices, the month's moons.
    var scene: String {
        switch self {
        case .today: return "sunRoad"
        case .prayers: return "sundial"
        case .seasons: return "solstice"
        case .calendar: return "moonRow"
        }
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return String(localized: "Today")
        case .prayers: return String(localized: "Prayers")
        case .seasons: return String(localized: "Seasons")
        case .calendar: return String(localized: "Calendar")
        }
    }

    var systemImage: String {
        switch self {
        case .today: return "sun.max.fill"
        case .prayers: return "clock.fill"
        case .seasons: return "sun.and.horizon.fill"
        case .calendar: return "calendar"
        }
    }

    var summary: String {
        switch self {
        // The first part is never the next one.
        case .today: return ""
        case .prayers: return String(localized: "How long each prayer's time lasts, the shadows that mark Dhuhr and Asr, and the year ahead")
        case .seasons: return String(localized: "The longest and the shortest day where you are, and what they do to each prayer and to a fast")
        case .calendar: return String(localized: "The Hijri month and year in pictures, and how Ramadan moves through the seasons")
        }
    }
}

struct DayAndNightView: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @ObservedObject private var live = LiveState.shared
    /// For Time Format: the page can stand open under another tab while it is changed.
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    /// Opened from a day tile or the sky: the day's charts come first, the tab's progress after them.
    var dayLeads = false

    @Environment(\.scenePhase) private var scenePhase
    @State private var day: SunDay?
    /// What `day` was worked out from (`source`).
    @State private var builtFrom: Int?
    @State private var progressDoor: TabProgressDoor?
    /// The city the page looks at, nil for the reader's own place, and the one set beside it. Not kept
    /// between visits: the page opens on today where the reader is.
    @State private var place: StatsPlace?
    @State private var other: StatsPlace?
    @State private var otherDay: SunDay?
    /// The Hijri day the calendar's pictures stand on, read again whenever the day is built.
    @State private var hijri = AdhanHijriToday.now()
    @State private var topic: AdhanStatsTopic

    /// The sun's year (Seasons), and the prayers of its two solstices.
    @State private var seasons: Seasons?

    private struct Seasons {
        let year: SeasonsYear
        let other: SeasonsYear?
        let long: PrayerYearDay?
        let short: PrayerYearDay?
    }

    private static let top = "top"

    private var headline: String {
        guard topic == .seasons else {
            return shown.map { String(localized: "Today in \($0.displayCity)") } ?? String(localized: "Today")
        }
        return shown.map { String(localized: "The year's sun in \($0.displayCity)") } ?? String(localized: "The year's sun")
    }

    init(dayLeads: Bool = false) {
        self.dayLeads = dayLeads
        var topic = AdhanStatsTopic.today
        #if DEBUG
        // `-adhanStatsTopic prayers`: the part it opens on. Headless verification only.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-adhanStatsTopic"), arguments.indices.contains(index + 1),
           let named = AdhanStatsTopic(rawValue: arguments[index + 1]) {
            topic = named
        } else if arguments.contains("-scrollToHijriPictures") {
            topic = .calendar
        }
        #endif
        _topic = State(initialValue: topic)
        #if DEBUG
        // `-adhanStatsCity Sydney:-33.87:151.21:Australia/Sydney`, and `-adhanStatsBeside` the same for the second city.
        func named(_ argument: String) -> StatsPlace? {
            guard let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) else { return nil }
            let parts = arguments[index + 1].split(separator: ":").map(String.init)
            guard parts.count == 4, let latitude = Double(parts[1]), let longitude = Double(parts[2]), let zone = TimeZone(identifier: parts[3]) else { return nil }
            return StatsPlace(location: Location(city: parts[0], latitude: latitude, longitude: longitude), zone: zone)
        }
        _place = State(initialValue: named("-adhanStatsCity"))
        _other = State(initialValue: named("-adhanStatsBeside"))
        #endif
    }

    /// The place shown, by name.
    private var shown: Location? { place?.location ?? live.currentLocation }

    var body: some View {
        ScrollViewReader { proxy in
        List {
            ResourceHeroSection(ResourceHero(
                eyebrow: String(localized: "ADHAN STATS"),
                systemImage: "chart.bar.xaxis",
                headline: headline,
                message: String(localized: "Every prayer time follows the sun. This is its path today, and how the day and the night divide.")
            ) {
                StatsTopicChips(topic: $topic)
            }.scene(topic.scene).folding(.message))
            .id(Self.top)

            // The calendar is the same everywhere; the other parts are a city's.
            if topic != .calendar {
                StatsPlaceSection(place: $place, other: $other)

                // The seasons draw the second city in the year's own chart.
                if topic != .seasons, let day, let other, let otherDay, let shown {
                    StatsComparison(place: StatsPlace.shortName(shown), day: day,
                                    other: StatsPlace.shortName(other.location), otherDay: otherDay,
                                    hoursAhead: (otherDay.shift - day.shift) / 3600)
                }
            }

            switch topic {
            case .today:
                if !dayLeads { TabProgressSections(tab: .adhan, door: $progressDoor) }
                if let day {
                    skySection(day)
                    sunSection(day)
                    if !day.spans.isEmpty {
                        spansSection(day)
                    }
                    if day.samples.contains(where: { $0.altitude > 0 }) {
                        pathSection(day)
                    }
                } else if shown == nil {
                    needsLocation
                }
                if dayLeads { TabProgressSections(tab: .adhan, door: $progressDoor) }
            case .prayers:
                if let day {
                    if !day.windows.isEmpty {
                        windowsSection(day)
                    }
                    if let shadows = ShadowDay(day: day, hanafi: settings.hanafiMadhab) {
                        shadowSection(day, shadows)
                        if let views = AsrViews(shadows: shadows, accent: appearance.accent) {
                            asrSection(views)
                        }
                    }
                    Section {
                        NavigationLink {
                            LazyDestination { PrayerYearView(place: place, other: other) }
                        } label: {
                            Label("The Year in Prayer Times", systemImage: "chart.xyaxis.line")
                        }
                    }
                } else if shown == nil {
                    needsLocation
                }
            case .seasons:
                if let seasons, let shown {
                    SeasonsSections(year: seasons.year, longPrayers: seasons.long, shortPrayers: seasons.short, zone: place?.zone ?? .current,
                                    beside: other.flatMap { city in seasons.other.map { (StatsPlace.shortName(shown), StatsPlace.shortName(city.location), $0.days) } })
                } else if shown == nil {
                    needsLocation
                }
            case .calendar:
                hijriSections
                Section {
                    NavigationLink(destination: LazyDestination {
                        HijriPicturesView(year: hijri.year, month: hijri.month, day: hijri.day, shift: hijri.shift)
                    }) {
                        Label(String(localized: "The Calendar in Pictures"), systemImage: "moonphase.waxing.crescent")
                    }
                }
            }

            StatsNextSection(topic: $topic, proxy: proxy, topID: Self.top)
        }
        // Every chart writes its times again on the new clock.
        .id(ClockFormat.style)
        .applyConditionalListStyle()
        .themedListRowBackground()
        .navigationTitle("Adhan Stats")
        .navigationBarTitleDisplayMode(.inline)
        .tabProgressDoors($progressDoor)
        .onAppear { build(source) }
        .onChange(of: source) { build($0) }
        .task(id: topic == .seasons ? source : nil) { await buildSeasons() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { build(source) }
        }
        #if DEBUG
        // `-scrollToHijriPictures`: the calendar's pictures sit under the sun's, out of a headless shot's reach.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-scrollToHijriPictures") else { return }
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            proxy.scrollTo(Self.hijriPictures, anchor: .top)
        }
        #endif
        }
    }

    private static let hijriPictures = "hijriPictures"

    private var needsLocation: some View {
        EmptyStateView("Prayer times need a location before a calendar can be built.", symbol: "location.slash")
    }

    /// Everything the day is worked out from: the place, the list's times (the method, the school and the
    /// offsets are in them) and the prayer now, which turns the day over at Fajr. The page stays open under
    /// the other tabs, and until 2026-12-19 it kept the old place's and the old method's times there.
    private var source: Int {
        var hasher = Hasher()
        hasher.combine(live.currentLocation?.latitude)
        hasher.combine(live.currentLocation?.longitude)
        hasher.combine(live.prayersData)
        hasher.combine(live.currentPrayer?.nameTransliteration)
        hasher.combine(settings.hanafiMadhab)
        for city in [place, other] {
            hasher.combine(city?.location.latitude)
            hasher.combine(city?.location.longitude)
            hasher.combine(city?.zone.identifier)
            hasher.combine(city?.method)
        }
        return hasher.finalize()
    }

    /// `source` is passed in: an `onChange` closure belongs to the view before the change.
    private func build(_ source: Int) {
        // The prayer now is part of `source`, so this runs at Maghrib, when the Hijri day may turn.
        let today = AdhanHijriToday.now(settings)
        if today != hijri { hijri = today }
        guard let location = shown else { day = nil; otherDay = nil; return }
        // Again once the next Fajr has come, when the page was left open overnight.
        func ended(_ day: SunDay?) -> Bool { day.flatMap { day in day.nextFajr.map { day.wall(Date()) >= $0 } } ?? true }
        let isOver = ended(day) || (other != nil && ended(otherDay))
        guard builtFrom != source || isOver else { return }
        builtFrom = source
        day = SunDay.make(settings: settings, location: location, place: place)
        otherDay = other.flatMap { SunDay.make(settings: settings, location: $0.location, place: $0) }
    }

    /// The sun's year, worked out away from the main thread and only once its part is open.
    private func buildSeasons() async {
        guard topic == .seasons, let location = shown else { return }
        let city = place, second = other?.location
        let built = await Task.detached(priority: .userInitiated) {
            (year: SeasonsYear.make(latitude: location.latitude, longitude: location.longitude),
             other: second.map { SeasonsYear.make(latitude: $0.latitude, longitude: $0.longitude) })
        }.value
        guard !Task.isCancelled else { return }
        var clock = Calendar.current
        if let city { clock.timeZone = city.zone }
        /// The prayers of the date it is there at that midday.
        func prayers(_ day: SeasonsYear.Day) -> PrayerYearDay? {
            guard let date = Calendar.current.date(from: clock.dateComponents([.year, .month, .day], from: day.noon)) else { return nil }
            return PrayerYear.day(date, settings: settings, location: location, method: city?.method, clock: clock)
        }
        seasons = Seasons(year: built.year, other: built.other, long: prayers(built.year.longest), short: prayers(built.year.shortest))
    }

    // MARK: The sun

    /// Inside the section, minute by minute, so the line for now keeps up while the page is open.
    private func sunSection(_ day: SunDay) -> some View {
        Section {
            TimelineView(.everyMinute) { context in
                DataChartBlock(title: String(localized: "How high the sun is"), note: sunNote(day)) {
                    sunChart(day, now: day.wall(context.date))
                }
            }
        } header: {
            Text("THE SUN TODAY")
        }
    }

    private func sunChart(_ day: SunDay, now: Date) -> some View {
        let accent = appearance.accent
        let altitudes = day.samples.map(\.altitude)
        // Whole 15° steps, with room over the noon peak for Dhuhr's name.
        let low = ((altitudes.min() ?? -60) / 15).rounded(.down) * 15
        let high = ((altitudes.max() ?? 60) / 15).rounded(.up) * 15 + 15
        let nowSample = now >= day.start && now <= day.end ? day.sample(near: now) : nil

        return Chart {
            // Daylight: the curve above the horizon, filled.
            ForEach(day.samples) { sample in
                AreaMark(x: .value("Time", sample.date),
                         yStart: .value("Horizon", 0),
                         yEnd: .value("Height", max(sample.altitude, 0)))
                    .foregroundStyle(accent.opacity(0.16))
            }
            ForEach(day.samples) { sample in
                LineMark(x: .value("Time", sample.date), y: .value("Height", sample.altitude))
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            RuleMark(y: .value("Horizon", 0))
                .foregroundStyle(Color.secondary)
                .lineStyle(StrokeStyle(lineWidth: 1))
                // At the clock's end, deep in the night, where no prayer's name stands.
                .annotation(position: .top, alignment: .trailing, spacing: 2) {
                    Text("Horizon")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
            if let nowSample {
                RuleMark(x: .value("Now", nowSample.date))
                    .foregroundStyle(Color.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            // Where the sun is now: the accent dot, ringed so it stands off the line it sits on, and
            // drawn before the prayers so their names stay on top of it.
            if let nowSample {
                PointMark(x: .value("Time", nowSample.date), y: .value("Height", nowSample.altitude))
                    .symbol {
                        Circle()
                            .fill(accent)
                            .frame(width: 12, height: 12)
                            .background(Circle().fill(.background).padding(-2.5))
                    }
            }
            ForEach(day.markers) { marker in
                PointMark(x: .value("Time", marker.date), y: .value("Height", marker.altitude))
                    .foregroundStyle(accent)
                    .symbolSize(40)
                    .annotation(position: marker.labelPosition(place: day.fraction(marker.date)),
                                spacing: 4) {
                        Text(marker.name)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .fixedSize()
                    }
            }
        }
        .chartXScale(domain: day.start...day.end)
        .chartYScale(domain: low...high)
        .chartXAxis {
            AxisMarks(values: day.sixHours) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                // Not at the two ends, where the label would spill out of the card.
                if let date = value.as(Date.self), (0.07...0.93).contains(day.fraction(date)) {
                    AxisValueLabel(format: ClockFormat.hourFormat)
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: stride(from: (low / 30).rounded(.up) * 30, through: high, by: 30).map { $0 }) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let degrees = value.as(Double.self) { Text(verbatim: "\(Int(degrees).formatted())°") }
                }
            }
        }
        // The time under the finger, which prayer's time it is, and how high the sun stands; within
        // ten minutes of a prayer it snaps to the prayer's own minute.
        .dataChartScrub { proxy, location in
            guard let near = proxy.dataNearest(day.samples, toX: location.x, at: \.date) else { return nil }
            var date = near.item.date
            var height = near.item.altitude
            var x = near.x
            if let marker = day.markers.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }),
               abs(marker.date.timeIntervalSince(date)) <= 600, let markerX = proxy.position(forX: marker.date) {
                date = marker.date
                height = marker.altitude
                x = markerX
            }
            let title = [settings.formatDate(date), day.period(at: date)?.name].compactMap { $0 }.joined(separator: JoinSeparator.dot)
            return DataScrubPoint(
                id: date, x: x,
                dots: proxy.position(forY: height).map { [DataScrubPoint.Dot(y: $0, color: accent)] } ?? [],
                callout: DataCallout(title, value: Self.heightText(height))
            )
        }
        .frame(height: 240)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How high the sun is"))
        .accessibilityValue(day.markers.map { marker in
            "\(marker.name), \(settings.formatDate(marker.date)), \(Self.heightText(marker.altitude))"
        }.joined(separator: "; "))
    }

    /// "23° above the horizon", "15° below the horizon", or "On the horizon" within a degree (the sun is
    /// 0.8° under it at the moment sunrise is counted, its light bent over the edge).
    static func heightText(_ degrees: Double) -> String {
        let whole = Int(degrees.rounded())
        if abs(degrees) < 1.5 { return String(localized: "On the horizon") }
        return whole > 0
            ? String(localized: "\(whole)° above the horizon")
            : String(localized: "\(-whole)° below the horizon")
    }

    /// What sets each prayer, with today's two angles read off the curve.
    private func sunNote(_ day: SunDay) -> String {
        var lines: [String] = []
        if let fajr = day.markers.first(where: { $0.key == "Fajr" }),
           let isha = day.markers.first(where: { $0.key == "Isha" }),
           // Under a midnight sun the two are borrowed from another latitude, and the sun is up at both.
           fajr.altitude < 0, isha.altitude < 0 {
            lines.append(String(localized: "Fajr begins with the sun \(Int((-fajr.altitude).rounded()))° below the horizon, and Isha at \(Int((-isha.altitude).rounded()))°."))
        }
        lines.append(settings.hanafiMadhab
                     ? String(localized: "Dhuhr comes just after the sun's highest point, Asr when a shadow is twice as long as what casts it, and Maghrib as the sun sets.")
                     : String(localized: "Dhuhr comes just after the sun's highest point, Asr when a shadow is as long as what casts it, and Maghrib as the sun sets."))
        // The top of the curve is not overhead (Abu, 2026-12-29: "It's dhuhr time about to hit but the sun isn't
        // directly above me but in the solar graph it shows it at the top").
        if let peak = day.peak, peak.altitude >= 1.5 {
            let time = settings.formatDate(peak.date)
            if peak.altitude < SunQibla.overhead {
                lines.append(String(localized: "At its highest, at \(time), the sun is \(Int(peak.altitude.rounded()))° up, and straight overhead would be 90°. It only ever stands right above you between the tropics, on a day or two a year."))
            } else {
                lines.append(String(localized: "At its highest, at \(time), the sun stands right above you: that only happens between the tropics, on a day or two a year."))
            }
        }
        return lines.joined(separator: " ")
    }

    // MARK: The spans

    private func spansSection(_ day: SunDay) -> some View {
        Section {
            TimelineView(.everyMinute) { context in
                DataChartBlock(title: String(localized: "Daylight, fasting and night")) {
                    DaySpansChart(day: day, spans: day.spans, now: day.wall(context.date), accent: appearance.accent)
                }
            }
        } header: {
            Text("HOW THE DAY DIVIDES")
        }
    }

    // MARK: The sky as a clock

    private func skySection(_ day: SunDay) -> some View {
        Section {
            TimelineView(.everyMinute) { context in
                DataChartBlock(title: String(localized: "The day as a clock"),
                               note: String(localized: "Noon is at the top and midnight at the bottom, and the ring takes the sky's color hour by hour. Fajr and Isha both fall in twilight, when the sky is lit but the sun is down.")) {
                    DayClockDial(day: day, now: day.wall(context.date), accent: appearance.accent)
                }
            }
        } header: {
            Text("TODAY'S SKY")
        }
    }

    // MARK: Each prayer's time

    private func windowsSection(_ day: SunDay) -> some View {
        Section {
            TimelineView(.everyMinute) { context in
                DataChartBlock(title: String(localized: "Five prayers round the day"),
                               note: String(localized: "Between sunrise and Dhuhr no prayer is due, so the ring is empty there. Isha is paler after the middle of the night, and the thin ring outside is the color of the sky.")) {
                    FivePrayersRing(day: day, now: day.wall(context.date))
                }
            }
            // The same five, in the same colours, one under another.
            TimelineView(.everyMinute) { context in
                DataChartBlock(title: String(localized: "How long each prayer's time lasts"), note: windowsNote(day)) {
                    DaySpansChart(day: day, spans: day.windows, now: day.wall(context.date), accent: appearance.accent, paints: FivePrayersRing.paints)
                }
            }
        } header: {
            Text("PRAYER WINDOWS")
        }
    }

    private func windowsNote(_ day: SunDay) -> String {
        var note = String(localized: "Each prayer's time lasts until the next begins, except Fajr's, which ends at sunrise.")
        if let midnight = day.midnight {
            note += " " + String(localized: "Isha is best prayed before the middle of the night, at \(settings.formatDate(midnight)), where its bar fades.")
        }
        return note
    }

    // MARK: Shadows

    private func shadowSection(_ day: SunDay, _ shadows: ShadowDay) -> some View {
        Section {
            TimelineView(.everyMinute) { context in
                DataChartBlock(title: String(localized: "How long a shadow is"), note: shadows.note(settings: settings)) {
                    ShadowChart(day: day, shadows: shadows, now: day.wall(context.date), accent: appearance.accent)
                }
            }
        } header: {
            Text("SHADOWS AND ASR")
        }
    }

    // MARK: The two views on Asr

    /// The picture and the two times, then what each view rests on, then the setting that chooses between
    /// them.
    private func asrSection(_ views: AsrViews) -> some View {
        Section {
            views
            AsrProofs()
            NavigationLink(destination: LazyDestination { SettingsAdhanView(showNotifications: false, standalonePage: .prayerCalculation) }) {
                SettingsRowLabel(title: String(localized: "Asr Time"), systemImage: "sun.max.fill",
                                 subtitle: String(localized: "The one your prayer times use"), tint: SettingsTint.prayer,
                                 value: settings.hanafiMadhab ? String(localized: "asr.hanafi", defaultValue: "Hanafi")
                                                              : String(localized: "asr.standard", defaultValue: "Standard"))
            }
            .tint(settings.accentColor.color)
        } header: {
            Text("WHEN ASR BEGINS")
        }
    }

    // MARK: The Hijri calendar

    /// The Hijri calendar's own pictures (Abu, 2026-12-22: "include Hijri calendar diagrams and charts in
    /// Hijri calendar in adhan as well as adhan stats"): this month by its moons, the year as a wheel and
    /// Ramadan through the seasons. They count by this tab's own day, Maghrib and the adjustment included,
    /// and they are the reader's own calendar whichever city the page is looking at.
    @ViewBuilder
    private var hijriSections: some View {
        Section {
            DataChartBlock(title: String(localized: "Slide round the month and watch its moon"), note: nil) {
                MonthOfMoons(year: hijri.year, month: hijri.month, day: hijri.day, shift: hijri.shift)
                    .id(hijri.stamp)
            }
            .id(Self.hijriPictures)
        } header: {
            Text("THE MONTH")
        }
        Section {
            DataChartBlock(title: String(localized: "Twelve months, four of them sacred"), note: nil) {
                YearWheel(year: hijri.year, month: hijri.month, today: (hijri.month, hijri.day), shift: hijri.shift)
                    .id(hijri.stamp)
            }
        } header: {
            Text(String(localized: "hijri.year", defaultValue: "THE YEAR"))
        }
        Section {
            DataChartBlock(title: String(localized: "Ramadan walks back through the seasons, and comes home after 33 years"), note: nil) {
                RamadanWalk(year: hijri.year, shift: hijri.shift)
                    .id(hijri.year)
            }
        } header: {
            Text("RAMADAN'S WALK")
        }
    }

    // MARK: The path from above

    private func pathSection(_ day: SunDay) -> some View {
        Section {
            TimelineView(.everyMinute) { context in
                DataChartBlock(title: String(localized: "The sun's path, seen from above"), note: SunPathDome.note(day, settings: settings)) {
                    SunPathDome(day: day, now: day.wall(context.date), accent: appearance.accent)
                }
            }
        } header: {
            Text("WHERE THE SUN GOES")
        }
    }
}

/// Spans on the day's one clock, a row each: its name, its times and its length over a bar where it
/// falls between this morning's Fajr and tomorrow's. The glance tiles' four spans, and each prayer's
/// window. Plain SwiftUI, for the same reason as `DataRowChart`: the names stay level at the start of
/// every row.
private struct DaySpansChart: View {
    let day: SunDay
    let spans: [SunDay.Span]
    let now: Date
    let accent: Color
    /// A span's own colour, where the same spans are drawn in colours beside it.
    var paints: [String: Color] = [:]

    private let settings = Settings.shared
    @Environment(\.layoutDirection) private var direction

    /// Fifteen-minute slots for the finger.
    private var slotCount: Int {
        max(1, Int(day.end.timeIntervalSince(day.start) / 900))
    }

    private func fraction(_ date: Date) -> CGFloat {
        CGFloat(day.fraction(date))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(spans) { span in
                row(span)
            }
            axis
        }
        .padding(.top, 4)
        .dataSlotScrub(.horizontal, count: slotCount) { index in
            let date = day.start.addingTimeInterval((Double(index) + 0.5) * 900)
            let title = [settings.formatDate(date), day.period(at: date)?.name].compactMap { $0 }.joined(separator: JoinSeparator.dot)
            let inside = spans.filter { $0.contains(date) }
            return DataCallout(title, lines: inside.map { DataCallout.Line(value: $0.title, color: paints[$0.key] ?? accent) })
        }
    }

    private func row(_ span: SunDay.Span) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(span.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(SymbolNumber.rightToLeftLine("\(settings.formatDate(span.start)) – \(settings.formatDate(span.end))"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer(minLength: 8)
                Text(PrayerYearView.duration(span.end.timeIntervalSince(span.start) / 3600))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundColor(.primary)
            }
            track(span)
        }
        .accessibilityElement(children: .combine)
    }

    /// The bar on its faint track, and a tick where now falls.
    private func track(_ span: SunDay.Span) -> some View {
        let ink = paints[span.key] ?? accent
        return GeometryReader { geometry in
            let width = geometry.size.width
            let start = place(fraction(span.start), width)
            let end = place(fraction(span.end), width)
            ZStack(alignment: .topLeading) {
                Capsule()
                    .fill(Color.primary.opacity(0.07))
                    .frame(width: width, height: 8)
                    .position(x: width / 2, y: 7)
                if let fadesAt = span.fadesAt {
                    // Faint past `fadesAt`, full ink up to it.
                    let fade = place(fraction(fadesAt), width)
                    Capsule()
                        .fill(ink.opacity(0.32))
                        .frame(width: max(abs(end - start), 8), height: 8)
                        .position(x: (start + end) / 2, y: 7)
                    Capsule()
                        .fill(ink)
                        .frame(width: max(abs(fade - start), 8), height: 8)
                        .position(x: (start + fade) / 2, y: 7)
                } else {
                    Capsule()
                        .fill(ink)
                        .frame(width: max(abs(end - start), 8), height: 8)
                        .position(x: (start + end) / 2, y: 7)
                }
                if now >= day.start, now <= day.end {
                    Capsule()
                        .fill(Color.primary.opacity(0.7))
                        .frame(width: 2, height: 14)
                        .position(x: place(fraction(now), width), y: 7)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }

    /// The clock's hours under the bars, every six (12 AM, 6 AM, ...), none at the two edges.
    private var axis: some View {
        let hours = day.sixHours
        return GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .topLeading) {
                ForEach(hours, id: \.self) { hour in
                    let at = fraction(hour)
                    if at > 0.07, at < 0.93 {
                        Text(ClockFormat.hour(hour))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .fixedSize()
                            .position(x: place(at, width), y: 7)
                    }
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }

    /// Left to right in reading order: the clock runs right to left in Arabic and Urdu, as the slot
    /// scrub's columns do.
    private func place(_ fraction: CGFloat, _ width: CGFloat) -> CGFloat {
        (direction == .rightToLeft ? 1 - fraction : fraction) * width
    }
}

#endif
