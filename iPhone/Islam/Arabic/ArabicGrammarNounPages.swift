import SwiftUI

// THE NOUN pages of Arabic Grammar (index: ArabicGrammarFoundations.swift, 2026-12-06): masculine and
// feminine, definite and indefinite, the five nouns, the nouns with no tanween, the pointing and relative
// nouns, and the nouns built from a verb. Each is a `GrammarPage` of worked rows, the rule said once in a
// footer; Quran phrases are the Hafs text at their reference (Scripts/verify_grammar_quotes.py), the
// teaching words written the Quran's way.

// MARK: - Masculine and feminine

/// Gender: masculine as the plain form, the three feminine signs, the feminine words with no sign, the
/// words that go either way, a plural of things as a she, and the verb's quiet taa before a feminine doer.
struct GrammarGenderView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .gender) {
            leadSection
            signsSection
            noSignSection
            eitherWaySection
            thingsSection
            verbSection
            GrammarRelatedSection([.adjectives, .plurals, .pronouns, .verbal])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Every Arabic noun is masculine (mudhakkar) or feminine (mu\u{2019}annath), things as well as people. Masculine is the plain form; the feminine usually wears a sign at its end, and the words around it, a verb, an adjective or a pronoun, change to match."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var signsSection: some View {
        Section {
            GrammarExampleRow(arabic: "فِي جَنَّةٍ عَالِيَةٖ", reference: "69:22", reading: "fee jannatin \u{2018}aaliyah",
                              note: String(localized: "In an elevated garden: a taa marbooTah on the garden and on its adjective"), focus: ["ةٍ", "ةٖ"])
            GrammarExampleRow(arabic: "فَأَرَىٰهُ ٱلۡأٓيَةَ ٱلۡكُبۡرَىٰ", reference: "79:20", reading: "fa araahu l-aayata l-kubraa",
                              note: String(localized: "And he showed him the greatest sign: kubraa, the feminine of akbar, ends in an alif maqSoorah"), focus: ["ٱلۡكُبۡرَىٰ"])
            GrammarExampleRow(arabic: "إِنَّهَا بَقَرَةٞ صَفۡرَآءُ", reference: "2:69", reading: "innahaa baqaratun Safraa\u{2019}u",
                              note: String(localized: "It is a yellow cow: Safraa\u{2019}, the feminine of aSfar, ends in -aa\u{2019}"), focus: ["صَفۡرَآءُ"])
        } header: {
            Text("THREE FEMININE SIGNS")
        } footer: {
            Text("The taa marbooTah (ة) is by far the commonest sign: a t when you read on, an h when you stop. The other two belong mostly to describing words: kubraa is the feminine of akbar (greater), and Safraa\u{2019} of aSfar (yellow). The comparing words and the colours make their feminine this way.")
        }
    }

    private var noSignSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَأُمُّهُۥ صِدِّيقَةٞ", reference: "5:75", reading: "wa ummuhoo Siddeeqah",
                              note: String(localized: "And his mother was a supporter of truth: umm has no sign, but its khabar takes one"), focus: ["صِدِّيقَةٞ"])
            GrammarExampleRow(arabic: "وَٱلشَّمۡسُ تَجۡرِي لِمُسۡتَقَرّٖ لَّهَا", reference: "36:38", reading: "wash-shamsu tajree li-mustaqarril lahaa",
                              note: String(localized: "And the sun runs toward its stopping point: tajree, she runs, and lahaa, hers"), focus: ["تَجۡرِي", "لَّهَا"])
            GrammarExampleRow(arabic: "فَأَنذَرۡتُكُمۡ نَارٗا تَلَظَّىٰ", reference: "92:14", reading: "fa andhartukum naaran talaZZaa",
                              note: String(localized: "So I have warned you of a Fire which is blazing: talaZZaa is a she verb, to match naar"), focus: ["تَلَظَّىٰ"])
            GrammarExampleRow(arabic: "كُلُّ نَفۡسٖ ذَآئِقَةُ ٱلۡمَوۡتِ", reference: "3:185", reading: "kullu nafsin dhaa\u{2019}iqatu l-mawt",
                              note: String(localized: "Every soul will taste death: dhaa\u{2019}iqah is feminine to match nafs"), focus: ["ذَآئِقَةُ"])
        } header: {
            Text("FEMININE WITH NO SIGN")
        } footer: {
            Text("Some nouns are feminine with nothing on them to show it. Some by meaning: umm (mother), bint (daughter), and women\u{2019}s names like Maryam. Others by usage, learned one at a time: arD (earth), shams (sun), naar (fire), nafs (soul), daar (home), yad (hand), and most body parts that come in pairs. The verb, adjective or pronoun that goes with them gives them away.")
        }
    }

    private var eitherWaySection: some View {
        Section {
            GrammarExampleRow(arabic: "قُلۡ هَٰذِهِۦ سَبِيلِيٓ", reference: "12:108", reading: "qul haadhihee sabeelee",
                              note: String(localized: "Say, this is my way: sabeel as a she, with haadhihi"), focus: ["هَٰذِهِۦ"])
            GrammarExampleRow(arabic: "سَبِيلَ ٱلرُّشۡدِ لَا يَتَّخِذُوهُ سَبِيلٗا", reference: "7:146", reading: "sabeela r-rushdi laa yattakhidhoohu sabeelaa",
                              note: String(localized: "The way of consciousness, they will not adopt it as a way: the same word as a he, with -hu"), focus: ["هُ"])
        } header: {
            Text("EITHER WAY, AND MASCULINE WITH ة")
        } footer: {
            Text("A few words go either way, sabeel and Tareeq (a way) among them, and the Quran uses both. And a few words for men carry a ة yet are treated as masculine because they name a man: khaleefah (a successor), \u{2018}allaamah (a great scholar). The meaning decides, not the letter.")
        }
    }

    private var thingsSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَتِلۡكَ ٱلۡأَيَّامُ نُدَاوِلُهَا بَيۡنَ ٱلنَّاسِ", reference: "3:140", reading: "wa tilka l-ayyaamu nudaawiluhaa bayna n-naas",
                              note: String(localized: "And these days We alternate among the people: tilka and -haa, a she for the days"), focus: ["وَتِلۡكَ", "نُدَاوِلُهَا"])
            GrammarExampleRow(arabic: "وَإِذَا ٱلۡجِبَالُ سُيِّرَتۡ", reference: "81:3", reading: "wa idha l-jibaalu suyyirat",
                              note: String(localized: "And when the mountains are removed: a feminine verb for the mountains"), focus: ["سُيِّرَتۡ"])
        } header: {
            Text("A PLURAL OF THINGS IS A SHE")
        } footer: {
            Text("The plural of anything that is not a person, whatever the gender of its singular, is usually treated as one feminine thing: she, tilka (that), and a verb with the quiet taa. A plural of people more often keeps its own gender.")
        }
    }

    private var verbSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِذۡ قَالَتِ ٱمۡرَأَتُ عِمۡرَٰنَ", reference: "3:35", reading: "idh qaalati mra\u{2019}atu \u{2018}imraan",
                              note: String(localized: "When the wife of \u{2018}Imraan said: qaalat, with the quiet taa"), focus: ["قَالَتِ"])
            GrammarExampleRow(arabic: "قَالَتِ ٱلۡأَعۡرَابُ ءَامَنَّا", reference: "49:14", reading: "qaalati l-a\u{2018}raabu aamannaa",
                              note: String(localized: "The bedouins say, we have believed: a feminine verb before a plural of men"), focus: ["قَالَتِ"])
            GrammarExampleRow(arabic: "وَقَالَ نِسۡوَةٞ فِي ٱلۡمَدِينَةِ", reference: "12:30", reading: "wa qaala niswatun fi l-madeenah",
                              note: String(localized: "And women in the city said: a masculine verb before a word for a group of women"), focus: ["وَقَالَ"])
        } header: {
            Text("THE VERB BEFORE A FEMININE DOER")
        } footer: {
            Text("A past verb before a feminine doer takes the quiet taa: qaala, he said; qaalat, she said. Its taa takes a kasra when a hamzatul waSl follows (qaalati mra\u{2019}atu). Before a broken plural or a word for a group, of men or of women, either form is right, as the last two rows show.")
        }
    }
}

// MARK: - Definite and indefinite

/// The indefinite noun and the definite: a messenger and then the messenger, the article for a whole
/// kind, the six kinds of definite noun, al and tanween never together, and why it decides a sentence.
struct GrammarDefiniteView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .definite) {
            leadSection
            messengerSection
            kindSection
            sixKindsSection
            neverBothSection
            mattersSection
            GrammarRelatedSection([.adjectives, .nominal, .idaafah, .pointing])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "A noun is either indefinite (nakirah), a book, any book, or definite (ma\u{2019}rifah), the book, one you both know. Tanween usually marks the first and the article al the second, but there are six ways for a noun to be definite."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var messengerSection: some View {
        Section {
            GrammarExampleRow(arabic: "كَمَآ أَرۡسَلۡنَآ إِلَىٰ فِرۡعَوۡنَ رَسُولٗا", reference: "73:15", reading: "kamaa arsalnaa ilaa fir\u{2018}awna rasoolaa",
                              note: String(localized: "Just as We sent to Pharaoh a messenger: rasoolan, with tanween, indefinite"), focus: ["رَسُولٗا"])
            GrammarExampleRow(arabic: "فَعَصَىٰ فِرۡعَوۡنُ ٱلرَّسُولَ", reference: "73:16", reading: "fa \u{2018}aSaa fir\u{2018}awnu r-rasool",
                              note: String(localized: "But Pharaoh disobeyed the messenger: ar-rasool, the one just named"), focus: ["ٱلرَّسُولَ"])
        } header: {
            Text("A MESSENGER, THEN THE MESSENGER")
        } footer: {
            Text("The two ayahs follow each other: the first brings a messenger in, the second points back to him with the article. That is its commonest use, for something already known. Fir\u{2018}awn is definite in both rows with no article at all, because it is a name.")
        }
    }

    private var kindSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّ ٱلۡإِنسَٰنَ لَفِي خُسۡرٍ", reference: "103:2", reading: "inna l-insaana lafee khusr",
                              note: String(localized: "Indeed, mankind is in loss: al-insaan is man as a kind, khusr a loss"), focus: ["ٱلۡإِنسَٰنَ"])
        } header: {
            Text("THE WHOLE KIND")
        } footer: {
            Text("The article can also mean a whole kind: al-insaan here is every human being, not one man already mentioned. The indefinite khusr is any loss, and so a great one.")
        }
    }

    private var sixKindsSection: some View {
        Section {
            ArticleChecklist([String(localized: "A pronoun: huwa, anta, naHnu"),
                              String(localized: "A name: MuHammad, NooH, Makkah"),
                              String(localized: "A pointing word: haadhaa, tilka"),
                              String(localized: "A relative noun: alladhee, allatee"),
                              String(localized: "A noun with the article: al-kitaab"),
                              String(localized: "A noun owned by one of these: rasoolu llaah, kitaabuhu")],
                             title: String(localized: "The six definite nouns"))

            GrammarExampleRow(arabic: "إِنَّنِيٓ أَنَا ٱللَّهُ", reference: "20:14", reading: "innanee ana llaah",
                              note: String(localized: "Indeed, I am Allah: a pronoun and a name, both definite"), focus: ["أَنَا"])
            GrammarExampleRow(arabic: "إِنَّآ أَرۡسَلۡنَا نُوحًا", reference: "71:1", reading: "innaa arsalnaa nooHan",
                              note: String(localized: "Indeed, We sent Noah: a name is definite, tanween and all"), focus: ["نُوحًا"])
            GrammarExampleRow(arabic: "وَلَا تَقۡرَبَا هَٰذِهِ ٱلشَّجَرَةَ", reference: "2:35", reading: "wa laa taqrabaa haadhihi sh-shajarah",
                              note: String(localized: "But do not approach this tree: a pointing word"), focus: ["هَٰذِهِ"])
            GrammarExampleRow(arabic: "رَبَّكُمُ ٱلَّذِي خَلَقَكُمۡ", reference: "2:21", reading: "rabbakumu lladhee khalaqakum",
                              note: String(localized: "Your Lord, who created you: a relative noun, and rabb made definite by -kum"), focus: ["ٱلَّذِي"])
            GrammarExampleRow(arabic: "إِنَّا رَسُولُ رَبِّ ٱلۡعَٰلَمِينَ", reference: "26:16", reading: "innaa rasoolu rabbi l-\u{2018}aalameen",
                              note: String(localized: "We are the messengers of the Lord of the worlds: rasool and rabb made definite by the word after each"), focus: ["رَسُولُ", "رَبِّ"])
        } header: {
            Text("SIX WAYS TO BE DEFINITE")
        } footer: {
            Text("Every definite noun is one of these six. A noun owned by an indefinite noun stays indefinite, only narrower: kitaabu rajulin is a book of some man.")
        }
    }

    private var neverBothSection: some View {
        Section {
            GrammarExampleRow(arabic: "كِتَابٌ", reading: "kitaabun",
                              note: String(localized: "A book: tanween, indefinite"), focus: ["بٌ"])
            GrammarExampleRow(arabic: "ٱلۡكِتَابُ", reading: "al-kitaabu",
                              note: String(localized: "The book: the article, and a single damma"), focus: ["ٱلۡ"])
            GrammarExampleRow(arabic: "كِتَابُ ٱللَّهِ", reading: "kitaabu llaah",
                              note: String(localized: "The Book of Allah: owned, so neither the article nor tanween"), focus: ["كِتَابُ"])
        } header: {
            Text("THE ARTICLE OR TANWEEN, NEVER BOTH")
        } footer: {
            Text("Tanween marks a noun as indefinite and the article marks it as definite, so the two never meet on one word. A muDaaf, the first noun of an idaafah, takes neither: the noun after it makes it definite. Whether the laam of the article is said (al-qamar) or merges into the next letter (ash-shams) is tajweed, on the Shams and Qamar page of Tajweed Foundations.")
        }
    }

    private var mattersSection: some View {
        Section {
            GrammarExampleRow(arabic: "رَجُلٌ كَرِيمٌ", reading: "rajulun kareem",
                              note: String(localized: "A generous man: both indefinite, one phrase"))
            GrammarExampleRow(arabic: "ٱلرَّجُلُ ٱلۡكَرِيمُ", reading: "ar-rajulu l-kareem",
                              note: String(localized: "The generous man: both definite, one phrase"))
            GrammarExampleRow(arabic: "ٱلرَّجُلُ كَرِيمٌ", reading: "ar-rajulu kareem",
                              note: String(localized: "The man is generous: definite, then indefinite, a sentence"), focus: ["كَرِيمٌ"])
        } header: {
            Text("WHY IT MATTERS")
        } footer: {
            Text("An adjective matches its noun in being definite or not, so when the two disagree you are hearing a sentence instead: a definite mubtada\u{2019} and an indefinite khabar.")
        }
    }
}

// MARK: - The five nouns

/// The five nouns (ab, akh, Ham, fam, dhoo): the case in a long vowel when an owner follows, all three in
/// one ayah of Surah Yusuf, dhoo, the rarer two, and when they take ordinary endings.
struct GrammarFiveNounsView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .fiveNouns) {
            leadSection
            yusufSection
            dhooSection
            othersSection
            ordinarySection
            GrammarRelatedSection([.noun, .idaafah, .inna, .plurals])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Five nouns show their case with a long vowel instead of a mark, when another word follows and owns them: aboohu, his father; akhaahu, his brother. A waaw for raf\u{2019}, an alif for naSb, a yaa for jarr."), eyebrow: String(localized: "IN SHORT"))

            ArticleTableCard(String(localized: "The five nouns, owned"),
                             columns: [String(localized: "Noun"), String(localized: "Raf\u{2019}"), String(localized: "NaSb"), String(localized: "Jarr")],
                             rows: [[String(localized: "Father"), "أَبُو", "أَبَا", "أَبِي"],
                                    [String(localized: "Brother"), "أَخُو", "أَخَا", "أَخِي"],
                                    [String(localized: "In-law"), "حَمُو", "حَمَا", "حَمِي"],
                                    [String(localized: "Mouth"), "فُو", "فَا", "فِي"],
                                    [String(localized: "Owner of"), "ذُو", "ذَا", "ذِي"]])
        }
    }

    private var yusufSection: some View {
        Section {
            GrammarExampleRow(arabic: "لَيُوسُفُ وَأَخُوهُ أَحَبُّ إِلَىٰٓ أَبِينَا مِنَّا", reference: "12:8", reading: "la-yoosufu wa akhoohu aHabbu ilaa abeenaa minnaa",
                              note: String(localized: "Joseph and his brother are more beloved to our father than we: akhoo- with a waaw, abee- with a yaa"), focus: ["خُو", "بِي"])
            GrammarExampleRow(arabic: "إِنَّ أَبَانَا لَفِي ضَلَٰلٖ مُّبِينٍ", reference: "12:8", reading: "inna abaanaa lafee Dalaalim mubeen",
                              note: String(localized: "Indeed, our father is in clear error: abaa- with an alif, after inna"), focus: ["بَا"])
        } header: {
            Text("ALL THREE IN ONE AYAH")
        } footer: {
            Text("Yusuf\u{2019}s brothers speak, in one ayah: akhoohu is raf\u{2019}, joined by wa to Yusuf, the mubtada\u{2019}; abeenaa is jarr after ilaa; abaanaa is naSb after inna. The word after each (-hu, -naa) is its owner, in jarr.")
        }
    }

    private var dhooSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَٱللَّهُ ذُو ٱلۡفَضۡلِ ٱلۡعَظِيمِ", reference: "2:105", reading: "wallaahu dhu l-faDli l-\u{2018}aZeem",
                              note: String(localized: "And Allah is the possessor of great bounty: dhoo, raf\u{2019} as the khabar"), focus: ["ذُو"])
            GrammarExampleRow(arabic: "أَوۡ مِسۡكِينٗا ذَا مَتۡرَبَةٖ", reference: "90:16", reading: "aw miskeenan dhaa matrabah",
                              note: String(localized: "Or a needy person in misery: dhaa, naSb to match miskeenan"), focus: ["ذَا"])
            GrammarExampleRow(arabic: "وَبِذِي ٱلۡقُرۡبَىٰ", reference: "4:36", reading: "wa bi-dhi l-qurbaa",
                              note: String(localized: "And to relatives: dhee, jarr after bi"), focus: ["ذِي"])
        } header: {
            Text("DHOO: HAVING")
        } footer: {
            Text("Dhoo never stands alone: a noun always follows it, in jarr, and together they mean the one who has that thing. Dhu l-faDl is the one with bounty; dhaa matrabah, one with dust, in misery.")
        }
    }

    private var othersSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَإِلَىٰ عَادٍ أَخَاهُمۡ هُودٗا", reference: "7:65", reading: "wa ilaa \u{2018}aadin akhaahum hoodaa",
                              note: String(localized: "And to \u{2018}Aad their brother Hud: akhaa, naSb as the object of a We sent left unsaid"), focus: ["أَخَاهُمۡ"])
            GrammarExampleRow(arabic: "وَأَبُونَا شَيۡخٞ كَبِيرٞ", reference: "28:23", reading: "wa aboonaa shaykhun kabeer",
                              note: String(localized: "And our father is an old man: aboo, raf\u{2019} as the mubtada\u{2019}"), focus: ["بُو"])
            GrammarExampleRow(arabic: "لِيَبۡلُغَ فَاهُ", reference: "13:14", reading: "li-yablugha faahu",
                              note: String(localized: "To reach his mouth: faa, naSb, the short form of fam"), focus: ["فَاهُ"])
        } header: {
            Text("FATHER, BROTHER, MOUTH")
        } footer: {
            Text("Fam (mouth) is one of the five only in its short form with an owner after it: foo, faa, fee. The Quran has it that way once, faahu in 13:14. Ham, a husband\u{2019}s relative, does not come in the Quran at all.")
        }
    }

    private var ordinarySection: some View {
        Section {
            GrammarExampleRow(arabic: "وَلَهُۥٓ أَخٌ أَوۡ أُخۡتٞ", reference: "4:12", reading: "wa lahoo akhun aw ukht",
                              note: String(localized: "And he has a brother or a sister: akh alone, so a plain damma"), focus: ["أَخٌ"])
            GrammarExampleRow(arabic: "إِنَّ أَبِي يَدۡعُوكَ", reference: "28:25", reading: "inna abee yad\u{2018}ook",
                              note: String(localized: "Indeed, my father invites you: owned by my, so abee even in naSb"), focus: ["أَبِي"])
            GrammarExampleRow(arabic: "وَرَفَعَ أَبَوَيۡهِ عَلَى ٱلۡعَرۡشِ", reference: "12:100", reading: "wa rafa\u{2018}a abawayhi \u{2018}ala l-\u{2018}arsh",
                              note: String(localized: "And he raised his parents upon the throne: two of them, so the dual\u{2019}s own ending"), focus: ["أَبَوَيۡهِ"])
        } header: {
            Text("WHEN THEY ARE ORDINARY")
        } footer: {
            Text("The long vowels need three things: the noun is owned by the word after it, that word is not my (-ee), and the noun is one, not two or many. Otherwise it takes ordinary endings: akhun alone, abee in every case, abawaani for two parents, ikhwah for brothers. Compare inna abaanaa in 12:8 with inna abee here.")
        }
    }
}

// MARK: - Nouns without tanween

/// The diptotes (mamnoo' min aS-Sarf): no tanween and a fatha for jarr, in names, describing words and
/// the long plurals, and the kasra that comes back with the article or an owner.
struct GrammarDiptotesView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .diptotes) {
            leadSection
            twoNamesSection
            namesSection
            describingSection
            pluralsSection
            kasraSection
            GrammarRelatedSection([.noun, .definite, .idaafah, .derived])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Most nouns take tanween and all three endings. A few, called mamnoo\u{2019} min aS-Sarf, take no tanween, and in jarr they take a fatha where you expect a kasra: ilaa ibraaheema, not ilaa ibraaheemin. Give one the article or an owner after it and the kasra comes back."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var twoNamesSection: some View {
        Section {
            GrammarExampleRow(arabic: "كَمَآ أَوۡحَيۡنَآ إِلَىٰ نُوحٖ", reference: "4:163", reading: "kamaa awHaynaa ilaa nooH",
                              note: String(localized: "As We revealed to Noah: a short name, with kasratayn as usual"), focus: ["نُوحٖ"])
            GrammarExampleRow(arabic: "وَأَوۡحَيۡنَآ إِلَىٰٓ إِبۡرَٰهِيمَ وَإِسۡمَٰعِيلَ وَإِسۡحَٰقَ وَيَعۡقُوبَ", reference: "4:163", reading: "wa awHaynaa ilaa ibraaheema wa isma\u{2018}eela wa isHaaqa wa ya\u{2018}qoob",
                              note: String(localized: "And We revealed to Abraham, Ishmael, Isaac, Jacob: jarr after ilaa, yet a fatha on each"), focus: ["مَ", "لَ", "قَ", "بَ"])
        } header: {
            Text("TWO KINDS OF NAME IN ONE AYAH")
        } footer: {
            Text("NooH has three letters with a quiet one in the middle, so it takes tanween like any noun, and LooT is the same. The longer foreign names do not.")
        }
    }

    private var namesSection: some View {
        Section {
            GrammarExampleRow(arabic: "عِيسَى ٱبۡنَ مَرۡيَمَ", reference: "2:87", reading: "\u{2018}eesa bna maryama",
                              note: String(localized: "Jesus, the son of Mary: a woman\u{2019}s name, jarr with a fatha"), focus: ["مَرۡيَمَ"])
            GrammarExampleRow(arabic: "ٱسۡمُهُۥٓ أَحۡمَدُ", reference: "61:6", reading: "ismuhoo aHmad",
                              note: String(localized: "Whose name is Ahmad: a name on a verb\u{2019}s pattern, raf\u{2019} with no tanween"), focus: ["أَحۡمَدُ"])
            GrammarExampleRow(arabic: "شَهۡرُ رَمَضَانَ", reference: "2:185", reading: "shahru ramaDaana",
                              note: String(localized: "The month of RamaDaan: a name ending in -aan, jarr with a fatha"), focus: ["رَمَضَانَ"])
        } header: {
            Text("NAMES")
        } footer: {
            Text("A name takes no tanween when it is also feminine (Maryam, Zaynab), foreign and longer than three letters (Ibraaheem, Yoosuf, Fir\u{2018}awn), on a verb\u{2019}s pattern (AHmad, Yazeed), or ends in -aan (RamaDaan, \u{2018}Uthmaan). An Arabic man\u{2019}s name with none of these, like MuHammad, takes tanween.")
        }
    }

    private var describingSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَحَيُّواْ بِأَحۡسَنَ مِنۡهَآ", reference: "4:86", reading: "fa Hayyoo bi-aHsana minhaa",
                              note: String(localized: "Greet with one better than it: jarr after bi, yet aHsana"), focus: ["بِأَحۡسَنَ"])
            GrammarExampleRow(arabic: "فَرَجَعَ مُوسَىٰٓ إِلَىٰ قَوۡمِهِۦ غَضۡبَٰنَ أَسِفٗا", reference: "20:86", reading: "fa raja\u{2018}a moosaa ilaa qawmihee ghaDbaana asifaa",
                              note: String(localized: "So Moses returned to his people, angry and grieved: ghaDbaan has no tanween, asif has"), focus: ["غَضۡبَٰنَ", "أَسِفٗا"])
            GrammarExampleRow(arabic: "بَيۡضَآءَ لَذَّةٖ لِّلشَّٰرِبِينَ", reference: "37:46", reading: "bayDaa\u{2019}a ladhdhatil lish-shaaribeen",
                              note: String(localized: "White and delicious to the drinkers: both describe a cup, in jarr, and bayDaa\u{2019} takes a fatha"), focus: ["بَيۡضَآءَ"])
        } header: {
            Text("DESCRIBING WORDS")
        } footer: {
            Text("Three shapes of describing word take no tanween: af\u{2018}al, for comparing and for colours (aHsan, akbar, aswad); fa\u{2018}laan (ghaDbaan, angry); and, like every noun, any word ending in the feminine -aa\u{2019} or -aa (bayDaa\u{2019}, white; kubraa, greater). In 37:46 bayDaa\u{2019} and ladhdhah both describe the cup of the ayah before, and only one takes tanween.")
        }
    }

    private var pluralsSection: some View {
        Section {
            GrammarExampleRow(arabic: "زَيَّنَّا ٱلسَّمَآءَ ٱلدُّنۡيَا بِمَصَٰبِيحَ", reference: "67:5", reading: "zayyanna s-samaa\u{2019}a d-dunyaa bi-maSaabeeH",
                              note: String(localized: "We have beautified the nearest heaven with stars: jarr after bi, yet a fatha"), focus: ["بِمَصَٰبِيحَ"])
            GrammarExampleRow(arabic: "صَوَٰمِعُ وَبِيَعٞ وَصَلَوَٰتٞ وَمَسَٰجِدُ", reference: "22:40", reading: "Sawaami\u{2018}u wa biya\u{2018}un wa Salawaatun wa masaajid",
                              note: String(localized: "Monasteries, churches, synagogues, and mosques: no tanween on the first and the last"), focus: ["صَوَٰمِعُ", "وَمَسَٰجِدُ"])
        } header: {
            Text("THE LONG PLURALS")
        } footer: {
            Text("A broken plural with two letters after its alif (mafaa\u{2018}il, like masaajid) or three with a long vowel in the middle (mafaa\u{2018}eel, like maSaabeeH) takes no tanween, whatever it means. Other plurals, like biya\u{2018} and Salawaat in the same list, take it.")
        }
    }

    private var kasraSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَأَنتُمۡ عَٰكِفُونَ فِي ٱلۡمَسَٰجِدِ", reference: "2:187", reading: "wa antum \u{2018}aakifoona fi l-masaajid",
                              note: String(localized: "While you are staying for worship in the mosques: with the article, the kasra returns"), focus: ["ٱلۡمَسَٰجِدِ"])
            GrammarExampleRow(arabic: "لَقَدۡ خَلَقۡنَا ٱلۡإِنسَٰنَ فِيٓ أَحۡسَنِ تَقۡوِيمٖ", reference: "95:4", reading: "laqad khalaqna l-insaana fee aHsani taqweem",
                              note: String(localized: "We have certainly created man in the best of stature: owned by taqweem, aHsan takes its kasra"), focus: ["أَحۡسَنِ"])
        } header: {
            Text("THE KASRA COMES BACK")
        } footer: {
            Text("The rule holds only while the word stands bare. With the article, or as the first noun of an idaafah, it takes a kasra in jarr like any noun: bi-aHsana in 4:86, but fee aHsani taqweem here.")
        }
    }
}

// MARK: - This, that and who

/// The pointing words (near, far, the dual that changes) and the relative nouns, with the clause after a
/// relative noun and the pronoun in it that points back.
struct GrammarPointingView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .pointing) {
            leadSection
            nearSection
            farSection
            dualSection
            relativeSection
            silahSection
            GrammarRelatedSection([.definite, .pronouns, .nominal, .faatiha])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Two small families of nouns point instead of naming. The pointing words (asmaa\u{2019} al-ishaarah) say this or that; the relative nouns (al-asmaa\u{2019} al-mawSoolah) say who, which or what, and need a clause after them. Most of them never change their ending (mabnee)."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var nearSection: some View {
        Section {
            GrammarExampleRow(arabic: "قَالَ هَٰذَا رَبِّي", reference: "6:76", reading: "qaala haadhaa rabbee",
                              note: String(localized: "He said, this is my lord: haadhaa, for one he"), focus: ["هَٰذَا"])
            GrammarExampleRow(arabic: "هَٰذِهِۦ نَاقَةُ ٱللَّهِ", reference: "7:73", reading: "haadhihee naaqatu llaah",
                              note: String(localized: "This is the she-camel of Allah: haadhihi, for one she"), focus: ["هَٰذِهِۦ"])
            GrammarExampleRow(arabic: "هَٰٓؤُلَآءِ قَوۡمُنَا", reference: "18:15", reading: "haa\u{2019}ulaa\u{2019}i qawmunaa",
                              note: String(localized: "These, our people: haa\u{2019}ulaa\u{2019}i, for many people"), focus: ["هَٰٓؤُلَآءِ"])
        } header: {
            Text("THIS: NEAR")
        } footer: {
            Text("Haadhaa for one masculine, haadhihi for one feminine, haa\u{2019}ulaa\u{2019}i for a group of people, men or women. A group of things is a she, so it takes haadhihi.")
        }
    }

    private var farSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَذَٰلِكَ ٱلۡفَوۡزُ ٱلۡعَظِيمُ", reference: "4:13", reading: "wa dhaalika l-fawzu l-\u{2018}aZeem",
                              note: String(localized: "And that is the great attainment: dhaalika, for one he, far"), focus: ["وَذَٰلِكَ"])
            GrammarExampleRow(arabic: "تِلۡكَ ءَايَٰتُ ٱلۡكِتَٰبِ ٱلۡحَكِيمِ", reference: "10:1", reading: "tilka aayaatu l-kitaabi l-Hakeem",
                              note: String(localized: "These are the verses of the wise Book: tilka, a she, for a plural of things"), focus: ["تِلۡكَ"])
            GrammarExampleRow(arabic: "أُوْلَٰٓئِكَ عَلَىٰ هُدٗى مِّن رَّبِّهِمۡ", reference: "2:5", reading: "ulaa\u{2019}ika \u{2018}alaa hudam mir rabbihim",
                              note: String(localized: "Those are upon guidance from their Lord: ulaa\u{2019}ika, for many people"), focus: ["أُوْلَٰٓئِكَ"])
            GrammarExampleRow(arabic: "ذَٰلِكُمُ ٱللَّهُ رَبُّكُمۡ", reference: "6:102", reading: "dhaalikumu llaahu rabbukum",
                              note: String(localized: "That is Allah, your Lord: dhaalikum, said to many"), focus: ["ذَٰلِكُمُ"])
        } header: {
            Text("THAT: FAR")
        } footer: {
            Text("The far words end in the kaaf of you: dhaalika, tilka, ulaa\u{2019}ika. That kaaf turns to face whoever is spoken to, dhaalikum to many, while the word itself follows the thing pointed at. Far can also mean high in rank: dhaalika l-kitaab, that Book, of the Quran itself.")
        }
    }

    private var dualSection: some View {
        Section {
            GrammarExampleRow(arabic: "هَٰذَانِ خَصۡمَانِ", reference: "22:19", reading: "haadhaani khaSmaan",
                              note: String(localized: "These are two adversaries: haadhaani, raf\u{2019} as the mubtada\u{2019}"), focus: ["هَٰذَانِ"])
            GrammarExampleRow(arabic: "إِحۡدَى ٱبۡنَتَيَّ هَٰتَيۡنِ", reference: "28:27", reading: "iHda bnatayya haatayn",
                              note: String(localized: "One of these, my two daughters: haatayni, jarr, following ibnatayya"), focus: ["هَٰتَيۡنِ"])
        } header: {
            Text("TWO: THE ONE THAT CHANGES")
        } footer: {
            Text("Only the pointing words for two change, and with the dual\u{2019}s own endings: haadhaani and haataani in raf\u{2019}, haadhayni and haatayni in naSb and jarr.")
        }
    }

    private var relativeSection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱلَّذِي خَلَقَ ٱلۡمَوۡتَ وَٱلۡحَيَوٰةَ", reference: "67:2", reading: "alladhee khalaqa l-mawta wal-Hayaah",
                              note: String(localized: "He who created death and life: alladhee, for one he"), focus: ["ٱلَّذِي"])
            GrammarExampleRow(arabic: "قَوۡلَ ٱلَّتِي تُجَٰدِلُكَ فِي زَوۡجِهَا", reference: "58:1", reading: "qawla llatee tujaadiluka fee zawjihaa",
                              note: String(localized: "The speech of the one who argues with you concerning her husband: allatee, for one she"), focus: ["ٱلَّتِي"])
            GrammarExampleRow(arabic: "ٱلَّذِينَ يُؤۡمِنُونَ بِٱلۡغَيۡبِ", reference: "2:3", reading: "alladheena yu\u{2019}minoona bil-ghayb",
                              note: String(localized: "Who believe in the unseen: alladheena, for many men"), focus: ["ٱلَّذِينَ"])
            GrammarExampleRow(arabic: "وَٱلَّذَانِ يَأۡتِيَٰنِهَا مِنكُمۡ", reference: "4:16", reading: "walladhaani ya\u{2019}tiyaanihaa minkum",
                              note: String(localized: "And the two who commit it among you: alladhaani, for two, which changes like a dual"), focus: ["وَٱلَّذَانِ"])
        } header: {
            Text("WHO, WHICH, WHAT")
        } footer: {
            Text("Alladhee (one he), allatee (one she), alladheena (men), and allaatee or allaa\u{2019}ee (women). Like the pointing words they never change, except the two for two: alladhaani and allataani in raf\u{2019}, alladhayni and allatayni in naSb and jarr.")
        }
    }

    private var silahSection: some View {
        Section {
            GrammarExampleRow(arabic: "صِرَٰطَ ٱلَّذِينَ أَنۡعَمۡتَ عَلَيۡهِمۡ", reference: "1:7", reading: "SiraaTa lladheena an\u{2018}amta \u{2018}alayhim",
                              note: String(localized: "The path of those upon whom You have bestowed favor: -him points back to alladheena"), focus: ["عَلَيۡهِمۡ"])
            GrammarExampleRow(arabic: "وَمِنَ ٱلنَّاسِ مَن يَقُولُ ءَامَنَّا بِٱللَّهِ", reference: "2:8", reading: "wa mina n-naasi may yaqoolu aamannaa billaah",
                              note: String(localized: "And of the people are some who say, we believe in Allah: man, who, for people"), focus: ["مَن"])
            GrammarExampleRow(arabic: "لَّهُۥ مَا فِي ٱلسَّمَٰوَٰتِ وَمَا فِي ٱلۡأَرۡضِ", reference: "2:255", reading: "lahoo maa fi s-samaawaati wa maa fi l-arD",
                              note: String(localized: "To Him belongs whatever is in the heavens and whatever is on the earth: maa, what, for things"), focus: ["مَا"], focusEvery: true)
        } header: {
            Text("THE CLAUSE AFTER IT")
        } footer: {
            Text("A relative noun is never complete alone: the clause after it, the Silah, finishes it, and holds a pronoun that points back to it (the \u{2018}aa\u{2019}id), like -him in the first row. Often that pronoun is hidden in the verb, as in yaqoolu, he says. Man is for people and maa for things, and each is one word for one or many.")
        }
    }
}

// MARK: - Nouns made from verbs

/// The derived nouns (al-mushtaqqaat): the doer and the done-to, the maSdar, the lasting quality, the
/// comparing af'al, place and time, the tool, and the intensive shapes, with a table of the patterns.
struct GrammarDerivedNounsView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .derived) {
            leadSection
            doerSection
            maSdarSection
            qualitySection
            placeSection
            intensiveSection
            GrammarRelatedSection([.roots, .verbForms, .diptotes, .idaafah])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "A root gives verbs, and it gives nouns. From one verb Arabic builds, each on a fixed pattern, the one who does it, the thing it is done to, the doing itself, where and when it is done, and more. Learn the patterns once and a great many Quran words explain themselves."), eyebrow: String(localized: "IN SHORT"))

            ArticleTableCard(String(localized: "The patterns"),
                             columns: [String(localized: "Kind"), String(localized: "Pattern"), String(localized: "Example")],
                             rows: [[String(localized: "The doer (ism faa\u{2019}il)"), "فَاعِل", "كَاتِب، عَالِم"],
                                    [String(localized: "The done-to (ism maf\u{2019}ool)"), "مَفۡعُول", "مَكۡتُوب، مَغۡضُوب"],
                                    [String(localized: "The doing (maSdar)"), String(localized: "learned with each verb"), "ذِكۡر، زِلۡزَال"],
                                    [String(localized: "A lasting quality (Sifah mushabbahah)"), "فَعِيل", "كَرِيم، عَظِيم"],
                                    [String(localized: "More or most (ism at-tafDeel)"), "أَفۡعَل", "أَكۡبَر، أَعۡلَم"],
                                    [String(localized: "Place and time"), "مَفۡعَل، مَفۡعِل", "مَطۡلَع، مَجۡلِس"],
                                    [String(localized: "The tool (ism al-aalah)"), "مِفۡعَال", "مِيزَان، مِفۡتَاح"],
                                    [String(localized: "Much or often (mubaalaghah)"), "فَعَّال، فَعُول", "غَفَّار، غَفُور"]],
                             note: String(localized: "The patterns are for a plain three-letter verb. A verb with added letters makes its doer and done-to with mu- instead."))
        }
    }

    private var doerSection: some View {
        Section {
            GrammarExampleRow(arabic: "مَٰلِكِ يَوۡمِ ٱلدِّينِ", reference: "1:4", reading: "maaliki yawmi d-deen",
                              note: String(localized: "Sovereign of the Day of Recompense: maalik, the one who owns, from malaka"), focus: ["مَٰلِكِ"])
            GrammarExampleRow(arabic: "غَيۡرِ ٱلۡمَغۡضُوبِ عَلَيۡهِمۡ", reference: "1:7", reading: "ghayri l-maghDoobi \u{2018}alayhim",
                              note: String(localized: "Not of those who have evoked anger: maghDoob, the one angered at"), focus: ["ٱلۡمَغۡضُوبِ"])
            GrammarExampleRow(arabic: "وَنَحۡنُ لَهُۥ مُسۡلِمُونَ", reference: "2:136", reading: "wa naHnu lahoo muslimoon",
                              note: String(localized: "And we are Muslims to Him: muslim, one who submits, from aslama"), focus: ["مُسۡلِمُونَ"])
            GrammarExampleRow(arabic: "أَنَّهُۥ مُنَزَّلٞ مِّن رَّبِّكَ", reference: "6:114", reading: "annahoo munazzalum mir rabbik",
                              note: String(localized: "That it is sent down from your Lord: munazzal, sent down, from nazzala"), focus: ["مُنَزَّلٞ"])
        } header: {
            Text("THE DOER AND THE DONE-TO")
        } footer: {
            Text("From a plain three-letter verb the doer is faa\u{2019}il and the done-to maf\u{2019}ool. From a verb with added letters both start with mu- and keep the verb\u{2019}s shape: a kasra before the last letter for the doer (muslim, mustaqeem), a fatha for the done-to (munazzal).")
        }
    }

    private var maSdarSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِذَا زُلۡزِلَتِ ٱلۡأَرۡضُ زِلۡزَالَهَا", reference: "99:1", reading: "idhaa zulzilati l-arDu zilzaalahaa",
                              note: String(localized: "When the earth is shaken with its earthquake: zilzaal, the shaking, from zalzala"), focus: ["زِلۡزَالَهَا"])
            GrammarExampleRow(arabic: "وَلَذِكۡرُ ٱللَّهِ أَكۡبَرُ", reference: "29:45", reading: "wa la-dhikru llaahi akbar",
                              note: String(localized: "And the remembrance of Allah is greater: dhikr, remembering, from dhakara"), focus: ["وَلَذِكۡرُ"])
        } header: {
            Text("THE DOING ITSELF")
        } footer: {
            Text("The maSdar names the action with no doer and no time: dhikr is remembering, not he remembered. A plain verb\u{2019}s maSdar is learned with the verb (fatH, dhikr, khurooj); a verb with added letters has a fixed one (ta\u{2018}leem from \u{2018}allama, istighfaar from istaghfara).")
        }
    }

    private var qualitySection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّهُۥ لَقَوۡلُ رَسُولٖ كَرِيمٖ", reference: "69:40", reading: "innahoo la-qawlu rasoolin kareem",
                              note: String(localized: "Indeed, it is the word of a noble Messenger: kareem, noble, a quality that lasts"), focus: ["كَرِيمٖ"])
            GrammarExampleRow(arabic: "وَٱللَّهُ أَعۡلَمُ بِمَا وَضَعَتۡ", reference: "3:36", reading: "wallaahu a\u{2018}lamu bimaa waDa\u{2018}at",
                              note: String(localized: "And Allah was most knowing of what she delivered: a\u{2018}lam, more or most knowing"), focus: ["أَعۡلَمُ"])
            GrammarExampleRow(arabic: "سَبِّحِ ٱسۡمَ رَبِّكَ ٱلۡأَعۡلَى", reference: "87:1", reading: "sabbiHi sma rabbika l-a\u{2018}laa",
                              note: String(localized: "Exalt the name of your Lord, the Most High: with the article, the most"), focus: ["ٱلۡأَعۡلَى"])
        } header: {
            Text("A LASTING QUALITY, AND MORE OR MOST")
        } footer: {
            Text("A Sifah mushabbahah (kareem, Hasan, \u{2018}aZeem) says what someone is, not what they did once. Af\u{2018}al compares: a\u{2018}lam is more knowing, and with the article or an owner after it, the most knowing. Its feminine is fu\u{2018}laa, like kubraa from akbar.")
        }
    }

    private var placeSection: some View {
        Section {
            GrammarExampleRow(arabic: "مِّنَ ٱلۡمَسۡجِدِ ٱلۡحَرَامِ", reference: "17:1", reading: "mina l-masjidi l-Haraam",
                              note: String(localized: "From al-Masjid al-Haram: masjid, the place of prostration"), focus: ["ٱلۡمَسۡجِدِ"])
            GrammarExampleRow(arabic: "رَّبُّ ٱلۡمَشۡرِقِ وَٱلۡمَغۡرِبِ", reference: "73:9", reading: "rabbu l-mashriqi wal-maghrib",
                              note: String(localized: "The Lord of the East and the West: where the sun rises and where it sets"), focus: ["ٱلۡمَشۡرِقِ", "وَٱلۡمَغۡرِبِ"])
            GrammarExampleRow(arabic: "سَلَٰمٌ هِيَ حَتَّىٰ مَطۡلَعِ ٱلۡفَجۡرِ", reference: "97:5", reading: "salaamun hiya Hattaa maTla\u{2018}i l-fajr",
                              note: String(localized: "Peace it is until the emergence of dawn: maTla\u{2018}, the time of rising"), focus: ["مَطۡلَعِ"])
            GrammarExampleRow(arabic: "وَوَضَعَ ٱلۡمِيزَانَ", reference: "55:7", reading: "wa waDa\u{2018}a l-meezaan",
                              note: String(localized: "And imposed the balance: meezaan, the tool of weighing, from wazana"), focus: ["ٱلۡمِيزَانَ"])
        } header: {
            Text("PLACE, TIME AND TOOL")
        } footer: {
            Text("Place and time share one pattern with ma- in front: maf\u{2018}al (maTla\u{2018}), or maf\u{2018}il when the present tense has a kasra (majlis, from yajlisu). A few common words take maf\u{2018}il anyway: masjid, mashriq, maghrib. The tool takes mi- in front: meezaan (from wazana, its waaw turned to a yaa after the kasra) and miftaaH, a key.")
        }
    }

    private var intensiveSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّ ٱللَّهَ هُوَ ٱلرَّزَّاقُ", reference: "51:58", reading: "inna llaaha huwa r-razzaaq",
                              note: String(localized: "Indeed, it is Allah who is the Provider: razzaaq, who provides again and again"), focus: ["ٱلرَّزَّاقُ"])
            GrammarExampleRow(arabic: "وَإِنِّي لَغَفَّارٞ لِّمَن تَابَ", reference: "20:82", reading: "wa innee la-ghaffaarul liman taab",
                              note: String(localized: "And indeed, I am the Perpetual Forgiver of whoever repents: ghaffaar, forgiving much"), focus: ["لَغَفَّارٞ"])
        } header: {
            Text("MUCH, AND OFTEN")
        } footer: {
            Text("Fa\u{2018}\u{2018}aal and fa\u{2018}ool say a thing is done much or often: ghaffaar and ghafoor say more than ghaafir, one who forgives. Many of the names of Allah are on these patterns.")
        }
    }
}
