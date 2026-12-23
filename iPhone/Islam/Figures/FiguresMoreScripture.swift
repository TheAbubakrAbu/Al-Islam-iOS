import SwiftUI

#if os(iOS)
// The Preservation of the Quran, the qiraat, the Science of Hadith and Proving Islam, second round: how a chain breaks and
// is mended, how the readings divide and agree, what the counts count, and each argument drawn with its limits.
extension ArticleFigures {
    static let moreScripture: [String: ArticleFigure] = [
        // MARK: The Quran and its readings
        "quranNamesItself": ArticleFigure("Where the Quran names itself", note: "Āyahs that say the word quran, the recitation. It calls itself the Book, the Reminder and the Criterion as well.", .mentions(FigureMentions("quran", 1))),
        "wordsToRoots": ArticleFigure("From every word to its root", note: "Counted in the Ḥafṣ muṣḥaf. The first and the last are exact, and the three between are rounded.", .stack(FigureStack(shape: .funnel, levels: [
            .init("Words", "Every one that is recited", says: "77,430", paint: 1), .init("Spellings, with their vowels", "Each written form once", says: "19,500", paint: 3), .init("Spellings, without them", says: "14,900", paint: 3), .init("Dictionary words", "“He said” and “they said” are one", says: "4,800", paint: 2), .init("Roots", "Where the words grow from", says: "1,642", paint: 5),
        ]))),
        "openingPatterns": ArticleFigure("Fourteen openings, twenty-nine sūrahs", note: "Ḥā Mīm is counted here where it stands alone. Sūrah 42 adds ʿAyn Sīn Qāf to it, and is among the ten.", .share(FigureShare(parts: [
            .init("Alif Lām Mīm", 6, "6 sūrahs", 2), .init("Ḥā Mīm", 6, "6 sūrahs", 1), .init("Alif Lām Rā", 5, "5 sūrahs", 3), .init("Ṭā Sīn Mīm", 2, "2 sūrahs", 4), .init("Ten other openings", 10, "one sūrah each", 7),
        ]))),
        "daysToFinish": ArticleFigure("How long one reading takes", note: "“He who recites the Quran in a period less than three days does not understand it” (Sunan Abī Dāwūd 1394, graded ṣaḥīḥ by al-Albānī).", .bars(FigureBars(bars: [
            .init("One ḥizb a day", 60, "60 days", 3), .init("One juzʾ a day", 30, "30 days, a Ramaḍān", 1), .init("Two juzʾ a day", 15, "15 days", 1), .init("Ten juzʾ a day", 3, "3 days, the fewest in this hadith", 2),
        ]))),
        "clearAyahs": ArticleFigure("Clear āyahs, and those read by them", note: "Quran 3:7. The Quran explains the Quran: what is unclear in one place is taken back to what is clear in another.", .split(FigureSplit(root: "The āyahs of the Quran", rootNote: "All of it from Allah", branches: [
            .init("Muḥkam", "Clear and decisive", ["The foundation of the Book", "The rest is read by them"], 5), .init("Mutashābih", "Not entirely plain", ["Taken back to the clear ones", "Never set against them"], 2),
        ]))),
        "tafsirYears": ArticleFigure("A thousand years of explaining it", note: "The years are those in which each author died. Every one of them built on the explanations of the Companions and their students.", .years(FigureYears(moments: [
            .init(11, "11 AH", "The Prophet \u{FDFA} dies", "He made it clear to the people (16:44)", 1), .init(310, "310", "Aṭ-Ṭabarī", "The early explanations, with their chains", 2), .init(516, "516", "Al-Baghawī", "", 2), .init(774, "774", "Ibn Kathīr", "The Quran by the Quran, then by hadith", 2), .init(1376, "1376", "As-Saʿdī", "Short, and in plain words", 2),
        ], height: 230))),
        "askedForMore": ArticleFigure("He \u{FDFA} kept asking for more ease", note: "“My people are not capable of doing it,” he said each time, until seven ways were given (Ṣaḥīḥ Muslim 821). These are the aḥruf, not the seven famous readers.", .bars(FigureBars(bars: [
            .init("The first command", 1, "in one way", 7), .init("The second", 2, "in two", 3), .init("The third", 3, "in three", 3), .init("The fourth", 7, "in seven", 5),
        ]))),
        "ahrufNotQiraat": ArticleFigure("Seven aḥruf are not seven readers", note: "“Whoever thinks the reading of these readers … is the seven aḥruf in the hadith has made a grave error”: Makkī ibn Abī Ṭālib (in Fatḥ al-Bārī 9/31).", .overlap(FigureOverlap(left: .init("The seven aḥruf", ["The ways it was sent down", "Named in his \u{FDFA} own hadith", "Scholars differ on what each one is"], 2), both: ["Revealed, not invented", "One never contradicts another"], right: .init("The ten qirāʾāt", ["The ways the muṣḥaf is read", "Named after ten imāms", "Seven gathered first, about 300\u{00A0}AH"], 1)))),
        "readersDivide": ArticleFigure("The ten imāms, word by word", note: "How many of the ten read each word one way or the other. The sides change every time, and both readings are the Quran.", .sides(FigureSides(left: "One reading", right: "The other", rows: [
            .init("1:4", 4, "4: Owner", 6, "6: King"), .init("2:10", 4, "4: they lied", 6, "6: they denied"), .init("2:259", 5, "5: We raise them", 5, "5: We revive them"), .init("2:125", 8, "8: take it", 2, "2: they took it"), .init("17:102", 9, "9: you know", 1, "1: I know"),
        ], leftPaint: 1, rightPaint: 3, together: true))),
        "twoReadingsOneRuling": ArticleFigure("Two readings of 2:222, one ruling", note: "When a husband may approach his wife after her menses, in the view of most scholars. Each reading asks one of the two questions.", .ask(FigureAsk(questions: [
            .init("Has the bleeding stopped?", "No", "Not yet", "“Until they are pure”: Ḥafṣ and most readers", paint: 2), .init("Has she bathed?", "No", "Not yet", "“Until they have purified themselves”: Ḥamzah and others", paint: 2),
        ], end: "He may come to her", endNote: "“When they have purified themselves, then come to them”"))),
        "companionsBehind": ArticleFigure("The Companions behind the ten readings", note: "How many of the ten readings are transmitted from each, counted from the list on this page. Seven more Companions stand behind them too, ʿUmar among them.", .bars(FigureBars(bars: [
            .init("Zayd ibn Thābit", 9, "9 of the ten", 1), .init("Ubayy ibn Kaʿb", 9, "9", 1), .init("ʿUthmān", 7, "7", 3), .init("ʿAlī", 6, "6", 3), .init("Ibn Masʿūd", 6, "6", 3), .init("Ibn ʿAbbās", 6, "6", 3),
        ]))),
        "threePoems": ArticleFigure("Ten readings in three poems", note: "Lines to memorise. The first two together are the shorter road to the ten; the third is the longer one, with many more routes under each narrator.", .bars(FigureBars(bars: [
            .init("Ash-Shāṭibiyyah", 1173, "1,173 lines, for seven readings", 1), .init("Ad-Durrah", 240, "about 240, for the other three", 2), .init("Ṭayyibat an-Nashr", 1015, "about 1,015, for all ten", 3),
        ]))),
        "pageLayers": ArticleFigure("What lies on one page", note: "The skeleton is the same under all twenty, apart from a few dozen places where ʿUthmān’s copies differed by a letter or a word; each reading follows one of them.", .stack(FigureStack(shape: .wall, levels: [
            .init("The print’s colours", "What differs from Ḥafṣ, merges or tilts", says: "today", paint: 6), .init("The riwāyah’s own marks", "A hamzah or a dot, a small wāw, a madd", says: "20 ways", paint: 4), .init("The vowel signs", "From al-Khalīl, who died in 170 AH", says: "a, i, u", paint: 3), .init("The dots of the letters", "They tell b from t", says: "b, t", paint: 2), .init("The skeleton", "The rasm, as the Companions wrote it", says: "1", paint: 1),
        ]))),
        "hamzahFour": ArticleFigure("How far each goes with the hamzah", note: "In most words; Ḥafṣ says them all but one, at 41:44. Hamzah signs in each text: Ḥafṣ 19,170, Qālūn 19,043, as-Sūsī 17,869, Warsh 14,546.", .grid(FigureGrid(columns: ["Qālūn", "As-Sūsī", "Warsh"], rows: [
            .init("Eases the second of two", [true, true, true]), .init("Turns a quiet one into a long vowel", [false, true, true]), .init("Passes its vowel back and drops it", [false, false, true]),
        ]))),
        "pathThreeWays": ArticleFigure("One word, three sounds", note: "“The path” in 1:6. The meaning is one, and all three were taught from teacher to student.", .split(FigureSplit(root: "The path", rootNote: "One word in the skeleton", branches: [
            .init("A heavy s", "Ṣād", ["Most of the readers"], 1), .init("A light s", "Sīn", ["Qunbul", "Ruways"], 3), .init("Between s and z", "Ishmām", ["Khalaf from Ḥamzah", "Khallād, in one of two ways"], 4),
        ]))),
        "warshLengths": ArticleFigure("Three lengths, all from Warsh", note: "The long vowel that comes after a hamzah, as in āmanū, “they believed”. Nothing on the page shows it but the colour.", .bars(FigureBars(bars: [
            .init("Every other reading", 2, "2 counts", 7), .init("Warsh, the short way", 2, "2 counts", 1), .init("Warsh, the middle way", 4, "4 counts", 1), .init("Warsh, the long way", 6, "6 counts", 1),
        ]))),
        "wordBuckets": ArticleFigure("How each word was sorted", note: "Every word of a riwāyah’s print was laid beside Ḥafṣ. The numbers are Warsh’s, read by a program from the printed page.", .ask(FigureAsk(questions: [
            .init("The same letters and the same vowels?", "Yes", "Identical", "Warsh: 54,562 words", paint: 5, on: "No"), .init("The same skeleton of letters?", "Yes", "Same skeleton", "Other vowels, or another way to write it. Warsh: 21,367", paint: 3, on: "No"),
        ], end: "A different word", endNote: "Warsh: 1,544, every one of them transmitted", endPaint: 2))),
        "sixCounts": ArticleFigure("Six counts of one text", note: "The words do not change, 77,424 to 77,468 in all twenty, only where an āyah ends; this app counts as the Kufans do. The names of the two Madinan counts follow ad-Dānī.", .bars(FigureBars(bars: [
            .init("Kufan", 6236, "6,236 āyahs", 2), .init("Syrian", 6226, "6,226", 1), .init("Makkan", 6220, "6,220", 1), .init("Earlier Madinan", 6217, "6,217", 1), .init("Later Madinan", 6214, "6,214", 1), .init("Basran", 6204, "6,204", 1),
        ]))),

        // MARK: The Quran preserved
        "quranOfRevelation": ArticleFigure("Where the Quran speaks of revelation", note: "Āyahs that use waḥy, the word for revealing, in any of its senses.", .mentions(FigureMentions("revelation", 2))),
        "fortyBefore": ArticleFigure("Forty years without a line of it", note: "“I had remained among you a lifetime before it. Then will you not reason?” (Quran 10:16)", .share(FigureShare(parts: [
            .init("Before the first word", 40, "40 years", 7), .init("Revealed in Makkah", 13, "13 years", 2), .init("Revealed in Madinah", 10, "10 years", 1),
        ]))),
        "howItCame": ArticleFigure("How it came to him \u{FDFA}", note: "His own answer when he was asked (Ṣaḥīḥ al-Bukhārī 2). ʿĀʾishah saw the sweat fall from his forehead on a very cold day.", .split(FigureSplit(root: "The revelation comes", rootNote: "At a time he did not choose", branches: [
            .init("Like a bell", "The ringing of a bell", ["The hardest of all on him", "It passes, and he has grasped it"], 4), .init("As a man", "The angel comes in a man’s form", ["He speaks to him", "He grasps what is said"], 3),
        ]))),
        "revelationPlaces": ArticleFigure("Where it came down", note: "What came on the road or at ʿArafah still counts as Madinan. The name goes by time: before the Hijrah, or after it.", .map(FigureMap(west: 36.6, east: 43, north: 25.2, south: 20.5, places: [
            .init("Makkah", 21.4225, 39.826, .left, "13 years. The first words came in the cave of Ḥirāʾ, above the town", mark: .kaabah), .init("Madinah", 24.467, 39.611, .right, "10 years"), .init("ʿArafah", 21.355, 39.984, .right, "“This day I have perfected for you your religion” (5:3)"), .init("The road home", 22.35, 39.45, .right, "Sūrah al-Fatḥ, on the way back from al-Ḥudaybiyah", mark: .unsure, atlas: ""),
        ], scale: 100))),
        "seventySurahs": ArticleFigure("Seventy sūrahs from his own mouth", note: "“By Allah, I learnt over seventy sūrahs direct from Allah’s Messenger”: Ibn Masʿūd (Ṣaḥīḥ al-Bukhārī 5000).", .share(FigureShare(parts: [
            .init("Heard from the Prophet \u{FDFA} himself", 70, "over 70 sūrahs", 2), .init("The rest of the 114", 44, "fewer than 44", 7),
        ]))),
        "ayahChecked": ArticleFigure("How a page was kept right", note: "A slip of the pen would be caught by the next person who read the page against what he knew by heart.", .cycle(FigureCycle(stages: [
            .init("waveform", "Recited", "By him \u{FDFA}, aloud", 2), .init("pencil.line", "Written", "As he dictated", 3), .init("text.insert", "Placed", "Where he said, in its sūrah", 1), .init("building.columns.fill", "Prayed", "Aloud, before all", 5), .init("moon.stars.fill", "Reviewed", "With Jibrīl, each Ramaḍān", 4),
        ], center: "One āyah", caption: "again and again"))),
        "surahsTogether": ArticleFigure("Sūrahs that stand together", note: "Each sūrah’s place in the copy, from 1 to 114. Scholars differ over who set the order of the sūrahs; all of them agree on the order itself.", .lives(FigureLives(from: 1, to: 114, ticks: [1, 20, 40, 60, 80, 100], rows: [
            .init("Five Ibn Masʿūd named in this order", 17, 21.9, 3, when: "17–21"), .init("Seven that open with Ḥā Mīm", 40, 46.9, 1, when: "40–46"), .init("Five of the seven that open by glorifying Him", 57, 64.9, 2, when: "between 57 and 64"), .init("The mufaṣṣal, to the end", 50, 114, 7, when: "50–114"),
        ], era: "", marks: [(96, "the first words revealed")]))),
        "printYears": ArticleFigure("From the first press to Madinah", note: "The first were printed in Europe by people who did not recite the Quran.", .years(FigureYears(moments: [
            .init(1538, "about 1538", "Venice", "Full of errors; one copy is known", 0), .init(1790, "late 1700s", "Muslims print their own", "Russia first, 1787; Iran and others later", 2), .init(1834, "1834", "Leipzig", "Its āyah numbers matched no Muslim count", 7), .init(1924, "1924", "Cairo", "The model for most copies since", 1), .init(1985, "1985", "Madinah", "604 pages, checked before every printing", 5),
        ], height: 250))),
        "partsOfTheText": ArticleFigure("One text, cut finer and finer", note: "Sūrahs and āyahs, in green, came with the revelation. The parts in grey were measured later by length, to help the reader; the pages are the Madinah muṣḥaf’s and the āyahs the Kufan count.", .stack(FigureStack(levels: [
            .init("Juzʾ", "One a day for a month", says: "30", paint: 7), .init("Ḥizb", "Two in each juzʾ", says: "60", paint: 7), .init("Sūrahs", says: "114", paint: 5), .init("Quarters", "Four in each ḥizb, most marked \u{06DE}", says: "240", paint: 7), .init("Pages", "Each ends at the end of an āyah", says: "604", paint: 7), .init("Āyahs", says: "6,236", paint: 5),
        ]))),
        "naskhAsk": ArticleFigure("Is it abrogation?", note: "It is known from the Prophet \u{FDFA}, from a Companion who saw which came last, from consensus, or from dates. It ended when revelation ended.", .ask(FigureAsk(questions: [
            .init("Is it a command or a ban?", "No", "Never lifted", "News and beliefs cannot turn false", paint: 7), .init("Can both texts be acted on?", "Yes", "Both remain", "Reconciling comes first", paint: 3, on: "No"), .init("Is it known which came later?", "No", "None is claimed", "Taste and changed times prove nothing", paint: 0),
        ], end: "Naskh, abrogation", endNote: "A later revelation lifts the earlier ruling"))),
        "heavierToLighter": ArticleFigure("From the heavier to the lighter", note: "Quran 8:65–66, and 2:240 with 2:234 in the view of most scholars. Not every change was lighter: the choice to fast or feed the poor became the duty to fast.", .sides(FigureSides(left: "At first", right: "Afterwards", rows: [
            .init("Enemies one must stand against", 10, "ten", 2, "two"), .init("A widow’s term", 12, "a year", 4.33, "4 months, 10 days"),
        ], leftPaint: 7, rightPaint: 5))),
        "olderThanHajjaj": ArticleFigure("Older than the rule of the man said to have changed it", note: "Carbon dates the parchment, not the ink. While he governed Iraq, Makkah, Madinah, Shām and Egypt had other governors, and copies and reciters of their own.", .lives(FigureLives(from: 560, to: 720, ticks: [580, 610, 670, 700], rows: [
            .init("Birmingham leaves", 568, 645, 5, when: "568–645"), .init("T\u{00FC}bingen copy", 649, 675, 5, when: "649–675"), .init("Al-Ḥajjāj governs Iraq", 694, 714, 0, when: "694–714"),
        ], era: "", marks: [(632, "the Prophet \u{FDFA} dies"), (645, "ʿUthmān’s copies")]))),
        "theoryTested": ArticleFigure("A theory, and the leaves that tested it", note: "These copies carry the text read today, more than a century before the theory needed it to be settled. Carbon and script give ranges, and the latest year of each is drawn.", .years(FigureYears(moments: [
            .init(632, "632 CE", "The Prophet \u{FDFA} dies", "", 1), .init(645, "about 645", "ʿUthmān’s copies are sent out", "", 1), .init(675, "by 675", "The T\u{00FC}bingen parchment", "About a quarter of the Quran", 5), .init(700, "by 700", "The Paris codex", "The work of five copyists", 5), .init(820, "about 820", "Where the theory put the final text", "John Wansbrough, 1977", 0),
        ], height: 210))),

        // MARK: The science of hadith
        "obeyMentions": ArticleFigure("Where the Quran says “obey”", note: "Āyahs with the verb of obeying Allah and His messengers. In sūrah 26 it is the call of the prophets before him: “Fear Allah and obey me.”", .mentions(FigureMentions("obey", 5))),
        "prayersCounted": ArticleFigure("How many prayers, from the Quran alone?", note: "As this page reports them. The Quran commands the prayer and names its times in general terms (11:114, 17:78, 2:238), and leaves the rest to the one it was sent to.", .bars(FigureBars(bars: [
            .init("Chakrālawī, Lahore, 1901", 5, "five", 7), .init("Another writer of his time", 2, "two, of two rakʿah each", 7), .init("Some Quran-only writers today", 3, "three", 7), .init("Khalifa’s followers", 5, "five, kept, they say, since Ibrāhīm", 7), .init("Parwez, Pakistan", 0, "no count: a social order", 7), .init("With the Sunnah", 5, "five, from Morocco to Indonesia", 5),
        ]))),
        "oneTeacherTwoTrusts": ArticleFigure("One teacher, two trusts", note: "A dotted line is a line with other teachers in it, each known by name. Whoever takes the left branch and throws away the right has to say why.", .kin(FigureKin(people: [
            .init("prophet", "The Prophet \u{FDFA}", row: 0, x: 0.5, paint: 2), .init("uthman", "ʿUthmān", row: 1, x: 0.5, of: ["prophet"]), .init("sulami", "Abū ʿAbd ar-Raḥmān as-Sulamī", row: 2, x: 0.5, of: ["uthman"], paint: 1, note: "taught the Quran in Kūfah"),
            .init("asim", "ʿĀṣim", row: 3, x: 0.24, of: ["sulami"]), .init("hafs", "Ḥafṣ", row: 4, x: 0.24, of: ["asim"]), .init("quran", "The Quran\nmost people recite", row: 5, x: 0.24, of: ["hafs"], paint: 5, far: true),
            .init("hadith", "Ṣaḥīḥ al-Bukhārī 5027", row: 4, x: 0.75, of: ["sulami"], paint: 5, note: "“The best among you\nare those who learn\nthe Quran and teach it”", far: true),
        ], rowHeight: 54))),
        "commandedAndShown": ArticleFigure("Commanded in one, shown in the other", note: "“Obey the Messenger,” says the Quran (4:59), and he \u{FDFA} said: “Pray as you have seen me praying” (Ṣaḥīḥ al-Bukhārī 631).", .grid(FigureGrid(columns: ["Quran", "Hadith"], rows: [
            .init("Pray", [true, true]), .init("How many rakʿah in each prayer", [false, true]), .init("Give zakāh", [true, true]), .init("From how much wealth it is due", [false, true]), .init("Make Ḥajj", [true, true]), .init("Seven rounds of the Kaʿbah", [false, true]),
        ]))),
        "gradeAsk": ArticleFigure("From a chain to a grade", note: "A ḥasan report has to pass the last question too. Other roads can raise a slight weakness to ḥasan, and a ḥasan to ṣaḥīḥ.", .ask(FigureAsk(questions: [
            .init("Did each hear it from the one before?", "No", "Weak", "There is a gap in the chain", paint: 7), .init("Is every narrator upright?", "No", "Weak, or worse", "A liar’s report is thrown out", paint: 0), .init("Is each one fully precise?", "No", "Ḥasan", "If he falls only a little short", paint: 2), .init("Is it odd, or flawed underneath?", "Yes", "Weak", "Stronger men say otherwise, or a slip is found", paint: 7, on: "No"),
        ], end: "Ṣaḥīḥ", endNote: "Taken as the Prophet’s word"))),
        "supportTree": ArticleFigure("Was ash-Shāfiʿī alone?", note: "Ibn Ḥajar’s example: when cloud hides the new moon, the count is completed, thirty days. Each road that was found makes the wording firmer.", .kin(FigureKin(people: [
            .init("prophet", "The Prophet \u{FDFA}", row: 0, x: 0.5, paint: 7), .init("ibnUmar", "Ibn ʿUmar", row: 1, x: 0.36, of: ["prophet"]), .init("abuHurayrah", "Abū Hurayrah", row: 1, x: 0.82, of: ["prophet"], paint: 4, note: "a witness"),
            .init("abdullah", "ʿAbdullāh ibn Dinar", row: 2, x: 0.25, of: ["ibnUmar"]), .init("nafi", "Nāfiʿ", row: 2, x: 0.68, of: ["ibnUmar"]), .init("malik", "Mālik", row: 3, x: 0.25, of: ["abdullah"]), .init("ubaydullah", "ʿUbaydullāh", row: 3, x: 0.68, of: ["nafi"], paint: 3, note: "partial"),
            .init("shafii", "Ash-Shāfiʿī", row: 4, x: 0.15, of: ["malik"], paint: 2, note: "the one in doubt"), .init("qanabi", "Al-Qaʿnabī", row: 4, x: 0.45, of: ["malik"], paint: 5, note: "full"),
        ], rowHeight: 54, legend: [("Full following: the same teacher", 5), ("Partial: the roads meet higher up", 3), ("A witness: another Companion", 4)]))),
        "twoQualities": ArticleFigure("Two qualities, and both are needed", note: "“I met one hundred in al-Madinah, each of whom were reliable,” said Abū az-Zinād, and hadith was still not taken from them (introduction to Ṣaḥīḥ Muslim, 30).", .overlap(FigureOverlap(left: .init("Upright only", ["A devout man", "Repeats what he hears unchecked", "Left, for his mistakes"], 3), both: ["Upright and precise", "Called thiqah", "His report is proof"], right: .init("Precise only", ["A sharp memory", "Not trusted to be truthful", "Left, for his character"], 2)))),
        "chainCuts": ArticleFigure("Where a chain can break", note: "The author of the book is on the right. A muʿallaq report may have lost more than one man there, and a mursal may hide more than the Companion.", .links(FigureLinks(heads: ["Prophet \u{FDFA}", "Companion", "Successor", "Teacher", "Author"], rows: [
            .init("Connected", "each heard it from the one before", "ooooo", 5), .init("Muʿallaq", "hung: cut at the author’s end", "oooxo", 7), .init("Munqaṭiʿ", "broken: one man missing", "ooxoo", 7), .init("Muʿḍal", "two or more missing in a row", "oxxoo", 7), .init("Mursal", "let go: no Companion is named", "oxooo", 7), .init("Mudallas", "a gap that is hidden, not told", "oo?oo", 7),
        ]))),
        "fromAsk": ArticleFigure("When he says only “from”", note: "Asked of a narrator already known to be trustworthy. The fourth question is where the two great imāms parted, and most later scholars took al-Bukhārī’s side.", .ask(FigureAsk(questions: [
            .init("Did he say “I heard” or “he told us”?", "Yes", "Connected", "", paint: 5, on: "No"), .init("Is he known for hiding his source?", "Yes", "Held back", "Until he says that he heard it", paint: 0, on: "No"), .init("Could the two have met?", "No", "Broken", "", paint: 0), .init("Is there proof that they did?", "No", "Muslim takes it", "Al-Bukhārī does not", paint: 2),
        ], end: "Connected", endNote: "“From him” is read as “I heard him”"))),
        "countAndGrade": ArticleFigure("How many carried it is not how sound it is", note: "Every row but the first is āḥād, a count and not a verdict. The hadith of intentions has one man at its narrowest, and it opens Ṣaḥīḥ al-Bukhārī.", .grid(FigureGrid(columns: ["Ṣaḥīḥ", "Ḥasan", "Weak"], rows: [
            .init("Mutawātir: by multitudes", [true, false, false]), .init("Mashhūr: by three or more", [true, true, true]), .init("ʿAzīz: by two", [true, true, true]), .init("Gharīb: by one", [true, true, true]),
        ]))),
        "envoysMap": ArticleFigure("One man, one message", note: "Each carried his message as one man, and what he brought was binding on those who heard it (Ṣaḥīḥ al-Bukhārī 7, 7264). The roads are drawn only from place to place.", .map(FigureMap(west: 33, east: 54, north: 35.5, south: 11.8, places: [
            .init("Madinah", 24.467, 39.611, .right, "Where each set out"), .init("Buṣrā", 32.52, 36.48, .right, "Diḥyah brought the letter for Heraclius here"), .init("Baḥrayn", 25.95, 49.65, .below, "The letter to Khosrau went to its ruler first"), .init("Ctesiphon", 33.09, 44.58, .right, "Khosrau read the letter and tore it up"),
        ], routes: [.init(points: [24.9, 39.4, 28.4, 36.9, 32.2, 36.4], paint: 1), .init(points: [23.9, 39.7, 21.2, 41, 17.5, 43.4], paint: 5), .init(points: [24.6, 40.2, 25.6, 44.5, 26, 49], paint: 3), .init(points: [26.4, 49.4, 29.8, 47.6, 32.7, 44.9], paint: 3)], regions: [.init(name: "Yemen", latitude: 15.2, longitude: 44.4, reach: 2.3, paint: 5, note: "Muʿādh, sent to teach it Islam")], scale: 500))),
        "whatIsWritten": ArticleFigure("What the angels are told to write", note: "Allah’s own words to them, in a hadith qudsī (Ṣaḥīḥ al-Bukhārī 7501).", .bars(FigureBars(bars: [
            .init("A good deed meant, and not done", 1, "one good deed", 5), .init("A good deed done", 10, "ten, and up to seven hundred", 5), .init("A bad deed left for Allah’s sake", 1, "one good deed", 5), .init("A bad deed done", 1, "one, as it is", 0),
        ]))),
        "prayerHalves": ArticleFigure("The prayer in two halves", note: "Al-Fātiḥah, as Allah answers it: “My servant has praised Me”, then “This is between Me and My servant” (Ṣaḥīḥ Muslim 395).", .overlap(FigureOverlap(left: .init("For Allah", ["Praise be to Allah", "The Most Merciful", "Master of the Day"], 2), both: ["You we worship", "You we ask for help"], right: .init("For His servant", ["Guide us to the straight path", "Of those You blessed", "Not of the astray"], 1)))),
        "khaybarDates": ArticleFigure("The dates that caught a forgery", note: "A paper said to free the people of Khaybar from the jizyah. Al-Khaṭīb al-Baghdādī laid it beside the years, and it fell apart.", .years(FigureYears(moments: [
            .init(5, "5 AH", "Saʿd ibn Muʿādh dies", "The paper has him as its witness", 0), .init(7, "7 AH", "Khaybar is taken", "The year the paper claims", 5), .init(8, "8 AH", "Muʿāwiyah becomes a Muslim", "The paper says that he wrote it", 0), .init(9, "9 AH", "The jizyah is revealed", "The paper had already lifted it", 0),
        ], height: 190))),
        "beforeYouShare": ArticleFigure("“The Prophet \u{FDFA} said …”: before you share it", note: "“Whoever tells a lie against me intentionally, then let him occupy his seat in Hell-fire” (Ṣaḥīḥ al-Bukhārī 110).", .ask(FigureAsk(questions: [
            .init("Does it name a book and a number?", "No", "Do not pass it on", "Look it up, or ask someone who knows", paint: 0), .init("Is the book al-Bukhārī’s or Muslim’s?", "Yes", "It is established", "Pass it on, with its source", paint: 5, on: "No"), .init("Has a known scholar graded it?", "No", "Leave it", "Until you find what they said", paint: 0), .init("Do they agree that it is sound?", "No", "Say so", "And do not call it his word for certain", paint: 2),
        ], end: "Pass it on, with its grade", endNote: "And the name of the one who gave it"))),
        "graderLives": ArticleFigure("The graders beside the text", note: "Four whose grades stand beside many hadith of the Sunan. They do not always agree.", .lives(FigureLives(from: 1885, to: 2025, ticks: [1900, 1930, 1960, 1990, 2020], rows: [
            .init("Aḥmad Shākir, Egypt", 1892, 1958, 2, when: "1892–1958"), .init("Al-Albānī, Shām", 1914, 1999, 1, when: "1914–1999"), .init("Shuʿayb al-Arnāʾūṭ, Shām", 1928, 2016, 3, when: "1928–2016"), .init("Zubayr ʿAlī Zaʾī, Pakistan", 1957, 2013, 4, when: "1957–2013"),
        ], era: ""))),
        "pivotTree": ArticleFigure("Where the roads of a hadith meet", note: "Drawn as an example. The sceptic says the man at the pivot made it up; the critics say this is what any teacher with many students looks like, and ask whether he was trustworthy.", .kin(FigureKin(people: [
            .init("prophet", "The Prophet \u{FDFA}", row: 0, x: 0.5), .init("companion", "A Companion", row: 1, x: 0.5, of: ["prophet"]), .init("successor", "A Successor", row: 2, x: 0.5, of: ["companion"]), .init("pivot", "The pivot", row: 3, x: 0.5, of: ["successor"], paint: 2, note: "madār, the “common link”"),
            .init("a", "A student\nin Makkah", row: 4.15, x: 0.14, of: ["pivot"], paint: 1), .init("b", "in Baṣrah", row: 4.15, x: 0.39, of: ["pivot"], paint: 1), .init("c", "in Kūfah", row: 4.15, x: 0.62, of: ["pivot"], paint: 1), .init("d", "in Egypt", row: 4.15, x: 0.86, of: ["pivot"], paint: 1),
        ], rowHeight: 50))),

        // MARK: Proving Islam
        "fairTest": ArticleFigure("A fair test, for both sides", .between(FigureBetween(rows: [
            .init("The standard", "Every coincidence counts", "Named first, the same for all", "Raised each time it is met"), .init("An objection", "Passed over", "Put at its strongest, then met", "Taken as the last word"), .init("An argument that fails", "Kept all the same", "Dropped, and said so", "Made to sink the whole case"),
        ], less: "Too easy", middle: "Fair", more: "Too hard"))),
        "firstCauseAsk": ArticleFigure("Five ways, and one that holds", note: "The choices behind “Were they created by nothing, or were they the creators of themselves?” (Quran 52:35). It says that what begins has a cause, not that everything has one.", .ask(FigureAsk(questions: [
            .init("Did it come from nothing?", "Then", "Nothing has no power", "There is nothing there to make it", paint: 7, on: "Or"), .init("Did it make itself?", "Then", "It was there before it was", "A contradiction, not a mystery", paint: 7, on: "Or"), .init("Is it a chain with no first link?", "Then", "All borrow, none lends", "Each link still needs another", paint: 7, on: "Or"), .init("Was it made by a made thing?", "Then", "What made that?", "The question moves back a step", paint: 7, on: "Or"),
        ], end: "By One who was never made", endNote: "“He is the First and the Last” (Quran 57:3)"))),
        "ownHouseFirst": ArticleFigure("He \u{FDFA} began with his own house", note: "At the Farewell Pilgrimage every blood claim and all the interest of the days before Islam were cancelled, and he named his own family’s first (Ṣaḥīḥ Muslim 1218).", .kin(FigureKin(people: [
            .init("muttalib", "ʿAbd al-Muṭṭalib", row: 0, x: 0.5), .init("harith", "Al-Ḥārith", row: 1, x: 0.17, of: ["muttalib"]), .init("abdullah", "ʿAbdullāh", row: 1, x: 0.5, of: ["muttalib"]), .init("abbas", "Al-ʿAbbās", row: 1, x: 0.83, of: ["muttalib"], paint: 2, note: "his uncle: the first\ninterest cancelled"),
            .init("rabiah", "Rabīʿah", row: 2, x: 0.17, of: ["harith"]), .init("prophet", "The Prophet \u{FDFA}", row: 2, x: 0.5, of: ["abdullah"], paint: 1), .init("child", "Rabīʿah’s son", row: 3, x: 0.2, of: ["rabiah"], paint: 0, note: "the first blood claim\ncancelled"),
        ], rowHeight: 60))),
        "justiceMentions": ArticleFigure("Where the Quran speaks of justice", note: "Āyahs where qisṭ or ʿadl mean justice. The same roots also give ransom, and setting up equals; those are not counted.", .mentions(FigureMentions("justice", 1))),
        "whichCameFirst": ArticleFigure("Which was written first?", note: "The writings that share a story with the Quran, by when each was put together. The dates of the Tanhuma and of the infancy gospel in Arabic are uncertain.", .lives(FigureLives(from: 150, to: 850, ticks: [200, 400, 600, 800], rows: [
            .init("The Mishnah", 190, 215, 3, when: "about 200 CE"), .init("The Babylonian Talmud", 300, 600, 3, when: "in the centuries before Islam", fades: true), .init("An infancy gospel in Syriac", 400, 600, 2, when: "5th or 6th century, perhaps", fades: true), .init("The Quran", 610, 632, 5, when: "610–632"), .init("Pirkei de-Rabbi Eliezer", 700, 800, 7, when: "8th century"),
        ], era: "CE"))),
        "theirStories": ArticleFigure("A story from the People of the Book", note: "“Do not believe the people of the Scripture or disbelieve them” (Ṣaḥīḥ al-Bukhārī 4485): that is said of the third kind.", .ask(FigureAsk(questions: [
            .init("Do the Quran and Sunnah confirm it?", "Yes", "It is true", "Whichever book it is found in", paint: 5, on: "No"), .init("Do they contradict it?", "Yes", "It is false", "", paint: 0, on: "No"),
        ], end: "It is left alone", endNote: "It may be told, and is not taken as religion", endPaint: 7))),
        "speechKinds": ArticleFigure("It fitted none of their kinds", note: "As al-Bāqillānī and the scholars of Arabic describe them. The Quran has rhythm and often rhymes, and keeps no metre.", .grid(FigureGrid(columns: ["Poetry", "Oracles", "Quran"], rows: [
            .init("Lines that rhyme", [true, true, true]), .init("One fixed metre", [true, false, false]), .init("One rhyme, start to end", [true, false, false]), .init("Always short and cryptic", [false, true, false]), .init("Long verses of law", [false, false, true]),
        ]))),
        "silenceAsk": ArticleFigure("When is silence an answer?", note: "The argument as the chapter gives it. It turns on all three together, and each of them is a matter of history.", .ask(FigureAsk(questions: [
            .init("Did they want to answer it?", "No", "It proves little", "But they fought him for twenty years", paint: 7), .init("Were they able to try?", "No", "It proves little", "But they were the masters of Arabic", paint: 7), .init("Would an answer have been kept?", "No", "We would not know", "But they kept their poets’ work", paint: 7),
        ], end: "Then the silence is evidence", endNote: "One sūrah would have ended it"))),
        "mistakesStood": ArticleFigure("How long each mistake was believed", note: "In round numbers, from the book to the answer that ended it. Ibn an-Nafīs had rejected Galen’s pores by 1242.", .bars(FigureBars(bars: [
            .init("Aristotle: heavier things fall faster", 1950, "close to 2,000 years", 7), .init("Galen: blood seeps through the heart’s wall", 1450, "about 1,450, to Harvey in 1628", 7), .init("Ptolemy: the Earth stands still", 1400, "some 1,400, to Copernicus", 7),
        ]))),
        "whatTheYearsHeld": ArticleFigure("What those years held", note: "Any of these could have left its mark on a book a man was writing. The dates of the boycott and the slander are approximate.", .years(FigureYears(moments: [
            .init(610, "610 CE", "The first words", "", 1), .init(616, "about 616", "The boycott in Makkah", "", 7), .init(619, "619", "Khadījah and Abū Ṭālib die", "", 7), .init(622, "622", "Driven from his city", "", 7), .init(624, "624", "Victory at Badr", "", 5), .init(625, "625", "Defeat at Uḥud", "", 0), .init(627, "about 627", "The slander of ʿĀʾishah", "A month with no word about it", 0), .init(632, "632", "He buries his son, then dies", "", 7),
        ], height: 300))),
        "likeMusa": ArticleFigure("“A prophet like unto Moses”", note: "Deuteronomy 18:18, as Muslim scholars read it. Christians read it of Jesus, and Jews, following Rashi, of the line of prophets in Israel.", .overlap(FigureOverlap(left: .init("Mūsā", ["Sent to Banī Isrāʾīl", "Brought the Tawrāh"], 3), both: ["A new law", "A people to lead", "An emigration", "The tyrant overthrown"], right: .init("Muḥammad \u{FDFA}", ["Sent to all people", "Brought the Quran"], 1)))),
        "oasesMap": ArticleFigure("The oases, and Makkah", note: "The sūrahs that tell most of the prophets’ stories came down in Makkah. The Jewish tribes of the Ḥijāz lived in Madinah and the oases north of it.", .map(FigureMap(west: 35.6, east: 43.4, north: 28.6, south: 20.6, places: [
            .init("Makkah", 21.4225, 39.826, .right, "Thirteen years of revelation before the Hijrah", mark: .kaabah), .init("Madinah", 24.467, 39.611, .right, "The first town with Jewish tribes that he lived in"), .init("Khaybar", 25.7, 39.29, .left), .init("Fadak", 25.99, 40.47, .right), .init("Wādī al-Qurā", 26.62, 37.92, .left), .init("Taymāʾ", 27.63, 38.54, .right),
        ], scale: 200))),
        "deathsForetold": ArticleFigure("Each as he \u{FDFA} said it would be", note: "“For upon you there are none but a Prophet, a Ṣiddīq and two martyrs,” he said to Uḥud, with the three men beside him (Ṣaḥīḥ al-Bukhārī 3699).", .years(FigureYears(moments: [
            .init(11, "11 AH", "Fāṭimah", "First of his household to follow him", 6), .init(13, "13", "Abū Bakr, the Ṣiddīq", "Of an illness", 1), .init(23, "23", "ʿUmar, a martyr", "Stabbed as he led the dawn prayer", 3), .init(35, "35", "ʿUthmān, a martyr", "Killed in his own house", 3), .init(37, "37", "ʿAmmār, by a rebel party", "At Ṣiffīn; believers stood on both sides", 4),
        ], height: 220))),
        "gospelsAndQuran": ArticleFigure("What the two tell of Jesus", note: "Each in its own words. The last thing they share is John 20:17 beside Quran 5:72.", .overlap(FigureOverlap(left: .init("The Gospels", ["Called the Son of God", "He died on the cross"], 3), both: ["The Messiah", "Born of a virgin mother", "The sick healed", "One God, his and theirs"], right: .init("The Quran", ["A servant and a messenger", "Not crucified, but raised", "He spoke in the cradle"], 1)))),
        "hisTwoKinds": ArticleFigure("He \u{FDFA} said which was which", note: "“I am a human being, so when I command you about a thing pertaining to religion, do accept it” (Ṣaḥīḥ Muslim 2362).", .split(FigureSplit(root: "What he said", rootNote: "And he told people where the line ran", branches: [
            .init("From Allah", "To be accepted", ["The Quran", "What he taught of the religion", "Protected from error"], 5), .init("His own opinion", "On a worldly craft", ["Pollinating the palms", "“I am a human being”"], 7),
        ]))),
        "greekAndQuran": ArticleFigure("What each one said", note: "The Greek views are those of Thales, Aristotle, Ptolemy and Galen. The claim is that the Quran did not carry their errors; how an āyah fits a later discovery is a reading.", .grid(FigureGrid(columns: ["The Greeks", "Quran"], rows: [
            .init("Living things come from water", [true, true]), .init("A child grows in stages", [true, true]), .init("Honey falls from the air", [true, false]), .init("Iron is born inside the earth", [true, false]), .init("The heavens never change", [true, false]),
        ]))),
        "sentAgain": ArticleFigure("One message, sent again and again", note: "The round ends with Muḥammad \u{FDFA}, because the last message is the one Allah guards Himself (Quran 15:9).", .cycle(FigureCycle(stages: [
            .init("envelope.fill", "A messenger", "In his people’s own tongue", 1), .init("heart.fill", "Some believe", "Others call him a liar", 5), .init("hourglass", "It is forgotten", "A portion of it is lost", 7), .init("scissors", "It is changed", "Words are moved from their places", 0),
        ], center: "Worship Allah alone", caption: "the same words"))),
        "countedLater": ArticleFigure("Heard first, counted later", note: "Style can show two voices, and one voice behind the whole Quran. It cannot name whose the voice is.", .years(FigureYears(moments: [
            .init(632, "632 CE", "The Quran is complete", "", 1), .init(1013, "1013", "Al-Bāqillānī dies", "He set the Prophet’s \u{FDFA} letters beside it, and judged by ear", 2), .init(2011, "2011–12", "Two studies count the words", "Sadeghi at Stanford, Sayoud in Algiers", 3),
        ], height: 170))),
        "twoScriptures": ArticleFigure("Two scriptures, by what their scholars say", note: "The Bible is described here as its own textual scholars describe it. None of ʿUthmān’s own copies has been proven to survive either.", .grid(FigureGrid(columns: ["Quran", "Bible"], rows: [
            .init("Known whole by heart, by many", [true, false]), .init("The same books for all its people", [true, false]), .init("In one language", [true, false]), .init("Very old copies to compare", [true, true]), .init("The first pages survive", [false, false]),
        ]))),
        "stillSearching": ArticleFigure("For the one still searching", note: "The Quran forbids compulsion (2:256), and asks no one to pretend.", .ask(FigureAsk(questions: [
            .init("Have you read the Quran itself?", "No", "Begin there", "In a translation you trust", paint: 2), .init("Does one objection stand in the way?", "Yes", "Take it at its strongest", "And follow it to its answer", paint: 3, on: "No"), .init("Have you asked Allah to guide you?", "No", "Ask Him", "In your own words", paint: 4), .init("Are you convinced?", "No", "Keep looking, honestly", "Doubt is not a reason to stop", paint: 7),
        ], end: "Do not delay", endNote: "Say the testimony you already believe"))),

        // MARK: The page itself
        "mushafPage": ArticleFigure("The marks on a page", note: "A page of the Madinah muṣḥaf in outline: its words are left to the muṣḥaf. The marks help the reader and are no part of the revelation.", .drawing(.mushafPage)),
    ]
}
#endif
