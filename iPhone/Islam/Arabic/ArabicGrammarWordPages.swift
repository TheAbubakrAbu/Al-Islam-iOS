import SwiftUI

// The START HERE and THE WORD pages of Arabic Grammar, and the glossary (index:
// ArabicGrammarFoundations.swift, 2026-12-06): the Overview, the three kinds of word and their signs,
// roots and patterns, and every term the pages use. Each is a `GrammarPage` of worked rows, the rule said
// once in a footer; Quran phrases are the Hafs text at their reference (Scripts/verify_grammar_quotes.py),
// the teaching words written the Quran's way.

// MARK: - Overview

/// What nahw, sarf and i'raab are, why the Quran's meaning hangs on its endings, how the pages are
/// ordered, and how to study them.
struct GrammarOverviewView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .overview) {
            leadSection
            whatSection
            quranSection
            bedouinSection
            endingsSection
            historySection
            orderSection
            studySection
            GrammarRelatedSection([.wordKinds, .roots, .faatiha, .terms])
        }
    }

    private var leadSection: some View {
        Section {
            // The two halves as a pair of cards (Abu, 2026-12-08, from a reel on nahw and sarf: nahw
            // "the ending", sarf "the build"), the way the word-kinds page opens on its three.
            HStack(alignment: .top, spacing: 8) {
                GrammarCard(specimen: "ٱلنَّحۡوُ", reading: "an-naHw", title: String(localized: "Nahw"),
                            caption: String(localized: "the ending: the job a word does in its sentence"))
                GrammarCard(specimen: "ٱلصَّرۡفُ", reading: "aS-Sarf", title: String(localized: "Sarf"),
                            caption: String(localized: "the build: the shape of the word itself"))
            }
            .fixedSize(horizontal: false, vertical: true)
            // Right to left, like the script: nahw first, on the right.
            .environment(\.layoutDirection, .rightToLeft)
            .padding(.vertical, 4)

            ArticleLead(String(localized: "Arabic grammar is the study of how Arabic words are built and how they work together. It has two halves: nahw, the grammar of the sentence, and sarf, the grammar of the single word. Together they show who does what in an ayah, not only what each word means."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var whatSection: some View {
        Section {
            ArticleTermCard(String(localized: "Nahw"), arabic: "نَحۡوٌ",
                            meaning: String(localized: "Literally a direction, a way. The grammar of the sentence: the job each word does, and the ending that shows it. Most of these pages are nahw."))
            ArticleTermCard(String(localized: "Sarf"), arabic: "صَرۡفٌ",
                            meaning: String(localized: "Literally turning. The grammar of the single word: how one root is turned into many words by the patterns laid over it. Roots and Patterns, the verb forms and the nouns made from verbs are sarf."))
            ArticleTermCard(String(localized: "I\u{2019}raab"), arabic: "إِعۡرَابٌ",
                            meaning: String(localized: "Literally making clear. The change at the end of a word that shows its job: raf\u{2019}, naSb, jarr or jazm. To do the i\u{2019}raab of an ayah is to name every word\u{2019}s job and its ending."))
        } header: {
            Text("WHAT GRAMMAR IS")
        } footer: {
            // The two classic definitions the cards above shorten: Ibn al-Haajib (d. 646 AH) opens
            // ash-Shaafiyah with sarf, al-Ajurrumiyyah (Ibn Aajurroom, d. 723 AH) defines i'raab.
            Text("Nahw looks at the ending, sarf at the build. Ibn al-Haajib opens ash-Shaafiyah defining sarf as the rules for the states of a word\u{2019}s build that are not i\u{2019}raab; al-Ajurrumiyyah defines i\u{2019}raab as the change at the ends of words as the words working on them change.")
        }
    }

    private var quranSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّآ أَنزَلۡنَٰهُ قُرۡءَٰنًا عَرَبِيّٗا لَّعَلَّكُمۡ تَعۡقِلُونَ", reference: "12:2", reading: "innaa anzalnaahu qur\u{2019}aanan \u{2018}arabiyyal la\u{2018}allakum ta\u{2018}qiloon",
                              note: String(localized: "Indeed, We have sent it down as an Arabic Quran that you might understand"), focus: ["عَرَبِيّٗا"])
            GrammarExampleRow(arabic: "بِلِسَانٍ عَرَبِيّٖ مُّبِينٖ", reference: "26:195", reading: "bi-lisaanin \u{2018}arabiyyim mubeen",
                              note: String(localized: "In a clear Arabic language"), focus: ["عَرَبِيّٖ"])
        } header: {
            Text("WHY IT MATTERS FOR THE QURAN")
        } footer: {
            Text("Allah sent the Quran down in Arabic and called that Arabic clear. Grammar is how a learner reaches that clarity: it shows which word does the action and which receives it, and how each phrase hangs on the one before.")
        }
    }

    /// Hearing the meaning without the rules (Abu, 2026-12-09, from a marhaba! reel, "how did a Bedouin
    /// spot the mistake?"). Al-WaaHidee tells it in at-Tafseer al-WaseeT (2/185) under 5:38, in
    /// al-Asma'ee's own words, with no chain.
    private var bedouinSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَٱقۡطَعُوٓاْ أَيۡدِيَهُمَا", reference: "5:38", reading: "faqTa\u{2018}oo aydiyahumaa",
                              note: String(localized: "Cut off their hands: the ruling for the thief, man or woman"), focus: ["فَٱقۡطَعُوٓاْ"])
            GrammarExampleRow(arabic: "وَٱللَّهُ عَزِيزٌ حَكِيمٞ", reference: "5:38", reading: "wallaahu \u{2018}azeezun Hakeem",
                              note: String(localized: "And Allah is Mighty and Wise: how the same ayah ends"), focus: ["عَزِيزٌ", "حَكِيمٞ"])
        } header: {
            Text("THE BEDOUIN WHO HEARD THE MISTAKE")
        } footer: {
            Text("Al-aSma\u{2018}ee, the great scholar of the Arabs\u{2019} language, said he once recited this ayah beside a Bedouin and slipped, ending it: and Allah is Forgiving, Merciful. Whose words are these, the man asked. Allah\u{2019}s, he said. Recite it again. He did, and the Bedouin said: that is not Allah\u{2019}s speech. Corrected to Mighty, Wise, he said: now you have it. Asked whether he read the Quran, he said no; but He was mighty, so He ruled, so He cut, and had He forgiven and shown mercy He would not have cut. Al-WaaHidee tells it in his tafseer of this ayah. The man knew no rules; he knew the language, which the rules are a way to reach.")
        }
    }

    private var endingsSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِنَّمَا يَخۡشَى ٱللَّهَ مِنۡ عِبَادِهِ ٱلۡعُلَمَٰٓؤُاْ", reference: "35:28", reading: "innamaa yakhshaa llaaha min \u{2018}ibaadihi l-\u{2018}ulamaa\u{2019}u",
                              note: String(localized: "Only those fear Allah, from among His servants, who have knowledge: Allah ends in a fatha, the one feared; al-\u{2018}ulamaa\u{2019}u in a damma, the ones who fear"), focus: ["ٱللَّهَ", "ٱلۡعُلَمَٰٓؤُاْ"])
            GrammarExampleRow(arabic: "وَإِذِ ٱبۡتَلَىٰٓ إِبۡرَٰهِـۧمَ رَبُّهُۥ", reference: "2:124", reading: "wa idhi btalaa ibraaheema rabbuh",
                              note: String(localized: "When Abraham was tried by his Lord: Ibraaheem comes first but ends in a fatha, so he is the one tried; rabbuhu ends in a damma, the One who tried him"), focus: ["إِبۡرَٰهِـۧمَ", "رَبُّهُۥ"])
            GrammarExampleRow(arabic: "أَنَّ ٱللَّهَ بَرِيٓءٞ مِّنَ ٱلۡمُشۡرِكِينَ وَرَسُولُهُۥ", reference: "9:3", reading: "anna llaaha baree\u{2019}um mina l-mushrikeena wa rasooluh",
                              note: String(localized: "That Allah is disassociated from the disbelievers, and so is His Messenger: rasooluhu has a damma; with a kasra it would join those disowned"), focus: ["وَرَسُولُهُۥ"])
        } header: {
            Text("ONE ENDING, ANOTHER MEANING")
        } footer: {
            Text("Arabic can move its words around because the endings say who does what: in the first two rows the one doing the action comes last. Change one ending in any of these rows and the meaning turns over. The early grammarians are said to have set the rules down to keep the Quran from being misread, and Abu al-Aswad ad-Du\u{2019}ali, a student of \u{2018}Ali, is said to have been the first.")
        }
    }

    /// Who set grammar down (Abu, 2026-12-09, from marhaba! reels: "who wrote the first Arabic grammar
    /// book?" and "who drew the fatha?"). The reel says Sibawayh wrote the first; his is the oldest that
    /// has come down to us, the books before it lost. The Sibawayh story is from his biographies (Nasr
    /// ibn 'Ali, through Yaaqoot and others); which word he misread varies between them.
    private var historySection: some View {
        Section {
            ArticleTermCard(String(localized: "Abu al-Aswad ad-Du\u{2019}ali (d. 69 AH)"), arabic: "أَبُو ٱلۡأَسۡوَدِ ٱلدُّؤَلِيُّ",
                            meaning: String(localized: "A student of \u{2018}Ali in Basra, said to be the first to set the rules down. He also marked the vowels of the muSHaf in dots of red: above a letter for a, beneath it for i, in front of it for u."))
            ArticleTermCard(String(localized: "Al-Khaleel ibn Ahmad (d. 170 AH)"), arabic: "ٱلۡخَلِيلُ بۡنُ أَحۡمَدَ",
                            meaning: String(localized: "Turned the red dots into the small letters still written: a flat alif for the fatha, a small waaw for the damma, a yaa beneath for the kasra, with the shaddah and the sukoon. He began the first Arabic dictionary, set out the meters of poetry, and taught Sibawayh."))
            ArticleTermCard(String(localized: "Sibawayh (d. about 180 AH)"), arabic: "سِيبَوَيۡهِ",
                            meaning: String(localized: "\u{2018}Amr ibn \u{2018}Uthmaan, a Persian from near Shiraz; his name is Persian for scent of apples. His book, called simply al-Kitaab, the Book, is the oldest full grammar of Arabic that has come down to us."))
            #if os(iOS)
            ArticleDoorRow(door: .article("PreservationScriptView"))
            #endif
        } header: {
            Text("WHO WROTE IT DOWN")
        } footer: {
            Text("Sibawayh came to Basra to study hadith. Reading before Hammaad ibn Salamah, his biographers say, he got the ending of a word wrong and was corrected; he answered that he would seek a knowledge in which no one could ever fault him, and went to al-Khaleel. The dates are the years they died.")
        }
    }

    private var orderSection: some View {
        Section {
            ArticleBullet(verbatim: String(localized: "The Word: the three kinds of word, the root and pattern every word is built on, the pronouns, and the harfs."))
            ArticleBullet(verbatim: String(localized: "The Noun: its endings, its gender and number, what makes it definite, and the nouns that behave differently."))
            ArticleBullet(verbatim: String(localized: "The Verb: past, present and command, the ten forms, the weak roots, and the moods of the present."))
            ArticleBullet(verbatim: String(localized: "The Sentence: the two kinds of sentence, the words that take them over, and how nouns join and describe each other."))
            ArticleBullet(verbatim: String(localized: "Saying More: the objects, the state and the specification, the exception, negation and questions, and the if-sentence."))
            ArticleBullet(verbatim: String(localized: "Reading the Quran: al-Faatiha parsed word by word, with the rules above at work."))
        } header: {
            Text("HOW THESE PAGES ARE ORDERED")
        } footer: {
            Text("Each page ends with Previous and Next, so you can read straight through, and a list of the pages it leans on. Grammar Terms, under Quick Reference, has every term in one place.")
        }
    }

    private var studySection: some View {
        Section {
            ArticleChecklist([String(localized: "Learn the three kinds of word first: everything else hangs on them"),
                              String(localized: "Say the endings aloud as you read, and hear the damma, fatha and kasra change"),
                              String(localized: "Parse one short ayah a day: name each word\u{2019}s kind, its job and its ending"),
                              String(localized: "Check yourself with a teacher, or with a book of the Quran\u{2019}s i\u{2019}raab")],
                             title: String(localized: "Four habits that make it stick"))

            ArticleParagraph(verbatim: String(localized: "New words fade fast. Go back to each one a day after you meet it, again three days later, then a week later: each return makes it last longer than the one before."))

            ArticleParagraph(verbatim: String(localized: "These pages cover the foundations the classic beginner texts teach. To go further, students have long read al-Ajurrumiyyah, then Qatr an-Nada of Ibn Hisham, then the Alfiyyah of Ibn Malik; the Madinah Arabic books teach the same grammar through lessons and drills."))

            ArticleClosing(String(localized: "Grammar serves the Quran: every rule here is shown in an ayah, so the next time you recite it, you see the rule at work."))
        } header: {
            Text("HOW TO STUDY")
        }
    }
}

// MARK: - Noun, verb or harf

/// The kalimah and the kalaam, the ism and its five signs, the fi'l and its signs before and after it,
/// and the harf, which takes the signs of neither.
struct GrammarWordKindsView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .wordKinds) {
            leadSection
            speechSection
            nounSection
            verbSection
            harfSection
            glanceSection
            GrammarRelatedSection([.noun, .verb, .harf, .roots])
        }
    }

    private var leadSection: some View {
        Section {
            HStack(alignment: .top, spacing: 8) {
                GrammarCard(specimen: ArabicGrammarTopic.noun.specimen, reading: "ism",
                            title: String(localized: "Noun"), caption: String(localized: "a name: a person, a thing, an idea"))
                GrammarCard(specimen: ArabicGrammarTopic.verb.specimen, reading: "fi\u{2019}l",
                            title: String(localized: "Verb"), caption: String(localized: "an action, in a time"))
                // The dotted key: the catalog's plain "Particle" is the word-grammar card's لام الحرف.
                GrammarCard(specimen: ArabicGrammarTopic.harf.specimen, reading: "Harf",
                            title: String(localized: "grammar.particle", defaultValue: "Particle"), caption: String(localized: "a link: in, from, and"))
            }
            .fixedSize(horizontal: false, vertical: true)
            // Right to left, like the script: the noun first, on the right.
            .environment(\.layoutDirection, .rightToLeft)
            .padding(.vertical, 4)

            ArticleLead(String(localized: "Every Arabic word is one of three kinds: an ism (a noun), a fi\u{2019}l (a verb) or a Harf (a particle). Grammar starts by telling them apart, and the noun and the verb each have signs that give them away."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var speechSection: some View {
        Section {
            GrammarExampleRow(arabic: "كِتَابٌ", reading: "kitaab",
                              note: String(localized: "A book: one word with a meaning, a kalimah"))
            GrammarExampleRow(arabic: "فِي", reading: "fee",
                              note: String(localized: "In: a harf is a kalimah too"))
            GrammarExampleRow(arabic: "وَٱللَّهُ عَلِيمٌ حَكِيمٞ", reference: "4:26", reading: "wallaahu \u{2018}aleemun Hakeem",
                              note: String(localized: "And Allah is Knowing and Wise: words that say something whole, kalaam"))
        } header: {
            Text("WORD AND SPEECH")
        } footer: {
            Text("A kalimah is a single word with a meaning. Kalaam is words put together into a statement that is complete and useful, one the listener can rest on. Grammar studies how kalimahs become kalaam.")
        }
    }

    private var nounSection: some View {
        Section {
            GrammarExampleRow(arabic: "قُلۡ هُوَ ٱللَّهُ أَحَدٌ", reference: "112:1", reading: "qul huwa llaahu aHad",
                              note: String(localized: "Say, He is Allah, One: aHadun ends in tanween"), focus: ["أَحَدٌ"])
            GrammarExampleRow(arabic: "ٱلۡحَمۡدُ لِلَّهِ", reference: "1:2", reading: "al-Hamdu lillaah",
                              note: String(localized: "All praise is due to Allah: al-Hamd opens with the article al"), focus: ["ٱلۡحَمۡدُ"])
            GrammarExampleRow(arabic: "بِسۡمِ ٱللَّهِ", reference: "1:1", reading: "bismi llaah",
                              note: String(localized: "In the name of Allah: ismi ends in a kasra after bi, and only a noun takes jarr"), focus: ["بِسۡمِ"])
            GrammarExampleRow(arabic: "يَٰمَرۡيَمُ إِنَّ ٱللَّهَ ٱصۡطَفَىٰكِ", reference: "3:42", reading: "yaa maryamu inna llaaha STafaaki",
                              note: String(localized: "O Mary, indeed Allah has chosen you: only a noun is called with yaa"), focus: ["يَٰمَرۡيَمُ"])
            GrammarExampleRow(arabic: "ٱللَّهُ نُورُ ٱلسَّمَٰوَٰتِ وَٱلۡأَرۡضِ", reference: "24:35", reading: "allaahu nooru s-samaawaati wal-arD",
                              note: String(localized: "Allah is the Light of the heavens and the earth: something is said about Allah, and only a noun can be spoken about"), focus: ["ٱللَّهُ"])
        } header: {
            Text("THE SIGNS OF A NOUN")
        } footer: {
            Text("Any one sign is enough: tanween, the article al, the kasra of jarr, being called with yaa, or being the thing a sentence is about. The last is what makes a pronoun like huwa a noun, though it takes none of the others.")
        }
    }

    private var verbSection: some View {
        Section {
            GrammarExampleRow(arabic: "قَدۡ أَفۡلَحَ ٱلۡمُؤۡمِنُونَ", reference: "23:1", reading: "qad aflaHa l-mu\u{2019}minoon",
                              note: String(localized: "Certainly will the believers have succeeded: qad comes only before a verb"), focus: ["قَدۡ"])
            GrammarExampleRow(arabic: "سَيَقُولُ ٱلسُّفَهَآءُ مِنَ ٱلنَّاسِ", reference: "2:142", reading: "sa-yaqoolu s-sufahaa\u{2019}u mina n-naas",
                              note: String(localized: "The foolish among the people will say: sa- before a present verb points ahead"), focus: ["سَيَقُولُ"])
            GrammarExampleRow(arabic: "وَلَسَوۡفَ يُعۡطِيكَ رَبُّكَ فَتَرۡضَىٰٓ", reference: "93:5", reading: "wa la-sawfa yu\u{2018}Teeka rabbuka fa-tarDaa",
                              note: String(localized: "And your Lord is going to give you, and you will be satisfied: sawfa, will, often of a time further off"), focus: ["وَلَسَوۡفَ"])
            GrammarExampleRow(arabic: "إِذَا ٱلشَّمۡسُ كُوِّرَتۡ", reference: "81:1", reading: "idha sh-shamsu kuwwirat",
                              note: String(localized: "When the sun is wrapped up: the quiet taa of she ends a past verb"), focus: ["تۡ"])
            GrammarExampleRow(arabic: "صِرَٰطَ ٱلَّذِينَ أَنۡعَمۡتَ عَلَيۡهِمۡ", reference: "1:7", reading: "SiraaTa lladheena an\u{2018}amta \u{2018}alayhim",
                              note: String(localized: "The path of those upon whom You have bestowed favor: -ta, the taa of the doer, You"), focus: ["أَنۡعَمۡتَ"])
            GrammarExampleRow(arabic: "فَكُلِي وَٱشۡرَبِي وَقَرِّي عَيۡنٗا", reference: "19:26", reading: "fa-kulee washrabee wa qarree \u{2018}aynaa",
                              note: String(localized: "So eat and drink and be contented: -ee, the yaa of you, said to one woman"), focus: ["فَكُلِي", "وَٱشۡرَبِي", "وَقَرِّي"])
            GrammarExampleRow(arabic: "لَيُسۡجَنَنَّ وَلَيَكُونٗا مِّنَ ٱلصَّٰغِرِينَ", reference: "12:32", reading: "la-yusjananna wa la-yakoonam mina S-Saaghireen",
                              note: String(localized: "He will surely be imprisoned and will be of those debased: the noon of emphasis, heavy and light"), focus: ["لَيُسۡجَنَنَّ", "وَلَيَكُونٗا"])
        } header: {
            Text("THE SIGNS OF A VERB")
        } footer: {
            Text("Qad, sa- and sawfa come before a verb; the quiet taa of she, the taa of the doer, the yaa said to a woman and the noon of emphasis join its end. A word that takes one of these is a verb. In the last row the light noon is written as a tanween over an alif, and a reciter who stops there says la-yakoonaa.")
        }
    }

    private var harfSection: some View {
        Section {
            GrammarExampleRow(arabic: "مِنَ ٱلۡجِنَّةِ وَٱلنَّاسِ", reference: "114:6", reading: "mina l-jinnati wan-naas",
                              note: String(localized: "From among the jinn and mankind: min and wa- are harfs"), focus: ["مِنَ", "وَ"])
            GrammarExampleRow(arabic: "فِي جِيدِهَا حَبۡلٞ مِّن مَّسَدِۭ", reference: "111:5", reading: "fee jeedihaa Hablum mim masad",
                              note: String(localized: "Around her neck is a rope of fiber: fee and min"), focus: ["فِي", "مِّن"])
            GrammarExampleRow(arabic: "هَلۡ أَتَىٰكَ حَدِيثُ ٱلۡغَٰشِيَةِ", reference: "88:1", reading: "hal ataaka Hadeethu l-ghaashiyah",
                              note: String(localized: "Has there reached you the report of the Overwhelming: hal, the harf that asks"), focus: ["هَلۡ"])
        } header: {
            Text("THE HARF: NO SIGN OF EITHER")
        } footer: {
            Text("A harf takes no sign of a noun or a verb: it means something only with the words around it. Some join one word to another, some put a noun into jarr, some ask, deny or stress. Basic Harf has the common ones.")
        }
    }

    private var glanceSection: some View {
        Section(header: Text("AT A GLANCE")) {
            ArticleTableCard(String(localized: "The three kinds of word"),
                             columns: [String(localized: "Kind"), String(localized: "Its signs"), String(localized: "Example")],
                             rows: [
                                [String(localized: "Noun (ism)"), String(localized: "Tanween, al, jarr, being called, being spoken about"), "ٱلۡكِتَابُ"],
                                [String(localized: "Verb (fi\u{2019}l)"), String(localized: "Qad, sa-, sawfa; the taa of she or of the doer; the yaa said to a woman; the noon of emphasis"), "قَدۡ كَتَبَتۡ"],
                                [String(localized: "Harf"), String(localized: "None of these"), "فِي"],
                             ])
        }
    }
}

// MARK: - Roots and patterns

/// The three-letter root and its core meaning, the scale ف ع ل that names every pattern, the common
/// noun patterns, the ten letters a pattern can add, finding a root, and the four-letter roots.
struct GrammarRootsView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .roots) {
            leadSection
            familySection
            scaleSection
            patternsSection
            addedSection
            findingSection
            fourLetterSection
            GrammarRelatedSection([.verbForms, .derived, .weakVerbs, .verb])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "Most Arabic words are built on a root of three letters that carries a core meaning. A pattern of vowels and added letters is laid over the root, and the pattern says what kind of word it is: the doer, the thing done, the place, the action itself."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var familySection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ", reference: "1:3", reading: "ar-raHmaani r-raHeem",
                              note: String(localized: "The Entirely Merciful, the Especially Merciful: one root, ر ح م (mercy), in two patterns"))
            GrammarExampleRow(arabic: "سَلَٰمٞ قَوۡلٗا مِّن رَّبّٖ رَّحِيمٖ", reference: "36:58", reading: "salaamun qawlam mir rabbir raHeem",
                              note: String(localized: "Peace, a word from a Merciful Lord: qawl from the root of saying, raHeem from the root of mercy"), focus: ["قَوۡلٗا", "رَّحِيمٖ"])
            GrammarExampleRow(arabic: "ٱلَّذِي عَلَّمَ بِٱلۡقَلَمِ", reference: "96:4", reading: "alladhee \u{2018}allama bil-qalam",
                              note: String(localized: "Who taught by the pen: \u{2018}allama, from the root ع ل م, knowing"), focus: ["عَلَّمَ"])
            GrammarExampleRow(arabic: "إِنِّيٓ أَعۡلَمُ مَا لَا تَعۡلَمُونَ", reference: "2:30", reading: "innee a\u{2018}lamu maa laa ta\u{2018}lamoon",
                              note: String(localized: "Indeed, I know that which you do not know: the same root twice"), focus: ["أَعۡلَمُ", "تَعۡلَمُونَ"])
            GrammarExampleRow(arabic: "يَجِدُونَهُۥ مَكۡتُوبًا عِندَهُمۡ", reference: "7:157", reading: "yajidoonahu maktooban \u{2018}indahum",
                              note: String(localized: "Whom they find written in what they have: maktoob, written, from the root ك ت ب"), focus: ["مَكۡتُوبًا"])
        } header: {
            Text("ONE ROOT, MANY WORDS")
        } footer: {
            Text("The root ع ل م is knowing: \u{2018}allama, he taught; a\u{2019}lamu, I know; \u{2018}aleem, all-knowing; \u{2018}ulamaa\u{2019}, scholars. Learn a root once and every word built on it is half learned.")
        }
    }

    private var scaleSection: some View {
        Section {
            GrammarExampleRow(arabic: "فَعَلَ", reading: "fa\u{2019}ala",
                              note: String(localized: "He did: the model root itself"))
            GrammarExampleRow(arabic: "كَتَبَ", reading: "kataba",
                              note: String(localized: "He wrote: the pattern fa\u{2019}ala, with k, t and b in the places of f, \u{2018} and l"))
            GrammarExampleRow(arabic: "كَاتِبٌ", reading: "kaatib",
                              note: String(localized: "A writer: the pattern faa\u{2019}il"))
            GrammarExampleRow(arabic: "مَكۡتُوبٌ", reading: "maktoob",
                              note: String(localized: "Written: the pattern maf\u{2019}ool"))
            GrammarExampleRow(arabic: "ٱسۡتَغۡفَرَ", reading: "istaghfara",
                              note: String(localized: "He asked forgiveness: the pattern istaf\u{2019}ala, on the root of forgiving"))
        } header: {
            Text("THE SCALE: FA\u{2019}ALA")
        } footer: {
            Text("Grammarians weigh every word against ف ع ل, to do, the way a scale weighs against a set weight. The first root letter is called the faa\u{2019}, the second the \u{2018}ayn and the third the laam. Whatever a word adds goes onto the scale in the same place, so a pattern\u{2019}s name is a picture of its shape.")
        }
    }

    private var patternsSection: some View {
        Section {
            ArticleTableCard(String(localized: "Common patterns"),
                             columns: [String(localized: "Pattern"), String(localized: "Example"), String(localized: "Meaning")],
                             rows: [
                                ["فَاعِل", "كَاتِب", String(localized: "kaatib: one who writes")],
                                ["مَفۡعُول", "مَكۡتُوب", String(localized: "maktoob: written")],
                                ["فِعَال", "كِتَاب", String(localized: "kitaab: a book, a thing written")],
                                ["فَعِيل", "رَحِيم", String(localized: "raHeem: merciful, a lasting quality")],
                                ["مَفۡعَل", "مَكۡتَب", String(localized: "maktab: a desk, a place of writing")],
                                ["أَفۡعَل", "أَكۡبَر", String(localized: "akbar: greater, greatest")],
                             ],
                             note: String(localized: "A pattern is a habit, not a law: most words on it carry its meaning, but not every one."))

            GrammarExampleRow(arabic: "مَٰلِكِ يَوۡمِ ٱلدِّينِ", reference: "1:4", reading: "maaliki yawmi d-deen",
                              note: String(localized: "Sovereign of the Day of Recompense: maalik, the pattern faa\u{2019}il, the one who owns"), focus: ["مَٰلِكِ"])
            GrammarExampleRow(arabic: "غَيۡرِ ٱلۡمَغۡضُوبِ عَلَيۡهِمۡ", reference: "1:7", reading: "ghayri l-maghDoobi \u{2018}alayhim",
                              note: String(localized: "Not of those who have evoked anger: maghDoob, the pattern maf\u{2019}ool, the ones it falls on"), focus: ["ٱلۡمَغۡضُوبِ"])
        } header: {
            Text("COMMON PATTERNS")
        } footer: {
            Text("Nouns Made from Verbs has these patterns and more, each with its meaning.")
        }
    }

    private var addedSection: some View {
        Section {
            GrammarExampleRow(arabic: "سَأَلۡتُمُونِيهَا", reading: "sa\u{2019}altumooneehaa",
                              note: String(localized: "You asked me for it: its ten letters are the only ones a pattern adds"))
            GrammarExampleRow(arabic: "وَيَتَعَلَّمُونَ مَا يَضُرُّهُمۡ وَلَا يَنفَعُهُمۡ", reference: "2:102", reading: "wa yata\u{2018}allamoona maa yaDurruhum wa laa yanfa\u{2018}uhum",
                              note: String(localized: "And they learn what harms them and does not benefit them: ya-, ta-, a doubled laam and -oona, all around the root of knowing"), focus: ["وَيَتَعَلَّمُونَ"])
        } header: {
            Text("THE LETTERS A PATTERN ADDS")
        } footer: {
            Text("Apart from doubling a root letter, a pattern adds only these ten: s, the hamzah, l, t, m, w, n, y, h and the alif, remembered as sa\u{2019}altumooneehaa, you asked me for it. Any other letter in a word belongs to its root.")
        }
    }

    private var findingSection: some View {
        Section {
            GrammarExampleRow(arabic: "ٱهۡدِنَا ٱلصِّرَٰطَ ٱلۡمُسۡتَقِيمَ", reference: "1:6", reading: "ihdina S-SiraaTa l-mustaqeem",
                              note: String(localized: "Guide us to the straight path: take the m, s and t from mustaqeem, restore the waaw, and the root is ق و م, standing"), focus: ["ٱلۡمُسۡتَقِيمَ"])
            GrammarExampleRow(arabic: "قَالَ رَبِّ ٱشۡرَحۡ لِي صَدۡرِي", reference: "20:25", reading: "qaala rabbi shraH lee Sadree",
                              note: String(localized: "He said, My Lord, expand for me my breast: the alif of qaala stands for a waaw, as yaqoolu shows"), focus: ["قَالَ"])
        } header: {
            Text("FINDING THE ROOT")
        } footer: {
            Text("Take away the letters the pattern added, then look for a weak letter that changed or dropped: an alif in the middle of a word is often a waaw or a yaa (qaala, from q w l), and a lost letter comes back in another form of the word (qul, but yaqoolu). Arabic dictionaries are ordered by root, so this is also how you look a word up.")
        }
    }

    private var fourLetterSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِذَا زُلۡزِلَتِ ٱلۡأَرۡضُ زِلۡزَالَهَا", reference: "99:1", reading: "idhaa zulzilati l-arDu zilzaalahaa",
                              note: String(localized: "When the earth is shaken with its final earthquake: the root ز ل ز ل has four letters"), focus: ["زُلۡزِلَتِ", "زِلۡزَالَهَا"])
        } header: {
            Text("FOUR-LETTER ROOTS")
        } footer: {
            Text("A few roots have four letters and are weighed against fa\u{2019}lala. Many are a sound said twice, like zalzala, to shake, and waswasa, to whisper.")
        }
    }
}

// MARK: - Grammar terms

/// The glossary: every term the grammar pages use, in Arabic with its reading and a short meaning, in the
/// order the pages meet them. Tap a term to hear it.
struct GrammarTermsView: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        GrammarPage(topic: .terms) {
            leadSection
            wordSection
            nounSection
            verbSection
            sentenceSection
            endingsSection
            GrammarRelatedSection([.overview, .faatiha])
        }
    }

    private var leadSection: some View {
        Section {
            ArticleLead(String(localized: "The grammar pages use the Arabic terms that teachers and books use. Here they are in one place, in the order the pages meet them. Tap a term to hear it."), eyebrow: String(localized: "IN SHORT"))
        }
    }

    private var wordSection: some View {
        Section {
            GrammarExampleRow(arabic: "كَلِمَةٌ", reading: "kalimah", note: String(localized: "A word: one sound with one meaning"))
            GrammarExampleRow(arabic: "كَلَامٌ", reading: "kalaam", note: String(localized: "Speech: words that make a complete, useful statement"))
            GrammarExampleRow(arabic: "ٱسۡمٌ", reading: "ism", note: String(localized: "A noun: a name for a person, thing, place, quality or idea"))
            GrammarExampleRow(arabic: "فِعۡلٌ", reading: "fi\u{2019}l", note: String(localized: "A verb: an action tied to a time"))
            GrammarExampleRow(arabic: "حَرۡفٌ", reading: "Harf", note: String(localized: "A particle: a word with meaning only beside others"))
            GrammarExampleRow(arabic: "جَذۡرٌ", reading: "jadhr", note: String(localized: "A root: the letters a family of words shares"))
            GrammarExampleRow(arabic: "وَزۡنٌ", reading: "wazn", note: String(localized: "A pattern: the shape laid over a root, named with the letters of fa\u{2019}ala"))
            GrammarExampleRow(arabic: "ضَمِيرٌ", reading: "Dameer", note: String(localized: "A pronoun: I, you, he, and the endings they become"))
            GrammarExampleRow(arabic: "ٱسۡمُ إِشَارَةٍ", reading: "ism ishaarah", note: String(localized: "A pointing word: this, that"))
            GrammarExampleRow(arabic: "ٱسۡمٌ مَوۡصُولٌ", reading: "ism mawSool", note: String(localized: "A relative noun: who, which, the one who"))
            GrammarExampleRow(arabic: "صِلَةٌ", reading: "Silah", note: String(localized: "The clause after a relative noun that completes it"))
        } header: {
            Text("THE WORD")
        }
    }

    private var nounSection: some View {
        Section {
            GrammarExampleRow(arabic: "مَعۡرِفَةٌ", reading: "ma\u{2019}rifah", note: String(localized: "Definite: a known, particular noun"))
            GrammarExampleRow(arabic: "نَكِرَةٌ", reading: "nakirah", note: String(localized: "Indefinite: any one of its kind"))
            GrammarExampleRow(arabic: "مُذَكَّرٌ", reading: "mudhakkar", note: String(localized: "Masculine"))
            GrammarExampleRow(arabic: "مُؤَنَّثٌ", reading: "mu\u{2019}annath", note: String(localized: "Feminine"))
            GrammarExampleRow(arabic: "مُفۡرَدٌ", reading: "mufrad", note: String(localized: "Singular: one"))
            GrammarExampleRow(arabic: "ٱلۡمُثَنَّىٰ", reading: "al-muthannaa", note: String(localized: "The dual: exactly two"))
            GrammarExampleRow(arabic: "جَمۡعٌ", reading: "jam\u{2019}", note: String(localized: "A plural: three or more"))
            GrammarExampleRow(arabic: "جَمۡعُ تَكۡسِيرٍ", reading: "jam\u{2019} takseer", note: String(localized: "A broken plural: the word reshaped inside"))
            GrammarExampleRow(arabic: "ٱلۡمَمۡنُوعُ مِنَ ٱلصَّرۡفِ", reading: "al-mamnoo\u{2019} mina S-Sarf", note: String(localized: "A noun that takes no tanween and no kasra"))
            GrammarExampleRow(arabic: "ٱلۡأَسۡمَاءُ ٱلۡخَمۡسَةُ", reading: "al-asmaa\u{2019} al-khamsah", note: String(localized: "The five nouns that show their case in a long vowel"))
            GrammarExampleRow(arabic: "مَصۡدَرٌ", reading: "maSdar", note: String(localized: "A verbal noun: the action itself, as a noun"))
            GrammarExampleRow(arabic: "ٱسۡمُ فَاعِلٍ", reading: "ism faa\u{2019}il", note: String(localized: "An active participle: the one who does it"))
            GrammarExampleRow(arabic: "ٱسۡمُ مَفۡعُولٍ", reading: "ism maf\u{2019}ool", note: String(localized: "A passive participle: the one it is done to"))
        } header: {
            Text("THE NOUN")
        }
    }

    private var verbSection: some View {
        Section {
            GrammarExampleRow(arabic: "مَاضٍ", reading: "maaDee", note: String(localized: "The past verb"))
            GrammarExampleRow(arabic: "مُضَارِعٌ", reading: "muDaari\u{2019}", note: String(localized: "The present verb, which also covers the future"))
            GrammarExampleRow(arabic: "أَمۡرٌ", reading: "amr", note: String(localized: "The command"))
            GrammarExampleRow(arabic: "مُجَرَّدٌ", reading: "mujarrad", note: String(localized: "Bare: a verb of root letters only"))
            GrammarExampleRow(arabic: "مَزِيدٌ", reading: "mazeed", note: String(localized: "Added to: a verb with pattern letters, one of the forms"))
            GrammarExampleRow(arabic: "صَحِيحٌ", reading: "SaHeeH", note: String(localized: "Sound: a root with no waaw, yaa or alif in it"))
            GrammarExampleRow(arabic: "مُعۡتَلٌّ", reading: "mu\u{2019}tall", note: String(localized: "Weak: a root with a waaw or a yaa, which can change or drop"))
            GrammarExampleRow(arabic: "ٱلۡأَفۡعَالُ ٱلۡخَمۡسَةُ", reading: "al-af\u{2019}aal al-khamsah", note: String(localized: "The five verbs: present verbs ending -aani, -oona or -eena"))
        } header: {
            Text("THE VERB")
        }
    }

    private var sentenceSection: some View {
        Section {
            GrammarExampleRow(arabic: "جُمۡلَةٌ ٱسۡمِيَّةٌ", reading: "jumlah ismiyyah", note: String(localized: "A nominal sentence: it opens on a noun"))
            GrammarExampleRow(arabic: "جُمۡلَةٌ فِعۡلِيَّةٌ", reading: "jumlah fi\u{2019}liyyah", note: String(localized: "A verbal sentence: it opens on a verb"))
            GrammarExampleRow(arabic: "شِبۡهُ جُمۡلَةٍ", reading: "shibh jumlah", note: String(localized: "Almost a sentence: a harf of jarr with its noun, or a word of time or place"))
            GrammarExampleRow(arabic: "مُبۡتَدَأٌ", reading: "mubtada\u{2019}", note: String(localized: "What a nominal sentence is about"))
            GrammarExampleRow(arabic: "خَبَرٌ", reading: "khabar", note: String(localized: "What is said about the mubtada\u{2019}"))
            GrammarExampleRow(arabic: "فَاعِلٌ", reading: "faa\u{2019}il", note: String(localized: "The doer of the verb"))
            GrammarExampleRow(arabic: "نَائِبُ ٱلۡفَاعِلِ", reading: "naa\u{2019}ib al-faa\u{2019}il", note: String(localized: "The stand-in doer: what a passive verb was done to"))
            GrammarExampleRow(arabic: "مَفۡعُولٌ بِهِ", reading: "maf\u{2019}ool bihi", note: String(localized: "The object: what the action falls on"))
            GrammarExampleRow(arabic: "مَفۡعُولٌ مُطۡلَقٌ", reading: "maf\u{2019}ool muTlaq", note: String(localized: "The verb\u{2019}s own maSdar, to stress it or say how"))
            GrammarExampleRow(arabic: "مَفۡعُولٌ لِأَجۡلِهِ", reading: "maf\u{2019}ool li-ajlih", note: String(localized: "The reason: why the action was done"))
            GrammarExampleRow(arabic: "مَفۡعُولٌ فِيهِ", reading: "maf\u{2019}ool feehi", note: String(localized: "When or where: a word of time or place"))
            GrammarExampleRow(arabic: "مَفۡعُولٌ مَعَهُ", reading: "maf\u{2019}ool ma\u{2018}ahu", note: String(localized: "Along with what: the noun after the waaw of company"))
            GrammarExampleRow(arabic: "حَالٌ", reading: "Haal", note: String(localized: "The state someone or something is in as the action happens"))
            GrammarExampleRow(arabic: "تَمۡيِيزٌ", reading: "tamyeez", note: String(localized: "The specification: in what respect, or of what kind"))
            GrammarExampleRow(arabic: "ٱلۡمُسۡتَثۡنَىٰ", reading: "al-mustathnaa", note: String(localized: "The excepted: what comes after illaa"))
            GrammarExampleRow(arabic: "إِضَافَةٌ", reading: "idaafah", note: String(localized: "Two nouns joined, the X of Y"))
            GrammarExampleRow(arabic: "مُضَافٌ", reading: "muDaaf", note: String(localized: "The first noun of an idaafah"))
            GrammarExampleRow(arabic: "مُضَافٌ إِلَيۡهِ", reading: "muDaaf ilayhi", note: String(localized: "The second noun of an idaafah, always in jarr"))
            GrammarExampleRow(arabic: "نَعۡتٌ", reading: "na\u{2019}t", note: String(localized: "An adjective, also called Sifah"))
            GrammarExampleRow(arabic: "مَنۡعُوتٌ", reading: "man\u{2019}oot", note: String(localized: "The noun an adjective describes"))
            GrammarExampleRow(arabic: "بَدَلٌ", reading: "badal", note: String(localized: "A substitute: a second name for the same thing, in the same case"))
            GrammarExampleRow(arabic: "عَطۡفٌ", reading: "\u{2018}aTf", note: String(localized: "Joining with and, or, then; the joined word shares the case"))
            GrammarExampleRow(arabic: "تَوۡكِيدٌ", reading: "tawkeed", note: String(localized: "Emphasis: a word that makes the one before it certain"))
            GrammarExampleRow(arabic: "شَرۡطٌ", reading: "sharT", note: String(localized: "The condition: the if half of an if-sentence"))
            GrammarExampleRow(arabic: "جَوَابُ ٱلشَّرۡطِ", reading: "jawaab ash-sharT", note: String(localized: "The answer: the then half"))
        } header: {
            Text("THE SENTENCE")
        }
    }

    private var endingsSection: some View {
        Section {
            GrammarExampleRow(arabic: "إِعۡرَابٌ", reading: "i\u{2019}raab", note: String(localized: "The change at a word\u{2019}s end that shows its job"))
            GrammarExampleRow(arabic: "مُعۡرَبٌ", reading: "mu\u{2019}rab", note: String(localized: "A word whose ending changes"))
            GrammarExampleRow(arabic: "مَبۡنِيٌّ", reading: "mabnee", note: String(localized: "A word whose ending never changes"))
            GrammarExampleRow(arabic: "رَفۡعٌ", reading: "raf\u{2019}", note: String(localized: "The damma state; a word in it is marfoo\u{2019}"))
            GrammarExampleRow(arabic: "نَصۡبٌ", reading: "naSb", note: String(localized: "The fatha state; a word in it is manSoob"))
            GrammarExampleRow(arabic: "جَرٌّ", reading: "jarr", note: String(localized: "The kasra state, nouns only; a word in it is majroor"))
            GrammarExampleRow(arabic: "جَزۡمٌ", reading: "jazm", note: String(localized: "The sukoon state, present verbs only; a verb in it is majzoom"))
            GrammarExampleRow(arabic: "تَنۡوِينٌ", reading: "tanween", note: String(localized: "The doubled mark: a noon sound at the end of an indefinite noun"))
        } header: {
            Text("THE ENDINGS")
        } footer: {
            Text("Raf\u{2019} and naSb belong to nouns and present verbs alike; jarr only to nouns, and jazm only to present verbs.")
        }
    }
}
