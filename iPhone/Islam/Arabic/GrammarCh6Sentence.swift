import SwiftUI

// Chapter 6 of the Arabic Grammar course, The Sentence: its lessons as data (GrammarLessonModel.swift).
// Only this chapter's lessons are written here; `ArabicGrammarTopic.lesson` reads every chapter's.
//
// The Nominal Sentence (2026-12-13) is the old nominal-sentence page as a lesson: every Quran quote is
// the Hafs text at its reference (Scripts/verify_grammar_quotes.py).

extension ArabicGrammarTopic {
    var chapter6Lesson: GrammarLesson? {
        switch self {
        case .nominal: return GrammarCh6.nominal
        default: return nil
        }
    }
}

private enum GrammarCh6 {

    // MARK: - The Nominal Sentence

    static let nominal = GrammarLesson(
        topic: .nominal,
        summary: String(localized: "A sentence that opens on a noun: what you talk about and what you say about it, with no word for is."),
        buildsOn: [.endings, .definite],
        terms: [
            GrammarTerm(id: "nominal-sentence", arabic: "جُمۡلَة ٱسۡمِيَّة", english: String(localized: "Nominal sentence"),
                        gloss: String(localized: "a sentence that opens on a noun"), reading: "jumlah ismiyyah"),
            GrammarTerm(id: "subject", arabic: GrammarRole.subject.arabic, english: String(localized: "Subject"),
                        gloss: String(localized: "what you are talking about"), reading: GrammarRole.subject.reading, role: .subject),
            GrammarTerm(id: "predicate", arabic: GrammarRole.predicate.arabic, english: String(localized: "Predicate"),
                        gloss: String(localized: "what you say about it"), reading: GrammarRole.predicate.reading, role: .predicate),
            GrammarTerm(id: "shibh-jumlah", arabic: "شِبۡهُ ٱلۡجُمۡلَةِ", english: String(localized: "Almost a sentence"),
                        gloss: String(localized: "a phrase: a particle with its noun, or a word of time or place with its noun"),
                        reading: "shibh al-jumlah"),
            GrammarTerm(id: "dameer-fasl", arabic: "ضَمِيرُ ٱلۡفَصۡلِ", english: String(localized: "Separating pronoun"),
                        gloss: String(localized: "huwa, hiya or hum between two definite words, to show where the subject ends"),
                        reading: "Dameer al-faSl"),
        ],
        alsoUsed: ["noun", "harf", "raf", "nasb", "tanween"],
        idea: [
            .text(String(localized: "Some Arabic sentences open on a noun. These are nominal sentences (جُمۡلَة ٱسۡمِيَّة), and every one has two parts: the {subject|subject} (مُبۡتَدَأ), what you are talking about, and the {predicate|predicate} (خَبَر), what you say about it.")),
            .formula([.subject, .predicate]),
            .text(String(localized: "Arabic needs no word for is. Put the two parts side by side and the sentence is already whole.")),
            .text(String(localized: "Both parts are in the u-case (مَرۡفُوع): they end in a damma, or in dammatayn when the word has no al.")),
        ],
        steps: [
            GrammarStep(
                title: String(localized: "The two parts"),
                look: String(localized: "Find what the sentence is about, then what it says about it. Listen for the u-sound at the end of each."),
                items: [
                    .example(.quran(arabic: "ٱللَّهُ ٱلصَّمَدُ", reference: "112:2",
                                    parts: [.job("ٱللَّهُ", .subject, ending: "هُ"), .job("ٱلصَّمَدُ", .predicate, ending: "دُ")],
                                    translation: String(localized: "{subject|Allah}, {predicate|the Eternal Refuge}."),
                                    reading: "allaahu S-Samad",
                                    why: String(localized: "Allah is the subject, aS-Samad what is said about Him. Both end in a damma: allaah-u, aS-Samad-u."))),
                    .example(.quran(arabic: "مُّحَمَّدٞ رَّسُولُ ٱللَّهِ", reference: "48:29",
                                    parts: [.job("مُّحَمَّدٞ", .subject, ending: "دٞ"), .job("رَّسُولُ", .predicate, ending: "لُ"), .plain("ٱللَّهِ")],
                                    translation: String(localized: "{subject|Muhammad} is {predicate|the Messenger} of Allah."),
                                    reading: "muHammadur rasoolu llaah",
                                    why: String(localized: "Read it aloud and you hear the u-case twice: muHammad-un, rasool-u. There is no word for is."))),
                ],
                check: GrammarCheck(prompt: String(localized: "Which word is the subject?"),
                                    arabic: "ٱللَّهُ ٱلصَّمَدُ", reference: "112:2",
                                    choices: ["ٱللَّهُ", "ٱلصَّمَدُ"],
                                    answer: 0,
                                    explain: String(localized: "The sentence is about {subject|Allah}; {predicate|aS-Samad, the Eternal Refuge,} is what it says about Him."))),
            GrammarStep(
                title: String(localized: "Three kinds of predicate"),
                look: String(localized: "A predicate is a single word, a phrase, or a whole sentence."),
                items: [
                    .text(String(localized: "The phrase is a particle of jarr with its noun, like lillaah, to Allah, or a word of time or place like \u{2018}inda (with) and fawqa (above) with its noun. Grammarians call it almost a sentence (شِبۡهُ ٱلۡجُمۡلَةِ). A sentence predicate holds a word that points back to the subject: in ya\u{2018}lamu, he knows, it is the he hidden in the verb.")),
                    .example(.quran(arabic: "وَٱللَّهُ غَفُورٞ رَّحِيمٞ", reference: "3:31",
                                    parts: [.plain("وَ"), .job("ٱللَّهُ", .subject), .job("غَفُورٞ", .predicate), .job("رَّحِيمٞ", .predicate)],
                                    translation: String(localized: "And {subject|Allah} is {predicate|Forgiving} and {predicate|Merciful}."),
                                    reading: "wallaahu ghafoorur raHeem",
                                    why: String(localized: "A single word, here two of them."))),
                    .example(.quran(arabic: "ٱلۡحَمۡدُ لِلَّهِ", reference: "1:2",
                                    parts: [.job("ٱلۡحَمۡدُ", .subject, ending: "دُ"), .job("لِلَّهِ", .predicate)],
                                    translation: String(localized: "{subject|All praise} is due {predicate|to Allah}."),
                                    reading: "al-Hamdu lillaah",
                                    why: String(localized: "A phrase: li, to, with its noun Allah."))),
                    .example(.quran(arabic: "وَٱللَّهُ يَعۡلَمُ وَأَنتُمۡ لَا تَعۡلَمُونَ", reference: "2:216",
                                    parts: [.plain("وَ"), .job("ٱللَّهُ", .subject), .job("يَعۡلَمُ", .predicate), .plain("وَ"),
                                            .job("أَنتُمۡ", .subject), .job("لَا تَعۡلَمُونَ", .predicate)],
                                    translation: String(localized: "And {subject|Allah} {predicate|knows}, while {subject|you} {predicate|know not}."),
                                    reading: "wallaahu ya\u{2018}lamu wa antum laa ta\u{2018}lamoon",
                                    why: String(localized: "A whole sentence, twice: each verb holds a pronoun that points back to its subject."))),
                ],
                check: GrammarCheck(prompt: String(localized: "What kind of predicate is lillaah, to Allah?"),
                                    arabic: "ٱلۡحَمۡدُ لِلَّهِ", reference: "1:2",
                                    choices: [String(localized: "A single word"), String(localized: "A phrase"), String(localized: "A whole sentence")],
                                    answer: 1,
                                    explain: String(localized: "Li, to, with its noun Allah is a phrase: almost a sentence (شِبۡهُ ٱلۡجُمۡلَةِ)."))),
            GrammarStep(
                title: String(localized: "When the predicate comes first"),
                look: String(localized: "The jobs stay the same even when the order turns around."),
                items: [
                    .text(String(localized: "Arabic does not open a sentence on an indefinite noun, so when the subject has no al and the predicate is a phrase, the phrase goes first, as in the first row. A predicate can also come first to stress or to limit, as in the second.")),
                    .example(.quran(arabic: "وَلَهُمۡ عَذَابٌ عَظِيمٞ", reference: "2:7",
                                    parts: [.plain("وَ"), .job("لَهُمۡ", .predicate), .job("عَذَابٌ", .subject, ending: "بٌ"), .job("عَظِيمٞ", .adjective)],
                                    translation: String(localized: "And {predicate|for them} is {subject|a} {adjective|great} {subject|punishment}."),
                                    reading: "wa lahum \u{2018}adhaabun \u{2018}aZeem",
                                    why: String(localized: "\u{2018}Adhaabun has no al, so the phrase lahum comes first. \u{2018}AZeem only describes it."))),
                    .example(.quran(arabic: "لَكُمۡ دِينُكُمۡ وَلِيَ دِينِ", reference: "109:6",
                                    parts: [.job("لَكُمۡ", .predicate), .job("دِينُكُمۡ", .subject), .plain("وَ"), .job("لِيَ", .predicate), .job("دِينِ", .subject)],
                                    translation: String(localized: "{predicate|For you} is {subject|your religion}, and {predicate|for me} is {subject|my religion}."),
                                    reading: "lakum deenukum wa liya deen",
                                    why: String(localized: "First, to mean yours and yours alone. Deen is still the subject both times."))),
                ],
                check: GrammarCheck(prompt: String(localized: "Which word is the subject?"),
                                    arabic: "وَلَهُمۡ عَذَابٌ عَظِيمٞ", reference: "2:7",
                                    choices: ["لَهُمۡ", "عَذَابٌ", "عَظِيمٞ"],
                                    answer: 1,
                                    explain: String(localized: "{subject|\u{2018}Adhaabun, a punishment,} is what the sentence is about, though it comes second; {predicate|lahum, for them,} is what is said about it."))),
            GrammarStep(
                title: String(localized: "A sentence or a phrase?"),
                look: String(localized: "The subject is usually definite and the predicate usually not: that is how you hear where one ends."),
                items: [
                    .example(.made(arabic: "ٱلۡبَيۡتُ كَبِيرٌ",
                                   parts: [.job("ٱلۡبَيۡتُ", .subject), .job("كَبِيرٌ", .predicate, ending: "رٌ")],
                                   translation: String(localized: "{subject|The house} is {predicate|big}."),
                                   reading: "al-baytu kabeer",
                                   why: String(localized: "Kabeer has no al, so it is a predicate: a whole sentence."))),
                    .example(.made(arabic: "ٱلۡبَيۡتُ ٱلۡكَبِيرُ",
                                   parts: [.plain("ٱلۡبَيۡتُ"), .job("ٱلۡكَبِيرُ", .adjective)],
                                   translation: String(localized: "The {adjective|big} house."),
                                   reading: "al-baytu l-kabeer",
                                   why: String(localized: "Both have al, so the second only describes the first: a phrase, not yet a sentence."))),
                    .text(String(localized: "When both parts are definite, the second could be taken for an adjective, so a pronoun between them (huwa, hiya, hum) marks the break. It is called the separating pronoun (ضَمِيرُ ٱلۡفَصۡلِ).")),
                    .example(.quran(arabic: "وَأُوْلَٰٓئِكَ هُمُ ٱلۡمُفۡلِحُونَ", reference: "2:5",
                                    parts: [.plain("وَ"), .job("أُوْلَٰٓئِكَ", .subject), .focus("هُمُ"), .job("ٱلۡمُفۡلِحُونَ", .predicate)],
                                    translation: String(localized: "And it is {subject|those} who are {predicate|the successful}."),
                                    reading: "wa ulaa\u{2019}ika humu l-mufliHoon",
                                    why: String(localized: "Hum between them makes a sentence: those are the successful, not those successful ones."))),
                ],
                check: GrammarCheck(prompt: String(localized: "Which one is a whole sentence?"),
                                    choices: ["ٱلۡبَيۡتُ كَبِيرٌ", "ٱلۡبَيۡتُ ٱلۡكَبِيرُ"],
                                    answer: 0,
                                    explain: String(localized: "{predicate|Kabeerun} has no al, so it says something about the house: the house is big. With al on both, the second only describes the first: the big house."))),
            GrammarStep(
                title: String(localized: "What can change it"),
                look: String(localized: "Two families of words take a nominal sentence over and change one of its endings."),
                items: [
                    .text(String(localized: "Kaana and its sisters leave the subject in the u-case and put the predicate in the a-case; inna and its sisters do the opposite. Each family has a lesson of its own, later in this chapter.")),
                    .example(.quran(arabic: "إِنَّ ٱللَّهَ غَفُورٞ رَّحِيمٞ", reference: "2:182",
                                    parts: [.job("إِنَّ", .harf), .job("ٱللَّهَ", .innaNoun, ending: "هَ"), .job("غَفُورٞ", .innaPredicate),
                                            .job("رَّحِيمٞ", .innaPredicate)],
                                    translation: String(localized: "{harf|Indeed}, {innaNoun|Allah} is {innaPredicate|Forgiving} and {innaPredicate|Merciful}."),
                                    reading: "inna llaaha ghafoorur raHeem",
                                    why: String(localized: "After inna, Allah turns to the a-case: Allah-a."))),
                    .example(.quran(arabic: "وَكَانَ ٱللَّهُ غَفُورٗا رَّحِيمٗا", reference: "4:100",
                                    parts: [.plain("وَ"), .job("كَانَ", .verb), .job("ٱللَّهُ", .kaanaNoun), .job("غَفُورٗا", .kaanaPredicate, ending: "رٗا"),
                                            .job("رَّحِيمٗا", .kaanaPredicate, ending: "مٗا")],
                                    translation: String(localized: "And {kaanaNoun|Allah} {verb|is ever} {kaanaPredicate|Forgiving} and {kaanaPredicate|Merciful}."),
                                    reading: "wa kaana llaahu ghafoorar raHeemaa",
                                    why: String(localized: "After kaana, the predicate turns to the a-case: ghafooran, raHeeman."))),
                ],
                check: GrammarCheck(prompt: String(localized: "After inna, which part changes its ending?"),
                                    arabic: "إِنَّ ٱللَّهَ غَفُورٞ رَّحِيمٞ", reference: "2:182",
                                    choices: [String(localized: "The subject"), String(localized: "The predicate"), String(localized: "Neither")],
                                    answer: 0,
                                    explain: String(localized: "Inna puts {innaNoun|the subject} in the a-case, Allah-a; {innaPredicate|the predicate} stays in the u-case. After kaana it is the other way round."))),
        ],
        remember: [
            String(localized: "A nominal sentence opens on a noun: the {subject|subject} (مُبۡتَدَأ), what you talk about."),
            String(localized: "The {predicate|predicate} (خَبَر) says something about it: a word, a phrase or a whole sentence. There is no word for is."),
            String(localized: "Both are in the u-case. A phrase predicate can come first; the jobs stay the same."),
            String(localized: "Kaana and inna take the sentence over and change one of its endings."),
        ])
}
