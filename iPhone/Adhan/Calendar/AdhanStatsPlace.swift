#if os(iOS)
import SwiftUI
import Charts
import CoreLocation

// Adhan Stats for any city, and two of them side by side (Abu, 2026-12-21: "For adhan stats let me change
// location to whatever I want and allow me to compare too").
//
// The page only LOOKS at the city: the prayer list, the notifications and the widgets keep the reader's own
// place. A city is read as City Prayer Times reads it, by its country's calculation method, and on its own
// clock. Every chart of the page writes its hours with the phone's calendar, so a city's day is handed to
// them already moved onto the phone's clock (`SunDay.shift`): 6 AM in Tokyo is drawn at 6 AM, and only the
// sun's position asks for the true moment (`SunDay.sun(at:)`).

/// A city Adhan Stats is showing.
struct StatsPlace: Equatable {
    let location: Location
    var zone: TimeZone
    /// Its country's calculation method; nil keeps the reader's.
    var method: String?

    /// "Tokyo" of "Tokyo, Japan": a column's heading.
    static func shortName(_ location: Location) -> String {
        let whole = location.displayCity
        let first = whole.split(whereSeparator: { $0 == "," || $0 == "،" }).first.map { $0.trimmingCharacters(in: .whitespaces) }
        return first ?? whole
    }

    /// The city at once and offline: its zone and its country from the nearest airport of the bundled list,
    /// or, far out at sea, the zone the sun gives.
    @MainActor
    static func at(_ location: Location) -> StatsPlace {
        let point = FlightCoordinate(latitude: location.latitude, longitude: location.longitude)
        for radius in [120_000.0, 600_000, 2_500_000] {
            guard let airport = Airports.near(point, within: radius, limit: 1).first,
                  let zone = TimeZone(identifier: airport.timeZoneID) else { continue }
            return StatsPlace(location: location, zone: zone,
                              method: Settings.shared.recommendedCalculationMethod(forCountryCode: airport.country))
        }
        let hours = Int((location.longitude / 15).rounded())
        return StatsPlace(location: location, zone: TimeZone(secondsFromGMT: hours * 3600) ?? .current, method: nil)
    }

    /// The same city as Apple's map has it, for one whose nearest airport is over a border.
    @MainActor
    func checked() async -> StatsPlace {
        let point = CLLocation(latitude: location.latitude, longitude: location.longitude)
        guard let found = try? await CLGeocoder().reverseGeocodeLocation(point).first else { return self }
        var place = self
        if let zone = found.timeZone { place.zone = zone }
        if let code = found.isoCountryCode, !code.isEmpty {
            place.method = Settings.shared.recommendedCalculationMethod(forCountryCode: code)
        }
        return place
    }

    /// How far this city's clock stands from the phone's.
    func shift(at date: Date) -> TimeInterval {
        TimeInterval(zone.secondsFromGMT(for: date) - TimeZone.current.secondsFromGMT(for: date))
    }

    static func same(_ a: Location, _ b: Location) -> Bool {
        abs(a.latitude - b.latitude) < 0.01 && abs(a.longitude - b.longitude) < 0.01
    }

    static func symbol(_ location: Location) -> String {
        if same(location, sacred[0]) { return "makkah" }
        if same(location, sacred[1]) { return "madinah" }
        return "building.2"
    }

    /// The three sacred mosques' cities, offered beside the reader's saved ones.
    static let sacred: [Location] = [
        Location(city: String(localized: "Makkah"), latitude: 21.4225, longitude: 39.8262),
        Location(city: String(localized: "Madinah"), latitude: 24.4672, longitude: 39.6111),
        Location(city: String(localized: "Al-Quds"), latitude: 31.7780, longitude: 35.2354),
    ]
}

/// The page's two choices, a row each: whose day it is, and what it is set beside.
struct StatsPlaceSection: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var live = LiveState.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.colorScheme) private var colorScheme

    /// The city shown; nil for the reader's own place.
    @Binding var place: StatsPlace?
    /// The city beside it; nil for none.
    @Binding var other: StatsPlace?

    private enum Choice: String, Identifiable {
        case place, other
        var id: String { rawValue }
    }

    @State private var choosing: Choice?

    var body: some View {
        Section {
            Menu {
                if live.currentLocation != nil {
                    choice(String(localized: "My Location"), icon: "location", isOn: place == nil) { place = nil }
                }
                cities(chosen: place?.location, except: live.currentLocation) { choose($0, for: .place) }
                mapButton(.place)
            } label: {
                row(title: String(localized: "Place"), icon: "mappin.and.ellipse",
                    value: place?.location.displayCity ?? live.currentLocation?.displayCity ?? String(localized: "Not Set"),
                    caption: place.map(clock))
            }
            Menu {
                choice(String(localized: "None"), icon: "circle.slash", isOn: other == nil) { other = nil }
                if let mine = live.currentLocation, let place, !StatsPlace.same(mine, place.location) {
                    choice(String(localized: "My Location"), icon: "location",
                           isOn: other.map { StatsPlace.same($0.location, mine) } ?? false) {
                        other = StatsPlace(location: mine, zone: .current, method: nil)
                    }
                }
                cities(chosen: other?.location, except: place?.location ?? live.currentLocation) { choose($0, for: .other) }
                mapButton(.other)
            } label: {
                row(title: String(localized: "Compare With"), icon: "arrow.left.arrow.right",
                    value: other?.location.displayCity ?? String(localized: "None"),
                    caption: other.map(clock))
            }
        } header: {
            Text("PLACE")
        } footer: {
            if place != nil || other != nil {
                Text("A city's times follow its own clock and its country's calculation method. Your own prayer times stay as they are.")
            }
        }
        .sheet(item: $choosing) { choice in
            MapView(choosingPrayerTimes: true, onSelectCity: { location in
                choosing = nil
                choose(location, for: choice)
            })
            .environmentObject(settings)
            .smallMediumSheetPresentation(startLarge: true)
        }
        #if DEBUG
        // "-statsPlace Tokyo:35.68:139.69" and "-statsCompare Makkah:21.42:39.83", for screenshots.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            func city(_ flag: String) -> Location? {
                guard let index = args.firstIndex(of: flag), args.indices.contains(index + 1) else { return nil }
                let parts = args[index + 1].split(separator: ":")
                guard parts.count == 3, let latitude = Double(parts[1]), let longitude = Double(parts[2]) else { return nil }
                return Location(city: String(parts[0]), latitude: latitude, longitude: longitude)
            }
            if place == nil, let found = city("-statsPlace") { choose(found, for: .place) }
            if other == nil, let found = city("-statsCompare") { choose(found, for: .other) }
        }
        #endif
    }

    // MARK: The menus

    /// The reader's saved cities, then the three sacred ones, each once. `except`: the one already offered
    /// as My Location, or the one a second city would stand beside.
    @ViewBuilder
    private func cities(chosen: Location?, except: Location?, pick: @escaping (Location) -> Void) -> some View {
        let isOffered: (Location) -> Bool = { city in except.map { !StatsPlace.same($0, city) } ?? true }
        let saved = Array(([settings.homeLocation].compactMap { $0 } + settings.favoriteLocations).reduce(into: [Location]()) { list, next in
            if !list.contains(where: { StatsPlace.same($0, next) }), isOffered(next) { list.append(next) }
        }.prefix(8))
        let sacred = StatsPlace.sacred.filter { city in isOffered(city) && !saved.contains { StatsPlace.same($0, city) } }
        let groups = [saved, sacred].filter { !$0.isEmpty }
        ForEach(groups.indices, id: \.self) { index in
            Section {
                ForEach(groups[index].indices, id: \.self) { row in
                    let city = groups[index][row]
                    choice(city.displayCity, icon: StatsPlace.symbol(city), isOn: chosen.map { StatsPlace.same($0, city) } ?? false) { pick(city) }
                }
            }
        }
    }

    private func choice(_ title: String, icon: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.25)) { action() }
        } label: {
            if isOn {
                Label(title, systemImage: "checkmark")
            } else if let city = SacredCitySign.City(rawValue: icon) {
                Label { Text(verbatim: title) } icon: { SacredCitySign(city).picture(colorScheme) }
            } else {
                Label(title, systemImage: icon)
            }
        }
    }

    private func mapButton(_ choice: Choice) -> some View {
        Section {
            Button {
                settings.hapticFeedback()
                choosing = choice
            } label: {
                Label("Choose Another City", systemImage: "magnifyingglass")
            }
        }
    }

    /// The city at once, then once more when the map has answered.
    private func choose(_ location: Location, for choice: Choice) {
        func set(_ value: StatsPlace) {
            switch choice {
            case .place: place = value
            case .other: other = value
            }
        }
        let first = StatsPlace.at(location)
        withAnimation(.easeInOut(duration: 0.25)) {
            set(first)
            // A city is never set beside itself.
            if choice == .place, let beside = other, StatsPlace.same(beside.location, location) { other = nil }
            if choice == .other, let shown = place?.location ?? live.currentLocation, StatsPlace.same(shown, location) { other = nil }
        }
        Task { @MainActor in
            let checked = await first.checked()
            let current = choice == .place ? place : other
            if checked != first, current == first { set(checked) }
        }
    }

    // MARK: The rows

    /// "9:41 AM there now", under the city's row.
    private func clock(_ place: StatsPlace) -> String {
        String(localized: "\(settings.formatDate(Date(), in: place.zone)) there now")
    }

    private func row(title: String, icon: String, value: String, caption: String?) -> some View {
        SettingsRowLabel(title: title, systemImage: icon, subtitle: caption, value: value, valueTint: appearance.accent,
                         accessory: AnyView(Image(systemName: "chevron.up.chevron.down")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(appearance.accent)
                            .accessibilityHidden(true)))
            .contentShape(Rectangle())
    }
}

// MARK: - Side by side

/// Whose line is whose where two cities share a chart: the first in the accent, the second dashed and
/// grey, so the two part without color.
struct StatsCityKey: View {
    let first: String
    let second: String

    static let secondInk = Color.primary.opacity(0.6)

    static func stroke(second: Bool) -> StrokeStyle {
        StrokeStyle(lineWidth: second ? 2 : 2.5, lineCap: .round, lineJoin: .round, dash: second ? [4, 5] : [])
    }

    /// A length of the line itself.
    struct Swatch: View {
        let second: Bool
        @Environment(\.appearance) private var appearance

        var body: some View {
            Path { path in
                path.move(to: CGPoint(x: 1, y: 4))
                path.addLine(to: CGPoint(x: 21, y: 4))
            }
            .stroke(second ? StatsCityKey.secondInk : appearance.accent, style: StatsCityKey.stroke(second: second))
            .frame(width: 22, height: 8)
            .accessibilityHidden(true)
        }
    }

    var body: some View {
        WrappingHStack(spacing: 16, lineSpacing: 6, alignment: .leading) {
            entry(first, second: false)
            entry(second, second: true)
        }
    }

    private func entry(_ name: String, second: Bool) -> some View {
        HStack(spacing: 6) {
            Swatch(second: second)
            Text(verbatim: name).font(.caption.weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }
}

/// Two cities' days on one clock: the sun's height hour by hour, then every time and length beside the
/// other's. Each city keeps its own hours, so the two days stand noon under noon whatever the zones.
struct StatsComparison: View {
    let place: String
    let day: SunDay
    let other: String
    let otherDay: SunDay
    /// How many hours the other city's clock runs ahead of the first's.
    let hoursAhead: Double

    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Row: Identifiable {
        let id: String
        let name: String
        let first: String
        let second: String
    }

    var body: some View {
        Section {
            DataChartBlock(title: String(localized: "How high the sun is"),
                           note: String(localized: "Each city on its own clock, midnight to midnight.")) {
                VStack(alignment: .leading, spacing: 10) {
                    StatsCityKey(first: place, second: other)
                    chart
                }
            }
            table
                .padding(.vertical, 6)
        } header: {
            Text("SIDE BY SIDE")
        } footer: {
            Text(verbatim: summary)
        }
    }

    // MARK: The two curves

    /// A day's sun every ten minutes from its midnight, by the hour of its own clock.
    private static func curve(_ day: SunDay) -> [DataPoint] {
        stride(from: 0.0, through: 24, by: 1.0 / 6).map { hour in
            DataPoint(x: hour, y: day.sun(at: day.anchor.addingTimeInterval(hour * 3600)).altitude)
        }
    }

    private var chart: some View {
        let first = Self.curve(day), second = Self.curve(otherDay)
        let heights = (first + second).map(\.y)
        let low = ((heights.min() ?? -60) / 30).rounded(.down) * 30
        let high = ((heights.max() ?? 60) / 30).rounded(.up) * 30
        let accent = appearance.accent
        return Chart {
            ForEach(first) { point in
                AreaMark(x: .value("Hour", point.x), yStart: .value("Horizon", 0), yEnd: .value("Height", max(point.y, 0)))
                    .foregroundStyle(accent.opacity(0.14))
            }
            RuleMark(y: .value("Horizon", 0))
                .foregroundStyle(Color.secondary)
                .lineStyle(StrokeStyle(lineWidth: 1))
            ForEach(second) { point in
                LineMark(x: .value("Hour", point.x), y: .value("Height", point.y), series: .value("City", "second"))
                    .foregroundStyle(StatsCityKey.secondInk)
                    .lineStyle(StatsCityKey.stroke(second: true))
            }
            ForEach(first) { point in
                LineMark(x: .value("Hour", point.x), y: .value("Height", point.y), series: .value("City", "first"))
                    .foregroundStyle(accent)
                    .lineStyle(StatsCityKey.stroke(second: false))
            }
        }
        .chartXScale(domain: 0...24)
        .chartYScale(domain: low...high)
        .chartXAxis {
            AxisMarks(values: [0.0, 6, 12, 18, 24]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                if let hour = value.as(Double.self), hour > 0, hour < 24 {
                    AxisValueLabel { Text(clockHour(hour)) }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: Array(stride(from: low, through: high, by: 30))) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let degrees = value.as(Double.self) { Text(verbatim: "\(Int(degrees).formatted())°") }
                }
            }
        }
        // The same hour in both cities: how high the sun stands in each.
        .dataChartScrub { proxy, location in
            guard let near = proxy.dataNearest(first, toX: location.x, at: \.x),
                  let beside = second.first(where: { abs($0.x - near.item.x) < 0.01 }) else { return nil }
            let time = settings.formatDate(day.anchor.addingTimeInterval(near.item.x * 3600))
            return DataScrubPoint(
                id: near.item.x, x: near.x,
                dots: [(near.item.y, accent), (beside.y, StatsCityKey.secondInk)].compactMap { height, color in
                    proxy.position(forY: height).map { DataScrubPoint.Dot(y: $0, color: color) }
                },
                callout: DataCallout(time, lines: [
                    DataCallout.Line(label: place, value: DayAndNightView.heightText(near.item.y), color: accent),
                    DataCallout.Line(label: other, value: DayAndNightView.heightText(beside.y), color: StatsCityKey.secondInk),
                ])
            )
        }
        .frame(height: 200)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How high the sun is"))
        .accessibilityValue("\(place): \(DayAndNightView.heightText(first.map(\.y).max() ?? 0)); \(other): \(DayAndNightView.heightText(second.map(\.y).max() ?? 0))")
    }

    private func clockHour(_ hour: Double) -> String {
        ClockFormat.hour(day.anchor.addingTimeInterval(hour * 3600))
    }

    // MARK: The figures

    private var rows: [Row] {
        var rows: [Row] = []
        for marker in day.markers {
            guard let beside = otherDay.marker(marker.key) else { continue }
            rows.append(Row(id: marker.key, name: marker.name, first: settings.formatDate(marker.date),
                            second: settings.formatDate(beside.date)))
        }
        for span in day.spans {
            guard let beside = otherDay.spans.first(where: { $0.key == span.key }) else { continue }
            // The last third is a time to rise for, the rest are lengths.
            let isTime = span.key == "lastThird"
            func text(_ span: SunDay.Span) -> String {
                isTime ? settings.formatDate(span.start) : PrayerYearView.duration(span.end.timeIntervalSince(span.start) / 3600)
            }
            rows.append(Row(id: span.key, name: span.title, first: text(span), second: text(beside)))
        }
        func highest(_ day: SunDay) -> String {
            let top = Self.curve(day).map(\.y).max() ?? 0
            return "\(Int(top.rounded()).formatted())°"
        }
        rows.append(Row(id: "highest", name: String(localized: "Highest Sun"), first: highest(day), second: highest(otherDay)))
        if let qibla = day.qibla, let beside = otherDay.qibla {
            rows.append(Row(id: "qibla", name: String(localized: "Qiblah"), first: GlanceCard.bearingText(qibla),
                            second: GlanceCard.bearingText(beside)))
        }
        return rows
    }

    @ViewBuilder
    private var table: some View {
        if typeSize.isAccessibilitySize {
            stacked
        } else {
            ShrinkTogether { grid } fallback: { stacked }
        }
    }

    private var grid: some View {
        Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 9) {
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                    .gridColumnAlignment(.leading)
                    .accessibilityHidden(true)
                heading(place, second: false)
                heading(other, second: true)
            }
            ForEach(rows) { row in
                Divider().gridCellUnsizedAxes(.horizontal)
                GridRow {
                    Text(verbatim: row.name)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    figure(row.first)
                    figure(row.second)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func heading(_ name: String, second: Bool) -> some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text(verbatim: name)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
            StatsCityKey.Swatch(second: second)
        }
        .frame(maxWidth: 120, alignment: .trailing)
    }

    private func figure(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
    }

    /// A row a figure, one city's under the other's, for the largest text.
    private var stacked: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: row.name).font(.subheadline).foregroundStyle(.secondary)
                    ForEach([(place, row.first), (other, row.second)], id: \.0) { name, value in
                        HStack(alignment: .firstTextBaseline) {
                            Text(verbatim: name).font(.subheadline)
                            Spacer(minLength: 8)
                            Text(verbatim: value).font(.subheadline.weight(.semibold)).monospacedDigit()
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: In words

    private func length(_ key: String, _ day: SunDay) -> Double? {
        day.spans.first { $0.key == key }.map { $0.end.timeIntervalSince($0.start) / 3600 }
    }

    /// "6 hours", "55 minutes": a length inside a sentence.
    private func inWords(_ hours: Double) -> String {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.allowedUnits = [.hour, .minute]
        formatter.zeroFormattingBehavior = .dropAll
        return formatter.string(from: (hours * 60).rounded() * 60) ?? PrayerYearView.duration(hours)
    }

    private var summary: String {
        var parts: [String] = []
        if abs(hoursAhead) < 0.01 {
            parts.append(String(localized: "\(place) and \(other) are on the same clock."))
        } else {
            let gap = inWords(abs(hoursAhead))
            parts.append(hoursAhead > 0
                         ? String(localized: "The clock in \(other) is \(gap) ahead of \(place).")
                         : String(localized: "The clock in \(other) is \(gap) behind \(place)."))
        }
        if let here = length("fasting", day), let there = length("fasting", otherDay) {
            let gap = there - here
            if abs(gap) * 60 < 1 {
                parts.append(String(localized: "A fast is as long in both."))
            } else {
                let text = inWords(abs(gap))
                parts.append(gap > 0
                             ? String(localized: "A fast there is \(text) longer today.")
                             : String(localized: "A fast there is \(text) shorter today."))
            }
        }
        return parts.joined(separator: " ")
    }
}
#endif
