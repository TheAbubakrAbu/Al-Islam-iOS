// The Hajj map in words: the days of the Hajj in order, each with the part of the way it is walked on, and the
// places on the map. The map itself is HajjModel.swift; the viewer (ARExperiences.swift) lights the way of the
// day being read, and the page (HolySitePage.swift) has all of it to read without the map.
//
// It is a map and stays one: it shows where a rite happens and says what is done there, and never acts a rite
// out. What it says follows the app's own guide (How to Perform Hajj) and rests on the sahih or hasan
// narrations named under it.
#if os(iOS)
import Foundation
import simd

enum HajjGuide {
    /// One stage of the Hajj.
    struct Step: Identifiable, Equatable {
        let id: String
        /// When, by the Hijri month.
        let day: String
        /// Where.
        let name: String
        let detail: String
        let source: String
        /// The parts of the way it is walked on (`HajjModel.legs`), lit while it is read.
        let legs: Set<String>
        /// Where the turntable goes while it is read: the middle of that stretch on the map, and how far round
        /// it to show, in the map's units.
        let middle: simd_float3
        let near: HolySite.Near

        /// The places the day's title names, in the order they are walked: the ids of `HajjGuide.info`.
        var stops: [String] {
            switch id {
            case "tarwiyah": return ["makkah", "mina"]
            case "arafah": return ["mina", "arafah"]
            case "muzdalifah": return ["arafah", "muzdalifah"]
            case "nahr": return ["muzdalifah", "mina", "makkah"]
            case "tashriq": return ["mina"]
            default: return []
            }
        }
    }

    static let steps: [Step] = [
        Step(id: "tarwiyah", day: String(localized: "8 Dhul-Hijjah"), name: String(localized: "Makkah to Mina"),
             detail: String(localized: "Pilgrims go out to Mina in ihram. They pray Dhuhr, Asr, Maghrib, Isha and the next Fajr there, each in its time, with the prayers of four rakahs shortened to two."),
             source: String(localized: "Sahih Muslim 1218, Sahih al-Bukhari 1083"), legs: ["toMina"],
             middle: simd_float3(-11.2, 1.4, -9), near: .init(reach: 4.6, rise: 5.4, drop: 0)),
        Step(id: "arafah", day: String(localized: "9 Dhul-Hijjah"), name: String(localized: "Mina to Arafah"),
             detail: String(localized: "After sunrise they go on to Arafah. They pray Dhuhr and Asr together, then stand in supplication until the sun has set. The Prophet ﷺ said: Hajj is Arafah."),
             source: String(localized: "Sahih Muslim 1218, at-Tirmidhi 889 (graded Sahih by al-Albani)"), legs: ["toArafah"],
             middle: simd_float3(4.4, 1.4, 0.5), near: .init(reach: 9.2, rise: 7.4, drop: 0)),
        Step(id: "muzdalifah", day: String(localized: "The night of the 10th"), name: String(localized: "Arafah to Muzdalifah"),
             detail: String(localized: "After sunset they move on calmly to Muzdalifah, pray Maghrib and Isha together there, and sleep. After Fajr they remember Allah and call on Him until it is very light."),
             source: String(localized: "Quran 2:198, Sahih Muslim 1218"), legs: ["toMuzdalifah"],
             middle: simd_float3(8.6, 1.4, 3.4), near: .init(reach: 6.2, rise: 5.2, drop: 0)),
        Step(id: "nahr", day: String(localized: "10 Dhul-Hijjah, the Day of Sacrifice"), name: String(localized: "Muzdalifah to Mina and Makkah"),
             detail: String(localized: "Before sunrise they leave for Mina and throw seven pebbles at the largest jamrah, the one nearest Makkah. Then come the sacrifice, shaving or trimming the hair, and tawaf round the Kaaba, with sa'y for those who still have it to do."),
             source: String(localized: "Quran 22:29, Sahih Muslim 1218, Sahih Muslim 1305"), legs: ["toJamarat", "toMakkah"],
             middle: simd_float3(-9.0, 1.4, -6.9), near: .init(reach: 7.0, rise: 7.6, drop: 0)),
        Step(id: "tashriq", day: String(localized: "11 to 13 Dhul-Hijjah"), name: String(localized: "The days of Mina"),
             detail: String(localized: "They spend the nights in Mina. Each day, once the sun has passed its highest, they throw seven pebbles at each of the three jamarat, the smallest first. Whoever is in a hurry may leave on the 12th, before sunset. The last thing done in Makkah is the farewell tawaf."),
             source: String(localized: "Quran 2:203, Sahih al-Bukhari 1746, 1751 and 1755"), legs: ["toMakkah"],
             middle: simd_float3(-5.2, 1.4, -7), near: .init(reach: 4.4, rise: 3.6, drop: 0)),
    ]

    static func info(_ id: String) -> SitePartInfo? {
        switch id {
        case "makkah":
            return SitePartInfo(id: id, name: String(localized: "Makkah"),
                detail: String(localized: "Al-Masjid al-Haram, with the Kaaba in it. The pilgrims come back to it from Mina for the tawaf that follows Arafah, and tawaf is the last thing they do before they leave."),
                source: String(localized: "Quran 22:29, Sahih al-Bukhari 1755"))
        case "mina":
            return SitePartInfo(id: id, name: String(localized: "Mina"),
                detail: String(localized: "The valley of tents, about 7 km from the Kaaba in a straight line. Pilgrims pray here on the 8th and come back for the nights that follow the 10th. The Prophet ﷺ sacrificed here and said that all of Mina is a place for sacrifice."),
                source: String(localized: "Sahih Muslim 1218"))
        case "jamarat":
            return SitePartInfo(id: id, name: String(localized: "The Jamarat"),
                detail: String(localized: "The three places where the pebbles are thrown, one after another at the Makkah end of Mina. A bridge of several floors now carries people past them. On the 10th only the largest is stoned, and on the days after it all three."),
                source: String(localized: "Sahih al-Bukhari 1751, Sahih Muslim 1218"))
        case "khayf":
            return SitePartInfo(id: id, name: String(localized: "Masjid al-Khayf"),
                detail: String(localized: "The mosque of Mina, at the foot of the mountain near the smallest jamrah. The Prophet ﷺ led Fajr in it on his Hajj."),
                source: String(localized: "At-Tirmidhi 219 (graded Sahih by al-Albani)"))
        case "muzdalifah":
            return SitePartInfo(id: id, name: String(localized: "Muzdalifah"),
                detail: String(localized: "The open ground between Arafah and Mina, also called Jam‘. Pilgrims spend the night before the 10th here, and all of it is a place to stay."),
                source: String(localized: "Sahih Muslim 1218"))
        case "mashar":
            return SitePartInfo(id: id, name: String(localized: "Al-Mash‘ar al-Haram"),
                detail: String(localized: "The sacred site in Muzdalifah, where a mosque now stands. The Prophet ﷺ came to it after Fajr, faced the Qiblah, and called on Allah until it was very light."),
                source: String(localized: "Quran 2:198, Sahih Muslim 1218"))
        case "arafah":
            return SitePartInfo(id: id, name: String(localized: "Arafah"),
                detail: String(localized: "The plain where the pilgrims stand on the 9th, about 18 km from the Kaaba in a straight line. The Prophet ﷺ stood near its rocks and said that all of Arafah is a place to stand. A line on the map shows its bounds, and whoever stands must be inside them."),
                source: String(localized: "Sahih Muslim 1218"))
        case "jabalRahmah":
            return SitePartInfo(id: id, name: String(localized: "Jabal ar-Rahmah"),
                detail: String(localized: "The small hill in Arafah, by the rocks the Prophet ﷺ stood near. He did not climb it, and climbing it is not part of the Hajj."),
                source: String(localized: "Sahih Muslim 1218"))
        case "namirah":
            return SitePartInfo(id: id, name: String(localized: "Masjid Namirah"),
                detail: String(localized: "The mosque at the edge of Arafah, named for the place where a tent was pitched for the Prophet ﷺ until noon on the 9th. The front of it lies outside the bounds of Arafah."),
                source: String(localized: "Sahih Muslim 1218"))
        default:
            return nil
        }
    }

    static func label(_ id: String) -> String {
        switch id {
        case "makkah": return String(localized: "Makkah")
        case "mina": return String(localized: "Mina")
        case "jamarat": return String(localized: "The Jamarat")
        case "khayf": return String(localized: "Masjid al-Khayf")
        case "muzdalifah": return String(localized: "Muzdalifah")
        case "mashar": return String(localized: "Al-Mash‘ar al-Haram")
        case "arafah": return String(localized: "Arafah")
        case "jabalRahmah": return String(localized: "Jabal ar-Rahmah")
        case "namirah": return String(localized: "Masjid Namirah")
        default: return id
        }
    }
}
#endif
