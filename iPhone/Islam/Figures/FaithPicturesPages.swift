#if os(iOS)
import SwiftUI

// The seven Faith & Knowledge resources in pictures. Each page draws its whole subject, first the one chart it
// is remembered by; every name, step and year that has an article opens it.

/// Stories of the Prophets.
struct ProphetsPicturesView: View {
    private static let pages: [String: String] = {
        var pages: [String: String] = [:]
        for prophet in ProphetFacts.all { pages[prophet.key] = prophet.stories.first ?? prophet.pillars }
        return pages
    }()

    var body: some View {
        FaithPicturesPage(title: FaithPictures.stories.title) {
            FaithPart("ONE FAMILY", "point.3.connected.trianglepath.dotted") {
                FaithFigure("prophetTree", opens: Self.pages)
                FaithFigure("imranTree")
            }
            FaithPart("ACROSS THE QURAN", "text.book.closed") {
                FaithDrawing(title: "Where each prophet is named", note: "The sūrahs run from left to right, 1 to 114. The darker the mark, the more of that sūrah\u{2019}s āyahs name him. Touch a mark to read it; tap a name for his story.") { ProphetsAcrossSurahs() }
            }
            FaithPart("THE LANDS", "map") {
                FaithFigure("nationsMap", opens: ["Al-Ḥijr": "StorySalihView", "Madyan": "StoryShuaybView", "Makkah": "StoryKabahView", "Dead Sea": "StoryLutView", "Memphis": "StoryMusaEarlyView", "Maʾrib": "StoryNationsView", "Nūḥ": "StoryNuhView", "ʿĀd": "StoryHudView", "Thamūd": "StorySalihView"])
                FaithFigure("ibrahimMap")
                FaithFigure("musaMap")
                NavigationLink { LazyDestination { AtlasView() } } label: { AtlasDoorLabel() }
            }
            FaithPart("THE NATIONS", "person.3") { FaithFigure("nationsBars", opens: ["Pharaoh": "StoryMusaEarlyView", "Thamūd": "StorySalihView", "ʿĀd": "StoryHudView", "Madyan": "StoryShuaybView", "Sabaʾ": "StoryNationsView"]) }
        }
    }
}

/// Sahabah, Ahlul Bayt and Salaf.
struct CompanionsPicturesView: View {
    var body: some View {
        FaithPicturesPage(title: FaithPictures.companions.title) {
            FaithPart("HIS FAMILY", "house") {
                FaithFigure("propheticFamily", opens: ["muhammad": "SeerahView", "khadijah": "CompanionKhadijahAishahView", "ali": "CompanionAliView", "fatimah": "CompanionFatimahView", "hasan": "CompanionFatimahView", "husayn": "CompanionFatimahView", "hamzah": "CompanionUnclesView", "abbas": "CompanionUnclesView", "abutalib": "CompanionUnclesView"])
                FaithFigure("wivesLives", opens: ["Khadījah": "CompanionKhadijahAishahView", "ʿĀʾishah": "CompanionKhadijahAishahView"])
            }
            FaithPart("HIS LIFE", "calendar.day.timeline.left") {
                FaithFigure("seerahYears")
                FaithFigure("hijrahMap")
                FaithFigure("battlesMap")
            }
            FaithPart("THE CALIPHS", "building.columns") {
                FaithFigure("caliphYears", opens: ["Abū Bakr": "CompanionAbuBakrView", "ʿUmar": "CompanionUmarView", "ʿUthmān": "CompanionUthmanView", "ʿAlī": "CompanionAliView", "Al-Ḥasan": "CompanionFatimahView"])
                FaithFigure("caliphLands", opens: ["Abū Bakr": "CompanionAbuBakrView", "ʿUmar": "CompanionUmarView", "ʿUthmān": "CompanionUthmanView"])
            }
            FaithPart("WHO CARRIED HIS WORDS", "text.quote") {
                FaithFigure("narratorBars", opens: ["Abū Hurayrah": "CompanionAbuHurayrahView", "ʿĀʾishah": "CompanionKhadijahAishahView"])
                FaithFigure("companionCities")
                NavigationLink { LazyDestination { AtlasView() } } label: { AtlasDoorLabel() }
            }
            FaithPart("THOSE AFTER THEM", "arrow.right") {
                FaithFigure("generations", opens: ["The Companions": "CompanionsIntroView", "Their students": "CompanionTabiunView", "The students\u{2019} students": "CompanionFourImamsView"])
                FaithFigure("imamsChain", opens: ["hanifah": "CompanionFourImamsView", "malik": "CompanionFourImamsView", "shafii": "CompanionFourImamsView", "ahmad": "CompanionFourImamsView"])
                FaithFigure("scholarAges")
            }
        }
    }
}

/// Preservation of the Quran.
struct PreservationPicturesView: View {
    var body: some View {
        FaithPicturesPage(title: FaithPictures.preservation.title) {
            FaithPart("THE ROAD", "arrow.triangle.turn.up.right.diamond") {
                FaithFigure("quranPath", opens: ["Revealed": "PreservationStagesView", "Memorised": "PreservationMemoryView", "Written": "PreservationWritingView", "One volume": "CompileView", "Copied": "CompileView", "Dotted and marked": "PreservationScriptView", "Printed": "PreservationScriptView", "Recited": "PreservationMemoryView"])
                FaithFigure("quranYears")
            }
            #if HAS_QURAN
            FaithPart("HOW IT CAME DOWN", "arrow.down") {
                FaithDrawing(title: "The sūrahs as they came down", note: "A column for each sūrah, as tall as its āyahs. The order of revelation is the one most often printed; the scholars differ over some of it, and many sūrahs came down in parts.") { SurahsAsTheyCame() }
            }
            #endif
            FaithPart("GATHERED AND COPIED", "doc.on.doc") {
                FaithFigure("yamamahMap")
                FaithFigure("uthmanCopies")
            }
            FaithPart("THE WRITING", "pencil.line") {
                FaithFigure("scriptYears")
                FaithFigure("manuscriptAges", opens: ["Birmingham leaves": "PreservationManuscriptsView", "T\u{00FC}bingen Ma VI 165": "PreservationManuscriptsView", "Paris codex": "PreservationManuscriptsView"])
                FaithFigure("manuscriptMap")
            }
            FaithPart("THE TEN READINGS", "waveform") { FaithFigure("tenCities") }
        }
    }
}

/// Science of Hadith.
struct HadithSciencePicturesView: View {
    var body: some View {
        FaithPicturesPage(title: FaithPictures.hadithScience.title) {
            FaithPart("HOW ONE HADITH SPREADS", "arrow.triangle.branch") {
                FaithFigure("hadithSpread")
                FaithFigure("hadithParts")
            }
            FaithPart("HOW IT IS TESTED", "checkmark.seal") {
                FaithFigure("sahihTests", opens: ["Connected": "HadithScienceBreaksView", "Upright": "HadithScienceRijalView", "Precise": "HadithScienceRijalView", "Not odd": "HadithSciencesView", "No hidden flaw": "HadithSciencesView", "Ṣaḥīḥ": "HadithScienceGradesView"])
                FaithFigure("chainCuts")
                FaithFigure("narratorRanks")
            }
            FaithPart("HOW MANY CARRIED IT", "person.3") { FaithFigure("ahadLadder") }
            FaithPart("THE BOOKS", "books.vertical") {
                FaithFigure("writtenAges")
                FaithFigure("hadithBooks")
                FaithFigure("sixLives")
                FaithFigure("sixMap")
            }
        }
    }
}

/// Pillars & Beliefs.
struct PillarsPicturesView: View {
    @Environment(\.appearance) private var appearance

    /// How the six beliefs hold one another.
    private static let beliefs = FigureKin(people: [
        .init("allah", "Belief in Allah", row: 0, x: 0.5, paint: 1),
        .init("angels", "His angels", row: 1, x: 0.26, of: ["allah"], paint: 4, note: "brought the revelation"), .init("qadar", "The decree", row: 1, x: 0.76, of: ["allah"], paint: 7, note: "all by His knowledge"),
        .init("books", "His books", row: 2, x: 0.26, of: ["angels"], paint: 3, note: "what was revealed"),
        .init("prophets", "His messengers", row: 3, x: 0.26, of: ["books"], paint: 2, note: "who taught it"),
        .init("day", "The Last Day", row: 4, x: 0.5, of: ["prophets", "qadar"], paint: 0, note: "what they warned of"),
    ], rowHeight: 62)

    /// Sixty years of worship, by the lunar year of 354 days.
    static let lifetime: [(name: String, says: String, symbol: String, paint: Int, page: String)] = {
        let years = 60, days = 354
        return [("Prayers", (5 * days * years).formatted(), "sun.max.fill", 2, "SalahView"), ("Rakʿah", (17 * days * years).formatted(), "arrow.up.arrow.down", 1, "SalahView"),
                ("Ramaḍāns", years.formatted(), "moon.fill", 4, "SawmView"), ("Times zakāh falls due", "up to \(years)", "scalemass.fill", 5, "ZakahView"), ("Ḥajj", "once", "cube.fill", 0, "HajjView"), ("Shahādah", "always", "quote.bubble.fill", 3, "ShahadahView")]
    }()

    var body: some View {
        FaithPicturesPage(title: FaithPictures.pillars.title) {
            FaithPart("ACROSS A DAY", "sun.max") {
                FaithFigure("prayerDay", opens: ["Fajr": "SalahView", "Dhuhr": "SalahView", "Asr": "SalahView", "Maghrib": "SalahView", "Isha": "SalahView"])
                FaithFigure("rakahDots")
            }
            FaithPart("ACROSS A YEAR", "calendar") {
                FaithFigure("fastYear", opens: ["Ramaḍān": "SawmView", "ʿĀshūrāʾ": "SacredMonthsView", "Shaʿbān": "VoluntaryFastsView", "Six of Shawwāl": "VoluntaryFastsView", "The day of ʿArafah": "VoluntaryFastsView"])
                FaithFigure("zakahCoins")
            }
            FaithPart("ACROSS A LIFE", "infinity") {
                FaithDrawing(title: "Sixty years of worship", note: "Only what is obligatory, in lunar years of 354 days. Tap one for its page.", pages: Dictionary(uniqueKeysWithValues: Self.lifetime.map { ($0.name, $0.page) })) {
                    FigureStepsView(steps: FigureSteps(steps: Self.lifetime.map { .init($0.symbol, $0.name, $0.says, paint: $0.paint) }, numbered: false))
                }
            }
            FaithPart("HOW THE BELIEFS CONNECT", "point.3.connected.trianglepath.dotted") {
                FaithDrawing(title: "Six beliefs, one faith", note: "Tap one for its page.", pages: ["allah": "GodView", "angels": "AngelsView", "books": "BooksView", "prophets": "ProphetsView", "day": "DayView", "qadar": "QadarView"]) {
                    FigureKinView(kin: Self.beliefs, accent: appearance.accent)
                }
                FaithFigure("threeLevels")
                FaithFigure("lastDay")
            }
            FaithPart("THE THREE MASJIDS", "building.columns") {
                FaithFigure("holyThree")
                FaithFigure("mosqueReward")
            }
        }
    }
}

/// How-To Guides.
struct GuidesPicturesView: View {
    private func all(_ names: [String], _ page: String) -> [String: String] { Dictionary(uniqueKeysWithValues: names.map { ($0, page) }) }

    var body: some View {
        FaithPicturesPage(title: FaithPictures.guides.title) {
            FaithPart("ḤAJJ", "map") {
                FaithFigure("hajjMap", opens: all(["The Kaʿbah", "Minā", "Muzdalifah", "ʿArafah"], "HowToHajjView"))
                FaithFigure("hajjDays", opens: all(["Minā", "ʿArafah", "Muzdalifah", "ʿĪd", "Minā again", "Farewell"], "HowToHajjView"))
                FaithFigure("miqatMap")
            }
            FaithPart("ʿUMRAH", "arrow.triangle.2.circlepath") {
                FaithFigure("umrahSteps", opens: all(["Iḥrām", "Ṭawāf", "Saʿy", "Hair"], "HowToUmrahView"))
                FaithFigure("tawafPlan")
                FaithFigure("saiWalk")
            }
            FaithPart("WUḌŪʾ", "drop") { FaithFigure("wuduSteps", opens: all(["Hands", "Mouth and nose", "Face", "Arms", "Head", "Feet"], "WudhuView")) }
            FaithPart("THE PRAYER", "figure.mind.and.body") {
                FaithFigure("prayerSteps", opens: all(["Takbīr", "Standing", "Rukūʿ", "Rise", "Sit", "Sujūd", "Next rakʿah"], "HowToPrayView"))
                FaithFigure("sevenBones")
                FaithFigure("travelRakah")
            }
            FaithPart("THE NIGHT AND THE MORNING", "moon.stars") {
                FaithFigure("nightThirds")
                FaithFigure("rawatibDots")
            }
        }
    }
}

/// Sunnahs of the Prophet ﷺ.
struct SunnahsPicturesView: View {
    @State private var chosen = SunnahView.Entry.Group.waking

    var body: some View {
        FaithPicturesPage(title: FaithPictures.sunnahs.title) {
            FaithPart("ONE DAY OF HIS SUNNAH", "clock") {
                FaithDrawing(title: "\(SunnahView.entries.count) sunnahs, a dot each", note: "The outer ring is the day, each group about where it usually falls. The ring inside holds what belongs to no one hour. Touch a group, and its sunnahs are below.") { SunnahClock(chosen: $chosen) }
            }
            let rows = SunnahView.entries.filter { $0.group == chosen }
            Section {
                ForEach(rows) { entry in
                    NavigationLink { LazyDestination { SunnahArticleView(entry: entry) } } label: {
                        ResourcePageRowLabel(leading: .symbol(entry.group.systemImage), title: entry.title, caption: entry.summary)
                    }
                }
            } header: {
                ResourceSectionHeader(chosen.rawValue.uppercased(), count: rows.count, icon: chosen.systemImage)
            }
            FaithPart("THROUGH THE NIGHT", "moon.stars") {
                FaithFigure("nightThirds")
                FaithFigure("dawudNight")
            }
            FaithPart("THROUGH THE YEAR", "calendar") { FaithFigure("fastYear") }
        }
    }
}
#endif
