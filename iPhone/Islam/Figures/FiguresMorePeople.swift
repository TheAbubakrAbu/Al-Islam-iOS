import SwiftUI

#if os(iOS)
// The second round of figures for the Companions, the caliphs, the household, the scholars and the four schools:
// lines of family and of teaching, dates, places and counts. No Companion is drawn, and no dispute is scored.
extension ArticleFigures {
    static let morePeople: [String: ArticleFigure] = [
        // MARK: The Prophet's children
        // Ibn al-Qayyim, Zad al-Ma'ad 1/100-101; Ibn Sa'd 1/133-135 and 8/26-38; al-Bukhari 4240; Abu Dawud 3187.
        "prophetChildren": ArticleFigure("His children, and theirs", note: "All but Fāṭimah died in his lifetime, and his descendants come through her. Which of the three younger daughters was born first is disputed.", .kin(FigureKin(people: [
            .init("khadijah", "Khadījah", row: 0, x: 0.17, paint: 6), .init("muhammad", "Muḥammad \u{FDFA}", row: 0, x: 0.52, paint: 1), .init("mariyah", "Māriyah", row: 0, x: 0.87, paint: 5),
            .init("qasim", "Al-Qāsim\nʿAbdullāh", row: 1, x: 0.17, of: ["muhammad"], paint: 6, note: "died small"), .init("ibrahim", "Ibrāhīm", row: 1, x: 0.87, of: ["muhammad", "mariyah"], paint: 5, note: "lived 18 months"),
            .init("zaynab", "Zaynab", row: 2.3, x: 0.13, of: ["muhammad"], paint: 6, note: "died 8 AH", trunk: 1.25), .init("ruqayyah", "Ruqayyah", row: 2.3, x: 0.385, of: ["muhammad"], paint: 6, note: "died 2 AH", trunk: 1.25),
            .init("ummkulthum", "Umm\nKulthūm", row: 2.3, x: 0.64, of: ["muhammad"], paint: 6, note: "died 9 AH", trunk: 1.25), .init("fatimah", "Fāṭimah", row: 2.3, x: 0.89, of: ["muhammad"], paint: 6, note: "died 11 AH", trunk: 1.25),
            .init("abulas", "Abū al-ʿĀṣ", row: 3.3, x: 0.13), .init("uthman", "ʿUthmān", row: 3.3, x: 0.51, note: "one after the other"), .init("ali", "ʿAlī", row: 3.3, x: 0.89),
            .init("zaynabs", "ʿAlī\nUmāmah", row: 4.3, x: 0.13, of: ["abulas"], paint: 3), .init("ruqayyahs", "ʿAbdullāh", row: 4.3, x: 0.42, of: ["uthman"], paint: 3, note: "with Ruqayyah"),
            .init("fatimahs", "Al-Ḥasan\nAl-Ḥusayn\nUmm Kulthūm\nZaynab", row: 4.3, x: 0.84, of: ["ali"], paint: 3),
        ], couples: [("muhammad", "khadijah"), ("zaynab", "abulas"), ("ruqayyah", "uthman"), ("ummkulthum", "uthman"), ("fatimah", "ali")], rowHeight: 76, legend: [("Khadījah\u{2019}s", 6), ("Māriyah\u{2019}s", 5), ("His grandchildren", 3)]))),
        "prophetLosses": ArticleFigure("The years he lost them", note: "Two sons before the Hijrah, then three daughters and a son within eight years. By the dates of Ibn Saʿd.", .years(FigureYears(moments: [
            .init(-3, "In Makkah", "Al-Qāsim and ʿAbdullāh", "Both as small children", 0), .init(2, "2 AH", "Ruqayyah", "While he was at Badr", 6), .init(8, "8 AH", "Zaynab", "His eldest daughter", 6), .init(9, "9 AH", "Umm Kulthūm", "", 6),
            .init(10, "10 AH", "Ibrāhīm", "Eighteen months old", 5), .init(11, "11 AH", "The Prophet \u{FDFA} himself", "", 1), .init(11.5, "11 AH", "Fāṭimah", "Six months after him", 6),
        ]))),
        "wivesChildren": ArticleFigure("Who had children", note: "Māriyah was not one of the eleven wives. For the other seven wives no child is recorded.", .dots(FigureDots(groups: [
            .init("Khadījah, with the Prophet \u{FDFA}", 6, 1), .init("Māriyah, with the Prophet \u{FDFA}", 1, 1),
            .init("Khadījah, before him", 3, 7), .init("Umm Salamah, before him", 4, 7), .init("Sawdah, before him", 1, 7), .init("Umm Ḥabībah, before him", 1, 7),
        ], across: 14, apart: true))),
        // MARK: The ten
        "tenKinship": ArticleFigure("Where the ten join his line", note: "Counted back from him \u{FDFA}, father by father, to the grandfather each of them shares with him. All ten were of Quraysh, the children of Fihr.", .bars(FigureBars(bars: [
            .init("ʿAlī", 2, "2, at ʿAbd al-Muṭṭalib", 3), .init("ʿUthmān", 4, "4, at ʿAbd Manāf", 2), .init("Az-Zubayr", 5, "5, at Quṣayy", 5), .init("Saʿd and ʿAbd ar-Raḥmān", 6, "6, at Kilāb", 5), .init("Abū Bakr and Ṭalḥah", 7, "7, at Murrah", 0), .init("ʿUmar and Saʿīd", 8, "8, at Kaʿb", 1), .init("Abū ʿUbaydah", 11, "11, at Fihr", 5),
        ]))),
        "tenYears": ArticleFigure("How the ten left the world", note: "Terracotta marks the five who were killed. Saʿīd’s year is given as 50 or 51.", .years(FigureYears(moments: [
            .init(13, "13 AH", "Abū Bakr", "After an illness", 1), .init(18, "18 AH", "Abū ʿUbaydah", "Of plague, among his soldiers", 1), .init(23, "23 AH", "ʿUmar", "Stabbed at the dawn prayer", 0), .init(32, "about 32", "ʿAbd ar-Raḥmān ibn ʿAwf", "In Madinah", 1),
            .init(35, "35 AH", "ʿUthmān", "Killed in his own house", 0), .init(36, "36 AH", "Ṭalḥah and az-Zubayr", "Killed, and mourned by ʿAlī", 0), .init(40, "40 AH", "ʿAlī", "Struck on his way to the dawn prayer", 0), .init(55, "about 51 and 55", "Saʿīd, and then Saʿd", "The last of the ten", 1)], height: 330))),

        // MARK: Khadijah and A’ishah
        "twoWives": ArticleFigure("Khadījah and ʿĀʾishah", note: "The scholars differ over which was better. Ibn Taymiyyah and Ibn al-Qayyim say that each excelled where the other did not.", .overlap(FigureOverlap(left: .init("Khadījah", ["The first to believe", "His only wife for 25 years", "All his children but one"], 6), both: ["Jibrīl’s greeting", "Mothers of the believers", "Dearly loved by him \u{FDFA}"], right: .init("ʿĀʾishah", ["Cleared in ten āyahs", "He died in her arms", "Over 2,000 hadith"], 2)))),
        "aishahYears": ArticleFigure("Nine years of learning, forty-seven of teaching", note: "Nine years with him (Ṣaḥīḥ al-Bukhārī 5133), and then from 11 AH to 57 or 58 AH.", .share(FigureShare(parts: [.init("In his house \u{FDFA}", 9, "9 years", 2), .init("Teaching after him", 47, "about 47 years", 1)]))),

        // MARK: The schools
        "schoolLands": ArticleFigure("Where each school is followed", note: "Where most people learn their fiqh from it today. Every one of these lands has followers of the others too.", .map(FigureMap(west: -19, east: 124, north: 54, south: -13, regions: [
            .init(name: "Ḥanafī", latitude: 43, longitude: 31, reach: 10, paint: 0, note: "Turkey and the Balkans"), .init(name: "Ḥanafī", latitude: 42, longitude: 66, reach: 9, paint: 0, note: "Central Asia"), .init(name: "Ḥanafī", latitude: 26, longitude: 76, reach: 12, paint: 0, note: "South Asia, the most followed school in the world"),
            .init(name: "Mālikī", latitude: 31, longitude: 3, reach: 9, paint: 1, note: "North Africa"), .init(name: "Mālikī", latitude: 14, longitude: -3, reach: 11, paint: 1, note: "West Africa"),
            .init(name: "Shāfiʿī", latitude: 2, longitude: 42, reach: 10, paint: 2, note: "East Africa, and parts of Egypt and Yemen"), .init(name: "Shāfiʿī", latitude: 0, longitude: 108, reach: 13, paint: 2, note: "Indonesia and Malaysia"),
            .init(name: "Ḥanbalī", latitude: 24.5, longitude: 46, reach: 7, paint: 3, note: "Saudi Arabia and Qatar"),
        ], scale: 2000))),
        "whomToAsk": ArticleFigure("Whom do I follow?", note: "The scholar follows the proof, the student learns through a school and checks it, and everyone else asks those who know (Quran 16:43).", .ask(FigureAsk(questions: [
            .init("Is it a matter of belief?", "Yes", "One creed", "That of the Salaf, and of all four imāms", paint: 1, on: "No"), .init("Is there a clear, authentic text?", "Yes", "Follow the text", "As all four imāms commanded", paint: 1, on: "No"), .init("Can you weigh the proofs yourself?", "Yes", "Follow the stronger proof", "Even against your own teacher", paint: 1, on: "No")], end: "Ask the best scholar you can reach", endNote: "Whichever of the four schools he teaches"))),

        // MARK: The Companions
        "companionAsk": ArticleFigure("Who is a Companion?", note: "The definition of Ibn Ḥajar, at the opening of al-Iṣābah.", .ask(FigureAsk(questions: [
            .init("Met the Prophet \u{FDFA}?", "No", "Not a Companion", "Even one who believed in his time", paint: 7), .init("Believed in him at that meeting?", "No", "Not a Companion", "Even one who accepted Islam after his death", paint: 7), .init("Died upon Islam?", "No", "Not a Companion", "As one who died a Christian in Abyssinia", paint: 7)], end: "A Companion", endNote: "Man or woman, blind or a child, even for an hour"))),
        "firstBelievers": ArticleFigure("How few they were", note: "As those who were there counted (Ṣaḥīḥ al-Bukhārī 3727 and 3660), and then the two pledges at al-ʿAqabah.", .dots(FigureDots(groups: [
            .init("Saʿd: “one third of Islam”", 3, 2), .init("ʿAmmār: five slaves, two women, Abū Bakr", 8, 0), .init("Madinah’s first pledge", 12, 1), .init("Its second, a year later: 73 men, 2 women", 75, 5)], across: 25, apart: true))),
        "teachersAfter": ArticleFigure("How long each was there to ask", note: "From his \u{FDFA} death in 11 AH to theirs, by the best-known dates, and the city each is known for teaching in.", .lives(FigureLives(from: 11, to: 95, ticks: [11, 40, 70], rows: [
            .init("Muʿādh ibn Jabal", 11, 18, 0, when: "to 18 AH"), .init("Ubayy ibn Kaʿb", 11, 22, 1, when: "to about 22"), .init("Ibn Masʿūd", 11, 32, 2, when: "to 32"), .init("Zayd ibn Thābit", 11, 45, 1, when: "to 45"), .init("ʿĀʾishah", 11, 58, 1, when: "to 57 or 58"), .init("Ibn ʿAbbās", 11, 68, 3, when: "to 68"), .init("Ibn ʿUmar", 11, 73, 1, when: "to 73"), .init("Anas ibn Mālik", 11, 93, 4, when: "to 93"),
        ], legend: [("Madinah", 1), ("Kūfah", 2), ("Makkah", 3), ("Baṣrah", 4), ("Syria", 0)]))),
        "fourDeeds": ArticleFigure("Four deeds in one day", note: "The Prophet \u{FDFA} asked who had done each of them that day, and every time it was Abū Bakr. They do not meet in a man, he said, but that he enters Paradise (Ṣaḥīḥ Muslim 1028).", .cycle(FigureCycle(stages: [
            .init("sunrise.fill", "Fasting", "", 2), .init("leaf.fill", "Followed a funeral", "", 7), .init("fork.knife", "Fed a poor man", "", 5), .init("bed.double.fill", "Visited the sick", "", 3)], center: "Abū Bakr", caption: "in one day", turns: false))),
        "umarAgreed": ArticleFigure("When the Quran agreed with him", note: "Ṣaḥīḥ al-Bukhārī 402 and 4670, Ṣaḥīḥ Muslim 1763. The Prophet \u{FDFA} chose mercy and the softer opinion.", .pairs(FigurePairs(left: "What ʿUmar urged", right: "What came down", rows: [
            .init("To pray at the station of Ibrāhīm", "Take it as a place of prayer", "2:125"), .init("To screen the Prophet\u{2019}s wives", "The āyah of the ḥijāb", "33:53"),
            .init("What he told the wives when they united against the Prophet \u{FDFA}", "Nearly his own words", "66:5"), .init("Not to ransom the leaders taken at Badr", "The āyah on those captives", "8:67"),
            .init("Not to pray over the chief hypocrite", "Do not pray over any of them", "9:84")]))),
        "plagueAsk": ArticleFigure("When plague breaks out", note: "The hadith that ʿAbd ar-Raḥmān ibn ʿAwf brought them (Ṣaḥīḥ al-Bukhārī 5729). ʿUmar called it going from the decree of Allah to the decree of Allah.", .ask(FigureAsk(questions: [
            .init("Is there plague in that land?", "No", "Go on your way", paint: 7), .init("Are you already inside it?", "Yes", "Stay, and do not flee", "Abū ʿUbaydah stayed, and died there", paint: 3, on: "No")], end: "Do not enter it", endNote: "ʿUmar turned back at Sargh, 18 AH"))),
        "sisters": ArticleFigure("Two pairs of sisters", note: "The daughters of Abū Bakr, and the daughters of Milḥān, of the Anṣār. The 2,210 counts repeated chains, from the Musnad of Baqīʿ.", .kin(FigureKin(people: [
            .init("abubakr", "Abū Bakr", row: 0, x: 0.23, paint: 7), .init("milhan", "Milḥān", row: 0, x: 0.75, paint: 7),
            .init("aishah", "ʿĀʾishah", row: 1, x: 0.11, of: ["abubakr"], paint: 6, note: "2,210\nhadith"), .init("asma", "Asmāʾ", row: 1, x: 0.355, of: ["abubakr"], paint: 6, note: "of the\ntwo belts"), .init("sulaym", "Umm\nSulaym", row: 1, x: 0.63, of: ["milhan"], paint: 6, note: "armed at\nḤunayn"), .init("haram", "Umm\nḤarām", row: 1, x: 0.88, of: ["milhan"], paint: 6, note: "died on\nCyprus"),
            .init("urwah", "ʿUrwah", row: 2, x: 0.14, of: ["asma"], paint: 1, note: "a jurist of\nMadinah"), .init("abdullah", "ʿAbdullāh", row: 2, x: 0.42, of: ["asma"], paint: 1, note: "killed at\nMakkah, 73 AH"), .init("anas", "Anas", row: 2, x: 0.68, of: ["sulaym"], paint: 1, note: "served him \u{FDFA}\nten years"),
        ], rowHeight: 82))),
        "harunAli": ArticleFigure("As Hārūn was to Mūsā", note: "“But there will be no prophet after me” (Ṣaḥīḥ al-Bukhārī 4416). The likeness is of one who is left in charge, not of one who succeeds after a death.", .overlap(FigureOverlap(left: .init("Hārūn", ["A prophet", "Left in charge for 40 nights", "Died before Mūsā"], 2), both: ["Close kin", "Left in charge for a time"], right: .init("ʿAlī", ["Not a prophet", "Left over Madinah, 9 AH", "Fourth caliph, 35 AH"], 3)))),
        "fourUncles": ArticleFigure("One blood, two paths", note: "He called al-ʿAbbās and the clans of Quraysh by name, and told them that he could avail them nothing against Allah (Ṣaḥīḥ al-Bukhārī 2753).", .grid(FigureGrid(columns: ["His uncle", "Stood by him", "Believed"], rows: [
            .init("Ḥamzah, killed at Uḥud", [true, true, true]), .init("Al-ʿAbbās, who came late", [true, true, true]), .init("Abū Ṭālib, who raised him", [true, true, false]), .init("Abū Lahab, his loudest enemy", [true, false, false]),
        ]))),
        "bedtimeHundred": ArticleFigure("A hundred words, in place of a servant", note: "“This is better for you than what you have requested” (Ṣaḥīḥ al-Bukhārī 3113). ʿAlī said that he never left it after that night.", .dots(FigureDots(groups: [.init("Subḥāna llāh", 33, 1), .init("Al-ḥamdu li-llāh", 33, 2), .init("Allāhu akbar", 34, 5)], across: 17, apart: true))),
        "hammamYears": ArticleFigure("A notebook, checked thirteen centuries later", note: "Muḥammad Ḥamīdullāh published it. The hadith in it match what Aḥmad, al-Bukhārī and Muslim had recorded through Hammām.", .years(FigureYears(moments: [
            .init(632, "632 CE", "The Prophet \u{FDFA} dies", "", 7), .init(679, "about 679", "Abū Hurayrah dies", "His student Hammām had written from him", 2), .init(875, "by 875", "Three imāms record the same hadith", "Aḥmad, al-Bukhārī and Muslim, through Hammām", 1), .init(1953, "the 1950s", "Hammām’s notebook is printed", "From manuscripts that had survived", 5)], height: 250))),
        "councilFunnel": ArticleFigure("From ten men to one caliph", note: "Three gave up their claim to another, and ʿAbd ar-Raḥmān ibn ʿAwf withdrew to choose. He asked the people for three nights, and hardly slept (Ṣaḥīḥ al-Bukhārī 3700 and 7207).", .stack(FigureStack(shape: .funnel, levels: [
            .init("Promised Paradise together", "ʿUmar himself among them", says: "10", paint: 7), .init("Left when ʿUmar died", "Abū Bakr and Abū ʿUbaydah had gone before", says: "7", paint: 3), .init("Named by ʿUmar to choose", "He left out Saʿīd, his own cousin", says: "6", paint: 1), .init("ʿUthmān", "And everyone gave him the pledge", says: "1", paint: 5)]))),
        "threeHands": ArticleFigure("Three generations, hand to hand", note: "A dotted line leaves two teachers out: ʿAlqamah taught an-Nakhaʿī, who taught Ḥammād, who taught Abū Ḥanīfah. Each had many more teachers than these.", .kin(FigureKin(people: [
            .init("masud", "Ibn Masʿūd", row: 0, x: 0.17, paint: 1, note: "Kūfah"), .init("aishah", "ʿĀʾishah", row: 0, x: 0.5, paint: 1, note: "Madinah"), .init("abbas", "Ibn ʿAbbās", row: 0, x: 0.84, paint: 1, note: "Makkah"),
            .init("alqamah", "ʿAlqamah", row: 1, x: 0.17, of: ["masud"], paint: 2), .init("urwah", "ʿUrwah", row: 1, x: 0.5, of: ["aishah"], paint: 2, note: "her sister’s son"), .init("mujahid", "Mujāhid", row: 1, x: 0.84, of: ["abbas"], paint: 2, note: "three times\nthrough the Quran"),
            .init("zuhri", "Az-Zuhrī", row: 2, x: 0.5, of: ["urwah"], paint: 2, note: "first to record\nby order"),
            .init("hanifah", "Abū Ḥanīfah", row: 3, x: 0.17, of: ["alqamah"], paint: 3, far: true), .init("malik", "Mālik", row: 3, x: 0.5, of: ["zuhri"], paint: 3),
        ], rowHeight: 62, legend: [("Companions", 1), ("Their students, the Successors", 2), ("Those who learned from them", 3)]))),

        // MARK: The household
        "caliphsByMarriage": ArticleFigure("Four caliphs, one family", note: "Two gave him \u{FDFA} a daughter, and two married his. Later ʿUmar also married Umm Kulthūm, the daughter of ʿAlī and Fāṭimah (Ṣaḥīḥ al-Bukhārī 2881).", .kin(FigureKin(people: [
            .init("abubakr", "Abū Bakr", row: 0, x: 0.14, paint: 0), .init("umar", "ʿUmar", row: 0, x: 0.86, paint: 1),
            .init("aishah", "ʿĀʾishah", row: 1, x: 0.14, of: ["abubakr"], paint: 6), .init("m", "Muḥammad \u{FDFA}", row: 1, x: 0.5, paint: 5), .init("hafsah", "Ḥafṣah", row: 1, x: 0.86, of: ["umar"], paint: 6),
            .init("uthman", "ʿUthmān", row: 2, x: 0.12, paint: 2), .init("two", "Ruqayyah, then\nUmm Kulthūm", row: 2, x: 0.39, of: ["m"], paint: 6), .init("fatimah", "Fāṭimah", row: 2, x: 0.68, of: ["m"], paint: 6), .init("ali", "ʿAlī", row: 2, x: 0.91, paint: 3),
        ], couples: [("m", "aishah"), ("m", "hafsah"), ("uthman", "two"), ("fatimah", "ali")], rowHeight: 66))),
        "householdMiddle": ArticleFigure("Loving his household, in the middle", note: "ʿAlī himself said that the best of this ummah after its Prophet were Abū Bakr and then ʿUmar (Ṣaḥīḥ al-Bukhārī 3671).", .between(FigureBetween(rows: [
            .init("ʿAlī", "Cursed, as the Nawāṣib did", "Loved, the fourth caliph", "Raised above his station"), .init("His kin", "Their rights neglected", "Honoured, and not sinless", "Held to be free of all error"), .init("Al-Ḥusayn", "Belittled, to defend rulers", "A martyr, killed unjustly", "A yearly rite of wailing")], less: "Too little", middle: "The Sunnah", more: "Too far"))),
        "marriageYears": ArticleFigure("Twenty-eight years with one wife at a time", note: "From his marriage at twenty-five to his death at sixty-three, by the best-known accounts. Most of the later marriages were to widows.", .share(FigureShare(parts: [.init("Khadījah alone", 25, "about 25 years", 6), .init("One wife in his home, Sawdah", 3, "about 3", 1), .init("More than one", 10, "about 10, in Madinah", 2)]))),

        // MARK: The four imams and the later scholars
        "hanifahAsk": ArticleFigure("How Abū Ḥanīfah reached an answer", note: "His method, as his students reported it. Where the Successors had only reasoned, he said that he would reason as they did.", .ask(FigureAsk(questions: [
            .init("Is it in the Book of Allah?", "Yes", "He takes it", paint: 1, on: "No"), .init("Is it in the Sunnah?", "Yes", "He takes it", "And was strict in what he accepted", paint: 1, on: "No"), .init("Did the Companions speak of it?", "Yes", "He chooses among them", "And never steps outside what they said", paint: 1, on: "No")], end: "He reasons for himself", endNote: "As the Successors had", endPaint: 3))),
        "taymiyyahLetters": ArticleFigure("Three books named after those who asked", note: "Each was his answer to people of that town. The first was written in one sitting.", .map(FigureMap(west: 33, east: 48.5, north: 37.6, south: 30, places: [
            .init("Damascus", 33.51, 36.29, .left, "Where he lived and answered"), .init("Wāsiṭ", 32.19, 46.3, .above, "Al-Wāsiṭiyyah, for a judge of the town: the creed of the Salaf in a few pages"), .init("Ḥamāh", 35.13, 36.75, .left, "Al-Ḥamawiyyah: the attributes of Allah, in the words of the Salaf"), .init("Tadmur", 34.56, 38.28, .right, "At-Tadmuriyyah: the Names, the attributes and the decree"),
        ], routes: [.init(points: [33.5, 36.6, 33.9, 40, 33.4, 43.6, 32.3, 46], paint: 1), .init(points: [33.7, 36.35, 34.9, 36.7], paint: 2), .init(points: [33.65, 36.5, 34.45, 38.05], paint: 3)], scale: 200))),
        "qayyimBooks": ArticleFigure("Which of his books?", .split(FigureSplit(root: "What he wrote on", rootNote: "Nine of his books, by their subject", branches: [
            .init("The heart", "", ["The Ranks of the Wayfarers", "The Disease and the Cure", "The Provisions of the Patient"], 0), .init("Worship", "", ["Provisions for the Hereafter", "The Abundant Rain, on dhikr", "Clearing the Understanding, on blessings"], 5), .init("Creed and law", "", ["Informing Those Who Sign", "The Unleashed Thunderbolts", "The Nūniyyah, a poem of some 6,000 lines"], 3)]))),
        "kathirTeachers": ArticleFigure("Who taught Ibn Kathīr", note: "A line runs from teacher to student. He married al-Mizzī’s daughter, and asked to be buried beside Ibn Taymiyyah.", .kin(FigureKin(people: [
            .init("mizzi", "Al-Mizzī", row: 0, x: 0.22, paint: 7, note: "master of narrators"), .init("taymiyyah", "Ibn Taymiyyah", row: 0, x: 0.66, paint: 1, note: "the creed"),
            .init("dhahabi", "Adh-Dhahabī", row: 1, x: 0.15, of: ["mizzi", "taymiyyah"], paint: 3, note: "the history of Islam"), .init("qayyim", "Ibn al-Qayyim", row: 1, x: 0.83, of: ["taymiyyah"], paint: 2, note: "16 years beside him"),
            .init("kathir", "Ibn Kathīr", row: 2, x: 0.46, of: ["mizzi", "taymiyyah", "dhahabi", "qayyim"], paint: 0, note: "tafsīr and history"), .init("rajab", "Ibn Rajab", row: 2, x: 0.85, of: ["qayyim"], paint: 5, note: "fifty hadith"),
        ], rowHeight: 72))),
        "tabariBooks": ArticleFigure("Two books, one method", note: "He warned in the opening of the history that he passes on what he was told, and does not vouch for it.", .overlap(FigureOverlap(left: .init("The tafsīr", ["The Quran, āyah by āyah", "Weighs, and gives his view"], 1), both: ["Each report with its chain", "The reader can judge"], right: .init("The history", ["Creation to 302 AH", "Passes on, does not vouch"], 2)))),
        "dhahabiMap": ArticleFigure("Where he went to hear hadith", note: "He heard from more than a thousand teachers. No road is drawn, for the order of his journeys is not given.", .map(FigureMap(west: 27, east: 44.5, north: 38, south: 19.8, places: [
            .init("Damascus", 33.51, 36.29, .right, "Born here in 673 AH, taught here, and died here in 748"), .init("Baʿlabakk", 34.01, 36.2, .left), .init("Aleppo", 36.2, 37.16, .right), .init("Alexandria", 31.2, 29.92, .above), .init("Cairo", 30.04, 31.24, .below), .init("Madinah", 24.467, 39.611, .right), .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah),
        ], scale: 200))),
    ]
}
#endif
