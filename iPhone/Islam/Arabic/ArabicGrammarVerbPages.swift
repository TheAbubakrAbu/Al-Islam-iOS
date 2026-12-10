import SwiftUI

// THE VERB pages of Arabic Grammar after Basic Verb, and the if-sentence (index:
// ArabicGrammarFoundations.swift, 2026-12-06): the ten verb forms, the weak roots, the present's three
// moods, and the conditional. Each is a `GrammarPage` of worked rows, the rule said once in a footer;
// Quran phrases are the Hafs text at their reference (Scripts/verify_grammar_quotes.py), the teaching
// words written the Quran's way.

// MARK: - The ten verb forms

/// Forms I to X: the past, present and maSdar of each on the model root, what the added letters tend to
/// add, one Quran verb for each form from II on, and a word on four-letter roots.
struct GrammarVerbFormsView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .verbForms) {
            leadSection
            tableSection
            patternsSection
            formOnePatternsSection
            formOneQuranSection
            twoToFourSection
            fiveSixSection
            sevenEightSection
            nineTenSection
            fourLettersSection
            fourLetterFormsSection
            GrammarRelatedSection([.verb, .roots, .derived, .weakVerbs, .inNumbers])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Form I is a root on its own: kataba, he wrote. Add letters in set places and you get nine more forms, each with its own shape for the past, the present and the maSdar (the verbal noun), and each pulling the meaning in a known direction. Learn the ten shapes once and thousands of the Quran\u{2019}s verbs open up."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var tableSection: some View {
        Section {
            ArticleTableCard(String(localized: "The ten forms"),
                             columns: [String(localized: "Form"), String(localized: "Pattern"), String(localized: "What it adds")],
                             rows: [
                                 ["I", "fa\u{2018}ala", String(localized: "The plain root")],
                                 ["II", "fa\u{2018}\u{2018}ala", String(localized: "Doing it much, or making someone do it")],
                                 ["III", "faa\u{2018}ala", String(localized: "Doing it with or against someone")],
                                 ["IV", "af\u{2018}ala", String(localized: "Making it happen")],
                                 ["V", "tafa\u{2018}\u{2018}ala", String(localized: "Form II done to oneself")],
                                 ["VI", "tafaa\u{2018}ala", String(localized: "Doing it together, to each other")],
                                 ["VII", "infa\u{2018}ala", String(localized: "Undergoing it")],
                                 ["VIII", "ifta\u{2018}ala", String(localized: "Doing it for oneself")],
                                 ["IX", "if\u{2018}alla", String(localized: "Colors and defects")],
                                 ["X", "istaf\u{2018}ala", String(localized: "Asking for it, or deeming it so")],
                             ])

            ArticleCallout(String(localized: "A form gives a verb\u{2019}s likely direction, not its dictionary meaning. Form X is often asking for something, as in istaghfara, to ask forgiveness, yet istaTaa\u{2018}a is simply to be able. Each verb\u{2019}s meaning is learned with the verb."),
                           title: String(localized: "A Tendency, Not a Law"), systemImage: "exclamationmark.triangle.fill")
        } header: {
            Text("TEN SHAPES ON ONE ROOT")
        } footer: {
            Text("Grammar books write the forms on the model root f-\u{2018}-l (to do), so a pattern names where the added letters go. Western books number them I to X; Arabic books name them by their pattern.")
        }
    }

    private var patternsSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَعَلَ  يَفۡعَلُ", reading: "fa\u{2018}ala, yaf\u{2018}alu",
                              note: String(localized: "Form I: the bare root. Its present vowel and its maSdar vary from verb to verb"))
            GrammarExampleRow(arabic: "فَعَّلَ  يُفَعِّلُ  تَفۡعِيل", reading: "fa\u{2018}\u{2018}ala, yufa\u{2018}\u{2018}ilu, taf\u{2018}eel",
                              note: String(localized: "Form II: the middle letter doubled"))
            GrammarExampleRow(arabic: "فَاعَلَ  يُفَاعِلُ  مُفَاعَلَة", reading: "faa\u{2018}ala, yufaa\u{2018}ilu, mufaa\u{2018}alah",
                              note: String(localized: "Form III: an alif after the first letter. Its maSdar can also be fi\u{2018}aal"))
            GrammarExampleRow(arabic: "أَفۡعَلَ  يُفۡعِلُ  إِفۡعَال", reading: "af\u{2018}ala, yuf\u{2018}ilu, if\u{2018}aal",
                              note: String(localized: "Form IV: a hamzah in front"))
            GrammarExampleRow(arabic: "تَفَعَّلَ  يَتَفَعَّلُ  تَفَعُّل", reading: "tafa\u{2018}\u{2018}ala, yatafa\u{2018}\u{2018}alu, tafa\u{2018}\u{2018}ul",
                              note: String(localized: "Form V: a taa, then Form II"))
            GrammarExampleRow(arabic: "تَفَاعَلَ  يَتَفَاعَلُ  تَفَاعُل", reading: "tafaa\u{2018}ala, yatafaa\u{2018}alu, tafaa\u{2018}ul",
                              note: String(localized: "Form VI: a taa, then Form III"))
            GrammarExampleRow(arabic: "ٱنفَعَلَ  يَنفَعِلُ  ٱنفِعَال", reading: "infa\u{2018}ala, yanfa\u{2018}ilu, infi\u{2018}aal",
                              note: String(localized: "Form VII: a noon in front"))
            GrammarExampleRow(arabic: "ٱفۡتَعَلَ  يَفۡتَعِلُ  ٱفۡتِعَال", reading: "ifta\u{2018}ala, yafta\u{2018}ilu, ifti\u{2018}aal",
                              note: String(localized: "Form VIII: a taa after the first letter"))
            GrammarExampleRow(arabic: "ٱفۡعَلَّ  يَفۡعَلُّ  ٱفۡعِلَال", reading: "if\u{2018}alla, yaf\u{2018}allu, if\u{2018}ilaal",
                              note: String(localized: "Form IX: the last letter doubled"))
            GrammarExampleRow(arabic: "ٱسۡتَفۡعَلَ  يَسۡتَفۡعِلُ  ٱسۡتِفۡعَال", reading: "istaf\u{2018}ala, yastaf\u{2018}ilu, istif\u{2018}aal",
                              note: String(localized: "Form X: sta- in front"))
        } header: {
            Text("PAST, PRESENT, MASDAR")
        } footer: {
            Text("In the present, Forms II, III and IV open on a damma (yu-) and the others on a fatha (ya-). Forms VII to X start on hamzatul waSl in the past and the maSdar: said i- at the start of speech, silent after a word. The mushaf often writes the alif of Form III small, as in jaahidoo below.")
        }
    }

    /// Form I's six vowel patterns (the abwaab of the bare verb): the past's middle vowel paired with the
    /// present's, each named by the verb the books use for it.
    private var formOnePatternsSection: some View {
        Section {
            GrammarExampleRow(arabic: "نَصَرَ  يَنصُرُ", reading: "naSara, yanSuru",
                              note: String(localized: "To help: a in the past, u in the present"))
            GrammarExampleRow(arabic: "ضَرَبَ  يَضۡرِبُ", reading: "Daraba, yaDribu",
                              note: String(localized: "To strike: a, then i"))
            GrammarExampleRow(arabic: "فَتَحَ  يَفۡتَحُ", reading: "fataHa, yaftaHu",
                              note: String(localized: "To open: a, then a"))
            GrammarExampleRow(arabic: "سَمِعَ  يَسۡمَعُ", reading: "sami\u{2018}a, yasma\u{2018}u",
                              note: String(localized: "To hear: i, then a"))
            GrammarExampleRow(arabic: "كَرُمَ  يَكۡرُمُ", reading: "karuma, yakrumu",
                              note: String(localized: "To be noble: u, then u"))
            GrammarExampleRow(arabic: "حَسِبَ  يَحۡسِبُ", reading: "Hasiba, yaHsibu",
                              note: String(localized: "To think: i, then i"))
        } header: {
            Text("FORM I: SIX VOWEL PATTERNS")
        } footer: {
            Text("Form I has no one present vowel. The past\u{2019}s middle vowel pairs with the present\u{2019}s in six ways, and Arabic books name each pair by a verb that follows it: the naSara pattern, the Daraba pattern, and so on. A dictionary gives each verb\u{2019}s pair, and its maSdar is learned with it too.")
        }
    }

    private var formOneQuranSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِيَّاكَ نَعۡبُدُ وَإِيَّاكَ نَسۡتَعِينُ", reference: "1:5", reading: "iyyaaka na\u{2018}budu wa iyyaaka nasta\u{2018}een",
                              note: String(localized: "It is You we worship and You we ask for help: \u{2018}abada, ya\u{2018}budu, on the naSara pattern"), focus: ["نَعۡبُدُ"])
            GrammarExampleRow(arabic: "إِنَّ ٱللَّهَ يَغۡفِرُ ٱلذُّنُوبَ جَمِيعًا", reference: "39:53", reading: "inna llaaha yaghfiru dh-dhunooba jamee\u{2018}aa",
                              note: String(localized: "Indeed, Allah forgives all sins: ghafara, yaghfiru, on the Daraba pattern"), focus: ["يَغۡفِرُ"])
            GrammarExampleRow(arabic: "يَجۡمَعُ بَيۡنَنَا رَبُّنَا ثُمَّ يَفۡتَحُ بَيۡنَنَا بِٱلۡحَقِّ", reference: "34:26", reading: "yajma\u{2018}u baynanaa rabbunaa thumma yaftaHu baynanaa bil-Haqq",
                              note: String(localized: "Our Lord will bring us together, then He will judge between us in truth: jama\u{2018}a and fataHa, both on the fataHa pattern"), focus: ["يَجۡمَعُ", "يَفۡتَحُ"])
            GrammarExampleRow(arabic: "وَٱللَّهُ يَعۡلَمُ وَأَنتُمۡ لَا تَعۡلَمُونَ", reference: "2:216", reading: "wallaahu ya\u{2018}lamu wa antum laa ta\u{2018}lamoon",
                              note: String(localized: "But Allah knows, while you know not: \u{2018}alima, ya\u{2018}lamu, on the sami\u{2018}a pattern"), focus: ["يَعۡلَمُ", "تَعۡلَمُونَ"])
            GrammarExampleRow(arabic: "كَبُرَ مَقۡتًا عِندَ ٱللَّهِ أَن تَقُولُواْ مَا لَا تَفۡعَلُونَ", reference: "61:3", reading: "kabura maqtan \u{2018}inda llaahi an taqooloo maa laa taf\u{2018}aloon",
                              note: String(localized: "Great is hatred in the sight of Allah that you say what you do not do: kabura, to be great, on the karuma pattern"), focus: ["كَبُرَ"])
            GrammarExampleRow(arabic: "يَرِثُنِي وَيَرِثُ مِنۡ ءَالِ يَعۡقُوبَ", reference: "19:6", reading: "yarithunee wa yarithu min aali ya\u{2018}qoob",
                              note: String(localized: "Who will inherit me and inherit from the family of Jacob: waritha, yarithu, on the Hasiba pattern, its waaw dropped"), focus: ["يَرِثُنِي", "وَيَرِثُ"])
        } header: {
            Text("THE SIX PATTERNS IN THE QURAN")
        } footer: {
            Text("The fataHa pattern almost always has a throat letter (ء\u{00A0}ه\u{00A0}ع\u{00A0}ح\u{00A0}غ\u{00A0}خ) as the second or third root letter, as fataHa and jama\u{2018}a do. The karuma pattern is for qualities that last, like being great or noble, and never takes an object. The Hasiba pattern is the rarest, and most of its verbs open on a waaw. Hasiba itself is read both ways: in 75:3 Hafs reads a-yaHsabu and Warsh a-yaHsibu, and both are Quran.")
        }
    }

    private var twoToFourSection: some View {
        Section {
            GrammarExampleRow(arabic: "عَلَّمَ ٱلۡإِنسَٰنَ مَا لَمۡ يَعۡلَمۡ", reference: "96:5", reading: "\u{2018}allama l-insaana maa lam ya\u{2018}lam",
                              note: String(localized: "Taught man that which he knew not: Form II \u{2018}allama, taught, beside Form I ya\u{2018}lam, knows"), focus: ["عَلَّمَ"])
            GrammarExampleRow(arabic: "وَجَٰهِدُواْ فِي ٱللَّهِ حَقَّ جِهَادِهِۦ", reference: "22:78", reading: "wa jaahidoo fi llaahi Haqqa jihaadih",
                              note: String(localized: "And strive for Allah with the striving due to Him: Form III, then its maSdar jihaad"), focus: ["وَجَٰهِدُواْ", "جِهَادِهِۦ"])
            GrammarExampleRow(arabic: "إِنَّآ أَنزَلۡنَٰهُ فِي لَيۡلَةِ ٱلۡقَدۡرِ", reference: "97:1", reading: "innaa anzalnaahu fee laylati l-qadr",
                              note: String(localized: "Indeed, We sent it down during the Night of Decree: Form IV, from nazala, to come down"), focus: ["أَنزَلۡنَٰهُ"])
        } header: {
            Text("FORMS II TO IV")
        } footer: {
            Text("Form II and Form IV often make a verb act on someone: \u{2018}alima is to know, \u{2018}allama to make someone know; nazala is to come down, anzala to send down. Form III brings in a second party: jaahada is to strive, often against someone, and qaatala to fight someone.")
        }
    }

    private var fiveSixSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّمَا يَتَذَكَّرُ أُوْلُواْ ٱلۡأَلۡبَٰبِ", reference: "13:19", reading: "innamaa yatadhakkaru ulu l-albaab",
                              note: String(localized: "They will only be reminded who are people of understanding: Form V"), focus: ["يَتَذَكَّرُ"])
            GrammarExampleRow(arabic: "وَتَعَاوَنُواْ عَلَى ٱلۡبِرِّ وَٱلتَّقۡوَىٰ", reference: "5:2", reading: "wa ta\u{2018}aawanoo \u{2018}ala l-birri wat-taqwaa",
                              note: String(localized: "And cooperate in righteousness and piety: Form VI, doing it together"), focus: ["وَتَعَاوَنُواْ"])
        } header: {
            Text("FORMS V AND VI: A TAA IN FRONT")
        } footer: {
            Text("A taa in front turns the action back on the doer. Dhakkara is to remind; tadhakkara, to take the reminder. Form VI needs more than one doer: each helps the other.")
        }
    }

    private var sevenEightSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِذَا ٱلسَّمَآءُ ٱنفَطَرَتۡ", reference: "82:1", reading: "idha s-samaa\u{2019}u nfaTarat",
                              note: String(localized: "When the sky breaks apart: Form VII, a thing undergoing what is done to it"), focus: ["ٱنفَطَرَتۡ"])
            GrammarExampleRow(arabic: "ٱقۡتَرَبَتِ ٱلسَّاعَةُ وَٱنشَقَّ ٱلۡقَمَرُ", reference: "54:1", reading: "iqtarabati s-saa\u{2018}atu wan-shaqqa l-qamar",
                              note: String(localized: "The Hour has come near, and the moon has split: Form VIII, then Form VII"), focus: ["ٱقۡتَرَبَتِ", "وَٱنشَقَّ"])
        } header: {
            Text("FORMS VII AND VIII")
        } footer: {
            Text("Form VII has no doer to name: the sky breaks apart, the moon splits. Form VIII puts a taa after the first root letter; qaruba is to be near, iqtaraba to draw near. When the first letter is a waaw or a ث د ذ ز ص ض ط ظ, the taa changes or merges, as in ittaqaa, to be mindful of Allah.")
        }
    }

    private var nineTenSection: some View {
        Section {
            GrammarExampleRow(arabic: "يَوۡمَ تَبۡيَضُّ وُجُوهٞ وَتَسۡوَدُّ وُجُوهٞ", reference: "3:106", reading: "yawma tabyaDDu wujoohuw wa taswaddu wujooh",
                              note: String(localized: "On the Day faces will turn white and faces will turn black: Form IX, for colors"), focus: ["تَبۡيَضُّ", "وَتَسۡوَدُّ"])
            GrammarExampleRow(arabic: "فَقُلۡتُ ٱسۡتَغۡفِرُواْ رَبَّكُمۡ", reference: "71:10", reading: "faqultu staghfiroo rabbakum",
                              note: String(localized: "And said, Ask forgiveness of your Lord: Form X, asking for it"), focus: ["ٱسۡتَغۡفِرُواْ"])
            GrammarExampleRow(arabic: "مُدۡهَآمَّتَانِ", reference: "55:64", reading: "mudhaammataan",
                              note: String(localized: "Dark green: from idhaamma, Form XI, a stronger Form IX for colors. Books add five rare forms after X, and this is the first"), focus: ["مُدۡهَآمَّتَانِ"])
        } header: {
            Text("FORMS IX AND X")
        } footer: {
            Text("Form IX is rare and keeps to colors and defects: ibyaDDa, to turn white, from abyaD. The whole Quran has two Form IX verbs, ibyaDDa and iswadda, five times: three in 3:106, then 3:107 and 12:84. Form X is common: ghafara is to forgive, istaghfara to ask for forgiveness.")
        }
    }

    private var fourLettersSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِذَا زُلۡزِلَتِ ٱلۡأَرۡضُ زِلۡزَالَهَا", reference: "99:1", reading: "idhaa zulzilati l-arDu zilzaalahaa",
                              note: String(localized: "When the earth is shaken with its earthquake: a four-letter root, passive, then its maSdar"), focus: ["زُلۡزِلَتِ", "زِلۡزَالَهَا"])
        } header: {
            Text("FOUR-LETTER ROOTS")
        } footer: {
            Text("A few roots have four letters. Their plain verb is on fa\u{2018}lala (zalzala, to shake; waswasa, to whisper), the present on yufa\u{2018}lilu, and the maSdar on fa\u{2018}lalah or fi\u{2018}laal, as zilzaal is here.")
        }
    }

    /// The three added forms of a four-letter root, the way Forms II to X add to a three-letter one.
    private var fourLetterFormsSection: some View {
        Section {
            GrammarExampleRow(arabic: "تَفَعۡلَلَ  يَتَفَعۡلَلُ  تَفَعۡلُل", reading: "tafa\u{2018}lala, yatafa\u{2018}lalu, tafa\u{2018}lul",
                              note: String(localized: "A taa in front, as in Form V: tadaHraja, to roll along"))
            GrammarExampleRow(arabic: "ٱفۡعَنۡلَلَ  يَفۡعَنۡلِلُ  ٱفۡعِنۡلَال", reading: "if\u{2018}anlala, yaf\u{2018}anlilu, if\u{2018}inlaal",
                              note: String(localized: "A noon after the second letter: iHranjama, to crowd together. Rare"))
            GrammarExampleRow(arabic: "ٱفۡعَلَلَّ  يَفۡعَلِلُّ  ٱفۡعِلَّال", reading: "if\u{2018}alalla, yaf\u{2018}alillu, if\u{2018}illaal",
                              note: String(localized: "The last letter doubled, as in Form IX: iTma\u{2019}anna, to be at rest"))
            GrammarExampleRow(arabic: "أَلَا بِذِكۡرِ ٱللَّهِ تَطۡمَئِنُّ ٱلۡقُلُوبُ", reference: "13:28", reading: "alaa bi-dhikri llaahi taTma\u{2019}innu l-quloob",
                              note: String(localized: "Unquestionably, by the remembrance of Allah hearts are assured: taTma\u{2019}innu, from iTma\u{2019}anna"), focus: ["تَطۡمَئِنُّ"])
            GrammarExampleRow(arabic: "تَقۡشَعِرُّ مِنۡهُ جُلُودُ ٱلَّذِينَ يَخۡشَوۡنَ رَبَّهُمۡ", reference: "39:23", reading: "taqsha\u{2018}irru minhu juloodu lladheena yakhshawna rabbahum",
                              note: String(localized: "The skins shiver therefrom of those who fear their Lord: taqsha\u{2018}irru, from iqsha\u{2018}arra"), focus: ["تَقۡشَعِرُّ"])
        } header: {
            Text("FOUR-LETTER ROOTS WITH ADDED LETTERS")
        } footer: {
            Text("A four-letter root takes three more forms, the way Forms II to X add to a three-letter one. The last two start on hamzatul waSl, and the last doubles its final letter as Form IX does.")
        }
    }
}

// MARK: - Weak verbs

/// Roots with a waaw or a yaa (mithaal, ajwaf, naaqiS, lafeef), then the doubled and hamzated roots:
/// where the weak letter stays, turns into an alif, or drops, with the Quran's own examples.
struct GrammarWeakVerbsView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .weakVerbs) {
            leadSection
            kindsSection
            mithaalSection
            ajwafSection
            naaqisSection
            lafeefSection
            doubledSection
            hamzahSection
            GrammarRelatedSection([.verb, .moods, .roots, .verbForms])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Most roots are three sound letters. A weak root (mu\u{2018}tall) has a waaw or a yaa among them, and those letters stretch into long vowels, turn into an alif or drop out, so qaala, yaqoolu and qul are one verb. Two more kinds of root are sound but still change: a doubled letter, and a hamzah."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var kindsSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَعَدَ  يَعِدُ", reading: "wa\u{2018}ada, ya\u{2018}idu",
                              note: String(localized: "Mithaal: a waaw first. To promise"))
            GrammarExampleRow(arabic: "قَالَ  يَقُولُ  قُلۡ", reading: "qaala, yaqoolu, qul",
                              note: String(localized: "Ajwaf, hollow: a waaw or a yaa in the middle. To say"))
            GrammarExampleRow(arabic: "دَعَا  يَدۡعُو", reading: "da\u{2018}aa, yad\u{2018}oo",
                              note: String(localized: "NaaqiS, defective: a waaw or a yaa last. To call"))
            GrammarExampleRow(arabic: "رَمَىٰ  يَرۡمِي", reading: "ramaa, yarmee",
                              note: String(localized: "NaaqiS with a yaa. To throw"))
            GrammarExampleRow(arabic: "وَقَىٰ  يَقِي  قِ", reading: "waqaa, yaqee, qi",
                              note: String(localized: "Lafeef: two weak letters. To protect; the command is one letter"))
        } header: {
            Text("FOUR KINDS OF WEAK ROOT")
        } footer: {
            Text("A weak root is named by where its waaw or yaa sits: first (mithaal), in the middle (ajwaf), last (naaqiS), or twice (lafeef). An alif in a verb is never a root letter of its own: it stands for a waaw or a yaa, and the present or the maSdar shows which.")
        }
    }

    private var mithaalSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَٱللَّهُ يَعِدُكُم مَّغۡفِرَةٗ مِّنۡهُ", reference: "2:268", reading: "wallaahu ya\u{2018}idukum maghfiratam minh",
                              note: String(localized: "While Allah promises you forgiveness from Him: ya\u{2018}idu, from wa\u{2018}ada, has lost its waaw"), focus: ["يَعِدُكُم"])
            GrammarExampleRow(arabic: "لَمۡ يَلِدۡ وَلَمۡ يُولَدۡ", reference: "112:3", reading: "lam yalid wa lam yoolad",
                              note: String(localized: "He neither begets nor is born: yalid drops the waaw of walada; the passive yoolad keeps it"), focus: ["يَلِدۡ", "يُولَدۡ"])
        } header: {
            Text("A WAAW FIRST: MITHAAL")
        } footer: {
            Text("A waaw that opens a Form I root falls in the present when the present\u{2019}s middle vowel is a kasra: wa\u{2018}ada, ya\u{2018}idu; walada, yalidu; wajada, yajidu. The command drops it too: \u{2018}id, promise. A root that opens on a yaa (yasara, to be easy) keeps it.")
        }
    }

    private var ajwafSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَلَا تَقُل لَّهُمَآ أُفّٖ", reference: "17:23", reading: "falaa taqul lahumaa uff",
                              note: String(localized: "Say not to them uff: taqoolu shortens to taqul after the laa that forbids"), focus: ["تَقُل"])
            GrammarExampleRow(arabic: "وَقُل لَّهُمَا قَوۡلٗا كَرِيمٗا", reference: "17:23", reading: "wa qul lahumaa qawlan kareemaa",
                              note: String(localized: "But speak to them a noble word: the command qul, and the maSdar qawl shows the waaw"), focus: ["وَقُل", "قَوۡلٗا"])
            GrammarExampleRow(arabic: "وَلَمۡ يَكُن لَّهُۥ كُفُوًا أَحَدُۢ", reference: "112:4", reading: "wa lam yakul lahoo kufuwan aHad",
                              note: String(localized: "Nor is there to Him any equivalent: kaana is hollow too, and yakoonu shortens to yakun"), focus: ["يَكُن"])
            GrammarExampleRow(arabic: "وَلَمۡ أَكُ بَغِيّٗا", reference: "19:20", reading: "wa lam aku baghiyyaa",
                              note: String(localized: "And I have not been unchaste: here the noon of akun falls as well"), focus: ["أَكُ"])
        } header: {
            Text("A WEAK MIDDLE: AJWAF")
        } footer: {
            Text("The middle letter is an alif in the past (qaala, from q-w-l), a long vowel in the present (yaqoolu), and it drops whenever the last letter must take a sukoon, since two silent letters cannot meet: lam yaqul, qul, qultu. In jazm the noon of yakun may also fall when the next word does not start on a sukoon and no pronoun is joined to it, so the Quran has both lam yakun and lam aku.")
        }
    }

    private var naaqisSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَٱللَّهُ يَدۡعُوٓاْ إِلَىٰ دَارِ ٱلسَّلَٰمِ", reference: "10:25", reading: "wallaahu yad\u{2018}oo ilaa daari s-salaam",
                              note: String(localized: "And Allah invites to the Home of Peace: the last waaw stays"), focus: ["يَدۡعُوٓاْ"])
            GrammarExampleRow(arabic: "ٱدۡعُ إِلَىٰ سَبِيلِ رَبِّكَ", reference: "16:125", reading: "ud\u{2018}u ilaa sabeeli rabbik",
                              note: String(localized: "Invite to the way of your Lord: the command drops the waaw"), focus: ["ٱدۡعُ"])
            GrammarExampleRow(arabic: "وَلَا تَمۡشِ فِي ٱلۡأَرۡضِ مَرَحًا", reference: "17:37", reading: "wa laa tamshi fi l-arDi maraHaa",
                              note: String(localized: "And do not walk upon the earth exultantly: yamshee drops its yaa after laa"), focus: ["تَمۡشِ"])
        } header: {
            Text("A WEAK LAST LETTER: NAAQIS")
        } footer: {
            Text("A last waaw or yaa is a long vowel that cannot carry a damma, so in raf\u{2019} the present is simply yad\u{2018}oo, yarmee. In jazm and in the command the long vowel drops and a short one is left: ud\u{2018}u, laa tamshi. The past writes its alif as ا when the root has a waaw (da\u{2018}aa) and as ى when it has a yaa (ramaa). The mushaf adds an alif after the waaw of yad\u{2018}oo that is not read.")
        }
    }

    private var lafeefSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَقِنَا عَذَابَ ٱلنَّارِ", reference: "2:201", reading: "wa qinaa \u{2018}adhaaba n-naar",
                              note: String(localized: "And protect us from the punishment of the Fire: the command of waqaa is one letter, qi"), focus: ["وَقِنَا"])
        } header: {
            Text("TWO WEAK LETTERS: LAFEEF")
        } footer: {
            Text("Waqaa has a waaw first and a yaa last. The present yaqee loses the first, the command loses both, and qi is left: one letter with a kasra, here with -naa, us.")
        }
    }

    private var doubledSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَٱلۡأَرۡضَ مَدَدۡنَٰهَا", reference: "15:19", reading: "wal-arDa madadnaahaa",
                              note: String(localized: "And the earth, We have spread it: madda opens into madad- before -naa"), focus: ["مَدَدۡنَٰهَا"])
            GrammarExampleRow(arabic: "مَن يَرۡتَدَّ مِنكُمۡ عَن دِينِهِۦ", reference: "5:54", reading: "may yartadda minkum \u{2018}an deenih",
                              note: String(localized: "Whoever of you should revert from his religion: jazm, the two letters kept together"), focus: ["يَرۡتَدَّ"])
            GrammarExampleRow(arabic: "وَمَن يَرۡتَدِدۡ مِنكُمۡ عَن دِينِهِۦ", reference: "2:217", reading: "wa may yartadid minkum \u{2018}an deenih",
                              note: String(localized: "And whoever of you reverts from his religion: the same jazm, the two letters pulled apart"), focus: ["يَرۡتَدِدۡ"])
        } header: {
            Text("A DOUBLED LETTER: MUDAA\u{2018}AF")
        } footer: {
            Text("A doubled root keeps its two letters together under a shaddah (madda, yamuddu) until the last one must take a sukoon: then they part, madadnaa. In jazm both are correct, and the Quran uses both, one in each of these two ayahs.")
        }
    }

    private var hamzahSection: some View {
        Section {
            GrammarExampleRow(arabic: "خُذِ ٱلۡعَفۡوَ وَأۡمُرۡ بِٱلۡعُرۡفِ", reference: "7:199", reading: "khudhi l-\u{2018}afwa wa\u{2019}mur bil-\u{2018}urf",
                              note: String(localized: "Take what is given freely, enjoin what is good: akhadha gives khudh, with no hamzah; amara after wa- keeps it"), focus: ["خُذِ", "وَأۡمُرۡ"])
            GrammarExampleRow(arabic: "كُلُواْ وَٱشۡرَبُواْ مِن رِّزۡقِ ٱللَّهِ", reference: "2:60", reading: "kuloo washraboo mir rizqi llaah",
                              note: String(localized: "Eat and drink from the provision of Allah: kuloo, from akala, drops its hamzah"), focus: ["كُلُواْ"])
            GrammarExampleRow(arabic: "سَلۡ بَنِيٓ إِسۡرَٰٓءِيلَ", reference: "2:211", reading: "sal banee israa\u{2019}eel",
                              note: String(localized: "Ask the Children of Israel: sa\u{2019}ala gives sal"), focus: ["سَلۡ"])
        } header: {
            Text("A HAMZAH: MAHMOOZ")
        } footer: {
            Text("A hamzah is a sound letter and mostly behaves like one. A few common commands drop it: khudh from akhadha, kul from akala, and mur from amara (but wa\u{2019}mur after wa-). Sal from sa\u{2019}ala stands beside the full is\u{2019}al, and the Quran has both.")
        }
    }
}

// MARK: - The present's three moods

/// The present verb's three states, raf', naSb and jazm: the sign of each, the five verbs that keep or
/// drop their noon, the words that cause each state, and what a weak last letter does.
struct GrammarMoodsView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .moods) {
            leadSection
            tableSection
            rafSection
            nasbSection
            jazmSection
            weakLetterSection
            GrammarRelatedSection([.verb, .conditional, .weakVerbs, .negation, .inNumbers])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Of all verbs, only the present changes its ending, and it has three states: raf\u{2019} on its own, naSb after a handful of words like an and lan, and jazm after lam, the laa that forbids, the laam of command, and in an if-sentence. The past and the command never change."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var tableSection: some View {
        Section {
            ArticleTableCard(String(localized: "The present\u{2019}s three states"),
                             columns: [String(localized: "State"), String(localized: "Sign"), String(localized: "Five verbs"), String(localized: "After")],
                             rows: [
                                 [String(localized: "Raf\u{2019}"), String(localized: "Damma"), String(localized: "Keep the noon"), String(localized: "Nothing: its own state")],
                                 [String(localized: "NaSb"), String(localized: "Fatha"), String(localized: "Drop the noon"), "an, lan, kay, idhan, li-"],
                                 [String(localized: "Jazm"), String(localized: "Sukoon"), String(localized: "Drop the noon"), String(localized: "lam, lammaa, laa that forbids, li- of command, an if")],
                             ])
        } header: {
            Text("AT A GLANCE")
        } footer: {
            Text("The five verbs are the present forms that end in a pronoun and a noon: yaf\u{2018}aloona, taf\u{2018}aloona (they, you all), taf\u{2018}aleena (you, one woman), yaf\u{2018}alaani, taf\u{2018}alaani (the two). They show raf\u{2019} by keeping the noon and the other two states by dropping it.")
        }
    }

    private var rafSection: some View {
        Section {
            GrammarExampleRow(arabic: "يَكۡتُبُ", reading: "yaktubu", note: String(localized: "He writes: a damma"), focus: ["بُ"])
            GrammarExampleRow(arabic: "يَكۡتُبُونَ", reading: "yaktuboona", note: String(localized: "They write: the noon kept"), focus: ["ونَ"])
            GrammarExampleRow(arabic: "تَكۡتُبِينَ", reading: "taktubeena", note: String(localized: "You write, one woman: the noon kept"), focus: ["ينَ"])
            GrammarExampleRow(arabic: "يَكۡتُبَانِ", reading: "yaktubaani", note: String(localized: "The two write: the noon kept"), focus: ["انِ"])
            GrammarExampleRow(arabic: "لَا يُكَلِّفُ ٱللَّهُ نَفۡسًا إِلَّا مَآ ءَاتَىٰهَا", reference: "65:7", reading: "laa yukallifu llaahu nafsan illaa maa aataahaa",
                              note: String(localized: "Allah does not charge a soul except according to what He has given it: a laa that only says not leaves the damma"), focus: ["يُكَلِّفُ"])
        } header: {
            Text("RAF\u{2019}: THE ORDINARY STATE")
        } footer: {
            Text("A present verb with nothing working on it is raf\u{2019}: a damma, or the noon kept on the five verbs. The laa that only denies (laa yukallifu, He does not charge) changes nothing; the laa that forbids is another word, below.")
        }
    }

    private var nasbSection: some View {
        Section {
            GrammarExampleRow(arabic: "يُرِيدُ ٱللَّهُ أَن يُخَفِّفَ عَنكُمۡ", reference: "4:28", reading: "yureedu llaahu ay yukhaffifa \u{2018}ankum",
                              note: String(localized: "Allah wants to lighten for you: a fatha after an"), focus: ["يُخَفِّفَ"])
            GrammarExampleRow(arabic: "لَن تَنَالُواْ ٱلۡبِرَّ حَتَّىٰ تُنفِقُواْ مِمَّا تُحِبُّونَ", reference: "3:92", reading: "lan tanaalu l-birra Hattaa tunfiqoo mimmaa tuHibboon",
                              note: String(localized: "Never will you attain the good until you spend from that which you love: two noons dropped for naSb, the third kept"), focus: ["تَنَالُواْ", "تُنفِقُواْ", "تُحِبُّونَ"])
            GrammarExampleRow(arabic: "لَا يُغَيِّرُ مَا بِقَوۡمٍ حَتَّىٰ يُغَيِّرُواْ مَا بِأَنفُسِهِمۡ", reference: "13:11", reading: "laa yughayyiru maa biqawmin Hattaa yughayyiroo maa bi-anfusihim",
                              note: String(localized: "Allah will not change the condition of a people until they change what is in themselves: raf\u{2019}, then naSb after Hattaa"), focus: ["يُغَيِّرُ", "يُغَيِّرُواْ"], focusEvery: true)
            GrammarExampleRow(arabic: "لِّكَيۡلَا تَأۡسَوۡاْ عَلَىٰ مَا فَاتَكُمۡ", reference: "57:23", reading: "likaylaa ta\u{2019}saw \u{2018}alaa maa faatakum",
                              note: String(localized: "In order that you not despair over what has eluded you: after kay, ta\u{2019}sawna loses its noon"), focus: ["تَأۡسَوۡاْ"])
            GrammarExampleRow(arabic: "لِّيَغۡفِرَ لَكَ ٱللَّهُ", reference: "48:2", reading: "liyaghfira laka llaah",
                              note: String(localized: "That Allah may forgive for you: li-, so that, then a fatha"), focus: ["لِّيَغۡفِرَ"])
        } header: {
            Text("NASB: AFTER AN, LAN AND KAY")
        } footer: {
            Text("NaSb shows as a fatha, or as a dropped noon on the five verbs. It comes after an (to), lan (will never), kay and li- (so that) and idhan (then, in that case). After Hattaa (until), and after a fa- or wa- that answers a command, a ban or a denial, the common analysis is that a hidden an does the work.")
        }
    }

    private var jazmSection: some View {
        Section {
            GrammarExampleRow(arabic: "أَلَمۡ نَشۡرَحۡ لَكَ صَدۡرَكَ", reference: "94:1", reading: "alam nashraH laka Sadrak",
                              note: String(localized: "Did We not expand for you your breast: lam, then a sukoon"), focus: ["نَشۡرَحۡ"])
            GrammarExampleRow(arabic: "وَلَمَّا يَدۡخُلِ ٱلۡإِيمَٰنُ فِي قُلُوبِكُمۡ", reference: "49:14", reading: "wa lammaa yadkhuli l-eemaanu fee quloobikum",
                              note: String(localized: "For faith has not yet entered your hearts: lammaa, not yet; the sukoon turns kasra before al"), focus: ["يَدۡخُلِ"])
            GrammarExampleRow(arabic: "وَلَا تَقۡرَبَا هَٰذِهِ ٱلشَّجَرَةَ", reference: "2:35", reading: "wa laa taqrabaa haadhihi sh-shajarah",
                              note: String(localized: "But do not approach this tree: said to two, taqrabaani loses its noon"), focus: ["تَقۡرَبَا"])
            GrammarExampleRow(arabic: "وَلَا تَخَافِي وَلَا تَحۡزَنِيٓ", reference: "28:7", reading: "wa laa takhaafee wa laa taHzanee",
                              note: String(localized: "And do not fear and do not grieve: said to one woman, takhaafeena loses its noon"), focus: ["تَخَافِي", "تَحۡزَنِيٓ"])
            GrammarExampleRow(arabic: "لِيُنفِقۡ ذُو سَعَةٖ مِّن سَعَتِهِۦ", reference: "65:7", reading: "liyunfiq dhoo sa\u{2018}atim min sa\u{2018}atih",
                              note: String(localized: "Let a man of wealth spend from his wealth: the laam of command, then a sukoon"), focus: ["لِيُنفِقۡ"])
            GrammarExampleRow(arabic: "فَلۡيَعۡبُدُواْ رَبَّ هَٰذَا ٱلۡبَيۡتِ", reference: "106:3", reading: "falya\u{2018}budoo rabba haadha l-bayt",
                              note: String(localized: "Let them worship the Lord of this House: after fa-, the laam of command is said with a sukoon"), focus: ["فَلۡيَعۡبُدُواْ"])
        } header: {
            Text("JAZM: AFTER LAM AND THE REST")
        } footer: {
            Text("Jazm shows as a sukoon, as a dropped noon on the five verbs, or as a dropped weak letter. It comes after lam (did not), lammaa (has not yet), the laa that forbids, the laam of command (let him), and on both verbs of an if-sentence. When the sukoon meets the silent laam of ٱلۡ, it is said as a kasra: yadkhuli l-eemaan.")
        }
    }

    private var weakLetterSection: some View {
        Section {
            GrammarExampleRow(arabic: "لَن نَّدۡعُوَاْ مِن دُونِهِۦٓ إِلَٰهٗا", reference: "18:14", reading: "lan nad\u{2018}uwa min doonihee ilaahaa",
                              note: String(localized: "Never will we invoke besides Him any deity: the waaw can carry the fatha of naSb"), focus: ["نَّدۡعُوَاْ"])
            GrammarExampleRow(arabic: "قَالَ لَن تَرَىٰنِي", reference: "7:143", reading: "qaala lan taraanee",
                              note: String(localized: "He said, You will not see Me: an alif cannot, so taraa stays as it was"), focus: ["تَرَىٰنِي"])
            GrammarExampleRow(arabic: "وَلَمۡ يَخۡشَ إِلَّا ٱللَّهَ", reference: "9:18", reading: "wa lam yakhsha illa llaah",
                              note: String(localized: "And do not fear except Allah: in jazm yakhshaa drops its alif"), focus: ["يَخۡشَ"])
        } header: {
            Text("A WEAK LAST LETTER")
        } footer: {
            Text("A present ending in a long vowel cannot show a damma, so its raf\u{2019} is unseen. NaSb can sit on a waaw or a yaa (lan nad\u{2018}uwa, lan yarmiya) but not on an alif (lan taraa). Jazm drops the long vowel in all three: lam yad\u{2018}u, lam yarmi, lam yakhsha.")
        }
    }
}

// MARK: - If and then

/// The if-sentence: the condition and its answer, the words that jazm both verbs, when the answer takes
/// fa-, a command standing in for the condition, idhaa, and law and lawlaa for what did not happen.
struct GrammarConditionalView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .conditional) {
            leadSection
            inSection
            wordsSection
            faSection
            commandSection
            idhaaSection
            lawSection
            GrammarRelatedSection([.moods, .verb, .weakVerbs, .negation])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "An if-sentence has two halves: the condition (ash-sharT) and its answer (jawaab ash-sharT). After in (if) and the condition words like man (whoever) and maa (whatever), both verbs go into jazm. Idhaa (when) and law (had it been) make a condition too, but leave the verb as it is."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var inSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِن تَنصُرُواْ ٱللَّهَ يَنصُرۡكُمۡ وَيُثَبِّتۡ أَقۡدَامَكُمۡ", reference: "47:7", reading: "in tanSuroo llaaha yanSurkum wa yuthabbit aqdaamakum",
                              note: String(localized: "If you support Allah, He will support you and plant firmly your feet: the condition drops its noon, the answer takes a sukoon"), focus: ["تَنصُرُواْ", "يَنصُرۡكُمۡ", "وَيُثَبِّتۡ"])
            GrammarExampleRow(arabic: "وَإِنۡ عُدتُّمۡ عُدۡنَا", reference: "17:8", reading: "wa in \u{2018}uttum \u{2018}udnaa",
                              note: String(localized: "But if you return, We will return: two past verbs, the meaning still ahead"), focus: ["عُدتُّمۡ", "عُدۡنَا"])
        } header: {
            Text("IN: BOTH VERBS IN JAZM")
        } footer: {
            Text("In jazms two verbs: the condition and its answer. A past verb can stand in either place; it cannot show jazm, but the meaning turns to the future, and grammarians say it is in the place of jazm.")
        }
    }

    private var wordsSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَمَن يَعۡمَلۡ مِثۡقَالَ ذَرَّةٍ خَيۡرٗا يَرَهُۥ", reference: "99:7", reading: "faman ya\u{2018}mal mithqaala dharratin khayray yarah",
                              note: String(localized: "So whoever does an atom\u{2019}s weight of good will see it: man, whoever; yaraa loses its alif in the answer"), focus: ["يَعۡمَلۡ", "يَرَهُۥ"])
            GrammarExampleRow(arabic: "وَمَا تَفۡعَلُواْ مِنۡ خَيۡرٖ يَعۡلَمۡهُ ٱللَّهُ", reference: "2:197", reading: "wa maa taf\u{2018}aloo min khayriy ya\u{2018}lamhu llaah",
                              note: String(localized: "And whatever good you do, Allah knows it: maa, whatever"), focus: ["تَفۡعَلُواْ", "يَعۡلَمۡهُ"])
            GrammarExampleRow(arabic: "أَيۡنَمَا تَكُونُواْ يُدۡرِككُّمُ ٱلۡمَوۡتُ", reference: "4:78", reading: "aynamaa takoonoo yudrikkumu l-mawt",
                              note: String(localized: "Wherever you may be, death will overtake you: aynamaa, wherever"), focus: ["تَكُونُواْ", "يُدۡرِككُّمُ"])
        } header: {
            Text("MAN, MAA AND THE OTHER CONDITION WORDS")
        } footer: {
            Text("Besides in, these jazm both verbs: man (whoever), maa and mahmaa (whatever), mataa and ayyaana (whenever), ayna, aynamaa, annaa and Haythumaa (wherever), and ayy (whichever). In yudrikkum the sukoon of jazm sits on the kaaf, merged into the kaaf of -kum.")
        }
    }

    private var faSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَمَن يَتَوَكَّلۡ عَلَى ٱللَّهِ فَهُوَ حَسۡبُهُۥٓ", reference: "65:3", reading: "wa may yatawakkal \u{2018}ala llaahi fahuwa Hasbuh",
                              note: String(localized: "And whoever relies upon Allah, then He is sufficient for him: the answer is a nominal sentence"), focus: ["فَهُوَ"])
            GrammarExampleRow(arabic: "إِن كُنتُمۡ تُحِبُّونَ ٱللَّهَ فَٱتَّبِعُونِي", reference: "3:31", reading: "in kuntum tuHibboona llaaha fattabi\u{2018}oonee",
                              note: String(localized: "If you should love Allah, then follow me: the answer is a command"), focus: ["فَٱتَّبِعُونِي"])
            GrammarExampleRow(arabic: "وَمَا تُنفِقُواْ مِن شَيۡءٖ فَإِنَّ ٱللَّهَ بِهِۦ عَلِيمٞ", reference: "3:92", reading: "wa maa tunfiqoo min shay\u{2019}in fa-inna llaaha bihee \u{2018}aleem",
                              note: String(localized: "And whatever you spend, indeed, Allah is Knowing of it: the answer opens on inna"), focus: ["فَإِنَّ"])
        } header: {
            Text("WHEN THE ANSWER TAKES FA-")
        } footer: {
            Text("When the answer cannot simply be a verb in jazm, fa- joins it to the condition: a nominal sentence, a command or a ban, or an answer that opens on inna, lan, qad, maa, sa- or sawfa. The whole answer then stands in the place of jazm.")
        }
    }

    private var commandSection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱدۡعُونِيٓ أَسۡتَجِبۡ لَكُمۡ", reference: "40:60", reading: "ud\u{2018}oonee astajib lakum",
                              note: String(localized: "Call upon Me; I will respond to you: the promise after a command takes jazm"), focus: ["أَسۡتَجِبۡ"])
            GrammarExampleRow(arabic: "فَٱتَّبِعُونِي يُحۡبِبۡكُمُ ٱللَّهُ", reference: "3:31", reading: "fattabi\u{2018}oonee yuHbibkumu llaah",
                              note: String(localized: "Then follow me, so Allah will love you: yuHibbukum in jazm, its doubled letter pulled apart"), focus: ["يُحۡبِبۡكُمُ"])
        } header: {
            Text("A COMMAND AS THE CONDITION")
        } footer: {
            Text("A command, or a ban, with a promise after it works like an if-sentence: call on Me, and if you do, I will answer. The promised verb takes jazm, and grammarians call it the answer of the request (jawaab aT-Talab).")
        }
    }

    private var idhaaSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِذَا جَآءَ نَصۡرُ ٱللَّهِ وَٱلۡفَتۡحُ", reference: "110:1", reading: "idhaa jaa\u{2019}a naSru llaahi wal-fatH",
                              note: String(localized: "When the victory of Allah has come and the conquest: idhaa, for what will surely come"), focus: ["إِذَا"])
        } header: {
            Text("IDHAA: WHEN IT HAPPENS")
        } footer: {
            Text("Idhaa is when: it looks ahead to something certain, most often with a past verb, and it does not jazm. Its answer comes here two ayahs later, fasabbiH bi-Hamdi rabbik, then exalt Him with praise of your Lord, joined by fa- because it is a command.")
        }
    }

    private var lawSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَلَوۡ شَآءَ ٱللَّهُ لَجَمَعَهُمۡ عَلَى ٱلۡهُدَىٰ", reference: "6:35", reading: "wa law shaa\u{2019}a llaahu lajama\u{2018}ahum \u{2018}ala l-hudaa",
                              note: String(localized: "But if Allah had willed, He would have united them upon guidance: law, and an answer on la-"), focus: ["وَلَوۡ", "لَجَمَعَهُمۡ"])
            GrammarExampleRow(arabic: "فَلَوۡلَا فَضۡلُ ٱللَّهِ عَلَيۡكُمۡ وَرَحۡمَتُهُۥ لَكُنتُم مِّنَ ٱلۡخَٰسِرِينَ", reference: "2:64", reading: "falawlaa faDlu llaahi \u{2018}alaykum wa raHmatuhoo lakuntum mina l-khaasireen",
                              note: String(localized: "And if not for the favor of Allah upon you and His mercy, you would have been among the losers: lawlaa, then a noun in raf\u{2019}"), focus: ["فَلَوۡلَا", "لَكُنتُم"])
        } header: {
            Text("LAW AND LAWLAA: WHAT DID NOT HAPPEN")
        } footer: {
            Text("Law speaks of what did not happen: had Allah willed. Its answer usually opens on la-. Lawlaa is if it were not for, and a noun in raf\u{2019} follows it; its answer takes la- as well. Neither one jazms.")
        }
    }
}
