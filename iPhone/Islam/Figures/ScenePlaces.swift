#if os(iOS)
import SwiftUI

extension ArticleScenes {
    /// A scene and the words under it, for the top of one article.
    struct Placed: Equatable {
        let scene: String
        let caption: String
        init(_ scene: String, _ caption: String) { self.scene = scene; self.caption = caption }
    }

    /// The scene that opens an article, by its catalog id (a sunnah's by its group).
    static func placed(for article: String) -> Placed? { opening[article] }

    static let opening: [String: Placed] = stories0.merging(people0) { a, _ in a }.merging(scripture0) { a, _ in a }.merging(practice0) { a, _ in a }

    private static let stories0: [String: Placed] = [
        "StoryProphetsView": .init("lines", "A line of messengers, each with one message"),
        "StoryIntroView": .init("lines", "Told in the Quran to make the heart firm"),
        "StoryFamilyView": .init("tents", "Families of the desert, from whom the prophets came"),
        "StoryNationsView": .init("ruinedColumns", "Travel the earth and see how they ended"),
        "StoryAdamView": .init("earth", "From the earth He made us, and to it we return"),
        "StoryIdrisView": .init("wellAndStars", "Raised to a high station"),
        "StoryNuhView": .init("ark", "It sailed with them among waves like mountains"),
        "StoryHudView": .init("winds", "Al-Ahqaf, the winding dunes of \u{2018}Ad"),
        "StorySalihView": .init("rockHouses", "Al-Hijr: houses carved in the mountains"),
        "StoryShuaybView": .init("scales", "Give full measure, and weigh with a true scale"),
        "StoryIbrahimView": .init("starMoonSun", "The star, the moon and the sun: all of them set"),
        "StoryLutView": .init("saltPlain", "The lowest ground on earth, by the Dead Sea"),
        "StoryKabahView": .init("foundations", "Ibrahim and Isma\u{2018}il raise the foundations of the House"),
        "StoryIshaqView": .init("olives", "The blessed land, where Ishaq was born"),
        "StoryYaqubView": .init("tents", "The tents of Ya\u{2018}qub, in the land of Canaan"),
        "StoryYusufView": .init("nile", "Egypt, whose stores he was given to keep"),
        "StoryAyyubView": .init("spring", "Strike with your foot: here is cool water"),
        "StoryYunusView": .init("shipNight", "He called out in the darknesses"),
        "StoryMusaEarlyView": .init("palmBank", "The river that carried him as a child"),
        "StoryMusaPharaohView": .init("seaParted", "Each side stood like a great mountain"),
        "StoryHarunView": .init("mountainFire", "Musa went to the mountain, and left Harun with his people"),
        "StoryWildernessView": .init("twelveSprings", "Twelve springs, one for each tribe"),
        "StoryKhidrView": .init("shipAndWall", "The ship, and the wall about to fall"),
        "StoryDawudView": .init("mail", "We made the iron soft for him"),
        "StorySulaymanView": .init("glassHall", "A palace paved with smooth glass"),
        "StoryIlyasView": .init("ruinedColumns", "They called on Ba\u{2018}l, and left the best of creators"),
        "StoryAlyasaView": .init("riverValley", "A land of rivers and olives"),
        "StoryDhulKiflView": .init("riverValley", "Among the patient, and among the best"),
        "StoryZakariyyaView": .init("mihrab", "The prayer chamber where he called on his Lord"),
        "StoryYahyaView": .init("riverValley", "The valley of the Jordan"),
        "StoryMaryamView": .init("palmStream", "A palm, and a stream beneath her"),
        "StoryIsaView": .init("whiteMinaret", "The white minaret, in the east of Damascus"),
        "StoryMuhammadView": .init("hira", "The mountain of light, above Makkah"),
        "StoryIsraeliyyatView": .init("library", "What came from the People of the Book, sifted"),

        "ProphetAdamView": .init("earth", "Made from the earth"), "ProphetIdrisView": .init("wellAndStars", "Raised to a high station"), "ProphetNuhView": .init("ark", "The Ark, on waves like mountains"),
        "ProphetHudView": .init("winds", "The winding dunes of \u{2018}Ad"), "ProphetSalihView": .init("rockHouses", "The carved houses of Thamud"), "ProphetIbrahimView": .init("fire", "O fire, be coolness and safety for Ibrahim"),
        "ProphetLutView": .init("saltPlain", "By the Dead Sea"), "ProphetIsmailView": .init("foundations", "The foundations of the House"), "ProphetIshaqView": .init("olives", "The blessed land"),
        "ProphetYaqubView": .init("tents", "The tents of Ya\u{2018}qub"), "ProphetYusufView": .init("nile", "Egypt, by the river"), "ProphetAyyubView": .init("spring", "Cool water, to wash in and to drink"),
        "ProphetShuaybView": .init("scales", "Weigh with a true scale"), "ProphetMusaView": .init("mountainFire", "He saw a fire on the side of the mountain"), "ProphetHarunView": .init("seaParted", "The road through the sea"),
        "ProphetDhulKiflView": .init("riverValley", "Among the patient"), "ProphetDawudView": .init("mail", "Coats of mail, measured link by link"), "ProphetSulaymanView": .init("glassHall", "The hall of glass"),
        "ProphetIlyasView": .init("ruinedColumns", "Will you call on Ba\u{2018}l?"), "ProphetAlyasaView": .init("riverValley", "Preferred over the worlds"), "ProphetYunusView": .init("shipNight", "The laden ship"),
        "ProphetZakariyaView": .init("mihrab", "Standing in prayer in the chamber"), "ProphetYahyaView": .init("riverValley", "The valley of the Jordan"), "ProphetIsaView": .init("palmStream", "Born by the trunk of a palm"),
        "ProphetMuhammadView": .init("hira", "The mountain of light, above Makkah"),
    ]

    private static let people0: [String: Placed] = [
        "SeerahView": .init("road", "The road from Makkah to Madinah"), "FarewellView": .init("arafah", "The plain of Arafah, where he spoke to them"),
        "WivesView": .init("firstMasjid", "Their rooms opened onto his masjid"), "AhlulBaytView": .init("firstMasjid", "His house and his masjid, side by side"),
        "SahabahView": .init("firstMasjid", "The first masjid: palm trunks for pillars"), "CaliphatesView": .init("crescent", "The lands Islam came to"), "MadhabView": .init("library", "Four schools, one shelf"),
        "AhlusSunnahView": .init("lines", "One way, held to by one generation after another"), "TafsirView": .init("openMushaf", "The Book, and what explains it"), "FiqhAqeedahManhajView": .init("library", "What to believe, what to do, and the way to both"),
        "AqeedahMadhabView": .init("library", "The books of creed"), "CompanionsIntroView": .init("firstMasjid", "Where they learned from him"),
        "CompanionAbuBakrView": .init("hira", "Mountains like the one whose cave held the two of them"), "CompanionUmarView": .init("olives", "The land of Jerusalem, which he came to receive"), "CompanionUthmanView": .init("openMushaf", "The Quran, copied out for every city"),
        "CompanionAliView": .init("palmBank", "Kufah stood by the river and its palms"), "CompanionTenView": .init("tents", "The camp of those who went out with him"), "CompanionKhadijahAishahView": .init("firstMasjid", "The rooms by the masjid"),
        "CompanionFatimahView": .init("palmBank", "The Euphrates, on the way to Karbala"), "CompanionUnclesView": .init("wellAndStars", "The well his uncle gave the pilgrims to drink from"), "CompanionFirstBelieversView": .init("kaabahNight", "Makkah, where they were tested"),
        "CompanionAbuHurayrahView": .init("firstMasjid", "He lived in the shade at the back of the masjid"), "CompanionWomenView": .init("shipNight", "Umm Haram sailed with the first fleet"), "CompanionTabiunView": .init("library", "They learned from those who saw him"),
        "CompanionFourImamsView": .init("library", "Four imams and their books"), "SahabahScholarsView": .init("writing", "The first to write it down and teach it"), "SalafScholarsView": .init("library", "The books of the early imams"),
        "TabariView": .init("writing", "Forty pages a day, it is said"), "IbnTaymiyyahView": .init("whiteMinaret", "Damascus, where he taught and was imprisoned"), "IbnQayyimView": .init("whiteMinaret", "Damascus, in the time of his teacher"),
        "DhahabiView": .init("library", "He wrote the lives of the whole ummah"), "IbnKathirView": .init("openMushaf", "He explained the Quran by the Quran"), "LaterScholarsView": .init("library", "A shelf that is still being added to"),
    ]

    private static let scripture0: [String: Placed] = [
        "PreservationStagesView": .init("hira", "The cave where the first ayahs came down"), "PreservationMemoryView": .init("mihrab", "Recited by heart, night after night"), "PreservationWritingView": .init("writing", "Pen, ink and parchment"),
        "PreservationOrderView": .init("openMushaf", "114 surahs, in the order he taught"), "PreservationScriptView": .init("writing", "A letter, then its dots, then its vowels"), "PreservationManuscriptsView": .init("library", "Leaves from the first century"),
        "PreservationNaskhView": .init("openMushaf", "Whatever ayah We abrogate, We bring one better or like it"), "PreservationClaimsView": .init("library", "The evidence, read slowly"),
        "CompileView": .init("writing", "Zayd gathered it from parchment, stone and memory"), "JuzView": .init("openMushaf", "Thirty parts, for thirty days"), "AhrufView": .init("openMushaf", "Sent down in seven ahruf"), "QiraatView": .init("openMushaf", "One text, recited as he taught it"), "QiraatContradictView": .init("openMushaf", "Readings that explain one another"),
        "TajweedView": .init("openMushaf", "Recite the Quran in measured recitation"), "QuranPillarView": .init("openMushaf", "A Book with no doubt in it"), "QuranRevealedPillarView": .init("hira", "Where it began"), "MuqattaatPillarView": .init("openMushaf", "Letters that open twenty-nine surahs"), "QuranWordsPillarView": .init("openMushaf", "The same few words, page after page"),
        "HadithScienceTermsView": .init("library", "The words the scholars of hadith use"), "HadithScienceBreaksView": .init("road", "A chain with a link missing leads nowhere"), "HadithScienceRijalView": .init("library", "The lives of thousands of narrators"),
        "HadithScienceAhadView": .init("road", "He sent one man, and it was enough"), "HadithScienceFabricationView": .init("scales", "Every report is weighed"), "HadithScienceQudsiView": .init("wellAndStars", "The last third of the night"),
        "HadithScienceGradesView": .init("scales", "Weighed by those who knew the scales"), "HadithScienceOrientalistsView": .init("library", "The manuscripts answer"), "HadithSciencesView": .init("scales", "How a report is weighed"),
        "HadithPreservationView": .init("writing", "Written in his own lifetime"), "HadithRejectorsView": .init("library", "The same men carried both"), "HadithPillarView": .init("library", "The books of the Sunnah"), "QuranSunnahView": .init("openMushaf", "Two revelations, never parted"),
    ]

    private static let practice0: [String: Placed] = [
        "GodPillarView": .init("wellAndStars", "In the creation of the heavens are signs"), "IslamPillarView": .init("kaabahNight", "One House, one direction"), "MuslimPillarView": .init("prayerMat", "One who submits"), "AllahPillarView": .init("wellAndStars", "His signs, for those who look up"),
        "NamesOfAllahPillarView": .init("wellAndStars", "To Him belong the best names"), "ProphetPillarView": .init("firstMasjid", "His masjid, as it was"), "SunnahPillarView": .init("road", "The road he walked"),
        "ShahadahView": .init("mihrab", "The words that open the door"), "SalahView": .init("prayerMat", "Five times a day"), "SawmView": .init("crescent", "Fast when you see it"), "ZakahView": .init("scales", "A known right in their wealth"), "HajjView": .init("arafah", "The plain of Arafah"),
        "GodView": .init("wellAndStars", "The first of the six"), "AngelsView": .init("wellAndStars", "Believed in without being seen"), "BooksView": .init("openMushaf", "The last of the books, guarding those before it"), "ProphetsView": .init("lines", "From Nuh to Muhammad, one call"),
        "DayView": .init("scales", "The weighing on that Day is true"), "QadarView": .init("writing", "The pens are lifted and the pages are dry"), "RububiyyahView": .init("earth", "He made it, and He runs it"), "UluhiyyahView": .init("prayerMat", "To Him alone"), "AsmaSifatView": .init("wellAndStars", "There is nothing like Him"),
        "FivePillarsOverviewView": .init("kaabahNight", "Islam is built on five"), "SixPillarsOverviewView": .init("wellAndStars", "Six things the heart holds"), "ThreePillarsOverviewView": .init("mihrab", "Islam, iman and ihsan"), "HolyMosquesOverviewView": .init("aqsa", "One of the three masjids"),
        "HaramView": .init("kaabahNight", "The first House set up for mankind"), "NabawiView": .init("firstMasjid", "As it stood in his time"), "AqsaView": .init("aqsa", "The land We have blessed"),
        "WudhuView": .init("ablution", "Water before prayer"), "GhuslView": .init("ablution", "Water to every part"), "TayammumView": .init("winds", "Clean earth, when there is no water"), "JumuahView": .init("mihrab", "The day of gathering"), "AdhanOtherView": .init("whiteMinaret", "The call from a high place"), "IqamahView": .init("mihrab", "The rows are about to stand"),
        "TakbiratView": .init("crescent", "Allahu akbar, on the days of Eid"), "HijriCalendarView": .init("crescent", "New moons are markers of time"), "SacredMonthsView": .init("crescent", "Four of them are sacred"), "MoonSightingView": .init("crescent", "Fast when you see it"),
        "TawhidView": .init("lines", "The first call of every messenger"), "SalafiyyahView": .init("lines", "The way of the first generations"), "ShirkView": .init("ruinedColumns", "What was worshipped, and could not help itself"), "KufrView": .init("road", "A road left"), "BidahView": .init("road", "He left us on a clear road"), "MawlidView": .init("firstMasjid", "Loving him is following him"), "EvilEyeView": .init("palmBank", "Ask for blessing when something pleases you"),
        "HowToPrayView": .init("prayerMat", "Pray as you have seen me pray"), "HowToFastView": .init("crescent", "From dawn until the night"), "HowToZakahView": .init("scales", "One part in forty"), "HowToHajjView": .init("arafah", "Hajj is Arafah"), "HowToUmrahView": .init("kaabahNight", "Seven times round the House"),
        "AwrahView": .init("prayerMat", "Dressed to stand before Him"), "RawatibView": .init("prayerMat", "Twelve a day, and a house in Paradise"), "WitrView": .init("wellAndStars", "The odd one that ends the night"), "TahajjudView": .init("wellAndStars", "When people sleep"), "DuhaView": .init("palmBank", "When the morning has grown hot"), "TaraweehView": .init("mihrab", "The nights of Ramadan"),
        "JanazahView": .init("graves", "Every soul will taste death"), "IstikharahView": .init("road", "Ask Him which way"), "KhutbahView": .init("mihrab", "The minbar, on a Friday"), "TravelPrayerView": .init("seaRoad", "On the road, two in place of four"), "CombinePrayersView": .init("seaRoad", "A mercy for whoever needs it"), "PlanePrayerView": .init("crescent", "Wherever you turn"),
        "SickPrayerView": .init("prayerMat", "As you are able"), "MissedPrayerView": .init("prayerMat", "Pray it when you remember"), "SujudSahwView": .init("prayerMat", "Two prostrations for what was forgotten"), "VoluntaryFastsView": .init("crescent", "The full moon\u{2019}s days, and more"), "ItikafView": .init("mihrab", "Ten nights with nothing else to do"),
        "ZakatFitrView": .init("crescent", "Before the Eid prayer"), "UdhiyahView": .init("crescent", "The tenth of Dhul-Hijjah"), "BecomeMuslimView": .init("road", "The first step"), "TawbahView": .init("spring", "The door is open"), "MakeDuaView": .init("wellAndStars", "Call on Me, and I will answer you"),
        "RuqyahView": .init("openMushaf", "A healing and a mercy"), "EvilEyeGuideView": .init("palmBank", "Say: Allahumma barik"),
    ]

    /// The scene of a sunnah, by the raw name of its group.
    static let sunnahs: [String: Placed] = [
        "On waking": .init("palmBank", "The first light"), "WuDu and cleanliness": .init("ablution", "Purity is half of faith"), "Dress, home and going out": .init("tents", "Leaving home, and coming back to it"),
        "Prayer and the masjid": .init("firstMasjid", "The masjid he prayed in"), "Eating and drinking": .init("palmStream", "Dates and water"), "Speech and company": .init("tents", "Good words, and good company"), "Through the day": .init("olives", "Remembrance, whatever the hour"),
        "Fasting, charity and Friday": .init("crescent", "The days of the month"), "Travel, Eid and family": .init("seaRoad", "On the road"), "Evening and sleep": .init("wellAndStars", "When the night comes in"),
    ]
}
#endif
