// Where the sun and the moon are in the sky, for the AR views: an azimuth and an altitude for any moment and
// place. The prayer times come from the Adhan library, which keeps its solar arithmetic to itself and has no
// moon, so the two are worked out here: the sun from Meeus's "Astronomical Algorithms" chapter 25, the moon
// from the leading terms of chapter 47, both turned to the horizon by chapter 13.
//
// How close: the sun to about a hundredth of a degree, the moon to about a twentieth. The compass that
// places them in the room is good to a few degrees at best, so more terms would buy nothing.
// Checked against the book's own worked examples in UnitTests/ARMathTests.swift.
import Foundation

/// A place in the sky as seen from somewhere on the ground.
struct CelestialPoint: Equatable {
    /// Degrees clockwise from true north.
    var azimuth: Double
    /// Degrees above the horizon as the eye sees it, lifted by the air near the horizon.
    var altitude: Double
    /// Kilometres from the Earth's centre.
    var distance: Double

    var isUp: Bool { altitude > 0 }
}

enum Celestial {
    /// Where a body is among the stars: right ascension and declination in degrees, distance in kilometres.
    struct Equatorial: Equatable {
        var rightAscension: Double
        var declination: Double
        var distance: Double
    }

    private static let astronomicalUnit = 149_597_870.7
    private static let earthRadius = 6_378.14

    // MARK: Time

    static func julianDay(_ date: Date) -> Double {
        date.timeIntervalSince1970 / 86_400 + 2_440_587.5
    }

    private static func centuries(_ julianDay: Double) -> Double {
        (julianDay - 2_451_545.0) / 36_525
    }

    /// Greenwich mean sidereal time, in degrees (Meeus 12.4).
    static func greenwichSiderealTime(julianDay jd: Double) -> Double {
        let t = centuries(jd)
        return ARMath.wrapped(280.46061837 + 360.98564736629 * (jd - 2_451_545.0) + 0.000387933 * t * t - t * t * t / 38_710_000)
    }

    private static func sin(_ degrees: Double) -> Double { Foundation.sin(degrees * .pi / 180) }
    private static func cos(_ degrees: Double) -> Double { Foundation.cos(degrees * .pi / 180) }

    /// The tilt of the Earth's axis, and the node of the moon's orbit that nods it, in degrees.
    private static func obliquity(_ t: Double) -> (mean: Double, node: Double) {
        let seconds = 21.448 - 46.8150 * t - 0.00059 * t * t + 0.001813 * t * t * t
        return (23 + (26 + seconds / 60) / 60, 125.04 - 1934.136 * t)
    }

    private static func equatorial(longitude: Double, latitude: Double, obliquity e: Double, distance: Double) -> Equatorial {
        let y = sin(longitude) * cos(e) - Foundation.tan(latitude * .pi / 180) * sin(e)
        let ra = ARMath.wrapped(ARMath.degrees(atan2(y, cos(longitude))))
        let dec = ARMath.degrees(asin(sin(latitude) * cos(e) + cos(latitude) * sin(e) * sin(longitude)))
        return Equatorial(rightAscension: ra, declination: dec, distance: distance)
    }

    // MARK: The sun

    /// Where the sun is along its yearly circle, as it appears, in degrees, and how far off it is (Meeus
    /// chapter 25, the lower-accuracy method).
    private static func sunEcliptic(julianDay jd: Double) -> (longitude: Double, distance: Double) {
        let t = centuries(jd)
        let meanLongitude = 280.46646 + 36_000.76983 * t + 0.0003032 * t * t
        let anomaly = 357.52911 + 35_999.05029 * t - 0.0001537 * t * t
        let eccentricity = 0.016708634 - 0.000042037 * t - 0.0000001267 * t * t
        let centre = (1.914602 - 0.004817 * t - 0.000014 * t * t) * sin(anomaly)
            + (0.019993 - 0.000101 * t) * sin(2 * anomaly)
            + 0.000289 * sin(3 * anomaly)
        let trueLongitude = meanLongitude + centre
        let trueAnomaly = anomaly + centre
        let radius = 1.000001018 * (1 - eccentricity * eccentricity) / (1 + eccentricity * cos(trueAnomaly))
        return (trueLongitude - 0.00569 - 0.00478 * sin(obliquity(t).node), radius * astronomicalUnit)
    }

    /// The same longitude alone, 0 to 360: what the seasons and the new moon are counted by.
    static func sunLongitude(julianDay jd: Double) -> Double {
        ARMath.wrapped(sunEcliptic(julianDay: jd).longitude)
    }

    /// The sun's apparent place among the stars.
    static func sunEquatorial(julianDay jd: Double) -> Equatorial {
        let place = sunEcliptic(julianDay: jd)
        let (meanTilt, node) = obliquity(centuries(jd))
        return equatorial(longitude: place.longitude, latitude: 0, obliquity: meanTilt + 0.00256 * cos(node),
                          distance: place.distance)
    }

    // MARK: The moon

    /// One term of the moon's series: the multiples of D, M, M' and F, then what it adds to the longitude
    /// (millionths of a degree) and to the distance (thousandths of a kilometre). Meeus table 47.A.
    private static let longitudeTerms: [(Int, Int, Int, Int, Double, Double)] = [
        (0, 0, 1, 0, 6_288_774, -20_905_355), (2, 0, -1, 0, 1_274_027, -3_699_111),
        (2, 0, 0, 0, 658_314, -2_955_968), (0, 0, 2, 0, 213_618, -569_925),
        (0, 1, 0, 0, -185_116, 48_888), (0, 0, 0, 2, -114_332, -3_149),
        (2, 0, -2, 0, 58_793, 246_158), (2, -1, -1, 0, 57_066, -152_138),
        (2, 0, 1, 0, 53_322, -170_733), (2, -1, 0, 0, 45_758, -204_586),
        (0, 1, -1, 0, -40_923, -129_620), (1, 0, 0, 0, -34_720, 108_743),
        (0, 1, 1, 0, -30_383, 104_755), (2, 0, 0, -2, 15_327, 10_321),
        (0, 0, 1, 2, -12_528, 0), (0, 0, 1, -2, 10_980, 79_661),
        (4, 0, -1, 0, 10_675, -34_782), (0, 0, 3, 0, 10_034, -23_210),
        (4, 0, -2, 0, 8_548, -21_636), (2, 1, -1, 0, -7_888, 24_208),
        (2, 1, 0, 0, -6_766, 30_824), (1, 0, -1, 0, -5_163, -8_379),
        (1, 1, 0, 0, 4_987, -16_675), (2, -1, 1, 0, 4_036, -12_831),
        (2, 0, 2, 0, 3_994, -10_445), (4, 0, 0, 0, 3_861, -11_650),
        (2, 0, -3, 0, 3_665, 14_403), (0, 1, -2, 0, -2_689, -7_003),
        (2, 0, -1, 2, -2_602, 0), (2, -1, -2, 0, 2_390, 10_056),
        (1, 0, 1, 0, -2_348, 6_322), (2, -2, 0, 0, 2_236, -9_884),
    ]

    /// The same for the latitude, in millionths of a degree. Meeus table 47.B.
    private static let latitudeTerms: [(Int, Int, Int, Int, Double)] = [
        (0, 0, 0, 1, 5_128_122), (0, 0, 1, 1, 280_602), (0, 0, 1, -1, 277_693),
        (2, 0, 0, -1, 173_237), (2, 0, -1, 1, 55_413), (2, 0, -1, -1, 46_271),
        (2, 0, 0, 1, 32_573), (0, 0, 2, 1, 17_198), (2, 0, 1, -1, 9_266),
        (0, 0, 2, -1, 8_822), (2, -1, 0, -1, 8_216), (2, 0, -2, -1, 4_324),
        (2, 0, 1, 1, 4_200), (2, 1, 0, -1, -3_359), (2, -1, -1, 1, 2_463),
        (2, -1, 0, 1, 2_211), (2, -1, -1, -1, 2_065), (0, 1, -1, -1, -1_870),
        (4, 0, -1, -1, 1_828), (0, 1, 0, 1, -1_794), (0, 0, 0, 3, -1_749),
        (0, 1, -1, 1, -1_565), (1, 0, 0, 1, -1_491), (0, 1, 1, 1, -1_475),
        (0, 1, 1, -1, -1_410), (0, 1, 0, -1, -1_344), (1, 0, 0, -1, -1_335),
        (0, 0, 3, 1, 1_107), (4, 0, 0, -1, 1_021), (4, 0, -1, 1, 833),
    ]

    /// The moon's place on the ecliptic: longitude and latitude in degrees, distance in kilometres.
    static func moonEcliptic(julianDay jd: Double) -> (longitude: Double, latitude: Double, distance: Double) {
        let t = centuries(jd)
        let t2 = t * t, t3 = t2 * t, t4 = t3 * t
        let meanLongitude = 218.3164477 + 481_267.88123421 * t - 0.0015786 * t2 + t3 / 538_841 - t4 / 65_194_000
        let elongation = 297.8501921 + 445_267.1114034 * t - 0.0018819 * t2 + t3 / 545_868 - t4 / 113_065_000
        let sunAnomaly = 357.5291092 + 35_999.0502909 * t - 0.0001536 * t2 + t3 / 24_490_000
        let moonAnomaly = 134.9633964 + 477_198.8675055 * t + 0.0087414 * t2 + t3 / 69_699 - t4 / 14_712_000
        let latitudeArgument = 93.2720950 + 483_202.0175233 * t - 0.0036539 * t2 - t3 / 3_526_000 + t4 / 863_310_000
        let e = 1 - 0.002516 * t - 0.0000074 * t2
        let a1 = 119.75 + 131.849 * t, a2 = 53.09 + 479_264.290 * t, a3 = 313.45 + 481_266.484 * t

        /// A term with the sun's anomaly in it shrinks as the Earth's orbit grows rounder.
        func fade(_ m: Int) -> Double { abs(m) == 1 ? e : abs(m) == 2 ? e * e : 1 }

        var longitude = 0.0, distance = 0.0, latitude = 0.0
        for (d, m, mp, f, l, r) in longitudeTerms {
            let argument = Double(d) * elongation + Double(m) * sunAnomaly + Double(mp) * moonAnomaly + Double(f) * latitudeArgument
            longitude += l * fade(m) * sin(argument)
            distance += r * fade(m) * cos(argument)
        }
        for (d, m, mp, f, b) in latitudeTerms {
            let argument = Double(d) * elongation + Double(m) * sunAnomaly + Double(mp) * moonAnomaly + Double(f) * latitudeArgument
            latitude += b * fade(m) * sin(argument)
        }
        longitude += 3_958 * sin(a1) + 1_962 * sin(meanLongitude - latitudeArgument) + 318 * sin(a2)
        latitude += -2_235 * sin(meanLongitude) + 382 * sin(a3) + 175 * sin(a1 - latitudeArgument)
            + 175 * sin(a1 + latitudeArgument) + 127 * sin(meanLongitude - moonAnomaly) - 115 * sin(meanLongitude + moonAnomaly)

        return (ARMath.wrapped(meanLongitude + longitude / 1_000_000), latitude / 1_000_000, 385_000.56 + distance / 1_000)
    }

    static func moonEquatorial(julianDay jd: Double) -> Equatorial {
        let t = centuries(jd)
        let place = moonEcliptic(julianDay: jd)
        let (meanTilt, node) = obliquity(t)
        // The nodding of the axis, to the nearest second of arc or two (Meeus chapter 22, leading terms).
        let sunLongitude = 280.4665 + 36_000.7698 * t
        let moonLongitude = 218.3165 + 481_267.8813 * t
        let nutation = (-17.20 * sin(node) - 1.32 * sin(2 * sunLongitude) - 0.23 * sin(2 * moonLongitude) + 0.21 * sin(2 * node)) / 3_600
        let tilt = meanTilt + (9.20 * cos(node) + 0.57 * cos(2 * sunLongitude) + 0.10 * cos(2 * moonLongitude) - 0.09 * cos(2 * node)) / 3_600
        return equatorial(longitude: place.longitude + nutation, latitude: place.latitude, obliquity: tilt, distance: place.distance)
    }

    // MARK: To the horizon

    /// A body's place above the horizon, from its place among the stars (Meeus chapter 13). `longitude` is
    /// positive to the east. The Earth is wide enough to shift the moon by up to a degree, which is taken
    /// off here; the air lifts everything near the horizon by about half a degree, which is added.
    static func horizontal(_ body: Equatorial, julianDay jd: Double, latitude: Double, longitude: Double,
                           refracted: Bool = true) -> CelestialPoint {
        let hourAngle = greenwichSiderealTime(julianDay: jd) + longitude - body.rightAscension
        let sinAltitude = sin(latitude) * sin(body.declination) + cos(latitude) * cos(body.declination) * cos(hourAngle)
        var altitude = ARMath.degrees(asin(max(-1, min(1, sinAltitude))))
        // Measured westward from the south in the book; from the north, clockwise, here.
        let south = ARMath.degrees(atan2(sin(hourAngle),
                                         cos(hourAngle) * sin(latitude) - Foundation.tan(body.declination * .pi / 180) * cos(latitude)))
        let azimuth = ARMath.wrapped(south + 180)

        let parallax = ARMath.degrees(asin(min(1, earthRadius / body.distance)))
        altitude -= parallax * cos(altitude)
        if refracted { altitude += refraction(at: altitude) }
        return CelestialPoint(azimuth: azimuth, altitude: altitude, distance: body.distance)
    }

    /// How far the air lifts something at this true altitude, in degrees (Saemundsson). Below the horizon,
    /// where there is nothing to see and the rule does not hold, the lift fades away over a few degrees, so
    /// that a path drawn on through the ground has no kink in it.
    static func refraction(at altitude: Double) -> Double {
        let lowest = -0.6
        let h = max(altitude, lowest)
        let lift = max(0, 1.02 / Foundation.tan((h + 10.3 / (h + 5.11)) * .pi / 180)) / 60
        guard altitude < lowest else { return lift }
        return lift * max(0, 1 - (lowest - altitude) / 6)
    }

    // MARK: What the AR views ask

    static func sun(at date: Date, latitude: Double, longitude: Double) -> CelestialPoint {
        let jd = julianDay(date)
        return horizontal(sunEquatorial(julianDay: jd), julianDay: jd, latitude: latitude, longitude: longitude)
    }

    static func moon(at date: Date, latitude: Double, longitude: Double) -> CelestialPoint {
        let jd = julianDay(date)
        return horizontal(moonEquatorial(julianDay: jd), julianDay: jd, latitude: latitude, longitude: longitude)
    }

    /// How much of the moon's face is lit, 0 (new) to 1 (full), and whether it is growing.
    static func moonLight(at date: Date) -> (fraction: Double, isWaxing: Bool) {
        let jd = julianDay(date)
        let sun = sunEquatorial(julianDay: jd), moon = moonEquatorial(julianDay: jd)
        let cosElongation = sin(sun.declination) * sin(moon.declination)
            + cos(sun.declination) * cos(moon.declination) * cos(sun.rightAscension - moon.rightAscension)
        let elongation = acos(max(-1, min(1, cosElongation)))
        // The angle at the moon between the sun and the Earth (Meeus 48.2).
        let phase = atan2(sun.distance * Foundation.sin(elongation), moon.distance - sun.distance * Foundation.cos(elongation))
        let ahead = ARMath.wrapped(moon.rightAscension - sun.rightAscension)
        return ((1 + Foundation.cos(phase)) / 2, ahead < 180)
    }

    /// A body's places through a span of time, one every `step` seconds, both ends included.
    static func path(from start: Date, to end: Date, step: TimeInterval,
                     of body: (Date) -> CelestialPoint) -> [(date: Date, point: CelestialPoint)] {
        guard end > start, step > 0 else { return [] }
        var out: [(Date, CelestialPoint)] = []
        var t = start
        while t < end {
            out.append((t, body(t)))
            t = t.addingTimeInterval(step)
        }
        out.append((end, body(end)))
        return out
    }
}
