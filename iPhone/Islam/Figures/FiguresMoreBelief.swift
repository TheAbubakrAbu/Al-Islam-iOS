import SwiftUI

#if os(iOS)
// The second round of figures for the creed: the pillars of iman and of tawheed, shirk, kufr, bid‘ah, the schools of belief.
// Words only wherever Allah, His names or His attributes are spoken of; nothing of the unseen is pictured.
extension ArticleFigures {
    static let moreBelief: [String: ArticleFigure] = [
        // The schools of creed
        "creedYears": ArticleFigure("When each name first appears", note: "Years of the Hijrah, true to scale. Each is placed by the break that began it, or by the death of the man it comes from.", .years(FigureYears(moments: [
            .init(11, "11 AH", "The Prophet \u{FDFA} passes away", "The creed is whole, and needs no name", 5), .init(37, "37", "The Khawarij", "They leave Ali after Siffin", 0), .init(89, "before 90", "The Qadariyyah", "Ma‘bad, who denied the decree, is put to death", 0),
            .init(128, "128", "The Jahmiyyah", "Jahm is put to death", 0), .init(131, "131", "The Mu‘tazilah", "Wasil, who began them, dies", 0), .init(300, "about 300", "The Ash‘aris", "Al-Ash‘ari leaves the Mu‘tazilah", 2), .init(333, "333", "The Maturidis", "Al-Maturidi dies", 2)], height: 330))),
        "creedMap": ArticleFigure("Where each one began", note: "The Khawarij broke away after Siffin, 37 AH. In Basrah Ma‘bad denied the decree and Wasil began the Mu‘tazilah, whom al-Ash‘ari left about 300.", .map(FigureMap(west: 32, east: 73, north: 43.5, south: 20.5, places: [
            .init("Madinah", 24.467, 39.611, .right, "The creed as the Companions had it"), .init("Siffin: the Khawarij", 35.95, 39.02, .right, "They left Ali after the arbitration, 37 AH", mark: .battle), .init("Basrah: Ma‘bad, Wasil, al-Ash‘ari", 30.39, 47.7, .right, "The Qadariyyah, the Mu‘tazilah, the Ash‘aris"),
            .init("Samarqand: Jahm, al-Maturidi", 39.65, 66.97, .above, "Two centuries apart"),
        ], scale: 1000))),
        "decreeMiddle": ArticleFigure("Two halves of one truth", note: "“For whoever wills among you to take a right course. And you do not will except that Allah wills” (81:28–29).", .between(FigureBetween(rows: [
            .init("Whose is the deed?", "Man has no act of his own", "Man does it, and Allah created it", "Man alone makes his deed"), .init("What each was guarding", "The decree", "Both, as the texts hold both", "Man’s freedom")], less: "Jabriyyah", middle: "Ahl as-Sunnah", more: "Qadariyyah"))),
        "asrCommand": ArticleFigure("One command, two readings", note: "When he \u{FDFA} was told, he blamed neither (Sahih al-Bukhari 946). In fiqh two sincere answers may stand; in creed there is one.", .split(FigureSplit(root: "Pray Asr at Banu Qurayzah, all of you", rootNote: "After the battle of the Trench", branches: [
            .init("On the road", "They prayed in time", ["His meaning was: hurry"], 1), .init("On arrival", "They prayed late", ["His words as they stand"], 3)]))),

        // Kufr
        "takfirAsk": ArticleFigure("Before anyone is called a disbeliever", note: "Ignorance has its limits: whoever is able to learn and turns away is not excused by it.", .ask(FigureAsk(questions: [
            .init("Does the act itself break Islam?", "No", "A sinful believer", "Short in faith, and still a Muslim", paint: 1), .init("Did he know the ruling?", "No", "Taught, not judged", "None is punished before a message (17:15)", paint: 1),
            .init("Did he mean to do it?", "No", "A mistake, forgiven", "Sunan Ibn Majah 2045, graded sahih by al-Albani", paint: 1), .init("Was he free to refuse?", "No", "Forced, and excused", "While his heart is at rest in faith (16:106)", paint: 1),
            .init("Is he free of a misreading he takes for the truth?", "No", "It is made clear to him", "Until then it is his excuse", paint: 1)], end: "The scholars and the judge decide", endNote: "It is their work, not that of individuals", endPaint: 3))),
        "prayerKufr": ArticleFigure("The one who abandons the prayer", note: "Ibn Baz and Ibn al-Uthaymin held with Imam Ahmad. The three are Abu Hanifah, Malik and ash-Shafi‘i, who read “kufr” here as the minor kind, and al-Albani held with them.", .grid(FigureGrid(columns: ["Ahmad", "The three"], rows: [
            .init("Leaving it is among the gravest of sins", [true, true]), .init("Denying that it is a duty takes one out of Islam", [true, true]), .init("Leaving it entirely does so too, even while admitting the duty", [true, false]), .init("The ruling on one man is for the scholars", [true, true]),
        ]))),
        "kufrRuling": ArticleFigure("One word, two rulings", note: "The detail given by Ibn Baz, al-Albani and Ibn al-Uthaymin. Which of the two a man is in is for the scholars to weigh.", .split(FigureSplit(root: "“It is those who are the disbelievers”", rootNote: "Of whoever does not judge by what Allah revealed (5:44)", branches: [
            .init("Major kufr", "He holds it lawful", ["Or another law equal to Allah’s, or better", "Or he rejects Allah’s ruling"], 0), .init("Minor kufr", "He knows that he sins", ["Out of desire, a bribe, fear or favour", "“A kufr less than kufr”, as Ibn Abbas said"], 2)]))),

        // Tawheed: lordship
        "shipCycle": ArticleFigure("What the waves bring out", note: "Of the idolaters (29:65). Fear brought up what their hearts already knew, and safety buried it again.", .cycle(FigureCycle(stages: [
            .init("sailboat.fill", "They set out", "With a good wind (10:22)", 3), .init("water.waves", "The waves rise", "From every side, and no other hope is left", 0), .init("hands.sparkles.fill", "They call", "On Him alone, sincere", 5),
            .init("house.fill", "They land", "Delivered, and safe", 2), .init("arrow.uturn.backward", "They go back", "Partners are given to Him again", 7)], center: "At sea", caption: "Quran 29:65"))),
        "makkansGrid": ArticleFigure("What the Makkans said yes to", note: "Their own answers, as the Quran reports them (29:61, 43:87, 10:31). And what they refused: “Has he made the gods one God?” (38:5).", .grid(FigureGrid(columns: ["Makkans", "A Muslim"], rows: [
            .init("He created the heavens and the earth", [true, true]), .init("He created them", [true, true]), .init("He provides, and arranges every matter", [true, true]), .init("He alone is worshipped", [false, true]),
        ]))),
        "meansAsk": ArticleFigure("Is using a means against tawheed?", .ask(FigureAsk(questions: [
            .init("Did Allah make it a cause at all?", "No", "Minor shirk at the least", "An amulet, a lucky number, a star", paint: 2), .init("Do you know that it works only by His leave?", "No", "Major shirk", "To think that it acts by itself, without Allah", paint: 0)], end: "Take it, and rely on Him", endNote: "“There is a remedy for every malady” (Sahih Muslim 2204)"))),

        // Tawheed: names and attributes
        "namesMiddle": ArticleFigure("Both halves of one ayah", note: "“There is nothing like unto Him, and He is the Hearing, the Seeing” (42:11).", .between(FigureBetween(rows: [
            .init("What He said of Himself", "Twisted, or emptied of meaning", "Affirmed as it came", "Pictured, or likened to creation"), .init("The halves of 42:11", "The second is lost", "Both are held", "The first is lost"), .init("What they fled from", "Likening", "Neither", "Denial")], less: "Denial", middle: "The Salaf", more: "Likening"))),
        "namesOfHisAsk": ArticleFigure("Is it one of His names?", .ask(FigureAsk(questions: [
            .init("Is it in the Quran or a sound hadith?", "No", "Do not name Him by it", "“The Architect”, “the First Cause”", paint: 0), .init("Is it given there as a name?", "No", "An attribute, not a name", "He rose over the Throne; He is not “the Riser”", paint: 3)], end: "A name of His", endNote: "Affirm it, and call on Him by it (7:180)"))),
        "salafMap": ArticleFigure("One question, four lands, one answer", note: "Asked about the hadiths of the attributes, all four said: “Pass them on as they came” (al-Ajurri, ash-Shari‘ah 720; graded sahih by al-Albani).", .map(FigureMap(west: 27, east: 51, north: 37.5, south: 21.5, places: [
            .init("Al-Awza‘i, in Syria", 33.89, 35.5, .right, "Died in 157 AH"), .init("Sufyan ath-Thawri, in Kufah", 32.03, 44.4, .below, "Died in 161 AH"), .init("Malik, in Madinah", 24.467, 39.611, .right, "Died in 179 AH"), .init("Al-Layth, in Egypt", 30.0, 31.23, .below, "Died in 175 AH"),
        ]))),

        // Bid‘ah
        "kufahCircle": ArticleFigure("One thing was missing", note: "Ibn Mas‘ud to the circles in the mosque of Kufah: “How many intend good and never reach it” (Sunan ad-Darimi 206, graded sahih by al-Albani).", .grid(FigureGrid(columns: ["The circle", "The Sunnah"], rows: [
            .init("Words of remembrance", [true, true]), .init("Said in the mosque", [true, true]), .init("Meaning only good", [true, true]), .init("In the way the Prophet \u{FDFA} taught", [false, true]),
        ]))),
        "bidahSix": ArticleFigure("Six ways a deed follows the Sunnah", note: "Ibn al-Uthaymin’s six conditions, each with an example. Where one of them is invented, the act is bid‘ah.", .cycle(FigureCycle(stages: [
            .init("questionmark", "Cause", "Prayer because the sun is eclipsed", 1), .init("tag.fill", "Kind", "Sheep, cattle or camels for the sacrifice", 3), .init("number", "Amount", "Five daily prayers, not six", 2),
            .init("list.number", "Manner", "Bowing first, then prostration", 0), .init("clock.fill", "Time", "The fast in Ramadan", 4), .init("mappin.and.ellipse", "Place", "Hajj at its own stations", 5)], center: "The deed", caption: "as he \u{FDFA} left it", turns: false))),

        // Shirk
        "shirkWord": ArticleFigure("Where the Quran speaks of shirk", note: "Ayahs with a word of its root, sh-r-k: to give a partner. A few use it of people who share, as in an inheritance (4:12).", .mentions(FigureMentions("shirk", 0))),
        "graveVisits": ArticleFigure("Three ways to visit a grave", note: "“I forbade you to visit graves, but you may now visit them” (Sahih Muslim 977), for they bring death to mind (976).", .split(FigureSplit(root: "Visiting a grave", branches: [
            .init("Sunnah", "", ["Greet the dead", "Pray for them", "Remember your own death"], 5), .init("Innovation", "", ["Pray or recite there, for the blessing of the grave"], 2), .init("Shirk", "", ["Call on the dead", "Seek their help", "Vow or sacrifice to them"], 0)]))),

        // Tawheed: the word
        "tawhidFirst": ArticleFigure("Tawheed came first", note: "Zakah was called to in Makkah, and its measures were set in Madinah. The scholars differ on the year Hajj became a duty.", .years(FigureYears(moments: [
            .init(610, "610 CE", "The call to worship Allah alone", "The heart of thirteen years in Makkah", 5), .init(621, "about 621", "The five prayers", "", 2), .init(622, "622", "The Hijrah", "", 7), .init(624, "624", "The fast, and the measures of zakah", "", 2),
            .init(631, "about 631", "Hajj", "", 2), .init(632, "632", "“This day I have perfected for you your religion”", "Quran 5:3", 1)], height: 290))),
        "faithWeights": ArticleFigure("However little the faith", note: "The good in the heart of one who said “None has the right to be worshipped but Allah”: each is brought out of the Fire (Sahih al-Bukhari 44).", .stack(FigureStack(shape: .funnel, levels: [
            .init("The weight of a barley grain", "Brought out", says: "barley", paint: 2), .init("The weight of a wheat grain", "Brought out", says: "wheat", paint: 2), .init("The weight of an atom", "Brought out too", says: "atom", paint: 5)]))),
        "tawassulKinds": ArticleFigure("Seeking a means to Allah", note: "The three in the cave asked by their deeds (Sahih al-Bukhari 2272), and Umar asked al-Abbas to pray (1010). Ibn Taymiyyah and al-Albani held the middle kind an innovation; other scholars allowed it.", .split(FigureSplit(root: "Tawassul", rootNote: "Seeking a way to be near to Him", branches: [
            .init("Lawful", "", ["By His names", "By your own faith and deeds", "By a living believer’s dua"], 5), .init("Innovation", "", ["By the status of a creature"], 2), .init("Shirk", "", ["Calling on the dead or the absent"], 0)]))),
        "askingPeople": ArticleFigure("Asking someone for help", .ask(FigureAsk(questions: [
            .init("Is it something a person can do?", "No", "Shirk", "Children, forgiveness, the unseen: His alone", paint: 0), .init("Is he alive, and able to hear you?", "No", "Shirk", "The dead and the absent are not called on", paint: 0)], end: "Lawful", endNote: "A man called on Musa, and he helped him (28:15)"))),

        // Belief in Allah
        "tawhidBreaks": ArticleFigure("What breaks each part", .split(FigureSplit(root: "Tawheed", rootNote: "Its three parts, and what goes against each", branches: [
            .init("Lordship", "", ["Denying the Creator", "“A star sent the rain”", "Saints who run the world"], 2), .init("Worship", "", ["Calling on the dead", "Sacrifice to a saint or a jinn", "Loving another as He is loved"], 0), .init("Names", "", ["Twisting the meaning", "Denying it", "Asking how", "Likening"], 3)]))),
        "threeHang": ArticleFigure("How the three hang together", .split(FigureSplit(root: "One Lord", rootNote: "No part stands without the others", branches: [
            .init("Lordship", "The proof", ["He alone creates and provides, so He alone is worshipped"], 2), .init("Worship", "The call", ["What every messenger was sent for, and what the nations refused"], 0), .init("Names", "The light of both", ["The more one knows of them, the more one loves, fears and hopes in Him"], 3)]))),
        "fromNothing": ArticleFigure("A thing that began", note: "“Or were they created by nothing, or were they the creators of themselves?” (52:35).", .ask(FigureAsk(questions: [
            .init("Was it made by nothing?", "Yes", "Nothing makes nothing", "What is not there has no power", paint: 0, on: "No"), .init("Did it make itself?", "Yes", "It could not", "It would have to exist before it began", paint: 0, on: "No")], end: "Then it has a maker", endNote: "“Allah is the Creator of all things” (39:62)"))),
        "ikhlasTwo": ArticleFigure("Four ayahs, two answers", .split(FigureSplit(root: "Surah al-Ikhlas", rootNote: "Quran 112", branches: [
            .init("Affirmed", "The first two ayahs", ["“He is Allah, One”", "“Allah, the Eternal Refuge”"], 5), .init("Denied", "The last two", ["A child, or a parent", "Any equal to Him"], 0)]))),
        "beforeIslam": ArticleFigure("The Arabs before Islam", note: "“We only worship them that they may bring us nearer to Allah in position” (39:3).", .overlap(FigureOverlap(left: .init("The idolaters", ["Idols beside Him", "Go-betweens to bring them near"], 0), both: ["They call the Creator Allah", "He made the heavens and the earth"], right: .init("Islam", ["No partner of any kind", "He alone is worshipped"], 5)))),
        "listGrid": ArticleFigure("Where the list of names comes from", note: "The hadith is sahih (Sahih al-Bukhari 2736, Sahih Muslim 2677). The list is in Jami‘ at-Tirmidhi 3507, and Ahmad Shakir, al-Albani and Zubayr Ali Zai grade it weak.", .grid(FigureGrid(columns: ["Al-Bukhari", "Muslim", "At-Tirmidhi"], rows: [
            .init("“Ninety-nine names”", [true, true, true]), .init("The promise of Paradise", [true, true, true]), .init("The names, one by one", [false, false, true]),
        ]))),
        "hashrNames": ArticleFigure("Names at the end of al-Hashr", note: "In the words of the Saheeh International translation.", .split(FigureSplit(root: "To Him belong the best names", rootNote: "Quran 59:22–24", branches: [
            .init("59:22", "", ["Knower of the unseen and the witnessed", "The Entirely Merciful", "The Especially Merciful"], 1), .init("59:23", "", ["The Sovereign, the Pure", "The Perfection, the Bestower of Faith", "The Overseer, the Exalted in Might", "The Compeller, the Superior"], 1),
            .init("59:24", "", ["The Creator, the Inventor", "The Fashioner", "The Exalted in Might, the Wise"], 1)]))),

        // The Prophet and the Sunnah
        "lastProphet": ArticleFigure("The last of them", note: "“The Messenger of Allah and last of the prophets” (33:40). The dates before Isa are historians’ estimates.", .years(FigureYears(moments: [
            .init(-1300, "about 1300 BCE", "Musa", "Given the Tawrah", 2), .init(-1000, "about 1000 BCE", "Dawud", "Given the Zabur", 2), .init(30, "about 30 CE", "Isa", "Given the Injil", 2), .init(610, "610 CE", "Muhammad \u{FDFA}", "Given the Quran, for all people", 5), .init(2026, "Today", "Fourteen centuries on", "No prophet was sent after him", 7)], height: 300))),
        "prophetMiddle": ArticleFigure("Loved, and never worshipped", note: "“I am only a Slave. So, call me the Slave of Allah and His Apostle” (Sahih al-Bukhari 3445).", .between(FigureBetween(rows: [
            .init("Who he is", "A man, and no messenger", "Allah’s slave and Messenger", "Given a share in Allah’s right"), .init("What he is owed", "His word is left", "Love, belief and obedience", "Prayers and vows")], less: "Falling short", middle: "The middle", more: "Going too far"))),
        "sunnahDetails": ArticleFigure("Commanded in one, shown in the other", note: "“Pray as you have seen me praying” (Sahih al-Bukhari 631), and of Hajj: “Learn your rituals” (Sahih Muslim 1297).", .grid(FigureGrid(columns: ["The Quran", "The Sunnah"], rows: [
            .init("Pray", [true, true]), .init("How many rak‘ahs, and what is said in them", [false, true]), .init("Pay zakah", [true, true]), .init("How much, and from what amount", [false, true]), .init("Make Hajj", [true, true]), .init("Its rites, in full and in order", [false, true]),
        ]))),
        "obeyWord": ArticleFigure("Where the Quran speaks of obeying", note: "Ayahs with this verb. About half join Allah and His Messenger; eight in Surah 26 are the prophets’ own words, “fear Allah and obey me”. Warnings against obeying others are not counted.", .mentions(FigureMentions("obey", 1))),
        "sunnahThree": ArticleFigure("Said, did, approved", note: "Sahih al-Bukhari 5376, 631 and 946.", .split(FigureSplit(root: "The Sunnah", branches: [
            .init("He said", "", ["“Mention the Name of Allah and eat with your right hand”"], 1), .init("He did", "", ["“Pray as you have seen me praying”"], 2), .init("He approved", "", ["Two groups took his order in two ways, and he blamed neither"], 3)]))),

        // The other pillars
        "threeCreations": ArticleFigure("Three creations", note: "Angels from light, jinn from a smokeless flame, “and Adam was created from that which you have been told” (Sahih Muslim 2996): clay (55:14).", .grid(FigureGrid(columns: ["Angels", "Jinn", "People"], rows: [
            .init("Made from light", [true, false, false]), .init("Made from a smokeless flame", [false, true, false]), .init("Made from clay", [false, false, true]), .init("Unseen by us", [true, true, false]), .init("Choose to obey or to disobey", [false, true, true]),
        ]))),
        "angelsWord": ArticleFigure("Where the Quran speaks of the angels", note: "Ayahs that say “angel” or “angels”. Those that speak of them without the word are not counted.", .mentions(FigureMentions("angels", 3))),
        "dayWord": ArticleFigure("Where the Quran names the Day", note: "Ayahs that say “the Day of Resurrection”. Its other names, such as the Last Day and the Hour, are not counted.", .mentions(FigureMentions("lastday", 4))),
        "decreeDaily": ArticleFigure("The decree, day by day", .ask(FigureAsk(questions: [
            .init("Is it still ahead of you?", "Yes", "Strive for what benefits you", "Ask Allah’s help, and do not lose heart", paint: 1, on: "No, it has come"), .init("Was it a sin of your own?", "Yes", "Repent", "The decree is no excuse for sin", paint: 0, on: "No"), .init("Is it a hardship?", "No", "Be grateful", "A blessing is a favour from Him", paint: 2, on: "Yes")], end: "Be patient", endNote: "Say “Allah decreed it”, not “if only” (Sahih Muslim 2664)"))),
        "booksNamed": ArticleFigure("How often the Quran names them", note: "Ayahs that say the book’s name. Others speak of “the Book” given to Musa without naming it.", .bars(FigureBars(bars: [
            .init("The Tawrah, given to Musa", 16, "16 ayahs", 0), .init("The Injil, given to Isa", 12, "12 ayahs", 3), .init("The Zabur, given to Dawud", 3, "3 ayahs", 2)]))),
        "prophetsRings": ArticleFigure("Every messenger is a prophet", note: "And not every prophet is a messenger. The scholars differ on the exact line between the two.", .reach(FigureReach(rings: [
            .init("Muhammad \u{FDFA}", "the last of them, 33:40", 5), .init("The messengers", "sent to a people with a message", 2), .init("The prophets", "all who received revelation", 3)]))),
        "imanParts": ArticleFigure("Where faith lives", note: "It rises with obedience and falls with sin. Its branches are more than sixty, and modesty is one of them (Sahih al-Bukhari 9).", .cycle(FigureCycle(stages: [
            .init("heart.fill", "The heart", "Believes: here are the six pillars", 0), .init("quote.bubble.fill", "The tongue", "Speaks: the testimony of faith", 2), .init("hand.raised.fill", "The limbs", "Act: prayer, zakah, the fast and Hajj", 1)], center: "Iman", caption: "all three together", turns: false))),
        "righteousness": ArticleFigure("One ayah holds it all", .split(FigureSplit(root: "True righteousness", rootNote: "Quran 2:177", branches: [
            .init("Belief", "", ["Allah", "The Last Day", "The angels", "The Book, the prophets"], 3), .init("Giving", "", ["Relatives, orphans", "The needy", "The traveller", "Freeing slaves"], 2), .init("Worship", "", ["The prayer", "Zakah"], 1), .init("Character", "", ["Promises kept", "Patience in hardship"], 5)]))),
        "middleWay": ArticleFigure("Between the errors", .between(FigureBetween(rows: [
            .init("Allah’s names and attributes", "Emptied of their meaning", "Affirmed, with no likeness", "Likened to creation"), .init("A Muslim in a major sin", "His faith is untouched", "A believer, short in faith", "A disbeliever"),
            .init("Man and the decree", "He has no real choice", "A real choice, within it", "His deeds are outside it"), .init("The Companions and the family", "Reviled", "All of them loved", "Raised past their place")], less: "One error", middle: "Ahl as-Sunnah", more: "The other"))),

        // Being a Muslim
        "slmRoot": ArticleFigure("One root, four words", note: "Salim is said of the heart that is saved: “one who comes to Allah with a sound heart” (26:89).", .cycle(FigureCycle(stages: [
            .init("hands.sparkles.fill", "Islam", "Handing oneself over to Allah", 1), .init("checkmark.seal.fill", "Muslim", "One who hands himself over", 5), .init("bubble.left.fill", "Salam", "Peace and safety, and the greeting", 3), .init("heart.fill", "Salim", "Sound and whole", 0)], center: "s-l-m", caption: "to be safe, to yield", turns: false))),
        "ibrahimYears": ArticleFigure("Neither Jew nor Christian", note: "“The Torah and the Gospel were not revealed until after him” (3:65). The years before Isa are historians’ estimates.", .years(FigureYears(moments: [
            .init(-1900, "about 1900 BCE", "Ibrahim", "“I have submitted to the Lord of the worlds” (2:131)", 5), .init(-1300, "about 1300 BCE", "The Tawrah", "Given to Musa", 7), .init(30, "about 30 CE", "The Injil", "Given to Isa", 7), .init(610, "610 CE", "The Quran", "Given to Muhammad \u{FDFA}", 5)], height: 260))),
        "salafWord": ArticleFigure("The word salaf in the Quran", note: "All eight uses of the root. The one noun is of Fir‘awn’s people, as a warning (43:56); the first generations were given the name later.", .dots(FigureDots(groups: [.init("“What has passed”", 5, 3), .init("What a soul sent ahead of it", 2, 5), .init("A people gone before", 1, 0)], across: 8))),

        // Creed, fiqh, manhaj
        "twoRewards": ArticleFigure("The one who strove for the answer", note: "Of a judge who rules by the best of his knowledge (Sahih al-Bukhari 7352, Sahih Muslim 1716).", .dots(FigureDots(groups: [.init("Rewards when he is right", 2, 5), .init("Rewards when he is mistaken", 1, 2)], across: 12, apart: true))),
        "beliefBuild": ArticleFigure("What stands on what", note: "Manhaj is the way both are taken from the Quran and the Sunnah: as the first generations understood them.", .stack(FigureStack(levels: [
            .init("Fiqh: what you do", "Its details may differ between scholars", says: "fiqh", paint: 3), .init("Aqeedah: what you believe", "One for every believer", says: "aqeedah", paint: 1), .init("The Quran and the Sunnah", "What both are taken from", says: "revealed", paint: 5)]))),
    ]
}
#endif
