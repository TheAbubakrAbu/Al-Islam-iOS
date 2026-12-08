import SwiftUI

// THE SENTENCE pages of Arabic Grammar (index: ArabicGrammarFoundations.swift, 2026-12-06): the nominal
// sentence, the verbal sentence, kaana and inna with their sisters, the idaafah and the adjective. Each
// is a `GrammarPage` of worked rows, the rule said once in a footer; Quran phrases are the Hafs text at
// their reference (Scripts/verify_grammar_quotes.py), the teaching words written the Quran's way.

// MARK: - The nominal sentence

/// The mubtada' and the khabar: both raf', the three kinds of khabar, when the khabar comes first, a
/// sentence or a phrase, and the two families of words that take a nominal sentence over.
struct GrammarNominalSentenceView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .nominal) {
            leadSection
            twoPartsSection
            khabarKindsSection
            frontedSection
            sentenceOrPhraseSection
            changesSection
            GrammarRelatedSection([.verbal, .kaana, .inna, .adjectives])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "A nominal sentence (al-jumlah al-ismiyyah) opens on a noun. It has two parts: the mubtada\u{2019}, what you are talking about, and the khabar, what you say about it. Arabic needs no word for is: the two side by side are the whole sentence."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var twoPartsSection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱللَّهُ ٱلصَّمَدُ", reference: "112:2", reading: "allaahu S-Samad",
                              note: String(localized: "Allah, the Eternal Refuge: Allah is the mubtada\u{2019}, aS-Samad the khabar"), focus: ["ٱلصَّمَدُ"])
            GrammarExampleRow(arabic: "مُّحَمَّدٞ رَّسُولُ ٱللَّهِ", reference: "48:29", reading: "muHammadur rasoolu llaah",
                              note: String(localized: "Muhammad is the Messenger of Allah: the khabar is rasoolu llaah"), focus: ["رَّسُولُ"])
        } header: {
            Text("THE TWO PARTS")
        } footer: {
            Text("Both parts are raf\u{2019}: a damma, or dammatayn on a word with no ٱلۡ. Read the second row aloud and you hear it twice: muHammad-un, rasool-u.")
        }
    }

    private var khabarKindsSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَٱللَّهُ غَفُورٞ رَّحِيمٞ", reference: "3:31", reading: "wallaahu ghafoorur raHeem",
                              note: String(localized: "And Allah is Forgiving and Merciful: the khabar is a word, here two of them"), focus: ["غَفُورٞ", "رَّحِيمٞ"])
            GrammarExampleRow(arabic: "ٱلۡحَمۡدُ لِلَّهِ", reference: "1:2", reading: "al-Hamdu lillaah",
                              note: String(localized: "All praise is due to Allah: the khabar is a phrase, lillaah, to Allah"), focus: ["لِلَّهِ"])
            GrammarExampleRow(arabic: "وَٱللَّهُ يَعۡلَمُ وَأَنتُمۡ لَا تَعۡلَمُونَ", reference: "2:216", reading: "wallaahu ya\u{2018}lamu wa antum laa ta\u{2018}lamoon",
                              note: String(localized: "And Allah knows, while you know not: the khabar is a whole sentence, twice"), focus: ["يَعۡلَمُ", "لَا تَعۡلَمُونَ"])
        } header: {
            Text("THREE KINDS OF KHABAR")
        } footer: {
            Text("A khabar is a word, a phrase or a sentence. The phrase is a harf of jarr with its noun, or a word of time or place like \u{2018}inda (with) and fawqa (above); grammarians call it shibh al-jumlah, almost a sentence. A sentence khabar holds a word that points back to the mubtada\u{2019}: in ya\u{2018}lamu it is the he hidden in the verb.")
        }
    }

    private var frontedSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَلَهُمۡ عَذَابٌ عَظِيمٞ", reference: "2:7", reading: "wa lahum \u{2018}adhaabun \u{2018}aZeem",
                              note: String(localized: "And for them is a great punishment: the phrase lahum comes first"), focus: ["وَلَهُمۡ"])
            GrammarExampleRow(arabic: "لَكُمۡ دِينُكُمۡ وَلِيَ دِينِ", reference: "109:6", reading: "lakum deenukum wa liya deen",
                              note: String(localized: "For you is your religion, and for me is my religion: first, to mean yours and yours alone"), focus: ["لَكُمۡ", "وَلِيَ"])
        } header: {
            Text("WHEN THE KHABAR COMES FIRST")
        } footer: {
            Text("Arabic does not open a sentence on an indefinite noun, so when the mubtada\u{2019} has no ٱلۡ and the khabar is a phrase, the phrase goes first, as in the first row. A khabar can also come first to stress or to limit, as in the second. Either way the jobs stay the same: \u{2018}adhaab and deen are still the mubtada\u{2019}.")
        }
    }

    private var sentenceOrPhraseSection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱلۡبَيۡتُ كَبِيرٌ", reading: "al-baytu kabeer",
                              note: String(localized: "The house is big: kabeer has no al, so it is a khabar"), focus: ["كَبِيرٌ"])
            GrammarExampleRow(arabic: "ٱلۡبَيۡتُ ٱلۡكَبِيرُ", reading: "al-baytu l-kabeer",
                              note: String(localized: "The big house: both have al, so the second only describes the first"), focus: ["ٱلۡكَبِيرُ"])
            GrammarExampleRow(arabic: "وَأُوْلَٰٓئِكَ هُمُ ٱلۡمُفۡلِحُونَ", reference: "2:5", reading: "wa ulaa\u{2019}ika humu l-mufliHoon",
                              note: String(localized: "And it is those who are the successful: hum between them makes a sentence"), focus: ["هُمُ"])
        } header: {
            Text("A SENTENCE OR A PHRASE?")
        } footer: {
            Text("The mubtada\u{2019} is usually definite and the khabar usually not, and that is how you hear where one ends. When both are definite, the second can be taken for an adjective, so a pronoun between them (huwa, hiya, hum), called Dameer al-faSl, marks the break, as in the last row.")
        }
    }

    private var changesSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّ ٱللَّهَ غَفُورٞ رَّحِيمٞ", reference: "2:182", reading: "inna llaaha ghafoorur raHeem",
                              note: String(localized: "Indeed, Allah is Forgiving and Merciful: after inna, Allah turns naSb"), focus: ["إِنَّ", "ٱللَّهَ"])
            GrammarExampleRow(arabic: "وَكَانَ ٱللَّهُ غَفُورٗا رَّحِيمٗا", reference: "4:100", reading: "wa kaana llaahu ghafoorar raHeemaa",
                              note: String(localized: "And Allah is ever Forgiving and Merciful: after kaana, the khabar turns naSb"), focus: ["وَكَانَ", "غَفُورٗا", "رَّحِيمٗا"])
        } header: {
            Text("WHAT CAN CHANGE IT")
        } footer: {
            Text("Two families of words take over a nominal sentence and change one of its endings. Kaana and its sisters leave the mubtada\u{2019} raf\u{2019} and make the khabar naSb; inna and its sisters do the opposite. Each family has a page of its own.")
        }
    }
}

// MARK: - The verbal sentence

/// The verb, its doer and its object: the usual order and its endings, a doer inside the verb, one
/// verb for many doers, the object put first, two objects, and the passive's deputy doer.
struct GrammarVerbalSentenceView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .verbal) {
            leadSection
            threePartsSection
            doerInVerbSection
            oneVerbSection
            objectFirstSection
            twoObjectsSection
            passiveSection
            GrammarRelatedSection([.nominal, .objects, .verb, .pronouns])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "A verbal sentence (al-jumlah al-fi\u{2019}liyyah) opens on a verb. After it comes the faa\u{2019}il, who does it, in raf\u{2019}, and then the maf\u{2019}ool bihi, what it is done to, in naSb. The endings carry who did what, so the order can bend without the meaning changing."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var threePartsSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَعَصَىٰٓ ءَادَمُ رَبَّهُۥ", reference: "20:121", reading: "wa \u{2018}aSaa aadamu rabbah",
                              note: String(localized: "And Adam disobeyed his Lord: the verb, the doer aadamu, then the object rabbahu"), focus: ["ءَادَمُ", "رَبَّهُۥ"])
            GrammarExampleRow(arabic: "وَقَتَلَ دَاوُۥدُ جَالُوتَ", reference: "2:251", reading: "wa qatala daawoodu jaaloot",
                              note: String(localized: "And David killed Goliath: daawoodu is raf\u{2019}, jaaloota naSb"), focus: ["دَاوُۥدُ", "جَالُوتَ"])
        } header: {
            Text("THE THREE PARTS")
        } footer: {
            Text("The usual order is the verb, then the doer (faa\u{2019}il) in raf\u{2019}, then what it is done to (maf\u{2019}ool bihi) in naSb. Swap the two endings and you swap who did what: that is why they matter more than the order.")
        }
    }

    private var doerInVerbSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَلَقَدۡ كَرَّمۡنَا بَنِيٓ ءَادَمَ", reference: "17:70", reading: "wa laqad karramnaa banee aadam",
                              note: String(localized: "And We have certainly honored the children of Adam: the doer is -naa, we"), focus: ["كَرَّمۡنَا"])
            GrammarExampleRow(arabic: "عَلَّمَ ٱلۡإِنسَٰنَ مَا لَمۡ يَعۡلَمۡ", reference: "96:5", reading: "\u{2018}allama l-insaana maa lam ya\u{2018}lam",
                              note: String(localized: "Taught man that which he knew not: no doer is written; it is he, Allah, hidden in the verb"), focus: ["عَلَّمَ"])
        } header: {
            Text("THE DOER INSIDE THE VERB")
        } footer: {
            Text("Every verb has a doer. With no noun after it, the doer is a pronoun, either joined to the verb (-naa, we; -tu, I; -oo, they) or hidden in it (he, she, I, we, you), as in \u{2018}allama.")
        }
    }

    private var oneVerbSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِذَا جَآءَكَ ٱلۡمُنَٰفِقُونَ", reference: "63:1", reading: "idhaa jaa\u{2019}aka l-munaafiqoon",
                              note: String(localized: "When the hypocrites come to you: a plural doer, and the verb is still singular"), focus: ["جَآءَكَ"])
            GrammarExampleRow(arabic: "إِذۡ قَالَتِ ٱمۡرَأَتُ عِمۡرَٰنَ", reference: "3:35", reading: "idh qaalati mra\u{2019}atu \u{2018}imraan",
                              note: String(localized: "When the wife of \u{2018}Imraan said: a woman as the doer, so the verb takes -t"), focus: ["قَالَتِ"])
            GrammarExampleRow(arabic: "قَالَتِ ٱلۡأَعۡرَابُ ءَامَنَّا", reference: "49:14", reading: "qaalati l-a\u{2018}raabu aamannaa",
                              note: String(localized: "The bedouins say, We have believed: a broken plural, and the verb may take -t"), focus: ["قَالَتِ"])
        } header: {
            Text("ONE VERB FOR MANY")
        } footer: {
            Text("A verb that comes before its doer stays singular even when the doer is two or many: jaa\u{2019}a, not jaa\u{2019}oo. It does follow the doer\u{2019}s gender, so a woman takes the -t of she (qaalat). A broken plural, like al-a\u{2018}raab, may take the verb either way.")
        }
    }

    private var objectFirstSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَإِذِ ٱبۡتَلَىٰٓ إِبۡرَٰهِـۧمَ رَبُّهُۥ", reference: "2:124", reading: "wa idhi btalaa ibraaheema rabbuh",
                              note: String(localized: "When Abraham was tried by his Lord: ibraaheema, the object, stands before the doer rabbuhu"), focus: ["إِبۡرَٰهِـۧمَ"])
            GrammarExampleRow(arabic: "إِنَّمَا يَخۡشَى ٱللَّهَ مِنۡ عِبَادِهِ ٱلۡعُلَمَٰٓؤُاْ", reference: "35:28", reading: "innamaa yakhsha llaaha min \u{2018}ibaadihi l-\u{2018}ulamaa\u{2019}",
                              note: String(localized: "Only those fear Allah, from among His servants, who have knowledge: Allah is the object, al-\u{2018}ulamaa\u{2019}u the doer"), focus: ["ٱللَّهَ", "ٱلۡعُلَمَٰٓؤُاْ"])
        } header: {
            Text("WHEN THE OBJECT COMES FIRST")
        } footer: {
            Text("Because the endings say who did what, the object can stand before the doer. In 2:124 it must: the doer rabbuhu carries -hu, which points back to Ibraaheem, and a pronoun is not put before the word it stands for. In 35:28 the doer is held to the end because innamaa limits the last word: none but those with knowledge truly fear Him.")
        }
    }

    private var twoObjectsSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَعَلَّمَ ءَادَمَ ٱلۡأَسۡمَآءَ كُلَّهَا", reference: "2:31", reading: "wa \u{2018}allama aadama l-asmaa\u{2019}a kullahaa",
                              note: String(localized: "And He taught Adam the names, all of them: aadama and al-asmaa\u{2019}a are two objects"), focus: ["ءَادَمَ", "ٱلۡأَسۡمَآءَ"])
            GrammarExampleRow(arabic: "إِنَّآ أَعۡطَيۡنَٰكَ ٱلۡكَوۡثَرَ", reference: "108:1", reading: "innaa a\u{2018}Taynaaka l-kawthar",
                              note: String(localized: "Indeed, We have granted you al-Kawthar: the doer -naa, then two objects, -ka and al-kawthara"), focus: ["ٱلۡكَوۡثَرَ"])
            GrammarExampleRow(arabic: "وَءَاتَىٰهُ ٱللَّهُ ٱلۡمُلۡكَ وَٱلۡحِكۡمَةَ", reference: "2:251", reading: "wa aataahu llaahu l-mulka wal-Hikmah",
                              note: String(localized: "And Allah gave him the kingship and prophethood: the object -hu rides on the verb, ahead of the doer"), focus: ["وَءَاتَىٰهُ"])
        } header: {
            Text("TWO OBJECTS")
        } footer: {
            Text("Some verbs take two objects, both naSb: to teach someone something, to give someone something. An object that is a joined pronoun (-hu, -ka) sits on the verb itself, ahead of the doer and of the second object.")
        }
    }

    private var passiveSection: some View {
        Section {
            GrammarExampleRow(arabic: "كُتِبَ عَلَيۡكُمُ ٱلصِّيَامُ", reference: "2:183", reading: "kutiba \u{2018}alaykumu S-Siyaam",
                              note: String(localized: "Decreed upon you is fasting: kutiba is passive, and aS-Siyaamu takes the doer\u{2019}s raf\u{2019}"), focus: ["كُتِبَ", "ٱلصِّيَامُ"])
            GrammarExampleRow(arabic: "وَقُضِيَ ٱلۡأَمۡرُ", reference: "2:210", reading: "wa quDiya l-amr",
                              note: String(localized: "And the matter is decided: al-amru stands in for the doer, raf\u{2019}"), focus: ["ٱلۡأَمۡرُ"])
        } header: {
            Text("WHEN NO DOER IS NAMED")
        } footer: {
            Text("Leave the doer unnamed and the verb turns passive (in the past, a damma on the first letter and a kasra before the last), and the object steps into the doer\u{2019}s place and takes its raf\u{2019}. Grammarians call it naa\u{2019}ib al-faa\u{2019}il, the doer\u{2019}s deputy.")
        }
    }
}

// MARK: - Kaana and its sisters

/// Kaana and the twelve words that work like it: the ism stays raf' and the khabar turns naSb. Kaana
/// itself, the sisters in a table, laysa, the four that mean still and maa daama, and kaana with no khabar.
struct GrammarKaanaView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .kaana) {
            leadSection
            kaanaSection
            sistersSection
            laysaSection
            stillSection
            completeSection
            GrammarRelatedSection([.nominal, .inna, .negation, .fiveNouns])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Kaana, was, and the words like it stand before a nominal sentence and give it a time, a change or a denial. The mubtada\u{2019} stays raf\u{2019} and is now called kaana\u{2019}s ism; the khabar turns naSb and is called kaana\u{2019}s khabar."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var kaanaSection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱلۡبَيۡتُ كَبِيرٌ", reading: "al-baytu kabeer",
                              note: String(localized: "The house is big: two parts, both raf\u{2019}"), focus: ["كَبِيرٌ"])
            GrammarExampleRow(arabic: "كَانَ ٱلۡبَيۡتُ كَبِيرًا", reading: "kaana l-baytu kabeeraa",
                              note: String(localized: "The house was big: al-baytu stays raf\u{2019}, kabeeran turns naSb"), focus: ["كَبِيرًا"])
            GrammarExampleRow(arabic: "وَكَانَ ٱللَّهُ عَلِيمًا حَكِيمٗا", reference: "4:17", reading: "wa kaana llaahu \u{2018}aleeman Hakeemaa",
                              note: String(localized: "And Allah is ever Knowing and Wise: Allah is the ism, \u{2018}aleeman and Hakeeman the khabar"), focus: ["عَلِيمًا", "حَكِيمٗا"])
            GrammarExampleRow(arabic: "إِذۡ كُنتُمۡ أَعۡدَآءٗ", reference: "3:103", reading: "idh kuntum a\u{2018}daa\u{2019}an",
                              note: String(localized: "When you were enemies: the ism is -tum on the verb, the khabar a\u{2018}daa\u{2019}an"), focus: ["أَعۡدَآءٗ"])
        } header: {
            Text("KAANA: WAS")
        } footer: {
            Text("Kaana changes only the khabar\u{2019}s ending. Its ism can be a noun after it or a pronoun on it (kuntum, you were). Said of Allah, kaana tells what is always so, not what once was: Allah is ever Knowing.")
        }
    }

    private var sistersSection: some View {
        Section {
            ArticleTableCard(String(localized: "Kaana and its sisters"),
                             columns: [String(localized: "Word"), String(localized: "Arabic"), String(localized: "Meaning")],
                             rows: [
                                ["kaana", "كَانَ", String(localized: "was, used to be")],
                                ["aSbaHa", "أَصۡبَحَ", String(localized: "was in the morning; became")],
                                ["aDHaa", "أَضۡحَىٰ", String(localized: "was in the late morning; became")],
                                ["amsaa", "أَمۡسَىٰ", String(localized: "was in the evening; became")],
                                ["Zalla", "ظَلَّ", String(localized: "was all day; became")],
                                ["baata", "بَاتَ", String(localized: "was at night")],
                                ["Saara", "صَارَ", String(localized: "became, turned into")],
                                ["laysa", "لَيۡسَ", String(localized: "is not")],
                                ["maa zaala", "مَا زَالَ", String(localized: "is still")],
                                ["maa bariHa", "مَا بَرِحَ", String(localized: "is still")],
                                ["maa fati\u{2019}a", "مَا فَتِئَ", String(localized: "is still")],
                                ["maa nfakka", "مَا ٱنفَكَّ", String(localized: "is still")],
                                ["maa daama", "مَا دَامَ", String(localized: "as long as")],
                             ])
            GrammarExampleRow(arabic: "فَأَصۡبَحۡتُم بِنِعۡمَتِهِۦٓ إِخۡوَٰنٗا", reference: "3:103", reading: "fa aSbaHtum bini\u{2018}matihee ikhwaanaa",
                              note: String(localized: "And you became, by His favor, brothers: aSbaHa, and ikhwaanan is its khabar"), focus: ["إِخۡوَٰنٗا"])
            GrammarExampleRow(arabic: "ظَلَّ وَجۡهُهُۥ مُسۡوَدّٗا", reference: "16:58", reading: "Zalla wajhuhu muswaddaa",
                              note: String(localized: "His face becomes dark: Zalla; wajhuhu stays raf\u{2019}, muswaddan is naSb"), focus: ["مُسۡوَدّٗا"])
        } header: {
            Text("THE SISTERS")
        } footer: {
            Text("Each sister adds its own shade: a time of day (aSbaHa, aDHaa, amsaa, Zalla, baata), a change (Saara), a denial (laysa), or a lasting (the four with maa, and maa daama). The time-of-day words often mean simply became. All of them work alike: ism raf\u{2019}, khabar naSb.")
        }
    }

    private var laysaSection: some View {
        Section {
            GrammarExampleRow(arabic: "لَيۡسَ كَمِثۡلِهِۦ شَيۡءٞ", reference: "42:11", reading: "laysa kamithlihee shay\u{2019}",
                              note: String(localized: "There is nothing like unto Him: the ism shay\u{2019}un comes last, after the phrase kamithlihi, its khabar"), focus: ["شَيۡءٞ"])
            GrammarExampleRow(arabic: "لَّيۡسَ ٱلۡبِرَّ أَن تُوَلُّواْ وُجُوهَكُمۡ", reference: "2:177", reading: "laysa l-birra an tuwalloo wujoohakum",
                              note: String(localized: "Righteousness is not that you turn your faces: al-birra is the khabar, naSb, put first"), focus: ["ٱلۡبِرَّ"])
            GrammarExampleRow(arabic: "أَلَيۡسَ ٱللَّهُ بِكَافٍ عَبۡدَهُۥ", reference: "39:36", reading: "alaysa llaahu bikaafin \u{2018}abdah",
                              note: String(localized: "Is not Allah sufficient for His Servant: the khabar kaafin takes an extra bi-"), focus: ["بِكَافٍ"])
        } header: {
            Text("LAYSA: IS NOT")
        } footer: {
            Text("Laysa denies. Its khabar may come before its ism, as in the first two rows, and it often takes an extra bi-, which makes it jarr to look at while it stays naSb in its place in the sentence. Laysa has only this one form with its endings (lastu, laysat): no present and no command.")
        }
    }

    private var stillSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَلَا يَزَالُونَ مُخۡتَلِفِينَ", reference: "11:118", reading: "wa laa yazaaloona mukhtalifeen",
                              note: String(localized: "But they will not cease to differ: the ism is -oona, the khabar mukhtalifeena, naSb with a yaa"), focus: ["مُخۡتَلِفِينَ"])
            GrammarExampleRow(arabic: "لَن نَّبۡرَحَ عَلَيۡهِ عَٰكِفِينَ", reference: "20:91", reading: "lan nabraHa \u{2018}alayhi \u{2018}aakifeen",
                              note: String(localized: "We will never cease being devoted to the calf: bariHa after lan, and \u{2018}aakifeena is its khabar"), focus: ["عَٰكِفِينَ"])
            GrammarExampleRow(arabic: "مَا دُمۡتُ حَيّٗا", reference: "19:31", reading: "maa dumtu Hayyaa",
                              note: String(localized: "As long as I remain alive: maa daama; -tu is the ism, Hayyan the khabar"), focus: ["حَيّٗا"])
        } header: {
            Text("STILL, AND AS LONG AS")
        } footer: {
            Text("Zaala, bariHa, fati\u{2019}a and infakka all mean stopped, so they work only with a denial before them (maa, laa, lan): did not stop, still. Maa daama, as long as, needs the maa of time in front of it.")
        }
    }

    private var completeSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَإِن كَانَ ذُو عُسۡرَةٖ", reference: "2:280", reading: "wa in kaana dhoo \u{2018}usrah",
                              note: String(localized: "And if someone is in hardship: kaana means there is, and dhoo is its doer, raf\u{2019}"), focus: ["ذُو"])
        } header: {
            Text("KAANA WITH NO KHABAR")
        } footer: {
            Text("Sometimes kaana means simply happened or there is. It then takes a doer in raf\u{2019} and no khabar, and grammarians call it kaana taammah, the complete kaana. Dhoo, one who has, shows its raf\u{2019} with a waaw: it is one of the five nouns.")
        }
    }
}

// MARK: - Inna and its sisters

/// Inna and its five sisters: the ism turns naSb and the khabar stays raf'. Inna or anna, the sisters'
/// meanings, the la- of emphasis and a khabar put first, innamaa, and the laa that denies a whole kind.
struct GrammarInnaView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .inna) {
            leadSection
            innaSection
            innaOrAnnaSection
            sistersSection
            emphasisSection
            innamaaSection
            laaSection
            GrammarRelatedSection([.nominal, .kaana, .exception, .negation])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Inna, indeed, and its five sisters stand before a nominal sentence and work the other way from kaana: the mubtada\u{2019} turns naSb and is now called their ism, and the khabar stays raf\u{2019}. Each one adds a meaning: certainty, likeness, a but, a wish or a hope."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var innaSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّ ٱلۡبَيۡتَ كَبِيرٌ", reading: "inna l-bayta kabeer",
                              note: String(localized: "Indeed, the house is big: al-baytu turns naSb, al-bayta"), focus: ["ٱلۡبَيۡتَ"])
            GrammarExampleRow(arabic: "إِنَّ ٱللَّهَ عَلَىٰ كُلِّ شَيۡءٖ قَدِيرٞ", reference: "2:20", reading: "inna llaaha \u{2018}alaa kulli shay\u{2019}in qadeer",
                              note: String(localized: "Indeed, Allah is over all things competent: Allah is naSb, qadeerun raf\u{2019}"), focus: ["ٱللَّهَ", "قَدِيرٞ"])
            GrammarExampleRow(arabic: "إِنَّ ٱللَّهَ مَعَ ٱلصَّٰبِرِينَ", reference: "2:153", reading: "inna llaaha ma\u{2018}a S-Saabireen",
                              note: String(localized: "Indeed, Allah is with the patient: the khabar is a phrase, ma\u{2018}a S-Saabireen"), focus: ["مَعَ ٱلصَّٰبِرِينَ"])
        } header: {
            Text("INNA: INDEED")
        } footer: {
            Text("The ism of inna is naSb. Its khabar stays raf\u{2019}, or is a phrase or a sentence, the same three kinds the Nominal Sentence page shows. Inna opens a sentence, and it is the form used after qaala (said).")
        }
    }

    private var innaOrAnnaSection: some View {
        Section {
            GrammarExampleRow(arabic: "أَلَمۡ تَعۡلَمۡ أَنَّ ٱللَّهَ عَلَىٰ كُلِّ شَيۡءٖ قَدِيرٌ", reference: "2:106", reading: "alam ta\u{2018}lam anna llaaha \u{2018}alaa kulli shay\u{2019}in qadeer",
                              note: String(localized: "Do you not know that Allah is over all things competent: anna, that, after know"), focus: ["أَنَّ"])
        } header: {
            Text("INNA OR ANNA")
        } footer: {
            Text("Anna (that) is inna inside a bigger sentence: what it brings is itself one part of that sentence, here the thing you know. This row and 2:20 above end in the same words; only inna or anna tells them apart.")
        }
    }

    private var sistersSection: some View {
        Section {
            ArticleTableCard(String(localized: "Inna and its sisters"),
                             columns: [String(localized: "Word"), String(localized: "Arabic"), String(localized: "Meaning")],
                             rows: [
                                ["inna", "إِنَّ", String(localized: "indeed")],
                                ["anna", "أَنَّ", String(localized: "that")],
                                ["ka\u{2019}anna", "كَأَنَّ", String(localized: "as if, as though")],
                                ["laakinna", "لَٰكِنَّ", String(localized: "but")],
                                ["layta", "لَيۡتَ", String(localized: "if only (a wish)")],
                                ["la\u{2018}alla", "لَعَلَّ", String(localized: "perhaps, so that (a hope)")],
                             ])
            GrammarExampleRow(arabic: "كَأَنَّهُم بُنۡيَٰنٞ مَّرۡصُوصٞ", reference: "61:4", reading: "ka\u{2019}annahum bunyaanum marSooS",
                              note: String(localized: "As though they are a structure joined firmly: the ism is -hum, bunyaanun the khabar"), focus: ["بُنۡيَٰنٞ"])
            GrammarExampleRow(arabic: "وَلَٰكِنَّ ٱللَّهَ ذُو فَضۡلٍ عَلَى ٱلۡعَٰلَمِينَ", reference: "2:251", reading: "wa laakinna llaaha dhoo faDlin \u{2018}ala l-\u{2018}aalameen",
                              note: String(localized: "But Allah is full of bounty to the worlds: Allah is naSb after laakinna, dhoo raf\u{2019}"), focus: ["ٱللَّهَ", "ذُو"])
            GrammarExampleRow(arabic: "يَٰلَيۡتَنِي كُنتُ تُرَٰبَۢا", reference: "78:40", reading: "yaa laytanee kuntu turaabaa",
                              note: String(localized: "Oh, I wish that I were dust: layta; its ism is -nee, its khabar the sentence kuntu turaaban"), focus: ["يَٰلَيۡتَنِي"])
            GrammarExampleRow(arabic: "لَعَلَّ ٱللَّهَ يُحۡدِثُ بَعۡدَ ذَٰلِكَ أَمۡرٗا", reference: "65:1", reading: "la\u{2018}alla llaaha yuHdithu ba\u{2018}da dhaalika amraa",
                              note: String(localized: "Perhaps Allah will bring about after that a matter: Allah is naSb, the khabar a sentence"), focus: ["لَعَلَّ", "ٱللَّهَ"])
        } header: {
            Text("THE SISTERS")
        } footer: {
            Text("The ism is often a pronoun joined on (-hum, -nee, -kum), in the place of naSb. The khabar can be a word, a phrase or a whole sentence, as these rows show.")
        }
    }

    private var emphasisSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّ ٱلۡإِنسَٰنَ لَفِي خُسۡرٍ", reference: "103:2", reading: "inna l-insaana lafee khusr",
                              note: String(localized: "Indeed, mankind is in loss: la- on the khabar for more weight"), focus: ["لَفِي"])
            GrammarExampleRow(arabic: "إِنَّ رَبِّي لَسَمِيعُ ٱلدُّعَآءِ", reference: "14:39", reading: "inna rabbee lasamee\u{2018}u d-du\u{2018}aa\u{2019}",
                              note: String(localized: "Indeed, my Lord is the Hearer of supplication: la- again, on lasamee\u{2018}u"), focus: ["لَسَمِيعُ"])
            GrammarExampleRow(arabic: "إِنَّ لَدَيۡنَآ أَنكَالٗا وَجَحِيمٗا", reference: "73:12", reading: "inna ladaynaa ankaalaw wa jaHeemaa",
                              note: String(localized: "Indeed, with Us are shackles and burning fire: the khabar ladaynaa comes first, and ankaalan, the ism, is still naSb"), focus: ["أَنكَالٗا", "وَجَحِيمٗا"])
        } header: {
            Text("LA-, AND A KHABAR UP FRONT")
        } footer: {
            Text("After inna the khabar can take la-, the laam of emphasis: inna with la- is the strongest way Arabic has of saying is. When the khabar is a phrase it may also go first, but the ism keeps its naSb wherever it stands.")
        }
    }

    private var innamaaSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّمَا ٱلۡمُؤۡمِنُونَ إِخۡوَةٞ", reference: "49:10", reading: "innama l-mu\u{2019}minoona ikhwah",
                              note: String(localized: "The believers are but brothers: after innamaa, al-mu\u{2019}minoona stays raf\u{2019}"), focus: ["ٱلۡمُؤۡمِنُونَ"])
        } header: {
            Text("INNAMAA: ONLY")
        } footer: {
            Text("Add maa to inna and the pair stops working: it is the maa that holds back (maa al-kaaffah). What follows is a plain nominal sentence with both parts raf\u{2019}, and innamaa means only, nothing but.")
        }
    }

    private var laaSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَٱعۡلَمۡ أَنَّهُۥ لَآ إِلَٰهَ إِلَّا ٱللَّهُ", reference: "47:19", reading: "fa\u{2018}lam annahu laa ilaaha illa llaah",
                              note: String(localized: "So know that there is no deity except Allah: ilaaha has a fatha and no tanween"), focus: ["إِلَٰهَ"])
            GrammarExampleRow(arabic: "لَا رَيۡبَ فِيهِ", reference: "2:2", reading: "laa rayba feeh",
                              note: String(localized: "About which there is no doubt: rayba the same way, and feehi is the khabar"), focus: ["رَيۡبَ"])
        } header: {
            Text("THE LAA THAT DENIES ALL")
        } footer: {
            Text("This laa denies a whole kind, not one thing: no god at all, no doubt at all. It works like inna. Its ism is naSb in place, written with a fatha and no tanween (mabnee on a fatha), and its khabar is raf\u{2019}. In laa ilaaha illa llaah the khabar is left unsaid and understood as in truth: none has the right to be worshipped but Allah.")
        }
    }
}

// MARK: - IDaafah

/// The idaafah, X of Y: the first noun drops its tanween and takes any case, the second is always jarr.
/// What makes the pair definite, chains, a pronoun as the second noun, duals and plurals dropping their
/// noon, and where an adjective of either noun goes.
struct GrammarIdaafahView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .idaafah) {
            leadSection
            twoNounsSection
            anyCaseSection
            chainSection
            pronounSection
            noonSection
            adjectiveSection
            GrammarRelatedSection([.adjectives, .fiveNouns, .plurals, .pronouns])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "An idaafah joins two nouns into one: the X of Y. The first noun, the muDaaf, drops its tanween and takes no al; the second, the muDaaf ilayhi, is always jarr. Together they do one job in the sentence, like a single noun."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var twoNounsSection: some View {
        Section {
            GrammarExampleRow(arabic: "كِتَابٌ", reading: "kitaabun",
                              note: String(localized: "A book: tanween, on its own"))
            GrammarExampleRow(arabic: "كِتَابُ ٱللَّهِ", reading: "kitaabu llaah",
                              note: String(localized: "The Book of Allah: the tanween goes, and Allah, in jarr, makes it definite"), focus: ["ٱللَّهِ"])
            GrammarExampleRow(arabic: "بِسۡمِ ٱللَّهِ", reference: "1:1", reading: "bismi llaah",
                              note: String(localized: "In the name of Allah: ismi is the muDaaf, Allah the muDaaf ilayhi"), focus: ["ٱللَّهِ"])
            GrammarExampleRow(arabic: "رَبِّ ٱلۡعَٰلَمِينَ", reference: "1:2", reading: "rabbi l-\u{2018}aalameen",
                              note: String(localized: "Lord of the worlds: al-\u{2018}aalameena is jarr, with a yaa"), focus: ["ٱلۡعَٰلَمِينَ"])
        } header: {
            Text("THE TWO NOUNS")
        } footer: {
            Text("The second noun decides whether the pair is definite. After a definite one (Allah, a word with al, a name, a pronoun) the first is definite too: the Book of Allah. After an indefinite one it stays general: kitaabu rajulin, a man\u{2019}s book.")
        }
    }

    private var anyCaseSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَهُوَ رَبُّ ٱلۡعَرۡشِ ٱلۡعَظِيمِ", reference: "9:129", reading: "wa huwa rabbu l-\u{2018}arshi l-\u{2018}aZeem",
                              note: String(localized: "And He is the Lord of the Great Throne: rabbu is raf\u{2019}, a khabar"), focus: ["رَبُّ"])
            GrammarExampleRow(arabic: "وَلَٰكِن رَّسُولَ ٱللَّهِ وَخَاتَمَ ٱلنَّبِيِّـۧنَ", reference: "33:40", reading: "wa laakir rasoola llaahi wa khaatama n-nabiyyeen",
                              note: String(localized: "But the Messenger of Allah and last of the prophets: rasoola and khaatama are naSb"), focus: ["رَّسُولَ", "وَخَاتَمَ"])
        } header: {
            Text("THE FIRST NOUN: ANY CASE")
        } footer: {
            Text("The first noun takes whatever ending its job gives it: raf\u{2019} as a khabar, naSb as an object or the khabar of kaana, jarr after a harf as in bismi. Only the second is fixed: always jarr.")
        }
    }

    private var chainSection: some View {
        Section {
            GrammarExampleRow(arabic: "مَٰلِكِ يَوۡمِ ٱلدِّينِ", reference: "1:4", reading: "maaliki yawmi d-deen",
                              note: String(localized: "Sovereign of the Day of Recompense: yawmi is the second of one pair and the first of the next"), focus: ["يَوۡمِ"])
            GrammarExampleRow(arabic: "فَسَبِّحۡ بِٱسۡمِ رَبِّكَ ٱلۡعَظِيمِ", reference: "56:74", reading: "fasabbiH bismi rabbika l-\u{2018}aZeem",
                              note: String(localized: "So exalt the name of your Lord, the Most Great: ismi, rabbi, then -ka, three in a chain"), focus: ["رَبِّكَ"])
        } header: {
            Text("CHAINS")
        } footer: {
            Text("An idaafah can run on. Each noun in the middle is the second of one pair and the first of the next, so it is jarr and has neither al nor tanween. Only the last noun may carry either.")
        }
    }

    private var pronounSection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱعۡبُدُواْ رَبَّكُمُ", reference: "2:21", reading: "u\u{2018}budoo rabbakum",
                              note: String(localized: "Worship your Lord: rabba is the object, -kum the muDaaf ilayhi"), focus: ["رَبَّكُمُ"])
            GrammarExampleRow(arabic: "رَبِّ ٱشۡرَحۡ لِي صَدۡرِي", reference: "20:25", reading: "rabbi shraH lee Sadree",
                              note: String(localized: "My Lord, expand for me my breast: in rabbi the yaa of my has dropped; Sadree keeps it"), focus: ["رَبِّ", "صَدۡرِي"])
        } header: {
            Text("A PRONOUN AS THE SECOND")
        } footer: {
            Text("Every pronoun joined to a noun (-ka, -hu, -kum, -ee) is a muDaaf ilayhi in the place of jarr: my, your and his are idaafahs. Calling on Allah, the yaa of my often drops and its kasra stays: rabbi, my Lord.")
        }
    }

    private var noonSection: some View {
        Section {
            GrammarExampleRow(arabic: "تَبَّتۡ يَدَآ أَبِي لَهَبٖ", reference: "111:1", reading: "tabbat yadaa abee lahab",
                              note: String(localized: "May the hands of Abu Lahab be ruined: yadaani drops its noon, and abee is jarr with a yaa"), focus: ["يَدَآ", "أَبِي"])
            GrammarExampleRow(arabic: "يَٰبَنِيٓ إِسۡرَٰٓءِيلَ", reference: "2:40", reading: "yaa banee israa\u{2019}eel",
                              note: String(localized: "O Children of Israel: baneena drops its noon"), focus: ["يَٰبَنِيٓ"])
            GrammarExampleRow(arabic: "حَاضِرِي ٱلۡمَسۡجِدِ ٱلۡحَرَامِ", reference: "2:196", reading: "HaaDiri l-masjidi l-Haraam",
                              note: String(localized: "In the area of al-Masjid al-Haraam: HaaDireena, those present, drops its noon"), focus: ["حَاضِرِي"])
        } header: {
            Text("TWO OR MANY DROP THE NOON")
        } footer: {
            Text("A dual (-aani, -ayni) or a sound masculine plural (-oona, -eena) loses its last noon when it becomes the first noun of an idaafah. Abee is one of the five nouns, which show their case in a long vowel.")
        }
    }

    private var adjectiveSection: some View {
        Section {
            GrammarExampleRow(arabic: "رَبُّ ٱلۡعَرۡشِ ٱلۡكَرِيمِ", reference: "23:116", reading: "rabbu l-\u{2018}arshi l-kareem",
                              note: String(localized: "Lord of the Noble Throne: al-kareemi is jarr, so it describes the Throne"), focus: ["ٱلۡكَرِيمِ"])
            GrammarExampleRow(arabic: "ذُو ٱلۡعَرۡشِ ٱلۡمَجِيدُ", reference: "85:15", reading: "dhu l-\u{2018}arshi l-majeed",
                              note: String(localized: "Honorable Owner of the Throne: al-majeedu is raf\u{2019}, so it describes the Owner, Allah"), focus: ["ٱلۡمَجِيدُ"])
        } header: {
            Text("WHERE AN ADJECTIVE GOES")
        } footer: {
            Text("Nothing comes between the two nouns of an idaafah, so an adjective of either one waits until after both. Its ending shows which it describes: jarr for the second noun, the first noun\u{2019}s own ending for the first. In the Hafs reading of 85:15 the raf\u{2019} sets al-majeed on Allah, not on the Throne.")
        }
    }
}

// MARK: - Adjectives

/// The na't: it follows its noun in four of ten things. Agreement in each, plurals of things, an
/// adjective or a khabar, a sentence or a phrase describing an indefinite noun, and a run of adjectives.
struct GrammarAdjectivesView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .adjectives) {
            leadSection
            fourSection
            thingsSection
            adjectiveOrKhabarSection
            sentenceSection
            manySection
            GrammarRelatedSection([.nominal, .idaafah, .haalTamyeez, .gender])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "An adjective (na\u{2018}t, also called Sifah) comes after the noun it describes and copies it: its ending, its al or tanween, and, for a person, its gender and number. Grammarians say it follows its noun in four of ten things."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var fourSection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱهۡدِنَا ٱلصِّرَٰطَ ٱلۡمُسۡتَقِيمَ", reference: "1:6", reading: "ihdina S-Siraata l-mustaqeem",
                              note: String(localized: "Guide us to the straight path: naSb and definite, like aS-Siraata"), focus: ["ٱلۡمُسۡتَقِيمَ"])
            GrammarExampleRow(arabic: "وَلَهُمۡ عَذَابٌ أَلِيمُۢ", reference: "2:10", reading: "wa lahum \u{2018}adhaabun aleem",
                              note: String(localized: "And for them is a painful punishment: raf\u{2019} and indefinite"), focus: ["أَلِيمُۢ"])
            GrammarExampleRow(arabic: "فِي جَنَّةٍ عَالِيَةٖ", reference: "69:22", reading: "fee jannatin \u{2018}aaliyah",
                              note: String(localized: "In an elevated garden: jarr, indefinite and feminine"), focus: ["عَالِيَةٖ"])
            GrammarExampleRow(arabic: "فِيهِمَا عَيۡنَانِ نَضَّاخَتَانِ", reference: "55:66", reading: "feehimaa \u{2018}aynaani naDDaakhataan",
                              note: String(localized: "In both of them are two springs, spouting: dual and feminine, like \u{2018}aynaani"), focus: ["نَضَّاخَتَانِ"])
            GrammarExampleRow(arabic: "بَلۡ عِبَادٞ مُّكۡرَمُونَ", reference: "21:26", reading: "bal \u{2018}ibaadum mukramoon",
                              note: String(localized: "Rather, they are honored servants: a plural of people, so a plural adjective"), focus: ["مُّكۡرَمُونَ"])
        } header: {
            Text("FOUR OF TEN")
        } footer: {
            Text("A noun shows ten things: three cases, definite or indefinite, masculine or feminine, one, two or many. Its adjective takes four of them, one from each group. A noun made definite by a pronoun or an idaafah, like rabbuka, takes an adjective with al.")
        }
    }

    private var thingsSection: some View {
        Section {
            GrammarExampleRow(arabic: "فِيهَا سُرُرٞ مَّرۡفُوعَةٞ", reference: "88:13", reading: "feehaa sururum marfoo\u{2018}ah",
                              note: String(localized: "Within it are couches raised high: plural couches, a feminine singular adjective"), focus: ["مَّرۡفُوعَةٞ"])
            GrammarExampleRow(arabic: "وَمَسَٰكِنَ طَيِّبَةٗ", reference: "9:72", reading: "wa masaakina Tayyibatan",
                              note: String(localized: "And pleasant dwellings: the same, in naSb"), focus: ["طَيِّبَةٗ"])
            GrammarExampleRow(arabic: "أَيَّامٗا مَّعۡدُودَٰتٖ", reference: "2:184", reading: "ayyaamam ma\u{2018}doodaat",
                              note: String(localized: "A limited number of days: a feminine plural adjective, also correct"), focus: ["مَّعۡدُودَٰتٖ"])
        } header: {
            Text("PLURALS OF THINGS")
        } footer: {
            Text("A plural of things or animals, not people, is described as if it were one feminine thing: sururun marfoo\u{2018}atun, couches raised. A feminine plural adjective is correct too, as in the last row. Masaakina has no tanween: it is one of the nouns without tanween.")
        }
    }

    private var adjectiveOrKhabarSection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱلرَّجُلُ ٱلصَّالِحُ", reading: "ar-rajulu S-SaaliH",
                              note: String(localized: "The righteous man: both have al, so the second describes the first"), focus: ["ٱلصَّالِحُ"])
            GrammarExampleRow(arabic: "ٱلرَّجُلُ صَالِحٌ", reading: "ar-rajulu SaaliH",
                              note: String(localized: "The man is righteous: no al on the second, so it is a khabar"), focus: ["صَالِحٌ"])
        } header: {
            Text("ADJECTIVE OR KHABAR?")
        } footer: {
            Text("An adjective matches its noun in al; a khabar usually does not. So ar-rajulu S-SaaliHu is a phrase still waiting for its point, while ar-rajulu SaaliHun is a whole sentence. The Nominal Sentence page uses the same test.")
        }
    }

    private var sentenceSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَٱتَّقُواْ يَوۡمٗا تُرۡجَعُونَ فِيهِ إِلَى ٱللَّهِ", reference: "2:281", reading: "wattaqoo yawman turja\u{2018}oona feehi ila llaah",
                              note: String(localized: "And fear a Day when you will be returned to Allah: the sentence turja\u{2018}oona feehi describes yawman"), focus: ["تُرۡجَعُونَ"])
            GrammarExampleRow(arabic: "جَنَّٰتٖ تَجۡرِي مِن تَحۡتِهَا ٱلۡأَنۡهَٰرُ", reference: "9:72", reading: "jannaatin tajree min taHtiha l-anhaar",
                              note: String(localized: "Gardens beneath which rivers flow: the sentence describes jannaatin"), focus: ["تَجۡرِي"])
            GrammarExampleRow(arabic: "عَلَىٰ هُدٗى مِّن رَّبِّهِمۡ", reference: "2:5", reading: "\u{2018}alaa hudam mir rabbihim",
                              note: String(localized: "Upon guidance from their Lord: the phrase mir rabbihim describes hudan"), focus: ["مِّن رَّبِّهِمۡ"])
        } header: {
            Text("A SENTENCE AS AN ADJECTIVE")
        } footer: {
            Text("Only an indefinite noun can be described by a whole sentence or a phrase, and the sentence holds a word that points back to it (feehi, in it; -haa, beneath it). After a definite noun the same sentence would be a haal, or would need alladhee in front of it.")
        }
    }

    private var manySection: some View {
        Section {
            GrammarExampleRow(arabic: "بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ", reference: "1:1", reading: "bismi llaahi r-raHmaani r-raHeem",
                              note: String(localized: "In the name of Allah, the Entirely Merciful, the Especially Merciful: two adjectives of Allah, both jarr"), focus: ["ٱلرَّحۡمَٰنِ", "ٱلرَّحِيمِ"])
            GrammarExampleRow(arabic: "أَزۡوَٰجًا خَيۡرٗا مِّنكُنَّ مُسۡلِمَٰتٖ مُّؤۡمِنَٰتٖ قَٰنِتَٰتٖ", reference: "66:5", reading: "azwaajan khayram minkunna muslimaatim mu\u{2019}minaatin qaanitaat",
                              note: String(localized: "Wives better than you, submitting, believing, devoutly obedient: one noun, a run of adjectives, all naSb"), focus: ["مُسۡلِمَٰتٖ", "مُّؤۡمِنَٰتٖ", "قَٰنِتَٰتٖ"])
        } header: {
            Text("MORE THAN ONE")
        } footer: {
            Text("A noun can take any number of adjectives, each following it the same way. A feminine sound plural shows its naSb with a kasra, so muslimaatin is naSb though it looks jarr.")
        }
    }
}
