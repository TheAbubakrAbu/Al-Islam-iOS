import SwiftUI

#if os(iOS)
extension ArticleFigures {
    private static func h(_ value: Double) -> Double { FigureRing.hour(value) }
    /// A day in spring or autumn: dawn at 5, sunrise at 6:20, noon at 12:15, sunset at 6:10 pm. Prayer times move with the sun.
    private static let example = "Drawn for one spring day; the times move with the sun."

    static let practice: [String: ArticleFigure] = [
        // MARK: The pillars
        "fivePillars": ArticleFigure("Five pillars, five measures of time", .steps(FigureSteps(steps: [
            .init("quote.bubble.fill", "Shahadah", "Always", paint: 1), .init("sun.max.fill", "Prayer", "Five times a day", paint: 2), .init("scalemass.fill", "Zakah", "Once a year, on wealth held a year", paint: 5), .init("moon.fill", "Fasting", "One month a year", paint: 4), .init("cube.fill", "Hajj", "Once in a lifetime, if able", paint: 0),
        ]))),
        "sixPillars": ArticleFigure("The six articles of faith", note: "In the order Jibril was answered (Sahih Muslim 8a).", .steps(FigureSteps(steps: [
            .init("1.circle.fill", "Allah", paint: 1), .init("2.circle.fill", "His angels", paint: 3), .init("3.circle.fill", "His books", paint: 2), .init("4.circle.fill", "His messengers", paint: 5), .init("5.circle.fill", "The Last Day", paint: 0), .init("6.circle.fill", "The decree", "Its good and its bad", paint: 4),
        ], numbered: false))),
        "threeLevels": ArticleFigure("Islam, iman, ihsan", note: "Each holds the one before it (Sahih Muslim 8a).", .bars(FigureBars(bars: [
            .init("Islam: what the limbs do", 1, "five pillars", 1), .init("Iman: what the heart holds", 2, "and six beliefs", 2), .init("Ihsan: as though you see Him", 3, "and the best of both", 0),
        ]))),
        "prayerDay": ArticleFigure("Five prayers round the day", note: example, .ring(FigureRing(kind: .day, parts: [
            .init("Fajr", h(5), h(6.33), 3, "From true dawn to sunrise"), .init("Dhuhr", h(12.25), h(15.6), 2, "From when the sun passes its height"), .init("Asr", h(15.6), h(18.1), 0, "From when a shadow is as long as its thing"), .init("Maghrib", h(18.17), h(19.4), 6, "From sunset until the red leaves the sky"), .init("Isha", h(19.4), h(23.6), 4, "From then to the middle of the night"),
        ], center: "Five", caption: "every day"))),
        "rakahDots": ArticleFigure("Seventeen rak\u{2018}ah a day", .dots(FigureDots(groups: [.init("Fajr", 2, 3), .init("Dhuhr", 4, 2), .init("Asr", 4, 0), .init("Maghrib", 3, 6), .init("Isha", 4, 4)], across: 17))),
        "fiftyToFive": ArticleFigure("Fifty made five", note: "They are five and they are fifty: each prayer counts as ten (Sahih al-Bukhari 349).", .dots(FigureDots(groups: [.init("The prayers we pray", 5, 1), .init("Lifted, with their reward kept", 45, 7)], across: 25))),
        "fastDay": ArticleFigure("A day of fasting", note: example, .ring(FigureRing(kind: .day, parts: [
            .init("Suhur", h(3.75), h(5), 5, "Eat near its end"), .init("Fasting", h(5), h(18.17), 2, "From true dawn to sunset"), .init("Iftar", h(18.17), h(19), 0, "Hurry to break it"), .init("Night prayer", h(20), h(27), 4, "Taraweeh"),
        ], center: "Dawn to\nsunset"))),
        "fastYear": ArticleFigure("The fasts of the year", note: "The two Eids and the three days after Eid al-Adha are not for fasting.", .ring(FigureRing(kind: .year, parts: [
            FigureRing.days("Ashura", 1, 9, 10, 1, "The 10th of Muharram, with the 9th"), FigureRing.month("Sha\u{2018}ban", 8, 3, "He \u{FDFA} fasted most of it"), FigureRing.month("Ramadan", 9, 2, "The obligation"), FigureRing.days("Six of Shawwal", 10, 2, 30, 5, "Any six days of it"), FigureRing.days("The day of Arafah", 12, 1, 9, 0, "The 9th, and the days before it"),
        ], center: "One year"))),
        "zakahCoins": ArticleFigure("One part in forty", note: "2.5% of savings held for a lunar year, once they reach the nisab.", .special(.zakah)),
        "nisabBars": ArticleFigure("The nisab, by weight", .bars(FigureBars(bars: [.init("Gold", 85, "85 g, twenty dinars", 2), .init("Silver", 595, "595 g, two hundred dirhams", 7)]))),
        "zakahEight": ArticleFigure("The eight who may receive it", note: "Named by Allah in 9:60.", .steps(FigureSteps(steps: [
            .init("person.fill", "The poor", paint: 1), .init("house.fill", "The needy", paint: 1), .init("tray.full.fill", "Its collectors", paint: 7), .init("heart.fill", "Hearts to be won", paint: 6), .init("lock.open.fill", "Freeing captives", paint: 2), .init("creditcard.fill", "Those in debt", paint: 0), .init("shield.fill", "In Allah\u{2019}s cause", paint: 5), .init("figure.walk", "The stranded traveller", paint: 3),
        ], numbered: false, columns: 2))),
        "hajjMap": ArticleFigure("The ground of Hajj", note: "True to scale: Arafah is about 20 km from the Ka\u{2018}bah.", .map(FigureMap(west: 39.80, east: 40.01, north: 21.47, south: 21.325, places: [
            .init("The Ka\u{2018}bah", 21.4225, 39.826, .below, "Tawaf and sa\u{2018}i", mark: .kaabah), .init("Mina", 21.413, 39.893, .above, "The 8th, and the nights after Eid"), .init("Muzdalifah", 21.387, 39.936, .right, "The night of the 10th"), .init("Arafah", 21.355, 39.984, .left, "The 9th, until sunset"), .init("Jabal an-Nur", 21.4575, 39.859, .right, "The cave of Hira is on it", mark: .peak),
        ], routes: [.init(points: [21.425, 39.832, 21.422, 39.862, 21.414, 39.886], paint: 1), .init(points: [21.409, 39.9, 21.38, 39.945, 21.36, 39.978], paint: 2), .init(points: [21.352, 39.976, 21.372, 39.945, 21.385, 39.93], paint: 3), .init(points: [21.39, 39.93, 21.405, 39.905, 21.41, 39.89], paint: 0), .init(points: [21.409, 39.884, 21.412, 39.855, 21.419, 39.832], paint: 4)], isLocal: true, scale: 5))),
        "hajjDays": ArticleFigure("Hajj, day by day", .steps(FigureSteps(steps: [
            .init("8.circle.fill", "Mina", "Ihram, and five prayers", paint: 1), .init("9.circle.fill", "Arafah", "Standing until sunset", paint: 2), .init("moon.stars.fill", "Muzdalifah", "The night", paint: 3), .init("10.circle.fill", "Eid", "Pebbles, sacrifice, hair, tawaf, sa\u{2018}i", paint: 0), .init("11.circle.fill", "Mina again", "Pebbles on the 11th and 12th, or 13th", paint: 0), .init("arrow.triangle.2.circlepath", "Farewell", "The last tawaf", paint: 4),
        ]))),
        "miqatMap": ArticleFigure("Where ihram begins", note: "Four were set by the Prophet \u{FDFA} (Sahih al-Bukhari 1524), and Dhat Irq is for the people of Iraq (Sahih al-Bukhari 1531).", .map(FigureMap(west: 37.2, east: 42.6, north: 25.2, south: 19.6, places: [
            .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah), .init("Dhul-Hulayfah", 24.41, 39.54, .left, "From Madinah: the farthest"), .init("Al-Juhfah", 22.7, 39.15, .right, "From Sham and Egypt"), .init("Yalamlam", 20.53, 39.87, .right, "From Yemen"), .init("Qarn al-Manazil", 21.55, 40.42, .right, "From Najd"), .init("Dhat Irq", 22.05, 40.43, .above, "From Iraq"),
        ], scale: 100))),
        "tawafPlan": ArticleFigure("Seven times round the House", note: "Start and end each circuit at the Black Stone, with the House on your left, and pass outside the Hijr.", .special(.tawaf)),
        "saiWalk": ArticleFigure("Seven walks between the hills", note: "Going is one and coming back is one, so it ends at Marwah.", .special(.sai)),
        "umrahSteps": ArticleFigure("Umrah in four acts", .steps(FigureSteps(steps: [
            .init("tshirt.fill", "Ihram", "At the miqat, with the talbiyah", paint: 7), .init("arrow.counterclockwise", "Tawaf", "Then two rak\u{2018}ah", times: 7, paint: 1), .init("arrow.left.arrow.right", "Sa\u{2018}i", "Safa to Marwah", times: 7, paint: 0), .init("scissors", "Hair", "Shave or trim, and it is done", paint: 2),
        ], columns: 2))),
        "holyThree": ArticleFigure("The three masjids to travel for", note: "Do not set out on a journey except to three (Sahih al-Bukhari 1189).", .map(FigureMap(west: 33, east: 43, north: 33.4, south: 20, places: [
            .init("Al-Masjid al-Haram", 21.4225, 39.826, .left, "Makkah", mark: .kaabah), .init("Al-Masjid an-Nabawi", 24.467, 39.611, .right, "Madinah"), .init("Al-Masjid al-Aqsa", 31.778, 35.236, .right, "Jerusalem"),
        ], scale: 200))),
        "mosqueReward": ArticleFigure("What a prayer there is worth", note: "The Haram and the Prophet\u{2019}s masjid: Sunan Ibn Majah 1406. Reports on al-Aqsa differ, so it is not given a number here.", .bars(FigureBars(bars: [
            .init("Al-Masjid al-Haram", 100000, "100,000 prayers", 2), .init("Al-Masjid an-Nabawi", 1000, "1,000 prayers", 1), .init("Any other masjid", 1, "1", 7),
        ]))),
        "sacredYear": ArticleFigure("The four sacred months", note: "Three in a row and one alone: Rajab, between Jumada and Sha\u{2018}ban (Sahih al-Bukhari 3197).", .ring(FigureRing(kind: .year, parts: [
            FigureRing.month("Muharram", 1, 0, "The first of the year"), FigureRing.month("Rajab", 7, 1, "The one alone"), FigureRing.month("Dhul-Qa\u{2018}dah", 11, 2, "Before Hajj"), FigureRing.month("Dhul-Hijjah", 12, 3, "The month of Hajj"),
        ], center: "12 months", caption: "4 sacred"))),
        "yearRing": ArticleFigure("The Muslim year", .ring(FigureRing(kind: .year, parts: [
            FigureRing.days("Ashura", 1, 9, 10, 1, "10 Muharram"), FigureRing.month("Ramadan", 9, 2, "The month of fasting"), FigureRing.days("Eid al-Fitr", 10, 1, 1, 5, "1 Shawwal"), FigureRing.days("The first ten days", 12, 1, 9, 3, "Dhul-Hijjah, with Arafah on the 9th"), FigureRing.days("Eid al-Adha", 12, 10, 13, 0, "10 Dhul-Hijjah, and three days after"),
        ], center: "354 days", caption: "or 355"))),
        "monthDays": ArticleFigure("Twenty-nine or thirty", note: "The month is twenty-nine nights; if it is hidden from you, complete thirty (Sahih al-Bukhari 1907).", .dots(FigureDots(groups: [.init("Always", 29, 1), .init("Only when the moon is not seen", 1, 2)], across: 10))),
        "booksRoad": ArticleFigure("The books the Quran names", .steps(FigureSteps(steps: [
            .init("scroll.fill", "The scrolls", "Ibrahim and Musa", paint: 7), .init("scroll.fill", "Tawrah", "Musa", paint: 0), .init("scroll.fill", "Zabur", "Dawud", paint: 2), .init("scroll.fill", "Injil", "Isa", paint: 3), .init("book.closed.fill", "The Quran", "Muhammad \u{FDFA}", paint: 1),
        ]))),
        "lastDay": ArticleFigure("The events of the Day", .steps(FigureSteps(steps: [
            .init("speaker.wave.3.fill", "The Trumpet", paint: 0), .init("arrow.up.circle.fill", "Rising", "From the graves", paint: 7), .init("person.3.fill", "Gathering", paint: 2), .init("doc.text.fill", "The record", "In the right hand or the left", paint: 3), .init("scalemass.fill", "The Scale", paint: 1), .init("arrow.right.circle.fill", "The Bridge", "Then the final home", paint: 5),
        ]))),
        "decreeFour": ArticleFigure("The four parts of the decree", .steps(FigureSteps(steps: [
            .init("1.circle.fill", "Knowledge", "He knows all, before it is", paint: 3), .init("2.circle.fill", "Writing", "Fifty thousand years before creation", paint: 2), .init("3.circle.fill", "Will", "Nothing is except as He wills", paint: 1), .init("4.circle.fill", "Creation", "He made all things", paint: 0),
        ], numbered: false, columns: 2))),
        "tawhidThree": ArticleFigure("One Lord, known in three ways", .kin(FigureKin(people: [
            .init("t", "Tawheed", row: 0, x: 0.5, paint: 1), .init("r", "Lordship", row: 1, x: 0.18, of: ["t"], paint: 2, note: "He alone creates"), .init("u", "Worship", row: 1, x: 0.5, of: ["t"], paint: 0, note: "to Him alone"), .init("s", "Names", row: 1, x: 0.82, of: ["t"], paint: 3, note: "none like Him"),
        ], rowHeight: 66))),
        "deedConditions": ArticleFigure("The two conditions of a deed", .steps(FigureSteps(steps: [
            .init("heart.fill", "Sincere", "For Allah alone", paint: 0), .init("arrow.triangle.branch", "By the Sunnah", "As he \u{FDFA} did it", paint: 1), .init("checkmark.seal.fill", "Accepted", "By His mercy", paint: 5),
        ], numbered: false))),
        "shahadahHalves": ArticleFigure("The two halves of the testimony", .steps(FigureSteps(steps: [
            .init("xmark.circle.fill", "No god", "Denies every other", paint: 0), .init("checkmark.circle.fill", "but Allah", "Affirms Him alone", paint: 1), .init("person.wave.2.fill", "Muhammad", "is the Messenger of Allah", paint: 2),
        ], numbered: false))),
        "wordShare": ArticleFigure("A few words carry most of it", note: "The share of the Quran\u{2019}s 77,430 words covered by its most common dictionary words.", .bars(FigureBars(bars: [
            .init("The 10 most common", 25, "about 25%", 2), .init("The 100 most common", 58, "about 58%", 1), .init("The 300 most common", 74, "about 74%", 3), .init("The 500 most common", 81, "about 81%", 4), .init("All of them", 100, "100%, about 4,800", 7),
        ]))),
        "openingLetters": ArticleFigure("Twenty-nine surahs open with letters", note: "Fourteen letters are used, half of the alphabet.", .dots(FigureDots(groups: [.init("Open with separate letters", 29, 2), .init("The rest", 85, 7)], across: 19))),
        "juzParts": ArticleFigure("Thirty parts, sixty halves", note: "One juz a day finishes the Quran in a month.", .dots(FigureDots(groups: [.init("Juz", 30, 1), .init("Hizb, two in each juz", 60, 3)], across: 15, apart: true))),
        "beliefSigns": ArticleFigure("Four roads to one answer", .steps(FigureSteps(steps: [
            .init("arrow.uturn.backward.circle.fill", "A beginning", "What begins has a cause", paint: 3), .init("dial.low.fill", "Fine tuning", "Set for life", paint: 2), .init("heart.fill", "Right and wrong", "Known in every heart", paint: 0), .init("brain.head.profile", "Reason itself", "A mind that can know", paint: 4),
        ], numbered: false, columns: 2))),

        // MARK: Purity
        "wuduSteps": ArticleFigure("Wudu, step by step", note: "The dots are how many times. Once is enough for each; three is the most.", .steps(FigureSteps(steps: [
            .init("heart.fill", "Intention", "Then: Bismillah", paint: 7), .init("hands.sparkles.fill", "Hands", "To the wrists", times: 3, paint: 3), .init("mouth.fill", "Mouth and nose", "Rinse, and blow out", times: 3, paint: 3), .init("face.smiling.inverse", "Face", "Hairline to chin, ear to ear", times: 3, paint: 1), .init("hand.raised.fill", "Arms", "With the elbows, right first", times: 3, paint: 1), .init("ear.fill", "Head and ears", "Wiped, front to back", times: 1, paint: 2), .init("figure.walk", "Feet", "With the ankles, right first", times: 3, paint: 1), .init("text.bubble.fill", "The testimony", "Said after it", paint: 5),
        ]))),
        "ghuslSteps": ArticleFigure("Ghusl as he \u{FDFA} did it", note: "Sahih al-Bukhari 248. Water reaching the whole body is what must be done.", .steps(FigureSteps(steps: [
            .init("heart.fill", "Intention", paint: 7), .init("hands.sparkles.fill", "Hands", "Then the private parts", paint: 3), .init("drop.fill", "Wudu", "As for prayer", paint: 1), .init("comb.fill", "Hair", "Water to its roots", times: 3, paint: 2), .init("shower.fill", "Body", "All of it, right side first", paint: 3), .init("checkmark.seal.fill", "Done", "Ready to pray", paint: 5),
        ]))),
        "tayammumSteps": ArticleFigure("Tayammum: one strike", note: "Sahih al-Bukhari 347.", .steps(FigureSteps(steps: [
            .init("heart.fill", "Intention", "Then: Bismillah", paint: 7), .init("hand.raised.fill", "Strike", "Clean earth, with both palms", times: 1, paint: 2), .init("wind", "Blow", "The dust off", paint: 7), .init("face.smiling.inverse", "Wipe the face", times: 1, paint: 1), .init("hands.clap.fill", "Wipe the hands", "To the wrists", times: 1, paint: 1),
        ]))),

        // MARK: The prayers
        "prayerSteps": ArticleFigure("One rak\u{2018}ah", .steps(FigureSteps(steps: [
            .init("speaker.wave.2.fill", "Takbir", "Allahu akbar", paint: 2), .init("book.fill", "Standing", "Al-Fatihah, then what is easy", paint: 1), .init("arrow.down.right", "Ruku\u{2018}", "Back level", paint: 3), .init("arrow.up", "Rise", "Upright and still", paint: 7), .init("arrow.down.to.line", "Sujud", "On seven bones", paint: 0), .init("minus", "Sit", "My Lord, forgive me", paint: 7), .init("arrow.down.to.line", "Sujud", "Again", paint: 0), .init("arrow.clockwise", "Next rak\u{2018}ah", "Or sit for the tashahhud", paint: 4),
        ]))),
        "sevenBones": ArticleFigure("The seven bones of sujud", note: "I was ordered to prostrate on seven bones (Sahih al-Bukhari 812).", .dots(FigureDots(groups: [.init("The forehead, with the nose", 1, 0), .init("The two hands", 2, 1), .init("The two knees", 2, 2), .init("The toes of both feet", 2, 3)], across: 7))),
        "rawatibDots": ArticleFigure("Twelve rak\u{2018}ah, a house in Paradise", note: "Sahih Muslim 728; the twelve are listed in Jami\u{2018} at-Tirmidhi 415.", .bars(FigureBars(bars: [
            .init("Before Fajr", 2, "2", 3), .init("Before Dhuhr", 4, "4", 2), .init("After Dhuhr", 2, "2", 2), .init("After Maghrib", 2, "2", 6), .init("After Isha", 2, "2", 4),
        ]))),
        "witrNight": ArticleFigure("The time of witr", note: "From after Isha until dawn, and the last of the night is best for whoever trusts themself to wake (Sahih Muslim 755). " + example, .ring(FigureRing(kind: .day, parts: [
            .init("Its time", h(20), h(29), 4, "From after Isha to dawn"), .init("The best of it", h(25.4), h(29), 2, "The last third"),
        ], center: "Witr", caption: "the odd one"))),
        "witrNumbers": ArticleFigure("An odd number", .bars(FigureBars(bars: [.init("The least", 1, "1", 2), .init("Three", 3, "3", 1), .init("Five", 5, "5", 1), .init("Seven", 7, "7", 1), .init("Nine", 9, "9", 1), .init("Eleven", 11, "11, his \u{FDFA} usual night prayer with witr", 4)]))),
        "nightThirds": ArticleFigure("The last third of the night", note: "When our Lord says: who calls on Me, that I may answer (Sahih al-Bukhari 1145). " + example, .ring(FigureRing(kind: .day, parts: [
            .init("First third", h(18.17), h(21.8), 7), .init("Second third", h(21.8), h(25.4), 3), .init("Last third", h(25.4), h(29), 2, "The hour of answer"),
        ], center: "The night", caption: "sunset to dawn"))),
        "duhaTime": ArticleFigure("The time of Duha", note: example, .ring(FigureRing(kind: .day, parts: [
            .init("Its time", h(6.65), h(12.05), 2, "From about 15 minutes after sunrise"), .init("The best of it", h(9.5), h(12.05), 0, "When the morning has grown hot"),
        ], center: "Duha"))),
        "taraweehMonth": ArticleFigure("The nights of Ramadan", note: "He \u{FDFA} led them for three nights, then prayed at home for fear it would be made obligatory (Sahih al-Bukhari 2012). The last ten are the best of its nights.", .dots(FigureDots(groups: [.init("The first twenty nights", 20, 4), .init("The last ten", 10, 2)], across: 10))),
        "itikafNights": ArticleFigure("The last ten nights", note: "Seek the Night of Decree in the odd nights of the last ten (Sahih al-Bukhari 2017).", .dots(FigureDots(groups: (1 ... 30).map { .init("", 1, $0 <= 20 ? 7 : $0 % 2 == 1 ? 2 : 4) }, across: 10, legend: [("Odd nights: 21, 23, 25, 27, 29", 2), ("The other nights of i\u{2018}tikaf", 4), ("The first twenty", 7)]))),
        "travelRakah": ArticleFigure("At home and on the road", .bars(FigureBars(bars: [
            .init("Dhuhr at home", 4, "4", 7), .init("Dhuhr travelling", 2, "2", 1), .init("Asr at home", 4, "4", 7), .init("Asr travelling", 2, "2", 1), .init("Maghrib, always", 3, "3", 6), .init("Isha at home", 4, "4", 7), .init("Isha travelling", 2, "2", 1), .init("Fajr, always", 2, "2", 3),
        ]))),
        "combinePairs": ArticleFigure("Which prayers pair", note: "Dhuhr with Asr, and Maghrib with Isha, in the time of either. Fajr stands alone. " + example, .ring(FigureRing(kind: .day, parts: [
            .init("Dhuhr and Asr", h(12.25), h(18.1), 2, "Together, in either\u{2019}s time"), .init("Maghrib and Isha", h(18.17), h(23.6), 4, "Together, in either\u{2019}s time"), .init("Fajr", h(5), h(6.33), 3, "Never joined to another"),
        ], center: "Two pairs"))),
        "sickSteps": ArticleFigure("As you are able", note: "Pray standing; if you cannot, sitting; if you cannot, on your side (Sahih al-Bukhari 1117).", .steps(FigureSteps(steps: [
            .init("figure.stand", "Standing", paint: 1), .init("chair.fill", "Sitting", paint: 2), .init("bed.double.fill", "On your side", paint: 0),
        ]))),
        "sahwCases": ArticleFigure("Before or after the salam?", .steps(FigureSteps(steps: [
            .init("plus.circle.fill", "You added", "Two sajdahs after the salam", paint: 3), .init("minus.circle.fill", "You missed", "Two sajdahs before the salam", paint: 0), .init("questionmark.circle.fill", "You doubt", "Build on the lower count, then before the salam", paint: 2),
        ], numbered: false))),
        "missedSteps": ArticleFigure("When you wake or remember", note: "Its expiation is only that (Sahih al-Bukhari 597).", .steps(FigureSteps(steps: [
            .init("alarm.fill", "Remember", "Pray it at once", paint: 2), .init("drop.fill", "Wudu", paint: 3), .init("list.number", "In order", "Several missed: the earliest first", paint: 1),
        ]))),
        "jumuahSteps": ArticleFigure("The Friday prayer", .steps(FigureSteps(steps: [
            .init("shower.fill", "Ghusl", "Clean clothes and scent", paint: 3), .init("figure.walk", "Go early", "Walk with calm", paint: 5), .init("2.circle.fill", "Two rak\u{2018}ah", "Before you sit", paint: 1), .init("ear.fill", "The khutbah", "Listen, and do not speak", paint: 2), .init("person.3.fill", "The prayer", "Two rak\u{2018}ah, aloud", paint: 0), .init("hands.sparkles.fill", "An hour of answer", "Look for it at the day\u{2019}s end", paint: 4),
        ]))),
        "earlyFriday": ArticleFigure("The reward of going early", note: "Hour by hour, as if giving in charity (Sahih al-Bukhari 881).", .bars(FigureBars(bars: [
            .init("First hour", 5, "a camel", 2), .init("Second", 4, "a cow", 1), .init("Third", 3, "a horned ram", 1), .init("Fourth", 2, "a hen", 7), .init("Fifth", 1, "an egg", 7),
        ]))),
        "eidTakbirs": ArticleFigure("The takbirs of Eid", note: "Seven in the first rak\u{2018}ah and five in the second (Sunan Abi Dawud 1149).", .dots(FigureDots(groups: [.init("First rak\u{2018}ah", 7, 2), .init("Second rak\u{2018}ah", 5, 1)], across: 7, apart: true))),
        "janazahSteps": ArticleFigure("The funeral prayer: four takbirs", note: "Standing throughout, with no bowing and no prostration.", .steps(FigureSteps(steps: [
            .init("1.circle.fill", "Al-Fatihah", "After the first takbir", paint: 1), .init("2.circle.fill", "Salawat", "Upon the Prophet \u{FDFA}", paint: 2), .init("3.circle.fill", "Dua", "For the one who has died", paint: 0), .init("4.circle.fill", "Salam", "After the fourth", paint: 3),
        ], numbered: false, columns: 2))),
        "istikharahSteps": ArticleFigure("Asking Allah to choose", .steps(FigureSteps(steps: [
            .init("questionmark.circle.fill", "A choice", "Something allowed", paint: 7), .init("2.circle.fill", "Two rak\u{2018}ah", "Other than the obligatory", paint: 1), .init("hands.sparkles.fill", "The dua", "Name the matter in it", paint: 2), .init("arrow.right.circle.fill", "Go ahead", "And be content with what comes", paint: 5),
        ], columns: 2))),
        "khutbahParts": ArticleFigure("The khutbah in order", .steps(FigureSteps(steps: [
            .init("text.quote", "Praise", "And the testimony", paint: 1), .init("book.fill", "Ayahs", "And a reminder", paint: 2), .init("pause.circle.fill", "Sit", "Briefly, between the two", paint: 7), .init("text.bubble.fill", "The second", "Shorter, ending in dua", paint: 3), .init("person.3.fill", "The prayer", "Longer than the khutbah", paint: 0),
        ]))),
        "adhanCount": ArticleFigure("The adhan and the iqamah", note: "Bilal was ordered to say the adhan in pairs and the iqamah singly (Sahih al-Bukhari 605). Phrases, by his way.", .bars(FigureBars(bars: [.init("Adhan", 15, "15 phrases", 2), .init("Adhan for Fajr", 17, "17, with \u{201C}prayer is better than sleep\u{201D}", 3), .init("Iqamah", 11, "11 phrases", 1)]))),
        "planePlan": ArticleFigure("Praying on a flight", .steps(FigureSteps(steps: [
            .init("clock.fill", "Before", "Can you pray, or combine, on the ground?", paint: 2), .init("drop.fill", "Wudu", "Before you board", paint: 3), .init("location.north.fill", "Qiblah", "Face it as far as you can", paint: 1), .init("figure.stand", "Stand", "If there is room, or sit", paint: 0),
        ], columns: 2))),
        "fitrMeasure": ArticleFigure("One sa\u{2018} for each person", note: "Of the food people eat: about three kilograms (Sahih al-Bukhari 1503).", .steps(FigureSteps(steps: [
            .init("person.3.fill", "Who", "Every Muslim in your care", paint: 1), .init("takeoutbag.and.cup.and.straw.fill", "What", "Rice, wheat, dates, barley", paint: 2), .init("moon.fill", "When", "Before the Eid prayer", paint: 4), .init("heart.fill", "To whom", "The poor", paint: 0),
        ], numbered: false, columns: 2))),
        "udhiyahShares": ArticleFigure("How many share in one", note: "A sheep stands for a man and his household; a camel or a cow for seven (Sahih Muslim 1318).", .dots(FigureDots(groups: [.init("A sheep or goat", 1, 1), .init("A cow", 7, 2), .init("A camel", 7, 0)], across: 7, apart: true))),
        "muslimSteps": ArticleFigure("Entering Islam", .steps(FigureSteps(steps: [
            .init("heart.fill", "Believe", "With knowledge and certainty", paint: 0), .init("quote.bubble.fill", "Say it", "The two testimonies", paint: 1), .init("shower.fill", "Ghusl", "A washing", paint: 3), .init("sun.max.fill", "Pray", "Begin with the next prayer", paint: 2), .init("book.fill", "Learn", "A little, steadily", paint: 5), .init("person.3.fill", "Company", "Find a masjid", paint: 4),
        ]))),
        "tawbahSteps": ArticleFigure("The way back", .steps(FigureSteps(steps: [
            .init("hand.raised.fill", "Stop", "Leave the sin now", paint: 0), .init("heart.fill", "Regret", "For Allah\u{2019}s sake", paint: 6), .init("arrow.uturn.backward", "Resolve", "Not to go back", paint: 1), .init("hands.clap.fill", "Return", "What you owe to people", paint: 2),
        ], columns: 2))),
        "duaTimes": ArticleFigure("The hours a dua is answered", .ring(FigureRing(kind: .day, parts: [
            .init("The last third of the night", h(25.4), h(29), 4, "Sahih al-Bukhari 1145"), .init("Between adhan and iqamah", h(12.25), h(12.75), 2, "At every prayer (Jami\u{2018} at-Tirmidhi 212)"), .init("The end of Friday", h(17), h(18.17), 0, "Sunan Abi Dawud 1048"), .init("At iftar", h(18.17), h(18.6), 5, "When a fasting person breaks the fast"),
        ], center: "Ask Him"))),
        "ruqyahSteps": ArticleFigure("Ruqyah on yourself", .steps(FigureSteps(steps: [
            .init("heart.fill", "Rely", "The cure is from Allah", paint: 1), .init("hands.sparkles.fill", "Palms together", "Recite the last three surahs", times: 3, paint: 2), .init("wind", "Blow lightly", "Into them", paint: 7), .init("hand.raised.fill", "Wipe", "Over the body", paint: 3), .init("text.bubble.fill", "Where it hurts", "Bismillah, then his \u{FDFA} words", paint: 0), .init("repeat", "Again", "Morning and evening", paint: 5),
        ]))),
        "evilEyeSteps": ArticleFigure("When something pleases you", .steps(FigureSteps(steps: [
            .init("eye.fill", "You see it", "In yourself or another", paint: 7), .init("hands.sparkles.fill", "Ask blessing", "Allahumma barik", paint: 1), .init("shield.fill", "Guard yourself", "The morning and evening words", paint: 3), .init("drop.fill", "If someone is struck", "The one who struck washes", paint: 2),
        ], columns: 2))),
        "shirkScale": ArticleFigure("What is never forgiven, and what may be", note: "For whoever dies upon it (4:48).", .steps(FigureSteps(steps: [
            .init("xmark.octagon.fill", "Shirk", "Not forgiven without repentance", paint: 0), .init("questionmark.circle.fill", "Less than it", "As Allah wills", paint: 2), .init("arrow.uturn.backward.circle.fill", "Repent in life", "All of it is forgiven (39:53)", paint: 5),
        ], numbered: false))),
        "bidahLine": ArticleFigure("Where a new thing stands", .steps(FigureSteps(steps: [
            .init("wrench.and.screwdriver.fill", "Worldly", "Cars, phones: allowed", paint: 5), .init("book.fill", "A means", "Printing the Quran: serves the religion", paint: 3), .init("xmark.circle.fill", "New worship", "Rejected (Sahih al-Bukhari 2697)", paint: 0),
        ], numbered: false))),
        "sunnahDay": ArticleFigure("One day by the Sunnah", note: example, .ring(FigureRing(kind: .day, parts: [
            .init("Night prayer", h(25.4), h(28.6), 4, "In the last third"), .init("Fajr and the morning words", h(5), h(6.33), 3, "Two rak\u{2018}ah, then Fajr"), .init("Duha", h(6.65), h(11.9), 2, "Two rak\u{2018}ah or more"), .init("A midday nap", h(13), h(13.75), 7, "To help the night"), .init("The evening words", h(16), h(18), 0, "Before sunset"), .init("Sleep, on the right side", h(21.5), h(25.4), 1, "With wudu and the words of sleep"),
        ], center: "One day"))),
    ]
}
#endif
