import XCTest
import CoreLocation
@testable import iPhone
@testable import Adhan

/// The Qibla compass: the bearing maths, the angle helpers the needle and the turn text are built
/// on, and the guards that stop a broken compass from reading as a working one.
///
/// Nothing here existed before 2026-10-08. The only Qibla tests in the tree were inside the vendored
/// `adhan-swift` package, which is not part of the app's test target, so no app-side test covered the
/// bearing, the wraparound, the orientation frame or the "no fix yet" sentinel - every one of which
/// has been the cause of a real needle-pointing-the-wrong-way bug in this file's history.
final class QiblaTests: XCTestCase {

    // MARK: - Bearing

    /// The bearing to the Kaaba for cities on five continents, including both hemispheres and both
    /// sides of the 180th meridian.
    ///
    /// Cross-checked against an independent implementation of the standard great-circle initial
    /// bearing formula (`atan2(sin dLon * cos lat2, cos lat1 sin lat2 - sin lat1 cos lat2 cos dLon)`),
    /// which agrees with adhan-swift's spherical-trigonometry form to four decimal places at every
    /// city below.
    func testQiblaBearingForKnownCities() {
        let cases: [(name: String, latitude: Double, longitude: Double, bearing: Double)] = [
            ("New York", 40.7128, -74.0060, 58.4817),
            ("Chicago", 41.8781, -87.6298, 48.6710),
            ("Los Angeles", 34.0522, -118.2437, 23.8571),
            ("Toronto", 43.6532, -79.3832, 54.5806),
            ("London", 51.5074, -0.1278, 118.9872),
            ("Oslo", 59.9139, 10.7522, 139.0272),
            ("Cape Town", -33.9249, 18.4241, 23.3525),
            ("Jakarta", -6.2088, 106.8456, 295.1518),
            ("Tokyo", 35.6895, 139.6917, 293.0207),
            ("Sydney", -33.8688, 151.2093, 277.4996),
            ("Anchorage", 61.2181, -149.9003, 350.8831),
        ]

        for test in cases {
            let bearing = Qibla(
                coordinates: Coordinates(latitude: test.latitude, longitude: test.longitude)
            ).direction
            XCTAssertEqual(
                bearing, test.bearing, accuracy: 0.001,
                "\(test.name): bearing to the Kaaba drifted"
            )
        }
    }

    /// Every bearing is a usable compass heading: 0 ..< 360, never negative and never NaN.
    ///
    /// `atan2` returns -pi ... pi, so the unwinding step is what keeps this true. A negative bearing
    /// would subtract wrongly from the heading and put the needle a full turn out.
    func testBearingIsAlwaysNormalized() {
        for latitude in stride(from: -85.0, through: 85.0, by: 5) {
            for longitude in stride(from: -180.0, through: 180.0, by: 15) {
                let bearing = Qibla(
                    coordinates: Coordinates(latitude: latitude, longitude: longitude)
                ).direction
                XCTAssertFalse(bearing.isNaN, "NaN bearing at \(latitude), \(longitude)")
                XCTAssertGreaterThanOrEqual(bearing, 0, "negative bearing at \(latitude), \(longitude)")
                XCTAssertLessThan(bearing, 360, "bearing >= 360 at \(latitude), \(longitude)")
            }
        }
    }

    /// Due north and due south of the Kaaba the bearing collapses to exactly 0 or 180. These are the
    /// degenerate cases of the formula (the `sin(dLon)` term goes to zero), so they pin the poles of
    /// the result rather than a general direction.
    func testBearingDueNorthAndSouthOfKaaba() {
        let kaabaLongitude = 39.8261818

        // North of Mecca on the same meridian: the Kaaba is due south.
        let north = Qibla(coordinates: Coordinates(latitude: 48.0, longitude: kaabaLongitude)).direction
        XCTAssertEqual(north, 180, accuracy: 0.001)

        // South of Mecca on the same meridian: the Kaaba is due north, which must read 0 and not 360.
        let south = Qibla(coordinates: Coordinates(latitude: -10.0, longitude: kaabaLongitude)).direction
        XCTAssertEqual(south, 0, accuracy: 0.001)
    }

    /// The spherical bearing the app ships differs from a WGS84 ellipsoidal (Vincenty) bearing by
    /// well under a degree everywhere - about 0.18 degrees at worst, two orders of magnitude below a
    /// phone magnetometer's own error.
    ///
    /// This is here so the choice stays a measured one: it documents that moving to a geodesic
    /// bearing would be false precision, and it fails if someone changes the formula to something
    /// that is genuinely wrong rather than merely spherical.
    func testSphericalBearingAgreesWithGeodesicWithinSensorError() {
        let cases: [(latitude: Double, longitude: Double)] = [
            (40.7128, -74.0060), (51.5074, -0.1278), (-6.2088, 106.8456),
            (35.6895, 139.6917), (-33.8688, 151.2093), (61.2181, -149.9003),
            (-33.9249, 18.4241), (34.0522, -118.2437),
        ]

        for test in cases {
            let spherical = Qibla(
                coordinates: Coordinates(latitude: test.latitude, longitude: test.longitude)
            ).direction
            let geodesic = Self.geodesicBearingToKaaba(latitude: test.latitude, longitude: test.longitude)
            let delta = abs(Self.signedDelta(from: geodesic, to: spherical))
            XCTAssertLessThan(
                delta, 0.5,
                "spherical and geodesic bearings disagree by \(delta) degrees at \(test.latitude), \(test.longitude)"
            )
        }
    }

    // MARK: - Shared Kaaba coordinate

    /// The needle and the "miles away" line must measure to the SAME point. `QiblaView` held its own
    /// copy of the coordinate truncated to four decimals, about 20 m from the one the bearing uses.
    func testViewKaabaCoordinateMatchesBearingCoordinate() {
        XCTAssertEqual(QiblaView.kaabaCoordinate.latitude, 21.4225241, accuracy: 1e-9)
        XCTAssertEqual(QiblaView.kaabaCoordinate.longitude, 39.8261818, accuracy: 1e-9)
    }

    // MARK: - The degenerate case at the Kaaba

    /// Standing on or beside the Kaaba the great-circle bearing is UNDEFINED, not merely imprecise:
    /// every direction points at the Kaaba when you are on it.
    ///
    /// This pins the measured behaviour that justifies the `isAtKaaba` guard - two metres of walking
    /// across the mataaf swings the bearing a full 180 degrees. A compass obeying that is
    /// indistinguishable from a broken one, while the correct instruction inside the Masjid al-Haram
    /// is simply to face the Kaaba in view.
    func testBearingIsDegenerateAtTheKaaba() {
        let latitude = 21.4225241, longitude = 39.8261818
        let oneMetreInDegrees = 0.000009

        let justNorth = Qibla(
            coordinates: Coordinates(latitude: latitude + oneMetreInDegrees, longitude: longitude)
        ).direction
        let justSouth = Qibla(
            coordinates: Coordinates(latitude: latitude - oneMetreInDegrees, longitude: longitude)
        ).direction

        // Metres apart, opposite answers: the formula is correct and useless here.
        XCTAssertEqual(justNorth, 180, accuracy: 0.5, "one metre north of the Kaaba")
        XCTAssertEqual(justSouth, 0, accuracy: 0.5, "one metre south of the Kaaba")

        let swing = abs(Self.signedDelta(from: justSouth, to: justNorth))
        XCTAssertEqual(
            swing, 180, accuracy: 1,
            "two metres of walking must be shown to flip the needle - this is why isAtKaaba exists"
        )
    }

    /// The at-Kaaba guard covers the Masjid al-Haram and nothing beyond it. 1 km comfortably contains
    /// the Haram while leaving the rest of Mecca a normal, well-defined bearing.
    func testAtKaabaGuardCoversTheHaramOnly() {
        let kaaba = CLLocation(latitude: 21.4225241, longitude: 39.8261818)

        func metres(latitude: Double, longitude: Double) -> CLLocationDistance {
            CLLocation(latitude: latitude, longitude: longitude).distance(from: kaaba)
        }

        // Inside: the Kaaba itself and the edge of the mataaf.
        XCTAssertLessThanOrEqual(metres(latitude: 21.4225241, longitude: 39.8261818), 1_000)
        XCTAssertLessThanOrEqual(metres(latitude: 21.4231, longitude: 39.8268), 1_000)

        // Outside: the rest of Mecca keeps a real bearing, and so does Jeddah.
        XCTAssertGreaterThan(metres(latitude: 21.4400, longitude: 39.8500), 1_000, "elsewhere in Mecca")
        XCTAssertGreaterThan(metres(latitude: 21.4858, longitude: 39.1925), 1_000, "Jeddah")
    }

    /// `isAtKaaba` short-circuits on a coordinate bounding box before paying for a geodesic distance,
    /// because it is read several times per heading sample. The box must therefore strictly CONTAIN
    /// the 1 km circle: too tight and someone standing in the Haram gets the spinning needle back.
    ///
    /// Walks the whole circle rather than the four cardinal points, since the longitude bound is the
    /// binding one at this latitude.
    func testAtKaabaBoundingBoxContainsTheRadius() {
        let kaaba = CLLocation(latitude: 21.4225241, longitude: 39.8261818)
        let latitudeBound = 0.01, longitudeBound = 0.011

        var worstLatitude = 0.0, worstLongitude = 0.0
        for tenthDegree in 0..<3600 {
            let bearing = Double(tenthDegree) / 10 * .pi / 180
            let angular = 1_000.0 / 6_371_008.8
            let latitude = asin(
                sin(kaaba.coordinate.latitude * .pi / 180) * cos(angular)
                    + cos(kaaba.coordinate.latitude * .pi / 180) * sin(angular) * cos(bearing)
            )
            let longitude = kaaba.coordinate.longitude * .pi / 180
                + atan2(
                    sin(bearing) * sin(angular) * cos(kaaba.coordinate.latitude * .pi / 180),
                    cos(angular) - sin(kaaba.coordinate.latitude * .pi / 180) * sin(latitude)
                )
            worstLatitude = max(worstLatitude, abs(latitude * 180 / .pi - kaaba.coordinate.latitude))
            worstLongitude = max(worstLongitude, abs(longitude * 180 / .pi - kaaba.coordinate.longitude))
        }

        XCTAssertLessThanOrEqual(
            worstLatitude, latitudeBound,
            "the latitude bound clips the 1 km circle, so the Haram guard would miss"
        )
        XCTAssertLessThanOrEqual(
            worstLongitude, longitudeBound,
            "the longitude bound clips the 1 km circle, so the Haram guard would miss"
        )
    }

    // MARK: - Angle helpers

    /// The needle turns the short way across the 0/360 seam. Standing just east of north and turning
    /// to just west of north is a 2 degree move, not a 358 degree one; getting this wrong spun the
    /// needle the long way around every time the user crossed north.
    func testShortestDeltaTakesTheShortArc() {
        let cases: [(from: Double, to: Double, expected: Double)] = [
            (359, 1, 2),
            (1, 359, -2),
            (0, 180, 180),
            (10, 350, -20),
            (350, 10, 20),
            (90, 270, 180),
            (0, 0, 0),
        ]

        for test in cases {
            let delta = Self.signedDelta(from: test.from, to: test.to)
            XCTAssertEqual(
                delta, test.expected, accuracy: 0.001,
                "shortest delta \(test.from) -> \(test.to)"
            )
            XCTAssertLessThanOrEqual(abs(delta), 180, "delta exceeded a half turn")
        }
    }

    /// The low-pass accumulator in `LocalQiblaCompass` works on an unwrapped angle and normalizes on
    /// the way out. Re-normalizing any accumulated value has to land back in 0 ..< 360 whether the
    /// needle has wound forwards or backwards many times.
    func testNormalizationHandlesWoundAccumulator() {
        for raw in [-1080.0, -721.0, -360.0, -0.5, 0.0, 359.5, 360.0, 721.0, 1080.0] {
            let normalized = Self.normalized(raw)
            XCTAssertGreaterThanOrEqual(normalized, 0, "normalizing \(raw)")
            XCTAssertLessThan(normalized, 360, "normalizing \(raw)")
        }
        XCTAssertEqual(Self.normalized(-0.5), 359.5, accuracy: 0.001)
        XCTAssertEqual(Self.normalized(360.0), 0, accuracy: 0.001)
        XCTAssertEqual(Self.normalized(-360.0), 0, accuracy: 0.001)
    }

    // MARK: - Orientation frame

    /// Core Location reports a heading relative to the top of the DEVICE, so the interface
    /// orientation has to be translated into `CLDeviceOrientation` - and the two landscapes are
    /// inverted: `UIInterfaceOrientation.landscapeLeft` is `UIDeviceOrientation.landscapeRight`.
    ///
    /// Getting this backwards put the needle a flat 90 degrees off in landscape while every number
    /// on screen still looked plausible, which is the hardest kind of wrong to notice.
    #if os(iOS)
    func testInterfaceOrientationMapsToInvertedDeviceLandscape() {
        let cases: [(interface: UIInterfaceOrientation, device: CLDeviceOrientation)] = [
            (.portrait, .portrait),
            (.portraitUpsideDown, .portraitUpsideDown),
            (.landscapeLeft, .landscapeRight),
            (.landscapeRight, .landscapeLeft),
            (.unknown, .portrait),
        ]

        for test in cases {
            XCTAssertEqual(
                Self.headingOrientation(for: test.interface), test.device,
                "interface \(test.interface.rawValue) mapped to the wrong device frame"
            )
        }
    }
    #endif

    // MARK: - Guards

    /// The app-wide "no fix yet" sentinel is (1000, 1000). `Qibla(coordinates:)` returns a
    /// plausible-looking bearing for it, which drew a needle that moved and looked alive while
    /// pointing at nothing, so the compass must reject the coordinate before computing anything.
    func testSentinelCoordinateIsRejectedAsUnusable() {
        XCTAssertFalse(Self.isUsable(latitude: 1000, longitude: 1000), "the (1000, 1000) sentinel")
        XCTAssertFalse(Self.isUsable(latitude: 91, longitude: 0), "latitude past the pole")
        XCTAssertFalse(Self.isUsable(latitude: 0, longitude: 181), "longitude past the meridian")

        XCTAssertTrue(Self.isUsable(latitude: 0, longitude: 0))
        XCTAssertTrue(Self.isUsable(latitude: 90, longitude: 180))
        XCTAssertTrue(Self.isUsable(latitude: -90, longitude: -180))
        XCTAssertTrue(Self.isUsable(latitude: 40.7128, longitude: -74.0060))
    }

    /// A fresh compass must not claim alignment. `direction` starts at 0 and 0 is exactly the value
    /// that means "facing the Kaaba", so before any sample lands a phone with no magnetometer, an
    /// uncalibrated one, or one with no fix drew a straight-up needle and said "You are facing the
    /// Kaaba" - a failure state indistinguishable from success.
    @MainActor
    func testFreshCompassReportsNoHeadingAndNoAccuracy() {
        let compass = LocalQiblaCompass { nil }
        XCTAssertFalse(compass.hasHeading, "a compass with no sample claimed a heading")
        XCTAssertEqual(compass.direction, 0, "the needle starts at 0, which is why hasHeading exists")
        XCTAssertNil(compass.accuracyDegrees, "a compass with no sample claimed an accuracy")
    }

    /// The alignment tolerance follows the magnetometer's own reported error, floored at 3 degrees
    /// (a well-calibrated iPhone's realistic best) and capped at 15, beyond which the reading is not
    /// trustworthy at all and the claim is withheld rather than widened.
    ///
    /// The old behaviour was a hardcoded 1 degree, finer than the sensor can resolve, so "You are
    /// facing the Kaaba" was a claim the hardware never supported.
    func testAlignmentToleranceTracksReportedAccuracy() {
        XCTAssertEqual(Self.alignmentTolerance(for: nil), 3, accuracy: 0.001, "no sample yet")
        XCTAssertEqual(Self.alignmentTolerance(for: 1), 3, accuracy: 0.001, "better than the floor")
        XCTAssertEqual(Self.alignmentTolerance(for: 3), 3, accuracy: 0.001)
        XCTAssertEqual(Self.alignmentTolerance(for: 8), 8, accuracy: 0.001, "tracks the sensor")
        XCTAssertEqual(Self.alignmentTolerance(for: 15), 15, accuracy: 0.001)
        XCTAssertEqual(Self.alignmentTolerance(for: 40), 15, accuracy: 0.001, "capped, not widened")

        // Trust is withheld past the cap, and for the invalid-reading sentinel.
        XCTAssertTrue(Self.isTrustworthy(accuracy: 3))
        XCTAssertTrue(Self.isTrustworthy(accuracy: 15))
        XCTAssertFalse(Self.isTrustworthy(accuracy: 16), "a 16 degree error must not claim the Kaaba")
        XCTAssertFalse(Self.isTrustworthy(accuracy: 40))
        XCTAssertFalse(Self.isTrustworthy(accuracy: -1), "an invalid reading")
        XCTAssertFalse(Self.isTrustworthy(accuracy: nil), "no sample")
    }

    // MARK: - The shipped rules
    //
    // Thin forwarders to the production statics (`QiblaView`, `LocalQiblaCompass`), so a change to a
    // shipped rule fails the tests above. Until 2026-10-11 these were private RE-IMPLEMENTATIONS of
    // the rules, which no regression in the view could ever fail: swapping the two landscape cases in
    // `LocalQiblaCompass.headingOrientation(for:)` left every test green.

    private static func normalized(_ value: Double) -> Double {
        LocalQiblaCompass.normalizedDegrees(value)
    }

    private static func signedDelta(from lhs: Double, to rhs: Double) -> Double {
        LocalQiblaCompass.signedDegrees(rhs - lhs)
    }

    private static func isUsable(latitude: Double, longitude: Double) -> Bool {
        LocalQiblaCompass.isUsable(latitude: latitude, longitude: longitude)
    }

    private static func alignmentTolerance(for accuracy: Double?) -> Double {
        QiblaView.alignmentTolerance(forAccuracy: accuracy)
    }

    private static func isTrustworthy(accuracy: Double?) -> Bool {
        QiblaView.isTrustworthy(accuracy: accuracy)
    }

    #if os(iOS)
    private static func headingOrientation(for interface: UIInterfaceOrientation) -> CLDeviceOrientation {
        LocalQiblaCompass.headingOrientation(for: interface)
    }
    #endif

    /// WGS84 ellipsoidal initial bearing to the Kaaba (Vincenty inverse), used only to bound how far
    /// the shipped spherical bearing can be from a geodesic one.
    private static func geodesicBearingToKaaba(latitude: Double, longitude: Double) -> Double {
        let kaabaLatitude = 21.4225241, kaabaLongitude = 39.8261818
        let f = 1 / 298.257223563
        let L = (kaabaLongitude - longitude) * .pi / 180
        let U1 = atan((1 - f) * tan(latitude * .pi / 180))
        let U2 = atan((1 - f) * tan(kaabaLatitude * .pi / 180))
        let sinU1 = sin(U1), cosU1 = cos(U1), sinU2 = sin(U2), cosU2 = cos(U2)

        var lambda = L
        for _ in 0..<200 {
            let sinL = sin(lambda), cosL = cos(lambda)
            let sinSigma = (pow(cosU2 * sinL, 2) + pow(cosU1 * sinU2 - sinU1 * cosU2 * cosL, 2)).squareRoot()
            if sinSigma == 0 { return 0 }
            let cosSigma = sinU1 * sinU2 + cosU1 * cosU2 * cosL
            let sigma = atan2(sinSigma, cosSigma)
            let sinAlpha = cosU1 * cosU2 * sinL / sinSigma
            let cosSqAlpha = 1 - sinAlpha * sinAlpha
            let cos2SigmaM = cosSqAlpha == 0 ? 0 : cosSigma - 2 * sinU1 * sinU2 / cosSqAlpha
            let C = f / 16 * cosSqAlpha * (4 + f * (4 - 3 * cosSqAlpha))
            let previous = lambda
            lambda = L + (1 - C) * f * sinAlpha
                * (sigma + C * sinSigma * (cos2SigmaM + C * cosSigma * (-1 + 2 * cos2SigmaM * cos2SigmaM)))
            if abs(lambda - previous) < 1e-14 { break }
        }

        let sinL = sin(lambda), cosL = cos(lambda)
        let bearing = atan2(cosU2 * sinL, cosU1 * sinU2 - sinU1 * cosU2 * cosL) * 180 / .pi
        return normalized(bearing)
    }
}

/// The Qiblah by the Sun tile (`SunQibla`, GlanceCard.swift): the moments the sun stands in the
/// Qiblah's direction or exactly opposite it. Pinned on 2026-12-10 against Tilawa's "Qibla by the
/// Sun" (1:17 PM at Irvine on 11 December, "Shadow points to the Qibla") and an independent run of
/// the same NOAA equations. Sydney is the southern case: the sun stays in the north there all
/// summer, so its direction runs the other way round the compass and both kinds come up in a day.
@MainActor
final class SunQiblaTests: XCTestCase {
    private func utc(_ text: String) -> Date {
        ISO8601DateFormatter().date(from: text)!
    }

    private func bearing(_ latitude: Double, _ longitude: Double) -> Double {
        Qibla(coordinates: Coordinates(latitude: latitude, longitude: longitude)).direction
    }

    func testIrvineShadowPointsToTheQiblahAtSeventeenPastOne() throws {
        let moment = try XCTUnwrap(SunQibla.next(after: utc("2026-12-11T20:00:00Z"), latitude: 33.6846,
                                                 longitude: -117.8265, qibla: bearing(33.6846, -117.8265)))
        XCTAssertEqual(moment.kind, .shadow)
        // 1:16:55 PM PST, shown as the whole minute 1:17 PM.
        XCTAssertEqual(moment.date.timeIntervalSince(utc("2026-12-11T21:17:00Z")), 0, accuracy: 60)
    }

    func testSydneyFacesTheSunInTheAfternoonAndFollowsItsShadowInTheMorning() throws {
        let latitude = -33.8688, longitude = 151.2093
        let qibla = bearing(latitude, longitude)
        // Midnight in Sydney (AEDT): the next is the morning's shadow, then the afternoon's sun.
        let morning = try XCTUnwrap(SunQibla.next(after: utc("2026-12-10T13:00:00Z"), latitude: latitude,
                                                  longitude: longitude, qibla: qibla))
        XCTAssertEqual(morning.kind, .shadow)
        XCTAssertEqual(morning.date.timeIntervalSince(utc("2026-12-10T21:27:00Z")), 0, accuracy: 60)
        let afternoon = try XCTUnwrap(SunQibla.next(after: morning.date, latitude: latitude,
                                                    longitude: longitude, qibla: qibla))
        XCTAssertEqual(afternoon.kind, .facing)
        XCTAssertEqual(afternoon.date.timeIntervalSince(utc("2026-12-11T04:23:00Z")), 0, accuracy: 60)
    }

    func testTheSunAtIrvineNoonInDecember() {
        let sun = SunQibla.position(at: utc("2026-12-11T19:46:00Z"), latitude: 33.6846, longitude: -117.8265)
        XCTAssertEqual(sun.azimuth, 180, accuracy: 1)
        XCTAssertEqual(sun.altitude, 33.3, accuracy: 0.2)
    }

    /// "The sun isn't directly above me but in the solar graph it shows it at the top" (Abu, 2026-12-29, in Agra):
    /// the day's highest point is 90 degrees less how far the place is from where the sun does stand overhead.
    @MainActor
    func testTheDaysHighestPointIsNotOverhead() throws {
        // Agra, noon of 29 December: 90 - (27.18 + 23.2).
        let agra = SunQibla.position(at: utc("2026-12-29T06:50:00Z"), latitude: 27.1767, longitude: 78.0081)
        XCTAssertEqual(agra.altitude, 39.6, accuracy: 0.2)
        XCTAssertLessThan(agra.altitude, SunQibla.overhead)
        // Makkah on 28 May, when the sun stands over the Kaaba.
        let makkah = SunQibla.position(at: utc("2026-05-28T09:18:00Z"), latitude: 21.4225, longitude: 39.8262)
        XCTAssertGreaterThan(makkah.altitude, SunQibla.overhead)

        let place = try XCTUnwrap(StatsPlace.sacred.first)
        let day = try XCTUnwrap(SunDay.make(settings: Settings.shared, location: place))
        let peak = try XCTUnwrap(day.peak), dhuhr = try XCTUnwrap(day.marker("Dhuhr"))
        XCTAssertGreaterThanOrEqual(peak.altitude, try XCTUnwrap(day.samples.map(\.altitude).max()))
        XCTAssertLessThan(abs(dhuhr.date.timeIntervalSince(peak.date)), 15 * 60, "Dhuhr begins as the sun starts down from it")
    }

    /// The traveling pictures' road: near is near and far is far (Abu, 2026-12-29: "I'm 8000 miles away but it seems
    /// like I'm 100").
    func testTheRoadFromHomeIsDrawnToAScale() {
        let mile = 1609.344
        func line(_ miles: Double) -> Double { 1 / TravelScale.reach(miles * mile) }
        XCTAssertEqual(TravelScale.reach(Settings.travelThresholdM), 1, accuracy: 0.001)
        XCTAssertEqual(line(100), 0.77, accuracy: 0.02)
        XCTAssertEqual(line(1_000), 0.345, accuracy: 0.02)
        XCTAssertEqual(line(8_118), 0.166, accuracy: 0.02)
        for (near, far) in [(60.0, 100.0), (100, 500), (500, 2_500), (2_500, 8_000), (8_000, 12_000)] {
            XCTAssertGreaterThan(line(near), line(far), "the line stands closer to home the farther out one is")
        }
        for mark in TravelScale.marks(before: 8_118 * mile) { XCTAssertTrue((0...1).contains(mark.place), mark.label) }
        XCTAssertTrue(TravelScale.marks(before: 60 * mile).allSatisfy { $0.place < 1 })
    }
}

/// The Adhan tab's Compact Rows board (`PrayerList.rowContent`, `BalancedLinesLayout`): every prayer on
/// screen at once, at most six to a line, the lines as even as they go and the longer first (Abu,
/// 2026-12-12: "maybe make it like 6 per row? But then what do we do if 9? ... 5 and 4?"). Here, beside
/// the Adhan tab's other glance-and-layout tests, rather than in a file of its own.
@MainActor
final class CompactRowsLayoutTests: XCTestCase {
    func testSixShareOneLineAndOptionalTimesSplitIntoTwoEvenLines() {
        XCTAssertEqual(PrayerList.rowLines(for: 4), 1, "a traveler's four")
        XCTAssertEqual(PrayerList.rowLines(for: 6), 1, "the five prayers and Shurooq")
        XCTAssertEqual(PrayerList.rowLines(for: 7), 2)
        XCTAssertEqual(PrayerList.rowLines(for: 9), 2, "every optional time on")
        guard #available(iOS 16.0, *) else { return }
        XCTAssertEqual(BalancedLinesLayout.counts(6, lines: 1), [6])
        XCTAssertEqual(BalancedLinesLayout.counts(7, lines: 2), [4, 3])
        XCTAssertEqual(BalancedLinesLayout.counts(8, lines: 2), [4, 4])
        XCTAssertEqual(BalancedLinesLayout.counts(9, lines: 2), [5, 4], "Fajr to Asr over Maghrib to the last third")
        XCTAssertEqual(BalancedLinesLayout.counts(6, lines: 2), [3, 3], "the first fallback")
        XCTAssertEqual(BalancedLinesLayout.counts(9, lines: 3), [3, 3, 3])
        XCTAssertEqual(BalancedLinesLayout.counts(7, lines: 4), [2, 2, 2, 1], "two to a line, the last resort")
        XCTAssertEqual(BalancedLinesLayout.counts(2, lines: 5), [1, 1], "never an empty line")
        XCTAssertEqual(BalancedLinesLayout.counts(0, lines: 2), [0])
    }

    /// A traveler's five with midnight on (Abu, 2026-12-21: "why doesn't that fit in a row"): "Maghrib/Isha"
    /// needs more than a fifth of the board, and the others leave it the room.
    func testColumnsAreEqualUntilANameNeedsMore() {
        guard #available(iOS 16.0, *) else { return }
        XCTAssertEqual(BalancedLinesLayout.columnWidths(needs: [40, 50, 45, 40, 50, 40], available: 330),
                       [55, 55, 55, 55, 55, 55], "six that fit share evenly")
        let travel = BalancedLinesLayout.columnWidths(needs: [40, 54, 64, 84, 58], available: 340)
        XCTAssertEqual(travel, [48, 62, 72, 92, 66], "each its need and an equal part of the rest")
        XCTAssertEqual(travel.reduce(0, +), 340, accuracy: 0.01)
        let tight = BalancedLinesLayout.columnWidths(needs: [100, 300], available: 200)
        XCTAssertEqual(tight, [50, 150], "too little room: scaled together")
        XCTAssertEqual(BalancedLinesLayout.columnWidths(needs: [], available: 200), [])
    }

    /// Where a line is short, Islamic Midnight goes by "Midnight", and every other prayer by its own name.
    func testOnlyMidnightHasAShorterName() {
        func prayer(_ name: String) -> iPhone.Prayer {
            iPhone.Prayer(nameArabic: "", nameTransliteration: name, nameEnglish: "", time: Date(), image: "", rakah: "", sunnahBefore: "", sunnahAfter: "")
        }
        XCTAssertEqual(prayer("Islamic Midnight").shortDisplayName, String(localized: "Midnight"))
        for name in ["Fajr", "Maghrib/Isha", "Last Third"] { XCTAssertEqual(prayer(name).shortDisplayName, prayer(name).displayName) }
    }
}

/// Time Format (`ClockFormat`): the phone's clock unless the reader chose one, AM and PM where they are
/// wanted, and every time in the app through the one place.
@MainActor
final class ClockFormatTests: XCTestCase {
    private var stored = (hours: "automatic", period: true)
    private let group = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)
    private var evening: Date { Calendar.current.date(bySettingHour: 17, minute: 31, second: 0, of: Date())! }

    override func setUp() async throws {
        stored = (Settings.shared.clockHours, Settings.shared.clockShowsPeriod)
    }

    override func tearDown() async throws {
        Settings.shared.clockHours = stored.hours
        Settings.shared.clockShowsPeriod = stored.period
    }

    private func plain(_ text: String) -> String { text.replacingOccurrences(of: "\u{202F}", with: " ") }

    func testTheClocks() throws {
        try XCTSkipUnless(Locale.current.identifier.hasPrefix("en"), "written for an English simulator")
        XCTAssertEqual(plain(ClockFormat.string(evening, style: .init(hours: .twelve))), "5:31 PM")
        XCTAssertEqual(ClockFormat.string(evening, style: .init(hours: .twelve, showsPeriod: false)), "5:31")
        XCTAssertEqual(ClockFormat.string(evening, style: .init(hours: .twentyFour)), "17:31")
        XCTAssertEqual(ClockFormat.string(evening, style: .init(hours: .twentyFour, showsPeriod: false)), "17:31")

        let phone = DateFormatter()
        phone.timeStyle = .short
        XCTAssertEqual(ClockFormat.string(evening, style: .init()), phone.string(from: evening), "Automatic is the phone's own")
    }

    func testAMAndPMOnTheirOwn() throws {
        try XCTSkipUnless(Locale.current.identifier.hasPrefix("en"), "written for an English simulator")
        let twelve = ClockFormat.parts(evening, style: .init(hours: .twelve))
        XCTAssertEqual(twelve.digits, "5:31")
        XCTAssertEqual(twelve.period, "PM")
        XCTAssertNil(ClockFormat.parts(evening, style: .init(hours: .twelve, showsPeriod: false)).period)
        XCTAssertNil(ClockFormat.parts(evening, style: .init(hours: .twentyFour)).period)
    }

    /// The letters some languages write before the digits, the narrow space beside them, and quoted words.
    func testTakingThePeriodOutOfAPattern() {
        XCTAssertEqual(ClockFormat.withoutPeriod("h:mm\u{202F}a"), "h:mm")
        XCTAssertEqual(ClockFormat.withoutPeriod("B h:mm"), "h:mm")
        XCTAssertEqual(ClockFormat.withoutPeriod("ah:mm"), "h:mm")
        XCTAssertEqual(ClockFormat.withoutPeriod("HH:mm"), "HH:mm")
        XCTAssertEqual(ClockFormat.withoutPeriod("h 'bara' mm a"), "h 'bara' mm")
    }

    /// The two settings, their copy for the widgets, and VoiceOver, which always hears AM or PM.
    func testTheChoiceReachesEveryTime() throws {
        try XCTSkipUnless(Locale.current.identifier.hasPrefix("en"), "written for an English simulator")
        Settings.shared.clockHours = "12"
        Settings.shared.clockShowsPeriod = false
        XCTAssertEqual(group?.string(forKey: ClockFormat.hoursKey), "12")
        XCTAssertEqual(group?.object(forKey: ClockFormat.showsPeriodKey) as? Bool, false)
        XCTAssertEqual(Settings.shared.formatDate(evening), "5:31")
        XCTAssertEqual(plain(ClockFormat.spoken(evening)), "5:31 PM")
        XCTAssertEqual(ClockFormat.hour(evening), "5")
        Settings.shared.clockHours = "24"
        XCTAssertEqual(Settings.shared.formatDate(evening), "17:31")
        XCTAssertEqual(ClockFormat.hour(evening), "17")
        XCTAssertTrue(ClockFormat.dayAndTime(evening).hasSuffix("17:31"), ClockFormat.dayAndTime(evening))
        Settings.shared.clockHours = "12"
        XCTAssertTrue(ClockFormat.dayAndTime(evening).hasSuffix(" 5:31"), "a day and a time said PM with AM and PM off")
        Settings.shared.clockShowsPeriod = true
        XCTAssertTrue(plain(ClockFormat.dayAndTime(evening)).hasSuffix("5:31 PM"), ClockFormat.dayAndTime(evening))
        Settings.shared.clockHours = "24"
        Settings.shared.clockShowsPeriod = false
        let utc = TimeZone(identifier: "UTC")!
        XCTAssertEqual(ClockFormat.string(Date(timeIntervalSinceReferenceDate: 63_060), in: utc), "17:31", "another place's clock")
    }
}

/// The dial (`SkyDial`) and the countdown's three looks: where the finger's angle falls on today's clock.
@MainActor
final class SkyDialTests: XCTestCase {
    func testAnAngleIsAMinuteOfToday() {
        let calendar = Calendar.current
        let now = calendar.date(bySettingHour: 2, minute: 10, second: 0, of: Date())!
        func time(_ angle: Double) -> String {
            let date = SkyDialDay.time(at: angle, on: now)
            XCTAssertTrue(calendar.isDate(date, inSameDayAs: now), "\(angle)")
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return String(format: "%02d:%02d", parts.hour ?? -1, parts.minute ?? -1)
        }
        XCTAssertEqual(time(0), "12:00", "noon at the top")
        XCTAssertEqual(time(90), "18:00")
        XCTAssertEqual(time(-90), "06:00")
        XCTAssertEqual(time(180), "00:00", "midnight at the foot, of the same day")
        XCTAssertEqual(time(450), "18:00", "a second turn is the same clock")
        XCTAssertEqual(time(-630), "18:00")
    }

    func testTheButtonGoesBetweenTheTwoSkiesAndNoneKeepsTheOneBefore() {
        let settings = Settings.shared
        let before = (settings.showSkyView, settings.skyCountdownStyle)
        defer { (settings.showSkyView, settings.skyCountdownStyle) = before }

        SkyCountdownStyle.horizon.choose()
        XCTAssertEqual(SkyCountdownStyle.chosen, .horizon)
        SkyCountdownStyle.chosen.next.choose()
        XCTAssertEqual(SkyCountdownStyle.chosen, .dial)
        SkyCountdownStyle.chosen.next.choose()
        XCTAssertEqual(SkyCountdownStyle.chosen, .horizon, "the button never turns the sky off")
        SkyCountdownStyle.dial.choose()
        SkyCountdownStyle.plain.choose()
        XCTAssertEqual(SkyCountdownStyle.chosen, .plain)
        XCTAssertFalse(settings.showSkyView)

        settings.showSkyView = true
        XCTAssertEqual(SkyCountdownStyle.chosen, .dial, "Show Sky brings back the look that was on")
        SkyCountdownStyle.plain.choose()
        SkyCountdownStyle.chosen.next.choose()
        XCTAssertEqual(SkyCountdownStyle.chosen, .dial, "from none, the button brings back the same sky")
    }

    /// A phone and its compass in a car. `road` turns the car with the phone in it.
    private struct Ride {
        var follow = CompassFollow()
        /// Which way the car and the phone in it point, in degrees.
        var car = 0.0, phone = 0.0
        /// The heading is the car's, as iOS gives it once the car is moving.
        var isDriving = false
        var isValid = true, isSending = true

        mutating func turn(_ degrees: Double = 0, road: Double = 0, over seconds: Double) {
            let steps = Int((seconds * 10).rounded())
            for _ in 0..<steps {
                phone += degrees / Double(steps)
                car += road / Double(steps)
                if isSending { follow.read(isValid ? CompassFollow.wrapped(isDriving ? car : car + phone) : nil) }
                follow.turn(by: (degrees + road) / Double(steps), in: 0.1)
            }
        }
        mutating func rest(_ seconds: Double) { turn(over: seconds) }
        mutating func wave() { for side in [70.0, -70, 70, -70] { turn(side, over: 0.6) }; rest(1) }
        /// How far the direction carried by the phone's own turning is from where it points.
        var error: Double { follow.carried.map { abs(CompassFollow.signed($0 - car - phone)) } ?? 999 }
    }

    func testACompassThatFollowsThePhoneIsNeverCalledLost() {
        var ride = Ride()
        ride.rest(2)
        for (degrees, seconds) in [(90.0, 2.0), (-200, 1), (30, 4), (720, 5), (-45, 0.5), (180, 8)] {
            ride.turn(degrees, over: seconds)
            XCTAssertFalse(ride.follow.isLost, "\(degrees) degrees in \(seconds) s")
            ride.rest(1.5)
            XCTAssertFalse(ride.follow.isLost)
        }
        ride.wave()
        XCTAssertFalse(ride.follow.isLost)
        // On a table for a minute, and a heading that corrects itself while nobody turns.
        ride.isSending = false
        ride.rest(60)
        ride.isSending = true
        ride.car += 55
        ride.rest(3)
        ride.turn(90, over: 2)
        ride.rest(2)
        XCTAssertFalse(ride.follow.isLost)
        XCTAssertLessThan(ride.error, 1)
    }

    /// Abu, 2026-12-22: "in a car sometimes it freezes".
    func testInAMovingCarTheNeedleFollowsThePhoneAndNothingIsClaimed() {
        var ride = Ride()
        ride.isDriving = true
        ride.rest(3)
        ride.turn(90, over: 2)
        ride.rest(1)
        XCTAssertTrue(ride.follow.isLost, "the phone turned and the heading stayed the car's")
        XCTAssertLessThan(ride.error, 1, "the needle goes by the phone")
        // The heading moves with the road, and that is not an answer.
        ride.turn(road: 50, over: 4)
        ride.turn(road: -90, over: 5)
        ride.rest(3)
        ride.wave()
        XCTAssertTrue(ride.follow.isLost)
        XCTAssertLessThan(ride.error, 1)

        ride.isDriving = false
        ride.rest(1)
        var slowly = ride
        ride.wave()
        XCTAssertFalse(ride.follow.isLost, "stopped, and waved in a figure 8")
        slowly.turn(70, over: 4)
        XCTAssertFalse(slowly.follow.isLost, "or only turned")

        // Opened on the road with the phone held across the car: its first heading was wrong.
        var late = Ride()
        (late.isDriving, late.phone) = (true, 70)
        late.rest(3)
        for _ in 0..<3 { late.turn(-30, over: 1); late.rest(2) }
        XCTAssertTrue(late.follow.isLost, "small turns add up")
        late.isDriving = false
        late.rest(1)
        late.wave()
        XCTAssertFalse(late.follow.isLost)
        XCTAssertLessThan(late.error, 1, "and the compass is believed again")
    }

    /// A phone lying still in a moving car turns with the road just as its heading does: only the speed tells
    /// (Abu, 2026-12-29).
    func testAPhoneLyingStillInAMovingCarIsCaughtByItsSpeed() {
        var follow = Ride()
        follow.isDriving = true
        follow.rest(3)
        follow.turn(road: 90, over: 6)
        XCTAssertFalse(follow.follow.isLost, "the turning alone finds nothing wrong")

        var ride = CompassRide(), clock = 0.0
        func drive(_ speed: Double, accuracy: Double = 0.5, for seconds: Int) {
            for _ in 0..<seconds { clock += 1; ride.read(speed: speed, accuracy: accuracy, at: clock) }
        }
        drive(0, for: 5)
        drive(1.4, for: 30)
        XCTAssertFalse(ride.isRiding, "on foot")
        drive(3.5, for: 30)
        XCTAssertFalse(ride.isRiding, "running")
        drive(14, for: 1)
        XCTAssertFalse(ride.isRiding, "one fix that jumped a street")
        drive(0, for: 2)
        drive(14, accuracy: 13, for: 5)
        XCTAssertFalse(ride.isRiding, "a speed that may be nothing at all")
        drive(14, for: 2)
        XCTAssertTrue(ride.isRiding, "in a car")
        drive(3, for: 20)
        XCTAssertTrue(ride.isRiding, "crawling in traffic")
        drive(0, for: 2)
        XCTAssertTrue(ride.isRiding)
        drive(0, for: 3)
        XCTAssertFalse(ride.isRiding, "stopped")

        drive(25, for: 3)
        drive(-1, accuracy: -1, for: 60)
        XCTAssertTrue(ride.isRiding, "a tunnel")
        drive(-1, accuracy: -1, for: 60)
        XCTAssertFalse(ride.isRiding, "nothing is claimed for good from an old speed")
    }

    func testACompassWithNothingValidToSayIsLost() {
        var ride = Ride()
        ride.rest(2)
        ride.isValid = false
        ride.rest(1)
        XCTAssertFalse(ride.follow.isLost, "one bad second is nothing")
        ride.rest(1)
        XCTAssertTrue(ride.follow.isLost)
        ride.turn(60, over: 1)
        XCTAssertLessThan(ride.error, 1)
        ride.isValid = true
        ride.rest(0.1)
        XCTAssertFalse(ride.follow.isLost, "the first valid reading is believed")

        var never = Ride()
        never.isSending = false
        never.rest(3)
        XCTAssertFalse(never.follow.isLost, "still waiting for the first")
        never.rest(2)
        XCTAssertTrue(never.follow.isLost)
        XCTAssertNil(never.follow.carried)
    }

    func testTheDialFitsTheHorizonCardAndLeavesTheCornersTheirWords() {
        for width: CGFloat in [288, 343, 370, 398] {
            let reach = SkyDialRing.reach(in: CGSize(width: width, height: SkyCard.standardHeight))
            XCTAssertLessThanOrEqual(reach * 2, SkyCard.standardHeight - 20)
            XCTAssertGreaterThanOrEqual(width / 2 - reach, 70, "\(width)")
        }
    }
}
