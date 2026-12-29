// The evening of the new crescent: when the sun goes down, when the young moon follows it, where it stands
// between the two, and whether an eye could find it there. For the New Crescent view (ARExperiences.swift).
//
// Whether it could be seen is judged by B. D. Yallop's test (HM Nautical Almanac Office, Technical Note 69,
// 1997, revised 1998), which was drawn from 295 recorded sightings and is what most crescent tables use. It
// weighs how much higher the moon stands than the sun against how wide its lit edge is, at the best moment
// of the evening: four ninths of the way from sunset to moonset. Checked against the worked evenings in the
// note's own appendix (UnitTests/ARMathTests.swift).
//
// What it cannot know is the sky: cloud, dust and a hill in the west are the watcher's to see. And it says
// where to look, not when a month begins: that is by sighting (Sahih al-Bukhari 1909, 1913), and the screen
// says so.
//
// No UIKit here, so all of it is tested without a phone.
import Foundation

/// One evening of looking for the new moon from one place.
struct CrescentEvening: Equatable {
    /// How likely it is to be seen, from not at all to easily. The letters are the note's.
    enum Chance: Int, Comparable {
        /// The moon has not passed the sun yet: it is still the old month's.
        case notYet
        /// It goes down before the sun does.
        case setsFirst
        /// Too near the sun, and too thin, for any eye or telescope (E, F).
        case tooThin
        /// Only through binoculars or a telescope (D).
        case telescope
        /// Binoculars may be needed to find it, and then the eye can (C).
        case binoculars
        /// Seen when the air is very clear (B).
        case clearSky
        /// Easily seen (A).
        case easy

        static func < (a: Chance, b: Chance) -> Bool { a.rawValue < b.rawValue }

        /// Whether there is any point in going out to look.
        var isWorthLooking: Bool { self >= .telescope }
    }

    /// The new moon this evening follows: the moment it passed the sun.
    let conjunction: Date
    let sunset: Date
    /// When the moon goes down: before `sunset` on an evening it cannot be seen.
    let moonset: Date
    /// The moment it is easiest to find: the sky has darkened, and it is not yet too low.
    let best: Date
    /// The note's one number: above 0 a good eye should find it in clear air.
    let q: Double
    let chance: Chance
    /// Where the sun goes down, in degrees from north.
    let sunsetAzimuth: Double
    let moonsetAzimuth: Double
    /// Where the moon stands at the best moment.
    let place: CelestialPoint
    /// How much of its face is lit then, from 0 to 1.
    let lit: Double

    /// How long it stays up after the sun, in seconds. Below zero when it is down first.
    var lag: TimeInterval { moonset.timeIntervalSince(sunset) }
    /// How old the moon is at sunset, in seconds.
    var age: TimeInterval { sunset.timeIntervalSince(conjunction) }
    /// Degrees from where the sun went down to where the moon stands at the best moment: to the right when
    /// positive.
    var turnFromSunset: Double { ARMath.turn(from: sunsetAzimuth, to: place.azimuth) }
}

extension Celestial {
    /// A setting is when the upper edge goes: the disc's half width (16 minutes of arc) and what the air
    /// lifts it by at the horizon (34) below the level line.
    private static let settingAltitude = -50.0 / 60

    /// How far the moon is ahead of the sun along the sky's own circle, in degrees: 0 at new moon.
    static func moonAhead(at date: Date) -> Double {
        let jd = julianDay(date)
        return ARMath.wrapped(moonEcliptic(julianDay: jd).longitude - sunLongitude(julianDay: jd))
    }

    /// The first new moon after this moment (the conjunction itself), to about a minute.
    static func newMoon(after date: Date) -> Date {
        // The moon gains about 12.19 degrees a day on the sun.
        let perSecond = 12.190749 / 86_400
        var t = date.addingTimeInterval((360 - moonAhead(at: date)) / perSecond)
        for _ in 0 ..< 6 {
            let off = ARMath.turn(from: 0, to: moonAhead(at: t))
            t = t.addingTimeInterval(-off / perSecond)
            if abs(off) < 0.0002 { break }
        }
        // Asked right at a new moon, the steps can come back to the one just gone.
        return t > date ? t : newMoon(after: date.addingTimeInterval(86_400))
    }

    /// The moment something passes down through the level line (or up through it, for a rise), searching
    /// forward from `start`, or backward with `step` below zero. Nil if it does not in that time.
    private static func crossing(from start: Date, within span: TimeInterval, step: TimeInterval = 600, rising: Bool = false,
                                 height: (Date) -> Double) -> Date? {
        var near = start
        var nearHeight = height(near)
        var gone = 0.0
        while gone < span {
            let far = near.addingTimeInterval(step)
            let farHeight = height(far)
            let (early, late) = step > 0 ? (nearHeight, farHeight) : (farHeight, nearHeight)
            if (early >= settingAltitude) == !rising, (late >= settingAltitude) == rising {
                var before = step > 0 ? near : far, after = step > 0 ? far : near
                for _ in 0 ..< 12 {
                    let middle = before.addingTimeInterval(after.timeIntervalSince(before) / 2)
                    if (height(middle) >= settingAltitude) == rising { after = middle } else { before = middle }
                }
                return after
            }
            near = far
            nearHeight = farHeight
            gone += abs(step)
        }
        return nil
    }

    /// The first sunset after this moment, or nil where the sun does not set for a day and a half (or never
    /// comes up).
    static func sunset(after date: Date, latitude: Double, longitude: Double) -> Date? {
        crossing(from: date, within: 36 * 3_600) { height(of: sunEquatorial, at: $0, latitude, longitude, seenFromHere: true) }
    }

    /// The sunrise and the sunset of the day whose noon (the sun's highest) is nearest this moment, or nil
    /// where the sun stays up or down all that day.
    static func daylight(around noon: Date, latitude: Double, longitude: Double) -> (rise: Date, set: Date)? {
        let sunHeight: (Date) -> Double = { height(of: sunEquatorial, at: $0, latitude, longitude, seenFromHere: true) }
        guard sunHeight(noon) >= settingAltitude,
              let rise = crossing(from: noon, within: 13 * 3_600, step: -600, rising: true, height: sunHeight),
              let set = crossing(from: noon, within: 13 * 3_600, height: sunHeight) else { return nil }
        return (rise, set)
    }

    /// When the sun stands highest on the day this moment falls in, by the sun's own day there, to a second
    /// or so.
    static func solarNoon(near date: Date, longitude: Double) -> Date {
        var t = date
        for _ in 0 ..< 4 {
            let jd = julianDay(t)
            // How far past the meridian the sun is, in degrees: it moves 360 of them a day.
            let past = ARMath.turn(from: 0, to: greenwichSiderealTime(julianDay: jd) + longitude - sunEquatorial(julianDay: jd).rightAscension)
            t = t.addingTimeInterval(-past * 240)
        }
        return t
    }

    /// The moment nearest `date` at which the sun reaches this place on its yearly circle, in degrees: 90 is
    /// the June solstice, 270 the December one.
    static func sunReaches(_ longitude: Double, near date: Date) -> Date {
        let perSecond = 360 / (365.2422 * 86_400)
        var t = date
        for _ in 0 ..< 8 {
            let off = ARMath.turn(from: sunLongitude(julianDay: julianDay(t)), to: longitude)
            t = t.addingTimeInterval(off / perSecond)
            if abs(off) < 0.0002 { break }
        }
        return t
    }

    /// Height above the level line with nothing added for the air. `seenFromHere` takes off what the
    /// Earth's width does to the near moon; without it, the height is as from the Earth's centre.
    private static func height(of body: (Double) -> Equatorial, at date: Date, _ latitude: Double, _ longitude: Double,
                               seenFromHere: Bool) -> Double {
        let jd = julianDay(date)
        var place = body(jd)
        if !seenFromHere { place.distance = 1e12 }
        return horizontal(place, julianDay: jd, latitude: latitude, longitude: longitude, refracted: false).altitude
    }

    /// The evening that ends with this sunset, as one of the new moon that fell at `conjunction`.
    static func crescentEvening(sunset: Date, conjunction: Date, latitude: Double, longitude: Double) -> CrescentEvening? {
        let moonHeight: (Date) -> Double = { height(of: moonEquatorial, at: $0, latitude, longitude, seenFromHere: true) }
        let isUp = moonHeight(sunset) >= settingAltitude
        guard let moonset = crossing(from: sunset, within: 25 * 3_600, step: isUp ? 600 : -600, height: moonHeight) else { return nil }

        let best = sunset.addingTimeInterval(moonset.timeIntervalSince(sunset) * 4 / 9)
        let jd = julianDay(best)
        let sun = sunEquatorial(julianDay: jd), moon = moonEquatorial(julianDay: jd)
        // Everything in the test is as from the Earth's centre, with nothing for the air (the note, section 2).
        let sunHeight = height(of: sunEquatorial, at: best, latitude, longitude, seenFromHere: false)
        let moonHeightThen = height(of: moonEquatorial, at: best, latitude, longitude, seenFromHere: false)
        let radians = Double.pi / 180
        let cosLight = sin(sun.declination * radians) * sin(moon.declination * radians)
            + cos(sun.declination * radians) * cos(moon.declination * radians) * cos((sun.rightAscension - moon.rightAscension) * radians)
        let parallax = asin(6_378.14 / moon.distance)
        // The width of the lit edge, in minutes of arc (3.8 to 3.10).
        let halfWidth = 0.27245 * parallax / radians * 60 * (1 + sin(moonHeightThen * radians) * sin(parallax))
        let width = halfWidth * (1 - cosLight)
        let q = (moonHeightThen - sunHeight - (11.8371 - 6.3226 * width + 0.7319 * width * width - 0.1018 * width * width * width)) / 10

        let chance: CrescentEvening.Chance
        if conjunction >= sunset {
            chance = .notYet
        } else if moonset <= sunset {
            chance = .setsFirst
        } else {
            switch q {
            case let q where q > 0.216: chance = .easy
            case let q where q > -0.014: chance = .clearSky
            case let q where q > -0.160: chance = .binoculars
            case let q where q > -0.232: chance = .telescope
            default: chance = .tooThin
            }
        }
        return CrescentEvening(conjunction: conjunction, sunset: sunset, moonset: moonset, best: best, q: q, chance: chance,
                               sunsetAzimuth: self.sun(at: sunset, latitude: latitude, longitude: longitude).azimuth,
                               moonsetAzimuth: self.moon(at: moonset, latitude: latitude, longitude: longitude).azimuth,
                               place: self.moon(at: best, latitude: latitude, longitude: longitude),
                               lit: moonLight(at: best).fraction)
    }

    /// The three evenings that follow a new moon. By the third the crescent can be seen from nearly
    /// anywhere. Fewer where the sun or the moon does not set.
    static func crescentEvenings(after conjunction: Date, latitude: Double, longitude: Double) -> [CrescentEvening] {
        var out: [CrescentEvening] = []
        var from = conjunction
        for _ in 0 ..< 3 {
            guard let sunset = sunset(after: from, latitude: latitude, longitude: longitude) else { break }
            if let evening = crescentEvening(sunset: sunset, conjunction: conjunction, latitude: latitude, longitude: longitude) {
                out.append(evening)
            }
            from = sunset.addingTimeInterval(12 * 3_600)
        }
        return out
    }

    /// The evenings to show someone asking now: those of the latest new moon while one worth looking on is
    /// not over yet, else those of the next. With them, the first still ahead that is worth going out for:
    /// after a cloudy first evening that is the second.
    static func nextCrescent(from now: Date, latitude: Double, longitude: Double) -> (evenings: [CrescentEvening], first: Int)? {
        // From the new moon that may have just been: four days back.
        var conjunction = newMoon(after: now.addingTimeInterval(-4 * 86_400))
        for _ in 0 ..< 2 {
            let evenings = crescentEvenings(after: conjunction, latitude: latitude, longitude: longitude)
            if let first = evenings.firstIndex(where: { $0.chance.isWorthLooking && $0.moonset > now }) {
                return (evenings, first)
            }
            // Every evening of it is over, or there is none here this month: the next new moon.
            conjunction = newMoon(after: conjunction.addingTimeInterval(86_400))
        }
        return nil
    }
}
