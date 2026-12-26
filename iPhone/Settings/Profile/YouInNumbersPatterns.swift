#if os(iOS)
import SwiftUI

// More pictures for Your Stats (Abu, 2026-12-15: "more more"), the ones that look for a pattern: the
// Islamic year as a ring of rays, the days against the sky they were spent under, the goes between tabs as
// a ring of ribbons, hours and minutes as ridges, each month of a prayer as a moon, the place in the mushaf
// day by day, two spans side by side, and what has been reached as stops on a road.
//
// Drawn as those in YouInNumbersPictures.swift are: ink once, and `ScrubPicture` over it for the finger.

// MARK: - The Islamic year

/// The twelve Islamic months round a ring, a ray for each day, as long as what was done on it. 1 Muharram
/// is at the top; the days of this year still to come show last year's.
struct HijriRing: View {
    struct Day: Equatable {
        let key: String
        /// 1 to 12, and the day of the month.
        let month: Int
        let number: Int
        let amount: Int
    }

    let days: [Day]
    /// The twelve names.
    let months: [String]
    let color: Color
    let text: (Int) -> String
    let today: String
    let open: (String) -> Void

    private static func frame(_ size: CGSize) -> (center: CGPoint, radius: CGFloat, inner: CGFloat) {
        let radius = max(min(size.width / 2 - 52, size.height / 2 - 8), 60)
        return (CGPoint(x: size.width / 2, y: size.height / 2), radius, radius * 0.52)
    }

    private func degrees(_ index: Int) -> Double { (Double(index) + 0.5) * 360 / Double(max(days.count, 1)) }

    var body: some View {
        let ramadan = days.indices.filter { days[$0].month == 9 }
        ScrubPicture(
            ink: { size in RingInk(days: days, ramadan: ramadan.first.flatMap { first in ramadan.last.map { first...$0 } }, color: color, size: size).equatable() },
            find: { point, size -> Int? in
                let (center, _, inner) = Self.frame(size)
                guard !days.isEmpty, hypot(point.x - center.x, point.y - center.y) > inner * 0.4 else { return nil }
                return min(Int(YouRound.angle(of: point, from: center) / 360 * Double(days.count)), days.count - 1)
            },
            mark: { spot, size in
                let (center, radius, inner) = Self.frame(size)
                if let middle = ramadan.first.map({ $0 + ramadan.count / 2 }) {
                    let at = YouRound.point(center, radius + 5, degrees(middle))
                    let onTheLeft = at.x < center.x
                    Text(months[8])
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(width: 56, alignment: onTheLeft ? .trailing : .leading)
                        .position(x: at.x + (onTheLeft ? -28 : 28), y: at.y)
                        .allowsHitTesting(false)
                }
                if let now = days.firstIndex(where: { $0.key == today }) {
                    Circle()
                        .fill(Color.primary)
                        .frame(width: 5, height: 5)
                        .position(YouRound.point(center, radius + 5, degrees(now)))
                        .allowsHitTesting(false)
                }
                if let spot, days.indices.contains(spot) {
                    Path { path in
                        path.move(to: YouRound.point(center, inner, degrees(spot)))
                        path.addLine(to: YouRound.point(center, radius, degrees(spot)))
                    }
                    .stroke(Color.primary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .allowsHitTesting(false)
                }
                readout(spot)
                    .frame(width: inner * 1.36)
                    .position(center)
                    .allowsHitTesting(false)
            },
            tap: { spot in open(days[spot].key) }
        )
        .aspectRatio(1.3, contentMode: .fit)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(months.indices.map { index in
            "\(months[index]): \(text(days.filter { $0.month == index + 1 }.reduce(0) { $0 + $1.amount }))"
        }.joined(separator: ", "))
    }

    @ViewBuilder
    private func readout(_ spot: Int?) -> some View {
        VStack(spacing: 1) {
            if let spot, days.indices.contains(spot) {
                let day = days[spot]
                Text("\(day.number.formatted()) \(months[day.month - 1])")
                    .font(.system(size: 12, weight: .semibold))
                Text(text(day.amount))
                    .font(.system(size: 16, weight: .bold))
                Text(ActivityLog.date(fromKey: day.key).map(YouText.day) ?? "")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            } else {
                let sums = months.indices.map { index in days.filter { $0.month == index + 1 }.reduce(0) { $0 + $1.amount } }
                if let best = sums.indices.max(by: { sums[$0] < sums[$1] }), sums[best] > 0 {
                    Text("Most in")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text(months[best])
                        .font(.system(size: 14, weight: .bold))
                    Text(text(sums[best]))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.center)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private struct RingInk: View, Equatable {
        let days: [Day]
        let ramadan: ClosedRange<Int>?
        let color: Color
        let size: CGSize

        var body: some View {
            Canvas { context, _ in
                guard !days.isEmpty else { return }
                let (center, radius, inner) = HijriRing.frame(size)
                let turn = 360 / Double(days.count)
                let most = CGFloat(max(days.map(\.amount).max() ?? 1, 1))
                if let ramadan {
                    context.fill(YouRound.slice(center, inner: inner, outer: radius, from: Double(ramadan.lowerBound) * turn, to: Double(ramadan.upperBound + 1) * turn),
                                 with: .color(UsageArea.adhan.color.opacity(0.2)))
                }
                for share in [0.5, 1.0] {
                    let reach = inner + (radius - inner) * share
                    context.stroke(Path(ellipseIn: CGRect(x: center.x - reach, y: center.y - reach, width: reach * 2, height: reach * 2)),
                                   with: .color(.primary.opacity(0.09)), lineWidth: 0.5)
                }
                // The months: a tick where each begins, its number between two ticks.
                var start = 0
                for month in 1...12 {
                    let count = days[start...].prefix { $0.month == month }.count
                    var tick = Path()
                    tick.move(to: YouRound.point(center, inner - 8, Double(start) * turn))
                    tick.addLine(to: YouRound.point(center, inner, Double(start) * turn))
                    context.stroke(tick, with: .color(.primary.opacity(0.3)), lineWidth: 1)
                    context.inkLabel(month.formatted().localizedDigits, at: YouRound.point(center, inner - 9, (Double(start) + Double(count) / 2) * turn),
                                     anchor: .center, size: 9, weight: month == 9 ? .bold : .regular, color: month == 9 ? .primary : .secondary)
                    start += count
                    guard start < days.count else { break }
                }
                var quiet = Path(), rays = Path()
                for (index, day) in days.enumerated() {
                    let degrees = (Double(index) + 0.5) * turn
                    let foot = YouRound.point(center, inner + 3, degrees)
                    if day.amount == 0 {
                        quiet.addEllipse(in: CGRect(x: foot.x - 0.6, y: foot.y - 0.6, width: 1.2, height: 1.2))
                    } else {
                        rays.move(to: foot)
                        rays.addLine(to: YouRound.point(center, inner + 5 + (radius - inner - 6) * CGFloat(day.amount) / most, degrees))
                    }
                }
                context.fill(quiet, with: .color(.primary.opacity(0.3)))
                context.stroke(rays, with: .radialGradient(Gradient(colors: [color.opacity(0.55), color]), center: center, startRadius: inner, endRadius: radius * 0.92),
                               style: StrokeStyle(lineWidth: max(2 * .pi * inner / CGFloat(days.count) * 0.72, 1), lineCap: .round))
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - The days against the sky

/// A column for each day from midnight down to midnight, the sky behind it dark before Fajr and after Isha,
/// and each hour the app was open in lit in the colour of the tab most of it went to.
struct SkyDays: View {
    struct Day: Equatable {
        let key: String
        /// Seconds by hour, and the tab most of each went to.
        let hours: [Int]
        let tabs: [Int]
        /// Fajr, sunrise, Maghrib and Isha, in hours since midnight; empty without a location.
        let sky: [Double]
    }

    let days: [Day]
    let parts: [YouPart]
    let open: (String) -> Void

    struct Spot: Hashable { let day: Int, hour: Int }

    private static let gutter: CGFloat = 38
    private static let foot: CGFloat = 16
    private static let height: CGFloat = 264

    private static func plot(_ size: CGSize) -> CGRect {
        CGRect(x: AppLanguage.isRightToLeft ? 0 : gutter, y: 0, width: max(size.width - gutter, 1), height: max(size.height - foot, 1))
    }

    private static func cell(_ day: Int, _ hour: Int, of count: Int, in plot: CGRect) -> CGRect {
        let step = plot.width / CGFloat(max(count, 1)), tall = plot.height / 24
        let along = CGFloat(AppLanguage.isRightToLeft ? count - 1 - day : day)
        return CGRect(x: plot.minX + along * step, y: plot.minY + CGFloat(hour) * tall, width: step, height: tall)
    }

    var body: some View {
        ScrubPicture(
            ink: { size in SkyInk(days: days, parts: parts, size: size).equatable() },
            find: { point, size -> Spot? in
                let plot = Self.plot(size)
                guard !days.isEmpty else { return nil }
                let along = min(max(Int((point.x - plot.minX) / (plot.width / CGFloat(days.count))), 0), days.count - 1)
                return Spot(day: AppLanguage.isRightToLeft ? days.count - 1 - along : along,
                            hour: min(max(Int((point.y - plot.minY) / (plot.height / 24)), 0), 23))
            },
            mark: { spot, size in
                if let spot {
                    let cell = Self.cell(spot.day, spot.hour, of: days.count, in: Self.plot(size))
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: 1.5)
                        .frame(width: max(cell.width, 8) + 2, height: cell.height + 2)
                        .position(x: cell.midX, y: cell.midY)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let cell = Self.cell(spot.day, spot.hour, of: days.count, in: Self.plot(size))
                return CGPoint(x: cell.midX, y: cell.minY - 2)
            },
            callout: { spot in
                let day = days[spot.day], seconds = day.hours[spot.hour]
                return DataCallout("\(ActivityLog.date(fromKey: day.key).map(YouText.day) ?? ""), \(YouText.hour(spot.hour))",
                                   value: YouText.time(seconds), color: seconds > 0 ? parts[day.tabs[spot.hour]].color : nil)
            },
            tap: { spot in open(days[spot.day].key) }
        )
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(days.filter { $0.hours.contains { $0 > 0 } }.map {
            "\(ActivityLog.date(fromKey: $0.key).map(YouText.day) ?? ""): \(YouText.time($0.hours.reduce(0, +)))"
        }.joined(separator: ", "))
    }

    private struct SkyInk: View, Equatable {
        let days: [Day]
        let parts: [YouPart]
        let size: CGSize
        @Environment(\.colorScheme) private var scheme

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.days == rhs.days && lhs.parts == rhs.parts && lhs.size == rhs.size }

        var body: some View {
            let dark = scheme == .dark
            Canvas { context, _ in
                let plot = SkyDays.plot(size)
                let rightToLeft = AppLanguage.isRightToLeft
                let night = Color(red: 0.16, green: 0.18, blue: 0.42), dusk = Color(red: 0.93, green: 0.55, blue: 0.36), noon = Color(red: 0.36, green: 0.66, blue: 0.95)
                var clipped = context
                clipped.clip(to: Path(roundedRect: plot, cornerRadius: 8))
                // Each day's strip ends on a whole pixel, where the next begins: the sky has no seams.
                let scale = max(context.environment.displayScale, 1)
                for (index, day) in days.enumerated() {
                    let column = SkyDays.cell(index, 0, of: days.count, in: plot)
                    let from = (column.minX * scale).rounded() / scale, to = (column.maxX * scale).rounded() / scale
                    let strip = CGRect(x: from, y: plot.minY, width: to - from, height: plot.height)
                    if day.sky.count == 4 {
                        let stops: [Gradient.Stop] = [
                            .init(color: night.opacity(dark ? 0.75 : 0.34), location: 0),
                            .init(color: night.opacity(dark ? 0.7 : 0.3), location: max(day.sky[0] - 0.4, 0) / 24),
                            .init(color: dusk.opacity(dark ? 0.38 : 0.3), location: day.sky[1] / 24),
                            .init(color: noon.opacity(dark ? 0.24 : 0.2), location: min(day.sky[1] + 1.6, 24) / 24),
                            .init(color: noon.opacity(dark ? 0.24 : 0.2), location: max(day.sky[2] - 1.6, 0) / 24),
                            .init(color: dusk.opacity(dark ? 0.38 : 0.3), location: day.sky[2] / 24),
                            .init(color: night.opacity(dark ? 0.7 : 0.3), location: min(day.sky[3] + 0.2, 24) / 24),
                            .init(color: night.opacity(dark ? 0.75 : 0.34), location: 1),
                        ]
                        clipped.fill(Path(strip), with: .linearGradient(Gradient(stops: stops), startPoint: CGPoint(x: 0, y: plot.minY), endPoint: CGPoint(x: 0, y: plot.maxY)))
                    } else {
                        clipped.fill(Path(strip), with: .color(.primary.opacity(0.06)))
                    }
                }
                let most = Double(max(days.flatMap(\.hours).max() ?? 1, 1))
                for (index, day) in days.enumerated() {
                    for hour in 0..<24 where day.hours[hour] > 0 {
                        let cell = SkyDays.cell(index, hour, of: days.count, in: plot)
                        let inset = min(cell.width * 0.1, 2)
                        let shape = Path(roundedRect: cell.insetBy(dx: inset, dy: 0.75), cornerRadius: min(cell.width / 3, 3))
                        // The sky is taken out from under it first, so a tab's colour is the same at noon and at night.
                        context.fill(shape, with: .color(Color(.secondarySystemGroupedBackground)))
                        context.fill(shape, with: .color(parts[day.tabs[hour]].color.opacity(0.45 + 0.55 * (Double(day.hours[hour]) / most).squareRoot())))
                    }
                }
                for hour in stride(from: 0, through: 18, by: 6) {
                    let y = plot.minY + plot.height * CGFloat(hour) / 24
                    if hour > 0 {
                        var line = Path()
                        line.move(to: CGPoint(x: plot.minX, y: y))
                        line.addLine(to: CGPoint(x: plot.maxX, y: y))
                        context.stroke(line, with: .color(.primary.opacity(0.16)), lineWidth: 0.5)
                    }
                    context.inkLabel(YouText.clock(hour), at: CGPoint(x: rightToLeft ? plot.maxX + 5 : plot.minX - 5, y: hour == 0 ? y + 6 : y),
                                     anchor: rightToLeft ? .leading : .trailing, size: 9)
                }
                // A date each week back from today.
                for back in stride(from: 0, to: days.count, by: days.count <= 8 ? 1 : days.count <= 31 ? 7 : 14) {
                    let index = days.count - 1 - back
                    guard let date = ActivityLog.date(fromKey: days[index].key) else { continue }
                    let name = context.resolve(Text((days.count <= 8 ? date.formatted(.dateTime.weekday(.abbreviated)) : date.formatted(.dateTime.day().month(.abbreviated))).localizedDigits)
                        .font(.system(size: 9)).monospacedDigit().foregroundColor(.secondary))
                    let half = name.measure(in: CGSize(width: 200, height: 20)).width / 2
                    let middle = SkyDays.cell(index, 0, of: days.count, in: plot).midX
                    context.draw(name, at: CGPoint(x: min(max(middle, plot.minX + half), plot.maxX - half), y: plot.maxY + 10), anchor: .center)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - From tab to tab

/// The tabs round a ring and a ribbon between two for every time one was left for the other, as wide as it
/// was often. A tab under the finger keeps its ribbons and says them.
struct TabRibbons: View {
    /// Goes from a tab (row) to another (column).
    let moves: [[Int]]
    let parts: [YouPart]

    private static let gap = 5.0

    /// The ring, as large as the names beside it leave it.
    private struct Ring: Equatable {
        let center: CGPoint
        let radius: CGFloat
    }

    private static func ring(_ size: CGSize, arcs: [Arc], widths: [CGFloat]) -> Ring {
        var radius = min(size.width / 2 - 40, size.height / 2 - 24)
        for (arc, width) in zip(arcs, widths) where arc.to > arc.from {
            let side = CGFloat(abs(sin(arc.middle * .pi / 180)))
            if side > 0.2 { radius = min(radius, (size.width / 2 - width * (1 + side) / 2) / side - 11) }
        }
        return Ring(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: max(radius, 60))
    }

    private func between(_ one: Int, _ other: Int) -> Int { moves[one][other] + moves[other][one] }

    /// Each tab's arc, and within it the stretch each of its partners' ribbons stands on.
    private struct Arc: Equatable {
        var from = 0.0, to = 0.0
        var ends: [Int: ClosedRange<Double>] = [:]
        var middle: Double { (from + to) / 2 }
    }

    private var arcs: [Arc] {
        let count = parts.count
        let sums = (0..<count).map { one in (0..<count).reduce(0) { $0 + (one == $1 ? 0 : between(one, $1)) } }
        let total = Double(max(sums.reduce(0, +), 1))
        let room = 360 - Self.gap * Double(sums.filter { $0 > 0 }.count)
        // The first tab's arc is centred on the top.
        var at = -Double(sums.first ?? 0) / total * room / 2
        return (0..<count).map { one in
            var arc = Arc(from: at, to: at)
            guard sums[one] > 0 else { return arc }
            // The partner before it on the ring stands at the near end and the one after it at the far end,
            // so neighbours' ribbons do not cross.
            for step in 1..<count {
                let other = (one - step + count) % count
                let width = Double(between(one, other)) / total * room
                if width > 0 { arc.ends[other] = arc.to...(arc.to + width) }
                arc.to += width
            }
            at = arc.to + Self.gap
            return arc
        }
    }

    var body: some View {
        let arcs = arcs
        // A long name ("Einstellungen") is set a step smaller before the ring gives way to it.
        let atTwelve = DataTextWidth.widest(parts.map(\.name), size: 12, weight: .semibold)
        let type: CGFloat = atTwelve > 66 ? 11 : 12
        let widths = parts.map { DataTextWidth.widest([$0.name], size: type, weight: .semibold) }
        ScrubPicture(
            ink: { _ in EmptyView() },
            find: { point, size -> Int? in
                let degrees = YouRound.angle(of: point, from: CGPoint(x: size.width / 2, y: size.height / 2))
                return arcs.indices.filter { arcs[$0].to > arcs[$0].from }.min { Self.away(degrees, arcs[$0]) < Self.away(degrees, arcs[$1]) }
            },
            mark: { spot, size in
                let ring = Self.ring(size, arcs: arcs, widths: widths)
                RibbonsInk(arcs: arcs, parts: parts, lit: spot, ring: ring).equatable()
                ForEach(parts.indices, id: \.self) { index in
                    if arcs[index].to > arcs[index].from {
                        let at = YouRound.point(ring.center, ring.radius + 20, arcs[index].middle)
                        let side = CGFloat(sin(arcs[index].middle * .pi / 180))
                        let half = widths[index] / 2
                        Text(parts[index].name)
                            .font(.system(size: type, weight: .semibold))
                            .foregroundStyle(spot == nil || spot == index ? Color.primary : Color.secondary)
                            .lineLimit(1)
                            .fixedSize()
                            .position(x: min(max(ring.center.x + side * (ring.radius + 10 + half), half), size.width - half), y: at.y)
                            .allowsHitTesting(false)
                    }
                }
            },
            anchor: { spot, size in
                let ring = Self.ring(size, arcs: arcs, widths: widths)
                let at = YouRound.point(ring.center, ring.radius * 0.5, arcs[spot].middle)
                return CGPoint(x: at.x, y: max(at.y, 96))
            },
            callout: { spot in
                let others = parts.indices.filter { $0 != spot && between(spot, $0) > 0 }.sorted { between(spot, $0) > between(spot, $1) }
                return DataCallout(parts[spot].name, lines: others.map {
                    DataCallout.Line(label: parts[$0].name, value: between(spot, $0).formatted(), color: parts[$0].color)
                })
            }
        )
        .aspectRatio(1.28, contentMode: .fit)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(parts.indices.flatMap { one in
            parts.indices.filter { $0 > one && between(one, $0) > 0 }.map { "\(parts[one].name), \(parts[$0].name): \(between(one, $0).formatted())" }
        }.joined(separator: "; "))
    }

    private static func away(_ degrees: Double, _ arc: Arc) -> Double {
        let reach = (arc.to - arc.from) / 2
        let apart = abs((degrees - arc.middle).truncatingRemainder(dividingBy: 360))
        return max(min(apart, 360 - apart) - reach, 0)
    }

    private struct RibbonsInk: View, Equatable {
        let arcs: [Arc]
        let parts: [YouPart]
        let lit: Int?
        let ring: Ring

        var body: some View {
            Canvas { context, _ in
                let center = ring.center, radius = ring.radius
                let edge = radius - 14
                for one in arcs.indices {
                    for (other, from) in arcs[one].ends where other > one {
                        guard let to = arcs[other].ends[one] else { continue }
                        var ribbon = Path()
                        ribbon.addArc(center: center, radius: edge, startAngle: .degrees(from.lowerBound - 90), endAngle: .degrees(from.upperBound - 90), clockwise: false)
                        ribbon.addQuadCurve(to: YouRound.point(center, edge, to.lowerBound), control: center)
                        ribbon.addArc(center: center, radius: edge, startAngle: .degrees(to.lowerBound - 90), endAngle: .degrees(to.upperBound - 90), clockwise: false)
                        ribbon.addQuadCurve(to: YouRound.point(center, edge, from.lowerBound), control: center)
                        let shown = lit == nil || lit == one || lit == other
                        let ends = Gradient(colors: [parts[one].color, parts[other].color])
                        context.fill(ribbon, with: .linearGradient(Gradient(stops: ends.stops.map { .init(color: $0.color.opacity(shown ? (lit == nil ? 0.5 : 0.75) : 0.07), location: $0.location) }),
                                                                   startPoint: YouRound.point(center, edge, (from.lowerBound + from.upperBound) / 2),
                                                                   endPoint: YouRound.point(center, edge, (to.lowerBound + to.upperBound) / 2)))
                    }
                }
                for (index, arc) in arcs.enumerated() where arc.to > arc.from {
                    context.fill(YouRound.slice(center, inner: radius - 11, outer: radius, from: arc.from, to: arc.to),
                                 with: .color(parts[index].color.opacity(lit == nil || lit == index ? 1 : 0.4)))
                }
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Ridges

/// Rows of hills along one scale, each as high as its own busiest place: what is done at which hour, or how
/// long after the adhan a prayer is marked.
struct Ridges: View {
    struct Lane: Equatable {
        let name: String
        let color: Color
        let values: [Int]
        /// A figure at the end of the row: its usual place, its total.
        let note: String
    }

    let lanes: [Lane]
    /// Where the scale is named: a place from 0 to 1 and what it says.
    let marks: [(at: Double, text: String)]
    /// Faint upright lines: today's prayers.
    var guides: [Double] = []
    /// The last place joins the first (the hours of a day).
    var wraps = false
    let callout: (_ lane: Int, _ place: Int) -> DataCallout

    struct Spot: Hashable { let lane: Int, place: Int }

    private static let row: CGFloat = 46
    private static let rise: CGFloat = 20
    private static let foot: CGFloat = 18
    private static let tail: CGFloat = 40

    /// The names' column: as wide as the longest word in them needs, so none is broken in two.
    private static func gutter(_ lanes: [Lane]) -> CGFloat {
        let words = lanes.flatMap { $0.name.split(separator: " ").map(String.init) }
        return min(max(DataTextWidth.widest(words, size: 11, weight: .semibold) + 10, 76), 108)
    }

    private static func plot(_ size: CGSize, gutter: CGFloat) -> CGRect {
        CGRect(x: AppLanguage.isRightToLeft ? tail : gutter, y: rise, width: max(size.width - gutter - tail, 1), height: max(size.height - foot - rise, 1))
    }

    private static func x(_ at: Double, in plot: CGRect) -> CGFloat {
        plot.minX + plot.width * CGFloat(AppLanguage.isRightToLeft ? 1 - at : at)
    }

    /// Each value eased into its neighbours, twice: a hill rather than a fence.
    static func eased(_ values: [Int], wraps: Bool) -> [Double] {
        var out = values.map(Double.init)
        for _ in 0..<2 {
            let now = out
            out = now.indices.map { index in
                let before = index > 0 ? now[index - 1] : wraps ? now[now.count - 1] : now[0]
                let after = index < now.count - 1 ? now[index + 1] : wraps ? now[0] : now[now.count - 1]
                return (before + now[index] * 2 + after) / 4
            }
        }
        return out
    }

    var body: some View {
        let gutter = Self.gutter(lanes)
        ScrubPicture(
            ink: { size in RidgesInk(lanes: lanes, marks: marks.map(\.at), words: marks.map(\.text), guides: guides, wraps: wraps, gutter: gutter, size: size).equatable() },
            find: { point, size -> Spot? in
                let plot = Self.plot(size, gutter: gutter)
                guard let count = lanes.first?.values.count, count > 0 else { return nil }
                let along = Double((point.x - plot.minX) / plot.width)
                let at = min(max(AppLanguage.isRightToLeft ? 1 - along : along, 0), 0.9999)
                return Spot(lane: min(max(Int((point.y - plot.minY) / Self.row), 0), lanes.count - 1), place: Int(at * Double(count)))
            },
            mark: { spot, size in
                if let spot, let count = lanes.first?.values.count {
                    let plot = Self.plot(size, gutter: gutter)
                    let base = plot.minY + CGFloat(spot.lane + 1) * Self.row
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: 2, height: Self.row)
                        .position(x: Self.x((Double(spot.place) + 0.5) / Double(count), in: plot), y: base - Self.row / 2)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let plot = Self.plot(size, gutter: gutter)
                let count = Double(max(lanes.first?.values.count ?? 1, 1))
                return CGPoint(x: Self.x((Double(spot.place) + 0.5) / count, in: plot), y: plot.minY + CGFloat(spot.lane) * Self.row)
            },
            callout: { spot in callout(spot.lane, spot.place) }
        )
        .frame(height: CGFloat(lanes.count) * Self.row + Self.rise + Self.foot)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(lanes.map { "\($0.name): \($0.note)" }.joined(separator: ", "))
    }

    private struct RidgesInk: View, Equatable {
        let lanes: [Lane]
        let marks: [Double]
        let words: [String]
        let guides: [Double]
        let wraps: Bool
        let gutter: CGFloat
        let size: CGSize

        var body: some View {
            Canvas { context, _ in
                let plot = Ridges.plot(size, gutter: gutter)
                let rightToLeft = AppLanguage.isRightToLeft
                for (index, at) in marks.enumerated() {
                    let x = Ridges.x(at, in: plot)
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: plot.minY))
                    line.addLine(to: CGPoint(x: x, y: plot.maxY))
                    context.stroke(line, with: .color(.primary.opacity(0.08)), lineWidth: 0.5)
                    let name = context.resolve(Text(words[index]).font(.system(size: 9)).monospacedDigit().foregroundColor(.secondary))
                    context.draw(name, at: CGPoint(x: x, y: plot.maxY + 10), anchor: .center)
                }
                for at in guides {
                    let x = Ridges.x(at, in: plot)
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: plot.minY - 8))
                    line.addLine(to: CGPoint(x: x, y: plot.maxY))
                    context.stroke(line, with: .color(UsageArea.adhan.color.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    context.fill(Path(ellipseIn: CGRect(x: x - 2.5, y: plot.minY - 13, width: 5, height: 5)), with: .color(UsageArea.adhan.color))
                }
                for (index, lane) in lanes.enumerated() {
                    let base = plot.minY + CGFloat(index + 1) * Ridges.row
                    let hills = Ridges.eased(lane.values, wraps: wraps)
                    let most = max(hills.max() ?? 0, 0.0001)
                    // A hill may climb a little way into the row above it.
                    let tall = Ridges.row + Ridges.rise - 12
                    var points = hills.indices.map { place in
                        CGPoint(x: Ridges.x((Double(place) + 0.5) / Double(hills.count), in: plot), y: base - CGFloat(hills[place] / most) * tall)
                    }
                    points.insert(CGPoint(x: Ridges.x(0, in: plot), y: points.first?.y ?? base), at: 0)
                    points.append(CGPoint(x: Ridges.x(1, in: plot), y: points.last?.y ?? base))
                    var ridge = Path()
                    ridge.move(to: points[0])
                    YouCurve.add(points, to: &ridge)
                    if lane.values.contains(where: { $0 > 0 }) {
                        var body = ridge
                        body.addLine(to: CGPoint(x: points[points.count - 1].x, y: base))
                        body.addLine(to: CGPoint(x: points[0].x, y: base))
                        body.closeSubpath()
                        context.fill(body, with: .linearGradient(Gradient(colors: [lane.color.opacity(0.8), lane.color.opacity(0.16)]),
                                                                 startPoint: CGPoint(x: 0, y: base - tall), endPoint: CGPoint(x: 0, y: base)))
                        // Only where there is a hill: an empty stretch is the thin line of the ground.
                        var above = context
                        above.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: max(base - 0.75, 0))))
                        above.stroke(ridge, with: .color(lane.color), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                    }
                    var ground = Path()
                    ground.move(to: CGPoint(x: plot.minX, y: base))
                    ground.addLine(to: CGPoint(x: plot.maxX, y: base))
                    context.stroke(ground, with: .color(.primary.opacity(0.22)), lineWidth: 0.5)

                    let name = context.resolve(Text(lane.name).font(.system(size: 11, weight: .semibold)).foregroundColor(.primary))
                    let room = CGSize(width: gutter - 8, height: 28)
                    let fits = name.measure(in: room)
                    context.draw(name, in: CGRect(x: rightToLeft ? size.width - fits.width : 0, y: base - fits.height - 2, width: fits.width, height: fits.height))
                    context.inkLabel(lane.note, at: CGPoint(x: rightToLeft ? 0 : size.width, y: base - 8), anchor: rightToLeft ? .leading : .trailing, size: 10, weight: .semibold)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

// MARK: - A prayer's months as moons

#if HAS_ADHAN
/// A row for each prayer and a moon for each month, lit as far as the prayer was prayed on time in it: full
/// when every one was.
struct PrayerMoons: View {
    struct Moon: Equatable {
        var onTime = 0, prayed = 0, due = 0
        var share: Double { due > 0 ? Double(onTime) / Double(due) : 0 }
    }

    let names: [String]
    /// Each month's first day, oldest first.
    let months: [Date]
    /// By prayer, then by month.
    let moons: [[Moon]]

    struct Spot: Hashable { let prayer: Int, month: Int }

    private static let gutter: CGFloat = 62
    private static let head: CGFloat = 18

    private func cell(_ prayer: Int, _ month: Int, _ size: CGSize) -> CGRect {
        let step = min((size.width - Self.gutter) / CGFloat(max(months.count, 1)), 46)
        let tall = (size.height - Self.head) / CGFloat(max(names.count, 1))
        // The latest month at the far edge, however few there are.
        let along = size.width - CGFloat(months.count - month) * step
        return CGRect(x: AppLanguage.isRightToLeft ? size.width - along - step : along, y: Self.head + CGFloat(prayer) * tall, width: step, height: tall)
    }

    var body: some View {
        ScrubPicture(
            ink: { size in
                MoonsInk(names: names, heads: months.map { $0.formatted(.civilMonths.month(months.count > 7 ? .narrow : .abbreviated)) }, moons: moons,
                         cells: names.indices.map { prayer in months.indices.map { cell(prayer, $0, size) } }, size: size).equatable()
            },
            find: { point, size -> Spot? in
                guard !months.isEmpty else { return nil }
                let month = months.indices.min { abs(cell(0, $0, size).midX - point.x) < abs(cell(0, $1, size).midX - point.x) } ?? 0
                let prayer = names.indices.min { abs(cell($0, 0, size).midY - point.y) < abs(cell($1, 0, size).midY - point.y) } ?? 0
                return Spot(prayer: prayer, month: month)
            },
            mark: { spot, size in
                if let spot {
                    let cell = cell(spot.prayer, spot.month, size)
                    let side = min(cell.width, cell.height)
                    Circle()
                        .strokeBorder(Color.primary, lineWidth: 1.5)
                        .frame(width: side, height: side)
                        .position(x: cell.midX, y: cell.midY)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let cell = cell(spot.prayer, spot.month, size)
                return CGPoint(x: cell.midX, y: cell.minY)
            },
            callout: { spot in
                let moon = moons[spot.prayer][spot.month]
                return DataCallout("\(names[spot.prayer]), \(months[spot.month].formatted(.civilMonths.month(.wide).year()).localizedDigits)", lines: [
                    DataCallout.Line(label: PrayerMark.onTime.shortTitle, value: "\(moon.onTime.formatted()) / \(moon.due.formatted())", color: PrayerMark.onTime.tint),
                    DataCallout.Line(label: PrayerMark.late.shortTitle, value: (moon.prayed - moon.onTime).formatted(), color: PrayerMark.late.tint),
                ])
            }
        )
        .frame(height: 5 * 34 + Self.head)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(names.indices.map { prayer in
            "\(names[prayer]): " + months.indices.map { month in
                "\(months[month].formatted(.civilMonths.month(.wide))) \(moons[prayer][month].share.formatted(.percent.precision(.fractionLength(0))))"
            }.joined(separator: ", ")
        }.joined(separator: "; "))
    }

    private struct MoonsInk: View, Equatable {
        let names: [String]
        let heads: [String]
        let moons: [[Moon]]
        let cells: [[CGRect]]
        let size: CGSize

        /// The lit part of a moon: its edge, and the line between light and dark bent as far as the share asks.
        static func lit(_ center: CGPoint, _ radius: CGFloat, share: Double) -> Path {
            let bend = radius * CGFloat(1 - 2 * share)
            var path = Path()
            let steps = 24
            for step in 0...steps {
                let turn = Double(step) / Double(steps) * .pi - .pi / 2
                let at = CGPoint(x: center.x + radius * CGFloat(cos(turn)), y: center.y + radius * CGFloat(sin(turn)))
                if step == 0 { path.move(to: at) } else { path.addLine(to: at) }
            }
            for step in (0...steps).reversed() {
                let turn = Double(step) / Double(steps) * .pi - .pi / 2
                path.addLine(to: CGPoint(x: center.x + bend * CGFloat(cos(turn)), y: center.y + radius * CGFloat(sin(turn))))
            }
            path.closeSubpath()
            return path
        }

        var body: some View {
            Canvas { context, _ in
                let rightToLeft = AppLanguage.isRightToLeft
                let moonlight = UsageArea.adhan.color
                for (prayer, row) in cells.enumerated() {
                    guard let first = row.first else { continue }
                    let name = context.resolve(Text(names[prayer]).font(.system(size: 11, weight: .semibold)).foregroundColor(.primary))
                    context.draw(name, at: CGPoint(x: rightToLeft ? size.width : 0, y: first.midY), anchor: rightToLeft ? .trailing : .leading)
                    for (month, cell) in row.enumerated() {
                        if prayer == 0 { context.inkLabel(heads[month], at: CGPoint(x: cell.midX, y: 7), anchor: .center, size: 9) }
                        let moon = moons[prayer][month]
                        let center = CGPoint(x: cell.midX, y: cell.midY)
                        let radius = min(cell.width, cell.height) / 2 - 2.5
                        guard moon.due > 0 else {
                            context.fill(Path(ellipseIn: CGRect(x: center.x - 1.5, y: center.y - 1.5, width: 3, height: 3)), with: .color(.primary.opacity(0.2)))
                            continue
                        }
                        let disc = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                        if moon.share >= 0.995 {
                            let glow = radius + 2.5
                            context.fill(Path(ellipseIn: CGRect(x: center.x - glow, y: center.y - glow, width: glow * 2, height: glow * 2)), with: .color(moonlight.opacity(0.3)))
                        }
                        context.fill(disc, with: .color(.primary.opacity(0.13)))
                        if moon.share > 0 { context.fill(Self.lit(center, radius, share: min(moon.share, 1)), with: .color(moonlight)) }
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}
#endif

// MARK: - Through the mushaf

#if HAS_QURAN
/// Day by day along the page, and the mushaf down it: each surah read that day, where it stands and as tall
/// as it is long, with a thread through the one read longest.
struct MushafJourney: View {
    struct Stop: Equatable {
        let surah: Int
        let name: String
        /// Where it begins and ends in the mushaf, 0 to 1.
        let from: Double
        let to: Double
        let seconds: Int
    }

    struct Day: Equatable {
        let key: String
        /// Longest first.
        let stops: [Stop]
    }

    let days: [Day]
    /// The juz named down the side, and where each begins.
    let juz: [(name: String, at: Double)]
    let color: Color
    let open: (String) -> Void

    private static let gutter: CGFloat = 46
    private static let foot: CGFloat = 16

    private static func plot(_ size: CGSize) -> CGRect {
        CGRect(x: AppLanguage.isRightToLeft ? 0 : gutter, y: 4, width: max(size.width - gutter, 1), height: max(size.height - foot - 4, 1))
    }

    private static func x(_ day: Int, of count: Int, in plot: CGRect) -> CGFloat {
        let along = (CGFloat(day) + 0.5) / CGFloat(max(count, 1))
        return plot.minX + plot.width * (AppLanguage.isRightToLeft ? 1 - along : along)
    }

    var body: some View {
        ScrubPicture(
            ink: { size in JourneyInk(days: days, names: juz.map(\.name), places: juz.map(\.at), color: color, size: size).equatable() },
            find: { point, size -> Int? in
                let plot = Self.plot(size)
                return days.indices.min { abs(Self.x($0, of: days.count, in: plot) - point.x) < abs(Self.x($1, of: days.count, in: plot) - point.x) }
            },
            mark: { spot, size in
                if let spot {
                    let plot = Self.plot(size)
                    Capsule()
                        .fill(Color.primary.opacity(0.14))
                        .frame(width: max(plot.width / CGFloat(max(days.count, 1)), 6), height: plot.height)
                        .position(x: Self.x(spot, of: days.count, in: plot), y: plot.midY)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in CGPoint(x: Self.x(spot, of: days.count, in: Self.plot(size)), y: 0) },
            callout: { spot in
                let day = days[spot], title = ActivityLog.date(fromKey: day.key).map(YouText.day)
                return day.stops.isEmpty ? DataCallout(title, value: YouText.time(0))
                    : DataCallout(title, lines: day.stops.prefix(4).map { DataCallout.Line(label: $0.name, value: YouText.time($0.seconds)) })
            },
            tap: { spot in open(days[spot].key) }
        )
        .frame(height: 230)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(days.filter { !$0.stops.isEmpty }.map {
            "\(ActivityLog.date(fromKey: $0.key).map(YouText.day) ?? ""): \($0.stops.prefix(3).map(\.name).joined(separator: ", "))"
        }.joined(separator: "; "))
    }

    private struct JourneyInk: View, Equatable {
        let days: [Day]
        let names: [String]
        let places: [Double]
        let color: Color
        let size: CGSize

        var body: some View {
            Canvas { context, _ in
                let plot = MushafJourney.plot(size)
                let rightToLeft = AppLanguage.isRightToLeft
                for (index, at) in places.enumerated() {
                    let y = plot.minY + plot.height * CGFloat(at)
                    var line = Path()
                    line.move(to: CGPoint(x: plot.minX, y: y))
                    line.addLine(to: CGPoint(x: plot.maxX, y: y))
                    context.stroke(line, with: .color(.primary.opacity(0.14)), lineWidth: 0.5)
                    context.inkLabel(names[index], at: CGPoint(x: rightToLeft ? plot.maxX + 5 : plot.minX - 5, y: max(y, 6)), anchor: rightToLeft ? .leading : .trailing, size: 9)
                }
                let most = Double(max(days.flatMap { $0.stops.map(\.seconds) }.max() ?? 1, 1))
                let step = plot.width / CGFloat(max(days.count, 1))
                let width = min(max(step * 0.62, 2), 12)
                // The thread first, under the surahs it joins.
                var thread = Path()
                var last: CGPoint?
                for (index, day) in days.enumerated() {
                    guard let stop = day.stops.first else { continue }
                    let at = CGPoint(x: MushafJourney.x(index, of: days.count, in: plot), y: plot.minY + plot.height * CGFloat((stop.from + stop.to) / 2))
                    if let last {
                        let middle = (last.x + at.x) / 2
                        thread.addCurve(to: at, control1: CGPoint(x: middle, y: last.y), control2: CGPoint(x: middle, y: at.y))
                    } else {
                        thread.move(to: at)
                    }
                    last = at
                }
                context.stroke(thread, with: .color(color.opacity(0.4)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                for (index, day) in days.enumerated() {
                    for stop in day.stops {
                        let tall = max(plot.height * CGFloat(stop.to - stop.from), width)
                        let middle = plot.minY + plot.height * CGFloat((stop.from + stop.to) / 2)
                        let top = min(max(middle - tall / 2, plot.minY), plot.maxY - tall)
                        let shape = Path(roundedRect: CGRect(x: MushafJourney.x(index, of: days.count, in: plot) - width / 2, y: top, width: width, height: tall), cornerRadius: width / 2)
                        context.fill(shape, with: .color(Color(.secondarySystemGroupedBackground)))
                        context.fill(shape, with: .color(color.opacity(0.35 + 0.65 * (Double(stop.seconds) / most).squareRoot())))
                    }
                }
                for back in stride(from: 0, to: days.count, by: days.count <= 8 ? 1 : days.count <= 31 ? 7 : days.count <= 62 ? 14 : 21) {
                    let index = days.count - 1 - back
                    guard let date = ActivityLog.date(fromKey: days[index].key) else { continue }
                    let name = context.resolve(Text((days.count <= 8 ? date.formatted(.dateTime.weekday(.abbreviated)) : date.formatted(.dateTime.day().month(.abbreviated))).localizedDigits)
                        .font(.system(size: 9)).monospacedDigit().foregroundColor(.secondary))
                    let half = name.measure(in: CGSize(width: 200, height: 20)).width / 2
                    context.draw(name, at: CGPoint(x: min(max(MushafJourney.x(index, of: days.count, in: plot), plot.minX + half), plot.maxX - half), y: plot.maxY + 10), anchor: .center)
                }
            }
            .accessibilityHidden(true)
        }
    }
}
#endif

// MARK: - Two spans side by side

/// Pairs of bars, one pair a row: this week and the one before, the days one thing happened and the rest.
/// Each pair has its own scale, as each is its own kind of number, and both say their figure.
struct TwinBars: View {
    struct Row: Identifiable, Equatable {
        let id: String
        let title: String
        let systemImage: String
        let now: Double
        let before: Double
        let nowText: String
        let beforeText: String

        /// How far the first is from the second, as a share of the second.
        var change: Double? { before > 0 ? now / before - 1 : nil }
    }

    let rows: [Row]
    let nowName: String
    let beforeName: String
    let color: Color

    /// The text's own sizes: a bar's line, the room kept for its value, and the symbol's column.
    @ScaledMetric(relativeTo: .caption2) private var line: CGFloat = 13
    @ScaledMetric(relativeTo: .caption2) private var grown: CGFloat = 1
    @ScaledMetric(relativeTo: .caption) private var symbolRoom: CGFloat = 18

    /// Room past the longest bar for the widest value, the same in every row.
    private var valueRoom: CGFloat {
        (DataTextWidth.widest(rows.flatMap { [$0.nowText, $0.beforeText] }, size: 11, weight: .semibold) + 8) * grown
    }

    var body: some View {
        let valueRoom = valueRoom
        VStack(alignment: .leading, spacing: 0) {
            PartsLegend(parts: [YouPart(name: nowName, color: color), YouPart(name: beforeName, color: Color.primary.opacity(0.3))])
                .padding(.bottom, 6)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Image(systemName: row.systemImage)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(color)
                                .frame(width: symbolRoom)
                            Text(row.title)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Spacer(minLength: 8)
                            change(row)
                        }
                        bar(row.now, row, row.nowText, color, room: valueRoom, strong: true)
                        bar(row.before, row, row.beforeText, Color.primary.opacity(0.3), room: valueRoom, strong: false)
                    }
                    .padding(.vertical, 6)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row.title)
                    .accessibilityValue("\(nowName): \(row.nowText), \(beforeName): \(row.beforeText)")
                }
            }
            .dataSlotScrub(.vertical, count: rows.count) { index in
                DataCallout(rows[index].title, lines: [
                    DataCallout.Line(label: nowName, value: rows[index].nowText, color: color),
                    DataCallout.Line(label: beforeName, value: rows[index].beforeText, color: Color(.systemGray2)),
                ])
            }
        }
    }

    @ViewBuilder
    private func change(_ row: Row) -> some View {
        if let change = row.change, abs(change) >= 0.005 {
            HStack(spacing: 3) {
                Image(systemName: change > 0 ? "arrow.up" : "arrow.down").font(.system(size: 9, weight: .bold))
                // Past ten times as much a share says nothing more.
                Text(min(abs(change), 9.99).formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(.secondary)
        }
    }

    private func bar(_ value: Double, _ row: Row, _ text: String, _ ink: Color, room valueRoom: CGFloat, strong: Bool) -> some View {
        GeometryReader { geometry in
            let most = max(row.now, row.before, 0.0001)
            let room = max(geometry.size.width - min(max(valueRoom, 60), geometry.size.width / 2), 1)
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(ink)
                    .frame(width: max(CGFloat(value / most) * room, value > 0 ? 3 : 1), height: 9)
                Text(text)
                    .font(.caption2.weight(strong ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(strong ? Color.primary : Color.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: line)
    }
}

// MARK: - The road

/// What has been reached, as stops along a road that winds down the page, the oldest first, and the next
/// one ahead at its end, where the road is still dashed.
struct MilestoneRoad: View {
    struct Stop: Identifiable, Equatable {
        let id: String
        let title: String
        let systemImage: String
        let color: Color
        /// The day it was reached; nil for the one ahead.
        let day: String?
        /// The date, or how far there is to go.
        let detail: String
    }

    let stops: [Stop]
    let open: (String) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: Int { dynamicTypeSize.isAccessibilitySize ? 2 : 3 }

    var body: some View {
        let rows = stride(from: 0, to: stops.count, by: columns).map { Array(stops[$0..<min($0 + columns, stops.count)]) }
        VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                let forward = index.isMultiple(of: 2)
                let row = rows[index]
                HStack(alignment: .top, spacing: 0) {
                    // A short last row keeps to the side the road comes in on.
                    if !forward { ForEach(row.count..<columns, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) } }
                    ForEach(forward ? row : row.reversed()) { stop($0) }
                    if forward { ForEach(row.count..<columns, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) } }
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(
                    RoadInk(count: row.count, columns: columns, forward: forward, begins: index == 0, ends: index == rows.count - 1,
                            aheadIsLast: index == rows.count - 1 && stops.last?.day == nil).equatable()
                )
            }
        }
        .padding(.top, 2)
    }

    private func stop(_ stop: Stop) -> some View {
        Button {
            guard let day = stop.day else { return }
            Settings.shared.hapticFeedback()
            open(day)
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    if stop.day != nil {
                        Circle().fill(stop.color)
                        Image(systemName: stop.systemImage)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                    } else {
                        Circle().fill(Color(.secondarySystemGroupedBackground))
                        Circle().strokeBorder(stop.color, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                        Image(systemName: stop.systemImage)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(stop.color)
                    }
                }
                .frame(width: RoadInk.stop, height: RoadInk.stop)
                Text(stop.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(stop.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(stop.day == nil)
        .accessibilityElement(children: .combine)
    }

    /// A row's stretch of road: in from the row above at one side, along under its stops, and out to the row
    /// below at the other.
    private struct RoadInk: View, Equatable {
        static let stop: CGFloat = 42
        static let edge: CGFloat = 8

        let count: Int
        let columns: Int
        let forward: Bool
        let begins: Bool
        let ends: Bool
        let aheadIsLast: Bool

        var body: some View {
            Canvas { context, size in
                let y = Self.stop / 2, turn: CGFloat = 18
                // Along the row as it is read: 0 where the road comes in, the full width where it leaves.
                let turned = forward == AppLanguage.isRightToLeft
                func at(_ along: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: turned ? size.width - along : along, y: y) }
                func middle(_ index: Int) -> CGFloat { (CGFloat(index) + 0.5) * size.width / CGFloat(columns) }

                var road = Path()
                if begins {
                    road.move(to: at(middle(0), y))
                } else {
                    road.move(to: at(Self.edge, 0))
                    road.addQuadCurve(to: at(Self.edge + turn, y), control: at(Self.edge, y))
                }
                let reached = aheadIsLast ? count - 2 : count - 1
                if ends {
                    if reached >= 0 { road.addLine(to: at(middle(reached), y)) }
                } else {
                    road.addLine(to: at(size.width - Self.edge - turn, y))
                    road.addQuadCurve(to: at(size.width - Self.edge, y + turn), control: at(size.width - Self.edge, y))
                    road.addLine(to: at(size.width - Self.edge, size.height))
                }
                context.stroke(road, with: .color(.primary.opacity(0.12)), style: StrokeStyle(lineWidth: 12, lineJoin: .round))
                context.stroke(road, with: .color(.primary.opacity(0.3)), style: StrokeStyle(lineWidth: 1.5, dash: [6, 6]))
                if ends, aheadIsLast {
                    var ahead = Path()
                    ahead.move(to: reached >= 0 ? at(middle(reached), y) : at(Self.edge + turn, y))
                    ahead.addLine(to: at(middle(count - 1), y))
                    context.stroke(ahead, with: .color(.primary.opacity(0.22)), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 8]))
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - The river

/// Amounts of a few kinds flowing side by side through time, the whole as wide as their sum, about a level
/// line. A kind keeps its place and its colour from end to end, and is named where it runs widest.
struct KindRiver: View {
    let columns: [YouColumn]
    let parts: [YouPart]
    let text: (Int) -> String

    struct Spot: Hashable { let column: Int, part: Int }

    private static let height: CGFloat = 220
    private static let foot: CGFloat = 18

    private static func plot(_ size: CGSize) -> CGRect {
        CGRect(x: 0, y: 4, width: max(size.width, 1), height: max(size.height - foot - 4, 1))
    }

    /// Each part's width, column by column, and the widest the river gets. The amounts as they are: what
    /// the callout says under a finger is what is drawn there.
    private static func currents(_ columns: [YouColumn], _ parts: Int) -> (flow: [[Double]], most: Double) {
        let flow = columns.map { column in (0..<parts).map { column.values.indices.contains($0) ? Double(column.values[$0]) : 0 } }
        return (flow, max(flow.map { $0.reduce(0, +) }.max() ?? 0, 0.0001))
    }

    private static func x(_ column: Int, of count: Int, in plot: CGRect) -> CGFloat {
        let along = count > 1 ? CGFloat(column) / CGFloat(count - 1) : 0.5
        return plot.minX + plot.width * (AppLanguage.isRightToLeft ? 1 - along : along)
    }

    var body: some View {
        ScrubPicture(
            ink: { size in RiverInk(columns: columns, parts: parts, size: size).equatable() },
            find: { point, size -> Spot? in
                let plot = Self.plot(size)
                guard columns.count > 1 else { return nil }
                let along = min(max((point.x - plot.minX) / plot.width, 0), 1)
                let column = Int(((AppLanguage.isRightToLeft ? 1 - along : along) * CGFloat(columns.count - 1)).rounded())
                let (flow, most) = Self.currents(columns, parts.count)
                let scale = Double(plot.height) / most
                var y = Double(plot.midY) - flow[column].reduce(0, +) * scale / 2
                var found = 0
                for part in parts.indices {
                    if flow[column][part] > 0 { found = part }
                    y += flow[column][part] * scale
                    if Double(point.y) < y { break }
                }
                return Spot(column: column, part: found)
            },
            mark: { spot, size in
                if let spot {
                    let plot = Self.plot(size)
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: 1.5, height: plot.height)
                        .position(x: Self.x(spot.column, of: columns.count, in: plot), y: plot.midY)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in CGPoint(x: Self.x(spot.column, of: columns.count, in: Self.plot(size)), y: 0) },
            callout: { spot in callout(columns[min(spot.column, columns.count - 1)]) }
        )
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(parts.enumerated().map { part, kind in
            "\(kind.name): \(text(columns.reduce(0) { $0 + $1.values[part] }))"
        }.joined(separator: ", "))
    }

    private func callout(_ column: YouColumn) -> DataCallout {
        let lines = parts.indices.filter { column.values[$0] > 0 }.map {
            DataCallout.Line(label: parts[$0].name, value: column.values[$0].formatted(), color: parts[$0].color)
        }
        return DataCallout(column.title, lines: lines.isEmpty ? [DataCallout.Line(value: text(0))] : lines)
    }

    private struct RiverInk: View, Equatable {
        let columns: [YouColumn]
        let parts: [YouPart]
        let size: CGSize

        var body: some View {
            Canvas { context, _ in
                let plot = KindRiver.plot(size)
                let (flow, most) = KindRiver.currents(columns, parts.count)
                let scale = plot.height / CGFloat(most)
                var edge = flow.indices.map { column in plot.midY - CGFloat(flow[column].reduce(0, +)) * scale / 2 }
                for (part, kind) in parts.enumerated() {
                    let next = flow.indices.map { edge[$0] + CGFloat(flow[$0][part]) * scale }
                    let above = flow.indices.map { CGPoint(x: KindRiver.x($0, of: columns.count, in: plot), y: edge[$0]) }
                    let below = flow.indices.reversed().map { CGPoint(x: KindRiver.x($0, of: columns.count, in: plot), y: next[$0]) }
                    var band = Path()
                    band.move(to: above[0])
                    YouCurve.add(above, to: &band)
                    band.addLine(to: below[0])
                    YouCurve.add(below, to: &band)
                    band.closeSubpath()
                    context.fill(band, with: .linearGradient(Gradient(colors: [kind.color.opacity(0.95), kind.color.opacity(0.7)]),
                                                             startPoint: CGPoint(x: 0, y: plot.minY), endPoint: CGPoint(x: 0, y: plot.maxY)))
                    // The card shows between two currents.
                    context.stroke(band, with: .color(Color(.secondarySystemGroupedBackground)), lineWidth: 1)
                    edge = next
                }
                for (index, column) in columns.enumerated() where !column.axis.isEmpty {
                    let name = context.resolve(Text(column.axis).font(.system(size: 9)).monospacedDigit().foregroundColor(.secondary))
                    let half = name.measure(in: CGSize(width: 200, height: 20)).width / 2
                    let x = KindRiver.x(index, of: columns.count, in: plot)
                    context.draw(name, at: CGPoint(x: min(max(x, half), size.width - half), y: plot.maxY + 11), anchor: .center)
                }
            }
            .accessibilityHidden(true)
        }
    }
}
#endif
