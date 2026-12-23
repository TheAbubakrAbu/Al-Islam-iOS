import SwiftUI

#if os(iOS)
// The figures of the prophecies, the prophets' miracles and the miracles of the Quran. A sign that has not come is
// given no date and no picture. A hadith is cited by the number its article cites it by.

extension ArticleFigures {
    private static func fed(_ title: String, _ note: String, _ people: Int, _ who: String, across: Int, from few: String) -> ArticleFigure {
        ArticleFigure(title, note: note, .dots(FigureDots(groups: [.init(few, 1, 0), .init(who, people, 1)], across: across, apart: true)))
    }

    static let signs: [String: ArticleFigure] = [
        // MARK: The prophecies
        "romeMap": ArticleFigure("The war the Quran spoke of", note: "Persia took the cities of the Roman East one after another; the āyahs came down while it was winning (Quran 30:2–5; Jāmiʿ at-Tirmidhī 3193).", .map(FigureMap(west: 25.5, east: 50, north: 42.8, south: 28.5, places: [
            .init("Constantinople", 41.01, 28.98, .below, "Caesar’s city, besieged and not taken"), .init("Antioch", 36.2, 36.16, .above, "Lost to Persia, 613"), .init("Damascus", 33.51, 36.29, .right, "Lost, 613"), .init("Jerusalem", 31.778, 35.236, .right, "Lost, 614"), .init("Alexandria", 31.2, 29.92, .above, "Lost, about 619"), .init("Nineveh", 36.36, 43.16, .above, "Heraclius breaks the Persian army, late 627", mark: .battle), .init("Ctesiphon", 33.09, 44.58, .right, "The Persian capital"),
        ], routes: [.init(points: [34.2, 43.8, 35.6, 40, 36.1, 36.9, 33.9, 36.6, 32, 35.5, 31, 32.6, 31.1, 30.3], paint: 0), .init(points: [40.8, 30, 40.4, 36, 39, 41.4, 36.8, 43.1], paint: 3)]))),
        "empiresMap": ArticleFigure("Two empires, named while they stood", note: "When Chosroes perishes there will be no Chosroes after him, and when Caesar perishes no Caesar after him (Ṣaḥīḥ al-Bukhārī 3618). Ash-Shāfiʿī read Caesar’s half as his rule over Shām.", .map(FigureMap(west: 20, east: 68, north: 44, south: 20, places: [
            .init("Madinah", 24.467, 39.611, .right, "Where he said it"), .init("Damascus", 33.51, 36.29, .left, "Opened, 14 AH"), .init("Ctesiphon", 33.09, 44.58, .below, "Opened, 16 AH"), .init("Fusṭāṭ", 30.0, 31.23, .left, "Egypt opened, by 21 AH"), .init("Merv", 37.66, 62.19, .below, "Where the last Chosroes died, 651"),
        ], regions: [.init(name: "Rome", latitude: 38.6, longitude: 31.6, reach: 7, paint: 3, note: "The Caesars, driven out of Shām and Egypt"), .init(name: "Persia", latitude: 32.6, longitude: 54.6, reach: 7.5, paint: 2, note: "The Chosroes, whose line ended in 651")], scale: 1000))),
        "truceBars": ArticleFigure("What two years of truce did", note: "Al-Ḥudaybiyah, 6 AH, and the opening of Makkah, 8 AH (Ṣaḥīḥ al-Bukhārī 4154 and 4276). Jābir is reported to have said 1,500 as well (3576).", .bars(FigureBars(bars: [.init("Turned back at al-Ḥudaybiyah", 1400, "about 1,400", 7), .init("Entered Makkah two years later", 10000, "10,000", 1)]))),
        "hudaybiyahMap": ArticleFigure("Al-Ḥudaybiyah, at the edge of the Ḥaram", note: "Some twenty kilometres short of the Kaʿbah. The road home brought Sūrah al-Fatḥ, and Khaybar the next year.", .map(FigureMap(west: 37.6, east: 41.4, north: 26.3, south: 20.9, places: [
            .init("Makkah", 21.4225, 39.826, .right, "Entered in 7 AH for ʿumrah, and opened in 8 AH", mark: .kaabah), .init("Al-Ḥudaybiyah", 21.45, 39.6, .left, "The truce, 6 AH"), .init("Madinah", 24.467, 39.611, .right), .init("Khaybar", 25.698, 39.29, .right, "Opened, 7 AH", mark: .battle),
        ], routes: [.init(points: [24.35, 39.5, 23.2, 39.1, 22.2, 39.2, 21.55, 39.55], paint: 1)], scale: 100))),
        "hiraMap": ArticleFigure("A woman, alone, from al-Ḥīrah to the Kaʿbah", note: "More than 1,200 kilometres of desert. ʿAdī ibn Ḥātim lived to see her, and was among those who opened Chosroes’ treasure (Ṣaḥīḥ al-Bukhārī 3595).", .map(FigureMap(west: 37, east: 47.8, north: 34.2, south: 20.4, places: [
            .init("Al-Ḥīrah", 31.98, 44.45, .left, "Where she sets out"), .init("Ctesiphon", 33.09, 44.58, .above, "Chosroes’ treasure, opened in 16 AH"), .init("Madinah", 24.467, 39.611, .left, "Where he said it"), .init("Makkah", 21.4225, 39.826, .left, "Where she circles the House", mark: .kaabah),
        ], routes: [.init(points: [31.7, 44.3, 28.8, 43.2, 25.4, 42.2, 22.8, 40.8, 21.6, 40.0], paint: 1)], scale: 200))),
        "khosrowYears": ArticleFigure("After the letter was torn", note: "He tore it up (Ṣaḥīḥ al-Bukhārī 7264), and the Prophet \u{FDFA} prayed that they be torn apart, as Saʿīd ibn al-Musayyab reported. Several others held the throne for a few weeks each.", .lives(FigureLives(from: 620, to: 655, ticks: [625, 630, 635, 640, 645, 650], rows: [
            .init("Khosrow II", 620, 628, 0, when: "from 590, killed by his son", fades: true), .init("Kavad II", 628, 628.7, 7, when: "months"), .init("Ardashir III, a child", 628.7, 630.3, 7, when: "to 630"), .init("Shahrbaraz, a general", 630.3, 630.5, 7, when: "weeks"), .init("Two daughters of Khosrow", 630.5, 631.6, 7, when: "630–631"), .init("Yazdegerd III, the last", 632, 651, 2, when: "632–651"),
        ], era: ""))),
        "ctesiphonMap": ArticleFigure("The road to the White Palace", note: "He \u{FDFA} said a band of the Muslims would open the treasure of Chosroes, in the White Palace (Ṣaḥīḥ Muslim 2919b). Saʿd ibn Abī Waqqāṣ took it in 16 AH.", .map(FigureMap(west: 42.6, east: 48.6, north: 34.4, south: 29.9, places: [
            .init("Al-Qādisiyyah", 31.6, 44.5, .left, "The battle, about 15 AH", mark: .battle), .init("Ctesiphon", 33.09, 44.58, .right, "The White Palace, 16 AH"), .init("Kūfah", 32.03, 44.4, .left, "Founded by Saʿd the next year"), .init("Baṣrah", 30.39, 47.7, .left),
        ], routes: [.init(points: [31.65, 44.62, 32.4, 44.95, 33.0, 44.66], paint: 1)], scale: 100))),
        "threeLands": ArticleFigure("The lands he named", note: "Yemen, then Shām, then Iraq (Ṣaḥīḥ al-Bukhārī 1875), and in another hadith Iraq, Shām and Egypt by the names of their own coins and measures (Ṣaḥīḥ Muslim 2896).", .map(FigureMap(west: 27, east: 53, north: 37.5, south: 11.6, places: [
            .init("Madinah", 24.467, 39.611, .right, "He said Madinah would be better for those who left"), .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah),
        ], regions: [.init(name: "Yemen", latitude: 15.4, longitude: 45.4, reach: 3.6, paint: 5, note: "In his last years"), .init(name: "Shām", latitude: 33.6, longitude: 37.6, reach: 3.2, paint: 1, note: "13 to 16 AH; the mudd and the dinar"), .init(name: "Iraq", latitude: 32.2, longitude: 45.4, reach: 3.2, paint: 2, note: "14 to 16 AH; the qafīz and the dirham"), .init(name: "Egypt", latitude: 29.4, longitude: 30.9, reach: 3, paint: 3, note: "By 21 AH; the irdabb and the dinar")]))),
        "yemenMap": ArticleFigure("From Ṣanʿāʾ to Ḥaḍramawt", note: "Nearly 500 kilometres, with nothing to fear but Allah, and the wolf for one’s sheep: said to men being tortured in Makkah (Ṣaḥīḥ al-Bukhārī 6943).", .map(FigureMap(west: 37.4, east: 52, north: 23.4, south: 11.8, places: [
            .init("Makkah", 21.4225, 39.826, .right, "Where he said it, in the shade of the Kaʿbah", mark: .kaabah), .init("Ṣanʿāʾ", 15.35, 44.2, .left, "Where the rider sets out"), .init("Ḥaḍramawt", 15.93, 48.63, .above, "Where he arrives"),
        ], routes: [.init(points: [15.4, 44.5, 15.6, 46.2, 15.9, 48.2], paint: 1)], scale: 200))),
        "steppeMap": ArticleFigure("The riders from the steppe", note: "Written down by al-Bukhārī, who died in 256 AH, three and a half centuries before they came. Many scholars read the hadith as the Mongols; it gives no date (Ṣaḥīḥ al-Bukhārī 2928).", .map(FigureMap(west: 40, east: 78, north: 50, south: 29, places: [
            .init("Bukhara", 39.77, 64.43, .left, "Taken, 1220"), .init("Samarkand", 39.65, 66.96, .right, "Taken, 1220"), .init("Nishapur", 36.21, 58.8, .below, "Taken, 1221"), .init("Baghdād", 33.34, 44.4, .below, "Sacked, 656 AH, 1258", mark: .battle),
        ], routes: [.init(points: [47.6, 76.5, 44.4, 70, 40.6, 66.2], paint: 0), .init(points: [39.2, 63.4, 36.9, 59.4], paint: 0), .init(points: [36.2, 57.6, 35.4, 51, 33.8, 45.4], paint: 0)], scale: 1000))),
        "wivesAfter": ArticleFigure("The longest arm came first", note: "Years each lived after him \u{FDFA}. Zaynab, who gave the most in charity, was the first to follow (Ṣaḥīḥ Muslim 2452). The later dates are reported a few years apart, and some place Sawdah’s at the end of ʿUmar’s caliphate, still after Zaynab’s.", .bars(FigureBars(bars: [
            .init("Zaynab bint Jaḥsh", 9, "d. 20 AH", 1), .init("Umm Ḥabībah", 33, "d. 44 AH", 7), .init("Ḥafṣah", 34, "d. 45 AH", 7), .init("Ṣafiyyah", 39, "d. about 50 AH", 7), .init("Maymūnah", 40, "d. about 51 AH", 7), .init("Sawdah", 43, "d. about 54 AH", 7), .init("Juwayriyah", 45, "d. about 56 AH", 7), .init("ʿĀʾishah", 46, "d. 57 or 58 AH", 7), .init("Umm Salamah", 50, "d. about 61 AH", 7),
        ]))),
        "sixSigns": ArticleFigure("Six signs, told in order", note: "“Count six signs that indicate the approach of the Hour” (Ṣaḥīḥ al-Bukhārī 3176). Five have come, in the order he gave.", .steps(FigureSteps(steps: [
            .init("moon.fill", "His death", "11 AH", paint: 7), .init("building.columns.fill", "Jerusalem opened", "Under ʿUmar", paint: 1), .init("bandage.fill", "A plague", "ʿAmwās, 18 AH", paint: 0), .init("banknote.fill", "Wealth overflows", "Under ʿUthmān", paint: 2), .init("house.fill", "Strife in every home", "From 35 AH", paint: 4), .init("hourglass", "A truce, then war", "Still awaited", paint: 3),
        ]))),
        "eastWest": ArticleFigure("Its east and its west", note: "Within about a century of his \u{FDFA} death. An-Nawawī noticed that the reach did run east and west, and far less north and south (Ṣaḥīḥ Muslim 2889).", .map(FigureMap(west: -13, east: 80, north: 49, south: 9, places: [
            .init("Cordoba", 37.88, -4.78, .above, "Opened, 92 to 93 AH"), .init("Kairouan", 35.68, 10.1, .below, "Founded, 50 AH"), .init("Damascus", 33.51, 36.29, .above, "The capital of the Umayyads"), .init("Madinah", 24.467, 39.611, .below, "Where it began"), .init("Samarkand", 39.65, 66.96, .above, "Opened, 93 AH"), .init("Multan", 30.2, 71.47, .below, "In Sind, about 94 AH"),
        ], routes: [.init(points: [25.6, 38.4, 31, 31, 34, 14, 35, -2, 37.2, -4.6], paint: 1), .init(points: [26, 41, 32, 48, 36.6, 59, 39.3, 65.8], paint: 1)], scale: 2000))),
        "liarsMap": ArticleFigure("Where the first liars rose", note: "Two gold bracelets blown away in a dream: the liar of Ṣanʿāʾ and the liar of al-Yamāmah (Ṣaḥīḥ al-Bukhārī 4375).", .map(FigureMap(west: 36.6, east: 51.4, north: 29.6, south: 13, places: [
            .init("Madinah", 24.467, 39.611, .left, "Where he told the dream"), .init("Al-Yamāmah", 24.2, 46.9, .right, "Musaylimah, killed in 12 AH", mark: .battle), .init("Ṣanʿāʾ", 15.35, 44.2, .right, "Al-Aswad al-ʿAnsī, killed in his palace, 11 AH", mark: .battle), .init("Buzākhah", 27.3, 42.0, .right, "Ṭulayḥah, who later repented and fought for Islam", mark: .battle),
        ], scale: 200))),
        "busraMap": ArticleFigure("Seen from Madinah to Buṣrā", note: "Some 950 kilometres apart. The hadith tells of a fire from the Ḥijāz that lights the necks of the camels at Buṣrā (Ṣaḥīḥ al-Bukhārī 7118). Al-Bukhārī died four centuries before it came.", .map(FigureMap(west: 33.2, east: 44, north: 34.2, south: 22.6, places: [
            .init("Madinah", 24.467, 39.611, .left, "Its people saw it, and told an-Nawawī"), .init("The fire of 654 AH", 24.34, 39.79, .right, "A fissure in Ḥarrat Rahāṭ, 1256 CE", mark: .peak), .init("Buṣrā", 32.52, 36.48, .right, "Where its glow was reported"), .init("Damascus", 33.51, 36.29, .above, "Where an-Nawawī wrote of it"),
        ], routes: [.init(points: [24.8, 39.5, 28.4, 37.4, 32.2, 36.5], paint: 0, dashed: true)], scale: 200))),
        "towerBars": ArticleFigure("How high the herders build", note: "Barefoot, destitute herders of sheep, competing in tall buildings: a sign he \u{FDFA} gave Jibrīl (Ṣaḥīḥ Muslim 8a).", .bars(FigureBars(bars: [
            .init("Burj Khalifa, Dubai", 828, "828 m, 2010", 0), .init("The clock towers, Makkah", 601, "601 m, 2012", 2), .init("Kingdom Centre, Riyadh", 302, "302 m, 2002", 3), .init("The Great Pyramid, when new", 146, "about 146 m", 7), .init("A herder’s tent", 3, "about 3 m", 1),
        ]))),
        "trialYears": ArticleFigure("The door, and what came through it", note: "Ḥudhayfah told ʿUmar that the door between them and the trials would be broken, not opened (Ṣaḥīḥ al-Bukhārī 3586).", .lives(FigureLives(from: 10, to: 78, ticks: [20, 30, 40, 50, 60, 70], rows: [
            .init("ʿUmar killed at prayer", 23, 24, 0, when: "23 AH"), .init("ʿUthmān killed at home", 35, 36, 0, when: "35 AH"), .init("The Camel", 36, 37, 2, when: "36 AH"), .init("Ṣiffīn", 37, 38, 2, when: "37 AH"), .init("An-Nahrawān", 38, 39, 2, when: "38 AH"), .init("ʿAlī killed at Kūfah", 40, 41, 0, when: "40 AH"), .init("Al-Ḥusayn killed at Karbalāʾ", 61, 62, 0, when: "61 AH"), .init("Madinah sacked, al-Ḥarrah", 63, 64, 2, when: "63 AH"), .init("Makkah besieged", 64, 65, 2, when: "64 AH"),
        ]))),
        "sectDots": ArticleFigure("Seventy-three", note: "Seventy-one before him, then seventy-two, and seventy-three in his own ummah, one of them saved: the main body (Sunan Ibn Mājah 3992; see Sunan Abī Dāwūd 4596).", .dots(FigureDots(groups: [.init("The main body", 1, 1), .init("Sects that split from it", 72, 7)], across: 15))),
        "badrRoutes": ArticleFigure("The caravan and the army", note: "Allah promised them one of the two groups (Quran 8:7). The caravan slipped by along the coast.", .map(FigureMap(west: 36.4, east: 41.2, north: 26.6, south: 20.9, places: [
            .init("Badr", 23.78, 38.79, .right, "17 Ramaḍān, 2 AH", mark: .battle), .init("Madinah", 24.467, 39.611, .right, "About three hundred and thirteen set out"), .init("Makkah", 21.4225, 39.826, .right, "About a thousand marched", mark: .kaabah),
        ], routes: [.init(points: [26.3, 36.9, 25, 37.5, 23.9, 38.3, 22.9, 38.95, 21.9, 39.25, 21.5, 39.6], paint: 2), .init(points: [24.35, 39.5, 23.86, 38.98], paint: 1), .init(points: [21.65, 39.9, 22.6, 39.6, 23.6, 38.95], paint: 0)], scale: 100))),
        "palmsMap": ArticleFigure("A land of palms", note: "He thought of al-Yamāmah or Ḥajar, both known for their dates, and it was Yathrib (Ṣaḥīḥ al-Bukhārī 3622).", .map(FigureMap(west: 37.4, east: 51.4, north: 28, south: 19.8, places: [
            .init("Makkah", 21.4225, 39.826, .right, "Where he saw the dream", mark: .kaabah), .init("Yathrib", 24.467, 39.611, .left, "Madinah: the Hijrah, 622"), .init("Al-Yamāmah", 24.2, 46.9, .below, "His first thought"), .init("Ḥajar", 25.4, 49.6, .above, "Or here, near the Gulf"),
        ], routes: [.init(points: [21.7, 39.7, 23, 39.2, 24.25, 39.5], paint: 1), .init(points: [21.6, 40.2, 23, 43.6, 24.1, 46.5], paint: 7, dashed: true)], scale: 200))),
        "euphratesMap": ArticleFigure("The Euphrates", note: "Where along the river, and when, the hadith does not say. Whoever is there should take none of its gold (Ṣaḥīḥ al-Bukhārī 7119).", .map(FigureMap(west: 36, east: 49.4, north: 40.4, south: 29.4, places: [
            .init("Raqqah", 35.95, 39.01, .left, "On its middle course"), .init("Kūfah", 32.03, 44.4, .left, "On its western branch"), .init("Baṣrah", 30.39, 47.7, .left, "Near its mouth"), .init("Baghdād", 33.34, 44.4, .right, "On the Tigris, its twin"),
        ], scale: 200))),

        // MARK: The prophets' miracles
        "signAges": ArticleFigure("Each sign spoke to its age", note: "“Every Prophet was given miracles because of which people believed, but what I have been given, is Divine Inspiration” (Ṣaḥīḥ al-Bukhārī 4981).", .steps(FigureSteps(steps: [
            .init("line.diagonal", "Mūsā", "Egypt’s court prized magic: a staff that swallowed it", paint: 2), .init("eye.fill", "ʿĪsā", "His people prized healing: the blind saw", paint: 5), .init("text.book.closed.fill", "Muḥammad \u{FDFA}", "The Arabs prized speech: a Book", paint: 1),
        ], numbered: false))),
        "israMap": ArticleFigure("By night, from the one masjid to the other", note: "About 1,240 kilometres in a straight line, a month’s journey for a caravan, and back before dawn (Quran 17:1).", .map(FigureMap(west: 32, east: 43, north: 33.6, south: 20.2, places: [
            .init("Al-Aqṣā", 31.778, 35.236, .left, "Then raised through the heavens"), .init("Makkah", 21.4225, 39.826, .left, "He \u{FDFA} was back by morning", mark: .kaabah),
        ], routes: [.init(points: [21.9, 39.7, 27, 38.1, 31.4, 35.5], paint: 4, dashed: true)], scale: 200))),
        "nakhlahMap": ArticleFigure("Nakhlah, between Makkah and aṭ-Ṭāʾif", note: "Reciting at Fajr on the road, not knowing who listened (Ṣaḥīḥ al-Bukhārī 773; Quran 72:1).", .map(FigureMap(west: 39.05, east: 40.75, north: 22.2, south: 20.9, places: [
            .init("Makkah", 21.4225, 39.826, .left, mark: .kaabah), .init("Nakhlah", 21.75, 40.14, .right, "Where the jinn stopped to listen"), .init("Aṭ-Ṭāʾif", 21.27, 40.42, .left),
        ], scale: 20))),
        "waterMany": fed("From one small vessel", "Al-Ḥudaybiyah. Jābir was asked how many they were: “Even if we had been one-hundred-thousand, it would have been sufficient for us, but we were fifteen-hundred” (Ṣaḥīḥ al-Bukhārī 3576).", 1500, "Those who drank and made wuḍūʾ", across: 50, from: "One small vessel"),
        "trenchMany": fed("One small goat, a thousand men", "Jābir’s house in the days of the Trench. The pot was still bubbling when they left (Ṣaḥīḥ al-Bukhārī 4102).", 1000, "Those who ate", across: 40, from: "One goat and a ṣāʿ of barley"),
        "zaynabMany": fed("One pot, three hundred guests", "The wedding feast of Zaynab, ten at a time (Ṣaḥīḥ Muslim 1428g).", 300, "Those who ate", across: 30, from: "One pot of hays"),
        "sheepMany": fed("One sheep, a hundred and thirty men", "And food was left over in both bowls (Ṣaḥīḥ al-Bukhārī 2618).", 130, "Those who ate", across: 26, from: "One sheep"),
        "talhahMany": fed("A few loaves, eighty men", "Seventy or eighty, ten at a time, in the house of Abū Ṭalḥah (Ṣaḥīḥ al-Bukhārī 3578).", 80, "Those who ate", across: 20, from: "A few loaves of barley"),
        "waterPlaces": ArticleFigure("It happened more than once", note: "Ṣaḥīḥ al-Bukhārī 3572 to 3576. The numbers are the ones the narrators give.", .bars(FigureBars(bars: [.init("Al-Ḥudaybiyah", 1500, "1,500 people", 1), .init("Az-Zawrāʾ, in Madinah", 300, "about 300", 3), .init("From a stone basin", 80, "80", 2), .init("On a journey", 70, "about 70", 0)]))),
        "fedByFew": ArticleFigure("Fed from a little", note: "Counted by those who were there.", .bars(FigureBars(bars: [
            .init("Water at al-Ḥudaybiyah", 1500, "1,500 from one vessel", 3), .init("Scraps on a mat", 1400, "1,400, on an expedition", 2), .init("Jābir’s goat", 1000, "1,000, at the Trench", 0), .init("Zaynab’s wedding", 300, "about 300, from a pot", 6), .init("One sheep", 130, "130", 5), .init("Umm Sulaym’s loaves", 80, "70 or 80", 1),
        ]))),
        "tabukRoad": ArticleFigure("The road to Tabūk", note: "About 30,000 marched in the heat, by the early biographers. He told Muʿādh he might live to see the place full of gardens (Ṣaḥīḥ Muslim 706c).", .map(FigureMap(west: 34.6, east: 42, north: 29.6, south: 23.4, places: [
            .init("Madinah", 24.467, 39.611, .right, "Rajab, 9 AH"), .init("Al-Ḥijr", 26.79, 37.95, .right, "He hurried them past the homes of Thamūd"), .init("Tabūk", 28.383, 36.566, .right, "A thread of water, and then enough for all"),
        ], routes: [.init(points: [24.6, 39.4, 26.6, 38.1, 28.2, 36.7], paint: 1)], scale: 100))),
        "anasLife": ArticleFigure("One prayer, and the years after it", note: "He \u{FDFA} prayed that his wealth and his children be many (Ṣaḥīḥ Muslim 2481b). Anas outlived nearly every other Companion; the years are the best known of several reported.", .lives(FigureLives(from: -15, to: 100, ticks: [1, 25, 50, 75], rows: [
            .init("Anas ibn Mālik", -10, 93, 1, when: "about 10 before to 93 AH"), .init("Ten years in his service", 1, 11, 2, when: "to 11 AH"),
        ]))),
        "signPlaces": ArticleFigure("Where they were seen", note: "Most were seen by a company or an army, and told by those who stood there.", .map(FigureMap(west: 35.6, east: 41.6, north: 29.2, south: 20.8, places: [
            .init("Tabūk", 28.383, 36.566, .right, "A thread of water became enough for an army"), .init("Khaybar", 25.698, 39.29, .right, "ʿAlī’s eyes were healed"), .init("Madinah", 24.467, 39.611, .right, "The trunk wept, and the rain came at his prayer"), .init("Badr", 23.78, 38.79, .left, "Help was sent down"), .init("Al-Ḥudaybiyah", 21.45, 39.55, .left, "Fifteen hundred drank from one vessel"), .init("Makkah", 21.4225, 39.826, .above, "The moon was split", mark: .kaabah), .init("Ḥunayn", 21.5, 40.25, .right, "A handful of dust turned an army"),
        ], scale: 100))),
        "signsLine": ArticleFigure("The signs, prophet by prophet", .steps(FigureSteps(steps: [
            .init("sailboat.fill", "Nūḥ", "The Ark", paint: 3), .init("wind", "Hūd", "The wind", paint: 7), .init("drop.fill", "Ṣāliḥ", "The she-camel’s share of water", paint: 2), .init("flame.fill", "Ibrāhīm", "A fire made cool", paint: 0), .init("tshirt.fill", "Yūsuf", "The shirt", paint: 6), .init("water.waves", "Ayyūb", "The spring", paint: 3), .init("arrow.left.and.right", "Mūsā", "The sea", paint: 1), .init("shield.fill", "Dāwūd", "Iron made soft", paint: 7), .init("tornado", "Sulaymān", "The wind at his command", paint: 4), .init("moon.stars.fill", "Yūnus", "Three darknesses", paint: 3), .init("eye.fill", "ʿĪsā", "The blind healed", paint: 5), .init("text.book.closed.fill", "Muḥammad \u{FDFA}", "The Quran", paint: 1),
        ]))),
    ]

    static let creation: [String: ArticleFigure] = [
        // MARK: The miracles of the Quran
        "seaLight": ArticleFigure("Light, going down", note: "Depths true to scale, as NOAA gives them. The āyah speaks of darknesses in a deep sea, a wave above it, above that a wave, above that clouds (Quran 24:40).", .nature(.seaLight)),
        "saltWedge": ArticleFigure("Where a river meets the sea", note: "The boundary holds while the water moves, and slowly mixes along its edge. “One fresh and sweet and one salty and bitter, and He placed between them a barrier” (Quran 25:53).", .nature(.saltWedge)),
        "mountainRoot": ArticleFigure("A mountain and its root", note: "Heights and depths true to one scale. The Quran calls the mountains stakes, or pegs (78:7); much of a peg is what you do not see. The 250 km some give for the Himalaya is how deep the plate beneath it has been pushed, not its crust.", .nature(.mountainRoot)),
        "waterRound": ArticleFigure("The round of water", .nature(.waterRound)),
        "airLayers": ArticleFigure("The roof over us", note: "Heights true to scale, as NASA gives them. “And We made the sky a protected ceiling” (Quran 21:32).", .nature(.airLayers)),
        "magnet": ArticleFigure("A shield no one can see", note: "Not to scale: the sun is far larger, and far away.", .nature(.magnet)),
        "rainBuild": ArticleFigure("The order of the āyah", note: "“Allah drives clouds? Then He brings them together, then He makes them into a mass, and you see the rain emerge from within it” (Quran 24:43).", .nature(.rainBuild)),
        "skinLayers": ArticleFigure("Where a burn is felt", note: "A burn deep enough to destroy these endings can hurt less at its centre than a shallow one.", .nature(.skin)),
        "rockWater": ArticleFigure("Water inside a rock", note: "“There are some of them that split open and water comes out” (Quran 2:74).", .nature(.rock)),
        "faultSlip": ArticleFigure("Ground that slips", .nature(.fault)),
        "moonMirror": ArticleFigure("One lamp, and one mirror", note: "Not to scale. “It is He who made the sun a shining light and the moon a derived light” (Quran 10:5).", .nature(.moonMirror)),
        "sinkhole": ArticleFigure("How the ground opens", .nature(.sinkhole)),
        "prints": ArticleFigure("Three patterns, endless prints", note: "Every fingertip is one of these or a mix, and no two have been found alike.", .nature(.prints)),
        "starLight": ArticleFigure("You see where they were", note: "Not to scale: each is many times farther than the last.", .nature(.starLight)),
        "waterShare": ArticleFigure("All the water on Earth", note: "In a hundred drops, rounded from the U.S. Geological Survey’s figures. Rivers and lakes are far less than one of them.", .dots(FigureDots(groups: [.init("Salt", 97, 3), .init("Fresh, frozen in ice", 2, 7), .init("Fresh, in the ground, rivers and lakes", 1, 1)], across: 20))),
        "cloudWeight": ArticleFigure("The weight of a cloud", note: "A small fair-weather cloud, a kilometre across. It stays up because the weight is spread through a vast space of rising air.", .bars(FigureBars(bars: [.init("One small cloud", 500, "about 500 tonnes", 3), .init("A loaded jumbo jet", 400, "about 400 tonnes", 7), .init("A family car", 1.5, "about 1.5 tonnes", 2)]))),
        "camelDrink": ArticleFigure("How fast a thirsty camel drinks", .bars(FigureBars(bars: [.init("A camel, in three minutes", 200, "about 200 litres", 2), .init("A person, in a whole day", 2.5, "2 to 3 litres", 3)]))),
        "genderPairs": ArticleFigure("Which one decides", note: "The mother can give only an X. What the father gives, X or Y, is what makes a girl or a boy.", .kin(FigureKin(people: [
            .init("mother", "Mother", row: 0, x: 0.28, paint: 6, note: "X X"), .init("father", "Father", row: 0, x: 0.72, paint: 3, note: "X Y"),
            .init("girl", "A girl", row: 1, x: 0.28, of: ["mother", "father"], paint: 6, note: "X from him"), .init("boy", "A boy", row: 1, x: 0.72, of: ["mother", "father"], paint: 3, note: "Y from him"),
        ], rowHeight: 74))),
        "womblining": ArticleFigure("The lining, thin and thick", note: "Across one month, as the article gives it. “Allah knows what every female carries and what the wombs lose [prematurely] or exceed” (Quran 13:8).", .bars(FigureBars(bars: [.init("At its thinnest", 2, "2 mm", 7), .init("At its thickest", 16, "16 mm", 6)]))),
    ]
}
#endif
