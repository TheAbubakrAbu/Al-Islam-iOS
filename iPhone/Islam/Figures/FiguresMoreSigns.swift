import SwiftUI

#if os(iOS)
// The prophecies and the prophets' miracles that had no figure: where each happened, the years between the word and
// its fulfilment, the routes and the counts. A sign that has not come has words only: no date, no place, no picture.
extension ArticleFigures {
    static let moreSigns: [String: ArticleFigure] = [
        // MARK: Foretold, and seen
        "thaqifMap": ArticleFigure("The two men of Thaqīf", note: "Al-Mukhtār is said to be the liar and al-Ḥajjāj the destroyer, as at-Tirmidhī notes; Asmāʾ told al-Ḥajjāj so to his face (Ṣaḥīḥ Muslim 2545).", .map(FigureMap(west: 34.6, east: 48.6, north: 34.6, south: 20, places: [
            .init("Aṭ-Ṭāʾif", 21.27, 40.42, .right, "The town of Thaqīf, where both men’s tribe lived"), .init("Makkah", 21.4225, 39.826, .above, "Taken by al-Ḥajjāj, 73 AH", mark: .kaabah), .init("Madinah", 24.467, 39.611, .left), .init("Kūfah", 32.03, 44.4, .right, "Seized by al-Mukhtār, 66 AH; he was killed the next year"), .init("Damascus", 33.51, 36.29, .right, "The caliph al-Ḥajjāj fought for"),
        ], regions: [.init(name: "Iraq", latitude: 30.6, longitude: 46.4, reach: 2, paint: 0, note: "Governed by al-Ḥajjāj for twenty years")], scale: 200))),
        "delayLives": ArticleFigure("The warning came first", note: "Told to Abū Dharr, who died four decades before al-Ḥajjāj governed and delayed the prayers (Ṣaḥīḥ Muslim 648a and 646b). Anas saw both ages.", .lives(FigureLives(from: 0, to: 100, ticks: [1, 25, 50, 75], rows: [
            .init("Abū Dharr, who was told", 1, 32, 1, when: "to 32 AH", fades: true), .init("Anas, who wept over it", 1, 93, 3, when: "to about 93 AH"), .init("Al-Ḥajjāj governs", 73, 95, 0, when: "73 to 95 AH"), .init("Al-Walīd is caliph", 86, 96, 7, when: "86 to 96 AH"),
        ], marks: [(11, "he \u{FDFA} dies")]))),
        "uwaisMap": ArticleFigure("The man he had never met", note: "Described to ʿUmar by his clan, the mark on his skin and his care for his mother, years before he came (Ṣaḥīḥ Muslim 2542c).", .map(FigureMap(west: 36.4, east: 50.2, north: 33.8, south: 12.6, places: [
            .init("Madinah", 24.467, 39.611, .left, "ʿUmar asks every company from Yemen: is Uways among you?"), .init("Kūfah", 32.03, 44.4, .right, "Where he chose to live, among the poor"),
        ], routes: [.init(points: [16.4, 44.9, 19.4, 42.6, 22, 41, 24.2, 39.9], paint: 1), .init(points: [24.8, 39.9, 28, 42.2, 31.7, 44.2], paint: 2)], regions: [.init(name: "Yemen", latitude: 15.3, longitude: 45.4, reach: 2.6, paint: 5, note: "Of Murād, then Qaran")], scale: 200))),
        "delegationsMap": ArticleFigure("Where the crowds came from", note: "9 AH, the Year of Delegations. The Arabs had been waiting to see who would hold Makkah (Ṣaḥīḥ al-Bukhārī 4302).", .map(FigureMap(west: 36, east: 60.4, north: 30.4, south: 12.2, places: [
            .init("Madinah", 24.467, 39.611, .left, "Tribe after tribe sent its men here"), .init("Makkah", 21.4225, 39.826, .below, "Opened, Ramaḍān 8 AH", mark: .kaabah),
        ], routes: [.init(points: [24.9, 43.4, 25, 41.6, 24.7, 40.2], paint: 1), .init(points: [16.6, 44.6, 19.6, 42.4, 22.4, 40.9, 24, 40], paint: 5), .init(points: [26.4, 47, 26.8, 45, 26.3, 42, 25.1, 40.2], paint: 3), .init(points: [23, 54.6, 23.4, 51, 23.6, 45, 24.2, 40.4], paint: 2)],
        regions: [.init(name: "Najd", latitude: 24.9, longitude: 45, reach: 2.2, paint: 1), .init(name: "Yemen", latitude: 15.2, longitude: 45.2, reach: 2.8, paint: 5), .init(name: "Baḥrayn", latitude: 25.7, longitude: 49.6, reach: 1.9, paint: 3, note: "The name then of the whole coast"), .init(name: "Oman", latitude: 22.6, longitude: 57.3, reach: 2.3, paint: 2)], scale: 500))),
        "khakhMap": ArticleFigure("The place he named", note: "He \u{FDFA} told three riders where the woman would be and what she carried (Ṣaḥīḥ al-Bukhārī 4274). The geographers put Rawḍat Khākh on the road south, a day or less from Madinah; its exact site is not agreed.", .map(FigureMap(west: 37.4, east: 41.6, north: 25.2, south: 21, places: [
            .init("Madinah", 24.467, 39.611, .right, "ʿAlī, az-Zubayr and al-Miqdād ride out"), .init("Rawḍat Khākh", 24.24, 39.47, .left, "She is there, the letter in her braid", mark: .unsure), .init("Makkah", 21.4225, 39.826, .right, "Where the letter was going", mark: .kaabah),
        ], routes: [.init(points: [24.12, 39.42, 23.2, 39.1, 22.3, 39.2, 21.6, 39.7], paint: 7, dashed: true)], scale: 100))),
        "attemptsMap": ArticleFigure("Where they tried to kill him", note: "None of them stopped him. He \u{FDFA} delivered the whole message and died in his own house, in an illness in which he still felt the poison of Khaybar (Quran 5:67, Ṣaḥīḥ al-Bukhārī 4428).", .map(FigureMap(west: 37.2, east: 42.8, north: 26.5, south: 20.9, places: [
            .init("Makkah", 21.4225, 39.826, .right, "The plot of Quraysh, on the eve of the Hijrah", mark: .kaabah), .init("Khaybar", 25.698, 39.29, .right, "Poisoned meat, 7 AH"), .init("Dhāt ar-Riqāʿ", 24.95, 40.9, .right, "His own sword drawn over him as he slept; the site is only roughly known", mark: .unsure), .init("Madinah", 24.467, 39.611, .left, "Where he died, 11 AH"),
        ], scale: 100))),
        "wealthMap": ArticleFigure("Where the wealth came from", note: "Baḥrayn’s tribute came in his lifetime, and the rest within twenty years of his death. “I am not afraid that you will become poor”, he \u{FDFA} had told them (Ṣaḥīḥ al-Bukhārī 6425).", .map(FigureMap(west: 28, east: 53, north: 36, south: 21, places: [
            .init("Madinah", 24.467, 39.611, .left, "Where it was shared out"), .init("Al-Madāʾin", 33.09, 44.58, .right, "The treasury of Persia, 16 AH"), .init("Damascus", 33.51, 36.29, .above, "The revenues of Syria, from 14 AH"), .init("Fusṭāṭ", 30.0, 31.23, .above, "The revenues of Egypt, from about 21 AH"),
        ], routes: [.init(points: [26.3, 47.2, 26, 44.6, 24.8, 40.2], paint: 2), .init(points: [32.6, 44.2, 29.6, 42.6, 25, 39.9], paint: 0), .init(points: [32.9, 36.4, 29, 37.4, 25, 39.3], paint: 3), .init(points: [29.8, 32, 28.6, 35.2, 24.9, 39], paint: 5)],
        regions: [.init(name: "Baḥrayn", latitude: 25.7, longitude: 49.9, reach: 1.9, paint: 2, note: "The first of it, brought by Abū ʿUbaydah")], scale: 200))),
        "nationsBefore": ArticleFigure("The nations before them, in his day", note: "One narration names the Jews and the Christians (Ṣaḥīḥ al-Bukhārī 7320), the other the Persians and the Byzantines (7319).", .map(FigureMap(west: 24, east: 62, north: 44, south: 14.5, places: [
            .init("Madinah", 24.467, 39.611, .right, "Where he said it"), .init("Khaybar", 25.698, 39.29, .left, "Jews lived here, and in Madinah"), .init("Najrān", 17.49, 44.13, .right, "The Christians of Najrān sent him a delegation"),
        ], regions: [.init(name: "Byzantines", latitude: 38.8, longitude: 32.4, reach: 6.4, paint: 3, note: "Christian, ruled from Constantinople"), .init(name: "Persians", latitude: 32.6, longitude: 53.6, reach: 6.6, paint: 2, note: "Ruled by the Chosroes")], scale: 500))),
        "meadowsMap": ArticleFigure("Green once, and green in places again", note: "The dotted line is a river’s bed, dry for thousands of years. Whether today’s fields are what he \u{FDFA} meant, the hadith does not say (Ṣaḥīḥ Muslim 157c).", .map(FigureMap(west: 34.4, east: 56.4, north: 32.2, south: 15.6, places: [
            .init("Makkah", 21.4225, 39.826, .right, mark: .kaabah), .init("Madinah", 24.467, 39.611, .right),
        ], routes: [.init(points: [25.7, 40.8, 25.9, 43.4, 27.4, 45.2, 29, 46.6, 30.2, 47.8], paint: 3, name: "A river’s bed, dry for thousands of years", dashed: true)], regions: [.init(name: "Old lakes", latitude: 19.6, longitude: 50, reach: 3, paint: 3, note: "The Empty Quarter: lake beds with the bones of hippopotamus and water buffalo"), .init(name: "Fields", latitude: 29.8, longitude: 39.6, reach: 2, paint: 5, note: "Green circles watered from deep underground, since the 1980s"), .init(name: "", latitude: 26.3, longitude: 43.9, reach: 1.5, paint: 5)], scale: 200))),
        "handholdLives": ArticleFigure("Holding on, through all of it", note: "“So you will remain as a Muslim till you die” (Ṣaḥīḥ al-Bukhārī 3813). He did, for more than thirty years after the Prophet’s \u{FDFA} death.", .lives(FigureLives(from: 0, to: 62, ticks: [1, 10, 20, 30, 40, 50], rows: [
            .init("ʿAbdullāh ibn Salām, a Muslim", 1, 43, 5, when: "1 to 43 AH"), .init("The apostasy wars", 11, 12.5, 0, when: "11 to 12 AH"), .init("The siege of ʿUthmān", 35, 36, 0, when: "35 AH"), .init("The Camel and Ṣiffīn", 36, 37.6, 0, when: "36 to 37 AH"), .init("Muʿāwiyah is caliph", 41, 60, 7, when: "from 41 AH"),
        ], marks: [(11, "he \u{FDFA} dies")]))),
        "uhudLives": ArticleFigure("The three who stood with him", note: "A Prophet, a Ṣiddīq and two martyrs (Ṣaḥīḥ al-Bukhārī 3699). The Ṣiddīq died of illness; the two were killed, twelve years apart.", .lives(FigureLives(from: 0, to: 40, ticks: [1, 10, 20, 30, 40], rows: [
            .init("Abū Bakr, the Ṣiddīq", 1, 13, 1, when: "to 13 AH, of illness", fades: true), .init("ʿUmar", 1, 23.9, 0, when: "to 23 AH, stabbed at prayer", fades: true), .init("ʿUthmān", 1, 35.9, 0, when: "to 35 AH, killed at home", fades: true),
        ], marks: [(11, "he \u{FDFA} dies")]))),
        "uthmanYears": ArticleFigure("Said long before it could be true", note: "“Do not take it off”, three times (Sunan Ibn Mājah 112). On the day of the siege he said: I will abide by what he had me promise (Jāmiʿ at-Tirmidhī 3711).", .years(FigureYears(moments: [
            .init(11, "by 11 AH", "ʿUthmān is told", "The Prophet \u{FDFA} himself still leads them", 1), .init(24, "24 AH", "ʿUthmān becomes caliph", "The shirt is put on him", 2), .init(35.9, "35 AH", "Rebels demand that he step down", "He refuses, and is killed still in office", 0),
        ], height: 150))),
        "charityYears": ArticleFigure("Two promises seen, and one waited for", note: "ʿAdī heard all three (Ṣaḥīḥ al-Bukhārī 3595). The last line is as the historians report it; many hold that it comes more fully near the end.", .years(FigureYears(moments: [
            .init(9, "about 9 AH", "ʿAdī ibn Ḥātim is told all three", "", 1), .init(16, "16 AH", "The treasure of Chosroes is opened", "He was among those who opened it", 2), .init(68, "about 68 AH", "ʿAdī dies", "Still saying the third would come", 7), .init(100, "99–101 AH", "A collector finds no one to take zakāh", "Under ʿUmar ibn ʿAbd al-ʿAzīz", 5),
        ]))),
        "whipsYears": ArticleFigure("Written down before it was seen", note: "He \u{FDFA} said he had not seen either kind (Ṣaḥīḥ Muslim 2128). In an-Nawawī’s day, he wrote, both were there.", .years(FigureYears(moments: [
            .init(11, "11 AH", "He \u{FDFA} dies", "He had seen neither kind", 1), .init(261, "261 AH", "Muslim ibn al-Ḥajjāj dies", "The hadith stands in his Ṣaḥīḥ", 3), .init(676, "676 AH", "An-Nawawī dies", "Both kinds had appeared, he wrote", 0),
        ], height: 200))),
        "salamSplit": ArticleFigure("The three answers", note: "Ṣaḥīḥ al-Bukhārī 3329. The fire is a sign still to come.", .split(FigureSplit(root: "Three questions", rootNote: "Which only a prophet could answer", branches: [
            .init("The first sign", "Of the Hour", ["A fire", "It gathers people from the east to the west"], 0), .init("The first meal", "In Paradise", ["The lobe of a fish’s liver"], 5), .init("The likeness", "Of a child", ["To the father’s side or the mother’s", "By whose water comes first"], 3),
        ]))),
        "quzmanGrid": ArticleFigure("What people see, and what is so", note: "The lesson he \u{FDFA} drew from the man who fought hardest (Ṣaḥīḥ al-Bukhārī 2898). No one on the field could see the second column.", .grid(FigureGrid(columns: ["Seems saved", "Is saved"], rows: [
            .init("He does good, and dies on it", [true, true]), .init("He does good before people, and ends as this man did", [true, false]), .init("People think him lost, and he is not", [false, true]),
        ]))),
        "jibrilGrid": ArticleFigure("Four questions, and the one he left", note: "“The answerer has no better knowledge than the questioner” (Ṣaḥīḥ al-Bukhārī 50). He \u{FDFA} gave its signs instead.", .grid(FigureGrid(columns: ["He answered", "Allah alone knows"], rows: [
            .init("What is faith?", [true, false]), .init("What is Islam?", [true, false]), .init("What is iḥsān?", [true, false]), .init("When is the Hour?", [false, true]),
        ]))),
        "sermonRing": ArticleFigure("From dawn until the sun set", note: "He \u{FDFA} came down only to lead the prayer (Ṣaḥīḥ Muslim 2892). The hours drawn are those of a spring day in Madinah.", .ring(FigureRing(kind: .day, parts: [
            .init("He leads the dawn prayer", FigureRing.hour(5.1), FigureRing.hour(5.6), 1), .init("On the pulpit until noon", FigureRing.hour(5.6), FigureRing.hour(12.4), 2, "What had been, and what would be"), .init("He leads the noon prayer", FigureRing.hour(12.4), FigureRing.hour(12.9), 3), .init("On the pulpit until Asr", FigureRing.hour(12.9), FigureRing.hour(15.8), 0), .init("He leads the Asr prayer", FigureRing.hour(15.8), FigureRing.hour(16.3), 5), .init("On the pulpit until sunset", FigureRing.hour(16.3), FigureRing.hour(18.5), 4),
        ], center: "One day"))),

        // MARK: The ummah after him
        "rulersMiddle": ArticleFigure("Between flattery and revolt", note: "Whoever approves their lies “is not of me” (Jāmiʿ at-Tirmidhī 614); and hear and obey, though your back is beaten (Ṣaḥīḥ Muslim 1847b).", .between(FigureBetween(rows: [
            .init("His lies and oppression", "Approved and helped", "Refused, and not helped", "Answered with arms"), .init("The body of the Muslims", "Left to his wrongs in silence", "Held to, with its leader", "Broken by bloodshed"),
        ], less: "At his door", middle: "As he taught", more: "Against him"))),
        "strangersRound": ArticleFigure("The shape of the saying", note: "“Islam initiated as something strange, and it would revert to being strange, so good tidings for the stranger” (Ṣaḥīḥ Muslim 145).", .cycle(FigureCycle(stages: [
            .init("leaf.fill", "Strange", "A handful in Makkah, hiding their prayer", 5), .init("arrow.right.circle.fill", "Driven out", "To Abyssinia, then to Madinah", 0), .init("house.fill", "At home", "All of Arabia, in his \u{FDFA} lifetime", 1), .init("leaf", "Strange again", "Held to by few, among their own people", 2),
        ], center: "Islam", caption: "as it began"))),
        "trustAsk": ArticleFigure("How a trust is lost", note: "“When the power or authority comes in the hands of unfit persons, then wait for the Hour” (Ṣaḥīḥ al-Bukhārī 59).", .ask(FigureAsk(questions: [
            .init("Is he fit for the post?", "No", "The trust is lost", "Authority in unfit hands"), .init("Was he chosen for that?", "No", "It is being lost", "Chosen for kin, loyalty or money", paint: 2),
        ], end: "The trust is kept", endNote: "Whatever its size, a small office or a state"))),
        "deceitOverlap": ArticleFigure("Two sayings of one decay", note: "Ṣaḥīḥ al-Bukhārī 59 and Sunan Ibn Mājah 4036.", .overlap(FigureOverlap(left: .init("When trust is lost", ["Posts go to the unfit", "Then wait for the Hour"], 2), both: ["Trust in the wrong hands", "The unfit over the people’s affairs"], right: .init("Years of deceit", ["The liar is believed", "The honest one is doubted"], 0)))),
        "onlyQuranGrid": ArticleFigure("What each source tells you", note: "“I have been given the Quran and something like it” (Sunan Abī Dāwūd 4604). The Quran itself says to obey the Messenger (4:80).", .grid(FigureGrid(columns: ["The Quran", "The Sunnah"], rows: [
            .init("Establish the prayer", [true, true]), .init("How many rakʿahs, and how", [false, true]), .init("Give zakāh", [true, true]), .init("How much of each kind of wealth", [false, true]), .init("Make the Ḥajj", [true, true]), .init("Donkey meat is unlawful", [false, true]),
        ]))),
        "masjidGrid": ArticleFigure("One masjid, under four leaders", note: "As Ibn ʿUmar described it (Ṣaḥīḥ al-Bukhārī 446). ʿUmar and ʿUthmān enlarged it; to build for Allah is a virtue, and what he foretold was the boasting.", .grid(FigureGrid(columns: ["Mud brick", "Palm leaves", "Stone", "Teak"], rows: [
            .init("His \u{FDFA} own", [true, true, false, false]), .init("Abū Bakr’s", [true, true, false, false]), .init("ʿUmar’s", [true, true, false, false]), .init("ʿUthmān’s", [false, false, true, true]),
        ]))),
        "wineAsk": ArticleFigure("The name changes nothing", note: "Bitʿ was made of honey and mizr of barley, and his answer was one for both (Ṣaḥīḥ al-Bukhārī 4343, Ṣaḥīḥ Muslim 2003b). What intoxicates in a large amount is forbidden in a small one (Sunan Abī Dāwūd 3681).", .ask(FigureAsk(questions: [
            .init("Does it intoxicate, even if much is needed?", "No", "It is not khamr", "Wine is known by what it does", paint: 5), .init("Does it go by another name?", "Yes", "It is still khamr", "Whatever it is made of, or sold as", paint: 0, on: "No"),
        ], end: "It is khamr, and forbidden", endNote: "Every intoxicant is khamr, however little", endPaint: 0))),
        "lawfulSplit": ArticleFigure("Doing it, and calling it lawful", note: "The verb in Ṣaḥīḥ al-Bukhārī 5590 means “they will consider lawful”.", .split(FigureSplit(root: "A thing he forbade", rootNote: "Sex outside marriage, silk for men, wine, instruments", branches: [
            .init("Doing it", "A sin", ["In every generation", "Needed no foretelling"], 2), .init("Calling it lawful", "What he foretold", ["The judgment itself changes", "By some of his own followers"], 0),
        ]))),
        "moneyGrid": ArticleFigure("The question that drops out", note: "“People will not bother to know from where they earned the money, by lawful means or unlawful means” (Ṣaḥīḥ al-Bukhārī 2083).", .grid(FigureGrid(columns: ["A believer asks", "In that time"], rows: [
            .init("How much does it bring in?", [true, true]), .init("Was it earned lawfully?", [true, false]),
        ]))),

        // MARK: Signs before the Hour
        "patienceMentions": ArticleFigure("Where the Quran speaks of patience", note: "Āyahs in each sūrah that say ṣabr. He \u{FDFA} taught that none should wish for death because of a hardship, but ask Allah for what is better (Ṣaḥīḥ al-Bukhārī 5671).", .mentions(FigureMentions("sabr", 1))),
        "killingReach": ArticleFigure("Not the enemy, but the man next door", note: "They took it to mean the fighting they knew. “You will kill one another”, he \u{FDFA} said (Sunan Ibn Mājah 3959).", .reach(FigureReach(rings: [
            .init("His own kin", "a relative", 0), .init("His cousin", "the son of his uncle", 0), .init("His neighbour", "who lives beside him", 2), .init("The enemy in battle", "what they first thought he meant", 7),
        ]))),
        "fiveTests": ArticleFigure("Five things he feared for them", note: "Sunan Ibn Mājah 4019, graded ḥasan by al-Albānī. It speaks of what befalls a society, not of anyone who falls ill.", .stack(FigureStack(shape: .wall, levels: [
            .init("Indecency done openly", "Diseases their forebears never knew", says: "1", paint: 0), .init("Cheating in weights and measures", "Famine, hardship and unjust rulers", says: "2", paint: 2), .init("Zakāh held back", "Rain held back", says: "3", paint: 3), .init("The covenant broken", "An enemy takes some of what they have", says: "4", paint: 4), .init("Ruling by other than the Book", "They fight one another", says: "5", paint: 7),
        ]))),
        "sixInOne": ArticleFigure("One sentence, six signs", note: "Ṣaḥīḥ al-Bukhārī 1036. He \u{FDFA} gave the list without a date for any of them.", .cycle(FigureCycle(stages: [
            .init("book.closed.fill", "Knowledge taken", "", 1), .init("waveform.path.ecg", "Earthquakes many", "", 0), .init("hourglass", "Time runs fast", "", 2), .init("cloud.bolt.fill", "Trials appear", "", 7), .init("bandage.fill", "Killing grows", "", 6), .init("banknote.fill", "Money overflows", "", 5),
        ], center: "Before the Hour", turns: false))),

        // MARK: Still to come: words only
        "dajjalDays": ArticleFigure("How long his forty days are", note: "Ṣaḥīḥ Muslim 2937a. The prayers of the long days are to be estimated, he \u{FDFA} said. Dajjāl has not come, and no one knows when he will.", .bars(FigureBars(bars: [
            .init("The first day", 354, "like a year", 0), .init("The second", 30, "like a month", 2), .init("The third", 7, "like a week", 3), .init("Each of the other thirty-seven", 1, "like our days", 7),
        ]))),
        "gogGrid": ArticleFigure("What is told of them, and what is not", note: "Quran 18:93–99 and 21:96; Ṣaḥīḥ al-Bukhārī 3346 and Ṣaḥīḥ Muslim 2937a. Their release has not come.", .grid(FigureGrid(columns: ["The Quran", "Sound hadith"], rows: [
            .init("Held behind a barrier", [true, true]), .init("Let out near the end", [true, true]), .init("Out after ʿĪsā kills Dajjāl", [false, true]), .init("They drink a lake dry", [false, true]), .init("Ended together, by Allah", [false, true]), .init("Where the barrier stands", [false, false]), .init("When they come", [false, false]),
        ]))),
        "mahdiOverlap": ArticleFigure("Two beliefs under one name", note: "He has not come, and no one knows when he will. The left is the reading of Ahl as-Sunnah, from hadith such as Sunan Abī Dāwūd 4282 and 4284.", .overlap(FigureOverlap(left: .init("Ahl as-Sunnah", ["A man like others, not in hiding", "Muḥammad ibn ʿAbdullāh"], 1), both: ["Of the line of Fāṭimah", "He fills the earth with justice"], right: .init("Twelver Shīʿah", ["The twelfth imām", "Born in the third century, and hidden since"], 4)))),
        "sunAsk": ArticleFigure("When faith no longer helps", note: "Quran 6:158 and Ṣaḥīḥ Muslim 157a; it has not happened, and no one knows when it will. For each of us the door also closes when the soul reaches the throat (Jāmiʿ at-Tirmidhī 3537).", .ask(FigureAsk(questions: [
            .init("Has the sun risen from the west?", "No", "The door is open", "Faith and repentance are accepted", paint: 5), .init("Did you believe before that day?", "No", "Belief gains nothing", "Everyone will believe then", paint: 0), .init("Had you repented of your sins before it?", "No", "Too late to repent", "Your faith remains, but not a new repentance", paint: 2),
        ], end: "Your faith and deeds stand", endNote: "Both from before that day"))),
        "tenGrid": ArticleFigure("The ten, and which the Quran speaks of", note: "All are in Ṣaḥīḥ Muslim 2901a, and none has come. The āyahs on ʿĪsā (43:61) and the sun (6:158) are explained so by hadith and the Companions; the smoke of 44:10 is read in two ways.", .grid(FigureGrid(columns: ["The Quran", "This hadith"], rows: [
            .init("The smoke", [true, true]), .init("The beast", [true, true]), .init("Gog and Magog", [true, true]), .init("The descent of ʿĪsā", [true, true]), .init("The sun from the west", [true, true]), .init("Dajjāl", [false, true]), .init("Three sinkings, and the fire", [false, true]),
        ]))),
        "beastsSplit": ArticleFigure("What cannot speak, speaking", note: "He \u{FDFA} said he believed it, and Abū Bakr and ʿUmar with him (Ṣaḥīḥ al-Bukhārī 3471). When the second list comes is not known (Jāmiʿ at-Tirmidhī 2181).", .split(FigureSplit(root: "Allah gives them speech", branches: [
            .init("Told of the past", "", ["A cow, to the man who rode it", "A wolf, to a shepherd"], 7), .init("Still to come", "", ["Beasts of prey", "The tip of a whip", "A sandal’s straps", "A man’s own thigh"], 4),
        ]))),
        "takbirGrid": ArticleFigure("The hadith beside 1453", note: "Muḥammad al-Fātiḥ took the city with cannon, after a siege. Some scholars count that a first conquest, and most Salafī scholars hold the one in Ṣaḥīḥ Muslim 2920a to be still to come.", .grid(FigureGrid(columns: ["The hadith", "1453"], rows: [
            .init("A city on land and sea", [true, true]), .init("Taken by the Muslims", [true, true]), .init("By takbīr, with no weapon", [true, false]), .init("By seventy thousand of Bani Isḥāq", [true, false]), .init("A cry that Dajjāl is out", [true, false]),
        ]))),
        "kaabahYears": ArticleFigure("Attacked before, and restored each time", note: "The demolition the hadith tells of is not on this line: it has not come, and it has no date.", .years(FigureYears(moments: [
            .init(570, "about 570", "An army with an elephant is destroyed", "Sūrah al-Fīl, 105", 1), .init(683, "683, 64 AH", "Burned during a siege, then rebuilt", "", 0), .init(930, "930, 317 AH", "The Qarmatians take the Black Stone", "", 0), .init(951, "951, 339 AH", "The Stone is brought back", "", 5), .init(1630, "1630", "Rebuilt after a flood", "", 3),
        ]))),
        "twoRulersGrid": ArticleFigure("What is told of the two men", note: "Ṣaḥīḥ al-Bukhārī 7117; Ṣaḥīḥ Muslim 2911 and Jāmiʿ at-Tirmidhī 2228. Neither has come, and Ibn Ḥajar did not join the two.", .grid(FigureGrid(columns: ["Qaḥṭān’s man", "Al-Jahjāh"], rows: [
            .init("His name", [false, true]), .init("His people", [true, true]), .init("That people will obey him", [true, true]), .init("Whether he is just", [false, false]), .init("Where", [false, false]), .init("When", [false, false]),
        ]))),
        "hourMentions": ArticleFigure("Where the Quran speaks of the Hour", note: "Āyahs in each sūrah that say as-Sāʿah of the Last Day. Not one of them gives its time: “Its knowledge is only with my Lord” (7:187).", .mentions(FigureMentions("hour", 0))),

        // MARK: His miracles
        "skinsDots": ArticleFigure("Two water-skins, forty thirsty men", note: "They filled every vessel they had besides, and hers looked fuller than before (Ṣaḥīḥ al-Bukhārī 3571 and 344).", .dots(FigureDots(groups: [.init("The woman’s water-skins", 2, 3), .init("Men who drank their fill", 40, 1)], across: 20, apart: true))),
        "jibrilSplit": ArticleFigure("How Jibrīl came to him", note: "Ṣaḥīḥ Muslim 177a and 177d. In his true form he filled the sky from edge to edge.", .split(FigureSplit(root: "Jibrīl", rootNote: "Over twenty-three years", branches: [
            .init("Unseen", "Most often", ["The words came down on his heart"], 7), .init("As a man", "At times", ["The Companions saw him so"], 3), .init("As created", "Twice", ["On the highest horizon (53:7)", "At the Lote Tree (53:14)"], 5),
        ]))),
        "jabirKin": ArticleFigure("Whom Jābir had to carry", note: "Why he had married a woman who could care for them, and why he had one camel and many debts (Ṣaḥīḥ al-Bukhārī 2097 and 4053). Other narrations give the number of sisters differently.", .kin(FigureKin(people: [
            .init("father", "ʿAbdullāh ibn ʿAmr", row: 0, x: 0.5, paint: 7, note: "killed at Uḥud, in debt"), .init("wife", "His wife", row: 1, x: 0.15, paint: 6, note: "married before"), .init("jabir", "Jābir", row: 1, x: 0.44, of: ["father"], paint: 1, note: "newly married"), .init("sisters", "Six sisters", row: 1, x: 0.8, of: ["father"], paint: 2, note: "left in his care"),
        ], couples: [("wife", "jabir")], rowHeight: 78))),
        "bowlRound": ArticleFigure("The bowl that kept coming back", note: "Until the last of them had drunk; then Abū Hurayrah, and the Prophet \u{FDFA} after everyone (Ṣaḥīḥ al-Bukhārī 6452).", .cycle(FigureCycle(stages: [
            .init("hands.sparkles.fill", "Handed on", "Abū Hurayrah gives it to one man", 2), .init("drop.fill", "He drinks his fill", "Nothing is measured out", 3), .init("arrow.uturn.left", "Handed back", "And it goes to the next man", 1),
        ], center: "One bowl", caption: "of milk"))),
        "knewHim": ArticleFigure("What had no speech, and knew him", note: "Ṣaḥīḥ Muslim 2277 and 3006; Ṣaḥīḥ al-Bukhārī 3584 and 3579. The stone and the trees rest on one witness each, and the others on many.", .grid(FigureGrid(columns: ["Heard", "Sīn", "By many"], rows: [
            .init("The stone in Makkah", [true, false, false]), .init("The two trees", [false, true, false]), .init("The palm trunk", [true, false, true]), .init("The food as they ate", [true, false, true]),
        ]))),
        "talhahKin": ArticleFigure("What came of one night", note: "Ṣaḥīḥ al-Bukhārī 1301. The commentators say the nine were ʿAbdullāh’s sons, and one of them, Isḥāq, narrates the story.", .kin(FigureKin(people: [
            .init("malik", "Mālik", row: 0, x: 0.12, paint: 7, note: "first husband"), .init("umm", "Umm Sulaym", row: 0, x: 0.42, paint: 6), .init("talhah", "Abū Ṭalḥah", row: 0, x: 0.8, paint: 3),
            .init("anas", "Anas", row: 1, x: 0.16, of: ["malik", "umm"], paint: 1, note: "who tells it"), .init("boy", "A son", row: 1, x: 0.5, of: ["umm", "talhah"], paint: 7, note: "died that day"), .init("abdullah", "ʿAbdullāh", row: 1, x: 0.84, of: ["umm", "talhah"], paint: 5, note: "of that night"),
            .init("nine", "Nine sons", row: 2, x: 0.84, of: ["abdullah"], paint: 5, note: "all learned the Quran"),
        ], couples: [("malik", "umm"), ("umm", "talhah")], rowHeight: 76))),
        "sihrMiddle": ArticleFigure("Neither denied nor feared too far", note: "What al-Bukhārī (5763) and Muslim (2189a) report, as the scholars of Ahl as-Sunnah read it.", .between(FigureBetween(rows: [
            .init("The report", "Rejected, though both have it", "Affirmed as they report it", "Stretched beyond its words"), .init("What the spell reached", "Nothing at all", "His body, like an illness", "The revelation"),
        ], less: "Denied", middle: "As it is", more: "Overdone"))),
        "soonAndLong": ArticleFigure("How soon, and how long", note: "Six of his \u{FDFA} prayers, each as its narrator tells it.", .grid(FigureGrid(columns: ["Same day", "In a few years", "For a lifetime"], rows: [
            .init("Rain, from a clear sky", [true, false, false]), .init("Abū Hurayrah’s mother", [true, false, false]), .init("The tribe of Daws", [false, true, false]), .init("Jarīr, firm on his horse", [false, false, true]), .init("ʿUrwah’s trade", [false, false, true]), .init("Saʿd’s own prayers", [false, false, true]),
        ]))),
        "famineRound": ArticleFigure("Round, and back again", note: "“But truly you will return” (44:15). Ibn Masʿūd read the seizure of 44:16 as Badr (Ṣaḥīḥ al-Bukhārī 4821); many scholars hold the smoke of this sūrah is still to come.", .cycle(FigureCycle(stages: [
            .init("hand.raised.slash.fill", "They refuse him", "He prays for lean years like Yūsuf’s", 0), .init("sun.max.fill", "Famine", "They ate hides and bones", 2), .init("hands.sparkles.fill", "They ask him", "Abū Sufyān comes for help", 3), .init("cloud.rain.fill", "Rain", "He prays, and it falls on them", 1),
        ], center: "Quraysh", caption: "then back to their ways"))),
        "chestYears": ArticleFigure("The mark he carried for life", note: "Years of his age. The biographers put the first opening at about four; the year of the ascent is differed over (Ṣaḥīḥ Muslim 162c, Ṣaḥīḥ al-Bukhārī 349).", .years(FigureYears(moments: [
            .init(4, "about 4", "The boys see it, and run to his nurse", "", 1), .init(40, "40", "The first revelation", "", 7), .init(51, "about 51", "Opened again, on the night of the ascent", "", 4), .init(53, "53", "The Hijrah: Anas begins to serve him", "He sees the marks on his chest", 2), .init(63, "63", "He \u{FDFA} dies", "", 7),
        ]))),
        "fearPlans": ArticleFigure("Praying with an enemy near", note: "The fear prayer of that day: two rakʿahs with each half, so four for the imām and two for them (Ṣaḥīḥ Muslim 843a). Other ways of it are sound too.", .plans(FigurePlans(plans: [
            .init("First two rakʿahs", "One half prays; the other stands guard", FigurePlans.row(3, 0.5, 1, x: 0.36) + FigurePlans.row(3, 0.7, 1, x: 0.36) + [.init(0.84, 0.3, 4), .init(0.84, 0.46, 4), .init(0.84, 0.62, 4), .init(0.84, 0.78, 4)]),
            .init("The next two", "They change places; the imām prays on", FigurePlans.row(3, 0.5, 4, x: 0.36) + FigurePlans.row(3, 0.7, 4, x: 0.36) + [.init(0.84, 0.3, 1), .init(0.84, 0.46, 1), .init(0.84, 0.62, 1), .init(0.84, 0.78, 1)]),
        ], legend: [("The first half", 1), ("The second half", 4)]))),
        "alaqShare": ArticleFigure("One sūrah: its beginning and its end", note: "Sūrah al-ʿAlaq, 19 āyahs. The narrator says he does not know if the link of 96:6–19 to Abū Jahl is Abū Hurayrah’s own (Ṣaḥīḥ Muslim 2797).", .share(FigureShare(parts: [
            .init("The first revelation, in Ḥirāʾ", 5, "āyahs 1 to 5", 2), .init("Later: the one who forbids a servant to pray", 14, "āyahs 6 to 19", 0),
        ]))),
        "usaydRound": ArticleFigure("Each time he read", note: "“Something like a canopy”, with what seemed to be lamps in it (Ṣaḥīḥ Muslim 796, Ṣaḥīḥ al-Bukhārī 5018). It was the angels, he \u{FDFA} said.", .cycle(FigureCycle(stages: [
            .init("book.fill", "He recites", "Sūrah al-Baqarah, in his yard at night", 1), .init("exclamationmark.triangle.fill", "The horse shies", "Tied close beside his son", 2), .init("pause.fill", "He stops", "", 7), .init("moon.stars.fill", "It is calm", "So he begins again", 3),
        ], center: "Three times"))),
        "lastedLives": ArticleFigure("Answers that lasted a lifetime", note: "From the day of each sign, as near as it is known, to the year it ended or its narrator died. Jāmiʿ at-Tirmidhī 3839; Ṣaḥīḥ al-Bukhārī 4206 and 4357.", .lives(FigureLives(from: 0, to: 80, ticks: [1, 20, 40, 60, 80], rows: [
            .init("Abū Hurayrah’s bag of dates", 7, 35, 2, when: "to 35 AH", fades: true), .init("Jarīr, who never fell again", 10, 51, 1, when: "about 10 to 51 AH"), .init("Salamah’s leg, with no pain", 7, 74, 5, when: "7 to about 74 AH"),
        ], marks: [(11, "he \u{FDFA} dies")]))),
        "sadSplit": ArticleFigure("Three things asked, three things seen", note: "Saʿd asked it only if the man was lying and showing off (Ṣaḥīḥ al-Bukhārī 755).", .split(FigureSplit(root: "If he is lying", rootNote: "Saʿd’s prayer in the masjid at Kūfah", branches: [
            .init("A long life", "", ["His brows hung over his eyes"], 7), .init("Poverty", "", ["Poor in his old age"], 2), .init("Trials", "", ["Sinning in the streets as an old man"], 0),
        ]))),
        "salMap": ArticleFigure("The hill the cloud came over", note: "The dotted line is the cloud’s way: it rose behind Salʿ, and no house hid it from them. Rain fell for a week, and Qanāh ran for a month (Ṣaḥīḥ al-Bukhārī 1013 and 933).", .map(FigureMap(west: 39.578, east: 39.646, north: 24.521, south: 24.458, places: [
            .init("The masjid", 24.4675, 39.6112, .below, "He asked for rain from the pulpit"), .init("Salʿ", 24.474, 39.6005, .left, "The cloud rose from behind this hill", mark: .peak), .init("Uḥud", 24.514, 39.615, .above, mark: .peak),
        ], routes: [.init(points: [24.488, 39.646, 24.494, 39.63, 24.497, 39.615, 24.4945, 39.6, 24.497, 39.582], paint: 3, name: "The valley of Qanāh"), .init(points: [24.4845, 39.59, 24.4803, 39.5995, 24.475, 39.6065, 24.4695, 39.6105], paint: 7, name: "The cloud", dashed: true)], regions: [.init(name: "Qanāh", latitude: 24.4905, longitude: 39.626, reach: 0.004, paint: 3, note: "A dry valley that ran for a month")], isLocal: true, scale: 1))),
        "gravesBands": ArticleFigure("Three graves, each deeper", note: "Each morning he lay on the surface, and on the third they knew it was not the work of men (Ṣaḥīḥ al-Bukhārī 3617).", .bands(FigureBands(levels: ["The surface", "A grave", "Deeper", "As deep as they could"], columns: [
            .init("First", [.init(0, 1, 7)]), .init("Second", [.init(0, 2, 2)]), .init("Third", [.init(0, 3, 0)]),
        ]))),
        "beastsKept": ArticleFigure("Two animals in someone’s keeping", note: "Sunan Abī Dāwūd 2549; Ṣaḥīḥ al-Bukhārī 3482 and Ṣaḥīḥ Muslim 2242a.", .overlap(FigureOverlap(left: .init("The camel", ["Loaded past its strength", "It wept, and complained"], 2), both: ["Left hungry", "Its keeper answers for it"], right: .init("The cat", ["Shut in until it died", "A woman was punished for it"], 0)))),
        "dawsMap": ArticleFigure("The tribe that came", note: "“O Allah! Give guidance to the people of Daws” (Ṣaḥīḥ al-Bukhārī 2937). They came in the days of Khaybar, 7 AH.", .map(FigureMap(west: 37, east: 44, north: 26.6, south: 18.9, places: [
            .init("Madinah", 24.467, 39.611, .right, "Households of Daws arrive as Muslims"), .init("Khaybar", 25.698, 39.29, .right, "Where Abū Hurayrah found the Prophet \u{FDFA}", mark: .battle), .init("Makkah", 21.4225, 39.826, .left, mark: .kaabah),
        ], routes: [.init(points: [20.4, 41.1, 21.9, 40.5, 23.2, 40.3, 24.25, 39.75], paint: 5), .init(points: [24.65, 39.45, 25.1, 39.2, 25.5, 39.2], paint: 5)], regions: [.init(name: "Daws", latitude: 20.05, longitude: 41.4, reach: 0.95, paint: 2, note: "In the mountains south of aṭ-Ṭāʾif")], scale: 100))),
        "umarOverlap": ArticleFigure("Two men named in one prayer", note: "Jāmiʿ at-Tirmidhī 3681. “We have been powerful since ʿUmar embraced Islam”, said Ibn Masʿūd (Ṣaḥīḥ al-Bukhārī 3863).", .overlap(FigureOverlap(left: .init("Abū Jahl", ["An enemy to the end", "Killed at Badr, 2 AH"], 0), both: ["Strong men of Quraysh", "Hard on the believers"], right: .init("ʿUmar", ["Became a Muslim", "The second caliph"], 5)))),
        "tasbihReach": ArticleFigure("What glorifies Allah", note: "“There is not a thing except that it exalts Allah by His praise, but you do not understand their way of exalting” (Quran 17:44).", .reach(FigureReach(rings: [
            .init("The meal they ate", "heard, in his company", 2), .init("The earth", "and whatever is in it", 5), .init("The seven heavens", "and whatever is in them", 3),
        ]))),
        "lightsSplit": ArticleFigure("One light, then two", note: "Ṣaḥīḥ al-Bukhārī 3639 and 3805, on a night with no moon. Each man’s light went with him to his door.", .split(FigureSplit(root: "From the Prophet’s \u{FDFA} door", rootNote: "Two men on one road, lit before them", branches: [
            .init("Usayd ibn Ḥuḍayr", "Turns for home", ["His own light goes with him"], 2), .init("ʿAbbād ibn Bishr", "Turns for home", ["His own light goes with him"], 2),
        ]))),
        "urwahRound": ArticleFigure("The dinar that came back", note: "Then he \u{FDFA} prayed for his trade, and ʿUrwah would have profited had he bought dust (Ṣaḥīḥ al-Bukhārī 3642).", .cycle(FigureCycle(stages: [
            .init("circle.circle.fill", "One dinar", "To buy one sheep", 2), .init("2.circle.fill", "Two sheep", "Bought with it", 1), .init("arrow.left.arrow.right", "One is sold", "For a dinar", 3), .init("checkmark.circle.fill", "Home with both", "A sheep, and the dinar", 5),
        ], center: "One errand"))),
        "rowsPlans": ArticleFigure("What he straightened behind him", note: "“Straighten your rows for I see you from behind my back.” Each man then set his shoulder to his neighbour’s, and his foot to his foot (Ṣaḥīḥ al-Bukhārī 725).", .plans(FigurePlans(plans: [
            .init("Not straight", "Gaps, and one ahead of another", [.init(0.14, 0.5, 0), .init(0.27, 0.56, 0), .init(0.48, 0.48, 0), .init(0.62, 0.57, 0), .init(0.86, 0.51, 0), .init(0.2, 0.76, 0), .init(0.42, 0.82, 0), .init(0.56, 0.74, 0), .init(0.8, 0.81, 0)]),
            .init("Straight", "Shoulder to shoulder, no gap", FigurePlans.row(6, 0.52, 5) + FigurePlans.row(6, 0.76, 5)),
        ]))),
        "rightHandAsk": ArticleFigure("“I cannot”: was it so?", note: "It was pride that kept him, said the one who saw it (Ṣaḥīḥ Muslim 2021). Ibn Bāz and Ibn ʿUthaymīn held the right hand to be obligatory for anyone able.", .ask(FigureAsk(questions: [
            .init("Can you use your right hand?", "No", "Then the left", "For one who truly cannot", paint: 3), .init("Is it pride that stops you?", "Yes", "This man’s answer", "His hand never reached his mouth again", paint: 0, on: "No"),
        ], end: "Eat with the right hand"))),

        // MARK: The prophets before him
        "fiveRaised": ArticleFigure("Five times in one sūrah, the dead live", note: "Sūrah al-Baqarah. Ibn Kathīr counts these five at 2:73. The gaps are true to the āyahs between them.", .years(FigureYears(moments: [
            .init(56, "2:56", "Those of Mūsā’s people struck dead", "Raised, that they might be grateful", 7), .init(73, "2:73", "The slain man", "Struck with a part of the cow", 2), .init(243, "2:243", "Thousands who fled their homes", "“Die”, and then He gave them life", 7), .init(259, "2:259", "A man dead for a hundred years", "And his donkey, before his eyes", 3), .init(260, "2:260", "The four birds of Ibrāhīm", "They came to him in haste", 5),
        ], height: 230))),
        "tableReasons": ArticleFigure("Why the disciples asked", note: "Their own four reasons (Quran 5:113), after ʿĪsā told them to fear Allah.", .cycle(FigureCycle(stages: [
            .init("fork.knife", "To eat from it", "", 2), .init("heart.fill", "Hearts at rest", "", 6), .init("checkmark.seal.fill", "He spoke the truth", "", 5), .init("eye.fill", "To be its witnesses", "", 3),
        ], center: "The table", caption: "from heaven", turns: false))),
        "dawudRing": ArticleFigure("When the mountains answered him", note: "“Exalting in the late afternoon and after sunrise” (Quran 38:18–19), and the birds with him. The hours are drawn for a day of equal length.", .ring(FigureRing(kind: .day, parts: [
            .init("After sunrise", FigureRing.hour(6.2), FigureRing.hour(8.5), 2, "The mountains and the birds with him"), .init("Late afternoon", FigureRing.hour(15.5), FigureRing.hour(18), 0, "And again, before the sun went down"),
        ], center: "Twice a day", caption: "with Dāwūd"))),
        "fortyNights": ArticleFigure("Thirty nights, and ten more", note: "“So the term of his Lord was completed as forty nights” (Quran 7:142).", .dots(FigureDots(groups: [.init("The nights first appointed", 30, 3), .init("The ten that completed them", 10, 2)], across: 10))),

        // MARK: In the earlier scriptures
        "brethrenKin": ArticleFigure("Who are Israel’s brethren?", note: "The Torah calls the children of Esau “your brethren” (Deuteronomy 2:4). No prophet came from them after Mūsā, the scholars answer, and that leaves the children of Ismāʿīl.", .kin(FigureKin(people: [
            .init("ibrahim", "Ibrāhīm", row: 0, x: 0.5, paint: 0), .init("ismail", "Ismāʿīl", row: 1, x: 0.18, of: ["ibrahim"], paint: 1), .init("ishaq", "Isḥāq", row: 1, x: 0.7, of: ["ibrahim"], paint: 3),
            .init("yaqub", "Yaʿqūb", row: 2, x: 0.52, of: ["ishaq"], paint: 3, note: "Israel"), .init("esau", "Esau", row: 2, x: 0.86, of: ["ishaq"], paint: 7, note: "Edom"),
            .init("arabs", "The Arabs", row: 2, x: 0.18, of: ["ismail"], paint: 1, far: true), .init("musa", "Mūsā", row: 3, x: 0.52, of: ["yaqub"], paint: 3, note: "a law from God", far: true), .init("last", "Muḥammad \u{FDFA}", row: 3, x: 0.18, of: ["arabs"], paint: 1, note: "a law from God", far: true),
        ], rowHeight: 74))),
        "kingdomLives": ArticleFigure("The four metals, in years", note: "The traditional Christian count; most modern scholars make the four Babylon, Media, Persia and Greece. The dates are the historians’; Daniel gives none.", .lives(FigureLives(from: -650, to: 900, ticks: [-500, 1, 500], rows: [
            .init("Gold: Babylon", -626, -539, 2, when: "626–539 BCE"), .init("Silver: Medes and Persians", -539, -331, 7, when: "539–331 BCE"), .init("Brass: Greece", -331, -30, 0, when: "331–30 BCE"), .init("Iron: Rome, over the Holy Land", -63, 638, 3, when: "63 BCE to 638"), .init("Islam, from Iraq to Egypt", 638, 900, 5, when: "from about 638"),
        ], era: "CE"))),
        "comforterOverlap": ArticleFigure("What both readers find in John", note: "John 14 to 16, as each side reads it. The reading on the right is Ibn Taymiyyah’s and Ibn al-Qayyim’s.", .overlap(FigureOverlap(left: .init("Christians", ["The Holy Spirit (14:26)", "Came at Pentecost (Acts 2)"], 3), both: ["Comes once ʿĪsā has gone", "Says only what he hears", "Testifies of ʿĪsā"], right: .init("Muslims", ["A man, seen and heard", "Named Aḥmad (61:6)"], 1)))),
        "readOverlap": ArticleFigure("Two scenes, side by side", note: "Isaiah 29:11–12 and Ṣaḥīḥ al-Bukhārī 3. A modern reading: in its setting the verse is a parable of a vision no one understood.", .overlap(FigureOverlap(left: .init("Isaiah 29", ["A book in the hand", "A people who will not see"], 3), both: ["Told to read", "One who is not learned", "He says that he cannot"], right: .init("The cave of Ḥirāʾ", ["An angel, and no book", "Three times", "Then 96:1–5"], 1)))),
        "readingAges": ArticleFigure("How old is each reading?", note: "Dates of the writers. An old reading is not a proof, and a new one is not an error, but a reader should know which is which.", .years(FigureYears(moments: [
            .init(632, "632", "The Prophet \u{FDFA} dies", "", 7), .init(1058, "1058", "Al-Māwardī dies", "He quotes Psalm 72 and the two riders", 1), .init(1328, "1328", "Ibn Taymiyyah dies", "Daniel’s stone, the barren one, the Comforter", 1), .init(1864, "1864", "Al-Kayrānawī writes Iẓhār al-Ḥaqq", "“Those which are not a people”", 2), .init(1980, "Last century", "Isaiah 28, read of the Quran", "Jamal Badawi and others", 0),
        ], height: 260))),
        "onePrayerMoment": ArticleFigure("One moment, five prayers", note: "A quarter of an hour after noon in Makkah, on a day of equal light and dark. His \u{FDFA} name is in the call to every one of them.", .map(FigureMap(west: -92, east: 166, north: 62, south: -44, places: [
            .init("New York: Fajr", 40.7, -74, .below, "Dawn is breaking", atlas: ""), .init("Makkah: Dhuhr", 21.4225, 39.826, .above, "The sun has just passed its height", mark: .kaabah, atlas: "Makkah"), .init("Jakarta: Asr", -6.2, 106.8, .left, "The afternoon", atlas: ""), .init("Tokyo: Maghrib", 35.7, 139.7, .above, "The sun has set", atlas: ""), .init("Sydney: Isha", -33.9, 151.2, .left, "The twilight has gone", atlas: ""),
        ], scale: 5000))),
        "weakReadings": ArticleFigure("Two weak readings beside a strong one", note: "Deuteronomy 18:18 is the promise of a prophet like Mūsā. The other two are often repeated, so a Muslim should know what they weigh.", .grid(FigureGrid(columns: ["Song 5:16", "Haggai 2:7", "Deut. 18:18"], rows: [
            .init("It speaks of a prophet to come", [false, false, true]), .init("Classical scholars read it so", [false, false, true]), .init("It stands without one Hebrew root", [false, false, true]),
        ]))),
        "templeLives": ArticleFigure("The place Haggai spoke of", note: "Haggai spoke in about 520 BCE, and the first date here is an estimate. Christians hold his promise kept when the Messiah came to the second house.", .lives(FigureLives(from: -1000, to: 2030, ticks: [-500, 500, 1500], rows: [
            .init("The first house", -957, -586, 2, when: "about 950 to 586 BCE"), .init("The second house", -516, 70, 3, when: "516 BCE to 70"), .init("The house gone", 70, 638, 7, when: "70 to 638"), .init("A masjid", 638, 1099, 5, when: "638 to 1099"), .init("The Crusaders", 1099, 1187, 0, when: "1099 to 1187"), .init("A masjid again", 1187, 2026, 5, when: "from 1187"),
        ], era: "CE"))),
        "ridersYears": ArticleFigure("The donkey, the camel, and Babylon", note: "The Muslim reading of Isaiah 21, in years. Jewish and Christian readers find it all in the first line, the fall to Cyrus.", .years(FigureYears(moments: [
            .init(-539, "539 BCE", "Babylon falls to Cyrus", "Its own gods broken, on the other reading", 3), .init(30, "about 30", "ʿĪsā rides into Jerusalem on a donkey", "Matthew 21:5–7", 2), .init(630, "630", "The idols of Makkah are broken", "By the rider of the camel", 1), .init(637, "637", "Al-Madāʾin falls", "Capital of the kingdom that held Babylon’s land", 1),
        ]))),
        "psalmBands": ArticleFigure("Which verses each reader leans on", note: "Each reader stands on a different part of Psalm 45. Christians read verses 6 and 7 through Hebrews 1:8–9.", .bands(FigureBands(levels: ["Grace on his lips (2)", "The sword (3–5)", "The throne (6–7)", "The wedding (9–15)", "His name kept (17)"], columns: [
            .init("Muslim", [.init(0, 1.3, 1), .init(3.6, 4, 1)]), .init("Christian", [.init(1.7, 2.3, 3)]), .init("Jewish", [.init(2.7, 3.3, 2)]),
        ]))),
    ]
}
#endif
