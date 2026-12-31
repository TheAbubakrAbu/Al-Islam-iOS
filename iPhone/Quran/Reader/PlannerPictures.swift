#if os(iOS)
import SwiftUI
import Charts

// The planner's plans as pictures (Abu, 2026-12-22): the way to the finish date with the reading done so far
// beside it, and the pages of the mushaf filled in as they are read or revised. The ring, the week and the
// tiles say today; these say the whole plan.

/// The khatm plan as a road: where the plan has the reader each day, where they are, and where the pace they
/// have kept arrives.
struct KhatmRoad: View {
    let plan: QuranPlan
    let length: KhatmLength
    let completed: Int
    let doneToday: Int

    @Environment(\.appearance) private var appearance

    struct Point: Identifiable, Equatable {
        let date: Date
        let pages: Double
        var id: Date { date }
    }

    /// The three lines, worked out apart from the drawing so a test can read them.
    struct Lines {
        /// The plan's own line, from the day it began to the day it ends.
        var planned: [Point] = []
        /// The days read, up to today.
        var walked: [Point] = []
        /// From today at the pace kept so far. Empty in the first days, when one good morning would promise
        /// the end of the week.
        var ahead: [Point] = []
        /// Where that pace arrives.
        var arrives: Date?
        /// How many days before the plan's line the reader is, below zero behind it.
        var daysAhead = 0.0
        /// What the plan asks for in a day.
        var perDay = 0.0
    }

    /// In pages, as the days are handed out: a hundred ayahs of Juz 30 are under a third of a hundred of Al-Baqarah.
    static func lines(plan: QuranPlan, length: KhatmLength, completed: Int, doneToday: Int, now: Date = Date(), calendar: Calendar = .current) -> Lines {
        var lines = Lines()
        let total = length.total, begun = length.begun, read = length.completed
        let start = calendar.startOfDay(for: plan.startDate), today = calendar.startOfDay(for: now)
        func day(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: today) ?? today }
        guard total > begun else { return lines }

        let end: Date
        if let goal = plan.endDate {
            // The goal's day is a day of reading too: the line ends as it does.
            end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: goal)) ?? goal
        } else {
            let days = Int(((total - begun) / max(plan.dailyPages, 0.05)).rounded(.up))
            end = calendar.date(byAdding: .day, value: days, to: start) ?? start
        }
        let days = max(1, Double(calendar.dateComponents([.day], from: start, to: end).day ?? 1))
        lines.perDay = (total - begun) / days
        lines.planned = [Point(date: start, pages: begun), Point(date: end, pages: total)]

        // Back from now: each day's morning is what stands less what was read since.
        var stands = completed
        var walked = [Point(date: min(now, day(1)), pages: read)]
        stands -= doneToday
        if today > start { walked.append(Point(date: today, pages: length.at(stands))) }
        var ago = 1
        while ago <= 30, day(-ago) > start, let history = plan.history {
            stands -= history[QuranPlan.dayKey(for: day(-ago))] ?? 0
            walked.append(Point(date: day(-ago), pages: length.at(max(stands, 0))))
            ago += 1
        }
        walked.append(Point(date: start, pages: begun))
        lines.walked = walked.sorted { $0.date < $1.date }

        let gone = now.timeIntervalSince(start) / 86_400
        // Whole days: the reader owes yesterday, and today is theirs until it ends. Counted by the hour, someone
        // who kept every day read "1 day behind" each afternoon.
        let owed = begun + lines.perDay * min(Double(calendar.dateComponents([.day], from: start, to: today).day ?? 0), days)
        if read < owed {
            lines.daysAhead = (read - owed) / lines.perDay
        } else if read > owed + lines.perDay {
            lines.daysAhead = (read - owed - lines.perDay) / lines.perDay
        }
        let pace = (read - begun) / max(gone, 1)
        if gone >= 3, pace > 0, total > read {
            let left = (total - read) / pace
            let arrives = now.addingTimeInterval(left * 86_400)
            lines.arrives = arrives
            // No farther than half the plan again: a slow week would shrink everything else to a corner.
            // Measured from today once the finish date is behind, or the pace line ran backward (2026-12-26).
            let edge = max(end, now).addingTimeInterval(days * 86_400 * 0.5)
            lines.ahead = [Point(date: now, pages: read),
                           arrives <= edge ? Point(date: arrives, pages: total)
                               : Point(date: edge, pages: read + pace * edge.timeIntervalSince(now) / 86_400)]
        }
        return lines
    }

    var body: some View {
        let lines = Self.lines(plan: plan, length: length, completed: completed, doneToday: doneToday)
        // The reading line ends today, which is past the plan's last day on a plan that ran late: without it
        // the line, its fill and the dot ran off the chart's right edge (2026-12-26).
        if let first = lines.planned.first,
           let last = [lines.planned.last, lines.walked.last, lines.ahead.last].compactMap({ $0?.date }).max() {
            DataChartBlock(title: String(localized: "The Way to the End"), note: note(lines)) {
                VStack(alignment: .leading, spacing: 10) {
                    chart(lines, from: first.date, to: last)
                    FlowLegend(names: [(String(localized: "Pages read"), appearance.accent), (String(localized: "The plan"), Color.secondary)]
                               + (lines.ahead.isEmpty ? [] : [(String(localized: "At your pace"), appearance.accent.opacity(0.45))]))
                }
            }
        }
    }

    private func chart(_ lines: Lines, from: Date, to: Date) -> some View {
        let accent = appearance.accent, total = max(length.total, 1)
        func share(_ pages: Double) -> Double { pages / total * 100 }
        return Chart {
            ForEach(lines.planned) { point in
                LineMark(x: .value("Day", point.date), y: .value("Share", share(point.pages)), series: .value("Line", "plan"))
                    .foregroundStyle(Color.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            }
            ForEach(lines.ahead) { point in
                LineMark(x: .value("Day", point.date), y: .value("Share", share(point.pages)), series: .value("Line", "ahead"))
                    .foregroundStyle(accent.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 5]))
            }
            ForEach(lines.walked) { point in
                AreaMark(x: .value("Day", point.date), y: .value("Share", share(point.pages)), series: .value("Line", "walked"))
                    .foregroundStyle(LinearGradient(colors: [accent.opacity(0.28), accent.opacity(0.03)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Day", point.date), y: .value("Share", share(point.pages)), series: .value("Line", "walked"))
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            }
            if let here = lines.walked.last {
                PointMark(x: .value("Day", here.date), y: .value("Share", share(here.pages)))
                    .foregroundStyle(accent)
                    .symbolSize(70)
                    .accessibilityHidden(true)
            }
        }
        // A little room at the end, where the last date's name would run off the card.
        .chartXScale(domain: from...max(to, from.addingTimeInterval(86_400)), range: .plotDimension(startPadding: 0, endPadding: 16))
        .chartYScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .top) {
                    if let date = value.as(Date.self) { Text(date, format: .dateTime.month(.abbreviated).day()) }
                }
            }
        }
        .chartYAxis {
            // Named in pages, not in percent: the line above the chart is a percent of the ayahs, another number.
            let pages = [0, 150, 300, 450, PlannerBook.pages]
            AxisMarks(position: .leading, values: pages.map { share(Double($0)) }) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if pages.indices.contains(value.index) { Text(pages[value.index].formatted()) }
                }
            }
        }
        .dataChartScrub { proxy, location in
            guard let date = proxy.value(atX: location.x, as: Date.self) else { return nil }
            let day = Calendar.current.startOfDay(for: min(max(date, from), to))
            guard let x = proxy.position(forX: day) else { return nil }
            var said: [DataCallout.Line] = [], dots: [DataScrubPoint.Dot] = []
            func add(_ label: String, _ points: [Point], _ color: Color) {
                guard let pages = Self.height(points, at: day) else { return }
                said.append(DataCallout.Line(label: label, value: String(localized: "\(Int(pages.rounded()).formatted()) pages"), color: color))
                if let y = proxy.position(forY: share(pages)) { dots.append(DataScrubPoint.Dot(y: y, color: color)) }
            }
            add(String(localized: "Your reading"), lines.walked, accent)
            if said.isEmpty { add(String(localized: "At your pace"), lines.ahead, accent.opacity(0.45)) }
            add(String(localized: "The plan"), lines.planned, .secondary)
            guard !said.isEmpty else { return nil }
            return DataScrubPoint(id: day, x: x, dots: dots, callout: DataCallout(day.formatted(.dateTime.month(.abbreviated).day()), lines: said))
        }
        .frame(height: 180)
    }

    /// A line's height on a day inside it.
    private static func height(_ points: [Point], at date: Date) -> Double? {
        guard let first = points.first, let last = points.last, date >= first.date, date <= last.date,
              let after = points.firstIndex(where: { $0.date >= date }) else { return nil }
        guard after > 0 else { return first.pages }
        let low = points[after - 1], high = points[after], span = high.date.timeIntervalSince(low.date)
        return span <= 0 ? high.pages : low.pages + (high.pages - low.pages) * date.timeIntervalSince(low.date) / span
    }

    private func note(_ lines: Lines) -> String {
        let days = Int(lines.daysAhead.magnitude.rounded())
        var said: String
        if days < 1 {
            said = String(localized: "You are on your plan.")
        } else if lines.daysAhead > 0 {
            said = days == 1 ? String(localized: "You are \(days) day ahead of your plan.") : String(localized: "You are \(days) days ahead of your plan.")
        } else {
            said = days == 1 ? String(localized: "You are \(days) day behind your plan.") : String(localized: "You are \(days) days behind your plan.")
        }
        if let arrives = lines.arrives, arrives.timeIntervalSinceNow < 86_400 * 3650 {
            said += " " + String(localized: "At the pace you have kept, you finish on \(arrives.formatted(.dateTime.month(.wide).day().year())).")
        }
        return said
    }
}

/// A plan before it is started: a column for each day, as tall as the pages behind the reader by its end, the
/// day's own on top. The width stands for the same months while the goal moves, so a sooner finish is a steeper
/// climb and a bigger step each day. A revision climbs again from the start of each cycle.
struct PlannerSetupRoad: View {
    /// One pass, from today.
    let days: [PlannerDay]
    /// The pages read before it, and of the whole.
    let begun: Double
    let total: Double
    /// A revision's days to a cycle; nil for a khatm, which ends.
    var cycle: Int? = nil
    let quran: [Surah]

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction
    @ScaledMetric(relativeTo: .caption2) private var labelHeight: CGFloat = 15

    /// The days of a goal, each with its share of what is left.
    static func days(_ left: [PlannerBook.Ref], over count: Int) -> [PlannerDay] {
        let today = Date()
        let last = Calendar.current.date(byAdding: .day, value: max(count, 1) - 1, to: Calendar.current.startOfDay(for: today)) ?? today
        return PlannerPortions.days(left, from: today, limit: .max) { rest, date in
            rest / Double(QuranPlannerMath.daysElapsed(since: date, to: last) + 1)
        }
    }

    /// How many days the width stands for.
    private var span: Int {
        let wanted = max(cycle ?? days.count, 1)
        return (cycle == nil ? [92, 183, 366] : [31, 92]).first { $0 >= wanted } ?? wanted
    }

    /// The day of the pass that a column shows; nil after a khatm's last, and on a cycle's days to spare.
    private func day(_ column: Int) -> PlannerDay? {
        let place = cycle.map { column % max($0, 1) } ?? column
        return days.indices.contains(place) ? days[place] : nil
    }

    var body: some View {
        let span = span, top = max(total, 0.01)
        let ends = days.reduce(into: [begun]) { $0.append(min($0[$0.count - 1] + PlannerBook.length($1.refs), total)) }
        VStack(alignment: .leading, spacing: 4) {
            // A set's own count of pages is said where the set is chosen.
            if cycle == nil {
                Text("\(Int(total.rounded()).formatted()) pages")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            HeightFromWidth(height: { _ in 116 }) {
                GeometryReader { geometry in
                    let size = geometry.size, step = size.width / CGFloat(span)
                    let mirrored = direction == .rightToLeft
                    let left = { (column: Int) -> CGFloat in mirrored ? size.width - step * CGFloat(column + 1) : step * CGFloat(column) }
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            var before = Path(), own = Path()
                            let width = step > 3 ? step - 1 : step
                            for column in 0 ..< span {
                                let place = cycle.map { column % max($0, 1) } ?? column
                                guard place < days.count || cycle != nil else { break }
                                let from = size.height * CGFloat(ends[min(place, ends.count - 1)] / top)
                                let to = size.height * CGFloat(ends[min(place + 1, ends.count - 1)] / top)
                                before.addRect(CGRect(x: left(column), y: size.height - from, width: width, height: from))
                                own.addRect(CGRect(x: left(column), y: size.height - to, width: width, height: max(to - from, place < days.count ? 1 : 0)))
                            }
                            context.fill(before, with: .color(appearance.accent.opacity(0.22)))
                            context.fill(own, with: .color(appearance.accent))
                            var ground = Path()
                            for y in [0.25, size.height - 0.25] {
                                ground.move(to: CGPoint(x: 0, y: y))
                                ground.addLine(to: CGPoint(x: size.width, y: y))
                            }
                            context.stroke(ground, with: .color(Color.primary.opacity(0.2)), lineWidth: 0.5)
                        }
                        PictureScrub<Int>(find: { point in
                            let along = mirrored ? size.width - point.x : point.x
                            let column = min(max(Int(along / step), 0), span - 1)
                            guard day(column) != nil else { return nil }
                            return PictureSpot(id: column, frame: CGRect(x: left(column), y: 0, width: step, height: size.height), corner: 1)
                        }, callout: callout)
                    }
                }
            }
            GeometryReader { geometry in
                // Under the last day of the pass: the day it ends.
                let ends = min(cycle ?? days.count, span), x = geometry.size.width * CGFloat(ends) / CGFloat(span)
                let last = days.last.map { $0.date.formatted(.dateTime.month(.abbreviated).day()) } ?? ""
                let wide = DataTextWidth.widest([last], size: labelHeight * 0.85, weight: .semibold) + 4
                let first = DataTextWidth.widest([String(localized: "Today")], size: labelHeight * 0.85) + 10
                let start = min(max(x - wide / 2, 0), max(geometry.size.width - wide, 0))
                ZStack(alignment: .topLeading) {
                    if start > first { Text("Today").foregroundStyle(.secondary) }
                    Text(last)
                        .fontWeight(.semibold)
                        .foregroundStyle(appearance.accent)
                        .offset(x: start)
                }
                .font(.caption2)
                .lineLimit(1)
                .fixedSize()
            }
            .frame(height: labelHeight)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("The Way to the End"))
        .accessibilityValue(days.count == 1 ? String(localized: "\(days.count) day") : String(localized: "\(days.count) days"))
    }

    private func callout(_ column: Int) -> DataCallout? {
        guard let day = day(column) else { return nil }
        let date = Calendar.current.date(byAdding: .day, value: column, to: Calendar.current.startOfDay(for: Date())) ?? day.date
        return DataCallout(PlannerWords.day(date), lines: [
            DataCallout.Line(value: PlannerWords.names(day.refs, quran: quran), color: appearance.accent),
            DataCallout.Line(value: PlannerWords.pages(day.refs)),
        ])
    }
}

/// A finished khatm's days, a column each for the ayahs read in it. The plan keeps thirty days, so a longer khatm
/// shows its last.
struct PlannerDaysTaken: View {
    let days: [(date: Date, count: Int)]
    /// Whether the khatm began before the first of them.
    let isCut: Bool

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    /// `today`: the ayahs read in the plan's own day, which its history does not hold yet.
    init?(plan: QuranPlan, today: Int) {
        guard let finish = plan.completedDate, let history = plan.history else { return nil }
        let calendar = Calendar.current
        let count = QuranPlannerMath.daysElapsed(since: plan.startDate, to: finish) + 1
        let all = (0 ..< min(count, 30)).reversed().compactMap { ago -> (key: String, date: Date)? in
            calendar.date(byAdding: .day, value: -ago, to: finish).map { (QuranPlan.dayKey(for: $0), $0) }
        }
        // Days since the finish push the first ones out of the history: those are left out, never drawn as empty.
        guard let first = history.keys.min(), let start = all.firstIndex(where: { $0.key >= first }) else { return nil }
        days = all[start...].map { ($0.date, history[$0.key] ?? ($0.key == plan.dayKey ? today : 0)) }
        isCut = days.count < count
        guard days.count > 2, days.contains(where: { $0.count > 0 }) else { return nil }
    }

    var body: some View {
        let top = CGFloat(max(days.map(\.count).max() ?? 1, 1))
        VStack(alignment: .leading, spacing: 5) {
            Text(isCut ? String(localized: "What You Read Each Day, the Last \(days.count) Days") : String(localized: "What You Read Each Day"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 4)
            HeightFromWidth(height: { _ in 84 }) {
                GeometryReader { geometry in
                    let size = geometry.size, step = size.width / CGFloat(days.count), width = min(step * 0.74, 26)
                    let bar = { (index: Int) -> CGRect in
                        let place = direction == .rightToLeft ? days.count - 1 - index : index
                        let tall = max(size.height * CGFloat(days[index].count) / top, 2)
                        return CGRect(x: step * (CGFloat(place) + 0.5) - width / 2, y: size.height - tall, width: width, height: tall)
                    }
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            for index in days.indices {
                                context.fill(Path(roundedRect: bar(index), cornerRadius: min(width / 4, 4)),
                                             with: .color(days[index].count > 0 ? appearance.accent : Color.primary.opacity(0.15)))
                            }
                        }
                        PictureScrub<Int>(find: { point in
                            let place = min(max(Int(point.x / step), 0), days.count - 1)
                            let index = direction == .rightToLeft ? days.count - 1 - place : place
                            return PictureSpot(id: index, frame: bar(index), corner: min(width / 4, 4))
                        }, callout: { index in
                            DataCallout(days[index].date.formatted(.dateTime.month(.abbreviated).day()), value: Self.ayahs(days[index].count))
                        })
                    }
                }
            }
            HStack {
                Text(verbatim: days.first?.date.formatted(.dateTime.month(.abbreviated).day()) ?? "")
                Spacer(minLength: 8)
                Text(verbatim: days.last?.date.formatted(.dateTime.month(.abbreviated).day()) ?? "")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("What You Read Each Day"))
        .accessibilityValue(Text(verbatim: days.map { "\($0.date.formatted(.dateTime.month(.wide).day())): \(Self.ayahs($0.count))" }.joined(separator: ", ")))
    }

    private static func ayahs(_ count: Int) -> String {
        count == 1 ? String(localized: "\(count) ayah") : String(localized: "\(count) ayahs")
    }
}

/// Every day of the plan on a calendar, each as deep as the juz it ends in. A month or four is weeks of seven;
/// a longer plan is a line for each month, so the list under it is never pages away. A tap goes to the day.
struct PlannerCalendar: View {
    /// Today first, one after another.
    let days: [PlannerDay]
    let quran: [Surah]
    let go: (PlannerDay) -> Void

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    /// Where the days stand, worked out for a width.
    private struct Plan {
        var frames: [CGRect] = []
        var months: [(name: String, at: CGPoint)] = []
        var height: CGFloat = 0
        var isWeeks = true
    }

    private static let weekday: CGFloat = 16
    private static let gap: CGFloat = 3

    private func plan(width: CGFloat) -> Plan {
        let calendar = Calendar.current
        var plan = Plan()
        guard let first = days.first?.date else { return plan }
        let lead = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        plan.isWeeks = lead + days.count <= 18 * 7
        if plan.isWeeks {
            let cell = (width - Self.gap * 6) / 7
            let tall: CGFloat = lead + days.count <= 6 * 7 ? 36 : 28
            for index in days.indices {
                let place = lead + index
                plan.frames.append(CGRect(x: (cell + Self.gap) * CGFloat(place % 7), y: Self.weekday + (tall + Self.gap) * CGFloat(place / 7), width: cell, height: tall))
            }
            plan.height = Self.weekday + (tall + Self.gap) * CGFloat((lead + days.count + 6) / 7) - Self.gap
        } else {
            let names: CGFloat = 40, cell = (width - names) / 31, tall: CGFloat = 16
            var row = -1, month = -1
            for day in days {
                let now = calendar.component(.month, from: day.date)
                if now != month {
                    month = now
                    row += 1
                    plan.months.append((day.date.formatted(.dateTime.month(.abbreviated)), CGPoint(x: 0, y: (tall + Self.gap) * CGFloat(row) + tall / 2)))
                }
                let date = calendar.component(.day, from: day.date)
                plan.frames.append(CGRect(x: names + cell * CGFloat(date - 1), y: (tall + Self.gap) * CGFloat(row), width: cell - 1, height: tall))
            }
            plan.height = (tall + Self.gap) * CGFloat(row + 1) - Self.gap
        }
        if direction == .rightToLeft {
            plan.frames = plan.frames.map { CGRect(x: width - $0.maxX, y: $0.minY, width: $0.width, height: $0.height) }
            plan.months = plan.months.map { ($0.name, CGPoint(x: width - $0.at.x, y: $0.at.y)) }
        }
        return plan
    }

    /// The ink stays the page's own over the deepest of them, in the light and in the dark.
    private func shade(_ juz: Int) -> Color { appearance.accent.opacity(0.1 + 0.5 * Double(juz) / 30) }

    private func juz(_ day: PlannerDay) -> ClosedRange<Int> {
        let first = day.refs.first?.juz ?? 1, last = day.refs.last?.juz ?? 1
        return min(first, last)...max(first, last)
    }

    var body: some View {
        let ends = days.map(juz)
        let low = ends.map(\.lowerBound).min() ?? 1, high = ends.map(\.upperBound).max() ?? 30
        DataChartBlock(title: String(localized: "The Juz of Each Day"), note: String(localized: "Tap a day to go to it in the list.")) {
            VStack(alignment: .leading, spacing: 10) {
                HeightFromWidth(height: { plan(width: $0).height }) {
                    GeometryReader { geometry in
                        let plan = plan(width: geometry.size.width)
                        ZStack(alignment: .topLeading) {
                            Canvas { context, size in
                                draw(plan, ends: ends, in: size, context)
                            }
                            PictureScrub<Int>(find: { point in
                                guard let index = plan.frames.firstIndex(where: { $0.insetBy(dx: -Self.gap / 2, dy: -Self.gap / 2).contains(point) }) else { return nil }
                                return PictureSpot(id: index, frame: plan.frames[index], corner: plan.isWeeks ? 7 : 2)
                            }, callout: { index in
                                guard days.indices.contains(index) else { return nil }
                                let day = days[index], juz = ends[index]
                                return DataCallout(PlannerWords.day(day.date), lines: [
                                    DataCallout.Line(value: PlannerWords.names(day.refs, quran: quran)),
                                    DataCallout.Line(value: juz.count == 1 ? String(localized: "Juz \(juz.lowerBound)") : String(localized: "Juz \(juz.lowerBound) to \(juz.upperBound)"),
                                                     color: shade(juz.upperBound)),
                                ])
                            }, tap: { if days.indices.contains($0) { go(days[$0]) } })
                        }
                    }
                }
                .insidePicture()
                // The rows under it say each day in full.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(days.count == 1 ? String(localized: "\(days.count) day") : String(localized: "\(days.count) days"))

                if high > low {
                    HStack(spacing: 8) {
                        Text("Juz \(low)")
                        LinearGradient(colors: [shade(low), shade(high)], startPoint: .leading, endPoint: .trailing)
                            .frame(height: 8)
                            .clipShape(Capsule())
                        Text("Juz \(high)")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                }
            }
        }
    }

    private func draw(_ plan: Plan, ends: [ClosedRange<Int>], in size: CGSize, _ context: GraphicsContext) {
        let calendar = Calendar.current
        if plan.isWeeks {
            let names = calendar.veryShortStandaloneWeekdaySymbols, cell = (size.width - Self.gap * 6) / 7
            for column in 0 ..< 7 {
                let middle = (cell + Self.gap) * CGFloat(column) + cell / 2
                context.draw(Text(names[(calendar.firstWeekday - 1 + column) % 7]).font(.caption2).foregroundColor(.secondary),
                             at: CGPoint(x: direction == .rightToLeft ? size.width - middle : middle, y: Self.weekday / 2 - 2))
            }
        }
        for month in plan.months {
            context.draw(Text(month.name).font(.caption2).foregroundColor(.secondary), at: month.at,
                         anchor: direction == .rightToLeft ? .trailing : .leading)
        }
        for index in plan.frames.indices {
            let frame = plan.frames[index], date = calendar.component(.day, from: days[index].date)
            let box = Path(roundedRect: frame, cornerRadius: plan.isWeeks ? 7 : 2)
            context.fill(box, with: .color(shade(ends[index].upperBound)))
            if index == 0 { context.stroke(box, with: .color(appearance.accent), lineWidth: 1.5) }
            guard plan.isWeeks else { continue }
            // A month's first day says which month it is.
            let named = date == 1 || index == 0
            context.draw(Text(date.formatted()).font(.caption.weight(index == 0 ? .bold : .medium)).monospacedDigit().foregroundColor(.primary),
                         at: CGPoint(x: frame.midX, y: frame.midY + (named ? 6 : 0)))
            if named {
                context.draw(Text(days[index].date.formatted(.dateTime.month(.abbreviated))).font(.system(size: 10, weight: .semibold)).foregroundColor(.secondary),
                             at: CGPoint(x: frame.midX, y: frame.midY - 8))
            }
        }
    }
}

/// The mushaf's pages filled in: a row for each juz, a square for each page.
struct PlannerPages: View {
    enum Kind { case read, revised }

    let kind: Kind
    /// The ayahs that count: the whole Quran, or the revision's own set.
    let atlas: MushafAtlas
    let share: [Int: Double]
    let open: (MushafAtlas.Sheet) -> Void

    @Environment(\.appearance) private var appearance

    var body: some View {
        let full = share.values.filter { $0 >= 1 }.count, all = atlas.sheets.count
        DataChartBlock(title: kind == .read ? String(localized: "The Pages You Have Read") : String(localized: "The Pages You Have Revised"),
                       note: (kind == .read ? String(localized: "\(full.formatted()) of \(all.formatted()) pages read in full.")
                              : String(localized: "\(full.formatted()) of \(all.formatted()) pages revised in full this cycle."))
                           + " " + String(localized: "A row for each juz, a square for each page. Tap a page to open it.")) {
            ReadPages(atlas: atlas, read: share, color: appearance.accent, revises: kind == .revised, open: open)
        }
    }

    private static var kept: [String: MushafAtlas] = [:]

    /// The pages of a set of ayahs, by their juz, with each surah's name. Kept: the whole mushaf's never change.
    static func atlas(_ quran: [Surah], key: String, holds: (_ surah: Int, _ juz: Int?) -> Bool) -> MushafAtlas {
        let key = "\(key)|\(quran.count)|\(AppLanguage.isArabicScript)"
        if let made = kept[key] { return made }
        var atlas = MushafAtlas(), seen = Set<Int>()
        for surah in quran {
            var pages: ClosedRange<Int>?
            for ayah in surah.ayahs where holds(surah.id, ayah.juz) && ayah.existsInQiraah(nil, surahID: surah.id) {
                guard let page = ayah.page else { continue }
                pages = min(pages?.lowerBound ?? page, page)...max(pages?.upperBound ?? page, page)
                guard seen.insert(page).inserted else { continue }
                atlas.sheets.append(MushafAtlas.Sheet(id: page, juz: ayah.juz ?? 1, firstSurah: surah.id, firstAyah: ayah.id, parts: [], sajdah: false))
            }
            if let pages {
                atlas.surahs.append(MushafAtlas.SurahSpan(id: surah.id, name: surah.displayName, arabic: surah.nameArabic, makki: false, start: 0, length: 0,
                                                          ayahs: 0, words: 0, pages: pages, juz: 1...1, firstIndex: 0))
            }
        }
        if !quran.isEmpty { kept[key] = atlas }
        return atlas
    }

    /// Each page's done ayahs out of the set's ayahs on it.
    static func share(_ quran: [Surah], holds: (_ surah: Int, _ juz: Int?) -> Bool, done: (_ surah: Int, _ ayah: Int) -> Bool) -> [Int: Double] {
        var all: [Int: Int] = [:], some: [Int: Int] = [:]
        for surah in quran {
            for ayah in surah.ayahs where holds(surah.id, ayah.juz) && ayah.existsInQiraah(nil, surahID: surah.id) {
                guard let page = ayah.page else { continue }
                all[page, default: 0] += 1
                if done(surah.id, ayah.id) { some[page, default: 0] += 1 }
            }
        }
        return some.reduce(into: [:]) { $0[$1.key] = Double($1.value) / Double(max(all[$1.key] ?? 1, 1)) }
    }
}

// MARK: - The khatm on the Quran tab
//
// Abu, 2026-12-29: "Make khatm surha look better list and grid. Not just the row but also everything else regarding
// it". A ring is how much of a thing is read, everywhere: the whole Quran on the card, a juz's square, a surah's
// number. The switches, the words and letters and the reset are one page down (`KhatmDetailsView`).

/// A ring filled the way the interface is read, with whatever stands in it.
struct KhatmRing<Middle: View>: View {
    let fraction: Double
    let color: Color
    let size: CGFloat
    let lineWidth: CGFloat
    @ViewBuilder let middle: Middle
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        middle
            .padding(.horizontal, lineWidth + 2)
            .frame(width: size, height: size)
            .background {
                // The mushaf's ring runs right to left; this one the way the page is read.
                MushafMeterRing(fraction: fraction, color: color, size: size, lineWidth: lineWidth)
                    .scaleEffect(x: layoutDirection == .rightToLeft ? 1 : -1, y: 1)
            }
    }
}

/// A surah's number in the khatm: the ring round it fills as the surah is read, and it is a full disc once all of it is.
struct KhatmSurahRing: View {
    let number: Int
    let read: Int
    let total: Int
    let color: Color
    let size: CGFloat

    private var done: Bool { total > 0 && read >= total }

    var body: some View {
        KhatmRing(fraction: total > 0 ? Double(read) / Double(total) : 0, color: color, size: size, lineWidth: 3) {
            Text(verbatim: "\(number)".localizedDigits)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(done ? Color.white : color)
        }
        .background { if done { Circle().fill(color) } }
    }
}

/// How the khatm stands, worked out once for the card and the page behind it.
struct KhatmStanding: Equatable {
    var read = 0
    var total = 0
    var surahs = 0
    var juz = 0
    var pages = 0
    var allPages = 604
    /// Each juz's share read, 0 to 1, by its number.
    var juzShares: [Int: Double] = [:]

    var percent: Int { total > 0 ? QuranData.wholePercent(read, of: total) : 0 }
    var done: Bool { total > 0 && read >= total }
    var fraction: Double { total > 0 ? Double(read) / Double(total) : 0 }
}

/// The top of the khatm: how much is read, where to read next, the thirty juz, and three counts.
struct KhatmCard: View {
    let standing: KhatmStanding
    /// The first ayah not read yet; nil once the whole Quran is.
    let next: QuranPlannerMath.TodaySpan?
    let nextJuz: Int?
    let openNext: () -> Void
    let openJuz: (Int) -> Void
    let startAgain: () -> Void

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3) private var ring: CGFloat = 76

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if standing.done { finished } else { readNext }
            KhatmJuzBoard(shares: standing.juzShares, current: standing.done ? nil : nextJuz, open: openJuz)
            counts
        }
        .padding(.vertical, 6)
    }

    private var ringed: some View {
        KhatmRing(fraction: standing.fraction, color: appearance.accent, size: min(ring, 110), lineWidth: 7) {
            if standing.done {
                Image(systemName: "checkmark")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(appearance.accent)
            } else {
                Text(verbatim: DataChartFormat.percent(Double(standing.percent), digits: 0))
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(appearance.accent)
            }
        }
        .accessibilityHidden(true)
    }

    private var readNext: some View {
        Button(action: openNext) {
            HStack(spacing: 14) {
                ringed
                VStack(alignment: .leading, spacing: 3) {
                    Text(standing.read == 0 ? "Start your khatm" : "Read next")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(appearance.accent)
                    if let next {
                        Text("\(QuranData.shared.surah(next.startSurahID)?.displayName ?? next.startSurahName), ayah \(next.startAyah)")
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let page = next.startPage, let nextJuz {
                            Text("Page \(page) · Juz \(nextJuz)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text("\(standing.percent)% completed"))
        .accessibilityIdentifier("khatmReadNext")
    }

    private var finished: some View {
        HStack(spacing: 14) {
            ringed
            VStack(alignment: .leading, spacing: 8) {
                Text("Khatm complete")
                    .font(.headline)
                Button(action: startAgain) {
                    Label("Start Again", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.cardButton(hugs: true))
            }
            Spacer(minLength: 0)
        }
    }

    /// Three counts side by side, one under another at the accessibility text sizes.
    @ViewBuilder
    private var counts: some View {
        let items = [(standing.surahs, 114, String(localized: "Surahs")), (standing.juz, 30, String(localized: "Juz")),
                     (standing.pages, standing.allPages, String(localized: "Pages"))]
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(items, id: \.2) { item in
                    HStack {
                        Text(verbatim: item.2).foregroundStyle(.secondary)
                        Spacer()
                        number(item.0, of: item.1)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } else {
            HStack(alignment: .top, spacing: 0) {
                ForEach(items, id: \.2) { item in
                    VStack(spacing: 2) {
                        number(item.0, of: item.1)
                        Text(verbatim: item.2)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func number(_ done: Int, of all: Int) -> some View {
        (Text(verbatim: done.formatted()).font(.title3.weight(.bold)).foregroundColor(done > 0 ? appearance.accent : .primary)
         + Text(verbatim: " / " + all.formatted()).font(.footnote).foregroundColor(.secondary))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// The thirty juz as a board, each square filled by how much of it is read, or chosen. A tap reads on in that juz,
/// or takes the whole of it.
struct KhatmJuzBoard: View {
    let shares: [Int: Double]
    /// The juz to read next in, ringed.
    let current: Int?
    /// The squares are chosen here, not read (the revision's set).
    var isChoosing = false
    let open: (Int) -> Void

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 5 : 10
        Grid(horizontalSpacing: 5, verticalSpacing: 5) {
            ForEach(Array(stride(from: 1, through: 30, by: columns)), id: \.self) { first in
                GridRow {
                    ForEach(first..<(first + columns), id: \.self) { square($0) }
                }
            }
        }
    }

    private func square(_ juz: Int) -> some View {
        let share = min(max(shares[juz] ?? 0, 0), 1), full = share >= 1
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return Button {
            Settings.shared.hapticFeedback()
            open(juz)
        } label: {
            Text(verbatim: "\(juz)".localizedDigits)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(full ? Color.white : .primary)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background {
                    // Filled from the bottom, as a glass is; the full ones are solid.
                    GeometryReader { proxy in
                        appearance.accent.opacity(full ? 1 : 0.45)
                            // A single ayah read still shows.
                            .frame(height: share > 0 ? max(proxy.size.height * share, 3) : 0)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    .background(appearance.accent.opacity(0.1))
                }
                .clipShape(shape)
                .overlay { if juz == current { shape.strokeBorder(appearance.accent, lineWidth: 1.5) } }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Juz \(juz)")
        .accessibilityValue(isChoosing ? (full ? Text("All chosen") : share > 0 ? Text("Some chosen") : Text("Not chosen"))
                            : Text("\(Int((share * 100).rounded(.down)))% completed"))
        .accessibilityIdentifier(isChoosing ? "revisionJuz\(juz)" : "khatmJuz\(juz)")
    }
}

/// The khatm in full: every measure of it, the mushaf's pages filled in, whether reading marks it, and the reset.
struct KhatmDetailsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @Environment(\.appearance) private var appearance

    let open: (_ surah: Int, _ ayah: Int) -> Void

    @State private var confirmingReset = false

    private struct Measure: Identifiable {
        let name: String
        var done = 0
        var all = 0
        var id: String { name }
    }

    private var measures: [Measure] {
        var surahs = Measure(name: String(localized: "Surahs")), ayahs = Measure(name: String(localized: "Ayahs"))
        var words = Measure(name: String(localized: "Words")), letters = Measure(name: String(localized: "Letters"))
        var pages: [Int: Bool] = [:], juz: [Int: Bool] = [:]
        for surah in quranData.quran {
            var whole = true
            for ayah in surah.ayahs where ayah.existsInQiraah(nil, surahID: surah.id) {
                let read = settings.isKhatmAyahComplete(surah: surah.id, ayah: ayah.id)
                let (w, l) = (ayah.wordCount, ayah.letterCount)
                ayahs.all += 1; words.all += w; letters.all += l
                if read { ayahs.done += 1; words.done += w; letters.done += l } else { whole = false }
                if let page = ayah.page { pages[page] = (pages[page] ?? true) && read }
                if let number = ayah.juz { juz[number] = (juz[number] ?? true) && read }
            }
            surahs.all += 1
            if whole { surahs.done += 1 }
        }
        return [surahs,
                Measure(name: String(localized: "Juz"), done: juz.values.filter { $0 }.count, all: juz.count),
                Measure(name: String(localized: "Pages"), done: pages.values.filter { $0 }.count, all: pages.count),
                ayahs, words, letters]
    }

    var body: some View {
        List {
            Section(header: SectionIconHeader(String(localized: "HOW MUCH YOU HAVE READ"), icon: "flag.checkered", accentTitle: true)) {
                ForEach(measures) { row($0) }
            }
            .themedListRowBackground()

            Section {
                PlannerPages(kind: .read, atlas: PlannerPages.atlas(quranData.quran, key: "all") { _, _ in true },
                             share: PlannerPages.share(quranData.quran, holds: { _, _ in true },
                                                       done: { settings.isKhatmAyahComplete(surah: $0, ayah: $1) })) { sheet in
                    settings.hapticFeedback()
                    open(sheet.firstSurah, sheet.firstAyah)
                }
            }
            .themedListRowBackground()

            Section(header: SectionIconHeader(String(localized: "OPTIONS"), icon: "slider.horizontal.3")) {
                SettingsToggle(String(localized: "Automatically Mark Ayahs"),
                               caption: String(localized: "When on, ayahs are marked as completed as soon as they appear while you read. Turn this off to mark ayahs only when you tap them."),
                               isOn: $quranDisplay.automaticKhatmCompletion)
                    .onChange(of: settings.automaticKhatmCompletion) { _ in settings.hapticFeedback() }

                Button(role: .destructive) {
                    settings.hapticFeedback()
                    confirmingReset = true
                } label: {
                    Label("Reset Khatm Progress", systemImage: "arrow.counterclockwise")
                        .foregroundStyle(.red)
                }
                .disabled(settings.khatmCompletedAyahCount == 0)
                .holdToConfirm(String(localized: "Reset Khatm Progress?"), isPresented: $confirmingReset,
                               action: String(localized: "Reset Progress"), systemImage: "arrow.counterclockwise",
                               message: String(localized: "Every ayah you marked as read goes back to unread. This cannot be undone.")) {
                    withAnimation { settings.resetAllKhatmProgress() }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Khatm Details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ measure: Measure) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: measure.name)
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text("\(measure.done.formatted()) of \(measure.all.formatted())")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                Text(verbatim: DataChartFormat.percent(Double(QuranData.wholePercent(measure.done, of: measure.all)), digits: 0))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(appearance.accent)
                    .frame(minWidth: 44, alignment: .trailing)
            }
            TinyProgressBar(fraction: measure.all > 0 ? Double(measure.done) / Double(measure.all) : 0, color: appearance.accent)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Choosing what to revise

/// A tick for one thing, or for a group of them: all, some, or none.
struct PlannerTick: View {
    let done: Int
    let total: Int
    var font: Font = .title3
    @Environment(\.appearance) private var appearance

    var body: some View {
        let full = total > 0 && done >= total
        Image(systemName: full ? "checkmark.circle.fill" : done > 0 ? "minus.circle.fill" : "circle")
            .font(font)
            .foregroundStyle(done > 0 ? AnyShapeStyle(appearance.accent) : AnyShapeStyle(.secondary.opacity(0.5)))
            .frame(minWidth: 28)
            .accessibilityHidden(true)
    }
}

/// A surah in the revision's list and on the page of what is done: its number, its name, the ayahs, and a tick.
private struct PlannerSurahRow<Number: View>: View {
    let part: RevisionPart
    let caption: String
    let done: Int
    let total: Int
    @ViewBuilder let number: Number

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the largest text sizes the Arabic name goes under the English one: beside it neither has room.
        let isStacked = typeSize.isAccessibilitySize
        HStack(spacing: 12) {
            number

            VStack(alignment: .leading, spacing: 2) {
                // The Arabic interface names the surah once, here, in Arabic.
                Text(part.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if isStacked { arabicName }
            }

            Spacer(minLength: 4)

            if !isStacked { arabicName }

            PlannerTick(done: done, total: total)
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder private var arabicName: some View {
        if !AppLanguage.isArabicScript {
            Text(Settings.shared.cleanedQuranArabic(part.arabic))
                .arabicName(.subheadline, face: .quran)
                .foregroundStyle(.secondary)
        }
    }
}

/// Every surah, under its juz: a juz's header takes all of it, and a tap on a surah puts it in or leaves it out.
///
/// Abu, 2026-12-29: "show all surahs with each juz being a section and I can select a whole juz and then deselect some
/// surahs so if I know every surah but naba I can select whole juz and then deselect naba I think that should be the
/// default". A surah that runs across juz is a row in each, with the ayahs that fall there, so a juz is exactly itself.
struct RevisionPicker: View {
    private let settings = Settings.shared
    @Environment(\.pageOpening) private var pageOpening
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @Environment(\.appearance) private var appearance

    /// The pieces chosen (`RevisionPart.id`).
    @Binding var chosen: Set<Int>
    @State private var searchText = ""
    @State private var didLand = false

    private var search: String { searchText.trimmingCharacters(in: .whitespaces) }

    private var shown: [RevisionJuz] {
        let all = RevisionJuz.all(quranData.quran)
        guard !search.isEmpty else { return all }
        let number = Int(search.normalizingArabicIndicDigitsToWestern)
        let found = Set(quranData.quran.filter { surah in number.map { surah.id == $0 } ?? surah.isNamed(search) }.map(\.id))
        return all.compactMap { juz in
            let parts = juz.parts.filter { found.contains($0.surah) }
            return parts.isEmpty ? nil : RevisionJuz(id: juz.id, parts: parts)
        }
    }

    private var railItems: [JumpIndexItem] {
        guard search.isEmpty else { return [] }
        return QuranData.juzList.map {
            JumpIndexItem(id: $0.id, label: "\($0.id)".localizedDigits, title: String(localized: "Juz \($0.id)"), subtitle: $0.displayName)
        }
    }

    var body: some View {
        let shown = shown, rail = railItems
        ScrollViewReader { proxy in
            List {
                if search.isEmpty {
                    Section {
                        Text("Tap a juz’s name to choose all of it, then tap any surah you want to leave out. A surah that runs into the next juz is listed in both, each with its own ayahs.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .themedListRowBackground()
                }

                ForEach(shown) { juz in
                    Section {
                        ForEach(juz.parts) { row($0) }
                    } header: {
                        header(juz)
                    }
                    .themedListRowBackground()
                }

                if shown.isEmpty {
                    EmptyStateView("No surahs match your search.", symbol: "magnifyingglass")
                }
            }
            .jumpIndexRailRoom(rail)
            // The app's own bottom search bar, not `.searchable` (whose iOS 26 field sat under a sheet's Now
            // Playing bar), applied AFTER the list style: bottom insets stack outward, so the player the
            // list or the sheet draws lands above the field.
            .applyConditionalListStyle()
            .adaptiveSafeArea(edge: .bottom) {
                SearchBar(text: $searchText, placeholder: String(localized: "Surah name or number"))
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
            .jumpIndexRail(rail, accessibilityName: String(localized: "Juz index"), proxy: proxy) { item -> Int? in
                shown.first { $0.id == item.id }?.parts.first?.id
            }
            .onAppear {
                guard !didLand else { return }
                didLand = true
                // Opens on what is chosen already: a new plan starts from juz 30, at the foot of the list. A little
                // below the top, so the juz's own header shows over its first surah.
                guard let first = shown.first(where: { $0.parts.contains { chosen.contains($0.id) } }), first.id > 1,
                      let row = first.parts.first?.id else { return }
                pageOpening.whenBuilt { proxy.scrollTo(row, anchor: UnitPoint(x: 0.5, y: 0.12)) }
            }
        }
        .navigationTitle("Choose Surahs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) { menu(shown) }
        }
    }

    private func header(_ juz: RevisionJuz) -> some View {
        let taken = juz.parts.filter { chosen.contains($0.id) }.count
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) {
                if taken == juz.parts.count { chosen.subtract(juz.ids) } else { chosen.formUnion(juz.ids) }
            }
        } label: {
            HStack(spacing: 12) {
                Text("JUZ \(juz.id)")
                    .font(.headline)
                    .foregroundStyle(taken > 0 ? appearance.accent : .primary)

                Spacer(minLength: 8)

                CountPill(count: taken, countText: String(localized: "\(taken) of \(juz.parts.count) surahs"))

                PlannerTick(done: taken, total: juz.parts.count)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .textCase(nil)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(taken == juz.parts.count ? [.isSelected] : [])
        .accessibilityIdentifier("revisionPickerJuz\(juz.id)")
    }

    private func row(_ part: RevisionPart) -> some View {
        let isIn = chosen.contains(part.id)
        let pages = part.pages == 1 ? String(localized: "\(part.pages) page") : String(localized: "\(part.pages) pages")
        let ayahs = part.isWhole ? String(localized: "\(part.count) ayahs") : String(localized: "Ayahs \(part.first) to \(part.last)")
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) {
                if isIn { chosen.remove(part.id) } else { chosen.insert(part.id) }
            }
        } label: {
            PlannerSurahRow(part: part, caption: ayahs + " · " + pages, done: isIn ? 1 : 0, total: 1) {
                Text(verbatim: "\(part.surah)".localizedDigits)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .frame(minWidth: 32, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isIn ? [.isSelected] : [])
        .accessibilityIdentifier("revisionPart\(part.id)")
    }

    private func menu(_ shown: [RevisionJuz]) -> some View {
        Menu {
            MenuRow {
                MenuRowButton(String(localized: "Select All"), systemImage: "checkmark.circle") {
                    // What is listed: every surah, or a search's results added to the choice. It took
                    // all 114 with a search showing three (2026-12-26).
                    chosen.formUnion(shown.flatMap(\.ids))
                }
                if !settings.favoriteSurahs.isEmpty {
                    MenuRowButton(String(localized: "Favorite Surahs"), systemImage: "star.fill") {
                        chosen = RevisionPart.ids(in: .surahs(settings.favoriteSurahs), quran: quranData.quran)
                    }
                }
                MenuRowButton(String(localized: "Clear"), systemImage: "xmark.circle", role: .destructive) {
                    chosen.removeAll()
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("Selection options")
    }
}

// MARK: - What is done, and taking it back

/// One tap that marked ayahs by hand, and its Undo.
struct PlannerMarkRow: View {
    let mark: PlannerMark
    let kind: PlannerKind
    let caption: String

    @Environment(\.appearance) private var appearance

    var body: some View {
        let count = kind.standing(of: mark).count
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(appearance.accent)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(mark.label(quran: QuranData.shared.quran))
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: caption + " · " + (count == 1 ? String(localized: "\(count) ayah") : String(localized: "\(count) ayahs")))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                Settings.shared.hapticFeedback()
                withAnimation { kind.takeBack(mark) }
            } label: {
                // Not a Label: a list row lays one out for a wide icon column and leaves the word no room.
                HStack(spacing: 4) {
                    Image(systemName: "arrow.uturn.backward")
                        .accessibilityHidden(true)
                    Text("Undo")
                }
                .lineLimit(1)
                .fixedSize()
            }
            .buttonStyle(.accentChip)
            .accessibilityIdentifier("plannerUndo")
        }
        .padding(.vertical, 2)
    }
}

/// What a plan counts as done: each tap that marked many ayahs at once with its Undo, and every surah of the set to
/// tick or take back by hand, which also covers what was marked before those taps were kept.
struct PlannerDonePage: View {
    let kind: PlannerKind

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @Environment(\.appearance) private var appearance

    /// The surah done in part that was tapped: it could be finished or emptied, so it asks.
    @State private var asked: Int?
    @State private var confirmingRestart = false

    private var marks: [PlannerMark] {
        kind.marks.reversed().filter { !kind.standing(of: $0).isEmpty }
    }

    private var set: [RevisionJuz] {
        let all = RevisionJuz.all(quranData.quran)
        guard kind == .revision, let scope = settings.quranRevisionPlan?.scope else { return all }
        let ids = RevisionPart.ids(in: scope, quran: quranData.quran)
        return all.compactMap { juz in
            let parts = juz.parts.filter { ids.contains($0.id) }
            return parts.isEmpty ? nil : RevisionJuz(id: juz.id, parts: parts)
        }
    }

    var body: some View {
        List {
            let marks = marks
            if !marks.isEmpty {
                Section {
                    ForEach(marks.prefix(10)) { PlannerMarkRow(mark: $0, kind: kind, caption: caption($0)) }
                } header: {
                    Text("MARKED BY HAND")
                } footer: {
                    Text(kind == .khatm ? "Undo takes back only what that tap marked. Ayahs you have read in the app since then stay read."
                         : "Undo takes back only what that tap marked. Ayahs you have read in the app since then stay revised.")
                }
                .themedListRowBackground()
            }

            ForEach(set) { juz in
                Section {
                    ForEach(juz.parts) { row($0) }
                } header: {
                    Text("JUZ \(juz.id)")
                }
                .themedListRowBackground()
            }

            if kind == .revision {
                Section {
                    Button(role: .destructive) {
                        settings.hapticFeedback()
                        confirmingRestart = true
                    } label: {
                        Label("Start This Cycle Over", systemImage: "arrow.counterclockwise")
                    }
                    .disabled(settings.revisionRevisedCount == 0)
                    .confirmationDialog("Start this cycle over?", isPresented: $confirmingRestart, titleVisibility: .visible) {
                        Button("Start Over", role: .destructive) {
                            withAnimation { settings.restartRevisionCycle() }
                        }
                    } message: {
                        Text("Every ayah revised in this cycle goes back to not revised, and today is day 1 again. Your khatm is not touched.")
                    }
                }
                .themedListRowBackground()
            }
        }
        .applyConditionalListStyle()
        .navigationTitle(kind == .khatm ? "What You Have Read" : "What You Have Revised")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func caption(_ mark: PlannerMark) -> String {
        guard kind == .revision, let cycle = mark.cycle, cycle != settings.quranRevisionPlan?.cyclesCompleted else { return mark.dayLabel }
        return mark.dayLabel + " · " + String(localized: "Cycle \(cycle + 1)")
    }

    private func row(_ part: RevisionPart) -> some View {
        let keys = part.keys, done = keys.filter(kind.isDone).count
        let count = String(localized: "\(done) of \(part.count) ayahs")
        return Button {
            settings.hapticFeedback()
            switch done {
            case part.count: takeBack(part)
            case 0: finish(part)
            default: asked = part.id
            }
        } label: {
            PlannerSurahRow(part: part, caption: part.isWhole ? count : String(localized: "Ayahs \(part.first) to \(part.last)") + " · " + count,
                            done: done, total: part.count) {
                KhatmSurahRing(number: part.surah, read: done, total: part.count, color: appearance.accent, size: 36)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(done == part.count ? [.isSelected] : [])
        .accessibilityIdentifier("plannerPart\(part.id)")
        .confirmationDialog(part.name, isPresented: Binding(get: { asked == part.id }, set: { if !$0, asked == part.id { asked = nil } }),
                            titleVisibility: .visible) {
            Button(kind == .khatm ? "Mark the Rest as Read" : "Mark the Rest as Revised") { finish(part) }
            Button(kind == .khatm ? "Mark as Not Read" : "Mark as Not Revised", role: .destructive) { takeBack(part) }
        } message: {
            Text(count)
        }
    }

    private func finish(_ part: RevisionPart) {
        withAnimation(.easeInOut(duration: 0.2)) { kind.mark(part.keys) }
    }

    private func takeBack(_ part: RevisionPart) { kind.takeBack(part.keys, named: part.name) }
}

extension QuranRevisionPlan.Scope {
    /// Whether an ayah of this surah and juz is one of the set.
    func holds(surah: Int, juz: Int?) -> Bool {
        switch self {
        case .juzRange(let from, let to): return juz.map { (from...max(from, to)).contains($0) } ?? false
        case .surahs(let ids): return ids.contains(surah)
        case .parts(let ids): return juz.map { ids.contains(RevisionPart.id(juz: $0, surah: surah)) } ?? false
        }
    }
}
#endif
