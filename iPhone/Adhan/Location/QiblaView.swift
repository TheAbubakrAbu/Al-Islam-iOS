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

    /// The compass, and how often it wakes this view (`QiblaCompassFeed`): at every reading, or only when
    /// something drawn in steps changes, where the needle is turned outside SwiftUI (`QiblaLayerNeedle`).
    @StateObject private var feed: QiblaCompassFeed
    private var compass: LocalQiblaCompass { feed.compass }

    /// One entry, keyed on the coordinate: the distance is read on every render of the info card and
    /// the coordinate changes a few times a day. Was a `@State` pair written from inside `body`
    /// through `DispatchQueue.main.async`, i.e. a render that scheduled another render.
    private static var distanceMemo: (latitude: Double, longitude: Double, miles: Double)?

    /// Whether THIS compass is the one that started the GPS refinement burst. See `endRefinementIfStarted`.
    @State private var startedRefinement = false

    @Environment(\.scenePhase) private var scenePhase
    /// On screen when the app left it, so its compass starts again when the app comes back.
    @State private var restsInBackground = false
    /// A full-screen picture stands over this compass (the Adhan tab's row under the sky, the moon, the
    /// globe or the full-screen compass). Nothing makes a row disappear when a cover goes over it, so its
    /// own heading and motion sensors ran on under a picture nobody could see through (2026-12-26).
    let isCovered: Bool
    /// Running when the cover came, so it starts again when the cover goes.
    @State private var restsUnderCover = false

    #if os(iOS)
    @State private var lastAngle: Double = 0
    @State private var lastHapticTime: TimeInterval = 0
    @State private var impact = UIImpactFeedbackGenerator(style: .light)
    private let notify = UINotificationFeedbackGenerator()
    /// The review prompt (AppReview.swift) is told once per compass that the Qibla was found.
    @State private var notedAlignment = false
    #endif

    init(size: CGFloat = 50, showsDistance: Bool = true, isCovered: Bool = false) {
        self.size = size
        self.showsDistance = showsDistance
        self.isCovered = isCovered
        _feed = StateObject(wrappedValue: QiblaCompassFeed(
            LocalQiblaCompass { Self.aircraft ?? Settings.shared.currentLocation },
            layersTurn: QiblaLayerNeedle.inUse(size: size)))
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
    /// `QiblaViewer`). Only this one is worth a GPS refinement burst. Asked of a size, not of the view:
    /// when the size changes it is the new one that matters (`configureCompass`).
    private static func isExpanded(_ size: CGFloat) -> Bool { size > 50 }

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
            if hasUsableLocation { return String(localized: "Waiting for the compass\u{2026}") }
            // Refused, none is on its way (2026-12-26).
            let status = Settings.locationManager.authorizationStatus
            return status == .denied || status == .restricted ? String(localized: "Location is off")
                                                              : String(localized: "Waiting for your location\u{2026}")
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

        // The Earth tile's own measure (`GlanceCard.metersToKaaba`), so the two print one distance (2026-12-26).
        let miles = CLLocation(latitude: currentLocation.latitude, longitude: currentLocation.longitude)
            .distance(from: CLLocation(latitude: Self.kaabaCoordinate.latitude,
                                       longitude: Self.kaabaCoordinate.longitude)) / 1609.34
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
        // Where the needle is turned for this view (`QiblaLayerNeedle`), the direction it last read is an old
        // one, and an old one against a new one must not read as a turn: that would switch the animation
        // off under a dial that is growing.
        .animation(nil, value: feed.layersTurn ? -1 : compass.direction)
        .onAppear {
            if isCovered { restsUnderCover = true } else { configureCompass(size: size) }
            prepareHaptics()
        }
        .onDisappear {
            restsInBackground = false
            restsUnderCover = false
            compass.stop()
            endRefinementIfStarted()
        }
        .onChange(of: isCovered) { covered in
            if covered {
                if compass.isRunning {
                    restsUnderCover = true
                    compass.stop()
                    endRefinementIfStarted()
                } else if restsInBackground {
                    // It left for the background first: it is the cover that holds it now.
                    restsInBackground = false
                    restsUnderCover = true
                }
            } else if restsUnderCover {
                restsUnderCover = false
                if scenePhase == .background { restsInBackground = true } else { configureCompass(size: size) }
            }
        }
        // A view does not disappear when the app leaves the screen, and with a recitation playing the app
        // runs on: the compass and the gyroscope did too, for as long as it played.
        .onChange(of: scenePhase) { phase in
            if phase == .background, compass.isRunning {
                restsInBackground = true
                compass.stop()
                endRefinementIfStarted()
            } else if phase == .active, restsInBackground {
                restsInBackground = false
                if isCovered { restsUnderCover = true } else { configureCompass(size: size) }
            }
        }
        // The location row swaps 50 pt for 100 pt in place, so the same view goes from resting to
        // expanded: start the burst then, and stop it on the way back. The needle itself is live at
        // both sizes, so nothing about the heading changes here.
        //
        // The new size is the closure's parameter. The closure itself is the one the body made BEFORE the
        // change, so `size` read off the view inside it is the old one: until 2026-12-24 this called a bare
        // `configureCompass()`, and the burst started when the compass shrank and ended when it grew (seen in
        // the "LOCATION BURST" lines of a simulator run).
        .onChange(of: size) { newSize in
            guard !restsUnderCover, !restsInBackground else { return }
            configureCompass(size: newSize)
        }
        #if os(iOS)
        .onChange(of: compass.direction) { newAngle in
            handleDirectionChange(newAngle)
        }
        #endif
    }

    /// Heading updates and the GPS burst for `size`: the view's own when it appears, the new one when it
    /// changes. Idempotent.
    ///
    /// The needle is live at EVERY size and on every performance tier. The 50 pt row compass used to
    /// fall back to `showStaticBearing()` under Low Power Mode (or on a 3 GB-class device), which
    /// published the ABSOLUTE Qibla bearing into `direction` - a number the rest of this view reads
    /// as "how far off you are". The row needle then sat permanently at the bearing angle in the
    /// unaligned colour, and jumped to a completely different angle the moment a tap expanded it and
    /// back again on the way down. The magnetometer is not what costs battery here; the GPS burst is,
    /// and that is still expanded-only.
    private func configureCompass(size: CGFloat) {
        feed.settle(layersTurn: QiblaLayerNeedle.inUse(size: size))
        compass.start()
        if Self.isExpanded(size) {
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

            movingParts(accent: accent, radians: radians, reach: reach)

            topMark
        }
        .frame(width: size, height: size)
        #if os(iOS)
        .overlay(alignment: .bottom) { lostStamp }
        #endif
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

    #if os(iOS)
    /// The row's resting dial has no words under it, and in a car it looked like any other (Abu, 2026-12-29:
    /// "it says it doesn't work whether small or big or biggest"). So the word is laid over its foot, where it
    /// moves nothing: not the dial, the row, or what is under them. A tap grows the dial, and the reason is
    /// written there.
    @ViewBuilder
    private var lostStamp: some View {
        if isSmall, compass.isLost, hasUsableLocation, !isAtKaaba {
            Text("Unreliable", comment: "On the small Qiblah compass, when it cannot be trusted, as in a moving car. One short word.")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Color(.systemBackground))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.primary))
                .frame(width: size + 32)
                .offset(y: 5)
                .transition(.opacity)
        }
    }
    #endif

    /// The arc, the needle and the Kaaba: what every reading moves. Drawn here and moved by this view's
    /// own body at each reading, or, where `usesLayerNeedle`, drawn once and moved by `QiblaLayerParts`.
    @ViewBuilder
    private func movingParts(accent: Color, radians: Double, reach: CGFloat) -> some View {
        #if os(iOS)
        if #available(iOS 16.4, *), QiblaLayerNeedle.isRowDial(size: size) {
            // Both are always there, and one of them is in sight: the layers while the dial rests, this
            // view's own parts while it is grown, growing or shrinking (`QiblaCompassFeed.settle`).
            let layersShow = feed.layersTurn && usesLayerNeedle
            steppedParts(accent: accent, radians: radians, reach: reach, isAway: layersShow)
            QiblaLayerParts(compass: compass, size: size, tint: needleColor, accent: accent, isLive: isLive,
                            isAtKaaba: isAtKaaba, showsArc: isLive && !isAtKaaba && !isNearlyAligned,
                            isShown: layersShow)
                .frame(width: size, height: size)
                .allowsHitTesting(false)
        } else {
            bodyMovedParts(accent: accent, radians: radians, reach: reach)
        }
        #else
        bodyMovedParts(accent: accent, radians: radians, reach: reach)
        #endif
    }

    /// `bodyMovedParts` for a dial whose needle is turned for it while it rests. The same drawings in the
    /// same places, with two differences. What a reading sets (the needle's turn, where the Kaaba rides, how
    /// long the arc is and which way it runs) is never drawn part-way: while the layers turn the needle these
    /// are not kept up, and a dial that starts to grow must show the reading in hand at once instead of
    /// swinging to it. And they can be put out of sight at once (`QiblaAway`).
    @ViewBuilder
    private func steppedParts(accent: Color, radians: Double, reach: CGFloat, isAway: Bool) -> some View {
        let off = shortestDelta(from: 0, to: compass.direction)
        let showsArc = isLive && !isAtKaaba && !isNearlyAligned
        QiblaArc(fraction: abs(off) / 360)
            .stroke(accent, style: StrokeStyle(lineWidth: QiblaFace.rim(size), lineCap: .round))
            .rotationEffect(.degrees(-90))
            .modifier(QiblaMirror(isMirrored: off < 0))
            .padding(QiblaFace.rim(size) / 2)
            .opacity(showsArc ? 1 : 0)
            .animation(.easeInOut(duration: 0.2), value: showsArc)
            .modifier(QiblaAway(isAway: isAway))

        if isAtKaaba {
            KaabaMark(size: size * 0.46)
                .equatable()
                .modifier(QiblaAway(isAway: isAway))
        } else {
            QiblaNeedle(size: size, isSmall: isSmall, tint: needleColor)
                .animation(.easeInOut(duration: 0.2), value: needleColor)
                .modifier(QiblaTurn(degrees: compass.direction))
                .opacity(isLive ? 1 : 0.35)
                .modifier(QiblaAway(isAway: isAway))

            KaabaMark(size: size * (isSmall ? 0.42 : 0.245))
                .equatable()
                .softShadow(color: .black.opacity(0.35), radius: max(0.8, size * 0.02), y: size * 0.01)
                .modifier(QiblaRide(radians: radians, reach: reach))
                .opacity(isLive ? 1 : 0.45)
                .modifier(QiblaAway(isAway: isAway))
        }
    }

    @ViewBuilder
    private func bodyMovedParts(accent: Color, radians: Double, reach: CGFloat) -> some View {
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
    }

    /// The row's resting compass (50 pt, 38 on the watch): the Kaaba and the needle alone, both larger
    /// for their dial.
    private var isSmall: Bool { size < 70 }

    /// Whether this dial's needle is turned outside SwiftUI (`QiblaLayerNeedle`): the row's resting
    /// compass, where it is switched on.
    private var usesLayerNeedle: Bool { QiblaLayerNeedle.inUse(size: size) }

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
        // In the row the compass is one button, and the dial's own label says them all (`accessibilityDescription`).
        wordsUnderDial.accessibilityHidden(!isFullScreen)
    }

    private var wordsUnderDial: some View {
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
            if Settings.shared.hapticOn { notify.notificationOccurred(.success) }
            notify.prepare()
            if !notedAlignment {
                // Finding the Qibla is a small win for the review prompt. Only remembered, never
                // asked about here: whoever is turning the phone is about to pray.
                notedAlignment = true
                AppReviewManager.shared.bank(.small)
            }
        } else {
            let intensity = CGFloat(distance <= 20 ? 0.25 : 0.15)
            // Haptic Feedback off is off here too (2026-12-26).
            if Settings.shared.hapticOn { impact.impactOccurred(intensity: intensity) }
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

// MARK: - The needle, turned outside SwiftUI

/// Whether the row's resting compass has its needle turned outside SwiftUI.
///
/// A reading costs the Adhan tab one whole update of the page, whatever it moved: 2.6 ms of the main
/// thread on a phone at its 50 readings a second, against next to nothing for the same tab with no compass
/// (Performance Guide, section 24, "The second phone session"). The readings may not be thinned to save
/// that (see `LocalQiblaCompass`). So here every reading still moves the needle, the Kaaba and the arc;
/// what it no longer does is wake SwiftUI, because `QiblaLayerDial` moves the three of them itself.
///
/// On, since Abu turned his phone with it and said it looks good (2026-12-25). `-qiblaLayers off` puts
/// the needle the body moves back for one launch, which is how the two are measured against each other.
enum QiblaLayerNeedle {
    static let isOn: Bool = {
        #if os(iOS)
        #if DEBUG
        if UserDefaults.standard.string(forKey: "qiblaLayers") == "off" { return false }
        #endif
        return true
        #else
        return false
        #endif
    }()

    /// The row's resting dial only (`QiblaView.isSmall`): a larger one turns a scale and four letters with
    /// each reading as well, which its own body still does.
    static func inUse(size: CGFloat) -> Bool { isRowDial(size: size) && size < 70 }

    /// The location row's dial, resting (50 points) or grown (100): the one dial that is ever small, so the
    /// one that carries the layers. The full-screen compass never does.
    static func isRowDial(size: CGFloat) -> Bool {
        #if os(iOS)
        guard #available(iOS 16.4, *) else { return false }
        return isOn && size <= 100
        #else
        return false
        #endif
    }
}

/// A turn about the middle that is never drawn part-way, where `rotationEffect` would swing to it under
/// whatever animation is running (`QiblaView.steppedParts`).
private struct QiblaTurn: GeometryEffect {
    var degrees: Double

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: size.width / 2, y: size.height / 2)
            .rotated(by: degrees * .pi / 180)
            .translatedBy(x: -size.width / 2, y: -size.height / 2))
    }
}

/// Where the Kaaba rides: `reach` out from the middle towards `radians`. The reach grows with the dial and
/// is drawn growing; the direction is a reading's, and is not drawn part-way.
private struct QiblaRide: GeometryEffect {
    var radians: Double
    var reach: CGFloat

    var animatableData: CGFloat {
        get { reach }
        set { reach = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: CGFloat(sin(radians)) * reach, y: -CGFloat(cos(radians)) * reach))
    }
}

/// Left for right about the middle, at once (the arc runs the other way round when the Qiblah is to the left).
private struct QiblaMirror: GeometryEffect {
    var isMirrored: Bool

    func effectValue(size: CGSize) -> ProjectionTransform {
        isMirrored ? ProjectionTransform(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: size.width, ty: 0)) : ProjectionTransform()
    }
}

/// Out of sight at once and back at once, where an opacity would fade with whatever animation is running.
private struct QiblaAway: GeometryEffect {
    var isAway: Bool

    func effectValue(size: CGSize) -> ProjectionTransform {
        isAway ? ProjectionTransform(CGAffineTransform(translationX: 0, y: 20_000)) : ProjectionTransform()
    }
}

/// `Circle().trim(from: 0, to: fraction)`, at once: a trim is drawn part-way under an animation.
private struct QiblaArc: Shape {
    var fraction: Double

    func path(in rect: CGRect) -> Path {
        Circle().path(in: rect).trimmedPath(from: 0, to: fraction)
    }
}

/// A compass, and how often the view that draws it hears from it.
final class QiblaCompassFeed: ObservableObject {
    let compass: LocalQiblaCompass

    /// False: the view hears of everything the compass publishes, exactly as a view observing the compass
    /// does. True: the needle is turned for it (`QiblaLayerDial`), and it hears only when something drawn
    /// in steps changes (`Steps`).
    @Published private(set) var layersTurn: Bool
    private var handOver: DispatchWorkItem?

    /// What the dial draws in steps, so a reading that changes none of it need not reach the view.
    private struct Steps: Equatable {
        let hasHeading: Bool
        let isLost: Bool
        let accuracy: Double?
        /// `QiblaView.alignmentScore`, in its 24ths.
        let closeness: Int
        /// Inside `QiblaView.isNearlyAligned`'s angle: the needle's colour, and the arc going.
        let isNear: Bool
        /// Inside `QiblaView.isAligned`'s angle: "You are facing the Kaaba".
        let isAligned: Bool
        /// The whole degrees left to turn while something reads the dial's sentence out (`isReadAloud`),
        /// which is the number it reads; 0 otherwise.
        let spoken: Int
    }

    /// Something on this phone reads the dial's sentence ("Turn right 28 degrees") out: VoiceOver, Switch
    /// Control (it speaks what it lands on) or Speak Screen. Then the view hears of every whole degree, so
    /// the sentence is the one a body run at every reading would give. With none of them on, nothing reads
    /// the sentence and the view is left alone. Asked at each reading, so turning one on is heard at once.
    /// `-qiblaSpoken 1` (DEBUG) stands in for them on a simulator, where none of the three can run.
    private static var isReadAloud: Bool {
        #if os(iOS)
        #if DEBUG
        if spokenForced { return true }
        #endif
        return UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
            || UIAccessibility.isSpeakScreenEnabled
        #else
        return false
        #endif
    }
    #if DEBUG && os(iOS)
    private static let spokenForced = UserDefaults.standard.string(forKey: "qiblaSpoken") == "1"
    #endif
    private var steps: Steps?
    private var watches: Set<AnyCancellable> = []

    init(_ compass: LocalQiblaCompass, layersTurn: Bool) {
        self.compass = compass
        self.layersTurn = layersTurn

        compass.objectWillChange
            .sink { [weak self] in
                guard let self, !self.layersTurn else { return }
                self.steps = nil
                self.objectWillChange.send()
            }
            .store(in: &watches)

        // Each of the four sends its new value as it is about to be set, which is when the line above runs.
        compass.$direction
            .combineLatest(compass.$hasHeading, compass.$isLost, compass.$accuracyDegrees)
            .sink { [weak self] direction, hasHeading, isLost, accuracy in
                guard let self, self.layersTurn else { return }
                let signed = LocalQiblaCompass.signedDegrees(direction), off = abs(signed)
                let tolerance = QiblaView.alignmentTolerance(forAccuracy: accuracy)
                let spoken = Self.isReadAloud ? Int(signed.rounded()) : 0
                let now = Steps(hasHeading: hasHeading, isLost: isLost, accuracy: accuracy,
                                closeness: Int(((1 - min(20, off) / 20) * 24).rounded()),
                                isNear: off <= max(5, tolerance), isAligned: off <= tolerance, spoken: spoken)
                guard now != self.steps else { return }
                self.steps = now
                self.objectWillChange.send()
            }
            .store(in: &watches)
    }

    /// The dial is at rest at its small size (`wanted`), or it is not. Growing, the view's own parts take
    /// over in that same update. Shrinking, they are still being drawn smaller by the animation, so the
    /// layers take over once that is over.
    func settle(layersTurn wanted: Bool) {
        handOver?.cancel()
        handOver = nil
        guard wanted != layersTurn else { return }
        guard wanted else {
            layersTurn = false
            return
        }
        let work = DispatchWorkItem { [weak self] in self?.layersTurn = true }
        handOver = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }
}

/// The needle of the row's resting dial, as `QiblaView` draws it, standing straight up: `QiblaLayerDial`
/// turns it.
private struct QiblaNeedleArt: View, Equatable {
    var size: CGFloat = 50
    var tint: Color = .primary
    var isLive = false
    var scheme: ColorScheme = .light
    var appearance: AppearanceEnvironment?

    var body: some View {
        QiblaNeedle(size: size, isSmall: size < 70, tint: tint)
            .animation(.easeInOut(duration: 0.2), value: tint)
            .opacity(isLive ? 1 : 0.35)
            .environment(\.layoutDirection, .leftToRight)
            .environment(\.colorScheme, scheme)
            .environment(\.injectedAppearance, appearance)
    }
}

/// The Kaaba of the row's resting dial, as `QiblaView` draws it: `QiblaLayerDial` carries it round.
private struct QiblaKaabaArt: View, Equatable {
    var size: CGFloat = 50
    var isLive = false
    var isAtKaaba = false
    var scheme: ColorScheme = .light
    var appearance: AppearanceEnvironment?

    var body: some View {
        Group {
            if isAtKaaba {
                KaabaMark(size: size * 0.46)
                    .equatable()
            } else {
                KaabaMark(size: size * (size < 70 ? 0.42 : 0.245))
                    .equatable()
                    .softShadow(color: .black.opacity(0.35), radius: max(0.8, size * 0.02), y: size * 0.01)
                    .opacity(isLive ? 1 : 0.45)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.colorScheme, scheme)
        .environment(\.injectedAppearance, appearance)
    }
}

#if os(iOS)
/// The arc, the needle and the Kaaba of the row's resting dial, drawn once and moved by `QiblaLayerDial`.
@available(iOS 16.4, *)
private struct QiblaLayerParts: UIViewRepresentable {
    let compass: LocalQiblaCompass
    let size: CGFloat
    let tint: Color
    let accent: Color
    let isLive: Bool
    let isAtKaaba: Bool
    let showsArc: Bool
    /// False while the view's own parts are the ones in sight (`QiblaView.steppedParts`).
    let isShown: Bool

    func makeUIView(context: Context) -> QiblaLayerDial { QiblaLayerDial(compass: compass) }

    func updateUIView(_ dial: QiblaLayerDial, context: Context) {
        dial.show(QiblaLayerDial.Look(size: size, tint: tint, accent: accent, isLive: isLive, isAtKaaba: isAtKaaba,
                                      showsArc: showsArc, isShown: isShown, scheme: context.environment.colorScheme,
                                      appearance: context.environment.appearance))
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: QiblaLayerDial, context: Context) -> CGSize? {
        CGSize(width: size, height: size)
    }
}

/// Moves the needle, the Kaaba and the arc at every reading, straight from the compass: a turn of one
/// layer, a move of another and the length of a third, and no update of the page they sit on.
///
/// The needle and the Kaaba are the drawings `QiblaView` uses, each in a host of its own inside a plain
/// box, and it is the box that turns or moves: a host that is moved itself answers with an update of its
/// own. The arc is a shape layer whose path ends where the Qiblah is.
@available(iOS 16.4, *)
final class QiblaLayerDial: UIView {
    struct Look: Equatable {
        var size: CGFloat
        var tint: Color
        var accent: Color
        var isLive: Bool
        var isAtKaaba: Bool
        var showsArc: Bool
        var isShown: Bool
        var scheme: ColorScheme
        var appearance: AppearanceEnvironment
    }

    private let arc = CAShapeLayer()
    private let needleBox = UIView()
    private let kaabaBox = UIView()
    private let needle = UIHostingController(rootView: QiblaNeedleArt())
    private let kaaba = UIHostingController(rootView: QiblaKaabaArt())
    private var look: Look?
    /// The reading in hand: clockwise from straight up to the Qiblah, as `LocalQiblaCompass.direction`.
    private var degrees: Double = 0
    /// The size `arrange` last ran for: a reading moves two boxes, and each move asks for a layout.
    private var arranged: CGSize = .zero
    /// The whole circle the arc is cut from, in the arc layer's own square.
    private var circle = Path()
    private var watch: AnyCancellable?

    init(compass: LocalQiblaCompass) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear

        arc.fillColor = nil
        arc.lineCap = .round
        arc.opacity = 0
        layer.addSublayer(arc)

        needle.safeAreaRegions = []
        kaaba.safeAreaRegions = []
        for (box, host) in [(needleBox, needle.view), (kaabaBox, kaaba.view)] {
            guard let host else { continue }
            host.backgroundColor = .clear
            host.isOpaque = false
            box.isUserInteractionEnabled = false
            box.addSubview(host)
            addSubview(box)
        }

        // The reading in hand at once, then each one as it is about to be set.
        watch = compass.$direction.sink { [weak self] in
            guard let self else { return }
            self.degrees = $0
            guard self.look?.isShown == true else { return }
            RenderCounter.hit("QiblaLayerTurn")
            self.place()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Everything a reading does not change.
    func show(_ new: Look) {
        guard new != look else { return }
        let old = look
        look = new

        let needleArt = QiblaNeedleArt(size: new.size, tint: new.tint, isLive: new.isLive, scheme: new.scheme,
                                       appearance: new.appearance)
        if needle.rootView != needleArt { needle.rootView = needleArt }
        let kaabaArt = QiblaKaabaArt(size: new.size, isLive: new.isLive, isAtKaaba: new.isAtKaaba, scheme: new.scheme,
                                     appearance: new.appearance)
        if kaaba.rootView != kaabaArt { kaaba.rootView = kaabaArt }
        // No direction to point in there (`QiblaView.isAtKaaba`). The three are hidden one by one: the view
        // itself is SwiftUI's to show and hide.
        needleBox.isHidden = new.isAtKaaba || !new.isShown
        kaabaBox.isHidden = !new.isShown

        let style: UIUserInterfaceStyle = new.scheme == .dark ? .dark : .light
        let shows: Float = new.showsArc ? 1 : 0
        if let old, old.showsArc != new.showsArc {
            // As `QiblaView.turnArc` comes and goes.
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = arc.presentation()?.opacity ?? arc.opacity
            fade.toValue = shows
            fade.duration = 0.2
            fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            arc.add(fade, forKey: "shows")
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        arc.strokeColor = UIColor(new.accent).resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).cgColor
        arc.lineWidth = QiblaFace.rim(new.size)
        arc.opacity = shows
        arc.isHidden = !new.isShown
        CATransaction.commit()

        if old?.size != new.size || old?.isAtKaaba != new.isAtKaaba || arranged != bounds.size { arrange() } else { place() }
    }

    /// The nearest whole pixel, a half going up: where SwiftUI puts the edges of what it lays out, the
    /// Kaaba's picture and the arc's circle among them (measured 2026-12-24 on pictures at four headings:
    /// the Kaaba always stood on whole pixels, and the arc's circle was 146 pixels across where 48.5 points
    /// make 145.5). Without it the Kaaba is drawn between pixels, a little soft and up to a pixel off.
    private func snapped(_ value: CGFloat) -> CGFloat {
        let scale = max(window?.screen.scale ?? traitCollection.displayScale, 1)
        return (value * scale + 0.5).rounded(.down) / scale
    }

    /// The side of the Kaaba's picture, as `QiblaKaabaArt` draws it.
    private func kaabaSide(_ look: Look) -> CGFloat {
        look.size * (look.isAtKaaba ? 0.46 : (look.size < 70 ? 0.42 : 0.245))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if arranged != bounds.size { arrange() }
    }

    /// Where everything stands for this size, then where the reading in hand puts it.
    private func arrange() {
        guard let look, bounds.width > 0, bounds.height > 0 else { return }
        arranged = bounds.size
        let whole = CGRect(origin: .zero, size: bounds.size)
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Along the middle of the rim, as `QiblaView.turnArc` runs: a circle half a rim in from the edge, its
        // edges on whole pixels. The layer is that circle's own square, so it turns and mirrors about the
        // circle's middle (`place`).
        let inset = QiblaFace.rim(look.size) / 2
        let near = snapped(inset), far = snapped(min(whole.width, whole.height) - inset)
        arc.bounds = CGRect(x: 0, y: 0, width: far - near, height: far - near)
        arc.position = CGPoint(x: (near + far) / 2, y: (near + far) / 2)
        circle = Circle().path(in: arc.bounds)
        CATransaction.commit()

        // Bounds and centre, never the frame: the needle's box is turned.
        needleBox.bounds = whole
        needleBox.center = middle
        needle.view.frame = whole
        // The Kaaba's box is the picture's own size, so the picture starts where the box does (`place`).
        let side = kaabaSide(look)
        kaabaBox.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        kaaba.view.frame = kaabaBox.bounds

        place()
    }

    /// The reading in hand: the needle turns to it, the Kaaba rides at its tip and the arc runs to it.
    private func place() {
        guard let look, look.isShown, bounds.width > 0 else { return }
        let radians = degrees * .pi / 180
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        let reach = look.size * (look.size < 70 ? 0.20 : 0.25)
        let off = LocalQiblaCompass.signedDegrees(degrees)

        needleBox.transform = CGAffineTransform(rotationAngle: radians)
        let side = kaabaSide(look)
        let ride = look.isAtKaaba ? CGPoint.zero : CGPoint(x: sin(radians) * reach, y: -cos(radians) * reach)
        kaabaBox.center = CGPoint(x: snapped(middle.x - side / 2 + ride.x) + side / 2,
                                  y: snapped(middle.y - side / 2 + ride.y) + side / 2)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // The path `QiblaView.turnArc` draws, cut by the same call, so the arc ends on the same pixel (a
        // stroke that ends part-way along a path of its own ended a third of a pixel away). Then turned to
        // start at the notch, and mirrored to run anticlockwise when the Qiblah is to the left.
        arc.path = circle.trimmedPath(from: 0, to: abs(off) / 360).cgPath
        arc.setAffineTransform(CGAffineTransform(rotationAngle: -.pi / 2)
            .concatenating(CGAffineTransform(scaleX: off < 0 ? -1 : 1, y: 1)))
        CATransaction.commit()
    }
}
#endif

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

/// Whether the phone is riding in something, by its speed. A phone that is turned in a moving car gives itself
/// away (`CompassFollow`); one that lies still in it turns with the road exactly as the heading it is told does,
/// so only the speed can tell (Abu, 2026-12-29: "when it's frozen or doesn't work like in a car then it says it").
struct CompassRide {
    /// Metres a second. Faster than anyone holds a phone out on foot, and slow enough to count as stopped.
    private static let (riding, stopped): (Double, Double) = (5, 2)
    /// How long a stop has to last, and how long a ride is believed without one valid speed (a tunnel).
    private static let (pause, blind): (TimeInterval, TimeInterval) = (3, 90)

    private(set) var isRiding = false
    /// The last time it was, so the watching goes on through a red light.
    private(set) var lastRode: TimeInterval?

    private var fastReadings = 0
    private var stoppedSince: TimeInterval?
    private var lastValid: TimeInterval?

    /// A fix at `time`, in seconds. Core Location gives a negative speed, or accuracy, when it does not know.
    mutating func read(speed: Double, accuracy: Double, at time: TimeInterval) {
        guard speed >= 0, accuracy >= 0 else { expire(at: time); return }
        lastValid = time
        // Two in a row, and fast even if it is off by as much as it says: indoors a fix can jump a street.
        if speed >= Self.riding, speed - accuracy >= Self.stopped {
            fastReadings += 1
            stoppedSince = nil
            if fastReadings >= 2 { isRiding = true }
            if isRiding { lastRode = time }
            return
        }
        fastReadings = 0
        guard isRiding else { return }
        guard speed < Self.stopped else {
            (stoppedSince, lastRode) = (nil, time)
            return
        }
        let since = stoppedSince ?? time
        stoppedSince = since
        if time - since >= Self.pause { isRiding = false }
    }

    /// No speed is known any more: after a while nothing is claimed from the last one.
    mutating func expire(at time: TimeInterval) {
        fastReadings = 0
        guard isRiding, time - (lastValid ?? time) >= Self.blind else { return }
        isRiding = false
    }
}

#if os(iOS)
/// Asks for the speed while a compass is on screen, and tells it when the phone is riding. One for them all, so
/// the full-screen compass opens knowing what the row's one found out.
///
/// It never asks for permission, and it takes nothing from the needle: every heading is drawn as before. The GPS is
/// on for a few seconds at a time, and stays on only during a ride, to see it end.
final class CompassRideWatch: NSObject, CLLocationManagerDelegate {
    static let shared = CompassRideWatch()

    let riding = CurrentValueSubject<Bool, Never>(false)

    /// Seconds a look lasts, the rest between two, and how long after a ride it goes on without one.
    private static let (look, rest, after): (TimeInterval, TimeInterval, TimeInterval) = (12, 45, 180)

    private lazy var manager: CLLocationManager = {
        let manager = CLLocationManager()
        manager.delegate = self
        // Cell towers and Wi-Fi know no speed; ten metres is what turns the GPS on.
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = kCLDistanceFilterNone
        return manager
    }()
    private var ride = CompassRide()
    private var watchers = 0
    private var next: DispatchWorkItem?
    private var lookEnds: TimeInterval = 0
    private var slowReadings = 0

    func begin() {
        watchers += 1
        guard watchers == 1 else { return }
        startLook()
    }

    func end() {
        watchers = max(watchers - 1, 0)
        // A compass handing over to another (the row's to the full screen) stops and starts in one go.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, self.watchers == 0 else { return }
            self.next?.cancel()
            self.next = nil
            self.manager.stopUpdatingLocation()
        }
    }

    private static var now: TimeInterval { Date().timeIntervalSince1970 }

    private func startLook() {
        next?.cancel()
        update { $0.expire(at: Self.now) }
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            lookEnds = Self.now + Self.look
            slowReadings = 0
            manager.startUpdatingLocation()
        }
        schedule(after: Self.look)
    }

    private func schedule(after seconds: TimeInterval) {
        let work = DispatchWorkItem { [weak self] in self?.turnOver() }
        next = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// The look is over: on a ride it goes on, otherwise the GPS rests until the next.
    private func turnOver() {
        guard watchers > 0 else { return }
        update { $0.expire(at: Self.now) }
        if ride.isRiding || ride.lastRode.map({ Self.now - $0 < Self.after }) == true {
            schedule(after: Self.look)
        } else if Self.now + 1 >= lookEnds + Self.rest {
            startLook()
        } else {
            manager.stopUpdatingLocation()
            schedule(after: max(lookEnds + Self.rest - Self.now, 1))
        }
    }

    private func update(_ change: (inout CompassRide) -> Void) {
        change(&ride)
        if riding.value != ride.isRiding { riding.send(ride.isRiding) }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard watchers > 0 else { return }
        // The first one is often an old one, kept from before.
        for fix in locations where abs(fix.timestamp.timeIntervalSinceNow) < 10 {
            #if targetEnvironment(simulator)
            // `simctl location start --speed=20` tells the speed, but calls its own accuracy unknown.
            let accuracy = max(fix.speedAccuracy, 0)
            #else
            let accuracy = fix.speedAccuracy
            #endif
            update { $0.read(speed: fix.speed, accuracy: accuracy, at: fix.timestamp.timeIntervalSince1970) }
            slowReadings = fix.speed >= 0 && fix.speed < 2 ? slowReadings + 1 : 0
        }
        // Known to stand still or walk: the look need not run its time.
        guard slowReadings >= 3, !ride.isRiding, ride.lastRode.map({ Self.now - $0 >= Self.after }) ?? true else { return }
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
#endif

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

    /// The heading does not follow the phone (`CompassFollow`), and the needle goes by the phone's own turning until
    /// it does again; or the phone is riding in a car (`CompassRide`), and the needle goes on as it was. Either way
    /// nothing may be claimed from it.
    @Published private(set) var isLost = false
    private var follow = CompassFollow()
    #if os(iOS)
    private let motion = CMMotionManager()
    /// The rate of turn in the last motion sample, in degrees a second.
    private var lastTurn: (time: TimeInterval, rate: Double)?
    private var lastHeadingAt: TimeInterval = 0
    /// Follows `CompassRideWatch` while this compass runs.
    private var rideWatch: AnyCancellable?
    private var isRiding = false
    #endif

    private let locationManager = CLLocationManager()
    private let locationProvider: () -> Location?
    private var started = false
    #if DEBUG
    /// `-fakeHeadingStream` (see `start`): its timer and how many readings it has made.
    private var fakeStream: Timer?
    private var fakeTicks = 0
    #endif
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
    private static var learnedDeclination: Declination? = keptDeclination {
        didSet {
            guard let now = learnedDeclination else { return }
            // Saved when it or the place moves, never on every heading sample.
            if let kept = keptDeclination, abs(kept.degrees - now.degrees) < 0.5,
               abs(kept.latitude - now.latitude) < 0.25, abs(kept.longitude - now.longitude) < 0.25 { return }
            keptDeclination = now
            UserDefaults.standard.set([now.degrees, now.latitude, now.longitude], forKey: "compassDeclination")
        }
    }
    /// The last one, kept between launches (2026-12-26): with location turned off since, iOS gives no true heading
    /// to learn it from again, and the raw magnetic one is more than 10 degrees out across much of North America.
    private static var keptDeclination: Declination? = {
        guard let saved = UserDefaults.standard.array(forKey: "compassDeclination") as? [Double], saved.count == 3 else { return nil }
        return Declination(degrees: saved[0], latitude: saved[1], longitude: saved[2])
    }()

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

    /// False where nothing is said about the compass (the globe's beam), so no speed is asked for.
    private let watchesRide: Bool

    init(watchesRide: Bool = true, locationProvider: @escaping () -> Location?) {
        self.watchesRide = watchesRide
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
            #if os(iOS)
            // A simulated drive (`simctl location <sim> start --speed=20 ...`) loses this one as a real one would.
            if !isLost { watchRide() }
            #endif
            return
        }
        // `-compassOff 1`: the compass never starts. The transition stopwatch on a phone times a rest on
        // the Adhan tab with it and without it, which is the compass's share of that tab's standing work.
        if UserDefaults.standard.bool(forKey: "compassOff") { return }
        // `-fakeHeadingStream 30`: that many made-up readings a second around `-fakeHeadingBase` (degrees
        // true, 30 when left out), each a little off the last as a phone lying on a table gives them, so the
        // simulator's Adhan tab does the work a phone's does. `-fakeHeadingSweep 20` also turns it that many
        // degrees a second. Each reading goes through `point(at:)` like a real one.
        if let rate = UserDefaults.standard.string(forKey: "fakeHeadingStream").flatMap(Double.init), rate > 0 {
            guard fakeStream == nil else { return }
            started = true
            let base = UserDefaults.standard.string(forKey: "fakeHeadingBase").flatMap(Double.init) ?? 30
            let sweep = UserDefaults.standard.string(forKey: "fakeHeadingSweep").flatMap(Double.init) ?? 0
            let timer = Timer(timeInterval: 1 / rate, repeats: true) { [weak self] _ in
                guard let self, self.started, let location = self.usableLocation() else { return }
                RenderCounter.hit("HeadingSample")
                self.fakeTicks += 1
                let tick = Double(self.fakeTicks)
                let jitter = sin(tick * 1.7) * 0.35 + sin(tick * 0.31) * 0.2
                if !self.hasHeading { self.hasHeading = true }
                if self.accuracyDegrees != 5 { self.accuracyDegrees = 5 }
                self.point(at: self.qiblaBearing(latitude: location.latitude, longitude: location.longitude)
                           - (base + jitter + sweep * tick / rate))
            }
            RunLoop.main.add(timer, forMode: .common)
            fakeStream = timer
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
        watchRide()
        #endif
    }

    #if os(iOS)
    private func watchRide() {
        guard watchesRide, rideWatch == nil else { return }
        CompassRideWatch.shared.begin()
        rideWatch = CompassRideWatch.shared.riding.sink { [weak self] riding in
            guard let self else { return }
            // In the air the row under the compass gives the Qiblah from the plane's nose, and the two were seen to
            // agree on a real flight (2026-12-21): there only a heading that does not turn with the phone is lost.
            self.isRiding = riding && FlightMode.shared.aircraftLocation() == nil
            self.publishLost()
        }
    }

    private func endRide() {
        guard rideWatch != nil else { return }
        rideWatch = nil
        isRiding = false
        publishLost()
        CompassRideWatch.shared.end()
    }
    #endif

    var isRunning: Bool { started }

    func stop() {
        #if os(iOS)
        endRide()
        #endif
        guard started else { return }
        started = false
        #if DEBUG
        fakeStream?.invalidate()
        fakeStream = nil
        #endif
        endDeclinationLookup()
        declinationLookupGaveUp = false
        locationManager.stopUpdatingHeading()
        #if os(iOS)
        motion.stopDeviceMotionUpdates()
        #endif
        follow = CompassFollow()
        isCarried = false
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
        guard follow.isLost, let magnetic = follow.carried, let location = usableLocation() else { return }
        let declination = Self.learnedDeclination.flatMap {
            $0.covers(latitude: location.latitude, longitude: location.longitude) ? $0.degrees : nil
        } ?? 0
        point(at: qiblaBearing(latitude: location.latitude, longitude: location.longitude) - magnetic - declination)
    }
    #endif

    /// Whether the needle goes by the phone's own turning, as `publishLost` last left it.
    private var isCarried = false

    private func publishLost() {
        #if os(iOS)
        let lost = follow.isLost || isRiding
        #else
        let lost = follow.isLost
        #endif
        if isLost != lost { isLost = lost }
        guard isCarried != follow.isLost else { return }
        isCarried = follow.isLost
        #if os(iOS)
        motion.deviceMotionUpdateInterval = isCarried ? 1.0 / 30 : 0.1
        // Not one reading while the phone turned: the updates themselves have stopped.
        guard isCarried, ProcessInfo.processInfo.systemUptime - lastHeadingAt > 1 else { return }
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
        RenderCounter.hit("HeadingSample")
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

        // Not following the phone, the needle goes by the phone's own turning (`phoneTurned`).
        guard !follow.isLost else { return }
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
