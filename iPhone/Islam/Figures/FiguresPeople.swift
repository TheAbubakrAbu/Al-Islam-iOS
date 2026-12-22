import SwiftUI

#if os(iOS)
extension ArticleFigures {
    static let people: [String: ArticleFigure] = [
        // MARK: The Prophet's life and family
        "propheticFamily": ArticleFigure("His family", note: "All his children but Ibrahim were Khadijah\u{2019}s. His descendants come through Fatimah.", .kin(FigureKin(people: [
            .init("muttalib", "Abd al-Muttalib", row: 0, x: 0.5, paint: 7),
            .init("abutalib", "Abu Talib", row: 1, x: 0.14, of: ["muttalib"]), .init("abdullah", "Abdullah", row: 1, x: 0.41, of: ["muttalib"]), .init("abbas", "Al-Abbas", row: 1, x: 0.67, of: ["muttalib"]), .init("hamzah", "Hamzah", row: 1, x: 0.9, of: ["muttalib"]),
            .init("muhammad", "Muhammad \u{FDFA}", row: 2, x: 0.41, of: ["abdullah"], paint: 1), .init("khadijah", "Khadijah", row: 2, x: 0.78, paint: 6),
            .init("ali", "Ali", row: 3, x: 0.12, of: ["abutalib"]), .init("fatimah", "Fatimah", row: 3, x: 0.35, of: ["muhammad"], paint: 6), .init("others", "Zaynab\nRuqayyah\nUmm Kulthum", row: 3, x: 0.61, of: ["muhammad"], paint: 6), .init("sons", "Al-Qasim\nAbdullah\nIbrahim", row: 3, x: 0.88, of: ["muhammad"], paint: 7, note: "died young"),
            .init("hasan", "Al-Hasan", row: 4, x: 0.14, of: ["ali", "fatimah"], paint: 3), .init("husayn", "Al-Husayn", row: 4, x: 0.42, of: ["ali", "fatimah"], paint: 3),
        ], couples: [("muhammad", "khadijah"), ("ali", "fatimah")], rowHeight: 68))),
        "cloakFamily": ArticleFigure("The family of the cloak", note: "He covered these four with his cloak and said: these are my household (Sahih Muslim 2424). His wives are his household by the Quran itself (33:28-34).", .kin(FigureKin(people: [
            .init("m", "Muhammad \u{FDFA}", row: 0, x: 0.5, paint: 1), .init("fatimah", "Fatimah", row: 1, x: 0.66, of: ["m"], paint: 6), .init("ali", "Ali", row: 1, x: 0.3, note: "his cousin"),
            .init("hasan", "Al-Hasan", row: 2, x: 0.33, of: ["fatimah", "ali"], paint: 3), .init("husayn", "Al-Husayn", row: 2, x: 0.67, of: ["fatimah", "ali"], paint: 3),
        ], couples: [("ali", "fatimah")]))),
        "seerahYears": ArticleFigure("Sixty-three years", note: "By lunar age. The scholars differ over the exact year of his birth by a year or two.", .lives(FigureLives(from: 0, to: 63, ticks: [0, 20, 40, 60], rows: [
            .init("Before the revelation", 0, 40, 7, when: "40 years"), .init("With Khadijah", 25, 50, 6, when: "about 25 years"), .init("Calling in Makkah", 40, 53, 2, when: "13 years"), .init("In Madinah", 53, 63, 1, when: "10 years"),
        ], era: "", marks: [(40, "the first revelation"), (53, "the Hijrah")]))),
        "seerahMap": ArticleFigure("The places of his life", .map(FigureMap(west: 34.5, east: 43.5, north: 32.5, south: 20, places: [
            .init("Makkah", 21.4225, 39.826, .left, "Born here, and called here for thirteen years", mark: .kaabah), .init("Madinah", 24.467, 39.611, .right, "Ten years, and his resting place"), .init("Ta\u{2019}if", 21.27, 40.416, .right, "Its people stoned him"), .init("Badr", 23.78, 38.79, .left, "2 AH", mark: .battle), .init("Khaybar", 25.698, 39.29, .right, "7 AH", mark: .battle), .init("Tabuk", 28.383, 36.566, .right, "9 AH, his last expedition"), .init("Mu\u{2019}tah", 31.09, 35.7, .right, "8 AH: he sent the army, and was not in it", mark: .battle),
        ], scale: 200))),
        "hijrahMap": ArticleFigure("The road of the Hijrah", note: "They left by the south, to the cave of Thawr, then took the coast road, away from the caravans. The line is the biographers\u{2019} road, simplified.", .map(FigureMap(west: 36.8, east: 42.4, north: 25.6, south: 20.6, places: [
            .init("Makkah", 21.4225, 39.826, .right, "Left by night, with three nights in the cave", mark: .kaabah), .init("Madinah", 24.467, 39.611, .right, "Its people came out to meet him"), .init("Quba\u{2019}", 24.2, 39.6, .left, "The first masjid built in Islam"), .init("Rabigh", 22.8, 39.03, .left, "On the coast road"),
        ], routes: [.init(points: [21.36, 39.84, 21.5, 39.35, 22.3, 39.2, 23.1, 39.15, 23.8, 39.3, 24.4, 39.58], paint: 1)], scale: 100))),
        "hijrahDays": ArticleFigure("From Makkah to Quba\u{2019}", note: "About 450 kilometres.", .steps(FigureSteps(steps: [
            .init("bed.double.fill", "His bed", "Ali sleeps in it", paint: 7), .init("triangle.fill", "Thawr", "Three nights in the cave", paint: 0), .init("figure.walk", "The coast road", "With a guide who knew the desert", paint: 2), .init("building.columns.fill", "Quba\u{2019}", "The first masjid", paint: 1), .init("house.fill", "Madinah", "His camel chose the place", paint: 5), .init("person.2.fill", "Brothers", "Each emigrant with an Ansari", paint: 3),
        ]))),
        "abyssiniaMap": ArticleFigure("The first emigration", note: "In the fifth year of the mission, across the Red Sea to a king who wronged no one.", .map(FigureMap(west: 34, east: 45, north: 23, south: 11, places: [
            .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah), .init("Aksum", 14.13, 38.72, .below, "The city of the Najashi"), .init("Shu\u{2018}aybah", 20.7, 39.45, .left, "The old port of Makkah"),
        ], routes: [.init(points: [21.4, 39.8, 20.7, 39.4, 18, 39.2, 15.8, 39.6, 14.2, 38.8], paint: 3)], scale: 200))),
        "battlesMap": ArticleFigure("The battles around Madinah", .map(FigureMap(west: 37.4, east: 41.6, north: 26.2, south: 21, places: [
            .init("Madinah", 24.467, 39.611, .right, "The Trench was dug on its north side, 5 AH"), .init("Badr", 23.78, 38.79, .left, "Ramadan, 2 AH: about 313 against about 1,000", mark: .battle), .init("Khaybar", 25.698, 39.29, .right, "7 AH", mark: .battle), .init("Uhud", 24.78, 39.63, .right, "3 AH, just outside the city", mark: .battle), .init("Makkah", 21.4225, 39.826, .left, "Opened in 8 AH", mark: .kaabah), .init("Hunayn", 21.5, 40.25, .above, "8 AH", mark: .battle),
        ], scale: 100))),
        "badrCount": ArticleFigure("Badr: one against three", note: "A little over three hundred and ten, against about a thousand. Each dot is ten men.", .dots(FigureDots(groups: [.init("The Muslims", 31, 1), .init("Quraysh", 100, 0)], across: 20, apart: true, legend: []))),
        "wivesLives": ArticleFigure("The mothers of the believers", note: "The years each was married to him, before and after the Hijrah (year 1). By the best-known accounts; a few of the dates are reported a year apart.", .lives(FigureLives(from: -28, to: 12, ticks: [-20, -10, 1, 10], rows: [
            .init("Khadijah", -28, -3, 6, when: "about 25 years"), .init("Sawdah", -3, 11, 1, when: "from 3 before"), .init("A\u{2019}ishah", 1, 11, 2, when: "from 1 AH"), .init("Hafsah", 3, 11, 1, when: "from 3 AH"), .init("Zaynab bint Khuzaymah", 4, 4.4, 7, when: "4 AH, a few months"), .init("Umm Salamah", 4, 11, 1, when: "from 4 AH"), .init("Zaynab bint Jahsh", 5, 11, 1, when: "from 5 AH"), .init("Juwayriyah", 5.5, 11, 1, when: "from 5 or 6 AH"), .init("Umm Habibah", 7, 11, 1, when: "from 7 AH"), .init("Safiyyah", 7, 11, 1, when: "from 7 AH"), .init("Maymunah", 7.8, 11, 1, when: "from 7 AH"),
        ], era: "", marks: [(1, "the Hijrah")]))),
        "farewellDays": ArticleFigure("From Arafah to his last day", note: "The ayah that completed the religion came at Arafah. He \u{FDFA} died in Rabi\u{2018} al-Awwal, 11 AH, about three months later.", .ring(FigureRing(kind: .year, parts: [
            FigureRing.days("The Farewell Hajj", 12, 8, 13, 2, "Dhul-Hijjah, 10 AH"), FigureRing.month("His illness", 2, 3, "Safar, 11 AH"), FigureRing.days("His death", 3, 1, 14, 0, "Rabi\u{2018} al-Awwal, on a Monday"),
        ], center: "10\u{2013}11 AH"))),

        // MARK: The caliphs
        "caliphYears": ArticleFigure("The four caliphs side by side", note: "Thirty years in all, as the Prophet \u{FDFA} foretold (Sunan Abi Dawud 4646).", .lives(FigureLives(from: 10, to: 42, ticks: [10, 20, 30, 40], rows: [
            .init("Abu Bakr", 11, 13, 0), .init("Umar", 13, 23, 1), .init("Uthman", 24, 35, 2), .init("Ali", 35, 40, 3), .init("Al-Hasan", 40, 41, 4, when: "some six months"),
        ]))),
        "caliphLands": ArticleFigure("How far Islam reached", note: "Shaded by who was caliph when each land was opened. The edges are soft because no border was drawn.", .map(FigureMap(west: 18, east: 72, north: 44, south: 11, places: [
            .init("Madinah", 24.467, 39.611, .right), .init("Yarmuk", 32.81, 35.95, .left, "15 AH, against the Byzantines", mark: .battle), .init("Qadisiyyah", 31.6, 44.5, .right, "About 15 AH, against the Persians", mark: .battle), .init("Nahawand", 34.19, 48.37, .above, "21 AH", mark: .battle), .init("Fustat", 30.0, 31.23, .left, "Founded by Amr ibn al-As"), .init("Merv", 37.66, 62.19, .right, "Reached under Uthman"),
        ], regions: [.init(name: "Abu Bakr", latitude: 21.5, longitude: 44.6, reach: 7.5, paint: 0, note: "Caliph 11 to 13 AH"), .init(name: "Umar", latitude: 36.6, longitude: 41, reach: 6.5, paint: 1, note: "Caliph 13 to 23 AH"), .init(name: "", latitude: 29.4, longitude: 30.6, reach: 4.5, paint: 1), .init(name: "Uthman", latitude: 31.6, longitude: 60, reach: 7, paint: 2, note: "Caliph 24 to 35 AH"), .init(name: "", latitude: 32, longitude: 21, reach: 4, paint: 2)], scale: 1000))),
        "umarMap": ArticleFigure("The cities of Umar\u{2019}s time", note: "He founded Kufah and Basrah, and rode to Syria himself to receive Jerusalem.", .map(FigureMap(west: 28, east: 52, north: 38, south: 21, places: [
            .init("Madinah", 24.467, 39.611, .right, "The capital"), .init("Jerusalem", 31.778, 35.236, .right, "Received by Umar in person"), .init("Damascus", 33.51, 36.29, .above), .init("Kufah", 32.03, 44.4, .left, "Founded about 17 AH"), .init("Basrah", 30.39, 47.7, .right, "Founded about 14 AH"), .init("Fustat", 30.0, 31.23, .below, "Founded about 21 AH"),
        ], routes: [.init(points: [24.6, 39.5, 27.5, 37.6, 30, 36.2, 31.7, 35.4], paint: 1)]))),
        "uthmanCopies": ArticleFigure("The copies Uthman sent", note: "About 25 AH. The narrations name different numbers of copies; these are the cities most often named, and one stayed in Madinah.", .map(FigureMap(west: 32, east: 51, north: 36, south: 19.5, places: [
            .init("Madinah", 24.467, 39.611, .left, "One was kept here"), .init("Makkah", 21.4225, 39.826, .left, mark: .kaabah), .init("Damascus", 33.51, 36.29, .left, "For Sham"), .init("Kufah", 32.03, 44.4, .above, "With Abu Abd ar-Rahman as-Sulami"), .init("Basrah", 30.39, 47.7, .right, "With Amir ibn Abd Qays"),
        ], routes: [.init(points: [24.2, 39.62, 21.7, 39.8], paint: 0), .init(points: [24.7, 39.5, 28.4, 37.4, 33.2, 36.3], paint: 1), .init(points: [24.7, 39.8, 28.6, 42, 31.8, 44.2], paint: 2), .init(points: [24.5, 39.9, 26.8, 44, 30.1, 47.4], paint: 3)]))),
        "aliMap": ArticleFigure("The years of Ali", .map(FigureMap(west: 34, east: 50, north: 38, south: 23.5, places: [
            .init("Madinah", 24.467, 39.611, .right, "Pledged to in 35 AH"), .init("Kufah", 32.03, 44.4, .left, "His capital, and where he was killed in 40 AH"), .init("Basrah", 30.39, 47.7, .left, "The Camel, 36 AH", mark: .battle), .init("Siffin", 35.95, 39.02, .above, "37 AH", mark: .battle), .init("Nahrawan", 33.6, 44.9, .right, "38 AH, against the Khawarij", mark: .battle),
        ], scale: 200))),
        "karbalaMap": ArticleFigure("The road to Karbala", .map(FigureMap(west: 36, east: 49, north: 35, south: 20, places: [
            .init("Makkah", 21.4225, 39.826, .left, "He set out in Dhul-Hijjah, 60 AH", mark: .kaabah), .init("Madinah", 24.467, 39.611, .left, "His home"), .init("Karbala", 32.616, 44.03, .left, "10 Muharram, 61 AH"), .init("Kufah", 32.03, 44.4, .right, "Its people had written to him"),
        ], routes: [.init(points: [21.6, 39.9, 24.6, 41.4, 28, 43, 31, 43.8, 32.4, 44], paint: 0)], scale: 200))),
        "caliphateAges": ArticleFigure("Thirteen centuries of caliphate", .lives(FigureLives(from: 600, to: 1950, ticks: [600, 1000, 1400, 1800], rows: [
            .init("Rightly guided", 632, 661, 1, when: "632\u{2013}661"), .init("Umayyads", 661, 750, 2, when: "661\u{2013}750, Damascus"), .init("Abbasids", 750, 1258, 3, when: "750\u{2013}1258, Baghdad"), .init("Abbasids in Cairo", 1261, 1517, 7, when: "1261\u{2013}1517, in name"), .init("Ottomans", 1517, 1924, 0, when: "1517\u{2013}1924, Istanbul"),
        ], era: "", marks: [(1258, "the Mongols take Baghdad")]))),
        "caliphateCapitals": ArticleFigure("Where the caliphs ruled from", .map(FigureMap(west: 24, east: 52, north: 44, south: 20, places: [
            .init("Madinah", 24.467, 39.611, .right, "632 to 656"), .init("Kufah", 32.03, 44.4, .right, "Ali, 656 to 661"), .init("Damascus", 33.51, 36.29, .below, "The Umayyads, 661 to 750"), .init("Baghdad", 33.9, 44.4, .above, "The Abbasids, from 762"), .init("Istanbul", 41.01, 28.98, .right, "The Ottomans, to 1924"),
        ], routes: [.init(points: [24.6, 39.8, 28.6, 42.6, 31.9, 44.2], paint: 1), .init(points: [32.1, 44.2, 33.8, 40.6, 33.6, 36.5], paint: 2), .init(points: [33.7, 36.4, 34.8, 40.4, 34, 44.2], paint: 3), .init(points: [34.1, 44.2, 38, 37, 40.8, 29.3], paint: 0, dashed: true)]))),
        "abuBakrYear": ArticleFigure("Two years that held the ummah", .steps(FigureSteps(steps: [
            .init("quote.bubble.fill", "The day he died", "Whoever worshipped Muhammad, Muhammad has died", paint: 7), .init("hands.clap.fill", "The pledge", "At the Saqifah, then in the masjid", paint: 1), .init("flag.fill", "Usamah\u{2019}s army", "Sent as the Prophet \u{FDFA} ordered", paint: 2), .init("shield.fill", "The apostasy", "Zakah and prayer are not parted", paint: 0), .init("book.closed.fill", "The Quran", "Gathered in one volume", paint: 3), .init("person.fill.checkmark", "Umar", "Named before he died", paint: 5),
        ]))),

        // MARK: The Companions
        "narratorBars": ArticleFigure("Who narrated most", note: "Reports counted with their repeated chains, as Ibn al-Jawzi and others count them from the Musnad of Baqi ibn Makhlad.", .bars(FigureBars(bars: [
            .init("Abu Hurayrah", 5374, "5,374", 2), .init("Abdullah ibn Umar", 2630, "2,630"), .init("Anas ibn Malik", 2286, "2,286"), .init("A\u{2019}ishah", 2210, "2,210", 6), .init("Abdullah ibn Abbas", 1660, "1,660"), .init("Jabir ibn Abdullah", 1540, "1,540"), .init("Abu Sa\u{2018}id al-Khudri", 1170, "1,170"),
        ]))),
        "narratorYears": ArticleFigure("Why these seven: they lived long after him", note: "From his \u{FDFA} death in 11 AH to their own. Abu Bakr, who knew him best, lived two years more and narrated little. Dates by the best-known accounts.", .lives(FigureLives(from: 11, to: 95, ticks: [11, 40, 70], rows: [
            .init("Abu Bakr", 11, 13, 0), .init("A\u{2019}ishah", 11, 58, 6, when: "to 57 or 58"), .init("Abu Hurayrah", 11, 59, 2, when: "to about 59"), .init("Ibn Abbas", 11, 68, 1, when: "to 68"), .init("Ibn Umar", 11, 73, 1, when: "to 73"), .init("Abu Sa\u{2018}id", 11, 74, 1, when: "to about 74"), .init("Jabir", 11, 78, 1, when: "to about 78"), .init("Anas", 11, 93, 1, when: "to about 93"),
        ]))),
        "tenPromised": ArticleFigure("The ten in one hadith", note: "Named together by the Prophet \u{FDFA} (Jami\u{2018} at-Tirmidhi 3747). The four caliphs come first.", .steps(FigureSteps(steps: [
            .init("1.circle.fill", "Abu Bakr", paint: 0), .init("2.circle.fill", "Umar", paint: 0), .init("3.circle.fill", "Uthman", paint: 0), .init("4.circle.fill", "Ali", paint: 0), .init("star.fill", "Talhah", paint: 1), .init("star.fill", "Az-Zubayr", paint: 1), .init("star.fill", "Abd ar-Rahman ibn Awf", paint: 1), .init("star.fill", "Sa\u{2018}d", paint: 1), .init("star.fill", "Sa\u{2018}id ibn Zayd", paint: 1), .init("star.fill", "Abu Ubaydah", paint: 1),
        ], numbered: false, columns: 2))),
        "ranksStair": ArticleFigure("In numbers", note: "About how many there were of each. Their ranks go by what they did, and the earlier the higher.", .bars(FigureBars(bars: [
            .init("Heard the Farewell Hajj", 100000, "about 100,000 or more", 7), .init("Entered Makkah in 8 AH", 10000, "10,000", 3), .init("Pledged under the tree, 6 AH", 1400, "about 1,400", 1), .init("Fought at Badr, 2 AH", 313, "about 313", 2), .init("Promised Paradise together", 10, "10", 0),
        ]))),
        "companionCities": ArticleFigure("Where they settled and taught", .map(FigureMap(west: 26, east: 52, north: 37, south: 13, places: [
            .init("Madinah", 24.467, 39.611, .left, "Ibn Umar, A\u{2019}ishah, Zayd, Jabir"), .init("Makkah", 21.4225, 39.826, .left, "Ibn Abbas", mark: .kaabah), .init("Kufah", 32.03, 44.4, .above, "Ibn Mas\u{2018}ud, Ali"), .init("Basrah", 30.39, 47.7, .right, "Anas, Abu Musa"), .init("Damascus", 33.51, 36.29, .left, "Abu ad-Darda\u{2019}, Bilal"), .init("Hims", 34.73, 37.3, .right, "Many who took part in opening Sham"), .init("Fustat", 30.0, 31.23, .below, "Amr ibn al-As and his son Abdullah"), .init("Yemen", 15.35, 44.2, .right, "Mu\u{2018}adh was sent here"),
        ]))),
        "cyprusMap": ArticleFigure("The first Muslim fleet", note: "28 AH. The Prophet \u{FDFA} had told Umm Haram she would be among them (Sahih al-Bukhari 2788).", .map(FigureMap(west: 29.5, east: 39, north: 37.5, south: 31, places: [
            .init("Larnaca", 34.92, 33.62, .left, "Umm Haram is buried by its shore, it is said"), .init("Acre", 32.93, 35.08, .right, "The port of Sham"), .init("Damascus", 33.51, 36.29, .right),
        ], routes: [.init(points: [32.95, 35, 33.8, 34.6, 34.8, 33.8], paint: 3)], scale: 100))),
        "mutahMap": ArticleFigure("Mu\u{2019}tah, 8 AH", note: "Three thousand marched north. Zayd, then Ja\u{2018}far, then Ibn Rawahah fell carrying the banner, and Khalid brought the army home (Sahih al-Bukhari 4261 and 4262).", .map(FigureMap(west: 33, east: 43, north: 33.5, south: 23, places: [
            .init("Madinah", 24.467, 39.611, .right), .init("Mu\u{2019}tah", 31.09, 35.7, .right, mark: .battle), .init("Khaybar", 25.698, 39.29, .right), .init("Tabuk", 28.383, 36.566, .right),
        ], routes: [.init(points: [24.6, 39.4, 26.6, 38, 28.4, 36.8, 30.8, 35.8], paint: 1)], scale: 200))),
        "musabYears": ArticleFigure("From silk to a short cloak", .steps(FigureSteps(steps: [
            .init("sparkles", "Makkah", "Raised in comfort", paint: 2), .init("sailboat.fill", "Abyssinia", "Escaped his family", paint: 3), .init("book.fill", "Madinah", "Its first teacher", paint: 1), .init("flag.fill", "Uhud", "Killed with the banner, 3 AH", paint: 0),
        ], columns: 2))),

        // MARK: The scholars
        "fourImams": ArticleFigure("The four imams side by side", note: "Ash-Shafi\u{2018}i was born the year Abu Hanifah died, and studied with Malik. Ahmad studied with ash-Shafi\u{2018}i.", .lives(FigureLives(from: 70, to: 250, ticks: [100, 150, 200, 250], rows: [
            .init("Abu Hanifah", 80, 150, 0), .init("Malik", 93, 179, 1), .init("Ash-Shafi\u{2018}i", 150, 204, 2), .init("Ahmad", 164, 241, 3),
        ]))),
        "imamsMap": ArticleFigure("The cities of the four imams", .map(FigureMap(west: 27, east: 52, north: 37, south: 19, places: [
            .init("Kufah", 32.03, 44.4, .left, "Abu Hanifah"), .init("Baghdad", 33.34, 44.4, .right, "Ahmad"), .init("Madinah", 24.467, 39.611, .right, "Malik"), .init("Makkah", 21.4225, 39.826, .right, "Where ash-Shafi\u{2018}i grew up", mark: .kaabah), .init("Gaza", 31.5, 34.45, .above, "Where ash-Shafi\u{2018}i was born"), .init("Fustat", 30.0, 31.23, .below, "Where ash-Shafi\u{2018}i died"),
        ], routes: [.init(points: [31.4, 34.6, 26, 37.8, 21.7, 39.7], paint: 2), .init(points: [21.8, 39.8, 24.3, 39.7], paint: 2), .init(points: [24.6, 39.9, 29, 42.6, 33.1, 44.3], paint: 2), .init(points: [33.4, 44, 33.6, 38.6, 30.4, 31.5], paint: 2)]))),
        "imamsChain": ArticleFigure("Teacher to student", note: "A solid line is a student who sat with the teacher; a dotted one passes through a student between them.", .kin(FigureKin(people: [
            .init("hanifah", "Abu Hanifah", row: 0, x: 0.22, paint: 0, note: "Kufah"), .init("malik", "Malik", row: 0, x: 0.68, paint: 1, note: "Madinah"),
            .init("shaybani", "Ash-Shaybani", row: 1, x: 0.22, of: ["hanifah"]), .init("shafii", "Ash-Shafi\u{2018}i", row: 2, x: 0.55, of: ["malik", "shaybani"], paint: 2, note: "Makkah, Egypt"),
            .init("ahmad", "Ahmad", row: 3, x: 0.55, of: ["shafii"], paint: 3, note: "Baghdad"), .init("bukhari", "Al-Bukhari", row: 4, x: 0.24, of: ["ahmad"], paint: 4), .init("muslim", "Muslim", row: 4, x: 0.52, of: ["ahmad"], paint: 4), .init("abudawud", "Abu Dawud", row: 4, x: 0.82, of: ["ahmad"], paint: 4),
        ]))),
        "madhabTree": ArticleFigure("One root, four schools", note: "They agree on the sources and the creed, and differ in how a ruling is drawn from a text.", .kin(FigureKin(people: [
            .init("sources", "Quran and Sunnah", row: 0, x: 0.5, paint: 5), .init("salaf", "The Companions and their students", row: 1, x: 0.5, of: ["sources"]),
            .init("h", "Hanafi", row: 2, x: 0.13, of: ["salaf"], paint: 0, note: "d. 150"), .init("m", "Maliki", row: 2, x: 0.38, of: ["salaf"], paint: 1, note: "d. 179"), .init("s", "Shafi\u{2018}i", row: 2, x: 0.62, of: ["salaf"], paint: 2, note: "d. 204"), .init("a", "Hanbali", row: 2, x: 0.87, of: ["salaf"], paint: 3, note: "d. 241"),
        ]))),
        "scholarAges": ArticleFigure("The scholars across the centuries", .lives(FigureLives(from: 200, to: 1450, ticks: [200, 600, 1000, 1400], rows: [
            .init("At-Tabari", 224, 310, 2), .init("Ibn Taymiyyah", 661, 728, 1), .init("Adh-Dhahabi", 673, 748, 3), .init("Ibn al-Qayyim", 691, 751, 1), .init("Ibn Kathir", 701, 774, 3), .init("Ibn Rajab", 736, 795, 1), .init("Ibn Hajar", 773, 852, 3), .init("Muhammad ibn Abd al-Wahhab", 1115, 1206, 0), .init("Ash-Shawkani", 1173, 1250, 0), .init("Ibn Baz, al-Albani, Ibn al-Uthaymin", 1330, 1421, 5),
        ]))),
        "damascusCircle": ArticleFigure("One circle in Damascus", note: "Ibn Taymiyyah and those who learned with him and from him: born and buried within a century of each other.", .lives(FigureLives(from: 650, to: 780, ticks: [660, 700, 740, 780], rows: [
            .init("Al-Mizzi", 654, 742, 7), .init("Ibn Taymiyyah", 661, 728, 1), .init("Adh-Dhahabi", 673, 748, 3), .init("Ibn al-Qayyim", 691, 751, 2), .init("Ibn Kathir", 701, 774, 0),
        ]))),
        "taymiyyahMap": ArticleFigure("The places of Ibn Taymiyyah\u{2019}s life", .map(FigureMap(west: 27, east: 42, north: 39, south: 28.5, places: [
            .init("Harran", 36.865, 39.03, .above, "Born here, 661 AH"), .init("Damascus", 33.51, 36.29, .right, "Raised, taught and died here"), .init("Cairo", 30.04, 31.24, .right, "Imprisoned, 705 to 707 AH"), .init("Alexandria", 31.2, 29.92, .above, "Imprisoned, 709 AH"),
        ], routes: [.init(points: [36.7, 38.9, 35.2, 37.6, 33.7, 36.4], paint: 1), .init(points: [33.3, 36.1, 31.4, 34.6, 30.1, 31.5], paint: 0), .init(points: [30.2, 31.1, 31, 30.1], paint: 0)], scale: 200))),
        "tabariMap": ArticleFigure("At-Tabari\u{2019}s travels", .map(FigureMap(west: 28, east: 57, north: 40, south: 27, places: [
            .init("Amol", 36.47, 52.35, .above, "Born here, 224 AH"), .init("Rayy", 35.58, 51.44, .right), .init("Baghdad", 33.34, 44.4, .above, "Settled here, and died in 310 AH"), .init("Basrah", 30.39, 47.7, .right), .init("Kufah", 32.03, 44.4, .left), .init("Damascus", 33.51, 36.29, .above, "Syria"), .init("Fustat", 30.0, 31.23, .below, "Egypt"),
        ], routes: [.init(points: [36.4, 52.3, 35.6, 51.4, 33.5, 44.7], paint: 1), .init(points: [33.2, 44.7, 30.6, 47.5], paint: 1), .init(points: [30.6, 47.3, 31.9, 44.7], paint: 1), .init(points: [32.2, 44, 33.6, 40, 33.4, 36.5], paint: 1), .init(points: [33.2, 36.1, 31.2, 34, 30.1, 31.5], paint: 1)]))),
        "najdMap": ArticleFigure("Ad-Dir\u{2018}iyyah, in Najd", .map(FigureMap(west: 34, east: 57, north: 33, south: 13, places: [
            .init("Ad-Dir\u{2018}iyyah", 24.73, 46.57, .below, "Where the call was given a home, 1157 AH"), .init("Al-Uyaynah", 25.6, 46.2, .above, "His birthplace, 1115 AH"), .init("Madinah", 24.467, 39.611, .below, "He studied here"), .init("Basrah", 30.5, 47.78, .right, "And here"), .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah),
        ]))),
        "generations": ArticleFigure("The best generations", note: "The best of people are my generation, then those after them, then those after them (Sahih al-Bukhari 2652). The years are when the last of each is generally said to have died.", .lives(FigureLives(from: 0, to: 230, ticks: [0, 50, 100, 150, 200], rows: [
            .init("The Companions", 0, 110, 1, when: "to about 110 AH"), .init("Their students", 20, 181, 2, when: "to about 181 AH"), .init("The students\u{2019} students", 90, 220, 3, when: "to about 220 AH"),
        ]))),
    ]
}
#endif
