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

/// Where the day stands on the dial: degrees clockwise from the top, noon up, midnight down, six in the
/// morning to the left. The dial, the ring drawn under it and the sky card's dial (`SkyDial`) read it.
extension SunDay {
    func clockAngle(_ date: Date) -> Double {
        let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
        return (hours - 12) / 24 * 360
    }

    /// The moment the ring holds at `angle`: one turn from the clock's first hour.
    func date(atClockAngle angle: Double) -> Date {
        var turn = (angle - clockAngle(start)).truncatingRemainder(dividingBy: 360)
        if turn < 0 { turn += 360 }
        let found = start.addingTimeInterval(turn / 360 * 86_400)
        // The ring is the clock on the wall, and the night the clocks change is an hour longer or shorter
        // than it: put back what that hour moved.
        let off = DialTurnSurface.shortest(angle - clockAngle(found))
        return abs(off) > 1 ? found.addingTimeInterval(off / 360 * 86_400) : found
    }

    /// The day as a ring: the sky's colour every five minutes.
    func drawRing(in context: GraphicsContext, center: CGPoint, radius: CGFloat, width: CGFloat) {
        let segments = 288
        for index in 0..<segments {
            let from = Double(index) / Double(segments) * 360
            let to = Double(index + 1) / Double(segments) * 360
            var arc = Path()
            arc.addArc(center: center, radius: radius, startAngle: .degrees(from - 90),
                       endAngle: .degrees(to - 90 + 0.35), clockwise: false)
            context.stroke(arc, with: .color(SkyHeightPalette.color(altitude(at: date(atClockAngle: (from + to) / 2)))),
                           lineWidth: width)
        }
    }
}

/// The place `angle` degrees clockwise from the top of a circle.
func dialPoint(_ center: CGPoint, _ radius: CGFloat, _ angle: Double) -> CGPoint {
    let radians = angle * .pi / 180
    return CGPoint(x: center.x + radius * CGFloat(sin(radians)), y: center.y - radius * CGFloat(cos(radians)))
}

/// Today as a 24-hour dial: noon at the top, midnight at the bottom, the ring painted with the sky's
/// colour at each moment (`SkyHeightPalette`), each prayer a dot on it with its name outside, the last third
/// of the night an arc beside it, and now a knob carrying the sun or the moon. The centre reads out the
/// time the knob stands on: the prayer whose time it is, the time and the sun's height.
///
/// Moving it (Abu, 2026-12-20: "its beautiful but moving it around is annoying"). The knob used to jump
/// under the finger, which then covered it; a drag that began up or down, which is how the ring runs at
/// both its sides, scrolled the page instead; and it sprang back to now the moment the finger lifted. Now
/// the ring turns with the finger from wherever it was taken hold of, a tap on the ring or on a prayer's
/// name goes there, the knob stays where it is left, and Back to Now in the corner, or a tap on the
/// centre, returns it.
struct DayClockDial: View {
    let day: SunDay
    let now: Date
    let accent: Color

    private let settings = Settings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The time the knob was turned to and left on, nil while it keeps to now.
    @State private var parked: Date?
    /// The knob's angle as the finger turned it, before it settles on a minute. It runs on past a whole
    /// turn rather than starting again, so a tap's glide takes the shorter way round.
    @State private var turned: Double = 0
    @State private var held = false
    /// Between two stops (a prayer, now) the held knob goes with the finger, not from minute to minute.
    @State private var gliding = false
    /// What the last tick was given for.
    @State private var lastStop: Stop?

    /// Room for the prayers' names outside the ring, growing with the text.
    @ScaledMetric(relativeTo: .caption2) private var labelRoom: CGFloat = 54

    /// What the knob is felt to reach: now, a prayer, and each quarter of an hour between them.
    private enum Stop: Hashable {
        case now
        case prayer(String)
        case quarter(Int)
    }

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
        // A new day: the time it was left on belongs to the last one.
        .onChange(of: day.start) { _ in parked = nil }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The day as a clock"))
        .accessibilityValue(spokenValue)
    }

    // MARK: Turning

    private var shown: Date { parked ?? now }

    /// Where the knob stands, counted on from where it was last turned to.
    private var knobAngle: Double {
        gliding ? turned : turned + DialTurnSurface.shortest(day.clockAngle(shown) - turned)
    }

    /// The time at `angle`: now or a prayer when one lies within `reach` degrees, or else the nearest
    /// five minutes. `date` is nil for now.
    private func stop(at angle: Double, reach: Double) -> (date: Date?, stop: Stop) {
        func away(_ date: Date) -> Double { abs(DialTurnSurface.shortest(day.clockAngle(date) - angle)) }
        let prayer = day.markers.min { away($0.date) < away($1.date) }
        if away(now) <= min(reach, 2.5), away(now) <= (prayer.map { away($0.date) } ?? 360) { return (nil, .now) }
        if let prayer, away(prayer.date) <= reach { return (prayer.date, .prayer(prayer.key)) }
        let seconds = day.date(atClockAngle: angle).timeIntervalSinceReferenceDate
        return (Date(timeIntervalSinceReferenceDate: (seconds / 300).rounded() * 300), .quarter(Int((seconds / 900).rounded(.down))))
    }

    private func turn(_ change: DialTurnSurface.Change) {
        switch change {
        case .began:
            turned = knobAngle
            held = true
            lastStop = nil
            settle()
        case .turned(let degrees):
            turned += degrees
            settle()
        case .ended:
            gliding = false
            held = false
        }
    }

    /// What the knob has been turned to, with a tick for each stop on the way. 2.5° is ten minutes.
    private func settle() {
        let found = stop(at: turned, reach: 2.5)
        DataScrubFeedback.step(from: lastStop.map { AnyHashable($0) }, to: AnyHashable(found.stop))
        lastStop = found.stop
        parked = found.date
        if case .quarter = found.stop { gliding = true } else { gliding = false }
    }

    /// The knob rides round the ring to `date`, or back to now, the shorter way.
    private func go(to date: Date?) {
        settings.hapticFeedback()
        let from = knobAngle
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
            turned = from + DialTurnSurface.shortest(day.clockAngle(date ?? now) - from)
            parked = date
        }
    }

    // MARK: Drawing

    private func dial(in size: CGSize) -> some View {
        let labelsOut = !dynamicTypeSize.isAccessibilitySize
        let outer = max(70, min(size.width / 2 - (labelsOut ? labelRoom : 8), size.height / 2 - (labelsOut ? 34 : 8)))
        let ring = DayClockRing(day: day, size: size, outer: outer, labelsOut: labelsOut, accent: accent)
        let center = ring.center

        return ZStack {
            ring.equatable()

            // Where now is, while the knob is somewhere else.
            Circle()
                .fill(Color(uiColor: .systemBackground))
                .frame(width: 10, height: 10)
                .overlay(Circle().strokeBorder(accent, lineWidth: 2.5))
                .opacity(parked == nil ? 0 : 1)
                .position(dialPoint(center, ring.middle, day.clockAngle(now)))

            knob(at: shown)
                .scaleEffect(held ? 1.18 : 1)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: held)
                .modifier(DialPlace(angle: knobAngle, center: center, radius: ring.middle))

            DialTurnSurface(center: center, radius: ring.middle, knob: dialPoint(center, ring.middle, knobAngle), turn: turn) { place in
                let distance = hypot(place.x - center.x, place.y - center.y)
                if distance < ring.inner * 0.6 {
                    // The centre, all of it: a wider target than the button in the corner.
                    if parked != nil { go(to: nil) }
                } else if distance < outer + (labelsOut ? labelRoom : 0) + 12 {
                    // A prayer's name stands beside its dot, moved along when two would meet: out there a
                    // tap finds the prayer nearest it.
                    go(to: stop(at: DialTurnSurface.angle(of: place, about: center), reach: distance > outer + 6 ? 12 : 4).date)
                }
            }

            readout(at: shown)
                .frame(width: max(ring.inner * 1.12, 60))
                .allowsHitTesting(false)
                .position(center)

            // The corner, which the round leaves empty: in the centre it covered the midnight hour.
            backToNow
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private var backToNow: some View {
        Button {
            go(to: nil)
        } label: {
            Text("Back to Now")
                .lineLimit(1)
        }
        .buttonStyle(.accentChip)
        // No larger than the corner has room for; the centre does the same at any size.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .opacity(parked == nil ? 0 : 1)
        .allowsHitTesting(parked != nil)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: parked == nil)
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
                Text(period.name.localizedUppercase)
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

/// The dial's still part: the face, the sky's ring, the hours and the prayers with their names. On its own,
/// and equal to itself while the day stands, so the knob turns over it without the ring's 288 pieces of sky
/// being worked out again for every step of the finger.
private struct DayClockRing: View, Equatable {
    let day: SunDay
    let size: CGSize
    let outer: CGFloat
    let labelsOut: Bool
    let accent: Color
    /// The clock its times are written on.
    private let clock = ClockFormat.style

    private let settings = Settings.shared
    private static let width: CGFloat = 16

    init(day: SunDay, size: CGSize, outer: CGFloat, labelsOut: Bool, accent: Color) {
        self.day = day
        self.size = size
        self.outer = outer
        self.labelsOut = labelsOut
        self.accent = accent
    }

    var center: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }
    var inner: CGFloat { outer - Self.width }
    var middle: CGFloat { outer - Self.width / 2 }

    static func == (one: DayClockRing, other: DayClockRing) -> Bool {
        one.size == other.size && one.outer == other.outer && one.labelsOut == other.labelsOut && one.accent == other.accent
            && one.clock == other.clock
            && one.day.start == other.day.start && one.day.latitude == other.day.latitude && one.day.longitude == other.day.longitude
            && one.lastThird?.start == other.lastThird?.start && one.lastThird?.end == other.lastThird?.end
            && one.day.markers.map(\.date) == other.day.markers.map(\.date)
            && one.day.markers.map(\.name) == other.day.markers.map(\.name)
    }

    private var lastThird: SunDay.Span? { day.spans.first { $0.key == "lastThird" } }

    var body: some View {
        ZStack {
            // The face.
            Circle()
                .fill(Color.primary.opacity(0.035))
                .frame(width: inner * 2, height: inner * 2)
                .position(center)

            Canvas { context, _ in
                day.drawRing(in: context, center: center, radius: middle, width: Self.width)
                // A tick each hour inside the ring, longer every six.
                for hour in 0..<24 {
                    let at = Double(hour - 12) / 24 * 360
                    var tick = Path()
                    tick.move(to: dialPoint(center, inner - 3, at))
                    tick.addLine(to: dialPoint(center, inner - (hour % 6 == 0 ? 9 : 5), at))
                    context.stroke(tick, with: .color(Color.secondary.opacity(hour % 6 == 0 ? 0.8 : 0.45)),
                                   style: StrokeStyle(lineWidth: hour % 6 == 0 ? 1.5 : 1, lineCap: .round))
                }
                // The last third of the night, an arc just outside the ring.
                if let lastThird {
                    let from = day.clockAngle(lastThird.start)
                    var to = day.clockAngle(lastThird.end)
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
                    .position(dialPoint(center, inner - (hour % 12 == 0 ? 20 : 33), Double(hour - 12) / 24 * 360))
            }

            // Each prayer where it falls.
            ForEach(day.markers) { marker in
                Circle()
                    .fill(Color.white)
                    .frame(width: 7, height: 7)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 1))
                    .position(dialPoint(center, middle, day.clockAngle(marker.date)))
            }

            if labelsOut {
                RadialLabelsLayout(angles: day.markers.map { day.clockAngle($0.date) }, radius: outer + 6, gap: 4) {
                    ForEach(day.markers) { marker in
                        RingLabel(name: marker.name, detail: settings.formatDate(marker.date))
                    }
                }
                .frame(width: size.width, height: size.height)
            }
        }
    }

    private func hourLabel(_ hour: Int) -> String {
        let midnight = Calendar.current.startOfDay(for: day.anchor)
        let date = Calendar.current.date(byAdding: .hour, value: hour, to: midnight) ?? midnight
        return ClockFormat.hour(date)
    }
}

/// Stands a view on a circle, and takes it round the circle when its angle is animated, not straight across.
struct DialPlace: ViewModifier, Animatable {
    var angle: Double
    let center: CGPoint
    let radius: CGFloat

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        content.position(dialPoint(center, radius, angle))
    }
}

/// Where a round picture with a knob on it is turned. The finger's own turn about the centre is what moves
/// it, so it can be taken hold of anywhere and the knob neither jumps to the finger nor hides under it.
///
/// `DataScrubSurface` reads a chart, where the way along is sideways; round a ring the way along is every
/// way, and at its two sides it is the page's own up and down. So here a finger on the knob always has it;
/// a finger on the ring has it unless it is flicking up or down, which is the page being scrolled; anywhere
/// else a sideways slide turns it and an up or down one scrolls; and a finger that rests a moment first has
/// it from anywhere. Any other pan on the page, a sheet's drag and the swipe back wait for that answer, as
/// they do there.
struct DialTurnSurface: UIViewRepresentable {
    enum Change {
        case began
        /// How far the finger has gone round since it was last heard, in degrees clockwise.
        case turned(Double)
        case ended
    }

    let center: CGPoint
    /// The middle of the ring.
    let radius: CGFloat
    /// Where the knob stands now.
    let knob: CGPoint
    let turn: (Change) -> Void
    let tap: (CGPoint) -> Void

    /// Degrees clockwise from the top.
    nonisolated static func angle(of point: CGPoint, about center: CGPoint) -> Double {
        atan2(Double(point.x - center.x), Double(center.y - point.y)) * 180 / .pi
    }

    /// The same turn the shorter way round: -180 to 180.
    nonisolated static func shortest(_ degrees: Double) -> Double {
        let folded = degrees.truncatingRemainder(dividingBy: 360)
        return folded > 180 ? folded - 360 : (folded < -180 ? folded + 360 : folded)
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        let coordinator = context.coordinator

        let pan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.follow(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = coordinator
        let hold = UILongPressGestureRecognizer(target: coordinator, action: #selector(Coordinator.follow(_:)))
        hold.minimumPressDuration = 0.3
        hold.delegate = coordinator
        let tap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tapped(_:)))

        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(hold)
        view.addGestureRecognizer(tap)
        coordinator.pan = pan
        coordinator.hold = hold
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.surface = self
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var surface: DialTurnSurface
        weak var pan: UIPanGestureRecognizer?
        weak var hold: UILongPressGestureRecognizer?
        /// Where the finger came down: by the time the pan asks to begin, it has already moved off.
        private var landed = CGPoint.zero
        /// The finger's angle when it was last heard, nil while it is too near the centre to have one.
        private var last: Double?

        init(_ surface: DialTurnSurface) { self.surface = surface }

        @objc func follow(_ recognizer: UIGestureRecognizer) {
            switch recognizer.state {
            case .began:
                last = angle(recognizer)
                surface.turn(.began)
            case .changed:
                let angle = angle(recognizer)
                if let last, let angle { surface.turn(.turned(DialTurnSurface.shortest(angle - last))) }
                last = angle
            default:
                last = nil
                surface.turn(.ended)
            }
        }

        @objc func tapped(_ recognizer: UITapGestureRecognizer) {
            surface.tap(recognizer.location(in: recognizer.view))
        }

        /// Within a fingertip of the centre a hair's movement is half a turn, so there it counts for none.
        private func angle(_ recognizer: UIGestureRecognizer) -> Double? {
            let place = recognizer.location(in: recognizer.view)
            guard hypot(place.x - surface.center.x, place.y - surface.center.y) >= 28 else { return nil }
            return DialTurnSurface.angle(of: place, about: surface.center)
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            landed = touch.location(in: recognizer.view)
            return true
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan, recognizer === pan else { return true }
            if hypot(landed.x - surface.knob.x, landed.y - surface.knob.y) <= 36 { return true }
            // By the finger's speed, not how far it has come (see `DataScrubSurface`).
            let speed = pan.velocity(in: pan.view)
            if abs(speed.x) > abs(speed.y) { return true }
            let offRing = abs(hypot(landed.x - surface.center.x, landed.y - surface.center.y) - surface.radius)
            return offRing <= 24 && abs(speed.y) < DataScrubSurface.Coordinator.flick
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard other.view !== recognizer.view else { return false }
            if recognizer === pan, other is UIPanGestureRecognizer { return true }
            guard recognizer === pan || recognizer === hold else { return false }
            // The swipe back, from the edge and (iOS 26) from anywhere in the page.
            var responder: UIResponder? = recognizer.view
            while let next = responder {
                if let navigation = next as? UINavigationController {
                    if other === navigation.interactivePopGestureRecognizer { return true }
                    if #available(iOS 26.0, *), other === navigation.interactiveContentPopGestureRecognizer { return true }
                }
                responder = next.next
            }
            return false
        }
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
            let altitude = day.sun(at: minute).altitude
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
        // Both schools take the app's own Asr where it has one, the list's and the other school's as the
        // Asr detail gives it, so no two screens disagree (an adjustment in Prayer Settings moves both).
        if let asr = day.marker("Asr") {
            let listed = Point(date: asr.date, ratio: min(ratio(max(asr.altitude, 0.5)), top))
            if usesHanafi { hanafi = listed } else { standard = listed }
        }
        if let asr = day.otherAsr {
            let altitude = day.sun(at: asr).altitude
            let other = Point(date: asr, ratio: min(ratio(max(altitude, 0.5)), top))
            if usesHanafi { standard = other } else { hanafi = other }
        }
        guard standard != nil || hanafi != nil else { return nil }

        points = lit.map { Point(date: $0.date, ratio: ratio($0.altitude)) }.filter { $0.ratio <= top }
        noon = Point(date: best.date, ratio: noonRatio)
        self.standard = standard
        self.hanafi = hanafi
        self.top = top
        self.usesHanafi = usesHanafi
    }

    /// The noon shadow in lengths of the post, for a page that has no `SunDay`; nil where the sun stays down.
    static func noonRatio(on date: Date, at place: Location) -> Double? {
        let noon = Celestial.solarNoon(near: date, longitude: place.longitude)
        let altitude = Celestial.sun(at: noon, latitude: place.latitude, longitude: place.longitude).altitude
        return altitude > 1 ? 1 / tan(altitude * .pi / 180) : nil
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
                    Text(day.marker("Dhuhr")?.name ?? "Dhuhr".prayerDisplay)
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
                AxisValueLabel(format: ClockFormat.hourFormat)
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

// MARK: - When Asr begins

/// The two views on Asr, under the shadow chart (Abu, 2026-12-20: "For how long a shadow is do one for asr
/// too and explain ikhitlaaf between hanafi and non hanafis"): a post with the shadow it casts at noon and
/// at each view's Asr, today's two times with who holds each, and what each view rests on behind a door of
/// its own. The two are drawn alike on purpose: nothing here is ticked or lit as the right one.
struct AsrViews: View {
    let shadows: ShadowDay
    let standard: Date
    let hanafi: Date
    let accent: Color

    private let settings = Settings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Nil where the day lacks either time (the far north in winter, when no shadow falls short enough).
    init?(shadows: ShadowDay, accent: Color) {
        guard let standard = shadows.standard?.date, let hanafi = shadows.hanafi?.date, standard < hanafi else { return nil }
        self.shadows = shadows
        self.standard = standard
        self.hanafi = hanafi
        self.accent = accent
    }

    var body: some View {
        DataChartBlock(title: String(localized: "One length of shadow, or two"), note: note) {
            VStack(spacing: 14) {
                // A shadow many times the post's height would leave a post too small to see.
                if shadows.noon.ratio <= 8 {
                    AsrShadowPicture(noon: shadows.noon.ratio, accent: accent)
                }
                SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 2, alignment: .top) {
                    card(String(localized: "asr.standard", defaultValue: "Standard"), at: standard,
                         length: String(localized: "1 length"), lengths: 1,
                         holders: String(localized: "Malik, ash-Shafi‘i and Ahmad, and Abu Hanifah's own students Abu Yusuf and Muhammad ash-Shaybani"))
                    card(String(localized: "asr.hanafi", defaultValue: "Hanafi"), at: hanafi,
                         length: String(localized: "2 lengths"), lengths: 2,
                         holders: String(localized: "Abu Hanifah, in his best-known view, which many Hanafis follow"))
                }
            }
        }
    }

    private var note: String {
        let minutes = Int((hanafi.timeIntervalSince(standard) / 60).rounded())
        let apart = (minutes < 60 ? String(localized: "\(minutes) minutes") : PrayerYearView.duration(Double(minutes) / 60))
            // Kept on one line: "1 h 1 m" broke after its first figure.
            .replacingOccurrences(of: " ", with: "\u{00A0}")
        return String(localized: "Every shadow has some length at noon already, so that much is set aside and only what it grows by is counted. Today the two views are \(apart) apart.")
    }

    private func card(_ name: String, at time: Date, length: String, lengths: Int, holders: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(settings.formatDate(time))
                .font(.title3.weight(.semibold))
                .monospacedDigit()
            HStack(spacing: 6) {
                // The picture's own bars, so the card and the shadow are matched at a glance.
                HStack(spacing: 2) {
                    ForEach(0..<lengths, id: \.self) { index in
                        Capsule().fill(AsrShadowPicture.ink(index, accent: accent)).frame(width: 14, height: 5)
                    }
                }
                .accessibilityHidden(true)
                Text(length.localizedDigits)
                    .font(.caption.weight(.semibold))
            }
            Text(holders)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .contentSurface(rectangle: true, interactive: false)
        .accessibilityElement(children: .combine)
    }
}

/// A post and the one shadow it casts, to today's scale: what it already had at noon, then the first length
/// it grows by, then the second, with the sun where each of the three is cast from.
struct AsrShadowPicture: View {
    /// The noon shadow, in lengths of the post.
    let noon: Double
    let accent: Color

    /// Over the post's top, for the suns; before the post, for the lowest of them; under the ground, for
    /// the two rows of measures.
    private static let sky: CGFloat = 58
    private static let lead: CGFloat = 98
    private static let foot: CGFloat = 56

    /// The first length the shadow grows by, and the second.
    static func ink(_ length: Int, accent: Color) -> Color { accent.opacity(length == 0 ? 1 : 0.45) }

    /// The post's height, which is one length: as tall as leaves room for the whole shadow.
    private func unit(_ width: CGFloat) -> CGFloat {
        max(12, min(92, (width - Self.lead - 6) / CGFloat(noon + 2)))
    }

    var body: some View {
        HeightFromWidth(height: { Self.sky + unit($0) + Self.foot }) {
            GeometryReader { geometry in scene(in: geometry.size) }
        }
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        // The cards under it say the same in the reader's own text size.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func scene(in size: CGSize) -> some View {
        let unit = unit(size.width)
        let ground = Self.sky + unit
        let whole = Self.lead + CGFloat(noon + 2) * unit
        let post = max(Self.lead, (size.width - whole) / 2 + Self.lead)
        let top = CGPoint(x: post, y: Self.sky)
        /// How far along the ground `lengths` of the post reach.
        func along(_ lengths: Double) -> CGFloat { post + CGFloat(lengths) * unit }
        // Each a little further off than the last, so three suns near one line stay three.
        let suns = [noon, noon + 1, noon + 2].enumerated().map { index, length -> (sun: CGPoint, tip: CGPoint) in
            let away = 44 + CGFloat(index) * 24
            let slant = CGFloat((length * length + 1).squareRoot())
            return (CGPoint(x: top.x - away * CGFloat(length) / slant, y: top.y - away / slant), CGPoint(x: along(length), y: ground))
        }

        return ZStack {
            Canvas { context, _ in
                for ray in suns {
                    var path = Path()
                    path.move(to: ray.sun)
                    path.addLine(to: ray.tip)
                    context.stroke(path, with: .color(Color.orange.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                var line = Path()
                line.move(to: CGPoint(x: post - 24, y: ground))
                line.addLine(to: CGPoint(x: min(along(noon + 2) + 6, size.width), y: ground))
                context.stroke(line, with: .color(Color.secondary.opacity(0.5)), lineWidth: 1)

                // The shadow on the ground.
                let parts: [(from: Double, to: Double, ink: Color)] = [
                    (0, noon, Color.primary.opacity(0.3)),
                    (noon, noon + 1, Self.ink(0, accent: accent)),
                    (noon + 1, noon + 2, Self.ink(1, accent: accent)),
                ]
                for part in parts where part.to > part.from {
                    context.fill(Path(CGRect(x: along(part.from), y: ground + 0.5, width: along(part.to) - along(part.from), height: 7)),
                                 with: .color(part.ink))
                }
                // What each measure runs from and to.
                for span in [(from: noon, to: noon + 1, y: ground + 14), (from: noon, to: noon + 2, y: ground + 36)] {
                    var path = Path()
                    path.move(to: CGPoint(x: along(span.from) + 1, y: span.y - 3))
                    path.addLine(to: CGPoint(x: along(span.from) + 1, y: span.y))
                    path.addLine(to: CGPoint(x: along(span.to) - 1, y: span.y))
                    path.addLine(to: CGPoint(x: along(span.to) - 1, y: span.y - 3))
                    context.stroke(path, with: .color(Color.secondary), lineWidth: 1)
                }
                // The post.
                context.fill(Path(roundedRect: CGRect(x: post - 3.5, y: top.y, width: 7, height: unit), cornerRadius: 2),
                             with: .color(Color.primary))
            }

            ForEach(suns.indices, id: \.self) { index in
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.orange)
                    .position(suns[index].sun)
            }

            // The post is the length the other two are counted in.
            measure(String(localized: "1 length"), room: Self.lead - 14, alignment: .trailing)
                .position(x: post - 9 - (Self.lead - 14) / 2, y: top.y + unit * 0.62)
            if CGFloat(noon) * unit > 14 {
                measure(String(localized: "Noon"), room: 60)
                    .foregroundStyle(.secondary)
                    .position(x: along(noon / 2), y: ground + 22)
            }
            measure(String(localized: "1 length"), room: max(unit, 44))
                .position(x: along(noon + 0.5), y: ground + 22)
            measure(String(localized: "2 lengths"), room: max(unit * 2, 60))
                .position(x: along(noon + 1), y: ground + 45)
        }
    }

    private func measure(_ text: String, room: CGFloat, alignment: Alignment = .center) -> some View {
        Text(text.localizedDigits)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: room, alignment: alignment)
    }
}

/// What each view on Asr rests on, one level under the picture. The narrations are the ones the scholars
/// of each view cite, each opening in the app's own books.
struct AsrProofs: View {
    var body: some View {
        FoldOut {
            VStack(alignment: .leading, spacing: 16) {
                evidence(String(localized: "For one length"), [
                    (String(localized: "Jibril came to the Prophet ﷺ for Asr when a man's shadow was as long as he is tall, and the next day when it was twice as long, then said the time of each prayer lies between the two."),
                     "nasai:526", "Nasāʾī 526, Ṣaḥīḥ"),
                    (String(localized: "The Prophet ﷺ also said that the time of Dhuhr is when the sun has passed its height and a man's shadow is as long as he is, as long as Asr has not come."),
                     "muslim:612d", "Muslim 612"),
                ])
                evidence(String(localized: "For two lengths"), [
                    (String(localized: "In strong heat the Prophet ﷺ had the call to Dhuhr held back until the shadows of the low hills could be seen. Hanafi scholars reason that this comes after the first length, so Dhuhr was still open then."),
                     "bukhari:539", "Bukhārī 539"),
                    (String(localized: "He likened the nations to workers hired for parts of one day: until midday, from midday to Asr, and from Asr to sunset. The first two groups said they had worked more for less pay. Hanafi scholars reason that midday to Asr must then be longer than Asr to sunset, which fits two lengths."),
                     "bukhari:2268", "Bukhārī 2268"),
                ])
                Text("Scholars on each side have answered the other's evidence, and later Hanafi scholars have given fatwa on either time. By the later one, Asr has begun on both.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Text("Why the schools differ")
                .font(.subheadline.weight(.semibold))
        }
    }

    private func evidence(_ title: String, _ proofs: [(text: String, link: String, cite: String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(proofs, id: \.link) { proof in
                VStack(alignment: .leading, spacing: 4) {
                    Text(proof.text)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    #if HAS_HADITH
                    PictureSource(proof.link, proof.cite)
                    #else
                    Text(verbatim: proof.cite)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    #endif
                }
            }
        }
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
        let nowPosition = day.sun(at: now)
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
                let position = day.sun(at: moment.date)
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
                RingLabel(name: day.marker("Dhuhr")?.name ?? "Dhuhr".prayerDisplay,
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
        day.sun(at: date).azimuth
    }

    /// Today's moments the sun stands in the Qiblah's direction or right behind it.
    @MainActor
    static func qiblaMoments(_ day: SunDay) -> [SunQibla.Moment] {
        guard let qibla = day.qibla, let close = day.marker("Maghrib")?.date,
              let open = day.marker("Shurooq")?.date else { return [] }
        var found: [SunQibla.Moment] = []
        // Looked for on the true clock, and written on the day's own.
        var after = open.addingTimeInterval(-day.shift)
        while let next = SunQibla.next(after: after, latitude: day.latitude, longitude: day.longitude, qibla: qibla),
              day.wall(next.date) < close, found.count < 4 {
            found.append(SunQibla.Moment(date: day.wall(next.date), kind: next.kind))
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
