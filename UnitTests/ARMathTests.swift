import XCTest
import SceneKit
import simd
import Adhan
@testable import iPhone

/// The arithmetic under the AR views (iPhone/AR): where the sun and the moon are, which way north is from
/// the phone's sensors, and which side of the Kaaba is faced from a place.
///
/// None of it can be seen working on the simulator, which has no camera and no compass, so the published
/// worked examples (Meeus, Astronomical Algorithms, 2nd edition) and made-up phones stand in for the sky
/// and the hand.
final class ARMathTests: XCTestCase {

    // MARK: The sky

    /// Meeus 12.b: 1987 April 10, 19:21:00 UT, mean sidereal time 8h 34m 57.0896s.
    func testSiderealTime() {
        XCTAssertEqual(Celestial.greenwichSiderealTime(julianDay: 2446896.30625), (8 + 34.0 / 60 + 57.0896 / 3600) * 15, accuracy: 0.0001)
    }

    /// Meeus 25.a: 1992 October 13, 0h TD.
    func testSun() {
        let sun = Celestial.sunEquatorial(julianDay: 2448908.5)
        XCTAssertEqual(sun.rightAscension, 198.38083, accuracy: 0.0005)
        XCTAssertEqual(sun.declination, -7.78507, accuracy: 0.0005)
        XCTAssertEqual(sun.distance / 149_597_870.7, 0.99766, accuracy: 0.00002)
    }

    /// Meeus 47.a: 1992 April 12, 0h TD. The series here is cut short, so the moon is right to about a
    /// minute of arc: a thirtieth of its own width.
    func testMoon() {
        let ecliptic = Celestial.moonEcliptic(julianDay: 2448724.5)
        XCTAssertEqual(ecliptic.longitude, 133.162655, accuracy: 0.02)
        XCTAssertEqual(ecliptic.latitude, -3.229126, accuracy: 0.01)
        XCTAssertEqual(ecliptic.distance, 368409.7, accuracy: 60)
        let equatorial = Celestial.moonEquatorial(julianDay: 2448724.5)
        XCTAssertEqual(equatorial.rightAscension, 134.688470, accuracy: 0.02)
        XCTAssertEqual(equatorial.declination, 13.768368, accuracy: 0.02)
    }

    /// Meeus 13.b: Venus from Washington, 68.0337 degrees west of south, 15.1249 degrees up.
    func testHorizonCoordinates() {
        let venus = Celestial.Equatorial(rightAscension: 347.3193375, declination: -6.719892, distance: 1e12)
        let seen = Celestial.horizontal(venus, julianDay: 2446896.30625, latitude: 38.921389, longitude: -77.065556, refracted: false)
        XCTAssertEqual(seen.azimuth, 248.0337, accuracy: 0.003)
        XCTAssertEqual(seen.altitude, 15.1249, accuracy: 0.003)
    }

    /// Meeus 48.a: 1992 April 12, 0h TD, 0.6786 of the disc lit and growing.
    func testMoonLight() {
        let light = Celestial.moonLight(at: Date(timeIntervalSince1970: (2448724.5 - 2440587.5) * 86_400))
        XCTAssertEqual(light.fraction, 0.6786, accuracy: 0.003)
        XCTAssertTrue(light.isWaxing)
    }

    /// Greenwich at the 2026 spring equinox: the sun comes up due east about 06:03 UTC and stands about
    /// 38.5 degrees up in the south at noon.
    func testSunAtGreenwich() throws {
        var parts = DateComponents()
        parts.timeZone = TimeZone(identifier: "UTC")
        parts.year = 2026; parts.month = 3; parts.day = 20; parts.hour = 6; parts.minute = 3
        let calendar = Calendar(identifier: .gregorian)
        let rise = Celestial.sun(at: try XCTUnwrap(calendar.date(from: parts)), latitude: 51.4779, longitude: 0)
        XCTAssertEqual(rise.azimuth, 89.5, accuracy: 1.5)
        XCTAssertEqual(rise.altitude, 0, accuracy: 0.6)
        parts.hour = 12; parts.minute = 7
        let noon = Celestial.sun(at: try XCTUnwrap(calendar.date(from: parts)), latitude: 51.4779, longitude: 0)
        XCTAssertEqual(noon.azimuth, 180, accuracy: 1)
        XCTAssertEqual(noon.altitude, 38.5, accuracy: 0.3)
    }

    /// The app already knows where the sun is, for the Qiblah by the sun's shadow (`SunQibla`). The two were
    /// written apart from each other and must agree: to a fraction of a degree, the bending of light near the
    /// horizon aside (this one allows for it, that one does not).
    @MainActor
    func testSunAgreesWithTheAppsOwn() {
        let places = [(33.6846, -117.8265), (21.4225, 39.8262), (51.5, -0.12), (-33.87, 151.21), (64.15, -21.94)]
        for (latitude, longitude) in places {
            for hour in stride(from: 0.0, to: 24, by: 1.5) {
                let date = Date(timeIntervalSince1970: 1_798_200_000 + hour * 3_600)
                let mine = Celestial.sun(at: date, latitude: latitude, longitude: longitude)
                let theirs = SunQibla.position(at: date, latitude: latitude, longitude: longitude)
                guard mine.altitude > 5, mine.altitude < 80 else { continue }
                XCTAssertEqual(abs(ARMath.turn(from: mine.azimuth, to: theirs.azimuth)), 0, accuracy: 0.35,
                               "azimuth at \(latitude), \(longitude), hour \(hour)")
                XCTAssertEqual(mine.altitude, theirs.altitude, accuracy: 0.4, "altitude at \(latitude), \(longitude), hour \(hour)")
            }
        }
    }

    // MARK: Directions

    func testBearings() {
        let north: simd_double3 = ARMath.direction(azimuth: 0, altitude: 0)
        let east: simd_double3 = ARMath.direction(azimuth: 90, altitude: 0)
        XCTAssertEqual(north.z, -1, accuracy: 1e-12)
        XCTAssertEqual(east.x, 1, accuracy: 1e-12)
        let back = ARMath.bearing(of: ARMath.direction(azimuth: 123.4, altitude: 56.7) as simd_double3)
        XCTAssertEqual(back.azimuth, 123.4, accuracy: 1e-9)
        XCTAssertEqual(back.altitude, 56.7, accuracy: 1e-9)
        XCTAssertEqual(ARMath.turn(from: 350, to: 10), 20, accuracy: 1e-9)
        XCTAssertEqual(ARMath.turn(from: 10, to: 350), -20, accuracy: 1e-9)
        XCTAssertEqual(ARMath.wrapped(-10), 350, accuracy: 1e-9)
    }

    // MARK: Finding north

    private func rotation(_ axis: simd_double3, _ angle: Double) -> simd_double3x3 {
        simd_double3x3(simd_quatd(angle: angle, axis: simd_normalize(axis)))
    }

    /// Core Motion's frame (X north, Y west, Z up), written in the north frame (x east, y up, z south).
    private let referenceInNorth = simd_double3x3(columns: (simd_double3(0, 0, -1), simd_double3(-1, 0, 0), simd_double3(0, 1, 0)))

    private func attitude(deviceInNorth: simd_double3x3, transposed: Bool = false) -> ARDeviceAttitude {
        let matrix = deviceInNorth.transpose * referenceInNorth
        let rows = (transposed ? matrix.transpose : matrix).transpose
        return ARDeviceAttitude(row1: rows.columns.0, row2: rows.columns.1, row3: rows.columns.2,
                                gravity: deviceInNorth.transpose * simd_double3(0, -1, 0))
    }

    /// Two thousand phones held every which way, in a room whose north is turned by a known angle: the angle
    /// comes back exactly, whichever of the two ways Core Motion might write its matrix.
    func testNorthFromAnyPose() {
        var generator = SystemRandomNumberGenerator()
        var worst = 0.0
        var counted = 0
        // The camera's axes in the phone's: its right is the phone's bottom, its up the phone's right.
        let cameraInDevice = simd_double3x3(columns: (simd_double3(0, -1, 0), simd_double3(1, 0, 0), simd_double3(0, 0, 1)))
        for trial in 0 ..< 2_000 {
            let trueYaw = Double.random(in: -Double.pi ... Double.pi, using: &generator)
            let axis = simd_double3(.random(in: -1 ... 1, using: &generator), .random(in: -1 ... 1, using: &generator), .random(in: -1 ... 1, using: &generator))
            guard simd_length(axis) > 0.05 else { continue }
            let deviceInNorth = rotation(axis, Double.random(in: 0 ... 2 * .pi, using: &generator))
            let camera = rotation(simd_double3(0, 1, 0), trueYaw) * deviceInNorth * cameraInDevice
            guard let found = ARNorthFinder.northYaw(attitude(deviceInNorth: deviceInNorth, transposed: trial % 2 == 1), camera: camera) else { continue }
            counted += 1
            worst = max(worst, abs(ARNorthFinder.delta(from: found.yaw, to: trueYaw)), ARMath.radians(found.tiltMismatch))
        }
        XCTAssertGreaterThan(counted, 1_500)
        XCTAssertEqual(worst, 0, accuracy: 1e-9)
    }

    /// The phone's own axes, which the drawn world is turned by: a phone held upright and facing north has
    /// its right to the east, its top up and its face to the south.
    func testDeviceAxes() {
        let upright = simd_double3x3(columns: (simd_double3(1, 0, 0), simd_double3(0, 1, 0), simd_double3(0, 0, 1)))
        for transposed in [false, true] {
            let axes = ARNorthFinder.deviceAxes(attitude(deviceInNorth: upright, transposed: transposed))
            XCTAssertEqual(simd_distance(axes.columns.0, simd_double3(1, 0, 0)), 0, accuracy: 1e-9)
            XCTAssertEqual(simd_distance(axes.columns.1, simd_double3(0, 1, 0)), 0, accuracy: 1e-9)
            XCTAssertEqual(simd_distance(axes.columns.2, simd_double3(0, 0, 1)), 0, accuracy: 1e-9)
        }
        // And any other pose comes back as it was given.
        let tilted = rotation(simd_double3(0.3, 1, -0.4), 2.1)
        let axes = ARNorthFinder.deviceAxes(attitude(deviceInNorth: tilted))
        for column in 0 ..< 3 {
            XCTAssertEqual(simd_distance(axes[column], tilted[column]), 0, accuracy: 1e-9)
        }
    }

    /// A phone whose camera is seated the other way round from the one expected: gravity votes the wrong
    /// seating out, and north still comes out right.
    func testNorthSurvivesAnotherCameraSeating() {
        var finder = ARNorthFinder()
        let trueYaw = 0.7
        var time = 0.0, worst = 0.0
        let cameraInDevice = simd_double3x3(columns: (simd_double3(0, 1, 0), simd_double3(-1, 0, 0), simd_double3(0, 0, 1)))
        for step in 0 ..< 600 {
            time += 1.0 / 60
            let pitch = 1.2 + 0.2 * sin(Double(step) / 40), roll = 0.3 * sin(Double(step) / 25), heading = Double(step) / 100
            let deviceInNorth = rotation(simd_double3(0, 1, 0), -heading) * rotation(simd_double3(1, 0, 0), pitch) * rotation(simd_double3(0, 0, 1), roll)
            let camera = rotation(simd_double3(0, 1, 0), trueYaw) * deviceInNorth * cameraInDevice
            finder.add(attitude(deviceInNorth: deviceInNorth), camera: camera, at: time)
            if step > 300, let yaw = finder.yaw { worst = max(worst, abs(ARNorthFinder.delta(from: yaw, to: trueYaw))) }
        }
        XCTAssertEqual(finder.quarterTurn, 3)
        XCTAssertEqual(worst, 0, accuracy: 0.02)
    }

    /// Pointing the phone at the sun gives north exactly, and a lamp at the wrong height is refused.
    func testSighting() throws {
        let trueYaw = -1.1
        let room = rotation(simd_double3(0, 1, 0), trueYaw)
        let sun: simd_double3 = ARMath.direction(azimuth: 203, altitude: 31)
        let yaw = try XCTUnwrap(ARNorthFinder.yaw(sighting: room * sun, ofAzimuth: 203, altitude: 31))
        XCTAssertEqual(ARNorthFinder.delta(from: yaw, to: trueYaw), 0, accuracy: 1e-9)
        let lamp: simd_double3 = ARMath.direction(azimuth: 203, altitude: 55)
        XCTAssertNil(ARNorthFinder.yaw(sighting: room * lamp, ofAzimuth: 203, altitude: 31))
    }

    // MARK: The side of the Kaaba that is faced

    /// The door's wall faces north-east, so the lands to the north-east of Makkah face it, and so on round:
    /// the Earth's curve is in the bearing someone ARRIVES on, not the one they set out on.
    func testFacedPart() {
        // Arriving from the north-east, heading south-west: the door's wall.
        XCTAssertEqual(ARQiblaScene.facedPart(finalBearing: 240), .doorWall)
        // From the south-east: the wall between the Black Stone and the Yemeni Corner.
        XCTAssertEqual(ARQiblaScene.facedPart(finalBearing: 330), .southEastWall)
        // From the south-west: the wall opposite the door.
        XCTAssertEqual(ARQiblaScene.facedPart(finalBearing: 60), .backWall)
        // From the north-west: the wall the Hijr lies against.
        XCTAssertEqual(ARQiblaScene.facedPart(finalBearing: 150), .hijrWall)
        // The corners, each seen along its own diagonal.
        let corner = ARMath.degrees(atan2(Double(KaabaModel.longWall), Double(KaabaModel.shortWall)))
        XCTAssertEqual(ARQiblaScene.facedPart(finalBearing: KaabaModel.doorWallAzimuth + corner + 180), .blackStoneCorner)
        XCTAssertEqual(ARQiblaScene.facedPart(finalBearing: KaabaModel.doorWallAzimuth + 180 - corner + 180), .yemeniCorner)
        XCTAssertEqual(ARQiblaScene.facedPart(finalBearing: KaabaModel.doorWallAzimuth + 180 + corner + 180), .shamiCorner)
        XCTAssertEqual(ARQiblaScene.facedPart(finalBearing: KaabaModel.doorWallAzimuth - corner + 180), .iraqiCorner)
    }

    /// New York faces the wall of the Hijr, Jakarta the Black Stone's side and Sanaa the Yemeni Corner's, as
    /// the corners' own names say.
    func testFacedPartFromCities() {
        func part(_ latitude: Double, _ longitude: Double) -> ARQiblaScene.FacedPart {
            ARQiblaScene.facedPart(finalBearing: ARQiblaModel.finalBearing(latitude: latitude, longitude: longitude))
        }
        XCTAssertEqual(part(40.7128, -74.0060), .hijrWall)
        XCTAssertTrue([.blackStoneCorner, .southEastWall, .doorWall].contains(part(-6.2088, 106.8456)), "Jakarta: \(part(-6.2088, 106.8456))")
        XCTAssertTrue([.yemeniCorner, .southEastWall, .backWall].contains(part(15.3694, 44.1910)), "Sanaa: \(part(15.3694, 44.1910))")
        XCTAssertTrue([.iraqiCorner, .doorWall, .hijrWall].contains(part(33.3152, 44.3661)), "Baghdad: \(part(33.3152, 44.3661))")
        XCTAssertTrue([.shamiCorner, .hijrWall, .backWall].contains(part(33.5138, 36.2765)), "Damascus: \(part(33.5138, 36.2765))")
    }

    /// The small Kaaba on the horizon is turned so that the side toward the viewer is the side they face.
    func testDoorWallBearing() {
        // Someone who sets out and arrives on the same bearing sees the building as a map would show it.
        XCTAssertEqual(ARQiblaScene.doorWallBearing(initial: 100, final: 100), KaabaModel.doorWallAzimuth, accuracy: 1e-9)
        // New York sets out at about 58 degrees and arrives at about 139: the building is turned back by the difference.
        XCTAssertEqual(ARQiblaScene.doorWallBearing(initial: 58.5, final: 138.9), ARMath.wrapped(KaabaModel.doorWallAzimuth - 80.4), accuracy: 1e-9)
    }

    // MARK: The shadow stick

    /// A shadow is as long as the thing is tall over the tangent of the sun's height, and lies away from the sun.
    func testShadow() throws {
        XCTAssertEqual(try XCTUnwrap(ARShadowStick.ratio(altitude: 45)), 1, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(ARShadowStick.ratio(altitude: 26.565051177)), 2, accuracy: 1e-6)
        // The sun down, or on the horizon: no shadow.
        XCTAssertNil(ARShadowStick.ratio(altitude: 0))
        XCTAssertNil(ARShadowStick.ratio(altitude: -10))
        XCTAssertNil(ARShadowStick.tip(azimuth: 90, altitude: 0.2))
        // The sun in the south throws it north (-z), the sun in the east throws it west (-x).
        let north = try XCTUnwrap(ARShadowStick.tip(azimuth: 180, altitude: 45, height: 1))
        XCTAssertEqual(north.x, 0, accuracy: 1e-5)
        XCTAssertEqual(north.y, 0, accuracy: 1e-6)
        XCTAssertEqual(north.z, -1, accuracy: 1e-5)
        let west = try XCTUnwrap(ARShadowStick.tip(azimuth: 90, altitude: 45, height: 2))
        XCTAssertEqual(west.x, -2, accuracy: 1e-5)
        XCTAssertEqual(west.z, 0, accuracy: 1e-5)
    }

    /// Asr begins when a shadow has grown past its noon length by the length of what casts it, or by twice
    /// that in the Hanafi school: the rule the prayer list's own times are worked out by. The stick's shadow
    /// has to say the same at those times, or its ring would sit where the shadow never is at Asr.
    func testShadowAtAsrAgreesWithThePrayerList() throws {
        // The library keeps a place's two numbers to itself, so they are held here and the place made from them.
        let cases: [(latitude: Double, longitude: Double, day: DateComponents)] = [
            (33.6846, -117.8265, DateComponents(year: 2026, month: 12, day: 26)),
            (51.5, -0.12, DateComponents(year: 2026, month: 6, day: 21)),
            (-33.87, 151.21, DateComponents(year: 2026, month: 3, day: 20)),
        ]
        for (latitude, longitude, day) in cases {
            let place = Coordinates(latitude: latitude, longitude: longitude)
            func ratio(_ date: Date) -> Double {
                ARShadowStick.ratio(altitude: Celestial.sun(at: date, latitude: latitude, longitude: longitude).altitude) ?? .infinity
            }
            var parameters = CalculationMethod.muslimWorldLeague.params
            parameters.madhab = .shafi
            let standard = try XCTUnwrap(PrayerTimes(coordinates: place, date: day, calculationParameters: parameters))
            // The shortest shadow of the day, to the half minute, about the list's Dhuhr.
            let noon = stride(from: -900.0, through: 900, by: 30).map { ratio(standard.dhuhr.addingTimeInterval($0)) }.min() ?? .infinity
            XCTAssertEqual(ratio(standard.asr), noon + 1, accuracy: 0.05, "standard Asr at \(latitude)")
            parameters.madhab = .hanafi
            let hanafi = try XCTUnwrap(PrayerTimes(coordinates: place, date: day, calculationParameters: parameters))
            XCTAssertEqual(ratio(hanafi.asr), noon + 2, accuracy: 0.08, "Hanafi Asr at \(latitude)")
        }
    }

    /// Every part of the model that carries a label has words behind it, and none without a source claims one.
    /// In the drawn sky the stick's stone hides what is under the horizon, but only where it lies: a
    /// name is dropped when the sight line to its thing comes down on the stone, and kept past its edge.
    func testStoneCoversOnlyWhatLiesUnderIt() {
        // The stick stood 1.8 m to the north of the eye.
        let foot = simd_float3(0, -1.45, -1.8)
        // Nothing above the horizon is under the floor.
        XCTAssertFalse(ARSkyModel.stoneCovers(azimuth: 0, altitude: 20, foot: foot))
        XCTAssertFalse(ARSkyModel.stoneCovers(azimuth: 0, altitude: 0, foot: foot))
        // Steeply down, any way round: the sight line lands at the feet, on the stone.
        for azimuth in stride(from: 0.0, to: 360, by: 45) {
            XCTAssertTrue(ARSkyModel.stoneCovers(azimuth: azimuth, altitude: -45, foot: foot), "\(azimuth)")
        }
        // Just under the horizon it lands far past the stone's edge.
        XCTAssertFalse(ARSkyModel.stoneCovers(azimuth: 0, altitude: -3, foot: foot))
        // 12 degrees down it lands 6.8 m out: on the stone to the north, where the stone reaches
        // further, and off it to the south.
        XCTAssertTrue(ARSkyModel.stoneCovers(azimuth: 0, altitude: -12, foot: foot))
        XCTAssertFalse(ARSkyModel.stoneCovers(azimuth: 180, altitude: -12, foot: foot))
    }

    // MARK: The stars

    private func separation(_ a: String, _ b: String) throws -> Double {
        let first = try XCTUnwrap(ARStar.all.first { $0.id == a }), second = try XCTUnwrap(ARStar.all.first { $0.id == b })
        let r1 = ARMath.radians(first.rightAscension), d1 = ARMath.radians(first.declination)
        let r2 = ARMath.radians(second.rightAscension), d2 = ARMath.radians(second.declination)
        return ARMath.degrees(acos(sin(d1) * sin(d2) + cos(d1) * cos(d2) * cos(r1 - r2)))
    }

    /// The catalogue against distances between stars that any atlas gives: a slip in one star's place
    /// shows in the shapes it belongs to.
    func testStarsKeepTheirShapes() throws {
        // The Summer Triangle.
        XCTAssertEqual(try separation("vega", "deneb"), 23.85, accuracy: 0.05)
        XCTAssertEqual(try separation("vega", "altair"), 34.20, accuracy: 0.05)
        XCTAssertEqual(try separation("deneb", "altair"), 38.01, accuracy: 0.05)
        // Orion: shoulder to foot, and the belt's three evenly spaced.
        XCTAssertEqual(try separation("betelgeuse", "rigel"), 18.6, accuracy: 0.1)
        XCTAssertEqual(try separation("mintaka", "alnilam"), 1.4, accuracy: 0.1)
        XCTAssertEqual(try separation("alnilam", "alnitak"), 1.4, accuracy: 0.1)
        // The Big Dipper's pointers, and five times their gap on to the North Star.
        XCTAssertEqual(try separation("dubhe", "merak"), 5.4, accuracy: 0.1)
        XCTAssertEqual(try separation("dubhe", "polaris"), 28.7, accuracy: 0.2)
        XCTAssertEqual(try separation("merak", "polaris"), try separation("merak", "dubhe") + separation("dubhe", "polaris"), accuracy: 0.2)
        // The Twins, and the two dog stars.
        XCTAssertEqual(try separation("castor", "pollux"), 4.5, accuracy: 0.1)
        XCTAssertEqual(try separation("sirius", "procyon"), 25.7, accuracy: 0.1)

        XCTAssertEqual(Set(ARStar.all.map(\.id)).count, ARStar.all.count, "an id twice")
        XCTAssertEqual(ARStar.all.map(\.magnitude), ARStar.all.map(\.magnitude).sorted(), "brightest first")
        for star in ARStar.all where star.isNamed {
            XCTAssertFalse(star.words.name.isEmpty, star.id)
        }
        XCTAssertEqual(ARStar.all.filter(\.isNamed).count, 23)
    }

    func testStarsStandWhereTheSkyHasThem() throws {
        // Irvine, 26 December 2026, nine in the evening there.
        let latitude = 33.6846, longitude = -117.8265
        let evening = Date(timeIntervalSince1970: 1_798_347_600)
        func point(_ id: String, at date: Date? = nil) throws -> CelestialPoint {
            ARStarField.point(of: try XCTUnwrap(ARStar.all.first { $0.id == id }), at: date ?? evening, latitude: latitude, longitude: longitude)
        }
        // The North Star stands due north, as high as the place's latitude, within its own small circle.
        for hours in stride(from: 0.0, to: 24, by: 6) {
            let polaris = try point("polaris", at: evening.addingTimeInterval(hours * 3_600))
            XCTAssertEqual(polaris.altitude, latitude, accuracy: 0.9)
            XCTAssertLessThan(abs(ARMath.turn(from: 0, to: polaris.azimuth)), 1.0)
        }
        // Orion climbing in the south-east on a winter evening, Sirius under it, Deneb going down in the north-west.
        let sirius = try point("sirius")
        XCTAssertEqual(sirius.azimuth, 129, accuracy: 2)
        XCTAssertEqual(sirius.altitude, 22, accuracy: 2)
        XCTAssertEqual(try point("betelgeuse").altitude, 47, accuracy: 2)
        XCTAssertEqual(try point("deneb").azimuth, 315, accuracy: 2)
        // Crossing the meridian, a star stands 90 less the latitude plus its declination high: Sirius 39.6.
        var highest = 0.0
        for minute in stride(from: 0.0, to: 24 * 60, by: 2) {
            highest = max(highest, try point("sirius", at: evening.addingTimeInterval(minute * 60)).altitude)
        }
        XCTAssertEqual(highest, 90 - latitude - 16.74, accuracy: 0.15)
        // Achernar, far south, never clears Irvine's horizon by more than a hair.
        var achernar = -90.0
        for minute in stride(from: 0.0, to: 24 * 60, by: 5) {
            achernar = max(achernar, try point("achernar", at: evening.addingTimeInterval(minute * 60)).altitude)
        }
        XCTAssertLessThan(achernar, 1.0)

        // Out when it is dark, away by day.
        XCTAssertEqual(ARStarField.darkness(sunAltitude: 10), 0)
        XCTAssertEqual(ARStarField.darkness(sunAltitude: -4), 0)
        XCTAssertEqual(ARStarField.darkness(sunAltitude: -9), 1)
        XCTAssertEqual(ARStarField.darkness(sunAltitude: -40), 1)
        let field = ARStarField(radius: 60)
        field.setMoment(julianDay: Celestial.julianDay(evening), latitude: latitude, longitude: longitude, sunAltitude: -51)
        XCTAssertTrue(field.shown.isSuperset(of: ["sirius", "rigel", "betelgeuse", "aldebaran", "capella", "polaris"]))
        XCTAssertFalse(field.shown.contains("vega"), "Vega has set")
        XCTAssertFalse(field.shown.contains("canopus"), "Canopus has not risen yet")
        field.setMoment(julianDay: Celestial.julianDay(evening), latitude: latitude, longitude: longitude, sunAltitude: 30)
        XCTAssertTrue(field.shown.isEmpty)
        field.isWanted = false
        field.setMoment(julianDay: Celestial.julianDay(evening), latitude: latitude, longitude: longitude, sunAltitude: -51)
        XCTAssertTrue(field.shown.isEmpty)
    }

    // MARK: The new crescent

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func moment(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        Self.utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    /// The worked evenings of the test's own paper (Yallop, NAO Technical Note 69, appendix A: London, 1998):
    /// the birth of the moon, then each evening's sunset, moonset and verdict.
    func testCrescentAgreesWithThePaper() {
        typealias Row = (birth: Date, evenings: [(sunset: (Int, Int), moonset: (Int, Int), chance: CrescentEvening.Chance)])
        let rows: [Row] = [
            (moment(1998, 1, 28, 6, 1), [((16, 43), (17, 21), .tooThin), ((16, 44), (18, 39), .easy)]),
            (moment(1998, 2, 26, 17, 26), [((17, 35), (17, 30), .setsFirst), ((17, 37), (18, 51), .easy)]),
            (moment(1998, 3, 28, 3, 14), [((18, 27), (19, 4), .tooThin), ((18, 29), (20, 26), .easy)]),
            (moment(1998, 5, 25, 19, 32), [((20, 0), (19, 25), .setsFirst), ((20, 1), (20, 37), .tooThin), ((20, 2), (21, 40), .easy)]),
            (moment(1998, 8, 22, 2, 3), [((19, 9), (19, 22), .tooThin), ((19, 7), (19, 47), .clearSky)]),
            (moment(1998, 9, 20, 17, 1), [((18, 4), (18, 14), .tooThin), ((18, 2), (18, 36), .tooThin), ((18, 0), (18, 58), .easy)]),
        ]
        for row in rows {
            let birth = Celestial.newMoon(after: row.birth.addingTimeInterval(-5 * 86_400))
            XCTAssertEqual(birth.timeIntervalSince(row.birth), 0, accuracy: 180, "\(row.birth)")
            let evenings = Celestial.crescentEvenings(after: birth, latitude: 51.5, longitude: -10.0 / 60)
            XCTAssertGreaterThanOrEqual(evenings.count, row.evenings.count)
            for (mine, theirs) in zip(evenings, row.evenings) {
                func at(_ time: (Int, Int)) -> Date {
                    Self.utc.date(bySettingHour: time.0, minute: time.1, second: 0, of: mine.sunset)!
                }
                XCTAssertEqual(mine.sunset.timeIntervalSince(at(theirs.sunset)), 0, accuracy: 120, "\(mine.sunset)")
                XCTAssertEqual(mine.moonset.timeIntervalSince(at(theirs.moonset)), 0, accuracy: 150, "\(mine.sunset)")
                XCTAssertEqual(mine.chance, theirs.chance, "\(mine.sunset)")
                XCTAssertEqual(mine.best.timeIntervalSince(mine.sunset), mine.lag * 4 / 9, accuracy: 1)
            }
        }
    }

    /// January 2027 from Irvine: nothing on the 7th, the crescent in a very clear sky on the 8th, easy on the
    /// 9th. Whoever asks is shown the first evening still ahead.
    func testNextCrescent() throws {
        let latitude = 33.6846, longitude = -117.8265
        let before = try XCTUnwrap(Celestial.nextCrescent(from: moment(2026, 12, 28), latitude: latitude, longitude: longitude))
        XCTAssertEqual(before.evenings.map(\.chance), [.setsFirst, .clearSky, .easy])
        XCTAssertEqual(before.first, 1)
        let evening = before.evenings[1]
        XCTAssertEqual(evening.lag / 60, 55, accuracy: 2)
        XCTAssertEqual(evening.place.altitude, 5, accuracy: 0.7)
        XCTAssertLessThan(evening.turnFromSunset, 0, "to the left of where the sun went down")
        // While it is up it is still that evening; once it is down, the next one; after the third, next month's.
        let during = try XCTUnwrap(Celestial.nextCrescent(from: evening.best, latitude: latitude, longitude: longitude))
        XCTAssertEqual(during.first, 1)
        let after = try XCTUnwrap(Celestial.nextCrescent(from: evening.moonset.addingTimeInterval(60), latitude: latitude, longitude: longitude))
        XCTAssertEqual(after.first, 2)
        let later = try XCTUnwrap(Celestial.nextCrescent(from: before.evenings[2].moonset.addingTimeInterval(60), latitude: latitude, longitude: longitude))
        XCTAssertEqual(later.evenings[0].conjunction.timeIntervalSince(evening.conjunction) / 86_400, 29.5, accuracy: 0.4)
        // Where the sun does not come up all day, or does not go down, there may be no evening: never a crash.
        for month in [1, 6] { _ = Celestial.nextCrescent(from: moment(2027, month, 5), latitude: 78.2, longitude: 15.6) }
    }

    /// The solstices of 2026 and 2027 as published (20:50 on 21 December, 14:11 on 21 June, UTC), and how
    /// long the days are then: which is which turns over with the half of the Earth.
    func testLongestAndShortestDay() throws {
        let now = moment(2026, 12, 27, 20)
        XCTAssertEqual(Celestial.sunReaches(270, near: now).timeIntervalSince(moment(2026, 12, 21, 20, 50)), 0, accuracy: 600)
        XCTAssertEqual(Celestial.sunReaches(90, near: now).timeIntervalSince(moment(2027, 6, 21, 14, 11)), 0, accuracy: 600)
        #if HAS_ADHAN
        func hours(_ day: ARSkyScene.YearDay) -> Double? {
            day.rise.flatMap { rise in day.set.map { $0.timeIntervalSince(rise) / 3_600 } }
        }
        let irvine = ARSkyModel.yearDays(near: now, latitude: 33.6846, longitude: -117.8265)
        XCTAssertEqual(irvine.map(\.isLongest), [true, false])
        XCTAssertEqual(try XCTUnwrap(hours(irvine[0])), 14.4, accuracy: 0.05)
        XCTAssertEqual(try XCTUnwrap(hours(irvine[1])), 9.9, accuracy: 0.05)
        let sydney = ARSkyModel.yearDays(near: now, latitude: -33.87, longitude: 151.2)
        XCTAssertEqual(sydney.map(\.isLongest), [false, true])
        XCTAssertGreaterThan(try XCTUnwrap(hours(sydney[1])), try XCTUnwrap(hours(sydney[0])))
        for day in ARSkyModel.yearDays(near: now, latitude: 69.6, longitude: 18.95) { XCTAssertNil(day.rise) }
        #endif
    }

    // MARK: The map of the Hajj

    func testHajjGroundUnpacks() {
        XCTAssertEqual(HajjTerrain.heights.count, 36_738)
        XCTAssertEqual(Int(HajjTerrain.heights.min() ?? 0), 208)
        XCTAssertEqual(Int(HajjTerrain.heights.max() ?? 0), 937)
    }

    /// Every part of the way the days name is on the map, every one on the map is in some day, and lighting a
    /// day's part changes the one map it is asked of and no other.
    func testHajjDaysLightTheWay() {
        XCTAssertEqual(HolySite.hajj.steps.count, 5)
        XCTAssertTrue(HolySite.mosques.allSatisfy { $0.steps.isEmpty })
        XCTAssertFalse(HolySite.mosques.contains(.hajj))
        XCTAssertEqual(Set(HajjGuide.steps.flatMap(\.legs)), Set(HajjModel.legs))
        XCTAssertEqual(Set(HajjGuide.steps.map(\.id)).count, 5)
        for step in HajjGuide.steps { XCTAssertLessThan(simd_length(simd_float2(step.middle.x, step.middle.z)), HajjModel.radius, step.id) }

        func look(_ root: SCNNode) -> [String: CGFloat] {
            var out: [String: CGFloat] = [:]
            root.enumerateHierarchy { node, _ in
                if let name = node.name, name.hasPrefix("leg.") { out[name] = node.isHidden ? 0 : node.opacity }
            }
            return out
        }
        let map = HolySite.hajj.makeModel(), other = HolySite.hajj.makeModel()
        let whole = look(map)
        XCTAssertEqual(Set(whole.keys), Set(HajjModel.legs.map { "leg." + $0 }))
        HajjModel.light(["toArafah"], in: map)
        let lit = look(map)
        XCTAssertEqual(lit["leg.toArafah"], whole["leg.toArafah"])
        for leg in HajjModel.legs where leg != "toArafah" {
            XCTAssertLessThan(lit["leg." + leg] ?? 1, whole["leg." + leg] ?? 0, leg)
        }
        XCTAssertEqual(look(other), whole, "another map on another screen is not touched")
        HajjModel.light(nil, in: map)
        XCTAssertEqual(look(map), whole)
    }

    func testEveryPartIsExplained() {
        for site in HolySite.allCases {
            XCTAssertFalse(site.parts.isEmpty, site.rawValue)
            XCTAssertEqual(Set(site.parts.map(\.id)).count, site.parts.count, "a place of \(site.rawValue) is named twice")
            XCTAssertEqual(Set(site.parts.map(\.rank)).count, site.parts.count, "two places of \(site.rawValue) share a rank")
            for part in site.parts {
                let info = site.info(part.id)
                XCTAssertNotNil(info, "\(site.rawValue) \(part.id)")
                XCTAssertFalse(info?.detail.isEmpty ?? true)
                XCTAssertFalse(site.label(part.id).isEmpty)
                XCTAssertNotEqual(site.label(part.id), part.id, "no label for \(site.rawValue) \(part.id)")
                // A label points at something inside the model, and above the ground.
                XCTAssertLessThanOrEqual(simd_length(simd_float2(part.position.x, part.position.z)), site.radius, "\(site.rawValue) \(part.id)")
                XCTAssertGreaterThan(part.position.y, 0, "\(site.rawValue) \(part.id)")
                if let facing = part.facing { XCTAssertEqual(simd_length(facing), 1, accuracy: 1e-4) }
            }
        }
    }

    /// A phone held sideways has the card at its side: the model stands beside it, whole.
    func testAModelStandsClearOfTheCardOnAWideScreen() {
        for size in [CGSize(width: 874, height: 402), CGSize(width: 667, height: 375), CGSize(width: 1194, height: 834)] {
            let clear = ARStage.clearWidth(size)
            XCTAssertLessThanOrEqual(clear + ARStage.sideCard, size.width)
            for site in HolySite.allCases {
                let rest = site.rest
                let eye = ARStage.orbitRest(size: size, target: rest.target, distance: rest.distance, halfWidth: rest.halfWidth)
                let across = eye.distance * tan(21 * .pi / 180) * Float(clear / size.height)
                XCTAssertGreaterThan(across, rest.halfWidth, "\(site.rawValue) is wider than what the card leaves at \(size)")
            }
        }
        let tall = CGSize(width: 402, height: 874)
        XCTAssertEqual(ARStage.clearWidth(tall), tall.width, "the card is across the foot of a tall screen")
    }

    func testEveryModelStandsInARoom() {
        for site in HolySite.allCases {
            let sizes = site.sizes
            XCTAssertGreaterThanOrEqual(sizes.count, 2, site.rawValue)
            XCTAssertEqual(Set(sizes.map(\.id)).count, sizes.count)
            // The first size is the one for a table: under a metre and a half across, ground and all.
            XCTAssertLessThan(sizes[0].scale * site.radius * 2, 1.5, site.rawValue)
            for (smaller, larger) in zip(sizes, sizes.dropFirst()) { XCTAssertLessThan(smaller.scale, larger.scale) }
            let rest = site.rest
            XCTAssertGreaterThan(rest.distance, 0)
            XCTAssertGreaterThan(rest.halfWidth, 0)
            XCTAssertTrue((2 ... 85).contains(rest.altitude), site.rawValue)
        }
        // Only the Kaaba is small enough to stand at its true size.
        XCTAssertEqual(HolySite.kaaba.sizes.last?.scale, 1)
        XCTAssertNotNil(HolySite.kaaba.sizes.last?.standsOff)
        XCTAssertNil(HolySite.nabawi.sizes.last?.standsOff)
        XCTAssertNil(HolySite.aqsa.sizes.last?.standsOff)
        XCTAssertNil(HolySite.hajj.sizes.last?.standsOff)
        XCTAssertNotNil(HolySite.kaaba.makeRing())
        XCTAssertNil(HolySite.nabawi.makeRing())
    }
}
