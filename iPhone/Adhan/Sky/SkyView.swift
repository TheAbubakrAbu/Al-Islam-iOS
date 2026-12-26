#if os(iOS)
import SwiftUI

// MARK: - Solar geometry

/// The sun's height above the horizon over one day, normalized to −1…1.
///
/// Solar elevation is `sin(alt) = sinφ·sinδ + cosφ·cosδ·cos(H)` - an affine function of the cosine of the hour
/// angle. So the normalized curve is simply `cos(2π·(x − solarNoon))`, and the horizon sits at whatever height
/// that curve has at sunrise. Deriving the horizon from the app's *actual* sunrise and Maghrib times (rather
/// than assuming 6am/6pm) is what makes a long June day show more curve above the line than a short December one.
struct SolarCurve {
    /// Fraction of the day at sunrise and at sunset, in 0…1.
    let sunriseFraction: Double
    let sunsetFraction: Double

    var solarNoonFraction: Double { (sunriseFraction + sunsetFraction) / 2 }

    /// Normalized height of the horizon line, in −1…1.
    var horizon: Double { cos(.pi * (sunsetFraction - sunriseFraction)) }

    /// Normalized sun height at a given fraction of the day.
    func height(at fraction: Double) -> Double {
        cos(2 * .pi * (fraction - solarNoonFraction))
    }

    func isDaylight(at fraction: Double) -> Bool {
        fraction >= sunriseFraction && fraction <= sunsetFraction
    }

    /// How much of the marker on the arc is the sun rather than the moon, 0...1: a smoothed version of
    /// `isDaylight` used by whatever has to CHANGE across the horizon (the sun's glow, the moon's
    /// opacity). `isDaylight` stays a hard boolean for anything that only needs to know which side of
    /// the line it is on.
    ///
    /// Ramped on the sun's HEIGHT, not on the fraction of the day: height is what positions the marker,
    /// so tying the fade to it makes the crossing exactly as smooth as the drag that causes it, at any
    /// latitude or season (near the poles a band measured in fractions-of-a-day would be a band of
    /// hours). The band is a fixed slice of the curve's amplitude, which is always 2 (-1...1), so
    /// `bandHalfHeight` means the same thing everywhere.
    func daylightPresence(at fraction: Double) -> Double {
        let bandHalfHeight = 0.06
        let above = height(at: fraction) - horizon
        let t = (above + bandHalfHeight) / (2 * bandHalfHeight)
        let clamped = min(max(t, 0), 1)
        // Smoothstep, so the fade eases in and out of the band rather than starting and stopping
        // abruptly at its edges (which would just move the visible kink instead of removing it).
        return clamped * clamped * (3 - 2 * clamped)
    }

    /// Falls back to a nominal quarter-to-three-quarters day when sunrise and sunset don't bracket a sane
    /// daylight span - no prayer times yet, or a polar day/night where the library returns nothing at all.
    init(sunriseFractionOfWindow s: Double?, sunsetFractionOfWindow e: Double?) {
        if let s, let e, e > s, (0...1).contains(s), (0...1).contains(e) {
            sunriseFraction = s
            sunsetFraction = e
        } else {
            sunriseFraction = 0.25
            sunsetFraction = 0.75
        }
    }
}

/// The 24-hour span the arc draws, centred on the location's solar noon.
///
/// Anchoring on solar noon rather than on device-local midnight is what keeps the arc honest when the device's
/// time zone doesn't match the coordinates it is computing for - someone who just landed and whose phone hasn't
/// switched over, or anyone with automatic time off. Prayer times are absolute instants; midnight is not.
/// Centring on the midpoint of sunrise and sunset makes the sun's peak land at the middle of the card by
/// construction, whatever the zone.
struct SolarWindow {
    let start: Date
    let length: TimeInterval

    var end: Date { start.addingTimeInterval(length) }

    func fraction(of date: Date) -> Double {
        guard length > 0 else { return 0 }
        return min(max(date.timeIntervalSince(start) / length, 0), 1)
    }

    func date(atFraction fraction: Double) -> Date {
        start.addingTimeInterval(min(max(fraction, 0), 1) * length)
    }

    /// `sunrise`/`sunset` are today's real Shurooq and Maghrib. Without them we fall back to the device's
    /// calendar day, which is DST-aware and correct whenever the zone does match the location.
    init(sunrise: Date?, sunset: Date?, fallbackDayStart: Date, fallbackDayLength: TimeInterval) {
        if let sunrise, let sunset, sunset > sunrise, sunset.timeIntervalSince(sunrise) < 86_400 {
            let solarNoon = sunrise.addingTimeInterval(sunset.timeIntervalSince(sunrise) / 2)
            start = solarNoon.addingTimeInterval(-43_200)
            length = 86_400
        } else {
            start = fallbackDayStart
            length = fallbackDayLength
        }
    }
}

/// Where the skyline's ground runs (see `SolarArc.ground`): the horizon's y, and how far under
/// it the night's path dips.
struct SkyGround {
    let y: CGFloat
    let depth: CGFloat
}

/// The sun's path across the card. Drawn as a polyline of the normalized curve, mapped into the band between
/// `topInset` and `bottomInset` so the peak and trough land where the card wants them (see
/// `SkyCard.arcTopInset` for how that band is chosen). With a `ground` the mapping is pinned instead:
/// the horizon crossing sits on the ground's y whatever the season, the day's arc rises from there to
/// the peak at `topInset`, and the night's path dips `depth` under the ground (as far as the day rises,
/// so the line is a full wave: "a real solar graph going all the way down and up"). The seasons then
/// show in how wide the day's arc is (where sunrise and sunset fall), not in how the line rides the band.
private struct SolarArc {
    let curve: SolarCurve
    let topInset: CGFloat
    let bottomInset: CGFloat
    var ground: SkyGround? = nil

    func yPosition(of height: Double, in rect: CGRect) -> CGFloat {
        if let ground {
            let horizon = curve.horizon
            if height >= horizon {
                // 0 at the horizon, 1 at the peak.
                let up = (height - horizon) / max(1 - horizon, 0.0001)
                return ground.y - CGFloat(up) * (ground.y - (rect.minY + topInset))
            }
            // 0 at the horizon, 1 at the trough.
            let down = (horizon - height) / max(horizon + 1, 0.0001)
            return ground.y + CGFloat(down) * ground.depth
        }
        let usable = rect.height - topInset - bottomInset
        return rect.maxY - bottomInset - CGFloat((height + 1) / 2) * usable
    }

    /// The line, as points to join: all of the day, or a part of it.
    func points(in rect: CGRect, over span: ClosedRange<Double> = 0...1) -> [CGPoint] {
        let steps = 96
        return (0...steps).map { i in
            let fraction = span.lowerBound + (span.upperBound - span.lowerBound) * Double(i) / Double(steps)
            return CGPoint(x: rect.minX + CGFloat(fraction) * rect.width, y: yPosition(of: curve.height(at: fraction), in: rect))
        }
    }
}

/// The sky card's two time lines ("Started at", "Starts at"), in `SkyCard.groundSpace`, reported by
/// `SkyPrayerColumn` so the skyline can span them.
struct SkyTimeLineFramesKey: PreferenceKey {
    static let defaultValue: [CGRect] = []
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}

// MARK: - Sky view

/// The Adhan tab's one card: the sun on today's arc, the moon at its true phase, the current and upcoming
/// prayers, and the countdown. Drag the sun to scrub the day - the gradient, the clock and the prayer list
/// below all follow.
///
/// This is the clock; `SkyCard` is the drawing. One minute-granularity tick (five minutes on the
/// reduced tier) re-evaluates the card through `TimelineView`. It used to be a 1 s `Timer.publish`
/// held in a struct `let` (recreated on every init, never disconnected, 60 inits a second during a
/// sun drag) that re-rendered the whole card every second to move the sun 0.004 pt. The card observes
/// Settings, the scrubber and the adhan player itself, so a drag or a prayer boundary still lands at
/// once; the clock only has to cover the sun's creep and the moon's hour.
struct SkyView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.scenePhase) private var scenePhase

    /// True while the sky fills the whole tab (`Settings.skyFillsAdhanTab`): the card then draws no
    /// gradient, stars or frame of its own, since `SkyPageBackground` paints them under every row,
    /// and its arc, columns and countdown float on the page's sky.
    var pageSky: Bool = false
    /// The card's height (`AdhanColumnPlan`, `SkyCard.height`).
    var height: CGFloat = SkyCard.standardHeight
    /// The charts (`DayAndNightView`), a button on the full-screen sky that a tap on the card opens.
    var onOpenDay: (() -> Void)? = nil
    /// The tab's namespace, which the card and its two moons are matched in, so on iOS 18 the full sky
    /// and the moon viewer grow out of what was touched and shrink back into it.
    let zoom: Namespace.ID
    /// True while something the tab raised covers the whole screen: nothing on the card moves then.
    var isCovered = false
    /// Open the sky full screen (`SkyViewer`) and the moon viewer. The tab presents them (`AdhanView`),
    /// not this row: a cover raised from inside a List row was thrown away and built again whenever the
    /// list redid its rows (the app inactive for a moment, a finger pulling at the top edge of the
    /// screen, the first seconds after launch), and the sky's dragged moment and the moon's turn went
    /// with it (2026-12-20).
    let onOpenFullSky: () -> Void
    let onOpenMoon: (MoonViewerRequest) -> Void

    @State private var isOnScreen = false
    /// Restarting the schedule from now on appear and on activation snaps the clock forward after
    /// the card was hidden or the app sat in the background.
    @State private var clockAnchor = Date()

    #if DEBUG
    /// `-fakeAdhanSequence` runs once per launch, however often the row re-appears.
    private static var debugSequenceStarted = false
    #endif

    /// Horizontal row inset, measured off the sections around this card rather than assumed. A grouped row
    /// already carries the list's own 20pt margin, so the card adds nothing; a plain row carries none, and
    /// its neighbours (the location pill, the prayer tiles) sit at 19.33pt. On the wrapper, not the card:
    /// a list trait set inside `TimelineView`'s content would not reach the row.
    private var sideInset: CGFloat { appearance.defaultView ? 0 : 19.33 }

    var body: some View {
        let _ = RenderCounter.hit("SkyView")
        let _ = ChangePrinter.hit(Self.self)
        let interval: TimeInterval = appearance.isReducedTier ? 300 : 60
        TimelineView(.periodic(from: clockAnchor, by: interval)) { context in
            // Still while the app is not in front, and started again with it, which is also what puts the
            // sky's steps back on the clock's seconds after the phone has slept (`SkyBeat`).
            SkyCard(now: Self.effectiveNow(context.date), isOnScreen: isOnScreen && scenePhase == .active, pageSky: pageSky,
                    onOpenDay: onOpenDay, height: height, zoom: zoom, isCovered: isCovered,
                    onOpenFullSky: onOpenFullSky, onOpenMoon: onOpenMoon)
        }
        // The two list themes give a row different built-in margins, so the card has to make up the
        // difference itself. Grouped rows already carry the list's 20pt margin - adding any more is what
        // made this card sit inset from every other section. Plain rows carry almost none, so without this
        // the card bleeds out past the sections above and below it.
        .listRowInsets(EdgeInsets(top: 6, leading: sideInset, bottom: 6, trailing: sideInset))
        #if DEBUG
        .background { if SkyScrubProbe.isEnabled { SkyScrubProbeView() } }
        #endif
        .onAppear {
            isOnScreen = true
            clockAnchor = Date()
            refreshWeather()
            #if DEBUG
            // `-fakeAdhanPlaying <name>`: the footer opens on the stop button, so its cross-fade back
            // to the moon line can be verified headlessly (see `ForegroundAdhanPlayer.debugSetPlaying`).
            let args = ProcessInfo.processInfo.arguments
            if let index = args.firstIndex(of: "-fakeAdhanPlaying"), args.indices.contains(index + 1) {
                ForegroundAdhanPlayer.shared.debugSetPlaying(args[index + 1])
            }
            // `-fakeAdhanPending <name>`: the same for the tap-to-play offer, the third branch.
            if let index = args.firstIndex(of: "-fakeAdhanPending"), args.indices.contains(index + 1) {
                ForegroundAdhanPlayer.shared.debugSetPending(args[index + 1])
            }
            // `-fakeAdhanSequence <name>`: the banner's whole life with the app already running, so
            // each step can be filmed: the offer rises (2 s), a tap on Play turns it into the playing
            // card (5 s), the adhan ends (9 s), and a new one starts straight into playing (11 s).
            if !Self.debugSequenceStarted,
               let index = args.firstIndex(of: "-fakeAdhanSequence"), args.indices.contains(index + 1) {
                Self.debugSequenceStarted = true
                let name = args[index + 1]
                let player = ForegroundAdhanPlayer.shared
                let steps: [(TimeInterval, () -> Void)] = [
                    (2, { player.debugSetPending(name) }),
                    (5, { player.debugSetPending(nil); player.debugSetPlaying(name) }),
                    (9, { player.debugSetPlaying(nil) }),
                    (11, { player.debugSetPlaying(name) }),
                ]
                for (delay, step) in steps {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: step)
                }
            }
            #endif
        }
        .onDisappear { isOnScreen = false }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                clockAnchor = Date()
                refreshWeather()
            }
        }
    }

    /// The sky's weather, asked for when the card comes in front and when the app comes back: at most
    /// one request per half hour (`SkyWeatherStore.refreshIfNeeded`), and none while the switch is off.
    private func refreshWeather() {
        #if HAS_WEATHER
        SkyWeatherStore.shared.refreshIfNeeded()
        #endif
    }

    /// The sun moves 0.24 pt a minute (sub-pixel), so a minute is all the resolution the card can show.
    private static func quantizedToMinute(_ date: Date) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded(.down) * 60)
    }

    /// The moment the card (and the page sky) draws for: the live minute, or `-skyNow`.
    static func effectiveNow(_ date: Date) -> Date {
        #if DEBUG
        if let debugNow { return debugNow }
        #endif
        return quantizedToMinute(date)
    }

    #if DEBUG
    /// "-skyNow HH:mm": the card drawn as if it were that time today (a day scene at night, the moon
    /// at noon), for screenshot runs. The prayer columns and the countdown keep the live clock; the
    /// widget gallery's entry takes the same moment.
    static let debugNow: Date? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-skyNow"), arguments.indices.contains(index + 1) else { return nil }
        let parts = arguments[index + 1].split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return Calendar.current.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: Date())
    }()
    #endif
}

/// Whether VoiceOver is on the sky's arc, and what to do when it leaves. The focus state lives here and
/// not on `SkyCard`: SwiftUI wakes every view that holds an `@AccessibilityFocusState` whenever focus
/// moves anywhere in the app, and a sheet opening or closing on ANOTHER tab moves it. With the state on
/// the card, the whole card's body ran three times for each sheet opened on the Islam tab and six for
/// each one closed (`-renderCounter -printChanges`, 2026-11-25: "SkyCard: _dayPreviewFocused changed").
/// Here that wakes one modifier with nothing to redraw.
private struct DayPreviewFocus: ViewModifier {
    @AccessibilityFocusState private var focused: Bool
    let onLeave: () -> Void

    func body(content: Content) -> some View {
        content
            .accessibilityFocused($focused)
            .onChange(of: focused) { focused in
                if !focused { onLeave() }
            }
    }
}

/// The arc, or the dial, for VoiceOver, which cannot drag: an adjustable element, on which a swipe up or
/// down moves the sun to the next or previous prayer, the same preview a drag gives (the sky, the moon and
/// the list's highlight all follow). "Back to Now", or leaving it, returns to live, the way lifting a
/// finger does.
private struct DayPreviewElement: ViewModifier {
    let value: String
    let step: (AccessibilityAdjustmentDirection) -> Void
    let backToNow: () -> Void
    let openSky: () -> Void
    let openStats: () -> Void
    let onLeave: () -> Void

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("skyDayPreview")
            .accessibilityLabel("Day Preview")
            .accessibilityValue(value)
            .accessibilityHint("Swipe up or down to move the sun to each prayer time.")
            .accessibilityAdjustableAction { direction in step(direction) }
            .accessibilityAction(named: "Back to Now") { backToNow() }
            .accessibilityAction { openSky() }
            .accessibilityAction(named: "Adhan Stats") { openStats() }
            .modifier(DayPreviewFocus(onLeave: onLeave))
    }
}

/// The sky card's drawing, for one moment `now`. See `SkyView`.
struct SkyCard: View {
    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared
    @ObservedObject private var scrubber = DayScrubber.shared
    // Publishes only when the picked DAY changes, so following it costs one re-render per date change.
    @ObservedObject private var selectedDay = SelectedDayPreview.shared
    @ObservedObject private var adhanPlayer = ForegroundAdhanPlayer.shared
    #if HAS_WEATHER
    @ObservedObject private var weatherStore = SkyWeatherStore.shared
    #endif

    /// The live moment, quantized to the minute by `SkyView`.
    let now: Date
    /// False while another tab is selected or the app is not in front; the sky then stands still.
    let isOnScreen: Bool
    /// See `SkyView.pageSky`.
    var pageSky: Bool = false
    /// See `SkyView.onOpenDay`.
    var onOpenDay: (() -> Void)? = nil

    /// The weather sheet (`WeatherDetailSheet`), opened from the chip at the top of the card.
    @State private var weatherSheet = false

    /// Holds the prayer columns, the arc, the moon and the countdown. Trimmed again: the scrubbed-moment
    /// readout used to need clear air above the moon row to float into, which left a dead band between the arc
    /// and the moon. It now floats over the prayer columns at the top of the card instead (see `scrubReadout`),
    /// so that band can go. Trimmed twice on 2026-09-07: first the digits went 30 -> 26 pt (236 -> 224),
    /// then Abu measured the air still left above "TIME LEFT" and it went 224 -> 200. See `arcTopInset`
    /// for why the card's height is the lever that closes that gap.
    ///
    /// The bands under it are measured from this height. A wide window's card is taller (`AdhanColumnPlan`):
    /// the countdown keeps to the bottom edge, so all of the difference goes to the sky over it.
    static let standardHeight: CGFloat = 200
    var height: CGFloat = SkyCard.standardHeight
    /// What a taller card adds above everything pinned to its bottom edge.
    private var extraHeight: CGFloat { height - Self.standardHeight }

    /// The coordinate space `PrayerCountdown` measures its digits in (see `SkyDigitsTopKey`).
    static let groundSpace = "SkyCard.ground"

    /// The arc's vertical band, as insets from the card's top and bottom edges. The card is three bands: the
    /// prayer columns end about 69 pt down, the countdown block is bottom-anchored (a flexible `Spacer`
    /// above it), and the arc lives in between: peak at 68, trough at `height - arcBottomInset`.
    ///
    /// The horizon LINE is not at the trough - it is derived from the day's length (`SolarCurve.horizon`)
    /// and rides up and down the band with the season, which is what makes the air above "TIME LEFT"
    /// vary. With the countdown block occupying about 92 pt of the card's bottom, the gap between the
    /// line and the caption works out to `arcBottomInset + f * band - 92`, where f runs from 0.75 on an
    /// 8-hour winter day to 0.25 on a 16-hour summer one. So the two ways to close that gap are a
    /// shorter card (the block rises) and a shallower band (the line stops swinging so far), and both
    /// were used on 2026-09-07: 224 -> 200 and 62 -> 44 took a measured 31.5 pt gap down to about 16.
    /// A negative padding cannot do this: the flexible spacer above simply absorbs it.
    ///
    /// `arcBottomInset` also sets the floor - the gap at f = 0 is `arcBottomInset - 92` - so it must not
    /// drop much below 89 or the line grazes the caption at Arctic midsummer. Re-derive all three numbers
    /// whenever the columns or the countdown block change height (2026-09-26: "TIME LEFT" went 10 -> 11
    /// pt, the block grew 1.2 pt, and `arcBottomInset` went 88 -> 89 to keep the same air).
    ///
    /// All of that is the PLAIN card's geometry (skyline off). With the skyline on, two different
    /// things are pinned to the countdown, and they are NOT the same line (Abu, 2026-09-21):
    ///
    /// - The solar GRAPH's horizon crossing sits just above the whole countdown block - "TIME LEFT"
    ///   and the digits together (`digitsTop`, measured through `SkyDigitsTopKey`). The day's arc
    ///   always peaks at `arcTopInset`, and the night's path dips as far under that crossing as the
    ///   day rises above it, behind the caption, the digits and the bar (Abu, 2026-09-16: first "at
    ///   the countdown", then, when that pinned the night to a shallow dip, "a real solar graph going
    ///   all the way down and up"; 2026-09-18: the arc went above the text and the countdown
    ///   entirely, so no text is struck through by the graph).
    /// - The GROUND the pyramids and the mosque stand on - the horizon line, the silhouette and the
    ///   ground band - runs BETWEEN "TIME LEFT" and the digits (`groundLineTop`, halfway between
    ///   their ink, measured through `SkyGroundLineKey`): the caption sits in the sky between the
    ///   pyramids and the mosque, and the digits and the bar stand under the ground. Abu, 2026-09-21:
    ///   first "between Time Left and the countdown, just the ground, not the graph", then "put the
    ///   ground level where the countdown progress view is"; 2026-09-22: "bring back the ground
    ///   between time left and the countdown"; 2026-09-25: "in between more in the middle".
    private let arcTopInset: CGFloat = 68
    private let arcBottomInset: CGFloat = 89

    /// The top of the countdown BLOCK ("TIME LEFT" and the digits under it) in the card's coordinate
    /// space, as `PrayerCountdown` reports it; nil until the first layout. The estimate stands in for
    /// that first frame so the graph does not jump: 200 less the bottom padding, the footer line, its
    /// top padding, the bar, the digits, and the caption above them.
    @State private var digitsTop: CGFloat?
    private static let estimatedDigitsTop: CGFloat = 107
    /// The graph's horizon crossing sits this far above the countdown block, in the air over "TIME LEFT".
    private static let groundAir: CGFloat = 4

    /// Where the drawn ground runs: halfway between the ink of the "TIME LEFT" caption and the ink of
    /// the digits under it, as `PrayerCountdown` reports it through `SkyGroundLineKey`; nil until the
    /// first layout. The estimate is the block's top (`estimatedDigitsTop`) plus the caption's line,
    /// the 2 pt under it and the step down to the ink midpoint, so the first frame's ground does not
    /// jump either.
    @State private var groundLineTop: CGFloat?
    private static let estimatedGroundLineTop: CGFloat = 123

    /// The two prayer columns' time lines ("Started at 8:15 PM", "Starts at 5:48 AM") in the card's
    /// coordinate space, as `SkyPrayerColumn` reports them through `SkyTimeLineFramesKey`: the skyline
    /// under each column spans exactly its line (see `SkylineSpans`). Empty until the first layout,
    /// which draws that one frame with the skyline's fractional layout.
    @State private var timeLineFrames: [CGRect] = []

    /// See `SkyView.zoom`: the card and its two moons are the sources the full sky and the moon viewer
    /// grow out of on iOS 18, and shrink back into.
    let zoom: Namespace.ID
    /// See `SkyView.isCovered`.
    var isCovered = false
    /// See `SkyView.onOpenFullSky` and `SkyView.onOpenMoon`.
    let onOpenFullSky: () -> Void
    let onOpenMoon: (MoonViewerRequest) -> Void
    /// Nothing on the card moves while something covers it.
    private var moves: Bool { isOnScreen && !isCovered && !appearance.reduceAnimations }
    // (VoiceOver's focus on the arc is `DayPreviewFocus`'s, not the card's: see it for why.)
    /// The night's trough never dips closer than this to the card's bottom edge.
    private static let troughInset: CGFloat = 8

    /// The strip of sky no words stand in: under the columns' time lines and over "TIME LEFT". The day's
    /// clouds lie along the foot of it and its planes cross the top, so neither is ever behind a word.
    private func openSky(aboveGround ground: CGFloat) -> (clouds: ClosedRange<CGFloat>, planes: ClosedRange<CGFloat>) {
        ((ground - 30)...(ground - 17), (ground - 49)...(ground - 36))
    }

    // MARK: Derived state

    private var fallbackDayStart: Date { Calendar.current.startOfDay(for: now) }

    /// Not always 86,400 - DST transitions make a 23- or 25-hour day, and the arc must still span it.
    private var fallbackDayLength: TimeInterval {
        let calendar = Calendar.current
        guard let next = calendar.date(byAdding: .day, value: 1, to: fallbackDayStart) else { return 86_400 }
        return calendar.startOfDay(for: next).timeIntervalSince(fallbackDayStart)
    }

    /// Always the full six, because the arc needs a real Shurooq and Maghrib to place the horizon.
    private var todaysPrayers: [Prayer] {
        settings.getPrayerTimes(for: now, fullPrayers: true) ?? []
    }

    /// What the *list* is showing - traveling mode combines prayers, and `PrayerList` matches the highlight by
    /// name. Feeding the scrubber the full six would look up "Dhuhr" while the row says "Dhuhr/Asr", and the
    /// highlight would silently vanish for anyone in traveling mode.
    private var highlightTimeline: [Prayer] {
        let displayed = live.prayers?.prayers ?? todaysPrayers
        return settings.prayersIncludingOptional(displayed, for: now)
    }

    /// The mandatory prayers marked as dots on the arc: always the FULL five (Jumuah on Friday), never the
    /// traveling combined pairs - the arc describes the day's real structure, and a traveler still wants to
    /// see where Asr and Isha fall even while the list shows "Dhuhr/Asr" (user rule). Nothing optional.
    private var dotPrayers: [Prayer] {
        todaysPrayers.filter { Settings.adhanEligiblePrayerNames.contains($0.nameTransliteration) }
    }

    /// The moment the whole card is describing: the dragged one, or now.
    private var displayedDate: Date { scrubber.scrubbedDate ?? now }

    private var displayedPrayer: Prayer? {
        scrubber.previewPrayer ?? live.currentPrayer
    }

    // The period this card's sky is painted from - the TRUE, full-set one, never the traveling combined
    // pairs - is `Settings.skyPeriodName(at:)`, shared with the widgets so both skies turn at the same
    // instant. The stars' night fade (`SkyStars.opacity`) is keyed on the same answer. Both are resolved
    // ONCE in `body` and passed down: this card re-renders every second while the clock ticks, and the
    // gradient and the star field used to ask the question separately.

    // MARK: Body

    var body: some View {
        let _ = RenderCounter.hit("SkyCard")
        let _ = ChangePrinter.hit(Self.self)
        // ONE prayer-time resolution per render. `sunrise`/`sunset`/`window`/`curve` used to be computed
        // properties re-derived at every use site (the arc shape, the horizon line, the sun's height,
        // color and fraction) - ~20-30 cached `getPrayerTimes` lookups per second while the clock ticks.
        // The solar geometry is built once here and passed down.
        let prayers = todaysPrayers
        let sunrise = prayers.first { $0.nameTransliteration == "Shurooq" }?.time
        let sunset = prayers.first { $0.nameTransliteration == "Maghrib" }?.time
        let window = SolarWindow(
            sunrise: sunrise,
            sunset: sunset,
            fallbackDayStart: fallbackDayStart,
            fallbackDayLength: fallbackDayLength
        )
        let curve = SolarCurve(
            sunriseFractionOfWindow: sunrise.map(window.fraction(of:)),
            sunsetFractionOfWindow: sunset.map(window.fraction(of:))
        )

        let skyPeriod = settings.skyPeriodName(at: displayedDate)
        // The weather greys the gradient, hides the stars and draws its clouds or rain (SkyWeather.swift);
        // nil (off, stale, or not fetched yet) is the plain sky.
        let weather = freshWeather
        let starOpacity = SkyStars.opacity(forPeriod: skyPeriod) * (weather?.look.starFactor ?? 1)
        let skyColors = settings.skyGradientColors(forPrayer: skyPeriod, weather: weather)
        // What the gradient's retint animates on: the period, and the weather's look with it.
        let tintKey = "\(skyPeriod ?? "")|\(weather?.look.signature ?? "")"
        // The day as a ring, when that is the look chosen and there is a day to draw.
        let dialDay = SkyCountdownStyle.chosen == .dial ? SkyDialDay.current(now: now) : nil

        ZStack {
            if !pageSky {
                SkyGradient.fill(skyColors, ground: dialDay != nil ? 1 : (groundLineTop ?? Self.estimatedGroundLineTop + extraHeight) / height)
                // Re-tint both when the period changes and when the user edits that prayer's colors. The
                // period's change takes a leisurely second so the first paint, and the turn at each prayer,
                // ease between the two gradients instead of snapping (Abu, 2026-09-16: "smoother").
                //
                // But a full second is wrong WHILE DRAGGING (Abu, 2026-09-19): a scrub crosses several
                // prayer boundaries in a second, so each crossing started a 1s retint that the next one
                // interrupted, and the gradient lagged visibly behind the thumb. During a scrub the retint
                // is quick enough to keep up with the finger; released, it goes back to the leisurely turn.
                .animation(.easeInOut(duration: scrubber.isScrubbing ? 0.2 : 1.0), value: tintKey)
                .animation(.easeInOut(duration: 0.25), value: settings.skyGradientsJSON)

                StarFieldView(opacity: starOpacity, moment: displayedDate, paused: !moves)
            }

            // The weather falls here and nowhere else, over the whole-tab sky too: behind the rows it ran
            // through their words (`SkyPageBackground`).
            if let weather, !weather.look.isClear {
                SkyWeatherLayers(look: weather.look, night: starOpacity > 0.4 || !weather.isDaylight,
                                 moves: moves)
                    .transition(.opacity)
            }

            // One look fades into the other under the card's button.
            if let dialDay {
                ZStack {
                    Group {
                        if pageSky { SkyPageCard() } else { Color.black.opacity(0.22) }
                    }
                    .allowsHitTesting(false)

                    dial(dialDay, isNight: SkyStars.opacity(forPeriod: skyPeriod) > 0.4, weather: weather)
                }
                .transition(.opacity)
            } else {
                ZStack {
                    arc(curve: curve, window: window, skyColors: skyColors, clarity: weather?.look.starFactor ?? 1,
                        showsWeather: weather != nil)

                    // Legibility scrim, weighted to the two text bands. A soft gradient rather than a hard seam:
                    // it reads as dusk gathering at the horizon, and it keeps white text readable over whichever
                    // two colors the user picked - a pale midday cyan included. The top band now fades out at 40%
                    // rather than 26%: the columns' "Started at" lines sit at about 30%, just past where it used
                    // to end (2.4:1 on a midday blue). The sun's peak, at 34%, is dimmed by about 7%.
                    Group {
                        if pageSky { SkyPageScrim() } else { Self.scrim }
                    }
                    .allowsHitTesting(false)

                    content
                }
                .transition(.opacity)
            }
        }
        .coordinateSpace(name: Self.groundSpace)
        .onPreferenceChange(SkyDigitsTopKey.self) { top in
            if top != digitsTop { digitsTop = top }
        }
        .onPreferenceChange(SkyGroundLineKey.self) { top in
            if top != groundLineTop { groundLineTop = top }
        }
        .onPreferenceChange(SkyTimeLineFramesKey.self) { frames in
            if frames != timeLineFrames { timeLineFrames = frames }
        }
        // The dial says the moment under the finger in its own middle, and keeps the weather in its corner.
        .overlay(alignment: .top) {
            if dialDay == nil {
                if scrubber.isScrubbing {
                    scrubReadout
                } else if let weather {
                    // On the line of the two eyebrows: 12 above it, and half its own height.
                    weatherPills(weather)
                        .frame(height: 37)
                }
            }
        }
        .animation(.easeInOut(duration: 0.15), value: scrubber.isScrubbing)
        // The card is a fixed 200 pt drawing whose bands were measured at the default text size (see
        // `arcTopInset`), and the skyline spans the columns' time lines. Above that size its text
        // grew into the skyline (the pyramids widen with the "Started at" line and rose into it) and
        // the fixed-height stack squeezed the countdown to about 5 pt at the accessibility sizes, so
        // its text stays at the size it was drawn for, like a widget's. The prayer list right below
        // carries the same times and grows all the way.
        .dynamicTypeSize(...DynamicTypeSize.large)
        .frame(height: height)
        // Everything inside draws light-on-dark, whatever the phone's appearance.
        .environment(\.colorScheme, .dark)
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .moonZoomSource("sky", in: zoom)
        .overlay(
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                // On the page sky the card has no edge of its own: its scrim is the only thing that
                // sets it off, and a hairline around a panel of the same sky looked like a window frame.
                .strokeBorder(Color.primary.opacity(pageSky ? 0 : 0.10), lineWidth: 1)
        )
        // Closing the weather sheet or the moon viewer is a natural break for the review prompt
        // (AppReview.swift): nothing is in progress, and the look around was a pleasant one.
        #if HAS_WEATHER
        .sheet(isPresented: $weatherSheet, onDismiss: { AppReviewManager.shared.notePause() }) { WeatherDetailSheet() }
        #endif
        // The moon and the sky full screen are raised by the tab (`AdhanView`), not here: see
        // `SkyView.onOpenFullSky`.
        #if DEBUG
        // `-openSkyViewer`: the full-screen sky, 1.5 s after the card first shows, for screenshot runs.
        .onAppear {
            guard !Self.debugSkyViewerOpened, ProcessInfo.processInfo.arguments.contains("-openSkyViewer") else { return }
            Self.debugSkyViewerOpened = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { onOpenFullSky() }
        }
        // `-openMoonViewer [footer|arc]`: opens the viewer once, 1.5 s after the card first shows, for
        // screenshot runs (a tap cannot be scripted into a launch).
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            guard !Self.debugMoonViewerOpened, let index = arguments.firstIndex(of: "-openMoonViewer") else { return }
            Self.debugMoonViewerOpened = true
            let source = arguments.indices.contains(index + 1) && !arguments[index + 1].hasPrefix("-") ? arguments[index + 1] : "footer"
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { openMoonViewer(from: source) }
        }
        // `-dayPreviewSteps <n>`: the VoiceOver arc stepped n prayers forward (negative: back), 2 s after
        // the card shows, for screenshot runs (VoiceOver swipes cannot be scripted).
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            guard !Self.debugDayPreviewStepped, let index = arguments.firstIndex(of: "-dayPreviewSteps"),
                  arguments.indices.contains(index + 1), let steps = Int(arguments[index + 1]) else { return }
            Self.debugDayPreviewStepped = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                for _ in 0..<abs(steps) { stepDayPreview(steps > 0 ? .increment : .decrement) }
            }
        }
        #endif
    }

    #if DEBUG
    private static var debugMoonViewerOpened = false
    private static var debugSkyViewerOpened = false
    private static var debugDayPreviewStepped = false
    #endif

    /// Opens the moon viewer for the moment the footer's moon shows when nothing is being dragged:
    /// the browsed day, or now.
    ///
    /// One viewer at a time: a second request while one is up (two taps in one turn, or both moons at
    /// once) is dropped, here and again by the tab, whose own state is the one that is current within
    /// the turn. Each request is a new item, and a new item swapped into the zooming cover
    /// mid-presentation made SwiftUI dismiss it while UIKit was still morphing it out of the moon,
    /// which traps ("Cannot morph from a view that is not in the hierarchy", stress walk seed 35,
    /// 2026-10-13; reproduced by `-stressScript 'tab:adhan;wait:4;double:percent_illuminated'`).
    private func openMoonViewer(from source: String) {
        guard !isCovered else { return }
        settings.hapticFeedback()
        onOpenMoon(MoonViewerRequest(date: selectedDay.date ?? now, isLive: selectedDay.date == nil, source: source))
    }

    /// The List's own cards, which stand over it and under it.
    private static var cornerRadius: CGFloat {
        if #available(iOS 26.0, *) { return 26 } else { return 18 }
    }

    private static let scrim = LinearGradient(
        stops: [
            .init(color: .black.opacity(0.32), location: 0.00),
            .init(color: .black.opacity(0.16), location: 0.26),
            .init(color: .black.opacity(0.00), location: 0.40),
            .init(color: .black.opacity(0.00), location: 0.48),
            .init(color: .black.opacity(0.66), location: 1.00),
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    private func openFullSky() {
        guard !isCovered, !scrubber.isScrubbing else { return }
        settings.hapticFeedback()
        onOpenFullSky()
    }

    /// Everything drawn over the sky: the two prayer columns, the moon and clock, and the countdown.
    private var content: some View {
        VStack(spacing: 0) {
            prayerColumns()

            Spacer(minLength: 0)

            if live.prayers != nil {
                // Equatable-gated: the countdown's real updates come from its own timer state and its own
                // Settings observation, so this card's per-minute re-render has nothing new to tell it.
                // Big and centred over the bar (Abu, 2026-09-04): the card's centrepiece.
                PrayerCountdown(presentation: .skyFooter, isCovered: isCovered)
                    .equatable()
                    .allowsHitTesting(false)
            }

            // The moon on the left, the prayer the countdown runs to on the right; the adhan's stop
            // button takes the whole line while it sounds.
            footer
                .padding(.top, 8)
                // The stop button slides up and fades in as the adhan starts and out as it stops; the
                // `if` swap alone cut straight between the two (Abu, 2026-09-16). Keyed to BOTH adhan
                // states, or the tap-to-play offer would snap in without a transition.
                .animation(.easeInOut(duration: 0.35), value: footerAdhanState)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        // Only the footer's moon and the adhan's stop button take touches; the columns and the
        // countdown are decoration over the drag area (each opts out above), and so is the rest of
        // the footer line, so a drag can still start almost anywhere on the card.
    }

    /// The prayer that is on and the one coming, at the card's top corners. `room` is what a corner has beside
    /// the dial; nil is half the card each.
    private func prayerColumns(room: CGFloat? = nil) -> some View {
        // Two names of one size: "Maghrib/Isha" does not get small beside a full "Fajr".
        let title = UIFont.systemFont(ofSize: 20, weight: .semibold)
        // Measured only where there is a room to fit (2026-12-26): the horizon card gives none, and both
        // names were measured on every pass of the card all the same, each step of a sun drag included.
        let nameSize: CGFloat? = room.flatMap { room -> CGFloat? in
            let widest = [live.currentPrayer, live.nextPrayer].compactMap { $0?.displayName }
                .map { ($0 as NSString).size(withAttributes: [.font: title]).width }.max() ?? 0
            return widest > room ? max(title.pointSize * room / widest, 13).rounded(.down) : nil
        }
        return SkyPrayerColumns(
            current: SkyPrayerColumn(
                title: String(localized: "CURRENT"),
                displayName: live.currentPrayer?.displayName,
                image: live.currentPrayer?.image,
                timeText: live.currentPrayer.map { settings.formatDate($0.time) },
                spokenTime: live.currentPrayer.map { ClockFormat.spoken($0.time) },
                trailing: false,
                room: room,
                nameSize: nameSize
            ),
            upcoming: SkyPrayerColumn(
                title: String(localized: "UPCOMING"),
                displayName: live.nextPrayer?.displayName,
                image: live.nextPrayer?.image,
                timeText: live.nextPrayer.map { settings.formatDate($0.time) },
                spokenTime: live.nextPrayer.map { ClockFormat.spoken($0.time) },
                trailing: true,
                room: room,
                nameSize: nameSize
            )
        )
        .equatable()
        .allowsHitTesting(false)
    }

    /// The header, drawn once with its shadows: they were blurred live, again and again for as long as a
    /// star twinkled. `Equatable` as a whole, because a flattened picture is drawn again whenever the view
    /// that flattens it is evaluated again, and this card is, for every point the sun is dragged.
    private struct SkyPrayerColumns: View, Equatable {
        let current: SkyPrayerColumn
        let upcoming: SkyPrayerColumn

        var body: some View {
            Group {
                if #available(iOS 16.0, *) {
                    ViewThatFits(in: .horizontal) {
                        columns(natural: true)
                        columns(natural: false)
                    }
                } else {
                    columns(natural: false)
                }
            }
            .skyLegibility()
            .flattened()
        }

        /// `natural` is every line at its own size, whenever the card is wide enough for that. A text that may
        /// shrink does so with room to spare: "Dhuhr" stood at 17 pt beside "Asr" at 20, its lines out of step.
        private func columns(natural: Bool) -> some View {
            HStack(alignment: .top, spacing: 8) {
                current.fixedSize(horizontal: natural, vertical: true)
                Spacer(minLength: 0)
                upcoming.fixedSize(horizontal: natural, vertical: true)
            }
        }
    }

    /// One side of the header: the label, the prayer's symbol and name, and when it started or starts.
    /// No Arabic or English subtitle - the prayer list below carries those.
    ///
    /// An Equatable leaf rather than a computed section of `SkyCard`: the card re-runs its body every
    /// minute to move the sun, but a column's strings change only when the prayer rolls over (or the
    /// user edits the time format - which flows through `timeText`, so `==` catches it). Comparing five
    /// values lets SwiftUI skip both columns' subtrees on every tick in between. All inputs are plain
    /// values formatted by the parent - the column itself observes nothing.
    private struct SkyPrayerColumn: View, Equatable {
        let title: String
        let displayName: String?
        let image: String?
        let timeText: String?
        /// The same time for VoiceOver, always with AM or PM.
        let spokenTime: String?
        let trailing: Bool
        /// Beside the dial there is a corner's width and no more: the name has its line to itself, and its
        /// symbol goes to the time, which needs no "Started at" under CURRENT. Nil beside nothing.
        let room: CGFloat?
        /// Both names' size where one of them is too long for a corner.
        let nameSize: CGFloat?

        var body: some View {
            VStack(alignment: trailing ? .trailing : .leading, spacing: 3) {
                // The secondary lines sit on the open sky (see `skyLegibility`): 0.6 and 0.75 white
                // measured 3.2:1 and 2.4:1 on a midday blue. The eyebrow keeps a step down; the time
                // line is 12 pt and needs all the white it can get (its size already ranks it).
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.8))

                if let displayName, let image, let timeText, room != nil {
                    Text(displayName)
                        .font(nameSize.map { .system(size: $0, weight: .semibold) } ?? .title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)

                    HStack(spacing: 4) {
                        Image(systemName: image)
                        Text(timeText)
                            .monospacedDigit()
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                } else if let displayName, let image, let timeText {
                    HStack(spacing: 6) {
                        if trailing { Text(displayName).font(.title3.weight(.semibold)) }
                        Image(systemName: image)
                        if !trailing { Text(displayName).font(.title3.weight(.semibold)) }
                    }
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                    Text(trailing ? String(localized: "Starts at \(timeText)") : String(localized: "Started at \(timeText)"))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        // The skyline under this column spans exactly this line (see `SkylineSpans`).
                        .background(GeometryReader { geo in
                            Color.clear.preference(key: SkyTimeLineFramesKey.self,
                                                   value: [geo.frame(in: .named(SkyCard.groundSpace))])
                        })
                }
            }
            .frame(maxWidth: room, alignment: trailing ? .trailing : .leading)
            // One element per column: "Current prayer, Dhuhr, started at 1:01 PM" (the symbol and
            // the all-caps eyebrow were read as separate items).
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
        }

        private var accessibilityText: String {
            let role = trailing ? String(localized: "Upcoming prayer") : String(localized: "Current prayer")
            guard let displayName, let spokenTime else { return role }
            return trailing ? String(localized: "\(role), \(displayName), starts at \(spokenTime)") : String(localized: "\(role), \(displayName), started at \(spokenTime)")
        }
    }

    /// The card's last line: the moon's phase, and which prayer the countdown runs to. While the adhan
    /// sounds in-app the stop button replaces both.
    ///
    /// BOTH branches carry a transition, and they are deliberately opposite `move` edges so the two
    /// lines cross-fade as one line changing rather than as two things swapping. Only the stop button
    /// had one before (2026-09-16), which is why stopping the adhan looked like the button simply
    /// vanishing (Abu, 2026-09-18): an `if`/`else` swaps both branches in the SAME transaction, so
    /// the un-transitioned moon row snapped in at full opacity on top of the button's fade and hid
    /// it completely. A transition on one side of a swap is never enough.
    @ViewBuilder
    private var footer: some View {
        if footerAdhanState != nil {
            SkyAdhanButton()
                .frame(maxWidth: .infinity)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        } else {
            HStack(spacing: 6) {
                // Tap the moon to see it up close, in 3D (Abu, 2026-09-25). A plain style, so only
                // the moon and its caption take the tap, never the whole list row.
                Button {
                    openMoonViewer(from: "footer")
                } label: {
                    moonRow
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // The glyph and the caption each said the phase; one sentence instead.
                .accessibilityLabel(moonAccessibilityLabel)
                .accessibilityHint("Opens the moon in 3D")

                Spacer(minLength: 8)

                if let next = live.nextPrayer {
                    // No expand symbol after it: beside the look button it read as a second button (Abu,
                    // 2026-12-21). A tap anywhere on the sky still opens it full screen; Tips and the
                    // tutorial say so.
                    SkyCaption(text: PrayerCountdown.untilLabel(for: next), weight: .semibold, opacity: 0.9)
                        .equatable()
                        .allowsHitTesting(false)
                    // The countdown above already says "until Asr".
                    .accessibilityHidden(true)
                }

                SkyCountdownSwitch(style: .horizon)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    /// The moon and its phase. While the sun is being scrubbed the moon follows the drag; otherwise, when
    /// the prayer list is browsing another day, it previews THAT night's phase.
    @ViewBuilder
    private var moonRow: some View {
            // Only the moon and its phase live in the layout - the clock is *not* shown at rest (it just added
            // height for something the status bar already says). While the sun is being scrubbed, the previewed
            // moment floats in as an overlay ABOVE, so the card's height never changes.
            // While the sun is being scrubbed the moon follows the drag; otherwise, when the prayer list
            // is browsing another day, it previews THAT night's phase. Only the moon follows the picked
            // day - the sun, gradient and countdown describe the live moment.
            // Quantized to the hour: the moon's look doesn't change measurably within one, and a stable
            // date lets SwiftUI diff MoonPhaseView out (instead of re-running the ephemeris trig twice
            // per second while the card ticks).
            let moonDate = self.moonDate
            let moonPhase = MoonPhase.on(moonDate)
            HStack(spacing: 6) {
                SkyMoonPicture(date: moonDate, diameter: 18, fades: !scrubber.isScrubbing)
                    .equatable()
                    .moonZoomSource("footer", in: zoom)

                // The name and, after a dot, how lit it actually is - the one thing the phase NAME
                // can't tell you ("Waxing Crescent" spans a fingernail to nearly half). The glyph
                // beside it is drawn from this same number.
                SkyCaption(text: String(localized: "\(moonPhase.name) · \(moonPhase.illuminationPercent)%"), opacity: 0.85)
                    .equatable()
            }
    }

    private var moonAccessibilityLabel: String {
        let phase = MoonPhase.on(moonDate)
        return String(localized: "Moon, \(phase.name), \(phase.illuminationPercent) percent illuminated")
    }

    /// The moment the moon is drawn for (the footer's glyph and, at night, the one on the arc): the
    /// dragged moment, else the browsed day, else now, quantized to the hour (see `moonRow`).
    private var moonDate: Date {
        let reference = scrubber.scrubbedDate ?? selectedDay.date ?? now
        return Date(timeIntervalSinceReferenceDate: (reference.timeIntervalSinceReferenceDate / 3600).rounded(.down) * 3600)
    }

    /// The weather while the switch is on and the reading is fresh (SkyWeatherStore.swift); nil otherwise.
    private var freshWeather: SkyWeather? {
        #if HAS_WEATHER
        return weatherStore.freshWeather
        #else
        return nil
        #endif
    }

    /// The weather on Horizon's top line, a pill for each reading and the temperature's in the middle (Abu,
    /// 2026-12-22, of the one long pill they shared: "looks too chopped maybe just a bunch of pills with the temp
    /// in the middle?"). They come in pairs, one to each side, as many as fit between the two eyebrows. It takes
    /// the scrub readout's place, and yields it while the sun is dragged.
    private func weatherPills(_ weather: SkyWeather) -> some View {
        weatherButton(weather) {
            if #available(iOS 16.0, *) {
                ViewThatFits(in: .horizontal) {
                    ForEach(Array(SkyWeather.rows(of: weather.extras).enumerated()), id: \.offset) { _, row in
                        SkyPillsLayout(leadingClear: Self.clear(of: String(localized: "CURRENT")),
                                       trailingClear: Self.clear(of: String(localized: "UPCOMING"))) {
                            ForEach(row.prefix(row.count / 2)) { extra in weatherPill { weatherExtra(extra) } }
                            weatherPill { temperature(weather) }
                            ForEach(row.suffix(row.count / 2)) { extra in weatherPill { weatherExtra(extra) } }
                        }
                        // As wide as the room, whichever it is: a choice as wide as its own words is made
                        // again in exactly that width, and a third of a point of rounding made it a smaller one.
                        .frame(maxWidth: .infinity)
                    }
                }
            } else {
                weatherPill { temperature(weather) }
            }
        }
    }

    /// A tap opens the reading in full (`WeatherDetailSheet`).
    private func weatherButton<Label: View>(_ weather: SkyWeather, @ViewBuilder label: () -> Label) -> some View {
        Button {
            settings.hapticFeedback()
            weatherSheet = true
        } label: {
            label()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spokenWeather(weather))
        .accessibilityHint("Shows the full weather")
        .transition(.opacity)
    }

    /// The condition's symbol and the temperature: all of the weather in Dial's corner.
    private func temperature(_ weather: SkyWeather) -> some View {
        HStack(spacing: 5) {
            Image(systemName: weather.symbolName)
                .symbolRenderingMode(.hierarchical)
            Text(weather.temperatureText)
                .monospacedDigit()
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.white)
    }

    private func weatherPill<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            // One height, whatever the symbol in it.
            .frame(height: 23)
            .background(Capsule().fill(Color.black.opacity(0.28)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            // A finger's room round it, and no gap between two of them.
            .contentShape(Rectangle().inset(by: -6))
    }

    private func weatherExtra(_ extra: SkyWeather.Extra) -> some View {
        HStack(spacing: 3) {
            if let symbol = extra.symbol {
                Image(systemName: symbol)
                    .font(.caption2.weight(.semibold))
            }
            Text(extra.text)
                .font(.caption.weight(.medium).monospacedDigit())
        }
        .foregroundStyle(.white.opacity(0.9))
    }

    private func spokenWeather(_ weather: SkyWeather) -> String {
        ([String(localized: "Weather, \(weather.conditionText), \(weather.temperatureText)")] + weather.extras.map(\.spoken))
            .joined(separator: ", ")
    }

    /// How far in from the card's side its top line is free, past that side's eyebrow.
    private static func clear(of eyebrow: String) -> CGFloat {
        16 + (eyebrow as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold)]).width + 8
    }

    /// The moment (and prayer) being previewed while the sun is dragged. It rides at the TOP of the card, over
    /// the two prayer columns - they report the *live* prayer, so a scrub would otherwise be mute - rather than
    /// above the moon, which forced the card to hold empty space for it at all times.
    @ViewBuilder
    private var scrubReadout: some View {
        if scrubber.isScrubbing {
            HStack(spacing: 6) {
                if let name = displayedPrayer?.displayName {
                    Text(name)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                }

                Text(settings.formatDate(displayedDate))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white)
            }
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.black.opacity(0.45)))
            .padding(.top, 4)
            .transition(.opacity)
        }
    }




    private func arc(curve: SolarCurve, window: SolarWindow, skyColors: [Color], clarity: Double,
                     showsWeather: Bool) -> some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            let displayedFraction = window.fraction(of: displayedDate)
            let showsScene = settings.showSkyScene
            let sceneStyle = settings.skylineStyle
            // The skyline pins the GRAPH's horizon crossing just above the countdown block - over
            // "TIME LEFT" and the digits both (see `arcTopInset`) - and the night dips as deep as
            // the day climbs, short of the card's bottom edge. The drawn ground is pinned lower,
            // see `groundLineY` below.
            let groundY = (digitsTop ?? Self.estimatedDigitsTop + extraHeight) - Self.groundAir
            let ground = showsScene
                ? SkyGround(y: groundY,
                            // A taller card's day climbs higher; its night keeps the standard card's
                            // depth, or the moon rode down over the footer ("until Fajr").
                            depth: min(groundY - extraHeight - (rect.minY + arcTopInset),
                                       rect.maxY - Self.troughInset - groundY))
                : nil
            let shape = SolarArc(curve: curve, topInset: arcTopInset, bottomInset: arcBottomInset, ground: ground)
            // The GRAPH's horizon: where the arc crosses from day to night, and where the plain
            // card draws its horizon line.
            let horizonY = shape.yPosition(of: curve.horizon, in: rect)
            // The GROUND with the skyline on: the drawn line, the silhouette and the band, between
            // "TIME LEFT" and the digits, below the graph's crossing (see `arcTopInset`). The plain
            // card has no skyline, so its line stays on the graph.
            let groundLineY = showsScene
                ? (groundLineTop ?? Self.estimatedGroundLineTop + extraHeight)
                : horizonY
            let sunHeight = curve.height(at: displayedFraction)
            let sunPoint = CGPoint(
                x: xPosition(forFraction: displayedFraction, in: rect),
                y: shape.yPosition(of: sunHeight, in: rect)
            )
            // How much of the marker is the SUN rather than the moon, 0...1, ramped across a thin band
            // either side of the horizon instead of flipped by `isUp` (Abu, 2026-09-19: dragging the sun
            // down into the night was not smooth). A boolean made the crossing a one-frame event - the
            // sun's glow went radius 12 -> 0 and the moon materialised - and no `.animation` can rescue
            // that, because a drag writes `scrubbedDate` ~60x/second and each write is its own
            // transaction fighting the last. Ramping on the sun's HEIGHT instead means the swap is
            // carried by the same number that moves the marker, so it is as smooth as the drag is.
            let dayPresence = curve.daylightPresence(at: displayedFraction)
            let light = SkyLight(
                marker: sunPoint,
                sunriseX: xPosition(forFraction: curve.sunriseFraction, in: rect),
                sunsetX: xPosition(forFraction: curve.sunsetFraction, in: rect),
                height: sunHeight, horizon: curve.horizon,
                beforeNoon: displayedFraction < curve.solarNoonFraction,
                day: dayPresence, clarity: clarity
            )

            ZStack(alignment: .topLeading) {
                let openSky = openSky(aboveGround: groundLineY)
                // Each structure spans its column's time line: the left-hand line and the
                // right-hand one, whichever column that is (right to left swaps them).
                let lines = timeLineFrames.sorted { $0.minX < $1.minX }
                let spans = lines.count == 2
                    ? SkylineSpans(west: lines[0].minX...lines[0].maxX, east: lines[1].minX...lines[1].maxX)
                    : nil
                let ground = SkyGradient.components(skyColors.last ?? .black)
                let settled = SkylineLight.halfHour(displayedFraction)
                // Fair-weather clouds and planes not on the plain card: its horizon runs right under the
                // columns, which leaves no sky without words in it.
                SkyPanorama(
                    size: geo.size, groundY: groundLineY, light: light,
                    shadow: SkyShadow(fraction: displayedFraction, sunrise: curve.sunriseFraction,
                                      sunset: curve.sunsetFraction, clarity: clarity),
                    lightSource: CGPoint(x: xPosition(forFraction: settled, in: rect),
                                         y: shape.yPosition(of: curve.height(at: settled), in: rect)),
                    moment: displayedDate,
                    // On the whole-tab sky the card's sky is the page behind it, and its ground is the page too,
                    // not the horizon's colour.
                    skyColors: pageSky ? [0.36, 0.56].map { SkyGradient.color(SkyGradient.pageTone(skyColors, at: $0)) } : skyColors,
                    horizonColor: pageSky ? SkyGradient.pageTone(skyColors, at: 0.52) : ground,
                    skyline: showsScene ? SkylinePlan(style: sceneStyle, spans: spans) : nil,
                    clouds: showsScene ? openSky.clouds : nil, planes: showsScene ? openSky.planes : nil,
                    fadesAtSides: pageSky, showsWeather: showsWeather,
                    moves: moves, isScrubbing: scrubber.isScrubbing,
                    adhanPlays: adhanPlayer.isPlaying
                ) {
                    SkyTrack(points: shape.points(in: rect), color: .white.opacity(0.30), width: 1.5, dash: [3, 5])
                        .equatable()

                    // The day so far: the path the sun has already travelled is lit, sunrise to where it
                    // stands. Only by day, so nothing solid ever runs behind the countdown's digits.
                    if dayPresence > 0, displayedFraction > curve.sunriseFraction {
                        SkyTrack(points: shape.points(in: rect, over: curve.sunriseFraction...curve.sunsetFraction),
                                 color: Color(red: 1, green: 0.93, blue: 0.78).opacity(0.90), width: 1.75,
                                 glow: Color(red: 1, green: 0.80, blue: 0.48).opacity(0.22))
                            .equatable()
                            .frame(width: rect.width, height: rect.height)
                            .uncovered(to: sunPoint.x, height: rect.height)
                            .opacity(dayPresence)
                    }

                    // Edge to edge, like the arc it belongs to. Inset by 12 on each side it read as a shorter,
                    // unrelated line floating inside a wider graph.
                    Color.white.opacity(0.45)
                        .frame(width: rect.width, height: 1)
                        .offset(y: groundLineY - 0.5)
                }

                // A dot on the arc for each mandatory prayer (Jumuah and the traveling combined pairs
                // included), so the day's structure is readable off the curve itself - and scrubbing to a
                // dot lines the sun up with that prayer's start. The one reached next wears a ring; after Isha that
                // is Fajr, whose dot stands at the other end.
                let dots = dotPrayers
                let nextDot = (dots.first { $0.time > displayedDate } ?? dots.first)?.nameTransliteration
                ForEach(dots, id: \.nameTransliteration) { prayer in
                    let fraction = window.fraction(of: prayer.time)
                    Circle()
                        .fill(Color.white.opacity(0.9))
                        .frame(width: 5, height: 5)
                        .background {
                            Circle()
                                .fill(Color.white.opacity(0.16))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.75), lineWidth: 1))
                                .frame(width: 13, height: 13)
                                .opacity(prayer.nameTransliteration == nextDot ? 1 : 0)
                                .animation(.easeInOut(duration: 0.2), value: nextDot)
                        }
                        .position(CGPoint(
                            x: xPosition(forFraction: fraction, in: rect),
                            y: shape.yPosition(of: curve.height(at: fraction), in: rect)
                        ))
                }

                // A drop-line to the horizon while dragging, so the sun's height reads as a position.
                if scrubber.isScrubbing {
                    Path { path in
                        path.move(to: sunPoint)
                        path.addLine(to: CGPoint(x: sunPoint.x, y: horizonY))
                    }
                    .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                }

                // Through the night the moon, at its true phase, is the marker on the path: it rides
                // the night's dip of the wave exactly as the sun rides the day's, and follows a drag
                // the same way (Abu, 2026-09-16: on the graph, not parked at the top of the sky). It
                // is drawn OVER the skyline's ground band so it never fades into the ground.
                // Drawn whenever any of the night is showing (`dayPresence < 1`) and faded by the
                // ramp, so through the crossing the sun and the moon are briefly both on the path at
                // partial strength rather than one replacing the other between two frames.
                if showsScene, dayPresence < 1 {
                    SkyMoonHalo()
                        .opacity((1 - dayPresence) * clarity)
                        .position(sunPoint)
                    // A full disc, not the night's true phase: here the moon is the MARKER, the
                    // counterpart of the sun on the day's half of the wave, and a 34% crescent reads
                    // as a sliver of a thing rather than as a position on the path. The footer's
                    // glyph is the one that shows the real phase, and it names it (Abu, 2026-09-16).
                    SkyMoonPicture(date: moonDate, diameter: 20, alwaysFull: true, isOnOpenSky: false)
                        .equatable()
                        .moonZoomSource("arc", in: zoom)
                        .opacity(1 - dayPresence)
                        .position(sunPoint)
                }
            }
            .contentShape(Rectangle())
            // Sideways scrubs the sun; up and down scrolls the tab (`SkyScrubDirection`). It used to be a
            // DragGesture from the first touch, which took every swipe that began on the card, so the
            // tab would not scroll from the countdown (Abu, 2026-12-12).
            .modifier(SkyScrubInput(
                marker: sunPoint,
                onChanged: { location in scrub(toX: location.x, in: rect, window: window) },
                onEnded: { scrubber.end() }
            ))
            // A tap ON the night's moon opens it up close; anywhere else the sky itself, full screen (Abu,
            // 2026-12-15: "does it open it in full screen or something?"; for a day it opened the charts,
            // which are a button on that page now). A tap no longer scrubs at all, so the card stays still
            // under it.
            .simultaneousGesture(
                SpatialTapGesture().onEnded { tap in
                    if let moon = liveMoonPoint(curve: curve, window: window, shape: shape, rect: rect),
                       hypot(tap.location.x - moon.x, tap.location.y - moon.y) < 26 {
                        openMoonViewer(from: "arc")
                    } else {
                        openFullSky()
                    }
                }
            )
            .modifier(dayPreview)
        }
        // The day runs left to right in every language, like the Day and Night charts. Right to left,
        // SwiftUI mirrors `.position` but neither a Path nor a touch: the sun moved away from the finger
        // dragging it in Arabic and Urdu, and a tap on the moon missed it, until 4.6.9.
        .environment(\.layoutDirection, .leftToRight)
    }

    // MARK: The dial

    /// The day as a ring with the countdown inside it (`SkyDial`), and the horizon card's words in the four
    /// corners a circle leaves: the prayer on, the one coming, the moon, and the weather by the button.
    private func dial(_ day: SunDay, isNight: Bool, weather: SkyWeather?) -> some View {
        GeometryReader { geo in
            let reach = SkyDialRing.reach(in: geo.size)
            // The ring's half width at the foot of the name, the column's widest line.
            let across = max(geo.size.height / 2 - 52, 0)
            let room = geo.size.width / 2 - 16 - 6 - (max(reach * reach - across * across, 0)).squareRoot()

            ZStack {
                SkyDial(day: day, now: now, current: live.currentPrayer?.time, next: live.nextPrayer?.time,
                        accent: settings.adhanInk(.now), moonDate: moonDate, clarity: weather?.look.starFactor ?? 1,
                        turnedTo: scrub(to:), released: { scrubber.end() },
                        tapped: { onKnob in
                            // At night the knob is the moon, as the marker on the arc is.
                            if onKnob, isNight { openMoonViewer(from: "footer") } else { openFullSky() }
                        },
                        spoken: dayPreview) { shown, isHeld in
                    dialCentre(shown: shown, isHeld: isHeld, reach: reach)
                }

                VStack(spacing: 0) {
                    prayerColumns(room: max(room, 40))

                    Spacer(minLength: 0)

                    dialFooter(weather)
                        .animation(.easeInOut(duration: 0.35), value: footerAdhanState)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
    }

    /// The dial's bottom corners. While the adhan sounds its button takes the line, as it does under the horizon.
    @ViewBuilder
    private func dialFooter(_ weather: SkyWeather?) -> some View {
        if footerAdhanState != nil {
            SkyAdhanButton()
                .frame(maxWidth: .infinity)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                Button {
                    openMoonViewer(from: "footer")
                } label: {
                    dialMoon
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(moonAccessibilityLabel)
                .accessibilityHint("Opens the moon in 3D")

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 9) {
                    // Over the button, as the moon has two lines in the other corner. The ring leaves a corner a
                    // word wide, so they stand one above the other.
                    if let weather {
                        VStack(alignment: .trailing, spacing: 3) {
                            ForEach(weather.extras.prefix(2)) { weatherExtra($0) }
                        }
                        .fixedSize()
                        .skyLegibility()
                        .accessibilityHidden(true)
                    }

                    HStack(spacing: 8) {
                        if let weather { weatherButton(weather) { weatherPill { temperature(weather) } } }
                        SkyCountdownSwitch(style: .dial)
                    }
                    .frame(height: 18)
                }
            }
            .lineLimit(1)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    /// The moon over the name of its phase, on two lines where the horizon card has one: a corner is narrow.
    private var dialMoon: some View {
        let phase = MoonPhase.on(moonDate)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                SkyMoonPicture(date: moonDate, diameter: 18, fades: !scrubber.isScrubbing)
                    .equatable()
                    .moonZoomSource("footer", in: zoom)
                SkyCaption(text: "\(phase.illuminationPercent)%".localizedDigits, weight: .semibold)
                    .equatable()
            }
            SkyCaption(text: phase.name, opacity: 0.85)
                .equatable()
        }
    }

    /// What is left of the prayer that is on; while the knob is held, the prayer and the time it is on.
    private func dialCentre(shown: Date, isHeld: Bool, reach: CGFloat) -> some View {
        let digits = min(max(26 * reach / 90, 18), 40)
        return ZStack {
            // Kept in place under the readout: it holds the timer that turns the prayers over.
            PrayerCountdown(presentation: .skyDial, digitsSize: digits, isCovered: isCovered)
                .equatable()
                .opacity(isHeld ? 0 : 1)

            if isHeld {
                VStack(spacing: 2) {
                    if let prayer = displayedPrayer {
                        HStack(spacing: 5) {
                            Image(systemName: prayer.image)
                                .font(.footnote.weight(.semibold))
                            Text(prayer.displayName)
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    Text(settings.formatDate(shown))
                        .font(.system(size: digits * 0.92, weight: .bold, design: .rounded).monospacedDigit())
                }
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            }
        }
        .animation(nil, value: isHeld)
        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    /// The arc in words: the previewed prayer and its time, or now and the prayer in effect.
    private var dayPreviewValue: String {
        if let date = scrubber.scrubbedDate {
            return [scrubber.previewPrayer?.displayName, ClockFormat.spoken(date)]
                .compactMap { $0 }.joined(separator: ", ")
        }
        return [String(localized: "Now"), ClockFormat.spoken(now), live.currentPrayer?.displayName]
            .compactMap { $0 }.joined(separator: ", ")
    }

    private var dayPreview: DayPreviewElement {
        DayPreviewElement(value: dayPreviewValue, step: stepDayPreview, backToNow: { scrubber.end() },
                          openSky: openFullSky, openStats: { onOpenDay?() },
                          onLeave: { if scrubber.isScrubbing { scrubber.end() } })
    }

    /// One VoiceOver swipe on the arc: the sun to the next (or previous) prayer time today. The stops are
    /// the list's own prayers (`highlightTimeline`), so the row highlight moves exactly as for a drag.
    private func stepDayPreview(_ direction: AccessibilityAdjustmentDirection) {
        let calendar = Calendar.current
        let stops = highlightTimeline.map(\.time)
            .filter { calendar.isDate($0, inSameDayAs: now) }
            .sorted()
        let reference = scrubber.scrubbedDate ?? now
        let target: Date?
        switch direction {
        case .increment: target = stops.first { $0 > reference }
        case .decrement: target = stops.last { $0 < reference }
        @unknown default: target = nil
        }
        guard let target else { return }
        if !scrubber.isScrubbing { scrubber.begin(timeline: highlightTimeline) }
        settings.hapticFeedback()
        scrubber.scrub(to: target)
    }

    /// Where the night's moon marker sits for the LIVE moment, or nil while the sun is the marker (or
    /// the skyline, and with it the moon, is off). A tap there opens the moon viewer.
    private func liveMoonPoint(curve: SolarCurve, window: SolarWindow, shape: SolarArc, rect: CGRect) -> CGPoint? {
        let fraction = window.fraction(of: now)
        guard settings.showSkyScene, curve.daylightPresence(at: fraction) < 0.5 else { return nil }
        return CGPoint(x: xPosition(forFraction: fraction, in: rect),
                       y: shape.yPosition(of: curve.height(at: fraction), in: rect))
    }

    /// What the footer is showing, as one value, so the swap animates for either adhan branch. The
    /// banner keys on the same value.
    private var footerAdhanState: String? { adhanPlayer.bannerKey }

    // MARK: Interaction

    /// One step of a scrub: the sun to the moment under the finger's x.
    private func scrub(toX x: CGFloat, in rect: CGRect, window: SolarWindow) {
        scrub(to: window.date(atFraction: fractionOf(x: x, in: rect)))
    }

    private func scrub(to date: Date) {
        if !scrubber.isScrubbing {
            settings.hapticFeedback()
            scrubber.begin(timeline: highlightTimeline)
            #if DEBUG
            SkyScrubProbe.shared.noteScrub()
            #endif
        }
        let before = scrubber.previewPrayer?.nameTransliteration
        scrubber.scrub(to: date)
        // A tick under the finger as the sun crosses into each prayer's time.
        if let before, before != scrubber.previewPrayer?.nameTransliteration { settings.hapticFeedback() }
    }

    private func fractionOf(x: CGFloat, in rect: CGRect) -> Double {
        guard rect.width > 0 else { return 0 }
        return min(max(Double(x / rect.width), 0), 1)
    }

    private func xPosition(forFraction fraction: Double, in rect: CGRect) -> CGFloat {
        rect.minX + CGFloat(fraction) * rect.width
    }
}

/// A line of small white text on the open sky, drawn once with the shadows it is read by (`flattened`).
struct SkyCaption: View, Equatable {
    let text: String
    var font: Font.TextStyle = .caption2
    var weight: Font.Weight = .regular
    var opacity: Double = 1

    var body: some View {
        Text(text)
            .foregroundStyle(.white.opacity(opacity))
            .font(.system(font).weight(weight))
            .skyLegibility()
            .flattened()
    }
}

/// The moon at its phase, drawn again only when a percent more or less of it is lit.
struct SkyMoonPicture: View, Equatable {
    let date: Date
    let diameter: CGFloat
    var alwaysFull = false
    /// Beside a caption, with the caption's shadows.
    var isOnOpenSky = true
    /// A new phase eases in. Off while the sky is dragged: every frame of it is a new picture, and one
    /// phase would follow the other with no end to the easing.
    var fades = false

    static func == (a: SkyMoonPicture, b: SkyMoonPicture) -> Bool {
        guard a.diameter == b.diameter, a.alwaysFull == b.alwaysFull, a.isOnOpenSky == b.isOnOpenSky else { return false }
        if a.date == b.date || a.alwaysFull { return true }
        let one = MoonPhase.on(a.date), other = MoonPhase.on(b.date)
        return one.illuminationPercent == other.illuminationPercent && one.isWaxing == other.isWaxing && one.name == other.name
    }

    var body: some View {
        let moon = MoonPhaseView(date: date, diameter: diameter, alwaysFull: alwaysFull, fades: fades)
        if isOnOpenSky {
            moon.skyLegibility().flattened(bleed: 14)
        } else {
            moon.flattened(bleed: 16)
        }
    }
}

/// The adhan's stop button while it sounds in the app, the button that plays one the app chose not to
/// start by itself, or nothing. On the sky card's last line and at the foot of the full-screen sky.
struct SkyAdhanButton: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanPlayer = ForegroundAdhanPlayer.shared

    var body: some View {
        if let playing = adhanPlayer.playingPrayerName {
            // Shown only while the adhan is actually sounding in-app. The full recording runs for minutes,
            // so there has to be a way to stop it without force-quitting.
            capsule(Text("\(playing.prayerDisplay) adhan · Tap to stop"), systemImage: "speaker.wave.2.fill") {
                adhanPlayer.stopAdhan()
            }
        } else if let pending = adhanPlayer.pendingPrayerName {
            // Offered, for five minutes from the prayer's time, in place of an adhan the app chose not to
            // start by itself: the phone is in Silent Mode (and "Play In-App Adhan in Silent Mode" is off),
            // or "Play Automatically" is off (Abu, 2026-10-19). A tap always sounds it, through Silent
            // Mode, and the button goes away once it does. The banner carries the same button, for the
            // other tabs.
            capsule(Text("Play \(pending.prayerDisplay) adhan"), systemImage: "play.circle.fill") {
                adhanPlayer.playOfferedAdhan()
            }
            .accessibilityHint("Plays the adhan, even in Silent Mode")
        }
    }

    private func capsule(_ title: Text, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                title
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.vertical, 7)
            .padding(.horizontal, 12)
            .background(Capsule().fill(.ultraThinMaterial))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Scrub or scroll

/// Whether a touch on the sky card is a scrub or a scroll, judged from its first few points of travel
/// (Abu, 2026-12-12: swiping up and down on the countdown moved the sun instead of the tab; 2026-12-19:
/// the scroll "may be too strong, we have to think about this smartly so users can still easily change
/// the moon/sun").
///
/// The card sits in the Adhan tab's scrolling list, so a swipe that starts on it is often someone
/// scrolling past. What tells the two apart is how far from level the swipe is AND whether the finger
/// meant the sun:
/// - Anywhere on the card, up to 45 degrees from level moves the sun at once, and 60 or more scrolls at
///   once. In between the finger is watched for a few points more, because a thumb swings in an arc: a
///   sideways stroke of the thumb often starts out at 50 degrees and levels off.
/// - A finger that HOLDS the sun or the moon (it came down on it, or rested on the card before it moved)
///   is there to move it: only a swipe close to straight up or down still scrolls.
///
/// From 2026-12-12 to 12-19 it was one line at 35 degrees, judged at 8 points: many sideways strokes of a
/// thumb scrolled the tab. Once a scrub has begun it stays a scrub to the end, however the finger wanders,
/// since only its x moves the sun; the full-screen sky, which has nothing to scroll, takes every direction
/// (`SkyViewerDrag`).
enum SkyScrubDirection {
    /// How far the finger travels, in points, before its direction is judged. Under the list's own
    /// pan threshold, so a scroll is let go before the list would have begun one.
    static let decisionDistance: CGFloat = 8
    /// How far a swipe between the two angles is followed before it is called by `Angles.leaning`.
    static let patience: CGFloat = 16
    /// How near the sun or the moon a finger comes down to be holding it, and how long a finger rests on
    /// the card before it moves to be holding it from anywhere.
    static let reach: CGFloat = 36
    static let rest: TimeInterval = 0.2

    /// Degrees from level.
    struct Angles {
        /// Up to here it scrubs at once.
        let scrubs: Double
        /// From here it scrolls at once.
        let scrolls: Double
        /// Between them, once `patience` runs out: up to here it scrubs.
        let leaning: Double

        static let free = Angles(scrubs: 45, scrolls: 60, leaning: 52)
        static let holding = Angles(scrubs: 60, scrolls: 75, leaning: 68)
    }

    /// Nil while it is too soon to say; then true for a scrub, false for a scroll.
    static func verdict(dx: CGFloat, dy: CGFloat, isHolding: Bool = false) -> Bool? {
        let travel = hypot(dx, dy)
        guard travel >= decisionDistance else { return nil }
        let angles = isHolding ? Angles.holding : .free
        let slant = Double(atan2(abs(dy), abs(dx))) * 180 / .pi
        if slant <= angles.scrubs { return true }
        if slant >= angles.scrolls { return false }
        return travel < patience ? nil : slant <= angles.leaning
    }

    static func isOnMarker(_ point: CGPoint, marker: CGPoint) -> Bool {
        hypot(point.x - marker.x, point.y - marker.y) <= reach
    }
}

/// The sky card's scrub input: `SkyScrubDirection` decides, and only a scrub reaches the sky.
struct SkyScrubInput: ViewModifier {
    /// Where the sun or the moon stands.
    let marker: CGPoint
    let onChanged: (CGPoint) -> Void
    let onEnded: () -> Void

    /// The fallback drag's verdict for the touch now down (iOS 16 and 17).
    @State private var fallbackVerdict: Bool?

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            // A UIKit recognizer, because only UIKit lets a gesture FAIL early: a vertical swipe makes
            // it give up before the list's pan begins, so the list scrolls as if the card were not
            // there. A SwiftUI DragGesture has no way to decline a touch once it is watching it.
            content.gesture(SkyScrubGesture(marker: marker, onChanged: onChanged, onEnded: onEnded))
        } else {
            // Before iOS 18 a SwiftUI gesture cannot host a UIKit recognizer. The drag waits for the
            // same distance and then ignores a vertical swipe, so at least the sun never moves for one.
            content.gesture(
                DragGesture(minimumDistance: SkyScrubDirection.decisionDistance)
                    .onChanged { value in
                        if fallbackVerdict == nil {
                            fallbackVerdict = SkyScrubDirection.verdict(
                                dx: value.translation.width, dy: value.translation.height,
                                isHolding: SkyScrubDirection.isOnMarker(value.startLocation, marker: marker))
                        }
                        if fallbackVerdict == true { onChanged(value.location) }
                    }
                    .onEnded { _ in
                        if fallbackVerdict == true { onEnded() }
                        fallbackVerdict = nil
                    }
            )
        }
    }
}

@available(iOS 18.0, *)
private struct SkyScrubGesture: UIGestureRecognizerRepresentable {
    let marker: CGPoint
    let onChanged: (CGPoint) -> Void
    let onEnded: () -> Void

    func makeUIGestureRecognizer(context: Context) -> SkyScrubRecognizer {
        let recognizer = SkyScrubRecognizer()
        watchMarker(recognizer, context)
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: SkyScrubRecognizer, context: Context) {
        watchMarker(recognizer, context)
    }

    private func watchMarker(_ recognizer: SkyScrubRecognizer, _ context: Context) {
        let marker = marker, converter = context.converter
        recognizer.isOnMarker = { SkyScrubDirection.isOnMarker(converter.convert(globalPoint: $0), marker: marker) }
    }

    func handleUIGestureRecognizerAction(_ recognizer: SkyScrubRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            onChanged(context.converter.localLocation)
        case .ended, .cancelled:
            onEnded()
        default:
            break
        }
    }
}

/// One finger, judged by `SkyScrubDirection`: it begins on a sideways movement and fails on anything
/// steeper, which hands the touch to the list's scrolling.
private final class SkyScrubRecognizer: UIGestureRecognizer {
    /// Whether a touch there, in the window, is on the sun or the moon.
    var isOnMarker: (CGPoint) -> Bool = { _ in false }

    private var start: CGPoint?
    private var startedAt: TimeInterval = 0
    private var isHolding = false
    /// Whether it has left where it came down, so the rest before it is over.
    private var hasMoved = false

    private var isActive: Bool { state == .began || state == .changed }

    /// The list does not scroll while this is still making up its mind: a swipe between the two angles is
    /// watched for longer than the list waits. It answers within `patience`, and nothing else on the touch
    /// waits for it.
    override func shouldBeRequiredToFail(by other: UIGestureRecognizer) -> Bool {
        other is UIPanGestureRecognizer && other.view is UIScrollView
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        guard start == nil else {
            // A second finger joining a scrub is not part of it.
            touches.forEach { ignore($0, for: event) }
            return
        }
        guard touches.count == 1, let touch = touches.first else {
            state = .failed
            return
        }
        let point = touch.location(in: nil)
        start = point
        startedAt = touch.timestamp
        isHolding = isOnMarker(point)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)
        guard let start, let touch = touches.first else { return }
        if isActive {
            state = .changed
            return
        }
        guard state == .possible else { return }
        let point = touch.location(in: nil)
        let dx = point.x - start.x, dy = point.y - start.y
        // A resting finger still trembles by a point or two.
        if !hasMoved, hypot(dx, dy) > 3 {
            hasMoved = true
            if touch.timestamp - startedAt >= SkyScrubDirection.rest { isHolding = true }
        }
        switch SkyScrubDirection.verdict(dx: dx, dy: dy, isHolding: isHolding) {
        case .some(true): state = .began
        case .some(false): state = .failed
        case .none: break
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesEnded(touches, with: event)
        state = isActive ? .ended : .failed
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        state = isActive ? .cancelled : .failed
    }

    override func reset() {
        super.reset()
        start = nil
        isHolding = false
        hasMoved = false
    }
}

/// The weather's pills: the middle one on the card's own middle, over the noon sun, and as many to one side of it
/// as to the other. It asks for the width in which both sides clear their eyebrow, so `ViewThatFits` turns down a
/// row that would run into one. Laid out for the card's whole width.
@available(iOS 16.0, *)
private struct SkyPillsLayout: Layout {
    let leadingClear: CGFloat
    let trailingClear: CGFloat
    private let spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        guard !sizes.isEmpty else { return .zero }
        let middle = sizes.count / 2
        func side(_ pills: ArraySlice<CGSize>) -> CGFloat { pills.reduce(0) { $0 + $1.width + spacing } }
        let reach = max(side(sizes[..<middle]) + leadingClear, side(sizes[(middle + 1)...]) + trailingClear)
        return CGSize(width: sizes[middle].width + 2 * reach, height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        guard !widths.isEmpty else { return }
        let middle = widths.count / 2
        var x = bounds.midX - widths[middle] / 2 - widths[..<middle].reduce(0) { $0 + $1 + spacing }
        for (pill, width) in zip(subviews, widths) {
            pill.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: .unspecified)
            x += width + spacing
        }
    }
}

/// The countdown card's shade on the whole-tab sky: gone in the middle, where its own piece of sky is, and
/// gathering to the other cards' colour behind the words at the top and the foot.
private struct SkyPageScrim: View {
    @ObservedObject private var tone = SkyPageTone.shared

    var body: some View {
        LinearGradient(stops: [
            .init(color: tone.deep.opacity(0.58), location: 0),
            .init(color: tone.deep.opacity(0.36), location: 0.26),
            .init(color: tone.deep.opacity(0), location: 0.42),
            .init(color: tone.deep.opacity(0), location: 0.48),
            .init(color: tone.deep.opacity(0.86), location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .animation(.easeInOut(duration: 1), value: tone.deep)
    }
}

#if DEBUG
/// "-skyScrubProbe": how many scrubs the sky card has begun, on an invisible accessibility element,
/// for `SkyScrubSwipeTests`. A scrub leaves nothing behind once the finger lifts (the sun goes back
/// to now), so a UI test that swipes across the card has no other way to tell whether the card took
/// the swipe or let the tab scroll.
@MainActor
final class SkyScrubProbe: ObservableObject {
    static let shared = SkyScrubProbe()
    nonisolated static let isEnabled = ProcessInfo.processInfo.arguments.contains("-skyScrubProbe")
    @Published fileprivate(set) var scrubs = 0

    fileprivate func noteScrub() {
        guard Self.isEnabled else { return }
        scrubs += 1
    }
}

private struct SkyScrubProbeView: View {
    @ObservedObject private var probe = SkyScrubProbe.shared

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .accessibilityElement()
            .accessibilityIdentifier("skyScrubProbe")
            .accessibilityLabel("sky scrub probe")
            .accessibilityValue("scrubs=\(probe.scrubs)")
            .allowsHitTesting(false)
    }
}
#endif
#endif
