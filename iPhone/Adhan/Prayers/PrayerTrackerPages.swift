#if os(iOS)
import SwiftUI
import Charts

// The sections of the Prayer Tracker page that are not the history itself (PrayerTrackerView.swift):
// INSIGHTS, the missed prayers and their make-up list, the two opt-in extras (congregation and the
// Sunnah prayers), and the help page. Each is its own struct, so the page's body stays a list of
// sections and each one redraws on its own.

// MARK: - Small shared pieces

extension TrackerRange {
    var title: String {
        switch self {
        case .week: return String(localized: "7 Days")
        case .month: return String(localized: "30 Days")
        case .year: return String(localized: "Year")
        case .all: return String(localized: "All")
        }
    }
}

/// "84%" in the reader's digits, with the Arabic percent sign beside Arabic-Indic digits: the
/// translated sentences on the same card write "٧٨٪", and a Latin "%" after "٨٤" read as a slip.
func trackerPercentText(_ percent: Int) -> String {
    let plain = "\(percent)"
    let digits = plain.localizedDigits
    return digits + (digits == plain ? "%" : "٪")
}

/// The symbol the prayer list gives each of the five (`Settings.prayerProtos`). Fajr's is an iOS 17
/// symbol, with a stand-in before it (`NewerSymbol`).
func trackerPrayerSymbol(_ name: String) -> String {
    switch name {
    case "Fajr": return NewerSymbol.named("sun.horizon")
    case "Dhuhr": return "sun.max"
    case "Asr": return "sun.min"
    case "Maghrib": return "sunset"
    default: return "moon"
    }
}

/// One bar cut into coloured runs, over a faint track for whatever is left of `total`.
struct TrackerStackedBar: View {
    let parts: [(color: Color, count: Int)]
    let total: Int
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            let shown = parts.filter { $0.count > 0 }
            let gaps = CGFloat(max(shown.count - 1, 0)) * 2
            let width = max(geo.size.width - gaps, 0)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.14))

                HStack(spacing: 2) {
                    // By position: two runs can share a colour, a place in the bar cannot repeat.
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, part in
                        Capsule()
                            .fill(part.color)
                            .frame(width: max(3, width * CGFloat(part.count) / CGFloat(max(total, 1))))
                    }
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A card's caption line: the small accent chip and the small-caps title the stat tiles use.
private struct TrackerCardTitle<Trailing: View>: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let title: String
    let symbol: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 6) {
            AccentIconChip(systemImage: symbol, tint: settings.accentColor.accent2, size: 20)

            // Wraps rather than shrinks at large text (Abu, 2026-12-10: "it's chopped").
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundColor(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            trailing()
        }
    }
}

extension TrackerCardTitle where Trailing == EmptyView {
    init(title: String, symbol: String) {
        self.init(title: title, symbol: symbol) { EmptyView() }
    }
}

/// One line of a bar card: its label, the bar, and the figure. The label and figure columns grow with
/// the text (60 and 42 points, say, at the usual size), so a long name keeps its size beside a short
/// one instead of shrinking on its own (Abu, 2026-12-10: "it's chopped"); a label longer still wraps
/// in its column. At the accessibility sizes the label and figure share a line over the bar.
private struct TrackerBarLine<Name: View, Bar: View, Figure: View>: View {
    /// The columns' widths at the usual text size.
    let labelWidth: CGFloat
    let figureWidth: CGFloat
    @ViewBuilder let label: () -> Name
    @ViewBuilder let bar: () -> Bar
    @ViewBuilder let figure: () -> Figure

    /// How far the caption text has grown from the usual size (1 there).
    @ScaledMetric(relativeTo: .caption) private var growth: CGFloat = 1
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    label()
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    figure()
                }
                bar()
            }
        } else {
            HStack(spacing: 10) {
                label()
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: labelWidth * max(growth, 1), alignment: .leading)

                bar()

                figure()
                    .lineLimit(1)
                    .frame(width: figureWidth * max(growth, 1), alignment: .trailing)
            }
        }
    }
}

// MARK: - Insights

/// Where the prayers stand over a chosen span: the on-time share and how it moved, each of the five
/// on its own bar, the week by weekday, and what stands out, in a sentence each.
struct TrackerInsightsSection: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @Binding var range: TrackerRange

    var body: some View {
        let insights = settings.trackerInsights(for: range)

        Section(header: Text("INSIGHTS")) {
            // A plain binding: an animated one makes the segmented indicator slide, snap back and slide.
            Picker("", selection: $range) {
                ForEach(TrackerRange.allCases) { range in
                    Text(range.title.localizedDigits).tag(range)
                }
            }
            .pickerStyle(.segmented)
            .listRowSeparator(.hidden)
            .onChange(of: range) { _ in settings.hapticFeedback() }
            .id("insights")

            if insights.hasMarks {
                summaryCard(insights)
                    .listRowSeparator(.hidden)

                if let trend = trendCard(insights) {
                    trend
                        .listRowSeparator(.hidden)
                }

                prayersCard(insights)
                    .listRowSeparator(.hidden)

                if range != .week, insights.countedDays >= 14 {
                    weekdayCard(insights)
                        .listRowSeparator(.hidden)
                }

                if !notes(insights).isEmpty {
                    notesRow(notes(insights))
                        .listRowSeparator(.hidden)
                }

                if settings.trackerCongregationEnabled {
                    congregationCard(insights)
                        .listRowSeparator(.hidden)
                }
            } else {
                EmptyStateView("Nothing is marked in this span yet. Mark a few prayers and their pattern shows here.", symbol: "chart.bar.xaxis")
                    .listRowSeparator(.hidden)
            }

            if settings.trackerSunnahEnabled, insights.countedDays > 0 {
                sunnahCard(insights)
                    .listRowSeparator(.hidden)
            }
        }
        .themedListRowBackground()
    }

    // MARK: On time, and against the span before

    private func summaryCard(_ insights: PrayerTrackerInsights) -> some View {
        let percent = PrayerTrackerInsights.percent(insights.onTimeShare)
        let parts: [(mark: PrayerMark, count: Int)] = [
            (.onTime, insights.onTime), (.late, insights.late), (.missed, insights.missed)
        ]

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("ON TIME")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)

                    Text(trackerPercentText(percent))
                        .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundColor(PrayerMark.onTime.tint)
                }

                Spacer(minLength: 8)

                if let change = insights.changeInPoints {
                    trendChip(change)
                }
            }

            TrackerStackedBar(parts: parts.map { ($0.mark.tint, $0.count) }, total: insights.due, height: 10)

            // The three counts are equals: they step down a size together, and past two sizes they
            // stack, rather than each shrinking on its own (Abu, 2026-12-10: "it's chopped").
            ShrinkTogether {
                HStack(spacing: 12) {
                    summaryLegendItems(parts)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            } fallback: {
                VStack(alignment: .leading, spacing: 4) {
                    summaryLegendItems(parts)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.caption2.monospacedDigit())
            .foregroundColor(.secondary)

            if let previous = insights.previousOnTimeShare {
                Text(previousLine(PrayerTrackerInsights.percent(previous)).localizedDigits)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(12)
        .contentSurface(rectangle: true)
    }

    /// The summary card's key: each answer's count beside its colour.
    private func summaryLegendItems(_ parts: [(mark: PrayerMark, count: Int)]) -> some View {
        ForEach(parts.filter { $0.count > 0 }, id: \.mark) { part in
            HStack(spacing: 4) {
                Circle()
                    .fill(part.mark.tint)
                    .frame(width: 7, height: 7)

                // Led right to left in Arabic: the key is two arguments and a space, so nothing
                // outside their isolates set the line's direction, and the count drew after the word.
                Text(SymbolNumber.rightToLeftLine(String(localized: "\(part.count) \(part.mark.shortTitle.lowercased())")))
            }
        }
    }

    // MARK: Over the span

    /// How the span went across its days (Abu, 2026-12-07: "theres gotta be even more places"): over a
    /// week or a month, each day's five as one column in the tracker's own colours, on time at its foot,
    /// then late, then missed, so a run of good days and a bad patch show at a glance; over a year or
    /// the whole history, each month's on-time share as a column. Nil until there are two days (or two
    /// months) to set side by side.
    private func trendCard(_ insights: PrayerTrackerInsights) -> AnyView? {
        let byMonth = range == .year || range == .all
        let answered = insights.days.filter { $0.onTime + $0.late + $0.missed > 0 }
        if byMonth {
            let months = Self.months(of: insights.days)
            guard months.filter({ $0.due > 0 }).count >= 2 else { return nil }
            return AnyView(trendFrame(title: String(localized: "ON TIME, MONTH BY MONTH")) { monthChart(months) })
        }
        guard answered.count >= 2 else { return nil }
        return AnyView(trendFrame(title: String(localized: "DAY BY DAY")) { dayChart(insights.days) })
    }

    private func trendFrame<Chart: View>(title: String, @ViewBuilder chart: () -> Chart) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TrackerCardTitle(title: title, symbol: "chart.bar.xaxis")
            chart()
        }
        .padding(12)
        .contentSurface(rectangle: true)
    }

    /// One part of a day's column.
    private struct DayPart: Identifiable {
        let day: Date
        let mark: PrayerMark
        let count: Int
        var id: String { "\(day.timeIntervalSinceReferenceDate)-\(mark.shortTitle)" }
    }

    private func dayChart(_ days: [PrayerTrackerInsights.DayLine]) -> some View {
        let marks: [PrayerMark] = [.onTime, .late, .missed]
        let parts = days.reversed().flatMap { line in
            [DayPart(day: line.day, mark: .onTime, count: line.onTime),
             DayPart(day: line.day, mark: .late, count: line.late),
             DayPart(day: line.day, mark: .missed, count: line.missed)]
        }
        let format: Date.FormatStyle = range == .week ? .dateTime.weekday(.abbreviated) : .dateTime.day().month(.abbreviated)
        return Chart(parts) { part in
            BarMark(x: .value("Day", part.day, unit: .day), y: .value("Prayers", part.count))
                .foregroundStyle(by: .value("Mark", part.mark.shortTitle))
                .accessibilityLabel(part.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .accessibilityValue("\(part.count) \(part.mark.shortTitle.lowercased())")
        }
        .chartForegroundStyleScale(domain: marks.map(\.shortTitle), range: marks.map(\.tint))
        // The colours are the summary's, named there under its bar.
        .chartLegend(.hidden)
        .chartYScale(domain: 0...5)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: range == .week ? 1 : 7)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(format: format, anchor: .top)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 5]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let number = value.as(Int.self) { Text(number.formatted()) }
                }
            }
        }
        // The day under the finger, its three counts in the column's own colours.
        .dataChartScrub { proxy, location in
            guard let near = proxy.dataNearest(days, toX: location.x, at: { $0.day.addingTimeInterval(12 * 3600) }) else { return nil }
            let line = near.item
            return DataScrubPoint(
                id: line.day, x: near.x,
                callout: DataCallout(line.day.formatted(.dateTime.weekday(.wide).day().month(.wide)),
                                     lines: Self.markLines(onTime: line.onTime, late: line.late, missed: line.missed))
            )
        }
        .frame(height: 120)
    }

    /// The callout's lines for a count of each answer: its name, its count, its colour.
    private static func markLines(onTime: Int, late: Int, missed: Int) -> [DataCallout.Line] {
        [(PrayerMark.onTime, onTime), (PrayerMark.late, late), (PrayerMark.missed, missed)].map { mark, count in
            DataCallout.Line(label: mark.shortTitle, value: "\(count)".localizedDigits, color: mark.tint)
        }
    }

    /// A month of the span: its on-time count over what was due.
    private struct MonthLine: Identifiable {
        let month: Date
        var onTime = 0
        var due = 0
        var id: Date { month }
        var share: Double { due > 0 ? Double(onTime) / Double(due) : 0 }
    }

    private static func months(of days: [PrayerTrackerInsights.DayLine]) -> [MonthLine] {
        let calendar = Calendar.current
        var byMonth: [Date: MonthLine] = [:]
        // The days come in order, so the month in hand answers for most of them: asked of the calendar per day,
        // a Year range cost 365 lookups on every pass of the insights, All up to 1,850 (2026-12-26).
        var month: DateInterval?
        for day in days {
            if let held = month, day.day >= held.start, day.day < held.end {} else {
                month = calendar.dateInterval(of: .month, for: day.day)
            }
            guard let start = month?.start else { continue }
            var line = byMonth[start] ?? MonthLine(month: start)
            line.onTime += day.onTime
            line.due += day.due
            byMonth[start] = line
        }
        return byMonth.values.sorted { $0.month < $1.month }
    }

    private func monthChart(_ months: [MonthLine]) -> some View {
        let accent = settings.accentColor.accent2
        let long = months.count > 14
        let format: Date.FormatStyle = long ? .dateTime.month(.abbreviated).year(.twoDigits) : .dateTime.month(.abbreviated)
        return Chart(months.filter { $0.due > 0 }) { month in
            BarMark(x: .value("Month", month.month, unit: .month), y: .value("On time", month.share * 100))
                .foregroundStyle(accent)
                .cornerRadius(3)
                .accessibilityLabel(month.month.formatted(.civilMonths.month(.wide).year()))
                .accessibilityValue(trackerPercentText(PrayerTrackerInsights.percent(month.share)))
        }
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: .stride(by: .month, count: long ? 6 : 2)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(format: format, anchor: .topLeading)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 50, 100]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let number = value.as(Int.self) { Text(trackerPercentText(number)) }
                }
            }
        }
        .dataChartScrub { proxy, location in
            // A month's column stands across the month: its middle is about the 15th.
            guard let near = proxy.dataNearest(months.filter { $0.due > 0 }, toX: location.x,
                                               at: { $0.month.addingTimeInterval(14.5 * 86_400) }) else { return nil }
            let month = near.item
            return DataScrubPoint(
                id: month.month, x: near.x,
                callout: DataCallout(month.month.formatted(.civilMonths.month(.wide).year()), lines: [
                    DataCallout.Line(label: PrayerMark.onTime.shortTitle,
                                     value: trackerPercentText(PrayerTrackerInsights.percent(month.share)), color: accent),
                ])
            )
        }
        .frame(height: 120)
    }

    /// Whole sentences, one per span, so a translation can order them its own way.
    private func previousLine(_ percent: Int) -> String {
        switch range {
        case .week: return String(localized: "\(percent)% on time in the 7 days before")
        case .month: return String(localized: "\(percent)% on time in the 30 days before")
        case .year, .all: return String(localized: "\(percent)% on time in the year before")
        }
    }

    /// The move against the span before: up in the on-time green, down in the late orange (never
    /// the missed red: a slower month is not a failure), level in gray.
    private func trendChip(_ change: Int) -> some View {
        let tint: Color = change > 0 ? PrayerMark.onTime.tint : (change < 0 ? PrayerMark.late.tint : .secondary)
        let symbol = change > 0 ? "arrow.up.right" : (change < 0 ? "arrow.down.right" : "equal")

        return HStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))

            Text(trackerPercentText(abs(change)))
                .font(.caption.weight(.semibold).monospacedDigit())
        }
        .foregroundColor(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(ChipShape(.caption).fill(tint.opacity(0.14)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(change > 0 ? String(localized: "Up by \(change)")
                            : (change < 0 ? String(localized: "Down by \(-change)") : String(localized: "No change")))
    }

    // MARK: Each of the five

    private func prayersCard(_ insights: PrayerTrackerInsights) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TrackerCardTitle(title: String(localized: "ON TIME, BY PRAYER"), symbol: "chart.bar.fill")

            VStack(spacing: 9) {
                ForEach(insights.prayers) { line in
                    let percent = PrayerTrackerInsights.percent(line.onTimeShare)

                    TrackerBarLine(labelWidth: 60, figureWidth: 42) {
                        Text(trackerPrayerLabel(line.name, settings: settings))
                            .font(.caption.weight(.medium))
                            .foregroundColor(.primary)
                    } bar: {
                        TrackerStackedBar(
                            parts: [(PrayerMark.onTime.tint, line.onTime), (PrayerMark.late.tint, line.late),
                                    (PrayerMark.missed.tint, line.missed)],
                            total: line.due
                        )
                    } figure: {
                        Text(trackerPercentText(percent))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundColor(line.due > 0 ? .primary : .secondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(trackerPrayerLabel(line.name, settings: settings)): \(percent)% \(PrayerMark.onTime.shortTitle)")
                }
            }
            // The counts behind the bar's three colours, which the row gives only as a share.
            .dataSlotScrub(.vertical, count: insights.prayers.count, spacing: 9) { index in
                let line = insights.prayers[index]
                return DataCallout(trackerPrayerLabel(line.name, settings: settings),
                                   lines: Self.markLines(onTime: line.onTime, late: line.late, missed: line.missed))
            }
        }
        .padding(12)
        .contentSurface(rectangle: true)
    }

    // MARK: The week

    private func weekdayCard(_ insights: PrayerTrackerInsights) -> some View {
        let calendar = Calendar.current
        let accent = settings.accentColor.accent2
        let weakest = insights.weakestWeekday?.weekday
        // In the week's own order: Sunday first in one region, Monday or Saturday in another.
        let ordered = (0..<7).map { insights.weekdays[(calendar.firstWeekday - 1 + $0) % 7] }
        let letters = calendar.veryShortStandaloneWeekdaySymbols

        return VStack(alignment: .leading, spacing: 10) {
            TrackerCardTitle(title: String(localized: "ON TIME, BY WEEKDAY"), symbol: "calendar")

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(ordered) { day in
                    let percent = PrayerTrackerInsights.percent(day.onTimeShare)
                    let tint = day.weekday == weakest ? PrayerMark.late.tint : accent

                    VStack(spacing: 4) {
                        Text(day.due > 0 ? "\(percent)".localizedDigits : "")
                            .font(.system(size: 9, weight: .semibold).monospacedDigit())
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color.secondary.opacity(0.12))

                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(tint)
                                .frame(height: max(day.due > 0 ? 3 : 0, 44 * CGFloat(day.onTimeShare)))
                        }
                        .frame(height: 44)

                        Text(letters.indices.contains(day.weekday - 1) ? letters[day.weekday - 1] : "")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(day.weekday == weakest ? tint : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(weekdayName(day.weekday)): \(percent)% \(PrayerMark.onTime.shortTitle)")
                }
            }
            // The day's whole name over its letter.
            .dataSlotScrub(.horizontal, count: ordered.count, spacing: 6) { index in
                let day = ordered[index]
                guard day.due > 0 else { return nil }
                return DataCallout(weekdayName(day.weekday), lines: [
                    DataCallout.Line(label: PrayerMark.onTime.shortTitle,
                                     value: trackerPercentText(PrayerTrackerInsights.percent(day.onTimeShare)),
                                     color: day.weekday == weakest ? PrayerMark.late.tint : accent),
                ])
            }
        }
        .padding(12)
        .contentSurface(rectangle: true)
    }

    private func weekdayName(_ weekday: Int) -> String {
        let names = Calendar.current.standaloneWeekdaySymbols
        return names.indices.contains(weekday - 1) ? names[weekday - 1] : ""
    }

    // MARK: What stands out

    private struct Note: Identifiable {
        let id: Int
        let symbol: String
        let text: String
    }

    private func notes(_ insights: PrayerTrackerInsights) -> [Note] {
        var lines: [(String, String)] = []
        if insights.due > 0, insights.onTime == insights.due {
            lines.append(("checkmark.seal.fill", String(localized: "Every prayer on time in this span. Alhamdulillah.")))
        }
        if let strongest = insights.strongest {
            let percent = PrayerTrackerInsights.percent(strongest.onTimeShare)
            lines.append(("star.fill", String(localized: "\(trackerPrayerLabel(strongest.name, settings: settings)) is your strongest prayer, on time \(percent)% of the time.")))
        }
        if let weakest = insights.weakest {
            let percent = PrayerTrackerInsights.percent(weakest.onTimeShare)
            lines.append(("target", String(localized: "\(trackerPrayerLabel(weakest.name, settings: settings)) is the one to guard, on time \(percent)% of the time.")))
        }
        if let day = insights.weakestWeekday {
            let percent = PrayerTrackerInsights.percent(day.onTimeShare)
            lines.append(("calendar", String(localized: "\(weekdayName(day.weekday)) is your hardest day, on time \(percent)% of the time.")))
        }
        return lines.enumerated().map { Note(id: $0.offset, symbol: $0.element.0, text: $0.element.1) }
    }

    private func notesRow(_ notes: [Note]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(notes) { note in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: note.symbol)
                        .font(.footnote)
                        .foregroundColor(settings.accentColor.accent2)
                        .frame(width: 20)
                        .padding(.top, 1)

                    Text(note.text.localizedDigits)
                        .font(.footnote)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: In congregation

    private func congregationCard(_ insights: PrayerTrackerInsights) -> some View {
        let share = insights.prayed > 0 ? Double(insights.congregation) / Double(insights.prayed) : 0

        return VStack(alignment: .leading, spacing: 10) {
            TrackerCardTitle(title: String(localized: "IN CONGREGATION"), symbol: "person.2.fill") {
                Text(trackerPercentText(PrayerTrackerInsights.percent(share)))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundColor(TrackerTint.congregation)
            }

            // The five are equals: a size or two smaller together, then two lines of them, never
            // one name shrinking beside the others (Abu, 2026-12-10: "it's chopped").
            let count = insights.prayers.count
            ShrinkTogether {
                congregationGrid(insights, columns: count)
            } fallback: {
                if #available(iOS 16.0, *) {
                    ViewThatFits(in: .horizontal) {
                        congregationGrid(insights, columns: (count + 1) / 2)
                        congregationGrid(insights, columns: min((count + 1) / 2, 2))
                    }
                } else {
                    congregationGrid(insights, columns: (count + 1) / 2)
                }
            }

            Text(String(localized: "\(insights.congregation) of \(insights.prayed) prayers in congregation").localizedDigits)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(12)
        .contentSurface(rectangle: true)
    }

    /// Each prayer's congregation count over its name, every column as wide as the widest cell, so
    /// `ShrinkTogether` measures the room the five really need.
    private func congregationGrid(_ insights: PrayerTrackerInsights, columns: Int) -> some View {
        SummaryTileGrid(columns: max(columns, 1), spacing: 8, columnSpacing: 4, alignment: .top) {
            ForEach(insights.prayers) { line in
                VStack(spacing: 2) {
                    Text("\(line.congregation)".localizedDigits)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundColor(line.congregation > 0 ? .primary : .secondary)

                    Text(trackerPrayerLabel(line.name, settings: settings))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: Sunnah prayers

    private func sunnahCard(_ insights: PrayerTrackerInsights) -> some View {
        let accent = settings.accentColor.accent2
        let days = insights.countedDays

        return VStack(alignment: .leading, spacing: 10) {
            TrackerCardTitle(title: String(localized: "SUNNAH PRAYERS"), symbol: "sparkles")

            VStack(spacing: 8) {
                ForEach(SunnahPrayer.allCases, id: \.self) { prayer in
                    let count = insights.sunnah[prayer] ?? 0

                    TrackerBarLine(labelWidth: 96, figureWidth: 50) {
                        Text(prayer.title)
                            .font(.caption.weight(.medium))
                            .foregroundColor(.primary)
                    } bar: {
                        TrackerStackedBar(parts: [(accent, count)], total: days, height: 6)
                    } figure: {
                        Text("\(count)/\(days)".localizedDigits)
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundColor(count > 0 ? .primary : .secondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(prayer.title): \(count) / \(days)")
                }
            }
            .dataSlotScrub(.vertical, count: SunnahPrayer.allCases.count, spacing: 8) { index in
                let prayer = SunnahPrayer.allCases[index]
                let count = insights.sunnah[prayer] ?? 0
                let share = days > 0 ? Double(count) / Double(days) : 0
                return DataCallout(prayer.title, lines: [
                    DataCallout.Line(label: "\(count)/\(days)".localizedDigits,
                                     value: trackerPercentText(PrayerTrackerInsights.percent(share)), color: accent),
                ])
            }

            Text((insights.fullRawatibDays == 1
                  ? String(localized: "All twelve regular rak'at on \(insights.fullRawatibDays) day")
                  : String(localized: "All twelve regular rak'at on \(insights.fullRawatibDays) days")).localizedDigits)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(12)
        .contentSurface(rectangle: true)
    }
}

// MARK: - Missed prayers and the make-up list

extension Settings {
    private static var missedPrayersMemo: (generation: Int, zone: String, list: [MissedPrayer])?

    /// `missedPrayers()` behind the tracker's write counter: the page asks on every pass, and the
    /// answer is a walk over the whole history.
    var missedPrayersNow: [MissedPrayer] {
        let generation = trackerGeneration
        // The list carries each day as a date, and a date made in one time zone is another day in the
        // next: kept through a flight west, a tap on Wednesday's Asr wrote to Tuesday's (2026-12-26).
        let zone = TimeZone.current.identifier
        if let memo = Self.missedPrayersMemo, memo.generation == generation, memo.zone == zone { return memo.list }
        let list = missedPrayers()
        Self.missedPrayersMemo = (generation, zone, list)
        return list
    }
}

/// The doorway to the make-up list, on the page only while something is on it. The missed marks
/// were scattered red dots across months of history; here they are counted and one tap away.
struct TrackerMissedSection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared

    var body: some View {
        let count = settings.missedPrayersNow.count
        if count > 0 {
            Section(
                header: Text("TO MAKE UP"),
                footer: Text(String(localized: "Missed a prayer? Pray it as soon as you remember. The Prophet ﷺ said: \"Whoever forgets a prayer, let him pray it when he remembers it\" (Bukhari 597). Then mark it here as prayed late.").localizedDigits)
            ) {
                NavigationLink {
                    LazyDestination {
                        MissedPrayersView()
                    }
                } label: {
                    HStack(spacing: 12) {
                        AccentIconChip(systemImage: "clock.arrow.circlepath", tint: settings.accentColor.accent2, size: 26)

                        Text("Missed Prayers")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)

                        Spacer(minLength: 4)

                        Text("\(count)".localizedDigits)
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(PrayerMark.missed.tint))
                    }
                    .padding(.vertical, 2)
                }
                .id("missed")
            }
            .themedListRowBackground()
        }
    }
}

/// Every prayer marked missed, newest first, a month to a section. "Prayed It Later" records the
/// prayer as prayed late and takes it off the list; a swipe clears a mark that was a mistake.
struct MissedPrayersView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared

    private struct Month: Identifiable {
        /// "2026-11".
        let id: String
        let title: String
        let prayers: [Settings.MissedPrayer]
    }

    /// The list in month sections, in the order it already has (newest day first).
    private var months: [Month] {
        var result: [Month] = []
        for prayer in settings.missedPrayersNow {
            let key = String(prayer.dayKey.prefix(7))
            if let last = result.last, last.id == key {
                result[result.count - 1] = Month(id: key, title: last.title, prayers: last.prayers + [prayer])
            } else {
                result.append(Month(id: key, title: Self.monthTitle.string(from: prayer.date), prayers: [prayer]))
            }
        }
        return result
    }

    /// Plain writes throughout: an answered row leaves the list, and a row set that changes must
    /// not animate on this stack (the rule PrayerTrackerView states on its body).
    var body: some View {
        let months = months

        List {
            if months.isEmpty {
                Section {
                    EmptyStateView("Nothing to make up. Alhamdulillah.", symbol: "checkmark.seal", tint: PrayerMark.onTime.tint, size: .page)
                }
                .themedListRowBackground()
            } else {
                ForEach(months) { month in
                    Section(header: Text(month.title.localizedDigits)) {
                        ForEach(month.prayers) { prayer in
                            row(prayer)
                        }
                    }
                    .themedListRowBackground()
                }
            }
        }
        .applyConditionalListStyle()
        .navigationTitle("Missed Prayers")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ prayer: Settings.MissedPrayer) -> some View {
        let name = trackerPrayerLabel(prayer.prayerName, settings: settings)

        return HStack(spacing: 12) {
            Image(systemName: trackerPrayerSymbol(prayer.prayerName))
                .font(.subheadline)
                .foregroundColor(PrayerMark.missed.tint)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.primary)

                Text(Self.dayTitle.string(from: prayer.date).localizedDigits)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer(minLength: 8)

            Button("Prayed It Later") {
                settings.hapticFeedback()
                // The day by its key, read in the zone the phone is in now (see `missedPrayersNow`).
                settings.recordTrackerMark(.late, for: prayer.prayerName,
                                           on: settings.trackerDate(forDayKey: prayer.dayKey) ?? prayer.date)
            }
            .buttonStyle(.accentChip(tint: settings.accentColor.accent2))
        }
        // A whole number of points at the standard text size. The two lines measure 38.33, and a
        // list of rows a third of a point off the pixel grid drew a one-pixel gap between two of
        // its cells (the page's black showing through, read off a screenshot).
        .frame(minHeight: 50)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Not Missed") {
                settings.recordTrackerMark(nil, for: prayer.prayerName,
                                           on: settings.trackerDate(forDayKey: prayer.dayKey) ?? prayer.date)
            }
            .tint(.gray)
        }
        .accessibilityElement(children: .combine)
    }

    // The tracker's days are Gregorian keys, whatever calendar the phone is set to.
    private static let gregorian: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale.current
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    private static let monthTitle: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = gregorian
        formatter.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        return formatter
    }()

    private static let dayTitle: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = gregorian
        formatter.setLocalizedDateFormatFromTemplate("EEEEMMMd")
        return formatter
    }()
}

// MARK: - A whole day at once

/// The whole-day choices, wherever a menu offers them (the Day view's row, a month day's hold menu).
/// A fill takes the prayers still unanswered and leaves every answer already given.
struct TrackerWholeDayMenuItems: View {
    private let settings = Settings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    let day: Date

    var body: some View {
        let slots = settings.trackableSlots(for: day)
        let marked = slots.filter { settings.prayerMark(for: $0.nameTransliteration, on: day) != nil }.count
        let open = slots.filter {
            settings.prayerMark(for: $0.nameTransliteration, on: day) == nil
                && settings.canMarkPrayer(startingAt: $0.time, on: day)
        }.count

        Section {
            ForEach(PrayerMark.allCases, id: \.self) { mark in
                Button {
                    settings.hapticFeedback()
                    settings.setWholeDay(mark, on: day)
                    // As marking one prayer does: a day cleared by mistake and marked missed again goes back into
                    // the Qada count, which stayed up to five short (2026-12-26).
                    settings.settleQadaMisses(on: day)
                } label: {
                    Label(title(mark, rest: marked > 0), systemImage: mark.symbol)
                }
                .disabled(open == 0)
            }
        }

        Section {
            Button(role: .destructive) {
                settings.hapticFeedback()
                settings.setWholeDay(nil, on: day)
                // As clearing one prayer does (`recordTrackerMark`): a miss taken into the Qada count goes with it.
                settings.settleQadaMisses(on: day)
            } label: {
                Label("Clear the Day", systemImage: "arrow.uturn.backward")
            }
            .disabled(marked == 0)
        }
    }

    private func title(_ mark: PrayerMark, rest: Bool) -> String {
        switch (mark, rest) {
        case (.onTime, false): return String(localized: "Mark All On Time")
        case (.late, false): return String(localized: "Mark All Late")
        case (.missed, false): return String(localized: "Mark All Missed")
        case (.onTime, true): return String(localized: "Mark the Rest On Time")
        case (.late, true): return String(localized: "Mark the Rest Late")
        case (.missed, true): return String(localized: "Mark the Rest Missed")
        }
    }
}

// MARK: - Sunnah prayers in the Day view

/// The day's Sunnah prayers as one row of the Day view: eight chips, two across. A chip is ticked or
/// not; there is nothing to be late for and nothing to miss.
struct TrackerSunnahDayBlock: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let day: Date

    var body: some View {
        let prayed = settings.sunnahPrayed(on: day)
        let all = SunnahPrayer.allCases
        let accent = settings.accentColor.accent2

        VStack(alignment: .leading, spacing: 8) {
            TrackerCardTitle(title: String(localized: "SUNNAH PRAYERS"), symbol: "sparkles") {
                Text("\(prayed.count)/\(all.count)".localizedDigits)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundColor(prayed.isEmpty ? .secondary : accent)
            }

            // Two across, every chip of a row as tall as the taller (a long name wraps in its chip
            // rather than shrinking beside its neighbour; Abu, 2026-12-10: "it's chopped"). One
            // across at the accessibility sizes, where two names no longer fit side by side.
            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2, spacing: 6) {
                ForEach(all, id: \.self) { prayer in
                    chip(prayer, selected: prayed.contains(prayer), tint: accent)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func chip(_ prayer: SunnahPrayer, selected: Bool, tint: Color) -> some View {
        Button {
            settings.hapticFeedback()
            settings.setSunnahPrayed(prayer, on: day, !selected)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: selected ? "checkmark" : prayer.symbol)
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 14)

                Text(prayer.title)
                    .font(.caption2.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .foregroundColor(selected ? .white : tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            // Fills the height `SummaryTileGrid` gives its row, so a wrapped name leaves no chip short.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ChipShape(.caption2).fill(selected ? tint : tint.opacity(0.12)))
            .overlay(ChipShape(.caption2).strokeBorder(tint.opacity(selected ? 0 : 0.35), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(prayer.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Also Track

/// The tracker's two opt-in extras. Off by default: the tracker a reader has always had is the five
/// prayers and nothing more, and one reader had asked for less on the tab, not more.
struct TrackerAlsoTrackSection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared

    var body: some View {
        Section(
            header: Text("ALSO TRACK"),
            footer: Text(String(localized: "Both are optional. A Sunnah prayer is ticked or left: leaving one is never counted as missed and never touches a streak. The regular Sunnah prayers are twelve rak'at a day: four before Dhuhr and two after it, two after Maghrib, two after Isha and two before Fajr. Whoever keeps twelve is promised a house in Paradise (Sahih Muslim 728).").localizedDigits)
        ) {
            // Plain writes: each switch adds rows to the Day view and the Insights (see the page's body).
            toggle(String(localized: "In Congregation"),
                   caption: String(localized: "A prayed prayer can also be marked as prayed in congregation."),
                   isOn: Binding(get: { settings.trackerCongregationEnabled },
                                 set: { settings.hapticFeedback(); settings.trackerCongregationEnabled = $0 }))
                .id("more")

            toggle(String(localized: "Sunnah Prayers"),
                   caption: String(localized: "The twelve regular rak'at, Witr, Duha and the night prayer, ticked beside the five."),
                   isOn: Binding(get: { settings.trackerSunnahEnabled },
                                 set: { settings.hapticFeedback(); settings.trackerSunnahEnabled = $0 }))
        }
        .themedListRowBackground()
    }

    private func toggle(_ title: String, caption: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)

                Text(caption)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(settings.accentColor.accent2)
        .padding(.vertical, 2)
    }
}

// MARK: - Help

/// The page's last section: how the tracker works (its own page now: six paragraphs sat here at the
/// bottom of every visit), and the door to the reminders that change what the tracker records.
struct TrackerHelpSection: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        Section(header: Text("GOOD TO KNOW")) {
            NavigationLink {
                LazyDestination {
                    TrackerHelpView()
                }
            } label: {
                HStack(spacing: 12) {
                    AccentIconChip(systemImage: "questionmark", tint: settings.accentColor.accent2, size: 26)

                    Text("How the Tracker Works")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                }
                .padding(.vertical, 2)
            }
            .id("help")

            // The tracker records what happened; notifications are what change it. Someone looking
            // at a row of missed prayers is exactly the person nagging mode was built for, so the
            // setting is named and reachable from here rather than only from Settings.
            NavigationLink(destination: LazyDestination { MoreNotificationView() }) {
                HStack(alignment: .top, spacing: 12) {
                    AccentIconChip(systemImage: "bell.badge.fill", tint: settings.accentColor.accent2, size: 26)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Struggling to pray on time?")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Text(naggingBlurb.localizedDigits)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 2)
            }
            .tint(settings.accentColor.color)
        }
        .themedListRowBackground()
    }

    /// Says what the reminders would do, or what they are already doing: a reader who has nagging
    /// mode on should not be told to turn it on.
    private var naggingBlurb: String {
        if settings.naggingMode {
            return String(localized: "Nagging Mode is on: it asks \u{201C}Did you pray?\u{201D} until you answer. Change which prayers it asks about, and when it starts, in Prayer Notifications.")
        }
        return String(localized: "Get a notification when each prayer begins, and turn on Nagging Mode to be asked \u{201C}Did you pray?\u{201D} until you answer.")
    }
}

/// How the tracker works, a line per rule.
struct TrackerHelpView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        List {
            Section(header: Text("THE RING")) {
                HStack(spacing: 14) {
                    PrayerDayRing(marks: [.onTime, .onTime, .late, .missed, nil], lineWidth: 6)
                        .frame(width: 52, height: 52)

                    Text("The ring is one day: five arcs, Fajr at the top and on round the clock to Isha. Green is prayed on time, orange is prayed late, red is missed, and gray is not answered yet.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)
            }
            .themedListRowBackground()

            Section(header: Text("MARKING")) {
                VStack(alignment: .leading, spacing: 12) {
                    row("hand.tap", String(localized: "Tap a prayer to mark it prayed on time, and tap again to clear it. Press and hold to record it as prayed late or missed; the Day view offers all three directly."))

                    row("questionmark.bubble", String(localized: "Once a prayer's time has ended, a tap asks whether it was on time or late, so a prayer ticked hours afterward is recorded as it was."))

                    row("lock", String(localized: "A prayer can be marked only once its time has come in, so today's row shows what is still left to pray. Past days can always be filled in here."))

                    row("calendar", String(localized: "The seven rings under the card are the past week. Tap one to put that day on the card and answer it there."))

                    row("checklist", String(localized: "Mark the Whole Day, in the Day view or by holding a day of the month, answers every prayer still open at once and leaves the answers already given."))
                }
                .padding(.vertical, 8)
            }
            .themedListRowBackground()

            Section(header: Text("WHAT COUNTS")) {
                VStack(alignment: .leading, spacing: 12) {
                    row("person.3", String(localized: "Jumuah (Friday prayer) counts as Dhuhr; marking either one covers that day's noon prayer."))

                    row("suitcase.fill", String(localized: "While traveling, the combined Dhuhr/Asr and Maghrib/Isha each count as both of their prayers."))

                    row("clock.arrow.circlepath", String(localized: "Missed a prayer? Pray it as soon as you remember. The Prophet ﷺ said: \"Whoever forgets a prayer, let him pray it when he remembers it\" (Bukhari 597). Then mark it here as prayed late."))

                    row("flame", String(localized: "A streak is a day where all five prayers were prayed, on time or late. A perfect day is all five on time. Exempt days never break a streak; it continues right through them."))
                }
                .padding(.vertical, 8)
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("How the Tracker Works")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.footnote)
                .foregroundColor(settings.accentColor.accent2)
                .frame(width: 20)
                .padding(.top, 1)

            Text(text.localizedDigits)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
#endif
