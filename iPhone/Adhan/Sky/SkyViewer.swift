// The sky, full screen (Abu, 2026-12-15: "does it open it in full screen or something?", then "make it in
// full screen too"). A tap on the Adhan tab's sky card opens it, growing out of the card on iOS 18.
//
// It is the card's own sky (`SkyPanorama`) at the size of the phone, on a path that uses the room: the sun
// crosses from one side to the other over the day, and the moon does the same over the night, with the
// prayers as dots on the way. A finger dragged anywhere on the screen, in any direction, moves them
// (`SkyViewerDrag`), and unlike the card they stay where they are left, until "Back to Now". A tap on the
// sky closes it, like every full-screen picture in the app; the charts are one tap away (`DayAndNightView`).
//
// Nothing here has a clock of its own beyond the minute, and a drag only moves pictures that are already
// made (SkyPanorama.swift).
#if os(iOS)
import SwiftUI

// MARK: - The days it can be dragged through

/// The days and nights round a moment, with their prayers.
struct SkyAlmanac: Equatable {
    struct Day: Equatable {
        let sunrise: Date
        let sunset: Date
        var length: TimeInterval { sunset.timeIntervalSince(sunrise) }
        var noon: Date { sunrise.addingTimeInterval(length / 2) }
    }

    struct Stop: Equatable {
        let key: String
        let name: String
        let image: String
        let time: Date
        /// A dot on the path. The optional times (Duha, Islamic Midnight) are only named as the sun passes.
        let isOnPath: Bool
    }

    /// Both ascending.
    let days: [Day]
    let stops: [Stop]

    /// The sky's whole cycle at `moment`: the day nearest to it, and the night nearest to it.
    func place(of moment: Date) -> SkyPlace {
        let index = days.indices.min { abs(days[$0].noon.timeIntervalSince(moment)) < abs(days[$1].noon.timeIntervalSince(moment)) } ?? 0
        let day = days[index]
        let after = moment >= day.noon
        let wholeDay: TimeInterval = 86_400
        let start = after ? day.sunset : (index > 0 ? days[index - 1].sunset : day.sunset.addingTimeInterval(-wholeDay))
        let end = after ? (index + 1 < days.count ? days[index + 1].sunrise : day.sunrise.addingTimeInterval(wholeDay)) : day.sunrise
        return SkyPlace(moment: moment, day: day, nightStart: start, nightEnd: max(end, start.addingTimeInterval(600)))
    }

    func stops(from start: Date, to end: Date) -> [Stop] {
        // A second's grace: sunrise and sunset are stops themselves.
        stops.filter { $0.isOnPath && $0.time >= start.addingTimeInterval(-1) && $0.time <= end.addingTimeInterval(1) }
    }

    /// The prayer whose time it is at `moment`.
    func stop(at moment: Date) -> Stop? { stops.last { $0.time <= moment } }
    func stop(after moment: Date) -> Stop? { stops.first { $0.time > moment } }
    func stop(before moment: Date) -> Stop? { stops.last { $0.time < moment } }
}

extension SkyAlmanac {
    /// Two days either way, which leaves a whole day to drag through on each side of now.
    init(around now: Date, settings: Settings) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var days: [Day] = [], stops: [Stop] = []
        for offset in -2...2 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let prayers = settings.getPrayerTimes(for: date, fullPrayers: true) ?? []
            let sunrise = prayers.first { $0.nameTransliteration == "Shurooq" }?.time
            let sunset = prayers.first { $0.nameTransliteration == "Maghrib" }?.time
            if let sunrise, let sunset, sunset > sunrise, sunset.timeIntervalSince(sunrise) < 86_400 {
                days.append(Day(sunrise: sunrise, sunset: sunset))
            } else {
                // No times to go by: the card's own nominal day (`SolarCurve`).
                days.append(Day(sunrise: date.addingTimeInterval(21_600), sunset: date.addingTimeInterval(64_800)))
            }
            let onPath = Set(prayers.map(\.nameTransliteration))
            stops += settings.prayersIncludingOptional(prayers, for: date).map {
                Stop(key: $0.nameTransliteration, name: $0.displayName, image: $0.image, time: $0.time,
                     isOnPath: onPath.contains($0.nameTransliteration))
            }
        }
        self.init(days: days.sorted { $0.sunrise < $1.sunrise }, stops: stops.sorted { $0.time < $1.time })
    }
}

/// Where the sun and the moon are at one moment.
struct SkyPlace: Equatable {
    let moment: Date
    let day: SkyAlmanac.Day
    let nightStart: Date
    let nightEnd: Date

    var isDay: Bool { moment >= day.sunrise && moment < day.sunset }
    var nightLength: TimeInterval { nightEnd.timeIntervalSince(nightStart) }
    /// How far along its path each is: 0 as it rises, 1 as it sets, and past either while it is down.
    var sun: Double { moment.timeIntervalSince(day.sunrise) / day.length }
    var moon: Double { moment.timeIntervalSince(nightStart) / nightLength }

    /// The same moment on the card's 24-hour wave, which its light and shadows are worked out from.
    var curve: SolarCurve {
        let half = min(max(day.length / 86_400, 0.01), 0.99) / 2
        return SolarCurve(sunriseFractionOfWindow: 0.5 - half, sunsetFractionOfWindow: 0.5 + half)
    }
    var fraction: Double { min(max(0.5 + moment.timeIntervalSince(day.noon) / 86_400, 0), 1) }
}

// MARK: - The path

/// A path across the whole sky: up out of the ground at one side, down into it at the other.
struct SkyArch: Equatable {
    let left: CGFloat
    let right: CGFloat
    /// The ground, and the top of the path.
    let foot: CGFloat
    let peak: CGFloat
    /// How much of 24 hours it takes to cross, which is what gives the real sun's path its shape: a short
    /// day's is a plain arch, a long one's climbs steeply and lies flatter on top.
    let share: Double

    /// 0 on the ground, 1 at the top, below 0 while it is down.
    func rise(_ t: Double) -> Double {
        let edge = cos(.pi * share)
        // At its lowest half a day from its highest, and no further: it would be coming up again.
        return (cos(2 * .pi * min(abs(share * (t - 0.5)), 0.5)) - edge) / max(1 - edge, 0.0001)
    }

    func point(_ t: Double) -> CGPoint {
        CGPoint(x: left + CGFloat(t) * (right - left), y: foot - CGFloat(rise(t)) * (foot - peak))
    }

    /// How far along the path, as a part of it, a finger that moved by `move` (points, y down) takes a
    /// marker standing at `t`. `way` is the way the finger has been going: one sample is a point or two,
    /// too short to have a direction.
    ///
    /// Sideways the marker keeps up with the finger. Up lifts it toward the top of its path and down lowers
    /// it toward the ground, along the path like a bead on a wire. In between, a share of each, so a finger
    /// that follows the path has the marker under it all the way. Up and down stop at the top and at the
    /// ground; only sideways takes it under, and the other half of the day up.
    func travel(from t: Double, by move: CGVector, way: CGVector) -> Double {
        let across = Double(right - left), climb = Double(foot - peak)
        guard across > 0, climb > 0 else { return 0 }
        let length = way.dx * way.dx + way.dy * way.dy
        let upright = length > 0 ? Double(way.dy * way.dy / length) : 0
        let sideways = (1 - upright) * Double(move.dx) / across
        let up = -Double(move.dy)
        guard upright > 0, up != 0, t >= 0, t <= 1 else { return sideways }

        // Points up for each point across, where the marker stands. Near the top the path is all but level
        // and a bead would not move, so it goes as if on a gentle slope: the evening's, at the very top.
        let step = 0.002
        let slope = (rise(t + step) - rise(t - step)) / (2 * step) * climb / across
        let gentlest = 0.35
        let m = t < 0.5 ? max(slope, gentlest) : min(slope, -gentlest)
        let bead = (Double(move.dx) + m * up) / (1 + m * m) / across
        // To the top at most on the way up, and not quite to the ground (a minute of it, or so) down.
        let ground = 0.001
        let side = t < 0.5 ? (ground...0.5) : (0.5...(1 - ground))
        let limits = min(side.lowerBound, t)...max(side.upperBound, t)
        let upDown = min(max(t + upright * bead, limits.lowerBound), limits.upperBound) - t
        return sideways + upDown
    }

    /// The path as points to join, measured from `top` down.
    func track(from top: CGFloat) -> [CGPoint] {
        (0...72).map { step in
            let point = point(Double(step) / 72)
            return CGPoint(x: point.x, y: point.y - top)
        }
    }

    /// How far from its middle the path is at `y`, to either side.
    func halfWidth(at y: CGFloat) -> CGFloat {
        let edge = cos(.pi * share), risen = min(max(Double((foot - y) / max(foot - peak, 1)), 0), 1)
        return CGFloat(acos(min(max(risen * (1 - edge) + edge, -1), 1)) / (2 * .pi * share)) * (right - left)
    }

    /// The highest place on the path's middle for words that can be set in any of `sizes`, the first that fits: between
    /// its two sides, over `land`, and clear of `others`. Nil when there is none.
    func room(for sizes: [CGSize], over land: CGFloat, clearOf others: [CGRect]) -> CGRect? {
        for size in sizes {
            for y in stride(from: peak, through: land - size.height, by: 2) {
                let place = CGRect(x: (left + right - size.width) / 2, y: y, width: size.width, height: size.height)
                let clear = place.insetBy(dx: -10, dy: -5)
                if halfWidth(at: clear.minY) >= clear.width / 2, !others.contains(where: clear.intersects) { return place }
            }
        }
        return nil
    }
}

/// Where everything goes on a screen of a given size.
struct SkyViewerLayout: Equatable {
    let size: CGSize
    /// 1 on an iPhone held upright.
    let scale: CGFloat
    let isWide: Bool
    let groundY: CGFloat
    let peakY: CGFloat

    init(size: CGSize, safeTop: CGFloat) {
        self.size = size
        isWide = size.width > size.height * 1.1
        scale = min(size.width, size.height * 0.55) / 402
        groundY = (size.height * (isWide ? 0.66 : 0.70)).rounded()
        // Clear of the words at the top, with the sun's own ring around it.
        let words = isWide ? safeTop + 50 : safeTop + 158
        peakY = min((words + 62 * max(min(scale, 1.4), 0.6)).rounded(), groundY - 60)
    }

    func arch(lasting length: TimeInterval) -> SkyArch {
        let margin = max(size.width * 0.075, 26)
        return SkyArch(left: margin, right: size.width - margin, foot: groundY, peak: peakY, share: min(max(length / 86_400, 0.02), 0.98))
    }

    /// The pyramids under the sunrise and the mosque under the sunset, as on the card.
    var spans: SkylineSpans {
        let half = 87 * scale, middle = size.width / 2, clearance = 12 * scale
        let west = max(min(size.width * 0.256, middle - clearance - half), half)
        return SkylineSpans(west: (west - half)...(west + half), east: (size.width - west - half)...(size.width - west + half),
                            clearance: clearance, enlargement: 2 * scale)
    }
}

// MARK: - The screen

struct SkyViewer: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.scenePhase) private var scenePhase
    private let settings = Settings.shared
    /// The prayers move with the location and the calculation (`LiveState`).
    @ObservedObject private var live = LiveState.shared

    /// Opens the charts. Nil hides their button.
    let onOpenDay: (() -> Void)?

    @State private var clockAnchor = Date()

    var body: some View {
        // The card's clock (`SkyView`): a minute is all the sun can show.
        TimelineView(.periodic(from: clockAnchor, by: appearance.isReducedTier ? 300 : 60)) { context in
            let now = SkyView.effectiveNow(context.date)
            SkyViewerPage(now: now, almanac: SkyAlmanac(around: now, settings: settings), isInFront: scenePhase == .active, onOpenDay: onOpenDay)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { clockAnchor = Date() }
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        // The words have to leave the sky most of the screen.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .statusBarHidden()
    }
}

private struct SkyViewerPage: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dismiss) private var dismiss
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var live = LiveState.shared
    @ObservedObject private var adhanPlayer = ForegroundAdhanPlayer.shared
    #if HAS_WEATHER
    @ObservedObject private var weatherStore = SkyWeatherStore.shared
    #endif

    let now: Date
    let almanac: SkyAlmanac
    /// False while the app is not: the sky then stands still.
    let isInFront: Bool
    let onOpenDay: (() -> Void)?

    /// The moment the sun was dragged to; nil is now.
    @State private var dragged: Date?
    /// The way the finger has been going, while one is down.
    @State private var finger: CGVector?
    @State private var goingBack: Task<Void, Never>?
    /// Only the sky: the eye in the bar puts the words and buttons away, and a tap brings them back.
    @State private var isBare = false
    @State private var showsHint = true
    @State private var moonViewer: MoonViewerRequest?
    @Namespace private var moonZoom
    /// The sky in AR (iPhone/AR), over this page: the sun's real path where this one is a drawing of it.
    @State private var showsAR = false

    private var moment: Date { dragged ?? now }

    var body: some View {
        let _ = RenderCounter.hit("SkyViewer")
        GeometryReader { safe in
            let layout = SkyViewerLayout(size: CGSize(width: safe.size.width + safe.safeAreaInsets.leading + safe.safeAreaInsets.trailing,
                                                      height: safe.size.height + safe.safeAreaInsets.top + safe.safeAreaInsets.bottom),
                                         safeTop: safe.safeAreaInsets.top)
            ZStack {
                GeometryReader { whole in
                    // A screen of no size yet (the first pass as the cover comes up) has a scale of 0. The layers
                    // that divide by it then asked for frames that are not a number, and the shade's stops ran
                    // out of order: four faults in the log each time Day Preview opened (2026-12-25).
                    if layout.scale > 0 {
                        sky(layout)
                            .frame(width: whole.size.width, height: whole.size.height)
                    }
                }
                .ignoresSafeArea()

                words(layout, insets: safe.safeAreaInsets)
                    .opacity(isBare ? 0 : 1)
                    .allowsHitTesting(!isBare)
                    .accessibilityHidden(isBare)
            }
            // On all of it, words and buttons too: a drag from anywhere moves the sky.
            .modifier(SkyViewerDrag(onMoved: { drag(by: $0, layout: layout) }, onEnded: { finger = nil }))
        }
        .fullScreenCover(item: $moonViewer) { request in
            MoonViewer(date: request.date, isLive: request.isLive)
                .moonZoomTransition(request.source, in: moonZoom)
        }
        .fullScreenCover(isPresented: $showsAR) {
            ARExperienceView(kind: .sky)
        }
        #if DEBUG
        // `-skyAR` (with `-openSkyViewer`): the AR view over this page, once the page is up.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-skyAR") else { return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            showsAR = true
        }
        #endif
        .task {
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            hideHint()
        }
        .onDisappear { goingBack?.cancel() }
        #if DEBUG
        // "-skyViewerDrag <hours>": dragged that far from now, for screenshots.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if let index = arguments.firstIndex(of: "-skyViewerDrag"), arguments.indices.contains(index + 1),
               let hours = Double(arguments[index + 1]) { dragged = now.addingTimeInterval(hours * 3600) }
        }
        #endif
    }

    // MARK: The sky

    private var weather: SkyWeather? {
        #if HAS_WEATHER
        return weatherStore.freshWeather
        #else
        return nil
        #endif
    }

    private func sky(_ layout: SkyViewerLayout) -> some View {
        let size = layout.size, scale = layout.scale
        let place = almanac.place(of: moment)
        let curve = place.curve, fraction = place.fraction
        let presence = curve.daylightPresence(at: fraction)
        let weather = weather
        let clarity = weather?.look.starFactor ?? 1
        let period = settings.skyPeriodName(at: moment)
        let colors = settings.skyGradientColors(forPrayer: period, weather: weather)
        let stars = SkyStars.opacity(forPeriod: period) * clarity
        let dayArch = layout.arch(lasting: place.day.length), nightArch = layout.arch(lasting: place.nightLength)
        let sun = dayArch.point(place.sun), moon = nightArch.point(place.moon)
        let light = SkyLight(marker: sun, sunriseX: dayArch.left, sunsetX: dayArch.right,
                             height: curve.height(at: fraction), horizon: curve.horizon,
                             beforeNoon: fraction < curve.solarNoonFraction, day: presence, clarity: clarity)
        let ground = layout.groundY
        let dayShown = max(presence * 2 - 1, 0), nightShown = max(1 - presence * 2, 0)
        let moves = isInFront && moonViewer == nil && !showsAR && !appearance.reduceAnimations

        return ZStack(alignment: .topLeading) {
            SkyGradient.fill(colors, ground: ground / max(size.height, 1))
                .animation(.easeInOut(duration: finger != nil ? 0.2 : 1.0), value: "\(period ?? "")|\(weather?.look.signature ?? "")")

            StarFieldView(opacity: stars, moment: moment, paused: !moves)

            if let weather, !weather.look.isClear {
                SkyWeatherLayers(look: weather.look, night: stars > 0.4 || !weather.isDaylight, moves: moves)
            }

            SkyPanorama(
                size: size, groundY: ground, light: light,
                shadow: SkyShadow(fraction: fraction, sunrise: curve.sunriseFraction, sunset: curve.sunsetFraction, clarity: clarity),
                lightSource: dayArch.point(0.5 + (SkylineLight.halfHour(fraction) - 0.5) * 86_400 / place.day.length),
                moment: moment, skyColors: colors, horizonColor: SkyGradient.components(colors.last ?? .black),
                skyline: settings.showSkyScene ? SkylinePlan(style: settings.skylineStyle, spans: layout.spans) : nil,
                clouds: (ground - 150 * scale)...(ground - 92 * scale), planes: (ground - 214 * scale)...(ground - 168 * scale),
                enlargement: 1.7 * scale, showsWeather: weather != nil, moves: moves, isScrubbing: finger != nil,
                adhanPlays: adhanPlayer.isPlaying, feel: SkyHeat.feel(weather?.temperatureC)
            ) {
                // Each half of the day has its own path. They change places as the sun crosses the horizon,
                // one gone before the other comes, or the one left behind would hang there as a ghost.
                path(dayArch, lit: Color(red: 1, green: 0.93, blue: 0.78), glow: Color(red: 1, green: 0.80, blue: 0.48), upTo: sun.x)
                    .opacity(dayShown)
                path(nightArch, lit: Color(red: 0.86, green: 0.90, blue: 1), glow: Color(red: 0.62, green: 0.72, blue: 1), upTo: moon.x)
                    .opacity(nightShown)
                // Behind the skyline, like the sun: it rises out from behind the land and sinks into it.
                if presence < 1 {
                    theMoon(at: moon, scale: scale, clarity: clarity, sky: SkyScene.skyComponents(of: colors, at: moon.y / max(size.height, 1)))
                        .opacity(1 - presence)
                }
            }

            // Soft shade under the words, top and bottom, so they read over whichever colours were chosen.
            LinearGradient(stops: [.init(color: .black.opacity(0.36), location: 0), .init(color: .black.opacity(0.20), location: 0.16),
                                   .init(color: .clear, location: 0.32), .init(color: .clear, location: ground / max(size.height, 1)),
                                   .init(color: .black.opacity(0.42), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .opacity(isBare ? 0 : 1)

            stops(on: dayArch, from: place.day.sunrise, to: place.day.sunset, shown: dayShown)
            stops(on: nightArch, from: place.nightStart, to: place.nightEnd, shown: nightShown)

            // Inside the arc whose top it is about, under Dhuhr's name and wherever Asr's leaves room.
            if !isBare, let height = sunHeight(place.day),
               let room = dayArch.room(for: SkySunHeight.widths.map { SkySunHeight.size(of: height, width: $0) }, over: ground - 74 * scale,
                                       clearOf: marks(from: place.day.sunrise, to: place.day.sunset).map { SkyStops.frame(of: $0, on: dayArch) }) {
                SkySunHeight(text: height, width: room.width)
                    .equatable()
                    .position(x: room.midX, y: room.midY)
                    .opacity(dayShown)
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            SpatialTapGesture().onEnded { tap in
                let reach = max(34 * scale, 26)
                if presence < 0.5, hypot(tap.location.x - moon.x, tap.location.y - moon.y) < reach {
                    settings.hapticFeedback()
                    moonViewer = MoonViewerRequest(date: moment, isLive: dragged == nil, source: "sky")
                } else if isBare {
                    showWords(true)
                } else {
                    close()
                }
            }
        )
        // The day runs left to right in every language, like the card and the charts.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("skyViewer")
        .accessibilityLabel("Day Preview")
        .accessibilityValue([dragged == nil ? String(localized: "Now") : nil, headline?.name, settings.formatDate(moment),
                             dragged == nil && place.isDay ? sunHeight(place.day) : nil]
            .compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint("Swipe up or down to move the sun to each prayer time.")
        .accessibilityAdjustableAction(step)
        .accessibilityAction(named: "Back to Now") { dragged = nil }
        // Or VoiceOver's double tap would stand in for a tap on the sky, and close it.
        .accessibilityAction { if isBare { showWords(true) } }
        .accessibilityAction(.escape, close)
    }

    /// How high the sun really is at the top of the arc (Abu, 2026-12-29: "the sun isn't directly above me but in the
    /// solar graph it shows it at the top"). The arc is the day, not the sky: its top is the sun's highest point,
    /// which outside the tropics is never overhead. Nil in the air, where the sky is the plane's.
    private func sunHeight(_ day: SkyAlmanac.Day) -> String? {
        guard let here = live.currentLocation, here.latitude != 1000, here.longitude != 1000,
              FlightMode.shared.aircraftLocation() == nil else { return nil }
        let height = SunQibla.position(at: day.noon, latitude: here.latitude, longitude: here.longitude).altitude
        guard height >= 1.5 else { return nil }
        return height < SunQibla.overhead
            ? String(localized: "At the top of its arc the sun is \(Int(height.rounded()))° up. Straight overhead is 90°.")
            : String(localized: "At the top of its arc the sun is straight overhead.")
    }

    /// One half's path: dashes from side to side, lit as far as the marker has come.
    private func path(_ arch: SkyArch, lit: Color, glow: Color, upTo x: CGFloat) -> some View {
        // Only the band it crosses, not the screen: an empty pixel of a picture costs what a full one does.
        let top = arch.peak - 6, height = arch.foot - top, width = arch.left + arch.right
        let points = arch.track(from: top)
        return ZStack(alignment: .topLeading) {
            SkyTrack(points: points, color: .white.opacity(0.34), width: 1.5, dash: [3, 6]).equatable()
            SkyTrack(points: points, color: lit.opacity(0.92), width: 2, glow: glow.opacity(0.26)).equatable()
                .frame(width: width, height: height)
                .uncovered(to: min(x, width), height: height)
        }
        // Two pixels to a point is as sharp as a soft line gets, at under half the memory of three.
        .environment(\.displayScale, 2)
        .frame(width: width, height: height, alignment: .topLeading)
        .offset(y: top)
    }

    private func theMoon(at point: CGPoint, scale: CGFloat, clarity: Double, sky: SkyGradient.RGB) -> some View {
        let hour = Date(timeIntervalSinceReferenceDate: (moment.timeIntervalSinceReferenceDate / 3600).rounded(.down) * 3600)
        return ZStack {
            SkyMoonHalo().scaleEffect(2.2 * scale).opacity(clarity)
            // Its dark side is the sky's own colour, and hides the path behind it.
            Circle().fill(SkyGradient.color(sky)).frame(width: 41 * scale, height: 41 * scale)
            SkyMoonPicture(date: hour, diameter: 42 * scale, isOnOpenSky: false)
                .equatable()
                .moonZoomSource("sky", in: moonZoom)
        }
        .position(point)
    }

    private func stops(on arch: SkyArch, from start: Date, to end: Date, shown: Double) -> some View {
        let next = almanac.stop(after: moment).flatMap { next in almanac.stops.first { $0.isOnPath && $0.time >= next.time } }
        return SkyStops(
            arch: arch,
            stops: marks(from: start, to: end),
            next: next?.time, showsWords: !isBare
        )
        .equatable()
        .opacity(shown)
        .allowsHitTesting(false)
    }

    private func marks(from start: Date, to end: Date) -> [SkyStops.Mark] {
        let length = end.timeIntervalSince(start)
        return almanac.stops(from: start, to: end).map {
            .init(stop: $0, at: $0.time.timeIntervalSince(start) / length, timeText: settings.formatDate($0.time))
        }
    }

    // MARK: Moving the sun

    /// The sky moves with the finger from wherever it was touched, any way it goes (`SkyArch.travel`); it
    /// does not jump to it.
    private func drag(by move: CGVector, layout: SkyViewerLayout) {
        guard let way = finger else {
            finger = move
            goingBack?.cancel()
            settings.hapticFeedback()
            hideHint()
            return
        }
        // The last dozen points or so of it.
        let going = CGVector(dx: way.dx * 0.8 + move.dx, dy: way.dy * 0.8 + move.dy)
        finger = going
        let place = almanac.place(of: moment)
        let length = place.isDay ? place.day.length : place.nightLength
        let travel = layout.arch(lasting: length).travel(from: place.isDay ? place.sun : place.moon, by: move, way: going)
        let before = almanac.stop(at: moment)
        let wanted = moment.addingTimeInterval(travel * length)
        let day: TimeInterval = 86_400
        dragged = min(max(wanted, now.addingTimeInterval(-day)), now.addingTimeInterval(day))
        // A tick under the finger as it crosses into each prayer's time.
        if almanac.stop(at: moment)?.time != before?.time { settings.hapticFeedback() }
    }

    /// The sun goes home along its path, the way it came.
    private func goBack() {
        guard let from = dragged else { return }
        settings.hapticFeedback()
        goingBack?.cancel()
        guard !appearance.reduceAnimations else { dragged = nil; return }
        goingBack = Task { @MainActor in
            let steps = 36
            for step in 1..<steps {
                try? await Task.sleep(nanoseconds: 16_000_000)
                if Task.isCancelled { return }
                let t = Double(step) / Double(steps), eased = t * t * (3 - 2 * t)
                dragged = from.addingTimeInterval(now.timeIntervalSince(from) * eased)
            }
            dragged = nil
        }
    }

    /// VoiceOver cannot drag: a swipe up or down goes to the next or the previous prayer.
    private func step(_ direction: AccessibilityAdjustmentDirection) {
        goingBack?.cancel()
        let stop: SkyAlmanac.Stop?
        switch direction {
        case .increment: stop = almanac.stop(after: moment)
        case .decrement: stop = almanac.stop(before: moment)
        @unknown default: stop = nil
        }
        guard let stop, abs(stop.time.timeIntervalSince(now)) <= 86_400 else { return }
        settings.hapticFeedback()
        dragged = stop.time
    }

    private func hideHint() {
        guard showsHint else { return }
        withAnimation(.easeOut(duration: 0.4)) { showsHint = false }
    }

    private func showWords(_ shows: Bool) {
        settings.hapticFeedback()
        withAnimation(.easeInOut(duration: 0.25)) { isBare = !shows }
    }

    private func close() {
        settings.hapticFeedback()
        dismiss()
    }

    // MARK: The words

    /// Live, the prayer the card and the countdown name (a traveler's are joined); dragged, the one whose
    /// time it would be.
    private var headline: (name: String, image: String)? {
        #if DEBUG
        // `-skyNow` moves the sky's clock and not the prayers': the heading goes with the sky.
        let usesLive = SkyView.debugNow == nil
        #else
        let usesLive = true
        #endif
        if usesLive, dragged == nil, let current = live.currentPrayer { return (current.displayName, current.image) }
        return almanac.stop(at: moment).map { ($0.name, $0.image) }
    }

    private func words(_ layout: SkyViewerLayout, insets: EdgeInsets) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                bar
                if layout.isWide { heading(layout) }
            }
            if !layout.isWide { heading(layout).padding(.top, 14) }
            Spacer(minLength: 0)
            foot(layout)
                // From the middle of the land to the foot of the screen.
                .frame(height: max(layout.size.height - layout.groundY - insets.bottom - (layout.isWide ? 8 : 52), 0),
                       alignment: layout.isWide ? .center : .top)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var bar: some View {
        HStack(spacing: 10) {
            if let onOpenDay {
                Button {
                    settings.hapticFeedback()
                    onOpenDay()
                } label: {
                    Label("Stats", systemImage: "chart.bar.xaxis")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .contentShape(Capsule())
                        .conditionalGlassEffect()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("skyViewerStats")
            }

            if ARExperienceKind.sky.isOffered, live.currentLocation.map({ $0.latitude != 1000 && $0.longitude != 1000 }) == true {
                Button {
                    settings.hapticFeedback()
                    showsAR = true
                } label: {
                    Label("AR", systemImage: "arkit")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .contentShape(Capsule())
                        .conditionalGlassEffect()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Sky in AR")
                .accessibilityIdentifier("skyViewerAR")
            }

            Spacer()

            circleButton("eye.slash") { showWords(false) }
                .accessibilityLabel("Show Only the Sky")

            // Where every full-screen page in the app keeps its X.
            circleButton("xmark", action: close)
                .accessibilityLabel("Close")
        }
    }

    private func circleButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(settings.accentColor.color)
                .frame(width: 36, height: 36)
                .contentShape(Circle())
                .conditionalGlassEffect(circle: true)
        }
        .buttonStyle(.plain)
    }

    private func heading(_ layout: SkyViewerLayout) -> some View {
        SkyViewerHeading(name: headline?.name, image: headline?.image, time: settings.formatDate(moment),
                         day: dragged == nil ? String(localized: "Now") : Self.dayFormatter.string(from: moment), isWide: layout.isWide)
            .equatable()
            .allowsHitTesting(false)
            // The sky says all of it, in one element.
            .accessibilityHidden(true)
    }

    private func foot(_ layout: SkyViewerLayout) -> some View {
        VStack(spacing: 10) {
            ZStack {
                VStack(spacing: 8) {
                    PrayerCountdown(presentation: .skyFooter, isCovered: moonViewer != nil || showsAR).equatable()
                    if let next = live.nextPrayer {
                        SkyCaption(text: PrayerCountdown.untilLabel(for: next), font: .caption, weight: .semibold, opacity: 0.9)
                            .equatable()
                            .accessibilityHidden(true)
                    }
                }
                .opacity(dragged == nil ? 1 : 0)
                .accessibilityHidden(dragged != nil)
                // Part of the sky to a finger: a tap there closes it like a tap anywhere else.
                .allowsHitTesting(false)

                // The countdown is about now, so it makes way while the sky is at another hour.
                if dragged != nil {
                    Button(action: goBack) {
                        Label("Back to Now", systemImage: "arrow.uturn.backward")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                            .padding(.horizontal, 18)
                            .frame(height: 44)
                            .contentShape(Capsule())
                            .conditionalGlassEffect(chip: .subheadline)
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: dragged == nil)

            SkyAdhanButton()

            if !layout.isWide {
                Text("Drag across the sky to move through the day")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .opacity(showsHint ? 1 : 0)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: 420)
    }

    /// "Today", "Tomorrow", in the app's language.
    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = AppLanguage.isEnglish ? Locale(identifier: "en") : .current
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()
}

// MARK: - Dragging it

/// One finger moving anywhere on the full-screen sky, whichever way it goes, reported a step at a time
/// (Abu, 2026-12-19: "for big screen solar dont stop the vertical scroll like we did ... make me be able to
/// scroll anywhere"). Until then it was the card's input (`SkyScrubInput`), which hands anything but a
/// sideways stroke to the list behind it. There is no list here: a steep drag went to iOS 18's
/// pull-down-to-close instead, and pulled the whole screen about.
private struct SkyViewerDrag: ViewModifier {
    let onMoved: (CGVector) -> Void
    let onEnded: () -> Void

    @State private var last: CGSize?

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(SkyViewerPan(onMoved: onMoved, onEnded: onEnded))
        } else {
            content.highPriorityGesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .global)
                    .onChanged { value in
                        let before = last ?? value.translation
                        last = value.translation
                        onMoved(CGVector(dx: value.translation.width - before.width, dy: value.translation.height - before.height))
                    }
                    .onEnded { _ in
                        last = nil
                        onEnded()
                    }
            )
        }
    }
}

@available(iOS 18.0, *)
private struct SkyViewerPan: UIGestureRecognizerRepresentable {
    let onMoved: (CGVector) -> Void
    let onEnded: () -> Void

    func makeUIGestureRecognizer(context: Context) -> FirstPanGestureRecognizer {
        let recognizer = FirstPanGestureRecognizer()
        recognizer.maximumNumberOfTouches = 2
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: FirstPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            let moved = recognizer.translation(in: nil)
            recognizer.setTranslation(.zero, in: nil)
            // From where the finger is now, not from where it came down ten points ago; and the middle of
            // the fingers jumps when one joins or leaves.
            let isSteady = recognizer.state == .changed && recognizer.fingers == recognizer.numberOfTouches
            recognizer.fingers = recognizer.numberOfTouches
            onMoved(isSteady ? CGVector(dx: moved.x, dy: moved.y) : .zero)
        case .ended, .cancelled:
            onEnded()
        default:
            break
        }
    }
}

/// A pan everything else that follows a finger waits for: the zoom transition's pull-down-to-close above
/// all, as on the globes (`MoonGlobeController`).
private final class FirstPanGestureRecognizer: UIPanGestureRecognizer {
    var fingers = 0

    override func shouldBeRequiredToFail(by other: UIGestureRecognizer) -> Bool {
        other is UIPanGestureRecognizer
    }
}

// MARK: - The heading

/// The prayer and the time the sky is drawn for. Drawn once for each minute it shows, shadows and all.
private struct SkyViewerHeading: View, Equatable {
    let name: String?
    let image: String?
    let time: String
    let day: String
    let isWide: Bool

    var body: some View {
        VStack(spacing: isWide ? 0 : 2) {
            HStack(spacing: 7) {
                if let image { Image(systemName: image) }
                Text(name ?? " ")
            }
            .font((isWide ? Font.subheadline : .title3).weight(.semibold))
            Text(time)
                .font(.system(size: isWide ? 28 : 46, weight: .bold, design: .rounded).monospacedDigit())
            Text(day)
                .font(isWide ? .caption2 : .subheadline)
                .foregroundStyle(.white.opacity(0.9))
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: 300)
        .skyLegibility()
        .flattened(bleed: 12)
    }
}

/// What the top of the arc stands for, in words.
private struct SkySunHeight: View, Equatable {
    let text: String
    let width: CGFloat

    /// Narrower, on more lines, where a late Asr's name takes the room.
    static let widths: [CGFloat] = [210, 170, 140]

    static func size(of text: String, width: CGFloat) -> CGSize {
        let bounds = (text.localizedDigits as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: UIFont.preferredFont(forTextStyle: .caption1)], context: nil)
        return CGSize(width: width, height: bounds.height.rounded(.up))
    }

    var body: some View {
        Text(text.localizedDigits)
            .font(.caption)
            .foregroundStyle(.white.opacity(0.92))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: width)
            .skyLegibility()
            .flattened(bleed: 12)
    }
}

// MARK: - The prayers on the path

/// The prayers on one path, each a dot with its name and time beside it. The two ends stand under the
/// ground, where the sun comes up and goes down.
private struct SkyStops: View, Equatable {
    struct Mark: Equatable {
        let stop: SkyAlmanac.Stop
        /// How far along the path it falls, 0...1.
        let at: Double
        let timeText: String
    }

    let arch: SkyArch
    let stops: [Mark]
    /// The one that comes next wears a ring, as on the card.
    let next: Date?
    let showsWords: Bool

    private static let room: CGFloat = 130

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(stops, id: \.stop.time) { mark in
                let point = arch.point(mark.at)
                Circle()
                    .fill(Color.white.opacity(0.95))
                    .frame(width: 7, height: 7)
                    .background {
                        Circle()
                            .fill(Color.white.opacity(0.16))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.8), lineWidth: 1))
                            .frame(width: 17, height: 17)
                            .opacity(mark.stop.time == next ? 1 : 0)
                    }
                    .position(point)
                if showsWords { words(mark, at: point).transition(.opacity) }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: next)
    }

    private func words(_ mark: Mark, at point: CGPoint) -> some View {
        let spot = Self.spot(of: mark, on: arch)
        return label(mark, spot.side).position(spot.centre)
    }

    /// Which side of its column a prayer's name keeps to, and the middle of that column.
    private static func spot(of mark: Mark, on arch: SkyArch) -> (side: HorizontalAlignment, centre: CGPoint) {
        let half = room / 2, point = arch.point(mark.at)
        // A phone held sideways: the path is far wider than it is tall.
        let isFlat = arch.foot - arch.peak < (arch.right - arch.left) * 0.5
        // How far below its dot a name on the inside of the path stands: lower where the path lies flat, and a
        // little higher beside a steep one's foot, or it would stand on the pyramids.
        let drop: CGFloat = isFlat ? 16 : (arch.rise(mark.at) < 0.3 ? -9 : 2)
        if mark.at < 0.02 {
            return (.leading, CGPoint(x: max(point.x - 8, 16) + half, y: arch.foot + 30))
        } else if mark.at > 0.98 {
            return (.trailing, CGPoint(x: min(point.x + 8, arch.left + arch.right - 16) - half, y: arch.foot + 30))
        } else if isFlat, arch.rise(mark.at) < 0.35 {
            // Low on a flat path the land is right under the dot, and the open sky is on its outside.
            let side: CGFloat = mark.at < 0.5 ? -1 : 1
            return (side < 0 ? .trailing : .leading, CGPoint(x: point.x + side * (14 + half), y: point.y - 14))
        } else if mark.at < 0.3 {
            return (.leading, CGPoint(x: point.x + 20 + half, y: point.y + drop))
        } else if mark.at > 0.7 {
            return (.trailing, CGPoint(x: point.x - 20 - half, y: point.y + drop))
        } else {
            return (.center, CGPoint(x: point.x, y: point.y + 38))
        }
    }

    /// Where a prayer's name and time are drawn.
    static func frame(of mark: Mark, on arch: SkyArch) -> CGRect {
        let spot = spot(of: mark, on: arch), small = UIFont.preferredFont(forTextStyle: .caption1)
        let name = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .semibold)
        let width = min(max((mark.stop.name as NSString).size(withAttributes: [.font: name]).width,
                            (mark.timeText as NSString).size(withAttributes: [.font: small]).width), room)
        let column = spot.centre.x - room / 2
        let x = spot.side == .leading ? column : spot.side == .trailing ? column + room - width : spot.centre.x - width / 2
        let height = name.lineHeight + small.lineHeight + 1
        return CGRect(x: x, y: spot.centre.y - height / 2, width: width, height: height)
    }

    private func label(_ mark: Mark, _ side: HorizontalAlignment) -> some View {
        SkyStopLabel(name: mark.stop.name, time: mark.timeText, side: side)
            .equatable()
            .frame(width: Self.room, alignment: Alignment(horizontal: side, vertical: .center))
    }
}

/// A prayer's name and time beside its dot. `Equatable` for itself: the others stay drawn when the ring
/// moves on to the next one.
private struct SkyStopLabel: View, Equatable {
    let name: String
    let time: String
    let side: HorizontalAlignment

    var body: some View {
        VStack(alignment: side, spacing: 1) {
            Text(name).font(.footnote.weight(.semibold))
            Text(time).font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.92))
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .skyLegibility()
        .flattened()
    }
}
#endif
