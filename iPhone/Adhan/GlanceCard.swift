#if os(iOS)
import SwiftUI
import CoreLocation
import Adhan

/// The "At a Glance" card on the Adhan tab: everything the app already knows about *today* and *here*,
/// surfaced instead of left implicit.
///
/// Every value is derived on device from prayer times, coordinates and the calendar - nothing here needs the
/// network, and nothing here is stored. Tiles that can't be computed (no location, a polar day with no
/// sunrise) are dropped rather than shown as "Unavailable", so the card never pads itself with dead cells.
struct GlanceCard: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared
    #if HAS_WEATHER
    @ObservedObject private var weatherStore = SkyWeatherStore.shared
    #endif

    /// Every tile is a button (Abu, 2026-09-04: "when you click on certain ones have it do a certain
    /// thing"); the card only names what was tapped and the Adhan tab decides what opens.
    var onSelect: (GlanceAction) -> Void = { _ in }
    /// Where the Earth and Moon tiles' globes are marked for their viewers to grow out of (iOS 18;
    /// `EarthViewer`, `MoonViewer`).
    var globeZoom: Namespace.ID? = nil
    /// The flight in the air, if there is one: every tile is then the plane's and the journey's. The
    /// card used to leave the tab for the whole flight, since its tiles were the last city's (Abu,
    /// 2026-12-21: "Why is at a glance gone for flight mode?").
    var flight: FlightTimeline? = nil

    /// The one Kaaba coordinate, shared with `QiblaView` and with the bearing `Qibla(coordinates:)`
    /// computes from. This was a third independently-truncated copy.
    private static let kaaba = CLLocation(latitude: QiblaView.kaabaCoordinate.latitude,
                                          longitude: QiblaView.kaabaCoordinate.longitude)

    /// Two columns, or one at the accessibility text sizes: half a row left "CURRENT..." over "San".
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top),
              count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        let _ = RenderCounter.hit("GlanceCard")
        if let flight {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                // Past the landing time the Earth keeps the plane where it lands, not the city it left.
                wall(flightGroups(flight, at: context.date), flying: flight.reading(at: flight.lastMomentAloft(at: context.date)),
                     at: context.date)
            }
        } else {
            wall(groups)
        }
    }

    /// A tile's symbol by what it is about (`AdhanInk`); all one accent outside the color pilot.
    private func ink(_ tile: GlanceItem) -> Color {
        switch tile.icon {
        case "sun.max.fill", "sun.max.circle.fill", "sun.max.trianglebadge.exclamationmark": return settings.adhanInk(.stats)
        case "moon.zzz.fill", "moon.stars.fill": return settings.adhanInk(.night)
        case "fork.knife", "calendar": return settings.adhanInk(.calendar)
        case "function", "figure.stand": return settings.adhanInk(.quiet)
        default: return settings.adhanInk(.place)
        }
    }

    /// `flying`: where the plane is, in the air.
    private func wall(_ groups: [GlanceGroup], flying: FlightReading? = nil, at now: Date = Date()) -> some View {
        let accent = settings.adhanInk(.place)
        // One VStack of per-group blocks rather than one grid with Sections: a group with an ODD
        // number of tiles has to end in a full-width tile, and a LazyVGrid cell cannot span columns
        // (Abu, 2026-10-05: "it shouldnt be like that thats not how it is on iphone theres full
        // rows"). Each group lays its even tiles out in the grid and draws a lone last one beneath
        // it at full width, so no row is ever left half empty.
        return VStack(alignment: .leading, spacing: 10) {
            ForEach(groups) { group in
                groupHeader(group)

                // The Earth and the Moon lead Here, side by side (Abu, 2026-12-14: "Put moon next to
                // earth too"): where you are and the way to Makkah, and tonight's moon. Each opens
                // its globe full screen. Without a location the moon takes the row alone.
                if group.id == GlanceGroup.here {
                    globesRow(accent: accent, flying: flying, at: now)
                }

                let paired = pairedTiles(group.tiles)
                if !paired.isEmpty {
                    // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different
                    // height on each self-sizing pass, which iOS 26 traps on.
                    SummaryTileGrid(columns: columns.count, alignment: .top) {
                        ForEach(paired) { tile in
                            GlanceTile(tile: tile, accent: ink(tile), onSelect: onSelect)
                                .equatable()
                        }
                    }
                }

                if let lone = loneTile(group.tiles) {
                    // Full width: nothing to stay level with, so the value takes the lines it needs
                    // instead of always reserving two (which left this tile visibly over-tall).
                    GlanceTile(tile: lone, accent: ink(lone), onSelect: onSelect, fullWidth: true)
                        .equatable()
                }

                if let footer = group.footer {
                    GlanceTile(tile: footer, accent: ink(footer), onSelect: onSelect, fullWidth: true)
                        .equatable()
                }
            }
        }
        .padding(.vertical, 2)
        // The Control Center "Open Qibla" control used to be answered here (2026-10-07). AdhanView
        // answers it now, through `qiblaValues`: Simple Mode does not mount this card at all, and as the
        // last row of a lazy list it was not always built in Full Mode either (2026-10-10).
    }

    @ViewBuilder
    private func globesRow(accent: Color, flying: FlightReading?, at now: Date) -> some View {
        let here = flying?.coordinate ?? EarthGlobe.here(live.currentLocation)
        let moon = GlanceMoonTile(hour: GlanceMoonTile.currentHour(), accent: settings.adhanInk(.night), zoomNamespace: globeZoom, onSelect: onSelect)
        if let here {
            let home = EarthGlobe.home(settings.homeLocation, here: here)
            SummaryTileGrid(columns: columns.count, alignment: .top) {
                GlanceEarthTile(scene: EarthGlobe.scene(here: here,
                                                        hereLabel: flying == nil ? live.currentLocation?.displayCity
                                                                                 : String(localized: "In the air"),
                                                        home: home, date: now),
                                symbol: EarthGlobe.symbol(longitude: here.longitude),
                                distance: flying.map { FlightFormat.distance(FlightGeometry.distance(from: $0.coordinate, to: FlightGeometry.kaaba)) }
                                    ?? makkahDistance,
                                accent: accent, zoomNamespace: globeZoom, onSelect: onSelect)
                    .equatable()
                moon.equatable()
            }
        } else {
            moon.equatable()
        }
    }

    /// The Qibla tile's two values for a stored location: the bearing ("58° ENE", or "You are here"
    /// within a kilometre of the Kaaba) and the distance. Shared with AdhanView, which opens the same
    /// compass sheet for the Control Center control.
    static func qiblaValues(latitude: Double, longitude: Double) -> (bearing: String?, distance: String?) {
        guard latitude != 1000, longitude != 1000 else { return (nil, nil) }
        let meters = CLLocation(latitude: latitude, longitude: longitude).distance(from: kaaba)
        guard meters > atKaabaRadius else { return (String(localized: "You are here"), String(localized: "At the Kaaba")) }
        let direction = Qibla(coordinates: Coordinates(latitude: latitude, longitude: longitude)).direction
        return (bearingText(direction), distanceText(meters))
    }

    /// The tiles that fill complete rows: everything but a trailing odd one.
    ///
    /// At the accessibility sizes the grid is ONE column, so every tile is already a full row and
    /// nothing is left over - the split only applies to the two-column layout.
    private func pairedTiles(_ tiles: [GlanceItem]) -> [GlanceItem] {
        guard !dynamicTypeSize.isAccessibilitySize, tiles.count % 2 == 1 else { return tiles }
        return Array(tiles.dropLast())
    }

    /// The trailing tile that would otherwise sit alone in the left column, drawn full width instead.
    private func loneTile(_ tiles: [GlanceItem]) -> GlanceItem? {
        guard !dynamicTypeSize.isAccessibilitySize, tiles.count % 2 == 1 else { return nil }
        return tiles.last
    }

    /// A group's name over its tiles: a step below the section's "AT A GLANCE", and a heading for
    /// VoiceOver's rotor. Sentence case and primary weight, so it reads as a level of its own rather
    /// than one more all-caps eyebrow among the tiles' own.
    private func groupHeader(_ group: GlanceGroup) -> some View {
        Text(group.title)
            .font(.footnote.weight(.semibold))
            .foregroundColor(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
            // The second group sits a little apart from the first one's last row.
            .padding(.top, group.id == GlanceGroup.here ? 0 : 6)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Tiles

    /// Twelve equal tiles in one wall had no order to them (the design review, 2026-09-26), so they
    /// come in two groups of pairs: where you are (the city and its clock, the Qibla and its distance,
    /// home and how far it is) and today (the sun and the fast, the night and the moon, the next date
    /// and the method the day's times come from). A tile that cannot be computed is still dropped.
    private var groups: [GlanceGroup] {
        let qibla = qiblaSummary
        let makkah = distanceToMakkah

        // Short titles that fit half a row on one line, and one tile per thing (Abu, 2026-12-14: "redo
        // all of at a glance to make it look pretty and simple"). The way to Makkah is on the Earth
        // now, and home and how far it is share a tile.
        var here: [GlanceItem] = []
        here.append(.init(icon: "location.fill", title: String(localized: "Location"),
                          value: live.currentLocation?.displayCity ?? String(localized: "Unavailable"), action: .cityPrayerTimes))
        here.append(.init(icon: "clock.fill", title: String(localized: "Time Zone"), value: timeZoneSummary, action: .cityPrayerTimes))
        if let qibla {
            here.append(.init(icon: "location.north.line.fill", title: String(localized: "Qiblah"), value: qibla,
                              iconRotation: qiblaBearing, action: .qibla(bearing: qibla, distance: makkah)))
        }
        if let home = settings.homeLocation {
            let value = homeAway.map { "\(home.displayCity)\n\($0)" } ?? home.displayCity
            here.append(.init(icon: "house.fill", title: String(localized: "Home"), value: value, action: .homeLocation))
        }

        // In pairs that belong together (Abu, 2026-12-10, from Tilawa's info cards: the last third,
        // the current prayer's rakahs and the Qiblah by the sun joined them): the day and its fast,
        // the night and its last third, the prayer under way and the Qiblah, then the next date,
        // and the method the times come from, always alone at full width (its name is long). The
        // moon left this group on 2026-12-14 for its own tile beside the Earth (`globesRow`), and
        // the next date it was paired with now takes a row of its own.
        var today: [GlanceItem] = []
        if let daylight = daylightSummary {
            today.append(.init(icon: "sun.max.fill", title: String(localized: "Daylight"), value: daylight, action: .dayAndNight))
        }
        if let fast = fastingWindow {
            today.append(.init(icon: "fork.knife", title: String(localized: "Fasting"), value: fast, action: .dayAndNight))
        }
        if let night = nightSummary {
            today.append(.init(icon: "moon.zzz.fill", title: String(localized: "Night"), value: night, action: .dayAndNight))
        }
        if let lastThird = lastThirdSummary {
            today.append(.init(icon: "moon.stars.fill", title: String(localized: "Last Third"), value: lastThird,
                               action: .dayAndNight))
        }
        if let rakahs = rakahsSummary {
            today.append(.init(icon: "figure.stand", title: String(localized: "Rakahs"), value: rakahs, action: .rakaahGuide))
        }
        if let bySun = sunQiblaSummary {
            today.append(.init(icon: "sun.max.circle.fill", title: String(localized: "Qiblah by the Sun"), value: bySun,
                               action: .qibla(bearing: qibla, distance: makkah)))
        }
        if let event = nextEventSummary {
            today.append(.init(icon: "calendar", title: String(localized: "Next Islamic Date"), value: event, action: .hijriCalendar))
        }
        let calculation = GlanceItem(icon: "function", title: String(localized: "Prayer Calculation"), value: calculationSummary,
                                     action: .prayerCalculation)

        var groups = [
            GlanceGroup(id: GlanceGroup.here, title: String(localized: "Here"), tiles: here),
            GlanceGroup(id: GlanceGroup.today, title: String(localized: "Today"), tiles: today, footer: calculation)
        ]
        // The sky's weather, while the switch is on and the reading is fresh (SkyWeather.swift):
        // the temperature, the conditions, and the numbers under them. Every tile opens the full
        // reading. Nothing here is computed; it is the one group that comes from the network.
        if let weather = freshWeather {
            groups.append(GlanceGroup(id: GlanceGroup.weather, title: String(localized: "Weather"), tiles: weatherTiles(weather)))
        }
        return groups
    }

    /// The same two groups in the air, read off the flight: where the plane is and when it lands, then
    /// the day as it is lived on board, whose sunrise and sunset are the plane's own. The tiles about
    /// the ground alone (its clock, the weather, the Qiblah by the sun) wait for the landing.
    private func flightGroups(_ flight: FlightTimeline, at now: Date) -> [GlanceGroup] {
        var here: [GlanceItem] = []
        if let reading = flight.reading(at: now) {
            here.append(.init(icon: "airplane", title: String(localized: "Location"),
                              value: "\(String(localized: "In the air"))\n\(FlightFormat.position(reading.coordinate))", action: .flight))
            here.append(.init(icon: "speedometer", title: String(localized: "Speed"),
                              value: "\(FlightFormat.speed(reading.speed))\n"
                                  + String(localized: "\(FlightFormat.altitude(reading.altitude)) up"), action: .flight))
            let bearing = FlightGeometry.bearing(from: reading.coordinate, to: FlightGeometry.kaaba)
            let degrees = Self.bearingText(bearing)
            let seat = flight.qiblaFromNose(at: now).map(FlightFormat.qiblaPhrase)
            here.append(.init(icon: "location.north.line.fill", title: String(localized: "Qiblah"),
                              value: seat.map { "\(degrees)\n\($0)" } ?? degrees, iconRotation: bearing,
                              action: .qibla(bearing: degrees, distance: nil)))
        }
        if let destination = flight.plan.destination {
            let clock = FlightFormat.time(flight.landing.addingTimeInterval(FlightPlan.taxiIn), in: destination.timeZone)
            let gate = String(localized: "\(clock) in \(destination.spokenCity.cityDisplay)")
            // Past its time there is nothing left to count down: it stood at "1 min" until the landing was known.
            here.append(.init(icon: "airplane.arrival", title: String(localized: "Landing"),
                              value: now < flight.landing ? "\(FlightFormat.duration(flight.landing.timeIntervalSince(now)))\n\(gate)" : gate,
                              action: .flight))
        }

        let day = flight.day(around: now)
        func time(_ kind: FlightPrayerKind) -> Date? { day.first { $0.kind == kind }?.time }
        func span(_ from: Date?, _ to: Date?) -> String? {
            guard let from, let to, to > from else { return nil }
            return "\(Self.durationText(to.timeIntervalSince(from)))\n"
                + SymbolNumber.rightToLeftLine("\(settings.formatDate(from)) – \(settings.formatDate(to))")
        }
        var today: [GlanceItem] = []
        if let daylight = span(time(.sunrise), time(.maghrib)) {
            today.append(.init(icon: "sun.max.fill", title: String(localized: "Daylight"), value: daylight, action: .flight))
        }
        if let fast = span(time(.fajr), time(.maghrib)) {
            today.append(.init(icon: "fork.knife", title: String(localized: "Fasting"), value: fast, action: .flight))
        }
        // The night under way, or the one to come.
        let sunset = flight.events.last { $0.kind == .maghrib && $0.time <= now }?.time
        let dawn = sunset.flatMap { evening in flight.events.first { $0.kind == .fajr && $0.time > evening }?.time }
        let evening = dawn.map { $0 > now } == true ? sunset : time(.maghrib)
        if let evening, let morning = flight.events.first(where: { $0.kind == .fajr && $0.time > evening })?.time {
            if let night = span(evening, morning) {
                today.append(.init(icon: "moon.zzz.fill", title: String(localized: "Night"), value: night, action: .flight))
            }
            let length = morning.timeIntervalSince(evening)
            today.append(.init(icon: "moon.stars.fill", title: String(localized: "Last Third"),
                               value: "\(settings.formatDate(morning.addingTimeInterval(-length / 3)))\n"
                                   + String(localized: "Midnight \(settings.formatDate(evening.addingTimeInterval(length / 2)))"),
                               action: .flight))
        }
        let onBoard = [flight.current(at: now), flight.next(after: now)].compactMap { $0 }.map(settings.flightPrayer(for:))
        // The board lists each prayer on its own, at its full length: a traveler shortens it.
        if let rakahs = rakahsSummary(of: onBoard, shortened: settings.travelingMode && !settings.travelingShowFullPrayers) {
            today.append(.init(icon: "figure.stand", title: String(localized: "Rakahs"), value: rakahs, action: .rakaahGuide))
        }
        if let event = nextEventSummary {
            today.append(.init(icon: "calendar", title: String(localized: "Next Islamic Date"), value: event, action: .hijriCalendar))
        }
        return [
            GlanceGroup(id: GlanceGroup.here, title: String(localized: "Here"), tiles: here),
            GlanceGroup(id: GlanceGroup.today, title: String(localized: "On This Flight"), tiles: today,
                        footer: GlanceItem(icon: "function", title: String(localized: "Prayer Calculation"), value: calculationSummary,
                                           action: .prayerCalculation)),
        ]
    }

    private var freshWeather: SkyWeather? {
        #if HAS_WEATHER
        return weatherStore.freshWeather
        #else
        return nil
        #endif
    }

    private func weatherTiles(_ weather: SkyWeather) -> [GlanceItem] {
        var tiles: [GlanceItem] = []
        tiles.append(.init(icon: "thermometer.medium", title: String(localized: "Temperature"),
                           value: String(localized: "\(weather.temperatureText)\nFeels like \(weather.apparentText)"), action: .weather))
        tiles.append(.init(icon: weather.symbolName, title: String(localized: "Conditions"),
                           value: String(localized: "\(weather.conditionText)\n\(weather.cloudCoverText) cloud cover"), action: .weather))
        tiles.append(.init(icon: "sun.max.trianglebadge.exclamationmark", title: String(localized: "UV Index"),
                           value: "\(weather.uvIndex.formatted())\n\(weather.uvCategory)", action: .weather))
        tiles.append(.init(icon: "humidity.fill", title: String(localized: "Humidity"),
                           value: String(localized: "\(weather.humidityText)\nDew point \(weather.dewPointText)"), action: .weather))
        tiles.append(.init(icon: "wind", title: String(localized: "Wind"), value: weather.windText, action: .weather))
        if let chance = weather.precipitationChanceText {
            tiles.append(.init(icon: "drop.fill", title: String(localized: "Precipitation"),
                               value: String(localized: "\(chance)\n\(weather.precipitationText) this hour"), action: .weather))
        } else {
            tiles.append(.init(icon: "eye.fill", title: String(localized: "Visibility"), value: weather.visibilityText, action: .weather))
        }
        return tiles
    }

    // MARK: - Values

    private var calculationSummary: String {
        var lines = [settings.prayerCalculation.localizedDisplay]
        var qualifiers: [String] = []
        if settings.hanafiMadhab { qualifiers.append(String(localized: "Hanafi Asr")) }
        if settings.highLatitudeRule != Settings.automaticHighLatitudeRule {
            qualifiers.append(settings.highLatitudeRule.localizedDisplay)
        }
        if !qualifiers.isEmpty { lines.append(qualifiers.joined(separator: JoinSeparator.dot)) }
        return lines.joined(separator: "\n")
    }

    /// Close enough to the Kaaba that a bearing to it is noise rather than direction.
    private static let atKaabaRadius: CLLocationDistance = 1_000

    private var metersToKaaba: CLLocationDistance? {
        guard let coordinate = validCoordinate else { return nil }
        return CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            .distance(from: Self.kaaba)
    }

    /// Bearing to the Kaaba as a true heading plus the compass point it falls in - the same number the Qibla
    /// compass rotates to, shown as a value you can read without holding the phone flat.
    ///
    /// Standing on the Kaaba itself, the great-circle bearing is meaningless (the library returns whatever
    /// the degenerate case produces - 325° at the exact coordinate), so say so instead of pointing nowhere.
    /// The raw bearing for the tile's rotating arrow - same math as `qiblaSummary`.
    private var qiblaBearing: Double? {
        guard let coordinate = validCoordinate, let meters = metersToKaaba, meters > Self.atKaabaRadius else { return nil }
        return Qibla(coordinates: Coordinates(latitude: coordinate.latitude,
                                              longitude: coordinate.longitude)).direction
    }

    private var qiblaSummary: String? {
        guard let coordinate = validCoordinate, let meters = metersToKaaba else { return nil }
        guard meters > Self.atKaabaRadius else { return String(localized: "You are here") }
        let direction = Qibla(coordinates: Coordinates(latitude: coordinate.latitude,
                                                       longitude: coordinate.longitude)).direction
        return Self.bearingText(direction)
    }

    /// The Earth tile's line: how far Makkah is, in the unit the phone's region uses.
    private var makkahDistance: String? {
        guard let meters = metersToKaaba else { return nil }
        guard meters > Self.atKaabaRadius else { return String(localized: "At the Kaaba") }
        return FlightFormat.distance(meters)
    }

    private var distanceToMakkah: String? {
        guard let meters = metersToKaaba else { return nil }
        guard meters > Self.atKaabaRadius else { return String(localized: "At the Kaaba") }
        return Self.distanceText(meters)
    }

    /// Sunrise to sunset, and how that compares with yesterday - the number that quietly explains why Fajr
    /// keeps creeping earlier.
    private var daylightSummary: String? {
        guard let today = daylightLength(dayOffset: 0) else { return nil }
        var value = Self.durationText(today)
        if let yesterday = daylightLength(dayOffset: -1) {
            let delta = Int((today - yesterday).rounded() / 60)
            if delta > 0 {
                value += "\n" + String(localized: "\(delta) min longer")
            } else if delta < 0 {
                value += "\n" + String(localized: "\(-delta) min shorter")
            } else {
                value += "\n" + String(localized: "Same as yesterday")
            }
        }
        return value
    }

    /// Fajr to Maghrib: how long a fast runs today. Uses the prayer times as configured, offsets included.
    private var fastingWindow: String? {
        guard let prayers = settings.getPrayerTimes(for: Date(), fullPrayers: true),
              let fajr = prayers.first(where: { $0.nameTransliteration == "Fajr" })?.time,
              let maghrib = prayers.first(where: { $0.nameTransliteration == "Maghrib" })?.time,
              maghrib > fajr
        else { return nil }
        // The range is led right to left in Arabic: a 24-hour clock has no letter in it to set the line's
        // direction, and the start time drew on the left (`SymbolNumber.rightToLeftLine`).
        return "\(Self.durationText(maghrib.timeIntervalSince(fajr)))\n"
            + SymbolNumber.rightToLeftLine("\(settings.formatDate(fajr)) – \(settings.formatDate(maghrib))")
    }

    /// Maghrib to the next dawn. Computed against *tomorrow's* Fajr, since tonight's night ends tomorrow.
    private var nightSummary: String? {
        guard let today = settings.getPrayerTimes(for: Date(), fullPrayers: true),
              let maghrib = today.first(where: { $0.nameTransliteration == "Maghrib" })?.time,
              let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()),
              let next = settings.getPrayerTimes(for: tomorrow, fullPrayers: true),
              let fajr = next.first(where: { $0.nameTransliteration == "Fajr" })?.time,
              fajr > maghrib
        else { return nil }
        // The actual clock times, like the fasting window above - "Maghrib to Fajr" only restated the names of
        // the two prayers, which the list already shows.
        return "\(Self.durationText(fajr.timeIntervalSince(maghrib)))\n"
            + SymbolNumber.rightToLeftLine("\(settings.formatDate(maghrib)) – \(settings.formatDate(fajr))")
    }

    /// When the last third of TONIGHT begins, and Islamic Midnight under it: the same two times the
    /// Optional Times put in the prayer list (`Settings` builds them from Maghrib and the next Fajr,
    /// rounded the same way), so the tile and the list never disagree. Tonight is the night now
    /// under way: before today's Fajr it is the one that began at yesterday's Maghrib.
    private var lastThirdSummary: String? {
        let calendar = Calendar.current
        let now = Date()
        guard let todays = settings.getPrayerTimes(for: now, fullPrayers: true),
              let todaysFajr = todays.first(where: { $0.nameTransliteration == "Fajr" })?.time
        else { return nil }
        let eveningDay = now < todaysFajr ? calendar.date(byAdding: .day, value: -1, to: now) : now
        guard let eveningDay,
              let evening = settings.getPrayerTimes(for: eveningDay, fullPrayers: true),
              let maghrib = evening.first(where: { $0.nameTransliteration == "Maghrib" })?.time,
              let morningDay = calendar.date(byAdding: .day, value: 1, to: eveningDay),
              let morning = settings.getPrayerTimes(for: morningDay, fullPrayers: true),
              let fajr = morning.first(where: { $0.nameTransliteration == "Fajr" })?.time,
              fajr > maghrib
        else { return nil }
        let night = fajr.timeIntervalSince(maghrib)
        let midnight = PrayerMinute.rounded(maghrib.addingTimeInterval(night / 2 - 60), endsATime: true)
        let lastThird = PrayerMinute.rounded(fajr.addingTimeInterval(-night / 3), endsATime: false)
        return "\(settings.formatDate(lastThird))\n"
            + String(localized: "Midnight \(settings.formatDate(midnight))")
    }

    /// The prayer under way and its rakahs: the fard count, then the sunnah around it. Between sunrise
    /// and Dhuhr (no prayer under way) it is Dhuhr's, the one to get ready for. While traveling the
    /// joined rows read "Dhuhr/Asr: 2 and 2", and the sunnah is left, as the Rakaah Guide says.
    private var rakahsSummary: String? {
        // With the optional times shown, the prayer under way and the next one can both be optional
        // (Shurooq then Duhaa; Islamic Midnight then the Last Third), and the tile left the grid for
        // those hours (2026-12-26): the next prayer of the day with rakahs of its own follows them.
        let now = Date()
        let coming = live.prayers?.prayers.first { $0.time > now && $0.rakah != "0"
            && !Settings.optionalPrayerNames.contains($0.nameTransliteration) }
        return rakahsSummary(of: [live.currentPrayer, live.nextPrayer, coming].compactMap { $0 })
    }

    /// `shortened`: prayers written at their full length, for a traveler: four rakahs are two, and of
    /// the sunnah only Fajr's stays.
    private func rakahsSummary(of candidates: [Prayer], shortened: Bool = false) -> String? {
        guard let prayer = candidates.first(where: {
            $0.rakah != "0" && !Settings.optionalPrayerNames.contains($0.nameTransliteration)
        }) else { return nil }
        let fard = shortened && prayer.rakah == "4" ? "2" : prayer.rakah
        let headline = String(localized: "\(prayer.displayName): \(fard.localizedDisplay) fard")
        let keepsSunnah = !shortened || prayer.nameTransliteration == "Fajr"
        // "4 (primary)" -> "4": the emphasis is the Rakaah Guide's to explain, not a tile's.
        func count(_ sunnah: String) -> String? {
            guard keepsSunnah else { return nil }
            let number = sunnah.split(separator: " ").first.map(String.init) ?? sunnah
            return number == "0" ? nil : number
        }
        let detail: String
        switch (count(prayer.sunnahBefore), count(prayer.sunnahAfter)) {
        case let (before?, after?): detail = String(localized: "Sunnah: \(before) before, \(after) after")
        case let (before?, nil): detail = String(localized: "Sunnah: \(before) before")
        case let (nil, after?): detail = String(localized: "Sunnah: \(after) after")
        case (nil, nil):
            detail = settings.travelingMode ? String(localized: "No sunnah while traveling") : ""
        }
        return (detail.isEmpty ? headline : "\(headline)\n\(detail)").localizedDigits
    }

    /// The next moment the sun itself shows the way (Abu, 2026-12-10, from Tilawa's "Qibla by the
    /// Sun"): either it stands in the Qiblah's direction (face it), or exactly opposite, when every
    /// shadow points to the Qiblah (follow it). Today's next one, else tomorrow's first; no tile in a
    /// place and season where the sun never lines up (`SunQibla`).
    private var sunQiblaSummary: String? {
        guard let coordinate = validCoordinate, let bearing = qiblaBearing,
              let moment = SunQibla.next(after: Date(), latitude: coordinate.latitude,
                                         longitude: coordinate.longitude, qibla: bearing)
        else { return nil }
        let how = moment.kind == .facing ? String(localized: "Face the sun") : String(localized: "Follow your shadow")
        // "Tomorrow" rides the time, not the instruction: "Tomorrow · Follow your shadow" was too
        // long for half a row and shrank the whole tile's text (2026-12-10, on the 17 Pro).
        let time = settings.formatDate(moment.date)
        let when = Calendar.current.isDateInToday(moment.date) ? time : String(localized: "Tomorrow, \(time)")
        return "\(when)\n\(how)"
    }

    /// The winning (event, date) pair, resolved once per civil day + hijri year + Hijri adjustment.
    /// Walking `specialEvents` costs an Umm-al-Qura `date(from:)` conversion per event (~24 with the
    /// year roll-over retries), and this card rebuilds on every Settings publish; the answer only
    /// changes when the day (or the hijri reference year, at Maghrib near a year boundary, or the
    /// adjustment) does.
    private static var nextEventCache: (day: Date, dayNow: Date, nightOn: Bool, hijriYear: Int, offset: Int, best: (name: String, date: Date)?)?

    /// The soonest upcoming entry from the app's Islamic-date list, rolled into next Hijri year if this
    /// year's occurrence has already passed.
    private var nextEventSummary: String? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let hijri = settings.hijriCalendar
        let offset = settings.hijriOffset
        let reference = settings.effectiveHijriReferenceDate()
        let hijriYear = hijri.component(.year, from: reference)
        // The day the date row reads: tomorrow already after Maghrib with the switch on, as the banner counts.
        let dayNow = calendar.startOfDay(for: reference)
        // From midnight to Fajr the night under way is the one that began yesterday evening: a night
        // event is counted from that evening until Fajr. The 27th night left the tile at midnight, for
        // Eid, with the night half over (2026-12-26).
        let nightOn = !calendar.isDate(settings.currentTrackerDay(), inSameDayAs: today)
        let nightToday = nightOn ? calendar.date(byAdding: .day, value: -1, to: today) ?? today : today

        let best: (name: String, date: Date)?
        if let cached = Self.nextEventCache, cached.day == today, cached.dayNow == dayNow, cached.nightOn == nightOn,
           cached.hijriYear == hijriYear, cached.offset == offset {
            best = cached.best
        } else {
            var found: (name: String, date: Date)?
            for (name, components, _, _) in settings.specialEvents {
                var components = components
                for _ in 0...1 {
                    guard let unadjusted = hijri.date(from: components) else { break }
                    // The listed date is the ADJUSTED one the reader sees: its civil day reverses the
                    // Hijri adjustment, as the Hijri calendar, the event banner and the reminders place
                    // it. Unreversed, an adjusted reader's tile said "Today" a day off from all three.
                    let date = hijri.date(byAdding: .day, value: -offset, to: unadjusted) ?? unadjusted
                    // A night begins the evening before the date it is listed under, as the event banner
                    // counts it: the 27th night read "Tomorrow" on its own evening and "Today" once over.
                    let listed = calendar.startOfDay(for: date)
                    let isNight = Settings.nightEventTitles.contains(name)
                    let day = isNight ? calendar.date(byAdding: .day, value: -1, to: listed) ?? listed : listed
                    if day >= (isNight ? nightToday : dayNow) {
                        if found == nil || day < found!.date { found = (name, day) }
                        break
                    }
                    components.year = (components.year ?? hijriYear) + 1
                }
            }
            Self.nextEventCache = (today, dayNow, nightOn, hijriYear, offset, found)
            best = found
        }

        guard let best else { return nil }
        let isNight = Settings.nightEventTitles.contains(best.name)
        let days = calendar.dateComponents([.day], from: isNight ? nightToday : dayNow, to: best.date).day ?? 0
        let when = days == 0 ? (isNight ? String(localized: "Tonight") : String(localized: "Today"))
            : days == 1 ? (isNight ? String(localized: "Tomorrow night") : String(localized: "Tomorrow"))
            : String(localized: "in \(days) days")
        return "\(best.name.localizedDisplay)\n\(when)"
    }

    /// The home tile's second line: how far away it is, or that you are there.
    private var homeAway: String? {
        guard let coordinate = validCoordinate, let home = settings.homeLocation else { return nil }
        let meters = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            .distance(from: CLLocation(latitude: home.latitude, longitude: home.longitude))
        guard meters > Self.atKaabaRadius else { return String(localized: "You're home") }
        return String(localized: "\(FlightFormat.distance(meters)) away")
    }

    private var timeZoneSummary: String {
        let zone = TimeZone.current
        let offset = zone.secondsFromGMT()
        let hours = offset / 3600
        let minutes = abs(offset % 3600) / 60
        let sign = offset < 0 ? "−" : "+"
        let utc = minutes == 0
            ? "UTC\(sign)\(abs(hours))"
            : String(format: "UTC%@%d:%02d", sign, abs(hours), minutes)
        let name = zone.abbreviation() ?? zone.identifier
        return "\(name)\n\(utc)"
    }

    // MARK: - Helpers

    private var validCoordinate: CLLocationCoordinate2D? {
        guard let location = live.currentLocation,
              location.latitude != 1000, location.longitude != 1000
        else { return nil }
        return CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)
    }

    private func daylightLength(dayOffset: Int) -> TimeInterval? {
        guard let day = Calendar.current.date(byAdding: .day, value: dayOffset, to: Date()),
              let prayers = settings.getPrayerTimes(for: day, fullPrayers: true),
              let sunrise = prayers.first(where: { $0.nameTransliteration == "Shurooq" })?.time,
              let sunset = prayers.first(where: { $0.nameTransliteration == "Maghrib" })?.time,
              sunset > sunrise
        else { return nil }
        return sunset.timeIntervalSince(sunrise)
    }

    private static func durationText(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        return String(localized: "\(total / 3600)h \((total % 3600) / 60)m")
    }

    private static let distanceFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private static func distanceText(_ meters: CLLocationDistance) -> String {
        let miles = meters / 1609.34
        let kilometers = meters / 1000
        // The locale's digits and decimal mark outside English ("٢٫٤", Turkish "2,4"), like the whole-number
        // branch below; English keeps "2.4 mi (3.9 km)".
        guard miles >= 10 else {
            return String(format: NSLocalizedString("%.1f mi (%.1f km)", comment: ""),
                          locale: AppLanguage.isEnglish ? nil : Locale.current, miles, kilometers)
        }
        let mi = distanceFormatter.string(from: NSNumber(value: miles)) ?? "\(Int(miles))"
        let km = distanceFormatter.string(from: NSNumber(value: kilometers)) ?? "\(Int(kilometers))"
        return String(localized: "\(mi) mi (\(km) km)")
    }

    /// "58° ENE". The number and its degree sign stay one run in Arabic (`SymbolNumber`), and the line is
    /// led right to left there: it opens on that isolated run, so its direction rested on the compass
    /// point's letters alone (`SymbolNumber.rightToLeftLine`).
    static func bearingText(_ direction: Double) -> String {
        SymbolNumber.rightToLeftLine("\(SymbolNumber.degrees(direction, places: 0)) \(compassPoint(direction))")
    }

    /// 16-point compass, so a bearing reads as a direction rather than a number to decode.
    private static func compassPoint(_ degrees: Double) -> String {
        let points = [String(localized: "N"), String(localized: "NNE"), String(localized: "NE"), String(localized: "ENE"),
                      String(localized: "E"), String(localized: "ESE"), String(localized: "SE"), String(localized: "SSE"),
                      String(localized: "S"), String(localized: "SSW"), String(localized: "SW"), String(localized: "WSW"),
                      String(localized: "W"), String(localized: "WNW"), String(localized: "NW"), String(localized: "NNW")]
        let normalized = degrees.truncatingRemainder(dividingBy: 360)
        let positive = normalized < 0 ? normalized + 360 : normalized
        return points[Int((positive / 22.5).rounded()) % 16]
    }
}

/// What a glance tile opens when tapped. Named by destination, not by tile, because several tiles
/// share one: the four day tiles open Day and Night, the location and time-zone tiles the City
/// Prayer Times sheet.
enum GlanceAction: Hashable {
    /// The full weather reading (`WeatherDetailSheet`).
    case weather
    /// The City Prayer Times sheet (the same one the city pill at the top opens).
    case cityPrayerTimes
    /// The Adhan settings sheet, opened straight onto Prayer Calculation.
    case prayerCalculation
    /// The big compass, with the bearing and distance the tiles showed.
    case qibla(bearing: String?, distance: String?)
    /// The prayer times calendar.
    case prayerCalendar
    /// Today's sun and the day's spans as charts (`DayAndNightView`): the Daylight, Fasting, Night and
    /// Last Third tiles, since 2026-12-14 (they opened the prayer calendar, whose rows they are read off).
    case dayAndNight
    /// The Hijri calendar with its events.
    case hijriCalendar
    /// The home location picker.
    case homeLocation
    /// The Adhan settings sheet, opened straight onto Traveling Mode.
    case travelingMode
    /// The Rakaah Guide, every prayer's fard and sunnah, in a sheet (the Rakahs tile).
    case rakaahGuide
    /// The Earth over the whole screen, to turn and zoom (`EarthViewer`).
    case earth
    /// Tonight's moon over the whole screen (`MoonViewer`), as the sky card's moon opens it.
    case moon
    /// The Flight Mode page: the tiles that say where the plane is and how its day runs.
    case flight
}

/// When the sun lines up with the Qiblah (the Qiblah by the Sun tile): the moments its compass
/// direction (azimuth) equals the Qiblah's bearing, when facing the sun is facing the Qiblah, and the
/// opposite bearing, when every shadow points to it. Found by stepping through the day two minutes at
/// a time and halving the step where the direction crosses, with the sun's position from the NOAA
/// solar equations (checked 2026-12-10 against Tilawa's 1:17 PM for Irvine on 11 December: the
/// crossing is at 1:16:55, shown as 1:17 PM; `SunQiblaTests`). A crossing counts only with the sun between 3°
/// and 80° up: lower it is lost in the horizon's haze and buildings, higher its direction swings
/// too fast to be any use and shadows shrink to nothing.
@MainActor
enum SunQibla {
    /// From this many degrees up a person calls the sun overhead: a stick's shadow is under a fiftieth of it.
    static let overhead: Double = 89

    enum Kind { case facing, shadow }

    struct Moment: Equatable {
        let date: Date
        let kind: Kind
    }

    /// Today's and tomorrow's moments, worked out once per day and place: the card redraws on every
    /// settings change, and a day's search is about a thousand sun positions.
    private static var cache: (day: Date, latitude: Double, longitude: Double, qibla: Double, moments: [Moment])?

    static func next(after now: Date, latitude: Double, longitude: Double, qibla: Double) -> Moment? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let moments: [Moment]
        if let cached = cache, cached.day == today, abs(cached.latitude - latitude) < 0.01,
           abs(cached.longitude - longitude) < 0.01, abs(cached.qibla - qibla) < 0.1 {
            moments = cached.moments
        } else {
            var found: [Moment] = []
            for offset in 0...1 {
                guard let start = calendar.date(byAdding: .day, value: offset, to: today),
                      let end = calendar.date(byAdding: .day, value: 1, to: start) else { continue }
                found += Self.moments(from: start, to: end, latitude: latitude, longitude: longitude, qibla: qibla)
            }
            moments = found.sorted { $0.date < $1.date }
            cache = (today, latitude, longitude, qibla, moments)
        }
        return moments.first { $0.date > now }
    }

    private static func moments(from start: Date, to end: Date, latitude: Double, longitude: Double,
                                qibla: Double) -> [Moment] {
        var result: [Moment] = []
        for kind in [Kind.facing, .shadow] {
            let target = kind == .facing ? qibla : (qibla + 180).truncatingRemainder(dividingBy: 360)
            func offTarget(_ date: Date) -> Double {
                signedDegrees(position(at: date, latitude: latitude, longitude: longitude).azimuth - target)
            }
            var time = start
            var previous = offTarget(time)
            while time < end {
                let next = time.addingTimeInterval(120)
                let current = offTarget(next)
                // A change of sign is a crossing, unless the jump is the far side of the circle
                // (the direction passing the bearing's OPPOSITE, where +180 turns into -180).
                if (previous < 0) != (current < 0), abs(current - previous) < 90 {
                    var low = time, high = next
                    for _ in 0..<10 {
                        let middle = low.addingTimeInterval(high.timeIntervalSince(low) / 2)
                        if (offTarget(middle) < 0) == (previous < 0) { low = middle } else { high = middle }
                    }
                    let altitude = position(at: high, latitude: latitude, longitude: longitude).altitude
                    if (3...80).contains(altitude) {
                        // The whole minute nearest the crossing, as the tile prints it.
                        let minute = (high.timeIntervalSinceReferenceDate / 60).rounded() * 60
                        result.append(Moment(date: Date(timeIntervalSinceReferenceDate: minute), kind: kind))
                    }
                }
                previous = current
                time = next
            }
        }
        return result
    }

    /// An angle folded into -180..<180.
    private static func signedDegrees(_ degrees: Double) -> Double {
        var folded = degrees.truncatingRemainder(dividingBy: 360)
        if folded >= 180 { folded -= 360 }
        if folded < -180 { folded += 360 }
        return folded
    }

    /// The sun's compass direction (degrees clockwise from true north) and height above the horizon
    /// (degrees), from the NOAA solar position equations.
    static func position(at date: Date, latitude: Double, longitude: Double) -> (azimuth: Double, altitude: Double) {
        let rad = Double.pi / 180
        let julianDay = date.timeIntervalSince1970 / 86400 + 2440587.5
        let t = (julianDay - 2451545) / 36525
        var meanLongitude = (280.46646 + t * (36000.76983 + t * 0.0003032)).truncatingRemainder(dividingBy: 360)
        if meanLongitude < 0 { meanLongitude += 360 }
        let meanAnomaly = (357.52911 + t * (35999.05029 - 0.0001537 * t)) * rad
        let eccentricity = 0.016708634 - t * (0.000042037 + 0.0000001267 * t)
        let center = sin(meanAnomaly) * (1.914602 - t * (0.004817 + 0.000014 * t))
            + sin(2 * meanAnomaly) * (0.019993 - 0.000101 * t) + sin(3 * meanAnomaly) * 0.000289
        let omega = (125.04 - 1934.136 * t) * rad
        let apparentLongitude = (meanLongitude + center - 0.00569 - 0.00478 * sin(omega)) * rad
        let meanObliquity = 23 + (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60
        let obliquity = (meanObliquity + 0.00256 * cos(omega)) * rad
        let declination = asin(sin(obliquity) * sin(apparentLongitude))
        let y = tan(obliquity / 2) * tan(obliquity / 2)
        let l0 = meanLongitude * rad
        // Minutes the sundial runs ahead of the clock.
        let equationOfTime = 4 / rad * (y * sin(2 * l0) - 2 * eccentricity * sin(meanAnomaly)
            + 4 * eccentricity * y * sin(meanAnomaly) * cos(2 * l0)
            - 0.5 * y * y * sin(4 * l0) - 1.25 * eccentricity * eccentricity * sin(2 * meanAnomaly))
        let utcMinutes = (date.timeIntervalSince1970 / 60).truncatingRemainder(dividingBy: 1440)
        var solarMinutes = (utcMinutes + equationOfTime + 4 * longitude).truncatingRemainder(dividingBy: 1440)
        if solarMinutes < 0 { solarMinutes += 1440 }
        let hourAngle = (solarMinutes / 4 - 180) * rad
        let phi = latitude * rad
        let cosZenith = max(-1, min(1, sin(phi) * sin(declination) + cos(phi) * cos(declination) * cos(hourAngle)))
        let altitude = 90 - acos(cosZenith) / rad
        let azimuth = (atan2(sin(hourAngle), cos(hourAngle) * sin(phi) - tan(declination) * cos(phi)) / rad + 180)
            .truncatingRemainder(dividingBy: 360)
        return (azimuth, altitude)
    }
}

/// One titled run of tiles in the card (see `GlanceCard.groups`).
struct GlanceGroup: Identifiable {
    static let here = "here"
    static let today = "today"
    static let weather = "weather"

    let id: String
    let title: String
    let tiles: [GlanceItem]
    /// A tile drawn last and always at full width, after the pairs.
    var footer: GlanceItem? = nil
}

struct GlanceItem: Identifiable, Equatable {
    let icon: String
    let title: String
    let value: String
    /// Degrees to rotate the icon (the Qibla tile points its arrow at the actual bearing).
    var iconRotation: Double? = nil
    /// The Moon tile draws the real lit-limb phase glyph instead of a symbol.
    var showsMoonPhase: Bool = false
    /// What a tap opens.
    var action: GlanceAction = .cityPrayerTimes

    var id: String { title }
}

/// An Equatable leaf: eleven of these sit in the grid, and each used to observe the whole `Settings`
/// object for the accent alone. The parent passes the accent as a plain value, so `==` folds every
/// input the body reads (the tile's strings and the accent); the glass modifier reads its own
/// environment and re-runs on a theme change by itself. The tap closure is not compared: it is the
/// parent's stable handler, and a closure has no equality anyway.
private struct GlanceTile: View, Equatable {
    let tile: GlanceItem
    let accent: Color
    let onSelect: (GlanceAction) -> Void
    /// true = this tile spans the whole row (a group's odd last one), so it has no sibling to keep a
    /// matching height with and reserves no second line.
    var fullWidth: Bool = false
    /// Read from the environment, so `==` need not fold it: a text-size change re-renders the tile
    /// through its environment, not through its inputs.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static func == (lhs: GlanceTile, rhs: GlanceTile) -> Bool {
        lhs.tile == rhs.tile && lhs.accent == rhs.accent && lhs.fullWidth == rhs.fullWidth
    }

    var body: some View {
        let _ = RenderCounter.hit("GlanceTile")
        Button {
            Settings.shared.hapticFeedback()
            onSelect(tile.action)
        } label: {
            tileBody
        }
        .buttonStyle(.plain)
        .pointerHighlight()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(tile.title). \(tile.value.replacingOccurrences(of: "\n", with: ", ").localizedDigits)")
        .accessibilityAddTraits(.isButton)
    }

    private var tileBody: some View {
        // The value's FIRST line is the tile's headline; anything after is context. They used to
        // render identically, which made "14h 5m" and "-1 min vs yesterday" fight for attention.
        let lines = tile.value.split(separator: "\n", maxSplits: 1).map(String.init)
        let headline = lines.first ?? tile.value
        let detail = lines.count > 1 ? lines[1] : nil

        // CENTERED (Abu, 2026-10-05: everything but ayah/hadith prose and the summary tiles).
        // A glance tile is an eyebrow over a short value, so both lines centre on the tile's middle.
        return VStack(alignment: .center, spacing: 5) {
            HStack(spacing: 6) {
                Group {
                    if tile.showsMoonPhase {
                        // The REAL moon, exactly as lit tonight - the same glyph the sky card draws.
                        let phase = MoonPhase.onCurrentHour()
                        MoonPhaseGlyph(illumination: phase.illumination, isWaxing: phase.isWaxing)
                            .foregroundColor(accent)
                            .frame(width: 13, height: 13)
                    } else {
                        Image(systemName: tile.icon)
                            .font(.caption2)
                            .foregroundStyle(accent)
                            // The Qibla arrow points at the actual bearing, clockwise from north in every
                            // language: a right-to-left layout mirrored the rotation, so in Arabic and Urdu
                            // a 58° bearing drew pointing to 302° (2026-10-28).
                            .rotationEffect(.degrees(tile.iconRotation ?? 0))
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }

                // A title too long for its half of the row wraps to a second line instead of
                // shrinking on its own and then cutting ("CURRENT LOC..." beside a full-size "TIME
                // ZONE" at the largest standard text size; Abu, 2026-12-10: "it's chopped").
                Text(tile.title.localizedUppercase)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(Self.secondaryInk)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Clear of the chevron in the corner, on both sides so the eyebrow stays centred.
            .padding(.horizontal, GlanceChevron.clearance)

            // ONE Text carrying both styles, with two lines RESERVED for every tile: a long
            // headline wraps into the second line, a detail renders as the second line, and a
            // short lone headline leaves it empty, so the tiles are one height at the usual sizes.
            // A value that needs more than two lines takes them (it shrank and then cut to "First
            // Day / of Ramadan..." at the largest standard size), and its row partner stretches to
            // match (below). At the accessibility sizes the grid is one column, so the value simply
            // takes the lines it needs.
            Group {
                if dynamicTypeSize.isAccessibilitySize || fullWidth {
                    Self.styledValue(headline: headline, detail: detail)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ZStack(alignment: .top) {
                        Self.styledValue(headline: " ", detail: " ")
                            .hidden()
                            .accessibilityHidden(true)
                        Self.styledValue(headline: headline, detail: detail)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .multilineTextAlignment(.center)
        }
        // As tall as the row's taller tile: the grid offers each tile its row's height, so a tile
        // beside one whose title or value took an extra line keeps the same outline.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .overlay(alignment: .topTrailing) { GlanceChevron() }
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentSurface(rectangle: true, useColor: Settings.shared.adhanWash(0.15), flat: true)
    }

    /// The headline in semibold primary; the detail (when present) as a caption-secondary second
    /// line of the SAME Text, so the two-line reservation above covers both shapes.
    static func styledValue(headline: String, detail: String?) -> Text {
        let headlineText = Text(headline.localizedDigits)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.primary)
        guard let detail else { return headlineText }
        return headlineText + Text("\n" + detail.localizedDigits)
            .font(.caption)
            .foregroundColor(Self.secondaryInk)
    }

    /// The eyebrow and the detail line. The system `.secondary` turns vibrant on the tinted glass and
    /// measured 3.0:1 (dark) and 3.1:1 (light) for the 12 pt detail; a plain primary at 70% keeps the
    /// same step down from the headline and reads at about 5:1 in both.
    static let secondaryInk = Color.primary.opacity(0.7)
}

/// The mark that says a tile opens something (Abu, 2026-12-13: "if I can tap on them make it clear
/// it's tappable so it's different from something that isn't tappable"). Every glance tile opens a
/// screen, so every one carries it, in its top corner the way a Health card does; the summary tiles
/// that only show a number (History & Insights) have none.
private struct GlanceChevron: View {
    /// How far an eyebrow keeps in from each side to stay clear of it.
    static let clearance: CGFloat = 8

    var body: some View {
        Image(systemName: "chevron.forward")
            .font(.caption2.weight(.bold))
            .imageScale(.small)
            .foregroundColor(Color.primary.opacity(0.45))
            .padding(.top, 11)
            .padding(.trailing, 11)
            .accessibilityHidden(true)
    }
}

/// The frame both globe tiles share (the Earth and the Moon, side by side at the top of Here): the
/// glance tile's eyebrow and chevron, a square picture as wide as the tile allows up to 156 points,
/// and a caption under it. As tall as its neighbour, like every tile in a row.
private struct GlanceGlobeTileFrame<Icon: View, Picture: View>: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let title: String
    /// Two short lines under the picture, as a tile's value: the headline, then a word or two of
    /// context (Abu, 2026-12-14: "keep them short and concise and make sure it's not ugly").
    let headline: String
    let detail: String?
    @ViewBuilder let icon: () -> Icon
    @ViewBuilder let picture: () -> Picture

    var body: some View {
        VStack(alignment: .center, spacing: 6) {
            HStack(spacing: 6) {
                icon()
                Text(title.localizedUppercase)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(GlanceTile.secondaryInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, GlanceChevron.clearance)

            // The shape inside the limit, not around it: the other way round a tile wider than the
            // limit was as tall as it was wide, with the globe small in the middle of it (an iPad's
            // column, 2026-12-15).
            picture()
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 156)

            GlanceTile.styledValue(headline: headline, detail: detail)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .overlay(alignment: .topTrailing) { GlanceChevron() }
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentSurface(rectangle: true, useColor: Settings.shared.adhanWash(0.15), flat: true)
    }
}

/// The Earth tile: the globe turned to you, your city and home named, the way to Makkah dotted across
/// it, tonight's shadow on it. Equatable on its scene, whose sun moves in ten-minute steps, so the
/// card's other updates do not draw the seventeen thousand coastline points again.
private struct GlanceEarthTile: View, Equatable {
    let scene: FlightGlobeScene
    let symbol: String
    /// How far Makkah is ("8,367 mi"), or nil with no place to measure from.
    let distance: String?
    let accent: Color
    let zoomNamespace: Namespace.ID?
    let onSelect: (GlanceAction) -> Void

    static func == (lhs: GlanceEarthTile, rhs: GlanceEarthTile) -> Bool {
        lhs.scene == rhs.scene && lhs.symbol == rhs.symbol && lhs.distance == rhs.distance
            && lhs.accent == rhs.accent && lhs.zoomNamespace == rhs.zoomNamespace
    }

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            onSelect(.earth)
        } label: {
            GlanceGlobeTileFrame(title: String(localized: "Earth"),
                                 headline: distance ?? String(localized: "Makkah"),
                                 detail: distance == nil || scene.destination == nil ? nil : String(localized: "to Makkah")) {
                Image(systemName: symbol)
                    .font(.caption2)
                    .foregroundStyle(accent)
            } picture: {
                globe
            }
        }
        .buttonStyle(.plain)
        .pointerHighlight()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Earth"))
        .accessibilityValue(Text(accessibilityValue))
        .accessibilityAddTraits(.isButton)
    }

    private var accessibilityValue: String {
        guard let distance, scene.destination != nil else { return distance ?? "" }
        return String(localized: "\(distance) to Makkah").localizedDigits
    }

    @ViewBuilder
    private var globe: some View {
        let drawn = FlightGlobe(scene: scene, hereTint: accent)
        if let zoomNamespace {
            drawn.moonZoomSource("earth", in: zoomNamespace)
        } else {
            drawn
        }
    }
}

/// The Moon tile, beside the Earth: tonight's moon as the sky card draws it, its phase and how much of
/// it is lit. It opens the moon full screen (`MoonViewer`), as touching the sky card's moon does.
/// Equatable on the hour, the step the phase is worked out in.
private struct GlanceMoonTile: View, Equatable {
    /// The start of the hour the phase is read for.
    let hour: Date
    let accent: Color
    let zoomNamespace: Namespace.ID?
    let onSelect: (GlanceAction) -> Void

    static func == (lhs: GlanceMoonTile, rhs: GlanceMoonTile) -> Bool {
        lhs.hour == rhs.hour && lhs.accent == rhs.accent && lhs.zoomNamespace == rhs.zoomNamespace
    }

    /// The start of the current hour.
    static func currentHour(_ date: Date = Date()) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 3600).rounded(.down) * 3600)
    }

    var body: some View {
        // The hour-quantized phase shares the sky card's memo entry instead of evicting it.
        let phase = MoonPhase.onCurrentHour(hour)
        let lit = String(localized: "\(phase.illuminationPercent)% lit")
        Button {
            Settings.shared.hapticFeedback()
            onSelect(.moon)
        } label: {
            GlanceGlobeTileFrame(title: String(localized: "Moon"), headline: phase.name, detail: lit) {
                MoonPhaseGlyph(illumination: phase.illumination, isWaxing: phase.isWaxing)
                    .foregroundColor(accent)
                    .frame(width: 13, height: 13)
            } picture: {
                moon
            }
        }
        .buttonStyle(.plain)
        .pointerHighlight()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Moon"))
        .accessibilityValue(Text(verbatim: "\(phase.name), \(lit.localizedDigits)"))
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder
    private var moon: some View {
        // As large as the Earth beside it: the Earth's disc keeps 7 points for its glow all round.
        let drawn = GeometryReader { space in
            MoonPhaseView(date: hour, diameter: max(min(space.size.width, space.size.height) - 14, 10))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        if let zoomNamespace {
            drawn.moonZoomSource("glanceMoon", in: zoomNamespace)
        } else {
            drawn
        }
    }
}
#endif
