// The three mosques a journey is made for, and the land of the Hajj, each as a model to turn over and to stand
// in a room: which model it is, what its named places are called and what there is to say of each, where the
// turntable's eye rests, and how large it stands on a table or a floor. The models themselves are KaabaModel,
// NabawiModel, AqsaModel and HajjModel; the viewer (ARExperiences.swift) and the page (HolySitePage.swift) ask everything here.
//
// What is said of a place rests on a text wherever one is named under it, and only on sahih or hasan
// narrations. Sizes and dates are the published ones, rounded, and "about" where the sources differ.
#if os(iOS)
import SwiftUI
import SceneKit

/// A named place on a model and what there is to say of it.
struct SitePartInfo: Identifiable, Equatable {
    let id: String
    let name: String
    let detail: String
    /// Where what is said comes from, when it rests on a text.
    let source: String?
}

enum HolySite: String, CaseIterable, Identifiable {
    case kaaba, nabawi, aqsa
    /// Not a mosque but a map: the ground from Makkah to Arafah, and the way of the Hajj across it.
    case hajj

    var id: String { rawValue }

    /// The three mosques a journey is made for (Sahih al-Bukhari 1189).
    static let mosques: [HolySite] = [.kaaba, .nabawi, .aqsa]

    /// The days to go through one by one, for the map of the Hajj. The others have none.
    var steps: [HajjGuide.Step] { self == .hajj ? HajjGuide.steps : [] }

    /// An article of the Islam tab that goes with it: its id and its title.
    var article: (id: String, title: String, symbol: String)? {
        self == .hajj ? ("HowToHajjView", String(localized: "How to Perform Hajj"), "list.number") : nil
    }

    /// Its tile on the Islam tab (`IslamDestination`'s raw value), which its page's Share links to.
    var resource: String { rawValue + "3D" }

    /// The name on its door: a tile, a row, its page's title.
    var title: String {
        switch self {
        case .kaaba: return String(localized: "Kaaba in 3D")
        case .nabawi: return String(localized: "Prophet's Mosque in 3D")
        case .aqsa: return String(localized: "Al-Aqsa in 3D")
        case .hajj: return String(localized: "Hajj Map in 3D")
        }
    }

    /// The name on its card.
    var name: String {
        switch self {
        case .kaaba: return String(localized: "The Kaaba")
        case .nabawi: return String(localized: "The Prophet's Mosque")
        case .aqsa: return String(localized: "Al-Masjid al-Aqsa")
        case .hajj: return String(localized: "The Land of the Hajj")
        }
    }

    /// The same name on an article's card, in the language the articles are in.
    var articleName: String {
        switch self {
        case .kaaba: return AppLanguage.article("The Kaaba")
        case .nabawi: return AppLanguage.article("The Prophet's Mosque")
        case .aqsa: return AppLanguage.article("Al-Masjid al-Aqsa")
        case .hajj: return AppLanguage.article("The Land of the Hajj")
        }
    }

    /// What it is, under its name, while it stands on the turntable.
    var about: String {
        switch self {
        case .kaaba:
            return String(localized: "The first House set up for people to worship Allah (Quran 3:96). Tap a name to read about it.")
        case .nabawi:
            return String(localized: "The mosque the Prophet ﷺ built in Madinah. A prayer in it is better than a thousand elsewhere, except in al-Masjid al-Haram (Sahih al-Bukhari 1190). Tap a name to read about it.")
        case .aqsa:
            return String(localized: "The first Qiblah, and where the Night Journey led (Quran 17:1). Everything inside its walls is the mosque. Tap a name to read about it.")
        case .hajj:
            return String(localized: "The mountains and valleys from Makkah to Arafah. Go through the days with the arrows, or tap a name to read about it.")
        }
    }

    /// The symbol on its door.
    var symbol: String {
        switch self {
        case .kaaba: return "cube"
        case .nabawi: return "building.columns"
        case .aqsa: return "octagon"
        case .hajj: return "map"
        }
    }

    /// What VoiceOver says of its picture.
    var pictureLabel: String {
        switch self {
        case .kaaba: return String(localized: "The Kaaba, drawn in 3D")
        case .nabawi: return String(localized: "The Prophet's Mosque, drawn in 3D")
        case .aqsa: return String(localized: "Al-Masjid al-Aqsa, drawn in 3D")
        case .hajj: return String(localized: "The land from Makkah to Arafah, drawn in 3D")
        }
    }

    /// Under "See It in Your Room" on its page: the sizes it can stand at.
    var roomLine: String {
        switch self {
        case .kaaba: return String(localized: "On a table, as tall as a child, or at its true size")
        case .nabawi, .aqsa, .hajj: return String(localized: "On a table, or across the floor of a room")
        }
    }

    /// Over the list of its named places.
    var partsHeader: String {
        switch self {
        case .kaaba: return String(localized: "PARTS OF THE KAABA")
        case .nabawi: return String(localized: "PLACES IN THE PROPHET'S MOSQUE")
        case .aqsa: return String(localized: "PLACES IN AL-MASJID AL-AQSA")
        case .hajj: return String(localized: "PLACES OF THE HAJJ")
        }
    }

    /// Under that list: how the model was made, and what was left off it on purpose.
    var partsFooter: String {
        switch self {
        case .kaaba:
            return String(localized: "The model is drawn from published measurements. The writing on its band and its door is left plain rather than imitated.")
        case .nabawi:
            return String(localized: "The model is drawn from published measurements, with its plan squared up. Nothing inside the mosque is shown.")
        case .aqsa:
            return String(localized: "The model is drawn from published measurements, with its plan squared up. The writing on the Dome of the Rock is left plain rather than imitated.")
        case .hajj:
            return String(localized: "The ground is NASA's survey of the land, drawn twice as tall as it is. The mosques, the bridge, the tents and the hill are drawn larger than life so they can be seen, and the gold lines show the way from place to place, not the roads. The places and bounds are from OpenStreetMap (© OpenStreetMap contributors). Ask the scholars and the signs there, not this map, whether a spot is inside the bounds.")
        }
    }

    // MARK: The model

    /// Its named places, in the model's own units.
    var parts: [SitePart] {
        switch self {
        case .kaaba: return KaabaModel.parts
        case .nabawi: return NabawiModel.parts
        case .aqsa: return AqsaModel.parts
        case .hajj: return HajjModel.parts
        }
    }

    private func build() -> SCNNode {
        switch self {
        case .kaaba: return KaabaModel.make(.full)
        case .nabawi: return NabawiModel.make()
        case .aqsa: return AqsaModel.make()
        case .hajj: return HajjModel.make()
        }
    }

    /// The model. Each is built once and handed out as a copy that shares the first one's shapes and
    /// pictures: the two large ones take a moment to build, and a page draws its picture from the same model
    /// its viewer then opens.
    func makeModel() -> SCNNode {
        _ = Self.lowMemory
        Self.lock.lock(); defer { Self.lock.unlock() }
        if let made = Self.built[self] { return made.clone() }
        let made = build()
        Self.built[self] = made
        return made.clone()
    }

    private static let lock = NSLock()
    private static var built: [HolySite: SCNNode] = [:]
    /// The built models are let go when the phone runs short of memory; the next asking builds again.
    private static let lowMemory: NSObjectProtocol = NotificationCenter.default.addObserver(
        forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil) { _ in
        lock.lock(); built.removeAll(); lock.unlock()
    }

    /// What moves round it: the way of tawaf round the Kaaba. The others have nothing of the kind.
    func makeRing() -> SCNNode? {
        self == .kaaba ? KaabaModel.tawafRing() : nil
    }

    /// Where the turntable's eye rests.
    struct Rest {
        let target: simd_float3
        let distance: Float
        /// The bearing the eye stands at, in degrees from +z toward +x, and how high.
        let azimuth: Float
        let altitude: Float
        /// How far to either side of the target the model reaches as seen from there.
        let halfWidth: Float
    }

    var rest: Rest {
        switch self {
        case .kaaba:
            return Rest(target: KaabaModel.restTarget, distance: KaabaModel.restDistance, azimuth: KaabaModel.restAzimuth,
                        altitude: KaabaModel.restAltitude, halfWidth: KaabaModel.restHalfWidth)
        case .nabawi:
            return Rest(target: NabawiModel.restTarget, distance: NabawiModel.restDistance, azimuth: NabawiModel.restAzimuth,
                        altitude: NabawiModel.restAltitude, halfWidth: NabawiModel.restHalfWidth)
        case .aqsa:
            return Rest(target: AqsaModel.restTarget, distance: AqsaModel.restDistance, azimuth: AqsaModel.restAzimuth,
                        altitude: AqsaModel.restAltitude, halfWidth: AqsaModel.restHalfWidth)
        case .hajj:
            return Rest(target: HajjModel.restTarget, distance: HajjModel.restDistance, azimuth: HajjModel.restAzimuth,
                        altitude: HajjModel.restAltitude, halfWidth: HajjModel.restHalfWidth)
        }
    }

    /// How the turntable goes in on a place when its name is tapped: how far to either side of the place
    /// and above and below it the view reaches, and how far under the name the middle of the place is, all
    /// in the model's units.
    struct Near: Equatable {
        let reach: Float
        let rise: Float
        let drop: Float
    }

    /// The near view of a part. The Kaaba has none: all of it is in view at once, and its names stay where
    /// they are. The others are hundreds of metres across, or kilometres, so a building in them is a speck on a phone
    /// until the eye goes to it.
    func near(_ id: String) -> Near? {
        switch self {
        case .kaaba:
            return nil
        case .nabawi:
            switch id {
            case "greenDome": return Near(reach: 2.2, rise: 1.6, drop: 1.0)
            case "rawdah": return Near(reach: 2.4, rise: 1.4, drop: 0.3)
            // One of the six tall ones, all 105 metres of it.
            case "minarets": return Near(reach: 3.0, rise: 5.8, drop: 5.2)
            case "babAsSalam": return Near(reach: 2.0, rise: 1.2, drop: 0.3)
            case "qiblah": return Near(reach: 5.5, rise: 1.6, drop: 0.2)
            // A block of nine of them.
            case "slidingDomes": return Near(reach: 5.6, rise: 3.0, drop: 1.0)
            case "umbrellas": return Near(reach: 4.0, rise: 2.0, drop: 0.6)
            case "oldHall": return Near(reach: 5.6, rise: 3.0, drop: 0.4)
            default: return nil
            }
        case .aqsa:
            switch id {
            case "domeOfRock": return Near(reach: 3.2, rise: 2.4, drop: 2.0)
            case "qibli": return Near(reach: 6.0, rise: 2.5, drop: 2.2)
            case "court": return Near(reach: 9.0, rise: 4.0, drop: 0.3)
            case "minarets": return Near(reach: 2.4, rise: 2.4, drop: 1.8)
            case "domeOfChain": return Near(reach: 1.5, rise: 1.0, drop: 0.7)
            case "arcades": return Near(reach: 1.6, rise: 1.2, drop: 0.6)
            case "fountain": return Near(reach: 1.5, rise: 0.9, drop: 0.3)
            case "goldenGate": return Near(reach: 2.4, rise: 1.4, drop: 0.8)
            case "buraqWall": return Near(reach: 3.5, rise: 1.6, drop: 0.2)
            case "marwani": return Near(reach: 2.4, rise: 1.4, drop: 0.4)
            default: return nil
            }
        case .hajj:
            switch id {
            case "makkah": return Near(reach: 2.6, rise: 1.8, drop: 0.6)
            case "mina": return Near(reach: 3.4, rise: 2.6, drop: 0.2)
            case "jamarat": return Near(reach: 1.5, rise: 1.1, drop: 0.45)
            case "khayf": return Near(reach: 0.9, rise: 0.7, drop: 0.35)
            case "muzdalifah": return Near(reach: 2.4, rise: 1.7, drop: 0.2)
            case "mashar": return Near(reach: 0.9, rise: 0.7, drop: 0.35)
            case "arafah": return Near(reach: 5.8, rise: 4.6, drop: 0.2)
            case "jabalRahmah": return Near(reach: 1.3, rise: 1.0, drop: 0.6)
            case "namirah": return Near(reach: 1.0, rise: 0.8, drop: 0.4)
            default: return nil
            }
        }
    }

    /// The farthest the model reaches from its middle, its ground included, in its own units.
    var radius: Float {
        switch self {
        case .kaaba: return KaabaModel.floorRadius
        case .nabawi: return NabawiModel.radius
        case .aqsa: return AqsaModel.radius
        case .hajj: return HajjModel.radius
        }
    }

    /// The side that turns to whoever stands it in a room, as an angle in the model's own frame, from +x
    /// toward -z. The Kaaba shows the wall with its door; the others show the side the turntable rests on.
    var frontAngle: Float {
        switch self {
        case .kaaba: return 0
        case .nabawi, .aqsa, .hajj: return (rest.azimuth - 90) * .pi / 180
        }
    }

    // MARK: In a room

    /// How large a model stands in a room.
    struct Size: Identifiable, Equatable {
        let id: String
        let title: String
        /// What the size is, in a line.
        let line: String
        /// How many times its own size the model is drawn.
        let scale: Float
        /// How far off its middle stands, in metres, when it is too large to stand on what is pointed at.
        var standsOff: Float? = nil
    }

    /// The Kaaba can stand at its true size, forty metres off. The others are hundreds of metres across, or
    /// more: at their true size the phone would be standing inside a wall.
    var sizes: [Size] {
        let table = String(localized: "Table"), room = String(localized: "Room")
        switch self {
        case .kaaba:
            return [
                Size(id: "table", title: table, line: String(localized: "Small enough for a table"), scale: 0.24 / KaabaModel.height),
                Size(id: "room", title: room, line: String(localized: "As tall as a child"), scale: 1.2 / KaabaModel.height),
                Size(id: "life", title: String(localized: "Life Size"),
                     line: String(localized: "Its true size: about 13 metres tall, 40 metres from you"), scale: 1, standsOff: 40),
            ]
        case .nabawi, .aqsa:
            return [
                Size(id: "table", title: table, line: String(localized: "Small enough for a table"), scale: 0.4 / radius),
                Size(id: "room", title: room, line: String(localized: "About three metres across"), scale: 1.5 / radius),
            ]
        case .hajj:
            return [
                Size(id: "table", title: table, line: String(localized: "Small enough for a table"), scale: 0.4 / radius),
                Size(id: "room", title: room, line: String(localized: "About three metres across"), scale: 1.6 / radius),
            ]
        }
    }

    // MARK: Its named places, in words

    func info(_ id: String) -> SitePartInfo? {
        switch self {
        case .kaaba: return KaabaGuide.info(id)
        case .nabawi: return NabawiGuide.info(id)
        case .aqsa: return AqsaGuide.info(id)
        case .hajj: return HajjGuide.info(id)
        }
    }

    /// The short name on a place's label.
    func label(_ id: String) -> String {
        switch self {
        case .kaaba: return KaabaGuide.label(id)
        case .nabawi: return NabawiGuide.label(id)
        case .aqsa: return AqsaGuide.label(id)
        case .hajj: return HajjGuide.label(id)
        }
    }
}

// MARK: - The Kaaba

enum KaabaGuide {
    static func info(_ id: String) -> SitePartInfo? {
        switch id {
        case "blackStone":
            return SitePartInfo(id: id, name: String(localized: "The Black Stone"),
                detail: String(localized: "Set in the eastern corner, about a metre and a half from the ground. Every round of tawaf begins and ends in line with it. The Prophet ﷺ kissed it, and Umar said as he kissed it that he knew it was a stone that neither harms nor helps, and that he kissed it only because he had seen the Prophet ﷺ do so."),
                source: String(localized: "Sahih al-Bukhari 1597, Sahih Muslim 1270"))
        case "door":
            return SitePartInfo(id: id, name: String(localized: "The Door"),
                detail: String(localized: "On the north-eastern wall, its sill about two metres above the ground. The Prophet ﷺ told Aishah that her people had raised it when they rebuilt the House, so that they could let in whom they wished and keep out whom they wished."),
                source: String(localized: "Sahih al-Bukhari 1584, Sahih Muslim 1333"))
        case "hijr":
            return SitePartInfo(id: id, name: String(localized: "The Hijr"),
                detail: String(localized: "The open space inside the low curved wall. Part of it belongs to the House: Quraysh ran short of money when they rebuilt it and left this part outside the walls. That is why tawaf goes round the outside of it."),
                source: String(localized: "Sahih al-Bukhari 1584, Sahih Muslim 1333"))
        case "maqam":
            return SitePartInfo(id: id, name: String(localized: "The Station of Ibrahim"),
                detail: String(localized: "The stone Ibrahim (peace be upon him) stood on as the walls rose, while Ismaeel handed him the stones. Allah tells the believers to take it as a place of prayer, and the two rakahs after tawaf are prayed behind it."),
                source: String(localized: "Quran 2:125, Sahih al-Bukhari 3364, Sahih Muslim 1218"))
        case "mizab":
            return SitePartInfo(id: id, name: String(localized: "The Spout"),
                detail: String(localized: "The gold spout that carries rain off the roof. It empties into the Hijr."),
                source: nil)
        case "yemeniCorner":
            return SitePartInfo(id: id, name: String(localized: "The Yemeni Corner"),
                detail: String(localized: "The corner before the Black Stone as tawaf goes round. Of the four corners, the Prophet ﷺ touched only this one and the corner of the Black Stone."),
                source: String(localized: "Sahih al-Bukhari 1609, Sahih Muslim 1267"))
        case "multazam":
            return SitePartInfo(id: id, name: String(localized: "The Multazam"),
                detail: String(localized: "The stretch of wall between the Black Stone and the door, about two metres wide. Its name means the place that is held on to."),
                source: nil)
        case "kiswah":
            return SitePartInfo(id: id, name: String(localized: "The Kiswah"),
                detail: String(localized: "The black cloth that covers the walls, with a band of ayahs embroidered in gold round it. A new one is put on every year."),
                source: nil)
        case "iraqiCorner":
            return SitePartInfo(id: id, name: String(localized: "The Iraqi Corner"),
                detail: String(localized: "The northern corner, between the door's wall and the Hijr. It is named for the land it faces."),
                source: nil)
        case "shamiCorner":
            return SitePartInfo(id: id, name: String(localized: "The Shami Corner"),
                detail: String(localized: "The western corner, on the far side of the Hijr. It is named for Sham, the lands of Syria, which it faces."),
                source: nil)
        default:
            return nil
        }
    }

    /// The short name on a part's label.
    static func label(_ id: String) -> String {
        switch id {
        case "blackStone": return String(localized: "Black Stone")
        case "door": return String(localized: "Door")
        case "hijr": return String(localized: "Hijr")
        case "maqam": return String(localized: "Station of Ibrahim")
        case "mizab": return String(localized: "Spout")
        case "yemeniCorner": return String(localized: "Yemeni Corner")
        case "multazam": return String(localized: "Multazam")
        case "kiswah": return String(localized: "Kiswah")
        case "iraqiCorner": return String(localized: "Iraqi Corner")
        case "shamiCorner": return String(localized: "Shami Corner")
        default: return id
        }
    }
}

// MARK: - The Prophet's Mosque

enum NabawiGuide {
    static func info(_ id: String) -> SitePartInfo? {
        switch id {
        case "greenDome":
            return SitePartInfo(id: id, name: String(localized: "The Green Dome"),
                detail: String(localized: "It stands over the room of Aishah, where the Prophet ﷺ died and was buried, and where Abu Bakr and Umar lie beside him. The room stood next to the mosque in his time, and the mosque was widened round it in about 88 AH. A first dome was raised over it in 678 AH (1279 CE), and it was painted green in 1837. He ﷺ said: \"Do not make my grave a place of festivity. But invoke blessings on me, for your blessings reach me wherever you may be.\""),
                source: String(localized: "Sunan Abi Dawud 2042, Sahih al-Bukhari 1392"))
        case "rawdah":
            return SitePartInfo(id: id, name: String(localized: "The Rawdah"),
                detail: String(localized: "Inside, between the room where he ﷺ is buried and his pulpit: a space about 22 metres long and 15 wide. He ﷺ said: \"Between my house and my pulpit there is a garden of the gardens of Paradise.\""),
                source: String(localized: "Sahih al-Bukhari 1196, Sahih Muslim 1391"))
        case "minarets":
            return SitePartInfo(id: id, name: String(localized: "The Minarets"),
                detail: String(localized: "Ten in all. The six tallest, about 105 metres, came with the expansion finished in 1994: one at each of its corners and two beside the northern gate. The two oldest stand at the southern corners of the old hall, one of them beside the Green Dome. In the Prophet's ﷺ time there was no minaret: Bilal called the adhan for Fajr from the roof of the tallest house by the mosque."),
                source: String(localized: "Sunan Abi Dawud 519"))
        case "babAsSalam":
            return SitePartInfo(id: id, name: String(localized: "Bab as-Salam"),
                detail: String(localized: "The Gate of Peace, at the south-western corner of the old hall. Those who come to greet the Prophet ﷺ enter by it, walk along the Qiblah wall past the room where he is buried, and leave by Bab al-Baqi' on the far side."),
                source: nil)
        case "qiblah":
            return SitePartInfo(id: id, name: String(localized: "The Qiblah Wall"),
                detail: String(localized: "The southern wall: from Madinah the Qiblah is almost due south. After he came here the Prophet ﷺ prayed toward Bayt al-Maqdis for sixteen or seventeen months, until Allah turned the Qiblah to the Kaaba. This wall has stood on the same line since the time of Uthman."),
                source: String(localized: "Quran 2:144, Sahih al-Bukhari 399"))
        case "slidingDomes":
            return SitePartInfo(id: id, name: String(localized: "The Sliding Domes"),
                detail: String(localized: "Twenty-seven domes, each 18 metres across and about 80 tonnes, set on rails in the roof. They slide aside to open the halls below to the sky."),
                source: nil)
        case "umbrellas":
            return SitePartInfo(id: id, name: String(localized: "The Umbrellas"),
                detail: String(localized: "Two hundred and fifty stand in the courts round the mosque, put up in 2010. Each shades a square about 25 metres across for the people praying outside, and folds shut again. Twelve more shade the two open courts inside."),
                source: nil)
        case "oldHall":
            return SitePartInfo(id: id, name: String(localized: "The Old Prayer Hall"),
                detail: String(localized: "The southern hall under the small domes, built from 1849 to 1861. It stands where the first mosque stood. The Prophet ﷺ built that one when he came to Madinah: about 30 by 35 metres, of mud brick, with pillars of palm trunks and a roof of palm leaves."),
                source: String(localized: "Sahih al-Bukhari 428, Sahih al-Bukhari 446"))
        default:
            return nil
        }
    }

    static func label(_ id: String) -> String {
        switch id {
        case "greenDome": return String(localized: "Green Dome")
        case "rawdah": return String(localized: "Rawdah")
        case "minarets": return String(localized: "Minarets")
        case "babAsSalam": return String(localized: "Bab as-Salam")
        case "qiblah": return String(localized: "Qiblah Wall")
        case "slidingDomes": return String(localized: "Sliding Domes")
        case "umbrellas": return String(localized: "Umbrellas")
        case "oldHall": return String(localized: "Old Prayer Hall")
        default: return id
        }
    }
}

// MARK: - Al-Masjid al-Aqsa

enum AqsaGuide {
    static func info(_ id: String) -> SitePartInfo? {
        switch id {
        case "domeOfRock":
            return SitePartInfo(id: id, name: String(localized: "The Dome of the Rock"),
                detail: String(localized: "The gilded dome at the middle of the mosque, about 20 metres across, on an eight-sided building faced with marble and blue tile. The caliph Abd al-Malik ibn Marwan built it, and its inscription gives the year 72 AH (691 or 692 CE). It is one building within al-Masjid al-Aqsa, not the whole of it."),
                source: nil)
        case "qibli":
            return SitePartInfo(id: id, name: String(localized: "The Qibli Prayer Hall"),
                detail: String(localized: "The hall under the grey dome, against the southern wall, the side of the Qiblah. It is about 80 metres long and 55 wide, and the imam leads the prayer from it. Many call this one building al-Aqsa, but the name belongs to the whole enclosure."),
                source: nil)
        case "court":
            return SitePartInfo(id: id, name: String(localized: "The Courts"),
                detail: String(localized: "All the ground inside the walls is al-Masjid al-Aqsa: about 144,000 square metres of courts, gardens and buildings, and a prayer anywhere in it is a prayer in the mosque. It was the second mosque set on the earth, forty years after al-Masjid al-Haram, and it is one of the three mosques a journey is made for."),
                source: String(localized: "Sahih al-Bukhari 3366, Sahih al-Bukhari 1189, Sahih Muslim 520"))
        case "minarets":
            return SitePartInfo(id: id, name: String(localized: "The Minarets"),
                detail: String(localized: "Four, all on the western and northern sides. The tallest, at the north-western corner, is about 38 metres and was built about 1298."),
                source: nil)
        case "domeOfChain":
            return SitePartInfo(id: id, name: String(localized: "The Dome of the Chain"),
                detail: String(localized: "A small open dome just east of the Dome of the Rock, on seventeen columns with no walls, built in the same years. It marks the middle of the whole enclosure."),
                source: nil)
        case "arcades":
            return SitePartInfo(id: id, name: String(localized: "The Arcades"),
                detail: String(localized: "Eight stairways climb to the platform of the Dome of the Rock, and each ends in an open row of arches on columns. They are called al-mawazin, the scales, and were built between the tenth and the fifteenth centuries."),
                source: nil)
        case "fountain":
            return SitePartInfo(id: id, name: String(localized: "Al-Kas Fountain"),
                detail: String(localized: "The fountain for wudu, between the Qibli prayer hall and the Dome of the Rock. Its name means the cup."),
                source: nil)
        case "goldenGate":
            return SitePartInfo(id: id, name: String(localized: "Bab ar-Rahmah"),
                detail: String(localized: "The Gate of Mercy, a double gate in the eastern wall. It has been walled up for centuries."),
                source: nil)
        case "buraqWall":
            return SitePartInfo(id: id, name: String(localized: "The Buraq Wall"),
                detail: String(localized: "A stretch of the western wall, named for al-Buraq. On the Night Journey the Prophet ﷺ rode it to Bayt al-Maqdis, tied it to the ring the prophets used, and prayed two rakahs in the mosque."),
                source: String(localized: "Sahih Muslim 162"))
        case "marwani":
            return SitePartInfo(id: id, name: String(localized: "The Marwani Prayer Hall"),
                detail: String(localized: "A hall of stone vaults under the south-eastern corner, about 12 metres below the court. Steps lead down to it."),
                source: nil)
        default:
            return nil
        }
    }

    static func label(_ id: String) -> String {
        switch id {
        case "domeOfRock": return String(localized: "Dome of the Rock")
        case "qibli": return String(localized: "Qibli Prayer Hall")
        case "court": return String(localized: "Courts")
        case "minarets": return String(localized: "Minarets")
        case "domeOfChain": return String(localized: "Dome of the Chain")
        case "arcades": return String(localized: "Arcades")
        case "fountain": return String(localized: "Al-Kas Fountain")
        case "goldenGate": return String(localized: "Bab ar-Rahmah")
        case "buraqWall": return String(localized: "Buraq Wall")
        case "marwani": return String(localized: "Marwani Prayer Hall")
        default: return id
        }
    }
}
#endif
