#if os(iOS)
import SwiftUI
import Charts

// Adhan Stats' fourth part, Seasons (Abu, 2026-12-30: "Mention solstice and whatnot and things related to that
// in adhan stats"): the longest and the shortest day where the reader is, and what they do to the prayers.
//
// The sun is worked out by the AR sky's own code (`Celestial`), so the two never disagree, and every prayer time
// is the one the list prints for that day (`PrayerYear.day`). Gold is the longest day and blue the shortest in
// every picture here. South of the equator the longest day is December's; by the equator the two are the same
// length and take the solstices' names; far north and south the sun does not set or does not rise.

/// The sun's year at one place.
struct SeasonsYear {
    /// One day: how long the sun is up, and where it rises, stands highest and sets.
    struct Day: Identifiable {
        /// The sun's own midday there.
        let noon: Date
        /// Hours of daylight: 24 where it does not set, 0 where it does not rise.
        let light: Double
        /// How far north of the equator (south, below zero) the sun stands overhead, in degrees.
        let declination: Double
        /// Its height at midday, in degrees.
        let peak: Double
        let riseAzimuth: Double?
        let setAzimuth: Double?
        var id: Date { noon }
    }

    /// The sun's height so many hours before (below zero) or after midday.
    struct Height: Identifiable {
        let hour: Double
        let degrees: Double
        var id: Double { hour }
    }

    let latitude: Double
    /// The year shown: twelve months that hold both solstices and today.
    let start: Date
    let end: Date
    /// Every third day, with the solstices and today among them, in order.
    let days: [Day]
    let june: Day
    let december: Day
    let today: Day
    let equinoxes: [Date]
    let heights: [Date: [Height]]

    var longest: Day { latitude >= 0 ? june : december }
    var shortest: Day { latitude >= 0 ? december : june }
    /// By the equator every day is as long as the next, to a few minutes.
    var isEven: Bool { abs(june.light - december.light) < 5.0 / 60 }
    /// Whether the days are growing now; nil where they stand still.
    let grows: Bool?

    static func make(latitude: Double, longitude: Double, now: Date = Date()) -> SeasonsYear {
        func day(_ date: Date) -> Day {
            let noon = Celestial.solarNoon(near: date, longitude: longitude)
            let light = Celestial.daylight(around: noon, latitude: latitude, longitude: longitude)
            let peak = Celestial.sun(at: noon, latitude: latitude, longitude: longitude).altitude
            func azimuth(_ date: Date) -> Double { Celestial.sun(at: date, latitude: latitude, longitude: longitude).azimuth }
            return Day(noon: noon,
                       light: light.map { $0.set.timeIntervalSince($0.rise) / 3600 } ?? (peak > 0 ? 24 : 0),
                       declination: Celestial.sunEquatorial(julianDay: Celestial.julianDay(noon)).declination,
                       peak: peak, riseAzimuth: light.map { azimuth($0.rise) }, setAzimuth: light.map { azimuth($0.set) })
        }
        let calendar = Calendar(identifier: .gregorian)
        let june = day(Celestial.sunReaches(90, near: now)), december = day(Celestial.sunReaches(270, near: now)), today = day(now)
        // Today always lies between the two solstices nearest it, so a year from the month before the first holds all three.
        let lead = min(june.noon, december.noon).addingTimeInterval(-25 * 86_400)
        let start = calendar.date(from: calendar.dateComponents([.year, .month], from: lead)) ?? lead
        let end = calendar.date(byAdding: .year, value: 1, to: start) ?? start.addingTimeInterval(365 * 86_400)
        let middle = start.addingTimeInterval(end.timeIntervalSince(start) / 2)
        var days = stride(from: 0, through: end.timeIntervalSince(start), by: 3 * 86_400).map { day(start.addingTimeInterval($0)) }
        days = days.filter { near in ![june, december, today].contains { abs($0.noon.timeIntervalSince(near.noon)) < 86_400 } }
        days += [june, december, today].reduce(into: [Day]()) { kept, next in
            if !kept.contains(where: { $0.noon == next.noon }) { kept.append(next) }
        }
        days.sort { $0.noon < $1.noon }

        var heights: [Date: [Height]] = [:]
        for road in [june, december, today] {
            heights[road.noon] = stride(from: -12.0, through: 12.0, by: 0.25).map { hour in
                Height(hour: hour, degrees: Celestial.sun(at: road.noon.addingTimeInterval(hour * 3600), latitude: latitude, longitude: longitude).altitude)
            }
        }
        let change = day(now.addingTimeInterval(86_400)).light - today.light
        return SeasonsYear(latitude: latitude, start: start, end: end, days: days, june: june, december: december, today: today,
                           equinoxes: [0.0, 180].map { Celestial.sunReaches($0, near: middle) }.sorted(), heights: heights,
                           grows: abs(change) < 1.0 / 3600 ? nil : change > 0)
    }
}

/// The part's sections, for the city the page is looking at.
struct SeasonsSections: View {
    let year: SeasonsYear
    /// The prayers of the two days, by the city's own method and clock.
    let longPrayers: PrayerYearDay?
    let shortPrayers: PrayerYearDay?
    let zone: TimeZone
    /// The page's two cities by name, with the second's days, when one stands beside the other.
    var beside: (first: String, second: String, days: [SeasonsYear.Day])? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static let long = DataPalette.categorical(3)
    static let short = DataPalette.categorical(0)

    var body: some View {
        daysSection
        if let longPrayers, let shortPrayers {
            prayersSection(longPrayers, shortPrayers)
        }
        heightSection
        slideSection
        #if HAS_QURAN
        ayahSection
        #endif
    }

    // MARK: Words

    /// Longest and Shortest, except by the equator, where neither is.
    private func name(_ day: SeasonsYear.Day) -> String {
        if year.isEven {
            return day.noon == year.june.noon ? String(localized: "June Solstice") : String(localized: "December Solstice")
        }
        return day.noon == year.longest.noon ? String(localized: "Longest Day") : String(localized: "Shortest Day")
    }

    private func light(_ hours: Double) -> String {
        if hours >= 24 { return String(localized: "The sun does not set") }
        if hours <= 0 { return String(localized: "The sun does not rise") }
        return PrayerYearView.duration(hours)
    }

    private func date(_ date: Date, wide: Bool = true) -> String {
        var style = Date.FormatStyle.dateTime.month(wide ? .wide : .abbreviated).day()
        style.timeZone = zone
        return date.formatted(style)
    }

    private static let away: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        return formatter
    }()

    /// "In 173 days", "9 days ago", "today".
    private func away(_ day: SeasonsYear.Day) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()), to: calendar.startOfDay(for: day.noon)).day ?? 0
        return Self.away.localizedString(from: DateComponents(day: days)).localizedDigits
    }

    // MARK: The two days, and the year between them

    private var daysSection: some View {
        Section {
            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2, alignment: .top) {
                tile(year.longest, symbol: "sun.max.fill", ink: Self.long)
                tile(year.shortest, symbol: NewerSymbol.named("sun.horizon.fill"), ink: Self.short)
            }
            .padding(.vertical, 6)
            DataChartBlock(title: String(localized: "How long the sun is up, through the year"), note: yearNote) {
                if let beside {
                    StatsCityKey(first: beside.first, second: beside.second)
                }
                yearChart
            }
        } header: {
            Text(year.isEven ? "THE TWO SOLSTICES" : "THE LONGEST AND THE SHORTEST DAY")
        }
    }

    private func tile(_ day: SeasonsYear.Day, symbol: String, ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: symbol).foregroundStyle(ink)
                Text(name(day)).foregroundStyle(.secondary)
            }
            .font(.caption.weight(.semibold))
            Text(light(day.light))
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: date(day.noon))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: away(day))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .contentSurface(rectangle: true, interactive: false)
        .accessibilityElement(children: .combine)
    }

    private var yearNote: String {
        var lines: [String] = []
        if year.today.light > 0, year.today.light < 24 {
            let today = PrayerYearView.duration(year.today.light)
            switch year.isEven ? nil : year.grows {
            case true?: lines.append(String(localized: "Today the sun is up for \(today), and the days are growing longer."))
            case false?: lines.append(String(localized: "Today the sun is up for \(today), and the days are growing shorter."))
            case nil: lines.append(String(localized: "Today the sun is up for \(today)."))
            }
        }
        if year.equinoxes.count == 2 {
            lines.append(String(localized: "At the two equinoxes, \(date(year.equinoxes[0])) and \(date(year.equinoxes[1])), day and night are nearly equal all over the Earth."))
        }
        return lines.joined(separator: " ")
    }

    private var yearChart: some View {
        let others = beside?.days ?? []
        let all = (year.days + others).map(\.light)
        let low = max(0, floor((all.min() ?? 8) - 1)), high = min(24, ceil((all.max() ?? 16) + 1.4))
        let sky = LinearGradient(colors: [Self.long, Self.short], startPoint: .top, endPoint: .bottom)
        let span = max(year.end.timeIntervalSince(year.start), 1)

        return Chart {
            ForEach(year.days) { day in
                AreaMark(x: .value("Day", day.noon), yStart: .value("Base", low), yEnd: .value("Hours", day.light))
                    .foregroundStyle(LinearGradient(colors: [Self.long.opacity(0.28), Self.short.opacity(0.12)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
            }
            ForEach(year.days) { day in
                LineMark(x: .value("Day", day.noon), y: .value("Hours", day.light), series: .value("City", "first"))
                    .foregroundStyle(sky)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .interpolationMethod(.monotone)
            }
            ForEach(others) { day in
                LineMark(x: .value("Day", day.noon), y: .value("Hours", day.light), series: .value("City", "second"))
                    .foregroundStyle(StatsCityKey.secondInk)
                    .lineStyle(StatsCityKey.stroke(second: true))
                    .interpolationMethod(.monotone)
            }
            ForEach(year.equinoxes, id: \.self) { equinox in
                RuleMark(x: .value("Day", equinox))
                    .foregroundStyle(Color.secondary.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .overlay, alignment: .bottom, spacing: 2) {
                        Text("Equinox")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize()
                            .padding(.horizontal, 3)
                    }
            }
            RuleMark(x: .value("Today", year.today.noon))
                .foregroundStyle(Color.primary.opacity(0.55))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            if !year.isEven {
                ForEach([year.longest, year.shortest]) { day in
                    PointMark(x: .value("Day", day.noon), y: .value("Hours", day.light))
                        .foregroundStyle(day.noon == year.longest.noon ? Self.long : Self.short)
                        .symbolSize(56)
                        .annotation(position: .top, alignment: day.noon.timeIntervalSince(year.start) < span * 0.16 ? .leading
                                        : day.noon.timeIntervalSince(year.start) > span * 0.84 ? .trailing : .center, spacing: 5) {
                            Text(verbatim: day.light > 0 && day.light < 24 ? PrayerYearView.duration(day.light) : date(day.noon, wide: false))
                                .font(.caption2.weight(.bold))
                                .monospacedDigit()
                                .fixedSize()
                        }
                }
            }
        }
        .chartXScale(domain: year.start...year.end)
        .chartYScale(domain: low...high)
        .chartXAxis {
            AxisMarks(values: .stride(by: .month, count: 2)) { value in
                if let date = value.as(Date.self), date < year.end.addingTimeInterval(-20 * 86_400) {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    AxisValueLabel(format: .dateTime.month(.abbreviated), anchor: .topLeading)
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let hours = value.as(Double.self) { Text(String(localized: "\(Int(hours)) h")) }
                }
            }
        }
        .dataChartScrub { proxy, location in
            guard let near = proxy.dataNearest(year.days, toX: location.x, at: \.noon) else { return nil }
            let day = near.item
            var dots = proxy.position(forY: day.light).map { [DataScrubPoint.Dot(y: $0, color: ink(day.light, low, high))] } ?? []
            guard let beside, let there = beside.days.min(by: { abs($0.noon.timeIntervalSince(day.noon)) < abs($1.noon.timeIntervalSince(day.noon)) }) else {
                return DataScrubPoint(id: day.noon, x: near.x, dots: dots, callout: DataCallout(date(day.noon), value: light(day.light)))
            }
            if let y = proxy.position(forY: there.light) { dots.append(.init(y: y, color: StatsCityKey.secondInk)) }
            return DataScrubPoint(id: day.noon, x: near.x, dots: dots, callout: DataCallout(date(day.noon), lines: [
                DataCallout.Line(label: beside.first, value: light(day.light), color: ink(day.light, low, high)),
                DataCallout.Line(label: beside.second, value: light(there.light), color: StatsCityKey.secondInk),
            ]))
        }
        .frame(height: 200)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How long the sun is up, through the year"))
        .accessibilityValue("\(name(year.longest)), \(date(year.longest.noon)), \(light(year.longest.light)); \(name(year.shortest)), \(date(year.shortest.noon)), \(light(year.shortest.light))")
    }

    private func ink(_ light: Double, _ low: Double, _ high: Double) -> Color {
        light > (low + high) / 2 ? Self.long : Self.short
    }

    // MARK: The Earth and the horizon, day by day

    private var slideSection: some View {
        Section {
            DataChartBlock(title: String(localized: "Slide through the year"),
                           note: String(localized: "The Earth leans, and keeps its lean as it goes round the sun. In June the north leans toward it and has the longer days; in December the south does.")) {
                SeasonsSlide(year: year, words: { "\(date($0.noon)): \(light($0.light))" })
            }
        } header: {
            Text("WHY THE DAYS CHANGE")
        }
    }

    // MARK: The prayers

    private func prayersSection(_ long: PrayerYearDay, _ short: PrayerYearDay) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Each prayer on the two days"), note: clockNote) {
                VStack(alignment: .leading, spacing: 10) {
                    key
                    SeasonsPrayerRows(long: long, short: short, names: (name(year.longest), name(year.shortest)))
                }
            }
            if let longFast = long.fast, let shortFast = short.fast {
                DataChartBlock(title: String(localized: "A fast, from Fajr to Maghrib")) {
                    VStack(spacing: 8) {
                        fast(name(year.longest), longFast, ink: Self.long, most: max(longFast, shortFast))
                        fast(name(year.shortest), shortFast, ink: Self.short, most: max(longFast, shortFast))
                    }
                    .dataSlotScrub(.vertical, count: 2, spacing: 8) { index in
                        let apart = abs(longFast - shortFast)
                        return DataCallout(index == 0 ? name(year.longest) : name(year.shortest),
                                           value: index == 0 ? String(localized: "\(PrayerYearView.duration(apart)) longer")
                                                             : String(localized: "\(PrayerYearView.duration(apart)) shorter"),
                                           color: index == 0 ? Self.long : Self.short)
                    }
                }
            }
        } header: {
            Text("WHAT IT DOES TO THE PRAYERS")
        }
    }

    private var key: some View {
        WrappingHStack(spacing: 16, lineSpacing: 6, alignment: .leading) {
            keyEntry(name(year.longest), ink: Self.long)
            keyEntry(name(year.shortest), ink: Self.short)
        }
    }

    private func keyEntry(_ words: String, ink: Color, dashed: Bool = false) -> some View {
        HStack(spacing: 6) {
            if dashed {
                Path { path in
                    path.move(to: CGPoint(x: 1, y: 4))
                    path.addLine(to: CGPoint(x: 17, y: 4))
                }
                .stroke(ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 4]))
                .frame(width: 18, height: 8)
            } else {
                Circle().fill(ink).frame(width: 9, height: 9)
            }
            Text(words).font(.caption.weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }

    /// A city that puts its clocks forward moves every prayer by that too.
    private var clockNote: String? {
        let ahead = Double(zone.secondsFromGMT(for: year.longest.noon) - zone.secondsFromGMT(for: year.shortest.noon)) / 3600
        guard ahead > 0, !year.isEven else { return nil }
        return String(localized: "Part of each move is the clock's own: it stands \(FlightFormat.duration(ahead * 3600)) ahead on the longest day.")
    }

    private func fast(_ words: String, _ hours: Double, ink: Color, most: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(words).font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(PrayerYearView.duration(hours)).font(.subheadline.weight(.semibold)).monospacedDigit()
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.07))
                    Capsule().fill(ink).frame(width: geometry.size.width * CGFloat(hours / max(most, 1)))
                }
            }
            .frame(height: 10)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: How high it climbs

    private var heightSection: some View {
        let today = year.today
        let roads: [(day: SeasonsYear.Day, name: String, ink: Color)] = [
            (year.longest, name(year.longest), Self.long), (year.shortest, name(year.shortest), Self.short), (today, String(localized: "Today"), Color.primary),
        ]
        let up = roads.flatMap { year.heights[$0.day.noon] ?? [] }.filter { $0.degrees > 0 }.map { abs($0.hour) }.max() ?? 8
        let half = min(12, up + 0.6)

        return Section {
            DataChartBlock(title: String(localized: "The sun's road across the sky"),
                           note: String(localized: "The higher the sun climbs, the longer its road and the stronger its heat.")) {
                WrappingHStack(spacing: 16, lineSpacing: 6, alignment: .leading) {
                    ForEach(roads.indices, id: \.self) { index in
                        keyEntry("\(roads[index].name) \(SymbolNumber.degrees(max(0, roads[index].day.peak), places: 0))", ink: roads[index].ink, dashed: index == 2)
                    }
                }
                Chart {
                    ForEach(roads.indices, id: \.self) { index in
                        ForEach((year.heights[roads[index].day.noon] ?? []).filter { $0.degrees > -1.5 }) { height in
                            LineMark(x: .value("Hour", height.hour), y: .value("Height", max(0, height.degrees)), series: .value("Day", index))
                                .foregroundStyle(roads[index].ink)
                                .lineStyle(StrokeStyle(lineWidth: index == 2 ? 2 : 2.5, lineCap: .round, lineJoin: .round, dash: index == 2 ? [3, 5] : []))
                        }
                    }
                    // The parts of the day under their own hours: an axis label hung to the right of its mark.
                    ForEach([-1.0, 0, 1], id: \.self) { side in
                        PointMark(x: .value("Hour", side * half * 0.72), y: .value("Height", 0))
                            .symbolSize(0)
                            .annotation(position: .bottom, spacing: 5) {
                                Text(side < 0 ? "Morning" : side > 0 ? "Evening" : "Midday")
                                    .font(.caption2).foregroundStyle(.secondary).fixedSize()
                            }
                    }
                    ForEach([0, 1], id: \.self) { index in
                        if roads[index].day.peak > 0 {
                            PointMark(x: .value("Hour", 0), y: .value("Height", roads[index].day.peak))
                                .symbol {
                                    Circle().fill(roads[index].ink).frame(width: 14, height: 14)
                                        .background(Circle().fill(roads[index].ink.opacity(0.25)).padding(-5))
                                }
                        }
                    }
                }
                .chartXScale(domain: -half...half)
                .chartYScale(domain: 0...100)
                .chartXAxis(.hidden)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [0, 30, 60, 90]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        AxisValueLabel(anchor: .trailing) {
                            if let degrees = value.as(Double.self) { Text(verbatim: SymbolNumber.degrees(degrees, places: 0)) }
                        }
                    }
                }
                .dataChartScrub { proxy, location in
                    guard let hours = year.heights[today.noon], let near = proxy.dataNearest(hours.filter { abs($0.hour) <= half }, toX: location.x, at: \.hour) else { return nil }
                    let at = near.item.hour
                    let there = roads.map { road in year.heights[road.day.noon]?.first { $0.hour == at }?.degrees ?? 0 }
                    let title = at == 0 ? String(localized: "Midday")
                        : at < 0 ? String(localized: "\(PrayerYearView.duration(-at)) before midday") : String(localized: "\(PrayerYearView.duration(at)) after midday")
                    return DataScrubPoint(id: at, x: near.x,
                                          dots: roads.indices.compactMap { index in
                                              there[index] < 0 ? nil : proxy.position(forY: there[index]).map { DataScrubPoint.Dot(y: $0, color: roads[index].ink) }
                                          },
                                          callout: DataCallout(title, lines: roads.indices.map { index in
                                              DataCallout.Line(label: roads[index].name, value: DayAndNightView.heightText(there[index]), color: roads[index].ink)
                                          }))
                }
                .padding(.bottom, 18)
                .frame(height: 220)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "The sun's road across the sky"))
                .accessibilityValue(roads.map { "\($0.name), \(DayAndNightView.heightText($0.day.peak))" }.joined(separator: "; "))
            }
        } header: {
            Text("HOW HIGH THE SUN CLIMBS")
        }
    }

    // MARK: The two easts

    #if HAS_QURAN
    /// Ibn Kathir, al-Tabari and Ma'arif al-Qur'an, all three in the app, on 55:17: the sun's rising places in
    /// summer and winter, and its setting places (read 2026-12-30).
    private var ayahSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                ScriptureQuote(quran: "55:17")
                Text("Aṭ-Ṭabarī and Ibn Kathīr explain the two as the places the sun rises and sets in summer and in winter, the two ends of the gray arcs above.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 6)
        } header: {
            Text("THE TWO SUNRISES AND THE TWO SUNSETS")
        }
    }
    #endif
}

/// Each prayer on the longest day and on the shortest.
private struct SeasonsPrayerRows: View {
    let long: PrayerYearDay
    let short: PrayerYearDay
    let names: (long: String, short: String)

    private let settings = Settings.shared

    private var rows: [DataPairRowChart.Row] {
        PrayerYear.columns.compactMap { column in
            guard let summer = long.hours[column], let winter = short.hours[column] else { return nil }
            let moved = summer - winter
            let words = abs(moved) < 1.0 / 60 ? String(localized: "The same time on both")
                : moved < 0 ? String(localized: "\(PrayerYearView.duration(-moved)) earlier on the longest day")
                : String(localized: "\(PrayerYearView.duration(moved)) later on the longest day")
            return DataPairRowChart.Row(id: column, label: settings.shownPrayerName(for: column), first: summer, second: winter,
                                        firstText: PrayerYearView.clockMinutes(summer), secondText: PrayerYearView.clockMinutes(winter),
                                        difference: words)
        }
    }

    var body: some View {
        DataPairRowChart(rows: rows, names: (names.long, names.short), colors: (SeasonsSections.long, SeasonsSections.short))
    }
}

/// Any day of the year as two pictures: the reader's latitude on the leaning Earth, and where the sun rises
/// and sets on the reader's own horizon.
private struct SeasonsSlide: View {
    let year: SeasonsYear
    let words: (SeasonsYear.Day) -> String

    @State private var index: Double
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(year: SeasonsYear, words: @escaping (SeasonsYear.Day) -> String) {
        self.year = year
        self.words = words
        _index = State(initialValue: Double(year.days.firstIndex { $0.noon == year.today.noon } ?? 0))
    }

    private var day: SeasonsYear.Day { year.days[min(max(0, Int(index.rounded())), year.days.count - 1)] }

    var body: some View {
        VStack(spacing: 10) {
            Text(verbatim: words(day))
                .font(.headline)
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2, alignment: .top) {
                card(String(localized: "Your place on the Earth, gold by day and blue by night")) {
                    Canvas { context, size in Self.earth(context, size, latitude: year.latitude, declination: day.declination) }
                }
                card(String(localized: "Your horizon from above: where the sun rises, and where it sets")) {
                    Canvas { context, size in Self.horizon(context, size, day: day, year: year) }
                }
            }
            Slider(value: $index, in: 0...Double(max(1, year.days.count - 1)), step: 1) {
                Text("Slide through the year")
            }
            .accessibilityValue(words(day))
        }
        .onChange(of: day.noon) { _ in DataScrubFeedback.step(from: AnyHashable(0), to: AnyHashable(1)) }
    }

    private func card<Picture: View>(_ caption: String, @ViewBuilder picture: () -> Picture) -> some View {
        VStack(spacing: 8) {
            picture()
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 220)
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityHidden(true)
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(10)
        .contentSurface(rectangle: true, interactive: false)
    }

    /// Seen from the side with the sun to the left, so the Earth's axis leans by exactly as much as the sun
    /// stands north or south of the equator, and the edge of night cuts the reader's latitude at sunrise.
    private static func earth(_ context: GraphicsContext, _ size: CGSize, latitude: Double, declination: Double) {
        let radius = min(size.width, size.height) * 0.36, center = CGPoint(x: size.width * 0.56, y: size.height / 2)
        let lean = declination * .pi / 180, place = latitude * .pi / 180
        // Toward the north pole, and along a line of latitude toward the sun.
        let north = CGVector(dx: -sin(lean), dy: -cos(lean)), sunward = CGVector(dx: -cos(lean), dy: sin(lean))
        func point(_ latitude: Double, _ along: Double) -> CGPoint {
            CGPoint(x: center.x + radius * (north.dx * sin(latitude) + sunward.dx * cos(latitude) * along),
                    y: center.y + radius * (north.dy * sin(latitude) + sunward.dy * cos(latitude) * along))
        }
        func stroke(_ from: CGPoint, _ to: CGPoint, _ color: Color, _ width: CGFloat, dash: [CGFloat] = []) {
            var path = Path()
            path.move(to: from)
            path.addLine(to: to)
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, dash: dash))
        }

        // The sun's light, coming in level from the left.
        for step in [-0.62, -0.2, 0.22, 0.64] {
            stroke(CGPoint(x: 4, y: center.y + radius * step), CGPoint(x: center.x - radius * 1.16, y: center.y + radius * step), SeasonsSections.long.opacity(0.75), 1.5, dash: [1, 5])
        }
        stroke(CGPoint(x: center.x + north.dx * radius * 1.24, y: center.y + north.dy * radius * 1.24),
               CGPoint(x: center.x - north.dx * radius * 1.24, y: center.y - north.dy * radius * 1.24), Color.primary.opacity(0.5), 1.5)

        let globe = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        context.fill(globe, with: .linearGradient(Gradient(colors: [Color(red: 0.36, green: 0.62, blue: 0.80), Color(red: 0.20, green: 0.42, blue: 0.62)]),
                                                  startPoint: CGPoint(x: center.x - radius, y: center.y), endPoint: CGPoint(x: center.x + radius, y: center.y)))
        var night = context
        night.clip(to: globe)
        night.fill(Path(CGRect(x: center.x, y: center.y - radius, width: radius, height: radius * 2)), with: .color(.black.opacity(0.58)))
        stroke(point(0, 1), point(0, -1), .white.opacity(0.35), 1, dash: [3, 3])

        // The reader's latitude, gold where it is in the light. The edge of night crosses it at `edge`.
        let edge = min(1, max(-1, -tan(lean) * tan(place)))
        if edge > -1 { stroke(point(place, -1), point(place, edge), Color(red: 0.55, green: 0.72, blue: 1), 4) }
        if edge < 1 { stroke(point(place, 1), point(place, edge), Color(red: 1, green: 0.80, blue: 0.30), 4) }
        context.draw(Text(String(localized: "N")).font(.system(size: 10, weight: .bold)).foregroundColor(.secondary),
                     at: CGPoint(x: center.x + north.dx * radius * 1.38, y: center.y + north.dy * radius * 1.38))
    }

    /// The horizon as a circle, north at the top: the light's side of it, the two places of the sun, and faint on
    /// the rim everywhere it rises and sets through the year.
    private static func horizon(_ context: GraphicsContext, _ size: CGSize, day: SeasonsYear.Day, year: SeasonsYear) {
        let radius = min(size.width, size.height) * 0.36, center = CGPoint(x: size.width / 2, y: size.height / 2)
        func point(_ azimuth: Double, _ reach: CGFloat = 1) -> CGPoint {
            CGPoint(x: center.x + radius * reach * sin(azimuth * .pi / 180), y: center.y - radius * reach * cos(azimuth * .pi / 180))
        }
        /// Round the rim from one direction to another, clockwise as a compass counts.
        func arc(_ from: Double, _ to: Double) -> Path {
            Path { path in
                let turn = to >= from ? to - from : to - from + 360, steps = max(2, Int(turn / 3))
                for step in 0...steps {
                    let at = point(from + turn * Double(step) / Double(steps))
                    if step == 0 { path.move(to: at) } else { path.addLine(to: at) }
                }
            }
        }
        let circle = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        context.fill(circle, with: .color(Color.primary.opacity(0.05)))

        if let rise = day.riseAzimuth, let set = day.setAzimuth {
            // The sun passes south of overhead where its midday stands south of it, and round by the north otherwise.
            let bySouth = day.declination < year.latitude
            var light = bySouth ? arc(rise, set) : arc(set, rise)
            light.addLine(to: center)
            light.closeSubpath()
            context.fill(light, with: .color(SeasonsSections.long.opacity(0.28)))
        } else if day.light >= 24 {
            context.fill(circle, with: .color(SeasonsSections.long.opacity(0.28)))
        }
        context.stroke(circle, with: .color(Color.primary.opacity(0.25)), lineWidth: 1)
        for (a, b) in [(year.june.riseAzimuth, year.december.riseAzimuth), (year.december.setAzimuth, year.june.setAzimuth)] {
            if let a, let b { context.stroke(arc(a, b), with: .color(Color.primary.opacity(0.3)), style: StrokeStyle(lineWidth: 6, lineCap: .round)) }
        }
        for azimuth in [day.riseAzimuth, day.setAzimuth].compactMap({ $0 }) {
            let at = point(azimuth)
            context.fill(Path(ellipseIn: CGRect(x: at.x - 11, y: at.y - 11, width: 22, height: 22)), with: .color(SeasonsSections.long.opacity(0.3)))
            context.fill(Path(ellipseIn: CGRect(x: at.x - 6.5, y: at.y - 6.5, width: 13, height: 13)), with: .color(SeasonsSections.long))
        }
        let names = [String(localized: "N"), String(localized: "E"),
                     String(localized: "S"), String(localized: "W")]
        for (index, name) in names.enumerated() {
            context.draw(Text(verbatim: name).font(.system(size: 11, weight: .bold)).foregroundColor(.secondary), at: point(Double(index) * 90, 1.28))
        }
    }
}
#endif
