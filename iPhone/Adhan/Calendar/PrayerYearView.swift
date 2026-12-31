#if os(iOS)
import SwiftUI
import Charts

// The year's prayer times as one picture (Abu, 2026-12-06: "add diagrams and whatnot to other places
// too everywhere"). The Prayer Calendar is thirteen months of rows; this is the same thirteen months as
// lines, opened from the chart button beside its Share. Every time is the one the calendar's own rows
// print for that day (`Settings.getPrayerTimes`), read every third day, so the picture and the table
// always agree. A clock change shows as the step it is: the clock moved, the sun did not.

/// One day of the year, its times as hours after midnight on the phone's clock.
struct PrayerYearDay: Identifiable {
    let date: Date
    /// By the calendar's column names: "Fajr", "Shurooq", "Dhuhr" (Jumuah on a Friday), "Asr",
    /// "Maghrib", "Isha". A time the sun never gives (a polar night) is missing. An evening that passes midnight
    /// is over 24.
    let hours: [String: Double]
    /// Fajr to Maghrib, in hours, measured between the two moments (a clock change in between does
    /// not lengthen it).
    let fast: Double?
    var id: Date { date }
}

struct PrayerYear {
    var days: [PrayerYearDay] = []
    /// Ramadan's expected first and last days within the span, the Hijri offset applied.
    var ramadan: ClosedRange<Date>?

    static let columns = ["Fajr", "Shurooq", "Dhuhr", "Asr", "Maghrib", "Isha"]

    /// A day's hours with an evening that passes midnight carried on past 24: "00:20" is 24.33, so in the far
    /// north's summer the Isha line goes on up instead of dropping to the foot of the chart.
    static func carryingEveningPastMidnight(_ hours: [String: Double]) -> [String: Double] {
        guard let noon = hours["Dhuhr"] else { return hours }
        var carried = hours
        for name in ["Maghrib", "Isha"] {
            if let hour = hours[name], hour < noon { carried[name] = hour + 24 }
        }
        return carried
    }

    var longestFast: PrayerYearDay? { days.filter { $0.fast != nil }.max { $0.fast! < $1.fast! } }
    var shortestFast: PrayerYearDay? { days.filter { $0.fast != nil }.min { $0.fast! < $1.fast! } }

    /// The fasts of Ramadan's days in the samples: shortest and longest.
    var ramadanFasts: ClosedRange<Double>? {
        guard let ramadan else { return nil }
        let fasts = days.filter { ramadan.contains($0.date) }.compactMap(\.fast)
        guard let low = fasts.min(), let high = fasts.max() else { return nil }
        return low...high
    }

    /// From the 1st of this month, thirteen months, every third day. `getPrayerTimes` is main-thread
    /// only (its cache is), so this stays on the main actor and yields every ten days, as the
    /// calendar's own month builder does. `place` is another city, on its own clock and by its country's
    /// method (Adhan Stats); nil is the reader's own.
    @MainActor
    static func make(settings: Settings, place: StatsPlace? = nil) async -> PrayerYear {
        var year = PrayerYear()
        let calendar = Calendar.current
        var clock = calendar
        if let place { clock.timeZone = place.zone }
        guard let location = place?.location ?? settings.currentLocation else { return year }
        let today = Date()
        guard let start = calendar.date(from: calendar.dateComponents([.year, .month], from: today)),
              let end = calendar.date(byAdding: .month, value: 13, to: start) else { return year }

        var date = start
        var step = 0
        while date < end {
            guard !Task.isCancelled else { return year }
            if let day = day(date, settings: settings, location: location, method: place?.method, clock: clock) { year.days.append(day) }
            step += 1
            if step % 10 == 0 { await Task.yield() }
            guard let next = calendar.date(byAdding: .day, value: 3, to: date) else { break }
            date = next
        }
        year.ramadan = ramadan(between: start, and: end, offset: settings.hijriOffset)
        return year
    }

    /// One day's times as the calendar's own rows have them, on `clock`'s time zone.
    @MainActor
    static func day(_ date: Date, settings: Settings, location: Location, method: String?, clock: Calendar) -> PrayerYearDay? {
        guard let prayers = settings.getPrayerTimes(for: date, at: location, fullPrayers: true, calculationOverride: method) else { return nil }
        var hours: [String: Double] = [:]
        var moments: [String: Date] = [:]
        for prayer in prayers {
            let name = prayer.nameTransliteration == "Jumuah" ? "Dhuhr" : prayer.nameTransliteration
            guard columns.contains(name) else { continue }
            let parts = clock.dateComponents([.hour, .minute], from: prayer.time)
            hours[name] = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
            moments[name] = prayer.time
        }
        let fast = moments["Fajr"].flatMap { fajr in
            moments["Maghrib"].map { $0.timeIntervalSince(fajr) / 3600 }
        }
        return PrayerYearDay(date: date, hours: carryingEveningPastMidnight(hours), fast: fast)
    }

    /// The first Ramadan that begins inside the span, as the Umm al-Qura calendar expects it, moved by
    /// the user's Hijri offset (their Hijri date is the Gregorian one plus the offset, so 1 Ramadan
    /// falls `offset` days earlier on the Gregorian side).
    static func ramadan(between start: Date, and end: Date, offset: Int) -> ClosedRange<Date>? {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = .autoupdatingCurrent
        let gregorian = Calendar.current
        let firstYear = hijri.component(.year, from: start)
        for year in firstYear...(firstYear + 1) {
            guard let first = hijri.date(from: DateComponents(year: year, month: 9, day: 1)),
                  let shawwal = hijri.date(from: DateComponents(year: year, month: 10, day: 1)),
                  let begin = gregorian.date(byAdding: .day, value: -offset, to: first),
                  let after = gregorian.date(byAdding: .day, value: -offset, to: shawwal),
                  let last = gregorian.date(byAdding: .day, value: -1, to: after) else { continue }
            if begin >= start, begin < end { return begin...last }
        }
        return nil
    }
}

struct PrayerYearView: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @ObservedObject private var live = LiveState.shared
    /// For Time Format, which its axes are written in.
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    /// The city shown, nil for the reader's own place, and the one whose fasts stand beside its.
    var place: StatsPlace? = nil
    var other: StatsPlace? = nil

    @State private var year: PrayerYear?
    @State private var otherYear: PrayerYear?
    /// What `year` was worked out from (`Settings.prayerDaysStamp`).
    @State private var builtFrom: [String]?

    private var shown: Location? { place?.location ?? live.currentLocation }

    private var stamp: [String] { settings.prayerDaysStamp(at: shown) }

    var body: some View {
        List {
            ResourceHeroSection(ResourceHero(
                eyebrow: String(localized: "THE YEAR IN PRAYER TIMES"),
                systemImage: "chart.xyaxis.line",
                headline: shown?.city.isEmpty == false
                    ? String(localized: "\(shown?.displayCity ?? "") through the seasons")
                    : String(localized: "Your prayer times through the seasons"),
                message: String(localized: "The calendar's thirteen months as lines, one point every third day. The prayers follow the sun, so they slide through the year: the summer stretches the day and the fast, the winter squeezes them. A clock change shows as a step: the clock moved, not the sun.")
            ).scene("seasons").folding(.message))

            if let year, !year.days.isEmpty {
                timesSection(year)
                fastSection(year)
            } else if shown == nil {
                EmptyStateView("Prayer times need a location before a calendar can be built.", symbol: "location.slash")
            }
        }
        .applyConditionalListStyle()
        .themedListRowBackground()
        .navigationTitle("The Year in Prayer Times")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: stamp) {
            guard shown != nil, builtFrom != stamp else { return }
            let built = await PrayerYear.make(settings: settings, place: place)
            var beside: PrayerYear?
            if let other { beside = await PrayerYear.make(settings: settings, place: other) }
            // Cut short by a newer location or method: that one's own pass draws the chart.
            guard !Task.isCancelled else { return }
            year = built
            otherYear = beside
            builtFrom = stamp
        }
    }

    // MARK: Times

    private func name(_ column: String) -> String {
        settings.shownPrayerName(for: column)
    }

    private func timesSection(_ year: PrayerYear) -> some View {
        let accent = appearance.accent
        let today = Calendar.current.startOfDay(for: Date())
        let lines = PrayerYear.columns.filter { $0 != "Shurooq" }
        // Room after the last day for each line's name.
        let last = year.days.last?.date ?? today
        let edge = Calendar.current.date(byAdding: .day, value: 64, to: last) ?? last
        let first = year.days.first?.date ?? today
        let all = year.days.flatMap { $0.hours.values }
        let low = max(0, floor((all.min() ?? 4) - 0.5))
        let latest = all.max() ?? 22
        let high = latest > 24 ? ceil(latest + 0.5) : min(24, ceil(latest + 0.5))

        return Section {
            DataChartBlock(title: String(localized: "Each prayer's time, month by month"),
                           note: String(localized: "The shaded band is daylight, from sunrise to Maghrib. The line marks today.")) {
                Chart {
                    if let ramadan = year.ramadan {
                        RectangleMark(xStart: .value("Start", ramadan.lowerBound), xEnd: .value("End", ramadan.upperBound),
                                      yStart: .value("Low", low), yEnd: .value("High", high))
                            .foregroundStyle(accent.opacity(0.09))
                            .annotation(position: .overlay, alignment: .top, spacing: 2) {
                                // Wider than its month: one line, spilling either side.
                                Text("Ramadan")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .fixedSize()
                            }
                    }
                    ForEach(year.days) { day in
                        if let rise = day.hours["Shurooq"], let set = day.hours["Maghrib"] {
                            AreaMark(x: .value("Day", day.date), yStart: .value("Sunrise", rise), yEnd: .value("Maghrib", set))
                                .foregroundStyle(accent.opacity(0.13))
                        }
                    }
                    ForEach(lines, id: \.self) { column in
                        ForEach(year.days) { day in
                            if let hour = day.hours[column] {
                                LineMark(x: .value("Day", day.date), y: .value("Time", hour), series: .value("Prayer", column))
                                    .foregroundStyle(accent)
                                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                                    .interpolationMethod(.monotone)
                            }
                        }
                    }
                    // Each line's name just past its last day (a line's own annotation drew nothing),
                    // and sunrise, the band's lower edge, in grey.
                    if let end = year.days.last {
                        ForEach(PrayerYear.columns, id: \.self) { column in
                            if let hour = end.hours[column] {
                                PointMark(x: .value("Day", end.date), y: .value("Time", hour))
                                    .symbolSize(0)
                                    .annotation(position: .trailing, alignment: .leading, spacing: 4) {
                                        Text(name(column))
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(column == "Shurooq" ? Color.secondary : Color.primary)
                                            .fixedSize()
                                    }
                            }
                        }
                    }
                    RuleMark(x: .value("Today", today))
                        .foregroundStyle(Color.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                .chartXScale(domain: first...edge)
                .chartYScale(domain: low...high)
                .chartXAxis {
                    // No month past the last day: the room there is for the lines' names.
                    AxisMarks(values: .stride(by: .month, count: 2)) { value in
                        if let date = value.as(Date.self), date <= last {
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            AxisValueLabel(format: .dateTime.month(.abbreviated), anchor: .topLeading)
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: stride(from: ceil(low / 3) * 3, through: high, by: 3).map { $0 }) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        AxisValueLabel(anchor: .trailing) {
                            if let hour = value.as(Double.self) { Text(Self.clock(hour)) }
                        }
                    }
                }
                // The day under the finger and every time on it, sunrise in grey as its band edge is.
                .dataChartScrub { proxy, location in
                    guard let near = proxy.dataNearest(year.days, toX: location.x, at: \.date) else { return nil }
                    let day = near.item
                    let shown = PrayerYear.columns.filter { day.hours[$0] != nil }
                    let ink: (String) -> Color = { $0 == "Shurooq" ? Color.secondary : accent }
                    return DataScrubPoint(
                        id: day.date, x: near.x,
                        dots: shown.compactMap { column in
                            proxy.position(forY: day.hours[column] ?? 0).map { DataScrubPoint.Dot(y: $0, color: ink(column)) }
                        },
                        callout: DataCallout(day.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year()),
                                             lines: shown.map { column in
                                                 DataCallout.Line(label: name(column), value: Self.clockMinutes(day.hours[column] ?? 0),
                                                                  color: ink(column))
                                             })
                    )
                }
                .frame(height: 300)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Prayer times through the year"))
                .accessibilityValue(spokenRange(year))
            }
        } header: {
            Text("THROUGH THE YEAR")
        }
    }

    /// For VoiceOver: each prayer's earliest and latest time across the span.
    private func spokenRange(_ year: PrayerYear) -> String {
        PrayerYear.columns.compactMap { column -> String? in
            let hours = year.days.compactMap { $0.hours[column] }
            guard let low = hours.min(), let high = hours.max() else { return nil }
            return String(localized: "\(name(column)) from \(Self.clock(low)) to \(Self.clock(high))")
        }.joined(separator: "; ")
    }

    // MARK: Fast

    private func fastSection(_ year: PrayerYear) -> some View {
        let accent = appearance.accent
        let today = Calendar.current.startOfDay(for: Date())
        // The times chart's span, its room for names included, so the months stand one above the other.
        let first = year.days.first?.date ?? today
        let last = year.days.last?.date ?? today
        let edge = Calendar.current.date(byAdding: .day, value: 64, to: last) ?? last
        let span = max(edge.timeIntervalSince(first), 1)
        // The other city's fasts, when the page came from a comparison.
        let beside = (otherYear?.days ?? []).filter { $0.fast != nil }
        let fasts = (year.days + beside).compactMap(\.fast)
        let low = max(0, floor((fasts.min() ?? 10) - 1))
        let high = ceil((fasts.max() ?? 16) + 1)
        let longest = year.longestFast
        let shortest = year.shortestFast

        return Section {
            DataChartBlock(title: String(localized: "Hours from Fajr to Maghrib"),
                           note: fastNote(year)) {
                if let other, let shown, !beside.isEmpty {
                    StatsCityKey(first: StatsPlace.shortName(shown), second: StatsPlace.shortName(other.location))
                }
                Chart {
                    if let ramadan = year.ramadan {
                        RectangleMark(xStart: .value("Start", ramadan.lowerBound), xEnd: .value("End", ramadan.upperBound),
                                      yStart: .value("Low", low), yEnd: .value("High", high))
                            .foregroundStyle(accent.opacity(0.09))
                            .annotation(position: .overlay, alignment: .top, spacing: 2) {
                                // Wider than its month: one line, spilling either side.
                                Text("Ramadan")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .fixedSize()
                            }
                    }
                    ForEach(year.days) { day in
                        if let fast = day.fast {
                            AreaMark(x: .value("Day", day.date), yStart: .value("Base", low), yEnd: .value("Hours", fast))
                                .foregroundStyle(accent.opacity(0.14))
                                .interpolationMethod(.monotone)
                            LineMark(x: .value("Day", day.date), y: .value("Hours", fast), series: .value("City", "first"))
                                .foregroundStyle(accent)
                                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                                .interpolationMethod(.monotone)
                        }
                    }
                    ForEach(beside) { day in
                        LineMark(x: .value("Day", day.date), y: .value("Hours", day.fast ?? 0), series: .value("City", "second"))
                            .foregroundStyle(StatsCityKey.secondInk)
                            .lineStyle(StatsCityKey.stroke(second: true))
                            .interpolationMethod(.monotone)
                    }
                    ForEach([longest, shortest].compactMap { $0 }) { day in
                        if let fast = day.fast {
                            PointMark(x: .value("Day", day.date), y: .value("Hours", fast))
                                .foregroundStyle(accent)
                                .symbolSize(40)
                                // Above the curve, and kept inside the plot at its two ends.
                                .annotation(position: .top,
                                            alignment: day.date.timeIntervalSince(first) < span * 0.12 ? .leading
                                                : day.date.timeIntervalSince(first) > span * 0.88 ? .trailing : .center,
                                            spacing: 4) {
                                    Text(Self.duration(fast))
                                        .font(.caption2.weight(.bold))
                                        .monospacedDigit()
                                        .fixedSize()
                                }
                        }
                    }
                }
                .chartXScale(domain: first...edge)
                .chartYScale(domain: low...high)
                .chartXAxis {
                    // No month past the last day: the room there is for the lines' names.
                    AxisMarks(values: .stride(by: .month, count: 2)) { value in
                        if let date = value.as(Date.self), date <= last {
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
                    let fasting = year.days.filter { $0.fast != nil }
                    guard let near = proxy.dataNearest(fasting, toX: location.x, at: \.date),
                          let fast = near.item.fast else { return nil }
                    let title = near.item.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())
                    guard let other, let shown, let there = beside.first(where: { $0.date == near.item.date })?.fast else {
                        return DataScrubPoint(
                            id: near.item.date, x: near.x,
                            dots: proxy.position(forY: fast).map { [DataScrubPoint.Dot(y: $0, color: accent)] } ?? [],
                            callout: DataCallout(title, value: Self.duration(fast))
                        )
                    }
                    return DataScrubPoint(
                        id: near.item.date, x: near.x,
                        dots: [(fast, accent), (there, StatsCityKey.secondInk)].compactMap { hours, ink in
                            proxy.position(forY: hours).map { DataScrubPoint.Dot(y: $0, color: ink) }
                        },
                        callout: DataCallout(title, lines: [
                            DataCallout.Line(label: StatsPlace.shortName(shown), value: Self.duration(fast), color: accent),
                            DataCallout.Line(label: StatsPlace.shortName(other.location), value: Self.duration(there), color: StatsCityKey.secondInk),
                        ])
                    )
                }
                .frame(height: 190)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Hours from Fajr to Maghrib through the year"))
                .accessibilityValue(fastNote(year))
            }
        } header: {
            Text("THE LENGTH OF A FAST")
        }
    }

    private func fastNote(_ year: PrayerYear) -> String {
        var lines: [String] = []
        if let longest = year.longestFast, let fast = longest.fast {
            lines.append(String(localized: "Longest: \(Self.duration(fast)), around \(longest.date.formatted(.dateTime.month(.wide).day()))."))
        }
        if let shortest = year.shortestFast, let fast = shortest.fast {
            lines.append(String(localized: "Shortest: \(Self.duration(fast)), around \(shortest.date.formatted(.dateTime.month(.wide).day()))."))
        }
        if let ramadan = year.ramadan, let fasts = year.ramadanFasts {
            // By the civil calendar: on a phone that keeps the Umm al-Qura one this read "about Ramadan 1" (2026-12-25).
            let begins = ramadan.lowerBound.formatted(.civilMonths.month(.wide).day())
            lines.append(String(localized: "Ramadan is expected to begin about \(begins), with fasts of \(Self.duration(fasts.lowerBound)) to \(Self.duration(fasts.upperBound)). The month begins with the sighting of the moon, so the day may differ."))
        }
        return lines.joined(separator: " ")
    }

    /// 13 -> "1 PM", the hour alone.
    static func clock(_ hour: Double) -> String {
        let minutes = Int((hour * 60).rounded())
        var parts = DateComponents()
        parts.hour = (minutes / 60) % 24
        parts.minute = minutes % 60
        guard let date = Calendar.current.date(from: parts) else { return "" }
        return ClockFormat.hour(date)
    }

    /// 13.5 -> "1:30 PM": `clock` to the minute, for the callout.
    static func clockMinutes(_ hour: Double) -> String {
        let minutes = Int((hour * 60).rounded())
        var parts = DateComponents()
        parts.hour = (minutes / 60) % 24
        parts.minute = minutes % 60
        guard let date = Calendar.current.date(from: parts) else { return "" }
        return ClockFormat.string(date)
    }

    /// 13.42 -> "13 h 25 m".
    static func duration(_ hours: Double) -> String {
        let minutes = Int((hours * 60).rounded())
        return String(localized: "\(minutes / 60) h \(minutes % 60) m")
    }
}

#endif
