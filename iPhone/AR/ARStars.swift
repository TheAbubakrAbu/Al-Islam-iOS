// The bright stars, for the sky's night.
//
// Sixty-seven of them: the navigators' fifty-eight, and nine more that finish the shapes everyone knows
// (Orion's belt and sword-side foot, the Big Dipper, the Twins, the Southern Cross). Each is a point of light
// where the star really is, as bright as it is; the brightest carry their names.
//
// Most of those names are Arabic, taken into Latin from the Arab astronomers' books, so a name is shown
// with the Arabic it came from. Sirius is the one star the Quran names (ash-Shira, 53:49).
//
// Places are right ascension and declination for the year 2000, carried to the day asked for by the slow
// turn of the Earth's axis (a third of a degree since then), then to the horizon by ARCelestial.swift.
import Foundation
import SceneKit
import simd

struct ARStar: Equatable {
    let id: String
    /// Degrees, for the year 2000.
    let rightAscension: Double
    let declination: Double
    /// How bright it looks: smaller is brighter, and Sirius is below zero.
    let magnitude: Double
    /// An orange or red star, drawn warm; the rest are white.
    var isWarm = false

    /// The brightest carry a name in the sky; Polaris is not among them by light, but it is the one that
    /// shows north.
    var isNamed: Bool { magnitude <= 1.5 || id == "polaris" }

    /// Where it is among the stars on a day, from where it was in 2000 (Meeus chapter 21, the short way).
    func equatorial(julianDay: Double) -> Celestial.Equatorial {
        let years = (julianDay - 2_451_545.0) / 365.25
        let ra = rightAscension * .pi / 180, dec = declination * .pi / 180
        // Near the pole the tangent runs away; Polaris, a degree from it, is as near as any star here.
        let alongRA = 0.0128123 + 0.00556753 * sin(ra) * tan(dec)
        let alongDec = 0.00556753 * cos(ra)
        return Celestial.Equatorial(rightAscension: ARMath.wrapped(rightAscension + years * alongRA),
                                    declination: max(-90, min(90, declination + years * alongDec)),
                                    distance: 1e18)
    }

    /// The name people know it by, the Arabic that name came from or that the Arabs knew it by, and what
    /// that means where it can be said shortly.
    var words: (name: String, arabic: String?, note: String?) {
        switch id {
        case "sirius": return (String(localized: "Sirius"), "الشِّعرَى", String(localized: "Named in the Quran, 53:49"))
        case "canopus": return (String(localized: "Canopus"), "سُهَيل", nil)
        case "rigilKentaurus": return (String(localized: "Alpha Centauri"), nil, nil)
        case "arcturus": return (String(localized: "Arcturus"), "السِّمَاكُ الرَّامِح", nil)
        case "vega": return (String(localized: "Vega"), "النَّسرُ الوَاقِع", String(localized: "The Swooping Eagle"))
        case "capella": return (String(localized: "Capella"), "العَيُّوق", nil)
        case "rigel": return (String(localized: "Rigel"), "رِجلُ الجَوزَاء", String(localized: "The Foot of Orion"))
        case "procyon": return (String(localized: "Procyon"), "الشِّعرَى الشَّامِيَّة", nil)
        case "achernar": return (String(localized: "Achernar"), "آخِرُ النَّهر", String(localized: "The River's End"))
        case "betelgeuse": return (String(localized: "Betelgeuse"), "يَدُ الجَوزَاء", String(localized: "The Hand of Orion"))
        case "hadar": return (String(localized: "Beta Centauri"), nil, nil)
        case "altair": return (String(localized: "Altair"), "النَّسرُ الطَّائِر", String(localized: "The Flying Eagle"))
        case "acrux": return (String(localized: "Acrux"), nil, nil)
        case "aldebaran": return (String(localized: "Aldebaran"), "الدَّبَرَان", String(localized: "The Follower"))
        case "antares": return (String(localized: "Antares"), "قَلبُ العَقرَب", String(localized: "The Heart of the Scorpion"))
        case "spica": return (String(localized: "Spica"), "السِّمَاكُ الأَعزَل", nil)
        case "pollux": return (String(localized: "Pollux"), nil, nil)
        case "fomalhaut": return (String(localized: "Fomalhaut"), "فَمُ الحُوت", String(localized: "The Mouth of the Fish"))
        case "deneb": return (String(localized: "Deneb"), "ذَنَبُ الدَّجَاجَة", String(localized: "The Tail of the Hen"))
        case "mimosa": return (String(localized: "Mimosa"), nil, nil)
        case "regulus": return (String(localized: "Regulus"), "قَلبُ الأَسَد", String(localized: "The Heart of the Lion"))
        case "adhara": return (String(localized: "Adhara"), "العَذَارَى", String(localized: "The Maidens"))
        case "polaris": return (String(localized: "Polaris"), nil, String(localized: "The North Star"))
        default: return ("", nil, nil)
        }
    }

    private static func star(_ id: String, _ h: Double, _ m: Double, _ s: Double, _ sign: Double, _ d: Double, _ arcminutes: Double,
                             _ arcseconds: Double, _ magnitude: Double, warm: Bool = false) -> ARStar {
        ARStar(id: id, rightAscension: (h + m / 60 + s / 3_600) * 15, declination: sign * (d + arcminutes / 60 + arcseconds / 3_600),
               magnitude: magnitude, isWarm: warm)
    }

    /// Brightest first. Hours, minutes and seconds of right ascension; the sign, degrees, minutes and
    /// seconds of declination; magnitude.
    static let all: [ARStar] = [
        star("sirius", 6, 45, 8.9, -1, 16, 42, 58, -1.46),
        star("canopus", 6, 23, 57.1, -1, 52, 41, 44, -0.74),
        star("rigilKentaurus", 14, 39, 36.5, -1, 60, 50, 2, -0.27),
        star("arcturus", 14, 15, 39.7, 1, 19, 10, 57, -0.05, warm: true),
        star("vega", 18, 36, 56.3, 1, 38, 47, 1, 0.03),
        star("capella", 5, 16, 41.4, 1, 45, 59, 53, 0.08),
        star("rigel", 5, 14, 32.3, -1, 8, 12, 6, 0.13),
        star("procyon", 7, 39, 18.1, 1, 5, 13, 30, 0.34),
        star("achernar", 1, 37, 42.8, -1, 57, 14, 12, 0.46),
        star("betelgeuse", 5, 55, 10.3, 1, 7, 24, 25, 0.50, warm: true),
        star("hadar", 14, 3, 49.4, -1, 60, 22, 23, 0.61),
        star("altair", 19, 50, 47.0, 1, 8, 52, 6, 0.76),
        star("acrux", 12, 26, 35.9, -1, 63, 5, 57, 0.76),
        star("aldebaran", 4, 35, 55.2, 1, 16, 30, 33, 0.86, warm: true),
        star("antares", 16, 29, 24.5, -1, 26, 25, 55, 0.96, warm: true),
        star("spica", 13, 25, 11.6, -1, 11, 9, 41, 0.97),
        star("pollux", 7, 45, 18.9, 1, 28, 1, 34, 1.14, warm: true),
        star("fomalhaut", 22, 57, 39.0, -1, 29, 37, 20, 1.16),
        star("deneb", 20, 41, 25.9, 1, 45, 16, 49, 1.25),
        star("mimosa", 12, 47, 43.3, -1, 59, 41, 20, 1.25),
        star("regulus", 10, 8, 22.3, 1, 11, 58, 2, 1.35),
        star("adhara", 6, 58, 37.5, -1, 28, 58, 20, 1.50),
        star("castor", 7, 34, 35.9, 1, 31, 53, 18, 1.58),
        star("shaula", 17, 33, 36.5, -1, 37, 6, 14, 1.62),
        star("gacrux", 12, 31, 9.9, -1, 57, 6, 48, 1.63, warm: true),
        star("bellatrix", 5, 25, 7.9, 1, 6, 20, 59, 1.64),
        star("elnath", 5, 26, 17.5, 1, 28, 36, 27, 1.65),
        star("miaplacidus", 9, 13, 12.0, -1, 69, 43, 2, 1.68),
        star("alnilam", 5, 36, 12.8, -1, 1, 12, 7, 1.69),
        star("alnair", 22, 8, 14.0, -1, 46, 57, 40, 1.74),
        star("alnitak", 5, 40, 45.5, -1, 1, 56, 34, 1.77),
        star("alioth", 12, 54, 1.7, 1, 55, 57, 35, 1.77),
        star("dubhe", 11, 3, 43.7, 1, 61, 45, 3, 1.79, warm: true),
        star("mirfak", 3, 24, 19.4, 1, 49, 51, 40, 1.80),
        star("kausAustralis", 18, 24, 10.3, -1, 34, 23, 5, 1.85),
        star("alkaid", 13, 47, 32.4, 1, 49, 18, 48, 1.86),
        star("avior", 8, 22, 30.8, -1, 59, 30, 35, 1.86, warm: true),
        star("atria", 16, 48, 39.9, -1, 69, 1, 40, 1.92, warm: true),
        star("peacock", 20, 25, 38.9, -1, 56, 44, 6, 1.94),
        star("polaris", 2, 31, 49.1, 1, 89, 15, 51, 1.98),
        star("alphard", 9, 27, 35.2, -1, 8, 39, 31, 1.98, warm: true),
        star("hamal", 2, 7, 10.4, 1, 23, 27, 45, 2.00, warm: true),
        star("diphda", 0, 43, 35.4, -1, 17, 59, 12, 2.02, warm: true),
        star("nunki", 18, 55, 15.9, -1, 26, 17, 48, 2.02),
        star("menkent", 14, 6, 41.0, -1, 36, 22, 12, 2.06, warm: true),
        star("alpheratz", 0, 8, 23.3, 1, 29, 5, 26, 2.06),
        star("saiph", 5, 47, 45.4, -1, 9, 40, 11, 2.06),
        star("rasalhague", 17, 34, 56.1, 1, 12, 33, 36, 2.07),
        star("kochab", 14, 50, 42.3, 1, 74, 9, 20, 2.08, warm: true),
        star("denebola", 11, 49, 3.6, 1, 14, 34, 19, 2.14),
        star("suhail", 9, 7, 59.8, -1, 43, 25, 57, 2.21, warm: true),
        star("eltanin", 17, 56, 36.4, 1, 51, 29, 20, 2.23, warm: true),
        star("schedar", 0, 40, 30.4, 1, 56, 32, 14, 2.23, warm: true),
        star("alphecca", 15, 34, 41.3, 1, 26, 42, 53, 2.23),
        star("mizar", 13, 23, 55.5, 1, 54, 55, 31, 2.23),
        star("mintaka", 5, 32, 0.4, -1, 0, 17, 57, 2.23),
        star("merak", 11, 1, 50.5, 1, 56, 22, 57, 2.37),
        star("ankaa", 0, 26, 17.1, -1, 42, 18, 22, 2.38, warm: true),
        star("enif", 21, 44, 11.2, 1, 9, 52, 30, 2.39, warm: true),
        star("sabik", 17, 10, 22.7, -1, 15, 43, 30, 2.43),
        star("phecda", 11, 53, 49.8, 1, 53, 41, 41, 2.44),
        star("markab", 23, 4, 45.7, 1, 15, 12, 19, 2.48),
        star("menkar", 3, 2, 16.8, 1, 4, 5, 23, 2.53, warm: true),
        star("gienah", 12, 15, 48.4, -1, 17, 32, 31, 2.59),
        star("zubenelgenubi", 14, 50, 52.7, -1, 16, 2, 30, 2.75),
        star("acamar", 2, 58, 15.7, -1, 40, 18, 17, 2.90),
        star("megrez", 12, 15, 25.6, 1, 57, 1, 57, 3.31),
    ]
}

/// The stars as points of light on the sky's shell, in the north frame: up when they are up, out when it
/// is dark.
final class ARStarField {
    let root = SCNNode()
    /// One for each star that carries a name, on the star itself.
    private(set) var marks: [ARMark] = []
    /// The named stars to be seen at the moment shown: up, and the sky dark enough.
    private(set) var shown: Set<String> = []
    /// Whether the stars are wanted at all. Takes hold at the next moment set.
    var isWanted = true

    private let radius: Float
    private var nodes: [(star: ARStar, node: SCNNode)] = []

    /// How dark the sky is, from 0 with the sun 4 degrees under the horizon to 1 with it 9 under.
    static func darkness(sunAltitude: Double) -> Double {
        min(1, max(0, (-4 - sunAltitude) / 5))
    }

    /// How many degrees across a star is drawn, glow and all: Sirius three times a faint one.
    static func size(magnitude: Double) -> Double {
        max(0.5, 1.5 - 0.25 * (magnitude + 1.46))
    }

    init(radius: Float) {
        self.radius = radius
        root.name = "stars"
        root.isHidden = true
        let white = ARDraw.glow(ARColor(0.93, 0.96, 1), core: 0.16, pixels: 64)
        let warm = ARDraw.glow(ARColor(1, 0.80, 0.58), core: 0.16, pixels: 64)
        for (index, star) in ARStar.all.enumerated() {
            let across = CGFloat(2 * Double(radius) * tan(ARMath.radians(Self.size(magnitude: star.magnitude)) / 2))
            let node = ARDraw.billboard(star.isWarm ? warm : white, width: across, height: across, additive: true)
            node.name = "star.\(star.id)"
            node.renderingOrder = 18
            node.isHidden = true
            root.addChildNode(node)
            nodes.append((star, node))
            if star.isNamed {
                marks.append(ARMark(id: "star.\(star.id)", node: node, local: simd_float3(0, 0, 0), rank: 40 + index))
            }
        }
    }

    /// Puts every star where it is at this moment, and brings them out as the sun goes down.
    func setMoment(julianDay: Double, latitude: Double, longitude: Double, sunAltitude: Double) {
        let dark = isWanted ? Self.darkness(sunAltitude: sunAltitude) : 0
        var shown: Set<String> = []
        guard dark > 0 else {
            // By day there is nothing to draw, and nothing is.
            if !root.isHidden { root.isHidden = true }
            self.shown = shown
            return
        }
        if root.isHidden { root.isHidden = false }
        root.opacity = CGFloat(dark)
        for (star, node) in nodes {
            let point = Celestial.horizontal(star.equatorial(julianDay: julianDay), julianDay: julianDay,
                                             latitude: latitude, longitude: longitude)
            let isUp = point.altitude > 0.5
            if node.isHidden == isUp { node.isHidden = !isUp }
            guard isUp else { continue }
            let direction: simd_float3 = ARMath.direction(azimuth: point.azimuth, altitude: point.altitude)
            node.simdPosition = direction * radius * 0.999
            // The air near the horizon takes most of a star's light.
            node.opacity = CGFloat(min(1, 0.3 + point.altitude / 8))
            if star.isNamed, dark >= 0.5 { shown.insert(star.id) }
        }
        self.shown = shown
    }

    /// Where a star stands at a moment, for whoever asks.
    static func point(of star: ARStar, at date: Date, latitude: Double, longitude: Double) -> CelestialPoint {
        let jd = Celestial.julianDay(date)
        return Celestial.horizontal(star.equatorial(julianDay: jd), julianDay: jd, latitude: latitude, longitude: longitude)
    }
}
