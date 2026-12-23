#if os(iOS) && canImport(WeatherKit) && HAS_WEATHER
import SwiftUI
import Charts

// The next twenty-four hours of weather with the prayers marked on them (Abu, 2026-12-22): how warm it will
// be at Asr, whether rain is on its way for the walk to Maghrib. The forecast already came with every
// reading; only its first hour was kept.

/// One hour of the forecast.
struct SkyWeatherHour: Codable, Equatable, Identifiable {
    let date: Date
    let temperatureC: Double
    /// 0...1
    let rainChance: Double
    let windKph: Double
    let uvIndex: Int
    let symbolName: String
    var id: Date { date }

    /// Kept beside the reading, in a file of its own that the system may drop: a forecast is worth nothing
    /// tomorrow, and it says where the reader is, so no backup should hold it.
    private static let file = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
        .appendingPathComponent("sky-weather-hours.json")

    static func kept() -> [SkyWeatherHour] {
        guard let file, let data = try? Data(contentsOf: file) else { return [] }
        return (try? JSONDecoder().decode([SkyWeatherHour].self, from: data)) ?? []
    }

    static func keep(_ hours: [SkyWeatherHour]) {
        guard let file else { return }
        if hours.isEmpty { try? FileManager.default.removeItem(at: file) } else { try? JSONEncoder().encode(hours).write(to: file, options: .atomic) }
    }

    #if DEBUG
    /// A day to go with `-fakeWeather`: warmest at three, wettest in the evening.
    static func fake(for reading: SkyWeather, now: Date = Date()) -> [SkyWeatherHour] {
        let calendar = Calendar.current
        let first = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        return (0...24).map { step in
            let date = first.addingTimeInterval(3600 * Double(step)), hour = Double(calendar.component(.hour, from: date))
            let warm = cos((hour - 15) / 24 * 2 * .pi)
            let high = max(0, 1 - abs(hour - 13) / 6.5)
            let wet = exp(-pow(hour - 18, 2) / 10)
            return SkyWeatherHour(date: date, temperatureC: reading.temperatureC - 2 + 5.5 * warm, rainChance: min(1, (reading.precipitationChance ?? 0) * 0.6 + 0.55 * wet),
                                  windKph: 9 + 8 * max(0, warm) + 4 * wet, uvIndex: Int((7 * high).rounded()), symbolName: hour > 6 && hour < 18 ? "sun.max.fill" : "moon.stars.fill")
        }
    }
    #endif
}

/// The day ahead as one chart, of whichever the reader picks.
struct WeatherDayChart: View {
    enum Reading: String, CaseIterable, Identifiable {
        case temperature, rain, wind, uv
        var id: String { rawValue }

        var title: String {
            switch self {
            case .temperature: return String(localized: "Temperature")
            case .rain: return String(localized: "Rain")
            case .wind: return String(localized: "Wind")
            case .uv: return String(localized: "UV")
            }
        }
    }

    let hours: [SkyWeatherHour]
    let prayers: [Prayer]
    /// The chart opens on the one it was left on.
    @AppStorage("weatherDayChart") private var chosen = Reading.temperature.rawValue
    @Environment(\.appearance) private var appearance

    private var reading: Reading { Reading(rawValue: chosen) ?? .temperature }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // The switch that keeps its names whole: the system's own cut "Temperature" short on a phone.
            DrawnSegmentedSwitch(label: "Weather Chart", segments: Reading.allCases.map { .init(value: $0, title: $0.title) }, selection: reading) { new in
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.25)) { chosen = new.rawValue }
            }

            DataChartBlock(title: heading, note: note) {
                WeatherDayPlot(hours: shown, reading: reading, prayers: marks, ink: ink)
                    .frame(height: 190)
                    // The prayers' symbols stand over the plot.
                    .padding(.top, 14)
            }
        }
        .padding(.vertical, 4)
    }

    private var shown: [SkyWeatherHour] {
        let now = Date()
        return Array(hours.filter { $0.date > now.addingTimeInterval(-3600) }.prefix(25))
    }

    private var marks: [Prayer] {
        guard let first = shown.first?.date, let last = shown.last?.date else { return [] }
        return prayers.filter { $0.time > first && $0.time < last }
    }

    private var ink: Color {
        switch reading {
        case .temperature: return DataPalette.categorical(1)
        case .rain: return DataPalette.categorical(0)
        case .wind: return DataPalette.categorical(2)
        case .uv: return DataPalette.categorical(6)
        }
    }

    private var heading: String {
        switch reading {
        case .temperature: return String(localized: "Temperature, the Next 24 Hours")
        case .rain: return String(localized: "Chance of Rain, the Next 24 Hours")
        case .wind: return String(localized: "Wind, the Next 24 Hours")
        case .uv: return String(localized: "UV Index, the Next 24 Hours")
        }
    }

    /// What the chart says about the next prayer: the one reason to look at the hours at all.
    private var note: String {
        guard let next = marks.first, let hour = nearest(next.time) else { return "" }
        let name = next.displayName, value = WeatherDayPlot.text(hour, reading), time = ClockFormat.string(next.time)
        switch reading {
        case .temperature: return String(localized: "\(value) at \(name), \(time).")
        case .rain: return String(localized: "\(value) chance of rain at \(name), \(time).")
        case .wind: return String(localized: "Wind of \(value) at \(name), \(time).")
        case .uv: return String(localized: "UV \(value) at \(name), \(time).")
        }
    }

    private func nearest(_ date: Date) -> SkyWeatherHour? {
        shown.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }
}

private struct WeatherDayPlot: View {
    let hours: [SkyWeatherHour]
    let reading: WeatherDayChart.Reading
    let prayers: [Prayer]
    let ink: Color

    static func value(_ hour: SkyWeatherHour, _ reading: WeatherDayChart.Reading) -> Double {
        switch reading {
        case .temperature: return Measurement(value: hour.temperatureC, unit: UnitTemperature.celsius).converted(to: UnitTemperature(forLocale: .current, usage: .weather)).value
        case .rain: return hour.rainChance * 100
        case .wind: return Measurement(value: hour.windKph, unit: UnitSpeed.kilometersPerHour).converted(to: UnitSpeed(forLocale: .current)).value
        case .uv: return Double(hour.uvIndex)
        }
    }

    static func text(_ hour: SkyWeatherHour, _ reading: WeatherDayChart.Reading) -> String {
        switch reading {
        case .temperature: return SkyWeather.temperatureText(celsius: hour.temperatureC)
        case .rain: return DataChartFormat.percent(hour.rainChance * 100, digits: 0)
        case .wind: return Measurement(value: hour.windKph, unit: UnitSpeed.kilometersPerHour)
            .formatted(.measurement(width: .abbreviated, usage: .general, numberFormatStyle: .number.precision(.fractionLength(0))))
        case .uv: return hour.uvIndex.formatted()
        }
    }

    private var domain: ClosedRange<Double> {
        let values = hours.map { Self.value($0, reading) }
        let low = values.min() ?? 0, high = values.max() ?? 1
        switch reading {
        case .temperature:
            let air = max((high - low) * 0.2, 2)
            return (low - air).rounded(.down)...(high + air * 1.6).rounded(.up)
        case .rain: return 0...100
        case .wind: return 0...max((high * 1.3).rounded(.up), 10)
        case .uv: return 0...max(Double(Int(high) + 2), 6)
        }
    }

    var body: some View {
        let domain = domain
        Chart {
            ForEach(hours) { hour in
                let value = Self.value(hour, reading)
                if reading == .rain || reading == .uv {
                    BarMark(x: .value("Hour", hour.date), y: .value("Value", value), width: .ratio(0.55))
                        .foregroundStyle(ink.opacity(0.85))
                        .cornerRadius(3)
                } else {
                    AreaMark(x: .value("Hour", hour.date), yStart: .value("Base", domain.lowerBound), yEnd: .value("Value", value))
                        .foregroundStyle(LinearGradient(colors: [ink.opacity(0.32), ink.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Hour", hour.date), y: .value("Value", value))
                        .foregroundStyle(ink)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        .interpolationMethod(.monotone)
                }
            }
            ForEach(prayers) { prayer in
                RuleMark(x: .value("Prayer", prayer.time))
                    .foregroundStyle(Color.primary.opacity(0.3))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .annotation(position: .top, alignment: .center, spacing: 2) {
                        Image(systemName: prayer.image)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text(verbatim: "\(prayer.displayName), \(ClockFormat.spoken(prayer.time))"))
                    }
            }
        }
        .chartYScale(domain: domain)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 6)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .top) {
                    if let date = value.as(Date.self) { Text(verbatim: ClockFormat.hourFormat.format(date)) }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let number = value.as(Double.self) { Text(verbatim: axis(number)) }
                }
            }
        }
        .dataChartScrub { proxy, location in
            guard let near = proxy.dataNearest(hours, toX: location.x, at: { $0.date }) else { return nil }
            var lines = [DataCallout.Line(value: Self.text(near.item, reading))]
            if let prayer = prayers.first(where: { abs($0.time.timeIntervalSince(near.item.date)) <= 1800 }) {
                lines.append(DataCallout.Line(label: prayer.displayName, value: ClockFormat.string(prayer.time)))
            }
            let dots = proxy.position(forY: Self.value(near.item, reading)).map { [DataScrubPoint.Dot(y: $0, color: ink)] } ?? []
            return DataScrubPoint(id: near.item.id, x: near.x, dots: dots, callout: DataCallout(ClockFormat.string(near.item.date), lines: lines))
        }
    }

    private func axis(_ number: Double) -> String {
        switch reading {
        case .temperature: return IshaRule.degrees(number.rounded())
        case .rain: return DataChartFormat.percent(number, digits: 0)
        case .wind, .uv: return Int(number.rounded()).formatted()
        }
    }
}
#endif
