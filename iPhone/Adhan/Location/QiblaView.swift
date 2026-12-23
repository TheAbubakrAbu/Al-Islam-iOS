import SwiftUI
import CoreLocation
import Combine
import Adhan
#if os(iOS)
import CoreMotion
import UIKit
#endif

struct QiblaView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared

    let size: CGFloat
    /// Whether the card under the dial says how far away the Kaaba is. The full-screen compass
    /// (`QiblaViewer`) leaves it out: its own tiles give the distance in miles and kilometres.
    let showsDistance: Bool

    /// The same coordinate `Qibla(coordinates:)` computes the bearing from, to full precision. This
    /// was independently truncated to 4 decimals here, so the distance was measured to a point about
    /// 20 m from the one the needle pointed at.
    static let kaabaCoordinate = CLLocationCoordinate2D(latitude: 21.4225241, longitude: 39.8261818)

    @StateObject private var compass: LocalQiblaCompass

    /// One entry, keyed on the coordinate: the distance is read on every render of the info card and
    /// the coordinate changes a few times a day. Was a `@State` pair written from inside `body`
    /// through `DispatchQueue.main.async`, i.e. a render that scheduled another render.
    private static var distanceMemo: (latitude: Double, longitude: Double, miles: Double)?

    /// Whether THIS compass is the one that started the GPS refinement burst. See `endRefinementIfStarted`.
    @State private var startedRefinement = false

    #if os(iOS)
    @State private var lastAngle: Double = 0
    @State private var lastHapticTime: TimeInterval = 0
    @State private var impact = UIImpactFeedbackGenerator(style: .light)
    private let notify = UINotificationFeedbackGenerator()
    /// The review prompt (AppReview.swift) is told once per compass that the Qibla was found.
    @State private var notedAlignment = false
    #endif

    init(size: CGFloat = 50, showsDistance: Bool = true) {
        self.size = size
        self.showsDistance = showsDistance
        _compass = StateObject(wrappedValue: LocalQiblaCompass {
            Self.aircraft ?? Settings.shared.currentLocation
        })
    }

    /// In the air the compass points from the aircraft, not from the city the phone last found on the
    /// ground (Flight Mode); nil otherwise.
    private static var aircraft: Location? {
        #if os(iOS)
        return FlightMode.shared.aircraftLocation()
        #else
        return nil
        #endif
    }

    /// The place this compass points from.
    private var here: Location? { Self.aircraft ?? live.currentLocation }

    /// The expanded compass (100 pt in the location row, 92 on the watch, the full-screen one in
    /// `QiblaViewer`). Only this one is worth a GPS refinement burst.
    private var isExpanded: Bool { size > 50 }

    /// The full-screen compass, whose words are read from arm's length: they step up from the row's
    /// caption sizes.
    private var isFullScreen: Bool { size >= 240 }

    private var distanceToQibla: Double {
        angularDistance(compass.direction, 0)
    }

    /// Nothing here may claim alignment before a real heading sample has landed: `direction` starts
    /// at 0, and 0 is exactly the value that means "facing the Kaaba". A phone with no magnetometer,
    /// an uncalibrated one, or one with no location yet used to draw a straight-up needle, an accent
    /// ring and the words "You are facing the Kaaba" - the failure state was indistinguishable from
    /// success, which is what makes a broken compass read as a working one pointing the wrong way.
    ///
    /// The same reasoning is why the claim is now gated on `isTrustworthy` as well: a sample Core
    /// Location itself reports as +-40 degrees cannot support "You are facing the Kaaba" either.

    /// Close enough to the Kaaba that a bearing to it is noise rather than direction. Matches
    /// `GlanceCard.atKaabaRadius`, which has guarded its own tile for longer.
    private static let atKaabaRadius: CLLocationDistance = 1_000

    /// True inside the Masjid al-Haram, where the great-circle bearing degenerates.
    ///
    /// Standing ON the Kaaba the formula returns 0; one metre north it returns 180, one metre south
    /// 0 again, ten metres east 270. Measured: **walking two metres across the mataaf flips the
    /// needle a full 180 degrees.** The maths is not wrong, it is undefined - every direction points
    /// at the Kaaba when you are on it - so a compass here spins and reads as broken while the real
    /// instruction is the simplest one in Islam: face the Kaaba you can see.
    ///
    /// `GlanceCard` has said "You are here" for its tile all along; the compass itself never did.
    ///
    /// Read by `isAligned`, `isWithinArc`, both colours and the card, so it runs several times per
    /// heading sample (10+ a second). A cheap bounding-box test on the coordinate, not two
    /// `CLLocation` allocations and a geodesic distance: 1 km is 0.009 degrees of latitude, and of
    /// longitude at this latitude 0.0097, so the box is a hair wider than the circle and the exact
    /// radius is only ever evaluated for someone already standing in Mecca.
    private var isAtKaaba: Bool {
        guard let currentLocation = here, hasUsableLocation else { return false }
        let latitudeDelta = abs(currentLocation.latitude - Self.kaabaCoordinate.latitude)
        guard latitudeDelta <= 0.01 else { return false }
        let longitudeDelta = abs(currentLocation.longitude - Self.kaabaCoordinate.longitude)
        guard longitudeDelta <= 0.011 else { return false }
        return CLLocation(latitude: currentLocation.latitude, longitude: currentLocation.longitude)
            .distance(from: CLLocation(latitude: Self.kaabaCoordinate.latitude,
                                       longitude: Self.kaabaCoordinate.longitude))
            <= Self.atKaabaRadius
    }

    /// The tolerance the alignment claim is allowed to use, in degrees either way.
    ///
    /// Was a hardcoded 1 degree, which is finer than a phone magnetometer can resolve, so the claim
    /// was never the sensor's to make. Now it is the magnetometer's own reported error, floored at 3
    /// degrees (a well-calibrated iPhone's realistic best) and capped at 15 so a merely mediocre
    /// sample does not call half the horizon "the Kaaba". Beyond 15 the reading is not trustworthy at
    /// all and `isTrustworthy` withholds the claim outright rather than widening it further.
    static let minimumAlignmentTolerance: Double = 3
    static let maximumAlignmentTolerance: Double = 15

    /// The rule behind `alignmentTolerance`, pure so `QiblaTests` pins the shipped figures (the tests
    /// used to assert against their own copy of it, which no regression here could ever fail).
    static func alignmentTolerance(forAccuracy accuracy: Double?) -> Double {
        guard let accuracy, accuracy > 0 else { return minimumAlignmentTolerance }
        return min(maximumAlignmentTolerance, max(minimumAlignmentTolerance, accuracy))
    }

    private var alignmentTolerance: Double { Self.alignmentTolerance(forAccuracy: compass.accuracyDegrees) }

    /// Whether the last sample is good enough to make a positive claim about where the Kaaba is.
    ///
    /// Core Location reports a large `headingAccuracy` near metal, magnets, speakers, a car dashboard
    /// or a magnetic case, and when the magnetometer simply needs calibrating. The needle keeps
    /// moving in that state (it is still the best information available, and freezing it reads as a
    /// broken app) but "You are facing the Kaaba" is withheld: a confident wrong claim about the
    /// direction of prayer is the one failure this view must not produce.
    private var isTrustworthy: Bool { !compass.isLost && Self.isTrustworthy(accuracy: compass.accuracyDegrees) }

    /// A reading has landed and the compass follows the phone (`CompassFollow`).
    private var isLive: Bool { compass.hasHeading && !compass.isLost }

    /// Core Location marks an invalid heading with a NEGATIVE accuracy; zero is a (perfect) reading
    /// and is accepted by the delegate, so it is trusted here too (`> 0` withheld the claim and showed
    /// the calibration hint for a needle that was dead on).
    static func isTrustworthy(accuracy: Double?) -> Bool {
        guard let accuracy else { return false }
        return accuracy >= 0 && accuracy <= maximumAlignmentTolerance
    }

    /// All three are false at the Kaaba: the bearing they measure against is undefined there, so
    /// tinting the ring or claiming alignment would be reacting to noise.
    private var isAligned: Bool {
        compass.hasHeading && isTrustworthy && !isAtKaaba && distanceToQibla <= alignmentTolerance
    }
    private var isNearlyAligned: Bool {
        compass.hasHeading && isTrustworthy && !isAtKaaba && distanceToQibla <= max(5, alignmentTolerance)
    }
    private var isWithinArc: Bool { isLive && !isAtKaaba && distanceToQibla <= 20 }

    private var qiblaTurnText: String? {
        // Checked before the heading: inside the Haram no heading can improve the answer, and
        // "Waiting for the compass" would be a stall for a direction that does not exist.
        if isAtKaaba { return String(localized: "You are at the Kaaba") }
        guard compass.hasHeading else {
            guard CLLocationManager.headingAvailable() else { return String(localized: "No compass on this device") }
            // Beside enough metal no valid reading ever comes, and "Waiting" would wait for good.
            if compass.isLost, hasUsableLocation { return Self.lostText }
            // Heading samples are DROPPED while there is no usable fix (there is no bearing to
            // subtract them from), so "Waiting for the compass" named the wrong thing whenever the
            // real hold-up was location - which is the common case indoors and on a fresh install.
            return hasUsableLocation ? String(localized: "Waiting for the compass\u{2026}") : String(localized: "Waiting for your location\u{2026}")
        }
        // A compass that doesn't turn with the phone has no direction to give (Abu, 2026-12-22: "if it
        // ever doesn't work like it freezes or something shouldn't we mention that?", "like in a car").
        if compass.isLost { return Self.lostText }
        guard !isAligned else { return String(localized: "You are facing the Kaaba") }

        let delta = shortestDelta(from: 0, to: compass.direction)
        // "12°" as one run: in Arabic a bare "%lld°" drew its degree sign before the number (`SymbolNumber`).
        let degrees = SymbolNumber.degrees(abs(delta).rounded(), places: 0)
        return delta < 0 ? String(localized: "Turn left \(degrees)") : String(localized: "Turn right \(degrees)")
    }

    /// Shown under the turn line while the magnetometer's own error estimate is too large to claim a
    /// direction from. Names the two things that actually cause it, in the order a user can act on.
    private var calibrationHint: String? {
        // No calibration helps at the Kaaba, and the needle is not the instruction there.
        if isAtKaaba { return String(localized: "Face the Kaaba in front of you") }
        if compass.isLost, hasUsableLocation { return Self.lostHint }
        guard compass.hasHeading, !isTrustworthy else { return nil }
        return String(localized: "Move away from metal or magnets, or wave your phone in a figure 8").namingThisDevice
    }

    private static var lostText: String { String(localized: "The compass is unreliable") }
    private static var lostHint: String {
        String(localized: "This happens in a moving car or near metal. Stop or step away, then wave your phone in a figure 8.").namingThisDevice
    }
    private static var shortLostHint: String { String(localized: "Moving cars and metal do this") }

    /// The same beside the city, where two lines of small type are all there is room for.
    private var shortCalibrationHint: String? {
        guard calibrationHint != nil, !isAtKaaba else { return calibrationHint }
        return compass.isLost ? Self.shortLostHint : String(localized: "Move away from metal or magnets")
    }

    /// The reported error, always visible on the expanded compass once a sample has landed, so the
    /// needle is never read as more precise than it is.
    private var accuracyText: String? {
        // The reading's error is beside the point when there is no direction to be in error about.
        guard !isAtKaaba else { return nil }
        guard isLive, let accuracy = compass.accuracyDegrees, accuracy > 0 else { return nil }
        guard AppLanguage.isRightToLeft else { return "±\(Int(accuracy))°" }
        // The sign, number and degree as one left-to-right run, or the degree sign lands on the far side.
        return SymbolNumber.isolated("±\(Int(accuracy).formatted())°")
    }

    /// A fix the Qibla maths can actually use: present, and not the app's (1000, 1000) "none yet"
    /// sentinel. `LocalQiblaCompass.usableLocation()` applies the same test.
    private var hasUsableLocation: Bool {
        guard let currentLocation = here else { return false }
        return abs(currentLocation.latitude) <= 90 && abs(currentLocation.longitude) <= 180
    }

    private var distanceToKaabaMiles: Double? {
        guard let currentLocation = here,
              currentLocation.latitude != 1000,
              currentLocation.longitude != 1000 else { return nil }

        if let memo = Self.distanceMemo,
           memo.latitude == currentLocation.latitude, memo.longitude == currentLocation.longitude {
            return memo.miles
        }

        let miles = haversineMiles(
            fromLatitude: currentLocation.latitude,
            fromLongitude: currentLocation.longitude,
            toLatitude: Self.kaabaCoordinate.latitude,
            toLongitude: Self.kaabaCoordinate.longitude
        )
        Self.distanceMemo = (currentLocation.latitude, currentLocation.longitude, miles)
        return miles
    }

    private var alignmentScore: Double {
        guard isLive else { return 0 }
        // Quantized to 1/24 steps, so the face (`QiblaFace`) is diffed out between visually identical
        // frames and only the needle, the Kaaba and the scale move per heading sample.
        let raw = 1.0 - (min(20.0, distanceToQibla) / 20.0)
        return (raw * 24).rounded() / 24
    }

    /// Spoken description of the compass. The turn instruction carries the actual information; the
    /// accuracy and the calibration hint follow so a screen-reader user learns the reading is
    /// untrustworthy at the same moment a sighted user reads it off the card.
    private var accessibilityDescription: String {
        var parts = [String(localized: "Qiblah compass")]
        if let qiblaTurnText { parts.append(qiblaTurnText) }
        if let accuracy = compass.accuracyDegrees, isLive, accuracy > 0 {
            parts.append(String(localized: "accurate to within \(Int(accuracy)) degrees"))
        }
        if let calibrationHint { parts.append(calibrationHint) }
        return parts.joined(separator: ". ")
    }

    private var needleColor: Color {
        isNearlyAligned ? settings.accentColor.color : .primary
    }

    var body: some View {
        let _ = RenderCounter.hit("QiblaView")
        let _ = ChangePrinter.hit(Self.self)
        VStack(spacing: isFullScreen ? 18 : 8) {
            dial

            if size >= 70 {
                words
            }
        }
        .animation(nil, value: compass.direction)
        .onAppear {
            configureCompass()
            prepareHaptics()
        }
        .onDisappear {
            compass.stop()
            endRefinementIfStarted()
        }
        // The location row swaps 50 pt for 100 pt in place, so the same view goes from resting to
        // expanded: start the burst then, and stop it on the way back. The needle itself is live at
        // both sizes, so nothing about the heading changes here.
        .onChange(of: size) { _ in configureCompass() }
        #if os(iOS)
        .onChange(of: compass.direction) { newAngle in
            handleDirectionChange(newAngle)
        }
        #endif
    }

    /// Heading updates and the GPS burst for the current size. Idempotent.
    ///
    /// The needle is live at EVERY size and on every performance tier. The 50 pt row compass used to
    /// fall back to `showStaticBearing()` under Low Power Mode (or on a 3 GB-class device), which
    /// published the ABSOLUTE Qibla bearing into `direction` - a number the rest of this view reads
    /// as "how far off you are". The row needle then sat permanently at the bearing angle in the
    /// unaligned colour, and jumped to a completely different angle the moment a tap expanded it and
    /// back again on the way down. The magnetometer is not what costs battery here; the GPS burst is,
    /// and that is still expanded-only.
    private func configureCompass() {
        compass.start()
        if isExpanded {
            if !startedRefinement, settings.beginLocationRefinementForCompass() {
                startedRefinement = true
            }
        } else {
            endRefinementIfStarted()
        }
    }

    /// Ends only a burst THIS compass started. `endLocationRefinement()` is global and not reference
    /// counted, so the collapsed row compass calling it unconditionally on appear cancelled whatever
    /// burst someone else had going - in particular the offline acquisition burst
    /// `refreshLocationIfStale` starts, which is the app's only way to get a fix at all with no
    /// network. With no `currentLocation` there is no bearing to compute, so every heading sample is
    /// dropped and the needle never moves: "the Qibla doesn't work".
    private func endRefinementIfStarted() {
        guard startedRefinement else { return }
        startedRefinement = false
        settings.endLocationRefinement()
    }

    // MARK: The dial

    /// The compass, drawn (Abu, 2026-12-19: "maybe instead of using an emoji lets make a custom thing
    /// and make it look prettier when small, bigger, and full screen"): the Kaaba itself rides the dial
    /// in the direction of the Qiblah, always upright, with the needle behind it, and the mark at the top
    /// is where it has to come to. An arc along the rim, at every size, is how far there is left to turn,
    /// and from 70 points up the dial also carries a compass scale that turns with the world.
    ///
    /// It is 50 points, 100 or the whole screen, and the Kaaba, the needle and the mark are the same
    /// views at each, so the row's compass grows into the big one rather than being replaced by it.
    private var dial: some View {
        let accent = settings.accentColor.color
        let radians = compass.direction * .pi / 180
        // Where the Kaaba sits out from the middle. Closer in on the big dials, where the letters stand
        // between it and the rim: N is right beside the Qiblah from much of the world.
        let reach = size * (isSmall ? 0.20 : 0.25)
        return ZStack {
            QiblaFace(size: size, accent: accent, closeness: alignmentScore)
                .equatable()

            if !isSmall {
                QiblaScale(size: size)
                    .equatable()
                    .rotationEffect(.degrees(northAngle ?? 0))
                    .opacity(compass.hasHeading ? 1 : 0.6)

                if size >= 100, let north = northAngle {
                    cardinalLetters(north: north)
                }
            }

            // At every size: the row's resting compass shows how far there is to turn as well (Abu,
            // 2026-12-20: "for the big qibla I love how far we are is accent color but it's not there for
            // small qibla").
            turnArc(accent)

            if isAtKaaba {
                // No direction to point in: the needle would only chase noise (see `isAtKaaba`).
                KaabaMark(size: size * 0.46)
                    .equatable()
            } else {
                QiblaNeedle(size: size, isSmall: isSmall, tint: needleColor)
                    .animation(.easeInOut(duration: 0.2), value: needleColor)
                    .rotationEffect(.degrees(compass.direction))
                    .opacity(isLive ? 1 : 0.35)

                KaabaMark(size: size * (isSmall ? 0.42 : 0.245))
                    .equatable()
                    .softShadow(color: .black.opacity(0.35), radius: max(0.8, size * 0.02), y: size * 0.01)
                    .offset(x: sin(radians) * reach, y: -cos(radians) * reach)
                    // Straight up is what "found" looks like, and it is where everything stands before the
                    // first reading: faded until there is one, so it never passes for an answer.
                    .opacity(isLive ? 1 : 0.45)
            }

            topMark
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        // A compass points at the world, not along the reading direction. A right-to-left layout
        // mirrors its rotations, so in Arabic and Urdu the needle stood as far LEFT of straight up as
        // the Qibla was to the right ("Turn right 28°" under a needle leaning left), and East sat on
        // the left (found 2026-10-28 when the N/E/S/W letters arrived). The dial never mirrors.
        .environment(\.layoutDirection, .leftToRight)
        // A rotating needle says nothing to VoiceOver, so the turn instruction is the label and
        // updates as the user turns. `.updatesFrequently` lets VoiceOver re-announce it while
        // the element stays focused, which is the whole point: the user is turning on the spot.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// The row's resting compass (50 pt, 38 on the watch): the Kaaba and the needle alone, both larger
    /// for their dial.
    private var isSmall: Bool { size < 70 }

    /// Where the Kaaba has to come to: a notch at the top of the rim, over where the phone points.
    private var topMark: some View {
        QiblaNotch()
            .fill(needleColor)
            .animation(.easeInOut(duration: 0.2), value: needleColor)
            .frame(width: max(size * 0.05, 7), height: max(size * 0.036, 4.5))
            .offset(y: isSmall ? -1 : -size * 0.012)
            .frame(width: size, height: size, alignment: .top)
    }

    /// How far there is to turn, and which way: an arc along the rim from the notch to the Qiblah. It
    /// shortens as the phone comes round and is gone once it is there.
    private func turnArc(_ accent: Color) -> some View {
        let off = shortestDelta(from: 0, to: compass.direction)
        let shows = isLive && !isAtKaaba && !isNearlyAligned
        return Circle()
            .trim(from: 0, to: abs(off) / 360)
            .stroke(accent, style: StrokeStyle(lineWidth: QiblaFace.rim(size), lineCap: .round))
            .rotationEffect(.degrees(-90))
            .scaleEffect(x: off < 0 ? -1 : 1)
            .padding(QiblaFace.rim(size) / 2)
            .opacity(shows ? 1 : 0)
            .animation(.easeInOut(duration: 0.2), value: shows)
    }

    /// Where north sits on the dial, in degrees clockwise from the top. Nil until a real heading lands,
    /// like every other claim here, and inside the Haram, where the bearing it is derived from is noise.
    private var northAngle: Double? {
        guard compass.hasHeading, !isAtKaaba, let bearing = compass.bearingDegrees else { return nil }
        return compass.direction - bearing
    }

    /// N, E, S and W just inside the scale, turning with the phone and always upright. N carries the
    /// weight; the rest stay quiet so the needle remains the thing to read. On the big dials only (100 pt
    /// and up; Abu, 2026-10-28: "while keeping it simple when big can we include NESW"). The same
    /// localized keys as the Glance tile's bearing ("58° ENE"); Urdu's are whole words, so each sits in a
    /// slot that shrinks it to fit.
    private func cardinalLetters(north: Double) -> some View {
        let fontSize = max(9, size * 0.058)
        let radius = size * 0.395
        let points = [String(localized: "N"), String(localized: "E"), String(localized: "S"), String(localized: "W")]
        return ZStack {
            ForEach(points.indices, id: \.self) { index in
                let angle = (north + Double(index) * 90) * .pi / 180
                Text(points[index])
                    .font(.system(size: fontSize, weight: index == 0 ? .bold : .medium, design: .rounded))
                    .foregroundStyle(index == 0 ? Color.primary : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(width: fontSize * 2.4)
                    .offset(x: sin(angle) * radius, y: -cos(angle) * radius)
            }
        }
    }

    // MARK: The words

    /// What to do, under the dial, in room that never changes (Abu, 2026-12-19: "never have the qibla
    /// move like sometimes it'll say magnet off center or whatnot: say that without moving the qibla").
    /// They used to sit on a card as large as what it said: a warning made it taller, which pushed the
    /// full-screen dial up, and wider, which pushed the row's dial sideways. Now the longest thing they can
    /// say is always laid out, unseen, and what they do say is drawn on top of that from the first line
    /// down. Anything new said here goes into `widest` too.
    private var words: some View {
        ZStack(alignment: .top) {
            ForEach(Array(widest.enumerated()), id: \.offset) { _, words in
                words.hidden()
            }

            QiblaWords(turn: qiblaTurnText ?? " ",
                       detail: isFullScreen ? accuracyText : (shortCalibrationHint == nil ? distanceAndAccuracy(accuracyText) : nil),
                       hint: isFullScreen ? calibrationHint : shortCalibrationHint,
                       isLarge: isFullScreen,
                       turnColor: isWithinArc ? settings.accentColor.color : .primary)
        }
        // Wide enough for the words, and the same whatever they are.
        .frame(width: isFullScreen ? min(size, 340) : 150)
    }

    /// Everything the words can come to, for the room they keep.
    private var widest: [QiblaWords] {
        let turn = String(localized: "You are facing the Kaaba")
        let accuracy = "±\(Int(Self.maximumAlignmentTolerance))°"
        if isFullScreen {
            return [QiblaWords(turn: turn, detail: accuracy,
                               hint: String(localized: "Move away from metal or magnets, or wave your phone in a figure 8").namingThisDevice,
                               isLarge: true),
                    QiblaWords(turn: Self.lostText, detail: nil, hint: Self.lostHint, isLarge: true)]
        }
        return [QiblaWords(turn: turn, detail: distanceAndAccuracy(accuracy), hint: nil, isLarge: false),
                QiblaWords(turn: Self.lostText, detail: nil, hint: Self.shortLostHint, isLarge: false),
                QiblaWords(turn: turn, detail: nil, hint: String(localized: "Move away from metal or magnets"), isLarge: false)]
    }

    /// The distance and the reported error on one line: both are secondary to the turn instruction.
    private func distanceAndAccuracy(_ accuracy: String?) -> String? {
        // "0.1 miles away" inside the Haram is noise, and the turn line already says "You are at the
        // Kaaba", so the distance drops out entirely rather than repeating it.
        let distance = isAtKaaba || !showsDistance ? nil : distanceToKaabaMiles.map {
            // The locale's digits and decimal mark outside English ("٨٬٣٥٤٫٩", "8.354,9"); English keeps
            // its plain "8354.9".
            String(format: NSLocalizedString("%.1f miles away", comment: ""), locale: AppLanguage.isEnglish ? nil : Locale.current, $0)
        }
        let parts = [distance, accuracy].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: JoinSeparator.dot)
    }

    private func angularDistance(_ lhs: Double, _ rhs: Double) -> Double {
        var delta = (lhs - rhs).truncatingRemainder(dividingBy: 360)
        if delta < -180 { delta += 360 }
        if delta > 180 { delta -= 360 }
        return abs(delta)
    }

    private func shortestDelta(from lhs: Double, to rhs: Double) -> Double {
        var delta = (rhs - lhs).truncatingRemainder(dividingBy: 360)
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }
        return delta
    }

    private func haversineMiles(
        fromLatitude lat1: Double,
        fromLongitude lon1: Double,
        toLatitude lat2: Double,
        toLongitude lon2: Double
    ) -> Double {
        let radiusMiles = 3_958.7613
        let dLat = (lat2 - lat1) * .pi / 180
        let dLon = (lon2 - lon1) * .pi / 180
        let rLat1 = lat1 * .pi / 180
        let rLat2 = lat2 * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(rLat1) * cos(rLat2) * sin(dLon / 2) * sin(dLon / 2)
        return radiusMiles * 2 * atan2(sqrt(a), sqrt(1 - a))
    }

    private func prepareHaptics() {
        #if os(iOS)
        lastAngle = compass.direction
        lastHapticTime = ProcessInfo.processInfo.systemUptime
        impact.prepare()
        notify.prepare()
        #endif
    }

    #if os(iOS)
    private func handleDirectionChange(_ newAngle: Double) {
        guard size > 50 else { return }
        // At the Kaaba the needle chases a 180-degree flip every couple of metres; buzzing along
        // with it would be the loudest possible way to be wrong.
        guard !isAtKaaba else { return }

        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastHapticTime >= 0.08 else { return }

        let delta = shortestDelta(from: lastAngle, to: newAngle)
        let absoluteDelta = abs(delta)
        let distance = angularDistance(newAngle, 0)
        let threshold = max(2.0, min(8.0, distance / 3.0))

        guard absoluteDelta >= threshold else { return }

        // The success tap is a claim of alignment in its own right - the one cue a user feels without
        // looking - so it is gated on the same trust as the words, not on the angle alone.
        if distance <= max(5, alignmentTolerance), isTrustworthy {
            notify.notificationOccurred(.success)
            notify.prepare()
            if !notedAlignment {
                // Finding the Qibla is a small win for the review prompt. Only remembered, never
                // asked about here: whoever is turning the phone is about to pray.
                notedAlignment = true
                AppReviewManager.shared.bank(.small)
            }
        } else {
            let intensity = CGFloat(distance <= 20 ? 0.25 : 0.15)
            impact.impactOccurred(intensity: intensity)
            impact.prepare()
        }

        withAnimation {
            lastHapticTime = now
            lastAngle = newAngle
        }
    }
    #endif
}

// MARK: - The compass, drawn

/// What to do, how sure the compass is, and what would make it surer.
private struct QiblaWords: View {
    let turn: String
    let detail: String?
    let hint: String?
    let isLarge: Bool
    var turnColor: Color = .primary

    /// The lines wrap at large text rather than shrinking and then cutting (Abu, 2026-12-10: "it's
    /// chopped").
    var body: some View {
        VStack(spacing: isLarge ? 4 : 2) {
            Text(turn)
                .font(isLarge ? .title2.weight(.semibold) : .caption2.weight(.semibold))
                .foregroundStyle(turnColor)
            if let detail {
                Text(detail)
                    .font(isLarge ? .subheadline : .caption2)
                    .foregroundStyle(.secondary)
            }
            if let hint {
                Text(hint.localizedDigits)
                    .font(isLarge ? .footnote : .caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }
}

/// The dial's face and rim. The accent comes up in it as the phone comes round to the Qiblah.
struct QiblaFace: View, Equatable {
    @Environment(\.appearance) private var appearance

    let size: CGFloat
    let accent: Color
    /// 0 a long way off, 1 facing the Kaaba (`QiblaView.alignmentScore`, in steps).
    let closeness: Double

    static func == (a: QiblaFace, b: QiblaFace) -> Bool {
        a.size == b.size && a.closeness == b.closeness && a.accent == b.accent
    }

    /// The rim's width, which the turn arc runs along.
    static func rim(_ size: CGFloat) -> CGFloat { max(size * 0.014, 1.5) }

    @ViewBuilder
    private var ground: some View {
        #if os(iOS)
        if appearance.flattenMaterials {
            Circle().fill(Color(UIColor.secondarySystemBackground).opacity(0.7))
        } else {
            Circle().fill(.ultraThinMaterial)
        }
        #else
        Circle().fill(Color.white.opacity(0.12))
        #endif
    }

    var body: some View {
        let rim = Self.rim(size)
        ZStack {
            ground
                .softShadow(color: .black.opacity(0.16), radius: max(1, size * 0.05), y: max(0.5, size * 0.02))

            // A shallow dish: a little darker toward the rim.
            Circle().fill(RadialGradient(colors: [Color.primary.opacity(0), Color.primary.opacity(0.08)],
                                         center: .center, startRadius: size * 0.15, endRadius: size * 0.5))
            Circle().fill(RadialGradient(colors: [accent.opacity(0.30), accent.opacity(0.06)],
                                         center: .center, startRadius: 0, endRadius: size * 0.5))
                .opacity(closeness)

            Circle().strokeBorder(LinearGradient(colors: [Color.primary.opacity(0.45), Color.primary.opacity(0.18)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: rim)
            Circle().strokeBorder(accent, lineWidth: rim)
                .opacity(closeness)
        }
        .frame(width: size, height: size)
    }
}

/// The compass scale round the dial, and the eight-pointed star inside it, whose points are the eight
/// winds. Drawn with north at the top and turned as one; `Equatable`, so a heading only turns it.
struct QiblaScale: View, Equatable {
    let size: CGFloat

    var body: some View {
        Canvas { context, canvas in
            let middle = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            func at(_ degrees: Double, _ radius: CGFloat) -> CGPoint {
                let angle = degrees * .pi / 180
                return CGPoint(x: middle.x + CGFloat(sin(angle)) * radius, y: middle.y - CGFloat(cos(angle)) * radius)
            }

            for turn in [0.0, 45.0] {
                var square = Path()
                square.addLines((0..<4).map { at(turn + Double($0) * 90, size * 0.325) })
                square.closeSubpath()
                context.stroke(square, with: .color(.primary.opacity(0.10)),
                               style: StrokeStyle(lineWidth: max(size * 0.0045, 0.75), lineJoin: .round))
            }

            let isFine = size >= 200
            let outer = size * 0.464
            for degrees in stride(from: 0, to: 360, by: isFine ? 3 : 10) {
                // On the row's dial the letters stand where these four would be.
                if !isFine, degrees % 90 == 0 { continue }
                let isMajor = degrees % 30 == 0
                var mark = Path()
                mark.move(to: at(Double(degrees), outer))
                mark.addLine(to: at(Double(degrees), outer - size * (isMajor ? 0.036 : 0.020)))
                context.stroke(mark, with: .color(.primary.opacity(isMajor ? 0.60 : 0.25)),
                               style: StrokeStyle(lineWidth: isMajor ? max(size * 0.006, 1) : max(size * 0.0035, 0.75), lineCap: .round))
            }
        }
        .frame(width: size, height: size)
    }
}

/// The needle: two faces meeting along its spine, one in the light and one out of it, on a pin. It points
/// at the Kaaba, which sits at its tip.
private struct QiblaNeedle: View {
    let size: CGFloat
    let isSmall: Bool
    let tint: Color

    var body: some View {
        ZStack {
            ZStack {
                QiblaNeedleFace(isRight: false).fill(tint)
                QiblaNeedleFace(isRight: true).fill(tint.opacity(0.6))
            }
            .frame(width: size * (isSmall ? 0.22 : 0.10), height: size * (isSmall ? 0.46 : 0.37))
            .softShadow(color: .black.opacity(0.22), radius: max(0.5, size * 0.012), y: size * 0.006)
            .offset(y: size * (isSmall ? 0.155 : 0.06))

            if !isSmall {
                Circle()
                    .fill(tint)
                    .overlay(Circle().fill(Self.hole).padding(size * 0.010))
                    .frame(width: size * 0.042, height: size * 0.042)
            }
        }
        .frame(width: size, height: size)
    }

    private static var hole: Color {
        #if os(iOS)
        Color(UIColor.systemBackground)
        #else
        Color.black
        #endif
    }
}

/// One face of the needle: from the tip down to a swallow tail.
private struct QiblaNeedleFace: Shape {
    let isRight: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: isRight ? rect.maxX : rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.20))
        path.closeSubpath()
        return path
    }
}

/// The notch at the top of the dial, pointing down into it.
private struct QiblaNotch: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// The Kaaba, drawn: seen from its Black Stone corner, with the gold band round the cloth and the door on
/// the wall to the right of it. One drawing for every size. Under 34 points it keeps what can still be
/// seen (the roof, the band, the door), and above that the writing on the band, the lamps under it, the
/// Black Stone in its silver and the marble at the foot come in (icons.md: "Create a recognizable, highly
/// simplified design").
struct KaabaMark: View, Equatable {
    let size: CGFloat

    var body: some View {
        Canvas { context, canvas in
            Self.draw(in: context, side: min(canvas.width, canvas.height))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private static func draw(in context: GraphicsContext, side: CGFloat) {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * side, y: y * side) }
        let back = at(0.5, 0.045), left = at(0.09, 0.205), right = at(0.91, 0.205), corner = at(0.5, 0.375)
        let height = 0.555 * side
        let isDetailed = side >= 34

        /// A point on the wall that runs from the near corner to `far`: `u` along it, `v` down from the roof.
        func wall(_ far: CGPoint, _ u: CGFloat, _ v: CGFloat) -> CGPoint {
            CGPoint(x: corner.x + (far.x - corner.x) * u,
                    y: corner.y + (far.y - corner.y) * u + height * (1 - 0.075 * u) * v)
        }
        func shape(_ points: [CGPoint]) -> Path {
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            return path
        }
        func patch(_ far: CGPoint, _ u: ClosedRange<CGFloat>, _ v: ClosedRange<CGFloat>) -> Path {
            shape([wall(far, u.lowerBound, v.lowerBound), wall(far, u.upperBound, v.lowerBound),
                   wall(far, u.upperBound, v.upperBound), wall(far, u.lowerBound, v.upperBound)])
        }
        func grey(_ from: Double, _ to: Double) -> Gradient { Gradient(colors: [Color(white: from), Color(white: to)]) }
        let gold = Gradient(colors: [Color(red: 1.00, green: 0.87, blue: 0.52), Color(red: 0.86, green: 0.62, blue: 0.22)])
        let shadedGold = Gradient(colors: [Color(red: 0.90, green: 0.70, blue: 0.33), Color(red: 0.66, green: 0.45, blue: 0.14)])
        let engraving = Color(red: 0.45, green: 0.29, blue: 0.06).opacity(0.75)

        // A pale edge all round, so the black cloth stands off a dark dial.
        context.stroke(shape([back, right, wall(right, 1, 1), wall(right, 0, 1), wall(left, 1, 1), left]),
                       with: .color(.white.opacity(0.42)), style: StrokeStyle(lineWidth: max(side * 0.035, 1), lineJoin: .round))

        // The two walls, the right one in the light, and the roof.
        context.fill(patch(left, 0...1, 0...1),
                     with: .linearGradient(grey(0.17, 0.045), startPoint: wall(left, 0.2, 0), endPoint: wall(left, 0.7, 1)))
        context.fill(patch(right, 0...1, 0...1),
                     with: .linearGradient(grey(0.30, 0.11), startPoint: wall(right, 0.2, 0), endPoint: wall(right, 0.8, 1)))
        context.fill(shape([back, right, corner, left]),
                     with: .linearGradient(grey(0.80, 0.55), startPoint: back, endPoint: corner))
        if isDetailed {
            // The roof lies a little below the top of its walls.
            let middle = CGPoint(x: (back.x + corner.x) / 2, y: (back.y + corner.y) / 2)
            context.fill(shape([back, right, corner, left].map {
                CGPoint(x: middle.x + ($0.x - middle.x) * 0.86, y: middle.y + ($0.y - middle.y) * 0.86)
            }), with: .color(Color(white: 0.47)))
        }

        for (far, metal) in [(left, shadedGold), (right, gold)] {
            let band: ClosedRange<CGFloat> = isDetailed ? 0.185...0.305 : 0.18...0.36
            context.fill(patch(far, 0...1, band),
                         with: .linearGradient(metal, startPoint: wall(far, 0, 0.2), endPoint: wall(far, 1, 0.3)))
            guard isDetailed else { continue }
            for index in 0..<9 {
                let u = 0.06 + CGFloat(index) * 0.104, inset: CGFloat = index % 3 == 1 ? 0.016 : 0.032
                context.fill(patch(far, u...(u + 0.06), (0.208 + inset)...(0.282 - inset * 0.4)),
                             with: .color(Color(red: 0.25, green: 0.15, blue: 0.02).opacity(0.43)))
            }
            for index in 0..<5 {
                let u = 0.07 + CGFloat(index) * 0.185
                context.fill(patch(far, u...(u + 0.10), 0.355...0.395),
                             with: .linearGradient(metal, startPoint: wall(far, 0, 0.35), endPoint: wall(far, 1, 0.4)))
            }
        }

        // The door, raised off the ground.
        context.fill(patch(right, 0.20...0.47, 0.50...0.90),
                     with: .linearGradient(gold, startPoint: wall(right, 0.2, 0.5), endPoint: wall(right, 0.47, 0.9)))
        if isDetailed {
            context.stroke(patch(right, 0.235...0.435, 0.54...0.87), with: .color(engraving), lineWidth: side * 0.008)
            var leaves = Path()
            leaves.move(to: wall(right, 0.335, 0.54))
            leaves.addLine(to: wall(right, 0.335, 0.87))
            context.stroke(leaves, with: .color(engraving), lineWidth: side * 0.008)

            context.fill(patch(left, 0...1, 0.965...1), with: .color(Color(white: 0.62)))
            context.fill(patch(right, 0...1, 0.965...1), with: .color(Color(white: 0.82)))
        }

        var edge = Path()
        edge.move(to: corner)
        edge.addLine(to: wall(right, 0, 1))
        context.stroke(edge, with: .color(.white.opacity(0.16)), lineWidth: max(side * 0.010, 0.5))

        if isDetailed {
            let stone = wall(right, 0, 0.80), radius = side * 0.024
            func oval(_ scale: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: stone.x - radius * scale, y: stone.y - radius * 1.25 * scale,
                                       width: radius * 2 * scale, height: radius * 2.5 * scale))
            }
            context.fill(oval(1), with: .color(Color(white: 0.86)))
            context.fill(oval(0.55), with: .color(Color(white: 0.08)))
        }
    }
}

/// Holds the compass against the phone's own turning, which its gyroscope feels without a magnet. While the two
/// agree the compass is followed. When it stops answering, the turning carries the direction on from the last
/// heading that did agree, so the needle keeps moving, and nothing is claimed from it.
///
/// Abu, 2026-12-22: "in a car sometimes it freezes". From iOS 26 a phone in a moving car is told the CAR's
/// direction as its heading, whichever way the phone is turned, until the car stops (developer.apple.com/forums/
/// thread/805212). Those headings still arrive, still call themselves accurate and still move when the road
/// bends, so a heading that moves proves nothing: it has to move as the phone does. A car's metal can also
/// leave no valid heading at all.
///
/// It never touches a compass that works: every heading is still drawn as it comes (see `LocalQiblaCompass`).
struct CompassFollow {
    /// How far the phone turns before an answer is owed, and how far off the answer has to be.
    private static let turn: Double = 40
    /// A heading this near to where the phone's turning puts it is following.
    private static let close: Double = 20
    /// Seconds a mismatch has to last.
    private static let patience: TimeInterval = 1
    /// Degrees a second. A heading trails a turn quicker than `quick`, so nothing is judged in one; a hand
    /// under `slow` has stopped turning, and under `still` is holding still.
    private static let (quick, slow, still): (Double, Double, Double) = (60, 20, 5)
    /// Seconds without one valid reading, once there has been one and before.
    private static let silence: (after: TimeInterval, before: TimeInterval) = (1.5, 4)

    /// The compass is not following the phone, or has nothing valid to say.
    private(set) var isLost = false

    /// The last valid heading, and whether the latest reading was one.
    private var heading: Double?
    private var isValid = false
    /// The last heading the phone's turning agreed with, and how far it has turned since, clockwise.
    private var anchor: Double?
    private var turned: Double = 0

    private var stillFor: TimeInterval = 0
    private var slowFor: TimeInterval = 0
    /// Just found, in the middle of a turn: the turning is counted afresh once the hand slows.
    private var isFresh = false
    private var offFor: TimeInterval = 0
    private var silentFor: TimeInterval = 0

    /// While lost: the stretch of turning the heading has stayed close through, and the last second of
    /// turning, each with what the heading was ahead of it.
    private var lostToSilence = false
    private var followed: ClosedRange<Double>?
    private var lastSecond: [(age: TimeInterval, turned: Double, lead: Double)] = []

    /// Where the phone points by its own turning. Nil before the first heading.
    var carried: Double? { anchor.map { Self.wrapped($0 + turned) } }

    /// A reading landed; nil is one Core Location calls invalid.
    mutating func read(_ degrees: Double?) {
        guard let degrees else { isValid = false; return }
        heading = degrees
        isValid = true
        silentFor = 0
        if anchor == nil || (isLost && lostToSilence) { settle() }
    }

    /// The phone turned about the vertical, clockwise from above, over `seconds`.
    mutating func turn(by degrees: Double, in seconds: TimeInterval) {
        turned += degrees
        guard isValid, let heading, let carried else {
            silentFor += seconds
            if silentFor >= (anchor == nil ? Self.silence.before : Self.silence.after), !isLost { lose(toSilence: true) }
            return
        }
        // How far the heading is ahead of the phone's own turning.
        let lead = Self.signed(heading - carried), off = abs(lead), far = abs(turned)
        guard !isLost else {
            if follows(lead: lead, seconds: seconds) { settle(); isFresh = true }
            return
        }
        let rate = abs(degrees) / seconds
        stillFor = rate < Self.still ? stillFor + seconds : 0
        slowFor = rate < Self.slow ? slowFor + seconds : 0
        if isFresh {
            if slowFor >= Self.patience / 2 { settle() }
            return
        }
        // Half the turn as well, so a compass bent a little by the furniture is not called lost.
        let share = min(far, 180) / 2
        if far >= Self.turn, off >= max(Self.turn, share) {
            if rate < Self.quick { offFor += seconds }
            if offFor >= Self.patience { lose(toSilence: false) }
            return
        }
        offFor = 0
        // At rest a heading that moved by itself was correcting itself: it is right and the turning starts
        // over. So does one that has followed a whole turn. A smaller turn it did not answer is kept, or many
        // small ones would never add up.
        let isAtRest = stillFor >= Self.patience && (far < Self.close || off < max(Self.close, share))
        if isAtRest || (far >= Self.turn && off <= Self.close / 2) { settle() }
    }

    /// Whether a lost compass has shown that it follows the phone again: it stays close through a turn, or
    /// answers one quicker than a car can make, wherever it says that turn was (its last heading may itself
    /// have been the car's).
    private mutating func follows(lead: Double, seconds: TimeInterval) -> Bool {
        let turn = Self.turn + 5
        if abs(lead) <= Self.close {
            let range = followed ?? turned...turned
            followed = min(range.lowerBound, turned)...max(range.upperBound, turned)
        } else {
            followed = nil
        }
        lastSecond = lastSecond.map { ($0.age + seconds, $0.turned, $0.lead) }.filter { $0.age <= 1 }
        defer { lastSecond.append((0, turned, lead)) }
        if let followed, followed.upperBound - followed.lowerBound >= turn { return true }
        return lastSecond.contains {
            abs(turned - $0.turned) >= turn && abs(Self.signed(lead - $0.lead)) <= Self.close * 0.75
        }
    }

    private mutating func lose(toSilence: Bool) {
        isLost = true
        lostToSilence = toSilence
        followed = nil
        lastSecond = []
    }

    /// The heading is right: the turning is counted from it.
    private mutating func settle() {
        isLost = false
        anchor = heading
        isFresh = false
        (turned, stillFor, slowFor, offFor, silentFor) = (0, 0, 0, 0, 0)
    }

    static func wrapped(_ degrees: Double) -> Double {
        let rest = degrees.truncatingRemainder(dividingBy: 360)
        return rest < 0 ? rest + 360 : rest
    }

    /// The short way round, -180 to 180.
    static func signed(_ degrees: Double) -> Double { wrapped(degrees + 180) - 180 }
}

/// Turns heading samples into the needle angle.
///
/// Every sample is smoothed and published, as the compass did before the 2026-09-04 performance pass.
/// That pass and its two follow-ups added a heading filter, a sample-rate gate, a publish gate and the
/// system calibration prompt. Each one made the needle worse: it froze short of the Qibla, stepped
/// instead of turning, or a figure-eight sheet covered the Adhan tab. All four are gone on purpose (Abu,
/// 2026-09-23: "worked perfectly before"); do not bring them back to save body evaluations. A sample
/// costs one `QiblaView` body, and the face is diffed out by the quantized alignment score, so only the
/// needle, the Kaaba and the scale move.
final class LocalQiblaCompass: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var direction: Double = 0

    /// True once a usable heading has actually landed. `direction` starts at 0 and 0 means "aligned",
    /// so without this flag a compass that has never received a sample (no magnetometer, an
    /// uncalibrated one, or no location to compute a bearing from) draws as a perfect alignment.
    /// It stays true through `stop()`: a compass that scrolls or tabs away and comes back keeps its
    /// last reading until the next sample, instead of flashing "Waiting for the compass" every time.
    @Published private(set) var hasHeading = false

    /// Core Location's own error estimate for the last accepted sample, in degrees (`CLHeading`'s
    /// `headingAccuracy`: the needle may be off by up to this much either way).
    ///
    /// This used to be read only as a sign check and thrown away, so a sample known to be +-40 degrees
    /// out drew exactly the same confident needle as a +-3 degree one, and "You are facing the Kaaba"
    /// appeared inside a hardcoded 1 degree either way. 1 degree is finer than any phone magnetometer
    /// can resolve, so the claim was never the sensor's to make: near a laptop, a car dashboard, a
    /// magnetic case or a speaker it was routinely confident and wrong. Published so the view can widen
    /// the alignment claim to what the hardware actually supports and say when it cannot be trusted.
    ///
    /// Quantized to whole degrees: it feeds text and a tolerance, and the raw value jitters on every
    /// sample, which would republish this object 10+ times a second for a string that never changes.
    @Published private(set) var accuracyDegrees: Double?

    /// The heading does not follow the phone (`CompassFollow`): the needle goes by the phone's own turning until
    /// it does again, and nothing may be claimed from it.
    @Published private(set) var isLost = false
    private var follow = CompassFollow()
    #if os(iOS)
    private let motion = CMMotionManager()
    /// The rate of turn in the last motion sample, in degrees a second.
    private var lastTurn: (time: TimeInterval, rate: Double)?
    private var lastHeadingAt: TimeInterval = 0
    #endif

    private let locationManager = CLLocationManager()
    private let locationProvider: () -> Location?
    private var started = false
    /// The Qibla bearing for the last coordinate it was computed for.
    private var cachedBearing: (latitude: Double, longitude: Double, degrees: Double)?

    /// The bearing `direction` is measured from, so the dial can place north at `direction - bearing`
    /// (the needle's own smoothing then carries the letters too). Not published: it moves only with the
    /// location, and every heading sample republishes `direction` anyway.
    var bearingDegrees: Double? { cachedBearing?.degrees }
    /// Continuous (unwrapped) low-pass accumulator of the heading→qibla delta. Published `direction`
    /// is this normalized to 0..<360. Smoothing here keeps the needle sharp but free of compass jitter.
    private var smoothedDelta: Double?

    /// True minus magnetic heading, read off the last sample that carried a true heading, and the
    /// place it was read at. Shared by every compass for the life of the process.
    private struct Declination {
        let degrees: Double
        let latitude: Double
        let longitude: Double

        /// Declination changes by about a degree every 100 to 200 km, so one reading serves a region.
        func covers(latitude: Double, longitude: Double) -> Bool {
            abs(self.latitude - latitude) <= 1 && abs(self.longitude - longitude) <= 1
        }
    }
    private static var learnedDeclination: Declination?

    /// Ends this compass's own coarse location lookup (see `geographicHeading`) if it runs out of
    /// time. Non-nil exactly while that lookup is running.
    private var declinationLookupTimeout: DispatchWorkItem?
    /// Set when a lookup ran out of time without a true heading, so it is not retried on every
    /// sample. `stop()` clears it.
    private var declinationLookupGaveUp = false
    private static let declinationLookupLimit: TimeInterval = 30

    #if os(iOS)
    /// Uptime of the last interface-orientation read (see `refreshHeadingOrientationIfDue`).
    private var lastOrientationCheck: TimeInterval = 0
    #endif

    init(locationProvider: @escaping () -> Location?) {
        self.locationProvider = locationProvider
        super.init()
        locationManager.delegate = self
        // Take every heading sample and do our own smoothing: a steadier, sharper needle than letting
        // Core Location drop sub-degree changes.
        locationManager.headingFilter = kCLHeadingFilterNone
        #if os(iOS)
        applyHeadingOrientation()
        #else
        locationManager.headingOrientation = .portrait
        #endif
    }

    func start() {
        #if DEBUG
        // The simulator has no magnetometer, so nothing on the dial that waits for a heading ever draws
        // there. `-fakeHeading 30` (degrees true) pins one for screenshots, and `-fakeHeadingAccuracy 40`
        // how far off it says it may be (past 15 the calibration hint shows). `-fakeCompassLost 1` loses it.
        if let fake = UserDefaults.standard.string(forKey: "fakeHeading").flatMap(Double.init),
           let location = usableLocation() {
            var target = qiblaBearing(latitude: location.latitude, longitude: location.longitude) - fake
            target.formTruncatingRemainder(dividingBy: 360)
            if target < 0 { target += 360 }
            direction = target
            accuracyDegrees = UserDefaults.standard.string(forKey: "fakeHeadingAccuracy").flatMap(Double.init) ?? 5
            isLost = UserDefaults.standard.bool(forKey: "fakeCompassLost")
            hasHeading = true
            return
        }
        #endif
        guard !started, CLLocationManager.headingAvailable() else { return }
        started = true
        #if os(iOS)
        // Re-read here, not only in `init`: at init time the window scene is often not yet
        // foregroundActive, and the orientation may have changed while the compass was stopped.
        applyHeadingOrientation()
        #endif
        locationManager.startUpdatingHeading()
        #if os(iOS)
        followTurning()
        #endif
    }

    func stop() {
        guard started else { return }
        started = false
        endDeclinationLookup()
        declinationLookupGaveUp = false
        locationManager.stopUpdatingHeading()
        #if os(iOS)
        motion.stopDeviceMotionUpdates()
        #endif
        follow = CompassFollow()
        if isLost { isLost = false }
    }

    #if os(iOS)
    /// Follows the phone's own turning beside the compass, at every size: ten times a second while the compass
    /// answers, thirty while the needle goes by it.
    private func followTurning() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        lastTurn = nil
        motion.deviceMotionUpdateInterval = 0.1
        motion.startDeviceMotionUpdates(to: .main) { [weak self] sample, _ in
            guard let self, self.started, let sample else { return }
            // About the vertical, whichever way the phone is held. Gravity points down and a turn is counted
            // by the right hand, so clockwise from above, the way a heading grows, is positive.
            let spin = sample.rotationRate, down = sample.gravity
            let rate = (spin.x * down.x + spin.y * down.y + spin.z * down.z) * 180 / .pi
            self.phoneTurned(rate: rate, at: sample.timestamp)
        }
    }

    private func phoneTurned(rate: Double, at time: TimeInterval) {
        defer { lastTurn = (time, rate) }
        guard let last = lastTurn, time > last.time else { return }
        let seconds = time - last.time
        guard seconds < 1 else {
            // The app was away, and the phone may have turned unseen.
            follow = CompassFollow()
            publishLost()
            return
        }
        follow.turn(by: (last.rate + rate) / 2 * seconds, in: seconds)
        publishLost()
        guard isLost, let magnetic = follow.carried, let location = usableLocation() else { return }
        let declination = Self.learnedDeclination.flatMap {
            $0.covers(latitude: location.latitude, longitude: location.longitude) ? $0.degrees : nil
        } ?? 0
        point(at: qiblaBearing(latitude: location.latitude, longitude: location.longitude) - magnetic - declination)
    }
    #endif

    private func publishLost() {
        guard isLost != follow.isLost else { return }
        isLost = follow.isLost
        #if os(iOS)
        motion.deviceMotionUpdateInterval = isLost ? 1.0 / 30 : 0.1
        // Not one reading while the phone turned: the updates themselves have stopped.
        guard isLost, ProcessInfo.processInfo.systemUptime - lastHeadingAt > 1 else { return }
        locationManager.stopUpdatingHeading()
        locationManager.startUpdatingHeading()
        #endif
    }

    #if os(iOS)
    /// CoreLocation reports a heading relative to the TOP OF THE DEVICE, so `headingOrientation` has
    /// to say which edge that is. Pinned to `.portrait`, a landscape window (iPhone landscape, any iPad
    /// orientation) put the needle a flat 90 degrees off while every number still looked plausible.
    ///
    /// Mapped from the INTERFACE orientation (what the user is actually looking at) rather than the
    /// device one, and the two are inverted for the landscapes: `UIInterfaceOrientation.landscapeLeft`
    /// IS `UIDeviceOrientation.landscapeRight`, and `CLDeviceOrientation` follows the device.
    static func headingOrientation(for interface: UIInterfaceOrientation) -> CLDeviceOrientation {
        switch interface {
        case .portraitUpsideDown: return .portraitUpsideDown
        case .landscapeLeft: return .landscapeRight
        case .landscapeRight: return .landscapeLeft
        default: return .portrait
        }
    }

    /// The frontmost scene's interface orientation, or nil when no scene is frontmost (Control Center,
    /// the app switcher) or it reports unknown. Nil keeps the current frame instead of guessing portrait.
    private static func activeInterfaceOrientation() -> UIInterfaceOrientation? {
        let orientation = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?
            .interfaceOrientation
        guard let orientation, orientation != .unknown else { return nil }
        return orientation
    }

    /// Points `headingOrientation` at the edge that is currently the top of the screen. Returns true
    /// when the frame changed, so the caller can drop the sample in hand.
    @discardableResult
    private func applyHeadingOrientation() -> Bool {
        lastOrientationCheck = ProcessInfo.processInfo.systemUptime
        guard let interface = Self.activeInterfaceOrientation() else { return false }
        let wanted = Self.headingOrientation(for: interface)
        guard locationManager.headingOrientation != wanted else { return false }
        locationManager.headingOrientation = wanted
        // The low-pass accumulator holds a delta measured in the OLD frame. Kept, it would walk the
        // needle across the 90 degrees instead of the frame simply changing under it; dropped, the
        // next sample re-seeds it (see `point(at:)`). The heading jumps with the frame as well, and the
        // phone did not turn.
        smoothedDelta = nil
        follow = CompassFollow()
        return true
    }

    /// Re-reads the orientation from the heading callback, at most twice a second. This replaced a
    /// device-orientation observer: that notification can arrive before the window scene reports its
    /// new interface orientation, so the observer read the OLD one and could leave the needle 90
    /// degrees off in portrait after a turn through landscape, until something else rotated.
    private func refreshHeadingOrientationIfDue() -> Bool {
        guard ProcessInfo.processInfo.systemUptime - lastOrientationCheck >= 0.5 else { return false }
        return applyHeadingOrientation()
    }
    #endif

    /// The app-wide "no fix yet" sentinel is (1000, 1000). `Qibla(coordinates:)` happily returns a
    /// bearing for it, which drew a needle that moved and looked alive while pointing at nothing.
    private func usableLocation() -> Location? {
        guard let location = locationProvider(),
              Self.isUsable(latitude: location.latitude, longitude: location.longitude) else { return nil }
        return location
    }

    /// A coordinate the compass may compute from: the app-wide "no fix yet" sentinel is (1000, 1000),
    /// and `Qibla(coordinates:)` returns a plausible-looking bearing for it.
    static func isUsable(latitude: Double, longitude: Double) -> Bool {
        abs(latitude) <= 90 && abs(longitude) <= 180
    }

    private func qiblaBearing(latitude: Double, longitude: Double) -> Double {
        if let cachedBearing, cachedBearing.latitude == latitude, cachedBearing.longitude == longitude {
            return cachedBearing.degrees
        }
        let degrees = Qibla(coordinates: Coordinates(latitude: latitude, longitude: longitude)).direction
        cachedBearing = (latitude, longitude, degrees)
        return degrees
    }

    /// The heading from true north, which is what the Qibla bearing is measured from.
    ///
    /// Apple documents `trueHeading` as valid only while the same location manager is also delivering
    /// location updates; otherwise it is -1 and the magnetic heading is off by the local declination
    /// (more than 10 degrees across much of North America). This manager never turned location on,
    /// so the needle could depend on unrelated location activity: true north while the old 25 s GPS
    /// burst ran, magnetic after it, and a swing of the full declination at each switch. Fewer bursts
    /// since 2026-09-04 made the magnetic side the common one.
    ///
    /// Now a true heading is used and its declination remembered. Without one, the magnetic heading
    /// plus that declination. With neither, a short coarse location lookup on this manager (cell and
    /// Wi-Fi accuracy, not the GPS) until a true heading lands, and the raw magnetic heading meanwhile.
    private func geographicHeading(_ heading: CLHeading, latitude: Double, longitude: Double) -> Double {
        if heading.trueHeading >= 0 {
            Self.learnedDeclination = Declination(
                degrees: Self.signedDegrees(heading.trueHeading - heading.magneticHeading),
                latitude: latitude,
                longitude: longitude
            )
            endDeclinationLookup()
            return heading.trueHeading
        }
        if let learned = Self.learnedDeclination, learned.covers(latitude: latitude, longitude: longitude) {
            return Self.normalizedDegrees(heading.magneticHeading + learned.degrees)
        }
        beginDeclinationLookupIfNeeded()
        return heading.magneticHeading
    }

    private func beginDeclinationLookupIfNeeded() {
        guard started, declinationLookupTimeout == nil, !declinationLookupGaveUp else { return }
        let status = locationManager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else { return }
        locationManager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        locationManager.startUpdatingLocation()
        // Bounded: a device that never reports a true heading must not keep location running.
        let timeout = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.endDeclinationLookup()
            self.declinationLookupGaveUp = true
        }
        declinationLookupTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.declinationLookupLimit, execute: timeout)
    }

    private func endDeclinationLookup() {
        guard let timeout = declinationLookupTimeout else { return }
        timeout.cancel()
        declinationLookupTimeout = nil
        locationManager.stopUpdatingLocation()
    }

    static func normalizedDegrees(_ value: Double) -> Double {
        var degrees = value.truncatingRemainder(dividingBy: 360)
        if degrees < 0 { degrees += 360 }
        return degrees
    }

    static func signedDegrees(_ value: Double) -> Double {
        var degrees = value.truncatingRemainder(dividingBy: 360)
        if degrees > 180 { degrees -= 360 } else if degrees < -180 { degrees += 360 }
        return degrees
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        // A negative `headingAccuracy` means the reading is invalid, so the needle must not move -
        // but the LAST estimate has to be retired with it. Left standing it would keep vouching for
        // a frozen needle: `hasHeading` stays true by design across a stop, so the view would read a
        // stale "+-3 degrees" and go on claiming the Kaaba from a sample that no longer exists.
        #if os(iOS)
        lastHeadingAt = ProcessInfo.processInfo.systemUptime
        #endif
        guard newHeading.headingAccuracy >= 0 else {
            follow.read(nil)
            if accuracyDegrees != nil { accuracyDegrees = nil }
            return
        }
        #if os(iOS)
        // A new frame makes this sample meaningless (it was measured against the old top edge); the
        // next one re-seeds the low-pass.
        if refreshHeadingOrientationIfDue() { publishLost(); return }
        #endif
        follow.read(newHeading.magneticHeading)
        publishLost()
        guard let location = usableLocation() else { return }

        let heading = geographicHeading(newHeading, latitude: location.latitude, longitude: location.longitude)

        if !hasHeading { hasHeading = true }

        // Whole degrees only, so a jittering estimate does not republish the string and the tolerance
        // on every sample. Rounded UP: the tolerance derived from this must never claim the sample is
        // better than Core Location says it is.
        let quantizedAccuracy = newHeading.headingAccuracy.rounded(.up)
        if accuracyDegrees != quantizedAccuracy { accuracyDegrees = quantizedAccuracy }

        // Lost, the needle goes by the phone's own turning (`phoneTurned`).
        guard !isLost else { return }
        point(at: qiblaBearing(latitude: location.latitude, longitude: location.longitude) - heading)
    }

    /// Moves the needle towards the Qiblah at `angle` from straight ahead.
    private func point(at angle: Double) {
        let target = Self.normalizedDegrees(angle)
        guard let current = smoothedDelta else {
            smoothedDelta = target
            direction = target
            return
        }

        // Move along the shortest arc so crossing north never spins the needle the long way around.
        var diff = target - current
        diff.formTruncatingRemainder(dividingBy: 360)
        if diff > 180 { diff -= 360 } else if diff < -180 { diff += 360 }

        // Adaptive low-pass: snap quickly on real turns, damp tiny jitter for a steady needle.
        let magnitude = abs(diff)
        let alpha: Double = magnitude > 45 ? 0.55 : (magnitude > 12 ? 0.32 : 0.16)
        let updated = current + diff * alpha
        smoothedDelta = updated

        var normalized = updated.truncatingRemainder(dividingBy: 360)
        if normalized < 0 { normalized += 360 }
        direction = normalized
    }

    /// The declination lookup's fixes. They exist only so Core Location can fill `trueHeading`; the
    /// app's location still comes from `Settings`, which owns the commits, the city and prayer times.
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    deinit {
        stop()
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        List {
            QiblaView(size: 160)
                .padding()
        }
        .applyConditionalListStyle(disableNowPlayingInset: true)
    }
}
