import SwiftUI

#if os(iOS)
// The second round of figures for the worship articles: how-to guides, the pillars done with the body, the masjids and the year.
extension ArticleFigures {
    static let moreWorship: [String: ArticleFigure] = [
        // Covering
        "awrahReach": ArticleFigure("How much is covered in prayer", note: "Her face shows, and her hands need not be covered, when no man outside her family can see her. Some hold that covering his shoulders is a duty and most that it is a Sunnah; most hold her feet are covered.", .bands(FigureBands(levels: ["Head", "Neck", "Shoulder", "Navel", "Knee", "Ankle", "Foot"], columns: [
            .init("A man", [.init(1.75, 2.25, 2), .init(3, 4, 1)]), .init("A woman", [.init(0, 5, 1), .init(5, 6, 2)])], legend: [("Covered", 1), ("Covered too: the scholars differ on how binding it is", 2)]))),
        "awrahBefore": ArticleFigure("What a woman shows, and to whom", note: "The middle ring is the Permanent Committee\u{2019}s view; between women the jurists give a lesser minimum, from the navel to the knee. Whether her face and hands are covered before other men is where the scholars differ.", .reach(FigureReach(rings: [
            .init("Her husband", "nothing need be hidden", 5), .init("Her mahrams, and women", "what shows at home: head, neck, hands, feet", 1), .init("All other men", "her whole body is covered", 3)]))),
        "mahramSplit": ArticleFigure("Who is a mahram?", note: "Quran 24:31 and 4:23. Of the husband\u{2019}s brother he \u{FDFA} warned: he is death itself (Sahih al-Bukhari 5232).", .split(FigureSplit(root: "Men of the family", branches: [
            .init("A mahram", "She may never marry him", ["Father, grandfathers", "Sons, grandsons, stepsons", "Brothers and nephews", "Uncles, father-in-law"], 5), .init("Not a mahram", "However close the family", ["Her husband\u{2019}s brother", "Her cousins", "Her sister\u{2019}s husband"], 0)]))),
        "privacyThree": ArticleFigure("Three times to knock", note: "Even the children of the house ask before entering then (Quran 24:58). Drawn for one spring day.", .ring(FigureRing(kind: .day, parts: [
            .init("Before the dawn prayer", FigureRing.hour(3.5), FigureRing.hour(5), 3), .init("The rest at noon", FigureRing.hour(12.5), FigureRing.hour(14.5), 2), .init("After the night prayer", FigureRing.hour(20.5), FigureRing.hour(23), 4)], center: "Privacy", caption: "in one day"))),

        // The mawlid
        "mawlidYears": ArticleFigure("When it began", note: "Years of the Hijrah, true to scale. The Fatimids were the first known to hold it, in the fourth century.", .years(FigureYears(moments: [
            .init(11, "11 AH", "The Prophet \u{FDFA} passes away", "", 5), .init(150, "150", "Abu Hanifah dies", "He never kept it", 7), .init(179, "179", "Malik dies", "Nor he", 7), .init(204, "204", "Ash-Shafi\u{2018}i dies", "Nor he", 7), .init(241, "241", "Ahmad dies", "Nor he", 7),
            .init(358, "358", "The Fatimids take Egypt", "Their festivals include it", 0), .init(630, "630", "Al-Muzaffar of Irbil dies", "His yearly feast had carried it to the Sunni world", 0)], height: 330))),
        "mawlidMonday": ArticleFigure("One day, or every week", note: "Of Monday he \u{FDFA} said: it is the day I was born (Sahih Muslim 1162), and he fasted it. The date of his birth is not certain; the day is.", .bars(FigureBars(bars: [
            .init("The mawlid", 1, "one day a year", 0), .init("The Monday fast", 50, "about fifty days a year", 5)]))),
        "newWorshipAsk": ArticleFigure("Is it a way to worship?", .ask(FigureAsk(questions: [
            .init("Is it meant to bring one nearer to Allah?", "No", "A custom", "Allowed unless something forbids it", paint: 7), .init("Did he \u{FDFA} teach it, or his Companions do it?", "No", "Turned back", "Sahih al-Bukhari 2697", paint: 0)], end: "A Sunnah", endNote: "The most that love of him can do"))),

        // The evil eye and ruqyah
        "eyeAndEnvy": ArticleFigure("Envy, and the eye", note: "After Ibn al-Qayyim, Bada\u{2019}i\u{2018} al-Fawa\u{2019}id.", .overlap(FigureOverlap(left: .init("Envy", ["Hates a blessing", "A sin of the heart", "Harm or no harm"], 0), both: ["A soul turned toward another", "Refuge: Surah al-Falaq"], right: .init("The eye", ["The harm itself", "May come from love", "Can strike its owner"], 4)))),
        "eyeMiddle": ArticleFigure("Real, and no more than real", .between(FigureBetween(rows: [
            .init("The eye", "Denied as folklore", "Real, by Allah\u{2019}s leave", "Blamed for everything"), .init("Protection", "None sought", "Words said to Allah", "Beads and charms"), .init("Whoever it came from", "Never asked", "Asked kindly to wash", "Accused and avoided")], less: "Too little", middle: "The Sunnah", more: "Too much"))),
        "eyeAsk": ArticleFigure("If you think it struck", .ask(FigureAsk(questions: [
            .init("Could it be tiredness or illness?", "Yes", "See a doctor", "And recite: it is good either way", paint: 3, on: "Perhaps not"), .init("Do you know who it came from?", "No", "Ruqyah is enough", "No guessing, no fortune-teller", paint: 2)], end: "Ask them, kindly, to wash", endNote: "The water is poured over the one struck; whoever is asked should wash (Sahih Muslim 2188)"))),
        "refugeDay": ArticleFigure("A day under protection", note: "The three are al-Ikhlas, al-Falaq and an-Nas (Sunan Abi Dawud 5082, Sahih al-Bukhari 5017 and 2311). Drawn for one spring day.", .ring(FigureRing(kind: .day, parts: [
            .init("Morning", FigureRing.hour(5), FigureRing.hour(7), 2, "The three, three times each"), .init("Evening", FigureRing.hour(16.5), FigureRing.hour(18.5), 0, "The three, three times each"),
            .init("Lying down", FigureRing.hour(22), FigureRing.hour(23), 4, "The three into the hands, wiped over the body, and Ayat al-Kursi")], center: "Refuge", caption: "in His words"))),
        "ruqyahAsk": ArticleFigure("Is it a ruqyah to use?", note: "The scholars agree on these three (Ibn Hajar, Fath al-Bari 10/195).", .ask(FigureAsk(questions: [
            .init("Is it Quran, Allah\u{2019}s names, or a dua to Him?", "No", "Leave it", paint: 0), .init("Can its words be understood?", "No", "Leave it", "Unknown words may hide shirk", paint: 0), .init("Does the heart rely on Allah, not on the words?", "No", "Mend the heart", "The cure is by His decree", paint: 2)], end: "Permitted", endNote: "A means, and no more"))),
        "painWords": ArticleFigure("A hand on the pain", note: "The seven: I seek refuge in Allah and His power from the evil of what I find and fear (Sahih Muslim 2202).", .dots(FigureDots(groups: [.init("\u{201C}Bismillah\u{201D}", 3, 1), .init("The words of refuge", 7, 2)], across: 10, apart: true))),

        // The two calls
        "adhanReply": ArticleFigure("What to say back", note: "After Umar\u{2019}s report (Sahih Muslim 385), for an adhan of fifteen phrases.", .dots(FigureDots(groups: [.init("The same words back", 11, 1), .init("\u{201C}No might and no power except with Allah\u{201D}, at the two calls to come", 4, 2)], across: 15))),
        "twoDawns": ArticleFigure("The two dawns", note: "Bilal called while it was still night; Ibn Umm Maktum called at the true dawn (Sahih al-Bukhari 617).", .drawing(.twoDawns)),
        "betweenCalls": ArticleFigure("Between the two calls", note: "Sahih Muslim 606, Sahih al-Bukhari 624, Sunan Abi Dawud 521.", .split(FigureSplit(root: "From the call to the prayer", branches: [
            .init("The adhan", "", ["When the time comes in", "The caller decides"], 2), .init("Between", "", ["A prayer, for whoever wants", "A dua not turned back"], 5), .init("The iqamah", "", ["When the imam is ready", "The imam decides"], 1)]))),

        // Friday and the two Eids
        "fridayLate": ArticleFigure("Coming late to Jumuah", note: "Whoever catches one rak\u{2018}ah of Friday, let him add another to it (Sunan Ibn Majah 1121). So most scholars; Abu Hanifah: whoever joins before the salam completes two.", .ask(FigureAsk(questions: [
            .init("Did you catch the first bowing?", "Yes", "You have it whole", "End with the imam", paint: 5, on: "No"), .init("The bowing of the second?", "Yes", "One more rak\u{2018}ah", "After his salam: you caught Jumuah", paint: 1, on: "No")], end: "Pray Dhuhr", endNote: "Join him, then complete four rak\u{2018}ah", endPaint: 2))),
        "khutbahMust": ArticleFigure("What a khutbah must hold", note: "Keep all five and both are met. The Shafi\u{2018}i school adds a dua for the believers in the second khutbah.", .grid(FigureGrid(columns: ["Hanbali", "Ibn Taymiyyah"], rows: [
            .init("The praise of Allah", [true, true]), .init("Real counsel", [true, true]), .init("Blessings on the Prophet \u{FDFA}", [true, false]), .init("An ayah of the Quran", [true, false]), .init("The testimony", [false, true])]))),
        "hijjahDays": ArticleFigure("The first thirteen days of Dhul-Hijjah", note: "Sahih al-Bukhari 969 and 5545, Sahih Muslim 1162. The takbir after the prayers begins at Fajr on the 9th for those not on Hajj and ends at Asr on the 13th. Many scholars end the sacrifice on the 12th.", .lives(FigureLives(from: 1, to: 14, ticks: [1, 5, 9, 10, 13], rows: [
            .init("Takbir at any time", 1, 14, 2, when: "1st to 13th"), .init("The fast of Arafah", 9, 10, 3, when: "9th"), .init("Takbir after the prayers", 9.2, 13.7, 1, when: "9th to 13th"), .init("Eid", 10, 11, 5, when: "10th"), .init("The sacrifice", 10.3, 13.8, 0, when: "10th to 13th")], era: ""))),
        "sacrificeShare": ArticleFigure("Where the meat goes", note: "A third each is a fine division, not a fixed rule. None of it is sold, and the butcher is not paid from it.", .share(FigureShare(parts: [
            .init("The household eats", 1, "a third", 1), .init("Gifts", 1, "a third", 2), .init("The poor", 1, "a third", 5)]))),
        "nasiMonths": ArticleFigure("The count was kept, the month was moved", note: "A year in which Muharram was postponed to Safar: still four, but not the four (Quran 9:37).", .grid(FigureGrid(columns: ["As it is", "As moved"], rows: [
            .init("Dhul-Qa\u{2018}dah", [true, true]), .init("Dhul-Hijjah", [true, true]), .init("Muharram", [true, false]), .init("Safar", [false, true]), .init("Rajab", [true, true])]))),

        // On the road
        "joinAsk": ArticleFigure("Join early, or join late?", note: "As he \u{FDFA} did, by where the journey found him (Sahih al-Bukhari 1112, Jami\u{2018} at-Tirmidhi 553). The Hanafi school joins only at Arafah and Muzdalifah.", .ask(FigureAsk(questions: [
            .init("Is it hard to pray each in its own time?", "No", "Pray each in its time", "On a journey, shortened", paint: 1), .init("Are you still at a stop when the first comes in?", "No", "Join late", "Both, in the time of the second", paint: 3)], end: "Join early", endNote: "Both, in the time of the first, before setting off", endPaint: 2))),
        "travelerAsk": ArticleFigure("Two rak\u{2018}ah, or four?", note: "For Dhuhr, Asr and Isha. Fajr stays two and Maghrib three.", .ask(FigureAsk(questions: [
            .init("Is it a journey: about 80 km, say most?", "No", "Four", "An errand is not travel", paint: 7), .init("Have you left your town\u{2019}s buildings?", "No", "Four", "Travel has not begun", paint: 7), .init("Is the imam a resident?", "Yes", "Four, with him", paint: 7, on: "No"), .init("Do you mean to stay more than four days?", "Yes", "Four, most scholars say", "Others: two until you settle", paint: 2, on: "No")], end: "Two", endNote: "Until you are home"))),
        "flightAsk": ArticleFigure("On the ground, or on board?", note: "What is never allowed is to let the time run out.", .ask(FigureAsk(questions: [
            .init("Can you pray it before boarding, or joined with its pair?", "Yes", "Pray before you fly", paint: 5, on: "No"), .init("Will you land before its time ends, or its pair\u{2019}s?", "Yes", "Pray after landing", paint: 1, on: "No"), .init("Can you stand and bow on board?", "No", "Pray seated", "Bow and prostrate as far as you can", paint: 2)], end: "Pray standing, on board", endNote: "Facing the qiblah"))),

        // The moon and the year
        "crescentEvenings": ArticleFigure("Three evenings in the west", note: "A new moon and a visible crescent are not the same: the moon can be new and still be hidden that evening. How soon it shows changes with the month and the place.", .drawing(.crescentEvenings)),
        "lunarSolar": ArticleFigure("Eleven days short of the sun", note: "So Ramadan comes about eleven days earlier each year, and goes once round the seasons in about thirty-three.", .bars(FigureBars(bars: [
            .init("Twelve months of the moon", 354, "354 or 355 days", 1), .init("A year of the sun", 365, "365 or 366 days", 2)]))),

        // Asking
        "istikharahAsk": ArticleFigure("Is it a matter for istikharah?", .ask(FigureAsk(questions: [
            .init("Is it a duty, or forbidden?", "Yes", "Already decided", "Do the duty, leave the forbidden", paint: 0, on: "No"), .init("Is it a small daily choice?", "Yes", "Just choose", paint: 7, on: "No"), .init("Have you asked people you trust?", "No", "Ask them too", "Before it or beside it", paint: 2)], end: "Pray two rak\u{2018}ah and ask", endNote: "Then go ahead: no dream or sign is awaited"))),
        "duaOrder": ArticleFigure("How a dua is built", note: "He \u{FDFA} said of one who asked at once: he has rushed. Let him praise Allah, then bless me, then ask (Jami\u{2018} at-Tirmidhi 3477).", .stack(FigureStack(shape: .wall, levels: [
            .init("Praise Allah", "As He deserves", says: "1", paint: 2), .init("Bless the Prophet \u{FDFA}", says: "2", paint: 1), .init("Ask, sure of the answer", "Three times, and for others too", says: "3", paint: 5), .init("End as you began", "With blessings and praise", says: "4", paint: 3)]))),

        // Water and earth
        "handReach": ArticleFigure("How far the water goes", note: "Wash your forearms to the elbows; in tayammum, wipe over your faces and hands (Quran 5:6). The hands are to the wrist (Sahih al-Bukhari 347); the Hanafi and Shafi\u{2018}i schools wipe to the elbows.", .bands(FigureBands(levels: ["Fingertips", "Wrist", "Forearm", "Elbow", "Upper arm"], columns: [
            .init("Wudu", [.init(0, 3, 3)]), .init("Tayammum", [.init(0, 1, 2)])], legend: [("Washed with water", 3), ("Wiped with clean earth", 2)]))),
        "wuduOrEarth": ArticleFigure("Water, or clean earth?", note: "Quran 5:6.", .ask(FigureAsk(questions: [
            .init("Is there water, beyond what you must drink?", "No", "Tayammum", "Until water is found", paint: 2), .init("Can you use it without harm?", "No", "Tayammum", "Illness, a wound, a cold you cannot escape", paint: 2)], end: "Wudu", endNote: "Or ghusl, for what calls for it", endPaint: 3))),
        "ghuslWhen": ArticleFigure("When ghusl is due", .split(FigureSplit(root: "Ghusl", branches: [
            .init("A duty", "", ["After marital relations", "After emission with desire", "When bleeding ends", "On entering Islam"], 3), .init("Recommended", "", ["Before Jumuah", "Before the two Eids", "Before ihram", "After washing the dead"], 1)]))),

        // The night, and what is made up
        "nightKnots": ArticleFigure("Three knots undone", note: "Satan ties them on a sleeper: the night is long, sleep on. With the third undone he rises lively and glad (Sahih al-Bukhari 1142).", .stack(FigureStack(shape: .wall, levels: [
            .init("Remember Allah", "On waking", says: "1", paint: 7), .init("Make wudu", says: "2", paint: 3), .init("Pray", "Beginning with two light rak\u{2018}ah", says: "3", paint: 5)]))),
        "witrView": ArticleFigure("A duty, or a Sunnah?", note: "Either way he \u{FDFA} never left it, at home or on a journey.", .split(FigureSplit(root: "Witr", branches: [
            .init("A stressed Sunnah", "Most scholars", ["Abu Hanifah\u{2019}s two students too", "Ali: not like the obligatory prayers, but a Sunnah"], 1), .init("A duty", "Abu Hanifah", ["Below the five prayers", "The view of the Hanafi school"], 2)]))),
        "missedAsk": ArticleFigure("The prayer you missed", note: "On the day of the Trench he \u{FDFA} prayed Asr after sunset, then Maghrib (Sahih al-Bukhari 945).", .ask(FigureAsk(questions: [
            .init("Was it sleep, or forgetting?", "No", "Repent first", "Then make it up, say most and all four schools", paint: 0), .init("Is the present prayer\u{2019}s time about to end?", "Yes", "The present one first", paint: 2, on: "No")], end: "The missed one now, then the present", endNote: "As many rak\u{2018}ah as it would have been"))),
        "taraweehGroups": ArticleFigure("From many groups to one", note: "Umar found the people praying alone and in small groups, and gathered them behind Ubayy ibn Ka\u{2018}b (Sahih al-Bukhari 2010).", .plans(FigurePlans(plans: [
            .init("Before", "Each alone, or a few together", [.init(0.16, 0.38, 2), .init(0.1, 0.58, 1), .init(0.22, 0.58, 1), .init(0.48, 0.32, 7), .init(0.8, 0.36, 2), .init(0.74, 0.56, 1), .init(0.86, 0.56, 1), .init(0.52, 0.76, 7), .init(0.26, 0.86, 7), .init(0.82, 0.84, 7)]),
            .init("After", "All behind one reciter", [.init(0.5, 0.27, 2)] + FigurePlans.row(6, 0.5) + FigurePlans.row(6, 0.72))], legend: [("Leading", 2), ("Following", 1), ("Praying alone", 7)]))),
        "sahwAsk": ArticleFigure("Which side of the salam?", note: "Two prostrations either way; the schools differ on the side. A pillar left out is made up first, and then they come after the salam.", .ask(FigureAsk(questions: [
            .init("Did you add something, or end too early?", "Yes", "After the salam", "Once what is missing is prayed", paint: 1, on: "No"), .init("Did you leave out a required act?", "Yes", "Before the salam", "Such as the first tashahhud", paint: 3, on: "No"), .init("In doubt, is one count likelier?", "Yes", "Take it, then after", paint: 1, on: "No")], end: "Take the lower count, then before", endNote: "The two prostrations come before the salam", endPaint: 3))),
        "seatedReward": ArticleFigure("Standing, sitting, lying down", note: "For a voluntary prayer, by one who is able (Sahih al-Bukhari 1115). Whoever cannot stand loses nothing.", .bars(FigureBars(bars: [
            .init("Standing", 4, "the whole reward", 5), .init("Sitting", 2, "half of it", 1), .init("Lying down", 1, "half of that", 3)]))),
        "duhaJoints": ArticleFigure("A charity for every joint", note: "Three hundred and sixty joints (Sahih Muslim 1007), and a charity due from each every morning; two rak\u{2018}ah in the forenoon are enough for them all (Sahih Muslim 720).", .dots(FigureDots(groups: [.init("The joints of one body", 360, 2)], across: 30))),
        "tenAndTwelve": ArticleFigure("Ten, or twelve?", note: "Ibn Umar counted ten (Sahih al-Bukhari 1180), as the Shafi\u{2018}i and Hanbali schools do; the Hanafi school counts twelve. The one difference is before Dhuhr.", .sides(FigureSides(left: "The ten", right: "The twelve", rows: [
            .init("Before Fajr", 2, "2", 2, "2"), .init("Before Dhuhr", 2, "2", 4, "4"), .init("After Dhuhr", 2, "2", 2, "2"), .init("After Maghrib", 2, "2", 2, "2"), .init("After Isha", 2, "2", 2, "2")], leftPaint: 3, rightPaint: 1, together: true))),
        "asrShadow": ArticleFigure("The shadow that begins Asr", note: "Most schools: when a thing\u{2019}s shadow has grown by its own length. The Hanafi school: by twice its length.", .drawing(.asrShadow)),
        "standPlans": ArticleFigure("Where to stand together", note: "Sahih al-Bukhari 699 and 727.", .plans(FigurePlans(plans: [
            .init("Two", "The second stands at the imam\u{2019}s right", [.init(0.43, 0.5, 2), .init(0.57, 0.5, 1)]), .init("Three or more", "The imam goes ahead of the row", [.init(0.5, 0.32, 2)] + FigurePlans.row(3, 0.6)),
            .init("A man and a woman", "She stands behind him, a row by herself", [.init(0.5, 0.36, 2), .init(0.5, 0.68, 4)]), .init("Men and women", "Her rows are behind his", [.init(0.5, 0.26, 2)] + FigurePlans.row(5, 0.48) + FigurePlans.row(5, 0.8, 4))], legend: [("The imam", 2), ("Men", 1), ("Women", 4)]))),
        "janazahPlans": ArticleFigure("Where the imam stands", note: "Anas stood so, and said he had seen the Prophet \u{FDFA} do it (Jami\u{2018} at-Tirmidhi 1034). The head is on the right, so the right side is toward the qiblah.", .plans(FigurePlans(plans: [
            .init("For a man", "At his head", [.init(0.5, 0.27, 1, lies: true), .init(0.615, 0.45, 2)] + FigurePlans.row(6, 0.64) + FigurePlans.row(6, 0.84)), .init("For a woman", "At her middle", [.init(0.5, 0.27, 1, lies: true), .init(0.5, 0.45, 2)] + FigurePlans.row(6, 0.64) + FigurePlans.row(6, 0.84))], legend: [("The imam", 2), ("The rows behind him", 1)]))),

        // Fasting
        "whiteDays": ArticleFigure("The white days", note: "The 13th, 14th and 15th, whose nights the full moon lights (Sunan an-Nasa\u{2019}i 2420).", .dots(FigureDots(groups: [.init("", 12, 7), .init("", 3, 2), .init("", 15, 7)], across: 10, legend: [("The 13th, 14th and 15th", 2), ("The rest of the month", 7)]))),
        "shawwalSix": ArticleFigure("Thirty-six days, a whole year", note: "Each good deed counts as ten, so 30 and 6 make 360 (Sunan Ibn Majah 1715, Sahih Muslim 1164).", .share(FigureShare(parts: [.init("Ramadan", 300, "30 days, counted as 300", 2), .init("Six of Shawwal", 60, "6 days, counted as 60", 5)]))),
        "qadrMonths": ArticleFigure("One night against a lifetime", note: "The Night of Decree is better than a thousand months (Quran 97:3). In Ramadan\u{2019}s last ten nights, the odd ones above all (Sahih al-Bukhari 2017).", .bars(FigureBars(bars: [
            .init("A thousand months", 83.33, "83 years and 4 months", 2), .init("A life of seventy years", 70, "70 years", 7)]))),
        "itikafAsk": ArticleFigure("May you leave the masjid?", note: "A woman whose bleeding begins leaves, and whoever is too ill to stay may.", .ask(FigureAsk(questions: [
            .init("The toilet, a ghusl, food no one can bring?", "Yes", "Go, then come back", paint: 5, on: "No"), .init("Jumuah, held elsewhere?", "Yes", "Go, then come back", paint: 5, on: "No"), .init("Did you set it as a condition at the start?", "Yes", "Go", "A sick person, a funeral", paint: 2, on: "No")], end: "Stay", endNote: "Leaving without need ends it", endPaint: 1))),

        // Giving
        "fitrFor": ArticleFigure("Whom you give for", note: "One sa\u{2018} for each of them (Sahih al-Bukhari 1503).", .reach(FigureReach(rings: [
            .init("Yourself", "with food beyond the day and night of Eid", 5), .init("Your wife and children", "young or old; born before the last sunset", 1), .init("All whom you support", "your dependents", 3), .init("A child not yet born", "recommended, not a duty", 7)]))),
        "zakahMentions": ArticleFigure("Where the Quran says zakah", note: "The ayahs in each of the 114 surahs that say the word, most of them beside the prayer.", .mentions(FigureMentions("zakah", 5))),
        "salahMentions": ArticleFigure("Where the Quran speaks of the prayer", note: "The ayahs in each of the 114 surahs that say salah, meaning the prayer.", .mentions(FigureMentions("salah", 1))),
        "hajjMentions": ArticleFigure("Where the Quran speaks of Hajj", note: "The ayahs that say the word. Most stand in al-Baqarah, with its rites.", .mentions(FigureMentions("hajj", 2))),

        // The testimony and the five
        "tashahhudDay": ArticleFigure("Nine times a day at least", note: "The testimony is said in every tashahhud of the five prayers (Sahih al-Bukhari 831).", .dots(FigureDots(groups: [.init("Fajr", 1, 3), .init("Dhuhr", 2, 2), .init("Asr", 2, 0), .init("Maghrib", 2, 6), .init("Isha", 2, 4)], across: 9))),
        "fiveWeight": ArticleFigure("What holds the building up", note: "As the article sets them out; every one of the five is a pillar.", .stack(FigureStack(levels: [
            .init("Hajj", "Once in a life, if able", says: "5", paint: 0), .init("Zakah and the fast", "On all on whom they fall", says: "3, 4", paint: 2), .init("The prayer", "Between a person and disbelief (Sahih Muslim 82)", says: "2", paint: 3), .init("The testimony", "Without it nothing else is accepted", says: "1", paint: 5)]))),
        "islamWipes": ArticleFigure("What wipes away the past", note: "Told to Amr ibn al-As when he came to accept Islam (Sahih Muslim 121).", .split(FigureSplit(root: "All that came before it", branches: [
            .init("Islam", "", ["for whoever enters it"], 5), .init("Hijrah", "", ["for whoever leaves home for Allah"], 1), .init("Hajj", "", ["for whoever performs it"], 2)]))),
        "owedToPeople": ArticleFigure("When someone else was wronged", note: "Let him ask pardon before a Day with no money, only deeds (Sahih al-Bukhari 2449).", .overlap(FigureOverlap(left: .init("Between you and Allah", ["Nothing more is owed"], 1), both: ["Stop at once", "Regret it", "Resolve not to return"], right: .init("Against a person", ["Give back what was taken", "Ask their pardon"], 0)))),

        // The masjids
        "kabahParts": ArticleFigure("The Ka\u{2018}bah and its parts", note: "Seen from the east. The covering is changed every year, and about six cubits of the Hijr were part of the House (Sahih Muslim 1333).", .drawing(.kabahParts)),
        "nabawiPlan": ArticleFigure("The Prophet\u{2019}s masjid as it was", note: "Drawn from the reports, not from a survey. \u{201C}Between my house and my pulpit there is a garden of the gardens of Paradise\u{201D} (Sahih al-Bukhari 1196).", .drawing(.nabawiPlan)),
        "aqsaPlan": ArticleFigure("All of it is al-Masjid al-Aqsa", note: "The walls are drawn to scale, about 144,000 square metres within them; the buildings are placed by eye.", .drawing(.aqsaPlan)),
        "firstQiblah": ArticleFigure("Ten years in Madinah, two qiblahs", note: "Sixteen or seventeen months toward al-Aqsa (Sahih al-Bukhari 399), then toward the Ka\u{2018}bah (Quran 2:144).", .share(FigureShare(parts: [
            .init("Toward al-Aqsa", 16.5, "16 or 17 months", 2), .init("Toward the Ka\u{2018}bah", 103.5, "the rest of the ten years", 1)]))),
        "masjidYears": ArticleFigure("The first two were forty years apart", note: "Which was built first? The Sacred Masjid. Then? Al-Aqsa, forty years after (Sahih al-Bukhari 3366). No date is given for either.", .split(FigureSplit(root: "Three masjids to travel for", branches: [
            .init("Al-Haram", "The first on earth", ["The qiblah", "Hajj and umrah"], 1), .init("An-Nabawi", "622 CE", ["Built by him \u{FDFA}", "The Rawdah"], 5), .init("Al-Aqsa", "The second on earth", ["The first qiblah", "The Night Journey"], 2)]))),
    ]
}
#endif
