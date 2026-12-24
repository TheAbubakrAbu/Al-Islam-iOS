import SwiftUI

#if os(iOS)
// The figures of Proving Islam, the Domino Process and the answers to other paths. Another path is drawn from its
// own dates and its own words, never mocked, and a date its own historians doubt says so.

extension ArticleFigures {
    private static func dominoes(_ title: String, _ fallen: Int, _ here: [Int]) -> ArticleFigure {
        ArticleFigure(title, note: "Each domino rests on the one before it. The tall ones have not been argued yet.", .dominoes(FigureDominoes(fallen: fallen, here: here)))
    }

    static let proofs: [String: ArticleFigure] = [
        // MARK: The case
        "caseTree": ArticleFigure("Four lines, one verdict", note: "No line carries the case alone. The question is what explains all of them at once.", .kin(FigureKin(people: [
            .init("messenger", "The Messenger", row: 0, x: 0.25, paint: 0, note: "how he lived"), .init("book", "The Book", row: 0, x: 0.75, paint: 1, note: "never matched"),
            .init("known", "What he could\nnot have known", row: 1, x: 0.25, paint: 2), .init("message", "The message", row: 1, x: 0.75, paint: 3, note: "justice past the tribe"),
            .init("verdict", "The verdict", row: 2, x: 0.5, of: ["messenger", "book", "known", "message"], paint: 5, note: "revelation"),
        ], rowHeight: 66))),
        "coinTosses": ArticleFigure("How separate guesses multiply", note: "If each of five excuses were as likely as a coin toss, all five together would be one chance in thirty-two. This shows the arithmetic only; nobody can measure the real chances.", .dots(FigureDots(groups: [.init("All five true at once", 1, 0), .init("At least one of them false", 31, 7)], across: 16))),
        "thinkerLives": ArticleFigure("Great minds, each inside his age", note: "Every one of them left a mistake that no one now defends. The Quran came down between them, in a trading town in the desert.", .lives(FigureLives(from: -420, to: 1920, ticks: [1, 500, 1000, 1500], rows: [
            .init("Aristotle", -384, -322, 7, when: "384–322 BCE"), .init("Ptolemy", 100, 170, 7, when: "about 100–170"), .init("Galen", 129, 216, 7, when: "129 to about 216"), .init("The Quran is revealed", 610, 632, 1, when: "610–632"), .init("Galileo", 1564, 1642, 7, when: "1564–1642"), .init("Newton", 1642, 1727, 7, when: "1642–1727"), .init("Darwin", 1809, 1882, 7, when: "1809–1882"),
        ], era: "CE"))),
        "heracliusAnswers": ArticleFigure("Six answers from an enemy", note: "Abū Sufyān, still his enemy, answering Heraclius in front of his own companions (Ṣaḥīḥ al-Bukhārī 7).", .steps(FigureSteps(steps: [
            .init("point.3.connected.trianglepath.dotted", "His lineage", "Noble among us", paint: 1), .init("crown.fill", "A king before him?", "None", paint: 2), .init("person.3.fill", "Who follows him?", "The weak, and they grow", paint: 3), .init("arrow.uturn.backward", "Do they leave him?", "No one, out of dislike", paint: 5), .init("text.bubble.fill", "Did he ever lie?", "No", paint: 0), .init("hand.raised.fill", "Does he break his word?", "Never", paint: 4),
        ]))),
        "motives": ArticleFigure("Three motives, tested", .steps(FigureSteps(steps: [
            .init("banknote.fill", "Money", "He asked no payment, and died with his armour in pawn", paint: 5), .init("crown.fill", "Power", "Ruler of Arabia, and he slept on a palm-leaf mat", paint: 2), .init("star.fill", "Status", "He had it, and the message cost him it", paint: 3),
        ], numbered: false))),
        "challengeStair": ArticleFigure("Smaller and smaller, and still no answer", note: "Counted in sūrahs. The scholars differ over which āyah came down first; the least it asks is one sūrah, and the shortest, al-Kawthar, is three āyahs.", .bars(FigureBars(bars: [
            .init("The like of this Quran", 114, "114, 17:88", 3), .init("Ten sūrahs like it", 10, "10, 11:13", 2), .init("One sūrah like it", 1, "1, 10:38 and 2:23", 0),
        ]))),
        "styleBars": ArticleFigure("Two voices, by their words", note: "From Ḥalīm Sayoud’s comparison of the Quran with a sample of the hadith, as the article gives it.", .bars(FigureBars(bars: [
            .init("Every distinct word", 100, "100%", 7), .init("The Quran’s words not in the hadith", 83, "83%", 1), .init("The hadith’s words not in the Quran", 62, "62%", 0),
        ]))),
        "rhymeBars": ArticleFigure("How often neighbouring lines rhyme", note: "The average rhyme between one sentence and the next, in the same study.", .bars(FigureBars(bars: [.init("The Quran", 2.52, "2.52", 1), .init("The hadith", 0.46, "0.46", 0)]))),
        "hieroglyphYears": ArticleFigure("When anyone could read them", note: "The last dated inscription is from 394 CE, and Champollion read the script again in 1822. The Quran came down while no one alive could check Egypt’s own words.", .lives(FigureLives(from: -3300, to: 2100, ticks: [-3000, -2000, -1000, 1000, 2000], rows: [
            .init("Egypt writes in hieroglyphs", -3200, 394, 2, when: "to 394 CE"), .init("No one can read them", 394, 1822, 7, when: "394–1822"), .init("Read again", 1822, 2026, 1, when: "from 1822"),
        ], era: "CE", marks: [(610, "the Quran begins to come down")]))),
        "kingOrPharaoh": ArticleFigure("King or Pharaoh?", note: "Genesis 39 to 50 is counted in the King James Version. The Quran calls the ruler of Yūsuf’s time the king, and keeps Pharaoh for Mūsā’s.", .bars(FigureBars(bars: [
            .init("Genesis on Joseph: “Pharaoh”", 87, "87 times", 7), .init("Sūrah Yūsuf: “the king”", 5, "5 times", 1), .init("Sūrah Yūsuf: “Pharaoh”", 0, "never", 0), .init("The Quran on Mūsā: “Pharaoh”", 74, "74 times", 2),
        ]))),
        "pharaohTitle": ArticleFigure("When the king became “Pharaoh”", note: "Dates as Egyptologists usually give them. The word first meant the palace. Yūsuf is usually placed before the New Kingdom and Mūsā in it, though neither the Quran nor Egypt gives a date.", .lives(FigureLives(from: -2750, to: -1000, ticks: [-2500, -2000, -1500], rows: [
            .init("Old Kingdom: the pyramids", -2686, -2181, 7, when: "2686–2181"), .init("Middle Kingdom", -2055, -1650, 7, when: "2055–1650"), .init("Foreign kings in the north", -1650, -1550, 3, when: "1650–1550"), .init("New Kingdom: “Pharaoh” is the king", -1550, -1069, 2, when: "1550–1069"),
        ], era: "CE"))),
        "isaiahMap": ArticleFigure("The names in Isaiah are Arabian", note: "Kedar and Tema are sons of Ismāʿīl (Genesis 25:13–15). Jewish and Christian readers place Sela in Edom; some Muslim writers read it as Salʿ, the hill inside Madinah.", .map(FigureMap(west: 32.5, east: 44.5, north: 33, south: 20.3, places: [
            .init("Tema", 27.63, 38.54, .right, "Taymāʾ, whose people brought water “to him that was thirsty”"), .init("Dedan", 26.62, 37.92, .left, "Al-ʿUlā, north of Madinah"), .init("Sela", 30.77, 35.58, .left, "Edom’s rock city, on the usual reading", mark: .unsure), .init("Jerusalem", 31.778, 35.236, .left), .init("Madinah", 24.467, 39.611, .right), .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah),
        ], regions: [.init(name: "Kedar", latitude: 29.6, longitude: 40.4, reach: 2.6, paint: 2, note: "The Bible’s name for the Arabs of the desert")], scale: 200))),
        "paranMap": ArticleFigure("Sinai, Seir, Paran", note: "Deuteronomy 33:2 read as the Torah, the Gospel and the Quran: the reading of Ibn Qutaybah, Ibn Taymiyyah and Ibn al-Qayyim. Jewish and Christian readers place Paran in the desert south of Canaan.", .map(FigureMap(west: 31, east: 43, north: 33.5, south: 20.3, places: [
            .init("Sinai", 28.54, 33.97, .left, "The Torah, sent down to Mūsā", mark: .peak), .init("Seir", 31.0, 35.55, .right, "The land of Shām: the Gospel, given to ʿĪsā", mark: .peak), .init("Paran, others say", 30.2, 34.3, .right, "Where Jewish and Christian readers place it", mark: .unsure), .init("Makkah", 21.4225, 39.826, .right, "Paran: where Ismāʿīl lived, and where the Quran came down", mark: .kaabah),
        ], scale: 200))),
        "justiceReach": ArticleFigure("How far justice and mercy reach", note: "A tribe’s law stopped at the first ring.", .reach(FigureReach(rings: [
            .init("You and your kin", "witness even against them, 4:135", 1), .init("A people you hate", "be just to them, 5:8", 0), .init("Others who live in peace with you", "be good to them, 60:8", 3), .init("Every animal", "a dog given water earned forgiveness", 5),
        ]))),
        "fineTuned": ArticleFigure("One number, and the room it has", note: "How firmly an atom’s core holds together: the share of a star’s hydrogen that becomes light. The bounds are Martin Rees’s (Just Six Numbers, 1999). A Muslim’s faith rests on no one number.", .dial(FigureDial(from: 0, to: 0.014, band: 0.006 ... 0.008, value: 0.007, says: "0.007", below: "hydrogen never joins, so there is nothing but hydrogen", above: "the hydrogen is used up at once, so there is no water", ticks: [(0, "0"), (0.006, "0.006"), (0.008, "0.008"), (0.014, "0.014")]))),
        "cosmicAges": ArticleFigure("How old, by the evidence", note: "As astronomers measure them today. The Quran gives no age for any of them; it says that they began.", .bars(FigureBars(bars: [.init("The universe", 13.8, "13.8 billion years", 4), .init("The sun", 4.6, "4.6 billion years", 2), .init("The Earth", 4.5, "4.5 billion years", 1)]))),
        "abuLahabYears": ArticleFigure("Ten years to answer one sūrah", note: "He had only to say he believed, even as a lie. The year of the sūrah is approximate.", .lives(FigureLives(from: 610, to: 634, ticks: [615, 620, 625, 630], rows: [
            .init("The sūrah recited in his hearing", 613, 624, 0, when: "about 613–624"), .init("Other enemies become Muslims", 616, 630, 1, when: "ʿUmar, then Abū Sufyān"),
        ], era: "", marks: [(624, "Abū Lahab dies, an idolater")]))),
        "prophecyAges": ArticleFigure("From the words to the event", note: "Each bar starts about when the words came, in the Quran or from him \u{FDFA}, and ends when it happened. The starting years are approximate, and the Romans’ is the latest the article allows: the āyah gave them three to nine years.", .lives(FigureLives(from: 610, to: 665, ticks: [610, 620, 630, 640, 650, 660], rows: [
            .init("Abū Lahab dies a disbeliever", 613, 624, 0, when: "624"), .init("The Romans win", 619, 627, 3, when: "627"), .init("ʿAmmār is killed by the transgressing party", 622, 657, 4, when: "657"), .init("They enter the Sacred Mosque", 628, 629, 1, when: "629"), .init("The first fleet sails", 628, 649, 3, when: "649"), .init("Chosroes’ treasure is opened", 630, 637, 2, when: "637"), .init("Al-Ḥasan joins two armies", 630, 661, 5, when: "661"), .init("Fāṭimah is first to follow him", 632, 632.6, 6, when: "632"),
        ], era: ""))),

        // MARK: The seven dominoes
        "dominoAll": ArticleFigure("The seven dominoes", note: "One argument, from the fact that anything exists to the testimony of faith.", .dominoes(FigureDominoes(fallen: 6, here: []))),
        "domino12": dominoes("Dominoes 1 and 2", 1, [1, 2]), "domino3": dominoes("Domino 3", 2, [3]), "domino4": dominoes("Domino 4", 3, [4]), "domino5": dominoes("Domino 5", 4, [5]), "domino6": dominoes("Domino 6", 5, [6]),
        "domino7": ArticleFigure("The last domino", note: "Six have fallen, and the seventh is what they fall on.", .dominoes(FigureDominoes(fallen: 6, here: [7]))),
        "whereStops": ArticleFigure("Where each path stops", note: "Each is answered at the domino it denies.", .dominoes(FigureDominoes(fallen: 1, here: [], stops: [2: "Atheism, agnosticism", 4: "Many gods", 5: "Deism", 6: "Other books"]))),
        "dawahThree": ArticleFigure("The three ways of 16:125", note: "Ibn al-Qayyim: each suits a different listener.", .steps(FigureSteps(steps: [
            .init("lightbulb.fill", "Wisdom", "For the one who wants the truth", paint: 2), .init("heart.fill", "Good counsel", "For the one who knows and is slow", paint: 0), .init("bubble.left.and.bubble.right.fill", "The best argument", "For the one who disputes", paint: 3),
        ], numbered: false))),

        // MARK: Other paths
        "religionYears": ArticleFigure("When each path begins", note: "By its own history, or by its historians where it has none; Zarathustra’s date is disputed by centuries. Islam is the religion of every prophet, sealed with Muḥammad \u{FDFA}.", .lives(FigureLives(from: -1700, to: 2030, ticks: [-1500, -500, 500, 1500], rows: [
            .init("Islam", -1700, 2026, 1, when: "from the first prophet to the last", fades: true), .init("Hindu traditions", -1500, 2026, 2, when: "the Vedas, about 1500 BCE", fades: true), .init("Zoroastrianism", -1200, 2026, 7, when: "about 1500–1000 BCE", fades: true), .init("Buddhism", -450, 2026, 4, when: "about the 5th century BCE", fades: true), .init("Christianity", 33, 2026, 3, when: "1st century"), .init("Sikhism", 1500, 2026, 0, when: "about 1500"), .init("Bahāʾī faith", 1863, 2026, 6, when: "1863"), .init("Aḥmadiyyah", 1889, 2026, 6, when: "1889"), .init("Nation of Islam", 1930, 2026, 6, when: "1930"),
        ], era: "CE"))),
        "worldShares": ArticleFigure("What the world says it follows", note: "Shares of all people in 2020, counted by the Pew Research Center. A number tells how many hold a path, not whether it is true (Quran 6:116).", .bars(FigureBars(bars: [
            .init("Christians", 28.8, "28.8%", 3), .init("Muslims", 25.6, "25.6%", 1), .init("No religion", 24.2, "24.2%", 7), .init("Hindus", 14.9, "14.9%", 2), .init("Buddhists", 4.1, "4.1%", 4), .init("Everyone else", 2.4, "2.4%", 0),
        ]))),
        "claimsGrid": ArticleFigure("Claims that cannot all be true", note: "Each as its own followers state it. Where two columns differ in a row, one of them is wrong.", .grid(FigureGrid(columns: ["Islam", "Judaism", "Christianity"], rows: [
            .init("God has no son", [true, true, false]), .init("ʿĪsā is the Messiah", [true, false, true]), .init("ʿĪsā is God", [false, false, true]), .init("He died on the cross", [false, true, true]), .init("Muḥammad \u{FDFA} is a prophet", [true, false, false]),
        ]))),
        "trinityYears": ArticleFigure("From ʿĪsā to the creed", note: "Some Christians called Jesus divine before Nicaea; the councils settled what most churches confess. The word Trinity is not in the Bible.", .lives(FigureLives(from: 0, to: 480, ticks: [100, 200, 300, 400], rows: [
            .init("ʿĪsā calls to the One God", 1, 33, 1, when: "to about 30"), .init("The four Gospels are written", 65, 110, 2, when: "about 65–110"), .init("Nicaea: the Son", 325, 327, 0, when: "325"), .init("Constantinople: the Spirit", 381, 383, 0, when: "381"), .init("Chalcedon: two natures", 451, 453, 0, when: "451"),
        ], era: ""))),
        "bibleBooks": ArticleFigure("How many books in a Bible?", .bars(FigureBars(bars: [.init("Protestant", 66, "66", 3), .init("Catholic", 73, "73", 0), .init("Eastern Orthodox", 77.5, "76 to 79", 2), .init("Ethiopian Orthodox", 81, "81", 1)]))),
        "guruLives": ArticleFigure("The ten Gurus", note: "The dates Sikhs give. From the first birth to the last death is less than two and a half centuries.", .lives(FigureLives(from: 1460, to: 1715, ticks: [1500, 1550, 1600, 1650, 1700], rows: [
            .init("Nanak", 1469, 1539, 2, when: "1469–1539"), .init("Angad", 1504, 1552, 7, when: "1504–1552"), .init("Amar Das", 1479, 1574, 7, when: "1479–1574"), .init("Ram Das", 1534, 1581, 7, when: "1534–1581"), .init("Arjan", 1563, 1606, 0, when: "1563–1606"), .init("Hargobind", 1595, 1644, 7, when: "1595–1644"), .init("Har Rai", 1630, 1661, 7, when: "1630–1661"), .init("Har Krishan", 1656, 1664, 7, when: "1656–1664"), .init("Tegh Bahadur", 1621, 1675, 7, when: "1621–1675"), .init("Gobind Singh", 1666, 1708, 3, when: "1666–1708"),
        ], era: "", legend: [("Nanak, the first", 2), ("Arjan gathered the scripture, 1604", 0), ("Gobind Singh, the last man among them", 3)]))),
        "avestaGap": ArticleFigure("From the hymns to the page", note: "Zarathustra’s date is the one most scholars now give. The Quran was written down while it was being revealed.", .lives(FigureLives(from: -1600, to: 1500, ticks: [-1500, -500, 500, 1500], rows: [
            .init("Zarathustra’s hymns", -1500, -1000, 2, when: "about 1500–1000 BCE", fades: true), .init("Kept by memory alone", -1000, 450, 7, when: "some 1,500 years"), .init("An alphabet to write them", 450, 600, 3, when: "5th or 6th century"), .init("The oldest copy that survives", 1323, 1345, 0, when: "1323"),
        ], era: "CE", marks: [(610, "the Quran, written as it came")]))),
        "eastYears": ArticleFigure("The East, century by century", note: "Whether Laozi lived is itself uncertain; tradition makes him older than Confucius.", .lives(FigureLives(from: -650, to: 800, ticks: [-500, 1, 500], rows: [
            .init("Laozi, if he lived", -600, -500, 7, when: "6th century BCE", fades: true), .init("Confucius", -551, -479, 2, when: "551–479 BCE"), .init("The oldest Tao Te Ching", -310, -290, 3, when: "about 300 BCE"), .init("An embassy from ʿUthmān’s time", 651, 662, 1, when: "651"), .init("The first book of Shinto", 712, 723, 0, when: "712"),
        ], era: "CE"))),
        "chinaMap": ArticleFigure("How Islam reached China", note: "Merchants came by sea to the southern ports; the Tang history records the embassy of 651, in the caliphate of ʿUthmān.", .map(FigureMap(west: 34, east: 126, north: 43, south: -3, places: [
            .init("Madinah", 24.467, 39.611, .right), .init("Guangzhou", 23.13, 113.26, .left, "Arab and Persian merchants settled here"), .init("Quanzhou", 24.87, 118.68, .above, "Ibn Baṭṭūṭah found mosques and a judge here in the 1340s"), .init("Changʾan", 34.27, 108.9, .above, "The Tang capital, where the embassy came, 651"),
        ], routes: [.init(points: [27.2, 52, 22.4, 60.5, 14, 70, 7.4, 77.4, 5.6, 81, 6, 94, 1.3, 103.6, 9, 109.6, 17, 112, 22.4, 113.6], paint: 3)], scale: 2000))),
        "claimantYears": ArticleFigure("Those who came after the last", note: "He \u{FDFA} said there would be “about thirty liars, all of whom will be claiming to be the messengers of Allah” (Ṣaḥīḥ al-Bukhārī 3609). Their followers give them different titles; all are set after the Seal of the Prophets.", .lives(FigureLives(from: 1800, to: 1985, ticks: [1800, 1850, 1900, 1950], rows: [
            .init("Bahāʾullāh, Iran", 1817, 1892, 4, when: "1817–1892"), .init("The Bāb, Shiraz", 1819, 1850, 4, when: "1819–1850"), .init("Mīrzā Ghulām Aḥmad, Qadian", 1835, 1908, 0, when: "1835–1908"), .init("Elijah Muhammad, America", 1897, 1975, 2, when: "1897–1975"), .init("W. D. Fard, Detroit", 1930, 1934, 2, when: "1930–1934"),
        ], era: ""))),
        "idolSteps": ArticleFigure("How the first idols came to be", note: "Wadd, Suwāʿ, Yaghūth, Yaʿūq and Nasr: righteous men of Nūḥ’s people, as Ibn ʿAbbās told it (Ṣaḥīḥ al-Bukhārī 4920).", .steps(FigureSteps(steps: [
            .init("heart.fill", "Good men", "Loved for their worship", paint: 5), .init("cube.fill", "Statues", "Set up to remember them", paint: 2), .init("hourglass", "Forgetting", "The knowledge was lost", paint: 7), .init("exclamationmark.triangle.fill", "Worship", "The statues were prayed to", paint: 0),
        ], columns: 2))),
        "oneLife": ArticleFigure("One road, not a wheel", note: "“You were lifeless and He brought you to life; then He will cause you to die, then He will bring you [back] to life, and then to Him you will be returned” (Quran 2:28).", .steps(FigureSteps(steps: [
            .init("sparkle", "Created", "Out of nothing", paint: 2), .init("figure.walk", "This life", "Lived once", paint: 5), .init("moon.zzz.fill", "Death", "Tasted once", paint: 7), .init("sunrise.fill", "Raised", "The same person", paint: 3), .init("scalemass.fill", "Judged", "By One who knows", paint: 1), .init("infinity", "Home", "With no end", paint: 4),
        ]))),
        "liberalLives": ArticleFigure("Three builders of liberalism", note: "The idea that a person belongs first to himself has authors and dates.", .lives(FigureLives(from: 1600, to: 2030, ticks: [1650, 1750, 1850, 1950], rows: [
            .init("John Locke", 1632, 1704, 3, when: "1632–1704"), .init("John Stuart Mill", 1806, 1873, 2, when: "1806–1873"), .init("John Rawls", 1921, 2002, 0, when: "1921–2002"),
        ], era: ""))),
        "shiaYears": ArticleFigure("The names came later than the Companions", note: "In 37 AH the party of ʿAlī was a side in a dispute among Muslims, not a creed.", .lives(FigureLives(from: 1, to: 300, ticks: [50, 100, 150, 200, 250], rows: [
            .init("The age of the Companions", 1, 110, 1, when: "to about 110 AH"), .init("Those who stood with ʿAlī at Ṣiffīn", 37, 40, 2, when: "37 AH"), .init("Those who deserted Zayd ibn ʿAlī", 122, 125, 0, when: "122 AH"), .init("An imām said to be hidden", 260, 264, 0, when: "260 AH"),
        ]))),
        "sufiYears": ArticleFigure("Older than the orders", note: "The first ascetics were men of the Sunnah. The organised orders, each with a shaykh and a pledge, took shape centuries after them; the dates are approximate.", .lives(FigureLives(from: 1, to: 800, ticks: [100, 300, 500, 700], rows: [
            .init("The Prophet \u{FDFA} and his Companions", 1, 110, 1, when: "to about 110 AH"), .init("The early ascetics", 110, 220, 2, when: "2nd and 3rd centuries"), .init("Al-Junayd: every path is closed but his \u{FDFA}", 220, 297, 5, when: "d. 297 AH"), .init("The organised orders", 550, 800, 0, when: "from about the 6th century"),
        ]))),
        "idolsMap": ArticleFigure("The idols of Arabia", note: "Three hundred and sixty stood round the Kaʿbah alone (Ṣaḥīḥ al-Bukhārī 4287). The other sites are where the historians place them; all were pulled down in his \u{FDFA} last years.", .map(FigureMap(west: 37.6, east: 44, north: 24.6, south: 18.6, places: [
            .init("The Kaʿbah", 21.4225, 39.826, .left, "360 idols, struck down in 8 AH", mark: .kaabah), .init("Al-Lāt", 21.27, 40.42, .right, "At aṭ-Ṭāʾif"), .init("Al-ʿUzzā", 21.78, 40.2, .right, "At Nakhlah"), .init("Manāt", 22.4, 39.25, .right, "At Qudayd, by the sea"), .init("Dhul-Khalaṣah", 20.15, 41.3, .right, "Destroyed by Jarīr (Ṣaḥīḥ al-Bukhārī 4355), and again in 1925", mark: .unsure),
        ], scale: 100))),
    ]
}
#endif
