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
    static func placed(for article: String) -> Placed? {
        if let own = opening[article] { return own }
        // The generated pages of the signs libraries: a scene of its own, or its group's.
        if article.hasPrefix("Prophecy-") {
            let id = String(article.dropFirst(9))
            return prophecies[id] ?? PropheciesView.entries.first { $0.id == id }.flatMap { prophecyGroups["\($0.group)"] }
        }
        if article.hasPrefix("ProphetMiracle-") {
            let id = String(article.dropFirst(15))
            return prophetMiracles[id] ?? ProphetMiraclesView.entries.first { $0.id == id }.flatMap { prophetMiracleGroups["\($0.group)"] }
        }
        if article.hasPrefix("Miracle-") {
            let slug = String(article.dropFirst(8))
            return quranMiracles[slug] ?? MiraclesStore.shared.article(slug: slug).flatMap { quranMiracleFields[$0.category.rawValue] }
        }
        return nil
    }

    static let opening: [String: Placed] = stories0.merging(people0) { a, _ in a }.merging(scripture0) { a, _ in a }.merging(practice0) { a, _ in a }.merging(proofs0) { a, _ in a }

    private static let stories0: [String: Placed] = [
        "StoryProphetsView": .init("lines", "A line of messengers, each with one message"),
        "StoryIntroView": .init("lines", "Told in the Quran to make the heart firm"),
        "StoryFamilyView": .init("tents", "Families of the desert, from whom the prophets came"),
        "StoryNationsView": .init("ruinedColumns", "Travel the earth and see how they ended"),
        "StoryAdamView": .init("earth", "From the earth He made us, and to it we return"),
        "StoryIdrisView": .init("nightSky", "Raised to a high station"),
        "StoryNuhView": .init("ark", "It sailed with them among waves like mountains"),
        "StoryHudView": .init("winds", "Al-Aḥqāf, the winding dunes of ʿĀd"),
        "StorySalihView": .init("rockHouses", "Al-Ḥijr: houses carved in the mountains"),
        "StoryShuaybView": .init("scales", "Give full measure, and weigh with a true scale"),
        "StoryIbrahimView": .init("starMoonSun", "The star, the moon and the sun: all of them set"),
        "StoryLutView": .init("saltPlain", "The lowest ground on earth, by the Dead Sea"),
        "StoryKabahView": .init("foundations", "Ibrāhīm and Ismāʿīl raise the foundations of the House"),
        "StoryIshaqView": .init("olives", "The blessed land, where Isḥāq was born"),
        "StoryYaqubView": .init("tents", "The tents of Yaʿqūb, in the land of Canaan"),
        "StoryYusufView": .init("nile", "Egypt, whose stores he was given to keep"),
        "StoryAyyubView": .init("spring", "Strike with your foot: here is cool water"),
        "StoryYunusView": .init("shipNight", "He called out in the darknesses"),
        "StoryMusaEarlyView": .init("palmBank", "The river that carried him as a child"),
        "StoryMusaPharaohView": .init("seaParted", "Each side stood like a great mountain"),
        "StoryHarunView": .init("mountainFire", "Mūsā went to the mountain, and left Hārūn with his people"),
        "StoryWildernessView": .init("twelveSprings", "Twelve springs, one for each tribe"),
        "StoryKhidrView": .init("shipAndWall", "The ship, and the wall about to fall"),
        "StoryDawudView": .init("mail", "We made the iron soft for him"),
        "StorySulaymanView": .init("glassHall", "A palace paved with smooth glass"),
        "StoryIlyasView": .init("ruinedColumns", "They called on Baʿl, and left the best of creators"),
        "StoryAlyasaView": .init("riverValley", "A land of rivers and olives"),
        "StoryDhulKiflView": .init("riverValley", "Among the patient, and among the best"),
        "StoryZakariyyaView": .init("mihrab", "The prayer chamber where he called on his Lord"),
        "StoryYahyaView": .init("riverValley", "The valley of the Jordan"),
        "StoryMaryamView": .init("palmStream", "A palm, and a stream beneath her"),
        "StoryIsaView": .init("whiteMinaret", "The white minaret, in the east of Damascus"),
        "StoryMuhammadView": .init("hira", "The mountain of light, above Makkah"),
        "StoryIsraeliyyatView": .init("library", "What came from the People of the Book, sifted"),

        "ProphetAdamView": .init("earth", "Made from the earth"), "ProphetIdrisView": .init("nightSky", "Raised to a high station"), "ProphetNuhView": .init("ark", "The Ark, on waves like mountains"),
        "ProphetHudView": .init("winds", "The winding dunes of ʿĀd"), "ProphetSalihView": .init("rockHouses", "The carved houses of Thamūd"), "ProphetIbrahimView": .init("fire", "O fire, be coolness and safety for Ibrāhīm"),
        "ProphetLutView": .init("saltPlain", "By the Dead Sea"), "ProphetIsmailView": .init("foundations", "The foundations of the House"), "ProphetIshaqView": .init("olives", "The blessed land"),
        "ProphetYaqubView": .init("tents", "The tents of Yaʿqūb"), "ProphetYusufView": .init("nile", "Egypt, by the river"), "ProphetAyyubView": .init("spring", "Cool water, to wash in and to drink"),
        "ProphetShuaybView": .init("scales", "Weigh with a true scale"), "ProphetMusaView": .init("mountainFire", "He saw a fire on the side of the mountain"), "ProphetHarunView": .init("seaParted", "The road through the sea"),
        "ProphetDhulKiflView": .init("riverValley", "Among the patient"), "ProphetDawudView": .init("mail", "Coats of mail, measured link by link"), "ProphetSulaymanView": .init("glassHall", "The hall of glass"),
        "ProphetIlyasView": .init("ruinedColumns", "Will you call on Baʿl?"), "ProphetAlyasaView": .init("riverValley", "Preferred over the worlds"), "ProphetYunusView": .init("shipNight", "The laden ship"),
        "ProphetZakariyaView": .init("mihrab", "Standing in prayer in the chamber"), "ProphetYahyaView": .init("riverValley", "The valley of the Jordan"), "ProphetIsaView": .init("palmStream", "Born by the trunk of a palm"),
        "ProphetMuhammadView": .init("hira", "The mountain of light, above Makkah"),
    ]

    private static let people0: [String: Placed] = [
        "SeerahView": .init("road", "The road from Makkah to Madinah"), "FarewellView": .init("arafah", "The plain of ʿArafah, where he spoke to them"),
        "WivesView": .init("firstMasjid", "Their rooms opened onto his masjid"), "ProphetChildrenView": .init("homestead", "A family home"), "AhlulBaytView": .init("firstMasjid", "His house and his masjid, side by side"),
        "SahabahView": .init("firstMasjid", "The first masjid: palm trunks for pillars"), "CaliphatesView": .init("crescent", "The lands Islam came to"), "MadhabView": .init("library", "Four schools, one shelf"),
        "AhlusSunnahView": .init("lines", "One way, held to by one generation after another"), "TafsirView": .init("openMushaf", "The Book, and what explains it"), "FiqhAqeedahManhajView": .init("library", "What to believe, what to do, and the way to both"),
        "AqeedahMadhabView": .init("library", "The books of creed"), "CompanionsIntroView": .init("firstMasjid", "Where they learned from him"),
        "CompanionAbuBakrView": .init("hira", "Mountains like the one whose cave held the two of them"), "CompanionUmarView": .init("olives", "The land of Jerusalem, which he came to receive"), "CompanionUthmanView": .init("openMushaf", "The Quran, copied out for every city"),
        "CompanionAliView": .init("palmBank", "Kūfah stood by the river and its palms"), "CompanionTenView": .init("tents", "The camp of those who went out with him"), "CompanionKhadijahAishahView": .init("firstMasjid", "The rooms by the masjid"),
        "CompanionFatimahView": .init("palmBank", "The Euphrates, on the way to Karbalāʾ"), "CompanionUnclesView": .init("nightWell", "The well his uncle gave the pilgrims to drink from"), "CompanionFirstBelieversView": .init("oldMakkah", "Makkah, where they were tested"),
        "CompanionAbuHurayrahView": .init("firstMasjid", "He lived in the shade at the back of the masjid"), "CompanionWomenView": .init("shipNight", "Umm Ḥarām sailed with the first fleet"), "CompanionTabiunView": .init("library", "They learned from those who saw him"),
        "CompanionFourImamsView": .init("library", "Four imāms and their books"), "SahabahScholarsView": .init("writing", "The first to write it down and teach it"), "SalafScholarsView": .init("library", "The books of the early imāms"),
        "TabariView": .init("writing", "Forty pages a day, it is said"), "IbnTaymiyyahView": .init("whiteMinaret", "Damascus, where he taught and was imprisoned"), "IbnQayyimView": .init("whiteMinaret", "Damascus, in the time of his teacher"),
        "DhahabiView": .init("library", "He wrote the lives of the whole ummah"), "IbnKathirView": .init("openMushaf", "He explained the Quran by the Quran"), "LaterScholarsView": .init("library", "A shelf that is still being added to"),
    ]

    private static let scripture0: [String: Placed] = [
        "PreservationStagesView": .init("hira", "The cave where the first āyahs came down"), "PreservationMemoryView": .init("mihrab", "Recited by heart, night after night"), "PreservationWritingView": .init("writing", "Pen, ink and parchment"),
        "PreservationOrderView": .init("openMushaf", "114 sūrahs, in the order he taught"), "PreservationScriptView": .init("writing", "A letter, then its dots, then its vowels"), "PreservationManuscriptsView": .init("library", "Leaves from the first century"),
        "PreservationNaskhView": .init("openMushaf", "Whatever āyah We abrogate, We bring one better or like it"), "PreservationClaimsView": .init("library", "The evidence, read slowly"),
        "CompileView": .init("writing", "Zayd gathered it from parchment, stone and memory"), "JuzView": .init("openMushaf", "Thirty parts, for thirty days"), "AhrufView": .init("openMushaf", "Sent down in seven aḥruf"), "QiraatView": .init("openMushaf", "One text, recited as he taught it"), "QiraatContradictView": .init("openMushaf", "Readings that explain one another"),
        "TajweedView": .init("openMushaf", "Recite the Quran in measured recitation"), "QuranPillarView": .init("openMushaf", "A Book with no doubt in it"), "QuranRevealedPillarView": .init("hira", "Where it began"), "MuqattaatPillarView": .init("openMushaf", "Letters that open twenty-nine sūrahs"), "QuranWordsPillarView": .init("openMushaf", "The same few words, page after page"),
        "HadithScienceTermsView": .init("library", "The words the scholars of hadith use"), "HadithScienceBreaksView": .init("road", "A chain with a link missing leads nowhere"), "HadithScienceRijalView": .init("library", "The lives of thousands of narrators"),
        "HadithScienceAhadView": .init("road", "He sent one man, and it was enough"), "HadithScienceFabricationView": .init("scales", "Every report is weighed"), "HadithScienceQudsiView": .init("nightSky", "The last third of the night"),
        "HadithScienceGradesView": .init("scales", "Weighed by those who knew the scales"), "HadithScienceOrientalistsView": .init("library", "The manuscripts answer"), "HadithSciencesView": .init("scales", "How a report is weighed"),
        "HadithPreservationView": .init("writing", "Written in his own lifetime"), "HadithRejectorsView": .init("library", "The same men carried both"), "HadithPillarView": .init("library", "The books of the Sunnah"), "QuranSunnahView": .init("openMushaf", "Two revelations, never parted"),
    ]

    private static let practice0: [String: Placed] = [
        "GodPillarView": .init("nightSky", "In the creation of the heavens are signs"), "IslamPillarView": .init("kaabahNight", "One House, one direction"), "MuslimPillarView": .init("prayerMat", "One who submits"), "AllahPillarView": .init("nightSky", "His signs, for those who look up"),
        "NamesOfAllahPillarView": .init("nightSky", "The heavens He raised"), "ProphetPillarView": .init("firstMasjid", "His masjid, as it was"), "SunnahPillarView": .init("road", "The road he walked"),
        "ShahadahView": .init("mihrab", "The words that open the door"), "SalahView": .init("prayerMat", "Five times a day"), "SawmView": .init("crescent", "Fast when you see it"), "ZakahView": .init("scales", "A known right in their wealth"), "HajjView": .init("arafah", "The plain of ʿArafah"),
        "GodView": .init("nightSky", "The first of the six"), "AngelsView": .init("nightSky", "Believed in without being seen"), "BooksView": .init("openMushaf", "The last of the books, guarding those before it"), "ProphetsView": .init("lines", "From Nūḥ to Muḥammad, one call"),
        "DayView": .init("scales", "The weighing on that Day is true"), "QadarView": .init("writing", "The pens are lifted and the pages are dry"), "RububiyyahView": .init("earth", "He made it, and He runs it"), "UluhiyyahView": .init("prayerMat", "To Him alone"), "AsmaSifatView": .init("nightSky", "The heavens He raised"),
        "FivePillarsOverviewView": .init("kaabahNight", "Islam is built on five"), "SixPillarsOverviewView": .init("nightSky", "Six things the heart holds"), "ThreePillarsOverviewView": .init("mihrab", "Islam, īmān and iḥsān"), "HolyMosquesOverviewView": .init("aqsa", "One of the three masjids"),
        "HaramView": .init("kaabahNight", "The first House set up for mankind"), "NabawiView": .init("firstMasjid", "As it stood in his time"), "AqsaView": .init("aqsa", "The land We have blessed"),
        "WudhuView": .init("ablution", "Water before prayer"), "GhuslView": .init("ablution", "Water to every part"), "TayammumView": .init("winds", "Clean earth, when there is no water"), "JumuahView": .init("mihrab", "The day of gathering"), "AdhanOtherView": .init("whiteMinaret", "The call from a high place"), "IqamahView": .init("mihrab", "The rows are about to stand"),
        "TakbiratView": .init("crescent", "Allāhu akbar, on the days of ʿĪd"), "HijriCalendarView": .init("crescent", "New moons are markers of time"), "SacredMonthsView": .init("crescent", "Four of them are sacred"), "MoonSightingView": .init("crescent", "Fast when you see it"),
        "TawhidView": .init("lines", "The first call of every messenger"), "SalafiyyahView": .init("lines", "The way of the first generations"), "ShirkView": .init("ruinedColumns", "What was worshipped, and could not help itself"), "KufrView": .init("road", "A road left"), "BidahView": .init("road", "He left us on a clear road"), "MawlidView": .init("firstMasjid", "Loving him is following him"), "EvilEyeView": .init("palmBank", "Ask for blessing when something pleases you"),
        "HowToPrayView": .init("prayerMat", "Pray as you have seen me pray"), "HowToFastView": .init("crescent", "From dawn until the night"), "HowToZakahView": .init("scales", "One part in forty"), "HowToHajjView": .init("arafah", "Ḥajj is ʿArafah"), "HowToUmrahView": .init("kaabahNight", "Seven times round the House"),
        "AwrahView": .init("prayerMat", "Dressed to stand before Him"), "RawatibView": .init("prayerMat", "Twelve a day, and a house in Paradise"), "WitrView": .init("nightSky", "The odd one that ends the night"), "TahajjudView": .init("nightSky", "When people sleep"), "DuhaView": .init("palmBank", "When the morning has grown hot"), "TaraweehView": .init("mihrab", "The nights of Ramaḍān"),
        "JanazahView": .init("graves", "Every soul will taste death"), "IstikharahView": .init("road", "Ask Him which way"), "KhutbahView": .init("mihrab", "The minbar, on a Friday"), "TravelPrayerView": .init("seaRoad", "On the road, two in place of four"), "CombinePrayersView": .init("seaRoad", "A mercy for whoever needs it"), "PlanePrayerView": .init("crescent", "Wherever you turn"),
        "SickPrayerView": .init("prayerMat", "As you are able"), "MissedPrayerView": .init("prayerMat", "Pray it when you remember"), "SujudSahwView": .init("prayerMat", "Two prostrations for what was forgotten"), "VoluntaryFastsView": .init("crescent", "The full moon\u{2019}s days, and more"), "ItikafView": .init("mihrab", "Ten nights with nothing else to do"),
        "ZakatFitrView": .init("crescent", "Before the ʿĪd prayer"), "UdhiyahView": .init("crescent", "The tenth of Dhul-Ḥijjah"), "BecomeMuslimView": .init("road", "The first step"), "TawbahView": .init("spring", "The door is open"), "MakeDuaView": .init("nightSky", "Call on Me, and I will answer you"),
        "RuqyahView": .init("openMushaf", "A healing and a mercy"), "EvilEyeGuideView": .init("palmBank", "Say: Allāhumma bārik"),
    ]

    /// The scene of a sunnah, by the raw name of its group.
    static let sunnahs: [String: Placed] = [
        "On waking": .init("palmBank", "The first light"), "Wuḍūʾ and cleanliness": .init("ablution", "Purity is half of faith"), "Dress, home and going out": .init("tents", "Leaving home, and coming back to it"),
        "Prayer and the masjid": .init("firstMasjid", "The masjid he prayed in"), "Eating and drinking": .init("palmStream", "Dates and water"), "Speech and company": .init("tents", "Good words, and good company"), "Through the day": .init("olives", "Remembrance, whatever the hour"),
        "Fasting, charity and Friday": .init("crescent", "The days of the month"), "Travel, ʿĪd and family": .init("seaRoad", "On the road"), "Evening and sleep": .init("nightSky", "When the night comes in"),
    ]

    /// The scene of one sunnah, by its page's id: the painting that suits its own subject, and none over more than a
    /// few pages. `sunnahs` stands in for a page added without one.
    static let sunnahPages: [String: Placed] = [
        "waking-praise": .init("morningWindow", "Awake again, by His mercy"), "waking-knots": .init("dawn", "Three knots, undone before the day"),
        "waking-face-ayat": .init("nightSky", "The end of Āl ʿImrān, under the night sky"), "waking-siwak": .init("ablution", "The mouth cleaned before the night prayer"),
        "waking-wash-hands": .init("ablution", "Three times, before they go into the vessel"), "waking-istinthar": .init("ablution", "Water in and out, three times"),
        "waking-morning-adhkar": .init("dawn", "Morning has come, and the kingdom is Allah’s"),
        "siwak-every-wudu": .init("ablution", "With every wuḍūʾ, and before every prayer"), "wudu-bismillah": .init("ablution", "His name, before the water"),
        "wudu-right-first": .init("ablution", "The right hand first"), "wudu-thorough": .init("nightWell", "In the cold, and in a hurry too"),
        "wudu-testimony": .init("spring", "Eight gates, opened"), "wudu-two-rakahs": .init("prayerMat", "Two rakʿahs after each wuḍūʾ"),
        "wudu-each-prayer": .init("spring", "Fresh water for each prayer"), "wiping-khuff": .init("road", "A day and a night at home, three on a journey"),
        "fitrah-grooming": .init("morningWindow", "Clean, and cared for"),
        "home-bismillah": .init("homeDoor", "His name at the door"), "home-salam": .init("homeDoor", "As-salāmu ʿalaykum, to whoever is home"),
        "leaving-home-dua": .init("homeDoor", "In the name of Allah, I rely on Allah"), "right-shoe": .init("garments", "The right first on, the left first off"),
        "white-clothes": .init("garments", "The purest of our garments"), "new-garment": .init("garments", "Praise to the One who clothed me"),
        "privy-dua": .init("homeDoor", "Words going in, and a word coming out"), "perfume": .init("meadow", "Light to carry, and sweet in smell"),
        "dye-grey": .init("morningWindow", "Henna or katam, but not black"), "izar-length": .init("garments", "Mid-shin, and the ankle at most"),
        "adhan-answer": .init("adhan", "Line by line, with the caller"), "adhan-iqamah-dua": .init("adhan", "The minutes between the two calls"),
        "walk-calmly": .init("masjidGate", "Walk, and do not run"), "masjid-enter": .init("masjidGate", "Open for me the doors of Your mercy"),
        "after-salah-dhikr": .init("prayerHall", "Stay a little, once the salām is given"), "sit-until-sunrise": .init("dawn", "From Fajr until the sun is up"),
        "rawatib": .init("prayerHall", "Twelve a day, and a house in Paradise"), "fajr-two": .init("dawn", "Better than the world and everything in it"),
        "sunnah-at-home": .init("prayerMat", "A share of prayer for your house"), "duha": .init("sunRoad", "When the sun is well up"),
        "witr": .init("nightSky", "The odd one that closes the night"), "night-prayer": .init("nightSky", "The best prayer after the obligatory"),
        "sutrah": .init("prayerMat", "Something in front of you, and close"), "istiftah": .init("mihrab", "Between the takbīr and al-Fātiḥah"),
        "dua-in-sujud": .init("prayerMat", "The nearest a servant comes to his Lord"), "amin": .init("prayerHall", "Every voice in the masjid, together"),
        "straight-rows": .init("prayerHall", "Shoulder to shoulder, the first row first"), "sujud-tilawah": .init("openMushaf", "At an āyah of sajdah"),
        "sujud-shukr": .init("prayerMat", "Down in thanks, when good news comes"), "before-maghrib": .init("adhan", "Between the Maghrib adhān and the iqāmah"),
        "four-before-asr": .init("sundial", "After the Asr adhān, before the prayer"),
        "eat-bismillah-right": .init("spread", "What is nearest to you"), "forgot-bismillah": .init("spread", "At its beginning and its end"),
        "eat-together": .init("spread", "Gather over the food"), "lick-fingers": .init("spread", "Nothing of the meal is wasted"),
        "no-faulting-food": .init("spread", "He ate it, or he left it"), "praise-after-eating": .init("datesAndWater", "Al-ḥamdu li-llāh, with the last mouthful"),
        "drink-sips": .init("datesAndWater", "Three draughts, and a breath between"), "third-stomach": .init("datesAndWater", "A few mouthfuls are enough"),
        "host-dua": .init("majlis", "A duʿāʾ left behind for the host"), "drink-sitting": .init("palmStream", "Sitting is better, standing is allowed"),
        "not-reclining": .init("majlis", "Sit up to the food"), "ajwa-dates": .init("palmBank", "Seven, first thing in the morning"), "honey-nigella": .init("meadow", "Two cures he named"),
        "talbinah": .init("sickroom", "It rests the heart of the sick"), "zamzam": .init("kaabahDay", "For whatever it is drunk for"),
        "milk-dua": .init("tents", "Bless us in it, and give us more of it"), "olive-oil": .init("olives", "From a blessed tree"),
        "istidhan": .init("homeDoor", "Ask three times, then go back"), "spread-salam": .init("market", "To those you know, and those you do not"),
        "smile": .init("meadow", "A cheerful face is charity"), "handshake": .init("majlis", "Forgiven before they part"), "sneeze": .init("majlis", "Praise, mercy, and a duʿāʾ in return"),
        "yawn": .init("majlis", "Held back, and the mouth covered"), "sit-where-it-ends": .init("majlis", "Take the open place"),
        "kaffarat-majlis": .init("majlis", "The last words before you rise"), "visit-sick": .init("sickroom", "Seven times, at the bedside"),
        "say-good-or-silent": .init("stillLake", "Good words, or quiet"), "gifts": .init("market", "However small"), "silat-rahim": .init("homestead", "Even with those who cut you off"),
        "honour-guest-neighbour": .init("tents", "A generous welcome"), "tell-love": .init("meadow", "I love you for the sake of Allah"),
        "jazakallah": .init("lampRow", "May Allah reward you with good"), "dua-absent": .init("lampRow", "And for you the same"),
        "hundred-tahlil": .init("sunRoad", "A guard until the evening"), "hundred-tasbih": .init("seaRoad", "Even if they were like the foam of the sea"),
        "daily-istighfar": .init("rainMercy", "More than seventy times a day"), "anger-refuge": .init("stillLake", "Seek refuge, and sit down"),
        "calamity-dua": .init("stillLake", "To Allah we belong"), "yunus-dua": .init("shipNight", "There is no god but You"),
        "rain-wind-dua": .init("rainClouds", "A beneficial downpour, O Allah"), "rooster-donkey": .init("homestead", "When the rooster crows, ask"),
        "seeing-afflicted": .init("rainMercy", "Praise Him, quietly"), "new-moon-dua": .init("crescent", "My Lord and yours is Allah"),
        "market-dua": .init("market", "His name where people are busiest"), "remove-harm": .init("road", "A branch moved aside"), "first-fruits": .init("orchard", "The first of the season"),
        "fast-monday-thursday": .init("datesAndWater", "Two days a week"), "white-days": .init("moonRow", "When the moon is full"),
        "six-shawwal": .init("crescent", "Six more, after Ramaḍān"), "arafah-ashura": .init("arafah", "The ninth of Dhul-Ḥijjah"), "suhur": .init("dawn", "A blessing in it, close to Fajr"),
        "hasten-iftar": .init("datesAndWater", "At sunset, without delay"), "daily-charity": .init("coins", "A little, every morning"),
        "friday": .init("firstMasjid", "Go early, and listen"), "fast-shaban": .init("moonRow", "The month before Ramaḍān"),
        "ten-dhul-hijjah": .init("arafah", "The best ten days for good deeds"), "fast-muharram": .init("crescent", "The first month of the year"),
        "itikaf-laylat-qadr": .init("lanterns", "The last ten, kept awake"), "umrah-ramadan": .init("kaabahNight", "Counted like a Ḥajj"),
        "travel-duas": .init("aboveClouds", "Glory be to Him who subjected this to us"), "return-two-rakahs": .init("masjidGate", "The masjid before the house"),
        "eid-sunnahs": .init("lanterns", "The takbīr, and a different road home"), "udhiyah": .init("crescent", "The month of the sacrifice"),
        "walimah-dua": .init("lanterns", "A feast, even with one sheep"), "aqiqah": .init("homestead", "On the seventh day"),
        "tahnik-names": .init("palmBank", "A softened date, and a good name"), "follow-janazah": .init("graves", "Stay until the burial is done"),
        "visit-graves": .init("graves", "They remind you of death"),
        "evening-adhkar": .init("lastLight", "As the evening comes in"), "sleep-early": .init("eveningTown", "After Isha, the day is closed"),
        "sleep-wudu-right-side": .init("bedNight", "Wuḍūʾ first, then the right side"), "dust-the-bed": .init("bedNight", "Three times, with His name"),
        "ayat-kursi-sleep": .init("fortress", "A guardian until the morning"), "three-quls-sleep": .init("openMushaf", "Al-Ikhlāṣ, al-Falaq and an-Nās"),
        "baqarah-last-two": .init("openMushaf", "Two āyahs that suffice for a night"), "tasbih-before-sleep": .init("bedNight", "Better than a servant"),
        "bismika-amutu": .init("bedNight", "In Your name I die and I live"), "mulk-at-night": .init("nightSky", "Thirty āyahs that plead for their companion"),
        "waking-at-night-dua": .init("bedNight", "Say the words, then ask"), "cover-vessels": .init("eveningTown", "The doors shut, and the lamps out"),
        "no-prone-sleeping": .init("bedNight", "On your side, not on your face"), "bad-dream": .init("stillLake", "It will not harm you"),
    ]

    // Proving Islam, the Domino Process and Refuting Religions.
    private static let proofs0: [String: Placed] = [
        "ProvingCaseView": .init("scales", "Every strand, weighed together"), "ProvingFingerprintView": .init("library", "Every shelf holds the errors of its age"),
        "ProvingProphetView": .init("hira", "Where a trusted man of forty was given a message"), "ProvingContinuationView": .init("lines", "One messenger after another, one call"),
        "ProvingStylometryView": .init("writing", "Two voices, set side by side"), "ProvingPreservationView": .init("openMushaf", "Recited today as it was recited then"),
        "ProvingIjazView": .init("openMushaf", "One sūrah like it, if you can"), "ProvingScienceView": .init("telescope", "We will show them Our signs in the horizons"),
        "ProvingProphecyView": .init("ctesiphon", "Ctesiphon, promised to men digging a trench"), "ProvingSourcesView": .init("temple", "Egypt, whose words no one alive could read"),
        "ProvingBibleView": .init("library", "The earlier scriptures, read for what they say of him"), "ProvingScriptureView": .init("writing", "The books before it, confirmed and corrected"),
        "ProvingEthicsView": .init("scales", "Be just; that is nearer to righteousness"), "ProvingJesusView": .init("olives", "The land where ʿĪsā taught, among its olive trees"),
        "ProvingGodView": .init("galaxies", "Were they created by nothing?"), "ProvingQuestionsView": .init("forkRoads", "Each explanation has somewhere to lead"),
        "ProvingClosingView": .init("road", "A road, and an invitation to walk it"), "DominoIntroView": .init("dominoes", "Push the first, and see where they stop"),
        "DominoRealityView": .init("earth", "A world that did not have to exist"), "DominoCreatorView": .init("galaxies", "This universe, out of countless possible ones"),
        "DominoOneView": .init("nightSky", "One order, in all of it"), "DominoWorldviewsView": .init("forkRoads", "Three places people stop"),
        "DominoRevelationView": .init("mountainFire", "Would the One who made us never speak?"), "DominoTestView": .init("scales", "One fair standard for every claim"),
        "DominoChristianityView": .init("library", "A shelf of books, and councils over them"), "DominoIslamView": .init("dominoes", "The last one, and what they all fall on"),
        "DominoDawahView": .init("road", "Say it with wisdom, and walk with them"), "ReligionsMethodView": .init("scales", "Produce your proof, if you should be truthful"),
        "ReligionsOneView": .init("lines", "One religion, in every age"), "ReligionsPluralismView": .init("forkRoads", "One straight path, and others that leave it"),
        "ReligionsSecularismView": .init("forkRoads", "Who says which way is right?"), "ReligionsSikhismView": .init("riverValley", "The land of the five rivers"),
        "ReligionsZoroastrianismView": .init("fire", "The flame, honoured in every fire temple"), "ReligionsEastAsiaView": .init("seaRoad", "The sea road to the ports of China"),
        "ReligionsNewProphetsView": .init("forkRoads", "Paths that leave the road after its last sign"), "ReligionsYahwehView": .init("mountainFire", "The mountain where Mūsā was spoken to"),
        "ReligionsFatherView": .init("olives", "The land where the word was used"), "ChristianityAnswerView": .init("olives", "The land where ʿĪsā taught, among its olive trees"),
        "JudaismAnswerView": .init("bareMountain", "The mountain country where the Torah was given"), "HinduismAnswerView": .init("riverValley", "The great rivers of the East"),
        "PaganismAnswerView": .init("ruinedColumns", "What was worshipped, and could not help itself"), "BuddhismAnswerView": .init("riverValley", "The river plains where the Buddha taught"),
        "AtheismAnswerView": .init("galaxies", "Look again: do you see any breaks?"), "ShiaAnswerView": .init("palmBank", "The Euphrates, on the way to Karbalāʾ"),
        "SufismAnswerView": .init("prayerMat", "Nearness to Him, by what He made law"),
    ]

    /// The scene of a prophecy by its id, and of the rest by their group.
    static let prophecies: [String: Placed] = [
        "byzantines": .init("walls", "Constantinople, with Persia camped across the water"), "abu-lahab": .init("oldMakkah", "Makkah, where he heard it recited"),
        "return-to-makkah": .init("oldMakkah", "The city he was promised he would see again"), "badr-assembly": .init("nightWell", "The wells of Badr, the night before"),
        "hudaybiyah-victory": .init("road", "The road home, and a sūrah on the way"), "enter-masjid-haram": .init("oldMakkah", "You will surely enter the Sacred Mosque"),
        "protected-from-people": .init("tents", "He put his head out of the tent, and sent his guards away"), "promise-of-succession": .init("crescent", "After their fear, security"),
        "challenge-never-met": .init("openMushaf", "One sūrah like it"), "quran-preserved": .init("openMushaf", "We will be its guardian"), "kawthar-abtar": .init("oldMakkah", "Makkah, where they mocked him"),
        "one-of-two-groups": .init("road", "The caravan road along the coast"), "promised-spoils": .init("road", "From the tree, to all that was promised"), "nasr-crowds": .init("arafah", "They came in, in crowds"),
        "sanaa-hadramawt": .init("winds", "The sands between Ṣanʿāʾ and Ḥaḍramawt"), "security-hira": .init("road", "A road with nothing on it to fear"), "trench-rock": .init("trench", "The rock that would not break"),
        "after-the-trench": .init("trench", "They will not attack us after this"), "chosroes-torn": .init("ctesiphon", "The hall of the Persian kings"), "end-of-empires": .init("ctesiphon", "No Chosroes after him"),
        "white-palace": .init("ctesiphon", "The great arch, in the city of the White Palace"), "yemen-sham-iraq": .init("olives", "Shām, one of the three lands"), "egypt-conquest": .init("nile", "Be good to its people"),
        "umm-haram-sea": .init("shipNight", "Sailing the sea like kings on thrones"), "persia-faith": .init("nightSky", "Though it were as far as the Pleiades"), "turks-mongols": .init("tents", "The camps of the steppe"),
        "basrah-qantura": .init("palmBank", "A great city, by the Tigris"), "iraq-withholds": .init("scales", "Each land by its own measure"), "badr-places": .init("nightWell", "The wells of Badr, the night before"),
        "umayyah-khalaf": .init("road", "The march he tried not to join"), "quzman": .init("tents", "The camp, at the end of the day"), "khaybar-banner": .init("tents", "A night of asking who it would be"),
        "hatib-letter": .init("road", "To Rawḍat Khākh, and hurry"), "ibn-salam": .init("palmBank", "He was among the palms when the news came"), "mutah-martyrs": .init("road", "The road north, to Muʾtah"),
        "najashi": .init("seaRoad", "Across the sea, the king who sheltered them"), "tabuk-wind": .init("winds", "Let no one stand tonight"), "farewell-hajj": .init("arafah", "Learn your rites from me"),
        "fatimah-first": .init("firstMasjid", "His house, by his masjid"), "abu-bakr-succession": .init("firstMasjid", "Tell Abū Bakr to lead the prayer"), "longest-arm": .init("firstMasjid", "The rooms of his household"),
        "uwais": .init("road", "From Yemen, with the reinforcements"), "sad-lives": .init("ctesiphon", "The city he lived to open"), "uhud-martyrs": .init("bareMountain", "Uḥud, beside Madinah"),
        "umar-door": .init("firstMasjid", "The masjid where ʿUmar was struck, at the dawn prayer"), "uthman-calamity": .init("palmStream", "A garden, and three men at its gate"),
        "uthman-shirt": .init("firstMasjid", "Madinah, in the days of the siege"), "khawarij": .init("tents", "The camp that broke away"), "ammar-killed": .init("firstMasjid", "The masjid he carried bricks for"),
        "nahrawan": .init("palmBank", "By the canal of an-Nahrawān"), "hasan-reconciles": .init("palmBank", "Two armies, by the river"), "thaqif-liar": .init("oldMakkah", "Makkah, in the year of its siege"),
        "land-of-palms": .init("palmBank", "A land of palms"), "two-bracelets": .init("winds", "He blew, and they were gone"), "ibn-salam-handhold": .init("olives", "A garden, and a pillar in the middle of it"),
        "ansar-after-me": .init("firstMasjid", "The city that gave him a home"), "prayer-delayed": .init("whiteMinaret", "Pray it at its time"), "young-quraysh": .init("palmBank", "The Euphrates, on the way to Karbalāʾ"),
        "fitan-like-rain": .init("rainClouds", "Falling among the houses, like rain"), "six-signs": .init("aqsa", "The second of the six: Jerusalem"), "globalization": .init("earth", "The earth, drawn together for him to see"),
        "caliphate-thirty": .init("firstMasjid", "Where the four were pledged"), "unforgettable-sermon": .init("firstMasjid", "From dawn until the sun set"), "false-prophets": .init("ruinedColumns", "What is left of what they built"),
        "liars-narrations": .init("library", "The science that caught them"), "charity-refused": .init("scales", "Gold, and no one to take it"), "follow-previous": .init("forkRoads", "Span by span, off the road"),
        "quran-only": .init("openMushaf", "I was given the Book, and its like with it"), "nations-dish": .init("spread", "As diners are called to a dish"), "wine-renamed": .init("forkRoads", "A new name, the same road"),
        "four-made-lawful": .init("forkRoads", "Leaving the road, and calling it lawful"), "money-lawful-or-not": .init("scales", "Not asking where it came from"),
        "mosques-adorned": .init("whiteMinaret", "Built higher, and prayed in less"), "whips-and-clothed": .init("forkRoads", "Two kinds he had not seen"), "obesity": .init("spread", "Plenty, and what comes with it"),
        "knowledge-taken": .init("library", "Taken with the scholars, one by one"), "authority-unfit": .init("scales", "When the trust is lost"), "ruwaybidah": .init("forkRoads", "The years of deceit"),
        "best-generations": .init("lines", "His generation, then the next, then the next"), "seventy-three-sects": .init("forkRoads", "One straight road, and paths on either side"), "strangers": .init("road", "As it began"),
        "victorious-group": .init("road", "Still on the road"), "mujaddid": .init("library", "At the head of every hundred years"), "twelve-caliphs": .init("crescent", "Strong, under twelve"),
        "slave-girl-mistress": .init("lastLight", "A sign, not a date"), "rulers-after-me": .init("forkRoads", "Hold to the road, whoever rules it"), "fitan-dark-night": .init("nightSky", "Like pieces of a dark night"),
        "horn-of-the-east": .init("lastLight", "He pointed toward the east"), "wealth-trial": .init("scales", "Every ummah has its trial"), "fire-hijaz": .init("lavaField", "The lava field beside Madinah, 654 AH"),
        "dhul-khalasa": .init("ruinedColumns", "A house of idols, pulled down"), "shepherds-buildings": .init("skyline", "Towers, where the herders were"), "arabia-meadows": .init("meadow", "Meadows, and rivers"),
        "unknown-diseases": .init("microscope", "Diseases their forebears never knew"), "wish-grave": .init("graves", "Would that I were in his place"),
        "isa-descends": .init("whiteMinaret", "The white minaret, in the east of Damascus"), "gog-magog": .init("barrier", "The barrier of iron and copper"),
        "kaaba-demolished": .init("kaabahNight", "The House, visited until near the end"), "euphrates-gold": .init("palmBank", "The Euphrates, as it runs today"),
        "constantinople-takbir": .init("walls", "A city with one side on land and one on the sea"),
    ]

    /// By the name of a prophecy's group.
    static let prophecyGroups: [String: Placed] = [
        "quran": .init("openMushaf", "Told in the Quran before it came"), "empires": .init("ctesiphon", "The hall of the Persian kings"), "companions": .init("firstMasjid", "Said in his masjid, to those around him"),
        "ummah": .init("road", "What the road ahead would hold"), "endTimes": .init("lastLight", "Signs before the Hour"), "toCome": .init("lastLight", "Its hour is known to Allah alone"),
    ]

    /// The scene of a prophet's miracle by its id, and of the rest by their group.
    static let prophetMiracles: [String: Placed] = [
        "nuh-ark": .init("ark", "On waves like mountains"), "hud-wind": .init("winds", "The dunes of ʿĀd"), "salih-camel": .init("rockHouses", "Al-Ḥijr, where they asked for a sign"),
        "ibrahim-fire": .init("fire", "O fire, be coolness and safety"), "ibrahim-birds": .init("riverValley", "On each hill, a part of them"), "lut-city": .init("saltPlain", "A sign left by the road"),
        "zamzam": .init("spring", "Water, in a valley with none"), "yusuf-dream-shirt": .init("wellAndStars", "Eleven stars, and the sun, and the moon"), "ayyub-spring": .init("spring", "Strike with your foot"),
        "musa-staff-hand": .init("temple", "Pharaoh’s court, on the day of the festival"), "musa-nine-signs": .init("nile", "The river, before it turned"), "musa-sea": .init("seaParted", "Each side like a great mountain"),
        "musa-desert": .init("twelveSprings", "A spring for every tribe"), "musa-cow": .init("riverValley", "A land of herds"), "musa-mountain": .init("bareMountain", "The mountain of the covenant"),
        "dawud-iron": .init("mail", "Iron, made soft for him"), "sulayman-wind-jinn": .init("winds", "Its morning a month, and its evening a month"), "sulayman-ant-hoopoe": .init("riverValley", "The valley of the ants"),
        "sheba-throne": .init("glassHall", "A floor of glass"), "yunus-whale": .init("shipNight", "The laden ship, by night"), "zakariya-yahya": .init("mihrab", "Standing in prayer in the chamber"),
        "isa-birth-cradle": .init("palmStream", "A palm, and a stream beneath her"), "isa-signs": .init("olives", "The land where he healed them"), "table-spread": .init("spread", "A table, and a festival"),
        "ibrahim-guests": .init("tents", "His tent, open to every traveller"), "ibrahim-ram": .init("arafah", "Remembered every year, by all who come"), "shuayb-shade": .init("scales", "They cheated at the scales"),
        "musa-river-mother": .init("palmBank", "The river that carried him"), "musa-tur": .init("bareMountain", "A mountain, and it did not stay in its place"), "musa-khidr": .init("shipAndWall", "The ship, and the wall"),
        "isa-raised": .init("olives", "They did not kill him"), "quran": .init("openMushaf", "The sign that stayed"), "moon": .init("moonSplit", "The moon in two, and Ḥirāʾ between them"),
        "isra": .init("aqsa", "The blessed enclosure of al-Aqṣā"), "chest-opened": .init("tents", "The tents of Banū Saʿd, where he was a boy"), "angels-badr": .init("nightWell", "Badr, by its wells"),
        "hunayn-dust": .init("winds", "One handful of it"), "jibril-true-form": .init("crescent", "The clear horizon"), "two-lights": .init("nightSky", "A dark night in Madinah"),
        "wind-trench": .init("trench", "A night of wind over the trench"), "jinn-listened": .init("palmStream", "Nakhlah, a place of palms"), "water": .init("ablution", "One small vessel"),
        "hudaybiyah-well": .init("nightWell", "The well they had emptied"), "water-journeys": .init("ablution", "Enough, and more than enough"), "water-skins": .init("road", "On a journey, and out of water"),
        "tabuk-spring": .init("spring", "As thin as a sandal strap, and then this"), "milk-bowl": .init("firstMasjid", "The shade at the back, where the poor lived"),
        "trunk": .init("firstMasjid", "The masjid, with palm trunks for pillars"), "stone-greeting": .init("oldMakkah", "Makkah, before he was sent"), "trees-moved": .init("riverValley", "A wide valley, and two trees"),
        "camel-complaint": .init("olives", "A garden of the Anṣār"), "apostate-grave": .init("graves", "The earth would not keep him"), "jabir-camel": .init("road", "The road back to Madinah"),
        "usayd-cloud": .init("nightSky", "A night in Madinah, and Sūrah al-Baqarah"), "rain-prayer": .init("rainMercy", "Around us, and not on us"),
        "quraysh-famine": .init("rainMercy", "Rain, at the prayer of the man they drove out"), "kaaba-seven": .init("oldMakkah", "Where they laughed"),
        "umar-islam": .init("oldMakkah", "Makkah, in the year ʿUmar believed"), "ibn-abbas-understanding": .init("openMushaf", "Teach him the Book"),
        "anas-blessing": .init("olives", "His garden bore fruit twice a year"), "abu-hurayrah-memory": .init("writing", "He did not forget after that"), "jarir-horse": .init("road", "A hundred and fifty riders"),
        "urwah-trade": .init("scales", "A blessing on his trade"), "abu-talhah-night": .init("nightSky", "O Allah, bless them in their night"), "sad-dua": .init("palmBank", "Kūfah, by the river"),
        "daws-guided": .init("winds", "The highlands of Daws"), "suraqah": .init("road", "The road of the Hijrah"), "abu-jahl-trench": .init("oldMakkah", "Beside the House"),
        "poisoned-sheep": .init("spread", "A meal sent as a gift"), "healing-touch": .init("tents", "The camp at Khaybar"), "cave-protection": .init("hira", "A cave in the mountains above Makkah"),
        "ghawrath-sword": .init("acaciaValley", "His sword, hung on a thorn tree"), "sihr-cured": .init("nightWell", "The well where it was found"), "ali-eyes": .init("tents", "The camp at Khaybar"),
        "paran": .init("oldMakkah", "The mountains of Makkah, read by Muslim scholars as Paran"), "kedar-flight": .init("winds", "They fled from the drawn sword"), "two-riders": .init("road", "A rider, and another behind him"),
        "daniel-stone": .init("ruinedColumns", "What the stone brought down"), "flocks-of-kedar": .init("oldMakkah", "The house of my glory"), "valley-of-baca": .init("oldMakkah", "The first House, at Bakkah"),
        "barren-one": .init("oldMakkah", "A valley with no crops"), "unlettered-reader": .init("hira", "Read; and he said, I am not a reader"), "another-tongue": .init("openMushaf", "Here a little, and there a little"),
        "praised-continually": .init("whiteMinaret", "Daily shall he be praised"), "ishmael-nation": .init("tents", "The tents of Ismāʿīl’s sons"), "prophet-like-musa": .init("mountainFire", "Like unto thee"),
        "paraclete": .init("olives", "The hills of Jerusalem"),
    ]

    /// By the name of a miracle's group.
    static let prophetMiracleGroups: [String: Placed] = [
        "why": .init("temple", "The court of the magicians"), "before": .init("lines", "A sign for every messenger"), "foretold": .init("library", "The scriptures before him"),
        "his": .init("oldMakkah", "Makkah, where they asked him for a sign"), "provision": .init("spread", "A little, and it was enough"), "creation": .init("firstMasjid", "His masjid, and what was in it"),
        "prayers": .init("crescent", "He raised his hands"), "protection": .init("tents", "In the camp, and on the road"),
    ]

    /// The scene of a miracle of the Quran by its slug, and of the rest by their field.
    static let quranMiracles: [String: Placed] = [
        "halocline": .init("twoSeas", "One fresh and sweet, and one salty and bitter"), "porous_rocks": .init("twelveSprings", "Some split open, and water comes out"),
        "moonlight": .init("crescent", "A light that is not its own"), "stars": .init("telescope", "What you see left them long ago"), "magnetosphere": .init("telescope", "A shield no one can see"),
        "atmosphere": .init("crescent", "A protected ceiling"), "atmospheric_pressure": .init("mountainRoots", "The higher you climb, the tighter the chest"), "galaxy_filaments": .init("galaxies", "Threads of galaxies"),
        "desertification": .init("winds", "Where the springs once ran"), "freshwater": .init("riverValley", "Sweet water, from high firm mountains"), "crow": .init("graves", "The first burial"),
        "fasting": .init("crescent", "Fasting is better for you, if you only knew"), "camels": .init("winds", "The land of the thirsty camel"),
        "nitrogen_cycle": .init("rainClouds", "Lightning, and the earth given life after its death"), "earthquake": .init("ruinedColumns", "When the ground is made to move"),
        "landslides": .init("rockHouses", "Do you feel secure?"), "sonic_weapons": .init("rockHouses", "The cry seized them in their homes"), "bedsores": .init("hira", "A cave in the hillside"),
        "milk": .init("meadow", "Pasture, turned into milk"), "soil_expansion": .init("meadow", "It stirs, and it swells"), "coal": .init("mountainRoots", "Its fuel is men and stones"),
        "sinkhole": .init("mountainRoots", "The earth, opened"), "minerals": .init("mountainRoots", "Streaks of white and red"), "fire_whirl": .init("lavaField", "A whirlwind with fire in it"),
        "honey": .init("meadow", "From every flower"), "pairs": .init("galaxies", "Of everything, two"), "white_hair": .init("lastLight", "A Day that will turn children’s hair white"),
        "gardens": .init("meadow", "Gardens of joyful beauty"), "photic_zone": .init("deepSea", "Darknesses, one above another"), "internal_waves": .init("deepSea", "A wave, and above it a wave"),
    ]

    /// By the raw name of a field.
    static let quranMiracleFields: [String: Placed] = [
        "history": .init("temple", "What was built, and left behind"), "egyptology": .init("temple", "The columns of Karnak"), "zoology": .init("riverValley", "Communities like you"),
        "botany": .init("meadow", "He brings out the plants of every kind"), "mathematics": .init("telescope", "Everything in due measure"), "biology": .init("microscope", "And within themselves"),
        "physiology": .init("microscope", "And within themselves"), "geology": .init("mountainRoots", "The mountains as stakes"), "hydrology": .init("deepSea", "An unfathomable sea"),
        "meteorology": .init("rainClouds", "You see the rain emerge from within it"), "embryology": .init("microscope", "A drop, then a clinging clot"), "chemistry": .init("twoSeas", "He placed between them a barrier"),
        "physics": .init("telescope", "In the horizons"), "astronomy": .init("telescope", "Each, in an orbit, is swimming"), "cosmology": .init("galaxies", "The heaven, built with strength"),
    ]
}
#endif
