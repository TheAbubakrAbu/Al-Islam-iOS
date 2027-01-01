import SwiftUI

// Chapter 8 of the Arabic Grammar course, Reading the Quran: its lessons as data (GrammarLessonModel.swift).
// Only this chapter's lessons are written here; `ArabicGrammarTopic.lesson` reads every chapter's.
//
// The two lessons are the old Al-Faatiha and Grammar Stats pages rewritten (2026-12-13): Al-Faatiha
// takes one step per ayah, every word of it a part with its job and every word explained beside its
// Arabic; the counts are QuranGrammarCounts, untouched (UnitTests/GrammarNumbersTests). Every Quran
// quote is the Hafs text at its reference (Scripts/verify_grammar_quotes.py).

extension ArabicGrammarTopic {
    var chapter8Lesson: GrammarLesson? {
        switch self {
        case .faatiha: return GrammarCh8.faatiha
        case .inNumbers: return GrammarCh8.inNumbers
        default: return nil
        }
    }
}

private enum GrammarCh8 {
    private typealias Counts = QuranGrammarCounts
    private typealias Row = GrammarCountChart.Row

    // MARK: - Al-Faatiha, Word by Word

    static let faatiha = GrammarLesson(
        topic: .faatiha,
        summary: String(localized: "The Opening parsed in full: for every word, what it is, what it does, and which ending shows it."),
        buildsOn: [.attachedPronouns, .verbal, .idaafah, .adjectives],
        terms: [
            GrammarTerm(id: "mutaallaq", arabic: "مُتَعَلَّق", english: String(localized: "What it hangs on"),
                        gloss: String(localized: "the verb or noun, often unsaid, that a harf of jarr and its noun belong to"),
                        reading: "mutaʿallaq"),
            GrammarTerm(id: "mahall", arabic: "مَحَلّ", english: String(localized: "In the place of"),
                        gloss: String(localized: "the case a fixed word stands in without showing it: iyyaaka is in the place of the a-case"),
                        reading: "maḥall"),
        ],
        alsoUsed: ["iraab", "noun", "verb", "harf", "mabnee", "murab", "raf", "nasb", "jarr", "harf-jarr", "subject", "predicate",
                   "doer", "object", "mustatir", "munfasil", "ism-mawsool", "mudaaf", "mudaaf-ilayhi", "naat", "badal", "stand-in-doer",
                   "ism-mafool", "amr", "naaqis", "mazeed", "sound-plural"],
        idea: [
            .text(String(localized: "Parsing (إِعۡرَاب) is saying, for every word, what it is and what it is doing. Al-Faatiha is the place to start: you recite it in every rak\u{2018}ah, at least seventeen times a day, and its seven ayahs hold most of what this course teaches.")),
            .text(String(localized: "Ask four questions of every word. What kind of word is it: a noun, a verb or a harf? What job does it do in its sentence? Is its ending fixed (مَبۡنِيّ) or does it change (مُعۡرَب)? If it changes, which ending is it, and what caused it?")),
            .formula([.verb, .doer, .object]),
        ],
        steps: [
            GrammarStep(
                title: String(localized: "The four questions, worked"),
                look: String(localized: "Kind, job, case and the sign that shows it, for each word."),
                items: [
                    .example(.quran(arabic: "وَوَرِثَ سُلَيۡمَٰنُ دَاوُۥدَ", reference: "27:16",
                                    parts: [.plain("وَ"), .job("وَرِثَ", .verb), .job("سُلَيۡمَٰنُ", .doer, ending: "نُ"), .job("دَاوُۥدَ", .object, ending: "دَ")],
                                    translation: String(localized: "And {doer|Sulaymaan} {verb|inherited} from {object|Daawood}."),
                                    reading: "wa-waritha sulaymānu dāwūd",
                                    why: String(localized: "Sulaymaanu ends in a damma, so he is the doer, the one who inherits; Daawooda in a fatha, the one done to. Neither takes tanween: both are foreign names."))),
                    .figure(.iraab([
                        .init(arabic: "وَ", kind: String(localized: "harf"), job: String(localized: "and"), state: String(localized: "fixed"), sign: ""),
                        .init(arabic: "وَرِثَ", kind: String(localized: "verb"), job: String(localized: "verb"), state: String(localized: "fixed"), sign: ""),
                        .init(arabic: "سُلَيۡمَٰنُ", kind: String(localized: "noun"), job: String(localized: "doer"), state: String(localized: "u-case"), sign: String(localized: "damma")),
                        .init(arabic: "دَاوُۥدَ", kind: String(localized: "noun"), job: String(localized: "object"), state: String(localized: "a-case"), sign: String(localized: "fatha")),
                    ])),
                    .text(String(localized: "Wa and waritha are fixed (مَبۡنِيّ): their endings stay the same whatever their job. In the ayahs that follow, where the scholars of i\u{2018}raab give two common analyses of a word, the first named is the more common.")),
                ],
                check: GrammarCheck(prompt: String(localized: "Why is Sulaymaanu the doer?"),
                                    arabic: "وَوَرِثَ سُلَيۡمَٰنُ دَاوُۥدَ", reference: "27:16",
                                    choices: [String(localized: "It ends in a damma: the u-case"), String(localized: "It comes first"), String(localized: "It has no tanween")],
                                    answer: 0,
                                    explain: String(localized: "{doer|Sulaymaanu} is in the u-case, the doer\u{2019}s case; {object|Daawooda} is in the a-case, the object\u{2019}s."))),
            GrammarStep(
                title: String(localized: "Ayah 1: Bismillaah"),
                look: String(localized: "A harf of jarr, then three nouns in the i-case."),
                items: [
                    .example(.quran(arabic: "بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ", reference: "1:1",
                                    parts: [.job("بِسۡمِ", .majroor), .job("ٱللَّهِ", .muDaafIlayhi), .job("ٱلرَّحۡمَٰنِ", .adjective, ending: "نِ"),
                                            .job("ٱلرَّحِيمِ", .adjective, ending: "مِ")],
                                    translation: String(localized: "{majroor|In the name} of {muDaafIlayhi|Allah}, {adjective|the Entirely Merciful}, {adjective|the Especially Merciful}."),
                                    reading: "bismi llāhi r-raḥmāni r-raḥīm",
                                    why: String(localized: "Bismi llaah needs something to hang on, a verb or noun left unsaid: I begin, or I recite."))),
                    .words([
                        GrammarWord(arabic: "بِسۡمِ", reading: "bismi", english: String(localized: "Bi, a harf of jarr, and ism, a noun in the i-case after it: tied to an unsaid verb, I begin"), role: .majroor),
                        GrammarWord(arabic: "ٱللَّهِ", reading: "llāhi", english: String(localized: "The second noun after ism, so in the i-case: the name of Allah"), role: .muDaafIlayhi),
                        GrammarWord(arabic: "ٱلرَّحۡمَٰنِ", reading: "r-raḥmāni", english: String(localized: "An adjective of Allah, so in the i-case like Him"), ending: "نِ", role: .adjective),
                        GrammarWord(arabic: "ٱلرَّحِيمِ", reading: "r-raḥīm", english: String(localized: "A second adjective of Allah, in the i-case"), ending: "مِ", role: .adjective),
                    ]),
                ],
                check: GrammarCheck(prompt: String(localized: "Why is ar-raHmaani in the i-case?"),
                                    arabic: "بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ", reference: "1:1",
                                    choices: [String(localized: "It describes Allah, who is in the i-case"), String(localized: "A harf of jarr comes right before it"), String(localized: "It is the subject")],
                                    answer: 0,
                                    explain: String(localized: "An adjective takes the case of the noun it describes: {muDaafIlayhi|Allah} is in the i-case, so {adjective|ar-raHmaan} is too."))),
            GrammarStep(
                title: String(localized: "Ayah 2: Al-Hamdu lillaah"),
                look: String(localized: "A nominal sentence: what is spoken of, and what is said of it."),
                items: [
                    .example(.quran(arabic: "ٱلۡحَمۡدُ لِلَّهِ رَبِّ ٱلۡعَٰلَمِينَ", reference: "1:2",
                                    parts: [.job("ٱلۡحَمۡدُ", .subject, ending: "دُ"), .job("لِلَّهِ", .predicate), .job("رَبِّ", .adjective), .job("ٱلۡعَٰلَمِينَ", .muDaafIlayhi, ending: "ينَ")],
                                    translation: String(localized: "{subject|All praise} is due {predicate|to Allah}, {adjective|Lord} of {muDaafIlayhi|the worlds}."),
                                    reading: "al-ḥamdu li-llāhi rabbi l-ʿālamīn",
                                    why: String(localized: "Al-Hamdu is what is spoken of, and lillaah is what is said of it."))),
                    .words([
                        GrammarWord(arabic: "ٱلۡحَمۡدُ", reading: "al-ḥamdu", english: String(localized: "The subject, in the u-case with a damma"), ending: "دُ", role: .subject),
                        GrammarWord(arabic: "لِلَّهِ", reading: "li-llāhi", english: String(localized: "Li, a harf of jarr, and Allah in the i-case: together the predicate"), role: .predicate),
                        GrammarWord(arabic: "رَبِّ", reading: "rabbi", english: String(localized: "An adjective of Allah (a substitute in another analysis), in the i-case, and the first noun of an idaafah"), role: .adjective),
                        GrammarWord(arabic: "ٱلۡعَٰلَمِينَ", reading: "l-ʿālamīn", english: String(localized: "The second noun after rabb, in the i-case with a yaa, like a sound masculine plural"), ending: "ينَ", role: .muDaafIlayhi),
                    ]),
                ],
                check: GrammarCheck(prompt: String(localized: "Which word is the subject?"),
                                    arabic: "ٱلۡحَمۡدُ لِلَّهِ رَبِّ ٱلۡعَٰلَمِينَ", reference: "1:2",
                                    choices: ["ٱلۡحَمۡدُ", "لِلَّهِ", "رَبِّ"],
                                    answer: 0,
                                    explain: String(localized: "{subject|Al-Hamdu}, in the u-case, is what is spoken of; {predicate|lillaah} is what is said of it."))),
            GrammarStep(
                title: String(localized: "Ayah 3: Ar-RaHmaan ar-RaHeem"),
                look: String(localized: "Two adjectives that reach back across the ayah\u{2019}s end."),
                items: [
                    .example(.quran(arabic: "ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ", reference: "1:3",
                                    parts: [.job("ٱلرَّحۡمَٰنِ", .adjective, ending: "نِ"), .job("ٱلرَّحِيمِ", .adjective, ending: "مِ")],
                                    translation: String(localized: "{adjective|The Entirely Merciful}, {adjective|the Especially Merciful}."),
                                    reading: "ar-raḥmāni r-raḥīm",
                                    why: String(localized: "Both still describe Allah from ayah 2, so they keep His i-case across the ayah\u{2019}s end."))),
                    .words([
                        GrammarWord(arabic: "ٱلرَّحۡمَٰنِ", reading: "ar-raḥmāni", english: String(localized: "An adjective of Allah in the ayah before, in the i-case"), ending: "نِ", role: .adjective),
                        GrammarWord(arabic: "ٱلرَّحِيمِ", reading: "r-raḥīm", english: String(localized: "A second adjective, in the i-case"), ending: "مِ", role: .adjective),
                    ]),
                ],
                check: GrammarCheck(prompt: String(localized: "Which word do these two adjectives describe?"),
                                    arabic: "ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ", reference: "1:3",
                                    choices: [String(localized: "Allah, in ayah 2"), String(localized: "Al-Hamdu, praise"), String(localized: "Al-\u{2018}aalameen, the worlds")],
                                    answer: 0,
                                    explain: String(localized: "They describe Allah in lillaah, which is in the i-case, so {adjective|both} are in the i-case too."))),
            GrammarStep(
                title: String(localized: "Ayah 4: Maaliki yawmi d-deen"),
                look: String(localized: "Three nouns in a chain of idaafah."),
                items: [
                    .example(.quran(arabic: "مَٰلِكِ يَوۡمِ ٱلدِّينِ", reference: "1:4",
                                    parts: [.job("مَٰلِكِ", .adjective), .job("يَوۡمِ", .muDaafIlayhi, ending: "مِ"), .job("ٱلدِّينِ", .muDaafIlayhi, ending: "نِ")],
                                    translation: String(localized: "{adjective|Sovereign} of the {muDaafIlayhi|Day} of {muDaafIlayhi|Recompense}."),
                                    reading: "māliki yawmi d-dīn",
                                    why: String(localized: "Only the last noun has al; the first two are made definite by what follows them."))),
                    .words([
                        GrammarWord(arabic: "مَٰلِكِ", reading: "māliki", english: String(localized: "Another adjective of Allah, in the i-case, and the first noun of an idaafah"), role: .adjective),
                        GrammarWord(arabic: "يَوۡمِ", reading: "yawmi", english: String(localized: "The second noun after maalik, in the i-case, and a first noun in its turn"), ending: "مِ", role: .muDaafIlayhi),
                        GrammarWord(arabic: "ٱلدِّينِ", reading: "d-dīn", english: String(localized: "The second noun after yawm, in the i-case"), ending: "نِ", role: .muDaafIlayhi),
                    ]),
                ],
                check: GrammarCheck(prompt: String(localized: "Maalik and yawm have no al. What makes them definite?"),
                                    arabic: "مَٰلِكِ يَوۡمِ ٱلدِّينِ", reference: "1:4",
                                    choices: [String(localized: "The noun after each, in an idaafah"), String(localized: "Their tanween"), String(localized: "Nothing: they stay indefinite")],
                                    answer: 0,
                                    explain: String(localized: "Each is the first noun of an idaafah: the Day of {muDaafIlayhi|the Recompense} makes yawm definite, and the definite yawm does the same for maalik."))),
            GrammarStep(
                title: String(localized: "Ayah 5: Iyyaaka na\u{2018}budu"),
                look: String(localized: "The object comes first, to mean You alone."),
                items: [
                    .example(.quran(arabic: "إِيَّاكَ نَعۡبُدُ وَإِيَّاكَ نَسۡتَعِينُ", reference: "1:5",
                                    parts: [.job("إِيَّاكَ", .object), .job("نَعۡبُدُ", .verb, ending: "دُ"), .plain("وَ"), .job("إِيَّاكَ", .object), .job("نَسۡتَعِينُ", .verb, ending: "نُ")],
                                    translation: String(localized: "It is {object|You} we {verb|worship} and {object|You} we {verb|ask for help}."),
                                    reading: "iyyāka naʿbudu wa-iyyāka nastaʿīn",
                                    why: String(localized: "The object normally comes after its verb; brought before it, it limits: You and no one else. Na\u{2018}budu iyyaaka would only say we worship You."))),
                    .words([
                        GrammarWord(arabic: "إِيَّاكَ", reading: "iyyāka", english: String(localized: "A detached pronoun, fixed, in the place of the a-case: the object, brought first to mean You alone"), role: .object),
                        GrammarWord(arabic: "نَعۡبُدُ", reading: "naʿbudu", english: String(localized: "A present verb, in the u-case; its doer is a hidden we"), ending: "دُ", role: .verb),
                        GrammarWord(arabic: "وَإِيَّاكَ", reading: "wa-iyyāka", english: String(localized: "Wa joins the two sentences; iyyaaka is again the object brought first"), role: .object),
                        GrammarWord(arabic: "نَسۡتَعِينُ", reading: "nastaʿīnu", english: String(localized: "A present verb of Form X, in the u-case; its doer is a hidden we"), ending: "نُ", role: .verb),
                    ]),
                ],
                check: GrammarCheck(prompt: String(localized: "Why does iyyaaka come before its verb?"),
                                    arabic: "إِيَّاكَ نَعۡبُدُ وَإِيَّاكَ نَسۡتَعِينُ", reference: "1:5",
                                    choices: [String(localized: "To mean You alone"), String(localized: "An object always comes first"), String(localized: "It is the doer")],
                                    answer: 0,
                                    explain: String(localized: "{object|Iyyaaka} brought ahead of {verb|na\u{2018}budu} limits the worship to Allah: You, and no one else."))),
            GrammarStep(
                title: String(localized: "Ayah 6: Ihdina S-SiraaT"),
                look: String(localized: "A command with two objects."),
                items: [
                    .example(.quran(arabic: "ٱهۡدِنَا ٱلصِّرَٰطَ ٱلۡمُسۡتَقِيمَ", reference: "1:6",
                                    parts: [.job("ٱهۡدِنَا", .verb), .job("ٱلصِّرَٰطَ", .object, ending: "طَ"), .job("ٱلۡمُسۡتَقِيمَ", .adjective, ending: "مَ")],
                                    translation: String(localized: "{verb|Guide us} to {adjective|the straight} {object|path}."),
                                    reading: "ihdinā ṣ-ṣirāṭa l-mustaqīm",
                                    why: String(localized: "Ihdi is the command of hadaa, to guide, which ends in a weak letter; the command drops it. Said to Allah, a command is a supplication."))),
                    .words([
                        GrammarWord(arabic: "ٱهۡدِنَا", reading: "ihdinā", english: String(localized: "A command, fixed on dropping its weak last letter; its doer is a hidden you, and -naa (us) its first object"), role: .verb),
                        GrammarWord(arabic: "ٱلصِّرَٰطَ", reading: "ṣ-ṣirāṭa", english: String(localized: "The second object, in the a-case"), ending: "طَ", role: .object),
                        GrammarWord(arabic: "ٱلۡمُسۡتَقِيمَ", reading: "l-mustaqīm", english: String(localized: "An adjective of aS-SiraaT, in the a-case like it"), ending: "مَ", role: .adjective),
                    ]),
                ],
                check: GrammarCheck(prompt: String(localized: "How many objects does ihdi take here?"),
                                    arabic: "ٱهۡدِنَا ٱلصِّرَٰطَ ٱلۡمُسۡتَقِيمَ", reference: "1:6",
                                    choices: [String(localized: "One"), String(localized: "Two: -naa and aS-SiraaT")],
                                    answer: 1,
                                    explain: String(localized: "Guide us (-naa) to the path ({object|aS-SiraaTa}): hadaa takes two objects."))),
            GrammarStep(
                title: String(localized: "Ayah 7: SiraaTa lladheena"),
                look: String(localized: "The same \u{2018}alayhim twice, with two jobs."),
                items: [
                    .example(.quran(arabic: "صِرَٰطَ ٱلَّذِينَ أَنۡعَمۡتَ عَلَيۡهِمۡ", reference: "1:7",
                                    parts: [.focus("صِرَٰطَ", ending: "طَ"), .job("ٱلَّذِينَ", .muDaafIlayhi), .job("أَنۡعَمۡتَ", .verb), .job("عَلَيۡهِمۡ", .majroor)],
                                    translation: String(localized: "The path of {muDaafIlayhi|those} {majroor|upon whom} {verb|You have bestowed favor}."),
                                    reading: "ṣirāṭa lladhīna anʿamta ʿalayhim",
                                    why: String(localized: "SiraaTa stands in for aS-SiraaT in ayah 6 (a badal), so it is in the a-case too."))),
                    .example(.quran(arabic: "غَيۡرِ ٱلۡمَغۡضُوبِ عَلَيۡهِمۡ وَلَا ٱلضَّآلِّينَ", reference: "1:7",
                                    parts: [.focus("غَيۡرِ", ending: "رِ"), .job("ٱلۡمَغۡضُوبِ", .muDaafIlayhi, ending: "بِ"), .job("عَلَيۡهِمۡ", .standInDoer), .plain("وَلَا"),
                                            .job("ٱلضَّآلِّينَ", .muDaafIlayhi)],
                                    translation: String(localized: "Not of {muDaafIlayhi|those} {standInDoer|on whom} anger falls, nor of {muDaafIlayhi|those astray}."),
                                    reading: "ghayri l-maghḍūbi ʿalayhim wa-lā ḍ-ḍāllīn",
                                    why: String(localized: "After an\u{2018}amta, \u{2018}alayhim says on whom; after al-maghDoob it stands in for the doer of a passive."))),
                    .words([
                        GrammarWord(arabic: "صِرَٰطَ", reading: "ṣirāṭa", english: String(localized: "A substitute for aS-SiraaT in ayah 6, in the a-case, and the first noun of an idaafah"), ending: "طَ"),
                        GrammarWord(arabic: "ٱلَّذِينَ", reading: "lladhīna", english: String(localized: "A relative noun, fixed, in the place of the i-case as the second noun"), role: .muDaafIlayhi),
                        GrammarWord(arabic: "أَنۡعَمۡتَ", reading: "anʿamta", english: String(localized: "A past verb; the -ta (You) is its doer. With what follows, the clause of alladheena"), role: .verb),
                        GrammarWord(arabic: "عَلَيۡهِمۡ", reading: "ʿalayhim", english: String(localized: "\u{2018}Alaa, a harf of jarr, and -him in the place of the i-case: tied to an\u{2018}amta"), role: .majroor),
                        GrammarWord(arabic: "غَيۡرِ", reading: "ghayri", english: String(localized: "A substitute for alladheena (an adjective in another analysis), in the i-case, and a first noun"), ending: "رِ"),
                        GrammarWord(arabic: "ٱلۡمَغۡضُوبِ", reading: "l-maghḍūbi", english: String(localized: "The second noun after ghayr, in the i-case: a passive participle, those angered with"), ending: "بِ", role: .muDaafIlayhi),
                        GrammarWord(arabic: "عَلَيۡهِمۡ", reading: "ʿalayhim", english: String(localized: "A harf of jarr and a pronoun, in the place of the u-case: the stand-in doer of al-maghDoob"), role: .standInDoer),
                        GrammarWord(arabic: "وَلَا", reading: "wa-lā", english: String(localized: "Wa joins; laa stresses the not already in ghayr")),
                        GrammarWord(arabic: "ٱلضَّآلِّينَ", reading: "ḍ-ḍāllīn", english: String(localized: "Joined to al-maghDoob, so in the i-case, with a yaa: a sound masculine plural"), role: .muDaafIlayhi),
                    ]),
                ],
                check: GrammarCheck(prompt: String(localized: "\u{2018}Alayhim comes twice. What does the second one do?"),
                                    arabic: "غَيۡرِ ٱلۡمَغۡضُوبِ عَلَيۡهِمۡ وَلَا ٱلضَّآلِّينَ", reference: "1:7",
                                    choices: [String(localized: "It stands in for the doer of al-maghDoob"), String(localized: "It is the doer of an\u{2018}amta"), String(localized: "It is the object")],
                                    answer: 0,
                                    explain: String(localized: "Al-maghDoob is a passive participle, angered with; {standInDoer|\u{2018}alayhim} names who the anger falls on, in the doer\u{2019}s place."))),
        ],
        remember: [
            String(localized: "Ask four questions of every word: its kind, its job, fixed or changing, and which ending and why."),
            String(localized: "A chain of idaafah makes the first nouns definite without al: maaliki yawmi d-deen."),
            String(localized: "An object brought first limits: iyyaaka na\u{2018}budu, You alone we worship."),
            String(localized: "A fixed word still has a case, in its place: iyyaaka, alladheena, \u{2018}alayhim."),
        ])

    // MARK: - Grammar Stats

    static let inNumbers = GrammarLesson(
        topic: .inNumbers,
        summary: String(localized: "The Quran\u{2019}s grammar counted: nouns by ending, verbs by tense, the present by mood, the verb forms, and the jobs of maa."),
        buildsOn: [.endings, .moods, .verbForms, .negation],
        terms: [],
        alsoUsed: ["raf", "nasb", "jarr", "jazm", "maadee", "mudaari", "amr", "mujarrad", "mazeed", "harf-jarr", "idaafah", "nafy"],
        idea: [
            .text(String(localized: "Count every word of the Quran by its kind and its ending, and a few rules turn out to carry most of it: the i-case is the commonest ending, two verbs in three are Form I, and two present verbs in three are in the u-case.")),
            .text(String(localized: "Every figure is from the Quranic Arabic Corpus (revised edition), which tags every word of the Quran with its kind, its ending and its verb form, one part of a word at a time: wa-qāla counts once, as a verb. It counts \(Counts.words.formatted()) words to this muṣḥaf\u{2019}s \(Counts.mushafWords.formatted()), because it joins and splits a few words differently. About a thousand of its endings are put right here from two books of iʿrāb, so other counts can differ.")),
        ],
        steps: [
            GrammarStep(
                title: String(localized: "Nouns by ending"),
                look: String(localized: "Which case do the Quran\u{2019}s nouns take most?"),
                items: [
                    .figure(.countChart(
                        title: String(localized: "\(Counts.nounTotal.formatted()) nouns, by their ending"),
                        note: String(localized: "The i-case leads, at \(Counts.percent(Counts.nouns.jarr, of: Counts.nounTotal)): every harf of jarr makes one, and so does every idaafah."),
                        rows: [
                            Row(id: "jarr", label: "\(String(localized: "The i-case")) (مَجۡرُور)", count: Counts.nouns.jarr),
                            Row(id: "naSb", label: "\(String(localized: "The a-case")) (مَنۡصُوب)", count: Counts.nouns.naSb),
                            Row(id: "raf", label: "\(String(localized: "The u-case")) (مَرۡفُوع)", count: Counts.nouns.raf),
                        ],
                        total: Counts.nounTotal,
                        emphasized: 1)),
                    .example(.quran(arabic: "لَا تُفۡسِدُواْ فِي ٱلۡأَرۡضِ", reference: "2:11",
                                    parts: [.plain("لَا"), .job("تُفۡسِدُواْ", .verb), .job("فِي", .harf), .job("ٱلۡأَرۡضِ", .majroor, ending: "ضِ")],
                                    translation: String(localized: "Do not {verb|cause corruption} {harf|on} {majroor|the earth}."),
                                    reading: "lā tufsidū fī l-arḍ",
                                    why: String(localized: "Al-arD is in the i-case after the harf fee."))),
                    .example(.quran(arabic: "مُّحَمَّدٞ رَّسُولُ ٱللَّهِ", reference: "48:29",
                                    parts: [.job("مُّحَمَّدٞ", .subject), .job("رَّسُولُ", .muDaaf), .job("ٱللَّهِ", .muDaafIlayhi)],
                                    translation: String(localized: "{subject|Muhammad} is {muDaaf|the Messenger} of {muDaafIlayhi|Allah}."),
                                    reading: "muḥammadun rasūlu llāh",
                                    why: String(localized: "Allah is in the i-case, the second noun of an idaafah."))),
                    .text(String(localized: "Found an i-case? Look before it: a harf of jarr, or the noun it completes in an idaafah. If neither is there, it follows a noun already in the i-case, as its adjective, its substitute, or a word joined to it by wa.")),
                ],
                check: GrammarCheck(prompt: String(localized: "Which ending is the commonest on the Quran\u{2019}s nouns?"),
                                    choices: [String(localized: "The u-case"), String(localized: "The a-case"), String(localized: "The i-case")],
                                    answer: 2,
                                    explain: String(localized: "The i-case: every harf of jarr and every idaafah makes one."))),
            GrammarStep(
                title: String(localized: "Verbs by tense"),
                look: String(localized: "Past, present and command, side by side."),
                items: [
                    .figure(.countChart(
                        title: String(localized: "\(Counts.verbTotal.formatted()) verbs, by tense"),
                        note: String(localized: "Past and present are close to even. The command is about one verb in ten (\(Counts.percent(Counts.verbs.command, of: Counts.verbTotal))), many of them Allah\u{2019}s own commands: say, establish the prayer, fear Allah."),
                        rows: [
                            Row(id: "past", label: String(localized: "grammar.past", defaultValue: "Past"), count: Counts.verbs.past),
                            Row(id: "present", label: String(localized: "grammar.present", defaultValue: "Present"), count: Counts.verbs.present),
                            Row(id: "command", label: String(localized: "grammar.command", defaultValue: "Command"), count: Counts.verbs.command),
                        ],
                        total: Counts.verbTotal,
                        emphasized: nil)),
                ],
                check: GrammarCheck(prompt: String(localized: "Which kind of verb is about one in ten?"),
                                    // The same three names as the rows above (plain "Command" is the lam of command).
                                    choices: [String(localized: "grammar.past", defaultValue: "Past"),
                                              String(localized: "grammar.present", defaultValue: "Present"),
                                              String(localized: "grammar.command", defaultValue: "Command")],
                                    answer: 2,
                                    explain: String(localized: "The command, many of them Allah\u{2019}s own: say, establish the prayer, fear Allah."))),
            GrammarStep(
                title: String(localized: "The present\u{2019}s moods"),
                look: String(localized: "Most present verbs have nothing before them to change them."),
                items: [
                    .figure(.countChart(
                        title: String(localized: "\(Counts.verbs.present.formatted()) present verbs, by mood"),
                        note: String(localized: "Two in three (\(Counts.percent(Counts.moods.raf, of: Counts.verbs.present))) are in the u-case, with nothing before them to change them. The stop is a little ahead of the a-case."),
                        rows: [
                            Row(id: "raf", label: "\(String(localized: "The u-case")) (مَرۡفُوع)", count: Counts.moods.raf),
                            Row(id: "jazm", label: "\(String(localized: "The stop")) (مَجۡزُوم)", count: Counts.moods.jazm),
                            Row(id: "naSb", label: "\(String(localized: "The a-case")) (مَنۡصُوب)", count: Counts.moods.naSb),
                        ],
                        total: Counts.verbs.present,
                        emphasized: nil)),
                    .example(.quran(arabic: "لَمۡ يَلِدۡ وَلَمۡ يُولَدۡ", reference: "112:3",
                                    parts: [.job("لَمۡ", .harf), .job("يَلِدۡ", .verb), .plain("وَ"), .job("لَمۡ", .harf), .job("يُولَدۡ", .verb)],
                                    translation: String(localized: "He {harf|neither} {verb|begets} {harf|nor} {verb|is born}."),
                                    reading: "lam yalid wa-lam yūlad",
                                    why: String(localized: "The stop after lam, on both verbs."))),
                    .example(.quran(arabic: "لَا تَحۡزَنۡ إِنَّ ٱللَّهَ مَعَنَا", reference: "9:40",
                                    parts: [.job("لَا", .harf), .job("تَحۡزَنۡ", .verb, ending: "نۡ"), .job("إِنَّ", .harf), .job("ٱللَّهَ", .innaNoun), .job("مَعَنَا", .innaPredicate)],
                                    translation: String(localized: "Do {harf|not} {verb|grieve}; {harf|indeed}, {innaNoun|Allah} is {innaPredicate|with us}."),
                                    reading: "lā taḥzan inna llāha maʿanā",
                                    why: String(localized: "The stop after the laa that forbids."))),
                    .example(.quran(arabic: "إِن تَنصُرُواْ ٱللَّهَ يَنصُرۡكُمۡ", reference: "47:7",
                                    parts: [.job("إِن", .harf), .job("تَنصُرُواْ", .condition), .plain("ٱللَّهَ"), .job("يَنصُرۡكُمۡ", .answer)],
                                    translation: String(localized: "{harf|If} {condition|you support} Allah, {answer|He will support you}."),
                                    reading: "in tanṣurū llāha yanṣurkum",
                                    why: String(localized: "The stop after in, if, on both verbs: tanSuroo drops its noon for it."))),
                    .text(String(localized: "The stop comes after lam and lammaa, after the laa that forbids and the li- of command, and on the verbs of an if-sentence. The a-case comes after an, lan, kay, Hattaa and the li- of purpose.")),
                ],
                check: GrammarCheck(prompt: String(localized: "Most present verbs in the Quran are in which mood?"),
                                    choices: [String(localized: "The u-case"), String(localized: "The a-case"), String(localized: "The stop")],
                                    answer: 0,
                                    explain: String(localized: "The u-case, about two in three: with nothing before it, a present verb keeps its damma."))),
            GrammarStep(
                title: String(localized: "The verb forms"),
                look: String(localized: "Form I carries most of the Quran\u{2019}s verbs."),
                items: [
                    .figure(.countChart(
                        title: String(localized: "The verb forms, the commonest first"),
                        note: String(localized: "Form I alone is \(Counts.percent(Counts.formOne, of: Counts.verbTotal)) of every verb, \(Counts.formOne.formatted()) of \(Counts.verbTotal.formatted()). Form IV comes next, then II and VIII. No three-letter verb in the Quran goes past Form X."),
                        rows: Counts.forms.map { entry in
                            Row(id: entry.form,
                                label: entry.form == "four" ? String(localized: "Four-letter roots") : String(localized: "Form \(entry.form)"),
                                count: entry.count)
                        },
                        total: Counts.verbTotal,
                        emphasized: 1)),
                    .example(.quran(arabic: "يَوۡمَ تَبۡيَضُّ وُجُوهٞ وَتَسۡوَدُّ وُجُوهٞ", reference: "3:106",
                                    parts: [.job("يَوۡمَ", .timePlaceObject), .job("تَبۡيَضُّ", .verb), .job("وُجُوهٞ", .doer), .plain("وَ"), .job("تَسۡوَدُّ", .verb), .job("وُجُوهٞ", .doer)],
                                    translation: String(localized: "{timePlaceObject|On the Day} {doer|faces} {verb|will turn white} and {doer|faces} {verb|will turn black}."),
                                    reading: "yawma tabyaḍḍu wujūhun wa-taswaddu wujūh",
                                    why: String(localized: "Form IX twice here, and a third time, iswaddat, later in the same ayah."))),
                    .example(.quran(arabic: "وَٱبۡيَضَّتۡ عَيۡنَاهُ مِنَ ٱلۡحُزۡنِ", reference: "12:84",
                                    parts: [.plain("وَ"), .job("ٱبۡيَضَّتۡ", .verb), .job("عَيۡنَاهُ", .doer), .plain("مِنَ"), .plain("ٱلۡحُزۡنِ")],
                                    translation: String(localized: "And his {doer|eyes} {verb|turned white} from grief."),
                                    reading: "wa-byaḍḍat ʿaynāhu mina l-ḥuzn",
                                    why: String(localized: "Ya\u{2018}qoob, grieving over Yoosuf: the last of the five."))),
                    .text(String(localized: "Form IX has just two verbs in the whole Quran, ibyaDDa (to turn white) and iswadda (to turn black), five times in all: three in 3:106, one in 3:107, and 12:84. Both are colors, the meaning Form IX keeps to. Words like muswadd (blackened, 16:58) and mudhaammataan (dark green, 55:64, from the rarer Form XI) are nouns made from color verbs, not verbs. Four-letter roots have forms of their own: zalzala, waswasa and iTma\u{2019}anna are among the 24 verbs of that row, which the corpus files under Forms I and IV.")),
                ],
                check: GrammarCheck(prompt: String(localized: "Which form is the commonest in the Quran?"),
                                    choices: [String(localized: "Form I"), String(localized: "Form IV"), String(localized: "Form X")],
                                    answer: 0,
                                    explain: String(localized: "Form I, about two verbs in three. Form IV comes next."))),
            GrammarStep(
                title: String(localized: "Maa, one word with many jobs"),
                look: String(localized: "One small word, at least seven jobs."),
                items: [
                    .figure(.countChart(
                        title: String(localized: "Maa, \(Counts.maaTotal.formatted()) times, by its job"),
                        note: String(localized: "One small word, at least seven jobs. The commonest by far is what or whatever, the relative; the corpus counts the maa of wonder (fa maa aSbarahum, 2:175) among them."),
                        rows: Counts.maa.map { entry in
                            Row(id: entry.job.rawValue, label: entry.job.label, count: entry.count)
                        },
                        total: Counts.maaTotal,
                        emphasized: 2)),
                    .text(String(localized: "Negation and Questions shows four of its jobs side by side, with a test for each.")),
                ],
                check: GrammarCheck(prompt: String(localized: "What is maa\u{2019}s commonest job?"),
                                    choices: [String(localized: "Not"), String(localized: "What, whatever (relative)"), String(localized: "A question")],
                                    answer: 1,
                                    explain: String(localized: "What or whatever, the relative: more than half of every maa."))),
        ],
        remember: [
            String(localized: "The i-case is the commonest noun ending: every harf of jarr and every idaafah makes one."),
            String(localized: "Past and present verbs are close to even; the command is about one in ten."),
            String(localized: "Two present verbs in three are in the u-case, with nothing before them to change them."),
            String(localized: "Form I is about two verbs in three; no three-letter verb in the Quran goes past Form X."),
        ])
}

// MARK: - The counts

/// The Quran's grammar counted (Abu, 2026-12-09, from a marhaba! reel, "The Qur'an's grammar in
/// numbers": "lets get all of those right"). Every figure is from the Quranic Arabic Corpus, revised
/// edition, made by Scripts/count_quran_grammar.py. Until 2027-01-01 they matched the reel's. The corpus has
/// 1,026 cases, moods and tenses wrong (Scripts/word_grammar_corrections.tsv), the script now puts them right
/// first, and so the endings and tenses differ from the reel's (12,570 i-case, 9,616 a-case, 8,791 u-case).
/// Forms I and IV always differed: the corpus files the 24 verbs of four-letter roots under them (the
/// reel's Form I is 12,323), the page counts them apart ("four").
enum QuranGrammarCounts {
    // Generated by Scripts/count_quran_grammar.py: 77429 words, 19354 verbs
    static let words = 77429
    /// The words as this app's mushaf writes them (`Ayah.counts`), the figure every other page prints.
    static let mushafWords = 77430
    /// Nouns, names and adjectives with a case, the adverbs of time and place and the question and
    /// condition words left out.
    static let nouns = (jarr: 12424, naSb: 10076, raf: 8476)
    static let verbs = (past: 9160, present: 8324, command: 1870)
    static let moods = (raf: 5667, naSb: 1194, jazm: 1463)
    static let forms: [(form: String, count: Int)] = [
        ("I", 12309),
        ("IV", 3490),
        ("II", 1300),
        ("VIII", 963),
        ("V", 414),
        ("X", 369),
        ("III", 338),
        ("VI", 91),
        ("VII", 51),
        ("four", 24),
        ("IX", 5),
    ]
    // Form IX at: 3:106, 3:106, 3:106, 3:107, 12:84

    /// What maa is doing, in the corpus's own tags (REL, NEG, PREV, INTG, SUB, SUP, COND).
    enum Job: String {
        case relative, not, stopping, question, verbalNoun, extra, condition

        var label: String {
            switch self {
            case .relative: return String(localized: "What, whatever (relative)")
            case .not: return String(localized: "Not")
            case .stopping: return String(localized: "Stops a word working (innamaa)")
            case .question: return String(localized: "What? (question)")
            case .verbalNoun: return String(localized: "Turns a verb into a noun")
            case .extra: return String(localized: "Extra, for weight")
            case .condition: return String(localized: "Whatever (condition)")
            }
        }
    }

    static let maa: [(job: Job, count: Int)] = [
        (.relative, 1475),
        (.not, 705),
        (.stopping, 162),
        (.question, 95),
        (.verbalNoun, 83),
        (.extra, 23),
        (.condition, 22),
    ]

    static var nounTotal: Int { nouns.jarr + nouns.naSb + nouns.raf }
    static var verbTotal: Int { verbs.past + verbs.present + verbs.command }
    static var maaTotal: Int { maa.reduce(0) { $0 + $1.count } }
    static var formOne: Int { forms.first { $0.form == "I" }?.count ?? 0 }
    static var formNine: Int { forms.first { $0.form == "IX" }?.count ?? 0 }

    static func percent(_ part: Int, of whole: Int) -> String {
        (Double(part) / Double(max(whole, 1))).formatted(.percent.precision(.fractionLength(0)))
    }
}
