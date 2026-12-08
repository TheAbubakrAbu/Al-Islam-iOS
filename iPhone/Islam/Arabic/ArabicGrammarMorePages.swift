import SwiftUI

// The SAYING MORE pages of Arabic Grammar, and al-Faatiha parsed word by word (index:
// ArabicGrammarFoundations.swift, 2026-12-06): the five objects, the Haal and the tamyeez, the exception
// with illaa, saying no and asking. Each is a `GrammarPage` of worked rows, the rule said once in a
// footer; Quran phrases are the Hafs text at their reference (Scripts/verify_grammar_quotes.py), the
// teaching words written the Quran's way.

// MARK: - The five objects

/// The five maf'ools, all naSb: the object, the verb's own maSdar, the reason, the time or place, and
/// the noun after the waaw of with.
struct GrammarObjectsView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .objects) {
            leadSection
            glanceSection
            objectSection
            absoluteSection
            reasonSection
            timePlaceSection
            withSection
            GrammarRelatedSection([.verbal, .haalTamyeez, .derived, .exception])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Once a verb has its doer, the sentence can carry more: what was done, how, why, when and where, and alongside what. Grammarians name five of these maf\u{2019}ools, and every one of them is naSb."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var glanceSection: some View {
        Section {
            ArticleTableCard(String(localized: "The five objects"),
                             columns: [String(localized: "Object"), String(localized: "Answers"), String(localized: "Example")],
                             rows: [
                                [String(localized: "Maf\u{2019}ool bihi"), String(localized: "what? whom?"), "a\u{2018}Taynaaka l-kawthar"],
                                [String(localized: "Maf\u{2019}ool muTlaq"), String(localized: "how? how much?"), "takleemaa"],
                                [String(localized: "Maf\u{2019}ool li-ajlih"), String(localized: "why?"), "khashyata imlaaq"],
                                [String(localized: "Maf\u{2019}ool feeh"), String(localized: "when? where?"), "laylaa, taHta sh-shajarah"],
                                [String(localized: "Maf\u{2019}ool ma\u{2019}ah"), String(localized: "alongside what?"), "sirtu wa n-neel"],
                             ])
        } header: {
            Text("THE FIVE AT A GLANCE")
        }
    }

    private var objectSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّآ أَعۡطَيۡنَٰكَ ٱلۡكَوۡثَرَ", reference: "108:1", reading: "innaa a\u{2018}Taynaaka l-kawthar",
                              note: String(localized: "Indeed, We have granted you al-Kawthar: two objects, the -ka (you) and al-kawthar"), focus: ["ٱلۡكَوۡثَرَ"])
            GrammarExampleRow(arabic: "وَلَا تَقۡتُلُوٓاْ أَوۡلَٰدَكُمۡ", reference: "17:31", reading: "wa laa taqtuloo awlaadakum",
                              note: String(localized: "And do not kill your children: the children are what the act falls on"), focus: ["أَوۡلَٰدَكُمۡ"])
        } header: {
            Text("THE OBJECT: WHAT IT IS DONE TO")
        } footer: {
            Text("The maf\u{2019}ool bihi is the one the action falls on. Some verbs take two, like a\u{2018}Taa (to give): whom, and what. The Verbal Sentence page has it in full.")
        }
    }

    private var absoluteSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَكَلَّمَ ٱللَّهُ مُوسَىٰ تَكۡلِيمٗا", reference: "4:164", reading: "wa kallama llaahu moosaa takleemaa",
                              note: String(localized: "And Allah spoke to Moses with direct speech: takleem is kallama\u{2019}s own maSdar, for stress"), focus: ["تَكۡلِيمٗا"])
            GrammarExampleRow(arabic: "وَرَتِّلِ ٱلۡقُرۡءَانَ تَرۡتِيلًا", reference: "73:4", reading: "wa rattili l-qur\u{2019}aana tarteelaa",
                              note: String(localized: "And recite the Quran with measured recitation: tarteel, from rattil"), focus: ["تَرۡتِيلًا"])
            GrammarExampleRow(arabic: "وَتُحِبُّونَ ٱلۡمَالَ حُبّٗا جَمّٗا", reference: "89:20", reading: "wa tuHibboona l-maala Hubban jammaa",
                              note: String(localized: "And you love wealth with immense love: Hubb with an adjective says what kind"), focus: ["حُبّٗا", "جَمّٗا"])
        } header: {
            Text("THE VERB\u{2019}S OWN NOUN: HOW")
        } footer: {
            Text("The maf\u{2019}ool muTlaq is the maSdar (verbal noun) of the sentence\u{2019}s own verb, in naSb. Alone it stresses that the action truly happened; with an adjective or a word after it, it says what kind; a count (once, twice) says how many times. Scholars of the Sunnah cite the first row: a maSdar of stress leaves no room to read Allah\u{2019}s speech to Moses as a figure of speech.")
        }
    }

    private var reasonSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَلَا تَقۡتُلُوٓاْ أَوۡلَٰدَكُمۡ خَشۡيَةَ إِمۡلَٰقٖ", reference: "17:31", reading: "wa laa taqtuloo awlaadakum khashyata imlaaq",
                              note: String(localized: "And do not kill your children for fear of poverty: khashyah says why"), focus: ["خَشۡيَةَ"])
            GrammarExampleRow(arabic: "مِّنَ ٱلصَّوَٰعِقِ حَذَرَ ٱلۡمَوۡتِ", reference: "2:19", reading: "mina S-Sawaa\u{2018}iqi Hadhara l-mawt",
                              note: String(localized: "Against the thunderclaps in dread of death: Hadhar, the reason they block their ears"), focus: ["حَذَرَ"])
            GrammarExampleRow(arabic: "مَن يَشۡرِي نَفۡسَهُ ٱبۡتِغَآءَ مَرۡضَاتِ ٱللَّهِ", reference: "2:207", reading: "man yashree nafsahu btighaa\u{2019}a marDaati llaah",
                              note: String(localized: "He who sells himself, seeking the approval of Allah: ibtighaa\u{2019}, why he does it"), focus: ["ٱبۡتِغَآءَ"])
        } header: {
            Text("THE REASON: WHY")
        } footer: {
            Text("The maf\u{2019}ool li-ajlih (or li-ajlihi) is a maSdar in naSb that answers why? Most often it names a feeling or an aim: fear, hope, seeking. The same meaning can be said with li- (for), and then the maSdar is jarr instead.")
        }
    }

    private var timePlaceSection: some View {
        Section {
            GrammarExampleRow(arabic: "أَسۡرَىٰ بِعَبۡدِهِۦ لَيۡلٗا", reference: "17:1", reading: "asraa bi \u{2018}abdihee laylan",
                              note: String(localized: "Who took His Servant by night: layl, a word of time"), focus: ["لَيۡلٗا"])
            GrammarExampleRow(arabic: "وَسَبِّحُوهُ بُكۡرَةٗ وَأَصِيلًا", reference: "33:42", reading: "wa sabbiHoohu bukratan wa aSeelaa",
                              note: String(localized: "And exalt Him morning and afternoon: two words of time"), focus: ["بُكۡرَةٗ", "وَأَصِيلًا"])
            GrammarExampleRow(arabic: "إِذۡ يُبَايِعُونَكَ تَحۡتَ ٱلشَّجَرَةِ", reference: "48:18", reading: "idh yubaayi\u{2018}oonaka taHta sh-shajarah",
                              note: String(localized: "When they pledged allegiance to you under the tree: taHta, a word of place"), focus: ["تَحۡتَ"])
        } header: {
            Text("WHEN AND WHERE")
        } footer: {
            Text("The maf\u{2019}ool feeh, also called the ZarF, is a word of time or place in naSb, with in understood: by night is in the night. ZarFs like taHta (under), fawqa (above), \u{2018}inda (with) and ba\u{2018}da (after) take a muDaaf ilayhi, so the noun after them is jarr: taHta sh-shajarati.")
        }
    }

    private var withSection: some View {
        Section {
            GrammarExampleRow(arabic: "سِرۡتُ وَٱلنِّيلَ", reading: "sirtu wa n-neela",
                              note: String(localized: "I walked along the Nile: the waaw means with, and the Nile is naSb"), focus: ["وَٱلنِّيلَ"])
            GrammarExampleRow(arabic: "فَأَجۡمِعُوٓاْ أَمۡرَكُمۡ وَشُرَكَآءَكُمۡ", reference: "10:71", reading: "fa ajmi\u{2018}oo amrakum wa shurakaa\u{2019}akum",
                              note: String(localized: "So resolve upon your plan and your associates: read by some as with your associates, by others as the object of an understood call"), focus: ["وَشُرَكَآءَكُمۡ"])
        } header: {
            Text("ALONGSIDE: THE WAAW OF WITH")
        } footer: {
            Text("The maf\u{2019}ool ma\u{2019}ah is a noun in naSb after a waaw that means with (ma\u{2018}a), not and: the Nile did not walk. It is rare in the Quran, and the one ayah usually given for it, the second row, is analysed more than one way, so the grammar books teach it with the first.")
        }
    }
}

// MARK: - Haal and tamyeez

/// Two naSb words that answer two questions: the Haal, in what state; the tamyeez, of what or in what
/// respect, with the word after a number.
struct GrammarHaalTamyeezView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .haalTamyeez) {
            leadSection
            haalSection
            haalSentenceSection
            tamyeezSection
            numbersSection
            glanceSection
            GrammarRelatedSection([.objects, .derived, .exception])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Two words in naSb come after a sentence that is already complete. The Haal tells in what state someone was while the action happened; the tamyeez clears up a vague word by saying of what, or in what respect. Both are usually indefinite."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var haalSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَخَرَجَ مِنۡهَا خَآئِفٗا", reference: "28:21", reading: "fa kharaja minhaa khaa\u{2019}ifan",
                              note: String(localized: "So he left it, fearful: khaa\u{2019}if is his state as he left"), focus: ["خَآئِفٗا"])
            GrammarExampleRow(arabic: "وَخُلِقَ ٱلۡإِنسَٰنُ ضَعِيفٗا", reference: "4:28", reading: "wa khuliqa l-insaanu Da\u{2018}eefaa",
                              note: String(localized: "And mankind was created weak: Da\u{2018}eef, the state of the one created"), focus: ["ضَعِيفٗا"])
            GrammarExampleRow(arabic: "ٱرۡجِعِيٓ إِلَىٰ رَبِّكِ رَاضِيَةٗ مَّرۡضِيَّةٗ", reference: "89:28", reading: "irji\u{2018}ee ilaa rabbiki raaDiyatam marDiyyah",
                              note: String(localized: "Return to your Lord, well-pleased and pleasing: two Haals, feminine like the soul addressed"), focus: ["رَاضِيَةٗ", "مَّرۡضِيَّةٗ"])
        } header: {
            Text("THE HAAL: IN WHAT STATE")
        } footer: {
            Text("The Haal is naSb and usually indefinite. It describes a definite word, the doer or the one it is done to, at the moment of the action: ask how was he when it happened? and the answer is the Haal. It agrees with its owner, the SaaHib al-Haal, in gender and number, as the third row shows.")
        }
    }

    private var haalSentenceSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَجَآءُوٓ أَبَاهُمۡ عِشَآءٗ يَبۡكُونَ", reference: "12:16", reading: "wa jaa\u{2019}oo abaahum \u{2018}ishaa\u{2019}an yabkoon",
                              note: String(localized: "And they came to their father at night, weeping: yabkoon, a whole verbal sentence, is their state"), focus: ["يَبۡكُونَ"])
            GrammarExampleRow(arabic: "فَأَخَذَتۡكُمُ ٱلصَّٰعِقَةُ وَأَنتُمۡ تَنظُرُونَ", reference: "2:55", reading: "fa akhadhatkumu S-Saa\u{2018}iqatu wa antum tanZuroon",
                              note: String(localized: "So the thunderbolt took you while you were looking on: the waaw of the Haal, then a nominal sentence"), focus: ["وَأَنتُمۡ تَنظُرُونَ"])
        } header: {
            Text("A SENTENCE AS THE HAAL")
        } footer: {
            Text("A Haal can be a whole sentence: a verbal one straight after, as yabkoon, or a nominal one opened by the waaw of the Haal, which means while. In the first row \u{2018}ishaa\u{2019}an is not a Haal but a ZarF, a word of time: at night.")
        }
    }

    private var tamyeezSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَٱشۡتَعَلَ ٱلرَّأۡسُ شَيۡبٗا", reference: "19:4", reading: "wa shta\u{2018}ala r-ra\u{2019}su shaybaa",
                              note: String(localized: "And my head has filled with white: shayb says what the head filled with"), focus: ["شَيۡبٗا"])
            GrammarExampleRow(arabic: "أَنَا۠ أَكۡثَرُ مِنكَ مَالٗا وَأَعَزُّ نَفَرٗا", reference: "18:34", reading: "ana aktharu minka maalan wa a\u{2018}azzu nafaraa",
                              note: String(localized: "I am greater than you in wealth and mightier in men: after more, the tamyeez says in what"), focus: ["مَالٗا", "نَفَرٗا"])
            GrammarExampleRow(arabic: "وَفَجَّرۡنَا ٱلۡأَرۡضَ عُيُونٗا", reference: "54:12", reading: "wa fajjarna l-arDa \u{2018}uyoonaa",
                              note: String(localized: "And caused the earth to burst with springs: \u{2018}uyoon, what burst out of it"), focus: ["عُيُونٗا"])
        } header: {
            Text("THE TAMYEEZ: OF WHAT, IN WHAT RESPECT")
        } footer: {
            Text("The tamyeez is naSb and indefinite. It follows a word or a sentence that leaves a question open: a measure, a comparison like akthar (more), or a whole sentence like the head filled. Take it away and you are left asking with what? or in what?")
        }
    }

    private var numbersSection: some View {
        Section {
            ArticleTableCard(String(localized: "The word after a number"),
                             columns: [String(localized: "Number"), String(localized: "The counted word"), String(localized: "Example")],
                             rows: [
                                [String(localized: "3 to 10"), String(localized: "plural, jarr"), "sab\u{2018}a samaawaat"],
                                [String(localized: "11 to 99"), String(localized: "singular, naSb"), "aHada \u{2018}ashara kawkabaa"],
                                [String(localized: "100 and 1000"), String(localized: "singular, jarr"), "alfa sanah"],
                             ],
                             note: String(localized: "One and two need no number: the noun says it alone (kitaab, kitaabaan)."))

            GrammarExampleRow(arabic: "فَسَوَّىٰهُنَّ سَبۡعَ سَمَٰوَٰتٖ", reference: "2:29", reading: "fa sawwaahunna sab\u{2018}a samaawaat",
                              note: String(localized: "And made them seven heavens: after 3 to 10, a plural in jarr"), focus: ["سَمَٰوَٰتٖ"])
            GrammarExampleRow(arabic: "إِنِّي رَأَيۡتُ أَحَدَ عَشَرَ كَوۡكَبٗا", reference: "12:4", reading: "innee ra\u{2019}aytu aHada \u{2018}ashara kawkabaa",
                              note: String(localized: "Indeed I have seen eleven stars: after 11 to 99, one star, in naSb"), focus: ["كَوۡكَبٗا"])
            GrammarExampleRow(arabic: "فَلَبِثَ فِيهِمۡ أَلۡفَ سَنَةٍ", reference: "29:14", reading: "fa labitha feehim alfa sanah",
                              note: String(localized: "And he remained among them a thousand years: after 1000, one year, in jarr"), focus: ["سَنَةٍ"])
        } header: {
            Text("NUMBERS AND WHAT THEY COUNT")
        } footer: {
            Text("The counted word is the number\u{2019}s tamyeez. After 11 to 99 it is a true tamyeez in naSb; after 3 to 10, 100 and 1000 it is jarr, the muDaaf ilayhi of the number. The numbers 3 to 10 also take the gender opposite to the singular they count: sab\u{2018} samaawaat (samaa\u{2019} is feminine), but sab\u{2018}atu ayyaam (yawm is masculine).")
        }
    }

    private var glanceSection: some View {
        Section {
            ArticleTableCard(String(localized: "Haal or tamyeez?"),
                             columns: ["", String(localized: "Haal"), String(localized: "Tamyeez")],
                             rows: [
                                [String(localized: "Answers"), String(localized: "in what state?"), String(localized: "of what? in what respect?")],
                                [String(localized: "Explains"), String(localized: "a person or thing at the time of the action"), String(localized: "a vague word, number or sentence")],
                                [String(localized: "Ending"), String(localized: "naSb, usually indefinite"), String(localized: "naSb, indefinite")],
                                [String(localized: "A sentence?"), String(localized: "can be"), String(localized: "never")],
                             ])
        } header: {
            Text("TELLING THEM APART")
        }
    }
}

// MARK: - Exception with illaa

/// The exception: the excepted noun in naSb after a complete positive sentence, free to follow the
/// noun before it after a negative one, untouched when nothing is named before illaa (restriction),
/// laa ilaaha illa llaah, and ghayr and siwaa.
struct GrammarExceptionView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .exception) {
            leadSection
            positiveSection
            negativeSection
            restrictionSection
            tawheedSection
            ghayrSection
            GrammarRelatedSection([.negation, .inna, .objects])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "An exception (al-istithnaa\u{2019}) takes one out of a group: they all prostrated, except Iblees. It has three parts: the group (al-mustathnaa minh), the word illaa, and the one taken out (al-mustathnaa). Its ending depends on what the sentence before illaa looks like."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var positiveSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَسَجَدُوٓاْ إِلَّآ إِبۡلِيسَ", reference: "2:34", reading: "fa sajadoo illaa iblees",
                              note: String(localized: "So they prostrated, except for Iblees: the group is the -oo (they), Iblees is naSb"), focus: ["إِبۡلِيسَ"])
            GrammarExampleRow(arabic: "أَلۡفَ سَنَةٍ إِلَّا خَمۡسِينَ عَامٗا", reference: "29:14", reading: "alfa sanatin illaa khamseena \u{2018}aamaa",
                              note: String(localized: "A thousand years minus fifty years: khamseen is naSb, with a yaa"), focus: ["خَمۡسِينَ"])
        } header: {
            Text("A FULL SENTENCE THAT SAYS YES")
        } footer: {
            Text("When the sentence before illaa is complete and positive, the one taken out is always naSb. Iblees shows it with a fatha and no tanween (a name with no tanween); khamseen shows it with a yaa, as the tens do. Iblees was of the jinn (18:50), so many call the first row a disconnected exception, one taken out of a group it was never part of; it is naSb all the same.")
        }
    }

    private var negativeSection: some View {
        Section {
            GrammarExampleRow(arabic: "مَّا فَعَلُوهُ إِلَّا قَلِيلٞ مِّنۡهُمۡ", reference: "4:66", reading: "maa fa\u{2018}aloohu illaa qaleelum minhum",
                              note: String(localized: "They would not have done it, except for a few of them: qaleel is raf\u{2019}, following the -oo (they)"), focus: ["قَلِيلٞ"])
        } header: {
            Text("A FULL SENTENCE THAT SAYS NO")
        } footer: {
            Text("When the sentence before illaa is complete but negative, the one taken out may take the same ending as the group, as a badal (a word standing in for it), or be naSb. Hafs reads qaleelun, the badal of the they in fa\u{2018}aloohu; the naSb, qaleelan, is correct Arabic too and is one of the ten readings.")
        }
    }

    private var restrictionSection: some View {
        Section {
            GrammarExampleRow(arabic: "وَمَا مُحَمَّدٌ إِلَّا رَسُولٞ", reference: "3:144", reading: "wa maa muHammadun illaa rasool",
                              note: String(localized: "Muhammad is not but a messenger: rasool is the khabar, raf\u{2019}"), focus: ["رَسُولٞ"])
            GrammarExampleRow(arabic: "لَا يُكَلِّفُ ٱللَّهُ نَفۡسًا إِلَّا وُسۡعَهَا", reference: "2:286", reading: "laa yukallifu llaahu nafsan illaa wus\u{2018}ahaa",
                              note: String(localized: "Allah does not charge a soul except with its capacity: wus\u{2018} is the second object, naSb"), focus: ["وُسۡعَهَا"])
            GrammarExampleRow(arabic: "لَا يَاْيۡـَٔسُ مِن رَّوۡحِ ٱللَّهِ إِلَّا ٱلۡقَوۡمُ ٱلۡكَٰفِرُونَ", reference: "12:87", reading: "laa yay\u{2019}asu mir rawHi llaahi illa l-qawmu l-kaafiroon",
                              note: String(localized: "No one despairs of relief from Allah except the disbelieving people: al-qawm is the doer, raf\u{2019}"), focus: ["ٱلۡقَوۡمُ"])
        } header: {
            Text("NOTHING BEFORE ILLAA: RESTRICTION")
        } footer: {
            Text("When the sentence before illaa is negative and missing a part, nothing is named to take anything out of. Then illaa changes nothing: the word after it does the missing job and takes that job\u{2019}s ending, a khabar, an object or a doer in the three rows. Grammarians call it al-istithnaa\u{2019} al-mufarragh; its meaning is Hasr, restriction: Muhammad is a messenger and only that.")
        }
    }

    private var tawheedSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَٱعۡلَمۡ أَنَّهُۥ لَآ إِلَٰهَ إِلَّا ٱللَّهُ", reference: "47:19", reading: "fa\u{2018}lam annahoo laa ilaaha illa llaah",
                              note: String(localized: "So know that there is no deity except Allah: ilaaha has a fatha and no tanween, Allah is raf\u{2019}"), focus: ["إِلَٰهَ", "ٱللَّهُ"])
            GrammarExampleRow(arabic: "ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ", reference: "2:255", reading: "allaahu laa ilaaha illaa huwa",
                              note: String(localized: "Allah, there is no deity except Him: huwa stands where Allah stood, in the place of raf\u{2019}"), focus: ["هُوَ"])
        } header: {
            Text("LAA ILAAHA ILLA LLAAH")
        } footer: {
            Text("The laa here denies a whole kind, no deity at all, and works like inna, so ilaaha takes a fatha with no tanween (the Inna and Its Sisters page has this laa). Its khabar is understood, in the common analysis truly (Haqqun): none is worshipped in truth. Allah after illaa is raf\u{2019} as a badal, standing in for what was denied. So the phrase denies that anything is worshipped in truth, and affirms it for Allah alone.")
        }
    }

    private var ghayrSection: some View {
        Section {
            GrammarExampleRow(arabic: "حَضَرَ ٱلطُّلَّابُ إِلَّا زَيۡدًا", reading: "HaDara T-Tullaabu illaa zaydaa",
                              note: String(localized: "The students came, except Zayd: Zayd is naSb after illaa"), focus: ["زَيۡدًا"])
            GrammarExampleRow(arabic: "حَضَرَ ٱلطُّلَّابُ غَيۡرَ زَيۡدٍ", reading: "HaDara T-Tullaabu ghayra zayd",
                              note: String(localized: "The same, with ghayr: ghayr takes the naSb, and Zayd is jarr after it"), focus: ["غَيۡرَ", "زَيۡدٍ"])
            GrammarExampleRow(arabic: "مَا حَضَرَ غَيۡرُ زَيۡدٍ", reading: "maa HaDara ghayru zayd",
                              note: String(localized: "None came but Zayd: nothing before it, so ghayr is the doer, raf\u{2019}"), focus: ["غَيۡرُ"])
            GrammarExampleRow(arabic: "مَا حَضَرَ سِوَىٰ زَيۡدٍ", reading: "maa HaDara siwaa zayd",
                              note: String(localized: "The same with siwaa: its ending is unseen, and Zayd is jarr"), focus: ["سِوَىٰ"])
        } header: {
            Text("GHAYR AND SIWAA")
        } footer: {
            Text("Ghayr and siwaa (other than) can stand in for illaa. They are nouns, so they take the ending the word after illaa would have taken, and the noun after them is jarr, their muDaaf ilayhi. Siwaa ends in an alif, so its ending is never seen. In al-Faatiha, ghayr is not an exception: it stands in for those You favored, or describes them (see Al-Faatiha, Word by Word).")
        }
    }
}

// MARK: - Negation and questions

/// Saying no (laa, maa, lam, lammaa, lan, the laa that forbids, laysa, the maa that works like it, the
/// laa of the whole kind, and in meaning not) and asking (hal, the hamzah, and the question words).
struct GrammarNegationView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .negation) {
            leadSection
            verbNegationSection
            nounNegationSection
            yesNoSection
            questionWordsSection
            GrammarRelatedSection([.moods, .kaana, .inna, .exception])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Arabic has a word of no for each time and each kind of sentence, and some of them change the ending of the word after them. Questions open on hal or a hamzah for yes or no, and on a question word for everything else."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var verbNegationSection: some View {
        Section {
            ArticleTableCard(String(localized: "No, with a verb"),
                             columns: [String(localized: "Word"), String(localized: "Means"), String(localized: "The verb after it")],
                             rows: [
                                ["laa", String(localized: "does not"), String(localized: "present, unchanged")],
                                ["maa", String(localized: "did not, does not"), String(localized: "past or present, unchanged")],
                                ["lam", String(localized: "did not"), String(localized: "present, jazm")],
                                ["lammaa", String(localized: "has not yet"), String(localized: "present, jazm")],
                                ["lan", String(localized: "will never"), String(localized: "present, naSb")],
                                [String(localized: "laa (forbidding)"), String(localized: "do not!"), String(localized: "present, jazm")],
                             ])

            GrammarExampleRow(arabic: "لَا تَأۡخُذُهُۥ سِنَةٞ وَلَا نَوۡمٞ", reference: "2:255", reading: "laa ta\u{2019}khudhuhoo sinatun wa laa nawm",
                              note: String(localized: "Neither drowsiness overtakes Him nor sleep: laa leaves the present raf\u{2019}"), focus: ["تَأۡخُذُهُۥ"])
            GrammarExampleRow(arabic: "مَا وَدَّعَكَ رَبُّكَ وَمَا قَلَىٰ", reference: "93:3", reading: "maa wadda\u{2018}aka rabbuka wa maa qalaa",
                              note: String(localized: "Your Lord has not taken leave of you, nor has He detested you: maa before the past"), focus: ["وَدَّعَكَ"])
            GrammarExampleRow(arabic: "ٱلَّذِي لَمۡ يَتَّخِذۡ وَلَدٗا", reference: "17:111", reading: "alladhee lam yattakhidh waladaa",
                              note: String(localized: "Who has not taken a son: lam turns the present to the past, in jazm"), focus: ["يَتَّخِذۡ"])
            GrammarExampleRow(arabic: "وَلَمَّا يَعۡلَمِ ٱللَّهُ ٱلَّذِينَ جَٰهَدُواْ مِنكُمۡ", reference: "3:142", reading: "wa lammaa ya\u{2018}lami llaahu lladheena jaahadoo minkum",
                              note: String(localized: "While Allah has not yet made evident those of you who fight: lammaa, not yet, in jazm"), focus: ["يَعۡلَمِ"])
            GrammarExampleRow(arabic: "لَن نُّؤۡمِنَ لَكَ", reference: "2:55", reading: "lan nu\u{2019}mina lak",
                              note: String(localized: "We will never believe you: lan looks to the future, in naSb"), focus: ["نُّؤۡمِنَ"])
            GrammarExampleRow(arabic: "لَا تَقۡنَطُواْ مِن رَّحۡمَةِ ٱللَّهِ", reference: "39:53", reading: "laa taqnaToo mir raHmati llaah",
                              note: String(localized: "Do not despair of the mercy of Allah: the laa that forbids, in jazm, so the noon drops"), focus: ["تَقۡنَطُواْ"])
        } header: {
            Text("NOT, WITH A VERB")
        } footer: {
            Text("Lam and lammaa both make the present jazm and give it a past meaning; lammaa adds yet, and the kasra on ya\u{2018}lami only joins its sukoon to the next word. A plural like taqnaToona drops its noon for jazm and for naSb alike. The Present\u{2019}s Three Moods page has every word that changes the verb.")
        }
    }

    private var nounNegationSection: some View {
        Section {
            GrammarExampleRow(arabic: "لَيۡسُواْ سَوَآءٗ", reference: "3:113", reading: "laysoo sawaa\u{2019}aa",
                              note: String(localized: "They are not all the same: laysa makes its khabar naSb"), focus: ["سَوَآءٗ"])
            GrammarExampleRow(arabic: "مَا هَٰذَا بَشَرًا", reference: "12:31", reading: "maa haadhaa basharaa",
                              note: String(localized: "This is not a man: maa works like laysa, so bashar is naSb"), focus: ["بَشَرًا"])
            GrammarExampleRow(arabic: "لَا ظُلۡمَ ٱلۡيَوۡمَ", reference: "40:17", reading: "laa Zulma l-yawm",
                              note: String(localized: "No injustice today: laa denies the whole kind, with a fatha and no tanween"), focus: ["ظُلۡمَ"])
            GrammarExampleRow(arabic: "إِنۡ هَٰذَآ إِلَّا قَوۡلُ ٱلۡبَشَرِ", reference: "74:25", reading: "in haadhaa illaa qawlu l-bashar",
                              note: String(localized: "This is not but the word of a human being: in with illaa means not, never if"), focus: ["إِنۡ"])
        } header: {
            Text("NOT, WITH A NOUN SENTENCE")
        } footer: {
            Text("Laysa is a verb, one of kaana\u{2019}s sisters: its noun is raf\u{2019} and its khabar naSb. Maa can work the same way, the speech of the Hijaaz the Quran uses in the second row. The laa that denies a whole kind works like inna. In with a sukoon, followed by illaa, means not; it is not the in of if.")
        }
    }

    private var yesNoSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَهَلۡ وَجَدتُّم مَّا وَعَدَ رَبُّكُمۡ حَقّٗا قَالُواْ نَعَمۡ", reference: "7:44", reading: "fa hal wajattum maa wa\u{2018}ada rabbukum Haqqaa, qaaloo na\u{2018}am",
                              note: String(localized: "Have you found what your Lord promised to be true? They will say, Yes: hal asks, na\u{2018}am answers"), focus: ["فَهَلۡ"])
            GrammarExampleRow(arabic: "ءَأَنتُمۡ أَشَدُّ خَلۡقًا أَمِ ٱلسَّمَآءُ", reference: "79:27", reading: "a antum ashaddu khalqan ami s-samaa\u{2019}",
                              note: String(localized: "Are you a more difficult creation or is the heaven: the hamzah with am asks which of two"), focus: ["ءَأَنتُمۡ", "أَمِ"])
        } header: {
            Text("YES OR NO")
        } footer: {
            Text("Hal and the hamzah (a-) both ask for yes or no; the answer is na\u{2018}am (yes), laa (no), or balaa (yes, it is so) to a question with a no in it. Only the hamzah asks which of two, with am (or), and only the hamzah comes before a no: a-laysa llaahu bi-aHkami l-Haakimeen (95:8), is not Allah the most just of judges, asks for a firm yes. Most questions in the Quran ask in this way, to stir or to affirm, not for news.")
        }
    }

    private var questionWordsSection: some View {
        Section {
            ArticleTableCard(String(localized: "The question words"),
                             columns: [String(localized: "Word"), String(localized: "Asks"), String(localized: "In the Quran")],
                             rows: [
                                ["man", String(localized: "who?"), "2:255"],
                                [String(localized: "maa, maadhaa"), String(localized: "what?"), "101:3, 2:215"],
                                ["kayfa", String(localized: "how?"), "2:28"],
                                ["ayna", String(localized: "where?"), "81:26"],
                                ["mataa", String(localized: "when?"), "2:214"],
                                ["ayyaana", String(localized: "when? (of something great)"), "79:42"],
                                ["annaa", String(localized: "how? from where?"), "19:20"],
                                ["kam", String(localized: "how many? how long?"), "23:112"],
                                ["lima", String(localized: "why?"), "61:2"],
                             ])

            GrammarExampleRow(arabic: "مَن ذَا ٱلَّذِي يَشۡفَعُ عِندَهُۥٓ", reference: "2:255", reading: "man dha lladhee yashfa\u{2018}u \u{2018}indah",
                              note: String(localized: "Who is it that can intercede with Him: man, who"), focus: ["مَن"])
            GrammarExampleRow(arabic: "كَيۡفَ تَكۡفُرُونَ بِٱللَّهِ", reference: "2:28", reading: "kayfa takfuroona billaah",
                              note: String(localized: "How can you disbelieve in Allah: kayfa, how"), focus: ["كَيۡفَ"])
            GrammarExampleRow(arabic: "لِمَ تَقُولُونَ مَا لَا تَفۡعَلُونَ", reference: "61:2", reading: "lima taqooloona maa laa taf\u{2018}aloon",
                              note: String(localized: "Why do you say what you do not do: lima, why, is li + maa"), focus: ["لِمَ"])
            GrammarExampleRow(arabic: "كَمۡ لَبِثۡتُمۡ فِي ٱلۡأَرۡضِ عَدَدَ سِنِينَ", reference: "23:112", reading: "kam labithtum fi l-arDi \u{2018}adada sineen",
                              note: String(localized: "How long did you remain on earth in number of years: kam, and \u{2018}adad its tamyeez"), focus: ["كَمۡ"])
        } header: {
            Text("THE QUESTION WORDS")
        } footer: {
            Text("A question word comes first in its sentence and keeps its job inside it: man in the first row is the mubtada\u{2019}, kayfa says how. Most are mabnee, their ending fixed. Lima is li (for) with maa, its alif dropped as it always is after a harf of jarr.")
        }
    }
}

// MARK: - Al-Faatiha, word by word

/// The Opening parsed in full, one section per ayah and one row per word, in the common analysis,
/// with the other where two are common.
struct GrammarFaatihaView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .faatiha) {
            leadSection
            methodSection
            ayah1
            ayah2
            ayah3
            ayah4
            ayah5
            ayah6
            ayah7
            GrammarRelatedSection([.idaafah, .adjectives, .pointing, .terms])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Parsing (i\u{2019}raab) is saying, for every word, what it is and what it is doing. Al-Faatiha is the place to start: you recite it in every rak\u{2018}ah, and its seven ayahs hold most of what these pages teach."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var methodSection: some View {
        Section {
            ArticleChecklist([String(localized: "What kind of word is it: a noun, a verb or a harf?"),
                              String(localized: "What job does it do in its sentence?"),
                              String(localized: "Is its ending fixed (mabnee) or does it change (mu\u{2019}rab)?"),
                              String(localized: "If it changes: which ending is it, and what caused it?")],
                             title: String(localized: "Four questions for every word"))
        } header: {
            Text("HOW TO PARSE A WORD")
        } footer: {
            Text("Each row below answers the four questions for one word. Where the scholars of i\u{2019}raab give two common analyses, the first named is the more common.")
        }
    }

    private var ayah1: some View {
        Section {
            GrammarExampleRow(arabic: "بِسۡمِ", reference: "1:1", reading: "bismi",
                              note: String(localized: "Bi, a harf of jarr, and ism, a noun in jarr after it: tied to an understood verb, I begin"))
            GrammarExampleRow(arabic: "ٱللَّهِ", reference: "1:1", reading: "llaahi",
                              note: String(localized: "MuDaaf ilayhi of ism, so jarr: the name of Allah"))
            GrammarExampleRow(arabic: "ٱلرَّحۡمَٰنِ", reference: "1:1", reading: "r-raHmaani",
                              note: String(localized: "An adjective (na\u{2019}t) of Allah, so jarr like Him"))
            GrammarExampleRow(arabic: "ٱلرَّحِيمِ", reference: "1:1", reading: "r-raHeem",
                              note: String(localized: "A second adjective of Allah, jarr"))
        } header: {
            Text("AYAH 1: BISMILLAAH")
        } footer: {
            Text("In the name of Allah, the Entirely Merciful, the Especially Merciful. The phrase bismi llaah needs something to hang on, a verb or noun left unsaid: I begin, or I recite.")
        }
    }

    private var ayah2: some View {
        Section {
            GrammarExampleRow(arabic: "ٱلۡحَمۡدُ", reference: "1:2", reading: "al-Hamdu",
                              note: String(localized: "The mubtada\u{2019}, raf\u{2019} with a damma"))
            GrammarExampleRow(arabic: "لِلَّهِ", reference: "1:2", reading: "lillaahi",
                              note: String(localized: "Li, a harf of jarr, and Allah in jarr: together the khabar"))
            GrammarExampleRow(arabic: "رَبِّ", reference: "1:2", reading: "rabbi",
                              note: String(localized: "An adjective of Allah (a badal in another analysis), jarr, and muDaaf"))
            GrammarExampleRow(arabic: "ٱلۡعَٰلَمِينَ", reference: "1:2", reading: "l-\u{2018}aalameen",
                              note: String(localized: "MuDaaf ilayhi, jarr with a yaa, like a sound masculine plural"))
        } header: {
            Text("AYAH 2: AL-HAMDU LILLAAH")
        } footer: {
            Text("All praise is due to Allah, Lord of the worlds. A nominal sentence: al-Hamdu is what is spoken of, and lillaah is what is said of it.")
        }
    }

    private var ayah3: some View {
        Section {
            GrammarExampleRow(arabic: "ٱلرَّحۡمَٰنِ", reference: "1:3", reading: "ar-raHmaani",
                              note: String(localized: "An adjective of Allah in the ayah before, jarr"))
            GrammarExampleRow(arabic: "ٱلرَّحِيمِ", reference: "1:3", reading: "r-raHeem",
                              note: String(localized: "A second adjective, jarr"))
        } header: {
            Text("AYAH 3: AR-RAHMAAN AR-RAHEEM")
        } footer: {
            Text("The Entirely Merciful, the Especially Merciful. Both still describe Allah from ayah 2, so they keep His jarr across the ayah\u{2019}s end.")
        }
    }

    private var ayah4: some View {
        Section {
            GrammarExampleRow(arabic: "مَٰلِكِ", reference: "1:4", reading: "maaliki",
                              note: String(localized: "Another adjective of Allah, jarr, and muDaaf"))
            GrammarExampleRow(arabic: "يَوۡمِ", reference: "1:4", reading: "yawmi",
                              note: String(localized: "MuDaaf ilayhi, jarr, and muDaaf in its turn"))
            GrammarExampleRow(arabic: "ٱلدِّينِ", reference: "1:4", reading: "d-deen",
                              note: String(localized: "MuDaaf ilayhi of yawm, jarr"))
        } header: {
            Text("AYAH 4: MAALIKI YAWMI D-DEEN")
        } footer: {
            Text("Sovereign of the Day of Recompense. Three nouns in a chain of idaafah: the sovereign of the day of the recompense. Only the last has al; the first two are made definite by what follows them.")
        }
    }

    private var ayah5: some View {
        Section {
            GrammarExampleRow(arabic: "إِيَّاكَ", reference: "1:5", reading: "iyyaaka",
                              note: String(localized: "A detached pronoun, mabnee, in the place of naSb: the object, brought first to mean You alone"))
            GrammarExampleRow(arabic: "نَعۡبُدُ", reference: "1:5", reading: "na\u{2018}budu",
                              note: String(localized: "A present verb, raf\u{2019}; its doer is a hidden we"))
            GrammarExampleRow(arabic: "وَإِيَّاكَ", reference: "1:5", reading: "wa iyyaaka",
                              note: String(localized: "Wa joins the two sentences; iyyaaka is again the object brought first"))
            GrammarExampleRow(arabic: "نَسۡتَعِينُ", reference: "1:5", reading: "nasta\u{2018}een",
                              note: String(localized: "A present verb of Form X, raf\u{2019}; its doer a hidden we"))
        } header: {
            Text("AYAH 5: IYYAAKA NA\u{2018}BUDU")
        } footer: {
            Text("It is You we worship and You we ask for help. The object normally comes after its verb; brought before it, it limits: You and no one else. Na\u{2018}budu iyyaaka would only say we worship You.")
        }
    }

    private var ayah6: some View {
        Section {
            GrammarExampleRow(arabic: "ٱهۡدِنَا", reference: "1:6", reading: "ihdinaa",
                              note: String(localized: "A command, mabnee on dropping its weak last letter; its doer a hidden you, and -naa (us) its first object"))
            GrammarExampleRow(arabic: "ٱلصِّرَٰطَ", reference: "1:6", reading: "S-SiraaTa",
                              note: String(localized: "The second object, naSb"))
            GrammarExampleRow(arabic: "ٱلۡمُسۡتَقِيمَ", reference: "1:6", reading: "l-mustaqeem",
                              note: String(localized: "An adjective of aS-SiraaT, naSb like it"))
        } header: {
            Text("AYAH 6: IHDINA S-SIRAAT")
        } footer: {
            Text("Guide us to the straight path. Ihdi is the command of hadaa, to guide, which ends in a weak letter; the command drops it. Said to Allah, a command is a supplication.")
        }
    }

    private var ayah7: some View {
        Section {
            GrammarExampleRow(arabic: "صِرَٰطَ", reference: "1:7", reading: "SiraaTa",
                              note: String(localized: "A badal of aS-SiraaT in ayah 6, naSb, and muDaaf"))
            GrammarExampleRow(arabic: "ٱلَّذِينَ", reference: "1:7", reading: "lladheena",
                              note: String(localized: "A relative noun, mabnee, in the place of jarr as muDaaf ilayhi"))
            GrammarExampleRow(arabic: "أَنۡعَمۡتَ", reference: "1:7", reading: "an\u{2018}amta",
                              note: String(localized: "A past verb; the -ta (You) is its doer. With what follows, the clause of alladheena"))
            GrammarExampleRow(arabic: "عَلَيۡهِمۡ", reference: "1:7", reading: "\u{2018}alayhim",
                              note: String(localized: "\u{2018}Alaa, a harf of jarr, and -him in the place of jarr: tied to an\u{2018}amta"))
            GrammarExampleRow(arabic: "غَيۡرِ", reference: "1:7", reading: "ghayri",
                              note: String(localized: "A badal of alladheena (an adjective in another analysis), jarr, and muDaaf"))
            GrammarExampleRow(arabic: "ٱلۡمَغۡضُوبِ", reference: "1:7", reading: "l-maghDoobi",
                              note: String(localized: "MuDaaf ilayhi, jarr: a passive participle, those angered with"))
            GrammarExampleRow(arabic: "عَلَيۡهِمۡ", reference: "1:7", reading: "\u{2018}alayhim",
                              note: String(localized: "Harf of jarr and pronoun, in the place of raf\u{2019}: the naa\u{2019}ib al-faa\u{2019}il of al-maghDoob"))
            GrammarExampleRow(arabic: "وَلَا", reference: "1:7", reading: "wa laa",
                              note: String(localized: "Wa joins; laa stresses the not already in ghayr"))
            GrammarExampleRow(arabic: "ٱلضَّآلِّينَ", reference: "1:7", reading: "D-Daalleen",
                              note: String(localized: "Joined to al-maghDoob, so jarr, with a yaa: a sound masculine plural"))
        } header: {
            Text("AYAH 7: SIRAATA LLADHEENA")
        } footer: {
            Text("The path of those upon whom You have bestowed favor, not of those who have evoked Your anger or of those who are astray. The same \u{2018}alayhim appears twice with two jobs: after an\u{2018}amta it says on whom; after al-maghDoob it stands in for the doer of a passive.")
        }
    }
}
