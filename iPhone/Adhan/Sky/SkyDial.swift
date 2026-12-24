#if os(iOS)
import SwiftUI

// The countdown card's looks, the button in its corner that goes between the two skies, and the one drawn
// here: the dial (Abu, 2026-12-21, of the ring in Adhan Stats: "that solar circle in stats is so sick is
// there a way to include that in prayer countdown"). The whole day as a ring of the sky's own colours, a dot
// for every prayer, the sun or the moon standing at now, and the time left in the middle. It is as tall as
// the horizon card and keeps to its corners ("can we try to make the dial a similar height"), so the names
// round the Stats ring are not on it: the prayer on and the one coming are in the card's top corners, and the
// list below has them all. `SkyCard` keeps the sky behind it, the weather, the moon and everything a tap or a
// drag does.

/// How the Adhan tab draws the countdown.
enum SkyCountdownStyle: String, CaseIterable, Identifiable {
    /// The sun on its arc over the skyline.
    case horizon
    /// The day as a ring (`SkyDial`).
    case dial
    /// No sky: the countdown on a plain card. This one is `Settings.showSkyView` turned off, which the Sky
    /// page's own switch does too, so the look that was on before it is still there to come back to.
    case plain

    var id: String { rawValue }

    static var chosen: SkyCountdownStyle {
        let settings = Settings.shared
        guard settings.showSkyView else { return .plain }
        return settings.skyCountdownStyle == Self.dial.rawValue ? .dial : .horizon
    }

    func choose() {
        let settings = Settings.shared
        guard self != Self.chosen else { return }
        if self != .plain { settings.skyCountdownStyle = rawValue }
        settings.showSkyView = self != .plain
    }

    /// The one the card's button goes to: the other sky, never none (Abu, 2026-12-22: "don't turn off sky so
    /// only cycle between these 2"). The sky is turned off in the menu and in Prayer Settings; from there the
    /// button brings back the sky that was on.
    var next: SkyCountdownStyle {
        switch self {
        case .horizon: return .dial
        case .dial: return .horizon
        case .plain: return Settings.shared.skyCountdownStyle == Self.dial.rawValue ? .dial : .horizon
        }
    }

    var title: String {
        switch self {
        case .horizon: return String(localized: "Horizon")
        case .dial: return String(localized: "Dial")
        case .plain: return String(localized: "None")
        }
    }

    var symbol: String {
        switch self {
        case .horizon: return "sunset"
        case .dial: return "sun.max.circle"
        case .plain: return "timer"
        }
    }
}

/// The button in the countdown card's bottom corner, the same corner in every look: a tap goes to the other
/// sky, whose symbol it wears.
struct SkyCountdownSwitch: View {
    let style: SkyCountdownStyle

    @Environment(\.appearance) private var appearance
    private var onSky: Bool { style != .plain }

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.3)) { style.next.choose() }
        } label: {
            Image(systemName: style.next.symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(onSky ? Color.white : appearance.accent)
                .frame(width: 28, height: 28)
                .background(Circle().fill(onSky ? Color.black.opacity(0.28) : Color.primary.opacity(0.07)))
                .overlay(Circle().strokeBorder(onSky ? Color.white.opacity(0.18) : Color.clear, lineWidth: 1))
                // A finger's room round it, out of the layout.
                .padding(8)
                .contentShape(Rectangle())
                .padding(-8)
        }
        .buttonStyle(.plain)
        // As tall as the line of text it closes.
        .frame(height: 18)
        .accessibilityLabel("Countdown Look")
        .accessibilityValue(style.title)
        .accessibilityHint("Changes to \(style.next.title)")
    }
}

/// The dial's day, today's, worked out once and kept: the card is drawn again for every point its knob is dragged,
/// and a `SunDay` is three hundred places of the sun.
@MainActor
enum SkyDialDay {
    private static var kept: (key: Int, day: SunDay)?

    static func current(now: Date) -> SunDay? {
        let settings = Settings.shared, live = LiveState.shared
        guard let location = live.currentLocation else { return nil }
        var hasher = Hasher()
        hasher.combine(location.latitude)
        hasher.combine(location.longitude)
        // The method, the school, the offsets and the names are all in the list's own times.
        hasher.combine(live.prayersData)
        hasher.combine(settings.hanafiMadhab)
        hasher.combine(settings.customPrayerNames)
        hasher.combine(settings.prayerNameMarks)
        hasher.combine(TimeZone.current.identifier)
        hasher.combine(Calendar.current.startOfDay(for: now))
        let key = hasher.finalize()
        if let kept, kept.key == key { return kept.day }
        // The day the list under the card shows, midnight to midnight. A `SunDay` made before dawn is the
        // day before's, whose night is still going, and its Maghrib stood a minute off the list's.
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: now) ?? now
        guard let day = SunDay.make(settings: settings, location: location, now: noon) else { return nil }
        kept = (key, day)
        return day
    }

    /// The minute at `angle` on the ring, on the calendar day of `now`: the list and the sky follow a drag by
    /// today's own times (`DayScrubber`), while the ring runs from Fajr to Fajr.
    static func time(at angle: Double, on now: Date) -> Date {
        let minute = ((Int((angle / 360 * 1440).rounded()) + 720) % 1440 + 1440) % 1440
        return Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: now) ?? now
    }
}

/// The dial itself, in the middle of the card it is given.
struct SkyDial<Spoken: ViewModifier, Centre: View>: View {
    let day: SunDay
    /// The live minute.
    let now: Date
    /// The two times the countdown runs between.
    let current: Date?
    let next: Date?
    let accent: Color
    /// The moon the knob turns into, and how clear the sky is round it.
    let moonDate: Date
    let clarity: Double
    /// The time under the finger, on today's clock.
    let turnedTo: (Date) -> Void
    let released: () -> Void
    /// A tap, and whether it was on the knob.
    let tapped: (Bool) -> Void
    /// The ring for VoiceOver (`SkyCard.dayPreview`). The centre is not under it, and speaks for itself.
    let spoken: Spoken
    /// What stands inside the ring; it is told the time shown and whether the knob is held.
    @ViewBuilder let centre: (Date, Bool) -> Centre

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var scrubber = DayScrubber.shared
    /// The knob's angle as the finger turned it. It runs on past a whole turn rather than starting again,
    /// so letting go takes it home the shorter way round.
    @State private var turned: Double = 0
    @State private var held = false

    private var shown: Date { scrubber.scrubbedDate ?? now }

    private var knobAngle: Double {
        held ? turned : turned + DialTurnSurface.shortest(day.clockAngle(shown) - turned)
    }

    var body: some View {
        GeometryReader { geometry in
            let ring = SkyDialRing(day: day, size: geometry.size, reach: SkyDialRing.reach(in: geometry.size))

            ZStack {
                ring.equatable()

                progress(ring)

                // The prayer the countdown runs to, ringed as its dot on the arc is.
                if let next {
                    Circle()
                        .fill(Color.white.opacity(0.16))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1.25))
                        .frame(width: 13, height: 13)
                        .position(dialPoint(ring.center, ring.middle, day.clockAngle(next)))
                }

                knob
                    .scaleEffect(held ? 1.18 : 1)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: held)
                    .modifier(DialPlace(angle: knobAngle, center: ring.center, radius: ring.middle))

                DialTurnSurface(center: ring.center, radius: ring.middle,
                                knob: dialPoint(ring.center, ring.middle, knobAngle), turn: turn) { place in
                    let knob = dialPoint(ring.center, ring.middle, knobAngle)
                    tapped(hypot(place.x - knob.x, place.y - knob.y) < 26)
                }
            }
            .modifier(spoken)
            .overlay {
                centre(shown, held)
                    // Inside the hours' ticks, where the circle is still this wide at its top line.
                    .frame(width: (ring.inner - 8) * 2 * 0.88)
                    .position(ring.center)
                    .allowsHitTesting(false)
            }
        }
        // A clock runs the same way round in every language.
        .environment(\.layoutDirection, .leftToRight)
    }

    /// From the prayer that is on to the one coming, just outside the ring, filled as far as now: the bar
    /// under the other looks' countdown, bent to the hours it measures.
    @ViewBuilder
    private func progress(_ ring: SkyDialRing) -> some View {
        if let current, let next {
            let from = day.clockAngle(current)
            let whole = Self.onward(day.clockAngle(next) - from)
            let gone = min(Self.onward(day.clockAngle(now) - from), whole)
            let line = StrokeStyle(lineWidth: SkyDialRing.lineWidth, lineCap: .round)
            DialArc(center: ring.center, radius: ring.line, from: from, sweep: whole)
                .stroke(Color.white.opacity(0.24), style: line)
            DialArc(center: ring.center, radius: ring.line, from: from, sweep: gone)
                .stroke(accent, style: line)
        }
    }

    /// The same turn as degrees clockwise, 0 to 360.
    private static func onward(_ degrees: Double) -> Double {
        let folded = degrees.truncatingRemainder(dividingBy: 360)
        return folded < 0 ? folded + 360 : folded
    }

    /// The horizon's own sun and moon: one turns into the other as it crosses the horizon, by the sun's height.
    private var knob: some View {
        let altitude = day.altitude(at: day.date(atClockAngle: day.clockAngle(shown)))
        let presence = min(max((altitude + 4) / 3.5, 0), 1)
        // Never quite on the horizon, where the card's sun turns to its grey underground one.
        let light = SkyLight(marker: .zero, sunriseX: 0, sunsetX: 0, height: min(max(altitude / 50, 0.02), 1), horizon: 0,
                             beforeNoon: false, day: presence, clarity: clarity)
        return ZStack {
            SkyMoonHalo()
                .opacity((1 - presence) * clarity)
            // Whole under the moon until the moon is, or the ring shows through the two of them.
            SkySunDisc(light: light)
                .opacity(min(presence * 4, 1))
            if presence < 1 {
                SkyMoonPicture(date: moonDate, diameter: 20, alwaysFull: true, isOnOpenSky: false)
                    .equatable()
                    .opacity(1 - presence)
            }
        }
    }

    private func turn(_ change: DialTurnSurface.Change) {
        switch change {
        case .began:
            turned = knobAngle
            held = true
            turnedTo(time(at: turned))
        case .turned(let degrees):
            turned += degrees
            turnedTo(time(at: turned))
        case .ended:
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) {
                held = false
                released()
            }
        }
    }

    private func time(at angle: Double) -> Date { SkyDialDay.time(at: angle, on: now) }
}

private struct DialArc: Shape {
    let center: CGPoint
    let radius: CGFloat
    let from: Double
    let sweep: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(center: center, radius: radius, startAngle: .degrees(from - 90), endAngle: .degrees(from + sweep - 90),
                    clockwise: false)
        return path
    }
}

/// The dial's still part: the darker face the countdown is read on, the ring and the light it throws, the
/// hours and the prayers. Equal to itself while the day stands, so the knob turns over it without the ring
/// being drawn again for every step of the finger.
struct SkyDialRing: View, Equatable {
    /// How far the dial reaches from the card's middle, the line of the time gone by included: all of the
    /// card's height but a margin, and no more of its width than leaves the corners their words.
    static func reach(in size: CGSize) -> CGFloat { max(50, min(size.height / 2 - 10, size.width * 0.245)) }

    static let lineWidth: CGFloat = 3

    let day: SunDay
    let size: CGSize
    let reach: CGFloat

    var center: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }
    /// The line of the time gone by, outside the ring.
    var line: CGFloat { reach - Self.lineWidth / 2 }
    var outer: CGFloat { reach - Self.lineWidth - 3.5 }
    private var width: CGFloat { 13 * min(max(reach / 90, 0.8), 1.4) }
    var inner: CGFloat { outer - width }
    var middle: CGFloat { outer - width / 2 }

    static func == (one: SkyDialRing, other: SkyDialRing) -> Bool {
        one.size == other.size && one.reach == other.reach
            && one.day.start == other.day.start && one.day.latitude == other.day.latitude && one.day.longitude == other.day.longitude
            && one.day.markers.map(\.date) == other.day.markers.map(\.date)
    }

    var body: some View {
        Canvas { context, _ in
            func circle(_ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            }
            // The sky's colours, thrown a little way past the ring on both sides.
            context.drawLayer { glow in
                glow.addFilter(.blur(radius: 9))
                glow.opacity = 0.55
                day.drawRing(in: glow, center: center, radius: middle, width: width)
            }
            context.fill(circle(inner), with: .radialGradient(
                Gradient(colors: [.black.opacity(0.46), .black.opacity(0.26)]),
                center: center, startRadius: 0, endRadius: inner))

            day.drawRing(in: context, center: center, radius: middle, width: width)
            // A lit edge, so the ring still has a shape where its night is the night behind it.
            context.stroke(circle(outer), with: .color(.white.opacity(0.28)), lineWidth: 0.75)
            context.stroke(circle(inner), with: .color(.white.opacity(0.22)), lineWidth: 0.75)

            for hour in 0..<24 {
                let isQuarter = hour % 6 == 0
                let at = Double(hour - 12) / 24 * 360
                var tick = Path()
                tick.move(to: dialPoint(center, inner - 3, at))
                tick.addLine(to: dialPoint(center, inner - (isQuarter ? 7 : 5), at))
                context.stroke(tick, with: .color(.white.opacity(isQuarter ? 0.7 : 0.3)),
                               style: StrokeStyle(lineWidth: isQuarter ? 1.5 : 1, lineCap: .round))
            }

            for marker in day.markers {
                let dot = dialPoint(center, middle, day.clockAngle(marker.date))
                let shape = Path(ellipseIn: CGRect(x: dot.x - 3, y: dot.y - 3, width: 6, height: 6))
                context.fill(shape, with: .color(.white))
                context.stroke(shape, with: .color(.black.opacity(0.3)), lineWidth: 0.75)
            }
        }
        .allowsHitTesting(false)
    }
}
#endif
