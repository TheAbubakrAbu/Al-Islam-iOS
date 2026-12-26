#if os(iOS)
import SwiftUI

// The pictures of Your Stats (Abu, 2026-12-15: "a bunch of pretty diagrams and charts"): the year as
// squares, the day as a 24-hour dial, the week hour by hour, columns stacked by tab, the five prayers as
// a pentagon and a wheel, streaks as arcs, the pages read, the surahs as a skyline and its reflection,
// the hadiths opened along their books, and the dhikr as a string of 33 beads.
//
// Each is ink drawn once (an `Equatable` canvas) under one frame, `ScrubPicture`, that reads the finger,
// marks what is under it and says what it is, as every chart in the app does (`DataScrubSurface`).

// MARK: - Words and scales

enum YouText {
    private static let durations: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = [.hour, .minute]
        formatter.zeroFormattingBehavior = .dropAll
        return formatter
    }()

    /// "3h 12m" as the locale abbreviates it. Under a minute is a minute, nothing is nothing.
    static func time(_ seconds: Int) -> String {
        guard seconds > 0 else { return (durations.string(from: 0) ?? "0").localizedDigits }
        return (durations.string(from: TimeInterval(max(seconds, 60))) ?? "").localizedDigits
    }

    /// "9 PM – 10 PM", or "21:00 – 22:00" where the clock runs to 24.
    static func hour(_ hour: Int) -> String {
        let start = clock(hour), end = clock((hour + 1) % 24)
        return "\(start) – \(end)"
    }

    static func clock(_ hour: Int) -> String {
        let midnight = Calendar.current.startOfDay(for: Date())
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: midnight) ?? midnight
        return ClockFormat.hour(date).localizedDigits
    }

    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)).localizedDigits
    }

    /// Time spent reading. Its own key: the catalog's "Reading" is how a letter is said (Uitspraak, उच्चारण).
    static var readingName: String { String(localized: "usage.reading", defaultValue: "Reading") }
    /// A page that has been read: the key "Read" is the act of reading, or an order, in most languages.
    static var readName: String { String(localized: "usage.read", defaultValue: "Read") }
    /// Time spent, not the time on a clock ("Time" is Uhrzeit); shared by the person, not shared with them.
    static var timeName: String { String(localized: "usage.time", defaultValue: "Time") }
    static var sharedName: String { String(localized: "usage.shared", defaultValue: "Shared") }

    static func longDay(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()).localizedDigits
    }
}

/// Where a column chart's lines stand: at most four, at round figures.
struct YouScale: Equatable {
    let top: Int
    let step: Int

    var lines: [Int] { Array(stride(from: step, through: top, by: step)) }

    /// Lines at round times: 5 minutes, a quarter of an hour, an hour, five hours...
    static func time(_ most: Int) -> YouScale {
        fit(most, steps: [1, 2, 5, 10, 15, 30, 60, 120, 180, 300, 600, 1_200, 3_000, 6_000].map { $0 * 60 })
    }

    static func count(_ most: Int) -> YouScale {
        var steps: [Int] = []
        var unit = 1
        while unit <= 1_000_000 {
            steps += [unit, unit * 2, unit * 5]
            unit *= 10
        }
        return fit(most, steps: steps)
    }

    private static func fit(_ most: Int, steps: [Int]) -> YouScale {
        let step = steps.first { most <= $0 * 4 } ?? max(most / 3, 1)
        return YouScale(top: max(most, step), step: step)
    }
}

extension UsageArea {
    /// The tab's name, as its button reads.
    var title: String {
        switch self {
        case .adhan: return AppLanguage.adhanTab
        case .quran: return String(localized: "Quran")
        case .hadith: return String(localized: "Hadith")
        case .islam: return String(localized: "Islam")
        case .settings: return String(localized: "Settings")
        }
    }

    /// One colour for each tab on every picture here, near the tab's own in Settings. In this order
    /// neighbours stay apart for a colour-blind reader in both appearances (the green of Quran Settings
    /// beside the Adhan's amber did not, so Quran is teal).
    var color: Color {
        switch self {
        case .adhan: return DataPalette.categorical(3)
        case .quran: return DataPalette.categorical(2)
        case .hadith: return DataPalette.categorical(0)
        case .islam: return DataPalette.categorical(4)
        case .settings: return Color(.systemGray)
        }
    }

    var systemImage: String {
        switch self {
        case .adhan: return "safari.fill"
        case .quran: return "character.book.closed.fill.ar"
        case .hadith: return "text.book.closed.fill"
        case .islam: return "moon.stars.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

// MARK: - The frame every picture stands in

/// A picture read under the finger. `ink` draws it, `find` says what is at a point, `mark` draws over the
/// ink for what was found (and at rest, with nil), and the callout stands over `anchor`. The drawing runs
/// left to right in every language; words inside it take the reader's own direction.
struct ScrubPicture<Spot: Hashable, Ink: View, Mark: View>: View {
    @ViewBuilder let ink: (CGSize) -> Ink
    let find: (CGPoint, CGSize) -> Spot?
    @ViewBuilder let mark: (Spot?, CGSize) -> Mark
    var anchor: ((Spot, CGSize) -> CGPoint)? = nil
    var callout: ((Spot) -> DataCallout)? = nil
    var tap: ((Spot) -> Void)? = nil
    /// A round picture's ring, where a drag may start in any direction (`DataScrubSurface.turns`).
    var turns: ((CGPoint, CGSize) -> Bool)? = nil
    /// What was found stays when the finger lifts, and a tap picks a spot: for a picture whose words
    /// stand in it. Finding nothing (a dial's centre) lets it go.
    var stays = false

    @State private var spot: Spot?

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .topLeading) {
                ink(size)
                mark(spot, size)

                DataScrubSurface(
                    track: { location in
                        if stays, location == nil { return }
                        let found = location.flatMap { find($0, size) }
                        DataScrubFeedback.step(from: spot.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                        spot = found
                    },
                    tap: stays ? { location in
                        Settings.shared.hapticFeedback()
                        let found = find(location, size)
                        spot = found == spot ? nil : found
                    } : tap.map { tap -> (CGPoint) -> Void in
                        { location in
                            guard let found = find(location, size) else { return }
                            Settings.shared.hapticFeedback()
                            tap(found)
                        }
                    },
                    turns: turns.map { turns -> (CGPoint) -> Bool in { turns($0, size) } }
                )

                if let spot, let anchor, let callout {
                    let place = anchor(spot, size)
                    DataCalloutPlacement(x: place.x, top: place.y, ceiling: 0) {
                        DataCalloutView(callout: callout(spot))
                            .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

extension GraphicsContext {
    /// A small grey figure beside a picture: an hour, a day, a line's value.
    func inkLabel(_ text: String, at point: CGPoint, anchor: UnitPoint, size: CGFloat = 10,
                  weight: Font.Weight = .regular, color: Color = .secondary) {
        draw(Text(text).font(.system(size: size, weight: weight)).monospacedDigit().foregroundColor(color),
             at: point, anchor: anchor)
    }
}

/// The geometry of the round pictures. Degrees run clockwise from the top.
enum YouRound {
    static func point(_ center: CGPoint, _ radius: CGFloat, _ degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: center.x + radius * CGFloat(sin(radians)), y: center.y - radius * CGFloat(cos(radians)))
    }

    /// 0 to 360.
    static func angle(of point: CGPoint, from center: CGPoint) -> Double {
        let degrees = atan2(Double(point.x - center.x), Double(center.y - point.y)) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// A slice of a ring between two radii.
    static func slice(_ center: CGPoint, inner: CGFloat, outer: CGFloat, from: Double, to: Double) -> Path {
        var path = Path()
        path.addArc(center: center, radius: outer, startAngle: .degrees(from - 90), endAngle: .degrees(to - 90), clockwise: false)
        path.addArc(center: center, radius: inner, startAngle: .degrees(to - 90), endAngle: .degrees(from - 90), clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// A line drawn through points that stand in order from one side to the other.
enum YouCurve {
    /// Smooth, and never past a point's own height: each slope is held to its flatter side (Fritsch and
    /// Carlson), so a hill tops out at its value and a flat stretch stays flat.
    static func add(_ points: [CGPoint], to path: inout Path) {
        guard points.count > 1 else { return }
        let slopes = (1..<points.count).map { (points[$0].y - points[$0 - 1].y) / max(abs(points[$0].x - points[$0 - 1].x), 0.001) }
        var tangents = [slopes[0]]
        for index in 1..<slopes.count {
            let before = slopes[index - 1], after = slopes[index]
            tangents.append(before * after <= 0 ? 0 : 2 * before * after / (before + after))
        }
        tangents.append(slopes[slopes.count - 1])
        for index in 1..<points.count {
            let from = points[index - 1], to = points[index]
            let third = (to.x - from.x) / 3, reach = abs(third)
            path.addCurve(to: to, control1: CGPoint(x: from.x + third, y: from.y + tangents[index - 1] * reach),
                          control2: CGPoint(x: to.x - third, y: to.y - tangents[index] * reach))
        }
    }
}

// MARK: - Columns, stacked

/// One column: a day, a week or a month, and each part's amount in it.
struct YouColumn: Identifiable, Equatable {
    let id: String
    /// What the callout calls it.
    let title: String
    /// What stands under it; empty where the axis would crowd.
    let axis: String
    let values: [Int]
    var total: Int { values.reduce(0, +) }
}

struct YouPart: Equatable {
    let name: String
    let color: Color
}

/// Columns in time, each stacked from its parts with a hairline between them. With `lit`, that part keeps
/// its ink and the others fade.
struct StackedColumns: View {
    let columns: [YouColumn]
    let parts: [YouPart]
    let scale: YouScale
    /// A value in words, for the scale and the callout.
    let text: (Int) -> String
    var lit: Int? = nil
    var height: CGFloat = 170
    var open: ((YouColumn) -> Void)? = nil

    private static let foot: CGFloat = 18
    private static let gutter: CGFloat = 38

    /// Time runs the way the language reads.
    private var laid: [YouColumn] { AppLanguage.isRightToLeft ? columns.reversed() : columns }

    private static func plot(_ size: CGSize) -> CGRect {
        CGRect(x: AppLanguage.isRightToLeft ? 0 : gutter, y: 6, width: max(size.width - gutter, 1), height: max(size.height - foot - 6, 1))
    }

    var body: some View {
        let laid = laid
        ScrubPicture(
            ink: { size in
                StackedColumnsInk(columns: laid, parts: parts, scale: scale, labels: scale.lines.map(text), lit: lit, plot: Self.plot(size))
                    .equatable()
            },
            find: { point, size -> Int? in
                let plot = Self.plot(size)
                guard !laid.isEmpty else { return nil }
                return min(max(Int((point.x - plot.minX) / (plot.width / CGFloat(laid.count))), 0), laid.count - 1)
            },
            mark: { spot, size in
                if let spot, laid.indices.contains(spot) {
                    let plot = Self.plot(size)
                    let step = plot.width / CGFloat(laid.count)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: max(step, 4), height: plot.height + 4)
                        .position(x: plot.minX + (CGFloat(spot) + 0.5) * step, y: plot.midY)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let plot = Self.plot(size)
                return CGPoint(x: plot.minX + (CGFloat(spot) + 0.5) * plot.width / CGFloat(max(laid.count, 1)), y: 0)
            },
            callout: { spot in callout(laid[min(spot, laid.count - 1)]) },
            tap: open.map { open -> (Int) -> Void in { open(laid[$0]) } }
        )
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(columns.filter { $0.total > 0 }.map { "\($0.title): \(text($0.total))" }.joined(separator: ", "))
    }

    private func callout(_ column: YouColumn) -> DataCallout {
        var lines = parts.indices.compactMap { index -> DataCallout.Line? in
            column.values[index] > 0
                ? DataCallout.Line(label: parts[index].name, value: text(column.values[index]), color: parts[index].color) : nil
        }
        if lines.count != 1 { lines.append(DataCallout.Line(label: lines.isEmpty ? nil : String(localized: "Total"), value: text(column.total))) }
        return DataCallout(column.title, lines: lines)
    }
}

private struct StackedColumnsInk: View, Equatable {
    let columns: [YouColumn]
    let parts: [YouPart]
    let scale: YouScale
    let labels: [String]
    let lit: Int?
    let plot: CGRect

    var body: some View {
        Canvas { context, _ in
            let rightToLeft = AppLanguage.isRightToLeft
            let top = CGFloat(max(scale.top, 1))
            for (index, value) in scale.lines.enumerated() {
                let y = plot.maxY - plot.height * CGFloat(value) / top
                var line = Path()
                line.move(to: CGPoint(x: plot.minX, y: y))
                line.addLine(to: CGPoint(x: plot.maxX, y: y))
                context.stroke(line, with: .color(.primary.opacity(0.12)), lineWidth: 0.5)
                context.inkLabel(labels[index], at: CGPoint(x: rightToLeft ? plot.maxX + 5 : plot.minX - 5, y: y),
                              anchor: rightToLeft ? .leading : .trailing, size: 9)
            }
            var base = Path()
            base.move(to: CGPoint(x: plot.minX, y: plot.maxY))
            base.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
            context.stroke(base, with: .color(.primary.opacity(0.25)), lineWidth: 0.5)

            let step = plot.width / CGFloat(max(columns.count, 1))
            let width = min(max(step * 0.72, 1.5), 34)
            for (index, column) in columns.enumerated() {
                let middle = plot.minX + (CGFloat(index) + 0.5) * step
                let total = column.total
                if total > 0 {
                    let full = plot.height * CGFloat(total) / top
                    let shape = CGRect(x: middle - width / 2, y: plot.maxY - max(full, 1.5), width: width, height: max(full, 1.5))
                    var clipped = context
                    clipped.clip(to: UnevenTop(radius: min(width / 3, 4)).path(in: shape))
                    var y = plot.maxY
                    for (part, amount) in column.values.enumerated() where amount > 0 {
                        let tall = plot.height * CGFloat(amount) / top
                        let piece = CGRect(x: shape.minX, y: y - max(tall - (tall > 3 ? 1 : 0), 0.8), width: width, height: max(tall - (tall > 3 ? 1 : 0), 0.8))
                        clipped.fill(Path(piece), with: .color(parts[part].color.opacity(lit == nil || lit == part ? 1 : 0.2)))
                        y -= tall
                    }
                }
                if !column.axis.isEmpty {
                    // Centred under its column, and whole: the last day's name leans back inside the edge.
                    let name = context.resolve(Text(column.axis).font(.system(size: 9)).monospacedDigit().foregroundColor(.secondary))
                    let half = name.measure(in: CGSize(width: 200, height: 20)).width / 2
                    context.draw(name, at: CGPoint(x: min(max(middle, min(plot.minX, 6) + half), plot.maxX - half), y: plot.maxY + 11), anchor: .center)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A column's shape: square where it stands, rounded where it ends.
private struct UnevenTop: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + radius), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// The parts' names beside their colours.
struct PartsLegend: View {
    let parts: [YouPart]

    var body: some View {
        FlowLayout(spacing: 10) {
            ForEach(parts.indices, id: \.self) { index in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2.5).fill(parts[index].color).frame(width: 9, height: 9)
                    Text(parts[index].name)
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }
}

// MARK: - A year in squares

/// Twelve months, a row each, a square for each day, stronger the more was done. Today wears a ring.
struct YearSquares: View {
    struct Month: Equatable {
        let name: String
        /// Each day's key and amount, from the 1st; days still to come are left out.
        let days: [(key: String, amount: Int)]

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.name == rhs.name && lhs.days.count == rhs.days.count && zip(lhs.days, rhs.days).allSatisfy { $0.key == $1.key && $0.amount == $1.amount }
        }
    }

    let months: [Month]
    let color: Color
    let text: (Int) -> String
    let today: String
    let open: (String) -> Void

    /// The last twelve months of a day's amounts by its key, each month from its first day to its last
    /// (this one to today).
    static func lastYear(_ days: [String: Int], today: String) -> [Month] {
        let calendar = Calendar(identifier: .gregorian)
        guard let now = ActivityLog.date(fromKey: today), let month = calendar.dateInterval(of: .month, for: now)?.start else { return [] }
        return (0 ..< 12).reversed().compactMap { back -> Month? in
            guard let start = calendar.date(byAdding: .month, value: -back, to: month),
                  let length = calendar.range(of: .day, in: .month, for: start)?.count else { return nil }
            let prefix = Settings.dayKey(start).prefix(8)
            return Month(name: start.formatted(.civilMonths.month(.abbreviated)), days: (1 ... length).compactMap { number in
                let key = String(prefix + (number < 10 ? "0\(number)" : "\(number)"))
                return key > today ? nil : (key, days[key] ?? 0)
            })
        }
    }

    /// Room for the month at a row's start, measured: Arabic and Tamil write some of theirs out whole.
    private static let label: CGFloat = {
        let calendar = Calendar(identifier: .gregorian)
        let names = (1 ... 12).compactMap { calendar.date(from: DateComponents(year: 2026, month: $0, day: 1))?.formatted(.civilMonths.month(.abbreviated)) }
        return max(30, DataTextWidth.widest(names, size: 9, weight: .medium) + 6)
    }()
    private static let gap: CGFloat = 2
    private static let row: CGFloat = 14

    struct Spot: Hashable { let month: Int, day: Int }

    private static func cell(_ month: Int, _ day: Int, width: CGFloat) -> CGRect {
        let side = max((width - label - gap * 30) / 31, 2)
        let along = CGFloat(day) * (side + gap)
        let x = AppLanguage.isRightToLeft ? width - label - along - side : label + along
        return CGRect(x: x, y: CGFloat(month) * (row + gap), width: side, height: row)
    }

    var body: some View {
        let most = max(months.flatMap { $0.days.map(\.amount) }.max() ?? 1, 1)
        VStack(alignment: .leading, spacing: 10) {
            ScrubPicture(
                ink: { size in YearSquaresInk(months: months, most: most, color: color, width: size.width).equatable() },
                find: { point, size -> Spot? in
                    let first = Self.cell(0, 0, width: size.width)
                    let month = Int(point.y / (Self.row + Self.gap))
                    let along = AppLanguage.isRightToLeft ? first.maxX - point.x : point.x - first.minX
                    let day = Int((along / (first.width + Self.gap)).rounded(.down))
                    guard months.indices.contains(month), months[month].days.indices.contains(day) else { return nil }
                    return Spot(month: month, day: day)
                },
                mark: { spot, size in
                    if let here = place(of: today) {
                        ring(Self.cell(here.month, here.day, width: size.width), width: 1.5)
                    }
                    if let spot {
                        ring(Self.cell(spot.month, spot.day, width: size.width), width: 2)
                    }
                },
                anchor: { spot, size in
                    let cell = Self.cell(spot.month, spot.day, width: size.width)
                    return CGPoint(x: cell.midX, y: cell.minY - 2)
                },
                callout: { spot in
                    let day = months[spot.month].days[spot.day]
                    return DataCallout(ActivityLog.date(fromKey: day.key).map(YouText.day), value: text(day.amount), color: color)
                },
                tap: { spot in open(months[spot.month].days[spot.day].key) }
            )
            .frame(height: CGFloat(months.count) * (Self.row + Self.gap))

            HStack(spacing: 4) {
                Text("Less")
                ForEach(0..<5, id: \.self) { step in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(YearSquaresInk.ink(step == 0 ? 0 : step * step, most: 16, color: color))
                        .frame(width: 10, height: 10)
                }
                Text("More")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The last twelve months, day by day")
        .accessibilityValue(months.map { month in "\(month.name): \(text(month.days.reduce(0) { $0 + $1.amount }))" }.joined(separator: ", "))
    }

    private func place(of key: String) -> Spot? {
        for (month, entry) in months.enumerated() {
            if let day = entry.days.firstIndex(where: { $0.key == key }) { return Spot(month: month, day: day) }
        }
        return nil
    }

    private func ring(_ cell: CGRect, width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
            .strokeBorder(Color.primary, lineWidth: width)
            .frame(width: cell.width + 4, height: cell.height + 4)
            .position(x: cell.midX, y: cell.midY)
            .allowsHitTesting(false)
    }

    private struct YearSquaresInk: View, Equatable {
        let months: [Month]
        let most: Int
        let color: Color
        let width: CGFloat

        /// The square root, so a quiet day beside the busiest one still shows its colour.
        static func ink(_ amount: Int, most: Int, color: Color) -> Color {
            amount == 0 ? Color.primary.opacity(0.07)
                : color.opacity(0.22 + 0.78 * (Double(min(amount, most)) / Double(most)).squareRoot())
        }

        var body: some View {
            Canvas { context, _ in
                for (row, month) in months.enumerated() {
                    for (column, day) in month.days.enumerated() {
                        context.fill(Path(roundedRect: YearSquares.cell(row, column, width: width), cornerRadius: 2.2),
                                     with: .color(Self.ink(day.amount, most: most, color: color)))
                    }
                    let rightToLeft = AppLanguage.isRightToLeft
                    context.inkLabel(month.name, at: CGPoint(x: rightToLeft ? width : 0, y: YearSquares.cell(row, 0, width: width).midY),
                                  anchor: rightToLeft ? .trailing : .leading, size: 9, weight: .medium)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - The day as a dial

/// A clock of 24 hours, noon at the top: a petal for each hour as large as the time spent in it, cut by
/// tab, with today's prayers on the rim. The middle reads out the hour last touched, or the busiest: a
/// tap on the middle goes back to it.
struct DayRose: View {
    struct Prayer: Equatable {
        let name: String
        /// Hours since midnight.
        let at: Double
    }

    /// Each part's seconds, hour by hour.
    let hours: [[Int]]
    let parts: [YouPart]
    var prayers: [Prayer] = []
    var lit: Int? = nil
    /// An hour's amount in words: time spent, or a count.
    var text: (Int) -> String = YouText.time

    private struct Frame {
        let center: CGPoint
        let rim: CGFloat
        let petals: CGFloat
        let hole: CGFloat

        init(_ size: CGSize, named: Bool) {
            center = CGPoint(x: size.width / 2, y: size.height / 2)
            rim = max(min(size.width / 2 - (named ? 48 : 8), size.height / 2 - (named ? 22 : 8)), 60)
            petals = rim - 19
            hole = rim * 0.36
        }
    }

    private func total(_ hour: Int) -> Int { hours.reduce(0) { $0 + $1[hour] } }

    var body: some View {
        let totals = (0..<24).map(total)
        let busiest = totals.indices.max { totals[$0] < totals[$1] } ?? 0
        ScrubPicture(
            ink: { size in
                DayRoseInk(hours: hours, parts: parts, prayers: prayers.map(\.at), lit: lit, size: size, named: !prayers.isEmpty).equatable()
            },
            find: { point, size -> Int? in
                let frame = Frame(size, named: !prayers.isEmpty)
                // The centre is the busiest hour's: a finger there reads that again.
                guard hypot(point.x - frame.center.x, point.y - frame.center.y) > frame.hole * 0.7 else { return nil }
                return (Int(YouRound.angle(of: point, from: frame.center) / 15) + 12) % 24
            },
            mark: { spot, size in
                let frame = Frame(size, named: !prayers.isEmpty)
                if let spot {
                    YouRound.slice(frame.center, inner: frame.hole, outer: frame.petals,
                              from: Double(spot - 12) * 15, to: Double(spot - 11) * 15)
                        .stroke(Color.primary, lineWidth: 1.5)
                        .allowsHitTesting(false)
                }
                readout(spot ?? busiest, totals: totals, resting: spot == nil)
                    .frame(width: frame.hole * 1.8)
                    .position(frame.center)
                    .allowsHitTesting(false)

                #if HAS_ADHAN
                if !prayers.isEmpty {
                    RadialLabelsLayout(angles: prayers.map { ($0.at - 12) * 15 }, radius: frame.rim, gap: 5) {
                        ForEach(prayers.indices, id: \.self) { index in
                            Text(prayers[index].name)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color.primary)
                                .fixedSize()
                        }
                    }
                    .frame(width: size.width, height: size.height)
                    .allowsHitTesting(false)
                }
                #endif
            },
            turns: { point, size in
                let frame = Frame(size, named: !prayers.isEmpty)
                let distance = hypot(point.x - frame.center.x, point.y - frame.center.y)
                return distance > frame.hole * 0.7 && distance < frame.rim + 12
            },
            stays: true
        )
        .aspectRatio(1.17, contentMode: .fit)
        .frame(maxWidth: 400)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(totals.indices.filter { totals[$0] > 0 }.map { "\(YouText.hour($0)): \(text(totals[$0]))" }.joined(separator: ", "))
    }

    private func readout(_ hour: Int, totals: [Int], resting: Bool) -> some View {
        VStack(spacing: 1) {
            if resting {
                Text("Busiest")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Text(YouText.hour(hour))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.primary)
            Text(text(totals[hour]))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.primary)
            if !resting, let most = hours.indices.max(by: { hours[$0][hour] < hours[$1][hour] }), hours.count > 1, hours[most][hour] > 0 {
                HStack(spacing: 3) {
                    Circle().fill(parts[most].color).frame(width: 6, height: 6)
                    Text(parts[most].name)
                }
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.center)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private struct DayRoseInk: View, Equatable {
        let hours: [[Int]]
        let parts: [YouPart]
        let prayers: [Double]
        let lit: Int?
        let size: CGSize
        let named: Bool

        var body: some View {
            Canvas { context, _ in
                let frame = Frame(size, named: named)
                let center = frame.center
                // The face: day above, night below, so the dial reads as a sky.
                let face = Path(ellipseIn: CGRect(x: center.x - frame.rim, y: center.y - frame.rim, width: frame.rim * 2, height: frame.rim * 2))
                context.fill(face, with: .color(.primary.opacity(0.04)))
                context.stroke(face, with: .color(.primary.opacity(0.16)), lineWidth: 1)
                for share in [0.5, 1.0] {
                    let radius = CGFloat((Double(frame.hole * frame.hole) + share * Double(frame.petals * frame.petals - frame.hole * frame.hole)).squareRoot())
                    context.stroke(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                                   with: .color(.primary.opacity(0.09)), lineWidth: 0.5)
                }
                let totals = (0..<24).map { hour in hours.reduce(0) { $0 + $1[hour] } }
                let most = Double(max(totals.max() ?? 1, 1))
                let inner = Double(frame.hole * frame.hole), room = Double(frame.petals * frame.petals) - inner
                for hour in 0..<24 {
                    // By area: an hour with twice the time has a petal twice as large, not four times.
                    let from = Double(hour - 12) * 15 + 0.9, to = from + 13.2
                    if totals[hour] == 0 {
                        context.fill(YouRound.slice(center, inner: frame.hole, outer: frame.hole + 2, from: from, to: to), with: .color(.primary.opacity(0.12)))
                    }
                    var below = 0.0
                    for (part, seconds) in hours.enumerated() where seconds[hour] > 0 {
                        let above = below + Double(seconds[hour])
                        let slice = YouRound.slice(center, inner: CGFloat((inner + room * below / most).squareRoot()),
                                              outer: CGFloat((inner + room * above / most).squareRoot()), from: from, to: to)
                        context.fill(slice, with: .color(parts[part].color.opacity(lit == nil || lit == part ? 1 : 0.16)))
                        below = above
                    }
                    let figure = ((hour + 11) % 12) + 1
                    if hour.isMultiple(of: 3) {
                        let twentyFour = !Self.twelveHours
                        context.inkLabel((twentyFour ? hour : figure).formatted().localizedDigits,
                                      at: YouRound.point(center, frame.rim - 9, Double(hour - 12) * 15), anchor: .center, size: 9,
                                      weight: hour.isMultiple(of: 12) ? .bold : .regular)
                    } else {
                        var tick = Path()
                        tick.move(to: YouRound.point(center, frame.rim - 6, Double(hour - 12) * 15))
                        tick.addLine(to: YouRound.point(center, frame.rim - 11, Double(hour - 12) * 15))
                        context.stroke(tick, with: .color(.primary.opacity(0.2)), lineWidth: 1)
                    }
                }
                for prayer in prayers {
                    let dot = YouRound.point(center, frame.rim, (prayer - 12) * 15)
                    context.fill(Path(ellipseIn: CGRect(x: dot.x - 4, y: dot.y - 4, width: 8, height: 8)), with: .color(UsageArea.adhan.color))
                    context.stroke(Path(ellipseIn: CGRect(x: dot.x - 4, y: dot.y - 4, width: 8, height: 8)), with: .color(Color(.systemBackground)), lineWidth: 1.5)
                }
            }
            .accessibilityHidden(true)
        }

        private static var twelveHours: Bool {
            // The app's own Time Format first, as every other hour in these charts: with it on 24 hours over a
            // 12-hour phone, the rim read 12, 3, 6, 9 while the petal under a finger said 21:00 (2026-12-25).
            switch ClockFormat.style.hours {
            case .twelve: return true
            case .twentyFour: return false
            case .automatic: return DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") ?? true
            }
        }
    }
}

// MARK: - The week, hour by hour

/// Seven days down, 24 hours across, each hour stronger the more time is spent in it.
struct WeekHours: View {
    /// Seconds by weekday (0 is Sunday) and hour: 7 x 24.
    let seconds: [Int]
    let color: Color

    private static let label: CGFloat = 32
    private static let gap: CGFloat = 2
    private static let row: CGFloat = 20

    struct Spot: Hashable { let row: Int, hour: Int }

    /// The weekdays in the order the calendar starts them.
    private var weekdays: [Int] {
        let first = Calendar.current.firstWeekday - 1
        return (0..<7).map { (first + $0) % 7 }
    }

    private static func cell(_ row: Int, _ hour: Int, width: CGFloat) -> CGRect {
        let side = max((width - label - gap * 23) / 24, 2)
        let along = CGFloat(hour) * (side + gap)
        return CGRect(x: AppLanguage.isRightToLeft ? width - label - along - side : label + along,
                      y: CGFloat(row) * (self.row + gap), width: side, height: self.row)
    }

    var body: some View {
        let weekdays = weekdays
        ScrubPicture(
            ink: { size in WeekHoursInk(seconds: seconds, weekdays: weekdays, color: color, width: size.width).equatable() },
            find: { point, size -> Spot? in
                let first = Self.cell(0, 0, width: size.width)
                let along = AppLanguage.isRightToLeft ? first.maxX - point.x : point.x - first.minX
                let row = Int(point.y / (Self.row + Self.gap)), hour = Int((along / (first.width + Self.gap)).rounded(.down))
                return (0..<7).contains(row) && (0..<24).contains(hour) ? Spot(row: row, hour: hour) : nil
            },
            mark: { spot, size in
                if let spot {
                    let cell = Self.cell(spot.row, spot.hour, width: size.width)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: 1.5)
                        .frame(width: cell.width + 4, height: cell.height + 4)
                        .position(x: cell.midX, y: cell.midY)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let cell = Self.cell(spot.row, spot.hour, width: size.width)
                return CGPoint(x: cell.midX, y: cell.minY - 2)
            },
            callout: { spot in
                DataCallout("\(Calendar.current.weekdaySymbols[weekdays[spot.row]]), \(YouText.hour(spot.hour))",
                            value: YouText.time(seconds[weekdays[spot.row] * 24 + spot.hour]), color: color)
            }
        )
        .frame(height: 7 * (Self.row + Self.gap) + 16)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(weekdays.map { day in
            "\(Calendar.current.weekdaySymbols[day]): \(YouText.time(seconds[(day * 24)..<(day * 24 + 24)].reduce(0, +)))"
        }.joined(separator: ", "))
    }

    private struct WeekHoursInk: View, Equatable {
        let seconds: [Int]
        let weekdays: [Int]
        let color: Color
        let width: CGFloat

        var body: some View {
            Canvas { context, _ in
                let most = Double(max(seconds.max() ?? 1, 1))
                let rightToLeft = AppLanguage.isRightToLeft
                for (row, weekday) in weekdays.enumerated() {
                    for hour in 0..<24 {
                        let amount = Double(seconds[weekday * 24 + hour])
                        context.fill(Path(roundedRect: WeekHours.cell(row, hour, width: width), cornerRadius: 2.5),
                                     with: .color(amount == 0 ? .primary.opacity(0.07) : color.opacity(0.2 + 0.8 * (amount / most).squareRoot())))
                    }
                    context.inkLabel(Calendar.current.shortWeekdaySymbols[weekday],
                                  at: CGPoint(x: rightToLeft ? width : 0, y: WeekHours.cell(row, 0, width: width).midY),
                                  anchor: rightToLeft ? .trailing : .leading, size: 9, weight: .medium)
                }
                for hour in stride(from: 0, to: 24, by: 6) {
                    let cell = WeekHours.cell(6, hour, width: width)
                    context.inkLabel(YouText.clock(hour), at: CGPoint(x: rightToLeft ? cell.maxX : cell.minX, y: cell.maxY + 9),
                                  anchor: rightToLeft ? .trailing : .leading, size: 9)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Streaks

/// Every run of days as an arch over the line of days it crosses, as tall as it is long.
struct StreakArcs: View {
    struct Run: Equatable, Hashable {
        /// Days from the line's start, and how many of the line's days it crosses.
        let start: Int
        let span: Int
        /// The days it counts: one forgiven in the middle is crossed and not counted.
        let days: Int
    }

    let runs: [Run]
    let first: Date
    /// The line's days, the last of them today.
    let days: Int
    let color: Color

    private static let height: CGFloat = 132
    private static let foot: CGFloat = 18

    private func x(_ day: Double, _ width: CGFloat) -> CGFloat {
        let along = CGFloat(day) / CGFloat(max(days, 1)) * width
        return AppLanguage.isRightToLeft ? width - along : along
    }

    private var longest: Run? { runs.max { $0.days < $1.days } }

    var body: some View {
        let longest = longest
        ScrubPicture(
            ink: { size in StreakArcsInk(runs: runs, first: first, days: days, color: color, size: size).equatable() },
            find: { point, size -> Run? in
                // The run the finger stands under, or the nearest one to it.
                runs.min { gap($0, point.x, size.width) < gap($1, point.x, size.width) }
            },
            mark: { spot, size in
                if let run = spot ?? longest {
                    let from = x(Double(run.start), size.width), to = x(Double(run.start + run.span), size.width)
                    StreakArcsInk.arch(from: from, to: to, base: size.height - Self.foot, tall: StreakArcsInk.tall(run.days, longest: longest?.days ?? 1, in: size))
                        .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .allowsHitTesting(false)
                    if spot == nil {
                        Text(Self.length(run.days))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Color.primary)
                            .fixedSize()
                            .position(x: min(max((from + to) / 2, 24), size.width - 24), y: 8)
                            .allowsHitTesting(false)
                    }
                }
            },
            anchor: { run, size in
                CGPoint(x: x(Double(run.start) + Double(run.span) / 2, size.width), y: 0)
            },
            callout: { run in
                DataCallout(Self.length(run.days),
                            value: "\(YouText.day(date(run.start)))" + (run.span > 1 ? " – \(YouText.day(date(run.start + run.span - 1)))" : ""), color: color)
            }
        )
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(longest.map { Self.length($0.days) } ?? "")
    }

    private static func length(_ days: Int) -> String {
        days == 1 ? String(localized: "1 day") : String(localized: "\(days) days")
    }

    private func date(_ day: Int) -> Date { Calendar.current.date(byAdding: .day, value: day, to: first) ?? first }

    private func gap(_ run: Run, _ at: CGFloat, _ width: CGFloat) -> CGFloat {
        let from = x(Double(run.start), width), to = x(Double(run.start + run.span), width)
        let low = min(from, to), high = max(from, to)
        return at < low ? low - at : at > high ? at - high : 0
    }

    private struct StreakArcsInk: View, Equatable {
        let runs: [Run]
        let first: Date
        let days: Int
        let color: Color
        let size: CGSize

        static func tall(_ length: Int, longest: Int, in size: CGSize) -> CGFloat {
            max((size.height - StreakArcs.foot - 20) * CGFloat((Double(length) / Double(max(longest, 1))).squareRoot()), 5)
        }

        static func arch(from: CGFloat, to: CGFloat, base: CGFloat, tall: CGFloat) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: from, y: base))
            path.addCurve(to: CGPoint(x: to, y: base), control1: CGPoint(x: from, y: base - tall * 4 / 3), control2: CGPoint(x: to, y: base - tall * 4 / 3))
            return path
        }

        var body: some View {
            Canvas { context, _ in
                let base = size.height - StreakArcs.foot
                let rightToLeft = AppLanguage.isRightToLeft
                func x(_ day: Double) -> CGFloat {
                    let along = CGFloat(day) / CGFloat(max(days, 1)) * size.width
                    return rightToLeft ? size.width - along : along
                }
                let longest = runs.map(\.days).max() ?? 1
                for run in runs.sorted(by: { $0.days > $1.days }) {
                    let arch = Self.arch(from: x(Double(run.start)), to: x(Double(run.start + run.span)), base: base,
                                         tall: Self.tall(run.days, longest: longest, in: size))
                    context.fill(arch, with: .linearGradient(Gradient(colors: [color.opacity(0.42), color.opacity(0.08)]),
                                                             startPoint: CGPoint(x: 0, y: 12), endPoint: CGPoint(x: 0, y: base)))
                    context.stroke(arch, with: .color(color.opacity(0.65)), lineWidth: 1)
                }
                var line = Path()
                line.move(to: CGPoint(x: 0, y: base))
                line.addLine(to: CGPoint(x: size.width, y: base))
                context.stroke(line, with: .color(.primary.opacity(0.25)), lineWidth: 0.5)
                // The months under the line, as many as there is room for.
                let calendar = Calendar.current
                let room = max(Int((Double(days) / 30.4 * 34 / Double(max(size.width, 1))).rounded(.up)), 1)
                var month = calendar.dateInterval(of: .month, for: first)?.end ?? first
                var count = 0
                while let offset = calendar.dateComponents([.day], from: calendar.startOfDay(for: first), to: month).day, offset < days {
                    if count.isMultiple(of: room) {
                        let at = x(Double(offset))
                        var tick = Path()
                        tick.move(to: CGPoint(x: at, y: base))
                        tick.addLine(to: CGPoint(x: at, y: base + 4))
                        context.stroke(tick, with: .color(.primary.opacity(0.25)), lineWidth: 0.5)
                        if at > 10, at < size.width - 10 {
                            context.inkLabel(month.formatted(.civilMonths.month(.abbreviated)), at: CGPoint(x: at, y: base + 11), anchor: .center, size: 9)
                        }
                    }
                    count += 1
                    guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
                    month = next
                }
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - The five prayers

#if HAS_ADHAN
/// The five prayers as a pentagon, each corner one prayer, the shape reaching towards the corners of the
/// ones kept most: all that were prayed, and within them the ones prayed on time.
struct PrayerPentagon: View {
    struct Corner: Equatable {
        let name: String
        /// Of the days it was due, 0 to 1.
        let prayed: Double
        let onTime: Double
        let prayedCount: Int
        let onTimeCount: Int
        let due: Int
    }

    let corners: [Corner]

    private static func frame(_ size: CGSize) -> (center: CGPoint, radius: CGFloat) {
        let radius = min(size.width / 2 - 54, (size.height - 46) / 1.81)
        return (CGPoint(x: size.width / 2, y: radius + 26), max(radius, 40))
    }

    var body: some View {
        ScrubPicture(
            ink: { size in PrayerPentagonInk(corners: corners, size: size).equatable() },
            find: { point, size -> Int? in
                guard !corners.isEmpty else { return nil }
                let turn = 360 / Double(corners.count)
                return Int((YouRound.angle(of: point, from: Self.frame(size).center) / turn).rounded()) % corners.count
            },
            mark: { spot, size in
                let (center, radius) = Self.frame(size)
                ForEach(corners.indices, id: \.self) { index in
                    let degrees = Double(index) * 360 / Double(corners.count)
                    let at = YouRound.point(center, radius + 20, degrees)
                    let side = sin(degrees * .pi / 180)
                    VStack(spacing: 0) {
                        Text(corners[index].name)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.primary)
                        Text(corners[index].onTime.formatted(.percent.precision(.fractionLength(0))))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize()
                    .position(x: min(max(at.x + CGFloat(side) * 10, 26), size.width - 26), y: at.y)
                    .allowsHitTesting(false)
                }
                if let spot {
                    let degrees = Double(spot) * 360 / Double(corners.count)
                    Path { path in
                        path.move(to: center)
                        path.addLine(to: YouRound.point(center, radius, degrees))
                    }
                    .stroke(Color.primary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let (center, radius) = Self.frame(size)
                let at = YouRound.point(center, radius * 0.5, Double(spot) * 360 / Double(corners.count))
                return CGPoint(x: at.x, y: max(at.y - 10, 70))
            },
            callout: { spot in
                let corner = corners[spot]
                return DataCallout(corner.name, lines: [
                    DataCallout.Line(label: PrayerMark.onTime.shortTitle, value: "\(corner.onTimeCount.formatted()) / \(corner.due.formatted())", color: PrayerMark.onTime.tint),
                    DataCallout.Line(label: PrayerMark.late.shortTitle, value: (corner.prayedCount - corner.onTimeCount).formatted(), color: PrayerMark.late.tint),
                ])
            }
        )
        .aspectRatio(1.2, contentMode: .fit)
        .frame(maxWidth: 400)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(corners.map { "\($0.name): \($0.onTime.formatted(.percent.precision(.fractionLength(0)))) \(PrayerMark.onTime.shortTitle)" }.joined(separator: ", "))
    }

    private struct PrayerPentagonInk: View, Equatable {
        let corners: [Corner]
        let size: CGSize

        var body: some View {
            Canvas { context, _ in
                let (center, radius) = PrayerPentagon.frame(size)
                func shape(_ reach: (Int) -> Double) -> Path {
                    var path = Path()
                    for index in corners.indices {
                        let at = YouRound.point(center, radius * CGFloat(max(reach(index), 0.02)), Double(index) * 360 / Double(corners.count))
                        if index == 0 { path.move(to: at) } else { path.addLine(to: at) }
                    }
                    path.closeSubpath()
                    return path
                }
                for share in [0.25, 0.5, 0.75, 1] {
                    context.stroke(shape { _ in share }, with: .color(.primary.opacity(share == 1 ? 0.3 : 0.12)), lineWidth: share == 1 ? 1 : 0.5)
                }
                for index in corners.indices {
                    var spoke = Path()
                    spoke.move(to: center)
                    spoke.addLine(to: YouRound.point(center, radius, Double(index) * 360 / Double(corners.count)))
                    context.stroke(spoke, with: .color(.primary.opacity(0.12)), lineWidth: 0.5)
                }
                let prayed = shape { corners[$0].prayed }, onTime = shape { corners[$0].onTime }
                context.fill(prayed, with: .color(PrayerMark.late.tint.opacity(0.25)))
                context.stroke(prayed, with: .color(PrayerMark.late.tint), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                context.fill(onTime, with: .color(PrayerMark.onTime.tint.opacity(0.4)))
                context.stroke(onTime, with: .color(PrayerMark.onTime.tint), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                for index in corners.indices {
                    let at = YouRound.point(center, radius * CGFloat(max(corners[index].onTime, 0.02)), Double(index) * 360 / Double(corners.count))
                    context.fill(Path(ellipseIn: CGRect(x: at.x - 3.5, y: at.y - 3.5, width: 7, height: 7)), with: .color(PrayerMark.onTime.tint))
                }
            }
            .accessibilityHidden(true)
        }
    }
}

/// The last thirty days as a wheel of five rings, Fajr outermost, a day to each step round it.
struct PrayerWheel: View {
    /// A day's key, and its five answers in the order of the day.
    struct Day: Equatable, Hashable {
        let key: String
        let marks: [PrayerMark?]
        let exempt: Bool
        /// Prayers the day counts (`YouRecord.isDue`): none before tracking began or on a paused day.
        let due: Int
    }

    let names: [String]
    let days: [Day]
    let open: (String) -> Void

    struct Spot: Hashable { let day: Int, ring: Int }

    /// The gap at the top, where the rings are named.
    private static let gap = 62.0
    private static let hole: CGFloat = 0.33

    private static func frame(_ size: CGSize) -> (center: CGPoint, radius: CGFloat) {
        (CGPoint(x: size.width / 2, y: size.height / 2), min(size.width, size.height) / 2 - 2)
    }

    /// Where a day stands: the oldest after the names, today before them, clockwise.
    private static func degrees(_ day: Double, of count: Int) -> Double {
        gap / 2 + day * (360 - gap) / Double(max(count, 1))
    }

    private static func ring(_ ring: Int, radius: CGFloat) -> (inner: CGFloat, outer: CGFloat) {
        let width = radius * (1 - hole) / 5
        return (radius - CGFloat(ring + 1) * width, radius - CGFloat(ring) * width)
    }

    var body: some View {
        ScrubPicture(
            ink: { size in PrayerWheelInk(days: days, size: size).equatable() },
            find: { point, size -> Spot? in
                let (center, radius) = Self.frame(size)
                let turn = YouRound.angle(of: point, from: center) - Self.gap / 2
                guard !days.isEmpty, turn >= -8, turn <= 360 - Self.gap + 8 else { return nil }
                let day = min(max(Int(turn / ((360 - Self.gap) / Double(days.count))), 0), days.count - 1)
                let reach = hypot(point.x - center.x, point.y - center.y)
                guard reach < radius + 12, reach > radius * Self.hole - 14 else { return nil }
                return Spot(day: day, ring: min(max(Int((radius - reach) / (radius * (1 - Self.hole) / 5)), 0), 4))
            },
            mark: { spot, size in
                let (center, radius) = Self.frame(size)
                ForEach(names.indices, id: \.self) { index in
                    let ring = Self.ring(index, radius: radius)
                    Text(names[index])
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(spot?.ring == index ? Color.primary : Color.secondary)
                        .fixedSize()
                        .position(x: center.x, y: center.y - (ring.inner + ring.outer) / 2)
                        .allowsHitTesting(false)
                }
                if let spot {
                    let ring = Self.ring(spot.ring, radius: radius)
                    YouRound.slice(center, inner: ring.inner, outer: ring.outer,
                              from: Self.degrees(Double(spot.day), of: days.count), to: Self.degrees(Double(spot.day + 1), of: days.count))
                        .stroke(Color.primary, lineWidth: 2)
                        .allowsHitTesting(false)
                }
                readout(spot)
                    .frame(width: radius * Self.hole * 1.7)
                    .position(center)
                    .allowsHitTesting(false)
            },
            tap: { spot in open(days[spot.day].key) }
        )
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 330)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(PrayerMark.allCases.map { mark in
            "\(mark.shortTitle): \(days.reduce(0) { $0 + $1.marks.filter { $0 == mark }.count }.formatted())"
        }.joined(separator: ", "))
    }

    @ViewBuilder
    private func readout(_ spot: Spot?) -> some View {
        let due = days.reduce(0) { $0 + $1.due }
        let onTime = days.filter { $0.due > 0 }.flatMap(\.marks).filter { $0 == .onTime }.count
        VStack(spacing: 1) {
            if let spot {
                let day = days[spot.day]
                Text(ActivityLog.date(fromKey: day.key).map(YouText.day) ?? "")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Text(names[spot.ring])
                    .font(.system(size: 13, weight: .bold))
                Text(day.marks[spot.ring]?.shortTitle ?? (day.exempt ? String(localized: "Paused") : String(localized: "Not marked")))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(day.marks[spot.ring]?.tint ?? Color.secondary)
            } else {
                Text((due > 0 ? Double(onTime) / Double(due) : 0).formatted(.percent.precision(.fractionLength(0))))
                    .font(.title2.weight(.bold))
                Text(PrayerMark.onTime.shortTitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.center)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private struct PrayerWheelInk: View, Equatable {
        let days: [Day]
        let size: CGSize

        var body: some View {
            Canvas { context, _ in
                let (center, radius) = PrayerWheel.frame(size)
                for (index, day) in days.enumerated() {
                    let from = PrayerWheel.degrees(Double(index), of: days.count), to = PrayerWheel.degrees(Double(index + 1), of: days.count)
                    for ring in 0..<5 {
                        let reach = PrayerWheel.ring(ring, radius: radius)
                        let slice = YouRound.slice(center, inner: reach.inner + 0.75, outer: reach.outer - 0.75, from: from + 0.4, to: to - 0.4)
                        let mark = ring < day.marks.count ? day.marks[ring] : nil
                        context.fill(slice, with: .color(mark?.tint ?? .primary.opacity(day.exempt ? 0.14 : 0.06)))
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}
#endif

// MARK: - The Quran

#if HAS_QURAN
/// Every page of the mushaf, a row for each juz, lit by how much of it has been read.
struct ReadPages: View {
    let atlas: MushafAtlas
    /// Each page's read ayahs out of its ayahs, 0 to 1.
    let read: [Int: Double]
    let color: Color
    /// A revision's pages: the words say revised, and a short set numbers every juz.
    var revises = false
    let open: (MushafAtlas.Sheet) -> Void

    struct Spot: Hashable { let row: Int, column: Int }

    private static let row: CGFloat = 13
    private static let gap: CGFloat = 2
    private static let label: CGFloat = 20

    private static func metrics(_ width: CGFloat, columns: Int) -> PageMosaicMetrics {
        PageMosaicMetrics(width: width, columns: columns, label: label, gap: gap, rowHeight: row)
    }

    var body: some View {
        let rows = MushafPages.rows(atlas)
        let columns = max(rows.map(\.count).max() ?? 20, 1)
        VStack(spacing: 12) {
            ScrubPicture(
                ink: { size in ReadPagesInk(rows: rows, read: read, color: color, metrics: Self.metrics(size.width, columns: columns)).equatable() },
                find: { point, size -> Spot? in
                    let spot = Self.metrics(size.width, columns: columns).spot(point)
                    guard rows.indices.contains(spot.row), rows[spot.row].indices.contains(spot.column) else { return nil }
                    return Spot(row: spot.row, column: spot.column)
                },
                mark: { spot, size in
                    if let spot {
                        let cell = Self.metrics(size.width, columns: columns).cell(row: spot.row, column: spot.column)
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .strokeBorder(Color.primary, lineWidth: 2)
                            .frame(width: cell.width + 4, height: cell.height + 4)
                            .position(x: cell.midX, y: cell.midY)
                            .allowsHitTesting(false)
                    }
                },
                anchor: { spot, size in
                    let cell = Self.metrics(size.width, columns: columns).cell(row: spot.row, column: spot.column)
                    return CGPoint(x: cell.midX, y: cell.minY - 2)
                },
                callout: { spot in
                    let sheet = rows[spot.row][spot.column]
                    return DataCallout(String(localized: "Page \(sheet.id)"), lines: [
                        DataCallout.Line(value: revises ? String(localized: "\((read[sheet.id] ?? 0).formatted(.percent.precision(.fractionLength(0)))) revised")
                                            : String(localized: "\((read[sheet.id] ?? 0).formatted(.percent.precision(.fractionLength(0)))) read"), color: color),
                        DataCallout.Line(value: String(localized: "Surah \(sheet.firstSurah), \(atlas.span(sheet.firstSurah)?.name ?? "")")),
                        DataCallout.Line(value: String(localized: "Juz \(sheet.juz)")),
                    ])
                },
                tap: { spot in open(rows[spot.row][spot.column]) }
            )
            .frame(height: max(CGFloat(rows.count) * (Self.row + Self.gap) - Self.gap, 1))
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)

            InkLegend {
                InkKey(title: revises ? String(localized: "Revised") : YouText.readName) { RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 10) }
                InkKey(title: String(localized: "Partly")) { RoundedRectangle(cornerRadius: 2).fill(color.opacity(0.45)).frame(width: 8, height: 10) }
                InkKey(title: String(localized: "Not yet")) { RoundedRectangle(cornerRadius: 2).fill(Color.primary.opacity(0.1)).frame(width: 8, height: 10) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Every page of the mushaf")
        .accessibilityValue(revises ? String(localized: "\(read.values.filter { $0 >= 1 }.count.formatted()) of \(atlas.sheets.count.formatted()) pages revised in full this cycle.")
                            : String(localized: "\(read.values.filter { $0 >= 1 }.count.formatted()) of \(atlas.sheets.count.formatted()) pages read in full."))
    }

    private struct ReadPagesInk: View, Equatable {
        let rows: [[MushafAtlas.Sheet]]
        let read: [Int: Double]
        let color: Color
        let metrics: PageMosaicMetrics

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.read == rhs.read && lhs.metrics == rhs.metrics && lhs.color == rhs.color && lhs.rows.count == rhs.rows.count
        }

        var body: some View {
            Canvas { context, _ in
                var full = Path(), none = Path()
                for (row, sheets) in rows.enumerated() {
                    for (column, sheet) in sheets.enumerated() {
                        let square = Path(roundedRect: metrics.cell(row: row, column: column), cornerRadius: 2)
                        let share = read[sheet.id] ?? 0
                        if share >= 1 {
                            full.addPath(square)
                        } else if share <= 0 {
                            none.addPath(square)
                        } else {
                            context.fill(square, with: .color(color.opacity(0.25 + 0.4 * share)))
                        }
                    }
                    if row == 0 || (row + 1).isMultiple(of: 5) || rows.count <= 12 {
                        context.inkLabel((sheets.first?.juz ?? row + 1).formatted().localizedDigits,
                                      at: CGPoint(x: metrics.labelX, y: metrics.cell(row: row, column: 0).midY), anchor: .center, size: 9, weight: .semibold)
                    }
                }
                context.fill(full, with: .color(color))
                context.fill(none, with: .color(.primary.opacity(0.08)))
            }
            .accessibilityHidden(true)
        }
    }
}

/// The 114 surahs side by side: a tower up for the times each was opened, and its reflection down for the
/// times it was played.
struct SurahReflection: View {
    struct Tower: Equatable {
        let surah: Int
        let name: String
        let opened: Int
        let played: Int
    }

    let towers: [Tower]
    let above: Color
    let below: Color
    let open: (Int) -> Void

    private static let water: CGFloat = 16

    /// By the square root, so a surah opened once still stands beside the one opened every Friday.
    private static func tall(_ count: Int, most: Int, room: CGFloat) -> CGFloat {
        count == 0 ? 0 : max(room * CGFloat((Double(count) / Double(max(most, 1))).squareRoot()), 2)
    }

    private func index(_ at: CGFloat, _ width: CGFloat) -> Int {
        let slot = min(max(Int(at / (width / CGFloat(max(towers.count, 1)))), 0), max(towers.count - 1, 0))
        return AppLanguage.isRightToLeft ? towers.count - 1 - slot : slot
    }

    private func middle(_ index: Int, _ width: CGFloat) -> CGFloat {
        let slot = AppLanguage.isRightToLeft ? towers.count - 1 - index : index
        return (CGFloat(slot) + 0.5) * width / CGFloat(max(towers.count, 1))
    }

    var body: some View {
        let most = max(towers.map { max($0.opened, $0.played) }.max() ?? 1, 1)
        ScrubPicture(
            ink: { size in SurahReflectionInk(towers: towers, most: most, above: above, below: below, size: size).equatable() },
            find: { point, size -> Int? in towers.isEmpty ? nil : index(point.x, size.width) },
            mark: { spot, size in
                if let spot {
                    Capsule()
                        .fill(Color.primary.opacity(0.35))
                        .frame(width: 1.5, height: size.height)
                        .position(x: middle(spot, size.width), y: size.height / 2)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in CGPoint(x: middle(spot, size.width), y: 0) },
            callout: { spot in
                let tower = towers[spot]
                return DataCallout(String(localized: "Surah \(tower.surah), \(tower.name)"), lines: [
                    DataCallout.Line(label: String(localized: "Opened"), value: tower.opened.formatted(), color: above),
                    DataCallout.Line(label: String(localized: "Played"), value: tower.played.formatted(), color: below),
                ])
            },
            tap: { spot in open(towers[spot].surah) }
        )
        .frame(height: 190)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(towers.filter { $0.opened + $0.played > 0 }.sorted { $0.opened + $0.played > $1.opened + $1.played }.prefix(8)
            .map { "\($0.name): \($0.opened.formatted()) \(String(localized: "Opened")), \($0.played.formatted()) \(String(localized: "Played"))" }.joined(separator: "; "))
    }

    private struct SurahReflectionInk: View, Equatable {
        let towers: [Tower]
        let most: Int
        let above: Color
        let below: Color
        let size: CGSize

        var body: some View {
            Canvas { context, _ in
                let room = (size.height - SurahReflection.water) / 2
                let step = size.width / CGFloat(max(towers.count, 1))
                let rightToLeft = AppLanguage.isRightToLeft
                var up = Path(), down = Path()
                for (index, tower) in towers.enumerated() {
                    let slot = rightToLeft ? towers.count - 1 - index : index
                    let x = CGFloat(slot) * step
                    let rise = SurahReflection.tall(tower.opened, most: most, room: room), fall = SurahReflection.tall(tower.played, most: most, room: room)
                    if rise > 0 { up.addRect(CGRect(x: x, y: room - rise, width: max(step - 0.6, 1), height: rise)) }
                    if fall > 0 { down.addRect(CGRect(x: x, y: size.height - room, width: max(step - 0.6, 1), height: fall)) }
                    if [1, 25, 50, 75, 100].contains(tower.surah) {
                        context.inkLabel(tower.surah.formatted().localizedDigits, at: CGPoint(x: min(max(x + step / 2, 6), size.width - 6), y: size.height / 2), anchor: .center, size: 9)
                    }
                }
                for y in [room, size.height - room] {
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y))
                    line.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(line, with: .color(.primary.opacity(0.18)), lineWidth: 0.5)
                }
                context.fill(up, with: .linearGradient(Gradient(colors: [above, above.opacity(0.75)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: room)))
                context.fill(down, with: .linearGradient(Gradient(colors: [below, below.opacity(0.3)]), startPoint: CGPoint(x: 0, y: size.height - room), endPoint: CGPoint(x: 0, y: size.height)))
            }
            .accessibilityHidden(true)
        }
    }
}
#endif

// MARK: - The hadith

#if HAS_HADITH
/// A book as a line from its first hadith to its last, a mark at each one opened, the latest the
/// strongest.
struct HadithTrailLane: View {
    struct Step: Equatable, Hashable {
        /// Its row in its book, and the book's rows.
        let row: Int
        let rows: Int
        /// Where it stands in its book, 0 to 1.
        let at: Double
        let reference: String
        let idInBook: Int
        let chapter: Int?
        let seen: Date?
        /// 1 for the latest hadith opened in any book, falling to 0 for the oldest remembered.
        let freshness: Double
    }

    let name: String
    let steps: [Step]
    let color: Color
    let open: (Step) -> Void

    private static func x(_ at: Double, _ width: CGFloat) -> CGFloat {
        4 + CGFloat(AppLanguage.isRightToLeft ? 1 - at : at) * (width - 8)
    }

    var body: some View {
        ScrubPicture(
            ink: { size in LaneInk(steps: steps, color: color, width: size.width).equatable() },
            find: { point, size -> Step? in
                steps.min { abs(Self.x($0.at, size.width) - point.x) < abs(Self.x($1.at, size.width) - point.x) }
            },
            mark: { spot, size in
                if let spot {
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: 3, height: 22)
                        .position(x: Self.x(spot.at, size.width), y: 11)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in CGPoint(x: Self.x(spot.at, size.width), y: 0) },
            callout: { spot in DataCallout(spot.reference, value: spot.seen.map(YouText.day) ?? "", color: color) },
            tap: open
        )
        .frame(height: 22)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(steps.count == 1 ? String(localized: "1 hadith") : String(localized: "\(steps.count) hadiths"))
    }

    private struct LaneInk: View, Equatable {
        let steps: [Step]
        let color: Color
        let width: CGFloat

        var body: some View {
            Canvas { context, _ in
                context.fill(Path(roundedRect: CGRect(x: 0, y: 9, width: width, height: 4), cornerRadius: 2), with: .color(.primary.opacity(0.1)))
                for step in steps.sorted(by: { $0.freshness < $1.freshness }) {
                    let x = HadithTrailLane.x(step.at, width)
                    context.fill(Path(roundedRect: CGRect(x: x - 1.25, y: 3, width: 2.5, height: 16), cornerRadius: 1.25),
                                 with: .color(color.opacity(0.3 + 0.7 * step.freshness)))
                }
            }
            .accessibilityHidden(true)
        }
    }
}
#endif

// MARK: - The dhikr

/// The last 33 days as a string of beads, each as large as the dhikr said that day, running round from
/// the long bead at its foot to today beside it.
struct DhikrBeads: View {
    struct Bead: Equatable {
        let key: String
        let count: Int
    }

    /// Oldest first, today last.
    let beads: [Bead]
    let color: Color
    let open: (String) -> Void

    /// Each bead's place on the string: an ellipse walked at an even pace from its foot.
    private static func places(_ count: Int, in size: CGSize) -> [CGPoint] {
        let string = oval(size)
        let turns = 720
        func point(_ turn: Int) -> CGPoint {
            // From the foot, clockwise: up the left side, over the top and down the right.
            let radians = Double(turn) / Double(turns) * 2 * .pi + .pi / 2
            return CGPoint(x: string.midX + string.width / 2 * CGFloat(cos(radians)), y: string.midY + string.height / 2 * CGFloat(sin(radians)))
        }
        var walked: [CGFloat] = [0]
        for turn in 1...turns {
            let from = point(turn - 1), to = point(turn)
            walked.append((walked.last ?? 0) + hypot(to.x - from.x, to.y - from.y))
        }
        let length = walked.last ?? 1
        // A space is kept at the foot for the long bead.
        let lead = length * 0.035
        return (0..<count).map { index in
            let target = lead + (length - lead * 2) * CGFloat(index) / CGFloat(max(count - 1, 1))
            let turn = walked.firstIndex { $0 >= target } ?? turns
            return point(AppLanguage.isRightToLeft ? turns - turn : turn)
        }
    }

    private static func oval(_ size: CGSize) -> CGRect {
        let width = min(size.width - 30, 320)
        return CGRect(x: (size.width - width) / 2, y: 16, width: width, height: size.height - 62)
    }

    private static func radius(_ count: Int, most: Int) -> CGFloat {
        count == 0 ? 3 : 5 + 6.5 * CGFloat((Double(count) / Double(max(most, 1))).squareRoot())
    }

    var body: some View {
        let most = max(beads.map(\.count).max() ?? 1, 1)
        let total = beads.reduce(0) { $0 + $1.count }
        ScrubPicture(
            ink: { size in BeadsInk(beads: beads, most: most, color: color, size: size).equatable() },
            find: { point, size -> Int? in
                let places = Self.places(beads.count, in: size)
                return places.indices.min { hypot(places[$0].x - point.x, places[$0].y - point.y) < hypot(places[$1].x - point.x, places[$1].y - point.y) }
            },
            mark: { spot, size in
                let string = Self.oval(size)
                if let spot, beads.indices.contains(spot) {
                    let place = Self.places(beads.count, in: size)[spot]
                    let reach = Self.radius(beads[spot].count, most: most) + 3
                    Circle()
                        .strokeBorder(Color.primary, lineWidth: 2)
                        .frame(width: reach * 2, height: reach * 2)
                        .position(place)
                        .allowsHitTesting(false)
                }
                VStack(spacing: 2) {
                    Text((spot.map { beads[$0].count } ?? total).formatted())
                        .font(.title.weight(.bold))
                        .monospacedDigit()
                    Text(spot.flatMap { ActivityLog.date(fromKey: beads[$0].key) }.map(YouText.day) ?? String(localized: "in 33 days"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: string.width * 0.7)
                .position(x: string.midX, y: string.midY)
                .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                .allowsHitTesting(false)
            },
            tap: { spot in open(beads[spot].key) }
        )
        .frame(height: 260)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(total.formatted())
    }

    private struct BeadsInk: View, Equatable {
        let beads: [Bead]
        let most: Int
        let color: Color
        let size: CGSize

        var body: some View {
            Canvas { context, _ in
                let string = DhikrBeads.oval(size)
                context.stroke(Path(ellipseIn: string), with: .color(.primary.opacity(0.3)), lineWidth: 1.5)

                // The long bead and its tassel, where a string is tied.
                let foot = CGPoint(x: string.midX, y: string.maxY)
                for strand in -3...3 {
                    var thread = Path()
                    thread.move(to: CGPoint(x: foot.x, y: foot.y + 20))
                    thread.addQuadCurve(to: CGPoint(x: foot.x + CGFloat(strand) * 2.6, y: foot.y + 42), control: CGPoint(x: foot.x + CGFloat(strand) * 2.4, y: foot.y + 26))
                    context.stroke(thread, with: .color(color.opacity(0.75)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                }
                context.fill(Path(roundedRect: CGRect(x: foot.x - 4.5, y: foot.y - 3, width: 9, height: 25), cornerRadius: 4.5), with: .color(color))

                for (index, place) in DhikrBeads.places(beads.count, in: size).enumerated() {
                    let radius = DhikrBeads.radius(beads[index].count, most: most)
                    let circle = CGRect(x: place.x - radius, y: place.y - radius, width: radius * 2, height: radius * 2)
                    if beads[index].count == 0 {
                        context.fill(Path(ellipseIn: circle), with: .color(Color(.systemGray3)))
                    } else {
                        context.fill(Path(ellipseIn: circle), with: .color(color))
                        // The light on a polished bead.
                        context.fill(Path(ellipseIn: circle), with: .radialGradient(
                            Gradient(colors: [.white.opacity(0.65), .white.opacity(0)]),
                            center: CGPoint(x: place.x - radius * 0.35, y: place.y - radius * 0.4), startRadius: 0, endRadius: radius * 0.95))
                        context.stroke(Path(ellipseIn: circle.insetBy(dx: 0.4, dy: 0.4)), with: .color(.black.opacity(0.18)), lineWidth: 0.8)
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}
#endif
