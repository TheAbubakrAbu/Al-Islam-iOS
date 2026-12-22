#if os(iOS)
import SwiftUI

// The diagrams and key terms of the Miracles of the Quran articles (Abu, 2026-12-06: "does it support the
// diagram picker? ... I want it supported for all"). The articles themselves come from the miracles pack
// (Miracles.json.xz), which is the publisher's text; the cards are the app's own, each restating what its
// article says and set after the block it belongs to (`after`, the block's index in the pack). They give
// the page its Diagrams version: the claim, the cards and the pictures (`MiracleArticleView`).

struct MiracleCard {
    /// The index, in the article's blocks, of the block the card follows.
    let after: Int
    let block: ArticleBlock

    init(after: Int, _ block: ArticleBlock) {
        self.after = after
        self.block = block
    }
}

extension MiracleArticle {
    /// The drawn figures of an article (Figures/FiguresSigns.swift), by its slug: they follow its opening paragraph.
    static let figures: [String: [ArticleBlock]] = [
        "photic_zone": [.figure("seaLight")], "internal_waves": [.figure("seaLight")], "halocline": [.figure("saltWedge")], "mountains": [.figure("mountainRoot")],
        "water_cycle": [.figure("waterRound")], "freshwater": [.figure("waterShare"), .figure("waterRound")], "porous_rocks": [.figure("rockWater")],
        "atmosphere": [.figure("airLayers")], "atmospheric_pressure": [.figure("airLayers")], "magnetosphere": [.figure("magnet")], "moonlight": [.figure("moonMirror")], "stars": [.figure("starLight")],
        "cloud_seeding": [.figure("rainBuild")], "clouds_weight": [.figure("cloudWeight")], "earthquake": [.figure("faultSlip")], "fault_lines": [.figure("faultSlip")], "sinkhole": [.figure("sinkhole")],
        "big_bang_crunch": [.figure("cosmicAges")], "expanding_universe": [.figure("cosmicAges")], "primordial_smoke": [.figure("cosmicAges")],
        "pharaoh": [.figure("pharaohTitle"), .figure("kingOrPharaoh")], "haman": [.figure("hieroglyphYears")], "mourning_pharaoh": [.figure("hieroglyphYears")], "deities": [.figure("pharaohTitle")], "karnak": [.figure("pharaohTitle")], "crucifixion": [.figure("hieroglyphYears")], "door_locks": [.figure("pharaohTitle")],
        "skin_nerves": [.figure("skinLayers")], "fingerprints": [.figure("prints")], "gender": [.figure("genderPairs")], "womb": [.figure("womblining")], "camels": [.figure("camelDrink")],
        "alzheimer": [.figure("ageMemory")], "animal_languages": [.figure("waysToSpeak")], "ants": [.figure("antNest")], "bedsores": [.figure("bedTurns")],
        "bones": [.figure("jawOrder")], "brain_cells": [.figure("nerveCells")], "brain_functions": [.figure("brainMap")], "brainstem": [.figure("brainMap")],
        "breastfeeding": [.figure("secondYear")], "cataracts": [.figure("eyeCut")], "coal": [.figure("coalLayers")], "colonies": [.figure("nationsLikeYou")],
        "crow": [.figure("crowGathering")], "desertification": [.figure("greenArabia")], "fasting": [.figure("fastHours")], "fats": [.figure("fuelStores")],
        "fear": [.figure("fearRound")], "fire_whirl": [.figure("fireWhirl")], "flash_blindness": [.figure("flashBlind")], "frost": [.figure("iceGrows")],
        "galaxy_filaments": [.figure("cosmicWeb")], "gardens": [.figure("gardenMentions")], "honey": [.figure("honeyMade")], "housefly": [.figure("flyMeal")],
        "human_embryo": [.figure("embryoStages")], "landslides": [.figure("slopeSlide")], "magnetoreception": [.figure("magnet")], "male_fertility": [.figure("boneSignal")],
        "milk": [.figure("milkBlood")], "minerals": [.figure("rockColours")], "miscarriage": [.figure("lossCauses")], "nitrogen_cycle": [.figure("nitrogenRound")],
        "nocturnal_animals": [.figure("nightShift")], "nutrient_cycle": [.figure("lifeRound")], "pairs": [.figure("mirrorMatter")], "plant_stress": [.figure("leafWater")],
        "pollination": [.figure("windAndBee")], "soil_expansion": [.figure("soilRound")], "sonic_weapons": [.figure("soundScale")], "spider_web": [.figure("spiderWeb")],
        "white_hair": [.figure("whiteHair")],
    ]

    /// How many drawings and cards its Diagrams version keeps.
    static func visuals(_ slug: String) -> Int { (cards[slug]?.count ?? 0) + (figures[slug]?.count ?? 0) }

    /// The cards of each article, by its slug.
    static let cards: [String: [MiracleCard]] = [
        "alzheimer": [
            MiracleCard(after: 1, .checklist(["Skeptics: memory loss is not related to old age", "Scientists: Alzheimer’s memory loss is linked to old age", "Its most obvious symptom is loss of memory"], title: "The claim in three lines", icon: "list.bullet")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "In this verse **old age causes loss of memory**"), ArticleVersus.Side("What is known now", caption: "**Alzheimer’s memory loss is linked to old age**"), quranic: false)),
        ],
        "animal_languages": [
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Birds have their own languages: **Solomon learned the language of birds**"), ArticleVersus.Side("What is known now", caption: "Humans have **decoded the language of some birds**"), quranic: false)),
            MiracleCard(after: 6, .tree("Languages in the article", note: "From the article’s own words.", branches: [ArticleBranch("Birds", "Their own languages; humans have decoded some"), ArticleBranch("All animals", "They glorify Allah, but we cannot comprehend their languages")])),
        ],
        "ants": [
            MiracleCard(after: 6, .table("The word “said”", columns: ["Form", "Used for"], rows: [["Kala", "Males"], ["Kaalat", "Females"]], note: "The Quran used Kaalat (female) for the ant.")),
            MiracleCard(after: 7, .versus(ArticleVersus.Side("The Quran", caption: "The ant is addressed in the **female form**; with no wings its only option was to hide underground"), ArticleVersus.Side("What is known now", caption: "Wingless ants foraging outside the nest are **strictly females**"), quranic: false)),
        ],
        "atmosphere": [
            MiracleCard(after: 4, .checklist(["Meteorites and small debris: the heat on entry burns them into ashes", "Harmful radiation", "Genetic damage from solar ultraviolet radiation, solar wind and cosmic rays"], title: "What the atmosphere shields Earth from", icon: "checkmark.circle.fill")),
            MiracleCard(after: 8, .versus(ArticleVersus.Side("The Quran", caption: "**Earth has a shield**"), ArticleVersus.Side("What is known now", caption: "The atmosphere **protects Earth from radiation and meteorites**"), quranic: false)),
        ],
        "atmospheric_pressure": [
            MiracleCard(after: 3, .chain([ArticleChainLink("Altitude rises", "Atmospheric pressure and oxygen concentration decrease"), ArticleChainLink("A point is reached", "Humans cannot breathe anymore"), ArticleChainLink("Above the death zone", "You have to bring your own oxygen")], caption: "Why high altitude is hard to breathe")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "He makes their chests **tight and constricted**, as if they are ascending to the sky"), ArticleVersus.Side("What is known now", caption: "Breathing gets **harder as altitude increases**"), quranic: false)),
        ],
        "bedsores": [
            MiracleCard(after: 2, .chain([ArticleChainLink("Long-term pressure", "Usually over a bony prominence"), ArticleChainLink("Localized damage", "To the skin and/or underlying tissue: a bedsore"), ArticleChainLink("Turning over the body", "Prevents bedsores")], caption: "How bedsores form and are prevented")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "“We turned them over to the **right, and to the left**”"), ArticleVersus.Side("What is known now", caption: "Turning over the body **prevents bedsores**"), quranic: false)),
        ],
        "big_bang_crunch": [
            MiracleCard(after: 2, .checklist(["Fataknaahuma means tore clothes by force", "By pulling the fabric in opposite directions", "Dark Energy pulls the fabric of spacetime and expands it"], title: "The key word", icon: "book.fill")),
            MiracleCard(after: 3, .versus(ArticleVersus.Side("The Quran", caption: "The heavens and the Earth were **meshed together, tight and compact**, then torn apart"), ArticleVersus.Side("What is known now", caption: "Everything came out of the **cosmic singularity**"), quranic: false)),
        ],
        "bones": [
            MiracleCard(after: 5, .timeline([ArticleMoment("32 days", "Meckel’s cartilage begins to develop"), ArticleMoment("Day 41", "First actual bone forms: the jaw bone"), ArticleMoment("3 days later", "The associated muscles form")], title: "Bone first, muscle after")),
            MiracleCard(after: 7, .versus(ArticleVersus.Side("The Quran", caption: "**Bones before muscles**"), ArticleVersus.Side("What is known now", caption: "The jaw bone forms **three days before** its muscles"), quranic: false)),
        ],
        "brain_cells": [
            MiracleCard(after: 3, .stats([ArticleStat("86 bn", "neurons in the brain (around 86 billion)"), ArticleStat("40,000", "neurons in the heart (40 thousand)"), ArticleStat("2 mn", "times more neurons in the brain than the heart")])),
            MiracleCard(after: 7, .versus(ArticleVersus.Side("The Quran", caption: "**Hearts can think**: Kuloob means hearts"), ArticleVersus.Side("What is known now", caption: "The heart has **brain cells** and exchanges signals with the brain"), quranic: false)),
        ],
        "brain_functions": [
            MiracleCard(after: 1, .table("Brain parts in the article", columns: ["Part", "Handles"], rows: [["Rear of the brain", "Vision"], ["Prefrontal cortex", "Concocting lies"]], note: "For centuries the frontal part was thought to handle vision, simply because it is near the eyes.")),
            MiracleCard(after: 7, .versus(ArticleVersus.Side("The Quran", caption: "A **lying sinful forehead**"), ArticleVersus.Side("What is known now", caption: "The **front of the brain** is where lies are concocted"), quranic: false)),
        ],
        "brainstem": [
            MiracleCard(after: 4, .tree("The brainstem", note: "Two roles in the article.", branches: [ArticleBranch("Sleep", "Regulates the body’s sleep cycle"), ArticleBranch("Death", "Brainstem death is accepted as grounds for pronouncing death for legal purposes in some countries")])),
            MiracleCard(after: 7, .versus(ArticleVersus.Side("The Quran", caption: "Allah takes the souls at the time of their death, and **in their sleep**: sleep and death are linked"), ArticleVersus.Side("What is known now", caption: "**Sleep and death are linked** by the brainstem"), quranic: false)),
        ],
        "breastfeeding": [
            MiracleCard(after: 3, .stats([ArticleStat("2 years", "recommended length of breastfeeding"), ArticleStat("1/3", "of what the baby needs: all the mother can provide at year 2")])),
            MiracleCard(after: 11, .versus(ArticleVersus.Side("The Quran", caption: "On the final Hour, **every nursing mother will discard her infant**"), ArticleVersus.Side("What is known now", caption: "Breastfeeding is key to mother-baby bonding, **the most powerful social bond**"), quranic: false)),
        ],
        "camels": [
            MiracleCard(after: 1, .stats([ArticleStat("200 L", "of water a thirsty camel can drink (53 US gal)"), ArticleStat("3 min", "the time it takes")])),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Thirsty people will **drink like thirsty camels**"), ArticleVersus.Side("What is known now", caption: "Thirsty camels are **the fastest drinkers**"), quranic: false)),
        ],
        "cataracts": [
            MiracleCard(after: 1, .checklist(["A clouding of the lens in the eye", "It leads to a decrease in vision", "Often develops slowly", "Can affect one or both eyes"], title: "What cataracts is", icon: "list.bullet")),
            MiracleCard(after: 7, .versus(ArticleVersus.Side("The Quran", caption: "Joseph’s father’s eyes **turned white from sorrow** while depressed; he was an old man"), ArticleVersus.Side("What is known now", caption: "In older adults, **cataracts is linked to depression**"), quranic: false)),
        ],
        "cloud_seeding": [
            MiracleCard(after: 3, .chain([ArticleChainLink("Wind on the sea", "Waves roll at the surface of the seas"), ArticleChainLink("Aerosols", "The waves release aerosols carrying sea salt"), ArticleChainLink("Wind carries it up", "Both sea salt and land dust reach the clouds"), ArticleChainLink("Rain is triggered", "They make the supercooled water coalesce")], caption: "How nature seeds the clouds")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**The wind** has a role in triggering rain"), ArticleVersus.Side("What is known now", caption: "Wind carries sea salt and land dust to the clouds: **cloud seeding**"), quranic: false)),
        ],
        "clouds_weight": [
            MiracleCard(after: 4, .term("Thiqaal", arabic: "ثِقَال", meaning: "**Heavy**. Here the clouds have weight.")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**Clouds have weight**"), ArticleVersus.Side("What is known now", caption: "Clouds are **very heavy**: the average cloud above your head weighs about 100 elephants"), quranic: false)),
        ],
        "coal": [
            MiracleCard(after: 2, .chain([ArticleChainLink("Plant materials", "Accumulate and are preserved, usually in a swamp"), ArticleChainLink("Organic sedimentary rock", "What they form"), ArticleChainLink("Coal", "A combustible rock")], caption: "What coal is")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**Stones that are fuel for fire**"), ArticleVersus.Side("What is known now", caption: "Coal is **combustible stone**"), quranic: false)),
        ],
        "colonies": [
            MiracleCard(after: 3, .checklist(["Skeptics: only insects live in colonies, like bees", "Scientists: land animals and birds also live in colonies", "Animals live in communities and have their own languages"], title: "The claim in three lines", icon: "list.bullet")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**Animals are nations** just like humans are nations"), ArticleVersus.Side("What is known now", caption: "Animals **live in social colonies**"), quranic: false)),
        ],
        "crow": [
            MiracleCard(after: 1, .table("Then and now", columns: ["When", "Thought"], rows: [["1400 years ago", "Only humans held funerals"], ["Today", "Crows hold funerals"]], note: "In the story of Able and Cain, crows show behaviour similar to that of humans towards their dead.")),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "Crows show **behaviour similar to humans** towards their dead"), ArticleVersus.Side("What is known now", caption: "**Crows hold funerals** for their dead"), quranic: false)),
        ],
        "crucifixion": [
            MiracleCard(after: 7, .term("Autaad", arabic: "ٱلۡأَوۡتَادِ", meaning: "**Stakes**: victims were tied or impaled on them.")),
            MiracleCard(after: 9, .table("Where the Quran names it", columns: ["Ayah", "What it says"], rows: [
                ["12:41", "Yusuf’s fellow prisoner will be crucified"],
                ["89:10", "Pharaoh, the owner of the stakes"],
                ["20:71", "Crucified on the trunks of palm trees"],
            ], note: "Hands and feet cut off on alternate sides: a stake, the article argues, not a T-shaped cross.")),
            MiracleCard(after: 15, .versus(ArticleVersus.Side("The skeptics’ claim", caption: "The Romans invented crucifixion, so Yusuf’s time could not know it"), ArticleVersus.Side("What is known now", caption: "Assyrians and Babylonians used it **long before Rome**, and an Egyptian papyrus shows the stake"), quranic: false, correct: .right)),
        ],
        "deities": [
            MiracleCard(after: 1, .table("Who says what", columns: ["View", "Pharaohs were"], rows: [["Skeptics", "Respected and obeyed"], ["Egyptologists", "Worshiped like gods"], ["The Quran", "Claiming divinity"]], note: "The article says the skeptics held that Pharaohs were never worshiped like gods.")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Pharaoh claims divinity: “I know of no god for you other than myself”"), ArticleVersus.Side("What is known now", caption: "In the early New Kingdom, Pharaohs were **worshiped like gods**"), quranic: false)),
        ],
        "desertification": [
            MiracleCard(after: 4, .chain([ArticleChainLink("Ubar", "Lay on the bank of a flowing river, as radar imaging shows"), ArticleChainLink("The river dried up", "The water was gone"), ArticleChainLink("A desert", "The whole area turned into a desert")], caption: "From river bank to desert")),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "God gave ‘Ad’s people **gardens and springs**"), ArticleVersus.Side("What is known now", caption: "Ubar lay on a river bank; the river dried up and the area **became a desert**"), quranic: false)),
        ],
        "door_locks": [
            MiracleCard(after: 1, .stats([ArticleStat("6000", "years ago: door locks invented by Egyptians"), ArticleStat("3000", "years before the Greeks and Romans")])),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "In Joseph’s story she **shut the doors** so that nobody could get in"), ArticleVersus.Side("What is known now", caption: "Door locks were **invented by Egyptians** long before Joseph"), quranic: false)),
        ],
        "earthquake": [
            MiracleCard(after: 3, .tree("Types of fault", note: "All may cause an interplate earthquake.", branches: [ArticleBranch("Normal", "One of the three main types"), ArticleBranch("Reverse (thrust)", "One of the three main types"), ArticleBranch("Strike-slip", "One of the three main types")])),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "Yakhasif means **downward collapse**; Tamoor means vibrate: the collapse causes vibrations"), ArticleVersus.Side("What is known now", caption: "Earthquakes are **vibrations caused by sudden displacement of land**"), quranic: false)),
        ],
        "expanding_universe": [
            MiracleCard(after: 1, .checklist(["1400 years ago nobody knew about the expansion of the universe", "It was portrayed in the Quran", "Today we know that this is correct"], title: "The article in short", icon: "list.bullet")),
            MiracleCard(after: 3, .versus(ArticleVersus.Side("The Quran", caption: "“**We are still expanding**”"), ArticleVersus.Side("What is known now", caption: "The universe is **expanding**, and this is correct"), quranic: false)),
        ],
        "fasting": [
            MiracleCard(after: 3, .checklist(["In the Quran fasting is an obligation", "It also says that fasting has benefits"], title: "What the Quran says of fasting", icon: "book.fill")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "“To fast is **best for you**, if you only knew”"), ArticleVersus.Side("What is known now", caption: "The Dr. who discovered the benefits of fasting won the **Nobel Prize in Medicine**"), quranic: false)),
        ],
        "fats": [
            MiracleCard(after: 3, .table("Which activity burns fats", columns: ["Activity", "Burns fats?"], rows: [["Sprint for a few minutes", "No"], ["Run a marathon", "Yes, a lot"]], note: "Endurance activities burn fats, not the short burst ones.")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Animals ridden on long journeys **become skinny** (Damer)"), ArticleVersus.Side("What is known now", caption: "**Endurance activities burn fats**; short walks do not make you skinny"), quranic: false)),
        ],
        "fault_lines": [
            MiracleCard(after: 4, .checklist(["TaSaddaa means got cracked", "Sadaa means the crack itself", "Here the Earth has internal cracks"], title: "Two words in the verse", icon: "book.fill")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "The Earth **cracks** (TaSaddaa means got cracked)"), ArticleVersus.Side("What is known now", caption: "Earth’s crust is **full of cracks and fault lines**"), quranic: false)),
        ],
        "fear": [
            MiracleCard(after: 1, .table("What links to fear", columns: ["View", "Fear is linked to"], rows: [["Skeptics", "The brain, not the heart"], ["Scientists", "The heart as well"]], note: "Fear is felt in the heart just as in the brain.")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "“We will throw **fear into the hearts** of those who disbelieve”"), ArticleVersus.Side("What is known now", caption: "Fear is **linked to the heart**"), quranic: false)),
        ],
        "fingerprints": [
            MiracleCard(after: 1, .checklist(["1400 years ago nobody knew that each one of us has unique fingerprints", "The Quran portrays Resurrection Day: Allah reconstructs our bodies", "Even to the smallest detail, our fingertips"], title: "The article in short", icon: "list.bullet")),
            MiracleCard(after: 3, .versus(ArticleVersus.Side("The Quran", caption: "Allah will reconstruct our bodies **to the smallest detail**, even our fingertips"), ArticleVersus.Side("What is known now", caption: "Each of us has **unique fingerprints**"), quranic: false)),
        ],
        "fire_whirl": [
            MiracleCard(after: 1, .table("Tornadoes in the article", columns: ["Who", "Tornadoes"], rows: [["Skeptics", "Rain or hail, never fire"], ["1400 years ago", "Only rain and hail known"], ["Scientists", "Can contain fire"]])),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "A **tornado containing fire**"), ArticleVersus.Side("What is known now", caption: "A **fire whirl**: a whirlwind induced by a fire, often composed of flame or ash"), quranic: false)),
        ],
        "flash_blindness": [
            MiracleCard(after: 2, .checklist(["A temporary or permanent visual impairment", "During and following exposure to a light flash of extremely high intensity"], title: "What flash blindness is", icon: "list.bullet")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "In this verse **lightning causes blindness**"), ArticleVersus.Side("What is known now", caption: "Lightning can cause **flash blindness**"), quranic: false)),
        ],
        "freshwater": [
            MiracleCard(after: 5, .chain([ArticleChainLink("Salts cannot evaporate", "So they cannot join the water cycle"), ArticleChainLink("No mechanism", "To transport salts from seas to the top of mountains"), ArticleChainLink("Snow on high mountains", "Is actually frozen freshwater")], caption: "Why mountains hold freshwater")),
            MiracleCard(after: 7, .versus(ArticleVersus.Side("The Quran", caption: "High mountains have **freshwater**"), ArticleVersus.Side("What is known now", caption: "Snow on high mountains is **frozen freshwater**"), quranic: false)),
        ],
        "frost": [
            MiracleCard(after: 1, .chain([ArticleChainLink("Water inside the cells", "Freezes in low temperatures"), ArticleChainLink("It expands", "Pushing against the cell walls"), ArticleChainLink("The cell walls rupture", "Killing the cell"), ArticleChainLink("The plant dies", "This is why plants die in low temperatures")], caption: "Why frost kills plants")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**Frost** is causing plants to die"), ArticleVersus.Side("What is known now", caption: "Frozen water **ruptures the cells**"), quranic: false)),
        ],
        "galaxy_filaments": [
            MiracleCard(after: 5, .checklist(["Bina-e means structure", "In this verse the sky is a structure"], title: "The key word", icon: "book.fill")),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "The sky is a **structure**"), ArticleVersus.Side("What is known now", caption: "Billions of galaxies form **superstructures**, the largest known structures in the universe"), quranic: false)),
        ],
        "gardens": [
            MiracleCard(after: 4, .checklist(["Bahjat means joy or delight", "In this verse gardens bring joy or delight"], title: "The key word", icon: "book.fill")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Gardens bring **joy or delight**"), ArticleVersus.Side("What is known now", caption: "Gardens are being prescribed as a **natural antidepressant**"), quranic: false)),
        ],
        "gender": [
            MiracleCard(after: 4, .checklist(["NuTfa means sperm", "The Quran says it is the sperm that determines male or female", "Sperm only comes from males"], title: "The key word", icon: "book.fill")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "The sperm determines whether the baby is male or female"), ArticleVersus.Side("What is known now", caption: "**Males determine the sex of the baby** (by giving either the X or the Y chromosome)"), quranic: false)),
        ],
        "halocline": [
            MiracleCard(after: 2, .tree("Water stratification", note: "Layers form when water masses differ in one property.", branches: [ArticleBranch("Halocline", "Salinity"), ArticleBranch("Chemocline", "Oxygenation"), ArticleBranch("Pycnocline", "Density"), ArticleBranch("Thermocline", "Temperature")])),
            MiracleCard(after: 10, .versus(ArticleVersus.Side("The Quran", caption: "Two seas with different salinities, with **a barrier between them**"), ArticleVersus.Side("What is known now", caption: "That barrier is called the **halocline**"), quranic: false)),
        ],
        "haman": [
            MiracleCard(after: 1, .table("Where Haman is found", columns: ["Source", "Where"], rows: [["The Bible (Esther)", "Aide to Persia’s king"], ["The Quran", "Egypt, with Moses"], ["Hieroglyphs", "Egypt: the name and title"]], note: "Skeptics said the Quran placed Haman in the wrong place and the wrong time.")),
            MiracleCard(after: 3, .versus(ArticleVersus.Side("The Quran", caption: "Haman was **in Egypt** and his job was related to construction"), ArticleVersus.Side("What is known now", caption: "Hieroglyphs contain the name **Haman** and his title: Chief of the stone-quarry workers"), quranic: false)),
        ],
        "honey": [
            MiracleCard(after: 3, .chain([ArticleChainLink("Honey", "Hinders the growth of microbes"), ArticleChainLink("Fewer microbes", "Leads to faster healing of wounds")], caption: "How honey heals")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Shefa means **healing**: the healing properties of honey"), ArticleVersus.Side("What is known now", caption: "Honey is a **natural antibiotic**"), quranic: false)),
        ],
        "housefly": [
            MiracleCard(after: 3, .chain([ArticleChainLink("The housefly takes food", "Solid foods are broken down by enzymes"), ArticleChainLink("It is sucked up", "Whatever it takes is already digested"), ArticleChainLink("Different material", "So what it stole cannot be got back")], caption: "Why the stolen thing cannot be rescued")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**Weak are the pursuer and the pursued**"), ArticleVersus.Side("What is known now", caption: "What the housefly took is **already digested**, now different material"), quranic: false)),
        ],
        "human_embryo": [
            MiracleCard(after: 7, .table("Two stages in the verse", columns: ["Word", "Meaning", "Seen in the embryo"], rows: [["Alaqa", "Leech", "Looks like a leech"], ["Mudgha", "Something chewed", "Vertebra, week 6"]])),
            MiracleCard(after: 9, .versus(ArticleVersus.Side("The Quran", caption: "Alaqa means **leech**, then Mudgha means **something chewed**"), ArticleVersus.Side("What is known now", caption: "The embryo looks like a leech; at week 6 the vertebra looks like **something chewed**"), quranic: false)),
        ],
        "internal_waves": [
            MiracleCard(after: 4, .table("Two kinds of wave", columns: ["Wave", "Where it travels"], rows: [["Surface waves", "On the water’s surface"], ["Internal waves", "Between layers of the fluid"]], note: "Internal waves travel more slowly than surface waves of similar amplitude.")),
            MiracleCard(after: 8, .versus(ArticleVersus.Side("The Quran", caption: "**Waves topped by waves**, topped by clouds"), ArticleVersus.Side("What is known now", caption: "Internal waves travel in **complete darkness**, deeper than the photic zone"), quranic: false)),
        ],
        "karnak": [
            MiracleCard(after: 4, .stats([ArticleStat("3", "obelisks still stand"), ArticleStat("20", "obelisks in the original"), ArticleStat("5,000", "m2 covered by the Great Hypostyle Hall")])),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "**Pharaoh of pillars**: Autaad means stakes or pillars"), ArticleVersus.Side("What is known now", caption: "The pillars and obelisks were built **later, in the New Kingdom, by Pharaohs**"), quranic: false)),
        ],
        "landslides": [
            MiracleCard(after: 1, .table("Where landslides occur", columns: ["Who", "Landslides occur in"], rows: [["Skeptics", "Sand dunes of Arabia only"], ["Geologists", "Rocky mountains too"]])),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "A **side of land caves in** beneath you"), ArticleVersus.Side("What is known now", caption: "A landslide, which can occur **even in rocky mountains**"), quranic: false)),
        ],
        "magnetoreception": [
            MiracleCard(after: 3, .tree("Who senses the magnetic field", note: "Used for orientation, navigation or guidance.", branches: [ArticleBranch("Bacteria", "Sense Earth’s magnetic field"), ArticleBranch("Birds", "Sense it and use it for guidance"), ArticleBranch("Reptiles", "Sense Earth’s magnetic field"), ArticleBranch("Dogs", "Sense Earth’s magnetic field")])),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "God created **everything** then gave it **guidance**"), ArticleVersus.Side("What is known now", caption: "Organisms **sense Earth’s magnetic field** and use it for guidance"), quranic: false)),
        ],
        "magnetosphere": [
            MiracleCard(after: 4, .checklist(["Earth has an invisible magnetic field", "It shields Earth from cosmic radiation", "Planets with active magnetospheres can mitigate or block solar or cosmic radiation", "Without it, life would be impossible on Earth’s surface"], title: "The magnetic shield", icon: "checkmark.circle.fill")),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "A **protected shield**: the atmosphere itself is protected"), ArticleVersus.Side("What is known now", caption: "Earth has an invisible magnetic field that **shields it from cosmic radiation**"), quranic: false)),
        ],
        "male_fertility": [
            MiracleCard(after: 4, .checklist(["The skeleton acts as a regulator of fertility in male mice (Columbia University Medical Center)", "It works through a hormone released by bones: osteocalcin"], title: "What the research reports", icon: "list.bullet")),
            MiracleCard(after: 8, .versus(ArticleVersus.Side("The Quran", caption: "**The bones are mentioned** with male reproduction"), ArticleVersus.Side("What is known now", caption: "Bones are linked to male fertility, as the article cites for **male mice**"), quranic: false)),
        ],
        "milk": [
            MiracleCard(after: 3, .chain([ArticleChainLink("Digestive system", "Supplies the nutrients to the blood stream"), ArticleChainLink("Blood stream", "Gives the nutrients directly to the mammary glands"), ArticleChainLink("Mammary glands", "Produce the milk")], caption: "Where milk comes from")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "“We give you drink, from their bellies, **digested food and blood**”"), ArticleVersus.Side("What is known now", caption: "Milk is made from **nutrients in the blood stream**"), quranic: false)),
        ],
        "minerals": [
            MiracleCard(after: 1, .table("Streaked colorful mountains", columns: ["Who", "Says"], rows: [["Skeptics", "There are none"], ["Geologists", "Found some"]], note: "The article’s image is in Peru; it says there is no such thing in the desert of Arabia.")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**Streaked colorful mountains**"), ArticleVersus.Side("What is known now", caption: "Such a location has been found today"), quranic: false)),
        ],
        "miscarriage": [
            MiracleCard(after: 2, .chain([ArticleChainLink("Stress", "The brain releases several hormones, including CRH"), ArticleChainLink("Severe stress", "Can lead to miscarriage")], caption: "From stress to miscarriage")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "On the final Hour **every pregnant woman will miscarry**"), ArticleVersus.Side("What is known now", caption: "**Severe stress** causes miscarriage"), quranic: false)),
        ],
        "moonlight": [
            MiracleCard(after: 1, .checklist(["The moon doesn’t shine", "Visible light from the moon is actually reflected sunlight"], title: "What we know today", icon: "moon.stars.fill")),
            MiracleCard(after: 3, .versus(ArticleVersus.Side("The Bible says", caption: "The moon shines like the sun (Genesis 1:16-18)"), ArticleVersus.Side("The Quran", caption: "**Only the sun shines**: no mistake, as the moon reflects sunlight"), quranic: false, correct: .right)),
        ],
        "mountains": [
            MiracleCard(after: 5, .checklist(["Pegs fix tents", "Pegs have some parts above ground and other parts below ground", "The Quran correctly claims that mountains have parts below ground"], title: "Pegs and mountains", icon: "list.bullet")),
            MiracleCard(after: 7, .versus(ArticleVersus.Side("The Quran", caption: "Mountains are like **pegs**, with parts below ground"), ArticleVersus.Side("What is known now", caption: "Mountains have **roots**"), quranic: false)),
        ],
        "mourning_pharaoh": [
            MiracleCard(after: 3, .versus(ArticleVersus.Side("The Quran", caption: "“**Neither heaven nor earth wept** over them”"), ArticleVersus.Side("What is known now", caption: "Hieroglyphs say that **the sky weeps** over the dead Pharaoh"), quranic: false)),
            MiracleCard(after: 5, .timeline([ArticleMoment("5th century", "Pagan temples close; knowledge of hieroglyphic writing is lost"), ArticleMoment("1400 years ago", "The Quran answers a claim found only in hieroglyphs"), ArticleMoment("Later", "Hieroglyphs are deciphered: the sky weeps for the Pharaoh")], title: "A claim lost, then found")),
        ],
        "nitrogen_cycle": [
            MiracleCard(after: 1, .chain([ArticleChainLink("Lightning", "Breaks down N2 atoms in the air"), ArticleChainLink("Single nitrogen atoms", "Are released"), ArticleChainLink("Nitrates", "Eventually form"), ArticleChainLink("Plant growth", "Nitrates are a natural fertilizer necessary for it")], caption: "How lightning feeds plants")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**Lightning is linked to plant growth**"), ArticleVersus.Side("What is known now", caption: "Lightning forms **nitrates**, a natural fertilizer"), quranic: false)),
        ],
        "nocturnal_animals": [
            MiracleCard(after: 3, .table("Two kinds of animal", columns: ["Kind", "Active", "Rests"], rows: [["Diurnal", "Day", "Night"], ["Nocturnal", "Night", "Day"]])),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "Creatures that **rest at night** as well as creatures that **rest in the day**"), ArticleVersus.Side("What is known now", caption: "**Nocturnal animals** are active at night and rest during the day"), quranic: false)),
        ],
        "nutrient_cycle": [
            MiracleCard(after: 3, .chain([ArticleChainLink("Living organisms", "Die and become dead matter"), ArticleChainLink("Decomposed matter", "Is recycled as nutrients"), ArticleChainLink("Living organisms again", "Nutrients recycle back into them")], caption: "Nature’s recycling system")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Allah **brings the living from the dead**, and the dead from the living"), ArticleVersus.Side("What is known now", caption: "Dead organisms recycle back into living ones: the **nutrient cycle**"), quranic: false)),
        ],
        "pairs": [
            MiracleCard(after: 1, .table("Pairs in the article", columns: ["Pair", "Example"], rows: [["Male and female", "Man and animals"], ["Matter, antimatter", "Electrons, positrons"], ["Matter, antimatter", "Quarks, antiquarks"]], note: "Until 100 years ago it was thought that only man and animals were made in pairs.")),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "Created **in pairs all things**"), ArticleVersus.Side("What is known now", caption: "**All matter is in pairs**: matter and antimatter"), quranic: false)),
        ],
        "pharaoh": [
            MiracleCard(after: 3, .versus(ArticleVersus.Side("The Bible says", caption: "Abraham and Joseph interacted with **Pharaohs**"), ArticleVersus.Side("The Quran", caption: "The ruler at Joseph’s time is a **King**; at Moses’ time a **Pharaoh**"), quranic: false, correct: .right)),
            MiracleCard(after: 7, .table("Who was called what", columns: ["Time", "Ruler called"], rows: [["Abraham, Joseph", "King"], ["Moses", "Pharaoh"], ["New Kingdom", "Pharaoh (a title)"]], note: "Pharaoh is a title given to rulers in the Egyptian New Kingdom, not before.")),
        ],
        "photic_zone": [
            MiracleCard(after: 3, .stats([ArticleStat("200 m", "at most: how deep humans can see unaided"), ArticleStat("1%", "of surface light intensity at the euphotic depth")])),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "It is so dark down there **you cannot see your own hand**"), ArticleVersus.Side("What is known now", caption: "**Light cannot reach** deep waters"), quranic: false)),
        ],
        "plant_stress": [
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**Water is related to the yellowing** of leaves"), ArticleVersus.Side("What is known now", caption: "Too much or too little water can **turn leaves yellow**"), quranic: false)),
            MiracleCard(after: 11, .chain([ArticleChainLink("Wind", "Accelerates the evaporation of water from the leaves"), ArticleChainLink("Wind-burn", "Mimics drought, like underwatering"), ArticleChainLink("Yellow leaves", "The leaves turn yellow")], caption: "How wind yellows leaves")),
        ],
        "pollination": [
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "**Wind is related to pollination**"), ArticleVersus.Side("What is known now", caption: "Wind plays a **major role** in pollination"), quranic: false)),
            MiracleCard(after: 6, .stats([ArticleStat("12 mph", "wind speed above which honeybees do not forage"), ArticleStat("18 mph", "honeybee flight speed when empty")])),
            MiracleCard(after: 9, .versus(ArticleVersus.Side("The Quran", caption: "The wind of ‘Ad was **infertile** (Akeem)"), ArticleVersus.Side("What is known now", caption: "**Strong winds hinder** pollination"), quranic: false)),
        ],
        "porous_rocks": [
            MiracleCard(after: 2, .tree("Fluids a reservoir rock stores", note: "Inside its pores.", branches: [ArticleBranch("Water", "One of the fluids porous rocks can store"), ArticleBranch("Oil", "Accumulated in the pores"), ArticleBranch("Gas", "Accumulated in the pores")])),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Rocks **crack and water comes out** of them"), ArticleVersus.Side("What is known now", caption: "**Porous rocks can store water**"), quranic: false)),
        ],
        "primordial_smoke": [
            MiracleCard(after: 4, .table("In the beginning", columns: ["Source", "It was"], rows: [["Christian Bible", "“Let there be light”"], ["The Quran", "Smoke (hot, non-transparent)"], ["Today", "Smoke-filled, light trapped"]])),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "In the beginning it was **smoke** (Dukhaan)"), ArticleVersus.Side("What is known now", caption: "A **hot non-transparent gas**, like a smoke-filled chamber from which light could not escape"), quranic: false)),
        ],
        "sinkhole": [
            MiracleCard(after: 4, .stats([ArticleStat("1 m", "smallest sinkholes, in diameter and depth"), ArticleStat("600 m", "largest sinkholes, in diameter and depth")])),
            MiracleCard(after: 7, .versus(ArticleVersus.Side("The Quran", caption: "The earth **suddenly collapsed** beneath him and his house"), ArticleVersus.Side("What is known now", caption: "**Sinkholes** can suddenly swallow buildings"), quranic: false)),
        ],
        "skin_nerves": [
            MiracleCard(after: 3, .chain([ArticleChainLink("Nerve endings in the outer skin", "Carry signals to the brain"), ArticleChainLink("Burning is felt", "The brain receives the signals"), ArticleChainLink("Nerves damaged", "No signals, so no burning sensation")], caption: "Why only the outer skin feels burning")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Every time their skins are roasted, **new skins** replace them so that they may taste the torture"), ArticleVersus.Side("What is known now", caption: "Once the nerves are damaged, **they don’t transmit the pain anymore**"), quranic: false)),
        ],
        "soil_expansion": [
            MiracleCard(after: 4, .chain([ArticleChainLink("Water", "Causes the soil to expand"), ArticleChainLink("The asphalt", "Is pushed upward"), ArticleChainLink("The soil dries", "And contracts"), ArticleChainLink("A pothole", "The asphalt makes a pothole")], caption: "How soil makes potholes")),
            MiracleCard(after: 8, .versus(ArticleVersus.Side("The Quran", caption: "**Water causes the soil to shake and rise upward**"), ArticleVersus.Side("What is known now", caption: "**Water causes soil to expand**"), quranic: false)),
        ],
        "sonic_weapons": [
            MiracleCard(after: 5, .checklist(["SaiHa means shout or scream", "The angels shouted at Thamud, killing them all", "The people were killed by a sound wave"], title: "The key word", icon: "book.fill")),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "The people of Thamud were **killed by a sound wave**"), ArticleVersus.Side("What is known now", caption: "Sound waves can **injure, incapacitate or even kill**"), quranic: false)),
        ],
        "spider_web": [
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "The female form **It-takhathat** is used: the female spider builds the web"), ArticleVersus.Side("What is known now", caption: "**Only adult female spiders build webs**; males reserve their silk for mating"), quranic: false)),
            MiracleCard(after: 9, .checklist(["Catching prey damages or destroys the web", "Wind and rain damage its structure", "Pollen and dust ruin the gluey coating on the spiral thread", "The Quran: the most fragile of houses is the spider’s house"], title: "The most fragile of houses", icon: "exclamationmark.triangle.fill")),
        ],
        "stars": [
            MiracleCard(after: 3, .checklist(["We see a star as it was in the past", "By the time the light reaches us, the stars have moved to other locations", "So what we see is where the stars were"], title: "Looking back in time", icon: "clock.fill")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Allah swears by **the locations of the stars**, not the stars themselves"), ArticleVersus.Side("What is known now", caption: "Looking at stars is **looking into the past**; they have since moved"), quranic: false)),
        ],
        "water_cycle": [
            MiracleCard(after: 3, .chain([ArticleChainLink("The sun", "Heats water in oceans and seas"), ArticleChainLink("Evaporation", "Water evaporates as water vapor into the air"), ArticleChainLink("Sublimation", "Some ice and snow turns directly into water vapor")], caption: "What the sun drives")),
            MiracleCard(after: 6, .versus(ArticleVersus.Side("The Quran", caption: "**The sun** is mentioned before the clouds and rain"), ArticleVersus.Side("What is known now", caption: "The sun is **a primary driver of the water cycle**"), quranic: false)),
        ],
        "white_hair": [
            MiracleCard(after: 2, .checklist(["Any sudden severe shock", "An accident", "Illness", "A change in metabolism"], title: "What could change hair colour", icon: "list.bullet")),
            MiracleCard(after: 5, .versus(ArticleVersus.Side("The Quran", caption: "Resurrection Day can **turn the hair of children white**"), ArticleVersus.Side("What is known now", caption: "**Shock can turn the hair white**, even for children"), quranic: false)),
        ],
        "womb": [
            MiracleCard(after: 1, .stats([ArticleStat("2–16", "mm: womb lining thickness in the menstrual cycle"), ArticleStat("1400", "years ago: this was impossible to detect")])),
            MiracleCard(after: 3, .versus(ArticleVersus.Side("The Quran", caption: "Portrays **changes to the womb** (13:8)"), ArticleVersus.Side("What is known now", caption: "The womb lining (Endometrium) **thickens** during the menstrual cycle"), quranic: false)),
        ],
    ]
}
#endif
