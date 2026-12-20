#if os(iOS)
import SwiftUI
import Charts

// The Day and Night page's pictures beyond its two first charts (Abu, 2026-12-14: "any more diagrams or
// charts or cool arts and graphics to add to adhan? Go crazy"): the day as a ring of the sky's own
// colours, how long a shadow is through the day (where Asr comes from), and the sun's path across the
// sky seen from above, with the Qiblah. All of them read the one `SunDay` the page builds, so every
// time agrees with the prayer list and every height with the sun chart.

// MARK: - The sky's colours

/// The sky's colour at a sun height, from deep night through the three twilights to midday blue, the
/// palette the Adhan tab's sky card paints from: navy below 18°, violet and rose as the sun nears the
/// horizon, gold just above it, then blue.
enum SkyHeightPalette {
    private static let stops: [(altitude: Double, red: Double, green: Double, blue: Double)] = [
        (-90, 0.03, 0.04, 0.11),
        (-18, 0.06, 0.09, 0.22),
        (-12, 0.15, 0.18, 0.41),
        (-6, 0.42, 0.30, 0.60),
        (-2, 0.85, 0.46, 0.44),
        (0, 0.95, 0.60, 0.35),
        (6, 0.98, 0.80, 0.44),
        (20, 0.62, 0.82, 0.95),
        (60, 0.35, 0.67, 0.93),
        (90, 0.30, 0.62, 0.92),
    ]

    static func color(_ altitude: Double) -> Color {
        let clamped = min(max(altitude, -90), 90)
        guard let upper = stops.firstIndex(where: { $0.altitude >= clamped }) else { return .black }
        let high = stops[upper]
        guard upper > 0 else { return Color(red: high.red, green: high.green, blue: high.blue) }
        let low = stops[upper - 1]
        let t = (clamped - low.altitude) / (high.altitude - low.altitude)
        return Color(red: low.red + (high.red - low.red) * t,
                     green: low.green + (high.green - low.green) * t,
                     blue: low.blue + (high.blue - low.blue) * t)
    }
}

// MARK: - Labels round a circle

/// Lays its subviews round a circle, each at its own angle (degrees clockwise from the top) just
/// outside `radius`, its nearest edge `gap` from it. A label that would overlap one already placed
/// moves on round the circle a degree at a time until it is clear, and none leaves the bounds.
struct RadialLabelsLayout: Layout {
    let angles: [Double]
    let radius: CGFloat
    var gap: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }

        func frame(_ index: Int, _ angle: Double) -> CGRect {
            let radians = angle * .pi / 180
            let size = sizes[index]
            let distance = radius + gap + abs(sin(radians)) * size.width / 2 + abs(cos(radians)) * size.height / 2
            var origin = CGPoint(x: center.x + distance * sin(radians) - size.width / 2,
                                 y: center.y - distance * cos(radians) - size.height / 2)
            origin.x = min(max(origin.x, bounds.minX), bounds.maxX - size.width)
            origin.y = min(max(origin.y, bounds.minY), bounds.maxY - size.height)
            return CGRect(origin: origin, size: size)
        }

        func turn(_ angle: Double) -> Double {
            let folded = angle.truncatingRemainder(dividingBy: 360)
            return folded < 0 ? folded + 360 : folded
        }

        var placed: [Int: CGRect] = [:]
        for index in subviews.indices.sorted(by: { turn(angles[$0]) < turn(angles[$1]) }) where index < angles.count {
            var angle = angles[index]
            var rect = frame(index, angle)
            var tries = 0
            while placed.values.contains(where: { $0.insetBy(dx: -2, dy: -1).intersects(rect) }), tries < 50 {
                angle += 1.5
                rect = frame(index, angle)
                tries += 1
            }
            placed[index] = rect
        }
        for index in subviews.indices {
            let rect = placed[index] ?? .zero
            subviews[index].place(at: CGPoint(x: rect.midX, y: rect.midY), anchor: .center,
                                  proposal: ProposedViewSize(sizes[index]))
        }
    }
}

/// A prayer's name over its time, for the rings.
private struct RingLabel: View {
    let name: String
    let detail: String
    var third: String? = nil

    var body: some View {
        VStack(spacing: 0) {
            Text(name)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.primary)
            Text(detail)
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            if let third {
                Text(third)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize()
    }
}

// MARK: - The day as a clock

/// Today as a 24-hour dial: noon at the top, midnight at the bottom, the ring painted with the sky's
/// colour at each moment (`SkyHeightPalette`), each prayer a dot on it with its name outside, the last third
/// of the night an arc beside it, and now a knob carrying the sun or the moon. A finger on the dial
/// turns the knob to the time under it and the centre reads it out: the prayer whose time it is, the
/// time and the sun's height.
struct DayClockDial: View {
    let day: SunDay
    let now: Date
    let accent: Color

    private let settings = Settings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var finger: Date?

    /// Room for the prayers' names outside the ring, growing with the text.
    @ScaledMetric(relativeTo: .caption2) private var labelRoom: CGFloat = 54
    private let ringWidth: CGFloat = 16

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geometry in
                dial(in: geometry.size)
            }
            .aspectRatio(dynamicTypeSize.isAccessibilitySize ? 1 : 1.12, contentMode: .fit)
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)

            legend
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The day as a clock"))
        .accessibilityValue(spokenValue)
    }

    // MARK: Geometry

    /// Degrees clockwise from the top: noon up, midnight down, six in the morning to the left.
    private func angle(_ date: Date) -> Double {
        let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
        return (hours - 12) / 24 * 360
    }

    /// The moment the ring holds at `angle`: one turn from the clock's first hour.
    private func date(atAngle angle: Double) -> Date {
        var turn = (angle - self.angle(day.start)).truncatingRemainder(dividingBy: 360)
        if turn < 0 { turn += 360 }
        let found = day.start.addingTimeInterval(turn / 360 * 86_400)
        // The ring is the clock on the wall, and the night the clocks change is an hour longer or shorter
        // than it: put back what that hour moved.
        var off = (angle - self.angle(found)).truncatingRemainder(dividingBy: 360)
        if off > 180 { off -= 360 } else if off < -180 { off += 360 }
        return abs(off) > 1 ? found.addingTimeInterval(off / 360 * 86_400) : found
    }

    private func point(_ center: CGPoint, _ radius: CGFloat, _ angle: Double) -> CGPoint {
        let radians = angle * .pi / 180
        return CGPoint(x: center.x + radius * sin(radians), y: center.y - radius * cos(radians))
    }

    // MARK: Drawing

    private func dial(in size: CGSize) -> some View {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let labelsOut = !dynamicTypeSize.isAccessibilitySize
        let outer = max(70, min(size.width / 2 - (labelsOut ? labelRoom : 8), size.height / 2 - (labelsOut ? 34 : 8)))
        let inner = outer - ringWidth
        let middle = (outer + inner) / 2
        let shown = finger ?? now
        let shownAngle = angle(shown)
        let lastThird = day.spans.first { $0.key == "lastThird" }

        return ZStack {
            // The face.
            Circle()
                .fill(Color.primary.opacity(0.035))
                .frame(width: inner * 2, height: inner * 2)
                .position(center)

            Canvas { context, _ in
                // The ring: the sky's colour every five minutes.
                let segments = 288
                for index in 0..<segments {
                    let from = Double(index) / Double(segments) * 360
                    let to = Double(index + 1) / Double(segments) * 360
                    var arc = Path()
                    arc.addArc(center: center, radius: middle, startAngle: .degrees(from - 90),
                               endAngle: .degrees(to - 90 + 0.35), clockwise: false)
                    context.stroke(arc, with: .color(SkyHeightPalette.color(day.altitude(at: date(atAngle: (from + to) / 2)))),
                                   lineWidth: ringWidth)
                }
                // A tick each hour inside the ring, longer every six.
                for hour in 0..<24 {
                    let at = Double(hour - 12) / 24 * 360
                    var tick = Path()
                    tick.move(to: point(center, inner - 3, at))
                    tick.addLine(to: point(center, inner - (hour % 6 == 0 ? 9 : 5), at))
                    context.stroke(tick, with: .color(Color.secondary.opacity(hour % 6 == 0 ? 0.8 : 0.45)),
                                   style: StrokeStyle(lineWidth: hour % 6 == 0 ? 1.5 : 1, lineCap: .round))
                }
                // The last third of the night, an arc just outside the ring.
                if let lastThird {
                    let from = angle(lastThird.start)
                    var to = angle(lastThird.end)
                    if to < from { to += 360 }
                    var arc = Path()
                    arc.addArc(center: center, radius: outer + 4, startAngle: .degrees(from - 90),
                               endAngle: .degrees(to - 90), clockwise: false)
                    context.stroke(arc, with: .color(accent), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
            }

            // The four hours that set the clock: 12 at the top and bottom, 6 at the sides.
            // Set in by half their own width at the sides and half their height at the top and bottom,
            // so the six-hour ticks stay clear of them.
            ForEach([0, 6, 12, 18], id: \.self) { hour in
                Text(hourLabel(hour))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .position(point(center, inner - (hour % 12 == 0 ? 20 : 33), Double(hour - 12) / 24 * 360))
            }

            // Each prayer where it falls.
            ForEach(day.markers) { marker in
                Circle()
                    .fill(Color.white)
                    .frame(width: 7, height: 7)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 1))
                    .position(point(center, middle, angle(marker.date)))
            }

            if labelsOut {
                RadialLabelsLayout(angles: day.markers.map { angle($0.date) }, radius: outer + 6, gap: 4) {
                    ForEach(day.markers) { marker in
                        RingLabel(name: marker.name, detail: settings.formatDate(marker.date))
                    }
                }
                .frame(width: size.width, height: size.height)
            }

            knob(at: shown)
                .position(point(center, middle, shownAngle))

            readout(at: shown)
                .frame(width: max(inner * 1.12, 60))
                .position(center)

            DataScrubSurface { location in
                guard let location else {
                    finger = nil
                    return
                }
                let dx = location.x - center.x, dy = location.y - center.y
                var degrees = atan2(dx, -dy) * 180 / .pi
                if degrees < 0 { degrees += 360 }
                var found = date(atAngle: degrees)
                // Five-minute steps, and a prayer's own minute within ten of it.
                found = Date(timeIntervalSinceReferenceDate: (found.timeIntervalSinceReferenceDate / 300).rounded() * 300)
                if let marker = day.markers.min(by: { abs($0.date.timeIntervalSince(found)) < abs($1.date.timeIntervalSince(found)) }),
                   abs(marker.date.timeIntervalSince(found)) <= 600 {
                    found = marker.date
                }
                DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: AnyHashable(found))
                finger = found
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The knob on the ring at the time shown: the sun by day, the moon by night.
    private func knob(at date: Date) -> some View {
        let up = day.altitude(at: date) > -0.8
        return ZStack {
            Circle()
                .fill(Color(uiColor: .systemBackground))
                .frame(width: 24, height: 24)
                .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
            Circle()
                .strokeBorder(accent, lineWidth: 2)
                .frame(width: 24, height: 24)
            Image(systemName: up ? "sun.max.fill" : "moon.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(up ? Color.orange : accent)
        }
    }

    /// The centre: whose time it is, the time, and the sun's height.
    private func readout(at date: Date) -> some View {
        VStack(spacing: 2) {
            if let period = day.period(at: date) {
                Text(period.name.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(AppLanguage.letterSpacing(1))
                    .foregroundStyle(accent)
            }
            Text(settings.formatDate(date))
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color.primary)
            Text(DayAndNightView.heightText(day.altitude(at: date)))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.8)
        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
        .animation(nil, value: date)
    }

    private func hourLabel(_ hour: Int) -> String {
        let midnight = Calendar.current.startOfDay(for: day.anchor)
        let date = Calendar.current.date(byAdding: .hour, value: hour, to: midnight) ?? midnight
        return date.formatted(.dateTime.hour())
    }

    /// What the colours and the arc mean.
    private var legend: some View {
        let keys: [(title: String, colors: [Color])] = [
            (String(localized: "Daylight"), [SkyHeightPalette.color(4), SkyHeightPalette.color(40)]),
            (String(localized: "Twilight"), [SkyHeightPalette.color(-2), SkyHeightPalette.color(-12)]),
            (String(localized: "Night"), [SkyHeightPalette.color(-30), SkyHeightPalette.color(-60)]),
        ]
        let items = Group {
            ForEach(keys, id: \.title) { key in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(LinearGradient(colors: key.colors, startPoint: .leading, endPoint: .trailing))
                        .frame(width: 14, height: 10)
                    Text(key.title)
                }
            }
            if day.spans.contains(where: { $0.key == "lastThird" }) {
                HStack(spacing: 5) {
                    Capsule().fill(accent).frame(width: 14, height: 3)
                    Text("Last Third")
                }
            }
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { items }
            VStack(alignment: .leading, spacing: 5) { items }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
    }

    private var spokenValue: String {
        var parts = ["\(String(localized: "Now")), \(settings.formatDate(now))"]
        parts += day.markers.map { "\($0.name), \(settings.formatDate($0.date))" }
        return parts.joined(separator: "; ")
    }
}

// MARK: - Shadows and Asr

/// A shadow's length through today's daylight, as a share of what casts it (1 / tan of the sun's
/// height), with the two lengths that start Asr: the noon shadow plus one length (the standard
/// reckoning, of the Shafi'i, Maliki and Hanbali schools) and plus two (the Hanafi), the rule the
/// prayer times themselves are worked out by.
struct ShadowDay {
    struct Point: Identifiable {
        let date: Date
        let ratio: Double
        var id: Date { date }
    }

    let points: [Point]
    /// The shortest shadow, at the sun's highest.
    let noon: Point
    let standard: Point?
    let hanafi: Point?
    /// The top of the chart's scale.
    let top: Double
    /// The school the prayer list follows.
    let usesHanafi: Bool

    @MainActor
    init?(day: SunDay, hanafi usesHanafi: Bool) {
        func ratio(_ altitude: Double) -> Double { 1 / tan(altitude * .pi / 180) }
        // Today's daylight alone: where the clock runs on past the next sunrise, not that morning too.
        let lit = day.samples.filter { $0.altitude > 0.5 && $0.date >= day.anchorFirstLight && $0.date <= day.anchorLastLight }
        guard let highest = lit.max(by: { $0.altitude < $1.altitude }), highest.altitude > 1 else { return nil }

        // The shortest shadow to the minute, around the highest five-minute sample.
        var best = (date: highest.date, altitude: highest.altitude)
        var minute = highest.date.addingTimeInterval(-360)
        while minute <= highest.date.addingTimeInterval(360) {
            let altitude = SunQibla.position(at: minute, latitude: day.latitude, longitude: day.longitude).altitude
            if altitude > best.altitude { best = (minute, altitude) }
            minute = minute.addingTimeInterval(60)
        }
        let noonRatio = ratio(best.altitude)
        let top = (noonRatio + 3.2).rounded(.up)

        /// The minute after noon the shadow reaches `length`, read between the samples on either side.
        func crossing(_ length: Double) -> Point? {
            let afternoon = lit.filter { $0.date > best.date }
            for (before, after) in zip(afternoon, afternoon.dropFirst()) {
                let a = ratio(before.altitude), b = ratio(after.altitude)
                guard a < length, b >= length else { continue }
                let share = (length - a) / (b - a)
                let date = before.date.addingTimeInterval(share * after.date.timeIntervalSince(before.date))
                return Point(date: Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded() * 60),
                             ratio: length)
            }
            return nil
        }

        var standard = crossing(noonRatio + 1)
        var hanafi = crossing(noonRatio + 2)
        // The school the list follows takes the list's own Asr, so the two never disagree (an
        // adjustment in Prayer Settings moves it).
        if let asr = day.marker("Asr") {
            let listed = Point(date: asr.date, ratio: min(ratio(max(asr.altitude, 0.5)), top))
            if usesHanafi { hanafi = listed } else { standard = listed }
        }
        guard standard != nil || hanafi != nil else { return nil }

        points = lit.map { Point(date: $0.date, ratio: ratio($0.altitude)) }.filter { $0.ratio <= top }
        noon = Point(date: best.date, ratio: noonRatio)
        self.standard = standard
        self.hanafi = hanafi
        self.top = top
        self.usesHanafi = usesHanafi
    }

    /// "1.4"
    static func lengthText(_ ratio: Double) -> String {
        ratio.formatted(.number.precision(.fractionLength(1))).localizedDigits
    }

    func note(settings: Settings) -> String {
        var note = String(localized: "At noon a shadow is at its shortest, today \(Self.lengthText(noon.ratio)) times as long as what casts it.")
        if let standard, let hanafi {
            note += " " + String(localized: "Asr begins once it has grown by the whole length of what casts it, at \(settings.formatDate(standard.date)), or by twice that in the Hanafi school, at \(settings.formatDate(hanafi.date)).")
        }
        return note
    }
}

struct ShadowChart: View {
    let day: SunDay
    let shadows: ShadowDay
    let now: Date
    let accent: Color

    private let settings = Settings.shared

    var body: some View {
        let standardInk: Color = shadows.usesHanafi ? .secondary : accent
        let hanafiInk: Color = shadows.usesHanafi ? accent : .secondary
        let standardLength = shadows.noon.ratio + 1
        let hanafiLength = shadows.noon.ratio + 2
        let first = shadows.points.first?.date ?? day.start
        let last = shadows.points.last?.date ?? day.end

        return Chart {
            RuleMark(y: .value("Standard", standardLength))
                .foregroundStyle(standardInk)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .annotation(position: .top, alignment: .center, spacing: 2) {
                    Text(String(localized: "asr.standard", defaultValue: "Standard"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(standardInk)
                        .fixedSize()
                }
            RuleMark(y: .value("Hanafi", hanafiLength))
                .foregroundStyle(hanafiInk)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .annotation(position: .top, alignment: .center, spacing: 2) {
                    Text(String(localized: "asr.hanafi", defaultValue: "Hanafi"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(hanafiInk)
                        .fixedSize()
                }

            ForEach(shadows.points) { point in
                AreaMark(x: .value("Time", point.date), yStart: .value("Ground", 0), yEnd: .value("Shadow", point.ratio))
                    .foregroundStyle(accent.opacity(0.10))
            }
            ForEach(shadows.points) { point in
                LineMark(x: .value("Time", point.date), y: .value("Shadow", point.ratio))
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }

            if now >= first, now <= last {
                RuleMark(x: .value("Now", now))
                    .foregroundStyle(Color.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }

            PointMark(x: .value("Time", shadows.noon.date), y: .value("Shadow", shadows.noon.ratio))
                .foregroundStyle(accent)
                .symbolSize(40)
                .annotation(position: .bottom, spacing: 3) {
                    Text(day.marker("Dhuhr")?.name ?? String(localized: "Dhuhr"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .fixedSize()
                }

            ForEach(asrPoints, id: \.point.id) { entry in
                PointMark(x: .value("Time", entry.point.date), y: .value("Shadow", entry.point.ratio))
                    .foregroundStyle(entry.ink)
                    .symbolSize(entry.listed ? 50 : 30)
                    // Above and before the point: past it the curve climbs to the plot's edge.
                    .annotation(position: .topLeading, spacing: 2) {
                        Text(settings.formatDate(entry.point.date))
                            .font(.caption2.weight(entry.listed ? .semibold : .regular))
                            .foregroundStyle(entry.listed ? Color.primary : Color.secondary)
                            .fixedSize()
                    }
            }
        }
        .chartXScale(domain: first...last)
        .chartYScale(domain: 0...shadows.top)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 3)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(format: .dateTime.hour())
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: Array(stride(from: 0.0, through: shadows.top, by: 1))) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let length = value.as(Double.self) {
                        Text(verbatim: "\(Int(length).formatted())×".localizedDigits)
                    }
                }
            }
        }
        // The time under the finger and how long a shadow is then; within ten minutes of Dhuhr or
        // an Asr it snaps to that minute.
        .dataChartScrub { proxy, location in
            guard let near = proxy.dataNearest(shadows.points, toX: location.x, at: \.date) else { return nil }
            var point = near.item
            var x = near.x
            let marked = [shadows.noon] + asrPoints.map(\.point)
            if let snap = marked.min(by: { abs($0.date.timeIntervalSince(point.date)) < abs($1.date.timeIntervalSince(point.date)) }),
               abs(snap.date.timeIntervalSince(point.date)) <= 600, let snapX = proxy.position(forX: snap.date) {
                point = snap
                x = snapX
            }
            let title = [settings.formatDate(point.date), day.period(at: point.date)?.name].compactMap { $0 }.joined(separator: JoinSeparator.dot)
            return DataScrubPoint(
                id: point.date, x: x,
                dots: proxy.position(forY: point.ratio).map { [DataScrubPoint.Dot(y: $0, color: accent)] } ?? [],
                callout: DataCallout(title, value: String(localized: "A shadow \(ShadowDay.lengthText(point.ratio)) times as long"))
            )
        }
        .frame(height: 210)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How long a shadow is"))
        .accessibilityValue(shadows.note(settings: settings))
    }

    /// The two Asr points, the list's own school in the accent.
    private var asrPoints: [(point: ShadowDay.Point, ink: Color, listed: Bool)] {
        var result: [(point: ShadowDay.Point, ink: Color, listed: Bool)] = []
        if let standard = shadows.standard {
            result.append((standard, shadows.usesHanafi ? .secondary : accent, !shadows.usesHanafi))
        }
        if let hanafi = shadows.hanafi {
            result.append((hanafi, shadows.usesHanafi ? accent : .secondary, shadows.usesHanafi))
        }
        return result
    }
}

// MARK: - The sun's path from above

/// The sky as a map seen from above: the circle is the horizon, its centre the point straight
/// overhead, north at the top and east to the right, so the sun crosses it from the east rim to the
/// west, nearer the centre the higher it climbs (a ring every 30°). Its path today with a dot each
/// hour, sunrise and sunset on the rim with their bearings, Dhuhr at the path's highest, the sun where
/// it is now while it is up, and the Qiblah: a line to the Kaaba, and its opposite dashed, where the
/// sun stands when every shadow points to the Qiblah. Where the path crosses either, the sun shows the
/// way, the moment the Qiblah by the Sun tile names (`SunQibla`).
struct SunPathDome: View {
    let day: SunDay
    let now: Date
    let accent: Color

    private let settings = Settings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption2) private var labelRoom: CGFloat = 58

    private var lit: [SunDay.Sample] { day.samples.filter { $0.altitude > -0.8 && $0.date >= day.anchorFirstLight && $0.date <= day.anchorLastLight } }

    var body: some View {
        GeometryReader { geometry in
            dome(in: geometry.size)
        }
        .aspectRatio(dynamicTypeSize.isAccessibilitySize ? 1 : 1.24, contentMode: .fit)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The sun's path, seen from above"))
        .accessibilityValue(Self.note(day, settings: settings))
    }

    private func place(_ center: CGPoint, _ radius: CGFloat, azimuth: Double, altitude: Double) -> CGPoint {
        let distance = radius * CGFloat(max(0, min(90, 90 - altitude)) / 90)
        let radians = azimuth * .pi / 180
        return CGPoint(x: center.x + distance * sin(radians), y: center.y - distance * cos(radians))
    }

    private func dome(in size: CGSize) -> some View {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let labelsOut = !dynamicTypeSize.isAccessibilitySize
        let radius = max(70, min(size.width / 2 - (labelsOut ? labelRoom : 8), size.height / 2 - 12))
        let path = lit
        let sunrise = day.marker("Shurooq")
        let sunset = day.marker("Maghrib")
        let highest = path.max { $0.altitude < $1.altitude }
        let nowPosition = SunQibla.position(at: now, latitude: day.latitude, longitude: day.longitude)
        let moments = Self.qiblaMoments(day)

        return ZStack {
            // The horizon, and rings at 30° and 60° up.
            Circle()
                .fill(Color.primary.opacity(0.035))
                .frame(width: radius * 2, height: radius * 2)
                .position(center)
            Circle()
                .strokeBorder(Color.primary.opacity(0.28), lineWidth: 1)
                .frame(width: radius * 2, height: radius * 2)
                .position(center)
            let ringLabelBearing = Self.freeBearing(day)
            ForEach([30.0, 60.0], id: \.self) { height in
                let ring = radius * CGFloat((90 - height) / 90)
                Circle()
                    .stroke(Color.primary.opacity(0.14), style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
                    .frame(width: ring * 2, height: ring * 2)
                    .position(center)
                Text(verbatim: SymbolNumber.degrees(height, places: 0))
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .fixedSize()
                    // Just outside its ring, beside the dashes rather than on them.
                    .position(place(center, radius, azimuth: ringLabelBearing, altitude: height - 6))
            }

            // North, east, south and west, inside the rim.
            ForEach(Array(zip([0.0, 90, 180, 270], [String(localized: "N"), String(localized: "E"), String(localized: "S"), String(localized: "W")])), id: \.0) { bearing, letter in
                Text(letter)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(bearing == 0 ? Color.primary : Color.secondary)
                    .fixedSize()
                    .position(place(center, radius - 11, azimuth: bearing, altitude: 0))
            }

            // The Qiblah: a line to the Kaaba, and dashed the other way.
            if let qibla = day.qibla {
                Path { line in
                    line.move(to: center)
                    line.addLine(to: place(center, radius, azimuth: qibla + 180, altitude: 0))
                }
                .stroke(Color.primary.opacity(0.35), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                Path { line in
                    line.move(to: center)
                    line.addLine(to: place(center, radius, azimuth: qibla, altitude: 0))
                }
                .stroke(Color.primary.opacity(0.75), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                KaabaMark(size: 22)
                    .position(place(center, radius, azimuth: qibla, altitude: 0))
            }

            // Today's path, a dot each whole hour.
            Path { line in
                for (index, sample) in path.enumerated() {
                    let at = place(center, radius, azimuth: sample.azimuth, altitude: sample.altitude)
                    if index == 0 { line.move(to: at) } else { line.addLine(to: at) }
                }
            }
            .stroke(LinearGradient(colors: [SkyHeightPalette.color(2), accent, SkyHeightPalette.color(2)],
                                   startPoint: .trailing, endPoint: .leading),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            ForEach(path.filter { Calendar.current.component(.minute, from: $0.date) == 0 && $0.altitude > 0 }) { sample in
                Circle()
                    .fill(accent)
                    .frame(width: 5, height: 5)
                    .position(place(center, radius, azimuth: sample.azimuth, altitude: sample.altitude))
            }

            // Where the sun shows the way.
            ForEach(moments, id: \.date) { moment in
                let position = SunQibla.position(at: moment.date, latitude: day.latitude, longitude: day.longitude)
                Circle()
                    .strokeBorder(Color.primary, lineWidth: 1.5)
                    .frame(width: 13, height: 13)
                    .position(place(center, radius, azimuth: position.azimuth, altitude: position.altitude))
            }

            // Dhuhr at the top of the climb, named on the side away from the centre.
            if let highest {
                let at = place(center, radius, azimuth: highest.azimuth, altitude: highest.altitude)
                let away = CGVector(dx: at.x - center.x, dy: at.y - center.y)
                let length = max(sqrt(away.dx * away.dx + away.dy * away.dy), 1)
                let unit = length < 12 ? CGVector(dx: 0, dy: 1) : CGVector(dx: away.dx / length, dy: away.dy / length)
                Circle()
                    .fill(accent)
                    .frame(width: 8, height: 8)
                    .position(at)
                // Towards the centre, inside the arc: the rim side holds the compass letter.
                RingLabel(name: day.marker("Dhuhr")?.name ?? String(localized: "Dhuhr"),
                          detail: SymbolNumber.degrees(highest.altitude.rounded(), places: 0))
                    .position(x: at.x - unit.dx * 26, y: at.y - unit.dy * 24)
            }

            // The sun now, while it is up.
            if nowPosition.altitude > 0 {
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.orange)
                    .background(Circle().fill(Color(uiColor: .systemBackground)).frame(width: 20, height: 20))
                    .position(place(center, radius, azimuth: nowPosition.azimuth, altitude: nowPosition.altitude))
            }

            // Sunrise and sunset outside the rim, with their bearings.
            if labelsOut {
                let ends = [sunrise, sunset].compactMap { $0 }
                RadialLabelsLayout(angles: ends.map { Self.azimuth($0.date, day) }, radius: radius + 2, gap: 4) {
                    ForEach(ends) { marker in
                        RingLabel(name: marker.name, detail: settings.formatDate(marker.date),
                                  third: SymbolNumber.degrees(Self.azimuth(marker.date, day).rounded(), places: 0))
                    }
                }
                .frame(width: size.width, height: size.height)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    /// Where the rings' heights are written: the first of a few bearings near north that neither half
    /// of the Qiblah's line runs along.
    static func freeBearing(_ day: SunDay) -> Double {
        let candidates: [Double] = [340, 20, 310, 50, 280, 80]
        guard let qibla = day.qibla else { return candidates[0] }
        func apart(_ a: Double, _ b: Double) -> Double {
            let difference = abs(a - b).truncatingRemainder(dividingBy: 360)
            return min(difference, 360 - difference)
        }
        return candidates.first { apart($0, qibla) > 22 && apart($0, qibla + 180) > 22 } ?? candidates[0]
    }

    @MainActor
    static func azimuth(_ date: Date, _ day: SunDay) -> Double {
        SunQibla.position(at: date, latitude: day.latitude, longitude: day.longitude).azimuth
    }

    /// Today's moments the sun stands in the Qiblah's direction or right behind it.
    @MainActor
    static func qiblaMoments(_ day: SunDay) -> [SunQibla.Moment] {
        guard let qibla = day.qibla, let close = day.marker("Maghrib")?.date,
              let open = day.marker("Shurooq")?.date else { return [] }
        var found: [SunQibla.Moment] = []
        var after = open
        while let next = SunQibla.next(after: after, latitude: day.latitude, longitude: day.longitude, qibla: qibla),
              next.date < close, found.count < 4 {
            found.append(next)
            after = next.date
        }
        return found
    }

    @MainActor
    static func note(_ day: SunDay, settings: Settings) -> String {
        var parts: [String] = [String(localized: "The circle is your horizon and its center the point straight overhead; the higher the sun, the nearer the center.")]
        if let sunrise = day.marker("Shurooq"), let sunset = day.marker("Maghrib") {
            parts.append(String(localized: "Today it rises at \(GlanceCard.bearingText(azimuth(sunrise.date, day))) and sets at \(GlanceCard.bearingText(azimuth(sunset.date, day)))."))
        }
        if let qibla = day.qibla {
            parts.append(String(localized: "The Qiblah is \(GlanceCard.bearingText(qibla))."))
            for moment in qiblaMoments(day) {
                let time = settings.formatDate(moment.date)
                parts.append(moment.kind == .facing
                             ? String(localized: "At \(time) the sun stands in the Qiblah's direction: face it to face the Qiblah.")
                             : String(localized: "At \(time) the sun is right behind the Qiblah, so every shadow points to it."))
            }
        }
        return parts.joined(separator: " ")
    }
}

extension SunDay {
    /// The day's own sunrise and sunset, so the path drawn is today's and not the next morning's.
    var anchorFirstLight: Date { marker("Shurooq")?.date.addingTimeInterval(-900) ?? start }
    var anchorLastLight: Date { marker("Maghrib")?.date.addingTimeInterval(900) ?? end }
}

#endif
