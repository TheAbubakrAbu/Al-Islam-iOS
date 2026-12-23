import SwiftUI

#if os(iOS)
extension ArticleFigures {
    static let scripture: [String: ArticleFigure] = [
        // MARK: The Quran preserved
        "quranPath": ArticleFigure("From revelation to your hand", .steps(FigureSteps(steps: [
            .init("cloud.sun.fill", "Revealed", "Over 23 years, 610 to 632", paint: 2), .init("heart.fill", "Memorised", "By the Prophet \u{FDFA} and his Companions", paint: 0), .init("pencil.line", "Written", "As it came, by his scribes", paint: 3), .init("book.closed.fill", "One volume", "Abū Bakr, 12 AH", paint: 1), .init("doc.on.doc.fill", "Copied", "ʿUthmān, about 25 AH", paint: 1), .init("character.cursor.ibeam", "Dotted and marked", "First and second centuries", paint: 4), .init("printer.fill", "Printed", "Cairo, 1924; Madinah, 1985", paint: 7), .init("iphone", "In your hand", "The same words", paint: 5), .init("person.wave.2.fill", "Recited", "Teacher to student, all along", paint: 0),
        ]))),
        "quranYears": ArticleFigure("The first forty years of the Quran", note: "Fifteen years or so lie between his \u{FDFA} death and the copies sent to the cities, while those who learned it from him were alive.", .lives(FigureLives(from: 605, to: 660, ticks: [610, 620, 630, 640, 650], rows: [
            .init("Revealed in Makkah", 610, 622, 2, when: "13 years"), .init("Revealed in Madinah", 622, 632, 1, when: "10 years"), .init("Gathered under Abū Bakr", 633, 634, 0, when: "about 633"), .init("Kept by Abū Bakr, ʿUmar, then Ḥafṣah", 634, 645, 7, when: "634\u{2013}645"), .init("Copied under ʿUthmān", 645, 647, 3, when: "about 645"), .init("Teachers who heard it from him", 632, 660, 5, when: "and on past 700"),
        ], era: "", marks: [(632, "the Prophet \u{FDFA} dies")]))),
        "makkiMadani": ArticleFigure("114 sūrahs, two places", note: "By the usual count. The scholars differ over a few short sūrahs.", .dots(FigureDots(groups: [.init("Makkan sūrahs", 86, 2), .init("Madinan sūrahs", 28, 1)], across: 19))),
        "ramadanReview": ArticleFigure("The review with Jibrīl", note: "Once each Ramaḍān, and twice in the year he died (Ṣaḥīḥ al-Bukhārī 4998).", .bars(FigureBars(bars: [.init("Each Ramaḍān", 1, "once", 1), .init("The Ramaḍān before he died", 2, "twice", 2)]))),
        "writtenOn": ArticleFigure("What they wrote it on", note: "Named in the reports of Zayd\u{2019}s search (Ṣaḥīḥ al-Bukhārī 4986 and 4679).", .steps(FigureSteps(steps: [
            .init("scroll.fill", "Parchment", "Scraped skin", paint: 2), .init("leaf.fill", "Palm stalks", "Stripped of their leaves", paint: 5), .init("square.fill", "Flat stones", "Thin and white", paint: 7), .init("rectangle.portrait.fill", "Shoulder bones", "Broad and flat", paint: 0), .init("heart.fill", "Men\u{2019}s hearts", "Checked against memory", paint: 1),
        ], numbered: false))),
        "yamamahMap": ArticleFigure("Why the pages were gathered", note: "Many reciters fell at al-Yamāmah, and ʿUmar feared for the Quran if more were lost (Ṣaḥīḥ al-Bukhārī 4986).", .map(FigureMap(west: 34.5, east: 52, north: 31, south: 17.5, places: [
            .init("Madinah", 24.467, 39.611, .left, "Where Zayd gathered it"), .init("Al-Yamāmah", 24.3, 46.9, .right, "12 AH, against Musaylimah", mark: .battle), .init("Makkah", 21.4225, 39.826, .left, mark: .kaabah),
        ], routes: [.init(points: [24.5, 39.8, 25.3, 43, 24.5, 46.6], paint: 0)], scale: 200))),
        "surahGroups": ArticleFigure("The four parts of the Quran", note: "How many sūrahs are in each part, by the most used division. The scholars differ over where each begins.", .bars(FigureBars(bars: [
            .init("The seven long", 7, "7 sūrahs, about a third of the pages", 3), .init("The hundreds", 11, "about 11", 1), .init("The oft-repeated", 31, "about 31", 2), .init("Al-Mufaṣṣal", 65, "65, from Qāf to the end", 0),
        ]))),
        "threeOrders": ArticleFigure("Three orders", .steps(FigureSteps(steps: [
            .init("clock.fill", "As it came down", "Over 23 years, to events", paint: 2), .init("text.alignleft", "Āyah by āyah", "Placed by the Prophet \u{FDFA}", paint: 1), .init("books.vertical.fill", "Sūrah by sūrah", "As the Companions wrote it", paint: 3),
        ], numbered: false))),
        "manuscriptAges": ArticleFigure("The oldest leaves, dated", note: "Each bar is the range radiocarbon or the script allows, not a single year. Carbon dates the parchment and not the ink, so a range can begin before the text it carries.", .lives(FigureLives(from: 560, to: 710, ticks: [580, 620, 660, 700], rows: [
            .init("Birmingham leaves", 568, 645, 0, when: "568\u{2013}645"), .init("T\u{00FC}bingen Ma VI 165", 649, 675, 1, when: "649\u{2013}675"), .init("Paris codex", 650, 700, 3, when: "650\u{2013}700, by script"),
        ], era: "", marks: [(632, "the Prophet \u{FDFA} dies"), (645, "ʿUthmān\u{2019}s copies")]))),
        "manuscriptMap": ArticleFigure("Where the early leaves are kept", .map(FigureMap(west: -8, east: 76, north: 57, south: 11, places: [
            .init("Birmingham", 52.48, -1.9, .above, "Two leaves"), .init("Paris", 48.86, 2.35, .below, "About a hundred leaves"), .init("T\u{00FC}bingen", 48.52, 9.05, .right, "77 leaves"), .init("Istanbul", 41.01, 28.98, .above, "The Topkap\u{0131} codex"), .init("Tashkent", 41.3, 69.24, .above, "The Samarkand Quran"), .init("Ṣanʿāʾ", 15.35, 44.2, .right, "The palimpsest, found in 1972"), .init("Cairo", 30.04, 31.24, .below, "Al-Ḥusaynī mosque codex"), .init("Madinah", 24.467, 39.611, .right, "Where they were first copied"),
        ], scale: 1000))),
        "naskhCount": ArticleFigure("How many verses are abrogated?", note: "The number fell as the scholars asked for clearer proof of each.", .bars(FigureBars(bars: [
            .init("Lists of the later writers", 200, "hundreds", 7), .init("As-Suyūṭī", 20, "about 20", 2), .init("Shah Walī Allah", 5, "5", 1), .init("All the āyahs of the Quran", 6236, "6,236", 3),
        ]))),
        "scriptYears": ArticleFigure("Who added the marks", note: "None of it changed a letter of the text: it is help for a reader who has no teacher beside them.", .lives(FigureLives(from: 0, to: 200, ticks: [0, 50, 100, 150, 200], rows: [
            .init("Bare letters, read from a teacher", 0, 60, 7, when: "to about 60 AH"), .init("Abū al-Aswad: vowel dots", 50, 69, 0, when: "d. 69 AH"), .init("Letter dots, under ʿAbd al-Malik", 65, 90, 3, when: "about 65\u{2013}90 AH"), .init("Al-Khalīl: the signs of today", 130, 170, 1, when: "d. about 170 AH"),
        ]))),
        "tenCities": ArticleFigure("The cities of the ten readers", .map(FigureMap(west: 31, east: 51, north: 37, south: 19.5, places: [
            .init("Madinah", 24.467, 39.611, .right, "Nāfiʿ, Abū Jaʿfar"), .init("Makkah", 21.4225, 39.826, .right, "Ibn Kathīr", mark: .kaabah), .init("Baṣrah", 30.39, 47.7, .right, "Abū ʿAmr, Yaʿqūb"), .init("Damascus", 33.51, 36.29, .above, "Ibn ʿĀmir"), .init("Kūfah", 32.03, 44.4, .left, "ʿĀṣim, Ḥamzah, al-Kisāʾī"), .init("Baghdād", 33.34, 44.4, .above, "Khalaf"),
        ]))),

        // MARK: The hadith
        "hadithParts": ArticleFigure("The two parts of a hadith", note: "Ṣaḥīḥ al-Bukhārī 1, with its chain as al-Bukhārī gives it.", .special(.chain)),
        "hadithSpread": ArticleFigure("One hadith, many roads", note: "Drawn as an example, not a count. When roads that never met agree on the words, a mistake or a lie by one man is found out.", .special(.spread)),
        "sahihTests": ArticleFigure("The five tests of a ṣaḥīḥ hadith", note: "One failed test is enough for the report to fall below ṣaḥīḥ.", .steps(FigureSteps(steps: [
            .init("link", "Connected", "Each heard it from the one before", paint: 1), .init("checkmark.shield.fill", "Upright", "Every narrator trustworthy", paint: 5), .init("brain.head.profile", "Precise", "In memory or in writing", paint: 3), .init("person.2.fill", "Not odd", "Does not go against the stronger", paint: 2), .init("magnifyingglass", "No hidden flaw", "Checked by the experts", paint: 4), .init("checkmark.seal.fill", "Ṣaḥīḥ", "All five together", paint: 1),
        ]))),
        "sixLives": ArticleFigure("The six authors side by side", note: "Taught by one another and by the same men: al-Bukhārī taught Muslim and at-Tirmidhī. Two of the birth years are approximate.", .lives(FigureLives(from: 160, to: 310, ticks: [180, 220, 260, 300], rows: [
            .init("Aḥmad, their teacher", 164, 241, 7), .init("Al-Bukhārī", 194, 256, 0), .init("Abū Dāwūd", 202, 275, 2), .init("Muslim", 204, 261, 1), .init("Ibn Mājah", 209, 273, 5), .init("At-Tirmidhī", 209, 279, 3), .init("An-Nasāʾī", 215, 303, 4),
        ]))),
        "sixMap": ArticleFigure("Where the six came from", note: "Each left home as a young man and travelled for years to Iraq, the Ḥijāz, Shām and Egypt to hear hadith.", .map(FigureMap(west: 34, east: 72, north: 45, south: 20, places: [
            .init("Bukhara", 39.77, 64.43, .above, "Al-Bukhārī"), .init("Nishapur", 36.21, 58.8, .below, "Muslim"), .init("Sijistān", 30.96, 61.86, .left, "Abū Dāwūd"), .init("Tirmidh", 37.22, 67.28, .below, "At-Tirmidhī"), .init("Nasā", 37.95, 58.2, .above, "An-Nasāʾī"), .init("Qazwīn", 36.27, 50.0, .above, "Ibn Mājah"), .init("Baghdād", 33.34, 44.4, .left, "Where they met Aḥmad"), .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah),
        ], scale: 1000))),
        "bukhariMap": ArticleFigure("Al-Bukhārī\u{2019}s travels", note: "He left at about sixteen and stayed on the road for much of forty years.", .map(FigureMap(west: 28, east: 70, north: 43, south: 19, places: [
            .init("Bukhara", 39.77, 64.43, .above, "Born here, 194 AH"), .init("Merv", 37.66, 62.19, .left), .init("Nishapur", 36.21, 58.8, .below), .init("Baghdād", 33.34, 44.4, .above, "He came here again and again"), .init("Baṣrah", 30.39, 47.7, .right), .init("Makkah", 21.4225, 39.826, .right, "He arranged the Ṣaḥīḥ here and in Madinah", mark: .kaabah), .init("Damascus", 33.51, 36.29, .above), .init("Fusṭāṭ", 30.0, 31.23, .below),
        ], routes: [.init(points: [39.6, 64.3, 37.7, 62.3, 36.3, 59, 34.6, 51, 33.5, 44.8], paint: 0), .init(points: [33.2, 44.6, 30.6, 47.4], paint: 0), .init(points: [30.3, 47.3, 26, 43.4, 21.7, 40], paint: 0), .init(points: [21.6, 39.6, 28, 37, 33.2, 36.2], paint: 0), .init(points: [33.2, 36, 31.4, 34, 30.2, 31.5], paint: 0)], scale: 1000))),
        // The narrations each book holds on this app's shelf (Resources/Data/Hadith/manifest.json), the
        // figures Hadith Stats and each book's own page print. It gave each book's printed numbering until
        // 2026-12-22, and Muslim "without repeats" beside six books with them, so the picture drew Muslim
        // smallest while Hadith Stats drew it larger than al-Bukhārī. `StatsAgreementTests` pins them.
        "hadithBooks": ArticleFigure("The size of the books", note: "The narrations each book holds here, repeats included. A printed edition\u{2019}s numbering can run a little higher or lower: al-Bukhārī\u{2019}s is numbered to 7,563, and Muslim\u{2019}s is about 3,000 without its repeats.", .bars(FigureBars(bars: [
            .init("Musnad of Aḥmad", 27529, "27,529", 7), .init("Ṣaḥīḥ Muslim", 7459, "7,459", 1), .init("Ṣaḥīḥ al-Bukhārī", 7277, "7,277", 0), .init("Sunan an-Nasāʾī", 5768, "5,768", 4), .init("Sunan Abī Dāwūd", 5276, "5,276", 2), .init("Sunan Ibn Mājah", 4345, "4,345", 5), .init("Jāmiʿ at-Tirmidhī", 4053, "4,053", 3),
        ]))),
        "writtenAges": ArticleFigure("Written from the first century on", .lives(FigureLives(from: 0, to: 310, ticks: [0, 100, 200, 300], rows: [
            .init("ʿAbdullāh ibn ʿAmr\u{2019}s own pages", 7, 65, 0, when: "in the Prophet\u{2019}s \u{FDFA} lifetime"), .init("Hammām\u{2019}s sheet, from Abū Hurayrah", 40, 131, 2, when: "first century"), .init("ʿUmar ibn ʿAbd al-ʿAzīz orders it collected", 99, 101, 1, when: "about 100 AH"), .init("Mālik\u{2019}s Muwaṭṭaʾ", 140, 179, 3, when: "before 179 AH"), .init("Musnad of Aḥmad", 200, 241, 7, when: "before 241 AH"), .init("The six books", 220, 303, 4, when: "to 303 AH"),
        ]))),
        "shortChains": ArticleFigure("Three men from the Prophet \u{FDFA}", note: "Twenty-two hadiths in Ṣaḥīḥ al-Bukhārī reach him through only three people. Two hundred years, three lives.", .dots(FigureDots(groups: [.init("Al-Bukhārī\u{2019}s chains of three", 22, 0), .init("At-Tirmidhī\u{2019}s", 1, 3)], across: 23))),
        "ahadLadder": ArticleFigure("How many carried it", .bars(FigureBars(bars: [
            .init("Gharīb", 1, "one at some point", 0), .init("ʿAzīz", 2, "two at the fewest", 2), .init("Mashhūr", 3, "three or more", 3), .init("Mutawātir", 10, "so many they could not agree on a lie", 1),
        ]))),
        "narratorRanks": ArticleFigure("Ibn Ḥajar\u{2019}s twelve ranks", note: "One dot for each rank. The reports of the first six can stand, alone or with support; from the seventh down they cannot stand alone.", .dots(FigureDots(groups: [.init("Accepted: ranks 1 to 4", 4, 1), .init("With care: 5 and 6", 2, 2), .init("Weak or unknown: 7 to 10", 4, 7), .init("Accused or a liar: 11 and 12", 2, 0)], across: 12, legend: [("Accepted: ranks 1 to 4", 1), ("With care: 5 and 6", 2), ("Weak or unknown: 7 to 10", 7), ("Accused or a liar: 11 and 12", 0)]))),
        "qudsiThree": ArticleFigure("Quran, qudsī and hadith", .steps(FigureSteps(steps: [
            .init("book.closed.fill", "The Quran", "Words from Allah, recited in prayer, carried by multitudes", paint: 1), .init("quote.bubble.fill", "Hadith qudsī", "Allah said \u{2026}, in a hadith; not recited in prayer", paint: 2), .init("text.bubble.fill", "Hadith", "The Prophet\u{2019}s \u{FDFA} own words, deeds and approvals", paint: 3),
        ], numbered: false))),
        "forgeryWhy": ArticleFigure("Who made them up", .steps(FigureSteps(steps: [
            .init("person.3.fill", "Sects", "To prove their beliefs", paint: 0), .init("flag.fill", "Partisans", "To praise a side", paint: 2), .init("theatermasks.fill", "Unbelievers in hiding", "To mock the religion", paint: 7), .init("megaphone.fill", "Storytellers", "To draw a crowd", paint: 3), .init("hands.sparkles.fill", "Well-meaning men", "To promise rewards", paint: 5), .init("cart.fill", "Sellers", "To praise their goods", paint: 4),
        ], numbered: false))),
        "orientalistYears": ArticleFigure("A hundred years of argument", .lives(FigureLives(from: 1885, to: 1995, ticks: [1890, 1920, 1950, 1980], rows: [
            .init("Goldziher", 1890, 1892, 0, when: "1890"), .init("Schacht", 1950, 1952, 0, when: "1950"), .init("Sezgin", 1956, 1958, 1, when: "1956"), .init("Abbott", 1967, 1969, 1, when: "1967"), .init("Al-Aʿẓamī", 1968, 1985, 1, when: "1968 and 1985"), .init("Juynboll", 1983, 1985, 2, when: "1983"), .init("Motzki", 1991, 1993, 1, when: "1991"),
        ], era: "", legend: [("Doubted the hadith", 0), ("Answered from the manuscripts", 1), ("Built on Schacht, with changes", 2)]))),
    ]
}
#endif
