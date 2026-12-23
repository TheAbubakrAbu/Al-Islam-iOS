#if os(iOS)
import SwiftUI

// The six Proofs & Dawah resources in pictures, by the rules of the seven of Faith & Knowledge
// (FaithPicturesPages.swift): the whole subject first, then its figures, every part a door.

private func all(_ names: [String], _ page: String) -> [String: String] { Dictionary(uniqueKeysWithValues: names.map { ($0, page) }) }

/// Proving Islam.
struct ProvingPicturesView: View {
    var body: some View {
        FaithPicturesPage(title: FaithPictures.proving.title) {
            FaithPart("ONE CASE, MANY STRANDS", "point.3.filled.connected.trianglepath.dotted") {
                FaithDrawing(title: "Every chapter, a strand", note: "Any one thread can be pulled at. The question is what holds all of them together. Tap a chapter to read it.") { CaseRope() }
                FaithFigure("coinTosses", reads: [("ProvingQuestionsView", "How Many Coincidences?")])
            }
            FaithPart("THE BOOK", "book.closed") {
                FaithFigure("challengeStair", opens: all(["The like of this Quran", "Ten sūrahs like it", "One sūrah like it"], "ProvingIjazView"))
                FaithFigure("styleBars", reads: [("ProvingStylometryView", "Two Voices")])
                FaithFigure("manuscriptAges", reads: [("ProvingPreservationView", "Preserved as Promised")])
            }
            FaithPart("WHAT HE COULD NOT HAVE KNOWN", "eye.slash") {
                FaithFigure("hieroglyphYears", reads: [("ProvingScienceView", "Pharaoh’s Body")])
                FaithFigure("kingOrPharaoh", reads: [("ProvingSourcesView", "King or Pharaoh?")])
                FaithFigure("thinkerLives", reads: [("ProvingFingerprintView", "The Fingerprint Test")])
                FaithFigure("prophecyAges", reads: [("ProvingProphecyView", "Foretold, and Fulfilled")])
            }
            FaithPart("THE MESSENGER", "person.text.rectangle") {
                FaithFigure("heracliusAnswers", reads: [("ProvingProphetView", "The Enemy on the Stand")])
                FaithFigure("motives", reads: [("ProvingProphetView", "Every Motive Tested")])
            }
            FaithPart("BEFORE HIM", "scroll") {
                FaithFigure("isaiahMap", reads: [("ProvingBibleView", "The Bible’s Promises")])
                FaithFigure("paranMap", reads: [("ProphetMiracle-paran", "He Shone from Paran")])
            }
            FaithPart("THE MESSAGE", "scalemass") {
                FaithFigure("justiceReach", reads: [("ProvingEthicsView", "Justice Past the Tribe")])
                FaithFigure("trinityYears", reads: [("ProvingJesusView", "Jesus in His Own Words")])
            }
        }
    }
}

/// The Domino Process.
struct DominoPicturesView: View {
    var body: some View {
        FaithPicturesPage(title: FaithPictures.domino.title) {
            FaithPart("PUSH THE FIRST ONE", "hand.tap") {
                FaithDrawing(title: "Seven dominoes", note: "Tap any domino to see what has fallen before it.") { DominoRun() }
                FaithFigure("whereStops", reads: [("DominoWorldviewsView", "Where Others Stop")])
            }
            FaithPart("A UNIVERSE MADE", "sparkles") {
                FaithFigure("cosmicAges", reads: [("DominoRealityView", "A Beginning")])
                FaithFigure("fineTuned", reads: [("DominoCreatorView", "Set for Life")])
            }
            FaithPart("WHICH REVELATION?", "questionmark.circle") {
                FaithFigure("religionYears", opens: ["Islam": "DominoIslamView", "Hindu traditions": "DominoTestView", "Zoroastrianism": "ReligionsZoroastrianismView", "Buddhism": "BuddhismAnswerView", "Christianity": "DominoChristianityView", "Sikhism": "DominoTestView", "Bahāʾī faith": "DominoTestView", "Aḥmadiyyah": "DominoTestView", "Nation of Islam": "DominoTestView"])
                FaithFigure("bibleBooks", reads: [("DominoChristianityView", "One Bible or Many?")])
                FaithFigure("quranPath", reads: [("DominoIslamView", "Preserved: How We Know")])
            }
            FaithPart("HOW TO SAY IT", "bubble.left.and.bubble.right") {
                FaithFigure("dawahThree", opens: ["Wisdom": "DominoDawahView", "Good counsel": "DominoDawahView", "The best argument": "DominoDawahView"])
            }
        }
    }
}

/// Refuting Religions.
struct ReligionsPicturesView: View {
    var body: some View {
        FaithPicturesPage(title: FaithPictures.religions.title) {
            FaithPart("THE PATHS", "signpost.right") {
                FaithFigure("religionYears", opens: ["Islam": "ReligionsOneView", "Hindu traditions": "HinduismAnswerView", "Zoroastrianism": "ReligionsZoroastrianismView", "Buddhism": "BuddhismAnswerView", "Christianity": "ChristianityAnswerView", "Sikhism": "ReligionsSikhismView", "Bahāʾī faith": "ReligionsNewProphetsView", "Aḥmadiyyah": "ReligionsNewProphetsView", "Nation of Islam": "ReligionsNewProphetsView"])
                FaithFigure("worldShares", opens: ["Christians": "ChristianityAnswerView", "Muslims": "ReligionsOneView", "No religion": "AtheismAnswerView", "Hindus": "HinduismAnswerView", "Buddhists": "BuddhismAnswerView", "Everyone else": "ReligionsPluralismView"])
            }
            FaithPart("WHAT EACH SAYS", "text.bubble") {
                FaithFigure("claimsGrid", opens: ["Islam": "ReligionsOneView", "Judaism": "JudaismAnswerView", "Christianity": "ChristianityAnswerView"])
                FaithFigure("oneLife", reads: [("HinduismAnswerView", "Hinduism"), ("BuddhismAnswerView", "Buddhism")])
            }
            FaithPart("HOW WORSHIP WENT ASTRAY", "exclamationmark.triangle") {
                FaithFigure("idolSteps", opens: ["Good men": "PaganismAnswerView", "Statues": "PaganismAnswerView", "Forgetting": "PaganismAnswerView", "Worship": "PaganismAnswerView"])
                FaithFigure("idolsMap", reads: [("PaganismAnswerView", "The End of the Idols")])
            }
            FaithPart("THE PEOPLE OF THE BOOK", "book") {
                FaithFigure("trinityYears", reads: [("ChristianityAnswerView", "The Trinity")])
                FaithFigure("isaiahMap", reads: [("JudaismAnswerView", "He Is in Their Scripture")])
            }
            FaithPart("THE EAST", NewerSymbol.named("sun.horizon")) {
                FaithFigure("guruLives", reads: [("ReligionsSikhismView", "Sikhism")])
                FaithFigure("avestaGap", reads: [("ReligionsZoroastrianismView", "Zoroastrianism")])
                FaithFigure("eastYears", reads: [("ReligionsEastAsiaView", "Confucius, Laozi and Shinto")])
                FaithFigure("chinaMap", reads: [("ReligionsEastAsiaView", "Islam in China")])
            }
            FaithPart("AFTER THE SEAL", "seal") {
                FaithFigure("claimantYears", opens: ["Bahāʾullāh, Iran": "ReligionsNewProphetsView", "The Bāb, Shiraz": "ReligionsNewProphetsView", "Mīrzā Ghulām Aḥmad, Qadian": "ReligionsNewProphetsView", "Elijah Muhammad, America": "ReligionsNewProphetsView", "W. D. Fard, Detroit": "ReligionsNewProphetsView"])
            }
            FaithPart("WITHIN THE UMMAH", "person.3") {
                FaithFigure("shiaYears", reads: [("ShiaAnswerView", "The Shīʿah")])
                FaithFigure("sufiYears", reads: [("SufismAnswerView", "Sufism")])
            }
            FaithPart("HOW TO ANSWER", "bubble.left.and.bubble.right") {
                FaithFigure("dawahThree", opens: ["Wisdom": "ReligionsMethodView", "Good counsel": "ReligionsMethodView", "The best argument": "ReligionsMethodView"])
            }
        }
    }
}

/// Miracles of the Quran.
struct QuranMiraclesPicturesView: View {
    var body: some View {
        FaithPicturesPage(title: FaithPictures.quranMiracles.title) {
            FaithPart("FROM THE GALAXIES TO THE SEA FLOOR", "arrow.down") {
                FaithDrawing(title: "Each sign where it is seen", note: "Tap a name to read it. These are one library’s arguments; what an āyah means rests with the scholars of tafsīr.") { SkyToSea() }
            }
            FaithPart("THE SEA", "water.waves") {
                FaithFigure("seaLight", reads: [("Miracle-photic_zone", "Photic Zone"), ("Miracle-internal_waves", "Internal Waves")])
                FaithFigure("saltWedge", reads: [("Miracle-halocline", "Halocline")])
            }
            FaithPart("THE EARTH", NewerSymbol.named("mountain.2")) {
                FaithFigure("mountainRoot", reads: [("Miracle-mountains", "Mountains")])
                FaithFigure("faultSlip", reads: [("Miracle-earthquake", "Earthquake"), ("Miracle-fault_lines", "Fault Lines")])
            }
            FaithPart("THE SKY", "moon.stars") {
                FaithFigure("airLayers", reads: [("Miracle-atmosphere", "Atmosphere"), ("Miracle-atmospheric_pressure", "Pressure")])
                FaithFigure("magnet", reads: [("Miracle-magnetosphere", "Magnetosphere")])
                FaithFigure("starLight", reads: [("Miracle-stars", "Stars")])
                FaithFigure("moonMirror", reads: [("Miracle-moonlight", "Moonlight")])
            }
            FaithPart("RAIN", "cloud.rain") {
                FaithFigure("rainBuild", reads: [("Miracle-cloud_seeding", "Cloud Seeding"), ("Miracle-clouds_weight", "Weight of Clouds")])
                FaithFigure("waterRound", reads: [("Miracle-water_cycle", "Water Cycle")])
                FaithFigure("waterShare", reads: [("Miracle-freshwater", "Freshwater")])
            }
            FaithPart("EGYPT", "building.columns") {
                FaithFigure("hieroglyphYears", reads: [("Miracle-haman", "Hāmān"), ("Miracle-mourning_pharaoh", "The Weeping Sky")])
                FaithFigure("pharaohTitle", reads: [("Miracle-pharaoh", "Pharaoh"), ("Miracle-karnak", "Karnak")])
            }
            FaithPart("WITHIN YOURSELVES", "hand.raised") {
                FaithFigure("prints", reads: [("Miracle-fingerprints", "Fingerprints")])
                FaithFigure("skinLayers", reads: [("Miracle-skin_nerves", "Skin Nerves")])
            }
            FaithPart("BY FIELD", "chart.bar.xaxis") {
                FaithDrawing(title: "Where the signs are found", note: "How many pages the library has in each field.") { MiracleFields() }
            }
        }
    }
}

/// Miracles of the Prophets.
struct ProphetMiraclesPicturesView: View {
    var body: some View {
        FaithPicturesPage(title: FaithPictures.prophetMiracles.title) {
            FaithPart("SIGNS IN EVERY AGE", "sparkles") {
                FaithFigure("signsLine", opens: ["Nūḥ": "ProphetMiracle-nuh-ark", "Hūd": "ProphetMiracle-hud-wind", "Ṣāliḥ": "ProphetMiracle-salih-camel", "Ibrāhīm": "ProphetMiracle-ibrahim-fire", "Yūsuf": "ProphetMiracle-yusuf-dream-shirt", "Ayyūb": "ProphetMiracle-ayyub-spring", "Mūsā": "ProphetMiracle-musa-sea", "Dāwūd": "ProphetMiracle-dawud-iron", "Sulaymān": "ProphetMiracle-sulayman-wind-jinn", "Yūnus": "ProphetMiracle-yunus-whale", "ʿĪsā": "ProphetMiracle-isa-signs", "Muḥammad \u{FDFA}": "ProphetMiracle-quran"])
                FaithFigure("signAges", opens: ["Mūsā": "ProphetMiracle-musa-staff-hand", "ʿĪsā": "ProphetMiracle-isa-signs", "Muḥammad \u{FDFA}": "ProphetMiracle-quran"])
            }
            FaithPart("HIS \u{FDFA} SIGNS ON THE MAP", "map") {
                FaithFigure("signPlaces", opens: ["Tabūk": "ProphetMiracle-tabuk-spring", "Khaybar": "ProphetMiracle-ali-eyes", "Madinah": "ProphetMiracle-trunk", "Badr": "ProphetMiracle-angels-badr", "Al-Ḥudaybiyah": "ProphetMiracle-water", "Makkah": "ProphetMiracle-moon", "Ḥunayn": "ProphetMiracle-hunayn-dust"])
                FaithFigure("israMap", reads: [("ProphetMiracle-isra", "The Night Journey")])
            }
            FaithPart("FED FROM A LITTLE", "fork.knife") {
                FaithFigure("fedByFew", opens: ["Water at al-Ḥudaybiyah": "ProphetMiracle-water", "Scraps on a mat": "ProphetMiracle-expedition-provisions", "Jābir’s goat": "ProphetMiracle-trench-feast", "Zaynab’s wedding": "ProphetMiracle-zaynab-feast", "One sheep": "ProphetMiracle-abd-rahman-sheep", "Umm Sulaym’s loaves": "ProphetMiracle-abu-talhah-bread"])
                FaithFigure("trenchMany", reads: [("ProphetMiracle-trench-feast", "A Thousand Fed")])
            }
            FaithPart("FORETOLD BEFORE HIM", "scroll") {
                FaithFigure("paranMap", reads: [("ProphetMiracle-paran", "He Shone from Paran")])
                FaithFigure("isaiahMap", reads: [("ProphetMiracle-kedar-flight", "The Flight, and Kedar"), ("ProphetMiracle-flocks-of-kedar", "The Flocks")])
            }
        }
    }
}

/// Prophecies of the Prophet ﷺ.
struct PropheciesPicturesView: View {
    @Environment(\.appearance) private var appearance

    /// Where he pointed, each place opening what he said of it.
    static let places = FigureMap(west: 26, east: 72, north: 43.4, south: 12, places: [
        .init("Constantinople", 41.01, 28.98, .below, "Taken with takbīr alone, still to come"), .init("Nineveh", 36.36, 43.16, .above, "The Romans beat Persia, 627"), .init("Damascus", 33.51, 36.29, .left, "Shām opened, 14 AH"), .init("Ctesiphon", 33.09, 44.58, .right, "The White Palace, 16 AH"), .init("Fusṭāṭ", 30.0, 31.23, .left, "Egypt opened, by 21 AH"),
        .init("Buṣrā", 32.52, 36.48, .right, "Its camels lit by a fire, 654 AH"), .init("Khaybar", 25.698, 39.29, .right, "The banner, 7 AH"), .init("Badr", 23.78, 38.79, .left, "Where each man would fall, 2 AH"), .init("Al-Yamāmah", 24.2, 46.9, .right, "The liar Musaylimah, 12 AH"), .init("Ṣanʿāʾ", 15.35, 44.2, .right, "A rider who fears none but Allah"), .init("Bukhara", 39.77, 64.43, .above, "The riders of the steppe, 1220"),
    ], scale: 1000)
    static let placePages = ["Constantinople": "Prophecy-constantinople-takbir", "Nineveh": "Prophecy-byzantines", "Damascus": "Prophecy-yemen-sham-iraq", "Ctesiphon": "Prophecy-white-palace", "Fusṭāṭ": "Prophecy-egypt-conquest", "Buṣrā": "Prophecy-fire-hijaz", "Khaybar": "Prophecy-khaybar-banner", "Badr": "Prophecy-badr-places", "Al-Yamāmah": "Prophecy-two-bracelets", "Ṣanʿāʾ": "Prophecy-sanaa-hadramawt", "Bukhara": "Prophecy-turks-mongols"]

    var body: some View {
        FaithPicturesPage(title: FaithPictures.prophecies.title) {
            FaithPart("HOW LONG EACH TOOK", "hourglass") {
                FaithDrawing(title: "From the same day to fourteen centuries", note: "Only those whose event can be dated. Each step of the scale is ten times as long. Tap one to read it.") { ProphecyLag() }
            }
            FaithPart("ON THE MAP", "map") {
                FaithDrawing(title: "Where the words came true", note: "Touch a place to read what was foretold there, and tap to open it. Constantinople, as he \u{FDFA} described it, is still to come.", pages: Self.placePages) { FigureMapView(map: Self.places) }
            }
            FaithPart("THE EMPIRES", "crown") {
                FaithFigure("romeMap", reads: [("Prophecy-byzantines", "The Byzantines")])
                FaithFigure("khosrowYears", reads: [("Prophecy-chosroes-torn", "The Letter Chosroes Tore")])
                FaithFigure("threeLands", opens: ["Yemen": "Prophecy-yemen-sham-iraq", "Shām": "Prophecy-yemen-sham-iraq", "Iraq": "Prophecy-iraq-withholds", "Egypt": "Prophecy-egypt-conquest"])
                FaithFigure("eastWest", reads: [("Prophecy-globalization", "Its East and Its West")])
            }
            FaithPart("HIS HOUSEHOLD AND COMPANIONS", "person.2") {
                FaithFigure("wivesAfter", reads: [("Prophecy-longest-arm", "The Longest Arm")])
                FaithFigure("trialYears", opens: ["ʿUmar killed at prayer": "Prophecy-umar-door", "ʿUthmān killed at home": "Prophecy-uthman-calamity", "The Camel": "Prophecy-fitan-like-rain", "Ṣiffīn": "Prophecy-ammar-killed", "An-Nahrawān": "Prophecy-nahrawan", "ʿAlī killed at Kūfah": "Prophecy-khawarij", "Al-Ḥusayn killed at Karbalāʾ": "Prophecy-young-quraysh", "Madinah sacked, al-Ḥarrah": "Prophecy-ansar-after-me", "Makkah besieged": "Prophecy-young-quraysh"])
            }
            FaithPart("BEFORE THE HOUR", "hourglass.bottomhalf.filled") {
                FaithFigure("sixSigns", reads: [("Prophecy-six-signs", "Six Signs, in Order")])
                FaithFigure("busraMap", reads: [("Prophecy-fire-hijaz", "A Fire Out of the Ḥijāz")])
                FaithFigure("towerBars", reads: [("Prophecy-shepherds-buildings", "Shepherds and Tall Buildings")])
            }
        }
    }
}
#endif
